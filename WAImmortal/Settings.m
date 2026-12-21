#import "Settings.h"
#import "WAImmortalShared.h"
#import "WALocalizedStrings.h"
#import <LocalAuthentication/LocalAuthentication.h>
#include <stdlib.h>
#include <unistd.h>

NSString *const WAImmortalSettingsChangedNotification = @"WAImmortalSettingsChangedNotification";
NSString *const WAImmortalSettingsChangedKeyUserInfoKey = @"key";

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

static NSArray<NSString *> *waimmortal_settingKeys(void) {
    return @[@"antiViewOnce", @"anonymousStatus", @"manualBlueTicks", @"disableTyping", @"antiRevoke",
             @"hideMetaAIButton", @"hideChannelsTab", @"hideCommunitiesTab", @"sendHaptics", @"statusDownloader",
             @"callConfirm", @"unlimitedPinnedChats", @"bypassForwardLimit", @"voiceNoteExporter", @"lockAllChats",
             @"archivedChatsPosition", @"freezeLastSeen", @"stealthVoiceNotes", @"hideOSUpdateBanner", @"spoofProfile",
             @"shakeToOpen"];
}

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
    for (NSString *key in waimmortal_settingKeys()) {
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

    // Read with smart defaults (mostly enabled for privacy/anti-expiry features)
    self.antiViewOnce = [self boolForKey:@"antiViewOnce" defaults:defaults defaultVal:YES];
    self.anonymousStatus = [self boolForKey:@"anonymousStatus" defaults:defaults defaultVal:YES];
    self.manualBlueTicks = [self boolForKey:@"manualBlueTicks" defaults:defaults defaultVal:NO];
    self.disableTyping = [self boolForKey:@"disableTyping" defaults:defaults defaultVal:YES];
    self.antiRevoke = [self boolForKey:@"antiRevoke" defaults:defaults defaultVal:YES];
    self.hideMetaAIButton = [self boolForKey:@"hideMetaAIButton" defaults:defaults defaultVal:YES];
    self.hideChannelsTab = [self boolForKey:@"hideChannelsTab" defaults:defaults defaultVal:NO];
    self.hideCommunitiesTab = [self boolForKey:@"hideCommunitiesTab" defaults:defaults defaultVal:NO];
    self.sendHaptics = [self boolForKey:@"sendHaptics" defaults:defaults defaultVal:YES];
    self.statusDownloader = [self boolForKey:@"statusDownloader" defaults:defaults defaultVal:YES];
    self.callConfirm = [self boolForKey:@"callConfirm" defaults:defaults defaultVal:YES];
    self.unlimitedPinnedChats = [self boolForKey:@"unlimitedPinnedChats" defaults:defaults defaultVal:NO];
    self.bypassForwardLimit = [self boolForKey:@"bypassForwardLimit" defaults:defaults defaultVal:NO];
    self.voiceNoteExporter = [self boolForKey:@"voiceNoteExporter" defaults:defaults defaultVal:YES];
    self.lockAllChats = [self boolForKey:@"lockAllChats" defaults:defaults defaultVal:NO];
    NSInteger archivedPos = [self integerForKey:@"archivedChatsPosition" defaults:defaults defaultVal:0];
    self.archivedChatsPosition = (archivedPos >= 0 && archivedPos <= 2) ? archivedPos : 0;
    self.freezeLastSeen = [self boolForKey:@"freezeLastSeen" defaults:defaults defaultVal:NO];
    self.stealthVoiceNotes = [self boolForKey:@"stealthVoiceNotes" defaults:defaults defaultVal:YES];
    self.hideOSUpdateBanner = [self boolForKey:@"hideOSUpdateBanner" defaults:defaults defaultVal:YES];
    self.spoofProfile = ([self integerForKey:@"spoofProfile" defaults:defaults defaultVal:0] == 1) ? 1 : 0;
    self.shakeToOpen = [self boolForKey:@"shakeToOpen" defaults:defaults defaultVal:YES];
}

- (NSInteger)integerForKey:(NSString *)key defaults:(NSUserDefaults *)defaults defaultVal:(NSInteger)defaultVal {
    if ([defaults objectForKey:key] != nil) {
        return [defaults integerForKey:key];
    }
    return defaultVal;
}

- (BOOL)boolForKey:(NSString *)key defaults:(NSUserDefaults *)defaults defaultVal:(BOOL)defaultVal {
    if ([defaults objectForKey:key] != nil) {
        return [defaults boolForKey:key];
    }
    return defaultVal;
}

- (void)saveSettings {
    NSUserDefaults *defaults = waimmortal_store();
    [defaults setBool:self.antiViewOnce forKey:@"antiViewOnce"];
    [defaults setBool:self.anonymousStatus forKey:@"anonymousStatus"];
    [defaults setBool:self.manualBlueTicks forKey:@"manualBlueTicks"];
    [defaults setBool:self.disableTyping forKey:@"disableTyping"];
    [defaults setBool:self.antiRevoke forKey:@"antiRevoke"];
    [defaults setBool:self.hideMetaAIButton forKey:@"hideMetaAIButton"];
    [defaults setBool:self.hideChannelsTab forKey:@"hideChannelsTab"];
    [defaults setBool:self.hideCommunitiesTab forKey:@"hideCommunitiesTab"];
    [defaults setBool:self.sendHaptics forKey:@"sendHaptics"];
    [defaults setBool:self.statusDownloader forKey:@"statusDownloader"];
    [defaults setBool:self.callConfirm forKey:@"callConfirm"];
    [defaults setBool:self.unlimitedPinnedChats forKey:@"unlimitedPinnedChats"];
    [defaults setBool:self.bypassForwardLimit forKey:@"bypassForwardLimit"];
    [defaults setBool:self.voiceNoteExporter forKey:@"voiceNoteExporter"];
    [defaults setBool:self.lockAllChats forKey:@"lockAllChats"];
    [defaults setInteger:self.archivedChatsPosition forKey:@"archivedChatsPosition"];
    [defaults setBool:self.freezeLastSeen forKey:@"freezeLastSeen"];
    [defaults setBool:self.stealthVoiceNotes forKey:@"stealthVoiceNotes"];
    [defaults setBool:self.hideOSUpdateBanner forKey:@"hideOSUpdateBanner"];
    [defaults setInteger:self.spoofProfile forKey:@"spoofProfile"];
    [defaults setBool:self.shakeToOpen forKey:@"shakeToOpen"];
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
    switch (section) {
        case 0: return 7;
        case 1: return 4;
        case 2: return 6;
        case 3: return 2;
        case 4: return 3;
        default: return 0;
    }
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

- (UISegmentedControl *)makeCompactSegmentedWithItems:(NSArray<NSString *> *)items selected:(NSInteger)selected action:(SEL)action {
    UISegmentedControl *seg = [[UISegmentedControl alloc] initWithItems:items];
    [seg setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium]} forState:UIControlStateNormal];
    [seg setTitleTextAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:12.0 weight:UIFontWeightSemibold]} forState:UIControlStateSelected];
    seg.selectedSegmentIndex = (selected >= 0 && selected < (NSInteger)items.count) ? selected : 0;
    [seg sizeToFit];
    [seg addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    return seg;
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
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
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
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    if (indexPath.section == 0) {
        // Privacy
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = WAI_LOC(@"Anti-View-Once", @"Tek Görüntüleme Koruması");
                cell.detailTextLabel.text = WAI_LOC(@"View disappearing photos/videos indefinitely", @"Kaybolan fotoğraf ve videoları sınırsız görüntüle");
                cell.accessoryView = [self makeToggleWithTag:100 isOn:s.antiViewOnce];
                break;
            case 1:
                cell.textLabel.text = WAI_LOC(@"Ghost Status Viewing", @"Gizli Durum Görüntüleme");
                cell.detailTextLabel.text = WAI_LOC(@"View status updates without sending view receipts", @"Görüldü bilgisi göndermeden durumlara bak");
                cell.accessoryView = [self makeToggleWithTag:101 isOn:s.anonymousStatus];
                break;
            case 2:
                cell.textLabel.text = WAI_LOC(@"Manual Blue Ticks", @"Manuel Mavi Tik");
                cell.detailTextLabel.text = WAI_LOC(@"Send read receipts only when you reply", @"Okundu bilgisini yalnızca yanıtlayınca gönder");
                cell.accessoryView = [self makeToggleWithTag:102 isOn:s.manualBlueTicks];
                break;
            case 3:
                cell.textLabel.text = WAI_LOC(@"Disable Typing Indicator", @"Yazıyor Göstergesini Gizle");
                cell.detailTextLabel.text = WAI_LOC(@"Hide 'typing...' and 'recording audio...'", @"'yazıyor...' ve 'ses kaydediyor...' bilgisini gizle");
                cell.accessoryView = [self makeToggleWithTag:103 isOn:s.disableTyping];
                break;
            case 4:
                cell.textLabel.text = WAI_LOC(@"Message Anti-Revoke", @"Silinen Mesajları Koru");
                cell.detailTextLabel.text = WAI_LOC(@"Keep messages deleted by sender (shows Deleted badge)", @"Gönderenin sildiği mesajları tut (Silindi etiketi gösterir)");
                cell.accessoryView = [self makeToggleWithTag:104 isOn:s.antiRevoke];
                break;
            case 5:
                cell.textLabel.text = WAI_LOC(@"Freeze Last Seen", @"Son Görülmeyi Dondur");
                cell.detailTextLabel.text = WAI_LOC(@"Stay offline to others while actively chatting", @"Sohbet ederken başkalarına çevrimdışı görün");
                cell.accessoryView = [self makeToggleWithTag:105 isOn:s.freezeLastSeen];
                break;
            case 6:
                cell.textLabel.text = WAI_LOC(@"Voice Note Stealth", @"Gizli Sesli Mesaj Dinleme");
                cell.detailTextLabel.text = WAI_LOC(@"Listen to voice notes without turning microphone blue", @"Mikrofonu mavi yapmadan sesli mesajları dinle");
                cell.accessoryView = [self makeToggleWithTag:106 isOn:s.stealthVoiceNotes];
                break;
        }
    } else if (indexPath.section == 1) {
        // Calls & Chats
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = WAI_LOC(@"Confirm Calls", @"Aramaları Onayla");
                cell.detailTextLabel.text = WAI_LOC(@"Ask before starting a voice or video call.", @"Sesli veya görüntülü arama başlatmadan önce sor.");
                cell.accessoryView = [self makeToggleWithTag:400 isOn:s.callConfirm];
                break;
            case 1:
                cell.textLabel.text = WAI_LOC(@"Unlimited Pinned Chats", @"Sınırsız Sabitlenen Sohbet");
                cell.detailTextLabel.text = WAI_LOC(@"Bypass local 3-chat pin limit (server limits may still apply)", @"Yerel 3 sohbet sabitleme sınırını aş (sunucu sınırları geçerli olabilir)");
                cell.accessoryView = [self makeToggleWithTag:401 isOn:s.unlimitedPinnedChats];
                break;
            case 2:
                cell.textLabel.text = WAI_LOC(@"Bypass Forward Limit", @"İletme Sınırını Aş");
                cell.detailTextLabel.text = WAI_LOC(@"Bypass local 5-chat forward limit (server limits may still apply)", @"Yerel 5 sohbet iletme sınırını aş (sunucu sınırları geçerli olabilir)");
                cell.accessoryView = [self makeToggleWithTag:402 isOn:s.bypassForwardLimit];
                break;
            case 3: {
                NSString *bio = [self biometryName];
                cell.textLabel.text = WAI_LOC(@"Lock All Chats", @"Tüm Sohbetleri Kilitle");
                cell.detailTextLabel.text = [NSString stringWithFormat:WAI_LOC(@"Require %@ when opening a conversation.", @"Sohbet açarken %@ iste."), bio];
                cell.accessoryView = [self makeToggleWithTag:404 isOn:s.lockAllChats];
                break;
            }
        }
    } else if (indexPath.section == 2) {
        // Interface
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = WAI_LOC(@"Hide Meta AI Button", @"Meta AI Düğmesini Gizle");
                cell.detailTextLabel.text = WAI_LOC(@"Hide the floating button in Chats.", @"Sohbetler'deki yüzen düğmeyi gizle.");
                cell.accessoryView = [self makeToggleWithTag:200 isOn:s.hideMetaAIButton];
                break;
            case 1:
                cell.textLabel.text = WAI_LOC(@"Hide Updates Tab", @"Güncellemeler Sekmesini Gizle");
                cell.detailTextLabel.text = WAI_LOC(@"Remove Status and Channels from the tab bar.", @"Sekme çubuğundan Durum ve Kanallar'ı kaldır.");
                cell.accessoryView = [self makeToggleWithTag:201 isOn:s.hideChannelsTab];
                break;
            case 2:
                cell.textLabel.text = WAI_LOC(@"Hide Communities Tab", @"Topluluklar Sekmesini Gizle");
                cell.detailTextLabel.text = WAI_LOC(@"Remove Communities from the tab bar.", @"Sekme çubuğundan Topluluklar'ı kaldır.");
                cell.accessoryView = [self makeToggleWithTag:202 isOn:s.hideCommunitiesTab];
                break;
            case 4:
                cell.textLabel.text = WAI_LOC(@"Send Haptics", @"Gönderme Titreşimi");
                cell.detailTextLabel.text = WAI_LOC(@"Play haptic feedback when sending a message.", @"Mesaj gönderirken dokunsal geri bildirim ver.");
                cell.accessoryView = [self makeToggleWithTag:203 isOn:s.sendHaptics];
                break;
            case 5:
                cell.textLabel.text = WAI_LOC(@"Shake to Open Settings", @"Sallayarak Ayarları Aç");
                cell.detailTextLabel.text = WAI_LOC(@"Shake your device to open WAImmortal Settings.", @"WAImmortal Ayarları'nı açmak için cihazı salla.");
                cell.accessoryView = [self makeToggleWithTag:204 isOn:s.shakeToOpen];
                break;
        }
    } else if (indexPath.section == 3) {
        // Media & Audio
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = WAI_LOC(@"Voice Note Exporter", @"Sesli Not Dışa Aktarıcı");
                cell.detailTextLabel.text = WAI_LOC(@"Save voice notes directly to Files or other apps", @"Sesli notları doğrudan Dosyalar'a veya diğer uygulamalara kaydet");
                cell.accessoryView = [self makeToggleWithTag:300 isOn:s.voiceNoteExporter];
                break;
            case 1:
                cell.textLabel.text = WAI_LOC(@"Status Downloader", @"Durum İndirici");
                cell.detailTextLabel.text = WAI_LOC(@"Save photos and videos directly to Camera Roll", @"Fotoğraf ve videoları doğrudan Fotoğraflar'a kaydet");
                cell.accessoryView = [self makeToggleWithTag:301 isOn:s.statusDownloader];
                break;
        }
    } else if (indexPath.section == 4) {
        // Firmware Spoofing
        switch (indexPath.row) {
            case 0: {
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
                break;
            }
            case 2:
                cell.textLabel.text = WAI_LOC(@"Hide OS Update Banner", @"iOS Güncelleme Uyarısını Gizle");
                cell.detailTextLabel.text = WAI_LOC(@"Suppresses iOS update warning banners & alerts", @"iOS güncelleme uyarı şeritlerini ve pencerelerini gizler");
                cell.accessoryView = [self makeToggleWithTag:500 isOn:s.hideOSUpdateBanner];
                break;
        }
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
    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];
    NSString *changedKey = nil;
    switch (sender.tag) {
        case 100: s.antiViewOnce = sender.isOn; changedKey = @"antiViewOnce"; break;
        case 101: s.anonymousStatus = sender.isOn; changedKey = @"anonymousStatus"; break;
        case 102: s.manualBlueTicks = sender.isOn; changedKey = @"manualBlueTicks"; break;
        case 103: s.disableTyping = sender.isOn; changedKey = @"disableTyping"; break;
        case 104: s.antiRevoke = sender.isOn; changedKey = @"antiRevoke"; break;
        case 105: s.freezeLastSeen = sender.isOn; changedKey = @"freezeLastSeen"; break;
        case 106: s.stealthVoiceNotes = sender.isOn; changedKey = @"stealthVoiceNotes"; break;
        case 200: s.hideMetaAIButton = sender.isOn; changedKey = @"hideMetaAIButton"; break;
        case 201: s.hideChannelsTab = sender.isOn; changedKey = @"hideChannelsTab"; break;
        case 202: s.hideCommunitiesTab = sender.isOn; changedKey = @"hideCommunitiesTab"; break;
        case 203: s.sendHaptics = sender.isOn; changedKey = @"sendHaptics"; break;
        case 204: s.shakeToOpen = sender.isOn; changedKey = @"shakeToOpen"; break;
        case 300: s.voiceNoteExporter = sender.isOn; changedKey = @"voiceNoteExporter"; break;
        case 301: s.statusDownloader = sender.isOn; changedKey = @"statusDownloader"; break;
        case 400: s.callConfirm = sender.isOn; changedKey = @"callConfirm"; break;
        case 401: s.unlimitedPinnedChats = sender.isOn; changedKey = @"unlimitedPinnedChats"; break;
        case 402: s.bypassForwardLimit = sender.isOn; changedKey = @"bypassForwardLimit"; break;
        case 404: [self changeChatLock:sender]; return;
        case 500: s.hideOSUpdateBanner = sender.isOn; changedKey = @"hideOSUpdateBanner"; break;
    }
    [s saveSettings];
    waimmortal_postSettingsChanged(changedKey);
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

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

@end
