#pragma once
#import "WAIHookActivity.h"
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <Security/Security.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <errno.h>
#include <limits.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <unistd.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif

static NSInteger gRealMajor, gRealMinor, gRealPatch;
static BOOL gShouldSpoofNetwork;
static BOOL gIsSideloadedEnv;
static NSString *gRealVersionStr, *gRealBuildStr, *gNetworkOSVersion, *gNetworkOSBuild, *gDeviceMachine;
static char gNetworkOSBuildCStr[32];
static int gBuildVersionMIB[CTL_MAXNAME];
static size_t gBuildVersionMIBLen;
static int (*_orig_sysctlbyname)(const char *, void *, size_t *, void *, size_t);
static int (*_orig_sysctl)(int *, u_int, void *, size_t *, void *, size_t);

static NSString *waimmortal_readSystemString(const char *key) {
    char buf[128] = {0};
    size_t len = sizeof(buf);
    if (sysctlbyname(key, buf, &len, NULL, 0) != 0 || len < 2 ||
        len > sizeof(buf) || buf[len - 1] != '\0') return nil;
    return [NSString stringWithUTF8String:buf];
}

static BOOL waimmortal_loadCustomSpoofOverride(NSString *realVersion, NSString * __autoreleasing *outVersion, NSString * __autoreleasing *outBuild) {
    // 1. Optional file override in app Documents/WAImmortal.spoof ("<version> <build>"), works in both Full and Lite.
    NSString *fileVer = nil, *fileBuild = nil;
    if (waimmortal_readFileSpoofOverride(&fileVer, &fileBuild) &&
        waimmortal_isUsableSpoofOverride(fileVer, fileBuild, realVersion)) {
        if (outVersion) *outVersion = fileVer;
        if (outBuild) *outBuild = fileBuild;
        return YES;
    }
#ifndef WAIMMORTAL_LITE
    // 2. Optional Settings override from WAImmortal's dedicated preferences suite (Full only).
    NSUserDefaults *suite = [[NSUserDefaults alloc] initWithSuiteName:@"com.turkbro.waimmortal"];
    if (suite && suite != [NSUserDefaults standardUserDefaults]) {
        NSString *v = [suite stringForKey:@"customSpoofVersion"];
        NSString *b = [suite stringForKey:@"customSpoofBuild"];
        if (waimmortal_isUsableSpoofOverride(v, b, realVersion)) {
            NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
            if (outVersion) *outVersion = [v stringByTrimmingCharactersInSet:ws];
            if (outBuild) *outBuild = [b stringByTrimmingCharactersInSet:ws];
            return YES;
        }
    }
#endif
    return NO;
}

static void waimmortal_initSpoofConfig(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSOperatingSystemVersion real = NSProcessInfo.processInfo.operatingSystemVersion;
        gRealMajor = real.majorVersion;
        gRealMinor = real.minorVersion;
        gRealPatch = real.patchVersion;
        gRealVersionStr = waimmortal_readSystemString("kern.osproductversion") ?: UIDevice.currentDevice.systemVersion;
        gDeviceMachine = waimmortal_readSystemString("hw.machine");
        gRealBuildStr = waimmortal_readSystemString("kern.osversion");
        gNetworkOSVersion = gRealVersionStr;
        gNetworkOSBuild = gRealBuildStr;
        if (!gDeviceMachine.length || !gRealBuildStr.length || !gRealVersionStr.length ||
            gRealMajor <= 0 || gRealMajor > 99) return;
        NSString *version = nil, *build = nil;
        NSString *customVer = nil, *customBuild = nil;
        if (waimmortal_loadCustomSpoofOverride(gRealVersionStr, &customVer, &customBuild) &&
            [customBuild lengthOfBytesUsingEncoding:NSUTF8StringEncoding] < sizeof(gNetworkOSBuildCStr)) {
            version = customVer;
            build = customBuild;
        } else {
            waimmortal_selectSpoofTarget(gDeviceMachine, gRealMajor, waimmortal_configuredProfile(), &version, &build);
        }
        if (!version.length || !build.length || [version compare:gRealVersionStr options:NSNumericSearch] == NSOrderedAscending ||
            [build lengthOfBytesUsingEncoding:NSUTF8StringEncoding] >= sizeof(gNetworkOSBuildCStr)) return;
        gNetworkOSVersion = version;
        gNetworkOSBuild = build;
        snprintf(gNetworkOSBuildCStr, sizeof(gNetworkOSBuildCStr), "%s", build.UTF8String);
        size_t count = CTL_MAXNAME;
        if (sysctlnametomib("kern.osversion", gBuildVersionMIB, &count) == 0 && count <= CTL_MAXNAME)
            gBuildVersionMIBLen = count;
        gShouldSpoofNetwork = YES;
    });
}

static BOOL waimmortal_disabledAtLaunch(void) {
    NSString *marker = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/WAImmortal.disabled"];
    return access(marker.fileSystemRepresentation, F_OK) == 0;
}

static NSString * (*_orig_METAOSGetVersionString)(void) = NULL;
static NSString *_new_METAOSGetVersionString(void) {
    waimmortal_initSpoofConfig();
    if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0) {
        return gNetworkOSVersion;
    }
    return _orig_METAOSGetVersionString ? _orig_METAOSGetVersionString() : gRealVersionStr;
}

typedef BOOL (^WAImmortalBoolCheckBlock)(void);
static WAImmortalBoolCheckBlock _new_WADeferredCheckMethodExistsInClass(void) {
    static WAImmortalBoolCheckBlock cleanBlock = ^BOOL(void) { return NO; };
    return cleanBlock;
}

// Rewrites both WhatsApp ("/<ver> Device/") and Facebook/Tigon ("FBSV/<ver>;") User-Agent OS tokens.
static NSString *waimmortal_rewriteUserAgentString(NSString *ua) {
    waimmortal_initSpoofConfig();
    if (![ua isKindOfClass:[NSString class]] || !ua.length || !gShouldSpoofNetwork || !gNetworkOSVersion.length) {
        return ua;
    }
    NSString *majorMinor = [NSString stringWithFormat:@"%ld.%ld", (long)gRealMajor, (long)gRealMinor];
    NSString *threePart = [NSString stringWithFormat:@"%ld.%ld.%ld", (long)gRealMajor, (long)gRealMinor, (long)gRealPatch];
    NSMutableArray<NSString *> *realTokens = [NSMutableArray arrayWithCapacity:3];
    if (gRealVersionStr.length > 0) [realTokens addObject:gRealVersionStr];
    if (![realTokens containsObject:threePart]) [realTokens addObject:threePart];
    if (![realTokens containsObject:majorMinor]) [realTokens addObject:majorMinor];

    NSString *out = ua;
    NSString *waTarget = [NSString stringWithFormat:@"/%@ Device/", gNetworkOSVersion];
    NSString *fbSemiTarget = [NSString stringWithFormat:@"FBSV/%@;", gNetworkOSVersion];
    NSString *fbBracketTarget = [NSString stringWithFormat:@"FBSV/%@]", gNetworkOSVersion];
    for (NSString *ver in realTokens) {
        if (!ver.length || [ver isEqualToString:gNetworkOSVersion]) continue;
        NSString *waCand = [NSString stringWithFormat:@"/%@ Device/", ver];
        if ([out containsString:waCand]) {
            out = [out stringByReplacingOccurrencesOfString:waCand withString:waTarget];
        }
        NSString *fbSemiCand = [NSString stringWithFormat:@"FBSV/%@;", ver];
        if ([out containsString:fbSemiCand]) {
            out = [out stringByReplacingOccurrencesOfString:fbSemiCand withString:fbSemiTarget];
        }
        NSString *fbBracketCand = [NSString stringWithFormat:@"FBSV/%@]", ver];
        if ([out containsString:fbBracketCand]) {
            out = [out stringByReplacingOccurrencesOfString:fbBracketCand withString:fbBracketTarget];
        }
    }
    return out;
}

typedef void (*WAHookFnPtr)(void *, void *, void **);

static BOOL waimmortal_isShortARM64Stub(const uint32_t *insnPtr, int *outIdx, uint32_t *outInsn) {
    // ARM64 inline trampolines patch up to 16 bytes (4 instructions). Skip 4-byte B thunks
    // and <16-byte functions that return or tail-branch in instructions 0..2.
    for (int i = 0; i < 3; i++) {
        uint32_t insn = 0;
        memcpy(&insn, insnPtr + i, sizeof(insn));
        if ((insn & 0xFC000000) == 0x14000000 ||
            (insn & 0xFFFFFC1F) == 0xD61F0000 ||
            (insn & 0xFEFFF800) == 0xD61F0800 ||
            insn == 0xD65F03C0 || insn == 0xD65F0BFF || insn == 0xD65F0FFF) {
            if (outIdx) *outIdx = i;
            if (outInsn) *outInsn = insn;
            return YES;
        }
    }
    return NO;
}

static void waimmortal_safelyHookSymbol(const char *name, void *replacement, void **orig, WAHookFnPtr hookFn, const char *logTag) {
    if (!hookFn) return;
    void *sym = dlsym(RTLD_DEFAULT, name);
    if (!sym && name[0] != '_') {
        char prefixed[128];
        snprintf(prefixed, sizeof(prefixed), "_%s", name);
        sym = dlsym(RTLD_DEFAULT, prefixed);
    }
    if (!sym) {
        NSLog(@"[%s] Symbol unavailable: %s", logTag, name);
        return;
    }
#if __has_feature(ptrauth_calls)
    const uint32_t *insnPtr = (const uint32_t *)ptrauth_strip(sym, ptrauth_key_asia);
#else
    const uint32_t *insnPtr = (const uint32_t *)sym;
#endif
    if ((uintptr_t)insnPtr % sizeof(uint32_t)) return;

    void *targetSym = sym;
    const uint32_t *targetInsnPtr = insnPtr;
    const char *thunkDestName = NULL;
    uint32_t insn0 = 0;
    memcpy(&insn0, insnPtr, sizeof(insn0));
    // For replacement-only hooks (orig == NULL), follow a single same-image unconditional B thunk
    // (e.g., WAIsPlatformDeprecated / WAShouldShowPlatformDeprecationNags -> shared body).
    if (!orig && (insn0 & 0xFC000000) == 0x14000000) {
        int32_t imm26 = (int32_t)(insn0 & 0x03FFFFFFU);
        if (imm26 & 0x02000000) imm26 -= 0x04000000;
        const uint32_t *branchTarget = insnPtr + imm26;
        Dl_info srcInfo, dstInfo;
        if (dladdr(insnPtr, &srcInfo) != 0 && dladdr(branchTarget, &dstInfo) != 0 &&
            srcInfo.dli_fbase != NULL && srcInfo.dli_fbase == dstInfo.dli_fbase) {
            targetInsnPtr = branchTarget;
            thunkDestName = dstInfo.dli_sname;
#if __has_feature(ptrauth_calls)
            targetSym = ptrauth_sign_unauthenticated((void *)branchTarget, ptrauth_key_asia, 0);
#else
            targetSym = (void *)branchTarget;
#endif
        }
    }

    int stubIdx = 0;
    uint32_t stubInsn = 0;
    if (waimmortal_isShortARM64Stub(targetInsnPtr, &stubIdx, &stubInsn)) {
        NSLog(@"[%s] Skipping short ARM64 stub at %s (insn[%d]=0x%08x)", logTag, name, stubIdx, stubInsn);
        return;
    }

    static os_unfair_lock gWAIHookedTargetsLock = OS_UNFAIR_LOCK_INIT;
    static uintptr_t hookedTargets[64];
    static size_t hookedCount = 0;
    uintptr_t targetAddr = (uintptr_t)targetInsnPtr;
    os_unfair_lock_lock(&gWAIHookedTargetsLock);
    for (size_t i = 0; i < hookedCount; i++) {
        if (hookedTargets[i] == targetAddr) {
            os_unfair_lock_unlock(&gWAIHookedTargetsLock);
            NSLog(@"[%s] Skipping already-hooked alias %s", logTag, name);
            return;
        }
    }
    if (hookedCount < sizeof(hookedTargets) / sizeof(hookedTargets[0])) {
        hookedTargets[hookedCount++] = targetAddr;
    }
    os_unfair_lock_unlock(&gWAIHookedTargetsLock);

    hookFn(targetSym, replacement, orig);
    if (targetInsnPtr != insnPtr) {
        NSLog(@"[%s] Successfully hooked symbol %s (via thunk -> %s)", logTag, name, thunkDestName ?: "unknown");
    } else {
        NSLog(@"[%s] Successfully hooked symbol %s", logTag, name);
    }
}

static Method waimmortal_resolveInstanceMethod(Class cls, SEL sel) {
    if (!cls || !sel) return NULL;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m) {
        // Pure Swift classes (_TtCs12_SwiftObject) and NSProxy subclasses do not implement
        // +resolveInstanceMethod:, and _SwiftObject aborts via swift::fatalError instead of NSException.
        Class meta = object_getClass((id)cls);
        if (meta && class_respondsToSelector(meta, @selector(resolveInstanceMethod:))) {
            @try {
                if ([cls resolveInstanceMethod:sel]) m = class_getInstanceMethod(cls, sel);
            } @catch (NSException *e) {}
        }
    }
    return m;
}

static Method waimmortal_resolveClassMethod(Class cls, SEL sel) {
    if (!cls || !sel) return NULL;
    Class meta = object_getClass((id)cls);
    if (!meta) return NULL;
    Method m = class_getInstanceMethod(meta, sel);
    if (!m && class_respondsToSelector(meta, @selector(resolveClassMethod:))) {
        @try {
            if ([cls resolveClassMethod:sel]) m = class_getInstanceMethod(meta, sel);
        } @catch (NSException *e) {}
    }
    return m;
}

static BOOL waimmortal_isBoolEncoding(char c) {
    return c == 'B' || c == 'c';
}

static inline BOOL waimmortal_shouldBypassAttestation(void) {
    waimmortal_initSpoofConfig();
    return gShouldSpoofNetwork || gIsSideloadedEnv;
}

static void waimmortal_hookZeroArgBoolWhenBypassingAttestation(Class cls, SEL sel) {
    Method m = waimmortal_resolveInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (!waimmortal_isBoolEncoding(ret[0])) return;
    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^BOOL(id receiver) {
        if (waimmortal_shouldBypassAttestation()) return NO;
        return ((BOOL (*)(id, SEL))orig)(receiver, sel);
    });
    class_replaceMethod(cls, sel, hook, method_getTypeEncoding(m));
}

static void waimmortal_hookZeroArgBoolWhenSpoofing(Class cls, SEL sel) {
    Method m = waimmortal_resolveInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (!waimmortal_isBoolEncoding(ret[0])) return;
    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^BOOL(id receiver) {
        waimmortal_initSpoofConfig();
        if (gShouldSpoofNetwork) return NO;
        return ((BOOL (*)(id, SEL))orig)(receiver, sel);
    });
    class_replaceMethod(cls, sel, hook, method_getTypeEncoding(m));
}

static void waimmortal_hookZeroArgBoolAlwaysNO(Class cls, SEL sel) {
    Method m = waimmortal_resolveInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (!waimmortal_isBoolEncoding(ret[0])) return;
    IMP hook = imp_implementationWithBlock(^BOOL(id receiver) {
        return NO;
    });
    class_replaceMethod(cls, sel, hook, method_getTypeEncoding(m));
}

static void waimmortal_invokeZeroArgVoidIfPresent(id obj, SEL sel) {
    if (!obj || !sel) return;
    Class cls = object_getClass(obj);
    if (!cls || !class_respondsToSelector(cls, sel)) return;
    Method m = class_getInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (ret[0] != 'v') return;
    ((void (*)(id, SEL))objc_msgSend)(obj, sel);
}

static void waimmortal_hookUserAgentMethod0(Class targetClass, SEL sel) {
    Method m = class_getInstanceMethod(targetClass, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;
    char ret[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    if (ret[0] != '@') return;
    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^id(id receiver) {
        id ua = ((id (*)(id, SEL))orig)(receiver, sel);
        return waimmortal_rewriteUserAgentString(ua);
    });
    class_replaceMethod(targetClass, sel, hook, method_getTypeEncoding(m));
}

static void waimmortal_hookUserAgentMethod1(Class targetClass, SEL sel) {
    Method m = class_getInstanceMethod(targetClass, sel);
    if (!m || method_getNumberOfArguments(m) != 3) return;
    char ret[16] = {0}, a2[16] = {0};
    method_getReturnType(m, ret, sizeof(ret));
    method_getArgumentType(m, 2, a2, sizeof(a2));
    if (ret[0] != '@' || a2[0] != '@') return;
    IMP orig = method_getImplementation(m);
    IMP hook = imp_implementationWithBlock(^id(id receiver, id arg0) {
#ifdef WAIMMORTAL_FULL
        if (!strcmp(sel_getName(sel), "facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:") &&
            !strcmp(class_getName(targetClass), "WAGraphQLHTTPUserAgent")) {
            WAI_OBSERVE(WAGraphQLHTTPUserAgent, sel);
        }
#endif
        id ua = ((id (*)(id, SEL, id))orig)(receiver, sel, arg0);
        return waimmortal_rewriteUserAgentString(ua);
    });
    class_replaceMethod(targetClass, sel, hook, method_getTypeEncoding(m));
}

static IMP _orig_WASafeModeLogUploaderDependencies_init = NULL;

static id __attribute__((ns_returns_retained)) _new_WASafeModeLogUploaderDependencies_init(
    __attribute__((ns_consumed)) id receiver, SEL _cmd, id prefs, id curPrefs, id nc, id url,
    BOOL primary, BOOL multi, BOOL jb) {
    typedef id __attribute__((ns_returns_retained)) (*WAInitDepsFn)(
        __attribute__((ns_consumed)) id, SEL, id, id, id, id, BOOL, BOOL, BOOL);
    WAInitDepsFn orig = (WAInitDepsFn)_orig_WASafeModeLogUploaderDependencies_init;
    if (!orig) return nil;
    return orig(receiver, _cmd, prefs, curPrefs, nc, url, primary, multi, NO);
}

// Closes pre-login registration and Tigon leaks:
// 1. Suppresses Apple DCAppAttestService registration/session payloads (whose Apple-signed X.509
//    certificate embeds the real SEP/kernel iOS version on App Store installs) and clears cached keys.
// 2. Rewrites Tigon / FOA / GraphQL User-Agents ("FBSV/<ver>;" and "/<ver> Device/").
// 3. Forces jailbroken=NO on /v2/code verification requests and log uploader dependencies.
// 4. Spoofs METATerminationReporterTerminationReportMetricData OS version strings.
static void waimmortal_installRegistrationAndIntegrityHooks(const char *logTag) {
    waimmortal_initSpoofConfig();

    // 1. DCAppAttestService & WAAttestation gating
    Class dcCls = NSClassFromString(@"DCAppAttestService");
    if (dcCls) {
        waimmortal_hookZeroArgBoolWhenBypassingAttestation(dcCls, NSSelectorFromString(@"isSupported"));
    }

    Class abCls = NSClassFromString(@"WAABProperties");
    if (abCls) {
        SEL rolloutSel = NSSelectorFromString(@"ios_key_attestation_at_reg_rollout");
        Method rm = waimmortal_resolveInstanceMethod(abCls, rolloutSel);
        if (rm && method_getNumberOfArguments(rm) == 2) {
            char ret[16] = {0};
            method_getReturnType(rm, ret, sizeof(ret));
            IMP orig = method_getImplementation(rm);
            if (ret[0] == 'q' || ret[0] == 'Q' || ret[0] == 'l' || ret[0] == 'L') {
                IMP hook = imp_implementationWithBlock(^long long(id receiver) {
                    if (waimmortal_shouldBypassAttestation()) return 0;
                    return ((long long (*)(id, SEL))orig)(receiver, rolloutSel);
                });
                class_replaceMethod(abCls, rolloutSel, hook, method_getTypeEncoding(rm));
            } else if (ret[0] == 'i' || ret[0] == 'I' || ret[0] == 's' || ret[0] == 'S' || waimmortal_isBoolEncoding(ret[0])) {
                IMP hook = imp_implementationWithBlock(^int(id receiver) {
                    if (waimmortal_shouldBypassAttestation()) return 0;
                    return ((int (*)(id, SEL))orig)(receiver, rolloutSel);
                });
                class_replaceMethod(abCls, rolloutSel, hook, method_getTypeEncoding(rm));
            }
        }
        waimmortal_hookZeroArgBoolWhenBypassingAttestation(abCls, NSSelectorFromString(@"ios_attestation_enabled"));
        waimmortal_hookZeroArgBoolWhenBypassingAttestation(abCls, NSSelectorFromString(@"ban_appeals_app_attest_collection"));
        waimmortal_hookZeroArgBoolWhenBypassingAttestation(abCls, NSSelectorFromString(@"ban_appeals_app_attest_collection_online"));
    }

    NSArray<NSString *> *regAttestNames = @[
        @"_TtC13WAAttestation34RegistrationAttestationManagerImpl",
        @"WARegistrationAttestationManager"
    ];
    for (NSString *clsName in regAttestNames) {
        Class regAttestCls = objc_getClass(clsName.UTF8String);
        if (!regAttestCls) continue;
        SEL clearCacheSel = NSSelectorFromString(@"clearCache");

        SEL prep0Sel = NSSelectorFromString(@"prepare");
        Method pm0 = waimmortal_resolveInstanceMethod(regAttestCls, prep0Sel);
        if (pm0 && method_getNumberOfArguments(pm0) == 2) {
            char ret[16] = {0};
            method_getReturnType(pm0, ret, sizeof(ret));
            if (ret[0] == 'v') {
                IMP orig = method_getImplementation(pm0);
                IMP hook = imp_implementationWithBlock(^(id receiver) {
                    if (waimmortal_shouldBypassAttestation()) {
                        waimmortal_invokeZeroArgVoidIfPresent(receiver, clearCacheSel);
                    }
                    ((void (*)(id, SEL))orig)(receiver, prep0Sel);
                });
                class_replaceMethod(regAttestCls, prep0Sel, hook, method_getTypeEncoding(pm0));
            }
        }

        SEL prepSel = NSSelectorFromString(@"prepareWithCompletion:");
        Method pm = waimmortal_resolveInstanceMethod(regAttestCls, prepSel);
        if (pm && method_getNumberOfArguments(pm) == 3) {
            char ret[16] = {0}, a2[16] = {0};
            method_getReturnType(pm, ret, sizeof(ret));
            method_getArgumentType(pm, 2, a2, sizeof(a2));
            if (ret[0] == 'v' && a2[0] == '@') {
                IMP orig = method_getImplementation(pm);
                IMP hook = imp_implementationWithBlock(^(id receiver, id completion) {
                    if (waimmortal_shouldBypassAttestation()) {
                        waimmortal_invokeZeroArgVoidIfPresent(receiver, clearCacheSel);
                    }
                    ((void (*)(id, SEL, id))orig)(receiver, prepSel, completion);
                });
                class_replaceMethod(regAttestCls, prepSel, hook, method_getTypeEncoding(pm));
            }
        }

        SEL payloadSel = NSSelectorFromString(@"attestationPayloadForRegistrationFor:");
        Method plm = waimmortal_resolveInstanceMethod(regAttestCls, payloadSel);
        if (plm && method_getNumberOfArguments(plm) == 3) {
            char ret[16] = {0}, a2[16] = {0};
            method_getReturnType(plm, ret, sizeof(ret));
            method_getArgumentType(plm, 2, a2, sizeof(a2));
            if (ret[0] == '@' && a2[0] == '@') {
                IMP orig = method_getImplementation(plm);
                IMP hook = imp_implementationWithBlock(^id(id receiver, id endpoint) {
                    if (waimmortal_shouldBypassAttestation()) {
                        waimmortal_invokeZeroArgVoidIfPresent(receiver, clearCacheSel);
                        return nil;
                    }
                    return ((id (*)(id, SEL, id))orig)(receiver, payloadSel, endpoint);
                });
                class_replaceMethod(regAttestCls, payloadSel, hook, method_getTypeEncoding(plm));
            }
        }

        SEL assertSel = NSSelectorFromString(@"assertionFor:path:");
        Method am = waimmortal_resolveInstanceMethod(regAttestCls, assertSel);
        if (am && method_getNumberOfArguments(am) == 4) {
            char ret[16] = {0}, a2[16] = {0}, a3[16] = {0};
            method_getReturnType(am, ret, sizeof(ret));
            method_getArgumentType(am, 2, a2, sizeof(a2));
            method_getArgumentType(am, 3, a3, sizeof(a3));
            if (ret[0] == '@' && a2[0] == '@' && a3[0] == '@') {
                IMP orig = method_getImplementation(am);
                IMP hook = imp_implementationWithBlock(^id(id receiver, id arg0, id arg1) {
                    if (waimmortal_shouldBypassAttestation()) {
                        waimmortal_invokeZeroArgVoidIfPresent(receiver, clearCacheSel);
                        return nil;
                    }
                    return ((id (*)(id, SEL, id, id))orig)(receiver, assertSel, arg0, arg1);
                });
                class_replaceMethod(regAttestCls, assertSel, hook, method_getTypeEncoding(am));
            }
        }
    }

    Class attestMgrCls = NSClassFromString(@"WAAttestationManager");
    if (attestMgrCls) {
        SEL obsSel = NSSelectorFromString(@"observeConnectionStateChanges");
        SEL clearSel = NSSelectorFromString(@"clear");
        Method om = waimmortal_resolveInstanceMethod(attestMgrCls, obsSel);
        if (om && method_getNumberOfArguments(om) == 2) {
            char ret[16] = {0};
            method_getReturnType(om, ret, sizeof(ret));
            if (ret[0] == 'v') {
                IMP orig = method_getImplementation(om);
                IMP hook = imp_implementationWithBlock(^(id receiver) {
                    if (waimmortal_shouldBypassAttestation()) {
                        waimmortal_invokeZeroArgVoidIfPresent(receiver, clearSel);
                    }
                    ((void (*)(id, SEL))orig)(receiver, obsSel);
                });
                class_replaceMethod(attestMgrCls, obsSel, hook, method_getTypeEncoding(om));
            }
        }
    }

    // 2. Tigon / FOA / GraphQL User-Agent hooks
    Class foaCls = NSClassFromString(@"WAFOASessionStatelessAdapterImpl");
    if (foaCls) {
        waimmortal_hookUserAgentMethod0(foaCls, NSSelectorFromString(@"httpLoggedOutUserAgent"));
        waimmortal_hookUserAgentMethod1(foaCls, NSSelectorFromString(@"httpUserAgentForABProperties:"));
    }

    Class gqlHelpersCls = NSClassFromString(@"WAGraphQLHelpers");
    if (gqlHelpersCls) {
        Class meta = object_getClass((id)gqlHelpersCls);
        NSArray<NSString *> *sels = @[
            @"facebookStyleUserAgent:",
            @"facebookStyleUserAgentWithUnprocessedLanguage:",
            @"waffleStyleUserAgent:",
            @"inAppSupportStyleUserAgent:",
            @"pitaStyleUserAgent:"
        ];
        for (NSString *s in sels) {
            SEL sel = NSSelectorFromString(s);
            if (waimmortal_resolveClassMethod(gqlHelpersCls, sel)) {
                waimmortal_hookUserAgentMethod1(meta, sel);
            }
        }
    }

    Class gqlUACls = NSClassFromString(@"WAGraphQLHTTPUserAgent");
    if (gqlUACls) {
        Class meta = object_getClass((id)gqlUACls);
        NSArray<NSString *> *sels = @[
            @"facebookStyleUserAgentWithAbProperties:",
            @"facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:",
            @"waffleStyleUserAgentWithAbProperties:",
            @"inAppSupportStyleUserAgentWithAbProperties:",
            @"pitaStyleUserAgentWithAbProperties:",
            @"wamoSubStyleUserAgentWithAbProperties:"
        ];
        for (NSString *s in sels) {
            SEL sel = NSSelectorFromString(s);
            if (waimmortal_resolveClassMethod(gqlUACls, sel)) {
                waimmortal_hookUserAgentMethod1(meta, sel);
            }
        }
    }

    // 3. Registration /v2/code jailbroken=1 & log uploader jailbreak flag suppression
    NSArray<NSString *> *regURLNames = @[
        @"_TtC14WARegistration24WARegistrationURLBuilder",
        @"WARegistrationURLBuilder"
    ];
    const char *codePrefix = "verificationCodeRequestURLWithBaseURL:method:jailbroken:";
    size_t codePrefixLen = strlen(codePrefix);
    for (NSString *clsName in regURLNames) {
        Class regURLCls = objc_getClass(clsName.UTF8String);
        if (!regURLCls) continue;
        unsigned int mCount = 0;
        Method *methods = class_copyMethodList(regURLCls, &mCount);
        if (!methods) continue;
        for (unsigned int mi = 0; mi < mCount; mi++) {
            Method cm = methods[mi];
            SEL codeSel = method_getName(cm);
            const char *selName = codeSel ? sel_getName(codeSel) : NULL;
            if (!selName || strncmp(selName, codePrefix, codePrefixLen) != 0) continue;
            unsigned int nArgs = method_getNumberOfArguments(cm);
            if (nArgs < 10 || nArgs > 16) continue;
            char ret[16] = {0}, a4[16] = {0};
            method_getReturnType(cm, ret, sizeof(ret));
            method_getArgumentType(cm, 4, a4, sizeof(a4));
            BOOL argsValid = (ret[0] == '@' && waimmortal_isBoolEncoding(a4[0]));
            for (unsigned int idx = 2; argsValid && idx < nArgs; idx++) {
                if (idx == 4) continue;
                char at[16] = {0};
                method_getArgumentType(cm, idx, at, sizeof(at));
                if (at[0] != '@') argsValid = NO;
            }
            if (!argsValid) continue;
            IMP orig = method_getImplementation(cm);
            IMP hook = NULL;
            if (nArgs == 10) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4);
                });
            } else if (nArgs == 11) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5);
                });
            } else if (nArgs == 12) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5, id x6) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5, x6);
                });
            } else if (nArgs == 13) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5, id x6, id x7) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5, x6, x7);
                });
            } else if (nArgs == 14) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5, id x6, id x7, id x8) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5, x6, x7, x8);
                });
            } else if (nArgs == 15) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5, id x6, id x7, id x8, id x9) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5, x6, x7, x8, x9);
                });
            } else if (nArgs == 16) {
                hook = imp_implementationWithBlock(^id(id r, id b, id m, BOOL jb, id x0, id x1, id x2, id x3, id x4, id x5, id x6, id x7, id x8, id x9, id x10) {
                    return ((id (*)(id, SEL, id, id, BOOL, id, id, id, id, id, id, id, id, id, id, id))orig)(r, codeSel, b, m, NO, x0, x1, x2, x3, x4, x5, x6, x7, x8, x9, x10);
                });
            }
            if (hook) {
                class_replaceMethod(regURLCls, codeSel, hook, method_getTypeEncoding(cm));
            }
        }
        free(methods);
    }

    Class logDepsCls = NSClassFromString(@"WALogUploaderContextDependencies");
    if (logDepsCls) {
        waimmortal_hookZeroArgBoolAlwaysNO(logDepsCls, NSSelectorFromString(@"isDeviceJailbroken"));
    }

    Class safeLogCls = NSClassFromString(@"WASafeModeLogUploaderDependencies");
    if (safeLogCls) {
        waimmortal_hookZeroArgBoolAlwaysNO(safeLogCls, NSSelectorFromString(@"isDeviceJailbroken"));

        SEL setJbSel = NSSelectorFromString(@"setDeviceJailbroken:");
        Method sjm = waimmortal_resolveInstanceMethod(safeLogCls, setJbSel);
        if (sjm && method_getNumberOfArguments(sjm) == 3) {
            char ret[16] = {0}, a2[16] = {0};
            method_getReturnType(sjm, ret, sizeof(ret));
            method_getArgumentType(sjm, 2, a2, sizeof(a2));
            if (ret[0] == 'v' && waimmortal_isBoolEncoding(a2[0])) {
                IMP orig = method_getImplementation(sjm);
                IMP hook = imp_implementationWithBlock(^(id receiver, BOOL jb) {
                    ((void (*)(id, SEL, BOOL))orig)(receiver, setJbSel, NO);
                });
                class_replaceMethod(safeLogCls, setJbSel, hook, method_getTypeEncoding(sjm));
            }
        }

        SEL initJbSel = NSSelectorFromString(@"initWithPreferences:currentProcessPreferences:notificationCenter:userLibraryDirectoryURL:primaryAccount:multiAccountEnabled:deviceJailbroken:");
        Method ijm = waimmortal_resolveInstanceMethod(safeLogCls, initJbSel);
        if (ijm && method_getNumberOfArguments(ijm) == 9) {
            char ret[16] = {0};
            method_getReturnType(ijm, ret, sizeof(ret));
            BOOL argsValid = (ret[0] == '@');
            for (unsigned int idx = 2; argsValid && idx < 6; idx++) {
                char at[16] = {0};
                method_getArgumentType(ijm, idx, at, sizeof(at));
                if (at[0] != '@') argsValid = NO;
            }
            for (unsigned int idx = 6; argsValid && idx < 9; idx++) {
                char at[16] = {0};
                method_getArgumentType(ijm, idx, at, sizeof(at));
                if (!waimmortal_isBoolEncoding(at[0])) argsValid = NO;
            }
            if (argsValid) {
                _orig_WASafeModeLogUploaderDependencies_init = method_getImplementation(ijm);
                class_replaceMethod(safeLogCls, initJbSel, (IMP)&_new_WASafeModeLogUploaderDependencies_init,
                                    method_getTypeEncoding(ijm));
            }
        }
    }

    // 4. Termination report OS version telemetry
    Class termCls = NSClassFromString(@"METATerminationReporterTerminationReportMetricData");
    if (termCls) {
        NSArray<NSString *> *verGetters = @[@"osVersion", @"nextOSVersion"];
        for (NSString *g in verGetters) {
            SEL gSel = NSSelectorFromString(g);
            Method gm = waimmortal_resolveInstanceMethod(termCls, gSel);
            if (gm && method_getNumberOfArguments(gm) == 2) {
                char ret[16] = {0};
                method_getReturnType(gm, ret, sizeof(ret));
                if (ret[0] == '@') {
                    IMP orig = method_getImplementation(gm);
                    IMP hook = imp_implementationWithBlock(^id(id receiver) {
                        id val = ((id (*)(id, SEL))orig)(receiver, gSel);
                        waimmortal_initSpoofConfig();
                        if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0 && (![g isEqualToString:@"nextOSVersion"] || val != nil)) {
                            return gNetworkOSVersion;
                        }
                        return val;
                    });
                    class_replaceMethod(termCls, gSel, hook, method_getTypeEncoding(gm));
                }
            }
        }

        SEL setNextSel = NSSelectorFromString(@"setNextOSVersion:");
        Method snm = waimmortal_resolveInstanceMethod(termCls, setNextSel);
        if (snm && method_getNumberOfArguments(snm) == 3) {
            char ret[16] = {0}, a2[16] = {0};
            method_getReturnType(snm, ret, sizeof(ret));
            method_getArgumentType(snm, 2, a2, sizeof(a2));
            if (ret[0] == 'v' && a2[0] == '@') {
                IMP orig = method_getImplementation(snm);
                IMP hook = imp_implementationWithBlock(^(id receiver, id nextVer) {
                    waimmortal_initSpoofConfig();
                    id rep = (gShouldSpoofNetwork && gNetworkOSVersion.length > 0 && nextVer != nil) ? gNetworkOSVersion : nextVer;
                    ((void (*)(id, SEL, id))orig)(receiver, setNextSel, rep);
                });
                class_replaceMethod(termCls, setNextSel, hook, method_getTypeEncoding(snm));
            }
        }
    }

    NSLog(@"[%s] Installed registration, App Attest, Tigon User-Agent, and integrity hooks", logTag);
}

static int _new_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen);
static int _new_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen);

// -------------------------------------------------------------
// Shared SystemVersion.plist, Dynamic Symbol & Core Runtime Hooks
// -------------------------------------------------------------
static NSData *gSystemVersionSnapshotData;
static char gSystemVersionSnapshotCStr[PATH_MAX] = {0};

static FILE *(*_orig_fopen)(const char *, const char *) = NULL;
static FILE *(*_orig_fopen_darwin_extsn)(const char *, const char *) = NULL;
static CFReadStreamRef (*_orig_CFReadStreamCreateWithFile)(CFAllocatorRef, CFURLRef) = NULL;

static BOOL waimmortal_isSystemVersionPath(id pathOrURL) {
    NSString *p = nil;
    if ([pathOrURL isKindOfClass:[NSURL class]]) {
        NSURL *u = (NSURL *)pathOrURL;
        if (!u.isFileURL) return NO;
        p = u.path;
    } else if ([pathOrURL isKindOfClass:[NSString class]]) {
        p = (NSString *)pathOrURL;
    }
    if (!p.length || [p rangeOfString:@"SystemVersion.plist" options:(NSCaseInsensitiveSearch | NSLiteralSearch)].location == NSNotFound) return NO;
    return [[p stringByStandardizingPath] isEqualToString:@"/System/Library/CoreServices/SystemVersion.plist"];
}

static NSDictionary *waimmortal_rewriteSystemVersionDict(NSDictionary *dict) {
    if (![dict isKindOfClass:[NSDictionary class]]) return dict;
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork) return dict;
    NSMutableDictionary *mut = [dict mutableCopy];
    mut[@"ProductBuildVersion"] = gNetworkOSBuild;
    return [dict isKindOfClass:[NSMutableDictionary class]] ? mut : [mut copy];
}

static NSData *waimmortal_rewriteSystemVersionData(NSData *data, id pathOrURL) {
    if (!data || !waimmortal_isSystemVersionPath(pathOrURL)) return data;
    if (gSystemVersionSnapshotData) {
        return [data isKindOfClass:[NSMutableData class]] ? [gSystemVersionSnapshotData mutableCopy] : gSystemVersionSnapshotData;
    }
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed) : nil;
    NSData *outData = (rewritten && rewritten != parsed) ? [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil] : nil;
    if (!outData) return data;
    return [data isKindOfClass:[NSMutableData class]] ? [outData mutableCopy] : outData;
}

static void waimmortal_prepareSystemVersionSnapshot(void) {
    if (!gShouldSpoofNetwork) return;
    NSData *data = [NSData dataWithContentsOfFile:@"/System/Library/CoreServices/SystemVersion.plist"];
    if (!data) return;
    NSPropertyListFormat fmt = NSPropertyListXMLFormat_v1_0;
    id parsed = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListImmutable format:&fmt error:nil];
    NSDictionary *rewritten = [parsed isKindOfClass:[NSDictionary class]] ? waimmortal_rewriteSystemVersionDict(parsed) : nil;
    if (!rewritten || rewritten == parsed) return;
    NSData *outData = [NSPropertyListSerialization dataWithPropertyList:rewritten format:fmt options:0 error:nil];
    if (!outData) return;
    gSystemVersionSnapshotData = outData;
    NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    if (!appSupport.length) return;
    NSString *dir = [appSupport stringByAppendingPathComponent:@"WAImmortal"];
    NSString *path = [dir stringByAppendingPathComponent:@"SystemVersion.plist"];
    if ([[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil] &&
        [outData writeToFile:path options:(NSDataWritingAtomic | NSDataWritingFileProtectionNone) error:nil]) {
        chmod(path.fileSystemRepresentation, 0644);
        NSURL *snapshotURL = [NSURL fileURLWithPath:path];
        [snapshotURL setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
        snprintf(gSystemVersionSnapshotCStr, sizeof(gSystemVersionSnapshotCStr), "%s", path.fileSystemRepresentation);
    }
}

static BOOL waimmortal_isSystemVersionCPath(const char *path) {
    if (!path) return NO;
    static const char kTarget[] = "/System/Library/CoreServices/SystemVersion.plist";
    const char *p = path;
    const char *t = kTarget;
    while (*p && *t) {
        if (*p == '/') {
            if (*t != '/') return NO;
            while (*p == '/' || (p[0] == '.' && p[1] == '/')) {
                p += (*p == '/') ? 1 : 2;
            }
            t++;
            continue;
        }
        if (*p != *t) return NO;
        p++;
        t++;
    }
    return *p == '\0' && *t == '\0';
}

static FILE *waimmortal_redirectFopen(const char *path, const char *mode, FILE *(*origFn)(const char *, const char *)) {
    FILE *(*fn)(const char *, const char *) = origFn ?: fopen;
    if (gSystemVersionSnapshotCStr[0] != '\0' && path && mode && mode[0] == 'r' && !strchr(mode, '+')) {
        if (waimmortal_isSystemVersionCPath(path)) {
            FILE *file = fn(gSystemVersionSnapshotCStr, mode);
            if (file) return file;
        }
    }
    return fn(path, mode);
}

static FILE *_new_fopen(const char *path, const char *mode) {
    return waimmortal_redirectFopen(path, mode, _orig_fopen);
}

static FILE *_new_fopen_darwin_extsn(const char *path, const char *mode) {
    return waimmortal_redirectFopen(path, mode, _orig_fopen_darwin_extsn ?: _orig_fopen);
}

static CFReadStreamRef _new_CFReadStreamCreateWithFile(CFAllocatorRef alloc, CFURLRef url) {
    if (gSystemVersionSnapshotData && url && waimmortal_isSystemVersionPath((__bridge NSURL *)url)) {
        // The immutable backing data outlives the stream.
        CFReadStreamRef stream = CFReadStreamCreateWithBytesNoCopy(alloc, gSystemVersionSnapshotData.bytes,
            (CFIndex)gSystemVersionSnapshotData.length, kCFAllocatorNull);
        if (stream) return stream;
    }
    return (_orig_CFReadStreamCreateWithFile ?: CFReadStreamCreateWithFile)(alloc, url);
}

static NSString * (*_orig_WASystemVersion)(void);
static NSString * (*_orig_WASystemVersionFromOSVersion)(NSOperatingSystemVersion);
static NSString * (*_orig_WABuildHTTPUserAgentString)(void);

static NSDate *_new_FarFutureDate(void) {
    return [NSDate distantFuture];
}

static BOOL _new_ReturnNO(void) {
    return NO;
}

static NSString *_new_WASystemVersion(void) {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork && _orig_WASystemVersion) {
        return _orig_WASystemVersion();
    }
    return gNetworkOSVersion;
}

static NSString *_new_WASystemVersionFromOSVersion(NSOperatingSystemVersion version) {
    waimmortal_initSpoofConfig();
    if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0) {
        BOOL matchesReal = (version.majorVersion == gRealMajor &&
                            version.minorVersion == gRealMinor &&
                            version.patchVersion == gRealPatch);
        if (matchesReal) {
            return gNetworkOSVersion;
        }
    }
    if (_orig_WASystemVersionFromOSVersion) {
        return _orig_WASystemVersionFromOSVersion(version);
    }
    if (version.patchVersion > 0) {
        return [NSString stringWithFormat:@"%ld.%ld.%ld",
                (long)version.majorVersion, (long)version.minorVersion, (long)version.patchVersion];
    }
    return [NSString stringWithFormat:@"%ld.%ld",
            (long)version.majorVersion, (long)version.minorVersion];
}

static NSString *_new_WABuildHTTPUserAgentString(void) {
    NSString *ua = _orig_WABuildHTTPUserAgentString ? _orig_WABuildHTTPUserAgentString() : nil;
    return waimmortal_rewriteUserAgentString(ua);
}

static BOOL _new_PresentDeviceNotSupported(id arg0) {
    return NO;
}

static BOOL _new_PresentJailbrokenNotSupported(id arg0, void (^completion)(void), id arg2) {
    return NO;
}

static void waimmortal_installClientPayloadHooks(const char *logTag) {
    if (!gShouldSpoofNetwork || !gNetworkOSVersion.length || !gNetworkOSBuild.length) return;
    Class cls = NSClassFromString(@"WAPBClientPayload_UserAgent");
    if (!cls) return;

    NSArray<NSString *> *fields = @[@"osVersion", @"osBuildNumber"];
    NSArray<NSString *> *setters = @[@"setOsVersion:", @"setOsBuildNumber:"];
    NSArray<NSString *> *values = @[gNetworkOSVersion, gNetworkOSBuild];

    for (NSUInteger i = 0; i < fields.count; i++) {
        NSString *field = fields[i];
        objc_property_t prop = class_getProperty(cls, field.UTF8String);
        const char *attrs = prop ? property_getAttributes(prop) : NULL;
        if (!attrs || !strstr(attrs, "T@\"NSString\"")) continue;

        SEL setter = NSSelectorFromString(setters[i]);
        Method sm = waimmortal_resolveInstanceMethod(cls, setter);
        SEL getter = NSSelectorFromString(field);
        Method gm = waimmortal_resolveInstanceMethod(cls, getter);

        if (!sm || !gm || method_getNumberOfArguments(sm) != 3 || method_getNumberOfArguments(gm) != 2) continue;
        char sRet[16] = {0}, sArg[16] = {0}, gRet[16] = {0};
        method_getReturnType(sm, sRet, sizeof(sRet));
        method_getArgumentType(sm, 2, sArg, sizeof(sArg));
        method_getReturnType(gm, gRet, sizeof(gRet));
        if (sRet[0] != 'v' || sArg[0] != '@' || gRet[0] != '@') continue;

        NSString *rep = values[i];
        IMP origSet = method_getImplementation(sm);
        IMP hookSet = imp_implementationWithBlock(^(id receiver, id val) {
            ((void(*)(id, SEL, id))origSet)(receiver, setter, rep);
        });
        class_replaceMethod(cls, setter, hookSet, method_getTypeEncoding(sm));

        IMP origGet = method_getImplementation(gm);
        IMP hookGet = imp_implementationWithBlock(^id(id receiver) {
            if (!i) WAI_OBSERVE(WAPBClientPayload_UserAgent, getter);
            (void)((id(*)(id, SEL))origGet)(receiver, getter);
            return rep;
        });
        class_replaceMethod(cls, getter, hookGet, method_getTypeEncoding(gm));
        NSLog(@"[%s] Hooked WAPBClientPayload_UserAgent.%@", logTag, field);
    }
}

static BOOL _new_DisableOpticCallCameraOnLegacyIOS(id receiver, SEL _cmd) {
    WAI_OBSERVE(WAABProperties, _cmd);
    return NO;
}

// WhatsApp 26.x's Swift WACameraOptic / OpticImageSourceSupport pipeline relies on iOS 17's
// AVCaptureDeviceRotationCoordinator. On iOS 15-16 its fallback ImageSource rotation flips the
// front camera vertically on video calls, so keep video calls on WACallOCVideoCaptureView.
static void waimmortal_installLegacyCallCameraFix(const char *logTag) {
    waimmortal_initSpoofConfig();
    if (gRealMajor <= 0 || gRealMajor >= 17) return;

    Class cls = NSClassFromString(@"WAABProperties");
    if (!cls) return;

    SEL sel = NSSelectorFromString(@"enable_calling_optic_camera_ios");
    Method m = waimmortal_resolveInstanceMethod(cls, sel);
    if (!m || method_getNumberOfArguments(m) != 2) return;

    char retType[16] = {0};
    method_getReturnType(m, retType, sizeof(retType));
    if (retType[0] != 'B' && retType[0] != 'c') return;

    class_replaceMethod(cls, sel, (IMP)&_new_DisableOpticCallCameraOnLegacyIOS, method_getTypeEncoding(m));
    NSLog(@"[%s] Disabled broken pre-iOS 17 Optic call camera pipeline on iOS %ld", logTag, (long)gRealMajor);
}

// Sideload Keychain entitlement fallback: when signed with a regular Apple Developer certificate,
// WhatsApp's hardcoded Meta keychain access groups (57T9237FN3.*, UKFA9XBX6K.*, group.net.whatsapp.*)
// fail with errSecMissingEntitlement (-34018), breaking companion QR code generation and registration.
// Original calls run unmodified first so jailbroken, TrollStore and App Store installs stay untouched.
static OSStatus (*_orig_SecItemAdd)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*_orig_SecItemCopyMatching)(CFDictionaryRef, CFTypeRef *);
static OSStatus (*_orig_SecItemUpdate)(CFDictionaryRef, CFDictionaryRef);
static OSStatus (*_orig_SecItemDelete)(CFDictionaryRef);
static SecKeyRef (*_orig_SecKeyCreateRandomKey)(CFDictionaryRef, CFErrorRef *);
static OSStatus (*_orig_SecKeyGeneratePair)(CFDictionaryRef, SecKeyRef *, SecKeyRef *);

static CFDictionaryRef waimmortal_copySanitizedSecDict(CFDictionaryRef dict, BOOL stripSync, BOOL *outModified) {
    if (outModified) *outModified = NO;
    if (!dict) return NULL;

    BOOL hasAccessGroup = CFDictionaryContainsKey(dict, kSecAttrAccessGroup);
    BOOL hasSync = stripSync && CFDictionaryContainsKey(dict, kSecAttrSynchronizable);

    CFDictionaryRef newPriv = NULL;
    CFDictionaryRef newPub = NULL;
    BOOL privMod = NO;
    BOOL pubMod = NO;

    const void *rawPriv = CFDictionaryGetValue(dict, kSecPrivateKeyAttrs);
    if (rawPriv && CFGetTypeID(rawPriv) == CFDictionaryGetTypeID()) {
        newPriv = waimmortal_copySanitizedSecDict((CFDictionaryRef)rawPriv, stripSync, &privMod);
    }
    const void *rawPub = CFDictionaryGetValue(dict, kSecPublicKeyAttrs);
    if (rawPub && CFGetTypeID(rawPub) == CFDictionaryGetTypeID()) {
        newPub = waimmortal_copySanitizedSecDict((CFDictionaryRef)rawPub, stripSync, &pubMod);
    }

    if (!hasAccessGroup && !hasSync && !privMod && !pubMod) {
        if (newPriv) CFRelease(newPriv);
        if (newPub) CFRelease(newPub);
        return NULL;
    }

    CFMutableDictionaryRef mut = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, dict);
    if (!mut) {
        if (newPriv) CFRelease(newPriv);
        if (newPub) CFRelease(newPub);
        return NULL;
    }
    if (hasAccessGroup) {
        CFDictionaryRemoveValue(mut, kSecAttrAccessGroup);
    }
    if (hasSync) {
        CFDictionaryRemoveValue(mut, kSecAttrSynchronizable);
    }
    if (privMod && newPriv) {
        CFDictionarySetValue(mut, kSecPrivateKeyAttrs, newPriv);
    }
    if (pubMod && newPub) {
        CFDictionarySetValue(mut, kSecPublicKeyAttrs, newPub);
    }
    if (newPriv) CFRelease(newPriv);
    if (newPub) CFRelease(newPub);
    if (outModified) *outModified = YES;
    return mut;
}

static OSStatus _new_SecItemAdd(CFDictionaryRef attributes, CFTypeRef *result) {
    OSStatus (*fn)(CFDictionaryRef, CFTypeRef *) = _orig_SecItemAdd ?: &SecItemAdd;
    OSStatus st = fn(attributes, result);
    if (st != errSecMissingEntitlement || !attributes) return st;

    BOOL mod = NO;
    CFDictionaryRef s1 = waimmortal_copySanitizedSecDict(attributes, NO, &mod);
    if (mod && s1) {
        st = fn(s1, result);
        CFRelease(s1);
    }
    if (st == errSecMissingEntitlement) {
        CFDictionaryRef s2 = waimmortal_copySanitizedSecDict(attributes, YES, &mod);
        if (mod && s2) {
            st = fn(s2, result);
            CFRelease(s2);
        }
    }
    return st;
}

static OSStatus _new_SecItemCopyMatching(CFDictionaryRef query, CFTypeRef *result) {
    OSStatus (*fn)(CFDictionaryRef, CFTypeRef *) = _orig_SecItemCopyMatching ?: &SecItemCopyMatching;
    OSStatus st = fn(query, result);
    if (st != errSecMissingEntitlement || !query) return st;

    BOOL mod = NO;
    CFDictionaryRef s1 = waimmortal_copySanitizedSecDict(query, NO, &mod);
    if (mod && s1) {
        st = fn(s1, result);
        CFRelease(s1);
    }
    if (st == errSecMissingEntitlement) {
        CFDictionaryRef s2 = waimmortal_copySanitizedSecDict(query, YES, &mod);
        if (mod && s2) {
            st = fn(s2, result);
            CFRelease(s2);
        }
    }
    return st;
}

static OSStatus _new_SecItemUpdate(CFDictionaryRef query, CFDictionaryRef attributesToUpdate) {
    OSStatus (*fn)(CFDictionaryRef, CFDictionaryRef) = _orig_SecItemUpdate ?: &SecItemUpdate;
    OSStatus st = fn(query, attributesToUpdate);
    if (st != errSecMissingEntitlement) return st;

    BOOL qMod = NO, aMod = NO;
    CFDictionaryRef sq1 = waimmortal_copySanitizedSecDict(query, NO, &qMod);
    CFDictionaryRef sa1 = waimmortal_copySanitizedSecDict(attributesToUpdate, NO, &aMod);
    if (qMod || aMod) {
        st = fn(sq1 ?: query, sa1 ?: attributesToUpdate);
    }
    if (sq1) CFRelease(sq1);
    if (sa1) CFRelease(sa1);

    if (st == errSecMissingEntitlement) {
        qMod = NO; aMod = NO;
        CFDictionaryRef sq2 = waimmortal_copySanitizedSecDict(query, YES, &qMod);
        CFDictionaryRef sa2 = waimmortal_copySanitizedSecDict(attributesToUpdate, YES, &aMod);
        if (qMod || aMod) {
            st = fn(sq2 ?: query, sa2 ?: attributesToUpdate);
        }
        if (sq2) CFRelease(sq2);
        if (sa2) CFRelease(sa2);
    }
    return st;
}

static OSStatus _new_SecItemDelete(CFDictionaryRef query) {
    OSStatus (*fn)(CFDictionaryRef) = _orig_SecItemDelete ?: &SecItemDelete;
    OSStatus st = fn(query);
    if (st != errSecMissingEntitlement || !query) return st;

    BOOL mod = NO;
    CFDictionaryRef s1 = waimmortal_copySanitizedSecDict(query, NO, &mod);
    if (mod && s1) {
        st = fn(s1);
        CFRelease(s1);
    }
    if (st == errSecMissingEntitlement) {
        CFDictionaryRef s2 = waimmortal_copySanitizedSecDict(query, YES, &mod);
        if (mod && s2) {
            st = fn(s2);
            CFRelease(s2);
        }
    }
    return st;
}

static SecKeyRef _new_SecKeyCreateRandomKey(CFDictionaryRef parameters, CFErrorRef *error) {
    SecKeyRef (*fn)(CFDictionaryRef, CFErrorRef *) = _orig_SecKeyCreateRandomKey ?: &SecKeyCreateRandomKey;
    CFErrorRef localErr = NULL;
    SecKeyRef key = fn(parameters, &localErr);
    if (!key && parameters && localErr && CFErrorGetCode(localErr) == errSecMissingEntitlement) {
        BOOL mod = NO;
        CFDictionaryRef s1 = waimmortal_copySanitizedSecDict(parameters, NO, &mod);
        if (mod && s1) {
            CFRelease(localErr);
            localErr = NULL;
            key = fn(s1, &localErr);
            CFRelease(s1);
        }
        if (!key && localErr && CFErrorGetCode(localErr) == errSecMissingEntitlement) {
            CFDictionaryRef s2 = waimmortal_copySanitizedSecDict(parameters, YES, &mod);
            if (mod && s2) {
                CFRelease(localErr);
                localErr = NULL;
                key = fn(s2, &localErr);
                CFRelease(s2);
            }
        }
    }
    if (error) {
        *error = localErr;
    } else if (localErr) {
        CFRelease(localErr);
    }
    return key;
}

static OSStatus _new_SecKeyGeneratePair(CFDictionaryRef parameters, SecKeyRef *publicKey, SecKeyRef *privateKey) {
    OSStatus (*fn)(CFDictionaryRef, SecKeyRef *, SecKeyRef *) = _orig_SecKeyGeneratePair ?: &SecKeyGeneratePair;
    OSStatus st = fn(parameters, publicKey, privateKey);
    if (st != errSecMissingEntitlement || !parameters) return st;

    BOOL mod = NO;
    CFDictionaryRef s1 = waimmortal_copySanitizedSecDict(parameters, NO, &mod);
    if (mod && s1) {
        st = fn(s1, publicKey, privateKey);
        CFRelease(s1);
    }
    if (st == errSecMissingEntitlement) {
        CFDictionaryRef s2 = waimmortal_copySanitizedSecDict(parameters, YES, &mod);
        if (mod && s2) {
            st = fn(s2, publicKey, privateKey);
            CFRelease(s2);
        }
    }
    return st;
}

static void waimmortal_prepareCoreRuntime(const char *logTag) {
    waimmortal_initSpoofConfig();
    waimmortal_prepareSystemVersionSnapshot();

    // Detect regular developer-certificate sideloading before CoreHooks hooks NSFileManager.
    NSBundle *mainBundle = [NSBundle mainBundle];
    NSString *bid = [mainBundle bundleIdentifier] ?: @"";
    BOOL officialBID = ([bid isEqualToString:@"net.whatsapp.WhatsApp"] ||
                        [bid isEqualToString:@"net.whatsapp.WhatsAppSMB"]);
    NSString *exeName = [mainBundle objectForInfoDictionaryKey:@"CFBundleExecutable"] ?: @"";
    NSString *primaryGroup = ([bid isEqualToString:@"net.whatsapp.WhatsAppSMB"] ||
                              [exeName rangeOfString:@"SMB" options:NSCaseInsensitiveSearch].location != NSNotFound)
        ? @"group.net.whatsapp.WhatsAppSMB.shared"
        : @"group.net.whatsapp.WhatsApp.shared";
    NSURL *realGroupURL = [[NSFileManager defaultManager] containerURLForSecurityApplicationGroupIdentifier:primaryGroup];
    gIsSideloadedEnv = (!officialBID || realGroupURL == nil);
    if (gIsSideloadedEnv) {
        NSLog(@"[%s] Sideloaded environment detected (bundleID=%@, primaryGroup=%@); enabling Keychain/AppGroup/AppAttest compatibility",
              logTag, bid, realGroupURL ? @"ok" : @"missing");
    }

    NSString *bundlePath = [mainBundle bundlePath];
    NSString *sharedModulesPath = [bundlePath stringByAppendingPathComponent:@"Frameworks/SharedModules.framework/SharedModules"];
    if (!dlopen([sharedModulesPath UTF8String], RTLD_LAZY)) {
        NSLog(@"[%s] SharedModules could not be loaded: %s", logTag, dlerror());
    }
}

static void waimmortal_installCoreRuntimeHooks(const char *logTag) {
    waimmortal_installClientPayloadHooks(logTag);
    waimmortal_installLegacyCallCameraFix(logTag);
    waimmortal_installRegistrationAndIntegrityHooks(logTag);

    _orig_sysctlbyname = (int (*)(const char *, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctlbyname");
    _orig_sysctl = (int (*)(int *, u_int, void *, size_t *, void *, size_t))dlsym(RTLD_NEXT, "sysctl");
    _orig_fopen = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "fopen");
    _orig_fopen_darwin_extsn = (FILE *(*)(const char *, const char *))dlsym(RTLD_NEXT, "fopen$DARWIN_EXTSN") ?: _orig_fopen;
    _orig_CFReadStreamCreateWithFile = (CFReadStreamRef (*)(CFAllocatorRef, CFURLRef))dlsym(RTLD_NEXT, "CFReadStreamCreateWithFile");
    _orig_WASystemVersion = (NSString *(*)(void))dlsym(RTLD_DEFAULT, "WASystemVersion");
    _orig_WASystemVersionFromOSVersion = (NSString *(*)(NSOperatingSystemVersion))dlsym(RTLD_DEFAULT, "WASystemVersionFromOSVersion");
    _orig_WABuildHTTPUserAgentString = (NSString *(*)(void))dlsym(RTLD_DEFAULT, "WABuildHTTPUserAgentString");
    _orig_METAOSGetVersionString = (NSString *(*)(void))dlsym(RTLD_DEFAULT, "METAOSGetVersionString");
    _orig_SecItemAdd = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemAdd") ?: &SecItemAdd;
    _orig_SecItemCopyMatching = (OSStatus (*)(CFDictionaryRef, CFTypeRef *))dlsym(RTLD_NEXT, "SecItemCopyMatching") ?: &SecItemCopyMatching;
    _orig_SecItemUpdate = (OSStatus (*)(CFDictionaryRef, CFDictionaryRef))dlsym(RTLD_NEXT, "SecItemUpdate") ?: &SecItemUpdate;
    _orig_SecItemDelete = (OSStatus (*)(CFDictionaryRef))dlsym(RTLD_NEXT, "SecItemDelete") ?: &SecItemDelete;
    _orig_SecKeyCreateRandomKey = (SecKeyRef (*)(CFDictionaryRef, CFErrorRef *))dlsym(RTLD_NEXT, "SecKeyCreateRandomKey") ?: &SecKeyCreateRandomKey;
    _orig_SecKeyGeneratePair = (OSStatus (*)(CFDictionaryRef, SecKeyRef *, SecKeyRef *))dlsym(RTLD_NEXT, "SecKeyGeneratePair") ?: &SecKeyGeneratePair;

    WAHookFnPtr inlineHook = NULL;
#ifdef WAIMMORTAL_JAILED
    inlineHook = (WAHookFnPtr)dlsym(RTLD_DEFAULT, "MSHookFunction");
#else
    inlineHook = (WAHookFnPtr)&MSHookFunction;
#endif

    if (inlineHook) {
        waimmortal_safelyHookSymbol("sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname, inlineHook, logTag);
        waimmortal_safelyHookSymbol("sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl, inlineHook, logTag);
        void *fopenSym = dlsym(RTLD_DEFAULT, "fopen");
        void *fopenExtsnSym = dlsym(RTLD_DEFAULT, "fopen$DARWIN_EXTSN");
        waimmortal_safelyHookSymbol("fopen", (void *)&_new_fopen, (void **)&_orig_fopen, inlineHook, logTag);
        if (fopenExtsnSym && fopenExtsnSym != fopenSym) {
            waimmortal_safelyHookSymbol("fopen$DARWIN_EXTSN", (void *)&_new_fopen_darwin_extsn, (void **)&_orig_fopen_darwin_extsn, inlineHook, logTag);
        } else {
            _orig_fopen_darwin_extsn = _orig_fopen;
        }
        waimmortal_safelyHookSymbol("CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WABuildHTTPUserAgentString", (void *)&_new_WABuildHTTPUserAgentString, (void **)&_orig_WABuildHTTPUserAgentString, inlineHook, logTag);
        waimmortal_safelyHookSymbol("METAOSGetVersionString", (void *)&_new_METAOSGetVersionString, (void **)&_orig_METAOSGetVersionString, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecItemAdd", (void *)&_new_SecItemAdd, (void **)&_orig_SecItemAdd, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecItemCopyMatching", (void *)&_new_SecItemCopyMatching, (void **)&_orig_SecItemCopyMatching, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecItemUpdate", (void *)&_new_SecItemUpdate, (void **)&_orig_SecItemUpdate, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecItemDelete", (void *)&_new_SecItemDelete, (void **)&_orig_SecItemDelete, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecKeyCreateRandomKey", (void *)&_new_SecKeyCreateRandomKey, (void **)&_orig_SecKeyCreateRandomKey, inlineHook, logTag);
        waimmortal_safelyHookSymbol("SecKeyGeneratePair", (void *)&_new_SecKeyGeneratePair, (void **)&_orig_SecKeyGeneratePair, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WADeferredCheckMethodExistsInClass", (void *)&_new_WADeferredCheckMethodExistsInClass, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAGetIsDeviceJailbroken", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WADeferredCheckMethodExistsInClassFastCheck", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("METADeviceAppearsJailbroken", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAAppExpirationDate", (void *)&_new_FarFutureDate, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, NULL, inlineHook, logTag);
        waimmortal_safelyHookSymbol("WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, NULL, inlineHook, logTag);
    } else {
        NSLog(@"[%s] MSHookFunction unavailable; relying on GOT rebinding only", logTag);
    }

    struct waimmortal_rebinding rebindings[] = {
        {"sysctlbyname", (void *)&_new_sysctlbyname, (void **)&_orig_sysctlbyname},
        {"sysctl", (void *)&_new_sysctl, (void **)&_orig_sysctl},
        {"fopen", (void *)&_new_fopen, (void **)&_orig_fopen},
        {"fopen$DARWIN_EXTSN", (void *)&_new_fopen_darwin_extsn, (void **)&_orig_fopen_darwin_extsn},
        {"CFReadStreamCreateWithFile", (void *)&_new_CFReadStreamCreateWithFile, (void **)&_orig_CFReadStreamCreateWithFile},
        {"WASystemVersion", (void *)&_new_WASystemVersion, (void **)&_orig_WASystemVersion},
        {"WASystemVersionFromOSVersion", (void *)&_new_WASystemVersionFromOSVersion, (void **)&_orig_WASystemVersionFromOSVersion},
        {"WABuildHTTPUserAgentString", (void *)&_new_WABuildHTTPUserAgentString, (void **)&_orig_WABuildHTTPUserAgentString},
        {"METAOSGetVersionString", (void *)&_new_METAOSGetVersionString, (void **)&_orig_METAOSGetVersionString},
        {"SecItemAdd", (void *)&_new_SecItemAdd, (void **)&_orig_SecItemAdd},
        {"SecItemCopyMatching", (void *)&_new_SecItemCopyMatching, (void **)&_orig_SecItemCopyMatching},
        {"SecItemUpdate", (void *)&_new_SecItemUpdate, (void **)&_orig_SecItemUpdate},
        {"SecItemDelete", (void *)&_new_SecItemDelete, (void **)&_orig_SecItemDelete},
        {"SecKeyCreateRandomKey", (void *)&_new_SecKeyCreateRandomKey, (void **)&_orig_SecKeyCreateRandomKey},
        {"SecKeyGeneratePair", (void *)&_new_SecKeyGeneratePair, (void **)&_orig_SecKeyGeneratePair},
        {"WADeferredCheckMethodExistsInClass", (void *)&_new_WADeferredCheckMethodExistsInClass, NULL},
        {"WAGetIsDeviceJailbroken", (void *)&_new_ReturnNO, NULL},
        {"WADeferredCheckMethodExistsInClassFastCheck", (void *)&_new_ReturnNO, NULL},
        {"METADeviceAppearsJailbroken", (void *)&_new_ReturnNO, NULL},
        {"WADeprecatedPlatformCutOffDate", (void *)&_new_FarFutureDate, NULL},
        {"WAIsAfterDeprecatedPlatformCutoffDate", (void *)&_new_ReturnNO, NULL},
        {"WAIsPlatformDeprecated", (void *)&_new_ReturnNO, NULL},
        {"WAShouldShowPlatformDeprecationNags", (void *)&_new_ReturnNO, NULL},
        {"WAAppExpirationDate", (void *)&_new_FarFutureDate, NULL},
        {"WAPresentDeviceNotSupportedAlertViewIfNeeded", (void *)&_new_PresentDeviceNotSupported, NULL},
        {"WAPresentJailbrokenDeviceNotSupportedAlertViewIfNeededWithCompletion", (void *)&_new_PresentJailbrokenNotSupported, NULL}
    };
    atomic_thread_fence(memory_order_release);
    waimmortal_rebind_symbols(rebindings, sizeof(rebindings) / sizeof(rebindings[0]));

    NSLog(@"[%s] Active spoof: network=%@ (%@), runtime=%@ (%@)", logTag, gNetworkOSVersion, gNetworkOSBuild, gRealVersionStr, gDeviceMachine);
}

// Keep these pure-C sysctl wrappers at the end of this header (tests/test_sysctl.py slices from here to EOF).
static int waimmortal_writeSysctlString(const char *str, void *oldp, size_t *oldlenp) {
    if (!oldlenp) {
        errno = EFAULT;
        return -1;
    }
    size_t len = strlen(str) + 1;
    if (!oldp) {
        *oldlenp = len;
        return 0;
    }
    size_t copied = (*oldlenp < len) ? *oldlenp : len;
    memcpy(oldp, str, copied);
    *oldlenp = copied;
    if (copied < len) {
        errno = ENOMEM;
        return -1;
    }
    return 0;
}

static int _new_sysctl(int *name, u_int namelen, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (gShouldSpoofNetwork && !newp && newlen == 0 && name && gBuildVersionMIBLen &&
        namelen == gBuildVersionMIBLen && !memcmp(name, gBuildVersionMIB, namelen * sizeof(int)))
        return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
    return (_orig_sysctl ?: sysctl)(name, namelen, oldp, oldlenp, newp, newlen);
}

static int _new_sysctlbyname(const char *name, void *oldp, size_t *oldlenp, void *newp, size_t newlen) {
    if (gShouldSpoofNetwork && !newp && newlen == 0 && name && !strcmp(name, "kern.osversion"))
        return waimmortal_writeSysctlString(gNetworkOSBuildCStr, oldp, oldlenp);
    return (_orig_sysctlbyname ?: sysctlbyname)(name, oldp, oldlenp, newp, newlen);
}
