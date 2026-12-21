---
name: Compatibility Report
about: Share a device test result (Mac model, macOS version, Android phone, wideband audio)
title: 'Device Result: [Mac Model] + [Phone Model]'
labels: compatibility
---

### Hardware & OS
- **Mac model & chip:** (e.g. MacBook Air M2, MacBook Pro M4 14" — Apple Silicon only)
- **macOS version:** (run `sw_vers`)
- **Bluetooth chipset:** (Apple menu -> About This Mac -> System Report -> Bluetooth -> Chipset)
- **Phone model & Android version:** (e.g. Pixel 8 / Android 15, Samsung S24 / Android 15)
- **Phone Headset version:** (e.g. v2.0.2)

### Test Results
- [ ] Connected and paused/restored macOS Bluetooth cleanly
- [ ] 6-digit Numeric Comparison pairing succeeded
- [ ] Heard remote caller on Mac speakers / wired headphones
- [ ] Remote caller heard MacBook mic (or wired headset mic)
- [ ] Wideband audio (mSBC 16 kHz) negotiated? (Yes / No — CVSD 8 kHz / Unknown)
- [ ] Contacts & Recent Calls synced over Bluetooth PBAP
- [ ] Call controls (Answer, Decline, Hang Up, Dial) worked
- [ ] Siri Shortcut ("Call on Phone") worked (if tested)

### Notes & Redacted Log Excerpt
Check `~/Library/Logs/PhoneHeadset.log` (remove personal phone numbers and Bluetooth MAC addresses before pasting):
```
```
