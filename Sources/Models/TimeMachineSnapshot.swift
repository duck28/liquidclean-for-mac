import Foundation

public struct TimeMachineSnapshot: Identifiable, Hashable, Sendable {
    public enum Kind: Sendable {
        /// Local Time Machine snapshot (com.apple.TimeMachine.*): removable with tmutil.
        case timeMachine
        /// macOS update / sealed system snapshot: managed by macOS, not removable.
        case system
        /// Snapshot made by another app (backup tools etc.).
        case other
    }

    public let id: String
    public let snapshotName: String
    /// YYYY-MM-DD-HHMMSS for Time Machine snapshots, empty otherwise.
    public let dateString: String
    public let formattedDate: String
    public let isPurgeable: Bool
    public let kind: Kind
    public let volume: String
    public var isSelected: Bool
    public var estimatedSizeBytes: Int64

    public init(
        id: String,
        snapshotName: String,
        dateString: String,
        formattedDate: String,
        isPurgeable: Bool = true,
        kind: Kind = .timeMachine,
        volume: String = "/",
        isSelected: Bool = false,
        estimatedSizeBytes: Int64 = 0
    ) {
        self.id = id
        self.snapshotName = snapshotName
        self.dateString = dateString
        self.formattedDate = formattedDate
        self.isPurgeable = isPurgeable
        self.kind = kind
        self.volume = volume
        self.isSelected = isSelected
        self.estimatedSizeBytes = estimatedSizeBytes
    }

    public var isRemovable: Bool { kind == .timeMachine }

    public var displayTitle: String {
        switch kind {
        case .timeMachine: return "Snapshot \(formattedDate)"
        case .system: return "macOS System Snapshot"
        case .other: return "Third-party Snapshot"
        }
    }
}
