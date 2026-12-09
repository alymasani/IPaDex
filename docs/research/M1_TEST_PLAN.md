# M1 Test Plan — M1A Physical Telemetry & M1B Henge Mac Apps Source-Build Reproduction

**Last Updated**: 2026-12-08
**Status**: M1A host probe + controlled memory experiment built & tested (9/9 PASS `[V]`); M1B toolchain installed, Henge `7b557301` + Husk `29abb512` built & host-tested (`[V]`); physical M2 iPad runs for M1A & M1B blocked pending USB device connection & Keychain `codesign` authorization (`[B]`). See `docs/research/M1B_RUNTIME_REPORT.md` for full M1B results.

---

## Part 1 — M1A Physical iPad Verification Protocol (Remaining M1A Gate)

### 1.1 Pre-Flight Setup
1. Connect the M2 iPad Pro via USB-C and unlock it; tap **Trust This Computer** if prompted.
2. Confirm **Settings → Privacy & Security → Developer Mode** is enabled on the iPad.
3. Verify visibility on the Mac:
   ```bash
   xcrun devicectl list devices
   ```
4. Open `experiments/m1a-device-probe/M1ADeviceProbe.xcodeproj` in Xcode 27.2, select your Personal Development Team under **Signing & Capabilities** for target `M1ADeviceProbe`, and click **Always Allow** if macOS Keychain prompts for `codesign`.

### 1.2 Standard vs. MemoryEntitled Measurements
1. **Run 1 — Standard Debug (`M1ADeviceProbe` scheme, `Standard.entitlements`)**:
   - Build and deploy to the M2 iPad.
   - Verify effective signed entitlements on Mac:
     ```bash
     codesign -d --entitlements :- \
       experiments/m1a-device-probe/DerivedData/Build/Products/Debug-iphoneos/M1ADeviceProbe.app
     ```
   - Launch on iPad, wait 5 seconds in foreground, tap **Refresh**, then tap **Save JSON to Documents** (and export/share or pull via `devicectl`).
   - Background the app for 10 seconds, return to foreground, tap **Refresh**, and save a second JSON snapshot to observe foreground/background recovery.
2. **Run 2 — MemoryEntitled Debug (`M1ADeviceProbeMemoryEntitled` scheme, `MemoryEntitled.entitlements` with `com.apple.developer.kernel.increased-memory-limit`)**:
   - Repeat the exact signed build, `codesign` inspection, launch, foreground capture, and background/foreground recovery capture.
   - Compare `os_proc_available_memory()` and `phys_footprint` between Run 1 (`Standard`) and Run 2 (`MemoryEntitled`).
   - **Safety Rule**: Do **not** intentionally allocate memory to exhaustion or induce Jetsam termination.
3. Record verified hardware specs (`hw.machine`, `kern.osversion`, exact physical RAM, CPU count, display resolution/refresh rate, storage) and memory headroom in `docs/research/M1A_DEVICE_REPORT.md` (sanitized; do not commit raw exports).

---

## Part 2 — M1B Pinned Source-Build Plan: Henge Mac Apps (`tl/`)

### 2.1 Verified Upstream Pins & Confirmations (`[V]`)

| Item | Verified Value | Provenance |
| :--- | :--- | :--- |
| **Henge Repository** | `https://github.com/Leviidev/Henge.git` | `[V]` |
| **Pinned Henge Commit** | `7b557301195f130f900b1b4cd105c9ecf0fbc109` (`origin/main` as of 2026-12-08) | `[V]` |
| **Release 0.3 Warning** | Release `0.3` (`3956a9fe`) does **not** contain `tl/` or `MacApps.swift` — **do not use** | `[D]` |
| **Mac Apps Sources Confirmed** | `tl/loader/tl_loader.c`, `tl/Makefile`, `ios/Henge/MacApps.swift`, `ios/Henge/Native/henge-tl-app.m` all present in `7b557301` | `[V]` |
| **Git Submodules** | **None** (`.gitmodules` absent in `7b557301`) | `[V]` |
| **Husk Dependency Repo** | `https://github.com/Leviidev/Husk.git` (sibling checkout referenced via `HUSK` and `IOS_DEPS=$HUSK/build/ios-arm64/sysroot`) | `[V]` |
| **Pinned Husk Commit** | `29abb512d81bf8cc08babcbe7f7007cb557208ef` (`refs/heads/main` as of 2026-12-08) | `[V]` |
| **Primary License** | **GPL-2.0** (`LICENSE`; Husk code noted as `GPL-2.0-or-later` in `ios/README.md`) | `[V]` |
| **Bundled Dependency Licenses** | `StikJIT` 1.9.0 (**MPL-2.0**), `idevice` (**MIT**), `tcg-apple-jit.h` (**LGPL-2.1**), `rppairing` crates (`LICENSES-rppairing-crates.txt`) | `[V]` |
| **macOS IPSW Requirement** | **NOT required for M1B** — do NOT download a macOS IPSW (`tl/` loads standalone ARM64 Mach-O binaries & `.app` bundles without booting macOS) | `[V]` |

### 2.2 Installed External Build Dependencies & Disk Budget (`[V]`)

All required M1B build tools were installed and verified on 2026-12-08:
- `xcodegen` `2.49.0` (Homebrew)
- `meson` `1.12.1` (Homebrew)
- `ninja` `1.13.2` (Homebrew)
- `pkg-config` / `pkgconf` `3.0.11` (Homebrew)
- `cmake` `4.5.1` (Homebrew — verified required by `Henge/tools/build_ios_restore.sh` to build `third_party/libzip` `[V]`)
- `rustc` `1.100.1` & `cargo` `1.100.1` via `rustup` with target `aarch64-apple-ios` installed `[V]`
- **Measured Disk Footprint (`[V]`)**: ~3 GiB total for all tools, pinned Henge + Husk checkouts, minimal Husk iOS static libraries (`libffi`, `glib`, `libslirp`, `libhusk_rppairing.a` — skipping QEMU/pixman/libucontext), Henge iOS engine (`libhengevm.a`, `libhengetl.a`, `libhengerestore.a`), and `Henge.app` (`17 MB` app bundle / `9.2 MB` `.ipa`), leaving `59 GiB` free on `/`.

### 2.3 Reproducible M1B Build Driver & Required Minimal Compatibility Patch (`[V]`)

- **Reproducible script**: `experiments/m1b-henge-prep/build_m1b_mac.sh`
- **Documented minimal upstream patch**: `research/patches/henge-7b557301-tl-makefile-map-names.patch`
  - **Root cause (`[V]`)**: Upstream Henge commit `074b852` added `_tl_cf_main_bundle` (defined in `tl/loader/tl_bundle.m`) to `tl/loader/tl_loader.c`, while `tl/Makefile`'s `build/map_names` rule manually listed loader files without `loader/tl_bundle.m` instead of using `$(LOADER)`. Applying the 2-line patch resolves the linker error cleanly and allows all `8/8` `make -C tl test` cases to pass.

All checkouts stay inside git-ignored `research/upstream/`:

```bash
# 1. Complete pinned Henge checkout (7b557301195f130f900b1b4cd105c9ecf0fbc109)
git -C research/upstream/Henge checkout 7b557301195f130f900b1b4cd105c9ecf0fbc109

# 2. Shallow pinned Husk checkout (29abb512d81bf8cc08babcbe7f7007cb557208ef)
mkdir -p research/upstream/Husk
git -C research/upstream/Husk init
git -C research/upstream/Husk remote add origin https://github.com/Leviidev/Husk.git
git -C research/upstream/Husk fetch --depth=1 origin 29abb512d81bf8cc08babcbe7f7007cb557208ef
git -C research/upstream/Husk checkout FETCH_HEAD

# 3. Inspect Husk scripts before executing them!
#    Verify: scripts/fetch_sources.sh, scripts/build_ios.sh, scripts/build_rppairing_ios.sh
export HUSK="$(pwd)/research/upstream/Husk"
export IOS_DEPS="$HUSK/build/ios-arm64/sysroot"

# 4. Build only the minimal Husk iOS libraries required by Henge (NOT full Android/QEMU!)
(cd "$HUSK" && bash scripts/fetch_sources.sh)
(cd "$HUSK" && bash scripts/build_ios.sh libffi glib libslirp)
(cd "$HUSK" && bash scripts/build_rppairing_ios.sh)

# 5. Copy prebuilt pieces into Henge/ios/deps
(cd research/upstream/Henge && zsh ios/scripts/fetch_deps.sh)

# 6. Run Mac-side tl/ unit & loader sanity checks first (fast, zero iPad risk)
(cd research/upstream/Henge && make -C tl test)

# 7. Build Henge iOS engine & restore stack, generate Xcode project
(cd research/upstream/Henge && zsh tools/build_ios_restore.sh && make ios-lib build/henge-agent.gz build/tl-samples.dmg)
(cd research/upstream/Henge/ios && xcodegen generate)

# 8. Build & sign for owner's Personal Development Team using Henge.personal.entitlements
#    Note: Henge.personal.entitlements requests ONLY get-task-allow + increased-memory-limit.
#    Also override HENGE_BUNDLE_IDENTIFIER to a unique personal ID (e.g. com.macshift.m1b.henge)
#    because Personal Teams require unique bundle IDs across both Henge and HengeJITHelper.
xcodebuild build \
  -project research/upstream/Henge/ios/Henge.xcodeproj \
  -scheme Henge \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath research/upstream/Henge/ios/build/DerivedData \
  DEVELOPMENT_TEAM="<OWNER_TEAM_ID>" \
  HENGE_BUNDLE_IDENTIFIER="com.macshift.m1b.henge" \
  HENGE_ENTITLEMENTS="Henge/Henge.personal.entitlements" \
  -allowProvisioningUpdates
```

### 2.4 Signing, Bundle ID & JIT Prerequisites (`[V]` from `ios/README.md` & `ios/project.yml`)
- **Signing**: Must pass `HENGE_ENTITLEMENTS=Henge/Henge.personal.entitlements` (build setting override on `xcodebuild` command line) AND a unique `HENGE_BUNDLE_IDENTIFIER` (automatically scopes both main app and `HengeJITHelper.appex` extension under `<id>.JITHelper`).
- **JIT Prerequisites (iPadOS 27.2.1 / TXM)**: On iOS/iPadOS 26+, only an attached debugger can grant executable JIT pages. Henge supports either Xcode debugger attach during development, StikDebug, or its built-in `HengeJITHelper.appex` (with on-device pairing on iOS 27). Note: `JITBootstrap.jitBytes` claims **1 GB** per launch by default (`ios/README.md`) — inspect and bound this carefully on 8 GB hardware before running heavy workloads!
- **No Boot ROM Bundling**: `ios/scripts/package_ipa.sh` verifies no Apple Boot ROM is bundled (and M1B Mac Apps does not need full-VM boot ROM or macOS IPSW).

---

## Part 3 — M1B Six-Stage Test Ladder & Required Telemetry

Every stage starts from a clean app launch (mutually exclusive session; no concurrent Linux VM) and records all seven mandatory metrics:

1. **Startup time** (launch-to-first-output / launch-to-first-frame, ms)
2. **Process physical memory** (`phys_footprint` steady-state & peak, MiB)
3. **Available process memory** (`os_proc_available_memory()` before launch, steady-state, and minimum observed, MiB)
4. **CPU usage** (where measurable via Xcode Instruments / Energy & CPU gauges)
5. **Thermal behavior** (`ProcessInfo.thermalState` transitions over 2–5 min run)
6. **Stability** (crashes, Jetsam kills, unimplemented dyld/ObjC stubs, background/foreground recovery)
7. **Functional correctness** (stdout/exit code match vs. native macOS host or expected UI/input behavior)

| Stage | Workload | Test Artifact (Small / Owner-Built / Repo Sample) | Pass Gate |
| :--- | :--- | :--- | :--- |
| **Stage 1** | **Minimal ARM64 CLI executable** | Henge's `tl/build/hello` (tiny C binary, `-target arm64-apple-macos13`) | Runs to exit 0; stdout matches native macOS run; memory baseline recorded. |
| **Stage 2** | **Dynamically linked CLI executable** | Henge's `tl/build/fnd` (Foundation ObjC), `tl/build/cxx` (C++17), `tl/build/swifty` (Swift), `tl/build/FW.app` (`@rpath` dylib) | Dyld binding, `@rpath` resolution, and Foundation/C++/Swift runtime calls match native output. |
| **Stage 3** | **Minimal AppKit application** | Henge's `tl/build/HelloAppKit.app` (small owner-compiled AppKit window app) | Renders window frame through Henge's `tl/shim/appkit/` without crashing; startup & steady-state memory bounded within 8 GB headroom. |
| **Stage 4** | **Window presentation, keyboard & mouse input** | Minimal interactive AppKit test app (text field, buttons, menus, mouse drag/scroll, hardware keyboard) | Pointer tracking, clicks, scroll, menus, and hardware keyboard events work reliably; verify foreground/background recovery. |
| **Stage 5** | **Sequential execution / application lifecycle** | Multiple sequential CLI/app invocations (and evaluate Henge PR `#219` `272de8d4` if single-launch exit blocks reuse) | Clean teardown, memory reclamation (no unbounded leak across launches), or documented single-launch lifecycle limit. |
| **Stage 6** | **Representative supported desktop application** | Small, documented upstream-verified open-source AppKit/Qt/SDL2 app (e.g., lightweight text editor or utility already exercised in Henge commits such as SDL2/Qt small test — **do not assume VS Code or Xcode**) | Usable interactive session ≥ 5 minutes without Jetsam termination or critical thermal throttling; document exact compatibility gaps. |

### 8 GB Hardware Resource Guardrails for M1B
- Verify and log reserved virtual memory vs. committed physical footprint (`phys_footprint`) separately.
- Check `JITBootstrap.jitBytes` allocation size on 8 GB hardware before Stage 3+.
- Enforce bounded frame presentation (drop stale frames rather than queuing).
- Test background → foreground transition at Stage 3 and Stage 6 and record whether JIT/app state survives or requires restart.
