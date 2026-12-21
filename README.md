# Phone Headset — Use Your MacBook Mic & Speakers for Android Calls

A free, open-source macOS menu-bar Phone app that lets you **answer, dial, and speak on real Android cellular calls using your MacBook's microphone (or wired headphones) and speakers** over your Mac's built-in Bluetooth chip — plus automatic Bluetooth PBAP contact/recents sync and `"Hey Siri"` voice dialing.

**[Website & Download](https://igotlinux.github.io/PhoneHeadset/)** · **[Latest Release (.dmg)](https://github.com/igotlinux/PhoneHeadset/releases/latest)** · **[Submit a Compatibility Report](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md)**

> [!WARNING]
> **Read before installing — Bluetooth Controller Takeover Trade-off:**
> - **Pauses macOS system Bluetooth while connected:** Because Apple blocks third-party macOS apps from opening phone HFP SCO audio through the system Bluetooth daemon (`kIOReturnUnsupported`), turning **Bluetooth Headset Mode ON** temporarily powers off macOS Bluetooth and takes direct userspace control of your Mac's built-in Bluetooth controller.
> - **Wireless accessories disconnect during Headset Mode:** AirPods, Magic Mouse, Magic Trackpad, and Bluetooth keyboards will disconnect while Headset Mode is ON. Use your MacBook's built-in keyboard/trackpad and speakers/mic — or **wired 3.5 mm / USB-C headphones & USB mics** — while connected.
> - **Automatic restore:** Turning Headset Mode OFF or quitting Phone Headset immediately turns macOS system Bluetooth back on.
> - **Apple Silicon PCIe Bluetooth only (so far):** Uses Apple's Skywalk (`AppleConvergedIPCRTIInterface`) channels. See the [Tested-On Matrix](#tested-on-matrix) below — Intel Macs are unverified/unsupported.

<p align="center">
  <img src="web/public/screenshots/contacts.png" width="260" alt="Contacts tab" />
  <img src="web/public/screenshots/keypad.png" width="260" alt="Keypad tab" />
  <img src="web/public/screenshots/bluetooth.png" width="260" alt="Settings tab" />
</p>
<p align="center">
  <img src="web/public/screenshots/incoming-call.png" width="380" alt="Floating Incoming Call HUD" />
  <img src="web/public/screenshots/active-call.png" width="380" alt="Floating Active Call HUD" />
</p>

## Honest Comparison With Existing Tools

Other tools *have* tried to solve Android-to-Mac calling — here is where each approach stands on modern macOS and the exact trade-offs involved:

| Tool | Mac Mic on Cellular Calls (Modern macOS) | Contacts & Recents | Price / License | Trade-off / Current Status |
|---|---|---|---|---|
| **Phone Headset** | **Yes** — full-duplex HFP (`mSBC 16 kHz` / `CVSD 8 kHz`) + CoreAudio AEC | **Yes** (Bluetooth PBAP, no Android app) | Free / MIT | **Pauses macOS system BT while ON** (AirPods / BT mouse disconnect until off). Apple Silicon Skywalk only. |
| **HandsFree 2** | Legacy `IOBluetoothHandsFreeDevice` — **broken on modern macOS** | Legacy BT | Paid (Mac App Store) | Apple's `IOBluetoothHandsFreeDevice` rejects phone SCO audio on modern macOS (`kIOReturnUnsupported` / `-536870201`). |
| **Call Connector / Connecton** | Legacy `IOBluetooth` HFP — **broken / unreliable on modern macOS** | Legacy BT | Paid / Subscription | Relies on the same restricted macOS system Bluetooth HFP stack that rejects third-party phone SCO channels on Sequoia / macOS 26. |
| **HFPilot** (`maratsarbasov/HFPilot`) | **Yes** — same Skywalk + BTstack HFP technique | No (AI agent focus) | Open source | Built as an **AI voice agent / MCP server**, not a daily human Phone app (no PBAP contacts, dialer, ringtones, or Siri). Same BT pause trade-off. |
| **KDE Connect / AirDroid / Synqed** | **No** (notifications & control only) | Via Android app + Wi-Fi | Free / Freemium | Keeps macOS Bluetooth intact, but unrooted Android blocks injecting Mac mic audio into cellular calls over Wi-Fi. |
| **`scrcpy` Audio** | **No** (one-way downlink speaker only) | No (ADB) | Free / Apache-2.0 | Speaker audio only; requires USB/Wi-Fi ADB debugging and cannot transmit Mac mic into cellular uplink. |

### Why Legacy `IOBluetooth` Apps Break on Current macOS (Technical Evidence)
During development of Phone Headset, we tested Apple's public `IOBluetoothHandsFreeDevice` API directly against an Android phone on macOS 26.3 (Apple M4). While RFCOMM HFP signaling connects, opening the synchronous audio link (SCO) for phone calls fails immediately with:
```text
IOBluetoothHandsFreeDevice SCO open failed: kIOReturnUnsupported (-536870201)
```
Apple restricts third-party apps using `bluetoothd` from opening phone SCO channels (reserving Continuity calling exclusively for iPhones). Phone Headset works around this in clean userspace — with no root, no kext, and no SIP disabled — by opening the Broadcom controller's Skywalk `hci`, `acl`, and `sco` `os_channel` pipes directly via [BTstack](https://github.com/bluekitchen/btstack) (BSD-3-Clause) while system Bluetooth is temporarily powered off.

## Tested-On Matrix

We believe in listing only what has actually been verified on real hardware. **Independent testers on other Macs, macOS versions, and phones are very welcome** — please [open a Compatibility Report](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md).

### Macs & macOS Versions
| Hardware / OS | Bluetooth Controller | Status | Notes |
|---|---|---|---|
| **MacBook Air M4 (`Mac16,13`) · macOS 26.3 (`25D125`)** | Broadcom `BCM_4388C2` (PCIe Skywalk) | **Verified** | Full-duplex mSBC 16 kHz & CVSD 8 kHz (`tx=8027 / rx=8054, 0 errors`), PBAP contacts & recents, AEC, Siri. |
| **Apple M1 / M2 / M3 Macs** | Broadcom `BCM_4387` / `BCM_4388` (PCIe Skywalk) | **Unverified** | Same Skywalk IPC architecture; awaiting community test reports. |
| **macOS 13 Ventura / 14 Sonoma / 15 Sequoia** | Apple Silicon Skywalk | **Unverified** | Binary targets macOS 13.0+; runtime Skywalk verification needed. |
| **Intel Macs** | USB Bluetooth controller | **Unsupported / Unverified** | `AppleConvergedIPCRTIInterface` Skywalk pipes are Apple Silicon PCIe only. |

### Phones
| Phone | HFP Mic + Speaker | PBAP Contacts & Recents | Status |
|---|---|---|---|
| **Nothing Phone (1) (Android)** | Verified (mSBC 16 kHz & CVSD 8 kHz) | Verified (466 contacts, 60 recents) | **Verified** |
| **Google Pixel (Android)** | Unverified | Unverified | **Testers wanted** |
| **Samsung Galaxy (One UI)** | Unverified | Unverified | **Testers wanted** |
| **Xiaomi / Redmi / Poco (MIUI / HyperOS)** | Unverified | Unverified | **Testers wanted** (standard Bluetooth PBAP — no ADB Security Settings needed) |
| **OnePlus / Nothing / Motorola / iPhone** | Unverified | Unverified | **Testers wanted** |

## Features

- **Full-Duplex MacBook Mic + Speaker on Android Cellular Calls** — Bluetooth HFP 1.7 Hands-Free (mSBC 16 kHz wideband & CVSD 8 kHz + PLC) bridged to macOS `VoiceProcessingIO` with hardware Acoustic Echo Cancellation (AEC). Works with your MacBook mic, USB mics, or wired 3.5 mm / USB-C headphones.
- **Pure Bluetooth Contacts & Recent Calls Sync (PBAP)** — Pulls your phonebook (`telecom/pb.vcf`) and recent call history (`telecom/cch.vcf`) directly over Bluetooth without an Android companion app or USB debugging. Includes 1-click **Clear Saved Contacts** in Settings.
- **Mutual 6-Digit Bluetooth Pairing Security** — Enforces MITM-protected Bluetooth Numeric Comparison (`SSP_IO_CAPABILITY_DISPLAY_YES_NO`). Both Mac and Android display the same 6-digit code and require explicit confirmation; once paired, your Mac stays hidden (non-discoverable) and automatically blocks unauthorized devices.
- **Native Menu Bar Phone UI (Adaptive 13"–16")** — Scales cleanly for 13" MacBook Air up to 16" MacBook Pro & external displays, with a notch-safe menu bar icon and four tabs: **Contacts**, **Recents**, **Keypad** (with `⌘V` / 1-click Paste & live in-call DTMF), and **Settings**.
- **Floating Incoming & Active Call HUD** — Top-right macOS call popup with native Apple ringtones (*Reflection*, *Opening*, *Marimba*, etc.), first-click Answer/Decline/End, and a top-left `✕` button to dock call controls into the menu panel without hanging up.
- **Built-In `"Hey Siri"` Voice Dialing** — Bundles the signed `Call-on-Phone.shortcut` offline inside the app (**Settings → Setup Siri Shortcut**) with on-device phonetic + recents-weighted contact matching (`PhoneHeadset --match`).

## Quick Start

### Option A: One-line install *(zero Homebrew or USB dependencies)*
```bash
curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash
```
Downloads the latest Universal `PhoneHeadset.app` into `/Applications`, clears quarantine, launches the app, and optionally adds the **Call on Phone** Siri Shortcut.

### Option B: Build from source
Requires Xcode Command Line Tools (`xcode-select --install`) and `cmake` (`brew install cmake`):

```bash
git clone https://github.com/igotlinux/PhoneHeadset.git
cd PhoneHeadset
./build.sh --install
open /Applications/PhoneHeadset.app
```

### Pairing your phone (10 seconds)
1. Open **Phone Headset** (grant Microphone & Bluetooth access when prompted) and click **Connect**.
2. On your Android phone, open **Bluetooth settings** and tap **`PhoneHeadset`**.
3. Confirm the **6-digit verification code** matches on both your phone and Mac, then click **Accept & Pair**.
4. Tap **Allow** when Android asks to share contacts and call history (or enable **Contact sharing** in `PhoneHeadset`'s Bluetooth device settings).
5. Done — future sessions reconnect automatically while staying hidden from nearby devices.

## Siri & Apple Shortcuts

Click **Settings → Setup Siri Shortcut** inside the app (no download needed — the signed shortcut is bundled inside `PhoneHeadset.app`), or double-click **[Call-on-Phone.shortcut](Assets/Call-on-Phone.shortcut)**:
1. Click **Add Shortcut**.
2. In **Shortcuts → Settings → Advanced**, tick **Allow Running Scripts** once.
3. Say **"Hey Siri, Call on Phone"** — Siri asks *"Who do you want to call?"*, matches your Bluetooth-synced contacts phonetically (`PhoneHeadset --match`), asks *"Which one?"* in Siri's real voice when multiple match, and dials over Bluetooth HFP.

| URL / CLI | Action |
|---|---|
| `PhoneHeadset --match "Drew"` | Fast (<15 ms) phonetic + recents-weighted contact lookup for Siri Shortcuts |
| `phoneheadset://call?q=Maya` | Phonetic + recents-weighted contact match (or dials a number) |
| `phoneheadset://call?q=Purush&exact=1` | Dials exact chosen contact (prefers most recently called if duplicates exist) |
| `phoneheadset://answer` | Answers an incoming call |
| `phoneheadset://hangup` | Declines or hangs up the current call |

## Release Channels & Stability

`v2.0.2` is the current stable release. Going forward, experimental changes will be tagged as pre-releases (`v2.x.0-rc.1`) before cutting stable releases so cautious users always have a predictable version to rely on.

## Architecture & Project Structure

```
PhoneHeadset/
├── Sources/
│   ├── Core.swift                  # Bluetooth HFP/PBAP manager, SSP security, vCard 2.1/3.0 parser, SmartContactMatcher, PanelLayout
│   ├── UI.swift                    # Minimal B&W SwiftUI panel (Contacts, Recents, Keypad, Settings) + Floating Call HUD
│   ├── main.swift                  # Notch-safe NSStatusItem, Edit menu (Cmd+V), URL handler, --match CLI & AppDelegate
│   └── BTHelper/
│       ├── main.c                  # BTstack HFP Hands-Free + PBAP Client + MITM Numeric Comparison helper (phoneheadset-bt)
│       ├── skywalk_transport.c/.h  # Clean-room XNU Skywalk os_channel HCI/ACL/SCO transport
│       ├── coreaudio_bridge.c/.h   # Full-duplex CoreAudio VoiceProcessingIO (AEC) audio bridge
│       ├── btstack_config.h        # BTstack Classic + HFP mSBC/CVSD + PBAP GOEP/L2CAP ERTM config
│       └── CMakeLists.txt          # CMake build for phoneheadset-bt (auto-clones BTstack BSD-3-Clause)
├── Assets/
│   ├── AppIcon.icns                # Custom macOS app & DMG volume icon
│   ├── dmg-background.png          # Minimal B&W DMG installer artwork
│   └── Call-on-Phone.shortcut      # Signed macOS Siri Shortcut (bundled inside app Resources)
├── web/                            # React 19 + Vite + Motion landing page (deployed to GitHub Pages)
├── .github/
│   ├── ISSUE_TEMPLATE/             # Structured hardware/phone compatibility report template
│   └── workflows/                  # Automated Universal DMG release & GitHub Pages deployment
├── Info.plist                      # macOS bundle metadata & phoneheadset:// URL scheme
├── build.sh                        # Swift + CMake Universal Binary & styled DMG builder
├── LICENSE                         # MIT License
└── README.md
```

## Troubleshooting

- Open **Settings → View Log** (or inspect `~/Library/Logs/PhoneHeadset.log`).
- If contacts didn't sync after pairing, open your phone's **Bluetooth → PhoneHeadset → Settings**, enable **Contact sharing**, then click **Sync Contacts**.
- Use **Settings → Clear (N)** anytime to wipe cached contacts/recents from your Mac and resync fresh.
- To pair a different phone, open **Settings** and click the trash icon beside the paired phone or **Pair New** (opens a 90-second pairing window with 6-digit mutual code confirmation).

## License

MIT — see [LICENSE](LICENSE). Bundles [BTstack](https://github.com/bluekitchen/btstack) (BSD-3-Clause).
