<p align="center">
  <img src="https://teebee1337.github.io/assets/icons/com.turkbro.waimmortal.png" width="96" height="96" alt="WAImmortal icon">
</p>

<h1 align="center">WAImmortal</h1>

<p align="center">
  iOS tweak for <strong>WhatsApp Messenger</strong> and <strong>WhatsApp Business</strong> that bypasses iOS 14/15/16 deprecation cutoffs, login and re-registration OS blocks, unpatched iOS 17/18 security build blocks, expiration checks and 41-language OS update warnings.
</p>

<p align="center">
  <a href="https://teebee1337.github.io/">APT Repo</a> &middot;
  <a href="https://github.com/teebee1337/WAImmortal/releases">Releases</a>
</p>

<p align="center">
  <a href="https://buymeacoffee.com/turkbro" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="40"></a>
</p>

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, Relaxin / RootHide iOS 17.0+, palera1n rootless, NathanLR), rootful jailbreaks on iOS 14.0+ (checkra1n, unc0ver, Taurine, palera1n rootful) and jailed TrollStore injection on `arm64` and `arm64e`.

## Install

Back up your chats first, then install via the APT repo or a standalone release asset:

- **APT Repo (Recommended):** Add `https://teebee1337.github.io/` in Sileo, Zebra or Cydia ([open repo page](https://teebee1337.github.io/) for one-tap add buttons). Your package manager selects rootless (`iphoneos-arm64`) or rootful (`iphoneos-arm`) automatically.
- **Manual `.deb`:** Download the matching `.deb` (`*_iphoneos-arm64.deb` for rootless iOS 15+, `*_iphoneos-arm.deb` for rootful iOS 14+) from [Releases](https://github.com/teebee1337/WAImmortal/releases), install in Sileo, Zebra or Filza and restart WhatsApp.
- **Jailed TrollStore:** Inject `WAImmortal_TrollStore.dylib` (Full) or `WAImmortalLite_TrollStore.dylib` (Lite) into WhatsApp with **TrollFools** or pack a decrypted IPA with `cyan`.
- **Opening Settings (Full):** Open WhatsApp **Settings** and tap the WAImmortal icon (top-left) or the **WAImmortal Settings** button at the bottom, or shake your iPhone anywhere in WhatsApp. Lite has no settings menu and runs automatically after restarting WhatsApp.

## Editions

Full and Lite `.deb` packages declare `Conflicts`/`Replaces` with each other, so Sileo, Zebra and Cydia swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): only the dual-layer OS/build spoof, expiry bypass and update banner/alert suppression. Zero UI changes and no settings menu, ideal alongside other WhatsApp tweaks.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus an in-app settings suite:
  - **Privacy:** Anti-View-Once (with direct photo/video/audio save and screenshot support), Anti-Revoke, Manual Blue Ticks (sends read receipts only when you reply), Ghost Status, Freeze Last Seen, Hide Typing and No Blue Mic on voice notes.
  - **Calls & Chats:** Call Confirm, Biometric Chat Lock (Face ID / Touch ID), Unlimited Pinned Chats (off by default) and Forward Limit Bypass (off by default).
  - **Media & Audio:** Status Downloader (saves original media files), Save Profile Photos (restores native Save & Share on contact profile photos) and Voice Note Exporter.
  - **Interface:** Hide Meta AI floating button, hide Updates (Status & Channels) or Communities tabs, move or hide Archived chats and optional Shake to Open settings.

**Manual Blue Ticks (Full)** holds up to 500 receipts per chat in memory until you reply. If a receipt can't be queued safely, WAImmortal withholds it. Force-quitting clears the queue. When you turn the feature off or reset settings with receipts pending, choose **Send** for all chats, **Discard** to clear them or **Cancel** to leave everything unchanged.

**Anti-Revoke (Full)** finishes saving deletion markers before closing WhatsApp from the restart prompt. If saving fails, WhatsApp stays open.

## How the Spoof Works

WAImmortal runs on rootful iOS/iPadOS 14.0+, rootless iOS/iPadOS 15.0 to 18.x and TrollStore iOS 14.0 to 16.6.1, 16.7 RC and 17.0. You do not need to be on the iOS versions listed below.

UIKit, Foundation, `kern.osproductversion` and `@available` checks stay on your actual installed iOS version (including minor and patch numbers), preventing crashes from newer system APIs. On pre-iOS 17 devices, a targeted `WAABProperties` workaround keeps the legacy video-call camera pipeline enabled so the front camera does not flip upside down.

Only what WhatsApp reports to its servers (`WASystemVersion`, `WASystemVersionFromOSVersion`, HTTP and protobuf User-Agent strings, `kern.osversion` and `SystemVersion.plist` `ProductBuildVersion`) is spoofed to the latest Apple-patched release for your hardware:

| Device Family | Model Identifiers | Spoofed Version & Build |
| :--- | :--- | :--- |
| iPhone 6s / 7 / SE 1 / iPod touch 7 / iPad Air 2 / mini 4 | `iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*` | `iOS 15.8.8` (`19H422`) |
| iPhone 8 / X / iPad 5 / iPad Pro 1st gen | `iPhone10,*`, `iPad6,*` | `iOS 16.7.16` (`20H392`) |
| iPad 6 / iPad Pro 2nd gen | `iPad7,1` to `iPad7,6` | `iPadOS 17.7.12` (`21H472`) |
| iPhone XS / XR / iPad 7 | `iPhone11,*`, `iPad7,11`, `iPad7,12` | `iOS 18.7.13` (`22H401`) |
| iPad 8 / Air 3 / mini 5 / Pro 2018 | `iPad8,1` to `iPad8,8`, `iPad11,*` | `iPadOS 26.7.5` (`23H250`) |
| iPhone 11 to 15+ & 2020+ iPads | `iPhone12,*`+, `iPad8,9` to `iPad8,12`, `iPad12,*`+ | `iOS 27.3.1` (`24C101`) |

Switching **Spoof Profile** to **Safe** reports the latest patched build on your real major OS branch instead (for example `17.7.2` / `21H221` on iOS 17, except iPadOS 17-capped models which use `17.7.12` / `21H472`).

<p align="center">
  <img src="screenshots/firmware-spoofing.jpg" alt="WAImmortal Firmware Spoofing Settings" width="320">
</p>

## Troubleshooting

- **Temporarily disabling without uninstalling:** Create an empty file named `WAImmortal.disabled` inside the app data container's `Documents` folder using Filza, then quit and reopen WhatsApp. Delete the file and relaunch to re-enable. Full and Lite share the same marker; WhatsApp Business has its own container.
- **Custom spoof override (before a tweak update):** In **Full**, set **Custom Spoof Override** under **Firmware Spoofing** in Settings. In **Lite** (or manually in Full), create `Documents/WAImmortal.spoof` containing `<version> <build>` (for example `27.3.2 24C105`) and relaunch WhatsApp. Delete the file or clear the setting to return to the built-in table.
- **Still seeing `"Update your phone's software to log back in"` or blocked before OTP:** Update to the latest release first, then check **Choicy** or **RootHide Manager** and make sure tweak injection is enabled for WhatsApp / WhatsApp Business. With **Full** installed, shake your phone on the login screen to confirm **WAImmortal Settings** opens.
- **Checking hooks after a WhatsApp update (Full):** Tap **Hook Status** under **Firmware Spoofing**. It lists missing methods separately from hooks that haven't run since launch. Try the feature and reopen Hook Status. A recorded call confirms the hook ran, but the result still needs to be checked. Activity stays in memory and contains no chat data.
- **RootHide / Relaxin jailbreaks:** Convert the rootless `.deb` with **RootHide Patcher** before installing in Sileo and confirm WhatsApp is not on the RootHide blacklist.
- **Using alongside other WhatsApp tweaks:** Install **WAImmortal Lite** instead of **Full** to keep the OS and expiry bypass without conflicting with other privacy or UI tweaks.

## Building

Requires Theos. Run inside either `WAImmortal` (Full) or `WAImmortal_Lite` (Lite):

```bash
# Rootless (iOS 15+, arm64 + arm64e):
make clean package FINALPACKAGE=1

# Rootful (iOS 14+, arm64 + arm64e):
make clean package FINALPACKAGE=1 ROOTFUL=1

# Standalone TrollStore / jailed dylibs (outputs build/WAImmortal.dylib universal + build/WAImmortal_arm64.dylib):
./build_standalone.sh

# Build and verify all 4 .debs + 2 universal TrollStore dylibs in one pass:
./scripts/build_release.sh
```

On [Releases](https://github.com/teebee1337/WAImmortal/releases), the universal `build/WAImmortal.dylib` and `build/WAImmortalLite.dylib` outputs are published as `WAImmortal_TrollStore.dylib` and `WAImmortalLite_TrollStore.dylib`.

### Packing a TrollStore IPA

If WhatsApp is already installed from the App Store on a TrollStore device, injecting `WAImmortal_TrollStore.dylib` (Full) or `WAImmortalLite_TrollStore.dylib` (Lite) with **TrollFools** is the fastest option. To pack a standalone `.ipa` from your own decrypted WhatsApp `.ipa`:

```bash
cyan -i WhatsApp.ipa -o WhatsApp_WAImmortal.ipa -f WAImmortal_TrollStore.dylib
```

Swap in `WAImmortalLite_TrollStore.dylib` for the Lite edition, then install the resulting `.ipa` via TrollStore.

## Testing

```bash
# Host checks (sysctl, settings descriptors, locale coverage and control packaging):
./tests/run.sh

# Include offline ObjC class/selector checks against a decrypted IPA or Mach-O:
./tests/run.sh /path/to/WhatsApp_base.ipa

# Build the arm64 runtime_checks binary (requires Theos):
THEOS=~/theos ./tests/run.sh --build-runtime-checks
```

On a jailbroken device or test container, run the compiled `waimmortal_runtime_checks` binary against a standalone dylib:

```bash
# Modes: on (default), off (WAImmortal.disabled), corrupt (corrupt anti-revoke plist), locked (unreadable store)
# Full only: privacy (receipt choices, overflow, hook activity and restart during a write)
HOME="$TEST_HOME" CFFIXED_USER_HOME="$TEST_HOME" TMPDIR="$TEST_HOME/tmp" \
  ./waimmortal_runtime_checks ./WAImmortal.dylib "$TEST_HOME" on
```
