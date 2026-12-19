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

static NSInteger waimmortal_configuredProfile(void) { return 0; }
#import "../WAImmortal/WAVersionRuntime.h"

// Forward declarations of internal classes
@interface WARootViewController : UIViewController
- (bool)isBuildExpired;
- (void)expireBuild;
@end

@interface WhatsAppAppDelegate : NSObject
- (bool)isBuildExpired;
@end

@interface WARootViewControllerInitializationManager : NSObject
- (bool)isBuildExpired;
- (void)setBuildExpiredByServer;
@end

@interface WamEventDaily : NSObject
- (double)iphone_jailbroken;
- (NSString *)os_build_number;
- (void)setOs_build_number:(NSString *)build;
@end

// -------------------------------------------------------------
// 1. Dual-Layer OS Version & Build Hooks (shared helpers in WAVersionRuntime.h)
// -------------------------------------------------------------
%hook NSDictionary

+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path {
    NSDictionary *res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_isSystemVersionPath(path) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url {
    NSDictionary *res = %orig(url);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *res = %orig(url, error);
    return waimmortal_isSystemVersionPath(url) ? waimmortal_rewriteSystemVersionDict(res) : res;
}

%end

%hook NSData

+ (instancetype)dataWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_rewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfFile:(NSString *)path options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(path, mask, errorPtr);
    return waimmortal_rewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url {
    id res = %orig(url);
    return waimmortal_rewriteSystemVersionData(res, url);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(url, mask, errorPtr);
    return waimmortal_rewriteSystemVersionData(res, url);
}

%end

// -------------------------------------------------------------
// 2. WhatsApp Root / Expiration Hooks
// -------------------------------------------------------------
%hook WARootViewController

- (bool)isBuildExpired {
    return NO;
}

- (void)expireBuild {
    return;
}

%end

%hook WhatsAppAppDelegate

- (bool)isBuildExpired {
    return NO;
}

%end

%hook WARootViewControllerInitializationManager

- (bool)isBuildExpired {
    return NO;
}

- (void)setBuildExpiredByServer {
    return;
}

%end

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

static void waimmortal_collapseBannerView(UIView *v) {
    if (!v.hidden || v.alpha > 0.01f || v.userInteractionEnabled) {
        v.hidden = YES;
        v.alpha = 0.0;
        v.userInteractionEnabled = NO;
    }
    CGRect f = v.frame;
    if (f.size.height > 0.5f) {
        f.size.height = 0.0;
        v.frame = f;
    }
}

static void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth) {
    if (!v || depth > 8) return;
    if ([v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }
    if ([v isKindOfClass:[UITableView class]]) {
        UITableView *tv = (UITableView *)v;
        if (tv.tableHeaderView && !tv.tableHeaderView.hidden &&
            waimmortal_bannerViewContainsOSUpdateWarning(tv.tableHeaderView, 0, YES)) {
            waimmortal_collapseBannerView(tv.tableHeaderView);
        }
        // Walk existing subviews without touching tv.visibleCells (which forces UITableView layout mid-layout).
        for (UIView *sub in tv.subviews) {
            waimmortal_scanAndHideOSUpdateBanner(sub, depth + 1);
        }
        return;
    }
    if ([v isKindOfClass:[UITableViewCell class]]) {
        if (!v.hidden &&
            waimmortal_isBannerLikeClass([v class]) &&
            waimmortal_bannerViewContainsOSUpdateWarning(v, 0, YES)) {
            waimmortal_collapseBannerView(v);
        }
        return;
    }
    if (waimmortal_isBannerLikeClass([v class])) {
        if (!v.hidden && waimmortal_bannerViewContainsOSUpdateWarning(v, 0, YES)) {
            waimmortal_collapseBannerView(v);
            return;
        }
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
        if (!self.hidden && waimmortal_bannerViewContainsOSUpdateWarning(self, 0, YES)) {
            waimmortal_collapseBannerView(self);
        }
    }
}

%end

%hook QPWhatsAppOSVersionFilter

- (BOOL)version:(NSString *)minVersion isSmallerThanOrEqualTo:(NSString *)currentVersion {
    waimmortal_initSpoofConfig();
    if (gShouldSpoofNetwork && gNetworkOSVersion.length > 0 && [currentVersion isKindOfClass:[NSString class]]) {
        NSString *majorMinor = [NSString stringWithFormat:@"%ld.%ld", (long)gRealMajor, (long)gRealMinor];
        if ((gRealVersionStr.length > 0 && [currentVersion isEqualToString:gRealVersionStr]) ||
            [currentVersion isEqualToString:majorMinor]) {
            return %orig(minVersion, gNetworkOSVersion);
        }
    }
    return %orig(minVersion, currentVersion);
}

%end

%hook WADeprecationBanner

- (BOOL)isEligible {
    return NO;
}

%end

%hook WAQuickPromotionsManager

- (NSArray *)getPromotionsOrderedByPriorityForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    return waimmortal_filterOSUpdatePromotions(%orig(surfaceID, triggerID));
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    id promo = %orig(surfaceID, triggerID);
    return (promo && waimmortal_isOSUpdateQuickPromotion(promo)) ? nil : promo;
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID orderedPromotions:(NSArray *)orderedPromotions {
    id promo = %orig(surfaceID, triggerID, waimmortal_filterOSUpdatePromotions(orderedPromotions));
    return (promo && waimmortal_isOSUpdateQuickPromotion(promo)) ? nil : promo;
}

- (NSArray *)getAllEligiblePromotionsForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    return waimmortal_filterOSUpdatePromotions(%orig(surfaceID, triggerID));
}

%end

%hook WABannersManager

- (id)eligibleBannerCell {
    id cell = %orig;
    if (cell && !waimmortal_isProxyObject(cell) &&
        [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0, YES)) {
        return nil;
    }
    return cell;
}

- (id)eligibleBannerCellCopy {
    id cell = %orig;
    if (cell && !waimmortal_isProxyObject(cell) &&
        [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0, YES)) {
        return nil;
    }
    return cell;
}

%end

@interface WDSBanner : UIView
@end

%hook WDSBanner

- (void)layoutSubviews {
    %orig;
    if (!self.hidden && waimmortal_bannerViewContainsOSUpdateWarning(self, 0, YES)) {
        waimmortal_collapseBannerView(self);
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
        waimmortal_scanAndHideOSUpdateBanner(self.view, 0);
    }
}

- (void)presentViewController:(UIViewController *)viewControllerToPresent animated:(BOOL)flag completion:(void (^)(void))completion {
    if (viewControllerToPresent) {
        NSString *className = NSStringFromClass([viewControllerToPresent class]);
        if ([className containsString:@"WAExpired"] ||
            [className containsString:@"BuildExpired"] ||
            [className containsString:@"OSDeprecated"] ||
            [className containsString:@"PlatformDeprecated"] ||
            [className containsString:@"UnsupportedOS"] ||
            [className containsString:@"DeviceNotSupported"] ||
            [className containsString:@"JailbrokenDeviceNotSupported"]) {
            if (completion) completion();
            return;
        }

        if ([viewControllerToPresent isKindOfClass:[UIAlertController class]]) {
            UIAlertController *alert = (UIAlertController *)viewControllerToPresent;
            NSString *combined = [NSString stringWithFormat:@"%@ %@", alert.title ?: @"", alert.message ?: @""];
            if (waimmortal_textIsOSUpdateWarning(combined)) {
                if (completion) completion();
                return;
            }
        }
    }
    %orig(viewControllerToPresent, flag, completion);
}

%end

// -------------------------------------------------------------
// 4. Suppress Meta Analytics Jailbreak Flag & Spoof Build
// -------------------------------------------------------------
%hook WamEventDaily

- (double)iphone_jailbroken {
    return 0;
}

- (NSString *)os_build_number {
    waimmortal_initSpoofConfig();
    if (!gShouldSpoofNetwork) return %orig;
    return gNetworkOSBuild;
}

- (void)setOs_build_number:(NSString *)build {
    waimmortal_initSpoofConfig();
    %orig(!gShouldSpoofNetwork ? build : gNetworkOSBuild);
}

%end

// -------------------------------------------------------------
// 5. Constructor (shared core runtime in WAVersionRuntime.h)
// -------------------------------------------------------------
%ctor {
    @autoreleasepool {
        if (waimmortal_isAppExtensionProcess() || waimmortal_disabledAtLaunch()) {
            return;
        }
        NSLog(@"[WAImmortal-Lite] Initializing v%s lightweight dual-layer bypass...", WAIMMORTAL_VERSION);
        waimmortal_prepareCoreRuntime("WAImmortal-Lite");
        %init;
        waimmortal_installCoreRuntimeHooks("WAImmortal-Lite");
    }
}
