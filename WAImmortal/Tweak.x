#import <UIKit/UIKit.h>
#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>
#import <Photos/Photos.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <CoreData/CoreData.h>
#include <dlfcn.h>
#if __has_feature(ptrauth_calls)
#include <ptrauth.h>
#endif
#include <math.h>
#import "JailedHook.h"
#ifndef WAIMMORTAL_JAILED
#include <substrate.h>
#endif
#include <sys/sysctl.h>
#include <sys/stat.h>
#include <stdio.h>
#include <limits.h>
#include <string.h>
#include <errno.h>
#include <os/lock.h>
#include <stdatomic.h>
#include <time.h>
#import "Settings.h"
#import "WAImmortalShared.h"
#import "WABannerHelpers.h"
#import "WAAppLocales.h"
#import "WAAntiRevokeStore.h"
#import "WALocalizedStrings.h"

static NSInteger waimmortal_configuredProfile(void) { return [WAImmortalSettings sharedSettings].spoofProfile; }
#import "WAVersionRuntime.h"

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

NSString *waimmortal_deviceMachineIdentifier(void) {
    waimmortal_initSpoofConfig();
    return gDeviceMachine ?: @"Unknown";
}

BOOL waimmortal_isNetworkSpoofActive(void) {
    waimmortal_initSpoofConfig();
    return gShouldSpoofNetwork;
}

extern void waimmortal_initCoreHooks(void);

BOOL waimmortal_shouldHideOSUpdateBanner(void) {
    return [WAImmortalSettings sharedSettings].hideOSUpdateBanner;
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

// Forward declarations of WhatsApp internal classes
@interface WASettingsViewController : UIViewController
- (UITableView *)tableView;
- (void)waimmortal_setupSettingsUI;
- (void)waimmortal_setupSettingsUIAllowingEmptyLeft:(BOOL)allowEmptyLeft;
- (void)waimmortal_openSettingsModal;
@end

@interface WAChatViewController : UIViewController
- (id)chatSession;
- (void)setChatSession:(id)session;
- (id)chatJID;
@end

static NSString *waimmortal_stringFromJID(id jidObj) {
    if (!jidObj || waimmortal_isProxyObject(jidObj)) return @"";
    if ([jidObj isKindOfClass:[NSString class]]) {
        return (NSString *)jidObj;
    }
    NSString *str = waimmortal_safeStringProperty(jidObj, @selector(stringValue));
    if (str.length > 0) return str;
    str = waimmortal_safeStringProperty(jidObj, @selector(rawString));
    if (str.length > 0) return str;
    return [NSString stringWithFormat:@"%@", jidObj];
}

@interface WAMessage : NSObject
- (NSString *)text;
- (void)setText:(NSString *)text;
- (NSString *)stanzaID;
- (NSString *)uniqueKey;
- (NSString *)chatJID;
- (BOOL)isViewOnce;
- (BOOL)isViewOnceOpened;
- (void)setViewOnceOpened:(BOOL)opened;
- (BOOL)isPTT;
- (BOOL)isAudioOrViewOnceAudio;
- (BOOL)canSaveMedia;
- (BOOL)canForwardMedia;
- (BOOL)isEligibleForPlayedReceipts;
- (NSString *)mediaPath;
- (NSString *)mediaFilePath;
- (NSURL *)mediaURL;
- (NSString *)relativeMediaPath;
- (id)mediaItem;
- (id)mutableMediaItem;
- (id)userContext;
@end

@interface WAImmortalMediaItemProbe : NSObject
- (NSString *)mediaLocalPath;
+ (NSString *)absolutePathFrom:(NSString *)relPath userContext:(id)ctx;
@end

@interface WAViewOnceMessageViewController : UIViewController
@end

@interface WAGenericMediaBrowserViewController : UIViewController
- (BOOL)isFullScreen;
- (BOOL)shouldAddActionButtonsToNavbar;
@end

@interface WAMediaBrowserViewController : WAGenericMediaBrowserViewController
- (id)currentMessage;
- (id)currentMedia;
@end

@interface WAChatStorage : NSObject
- (void)revokeIncomingMessage:(WAMessage *)message updatedStanzaID:(id)arg2 outOfOrder:(BOOL)arg3 revokeDate:(NSDate *)date deferAction:(id)arg5;
- (void)revokeIncomingMessage:(WAMessage *)message triggeredByMessageWithID:(id)arg2 onDate:(NSDate *)date outOfOrder:(BOOL)arg4 revokedByAdminUserJID:(id)arg5 deferAction:(id)arg6;
- (BOOL)canPinChatSession:(id)arg1;
@end

static void waimmortal_updateTabsForController(UITabBarController *tbc);

@interface WAChatSession : NSObject
- (BOOL)canPinLocally;
- (BOOL)canPin;
@end

@interface WAForwardPickerViewController : UIViewController
- (long long)forwardLimit;
- (BOOL)areMessagesWithinForwardLimit:(id)arg1;
- (void)configureForRaisedFanoutLimit:(long long)limit;
@end

@interface WAForwardPickerViewControllerMain : WAForwardPickerViewController
@end

@interface XMPPConnectionMain : NSObject
- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages;
- (void)sendPresenceWithNickname:(id)arg1;
- (void)presenceController:(id)arg1 presenceDidChangeTo:(unsigned long long)arg2;
- (void)presenceController:(id)arg1 sendStanza:(id)arg2;
@end

@interface WAChatManager : NSObject
- (void)changeOutgoingChatState:(unsigned long long)arg1 forJID:(id)arg2;
- (void)changeOutgoingChatState:(unsigned long long)arg1 forChatJID:(id)arg2;
- (void)sendMessage:(id)msg;
- (XMPPConnectionMain *)xmppConnection;
@end

@interface WACallManager : NSObject
- (void)internalAttemptOutgoingVoiceCallWithJIDs:(id)contactJIDs callUISource:(int)arg2 withVideo:(BOOL)isVideo groupJID:(id)arg4;
@end

@interface WAActionSheetPresenter : NSObject
- (void)addButtonWithTitle:(NSString *)title image:(UIImage *)image useBoldText:(BOOL)useBoldText handler:(void (^)(id action))handler;
@end

@interface WAStatusViewerViewController : UIViewController
- (id)currentStatusItem;
- (id)displayedStatus;
- (void)addButtonsToActionSheet:(WAActionSheetPresenter *)actionSheet forIncomingStatusMessage:(id)arg2;
@end

@interface WDSActionConfiguration : NSProxy
+ (id)actionWithTitle:(NSString *)title callback:(void (^)(void))callback;
@end

@interface WDSActionGroupConfiguration : NSProxy
- (instancetype)initWithActions:(NSArray *)actions;
@end

@interface WDSMenuConfiguration : NSProxy
+ (id)deferredWithTitle:(NSString *)title groups:(NSArray *(^)(void))groups;
@end

@interface WAImmortalStatusModelProbe : NSObject
- (BOOL)isFromMe;
- (id)statusModel;
- (id)message;
- (NSString *)mediaPath;
- (NSURL *)mediaFilePathURL;
- (NSString *)pjpegTemporaryMediaPath;
@end

// -------------------------------------------------------------
// 1. Dual-Layer OS Version & Build Hooks (shared in CoreHooks.x / WAVersionRuntime.h)
// -------------------------------------------------------------

@interface WAImmortalSettingsFooterContainerView : UIView
@property (nonatomic, strong, readonly) UIView *nativeFooter;
@property (nonatomic, strong, readonly) UIButton *cardButton;
- (instancetype)initWithWidth:(CGFloat)width nativeFooter:(UIView *)nativeFooter cardButton:(UIButton *)cardButton;
- (CGFloat)updateLayoutForWidth:(CGFloat)width isRTL:(BOOL)isRTL;
@end

@implementation WAImmortalSettingsFooterContainerView {
    UIView *_nativeFooter;
    UIButton *_cardButton;
    BOOL _lastIsRTL;
}

- (instancetype)initWithWidth:(CGFloat)width nativeFooter:(UIView *)nativeFooter cardButton:(UIButton *)cardButton {
    self = [super initWithFrame:CGRectMake(0, 0, width, 85.0)];
    if (self) {
        self.tag = 99912;
        self.backgroundColor = [UIColor clearColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        _nativeFooter = nativeFooter;
        _cardButton = cardButton;
        _lastIsRTL = NO;
        if (_nativeFooter) {
            [self addSubview:_nativeFooter];
        }
        [self addSubview:_cardButton];
        [self updateLayoutForWidth:width isRTL:NO];
    }
    return self;
}

- (CGFloat)updateLayoutForWidth:(CGFloat)width isRTL:(BOOL)isRTL {
    CGFloat w = width > 0 ? width : self.bounds.size.width;
    if (w <= 0) w = [UIScreen mainScreen].bounds.size.width;
    CGFloat nativeH = 0.0;
    if (_nativeFooter) {
        CGRect nf = _nativeFooter.frame;
        nativeH = nf.size.height;
        if (nativeH < 0.0) nativeH = 0.0;
        nf.origin = CGPointZero;
        nf.size.width = w;
        if (fabs(_nativeFooter.frame.origin.x - nf.origin.x) > 0.5 ||
            fabs(_nativeFooter.frame.origin.y - nf.origin.y) > 0.5 ||
            fabs(_nativeFooter.frame.size.width - nf.size.width) > 0.5) {
            _nativeFooter.frame = nf;
        }
    }
    CGFloat btnW = MAX(0.0, w - 32.0);
    CGFloat btnY = nativeH + 12.0;
    CGFloat textMaxW = MAX(60.0, btnW - 86.0);
    UILabel *titleLbl = (UILabel *)[_cardButton viewWithTag:99913];
    UILabel *subLbl = (UILabel *)[_cardButton viewWithTag:99914];
    UIImageView *icon = (UIImageView *)[_cardButton viewWithTag:99915];
    UIImageView *arrow = (UIImageView *)[_cardButton viewWithTag:99916];
    CGFloat titleH = titleLbl ? ceil([titleLbl sizeThatFits:CGSizeMake(textMaxW, CGFLOAT_MAX)].height) : 20.0;
    CGFloat subH = subLbl ? ceil([subLbl sizeThatFits:CGSizeMake(textMaxW, CGFLOAT_MAX)].height) : 16.0;
    CGFloat contentH = 12.0 + titleH + 2.0 + subH + 12.0;
    CGFloat btnH = MAX(56.0, contentH);
    _cardButton.frame = CGRectMake(16.0, btnY, btnW, btnH);
    if (icon) icon.frame = CGRectMake(isRTL ? (btnW - 44.0) : 14.0, floor((btnH - 30.0) / 2.0), 30.0, 30.0);
    if (titleLbl) {
        titleLbl.frame = CGRectMake(isRTL ? 32.0 : 54.0, 12.0, textMaxW, titleH);
        titleLbl.textAlignment = isRTL ? NSTextAlignmentRight : NSTextAlignmentLeft;
    }
    if (subLbl) {
        subLbl.frame = CGRectMake(isRTL ? 32.0 : 54.0, 14.0 + titleH, textMaxW, subH);
        subLbl.textAlignment = isRTL ? NSTextAlignmentRight : NSTextAlignmentLeft;
    }
    if (arrow) {
        arrow.frame = CGRectMake(isRTL ? 12.0 : (btnW - 24.0), floor((btnH - 16.0) / 2.0), 12.0, 16.0);
        if (@available(iOS 13.0, *)) {
            if (isRTL != _lastIsRTL) {
                UIImage *chev = [UIImage systemImageNamed:@"chevron.right"];
                arrow.image = isRTL ? [chev imageFlippedForRightToLeftLayoutDirection] : chev;
            }
        }
    }
    _lastIsRTL = isRTL;
    CGFloat totalH = btnY + btnH + 19.0;
    if (fabs(self.frame.size.width - w) > 0.5 || fabs(self.frame.size.height - totalH) > 0.5) {
        CGRect f = self.frame;
        f.size.width = w;
        f.size.height = totalH;
        self.frame = f;
    }
    return totalH;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    BOOL isRTL = (self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft);
    [self updateLayoutForWidth:self.bounds.size.width isRTL:isRTL];
}

@end

// -------------------------------------------------------------
// 2. WhatsApp In-App Settings Injection (Top Bar & Table Card)
// -------------------------------------------------------------
%hook WASettingsViewController

- (void)viewDidLoad {
    WAI_OBSERVE(WASettingsViewController, _cmd);
    %orig;
    [self waimmortal_setupSettingsUI];
}

- (void)viewWillAppear:(BOOL)animated {
    %orig;
    [self waimmortal_setupSettingsUI];
    if (self.tabBarController) {
        waimmortal_updateTabsForController(self.tabBarController);
    }
}

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [self waimmortal_setupSettingsUIAllowingEmptyLeft:YES];
}

%new
- (void)waimmortal_setupSettingsUI {
    [self waimmortal_setupSettingsUIAllowingEmptyLeft:NO];
}

%new
- (void)waimmortal_setupSettingsUIAllowingEmptyLeft:(BOOL)allowEmptyLeft {
    @try {
        // 1. Navigation Bar Shield Button (Top Bar)
        // Append after WhatsApp's native left item so leftBarButtonItem stays WhatsApp's search button.
        BOOL hasShield = NO;
        NSArray<UIBarButtonItem *> *existing = self.navigationItem.leftBarButtonItems;
        for (UIBarButtonItem *item in existing) {
            if (item.tag == 99911) {
                hasShield = YES;
                break;
            }
        }
        if (!hasShield && (existing.count > 0 || allowEmptyLeft)) {
            UIImage *img = waimmortal_roundedAppIconImage(26.0, 6.5);
            BOOL usedFallbackSymbol = NO;
            if (!img) {
                if (@available(iOS 13.0, *)) {
                    img = [UIImage systemImageNamed:@"shield.lefthalf.filled"] ?: [UIImage systemImageNamed:@"shield.lefthalf.fill"];
                    usedFallbackSymbol = (img != nil);
                }
            }
            UIBarButtonItem *shieldBtn = [[UIBarButtonItem alloc] initWithImage:img style:UIBarButtonItemStylePlain target:self action:@selector(waimmortal_openSettingsModal)];
            shieldBtn.tag = 99911;
            shieldBtn.accessibilityLabel = WAI_LOC(@"WAImmortal Settings", @"WAImmortal Ayarları");
            if (usedFallbackSymbol) {
                if (@available(iOS 13.0, *)) {
                    shieldBtn.tintColor = [UIColor systemGreenColor];
                }
            }
            if (existing.count > 0) {
                NSMutableArray<UIBarButtonItem *> *items = [existing mutableCopy];
                [items addObject:shieldBtn];
                self.navigationItem.leftBarButtonItems = items;
            } else {
                self.navigationItem.leftBarButtonItem = shieldBtn;
            }
        }

        // 2. Table Footer Card (Bottom of Settings list, preserving any native footer)
        if ([self respondsToSelector:@selector(tableView)]) {
            UITableView *tv = [self tableView];
            if (tv) {
                CGFloat width = tv.bounds.size.width > 0 ? tv.bounds.size.width : [UIScreen mainScreen].bounds.size.width;
                BOOL isRTL = ([UIView userInterfaceLayoutDirectionForSemanticContentAttribute:tv.semanticContentAttribute] == UIUserInterfaceLayoutDirectionRightToLeft);
                if ([tv.tableFooterView isKindOfClass:[WAImmortalSettingsFooterContainerView class]]) {
                    WAImmortalSettingsFooterContainerView *existingContainer = (WAImmortalSettingsFooterContainerView *)tv.tableFooterView;
                    CGFloat oldH = existingContainer.frame.size.height;
                    CGFloat newH = [existingContainer updateLayoutForWidth:width isRTL:isRTL];
                    if (fabs(newH - oldH) > 0.5) {
                        tv.tableFooterView = existingContainer;
                    }
                } else {
                    UIView *nativeFooter = tv.tableFooterView;
                    if (nativeFooter.tag == 99912) {
                        nativeFooter = nil;
                    } else if (nativeFooter) {
                        // Detach from UITableView before reparenting so setTableFooterView: doesn't remove it from container.
                        tv.tableFooterView = nil;
                    }

                    UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
                    CGFloat btnW = MAX(0.0, width - 32.0);
                    btn.frame = CGRectMake(16, 12, btnW, 54);
                    btn.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                    if (@available(iOS 13.0, *)) {
                        // Match WhatsApp's native grouped dark card (#171717); secondarySystemGroupedBackgroundColor resolves to #000000 here.
                        btn.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
                            if (traits.userInterfaceStyle == UIUserInterfaceStyleDark) {
                                return [UIColor colorWithRed:(23.0 / 255.0) green:(23.0 / 255.0) blue:(23.0 / 255.0) alpha:1.0];
                            }
                            return [UIColor whiteColor];
                        }];
                    } else {
                        btn.backgroundColor = [UIColor whiteColor];
                    }
                    btn.layer.cornerRadius = 14.0;
                    if (@available(iOS 13.0, *)) {
                        btn.layer.cornerCurve = kCACornerCurveContinuous;
                    }
                    btn.clipsToBounds = YES;

                    // WAImmortal App Icon
                    UIImageView *icon = [[UIImageView alloc] initWithFrame:CGRectMake(isRTL ? (btnW - 44) : 14, 12, 30, 30)];
                    icon.tag = 99915;
                    icon.isAccessibilityElement = NO;
                    icon.autoresizingMask = isRTL ? UIViewAutoresizingFlexibleLeftMargin : UIViewAutoresizingFlexibleRightMargin;
                    UIImage *appIcon = waimmortal_appIconImage();
                    if (appIcon) {
                        icon.image = appIcon;
                        icon.contentMode = UIViewContentModeScaleAspectFill;
                        icon.layer.cornerRadius = 7.5;
                        if (@available(iOS 13.0, *)) {
                            icon.layer.cornerCurve = kCACornerCurveContinuous;
                        }
                        icon.layer.masksToBounds = YES;
                        icon.layer.borderWidth = 0.5;
                        icon.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.25].CGColor;
                    } else if (@available(iOS 13.0, *)) {
                        icon.image = [UIImage systemImageNamed:@"shield.lefthalf.filled"] ?: [UIImage systemImageNamed:@"shield.lefthalf.fill"];
                        icon.tintColor = [UIColor systemGreenColor];
                    }
                    [btn addSubview:icon];

                    // Title Label
                    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(isRTL ? 32 : 54, 8, MAX(0.0, btnW - 86), 20)];
                    titleLbl.tag = 99913;
                    titleLbl.text = WAI_LOC(@"WAImmortal Settings", @"WAImmortal Ayarları");
                    titleLbl.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleHeadline] scaledFontForFont:[UIFont systemFontOfSize:16 weight:UIFontWeightSemibold]];
                    titleLbl.adjustsFontForContentSizeCategory = YES;
                    titleLbl.numberOfLines = 0;
                    titleLbl.isAccessibilityElement = NO;
                    titleLbl.textAlignment = isRTL ? NSTextAlignmentRight : NSTextAlignmentLeft;
                    titleLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                    if (@available(iOS 13.0, *)) {
                        titleLbl.textColor = [UIColor labelColor];
                    } else {
                        titleLbl.textColor = [UIColor blackColor];
                    }
                    [btn addSubview:titleLbl];

                    // Subtitle Label
                    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(isRTL ? 32 : 54, 29, MAX(0.0, btnW - 86), 16)];
                    subLbl.tag = 99914;
                    subLbl.text = WAI_LOC(@"Privacy, calls, interface and firmware options", @"Gizlilik, arama, arayüz ve sürüm seçenekleri");
                    subLbl.font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
                    subLbl.adjustsFontForContentSizeCategory = YES;
                    subLbl.numberOfLines = 0;
                    subLbl.isAccessibilityElement = NO;
                    subLbl.textAlignment = isRTL ? NSTextAlignmentRight : NSTextAlignmentLeft;
                    subLbl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
                    if (@available(iOS 13.0, *)) {
                        subLbl.textColor = [UIColor secondaryLabelColor];
                    } else {
                        subLbl.textColor = [UIColor grayColor];
                    }
                    [btn addSubview:subLbl];

                    // Chevron Arrow
                    UIImageView *arrow = [[UIImageView alloc] initWithFrame:CGRectMake(isRTL ? 12 : (btnW - 24), 19, 12, 16)];
                    arrow.tag = 99916;
                    arrow.isAccessibilityElement = NO;
                    arrow.autoresizingMask = isRTL ? UIViewAutoresizingFlexibleRightMargin : UIViewAutoresizingFlexibleLeftMargin;
                    if (@available(iOS 13.0, *)) {
                        UIImage *chev = [UIImage systemImageNamed:@"chevron.right"];
                        arrow.image = isRTL ? [chev imageFlippedForRightToLeftLayoutDirection] : chev;
                        arrow.tintColor = [UIColor tertiaryLabelColor];
                    }
                    [btn addSubview:arrow];

                    __weak WASettingsViewController *weakSelf = self;
                    btn.isAccessibilityElement = YES;
                    btn.accessibilityTraits = UIAccessibilityTraitButton;
                    btn.accessibilityLabel = WAI_LOC(@"WAImmortal Settings", @"WAImmortal Ayarları");
                    btn.accessibilityHint = WAI_LOC(@"Opens WAImmortal settings", @"WAImmortal ayarlarını açar");
                    [btn addTarget:weakSelf action:@selector(waimmortal_settingsCardTouchDown:) forControlEvents:UIControlEventTouchDown];
                    [btn addTarget:weakSelf action:@selector(waimmortal_settingsCardTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
                    [btn addTarget:weakSelf action:@selector(waimmortal_openSettingsModal) forControlEvents:UIControlEventTouchUpInside];

                    WAImmortalSettingsFooterContainerView *container = [[WAImmortalSettingsFooterContainerView alloc] initWithWidth:width nativeFooter:nativeFooter cardButton:btn];
                    [container updateLayoutForWidth:width isRTL:isRTL];
                    tv.tableFooterView = container;
                }
            }
        }
    } @catch (NSException *e) {
        NSLog(@"[WAImmortal] Error setting up Settings UI: %@", e);
    }
}

%new
- (void)waimmortal_settingsCardTouchDown:(UIButton *)sender {
    sender.alpha = 0.65f;
}

%new
- (void)waimmortal_settingsCardTouchUp:(UIButton *)sender {
    [UIView animateWithDuration:0.15 animations:^{
        sender.alpha = 1.0f;
    }];
}

static __weak UIViewController *gWAISettingsSheet = nil;

static BOOL waimmortal_isSettingsModalVC(UIViewController *vc) {
    if (!vc) return NO;
    if ([vc isKindOfClass:[WAImmortalSettingsViewController class]]) return YES;
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UINavigationController *n = (UINavigationController *)vc;
        if ([n.topViewController isKindOfClass:[WAImmortalSettingsViewController class]] ||
            [n.viewControllers.firstObject isKindOfClass:[WAImmortalSettingsViewController class]]) {
            return YES;
        }
    }
    return NO;
}

static void waimmortal_presentSettingsModalWithRetries(UIViewController *root, BOOL skipAlerts, BOOL requireShakeEnabled, int remainingRetries) {
    if (!root) return;
    if (requireShakeEnabled && ![WAImmortalSettings sharedSettings].shakeToOpen) return;

    UIViewController *existingSheet = gWAISettingsSheet;
    if (existingSheet && !existingSheet.isBeingDismissed &&
        (existingSheet.presentingViewController != nil || existingSheet.isBeingPresented || existingSheet.viewIfLoaded.window != nil)) {
        return;
    }

    UIViewController *presenter = root;
    while (presenter.presentedViewController && !presenter.presentedViewController.isBeingDismissed) {
        if (waimmortal_isSettingsModalVC(presenter)) return;
        presenter = presenter.presentedViewController;
    }
    if (waimmortal_isSettingsModalVC(presenter)) return;
    if (skipAlerts && [presenter isKindOfClass:[UIAlertController class]]) return;

    if (presenter.isBeingPresented || presenter.isBeingDismissed || presenter.presentedViewController != nil) {
        if (remainingRetries > 0) {
            __weak UIViewController *weakRoot = root;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                waimmortal_presentSettingsModalWithRetries(weakRoot, skipAlerts, requireShakeEnabled, remainingRetries - 1);
            });
        }
        return;
    }

    WAImmortalSettingsViewController *settingsVC = [[WAImmortalSettingsViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settingsVC];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    gWAISettingsSheet = nav;
    [presenter presentViewController:nav animated:YES completion:nil];
}

%new
- (void)waimmortal_openSettingsModal {
    waimmortal_presentSettingsModalWithRetries(self, NO, NO, 3);
}

%end

// -------------------------------------------------------------
// 3. Privacy & Stealth: Manual Blue Ticks & Anonymous Status
// -------------------------------------------------------------
@interface WAImmortalPendingReceipt : NSObject
@property (nonatomic, weak) NSManagedObjectContext *context;
@property (nonatomic, weak) NSPersistentStoreCoordinator *coordinator;
@property (nonatomic, strong) NSManagedObjectID *objectID;
@property (nonatomic, strong) id legacyMessage;
@property (nonatomic, copy) NSString *jid;
@property (nonatomic) BOOL flushing;
@property (atomic) BOOL discarded;
@end

@implementation WAImmortalPendingReceipt
@end

// A connection owns its receipt queue. A new account or connection never inherits it.
@interface WAImmortalWeakConnection : NSObject
@property (nonatomic, weak) XMPPConnectionMain *connection;
@end

@implementation WAImmortalWeakConnection
@end

static char kWAIConnectionReceiptsKey;
static NSMutableArray<WAImmortalWeakConnection *> *gWAIConnectionHolders;
static NSString *const kWAImmortalFlushingReceipts = @"WAImmortalFlushingReceipts";
static __weak id gLastSentMsg = nil;
static const NSUInteger kWAImmortalMaxPendingReceiptsPerChat = 500;

static NSObject *waimmortal_lastSentMsgLock(void) {
    static NSObject *lock;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        lock = [NSObject new];
    });
    return lock;
}

static NSObject *waimmortal_receiptsLock(void) {
    static NSObject *lock;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        lock = [NSObject new];
        gWAIConnectionHolders = [NSMutableArray array];
    });
    return lock;
}

static NSMutableDictionary<NSString *, NSMutableArray<WAImmortalPendingReceipt *> *> *waimmortal_connectionChats(XMPPConnectionMain *connection, BOOL create) {
    if (!connection) return nil;
    NSMutableDictionary *chats = objc_getAssociatedObject(connection, &kWAIConnectionReceiptsKey);
    if (!chats && create) {
        chats = [NSMutableDictionary dictionary];
        objc_setAssociatedObject(connection, &kWAIConnectionReceiptsKey, chats, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        BOOL tracked = NO;
        for (NSInteger i = (NSInteger)gWAIConnectionHolders.count - 1; i >= 0; i--) {
            XMPPConnectionMain *existing = gWAIConnectionHolders[(NSUInteger)i].connection;
            if (!existing) {
                [gWAIConnectionHolders removeObjectAtIndex:(NSUInteger)i];
            } else if (existing == connection) {
                tracked = YES;
            }
        }
        if (!tracked) {
            WAImmortalWeakConnection *holder = [WAImmortalWeakConnection new];
            holder.connection = connection;
            [gWAIConnectionHolders addObject:holder];
        }
    }
    return chats;
}

static BOOL waimmortal_isStatusJID(NSString *jid) {
    return [jid containsString:@"status@broadcast"] || [jid isEqualToString:@"status"];
}

static WAImmortalPendingReceipt *waimmortal_pendingReceipt(id message, NSString *jid) {
    WAImmortalPendingReceipt *entry = [WAImmortalPendingReceipt new];
    entry.jid = jid;
    if ([message isKindOfClass:[NSManagedObject class]]) {
        NSManagedObject *managed = message;
        if (!managed.managedObjectContext) return nil;
        entry.context = managed.managedObjectContext;
        entry.coordinator = managed.managedObjectContext.persistentStoreCoordinator;
        if (managed.objectID.isTemporaryID) {
            entry.legacyMessage = managed;
        } else {
            entry.objectID = managed.objectID;
        }
    } else {
        entry.legacyMessage = message;
    }
    return entry;
}

static BOOL waimmortal_connectionCanSendReceipts(XMPPConnectionMain *connection) {
    if (!connection) return NO;
    SEL selector = @selector(isUserLoggedInWithLogName:);
    if (![connection respondsToSelector:selector]) return YES;
    return ((BOOL (*)(id, SEL, NSString *))objc_msgSend)(connection, selector, @"WAImmortal read receipts");
}

static void waimmortal_finishReceiptBatch(XMPPConnectionMain *connection, NSArray<WAImmortalPendingReceipt *> *batch, BOOL submitted) {
    @synchronized (waimmortal_receiptsLock()) {
        NSMutableDictionary *chats = waimmortal_connectionChats(connection, NO);
        for (WAImmortalPendingReceipt *entry in batch) {
            entry.flushing = NO;
            if (!submitted) continue;
            NSMutableArray *entries = chats[entry.jid];
            [entries removeObjectIdenticalTo:entry];
            if (!entries.count) [chats removeObjectForKey:entry.jid];
        }
    }
}

static void waimmortal_sendReceiptBatch(XMPPConnectionMain *connection, NSArray<WAImmortalPendingReceipt *> *batch, NSManagedObjectContext *context) {
    BOOL submitted = NO;
    NSMutableDictionary *threadDictionary = [NSThread currentThread].threadDictionary;
    id previous = threadDictionary[kWAImmortalFlushingReceipts];
    @try {
        if (!waimmortal_connectionCanSendReceipts(connection)) return;
        NSMutableArray *messages = [NSMutableArray arrayWithCapacity:batch.count];
        for (WAImmortalPendingReceipt *entry in batch) {
            if (entry.discarded) continue;
            id message = entry.legacyMessage;
            if (entry.objectID && context) {
                NSManagedObject *resolved = [context existingObjectWithID:entry.objectID error:nil];
                if (resolved && !resolved.isDeleted) message = resolved;
            } else if ([message isKindOfClass:[NSManagedObject class]]) {
                NSManagedObject *managed = (NSManagedObject *)message;
                if (!context || managed.managedObjectContext != context || managed.isDeleted) {
                    message = nil;
                }
            }
            if (message) [messages addObject:message];
        }
        threadDictionary[kWAImmortalFlushingReceipts] = @YES;
        if (messages.count) [connection sendReadReceiptsForMessagesIfNeeded:messages];
        submitted = YES;
    } @catch (NSException *exception) {
        // Leave pending entries available when the host declines the submission with an exception.
    } @finally {
        if (previous) threadDictionary[kWAImmortalFlushingReceipts] = previous;
        else [threadDictionary removeObjectForKey:kWAImmortalFlushingReceipts];
        waimmortal_finishReceiptBatch(connection, batch, submitted);
    }
}

static void waimmortal_flushPendingReceiptsWithContext(XMPPConnectionMain *connection, NSString *jid, NSManagedObjectContext *fallbackContext) {
    if (!connection) return;
    NSMutableArray<WAImmortalPendingReceipt *> *all = [NSMutableArray array];
    @synchronized (waimmortal_receiptsLock()) {
        NSMutableDictionary *chats = waimmortal_connectionChats(connection, NO);
        if (!chats.count) return;
        NSArray *batches = jid ? (chats[jid] ? @[chats[jid]] : @[]) : chats.allValues;
        for (NSArray<WAImmortalPendingReceipt *> *entries in batches) {
            for (WAImmortalPendingReceipt *entry in entries) {
                if (entry.flushing) continue;
                entry.flushing = YES;
                [all addObject:entry];
            }
        }
    }
    if (!all.count) return;

    NSMapTable<NSPersistentStoreCoordinator *, NSManagedObjectContext *> *liveByPSC =
        [NSMapTable weakToStrongObjectsMapTable];
    if (fallbackContext && fallbackContext.persistentStoreCoordinator &&
        (fallbackContext.concurrencyType == NSPrivateQueueConcurrencyType ||
         fallbackContext.concurrencyType == NSMainQueueConcurrencyType)) {
        [liveByPSC setObject:fallbackContext forKey:fallbackContext.persistentStoreCoordinator];
    }
    for (WAImmortalPendingReceipt *entry in all) {
        NSManagedObjectContext *ctx = entry.context;
        if (ctx && ctx.persistentStoreCoordinator &&
            (ctx.concurrencyType == NSPrivateQueueConcurrencyType ||
             ctx.concurrencyType == NSMainQueueConcurrencyType) &&
            ![liveByPSC objectForKey:ctx.persistentStoreCoordinator]) {
            [liveByPSC setObject:ctx forKey:ctx.persistentStoreCoordinator];
        }
    }

    NSMapTable<NSManagedObjectContext *, NSMutableArray *> *byContext = [NSMapTable strongToStrongObjectsMapTable];
    NSMutableArray *other = [NSMutableArray array];
    for (WAImmortalPendingReceipt *entry in all) {
        NSManagedObjectContext *context = entry.context;
        if (!context && entry.objectID && entry.coordinator) {
            context = [liveByPSC objectForKey:entry.coordinator];
            if (!context) {
                context = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSPrivateQueueConcurrencyType];
                context.persistentStoreCoordinator = entry.coordinator;
                [liveByPSC setObject:context forKey:entry.coordinator];
            }
        }
        if (!context ||
            (context.concurrencyType != NSPrivateQueueConcurrencyType &&
             context.concurrencyType != NSMainQueueConcurrencyType)) {
            [other addObject:entry];
            continue;
        }
        NSMutableArray *batch = [byContext objectForKey:context];
        if (!batch) {
            batch = [NSMutableArray array];
            [byContext setObject:batch forKey:context];
        }
        [batch addObject:entry];
    }
    for (NSManagedObjectContext *context in byContext) {
        NSArray *batch = [byContext objectForKey:context];
        @try {
            [context performBlock:^{
                waimmortal_sendReceiptBatch(connection, batch, context);
            }];
        } @catch (NSException *exception) {
            waimmortal_finishReceiptBatch(connection, batch, NO);
        }
    }
    if (other.count) waimmortal_sendReceiptBatch(connection, other, nil);
}

static void waimmortal_flushPendingReceipts(XMPPConnectionMain *connection, NSString *jid) {
    waimmortal_flushPendingReceiptsWithContext(connection, jid, nil);
}

// Check and change the mode under the same lock used by receipt producers.
BOOL waimmortal_disableManualTicks(WAIReceiptDecision decision) {
    WAImmortalSettings *settings = [WAImmortalSettings sharedSettings];
    @synchronized (waimmortal_receiptsLock()) {
        for (WAImmortalWeakConnection *holder in gWAIConnectionHolders) {
            NSMutableDictionary *chats = waimmortal_connectionChats(holder.connection, NO);
            if (!chats.count) continue;
            if (decision == WAIReceiptAskIfPending) return NO;
            if (decision == WAIReceiptDiscard) {
                for (NSArray *entries in chats.allValues) {
                    for (WAImmortalPendingReceipt *entry in entries) entry.discarded = YES;
                }
                [chats removeAllObjects];
            }
        }
        settings.manualBlueTicks = NO;
        return YES;
    }
}

static void waimmortal_flushAllPendingReceipts(void) {
    NSMutableArray<XMPPConnectionMain *> *connections = [NSMutableArray array];
    @synchronized (waimmortal_receiptsLock()) {
        for (NSInteger i = (NSInteger)gWAIConnectionHolders.count - 1; i >= 0; i--) {
            XMPPConnectionMain *conn = gWAIConnectionHolders[(NSUInteger)i].connection;
            if (!conn) {
                [gWAIConnectionHolders removeObjectAtIndex:(NSUInteger)i];
                continue;
            }
            [connections addObject:conn];
        }
    }
    for (XMPPConnectionMain *conn in connections) {
        waimmortal_flushPendingReceipts(conn, nil);
    }
}

static XMPPConnectionMain *waimmortal_receiptConnection(id sender, id message, NSString *jid) {
    XMPPConnectionMain *direct = waimmortal_safeObjectProperty(sender, @selector(xmppConnection));
    if (direct) return direct;

    id owner = waimmortal_safeObjectProperty(sender, @selector(userContext));
    NSManagedObjectContext *context = [message isKindOfClass:[NSManagedObject class]] ?
                                      [(NSManagedObject *)message managedObjectContext] : nil;
    NSPersistentStoreCoordinator *psc = context.persistentStoreCoordinator;
    NSMutableArray *connections = [NSMutableArray array];
    @synchronized (waimmortal_receiptsLock()) {
        for (NSInteger i = (NSInteger)gWAIConnectionHolders.count - 1; i >= 0; i--) {
            XMPPConnectionMain *conn = gWAIConnectionHolders[(NSUInteger)i].connection;
            if (!conn) {
                [gWAIConnectionHolders removeObjectAtIndex:(NSUInteger)i];
                continue;
            }
            [connections addObject:conn];
        }
    }
    XMPPConnectionMain *match = nil;
    for (XMPPConnectionMain *connection in connections) {
        id connectionOwner = waimmortal_safeObjectProperty(connection, @selector(userContext));
        if (owner && connectionOwner && owner != connectionOwner) continue;
        BOOL sameAccount = owner && owner == connectionOwner;
        @synchronized (waimmortal_receiptsLock()) {
            NSArray<WAImmortalPendingReceipt *> *entries = waimmortal_connectionChats(connection, NO)[jid];
            if (!entries.count) continue;
            for (WAImmortalPendingReceipt *entry in entries) {
                NSPersistentStoreCoordinator *entryPSC = entry.context.persistentStoreCoordinator ?: entry.coordinator;
                if (context && (entry.context == context || (psc && entryPSC == psc))) {
                    sameAccount = YES;
                    break;
                }
            }
        }
        if (sameAccount) {
            if (match) return nil;
            match = connection;
        }
    }
    return match;
}

static NSArray *waimmortal_filterOutgoingReceipts(XMPPConnectionMain *connection, NSArray *messages) {
    if (!messages.count) return nil;
    if ([[NSThread currentThread].threadDictionary[kWAImmortalFlushingReceipts] boolValue]) return messages;

    WAImmortalSettings *settings = [WAImmortalSettings sharedSettings];
    BOOL manual = settings.manualBlueTicks;
    if (!manual && !settings.anonymousStatus) {
        waimmortal_flushPendingReceipts(connection, nil);
        return messages;
    }

    NSMutableArray *passthrough = [NSMutableArray array];
    for (id message in messages) {
        NSString *jid = waimmortal_stringFromJID(waimmortal_safeObjectProperty(message, @selector(chatJID)));
        if (waimmortal_isStatusJID(jid)) {
            if (!settings.anonymousStatus) [passthrough addObject:message];
            continue;
        }
        if (!manual) {
            [passthrough addObject:message];
            continue;
        }

        // If a receipt cannot be deferred safely, never send it early.
        if (!jid.length) continue;
        WAImmortalPendingReceipt *entry = waimmortal_pendingReceipt(message, jid);
        if (!entry) continue;
        @synchronized (waimmortal_receiptsLock()) {
            if (!settings.manualBlueTicks) continue;
            NSMutableDictionary *chats = waimmortal_connectionChats(connection, YES);
            if (!chats) continue;
            NSMutableArray<WAImmortalPendingReceipt *> *queued = chats[jid];
            if (!queued) {
                queued = [NSMutableArray array];
                chats[jid] = queued;
            }
            BOOL duplicate = NO;
            for (WAImmortalPendingReceipt *pending in queued) {
                if (entry.objectID ? [entry.objectID isEqual:pending.objectID] : entry.legacyMessage == pending.legacyMessage) {
                    duplicate = YES;
                    break;
                }
            }
            if (!duplicate) {
                if (queued.count >= kWAImmortalMaxPendingReceiptsPerChat) {
                    NSUInteger oldest = 0;
                    while (oldest < queued.count && queued[oldest].flushing) oldest++;
                    if (oldest == queued.count) continue;
                    [queued removeObjectAtIndex:oldest];
                }
                [queued addObject:entry];
            }
        }
    }
    if (!settings.manualBlueTicks) waimmortal_flushPendingReceipts(connection, nil);
    return passthrough;
}

static NSArray *waimmortal_filterOutgoingViewReceipts(NSArray *messages, BOOL isStatusReceipt) {
    if (!messages.count) return nil;
    if (![WAImmortalSettings sharedSettings].anonymousStatus) return messages;
    if (isStatusReceipt) return nil;
    NSMutableArray *passthrough = nil;
    for (NSUInteger i = 0; i < messages.count; i++) {
        id message = messages[i];
        NSString *jid = waimmortal_stringFromJID(waimmortal_safeObjectProperty(message, @selector(chatJID)));
        if (waimmortal_isStatusJID(jid)) {
            if (!passthrough) {
                passthrough = [NSMutableArray arrayWithCapacity:messages.count - 1];
                for (NSUInteger j = 0; j < i; j++) {
                    [passthrough addObject:messages[j]];
                }
            }
        } else if (passthrough) {
            [passthrough addObject:message];
        }
    }
    return passthrough ?: messages;
}

%hook XMPPConnectionMain

- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages {
    WAI_OBSERVE(XMPPConnectionMain, _cmd);
    NSArray *toSend = waimmortal_filterOutgoingReceipts(self, messages);
    if (!toSend.count) return;
    NSMutableDictionary *threadDictionary = [NSThread currentThread].threadDictionary;
    id previous = threadDictionary[kWAImmortalFlushingReceipts];
    threadDictionary[kWAImmortalFlushingReceipts] = @YES;
    @try {
        // The single-argument method calls the other interception point on newer builds.
        %orig(toSend);
    } @finally {
        if (previous) threadDictionary[kWAImmortalFlushingReceipts] = previous;
        else [threadDictionary removeObjectForKey:kWAImmortalFlushingReceipts];
    }
}

- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages peripheralDeviceOrigin:(id)origin {
    WAI_OBSERVE(XMPPConnectionMain, _cmd);
    NSArray *toSend = waimmortal_filterOutgoingReceipts(self, messages);
    if (!toSend.count) return;
    NSMutableDictionary *threadDictionary = [NSThread currentThread].threadDictionary;
    id previous = threadDictionary[kWAImmortalFlushingReceipts];
    threadDictionary[kWAImmortalFlushingReceipts] = @YES;
    @try {
        %orig(toSend, origin);
    } @finally {
        if (previous) threadDictionary[kWAImmortalFlushingReceipts] = previous;
        else [threadDictionary removeObjectForKey:kWAImmortalFlushingReceipts];
    }
}

- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages {
    NSArray *toSend = waimmortal_filterOutgoingViewReceipts(messages, NO);
    if (!toSend.count) return;
    %orig(toSend);
}

- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages isStatusReceipt:(BOOL)isStatusReceipt {
    WAI_OBSERVE(XMPPConnectionMain, _cmd);
    NSArray *toSend = waimmortal_filterOutgoingViewReceipts(messages, isStatusReceipt);
    if (!toSend.count) return;
    %orig(toSend, isStatusReceipt);
}

- (void)sendPlayedReceiptsForMessages:(NSArray *)messages {
    WAI_OBSERVE(XMPPConnectionMain, _cmd);
    if ([WAImmortalSettings sharedSettings].stealthVoiceNotes) {
        return;
    }
    %orig(messages);
}

- (void)sendPresenceWithNickname:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) {
        return; // Suppress outgoing presence
    }
    %orig(arg1);
}

- (void)presenceController:(id)arg1 presenceDidChangeTo:(unsigned long long)arg2 {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) {
        return;
    }
    %orig(arg1, arg2);
}

- (void)presenceController:(id)arg1 sendStanza:(id)arg2 {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) {
        NSString *cName = NSStringFromClass([arg2 class]);
        if ([cName containsString:@"Presence"]) {
            return;
        }
    }
    %orig(arg1, arg2);
}

%end

// WhatsApp 26.x sends presence from XMPPPresenceController(Main), not XMPPConnectionMain
%hook XMPPPresenceController

- (void)sendPresenceWithNickname:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) return;
    %orig(arg1);
}

%end

%hook XMPPPresenceControllerMain

- (void)sendPresence {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) return;
    %orig;
}

- (void)sendPresenceWithNickname:(id)arg1 {
    WAI_OBSERVE(XMPPPresenceControllerMain, _cmd);
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) return;
    %orig(arg1);
}

- (void)sendPresenceWithNickname:(id)arg1 deviceAvailable:(BOOL)available {
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) return;
    %orig(arg1, available);
}

- (void)reallySendPresenceWithNickname:(id)nickname presence:(unsigned long long)presence {
    WAI_OBSERVE(XMPPPresenceControllerMain, _cmd);
    if ([WAImmortalSettings sharedSettings].freezeLastSeen) return;
    %orig(nickname, presence);
}

- (void)reportChatState:(unsigned long long)state forJID:(id)jid needsChatStateUpdate:(BOOL)update isMetaAIMentioned:(BOOL)ai mentionedAgentJID:(id)agentJID {
    WAI_OBSERVE(XMPPPresenceControllerMain, _cmd);
    if ([WAImmortalSettings sharedSettings].disableTyping && (state == 1 || state == 2)) {
        return;
    }
    %orig(state, jid, update, ai, agentJID);
}

%end

// -------------------------------------------------------------
// 4. Privacy & Stealth: Disable Typing & Send Handling
// -------------------------------------------------------------
%hook WAChatManager

- (void)changeOutgoingChatState:(unsigned long long)arg1 forJID:(id)arg2 {
    if ([WAImmortalSettings sharedSettings].disableTyping && (arg1 == 1 || arg1 == 2)) {
        return; // Drop composing / recording states entirely
    }
    %orig(arg1, arg2);
}

- (void)changeOutgoingChatState:(unsigned long long)arg1 forChatJID:(id)arg2 {
    if ([WAImmortalSettings sharedSettings].disableTyping && (arg1 == 1 || arg1 == 2)) {
        return;
    }
    %orig(arg1, arg2);
}

- (void)changeOutgoingChatState:(unsigned long long)arg1 forChatJID:(id)arg2 needsChatStateUpdate:(BOOL)arg3 isMetaAIMentioned:(BOOL)arg4 mentionedAgentJID:(id)arg5 {
    WAI_OBSERVE(WAChatManager, _cmd);
    if ([WAImmortalSettings sharedSettings].disableTyping && (arg1 == 1 || arg1 == 2)) {
        return;
    }
    %orig(arg1, arg2, arg3, arg4, arg5);
}

static void waimmortal_handleOutgoingMessageSent(id msg, id sender) {
    if (!msg) return;
    BOOL duplicate = NO;
    @synchronized (waimmortal_lastSentMsgLock()) {
        duplicate = (msg == gLastSentMsg);
        if (!duplicate) gLastSentMsg = msg;
    }

    WAImmortalSettings *settings = [WAImmortalSettings sharedSettings];
    if (settings.sendHaptics && !duplicate) {
        dispatch_async(dispatch_get_main_queue(), ^{
            UIImpactFeedbackGenerator *feedback = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
            [feedback prepare];
            [feedback impactOccurred];
        });
    }
    if (!settings.manualBlueTicks) return;

    NSString *jid = waimmortal_stringFromJID(waimmortal_safeObjectProperty(msg, @selector(chatJID)));
    if (jid.length && !waimmortal_isStatusJID(jid)) {
        NSManagedObjectContext *replyContext = [msg isKindOfClass:[NSManagedObject class]] ?
            [(NSManagedObject *)msg managedObjectContext] : nil;
        waimmortal_flushPendingReceiptsWithContext(waimmortal_receiptConnection(sender, msg, jid), jid, replyContext);
    }
}

- (void)sendMessage:(id)msg {
    %orig(msg);
    waimmortal_handleOutgoingMessageSent(msg, self);
}

%end

%hook WAMessageSender

- (void)sendMessage:(id)msg {
    WAI_OBSERVE(WAMessageSender, _cmd);
    %orig(msg);
    waimmortal_handleOutgoingMessageSent(msg, self);
}

- (void)sendMessage:(id)msg transaction:(id)tx {
    %orig(msg, tx);
    waimmortal_handleOutgoingMessageSent(msg, self);
}

- (void)sendMessage:(id)msg sticker:(id)sticker transaction:(id)tx {
    %orig(msg, sticker, tx);
    waimmortal_handleOutgoingMessageSent(msg, self);
}

%end

// -------------------------------------------------------------
// 5. Privacy & Stealth: Anti-Revoke (Keep Deleted Messages)
// -------------------------------------------------------------
// Track revoked message IDs separately and draw a non-intrusive badge on the cell instead of
// mutating WAMessage.text, so forwarded, quoted, copied and searched text stays untouched.
static const NSInteger kWAIRevokedBadgeTag = 88412;
static char kWAIRevokedBadgeKey;
static char kWAICellRevokedCacheKey;
static NSHashTable<UIView *> *gWAITrackedMessageCells = nil;
static atomic_bool gWAIHasShownAnyRevokedBadge = false;

@interface WAImmortalCellRevokedCache : NSObject
@property (nonatomic, weak) id cellData;
@property (nonatomic) BOOL hadCellData;
@property (nonatomic, weak) id focusedMessage;
@property (nonatomic) BOOL hadFocused;
@property (nonatomic) uint64_t generation;
@property (nonatomic) BOOL hasRevoked;
@end

@implementation WAImmortalCellRevokedCache
@end

static NSString *waimmortal_revokedMessageKey(id message) {
    if (!message || waimmortal_isProxyObject(message)) return nil;
    NSString *uniqueKey = waimmortal_safeStringProperty(message, @selector(uniqueKey));
    if (uniqueKey.length > 0) return uniqueKey;
    NSString *stanzaID = waimmortal_safeStringProperty(message, @selector(stanzaID));
    if (stanzaID.length > 0) {
        NSString *jid = waimmortal_stringFromJID(waimmortal_safeObjectProperty(message, @selector(chatJID)));
        return jid.length > 0 ? [NSString stringWithFormat:@"%@|%@", jid, stanzaID] : stanzaID;
    }
    if ([message isKindOfClass:[NSManagedObject class]]) {
        NSManagedObjectID *oid = ((NSManagedObject *)message).objectID;
        if (oid && !oid.isTemporaryID) {
            NSString *uri = oid.URIRepresentation.absoluteString;
            if (uri.length > 0) return uri;
        }
    }
    return nil;
}

static BOOL waimmortal_isFromMeMessage(id message) {
    if (!message || waimmortal_isProxyObject(message)) return NO;
    SEL sel = @selector(isFromMe);
    Method m = class_getInstanceMethod(object_getClass(message), sel);
    if (m && method_getNumberOfArguments(m) == 2) {
        char ret[16] = {0};
        method_getReturnType(m, ret, sizeof(ret));
        if (waimmortal_isBoolEncoding(ret[0])) {
            return ((BOOL (*)(id, SEL))objc_msgSend)(message, sel);
        }
    }
    @try {
        if ([message respondsToSelector:sel]) {
            return [[message valueForKey:@"isFromMe"] boolValue];
        }
    } @catch (NSException *e) {}
    return NO;
}

static BOOL waimmortal_isMessageRevoked(id message) {
    if (waimmortal_revokedStoreCount() == 0) return NO;
    NSString *key = waimmortal_revokedMessageKey(message);
    return [NSThread isMainThread]
        ? waimmortal_isMessageRevokedByKeyNonBlocking(key)
        : waimmortal_isMessageRevokedByKey(key);
}

static void waimmortal_refreshTrackedMessageCells(void);

static void (^const kWAIRefreshTrackedCellsCompletion)(void) = ^{
    waimmortal_refreshTrackedMessageCells();
};

static void waimmortal_markMessageRevoked(id message) {
    NSString *key = waimmortal_revokedMessageKey(message);
    if (!key.length) return;
    waimmortal_markMessageRevokedByKey(key, ^{
        waimmortal_refreshTrackedMessageCells();
    });
}

static NSHashTable<UIView *> *waimmortal_trackedMessageCells(void) {
    if (!gWAITrackedMessageCells) gWAITrackedMessageCells = [NSHashTable weakObjectsHashTable];
    return gWAITrackedMessageCells;
}

static void waimmortal_invalidateCellRevokedCache(UIView *view) {
    if (!view) return;
    objc_setAssociatedObject(view, &kWAICellRevokedCacheKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL waimmortal_cellHasRevokedMessage(UIView *target) {
    if (waimmortal_revokedStoreCount() == 0 || !target) return NO;
    uint64_t gen = waimmortal_revokedStoreGeneration();
    id cellData = waimmortal_safeObjectProperty(target, @selector(cellData));
    id focused = waimmortal_safeObjectProperty(target, @selector(focusedMessage));
    BOOL hadCellData = (cellData != nil);
    BOOL hadFocused = (focused != nil);

    WAImmortalCellRevokedCache *cache = objc_getAssociatedObject(target, &kWAICellRevokedCacheKey);
    if (cache &&
        cache.generation == gen &&
        cache.cellData == cellData &&
        cache.hadCellData == hadCellData &&
        cache.focusedMessage == focused &&
        cache.hadFocused == hadFocused) {
        return cache.hasRevoked;
    }

    BOOL found = NO;
    if (cellData) {
        id messages = waimmortal_safeObjectProperty(cellData, @selector(messages));
        if ([messages isKindOfClass:[NSArray class]]) {
            for (id msg in (NSArray *)messages) {
                if (waimmortal_isMessageRevoked(msg)) { found = YES; break; }
            }
        }
        if (!found) {
            id single = waimmortal_safeObjectProperty(cellData, @selector(message));
            if (single && waimmortal_isMessageRevoked(single)) found = YES;
        }
    }
    if (!found && focused && waimmortal_isMessageRevoked(focused)) {
        found = YES;
    }

    if (!cache) {
        cache = [[WAImmortalCellRevokedCache alloc] init];
        objc_setAssociatedObject(target, &kWAICellRevokedCacheKey, cache, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    cache.cellData = cellData;
    cache.hadCellData = hadCellData;
    cache.focusedMessage = focused;
    cache.hadFocused = hadFocused;
    cache.generation = gen;
    cache.hasRevoked = found;
    return found;
}

static UIView *waimmortal_resolveRevokedBadgeTarget(UIView *view) {
    if (!view) return nil;
    if ([view isKindOfClass:[UITableViewCell class]]) return view;
    id parentCell = waimmortal_safeObjectProperty(view, @selector(parentTableViewCell));
    if ([parentCell isKindOfClass:[UITableViewCell class]]) return (UIView *)parentCell;
    UIView *sup = view.superview;
    while (sup) {
        if ([sup isKindOfClass:[UITableViewCell class]]) return sup;
        sup = sup.superview;
    }
    return view;
}

static UIView *waimmortal_badgeHostForTarget(UIView *target) {
    if ([target isKindOfClass:[UITableViewCell class]]) {
        return ((UITableViewCell *)target).contentView ?: target;
    }
    return target;
}

static UIView *waimmortal_cachedRevokedBadge(UIView *host) {
    if (!host) return nil;
    return objc_getAssociatedObject(host, &kWAIRevokedBadgeKey);
}

static void waimmortal_hideRevokedBadgeOnView(UIView *view) {
    if (!view || ![NSThread isMainThread]) return;
    waimmortal_invalidateCellRevokedCache(view);
    if (!atomic_load(&gWAIHasShownAnyRevokedBadge)) return;
    UIView *target = waimmortal_resolveRevokedBadgeTarget(view);
    if (target != view) waimmortal_invalidateCellRevokedCache(target);
    UIView *host = waimmortal_badgeHostForTarget(target);
    UIView *badge = waimmortal_cachedRevokedBadge(host);
    if (badge) badge.hidden = YES;
}

static UIView *waimmortal_createRevokedBadgeView(void) {
    UIView *pill = [[UIView alloc] initWithFrame:CGRectZero];
    pill.tag = kWAIRevokedBadgeTag;
    pill.userInteractionEnabled = NO;
    pill.isAccessibilityElement = NO;
    pill.backgroundColor = [UIColor colorWithRed:0.78 green:0.16 blue:0.18 alpha:0.90];
    pill.layer.cornerRadius = 9.0;
    pill.layer.masksToBounds = YES;

    CGFloat x = 6.0;
    if (@available(iOS 13.0, *)) {
        UIImage *img = [UIImage systemImageNamed:@"trash.fill"];
        if (img) {
            UIImageView *iv = [[UIImageView alloc] initWithImage:img];
            iv.tintColor = [UIColor whiteColor];
            iv.contentMode = UIViewContentModeScaleAspectFit;
            iv.frame = CGRectMake(x, 4.0, 10.0, 10.0);
            [pill addSubview:iv];
            x += 13.0;
        }
    }

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectZero];
    lbl.text = WAI_LOC(@"Deleted", @"Silindi");
    lbl.font = [UIFont systemFontOfSize:10.0 weight:UIFontWeightSemibold];
    lbl.textColor = [UIColor whiteColor];
    [lbl sizeToFit];
    CGFloat lblW = ceil(lbl.bounds.size.width);
    CGFloat lblH = ceil(lbl.bounds.size.height);
    lbl.frame = CGRectMake(x, floor((18.0 - lblH) / 2.0), lblW, lblH);
    [pill addSubview:lbl];

    pill.frame = CGRectMake(0.0, 0.0, x + lblW + 6.0, 18.0);
    return pill;
}

static void waimmortal_updateRevokedBadgeWithTarget(UIView *view, UIView *preResolvedTarget) {
    if (!view || ![NSThread isMainThread]) return;

    BOOL antiRevokeOn = [WAImmortalSettings sharedSettings].antiRevoke;
    size_t revokedCount = 0;
    if (antiRevokeOn) {
        waimmortal_preloadRevokedStoreAsyncWithCompletion(kWAIRefreshTrackedCellsCompletion);
        revokedCount = waimmortal_revokedStoreCount();
    }
    if (!antiRevokeOn || revokedCount == 0) {
        if (!atomic_load(&gWAIHasShownAnyRevokedBadge)) {
            if ([view isKindOfClass:[UITableViewCell class]] || preResolvedTarget == view) {
                [waimmortal_trackedMessageCells() addObject:view];
            }
            return;
        }
        UIView *target = preResolvedTarget ?: waimmortal_resolveRevokedBadgeTarget(view);
        if (!target) return;
        UIView *host = waimmortal_badgeHostForTarget(target);
        UIView *badge = waimmortal_cachedRevokedBadge(host);
        if (badge) badge.hidden = YES;
        if (target == view) {
            [waimmortal_trackedMessageCells() addObject:target];
        }
        return;
    }

    UIView *target = preResolvedTarget ?: waimmortal_resolveRevokedBadgeTarget(view);
    if (!target) return;

    UIView *host = waimmortal_badgeHostForTarget(target);
    if (!host) return;
    UIView *badge = waimmortal_cachedRevokedBadge(host);

    [waimmortal_trackedMessageCells() addObject:target];

    if (!waimmortal_cellHasRevokedMessage(target)) {
        if (badge) badge.hidden = YES;
        return;
    }
    if (!badge) {
        badge = waimmortal_createRevokedBadgeView();
        objc_setAssociatedObject(host, &kWAIRevokedBadgeKey, badge, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        [host addSubview:badge];
        atomic_store(&gWAIHasShownAnyRevokedBadge, true);
    }
    badge.hidden = NO;

    CGRect hostBounds = host.bounds;
    if (CGRectIsEmpty(hostBounds)) return;

    UIView *bubbleRef = nil;
    id container = [target isKindOfClass:[UITableViewCell class]]
        ? waimmortal_safeObjectProperty(target, @selector(containerView))
        : target;
    if ([container isKindOfClass:[UIView class]]) {
        id bg = waimmortal_safeObjectProperty(container, @selector(backgroundBubbleView));
        if ([bg isKindOfClass:[UIView class]] && !CGRectIsEmpty(((UIView *)bg).bounds)) {
            bubbleRef = (UIView *)bg;
        } else if (!CGRectIsEmpty(((UIView *)container).bounds)) {
            bubbleRef = (UIView *)container;
        }
    }

    CGRect bubbleRect = bubbleRef ? [bubbleRef convertRect:bubbleRef.bounds toView:host] : hostBounds;
    if (CGRectIsEmpty(bubbleRect)) bubbleRect = hostBounds;

    CGFloat bw = badge.bounds.size.width;
    CGFloat bh = badge.bounds.size.height;
    BOOL isRTL = ([UIView userInterfaceLayoutDirectionForSemanticContentAttribute:host.semanticContentAttribute] == UIUserInterfaceLayoutDirectionRightToLeft);

    CGFloat bx, by;
    if (!isRTL) {
        if (CGRectGetMaxX(bubbleRect) + 6.0 + bw <= CGRectGetWidth(hostBounds) - 8.0) {
            bx = CGRectGetMaxX(bubbleRect) + 6.0;
            by = MAX(2.0, MIN(CGRectGetHeight(hostBounds) - bh - 2.0, CGRectGetMaxY(bubbleRect) - bh - 2.0));
        } else {
            bx = MAX(4.0, CGRectGetMaxX(bubbleRect) - bw - 6.0);
            by = MAX(2.0, CGRectGetMinY(bubbleRect) + 4.0);
        }
    } else {
        if (CGRectGetMinX(bubbleRect) - 6.0 - bw >= 8.0) {
            bx = CGRectGetMinX(bubbleRect) - 6.0 - bw;
            by = MAX(2.0, MIN(CGRectGetHeight(hostBounds) - bh - 2.0, CGRectGetMaxY(bubbleRect) - bh - 2.0));
        } else {
            bx = MIN(CGRectGetWidth(hostBounds) - bw - 4.0, CGRectGetMinX(bubbleRect) + 6.0);
            by = MAX(2.0, CGRectGetMinY(bubbleRect) + 4.0);
        }
    }

    badge.frame = CGRectMake(floor(bx), floor(by), bw, bh);
    if (host.subviews.lastObject != badge) {
        [host bringSubviewToFront:badge];
    }
}

static void waimmortal_updateRevokedBadgeForView(UIView *view) {
    waimmortal_updateRevokedBadgeWithTarget(view, nil);
}

static void waimmortal_refreshTrackedMessageCells(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ waimmortal_refreshTrackedMessageCells(); });
        return;
    }
    for (UIView *cell in waimmortal_trackedMessageCells().allObjects) {
        waimmortal_invalidateCellRevokedCache(cell);
        waimmortal_updateRevokedBadgeForView(cell);
    }
}

@interface WAMessageBubbleTableViewCell : UITableViewCell
@end

@interface WAMessageContainerView : UIView
@end

%hook WAMessageBubbleTableViewCell

- (void)layoutSubviews {
    %orig;
    waimmortal_updateRevokedBadgeForView(self);
}

- (void)didMoveToWindow {
    %orig;
    if (self.window) {
        waimmortal_updateRevokedBadgeForView(self);
    }
}

- (void)prepareForReuse {
    waimmortal_hideRevokedBadgeOnView(self);
    %orig;
}

%end

%hook WAMessageContainerView

- (void)setCellData:(id)cellData bindingProps:(id)props alwaysHighlighted:(BOOL)highlighted highlightedWords:(id)words {
    WAI_OBSERVE(WAMessageContainerView, _cmd);
    %orig(cellData, props, highlighted, words);
    if ([NSThread isMainThread]) {
        waimmortal_invalidateCellRevokedCache(self);
        [waimmortal_trackedMessageCells() addObject:self];
    }
    waimmortal_updateRevokedBadgeForView(self);
}

- (void)updateContainerViewWithCellData:(id)cellData bindingProps:(id)props {
    %orig(cellData, props);
    if ([NSThread isMainThread]) {
        waimmortal_invalidateCellRevokedCache(self);
        [waimmortal_trackedMessageCells() addObject:self];
    }
    waimmortal_updateRevokedBadgeForView(self);
}

- (void)layoutSubviews {
    %orig;
    if (!atomic_load(&gWAIHasShownAnyRevokedBadge)) {
        if (![WAImmortalSettings sharedSettings].antiRevoke) return;
        waimmortal_preloadRevokedStoreAsyncWithCompletion(kWAIRefreshTrackedCellsCompletion);
        if (waimmortal_revokedStoreCount() == 0) {
            UIView *target = waimmortal_resolveRevokedBadgeTarget(self);
            if (target == self) {
                [waimmortal_trackedMessageCells() addObject:self];
            }
            return;
        }
    }
    UIView *target = waimmortal_resolveRevokedBadgeTarget(self);
    if (target == self) {
        waimmortal_updateRevokedBadgeWithTarget(self, target);
    }
}

- (void)prepareForReuse {
    waimmortal_hideRevokedBadgeOnView(self);
    %orig;
}

%end

struct WAIBlockDescriptor1 {
    unsigned long int reserved;
    unsigned long int size;
};

struct WAIBlockDescriptor2 {
    void (*copy)(void *dst, const void *src);
    void (*dispose)(const void *);
};

struct WAIBlockDescriptor3 {
    const char *signature;
};

struct WAIBlockLiteral {
    void *isa;
    int flags;
    int reserved;
    void (*invoke)(void *, ...);
    struct WAIBlockDescriptor1 *descriptor;
};

static char waimmortal_stripObjCTypeQualifiers(const char *type) {
    if (!type) return '\0';
    while (*type == 'r' || *type == 'n' || *type == 'N' ||
           *type == 'o' || *type == 'O' || *type == 'R' || *type == 'V') {
        type++;
    }
    return *type;
}

static BOOL waimmortal_isBoolBlockArg(char t)  { return t == 'B' || t == 'c' || t == 'C'; }
static BOOL waimmortal_isInt32BlockArg(char t) { return t == 'i' || t == 'I' || t == 's' || t == 'S'; }
static BOOL waimmortal_isInt64BlockArg(char t) { return t == 'q' || t == 'Q' || t == 'l' || t == 'L'; }
static BOOL waimmortal_isObjBlockArg(char t)   { return t == '@'; }

static void waimmortal_invokeCompletionBlock(id completion, BOOL defaultBool) {
    if (!completion) return;
    Class blkCls = NSClassFromString(@"NSBlock");
    if (blkCls && ![completion isKindOfClass:blkCls]) return;

    @try {
        struct WAIBlockLiteral *blk = (struct WAIBlockLiteral *)(__bridge void *)completion;
        const int kBlockHasCopyDispose = (1 << 25);
        const int kBlockHasSignature = (1 << 30);
        if (!blk || !blk->invoke || !blk->descriptor || !(blk->flags & kBlockHasSignature)) return;

        const uint8_t *descPtr = (const uint8_t *)blk->descriptor + sizeof(struct WAIBlockDescriptor1);
        if (blk->flags & kBlockHasCopyDispose) descPtr += sizeof(struct WAIBlockDescriptor2);
        const char *sig = ((const struct WAIBlockDescriptor3 *)descPtr)->signature;
        if (!sig || !sig[0]) return;

        NSMethodSignature *ms = [NSMethodSignature signatureWithObjCTypes:sig];
        if (!ms) return;
        char retType = waimmortal_stripObjCTypeQualifiers([ms methodReturnType]);
        if (retType != 'v' && !waimmortal_isBoolBlockArg(retType) &&
            !waimmortal_isInt32BlockArg(retType) && !waimmortal_isInt64BlockArg(retType) &&
            retType != 'd' && retType != 'f') return;

        NSUInteger argc = ms.numberOfArguments;
        if (argc <= 1) {
            ((void (^)(void))completion)();
            return;
        }
        if (argc == 2) {
            char t1 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:1]);
            if (waimmortal_isBoolBlockArg(t1))       ((void (^)(BOOL))completion)(defaultBool);
            else if (waimmortal_isInt32BlockArg(t1)) ((void (^)(int))completion)(defaultBool ? 1 : 0);
            else if (waimmortal_isInt64BlockArg(t1)) ((void (^)(long))completion)(defaultBool ? 1L : 0L);
            else if (t1 == 'd')                      ((void (^)(double))completion)(0.0);
            else if (t1 == 'f')                      ((void (^)(float))completion)(0.0f);
            else if (waimmortal_isObjBlockArg(t1))   ((void (^)(id))completion)(nil);
            return;
        }
        if (argc == 3) {
            char t1 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:1]);
            char t2 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:2]);
            BOOL t1Bool = waimmortal_isBoolBlockArg(t1);
            BOOL t2Bool = waimmortal_isBoolBlockArg(t2);
            BOOL t1Int32 = waimmortal_isInt32BlockArg(t1);
            BOOL t1Int64 = waimmortal_isInt64BlockArg(t1);
            BOOL t1Obj = waimmortal_isObjBlockArg(t1);
            BOOL t2Obj = waimmortal_isObjBlockArg(t2);
            if (t1Bool && t2Bool)      ((void (^)(BOOL, BOOL))completion)(defaultBool, NO);
            else if (t1Bool && t2Obj)  ((void (^)(BOOL, id))completion)(defaultBool, nil);
            else if (t1Int32 && t2Obj) ((void (^)(int, id))completion)(defaultBool ? 1 : 0, nil);
            else if (t1Int64 && t2Obj) ((void (^)(long, id))completion)(defaultBool ? 1L : 0L, nil);
            else if (t1Obj && t2Bool)  ((void (^)(id, BOOL))completion)(nil, defaultBool);
            else if (t1Obj && t2Obj)   ((void (^)(id, id))completion)(nil, nil);
            return;
        }
        if (argc == 4) {
            char t1 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:1]);
            char t2 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:2]);
            char t3 = waimmortal_stripObjCTypeQualifiers([ms getArgumentTypeAtIndex:3]);
            if (waimmortal_isObjBlockArg(t2) && waimmortal_isObjBlockArg(t3)) {
                if (waimmortal_isBoolBlockArg(t1))       ((void (^)(BOOL, id, id))completion)(defaultBool, nil, nil);
                else if (waimmortal_isInt32BlockArg(t1)) ((void (^)(int, id, id))completion)(defaultBool ? 1 : 0, nil, nil);
                else if (waimmortal_isInt64BlockArg(t1)) ((void (^)(long, id, id))completion)(defaultBool ? 1L : 0L, nil, nil);
                else if (waimmortal_isObjBlockArg(t1))   ((void (^)(id, id, id))completion)(nil, nil, nil);
            }
            return;
        }
    } @catch (NSException *e) {}
}

static void waimmortal_invokeDeleteExpiredCompletion(id completion) {
    waimmortal_invokeCompletionBlock(completion, YES);
}

static BOOL waimmortal_shouldBlockIncomingRevoke(WAMessage *message) {
    if (![WAImmortalSettings sharedSettings].antiRevoke) return NO;
    @try {
        if (waimmortal_isFromMeMessage(message)) return NO;
        waimmortal_markMessageRevoked(message);
    } @catch (NSException *e) {}
    return YES;
}

%hook WAChatStorage

- (void)revokeIncomingMessage:(WAMessage *)message updatedStanzaID:(id)arg2 outOfOrder:(BOOL)arg3 revokeDate:(NSDate *)date deferAction:(id)arg5 {
    if (waimmortal_shouldBlockIncomingRevoke(message)) {
        return; // Prevent deletion from chat database
    }
    %orig(message, arg2, arg3, date, arg5);
}

// WhatsApp 26.x selector (verified identical encoding on WA 26.44.72 and Business 26.46.74)
- (void)revokeIncomingMessage:(WAMessage *)message triggeredByMessageWithID:(id)arg2 onDate:(NSDate *)date outOfOrder:(BOOL)arg4 revokedByAdminUserJID:(id)arg5 deferAction:(id)arg6 {
    WAI_OBSERVE(WAChatStorage, _cmd);
    if (waimmortal_shouldBlockIncomingRevoke(message)) {
        return; // Prevent deletion from chat database
    }
    %orig(message, arg2, date, arg4, arg5, arg6);
}

- (void)deleteExpiredViewOnceContent:(id)arg1 completion:(id)completion {
    WAI_OBSERVE(WAChatStorage, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        if ([arg1 isKindOfClass:[NSArray class]]) {
            NSMutableArray *outgoingOnly = [NSMutableArray array];
            for (id item in (NSArray *)arg1) {
                if (waimmortal_isFromMeMessage(item)) {
                    [outgoingOnly addObject:item];
                }
            }
            if (outgoingOnly.count > 0) {
                %orig(outgoingOnly, completion);
                return;
            }
        } else if ([arg1 isKindOfClass:[NSSet class]]) {
            NSMutableSet *outgoingOnly = [NSMutableSet set];
            for (id item in (NSSet *)arg1) {
                if (waimmortal_isFromMeMessage(item)) {
                    [outgoingOnly addObject:item];
                }
            }
            if (outgoingOnly.count > 0) {
                %orig(outgoingOnly, completion);
                return;
            }
        } else if (waimmortal_isFromMeMessage(arg1)) {
            %orig(arg1, completion);
            return;
        }
        if (completion) {
            Class blkCls = NSClassFromString(@"NSBlock");
            if (!blkCls || [completion isKindOfClass:blkCls]) {
                id completionCopy = [completion copy];
                if ([NSThread isMainThread]) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        waimmortal_invokeDeleteExpiredCompletion(completionCopy);
                    });
                } else {
                    waimmortal_invokeDeleteExpiredCompletion(completionCopy);
                }
            }
        }
        return;
    }
    %orig(arg1, completion);
}

%end

%hook WADecryptedMessagePayloadMessageProcessorRevoke

- (BOOL)shouldQuietlyIgnoreDisallowedRevokeMessageStanza:(id)stanza
                                                   input:(id)input
                                         messageToRevoke:(WAMessage *)messageToRevoke
                                 messageRevocationSignal:(id)signal
                                            revokeTooOld:(BOOL)revokeTooOld
                                           revokePayment:(BOOL)revokePayment
                                     pollAddOptionRevoke:(id)pollAddOptionRevoke {
    WAI_OBSERVE(WADecryptedMessagePayloadMessageProcessorRevoke, _cmd);
    if ([WAImmortalSettings sharedSettings].antiRevoke && messageToRevoke) {
        @try {
            if (waimmortal_isFromMeMessage(messageToRevoke)) {
                return %orig;
            }
            BOOL alreadyIgnored = %orig;
            if (alreadyIgnored) {
                return YES;
            }
            waimmortal_markMessageRevoked(messageToRevoke);
        } @catch (NSException *e) {}
        return YES;
    }
    return %orig;
}

%end

// -------------------------------------------------------------
// 6. Privacy & Stealth: Anti-View-Once (Unlimited Viewing)
// -------------------------------------------------------------
// Mask isViewOnce / isMessageViewOnce ONLY inside save/share action builders so WhatsApp's view-once
// viewer still opens normally from chat while native Save / Share paths remain unlocked.
static __thread BOOL tWAIMaskViewOnceForSave = NO;

static id waimmortal_unwrapMessageObject(id obj) {
    if (!obj || waimmortal_isProxyObject(obj)) return nil;
    static Class sMsgCls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sMsgCls = NSClassFromString(@"WAMessage");
    });
    Class msgCls = sMsgCls ?: NSClassFromString(@"WAMessage");
    if (msgCls && [obj isKindOfClass:msgCls]) return obj;
    if ([obj respondsToSelector:@selector(message)]) {
        id inner = waimmortal_safeObjectProperty(obj, @selector(message));
        if (inner && !waimmortal_isProxyObject(inner)) return inner;
    }
    return obj;
}

static BOOL waimmortal_isRealViewOnce(id rawMsg) {
    id msg = waimmortal_unwrapMessageObject(rawMsg);
    if (!msg) return NO;
    BOOL result = NO;
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = NO;
    @try {
        if ([msg respondsToSelector:@selector(isViewOnce)]) {
            result = [msg isViewOnce];
        }
        if (!result && [msg respondsToSelector:@selector(isMessageViewOnce)]) {
            result = ((BOOL (*)(id, SEL))objc_msgSend)(msg, @selector(isMessageViewOnce));
        }
    } @catch (NSException *e) {
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
    return result;
}

static BOOL waimmortal_isVoiceOrAudioMessage(id msg) {
    @try {
        if ([msg respondsToSelector:@selector(isPTT)] && [msg isPTT]) return YES;
        if ([msg respondsToSelector:@selector(isAudioOrViewOnceAudio)] && [msg isAudioOrViewOnceAudio]) return YES;
    } @catch (NSException *e) {}
    return NO;
}

// Only unlock Save / Forward where a feature asks for it:
//  - Anti-View-Once: real view-once media
//  - Voice Note Exporter: regular (non view-once) voice notes and audio
static BOOL waimmortal_shouldUnlockMediaActions(id msg) {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    if (!s.antiViewOnce && !s.voiceNoteExporter) return NO;
    BOOL viewOnce = waimmortal_isRealViewOnce(msg);
    if (viewOnce) return s.antiViewOnce;
    return s.voiceNoteExporter && waimmortal_isVoiceOrAudioMessage(msg);
}

%hook WAMessage

- (BOOL)isViewOnce {
    WAI_OBSERVE(WAMessage, _cmd);
    if (tWAIMaskViewOnceForSave && [WAImmortalSettings sharedSettings].antiViewOnce) {
        return NO;
    }
    return %orig;
}

- (BOOL)isMessageViewOnce {
    if (tWAIMaskViewOnceForSave && [WAImmortalSettings sharedSettings].antiViewOnce) {
        return NO;
    }
    return %orig;
}

- (BOOL)canOpenViewOnceMessages {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return YES;
    }
    return %orig;
}

- (BOOL)shouldExpireViewOnceContent {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return NO;
    }
    return %orig;
}

- (BOOL)isViewOnceOpened {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return NO;
    }
    return %orig;
}

- (BOOL)isViewOnceExpired {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return NO;
    }
    return %orig;
}

- (void)setViewOnceOpened:(BOOL)opened {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return;
    }
    %orig(opened);
}

- (void)markViewOnceMessageExpiredIfPossible {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return;
    }
    %orig;
}

- (void)setViewOnceDefaultExpiration {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return;
    }
    %orig;
}

- (void)setViewOnceMessageExpirationDate:(id)date postUpdateNotification:(BOOL)notify {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(self)) {
        return;
    }
    %orig(date, notify);
}

- (BOOL)isExpired {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(self) &&
        waimmortal_isRealViewOnce(self)) {
        return NO;
    }
    return %orig;
}

- (void)restoreStateFromViewOnceToEmphemeral {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(self) &&
        waimmortal_isRealViewOnce(self)) {
        return;
    }
    %orig;
}

- (void)logMessageView {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(self) &&
        waimmortal_isRealViewOnce(self)) {
        return;
    }
    %orig;
}

- (void)markMessageAsPlayedWithXMPPConnection:(id)connection {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(self) &&
        waimmortal_isRealViewOnce(self)) {
        return;
    }
    %orig(connection);
}

- (void)setMessageStatus:(int)status allowExternalSideEffects:(BOOL)sideEffects allowsSendingStatusRegression:(BOOL)allowRegression receiptTimestamp:(id)timestamp {
    WAI_OBSERVE(WAMessage, _cmd);
    if ((status == 5 || status == 14) &&
        [WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(self) &&
        waimmortal_isRealViewOnce(self)) {
        return;
    }
    %orig(status, sideEffects, allowRegression, timestamp);
}

- (BOOL)canSaveMedia {
    BOOL origValue = %orig;
    if (origValue) return YES;
    return waimmortal_shouldUnlockMediaActions(self);
}

- (BOOL)containsSaveableMedia {
    BOOL origValue = %orig;
    if (origValue) return YES;
    return waimmortal_shouldUnlockMediaActions(self);
}

- (id)saveableMediaItem {
    id orig = %orig;
    if (orig || !waimmortal_shouldUnlockMediaActions(self)) {
        return orig;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        orig = %orig;
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
    if (!orig) {
        orig = waimmortal_safeObjectProperty(self, @selector(mediaItem));
    }
    return orig;
}

- (void)saveMediaToCameraRoll {
    WAI_OBSERVE(WAMessage, _cmd);
    if (!waimmortal_shouldUnlockMediaActions(self)) {
        %orig;
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig;
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
}

- (void)saveMediaToCameraRollWithSaver:(id)saver {
    if (!waimmortal_shouldUnlockMediaActions(self)) {
        %orig(saver);
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig(saver);
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
}

- (BOOL)canForwardMedia {
    BOOL origValue = %orig;
    if (origValue) return YES;
    return waimmortal_shouldUnlockMediaActions(self);
}

- (BOOL)canBeForwarded {
    BOOL origValue = %orig;
    if (origValue) return YES;
    return waimmortal_shouldUnlockMediaActions(self);
}

- (BOOL)canEverBeForwarded {
    BOOL origValue = %orig;
    if (origValue) return YES;
    return waimmortal_shouldUnlockMediaActions(self);
}

- (BOOL)isFrequentlyForwardedFanoutLimited {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return NO;
    }
    return %orig;
}

- (BOOL)isEligibleForPlayedReceipts {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].stealthVoiceNotes) {
        return NO;
    }
    return %orig;
}

- (BOOL)needsSendPlayedReceipt {
    WAI_OBSERVE(WAMessage, _cmd);
    if ([WAImmortalSettings sharedSettings].stealthVoiceNotes) {
        return NO;
    }
    return %orig;
}

%end

// -------------------------------------------------------------
// 7. Interface: Meta AI Floating Action Button Removal (Preserves Chat List Conversation)
// -------------------------------------------------------------
// didMoveToWindow / viewDidLayoutSubviews run for every view and controller in the app, so class-name
// matching is computed once per class and cached instead of rebuilding strings on every call.
enum {
    kWAIClassFlagComputed  = 1 << 0,
    kWAIClassFlagMetaAI    = 1 << 1,
    kWAIClassFlagBanner    = 1 << 2,
    kWAIClassFlagFABVC     = 1 << 3,
    kWAIClassFlagChatList  = 1 << 4,
};

static CFMutableDictionaryRef gWAIClassFlags = NULL;
static os_unfair_lock gWAIClassFlagsLock = OS_UNFAIR_LOCK_INIT;

static NSUInteger waimmortal_computeClassFlags(Class cls) {
    NSString *cName = NSStringFromClass(cls);
    NSUInteger flags = kWAIClassFlagComputed;
    if ([cName containsString:@"ChatListAIFloatingActionButton"] ||
        [cName containsString:@"FloatingActionButtonLayoutView"] ||
        ([cName containsString:@"FloatingButtonHostView"] &&
         ([cName containsString:@"ChatList"] || [cName containsString:@"MetaAI"]) &&
         ![cName containsString:@"MediaBrowser"]) ||
        [cName containsString:@"WAAIFloatingActionButton"] ||
        [cName containsString:@"AIFloatingAction"]) {
        flags |= kWAIClassFlagMetaAI;
    }
    if (waimmortal_isBannerLikeClassName(cName)) {
        flags |= kWAIClassFlagBanner;
    }
    if ([cName containsString:@"FloatingActionButtonViewController"]) {
        flags |= kWAIClassFlagFABVC;
    }
    if ([cName isEqualToString:@"WAChatListViewController"]) {
        flags |= kWAIClassFlagChatList;
    }
    return flags;
}

static NSUInteger waimmortal_classFlags(Class cls) {
    if (!cls) return 0;
    os_unfair_lock_lock(&gWAIClassFlagsLock);
    if (!gWAIClassFlags) {
        gWAIClassFlags = CFDictionaryCreateMutable(kCFAllocatorDefault, 0, NULL, NULL);
    }
    NSUInteger flags = (NSUInteger)(uintptr_t)CFDictionaryGetValue(gWAIClassFlags, (__bridge const void *)cls);
    os_unfair_lock_unlock(&gWAIClassFlagsLock);
    if (flags) return flags;

    flags = waimmortal_computeClassFlags(cls);
    os_unfair_lock_lock(&gWAIClassFlagsLock);
    CFDictionarySetValue(gWAIClassFlags, (__bridge const void *)cls, (const void *)(uintptr_t)flags);
    os_unfair_lock_unlock(&gWAIClassFlagsLock);
    return flags;
}

static BOOL waimmortal_isInsideProtectedContainer(UIView *v) {
    UIView *p = v.superview;
    while (p) {
        if ([p isKindOfClass:[UITableViewCell class]] ||
            [p isKindOfClass:[UITableView class]] ||
            [p isKindOfClass:[UITabBar class]]) {
            return YES;
        }
        p = p.superview;
    }
    return NO;
}

@interface WAImmortalHiddenViewState : NSObject
@property (nonatomic) BOOL hidden;
@property (nonatomic) CGFloat alpha;
@property (nonatomic) BOOL userInteractionEnabled;
@end

@implementation WAImmortalHiddenViewState
@end

static char kWAIHiddenViewStateKey;
static NSHashTable<UIView *> *gWAIHiddenMetaAIViews = nil;
static NSHashTable<UIViewController *> *gWAITrackedChatListVCs = nil;
static NSHashTable<UIViewController *> *gWAISkippedMetaAISetupVCs = nil;

static NSHashTable<UIView *> *waimmortal_hiddenMetaAIViews(void) {
    if (!gWAIHiddenMetaAIViews) gWAIHiddenMetaAIViews = [NSHashTable weakObjectsHashTable];
    return gWAIHiddenMetaAIViews;
}

static NSHashTable<UIViewController *> *waimmortal_trackedChatListVCs(void) {
    if (!gWAITrackedChatListVCs) gWAITrackedChatListVCs = [NSHashTable weakObjectsHashTable];
    return gWAITrackedChatListVCs;
}

static NSHashTable<UIViewController *> *waimmortal_skippedMetaAISetupVCs(void) {
    if (!gWAISkippedMetaAISetupVCs) gWAISkippedMetaAISetupVCs = [NSHashTable weakObjectsHashTable];
    return gWAISkippedMetaAISetupVCs;
}

static void waimmortal_hideViewCompletely(UIView *v) {
    if (!v || ![NSThread isMainThread]) return;
    if (!objc_getAssociatedObject(v, &kWAIHiddenViewStateKey)) {
        WAImmortalHiddenViewState *state = [WAImmortalHiddenViewState new];
        state.hidden = v.hidden;
        state.alpha = v.alpha;
        state.userInteractionEnabled = v.userInteractionEnabled;
        objc_setAssociatedObject(v, &kWAIHiddenViewStateKey, state, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    [waimmortal_hiddenMetaAIViews() addObject:v];
    if (!v.hidden || v.alpha > 0.0f || v.userInteractionEnabled) {
        v.hidden = YES;
        v.alpha = 0.0;
        v.userInteractionEnabled = NO;
    }
}

static void waimmortal_restoreHiddenMetaAIViews(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ waimmortal_restoreHiddenMetaAIViews(); });
        return;
    }
    for (UIView *v in waimmortal_hiddenMetaAIViews().allObjects) {
        WAImmortalHiddenViewState *state = objc_getAssociatedObject(v, &kWAIHiddenViewStateKey);
        if (state) {
            v.hidden = state.hidden;
            v.alpha = state.alpha;
            v.userInteractionEnabled = state.userInteractionEnabled;
            objc_setAssociatedObject(v, &kWAIHiddenViewStateKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    }
    [waimmortal_hiddenMetaAIViews() removeAllObjects];
}

static void scanAndHideMetaAI(UIView *v, int depth) {
    if (!v || depth > 8) return;

    // NEVER touch any table view, table view cell, tab bar, or navigation bar!
    if ([v isKindOfClass:[UITableViewCell class]] ||
        [v isKindOfClass:[UITableView class]] ||
        [v isKindOfClass:[UITabBar class]] ||
        [v isKindOfClass:[UINavigationBar class]]) {
        return;
    }

    if (waimmortal_classFlags([v class]) & kWAIClassFlagMetaAI) {
        if (!waimmortal_isInsideProtectedContainer(v)) {
            waimmortal_hideViewCompletely(v);
        }
        return;
    }

    for (UIView *child in v.subviews) {
        scanAndHideMetaAI(child, depth + 1);
    }
}

static void waimmortal_updateMetaAIVisibility(void) {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{ waimmortal_updateMetaAIVisibility(); });
        return;
    }
    if ([WAImmortalSettings sharedSettings].hideMetaAIButton) {
        for (UIViewController *vc in waimmortal_trackedChatListVCs().allObjects) {
            UIView *root = vc.navigationController.viewIfLoaded ?: vc.viewIfLoaded;
            if (root) scanAndHideMetaAI(root, 0);
        }
        return;
    }
    waimmortal_restoreHiddenMetaAIViews();
    NSArray<UIViewController *> *skipped = waimmortal_skippedMetaAISetupVCs().allObjects;
    [waimmortal_skippedMetaAISetupVCs() removeAllObjects];
    for (UIViewController *vc in skipped) {
        if ([vc respondsToSelector:@selector(setupMetaAIFloatingButton)]) {
            ((void (*)(id, SEL))objc_msgSend)(vc, @selector(setupMetaAIFloatingButton));
        }
    }
}

%hook UIView

- (void)didMoveToWindow {
    %orig;
    if (!self.window) return;
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    NSUInteger flags = waimmortal_classFlags([self class]);
    if (!(flags & (kWAIClassFlagBanner | kWAIClassFlagMetaAI))) return;

    if (flags & kWAIClassFlagBanner) {
        if (s.hideOSUpdateBanner && waimmortal_bannerViewContainsOSUpdateWarning(self, 0)) {
            waimmortal_collapseBannerView(self);
        } else {
            waimmortal_restoreCollapsedBannerViewIfNeeded(self);
        }
    }
    if (s.hideMetaAIButton && (flags & kWAIClassFlagMetaAI)) {
        // Protect table view cells, conversation list items and tab bars
        if ([self isKindOfClass:[UITableViewCell class]] ||
            [self isKindOfClass:[UITableView class]] ||
            [self isKindOfClass:[UITabBar class]] ||
            waimmortal_isInsideProtectedContainer(self)) {
            return;
        }
        waimmortal_hideViewCompletely(self);
    }
}

%end

%hook UIViewController

- (void)viewDidLoad {
    %orig;
    if ([WAImmortalSettings sharedSettings].hideMetaAIButton &&
        (waimmortal_classFlags([self class]) & kWAIClassFlagFABVC)) {
        waimmortal_hideViewCompletely(self.view);
    }
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    if ([WAImmortalSettings sharedSettings].hideMetaAIButton &&
        (waimmortal_classFlags([self class]) & kWAIClassFlagFABVC)) {
        waimmortal_hideViewCompletely(self.view);
    }
}

- (void)viewDidLayoutSubviews {
    %orig;
    NSUInteger flags = waimmortal_classFlags([self class]);
    if (!(flags & (kWAIClassFlagFABVC | kWAIClassFlagChatList))) return;
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    if (s.hideMetaAIButton && (flags & kWAIClassFlagFABVC)) {
        waimmortal_hideViewCompletely(self.view);
    } else if (flags & kWAIClassFlagChatList) {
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
                    WAImmortalSettings *cur = [WAImmortalSettings sharedSettings];
                    if (cur.hideMetaAIButton && vc.navigationController && vc.navigationController.topViewController == vc) {
                        scanAndHideMetaAI(vc.navigationController.view, 0);
                    }
                    if (cur.hideOSUpdateBanner) {
                        waimmortal_scanAndHideOSUpdateBanner(vc.view, 0);
                    }
                });
            }
            return;
        }
        lastChatListScanNs = nowNs;
        if (s.hideMetaAIButton && self.navigationController && self.navigationController.topViewController == self) {
            scanAndHideMetaAI(self.navigationController.view, 0);
        }
        if (s.hideOSUpdateBanner) {
            waimmortal_scanAndHideOSUpdateBanner(self.view, 0);
        }
    }
}

- (void)presentViewController:(UIViewController *)viewControllerToPresent animated:(BOOL)flag completion:(void (^)(void))completion {
    if (waimmortal_shouldBlockPresentedViewController(viewControllerToPresent, [WAImmortalSettings sharedSettings].hideOSUpdateBanner)) {
        if (completion) completion();
        return;
    }
    %orig(viewControllerToPresent, flag, completion);
}

%end

static __weak UITabBarController *gActiveTabBarController = nil;

static BOOL waimmortal_isCommunityTab(UIViewController *vc) {
    if (!vc) return NO;
    NSString *cName = NSStringFromClass([vc class]);
    if ([cName containsString:@"ParentGroup"] || [cName containsString:@"Community"]) return YES;
    
    NSString *itemTitle = vc.tabBarItem.title ?: @"";
    NSString *accId = vc.tabBarItem.accessibilityIdentifier ?: @"";
    if (waimmortal_titleMatchesCommunityTab(itemTitle) ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Community"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Topluluk"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"ParentGroup"] ||
        [accId localizedCaseInsensitiveContainsString:@"COMMUNITY"] ||
        [accId localizedCaseInsensitiveContainsString:@"ParentGroup"]) {
        return YES;
    }
    
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *root = ((UINavigationController *)vc).viewControllers.firstObject;
        if (root) {
            NSString *childClass = NSStringFromClass([root class]);
            NSString *childTitle = root.title ?: (root.navigationItem.title ?: @"");
            if ([childClass containsString:@"ParentGroup"] || [childClass containsString:@"Community"]) return YES;
            if (waimmortal_titleMatchesCommunityTab(childTitle) ||
                [childTitle localizedCaseInsensitiveContainsString:@"Community"] ||
                [childTitle localizedCaseInsensitiveContainsString:@"Topluluk"]) return YES;
        }
    }
    return NO;
}

static BOOL waimmortal_isChannelsTab(UIViewController *vc) {
    if (!vc) return NO;
    NSString *cName = NSStringFromClass([vc class]);
    if ([cName containsString:@"Newsletter"] || [cName containsString:@"Updates"] || [cName containsString:@"Status"]) {
        if (![cName containsString:@"Chat"] && ![cName containsString:@"Message"]) {
            return YES;
        }
    }
    
    NSString *itemTitle = vc.tabBarItem.title ?: @"";
    NSString *accId = vc.tabBarItem.accessibilityIdentifier ?: @"";
    if (waimmortal_titleMatchesChannelsTab(itemTitle) ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Updates"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Channels"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Güncelleme"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Durum"] ||
        [itemTitle localizedCaseInsensitiveContainsString:@"Kanal"] ||
        [accId localizedCaseInsensitiveContainsString:@"UPDATES"] ||
        [accId localizedCaseInsensitiveContainsString:@"STATUS"]) {
        return YES;
    }
    
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *root = ((UINavigationController *)vc).viewControllers.firstObject;
        if (root) {
            NSString *childClass = NSStringFromClass([root class]);
            NSString *childTitle = root.title ?: (root.navigationItem.title ?: @"");
            if (([childClass containsString:@"Newsletter"] || [childClass containsString:@"Updates"] || [childClass containsString:@"Status"]) &&
                ![childClass containsString:@"Chat"] && ![childClass containsString:@"Message"]) return YES;
            if (waimmortal_titleMatchesChannelsTab(childTitle) ||
                [childTitle localizedCaseInsensitiveContainsString:@"Updates"] ||
                [childTitle localizedCaseInsensitiveContainsString:@"Channels"] ||
                [childTitle localizedCaseInsensitiveContainsString:@"Güncelleme"] ||
                [childTitle localizedCaseInsensitiveContainsString:@"Durum"]) return YES;
        }
    }
    return NO;
}

static BOOL waimmortal_isCallsTab(UIViewController *vc) {
    if (!vc) return NO;
    NSString *accId = vc.tabBarItem.accessibilityIdentifier ?: @"";
    if ([accId localizedCaseInsensitiveContainsString:@"Calls"] || [accId localizedCaseInsensitiveContainsString:@"CALL"]) return YES;
    
    NSString *title = vc.tabBarItem.title ?: @"";
    if (waimmortal_titleMatchesCallsTab(title) ||
        [title localizedCaseInsensitiveContainsString:@"Calls"] ||
        [title localizedCaseInsensitiveContainsString:@"Arama"]) return YES;
    
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *root = ((UINavigationController *)vc).viewControllers.firstObject;
        if (root && [NSStringFromClass([root class]) containsString:@"Call"]) return YES;
    }
    return NO;
}

static BOOL waimmortal_isChatsTab(UIViewController *vc) {
    if (!vc) return NO;
    if (waimmortal_isCallsTab(vc)) return NO;
    if (waimmortal_isCommunityTab(vc)) return NO;
    if (waimmortal_isChannelsTab(vc)) return NO;
    
    NSString *accId = vc.tabBarItem.accessibilityIdentifier ?: @"";
    if ([accId localizedCaseInsensitiveContainsString:@"TabBarButton_Chats"] ||
        [accId localizedCaseInsensitiveContainsString:@"CHATS"]) {
        return YES;
    }
    
    NSString *title = vc.tabBarItem.title ?: @"";
    if (waimmortal_titleMatchesChatsTab(title) ||
        [title localizedCaseInsensitiveContainsString:@"Chats"] ||
        [title localizedCaseInsensitiveContainsString:@"Sohbetler"]) {
        return YES;
    }
    
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *root = ((UINavigationController *)vc).viewControllers.firstObject;
        if (root && [NSStringFromClass([root class]) containsString:@"ChatList"]) return YES;
    }
    
    NSString *cName = NSStringFromClass([vc class]);
    if ([cName containsString:@"ChatList"]) return YES;
    
    return NO;
}

static BOOL gInitialTabSelected = NO;
static char kWAIOriginalTabsKey;
// >0 while a setter we already handled (or issued ourselves) is running, so nested UIKit calls pass through untouched.
static __thread int tWAITabSetterDepth = 0;

static BOOL waimmortal_isMainTabBar(UITabBarController *tbc, NSArray *candidateVCs) {
    if (!tbc) return NO;
    static Class mainTabBarClass = Nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        mainTabBarClass = NSClassFromString(@"WATabBarController");
    });
    if (mainTabBarClass) return [tbc isKindOfClass:mainTabBarClass];
    // Fallback for builds without WATabBarController: the main tab bar is the one hosting the chat list
    NSArray *vcs = candidateVCs ?: objc_getAssociatedObject(tbc, &kWAIOriginalTabsKey) ?: tbc.viewControllers;
    for (UIViewController *vc in vcs) {
        UIViewController *root = [vc isKindOfClass:[UINavigationController class]] ? ((UINavigationController *)vc).viewControllers.firstObject : vc;
        if ([NSStringFromClass([root class]) containsString:@"ChatList"]) return YES;
    }
    return NO;
}

static NSArray *waimmortal_filteredTabs(NSArray *vcs) {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    if (!s.hideCommunitiesTab && !s.hideChannelsTab) return vcs;
    NSMutableArray *filtered = [NSMutableArray arrayWithCapacity:vcs.count];
    for (UIViewController *vc in vcs) {
        if (s.hideCommunitiesTab && waimmortal_isCommunityTab(vc)) continue;
        if (s.hideChannelsTab && waimmortal_isChannelsTab(vc)) continue;
        [filtered addObject:vc];
    }
    // Never leave the tab bar without the chat list
    BOOL hasChats = NO;
    for (UIViewController *vc in filtered) {
        if (waimmortal_isChatsTab(vc)) { hasChats = YES; break; }
    }
    return (filtered.count > 0 && hasChats) ? filtered : vcs;
}

static NSUInteger waimmortal_chatsTabIndexInArray(NSArray *vcs) {
    if (!vcs || vcs.count == 0) return 0;
    for (NSUInteger i = 0; i < vcs.count; i++) {
        if (waimmortal_isChatsTab(vcs[i])) {
            return i;
        }
    }
    return 0;
}

static NSUInteger waimmortal_chatsTabIndex(UITabBarController *tbc) {
    if (!tbc) return 0;
    return waimmortal_chatsTabIndexInArray(tbc.viewControllers);
}

// Maps an index from an unfiltered tab list into its position in the filtered list (falling back to Chats if hidden).
static NSUInteger waimmortal_mappedTabIndex(NSUInteger unfilteredIndex, NSArray *unfilteredVCs, NSArray *filteredVCs) {
    if (!filteredVCs.count) return 0;
    if (unfilteredVCs.count > 0 && unfilteredIndex < unfilteredVCs.count) {
        NSUInteger mapped = [filteredVCs indexOfObjectIdenticalTo:unfilteredVCs[unfilteredIndex]];
        if (mapped != NSNotFound) {
            return mapped;
        }
    }
    return waimmortal_chatsTabIndexInArray(filteredVCs);
}

static void waimmortal_selectChatsTab(UITabBarController *tbc) {
    if (!tbc || !tbc.viewControllers || tbc.viewControllers.count == 0) return;
    if (!waimmortal_isMainTabBar(tbc, nil)) return;
    NSUInteger idx = waimmortal_chatsTabIndex(tbc);
    if (tbc.selectedIndex != idx) {
        tbc.selectedIndex = idx;
    }
}

static void waimmortal_updateTabsForController(UITabBarController *tbc) {
    if (!tbc) return;
    NSArray *current = tbc.viewControllers;
    if (!current || current.count == 0) return;
    if (!waimmortal_isMainTabBar(tbc, nil)) return;
    gActiveTabBarController = tbc;

    NSArray *originals = objc_getAssociatedObject(tbc, &kWAIOriginalTabsKey);
    if (!originals.count) {
        originals = [current copy];
        objc_setAssociatedObject(tbc, &kWAIOriginalTabsKey, originals, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }

    NSArray *filtered = waimmortal_filteredTabs(originals);
    if (![filtered isEqualToArray:current]) {
        UIViewController *previouslySelected = tbc.selectedViewController;
        tWAITabSetterDepth++;
        @try {
            [tbc setViewControllers:filtered animated:NO];
        } @finally {
            tWAITabSetterDepth--;
        }
        if (previouslySelected && [filtered containsObject:previouslySelected]) {
            tbc.selectedIndex = [filtered indexOfObject:previouslySelected];
        } else {
            NSUInteger idx = waimmortal_chatsTabIndex(tbc);
            if (tbc.selectedIndex != idx) tbc.selectedIndex = idx;
        }
    }
}

static BOOL waimmortal_hasHiddenTabs(void) {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    return s.hideChannelsTab || s.hideCommunitiesTab;
}

%hook UITabBarController

- (void)viewDidLoad {
    %orig;
    if (!waimmortal_isMainTabBar(self, nil)) return;
    waimmortal_updateTabsForController(self);
    if (waimmortal_hasHiddenTabs()) {
        waimmortal_selectChatsTab(self);
        __weak UITabBarController *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            waimmortal_selectChatsTab(weakSelf);
        });
    }
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    if (!waimmortal_isMainTabBar(self, nil)) return;
    waimmortal_updateTabsForController(self);
    if (!gInitialTabSelected && waimmortal_hasHiddenTabs()) {
        waimmortal_selectChatsTab(self);
        __weak UITabBarController *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            waimmortal_selectChatsTab(weakSelf);
        });
    }
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    if (!gInitialTabSelected && waimmortal_isMainTabBar(self, nil)) {
        if (waimmortal_hasHiddenTabs()) {
            waimmortal_selectChatsTab(self);
        }
        gInitialTabSelected = YES;
    }
}

- (void)setSelectedViewController:(UIViewController *)selectedViewController {
    if (!gInitialTabSelected && waimmortal_hasHiddenTabs() &&
        selectedViewController && waimmortal_isMainTabBar(self, nil) &&
        waimmortal_isCallsTab(selectedViewController)) {
        NSUInteger chatsIdx = waimmortal_chatsTabIndex(self);
        if (chatsIdx < self.viewControllers.count) {
            %orig(self.viewControllers[chatsIdx]);
            return;
        }
    }
    %orig(selectedViewController);
}

- (void)setSelectedIndex:(NSUInteger)selectedIndex {
    if (!waimmortal_isMainTabBar(self, nil)) {
        %orig(selectedIndex);
        return;
    }
    if (waimmortal_hasHiddenTabs() && self.viewControllers.count > 0 && selectedIndex >= self.viewControllers.count && selectedIndex != NSNotFound) {
        // Out-of-range index cannot come from a visible UITabBar tap: map through the unfiltered tab list.
        NSArray *originals = objc_getAssociatedObject(self, &kWAIOriginalTabsKey);
        NSUInteger mapped = originals.count
            ? waimmortal_mappedTabIndex(selectedIndex, originals, self.viewControllers)
            : waimmortal_chatsTabIndex(self);
        %orig(mapped);
        return;
    }
    // During cold-startup with hidden tabs, prevent UIKit or WhatsApp from forcing index 0 (Calls)
    if (!gInitialTabSelected && waimmortal_hasHiddenTabs() && selectedIndex == 0 && self.viewControllers.count > 0) {
        NSUInteger chatsIdx = waimmortal_chatsTabIndex(self);
        if (chatsIdx > 0 && waimmortal_isCallsTab(self.viewControllers[0])) {
            %orig(chatsIdx);
            return;
        }
    }
    %orig(selectedIndex);
}

// WhatsApp's SharedModules category passes both the unfiltered viewControllers array and its unfiltered selectedIndex.
- (void)wa_setViewControllers:(NSArray *)viewControllers selectedIndex:(NSUInteger)selectedIndex {
    WAI_OBSERVE(UITabBarController, _cmd);
    if (tWAITabSetterDepth > 0 || viewControllers.count == 0 || !waimmortal_isMainTabBar(self, viewControllers)) {
        %orig(viewControllers, selectedIndex);
        return;
    }
    objc_setAssociatedObject(self, &kWAIOriginalTabsKey, [viewControllers copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gActiveTabBarController = self;
    NSArray *filtered = waimmortal_filteredTabs(viewControllers);
    NSUInteger mappedIndex = (filtered.count == viewControllers.count)
        ? selectedIndex
        : waimmortal_mappedTabIndex(selectedIndex, viewControllers, filtered);
    tWAITabSetterDepth++;
    @try {
        %orig(filtered, mappedIndex);
    } @finally {
        tWAITabSetterDepth--;
    }
}

- (void)setViewControllers:(NSArray *)viewControllers animated:(BOOL)animated {
    if (tWAITabSetterDepth > 0 || viewControllers.count == 0 || !waimmortal_isMainTabBar(self, viewControllers)) {
        %orig(viewControllers, animated);
        return;
    }
    // WhatsApp is (re)building its tabs: this list is the new source of truth for this controller
    objc_setAssociatedObject(self, &kWAIOriginalTabsKey, [viewControllers copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gActiveTabBarController = self;
    tWAITabSetterDepth++;
    @try {
        %orig(waimmortal_filteredTabs(viewControllers), animated);
    } @finally {
        tWAITabSetterDepth--;
    }
    if (!gInitialTabSelected && waimmortal_hasHiddenTabs()) {
        waimmortal_selectChatsTab(self);
    }
}

- (void)setViewControllers:(NSArray *)viewControllers {
    if (tWAITabSetterDepth > 0 || viewControllers.count == 0 || !waimmortal_isMainTabBar(self, viewControllers)) {
        %orig(viewControllers);
        return;
    }
    objc_setAssociatedObject(self, &kWAIOriginalTabsKey, [viewControllers copy], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    gActiveTabBarController = self;
    tWAITabSetterDepth++;
    @try {
        %orig(waimmortal_filteredTabs(viewControllers));
    } @finally {
        tWAITabSetterDepth--;
    }
    if (!gInitialTabSelected && waimmortal_hasHiddenTabs()) {
        waimmortal_selectChatsTab(self);
    }
}

%end

@interface WAImmortalArchivedFooterView : UIView
@property (nonatomic, copy) void (^tapHandler)(void);
- (CGFloat)waimmortal_preferredHeightForWidth:(CGFloat)width;
@end

@implementation WAImmortalArchivedFooterView {
    UIButton *_button;
    UIImageView *_iconView;
    UILabel *_titleLabel;
    UIImageView *_chevronView;
    UIView *_separator;
    BOOL _chevronIsRTL;
}

- (instancetype)initWithFrame:(CGRect)frame {
    frame.size.height = 54.0f;
    self = [super initWithFrame:frame];
    if (self) {
        self.tag = 998877;
        self.backgroundColor = [UIColor clearColor];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth;

        _button = [UIButton buttonWithType:UIButtonTypeCustom];
        _button.isAccessibilityElement = YES;
        _button.accessibilityTraits = UIAccessibilityTraitButton;
        [_button addTarget:self action:@selector(handleTap) forControlEvents:UIControlEventTouchUpInside];
        [self addSubview:_button];

        _iconView = [[UIImageView alloc] init];
        _iconView.isAccessibilityElement = NO;
        if (@available(iOS 13.0, *)) {
            _iconView.image = [UIImage systemImageNamed:@"archivebox"];
        }
        _iconView.tintColor = [UIColor systemGrayColor];
        _iconView.contentMode = UIViewContentModeScaleAspectFit;
        [_button addSubview:_iconView];

        _titleLabel = [[UILabel alloc] init];
        NSString *archivedTitle = [[NSBundle mainBundle] localizedStringForKey:@"ChatListView_Archived"
                                                                       value:waimmortal_localizedArchivedTitle()
                                                                       table:nil];
        _titleLabel.text = archivedTitle;
        _titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.numberOfLines = 0;
        _titleLabel.isAccessibilityElement = NO;
        _titleLabel.textColor = [UIColor labelColor];
        [_button addSubview:_titleLabel];

        _button.accessibilityLabel = archivedTitle;

        _chevronView = [[UIImageView alloc] init];
        _chevronView.isAccessibilityElement = NO;
        if (@available(iOS 13.0, *)) {
            _chevronView.image = [UIImage systemImageNamed:@"chevron.right"];
        }
        _chevronView.tintColor = [UIColor tertiaryLabelColor];
        _chevronView.contentMode = UIViewContentModeScaleAspectFit;
        [_button addSubview:_chevronView];

        _separator = [[UIView alloc] init];
        _separator.isAccessibilityElement = NO;
        _separator.backgroundColor = [UIColor separatorColor];
        [self addSubview:_separator];

        CGFloat prefH = [self waimmortal_preferredHeightForWidth:frame.size.width];
        if (fabs(self.frame.size.height - prefH) > 0.5f) {
            CGRect f = self.frame;
            f.size.height = prefH;
            self.frame = f;
        }
    }
    return self;
}

- (CGFloat)waimmortal_preferredHeightForWidth:(CGFloat)width {
    CGFloat w = width > 0 ? width : self.bounds.size.width;
    if (w <= 0) w = [UIScreen mainScreen].bounds.size.width;
    CGFloat textMaxW = MAX(60.0f, w - 100.0f);
    CGFloat labelH = ceil([_titleLabel sizeThatFits:CGSizeMake(textMaxW, CGFLOAT_MAX)].height);
    return MAX(54.0f, labelH + 20.0f);
}

- (CGSize)sizeThatFits:(CGSize)size {
    return CGSizeMake(size.width, [self waimmortal_preferredHeightForWidth:size.width]);
}

- (CGSize)systemLayoutSizeFittingSize:(CGSize)targetSize withHorizontalFittingPriority:(UILayoutPriority)horizontalFittingPriority verticalFittingPriority:(UILayoutPriority)verticalFittingPriority {
    return CGSizeMake(targetSize.width, [self waimmortal_preferredHeightForWidth:targetSize.width]);
}

- (CGSize)systemLayoutSizeFittingSize:(CGSize)targetSize {
    return CGSizeMake(targetSize.width, [self waimmortal_preferredHeightForWidth:targetSize.width]);
}

- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, [self waimmortal_preferredHeightForWidth:self.bounds.size.width]);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = MAX(self.bounds.size.height, [self waimmortal_preferredHeightForWidth:w]);
    BOOL isRTL = (self.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft);
    _button.frame = CGRectMake(0, 0, w, h);
    _iconView.frame = CGRectMake(isRTL ? (w - 44.0f) : 20.0f, floor((h - 24.0f) / 2.0f), 24.0f, 24.0f);
    _titleLabel.frame = CGRectMake(isRTL ? 40.0f : 60.0f, 0, MAX(0.0f, w - 100.0f), h);
    _titleLabel.textAlignment = isRTL ? NSTextAlignmentRight : NSTextAlignmentLeft;
    _chevronView.frame = CGRectMake(isRTL ? 20.0f : (w - 34.0f), floor((h - 14.0f) / 2.0f), 14.0f, 14.0f);
    if (@available(iOS 13.0, *)) {
        if (isRTL != _chevronIsRTL) {
            UIImage *chev = [UIImage systemImageNamed:@"chevron.right"];
            _chevronView.image = isRTL ? [chev imageFlippedForRightToLeftLayoutDirection] : chev;
            _chevronIsRTL = isRTL;
        }
    }
    _separator.frame = CGRectMake(isRTL ? 0.0f : 60.0f, h - 0.5f, MAX(0.0f, w - 60.0f), 0.5f);
}

- (void)handleTap {
    UIImpactFeedbackGenerator *gen = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [gen impactOccurred];
    if (self.tapHandler) {
        self.tapHandler();
    }
}

@end


static UITableView *waimmortal_findTableView(UIView *view) {
    if (!view) return nil;
    if ([view isKindOfClass:[UITableView class]]) return (UITableView *)view;
    for (UIView *sub in view.subviews) {
        UITableView *tv = waimmortal_findTableView(sub);
        if (tv) return tv;
    }
    return nil;
}

@interface WAChatListViewController : UIViewController
- (UITableView *)tableView;
- (void)showAllArchivedChats;
- (void)updateArchivedRowIfNeeded;
- (void)waimmortal_updateArchivedFooter;
- (void)waimmortal_handleSettingsChanged:(NSNotification *)note;
@end

typedef NS_ENUM(NSInteger, WAIArchivedState) {
    WAIArchivedStateUnknown = 0,
    WAIArchivedStateEmpty = 1,
    WAIArchivedStateAvailable = 2,
};

static char kWAIArchivedStateKey;
static char kWAIOrigChatListFooterKey;
static char kWAILastArchivedPosKey;

static WAIArchivedState waimmortal_archivedStateForVC(UIViewController *vc) {
    NSNumber *state = vc ? objc_getAssociatedObject(vc, &kWAIArchivedStateKey) : nil;
    return state ? (WAIArchivedState)state.integerValue : WAIArchivedStateUnknown;
}

static void waimmortal_setArchivedStateForVC(UIViewController *vc, WAIArchivedState state) {
    if (!vc) return;
    objc_setAssociatedObject(vc, &kWAIArchivedStateKey, @(state), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static BOOL waimmortal_isMainChatListVC(UIViewController *vc) {
    return vc && [NSStringFromClass([vc class]) isEqualToString:@"WAChatListViewController"];
}

// Bottom mode only hides WhatsApp's own Archived row when the replacement footer can actually
// open the archive; otherwise the native row stays as the fallback (treated as Top).
static NSInteger waimmortal_effectiveArchivedPosition(UIViewController *vc) {
    NSInteger pos = [WAImmortalSettings sharedSettings].archivedChatsPosition;
    if (pos == 1 && ![vc respondsToSelector:@selector(showAllArchivedChats)]) return 0;
    return pos;
}

// Query the dataSource directly (with a reentrancy guard) instead of calling UITableView row-count
// getters inside header delegate callbacks, which can recurse while UITableViewRowData is built.
static BOOL waimmortal_isTrailingEmptySection(UITableView *tableView, NSInteger section) {
    if (!tableView || section < 0) return NO;
    static __thread BOOL inCheck = NO;
    if (inCheck) return NO;
    id<UITableViewDataSource> dataSource = tableView.dataSource;
    if (!dataSource || ![dataSource respondsToSelector:@selector(tableView:numberOfRowsInSection:)]) return NO;
    inCheck = YES;
    BOOL isTrailingEmpty = NO;
    @try {
        NSInteger total = [dataSource respondsToSelector:@selector(numberOfSectionsInTableView:)]
            ? [dataSource numberOfSectionsInTableView:tableView]
            : 1;
        if (section < total && total <= 200) {
            BOOL anyAtOrAfter = NO;
            for (NSInteger s = section; s < total; s++) {
                if ([dataSource tableView:tableView numberOfRowsInSection:s] > 0) {
                    anyAtOrAfter = YES;
                    break;
                }
            }
            if (!anyAtOrAfter) {
                for (NSInteger s = section - 1; s >= 0; s--) {
                    if ([dataSource tableView:tableView numberOfRowsInSection:s] > 0) {
                        isTrailingEmpty = YES;
                        break;
                    }
                }
            }
        }
    } @catch (NSException *e) {
        isTrailingEmpty = NO;
    }
    inCheck = NO;
    return isTrailingEmpty;
}

%hook WAChatListViewController

- (void)viewDidLoad {
    %orig;
    if (!waimmortal_isMainChatListVC(self)) return;
    [waimmortal_trackedChatListVCs() addObject:self];
    objc_setAssociatedObject(self, &kWAILastArchivedPosKey, @([WAImmortalSettings sharedSettings].archivedChatsPosition), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%new
- (void)waimmortal_handleSettingsChanged:(NSNotification *)note {
    if (!waimmortal_isMainChatListVC(self)) return;
    NSString *changedKey = note.userInfo[WAImmortalSettingsChangedKeyUserInfoKey];
    if (changedKey.length > 0 && ![changedKey isEqualToString:@"archivedChatsPosition"]) return;
    NSInteger currentPos = [WAImmortalSettings sharedSettings].archivedChatsPosition;
    NSNumber *lastPos = objc_getAssociatedObject(self, &kWAILastArchivedPosKey);
    if (lastPos && lastPos.integerValue == currentPos) return;
    objc_setAssociatedObject(self, &kWAILastArchivedPosKey, @(currentPos), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if ([self respondsToSelector:@selector(updateArchivedRowIfNeeded)]) {
        [self updateArchivedRowIfNeeded];
    }
    UITableView *tv = waimmortal_safeObjectProperty(self, @selector(tableView)) ?: waimmortal_findTableView(self.viewIfLoaded);
    if (tv) {
        [tv reloadData];
    }
    [self waimmortal_updateArchivedFooter];
}

- (void)setupMetaAIFloatingButton {
    if ([WAImmortalSettings sharedSettings].hideMetaAIButton) {
        [waimmortal_skippedMetaAISetupVCs() addObject:self];
        return;
    }
    [waimmortal_skippedMetaAISetupVCs() removeObject:self];
    %orig;
}

- (BOOL)shouldShowArchivedChatsRow {
    WAI_OBSERVE(WAChatListViewController, _cmd);
    BOOL origVal = %orig;
    if (!waimmortal_isMainChatListVC(self)) {
        return origVal;
    }
    waimmortal_setArchivedStateForVC(self, origVal ? WAIArchivedStateAvailable : WAIArchivedStateEmpty);
    if (waimmortal_effectiveArchivedPosition(self) > 0) {
        return NO;
    }
    return origVal;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    if (waimmortal_isMainChatListVC(self) && waimmortal_effectiveArchivedPosition(self) > 0 &&
        waimmortal_isTrailingEmptySection(tableView, section)) {
        return 0.0001f;
    }
    return %orig;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    if (waimmortal_isMainChatListVC(self) && waimmortal_effectiveArchivedPosition(self) > 0 &&
        waimmortal_isTrailingEmptySection(tableView, section)) {
        return [[UIView alloc] initWithFrame:CGRectZero];
    }
    return %orig;
}

- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section {
    if (waimmortal_isMainChatListVC(self) && waimmortal_effectiveArchivedPosition(self) > 0 &&
        waimmortal_isTrailingEmptySection(tableView, section)) {
        return 0.0001f;
    }
    return %orig;
}


- (void)viewDidLayoutSubviews {
    %orig;
    if (waimmortal_isMainChatListVC(self)) {
        [self waimmortal_updateArchivedFooter];
    }
}

%new
- (void)waimmortal_updateArchivedFooter {
    if (!waimmortal_isMainChatListVC(self)) return;
    NSInteger archivedPos = waimmortal_effectiveArchivedPosition(self);
    UITableView *tv = waimmortal_safeObjectProperty(self, @selector(tableView));
    if (!tv) {
        tv = waimmortal_findTableView(self.view);
    }
    if (!tv || tv.bounds.size.width <= 0.0f) return;

    WAIArchivedState state = waimmortal_archivedStateForVC(self);
    if (archivedPos == 1 && state == WAIArchivedStateUnknown) {
        SEL rowSel = @selector(shouldShowArchivedChatsRow);
        Method rowMethod = class_getInstanceMethod([self class], rowSel);
        if (rowMethod && method_getNumberOfArguments(rowMethod) == 2) {
            char ret[16] = {0};
            method_getReturnType(rowMethod, ret, sizeof(ret));
            if (waimmortal_isBoolEncoding(ret[0])) {
                (void)((BOOL (*)(id, SEL))objc_msgSend)(self, rowSel);
            }
        }
        state = waimmortal_archivedStateForVC(self);
    }

    if (archivedPos == 1 && state == WAIArchivedStateAvailable) {
        if (!tv.tableFooterView || tv.tableFooterView.tag != 998877) {
            UIView *existingFooter = tv.tableFooterView;
            // Always capture the latest non-WAImmortal footer (or clear stale ref if WhatsApp removed it).
            objc_setAssociatedObject(tv, &kWAIOrigChatListFooterKey, existingFooter, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            WAImmortalArchivedFooterView *footer = [[WAImmortalArchivedFooterView alloc] initWithFrame:CGRectMake(0, 0, tv.bounds.size.width, 54.0f)];
            CGFloat prefH = [footer waimmortal_preferredHeightForWidth:tv.bounds.size.width];
            footer.frame = CGRectMake(0, 0, tv.bounds.size.width, prefH);
            __weak typeof(self) weakSelf = self;
            footer.tapHandler = ^{
                id vc = weakSelf;
                if ([vc respondsToSelector:@selector(showAllArchivedChats)]) {
                    [vc showAllArchivedChats];
                }
            };
            tv.tableFooterView = footer;
        } else {
            UIView *footer = tv.tableFooterView;
            CGFloat targetH = [footer isKindOfClass:[WAImmortalArchivedFooterView class]]
                ? [(WAImmortalArchivedFooterView *)footer waimmortal_preferredHeightForWidth:tv.bounds.size.width]
                : 54.0f;
            CGRect f = footer.frame;
            if (fabs(f.size.width - tv.bounds.size.width) > 0.5f || fabs(f.size.height - targetH) > 0.5f) {
                f.size.width = tv.bounds.size.width;
                f.size.height = targetH;
                footer.frame = f;
                tv.tableFooterView = footer;
            }
        }
    } else {
        if (tv.tableFooterView && tv.tableFooterView.tag == 998877) {
            UIView *origFooter = objc_getAssociatedObject(tv, &kWAIOrigChatListFooterKey);
            objc_setAssociatedObject(tv, &kWAIOrigChatListFooterKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            tv.tableFooterView = origFooter ?: [[UIView alloc] initWithFrame:CGRectZero];
        }
    }
}

%end



static UIViewController *waimmortal_getTopViewController(void);

static __weak UIResponder *gWAICapturedFirstResponder = nil;

@interface UIResponder (WAImmortalFirstResponder)
- (void)waimmortal_captureFirstResponder:(id)sender;
@end

@implementation UIResponder (WAImmortalFirstResponder)
- (void)waimmortal_captureFirstResponder:(id)sender {
    gWAICapturedFirstResponder = self;
}
@end

static UIResponder *waimmortal_currentFirstResponder(void) {
    gWAICapturedFirstResponder = nil;
    [[UIApplication sharedApplication] sendAction:@selector(waimmortal_captureFirstResponder:) to:nil from:nil forEvent:nil];
    return gWAICapturedFirstResponder;
}

%hook UIWindow

- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event {
    %orig(motion, event);
    if (motion != UIEventSubtypeMotionShake) return;
    if (![WAImmortalSettings sharedSettings].shakeToOpen) return;
    if (waimmortal_isAppExtensionProcess()) return;
    if ([UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
    if (self.hidden || !self.isKeyWindow) return;
    if (@available(iOS 13.0, *)) {
        if (self.windowScene && self.windowScene.activationState != UISceneActivationStateForegroundActive) {
            return;
        }
    }

    // Ignore shake while any text input is active, regardless of Shake to Undo setting.
    UIResponder *fr = waimmortal_currentFirstResponder();
    if (fr && [fr conformsToProtocol:@protocol(UITextInput)]) {
        return;
    }

    UIViewController *root = self.rootViewController;
    if (!root && self.isKeyWindow) {
        root = waimmortal_getTopViewController();
    }
    waimmortal_presentSettingsModalWithRetries(root, YES, YES, 3);
}

%end

// -------------------------------------------------------------
// Shared UI helpers: toast + Photos export
// -------------------------------------------------------------
static UIWindow *waimmortal_activeKeyWindow(void) {
    UIApplication *application = [UIApplication sharedApplication];
    UIWindow *window = nil;
    for (UIScene *scene in application.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
            if (candidate.hidden || !candidate.rootViewController) continue;
            if (!window || candidate.isKeyWindow) window = candidate;
            if (candidate.isKeyWindow) break;
        }
        if (window.isKeyWindow) break;
    }
    if (!window && !application.connectedScenes.count) {
        // WhatsApp Business builds can still use the application-level window.
        window = waimmortal_safeObjectProperty(application, NSSelectorFromString(@"keyWindow"));
    }
    return window;
}

typedef NS_ENUM(NSInteger, WAIToastKind) {
    WAIToastKindSuccess = 0,
    WAIToastKindInfo = 1,
    WAIToastKindError = 2,
    WAIToastKindActionRequired = 3,
};

static NSTimeInterval waimmortal_toastDuration(WAIToastKind kind) {
    switch (kind) {
        case WAIToastKindSuccess: return 1.6;
        case WAIToastKindInfo: return 2.0;
        case WAIToastKindError: return 3.0;
        case WAIToastKindActionRequired: return 4.0;
    }
    return 2.0;
}

static CGFloat gWAIKeyboardBottomOverlap = 0.0;
static const NSInteger kWAIToastTag = 888901;

static void waimmortal_showToastKind(NSString *text, WAIToastKind kind) {
    if (!text.length) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *window = waimmortal_activeKeyWindow();
        if (!window) return;
        UIView *previous = [window viewWithTag:kWAIToastTag];
        if (previous) [previous removeFromSuperview];
        UILabel *toast = [[UILabel alloc] init];
        toast.tag = kWAIToastTag;
        toast.text = text;
        toast.textColor = [UIColor whiteColor];
        toast.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleSubheadline] scaledFontForFont:[UIFont systemFontOfSize:15.0 weight:UIFontWeightSemibold]];
        toast.adjustsFontForContentSizeCategory = YES;
        toast.textAlignment = NSTextAlignmentCenter;
        toast.backgroundColor = [[UIColor blackColor] colorWithAlphaComponent:0.82];
        toast.numberOfLines = 0;
        toast.lineBreakMode = NSLineBreakByWordWrapping;
        toast.layer.cornerRadius = 14;
        toast.clipsToBounds = YES;
        toast.isAccessibilityElement = NO;
        CGFloat maxWidth = MAX(120.0, window.bounds.size.width - 48.0);
        CGSize fit = [toast sizeThatFits:CGSizeMake(MAX(80.0, maxWidth - 32.0), CGFLOAT_MAX)];
        CGFloat w = MIN(maxWidth, ceil(fit.width) + 32.0);
        CGFloat h = ceil(fit.height) + 20.0;
        CGFloat bottomInset = window.safeAreaInsets.bottom;
        CGFloat topLimit = window.safeAreaInsets.top + 16.0;
        CGFloat bottomOffset = MAX(bottomInset + 90.0, gWAIKeyboardBottomOverlap + 16.0);
        CGFloat y = MAX(topLimit, window.bounds.size.height - bottomOffset - h);
        toast.frame = CGRectMake(floor((window.bounds.size.width - w) / 2.0), floor(y), w, h);
        toast.userInteractionEnabled = NO;
        [window addSubview:toast];

        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, text);
        NSTimeInterval hold = waimmortal_toastDuration(kind);
        if (UIAccessibilityIsReduceMotionEnabled()) {
            toast.alpha = 1.0;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(hold * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [toast removeFromSuperview];
            });
            return;
        }
        toast.alpha = 0.0;
        [UIView animateWithDuration:0.2 animations:^{ toast.alpha = 1.0; } completion:^(BOOL finished) {
            [UIView animateWithDuration:0.3 delay:hold options:0 animations:^{ toast.alpha = 0.0; } completion:^(BOOL done) {
                [toast removeFromSuperview];
            }];
        }];
    });
}

static void waimmortal_showToast(NSString *text) {
    waimmortal_showToastKind(text, WAIToastKindInfo);
}

static NSString *waimmortal_imageUTIForData(NSData *data) {
    if (data.length < 12) return nil;
    const uint8_t *b = (const uint8_t *)data.bytes;
    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return @"public.jpeg";
    if (b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') return @"public.png";
    if (b[0] == 'G' && b[1] == 'I' && b[2] == 'F') return @"com.compuserve.gif";
    if (b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F' &&
        b[8] == 'W' && b[9] == 'E' && b[10] == 'B' && b[11] == 'P') return @"org.webmproject.webp";
    if (b[4] == 'f' && b[5] == 't' && b[6] == 'y' && b[7] == 'p') {
        BOOL isHEIF = (b[8] == 'h' && b[9] == 'e' && b[10] == 'i' && (b[11] == 'c' || b[11] == 'x' || b[11] == 'm' || b[11] == 's')) ||
                      (b[8] == 'h' && b[9] == 'e' && b[10] == 'v' && (b[11] == 's' || b[11] == 'm')) ||
                      (b[8] == 'm' && b[9] == 'i' && b[10] == 'f' && b[11] == '1') ||
                      (b[8] == 'm' && b[9] == 's' && b[10] == 'f' && b[11] == '1');
        if (isHEIF) {
            return @"public.heic";
        }
    }
    return nil;
}

static void waimmortal_finishPhotosSaveWithPreviewFlag(BOOL success, NSString *tempPath, BOOL isPreviewFallback) {
    if (tempPath) {
        [[NSFileManager defaultManager] removeItemAtPath:tempPath error:nil];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UINotificationFeedbackGenerator *gen = [[UINotificationFeedbackGenerator alloc] init];
        [gen notificationOccurred:success ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError];
    });
    if (success) {
        if (isPreviewFallback) {
            waimmortal_showToastKind(WAI_LOC(@"Saved preview image (original file unavailable)", @"Önizleme görseli kaydedildi (orijinal dosya bulunamadı)"), WAIToastKindInfo);
        } else {
            waimmortal_showToastKind(WAI_LOC(@"Saved to Photos", @"Fotoğraflara kaydedildi"), WAIToastKindSuccess);
        }
        return;
    }
    PHAuthorizationStatus auth;
    if (@available(iOS 14, *)) {
        auth = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
    } else {
        auth = [PHPhotoLibrary authorizationStatus];
    }
    if (auth == PHAuthorizationStatusDenied || auth == PHAuthorizationStatusRestricted) {
        waimmortal_showToastKind(WAI_LOC(@"Allow Photos access for WhatsApp in Settings", @"Ayarlar'da WhatsApp için Fotoğraflar izni verin"), WAIToastKindActionRequired);
    } else {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't save to Photos", @"Fotoğraflara kaydedilemedi"), WAIToastKindError);
    }
}

static void waimmortal_finishPhotosSave(BOOL success, NSString *tempPath) {
    waimmortal_finishPhotosSaveWithPreviewFlag(success, tempPath, NO);
}

static BOOL waimmortal_isVideoExtension(NSString *ext) {
    if (!ext.length) return NO;
    NSString *lower = [ext lowercaseString];
    return [lower isEqualToString:@"mp4"] || [lower isEqualToString:@"mov"] ||
           [lower isEqualToString:@"m4v"] || [lower isEqualToString:@"3gp"];
}

static BOOL waimmortal_isVideoHeaderData(NSData *data) {
    if (data.length < 12) return NO;
    const uint8_t *b = (const uint8_t *)data.bytes;
    if (b[4] == 'f' && b[5] == 't' && b[6] == 'y' && b[7] == 'p') {
        if ((b[8] == 'm' && b[9] == 'p' && b[10] == '4') ||
            (b[8] == 'i' && b[9] == 's' && b[10] == 'o') ||
            (b[8] == 'M' && b[9] == '4' && b[10] == 'V') ||
            (b[8] == 'q' && b[9] == 't' && b[10] == ' ') ||
            (b[8] == '3' && b[9] == 'g' && b[10] == 'p') ||
            (b[8] == 'a' && b[9] == 'v' && b[10] == 'c') ||
            (b[8] == 'h' && b[9] == 'e' && b[10] == 'v' && (b[11] == 'c' || b[11] == '1')) ||
            (b[8] == 'h' && b[9] == 'v' && b[10] == 'c' && b[11] == '1')) {
            return YES;
        }
    }
    return NO;
}

// Saves the original file when Photos understands it (keeps full quality + metadata), else re-encodes.
static void waimmortal_saveMediaFileToPhotos(NSString *mediaPath) {
    if (!mediaPath.length) {
        waimmortal_finishPhotosSave(NO, nil);
        return;
    }
    NSString *pathCopy = [mediaPath copy];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        struct stat st;
        if (stat(pathCopy.fileSystemRepresentation, &st) != 0 || !S_ISREG(st.st_mode) || st.st_size <= 0) {
            waimmortal_finishPhotosSave(NO, nil);
            return;
        }
        NSString *ext = [pathCopy.pathExtension lowercaseString];
        NSData *data = nil;
        NSString *imageUTI = nil;
        UIImage *img = nil;
        NSURL *videoURL = nil;
        NSString *tempVideoPath = nil;

        if (waimmortal_isVideoExtension(ext)) {
            videoURL = [NSURL fileURLWithPath:pathCopy];
        } else {
            data = [NSData dataWithContentsOfFile:pathCopy options:NSDataReadingMappedIfSafe error:nil];
            BOOL isVideo = waimmortal_isVideoHeaderData(data);
            if (!isVideo) {
                imageUTI = waimmortal_imageUTIForData(data);
                if (!imageUTI) {
                    img = data.length > 0 ? [UIImage imageWithData:data] : nil;
                    if (!img) {
                        img = [UIImage imageWithContentsOfFile:pathCopy];
                    }
                }
            }
            if (!imageUTI && !img) {
                tempVideoPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                    [NSString stringWithFormat:@"waimmortal_status_%@.mp4", [NSUUID UUID].UUIDString]];
                if ([[NSFileManager defaultManager] copyItemAtPath:pathCopy toPath:tempVideoPath error:nil]) {
                    videoURL = [NSURL fileURLWithPath:tempVideoPath];
                } else {
                    tempVideoPath = nil;
                    videoURL = [NSURL fileURLWithPath:pathCopy];
                }
            }
        }

        if (!imageUTI && !img && !videoURL) {
            waimmortal_finishPhotosSave(NO, tempVideoPath);
            return;
        }

        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            if (imageUTI) {
                PHAssetCreationRequest *req = [PHAssetCreationRequest creationRequestForAsset];
                PHAssetResourceCreationOptions *opts = [[PHAssetResourceCreationOptions alloc] init];
                opts.uniformTypeIdentifier = imageUTI;
                [req addResourceWithType:PHAssetResourceTypePhoto data:data options:opts];
            } else if (img) {
                [PHAssetChangeRequest creationRequestForAssetFromImage:img];
            } else if (videoURL) {
                [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:videoURL];
            }
        } completionHandler:^(BOOL success, NSError * _Nullable error) {
            if (!success && imageUTI) {
                BOOL denied = NO;
                if (@available(iOS 14.0, *)) {
                    PHAuthorizationStatus authStatus = [PHPhotoLibrary authorizationStatusForAccessLevel:PHAccessLevelAddOnly];
                    denied = (authStatus == PHAuthorizationStatusDenied || authStatus == PHAuthorizationStatusRestricted);
                } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
                    PHAuthorizationStatus authStatus = [PHPhotoLibrary authorizationStatus];
#pragma clang diagnostic pop
                    denied = (authStatus == PHAuthorizationStatusDenied || authStatus == PHAuthorizationStatusRestricted);
                }
                if (!denied) {
                    // Photos rejected the original bytes: fall back to a re-encoded copy
                    UIImage *fallback = [UIImage imageWithData:data];
                    if (fallback) {
                        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                            [PHAssetChangeRequest creationRequestForAssetFromImage:fallback];
                        } completionHandler:^(BOOL ok, NSError * _Nullable err) {
                            waimmortal_finishPhotosSave(ok, nil);
                        }];
                        return;
                    }
                }
            }
            waimmortal_finishPhotosSave(success, tempVideoPath);
        }];
    });
}

// -------------------------------------------------------------
// 8. Media: Status Story Downloader & Direct Uncompressed Media
// -------------------------------------------------------------
static BOOL waimmortal_isIncomingStatusObject(id statusObj) {
    if (!statusObj) return YES;
    @try {
        if ([statusObj respondsToSelector:@selector(isFromMe)]) {
            return ![(WAImmortalStatusModelProbe *)statusObj isFromMe];
        }
        if ([statusObj respondsToSelector:@selector(statusModel)]) {
            id model = [(WAImmortalStatusModelProbe *)statusObj statusModel];
            if ([model respondsToSelector:@selector(isFromMe)]) {
                return ![(WAImmortalStatusModelProbe *)model isFromMe];
            }
        }
        if ([statusObj respondsToSelector:@selector(message)]) {
            id msg = [(WAImmortalStatusModelProbe *)statusObj message];
            if ([msg respondsToSelector:@selector(isFromMe)]) {
                return ![(WAImmortalStatusModelProbe *)msg isFromMe];
            }
        }
    } @catch (NSException *e) {}
    return YES;
}

static NSString *waimmortal_existingStatusFilePath(id obj) {
    if (!obj) return nil;
    NSFileManager *fm = [NSFileManager defaultManager];
    @try {
        if ([obj respondsToSelector:@selector(mediaPath)]) {
            NSString *p = [(WAImmortalStatusModelProbe *)obj mediaPath];
            if ([p isKindOfClass:[NSString class]] && p.length > 0 && [fm fileExistsAtPath:p]) {
                return p;
            }
        }
        if ([obj respondsToSelector:@selector(mediaFilePathURL)]) {
            NSURL *u = [(WAImmortalStatusModelProbe *)obj mediaFilePathURL];
            if ([u isKindOfClass:[NSURL class]] && u.isFileURL && u.path.length > 0 && [fm fileExistsAtPath:u.path]) {
                return u.path;
            }
        }
        if ([obj respondsToSelector:@selector(pjpegTemporaryMediaPath)]) {
            NSString *p = [(WAImmortalStatusModelProbe *)obj pjpegTemporaryMediaPath];
            if ([p isKindOfClass:[NSString class]] && p.length > 0 && [fm fileExistsAtPath:p]) {
                return p;
            }
        }
    } @catch (NSException *e) {}
    return nil;
}

static NSString *waimmortal_selectedStatusPath(id item) {
    NSString *mediaPath = waimmortal_existingStatusFilePath(item);
    if (!mediaPath && [item respondsToSelector:@selector(statusModel)]) {
        mediaPath = waimmortal_existingStatusFilePath([(WAImmortalStatusModelProbe *)item statusModel]);
    }
    if (!mediaPath && [item respondsToSelector:@selector(message)]) {
        id msg = [(WAImmortalStatusModelProbe *)item message];
        mediaPath = waimmortal_existingStatusFilePath(msg);
    }
    if (!mediaPath && item) {
        @try {
            NSFileManager *fm = [NSFileManager defaultManager];
            id message = [item respondsToSelector:@selector(message)] ? [(WAImmortalStatusModelProbe *)item message] : item;
            id legacyPath = [message valueForKeyPath:@"mediaItem.mediaLocalPath"];
            if ([legacyPath isKindOfClass:[NSString class]] && ((NSString *)legacyPath).length > 0) {
                if ([fm fileExistsAtPath:legacyPath]) {
                    mediaPath = legacyPath;
                } else {
                    Class mediaItemCls = NSClassFromString(@"WAMediaItem");
                    id ctx = waimmortal_safeObjectProperty(message, @selector(userContext)) ?:
                             waimmortal_safeObjectProperty(item, @selector(userContext));
                    if (!ctx && [item respondsToSelector:@selector(statusModel)]) {
                        ctx = waimmortal_safeObjectProperty([(WAImmortalStatusModelProbe *)item statusModel], @selector(userContext));
                    }
                    if (ctx && mediaItemCls && [mediaItemCls respondsToSelector:@selector(absolutePathFrom:userContext:)]) {
                        NSString *abs = ((NSString *(*)(id, SEL, NSString *, id))objc_msgSend)(mediaItemCls, @selector(absolutePathFrom:userContext:), legacyPath, ctx);
                        if ([abs isKindOfClass:[NSString class]] && abs.length > 0 && [fm fileExistsAtPath:abs]) {
                            mediaPath = abs;
                        }
                    }
                }
            }
        } @catch (NSException *e) {}
    }
    return mediaPath;
}

static BOOL waimmortal_isAudioExtension(NSString *ext) {
    if (!ext.length) return NO;
    NSString *lower = [ext lowercaseString];
    return [lower isEqualToString:@"opus"] || [lower isEqualToString:@"ogg"] ||
           [lower isEqualToString:@"m4a"] || [lower isEqualToString:@"aac"] ||
           [lower isEqualToString:@"mp3"] || [lower isEqualToString:@"caf"] ||
           [lower isEqualToString:@"wav"];
}

static NSString *waimmortal_audioExtensionFromHeaderAtPath(NSString *path) {
    if (!path.length) return nil;
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return nil;
    NSData *hdr = [fh readDataOfLength:12];
    [fh closeFile];
    if (hdr.length < 4) return nil;
    const uint8_t *b = (const uint8_t *)hdr.bytes;
    if (b[0] == 'O' && b[1] == 'g' && b[2] == 'g' && b[3] == 'S') return @"opus";
    if (b[0] == 'I' && b[1] == 'D' && b[2] == '3') return @"mp3";
    if (b[0] == 'c' && b[1] == 'a' && b[2] == 'f' && b[3] == 'f') return @"caf";
    if (hdr.length >= 12 && b[4] == 'f' && b[5] == 't' && b[6] == 'y' && b[7] == 'p' &&
        b[8] == 'M' && b[9] == '4' && b[10] == 'A' && b[11] == ' ') return @"m4a";
    if (hdr.length >= 12 && b[0] == 'R' && b[1] == 'I' && b[2] == 'F' && b[3] == 'F' &&
        b[8] == 'W' && b[9] == 'A' && b[10] == 'V' && b[11] == 'E') return @"wav";
    return nil;
}

static BOOL waimmortal_isAudioHeaderAtPath(NSString *path) {
    return waimmortal_audioExtensionFromHeaderAtPath(path) != nil;
}

static void waimmortal_presentActivityControllerWithRetries(int remainingRetries, UIActivityViewController *avc, NSString *cleanupPath, UIViewController *preferredPresenter) {
    UIViewController *host = (preferredPresenter && preferredPresenter.viewIfLoaded.window)
        ? preferredPresenter
        : waimmortal_getTopViewController();
    while (host.presentedViewController && !host.presentedViewController.isBeingDismissed) {
        host = host.presentedViewController;
    }
    if (!host || !host.viewIfLoaded.window) {
        if (cleanupPath.length) {
            [[NSFileManager defaultManager] removeItemAtPath:cleanupPath error:nil];
        }
        waimmortal_showToastKind(WAI_LOC(@"Couldn't export audio", @"Ses dışa aktarılamadı"), WAIToastKindError);
        return;
    }
    if (host.isBeingDismissed || host.isBeingPresented || host.presentedViewController != nil) {
        if (remainingRetries > 0) {
            __weak UIViewController *weakPresenter = preferredPresenter;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                waimmortal_presentActivityControllerWithRetries(remainingRetries - 1, avc, cleanupPath, weakPresenter);
            });
            return;
        }
        if (cleanupPath.length) {
            [[NSFileManager defaultManager] removeItemAtPath:cleanupPath error:nil];
        }
        waimmortal_showToastKind(WAI_LOC(@"Couldn't export audio", @"Ses dışa aktarılamadı"), WAIToastKindError);
        return;
    }
    if (avc.popoverPresentationController) {
        UIView *anchorView = host.viewIfLoaded ?: waimmortal_activeKeyWindow();
        if (anchorView) {
            avc.popoverPresentationController.sourceView = anchorView;
            avc.popoverPresentationController.sourceRect = CGRectMake(MAX(0, anchorView.bounds.size.width - 44.0), 64.0, 24.0, 24.0);
        }
    }
    [host presentViewController:avc animated:YES completion:nil];
}

static void waimmortal_shareAudioFile(NSString *path, NSString *filenamePrefix, UIViewController *presenter) {
    if (!path.length) {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't export audio", @"Ses dışa aktarılamadı"), WAIToastKindError);
        return;
    }
    NSString *pathCopy = [path copy];
    NSString *prefixCopy = [filenamePrefix copy];
    __weak UIViewController *weakPresenter = presenter;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *ext = pathCopy.pathExtension;
        NSString *cleanExt = ext.length > 0 ? [ext lowercaseString] : (waimmortal_audioExtensionFromHeaderAtPath(pathCopy) ?: @"opus");
        NSString *tmpPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"%@_%@.%@", prefixCopy ?: @"Audio", [NSUUID UUID].UUIDString, cleanExt]];
        if (![[NSFileManager defaultManager] copyItemAtPath:pathCopy toPath:tmpPath error:nil]) {
            tmpPath = pathCopy;
        }
        NSString *cleanupPath = ![tmpPath isEqualToString:pathCopy] ? [tmpPath copy] : nil;
        NSURL *shareURL = [NSURL fileURLWithPath:tmpPath];
        dispatch_async(dispatch_get_main_queue(), ^{
            UIActivityViewController *avc = [[UIActivityViewController alloc] initWithActivityItems:@[shareURL] applicationActivities:nil];
            if (cleanupPath.length) {
                avc.completionWithItemsHandler = ^(UIActivityType activityType, BOOL completed, NSArray *returnedItems, NSError *activityError) {
                    [[NSFileManager defaultManager] removeItemAtPath:cleanupPath error:nil];
                };
            }
            waimmortal_presentActivityControllerWithRetries(4, avc, cleanupPath, weakPresenter);
        });
    });
}

static void waimmortal_saveOrShareMediaPath(NSString *path, BOOL knownAudio, NSString *audioPrefix, UIViewController *presenter) {
    if (knownAudio || waimmortal_isAudioExtension(path.pathExtension)) {
        waimmortal_shareAudioFile(path, audioPrefix, presenter);
        return;
    }
    NSString *ext = [path.pathExtension lowercaseString];
    if (ext.length > 0 && (waimmortal_isVideoExtension(ext) ||
                           [ext isEqualToString:@"jpg"] || [ext isEqualToString:@"jpeg"] ||
                           [ext isEqualToString:@"png"] || [ext isEqualToString:@"heic"] ||
                           [ext isEqualToString:@"heif"] || [ext isEqualToString:@"webp"] ||
                           [ext isEqualToString:@"gif"])) {
        waimmortal_saveMediaFileToPhotos(path);
        return;
    }
    NSString *pathCopy = [path copy];
    NSString *prefixCopy = [audioPrefix copy];
    __weak UIViewController *weakPresenter = presenter;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        if (waimmortal_isAudioHeaderAtPath(pathCopy)) {
            dispatch_async(dispatch_get_main_queue(), ^{
                waimmortal_shareAudioFile(pathCopy, prefixCopy, weakPresenter);
            });
        } else {
            waimmortal_saveMediaFileToPhotos(pathCopy);
        }
    });
}

static void waimmortal_saveSelectedStatus(id item, id displayed, UIViewController *presenter) {
    @try {
        NSString *path = waimmortal_selectedStatusPath(item) ?: waimmortal_selectedStatusPath(displayed);
        if (!path) {
            waimmortal_showToastKind(WAI_LOC(@"Status media isn't downloaded yet", @"Durum medyası henüz indirilmedi"), WAIToastKindError);
            return;
        }
        id msgA = waimmortal_unwrapMessageObject(item);
        id msgB = waimmortal_unwrapMessageObject(displayed);
        BOOL knownAudio = waimmortal_isVoiceOrAudioMessage(msgA) || waimmortal_isVoiceOrAudioMessage(msgB);
        waimmortal_saveOrShareMediaPath(path, knownAudio, @"Status_Audio", presenter);
    } @catch (NSException *exception) {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't save to Photos", @"Fotoğraflara kaydedilemedi"), WAIToastKindError);
    }
}

static void waimmortal_saveStatusFromSection(UIView *section) {
    if (![WAImmortalSettings sharedSettings].statusDownloader) return;
    // WhatsApp can build this menu before the viewer has selected a status.
    @try {
        Class viewerClass = NSClassFromString(@"WAStatusViewerViewController");
        if (!viewerClass || !section) return;

        UIResponder *responder = section;
        while (responder && ![responder isKindOfClass:viewerClass]) responder = responder.nextResponder;
        WAStatusViewerViewController *viewer = (WAStatusViewerViewController *)responder;
        if (!viewer) {
            id candidate = waimmortal_safeObjectProperty(section, @selector(delegate));
            if (candidate && [candidate isKindOfClass:viewerClass]) {
                viewer = candidate;
            }
        }
        id selected = [viewer respondsToSelector:@selector(currentStatusItem)] ? [viewer currentStatusItem] : nil;
        id displayed = [viewer respondsToSelector:@selector(displayedStatus)] ? [viewer displayedStatus] : nil;
        waimmortal_saveSelectedStatus(selected, displayed, (UIViewController *)viewer);
    } @catch (NSException *exception) {
        waimmortal_showToast(WAI_LOC(@"Couldn't save to Photos", @"Fotoğraflara kaydedilemedi"));
    }
}

static __thread void *gWAIActiveStatusSectionPtr = NULL;

static id waimmortal_makeWDSSaveActionGroup(UIView *section) {
    Class actionCls = NSClassFromString(@"WDSActionConfiguration");
    Class groupCls = NSClassFromString(@"WDSActionGroupConfiguration");
    if (!actionCls || !groupCls) return nil;

    SEL actionSel = @selector(actionWithTitle:callback:);
    Method actionMethod = class_getClassMethod(actionCls, actionSel);
    SEL groupSel = @selector(initWithActions:);
    Method groupMethod = class_getInstanceMethod(groupCls, groupSel);
    if (!actionMethod || !groupMethod) return nil;
    if (method_getNumberOfArguments(actionMethod) != 4 || method_getNumberOfArguments(groupMethod) != 3) return nil;

    char retType[16] = {0};
    method_getReturnType(actionMethod, retType, sizeof(retType));
    if (retType[0] != '@') return nil;
    method_getReturnType(groupMethod, retType, sizeof(retType));
    if (retType[0] != '@') return nil;

    __weak UIView *weakSection = section;
    void (^callback)(void) = ^{
        waimmortal_saveStatusFromSection(weakSection);
    };
    id action = ((id (*)(id, SEL, NSString *, id))objc_msgSend)(actionCls, actionSel, WAI_LOC(@"Save to Photos", @"Fotoğraflara Kaydet"), callback);
    if (!action) return nil;
    id group = [((WDSActionGroupConfiguration *)[groupCls alloc]) initWithActions:@[action]];
    return group;
}

%hook WAStatusViewerViewController

- (void)markCurrentStatusAsViewed {
    WAI_OBSERVE(WAStatusViewerViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].anonymousStatus) {
        id cur = [self respondsToSelector:@selector(displayedStatus)] ? [self displayedStatus] : nil;
        if (!cur && [self respondsToSelector:@selector(currentStatusItem)]) {
            cur = [self currentStatusItem];
        }
        if (!cur || waimmortal_isIncomingStatusObject(cur)) {
            return;
        }
    }
    %orig;
}

- (void)markStatusAsViewingIfNeeded:(id)status {
    if ([WAImmortalSettings sharedSettings].anonymousStatus && (!status || waimmortal_isIncomingStatusObject(status))) {
        return;
    }
    %orig(status);
}

- (void)addButtonsToActionSheet:(WAActionSheetPresenter *)actionSheet forIncomingStatusMessage:(id)arg2 {
    %orig;
    if ([WAImmortalSettings sharedSettings].statusDownloader && actionSheet) {
        @try {
            if ([actionSheet respondsToSelector:@selector(addButtonWithTitle:image:useBoldText:handler:)]) {
                id selected = arg2 ?: ([self respondsToSelector:@selector(displayedStatus)] ? [self displayedStatus] : nil);
                [actionSheet addButtonWithTitle:WAI_LOC(@"Save to Photos", @"Fotoğraflara Kaydet") image:nil useBoldText:NO handler:^(id action) {
                    waimmortal_saveSelectedStatus(selected, nil, (UIViewController *)self);
                }];
            }
        } @catch (NSException *e) {}
    }
}


%end

%hook WDSActionConfiguration

+ (id)actionWithTitle:(id)title callback:(void (^)(void))callback {
    WAI_OBSERVE(WDSActionConfiguration, _cmd);
    if (!tWAIMaskViewOnceForSave || !callback) {
        return %orig(title, callback);
    }
    void (^origCB)(void) = [callback copy];
    void (^wrappedCB)(void) = ^{
        if (![WAImmortalSettings sharedSettings].antiViewOnce) {
            origCB();
            return;
        }
        BOOL prev = tWAIMaskViewOnceForSave;
        tWAIMaskViewOnceForSave = YES;
        @try {
            origCB();
        } @finally {
            tWAIMaskViewOnceForSave = prev;
        }
    };
    return %orig(title, wrappedCB);
}

%end

%hook WDSMenuConfiguration

+ (id)deferredWithTitle:(id)title groups:(id)groups {
    WAI_OBSERVE(WDSMenuConfiguration, _cmd);
    if (tWAIMaskViewOnceForSave && groups) {
        NSArray *(^origVO)(void) = [groups copy];
        groups = ^NSArray *{
            if (![WAImmortalSettings sharedSettings].antiViewOnce) {
                return origVO ? origVO() : @[];
            }
            BOOL prev = tWAIMaskViewOnceForSave;
            tWAIMaskViewOnceForSave = YES;
            @try {
                return origVO ? origVO() : @[];
            } @finally {
                tWAIMaskViewOnceForSave = prev;
            }
        };
    }
    UIView *activeSection = (__bridge UIView *)gWAIActiveStatusSectionPtr;
    if (!activeSection || ![WAImmortalSettings sharedSettings].statusDownloader || !groups) {
        return %orig(title, groups);
    }
    __weak UIView *weakSection = activeSection;
    NSArray *(^origGroups)(void) = [groups copy];
    NSArray *(^wrappedGroups)(void) = ^NSArray *{
        NSArray *result = origGroups ? origGroups() : @[];
        if (![WAImmortalSettings sharedSettings].statusDownloader) {
            return result;
        }
        @try {
            if (!result || waimmortal_isProxyObject(result) || ![result isKindOfClass:[NSArray class]]) {
                return result;
            }
            id saveGroup = waimmortal_makeWDSSaveActionGroup(weakSection);
            if (saveGroup) {
                return [result arrayByAddingObject:saveGroup];
            }
        } @catch (NSException *e) {}
        return result;
    };
    return %orig(title, wrappedGroups);
}

%end

%hook WAStatusViewerSectionView

- (UIMenu *)headerViewMenuForMoreOptions:(id)arg1 {
    WAI_OBSERVE(WAStatusViewerSectionView, _cmd);
    BOOL enabled = [WAImmortalSettings sharedSettings].statusDownloader;
    void *prevSection = gWAIActiveStatusSectionPtr;
    if (enabled) {
        gWAIActiveStatusSectionPtr = (__bridge void *)self;
    }
    id menu;
    @try {
        menu = %orig(arg1);
    } @finally {
        gWAIActiveStatusSectionPtr = prevSection;
    }
    if (!enabled || !menu || waimmortal_isProxyObject(menu)) {
        return menu;
    }
    @try {
        if (![menu isKindOfClass:[UIMenu class]]) {
            return menu;
        }
        __weak UIView *weakSection = (UIView *)self;
        UIAction *saveAction = [UIAction actionWithTitle:WAI_LOC(@"Save to Photos", @"Fotoğraflara Kaydet")
                                                   image:[UIImage systemImageNamed:@"square.and.arrow.down"]
                                              identifier:nil
                                                 handler:^(__kindof UIAction * _Nonnull action) {
            waimmortal_saveStatusFromSection(weakSection);
        }];
        if (!saveAction) {
            return menu;
        }
        NSArray *children = [((UIMenu *)menu).children isKindOfClass:[NSArray class]] ? ((UIMenu *)menu).children : @[];
        return [(UIMenu *)menu menuByReplacingChildren:[children arrayByAddingObject:saveAction]];
    } @catch (NSException *e) {
        return menu;
    }
}

%end

// -------------------------------------------------------------
// 8b. Media: View-Once Viewer Direct Save & Screenshot Unblock
// -------------------------------------------------------------
static const NSInteger kWAIViewOnceSaveBarItemTag = 888778;
static const NSInteger kWAIViewOnceSaveFloatingBtnTag = 888779;
static char kWAIViewOnceMessageAssocKey;
static char kWAICachedCandidatePtrKey;
static char kWAINavItemPinnedSaveItemKey;
static __thread BOOL tWAIUpdatingPinnedNavItems = NO;
static uint64_t gWAILastViewOnceSaveTapNs = 0;

static NSString *waimmortal_extractViewOnceMediaPath(id rawObj, id fallbackCtx) {
    if (!rawObj || waimmortal_isProxyObject(rawObj)) return nil;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *candidates = nil;
    id unwrapped = waimmortal_unwrapMessageObject(rawObj);
    if (unwrapped && unwrapped != rawObj) {
        candidates = @[unwrapped, rawObj];
    } else if (unwrapped) {
        candidates = @[unwrapped];
    } else {
        return nil;
    }

    for (id obj in candidates) {
        NSString *p = waimmortal_existingStatusFilePath(obj);
        if (p) return p;

        @try {
            if ([obj respondsToSelector:@selector(mediaFilePath)]) {
                NSString *mfp = [obj mediaFilePath];
                if ([mfp isKindOfClass:[NSString class]] && mfp.length > 0 && [fm fileExistsAtPath:mfp]) {
                    return mfp;
                }
            }
            if ([obj respondsToSelector:@selector(mediaURL)]) {
                NSURL *u = [obj mediaURL];
                if ([u isKindOfClass:[NSURL class]] && u.isFileURL && u.path.length > 0 && [fm fileExistsAtPath:u.path]) {
                    return u.path;
                }
            }
            for (NSString *itemKey in @[@"mediaItem", @"mutableMediaItem"]) {
                SEL sel = NSSelectorFromString(itemKey);
                id item = waimmortal_safeObjectProperty(obj, sel);
                if (!item) continue;
                NSString *lp = waimmortal_safeObjectProperty(item, @selector(mediaLocalPath));
                if ([lp isKindOfClass:[NSString class]] && lp.length > 0) {
                    if ([fm fileExistsAtPath:lp]) return lp;
                    Class mediaItemCls = NSClassFromString(@"WAMediaItem");
                    id ctx = waimmortal_safeObjectProperty(obj, @selector(userContext)) ?: fallbackCtx;
                    if (ctx && mediaItemCls && [mediaItemCls respondsToSelector:@selector(absolutePathFrom:userContext:)]) {
                        NSString *abs = ((NSString *(*)(id, SEL, NSString *, id))objc_msgSend)(mediaItemCls, @selector(absolutePathFrom:userContext:), lp, ctx);
                        if ([abs isKindOfClass:[NSString class]] && abs.length > 0 && [fm fileExistsAtPath:abs]) {
                            return abs;
                        }
                    }
                }
                NSURL *iu = waimmortal_safeObjectProperty(item, @selector(mediaURL));
                if ([iu isKindOfClass:[NSURL class]] && iu.isFileURL && iu.path.length > 0 && [fm fileExistsAtPath:iu.path]) {
                    return iu.path;
                }
            }
            if ([obj respondsToSelector:@selector(relativeMediaPath)]) {
                NSString *rel = [obj relativeMediaPath];
                Class mediaItemCls = NSClassFromString(@"WAMediaItem");
                id ctx = waimmortal_safeObjectProperty(obj, @selector(userContext)) ?: fallbackCtx;
                if (ctx && [rel isKindOfClass:[NSString class]] && rel.length > 0 &&
                    mediaItemCls && [mediaItemCls respondsToSelector:@selector(absolutePathFrom:userContext:)]) {
                    NSString *abs = ((NSString *(*)(id, SEL, NSString *, id))objc_msgSend)(mediaItemCls, @selector(absolutePathFrom:userContext:), rel, ctx);
                    if ([abs isKindOfClass:[NSString class]] && abs.length > 0 && [fm fileExistsAtPath:abs]) {
                        return abs;
                    }
                }
            }
        } @catch (NSException *e) {}
    }
    return nil;
}

static NSString *waimmortal_findActivePlayerFilePath(UIView *view, int depth) {
    if (!view || depth > 12 || view.hidden) return nil;
    static Class sPlayerLayerCls;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        sPlayerLayerCls = NSClassFromString(@"AVPlayerLayer");
    });
    if (sPlayerLayerCls && [view.layer isKindOfClass:sPlayerLayerCls]) {
        id player = waimmortal_safeObjectProperty(view.layer, NSSelectorFromString(@"player"));
        id item = waimmortal_safeObjectProperty(player, NSSelectorFromString(@"currentItem"));
        id asset = waimmortal_safeObjectProperty(item, NSSelectorFromString(@"asset"));
        NSURL *url = waimmortal_safeObjectProperty(asset, @selector(URL));
        if ([url isKindOfClass:[NSURL class]] && url.isFileURL && url.path.length > 0 &&
            [[NSFileManager defaultManager] fileExistsAtPath:url.path]) {
            return url.path;
        }
    }
    for (UIView *sub in view.subviews) {
        NSString *found = waimmortal_findActivePlayerFilePath(sub, depth + 1);
        if (found) return found;
    }
    return nil;
}

static UIImage *waimmortal_findLargestRenderedImage(UIView *view, int depth) {
    if (!view || depth > 12 || view.hidden || view.alpha < 0.05) return nil;
    UIImage *best = nil;
    CGFloat bestArea = 150.0 * 150.0;
    if ([view isKindOfClass:[UIImageView class]]) {
        UIImage *img = ((UIImageView *)view).image;
        if (img) {
            CGFloat area = (img.size.width * img.scale) * (img.size.height * img.scale);
            if (area >= bestArea && view.bounds.size.width >= 100.0 && view.bounds.size.height >= 100.0) {
                best = img;
                bestArea = area;
            }
        }
    }
    for (UIView *sub in view.subviews) {
        UIImage *cand = waimmortal_findLargestRenderedImage(sub, depth + 1);
        if (cand) {
            CGFloat area = (cand.size.width * cand.scale) * (cand.size.height * cand.scale);
            if (area > bestArea) {
                best = cand;
                bestArea = area;
            }
        }
    }
    return best;
}

static void waimmortal_saveViewOnceFromController(UIViewController *vc, id rawMsg) {
    if (!vc) return;
    uint64_t nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (gWAILastViewOnceSaveTapNs != 0 && nowNs - gWAILastViewOnceSaveTapNs < 800000000ULL) return;
    gWAILastViewOnceSaveTapNs = nowNs;

    @try {
        id msg = waimmortal_unwrapMessageObject(rawMsg);
        id fallbackCtx = waimmortal_safeObjectProperty(vc, @selector(userContext));
        NSString *path = waimmortal_extractViewOnceMediaPath(rawMsg, fallbackCtx);
        if (!path.length && vc.viewIfLoaded) {
            path = waimmortal_findActivePlayerFilePath(vc.viewIfLoaded, 0);
        }
        if (path.length > 0) {
            waimmortal_saveOrShareMediaPath(path, waimmortal_isVoiceOrAudioMessage(msg), @"ViewOnce_Audio", vc);
            return;
        }

        UIImage *rendered = waimmortal_findLargestRenderedImage(vc.viewIfLoaded, 0);
        if (rendered) {
            [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                [PHAssetChangeRequest creationRequestForAssetFromImage:rendered];
            } completionHandler:^(BOOL ok, NSError * _Nullable err) {
                waimmortal_finishPhotosSaveWithPreviewFlag(ok, nil, YES);
            }];
            return;
        }
        waimmortal_showToastKind(WAI_LOC(@"Media isn't downloaded yet", @"Medya henüz indirilmedi"), WAIToastKindError);
    } @catch (NSException *e) {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't save media", @"Medya kaydedilemedi"), WAIToastKindError);
    }
}

static id waimmortal_currentViewOnceCandidate(UIViewController *vc) {
    if (!vc) return nil;
    if ([vc respondsToSelector:@selector(currentMessage)]) {
        id cur = [(WAMediaBrowserViewController *)vc currentMessage];
        if (cur) return cur;
    }
    if ([vc respondsToSelector:@selector(currentMedia)]) {
        id curMedia = [(WAMediaBrowserViewController *)vc currentMedia];
        if (curMedia) return curMedia;
    }
    return objc_getAssociatedObject(vc, &kWAIViewOnceMessageAssocKey);
}

static void waimmortal_unprotectCaptureViews(UIView *root, int depth) {
    if (!root || depth > 6) return;
    if ([root isKindOfClass:[UITextField class]]) {
        UITextField *tf = (UITextField *)root;
        if (tf.isSecureTextEntry) {
            tf.secureTextEntry = NO;
        }
    }
    for (UIView *sub in root.subviews) {
        waimmortal_unprotectCaptureViews(sub, depth + 1);
    }
}

@interface WAIWeakViewOnceCache : NSObject
@property (nonatomic, weak) id candidate;
@property (nonatomic) BOOL value;
@end

@implementation WAIWeakViewOnceCache
@end

static BOOL waimmortal_cachedIsCandidateViewOnce(UIViewController *vc, id candidate) {
    if (!candidate) return NO;
    WAIWeakViewOnceCache *cached = objc_getAssociatedObject(vc, &kWAICachedCandidatePtrKey);
    if (cached && cached.candidate == candidate) {
        return cached.value;
    }
    BOOL val = waimmortal_isRealViewOnce(candidate);
    WAIWeakViewOnceCache *next = [WAIWeakViewOnceCache new];
    next.candidate = candidate;
    next.value = val;
    objc_setAssociatedObject(vc, &kWAICachedCandidatePtrKey, next, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return val;
}

static void waimmortal_setPinnedRightBarButtonItems(UINavigationItem *navItem, NSArray<UIBarButtonItem *> *items) {
    BOOL prev = tWAIUpdatingPinnedNavItems;
    tWAIUpdatingPinnedNavItems = YES;
    @try {
        navItem.rightBarButtonItems = items;
    } @finally {
        tWAIUpdatingPinnedNavItems = prev;
    }
}

static void waimmortal_updateViewOnceSaveButton(UIViewController *vc, id explicitCandidate, BOOL forceForViewOnceVC, BOOL unprotectTree) {
    if (!vc) return;
    id candidate = explicitCandidate ?: waimmortal_currentViewOnceCandidate(vc);
    BOOL enabled = [WAImmortalSettings sharedSettings].antiViewOnce &&
                   (forceForViewOnceVC || waimmortal_cachedIsCandidateViewOnce(vc, candidate));

    UINavigationItem *navItem = vc.navigationItem;
    UIView *existingFloat = [vc.viewIfLoaded viewWithTag:kWAIViewOnceSaveFloatingBtnTag];

    if (!enabled) {
        if (navItem) {
            objc_setAssociatedObject(navItem, &kWAINavItemPinnedSaveItemKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            NSArray<UIBarButtonItem *> *existing = navItem.rightBarButtonItems;
            for (UIBarButtonItem *item in existing) {
                if (item.tag == kWAIViewOnceSaveBarItemTag) {
                    NSMutableArray *trimmed = [existing mutableCopy];
                    [trimmed removeObject:item];
                    waimmortal_setPinnedRightBarButtonItems(navItem, trimmed);
                    break;
                }
            }
        }
        existingFloat.hidden = YES;
        return;
    }

    if (unprotectTree && vc.viewIfLoaded) {
        waimmortal_unprotectCaptureViews(vc.viewIfLoaded, 0);
    }

    BOOL isFS = ([vc respondsToSelector:@selector(isFullScreen)] && [(WAGenericMediaBrowserViewController *)vc isFullScreen]);
    if (isFS) {
        existingFloat.hidden = YES;
        return;
    }

    UINavigationBar *navBar = vc.navigationController.navigationBar;
    BOOL navBarAcceptsButtons = ![vc respondsToSelector:@selector(shouldAddActionButtonsToNavbar)] ||
                                [(WAGenericMediaBrowserViewController *)vc shouldAddActionButtonsToNavbar];
    BOOL isTopOfNav = (vc.navigationController != nil && vc.navigationController.topViewController == vc);
    BOOL hasVisibleNavBar = (isTopOfNav &&
                             !vc.navigationController.navigationBarHidden &&
                             navBar != nil && !navBar.hidden && navBar.alpha > 0.05 &&
                             navBarAcceptsButtons);
    __weak UIViewController *weakVC = vc;

    if (hasVisibleNavBar && navItem) {
        UIBarButtonItem *pinnedItem = objc_getAssociatedObject(navItem, &kWAINavItemPinnedSaveItemKey);
        if (!pinnedItem) {
            UIAction *act = [UIAction actionWithTitle:WAI_LOC(@"Save", @"Kaydet")
                                                image:[UIImage systemImageNamed:@"square.and.arrow.down"]
                                           identifier:nil
                                              handler:^(__kindof UIAction * _Nonnull action) {
                UIViewController *strongVC = weakVC;
                waimmortal_saveViewOnceFromController(strongVC, waimmortal_currentViewOnceCandidate(strongVC));
            }];
            pinnedItem = [[UIBarButtonItem alloc] initWithPrimaryAction:act];
            pinnedItem.tag = kWAIViewOnceSaveBarItemTag;
            pinnedItem.accessibilityLabel = WAI_LOC(@"Save View Once Media", @"Tek Görüntülemelik Medyayı Kaydet");
            objc_setAssociatedObject(navItem, &kWAINavItemPinnedSaveItemKey, pinnedItem, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        NSArray<UIBarButtonItem *> *existing = navItem.rightBarButtonItems ?: @[];
        BOOL alreadyPresent = NO;
        for (UIBarButtonItem *item in existing) {
            if (item.tag == kWAIViewOnceSaveBarItemTag) {
                alreadyPresent = YES;
                break;
            }
        }
        if (!alreadyPresent) {
            waimmortal_setPinnedRightBarButtonItems(navItem, [existing arrayByAddingObject:pinnedItem]);
        }
        existingFloat.hidden = YES;
        return;
    }

    if (navItem && objc_getAssociatedObject(navItem, &kWAINavItemPinnedSaveItemKey)) {
        objc_setAssociatedObject(navItem, &kWAINavItemPinnedSaveItemKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSArray<UIBarButtonItem *> *existing = navItem.rightBarButtonItems;
        for (UIBarButtonItem *item in existing) {
            if (item.tag == kWAIViewOnceSaveBarItemTag) {
                NSMutableArray *trimmed = [existing mutableCopy];
                [trimmed removeObject:item];
                waimmortal_setPinnedRightBarButtonItems(navItem, trimmed);
                break;
            }
        }
    }

    if (!vc.viewIfLoaded) return;
    if (!existingFloat) {
        UIAction *act = [UIAction actionWithTitle:@""
                                            image:[UIImage systemImageNamed:@"square.and.arrow.down"]
                                       identifier:nil
                                          handler:^(__kindof UIAction * _Nonnull action) {
            UIViewController *strongVC = weakVC;
            waimmortal_saveViewOnceFromController(strongVC, waimmortal_currentViewOnceCandidate(strongVC));
        }];
        UIButton *btn = [UIButton buttonWithType:UIButtonTypeSystem primaryAction:act];
        btn.tag = kWAIViewOnceSaveFloatingBtnTag;
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        btn.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.78];
        btn.tintColor = [UIColor whiteColor];
        btn.layer.cornerRadius = 20.0;
        btn.layer.masksToBounds = YES;
        btn.accessibilityLabel = WAI_LOC(@"Save View Once Media", @"Tek Görüntülemelik Medyayı Kaydet");
        [vc.view addSubview:btn];
        UILayoutGuide *safe = vc.view.safeAreaLayoutGuide;
        [NSLayoutConstraint activateConstraints:@[
            [btn.widthAnchor constraintEqualToConstant:40.0],
            [btn.heightAnchor constraintEqualToConstant:40.0],
            [btn.topAnchor constraintEqualToAnchor:safe.topAnchor constant:56.0],
            [btn.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16.0],
        ]];
        existingFloat = btn;
    }
    existingFloat.hidden = NO;
    [vc.view bringSubviewToFront:existingFloat];
}

%hook UINavigationItem

- (void)setRightBarButtonItems:(NSArray<UIBarButtonItem *> *)items animated:(BOOL)animated {
    if (!tWAIUpdatingPinnedNavItems && [WAImmortalSettings sharedSettings].antiViewOnce) {
        UIBarButtonItem *pinned = objc_getAssociatedObject(self, &kWAINavItemPinnedSaveItemKey);
        if (pinned) {
            BOOL found = NO;
            for (UIBarButtonItem *item in items) {
                if (item.tag == kWAIViewOnceSaveBarItemTag) {
                    found = YES;
                    break;
                }
            }
            if (!found) {
                items = items.count > 0 ? [items arrayByAddingObject:pinned] : @[pinned];
            }
        }
    }
    %orig(items, animated);
}

- (void)setRightBarButtonItem:(UIBarButtonItem *)item animated:(BOOL)animated {
    if (!tWAIUpdatingPinnedNavItems && [WAImmortalSettings sharedSettings].antiViewOnce) {
        UIBarButtonItem *pinned = objc_getAssociatedObject(self, &kWAINavItemPinnedSaveItemKey);
        if (pinned && item.tag != kWAIViewOnceSaveBarItemTag) {
            NSArray *combined = item ? @[item, pinned] : @[pinned];
            [self setRightBarButtonItems:combined animated:animated];
            return;
        }
    }
    %orig(item, animated);
}

%end

%hook UIAction

+ (instancetype)actionWithTitle:(NSString *)title image:(UIImage *)image identifier:(UIActionIdentifier)identifier handler:(UIActionHandler)handler {
    if (!tWAIMaskViewOnceForSave || !handler) {
        return %orig(title, image, identifier, handler);
    }
    UIActionHandler origHandler = [handler copy];
    UIActionHandler wrapped = ^(__kindof UIAction * _Nonnull action) {
        if (![WAImmortalSettings sharedSettings].antiViewOnce) {
            origHandler(action);
            return;
        }
        BOOL prev = tWAIMaskViewOnceForSave;
        tWAIMaskViewOnceForSave = YES;
        @try {
            origHandler(action);
        } @finally {
            tWAIMaskViewOnceForSave = prev;
        }
    };
    return %orig(title, image, identifier, wrapped);
}

%end

%hook WABlockScreenshotViewProvider

- (id)initWithIsProtected:(BOOL)isProtected {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        return %orig(NO);
    }
    return %orig(isProtected);
}

- (BOOL)isProtected {
    WAI_OBSERVE(WABlockScreenshotViewProvider, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        return NO;
    }
    return %orig;
}

- (void)setIsProtected:(BOOL)isProtected {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        %orig(NO);
        return;
    }
    %orig(isProtected);
}

%end

%hook WAViewOnceSpLogger

- (void)logWamEventScreenshotAttemptWithIsBlocked:(BOOL)blocked message:(id)msg {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) return;
    %orig(blocked, msg);
}

- (void)logWamEventScreenRecordingAttemptWithIsBlocked:(BOOL)blocked message:(id)msg messageType:(int)type {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) return;
    %orig(blocked, msg, type);
}

%end

%hook WAViewOnceMessageViewController

- (id)initWithMessage:(id)message dependencies:(id)deps userContext:(id)ctx protectedViewController:(id)pvc {
    WAI_OBSERVE(WAViewOnceMessageViewController, _cmd);
    id res = %orig(message, deps, ctx, pvc);
    if (res && message) {
        objc_setAssociatedObject(res, &kWAIViewOnceMessageAssocKey, message, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return res;
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateViewOnceSaveButton(self, nil, YES, YES);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateViewOnceSaveButton(self, nil, YES, YES);
}

- (void)viewDidLayoutSubviews {
    %orig;
    waimmortal_updateViewOnceSaveButton(self, nil, YES, NO);
}

- (void)userDidTakeScreenshot:(id)note {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) return;
    %orig(note);
}

%end

static BOOL waimmortal_hasViewOnceSaveParent(UIViewController *vc) {
    Class voCls = NSClassFromString(@"WAViewOnceMessageViewController");
    Class mbCls = NSClassFromString(@"WAMediaBrowserViewController");
    UIViewController *p = vc.parentViewController;
    while (p) {
        if ((voCls && [p isKindOfClass:voCls]) || (mbCls && [p isKindOfClass:mbCls])) {
            return YES;
        }
        p = p.parentViewController;
    }
    return NO;
}

@interface _TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController : UIViewController
@end

%hook _TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController

- (void)viewDidAppear:(BOOL)animated {
    WAI_OBSERVE(_TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController, _cmd);
    %orig(animated);
    if (![WAImmortalSettings sharedSettings].antiViewOnce) return;
    if (waimmortal_hasViewOnceSaveParent(self)) {
        if (self.viewIfLoaded) waimmortal_unprotectCaptureViews(self.viewIfLoaded, 0);
        return;
    }
    waimmortal_updateViewOnceSaveButton(self, nil, YES, YES);
}

- (void)viewDidLayoutSubviews {
    %orig;
    if (![WAImmortalSettings sharedSettings].antiViewOnce || waimmortal_hasViewOnceSaveParent(self)) return;
    waimmortal_updateViewOnceSaveButton(self, nil, YES, NO);
}

%end

%hook WAGenericMediaBrowserViewController

- (id)initWithGenericMediaManager:(id)mgr toolbar:(id)tb sendingWithForwardPicker:(BOOL)fwd isProtected:(BOOL)prot isReplyViewEnabled:(BOOL)rve isRepliesEnabled:(BOOL)re userContext:(id)ctx {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) prot = NO;
    return %orig(mgr, tb, fwd, prot, rve, re, ctx);
}

- (id)initWithGenericMediaManager:(id)mgr toolbar:(id)tb sendingWithForwardPicker:(BOOL)fwd isProtected:(BOOL)prot isReplyViewEnabled:(BOOL)rve userContext:(id)ctx {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) prot = NO;
    return %orig(mgr, tb, fwd, prot, rve, ctx);
}

- (id)initWithGenericMediaManager:(id)mgr toolbar:(id)tb sendingWithForwardPicker:(BOOL)fwd isProtected:(BOOL)prot userContext:(id)ctx {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) prot = NO;
    return %orig(mgr, tb, fwd, prot, ctx);
}

- (BOOL)isProtected {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) return NO;
    return %orig;
}

- (BOOL)verifyScreenshotProtection {
    WAI_OBSERVE(WAGenericMediaBrowserViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce) return NO;
    return %orig;
}

- (void)updateNavigationBarItems {
    %orig;
    waimmortal_updateViewOnceSaveButton(self, nil, NO, NO);
}

- (void)setFullScreen:(BOOL)fullScreen animated:(BOOL)animated {
    %orig(fullScreen, animated);
    waimmortal_updateViewOnceSaveButton(self, nil, NO, NO);
}

%end

%hook WAMediaBrowserViewController

+ (id)newMediaBrowserViewControllerForMediaInMedia:(id)media sendingWithForwardPicker:(BOOL)fwd singleMediaManager:(BOOL)single mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx restrictsMediaActions:(BOOL)restricts {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && waimmortal_isRealViewOnce(media)) {
        restricts = NO;
    }
    id res = %orig(media, fwd, single, prov, ep, ctx, restricts);
    if (res && media) {
        objc_setAssociatedObject(res, &kWAIViewOnceMessageAssocKey, media, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return res;
}

- (id)initWithMediaManager:(id)mgr selectedMedia:(id)media sendingWithForwardPicker:(BOOL)fwd mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx disableActionAndForward:(BOOL)disableAction restrictsMediaActions:(BOOL)restricts {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && waimmortal_isRealViewOnce(media)) {
        disableAction = NO;
        restricts = NO;
    }
    id res = %orig(mgr, media, fwd, prov, ep, ctx, disableAction, restricts);
    if (res && media) {
        objc_setAssociatedObject(res, &kWAIViewOnceMessageAssocKey, media, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return res;
}

- (BOOL)restrictsMediaActions {
    WAI_OBSERVE(WAMediaBrowserViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        id cand = waimmortal_currentViewOnceCandidate(self);
        if (waimmortal_cachedIsCandidateViewOnce(self, cand)) {
            return NO;
        }
    }
    return %orig;
}

- (void)userDidTakeScreenshot:(id)note {
    if ([WAImmortalSettings sharedSettings].antiViewOnce) {
        id cand = waimmortal_currentViewOnceCandidate(self);
        if (waimmortal_cachedIsCandidateViewOnce(self, cand)) {
            return;
        }
    }
    %orig(note);
}

- (void)setFullScreen:(BOOL)fullScreen animated:(BOOL)animated {
    %orig(fullScreen, animated);
    waimmortal_updateViewOnceSaveButton(self, nil, NO, NO);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateViewOnceSaveButton(self, nil, NO, YES);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateViewOnceSaveButton(self, nil, NO, YES);
}

- (void)viewDidLayoutSubviews {
    %orig;
    waimmortal_updateViewOnceSaveButton(self, nil, NO, NO);
}

- (void)updateToolbar {
    %orig;
    waimmortal_updateViewOnceSaveButton(self, nil, NO, NO);
}

- (void)updateOverflowMenuItemsForMedia:(id)media {
    WAI_OBSERVE(WAMediaBrowserViewController, _cmd);
    if (media) {
        objc_setAssociatedObject(self, &kWAIViewOnceMessageAssocKey, media, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    if (![WAImmortalSettings sharedSettings].antiViewOnce || !waimmortal_isRealViewOnce(media)) {
        %orig(media);
        waimmortal_updateViewOnceSaveButton(self, media, NO, NO);
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig(media);
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
    waimmortal_updateViewOnceSaveButton(self, media, NO, YES);
}

- (void)addSaveToCameraRollActionTo:(id)dest media:(id)media isGroupSuspended:(BOOL)suspended {
    if (![WAImmortalSettings sharedSettings].antiViewOnce || !waimmortal_isRealViewOnce(media)) {
        %orig(dest, media, suspended);
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig(dest, media, suspended);
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
}

- (void)addShareActionTo:(id)dest media:(id)media isGroupSuspended:(BOOL)suspended barButtonItem:(id)barItem {
    if (![WAImmortalSettings sharedSettings].antiViewOnce || !waimmortal_isRealViewOnce(media)) {
        %orig(dest, media, suspended, barItem);
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig(dest, media, suspended, barItem);
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
}

- (void)showActivityViewControllerForMedia:(id)media fromBarButtonItem:(id)barItem {
    if (![WAImmortalSettings sharedSettings].antiViewOnce || !waimmortal_isRealViewOnce(media)) {
        %orig(media, barItem);
        return;
    }
    BOOL prev = tWAIMaskViewOnceForSave;
    tWAIMaskViewOnceForSave = YES;
    @try {
        %orig(media, barItem);
    } @finally {
        tWAIMaskViewOnceForSave = prev;
    }
}

%end

// -------------------------------------------------------------
// 8c. Media: Save Contact Profile Photos (Restore Share/Save & Unblock Screenshots)
// -------------------------------------------------------------
static const NSInteger kWAIProfilePhotoSaveBarItemTag = 888780;
static uint64_t gWAILastProfilePhotoSaveTapNs = 0;

@interface WAGroupIconViewController : UIViewController
+ (id)controllerWithJID:(id)jid userContext:(id)ctx isProtected:(BOOL)isProtected showSharePictureButton:(BOOL)showShare prePopulateWithProfilePicture:(id)prePop;
- (BOOL)isProtected;
- (void)setIsProtected:(BOOL)isProtected;
- (BOOL)showSharePictureButton;
- (void)setShowSharePictureButton:(BOOL)showShare;
- (UIImage *)profilePicture;
- (NSString *)fullsizePictureURLPath;
- (UIImageView *)imageView;
- (void)updateControlsWithProfilePicture:(id)pic;
- (void)addScreenshotProtectionIfNeeded;
- (void)addScreenRecordingProtectionIfNeeded;
- (BOOL)verifyScreenshotProtection;
- (void)userDidTakeScreenshot:(id)note;
- (void)showScreenshotBlockedToast;
@end

@interface WAPictureContainerViewControllerV3 : UIViewController
- (BOOL)showSharePictureButton;
- (void)installProfilePictureScreenshotProtectionIfNeeded;
- (void)profilePictureUserDidTakeScreenshot:(id)note;
@end

@interface WAPictureContainerViewController : UIViewController
- (BOOL)showSharePictureButton;
@end

@interface _TtC21WAGroupAndContactInfo24CoverPhotoViewController : UIViewController
- (BOOL)isShareButtonVisible;
- (void)setIsShareButtonVisible:(BOOL)visible;
@end

static BOOL waimmortal_extractProfilePhotoMedia(UIViewController *vc, NSString * __autoreleasing *outPath, UIImage * __autoreleasing *outImage) {
    if (!vc || waimmortal_isProxyObject(vc)) return NO;
    NSString *fullPath = waimmortal_safeStringProperty(vc, @selector(fullsizePictureURLPath));
    if (fullPath.length > 0 && [[NSFileManager defaultManager] fileExistsAtPath:fullPath]) {
        if (outPath) *outPath = fullPath;
        return YES;
    }
    id pic = waimmortal_safeObjectProperty(vc, @selector(profilePicture));
    if ([pic isKindOfClass:[UIImage class]]) {
        if (outImage) *outImage = (UIImage *)pic;
        return YES;
    }
    id iv = waimmortal_safeObjectProperty(vc, @selector(imageView));
    if ([iv isKindOfClass:[UIImageView class]] && ((UIImageView *)iv).image) {
        if ([iv respondsToSelector:@selector(isShowingPlaceholder)]) {
            if (((BOOL (*)(id, SEL))objc_msgSend)(iv, @selector(isShowingPlaceholder))) {
                return NO;
            }
        }
        if (outImage) *outImage = ((UIImageView *)iv).image;
        return YES;
    }
    return NO;
}

static void waimmortal_saveProfilePhotoFromController(UIViewController *vc) {
    if (!vc) return;
    uint64_t nowNs = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    if (gWAILastProfilePhotoSaveTapNs != 0 && nowNs - gWAILastProfilePhotoSaveTapNs < 800000000ULL) return;
    gWAILastProfilePhotoSaveTapNs = nowNs;

    @try {
        NSString *path = nil;
        UIImage *image = nil;
        if (!waimmortal_extractProfilePhotoMedia(vc, &path, &image)) {
            waimmortal_showToastKind(WAI_LOC(@"Profile photo isn't loaded yet", @"Profil fotoğrafı henüz yüklenmedi"), WAIToastKindError);
            return;
        }
        if (path.length > 0) {
            waimmortal_saveMediaFileToPhotos(path);
            return;
        }
        if (image) {
            [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                [PHAssetChangeRequest creationRequestForAssetFromImage:image];
            } completionHandler:^(BOOL ok, NSError * _Nullable err) {
                waimmortal_finishPhotosSave(ok, nil);
            }];
        }
    } @catch (NSException *e) {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't save to Photos", @"Fotoğraflara kaydedilemedi"), WAIToastKindError);
    }
}

static void waimmortal_removeFallbackProfilePhotoSaveButton(UINavigationItem *navItem) {
    if (!navItem) return;
    NSArray<UIBarButtonItem *> *existing = navItem.rightBarButtonItems;
    for (UIBarButtonItem *item in existing) {
        if (item.tag == kWAIProfilePhotoSaveBarItemTag) {
            NSMutableArray<UIBarButtonItem *> *trimmed = [existing mutableCopy];
            [trimmed removeObject:item];
            navItem.rightBarButtonItems = trimmed;
            return;
        }
    }
}

static BOOL waimmortal_hasNativeRightBarButtons(UINavigationItem *navItem) {
    if (!navItem) return NO;
    for (UIBarButtonItem *item in navItem.rightBarButtonItems) {
        if (item.tag != kWAIProfilePhotoSaveBarItemTag) return YES;
    }
    return NO;
}

static BOOL waimmortal_hasNativeToolbarActionItem(UIViewController *vc) {
    if (!vc) return NO;
    for (UIBarButtonItem *item in vc.toolbarItems) {
        if (item.tag == kWAIProfilePhotoSaveBarItemTag) continue;
        if (item.action != NULL || item.customView != nil) return YES;
        if (@available(iOS 14.0, *)) {
            if (item.menu != nil || item.primaryAction != nil) return YES;
        }
    }
    return NO;
}

static void waimmortal_updateProfilePhotoSaveButton(UIViewController *vc) {
    if (!vc || ![NSThread isMainThread]) return;
    UINavigationItem *navItem = vc.navigationItem;
    if (!navItem) return;

    if (![WAImmortalSettings sharedSettings].saveProfilePhoto) {
        waimmortal_removeFallbackProfilePhotoSaveButton(navItem);
        return;
    }

    // Never duplicate WhatsApp's native Share/Edit button on navbar, toolbar, or enclosing picture container.
    if (waimmortal_hasNativeRightBarButtons(navItem) || waimmortal_hasNativeToolbarActionItem(vc)) {
        waimmortal_removeFallbackProfilePhotoSaveButton(navItem);
        return;
    }
    UIViewController *parent = vc.parentViewController;
    if (parent && ![parent isKindOfClass:[UINavigationController class]] &&
        (waimmortal_hasNativeRightBarButtons(parent.navigationItem) || waimmortal_hasNativeToolbarActionItem(parent))) {
        waimmortal_removeFallbackProfilePhotoSaveButton(navItem);
        return;
    }

    if (!waimmortal_extractProfilePhotoMedia(vc, NULL, NULL)) {
        waimmortal_removeFallbackProfilePhotoSaveButton(navItem);
        return;
    }

    for (UIBarButtonItem *item in navItem.rightBarButtonItems) {
        if (item.tag == kWAIProfilePhotoSaveBarItemTag) return;
    }

    __weak UIViewController *weakVC = vc;
    UIAction *act = [UIAction actionWithTitle:WAI_LOC(@"Save", @"Kaydet")
                                        image:[UIImage systemImageNamed:@"square.and.arrow.down"]
                                   identifier:nil
                                      handler:^(__kindof UIAction * _Nonnull action) {
        waimmortal_saveProfilePhotoFromController(weakVC);
    }];
    UIBarButtonItem *saveItem = [[UIBarButtonItem alloc] initWithPrimaryAction:act];
    saveItem.tag = kWAIProfilePhotoSaveBarItemTag;
    saveItem.accessibilityLabel = WAI_LOC(@"Save Profile Photo", @"Profil Fotoğrafını Kaydet");
    navItem.rightBarButtonItem = saveItem;
}

static void waimmortal_installProfilePhotoABHooks(void) {
    Class abCls = NSClassFromString(@"WAABProperties");
    if (!abCls) return;
    NSArray<NSString *> *sels = @[
        @"prevent_profile_photo_screenshot",
        @"ios_prevent_contact_info_profile_photo_screenshot"
    ];
    for (NSString *selName in sels) {
        SEL sel = NSSelectorFromString(selName);
        Method m = waimmortal_resolveInstanceMethod(abCls, sel);
        if (!m || method_getNumberOfArguments(m) != 2) continue;
        char ret[16] = {0};
        method_getReturnType(m, ret, sizeof(ret));
        if (!waimmortal_isBoolEncoding(ret[0])) continue;
        IMP orig = method_getImplementation(m);
        IMP hook = imp_implementationWithBlock(^BOOL(id receiver) {
            if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return NO;
            return ((BOOL (*)(id, SEL))orig)(receiver, sel);
        });
        class_replaceMethod(abCls, sel, hook, method_getTypeEncoding(m));
    }
}

%hook WAGroupIconViewController

+ (id)controllerWithJID:(id)jid userContext:(id)ctx isProtected:(BOOL)isProtected showSharePictureButton:(BOOL)showShare prePopulateWithProfilePicture:(id)prePop {
    WAI_OBSERVE(WAGroupIconViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) {
        isProtected = NO;
        showShare = YES;
    }
    return %orig(jid, ctx, isProtected, showShare, prePop);
}

- (BOOL)isProtected {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return NO;
    return %orig;
}

- (void)setIsProtected:(BOOL)isProtected {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) {
        %orig(NO);
        return;
    }
    %orig(isProtected);
}

- (BOOL)showSharePictureButton {
    WAI_OBSERVE(WAGroupIconViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return YES;
    return %orig;
}

- (void)setShowSharePictureButton:(BOOL)showShare {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) {
        %orig(YES);
        return;
    }
    %orig(showShare);
}

- (void)addScreenshotProtectionIfNeeded {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig;
}

- (void)addScreenRecordingProtectionIfNeeded {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig;
}

- (BOOL)verifyScreenshotProtection {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return NO;
    return %orig;
}

- (void)userDidTakeScreenshot:(id)note {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig(note);
}

- (void)showScreenshotBlockedToast {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig;
}

- (void)updateControlsWithProfilePicture:(id)pic {
    %orig(pic);
    waimmortal_updateProfilePhotoSaveButton(self);
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateProfilePhotoSaveButton(self);
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    waimmortal_updateProfilePhotoSaveButton(self);
}

%end

%hook WAPictureContainerViewControllerV3

- (BOOL)showSharePictureButton {
    WAI_OBSERVE(WAPictureContainerViewControllerV3, _cmd);
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) {
        id picView = waimmortal_safeObjectProperty(self, @selector(profilePictureView));
        if (picView && [picView respondsToSelector:@selector(hasProfileImage)]) {
            if (!((BOOL (*)(id, SEL))objc_msgSend)(picView, @selector(hasProfileImage))) {
                return %orig;
            }
        }
        return YES;
    }
    return %orig;
}

- (void)installProfilePictureScreenshotProtectionIfNeeded {
    WAI_OBSERVE(WAPictureContainerViewControllerV3, _cmd);
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig;
}

- (void)profilePictureUserDidTakeScreenshot:(id)note {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return;
    %orig(note);
}

%end

%hook WAPictureContainerViewController

- (BOOL)showSharePictureButton {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return YES;
    return %orig;
}

%end

%hook _TtC21WAGroupAndContactInfo24CoverPhotoViewController

- (BOOL)isShareButtonVisible {
    WAI_OBSERVE(_TtC21WAGroupAndContactInfo24CoverPhotoViewController, _cmd);
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) return YES;
    return %orig;
}

- (void)setIsShareButtonVisible:(BOOL)visible {
    if ([WAImmortalSettings sharedSettings].saveProfilePhoto) {
        %orig(YES);
        return;
    }
    %orig(visible);
}

%end

// -------------------------------------------------------------
// 9. Root Expiry & Deprecation Alerts Suppression (shared in CoreHooks.x)
// -------------------------------------------------------------

// -------------------------------------------------------------
// 10. Chat Super-Powers: Unlimited Pins & Forward Limit Bypass
// -------------------------------------------------------------
%hook WAChatSession

- (BOOL)canPinLocally {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        return YES;
    }
    return %orig;
}

- (BOOL)canPin {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        return YES;
    }
    return %orig;
}

%end

%hook WAChatStorage

- (BOOL)canPinChatSession:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        return YES;
    }
    return %orig(arg1);
}

- (unsigned long long)pinnedChatSessionCount {
    WAI_OBSERVE(WAChatStorage, _cmd);
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        return 0;
    }
    return %orig;
}

- (int)setChatSession:(id)session pinned:(BOOL)pinned notifyWebClient:(BOOL)notify webClientPinDate:(id)date removingOldestPinnedChatIfNeeded:(BOOL)removeOldest {
    WAI_OBSERVE(WAChatStorage, _cmd);
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        removeOldest = NO;
    }
    return %orig(session, pinned, notify, date, removeOldest);
}

%end

%hook WAMutableChatSession

- (void)unpinOldPinsIfLimitExceededIn:(id)arg1 {
    WAI_OBSERVE(WAMutableChatSession, _cmd);
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        return;
    }
    %orig(arg1);
}

%end

%hook WAAppStateSyncService

- (int)setPinnedStateWithChatSession:(id)session pinned:(BOOL)pinned notifyWebClient:(BOOL)notify webClientPinDate:(id)date removeOldestPinnedChatIfNeeded:(BOOL)removeOldest {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        removeOldest = NO;
    }
    return %orig(session, pinned, notify, date, removeOldest);
}

%end

%hook WAPinChatDelegate

+ (int)setChatSession:(id)session pinned:(BOOL)pinned notifyWebClient:(BOOL)notify webClientPinDate:(id)date removingOldestPinnedChatIfNeeded:(BOOL)removeOldest chatStorage:(id)storage {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        removeOldest = NO;
    }
    return %orig(session, pinned, notify, date, removeOldest, storage);
}

+ (int)setChatSession:(id)session pinned:(BOOL)pinned notifyWebClient:(BOOL)notify webClientPinDate:(id)date removingOldestPinnedChatIfNeeded:(BOOL)removeOldest chatStorage:(id)storage onStateSaved:(id)onStateSaved {
    if ([WAImmortalSettings sharedSettings].unlimitedPinnedChats) {
        removeOldest = NO;
    }
    return %orig(session, pinned, notify, date, removeOldest, storage, onStateSaved);
}

%end

%hook WAMessagePresenterHelper

- (long long)forwardLimit {
    WAI_OBSERVE(WAMessagePresenterHelper, _cmd);
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return 999;
    }
    return %orig;
}

- (BOOL)areMessagesWithinForwardLimit:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return YES;
    }
    return %orig(arg1);
}

%end

%hook WAForwardPickerViewController

- (long long)forwardLimit {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return 999;
    }
    return %orig;
}

- (BOOL)areMessagesWithinForwardLimit:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return YES;
    }
    return %orig(arg1);
}

- (void)configureForFrequentlyForwardedFanoutLimited {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        if ([self respondsToSelector:@selector(configureForRaisedFanoutLimit:)]) {
            [self configureForRaisedFanoutLimit:999];
        }
        return;
    }
    %orig;
}

- (BOOL)reachedGroupForwardingLimit {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return NO;
    }
    return %orig;
}

- (BOOL)showForwardLimitStatusUpsellIfNeeded {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return NO;
    }
    return %orig;
}

%end

%hook WAForwardPickerViewControllerMain

- (void)configureForwardingLimitsForMessages:(id)messages allItemsAreMessages:(BOOL)allItemsAreMessages {
    %orig(messages, allItemsAreMessages);
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        if ([self respondsToSelector:@selector(configureForRaisedFanoutLimit:)]) {
            [(WAForwardPickerViewController *)self configureForRaisedFanoutLimit:999];
        }
    }
}

- (BOOL)forwardPickerDataSourceShouldProhibitFrequentlyForwardedMessage:(id)arg1 {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return NO;
    }
    return %orig(arg1);
}

- (void)configureForFrequentlyForwardedOnNextForward {
    if ([WAImmortalSettings sharedSettings].bypassForwardLimit) {
        return;
    }
    %orig;
}

%end

static UIViewController *waimmortal_getTopViewController(void) {
    UIWindow *window = waimmortal_activeKeyWindow();
    UIViewController *top = window.rootViewController;
    while (top.presentedViewController && !top.presentedViewController.isBeingDismissed) {
        top = top.presentedViewController;
    }
    return top;
}

// -------------------------------------------------------------
// Face ID / Touch ID Chat Lock (Lock All Chats)
// -------------------------------------------------------------
static const NSInteger kWAIChatLockOverlayTag = 888777;
static char kWAChatAuthGenKey;
static char kWAChatAuthSessionKey;
static char kWAChatAuthContextKey;
static char kWAChatHidAccessoryKey;
static char kWAChatSceneIdentifierKey;
// Chat approvals expire when the app backgrounds or Chat Lock is re-enabled.
static NSUInteger gWAIChatLockGeneration = 1;
static BOOL gWAIChatLockWasEnabled;
static NSHashTable<UIViewController *> *gWAIVisibleChatVCs = nil;
static NSHashTable<UIViewController *> *gWAITrackedChatVCs = nil;

static NSHashTable *waimmortal_visibleChatVCs(void) {
    if (!gWAIVisibleChatVCs) gWAIVisibleChatVCs = [NSHashTable weakObjectsHashTable];
    return gWAIVisibleChatVCs;
}

static NSHashTable *waimmortal_trackedChatVCs(void) {
    if (!gWAITrackedChatVCs) gWAITrackedChatVCs = [NSHashTable weakObjectsHashTable];
    return gWAITrackedChatVCs;
}

static BOOL waimmortal_chatNeedsUnlock(UIViewController *vc) {
    if (![WAImmortalSettings sharedSettings].lockAllChats) return NO;
    NSNumber *gen = objc_getAssociatedObject(vc, &kWAChatAuthGenKey);
    id approvedSession = objc_getAssociatedObject(vc, &kWAChatAuthSessionKey);
    return gen.unsignedIntegerValue != gWAIChatLockGeneration ||
           approvedSession != waimmortal_safeObjectProperty(vc, @selector(chatSession));
}

static void waimmortal_invalidateChatApproval(UIViewController *vc) {
    LAContext *context = objc_getAssociatedObject(vc, &kWAChatAuthContextKey);
    objc_setAssociatedObject(vc, &kWAChatAuthContextKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(vc, &kWAChatAuthGenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(vc, &kWAChatAuthSessionKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [context invalidate];
}

static BOOL waimmortal_chatHasLockOverlay(UIViewController *vc) {
    return [vc.viewIfLoaded viewWithTag:kWAIChatLockOverlayTag] != nil;
}

static void waimmortal_authenticateChat(UIViewController *vc);

@interface WAImmortalChatLockTapTarget : NSObject
@property (nonatomic, weak) UIViewController *chatVC;
- (void)handleTap:(UITapGestureRecognizer *)gr;
@end

@implementation WAImmortalChatLockTapTarget
- (void)handleTap:(UITapGestureRecognizer *)gr {
    UIViewController *vc = self.chatVC;
    if (vc) waimmortal_authenticateChat(vc);
}
@end

static char kWAChatLockTapTargetKey;
static char kWAChatDisabledNavBarKey;
static char kWANavBarLockHoldersKey;
static char kWAChatExtraOverlaysKey;

static BOOL waimmortal_isSettingsViewController(UIViewController *vc) {
    if (!vc) return NO;
    if ([vc isKindOfClass:[WAImmortalSettingsViewController class]]) return YES;
    if ([vc isKindOfClass:[UINavigationController class]]) {
        UIViewController *root = ((UINavigationController *)vc).viewControllers.firstObject;
        if ([root isKindOfClass:[WAImmortalSettingsViewController class]]) return YES;
    }
    return NO;
}

// Collect views pushed or presented above a chat so locking/backgrounding covers contact info and media galleries too.
static NSArray<UIView *> *waimmortal_extraLockHostsForChat(UIViewController *vc) {
    if (!vc) return @[];
    NSMutableArray<UIView *> *hosts = [NSMutableArray array];
    UINavigationController *nav = vc.navigationController;
    if (nav) {
        NSArray<UIViewController *> *stack = nav.viewControllers;
        NSUInteger idx = [stack indexOfObjectIdenticalTo:vc];
        if (idx != NSNotFound && idx + 1 < stack.count) {
            for (NSUInteger i = idx + 1; i < stack.count; i++) {
                UIView *pushedView = stack[i].viewIfLoaded;
                if (pushedView && pushedView.window) [hosts addObject:pushedView];
            }
            UIView *topView = nav.topViewController.viewIfLoaded;
            if (topView && ![hosts containsObject:topView] && nav.topViewController != vc) {
                [hosts addObject:topView];
            }
        }
        if (idx != NSNotFound) {
            UIViewController *presented = nav.presentedViewController;
            while (presented && !presented.isBeingDismissed) {
                if (waimmortal_isSettingsViewController(presented)) break;
                UIView *pv = presented.viewIfLoaded;
                if (pv && ![hosts containsObject:pv]) [hosts addObject:pv];
                presented = presented.presentedViewController;
            }
        }
    }
    UIViewController *presented = vc.presentedViewController;
    while (presented && !presented.isBeingDismissed) {
        if (waimmortal_isSettingsViewController(presented)) break;
        UIView *pv = presented.viewIfLoaded;
        if (pv && ![hosts containsObject:pv]) [hosts addObject:pv];
        presented = presented.presentedViewController;
    }
    return hosts;
}

static BOOL waimmortal_isChatActiveInHierarchy(UIViewController *vc, UIScene *scene) {
    if (!vc || vc.isBeingDismissed || vc.isMovingFromParentViewController) return NO;
    UIWindow *chatWindow = vc.viewIfLoaded.window;
    if (chatWindow && [waimmortal_visibleChatVCs() containsObject:vc]) {
        return !scene || chatWindow.windowScene == scene;
    }
    UINavigationController *nav = vc.navigationController;
    if (nav) {
        NSUInteger idx = [nav.viewControllers indexOfObjectIdenticalTo:vc];
        if (idx != NSNotFound && idx + 1 < nav.viewControllers.count) {
            UIWindow *navWin = nav.viewIfLoaded.window;
            if (navWin) return !scene || navWin.windowScene == scene;
        }
        if (idx != NSNotFound) {
            UIViewController *navPresented = nav.presentedViewController;
            if (navPresented && !navPresented.isBeingDismissed) {
                UIWindow *npWin = navPresented.viewIfLoaded.window;
                if (npWin) return !scene || npWin.windowScene == scene;
            }
        }
    }
    UIViewController *presented = vc.presentedViewController;
    if (presented && !presented.isBeingDismissed) {
        UIWindow *pWin = presented.viewIfLoaded.window;
        if (pWin) return !scene || pWin.windowScene == scene;
    }
    return NO;
}

static NSString *gWAICachedBiometryName = nil;

static NSString *waimmortal_cachedBiometryName(void) {
    if (!gWAICachedBiometryName) {
        gWAICachedBiometryName = waimmortal_biometryName();
    }
    return gWAICachedBiometryName;
}

static UIView *waimmortal_makeChatLockOverlayView(UIViewController *chatVC, CGRect bounds) {
    // Use a near-opaque dark backing beneath the blur so app-switcher snapshots never leak chat content
    // even when iOS skips rendering backdrop blur passes during snapshotting.
    UIView *overlay = [[UIView alloc] initWithFrame:bounds];
    overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    overlay.backgroundColor = [UIColor colorWithWhite:0.06 alpha:0.95];
    overlay.accessibilityViewIsModal = YES;
    overlay.tag = kWAIChatLockOverlayTag;

    UIVisualEffectView *blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleDark]];
    blurView.frame = overlay.bounds;
    blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [overlay addSubview:blurView];

    UIImageView *lockIcon = [[UIImageView alloc] initWithFrame:CGRectMake((blurView.bounds.size.width - 64) / 2, blurView.bounds.size.height / 2 - 60, 64, 64)];
    lockIcon.image = [UIImage systemImageNamed:@"lock.shield.fill"];
    lockIcon.tintColor = [UIColor systemGreenColor];
    lockIcon.contentMode = UIViewContentModeScaleAspectFit;
    lockIcon.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [blurView.contentView addSubview:lockIcon];

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(20, blurView.bounds.size.height / 2 + 16, blurView.bounds.size.width - 40, 48)];
    lbl.text = [NSString stringWithFormat:WAI_LOC(@"Chat Locked\nTap to unlock with %@", @"Sohbet Kilitli\n%@ ile açmak için dokunun"), waimmortal_cachedBiometryName()];
    lbl.numberOfLines = 2;
    lbl.textColor = [UIColor whiteColor];
    lbl.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    lbl.textAlignment = NSTextAlignmentCenter;
    lbl.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
    [blurView.contentView addSubview:lbl];

    WAImmortalChatLockTapTarget *target = [[WAImmortalChatLockTapTarget alloc] init];
    target.chatVC = chatVC;
    objc_setAssociatedObject(overlay, &kWAChatLockTapTargetKey, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [overlay addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:target action:@selector(handleTap:)]];
    return overlay;
}

@interface WAImmortalWeakNavBar : NSObject
@property (nonatomic, weak) UINavigationBar *navBar;
@end

@implementation WAImmortalWeakNavBar
@end

static void waimmortal_setChatNavBarDisabled(UIViewController *vc, BOOL disabled) {
    if (disabled) {
        UINavigationBar *navBar = vc.navigationController.navigationBar;
        if (!navBar) return;
        WAImmortalWeakNavBar *existingBox = objc_getAssociatedObject(vc, &kWAChatDisabledNavBarKey);
        if (existingBox && existingBox.navBar && existingBox.navBar != navBar) {
            waimmortal_setChatNavBarDisabled(vc, NO);
        }
        NSHashTable<UIViewController *> *holders = objc_getAssociatedObject(navBar, &kWANavBarLockHoldersKey);
        if (!holders) {
            holders = [NSHashTable weakObjectsHashTable];
            objc_setAssociatedObject(navBar, &kWANavBarLockHoldersKey, holders, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        if (holders.allObjects.count > 0 || navBar.userInteractionEnabled) {
            [holders addObject:vc];
            navBar.userInteractionEnabled = NO;
            WAImmortalWeakNavBar *box = [WAImmortalWeakNavBar new];
            box.navBar = navBar;
            objc_setAssociatedObject(vc, &kWAChatDisabledNavBarKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        WAImmortalWeakNavBar *box = objc_getAssociatedObject(vc, &kWAChatDisabledNavBarKey);
        if (!box) return;
        objc_setAssociatedObject(vc, &kWAChatDisabledNavBarKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        UINavigationBar *navBar = box.navBar ?: vc.navigationController.navigationBar;
        if (!navBar) return;
        NSHashTable<UIViewController *> *holders = objc_getAssociatedObject(navBar, &kWANavBarLockHoldersKey);
        [holders removeObject:vc];
        if (!holders || holders.allObjects.count == 0) {
            navBar.userInteractionEnabled = YES;
        }
    }
}

static void waimmortal_attachOverlayToHost(UIView *host, UIViewController *chatVC, NSHashTable<UIView *> *tracked) {
    if (!host) return;
    UIView *existing = [host viewWithTag:kWAIChatLockOverlayTag];
    if (existing) {
        existing.alpha = 1.0;
        [host bringSubviewToFront:existing];
        if (tracked) [tracked addObject:host];
        return;
    }
    UIView *overlay = waimmortal_makeChatLockOverlayView(chatVC, host.bounds);
    [host addSubview:overlay];
    if (tracked) [tracked addObject:host];
}

// The composer bar is the chat's inputAccessoryView, which lives in the keyboard window above our overlay.
static void waimmortal_setChatAccessoryHidden(UIViewController *vc, BOOL hidden) {
    if (!hidden && ![objc_getAssociatedObject(vc, &kWAChatHidAccessoryKey) boolValue]) {
        return;
    }
    UIView *acc = nil;
    @try { acc = vc.inputAccessoryView; } @catch (NSException *e) {}
    if (hidden) {
        if (acc && !acc.hidden) {
            acc.hidden = YES;
            objc_setAssociatedObject(vc, &kWAChatHidAccessoryKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
    } else {
        objc_setAssociatedObject(vc, &kWAChatHidAccessoryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        acc.hidden = NO;
    }
}

static void waimmortal_showChatLockOverlayWithMode(UIViewController *vc, BOOL transientCover) {
    UIView *root = vc.viewIfLoaded;
    if (!transientCover) {
        // Close the keyboard so typed drafts aren't visible while locked
        UIResponder *fr = waimmortal_currentFirstResponder();
        if (fr && fr != vc && [fr conformsToProtocol:@protocol(UITextInput)]) {
            [fr resignFirstResponder];
        }
        waimmortal_setChatNavBarDisabled(vc, YES);
    }
    waimmortal_setChatAccessoryHidden(vc, YES);

    if (root) {
        waimmortal_attachOverlayToHost(root, vc, nil);
    }

    NSArray<UIView *> *extras = waimmortal_extraLockHostsForChat(vc);
    if (extras.count > 0) {
        NSHashTable<UIView *> *tracked = objc_getAssociatedObject(vc, &kWAChatExtraOverlaysKey);
        if (!tracked) {
            tracked = [NSHashTable weakObjectsHashTable];
            objc_setAssociatedObject(vc, &kWAChatExtraOverlaysKey, tracked, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        for (UIView *host in extras) {
            waimmortal_attachOverlayToHost(host, vc, tracked);
        }
    }
}

static void waimmortal_showChatLockOverlay(UIViewController *vc) {
    waimmortal_showChatLockOverlayWithMode(vc, NO);
}

static void waimmortal_removeOverlayFromHost(UIView *host, BOOL animated) {
    UIView *v = [host viewWithTag:kWAIChatLockOverlayTag];
    if (!v) return;
    v.tag = 0;
    if (animated) {
        [UIView animateWithDuration:0.2 animations:^{ v.alpha = 0.0; } completion:^(BOOL finished) { [v removeFromSuperview]; }];
    } else {
        [v removeFromSuperview];
    }
}

static void waimmortal_removeChatLockOverlay(UIViewController *vc, BOOL animated) {
    BOOL hidAcc = [objc_getAssociatedObject(vc, &kWAChatHidAccessoryKey) boolValue];
    BOOL disabledNav = (objc_getAssociatedObject(vc, &kWAChatDisabledNavBarKey) != nil);
    NSHashTable<UIView *> *tracked = objc_getAssociatedObject(vc, &kWAChatExtraOverlaysKey);
    UIView *root = vc.viewIfLoaded;
    BOOL hasRootOverlay = (root && [root viewWithTag:kWAIChatLockOverlayTag] != nil);
    if (!hidAcc && !disabledNav && !tracked.count && !hasRootOverlay) {
        return;
    }
    if (hidAcc) waimmortal_setChatAccessoryHidden(vc, NO);
    if (disabledNav) waimmortal_setChatNavBarDisabled(vc, NO);
    if (hasRootOverlay) waimmortal_removeOverlayFromHost(root, animated);
    if (tracked) {
        for (UIView *host in tracked.allObjects) {
            waimmortal_removeOverlayFromHost(host, animated);
        }
        [tracked removeAllObjects];
    }
    for (UIView *host in waimmortal_extraLockHostsForChat(vc)) {
        waimmortal_removeOverlayFromHost(host, animated);
    }
}

static void waimmortal_leaveLockedChat(UIViewController *vc) {
    UINavigationController *nav = vc.navigationController;
    NSArray<UIViewController *> *stack = nav.viewControllers;
    NSUInteger idx = stack ? [stack indexOfObjectIdenticalTo:vc] : NSNotFound;
    BOOL canPop = (nav && idx != NSNotFound && idx > 0);
    BOOL canDismiss = (vc.presentingViewController != nil);
    if (!canPop && !canDismiss) {
        // e.g. iPad split-view root: keep the overlay and disabled nav bar up so the user can tap to retry.
        return;
    }
    [waimmortal_visibleChatVCs() removeObject:vc];
    waimmortal_setChatNavBarDisabled(vc, NO);
    if (canPop) {
        if (vc.presentedViewController && !vc.presentedViewController.isBeingDismissed) {
            [vc dismissViewControllerAnimated:NO completion:nil];
        }
        UIViewController *navPresented = nav.presentedViewController;
        if (navPresented && !navPresented.isBeingDismissed) {
            [nav dismissViewControllerAnimated:NO completion:nil];
        }
        [nav popToViewController:stack[idx - 1] animated:YES];
        return;
    }
    // Dismiss via presentingViewController so vc and any presented child dismiss in one transition.
    [vc.presentingViewController dismissViewControllerAnimated:YES completion:nil];
}

static void waimmortal_authenticateChat(UIViewController *vc) {
    if (!vc || vc.isBeingDismissed || vc.isMovingFromParentViewController) return;
    if (!waimmortal_chatNeedsUnlock(vc)) {
        waimmortal_removeChatLockOverlay(vc, NO);
        return;
    }
    waimmortal_showChatLockOverlay(vc);
    UIWindowScene *scene = vc.viewIfLoaded.window.windowScene ?:
                           vc.navigationController.viewIfLoaded.window.windowScene ?:
                           vc.presentedViewController.viewIfLoaded.window.windowScene;
    if (scene ? scene.activationState != UISceneActivationStateForegroundActive :
                [UIApplication sharedApplication].applicationState != UIApplicationStateActive) return;
    if (objc_getAssociatedObject(vc, &kWAChatAuthContextKey)) return;

    LAContext *context = [[LAContext alloc] init];
    context.localizedCancelTitle = WAI_LOC(@"Cancel", @"İptal");
    NSError *authError = nil;
    if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&authError]) {
        NSLog(@"[WAImmortal] Chat authentication unavailable: %@", authError);
        if (authError.code == LAErrorPasscodeNotSet) {
            waimmortal_showToastKind(WAI_LOC(@"Set a device passcode to unlock your chats", @"Sohbetlerinizi açmak için cihaz parolası ayarlayın"), WAIToastKindActionRequired);
            waimmortal_leaveLockedChat(vc);
        } else {
            waimmortal_showToastKind(WAI_LOC(@"Authentication unavailable", @"Kimlik doğrulama kullanılamıyor"), WAIToastKindError);
            waimmortal_leaveLockedChat(vc);
        }
        return;
    }

    objc_setAssociatedObject(vc, &kWAChatAuthContextKey, context, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    NSUInteger generationAtStart = gWAIChatLockGeneration;
    id sessionAtStart = waimmortal_safeObjectProperty(vc, @selector(chatSession));
    __weak UIViewController *weakVC = vc;
    __weak LAContext *weakContext = context;
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication
            localizedReason:WAI_LOC(@"Authenticate to unlock this chat", @"Bu sohbetin kilidini açmak için doğrulayın")
                      reply:^(BOOL success, NSError * _Nullable error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *strongVC = weakVC;
            LAContext *finishedContext = weakContext;
            if (!strongVC || !finishedContext ||
                objc_getAssociatedObject(strongVC, &kWAChatAuthContextKey) != finishedContext) return;
            objc_setAssociatedObject(strongVC, &kWAChatAuthContextKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            if (![WAImmortalSettings sharedSettings].lockAllChats) return;
            if (generationAtStart != gWAIChatLockGeneration ||
                sessionAtStart != waimmortal_safeObjectProperty(strongVC, @selector(chatSession))) {
                if (strongVC.viewIfLoaded.window) waimmortal_authenticateChat(strongVC);
                return;
            }
            if (success) {
                objc_setAssociatedObject(strongVC, &kWAChatAuthGenKey, @(gWAIChatLockGeneration), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                objc_setAssociatedObject(strongVC, &kWAChatAuthSessionKey, sessionAtStart, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                waimmortal_removeChatLockOverlay(strongVC, YES);
                if (strongVC.canBecomeFirstResponder && !strongVC.isFirstResponder && strongVC.viewIfLoaded.window) {
                    [strongVC becomeFirstResponder]; // bring the composer bar back
                }
                return;
            }
            switch (error.code) {
                case LAErrorUserCancel:
                case LAErrorAuthenticationFailed:
                case LAErrorUserFallback:
                    waimmortal_leaveLockedChat(strongVC);
                    break;
                default:
                    // System / app cancel (backgrounding, incoming call) or lockout: stay locked, tap to retry
                    break;
            }
        });
    }];
}

%hook WAChatViewController

- (void)setChatSession:(id)session {
    WAI_OBSERVE(WAChatViewController, _cmd);
    if (waimmortal_safeObjectProperty(self, @selector(chatSession)) == session) {
        %orig(session);
        return;
    }
    waimmortal_invalidateChatApproval(self);
    BOOL visibleAndLocked = (session != nil) && [WAImmortalSettings sharedSettings].lockAllChats &&
                            [waimmortal_visibleChatVCs() containsObject:self];
    if (visibleAndLocked) waimmortal_showChatLockOverlay(self);
    %orig(session);
    if (visibleAndLocked) {
        __weak UIViewController *weakSelf = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            UIViewController *controller = weakSelf;
            if (controller.viewIfLoaded.window && [waimmortal_visibleChatVCs() containsObject:controller]) {
                waimmortal_authenticateChat(controller);
            }
        });
    }
}

- (void)viewWillAppear:(BOOL)animated {
    %orig(animated);
    [waimmortal_visibleChatVCs() addObject:self];
    [waimmortal_trackedChatVCs() addObject:self];
    if (![WAImmortalSettings sharedSettings].lockAllChats) {
        waimmortal_removeChatLockOverlay(self, NO);
        return;
    }
    if (!waimmortal_chatNeedsUnlock(self)) return;
    waimmortal_showChatLockOverlay(self);
    __weak UIViewController *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        waimmortal_authenticateChat(weakSelf);
    });
}

- (void)viewDidAppear:(BOOL)animated {
    %orig(animated);
    NSString *sceneIdentifier = self.viewIfLoaded.window.windowScene.session.persistentIdentifier;
    objc_setAssociatedObject(self, &kWAChatSceneIdentifierKey, sceneIdentifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
}

- (void)viewDidDisappear:(BOOL)animated {
    %orig(animated);
    [waimmortal_visibleChatVCs() removeObject:self];
    if ([self isMovingFromParentViewController] || [self isBeingDismissed]) {
        waimmortal_invalidateChatApproval(self);
        waimmortal_removeChatLockOverlay(self, NO);
    }
}

- (UIView *)inputAccessoryView {
    UIView *acc = %orig;
    if (acc && !acc.hidden && waimmortal_chatHasLockOverlay(self)) {
        acc.hidden = YES;
        objc_setAssociatedObject(self, &kWAChatHidAccessoryKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    }
    return acc;
}

%end

static void waimmortal_chatLockDidEnterBackground(UIScene *scene) {
    if (![WAImmortalSettings sharedSettings].lockAllChats) return;
    NSString *sceneIdentifier = scene.session.persistentIdentifier;
    for (UIViewController *vc in waimmortal_trackedChatVCs().allObjects) {
        UIWindow *window = vc.viewIfLoaded.window ?: vc.navigationController.viewIfLoaded.window;
        if (scene) {
            NSString *chatSceneIdentifier = window ? window.windowScene.session.persistentIdentifier :
                                              objc_getAssociatedObject(vc, &kWAChatSceneIdentifierKey);
            if (chatSceneIdentifier != sceneIdentifier && ![chatSceneIdentifier isEqualToString:sceneIdentifier]) continue;
        }
        waimmortal_invalidateChatApproval(vc);
        if (waimmortal_isChatActiveInHierarchy(vc, scene)) {
            waimmortal_showChatLockOverlay(vc);
        }
    }
}

static void waimmortal_chatLockWillResignActive(UIScene *scene) {
    if (![WAImmortalSettings sharedSettings].lockAllChats) return;
    for (UIViewController *vc in waimmortal_trackedChatVCs().allObjects) {
        if (waimmortal_isChatActiveInHierarchy(vc, scene)) {
            // Cover visually for app-switcher previews without invalidating auth (Face ID also resigns active).
            waimmortal_showChatLockOverlayWithMode(vc, YES);
        }
    }
}

static void waimmortal_chatLockDidBecomeActive(UIScene *scene) {
    if (![WAImmortalSettings sharedSettings].lockAllChats) return;
    for (UIViewController *vc in waimmortal_trackedChatVCs().allObjects) {
        if (!waimmortal_isChatActiveInHierarchy(vc, scene)) continue;
        if (waimmortal_chatNeedsUnlock(vc)) {
            waimmortal_authenticateChat(vc);
        } else {
            waimmortal_removeChatLockOverlay(vc, NO);
        }
    }
}

static void waimmortal_chatLockSettingsChanged(void) {
    gWAICachedBiometryName = nil;
    BOOL enabled = [WAImmortalSettings sharedSettings].lockAllChats;
    if (enabled && !gWAIChatLockWasEnabled) gWAIChatLockGeneration++;
    gWAIChatLockWasEnabled = enabled;
    if (enabled) {
        for (UIViewController *vc in waimmortal_trackedChatVCs().allObjects) {
            if (waimmortal_isChatActiveInHierarchy(vc, nil) && waimmortal_chatNeedsUnlock(vc)) {
                waimmortal_showChatLockOverlay(vc);
            }
        }
        return;
    }
    for (UIViewController *vc in waimmortal_trackedChatVCs().allObjects) {
        waimmortal_invalidateChatApproval(vc);
        waimmortal_removeChatLockOverlay(vc, YES);
    }
}

// -------------------------------------------------------------
// 10b. Call Confirm / Call Guard
// -------------------------------------------------------------
// WhatsApp has several outgoing-call entry points that can call each other, sometimes across queues.
// After the user confirms, both synchronous nested calls and async queue-hopped follow-ups of the same
// call kind pass straight through for a brief grace window instead of asking twice.
static __thread int tWAICallBypassDepth = 0;
static os_unfair_lock gWAICallBypassLock = OS_UNFAIR_LOCK_INIT;
static uint64_t gWAICallBypassUntilNs = 0;
static uint32_t gWAICallBypassKind = 0;
static NSString *gWAICallBypassID = nil;
static NSString *gWAICallBypassTarget = nil;
static const uint64_t kWAICallBypassGraceNs = 1500000000ULL;
static __weak UIAlertController *gWAICallPrompt;
static atomic_bool gWAIAppIsActive;

static uint32_t waimmortal_callBypassKind(BOOL isVideo, BOOL isGroup) {
    return (isVideo ? 1U : 0U) | (isGroup ? 2U : 0U);
}

static NSString *waimmortal_callRandomIDString(id rawID) {
    if (!rawID || waimmortal_isProxyObject(rawID)) return nil;
    if ([rawID isKindOfClass:[NSString class]]) {
        return ((NSString *)rawID).length > 0 ? (NSString *)rawID : nil;
    }
    if ([rawID isKindOfClass:[NSUUID class]]) {
        return ((NSUUID *)rawID).UUIDString;
    }
    return nil;
}

static NSString *waimmortal_normalizeCallTarget(id groupJID, id recipients) {
    if (groupJID && !waimmortal_isProxyObject(groupJID)) {
        NSString *g = waimmortal_stringFromJID(groupJID);
        if (g.length > 0) return [@"g:" stringByAppendingString:g];
    }
    if (!recipients || waimmortal_isProxyObject(recipients)) return nil;
    if ([recipients isKindOfClass:[NSArray class]] ||
        [recipients isKindOfClass:[NSSet class]] ||
        [recipients isKindOfClass:[NSOrderedSet class]]) {
        NSMutableSet<NSString *> *uniq = [NSMutableSet set];
        for (id item in recipients) {
            NSString *s = waimmortal_stringFromJID(item);
            if (s.length > 0) [uniq addObject:s];
        }
        if (uniq.count == 0) return nil;
        NSArray<NSString *> *sorted = [uniq.allObjects sortedArrayUsingSelector:@selector(compare:)];
        return [@"p:" stringByAppendingString:[sorted componentsJoinedByString:@","]];
    }
    NSString *single = waimmortal_stringFromJID(recipients);
    return single.length > 0 ? [@"p:" stringByAppendingString:single] : nil;
}

static void waimmortal_armCallBypassWindow(BOOL isVideo, BOOL isGroup, NSString *callID, NSString *targetKey) {
    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    os_unfair_lock_lock(&gWAICallBypassLock);
    gWAICallBypassUntilNs = now + kWAICallBypassGraceNs;
    gWAICallBypassKind = waimmortal_callBypassKind(isVideo, isGroup);
    gWAICallBypassID = callID.length > 0 ? [callID copy] : nil;
    gWAICallBypassTarget = targetKey.length > 0 ? [targetKey copy] : nil;
    os_unfair_lock_unlock(&gWAICallBypassLock);
}

static void waimmortal_clearCallBypassWindow(void) {
    os_unfair_lock_lock(&gWAICallBypassLock);
    gWAICallBypassUntilNs = 0;
    gWAICallBypassKind = 0;
    gWAICallBypassID = nil;
    gWAICallBypassTarget = nil;
    os_unfair_lock_unlock(&gWAICallBypassLock);
}

static BOOL waimmortal_isInsideCallBypassWindow(BOOL isVideo, BOOL isGroup, NSString *callID, NSString *targetKey) {
    uint64_t now = clock_gettime_nsec_np(CLOCK_UPTIME_RAW);
    uint32_t kind = waimmortal_callBypassKind(isVideo, isGroup);
    BOOL active = NO;
    os_unfair_lock_lock(&gWAICallBypassLock);
    if (gWAICallBypassUntilNs != 0 && now < gWAICallBypassUntilNs && gWAICallBypassKind == kind) {
        BOOL hasCommonID = (callID.length > 0 && gWAICallBypassID.length > 0);
        BOOL hasCommonTarget = (targetKey.length > 0 && gWAICallBypassTarget.length > 0);
        if (hasCommonID || hasCommonTarget) {
            BOOL idOK = !hasCommonID || [callID isEqualToString:gWAICallBypassID];
            BOOL targetOK = !hasCommonTarget || [targetKey isEqualToString:gWAICallBypassTarget];
            active = (idOK && targetOK);
        }
    }
    os_unfair_lock_unlock(&gWAICallBypassLock);
    return active;
}

static void waimmortal_presentCallConfirmAlert(int remainingRetries, BOOL isVideo, BOOL isGroup, NSString *callIDCopy, NSString *targetKeyCopy, void (^proceedCopy)(void), void (^cancelCopy)(void)) {
    if (!atomic_load(&gWAIAppIsActive) || gWAICallPrompt) {
        if (cancelCopy) cancelCopy();
        return;
    }
    UIViewController *top = waimmortal_getTopViewController();
    if (!top || !top.viewIfLoaded.window) {
        waimmortal_showToastKind(WAI_LOC(@"Couldn't show call confirmation. Try again.", @"Arama onayı gösterilemedi. Tekrar deneyin."), WAIToastKindError);
        if (cancelCopy) cancelCopy();
        return;
    }
    if (top.isBeingDismissed || top.isBeingPresented || top.presentedViewController != nil) {
        if (remainingRetries > 0) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.15 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                waimmortal_presentCallConfirmAlert(remainingRetries - 1, isVideo, isGroup, callIDCopy, targetKeyCopy, proceedCopy, cancelCopy);
            });
            return;
        }
        waimmortal_showToastKind(WAI_LOC(@"Couldn't show call confirmation. Try again.", @"Arama onayı gösterilemedi. Tekrar deneyin."), WAIToastKindError);
        if (cancelCopy) cancelCopy();
        return;
    }
    NSString *title = isGroup
        ? (isVideo ? WAI_LOC(@"Confirm Group Video Call", @"Grup Görüntülü Aramasını Onayla") : WAI_LOC(@"Confirm Group Voice Call", @"Grup Sesli Aramasını Onayla"))
        : (isVideo ? WAI_LOC(@"Confirm Video Call", @"Görüntülü Aramayı Onayla") : WAI_LOC(@"Confirm Voice Call", @"Sesli Aramayı Onayla"));
    NSString *msg = isGroup
        ? (isVideo ? WAI_LOC(@"Are you sure you want to start a group video call?", @"Grup görüntülü araması başlatmak istediğinize emin misiniz?") : WAI_LOC(@"Are you sure you want to start a group voice call?", @"Grup sesli araması başlatmak istediğinize emin misiniz?"))
        : (isVideo ? WAI_LOC(@"Are you sure you want to start a video call?", @"Görüntülü arama başlatmak istediğinize emin misiniz?") : WAI_LOC(@"Are you sure you want to start a voice call?", @"Sesli arama başlatmak istediğinize emin misiniz?"));
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Call", @"Ara") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        gWAICallPrompt = nil;
        waimmortal_armCallBypassWindow(isVideo, isGroup, callIDCopy, targetKeyCopy);
        tWAICallBypassDepth++;
        @try { proceedCopy(); }
        @finally { tWAICallBypassDepth--; }
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Cancel", @"İptal") style:UIAlertActionStyleCancel handler:^(UIAlertAction *action) {
        gWAICallPrompt = nil;
        waimmortal_clearCallBypassWindow();
        if (cancelCopy) cancelCopy();
    }]];
    gWAICallPrompt = alert;
    [top presentViewController:alert animated:YES completion:nil];
}

static BOOL waimmortal_interceptOutgoingCall(BOOL isVideo, BOOL isGroup, NSString *callID, NSString *targetKey, void (^proceed)(void), void (^cancel)(void)) {
    if (![WAImmortalSettings sharedSettings].callConfirm) return NO;
    if (tWAICallBypassDepth > 0) return NO;
    if (waimmortal_isInsideCallBypassWindow(isVideo, isGroup, callID, targetKey)) return NO;
    // Calls started from CallKit / Siri / Recents while WhatsApp isn't in front were already chosen deliberately
    if (!atomic_load(&gWAIAppIsActive)) return NO;

    NSString *callIDCopy = [callID copy];
    NSString *targetKeyCopy = [targetKey copy];
    void (^proceedCopy)(void) = [proceed copy];
    void (^cancelCopy)(void) = [cancel copy];
    dispatch_async(dispatch_get_main_queue(), ^{
        waimmortal_presentCallConfirmAlert(4, isVideo, isGroup, callIDCopy, targetKeyCopy, proceedCopy, cancelCopy);
    });
    return YES;
}

static BOOL waimmortal_paramsIsVideo(id params) {
    if (!params) return NO;
    for (NSString *name in @[@"video", @"isVideo"]) {
        SEL selector = NSSelectorFromString(name);
        Method method = class_getInstanceMethod(object_getClass(params), selector);
        if (!method || method_getNumberOfArguments(method) != 2) continue;
        char type[8] = {0};
        method_getReturnType(method, type, sizeof(type));
        if (waimmortal_isBoolEncoding(type[0])) {
            return ((BOOL (*)(id, SEL))objc_msgSend)(params, selector);
        }
    }
    return NO;
}

static BOOL waimmortal_paramsIsGroup(id params) {
    if (waimmortal_safeObjectProperty(params, @selector(groupJID))) return YES;
    if (waimmortal_safeObjectProperty(params, @selector(oneOnOneCallTransferEntryPoint))) return NO;
    id peers = waimmortal_safeObjectProperty(params, @selector(peerJIDs));
    return ([peers isKindOfClass:[NSSet class]] || [peers isKindOfClass:[NSArray class]] ||
            [peers isKindOfClass:[NSOrderedSet class]]) && [peers count] > 1;
}

static void (^waimmortal_makeCallCancelBlock(id completion))(void) {
    if (!completion) return nil;
    Class blkCls = NSClassFromString(@"NSBlock");
    if (blkCls && ![completion isKindOfClass:blkCls]) return nil;
    id completionCopy = [completion copy];
    return [^{
        waimmortal_invokeCompletionBlock(completionCopy, NO);
    } copy];
}

%hook WACallManager

// Older WhatsApp builds
- (void)internalAttemptOutgoingVoiceCallWithJIDs:(id)contactJIDs callUISource:(int)arg2 withVideo:(BOOL)isVideo groupJID:(id)arg4 {
    void (^proceed)(void) = ^{
        %orig(contactJIDs, arg2, isVideo, arg4);
    };
    NSString *target = waimmortal_normalizeCallTarget(arg4, contactJIDs);
    if (waimmortal_interceptOutgoingCall(isVideo, arg4 != nil, nil, target, proceed, nil)) return;
    %orig(contactJIDs, arg2, isVideo, arg4);
}

- (void)attemptOutgoingVoiceCallWithParams:(id)params completion:(id)completion {
    WAI_OBSERVE(WACallManager, _cmd);
    void (^proceed)(void) = ^{
        %orig(params, completion);
    };
    void (^cancel)(void) = waimmortal_makeCallCancelBlock(completion);
    NSString *callID = waimmortal_callRandomIDString(waimmortal_safeObjectProperty(params, NSSelectorFromString(@"callRandomID")));
    id groupJID = waimmortal_safeObjectProperty(params, @selector(groupJID));
    id peers = waimmortal_safeObjectProperty(params, @selector(peerJIDs)) ?: waimmortal_safeObjectProperty(params, NSSelectorFromString(@"contactJIDs"));
    NSString *target = waimmortal_normalizeCallTarget(groupJID, peers);
    if (waimmortal_interceptOutgoingCall(waimmortal_paramsIsVideo(params), waimmortal_paramsIsGroup(params), callID, target, proceed, cancel)) return;
    %orig(params, completion);
}

// WhatsApp 26.x one-to-one entry points
- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct startCallTimestamp:(double)ts callRandomID:(id)rid nfmVoiceCallPayload:(id)nfm deeplinkVoiceCallPayload:(id)deeplink {
    void (^proceed)(void) = ^{
        %orig(to, src, video, from, acct, ts, rid, nfm, deeplink);
    };
    if (waimmortal_interceptOutgoingCall(video, NO, waimmortal_callRandomIDString(rid), waimmortal_normalizeCallTarget(nil, to), proceed, nil)) return;
    %orig(to, src, video, from, acct, ts, rid, nfm, deeplink);
}

- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct startCallTimestamp:(double)ts callRandomID:(id)rid nfmVoiceCallPayload:(id)nfm deeplinkVoiceCallPayload:(id)deeplink foaSourceSurface:(id)foa completion:(id)completion {
    void (^proceed)(void) = ^{
        %orig(to, src, video, from, acct, ts, rid, nfm, deeplink, foa, completion);
    };
    void (^cancel)(void) = waimmortal_makeCallCancelBlock(completion);
    if (waimmortal_interceptOutgoingCall(video, NO, waimmortal_callRandomIDString(rid), waimmortal_normalizeCallTarget(nil, to), proceed, cancel)) return;
    %orig(to, src, video, from, acct, ts, rid, nfm, deeplink, foa, completion);
}

- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct createdWithoutContactBookAccess:(BOOL)noAB startCallTimestamp:(double)ts {
    void (^proceed)(void) = ^{
        %orig(to, src, video, from, acct, noAB, ts);
    };
    if (waimmortal_interceptOutgoingCall(video, NO, nil, waimmortal_normalizeCallTarget(nil, to), proceed, nil)) return;
    %orig(to, src, video, from, acct, noAB, ts);
}

- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct createdWithoutContactBookAccess:(BOOL)noAB startCallTimestamp:(double)ts callRandomID:(id)rid sourceView:(id)sourceView completion:(id)completion {
    void (^proceed)(void) = ^{
        %orig(to, src, video, from, acct, noAB, ts, rid, sourceView, completion);
    };
    void (^cancel)(void) = waimmortal_makeCallCancelBlock(completion);
    if (waimmortal_interceptOutgoingCall(video, NO, waimmortal_callRandomIDString(rid), waimmortal_normalizeCallTarget(nil, to), proceed, cancel)) return;
    %orig(to, src, video, from, acct, noAB, ts, rid, sourceView, completion);
}

// Group call entry points
- (void)attemptOutgoingGroupCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video accountService:(id)acct startCallTimestamp:(double)ts {
    void (^proceed)(void) = ^{
        %orig(to, src, video, acct, ts);
    };
    if (waimmortal_interceptOutgoingCall(video, YES, nil, waimmortal_normalizeCallTarget(nil, to), proceed, nil)) return;
    %orig(to, src, video, acct, ts);
}

- (void)attemptOutgoingGroupCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video groupJID:(id)group accountService:(id)acct isVoiceChat:(BOOL)voiceChat isMuted:(BOOL)muted startCallTimestamp:(double)ts completionHandler:(id)completion {
    void (^proceed)(void) = ^{
        %orig(to, src, video, group, acct, voiceChat, muted, ts, completion);
    };
    void (^cancel)(void) = waimmortal_makeCallCancelBlock(completion);
    if (waimmortal_interceptOutgoingCall(video, YES, nil, waimmortal_normalizeCallTarget(group, to), proceed, cancel)) return;
    %orig(to, src, video, group, acct, voiceChat, muted, ts, completion);
}

- (void)attemptOutgoingGroupCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video groupJID:(id)group accountService:(id)acct createdWithoutContactBookAccess:(BOOL)noAB isVoiceChat:(BOOL)voiceChat isMuted:(BOOL)muted startCallTimestamp:(double)ts callRandomID:(id)rid completionHandler:(id)completion {
    void (^proceed)(void) = ^{
        %orig(to, src, video, group, acct, noAB, voiceChat, muted, ts, rid, completion);
    };
    void (^cancel)(void) = waimmortal_makeCallCancelBlock(completion);
    if (waimmortal_interceptOutgoingCall(video, YES, waimmortal_callRandomIDString(rid), waimmortal_normalizeCallTarget(group, to), proceed, cancel)) return;
    %orig(to, src, video, group, acct, noAB, voiceChat, muted, ts, rid, completion);
}

%end

// -------------------------------------------------------------
// 11. View-Once Count Type-Safe Hooks & Constructor (core runtime in WAVersionRuntime.h)
// -------------------------------------------------------------
static IMP _orig_WAMessage_viewOnceCount_obj = NULL;
static id _new_WAMessage_viewOnceCount_obj(id receiver, SEL _cmd) {
    id orig = _orig_WAMessage_viewOnceCount_obj ? ((id (*)(id, SEL))_orig_WAMessage_viewOnceCount_obj)(receiver, _cmd) : nil;
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(receiver) &&
        [orig respondsToSelector:@selector(integerValue)] &&
        [orig integerValue] > 0) {
        return @0;
    }
    return orig;
}

static IMP _orig_WAMessage_viewOnceCount_i32 = NULL;
static int _new_WAMessage_viewOnceCount_i32(id receiver, SEL _cmd) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(receiver)) return 0;
    return _orig_WAMessage_viewOnceCount_i32 ? ((int (*)(id, SEL))_orig_WAMessage_viewOnceCount_i32)(receiver, _cmd) : 0;
}

static IMP _orig_WAMessage_viewOnceCount_i64 = NULL;
static long long _new_WAMessage_viewOnceCount_i64(id receiver, SEL _cmd) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(receiver)) return 0;
    return _orig_WAMessage_viewOnceCount_i64 ? ((long long (*)(id, SEL))_orig_WAMessage_viewOnceCount_i64)(receiver, _cmd) : 0;
}

static IMP _orig_WAMessage_setViewOnceCount_obj = NULL;
static void _new_WAMessage_setViewOnceCount_obj(id receiver, SEL _cmd, id count) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(receiver)) return;
    if (_orig_WAMessage_setViewOnceCount_obj) {
        ((void (*)(id, SEL, id))_orig_WAMessage_setViewOnceCount_obj)(receiver, _cmd, count);
    }
}

static IMP _orig_WAMessage_setViewOnceCount_i32 = NULL;
static void _new_WAMessage_setViewOnceCount_i32(id receiver, SEL _cmd, int count) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(receiver)) return;
    if (_orig_WAMessage_setViewOnceCount_i32) {
        ((void (*)(id, SEL, int))_orig_WAMessage_setViewOnceCount_i32)(receiver, _cmd, count);
    }
}

static IMP _orig_WAMessage_setViewOnceCount_i64 = NULL;
static void _new_WAMessage_setViewOnceCount_i64(id receiver, SEL _cmd, long long count) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce && !waimmortal_isFromMeMessage(receiver)) return;
    if (_orig_WAMessage_setViewOnceCount_i64) {
        ((void (*)(id, SEL, long long))_orig_WAMessage_setViewOnceCount_i64)(receiver, _cmd, count);
    }
}

static BOOL waimmortal_is32BitOrSmallerScalarType(char c) {
    return c == 'c' || c == 'C' || c == 's' || c == 'S' || c == 'i' || c == 'I' || c == 'B';
}

static BOOL waimmortal_is64BitScalarType(char c) {
    return c == 'q' || c == 'Q' || c == 'l' || c == 'L';
}

static IMP _orig_WAMessage_isPastViewOnceWindow = NULL;
static BOOL _new_WAMessage_isPastViewOnceWindow(id receiver, SEL _cmd) {
    if ([WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(receiver) &&
        waimmortal_isRealViewOnce(receiver)) {
        return NO;
    }
    return _orig_WAMessage_isPastViewOnceWindow ? ((BOOL (*)(id, SEL))_orig_WAMessage_isPastViewOnceWindow)(receiver, _cmd) : NO;
}

static IMP _orig_WAMessage_setMessageStatus5 = NULL;
static void _new_WAMessage_setMessageStatus5(id receiver, SEL _cmd, int status, BOOL sideEffects, BOOL allowRegression, id timestamp, id serverErrorCode) {
    if ((status == 5 || status == 14) &&
        [WAImmortalSettings sharedSettings].antiViewOnce &&
        !waimmortal_isFromMeMessage(receiver) &&
        waimmortal_isRealViewOnce(receiver)) {
        return;
    }
    if (_orig_WAMessage_setMessageStatus5) {
        ((void (*)(id, SEL, int, BOOL, BOOL, id, id))_orig_WAMessage_setMessageStatus5)(receiver, _cmd, status, sideEffects, allowRegression, timestamp, serverErrorCode);
    }
}

// Hook viewOnceCount / setViewOnceCount: by actual runtime type encoding so builds with scalar
// counters never pass an integer through an ARC id-returning/accepting trampoline.
static void waimmortal_installViewOnceCountHooks(void) {
    Class cls = NSClassFromString(@"WAMessage");
    if (!cls) return;

    SEL pastWindowSel = NSSelectorFromString(@"isPastViewOnceWindow");
    Method pastWindowM = waimmortal_resolveInstanceMethod(cls, pastWindowSel);
    if (pastWindowM && method_getNumberOfArguments(pastWindowM) == 2) {
        char rt[16] = {0};
        method_getReturnType(pastWindowM, rt, sizeof(rt));
        if (rt[0] == 'B' || rt[0] == 'c') {
            MSHookMessageEx(cls, pastWindowSel, (IMP)&_new_WAMessage_isPastViewOnceWindow, &_orig_WAMessage_isPastViewOnceWindow);
        }
    }

    SEL status5Sel = NSSelectorFromString(@"setMessageStatus:allowExternalSideEffects:allowsSendingStatusRegression:receiptTimestamp:serverErrorCode:");
    Method status5M = waimmortal_resolveInstanceMethod(cls, status5Sel);
    if (status5M && method_getNumberOfArguments(status5M) == 7) {
        char rt[16] = {0}, a2[16] = {0}, a3[16] = {0}, a4[16] = {0}, a5[16] = {0}, a6[16] = {0};
        method_getReturnType(status5M, rt, sizeof(rt));
        method_getArgumentType(status5M, 2, a2, sizeof(a2));
        method_getArgumentType(status5M, 3, a3, sizeof(a3));
        method_getArgumentType(status5M, 4, a4, sizeof(a4));
        method_getArgumentType(status5M, 5, a5, sizeof(a5));
        method_getArgumentType(status5M, 6, a6, sizeof(a6));
        if (rt[0] == 'v' && a2[0] == 'i' && (a3[0] == 'B' || a3[0] == 'c') &&
            (a4[0] == 'B' || a4[0] == 'c') && a5[0] == '@' && a6[0] == '@') {
            MSHookMessageEx(cls, status5Sel, (IMP)&_new_WAMessage_setMessageStatus5, &_orig_WAMessage_setMessageStatus5);
        }
    }

    SEL getter = @selector(viewOnceCount);
    Method gm = waimmortal_resolveInstanceMethod(cls, getter);
    if (gm && method_getNumberOfArguments(gm) == 2) {
        char retType[16] = {0};
        method_getReturnType(gm, retType, sizeof(retType));
        if (retType[0] == '@') {
            MSHookMessageEx(cls, getter, (IMP)&_new_WAMessage_viewOnceCount_obj, &_orig_WAMessage_viewOnceCount_obj);
        } else if (waimmortal_is32BitOrSmallerScalarType(retType[0])) {
            MSHookMessageEx(cls, getter, (IMP)&_new_WAMessage_viewOnceCount_i32, &_orig_WAMessage_viewOnceCount_i32);
        } else if (waimmortal_is64BitScalarType(retType[0])) {
            MSHookMessageEx(cls, getter, (IMP)&_new_WAMessage_viewOnceCount_i64, &_orig_WAMessage_viewOnceCount_i64);
        }
    }

    SEL setter = @selector(setViewOnceCount:);
    Method sm = waimmortal_resolveInstanceMethod(cls, setter);
    if (sm && method_getNumberOfArguments(sm) == 3) {
        char retType[16] = {0}, argType[16] = {0};
        method_getReturnType(sm, retType, sizeof(retType));
        method_getArgumentType(sm, 2, argType, sizeof(argType));
        if (retType[0] == 'v') {
            if (argType[0] == '@') {
                MSHookMessageEx(cls, setter, (IMP)&_new_WAMessage_setViewOnceCount_obj, &_orig_WAMessage_setViewOnceCount_obj);
            } else if (waimmortal_is32BitOrSmallerScalarType(argType[0])) {
                MSHookMessageEx(cls, setter, (IMP)&_new_WAMessage_setViewOnceCount_i32, &_orig_WAMessage_setViewOnceCount_i32);
            } else if (waimmortal_is64BitScalarType(argType[0])) {
                MSHookMessageEx(cls, setter, (IMP)&_new_WAMessage_setViewOnceCount_i64, &_orig_WAMessage_setViewOnceCount_i64);
            }
        }
    }
}

static NSArray<NSString *> *gWAIMissingHooks = nil;
static NSArray<NSString *> *gWAIFoundHooks = nil;
static NSMutableSet<NSString *> *gWAIObservedHooks = nil;

void waimmortal_observeHook(const char *cls, SEL selector) {
    NSString *name = [NSString stringWithFormat:@"%s.%s", cls, sel_getName(selector)];
    @synchronized (gWAIObservedHooks) {
        [gWAIObservedHooks addObject:name];
    }
}

NSArray<NSString *> *waimmortal_unobservedHooks(void) {
    NSMutableArray *idle = [gWAIFoundHooks mutableCopy];
    @synchronized (gWAIObservedHooks) {
        [idle removeObjectsInArray:gWAIObservedHooks.allObjects];
    }
    return idle ?: @[];
}

NSArray<NSString *> *waimmortal_missingHooks(void) {
    return gWAIMissingHooks ?: @[];
}

NSUInteger waimmortal_checkedHooksCount(void) {
    return gWAIFoundHooks.count + gWAIMissingHooks.count;
}

static void waimmortal_logMissingHooks(void) {
    static const struct {
        const char *cls;
        const char *sel;
        BOOL isClassMethod;
    } kChecks[] = {
        {"WARootViewController", "isBuildExpired", NO},
        {"WhatsAppAppDelegate", "setBuildExpiredByServer", NO},
        {"WamEventDaily", "setIphone_jailbroken:", NO},
        {"WAPBClientPayload_UserAgent", "osVersion", NO},
        {"WAABProperties", "enable_calling_optic_camera_ios", NO},
        {"WAGraphQLHTTPUserAgent", "facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:", YES},
        {"WASettingsViewController", "viewDidLoad", NO},
        {"WAChatListViewController", "shouldShowArchivedChatsRow", NO},
        {"WAChatViewController", "setChatSession:", NO},
        {"UITabBarController", "wa_setViewControllers:selectedIndex:", NO},
        {"WAChatStorage", "revokeIncomingMessage:triggeredByMessageWithID:onDate:outOfOrder:revokedByAdminUserJID:deferAction:", NO},
        {"WAChatStorage", "deleteExpiredViewOnceContent:completion:", NO},
        {"WADecryptedMessagePayloadMessageProcessorRevoke", "shouldQuietlyIgnoreDisallowedRevokeMessageStanza:input:messageToRevoke:messageRevocationSignal:revokeTooOld:revokePayment:pollAddOptionRevoke:", NO},
        {"XMPPConnectionMain", "sendReadReceiptsForMessagesIfNeeded:", NO},
        {"XMPPConnectionMain", "sendReadReceiptsForMessagesIfNeeded:peripheralDeviceOrigin:", NO},
        {"XMPPConnectionMain", "sendViewReceiptsForMessagesIfNeeded:isStatusReceipt:", NO},
        {"XMPPConnectionMain", "sendPlayedReceiptsForMessages:", NO},
        {"XMPPPresenceControllerMain", "sendPresenceWithNickname:", NO},
        {"XMPPPresenceControllerMain", "reallySendPresenceWithNickname:presence:", NO},
        {"XMPPPresenceControllerMain", "reportChatState:forJID:needsChatStateUpdate:isMetaAIMentioned:mentionedAgentJID:", NO},
        {"WAChatManager", "changeOutgoingChatState:forChatJID:needsChatStateUpdate:isMetaAIMentioned:mentionedAgentJID:", NO},
        {"WAMessageSender", "sendMessage:", NO},
        {"WAMessage", "isViewOnce", NO},
        {"WAMessage", "isExpired", NO},
        {"WAMessage", "restoreStateFromViewOnceToEmphemeral", NO},
        {"WAMessage", "logMessageView", NO},
        {"WAMessage", "markMessageAsPlayedWithXMPPConnection:", NO},
        {"WAMessage", "setMessageStatus:allowExternalSideEffects:allowsSendingStatusRegression:receiptTimestamp:", NO},
        {"WAMessage", "saveMediaToCameraRoll", NO},
        {"WAMessage", "isEligibleForPlayedReceipts", NO},
        {"WAMessage", "needsSendPlayedReceipt", NO},
        {"WAViewOnceMessageViewController", "initWithMessage:dependencies:userContext:protectedViewController:", NO},
        {"_TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController", "viewDidAppear:", NO},
        {"WAGenericMediaBrowserViewController", "verifyScreenshotProtection", NO},
        {"WAMediaBrowserViewController", "restrictsMediaActions", NO},
        {"WAMediaBrowserViewController", "updateOverflowMenuItemsForMedia:", NO},
        {"WABlockScreenshotViewProvider", "isProtected", NO},
        {"WAStatusViewerViewController", "markCurrentStatusAsViewed", NO},
        {"WAStatusViewerSectionView", "headerViewMenuForMoreOptions:", NO},
        {"WDSMenuConfiguration", "deferredWithTitle:groups:", YES},
        {"WDSActionConfiguration", "actionWithTitle:callback:", YES},
        {"WACallManager", "attemptOutgoingVoiceCallWithParams:completion:", NO},
        {"WAMessagePresenterHelper", "forwardLimit", NO},
        {"WAMessageContainerView", "setCellData:bindingProps:alwaysHighlighted:highlightedWords:", NO},
        {"WAChatStorage", "pinnedChatSessionCount", NO},
        {"WAChatStorage", "setChatSession:pinned:notifyWebClient:webClientPinDate:removingOldestPinnedChatIfNeeded:", NO},
        {"WAMutableChatSession", "unpinOldPinsIfLimitExceededIn:", NO},
        {"WABannersManager", "eligibleBannerCell", NO},
        {"WAQuickPromotionsManager", "chooseBestPromotionForSurfaceID:triggerID:", NO},
        {"WAGroupIconViewController", "controllerWithJID:userContext:isProtected:showSharePictureButton:prePopulateWithProfilePicture:", YES},
        {"WAGroupIconViewController", "showSharePictureButton", NO},
        {"WAPictureContainerViewControllerV3", "showSharePictureButton", NO},
        {"WAPictureContainerViewControllerV3", "installProfilePictureScreenshotProtectionIfNeeded", NO},
        {"_TtC21WAGroupAndContactInfo24CoverPhotoViewController", "isShareButtonVisible", NO},
    };
    gWAIObservedHooks = [NSMutableSet set];
    NSMutableArray<NSString *> *found = [NSMutableArray array];
    NSMutableArray<NSString *> *missing = nil;
    for (size_t i = 0; i < sizeof(kChecks) / sizeof(kChecks[0]); i++) {
        if (gRealMajor >= 17 && !strcmp(kChecks[i].sel, "enable_calling_optic_camera_ios")) continue;
        Class cls = objc_getClass(kChecks[i].cls);
        SEL sel = sel_registerName(kChecks[i].sel);
        Method m = cls ? (kChecks[i].isClassMethod ? waimmortal_resolveClassMethod(cls, sel) : waimmortal_resolveInstanceMethod(cls, sel)) : NULL;
        if (m) {
            [found addObject:[NSString stringWithFormat:@"%s.%s", kChecks[i].cls, kChecks[i].sel]];
        } else {
            if (!missing) missing = [NSMutableArray array];
            [missing addObject:[NSString stringWithFormat:@"%s.%s%s", kChecks[i].cls, kChecks[i].isClassMethod ? "+" : "-", kChecks[i].sel]];
        }
    }
    gWAIFoundHooks = [found copy];
    gWAIMissingHooks = missing ? [missing copy] : @[];
    if (missing.count > 0) {
        NSLog(@"[WAImmortal] Missing hooks (%lu): %@", (unsigned long)missing.count, [missing componentsJoinedByString:@", "]);
    }
}

static BOOL waimmortal_anyOtherSceneActive(UIScene *excludedScene) {
    UIApplication *app = [UIApplication sharedApplication];
    for (UIScene *scene in app.connectedScenes) {
        if (scene == excludedScene) continue;
        if ([scene isKindOfClass:[UIWindowScene class]] &&
            scene.activationState == UISceneActivationStateForegroundActive) {
            return YES;
        }
    }
    return NO;
}

static atomic_bool gWAISawSceneLifecycle = false;

static BOOL waimmortal_usesSceneLifecycle(void) {
    if (atomic_load(&gWAISawSceneLifecycle)) return YES;
    if (@available(iOS 13.0, *)) {
        return [UIApplication sharedApplication].connectedScenes.count > 0;
    }
    return NO;
}

%ctor {
    @autoreleasepool {
        if (waimmortal_isAppExtensionProcess() || waimmortal_disabledAtLaunch()) {
            return;
        }
        NSLog(@"[WAImmortal] Initializing v%s suite with dual-layer spoofing...", WAIMMORTAL_VERSION);

        waimmortal_prepareCoreRuntime("WAImmortal");
        waimmortal_logMissingHooks();
        waimmortal_initCoreHooks();
        %init;
        waimmortal_installCoreRuntimeHooks("WAImmortal");
        waimmortal_installViewOnceCountHooks();
        waimmortal_installProfilePhotoABHooks();
        waimmortal_preloadRevokedStoreAsyncWithCompletion(kWAIRefreshTrackedCellsCompletion);

        NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
        NSOperationQueue *mainQueue = [NSOperationQueue mainQueue];
        gWAIChatLockWasEnabled = [WAImmortalSettings sharedSettings].lockAllChats;
        [nc addObserverForName:WAImmortalSettingsChangedNotification object:nil queue:mainQueue usingBlock:^(NSNotification * _Nonnull note) {
            NSString *changedKey = note.userInfo[WAImmortalSettingsChangedKeyUserInfoKey];
            BOOL all = (changedKey.length == 0);
            if (all || [changedKey isEqualToString:@"archivedChatsPosition"]) {
                for (UIViewController *vc in waimmortal_trackedChatListVCs().allObjects) {
                    if ([vc respondsToSelector:@selector(waimmortal_handleSettingsChanged:)]) {
                        [(id)vc waimmortal_handleSettingsChanged:note];
                    }
                }
            }
            if (all || [changedKey isEqualToString:@"hideChannelsTab"] || [changedKey isEqualToString:@"hideCommunitiesTab"]) {
                if (gActiveTabBarController) {
                    waimmortal_updateTabsForController(gActiveTabBarController);
                }
            }
            if (all || [changedKey isEqualToString:@"lockAllChats"]) {
                waimmortal_chatLockSettingsChanged();
            }
            if (all || [changedKey isEqualToString:@"antiRevoke"]) {
                waimmortal_refreshTrackedMessageCells();
            }
            if (all || [changedKey isEqualToString:@"hideMetaAIButton"]) {
                waimmortal_updateMetaAIVisibility();
            }
            if (all || [changedKey isEqualToString:@"hideOSUpdateBanner"]) {
                if ([WAImmortalSettings sharedSettings].hideOSUpdateBanner) {
                    for (UIViewController *vc in waimmortal_trackedChatListVCs().allObjects) {
                        if (vc.viewIfLoaded) {
                            waimmortal_scanAndHideOSUpdateBanner(vc.viewIfLoaded, 0);
                        }
                    }
                } else {
                    waimmortal_restoreAllCollapsedBannerViews();
                }
            }
            if ((all || [changedKey isEqualToString:@"manualBlueTicks"]) &&
                ![WAImmortalSettings sharedSettings].manualBlueTicks) {
                waimmortal_flushAllPendingReceipts();
            }
        }];
        [nc addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil queue:mainQueue usingBlock:^(NSNotification * _Nonnull note) {
            if (waimmortal_usesSceneLifecycle()) return;
            atomic_store(&gWAIAppIsActive, NO);
            waimmortal_clearCallBypassWindow();
            waimmortal_chatLockDidEnterBackground(nil);
            waimmortal_flushRevokedStoreIfNeeded();
        }];
        [nc addObserverForName:UIApplicationWillResignActiveNotification object:nil queue:mainQueue usingBlock:^(NSNotification * _Nonnull note) {
            if (waimmortal_usesSceneLifecycle()) return;
            atomic_store(&gWAIAppIsActive, NO);
            waimmortal_chatLockWillResignActive(nil);
        }];
        [nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:mainQueue usingBlock:^(NSNotification * _Nonnull note) {
            if (waimmortal_usesSceneLifecycle()) return;
            atomic_store(&gWAIAppIsActive, YES);
            gWAICachedBiometryName = nil;
            waimmortal_chatLockDidBecomeActive(nil);
        }];
        [nc addObserverForName:UIApplicationProtectedDataDidBecomeAvailable object:nil queue:mainQueue usingBlock:^(NSNotification * _Nonnull note) {
            waimmortal_reloadRevokedStoreAfterUnlockAsync(kWAIRefreshTrackedCellsCompletion);
            waimmortal_flushRevokedStoreIfNeeded();
        }];
        [nc addObserverForName:UISceneWillDeactivateNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
            atomic_store(&gWAISawSceneLifecycle, true);
            if (!waimmortal_anyOtherSceneActive(note.object)) atomic_store(&gWAIAppIsActive, NO);
            waimmortal_chatLockWillResignActive(note.object);
        }];
        [nc addObserverForName:UISceneDidEnterBackgroundNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
            atomic_store(&gWAISawSceneLifecycle, true);
            if (!waimmortal_anyOtherSceneActive(note.object)) {
                atomic_store(&gWAIAppIsActive, NO);
                waimmortal_clearCallBypassWindow();
            }
            waimmortal_chatLockDidEnterBackground(note.object);
            waimmortal_flushRevokedStoreIfNeeded();
        }];
        [nc addObserverForName:UISceneDidActivateNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
            atomic_store(&gWAISawSceneLifecycle, true);
            atomic_store(&gWAIAppIsActive, YES);
            gWAICachedBiometryName = nil;
            waimmortal_chatLockDidBecomeActive(note.object);
        }];
        [nc addObserverForName:UIKeyboardWillChangeFrameNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
            NSValue *frameVal = note.userInfo[UIKeyboardFrameEndUserInfoKey];
            UIWindow *window = waimmortal_activeKeyWindow();
            if (!frameVal || !window) { gWAIKeyboardBottomOverlap = 0.0; return; }
            CGRect endFrame = [window convertRect:frameVal.CGRectValue fromWindow:nil];
            CGRect overlap = CGRectIntersection(window.bounds, endFrame);
            gWAIKeyboardBottomOverlap = CGRectIsNull(overlap) ? 0.0 : overlap.size.height;
        }];
        [nc addObserverForName:UIKeyboardWillHideNotification object:nil queue:mainQueue usingBlock:^(NSNotification *note) {
            gWAIKeyboardBottomOverlap = 0.0;
        }];
        dispatch_async(dispatch_get_main_queue(), ^{
            atomic_store(&gWAIAppIsActive, [UIApplication sharedApplication].applicationState == UIApplicationStateActive);
        });
    }
}
