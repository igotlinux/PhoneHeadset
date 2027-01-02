<div align="center">

<img src="web/public/favicon.svg" width="76" height="76" alt="Phone Headset app icon" />

# Phone Headset

### Answer and make Android phone calls on your MacBook — using your Mac's mic and speakers.

A free, open-source macOS menu-bar app for Apple Silicon Macs that turns your Mac into a native Bluetooth Hands-Free (HFP) headset for your Android phone. Talk directly through your MacBook’s microphone and speakers, sync contacts and recent calls over Bluetooth PBAP, and optionally dial with Siri — **no Android companion app, no Wi-Fi, no ADB, and no cloud account required.**

<p align="center">
  <a href="https://github.com/igotlinux/PhoneHeadset/releases/latest"><img src="https://img.shields.io/github/v/release/igotlinux/PhoneHeadset?style=flat-square&color=111111&label=release" alt="Latest GitHub release" /></a>
  <img src="https://img.shields.io/badge/macOS-13%2B_Apple_Silicon-111111?style=flat-square&logo=apple&logoColor=white" alt="macOS 13+ Apple Silicon" />
  <img src="https://img.shields.io/badge/Android-Bluetooth_HFP_%2F_PBAP-3ddc84?style=flat-square&logo=android&logoColor=white&labelColor=111111" alt="Android Bluetooth HFP and PBAP" />
  <img src="https://img.shields.io/badge/Android_App-Not_Required-555555?style=flat-square&labelColor=111111" alt="No Android companion app required" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT_%2B_BTstack-555555?style=flat-square&labelColor=111111" alt="MIT app source and BTstack non-commercial license" /></a>
</p>

<p align="center">
  <a href="https://igotlinux.github.io/PhoneHeadset/"><strong>Website</strong></a> ·
  <a href="#features">Features</a> ·
  <a href="#why-bluetooth-hfp-instead-of-wi-fi-or-adb">How It Works</a> ·
  <a href="#requirements--before-you-install">Requirements</a> ·
  <a href="#install">Install</a> ·
  <a href="#how-phone-headset-compares-last-checked-december-21-2026">Compare</a> ·
  <a href="#frequently-asked-questions">FAQ</a> ·
  <a href="https://github.com/igotlinux/PhoneHeadset/releases/latest">Releases &amp; Checksums</a>
</p>

<br />

<p align="center">
  <img src="media/hero.gif" width="840" alt="Phone Headset v2.0.4 demo: incoming Android call rings on macOS floating HUD, answered with two-way Mac mic and speaker audio over Bluetooth HFP, then ended cleanly" />
</p>
<p align="center">
  <sub><em>Interface demo (v2.0.4): answering an Android call on macOS with two-way Bluetooth HFP audio routing. <a href="media/hero.mp4">Download MP4</a> · <a href="https://igotlinux.github.io/PhoneHeadset/#screenshots">More demos</a></em></sub>
</p>

<details>
<summary><strong>More demos &amp; v2.0.4 screenshots</strong> (Contacts &amp; Keypad dialing, Settings &amp; automatic Bluetooth restore)</summary>
<br />
<p align="center">
  <img src="media/dialer.gif" width="420" alt="Phone Headset dialer demo: searching PBAP contacts, pasting a phone number in Keypad, and placing an Android call from Mac" />
  <img src="media/settings.gif" width="420" alt="Phone Headset v2.0.4 Settings demo: syncing Android contacts via PBAP and automatically restoring macOS Bluetooth" />
</p>
<p align="center">
  <img src="web/public/screenshots/contacts.png" width="250" alt="Phone Headset v2.0.4 macOS menu-bar Contacts tab synced from Android over Bluetooth PBAP" />
  <img src="web/public/screenshots/keypad.png" width="250" alt="Phone Headset v2.0.4 macOS Keypad tab with phone number paste and DTMF dialpad" />
  <img src="web/public/screenshots/bluetooth.png" width="250" alt="Phone Headset v2.0.4 macOS Settings tab showing Bluetooth Headset Mode, Restore BT When Away timeout, and contacts sync" />
</p>
<p align="center">
  <img src="web/public/screenshots/incoming-call.png" width="380" alt="Floating macOS incoming Android call banner with Answer and Decline controls" />
  <img src="web/public/screenshots/active-call.png" width="380" alt="Floating macOS active Android call banner showing live call timer and Mac mic audio" />
</p>
</details>

</div>

---

## Features

| Feature | What it does |
|---|---|
| **Two-Way Mac Mic & Speakers** | Answer, dial, and talk on Android cellular calls using your MacBook’s built-in microphone and speakers (or wired headphones) over Bluetooth HFP (`mSBC 16 kHz` wideband when supported by the phone, or `CVSD 8 kHz`), with CoreAudio `VoiceProcessingIO` acoustic echo cancellation (AEC). |
| **No Android App, Wi-Fi, or ADB** | Speaks standard Bluetooth Hands-Free Profile (HFP 1.7) directly to Android. There is no companion APK to install on your phone, no USB or wireless debugging to configure, no same-network Wi-Fi dependency, and no cloud account. |
| **Floating Call Banners & Dialpad** | Native SwiftUI menu-bar popover plus floating incoming and active call HUDs with Answer, Decline, End, live call timer, clipboard number paste, and keypad DTMF tones. |
| **Contacts & Call History Sync** | Pulls your Android contacts and recent calls locally over Bluetooth PBAP so incoming calls show caller names and you can search and dial straight from your Mac. |
| **Optional "Hey Siri" Dialing** | Ships an optional `"Call on Phone"` macOS Shortcut so you can place Android calls hands-free via Siri with local phonetic contact matching. |
| **Auto-Reconnect & Bluetooth Restore** | Retries automatically if you step away with your phone and come back (`2s -> 5s -> 15s -> 30s`), restores macOS Bluetooth automatically after a configurable away timeout (default 5 min), and recovers macOS Bluetooth on relaunch after a crash or force quit. |

## Why Bluetooth HFP Instead of Wi-Fi or ADB?

Most open-source Android-to-Mac continuity and Phone Link utilities connect over local Wi-Fi, KDE Connect, or ADB (`scrcpy`). They work well for notifications, clipboard sync, file transfers, screen mirroring, and call banners (Answer/Decline), while **actual two-way cellular voice audio stays on the Android phone**.

**Phone Headset** focuses specifically on making and answering Android phone calls with your Mac’s microphone and speakers. It implements Bluetooth HFP 1.7 and PBAP directly in userspace (`BTstack` over Apple Silicon Skywalk channels), so your Android phone treats your MacBook like a standard Bluetooth hands-free headset — routing call audio both ways without installing anything on Android.

## Requirements & Before You Install

> [!NOTE]
> Read these trade-offs before installing:
> - **Apple Silicon Macs (M1–M4):** Targets macOS 13+ (tested on macOS 26.3). Intel Macs lack the Apple Silicon Skywalk Bluetooth interface and are not supported.
> - **Bluetooth pauses while connected:** Headset Mode uses its own Bluetooth stack (`BTstack` over Skywalk), so other Bluetooth peripherals (AirPods, Bluetooth mouse/keyboard) pause while Headset Mode is ON and reconnect automatically when you disconnect, quit, or exceed your away timeout. Use your Mac’s built-in mic/speakers or wired headphones during calls.
> - **First launch (not notarized):** Builds are open-source and ad-hoc signed rather than Apple-notarized, so use **right-click -> Open** once on first launch (or verify the SHA-256 checksum / build from source).
> - **Good to know:** Relies on undocumented macOS Skywalk Bluetooth channels (may require an update after major macOS upgrades) and is not intended for emergency calls.

## Install

### Option 1 (Recommended): Homebrew Cask
```bash
brew install --cask igotlinux/tap/phoneheadset
```
- **Upgrade later:** `brew upgrade --cask igotlinux/tap/phoneheadset`
- **Inspect the Cask:** [`igotlinux/homebrew-tap/Casks/phoneheadset.rb`](https://github.com/igotlinux/homebrew-tap/blob/main/Casks/phoneheadset.rb) (verifies the release DMG SHA-256 automatically and auto-updates on every tagged release).
- **First launch:** Because builds are ad-hoc signed rather than Apple-notarized, allow the app once in **System Settings -> Privacy & Security -> Open Anyway** (or run `xattr -dr com.apple.quarantine /Applications/PhoneHeadset.app`).

### Option 2: Manual DMG + SHA-256 Verification
1. Download **`PhoneHeadset-2.0.4-macOS.dmg`** and `checksums.txt` from [GitHub Releases](https://github.com/igotlinux/PhoneHeadset/releases/latest).
2. Verify the SHA-256 checksum in Terminal against `checksums.txt` on the release page:
   ```bash
   shasum -a 256 ~/Downloads/PhoneHeadset-2.0.4-macOS.dmg
   ```
3. Drag **PhoneHeadset.app** into **Applications**. On first launch, right-click **PhoneHeadset.app -> Open** (or use **System Settings -> Privacy & Security -> Open Anyway**).

### Option 3 (Optional): Installer Script
Inspect the full script first at [`web/public/install.sh`](web/public/install.sh). It resolves the latest GitHub release tag, verifies the SHA-256 checksum, installs `PhoneHeadset.app` into `/Applications`, clears the quarantine xattr, launches the app, and asks interactively whether to add the optional Siri Shortcut:
```bash
curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash
```

### Option 4: Build From Source
Requires Xcode Command Line Tools (`xcode-select --install`) and `cmake`:
```bash
git clone https://github.com/igotlinux/PhoneHeadset.git
cd PhoneHeadset
./build.sh --install
open /Applications/PhoneHeadset.app
```

### First-Time Setup (1 Minute)
1. Open **Phone Headset** from your menu bar, allow **Microphone** and **Bluetooth** permissions, and click **Connect**.
2. On your Android phone, open **Settings -> Bluetooth**, tap **PhoneHeadset**, verify the **6-digit pairing code** matches on both screens, and allow **Contact sharing** if you want caller ID and contacts sync.
3. Answer incoming calls from the floating Mac HUD, dial from Contacts/Keypad, or click **Setup Siri** in Settings to enable `"Hey Siri, Call on Phone"`.

## How Phone Headset Compares (Last Checked: December 21, 2026)

A side-by-side overview of Mac apps for handling Android phone calls, grouped by whether call audio routes through your Mac or stays on the phone.

### Talk through your Mac's mic and speakers (Bluetooth)

| App | Price | Open source | Talk through Mac mic | Connection | Apple Silicon | Notes |
|---|---|---|---|---|---|---|
| **Phone Headset** | Free | Yes (MIT app source; bundles BTstack non-commercial) | Yes | Bluetooth (HFP/PBAP, own Bluetooth stack) | Yes (Apple Silicon only) | Pauses macOS Bluetooth while connected. Ad-hoc signed, not notarized. New project. |
| **Call Connector** | $5.99 | No | Yes | Bluetooth | Unverified | Mac App Store. Requires macOS 10.15 or later. Mixed reviews on reliability. |
| **PhoneCall - Handsfree** | $2.99 | No | Yes (per its listing) | Bluetooth | Unverified | Mac App Store. Requires macOS 10.10 or later. |

### Control calls from your Mac (audio stays on the phone)

| App | Price | Open source | Talk through Mac mic | Connection | Apple Silicon | Notes |
|---|---|---|---|---|---|---|
| **Unison** | Free | Unverified | No (audio stays on phone) | Wi-Fi | Unverified | Answer, decline, hang up and dial from the Mac. Requires macOS 14 or later. |
| **Synqed** | 7-day trial, then paid licence | No | Unverified | Wi-Fi | Yes (Apple silicon or Intel) | Syncs texts, calls, notifications, clipboard, files and screen. Requires macOS 14 or later. |

*Based on public listings. We have not tested competitor apps. Spot an error? [Open an issue](https://github.com/igotlinux/PhoneHeadset/issues).*  
*Legacy: HandsFree 2 (Tunabelly Software) is an older Bluetooth calling app. Its listings describe it as Intel-only, version 2.6.5, released in 2015.*  
*Not compared: Apple's built-in Phone/Continuity calling works with iPhone only, so it is not an option for Android.*

## Tested Devices

Wideband speech (`mSBC 16 kHz`) is used when the phone supports it; otherwise calls negotiate narrowband `CVSD 8 kHz`. Help expand this table by submitting a [Compatibility Report](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md).

| Phone Model | Android Version | macOS Version | Mac Model | Result | Wideband (mSBC) |
|---|---|---|---|---|---|
| **Nothing Phone (1) (`A063`)** | Android 15 | macOS 26.3 | MacBook Air (M4, BCM_4388C2) | Passed (calls, Mac mic + AEC, PBAP contacts & recents, Siri Shortcut) | Yes (`mSBC 16 kHz`; `CVSD 8 kHz` fallback also observed) |
| Google Pixel (series) | Not yet verified | Not yet verified | Apple Silicon | Not yet verified | Unverified |
| Samsung Galaxy (One UI) | Not yet verified | Not yet verified | Apple Silicon | Not yet verified | Unverified |
| Xiaomi / Redmi (HyperOS / MIUI) | Not yet verified | Not yet verified | Apple Silicon | Not yet verified | Unverified |

## Frequently Asked Questions

**Can I talk on Android phone calls using my MacBook’s microphone and speakers?**  
Yes. Phone Headset connects over Bluetooth Hands-Free Profile (HFP), routing two-way call audio to your MacBook’s microphone and speakers (or wired headphones) with CoreAudio `VoiceProcessingIO` echo cancellation.

**Do I need to install an Android app, enable ADB, or be on the same Wi-Fi?**  
No. Your Android phone pairs with Phone Headset over standard Bluetooth just like a car kit or headset. No companion Android APK, USB/wireless debugging, Wi-Fi network, or account is needed.

**How is this different from Apple Continuity or Wi-Fi Phone Link apps?**  
Apple Continuity works with iPhones. Most Android-to-Mac Wi-Fi/ADB continuity apps show call banners or answer/decline controls while voice audio remains on the phone. Phone Headset focuses on routing two-way cellular voice audio directly through your Mac’s mic and speakers.

**Why does macOS Bluetooth pause while connected, and does it turn back on automatically?**  
macOS does not expose an API for apps to register as a Bluetooth HFP headset, so Headset Mode talks to the built-in Broadcom Bluetooth controller directly via BTstack over Skywalk. macOS Bluetooth turns back on automatically when you disconnect, quit, leave your desk past the configurable away timeout (default 5 min), or relaunch after a crash.

**Does Phone Headset work on Intel Macs or iPhones?**  
Intel Macs are not supported because they lack the Apple Silicon Skywalk Bluetooth channel interface. iPhones already have native macOS Continuity calling and are not verified with Phone Headset.

## Security, Permissions & Privacy

- **Security:** Pairing uses Bluetooth 6-digit numeric comparison (`SSP_IO_CAPABILITY_DISPLAY_YES_NO`), and the Mac stays non-discoverable after pairing. Phone Headset has **not** been independently audited. See [SECURITY.md](SECURITY.md) for full details and private vulnerability reporting.
- **Permissions & entitlements:** Requests Microphone (for CoreAudio `VoiceProcessingIO` call audio) and Bluetooth (to pause/restore macOS Bluetooth around Headset Mode). Runs in standard macOS userspace with ad-hoc signing and empty entitlements — no admin password, `sudo`, or privileged daemon is required. Contacts and call history are pulled via Bluetooth PBAP when allowed on the phone and cached locally in plain UTF-8 under `~/Library/Caches/PhoneHeadset/` (`directory.json`, `pb.vcf`, `cch.vcf`) until cleared via **Settings -> Clear** or deleted manually (protected by macOS user permissions and FileVault if enabled). The optional `"Call on Phone"` Siri Shortcut requires enabling **Shortcuts -> Settings -> Advanced -> Allow Running Scripts**, which applies globally to Apple Shortcuts.
- **Privacy & network audit:** Call audio, pairing, and contacts sync stay local over Bluetooth with no accounts, analytics, or telemetry. Verified from source, the app makes at most two optional outbound HTTP requests: (1) an opt-out daily check to `https://api.github.com/repos/igotlinux/PhoneHeadset/releases/latest` (ephemeral session, no cookies or personal data; can be disabled in **Settings -> Updates -> Check Automatically**) to notify you when a new release is available, and (2) an optional fallback download of `Call-on-Phone.shortcut` from GitHub Pages if the bundled copy inside `PhoneHeadset.app` is missing.
- **Multi-phone behavior:** Connects to one active phone at a time (`phoneheadset-bt` tracks a single active connection and paired address). To switch phones, use **Settings -> Pair New** (or forget the current phone first) and confirm the 6-digit pairing code on the new phone.
- **Local paths:** `~/Library/Caches/PhoneHeadset/`, `~/Library/Application Support/PhoneHeadset/bt_keys.tlv`, and `~/Library/Logs/PhoneHeadset.log`.

## Uninstall

If installed via Homebrew, disconnect Headset Mode and quit Phone Headset first, then run:
```bash
brew uninstall --cask --zap phoneheadset
```

Or uninstall manually:
1. Disconnect Headset Mode and quit Phone Headset (**Settings -> Quit App**), then confirm macOS Bluetooth is restored.
2. Delete `/Applications/PhoneHeadset.app`.
3. Forget `PhoneHeadset` in your Android phone’s Bluetooth settings.
4. Remove local files:
   ```bash
   rm -rf ~/Library/Logs/PhoneHeadset.log ~/Library/Caches/PhoneHeadset "$HOME/Library/Application Support/PhoneHeadset"
   ```
5. If installed, remove `"Call on Phone"` from Apple Shortcuts.

## Troubleshooting

- Full troubleshooting guide (pairing failures, contacts not syncing, no audio, restoring Bluetooth, reading logs): https://igotlinux.github.io/PhoneHeadset/#/troubleshooting
- Log file: `~/Library/Logs/PhoneHeadset.log` (redact personal phone numbers and Bluetooth addresses before sharing).

## Contributing

Contributions, device test reports, bug fixes, and PRs are welcome!
- Read [CONTRIBUTING.md](CONTRIBUTING.md) for local build instructions, branching (`main` for releases, `dev` for integration), and PR guidelines.
- Follow the [Code of Conduct](CODE_OF_CONDUCT.md).
- Browse open [`good first issue`](https://github.com/igotlinux/PhoneHeadset/labels/good%20first%20issue) items or submit a [Compatibility Report](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md).

## Licensing & Trademarks

- **Phone Headset application source:** Licensed under the [MIT License](LICENSE).
- **Bundled BTstack dependency:** Prebuilt release binaries (and local builds linking `third_party/btstack`) bundle BlueKitchen BTstack under the [BlueKitchen BTstack License](https://github.com/bluekitchen/btstack/blob/master/LICENSE), whose **Clause 4 restricts redistribution, use, and modification to personal, non-commercial benefit** unless a commercial license is obtained from BlueKitchen GmbH (`contact@bluekitchen-gmbh.com`).
- **Trademarks:** Siri, Apple, macOS, MacBook, AirPods, iPhone, Android, and Bluetooth are trademarks of their respective owners; this project is not affiliated with or endorsed by them.
