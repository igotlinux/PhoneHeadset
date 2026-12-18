# Phone Headset for macOS

A lightweight, native macOS menu-bar Phone app for Android. Stream your Android phone's media and call audio to your Mac over Wi-Fi (or USB), sync your Contacts & Recent Calls, dial from a Mac keypad, and answer or decline incoming calls from a floating call banner—with Apple's built-in ringtones.

**[Website & Download](https://igotlinux.github.io/PhoneHeadset/)** · **[Latest Release (.dmg)](https://github.com/igotlinux/PhoneHeadset/releases/latest)**

<p align="center">
  <img src="web/public/screenshots/contacts.png" width="260" alt="Contacts tab" />
  <img src="web/public/screenshots/keypad.png" width="260" alt="Keypad tab" />
  <img src="web/public/screenshots/audio.png" width="260" alt="Audio and Discovered Devices tab" />
</p>
<p align="center">
  <img src="web/public/screenshots/incoming-call.png" width="380" alt="Floating Incoming Call HUD" />
  <img src="web/public/screenshots/active-call.png" width="380" alt="Floating Active Call HUD" />
</p>

> [!WARNING]
> **Please read before using:**
> - **Mac microphone is not sent into cellular calls:** You will hear the caller clearly on your Mac speakers (and your phone earpiece automatically quiets down), but you still speak into your Android phone's microphone. Modern macOS blocks Bluetooth HFP SCO audio from phones, and unrooted Android does not allow injecting external mic audio into cellular calls.
> - **Trusted Wi-Fi networks only:** Wireless mode uses ADB over TCP port `5555`. Only use wireless ADB on private/trusted networks—do not leave wireless debugging enabled on public Wi-Fi.
> - **Not Apple-notarized (ad-hoc signed):** On first launch, macOS Gatekeeper may warn that the app is from an unidentified developer. Right-click `PhoneHeadset.app` → **Open** (or allow it in **System Settings → Privacy & Security**).

## Features

- **Mac Phone-style Menu Bar Panel** — Anchored cleanly beneath the menu bar (notched MacBook safe) with four tabs:
  - **Contacts** — Syncs your Android contacts with instant search and one-click calling.
  - **Recents** — Shows your recent incoming, outgoing, and missed calls with one-click redial.
  - **Keypad** — Full `0–9`, `*`, `#` dial pad with live contact-name matching.
  - **Audio & Discovered Devices** — Independent toggles for media and call voice, automatic phone earpiece quieting during calls, Apple ringtone picker, automatic Wi-Fi mDNS device discovery, and manual IP connect.
- **Smart Dual-Mode Audio Routing** — Keep both **Play phone media on Mac** and **Play caller's voice on Mac** turned ON at the same time:
  - Normally streams your phone's music, videos, and app audio to your Mac speakers (while muting the phone).
  - Automatically switches to **caller's voice** (`voice-call-downlink`) when a call rings or connects, and switches right back to media when the call ends.
- **Floating Incoming & Active Call HUD** — Pops up at the top-right corner of your Mac above all windows when a call comes in, resolves the caller's name from your synced contacts, plays your chosen ringtone, and lets you **Answer**, **Decline**, or **Hang Up** with a live call timer.
- **Built-in Apple Ringtones** — Uses macOS's built-in ringtones (*Reflection*, *Opening*, *Radial*, *Marimba*, *Silk*, *Old Phone*, etc.) with a live preview button.
- **Wireless over Wi-Fi** — Plug in USB once to enable wireless ADB, then unplug the cable.
- **Siri & Apple Shortcuts** — Control calls by voice via `phoneheadset://` URLs with fuzzy contact matching.

## Siri & Apple Shortcuts

Download and double-click the ready-to-use signed Shortcut **[Call-on-Phone.shortcut](Assets/Call-on-Phone.shortcut)** (also attached to every GitHub Release and on the website):
1. Double-click `Call-on-Phone.shortcut` → click **Add Shortcut**.
2. In **Shortcuts → Settings → Advanced**, tick **Allow Running Scripts** once.
3. Say **"Hey Siri, Call on Phone"** — Siri asks *"Who do you want to call?"*, uses Phone Headset's on-device phonetic + recents matcher (`PhoneHeadset --match`), asks *"Which one?"* in Siri's real voice when multiple contacts match, and dials immediately.

| URL / CLI | Action |
|---|---|
| `PhoneHeadset --match "Drew"` | Fast (<15 ms) phonetic + recents-weighted contact lookup for Siri Shortcuts |
| `phoneheadset://call?q=Maya` | Phonetic + recents-weighted contact match (or dials a number) |
| `phoneheadset://call?q=Purush&exact=1` | Dials exact chosen contact (prefers most recently called if duplicates exist) |
| `phoneheadset://answer` | Answers an incoming call |
| `phoneheadset://hangup` | Declines or hangs up the current call |
| `phoneheadset://media?on=1` | Turns phone media streaming on (`on=0` for off) |

## Requirements

- **macOS 13 (Ventura) or later** (tested on Apple Silicon & macOS 26)
- **Xcode Command Line Tools**: `xcode-select --install`
- **Homebrew tools**:
  ```bash
  brew install scrcpy android-platform-tools
  ```
- **Android 11+ phone** with **USB debugging** enabled in Developer Options

## Quick Start

### Option A: One-line install *(recommended)*
```bash
curl -fsSL https://igotlinux.github.io/PhoneHeadset/install.sh | bash
```
Installs `scrcpy` & `adb` (if needed), downloads the latest Universal `PhoneHeadset.app` into `/Applications`, saves the signed Siri Shortcut to `~/Downloads`, and launches the app.

### Option B: Build from source
1. **Clone & build:**
   ```bash
   git clone https://github.com/igotlinux/PhoneHeadset.git
   cd PhoneHeadset
   ./build.sh
   open build/PhoneHeadset.app
   ```
   Or install directly into `/Applications`:
   ```bash
   ./build.sh --install
   open /Applications/PhoneHeadset.app
   ```

2. **Connect your Android phone (one-time USB setup for wireless):**
   - On Android: **Settings → About phone → tap Build number 7 times**, then **Settings → System → Developer options → enable USB debugging**.
   - Connect your phone to your Mac over USB and tap **Allow** (check *Always allow from this computer*).
   - Make sure your phone and Mac are on the **same Wi-Fi network**.
   - Click the phone icon in your Mac's menu bar → **Audio** tab → **Switch Wi-Fi**.
   - Once connected wirelessly, unplug the cable.

## Known Platform Limitations

- **Mac microphone into cellular calls:** Modern macOS blocks apps from opening Bluetooth HFP SCO audio channels to phones (`kIOReturnUnsupported`), and unrooted Android does not allow injecting external microphone audio over USB/Wi-Fi into cellular calls. You hear the caller clearly on your Mac speakers and speak into your phone's mic (for full Mac mic + speaker over cellular, a dedicated USB Bluetooth dongle with a userspace stack like BTstack is required).
- **Wi-Fi Client / AP Isolation:** Some public, campus, or guest Wi-Fi networks block devices on the same Wi-Fi from talking to each other. If wireless connection times out, disable AP/Client Isolation on your router or connect your Mac to your phone's Wi-Fi hotspot.

## Project Structure

```
PhoneHeadset/
├── Sources/
│   ├── Core.swift          # ADB/scrcpy engine, mDNS discovery, contacts/recents, Siri URLs, AppState
│   ├── UI.swift            # Minimal B&W SwiftUI panel (Contacts, Recents, Keypad, Audio) + Call HUD
│   └── main.swift          # NSStatusItem entry point, URL handler & AppDelegate
├── Assets/
│   ├── AppIcon.icns        # Custom macOS app & DMG volume icon
│   └── dmg-background.png  # Minimal B&W DMG installer artwork
├── web/                    # React 19 + Vite + Motion landing page (deployed to GitHub Pages)
├── .github/workflows/      # Automated Universal DMG release & GitHub Pages deployment
├── Info.plist              # macOS bundle metadata & phoneheadset:// URL scheme
├── build.sh                # Zero-dependency swiftc build, Universal Binary & styled DMG script
├── LICENSE                 # MIT License
└── README.md
```

## Troubleshooting

- Open **Log…** from the bottom of the menu panel (or inspect `~/Library/Logs/PhoneHeadset.log`).
- If you reboot your phone or switch Wi-Fi networks, plug in USB once and click **Audio → Switch Wi-Fi** again.

## License

MIT — see [LICENSE](LICENSE).
