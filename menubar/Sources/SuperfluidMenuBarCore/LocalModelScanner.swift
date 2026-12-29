import Foundation

public enum LocalModelScanner {
    public static func scan(
        folders: [String],
        extraPaths: [String] = []
    ) -> [LocalDiscoveredModel] {
        var foundByCanonicalPath: [String: LocalDiscoveredModel] = [:]
        let fm = FileManager.default

        for rawFolder in folders {
            let expanded = (rawFolder as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: expanded, isDirectory: &isDir), isDir.boolValue else { continue }
            let rootURL = URL(fileURLWithPath: expanded, isDirectory: true)
            scanDirectory(rootURL, rootFolder: expanded, into: &foundByCanonicalPath)
        }

        for rawPath in extraPaths {
            let expanded = (rawPath as NSString).expandingTildeInPath
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: expanded, isDirectory: &isDir) else { continue }
            let url = URL(fileURLWithPath: expanded, isDirectory: isDir.boolValue)
            if let model = inspectSingleItem(url, rootFolder: url.deletingLastPathComponent().path) {
                foundByCanonicalPath[canonicalKey(for: model.path)] = model
            }
        }

        return foundByCanonicalPath.values.sorted {
            if $0.displayName.localizedCaseInsensitiveCompare($1.displayName) != .orderedSame {
                return $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
            }
            return $0.path < $1.path
        }
    }

    public static func inspectSingleItem(_ url: URL, rootFolder: String) -> LocalDiscoveredModel? {
        let fileName = url.lastPathComponent
        guard !fileName.hasPrefix("._"), !fileName.hasPrefix(".") else { return nil }
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return nil }

        if isDir.boolValue {
            if isMLXDirectory(url) {
                let size = directoryResolvedSizeBytes(url)
                let friendly = friendlyNameForDirectory(url)
                return LocalDiscoveredModel(
                    displayName: friendly,
                    path: url.path,
                    runtime: "mlx",
                    sizeBytes: size,
                    rootFolder: rootFolder,
                    isDirectory: true
                )
            }
            return nil
        }

        let ext = url.pathExtension.lowercased()
        if ext == "base" {
            let size = resolvedFileSizeBytes(url)
            let name = friendlyNameForBaseFile(url)
            return LocalDiscoveredModel(
                displayName: name,
                path: url.path,
                runtime: "basert",
                sizeBytes: size,
                rootFolder: rootFolder,
                isDirectory: false
            )
        }
        if ext == "gguf" {
            // Skip secondary multi-part GGUF shards (`*-00002-of-00003.gguf`, etc.); llama.cpp loads from `00001`.
            let lowerName = fileName.lowercased()
            if let range = lowerName.range(of: #"-000\d\d-of-000\d\d\.gguf$"#, options: .regularExpression),
               !lowerName[range].hasPrefix("-00001-of-") {
                return nil
            }
            let size = resolvedFileSizeBytes(url)
            let name = url.deletingPathExtension().lastPathComponent
            return LocalDiscoveredModel(
                displayName: name,
                path: url.path,
                runtime: "llamacpp",
                sizeBytes: size,
                rootFolder: rootFolder,
                isDirectory: false
            )
        }
        return nil
    }

    private static func scanDirectory(
        _ rootURL: URL,
        rootFolder: String,
        into results: inout [String: LocalDiscoveredModel]
    ) {
        let fm = FileManager.default
        guard let topEntries = try? fm.contentsOfDirectory(
            at: rootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        // Fast path: recognize Hugging Face hub cache folders (`models--<org>--<repo>/snapshots/<rev>`).
        var handledHFDirs: Set<String> = []
        for entry in topEntries where entry.lastPathComponent.hasPrefix("models--") {
            let snapshotsDir = entry.appendingPathComponent("snapshots", isDirectory: true)
            guard let revisions = try? fm.contentsOfDirectory(
                at: snapshotsDir,
                includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles]
            ), !revisions.isEmpty else { continue }

            handledHFDirs.insert(entry.path)
            let friendlyRepo = hfRepoName(from: entry.lastPathComponent)

            // Prefer latest modified snapshot that contains a valid model.
            let sortedRevs = revisions.sorted { lhs, rhs in
                let lDate = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let rDate = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return lDate > rDate
            }

            for revURL in sortedRevs {
                if isMLXDirectory(revURL) {
                    let size = directoryResolvedSizeBytes(revURL)
                    let model = LocalDiscoveredModel(
                        displayName: friendlyRepo,
                        path: revURL.path,
                        runtime: "mlx",
                        sizeBytes: size,
                        rootFolder: rootFolder,
                        isDirectory: true
                    )
                    results[canonicalKey(for: revURL.path)] = model
                    break
                }
                // Also support HF cached .gguf or .base snapshots.
                if let files = try? fm.contentsOfDirectory(at: revURL, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) {
                    var matchedInRev = false
                    for file in files {
                        let ext = file.pathExtension.lowercased()
                        if ext == "gguf" || ext == "base" {
                            let runtime = ext == "gguf" ? "llamacpp" : "basert"
                            let label = "\(friendlyRepo) (\(file.lastPathComponent))"
                            let model = LocalDiscoveredModel(
                                displayName: label,
                                path: file.path,
                                runtime: runtime,
                                sizeBytes: resolvedFileSizeBytes(file),
                                rootFolder: rootFolder,
                                isDirectory: false
                            )
                            results[canonicalKey(for: file.path)] = model
                            matchedInRev = true
                        }
                    }
                    if matchedInRev { break }
                }
            }
        }

        // General bounded-depth recursive traversal (skips blobs/, .locks/, .src/, and already-handled HF repos).
        walkRecursive(
            url: rootURL,
            rootFolder: rootFolder,
            depth: 0,
            maxDepth: 5,
            skipPaths: handledHFDirs,
            into: &results
        )
    }

    private static func walkRecursive(
        url: URL,
        rootFolder: String,
        depth: Int,
        maxDepth: Int,
        skipPaths: Set<String>,
        into results: inout [String: LocalDiscoveredModel]
    ) {
        guard depth <= maxDepth else { return }
        if skipPaths.contains(url.path) { return }

        let name = url.lastPathComponent
        if depth > 0 && (name == "blobs" || name == ".locks" || name == ".src" || name.hasPrefix(".")) {
            return
        }

        if depth > 0 && isMLXDirectory(url) {
            let model = LocalDiscoveredModel(
                displayName: friendlyNameForDirectory(url),
                path: url.path,
                runtime: "mlx",
                sizeBytes: directoryResolvedSizeBytes(url),
                rootFolder: rootFolder,
                isDirectory: true
            )
            results[canonicalKey(for: url.path)] = model
            return
        }

        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for child in children {
            if skipPaths.contains(child.path) { continue }
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: child.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                walkRecursive(
                    url: child,
                    rootFolder: rootFolder,
                    depth: depth + 1,
                    maxDepth: maxDepth,
                    skipPaths: skipPaths,
                    into: &results
                )
            } else {
                let ext = child.pathExtension.lowercased()
                if ext == "base" || ext == "gguf",
                   let model = inspectSingleItem(child, rootFolder: rootFolder) {
                    results[canonicalKey(for: model.path)] = model
                }
            }
        }
    }

    /// An MLX model directory contains `config.json` and at least one `*.safetensors` file.
    public static func isMLXDirectory(_ url: URL) -> Bool {
        let fm = FileManager.default
        let configURL = url.appendingPathComponent("config.json")
        guard fm.fileExists(atPath: configURL.path) else { return false }
        guard let entries = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]) else {
            return false
        }
        return entries.contains { $0.pathExtension.lowercased() == "safetensors" }
    }

    /// Computes true byte size of a file, resolving symlinks (essential for HF cache snapshots).
    public static func resolvedFileSizeBytes(_ url: URL) -> Int64 {
        let resolved = url.resolvingSymlinksInPath()
        if let values = try? resolved.resourceValues(forKeys: [.fileSizeKey]),
           let size = values.fileSize {
            return Int64(size)
        }
        var st = stat()
        if stat(resolved.path, &st) == 0 {
            return Int64(st.st_size)
        }
        return 0
    }

    /// Sums true symlink-resolved file sizes for all regular files inside a model directory.
    public static func directoryResolvedSizeBytes(_ directoryURL: URL) -> Int64 {
        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
            options: [.skipsHiddenFiles]
        ) else {
            return 0
        }
        var total: Int64 = 0
        var seenResolvedPaths: Set<String> = []
        for entry in entries {
            let resolved = entry.resolvingSymlinksInPath()
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: resolved.path, isDirectory: &isDir) else { continue }
            if isDir.boolValue {
                total += directoryResolvedSizeBytes(entry)
            } else if seenResolvedPaths.insert(resolved.path).inserted {
                total += resolvedFileSizeBytes(resolved)
            }
        }
        return total
    }

    public static func hfRepoName(from folderName: String) -> String {
        guard folderName.hasPrefix("models--") else { return folderName }
        let stripped = String(folderName.dropFirst("models--".count))
        let parts = stripped.components(separatedBy: "--")
        if parts.count >= 2 {
            return "\(parts[0])/\(parts.dropFirst().joined(separator: "--"))"
        }
        return stripped
    }

    private static func friendlyNameForDirectory(_ url: URL) -> String {
        let components = url.pathComponents
        if let modelsIdx = components.lastIndex(where: { $0.hasPrefix("models--") }) {
            return hfRepoName(from: components[modelsIdx])
        }
        return url.lastPathComponent
    }

    private static func friendlyNameForBaseFile(_ url: URL) -> String {
        // BaseRT cache layout: .../baseRT/models/<org>/<model>/<quant>/model.base
        let file = url.lastPathComponent
        if file == "model.base" {
            let quant = url.deletingLastPathComponent().lastPathComponent
            let modelDir = url.deletingLastPathComponent().deletingLastPathComponent()
            let orgDir = modelDir.deletingLastPathComponent()
            if !orgDir.lastPathComponent.isEmpty && orgDir.lastPathComponent != "models" {
                return "\(orgDir.lastPathComponent)/\(modelDir.lastPathComponent):\(quant)"
            }
            return "\(modelDir.lastPathComponent):\(quant)"
        }
        return url.deletingPathExtension().lastPathComponent
    }

    private static func canonicalKey(for path: String) -> String {
        URL(fileURLWithPath: path).resolvingSymlinksInPath().standardizedFileURL.path
    }
}
