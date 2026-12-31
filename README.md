# Phone Headset — Bluetooth HFP Mac Mic & Speakers for Android Calls

An open-source macOS menu-bar app for Apple Silicon Macs that lets you use your Mac’s microphone and speakers on Android cellular calls over Bluetooth HFP, sync contacts and recent calls via PBAP, and optionally dial with a Siri Shortcut.

**[Website](https://igotlinux.github.io/PhoneHeadset/)** · **[Releases & Checksums](https://github.com/igotlinux/PhoneHeadset/releases/latest)** · **[Security Policy](SECURITY.md)** · **[Report a Device Result](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md)**

> [!NOTE]
> **Requirements & quick heads-up:**
> - **Apple Silicon Macs (M1–M4):** Targets macOS 13+ (tested on macOS 26.3); Intel Macs aren't supported.
> - **Bluetooth pauses while connected:** Headset Mode uses its own Bluetooth stack (BTstack over Skywalk), so other Bluetooth devices (AirPods, Bluetooth mouse/keyboard) pause while you're connected and reconnect automatically when you disconnect or quit. Use your Mac's built-in mic/speakers or wired headphones during calls.
> - **First launch:** Builds are open-source and ad-hoc signed (not Apple-notarized), so use **right-click → Open** once on first launch.
> - **Good to know:** Relies on macOS Skywalk Bluetooth channels (may need an update after major macOS upgrades) and isn't meant for emergency calls.

<p align="center">
  <img src="web/public/screenshots/contacts.png" width="260" alt="Phone Headset Contacts tab" />
  <img src="web/public/screenshots/keypad.png" width="260" alt="Phone Headset Keypad tab" />
  <img src="web/public/screenshots/bluetooth.png" width="260" alt="Phone Headset Settings tab" />
</p>
<p align="center">
  <img src="web/public/screenshots/incoming-call.png" width="380" alt="Floating incoming call banner" />
  <img src="web/public/screenshots/active-call.png" width="380" alt="Floating active call banner" />
</p>

## Install

### Option 1 (Recommended): Manual DMG + SHA-256 Verification
1. Download **`PhoneHeadset-2.0.3-macOS.dmg`** and `checksums.txt` from [GitHub Releases](https://github.com/igotlinux/PhoneHeadset/releases/latest).
2. Verify the SHA-256 checksum in Terminal against `checksums.txt` on the release page:
   ```bash
   shasum -a 256 ~/Downloads/PhoneHeadset-2.0.3-macOS.dmg
   ```
3. Drag **PhoneHeadset.app** into **Applications**. On first launch, right-click **PhoneHeadset.app -> Open**.

### Option 2 (Optional): Installer Script
Inspect the full script first at [`web/public/install.sh`](web/public/install.sh). It resolves the latest GitHub release tag, downloads the release ZIP, copies `PhoneHeadset.app` into `/Applications`, clears the quarantine xattr, launches the app, and asks interactively whether to download and open the optional Siri Shortcut:
```bash
curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash
```

### Option 3: Build From Source
Requires Xcode Command Line Tools (`xcode-select --install`) and `cmake`:
```bash
git clone https://github.com/igotlinux/PhoneHeadset.git
cd PhoneHeadset
./build.sh --install
open /Applications/PhoneHeadset.app
```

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

## Security, Permissions & Privacy

- **Security:** Pairing uses Bluetooth 6-digit numeric comparison (`SSP_IO_CAPABILITY_DISPLAY_YES_NO`), and the Mac stays non-discoverable after pairing. Phone Headset has **not** been independently audited. See [SECURITY.md](SECURITY.md) for full details and private vulnerability reporting.
- **Permissions & entitlements:** Requests Microphone (for CoreAudio `VoiceProcessingIO` call audio) and Bluetooth (to pause/restore macOS Bluetooth around Headset Mode). Runs in standard macOS userspace with ad-hoc signing and empty entitlements — no admin password, `sudo`, or privileged daemon is required. Contacts and call history are pulled via Bluetooth PBAP when allowed on the phone and cached locally in plain UTF-8 under `~/Library/Caches/PhoneHeadset/` (`directory.json`, `pb.vcf`, `cch.vcf`) until cleared via **Settings -> Clear** or deleted manually (protected by macOS user permissions and FileVault if enabled). The optional `"Call on Phone"` Siri Shortcut requires enabling **Shortcuts -> Settings -> Advanced -> Allow Running Scripts**, which applies globally to Apple Shortcuts.
- **Privacy & network audit:** Designed to run locally over Bluetooth with no accounts, analytics, or telemetry. Verified from source: the app's single outbound HTTP call is an optional fallback download of `Call-on-Phone.shortcut` from GitHub Pages if the bundled copy inside `PhoneHeadset.app` is missing.
- **Multi-phone behavior:** Connects to one active phone at a time (`phoneheadset-bt` tracks a single active connection and paired address). To switch phones, use **Settings -> Pair New** (or forget the current phone first) and confirm the 6-digit pairing code on the new phone.
- **Local paths:** `~/Library/Caches/PhoneHeadset/`, `~/Library/Application Support/PhoneHeadset/bt_keys.tlv`, and `~/Library/Logs/PhoneHeadset.log`.

## Uninstall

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
