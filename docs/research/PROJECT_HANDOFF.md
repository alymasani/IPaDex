# Project Handoff — IPaDex / MacShift (macOS Recovery)

> **Provenance**: Preserved verbatim in substance from the owner-supplied recovery handoff on 2026-12-08. Original Windows M0A, M0B, and Windows-authored M1A probe files were not transferred to GitHub and are **not** assumed recovered. Prior audit findings below are `[D]` (supplied handoff evidence) unless independently re-verified and marked `[V]` in macOS reports.

## 1. Background & Recovery Context

- Previous work completed on Windows: M0A external research, M0B source-level verification, and Windows-executable portions of M1A (`[D]`).
- Repository was not transferred to GitHub; development resumes in the new macOS workspace `/Users/alymasani/Projects/IPaDex` (`[V]`).
- Checked `/Users/alymasani/Projects`: no pre-existing `MacShift` folder exists; sibling `AirExtend` project exists and must remain unmodified (`[V]`).

## 2. Project Vision

MacShift is a personal-use, Samsung DeX-inspired local desktop environment for iPadOS aiming for a genuine MacBook-like computing experience without a remote Mac or cloud host:

- Persistent macOS-style menu bar and Dock.
- Freely movable, resizable, overlapping, snappable, and tilable application windows.
- Mission Control and virtual desktops.
- Finder-style local filesystem management.
- Native keyboard, mouse, and trackpad interaction.
- Actual macOS application execution where possible (macOS-first, not macOS-dependent).
- Linux desktop applications as a legitimate alternative backend.
- Local software development tools.
- Wired and eventually wireless external display extension.

## 3. Target Hardware & Host Expectations (Handoff Baseline)

- **Target iPad** (`[D]`, pending physical verification): iPad Pro 11-inch (4th gen), Apple M2, 512 GB storage, 8 GB unified memory (pending physical confirmation), iPadOS 27.2.1 (build 24B156), non-jailbroken, personal-use sideloading acceptable.
- **Expected macOS host** (now verified in `M1A_DEVICE_REPORT.md`): macOS 27.2.1 (26B131), Xcode 27.2 (27B52), Swift 6.4.2, iOS & Simulator SDK 27.2.

## 4. Supplied Prior Milestone Findings (`[D]`)

### M0A — External Research
- Surveyed full-system macOS emulation, ARM64-to-ARM64 DBT, Linux syscall translation, native iPadOS window management, desktop app forwarding, virtualized graphics, and firmware/entitlement constraints (`[D]`).
- Proposed a Linux-first architecture (`crate` + optional `Henge`), which the **owner rejected** (`[D]`).

### M0B — Source-Level Audit (Windows / Neon)
- **LinPad / DesktopKit** (`https://github.com/fspecii/LinPad`, commit `dcde856f`): ~51,734 lines across 195 Swift files; main external dependency `swift-perception`; `LinuxHost` / `LinuxGraphicsHost` in `API/API.swift`; ~925-line iSH-specific `Linux/LinuxGUIBridge.swift`; `LinuxSurfaceView.swift` handles `CGImage`/`CALayer` and input forwarding. GPLv3 compliance accepted for personal use (`[D]`).
- **Henge full-system macOS** (`https://github.com/Leviidev/Henge`, main `7b557301`, release `0.3` `3956a9fe`): ARM64-to-ARM64 DBT, software MMU, Metal-backed virtual GPU, guest helper, filesystem/clipboard, external display, debugger-assisted JIT. Limitations: no HV.framework on target, emulation overhead, memory pressure, private Metal SPIs (`devices/pvg_metal.m`), firmware fragility (`[D]`).
- **Henge Mac Apps (`tl/`) — HIGH PRIORITY**: Experimental targeted ARM64 Mach-O execution without full macOS guest boot (`tl/loader/tl_loader.c`, `tl/shim/appkit/` ~11,551 lines, `henge-tl-app.m`, `MacApps.swift`). Uses `processes_as_threads`, `TL_MAX_NS=64`, one program/AppKit app per launch in audited revision, upfront JIT cache ~400 MB–1.5 GB, incomplete SwiftUI/Catalyst, Chromium/Electron/CEF need JS JIT + GPU disabled (`[D]`).
  - PR `#219` (`272de8d4`): sequential CLI execution within one launch (`[D]`).
  - PR `#229` (`730fc998`): coding terminal and in-process dev toolchain execution (`[D]`).
  - **Critical build finding**: Release `0.3` (`3956a9fe`) does **not** contain `tl/` or `MacApps.swift`; source build from `>= 7b557301` (with `Husk` and XcodeGen) is required (`[D]`).
- **crate / crate-ios** (`https://github.com/oneamendez/crate` `v0.2.0` `cca0da32`; `crate-ios` `v0.2.1` `c20ac9f1`): MPL-2.0 Rust ARM64 VM engine + DBT, real Linux kernel, `include/crate.h` + `Crate.xcframework`, VirtIO block/console/input/net/GPU, `libslirp`, VirGL/VirGL2/Venus. Missing: `virtio-vsock`, `virtio-fs`, `9p`, `CAPSET_CROSS_DOMAIN`, native SPM. TCP port forwarding (`crate_config_add_port_forward`) and VirtIO console are candidate initial transports (`[D]`).
- **Other references**: `DCMMC/macPad` (jailbreak/old firmware), `BesiktasliSeba/MacStatusBarAndDock` (SpringBoard injection), `Leviidev/Husk` (JIT/execution dependency), `StikDebug/StikDebug` (JIT/debugger infra), `utmapp/UTM` (baseline) (`[D]`).

## 5. Previously Identified Platform Risks (`[D]`)

1. 64 GiB virtual-address ceiling in certain debugger-assisted JIT address encodings.
2. Potential interaction between `extended-virtual-addressing` and JIT memory placement.
3. Private Metal SPI dependencies in Henge (`devices/pvg_metal.m`).
4. Missing `increased-memory-limit` and `extended-virtual-addressing` entitlements in audited LinPad configuration.
5. Missing external display scene configuration in LinPad.
6. Significant process memory limits on 8 GB iPads.

## 6. Architectural Ownership Boundaries & 8 GB Resource Strategy

IPaDex separates four conceptual layers (implemented incrementally only after runtime feasibility is demonstrated):

1. **IPaDex Desktop Shell**: desktop interface, dock/launcher, task switching, workspaces, app discovery, settings, file browsing.
2. **IPaDex Window Manager**: manages only application surfaces IPaDex can legitimately control (placement, resizing, focus/stacking, snapping, input routing, composition, display-aware workspaces) — never assuming arbitrary native iPadOS app window control.
3. **Application Execution Backend**: Henge and Husk evaluated as experimental execution technologies (ARM64 Mach-O loading, dylib/framework resolution, AppKit shims, graphical surface integration, lifecycle isolation) behind replaceable, narrowly scoped runtime interfaces; Linux (`crate`) remains an alternative backend if macOS compatibility is insufficient.
4. **Native Display and Platform Layer**: public iPadOS display/scene APIs, native rendering, input, memory, storage, lifecycle, and independent support for the built-in display, wired external monitors, and any additional displays exposed by iPadOS.

> **AirExtend Correction (`DR-009`)**: `/Users/alymasani/Projects/AirExtend` is an independent research project solely targeting AirPlay wireless extended displays on iPadOS. It is **not** IPaDex's display engine, rendering backend, window manager, dependency, or milestone prerequisite. IPaDex must work completely independently of AirExtend and simply consume compatible displays exposed by iPadOS.

8 GB Resource Strategy:
- Mutually exclusive execution sessions initially (no concurrent macOS + Linux backends in one process).
- Bounded JIT caches, bounded frame queues (drop stale frames), explicit physical vs. virtual memory accounting, and background/foreground recovery tests.

## 7. Roadmap & Current Resume Point (Updated 2026-12-08)

- **M0A**: External research (completed on Windows `[D]`)
- **M0B**: Source-level audit (completed on Windows `[D]`)
- **M1A**: Physical-device capability verification & controlled memory experiment — **Host complete `[V]`** (9/9 unit tests PASS, `Standard` + `MemoryEntitled` iOS builds SUCCEEDED, Personal Team provisioning verified for `increased-memory-limit`, `extended-virtual-addressing` confirmed rejected on Personal Team); **physical iPad run blocked on `BLK-001` (USB) & `BLK-002` (Keychain)** `[B]`
- **M1B**: Henge/Husk Mac Apps build & runtime reproduction — **Host build, host tests & Personal Team provisioning complete `[V]`** (pinned Henge `7b557301` + Husk `29abb512`, 8/8 `make -C tl test` PASS with minimal `tl/Makefile` patch, `HelloAppKit.app` PASS on full `tlios` iOS AppKit shim, `HelloSwiftUI.app` confirmed hanging under `tlrun`, `Henge.app` 17 MB / `9.2 MB` IPA built for `iPhoneOS27.2.sdk`, Personal Team provisioning verified for both `com.macshift.m1b.henge` and `com.macshift.m1b.henge.JITHelper`); **physical iPad execution of Stages 1–6 blocked on `BLK-001` & `BLK-002`** `[B]`. See `docs/research/M1B_RUNTIME_REPORT.md`.
- **M1C**: Henge full macOS reproduction `[P]`
- **M1D**: `crate` Linux reproduction `[P]`
- **M1E**: LinPad and DesktopKit evaluation `[P]`
- **M2A**: DesktopKit extraction and adaptation `[P]`
- **M2B**: Backend/window integration experiments `[P]`
- **M3**: Architecture selection `[P]`
- **M4**: Integrated IPaDex MVP `[P]`
- **Later**: Broader application compatibility and performance optimization (AirExtend remains an independent external project; if iPadOS exposes system-level wireless displays, IPaDex consumes them through standard iPadOS display APIs)

### Exact Next-Agent Resume Checklist (Do Not Repeat Completed Host Work)
1. Verify `xcrun devicectl list devices` shows the M2 iPad and Keychain `codesign` is unlocked/authorized.
2. Deploy & run `M1ADeviceProbe` and `M1ADeviceProbeMemoryEntitled` (passive foreground/background telemetry + controlled page-touched memory experiment); run `codesign -d --entitlements -` on both `.app` bundles; record verified hardware specs and headroom delta in `M1A_DEVICE_REPORT.md` and `M1A_SIGNING_REPORT.md`.
3. Deploy `research/upstream/Henge/ios/Henge.xcodeproj` (`HENGE_BUNDLE_IDENTIFIER=com.macshift.m1b.henge`, `HENGE_ENTITLEMENTS=Henge/Henge.personal.entitlements`), inspect `codesign -d --entitlements -`, verify TXM JIT attach (`Xcode` vs `HengeJITHelper` standalone), and execute M1B Stages 1–3 (`hello`, `fnd`/`swifty`/`cxx`/`FW.app`, `HelloAppKit.app`) on the physical M2 iPad.
