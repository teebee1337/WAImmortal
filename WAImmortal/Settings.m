#import "Settings.h"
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
    {"hideOSUpdateBanner",   WAIPrefKindBool,    1, 1,  4, 2, 500, "Hide OS Update Banner",    "iOS Güncelleme Uyarısını Gizle","Suppresses iOS update warning banners & alerts",               "iOS güncelleme uyarı şeritlerini ve pencerelerini gizler",      NO,  NO},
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

static NSUserDefaults *waimmortal_store(void) {
    static NSUserDefaults *store = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        store = [[NSUserDefaults alloc] initWithSuiteName:kWAImmortalSuiteName] ?: [NSUserDefaults standardUserDefaults];
    });
    return store;
}

// One-time move of values written by 1.2.4 and older into the dedicated domain.
static void waimmortal_migrateLegacySettings(void) {
    NSUserDefaults *store = waimmortal_store();
    NSUserDefaults *standard = [NSUserDefaults standardUserDefaults];
    if (store == standard || [store boolForKey:kWAImmortalMigratedKey]) return;
    NSDictionary *legacyPlist = (access("/var/jb", F_OK) == 0) ? [NSDictionary dictionaryWithContentsOfFile:LEGACY_PREFS_PATH] : nil;
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        NSString *key = [NSString stringWithUTF8String:kWAIPrefDescriptors[i].key];
        id value = [standard objectForKey:key] ?: legacyPlist[key];
        if (value && [store objectForKey:key] == nil) {
            [store setObject:value forKey:key];
        }
        if ([standard objectForKey:key] != nil) {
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
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        const WAIPrefDescriptor *d = &kWAIPrefDescriptors[i];
        NSString *key = [NSString stringWithUTF8String:d->key];
        if (d->kind == WAIPrefKindBool) {
            BOOL val = ([defaults objectForKey:key] != nil) ? [defaults boolForKey:key] : (d->defaultValue != 0);
            [self setValue:@(val) forKey:key];
        } else {
            NSInteger val = ([defaults objectForKey:key] != nil) ? [defaults integerForKey:key] : d->defaultValue;
            if (val < 0 || val > d->maxValue) val = d->defaultValue;
            [self setValue:@(val) forKey:key];
        }
    }
}

- (void)saveSettings {
    NSUserDefaults *defaults = waimmortal_store();
    for (size_t i = 0; i < kWAIPrefDescriptorCount; i++) {
        const WAIPrefDescriptor *d = &kWAIPrefDescriptors[i];
        NSString *key = [NSString stringWithUTF8String:d->key];
        id val = [self valueForKey:key];
        if (d->kind == WAIPrefKindBool) {
            [defaults setBool:[val boolValue] forKey:key];
        } else {
            [defaults setInteger:[val integerValue] forKey:key];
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
    [self saveSettings];
}

- (void)synchronizeSettings {
    [self saveSettings];
    [waimmortal_store() synchronize];
}

@end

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
    NSData *iconData = [NSData dataWithBytesNoCopy:(void *)kWAImmortalIconPNG length:kWAImmortalIconPNGLength freeWhenDone:NO];
    iconView.image = [UIImage imageWithData:iconData scale:[UIScreen mainScreen].scale];
    iconView.contentMode = UIViewContentModeScaleAspectFill;
    iconView.layer.cornerRadius = 14.0;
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
        case 0: return WAI_LOC(@"Manual Blue Ticks only dispatches read receipts once you actually send a reply in that chat (pending receipts are kept in memory and clear if WhatsApp is force-quit). Freeze Last Seen can also stop WhatsApp from showing you other people's online status.", @"Manuel Mavi Tik, okundu bilgisini yalnızca o sohbette yanıt gönderdiğinizde iletir (bekleyen bilgiler bellekte tutulur ve WhatsApp zorla kapatıldığında temizlenir). Son Görülmeyi Dondur, başkalarının çevrimiçi durumunu görmenizi de engelleyebilir.");
        case 1: return WAI_LOC(@"Confirm Calls prevents accidental calls. Unlimited Pinned Chats and Bypass Forward Limit remove local caps (server limits may still apply). Lock All Chats protects opened conversations only; chat-list previews and search results remain visible.", @"Aramaları Onayla yanlışlıkla aramaları önler. Sınırsız Sabitlenen Sohbet ve İletme Sınırını Aş yerel sınırları kaldırır (sunucu sınırları geçerli olabilir). Tüm Sohbetleri Kilitle yalnızca açılan sohbetleri korur; sohbet listesi önizlemeleri ve arama sonuçları görünür kalır.");
        case 2: return WAI_LOC(@"Hiding the Meta AI button leaves the regular Meta AI chat entry in your chats list intact. With Shake to Open Settings off, use the shield button in WhatsApp Settings.", @"Meta AI düğmesini gizlemek, sohbet listenizdeki normal Meta AI sohbetini etkilemez. Sallayarak Ayarları Aç kapalıyken WhatsApp Ayarlar'daki kalkan simgesini kullanın.");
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
    if (section == 4) count += 3; // Status + Spoof Profile + Reset to Defaults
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

    if (indexPath.section == 4 && indexPath.row == 3) {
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
        cell.accessoryView = [self makeToggleWithTag:d->tag isOn:isOn];
    }
    return cell;
}

- (void)changeChatLock:(UISwitch *)sender {
    WAImmortalSettings *settings = [WAImmortalSettings sharedSettings];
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
    [sender setOn:YES animated:NO];
    sender.enabled = NO;
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:WAI_LOC(@"Turn off Lock All Chats", @"Tüm Sohbetleri Kilitle özelliğini kapat")
                      reply:^(BOOL success, NSError *authError) {
        dispatch_async(dispatch_get_main_queue(), ^{
            sender.enabled = YES;
            if (success) {
                settings.lockAllChats = NO;
                [settings saveSettings];
                [sender setOn:NO animated:YES];
                waimmortal_postSettingsChanged(@"lockAllChats");
            }
        });
    }];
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
    [s setValue:@(sender.isOn) forKey:key];
    [s saveSettings];
    waimmortal_postSettingsChanged(key);
}

- (void)spoofProfileChanged:(UISegmentedControl *)sender {
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    s.spoofProfile = (sender.selectedSegmentIndex == 1) ? 1 : 0;
    [s saveSettings];
    waimmortal_postSettingsChanged(@"spoofProfile");

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Restart Required", @"Yeniden Başlatma Gerekli")
                                                                   message:WAI_LOC(@"Your changes will take effect the next time WhatsApp opens. Close WhatsApp now and reopen it manually.", @"Değişiklikler WhatsApp bir sonraki açıldığında geçerli olacak. WhatsApp'ı şimdi kapatıp tekrar açın.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Later", @"Sonra") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Close WhatsApp", @"WhatsApp'ı Kapat") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        [s synchronizeSettings];
        exit(0);
    }]];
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
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    BOOL profileChanged = (s.spoofProfile != 0);
    [s resetToDefaults];
    [s synchronizeSettings];
    waimmortal_postSettingsChanged(nil);
    [self.tableView reloadData];
    if (profileChanged) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Restart Required", @"Yeniden Başlatma Gerekli")
                                                                       message:WAI_LOC(@"Spoof Profile was reset to Auto. Close WhatsApp now and reopen it manually to apply.", @"Maskeleme Profili Otomatik olarak sıfırlandı. Uygulamak için WhatsApp'ı şimdi kapatıp tekrar açın.")
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Later", @"Sonra") style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Close WhatsApp", @"WhatsApp'ı Kapat") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
            exit(0);
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    }
}

- (void)confirmResetToDefaults {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Reset Settings?", @"Ayarlar Sıfırlansın mı?")
                                                                   message:WAI_LOC(@"All WAImmortal options will return to their default values.", @"Tüm WAImmortal seçenekleri varsayılan değerlerine dönecek.")
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Cancel", @"İptal") style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"Reset", @"Sıfırla") style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
        WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
        if (!s.lockAllChats) {
            [self performResetToDefaults];
            return;
        }
        LAContext *context = [[LAContext alloc] init];
        NSError *err = nil;
        if (![context canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication error:&err]) {
            if (err && err.code == LAErrorPasscodeNotSet) {
                [self performResetToDefaults];
                return;
            }
            NSString *message = (err.localizedDescription.length > 0)
                ? err.localizedDescription
                : WAI_LOC(@"Authentication is currently unavailable.", @"Kimlik doğrulama şu anda kullanılamıyor.");
            UIAlertController *failAlert = [UIAlertController alertControllerWithTitle:WAI_LOC(@"Reset Settings", @"Ayarları Sıfırla")
                                                                               message:message
                                                                        preferredStyle:UIAlertControllerStyleAlert];
            [failAlert addAction:[UIAlertAction actionWithTitle:WAI_LOC(@"OK", @"Tamam") style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:failAlert animated:YES completion:nil];
            return;
        }
        [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:WAI_LOC(@"Reset WAImmortal settings", @"WAImmortal ayarlarını sıfırla")
                          reply:^(BOOL success, NSError *authError) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (success) {
                    [self performResetToDefaults];
                }
            });
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 4 && indexPath.row == 3) {
        [self confirmResetToDefaults];
    }
}

@end
