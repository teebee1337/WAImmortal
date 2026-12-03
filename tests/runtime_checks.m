#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <Photos/Photos.h>
#import <objc/runtime.h>
#include <dlfcn.h>
#include <errno.h>
#include <stdio.h>
#include <string.h>
#include <sys/sysctl.h>
#include <unistd.h>

@interface WATestCameraBase : NSObject
- (BOOL)enable_calling_optic_camera_ios;
@end
@implementation WATestCameraBase
- (BOOL)enable_calling_optic_camera_ios { return YES; }
@end
@interface WAABProperties : WATestCameraBase @end
@implementation WAABProperties @end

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

@interface WAChatViewController : UIViewController @end
@implementation WAChatViewController
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; }
- (void)viewDidDisappear:(BOOL)animated { [super viewDidDisappear:animated]; }
- (UIView *)inputAccessoryView { return nil; }
@end

@interface WACallManager : NSObject
@property NSUInteger starts;
@end
@implementation WACallManager
- (void)attemptOutgoingVoiceCallWithParams:(id)params completion:(id)completion { self.starts++; }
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
    CHECK(photos.saves == 2);
    viewer.openingStatus = YES;
    saveFromHeader((UIAction *)menu.children.lastObject);
    CHECK(photos.saves == 2);
    header.delegate = nil;
    saveFromHeader((UIAction *)menu.children.lastObject);
    CHECK(photos.saves == 2);

    header.delegate = viewer;
    viewer.openingStatus = NO;
    viewer.selectedStatus = next;
    [addedAction wdsCallback]();
    CHECK(photos.saves == 3);
    [settings setValue:@NO forKey:@"statusDownloader"];
    [addedAction wdsCallback]();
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
    Method changeMethod = class_getInstanceMethod(NSClassFromString(@"WAImmortalSettingsViewController"), change);
    CHECK(changeMethod);
    void (*changeLock)(id, SEL, id) = (void *)method_getImplementation(changeMethod);
    WATestPresenter *presenter = [WATestPresenter new];
    WATestSwitch *toggle = [WATestSwitch new];
    [settings setValue:@NO forKey:@"lockAllChats"];
    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    toggle.on = YES;
    changeLock(presenter, change, toggle);
    CHECK(presenter.presented && !toggle.isOn && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    available = YES;
    toggle.on = YES;
    changeLock(presenter, change, toggle);
    CHECK(toggle.isOn && [[settings valueForKey:@"lockAllChats"] boolValue]);
    toggle.on = NO;
    changeLock(presenter, change, toggle);
    settleMainQueue();
    CHECK(requests == 1 && toggle.isOn && [[settings valueForKey:@"lockAllChats"] boolValue]);
    approved = YES;
    toggle.on = NO;
    changeLock(presenter, change, toggle);
    settleMainQueue();
    CHECK(requests == 2 && !toggle.isOn && ![[settings valueForKey:@"lockAllChats"] boolValue]);

    [UIView setAnimationsEnabled:NO];
    WAChatViewController *chat = [WAChatViewController new];
    [chat loadViewIfNeeded];
    toggle.on = YES;
    changeLock(presenter, change, toggle);
    [chat viewWillAppear:NO];
    CHECK(chat.view.subviews.count == 1);
    settleMainQueue();
    CHECK(requests == 3 && chat.view.subviews.count == 0);

    [[NSNotificationCenter defaultCenter] postNotificationName:@"WAImmortalSettingsChangedNotification" object:nil];
    [chat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 3 && chat.view.subviews.count == 0);

    [chat viewDidDisappear:NO];
    toggle.on = NO;
    changeLock(presenter, change, toggle);
    settleMainQueue();
    CHECK(requests == 4 && !toggle.isOn);
    toggle.on = YES;
    changeLock(presenter, change, toggle);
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
    changeLock(presenter, change, toggle);
    settleMainQueue();
    CHECK(requests == 7 && !toggle.isOn);
    toggle.on = YES;
    changeLock(presenter, change, toggle);
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 7 && pendingChat.view.subviews.count == 1);
    deferUnlock = NO;
    pendingUnlock(YES, nil);
    pendingUnlock = nil;
    settleMainQueue();
    CHECK(requests == 7 && pendingChat.view.subviews.count == 1);
    [pendingChat viewWillAppear:NO];
    settleMainQueue();
    CHECK(requests == 8 && pendingChat.view.subviews.count == 0);

    // Turning off Chat Lock must still work if the device passcode was later removed.
    available = NO;
    policyError = [NSError errorWithDomain:LAErrorDomain code:LAErrorPasscodeNotSet userInfo:nil];
    toggle.on = NO;
    changeLock(presenter, change, toggle);
    CHECK(!toggle.isOn && ![[settings valueForKey:@"lockAllChats"] boolValue]);
    policyError = nil;

    [UIView setAnimationsEnabled:YES];
    puts("PASS Chat Lock re-enable without backgrounding, unrelated settings, and stale authentication reply");
    return 0;
}

static int checkFullFeatures(void) {
    Class settingsClass = NSClassFromString(@"WAImmortalSettings");
    id settings = [(Class<WATestSettings>)settingsClass sharedSettings];
    // Keep simulated preference changes in this process.
    method_setImplementation(class_getInstanceMethod(settingsClass, @selector(saveSettings)),
                             imp_implementationWithBlock(^(id object) {}));
    CHECK(checkStatusDownloader(settings) == 0);
    CHECK(checkChatLock(settings) == 0);

    WACallManager *manager = [WACallManager new];
    [settings setValue:@YES forKey:@"callConfirm"];
    [[NSNotificationCenter defaultCenter] postNotificationName:UIApplicationDidBecomeActiveNotification object:nil];
    [manager attemptOutgoingVoiceCallWithParams:nil completion:nil];
    settleMainQueue();
    CHECK(manager.starts == 0); // No presenter exists in this fixture.
    [settings setValue:@NO forKey:@"callConfirm"];
    [manager attemptOutgoingVoiceCallWithParams:nil completion:nil];
    CHECK(manager.starts == 1);
    puts("PASS call guard without a presenter");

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
    puts("PASS banner scan survives NSProxy and scalar -config getters while hiding OS update banners");
    return 0;
}

// Run inside a disposable .app directory with a separate data directory, once per library and mode.
int main(int argc, char **argv) {
    @autoreleasepool {
        CHECK(argc == 4);
        NSString *home = @(argv[2]);
        CHECK([NSHomeDirectory() isEqualToString:home] && getuid() == 501);
        BOOL disabled = !strcmp(argv[3], "off");
        NSFileManager *files = NSFileManager.defaultManager;
        NSString *documents = [home stringByAppendingPathComponent:@"Documents"];
        CHECK([files createDirectoryAtPath:documents withIntermediateDirectories:YES attributes:nil error:nil]);
        if (disabled) CHECK([files createFileAtPath:[documents stringByAppendingPathComponent:@"WAImmortal.disabled"] contents:nil attributes:nil]);
        NSOperatingSystemVersion os = NSProcessInfo.processInfo.operatingSystemVersion;
        NSString *version = UIDevice.currentDevice.systemVersion;
        NSString *description = NSProcessInfo.processInfo.operatingSystemVersionString;
        NSString *systemPath = @"/System/Library/CoreServices/SystemVersion.plist";
        NSData *original = [NSData dataWithContentsOfFile:systemPath];
        NSDictionary *system = [NSDictionary dictionaryWithContentsOfFile:systemPath];
        CHECK(original && system && version);
        NSString *other = [documents stringByAppendingPathComponent:@"Diagnostic.plist"];
        CHECK([original writeToFile:other atomically:YES]);
        void *handle = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
        if (!handle) fprintf(stderr, "%s\n", dlerror());
        CHECK(handle);
        NSOperatingSystemVersion now = NSProcessInfo.processInfo.operatingSystemVersion;
        CHECK(os.majorVersion == now.majorVersion && os.minorVersion == now.minorVersion && os.patchVersion == now.patchVersion);
        CHECK([UIDevice.currentDevice.systemVersion isEqual:version]);
        CHECK([NSProcessInfo.processInfo.operatingSystemVersionString isEqual:description]);
        NSOperatingSystemVersion later = {os.majorVersion, os.minorVersion + 1, 0};
        CHECK(![NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:later]);
        CHECK([[NSDictionary dictionaryWithContentsOfFile:other] isEqual:system]);
        CHECK([[NSPropertyListSerialization propertyListWithData:original options:0 format:nil error:nil] isEqual:system]);
        CHECK([[WATestCameraBase new] enable_calling_optic_camera_ios]);
        CHECK([[WAABProperties new] enable_calling_optic_camera_ios] == (disabled || os.majorVersion >= 17));
        NSString *cache = [NSSearchPathForDirectoriesInDomains(NSCachesDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"WAImmortal/SystemVersion.plist"];
        CHECK([cache hasPrefix:[home stringByAppendingString:@"/"]]);
        CHECK([files fileExistsAtPath:cache] == !disabled);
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
        if (!disabled && NSClassFromString(@"WAImmortalSettings")) CHECK(checkFullFeatures() == 0);
        printf("PASS %s, real OS %s, camera scope, plist isolation, cache and availability\n", argv[3], version.UTF8String);
    }
    return 0;
}
