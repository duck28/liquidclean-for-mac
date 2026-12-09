import Foundation

public enum TimeMachineError: LocalizedError, Sendable {
    case executionFailed(String)
    case cancelled

    public var errorDescription: String? {
        switch self {
        case .executionFailed(let msg): return msg
        case .cancelled: return "Cancelled."
        }
    }
}

/// Local APFS snapshots and macOS purgeable storage.
///
/// Two different things are easy to mix up here:
/// - Local Time Machine snapshots (com.apple.TimeMachine.*). LiquidClean can list and delete them with tmutil.
/// - "Purgeable" storage: the gap between the space available for important usage and the plain free space.
///   macOS fills it with caches, optimised iCloud files and snapshots, and frees it by itself when space runs low.
///   Deleting snapshots only shrinks it when snapshots are part of it, so it is shown for information only.
public final class TimeMachineManager: @unchecked Sendable {
    public static let shared = TimeMachineManager()

    private static let volumes = ["/", "/System/Volumes/Data"]
    private static let tmPrefix = "com.apple.TimeMachine."

    public init() {}

    public func fetchPurgeableSpace() -> Int64 {
        let rootURL = URL(fileURLWithPath: "/")
        guard let values = try? rootURL.resourceValues(forKeys: [
            .volumeAvailableCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey
        ]) else {
            return 0
        }
        let normal = Int64(values.volumeAvailableCapacity ?? 0)
        let important = values.volumeAvailableCapacityForImportantUsage ?? 0
        return max(0, important - normal)
    }

    /// All local snapshots on the boot volume group, Time Machine ones first (newest first).
    public func listLocalSnapshots() async -> [TimeMachineSnapshot] {
        await Task.detached(priority: .userInitiated) {
            var byName: [String: TimeMachineSnapshot] = [:]
            for volume in Self.volumes {
                for snap in Self.diskutilSnapshots(volume: volume) where byName[snap.snapshotName] == nil {
                    byName[snap.snapshotName] = snap
                }
            }
            // tmutil also sees Time Machine snapshots diskutil cannot read without Full Disk Access.
            for snap in Self.tmutilSnapshots() where byName[snap.snapshotName] == nil {
                byName[snap.snapshotName] = snap
            }
            return byName.values.sorted { a, b in
                if a.isRemovable != b.isRemovable { return a.isRemovable }
                return a.dateString > b.dateString
            }
        }.value
    }

    private static func diskutilSnapshots(volume: String) -> [TimeMachineSnapshot] {
        guard let result = run("/usr/sbin/diskutil", ["apfs", "listSnapshots", volume, "-plist"]),
              result.status == 0,
              let plist = try? PropertyListSerialization.propertyList(from: result.stdout, format: nil) as? [String: Any],
              let list = plist["Snapshots"] as? [[String: Any]] else {
            return []
        }
        return list.compactMap { entry in
            guard let name = entry["SnapshotName"] as? String else { return nil }
            let purgeable = entry["Purgeable"] as? Bool ?? false
            return makeSnapshot(name: name, purgeable: purgeable, volume: volume)
        }
    }

    private static func tmutilSnapshots() -> [TimeMachineSnapshot] {
        guard let result = run("/usr/bin/tmutil", ["listlocalsnapshots", "/"]), result.status == 0 else { return [] }
        return String(decoding: result.stdout, as: UTF8.self)
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix(tmPrefix) }
            .map { makeSnapshot(name: $0, purgeable: true, volume: "/System/Volumes/Data") }
    }

    private static func makeSnapshot(name: String, purgeable: Bool, volume: String) -> TimeMachineSnapshot {
        if name.hasPrefix(tmPrefix) {
            // com.apple.TimeMachine.2026-12-09-101500.local (older macOS adds no suffix or a different one)
            var date = String(name.dropFirst(tmPrefix.count))
            if let dot = date.firstIndex(of: ".") { date = String(date[..<dot]) }
            return TimeMachineSnapshot(id: name, snapshotName: name, dateString: date,
                                       formattedDate: formatSnapshotDate(date), isPurgeable: purgeable,
                                       kind: .timeMachine, volume: volume)
        }
        let kind: TimeMachineSnapshot.Kind = name.hasPrefix("com.apple.os.update") || name.hasPrefix("com.apple.bless") ? .system : .other
        return TimeMachineSnapshot(id: name, snapshotName: name, dateString: "", formattedDate: "",
                                   isPurgeable: purgeable, kind: kind, volume: volume)
    }

    static func formatSnapshotDate(_ dateString: String) -> String {
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.dateFormat = "yyyy-MM-dd-HHmmss"
        guard let date = parser.date(from: dateString) else { return dateString }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private static func isValidSnapshotDate(_ s: String) -> Bool {
        s.range(of: #"^\d{4}-\d{2}-\d{2}-\d{6}$"#, options: .regularExpression) != nil
    }

    /// Deletes one local Time Machine snapshot. Asks for an administrator password when macOS requires it.
    public func deleteSnapshot(dateString: String) async -> Result<Void, TimeMachineError> {
        guard Self.isValidSnapshotDate(dateString) else {
            return .failure(.executionFailed("Not a Time Machine snapshot date: \(dateString)"))
        }
        return await Self.runTmutil(["deletelocalsnapshots", dateString])
    }

    /// Removes every purgeable local Time Machine snapshot (tmutil thinning at the most urgent level).
    public func thinAllSnapshots() async -> Result<Void, TimeMachineError> {
        await Self.runTmutil(["thinlocalsnapshots", "/", "999999999999999", "1"])
    }

    private static func runTmutil(_ args: [String]) async -> Result<Void, TimeMachineError> {
        await Task.detached(priority: .userInitiated) {
            guard let first = run("/usr/bin/tmutil", args) else {
                return .failure(.executionFailed("Could not run tmutil."))
            }
            if first.status == 0 { return .success(()) }

            // Deleting snapshots needs root on recent macOS: retry through the standard admin prompt.
            let command = (["/usr/bin/tmutil"] + args).joined(separator: " ")
            let script = "do shell script \"\(command)\" with administrator privileges"
            guard let elevated = run("/usr/bin/osascript", ["-e", script]) else {
                return .failure(.executionFailed(first.errorText))
            }
            if elevated.status == 0 { return .success(()) }
            if elevated.errorText.contains("-128") { return .failure(.cancelled) }
            return .failure(.executionFailed(elevated.errorText.isEmpty ? first.errorText : elevated.errorText))
        }.value
    }

    private struct ProcessResult {
        let status: Int32
        let stdout: Data
        let stderr: Data
        var errorText: String {
            let err = String(decoding: stderr, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            if !err.isEmpty { return err }
            let out = String(decoding: stdout, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            return out.isEmpty ? "Failed with exit code \(status)" : out
        }
    }

    private static func run(_ path: String, _ args: [String]) -> ProcessResult? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let out = Pipe(), err = Pipe()
        process.standardOutput = out
        process.standardError = err
        do {
            try process.run()
            let stdout = out.fileHandleForReading.readDataToEndOfFile()
            let stderr = err.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return ProcessResult(status: process.terminationStatus, stdout: stdout, stderr: stderr)
        } catch {
            return nil
        }
    }
}
