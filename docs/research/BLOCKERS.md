# Blockers & Open Risks — IPaDex / MacShift

**Last Updated**: 2026-12-08 (M1A)

## Active M1A Blockers (`[B]`)

| ID | Blocker | Impact | Owner Action Required |
| :--- | :--- | :--- | :--- |
| **BLK-001** | **Physical M2 iPad not connected to Mac** (`xcrun devicectl list devices` = `No devices found`) `[V]` | Blocks M1A Task D physical deployment, actual RAM confirmation, `os_proc_available_memory()` measurements, and Standard vs. MemoryEntitled comparison. | Connect the M2 iPad via USB-C, unlock it, tap **Trust** if prompted, verify **Settings → Privacy & Security → Developer Mode** is ON, and confirm visibility in `xcrun devicectl list devices`. |
| **BLK-002** | **macOS Keychain `codesign` GUI authorization pause** `[V]` | Non-interactive CLI `codesign --sign` paused awaiting user confirmation to access the `Apple Development` private key. | Open `experiments/m1a-device-probe/M1ADeviceProbe.xcodeproj` in Xcode (or run signed `xcodebuild`), click **Always Allow** when macOS Keychain prompts for `codesign`, then inspect effective entitlements via `codesign -d --entitlements :-`. |
| **BLK-003** | **`com.apple.developer.kernel.extended-virtual-addressing` unsupported on Personal Development Team** `[V]` | Apple rejects provisioning profiles requesting `extended-virtual-addressing` on free Personal Teams. `increased-memory-limit` **is** supported `[V]`. | No immediate blocker for M1A or M1B (`Henge.personal.entitlements` omits it too). Paid Apple Developer Program membership would be required only if later milestones prove `extended-virtual-addressing` is necessary and compatible with JIT VA placement. |

## Upcoming M1B Prerequisites (Not Blocking M1A)

| ID | Prerequisite | Current State | Resolution (When M1B Is Approved) |
| :--- | :--- | :--- | :--- |
| **PRE-001** | **M1B Build CLI Tools Missing** (`xcodegen`, `meson`, `ninja`, `pkg-config`, `rustup` + `aarch64-apple-ios`) `[V]` | Verified absent on host; Homebrew is present (`/opt/homebrew/bin/brew`). | Approve installation of minimal tools (`brew install xcodegen meson ninja pkg-config` + `rustup` with `aarch64-apple-ios` target) at start of M1B. |
| **PRE-002** | **No iOS Simulator Runtime Disk Image Installed** (`0` runtimes in `simctl`) `[V]` | Simulator SDK builds succeed (`BUILD SUCCEEDED`), but live Simulator boot cannot run without downloading a runtime. | Optional — not required if testing directly on physical M2 iPad. Only download via `xcodebuild -downloadPlatform iOS` if live Simulator UI preview is desired. |
| **PRE-003** | **M1B Execution & JIT Gate** | Policy gate: Henge deployment and experimental JIT activation are deferred until M1A completes and owner approves M1B. | Complete M1A physical telemetry, review results, and approve M1B start. |

## Carried-Forward Platform Risks (`[D]` from M0B — Targeted Verification Later)

1. 64 GiB virtual-address ceiling in certain debugger-assisted JIT address encodings (verify in M1B).
2. Potential conflict between `extended-virtual-addressing` and JIT memory placement (currently moot under Personal Team since `extended-virtual-addressing` is excluded).
3. Private Metal SPI dependencies in Henge (`devices/pvg_metal.m`) — verify behavior on iPadOS 27.2.1 in M1B/M1C.
4. Missing `increased-memory-limit` and external display scene configuration in audited LinPad (`dcde856f`) — address in M1E/M2A.
5. Tight process memory limits on 8 GB iPads (Henge JIT cache up to 1 GB per launch in `JITBootstrap.jitBytes` `[V]` in `ios/README.md`) — measure quantitatively in M1A and M1B.
