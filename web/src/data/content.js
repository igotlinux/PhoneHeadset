// Ground-truth content data for Phone Headset site, verified from source, hardware, and logs.

export const REPO_URL = 'https://github.com/igotlinux/PhoneHeadset';
export const SECURITY_URL = `${REPO_URL}/blob/main/SECURITY.md`;
export const LICENSE_URL = `${REPO_URL}/blob/main/LICENSE`;
export const INSTALL_SCRIPT_SRC_URL = `${REPO_URL}/blob/main/web/public/install.sh`;
export const INSTALL_SCRIPT_URL = 'https://igotlinux.github.io/PhoneHeadset/install.sh';
export const COMPAT_REPORT_URL = `${REPO_URL}/issues/new?template=compatibility-report.md`;
export const BUG_REPORT_URL = `${REPO_URL}/issues/new`;

export const HERO_REQUIREMENTS = [
  { label: 'Apple Silicon Mac', note: 'M-series Macs' },
  { label: 'macOS 13+ target (tested on macOS 26.3)', note: 'minimum deployment target' },
  { label: 'Android phone with Bluetooth', note: 'HFP & PBAP' },
  { label: 'Pauses other Bluetooth while connected', note: 'AirPods / BT mouse disconnect' },
];

export const BEFORE_YOU_INSTALL = [
  {
    title: 'Pauses macOS Bluetooth while Headset Mode is ON',
    body: 'Phone Headset uses standard HFP and PBAP protocols through its own userspace Bluetooth stack (BTstack over Skywalk os_channel). While Headset Mode is ON, macOS system Bluetooth is paused—so AirPods, Bluetooth mice, and Bluetooth keyboards disconnect until you disconnect or quit, at which point macOS Bluetooth is restored. Use your MacBook’s built-in mic/speakers or wired audio during calls.',
  },
  {
    title: 'Apple Silicon Macs (M-series)',
    body: 'Built for Apple Silicon Macs using Broadcom PCIe Skywalk channels (AppleConvergedIPCRTIInterface). Intel Macs lack this interface, so Headset Mode fails at startup with a Skywalk channel lookup error and cannot connect. Compiled for macOS 13.0+ and verified on macOS 26.3; earlier macOS versions are not yet tested.',
  },
  {
    title: 'Ad-hoc signed, not notarized by Apple',
    body: 'Release builds are ad-hoc signed rather than notarized with a paid Apple Developer ID. When installing from the DMG, macOS Gatekeeper may require right-click -> Open on first launch. Verify the SHA-256 checksum below before opening.',
  },
  {
    title: 'Relies on undocumented macOS internals',
    body: 'Direct Bluetooth controller access depends on undocumented macOS Skywalk interfaces and may stop working after macOS updates.',
  },
  {
    title: 'Not for emergency calls',
    body: 'Do not rely on Phone Headset for emergency calls (911, 112, or local emergency services). Always dial emergency numbers directly on your phone.',
  },
];

export const TESTED_DEVICES = [
  {
    phoneModel: 'Nothing Phone (1) (A063)',
    androidVersion: 'Android 15',
    macosVersion: 'macOS 26.3',
    macModel: 'MacBook Air (M4, BCM_4388C2)',
    result: 'Passed — calls, Mac mic + AEC, PBAP contacts & recents, Siri Shortcut',
    wideband: 'Yes (mSBC 16 kHz; CVSD 8 kHz fallback also observed)',
  },
  {
    phoneModel: 'Google Pixel (series)',
    androidVersion: 'Not yet verified',
    macosVersion: 'Not yet verified',
    macModel: 'Apple Silicon (M1–M4)',
    result: 'Not yet verified — submit a compatibility report',
    wideband: 'Unverified',
  },
  {
    phoneModel: 'Samsung Galaxy (One UI)',
    androidVersion: 'Not yet verified',
    macosVersion: 'Not yet verified',
    macModel: 'Apple Silicon (M1–M4)',
    result: 'Not yet verified — submit a compatibility report',
    wideband: 'Unverified',
  },
  {
    phoneModel: 'Xiaomi / Redmi (HyperOS / MIUI)',
    androidVersion: 'Not yet verified',
    macosVersion: 'Not yet verified',
    macModel: 'Apple Silicon (M1–M4)',
    result: 'Not yet verified — submit a compatibility report',
    wideband: 'Unverified',
  },
];

export const KNOWN_LIMITATIONS = [
  {
    title: 'macOS update risk',
    body: 'Headset Mode relies on undocumented macOS Skywalk os_channel internals. Future macOS updates can change or block these interfaces without notice.',
  },
  {
    title: 'macOS Bluetooth pauses while connected',
    body: 'Other Bluetooth peripherals (AirPods, Magic Mouse, Bluetooth keyboards) disconnect while Headset Mode is ON and reconnect after you disconnect or quit.',
  },
  {
    title: 'Voice-grade Bluetooth audio',
    body: 'Call audio uses Bluetooth HFP: wideband speech (mSBC 16 kHz) when the phone supports it, or narrowband CVSD 8 kHz otherwise. It is designed for voice calls rather than music streaming.',
  },
  {
    title: 'One active phone at a time',
    body: 'The Bluetooth helper manages a single active phone connection and paired address at a time. To switch to another phone, use Settings -> Pair New (or forget the current phone first) and confirm the 6-digit pairing code on the new phone.',
  },
  {
    title: 'Apple Silicon Macs (no Intel support)',
    body: 'Depends on Apple Silicon Broadcom PCIe Skywalk channels (AppleConvergedIPCRTIInterface). On Intel Macs, Skywalk channel lookup fails at startup and Headset Mode cannot connect.',
  },
  {
    title: 'Not for emergency calls',
    body: 'Do not use Phone Headset for emergency calls. Always call emergency numbers directly on your phone.',
  },
];

export const PERMISSIONS_ITEMS = [
  {
    name: 'Microphone',
    why: 'Captures your voice from your MacBook mic or wired headset via CoreAudio VoiceProcessingIO (with acoustic echo cancellation) and sends it over Bluetooth HFP during active calls.',
  },
  {
    name: 'Bluetooth',
    why: 'Allows Phone Headset to read and temporarily pause macOS system Bluetooth before opening Skywalk channels, and to restore macOS Bluetooth when you disconnect or quit.',
  },
  {
    name: 'Contacts & Call History (via Bluetooth PBAP)',
    why: 'Requested from your Android phone over Bluetooth PBAP when you grant Contact Sharing on the phone. Stored locally as plain UTF-8 files under ~/Library/Caches/PhoneHeadset/ (directory.json, pb.vcf, cch.vcf) until cleared via Settings -> Clear or deleted manually; protected by macOS user-account permissions and FileVault (if enabled) rather than separate app-level encryption.',
  },
  {
    name: 'Shortcuts — "Allow Running Scripts"',
    why: 'Optional, needed only if you use the "Call on Phone" Siri Shortcut. Apple Shortcuts requires this global setting because the shortcut runs the local PhoneHeadset --match command to look up contacts phonetically. Note that enabling "Allow Running Scripts" applies to all Shortcuts on your Mac, not solely Phone Headset.',
  },
  {
    name: 'No admin password, privileged daemon, or special entitlements',
    why: 'Verified from source and codesign: Phone Headset runs in standard macOS userspace, uses ad-hoc signing with empty entitlements, and does not request administrator privileges, sudo, or a background LaunchDaemon.',
  },
];

export const PRIVACY_ITEMS = [
  {
    title: 'Runs locally over Bluetooth',
    body: 'Call audio, pairing, and contact sync happen directly between your Mac and your phone over local Bluetooth. No user account or cloud sync service is required.',
  },
  {
    title: 'Audited outbound network calls',
    body: 'Verified in source: the app sends no telemetry, analytics, or user data. It makes at most two optional outbound HTTP requests: (1) an opt-out daily check to GitHub Releases (api.github.com/repos/igotlinux/PhoneHeadset/releases/latest using an ephemeral session with no cookies) to notify you when a newer version is available — disable anytime in Settings -> Updates -> Check Automatically — and (2) an optional fallback download of Call-on-Phone.shortcut from GitHub Pages if you click Setup Siri Shortcut and the bundled copy inside the app is missing. Separately, this documentation site loads the Inter font from Google Fonts.',
  },
  {
    title: 'Where local data is stored & retention',
    body: 'Contacts & recents cache (plain UTF-8): ~/Library/Caches/PhoneHeadset/ (directory.json, pb.vcf, cch.vcf). Bluetooth pairing link keys: ~/Library/Application Support/PhoneHeadset/bt_keys.tlv. Diagnostic log: ~/Library/Logs/PhoneHeadset.log. Files persist locally until you clear them or uninstall; rely on macOS account permissions and FileVault for encryption at rest.',
  },
  {
    title: 'How to delete your data',
    body: 'Click Settings -> Clear inside the app to delete cached contacts and recents, click the trash icon beside your paired phone to drop the stored Bluetooth link key, or delete the folders listed above manually in Finder or Terminal.',
  },
];

export const UNINSTALL_STEPS = [
  'Disconnect Headset Mode and quit Phone Headset (Settings -> Quit App). Confirm macOS Bluetooth turns back on in System Settings -> Bluetooth.',
  'Open /Applications and move PhoneHeadset.app to the Trash.',
  'On your Android phone, open Settings -> Bluetooth -> PhoneHeadset and tap Forget / Unpair.',
  'Delete local logs and cached files: ~/Library/Logs/PhoneHeadset.log, ~/Library/Caches/PhoneHeadset, and ~/Library/Application Support/PhoneHeadset.',
  'If you added the Siri Shortcut, open the macOS Shortcuts app, right-click "Call on Phone", and choose Delete (and optionally uncheck Shortcuts -> Settings -> Advanced -> Allow Running Scripts if you no longer need it).',
];

export const FAQ_ITEMS = [
  {
    q: 'Do I need to install an Android app, enable ADB, or be on the same Wi-Fi?',
    a: 'No. Phone Headset speaks standard Bluetooth Hands-Free Profile (HFP) and PBAP directly to your Android phone, so no Android companion app, USB/wireless ADB debugging, Wi-Fi connection, or cloud account is required.',
  },
  {
    q: 'Does it work on Intel Macs?',
    a: 'No — Phone Headset depends on Apple Silicon Broadcom PCIe Skywalk channels (AppleConvergedIPCRTIInterface). On Intel Macs, Skywalk channel lookup fails at startup and Headset Mode cannot connect.',
  },
  {
    q: 'Does it work with iPhone?',
    a: 'Phone Headset is built and tested for Android phones. macOS already includes built-in iPhone Cellular Calls via Continuity without pausing Bluetooth. iPhone HFP/PBAP behavior with Phone Headset is not verified.',
  },
  {
    q: 'Will it break my other Bluetooth devices?',
    a: 'It pauses macOS system Bluetooth while Headset Mode is ON, so AirPods, Bluetooth mice, and Bluetooth keyboards disconnect during that session. Turning Headset Mode OFF, quitting the app, or walking away past the configurable away timeout (default 5 min) restores macOS Bluetooth automatically. If the app ever exits unexpectedly, relaunching Phone Headset restores Bluetooth automatically (or you can toggle Bluetooth back on in macOS System Settings -> Bluetooth).',
  },
  {
    q: 'Is Phone Headset notarized by Apple?',
    a: 'No. Release builds are ad-hoc signed and not notarized with a paid Apple Developer account. Verify the published SHA-256 checksum on the DMG, then right-click PhoneHeadset.app -> Open on first launch (or build from source yourself).',
  },
  {
    q: 'Why does the Siri Shortcut need "Allow Running Scripts"?',
    a: 'The optional "Call on Phone" Shortcut invokes /Applications/PhoneHeadset.app/Contents/MacOS/PhoneHeadset --match to look up contacts in your local cache so Siri can ask "Which one?" when multiple names match. Apple Shortcuts requires enabling "Allow Running Scripts" globally to permit shell script actions. If you prefer not to enable that setting, skip the Shortcut and dial from the menu bar instead.',
  },
  {
    q: 'How do I report bugs and which logs should I attach?',
    a: 'Open an issue on GitHub (or use the Compatibility Report template) with your Mac model, macOS version, phone model, and relevant lines from ~/Library/Logs/PhoneHeadset.log (Settings -> View Log). Before posting, remove any personal phone numbers, contact names, or Bluetooth MAC addresses from the log.',
  },
];

export const TROUBLESHOOTING_SECTIONS = [
  {
    id: 'pairing',
    title: 'Pairing failures or timeout',
    steps: [
      'Make sure your Mac is an Apple Silicon Mac and Headset Mode is toggled ON.',
      'After pairing a phone once, Phone Headset stays non-discoverable. To pair a new phone, open Settings -> Pair New (opens a timed 90-second pairing window).',
      'When your phone connects, verify that the 6-digit Numeric Comparison code shown on your Mac matches the code on your Android phone, then confirm on both devices.',
      'If pairing repeatedly fails after a previous attempt, forget "PhoneHeadset" on your Android phone and click the trash icon next to the paired phone in Settings -> Bluetooth Headset, then pair fresh.',
    ],
  },
  {
    id: 'contacts',
    title: 'Contacts or recent calls not syncing',
    steps: [
      'On your Android phone, open Settings -> Bluetooth -> PhoneHeadset (gear icon) and verify that "Contact sharing" / "Phonebook access" is switched ON.',
      'Watch for an Android notification asking to allow PhoneHeadset to access contacts and call history, and tap Allow.',
      'In Phone Headset, open Settings -> Sync Contacts (or Clear saved contacts and sync again).',
      'Check ~/Library/Logs/PhoneHeadset.log for [pbap] entries to see whether the phone accepted the PBAP connection and returned vCard data.',
    ],
  },
  {
    id: 'audio',
    title: 'No call audio or remote caller cannot hear your Mac mic',
    steps: [
      'Check macOS System Settings -> Privacy & Security -> Microphone and confirm Phone Headset is allowed.',
      'Check macOS System Settings -> Sound -> Input & Output to confirm the intended MacBook mic/speakers or wired headset is selected as the default device.',
      'On your Android call screen, verify the audio output is routed to Bluetooth ("PhoneHeadset") rather than Phone earpiece or Speaker.',
      'In ~/Library/Logs/PhoneHeadset.log, check the [sco] stopping summary after a short test call (tx and rx packet counts and mic_peak > 0 indicate whether audio packets flowed in both directions).',
    ],
  },
  {
    id: 'bt-restore',
    title: 'macOS Bluetooth did not turn back on',
    steps: [
      'Normally macOS Bluetooth is restored automatically when you toggle Headset Mode OFF, quit Phone Headset, or step away longer than the configured away timeout (default 5 min).',
      'If the app crashed or was force-killed, phoneheadset-bt exits automatically when stdin closes and relaunching Phone Headset restores your saved Bluetooth state first — or toggle Bluetooth back ON in macOS System Settings -> Bluetooth.',
      'Confirm no leftover phoneheadset-bt helper process is running (Activity Monitor -> search phoneheadset-bt, or run pkill phoneheadset-bt in Terminal).',
    ],
  },
  {
    id: 'logs',
    title: 'How to read and redact ~/Library/Logs/PhoneHeadset.log',
    steps: [
      'Open Settings -> View Log inside the app, or run: tail -n 100 ~/Library/Logs/PhoneHeadset.log in Terminal.',
      'Key prefixes: [skywalk] (channel open), [bt] (HCI pairing/connection), [hfp] (call commands like DIAL/ANSWER/HANGUP), [sco] (audio codec and tx/rx packet stats), [pbap] (contacts & recents byte counts), and [audio] (CoreAudio VoiceProcessingIO status).',
      'Before attaching logs to a public GitHub issue, redact personal phone numbers, contact names, and Bluetooth MAC addresses.',
    ],
  },
];

export const MIT_LICENSE_TEXT = `MIT License

Copyright (c) 2026 Om Shingare (PhoneHeadset contributors)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.`;

export const BTSTACK_LICENSE_TEXT = `Copyright (C) 2009 BlueKitchen GmbH
All rights reserved

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions
are met:

1. Redistributions of source code must retain the above copyright
   notice, this list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright
   notice, this list of conditions and the following disclaimer in the
   documentation and/or other materials provided with the distribution.

3. Neither the name of the copyright holders nor the names of
   contributors may be used to endorse or promote products derived
   from this software without specific prior written permission.

4. Any redistribution, use, or modification is done solely for
   personal benefit and not for any commercial purpose or for
   monetary gain.

THIS SOFTWARE IS PROVIDED BY BLUEKITCHEN GMBH AND CONTRIBUTORS
\`\`AS IS'' AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS
FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL BLUEKITCHEN
GMBH OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT,
INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING,
BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS
OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED
AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF
THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF
SUCH DAMAGE.

Please inquire about commercial licensing options at
contact@bluekitchen-gmbh.com`;
