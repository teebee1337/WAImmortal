#import "Settings.h"
#import "WAAntiRevokeStore.h"
#import "WAImmortalShared.h"
#import "WAImmortalIconData.h"
#import "WALocalizedStrings.h"
#import <LocalAuthentication/LocalAuthentication.h>
#include <stdlib.h>
#include <unistd.h>

NSString *const WAImmortalSettingsChangedNotification = @"WAImmortalSettingsChangedNotification";
NSString *const WAImmortalSettingsChangedKeyUserInfoKey = @"key";

typedef enum : NSInteger {
    WAIPrefKindBool = 0,
    WAIPrefKindInteger = 1,
} WAIPrefKind;

typedef struct {
    const char *key;
    WAIPrefKind kind;
    NSInteger defaultValue;
    NSInteger maxValue; // Used for integer clamping (0..maxValue)
    NSInteger section;  // -1 if rendered specially (segmented cell)
    NSInteger row;      // -1 if rendered specially
    NSInteger tag;      // UISwitch tag, 0 if none
    const char *titleEN;
    const char *titleTR;
    const char *subtitleEN;
    const char *subtitleTR;
    BOOL requiresBiometrySubtitle;
    BOOL requiresAuthOnDisable;
} WAIPrefDescriptor;

static const WAIPrefDescriptor kWAIPrefDescriptors[] = {
    // Section 0: Privacy
    {"antiViewOnce",         WAIPrefKindBool,    1, 1,  0, 0, 100, "Anti-View-Once",           "Tek Görüntüleme Koruması",     "View disappearing photos/videos indefinitely",                  "Kaybolan fotoğraf ve videoları sınırsız görüntüle",             NO,  NO},
    {"anonymousStatus",      WAIPrefKindBool,    1, 1,  0, 1, 101, "Ghost Status Viewing",     "Gizli Durum Görüntüleme",      "View status updates without sending view receipts",             "Görüldü bilgisi göndermeden durumlara bak",                     NO,  NO},
    {"manualBlueTicks",      WAIPrefKindBool,    0, 1,  0, 2, 102, "Manual Blue Ticks",        "Manuel Mavi Tik",              "Send read receipts only when you reply",                        "Okundu bilgisini yalnızca yanıtlayınca gönder",                 NO,  NO},
    {"disableTyping",        WAIPrefKindBool,    1, 1,  0, 3, 103, "Disable Typing Indicator", "Yazıyor Göstergesini Gizle",   "Hide 'typing...' and 'recording audio...'",                     "'yazıyor...' ve 'ses kaydediyor...' bilgisini gizle",           NO,  NO},
    {"antiRevoke",           WAIPrefKindBool,    1, 1,  0, 4, 104, "Message Anti-Revoke",      "Silinen Mesajları Koru",       "Keep messages deleted by sender (shows Deleted badge)",         "Gönderenin sildiği mesajları tut (Silindi etiketi gösterir)",   NO,  NO},
    {"freezeLastSeen",       WAIPrefKindBool,    0, 1,  0, 5, 105, "Freeze Last Seen",         "Son Görülmeyi Dondur",         "Stay offline to others while actively chatting",                "Sohbet ederken başkalarına çevrimdışı görün",                   NO,  NO},
    {"stealthVoiceNotes",    WAIPrefKindBool,    1, 1,  0, 6, 106, "Voice Note Stealth",       "Gizli Sesli Mesaj Dinleme",    "Listen to voice notes without turning microphone blue",         "Mikrofonu mavi yapmadan sesli mesajları dinle",                 NO,  NO},
    // Section 1: Calls & Chats
    {"callConfirm",          WAIPrefKindBool,    1, 1,  1, 0, 400, "Confirm Calls",            "Aramaları Onayla",             "Ask before starting a voice or video call.",                    "Sesli veya görüntülü arama başlatmadan önce sor.",              NO,  NO},
    {"unlimitedPinnedChats", WAIPrefKindBool,    0, 1,  1, 1, 401, "Unlimited Pinned Chats",   "Sınırsız Sabitlenen Sohbet",   "Bypass local 3-chat pin limit (server limits may still apply)", "Yerel 3 sohbet sabitleme sınırını aş (sunucu sınırları geçerli olabilir)", NO, NO},
    {"bypassForwardLimit",   WAIPrefKindBool,    0, 1,  1, 2, 402, "Bypass Forward Limit",     "İletme Sınırını Aş",           "Bypass local 5-chat forward limit (server limits may still apply)", "Yerel 5 sohbet iletme sınırını aş (sunucu sınırları geçerli olabilir)", NO, NO},
    {"lockAllChats",         WAIPrefKindBool,    0, 1,  1, 3, 404, "Lock All Chats",           "Tüm Sohbetleri Kilitle",       "Require %@ when opening a conversation.",                       "Sohbet açarken %@ iste.",                                       YES, YES},
    // Section 2: Interface
    {"hideMetaAIButton",     WAIPrefKindBool,    1, 1,  2, 0, 200, "Hide Meta AI Button",      "Meta AI Düğmesini Gizle",      "Hide the floating button in Chats.",                            "Sohbetler'deki yüzen düğmeyi gizle.",                           NO,  NO},
    {"hideChannelsTab",      WAIPrefKindBool,    0, 1,  2, 1, 201, "Hide Updates Tab",         "Güncellemeler Sekmesini Gizle","Remove Status and Channels from the tab bar.",                  "Sekme çubuğundan Durum ve Kanallar'ı kaldır.",                  NO,  NO},
    {"hideCommunitiesTab",   WAIPrefKindBool,    0, 1,  2, 2, 202, "Hide Communities Tab",     "Topluluklar Sekmesini Gizle",  "Remove Communities from the tab bar.",                          "Sekme çubuğundan Topluluklar'ı kaldır.",                        NO,  NO},
    {"archivedChatsPosition",WAIPrefKindInteger, 0, 2, -1,-1,   0, NULL, NULL, NULL, NULL, NO, NO},
    {"sendHaptics",          WAIPrefKindBool,    1, 1,  2, 4, 203, "Send Haptics",             "Gönderme Titreşimi",           "Play haptic feedback when sending a message.",                  "Mesaj gönderirken dokunsal geri bildirim ver.",                 NO,  NO},
    {"shakeToOpen",          WAIPrefKindBool,    1, 1,  2, 5, 204, "Shake to Open Settings",   "Sallayarak Ayarları Aç",       "Shake your device to open WAImmortal Settings.",                "WAImmortal Ayarları'nı açmak için cihazı salla.",               NO,  NO},
    // Section 3: Media & Audio
    {"voiceNoteExporter",    WAIPrefKindBool,    1, 1,  3, 0, 300, "Voice Note Exporter",      "Sesli Not Dışa Aktarıcı",      "Save voice notes directly to Files or other apps",              "Sesli notları doğrudan Dosyalar'a veya diğer uygulamalara kaydet", NO, NO},
    {"statusDownloader",     WAIPrefKindBool,    1, 1,  3, 1, 301, "Status Downloader",        "Durum İndirici",               "Save photos and videos directly to Camera Roll",                "Fotoğraf ve videoları doğrudan Fotoğraflar'a kaydet",           NO,  NO},
    {"saveProfilePhoto",     WAIPrefKindBool,    1, 1,  3, 2, 302, "Save Profile Photos",      "Profil Fotoğraflarını Kaydet", "Restore Save & Share on contact profile photos",                "Kişi profil fotoğraflarında Kaydet ve Paylaş'ı aç",             NO,  NO},
    // Section 4: Firmware Spoofing
    {"spoofProfile",         WAIPrefKindInteger, 0, 1, -1,-1,   0, NULL, NULL, NULL, NULL, NO, NO},
    {"hideOSUpdateBanner",   WAIPrefKindBool,    1, 1,  4, 3, 500, "Hide OS Update Banner",    "iOS Güncelleme Uyarısını Gizle","Suppresses iOS update warning banners & alerts",               "iOS güncelleme uyarı şeritlerini ve pencerelerini gizler",      NO,  NO},
};

static const size_t kWAIPrefDescriptorCount = sizeof(kWAIPrefDescriptors) / sizeof(kWAIPrefDescriptors[0]);

static const WAIPrefDescriptor *waimmortal_descriptorForIndexPath(NSIndexPath *indexPath) {
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        if (kWAIPrefDescriptors[i].section == indexPath.section &&
            kWAIPrefDescriptors[i].row == indexPath.row) {
            return &kWAIPrefDescriptors[i];
        }
    }
    return NULL;
}

static const WAIPrefDescriptor *waimmortal_descriptorForTag(NSInteger tag) {
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        if (kWAIPrefDescriptors[i].tag == tag && tag != 0) {
            return &kWAIPrefDescriptors[i];
        }
    }
    return NULL;
}

static void waimmortal_postSettingsChanged(NSString *key) {
    NSDictionary *info = key.length ? @{WAImmortalSettingsChangedKeyUserInfoKey: key} : nil;
    [[NSNotificationCenter defaultCenter] postNotificationName:WAImmortalSettingsChangedNotification object:nil userInfo:info];
}

// Settings live in their own preferences domain inside WhatsApp's container
// (Library/Preferences/com.turkbro.waimmortal.plist) instead of WhatsApp's standardUserDefaults.
static NSString *const kWAImmortalSuiteName = @"com.turkbro.waimmortal";
static NSString *const kWAImmortalMigratedKey = @"_migratedFromStandardDefaults";
// Read-only fallback for very old installs; the WhatsApp sandbox cannot write here.
#define LEGACY_PREFS_PATH @"/var/jb/var/mobile/Library/Preferences/com.turkbro.waimmortal.plist"

// Returns nil if the dedicated suite cannot be opened; never falls back to WhatsApp's standardUserDefaults.
static NSUserDefaults *waimmortal_store(void) {
    static NSUserDefaults *store = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSUserDefaults *suite = [[NSUserDefaults alloc] initWithSuiteName:kWAImmortalSuiteName];
        if (suite && suite != [NSUserDefaults standardUserDefaults]) {
            store = suite;
        }
    });
    return store;
}

// In-memory fallback used only when the dedicated suite fails to initialize.
static NSMutableDictionary<NSString *, id> *waimmortal_ephemeralStore(void) {
    static NSMutableDictionary<NSString *, id> *fallback = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        fallback = [NSMutableDictionary dictionary];
    });
    return fallback;
}

// Keys written to WhatsApp's standardUserDefaults by 1.2.4 and older. Frozen on purpose:
// never add newer settings here, or the migration could move and delete unrelated
// WhatsApp preferences that happen to share a name.
typedef struct {
    const char *key;
    BOOL removeFromStandard; // NO for generic names WhatsApp itself might also use
} WAILegacyPrefKey;

static const WAILegacyPrefKey kWAILegacyPrefKeys[] = {
    {"antiViewOnce",          YES},
    {"anonymousStatus",       YES},
    {"manualBlueTicks",       YES},
    {"disableTyping",         YES},
    {"antiRevoke",            YES},
    {"hideMetaAIButton",      YES},
    {"hideChannelsTab",       YES},
    {"hideCommunitiesTab",    YES},
    {"sendHaptics",           NO},
    {"statusDownloader",      NO},
    {"callConfirm",           NO},
    {"unlimitedPinnedChats",  YES},
    {"bypassForwardLimit",    YES},
    {"voiceNoteExporter",     YES},
    {"lockAllChats",          YES},
    {"archivedChatsPosition", YES},
    {"freezeLastSeen",        YES},
    {"stealthVoiceNotes",     YES},
    {"hideOSUpdateBanner",    YES},
    {"spoofProfile",          YES},
};

// One-time move of values written by 1.2.4 and older into the dedicated domain.
static void waimmortal_migrateLegacySettings(void) {
    NSUserDefaults *store = waimmortal_store();
    NSUserDefaults *standard = [NSUserDefaults standardUserDefaults];
    if (!store || store == standard || [store boolForKey:kWAImmortalMigratedKey]) return;
    NSDictionary *legacyPlist = (access("/var/jb", F_OK) == 0) ? [NSDictionary dictionaryWithContentsOfFile:LEGACY_PREFS_PATH] : nil;
    for (size_t i = 0; i < sizeof(kWAILegacyPrefKeys) / sizeof(kWAILegacyPrefKeys[0]); i++) {
        NSString *key = [NSString stringWithUTF8String:kWAILegacyPrefKeys[i].key];
        id standardValue = [standard objectForKey:key];
        // Every legacy setting was a BOOL or NSInteger; anything else belongs to WhatsApp.
        BOOL standardIsOurs = [standardValue isKindOfClass:[NSNumber class]];
        id plistValue = legacyPlist[key];
        id value = standardIsOurs ? standardValue : ([plistValue isKindOfClass:[NSNumber class]] ? plistValue : nil);
        if (value && [store objectForKey:key] == nil) {
            [store setObject:value forKey:key];
        }
        if (standardIsOurs && kWAILegacyPrefKeys[i].removeFromStandard) {
            [standard removeObjectForKey:key];
        }
    }
    [store setBool:YES forKey:kWAImmortalMigratedKey];
}

@implementation WAImmortalSettings

+ (instancetype)sharedSettings {
    static WAImmortalSettings *shared = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        shared = [[WAImmortalSettings alloc] init];
        [shared loadSettings];
    });
    return shared;
}

- (void)loadSettings {
    waimmortal_migrateLegacySettings();
    NSUserDefaults *defaults = waimmortal_store();
    NSMutableDictionary<NSString *, id> *ephemeral = defaults ? nil : waimmortal_ephemeralStore();
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        const WAIPrefDescriptor *d = &kWAIPrefDescriptors[i];
        NSString *key = [NSString stringWithUTF8String:d->key];
        if (d->kind == WAIPrefKindBool) {
            BOOL val;
            if (defaults) {
                val = ([defaults objectForKey:key] != nil) ? [defaults boolForKey:key] : (d->defaultValue != 0);
            } else {
                NSNumber *stored = nil;
                @synchronized (ephemeral) { stored = ephemeral[key]; }
                val = stored ? [stored boolValue] : (d->defaultValue != 0);
            }
            [self setValue:@(val) forKey:key];
        } else {
            NSInteger val;
            if (defaults) {
                val = ([defaults objectForKey:key] != nil) ? [defaults integerForKey:key] : d->defaultValue;
            } else {
                NSNumber *stored = nil;
                @synchronized (ephemeral) { stored = ephemeral[key]; }
                val = stored ? [stored integerValue] : d->defaultValue;
            }
            if (val < 0 || val > d->maxValue) val = d->defaultValue;
            [self setValue:@(val) forKey:key];
        }
    }
    NSString *customVer = nil;
    NSString *customBuild = nil;
    if (defaults) {
        customVer = [defaults stringForKey:@"customSpoofVersion"];
        customBuild = [defaults stringForKey:@"customSpoofBuild"];
    } else {
        @synchronized (ephemeral) {
            customVer = [ephemeral[@"customSpoofVersion"] isKindOfClass:[NSString class]] ? ephemeral[@"customSpoofVersion"] : nil;
            customBuild = [ephemeral[@"customSpoofBuild"] isKindOfClass:[NSString class]] ? ephemeral[@"customSpoofBuild"] : nil;
        }
    }
    if (waimmortal_isValidSpoofOverride(customVer, customBuild)) {
        NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
        self.customSpoofVersion = [customVer stringByTrimmingCharactersInSet:ws];
        self.customSpoofBuild = [customBuild stringByTrimmingCharactersInSet:ws];
    } else {
        self.customSpoofVersion = @"";
        self.customSpoofBuild = @"";
    }
}

- (void)saveSettings {
    NSUserDefaults *defaults = waimmortal_store();
    NSMutableDictionary<NSString *, id> *ephemeral = defaults ? nil : waimmortal_ephemeralStore();
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        const WAIPrefDescriptor *d = &kWAIPrefDescriptors[i];
        NSString *key = [NSString stringWithUTF8String:d->key];
        id val = [self valueForKey:key];
        if (defaults) {
            if (d->kind == WAIPrefKindBool) {
                [defaults setBool:[val boolValue] forKey:key];
            } else {
                [defaults setInteger:[val integerValue] forKey:key];
            }
        } else {
            NSNumber *boxed = (d->kind == WAIPrefKindBool) ? @([val boolValue]) : @([val integerValue]);
            @synchronized (ephemeral) { ephemeral[key] = boxed; }
        }
    }
    BOOL validCustom = waimmortal_isValidSpoofOverride(self.customSpoofVersion, self.customSpoofBuild);
    NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
    NSString *ver = validCustom ? [self.customSpoofVersion stringByTrimmingCharactersInSet:ws] : nil;
    NSString *bld = validCustom ? [self.customSpoofBuild stringByTrimmingCharactersInSet:ws] : nil;
    if (defaults) {
        if (validCustom) {
            [defaults setObject:ver forKey:@"customSpoofVersion"];
            [defaults setObject:bld forKey:@"customSpoofBuild"];
        } else {
            [defaults removeObjectForKey:@"customSpoofVersion"];
            [defaults removeObjectForKey:@"customSpoofBuild"];
        }
    } else {
        @synchronized (ephemeral) {
            if (validCustom) {
                ephemeral[@"customSpoofVersion"] = ver;
                ephemeral[@"customSpoofBuild"] = bld;
            } else {
                [ephemeral removeObjectForKey:@"customSpoofVersion"];
                [ephemeral removeObjectForKey:@"customSpoofBuild"];
            }
        }
    }
}

- (void)resetToDefaults {
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        const WAIPrefDescriptor *d = &kWAIPrefDescriptors[i];
        NSString *key = [NSString stringWithUTF8String:d->key];
        if (d->kind == WAIPrefKindBool) {
            [self setValue:@(d->defaultValue != 0) forKey:key];
        } else {
            [self setValue:@(d->defaultValue) forKey:key];
        }
    }
    self.customSpoofVersion = @"";
    self.customSpoofBuild = @"";
    [self saveSettings];
}

- (void)synchronizeSettings {
    [self saveSettings];
    [waimmortal_store() synchronize];
}

@end

UIImage *waimmortal_appIconImage(void) {
    static UIImage *icon = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSData *iconData = [NSData dataWithBytesNoCopy:(void *)kWAImmortalIconPNG length:kWAImmortalIconPNGLength freeWhenDone:NO];
        icon = [UIImage imageWithData:iconData scale:[UIScreen mainScreen].scale];
    });
    return icon;
}

UIImage *waimmortal_roundedAppIconImage(CGFloat pointSize, CGFloat cornerRadius) {
    UIImage *base = waimmortal_appIconImage();
    if (!base || pointSize <= 0.0) return nil;
    CGSize size = CGSizeMake(pointSize, pointSize);
    CGRect rect = CGRectMake(0.0, 0.0, pointSize, pointSize);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.opaque = NO;
    fmt.scale = [UIScreen mainScreen].scale;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt];
    UIImage *rendered = [renderer imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        UIBezierPath *clip = [UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:cornerRadius];
        [clip addClip];
        [base drawInRect:rect];
        UIBezierPath *border = [UIBezierPath bezierPathWithRoundedRect:CGRectInset(rect, 0.25, 0.25) cornerRadius:cornerRadius];
        border.lineWidth = 0.5;
        [[UIColor colorWithWhite:0.5 alpha:0.25] setStroke];
        [border stroke];
    }];
    return [rendered imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

// -------------------------------------------------------------
// In-App Settings Table View Controller
// -------------------------------------------------------------
static UIColor *waimmortal_settingsBackgroundColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark) {
            return [UIColor colorWithRed:0.118 green:0.118 blue:0.125 alpha:1.0]; // #1E1E20 charcoal
        }
        return [UIColor systemGroupedBackgroundColor];
    }];
}

static UIColor *waimmortal_settingsCardColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark) {
            return [UIColor colorWithRed:0.161 green:0.161 blue:0.173 alpha:1.0]; // #29292C elevated charcoal
        }
        return [UIColor secondarySystemGroupedBackgroundColor];
    }];
}

static UIColor *waimmortal_settingsSeparatorColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark) {
            return [UIColor colorWithRed:0.227 green:0.227 blue:0.243 alpha:1.0]; // #3A3A3E
        }
        return [UIColor separatorColor];
    }];
}

static UIColor *waimmortal_settingsSegmentSelectedColor(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *traits) {
        if (traits.userInterfaceStyle == UIUserInterfaceStyleDark) {
            return [UIColor colorWithRed:0.282 green:0.282 blue:0.302 alpha:1.0]; // #48484D
        }
        return [UIColor whiteColor];
    }];
}

@interface WAImmortalSegmentedCell : UITableViewCell
@property (nonatomic, strong, readonly) UILabel *titleLabel;
@property (nonatomic, strong, readonly) UILabel *subtitleLabel;
@property (nonatomic, strong, readonly) UISegmentedControl *segmentedControl;
- (void)configureWithTitle:(NSString *)title subtitle:(NSString *)subtitle items:(NSArray<NSString *> *)items selected:(NSInteger)selected target:(id)target action:(SEL)action;
@end

@implementation WAImmortalSegmentedCell {
    UIStackView *_stack;
    NSArray<NSString *> *_lastItems;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.backgroundColor = waimmortal_settingsCardColor();
        _titleLabel = [[UILabel alloc] init];
        _titleLabel.numberOfLines = 0;
        _titleLabel.adjustsFontForContentSizeCategory = YES;
        _titleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        _titleLabel.textColor = [UIColor labelColor];

        _subtitleLabel = [[UILabel alloc] init];
        _subtitleLabel.numberOfLines = 0;
        _subtitleLabel.lineBreakMode = NSLineBreakByWordWrapping;
        _subtitleLabel.adjustsFontForContentSizeCategory = YES;
        _subtitleLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        _subtitleLabel.textColor = [UIColor secondaryLabelColor];

        _segmentedControl = [[UISegmentedControl alloc] init];
        _segmentedControl.backgroundColor = waimmortal_settingsBackgroundColor();
        _segmentedControl.selectedSegmentTintColor = waimmortal_settingsSegmentSelectedColor();

        _stack = [[UIStackView alloc] initWithArrangedSubviews:@[_titleLabel, _subtitleLabel, _segmentedControl]];
        _stack.axis = UILayoutConstraintAxisVertical;
        _stack.alignment = UIStackViewAlignmentFill;
        _stack.spacing = 6.0;
        _stack.translatesAutoresizingMaskIntoConstraints = NO;
        [_stack setCustomSpacing:10.0 afterView:_subtitleLabel];
        [self.contentView addSubview:_stack];

        UILayoutGuide *margins = self.contentView.layoutMarginsGuide;
        [NSLayoutConstraint activateConstraints:@[
            [_stack.topAnchor constraintEqualToAnchor:margins.topAnchor],
            [_stack.bottomAnchor constraintEqualToAnchor:margins.bottomAnchor],
            [_stack.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
            [_stack.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
        ]];
    }
    return self;
}

- (void)configureWithTitle:(NSString *)title subtitle:(NSString *)subtitle items:(NSArray<NSString *> *)items selected:(NSInteger)selected target:(id)target action:(SEL)action {
    _titleLabel.text = title;
    _subtitleLabel.text = subtitle;
    if (![_lastItems isEqualToArray:items]) {
        [_segmentedControl removeAllSegments];
        for (NSUInteger i = 0; i < items.count; i++) {
            [_segmentedControl insertSegmentWithTitle:items[i] atIndex:i animated:NO];
        }
        _lastItems = [items copy];
    }
    UIFont *normalFont = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    UIFont *selectedFont = [UIFont systemFontOfSize:normalFont.pointSize weight:UIFontWeightSemibold];
    [_segmentedControl setTitleTextAttributes:@{NSFontAttributeName: normalFont} forState:UIControlStateNormal];
    [_segmentedControl setTitleTextAttributes:@{NSFontAttributeName: selectedFont} forState:UIControlStateSelected];
    _segmentedControl.selectedSegmentIndex = (selected >= 0 && selected < (NSInteger)items.count) ? selected : 0;
    [_segmentedControl removeTarget:nil action:NULL forControlEvents:UIControlEventValueChanged];
    [_segmentedControl addTarget:target action:action forControlEvents:UIControlEventValueChanged];
}

@end

@implementation WAImmortalSettingsViewController {
    NSString *_cachedBiometryName;
    BOOL _authenticatingChatLock;
    UIImageView *_headerIconView;
}

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"WAImmortal";
    self.view.backgroundColor = waimmortal_settingsBackgroundColor();
    self.tableView.backgroundColor = waimmortal_settingsBackgroundColor();
    self.tableView.separatorColor = waimmortal_settingsSeparatorColor();
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    UINavigationBarAppearance *navBarAppearance = [[UINavigationBarAppearance alloc] init];
    [navBarAppearance configureWithOpaqueBackground];
    navBarAppearance.backgroundColor = waimmortal_settingsBackgroundColor();
    navBarAppearance.shadowColor = waimmortal_settingsSeparatorColor();
    UINavigationBarAppearance *scrollEdgeAppearance = [navBarAppearance copy];
    scrollEdgeAppearance.shadowColor = [UIColor clearColor];
    self.navigationItem.standardAppearance = navBarAppearance;
    self.navigationItem.compactAppearance = navBarAppearance;
    self.navigationItem.scrollEdgeAppearance = scrollEdgeAppearance;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 64.0;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 96.0)];
    header.backgroundColor = [UIColor clearColor];

    UIImageView *iconView = [[UIImageView alloc] init];
    _headerIconView = iconView;
    iconView.image = waimmortal_appIconImage();
    iconView.contentMode = UIViewContentModeScaleAspectFill;
    iconView.layer.cornerRadius = 14.0;
    if (@available(iOS 13.0, *)) {
        iconView.layer.cornerCurve = kCACornerCurveContinuous;
    }
    iconView.layer.masksToBounds = YES;
    iconView.layer.borderWidth = 0.5;
    iconView.layer.borderColor = waimmortal_settingsSeparatorColor().CGColor;
    iconView.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *titleLbl = [[UILabel alloc] init];
    titleLbl.text = [NSString stringWithFormat:@"WAImmortal v%s", WAIMMORTAL_VERSION];
    titleLbl.font = [UIFont systemFontOfSize:17.0 weight:UIFontWeightSemibold];
    titleLbl.textColor = [UIColor labelColor];
    titleLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *subLbl = [[UILabel alloc] init];
    subLbl.text = WAI_LOC(@"Deprecation bypass, privacy & UI suite", @"Sürüm aşımı, gizlilik ve arayüz paketi");
    subLbl.font = [UIFont systemFontOfSize:13.0 weight:UIFontWeightRegular];
    subLbl.textColor = [UIColor secondaryLabelColor];
    subLbl.numberOfLines = 2;
    subLbl.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[titleLbl, subLbl]];
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 3.0;
    textStack.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *rowStack = [[UIStackView alloc] initWithArrangedSubviews:@[iconView, textStack]];
    rowStack.axis = UILayoutConstraintAxisHorizontal;
    rowStack.alignment = UIStackViewAlignmentCenter;
    rowStack.spacing = 14.0;
    rowStack.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:rowStack];

    [NSLayoutConstraint activateConstraints:@[
        [iconView.widthAnchor constraintEqualToConstant:58.0],
        [iconView.heightAnchor constraintEqualToConstant:58.0],
        [rowStack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20.0],
        [rowStack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20.0],
        [rowStack.centerYAnchor constraintEqualToAnchor:header.centerYAnchor]
    ]];
    self.tableView.tableHeaderView = header;

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(dismissSelf)];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _cachedBiometryName = waimmortal_biometryName();
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (@available(iOS 13.0, *)) {
        if ([self.traitCollection hasDifferentColorAppearanceComparedToTraitCollection:previousTraitCollection]) {
            _headerIconView.layer.borderColor = waimmortal_settingsSeparatorColor().CGColor;
        }
    }
}

- (void)dismissSelf {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 5;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return WAI_LOC(@"Privacy", @"Gizlilik");
        case 1: return WAI_LOC(@"Calls & Chats", @"Aramalar ve Sohbetler");
        case 2: return WAI_LOC(@"Interface", @"Arayüz");
        case 3: return WAI_LOC(@"Media & Audio", @"Medya ve Ses");
        case 4: return WAI_LOC(@"Firmware Spoofing", @"Sürüm Maskeleme");
        default: return @"";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    switch (section) {
        case 0: return WAI_LOC(@"Manual Blue Ticks holds receipts until you reply. When turning it off or resetting settings, you can send or discard pending receipts. Force-quitting clears them. Freeze Last Seen may hide other people’s online status.", @"Manuel Mavi Tik, siz yanıt verene kadar okundu bilgisini bekletir. Özelliği kapatırken veya ayarları sıfırlarken bekleyen bilgileri gönderebilir ya da silebilirsiniz. WhatsApp’ı zorla kapatırsanız bu bilgiler silinir. Son Görülmeyi Dondur, başkalarının çevrimiçi durumunu görmenizi engelleyebilir.");
        case 1: return WAI_LOC(@"Confirm Calls prevents accidental calls. Unlimited Pinned Chats and Bypass Forward Limit remove local caps (server limits may still apply). Lock All Chats protects opened conversations only; chat-list previews and search results remain visible.", @"Aramaları Onayla yanlışlıkla aramaları önler. Sınırsız Sabitlenen Sohbet ve İletme Sınırını Aş yerel sınırları kaldırır (sunucu sınırları geçerli olabilir). Tüm Sohbetleri Kilitle yalnızca açılan sohbetleri korur; sohbet listesi önizlemeleri ve arama sonuçları görünür kalır.");
        case 2: return WAI_LOC(@"Hiding the Meta AI button leaves the regular Meta AI chat entry in your chats list intact. With Shake to Open Settings off, use the WAImmortal button in WhatsApp Settings.", @"Meta AI düğmesini gizlemek, sohbet listenizdeki normal Meta AI sohbetini etkilemez. Sallayarak Ayarları Aç kapalıyken WhatsApp Ayarlar'daki WAImmortal simgesini kullanın.");
        case 3: return WAI_LOC(@"Voice Note Exporter enables native Save / Share on voice memos to export them directly to Files.", @"Sesli Not Dışa Aktarıcı, sesli mesajlarda Dosyalar'a kaydetme ve paylaşma seçeneklerini açar.");
        case 4: return [NSString stringWithFormat:WAI_LOC(@"Auto matches your hardware to the latest Apple-patched iOS & build for WhatsApp's servers while keeping runtime checks on your installed iOS version. Restart WhatsApp after changing Spoof Profile.\n\nWAImmortal %s", @"Otomatik, çalışma zamanı kontrollerini gerçek iOS sürümünüzde tutarken cihazınızı WhatsApp sunucuları için en güncel Apple iOS sürüm ve yapısıyla eşleştirir. Profili değiştirdikten sonra WhatsApp'ı yeniden başlatın.\n\nWAImmortal %s"), WAIMMORTAL_VERSION];
        default: return @"";
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    NSInteger count = 0;
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        if (kWAIPrefDescriptors[i].section == section) {
            count++;
        }
    }
    if (section == 2) count += 1; // Archived Chats segmented cell
    if (section == 4) count += 5; // Status + Spoof Profile + Custom Override + Hook Status + Reset to Defaults
    return count;
}

NSString *waimmortal_biometryName(void) {
    LAContext *ctx = [[LAContext alloc] init];
    NSError *err = nil;
    BOOL canEval = [ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthenticationWithBiometrics error:&err];
    if (canEval || (err && err.code == LAErrorBiometryLockout)) {
        if (ctx.biometryType == LABiometryTypeFaceID) return @"Face ID";
        if (ctx.biometryType == LABiometryTypeTouchID) return @"Touch ID";
    }
    return WAI_LOC(@"Passcode", @"Parola");
}

- (NSString *)biometryName {
    if (!_cachedBiometryName) {
        _cachedBiometryName = waimmortal_biometryName();
    }
    return _cachedBiometryName;
}

- (UISwitch *)makeToggleWithTag:(NSInteger)tag isOn:(BOOL)isOn {
    UISwitch *toggle = [[UISwitch alloc] init];
    toggle.on = isOn;
    toggle.tag = tag;
    [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];
    return toggle;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];

    if (indexPath.section == 2 && indexPath.row == 3) {
        static NSString *segCellID = @"WAImmortalSegmentedCell";
        WAImmortalSegmentedCell *segCell = [tableView dequeueReusableCellWithIdentifier:segCellID];
        if (!segCell) {
            segCell = [[WAImmortalSegmentedCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:segCellID];
        }
        [segCell configureWithTitle:WAI_LOC(@"Archived Chats", @"Arşivlenmiş Sohbetler")
                           subtitle:WAI_LOC(@"Choose where Archived appears in Chats.", @"Arşivlenenlerin Sohbetler'de nerede görüneceğini seçin.")
                              items:@[WAI_LOC(@"Top", @"Üst"), WAI_LOC(@"Bottom", @"Alt"), WAI_LOC(@"Hidden", @"Gizli")]
                           selected:s.archivedChatsPosition
                             target:self
                             action:@selector(archivedPositionChanged:)];
        return segCell;
    }
    if (indexPath.section == 4 && indexPath.row == 1) {
        static NSString *segCellID = @"WAImmortalSegmentedCell";
        WAImmortalSegmentedCell *segCell = [tableView dequeueReusableCellWithIdentifier:segCellID];
        if (!segCell) {
            segCell = [[WAImmortalSegmentedCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:segCellID];
        }
        [segCell configureWithTitle:WAI_LOC(@"Spoof Profile", @"Maskeleme Profili")
                           subtitle:WAI_LOC(@"Auto (device-matched) or Safe (same-major). Applies after relaunch.", @"Otomatik (cihaza göre) veya Güvenli (aynı ana sürüm). Yeniden başlatınca uygulanır.")
                              items:@[WAI_LOC(@"Auto", @"Otomatik"), WAI_LOC(@"Safe", @"Güvenli")]
                           selected:(s.spoofProfile == 1) ? 1 : 0
                             target:self
                             action:@selector(spoofProfileChanged:)];
        return segCell;
    }

    static NSString *cellID = @"WAImmortalCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.backgroundColor = waimmortal_settingsCardColor();
        cell.textLabel.numberOfLines = 0;
        cell.textLabel.adjustsFontForContentSizeCategory = YES;
        cell.textLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.lineBreakMode = NSLineBreakByWordWrapping;
        cell.detailTextLabel.adjustsFontForContentSizeCategory = YES;
        cell.detailTextLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    }
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.textColor = [UIColor labelColor];
    cell.textLabel.textAlignment = NSTextAlignmentNatural;
    cell.detailTextLabel.text = nil;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 4 && indexPath.row == 0) {
        BOOL spoofActive = waimmortal_isNetworkSpoofActive();
        cell.textLabel.text = WAI_LOC(@"Spoofed System Version", @"Maskelenen Sistem Sürümü");
        cell.detailTextLabel.text = spoofActive
            ? [NSString stringWithFormat:WAI_LOC(@"Reported: iOS %@ (%@)\nRuntime: %@ (%@)", @"Bildirilen: iOS %@ (%@)\nÇalışma zamanı: %@ (%@)"),
                waimmortal_activeNetworkOSVersion(),
                waimmortal_activeNetworkOSBuild(),
                waimmortal_activeRuntimeOSVersion(),
                waimmortal_deviceMachineIdentifier()]
            : [NSString stringWithFormat:WAI_LOC(@"Inactive (using real OS)\nRuntime: %@ (%@)", @"Pasif (gerçek sürüm kullanılıyor)\nÇalışma zamanı: %@ (%@)"),
                waimmortal_activeRuntimeOSVersion(),
                waimmortal_deviceMachineIdentifier()];
        cell.accessoryType = spoofActive ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    }

    if (indexPath.section == 4 && indexPath.row == 2) {
        NSString *realVer = waimmortal_activeRuntimeOSVersion();
        NSString *fileVer = nil, *fileBuild = nil;
        BOOL hasFile = waimmortal_readFileSpoofOverride(&fileVer, &fileBuild);
        BOOL fileUsable = hasFile && waimmortal_isUsableSpoofOverride(fileVer, fileBuild, realVer);
        BOOL hasCustom = waimmortal_isValidSpoofOverride(s.customSpoofVersion, s.customSpoofBuild);
        BOOL customUsable = hasCustom && waimmortal_isUsableSpoofOverride(s.customSpoofVersion, s.customSpoofBuild, realVer);
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.textLabel.text = WAI_LOC(@"Custom Spoof Override", @"Özel Sürüm Geçersiz Kılma");
        if (fileUsable) {
            cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"File override active: iOS %@ (%@) via Documents/WAImmortal.spoof. Tap to edit or clear.", @"Dosya geçersiz kılma etkin: iOS %@ (%@) (Documents/WAImmortal.spoof). Düzenlemek veya temizlemek için dokunun."), fileVer, fileBuild];
        } else if (customUsable) {
            cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"iOS %@ (%@). Tap to edit or clear.", @"iOS %@ (%@). Düzenlemek veya temizlemek için dokunun."), s.customSpoofVersion, s.customSpoofBuild];
        } else if (hasFile) {
            cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"Ignored: Documents/WAImmortal.spoof (iOS %@) is older than %@. Tap to edit or clear.", @"Yoksayıldı: Documents/WAImmortal.spoof (iOS %@), %@ sürümünden eski. Düzenlemek veya temizlemek için dokunun."), fileVer, realVer];
        } else if (hasCustom) {
            cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"Ignored: iOS %@ (%@) is older than %@. Tap to update or clear.", @"Yoksayıldı: iOS %@ (%@), %@ sürümünden eski. Güncellemek veya temizlemek için dokunun."), s.customSpoofVersion, s.customSpoofBuild, realVer];
        } else {
            cell.detailTextLabel.text = WAI_LOC(@"Off (using built-in table). Tap to set a custom iOS version & build.", @"Kapalı (yerleşik tablo kullanılıyor). Özel iOS sürümü ve yapısı girmek için dokunun.");
        }
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }

    if (indexPath.section == 4 && indexPath.row == 4) {
        NSArray<NSString *> *missing = waimmortal_missingHooks();
        NSUInteger total = waimmortal_checkedHooksCount();
        NSUInteger ran = total - missing.count - waimmortal_unobservedHooks().count;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.textLabel.text = WAI_LOC(@"Hook Status", @"Kanca Durumu");
        cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"%lu of %lu ran this session. %lu missing.", @"Bu oturumda %lu / %lu kanca çalıştı. %lu eksik."), (unsigned long)ran, (unsigned long)total, (unsigned long)missing.count];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (missing.count) cell.textLabel.textColor = [UIColor systemOrangeColor];
        return cell;
    }

    if (indexPath.section == 4 && indexPath.row == 5) {
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.textLabel.text = WAI_LOC(@"Reset to Defaults", @"Varsayılanlara Sıfırla");
        cell.textLabel.textColor = [UIColor systemRedColor];
        cell.detailTextLabel.text = WAI_LOC(@"Restore all WAImmortal preferences to their defaults.", @"Tüm WAImmortal tercihlerini varsayılan değerlerine döndür.");
        return cell;
    }

    const WAIPrefDescriptor *d = waimmortal_descriptorForIndexPath(indexPath);
    if (d) {
        NSString *key = [NSString stringWithUTF8String:d->key];
        cell.textLabel.text = WAI_LOC([NSString stringWithUTF8String:d->titleEN], [NSString stringWithUTF8String:d->titleTR]);
        NSString *sub = WAI_LOC([NSString stringWithUTF8String:d->subtitleEN], [NSString stringWithUTF8String:d->subtitleTR]);
        cell.detailTextLabel.text = d->requiresBiometrySubtitle ? [NSString stringWithFormat:sub, [self biometryName]] : sub;
        BOOL isOn = [[s valueForKey:key] boolValue];
        UISwitch *toggle = [self makeToggleWithTag:d->tag isOn:isOn];
        if (d->requiresAuthOnDisable) {
            toggle.enabled = !_authenticatingChatLock;
        }
        cell.accessoryView = toggle;
    }
    return cell;
}

- (NSIndexPath *)indexPathForPrefKey:(const char *)key {
    if (!key) return nil;
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        if (strcmp(kWAIPrefDescriptors[i].key, key) == 0 &&
            kWAIPrefDescriptors[i].section >= 0 &&
            kWAIPrefDescriptors[i].row >= 0) {
            return [NSIndexPath indexPathForRow:kWAIPrefDescriptors[i].row inSection:kWAIPrefDescriptors[i].section];
        }
    }
    return nil;
}

- (void)changeChatLock:(UISwitch *)sender {
    WAImmortalSettings *settings = [WAImmortalSettings sharedSettings];
    if (_authenticatingChatLock) {
        [sender setOn:settings.lockAllChats animated:NO];
        return;
    }
    BOOL enabling = sender.isOn;
    LAContext *context = [[LAContext alloc] init];
    NSError *error = nil;
    if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&error]) {
        if (!enabling && error && error.code == LAErrorPasscodeNotSet) {
            settings.lockAllChats = NO;
            [settings saveSettings];
            waimmortal_postSettingsChanged(@"lockAllChats");
            return;
        }
        [sender setOn:settings.lockAllChats animated:YES];
        NSString *message = (error && error.code == LAErrorPasscodeNotSet)
            ? WAI_LOC(@"Set a device passcode in iOS Settings first.", @"Önce iOS Ayarlar'da bir cihaz parolası ayarlayın.")
            : (error.localizedDescription.length > 0 ? error.localizedDescription : WAI_LOC(@"Authentication is currently unavailable.", @"Kimlik doğrulama şu anda kullanılamıyor."));
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Chat Lock", @"Sohbet Kilidi") message:message preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }
    if (enabling) {
        settings.lockAllChats = YES;
        [settings saveSettings];
        waimmortal_postSettingsChanged(@"lockAllChats");
        return;
    }
    _authenticatingChatLock = YES;
    [sender setOn:YES animated:NO];
    sender.enabled = NO;
    __weak typeof(self) weakSelf = self;
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:WAI_LOC(@"Turn off Lock All Chats", @"Tüm Sohbetleri Kilitle özelliğini kapat")
                      reply:^(BOOL success, NSError *authError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            WAImmortalSettingsViewController *strongSelf = weakSelf;
            if (success) {
                settings.lockAllChats = NO;
                [settings saveSettings];
                waimmortal_postSettingsChanged(@"lockAllChats");
            }
            if (!strongSelf) return;
            strongSelf->_authenticatingChatLock = NO;
            if (!strongSelf.isViewLoaded) return;
            NSIndexPath *ip = [strongSelf indexPathForPrefKey:"lockAllChats"];
            if (ip && [strongSelf.tableView.indexPathsForVisibleRows containsObject:ip]) {
                [strongSelf.tableView reloadRowsAtIndexPaths:@[ip] withRowAnimation:UITableViewRowAnimationNone];
            } else {
                [strongSelf.tableView reloadData];
            }
        });
    }];
}

- (void)finishReceiptDecision:(WAIReceiptDecision)decision resetting:(BOOL)resetting {
    if (waimmortal_disableManualTicks(decision)) {
        if (resetting) {
            [self applyResetToDefaults];
        } else {
            [[WAImmortalSettings sharedSettings] saveSettings];
            waimmortal_postSettingsChanged(@"manualBlueTicks");
            [self.tableView reloadData];
        }
        return;
    }
    NSString *title = resetting ? WAI_LOC(@"Reset Settings?", @"Ayarlar sıfırlansın mı?") : WAI_LOC(@"Turn Off Manual Blue Ticks?", @"Manuel Mavi Tik kapatılsın mı?");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title
        message:WAI_LOC(@"Send pending read receipts for all chats or discard them? Receipts already sent cannot be recalled.", @"Tüm sohbetlerde bekleyen okundu bilgileri gönderilsin mi, silinsin mi? Gönderilen bilgiler geri alınamaz.")
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Send", @"Gönder") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [weakSelf finishReceiptDecision:WAIReceiptSend resetting:resetting];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Discard", @"Sil") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [weakSelf finishReceiptDecision:WAIReceiptDiscard resetting:resetting];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Cancel", @"İptal") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)switchChanged:(UISwitch *)sender {
    const WAIPrefDescriptor *d = waimmortal_descriptorForTag(sender.tag);
    if (!d) return;
    if (d->requiresAuthOnDisable) {
        [self changeChatLock:sender];
        return;
    }
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    NSString *key = [NSString stringWithUTF8String:d->key];
    if ([key isEqualToString:@"manualBlueTicks"] && !sender.isOn) {
        [sender setOn:s.manualBlueTicks animated:NO];
        [self finishReceiptDecision:WAIReceiptAskIfPending resetting:NO];
        return;
    }
    [s setValue:@(sender.isOn) forKey:key];
    [s saveSettings];
    waimmortal_postSettingsChanged(key);
}

- (BOOL)prepareForRestart {
    [[WAImmortalSettings sharedSettings] synchronizeSettings];
    return waimmortal_flushRevokedStoreSync();
}

- (void)promptRestartForSpoofChange:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Restart Required", @"Yeniden Başlatma Gerekli")
                                                                   message:message
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Later", @"Sonra") style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Close WhatsApp", @"WhatsApp'ı Kapat") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        if (![weakSelf prepareForRestart]) {
            UIAlertController *failure = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Couldn’t Save Deletion Markers", @"Silinme işaretleri kaydedilemedi")
                message:WAI_LOC(@"WhatsApp stayed open to avoid losing recent markers. Try again later.", @"Son işaretlerin kaybolmaması için WhatsApp açık kaldı. Daha sonra tekrar deneyin.")
                preferredStyle:UIAlertControllerStyleAlert];
            [failure addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
            [weakSelf presentViewController:failure animated:YES completion:nil];
            return;
        }
        exit(0);
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)spoofProfileChanged:(UISegmentedControl *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    s.spoofProfile = (sender.selectedSegmentIndex == 1) ? 1 : 0;
    [s saveSettings];
    waimmortal_postSettingsChanged(@"spoofProfile");
    [self promptRestartForSpoofChange:WAI_LOC(@"Your changes will take effect the next time WhatsApp opens. Close WhatsApp now and reopen it manually.", @"Değişiklikler WhatsApp bir sonraki açıldığında geçerli olacak. WhatsApp'ı şimdi kapatıp tekrar açın.")];
}

- (BOOL)removeFileSpoofOverrideIfNeeded {
    NSString *path = waimmortal_spoofOverrideFilePath();
    NSFileManager *fm = [NSFileManager defaultManager];
    if (![fm fileExistsAtPath:path]) return YES;
    return [fm removeItemAtPath:path error:nil] && ![fm fileExistsAtPath:path];
}

- (void)showFileOverrideRemovalFailedAlert {
    UIAlertController *err = [UIAlertController alertControllerWithTitle:WAI_LOC(@"File Override Still Present", @"Dosya Geçersiz Kılma Hâlâ Mevcut")
                                                                 message:WAI_LOC(@"Couldn't delete Documents/WAImmortal.spoof. Remove it manually in Filza so Settings overrides can take effect.", @"Documents/WAImmortal.spoof silinemedi. Ayar değişikliklerinin geçerli olması için Filza ile manuel olarak silin.")
                                                          preferredStyle:UIAlertControllerStyleAlert];
    [err addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:err animated:YES completion:nil];
}

- (void)editCustomSpoofOverride {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    NSString *realVer = waimmortal_activeRuntimeOSVersion();
    NSString *fileVer = nil, *fileBuild = nil;
    BOOL hasFile = waimmortal_readFileSpoofOverride(&fileVer, &fileBuild);
    BOOL fileUsable = hasFile && waimmortal_isUsableSpoofOverride(fileVer, fileBuild, realVer);
    BOOL hasFileOnDisk = [[NSFileManager defaultManager] fileExistsAtPath:waimmortal_spoofOverrideFilePath()];
    BOOL hasExisting = waimmortal_isValidSpoofOverride(s.customSpoofVersion, s.customSpoofBuild);
    NSString *promptMsg;
    if (fileUsable) {
        promptMsg = [NSString stringWithFormat:WAI_LOC(@"Documents/WAImmortal.spoof currently sets iOS %@ (%@) and overrides Settings. Saving or clearing here will remove that file.", @"Documents/WAImmortal.spoof şu anda iOS %@ (%@) olarak ayarlı ve Ayarlar'ı geçersiz kılıyor. Burada kaydetmek veya temizlemek bu dosyayı kaldırır."), fileVer, fileBuild];
    } else if (hasFile) {
        promptMsg = [NSString stringWithFormat:WAI_LOC(@"Documents/WAImmortal.spoof sets iOS %@ (%@), which is older than %@ and currently ignored. Saving or clearing here will remove that file.", @"Documents/WAImmortal.spoof, %@ sürümünden eski olan iOS %@ (%@) ayarını içeriyor ve şu anda yoksayılıyor. Burada kaydetmek veya temizlemek bu dosyayı kaldırır."),
            waimmortal_isTurkishUI() ? realVer : fileVer,
            waimmortal_isTurkishUI() ? fileVer : fileBuild,
            waimmortal_isTurkishUI() ? fileBuild : realVer];
    } else {
        promptMsg = WAI_LOC(@"Enter an iOS version (e.g. 27.3.2) and build (e.g. 24C105) to override the built-in spoof table.", @"Yerleşik maskeleme tablosunu geçersiz kılmak için bir iOS sürümü (örn. 27.3.2) ve yapısı (örn. 24C105) girin.");
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Custom Spoof Override", @"Özel Sürüm Geçersiz Kılma")
                                                                   message:promptMsg
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = WAI_LOC(@"iOS Version (e.g. 27.3.2)", @"iOS Sürümü (örn. 27.3.2)");
        tf.text = hasExisting ? s.customSpoofVersion : (hasFile ? fileVer : @"");
        tf.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = WAI_LOC(@"Build (e.g. 24C105)", @"Yapı (örn. 24C105)");
        tf.text = hasExisting ? s.customSpoofBuild : (hasFile ? fileBuild : @"");
        tf.autocapitalizationType = UITextAutocapitalizationTypeAllCharacters;
        tf.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak UIAlertController *weakAlert = alert;
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Save", @"Kaydet") style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        UIAlertController *strongAlert = weakAlert;
        WAImmortalSettingsViewController *strongSelf = weakSelf;
        if (!strongAlert || !strongSelf) return;
        NSCharacterSet *ws = [NSCharacterSet whitespaceAndNewlineCharacterSet];
        NSString *ver = [strongAlert.textFields[0].text stringByTrimmingCharactersInSet:ws] ?: @"";
        NSString *bld = [strongAlert.textFields[1].text stringByTrimmingCharactersInSet:ws] ?: @"";
        if (ver.length == 0 && bld.length == 0) {
            if (hasExisting || hasFileOnDisk) {
                s.customSpoofVersion = @"";
                s.customSpoofBuild = @"";
                [s saveSettings];
                BOOL fileRemoved = [strongSelf removeFileSpoofOverrideIfNeeded];
                [strongSelf.tableView reloadData];
                if (!fileRemoved) {
                    [strongSelf showFileOverrideRemovalFailedAlert];
                    return;
                }
                [strongSelf promptRestartForSpoofChange:WAI_LOC(@"Custom override cleared. Close WhatsApp now and reopen it manually to use the built-in spoof table.", @"Özel geçersiz kılma temizlendi. Yerleşik tabloyu kullanmak için WhatsApp'ı şimdi kapatıp tekrar açın.")];
            }
            return;
        }
        if (!waimmortal_isValidSpoofOverride(ver, bld)) {
            UIAlertController *err = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Invalid Format", @"Geçersiz Biçim")
                                                                         message:WAI_LOC(@"Use a numeric iOS version (like 27.3.2) and an alphanumeric build (like 24C105).", @"Sayısal bir iOS sürümü (örn. 27.3.2) ve alfasayısal bir yapı (örn. 24C105) girin.")
                                                                  preferredStyle:UIAlertControllerStyleAlert];
            [err addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
            [strongSelf presentViewController:err animated:YES completion:nil];
            return;
        }
        NSString *realVer = waimmortal_activeRuntimeOSVersion();
        BOOL realIsNumeric = (realVer.length > 0 && [realVer characterAtIndex:0] >= '0' && [realVer characterAtIndex:0] <= '9');
        if (realIsNumeric && [ver compare:realVer options:NSNumericSearch] == NSOrderedAscending) {
            UIAlertController *err = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Version Too Old", @"Sürüm Çok Eski")
                                                                         message:[NSString stringWithFormat:WAI_LOC(@"Custom iOS version must be %@ or newer.", @"Özel iOS sürümü %@ veya daha yeni olmalıdır."), realVer]
                                                                  preferredStyle:UIAlertControllerStyleAlert];
            [err addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
            [strongSelf presentViewController:err animated:YES completion:nil];
            return;
        }
        s.customSpoofVersion = ver;
        s.customSpoofBuild = bld;
        [s saveSettings];
        BOOL fileRemoved = [strongSelf removeFileSpoofOverrideIfNeeded];
        [strongSelf.tableView reloadData];
        if (!fileRemoved) {
            [strongSelf showFileOverrideRemovalFailedAlert];
            return;
        }
        [strongSelf promptRestartForSpoofChange:WAI_LOC(@"Custom spoof override saved. Close WhatsApp now and reopen it manually to apply.", @"Özel sürüm geçersiz kılma kaydedildi. Uygulamak için WhatsApp'ı şimdi kapatıp tekrar açın.")];
    }]];
    if (hasExisting || hasFileOnDisk) {
        [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Clear", @"Temizle") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            WAImmortalSettingsViewController *strongSelf = weakSelf;
            if (!strongSelf) return;
            s.customSpoofVersion = @"";
            s.customSpoofBuild = @"";
            [s saveSettings];
            BOOL fileRemoved = [strongSelf removeFileSpoofOverrideIfNeeded];
            [strongSelf.tableView reloadData];
            if (!fileRemoved) {
                [strongSelf showFileOverrideRemovalFailedAlert];
                return;
            }
            [strongSelf promptRestartForSpoofChange:WAI_LOC(@"Custom override cleared. Close WhatsApp now and reopen it manually to use the built-in spoof table.", @"Özel geçersiz kılma temizlendi. Yerleşik tabloyu kullanmak için WhatsApp'ı şimdi kapatıp tekrar açın.")];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Cancel", @"İptal") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)showHookStatusDetails {
    NSArray<NSString *> *missing = waimmortal_missingHooks();
    NSUInteger total = waimmortal_checkedHooksCount();
    NSString *title = WAI_LOC(@"Hook Status", @"Kanca Durumu");
    NSArray<NSString *> *idle = waimmortal_unobservedHooks();
    NSUInteger ran = total - missing.count - idle.count;
    NSMutableString *msg = [NSMutableString stringWithFormat:WAI_LOC(@"%lu of %lu ran since launch. A call confirms the hook ran. It doesn’t verify the result. Unused features may stay idle.", @"Uygulama açıldığından beri %lu / %lu kanca çalıştı. Çağrı, kancanın çalıştığını gösterir. Sonucu doğrulamaz. Kullanmadığınız özellikler henüz çağrılmamış olabilir."), (unsigned long)ran, (unsigned long)total];
    if (missing.count) [msg appendFormat:WAI_LOC(@"\n\nMissing (%lu)\n%@", @"\n\nEksik (%lu)\n%@"), (unsigned long)missing.count, [missing componentsJoinedByString:@"\n"]];
    if (idle.count) [msg appendFormat:WAI_LOC(@"\n\nNot called yet (%lu)\n%@", @"\n\nHenüz çağrılmadı (%lu)\n%@"), (unsigned long)idle.count, [idle componentsJoinedByString:@"\n"]];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)archivedPositionChanged:(UISegmentedControl *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    NSInteger idx = sender.selectedSegmentIndex;
    s.archivedChatsPosition = (idx >= 0 && idx <= 2) ? idx : 0;
    [s saveSettings];
    waimmortal_postSettingsChanged(@"archivedChatsPosition");
}

- (void)performResetToDefaults {
    [self finishReceiptDecision:WAIReceiptAskIfPending resetting:YES];
}

- (void)applyResetToDefaults {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    BOOL hasFileOverride = [[NSFileManager defaultManager] fileExistsAtPath:waimmortal_spoofOverrideFilePath()];
    BOOL spoofChanged = (s.spoofProfile != 0) ||
                        waimmortal_isValidSpoofOverride(s.customSpoofVersion, s.customSpoofBuild) ||
                        hasFileOverride;
    [s resetToDefaults];
    [s synchronizeSettings];
    BOOL fileRemoved = [self removeFileSpoofOverrideIfNeeded];
    waimmortal_postSettingsChanged(nil);
    [self.tableView reloadData];
    if (!fileRemoved) {
        [self showFileOverrideRemovalFailedAlert];
        return;
    }
    if (spoofChanged) {
        [self promptRestartForSpoofChange:WAI_LOC(@"Spoof settings were reset to Auto. Close WhatsApp now and reopen it manually to apply.", @"Maskeleme ayarları Otomatik olarak sıfırlandı. Uygulamak için WhatsApp'ı şimdi kapatıp tekrar açın.")];
    }
}

- (void)confirmResetToDefaults {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Reset Settings?", @"Ayarlar Sıfırlansın mı?")
                                                                   message:WAI_LOC(@"All WAImmortal options will return to their default values.", @"Tüm WAImmortal seçenekleri varsayılan değerlerine dönecek.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Cancel", @"İptal") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Reset", @"Sıfırla") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        WAImmortalSettingsViewController *strongSelf = weakSelf;
        if (!strongSelf) return;
        WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
        if (!s.lockAllChats) {
            [strongSelf performResetToDefaults];
            return;
        }
        LAContext *context = [[LAContext alloc] init];
        NSError *err = nil;
        if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&err]) {
            if (err && err.code == LAErrorPasscodeNotSet) {
                [strongSelf performResetToDefaults];
                return;
            }
            NSString *message = (err.localizedDescription.length > 0)
                ? err.localizedDescription
                : WAI_LOC(@"Authentication is currently unavailable.", @"Kimlik doğrulama şu anda kullanılamıyor.");
            UIAlertController *failAlert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Reset Settings", @"Ayarları Sıfırla")
                                                                               message:message
                                                                        preferredStyle:UIAlertControllerStyleAlert];
            [failAlert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
            [strongSelf presentViewController:failAlert animated:YES completion:nil];
            return;
        }
        [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:WAI_LOC(@"Reset WAImmortal settings", @"WAImmortal ayarlarını sıfırla")
                          reply:^(BOOL success, NSError *authError) {
            dispatch_async(dispatch_get_main_queue(), ^{
                WAImmortalSettingsViewController *replySelf = weakSelf;
                if (success && replySelf) {
                    [replySelf performResetToDefaults];
                }
            });
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 4 && indexPath.row == 2) {
        [self editCustomSpoofOverride];
    } else if (indexPath.section == 4 && indexPath.row == 4) {
        [self showHookStatusDetails];
    } else if (indexPath.section == 4 && indexPath.row == 5) {
        [self confirmResetToDefaults];
    }
}

@end
