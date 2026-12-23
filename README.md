# WAImmortal

iOS tweak for WhatsApp that bypasses iOS 14/15/16 deprecation cutoffs, login and re-registration OS blocks, unpatched iOS 17/18 security build blocks, expiration checks and OS update warnings (including 41-language banner and alert suppression).

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, Relaxin / RootHide iOS 17.0+, palera1n rootless, NathanLR), rootful jailbreaks on iOS 14.0+ (checkra1n, unc0ver, Taurine, palera1n rootful) and jailed TrollStore injection on `arm64` and `arm64e`, targeting both **WhatsApp Messenger** and **WhatsApp Business**.

<p align="center">
  <a href="https://buymeacoffee.com/turkbro" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="41"></a>
</p>

## Editions

Grab the prebuilt `.deb` (`*_iphoneos-arm64.deb` for rootless iOS 15+, `*_iphoneos-arm.deb` for rootful iOS 14+) or standalone `*_TrollStore.dylib` (for TrollFools injection into an installed app, or `cyan` injection into a decrypted IPA) from the [Releases](https://github.com/teebee1337/WAImmortal/releases) page. Full and Lite `.deb` packages conflict with each other, so Sileo/Cydia/Zebra will swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): just the OS/build spoof, expiry bypass and update banner/alert suppression. No UI changes, no settings menu.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus in-app settings (`WhatsApp Settings -> WAImmortal Settings`, or shake to open):
  - Anti-View-Once (with direct photo/video/audio save and screenshot support), Ghost Status, Freeze Last Seen, Hide Typing, No Blue Mic on voice notes
  - Manual Blue Ticks (sends read receipts only when you reply) and Anti-Revoke
  - Call Confirm, Unlimited Pinned Chats (off by default), Forward Limit Bypass (off by default)
  - Status Downloader (saves original media files), Save Profile Photos (restores Save & Share on contact profile photos), Voice Note Exporter, Biometric Chat Lock (Face ID / Touch ID)
  - Hide Meta AI floating button, hide Updates (Status & Channels) or Communities tabs, move or hide Archived chats, optional Shake to Open settings

## How the spoof works

WAImmortal works on rootful-jailbroken devices on iOS/iPadOS 14.0+, rootless-jailbroken devices on iOS/iPadOS 15.0 to 18.x and TrollStore devices on iOS 14.0 to 16.6.1, 16.7 RC and 17.0. You do not need to be on the iOS versions listed below.

UIKit, Foundation, `kern.osproductversion` and `@available` checks stay untouched on your actual installed iOS version (including minor and patch numbers), so WhatsApp does not crash trying to call newer system APIs. On pre-iOS 17 devices, a targeted workaround on `WAABProperties` keeps the legacy video-call camera pipeline enabled so the front camera does not flip upside down.

Only what WhatsApp reports to its servers (`WASystemVersion`, `WASystemVersionFromOSVersion`, HTTP and protobuf User-Agent strings, `kern.osversion` and `SystemVersion.plist` `ProductBuildVersion`) is spoofed to the latest Apple-patched iOS version and build for your hardware:

- iPhone 6s / 7 / SE 1 / iPod touch 7 (`iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*`) -> `iOS 15.8.8` (`19H422`)
- iPhone 8 / X / iPad 5 / iPad Pro 1st gen (`iPhone10,*`, `iPad6,*`) -> `iOS 16.7.16` (`20H392`)
- iPad 6 / iPad Pro 2nd gen (`iPad7,1` to `iPad7,6`) -> `iPadOS 17.7.11` (`21H461`)
- iPhone XS / XR / iPad 7 (`iPhone11,*`, `iPad7,11`, `iPad7,12`) -> `iOS 18.7.12` (`22H390`)
- iPad 8 / iPad Air 3 / iPad mini 5 / iPad Pro 2018 (`iPad8,1` to `iPad8,8`, `iPad11,*`) -> `iPadOS 26.7.4` (`23H226`)
- iPhone 11 / 12 / 13 / 14 / 15+ series & 2020+ iPads (`iPhone12,*`+, `iPad8,9` to `iPad8,12`, `iPad12,*`+) -> `iOS 27.3` (`24C69`)

Switching **Spoof Profile** to **Safe** reports the latest patched build on your real major OS branch instead (for example `17.7.2` / `21H221` on iOS 17, except iPadOS 17-capped models which use `17.7.11` / `21H461`). Pending **Manual Blue Ticks** stay in memory and clear if WhatsApp is force-quit, and **Lock All Chats** protects opened conversations only (chat-list previews and search results remain visible).

<p align="center">
  <img src="screenshots/firmware-spoofing.jpg" alt="WAImmortal Firmware Spoofing Settings" width="320">
</p>

## Install

Back up your chats first, then add the APT repo in Sileo, Zebra or Cydia for automatic updates (selects rootless or rootful automatically):

- **APT Repo:** `https://teebee1337.github.io/` ([Open repo page](https://teebee1337.github.io/) for one-tap **Add to Sileo / Zebra / Cydia** buttons)
- **Manual `.deb`:** grab the matching `.deb` (`iphoneos-arm64` for rootless, `iphoneos-arm` for rootful) from [Releases](https://github.com/teebee1337/WAImmortal/releases), install in Sileo, Zebra or Filza, and restart WhatsApp.
- **Opening Settings (Full):** open WhatsApp **Settings** and tap the green shield icon (top-left) or the **WAImmortal Settings** button at the bottom, or shake your iPhone anywhere in WhatsApp.
- **Lite:** no settings menu, runs automatically after restarting WhatsApp.
- **Jailed TrollStore:** inject `WAImmortal_TrollStore.dylib` (Full) or `WAImmortalLite_TrollStore.dylib` (Lite) with TrollFools or `cyan`.

## Troubleshooting

- **Temporarily disabling WAImmortal without uninstalling:** create an empty file named `WAImmortal.disabled` inside the app data container's `Documents` folder using Filza or a file manager, then quit and reopen WhatsApp. Delete the file and relaunch to re-enable it. Full and Lite use the same marker; WhatsApp Business has its own data container.
- **Still seeing `"Update your phone's software to log back in"` or blocked before OTP:** update to the latest release first, then check **Choicy** or **RootHide Manager** and make sure tweak injection is not disabled or blacklisted for WhatsApp / WhatsApp Business. With **Full** installed, you can shake your phone right on the login screen to verify **WAImmortal Settings** opens.
- **RootHide / Relaxin jailbreaks:** convert the rootless `.deb` with **RootHide Patcher** before installing in Sileo, and make sure WhatsApp is not on the RootHide blacklist.
- **Using alongside other WhatsApp tweaks:** install **WAImmortal Lite** instead of **Full** so you get the OS/expiry bypass without conflicting with other tweaks' privacy or UI hooks.

## Building

Requires Theos. Run inside either `WAImmortal` (Full) or `WAImmortal_Lite` (Lite):

```bash
# Rootless (iOS 15+, arm64 + arm64e):
make package FINALPACKAGE=1

# Rootful (iOS 14+, arm64 + arm64e):
make package FINALPACKAGE=1 ROOTFUL=1

# Standalone TrollStore / jailed dylibs (outputs build/WAImmortal.dylib universal + build/WAImmortal_arm64.dylib thin arm64):
./build_standalone.sh
# Build and verify all 4 .debs + 2 universal TrollStore dylibs in one pass:
./scripts/build_release.sh
```

On the [Releases](https://github.com/teebee1337/WAImmortal/releases) page, the universal `build/WAImmortal.dylib` and `build/WAImmortalLite.dylib` outputs are published as `WAImmortal_TrollStore.dylib` and `WAImmortalLite_TrollStore.dylib`.

### Building your own TrollStore IPA

If you already have WhatsApp installed from the App Store on a TrollStore device, the easiest route is injecting `WAImmortal_TrollStore.dylib` (Full) or `WAImmortalLite_TrollStore.dylib` (Lite) directly with **TrollFools**.

To pack a standalone `.ipa` yourself, start with your own decrypted WhatsApp (or WhatsApp Business) `.ipa` and a `*_TrollStore.dylib` from [Releases](https://github.com/teebee1337/WAImmortal/releases) (or `build/WAImmortal.dylib` / `build/WAImmortalLite.dylib` from `./build_standalone.sh`), then inject it with `cyan`:

```bash
cyan -i WhatsApp.ipa -o WhatsApp_WAImmortal.ipa -f WAImmortal_TrollStore.dylib
```

Swap in `WAImmortalLite_TrollStore.dylib` for the Lite edition, then install the resulting `.ipa` through TrollStore.

## Testing

Run the host-side `sysctl`, settings descriptor and control packaging checks, optional offline hook check against a decrypted WhatsApp IPA and compile the on-device runtime test harness with `tests/run.sh`:

```bash
# Host checks (sysctl, settings descriptors and control packaging):
./tests/run.sh

# Include offline ObjC class/selector checks against a decrypted IPA or Mach-O:
./tests/run.sh /path/to/WhatsApp_base.ipa

# Build the arm64 runtime_checks binary (requires Theos):
THEOS=~/theos ./tests/run.sh --build-runtime-checks
```

On a jailbroken device (or simulator/test container), run the compiled `waimmortal_runtime_checks` binary against a standalone dylib:

```bash
HOME="$TEST_HOME" CFFIXED_USER_HOME="$TEST_HOME" TMPDIR="$TEST_HOME/tmp" \
  ./waimmortal_runtime_checks ./WAImmortal.dylib "$TEST_HOME" on
```
