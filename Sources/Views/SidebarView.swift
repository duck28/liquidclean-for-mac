import SwiftUI

public struct SidebarView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject var updater = UpdateChecker.shared
    @AppStorage(AppTheme.storageKey) private var themeRaw: String = AppTheme.liquid.rawValue
    
    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .liquid }
    
    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // App Branding Header
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: theme.accentColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 38, height: 38)
                        .shadow(color: theme.accent.opacity(0.5), radius: 8)
                    
                    Image(systemName: "drop.fill")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("LiquidClean")
                        .font(.system(size: 17, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .noWrap()
                    
                    Text("OPEN SOURCE")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .tracking(1.4)
                        .foregroundStyle(Color(red: 0.0, green: 0.85, blue: 0.95))
                        .noWrap()
                }
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 22)
            
            // Navigation Items
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(NavigationItem.allCases) { item in
                        sidebarButton(for: item)
                    }
                }
                .padding(.horizontal, 12)
            }
            
            Spacer(minLength: 8)
            
            if let release = updater.availableUpdate {
                updateBanner(release)
            }
            
            // Bottom Quick System Status Widget
            VStack(spacing: 10) {
                if let ram = viewModel.memoryStats {
                    HStack {
                        Image(systemName: "memorychip")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(red: 0.98, green: 0.25, blue: 0.65))
                        Text("RAM")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Spacer()
                        Text("\(Int(ram.usagePercentage * 100))%")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    
                    GlassProgressBar(
                        progress: ram.usagePercentage,
                        accentGradient: [Color(red: 0.98, green: 0.25, blue: 0.65), Color(red: 0.55, green: 0.25, blue: 0.95)]
                    )
                }
                
                if let disk = viewModel.diskStats {
                    HStack {
                        Image(systemName: "internaldrive")
                            .font(.system(size: 12))
                            .foregroundStyle(Color(red: 0.0, green: 0.85, blue: 0.95))
                        Text("Disk")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.7))
                        Spacer()
                        Text("\(Int(disk.usagePercentage * 100))%")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    
                    GlassProgressBar(
                        progress: disk.usagePercentage,
                        accentGradient: [Color(red: 0.0, green: 0.85, blue: 0.95), Color(red: 0.15, green: 0.55, blue: 0.95)]
                    )
                }
            }
            .padding(14)
            .liquidGlass(cornerRadius: 16)
            .padding(.horizontal, 12)
            .padding(.bottom, 18)
        }
        .frame(width: 256)
        .background {
            VisualEffectBlur(material: .sidebar, blendingMode: .behindWindow)
                .overlay(Color.black.opacity(0.25))
        }
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
        }
    }
    
    @ViewBuilder
    private func sidebarButton(for item: NavigationItem) -> some View {
        let isSelected = viewModel.selectedTab == item
        
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                viewModel.selectedTab = item
            }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.iconName)
                    .font(.system(size: 15, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.65))
                    .frame(width: 22)
                
                Text(item.rawValue)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.75))
                    .singleLine(minimumScale: 0.8)
                    .layoutPriority(1)
                
                Spacer(minLength: 4)
                
                if let text = badgeText(for: item) {
                    SizeBadge(text)
                } else if item == .settings && updater.availableUpdate != nil {
                    Circle()
                        .fill(theme.accent)
                        .frame(width: 7, height: 7)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    ZStack {
                        Capsule()
                            .fill(Color.white.opacity(0.14))
                        Capsule()
                            .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                    }
                    .shadow(color: Color.black.opacity(0.2), radius: 6)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
    
    private func badgeText(for item: NavigationItem) -> String? {
        func bytes(_ value: Int64) -> String? {
            value > 0 ? ByteCountFormatter.string(fromByteCount: value, countStyle: .file) : nil
        }
        switch item {
        case .systemJunk:
            let junk: [JunkCategory] = [.userCaches, .systemFiles, .systemLogs, .browserCaches, .trash]
            return bytes(junk.reduce(0) { $0 + viewModel.categorySize($1) })
        case .timeMachine:
            let count = viewModel.removableSnapshotCount
            return count > 0 ? "\(count)" : nil
        case .developerJunk:
            return bytes(viewModel.categorySize(.developerJunk))
        case .aiModels:
            return bytes(viewModel.aiModels.reduce(0) { $0 + $1.size })
        default:
            return nil
        }
    }
    
    private func updateBanner(_ release: UpdateChecker.Release) -> some View {
        Button {
            viewModel.selectedTab = .settings
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(theme.accent)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Update available")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .singleLine()
                    Text("Version \(release.version)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                        .singleLine()
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .liquidGlass(cornerRadius: 14, tintColor: theme.accent, isInteractive: true)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }
}
