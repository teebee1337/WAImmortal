// Shared core hooks used identically by both WAImmortal (Full) and WAImmortal Lite.
// Kept free of Settings.h, UI/privacy hooks and Full-only dependencies so Lite stays isolated.
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import "WABannerHelpers.h"
#import "WAIHookActivity.h"

extern BOOL waimmortal_shouldHideOSUpdateBanner(void);
extern BOOL waimmortal_isNetworkSpoofActive(void);
extern NSString *waimmortal_activeNetworkOSVersion(void);
extern NSString *waimmortal_activeNetworkOSBuild(void);
extern NSString *waimmortal_activeRuntimeOSVersion(void);
extern NSString *waimmortal_coreRealMajorMinor(void);
extern BOOL waimmortal_coreIsSystemVersionPath(id pathOrURL);
extern NSDictionary *waimmortal_coreRewriteSystemVersionDict(NSDictionary *dict);
extern NSData *waimmortal_coreRewriteSystemVersionData(NSData *data, id pathOrURL);

@interface WARootViewController : UIViewController
- (bool)isBuildExpired;
@end

@interface WhatsAppAppDelegate : NSObject
- (bool)isBuildExpired;
- (void)setBuildExpiredByServer;
@end

@interface WARootViewControllerInitializationManager : NSObject
- (bool)isBuildExpired;
- (void)setBuildExpiredByServer;
@end

@interface WamEventDaily : NSObject
- (double)iphone_jailbroken;
- (void)setIphone_jailbroken:(double)jb;
- (NSString *)os_build_number;
- (void)setOs_build_number:(NSString *)build;
@end

@interface WDSBanner : UIView
@end

static BOOL waimmortal_isWhatsAppGroupIdentifier(NSString *groupID) {
    if (![groupID isKindOfClass:[NSString class]] || groupID.length == 0) return NO;
    return [groupID hasPrefix:@"group.net.whatsapp."] || [groupID hasPrefix:@"group.com.facebook."];
}

static NSURL *waimmortal_fallbackAppGroupContainerURL(NSFileManager *fm, NSString *groupID) {
    if (!waimmortal_isWhatsAppGroupIdentifier(groupID)) return nil;
    if ([groupID containsString:@"/"] || [groupID containsString:@".."]) return nil;
    NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    if (!appSupport.length) return nil;
    NSString *dir = [[appSupport stringByAppendingPathComponent:@"WAImmortalAppGroups"] stringByAppendingPathComponent:groupID];
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return [NSURL fileURLWithPath:dir isDirectory:YES];
}

%group WACoreHooks

// Sideload App Group container fallback: only activates when the real entitlement is missing (%orig returns nil).
%hook NSFileManager

- (NSURL *)containerURLForSecurityApplicationGroupIdentifier:(NSString *)groupIdentifier {
    NSURL *url = %orig(groupIdentifier);
    if (url != nil) return url;
    return waimmortal_fallbackAppGroupContainerURL(self, groupIdentifier);
}

%end

%hook NSUserDefaults

- (instancetype)initWithSuiteName:(NSString *)suitename {
    id res = %orig(suitename);
    if (res != nil) return res;
    if (waimmortal_isWhatsAppGroupIdentifier(suitename)) {
        return [NSUserDefaults standardUserDefaults];
    }
    return nil;
}

%end

// Dual-layer SystemVersion.plist hooks
%hook NSDictionary

+ (NSDictionary *)dictionaryWithContentsOfFile:(NSString *)path {
    NSDictionary *res = %orig(path);
    return waimmortal_coreIsSystemVersionPath(path) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_coreIsSystemVersionPath(path) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url {
    NSDictionary *res = %orig(url);
    return waimmortal_coreIsSystemVersionPath(url) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

+ (NSDictionary *)dictionaryWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    NSDictionary *res = %orig(url, error);
    return waimmortal_coreIsSystemVersionPath(url) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

- (instancetype)initWithContentsOfURL:(NSURL *)url {
    id res = %orig(url);
    return waimmortal_coreIsSystemVersionPath(url) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

- (instancetype)initWithContentsOfURL:(NSURL *)url error:(NSError **)error {
    id res = %orig(url, error);
    return waimmortal_coreIsSystemVersionPath(url) ? waimmortal_coreRewriteSystemVersionDict(res) : res;
}

%end

%hook NSData

+ (instancetype)dataWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_coreRewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfFile:(NSString *)path options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(path, mask, errorPtr);
    return waimmortal_coreRewriteSystemVersionData(res, path);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url {
    id res = %orig(url);
    return waimmortal_coreRewriteSystemVersionData(res, url);
}

+ (instancetype)dataWithContentsOfURL:(NSURL *)url options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(url, mask, errorPtr);
    return waimmortal_coreRewriteSystemVersionData(res, url);
}

- (instancetype)initWithContentsOfFile:(NSString *)path {
    id res = %orig(path);
    return waimmortal_coreRewriteSystemVersionData(res, path);
}

- (instancetype)initWithContentsOfFile:(NSString *)path options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(path, mask, errorPtr);
    return waimmortal_coreRewriteSystemVersionData(res, path);
}

- (instancetype)initWithContentsOfURL:(NSURL *)url {
    id res = %orig(url);
    return waimmortal_coreRewriteSystemVersionData(res, url);
}

- (instancetype)initWithContentsOfURL:(NSURL *)url options:(NSDataReadingOptions)mask error:(NSError **)errorPtr {
    id res = %orig(url, mask, errorPtr);
    return waimmortal_coreRewriteSystemVersionData(res, url);
}

%end

// OS-version filter & deprecation banner / Quick Promotion hooks
%hook QPWhatsAppOSVersionFilter

- (BOOL)version:(NSString *)minVersion isSmallerThanOrEqualTo:(NSString *)currentVersion {
    if (waimmortal_isNetworkSpoofActive() && [currentVersion isKindOfClass:[NSString class]]) {
        NSString *realFull = waimmortal_activeRuntimeOSVersion();
        NSString *majorMinor = waimmortal_coreRealMajorMinor();
        NSString *spoofed = waimmortal_activeNetworkOSVersion();
        if (spoofed.length > 0 &&
            ((realFull.length > 0 && [currentVersion isEqualToString:realFull]) ||
             (majorMinor.length > 0 && [currentVersion isEqualToString:majorMinor]))) {
            return %orig(minVersion, spoofed);
        }
    }
    return %orig(minVersion, currentVersion);
}

%end

%hook WADeprecationBanner

- (BOOL)isEligible {
    if (waimmortal_shouldHideOSUpdateBanner()) {
        return NO;
    }
    return %orig;
}

%end

%hook WAQuickPromotionsManager

- (NSArray *)getPromotionsOrderedByPriorityForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    NSArray *res = %orig(surfaceID, triggerID);
    if (!waimmortal_shouldHideOSUpdateBanner()) return res;
    return waimmortal_filterOSUpdatePromotions(res);
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    WAI_OBSERVE(WAQuickPromotionsManager, _cmd);
    id promo = %orig(surfaceID, triggerID);
    if (promo && waimmortal_shouldHideOSUpdateBanner() &&
        waimmortal_isOSUpdateQuickPromotion(promo)) {
        return nil;
    }
    return promo;
}

- (id)chooseBestPromotionForSurfaceID:(id)surfaceID triggerID:(id)triggerID orderedPromotions:(NSArray *)orderedPromotions {
    NSArray *input = orderedPromotions;
    if (waimmortal_shouldHideOSUpdateBanner()) {
        input = waimmortal_filterOSUpdatePromotions(orderedPromotions);
    }
    id promo = %orig(surfaceID, triggerID, input);
    if (promo && waimmortal_shouldHideOSUpdateBanner() &&
        waimmortal_isOSUpdateQuickPromotion(promo)) {
        return nil;
    }
    return promo;
}

- (NSArray *)getAllEligiblePromotionsForSurfaceID:(id)surfaceID triggerID:(id)triggerID {
    NSArray *res = %orig(surfaceID, triggerID);
    if (!waimmortal_shouldHideOSUpdateBanner()) return res;
    return waimmortal_filterOSUpdatePromotions(res);
}

%end

%hook WABannersManager

- (id)eligibleBannerCell {
    WAI_OBSERVE(WABannersManager, _cmd);
    id cell = %orig;
    if (cell && waimmortal_shouldHideOSUpdateBanner() &&
        !waimmortal_isProxyObject(cell) &&
        [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0)) {
        return nil;
    }
    return cell;
}

- (id)eligibleBannerCellCopy {
    id cell = %orig;
    if (cell && waimmortal_shouldHideOSUpdateBanner() &&
        !waimmortal_isProxyObject(cell) &&
        [cell isKindOfClass:[UIView class]] &&
        waimmortal_bannerViewContainsOSUpdateWarning((UIView *)cell, 0)) {
        return nil;
    }
    return cell;
}

%end

%hook WDSBanner

- (void)layoutSubviews {
    %orig;
    if (waimmortal_shouldHideOSUpdateBanner() &&
        waimmortal_bannerViewContainsOSUpdateWarning(self, 0)) {
        waimmortal_collapseBannerView(self);
    } else {
        waimmortal_restoreCollapsedBannerViewIfNeeded(self);
    }
}

%end

// Root expiry & telemetry hooks
%hook WARootViewController

- (bool)isBuildExpired {
    WAI_OBSERVE(WARootViewController, _cmd);
    return NO;
}

%end

%hook WhatsAppAppDelegate

- (bool)isBuildExpired {
    return NO;
}

- (void)setBuildExpiredByServer {
    WAI_OBSERVE(WhatsAppAppDelegate, _cmd);
    return;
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

%hook WamEventDaily

- (double)iphone_jailbroken {
    return 0;
}

- (void)setIphone_jailbroken:(double)jb {
    WAI_OBSERVE(WamEventDaily, _cmd);
    %orig(0);
}

- (NSString *)os_build_number {
    if (!waimmortal_isNetworkSpoofActive()) return %orig;
    return waimmortal_activeNetworkOSBuild();
}

- (void)setOs_build_number:(NSString *)build {
    %orig(!waimmortal_isNetworkSpoofActive() ? build : waimmortal_activeNetworkOSBuild());
}

%end

%end

void waimmortal_initCoreHooks(void) {
    %init(WACoreHooks);
}
