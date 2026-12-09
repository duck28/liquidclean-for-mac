import Foundation
import AppKit

/// A local AI tool whose downloaded models LiquidClean can list.
public enum AIToolSource: String, CaseIterable, Identifiable, Sendable {
    case lmStudio = "LM Studio"
    case ollama = "Ollama"
    case hermes = "Hermes Agent"
    case bionic = "Bionic"
    case huggingFace = "Hugging Face"
    case jan = "Jan"
    case gpt4all = "GPT4All"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .lmStudio: return "cube.box.fill"
        case .ollama: return "pawprint.fill"
        case .hermes: return "bolt.horizontal.fill"
        case .bionic: return "brain.head.profile"
        case .huggingFace: return "face.smiling.inverse"
        case .jan: return "bubble.left.and.text.bubble.right.fill"
        case .gpt4all: return "sparkle"
        }
    }

    /// Folders the tool stores models in, relative to the home folder, most common first.
    var modelRoots: [String] {
        switch self {
        case .lmStudio: return [".lmstudio/models", ".cache/lm-studio/models"]
        case .ollama: return [".ollama/models"]
        case .hermes: return [".hermes/models"]
        case .bionic: return [".bionic/models", "Library/Application Support/Bionic/models"]
        case .huggingFace: return [".cache/huggingface/hub"]
        case .jan: return ["jan/models", "Library/Application Support/Jan/data/models"]
        case .gpt4all: return ["Library/Application Support/nomic.ai/GPT4All"]
        }
    }

    var appNames: [String] {
        switch self {
        case .lmStudio: return ["LM Studio.app"]
        case .ollama: return ["Ollama.app"]
        case .hermes: return ["Hermes.app"]
        case .bionic: return ["Bionic.app"]
        case .huggingFace: return []
        case .jan: return ["Jan.app"]
        case .gpt4all: return ["GPT4All.app", "gpt4all/bin/gpt4all.app"]
        }
    }

    public var appURL: URL? {
        for name in appNames {
            for base in ["/Applications", NSHomeDirectory() + "/Applications"] {
                let url = URL(fileURLWithPath: base).appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: url.path) { return url }
            }
        }
        return nil
    }
}

public struct AIModel: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let publisher: String?
    public let source: AIToolSource
    /// Everything that belongs to the model and is removed with it.
    public let urls: [URL]
    public let size: Int64
    public let format: String
    public let quantization: String?
    public let parameters: String?
    public let lastUsed: Date?
    /// For Ollama: the name:tag used by `ollama rm`.
    public let ollamaTag: String?
    public var isSelected: Bool = false

    public var primaryURL: URL { urls[0] }

    public var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    public var lastUsedText: String {
        guard let lastUsed else { return "Never used" }
        return "Used " + lastUsed.formatted(.relative(presentation: .named))
    }

    public func revealInFinder() {
        NSWorkspace.shared.activateFileViewerSelecting([primaryURL])
    }
}

public final class AIModelScanner: @unchecked Sendable {
    public static let shared = AIModelScanner()

    private let fm = FileManager.default
    private let home = URL(fileURLWithPath: NSHomeDirectory())
    private static let modelExtensions: Set<String> = ["gguf", "safetensors", "bin", "mlx", "npz", "onnx", "pt", "pth", "ckpt", "mlmodel", "mlpackage", "llamafile"]

    public init() {}

    /// Tools with a model folder or an installed app.
    public func detectedSources() -> [AIToolSource] {
        AIToolSource.allCases.filter { source in
            source.appURL != nil || source.modelRoots.contains { fm.fileExists(atPath: home.appendingPathComponent($0).path) }
        }
    }

    public func scanAll() async -> [AIModel] {
        await Task.detached(priority: .userInitiated) {
            var models: [AIModel] = []
            var seenPaths = Set<String>()
            for source in AIToolSource.allCases {
                for model in self.scan(source) {
                    // Tools can share one folder: list each model once.
                    let key = model.primaryURL.resolvingSymlinksInPath().path
                    if seenPaths.insert(key).inserted { models.append(model) }
                }
            }
            return models.sorted { $0.size > $1.size }
        }.value
    }

    private func scan(_ source: AIToolSource) -> [AIModel] {
        source.modelRoots.flatMap { relative -> [AIModel] in
            let root = home.appendingPathComponent(relative)
            guard isDirectory(root) else { return [] }
            switch source {
            case .ollama: return scanOllama(root: root)
            case .huggingFace: return scanHuggingFace(root: root)
            case .hermes, .gpt4all: return scanFlatFiles(root: root, source: source)
            case .lmStudio, .bionic, .jan: return scanPublisherFolders(root: root, source: source)
            }
        }
    }

    // MARK: - LM Studio style: <root>/<publisher>/<model>/files

    private func scanPublisherFolders(root: URL, source: AIToolSource) -> [AIModel] {
        var models: [AIModel] = []
        for entry in children(of: root) {
            if isDirectory(entry) {
                let inner = children(of: entry)
                let hasDirectModelFiles = inner.contains { isModelFile($0) }
                if hasDirectModelFiles {
                    // <root>/<model>/files (Jan, or LM Studio without publisher)
                    models.append(makeModel(urls: [entry], name: entry.lastPathComponent, publisher: nil, source: source))
                } else {
                    for modelDir in inner where isDirectory(modelDir) && containsModelFile(modelDir) {
                        models.append(makeModel(urls: [modelDir], name: modelDir.lastPathComponent, publisher: entry.lastPathComponent, source: source))
                    }
                }
            } else if isModelFile(entry) {
                models.append(makeModel(urls: [entry], name: entry.deletingPathExtension().lastPathComponent, publisher: nil, source: source))
            }
        }
        return models
    }

    // MARK: - Hermes / GPT4All: model files at the top level, extras (mmproj …) beside them or in assets/

    private func scanFlatFiles(root: URL, source: AIToolSource) -> [AIModel] {
        let top = children(of: root).filter { isModelFile($0) }
        let assets = children(of: root.appendingPathComponent("assets")).filter { isModelFile($0) }
        var claimed = Set<URL>()

        return top.compactMap { file -> AIModel? in
            let base = file.deletingPathExtension().lastPathComponent
            if base.lowercased().hasPrefix("mmproj") || claimed.contains(file) { return nil }
            let stem = Self.modelStem(base)
            let extras = (assets + top).filter { other in
                guard other != file, !claimed.contains(other) else { return false }
                let otherBase = other.deletingPathExtension().lastPathComponent
                // Companion files in assets/ named after the model (adapters, corrections)
                if assets.contains(other) && otherBase.hasPrefix(base) { return true }
                // Vision projectors: mmproj-<same model>-<other precision>
                guard otherBase.lowercased().hasPrefix("mmproj") else { return false }
                let otherStem = Self.modelStem(otherBase.replacingOccurrences(of: "mmproj-", with: "", options: .caseInsensitive))
                return otherStem == stem
            }
            extras.forEach { claimed.insert($0) }
            return makeModel(urls: [file] + extras, name: base, publisher: nil, source: source)
        }
    }

    /// "Qwen3.6-35B-A3B-UD-Q4_K_M" and "mmproj-Qwen3.6-35B-A3B-BF16" share the stem "qwen3.6-35b-a3b".
    private static func modelStem(_ name: String) -> String {
        let lower = name.lowercased()
        let markers = ["-ud-", "-q2", "-q3", "-q4", "-q5", "-q6", "-q8", "-iq", "-bf16", "-f16", "-f32", "-fp16", "-mlx", "-gguf"]
        let cut = markers.compactMap { lower.range(of: $0)?.lowerBound }.min()
        return cut.map { String(lower[..<$0]) } ?? lower
    }

    // MARK: - Hugging Face cache: hub/models--org--name

    private func scanHuggingFace(root: URL) -> [AIModel] {
        children(of: root).compactMap { dir in
            let folder = dir.lastPathComponent
            guard isDirectory(dir), folder.hasPrefix("models--") else { return nil }
            let parts = folder.dropFirst("models--".count).components(separatedBy: "--")
            let name = parts.last ?? folder
            let publisher = parts.count > 1 ? parts.dropLast().joined(separator: "/") : nil
            return makeModel(urls: [dir], name: name, publisher: publisher, source: .huggingFace)
        }
    }

    // MARK: - Ollama: manifests/<registry>/<namespace>/<model>/<tag> → blobs/sha256-…

    private struct OllamaManifest: Decodable {
        struct Layer: Decodable { let digest: String; let size: Int64; let mediaType: String? }
        let config: Layer?
        let layers: [Layer]
    }

    private func scanOllama(root: URL) -> [AIModel] {
        let blobs = root.appendingPathComponent("blobs")
        var manifests: [(url: URL, tag: String, manifest: OllamaManifest)] = []

        for folder in ["manifests", "manifests-v2"] {
            let base = root.appendingPathComponent(folder)
            guard let walker = fm.enumerator(at: base, includingPropertiesForKeys: [.isRegularFileKey]) else { continue }
            for case let file as URL in walker {
                guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                      let data = try? Data(contentsOf: file),
                      let manifest = try? JSONDecoder().decode(OllamaManifest.self, from: data) else { continue }
                // registry/namespace/model/tag → "model:tag", or "namespace/model:tag" outside "library"
                let parts = file.path.replacingOccurrences(of: base.path + "/", with: "").components(separatedBy: "/")
                guard parts.count >= 3 else { continue }
                let tag = parts[parts.count - 1]
                let model = parts[parts.count - 2]
                let namespace = parts.count >= 4 ? parts[parts.count - 3] : "library"
                let fullName = (namespace == "library" ? model : "\(namespace)/\(model)") + ":" + tag
                manifests.append((file, fullName, manifest))
            }
        }

        // A blob shared by several tags only frees space when the last tag using it is removed.
        var useCount: [String: Int] = [:]
        for entry in manifests {
            for digest in Set(entry.manifest.layers.map(\.digest) + [entry.manifest.config?.digest].compactMap { $0 }) {
                useCount[digest, default: 0] += 1
            }
        }

        return manifests.map { entry in
            let layers = entry.manifest.layers + [entry.manifest.config].compactMap { $0 }
            let blobURLs = layers.map { blobs.appendingPathComponent($0.digest.replacingOccurrences(of: ":", with: "-")) }
            let exclusive = layers.filter { useCount[$0.digest] == 1 }
            let size = exclusive.reduce(Int64(0)) { $0 + $1.size }
            let modelLayer = entry.manifest.layers.first { $0.mediaType?.contains("model") == true }
            let modelBlob = modelLayer.map { blobs.appendingPathComponent($0.digest.replacingOccurrences(of: ":", with: "-")) }
            let name = entry.tag
            return AIModel(
                id: "ollama:" + entry.tag,
                name: name,
                publisher: nil,
                source: .ollama,
                urls: [entry.url] + blobURLs.filter { fm.fileExists(atPath: $0.path) },
                size: size,
                format: "GGUF",
                quantization: Self.quantization(in: name),
                parameters: Self.parameters(in: name),
                lastUsed: modelBlob.flatMap(lastAccess) ?? lastAccess(entry.url),
                ollamaTag: entry.tag
            )
        }
    }

    // MARK: - Building models

    private func makeModel(urls: [URL], name: String, publisher: String?, source: AIToolSource) -> AIModel {
        let size = urls.reduce(Int64(0)) { $0 + allocatedSize(of: $1) }
        let files = urls.flatMap { modelFiles(in: $0) }
        let lastUsed = files.compactMap(lastAccess).max() ?? urls.compactMap(lastAccess).max()
        let label = ([publisher, name].compactMap { $0 }).joined(separator: "/")
        return AIModel(
            id: source.rawValue + ":" + urls[0].path,
            name: name,
            publisher: publisher,
            source: source,
            urls: urls,
            size: size,
            format: Self.format(of: files, name: label),
            quantization: Self.quantization(in: label),
            parameters: Self.parameters(in: label),
            lastUsed: lastUsed,
            ollamaTag: nil
        )
    }

    private static func format(of files: [URL], name: String) -> String {
        let exts = Set(files.map { $0.pathExtension.lowercased() })
        if exts.contains("gguf") { return "GGUF" }
        if name.lowercased().contains("mlx") { return "MLX" }
        if exts.contains("safetensors") { return "Safetensors" }
        if exts.contains("onnx") { return "ONNX" }
        if exts.contains("mlmodel") || exts.contains("mlpackage") { return "Core ML" }
        return exts.first?.uppercased() ?? "Model"
    }

    static func quantization(in name: String) -> String? {
        let patterns = [#"(?i)\b(I?Q\d(?:_[A-Z0-9]+)*)\b"#, #"(?i)\b(\d{1,2})[-_ ]?bit\b"#, #"(?i)\b(BF16|FP16|F16|FP32|F32|FP8|INT8|INT4)\b"#]
        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern),
                  let match = regex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
                  let range = Range(match.range(at: 1), in: name) else { continue }
            let value = String(name[range]).uppercased()
            return pattern.contains("bit") ? "\(value)-bit" : value
        }
        return nil
    }

    static func parameters(in name: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: #"(?i)(?<![A-Za-z0-9.])(\d+(?:\.\d+)?)\s?([BM])(?![A-Za-z0-9])"#),
              let match = regex.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)),
              let n = Range(match.range(at: 1), in: name),
              let unit = Range(match.range(at: 2), in: name) else { return nil }
        return name[n] + name[unit].uppercased()
    }

    // MARK: - Removing

    public struct RemovalResult: Sendable {
        public let removed: [String]
        public let freedBytes: Int64
        public let errors: [String]
    }

    public func remove(_ models: [AIModel], moveToTrash: Bool) async -> RemovalResult {
        await Task.detached(priority: .userInitiated) {
            var removed: [String] = []
            var freed: Int64 = 0
            var errors: [String] = []
            for model in models {
                do {
                    if model.source == .ollama, let tag = model.ollamaTag {
                        try self.removeOllama(model, tag: tag, moveToTrash: moveToTrash)
                    } else {
                        for url in model.urls where self.fm.fileExists(atPath: url.path) {
                            try self.delete(url, moveToTrash: moveToTrash)
                        }
                    }
                    removed.append(model.id)
                    freed += model.size
                } catch {
                    errors.append("\(model.name): \(error.localizedDescription)")
                }
            }
            return RemovalResult(removed: removed, freedBytes: freed, errors: errors)
        }.value
    }

    /// Prefers `ollama rm`, which keeps Ollama's own bookkeeping right; falls back to removing
    /// the manifest and the blobs no other model uses.
    private func removeOllama(_ model: AIModel, tag: String, moveToTrash: Bool) throws {
        if let cli = ollamaCLI() {
            let process = Process()
            process.executableURL = cli
            process.arguments = ["rm", tag]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try process.run()
            process.waitUntilExit()
            if process.terminationStatus == 0 { return }
        }
        let others = scanOllama(root: home.appendingPathComponent(".ollama/models")).filter { $0.id != model.id }
        let stillUsed = Set(others.flatMap { $0.urls.map(\.path) })
        for url in model.urls where !stillUsed.contains(url.path) && fm.fileExists(atPath: url.path) {
            try delete(url, moveToTrash: moveToTrash)
        }
    }

    private func ollamaCLI() -> URL? {
        ["/usr/local/bin/ollama", "/opt/homebrew/bin/ollama", "/Applications/Ollama.app/Contents/Resources/ollama"]
            .map { URL(fileURLWithPath: $0) }
            .first { fm.isExecutableFile(atPath: $0.path) }
    }

    private func delete(_ url: URL, moveToTrash: Bool) throws {
        // Only ever touch files inside a known model folder.
        let path = url.resolvingSymlinksInPath().path
        let allowed = AIToolSource.allCases.flatMap(\.modelRoots).map { home.appendingPathComponent($0).resolvingSymlinksInPath().path + "/" }
        guard allowed.contains(where: { path.hasPrefix($0) }) else {
            throw CocoaError(.fileWriteNoPermission, userInfo: [NSFilePathErrorKey: path])
        }
        if moveToTrash {
            try fm.trashItem(at: url, resultingItemURL: nil)
        } else {
            try fm.removeItem(at: url)
        }
    }

    // MARK: - File helpers

    private func children(of url: URL) -> [URL] {
        (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])) ?? []
    }

    private func isDirectory(_ url: URL) -> Bool {
        var dir: ObjCBool = false
        return fm.fileExists(atPath: url.path, isDirectory: &dir) && dir.boolValue
    }

    private func isModelFile(_ url: URL) -> Bool {
        Self.modelExtensions.contains(url.pathExtension.lowercased()) && !isDirectory(url)
    }

    private func containsModelFile(_ dir: URL) -> Bool {
        !modelFiles(in: dir).isEmpty
    }

    private func modelFiles(in url: URL) -> [URL] {
        guard isDirectory(url) else { return isModelFile(url) ? [url] : [] }
        guard let walker = fm.enumerator(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else { return [] }
        return walker.compactMap { $0 as? URL }.filter { Self.modelExtensions.contains($0.pathExtension.lowercased()) }
    }

    private func lastAccess(_ url: URL) -> Date? {
        let values = try? url.resourceValues(forKeys: [.contentAccessDateKey, .contentModificationDateKey])
        return values?.contentAccessDate ?? values?.contentModificationDate
    }

    private func allocatedSize(of url: URL) -> Int64 {
        let keys: Set<URLResourceKey> = [.totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .isRegularFileKey]
        guard isDirectory(url) else {
            let v = try? url.resourceValues(forKeys: keys)
            return Int64(v?.totalFileAllocatedSize ?? v?.fileAllocatedSize ?? 0)
        }
        guard let walker = fm.enumerator(at: url, includingPropertiesForKeys: Array(keys)) else { return 0 }
        var total: Int64 = 0
        for case let file as URL in walker {
            guard let v = try? file.resourceValues(forKeys: keys), v.isRegularFile == true else { continue }
            total += Int64(v.totalFileAllocatedSize ?? v.fileAllocatedSize ?? 0)
        }
        return total
    }
}
