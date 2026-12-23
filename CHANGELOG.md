# Changelog

## 2027.1.4 (2026-12-23 06:20)
- Embedded the new WAImmortal icon (`WAImmortalIconData.h`) into `WAImmortalSettingsViewController` with a header card (self-contained for rootless, rootful and jailed TrollStore builds).
- Added package `Icon:` fields to `WAImmortal/control` and `WAImmortal_Lite/control`.

## 2027.1.3 (2026-12-23 01:43)
- Expanded OS-update banner/alert suppression (`WABannerHelpers.h`, Full + Lite), tab-hiding title fallbacks, and the moved **Archived** chats footer (`WAAppLocales.h`, Full) to all 41 WhatsApp languages using exact strings from WhatsApp `26.44.72` / Business `26.46.74` (including registration-cutoff deprecation warnings, `U+202A`–`U+202E` bidi stripping, Russian/Czech false-positive cleanup, and skipping `Base.lproj` during locale resolution), prioritizing the active locale first and adding `tests/test_locales.py` with dynamic slot discovery and per-locale verification.
- Added **Save Profile Photos** (`saveProfilePhoto`, enabled by default in Media & Audio) to restore native Save & Share and lift screenshot protection on contact profile and cover photos across `WAABProperties`, `WAGroupIconViewController`, `WAPictureContainerViewController(V3)`, and `CoverPhotoViewController`, skipping placeholder avatars and avoiding duplicate buttons when native navbar or toolbar controls are present.
- Added `NSDictionary` and `NSData` `initWithContentsOf*:` hooks in `CoreHooks.x` so `SystemVersion.plist` reads through initializer paths are also rewritten, and resolved `_orig_WASystemVersion` / `_orig_WASystemVersionFromOSVersion` via `dlsym` before inline hooking.
- Hardened `JailedHook.m` and `WAVersionRuntime.h`: added `arm64e` PAC re-signing (`ptrauth_auth_and_resign`) when rebinding `__auth_got` slots, followed same-image `B` thunks with deduplication for replacement-only inline hooks (`WAIsPlatformDeprecated` / `WAShouldShowPlatformDeprecationNags`), skipped `BRAA`/`BRAB` tail-branch thunks, synced `_orig_fopen_darwin_extsn` when `fopen$DARWIN_EXTSN` aliases `fopen`, hooked 0-arg `RegistrationAttestationManagerImpl -prepare`, and added `WAGraphQLHTTPUserAgent +wamoSubStyleUserAgentWithAbProperties:`.
- Tracked `WAMessageContainerView` on cell binding even before the first revoked message so live Anti-Revoke badges appear immediately on non-table-cell hosts, and short-circuited video files in `waimmortal_saveMediaFileToPhotos` to avoid redundant `UIImage` decode passes and `hevc` `ftyp` misclassification.
- Extended Unlimited Pinned Chats to block oldest-pin eviction across `WAChatStorage`, `WAMutableChatSession`, `WAAppStateSyncService` and `WAPinChatDelegate`.
- Flushed queued manual read receipts across tracked XMPP connections when Manual Blue Ticks is disabled, and retained each entry's `NSPersistentStoreCoordinator` so queued receipts still match and flush if their transient `NSManagedObjectContext` deallocates before reply.
- Sized `WAImmortalArchivedFooterView` to its preferred Dynamic Type height, fixed double-scaled toast font sizing, and added an iOS 14 SF Symbol fallback (`shield.lefthalf.fill`) for the Settings shield icon.
- Excluded WAImmortal Settings sheets from Chat Lock extra overlays, kept the lock overlay up when a locked chat cannot pop or dismiss, switched Chat Lock settings updates to lock all active tracked chats, and tracked locked `UINavigationBar` instances via weak holders with `viewDidDisappear:` cleanup so detached chats never leave navigation bars unresponsive.
- Skipped starting a background task in `waimmortal_flushRevokedStoreIfNeeded` when the Anti-Revoke store is not dirty, and added bounded retry on write failure.
- Generated `.theos/CoreHooks.m` atomically in a `before-all::` target in `WAImmortal_Lite/Makefile` and expanded `tests/runtime_checks.m` with regression coverage for detached Chat Lock nav-bar recovery and Manual Blue Ticks coordinator fallback.

## 2027.1.2 (2026-12-22 01:39)
- Changed `Depends:` in `WAImmortal/control` and `WAImmortal_Lite/control` from `ellekit` to `mobilesubstrate` so rootful iOS 14 jailbreaks (Taurine/libhooker, unc0ver/Substitute, checkra1n) install cleanly alongside rootless ElleKit (which declares `Provides: mobilesubstrate`). Set base `Architecture: iphoneos-arm` so `ROOTFUL=1` builds need no manual `control` edit while rootless builds auto-emit `iphoneos-arm64`, updated package descriptions for iOS 14+ and added `tests/test_control.py`.
- Removed dead hooks for `MutedOrArchivedArchivedChatsCell` and `WARootViewController.-expireBuild`, added the WhatsApp 26.x `WAChatStorage.-revokeIncomingMessage:triggeredByMessageWithID:onDate:outOfOrder:revokedByAdminUserJID:deferAction:` Anti-Revoke hook (keeping the legacy fallback) and updated `waimmortal_logMissingHooks` to track the live revoke selector and `WAMessagePresenterHelper.-forwardLimit`.
- Updated `tests/check_hooks.py` to resolve `LC_DYLD_CHAINED_FIXUPS` bind ordinals so cross-image categories targeting `SharedModules.framework` are checked accurately.
- Derived `WAImmortalSettingsViewController` row counts from `kWAIPrefDescriptors` and added `tests/test_settings.py` (wired into `tests/run.sh`) to verify every descriptor key and type matches `WAImmortalSettings` properties.
- Shown an error alert when Reset to Defaults cannot evaluate device authentication (for reasons other than no passcode set) instead of failing silently.
- Localized the remaining English-only strings (`Save to Photos`, `Save`, `Save View Once Media`, `Cancel` on the lock prompt and `Authenticate to unlock this chat`) with `WAI_LOC`.
- Removed the external Theos URL from `README.md`.

## 2027.1.1 (2026-12-21 06:47)
- Avoided eagerly reading `WAChatViewController.inputAccessoryView` and walking extra lock hosts on `viewWillAppear:` when no Chat Lock overlay was shown.
- Fast-pathed Anti-Revoke cell/container hooks when `antiRevoke` is off or no revoked messages exist yet, skipping reflection, associated-object locks and `WAMessageContainerView`'s duplicate target resolution.
- Fast-rejected paths without `"SystemVersion.plist"` before calling `stringByStandardizingPath` in `NSDictionary`/`NSData` hooks.
- Skipped the `WAChatListViewController` Meta AI navigation-stack scan when another view controller (such as a pushed chat) is on top.

## 2027.1.0 (2026-12-21 06:32)
- Switched version numbering from `2027-HOHO.x` to `2027.1.0` so package managers upgrade cleanly from all `2027-HOHO.*` releases without requiring a Debian epoch.
- Refactored `WAImmortal/Settings.m` to a single descriptor table (`kWAIPrefDescriptors`) driving keys, defaults, load, save, row layout and switch handling, and added a **Reset to Defaults** row (with confirmation and biometric check when Lock All Chats is enabled).
- Extracted the 11 core hooks shared between Full and Lite (`NSDictionary`, `NSData`, `QPWhatsAppOSVersionFilter`, `WADeprecationBanner`, `WAQuickPromotionsManager`, `WABannersManager`, `WDSBanner`, `WARootViewController`, `WhatsAppAppDelegate`, `WARootViewControllerInitializationManager`, `WamEventDaily`) into `WAImmortal/CoreHooks.x` while keeping Full and Lite binaries strictly separate.
- Fixed a Turkish wording typo in the Privacy section footer.
- Extended `tests/runtime_checks.m` to verify Reset to Defaults and the descriptor-driven Settings rows.

## 2027-HOHO.30 (2026-12-21 06:12)
- Switched `"iOS"` word-boundary matching in `WABannerHelpers.h` to ASCII-only so CJK and Thai strings glued around `"iOS"` match while words like `"studios"` stay ignored.
- Normalized non-breaking spaces, curly apostrophes and bidi marks alongside NFD-to-NFC canonicalization before banner text checks.
- Refactored banner text detection into a data-driven 19-locale table (`en`, `tr`, `es`, `pt`, `fr`, `de`, `it`, `ar`, `ru`, `id`, `nl`, `pl`, `vi`, `hi`, `ja`, `ko`, `zh-Hans`, `zh-Hant`, `th`) sourced from WhatsApp 26.44.72 `Localizable.localite.values`.
- Appended the green shield bar button after WhatsApp's native left button (instead of prepending at index 0) so `leftBarButtonItem` stays WhatsApp's search button and does not duplicate search icons.
- Extracted the thread-safe Anti-Revoke persistence store into `WAImmortal/WAAntiRevokeStore.h` and `WAImmortal/WAAntiRevokeStore.m` (updated `Makefile` and `build_standalone.sh`).
- Added compiled-in English and Turkish localization (`WAImmortal/WALocalizedStrings.h`) covering Settings, footer card, Deleted badge, Chat Lock, Call Confirm and save/error toasts with no external `.lproj` bundle required.
- Added offline ObjC hook checker `tests/check_hooks.py` (parses `%hook` blocks against decrypted `.ipa` / Mach-O metadata including `SharedModules.framework`) and unified runner `tests/run.sh`.
- Documented test commands in `README.md` and expanded `tests/runtime_checks.m` for CJK/new-locale banners and shield button placement.

## 2027-HOHO.28 (2026-12-21 06:00)
- Extended Chat Lock to cover screens pushed or presented above a locked chat and disabled `navigationBar.userInteractionEnabled` while locked.
- Labeled the View-Once rendered-image save fallback as a preview image instead of claiming a full-resolution save.
- Added word-boundary matching for `"iOS"` in banner warning checks.

## 2027-HOHO.27 (2026-12-21 05:54)
- Matched the in-app WAImmortal Settings footer card to WhatsApp's native dark grouped cards.

## 2027-HOHO.26 (2026-12-21 05:08)
- Updated Settings dark mode to a neutral charcoal palette.

## 2027-HOHO.25 (2026-12-21 04:55)
- Polished settings copy, Dynamic Type, VoiceOver accessibility, Reduce Motion/keyboard-aware toasts and restart wording.

## 2027-HOHO.24 (2026-12-21 04:51)
- Scoped Call Guard bypass by call/recipient IDs, made Hide Meta AI reversible, switched Archived state to per-controller tracking with latest native footer restoration, preserved WhatsApp's native Settings footer, ignored Shake to Open while typing and added selective settings notifications.

## 2027-HOHO.23 (2026-12-21 01:08)
- Throttled Lite layout scans, moved timers to monotonic `CLOCK_UPTIME_RAW`, hardened revoked store dirty-flag retry and backup exclusion, verified completion-block return types, improved Updates tab root detection and cached RTL chevron assets.
