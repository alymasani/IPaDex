import Darwin
import Dispatch
import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// Bounded, controlled physical memory allocation experiment for M1A.
///
/// Responsibility & Boundaries:
/// - Isolated from ordinary passive telemetry capture in `DeviceTelemetry.swift`.
/// - Incrementally allocates buffers and touches every OS page so physical footprint
///   (`task_vm_info.phys_footprint`) reflects committed physical pages rather than
///   lazy virtual reservations.
/// - Immediately halts and releases all memory upon reaching the configured cap,
///   headroom floor, memory warning/pressure event, critical thermal state, or user cancel.
/// - Never attempts to exhaust system RAM or trigger Jetsam.
public struct MemoryAllocationConfig: Codable, Equatable, Sendable {
    public let stepSizeMiB: Int
    public let maxTotalAllocationMiB: Int
    /// Safety floor: stop before allocating another step if os_proc_available_memory()
    /// falls below this threshold.
    public let minimumAvailableHeadroomMiB: Int
    /// Delay between steps in milliseconds to let OS accounting and pressure callbacks settle.
    public let stepDelayMilliseconds: UInt64

    public init(
        stepSizeMiB: Int = 64,
        maxTotalAllocationMiB: Int = 1024,
        minimumAvailableHeadroomMiB: Int = 512,
        stepDelayMilliseconds: UInt64 = 150
    ) {
        self.stepSizeMiB = max(1, stepSizeMiB)
        self.maxTotalAllocationMiB = max(self.stepSizeMiB, maxTotalAllocationMiB)
        self.minimumAvailableHeadroomMiB = max(64, minimumAvailableHeadroomMiB)
        self.stepDelayMilliseconds = stepDelayMilliseconds
    }

    public var stepSizeBytes: Int { stepSizeMiB * 1_048_576 }
    public var maxTotalAllocationBytes: UInt64 { UInt64(maxTotalAllocationMiB) * 1_048_576 }
    public var minimumAvailableHeadroomBytes: UInt64 { UInt64(minimumAvailableHeadroomMiB) * 1_048_576 }
}

public enum MemoryExperimentStopReason: String, Codable, Equatable, Sendable {
    case reachedConfiguredCap = "reached_configured_cap"
    case reachedHeadroomSafetyFloor = "reached_headroom_safety_floor"
    case memoryWarningReceived = "memory_warning_received"
    case memoryPressureEvent = "memory_pressure_event"
    case criticalThermalState = "critical_thermal_state"
    case allocationFailed = "allocation_failed"
    case cancelledByUser = "cancelled_by_user"
}

public struct MemoryExperimentStepSample: Codable, Equatable, Sendable {
    public let stepIndex: Int
    public let requestedCumulativeBytes: UInt64
    public let requestedCumulativeMiB: Double
    public let allocationDurationMilliseconds: Double
    public let processFootprintBytes: UInt64?
    public let processFootprintMiB: Double?
    public let processVirtualSizeBytes: UInt64?
    public let availableProcessMemoryBytes: UInt64?
    public let availableProcessMemoryMiB: Double?
    public let thermalState: String
    public let memoryWarningObserved: Bool
    public let memoryPressureLevel: String
}

public struct MemoryExperimentReport: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let timestampISO8601: String
    public let buildProfile: String
    public let hardwareModelIdentifier: String
    public let osBuild: String?
    public let config: MemoryAllocationConfig
    public let physicalDeviceRAMBytes: UInt64
    public let physicalDeviceRAMGiB: Double
    public let baselineFootprintBytes: UInt64?
    public let baselineVirtualSizeBytes: UInt64?
    public let baselineAvailableMemoryBytes: UInt64?
    public let maxObservedSafeAllocationBytes: UInt64
    public let maxObservedSafeAllocationMiB: Double
    public let peakObservedFootprintBytes: UInt64?
    public let peakObservedFootprintMiB: Double?
    public let minObservedAvailableMemoryBytes: UInt64?
    public let minObservedAvailableMemoryMiB: Double?
    public let postReleaseFootprintBytes: UInt64?
    public let postReleaseAvailableMemoryBytes: UInt64?
    public let stopReason: MemoryExperimentStopReason
    public let steps: [MemoryExperimentStepSample]
    public let methodologyDisclaimer: String

    public func toSanitizedJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public func toSanitizedJSONString() throws -> String {
        String(decoding: try toSanitizedJSONData(), as: UTF8.self)
    }
}

/// Deterministic environment probe hooks so unit tests can verify safety stops without
/// risking host memory exhaustion.
public struct MemoryExperimentHooks: Sendable {
    public var readTaskVM: @Sendable () -> DeviceTelemetryCollector.TaskVMMetrics?
    public var readAvailableMemory: @Sendable () -> UInt64?
    public var readThermalState: @Sendable () -> String

    public init(
        readTaskVM: @escaping @Sendable () -> DeviceTelemetryCollector.TaskVMMetrics? = {
            DeviceTelemetryCollector.readProcessTaskVMMetrics()
        },
        readAvailableMemory: @escaping @Sendable () -> UInt64? = {
            DeviceTelemetryCollector.readAvailableProcessMemoryBytes()
        },
        readThermalState: @escaping @Sendable () -> String = {
            DeviceTelemetryCollector.formatThermalState(ProcessInfo.processInfo.thermalState)
        }
    ) {
        self.readTaskVM = readTaskVM
        self.readAvailableMemory = readAvailableMemory
        self.readThermalState = readThermalState
    }
}

/// Holds raw page-touched buffers for the active experiment and guarantees deterministic release.
private final class ControlledBufferPool {
    private var chunks: [(UnsafeMutableRawPointer, Int)] = []

    var chunkCount: Int { chunks.count }

    /// Allocates `byteCount` bytes and writes a deterministic byte to every OS page so
    /// the kernel backs the allocation with physical pages.
    func allocateAndTouch(byteCount: Int) -> Bool {
        guard byteCount > 0 else { return false }
        guard let ptr = malloc(byteCount) else { return false }
        let stride = max(Int(getpagesize()), 4096)
        let bytes = ptr.assumingMemoryBound(to: UInt8.self)
        var offset = 0
        let tag = UInt8((chunks.count + 1) & 0xFF)
        while offset < byteCount {
            bytes[offset] = tag
            offset += stride
        }
        bytes[byteCount - 1] = tag
        chunks.append((ptr, byteCount))
        return true
    }

    func releaseAll() {
        for (ptr, _) in chunks {
            free(ptr)
        }
        chunks.removeAll(keepingCapacity: false)
    }

    deinit {
        releaseAll()
    }
}

/// Runs a bounded, cancellable memory allocation experiment and guarantees all memory is freed.
public final class ControlledMemoryExperimentRunner: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false
    private var warningObserved = false
    private var pressureObserved = false
    private var pressureLabel = "normal"

    public init() {}

    public func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }

    /// Exposed for deterministic unit tests and UIKit memory-warning observers.
    public func notifyMemoryWarning() {
        lock.lock()
        warningObserved = true
        lock.unlock()
    }

    public func notifyMemoryPressure(level: String) {
        lock.lock()
        pressureObserved = true
        pressureLabel = level
        lock.unlock()
    }

    private func resetState() {
        lock.lock()
        cancelled = false
        warningObserved = false
        pressureObserved = false
        pressureLabel = "normal"
        lock.unlock()
    }

    private func currentFlags() -> (cancelled: Bool, warning: Bool, pressure: Bool, pressureLabel: String) {
        lock.lock()
        defer { lock.unlock() }
        return (cancelled, warningObserved, pressureObserved, pressureLabel)
    }

    public func run(
        config: MemoryAllocationConfig,
        hooks: MemoryExperimentHooks = MemoryExperimentHooks(),
        onStep: ((MemoryExperimentStepSample) -> Void)? = nil
    ) -> MemoryExperimentReport {
        resetState()
        let pool = ControlledBufferPool()

        // Observe kernel memory pressure notifications while the experiment runs.
        let pressureQueue = DispatchQueue(label: "com.macshift.m1a.mempressure")
        let pressureSource = DispatchSource.makeMemoryPressureSource(
            eventMask: [.warning, .critical],
            queue: pressureQueue
        )
        pressureSource.setEventHandler { [weak self] in
            let event = pressureSource.data
            let label = event.contains(.critical) ? "critical" : "warning"
            self?.notifyMemoryPressure(level: label)
        }
        pressureSource.resume()

        #if canImport(UIKit)
        let warningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: nil
        ) { [weak self] _ in
            self?.notifyMemoryWarning()
        }
        #endif

        defer {
            pool.releaseAll()
            pressureSource.cancel()
            #if canImport(UIKit)
            NotificationCenter.default.removeObserver(warningObserver)
            #endif
        }

        let baselineVM = hooks.readTaskVM()
        let baselineAvailable = hooks.readAvailableMemory()

        var steps: [MemoryExperimentStepSample] = []
        var cumulativeBytes: UInt64 = 0
        var peakFootprint = baselineVM?.physFootprint
        var minAvailable = baselineAvailable
        var stopReason: MemoryExperimentStopReason = .reachedConfiguredCap

        let maxSteps = max(1, Int(config.maxTotalAllocationBytes / UInt64(config.stepSizeBytes)))

        for stepIndex in 1...maxSteps {
            let flagsBefore = currentFlags()
            if flagsBefore.cancelled {
                stopReason = .cancelledByUser
                break
            }
            if flagsBefore.warning {
                stopReason = .memoryWarningReceived
                break
            }
            if flagsBefore.pressure {
                stopReason = .memoryPressureEvent
                break
            }
            if hooks.readThermalState() == "critical" {
                stopReason = .criticalThermalState
                break
            }
            if let avail = hooks.readAvailableMemory() {
                if avail <= config.minimumAvailableHeadroomBytes || avail < UInt64(config.stepSizeBytes) + config.minimumAvailableHeadroomBytes {
                    stopReason = .reachedHeadroomSafetyFloor
                    break
                }
            }

            let startNanos = DispatchTime.now().uptimeNanoseconds
            let allocated = pool.allocateAndTouch(byteCount: config.stepSizeBytes)
            let elapsedMs = Double(DispatchTime.now().uptimeNanoseconds - startNanos) / 1_000_000.0

            guard allocated else {
                stopReason = .allocationFailed
                break
            }

            cumulativeBytes += UInt64(config.stepSizeBytes)

            if config.stepDelayMilliseconds > 0 {
                usleep(useconds_t(min(config.stepDelayMilliseconds, 2_000) * 1_000))
            }

            let vmAfter = hooks.readTaskVM()
            let availAfter = hooks.readAvailableMemory()
            let thermalAfter = hooks.readThermalState()
            let flagsAfter = currentFlags()

            if let fp = vmAfter?.physFootprint {
                peakFootprint = max(peakFootprint ?? fp, fp)
            }
            if let av = availAfter {
                minAvailable = min(minAvailable ?? av, av)
            }

            let sample = MemoryExperimentStepSample(
                stepIndex: stepIndex,
                requestedCumulativeBytes: cumulativeBytes,
                requestedCumulativeMiB: ByteUnits.toMiB(cumulativeBytes),
                allocationDurationMilliseconds: (elapsedMs * 100.0).rounded() / 100.0,
                processFootprintBytes: vmAfter?.physFootprint,
                processFootprintMiB: vmAfter.map { ByteUnits.toMiB($0.physFootprint) },
                processVirtualSizeBytes: vmAfter?.virtualSize,
                availableProcessMemoryBytes: availAfter,
                availableProcessMemoryMiB: availAfter.map(ByteUnits.toMiB),
                thermalState: thermalAfter,
                memoryWarningObserved: flagsAfter.warning,
                memoryPressureLevel: flagsAfter.pressureLabel
            )
            steps.append(sample)
            onStep?(sample)

            if flagsAfter.cancelled {
                stopReason = .cancelledByUser
                break
            }
            if flagsAfter.warning {
                stopReason = .memoryWarningReceived
                break
            }
            if flagsAfter.pressure {
                stopReason = .memoryPressureEvent
                break
            }
            if thermalAfter == "critical" {
                stopReason = .criticalThermalState
                break
            }
            if let av = availAfter, av <= config.minimumAvailableHeadroomBytes {
                stopReason = .reachedHeadroomSafetyFloor
                break
            }
        }

        // Release all allocations explicitly before measuring post-release footprint.
        pool.releaseAll()
        let postReleaseVM = hooks.readTaskVM()
        let postReleaseAvail = hooks.readAvailableMemory()

        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let physRAM = ProcessInfo.processInfo.physicalMemory

        return MemoryExperimentReport(
            schemaVersion: 1,
            timestampISO8601: formatter.string(from: Date()),
            buildProfile: DeviceTelemetryCollector.compiledBuildProfile,
            hardwareModelIdentifier: DeviceTelemetryCollector.readHardwareModelIdentifier(),
            osBuild: DeviceTelemetryCollector.readSysctlString("kern.osversion"),
            config: config,
            physicalDeviceRAMBytes: physRAM,
            physicalDeviceRAMGiB: ByteUnits.toGiB(physRAM),
            baselineFootprintBytes: baselineVM?.physFootprint,
            baselineVirtualSizeBytes: baselineVM?.virtualSize,
            baselineAvailableMemoryBytes: baselineAvailable,
            maxObservedSafeAllocationBytes: cumulativeBytes,
            maxObservedSafeAllocationMiB: ByteUnits.toMiB(cumulativeBytes),
            peakObservedFootprintBytes: peakFootprint,
            peakObservedFootprintMiB: peakFootprint.map(ByteUnits.toMiB),
            minObservedAvailableMemoryBytes: minAvailable,
            minObservedAvailableMemoryMiB: minAvailable.map(ByteUnits.toMiB),
            postReleaseFootprintBytes: postReleaseVM?.physFootprint,
            postReleaseAvailableMemoryBytes: postReleaseAvail,
            stopReason: stopReason,
            steps: steps,
            methodologyDisclaimer: "maxObservedSafeAllocationBytes is the highest page-touched allocation completed before hitting a configured cap, safety headroom floor, or warning. It is NOT the exact OS Jetsam termination threshold."
        )
    }

    public static func writeSanitizedReport(
        _ report: MemoryExperimentReport,
        toDirectory directory: URL? = nil
    ) throws -> URL {
        let baseDir = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        let safeTimestamp = report.timestampISO8601
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: ".", with: "-")
        let filename = "m1a-memory-experiment-\(report.buildProfile.lowercased())-\(safeTimestamp).json"
        let url = baseDir.appendingPathComponent(filename)
        let data = try report.toSanitizedJSONData()
        try data.write(to: url, options: .atomic)
        return url
    }
}
