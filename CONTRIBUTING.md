# Contributing to Phone Headset

Thanks for your interest in contributing to **Phone Headset**! Bug reports, device compatibility results, documentation improvements, website fixes, and code PRs are all welcome.

## Branching Workflow

- **`main`** — Stable, releasable branch. Releases (`v*` tags) and GitHub Pages deploy from `main`.
- **`dev`** — Active development and integration branch for upcoming changes.
- **Feature / fix branches** — Fork the repo and create a branch off `dev` (or `main` for small doc/hotfix PRs):
  - `feat/<short-name>` — new feature
  - `fix/<short-name>` — bug fix
  - `docs/<short-name>` — README, website copy, or compatibility table updates

Open your Pull Request targeting **`dev`** (for code features/fixes) or **`main`** (for docs/hotfixes). GitHub Actions CI automatically runs the macOS build, website build, and claim linter on every PR.

## Local Development Setup

### Prerequisites
- **macOS app:** Apple Silicon Mac (M1–M4), Xcode Command Line Tools (`xcode-select --install`), and `cmake` (`brew install cmake`).
- **Website (`/web`):** Node.js 20+ and npm.

### Building & Running the macOS App
```bash
git clone https://github.com/igotlinux/PhoneHeadset.git
cd PhoneHeadset
./build.sh --install
open /Applications/PhoneHeadset.app
```
Diagnostic logs are written to `~/Library/Logs/PhoneHeadset.log` (or click **Settings → View Log** in the menu bar).

### Running the Website Locally
```bash
cd web
npm install
npm run dev
```
Before opening a PR that touches `README.md` or `/web`, run the CI claim linter and production build:
```bash
node scripts/check-claims.mjs
cd web && npm run build
```

## Codebase Overview

- `Sources/Core.swift` — App state, Bluetooth helper process lifecycle, PBAP vCard parser, contacts/recents cache, Siri `--match` CLI, and `phoneheadset://` URL scheme.
- `Sources/UI.swift` — SwiftUI menu-bar panel (Contacts, Recents, Keypad, Settings) and floating call HUD.
- `Sources/main.swift` — AppKit entry point, menu bar status item, panel positioning, and CLI dispatch.
- `Sources/BTHelper/` — C Bluetooth helper (`main.c`, `skywalk_transport.c`, `coreaudio_bridge.c`) linking BlueKitchen BTstack for HFP 1.7 + PBAP + CoreAudio `VoiceProcessingIO`.
- `web/` — React 19 + Vite + Motion site (`web/src/data/content.js` and `web/src/data/comparison.json` hold structured copy).
- `scripts/check-claims.mjs` — CI linter preventing unprovable absolute claims from entering docs or site copy.

## Guidelines

1. **Honesty & privacy:** Never commit personal phone numbers, contact names, or Bluetooth MAC addresses in logs, tests, or screenshots.
2. **Keep PRs focused:** One feature or fix per PR makes review and release notes much clearer.
3. **Commit messages:** Use clear, concise summaries (e.g., `Fix keypad press layout jump`, `Add Pixel 9 compatibility row`, `Improve PBAP reconnect handling`) — these appear in automated release changelogs.
4. **Device testing reports:** Even without writing code, submitting a [Compatibility Report](https://github.com/igotlinux/PhoneHeadset/issues/new?template=compatibility-report.md) with your Mac + Android results is a huge contribution.
5. **Licensing:** New code contributed to Phone Headset's own files is licensed under the [MIT License](LICENSE). Remember that prebuilt binaries also link BlueKitchen BTstack (see `LICENSE` for Clause 4 non-commercial terms).

## Code of Conduct

Please review and follow our [Code of Conduct](CODE_OF_CONDUCT.md) in all issues, PRs, and discussions.
