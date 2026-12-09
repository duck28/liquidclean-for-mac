import SwiftUI

public struct AIModelsView: View {
    @ObservedObject var viewModel: AppViewModel
    @State private var sourceFilter: AIToolSource? = nil
    @State private var sortOrder: SortOrder = .size
    @State private var pendingRemoval: [AIModel] = []
    @State private var isRemoving = false
    @State private var message: (text: String, isError: Bool)? = nil

    private let tint = Color(red: 0.55, green: 0.45, blue: 1.0)
    private let tintColors = [Color(red: 0.55, green: 0.45, blue: 1.0), Color(red: 0.25, green: 0.70, blue: 1.0)]

    enum SortOrder: String, CaseIterable, Identifiable {
        case size = "Size"
        case lastUsed = "Last Used"
        case name = "Name"
        var id: String { rawValue }
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            header
            sourceSummary
            toolbar

            if let message {
                messageBanner(message.text, isError: message.isError)
                    .padding(.horizontal, 28)
            }

            if visibleModels.isEmpty {
                emptyView
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(visibleModels) { modelRow($0) }
                    }
                    .padding(.horizontal, 28)
                    .padding(.bottom, 28)
                }
            }
        }
        .onAppear {
            if !viewModel.hasScannedAIModels { viewModel.scanAIModels() }
        }
        .confirmationDialog(removalTitle, isPresented: Binding(
            get: { !pendingRemoval.isEmpty },
            set: { if !$0 { pendingRemoval = [] } }
        )) {
            Button(viewModel.moveToTrashOnly ? "Move to Trash" : "Delete Permanently", role: .destructive) {
                remove(pendingRemoval)
            }
        } message: {
            Text(viewModel.moveToTrashOnly
                 ? "The files go to the Trash, so you can still restore them. Quit the AI app first if the model is loaded."
                 : "The files are deleted permanently. Quit the AI app first if the model is loaded.")
        }
    }

    // MARK: - Data

    private var visibleModels: [AIModel] {
        let filtered = viewModel.aiModels.filter { sourceFilter == nil || $0.source == sourceFilter }
        switch sortOrder {
        case .size: return filtered.sorted { $0.size > $1.size }
        case .lastUsed: return filtered.sorted { ($0.lastUsed ?? .distantPast) > ($1.lastUsed ?? .distantPast) }
        case .name: return filtered.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private var selectedModels: [AIModel] { viewModel.aiModels.filter(\.isSelected) }

    private var removalTitle: String {
        let size = ByteCountFormatter.string(fromByteCount: pendingRemoval.reduce(0) { $0 + $1.size }, countStyle: .file)
        return pendingRemoval.count == 1
            ? "Remove \(pendingRemoval[0].name) (\(size))?"
            : "Remove \(pendingRemoval.count) models (\(size))?"
    }

    private func total(for source: AIToolSource?) -> Int64 {
        viewModel.aiModels.filter { source == nil || $0.source == source }.reduce(0) { $0 + $1.size }
    }

    // MARK: - Header & summary

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text("AI Models")
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .singleLine(minimumScale: 0.75)
                    Text("LOCAL")
                        .font(.system(size: 10, weight: .heavy, design: .rounded))
                        .foregroundStyle(tint)
                        .noWrap()
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(tint.opacity(0.18))
                        .clipShape(Capsule())
                }
                Text("Models downloaded by LM Studio, Ollama, Hermes Agent, Bionic and other local AI tools. Remove the ones you no longer use.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Spacer(minLength: 12)
            GlassButton(viewModel.isScanningAIModels ? "Scanning…" : "Rescan", icon: "arrow.clockwise", style: .secondary) {
                message = nil
                viewModel.scanAIModels()
            }
            .disabled(viewModel.isScanningAIModels)
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
    }

    private var sourceSummary: some View {
        FlowLayout(spacing: 10, rowSpacing: 10) {
            sourceChip(nil, title: "All Tools", icon: "square.stack.3d.up.fill", count: viewModel.aiModels.count)
            ForEach(viewModel.aiSources) { source in
                sourceChip(source, title: source.rawValue, icon: source.iconName,
                           count: viewModel.aiModels.filter { $0.source == source }.count)
            }
        }
        .padding(.horizontal, 28)
    }

    private func sourceChip(_ source: AIToolSource?, title: String, icon: String, count: Int) -> some View {
        let isSelected = sourceFilter == source
        let size = total(for: source)
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) { sourceFilter = source }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .noWrap()
                if size > 0 {
                    SizeBadge(ByteCountFormatter.string(fromByteCount: size, countStyle: .file), fill: Color.white.opacity(0.2))
                } else if source != nil {
                    Text(count == 0 ? "no models" : "\(count)")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.5))
                        .noWrap()
                }
            }
            .fixedSize()
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? .white : .white.opacity(0.7))
            .background {
                if isSelected {
                    Capsule()
                        .fill(LinearGradient(colors: tintColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                        .shadow(color: tint.opacity(0.4), radius: 6)
                } else {
                    Capsule().fill(Color.white.opacity(0.08))
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var toolbar: some View {
        HStack(spacing: 12) {
            Text("\(visibleModels.count) model\(visibleModels.count == 1 ? "" : "s") • \(ByteCountFormatter.string(fromByteCount: total(for: sourceFilter), countStyle: .file))")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .singleLine()

            Spacer(minLength: 8)

            Picker("Sort", selection: $sortOrder) {
                ForEach(SortOrder.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            if !selectedModels.isEmpty {
                GlassButton("Remove \(selectedModels.count)", icon: "trash.fill", style: .destructive) {
                    pendingRemoval = selectedModels
                }
                .disabled(isRemoving)
            }
        }
        .padding(.horizontal, 28)
    }

    // MARK: - Rows

    @ViewBuilder
    private func modelRow(_ model: AIModel) -> some View {
        HStack(spacing: 14) {
            Button {
                viewModel.toggleAIModelSelection(id: model.id)
            } label: {
                Image(systemName: model.isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(model.isSelected ? tint : .white.opacity(0.3))
            }
            .buttonStyle(.plain)

            Image(systemName: model.source.iconName)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(tint)
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(tint.opacity(0.15)))

            VStack(alignment: .leading, spacing: 5) {
                // Publisher only when the full name still fits next to it.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) {
                        modelName(model)
                        if let publisher = model.publisher {
                            Text(publisher)
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.45))
                                .noWrap()
                        }
                    }
                    Text(model.name)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                ViewThatFits(in: .horizontal) {
                    metadata(model, showsLastUsed: true)
                    metadata(model, showsLastUsed: false)
                    HStack(spacing: 6) {
                        tag(model.source.rawValue, highlighted: true)
                        tag(model.format)
                    }
                }
            }
            .layoutPriority(1)
            .help([model.publisher, model.name].compactMap { $0 }.joined(separator: "/") + " — " + model.primaryURL.path)

            Spacer(minLength: 8)

            Text(model.formattedSize)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
                .noWrap()

            rowButton("folder", help: "Reveal in Finder") { model.revealInFinder() }
            rowButton("trash", help: "Remove this model", color: Color(red: 0.95, green: 0.35, blue: 0.35)) {
                pendingRemoval = [model]
            }
            .disabled(isRemoving)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .liquidGlass(cornerRadius: 16, tintColor: tint, isInteractive: true)
        .contextMenu {
            Button("Reveal in Finder") { model.revealInFinder() }
            if let app = model.source.appURL {
                Button("Open \(model.source.rawValue)") { NSWorkspace.shared.open(app) }
            }
            Divider()
            Button("Remove…", role: .destructive) { pendingRemoval = [model] }
        }
    }

    private func modelName(_ model: AIModel) -> some View {
        Text(model.name)
            .font(.system(size: 14, weight: .semibold, design: .rounded))
            .foregroundStyle(.white)
            .noWrap()
    }

    private func metadata(_ model: AIModel, showsLastUsed: Bool) -> some View {
        HStack(spacing: 6) {
            tag(model.source.rawValue, highlighted: true)
            tag(model.format)
            if let p = model.parameters { tag(p) }
            if let q = model.quantization { tag(q) }
            if model.urls.count > 1 { tag("+\(model.urls.count - 1) file\(model.urls.count == 2 ? "" : "s")") }
            if showsLastUsed {
                Text(model.lastUsedText)
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.45))
                    .noWrap()
            }
        }
    }

    private func tag(_ text: String, highlighted: Bool = false) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(highlighted ? tint : .white.opacity(0.7))
            .noWrap()
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background((highlighted ? tint : Color.white).opacity(0.12))
            .clipShape(Capsule())
    }

    private func rowButton(_ icon: String, help: String, color: Color = .white.opacity(0.65), action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13))
                .foregroundStyle(color)
                .padding(8)
                .background(Color.white.opacity(0.08))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func messageBanner(_ text: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? Color.orange : Color(red: 0.20, green: 0.85, blue: 0.55))
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button { message = nil } label: {
                Image(systemName: "xmark").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .liquidGlass(cornerRadius: 12)
    }

    private var emptyView: some View {
        VStack(spacing: 14) {
            Spacer()
            if viewModel.isScanningAIModels {
                ProgressView()
                Text("Looking for local AI models…")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white.opacity(0.7))
            } else {
                Image(systemName: "cpu")
                    .font(.system(size: 44))
                    .foregroundStyle(tint.opacity(0.7))
                Text(sourceFilter == nil ? "No Local AI Models Found" : "No \(sourceFilter!.rawValue) Models")
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .singleLine()
                Text("LiquidClean looks in the model folders of LM Studio, Ollama, Hermes Agent, Bionic, Hugging Face, Jan and GPT4All.")
                    .font(.system(size: 13))
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 400)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func remove(_ models: [AIModel]) {
        isRemoving = true
        pendingRemoval = []
        Task {
            let result = await viewModel.removeAIModels(models)
            let freed = ByteCountFormatter.string(fromByteCount: result.freedBytes, countStyle: .file)
            if result.errors.isEmpty {
                let verb = viewModel.moveToTrashOnly ? "Moved to Trash" : "Removed"
                message = ("\(verb): \(result.removed.count) model\(result.removed.count == 1 ? "" : "s"), \(freed).", false)
            } else {
                message = ("Removed \(result.removed.count), failed \(result.errors.count): " + result.errors.joined(separator: "; "), true)
            }
            isRemoving = false
        }
    }
}
