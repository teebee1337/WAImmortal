// Shared OS-update banner & Quick Promotion detection helpers for WAImmortal (Full & Lite).
// Implemented once in WABannerHelpers.m so CoreHooks.x and Tweak.x share one collapsed-view table and cache.
#pragma once
#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>

BOOL waimmortal_isProxyObject(id obj);
NSString *waimmortal_normalizeBannerText(NSString *rawText);
NSString *waimmortal_canonicalLocaleCode(NSString *rawLang);
BOOL waimmortal_textMatchesExactOSUpdatePhrase(NSString *rawText);
BOOL waimmortal_textIsOSUpdateWarning(NSString *text);
BOOL waimmortal_urlIsOSUpdateTarget(NSString *urlStr);
id waimmortal_safeObjectProperty(id obj, SEL sel);
NSString *waimmortal_safeStringProperty(id obj, SEL sel);
BOOL waimmortal_isOSUpdateQuickPromotion(id promo);
NSArray *waimmortal_filterOSUpdatePromotions(NSArray *promotions);
BOOL waimmortal_isBannerLikeClassName(NSString *className);
BOOL waimmortal_isBannerLikeClass(Class cls);
void waimmortal_scanAndHideOSUpdateBanner(UIView *v, int depth);
BOOL waimmortal_bannerViewContainsOSUpdateWarning(UIView *v, int depth);
void waimmortal_collapseBannerView(UIView *v);
BOOL waimmortal_restoreCollapsedBannerViewIfNeeded(UIView *v);
void waimmortal_restoreAllCollapsedBannerViews(void);
void waimmortal_collapseOSUpdateTableHeader(UITableView *tv);
BOOL waimmortal_isBlockedExpiryOrDeprecationVCClassName(NSString *className);
BOOL waimmortal_shouldBlockPresentedViewController(UIViewController *vc, BOOL hideOSUpdateBanner);
