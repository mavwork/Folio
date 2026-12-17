import Foundation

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
        for p in projects.sorted(by: { $0.modifiedDate > $1.modifiedDate }).prefix(25) {
            print("  - \(p.name) (\(Formatters.compactBytes(p.totalSize)), \(p.fileCount) files) [\(p.displayPath)]")
        }
        semaphore.signal()
    }
    semaphore.wait()
    exit(0)
}

ProjectHubApp.main()
