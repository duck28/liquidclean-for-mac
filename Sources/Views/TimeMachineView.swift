import SwiftUI

public struct TimeMachineView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var isWorking = false
    @State private var deletingID: String? = nil
    @State private var status: StatusMessage? = nil
    @State private var confirmDeleteAll = false

    private let amber = Color(red: 0.98, green: 0.65, blue: 0.20)
    private let green = Color(red: 0.20, green: 0.85, blue: 0.55)
    private let red = Color(red: 0.95, green: 0.35, blue: 0.35)

    private struct StatusMessage: Equatable {
        let text: String
        let isError: Bool
    }

    private var tmSnapshots: [TimeMachineSnapshot] { viewModel.timeMachineSnapshots.filter(\.isRemovable) }
    private var otherSnapshots: [TimeMachineSnapshot] { viewModel.timeMachineSnapshots.filter { !$0.isRemovable } }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                if let status {
                    statusBanner(status)
                }

                HStack(alignment: .top, spacing: 16) {
                    snapshotsCard
                    purgeableCard
                }
                .fixedSize(horizontal: false, vertical: true)

                HStack {
                    Text(tmSnapshots.count == 1 ? "1 Time Machine Snapshot" : "\(tmSnapshots.count) Time Machine Snapshots")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .singleLine()
                    Spacer()
                    if viewModel.isLoadingSnapshots {
                        ProgressView().controlSize(.small)
                    }
                }

                if tmSnapshots.isEmpty {
                    emptySnapshotView
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(tmSnapshots) { snapshotRow($0) }
                    }
                }

                if !otherSnapshots.isEmpty {
                    Text("Other Snapshots (managed by macOS or other apps)")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                        .singleLine()
                        .padding(.top, 6)
                    LazyVStack(spacing: 10) {
                        ForEach(otherSnapshots) { snapshotRow($0) }
                    }
                }
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 36)
        }
        .onAppear { viewModel.scanTimeMachineSnapshots() }
        .confirmationDialog(
            "Delete all \(tmSnapshots.count) local Time Machine snapshots?",
            isPresented: $confirmDeleteAll
        ) {
            Button("Delete All", role: .destructive) { deleteAll() }
        } message: {
            Text("They cannot be restored. Backups on your Time Machine disk are not affected. macOS may ask for an administrator password.")
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("Time Machine & Local Snapshots")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .singleLine(minimumScale: 0.75)
                    Text("APFS")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(amber)
                        .noWrap()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(amber.opacity(0.18))
                        .clipShape(Capsule())
                }
                Text("Remove local Time Machine restore points that APFS keeps on your startup disk.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer(minLength: 12)
            GlassButton("Rescan", icon: "arrow.clockwise", style: .secondary) {
                status = nil
                viewModel.scanTimeMachineSnapshots()
            }
        }
        .padding(.top, 24)
    }

    private var snapshotsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                iconBubble("clock.arrow.circlepath", color: amber)
                Text("Local Snapshots")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .singleLine()
            }
            Text(tmSnapshots.isEmpty
                 ? "No local Time Machine snapshots on this Mac. Nothing to remove."
                 : "\(tmSnapshots.count) restore point\(tmSnapshots.count == 1 ? "" : "s") can be removed. macOS reports no exact size per snapshot.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            GlassButton(
                isWorking ? "Removing…" : "Delete All Snapshots",
                icon: "trash.fill",
                style: .primary(colors: [amber, Color(red: 0.95, green: 0.35, blue: 0.20)])
            ) {
                confirmDeleteAll = true
            }
            .disabled(isWorking || tmSnapshots.isEmpty)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(cornerRadius: 18, tintColor: amber)
    }

    private var purgeableCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                iconBubble("internaldrive", color: Color(red: 0.0, green: 0.85, blue: 0.95))
                Text("Purgeable Storage")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .singleLine()
                Spacer(minLength: 4)
                SizeBadge(ByteCountFormatter.string(fromByteCount: viewModel.purgeableSpaceBytes, countStyle: .file), fontSize: 11)
            }
            Text("Space macOS can reclaim on its own when needed: caches, optimised iCloud files and snapshots. It is managed by macOS, so this figure usually stays the same after you delete snapshots.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(cornerRadius: 18, tintColor: Color(red: 0.0, green: 0.85, blue: 0.95))
    }

    private func iconBubble(_ symbol: String, color: Color) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 30, height: 30)
            .background(Circle().fill(color.opacity(0.85)))
    }

    private func statusBanner(_ message: StatusMessage) -> some View {
        HStack(spacing: 10) {
            Image(systemName: message.isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(message.isError ? red : green)
            Text(message.text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button {
                status = nil
            } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(cornerRadius: 12, tintColor: message.isError ? red : green)
    }

    @ViewBuilder
    private func snapshotRow(_ snapshot: TimeMachineSnapshot) -> some View {
        let tint = snapshot.isRemovable ? amber : Color.white
        HStack(spacing: 14) {
            Image(systemName: snapshot.isRemovable ? "clock.badge.checkmark.fill" : "lock.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 38, height: 38)
                .background(RoundedRectangle(cornerRadius: 11, style: .continuous).fill(tint.opacity(0.15)))

            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.displayTitle)
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .singleLine()
                Text(snapshot.snapshotName)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.45))
                    .singleLine(minimumScale: 1, truncation: .middle)
            }

            Spacer(minLength: 8)

            if snapshot.isRemovable {
                if deletingID == snapshot.id {
                    ProgressView().controlSize(.small)
                } else {
                    Button {
                        delete(snapshot)
                    } label: {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(red)
                            .padding(8)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(isWorking)
                    .help("Delete this local snapshot")
                }
            } else {
                Text(snapshot.kind == .system ? "Managed by macOS" : "Not removable here")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.6))
                    .noWrap()
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                    .help(snapshot.kind == .system
                          ? "Created by macOS for software updates. macOS removes it itself."
                          : "Created by another app. Remove it from that app.")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(cornerRadius: 16, tintColor: tint, isInteractive: snapshot.isRemovable)
    }

    private var emptySnapshotView: some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 20))
                .foregroundStyle(green)
            Text("No local Time Machine snapshots. When Time Machine creates restore points on this disk, they appear here.")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(16)
        .liquidGlass(cornerRadius: 16)
    }

    private func delete(_ snapshot: TimeMachineSnapshot) {
        deletingID = snapshot.id
        isWorking = true
        Task {
            let result = await TimeMachineManager.shared.deleteSnapshot(dateString: snapshot.dateString)
            await finish(result, success: "Deleted snapshot from \(snapshot.formattedDate).")
            deletingID = nil
        }
    }

    private func deleteAll() {
        isWorking = true
        let count = tmSnapshots.count
        Task {
            let result = await TimeMachineManager.shared.thinAllSnapshots()
            await finish(result, success: "Removed \(count) local snapshot\(count == 1 ? "" : "s").")
        }
    }

    @MainActor
    private func finish(_ result: Result<Void, TimeMachineError>, success: String) async {
        await viewModel.reloadSnapshots()
        switch result {
        case .success:
            status = StatusMessage(text: success + " APFS frees the space in the background, which can take a minute.", isError: false)
        case .failure(.cancelled):
            status = nil
        case .failure(let error):
            status = StatusMessage(text: "Could not remove snapshots: \(error.localizedDescription)", isError: true)
        }
        isWorking = false
        viewModel.refreshSystemStats()
        // APFS reclaims snapshot space asynchronously: look again shortly.
        try? await Task.sleep(nanoseconds: 8_000_000_000)
        await viewModel.reloadSnapshots()
        viewModel.refreshSystemStats()
    }
}
