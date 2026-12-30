#import <UIKit/UIKit.h>

@interface WAImmortalSettings : NSObject

@property (nonatomic, assign) BOOL antiViewOnce;
@property (nonatomic, assign) BOOL anonymousStatus;
@property (atomic, assign) BOOL manualBlueTicks;
@property (nonatomic, assign) BOOL disableTyping;
@property (nonatomic, assign) BOOL antiRevoke;
@property (nonatomic, assign) BOOL hideMetaAIButton;
@property (nonatomic, assign) BOOL hideChannelsTab;
@property (nonatomic, assign) BOOL hideCommunitiesTab;
@property (nonatomic, assign) BOOL sendHaptics;
@property (nonatomic, assign) BOOL statusDownloader;
@property (nonatomic, assign) BOOL saveProfilePhoto;
@property (nonatomic, assign) BOOL callConfirm;
@property (nonatomic, assign) BOOL unlimitedPinnedChats;
@property (nonatomic, assign) BOOL bypassForwardLimit;
@property (nonatomic, assign) BOOL voiceNoteExporter;
@property (nonatomic, assign) BOOL lockAllChats;
@property (nonatomic, assign) NSInteger archivedChatsPosition; // 0=Top (Default), 1=Bottom, 2=Hidden
@property (nonatomic, assign) BOOL freezeLastSeen;
@property (nonatomic, assign) BOOL stealthVoiceNotes;
@property (nonatomic, assign) BOOL hideOSUpdateBanner;
@property (nonatomic, assign) NSInteger spoofProfile; // 0=Auto (Device-Matched), 1=Safe (Same-Major)
@property (nonatomic, copy) NSString *customSpoofVersion;
@property (nonatomic, copy) NSString *customSpoofBuild;
@property (nonatomic, assign) BOOL shakeToOpen;

+ (instancetype)sharedSettings;
- (void)loadSettings;
- (void)saveSettings;
- (void)resetToDefaults;
- (void)synchronizeSettings;

@end

extern NSString *const WAImmortalSettingsChangedNotification;
extern NSString *const WAImmortalSettingsChangedKeyUserInfoKey;

extern NSString *waimmortal_activeNetworkOSVersion(void);
extern NSString *waimmortal_activeNetworkOSBuild(void);
extern NSString *waimmortal_activeRuntimeOSVersion(void);
extern NSString *waimmortal_deviceMachineIdentifier(void);
extern BOOL waimmortal_isNetworkSpoofActive(void);
extern NSString *waimmortal_biometryName(void);
extern UIImage *waimmortal_appIconImage(void);
extern UIImage *waimmortal_roundedAppIconImage(CGFloat pointSize, CGFloat cornerRadius);
extern NSArray<NSString *> *waimmortal_missingHooks(void);
extern NSUInteger waimmortal_checkedHooksCount(void);
extern NSArray<NSString *> *waimmortal_unobservedHooks(void);

typedef NS_ENUM(NSUInteger, WAIReceiptDecision) {
    WAIReceiptAskIfPending, WAIReceiptSend, WAIReceiptDiscard
};
extern BOOL waimmortal_disableManualTicks(WAIReceiptDecision decision);

@interface WAImmortalSettingsViewController : UITableViewController
@end
