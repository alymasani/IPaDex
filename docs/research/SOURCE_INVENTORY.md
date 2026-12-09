# Source Inventory — IPaDex / MacShift

> **Reconstruction Notice**: Initial entries are derived from the owner-supplied M0B handoff (`[D]`). Any revisions verified directly on this macOS host are explicitly tagged `[V]`.

| Component | Upstream Repository | Audited Revision | License | Role in MacShift | Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **LinPad / DesktopKit** | `https://github.com/fspecii/LinPad` | `dcde856f` `[D]` | GPLv3 `[D]` | Provisional desktop shell (`DesktopKit`, ~51,734 LOC / 195 Swift files) | Planned for M1E/M2A |
| **Henge (Main / Mac Apps)** | `https://github.com/Leviidev/Henge` | `7b557301195f130f900b1b4cd105c9ecf0fbc109` `[V]` | GPL-2.0 (`LICENSE`; Husk parts GPL-2.0-or-later; StikJIT MPL-2.0; idevice MIT; `tcg-apple-jit.h` LGPL-2.1) `[V]` | High-priority targeted ARM64 macOS app execution (`tl/`, `MacApps.swift`) + full macOS emulation | Pinned & inspected in M1A; build in M1B |
| **Henge (Release 0.3)** | `https://github.com/Leviidev/Henge` | `3956a9fe` `[D]` | Verify on M1B checkout `[U]` | Historical release — **does NOT contain `tl/` or `MacApps.swift`** `[D]` | Do not use for Mac Apps testing |
| **Henge PR #219** | `https://github.com/Leviidev/Henge/pull/219` | `272de8d4` `[D]` | Same as Henge | Sequential CLI execution within one launch `[D]` | Evaluate in M1B Stage 5 |
| **Henge PR #229** | `https://github.com/Leviidev/Henge/pull/229` | `730fc998` `[D]` | Same as Henge | Coding terminal / in-process dev toolchain `[D]` | Evaluate post-baseline |
| **Husk** | `https://github.com/Leviidev/Husk` | `29abb512d81bf8cc08babcbe7f7007cb557208ef` (`main` HEAD) `[V]` | GPL-2.0-or-later (per Henge `ios/README.md`) `[V]` | Prebuilt iOS deps (`StikJIT.xcframework`, `libhusk_rppairing.a`, `libslirp`, `glib`, `intl`, `pcre2`) required by Henge `[V]` | Pinned for M1B checkout |
| **crate** | `https://github.com/oneamendez/crate` | `v0.2.0` (`cca0da32`) `[D]` | MPL-2.0 `[D]` | Rust ARM64 Linux VM backend (`include/crate.h`) | Planned for M1D |
| **crate-ios** | `https://github.com/oneamendez/crate-ios` | `v0.2.1` (`c20ac9f1`) `[D]` | MPL-2.0 `[D]` | iOS integration / `Crate.xcframework` | Planned for M1D |
| **StikDebug** | `https://github.com/StikDebug/StikDebug` | Not pinned | Upstream ref | Debugger-assisted JIT activation infrastructure `[D]` | Reference only in M1A |
| **macPad** | `https://github.com/DCMMC/macPad` | Not pinned | Upstream ref | Native macOS userspace reference (jailbreak/old firmware) `[D]` | Reference only |
| **MacStatusBarAndDock** | `https://github.com/BesiktasliSeba/MacStatusBarAndDock` | Not pinned | Upstream ref | Desktop UI reference (SpringBoard injection) `[D]` | Reference only |
| **UTM** | `https://github.com/utmapp/UTM` | Not pinned | Upstream ref | Conventional emulation comparison baseline `[D]` | Reference only |
| **AirExtend (External)** | `/Users/alymasani/Projects/AirExtend` | Independent external project `[V]` | Owner local project | **Outside IPaDex architecture** (independent AirPlay wireless extended-display research; not a dependency or milestone gate per `DR-009`) | Never modify or integrate |

## Verification Notes

- Entries marked `[D]` reflect the prior Windows source audit and will only be promoted to `[V]` when checked out and inspected directly on macOS.
- M1A Task 9 (M1B prep) will inspect Henge commit `7b557301` (shallow/targeted checkout in `research/upstream/`, excluded from Git) to verify `tl/`, `MacApps.swift`, Husk pin, license, and build scripts.
