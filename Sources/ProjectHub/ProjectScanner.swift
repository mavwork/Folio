import Foundation

struct ProjectScanner: Sendable {
    static let ignoredDirectories: Set<String> = [
        "node_modules", ".git", ".svn", ".hg",
        ".build", "DerivedData", ".swiftpm",
        "venv", ".venv", "env", "site-packages", "__pycache__", ".pytest_cache", ".mypy_cache",
        "target", ".next", ".nuxt", "dist", "out",
        "Pods", ".gradle", ".cache", "coverage", ".turbo",
        ".Trash", "mod"
    ]

    static let macSystemHomeExclusions: Set<String> = [
        "Library", "Applications", "Movies", "Music", "Pictures", "Public",
        "iCloud Drive (Archive)"
    ]

    static let projectRootIndicators: [String] = [
        ".git", "Package.swift", "package.json", "Cargo.toml",
        "pyproject.toml", "requirements.txt", "go.mod", "Gemfile",
        "pom.xml", "build.gradle", "pubspec.yaml", "Dockerfile",
        "docker-compose.yml", "Makefile", "CMakeLists.txt"
    ]

    static let stackMarkers: [(file: String, label: String)] = [
        ("Package.swift", "Swift"),
        ("package.json", "Node.js"),
        ("tsconfig.json", "TS"),
        ("pyproject.toml", "Python"),
        ("requirements.txt", "Python"),
        ("Cargo.toml", "Rust"),
        ("go.mod", "Go"),
        ("Gemfile", "Ruby"),
        ("pom.xml", "Java"),
        ("build.gradle", "Gradle"),
        ("Dockerfile", "Docker"),
        ("docker-compose.yml", "Docker"),
        ("Makefile", "Make"),
        (".git", "Git"),
        ("Podfile", "CocoaPods"),
        ("pubspec.yaml", "Flutter")
    ]

    static var cacheFileURL: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport
            .appendingPathComponent("ProjectHub", isDirectory: true)
            .appendingPathComponent("cache.json")
    }

    static func loadCache() -> CachedScanSnapshot? {
        guard let data = try? Data(contentsOf: cacheFileURL) else { return nil }
        return try? JSONDecoder().decode(CachedScanSnapshot.self, from: data)
    }

    static func saveCache(roots: [URL], projects: [ProjectItem]) {
        let dir = cacheFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let snapshot = CachedScanSnapshot(
            scannedAt: Date(),
            roots: roots.map(\.path),
            projects: projects
        )
        if let data = try? JSONEncoder().encode(snapshot) {
            try? data.write(to: cacheFileURL, options: .atomic)
        }
    }

    /// Discovers all user project root folders across the Mac home directory.
    static func discoverMacProjectRoots() -> [URL] {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.standardizedFileURL
        var roots: [URL] = []
        var seen: Set<String> = []

        func appendIfValid(_ url: URL) {
            let std = url.standardizedFileURL
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: std.path, isDirectory: &isDir), isDir.boolValue else { return }
            if seen.insert(std.path).inserted {
                roots.append(std)
            }
        }

        // 1. Scan all visible top-level folders in ~ (excluding macOS system folders)
        if let topItems = try? fm.contentsOfDirectory(
            at: home,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles]
        ) {
            for item in topItems {
                let name = item.lastPathComponent
                if macSystemHomeExclusions.contains(name) || ignoredDirectories.contains(name) {
                    continue
                }
                guard let vals = try? item.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey]),
                      vals.isDirectory == true, vals.isPackage != true else {
                    continue
                }
                appendIfValid(item)
            }
        }

        // 2. Also include Antigravity scratch folder if present
        let scratch = home.appendingPathComponent(".gemini/antigravity/scratch")
        appendIfValid(scratch)

        return roots.sorted { $0.lastPathComponent.localizedCaseInsensitiveCompare($1.lastPathComponent) == .orderedAscending }
    }

    func scanRoots(_ roots: [URL], ignoreBuildFolders: Bool) async -> [ProjectItem] {
        await Task.detached(priority: .userInitiated) {
            var projectTargets: [(projectURL: URL, rootURL: URL)] = []
            var seenPaths: Set<String> = []
            let fm = FileManager.default

            for root in roots {
                let standardizedRoot = root.standardizedFileURL
                guard fm.fileExists(atPath: standardizedRoot.path) else { continue }

                let discovered = discoverProjects(in: standardizedRoot, maxDepth: 2, fileManager: fm)
                for dir in discovered {
                    let std = dir.standardizedFileURL
                    if seenPaths.insert(std.path).inserted {
                        projectTargets.append((std, standardizedRoot))
                    }
                }
            }

            return await withTaskGroup(of: ProjectItem?.self) { group in
                for target in projectTargets {
                    group.addTask {
                        scanProject(at: target.projectURL, rootURL: target.rootURL, ignoreBuildFolders: ignoreBuildFolders)
                    }
                }

                var results: [ProjectItem] = []
                for await item in group {
                    if let item, item.fileCount > 0 || !item.detectedStack.isEmpty {
                        results.append(item)
                    }
                }
                return results
            }
        }.value
    }

    private func discoverProjects(in root: URL, maxDepth: Int, fileManager: FileManager) -> [URL] {
        // If the root itself is clearly a project, treat it as a single project
        if isSingleProjectRoot(root, fileManager: fileManager) {
            return [root]
        }

        let childDirs = immediateProjectDirectories(in: root, fileManager: fileManager)
        if childDirs.isEmpty {
            return [root]
        }

        // Container directories like Desktop, Documents, Downloads, Projects, scratch:
        // inspect children up to maxDepth to find nested projects cleanly.
        var found: [URL] = []
        for child in childDirs {
            if isSingleProjectRoot(child, fileManager: fileManager) || maxDepth <= 1 {
                found.append(child)
            } else {
                let grandChildren = immediateProjectDirectories(in: child, fileManager: fileManager)
                let nestedProjects = grandChildren.filter { isSingleProjectRoot($0, fileManager: fileManager) }
                if !nestedProjects.isEmpty {
                    found.append(contentsOf: nestedProjects)
                } else {
                    found.append(child)
                }
            }
        }
        return found
    }

    private func isSingleProjectRoot(_ url: URL, fileManager: FileManager) -> Bool {
        for indicator in Self.projectRootIndicators {
            if fileManager.fileExists(atPath: url.appendingPathComponent(indicator).path) {
                return true
            }
        }
        if let top = try? fileManager.contentsOfDirectory(atPath: url.path) {
            if top.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }) {
                return true
            }
        }
        return false
    }

    private func immediateProjectDirectories(in root: URL, fileManager: FileManager) -> [URL] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .isPackageKey, .isHiddenKey]
        guard let contents = try? fileManager.contentsOfDirectory(
            at: root,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return contents.filter { url in
            guard let values = try? url.resourceValues(forKeys: Set(keys)) else { return false }
            let isDir = values.isDirectory ?? false
            let isPackage = values.isPackage ?? false
            if !isDir || isPackage { return false }
            if Self.ignoredDirectories.contains(url.lastPathComponent) { return false }
            return true
        }
    }

    func scanProject(at projectURL: URL, rootURL: URL, ignoreBuildFolders: Bool) -> ProjectItem? {
        let fm = FileManager.default
        let rootValues = try? projectURL.resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey])
        var latestModified = rootValues?.contentModificationDate ?? Date.distantPast
        let createdDate = rootValues?.creationDate ?? latestModified

        var detectedStack: [String] = []
        var stackSeen: Set<String> = []
        for marker in Self.stackMarkers {
            let markerPath = projectURL.appendingPathComponent(marker.file).path
            if fm.fileExists(atPath: markerPath), stackSeen.insert(marker.label).inserted {
                detectedStack.append(marker.label)
            }
        }
        if let topEntries = try? fm.contentsOfDirectory(atPath: projectURL.path) {
            if topEntries.contains(where: { $0.hasSuffix(".xcodeproj") || $0.hasSuffix(".xcworkspace") }),
               stackSeen.insert("Xcode").inserted {
                detectedStack.append("Xcode")
            }
        }

        let resourceKeys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isDirectoryKey,
            .isPackageKey,
            .isSymbolicLinkKey,
            .fileSizeKey,
            .totalFileAllocatedSizeKey,
            .contentModificationDateKey
        ]

        guard let enumerator = fm.enumerator(
            at: projectURL,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else {
            return nil
        }

        var totalSize: Int64 = 0
        var fileCount = 0
        var folderCount = 0
        var enumeratedEntries = 0
        let maxEnumeratedEntries = 30_000
        var categoryCounts: [FileCategory: Int] = [:]
        var categorySizes: [FileCategory: Int64] = [:]
        var extCounts: [String: Int] = [:]
        var extSizes: [String: Int64] = [:]
        var files: [FileEntry] = []
        let maxStoredFiles = 5_000

        let basePath = projectURL.path.hasSuffix("/") ? projectURL.path : projectURL.path + "/"

        while let item = enumerator.nextObject() as? URL {
            enumeratedEntries += 1
            if enumeratedEntries > maxEnumeratedEntries { break }

            let name = item.lastPathComponent
            if name == ".DS_Store" { continue }

            guard let values = try? item.resourceValues(forKeys: resourceKeys) else { continue }
            if values.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            let isDir = values.isDirectory ?? false
            let isPackage = values.isPackage ?? false

            if isDir && !isPackage {
                if ignoreBuildFolders && Self.ignoredDirectories.contains(name) {
                    enumerator.skipDescendants()
                    continue
                }
                folderCount += 1
                continue
            }

            if isPackage {
                enumerator.skipDescendants()
            }

            guard values.isRegularFile == true || isPackage else { continue }

            let size = Int64(values.fileSize ?? values.totalFileAllocatedSize ?? 0)
            let modDate = values.contentModificationDate ?? Date.distantPast
            if modDate > latestModified {
                latestModified = modDate
            }

            let ext = item.pathExtension.lowercased()
            let category = FileCategory.classify(extension: ext, fileName: name)
            let extKey = ext.isEmpty ? "(без расш.)" : ".\(ext)"

            totalSize += size
            fileCount += 1
            categoryCounts[category, default: 0] += 1
            categorySizes[category, default: 0] += size
            extCounts[extKey, default: 0] += 1
            extSizes[extKey, default: 0] += size

            if files.count < maxStoredFiles {
                let relPath: String
                if item.path.hasPrefix(basePath) {
                    relPath = String(item.path.dropFirst(basePath.count))
                } else {
                    relPath = name
                }

                files.append(
                    FileEntry(
                        url: item,
                        relativePath: relPath,
                        name: name,
                        ext: ext,
                        category: category,
                        size: size,
                        modifiedDate: modDate,
                        isTextLikely: FileCategory.isTextLikely(extension: ext, fileName: name)
                    )
                )
            }
        }

        if latestModified == Date.distantPast {
            latestModified = createdDate
        }

        let totalForShare = max(fileCount, 1)
        let typeBreakdown: [FileTypeStat] = FileCategory.allCases.compactMap { cat in
            guard let count = categoryCounts[cat], count > 0 else { return nil }
            let size = categorySizes[cat] ?? 0
            return FileTypeStat(
                category: cat,
                count: count,
                totalSize: size,
                share: Double(count) / Double(totalForShare)
            )
        }.sorted { $0.count > $1.count }

        let topExtensions: [ExtensionStat] = extCounts.map { key, count in
            ExtensionStat(ext: key, count: count, totalSize: extSizes[key] ?? 0)
        }
        .sorted { $0.count > $1.count }
        .prefix(12)
        .map { $0 }

        return ProjectItem(
            url: projectURL,
            rootURL: rootURL,
            name: projectURL.lastPathComponent,
            totalSize: totalSize,
            fileCount: fileCount,
            folderCount: folderCount,
            modifiedDate: latestModified,
            createdDate: createdDate,
            typeBreakdown: typeBreakdown,
            topExtensions: topExtensions,
            detectedStack: detectedStack,
            files: files
        )
    }
}
