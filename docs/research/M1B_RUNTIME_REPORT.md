# M1B Runtime Validation & Architecture Feasibility Report

**Date**: 2026-12-08
**Milestone**: M1B — Henge & Husk Runtime Investigation (**Host Build, Host Tests & Personal Team Provisioning Complete `[V]`; Physical M2 iPad Execution Blocked `[B]` Pending USB Connection & Keychain Authorization**)
**Pinned Revisions**:
- **Henge**: `7b557301195f130f900b1b4cd105c9ecf0fbc109` (GPL-2.0; Husk components GPL-2.0-or-later; StikJIT 1.9.0 MPL-2.0; `idevice` MIT; `tcg-apple-jit.h` LGPL-2.1) `[V]`
- **Husk**: `29abb512d81bf8cc08babcbe7f7007cb557208ef` `[V]`
- **Local Compatibility Patch**: [henge-7b557301-tl-makefile-map-names.patch](../../research/patches/henge-7b557301-tl-makefile-map-names.patch) `[I]` `[V]`

---

## 1. M1B Build & Toolchain Results (`[V]`)

### Installed Host Build Dependencies
| Tool | Verified Version | Purpose |
| :--- | :--- | :--- |
| `xcodegen` | `2.49.0` | Generates `Henge/ios/Henge.xcodeproj` from `ios/project.yml` |
| `meson` | `1.12.1` | Cross-compiles `glib-2.83.0` and `libslirp-v4.9.1` for `ios-arm64` |
| `ninja` | `1.13.2` | Meson build backend |
| `pkg-config` (`pkgconf`) | `3.0.11` | Isolated sysroot pkg-config lookup during Husk iOS builds |
| `cmake` | `4.5.1` | Builds `third_party/libzip` inside `Henge/tools/build_ios_restore.sh` |
| `rustc` / `cargo` (`rustup`) | `1.100.1` (`aarch64-apple-ios` target) | Builds `libhusk_rppairing.a` (107 crates, `45.52s`) |

### Build Pipeline Outcomes (`[V]`)
| Artifact | Command / Stage | Outcome |
| :--- | :--- | :--- |
| Minimal Husk iOS sysroot | `scripts/build_ios.sh libffi glib libslirp` | **PASS** — built `libffi.a`, `libglib-2.0.a`, `libintl.a`, `libpcre2-8.a`, `libslirp.a` for `iPhoneOS27.2.sdk` (`arm64`) |
| Husk on-device pairing lib | `scripts/build_rppairing_ios.sh` | **PASS** — built `libhusk_rppairing.a` (`aarch64-apple-ios`, release) |
| Henge restore stack | `zsh tools/build_ios_restore.sh` | **PASS** — built `build/ios/libhengerestore.a` (`2.95 MB`) |
| Henge iOS engine & TL lib | `make ios-lib build/henge-agent.gz build/tl-samples.dmg` | **PASS** — built `libhengevm.a`, `libhengetl.a` (15 AppKit shim `.m` files = `11,551` LOC + `tl_loader.c` `3,196` LOC), `henge-agent.gz`, `tl-samples.dmg` |
| XcodeGen project | `(cd ios && xcodegen generate)` | **PASS** — generated `Henge.xcodeproj` |
| Personal-entitlement iOS app | `HENGE_ENTITLEMENTS=Henge/Henge.personal.entitlements zsh ios/scripts/package_ipa.sh` | **BUILD SUCCEEDED** (`1m3s`, `17 MB` `Henge.app` / `9.2 MB` `.ipa`; verified `arm64` Mach-O for both `Henge` and `HengeJITHelper.appex`, `StikJIT.framework` embedded, no Boot ROM bundled) |
| Ad-hoc embedded entitlements | `codesign -d --entitlements - Payload/Henge.app` | **PASS** — `get-task-allow = true`, `com.apple.developer.kernel.increased-memory-limit = true` only |
| Personal Team provisioning | `xcodebuild ... DEVELOPMENT_TEAM=<REDACTED> HENGE_BUNDLE_IDENTIFIER=com.macshift.m1b.henge HENGE_ENTITLEMENTS=Henge/Henge.personal.entitlements -allowProvisioningUpdates` | **PROVISIONING SUCCEEDED** for **both** `com.macshift.m1b.henge` (`get-task-allow` + `increased-memory-limit`, TTL 7d) and `com.macshift.m1b.henge.JITHelper` (`get-task-allow`, TTL 7d); final `codesign --sign` paused on Keychain GUI prompt (`BLK-002`) |

### Upstream Build Issue Diagnosed at Root Cause (`[V]`)
- **Failure**: `make -C tl test` failed linking `tl/build/map_names` with `Undefined symbols for architecture arm64: "_tl_cf_main_bundle"`.
- **Root Cause**: Upstream commit `074b852` added a call to `_tl_cf_main_bundle` (implemented in `tl/loader/tl_bundle.m`) inside `tl/loader/tl_loader.c`, but `tl/Makefile` line 94 listed loader sources explicitly without `loader/tl_bundle.m` instead of reusing `$(LOADER)`.
- **Fix**: Reproducible 2-line patch in [henge-7b557301-tl-makefile-map-names.patch](../../research/patches/henge-7b557301-tl-makefile-map-names.patch). No speculative workarounds were added.

---

## 2. M1B Test Ladder Results & Runtime Compatibility Matrix

> **Provenance Distinction**: Host macOS (`arm64-apple-macosx27.2.0`) loader/shim results below are directly measured (`[V]`). Physical M2 iPadOS (`27.2.1 / 24B156`) runtime results remain `[B]` until the iPad is connected over USB (`BLK-001`) and Keychain `codesign` is authorized (`BLK-002`).

### Host-Side Execution Benchmarks (`[V]`, `/usr/bin/time -l`)

| Stage | Binary / Workload | Native macOS Time / Peak Footprint | Henge `tlrun` Time / Peak Footprint | Delta & Status |
| :--- | :--- | :--- | :--- | :--- |
| **Pre-check** | `tl/build/map_names` (iOS dylib path mapper) | N/A | **PASS** (`ok map_names`) | `[V]` After patch |
| **Stage 1** | `tl/build/hello` (ARM64 C, fixup chains) | `0.01s` / `1.11 MiB` | `0.02s` / `1.86 MiB` (`0` missing syms) | **PASS** (`+0.75 MiB`) `[V]` |
| **Stage 1** | `tl/build/hello-opcodes` (legacy bind opcodes) | `0.00s` / `1.14 MiB` | `0.01s` / `1.84 MiB` (`0` missing syms) | **PASS** (`+0.70 MiB`) `[V]` |
| **Stage 2** | `tl/build/fnd` (ObjC Foundation) | `0.02s` / `2.06 MiB` | `0.02s` / `2.23 MiB` (`0` missing syms) | **PASS** (`+0.17 MiB`) `[V]` |
| **Stage 2** | `tl/build/fnd-opcodes` (Foundation, legacy opcodes) | `0.02s` / `2.03 MiB` | `0.02s` / `2.19 MiB` (`0` missing syms) | **PASS** (`+0.16 MiB`) `[V]` |
| **Stage 2** | `tl/build/swifty` (Swift stdlib) | `0.01s` / `1.86 MiB` | `0.04s` / `2.05 MiB` (`0` missing syms) | **PASS** (`+0.19 MiB`) `[V]` |
| **Stage 2** | `tl/build/cxx` (C++17 / `libc++`) | `0.03s` / `1.16 MiB` | `0.06s` / `1.88 MiB` (`0` missing syms) | **PASS** (`+0.72 MiB`) `[V]` |
| **Stage 2** | `tl/build/FW.app` (`@rpath/libtlfw.dylib` bundle) | `0.02s` / `1.66 MiB` | `0.01s` / `2.02 MiB` (`0` missing syms) | **PASS** (`+0.36 MiB`) `[V]` |
| **Stage 3 (real AppKit)** | `HelloAppKit.app` via `tlrun` (host macOS AppKit) | — | **PASS**: `window "Hello AppKit" visible 1, label "Tapped 2 times"` | `[V]` Proves Mach-O loader on Cocoa app |
| **Stage 3 (toy shim)** | `HelloAppKit.app` via `tlrun-mini` (**zero real AppKit loaded**) | — | **PASS**: `0.08s` / `6.48 MiB` peak footprint (`16.7 MiB` max RSS) | `[V]` Verified `real AppKit was never loaded` |
| **Stage 3 (full iOS shim)** | `HelloAppKit.app` via `tlios` (**full 11,551-LOC `tl/shim/appkit/`**) | — | **PASS**: `0.02s` / `1.08 MiB` peak footprint (`12.6 MiB` max RSS), linked at `0x7000000000`, `PASS HelloAppKit`, clean termination | `[V]` Proves iOS AppKit shim executes `HelloAppKit.app` |
| **Stage 3 (SwiftUI check)** | `HelloSwiftUI.app` via `tlrun` | **PASS** natively (`<1s`) | **FAIL (hang / 30s timeout, exit 124)** | `[V]` Confirms SwiftUI app hosting is **not supported** in `7b557301` |
| **Stages 1–6 on M2 iPad** | On-device execution (TXM JIT + iPadOS 27.2.1) | — | *Blocked pending USB connection & Keychain signing* | `[B]` (`BLK-001`, `BLK-002`) |

### Henge / Husk Runtime Compatibility Matrix (`7b557301` + `29abb512`)

| Capability / Framework | Host Status | iPadOS Status | Notes & Evidence |
| :--- | :--- | :--- | :--- |
| ARM64 Mach-O loading (chained fixups & opcodes) | `[V]` PASS | `[B]` Pending iPad | `tl_loader.c` (`3,196` LOC), `0` missing symbols on all 7 CLI/bundle samples |
| C (`libSystem`), C++17 (`libc++`), ObjC `Foundation`, `Swift` stdlib | `[V]` PASS | `[B]` Pending iPad | Verified via `hello`, `cxx`, `fnd`, `swifty` |
| Bundle `@rpath` private frameworks & `CFBundleGetMainBundle` | `[V]` PASS | `[B]` Pending iPad | Verified via `FW.app` + `tl_bundle.m` |
| Minimal AppKit (`NSApplication`, `NSWindow`, controls, QuartzCore layers) | `[V]` PASS (`tlios`) | `[B]` Pending iPad | `tl/shim/appkit/` (`11,551` LOC across 15 `.m` files); interactive rendering on iPadOS unverified until device run |
| SwiftUI macOS apps | `[V]` **FAIL** | `[D]` Unsupported | Hangs under `tlrun` on macOS; `MacApps.swift:46` marks `"Not yet: a SwiftUI app"` |
| Mac Catalyst apps | `[P]` Untested | `[D]` Unsupported | `MacApps.swift:49` marks `"Not yet: a Mac Catalyst app"` |
| Intel `x86_64` binaries | `[D]` Unsupported | `[D]` Unsupported | ARM64 Mach-O only (`MacApps.swift:55`) |
| Chromium / Electron / CEF | `[P]` Untested | `[B]` Likely blocked on Personal Team | Requires `--jitless --disable-gpu` (`henge-tl-app.m:128-133`) AND 60 GB high VA reservation (`henge-ios-jit.c:514-547`) which requires `extended-virtual-addressing` (rejected on Personal Teams `[V]`) |
| Multiple concurrent independent Mac apps | `[V]` **Unsupported** | `[V]` **Unsupported** | Hard-coded single-app-per-launch gate (`henge-tl-app.m:153`) + main-thread runloop ownership |

---

## 3. Resource, JIT & Isolation Architecture Investigation (`[V]` Source + Host Measurements)

### 3.1 What `JITBootstrap.jitBytes` (~1 GB Default, 1.5 GB Max) Actually Allocates (`[V]`)
Direct inspection of `research/upstream/Henge/ios/Henge/Native/henge-ios-jit.c` (lines 465–486):
- **Virtual Reservation, NOT Eager Physical RAM**: At startup, Henge reserves a 1.5 GB zero-fill BSS array in `__DATA` (`static uint8_t g_jit_reserve[HENGE_JIT_HOLD_BYTES + (16u << 10)]`) located below `0x7000000000` (because iOS hangs if JIT-generated code executes above `0x7000000000`).
- Because this BSS block is zero-fill and untouched, it consumes **virtual address space only (zero committed physical pages)** until written.
- Right before the debugger allocates executable RX JIT memory, `henge_ios_jit_release_low_hold()` calls `vm_deallocate()` on `g_jit_reserve`, allowing the debugger's first-fit allocation to land cleanly in the low-VA hole.
- **Physical RAM impact**: Committed physical footprint (`phys_footprint`) scales with the **actual bytes of guest Mach-O code copied/written into the JIT region**, not the full 1 GB reservation. However, `henge-tl-app.m:158` enforces a minimum `400 MiB` JIT region size (and `1400 MiB` for branded Chrome).

### 3.2 High Virtual Address Hold (`0x7000000000–0x8000000000`) & Personal Team Impact (`[V]`)
Direct inspection of `henge-ios-jit.c` (lines 514–557):
- `henge_ios_hold_high()` attempts to reserve 60 GB (`40 GB + 16 GB + 4 GB`) above `0x7000000000` for Chromium's PartitionAlloc / Oilpan / V8 huge aligned pools.
- That high range is only available when `com.apple.developer.kernel.extended-virtual-addressing` is granted.
- **Impact under Free Personal Team**: Because Apple rejects `extended-virtual-addressing` on Personal Teams (`[V]`), `henge_ios_hold_high()` returns `host.high_rooms = 0`. Lightweight CLI and native AppKit apps **do not need** 60 GB VA pools and can run under `Henge.personal.entitlements`; Chromium/Electron/V8-heavy apps are structurally constrained without a paid Apple Developer Program certificate (and even with one, carry M0B Risk #2 VA/JIT interaction).

### 3.3 Process, Threading & Window Ownership Model (`[V]`)
Direct inspection of `henge-tl-app.m` and `MacScreen.swift`:
- **Single App Per Process Launch**: `henge-tl-app.m:153` explicitly rejects a second launch: `"One Mac app per launch: quit Henge (swipe it away) and open it again."` Loader state (`g_exe`, `g_app`, `g_presenter`) and `NSApplication` runloop state are process-global singletons.
- **Child Helpers via Namespaces (`TL_MAX_NS = 64`)**: `tl_loader.c:78` provides up to 64 namespaces (`g_ns_main`, `g_procs`, `g_ns_zones`) under `processes_as_threads = 1` so **one** root app (e.g., an app spawning a CLI helper) can run child Mach-Os as threads within the same iOS process. This does **not** isolate independent AppKit GUI applications or multiple `NSApplication` main runloops.
- **Graphical Surface & Input Ownership (`MacScreen.swift:282-311`)**:
  - Henge's AppKit shim creates a real **`CALayer`** per visible `NSWindow`, exposed via `henge_tl_app_window_count()`, `henge_tl_app_window_layer(i)`, `henge_tl_app_window_frame(i, &x, &y, &w, &h)`, and `henge_tl_app_on_change(cb)`.
  - `MacScreenView` (`UIViewRepresentable`) attaches each window's `CALayer` into a holder `CALayer` on its `stage` layer and routes touch/mouse/keyboard events via `henge_tl_app_mouse(...)` and keyboard helpers.
  - Guest `main()` executes on **`CFRunLoopGetMain()`** via a `CFRunLoopTimer` (`henge-tl-app.m:275-283`) so UIKit/SwiftUI main-queue blocks still interleave without deadlocking.

---

## 4. Architecture Feasibility Assessment (Evidence-Based)

### 4.1 Application Execution
- **Feasible today (host-verified `[V]`, pending on-device confirmation `[B]`)**: Single ARM64 macOS CLI executables (C, C++17, Foundation, Swift, `@rpath` dylibs) and minimal AppKit applications using the 11.5k-LOC `tl/shim/appkit/` shim.
- **Not feasible today (`[V]` / `[D]`)**: SwiftUI macOS apps (hang under `tlrun`), Mac Catalyst apps, Intel `x86_64` binaries, arbitrary complex macOS apps depending on unshimmed AppKit/private frameworks, and Chromium/Electron under Free Personal Team signing.

### 4.2 Window Management
- **What IPaDex CAN control (`[V]` source architecture)**: For a **single active** AppKit app hosted via Henge's `tl/shim/appkit/`, IPaDex's Window Manager **can** obtain each `NSWindow`'s `CALayer`, compose it inside custom IPaDex desktop window chrome, move/resize/stack multiple windows belonging to that app, and route pointer/keyboard events to specific window surfaces.
- **Fundamental limitation (`[V]`)**: Henge `7b557301` **cannot** host multiple independent graphical macOS applications concurrently in one iOS process, nor cleanly unload and launch a second AppKit app without restarting the iOS process (and iPadOS prohibits spawning separate child app processes). Achieving a genuine multi-app desktop therefore requires either:
  1. Significant upstream/runtime isolation work in the Mach-O loader + AppKit shim (per-app Objective-C/AppKit instance isolation + clean teardown + shared main runloop multiplexing — high complexity `[H]`), **or**
  2. Combining single-session/VM-backed backends (`crate` Linux VM for multi-window Linux desktop apps via Wayland/X11 + Henge Mac Apps or full macOS VM as a dedicated mutually exclusive session) behind IPaDex's replaceable backend interface!

### 4.3 Resource Management (8 GB Target)
- **Verified host baseline (`[V]`)**: Loader overhead for CLI apps is `<1 MiB` (`+0.16` to `+0.75 MiB`), and `HelloAppKit.app` via `tlios` uses `1.08 MiB` peak footprint (`12.6 MiB` max RSS) on macOS.
- **Projected iPadOS budget (`[H]`, pending physical M1A/M1B measurement `[B]`)**: Because the 1 GB JIT region is demand-paged virtual reservation, lightweight CLI and native AppKit workloads should fit comfortably on an 8 GB M2 iPad **especially** with `com.apple.developer.kernel.increased-memory-limit` (which IS provisioned on Free Personal Teams `[V]`). Heavy browser/Electron or full-VM workloads remain tight on 8 GB and must remain strictly mutually exclusive.

### 4.4 Deployment & Personal Team Constraints
- **Works on Free Personal Team (`[V]`)**: Automatic provisioning succeeded for `M1ADeviceProbe`, `M1ADeviceProbeMemoryEntitled` (`increased-memory-limit`), `com.macshift.m1b.henge` (`get-task-allow` + `increased-memory-limit`), and `com.macshift.m1b.henge.JITHelper` (`get-task-allow`).
- **Practical Free Personal Team limits (`[V]` / `[D]`)**:
  - 7-day provisioning expiry (must re-sign weekly).
  - Apple enforces a 3-installed-app / 10-App-ID weekly quota (note: `Henge` + `HengeJITHelper.appex` consume 2 App IDs).
  - `extended-virtual-addressing` is blocked (would require paid Apple Developer Program membership, which also extends profiles to 1 year and removes the 3-app cap).
- **JIT & Offline Operation (`[D]` upstream, `[B]` on-device verification)**: On iPadOS 27.2.1 (TXM), executable JIT pages require debugger attachment on every cold app launch. Henge bundles `HengeJITHelper.appex` + `libhusk_rppairing.a` to enable local on-device StikJIT attachment without a Mac after initial pairing setup, but post-disconnect reliability, background/foreground survival, and restart activation **must** be verified directly on the physical M2 iPad.

### 4.5 Native Display Support (Independent of AirExtend)
- IPaDex's **Native Display and Platform Layer** relies strictly on public iPadOS SDK APIs (zero AirExtend dependency per `DR-009`):
  - **Built-in iPad display**: Primary `UIWindowScene` (`UIScreen` / `UIWindowScene.screen`), supporting native touch, Apple Pencil, hardware keyboard, and pointer/trackpad (`UIHoverGestureRecognizer`, `UIPointerInteraction`, `GameController` mouse lock where full-screen).
  - **Wired external displays**: Public iPadOS Stage Manager interactive `UIWindowScene` over USB-C / DisplayPort / HDMI (where iPadOS exposes full pointer/keyboard traversal), plus iPadOS 27+ public `ExternalNonInteractiveAccessory` (verified in Henge `7b557301` `ios/README.md`) for non-interactive video-out surfaces where the iPad scene retains input ownership.
  - **Display lifecycle**: `UIScene` connection/disconnection delegate callbacks and `UIWindowScene.Geometry` updates handle resolution, scale, and orientation changes automatically for any display iPadOS exposes (wired or future system-exposed wireless).
  - **Verified restriction**: Public iPadOS SDKs do **not** give third-party apps unrestricted control over system-level external display workspaces or other native iPadOS apps' windows; IPaDex manages only its own scenes and surfaces.

---

## 5. Recommended Next Milestone & Measurable Acceptance Criteria

**Next Milestone**: **M1A/M1B Physical-Device Validation Closure** (before M1C/M1D or any desktop shell code)

Measurable acceptance criteria once the owner connects the M2 iPad and authorizes Keychain `codesign`:
1. `xcrun devicectl list devices` detects the M2 iPad and actual `hw.machine`, `kern.osversion`, `physicalMemory`, CPU count, display refresh rate, and storage are logged in `M1A_DEVICE_REPORT.md` (`[V]`).
2. `codesign -d --entitlements -` confirms valid Apple-Development signatures and effective entitlements (`get-task-allow`, `increased-memory-limit`) on `M1ADeviceProbe.app`, `M1ADeviceProbeMemory.app`, and `Henge.app` (`[V]`).
3. Both M1A probe variants complete the foreground/background telemetry protocol AND controlled page-touched memory allocation experiment on the physical iPad, quantifying the practical headroom gain of `increased-memory-limit` (`[V]`).
4. `Henge.app` (`com.macshift.m1b.henge`) installs, initializes JIT on iPadOS 27.2.1 (measuring Mac-connected vs. standalone `HengeJITHelper` attach and background/foreground behavior), and executes M1B Stages 1 (`hello`), 2 (`fnd`/`swifty`/`cxx`/`FW.app`), and 3 (`HelloAppKit.app`) with measured startup latency, `phys_footprint`, `os_proc_available_memory()`, thermal state, and visual/input verification (`[V]`).
