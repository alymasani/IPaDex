# Blockers & Open Risks — IPaDex

**Last Updated**: 2026-12-08 (Post M1A Host Completion + M1B Host Build & Validation)

## Active Physical-Device & Signing Blockers (`[B]`)

| ID | Blocker | Impact | Exact Owner Action Required |
| :--- | :--- | :--- | :--- |
| **BLK-001** | **Physical M2 iPad not connected to Mac** (`xcrun devicectl list devices` = `No devices found`; USB scan shows no iPad) `[V]` | Blocks M1A physical hardware verification, Standard vs. MemoryEntitled controlled memory comparison, and M1B on-device execution of Stages 1–3 (`hello`, `fnd`/`swifty`/`cxx`/`FW.app`, `HelloAppKit.app`) + JIT lifecycle testing. | Connect the M2 iPad via USB-C, unlock it, tap **Trust**, verify **Settings → Privacy & Security → Developer Mode** is ON, and confirm visibility in `xcrun devicectl list devices`. |
| **BLK-002** | **macOS Keychain `codesign` GUI authorization pause** (`TIMEOUT_25S` / `TIMEOUT_35S` during CLI `xcodebuild` signing) `[V]` | Blocks non-interactive CLI Apple-Development signing and final `codesign -d --entitlements -` inspection of Apple-signed `.app` bundles (even though Apple Personal Team provisioning succeeded for all 4 profiles `[V]`). | Open `M1ADeviceProbe.xcodeproj` (and `research/upstream/Henge/ios/Henge.xcodeproj`) in Xcode 27.2, build once for your Personal Team, and click **Always Allow** when macOS Keychain prompts for `codesign`. |
| **BLK-003** | **`com.apple.developer.kernel.extended-virtual-addressing` rejected on Free Personal Team** `[V]` | Apple rejects provisioning profiles requesting `extended-virtual-addressing` on Personal Teams. `increased-memory-limit` **is** provisioned (`[V]`). Lightweight CLI & AppKit apps work without it; Chromium/Electron/V8-heavy apps requiring 60 GB high VA (`henge-ios-jit.c:514-547`) are blocked on Personal Teams. | Acceptable for M1A and M1B Stages 1–4. Paid Apple Developer Program membership would be required only if Chromium/Electron or 1-year / >3-app signing is later prioritized. |

## Verified Runtime Compatibility Limits (`[V]`)

| ID | Limitation | Evidence | Architectural Implication |
| :--- | :--- | :--- | :--- |
| **LIM-001** | **Single Mac App Per Process Launch in Henge `7b557301`** | `henge-tl-app.m:153` enforces `atomic_load(&henge_tl_ran)` gate + main-thread `CFRunLoopGetMain` ownership. | Henge `7b557301` can expose multiple `NSWindow` `CALayer`s for **one** app, but cannot run concurrent independent macOS graphical apps in one iOS process. |
| **LIM-002** | **SwiftUI macOS Apps Hang Under `tlrun`** | `HelloSwiftUI.app` passed natively (`<1s`) but hung until 30s timeout under `tlrun` (`[V]`); `MacApps.swift:46` confirms unsupported. | Restrict M1B–M2B macOS GUI scope to AppKit-backed apps; do not assume SwiftUI or Mac Catalyst app execution. |
| **LIM-003** | **Upstream `tl/Makefile` Linker Bug on `map_names`** | Resolved cleanly via local patch [henge-7b557301-tl-makefile-map-names.patch](../../research/patches/henge-7b557301-tl-makefile-map-names.patch) (`[V]`). | Keep patch applied via `experiments/m1b-henge-prep/build_m1b_mac.sh` until upstream fixes `tl/Makefile`. |

## Resolved Prerequisites

- ~~M1B CLI Build Tools Missing~~ — **RESOLVED (`[V]`)**: Installed `xcodegen 2.49.0`, `meson 1.12.1`, `ninja 1.13.2`, `pkg-config 3.0.11`, `cmake 4.5.1`, `rustc 1.100.1`, `cargo 1.100.1`, and `aarch64-apple-ios` target (`59 GiB` free remaining on `/`).
- **Optional (Non-Blocking)**: `0` iOS Simulator runtime disk images installed (`[V]`); not needed when deploying directly to the physical M2 iPad.
