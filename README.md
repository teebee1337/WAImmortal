# WAImmortal

Rootless iOS tweak for WhatsApp that changes selected client-side version and expiration checks and suppresses matching OS update warnings. Server acceptance and compatibility with a particular WhatsApp release are not guaranteed.

Works on rootless jailbreaks with ElleKit (Dopamine iOS 15.0 to 16.6.1, palera1n rootless, NathanLR) on `arm64` and `arm64e`, targeting WhatsApp and WhatsApp Business.

## Editions

Grab the prebuilt `.deb` from the [Releases](https://github.com/teebee1337/WAImmortal/releases) page. Both packages conflict with each other, so Sileo will swap them cleanly if you switch.

- **WAImmortal Lite** (`com.turkbro.waimmortal.lite`): just the OS/build spoofing, expiry bypass, and update banner/alert suppression. No UI changes, no settings menu.
- **WAImmortal** (`com.turkbro.waimmortal`): everything in Lite plus in-app settings (`WhatsApp Settings -> WAImmortal Settings`, or shake to open):
  - Anti-View-Once, Ghost Status, Freeze Last Seen, Hide Typing, No Blue Mic on voice notes
  - Manual Blue Ticks (sends read receipts only when you reply) and Anti-Revoke
  - Call Confirm, Unlimited Pinned Chats, Forward Limit Bypass
  - Status Downloader, Voice Note Exporter, Device Authentication Chat Lock
  - Hide Meta AI floating button, hide Channels/Communities tabs, move or hide Archived chats

## How the spoof works

This works on any rootless-jailbroken iPhone running iOS 15.0 to 16.7.x (including iPhone 11, 12, 13, 13 Pro, and 14 on iOS 15.x/16.x). You do not need to be on the versions listed below.

UIKit version checks stay on the device's real major iOS branch (`15.8.8` on iOS 15, `16.7.16` on iOS 16). The newer device-matched version is returned by WhatsApp's `WASystemVersion` symbol; the selected build is also supplied to its `WamEventDaily` telemetry hook. General `kern.osversion` and `SystemVersion.plist` build reads retain the real build. The built-in device profiles are snapshots and should be verified before claiming they are the latest available:

- iPhone 6s / 7 / SE 1 / iPod touch 7 (`iPhone8,*`, `iPhone9,*`, `iPod9,*`, `iPad5,*`) -> spoofed to WhatsApp as `iOS 15.8.8` (`19H422`)
- iPhone 8 / X (`iPhone10,*`) -> spoofed to WhatsApp as `iOS 16.7.16` (`20H392`)
- iPhone XS / XR (`iPhone11,*`) -> spoofed to WhatsApp as `iOS 18.7.12` (`22H390`)
- iPhone 11 / 12 / 13 / 14 series (`iPhone12,*`+) -> spoofed to WhatsApp as `iOS 26.7.3` (`23H131`)

The same-major runtime version is still a reported value: it does not install security updates or newer iOS APIs. WhatsApp's current published requirement is iOS 15.5 or later as of November 30, 2026, and WhatsApp does not support modified iOS installations. Full-edition features use private WhatsApp selectors that can change between releases. Manual Blue Ticks holds receipts in memory until a reply; a process restart discards them. Device Authentication Chat Lock accepts the authentication methods allowed by iOS for device-owner authentication, including passcode fallback.

<p>
  <img src="screenshots/firmware-spoofing.jpg" alt="WAImmortal Firmware Spoofing Settings" width="320">
</p>

## Install

Back up your chats first, then install the `.deb` in Sileo or Filza and restart WhatsApp.

- **Opening Settings (Full):** open WhatsApp **Settings** and tap the green shield icon (top-left) or the **WAImmortal Settings** button at the bottom, or shake your iPhone anywhere in WhatsApp.
- **Lite:** no settings menu, runs automatically after restarting WhatsApp.

## Building

Requires [Theos](https://theos.dev/). Run inside either the Full (`WAImmortal`) or Lite (`WAImmortal_Lite`) directory:

```bash
make package FINALPACKAGE=1
```

## Donations

If WAImmortal keeps WhatsApp working on your jailbreak and you'd like to help keep it maintained:

<a href="https://buymeacoffee.com/turkbro" target="_blank"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me A Coffee" height="41"></a>
