import Foundation
import XCTest
#if canImport(M1ADeviceProbeCore)
@testable import M1ADeviceProbeCore
#endif

final class M1ADeviceProbeTests: XCTestCase {
    func testByteUnitConversions() {
        let oneMiB: UInt64 = 1_048_576
        let eightGiB: UInt64 = 8 * 1_073_741_824

        XCTAssertEqual(ByteUnits.toMiB(oneMiB), 1.0, accuracy: 0.001)
        XCTAssertEqual(ByteUnits.toGiB(eightGiB), 8.0, accuracy: 0.001)
        XCTAssertEqual(ByteUnits.toMiB(512 * oneMiB), 512.0, accuracy: 0.001)
    }

    func testMemorySemanticsDistinguishPhysicalFootprintAndAvailable() {
        let metrics = DeviceTelemetrySnapshot.MemoryMetrics(
            physicalMemoryBytes: 8 * 1_073_741_824,
            processFootprintBytes: 24 * 1_048_576,
            processResidentBytes: 30 * 1_048_576,
            availableProcessMemoryBytes: 4_096 * 1_048_576
        )

        XCTAssertEqual(metrics.physicalMemoryGiB, 8.0, accuracy: 0.01)
        XCTAssertEqual(metrics.processFootprintMiB ?? 0, 24.0, accuracy: 0.01)
        XCTAssertEqual(metrics.availableProcessMemoryMiB ?? 0, 4096.0, accuracy: 0.01)
        XCTAssertTrue(metrics.semanticsNote.contains("not an immutable Jetsam ceiling"))
    }

    func testBatteryClampingAndUnknownHandling() {
        let unknown = DeviceTelemetrySnapshot.BatteryMetrics(levelFraction: -1.0, chargingState: "unknown")
        XCTAssertNil(unknown.levelFraction)
        XCTAssertNil(unknown.levelPercent)

        let valid = DeviceTelemetrySnapshot.BatteryMetrics(levelFraction: 0.846, chargingState: "unplugged")
        XCTAssertEqual(valid.levelPercent, 85)
        XCTAssertEqual(valid.chargingState, "unplugged")
    }

    @MainActor
    func testCaptureProducesValidHostTelemetryAndSanitizedJSON() throws {
        let snapshot = DeviceTelemetryCollector.capture(scenePhaseLabel: "foreground-active")

        XCTAssertFalse(snapshot.hardwareModelIdentifier.isEmpty)
        XCTAssertGreaterThan(snapshot.memory.physicalMemoryBytes, 0)
        XCTAssertGreaterThan(snapshot.logicalCPUCount, 0)
        XCTAssertNotNil(snapshot.memory.processFootprintBytes)
        XCTAssertGreaterThan(snapshot.memory.processFootprintBytes ?? 0, 0)
        XCTAssertEqual(snapshot.appState, "foreground-active")

        let jsonString = try snapshot.toSanitizedJSONString()
        let data = Data(jsonString.utf8)
        let decoded = try JSONDecoder().decode(DeviceTelemetrySnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)

        // Verify sensitive identifier keys are not present in sanitized export.
        let forbiddenKeys = ["udid", "serialNumber", "appleId", "deviceName", "teamIdentifier", "pairing"]
        let lowercasedJSON = jsonString.lowercased()
        for key in forbiddenKeys {
            XCTAssertFalse(
                lowercasedJSON.contains("\"\(key.lowercased())\""),
                "Sanitized telemetry must not include key \(key)"
            )
        }
    }

    @MainActor
    func testSanitizedFileExportWritesReadableJSON() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("m1a-probe-test-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let snapshot = DeviceTelemetryCollector.capture(scenePhaseLabel: "foreground-active")
        let exportedURL = try DeviceTelemetryCollector.writeSanitizedExport(snapshot, toDirectory: tempDir)

        XCTAssertTrue(FileManager.default.fileExists(atPath: exportedURL.path))
        let data = try Data(contentsOf: exportedURL)
        let decoded = try JSONDecoder().decode(DeviceTelemetrySnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
    }

    func testControlledMemoryExperimentReachesCapTouchesPagesAndReleases() throws {
        let runner = ControlledMemoryExperimentRunner()
        // Small deterministic allocation (4 steps x 4 MiB = 16 MiB) safe on any host.
        let config = MemoryAllocationConfig(
            stepSizeMiB: 4,
            maxTotalAllocationMiB: 16,
            minimumAvailableHeadroomMiB: 64,
            stepDelayMilliseconds: 0
        )
        let report = runner.run(config: config)

        XCTAssertEqual(report.stopReason, .reachedConfiguredCap)
        XCTAssertEqual(report.steps.count, 4)
        XCTAssertEqual(report.maxObservedSafeAllocationBytes, 16 * 1_048_576)
        XCTAssertNotNil(report.peakObservedFootprintBytes)
        XCTAssertNotNil(report.postReleaseFootprintBytes)
        XCTAssertTrue(report.methodologyDisclaimer.contains("NOT the exact OS Jetsam termination threshold"))

        let jsonString = try report.toSanitizedJSONString()
        let decoded = try JSONDecoder().decode(MemoryExperimentReport.self, from: Data(jsonString.utf8))
        XCTAssertEqual(decoded, report)

        for forbidden in ["udid", "serialNumber", "appleId", "deviceName", "teamIdentifier"] {
            XCTAssertFalse(jsonString.lowercased().contains("\"\(forbidden.lowercased())\""))
        }
    }

    func testControlledMemoryExperimentStopsAtHeadroomSafetyFloor() {
        final class LockedValue: @unchecked Sendable {
            private let lock = NSLock()
            private var value: UInt64
            init(_ initial: UInt64) { self.value = initial }
            func get() -> UInt64 { lock.lock(); defer { lock.unlock() }; return value }
            func subtract(_ delta: UInt64) {
                lock.lock()
                value = value > delta ? value - delta : 0
                lock.unlock()
            }
        }

        let runner = ControlledMemoryExperimentRunner()
        let simulatedAvailable = LockedValue(200 * 1_048_576)
        let hooks = MemoryExperimentHooks(
            readTaskVM: { DeviceTelemetryCollector.readProcessTaskVMMetrics() },
            readAvailableMemory: { simulatedAvailable.get() },
            readThermalState: { "nominal" }
        )

        let config = MemoryAllocationConfig(
            stepSizeMiB: 4,
            maxTotalAllocationMiB: 40,
            minimumAvailableHeadroomMiB: 192,
            stepDelayMilliseconds: 0
        )

        let report = runner.run(config: config, hooks: hooks) { _ in
            simulatedAvailable.subtract(8 * 1_048_576)
        }

        XCTAssertEqual(report.stopReason, .reachedHeadroomSafetyFloor)
        XCTAssertEqual(report.steps.count, 1)
    }

    func testControlledMemoryExperimentHonorsExplicitCancellation() {
        let runner = ControlledMemoryExperimentRunner()
        let config = MemoryAllocationConfig(
            stepSizeMiB: 2,
            maxTotalAllocationMiB: 20,
            minimumAvailableHeadroomMiB: 64,
            stepDelayMilliseconds: 0
        )

        let report = runner.run(config: config) { sample in
            if sample.stepIndex == 2 {
                runner.cancel()
            }
        }

        XCTAssertEqual(report.stopReason, .cancelledByUser)
        XCTAssertEqual(report.steps.count, 2)
    }

    func testControlledMemoryExperimentStopsOnMemoryWarning() {
        let runner = ControlledMemoryExperimentRunner()
        let config = MemoryAllocationConfig(
            stepSizeMiB: 2,
            maxTotalAllocationMiB: 20,
            minimumAvailableHeadroomMiB: 64,
            stepDelayMilliseconds: 0
        )

        let report = runner.run(config: config) { sample in
            if sample.stepIndex == 1 {
                runner.notifyMemoryWarning()
            }
        }

        XCTAssertEqual(report.stopReason, .memoryWarningReceived)
        XCTAssertEqual(report.steps.count, 1)
    }
}
