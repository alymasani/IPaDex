# M1A Device, Host Environment & AirExtend Boundary Report

**Milestone**: M1A (Physical-Device Capability Verification — **Partially Complete**, physical iPad deployment blocked pending USB connection)
**Date**: 2026-12-08
**Provenance**: `[V]` verified directly in this macOS session; `[D]` supplied by prior Windows handoff or AirExtend docs; `[B]` blocked; `[U]` unknown.

---

## 1. Verified macOS Development Host Environment (`[V]`)

| Component | Verified Value | Status |
| :--- | :--- | :--- |
| **macOS** | `macOS 27.2.1` (build `26B131`) | `[V]` Matches handoff |
| **Architecture** | `arm64-apple-macosx27.2.0` (Apple Silicon) | `[V]` |
| **Xcode** | `Xcode 27.2` (build `27B52`) | `[V]` Matches handoff |
| **Developer Directory** | `/Applications/Xcode.app/Contents/Developer` | `[V]` |
| **Swift** | `Apple Swift version 6.4.2` (`swift-driver 1.168.6`, `swiftlang-6.4.2.1.9`, `clang-2100.4.1.1`) | `[V]` Matches handoff |
| **Installed SDKs** | `iphoneos27.2`, `iphonesimulator27.2`, `macosx27.2`, `driverkit27.2`, `appletvos27.2`, `xros27.2`, `watchos27.2` | `[V]` Matches handoff |
| **Simulator Runtimes** | **0 disk images installed** (`xcrun simctl runtime list` = `0 (0.0G)`); `iphonesimulator27.2` SDK builds succeed without a downloaded runtime | `[V]` |
| **XcodeGen** | `2.49.0` (installed via Homebrew for M1B) | `[V]` |
| **M1B Build Tools** | `xcodegen 2.49.0`, `meson 1.12.1`, `ninja 1.13.2`, `pkg-config 3.0.11`, `cmake 4.5.1`, `rustc 1.100.1`, `cargo 1.100.1`, Rust target `aarch64-apple-ios` | `[V]` Installed & verified |
| **Apple Signing Identity** | 1 valid `Apple Development` identity present in login keychain (redacted) | `[V]` |
| **Connected Physical iPad** | **None detected** (`xcrun devicectl list devices`: `No devices found`; `xcrun xctrace list devices`: Mac host only; USB scan: no iPad) | `[B]` |
| **Mac Free Disk Space** | `59 GiB` available on `/` (`228 GiB` total) after M1B toolchain & Henge/Husk builds | `[V]` |

---

## 2. Target Hardware Specifications & Memory Measurements

### Supplied Handoff Baseline (`[D]` — Pending Physical Confirmation)
- Device: iPad Pro 11-inch (4th generation, `iPad14,3` / `iPad14,4`, Apple M2) `[D]`
- Storage: 512 GB `[D]`
- Unified Memory: 8 GB (pending physical confirmation) `[D]`
- OS: iPadOS 27.2.1 (build `24B156`), non-jailbroken `[D]`

### Actual Physical-Device Telemetry (`[B]` — Pending Physical Connection & Launch)

| Metric | Standard Build (`Debug`) | MemoryEntitled Build (`DebugMemoryEntitled`) | Status |
| :--- | :--- | :--- | :--- |
| Hardware Model (`hw.machine`) | *Pending device run* | *Pending device run* | `[B]` |
| OS Version & Build (`kern.osversion`) | *Pending device run* | *Pending device run* | `[B]` |
| Physical RAM (`ProcessInfo.physicalMemory`) | *Pending device run* | *Pending device run* | `[B]` |
| Logical / Active CPU Count | *Pending device run* | *Pending device run* | `[B]` |
| Screen Resolution & Scale | *Pending device run* | *Pending device run* | `[B]` |
| Max Display Refresh Rate | *Pending device run* | *Pending device run* | `[B]` |
| Storage (Total / Important Avail / Std Avail) | *Pending device run* | *Pending device run* | `[B]` |
| Process Physical Footprint (`phys_footprint`) | *Pending device run* | *Pending device run* | `[B]` |
| `os_proc_available_memory()` | *Pending device run* | *Pending device run* | `[B]` |
| Thermal State / Battery / App State | *Pending device run* | *Pending device run* | `[B]` |

> **Memory Semantics Discipline**: `physicalMemory` reports total device RAM; `task_vm_info.phys_footprint` reports current process physical memory footprint; `os_proc_available_memory()` reports a live, system-pressure-dependent estimate of remaining process headroom and is **not** an immutable Jetsam ceiling.

---

## 3. M1A Probe Build, Controlled Memory Experiment & Host Test Results (`[V]`)

Executed via `experiments/m1a-device-probe/run_m1a_mac.sh` on 2026-12-08:

| Check | Command / Target | Result |
| :--- | :--- | :--- |
| **Host Unit Tests** | `M1ADeviceProbeHostTests` (`platform=macOS`) | **PASS — 9/9 tests, 0 failures, 0 warnings (`0.054s`)** `[V]` |
| **iOS Simulator (Standard)** | `M1ADeviceProbe` (`Debug`, `iphonesimulator27.2`) | **BUILD SUCCEEDED (0 errors, 0 warnings)** `[V]` |
| **iOS Simulator (MemoryEntitled)** | `M1ADeviceProbeMemoryEntitled` (`DebugMemoryEntitled`, `iphonesimulator27.2`) | **BUILD SUCCEEDED (0 errors, 0 warnings)** `[V]` |
| **iOS Device Unsigned Compile** | `M1ADeviceProbe` (`Debug`, `iphoneos27.2`, `CODE_SIGNING_ALLOWED=NO`) | **BUILD SUCCEEDED (0 errors, 0 warnings)** `[V]` |

### Controlled Memory Allocation Experiment Methodology (`[I]` / `[V]` host unit-tested; `[B]` physical iPad run)
Implemented in isolated module [MemoryAllocationExperiment.swift](../../experiments/m1a-device-probe/MemoryAllocationExperiment.swift) (separated from passive telemetry in `DeviceTelemetry.swift`):
- Allocates incremental configurable chunks (default `64 MiB` step, configurable `32`/`64`/`128 MiB`; configurable safe cap `512`–`4096 MiB`; configurable `minimumAvailableHeadroomMiB` floor `256`–`1024 MiB`).
- Writes a deterministic byte to every OS page (`getpagesize()` stride) so kernel accounting reflects committed physical memory (`task_vm_info.phys_footprint`) rather than lazy virtual address reservations (`task_vm_info.virtual_size`).
- Monitors `UIApplication.didReceiveMemoryWarningNotification`, `DispatchSource.makeMemoryPressureSource([.warning, .critical])`, `ProcessInfo.thermalState`, `os_proc_available_memory()`, and explicit user cancellation; releases all buffers via `defer` immediately upon stop.
- **Limitation**: `maxObservedSafeAllocationBytes` measures the highest page-touched allocation completed before hitting a configured cap, safety floor, or warning. It is **not** an exact OS Jetsam termination ceiling.

Verified unit test coverage (`M1ADeviceProbeTests.swift` — 9/9 PASS `[V]`):
1. `testByteUnitConversions` — exact MiB/GiB conversion math.
2. `testMemorySemanticsDistinguishPhysicalFootprintAndAvailable` — verifies physical RAM, virtual size, `phys_footprint`, and `os_proc_available_memory()` separation + non-Jetsam-ceiling semantics note.
3. `testBatteryClampingAndUnknownHandling` — handles negative/unknown battery readings safely.
4. `testCaptureProducesValidHostTelemetryAndSanitizedJSON` — live host capture, Codable JSON round-trip, and assertion that sensitive keys (`udid`, `serialNumber`, `appleId`, `deviceName`, `teamIdentifier`, `pairing`) are absent.
5. `testSanitizedFileExportWritesReadableJSON` — atomic export to disk and read-back validation.
6. `testControlledMemoryExperimentReachesCapTouchesPagesAndReleases` — validates page-touched 16 MiB stepped allocation, cleanup, Codable JSON export, disclaimer, and sanitization.
7. `testControlledMemoryExperimentStopsAtHeadroomSafetyFloor` — verifies immediate stop before breaching minimum headroom floor.
8. `testControlledMemoryExperimentHonorsExplicitCancellation` — verifies mid-run cancel stops and releases cleanly.
9. `testControlledMemoryExperimentStopsOnMemoryWarning` — verifies immediate stop and release on memory warning signal.

---

## 4. Native Display Layer Boundary & AirExtend Separation (`DR-009`)

### Architectural Correction — AirExtend Independence
`/Users/alymasani/Projects/AirExtend` is a completely independent research project focused solely on enabling wireless extended displays through AirPlay on iPadOS (`[V]`). AirExtend is **not** IPaDex's display engine, rendering backend, window manager, dependency, or milestone prerequisite. IPaDex must not import, link against, modify, or depend on AirExtend. If AirExtend or iPadOS eventually provides system-level wireless extended displays, IPaDex consumes them automatically through standard public iPadOS display and scene interfaces.

### Provisional `DisplayOutputProvider` Interface Boundary (Public iPadOS APIs Only)

IPaDex's **Native Display and Platform Layer** independently handles display enumeration, connection/disconnection lifecycle, resolution/orientation updates, workspace placement, and pointer/keyboard routing across displays exposed by iPadOS (without assuming unrestricted control over system-level external workspaces):

```swift
public enum NativeDisplayKind: String, Sendable {
    /// Built-in iPad display (primary UIWindowScene).
    case builtIn

    /// Interactive external display exposed by iPadOS (e.g., USB-C / DisplayPort / HDMI
    /// under Stage Manager, or any additional interactive display iPadOS exposes).
    case systemInteractiveExternal

    /// Non-interactive external presentation surface exposed via public iPadOS APIs
    /// (e.g., SwiftUI ExternalNonInteractiveAccessory on iPadOS 27+ or non-interactive
    /// UIWindowScene; app renders pixels while the primary iPad scene owns input).
    case appPresentationExternal
}

public struct DisplaySurfaceDescriptor: Equatable, Sendable {
    public let id: String
    public let kind: NativeDisplayKind
    public let logicalWidthPoints: Double
    public let logicalHeightPoints: Double
    public let nativePixelWidth: Int
    public let nativePixelHeight: Int
    public let scale: Double
    public let maxRefreshRateHz: Int
    public let supportsDirectPointerInput: Bool
}

public protocol DisplayOutputProvider: AnyObject {
    var connectedDisplays: [DisplaySurfaceDescriptor] { get }
    var primaryDisplay: DisplaySurfaceDescriptor? { get }
    func attachRenderSurface(_ layer: AnyObject, to displayID: String) throws
    func detachRenderSurface(from displayID: String)
}
```

#### Scope & Verification Guardrails
- Built-in display and public external display scenes (`UIWindowScene`, `ExternalNonInteractiveAccessory` on iPadOS 27+) must be verified directly against iPadOS runtime behavior before building production multi-display workspace management.
- Do not assume iPadOS grants third-party apps unrestricted control over system-level external display workspaces or other apps' windows.
