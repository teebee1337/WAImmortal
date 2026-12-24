#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif
#import "../WAImmortal/JailedHook.h"
#import "../WAImmortal/WAImmortalShared.h"
#import "../WAImmortal/WABannerHelpers.h"
#include <os/lock.h>
#ifndef WAIMMORTAL_JAILED
#include <substrate.h>
#endif
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <stdio.h>
#include <limits.h>
#include <string.h>
#include <errno.h>
#include <time.h>

#define WAIMMORTAL_LITE 1
static NSInteger waimmortal_configuredProfile(void) { return 0; }
#import "../WAImmortal/WAVersionRuntime.h"

extern void waimmortal_initCoreHooks(void);

BOOL waimmortal_shouldHideOSUpdateBanner(void) {
    return YES;
}

BOOL waimmortal_isNetworkSpoofActive(void) {
    waimmortal_initSpoofConfig();
    return gShouldSpoofNetwork;
}

NSString *waimmortal_activeNetworkOSVersion(void) {
    waimmortal_initSpoofConfig();
    return gNetworkOSVersion ?: @"Unknown";
}

NSString *waimmortal_activeNetworkOSBuild(void) {
    waimmortal_initSpoofConfig();
    return gNetworkOSBuild ?: @"Unknown";
}

NSString *waimmortal_activeRuntimeOSVersion(void) {
    waimmortal_initSpoofConfig();
    return gRealVersionStr ?: @"Unknown";
}

NSString *waimmortal_coreRealMajorMinor(void) {
    waimmortal_initSpoofConfig();
    return [NSString stringWithFormat:@"%ld.%ld", (long)gRealMajor, (long)gRealMinor];
}

BOOL waimmortal_coreIsSystemVersionPath(id pathOrURL) {
    return waimmortal_isSystemVersionPath(pathOrURL);
}

NSDictionary *waimmortal_coreRewriteSystemVersionDict(NSDictionary *dict) {
    return waimmortal_rewriteSystemVersionDict(dict);
}

NSData *waimmortal_coreRewriteSystemVersionData(NSData *data, id pathOrURL) {
    return waimmortal_rewriteSystemVersionData(data, pathOrURL);
}

// -------------------------------------------------------------
// 1. Core SystemVersion / Expiry / Banner Hooks (shared in CoreHooks.x)
// -------------------------------------------------------------

// -------------------------------------------------------------
// 3. UI Deprecation Warning Modal / Alert & Banner Suppression
// -------------------------------------------------------------
// didMoveToWindow runs for every view in the app: decide "banner-like class?" once per class.
static CFMutableDictionaryRef gWAIBannerClassCache = NULL;
static os_unfair_lock gWAIBannerClassLock = OS_UNFAIR_LOCK_INIT;

static BOOL waimmortal_isBannerLikeClass(Class cls) {
    if (!cls) return NO;
    os_unfair_lock_lock(&gWAIBannerClassLock);
    if (!gWAIBannerClassCache) gWAIBannerClassCache = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, NULL, NULL);
    uintptr_t cached = (uintptr_t)CFDictionaryGetValue(gWAIBannerClassCache, (__bridge const void *)cls);
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    if (cached) return cached == 2;
    NSString *cName = NSStringFromClass(cls);
    BOOL banner = [cName containsString:@"Banner"] || [cName containsString:@"Notice"] || [cName containsString:@"Promotion"];
    os_unfair_lock_lock(&gWAIBannerClassLock);
    CFDictionarySetValue(gWAIBannerClassCache, (__bridge const void *)cls, (const void *)(uintptr_t)(banner ? 2 : 1));
    os_unfair_lock_unlock(&gWAIBannerClassLock);
    return banner;
}

static void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth) {
    if (!v || depth > 8) return;
    if ([v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }
    if ([v isKindOfClass:[UITableView class]]) {
        UITableView *tv = (UITableView *)v;
        waimmortal_collapseOSUpdateTableHeader(tv);
        // Walk existing subviews without touching tv.visibleCells (which forces UITableView layout mid-layout).
        for (UIView *sub in tv.subviews) {
            waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
        }
        return;
    }
    if ([v isKindOfClass:[UITableViewCell class]]) {
        if (waimmortal_isBannerLikeClass([v class])) {
            if (waimmortal_bannerViewContainsOSUpdateWarning(v, 0)) {
                waimmortal_collapseBannerView(v);
            } else {
                waimmortal_restoreCollapsedBannerViewIfNeeded(v);
            }
        }
        return;
    }
    if (waimmortal_isBannerLikeClass([v class])) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(v, 0)) {
            waimmortal_collapseBannerView(v);
            return;
        }
        waimmortal_restoreCollapsedBannerViewIfNeeded(v);
    }
    for (UIView *sub in v.subviews) {
        waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
    }
}

%hook UIView

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    if (waimmortal_isBannerLikeClass([self class])) {
        if (waimmortal_bannerViewContainsOSUpdateWarning(self, 0)) {
            waimmortal_collapseBannerView(self);
        } else {
            waimmortal_restoreCollapsedBannerViewIfNeeded(self);
        }
    }
}

%end

%hook UIViewController

- (void)viewDidLayoutSubviews {
    %orig;
    static Class chatListClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ chatListClass = NSClassFromString(@"WAChatListViewController"); });
    if (chatListClass && [self class] == chatListClass) {
        static uint64_t lastChatListScanNs = 0;
        static BOOL trailingChatListScanPending = NO;
        uint64_t nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
        if (lastChatListScanNs != 0 && nowNs - lastChatListScanNs < 500000000ULL) {
            if (!trailingChatListScanPending) {
                trailingChatListScanPending = YES;
                __weak UIViewController *weakSelf = self;
                int64_t delayNs = (int64_t)(500000000ULL - (nowNs - lastChatListScanNs));
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, delayNs), dispatch_get_main_queue(), ^{
                    trailingChatListScanPending = NO;
                    UIViewController *vc = weakSelf;
                    if (!vc || !vc.viewIfLoaded.window) return;
                    lastChatListScanNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
                    waimmortal_scanAndHideOSUpdateBanner(vc.view, 0);
                });
            }
            return;
        }
        lastChatListScanNs = nowNs;
        waimmortal_scanAndHideOSUpdateBanner(self.view, 0);
    }
}

- (void)presentViewController:(UIViewController *)viewControllerToPresent animated:(BOOL)flag completion:(void (^)(void))completion {
    if (waimmortal_shouldBlockPresentedViewController(viewControllerToPresent, YES)) {
        if (completion) completion();
        return;
    }
    %orig(viewControllerToPresent, flag, completion);
}

%end

// -------------------------------------------------------------
// 4. Constructor (shared core hooks in CoreHooks.x, runtime in WAVersionRuntime.h)
// -------------------------------------------------------------
%ctor {
    @autoreleasepool {
        if (waimmortal_isAppExtensionProcess() || waimmortal_disabledAtLaunch()) {
            return;
        }
        NSLog(@"[WAImmortal-Lite] Initializing v%s lightweight dual-layer bypass...", WAIMMORTAL_VERSION);
        waimmortal_prepareCoreRuntime("WAImmortal-Lite");
        waimmortal_initCoreHooks();
        %init;
        waimmortal_installCoreRuntimeHooks("WAImmortal-Lite");
    }
}
