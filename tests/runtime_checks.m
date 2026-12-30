#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <Photos/Photos.h>
#import <CoreData/CoreData.h>
#import <objc/runtime.h>
#import <objc/message.h>
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <unistd.h>
#import "../WAImmortal/WAImmortalShared.h"

@interface WAPBClientPayload_UserAgent : NSObject
@property (nonatomic, copy) NSString *osVersion;
@property (nonatomic, copy) NSString *osBuildNumber;
@end
@implementation WAPBClientPayload_UserAgent {
    NSString *_dynOsVersion;
    NSString *_dynOsBuildNumber;
}
@dynamic osVersion, osBuildNumber;
static id watest_ua_getOsVersion(id self, SEL _cmd) { return ((WAPBClientPayload_UserAgent *)self)->_dynOsVersion; }
static void watest_ua_setOsVersion(id self, SEL _cmd, id v) { ((WAPBClientPayload_UserAgent *)self)->_dynOsVersion = [v copy]; }
static id watest_ua_getOsBuildNumber(id self, SEL _cmd) { return ((WAPBClientPayload_UserAgent *)self)->_dynOsBuildNumber; }
static void watest_ua_setOsBuildNumber(id self, SEL _cmd, id v) { ((WAPBClientPayload_UserAgent *)self)->_dynOsBuildNumber = [v copy]; }
+ (BOOL)resolveInstanceMethod:(SEL)sel {
    if (sel == @selector(osVersion)) {
        return class_addMethod(self, sel, (IMP)watest_ua_getOsVersion, "@@:");
    }
    if (sel == @selector(setOsVersion:)) {
        return class_addMethod(self, sel, (IMP)watest_ua_setOsVersion, "v@:@");
    }
    if (sel == @selector(osBuildNumber)) {
        return class_addMethod(self, sel, (IMP)watest_ua_getOsBuildNumber, "@@:");
    }
    if (sel == @selector(setOsBuildNumber:)) {
        return class_addMethod(self, sel, (IMP)watest_ua_setOsBuildNumber, "v@:@");
    }
    return [super resolveInstanceMethod:sel];
}
@end

@interface WhatsAppAppDelegate : NSObject
@property BOOL expiredByServer;
- (bool)isBuildExpired;
- (void)setBuildExpiredByServer;
@end
@implementation WhatsAppAppDelegate
- (bool)isBuildExpired { return self.expiredByServer; }
- (void)setBuildExpiredByServer { self.expiredByServer = YES; }
@end

@interface WamEventDaily : NSObject
@property double rawJailbroken;
@property (copy) NSString *rawBuild;
- (double)iphone_jailbroken;
- (void)setIphone_jailbroken:(double)jb;
- (NSString *)os_build_number;
- (void)setOs_build_number:(NSString *)build;
@end
@implementation WamEventDaily
- (double)iphone_jailbroken { return self.rawJailbroken; }
- (void)setIphone_jailbroken:(double)jb { self.rawJailbroken = jb; }
- (NSString *)os_build_number { return self.rawBuild; }
- (void)setOs_build_number:(NSString *)build { self.rawBuild = build; }
@end

@interface WDSBanner : UIView
@end
@implementation WDSBanner
@end

@interface WATestCameraBase : NSObject
- (BOOL)enable_calling_optic_camera_ios;
@end
@implementation WATestCameraBase
- (BOOL)enable_calling_optic_camera_ios { return YES; }
@end
@interface WAABProperties : WATestCameraBase
- (long long)ios_key_attestation_at_reg_rollout;
- (BOOL)ios_attestation_enabled;
- (BOOL)ban_appeals_app_attest_collection;
- (BOOL)ban_appeals_app_attest_collection_online;
- (BOOL)prevent_profile_photo_screenshot;
- (BOOL)ios_prevent_contact_info_profile_photo_screenshot;
@end
@implementation WAABProperties
- (long long)ios_key_attestation_at_reg_rollout { return 100; }
- (BOOL)ios_attestation_enabled { return YES; }
- (BOOL)ban_appeals_app_attest_collection { return YES; }
- (BOOL)ban_appeals_app_attest_collection_online { return YES; }
- (BOOL)prevent_profile_photo_screenshot { return YES; }
- (BOOL)ios_prevent_contact_info_profile_photo_screenshot { return YES; }
@end

@interface DCAppAttestService : NSObject
- (BOOL)isSupported;
@end
@implementation DCAppAttestService
- (BOOL)isSupported { return YES; }
@end

@interface _TtC13WAAttestation34RegistrationAttestationManagerImpl : NSObject
@property NSUInteger clearCacheCount;
@property BOOL prepared;
- (void)clearCache;
- (void)prepareWithCompletion:(void (^)(void))completion;
- (id)attestationPayloadForRegistrationFor:(id)endpoint;
- (id)assertionFor:(id)data path:(id)path;
@end
@implementation _TtC13WAAttestation34RegistrationAttestationManagerImpl
- (void)clearCache { self.clearCacheCount++; }
- (void)prepareWithCompletion:(void (^)(void))completion {
    self.prepared = YES;
    if (completion) completion();
}
- (id)attestationPayloadForRegistrationFor:(id)endpoint { return @"real-os-attestation"; }
- (id)assertionFor:(id)data path:(id)path { return @"real-os-assertion"; }
@end

// Non-NSObject root subclass (no +resolveInstanceMethod:, no -clearCache, and bare NSProxy
// throws if -respondsToSelector: is messaged instead of pure C class_respondsToSelector).
@interface WARegistrationAttestationManager : NSProxy
- (id)attestationPayloadForRegistrationFor:(id)endpoint;
@end
@implementation WARegistrationAttestationManager
- (id)attestationPayloadForRegistrationFor:(id)endpoint { return @"non-nsobject-attestation"; }
@end

@interface WAAttestationManager : NSObject
@property NSUInteger clearCount;
@property BOOL observed;
- (void)clear;
- (void)observeConnectionStateChanges;
@end
@implementation WAAttestationManager
- (void)clear { self.clearCount++; }
- (void)observeConnectionStateChanges { self.observed = YES; }
@end

@interface WAFOASessionStatelessAdapterImpl : NSObject
- (NSString *)httpLoggedOutUserAgent;
- (NSString *)httpUserAgentForABProperties:(id)abProps;
@end
@implementation WAFOASessionStatelessAdapterImpl
- (NSString *)httpLoggedOutUserAgent {
    NSString *ver = UIDevice.currentDevice.systemVersion;
    return [NSString stringWithFormat:@"WhatsApp/26.47.74 SMB iOS/%@ Device/iPhone_13_Pro [FBAN/WhatsAppSMBIPhone;FBSV/%@;FBDV/iPhone14,2]", ver, ver];
}
- (NSString *)httpUserAgentForABProperties:(id)abProps {
    NSOperatingSystemVersion os = NSProcessInfo.processInfo.operatingSystemVersion;
    return [NSString stringWithFormat:@"[FBAN/WhatsAppIPhone;FBSN/iOS;FBSV/%ld.%ld]", (long)os.majorVersion, (long)os.minorVersion];
}
@end

@interface WAGraphQLHelpers : NSObject
+ (NSString *)facebookStyleUserAgent:(id)abProps;
+ (NSString *)facebookStyleUserAgentWithUnprocessedLanguage:(id)abProps;
@end
@implementation WAGraphQLHelpers
+ (NSString *)facebookStyleUserAgent:(id)abProps {
    return [NSString stringWithFormat:@"[FBAN/WhatsAppIPhone;FBSV/%@;FBOP/5]", UIDevice.currentDevice.systemVersion];
}
+ (NSString *)facebookStyleUserAgentWithUnprocessedLanguage:(id)abProps {
    return [self facebookStyleUserAgent:abProps];
}
@end

@interface WAGraphQLHTTPUserAgent : NSObject
+ (NSString *)facebookStyleUserAgentWithAbProperties:(id)abProps;
+ (NSString *)facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:(id)abProps;
@end
@implementation WAGraphQLHTTPUserAgent
+ (NSString *)facebookStyleUserAgentWithAbProperties:(id)abProps {
    return [NSString stringWithFormat:@"WhatsApp/26.47.74 iOS/%@ Device/iPhone [FBAN/WhatsAppIPhone;FBSV/%@]",
            UIDevice.currentDevice.systemVersion, UIDevice.currentDevice.systemVersion];
}
+ (NSString *)facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:(id)abProps {
    return [self facebookStyleUserAgentWithAbProperties:abProps];
}
@end

@interface _TtC14WARegistration24WARegistrationURLBuilder : NSObject
@property BOOL recordedJailbroken;
- (id)verificationCodeRequestURLWithBaseURL:(id)baseURL method:(id)method jailbroken:(BOOL)jb context:(id)ctx oldPhoneNumber:(id)oldPN silentPushNotifRegCode:(id)silent iosDeviceRegistrationUUID:(id)uuid recaptchaPayload:(id)recaptcha passkeyCredToken:(id)passkey entrypoint:(id)ep simStatus:(id)sim;
@end
@implementation _TtC14WARegistration24WARegistrationURLBuilder
- (id)verificationCodeRequestURLWithBaseURL:(id)baseURL method:(id)method jailbroken:(BOOL)jb context:(id)ctx oldPhoneNumber:(id)oldPN silentPushNotifRegCode:(id)silent iosDeviceRegistrationUUID:(id)uuid recaptchaPayload:(id)recaptcha passkeyCredToken:(id)passkey entrypoint:(id)ep simStatus:(id)sim {
    self.recordedJailbroken = jb;
    return jb ? @"jailbroken=1" : @"clean";
}
@end

@interface WALogUploaderContextDependencies : NSObject
- (BOOL)isDeviceJailbroken;
@end
@implementation WALogUploaderContextDependencies
- (BOOL)isDeviceJailbroken { return YES; }
@end

@interface WASafeModeLogUploaderDependencies : NSObject
@property (nonatomic, getter=isDeviceJailbroken) BOOL deviceJailbroken;
- (instancetype)initWithPreferences:(id)prefs currentProcessPreferences:(id)curPrefs notificationCenter:(id)nc userLibraryDirectoryURL:(id)url primaryAccount:(BOOL)primary multiAccountEnabled:(BOOL)multi deviceJailbroken:(BOOL)jb;
@end
@implementation WASafeModeLogUploaderDependencies
- (instancetype)initWithPreferences:(id)prefs currentProcessPreferences:(id)curPrefs notificationCenter:(id)nc userLibraryDirectoryURL:(id)url primaryAccount:(BOOL)primary multiAccountEnabled:(BOOL)multi deviceJailbroken:(BOOL)jb {
    if ((self = [super init])) {
        _deviceJailbroken = jb;
    }
    return self;
}
@end

@interface METATerminationReporterTerminationReportMetricData : NSObject
@property (copy) NSString *osVersion;
@property (copy) NSString *nextOSVersion;
@end
@implementation METATerminationReporterTerminationReportMetricData
@end

#define CHECK(condition) do { if (!(condition)) { fprintf(stderr, "Failed at line %d: %s\n", __LINE__, #condition); return 1; } } while (0)

@interface WATestStatus : NSObject
@property NSUInteger reads;
@property (copy) NSString *path;
@end
@implementation WATestStatus
- (NSString *)mediaPath { self.reads++; return self.path; }
@end

@interface WATestActionSheet : NSObject
@property (copy) void (^action)(id);
@end
@implementation WATestActionSheet
- (void)addButtonWithTitle:(id)title image:(id)image useBoldText:(BOOL)bold handler:(void (^)(id))action {
    self.action = action;
}
@end

@interface WAStatusViewerViewController : UIViewController
@property (strong) id selectedStatus;
@property (strong) id fallbackStatus;
@property NSUInteger statusReads;
@property BOOL openingStatus;
- (id)currentStatusItem;
- (id)displayedStatus;
- (void)addButtonsToActionSheet:(id)sheet forIncomingStatusMessage:(id)message;
@end
@implementation WAStatusViewerViewController
- (id)currentStatusItem {
    self.statusReads++;
    if (self.openingStatus) [NSException raise:NSInternalInconsistencyException format:@"Status selection is still loading"];
    return self.selectedStatus;
}
- (id)displayedStatus { self.statusReads++; return self.fallbackStatus; }
- (void)addButtonsToActionSheet:(id)sheet forIncomingStatusMessage:(id)message {}
@end

@interface WAStatusViewerSectionView : UIView
@property (weak) id delegate;
@property (copy) id (^menuBuilder)(void);
- (UIMenu *)headerViewMenuForMoreOptions:(id)menu;
@end
@implementation WAStatusViewerSectionView
- (UIMenu *)headerViewMenuForMoreOptions:(id)menu {
    return self.menuBuilder ? self.menuBuilder() : menu;
}
@end

@interface WATestPhotoLibrary : NSObject
@property NSUInteger saves;
@end
@implementation WATestPhotoLibrary
- (void)performChanges:(void (^)(void))changes completionHandler:(void (^)(BOOL, NSError *))completion {
    self.saves++;
}
@end

@interface WATestModalPresenter : UIViewController
@property NSUInteger dismissCalls;
@end
@implementation WATestModalPresenter
- (void)dismissViewControllerAnimated:(BOOL)flag completion:(void (^)(void))completion {
    self.dismissCalls++;
    if (completion) completion();
}
@end

@interface WAChatViewController : UIViewController
@property (strong) id chatSession;
@property (strong) UIView *mockAccessory;
@property BOOL mockMovingFromParent;
@property (weak) UIViewController *mockPresentingVC;
@property (strong) UIViewController *mockPresentedVC;
@property NSUInteger dismissCalls;
@end
@implementation WAChatViewController
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; }
- (void)viewDidDisappear:(BOOL)animated { [super viewDidDisappear:animated]; }
- (BOOL)isMovingFromParentViewController { return self.mockMovingFromParent || [super isMovingFromParentViewController]; }
- (UIView *)inputAccessoryView { return self.mockAccessory; }
- (UIViewController *)presentingViewController { return self.mockPresentingVC ?: [super presentingViewController]; }
- (UIViewController *)presentedViewController { return self.mockPresentedVC ?: [super presentedViewController]; }
- (void)dismissViewControllerAnimated:(BOOL)flag completion:(void (^)(void))completion {
    self.dismissCalls++;
    if (completion) completion();
}
@end

@interface WACallManager : NSObject
@property NSUInteger starts;
- (void)attemptOutgoingVoiceCallWithParams:(id)params completion:(id)completion;
- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct createdWithoutContactBookAccess:(BOOL)noAB startCallTimestamp:(double)ts callRandomID:(id)rid sourceView:(id)sourceView completion:(id)completion;
- (void)attemptOutgoingGroupCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video groupJID:(id)group accountService:(id)acct isVoiceChat:(BOOL)voiceChat isMuted:(BOOL)muted startCallTimestamp:(double)ts completionHandler:(id)completion;
@end
@implementation WACallManager
- (void)attemptOutgoingVoiceCallWithParams:(id)params completion:(id)completion {
    self.starts++;
    if (completion) ((void (^)(BOOL))completion)(YES);
}
- (void)attemptOutgoingCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video from:(id)from accountService:(id)acct createdWithoutContactBookAccess:(BOOL)noAB startCallTimestamp:(double)ts callRandomID:(id)rid sourceView:(id)sourceView completion:(id)completion {
    self.starts++;
    if (completion) ((void (^)(BOOL))completion)(YES);
}
- (void)attemptOutgoingGroupCallTo:(id)to callUISource:(int)src withVideo:(BOOL)video groupJID:(id)group accountService:(id)acct isVoiceChat:(BOOL)voiceChat isMuted:(BOOL)muted startCallTimestamp:(double)ts completionHandler:(id)completion {
    self.starts++;
    if (completion) ((void (^)(BOOL))completion)(YES);
}
@end

@interface WATestCallParams : NSObject
@property BOOL video;
@property (strong) id groupJID;
@property (strong) id peerJIDs;
@property (copy) NSString *callRandomID;
@end
@implementation WATestCallParams
@end

@interface WATestDismissingVC : UIViewController
@end
@implementation WATestDismissingVC
- (BOOL)isBeingDismissed { return YES; }
@end

@interface WATestCallPresenter : UIViewController
@property (strong) UIAlertController *prompt;
@property (strong) UIViewController *mockDismissingPresented;
@end
@implementation WATestCallPresenter
- (UIViewController *)presentedViewController {
    return self.mockDismissingPresented ?: [super presentedViewController];
}
- (void)presentViewController:(UIViewController *)vc animated:(BOOL)animated completion:(void (^)(void))completion {
    self.prompt = (UIAlertController *)vc;
}
@end

@interface WATestLegacyApplication : NSObject
@property (nonatomic, strong) UIWindow *keyWindow;
@property (copy) dispatch_block_t restoreApplication;
@end
@implementation WATestLegacyApplication {
    UIWindow *_keyWindow;
}
@synthesize keyWindow = _keyWindow;
+ (NSString *)_defaultContentSizeCategory { return UIContentSizeCategoryLarge; }
- (NSSet *)connectedScenes { return [NSSet set]; }
- (void)beginIgnoringInteractionEvents {}
- (void)endIgnoringInteractionEvents {}
- (UIWindow *)keyWindow {
    if (self.restoreApplication) self.restoreApplication();
    return _keyWindow;
}
@end

@interface WATestReceiptMessage : NSManagedObject
@property (strong) NSString *chatJID;
@end
@implementation WATestReceiptMessage
@dynamic chatJID;
@end

@interface XMPPConnectionMain : NSObject
@property (strong) id userContext;
@property BOOL loggedIn;
@property (strong) NSArray<NSManagedObjectID *> *submitted;
@property (strong) NSArray *sentViewReceipts;
@property NSUInteger sentPlayedCount;
- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages;
- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages peripheralDeviceOrigin:(id)origin;
- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages;
- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages isStatusReceipt:(BOOL)isStatus;
- (void)sendPlayedReceiptsForMessages:(NSArray *)messages;
@end
@implementation XMPPConnectionMain
- (BOOL)isUserLoggedInWithLogName:(NSString *)name { return self.loggedIn; }
- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages {
    [self sendReadReceiptsForMessagesIfNeeded:messages peripheralDeviceOrigin:nil];
}
- (void)sendReadReceiptsForMessagesIfNeeded:(NSArray *)messages peripheralDeviceOrigin:(id)origin {
    if (self.loggedIn) self.submitted = [(self.submitted ?: @[]) arrayByAddingObjectsFromArray:[messages valueForKey:@"objectID"]];
}
- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages {
    self.sentViewReceipts = [(self.sentViewReceipts ?: @[]) arrayByAddingObjectsFromArray:messages];
}
- (void)sendViewReceiptsForMessagesIfNeeded:(NSArray *)messages isStatusReceipt:(BOOL)isStatus {
    self.sentViewReceipts = [(self.sentViewReceipts ?: @[]) arrayByAddingObjectsFromArray:messages];
}
- (void)sendPlayedReceiptsForMessages:(NSArray *)messages {
    self.sentPlayedCount += messages.count;
}
@end

@interface XMPPPresenceControllerMain : NSObject
@property NSUInteger presenceCalls;
@property NSUInteger chatStateCalls;
- (void)sendPresence;
- (void)sendPresenceWithNickname:(id)nick;
- (void)reallySendPresenceWithNickname:(id)nick presence:(unsigned long long)presence;
- (void)reportChatState:(unsigned long long)state forJID:(id)jid needsChatStateUpdate:(BOOL)upd isMetaAIMentioned:(BOOL)ai mentionedAgentJID:(id)agent;
@end
@implementation XMPPPresenceControllerMain
- (void)sendPresence { self.presenceCalls++; }
- (void)sendPresenceWithNickname:(id)nick { self.presenceCalls++; }
- (void)reallySendPresenceWithNickname:(id)nick presence:(unsigned long long)presence { self.presenceCalls++; }
- (void)reportChatState:(unsigned long long)state forJID:(id)jid needsChatStateUpdate:(BOOL)upd isMetaAIMentioned:(BOOL)ai mentionedAgentJID:(id)agent { self.chatStateCalls++; }
@end

@interface WAChatManager : NSObject
@property NSUInteger chatStateCalls;
- (void)changeOutgoingChatState:(unsigned long long)state forChatJID:(id)jid needsChatStateUpdate:(BOOL)upd isMetaAIMentioned:(BOOL)ai mentionedAgentJID:(id)agent;
@end
@implementation WAChatManager
- (void)changeOutgoingChatState:(unsigned long long)state forChatJID:(id)jid needsChatStateUpdate:(BOOL)upd isMetaAIMentioned:(BOOL)ai mentionedAgentJID:(id)agent {
    self.chatStateCalls++;
}
@end

@interface WAMessageSender : NSObject
@property (strong) id userContext;
- (void)sendMessage:(id)message;
@end
@implementation WAMessageSender
- (void)sendMessage:(id)message {}
@end

@interface WAMessage : NSObject
@property (copy) NSString *text;
@property (copy) NSString *stanzaID;
@property (copy) NSString *uniqueKey;
@property (copy) NSString *chatJID;
@property BOOL isFromMe;
@property BOOL realViewOnce;
@property BOOL opened;
@property BOOL expired;
@property BOOL restoredToEphemeral;
@property NSUInteger expirations;
@property NSUInteger loggedViews;
@property NSUInteger playedMarks;
@property int lastMessageStatus;
@property (strong) id viewOnceCount;
@property (strong) id mediaItem;
@property (copy) NSString *mediaPath;
- (BOOL)isViewOnce;
- (BOOL)isMessageViewOnce;
- (BOOL)canOpenViewOnceMessages;
- (BOOL)shouldExpireViewOnceContent;
- (BOOL)isViewOnceOpened;
- (BOOL)isViewOnceExpired;
- (BOOL)isExpired;
- (BOOL)isPastViewOnceWindow;
- (void)setViewOnceOpened:(BOOL)opened;
- (void)markViewOnceMessageExpiredIfPossible;
- (void)setViewOnceDefaultExpiration;
- (void)setViewOnceMessageExpirationDate:(id)date postUpdateNotification:(BOOL)notify;
- (void)restoreStateFromViewOnceToEmphemeral;
- (void)logMessageView;
- (void)markMessageAsPlayedWithXMPPConnection:(id)connection;
- (void)setMessageStatus:(int)status allowExternalSideEffects:(BOOL)sideEffects allowsSendingStatusRegression:(BOOL)allowRegression receiptTimestamp:(id)timestamp;
- (BOOL)canSaveMedia;
- (BOOL)canForwardMedia;
- (id)saveableMediaItem;
- (BOOL)isEligibleForPlayedReceipts;
- (BOOL)needsSendPlayedReceipt;
@end
@implementation WAMessage
- (BOOL)isViewOnce { return self.realViewOnce; }
- (BOOL)isMessageViewOnce { return self.realViewOnce; }
- (BOOL)canOpenViewOnceMessages { return NO; }
- (BOOL)shouldExpireViewOnceContent { return YES; }
- (BOOL)isViewOnceOpened { return self.opened; }
- (BOOL)isViewOnceExpired { return self.expired; }
- (BOOL)isExpired { return self.expired; }
- (BOOL)isPastViewOnceWindow { return self.expired; }
- (void)setViewOnceOpened:(BOOL)opened { self.opened = opened; }
- (void)markViewOnceMessageExpiredIfPossible { self.expired = YES; }
- (void)setViewOnceDefaultExpiration { self.expirations++; }
- (void)setViewOnceMessageExpirationDate:(id)date postUpdateNotification:(BOOL)notify { self.expirations++; }
- (void)restoreStateFromViewOnceToEmphemeral { self.restoredToEphemeral = YES; }
- (void)logMessageView { self.loggedViews++; }
- (void)markMessageAsPlayedWithXMPPConnection:(id)connection { (void)connection; self.playedMarks++; }
- (void)setMessageStatus:(int)status allowExternalSideEffects:(BOOL)sideEffects allowsSendingStatusRegression:(BOOL)allowRegression receiptTimestamp:(id)timestamp {
    (void)sideEffects; (void)allowRegression; (void)timestamp;
    self.lastMessageStatus = status;
}
- (BOOL)canSaveMedia { return NO; }
- (BOOL)canForwardMedia { return NO; }
- (id)saveableMediaItem { return [self isViewOnce] ? nil : self.mediaItem; }
- (BOOL)isEligibleForPlayedReceipts { return YES; }
- (BOOL)needsSendPlayedReceipt { return YES; }
@end

@interface WABlockScreenshotViewProvider : NSObject
@property BOOL isProtected;
- (id)initWithIsProtected:(BOOL)isProtected;
@end
@implementation WABlockScreenshotViewProvider
- (id)initWithIsProtected:(BOOL)isProtected {
    if ((self = [super init])) _isProtected = isProtected;
    return self;
}
@end

@interface WAViewOnceMessageViewController : UIViewController
- (id)initWithMessage:(id)message dependencies:(id)deps userContext:(id)ctx protectedViewController:(id)pvc;
@end
@implementation WAViewOnceMessageViewController
- (id)initWithMessage:(id)message dependencies:(id)deps userContext:(id)ctx protectedViewController:(id)pvc {
    return [super init];
}
@end

@interface _TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController : UIViewController
@end
@implementation _TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController
@end

@interface WAGenericMediaBrowserViewController : UIViewController
@property BOOL fullScreen;
@property BOOL isProtected;
@property BOOL useNavbarButtons;
- (BOOL)isFullScreen;
- (BOOL)shouldAddActionButtonsToNavbar;
- (BOOL)verifyScreenshotProtection;
@end
@implementation WAGenericMediaBrowserViewController
- (instancetype)init {
    if ((self = [super init])) _useNavbarButtons = YES;
    return self;
}
- (BOOL)isFullScreen { return self.fullScreen; }
- (BOOL)shouldAddActionButtonsToNavbar { return self.useNavbarButtons; }
- (BOOL)verifyScreenshotProtection { return YES; }
@end

@interface WAGroupIconViewController : UIViewController
@property BOOL isProtected;
@property BOOL showSharePictureButton;
@property (strong) UIImage *profilePicture;
@property (copy) NSString *fullsizePictureURLPath;
@property (strong) UIImageView *imageView;
@property NSUInteger screenshotProtectCalls;
@property NSUInteger screenRecordingProtectCalls;
@property NSUInteger screenshotEvents;
@property NSUInteger toastCalls;
+ (id)controllerWithJID:(id)jid userContext:(id)ctx isProtected:(BOOL)isProtected showSharePictureButton:(BOOL)showShare prePopulateWithProfilePicture:(id)prePop;
- (void)updateControlsWithProfilePicture:(id)pic;
- (void)addScreenshotProtectionIfNeeded;
- (void)addScreenRecordingProtectionIfNeeded;
- (BOOL)verifyScreenshotProtection;
- (void)userDidTakeScreenshot:(id)note;
- (void)showScreenshotBlockedToast;
@end
@implementation WAGroupIconViewController
+ (id)controllerWithJID:(id)jid userContext:(id)ctx isProtected:(BOOL)isProtected showSharePictureButton:(BOOL)showShare prePopulateWithProfilePicture:(id)prePop {
    WAGroupIconViewController *vc = [WAGroupIconViewController new];
    vc.isProtected = isProtected;
    vc.showSharePictureButton = showShare;
    vc.profilePicture = prePop;
    return vc;
}
- (void)updateControlsWithProfilePicture:(id)pic { self.profilePicture = pic; }
- (void)addScreenshotProtectionIfNeeded { self.screenshotProtectCalls++; }
- (void)addScreenRecordingProtectionIfNeeded { self.screenRecordingProtectCalls++; }
- (BOOL)verifyScreenshotProtection { return YES; }
- (void)userDidTakeScreenshot:(id)note { self.screenshotEvents++; }
- (void)showScreenshotBlockedToast { self.toastCalls++; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; }
- (void)viewDidAppear:(BOOL)animated { [super viewDidAppear:animated]; }
@end

@interface WATestProfileImageView : UIImageView
@property BOOL isShowingPlaceholder;
@end
@implementation WATestProfileImageView
@end

@interface WATestProfilePicContainerView : UIView
@property BOOL hasProfileImage;
@end
@implementation WATestProfilePicContainerView
@end

@interface WAPictureContainerViewControllerV3 : UIViewController
@property NSUInteger installProtectCalls;
@property NSUInteger screenshotEvents;
@property (strong) id profilePictureView;
- (BOOL)showSharePictureButton;
- (void)installProfilePictureScreenshotProtectionIfNeeded;
- (void)profilePictureUserDidTakeScreenshot:(id)note;
@end
@implementation WAPictureContainerViewControllerV3
- (BOOL)showSharePictureButton { return NO; }
- (void)installProfilePictureScreenshotProtectionIfNeeded { self.installProtectCalls++; }
- (void)profilePictureUserDidTakeScreenshot:(id)note { self.screenshotEvents++; }
@end

@interface _TtC21WAGroupAndContactInfo24CoverPhotoViewController : UIViewController
@property BOOL isShareButtonVisible;
@end
@implementation _TtC21WAGroupAndContactInfo24CoverPhotoViewController
@end

@interface WAChatStorage : NSObject
@property NSUInteger deletedViewOnceCount;
@property (strong) id lastDeletedViewOnceArg;
@property NSUInteger revokedCount;
- (void)deleteExpiredViewOnceContent:(id)arg1 completion:(id)completion;
- (void)revokeIncomingMessage:(WAMessage *)message updatedStanzaID:(id)arg2 outOfOrder:(BOOL)arg3 revokeDate:(NSDate *)date deferAction:(id)arg5;
@end
@implementation WAChatStorage
- (void)deleteExpiredViewOnceContent:(id)arg1 completion:(id)completion {
    self.deletedViewOnceCount++;
    self.lastDeletedViewOnceArg = arg1;
    if (completion) ((void (^)(BOOL))completion)(YES);
}
- (void)revokeIncomingMessage:(WAMessage *)message updatedStanzaID:(id)arg2 outOfOrder:(BOOL)arg3 revokeDate:(NSDate *)date deferAction:(id)arg5 {
    self.revokedCount++;
}
@end

@interface WAChatCellData : NSObject
@property (strong) NSArray *messages;
@end
@implementation WAChatCellData
@end

@interface WAMessageBubbleTableViewCell : UITableViewCell
@property (strong) WAChatCellData *cellData;
@property (strong) UIView *containerView;
@end
@implementation WAMessageBubbleTableViewCell
@end

@interface WATestSwitch : NSObject
@property (getter=isOn) BOOL on;
@property BOOL enabled;
@end
@implementation WATestSwitch
- (void)setOn:(BOOL)on animated:(BOOL)animated { self.on = on; }
@end

@interface WATestPresenter : NSObject
@property BOOL presented;
@end
@implementation WATestPresenter
- (void)presentViewController:(id)vc animated:(BOOL)animated completion:(id)completion { self.presented = YES; }
@end

@interface WATestNilTargetProxy : NSProxy
@end
@implementation WATestNilTargetProxy
+ (instancetype)proxy { return [self alloc]; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return nil; }
- (void)forwardInvocation:(NSInvocation *)invocation {}
@end

@interface WDSActionConfiguration : NSProxy
@property (nonatomic, copy) NSString *wdsTitle;
@property (nonatomic, copy) void (^wdsCallback)(void);
+ (id)actionWithTitle:(NSString *)title callback:(void (^)(void))callback;
@end
@implementation WDSActionConfiguration
+ (id)actionWithTitle:(NSString *)title callback:(void (^)(void))callback {
    WDSActionConfiguration *cfg = [self alloc];
    cfg->_wdsTitle = [title copy];
    cfg->_wdsCallback = [callback copy];
    return cfg;
}
- (NSString *)wdsTitle { return _wdsTitle; }
- (void (^)(void))wdsCallback { return _wdsCallback; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return nil; }
- (void)forwardInvocation:(NSInvocation *)invocation {}
@end

@interface WDSActionGroupConfiguration : NSProxy
@property (nonatomic, copy) NSArray *wdsActions;
- (instancetype)initWithActions:(NSArray *)actions;
@end
@implementation WDSActionGroupConfiguration
- (instancetype)initWithActions:(NSArray *)actions {
    _wdsActions = [actions copy];
    return self;
}
- (NSArray *)wdsActions { return _wdsActions; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return nil; }
- (void)forwardInvocation:(NSInvocation *)invocation {}
@end

@interface WDSMenuConfiguration : NSProxy
@property (nonatomic, copy) NSArray *(^groupsProvider)(void);
+ (id)deferredWithTitle:(NSString *)title groups:(NSArray *(^)(void))groups;
@end
@implementation WDSMenuConfiguration
+ (id)deferredWithTitle:(NSString *)title groups:(NSArray *(^)(void))groups {
    WDSMenuConfiguration *cfg = [self alloc];
    cfg->_groupsProvider = [groups copy];
    return cfg;
}
- (NSArray *(^)(void))groupsProvider { return _groupsProvider; }
- (NSMethodSignature *)methodSignatureForSelector:(SEL)sel { return nil; }
- (void)forwardInvocation:(NSInvocation *)invocation {}
@end

@interface WAMediaBrowserViewController : WAGenericMediaBrowserViewController
@property (strong) id currentMessage;
@property BOOL capturedDisableAction;
@property BOOL capturedRestricts;
@property BOOL maskedDuringAddSave;
@property (strong) UIAction *deferredSaveAction;
@property BOOL maskedWhenDeferredExecuted;
@property (copy) NSArray *(^deferredWDSGroups)(void);
@property (copy) void (^deferredWDSActionCallback)(void);
@property BOOL maskedInDeferredWDSGroups;
@property BOOL maskedInDeferredWDSCallback;
@property BOOL rawRestrictsMediaActions;
@property NSUInteger screenshotEvents;
+ (id)newMediaBrowserViewControllerForMediaInMedia:(id)media sendingWithForwardPicker:(BOOL)fwd singleMediaManager:(BOOL)single mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx restrictsMediaActions:(BOOL)restricts;
- (id)initWithMediaManager:(id)mgr selectedMedia:(id)media sendingWithForwardPicker:(BOOL)fwd mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx disableActionAndForward:(BOOL)disableAction restrictsMediaActions:(BOOL)restricts;
- (BOOL)restrictsMediaActions;
- (void)userDidTakeScreenshot:(id)note;
- (void)addSaveToCameraRollActionTo:(id)dest media:(id)media isGroupSuspended:(BOOL)suspended;
- (void)updateOverflowMenuItemsForMedia:(id)media;
@end
@implementation WAMediaBrowserViewController
+ (id)newMediaBrowserViewControllerForMediaInMedia:(id)media sendingWithForwardPicker:(BOOL)fwd singleMediaManager:(BOOL)single mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx restrictsMediaActions:(BOOL)restricts {
    (void)single;
    return [[self alloc] initWithMediaManager:nil selectedMedia:media sendingWithForwardPicker:fwd mediaBrowserAdditionalMenuItemsProviding:prov entryPoint:ep userContext:ctx disableActionAndForward:NO restrictsMediaActions:restricts];
}
- (id)initWithMediaManager:(id)mgr selectedMedia:(id)media sendingWithForwardPicker:(BOOL)fwd mediaBrowserAdditionalMenuItemsProviding:(id)prov entryPoint:(long long)ep userContext:(id)ctx disableActionAndForward:(BOOL)disableAction restrictsMediaActions:(BOOL)restricts {
    if ((self = [super init])) {
        self.currentMessage = media;
        self.capturedDisableAction = disableAction;
        self.capturedRestricts = restricts;
        self.rawRestrictsMediaActions = YES;
    }
    return self;
}
- (BOOL)restrictsMediaActions { return self.rawRestrictsMediaActions; }
- (void)userDidTakeScreenshot:(id)note { (void)note; self.screenshotEvents++; }
- (void)addSaveToCameraRollActionTo:(id)dest media:(id)media isGroupSuspended:(BOOL)suspended {
    self.maskedDuringAddSave = ![(WAMessage *)media isViewOnce];
    __weak typeof(self) weakSelf = self;
    self.deferredSaveAction = [UIAction actionWithTitle:@"Save" image:nil identifier:nil handler:^(__kindof UIAction *action) {
        weakSelf.maskedWhenDeferredExecuted = ![(WAMessage *)media isViewOnce];
    }];
}
- (void)updateOverflowMenuItemsForMedia:(id)media {
    __weak typeof(self) weakSelf = self;
    WDSMenuConfiguration *proxy = [WDSMenuConfiguration deferredWithTitle:@"More" groups:^NSArray *{
        weakSelf.maskedInDeferredWDSGroups = ![(WAMessage *)media isViewOnce];
        WDSActionConfiguration *act = [WDSActionConfiguration actionWithTitle:@"Save" callback:^{
            weakSelf.maskedInDeferredWDSCallback = ![(WAMessage *)media isViewOnce];
        }];
        weakSelf.deferredWDSActionCallback = act.wdsCallback;
        return @[];
    }];
    self.deferredWDSGroups = proxy.groupsProvider;
}
@end

@interface WATestProxyConfigSubview : UIView
@end
@implementation WATestProxyConfigSubview
- (id)config { return [WATestNilTargetProxy proxy]; }
@end

@interface WATestScalarConfigSubview : UIView
@end
@implementation WATestScalarConfigSubview
- (NSInteger)config { return 42; }
@end

@interface WATestBannerConfig : NSObject
@property (copy) NSString *title;
@property (copy) NSString *body;
@end
@implementation WATestBannerConfig @end

@interface WATestBannerView : UIView
@property (strong) id config;
@end
@implementation WATestBannerView @end

@protocol WATestSettings
+ (id)sharedSettings;
@end

static void settleMainQueue(void) {
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.08]];
}

static BOOL waitForCondition(NSTimeInterval timeoutSeconds, BOOL (^condition)(void)) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeoutSeconds];
    while (YES) {
        if (condition()) return YES;
        if ([deadline timeIntervalSinceNow] <= 0) return condition();
        [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
}

static int checkStatusDownloader(id settings) {
    WAStatusViewerViewController *viewer = [WAStatusViewerViewController new];
    WATestStatus *selected = [WATestStatus new], *next = [WATestStatus new];
    WAStatusViewerSectionView *header = [WAStatusViewerSectionView new];
    [viewer.view addSubview:header];
    UIAction *nativeAction = [UIAction actionWithTitle:@"Native option" image:nil identifier:nil handler:^(UIAction *action) {}];
    UIMenu *nativeMenu = [UIMenu menuWithTitle:@"" children:@[nativeAction]];

    WATestPhotoLibrary *photos = [WATestPhotoLibrary new];
    Method sharedLibrary = class_getClassMethod(PHPhotoLibrary.class, @selector(sharedPhotoLibrary));
    IMP originalLibrary = method_setImplementation(sharedLibrary, imp_implementationWithBlock(^id(id cls) { return photos; }));
    NSData *png = [[NSData alloc] initWithBase64EncodedString:@"iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=" options:0];
    next.path = [NSHomeDirectory() stringByAppendingPathComponent:@"Documents/status.png"];
    CHECK([png writeToFile:next.path atomically:YES]);

    // Keep the actual UIMenu and UIAction, and capture the action handler for this process.
    __block UIActionHandler saveFromHeader = nil;
    SEL makeAction = @selector(actionWithTitle:image:identifier:handler:);
    Method makeActionMethod = class_getClassMethod(UIAction.class, makeAction);
    UIAction *(*originalAction)(id, SEL, NSString *, UIImage *, UIActionIdentifier, UIActionHandler) =
        (void *)method_getImplementation(makeActionMethod);
    method_setImplementation(makeActionMethod, imp_implementationWithBlock(^UIAction *(id cls, NSString *title, UIImage *image,
                                                                                          UIActionIdentifier identifier, UIActionHandler handler) {
        if ([title isEqualToString:@"Save to Photos"]) saveFromHeader = handler;
        return originalAction(cls, makeAction, title, image, identifier, handler);
    }));

    viewer.openingStatus = YES;
    [settings setValue:@NO forKey:@"statusDownloader"];
    CHECK([header headerViewMenuForMoreOptions:nativeMenu] == nativeMenu);
    WATestActionSheet *sheet = [WATestActionSheet new];
    [viewer addButtonsToActionSheet:sheet forIncomingStatusMessage:selected];
    CHECK(sheet.action == nil && saveFromHeader == nil && viewer.statusReads == 0);

    [settings setValue:@YES forKey:@"statusDownloader"];
    CHECK([header headerViewMenuForMoreOptions:nil] == nil);
    id proxyMenu = [WATestNilTargetProxy proxy];
    CHECK([header headerViewMenuForMoreOptions:proxyMenu] == proxyMenu);
    WDSActionConfiguration *nativeWDSAction = [WDSActionConfiguration actionWithTitle:@"Native WDS" callback:^{}];
    WDSActionGroupConfiguration *nativeWDSGroup = [[WDSActionGroupConfiguration alloc] initWithActions:@[nativeWDSAction]];
    header.menuBuilder = ^id{
        return [WDSMenuConfiguration deferredWithTitle:nil groups:^NSArray *{
            return @[nativeWDSGroup];
        }];
    };
    WDSMenuConfiguration *wdsMenu = (WDSMenuConfiguration *)[header headerViewMenuForMoreOptions:nil];
    header.menuBuilder = nil;
    NSArray *wdsGroups = [wdsMenu groupsProvider]();
    CHECK(wdsGroups.count == 2);
    WDSActionGroupConfiguration *addedGroup = wdsGroups.lastObject;
    CHECK([addedGroup wdsActions].count == 1);
    WDSActionConfiguration *addedAction = [addedGroup wdsActions].firstObject;
    CHECK([[addedAction wdsTitle] isEqualToString:@"Save to Photos"]);
    UIMenu *menu = [header headerViewMenuForMoreOptions:nativeMenu];
    CHECK(menu.children.count == 2 && [menu.children.firstObject.title isEqualToString:nativeAction.title]);
    CHECK([menu.children.lastObject.title isEqualToString:@"Save to Photos"] && saveFromHeader && viewer.statusReads == 0);
    viewer.openingStatus = NO;
    viewer.selectedStatus = selected;
    [viewer addButtonsToActionSheet:sheet forIncomingStatusMessage:selected];
    viewer.selectedStatus = next;
    viewer.fallbackStatus = next;
    CHECK(sheet.action);
    sheet.action(nil);
    CHECK(selected.reads > 0 && next.reads == 0 && photos.saves == 0);

    saveFromHeader((UIAction *)menu.children.lastObject);
    settleMainQueue();
    CHECK(next.reads > 0 && photos.saves == 1);
    [settings setValue:@NO forKey:@"statusDownloader"];
    NSUInteger reads = viewer.statusReads;
    saveFromHeader((UIAction *)menu.children.lastObject);
    CHECK(viewer.statusReads == reads && photos.saves == 1);

    [settings setValue:@YES forKey:@"statusDownloader"];
    [header removeFromSuperview];
    header.delegate = viewer;
    viewer.selectedStatus = nil;
    menu = [header headerViewMenuForMoreOptions:nativeMenu];
    CHECK(viewer.statusReads == reads && menu.children.count == 2);
    saveFromHeader((UIAction *)menu.children.lastObject);
    settleMainQueue();
    CHECK(photos.saves == 2);
    viewer.openingStatus = YES;
    saveFromHeader((UIAction *)menu.children.lastObject);
    settleMainQueue();
    CHECK(photos.saves == 2);
    header.delegate = nil;
    saveFromHeader((UIAction *)menu.children.lastObject);
    settleMainQueue();
    CHECK(photos.saves == 2);

    header.delegate = viewer;
    viewer.openingStatus = NO;
    viewer.selectedStatus = next;
    [addedAction wdsCallback]();
    settleMainQueue();
    CHECK(photos.saves == 3);
    [settings setValue:@NO forKey:@"statusDownloader"];
    [addedAction wdsCallback]();
    settleMainQueue();
    CHECK(photos.saves == 3);
    header.menuBuilder = ^id{
        return [WDSMenuConfiguration deferredWithTitle:nil groups:^NSArray *{
            return @[nativeWDSGroup];
        }];
    };
    WDSMenuConfiguration *disabledWdsMenu = (WDSMenuConfiguration *)[header headerViewMenuForMoreOptions:nil];
    header.menuBuilder = nil;
    CHECK([disabledWdsMenu groupsProvider]().count == 1);
    [settings setValue:@YES forKey:@"statusDownloader"];

    method_setImplementation(makeActionMethod, (IMP)originalAction);
    method_setImplementation(sharedLibrary, originalLibrary);
    puts("PASS Status Downloader on/off, cold header menu, current photo after advancing, and action-sheet selection");
    return 0;
}

static int checkChatLock(id settings) {
    __block BOOL available = NO, approved = NO;
    __block NSError *policyError = nil;
    __block NSUInteger requests = 0;
    __block BOOL deferUnlock = NO;
    __block void (^pendingUnlock)(BOOL, NSError *);
    method_setImplementation(class_getInstanceMethod(LAContext.class, @selector(canEvaluatePolicy:error:)),
        imp_implementationWithBlock(^BOOL(id context, LAPolicy policy, NSError **error) {
            if (!available && error) *error = policyError;
            return available;
        }));
    method_setImplementation(class_getInstanceMethod(LAContext.class, @selector(evaluatePolicy:localizedReason:reply:)),
        imp_implementationWithBlock(^(id context, LAPolicy policy, NSString *reason, void (^reply)(BOOL, NSError *)) {
            requests++;
            if (deferUnlock && [reason isEqualToString:@"Authenticate to unlock this chat"]) {
                pendingUnlock = reply;
            } else {
                reply(approved, nil);
            }
        }));
    SEL change = NSSelectorFromString(@"changeChatLock:");
    Class settingsVCCls = NSClassFromString(@"WAImmortalSettingsViewController");
    Method changeMethod = class_getInstanceMethod(settingsVCCls, change);
    CHECK(changeMethod);
    void (*changeLock)(id, SEL, id) = (void *)method_getImplementation(changeMethod);
    Class lockVCClass = NSClassFromString(@"WATestSettingsLockVC");
    static BOOL lockVCPresented = NO;
    if (!lockVCClass) {
        lockVCClass = objc_allocateClassPair(settingsVCCls, "WATestSettingsLockVC", 0);
        class_addMethod(lockVCClass, @selector(presentViewController:animated:completion:), imp_implementationWithBlock(^(id self, id vc, BOOL animated, void (^completion)(void)) {
            lockVCPresented = YES;
            if (completion) completion();
        }), "v@:@B@?");
        objc_registerClassPair(lockVCClass);
    }
    lockVCPresented = NO;
    UITableViewController *lockVC = [lockVCClass new];
    [lockVC loadViewIfNeeded];
    lockVC.tableView.frame = CGRectMake(0, 0, 320, 800);
    [lockVC.tableView layoutIfNeeded];
    NSIndexPath *lockIP = ((NSIndexPath *(*)(id, SEL, const char *))objc_msgSend)(lockVC, NSSelectorFromString(@"indexPathForPrefKey:"), "lockAllChats");
    CHECK(lockIP != nil);
    WATestSwitch *toggle = [WATestSwitch new];
    [settings setValue:@NO forKey:@"lockAllChats"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    toggle.on = YES;
    changeLock(lockVC, change, toggle);
    CHECK(lockVCPresented && !toggle.isOn && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    available = YES;
    toggle.on = YES;
    changeLock(lockVC, change, toggle);
    CHECK(toggle.isOn && [[settings valueForKey:@"lockAllChats"] boolValue]);
    toggle.on = NO;
    changeLock(lockVC, change, toggle);
    settleMainQueue();
    {
        UISwitch *rowSwitch = (UISwitch *)[lockVC tableView:lockVC.tableView cellForRowAtIndexPath:lockIP].accessoryView;
        CHECK(requests == 1 && [[settings valueForKey:@"lockAllChats"] boolValue] && rowSwitch.isOn && rowSwitch.enabled);
    }
    approved = YES;
    toggle.on = NO;
    changeLock(lockVC, change, toggle);
    settleMainQueue();
    {
        UISwitch *rowSwitch = (UISwitch *)[lockVC tableView:lockVC.tableView cellForRowAtIndexPath:lockIP].accessoryView;
        CHECK(requests == 2 && ![[settings valueForKey:@"lockAllChats"] boolValue] && !rowSwitch.isOn && rowSwitch.enabled);
    }

    [UIView setAnimationsEnabled:NO];
    WAChatViewController *chat = [WAChatViewController new];
    [chat loadViewIfNeeded];
    toggle.on = YES;
    changeLock(lockVC, change, toggle);
    [chat viewWillAppear:NO];
    CHECK(chat.view.subviews.count == 1 && chat.view.subviews.firstObject.accessibilityViewIsModal);
    settleMainQueue();
    CHECK(requests == 3 && chat.view.subviews.count == 0);

    // WillResignActive must cover an unlocked chat and hide its accessory view without invalidating auth or triggering Face ID on return.
    UIWindow *chatWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    chat.mockAccessory = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    chatWindow.rootViewController = chat;
    [chatWindow addSubview:chat.view];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillResignActiveNotification object:nil];
    settleMainQueue();
    CHECK(chat.view.subviews.count == 1 && chat.view.subviews.firstObject.accessibilityViewIsModal && chat.mockAccessory.hidden);
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    settleMainQueue();
    CHECK(requests == 3 && chat.view.subviews.count == 0 && !chat.mockAccessory.hidden);
    chat.mockAccessory = nil;
    [chat.view removeFromSuperview];
    chatWindow.rootViewController = nil;

    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    [chat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 3 && chat.view.subviews.count == 0);

    [chat viewDidDisappear:NO];
    toggle.on = NO;
    changeLock(lockVC, change, toggle);
    settleMainQueue();
    CHECK(requests == 4 && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    toggle.on = YES;
    changeLock(lockVC, change, toggle);
    [chat viewWillAppear:NO];
    CHECK(chat.view.subviews.count == 1);
    settleMainQueue();
    CHECK(requests == 5 && chat.view.subviews.count == 0);

    WAChatViewController *pendingChat = [WAChatViewController new];
    [pendingChat loadViewIfNeeded];
    deferUnlock = YES;
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 6 && pendingUnlock && pendingChat.view.subviews.count == 1);
    toggle.on = NO;
    changeLock(lockVC, change, toggle);
    settleMainQueue();
    CHECK(requests == 7 && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    void (^staleUnlock)(BOOL, NSError *) = pendingUnlock;
    toggle.on = YES;
    changeLock(lockVC, change, toggle);
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 8 && pendingUnlock != staleUnlock && pendingChat.view.subviews.count == 1);
    staleUnlock(YES, nil);
    settleMainQueue();
    CHECK(pendingChat.view.subviews.count == 1);
    pendingUnlock(YES, nil);
    settleMainQueue();
    CHECK(pendingChat.view.subviews.count == 0);

    pendingChat.chatSession = [NSObject new];
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 9 && pendingChat.view.subviews.count == 1);
    staleUnlock = pendingUnlock;
    pendingChat.chatSession = [NSObject new];
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 10 && pendingUnlock != staleUnlock);
    staleUnlock(YES, nil);
    settleMainQueue();
    CHECK(pendingChat.view.subviews.count == 1);
    pendingUnlock(YES, nil);
    pendingUnlock = nil;
    settleMainQueue();
    CHECK(pendingChat.view.subviews.count == 0);

    // Clearing chatSession to nil while visible must not raise a lock overlay or prompt Face ID.
    NSObject *activeSession = [NSObject new];
    pendingChat.chatSession = activeSession;
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    if (pendingUnlock) { pendingUnlock(YES, nil); pendingUnlock = nil; }
    settleMainQueue();
    NSUInteger reqBeforeNil = requests;
    pendingChat.chatSession = nil;
    settleMainQueue();
    CHECK(requests == reqBeforeNil && pendingChat.view.subviews.count == 0);

    // Pushed screens above an unlocked chat (contact info / media gallery) must be covered on resign/background,
    // and the navigation bar must be non-interactive while locked.
    deferUnlock = NO;
    WAChatViewController *navChat = [WAChatViewController new];
    navChat.chatSession = [NSObject new];
    UINavigationController *chatNav = [[UINavigationController alloc] initWithRootViewController:navChat];
    UIViewController *contactInfoVC = [UIViewController new];
    UIWindow *navWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    navWindow.rootViewController = chatNav;
    [navWindow addSubview:chatNav.view];
    [navChat loadViewIfNeeded];
    [navChat viewWillAppear:NO];
    settleMainQueue();
    CHECK([navChat.view viewWithTag:888777] == nil && chatNav.navigationBar.userInteractionEnabled);
    [chatNav pushViewController:contactInfoVC animated:NO];
    [contactInfoVC loadViewIfNeeded];
    [navChat viewDidDisappear:NO];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationWillResignActiveNotification object:nil];
    settleMainQueue();
    CHECK([contactInfoVC.view viewWithTag:888777] != nil);
    NSUInteger reqBeforeNavActive = requests;
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    settleMainQueue();
    CHECK(requests == reqBeforeNavActive && [contactInfoVC.view viewWithTag:888777] == nil);
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    settleMainQueue();
    CHECK([contactInfoVC.view viewWithTag:888777] != nil && !chatNav.navigationBar.userInteractionEnabled);
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    settleMainQueue();
    CHECK(requests == reqBeforeNavActive + 1 && [contactInfoVC.view viewWithTag:888777] == nil && chatNav.navigationBar.userInteractionEnabled);
    [chatNav.view removeFromSuperview];
    navWindow.rootViewController = nil;

    // Detaching a locked chat from its navigation controller must still re-enable the navigation bar:
    // both via viewDidDisappear: (moving from parent) and when Chat Lock is turned off after detach.
    deferUnlock = YES;
    UIViewController *rootChatList = [UIViewController new];
    UINavigationController *detachNav = [[UINavigationController alloc] initWithRootViewController:rootChatList];
    UIWindow *detachWindow = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    detachWindow.rootViewController = detachNav;
    [detachWindow addSubview:detachNav.view];

    WAChatViewController *poppedLockedChat = [WAChatViewController new];
    poppedLockedChat.chatSession = [NSObject new];
    [detachNav pushViewController:poppedLockedChat animated:NO];
    [poppedLockedChat loadViewIfNeeded];
    [poppedLockedChat viewWillAppear:NO];
    settleMainQueue();
    CHECK([poppedLockedChat.view viewWithTag:888777] != nil && !detachNav.navigationBar.userInteractionEnabled);
    [detachNav popViewControllerAnimated:NO];
    CHECK(poppedLockedChat.navigationController == nil);
    poppedLockedChat.mockMovingFromParent = YES;
    [poppedLockedChat viewDidDisappear:NO];
    CHECK([poppedLockedChat.view viewWithTag:888777] == nil && detachNav.navigationBar.userInteractionEnabled);
    pendingUnlock = nil;

    WAChatViewController *orphanedLockedChat = [WAChatViewController new];
    orphanedLockedChat.chatSession = [NSObject new];
    [detachNav pushViewController:orphanedLockedChat animated:NO];
    [orphanedLockedChat loadViewIfNeeded];
    [orphanedLockedChat viewWillAppear:NO];
    settleMainQueue();
    CHECK([orphanedLockedChat.view viewWithTag:888777] != nil && !detachNav.navigationBar.userInteractionEnabled);
    [detachNav setViewControllers:@[rootChatList] animated:NO];
    CHECK(orphanedLockedChat.navigationController == nil && !detachNav.navigationBar.userInteractionEnabled);
    pendingUnlock = nil;

    // Modal locked chat with a presented child must dismiss once via presentingViewController (no double-dismiss).
    {
        WATestModalPresenter *modalHost = [WATestModalPresenter new];
        WAChatViewController *modalChat = [WAChatViewController new];
        modalChat.chatSession = [NSObject new];
        modalChat.mockPresentingVC = modalHost;
        modalChat.mockPresentedVC = [UIViewController new];
        [modalChat loadViewIfNeeded];
        [modalChat viewWillAppear:NO];
        settleMainQueue();
        CHECK(pendingUnlock != nil);
        pendingUnlock(NO, [NSError errorWithDomain:LAErrorDomain code:LAErrorUserCancel userInfo:nil]);
        pendingUnlock = nil;
        settleMainQueue();
        CHECK(modalHost.dismissCalls == 1 && modalChat.dismissCalls == 0);
    }
    deferUnlock = NO;

    // Turning off Chat Lock must still work if the device passcode was later removed,
    // and must re-enable a nav bar whose locked chat is already detached.
    available = NO;
    policyError = [NSError errorWithDomain:LAErrorDomain code:LAErrorPasscodeNotSet userInfo:nil];
    toggle.on = NO;
    changeLock(lockVC, change, toggle);
    settleMainQueue();
    CHECK(!toggle.isOn && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    CHECK([orphanedLockedChat.view viewWithTag:888777] == nil && detachNav.navigationBar.userInteractionEnabled);
    [detachNav.view removeFromSuperview];
    detachWindow.rootViewController = nil;
    policyError = nil;

    [UIView setAnimationsEnabled:YES];
    puts("PASS Chat Lock covers pushed screens, restores detached nav bars and rejects stale authentication replies");
    return 0;
}

static int checkCallConfirm(id settings) {
    WACallManager *manager = [WACallManager new];
    WATestCallParams *params = [WATestCallParams new];
    params.video = YES;
    params.groupJID = @"group";
    __block NSUInteger completions = 0;
    __block BOOL result = YES;
    void (^completion)(BOOL) = ^(BOOL success) { completions++; result = success; };

    [settings setValue:@YES forKey:@"callConfirm"];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    [manager attemptOutgoingVoiceCallWithParams:params completion:completion];
    settleMainQueue();
    CHECK(manager.starts == 0 && completions == 1 && !result);

    UIWindow *window = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    WATestCallPresenter *presenter = [WATestCallPresenter new];
    window.rootViewController = presenter;
    [window addSubview:presenter.view];
    WATestLegacyApplication *application = [WATestLegacyApplication new];
    application.keyWindow = window;
    Method sharedApplication = class_getClassMethod(UIApplication.class, @selector(sharedApplication));
    IMP originalApplication = method_getImplementation(sharedApplication);
    application.restoreApplication = ^{ method_setImplementation(sharedApplication, originalApplication); };
    IMP fixtureApplication = imp_implementationWithBlock(^id(id app) { return application; });
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:params completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK([presenter.prompt.title isEqualToString:@"Confirm Group Video Call"]);
    CHECK(manager.starts == 0 && completions == 1);
    UIAlertAction *cancel = presenter.prompt.actions.lastObject;
    void (^cancelAction)(UIAlertAction *) = [cancel valueForKey:@"handler"];
    CHECK(cancelAction);
    cancelAction(cancel);
    CHECK(manager.starts == 0 && completions == 2 && !result);
    presenter.prompt = nil;

    __block NSUInteger intCompletions = 0;
    __block int intStatus = 99;
    [manager attemptOutgoingVoiceCallWithParams:params completion:^(int status) { intCompletions++; intStatus = status; }];
    settleMainQueue();
    CHECK(manager.starts == 0 && intCompletions == 1 && intStatus == 0);

    __block NSUInteger oneToOneCompletions = 0;
    __block BOOL oneToOneResult = YES;
    [manager attemptOutgoingCallTo:@"peer" callUISource:1 withVideo:NO from:nil accountService:nil createdWithoutContactBookAccess:NO startCallTimestamp:0 callRandomID:@"rid" sourceView:nil completion:^(BOOL ok) {
        oneToOneCompletions++;
        oneToOneResult = ok;
    }];
    settleMainQueue();
    CHECK(manager.starts == 0 && oneToOneCompletions == 1 && !oneToOneResult);

    __block NSUInteger groupTwoArgCompletions = 0;
    __block BOOL groupTwoArgOk = YES;
    __block id groupTwoArgErr = [NSError errorWithDomain:@"call" code:7 userInfo:nil];
    [manager attemptOutgoingGroupCallTo:@[@"a", @"b"] callUISource:1 withVideo:YES groupJID:@"group" accountService:nil isVoiceChat:NO isMuted:NO startCallTimestamp:0 completionHandler:^(BOOL ok, NSError *err) {
        groupTwoArgCompletions++;
        groupTwoArgOk = ok;
        groupTwoArgErr = err;
    }];
    settleMainQueue();
    CHECK(manager.starts == 0 && groupTwoArgCompletions == 1 && !groupTwoArgOk && groupTwoArgErr == nil);

    // Confirming a call must allow an async queue-hopped follow-up of the same kind without double-prompting,
    // while still prompting for a different call kind.
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:params completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK([presenter.prompt.title isEqualToString:@"Confirm Group Video Call"]);
    UIAlertAction *confirm = presenter.prompt.actions.firstObject;
    void (^confirmAction)(UIAlertAction *) = [confirm valueForKey:@"handler"];
    CHECK(confirmAction);
    presenter.prompt = nil;
    confirmAction(confirm);
    CHECK(manager.starts == 1 && completions == 3 && result);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        [manager attemptOutgoingVoiceCallWithParams:params completion:completion];
    });
    CHECK(waitForCondition(1.0, ^BOOL{ return manager.starts == 2 && completions == 4; }));
    CHECK(presenter.prompt == nil);

    WATestCallParams *voiceParams = [WATestCallParams new];
    voiceParams.video = NO;
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:voiceParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK([presenter.prompt.title isEqualToString:@"Confirm Voice Call"]);
    UIAlertAction *cancelVoice = presenter.prompt.actions.lastObject;
    void (^cancelVoiceAction)(UIAlertAction *) = [cancelVoice valueForKey:@"handler"];
    CHECK(cancelVoiceAction);
    cancelVoiceAction(cancelVoice);
    CHECK(manager.starts == 2 && completions == 5 && !result);
    presenter.prompt = nil;

    // Keep the fixture application active across the retry timer without prematurely restoring on first lookup.
    application.restoreApplication = nil;
    // A dismissing modal must cause Call Guard to wait and retry until dismissal finishes, rather than dropping the alert.
    presenter.mockDismissingPresented = [WATestDismissingVC new];
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:voiceParams completion:completion];
    settleMainQueue();
    CHECK(presenter.prompt == nil && completions == 5);
    presenter.mockDismissingPresented = nil;
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.25]];
    method_setImplementation(sharedApplication, originalApplication);
    CHECK([presenter.prompt.title isEqualToString:@"Confirm Voice Call"]);
    UIAlertAction *cancelDismissVoice = presenter.prompt.actions.lastObject;
    void (^cancelDismissVoiceAction)(UIAlertAction *) = [cancelDismissVoice valueForKey:@"handler"];
    CHECK(cancelDismissVoiceAction);
    cancelDismissVoiceAction(cancelDismissVoice);
    CHECK(manager.starts == 2 && completions == 6 && !result);
    presenter.prompt = nil;
    application.restoreApplication = ^{ method_setImplementation(sharedApplication, originalApplication); };

    // Confirming Group A must NOT bypass Group B of the same call type.
    WATestCallParams *groupAParams = [WATestCallParams new];
    groupAParams.video = YES;
    groupAParams.groupJID = @"group-a";
    WATestCallParams *groupBParams = [WATestCallParams new];
    groupBParams.video = YES;
    groupBParams.groupJID = @"group-b";
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:groupAParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK([presenter.prompt.title isEqualToString:@"Confirm Group Video Call"]);
    UIAlertAction *confirmGroupA = presenter.prompt.actions.firstObject;
    void (^confirmGroupAAction)(UIAlertAction *) = [confirmGroupA valueForKey:@"handler"];
    presenter.prompt = nil;
    confirmGroupAAction(confirmGroupA);
    CHECK(manager.starts == 3 && completions == 7 && result);
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:groupBParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil && [presenter.prompt.title isEqualToString:@"Confirm Group Video Call"]);
    UIAlertAction *cancelGroupB = presenter.prompt.actions.lastObject;
    void (^cancelGroupBAction)(UIAlertAction *) = [cancelGroupB valueForKey:@"handler"];
    presenter.prompt = nil;
    cancelGroupBAction(cancelGroupB);
    CHECK(manager.starts == 3 && completions == 8 && !result);

    // Confirming Contact A must NOT bypass Contact B of the same voice type, nor a different callRandomID, nor survive backgrounding.
    WATestCallParams *aliceParams = [WATestCallParams new];
    aliceParams.video = NO;
    aliceParams.peerJIDs = @[@"alice@s.whatsapp.net"];
    aliceParams.callRandomID = @"rid-1";
    WATestCallParams *bobParams = [WATestCallParams new];
    bobParams.video = NO;
    bobParams.peerJIDs = @[@"bob@s.whatsapp.net"];
    bobParams.callRandomID = @"rid-1";
    WATestCallParams *aliceNewCall = [WATestCallParams new];
    aliceNewCall.video = NO;
    aliceNewCall.peerJIDs = @[@"alice@s.whatsapp.net"];
    aliceNewCall.callRandomID = @"rid-2";
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:aliceParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil);
    UIAlertAction *confirmAlice = presenter.prompt.actions.firstObject;
    void (^confirmAliceAction)(UIAlertAction *) = [confirmAlice valueForKey:@"handler"];
    presenter.prompt = nil;
    confirmAliceAction(confirmAlice);
    CHECK(manager.starts == 4 && completions == 9 && result);

    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:bobParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil);
    UIAlertAction *cancelBob = presenter.prompt.actions.lastObject;
    void (^cancelBobAction)(UIAlertAction *) = [cancelBob valueForKey:@"handler"];
    presenter.prompt = nil;
    cancelBobAction(cancelBob);
    CHECK(manager.starts == 4 && completions == 10 && !result);

    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:aliceParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil);
    UIAlertAction *confirmAlice2 = presenter.prompt.actions.firstObject;
    void (^confirmAlice2Action)(UIAlertAction *) = [confirmAlice2 valueForKey:@"handler"];
    presenter.prompt = nil;
    confirmAlice2Action(confirmAlice2);
    CHECK(manager.starts == 5 && completions == 11 && result);

    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:aliceNewCall completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil);
    UIAlertAction *cancelAliceNew = presenter.prompt.actions.lastObject;
    void (^cancelAliceNewAction)(UIAlertAction *) = [cancelAliceNew valueForKey:@"handler"];
    presenter.prompt = nil;
    cancelAliceNewAction(cancelAliceNew);
    CHECK(manager.starts == 5 && completions == 12 && !result);

    // Backgrounding must clear any armed bypass window.
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:aliceParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    UIAlertAction *confirmAlice3 = presenter.prompt.actions.firstObject;
    void (^confirmAlice3Action)(UIAlertAction *) = [confirmAlice3 valueForKey:@"handler"];
    presenter.prompt = nil;
    confirmAlice3Action(confirmAlice3);
    CHECK(manager.starts == 6 && completions == 13 && result);
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    settleMainQueue();
    method_setImplementation(sharedApplication, fixtureApplication);
    [manager attemptOutgoingVoiceCallWithParams:aliceParams completion:completion];
    settleMainQueue();
    method_setImplementation(sharedApplication, originalApplication);
    CHECK(presenter.prompt != nil);
    UIAlertAction *cancelAfterBG = presenter.prompt.actions.lastObject;
    void (^cancelAfterBGAction)(UIAlertAction *) = [cancelAfterBG valueForKey:@"handler"];
    presenter.prompt = nil;
    cancelAfterBGAction(cancelAfterBG);
    CHECK(manager.starts == 6 && completions == 14 && !result);

    imp_removeBlock(fixtureApplication);
    [settings setValue:@NO forKey:@"callConfirm"];
    [manager attemptOutgoingVoiceCallWithParams:params completion:completion];
    CHECK(manager.starts == 7 && completions == 15 && result);
    puts("PASS Call Guard isolates recipients, groups, callRandomID, background clears and dismissing modal skip");
    return 0;
}

static int checkAntiRevoke(id settings) {
    [settings setValue:@YES forKey:@"antiRevoke"];
    WAChatStorage *storage = [WAChatStorage new];
    WAMessage *incoming = [WAMessage new];
    incoming.uniqueKey = @"chat1|stanza-incoming-1";
    incoming.stanzaID = @"stanza-incoming-1";
    incoming.chatJID = @"12345@s.whatsapp.net";
    incoming.text = @"Original untouched text";
    incoming.isFromMe = NO;

    [storage revokeIncomingMessage:incoming updatedStanzaID:nil outOfOrder:NO revokeDate:[NSDate date] deferAction:nil];
    CHECK(storage.revokedCount == 0);
    CHECK([incoming.text isEqualToString:@"Original untouched text"]);

    WAMessage *outgoing = [WAMessage new];
    outgoing.uniqueKey = @"chat1|stanza-outgoing-1";
    outgoing.text = @"My own message";
    outgoing.isFromMe = YES;
    [storage revokeIncomingMessage:outgoing updatedStanzaID:nil outOfOrder:NO revokeDate:[NSDate date] deferAction:nil];
    CHECK(storage.revokedCount == 1);

    WAMessageBubbleTableViewCell *cell = [[WAMessageBubbleTableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"msg"];
    cell.frame = CGRectMake(0, 0, 320, 64);
    cell.contentView.frame = cell.bounds;
    UIView *bubble = [[UIView alloc] initWithFrame:CGRectMake(12, 6, 180, 50)];
    cell.containerView = bubble;
    [cell.contentView addSubview:bubble];

    WAChatCellData *cellData = [WAChatCellData new];
    cellData.messages = @[incoming];
    cell.cellData = cellData;
    [cell layoutSubviews];
    UIView *badge = [cell.contentView viewWithTag:88412];
    CHECK(badge && !badge.hidden);

    [cell prepareForReuse];
    CHECK(badge.hidden);

    WAChatCellData *otherData = [WAChatCellData new];
    otherData.messages = @[outgoing];
    cell.cellData = otherData;
    [cell layoutSubviews];
    CHECK(badge.hidden);

    cell.cellData = cellData;
    [cell layoutSubviews];
    CHECK(!badge.hidden);
    [settings setValue:@NO forKey:@"antiRevoke"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    settleMainQueue();
    CHECK(badge.hidden);

    // A cell first laid out while antiRevoke is OFF must still be tracked so toggling ON badges it immediately.
    WAMessageBubbleTableViewCell *lateCell = [[WAMessageBubbleTableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"msg2"];
    lateCell.frame = CGRectMake(0, 0, 320, 64);
    lateCell.contentView.frame = lateCell.bounds;
    UIView *lateBubble = [[UIView alloc] initWithFrame:CGRectMake(12, 6, 180, 50)];
    lateCell.containerView = lateBubble;
    [lateCell.contentView addSubview:lateBubble];
    lateCell.cellData = cellData;
    [lateCell layoutSubviews];
    CHECK([lateCell.contentView viewWithTag:88412] == nil);
    [settings setValue:@YES forKey:@"antiRevoke"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    settleMainQueue();
    UIView *lateBadge = [lateCell.contentView viewWithTag:88412];
    CHECK(lateBadge && !lateBadge.hidden);

    // Flush revoked store via background notification and confirm it is excluded from backups.
    NSString *revokedPath = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"WAImmortal/revoked_messages.plist"];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    CHECK(waitForCondition(2.0, ^BOOL{
        return [[NSFileManager defaultManager] fileExistsAtPath:revokedPath];
    }));
    NSNumber *excluded = nil;
    CHECK([[NSURL fileURLWithPath:revokedPath] getResourceValue:&excluded forKey:NSURLIsExcludedFromBackupKey error:nil] && excluded.boolValue);
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];

    puts("PASS Anti-Revoke preserves original text, draws non-mutating Deleted badge and excludes store from backups");
    return 0;
}

static int checkReceiptChoices(id settings, WATestReceiptMessage *first, WATestReceiptMessage *second) {
    XMPPConnectionMain *conn = [XMPPConnectionMain new];
    conn.userContext = [NSObject new];
    conn.loggedIn = YES;
    WAMessageSender *sender = [WAMessageSender new];
    sender.userContext = conn.userContext;
    UITableViewController *vc = [NSClassFromString(@"WAImmortalSettingsViewController") new];
    CHECK(vc);
    __block UIAlertController *prompt = nil;
    Method present = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
    IMP capture = imp_implementationWithBlock(^(id receiver, UIViewController *modal, BOOL anim, void (^done)(void)) {
        prompt = (UIAlertController *)modal;
    });
    IMP original = method_setImplementation(present, capture);
    @try {
        [settings setValue:@YES forKey:@"manualBlueTicks"];
        [settings setValue:@NO forKey:@"sendHaptics"];
        SEL showStatus = NSSelectorFromString(@"showHookStatusDetails");
        ((void (*)(id, SEL))objc_msgSend)(vc, showStatus);
        NSString *target = @"XMPPConnectionMain.sendReadReceiptsForMessagesIfNeeded:";
        CHECK([[prompt.message componentsSeparatedByString:@"\n"] containsObject:target]);
        [conn sendReadReceiptsForMessagesIfNeeded:@[first, second]];
        ((void (*)(id, SEL))objc_msgSend)(vc, showStatus);
        CHECK(prompt && ![[prompt.message componentsSeparatedByString:@"\n"] containsObject:target]);
        puts("PASS Hook Status moves a real callback out of the idle list");
        prompt = nil;
        UISwitch *toggle = [UISwitch new];
        toggle.tag = 102;
        void (^turnOff)(void) = ^{
            toggle.on = NO;
            ((void (*)(id, SEL, id))objc_msgSend)(vc, NSSelectorFromString(@"switchChanged:"), toggle);
        };
        turnOff();
        CHECK(toggle.on && prompt.actions.count == 3 && !conn.submitted.count);
        CHECK([prompt.actions[2] style] == UIAlertActionStyleCancel);
        // Dismissing the prompt without choosing Send or Discard leaves the queue intact.
        prompt = nil;
        CHECK([[settings valueForKey:@"manualBlueTicks"] boolValue]);
        ((void (*)(id, SEL))objc_msgSend)(vc, NSSelectorFromString(@"performResetToDefaults"));
        CHECK(prompt.actions.count == 3 && ![[settings valueForKey:@"sendHaptics"] boolValue]);
        UIAlertAction *discard = prompt.actions[1];
        CHECK(discard.style == UIAlertActionStyleDestructive);
        void (^drop)(UIAlertAction *) = [discard valueForKey:@"handler"];
        CHECK(drop);
        drop(discard);
        settleMainQueue();
        CHECK([[settings valueForKey:@"sendHaptics"] boolValue]);
        CHECK(![[settings valueForKey:@"manualBlueTicks"] boolValue] && !conn.submitted.count);
        [settings setValue:@YES forKey:@"manualBlueTicks"];
        [settings setValue:@NO forKey:@"sendHaptics"];
        [sender sendMessage:first];
        settleMainQueue();
        CHECK(!conn.submitted.count);
        [conn sendReadReceiptsForMessagesIfNeeded:@[first, second]];
        prompt = nil;
        turnOff();
        CHECK(prompt.actions.count == 3);
        UIAlertAction *send = prompt.actions.firstObject;
        void (^submit)(UIAlertAction *) = [send valueForKey:@"handler"];
        CHECK(submit);
        submit(send);
        settleMainQueue();
        CHECK(![[settings valueForKey:@"manualBlueTicks"] boolValue]);
        CHECK(conn.submitted.count == 2 && [conn.submitted containsObject:first.objectID] && [conn.submitted containsObject:second.objectID]);
        puts("PASS Receipt switch and reset wait for a decision, discard clears the queue and send submits both chats");
    } @finally {
        method_setImplementation(present, original);
        imp_removeBlock(capture);
    }
    return 0;
}

static int checkReceiptEdges(id settings, WATestReceiptMessage *first) {
    NSEntityDescription *entity = first.entity;
    NSManagedObjectContext *context = first.managedObjectContext;
    WATestReceiptMessage *another = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:context];
    another.chatJID = @"another-chat";
    CHECK([context save:nil]);
    CHECK(checkReceiptChoices(settings, first, another) == 0);
    [settings setValue:@YES forKey:@"manualBlueTicks"];
    XMPPConnectionMain *busy = [XMPPConnectionMain new];
    busy.userContext = [NSObject new];
    busy.loggedIn = YES;
    WATestReceiptMessage *detached = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:nil];
    detached.chatJID = @"detached";
    WATestReceiptMessage *unknown = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:nil];
    [busy sendReadReceiptsForMessagesIfNeeded:@[detached, unknown]];
    CHECK(!busy.submitted.count);
    NSMutableArray *batch = [NSMutableArray array];
    for (NSUInteger i = 0; i < 500; ++i) {
        WATestReceiptMessage *item = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:context];
        item.chatJID = first.chatJID;
        [batch addObject:item];
    }
    CHECK([context save:nil]);
    [busy sendReadReceiptsForMessagesIfNeeded:batch];
    WAMessageSender *busySender = [WAMessageSender new];
    busySender.userContext = busy.userContext;
    [busySender sendMessage:first];
    [busy sendReadReceiptsForMessagesIfNeeded:@[first]];
    CHECK(!busy.submitted.count);
    settleMainQueue();
    CHECK(busy.submitted.count == 500 && ![busy.submitted containsObject:first.objectID]);
    puts("PASS Detached, unidentified and overflow receipts stay private during a 500-message flush");

    return 0;
}

static int checkManualReceipts(id settings, BOOL privacy) {
    NSEntityDescription *entity = [NSEntityDescription new];
    entity.name = @"ReceiptMessage";
    entity.managedObjectClassName = NSStringFromClass(WATestReceiptMessage.class);
    NSAttributeDescription *jid = [NSAttributeDescription new];
    jid.name = @"chatJID";
    jid.attributeType = NSStringAttributeType;
    entity.properties = @[jid];
    NSManagedObjectModel *model = [NSManagedObjectModel new];
    model.entities = @[entity];
    NSPersistentStoreCoordinator *store = [[NSPersistentStoreCoordinator alloc] initWithManagedObjectModel:model];
    CHECK([store addPersistentStoreWithType:NSInMemoryStoreType configuration:nil URL:nil options:nil error:nil]);
    NSManagedObjectContext *context = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSMainQueueConcurrencyType];
    context.persistentStoreCoordinator = store;
    WATestReceiptMessage *first = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:context];
    WATestReceiptMessage *second = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:context];
    first.chatJID = @"same-chat";
    second.chatJID = first.chatJID;
    CHECK([context save:nil] && !first.objectID.isTemporaryID && !second.objectID.isTemporaryID);

    if (privacy) CHECK(checkReceiptEdges(settings, first) == 0);
    XMPPConnectionMain *primary = [XMPPConnectionMain new];
    primary.userContext = [NSObject new];
    primary.loggedIn = YES;
    XMPPConnectionMain *other = [XMPPConnectionMain new];
    other.userContext = [NSObject new];
    other.loggedIn = YES;
    WAMessageSender *sender = [WAMessageSender new];
    sender.userContext = primary.userContext;
    [settings setValue:@YES forKey:@"manualBlueTicks"];
    [primary sendReadReceiptsForMessagesIfNeeded:@[first]];
    [primary sendReadReceiptsForMessagesIfNeeded:@[first] peripheralDeviceOrigin:nil];
    [other sendReadReceiptsForMessagesIfNeeded:@[second]];
    CHECK(!primary.submitted.count && !other.submitted.count);
    primary.loggedIn = NO;
    [sender sendMessage:first];
    settleMainQueue();
    CHECK(!primary.submitted.count && !other.submitted.count);
    primary.loggedIn = YES;
    [sender sendMessage:first];
    [sender sendMessage:first];
    settleMainQueue();
    CHECK([primary.submitted isEqualToArray:@[first.objectID]] && !other.submitted.count);

    [context deleteObject:second];
    CHECK([context save:nil]);
    sender.userContext = other.userContext;
    [sender sendMessage:first];
    settleMainQueue();
    CHECK(!other.submitted.count);
    [settings setValue:@NO forKey:@"manualBlueTicks"];

    // Queued receipts whose transient MOC deallocates before reply must still match and flush
    // via a sibling MOC on the same NSPersistentStoreCoordinator.
    NSPersistentStoreCoordinator *coordStore = [[NSPersistentStoreCoordinator alloc] initWithManagedObjectModel:model];
    CHECK([coordStore addPersistentStoreWithType:NSInMemoryStoreType configuration:nil URL:nil options:nil error:nil]);
    XMPPConnectionMain *coordConn = [XMPPConnectionMain new];
    coordConn.loggedIn = YES;
    WAMessageSender *coordSender = [WAMessageSender new];
    [settings setValue:@YES forKey:@"manualBlueTicks"];
    __block NSManagedObjectID *transientMsgID = nil;
    __weak NSManagedObjectContext *weakTransientCtx = nil;
    @autoreleasepool {
        NSManagedObjectContext *transientCtx = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSPrivateQueueConcurrencyType];
        transientCtx.persistentStoreCoordinator = coordStore;
        weakTransientCtx = transientCtx;
        __block WATestReceiptMessage *incoming = nil;
        __block BOOL saved = NO;
        [transientCtx performBlockAndWait:^{
            incoming = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:transientCtx];
            incoming.chatJID = @"transient-chat";
            saved = [transientCtx save:nil];
            transientMsgID = incoming.objectID;
        }];
        CHECK(saved && transientMsgID && !transientMsgID.isTemporaryID);
        [coordConn sendReadReceiptsForMessagesIfNeeded:@[incoming]];
        incoming = nil;
    }
    settleMainQueue();
    CHECK(weakTransientCtx == nil && !coordConn.submitted.count);
    NSManagedObjectContext *replyCtx = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSMainQueueConcurrencyType];
    replyCtx.persistentStoreCoordinator = coordStore;
    WATestReceiptMessage *replyMsg = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:replyCtx];
    replyMsg.chatJID = @"transient-chat";
    CHECK([replyCtx save:nil]);
    [coordSender sendMessage:replyMsg];
    settleMainQueue();
    CHECK([coordConn.submitted isEqualToArray:@[transientMsgID]]);
    [settings setValue:@NO forKey:@"manualBlueTicks"];

    // Turning Manual Blue Ticks off with no sibling MOC must create a private-queue context from the coordinator.
    NSPersistentStoreCoordinator *toggleStore = [[NSPersistentStoreCoordinator alloc] initWithManagedObjectModel:model];
    CHECK([toggleStore addPersistentStoreWithType:NSInMemoryStoreType configuration:nil URL:nil options:nil error:nil]);
    XMPPConnectionMain *toggleConn = [XMPPConnectionMain new];
    toggleConn.loggedIn = YES;
    [settings setValue:@YES forKey:@"manualBlueTicks"];
    __block NSManagedObjectID *toggleMsgID = nil;
    __weak NSManagedObjectContext *weakToggleCtx = nil;
    @autoreleasepool {
        NSManagedObjectContext *toggleCtx = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSPrivateQueueConcurrencyType];
        toggleCtx.persistentStoreCoordinator = toggleStore;
        weakToggleCtx = toggleCtx;
        __block WATestReceiptMessage *incoming = nil;
        __block BOOL saved = NO;
        [toggleCtx performBlockAndWait:^{
            incoming = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:toggleCtx];
            incoming.chatJID = @"toggle-off-chat";
            saved = [toggleCtx save:nil];
            toggleMsgID = incoming.objectID;
        }];
        CHECK(saved && toggleMsgID && !toggleMsgID.isTemporaryID);
        [toggleConn sendReadReceiptsForMessagesIfNeeded:@[incoming]];
        incoming = nil;
    }
    settleMainQueue();
    CHECK(weakToggleCtx == nil && !toggleConn.submitted.count);
    [settings setValue:@NO forKey:@"manualBlueTicks"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"manualBlueTicks"}];
    settleMainQueue();
    CHECK([toggleConn.submitted isEqualToArray:@[toggleMsgID]]);

    // Legacy confinement-queue contexts must not crash when flushing receipts.
    [settings setValue:@YES forKey:@"manualBlueTicks"];
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSManagedObjectContext *confinementCtx = [[NSManagedObjectContext alloc] initWithConcurrencyType:NSConfinementConcurrencyType];
#pragma clang diagnostic pop
    confinementCtx.persistentStoreCoordinator = store;
    WATestReceiptMessage *confinementMsg = [[WATestReceiptMessage alloc] initWithEntity:entity insertIntoManagedObjectContext:confinementCtx];
    confinementMsg.chatJID = @"confinement-chat";
    CHECK([confinementCtx save:nil] && !confinementMsg.objectID.isTemporaryID);
    [primary sendReadReceiptsForMessagesIfNeeded:@[confinementMsg]];
    [settings setValue:@NO forKey:@"manualBlueTicks"];
    [primary sendReadReceiptsForMessagesIfNeeded:@[]];
    [sender sendMessage:confinementMsg];
    puts("PASS Manual Blue Ticks deduplicates receipts, flushes via coordinator fallback, retains while logged out and isolates connections");
    return 0;
}

@interface WATestReloadTableView : UITableView
@property NSUInteger reloadCount;
@end
@implementation WATestReloadTableView
- (void)reloadData {
    self.reloadCount++;
    [super reloadData];
}
@end

@interface WAAIFloatingActionButton : UIView
@end
@implementation WAAIFloatingActionButton
@end

@interface WASettingsViewController : UIViewController
@property (nonatomic, strong) UITableView *tableView;
@end
@implementation WASettingsViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) style:UITableViewStyleGrouped];
    [self.view addSubview:self.tableView];
}
@end

@interface WAChatListViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) WATestReloadTableView *tableView;
@property BOOL hasArchived;
@property NSUInteger metaAISetupCount;
- (BOOL)shouldShowArchivedChatsRow;
- (void)setupMetaAIFloatingButton;
@end
@interface WATestCallInfoViewController : UIViewController
@end
@implementation WATestCallInfoViewController
@end
@interface UITabBarController (WATestCategory)
- (void)wa_setViewControllers:(NSArray *)viewControllers selectedIndex:(NSUInteger)selectedIndex;
@end
@implementation UITabBarController (WATestCategory)
- (void)wa_setViewControllers:(NSArray *)viewControllers selectedIndex:(NSUInteger)selectedIndex {
    [self setViewControllers:viewControllers animated:NO];
    self.selectedIndex = selectedIndex;
}
@end

@interface WATabBarController : UITabBarController
@end
@implementation WATabBarController
@end
@interface WAStatusUpdatesViewController : UIViewController
@end
@implementation WAStatusUpdatesViewController
@end
@interface WAUpdatesOnlyViewController : UIViewController
@end
@implementation WAUpdatesOnlyViewController
@end
@implementation WAChatListViewController
- (instancetype)init {
    if ((self = [super init])) _hasArchived = YES;
    return self;
}
- (BOOL)shouldShowArchivedChatsRow { return self.hasArchived; }
- (void)setupMetaAIFloatingButton { self.metaAISetupCount++; }
- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView = [[WATestReloadTableView alloc] initWithFrame:CGRectMake(0, 0, 320, 480) style:UITableViewStylePlain];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    [self.view addSubview:self.tableView];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 23; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 3) return 1;
    if (section == 18) return 5;
    return 0;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    return [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"c"];
}
- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 24.0f; }
- (CGFloat)tableView:(UITableView *)tableView estimatedHeightForHeaderInSection:(NSInteger)section { return 24.0f; }
- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    UIView *v = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 24)];
    v.tag = 77;
    return v;
}
@end

static int checkFullFeatures(void) {
    Class settingsClass = NSClassFromString(@"WAImmortalSettings");
    id settings = [(Class<WATestSettings>)settingsClass sharedSettings];
    // Keep simulated preference changes in this process.
    method_setImplementation(class_getInstanceMethod(settingsClass, @selector(saveSettings)),
                             imp_implementationWithBlock(^(id object) {}));
    // Verify loadSettings clamps out-of-range persisted indices.
    {
        Method intForKey = class_getInstanceMethod(NSUserDefaults.class, @selector(integerForKey:));
        IMP origIntForKey = method_getImplementation(intForKey);
        Method objForKey = class_getInstanceMethod(NSUserDefaults.class, @selector(objectForKey:));
        IMP origObjForKey = method_getImplementation(objForKey);
        IMP nonNilStore = imp_implementationWithBlock(^id(id receiver, NSString *key) {
            return @YES;
        });
        IMP badIntStore = imp_implementationWithBlock(^NSInteger(id receiver, NSString *key) {
            return 99;
        });
        method_setImplementation(objForKey, nonNilStore);
        method_setImplementation(intForKey, badIntStore);
        id clampedSettings = [settingsClass new];
        ((void (*)(id, SEL))objc_msgSend)(clampedSettings, NSSelectorFromString(@"loadSettings"));
        method_setImplementation(objForKey, origObjForKey);
        method_setImplementation(intForKey, origIntForKey);
        imp_removeBlock(nonNilStore);
        imp_removeBlock(badIntStore);
        CHECK([[clampedSettings valueForKey:@"archivedChatsPosition"] integerValue] == 0);
        CHECK([[clampedSettings valueForKey:@"spoofProfile"] integerValue] == 0);
    }
    // New installs (empty defaults store) default server-limited overrides to OFF.
    {
        Method objForKey = class_getInstanceMethod(NSUserDefaults.class, @selector(objectForKey:));
        IMP origObjForKey = method_getImplementation(objForKey);
        IMP emptyStore = imp_implementationWithBlock(^id(id receiver, NSString *key) {
            return [key isEqualToString:@"_migratedFromStandardDefaults"] ? @YES : nil;
        });
        method_setImplementation(objForKey, emptyStore);
        id freshSettings = [settingsClass new];
        ((void (*)(id, SEL))objc_msgSend)(freshSettings, NSSelectorFromString(@"loadSettings"));
        method_setImplementation(objForKey, origObjForKey);
        imp_removeBlock(emptyStore);
        CHECK(![[freshSettings valueForKey:@"unlimitedPinnedChats"] boolValue]);
        CHECK(![[freshSettings valueForKey:@"bypassForwardLimit"] boolValue]);
        CHECK([[freshSettings valueForKey:@"antiRevoke"] boolValue]);
    }
    CHECK(checkStatusDownloader(settings) == 0);
    CHECK(checkChatLock(settings) == 0);

    CHECK(checkManualReceipts(settings, NO) == 0);
    CHECK(checkCallConfirm(settings) == 0);
    CHECK(checkAntiRevoke(settings) == 0);

    [settings setValue:@YES forKey:@"antiViewOnce"];
    WAMessage *voMsg = [WAMessage new];
    voMsg.realViewOnce = YES;
    voMsg.opened = YES;
    voMsg.expired = YES;
    CHECK([voMsg isViewOnce] && [voMsg isMessageViewOnce]);
    CHECK([voMsg canOpenViewOnceMessages] && ![voMsg shouldExpireViewOnceContent]);
    CHECK(![voMsg isViewOnceOpened] && ![voMsg isViewOnceExpired] && ![voMsg isExpired] && ![voMsg isPastViewOnceWindow]);
    CHECK([voMsg canSaveMedia] && [voMsg canForwardMedia]);
    [voMsg setViewOnceOpened:YES];
    [voMsg markViewOnceMessageExpiredIfPossible];
    [voMsg setViewOnceDefaultExpiration];
    [voMsg setViewOnceMessageExpirationDate:[NSDate date] postUpdateNotification:YES];
    [voMsg restoreStateFromViewOnceToEmphemeral];
    [voMsg logMessageView];
    [voMsg markMessageAsPlayedWithXMPPConnection:nil];
    [voMsg setMessageStatus:5 allowExternalSideEffects:YES allowsSendingStatusRegression:NO receiptTimestamp:nil];
    [voMsg setMessageStatus:14 allowExternalSideEffects:YES allowsSendingStatusRegression:NO receiptTimestamp:nil];
    CHECK(!voMsg.restoredToEphemeral && voMsg.loggedViews == 0 && voMsg.playedMarks == 0 && voMsg.lastMessageStatus == 0);
    // Non-opened statuses (e.g. delivered/read = 3) must still pass through on incoming view-once.
    [voMsg setMessageStatus:3 allowExternalSideEffects:YES allowsSendingStatusRegression:NO receiptTimestamp:nil];
    CHECK(voMsg.lastMessageStatus == 3);
    voMsg.viewOnceCount = @1;
    CHECK(voMsg.expirations == 0 && voMsg.viewOnceCount == nil);
    [voMsg setValue:@1 forKey:@"_viewOnceCount"];
    CHECK([[voMsg viewOnceCount] integerValue] == 0);
    NSObject *dummyMediaItem = [NSObject new];
    voMsg.mediaItem = dummyMediaItem;
    CHECK([voMsg saveableMediaItem] == dummyMediaItem);
    CHECK([voMsg isViewOnce]); // Still YES outside save contexts so viewer opens!

    // Outgoing (isFromMe) view-once messages must NOT have opened/expired/count state overridden.
    {
        WAMessage *sentVO = [WAMessage new];
        sentVO.isFromMe = YES;
        sentVO.realViewOnce = YES;
        sentVO.opened = YES;
        sentVO.expired = YES;
        CHECK(![sentVO canOpenViewOnceMessages] && [sentVO shouldExpireViewOnceContent]);
        CHECK([sentVO isViewOnceOpened] && [sentVO isViewOnceExpired]);
        [sentVO setViewOnceOpened:NO];
        CHECK(![sentVO isViewOnceOpened]);
        [sentVO setViewOnceOpened:YES];
        CHECK([sentVO isViewOnceOpened]);
        sentVO.expired = NO;
        [sentVO markViewOnceMessageExpiredIfPossible];
        CHECK([sentVO isViewOnceExpired]);
        [sentVO setViewOnceDefaultExpiration];
        [sentVO setViewOnceMessageExpirationDate:[NSDate date] postUpdateNotification:YES];
        CHECK(sentVO.expirations == 2);
        sentVO.viewOnceCount = @2;
        CHECK([[sentVO viewOnceCount] integerValue] == 2);
        WAChatStorage *sentStorage = [WAChatStorage new];
        [sentStorage deleteExpiredViewOnceContent:sentVO completion:nil];
        CHECK(sentStorage.deletedViewOnceCount == 1);
        // Mixed NSArray batch must filter out incoming view-once while letting outgoing view-once delete.
        [sentStorage deleteExpiredViewOnceContent:@[voMsg, sentVO] completion:nil];
        CHECK(sentStorage.deletedViewOnceCount == 2 &&
              [sentStorage.lastDeletedViewOnceArg isKindOfClass:[NSArray class]] &&
              [(NSArray *)sentStorage.lastDeletedViewOnceArg isEqualToArray:@[sentVO]]);
        // Outgoing view-once must still allow played status, view logging, and expiration checks.
        CHECK([sentVO isExpired] && [sentVO isPastViewOnceWindow]);
        [sentVO restoreStateFromViewOnceToEmphemeral];
        [sentVO logMessageView];
        [sentVO markMessageAsPlayedWithXMPPConnection:nil];
        [sentVO setMessageStatus:5 allowExternalSideEffects:YES allowsSendingStatusRegression:NO receiptTimestamp:nil];
        CHECK(sentVO.restoredToEphemeral && sentVO.loggedViews == 1 && sentVO.playedMarks == 1 && sentVO.lastMessageStatus == 5);
    }
    // Regular (non-view-once) disappearing messages must still expire and accept status 5.
    {
        WAMessage *ephemeralMsg = [WAMessage new];
        ephemeralMsg.realViewOnce = NO;
        ephemeralMsg.expired = YES;
        CHECK([ephemeralMsg isExpired]);
        [ephemeralMsg markMessageAsPlayedWithXMPPConnection:nil];
        [ephemeralMsg setMessageStatus:5 allowExternalSideEffects:YES allowsSendingStatusRegression:NO receiptTimestamp:nil];
        CHECK(ephemeralMsg.playedMarks == 1 && ephemeralMsg.lastMessageStatus == 5);
    }

    WABlockScreenshotViewProvider *ssProv = [[WABlockScreenshotViewProvider alloc] initWithIsProtected:YES];
    CHECK(!ssProv.isProtected);
    [ssProv setIsProtected:YES];
    CHECK(!ssProv.isProtected);

    WAViewOnceMessageViewController *voVC = [[WAViewOnceMessageViewController alloc] initWithMessage:voMsg dependencies:nil userContext:nil protectedViewController:nil];
    UINavigationController *voNav = [[UINavigationController alloc] initWithRootViewController:voVC];
    [voVC loadViewIfNeeded];
    UITextField *captureTF = [[UITextField alloc] initWithFrame:CGRectZero];
    captureTF.secureTextEntry = YES;
    [voVC.view addSubview:captureTF];
    [voVC viewWillAppear:NO];
    CHECK(voNav && voVC.navigationItem.rightBarButtonItems.count == 1 && voVC.navigationItem.rightBarButtonItems.firstObject.tag == 888778);
    CHECK(!captureTF.isSecureTextEntry);
    // Async navbar replacement by WhatsApp (e.g. after NUX dismissal) must keep our pinned Save bar button!
    UIBarButtonItem *waButton = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemTrash target:nil action:nil];
    [voVC.navigationItem setRightBarButtonItems:@[waButton] animated:NO];
    CHECK(voVC.navigationItem.rightBarButtonItems.count == 2 && voVC.navigationItem.rightBarButtonItems.lastObject.tag == 888778);

    WAMediaBrowserViewController *mbVC = [[WAMediaBrowserViewController alloc] initWithMediaManager:nil selectedMedia:voMsg sendingWithForwardPicker:NO mediaBrowserAdditionalMenuItemsProviding:nil entryPoint:0 userContext:nil disableActionAndForward:YES restrictsMediaActions:YES];
    CHECK(!mbVC.capturedDisableAction && !mbVC.capturedRestricts);
    CHECK(![mbVC restrictsMediaActions] && ![mbVC verifyScreenshotProtection]);
    [mbVC userDidTakeScreenshot:nil];
    CHECK(mbVC.screenshotEvents == 0);
    WAMediaBrowserViewController *factoryMB = [WAMediaBrowserViewController newMediaBrowserViewControllerForMediaInMedia:voMsg sendingWithForwardPicker:NO singleMediaManager:YES mediaBrowserAdditionalMenuItemsProviding:nil entryPoint:0 userContext:nil restrictsMediaActions:YES];
    CHECK(factoryMB && !factoryMB.capturedRestricts && ![factoryMB restrictsMediaActions]);
    // Embedded Swift view-once content display VC as a child VC inside a UINavigationController must use the floating Save button (not an invisible navItem).
    {
        UIViewController *hostVC = [UIViewController new];
        UINavigationController *hostNav = [[UINavigationController alloc] initWithRootViewController:hostVC];
        _TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController *swiftVO = [_TtC23WAViewOnceMessageViewer43ViewOnceMessageContentDisplayViewController new];
        [hostVC addChildViewController:swiftVO];
        [hostVC loadViewIfNeeded];
        [swiftVO loadViewIfNeeded];
        [hostVC.view addSubview:swiftVO.view];
        [swiftVO didMoveToParentViewController:hostVC];
        [swiftVO viewDidAppear:NO];
        UIView *swiftFloat = [swiftVO.view viewWithTag:888779];
        CHECK(hostNav && swiftVO.navigationItem.rightBarButtonItems.count == 0 && swiftFloat && !swiftFloat.hidden);
    }
    [mbVC addSaveToCameraRollActionTo:nil media:voMsg isGroupSuspended:NO];
    CHECK(mbVC.maskedDuringAddSave && [voMsg isViewOnce]);
    Ivar handlerIvar = class_getInstanceVariable([mbVC.deferredSaveAction class], "_handler");
    void (^deferredHandler)(UIAction *) = handlerIvar ? object_getIvar(mbVC.deferredSaveAction, handlerIvar) : nil;
    CHECK(deferredHandler != nil);
    deferredHandler(mbVC.deferredSaveAction);
    CHECK(mbVC.maskedWhenDeferredExecuted && [voMsg isViewOnce]);
    [mbVC updateOverflowMenuItemsForMedia:voMsg];
    CHECK(mbVC.deferredWDSGroups != nil);
    mbVC.deferredWDSGroups();
    CHECK(mbVC.maskedInDeferredWDSGroups && [voMsg isViewOnce]);
    CHECK(mbVC.deferredWDSActionCallback != nil);
    mbVC.deferredWDSActionCallback();
    CHECK(mbVC.maskedInDeferredWDSCallback && [voMsg isViewOnce]);
    UINavigationController *mbNav = [[UINavigationController alloc] initWithRootViewController:mbVC];
    [mbVC loadViewIfNeeded];
    [mbVC viewWillAppear:NO];
    CHECK(mbNav && mbVC.navigationItem.rightBarButtonItems.count == 1 && mbVC.navigationItem.rightBarButtonItems.firstObject.tag == 888778);
    // Liquid Glass / floating controls mode (shouldAddActionButtonsToNavbar == NO) must unpin navbar item, show floating button, and hide in fullscreen.
    mbVC.useNavbarButtons = NO;
    [mbVC viewDidLayoutSubviews];
    UIView *floatBtn = [mbVC.view viewWithTag:888779];
    CHECK(floatBtn && !floatBtn.hidden && mbVC.navigationItem.rightBarButtonItems.count == 0);
    mbVC.fullScreen = YES;
    [mbVC viewDidLayoutSubviews];
    CHECK(floatBtn.hidden);

    WAMessage *regularMsg = [WAMessage new];
    regularMsg.realViewOnce = NO;
    // Swiping from a view-once item to a regular item in the media browser must clear the Save button.
    mbVC.fullScreen = NO;
    [mbVC updateOverflowMenuItemsForMedia:regularMsg];
    CHECK(mbVC.navigationItem.rightBarButtonItems.count == 0 && floatBtn.hidden);
    [mbVC updateOverflowMenuItemsForMedia:voMsg];
    CHECK(mbVC.navigationItem.rightBarButtonItems.count == 0 && !floatBtn.hidden);

    WAMediaBrowserViewController *regMB = [[WAMediaBrowserViewController alloc] initWithMediaManager:nil selectedMedia:regularMsg sendingWithForwardPicker:NO mediaBrowserAdditionalMenuItemsProviding:nil entryPoint:0 userContext:nil disableActionAndForward:NO restrictsMediaActions:NO];
    UINavigationController *regNav = [[UINavigationController alloc] initWithRootViewController:regMB];
    [regMB loadViewIfNeeded];
    [regMB viewWillAppear:NO];
    CHECK(regNav && regMB.navigationItem.rightBarButtonItems.count == 0);
    WAChatStorage *storage = [WAChatStorage new];
    __block BOOL deleteCompleted = NO;
    __block BOOL deleteDone = NO;
    __block BOOL deleteOnMain = NO;
    [storage deleteExpiredViewOnceContent:voMsg completion:^(BOOL ok) {
        deleteOnMain = [NSThread isMainThread];
        deleteCompleted = ok;
        deleteDone = YES;
    }];
    CHECK(waitForCondition(2.0, ^BOOL{ return deleteDone; }));
    CHECK(deleteOnMain && deleteCompleted && storage.deletedViewOnceCount == 0);

    __block BOOL errCompleted = NO;
    __block id receivedErr = [NSError errorWithDomain:@"test" code:1 userInfo:nil];
    [storage deleteExpiredViewOnceContent:voMsg completion:^(NSError *err) {
        receivedErr = err;
        errCompleted = YES;
    }];
    CHECK(waitForCondition(2.0, ^BOOL{ return errCompleted; }));
    CHECK(errCompleted && receivedErr == nil && storage.deletedViewOnceCount == 0);

    __block BOOL voidCompleted = NO;
    [storage deleteExpiredViewOnceContent:voMsg completion:^{
        voidCompleted = YES;
    }];
    CHECK(waitForCondition(2.0, ^BOOL{ return voidCompleted; }));
    CHECK(voidCompleted && storage.deletedViewOnceCount == 0);

    __block BOOL twoObjCompleted = NO;
    __block id gotObj1 = @"non-nil-1";
    __block id gotObj2 = @"non-nil-2";
    [storage deleteExpiredViewOnceContent:voMsg completion:^(id obj1, NSError *obj2) {
        gotObj1 = obj1;
        gotObj2 = obj2;
        twoObjCompleted = YES;
    }];
    CHECK(waitForCondition(2.0, ^BOOL{ return twoObjCompleted; }));
    CHECK(twoObjCompleted && gotObj1 == nil && gotObj2 == nil && storage.deletedViewOnceCount == 0);

    __block BOOL boolObjDone = NO;
    __block BOOL boolObjOk = NO;
    __block id boolObjErr = @"non-nil-err";
    [storage deleteExpiredViewOnceContent:voMsg completion:^(BOOL ok, NSError *err) {
        boolObjOk = ok;
        boolObjErr = err;
        boolObjDone = YES;
    }];
    CHECK(waitForCondition(2.0, ^BOOL{ return boolObjDone; }));
    CHECK(boolObjOk && boolObjErr == nil && storage.deletedViewOnceCount == 0);

    __block BOOL structCalled = NO;
    [storage deleteExpiredViewOnceContent:voMsg completion:^(CGRect rect) {
        (void)rect;
        structCalled = YES;
    }];
    settleMainQueue();
    CHECK(!structCalled && storage.deletedViewOnceCount == 0);

    __block BOOL fourArgCalled = NO;
    [storage deleteExpiredViewOnceContent:voMsg completion:^(id a, id b, id c, id d) {
        (void)a; (void)b; (void)c; (void)d;
        fourArgCalled = YES;
    }];
    settleMainQueue();
    CHECK(!fourArgCalled && storage.deletedViewOnceCount == 0);

    __block BOOL objRetCalled = NO;
    [storage deleteExpiredViewOnceContent:voMsg completion:^id(BOOL ok) {
        objRetCalled = YES;
        return @"ret";
    }];
    settleMainQueue();
    CHECK(!objRetCalled && storage.deletedViewOnceCount == 0);

    Class settingsVCClass = NSClassFromString(@"WAImmortalSettingsViewController");
    CHECK(settingsVCClass != Nil);
    UITableViewController *settingsVC = [settingsVCClass new];
    [settingsVC loadViewIfNeeded];
    CHECK([[settingsVC tableView:settingsVC.tableView titleForHeaderInSection:0] isEqualToString:@"Privacy"]);
    // Dark mode uses neutral charcoal instead of pitch-black OLED backgrounds.
    {
        UITraitCollection *darkTraits = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleDark];
        UIColor *bgDark = [settingsVC.tableView.backgroundColor resolvedColorWithTraitCollection:darkTraits];
        UITableViewCell *rowDark = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:0]];
        UIColor *cardDark = [rowDark.backgroundColor resolvedColorWithTraitCollection:darkTraits];
        CGFloat br = 0, bg = 0, bb = 0, ba = 0, cr = 0, cg = 0, cb = 0, ca = 0;
        CHECK([bgDark getRed:&br green:&bg blue:&bb alpha:&ba] && br > 0.08 && bg > 0.08 && bb > 0.08);
        CHECK([cardDark getRed:&cr green:&cg blue:&cb alpha:&ca] && cr > br && cg > bg && cb > bb);
    }
    CHECK([[settingsVC tableView:settingsVC.tableView titleForHeaderInSection:1] isEqualToString:@"Calls & Chats"]);
    CHECK([[settingsVC tableView:settingsVC.tableView titleForHeaderInSection:2] isEqualToString:@"Interface"]);
    UITableViewCell *lockCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:3 inSection:1]];
    CHECK([lockCell.textLabel.text isEqualToString:@"Lock All Chats"]);
    CHECK(lockCell.detailTextLabel.text.length > 0 && [lockCell.detailTextLabel.text containsString:@"when opening a conversation."]);
    UITableViewCell *channelsCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:1 inSection:2]];
    CHECK([channelsCell.textLabel.text isEqualToString:@"Hide Updates Tab"]);
    CHECK([channelsCell.detailTextLabel.text isEqualToString:@"Remove Status and Channels from the tab bar."]);
    UITableViewCell *archivedCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:3 inSection:2]];
    CHECK([archivedCell isKindOfClass:NSClassFromString(@"WAImmortalSegmentedCell")]);
    archivedCell.frame = CGRectMake(0, 0, 320, 110);
    [archivedCell setNeedsLayout];
    [archivedCell layoutIfNeeded];
    UISegmentedControl *archSeg = [archivedCell valueForKey:@"segmentedControl"];
    CHECK(archSeg && archSeg.numberOfSegments == 3 && archSeg.bounds.size.width >= 200.0);
    NSString *section1Footer = [settingsVC tableView:settingsVC.tableView titleForFooterInSection:1];
    CHECK([section1Footer containsString:@"chat-list previews"]);
    NSString *section0Footer = [settingsVC tableView:settingsVC.tableView titleForFooterInSection:0];
    CHECK([section0Footer containsString:@"force-quit"]);
    UITableViewCell *spoofCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:0 inSection:4]];
    CHECK(spoofCell.accessoryType == UITableViewCellAccessoryCheckmark);
    // Descriptor table + Custom Override + Hook Status + Reset to Defaults row check
    CHECK([settingsVC tableView:settingsVC.tableView numberOfRowsInSection:4] == 6);
    UITableViewCell *customSpoofCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:4]];
    CHECK([customSpoofCell.textLabel.text isEqualToString:@"Custom Spoof Override"]);
    UITableViewCell *hookStatusCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:4 inSection:4]];
    CHECK([hookStatusCell.textLabel.text isEqualToString:@"Hook Status"]);
    // Dynamically resolved GPBMessage-style WAPBClientPayload_UserAgent.-osVersion must not be reported missing.
    {
        __block UIAlertController *hookAlert = nil;
        Method presM = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
        IMP origPres = method_getImplementation(presM);
        IMP capPres = imp_implementationWithBlock(^(id selfVC, UIViewController *toPresent, BOOL anim, void (^comp)(void)) {
            if ([toPresent isKindOfClass:[UIAlertController class]]) hookAlert = (UIAlertController *)toPresent;
        });
        method_setImplementation(presM, capPres);
        ((void (*)(id, SEL))objc_msgSend)(settingsVC, NSSelectorFromString(@"showHookStatusDetails"));
        method_setImplementation(presM, origPres);
        imp_removeBlock(capPres);
        CHECK(hookAlert && ![hookAlert.message containsString:@"WAPBClientPayload_UserAgent.-osVersion"]);
    }
    CHECK(waimmortal_isValidSpoofOverride(@"27.3.2", @"24C105") && !waimmortal_isValidSpoofOverride(@"27", @"24C105") && !waimmortal_isValidSpoofOverride(@"27.3.2", @"bad build"));
    // Stale override (older than real OS) must show as ignored; file override must show as active and clear cleanly.
    {
        [settings setValue:@"14.0.0" forKey:@"customSpoofVersion"];
        [settings setValue:@"18A373" forKey:@"customSpoofBuild"];
        UITableViewCell *staleCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:4]];
        CHECK([staleCell.detailTextLabel.text containsString:@"Ignored"]);

        NSString *spoofFile = waimmortal_spoofOverrideFilePath();
        // Expired file override must be described as ignored (not overriding Settings) in the edit dialog.
        CHECK([@"14.0.0 18A373\n" writeToFile:spoofFile atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        __block UIAlertController *editAlert = nil;
        Method presM = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
        IMP origPres = method_getImplementation(presM);
        IMP capPres = imp_implementationWithBlock(^(id selfVC, UIViewController *toPresent, BOOL anim, void (^comp)(void)) {
            if ([toPresent isKindOfClass:[UIAlertController class]]) editAlert = (UIAlertController *)toPresent;
        });
        method_setImplementation(presM, capPres);
        ((void (*)(id, SEL))objc_msgSend)(settingsVC, NSSelectorFromString(@"editCustomSpoofOverride"));
        CHECK(editAlert && [editAlert.message containsString:@"ignored"] && ![editAlert.message containsString:@"overrides Settings"]);
        editAlert = nil;

        CHECK([@"27.3.9 24C199\n" writeToFile:spoofFile atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        UITableViewCell *fileCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:4]];
        CHECK([fileCell.detailTextLabel.text containsString:@"File override active"] && [fileCell.detailTextLabel.text containsString:@"27.3.9"]);

        ((void (*)(id, SEL))objc_msgSend)(settingsVC, NSSelectorFromString(@"editCustomSpoofOverride"));
        CHECK(editAlert && [editAlert.message containsString:@"WAImmortal.spoof"] && [editAlert.message containsString:@"overrides Settings"]);
        UIAlertAction *clearAct = nil;
        for (UIAlertAction *act in editAlert.actions) {
            if ([act.title isEqualToString:@"Clear"]) { clearAct = act; break; }
        }
        CHECK(clearAct != nil);
        void (^clearHandler)(UIAlertAction *) = [clearAct valueForKey:@"handler"];
        CHECK(clearHandler != nil);
        clearHandler(clearAct);
        method_setImplementation(presM, origPres);
        imp_removeBlock(capPres);
        CHECK(![[NSFileManager defaultManager] fileExistsAtPath:spoofFile]);
        UITableViewCell *clearedCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:2 inSection:4]];
        CHECK([clearedCell.detailTextLabel.text containsString:@"Off (using built-in table)"]);
    }
    UITableViewCell *resetCell = [settingsVC tableView:settingsVC.tableView cellForRowAtIndexPath:[NSIndexPath indexPathForRow:5 inSection:4]];
    CHECK([resetCell.textLabel.text isEqualToString:@"Reset to Defaults"]);
    [settings setValue:@YES forKey:@"unlimitedPinnedChats"];
    [settings setValue:@2 forKey:@"archivedChatsPosition"];
    [settings setValue:@1 forKey:@"spoofProfile"];
    [settings setValue:@"27.3.2" forKey:@"customSpoofVersion"];
    [settings setValue:@"24C105" forKey:@"customSpoofBuild"];
    ((void (*)(id, SEL))objc_msgSend)(settings, NSSelectorFromString(@"resetToDefaults"));
    CHECK(![[settings valueForKey:@"unlimitedPinnedChats"] boolValue]);
    CHECK([[settings valueForKey:@"archivedChatsPosition"] integerValue] == 0);
    CHECK([[settings valueForKey:@"spoofProfile"] integerValue] == 0);
    CHECK([[[settings valueForKey:@"customSpoofVersion"] description] length] == 0);
    CHECK([[[settings valueForKey:@"customSpoofBuild"] description] length] == 0);
    CHECK([[settings valueForKey:@"antiViewOnce"] boolValue]);

    // performResetToDefaults must also delete Documents/WAImmortal.spoof and prompt for restart.
    {
        NSString *spoofFile = waimmortal_spoofOverrideFilePath();
        CHECK([@"27.3.9 24C199\n" writeToFile:spoofFile atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        __block UIAlertController *resetAlert = nil;
        Method presM = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
        IMP origPres = method_getImplementation(presM);
        IMP capPres = imp_implementationWithBlock(^(id selfVC, UIViewController *toPresent, BOOL anim, void (^comp)(void)) {
            if ([toPresent isKindOfClass:[UIAlertController class]]) resetAlert = (UIAlertController *)toPresent;
        });
        method_setImplementation(presM, capPres);
        ((void (*)(id, SEL))objc_msgSend)(settingsVC, NSSelectorFromString(@"performResetToDefaults"));
        method_setImplementation(presM, origPres);
        imp_removeBlock(capPres);
        CHECK(![[NSFileManager defaultManager] fileExistsAtPath:spoofFile]);
        CHECK(resetAlert && [resetAlert.title isEqualToString:@"Restart Required"]);
    }

    // XMPP view/played receipt transport hooks + 5-arg typing state hook.
    {
        XMPPConnectionMain *xmpp = [XMPPConnectionMain new];
        WAMessage *statusMsg = [WAMessage new]; statusMsg.chatJID = @"status@broadcast";
        WAMessage *chatMsg = [WAMessage new]; chatMsg.chatJID = @"123@s.whatsapp.net";
        [settings setValue:@YES forKey:@"anonymousStatus"];
        [xmpp sendViewReceiptsForMessagesIfNeeded:@[statusMsg, chatMsg]];
        CHECK([xmpp.sentViewReceipts isEqualToArray:@[chatMsg]]);
        xmpp.sentViewReceipts = nil;
        [xmpp sendViewReceiptsForMessagesIfNeeded:@[chatMsg] isStatusReceipt:YES];
        CHECK(xmpp.sentViewReceipts.count == 0);
        [settings setValue:@NO forKey:@"anonymousStatus"];
        [xmpp sendViewReceiptsForMessagesIfNeeded:@[statusMsg] isStatusReceipt:YES];
        CHECK([xmpp.sentViewReceipts isEqualToArray:@[statusMsg]]);

        [settings setValue:@YES forKey:@"stealthVoiceNotes"];
        CHECK(![chatMsg isEligibleForPlayedReceipts] && ![chatMsg needsSendPlayedReceipt]);
        [xmpp sendPlayedReceiptsForMessages:@[chatMsg]];
        CHECK(xmpp.sentPlayedCount == 0);
        [settings setValue:@NO forKey:@"stealthVoiceNotes"];
        CHECK([chatMsg isEligibleForPlayedReceipts] && [chatMsg needsSendPlayedReceipt]);
        [xmpp sendPlayedReceiptsForMessages:@[chatMsg]];
        CHECK(xmpp.sentPlayedCount == 1);
        [settings setValue:@YES forKey:@"anonymousStatus"];
        [settings setValue:@YES forKey:@"stealthVoiceNotes"];

        WAChatManager *cm = [WAChatManager new];
        [settings setValue:@YES forKey:@"disableTyping"];
        [cm changeOutgoingChatState:1 forChatJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        [cm changeOutgoingChatState:2 forChatJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(cm.chatStateCalls == 0);
        [cm changeOutgoingChatState:0 forChatJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(cm.chatStateCalls == 1);
        [settings setValue:@NO forKey:@"disableTyping"];
        [cm changeOutgoingChatState:1 forChatJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(cm.chatStateCalls == 2);
        [settings setValue:@YES forKey:@"disableTyping"];

        // XMPPPresenceControllerMain lower-level presence & chat-state transport hooks.
        XMPPPresenceControllerMain *pres = [XMPPPresenceControllerMain new];
        [settings setValue:@YES forKey:@"freezeLastSeen"];
        [pres sendPresence];
        [pres reallySendPresenceWithNickname:@"me" presence:1];
        CHECK(pres.presenceCalls == 0);
        [settings setValue:@NO forKey:@"freezeLastSeen"];
        [pres sendPresence];
        [pres reallySendPresenceWithNickname:@"me" presence:1];
        CHECK(pres.presenceCalls == 2);

        [settings setValue:@YES forKey:@"disableTyping"];
        [pres reportChatState:1 forJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        [pres reportChatState:2 forJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(pres.chatStateCalls == 0);
        [pres reportChatState:0 forJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(pres.chatStateCalls == 1);
        [settings setValue:@NO forKey:@"disableTyping"];
        [pres reportChatState:1 forJID:@"123@s.whatsapp.net" needsChatStateUpdate:YES isMetaAIMentioned:NO mentionedAgentJID:nil];
        CHECK(pres.chatStateCalls == 2);
        [settings setValue:@YES forKey:@"disableTyping"];
        puts("PASS XMPP view/played receipt hooks, needsSendPlayedReceipt, presence and typing transport hooks");
    }

    // Check spoofProfileChanged: alert wording ("Close WhatsApp").
    {
        __block UIAlertController *capturedAlert = nil;
        Method presM = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
        IMP origPres = method_getImplementation(presM);
        IMP capPres = imp_implementationWithBlock(^(id selfVC, UIViewController *toPresent, BOOL anim, void (^comp)(void)) {
            if ([toPresent isKindOfClass:[UIAlertController class]]) capturedAlert = (UIAlertController *)toPresent;
        });
        method_setImplementation(presM, capPres);
        UISegmentedControl *profSeg = [[UISegmentedControl alloc] initWithItems:@[@"Auto", @"Safe"]];
        profSeg.selectedSegmentIndex = 0;
        ((void (*)(id, SEL, id))objc_msgSend)(settingsVC, NSSelectorFromString(@"spoofProfileChanged:"), profSeg);
        method_setImplementation(presM, origPres);
        imp_removeBlock(capPres);
        CHECK(capturedAlert && [capturedAlert.title isEqualToString:@"Restart Required"]);
        CHECK([capturedAlert.message containsString:@"reopen it manually"]);
        CHECK(capturedAlert.actions.count == 2 && [capturedAlert.actions.lastObject.title isEqualToString:@"Close WhatsApp"]);
    }

    UISegmentedControl *badSeg = [[UISegmentedControl alloc] initWithItems:@[@"A", @"B", @"C"]];
    badSeg.selectedSegmentIndex = UISegmentedControlNoSegment;
    ((void (*)(id, SEL, id))objc_msgSend)(settingsVC, NSSelectorFromString(@"archivedPositionChanged:"), badSeg);
    CHECK([[settings valueForKey:@"archivedChatsPosition"] integerValue] == 0);

    [settings setValue:@NO forKey:@"antiViewOnce"];
    CHECK([voMsg isViewOnceOpened] && [voMsg isViewOnceExpired] && [voMsg shouldExpireViewOnceContent]);
    CHECK(![voMsg canOpenViewOnceMessages] && ![voMsg canSaveMedia] && ![voMsg canForwardMedia] && ![voMsg saveableMediaItem]);
    WABlockScreenshotViewProvider *ssOff = [[WABlockScreenshotViewProvider alloc] initWithIsProtected:YES];
    CHECK(ssOff.isProtected);
    [storage deleteExpiredViewOnceContent:voMsg completion:nil];
    CHECK(storage.deletedViewOnceCount == 1);
    puts("PASS Anti-View-Once keeps view-once openable, prevents expiration/deletion and unlocks save/forward");

    // Save Profile Photos: restores share/save, disables screenshot A/B flags and guards, and avoids duplicating native navbar buttons.
    {
        [settings setValue:@YES forKey:@"saveProfilePhoto"];
        WAABProperties *ppAB = [WAABProperties new];
        CHECK(![ppAB prevent_profile_photo_screenshot] && ![ppAB ios_prevent_contact_info_profile_photo_screenshot]);

        WAPictureContainerViewControllerV3 *picContainer = [WAPictureContainerViewControllerV3 new];
        WATestProfilePicContainerView *picContainerView = [WATestProfilePicContainerView new];
        picContainerView.hasProfileImage = NO;
        picContainer.profilePictureView = picContainerView;
        CHECK(![picContainer showSharePictureButton]);
        picContainerView.hasProfileImage = YES;
        CHECK([picContainer showSharePictureButton]);
        [picContainer installProfilePictureScreenshotProtectionIfNeeded];
        [picContainer profilePictureUserDidTakeScreenshot:nil];
        CHECK(picContainer.installProtectCalls == 0 && picContainer.screenshotEvents == 0);

        _TtC21WAGroupAndContactInfo24CoverPhotoViewController *coverVC = [_TtC21WAGroupAndContactInfo24CoverPhotoViewController new];
        coverVC.isShareButtonVisible = NO;
        CHECK(coverVC.isShareButtonVisible);

        WAGroupIconViewController *iconVC = [WAGroupIconViewController controllerWithJID:@"123@s.whatsapp.net" userContext:nil isProtected:YES showSharePictureButton:NO prePopulateWithProfilePicture:nil];
        CHECK(!iconVC.isProtected && iconVC.showSharePictureButton);
        [iconVC setIsProtected:YES];
        [iconVC setShowSharePictureButton:NO];
        CHECK(!iconVC.isProtected && iconVC.showSharePictureButton);
        [iconVC addScreenshotProtectionIfNeeded];
        [iconVC addScreenRecordingProtectionIfNeeded];
        [iconVC userDidTakeScreenshot:nil];
        [iconVC showScreenshotBlockedToast];
        CHECK(![iconVC verifyScreenshotProtection]);
        CHECK(iconVC.screenshotProtectCalls == 0 && iconVC.screenRecordingProtectCalls == 0 && iconVC.screenshotEvents == 0 && iconVC.toastCalls == 0);

        // No photo yet or placeholder avatar -> no fallback Save button.
        WATestProfileImageView *placeholderIV = [WATestProfileImageView new];
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 8), YES, 1.0);
        [[UIColor grayColor] setFill];
        UIRectFill(CGRectMake(0, 0, 8, 8));
        placeholderIV.image = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        placeholderIV.isShowingPlaceholder = YES;
        iconVC.imageView = placeholderIV;
        [iconVC viewWillAppear:NO];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 0);
        iconVC.imageView = nil;

        // Photo loaded with empty navbar -> fallback Save button injected and saves to Photos when tapped.
        UIGraphicsBeginImageContextWithOptions(CGSizeMake(8, 8), YES, 1.0);
        [[UIColor greenColor] setFill];
        UIRectFill(CGRectMake(0, 0, 8, 8));
        UIImage *sampleAvatar = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        CHECK(sampleAvatar != nil);
        [iconVC updateControlsWithProfilePicture:sampleAvatar];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 1 && iconVC.navigationItem.rightBarButtonItems.firstObject.tag == 888780);

        WATestPhotoLibrary *ppLibrary = [WATestPhotoLibrary new];
        Method sharedLibM = class_getClassMethod(PHPhotoLibrary.class, @selector(sharedPhotoLibrary));
        IMP origSharedLib = method_getImplementation(sharedLibM);
        IMP mockSharedLib = imp_implementationWithBlock(^id(id cls) { return ppLibrary; });
        method_setImplementation(sharedLibM, mockSharedLib);
        UIAction *saveAct = iconVC.navigationItem.rightBarButtonItems.firstObject.primaryAction;
        CHECK(saveAct != nil);
        Ivar saveHandlerIvar = class_getInstanceVariable([saveAct class], "_handler");
        void (^saveHandler)(UIAction *) = saveHandlerIvar ? object_getIvar(saveAct, saveHandlerIvar) : nil;
        CHECK(saveHandler != nil);
        saveHandler(saveAct);
        method_setImplementation(sharedLibM, origSharedLib);
        imp_removeBlock(mockSharedLib);
        CHECK(ppLibrary.saves == 1);

        // Native rightBarButtonItem present -> fallback Save button must be removed rather than duplicated.
        UIBarButtonItem *nativeShare = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:nil action:NULL];
        iconVC.navigationItem.rightBarButtonItems = @[nativeShare, iconVC.navigationItem.rightBarButtonItems.firstObject];
        [iconVC viewDidAppear:NO];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 1 && iconVC.navigationItem.rightBarButtonItems.firstObject == nativeShare);

        // Native toolbar share button present (standalone WAGroupIconViewController) -> fallback button must not duplicate.
        iconVC.navigationItem.rightBarButtonItems = nil;
        UIAction *toolbarAct = [UIAction actionWithTitle:@"Share" image:nil identifier:nil handler:^(__kindof UIAction *a){}];
        UIBarButtonItem *nativeToolbarShare = [[UIBarButtonItem alloc] initWithPrimaryAction:toolbarAct];
        iconVC.toolbarItems = @[nativeToolbarShare];
        [iconVC viewWillAppear:NO];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 0);
        iconVC.toolbarItems = nil;

        // Toggling Save Profile Photos OFF restores original A/B flags, protection behavior, and removes fallback button.
        iconVC.navigationItem.rightBarButtonItems = nil;
        [iconVC viewWillAppear:NO];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 1 && iconVC.navigationItem.rightBarButtonItems.firstObject.tag == 888780);
        [settings setValue:@NO forKey:@"saveProfilePhoto"];
        CHECK([ppAB prevent_profile_photo_screenshot] && [ppAB ios_prevent_contact_info_profile_photo_screenshot]);
        CHECK(![picContainer showSharePictureButton]);
        coverVC.isShareButtonVisible = NO;
        CHECK(!coverVC.isShareButtonVisible);
        [picContainer installProfilePictureScreenshotProtectionIfNeeded];
        [picContainer profilePictureUserDidTakeScreenshot:nil];
        CHECK(picContainer.installProtectCalls == 1 && picContainer.screenshotEvents == 1);
        [iconVC viewWillAppear:NO];
        CHECK(iconVC.navigationItem.rightBarButtonItems.count == 0);
        WAGroupIconViewController *iconOff = [WAGroupIconViewController controllerWithJID:@"123@s.whatsapp.net" userContext:nil isProtected:YES showSharePictureButton:NO prePopulateWithProfilePicture:nil];
        CHECK(iconOff.isProtected && !iconOff.showSharePictureButton && [iconOff verifyScreenshotProtection]);
        [iconOff addScreenshotProtectionIfNeeded];
        [iconOff addScreenRecordingProtectionIfNeeded];
        [iconOff userDidTakeScreenshot:nil];
        [iconOff showScreenshotBlockedToast];
        CHECK(iconOff.screenshotProtectCalls == 1 && iconOff.screenRecordingProtectCalls == 1 && iconOff.screenshotEvents == 1 && iconOff.toastCalls == 1);
        [settings setValue:@YES forKey:@"saveProfilePhoto"];
        puts("PASS Save Profile Photos restores native share/save, disables screenshot protection and avoids duplicate buttons");
    }

    // Banner scanning must ignore NSProxy / non-object -config getters without throwing or crashing,
    // while still collapsing real OS-update banners.
    [settings setValue:@YES forKey:@"hideOSUpdateBanner"];
    UIWindow *win = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
    WATestBannerView *safeBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    [safeBanner addSubview:[[WATestProxyConfigSubview alloc] initWithFrame:CGRectZero]];
    [safeBanner addSubview:[[WATestScalarConfigSubview alloc] initWithFrame:CGRectZero]];
    [win addSubview:safeBanner];
    CHECK(!safeBanner.hidden);
    WATestBannerConfig *warnCfg = [WATestBannerConfig new];
    warnCfg.title = @"iOS update required";
    warnCfg.body = @"Update your software to protect your account.";
    WATestBannerView *warnBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    warnBanner.config = warnCfg;
    [win addSubview:warnBanner];
    CHECK(warnBanner.hidden);
    WATestBannerConfig *nfdCfg = [WATestBannerConfig new];
    nfdCfg.title = [@"iOS güncellemesi gerekli" decomposedStringWithCanonicalMapping];
    WATestBannerView *nfdBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    nfdBanner.config = nfdCfg;
    [win addSubview:nfdBanner];
    CHECK(nfdBanner.hidden);
    // Word-boundary & Russian substring false-positive checks: must NOT hide legitimate banners.
    WATestBannerConfig *fpCfg = [WATestBannerConfig new];
    fpCfg.title = @"Photo studios";
    fpCfg.body = @"Check out the latest version of our app.";
    WATestBannerView *fpBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    fpBanner.config = fpCfg;
    [win addSubview:fpBanner];
    CHECK(!fpBanner.hidden);
    WATestBannerConfig *ruFpCfg = [WATestBannerConfig new];
    ruFpCfg.title = @"Отключите или возобновите получение предложений и объявлений от этой компании.";
    WATestBannerView *ruFpBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
    ruFpBanner.config = ruFpCfg;
    [win addSubview:ruFpBanner];
    CHECK(!ruFpBanner.hidden);
    // ASCII-only boundary: CJK/curly-apostrophe/ZWNJ/NBSP/41-locale strings extracted from WhatsApp 26.44.72 must match.
    NSArray<NSString *> *extraWarnings = @[
        @"更新iOS最新版本",
        @"旧バージョンのiOSは",
        @"Instellingen > Algemeen > Software-update",
        @"Twój model telefonu nie jest już obsługiwany",
        @"WhatsApp arrêtera de prendre en charge cette version d’iOS",
        @"WhatsApp دیگر از نسخه‌های قدیمی‌تر iOS پشتیبانی نمی‌کند",
        @"Aplikace WhatsApp už nepodporuje starší verze systému iOS",
        @"Попередні версії iOS більше не підтримуються у WhatsApp",
        @"ב-WhatsApp אין יותר תמיכה בגרסאות ישנות של iOS",
        @"Η εφαρμογή WhatsApp δεν υποστηρίζει πλέον παλαιότερες εκδόσεις iOS",
        @"WhatsApp不再支援較舊的 iOS 版本",
        @"WhatsApp আর iOS-এর পুরনো ভার্সন সাপোর্ট করে না",
        @"New registrations are no longer allowed on this device. Please upgrade to a supported device or iOS version.",
        @"\u200F\u202Bشما دیگر نمی توانید روی این دستگاه تأیید شماره کنید.\u202C"
    ];
    for (NSString *sample in extraWarnings) {
        WATestBannerConfig *locCfg = [WATestBannerConfig new];
        locCfg.title = sample;
        WATestBannerView *locBanner = [[WATestBannerView alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
        locBanner.config = locCfg;
        [win addSubview:locBanner];
        CHECK(locBanner.hidden);
    }
    puts("PASS banner scan survives NSProxy/scalar -config, respects ASCII iOS word boundaries and hides 41-locale warnings");

    [settings setValue:@1 forKey:@"archivedChatsPosition"];
    WAChatListViewController *chatList = [WAChatListViewController new];
    [chatList loadViewIfNeeded];
    UIView *origFooter = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 32)];
    origFooter.tag = 55555;
    chatList.tableView.tableFooterView = origFooter;
    // Without -showAllArchivedChats the footer cannot navigate, so Bottom must keep the native row.
    CHECK(![chatList respondsToSelector:NSSelectorFromString(@"showAllArchivedChats")]);
    CHECK([chatList shouldShowArchivedChatsRow]);
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(chatList.tableView.tableFooterView == origFooter);
    __block NSUInteger showArchivedCount = 0;
    class_addMethod([WAChatListViewController class], NSSelectorFromString(@"showAllArchivedChats"),
                    imp_implementationWithBlock(^(id vc) { showArchivedCount++; }), "v@:");
    CHECK(![chatList shouldShowArchivedChatsRow]);
    [chatList.tableView reloadData];
    [chatList.tableView layoutIfNeeded];
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK([chatList tableView:chatList.tableView heightForHeaderInSection:18] == 24.0f);
    CHECK([chatList tableView:chatList.tableView heightForHeaderInSection:19] == 0.0001f);
    CHECK([chatList tableView:chatList.tableView estimatedHeightForHeaderInSection:18] == 24.0f);
    CHECK([chatList tableView:chatList.tableView estimatedHeightForHeaderInSection:22] == 0.0001f);
    CHECK([chatList tableView:chatList.tableView viewForHeaderInSection:18].tag == 77);
    CHECK([chatList tableView:chatList.tableView viewForHeaderInSection:19].tag == 0);
    // Bottom mode replaces footer with Archived footer (tag 998877); Hidden/Top must restore origFooter.
    UIView *archFooter = chatList.tableView.tableFooterView;
    CHECK(archFooter.tag == 998877);
    UIButton *archBtn = nil;
    for (UIView *sub in archFooter.subviews) {
        if ([sub isKindOfClass:[UIButton class]]) { archBtn = (UIButton *)sub; break; }
    }
    CHECK(archBtn && archBtn.isAccessibilityElement && archBtn.accessibilityLabel.length > 0 && (archBtn.accessibilityTraits & UIAccessibilityTraitButton));
    for (UIView *sub in archBtn.subviews) {
        CHECK(!sub.isAccessibilityElement);
    }
    // Tapping the replacement must actually open the archive. This harness has no UIApplication to
    // route sendActionsForControlEvents:, so fire the button's registered TouchUpInside actions directly.
    for (id target in archBtn.allTargets) {
        for (NSString *action in [archBtn actionsForTarget:target forControlEvent:UIControlEventTouchUpInside]) {
            ((void (*)(id, SEL, id))objc_msgSend)(target, NSSelectorFromString(action), archBtn);
        }
    }
    CHECK(showArchivedCount == 1);
    [settings setValue:@2 forKey:@"archivedChatsPosition"];
    CHECK([chatList tableView:chatList.tableView heightForHeaderInSection:18] == 24.0f);
    CHECK([chatList tableView:chatList.tableView heightForHeaderInSection:19] == 0.0001f);
    CHECK([chatList tableView:chatList.tableView estimatedHeightForHeaderInSection:22] == 0.0001f);
    CHECK([chatList tableView:chatList.tableView viewForHeaderInSection:19].tag == 0);
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(chatList.tableView.tableFooterView == origFooter);

    // Replacing native footer while Bottom mode is active must restore the LATEST native footer, not the older one.
    [settings setValue:@1 forKey:@"archivedChatsPosition"];
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(chatList.tableView.tableFooterView.tag == 998877);
    UIView *newerFooter = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 40)];
    newerFooter.tag = 66666;
    chatList.tableView.tableFooterView = newerFooter;
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(chatList.tableView.tableFooterView.tag == 998877);
    [settings setValue:@0 forKey:@"archivedChatsPosition"];
    ((void (*)(id, SEL))objc_msgSend)(chatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(chatList.tableView.tableFooterView == newerFooter);

    // A second chat list instance must keep independent archived state (no leaking from chatList).
    [settings setValue:@1 forKey:@"archivedChatsPosition"];
    WAChatListViewController *emptyChatList = [WAChatListViewController new];
    emptyChatList.hasArchived = NO;
    [emptyChatList loadViewIfNeeded];
    ((void (*)(id, SEL))objc_msgSend)(emptyChatList, NSSelectorFromString(@"waimmortal_updateArchivedFooter"));
    CHECK(emptyChatList.tableView.tableFooterView.tag != 998877);
    [settings setValue:@0 forKey:@"archivedChatsPosition"];
    puts("PASS Archived per-controller state, trailing empty header suppression and latest native footer restore");

    // Selective settings notifications: unrelated key must not reload chat list; archivedChatsPosition must reload.
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"archivedChatsPosition"}];
    settleMainQueue();
    chatList.tableView.reloadCount = 0;
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"sendHaptics"}];
    settleMainQueue();
    CHECK(chatList.tableView.reloadCount == 0);
    [settings setValue:@1 forKey:@"archivedChatsPosition"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"archivedChatsPosition"}];
    settleMainQueue();
    CHECK(chatList.tableView.reloadCount == 1);
    [settings setValue:@0 forKey:@"archivedChatsPosition"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"archivedChatsPosition"}];
    settleMainQueue();
    puts("PASS Selective settings notifications skip unrelated chat-list reloads");

    // Meta AI hiding must restore original visibility/alpha/interaction and run skipped setup once when disabled.
    WAAIFloatingActionButton *metaBtn = [[WAAIFloatingActionButton alloc] initWithFrame:CGRectMake(250, 400, 52, 52)];
    metaBtn.hidden = NO;
    metaBtn.alpha = 0.85;
    metaBtn.userInteractionEnabled = YES;
    [chatList.view addSubview:metaBtn];
    [settings setValue:@YES forKey:@"hideMetaAIButton"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"hideMetaAIButton"}];
    settleMainQueue();
    CHECK(metaBtn.hidden && metaBtn.alpha == 0.0 && !metaBtn.userInteractionEnabled);
    [chatList setupMetaAIFloatingButton];
    CHECK(chatList.metaAISetupCount == 0);
    [settings setValue:@NO forKey:@"hideMetaAIButton"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"hideMetaAIButton"}];
    settleMainQueue();
    CHECK(!metaBtn.hidden && fabs(metaBtn.alpha - 0.85) < 0.01 && metaBtn.userInteractionEnabled);
    CHECK(chatList.metaAISetupCount == 1);
    [metaBtn removeFromSuperview];
    // Media browser FloatingButtonHostView must not be hidden by Hide Meta AI.
    {
        Class mediaHostCls = NSClassFromString(@"_TtC25WAMediaBrowserControllers22FloatingButtonHostView");
        if (!mediaHostCls) {
            mediaHostCls = objc_allocateClassPair([UIView class], "_TtC25WAMediaBrowserControllers22FloatingButtonHostView", 0);
            if (mediaHostCls) objc_registerClassPair(mediaHostCls);
        }
        CHECK(mediaHostCls != Nil);
        UIView *mediaHost = [[mediaHostCls alloc] initWithFrame:CGRectMake(10, 10, 44, 44)];
        [settings setValue:@YES forKey:@"hideMetaAIButton"];
        [chatList.view addSubview:mediaHost];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil userInfo:@{@"key": @"hideMetaAIButton"}];
        settleMainQueue();
        CHECK(!mediaHost.hidden && mediaHost.alpha > 0.9 && mediaHost.userInteractionEnabled);
        [mediaHost removeFromSuperview];
        [settings setValue:@NO forKey:@"hideMetaAIButton"];
    }
    // Reused banner view must share collapsed state across CoreHooks.x (WDSBanner -layoutSubviews)
    // and Tweak.x (UIView -didMoveToWindow & hideOSUpdateBanner toggle restoration).
    {
        Class bannerCls = NSClassFromString(@"WDSBanner");
        CHECK(bannerCls != Nil);
        UIWindow *bannerWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
        UIView *banner = [[bannerCls alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
        UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 320, 60)];
        lbl.text = @"Update to the latest version of iOS to continue using WhatsApp";
        [banner addSubview:lbl];
        [settings setValue:@YES forKey:@"hideOSUpdateBanner"];
        [bannerWin addSubview:banner];
        // Collapse via CoreHooks.x WDSBanner -layoutSubviews
        [banner layoutSubviews];
        CHECK(banner.hidden && banner.alpha == 0.0 && banner.frame.size.height < 0.5);
        // Toggle hideOSUpdateBanner OFF -> Tweak.x waimmortal_restoreAllCollapsedBannerViews must restore it
        [settings setValue:@NO forKey:@"hideOSUpdateBanner"];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification"
                                                            object:nil
                                                          userInfo:@{@"key": @"hideOSUpdateBanner"}];
        settleMainQueue();
        CHECK(!banner.hidden && banner.alpha > 0.9 && banner.userInteractionEnabled && fabs(banner.frame.size.height - 60.0) < 0.5);
        // Re-collapse via CoreHooks.x, then reuse with non-OS text via Tweak.x -didMoveToWindow
        [settings setValue:@YES forKey:@"hideOSUpdateBanner"];
        [banner layoutSubviews];
        CHECK(banner.hidden && banner.alpha == 0.0 && banner.frame.size.height < 0.5);
        lbl.text = @"Backup complete";
        [banner didMoveToWindow];
        CHECK(!banner.hidden && banner.alpha > 0.9 && banner.userInteractionEnabled && fabs(banner.frame.size.height - 60.0) < 0.5);
        [banner removeFromSuperview];

        // Collapsing a tableHeaderView banner via didMoveToWindow/layoutSubviews must refresh UITableView header height,
        // and toggling hideOSUpdateBanner OFF -> ON must re-hide banners in tracked chatList immediately.
        UIView *hdrBanner = [[bannerCls alloc] initWithFrame:CGRectMake(0, 0, 320, 80)];
        UILabel *hdrLbl = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 320, 80)];
        hdrLbl.text = @"Update to the latest version of iOS to continue using WhatsApp";
        [hdrBanner addSubview:hdrLbl];
        [settings setValue:@NO forKey:@"hideOSUpdateBanner"];
        chatList.tableView.tableHeaderView = hdrBanner;
        [bannerWin addSubview:chatList.view];
        CHECK(!hdrBanner.hidden && fabs(chatList.tableView.tableHeaderView.frame.size.height - 80.0) < 0.5);
        [settings setValue:@YES forKey:@"hideOSUpdateBanner"];
        [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification"
                                                            object:nil
                                                          userInfo:@{@"key": @"hideOSUpdateBanner"}];
        settleMainQueue();
        CHECK(hdrBanner.hidden && hdrBanner.frame.size.height < 0.5);
        CHECK(chatList.tableView.tableHeaderView == hdrBanner && chatList.tableView.tableHeaderView.frame.size.height < 0.5);
        chatList.tableView.tableHeaderView = nil;
        [chatList.view removeFromSuperview];
    }
    puts("PASS Hide Meta AI toggle, banner tableHeaderView collapse and hideOSUpdateBanner ON/OFF sync");

    // Settings footer must preserve WhatsApp's native footer, stay idempotent and re-wrap if WhatsApp replaces it.
    WASettingsViewController *waSettings = [WASettingsViewController new];
    [waSettings loadViewIfNeeded];
    UIView *waNativeFooter1 = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 40)];
    waNativeFooter1.tag = 44444;
    waSettings.tableView.tableFooterView = waNativeFooter1;
    SEL setupSel = NSSelectorFromString(@"waimmortal_setupSettingsUI");
    ((void (*)(id, SEL))objc_msgSend)(waSettings, setupSel);
    UIView *wrapped1 = waSettings.tableView.tableFooterView;
    CHECK(wrapped1.tag == 99912 && [wrapped1.subviews containsObject:waNativeFooter1]);
    CGFloat wrapped1H = wrapped1.frame.size.height;
    CHECK(wrapped1H >= 125.0);
    ((void (*)(id, SEL))objc_msgSend)(waSettings, setupSel);
    CHECK(waSettings.tableView.tableFooterView == wrapped1);
    NSUInteger buttonCount = 0;
    UIButton *settingsCardBtn = nil;
    for (UIView *sub in wrapped1.subviews) {
        if ([sub isKindOfClass:[UIButton class]]) { buttonCount++; settingsCardBtn = (UIButton *)sub; }
    }
    CHECK(buttonCount == 1 && fabs(wrapped1.frame.size.height - wrapped1H) < 0.5);
    CHECK(settingsCardBtn && settingsCardBtn.isAccessibilityElement && (settingsCardBtn.accessibilityTraits & UIAccessibilityTraitButton) && settingsCardBtn.accessibilityHint.length > 0);
    {
        UIImageView *cardIcon = (UIImageView *)[settingsCardBtn viewWithTag:99915];
        CHECK([cardIcon isKindOfClass:[UIImageView class]] && cardIcon.image != nil && cardIcon.layer.cornerRadius > 0.0);
    }
    {
        UITraitCollection *darkTraits = [UITraitCollection traitCollectionWithUserInterfaceStyle:UIUserInterfaceStyleDark];
        UIColor *cardDark = [settingsCardBtn.backgroundColor resolvedColorWithTraitCollection:darkTraits];
        CGFloat cr = 0, cg = 0, cb = 0, ca = 0;
        CHECK([cardDark getRed:&cr green:&cg blue:&cb alpha:&ca] && cr > 0.08 && cg > 0.08 && cb > 0.08);
    }
    UIView *waNativeFooter2 = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 320, 30)];
    waNativeFooter2.tag = 44445;
    waSettings.tableView.tableFooterView = waNativeFooter2;
    ((void (*)(id, SEL))objc_msgSend)(waSettings, setupSel);
    UIView *wrapped2 = waSettings.tableView.tableFooterView;
    CHECK(wrapped2.tag == 99912 && [wrapped2.subviews containsObject:waNativeFooter2] && fabs(wrapped2.frame.size.height - (wrapped1H - 10.0)) < 0.5);
    // Shield button must append after WhatsApp's native left item so leftBarButtonItem stays unchanged.
    UIBarButtonItem *nativeSearch = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSearch target:nil action:nil];
    waSettings.navigationItem.leftBarButtonItem = nativeSearch;
    ((void (*)(id, SEL))objc_msgSend)(waSettings, setupSel);
    ((void (*)(id, SEL))objc_msgSend)(waSettings, setupSel);
    CHECK(waSettings.navigationItem.leftBarButtonItem == nativeSearch);
    CHECK(waSettings.navigationItem.leftBarButtonItems.count == 2);
    CHECK(waSettings.navigationItem.leftBarButtonItems[1].tag == 99911);
    CHECK(waSettings.navigationItem.leftBarButtonItems[1].image != nil && waSettings.navigationItem.leftBarButtonItems[1].image.renderingMode == UIImageRenderingModeAlwaysOriginal);
    puts("PASS Settings footer preserves native footer, appends shield after search, stays idempotent and wraps replacements");

    // Shake while a UITextInput is active must be ignored even when applicationSupportsShakeToEdit is NO;
    // shaking with no active text input must still present WAImmortal Settings.
    {
        [settings setValue:@YES forKey:@"shakeToOpen"];
        UIWindow *shakeWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
        WATestCallPresenter *shakeRoot = [WATestCallPresenter new];
        shakeWin.rootViewController = shakeRoot;
        UITextField *tf = [[UITextField alloc] initWithFrame:CGRectZero];
        [shakeRoot.view addSubview:tf];
        WATestLegacyApplication *shakeApp = [WATestLegacyApplication new];
        shakeApp.keyWindow = shakeWin;
        Method sharedAppM = class_getClassMethod(UIApplication.class, @selector(sharedApplication));
        IMP origSharedApp = method_getImplementation(sharedAppM);
        Method keyWinM = class_getInstanceMethod(UIWindow.class, @selector(isKeyWindow));
        IMP origKeyWin = method_getImplementation(keyWinM);
        __block UIResponder *activeResponder = tf;
        IMP fakeSharedApp = imp_implementationWithBlock(^id(id cls) { return shakeApp; });
        IMP fakeKeyWin = imp_implementationWithBlock(^BOOL(id w) { return YES; });
        class_addMethod(WATestLegacyApplication.class, @selector(applicationState), imp_implementationWithBlock(^UIApplicationState(id a) { return UIApplicationStateActive; }), "q@:");
        class_addMethod(WATestLegacyApplication.class, @selector(applicationSupportsShakeToEdit), imp_implementationWithBlock(^BOOL(id a) { return NO; }), "B@:");
        class_replaceMethod(WATestLegacyApplication.class, @selector(sendAction:to:from:forEvent:), imp_implementationWithBlock(^BOOL(id a, SEL act, id target, id sender, id event) {
            if (activeResponder && act == NSSelectorFromString(@"waimmortal_captureFirstResponder:")) {
                ((void (*)(id, SEL, id))objc_msgSend)(activeResponder, act, sender);
                return YES;
            }
            if (!activeResponder && act == NSSelectorFromString(@"waimmortal_captureFirstResponder:")) {
                method_setImplementation(sharedAppM, origSharedApp);
            }
            return NO;
        }), "B@::@@@");
        shakeWin.hidden = NO;
        method_setImplementation(sharedAppM, fakeSharedApp);
        method_setImplementation(keyWinM, fakeKeyWin);
        [shakeWin motionEnded:UIEventSubtypeMotionShake withEvent:nil];
        CHECK(shakeRoot.prompt == nil);
        activeResponder = nil;
        [shakeWin motionEnded:UIEventSubtypeMotionShake withEvent:nil];
        method_setImplementation(sharedAppM, origSharedApp);
        method_setImplementation(keyWinM, origKeyWin);
        CHECK(shakeRoot.prompt != nil);

        // Mid-dismissal child must cause Settings modal presentation to retry instead of silently dropping,
        // and presenting while Settings is already shown must not stack a duplicate sheet.
        shakeRoot.prompt = nil;
        shakeRoot.mockDismissingPresented = [WATestDismissingVC new];
        method_setImplementation(sharedAppM, fakeSharedApp);
        method_setImplementation(keyWinM, fakeKeyWin);
        [shakeWin motionEnded:UIEventSubtypeMotionShake withEvent:nil];
        method_setImplementation(sharedAppM, origSharedApp);
        method_setImplementation(keyWinM, origKeyWin);
        CHECK(shakeRoot.prompt == nil);
        shakeRoot.mockDismissingPresented = nil;
        CHECK(waitForCondition(0.6, ^BOOL{ return shakeRoot.prompt != nil; }));

        // Rapid double-tap on WASettingsViewController while already showing Settings must not stack a second sheet.
        UIViewController *presentedSettingsNav = (UIViewController *)shakeRoot.prompt;
        shakeRoot.prompt = nil;
        shakeRoot.mockDismissingPresented = presentedSettingsNav; // presentedViewController returns settings nav (not dismissing)
        // Use a non-dismissing nav directly via a lightweight presenter check:
        UIViewController *navHost = [UIViewController new];
        UINavigationController *shownNav = (UINavigationController *)presentedSettingsNav;
        UIWindow *dupWin = [[UIWindow alloc] initWithFrame:CGRectMake(0, 0, 320, 480)];
        dupWin.rootViewController = navHost;
        [dupWin addSubview:shownNav.view];
        __block NSUInteger dupPresents = 0;
        Method presM = class_getInstanceMethod(UIViewController.class, @selector(presentViewController:animated:completion:));
        IMP origPres = method_getImplementation(presM);
        IMP cntPres = imp_implementationWithBlock(^(id selfVC, UIViewController *toPresent, BOOL anim, void (^comp)(void)) { dupPresents++; });
        method_setImplementation(presM, cntPres);
        ((void (*)(id, SEL))objc_msgSend)(waSettings, NSSelectorFromString(@"waimmortal_openSettingsModal"));
        method_setImplementation(presM, origPres);
        imp_removeBlock(cntPres);
        [shownNav.view removeFromSuperview];
        dupWin.rootViewController = nil;
        shakeRoot.mockDismissingPresented = nil;
        CHECK(dupPresents == 0);

        imp_removeBlock(fakeSharedApp);
        imp_removeBlock(fakeKeyWin);
        puts("PASS Shake/button Settings modal ignores typing, retries mid-dismissal and prevents duplicate stacking");
    }

    // Pushing a *Call* VC inside the Chats navigation stack must not misclassify Chats as the Calls tab.
    [settings setValue:@YES forKey:@"hideChannelsTab"];
    WAChatListViewController *rootChat = [WAChatListViewController new];
    UINavigationController *chatsNav = [[UINavigationController alloc] initWithRootViewController:rootChat];
    chatsNav.tabBarItem.title = @"Main";
    [chatsNav pushViewController:[WATestCallInfoViewController new] animated:NO];
    WAStatusUpdatesViewController *updatesRoot = [WAStatusUpdatesViewController new];
    UINavigationController *updatesNav = [[UINavigationController alloc] initWithRootViewController:updatesRoot];
    WAUpdatesOnlyViewController *updatesOnlyRoot = [WAUpdatesOnlyViewController new];
    UINavigationController *updatesOnlyNav = [[UINavigationController alloc] initWithRootViewController:updatesOnlyRoot];
    WATabBarController *tabs = [WATabBarController new];
    tabs.viewControllers = @[chatsNav, updatesNav, updatesOnlyNav];
    CHECK(tabs.viewControllers.count == 1 && tabs.viewControllers.firstObject == chatsNav);

    // Non-English tab-title fallbacks across all 41 WhatsApp locales (including Persian ZWNJ & CJK).
    [settings setValue:@YES forKey:@"hideCommunitiesTab"];
    UIViewController *frChats = [UIViewController new];
    frChats.tabBarItem.title = @"Discussions";
    UIViewController *deUpdates = [UIViewController new];
    deUpdates.tabBarItem.title = @"Aktuelles";
    UIViewController *faUpdates = [UIViewController new];
    faUpdates.tabBarItem.title = @"به‌روزرسانی‌ها";
    UIViewController *jaComm = [UIViewController new];
    jaComm.tabBarItem.title = @"コミュニティ";
    UIViewController *jaCalls = [UIViewController new];
    jaCalls.tabBarItem.title = @"通話";
    tabs.viewControllers = @[frChats, deUpdates, faUpdates, jaComm, jaCalls];
    CHECK(tabs.viewControllers.count == 2 && tabs.viewControllers[0] == frChats && tabs.viewControllers[1] == jaCalls);

    // Hidden-tab index mapping: wa_setViewControllers:selectedIndex: maps unfiltered indices,
    // out-of-range setSelectedIndex: maps via original tab list, and in-range user taps pass through untouched.
    {
        [settings setValue:@YES forKey:@"hideChannelsTab"];
        [settings setValue:@NO forKey:@"hideCommunitiesTab"];
        UIViewController *tUpdates = [UIViewController new]; tUpdates.tabBarItem.title = @"Updates";
        UIViewController *tCalls = [UIViewController new]; tCalls.tabBarItem.title = @"Calls";
        UIViewController *tComm = [UIViewController new]; tComm.tabBarItem.title = @"Communities";
        UIViewController *tChats = [UIViewController new]; tChats.tabBarItem.title = @"Chats";
        UIViewController *tSettings = [UIViewController new]; tSettings.tabBarItem.title = @"Settings";
        NSArray *allTabs = @[tUpdates, tCalls, tComm, tChats, tSettings];

        [tabs viewDidAppear:NO]; // Mark initial cold-start tab selection complete.
        [tabs wa_setViewControllers:allTabs selectedIndex:3];
        CHECK(tabs.viewControllers.count == 4 && tabs.selectedIndex == 2 && tabs.selectedViewController == tChats);

        [tabs wa_setViewControllers:allTabs selectedIndex:4];
        CHECK(tabs.selectedIndex == 3 && tabs.selectedViewController == tSettings);

        [tabs wa_setViewControllers:allTabs selectedIndex:0];
        CHECK(tabs.selectedIndex == 2 && tabs.selectedViewController == tChats);

        // Out-of-range index from unfiltered layout maps to Settings (not Chats).
        tabs.selectedIndex = 4;
        CHECK(tabs.selectedIndex == 3 && tabs.selectedViewController == tSettings);

        // In-range visible tab tap (index 0 = Calls) must NOT be remapped.
        tabs.selectedIndex = 0;
        CHECK(tabs.selectedIndex == 0 && tabs.selectedViewController == tCalls);
    }

    [settings setValue:@NO forKey:@"hideChannelsTab"];
    [settings setValue:@NO forKey:@"hideCommunitiesTab"];
    puts("PASS Tab classification, 41-locale title fallbacks and hidden-tab index mapping");
    return 0;
}

static int checkCorruptRevokedStore(void) {
    Class settingsClass = NSClassFromString(@"WAImmortalSettings");
    id settings = [(Class<WATestSettings>)settingsClass sharedSettings];
    [settings setValue:@YES forKey:@"antiRevoke"];

    NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    NSString *revokedPath = [[appSupport stringByAppendingPathComponent:@"WAImmortal"] stringByAppendingPathComponent:@"revoked_messages.plist"];
    NSString *corruptPath = [revokedPath stringByAppendingString:@".corrupt"];
    NSData *corruptBytes = [@"CORRUPT_STORE_DO_NOT_CLOBBER" dataUsingEncoding:NSUTF8StringEncoding];

    // Wait for startup preload to quarantine the readable corrupt plist.
    CHECK(waitForCondition(2.0, ^BOOL{
        NSData *quarantined = [NSData dataWithContentsOfFile:corruptPath];
        return [quarantined isEqualToData:corruptBytes];
    }));

    WAChatStorage *storage = [WAChatStorage new];
    WAMessage *incoming = [WAMessage new];
    incoming.uniqueKey = @"chat-corrupt|stanza-1";
    incoming.stanzaID = @"stanza-1";
    incoming.chatJID = @"999@s.whatsapp.net";
    incoming.isFromMe = NO;
    [storage revokeIncomingMessage:incoming updatedStanzaID:nil outOfOrder:NO revokeDate:[NSDate date] deferAction:nil];
    CHECK(storage.revokedCount == 0);

    // Background flush must write a binary plist while leaving the quarantined .corrupt copy intact.
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    CHECK(waitForCondition(2.0, ^BOOL{
        NSData *rawPlist = [NSData dataWithContentsOfFile:revokedPath];
        BOOL isBinary = rawPlist.length >= 8 && !memcmp(rawPlist.bytes, "bplist00", 8);
        NSArray *persisted = [NSArray arrayWithContentsOfFile:revokedPath];
        return isBinary && [persisted isKindOfClass:[NSArray class]] && [persisted containsObject:@"chat-corrupt|stanza-1"];
    }));
    CHECK([[NSData dataWithContentsOfFile:corruptPath] isEqualToData:corruptBytes]);

    // In-memory badge must still render for the newly revoked message.
    WAMessageBubbleTableViewCell *cell = [[WAMessageBubbleTableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"cmsg"];
    cell.frame = CGRectMake(0, 0, 320, 64);
    cell.contentView.frame = cell.bounds;
    UIView *bubble = [[UIView alloc] initWithFrame:CGRectMake(12, 6, 180, 50)];
    cell.containerView = bubble;
    [cell.contentView addSubview:bubble];
    WAChatCellData *cellData = [WAChatCellData new];
    cellData.messages = @[incoming];
    cell.cellData = cellData;
    [cell layoutSubviews];
    UIView *badge = [cell.contentView viewWithTag:88412];
    CHECK(badge && !badge.hidden);

    puts("PASS Anti-Revoke quarantines corrupt store, persists binary plist, and shows badge");
    return 0;
}

static int checkLockedRevokedStore(void) {
    Class settingsClass = NSClassFromString(@"WAImmortalSettings");
    id settings = [(Class<WATestSettings>)settingsClass sharedSettings];
    [settings setValue:@YES forKey:@"antiRevoke"];

    NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
    NSString *revokedPath = [[appSupport stringByAppendingPathComponent:@"WAImmortal"] stringByAppendingPathComponent:@"revoked_messages.plist"];

    settleMainQueue();

    WAChatStorage *storage = [WAChatStorage new];
    WAMessage *incoming = [WAMessage new];
    incoming.uniqueKey = @"chat-locked|stanza-1";
    incoming.stanzaID = @"stanza-1";
    incoming.chatJID = @"999@s.whatsapp.net";
    incoming.isFromMe = NO;
    [storage revokeIncomingMessage:incoming updatedStanzaID:nil outOfOrder:NO revokeDate:[NSDate date] deferAction:nil];
    CHECK(storage.revokedCount == 0);

    // Trigger background flush and run main loop past the 1s debounced write timer.
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1.15]];

    // Restore permissions and confirm the unreadable store was NOT overwritten.
    CHECK(chmod(revokedPath.fileSystemRepresentation, 0644) == 0);
    NSArray *beforeUnlock = [NSArray arrayWithContentsOfFile:revokedPath];
    CHECK([beforeUnlock isKindOfClass:[NSArray class]] && [beforeUnlock isEqualToArray:@[@"prior-disk-key"]]);

    // A cell for prior-disk-key must stay unbadged while the store is still unloaded.
    WAMessage *priorMsg = [WAMessage new];
    priorMsg.uniqueKey = @"prior-disk-key";
    priorMsg.stanzaID = @"stanza-prior";
    priorMsg.chatJID = @"999@s.whatsapp.net";
    priorMsg.isFromMe = NO;
    WAMessageBubbleTableViewCell *cell = [[WAMessageBubbleTableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"cmsg"];
    cell.frame = CGRectMake(0, 0, 320, 64);
    cell.contentView.frame = cell.bounds;
    UIView *bubble = [[UIView alloc] initWithFrame:CGRectMake(12, 6, 180, 50)];
    cell.containerView = bubble;
    [cell.contentView addSubview:bubble];
    WAChatCellData *cellData = [WAChatCellData new];
    cellData.messages = @[priorMsg];
    cell.cellData = cellData;
    [cell layoutSubviews];
    UIView *badgeBefore = [cell.contentView viewWithTag:88412];
    CHECK(!badgeBefore || badgeBefore.hidden);

    // Post ProtectedData notification immediately (within <2s of failed load) to verify throttle bypass & cell refresh.
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationProtectedDataDidBecomeAvailable object:nil];

    CHECK(waitForCondition(2.0, ^BOOL{
        NSData *raw = [NSData dataWithContentsOfFile:revokedPath];
        BOOL isBinary = raw.length >= 8 && !memcmp(raw.bytes, "bplist00", 8);
        NSArray *merged = [NSArray arrayWithContentsOfFile:revokedPath];
        UIView *badgeAfter = [cell.contentView viewWithTag:88412];
        return isBinary &&
               [merged isKindOfClass:[NSArray class]] &&
               [merged containsObject:@"prior-disk-key"] &&
               [merged containsObject:@"chat-locked|stanza-1"] &&
               badgeAfter && !badgeAfter.hidden;
    }));
    puts("PASS Anti-Revoke refuses to overwrite unreadable store, bypasses retry throttle on ProtectedData unlock, and refreshes cells");
    return 0;
}

static int checkRestartFlush(id settings) {
    [settings setValue:@YES forKey:@"antiRevoke"];
    WAMessage *incoming = [WAMessage new];
    incoming.uniqueKey = @"restart|in-flight";
    incoming.stanzaID = @"in-flight";
    incoming.chatJID = @"restart";
    WAChatStorage *storage = [WAChatStorage new];
    id vc = [NSClassFromString(@"WAImmortalSettingsViewController") new];
    CHECK([vc respondsToSelector:NSSelectorFromString(@"prepareForRestart")]);
    // Pause serialization after the writer takes its snapshot and clears the dirty bit.
    dispatch_semaphore_t writing = dispatch_semaphore_create(0);
    dispatch_semaphore_t releaseWriter = dispatch_semaphore_create(0);
    dispatch_semaphore_t finished = dispatch_semaphore_create(0);
    SEL encode = @selector(dataWithPropertyList:format:options:error:);
    Method method = class_getClassMethod(NSPropertyListSerialization.class, encode);
    IMP original = method_getImplementation(method);
    IMP pause = imp_implementationWithBlock(^NSData *(id cls, id plist, NSPropertyListFormat format, NSUInteger options, NSError **error) {
        if ([plist isKindOfClass:NSArray.class] && [plist containsObject:incoming.uniqueKey]) {
            dispatch_semaphore_signal(writing);
            dispatch_semaphore_wait(releaseWriter, dispatch_time(DISPATCH_TIME_NOW, 4 * NSEC_PER_SEC));
        }
        return ((NSData *(*)(id, SEL, id, NSPropertyListFormat, NSUInteger, NSError **))original)(cls, encode, plist, format, options, error);
    });
    method_setImplementation(method, pause);
    [storage revokeIncomingMessage:incoming updatedStanzaID:nil outOfOrder:NO revokeDate:[NSDate date] deferAction:nil];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidEnterBackgroundNotification object:nil];
    CHECK(dispatch_semaphore_wait(writing, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC)) == 0);
    __block BOOL saved = NO;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        saved = ((BOOL (*)(id, SEL))objc_msgSend)(vc, NSSelectorFromString(@"prepareForRestart"));
        dispatch_semaphore_signal(finished);
    });
    CHECK(dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, 100 * NSEC_PER_MSEC)) != 0);
    dispatch_semaphore_signal(releaseWriter);
    CHECK(dispatch_semaphore_wait(finished, dispatch_time(DISPATCH_TIME_NOW, 2 * NSEC_PER_SEC)) == 0 && saved);
    method_setImplementation(method, original);
    imp_removeBlock(pause);
    NSString *support = NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [support stringByAppendingPathComponent:@"WAImmortal/revoked_messages.plist"];
    CHECK([[NSArray arrayWithContentsOfFile:path] containsObject:incoming.uniqueKey]);
    puts("PASS Settings waits for an in-flight Anti-Revoke write and the deletion marker reaches disk");
    return 0;
}

// Run inside a disposable .app directory with a separate data directory, once per library and mode.
int main(int argc, char **argv) {
    @autoreleasepool {
        NSString *sv = nil, *sb = nil;
        waimmortal_selectSpoofTarget(@"iPhone14,2", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"27.3.1"] && [sb isEqualToString:@"24C101"]);
        waimmortal_selectSpoofTarget(@"iPhone14,2", 15, 1, &sv, &sb);
        CHECK([sv isEqualToString:@"15.8.8"] && [sb isEqualToString:@"19H422"]);
        waimmortal_selectSpoofTarget(@"iPhone14,2", 26, 1, &sv, &sb);
        CHECK([sv isEqualToString:@"26.7.3"] && [sb isEqualToString:@"23H131"]);
        waimmortal_selectSpoofTarget(@"iPad8,1", 26, 1, &sv, &sb);
        CHECK([sv isEqualToString:@"26.7.5"] && [sb isEqualToString:@"23H250"]);
        CHECK(waimmortal_isUsableSpoofOverride(@"27.3.2", @"24C105", @"Unknown"));
        waimmortal_selectSpoofTarget(@"iPad8,1", 16, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"26.7.5"] && [sb isEqualToString:@"23H250"]);
        waimmortal_selectSpoofTarget(@"iPad11,6", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"26.7.5"] && [sb isEqualToString:@"23H250"]);
        waimmortal_selectSpoofTarget(@"iPad8,9", 16, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"27.3.1"] && [sb isEqualToString:@"24C101"]);
        waimmortal_selectSpoofTarget(@"iPad12,1", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"27.3.1"] && [sb isEqualToString:@"24C101"]);
        waimmortal_selectSpoofTarget(@"iPhone11,2", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"18.7.13"] && [sb isEqualToString:@"22H401"]);
        waimmortal_selectSpoofTarget(@"iPad7,5", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"17.7.12"] && [sb isEqualToString:@"21H472"]);
        waimmortal_selectSpoofTarget(@"iPhone10,6", 15, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"16.7.16"] && [sb isEqualToString:@"20H392"]);
        waimmortal_selectSpoofTarget(@"iPhone9,1", 14, 0, &sv, &sb);
        CHECK([sv isEqualToString:@"15.8.8"] && [sb isEqualToString:@"19H422"]);
        CHECK(argc == 4);
        NSString *home = @(argv[2]);
        CHECK([NSHomeDirectory() isEqualToString:home] && getuid() == 501);
        BOOL disabled = !strcmp(argv[3], "off");
        BOOL corruptStore = !strcmp(argv[3], "corrupt");
        BOOL lockedStore = !strcmp(argv[3], "locked");
        NSFileManager *files = NSFileManager.defaultManager;
        NSString *documents = [home stringByAppendingPathComponent:@"Documents"];
        CHECK([files createDirectoryAtPath:documents withIntermediateDirectories:YES attributes:nil error:nil]);
        if (disabled) CHECK([files createFileAtPath:[documents stringByAppendingPathComponent:@"WAImmortal.disabled"] contents:nil attributes:nil]);
        if (corruptStore || lockedStore) {
            NSString *appSupport = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES) firstObject];
            NSString *waiDir = [appSupport stringByAppendingPathComponent:@"WAImmortal"];
            CHECK([files createDirectoryAtPath:waiDir withIntermediateDirectories:YES attributes:nil error:nil]);
            NSString *revokedPath = [waiDir stringByAppendingPathComponent:@"revoked_messages.plist"];
            if (corruptStore) {
                NSData *corruptBytes = [@"CORRUPT_STORE_DO_NOT_CLOBBER" dataUsingEncoding:NSUTF8StringEncoding];
                CHECK([corruptBytes writeToFile:revokedPath atomically:YES]);
            } else {
                CHECK([@[@"prior-disk-key"] writeToFile:revokedPath atomically:YES]);
                CHECK(chmod(revokedPath.fileSystemRepresentation, 0000) == 0);
            }
        }
        NSOperatingSystemVersion os = NSProcessInfo.processInfo.operatingSystemVersion;
        NSString *version = UIDevice.currentDevice.systemVersion;
        NSString *description = NSProcessInfo.processInfo.operatingSystemVersionString;
        NSString *systemPath = @"/System/Library/CoreServices/SystemVersion.plist";
        NSData *original = [NSData dataWithContentsOfFile:systemPath];
        NSDictionary *system = [NSDictionary dictionaryWithContentsOfFile:systemPath];
        CHECK(original && system && version);
        NSString *other = [documents stringByAppendingPathComponent:@"Diagnostic.plist"];
        CHECK([original writeToFile:other atomically:YES]);
        BOOL privacy = !strcmp(argv[3], "privacy");
        if (privacy) {
            // Keep this check in memory even when cfprefsd uses a shared suite outside HOME.
            Method suite = class_getInstanceMethod(NSUserDefaults.class, @selector(initWithSuiteName:));
            IMP init = method_getImplementation(suite);
            method_setImplementation(suite, imp_implementationWithBlock(^id(id obj, NSString *name) {
                if ([name isEqualToString:@"com.turkbro.waimmortal"]) return nil;
                return ((id (*)(id, SEL, id))init)(obj, @selector(initWithSuiteName:), name);
            }));
        }
        void *handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!handle) fprintf(stderr, "%s\n", dlerror());
        CHECK(handle);
        if (privacy) {
            id prefs = [(Class<WATestSettings>)NSClassFromString(@"WAImmortalSettings") sharedSettings];
            CHECK(prefs && checkManualReceipts(prefs, YES) == 0);
            return checkRestartFlush(prefs);
        }
        NSOperatingSystemVersion now = NSProcessInfo.processInfo.operatingSystemVersion;
        CHECK(os.majorVersion == now.majorVersion && os.minorVersion == now.minorVersion && os.patchVersion == now.patchVersion);
        CHECK([UIDevice.currentDevice.systemVersion isEqual:version]);
        CHECK([NSProcessInfo.processInfo.operatingSystemVersionString isEqual:description]);
        NSOperatingSystemVersion later = {os.majorVersion, os.minorVersion + 1, 0};
        CHECK(![NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:later]);
        CHECK([[NSDictionary dictionaryWithContentsOfFile:other] isEqual:system]);
        CHECK([[NSPropertyListSerialization propertyListWithData:original options:0 format:nil error:nil] isEqual:system]);
        CHECK([[WATestCameraBase new] enable_calling_optic_camera_ios]);
        WAABProperties *abProps = [WAABProperties new];
        CHECK([abProps enable_calling_optic_camera_ios] == (disabled || os.majorVersion >= 17));
        BOOL shouldSpoofHere = !disabled && os.majorVersion < 27;
        WARegistrationAttestationManager *nonNSObjAttest = [WARegistrationAttestationManager alloc];
        id nonNSObjPayload = [nonNSObjAttest attestationPayloadForRegistrationFor:@"exist"];
        CHECK(shouldSpoofHere ? (nonNSObjPayload == nil) : [nonNSObjPayload isEqual:@"non-nsobject-attestation"]);
        CHECK(([abProps ios_key_attestation_at_reg_rollout] == 0) == shouldSpoofHere);
        CHECK([abProps ios_attestation_enabled] == !shouldSpoofHere);
        CHECK([abProps ban_appeals_app_attest_collection] == !shouldSpoofHere);
        CHECK([abProps ban_appeals_app_attest_collection_online] == !shouldSpoofHere);
        CHECK([[DCAppAttestService new] isSupported] == !shouldSpoofHere);

        _TtC13WAAttestation34RegistrationAttestationManagerImpl *regAttest = [_TtC13WAAttestation34RegistrationAttestationManagerImpl new];
        __block BOOL prepDone = NO;
        [regAttest prepareWithCompletion:^{ prepDone = YES; }];
        CHECK(prepDone && regAttest.prepared);
        if (shouldSpoofHere) {
            CHECK(regAttest.clearCacheCount >= 1);
            CHECK([regAttest attestationPayloadForRegistrationFor:@"exist"] == nil);
            CHECK([regAttest assertionFor:@"payload" path:@"code"] == nil);
        } else {
            CHECK([regAttest attestationPayloadForRegistrationFor:@"exist"] != nil);
        }

        WAAttestationManager *attestMgr = [WAAttestationManager new];
        [attestMgr observeConnectionStateChanges];
        CHECK(attestMgr.observed && (attestMgr.clearCount > 0) == shouldSpoofHere);

        WAFOASessionStatelessAdapterImpl *foa = [WAFOASessionStatelessAdapterImpl new];
        NSString *loggedOutUA = [foa httpLoggedOutUserAgent];
        NSString *abUA = [foa httpUserAgentForABProperties:abProps];
        NSString *gqlUA1 = [WAGraphQLHelpers facebookStyleUserAgent:abProps];
        NSString *gqlUA2 = [WAGraphQLHTTPUserAgent facebookStyleUserAgentWithUnprocessedLanguageWithAbProperties:abProps];
        NSString *realSlashToken = [NSString stringWithFormat:@"/%@ Device/", version];
        NSString *realFBSVToken = [NSString stringWithFormat:@"FBSV/%@;", version];
        NSString *realShortFBSVToken = [NSString stringWithFormat:@"FBSV/%ld.%ld]", (long)os.majorVersion, (long)os.minorVersion];
        if (shouldSpoofHere) {
            CHECK(![loggedOutUA containsString:realSlashToken] && ![loggedOutUA containsString:realFBSVToken]);
            CHECK(![abUA containsString:realShortFBSVToken]);
            CHECK(![gqlUA1 containsString:realFBSVToken]);
            CHECK(![gqlUA2 containsString:realSlashToken]);
        } else if (disabled) {
            CHECK([loggedOutUA containsString:realSlashToken] && [loggedOutUA containsString:realFBSVToken]);
            CHECK([abUA containsString:realShortFBSVToken]);
        }

        _TtC14WARegistration24WARegistrationURLBuilder *regBuilder = [_TtC14WARegistration24WARegistrationURLBuilder new];
        NSString *codeRes = [regBuilder verificationCodeRequestURLWithBaseURL:@"https://v.whatsapp.net/v2/code" method:@"sms" jailbroken:YES context:nil oldPhoneNumber:nil silentPushNotifRegCode:nil iosDeviceRegistrationUUID:nil recaptchaPayload:nil passkeyCredToken:nil entrypoint:nil simStatus:nil];
        CHECK(regBuilder.recordedJailbroken == disabled);
        CHECK([codeRes isEqualToString:(disabled ? @"jailbroken=1" : @"clean")]);

        CHECK([[WALogUploaderContextDependencies new] isDeviceJailbroken] == disabled);
        WASafeModeLogUploaderDependencies *safeDeps = [[WASafeModeLogUploaderDependencies alloc] initWithPreferences:nil currentProcessPreferences:nil notificationCenter:nil userLibraryDirectoryURL:nil primaryAccount:YES multiAccountEnabled:NO deviceJailbroken:YES];
        CHECK([safeDeps isDeviceJailbroken] == disabled);
        [safeDeps setDeviceJailbroken:YES];
        CHECK([safeDeps isDeviceJailbroken] == disabled);

        METATerminationReporterTerminationReportMetricData *termData = [METATerminationReporterTerminationReportMetricData new];
        termData.osVersion = version;
        if (shouldSpoofHere) {
            CHECK(![termData.osVersion isEqualToString:version] && termData.nextOSVersion == nil);
            [termData setNextOSVersion:version];
            CHECK(termData.nextOSVersion.length > 0 && ![termData.nextOSVersion isEqualToString:version]);
        } else if (disabled) {
            CHECK([termData.osVersion isEqualToString:version]);
        }
        NSString *cache = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"WAImmortal/SystemVersion.plist"];
        CHECK([cache hasPrefix:[home stringByAppendingString:@"/"]]);
        CHECK([files fileExistsAtPath:cache] == !disabled);
        // Repeated /./ segments must still redirect to the snapshot when spoofing is active.
        FILE *dotFp = fopen("/System/././Library/CoreServices/SystemVersion.plist", "rb");
        CHECK(dotFp);
        NSMutableData *dotData = [NSMutableData data];
        UInt8 chunk[512];
        size_t nRead = 0;
        while ((nRead = fread(chunk, 1, sizeof(chunk), dotFp)) > 0) [dotData appendBytes:chunk length:nRead];
        fclose(dotFp);
        NSDictionary *dotPlist = [NSPropertyListSerialization propertyListWithData:dotData options:NSPropertyListImmutable format:nil error:nil];
        CHECK([dotPlist isKindOfClass:[NSDictionary class]]);
        if (shouldSpoofHere) {
            CHECK(![dotPlist[@"ProductBuildVersion"] isEqual:system[@"ProductBuildVersion"]]);
        } else if (disabled) {
            CHECK([dotPlist[@"ProductBuildVersion"] isEqual:system[@"ProductBuildVersion"]]);
        }
        if (!disabled) CHECK([files removeItemAtPath:cache error:nil]);
        FILE *fp = fopen(systemPath.fileSystemRepresentation, "rb");
        CHECK(fp && fgetc(fp) != EOF);
        fclose(fp);
        CFReadStreamRef stream = CFReadStreamCreateWithFile(NULL, (__bridge CFURLRef)[NSURL fileURLWithPath:systemPath]);
        CHECK(stream && CFReadStreamOpen(stream));
        UInt8 byte;
        CHECK(CFReadStreamRead(stream, &byte, 1) == 1);
        CFReadStreamClose(stream);
        CFRelease(stream);
        // Verify WhatsAppAppDelegate -setBuildExpiredByServer & -isBuildExpired (shared CoreHooks.x, Full & Lite).
        {
            WhatsAppAppDelegate *appDel = [WhatsAppAppDelegate new];
            [appDel setBuildExpiredByServer];
            if (disabled) {
                CHECK(appDel.expiredByServer && [appDel isBuildExpired]);
            } else {
                CHECK(!appDel.expiredByServer && ![appDel isBuildExpired]);
            }
        }
        // Verify WamEventDaily setter/getter spoofing (shared in CoreHooks.x for both Full & Lite).
        {
            WamEventDaily *ev = [WamEventDaily new];
            [ev setIphone_jailbroken:1.0];
            [ev setOs_build_number:system[@"ProductBuildVersion"]];
            if (disabled) {
                CHECK(ev.rawJailbroken == 1.0 && [ev iphone_jailbroken] == 1.0);
                CHECK([ev.rawBuild isEqual:system[@"ProductBuildVersion"]]);
            } else {
                CHECK(ev.rawJailbroken == 0.0 && [ev iphone_jailbroken] == 0.0);
                if (shouldSpoofHere) {
                    CHECK(![ev.rawBuild isEqual:system[@"ProductBuildVersion"]]);
                }
            }
        }
        CHECK(waimmortal_isUsableSpoofOverride(@"28.1.0", @"25A100", @"28.0.0"));
        if (corruptStore && NSClassFromString(@"WAImmortalSettings")) {
            CHECK(checkCorruptRevokedStore() == 0);
        } else if (lockedStore && NSClassFromString(@"WAImmortalSettings")) {
            CHECK(checkLockedRevokedStore() == 0);
        } else if (!disabled && NSClassFromString(@"WAImmortalSettings")) {
            CHECK(checkFullFeatures() == 0);
        }
        printf("PASS %s, real OS %s, camera scope, plist isolation, cache and availability\n", argv[3], version.UTF8String);
    }
    return 0;
}
