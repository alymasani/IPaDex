#if os(iOS)
import SwiftUI
import UniformTypeIdentifiers

@main
struct M1ADeviceProbeApp: App {
    var body: some Scene {
        WindowGroup {
            ProbeDashboardView()
        }
    }
}

struct TelemetryJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var text: String

    init(text: String) {
        self.text = text
    }

    init(configuration: ReadConfiguration) throws {
        if let data = configuration.file.regularFileContents {
            self.text = String(decoding: data, as: UTF8.self)
        } else {
            self.text = ""
        }
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct ProbeDashboardView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var snapshot: DeviceTelemetrySnapshot?
    @State private var exportedURL: URL?
    @State private var exportStatusMessage: String?
    @State private var isShowingFileExporter = false
    @State private var exportDocument = TelemetryJSONDocument(text: "")
    @State private var historyCount: Int = 0

    var body: some View {
        NavigationStack {
            List {
                if let snap = snapshot {
                    Section("Device & OS") {
                        MetricRow(label: "Hardware Model", value: snap.hardwareModelIdentifier)
                        MetricRow(label: "OS Version", value: "\(snap.osName) \(snap.osVersion)")
                        MetricRow(label: "OS Build", value: snap.osBuild ?? "Unavailable")
                        MetricRow(label: "Build Profile", value: snap.buildProfile)
                        MetricRow(label: "Logical CPUs", value: "\(snap.logicalCPUCount) (active: \(snap.activeCPUCount))")
                    }

                    Section {
                        MetricRow(
                            label: "Physical RAM",
                            value: String(format: "%.2f GiB (%llu B)", snap.memory.physicalMemoryGiB, snap.memory.physicalMemoryBytes)
                        )
                        MetricRow(
                            label: "Process Footprint (phys_footprint)",
                            value: snap.memory.processFootprintMiB.map { String(format: "%.2f MiB", $0) } ?? "Unavailable"
                        )
                        MetricRow(
                            label: "Process Virtual Size (virtual_size)",
                            value: snap.memory.processVirtualSizeBytes.map { String(format: "%.2f GiB", ByteUnits.toGiB($0)) } ?? "Unavailable"
                        )
                        MetricRow(
                            label: "os_proc_available_memory()",
                            value: snap.memory.availableProcessMemoryMiB.map { String(format: "%.2f MiB", $0) } ?? "Unavailable"
                        )
                    } header: {
                        Text("Memory (Distinct Metrics)")
                    } footer: {
                        Text("os_proc_available_memory() is a dynamic headroom estimate under current system pressure, not an immutable Jetsam ceiling.")
                    }

                    Section("Display") {
                        if let display = snap.display {
                            MetricRow(
                                label: "Logical Resolution",
                                value: String(format: "%.0f x %.0f pt @ %.0fx", display.widthPoints, display.heightPoints, display.scale)
                            )
                            MetricRow(
                                label: "Native Pixels",
                                value: "\(display.nativeWidthPixels) x \(display.nativeHeightPixels) px"
                            )
                            MetricRow(label: "Max Refresh Rate", value: "\(display.maximumRefreshRateHz) Hz")
                        } else {
                            MetricRow(label: "Display", value: "Pending active window scene")
                        }
                    }

                    Section("Storage") {
                        MetricRow(
                            label: "Total Capacity",
                            value: snap.storage.totalCapacityGiB.map { String(format: "%.2f GiB", $0) } ?? "Unavailable"
                        )
                        MetricRow(
                            label: "Available (Important Usage)",
                            value: snap.storage.availableImportantCapacityGiB.map { String(format: "%.2f GiB", $0) } ?? "Unavailable"
                        )
                        MetricRow(
                            label: "Available (Standard)",
                            value: snap.storage.availableStandardCapacityGiB.map { String(format: "%.2f GiB", $0) } ?? "Unavailable"
                        )
                    }

                    Section("Power, Thermal & State") {
                        MetricRow(label: "Thermal State", value: snap.thermalState)
                        MetricRow(
                            label: "Battery Level",
                            value: snap.battery.levelPercent.map { "\($0)%" } ?? "Unavailable"
                        )
                        MetricRow(label: "Battery State", value: snap.battery.chargingState)
                        MetricRow(label: "App State", value: snap.appState)
                        MetricRow(label: "Timestamp (UTC)", value: snap.timestampISO8601)
                    }

                    Section("Controlled Memory Experiment (Isolated)") {
                        NavigationLink("Run Bounded Allocation Experiment") {
                            MemoryExperimentView()
                        }
                    }

                    Section("Sanitized JSON Export") {
                        Button("Save JSON to Documents") {
                            saveExport()
                        }
                        Button("Export via Files App") {
                            prepareFileExport()
                        }
                        if let url = exportedURL {
                            ShareLink(item: url) {
                                Label("Share Exported JSON", systemImage: "square.and.arrow.up")
                            }
                        }
                        if let status = exportStatusMessage {
                            Text(status)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    Text("Collecting telemetry...")
                }
            }
            .navigationTitle("MacShift M1A Probe")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Refresh") {
                        refreshTelemetry()
                    }
                }
            }
            .onAppear {
                refreshTelemetry()
            }
            .onChange(of: scenePhase) { _, _ in
                refreshTelemetry()
            }
            .fileExporter(
                isPresented: $isShowingFileExporter,
                document: exportDocument,
                contentType: .json,
                defaultFilename: "m1a-telemetry-\(DeviceTelemetryCollector.compiledBuildProfile.lowercased())"
            ) { result in
                switch result {
                case .success(let url):
                    exportStatusMessage = "Exported to \(url.lastPathComponent)"
                case .failure(let error):
                    exportStatusMessage = "Export error: \(error.localizedDescription)"
                }
            }
        }
    }

    private func scenePhaseString(_ phase: ScenePhase) -> String {
        switch phase {
        case .active: return "foreground-active"
        case .inactive: return "foreground-inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }

    private func refreshTelemetry() {
        let captured = DeviceTelemetryCollector.capture(scenePhaseLabel: scenePhaseString(scenePhase))
        snapshot = captured
        historyCount += 1
        // Auto-save first capture so devicectl copy can retrieve telemetry without extra taps.
        if historyCount == 1 {
            saveExport(silent: true)
        }
    }

    private func saveExport(silent: Bool = false) {
        guard let snap = snapshot else { return }
        do {
            let url = try DeviceTelemetryCollector.writeSanitizedExport(snap)
            exportedURL = url
            if !silent {
                exportStatusMessage = "Saved sanitized JSON: \(url.lastPathComponent)"
            }
        } catch {
            exportStatusMessage = "Save failed: \(error.localizedDescription)"
        }
    }

    private func prepareFileExport() {
        guard let snap = snapshot else { return }
        do {
            exportDocument = TelemetryJSONDocument(text: try snap.toSanitizedJSONString())
            isShowingFileExporter = true
        } catch {
            exportStatusMessage = "Encoding failed: \(error.localizedDescription)"
        }
    }
}

private struct MetricRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .multilineTextAlignment(.trailing)
                .font(.system(.body, design: .monospaced))
        }
    }
}

private struct MemoryExperimentView: View {
    @State private var stepSizeMiB: Int = 64
    @State private var maxTotalMiB: Int = 1024
    @State private var minHeadroomMiB: Int = 512
    @State private var isRunning = false
    @State private var liveSteps: [MemoryExperimentStepSample] = []
    @State private var report: MemoryExperimentReport?
    @State private var exportedURL: URL?
    @State private var statusMessage: String?
    @State private var activeRunner: ControlledMemoryExperimentRunner?

    var body: some View {
        List {
            Section {
                Picker("Step Size", selection: $stepSizeMiB) {
                    Text("32 MiB").tag(32)
                    Text("64 MiB").tag(64)
                    Text("128 MiB").tag(128)
                }
                Picker("Safe Allocation Cap", selection: $maxTotalMiB) {
                    Text("512 MiB").tag(512)
                    Text("1024 MiB").tag(1024)
                    Text("2048 MiB").tag(2048)
                    Text("4096 MiB").tag(4096)
                }
                Picker("Min Headroom Safety Floor", selection: $minHeadroomMiB) {
                    Text("256 MiB").tag(256)
                    Text("512 MiB").tag(512)
                    Text("1024 MiB").tag(1024)
                }
            } header: {
                Text("Configuration (\(DeviceTelemetryCollector.compiledBuildProfile))")
            } footer: {
                Text("Touches every OS page per step so phys_footprint reflects committed memory, stops immediately on headroom floor, memory warning, pressure, critical thermal state, or cancel, and releases all allocations on exit. Does not attempt to trigger Jetsam.")
            }

            Section("Controls") {
                if isRunning {
                    Button("Cancel & Release Immediately", role: .destructive) {
                        activeRunner?.cancel()
                    }
                } else {
                    Button("Start Controlled Experiment") {
                        startExperiment()
                    }
                }
                if let url = exportedURL {
                    ShareLink(item: url) {
                        Label("Share Experiment JSON", systemImage: "square.and.arrow.up")
                    }
                }
                if let status = statusMessage {
                    Text(status)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            if let report {
                Section("Summary") {
                    MetricRow(label: "Stop Reason", value: report.stopReason.rawValue)
                    MetricRow(label: "Max Safe Allocated", value: String(format: "%.2f MiB", report.maxObservedSafeAllocationMiB))
                    MetricRow(
                        label: "Peak Footprint",
                        value: report.peakObservedFootprintMiB.map { String(format: "%.2f MiB", $0) } ?? "N/A"
                    )
                    MetricRow(
                        label: "Min Available Headroom",
                        value: report.minObservedAvailableMemoryMiB.map { String(format: "%.2f MiB", $0) } ?? "N/A"
                    )
                    MetricRow(
                        label: "Post-Release Footprint",
                        value: report.postReleaseFootprintBytes.map { String(format: "%.2f MiB", ByteUnits.toMiB($0)) } ?? "N/A"
                    )
                }
            }

            if !liveSteps.isEmpty {
                Section("Steps (\(liveSteps.count))") {
                    ForEach(liveSteps, id: \.stepIndex) { step in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(String(format: "#%d: %.0f MiB (%.1f ms) — %@", step.stepIndex, step.requestedCumulativeMiB, step.allocationDurationMilliseconds, step.thermalState))
                                .font(.system(.caption, design: .monospaced))
                            Text(String(
                                format: "footprint: %.1f MiB | avail: %.1f MiB | pressure: %@",
                                step.processFootprintMiB ?? -1,
                                step.availableProcessMemoryMiB ?? -1,
                                step.memoryPressureLevel
                            ))
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Memory Experiment")
        .onDisappear {
            activeRunner?.cancel()
        }
    }

    private func startExperiment() {
        let config = MemoryAllocationConfig(
            stepSizeMiB: stepSizeMiB,
            maxTotalAllocationMiB: maxTotalMiB,
            minimumAvailableHeadroomMiB: minHeadroomMiB,
            stepDelayMilliseconds: 150
        )
        let runner = ControlledMemoryExperimentRunner()
        activeRunner = runner
        isRunning = true
        liveSteps = []
        report = nil
        exportedURL = nil
        statusMessage = "Running controlled allocation..."

        DispatchQueue.global(qos: .userInitiated).async {
            let result = runner.run(config: config) { sample in
                DispatchQueue.main.async {
                    liveSteps.append(sample)
                }
            }
            let savedURL = try? ControlledMemoryExperimentRunner.writeSanitizedReport(result)
            DispatchQueue.main.async {
                report = result
                exportedURL = savedURL
                isRunning = false
                activeRunner = nil
                if let savedURL {
                    statusMessage = "Completed (\(result.stopReason.rawValue)); saved \(savedURL.lastPathComponent)"
                } else {
                    statusMessage = "Completed (\(result.stopReason.rawValue)); JSON save failed"
                }
            }
        }
    }
}
#endif
