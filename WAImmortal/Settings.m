#import "Settings.h"
#import "WAImmortalShared.h"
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
@implementation WAImmortalSettingsViewController {
    NSString *_cachedBiometryName;
}

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"WAImmortal";
    self.navigationController.navigationBar.prefersLargeTitles = YES;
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
        case 0: return @"Privacy & Stealth";
        case 1: return @"Calls & Chat Super-Powers";
        case 2: return @"Interface & Declutter";
        case 3: return @"Media & Audio";
        case 4: return @"Firmware Spoofing";
        default: return @"";
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    switch (section) {
        case 0: return @"Manual Blue Ticks only dispatches read receipts once you actually send a reply in that chat (pending receipts are kept in memory and clear if WhatsApp is force-quit). Freeze Last Seen can also stop WhatsApp from showing you other people's online status.";
        case 1: return @"Call Confirm prevents accidental calls. Unlimited Pins & Forward Bypass remove arbitrary client caps. Lock All Chats protects opened conversations only; chat-list previews and search results remain visible.";
        case 2: return @"Hiding the Meta AI button leaves the regular Meta AI chat entry in your chats list intact. With Shake to Open off, use the shield button in WhatsApp Settings.";
        case 3: return @"Voice Note Exporter enables native Save / Share on voice memos to export them directly to Files.";
        case 4: return [NSString stringWithFormat:@"Auto matches your hardware to the latest Apple-patched iOS & build for WhatsApp's servers while keeping runtime checks on your installed iOS version. Restart WhatsApp after changing Spoof Profile.\n\nWAImmortal %s", WAIMMORTAL_VERSION];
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
    return @"Passcode";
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
    static NSString *cellID = @"WAImmortalCell";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:cellID];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:cellID];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
        cell.detailTextLabel.numberOfLines = 0;
        cell.detailTextLabel.lineBreakMode = NSLineBreakByWordWrapping;
        cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    }
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;

    WAImmortalSettings *s = [WAImmortalSettings sharedSettings];

    if (indexPath.section == 0) {
        // Privacy & Stealth
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Anti-View-Once";
                cell.detailTextLabel.text = @"View disappearing photos/videos indefinitely";
                cell.accessoryView = [self makeToggleWithTag:100 isOn:s.antiViewOnce];
                break;
            case 1:
                cell.textLabel.text = @"Ghost Status Viewing";
                cell.detailTextLabel.text = @"View status updates without sending view receipts";
                cell.accessoryView = [self makeToggleWithTag:101 isOn:s.anonymousStatus];
                break;
            case 2:
                cell.textLabel.text = @"Manual Blue Ticks";
                cell.detailTextLabel.text = @"Send read receipts only when you reply";
                cell.accessoryView = [self makeToggleWithTag:102 isOn:s.manualBlueTicks];
                break;
            case 3:
                cell.textLabel.text = @"Disable Typing Indicator";
                cell.detailTextLabel.text = @"Hide 'typing...' and 'recording audio...'";
                cell.accessoryView = [self makeToggleWithTag:103 isOn:s.disableTyping];
                break;
            case 4:
                cell.textLabel.text = @"Message Anti-Revoke";
                cell.detailTextLabel.text = @"Keep messages deleted by sender (shows Deleted badge)";
                cell.accessoryView = [self makeToggleWithTag:104 isOn:s.antiRevoke];
                break;
            case 5:
                cell.textLabel.text = @"Ghost Presence / Freeze Last Seen";
                cell.detailTextLabel.text = @"Stay completely offline to others while actively chatting";
                cell.accessoryView = [self makeToggleWithTag:105 isOn:s.freezeLastSeen];
                break;
            case 6:
                cell.textLabel.text = @"Voice Note Stealth (No Blue Mic)";
                cell.detailTextLabel.text = @"Listen to voice notes without turning microphone blue";
                cell.accessoryView = [self makeToggleWithTag:106 isOn:s.stealthVoiceNotes];
                break;
        }
    } else if (indexPath.section == 1) {
        // Calls & Chat Super-Powers
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Call Confirm / Call Guard";
                cell.detailTextLabel.text = @"Confirmation prompt before starting voice or video calls";
                cell.accessoryView = [self makeToggleWithTag:400 isOn:s.callConfirm];
                break;
            case 1:
                cell.textLabel.text = @"Unlimited Pinned Chats";
                cell.detailTextLabel.text = @"Bypass local 3-chat pin limit (server limits may still apply)";
                cell.accessoryView = [self makeToggleWithTag:401 isOn:s.unlimitedPinnedChats];
                break;
            case 2:
                cell.textLabel.text = @"Bypass Forward Limit";
                cell.detailTextLabel.text = @"Bypass local 5-chat forward limit (server limits may still apply)";
                cell.accessoryView = [self makeToggleWithTag:402 isOn:s.bypassForwardLimit];
                break;
            case 3: {
                NSString *bio = [self biometryName];
                cell.textLabel.text = [NSString stringWithFormat:@"Lock All Chats (%@)", bio];
                cell.detailTextLabel.text = [NSString stringWithFormat:@"Require %@ when opening any conversation", bio];
                cell.accessoryView = [self makeToggleWithTag:404 isOn:s.lockAllChats];
                break;
            }
        }
    } else if (indexPath.section == 2) {
        // Interface & Declutter
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Hide Meta AI Floating Button";
                cell.detailTextLabel.text = @"Removes bottom-right floating AI button in chats list";
                cell.accessoryView = [self makeToggleWithTag:200 isOn:s.hideMetaAIButton];
                break;
            case 1:
                cell.textLabel.text = @"Hide Channels Tab";
                cell.detailTextLabel.text = @"Removes Updates tab (Status & Channels) from bottom bar";
                cell.accessoryView = [self makeToggleWithTag:201 isOn:s.hideChannelsTab];
                break;
            case 2:
                cell.textLabel.text = @"Hide Communities Tab";
                cell.detailTextLabel.text = @"Removes Communities tab from bottom bar";
                cell.accessoryView = [self makeToggleWithTag:202 isOn:s.hideCommunitiesTab];
                break;
            case 3:
                cell.textLabel.text = @"Archived Chats Position";
                cell.detailTextLabel.text = @"Placement of the Archived folder";
                cell.accessoryView = [self makeCompactSegmentedWithItems:@[@"Top", @"Bottom", @"Hidden"]
                                                                selected:s.archivedChatsPosition
                                                                  action:@selector(archivedPositionChanged:)];
                break;
            case 4:
                cell.textLabel.text = @"Haptic Feedback on Send";
                cell.detailTextLabel.text = @"Tactile vibration when dispatching messages";
                cell.accessoryView = [self makeToggleWithTag:203 isOn:s.sendHaptics];
                break;
            case 5:
                cell.textLabel.text = @"Shake to Open Settings";
                cell.detailTextLabel.text = @"Shake anywhere in WhatsApp to open this menu (ignored while typing)";
                cell.accessoryView = [self makeToggleWithTag:204 isOn:s.shakeToOpen];
                break;
        }
    } else if (indexPath.section == 3) {
        // Media & Audio
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Voice Note Exporter";
                cell.detailTextLabel.text = @"Save voice notes directly to Files or other apps";
                cell.accessoryView = [self makeToggleWithTag:300 isOn:s.voiceNoteExporter];
                break;
            case 1:
                cell.textLabel.text = @"Status Downloader";
                cell.detailTextLabel.text = @"Save photos and videos directly to Camera Roll";
                cell.accessoryView = [self makeToggleWithTag:301 isOn:s.statusDownloader];
                break;
        }
    } else if (indexPath.section == 4) {
        // Firmware Spoofing
        switch (indexPath.row) {
            case 0: {
                BOOL spoofActive = waimmortal_isNetworkSpoofActive();
                cell.textLabel.text = @"Spoofed System Version";
                cell.detailTextLabel.text = spoofActive
                    ? [NSString stringWithFormat:@"Reported: iOS %@ (%@)\nRuntime: %@ (%@)",
                        waimmortal_activeNetworkOSVersion(),
                        waimmortal_activeNetworkOSBuild(),
                        waimmortal_activeRuntimeOSVersion(),
                        waimmortal_deviceMachineIdentifier()]
                    : [NSString stringWithFormat:@"Inactive (using real OS)\nRuntime: %@ (%@)",
                        waimmortal_activeRuntimeOSVersion(),
                        waimmortal_deviceMachineIdentifier()];
                cell.accessoryType = spoofActive ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
                break;
            }
            case 1:
                cell.textLabel.text = @"Spoof Profile";
                cell.detailTextLabel.text = @"Auto (device-matched) or Safe (same-major). Applies after relaunch.";
                cell.accessoryView = [self makeCompactSegmentedWithItems:@[@"Auto", @"Safe"]
                                                                selected:(s.spoofProfile == 1) ? 1 : 0
                                                                  action:@selector(spoofProfileChanged:)];
                break;
            case 2:
                cell.textLabel.text = @"Hide OS Update Banner";
                cell.detailTextLabel.text = @"Suppresses iOS update warning banners & alerts";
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
            ? @"Set a device passcode in iOS Settings first."
            : (error.localizedDescription.length > 0 ? error.localizedDescription : @"Authentication is currently unavailable.");
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Chat Lock" message:message preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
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
    [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication localizedReason:@"Turn off Lock All Chats"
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

    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Restart Required"
                                                                   message:@"Spoof Profile changes apply after WhatsApp restarts. Restart WhatsApp now?"
                                                            preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Later" style:UIAlertActionStyleCancel handler:nil]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Restart Now" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action) {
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
