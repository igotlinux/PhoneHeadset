# Security Policy

## Scope & Current Status

Phone Headset is an experimental, open-source macOS application maintained by an independent developer. It has **not** undergone an independent third-party security audit.

Key security properties and limitations:
- **Bluetooth pairing:** Uses Bluetooth Secure Simple Pairing (SSP) with 6-digit Numeric Comparison (`SSP_IO_CAPABILITY_DISPLAY_YES_NO`). Both the Mac and the Android phone display a 6-digit code that must be confirmed by the user. Legacy PIN pairing is rejected.
- **Discoverability:** Once paired to a phone, the Mac stays non-discoverable unless the user explicitly opens a timed pairing window (**Pair New**).
- **Signing:** Release builds are ad-hoc signed and **not** notarized by Apple. Verify downloads against the published `checksums.txt` SHA-256 hashes before running.
- **macOS internals:** Headset Mode opens undocumented macOS Skywalk (`os_channel`) interfaces on Apple Silicon Macs while system Bluetooth is paused.
- **Local storage:** Pairing link keys are stored in `~/Library/Application Support/PhoneHeadset/bt_keys.tlv`, cached contacts and recent calls in `~/Library/Caches/PhoneHeadset/`, and diagnostic logs in `~/Library/Logs/PhoneHeadset.log`.

## Reporting a Vulnerability

Please **do not** open a public GitHub issue for security vulnerabilities.

Instead, report security issues privately using **GitHub Private Vulnerability Reporting**:
- Open the repository's **Security -> Advisories -> Report a vulnerability** page at `https://github.com/igotlinux/PhoneHeadset/security/advisories/new`.

Please include:
- A clear description of the issue and potential impact
- Steps to reproduce (Mac model, macOS version, phone model, and Phone Headset version)
- Any redacted log excerpts (remove personal phone numbers and Bluetooth addresses)

## Response Expectations

Phone Headset is maintained by an independent developer on a best-effort basis with no guaranteed SLA. Private reports are typically acknowledged within 7 days.
