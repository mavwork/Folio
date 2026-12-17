import AppKit
import Foundation
import SwiftUI

if CommandLine.arguments.contains("--prescan") {
    setbuf(stdout, nil)
    let semaphore = DispatchSemaphore(value: 0)
    Task.detached {
        let roots = ProjectScanner.discoverMacProjectRoots()
        print("Discovered roots (\(roots.count)): \(roots.map(\.lastPathComponent).joined(separator: ", "))")
        let scanner = ProjectScanner()
        let projects = await scanner.scanRoots(roots, ignoreBuildFolders: true)
        ProjectScanner.saveCache(roots: roots, projects: projects)
        let totalFiles = projects.reduce(0) { $0 + $1.fileCount }
        let totalSize = projects.reduce(Int64(0)) { $0 + $1.totalSize }
        print("Prescan complete: \(projects.count) projects, \(totalFiles) files, \(Formatters.bytes(totalSize))")
        semaphore.signal()
    }
    semaphore.wait()
    exit(0)
}

if let idx = CommandLine.arguments.firstIndex(of: "--render-screenshots"),
   CommandLine.arguments.count > idx + 1 {
    let outDir = URL(fileURLWithPath: CommandLine.arguments[idx + 1], isDirectory: true)
    try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

    MainActor.assumeIsolated {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)

        let now = Date()
        let demoRoot = URL(fileURLWithPath: "/Users/dev/Projects")
        let folioURL = demoRoot.appendingPathComponent("Folio")
        let demoFiles: [FileEntry] = [
            FileEntry(url: folioURL.appendingPathComponent("docs/index.html"), relativePath: "docs/index.html", name: "index.html", ext: "html", category: .code, size: 28_400, modifiedDate: now.addingTimeInterval(-300), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("Sources/GitService.swift"), relativePath: "Sources/GitService.swift", name: "GitService.swift", ext: "swift", category: .code, size: 14_820, modifiedDate: now.addingTimeInterval(-600), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("Sources/ProjectScanner.swift"), relativePath: "Sources/ProjectScanner.swift", name: "ProjectScanner.swift", ext: "swift", category: .code, size: 11_240, modifiedDate: now.addingTimeInterval(-1800), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("Sources/AppState.swift"), relativePath: "Sources/AppState.swift", name: "AppState.swift", ext: "swift", category: .code, size: 12_900, modifiedDate: now.addingTimeInterval(-2400), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("Resources/AppIcon.png"), relativePath: "Resources/AppIcon.png", name: "AppIcon.png", ext: "png", category: .image, size: 194_500, modifiedDate: now.addingTimeInterval(-3600), isTextLikely: false),
            FileEntry(url: folioURL.appendingPathComponent("Package.swift"), relativePath: "Package.swift", name: "Package.swift", ext: "swift", category: .code, size: 480, modifiedDate: now.addingTimeInterval(-7200), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("README.md"), relativePath: "README.md", name: "README.md", ext: "md", category: .document, size: 3_120, modifiedDate: now.addingTimeInterval(-900), isTextLikely: true),
            FileEntry(url: folioURL.appendingPathComponent("build_app.sh"), relativePath: "build_app.sh", name: "build_app.sh", ext: "sh", category: .code, size: 2_310, modifiedDate: now.addingTimeInterval(-1200), isTextLikely: true)
        ]

        let p1 = ProjectItem(
            url: folioURL, rootURL: demoRoot, name: "Folio",
            totalSize: 2_480_000, fileCount: 28, folderCount: 6,
            modifiedDate: now.addingTimeInterval(-300), createdDate: now.addingTimeInterval(-86400 * 5),
            typeBreakdown: [
                FileTypeStat(category: .code, count: 16, totalSize: 1_240_000, share: 0.57),
                FileTypeStat(category: .data, count: 5, totalSize: 210_000, share: 0.18),
                FileTypeStat(category: .document, count: 4, totalSize: 180_000, share: 0.14),
                FileTypeStat(category: .image, count: 3, totalSize: 850_000, share: 0.11)
            ],
            topExtensions: [
                ExtensionStat(ext: ".swift", count: 12, totalSize: 1_100_000),
                ExtensionStat(ext: ".json", count: 5, totalSize: 210_000),
                ExtensionStat(ext: ".md", count: 4, totalSize: 180_000),
                ExtensionStat(ext: ".png", count: 3, totalSize: 850_000)
            ],
            detectedStack: ["Swift", "Git"],
            files: demoFiles
        )
        let p2 = ProjectItem(
            url: demoRoot.appendingPathComponent("hackathon-2026"), rootURL: demoRoot, name: "hackathon-2026",
            totalSize: 48_600_000, fileCount: 142, folderCount: 19,
            modifiedDate: now.addingTimeInterval(-2400), createdDate: now.addingTimeInterval(-86400 * 2),
            typeBreakdown: [
                FileTypeStat(category: .code, count: 88, totalSize: 12_000_000, share: 0.62),
                FileTypeStat(category: .image, count: 32, totalSize: 31_000_000, share: 0.23),
                FileTypeStat(category: .data, count: 22, totalSize: 5_600_000, share: 0.15)
            ],
            topExtensions: [],
            detectedStack: ["TS", "Node.js", "Git"],
            files: []
        )
        let p3 = ProjectItem(
            url: demoRoot.appendingPathComponent("astro-research"), rootURL: demoRoot, name: "astro-research",
            totalSize: 412_000_000, fileCount: 318, folderCount: 24,
            modifiedDate: now.addingTimeInterval(-86400 * 2), createdDate: now.addingTimeInterval(-86400 * 30),
            typeBreakdown: [
                FileTypeStat(category: .code, count: 120, totalSize: 18_000_000, share: 0.38),
                FileTypeStat(category: .data, count: 140, totalSize: 360_000_000, share: 0.44),
                FileTypeStat(category: .document, count: 58, totalSize: 34_000_000, share: 0.18)
            ],
            topExtensions: [],
            detectedStack: ["Python", "Git"],
            files: []
        )
        let p4 = ProjectItem(
            url: demoRoot.appendingPathComponent("design-system"), rootURL: demoRoot, name: "design-system",
            totalSize: 16_400_000, fileCount: 64, folderCount: 9,
            modifiedDate: now.addingTimeInterval(-86400 * 5), createdDate: now.addingTimeInterval(-86400 * 20),
            typeBreakdown: [
                FileTypeStat(category: .image, count: 40, totalSize: 14_000_000, share: 0.63),
                FileTypeStat(category: .code, count: 24, totalSize: 2_400_000, share: 0.37)
            ],
            topExtensions: [],
            detectedStack: ["TS"],
            files: []
        )

        let state = AppState()
        state.language = .en
        state.projects = [p1, p2, p3, p4]
        state.rootFolders = [demoRoot]
        state.selectProject(p1.id)
        state.selectedFileIDs = [demoFiles[0].id]
        state.gitStatus = GitStatusInfo(
            isGitRepo: true,
            branch: "ai-experiment-0235",
            branches: ["main", "ai-experiment-0235", "backup/before-rollback-0210"],
            remoteURL: "https://github.com/mavwork/Folio.git",
            webURL: URL(string: "https://github.com/mavwork/Folio"),
            repoDisplayName: "mavwork/Folio",
            ahead: 2,
            behind: 0,
            changedFiles: [
                GitChangedFile(status: " M", path: "Sources/ProjectHub/Views/ProjectDetailView.swift"),
                GitChangedFile(status: " M", path: "Sources/ProjectHub/GitService.swift"),
                GitChangedFile(status: "??", path: "docs/index.html")
            ],
            commits: [
                GitCommitInfo(hash: "9f5b5cc1234567", shortHash: "9f5b5cc", message: "Checkpoint 02:35 — before AI refactor", relativeDate: "4 minutes ago", author: "mavwork"),
                GitCommitInfo(hash: "57dbc9c1234567", shortHash: "57dbc9c", message: "Add Braun Dark adaptive theme", relativeDate: "28 minutes ago", author: "mavwork"),
                GitCommitInfo(hash: "3a1c0de1234567", shortHash: "3a1c0de", message: "Add native Finder right-click service", relativeDate: "1 hour ago", author: "mavwork"),
                GitCommitInfo(hash: "1b2e4f01234567", shortHash: "1b2e4f0", message: "Initial commit", relativeDate: "2 hours ago", author: "mavwork")
            ]
        )

        @MainActor func snapshot(fileName: String, dark: Bool, mode: DetailViewMode) {
            state.detailViewMode = mode
            let view = ContentView(state: state)
                .frame(width: 1180, height: 740)
                .preferredColorScheme(dark ? .dark : .light)
            let hosting = NSHostingView(rootView: view)
            hosting.frame = NSRect(x: 0, y: 0, width: 1180, height: 740)
            hosting.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)

            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1180, height: 740),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
            window.contentView = hosting
            window.layoutIfNeeded()
            hosting.layoutSubtreeIfNeeded()

            guard let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) else { return }
            hosting.cacheDisplay(in: hosting.bounds, to: rep)
            if let data = rep.representation(using: .png, properties: [:]) {
                try? data.write(to: outDir.appendingPathComponent(fileName))
                print("Rendered \(fileName)")
            }
        }

        snapshot(fileName: "screenshot-light.png", dark: false, mode: .list)
        snapshot(fileName: "screenshot-dark-git.png", dark: true, mode: .git)
    }
    exit(0)
}

ProjectHubApp.main()
