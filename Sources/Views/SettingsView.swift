import SwiftUI

public struct SettingsView: View {
    @ObservedObject var viewModel: AppViewModel
    @ObservedObject private var updater = UpdateChecker.shared
    @AppStorage(AppTheme.storageKey) private var themeRaw: String = AppTheme.liquid.rawValue
    
    private var theme: AppTheme { AppTheme(rawValue: themeRaw) ?? .liquid }
    
    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                // Header
                VStack(alignment: .leading, spacing: 4) {
                    Text("Settings & Safety")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .singleLine(minimumScale: 0.75)
                    
                    Text("Configure cleanup safeguards, disk inspection preferences, and learn about the open-source architecture.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .padding(.top, 24)
                
                // Safety Safeguards
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Cleanup Safeguards")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Button("Relaunch Setup Assistant") {
                            viewModel.relaunchOnboarding()
                        }
                        .buttonStyle(.plain)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(theme.accent)
                    }
                    
                    Toggle(isOn: $viewModel.moveToTrashOnly) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Move removed files to Trash (Recommended)")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                            Text("Provides a safe recovery net so you can restore any files if needed.")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    .toggleStyle(.switch)
                    .onChange(of: viewModel.moveToTrashOnly) { _, val in
                        UserDefaults.standard.set(val, forKey: "moveToTrashOnly")
                    }
                    
                    Divider().background(Color.white.opacity(0.1))
                    
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Built-in Whitelist Protection")
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white)
                            Text("Strictly prohibits scanning or deleting ~/.ssh, Keychains, Photos library, iCloud files, and macOS system binaries.")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                        Spacer()
                        Text("Active (Protected)")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(red: 0.20, green: 0.85, blue: 0.55))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color(red: 0.20, green: 0.85, blue: 0.55).opacity(0.15))
                            .clipShape(Capsule())
                    }
                }
                .padding(20)
                .liquidGlass(cornerRadius: 18)
                
                appearanceSection
                
                updatesSection
                
                // Full Disk Access & Zero Developer Account Cost Note
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.shield.fill")
                            .foregroundStyle(Color(red: 0.0, green: 0.85, blue: 0.95))
                        Text("Zero Paid Account Required & Full Disk Access")
                            .font(.system(size: 16, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    
                    Text("LiquidClean is 100% free and open-source. Because it does not require a paid $99/year Apple Developer membership, it uses standard ad-hoc local code signing (`codesign -s -`). To allow scanning protected system caches and user trash, you can optionally grant Full Disk Access in **System Settings → Privacy & Security → Full Disk Access**.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.7))
                        .lineSpacing(3)
                    
                    Button("Open Privacy Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Color(red: 0.0, green: 0.85, blue: 0.95))
                }
                .padding(20)
                .liquidGlass(cornerRadius: 18, tintColor: Color(red: 0.0, green: 0.85, blue: 0.95))
                
                // About LiquidClean
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(LinearGradient(colors: theme.accentColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                                .frame(width: 44, height: 44)
                            Image(systemName: "drop.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.white)
                        }
                        
                        VStack(alignment: .leading, spacing: 2) {
                            Text("LiquidClean for macOS")
                                .font(.system(size: 16, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                            Text("Version \(UpdateChecker.currentVersion) • Free & Open Source (MIT License)")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.55))
                        }
                    }
                    
                    Text("Designed with native Swift and SwiftUI, bringing CleanMyMac's gorgeous fluid liquid glass aesthetics and essential maintenance tools to the open-source community.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .padding(20)
                .liquidGlass(cornerRadius: 18)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 36)
        }
    }
    
    // MARK: - Appearance
    
    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Appearance")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Text("Colours of the liquid background, buttons and highlights.")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.55))
            
            HStack(spacing: 12) {
                ForEach(AppTheme.allCases) { option in
                    themeSwatch(option)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlass(cornerRadius: 18, tintColor: theme.accent)
    }
    
    private func themeSwatch(_ option: AppTheme) -> some View {
        let isSelected = option == theme
        return Button {
            withAnimation(.easeInOut(duration: 0.4)) { themeRaw = option.rawValue }
        } label: {
            VStack(spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(LinearGradient(colors: option.baseColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                    Circle().fill(option.blobColors[0].opacity(0.75)).frame(width: 34).blur(radius: 10).offset(x: -14, y: -8)
                    Circle().fill(option.blobColors[1].opacity(0.75)).frame(width: 30).blur(radius: 10).offset(x: 16, y: 8)
                    Circle().fill(option.blobColors[2].opacity(0.6)).frame(width: 20).blur(radius: 8).offset(x: 12, y: -12)
                }
                .frame(width: 84, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(isSelected ? Color.white : Color.white.opacity(0.15), lineWidth: isSelected ? 2 : 1)
                }
                Text(option.displayName)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.65))
                    .noWrap()
            }
        }
        .buttonStyle(.plain)
        .help("\(option.displayName) theme")
    }
    
    // MARK: - Updates
    
    private var updatesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Updates")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                Spacer()
                Button(updater.state == .checking ? "Checking…" : "Check Now") {
                    Task { await updater.check() }
                }
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(theme.accent)
                .disabled(updater.state == .checking)
            }
            
            Toggle(isOn: $updater.automaticallyChecks) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Check for updates automatically")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white)
                    Text("Once a day, LiquidClean asks GitHub Releases (\(UpdateChecker.repository)) for a newer version. Nothing is installed without you.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .toggleStyle(.switch)
            
            Divider().background(Color.white.opacity(0.1))
            
            if let release = updater.availableUpdate {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle.fill").foregroundStyle(theme.accent)
                        Text("LiquidClean \(release.version) is available")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white)
                            .singleLine()
                        Text("You have \(UpdateChecker.currentVersion)")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                            .noWrap()
                    }
                    if !release.notes.isEmpty {
                        ScrollView {
                            Text(release.notes)
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.7))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                        }
                        .frame(maxHeight: 120)
                    }
                    HStack(spacing: 12) {
                        GlassButton("Download", icon: "arrow.down.circle") { updater.download(release) }
                        GlassButton("Release Notes", icon: "doc.text", style: .secondary) { updater.openReleasePage(release) }
                        Button("Skip This Version") { updater.skip(release) }
                            .buttonStyle(.plain)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            } else {
                HStack(spacing: 8) {
                    switch updater.state {
                    case .checking:
                        ProgressView().controlSize(.small)
                        Text("Checking GitHub Releases…")
                    case .failed(let message):
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                        Text("Update check failed: \(message)")
                    default:
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(Color(red: 0.20, green: 0.85, blue: 0.55))
                        Text(updater.lastChecked == nil
                             ? "Version \(UpdateChecker.currentVersion). Not checked yet."
                             : "Version \(UpdateChecker.currentVersion) is the latest. Last checked \(updater.lastChecked!.formatted(.relative(presentation: .named))).")
                    }
                }
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.75))
            }
        }
        .padding(20)
        .liquidGlass(cornerRadius: 18)
    }
}
