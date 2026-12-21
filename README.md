# Phone Headset — Use Your MacBook Mic & Speakers for Android Calls

**Finally talk on real Android cellular calls using your MacBook's built-in microphone (or wired headphones) and speakers — over pure built-in Bluetooth.**

Most macOS tools for Android (KDE Connect, AirDroid, `scrcpy`, Pushbullet) can show call notifications or mirror audio one-way, **but none of them let you use your MacBook's microphone on an Android phone call**. Modern macOS blocks third-party apps from opening Bluetooth HFP phone-call audio (`kIOReturnUnsupported`), and unrooted Android blocks injecting external mic audio over USB or Wi-Fi.

**Phone Headset solves this** by running a clean-room userspace Bluetooth Hands-Free (HFP) + Phonebook Access (PBAP) stack directly on your Apple Silicon MacBook's built-in Bluetooth chip — **zero USB dongles, zero root, zero SIP changes, zero ADB, zero cables**.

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

## Why Phone Headset vs. Other Mac-to-Android Call Tools

| Capability | Phone Headset (v2.0+) | KDE Connect / AirDroid | `scrcpy` Audio | Built-in macOS Bluetooth |
|---|:---:|:---:|:---:|:---:|
| **Speak through MacBook mic on cellular calls** | **Yes (Full-Duplex + AEC)** | No | No | Blocked by macOS |
| **Use wired headphones plugged into Mac for calls** | **Yes** | No | Speaker only | No |
| **Hear caller on Mac speakers (no phone double-audio)** | **Yes** | No | Workaround only | No |
| **Answer, decline, dial & live in-call DTMF from Mac** | **Yes** | Partial | No | No |
| **Sync full Contacts & Recents without USB debugging** | **Yes (Bluetooth PBAP)** | Needs app/network | Blocked on Xiaomi/MIUI | No |
| **No USB Bluetooth dongle, no root, no SIP disable** | **Yes** | Yes | Needs USB/Wi-Fi ADB | N/A |
| **Dial Android contacts hands-free with "Hey Siri" on Mac** | **Yes (Real Siri Voice)** | No | No | No |
| **6-digit mutual Bluetooth pairing security** | **Yes (MITM-protected)** | Local Wi-Fi | Open TCP ADB | Yes |

> [!NOTE]
> **How built-in Bluetooth mic & speaker audio works without root or SIP changes:**
> - **Temporarily pauses macOS system Bluetooth while connected:** Because Apple blocks apps from opening Bluetooth HFP SCO phone-call channels through the macOS Bluetooth daemon (`kIOReturnUnsupported`), Phone Headset temporarily takes clean userspace ownership of your Apple Silicon MacBook's built-in Bluetooth controller (via XNU Skywalk `os_channel` + open-source [BTstack](https://github.com/bluekitchen/btstack)) while Headset Mode is ON, and **automatically restores macOS system Bluetooth** the instant you disconnect or quit.
> - **Wired headset friendly:** While Headset Mode is ON, use your MacBook's built-in microphone and speakers or plug in any 3.5 mm / USB-C wired headphones or desktop USB mic.
> - **Ad-hoc signed open-source build:** If downloading the DMG manually instead of using the one-line installer, right-click `PhoneHeadset.app` → **Open** on first launch.

## Features

- **Real MacBook Microphone + Speaker on Android Cellular Calls** — Speaks Bluetooth HFP 1.7 Hands-Free (mSBC 16 kHz wideband & CVSD 8 kHz + packet loss concealment) directly over your MacBook's built-in Bluetooth radio, bridged to macOS `VoiceProcessingIO` with hardware-accelerated Acoustic Echo Cancellation (AEC). Works seamlessly with your MacBook's built-in mic, USB mics, or wired headphones.
- **Pure Bluetooth Contacts & Recent Calls Sync (PBAP)** — Pulls your complete phonebook (`telecom/pb.vcf`) and recent call history (`telecom/cch.vcf`) over standard Bluetooth PBAP. Works across Nothing, Samsung, Pixel, OnePlus, Xiaomi/Redmi, and even iPhone — zero USB debugging and zero OEM permission blocks.
- **Mutual 6-Digit Bluetooth Pairing Security** — Uses MITM-protected Bluetooth Numeric Comparison (`DISPLAY_YES_NO`). Both your Mac and phone display the same 6-digit code and require explicit mutual approval; once paired, your Mac stays hidden (non-discoverable) and automatically blocks unsolicited pairing/connection attempts.
- **Mac Phone-Style Menu Bar Panel** — Anchored cleanly beneath the menu bar (notched MacBook safe) with four focused tabs:
  - **Contacts** — Instant search across all Bluetooth-synced contacts with one-click calling.
  - **Recents** — Incoming, outgoing, and missed call history with timestamps and one-click redial.
  - **Keypad** — Full `0–9`, `*`, `#` dial pad with clipboard paste (`⌘V` or 1-click Paste button), live contact matching, and live in-call DTMF touch tones.
  - **Settings** — One-click Connect/Disconnect, 6-digit mutual Bluetooth pairing, Sync Contacts, Forget Phone, built-in Apple ringtones, and App Tools (Test Call Popup, View Log, Quit).
- **Floating Incoming & Active Call HUD** — Pops up cleanly at the top-right corner of your Mac, resolves caller ID against your Bluetooth-synced contacts, plays native macOS ringtones (*Reflection*, *Opening*, *Radial*, *Marimba*, *Silk*, *Old Phone*, etc.), lets you Answer/Decline/End on first click, or click top-left `✕` to dock call controls into the menu panel without hanging up.
- **Real Siri Voice Dialing** — Ships with a signed Apple Shortcut (`Call-on-Phone.shortcut`) powered by on-device phonetic + recents-weighted contact matching (`PhoneHeadset --match`) so real Siri speaks and disambiguates contacts before dialing over Bluetooth.

## Quick Start

### Option A: One-line install *(recommended — zero Homebrew or USB dependencies)*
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

### Pairing your Android phone (10 seconds)
1. Open **Phone Headset** (grant Microphone & Bluetooth access when prompted on launch) and click **Connect**.
2. On your Android phone, open **Bluetooth settings** and tap **`PhoneHeadset`**.
3. Confirm the **6-digit verification code** matches on both your Android phone and Mac, then click **Accept & Pair**.
4. Tap **Allow** if Android asks to share contacts and call history (or enable **Contact sharing** in `PhoneHeadset`'s Bluetooth device settings).
5. Done — future sessions auto-reconnect while staying hidden from nearby devices.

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
│   ├── Core.swift                  # Pure Bluetooth HFP/PBAP manager, mutual SSP security, vCard 2.1/3.0 parser, SmartContactMatcher
│   ├── UI.swift                    # Minimal B&W SwiftUI panel (Contacts, Recents, Keypad, Settings) + Floating Call HUD
│   ├── main.swift                  # NSStatusItem entry point, Edit menu (Cmd+V), URL handler, --match CLI & AppDelegate
│   └── BTHelper/
│       ├── main.c                  # BTstack HFP Hands-Free + PBAP Client + MITM Numeric Comparison helper (phoneheadset-bt)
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
