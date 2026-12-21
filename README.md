# Phone Headset for macOS

A lightweight, native macOS menu-bar Bluetooth Phone app for Android. Turn your MacBook into a full-duplex **Bluetooth Hands-Free headset** using your Mac's **built-in microphone (or wired headphones) and speakers**, sync your **Contacts & Recent Calls over Bluetooth (PBAP)**, dial from a Mac keypad with live DTMF tones, answer incoming calls from a floating HUD, and dial hands-free with **Siri**.

Zero cables · Zero USB debugging · Zero Wi-Fi setup · Zero Homebrew dependencies.

**[Website & Download](https://igotlinux.github.io/PhoneHeadset/)** · **[Latest Release (.dmg)](https://github.com/igotlinux/PhoneHeadset/releases/latest)**

<p align="center">
  <img src="web/public/screenshots/contacts.png" width="260" alt="Contacts tab" />
  <img src="web/public/screenshots/keypad.png" width="260" alt="Keypad tab" />
  <img src="web/public/screenshots/bluetooth.png" width="260" alt="Settings tab" />
</p>
<p align="center">
  <img src="web/public/screenshots/incoming-call.png" width="380" alt="Floating Incoming Call HUD" />
  <img src="web/public/screenshots/active-call.png" width="380" alt="Floating Active Call HUD" />
</p>

> [!NOTE]
> **How built-in Bluetooth calling works without root or SIP changes:**
> - **Pauses macOS Bluetooth while connected:** Modern macOS blocks third-party apps from opening Bluetooth HFP SCO phone-call audio through the system daemon (`kIOReturnUnsupported`). When you turn **Bluetooth Headset Mode** ON, Phone Headset temporarily takes clean userspace ownership of your Apple Silicon MacBook's built-in Bluetooth controller (via Skywalk `os_channel` + open-source [BTstack](https://github.com/bluekitchen/btstack)), and **automatically restores macOS system Bluetooth** the instant you switch off or quit.
> - **Wired headphones supported:** While Headset Mode is ON, use your MacBook's built-in mic and speakers or any wired 3.5 mm / USB-C headset plugged into your Mac.
> - **Ad-hoc signed (open source):** If downloading the DMG directly instead of the one-line installer, right-click `PhoneHeadset.app` → **Open** on first launch.

## Features

- **Full-Duplex Mac Mic + Speaker on Cellular Calls** — Speaks HFP Hands-Free (mSBC 16 kHz wideband & CVSD 8 kHz) directly over your MacBook's built-in Bluetooth chip, bridged to macOS `VoiceProcessingIO` with Acoustic Echo Cancellation (AEC). Works seamlessly with your Mac mic or wired headphones.
- **Pure Bluetooth Contacts & Recent Calls Sync (PBAP)** — Automatically pulls your phonebook (`telecom/pb.vcf`) and call history (`telecom/cch.vcf`) over standard Bluetooth PBAP. Works across Nothing, Samsung, Pixel, OnePlus, Xiaomi/Redmi, and even iPhone — no USB debugging or OEM security workarounds.
- **Mac Phone-Style Menu Bar Panel** — Anchored cleanly beneath the menu bar (notched MacBook safe) with four clean tabs:
  - **Contacts** — Instant search across all Bluetooth-synced contacts with one-click calling.
  - **Recents** — Incoming, outgoing, and missed call history with timestamps and one-click redial.
  - **Keypad** — Full `0–9`, `*`, `#` dial pad with clipboard paste (`⌘V` or Paste button), live contact matching, and live in-call DTMF touch tones.
  - **Settings** — One-click Connect/Disconnect, 6-digit mutual Bluetooth pairing confirmation (stays hidden once paired), Sync Contacts, Forget Phone, Apple ringtones, and App Tools (Test Call Popup, Log, Quit).
- **Floating Incoming & Active Call HUD** — Pops up cleanly at the top-right corner of your Mac, resolves caller ID against your Bluetooth-synced contacts, plays native macOS ringtones (*Reflection*, *Opening*, *Radial*, *Marimba*, *Silk*, *Old Phone*, etc.), and lets you Answer, Decline, or Hang Up with a live timer.
- **Real Siri Voice Dialing** — Ships with a ready-to-import signed Apple Shortcut (`Call-on-Phone.shortcut`) powered by on-device phonetic + recents-weighted contact matching (`PhoneHeadset --match`).

## Quick Start

### Option A: One-line install *(recommended — zero dependencies)*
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
1. Click the phone icon in your Mac's menu bar and press **Connect**.
2. On your phone, open **Bluetooth settings** and pair with **`PhoneHeadset`**.
3. Tap **Allow** if your phone asks to share contacts and call history (or enable **Contact sharing** in `PhoneHeadset`'s Bluetooth device settings).
4. Done — future sessions auto-reconnect automatically.

## Siri & Apple Shortcuts

Download and double-click **[Call-on-Phone.shortcut](Assets/Call-on-Phone.shortcut)** (also attached to every GitHub Release):
1. Click **Add Shortcut**.
2. In **Shortcuts → Settings → Advanced**, tick **Allow Running Scripts** once.
3. Say **"Hey Siri, Call on Phone"** — Siri asks *"Who do you want to call?"*, matches your Bluetooth-synced contacts phonetically (`PhoneHeadset --match`), asks *"Which one?"* in Siri's real voice if multiple match, and dials over Bluetooth HFP.

| URL / CLI | Action |
|---|---|
| `PhoneHeadset --match "Drew"` | Fast (<15 ms) phonetic + recents-weighted contact lookup for Siri Shortcuts |
| `phoneheadset://call?q=Maya` | Phonetic + recents-weighted contact match (or dials a number) |
| `phoneheadset://call?q=Purush&exact=1` | Dials exact chosen contact (prefers most recently called if duplicates exist) |
| `phoneheadset://answer` | Answers an incoming call |
| `phoneheadset://hangup` | Declines or hangs up the current call |

## Architecture & Project Structure

```
PhoneHeadset/
├── Sources/
│   ├── Core.swift                  # Pure Bluetooth HFP/PBAP manager, vCard 2.1/3.0 parser, SmartContactMatcher, AppState
│   ├── UI.swift                    # Minimal B&W SwiftUI panel (Contacts, Recents, Keypad, Bluetooth) + Call HUD
│   ├── main.swift                  # NSStatusItem entry point, URL handler, --match CLI & AppDelegate
│   └── BTHelper/
│       ├── main.c                  # BTstack HFP Hands-Free + PBAP Client helper (phoneheadset-bt)
│       ├── skywalk_transport.c/.h  # Clean-room XNU Skywalk os_channel HCI/ACL/SCO transport
│       ├── coreaudio_bridge.c/.h   # Full-duplex CoreAudio VoiceProcessingIO (AEC) audio bridge
│       ├── btstack_config.h        # BTstack Classic + HFP mSBC/CVSD + PBAP GOEP/L2CAP ERTM config
│       └── CMakeLists.txt          # CMake build for phoneheadset-bt (auto-clones BTstack BSD-3-Clause)
├── Assets/
│   ├── AppIcon.icns                # Custom macOS app & DMG volume icon
│   ├── dmg-background.png          # Minimal B&W DMG installer artwork
│   └── Call-on-Phone.shortcut      # Signed macOS Siri Shortcut
├── web/                            # React 19 + Vite + Motion landing page (deployed to GitHub Pages)
├── .github/workflows/              # Automated Universal DMG release & GitHub Pages deployment
├── Info.plist                      # macOS bundle metadata & phoneheadset:// URL scheme
├── build.sh                        # Swift + CMake Universal Binary & styled DMG builder
├── LICENSE                         # MIT License
└── README.md
```

## Troubleshooting

- Open **Settings → View Log** (or inspect `~/Library/Logs/PhoneHeadset.log`).
- If contacts didn't sync after pairing, open your phone's **Bluetooth → PhoneHeadset → Settings**, enable **Contact sharing**, then click **Sync Contacts** in Phone Headset.
- To pair a different phone, open **Settings** and click **Forget** or **Pair New** (opens a 90-second pairing window with 6-digit mutual code confirmation).

## License

MIT — see [LICENSE](LICENSE). Bundles [BTstack](https://github.com/bluekitchen/btstack) (BSD-3-Clause).
