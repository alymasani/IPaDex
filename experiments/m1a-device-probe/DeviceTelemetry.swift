import Darwin
import Foundation
#if canImport(UIKit)
import UIKit
#endif
#if os(iOS)
import os
#endif

/// Sanitized, point-in-time device and process telemetry snapshot for MacShift M1A.
///
/// Intentionally excludes device names, serial numbers, UDIDs, Apple ID details,
/// signing team identifiers, and pairing secrets.
public struct DeviceTelemetrySnapshot: Codable, Equatable, Sendable {
    public struct MemoryMetrics: Codable, Equatable, Sendable {
        /// Total installed physical RAM reported by ProcessInfo.physicalMemory (bytes).
        public let physicalMemoryBytes: UInt64
        /// Total installed physical RAM in GiB (bytes / 1024^3).
        public let physicalMemoryGiB: Double

        /// Current process physical memory footprint from Mach task_vm_info.phys_footprint (bytes).
        /// Distinct from total physical RAM and virtual memory size.
        public let processFootprintBytes: UInt64?
        /// Current process physical footprint in MiB (bytes / 1024^2).
        public let processFootprintMiB: Double?

        /// Current process resident set size from Mach task_vm_info.resident_size (bytes).
        public let processResidentBytes: UInt64?

        /// Current process virtual memory size from Mach task_vm_info.virtual_size (bytes).
        /// Distinct from committed physical memory footprint.
        public let processVirtualSizeBytes: UInt64?

        /// Dynamic estimate returned by os_proc_available_memory() on iOS/iPadOS (bytes).
        /// Nil on unsupported platforms (e.g. macOS host tests) or when 0 is returned.
        /// Note: This is a live, pressure-sensitive estimate, NOT an immutable Jetsam ceiling.
        public let availableProcessMemoryBytes: UInt64?
        /// Dynamic available process memory estimate in MiB (bytes / 1024^2).
        public let availableProcessMemoryMiB: Double?

        /// Explicit note clarifying memory metric semantics.
        public let semanticsNote: String

        public init(
            physicalMemoryBytes: UInt64,
            processFootprintBytes: UInt64?,
            processResidentBytes: UInt64?,
            processVirtualSizeBytes: UInt64? = nil,
            availableProcessMemoryBytes: UInt64?
        ) {
            self.physicalMemoryBytes = physicalMemoryBytes
            self.physicalMemoryGiB = ByteUnits.toGiB(physicalMemoryBytes)
            self.processFootprintBytes = processFootprintBytes
            self.processFootprintMiB = processFootprintBytes.map(ByteUnits.toMiB)
            self.processResidentBytes = processResidentBytes
            self.processVirtualSizeBytes = processVirtualSizeBytes
            self.availableProcessMemoryBytes = availableProcessMemoryBytes
            self.availableProcessMemoryMiB = availableProcessMemoryBytes.map(ByteUnits.toMiB)
            self.semanticsNote = "physicalMemoryBytes = device RAM; processVirtualSizeBytes = Mach virtual_size; processFootprintBytes = Mach phys_footprint; availableProcessMemoryBytes = os_proc_available_memory() dynamic headroom estimate (not an immutable Jetsam ceiling)."
        }
    }

    public struct DisplayMetrics: Codable, Equatable, Sendable {
        public let widthPoints: Double
        public let heightPoints: Double
        public let scale: Double
        public let nativeWidthPixels: Int
        public let nativeHeightPixels: Int
        public let maximumRefreshRateHz: Int

        public init(
            widthPoints: Double,
            heightPoints: Double,
            scale: Double,
            nativeWidthPixels: Int,
            nativeHeightPixels: Int,
            maximumRefreshRateHz: Int
        ) {
            self.widthPoints = widthPoints
            self.heightPoints = heightPoints
            self.scale = scale
            self.nativeWidthPixels = nativeWidthPixels
            self.nativeHeightPixels = nativeHeightPixels
            self.maximumRefreshRateHz = maximumRefreshRateHz
        }
    }

    public struct StorageMetrics: Codable, Equatable, Sendable {
        public let totalCapacityBytes: Int64?
        public let totalCapacityGiB: Double?
        public let availableImportantCapacityBytes: Int64?
        public let availableImportantCapacityGiB: Double?
        public let availableStandardCapacityBytes: Int64?
        public let availableStandardCapacityGiB: Double?

        public init(
            totalCapacityBytes: Int64?,
            availableImportantCapacityBytes: Int64?,
            availableStandardCapacityBytes: Int64?
        ) {
            self.totalCapacityBytes = totalCapacityBytes
            self.totalCapacityGiB = totalCapacityBytes.map { ByteUnits.toGiB(UInt64(max($0, 0))) }
            self.availableImportantCapacityBytes = availableImportantCapacityBytes
            self.availableImportantCapacityGiB = availableImportantCapacityBytes.map { ByteUnits.toGiB(UInt64(max($0, 0))) }
            self.availableStandardCapacityBytes = availableStandardCapacityBytes
            self.availableStandardCapacityGiB = availableStandardCapacityBytes.map { ByteUnits.toGiB(UInt64(max($0, 0))) }
        }
    }

    public struct BatteryMetrics: Codable, Equatable, Sendable {
        /// Battery percentage in [0.0, 1.0], or nil if unavailable/unknown.
        public let levelFraction: Double?
        /// Rounded integer percentage 0...100, or nil if unavailable.
        public let levelPercent: Int?
        /// "unknown", "unplugged", "charging", "full", or "unavailable".
        public let chargingState: String

        public init(levelFraction: Double?, chargingState: String) {
            if let raw = levelFraction, raw >= 0.0 && raw <= 1.0 {
                self.levelFraction = raw
                self.levelPercent = Int((raw * 100.0).rounded())
            } else {
                self.levelFraction = nil
                self.levelPercent = nil
            }
            self.chargingState = chargingState
        }
    }

    public let schemaVersion: Int
    public let timestampISO8601: String
    public let systemUptimeSeconds: Double
    public let buildProfile: String
    public let hardwareModelIdentifier: String
    public let osName: String
    public let osVersion: String
    public let osBuild: String?
    public let logicalCPUCount: Int
    public let activeCPUCount: Int
    public let memory: MemoryMetrics
    public let display: DisplayMetrics?
    public let storage: StorageMetrics
    public let thermalState: String
    public let battery: BatteryMetrics
    public let appState: String

    public init(
        schemaVersion: Int = 1,
        timestampISO8601: String,
        systemUptimeSeconds: Double,
        buildProfile: String,
        hardwareModelIdentifier: String,
        osName: String,
        osVersion: String,
        osBuild: String?,
        logicalCPUCount: Int,
        activeCPUCount: Int,
        memory: MemoryMetrics,
        display: DisplayMetrics?,
        storage: StorageMetrics,
        thermalState: String,
        battery: BatteryMetrics,
        appState: String
    ) {
        self.schemaVersion = schemaVersion
        self.timestampISO8601 = timestampISO8601
        self.systemUptimeSeconds = systemUptimeSeconds
        self.buildProfile = buildProfile
        self.hardwareModelIdentifier = hardwareModelIdentifier
        self.osName = osName
        self.osVersion = osVersion
        self.osBuild = osBuild
        self.logicalCPUCount = logicalCPUCount
        self.activeCPUCount = activeCPUCount
        self.memory = memory
        self.display = display
        self.storage = storage
        self.thermalState = thermalState
        self.battery = battery
        self.appState = appState
    }

    /// Serializes the snapshot to pretty-printed, key-sorted sanitized UTF-8 JSON.
    public func toSanitizedJSONData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }

    public func toSanitizedJSONString() throws -> String {
        let data = try toSanitizedJSONData()
        return String(decoding: data, as: UTF8.self)
    }
}

public enum ByteUnits {
    public static let bytesPerMiB: Double = 1024.0 * 1024.0
    public static let bytesPerGiB: Double = 1024.0 * 1024.0 * 1024.0

    public static func toMiB(_ bytes: UInt64) -> Double {
        (Double(bytes) / bytesPerMiB * 100.0).rounded() / 100.0
    }

    public static func toGiB(_ bytes: UInt64) -> Double {
        (Double(bytes) / bytesPerGiB * 100.0).rounded() / 100.0
    }
}

public enum DeviceTelemetryCollector {
    public static var compiledBuildProfile: String {
        #if M1A_MEMORY_ENTITLED
        return "MemoryEntitled"
        #else
        return "Standard"
        #endif
    }

    /// Collects a sanitized telemetry snapshot on the current device/host.
    /// Pass `scenePhaseLabel` from SwiftUI if available; falls back to UIApplication state on iOS.
    @MainActor
    public static func capture(
        scenePhaseLabel: String? = nil,
        date: Date = Date()
    ) -> DeviceTelemetrySnapshot {
        let processInfo = ProcessInfo.processInfo
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        let vmMetrics = readProcessTaskVMMetrics()
        let availableProcMem = readAvailableProcessMemoryBytes()

        let memory = DeviceTelemetrySnapshot.MemoryMetrics(
            physicalMemoryBytes: processInfo.physicalMemory,
            processFootprintBytes: vmMetrics?.physFootprint,
            processResidentBytes: vmMetrics?.residentSize,
            processVirtualSizeBytes: vmMetrics?.virtualSize,
            availableProcessMemoryBytes: availableProcMem
        )

        let osVersionObj = processInfo.operatingSystemVersion
        let osVersionNumeric = "\(osVersionObj.majorVersion).\(osVersionObj.minorVersion).\(osVersionObj.patchVersion)"

        return DeviceTelemetrySnapshot(
            timestampISO8601: formatter.string(from: date),
            systemUptimeSeconds: (processInfo.systemUptime * 100.0).rounded() / 100.0,
            buildProfile: compiledBuildProfile,
            hardwareModelIdentifier: readHardwareModelIdentifier(),
            osName: readOSName(),
            osVersion: osVersionNumeric,
            osBuild: readSysctlString("kern.osversion"),
            logicalCPUCount: processInfo.processorCount,
            activeCPUCount: processInfo.activeProcessorCount,
            memory: memory,
            display: readDisplayMetrics(),
            storage: readStorageMetrics(),
            thermalState: formatThermalState(processInfo.thermalState),
            battery: readBatteryMetrics(),
            appState: scenePhaseLabel ?? readDefaultAppState()
        )
    }

    /// Reads `hw.machine` (e.g. `iPad14,3`) on iOS or `hw.model` on macOS.
    public static func readHardwareModelIdentifier() -> String {
        #if os(iOS)
        #if targetEnvironment(simulator)
        if let simModel = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"], !simModel.isEmpty {
            return "Simulator(\(simModel))"
        }
        #endif
        if let machine = readSysctlString("hw.machine"), !machine.isEmpty {
            return machine
        }
        #endif
        if let model = readSysctlString("hw.model"), !model.isEmpty {
            return model
        }
        return readSysctlString("hw.machine") ?? "unknown"
    }

    public static func readSysctlString(_ name: String) -> String? {
        var size: Int = 0
        guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else {
            return nil
        }
        let endIndex = buffer.firstIndex(of: 0) ?? buffer.endIndex
        return String(decoding: buffer[..<endIndex], as: UTF8.self)
    }

    public struct TaskVMMetrics: Equatable, Sendable {
        public let physFootprint: UInt64
        public let residentSize: UInt64
        public let virtualSize: UInt64
    }

    /// Reads Mach task_vm_info to retrieve actual process physical footprint (`phys_footprint`),
    /// resident set size, and virtual memory size.
    public static func readProcessTaskVMMetrics() -> TaskVMMetrics? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { infoPtr in
            infoPtr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return nil
        }
        return TaskVMMetrics(
            physFootprint: UInt64(info.phys_footprint),
            residentSize: UInt64(info.resident_size),
            virtualSize: UInt64(info.virtual_size)
        )
    }

    /// Returns os_proc_available_memory() on iOS/iPadOS. Returns nil on macOS or if 0.
    public static func readAvailableProcessMemoryBytes() -> UInt64? {
        #if os(iOS)
        let available = os_proc_available_memory()
        return available > 0 ? UInt64(available) : nil
        #else
        return nil
        #endif
    }

    public static func readStorageMetrics(at url: URL = URL(fileURLWithPath: NSHomeDirectory())) -> DeviceTelemetrySnapshot.StorageMetrics {
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]
        guard let values = try? url.resourceValues(forKeys: keys) else {
            return DeviceTelemetrySnapshot.StorageMetrics(
                totalCapacityBytes: nil,
                availableImportantCapacityBytes: nil,
                availableStandardCapacityBytes: nil
            )
        }
        return DeviceTelemetrySnapshot.StorageMetrics(
            totalCapacityBytes: values.volumeTotalCapacity.map { Int64($0) },
            availableImportantCapacityBytes: values.volumeAvailableCapacityForImportantUsage,
            availableStandardCapacityBytes: values.volumeAvailableCapacity.map { Int64($0) }
        )
    }

    public static func formatThermalState(_ state: ProcessInfo.ThermalState) -> String {
        switch state {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }

    @MainActor
    private static func readOSName() -> String {
        #if os(iOS)
        return UIDevice.current.systemName
        #elseif os(macOS)
        return "macOS"
        #else
        return "unknown"
        #endif
    }

    @MainActor
    private static func readDisplayMetrics() -> DeviceTelemetrySnapshot.DisplayMetrics? {
        #if os(iOS)
        let screen: UIScreen? = {
            let scenes = UIApplication.shared.connectedScenes
            if let windowScene = scenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                return windowScene.screen
            }
            if let anyWindowScene = scenes.first as? UIWindowScene {
                return anyWindowScene.screen
            }
            return nil
        }()
        guard let activeScreen = screen else { return nil }
        let bounds = activeScreen.bounds
        let nativeBounds = activeScreen.nativeBounds
        return DeviceTelemetrySnapshot.DisplayMetrics(
            widthPoints: Double(bounds.width),
            heightPoints: Double(bounds.height),
            scale: Double(activeScreen.scale),
            nativeWidthPixels: Int(nativeBounds.width.rounded()),
            nativeHeightPixels: Int(nativeBounds.height.rounded()),
            maximumRefreshRateHz: activeScreen.maximumFramesPerSecond
        )
        #else
        return nil
        #endif
    }

    @MainActor
    private static func readBatteryMetrics() -> DeviceTelemetrySnapshot.BatteryMetrics {
        #if os(iOS)
        let device = UIDevice.current
        if !device.isBatteryMonitoringEnabled {
            device.isBatteryMonitoringEnabled = true
        }
        let stateString: String
        switch device.batteryState {
        case .unknown: stateString = "unknown"
        case .unplugged: stateString = "unplugged"
        case .charging: stateString = "charging"
        case .full: stateString = "full"
        @unknown default: stateString = "unknown"
        }
        let rawLevel = Double(device.batteryLevel)
        return DeviceTelemetrySnapshot.BatteryMetrics(
            levelFraction: rawLevel >= 0 ? rawLevel : nil,
            chargingState: stateString
        )
        #else
        return DeviceTelemetrySnapshot.BatteryMetrics(levelFraction: nil, chargingState: "unavailable")
        #endif
    }

    @MainActor
    private static func readDefaultAppState() -> String {
        #if os(iOS)
        switch UIApplication.shared.applicationState {
        case .active: return "foreground-active"
        case .inactive: return "foreground-inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
        #else
        return "host-process"
        #endif
    }

    /// Writes a sanitized JSON export to the app's Documents directory (or specified directory)
    /// and returns the resulting file URL.
    public static func writeSanitizedExport(
        _ snapshot: DeviceTelemetrySnapshot,
        toDirectory directory: URL? = nil
    ) throws -> URL {
        let baseDir = directory ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        try FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        let safeTimestamp = snapshot.timestampISO8601
            .replacingOccurrences(of: ":", with: "-")
            .replacingOccurrences(of: ".", with: "-")
        let filename = "m1a-telemetry-\(snapshot.buildProfile.lowercased())-\(safeTimestamp).json"
        let url = baseDir.appendingPathComponent(filename)
        let data = try snapshot.toSanitizedJSONData()
        try data.write(to: url, options: .atomic)
        return url
    }
}
