---
name: Compatibility Report
about: Report how Phone Headset works on your Mac, macOS version, and phone
title: 'Compatibility Report: [Mac Model] + [Phone Model]'
labels: compatibility
---

### Hardware & OS
- **Mac model & chip:** (e.g. MacBook Air M2 / MacBook Pro M3 14")
- **macOS version:** (run `sw_vers`)
- **Bluetooth chipset:** (Apple menu -> About This Mac -> System Report -> Bluetooth -> Chipset)
- **Phone model & OS:** (e.g. Pixel 8 / Samsung S24 / Redmi Note 13, Android 15)

### Checklist
- [ ] Skywalk Bluetooth channels opened cleanly (no crash/error on Connect)
- [ ] 6-digit mutual Bluetooth pairing succeeded
- [ ] Incoming / outgoing call audio heard on Mac speakers
- [ ] Remote caller heard MacBook microphone clearly (no echo / stall)
- [ ] Contacts & Recent Calls synced over Bluetooth PBAP
- [ ] macOS system Bluetooth restored cleanly after disconnecting / quitting

### Log excerpt (optional)
Open **Settings -> View Log** (or `~/Library/Logs/PhoneHeadset.log`) and paste any relevant lines (remove personal phone numbers before posting):
```
```
