import AppKit
import Foundation
import Observation

enum DetailViewMode: String, CaseIterable, Identifiable {
    case list = "Files"
    case git = "GitHub & Safety"

    var id: String { rawValue }

    func label(_ lang: AppLanguage) -> String {
        if lang == .en { return rawValue }
        switch self {
        case .list: return "Файлы"
        case .git: return "GitHub и Сейф"
        }
    }
}

struct FolderGroup: Identifiable, Sendable {
    let name: String
    let pathPrefix: String
    let files: [FileEntry]
    let totalSize: Int64
    var id: String { pathPrefix }
}

@MainActor
@Observable
final class AppState {
    static let shared = AppState()

    private static let rootsStorageKey = "ProjectHub.rootFolders.v2"
    private static let standaloneProjectsKey = "ProjectHub.standaloneProjects.v1"
    private static let ignoreBuildKey = "ProjectHub.ignoreBuildFolders.v1"
    private static let hiddenProjectsKey = "ProjectHub.hiddenProjects.v1"
    private static let notesStorageKey = "ProjectHub.projectNotes.v1"
    private static let languageStorageKey = "ProjectHub.language.v1"

    var language: AppLanguage = .en {
        didSet {
            UserDefaults.standard.set(language.rawValue, forKey: Self.languageStorageKey)
        }
    }

    func t(_ en: String, _ ru: String) -> String {
        language == .en ? en : ru
    }

    func toggleLanguage() {
        language = (language == .en) ? .ru : .en
    }

    var rootFolders: [URL] = []
    var standaloneProjectFolders: [URL] = []
    var projects: [ProjectItem] = [] {
        didSet { recomputeDisplayedProjects(); recomputeDisplayedFiles() }
    }
    var hiddenProjectPaths: Set<String> = [] {
        didSet { recomputeDisplayedProjects() }
    }
    var projectNotes: [String: String] = [:]
    var showHiddenSection: Bool = false
    var showOverview: Bool = false
    var detailViewMode: DetailViewMode = .list
    let installedEditors: [ClipboardHelper.InstalledEditor] = ClipboardHelper.detectInstalledEditors()

    // Git & AI Safety State
    var gitStatus: GitStatusInfo = .empty
    var isGitBusy: Bool = false
    var gitErrorBanner: String? = nil
    var checkpointMessage: String = ""
    var githubRemoteInput: String = ""
    var pushOnLink: Bool = true
    var showLinkGitHubSheet: Bool = false
    var newBranchName: String = ""
    var showNewBranchSheet: Bool = false
    var confirmDiscardAll: Bool = false
    var commitPendingRollback: GitCommitInfo? = nil
    var diffPreviewFile: GitChangedFile? = nil
    var diffPreviewText: String = ""
    private let gitService = GitService()
    private var gitRefreshTask: Task<Void, Never>?

    var selectedProjectID: URL? {
        didSet { recomputeDisplayedFiles() }
    }
    var selectedFileIDs: Set<URL> = []
    var previewFile: FileEntry?
    var previewText: String = ""
    var showRootsSection: Bool = false

    var isCommandPaletteOpen: Bool = false
    var commandQuery: String = ""

    var projectSearchText: String = "" {
        didSet { recomputeDisplayedProjects() }
    }
    var fileSearchText: String = "" {
        didSet {
            fileDisplayLimit = 300
            recomputeDisplayedFiles()
        }
    }
    var selectedCategoryFilter: FileCategory? = nil {
        didSet {
            fileDisplayLimit = 300
            recomputeDisplayedFiles()
        }
    }
    var projectSort: ProjectSortOption = .modifiedDesc {
        didSet { recomputeDisplayedProjects() }
    }
    var fileSort: FileSortOption = .sizeDesc {
        didSet { recomputeDisplayedFiles() }
    }

    var fileDisplayLimit: Int = 300

    // Memoized derived collections (avoid re-filtering/re-sorting on unrelated UI updates)
    private(set) var displayedProjects: [ProjectItem] = []
    private(set) var displayedFiles: [FileEntry] = []

    var ignoreBuildFolders: Bool = true {
        didSet {
            UserDefaults.standard.set(ignoreBuildFolders, forKey: Self.ignoreBuildKey)
            rescan()
        }
    }

    var isScanning: Bool = false
    var lastScannedAt: Date? = nil
    var toastMessage: String? = nil

    private let scanner = ProjectScanner()
    private var scanTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init() {
        if let savedLang = UserDefaults.standard.string(forKey: Self.languageStorageKey),
           let parsed = AppLanguage(rawValue: savedLang) {
            language = parsed
        }
        if UserDefaults.standard.object(forKey: Self.ignoreBuildKey) != nil {
            ignoreBuildFolders = UserDefaults.standard.bool(forKey: Self.ignoreBuildKey)
        }
        loadHiddenProjects()
        loadStandaloneProjects()
        loadNotes()

        // 1. Load pre-scanned cache immediately for instant 0ms startup
        if let cached = ProjectScanner.loadCache() {
            self.projects = cached.projects
            self.lastScannedAt = cached.scannedAt
            if !cached.roots.isEmpty {
                self.rootFolders = cached.roots
                    .map { URL(fileURLWithPath: $0).standardizedFileURL }
                    .filter { FileManager.default.fileExists(atPath: $0.path) }
            }
            recomputeDisplayedProjects()
            self.selectedProjectID = self.displayedProjects.first?.id
            recomputeDisplayedFiles()
            refreshGitStatus()
        }

        // 2. Load saved roots if any, or auto-discover whole Mac
        if rootFolders.isEmpty {
            loadSavedRoots()
        }

        if rootFolders.isEmpty {
            scanWholeMac()
        } else {
            rescan()
        }
    }

    var visibleProjects: [ProjectItem] {
        projects.filter { !hiddenProjectPaths.contains($0.url.path) }
    }

    var hiddenProjects: [ProjectItem] {
        projects
            .filter { hiddenProjectPaths.contains($0.url.path) }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var filteredProjects: [ProjectItem] {
        displayedProjects
    }

    var selectedProject: ProjectItem? {
        guard let id = selectedProjectID else { return nil }
        return projects.first { $0.id == id }
    }

    var filteredFiles: [FileEntry] {
        displayedFiles
    }

    var visibleFilesSlice: ArraySlice<FileEntry> {
        displayedFiles.prefix(fileDisplayLimit)
    }

    var hasMoreFiles: Bool {
        displayedFiles.count > fileDisplayLimit
    }

    var selectedFiles: [FileEntry] {
        guard let project = selectedProject else { return [] }
        guard !selectedFileIDs.isEmpty else { return [] }
        return project.files.filter { selectedFileIDs.contains($0.id) }
    }

    var totalProjectsSize: Int64 {
        visibleProjects.reduce(0) { $0 + $1.totalSize }
    }

    var totalFilesCount: Int {
        visibleProjects.reduce(0) { $0 + $1.fileCount }
    }

    private func recomputeDisplayedProjects() {
        let query = projectSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let source = visibleProjects
        let base = query.isEmpty ? source : source.filter { project in
            project.name.lowercased().contains(query)
                || project.url.path.lowercased().contains(query)
                || project.detectedStack.contains(where: { $0.lowercased().contains(query) })
        }

        switch projectSort {
        case .modifiedDesc:
            displayedProjects = base.sorted { $0.modifiedDate > $1.modifiedDate }
        case .modifiedAsc:
            displayedProjects = base.sorted { $0.modifiedDate < $1.modifiedDate }
        case .sizeDesc:
            displayedProjects = base.sorted { $0.totalSize > $1.totalSize }
        case .sizeAsc:
            displayedProjects = base.sorted { $0.totalSize < $1.totalSize }
        case .filesDesc:
            displayedProjects = base.sorted { $0.fileCount > $1.fileCount }
        case .nameAsc:
            displayedProjects = base.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
    }

    private func recomputeDisplayedFiles() {
        guard let project = selectedProject else {
            displayedFiles = []
            return
        }
        let query = fileSearchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        let base = project.files.filter { file in
            if let cat = selectedCategoryFilter, file.category != cat {
                return false
            }
            if !query.isEmpty {
                return file.relativePath.lowercased().contains(query)
                    || file.ext.lowercased().contains(query)
            }
            return true
        }

        switch fileSort {
        case .sizeDesc:
            displayedFiles = base.sorted { $0.size > $1.size }
        case .modifiedDesc:
            displayedFiles = base.sorted { $0.modifiedDate > $1.modifiedDate }
        case .nameAsc:
            displayedFiles = base.sorted { $0.relativePath.localizedCaseInsensitiveCompare($1.relativePath) == .orderedAscending }
        case .extAsc:
            displayedFiles = base.sorted {
                if $0.ext == $1.ext {
                    return $0.relativePath.localizedCaseInsensitiveCompare($1.relativePath) == .orderedAscending
                }
                return $0.ext < $1.ext
            }
        }
    }

    func loadMoreFiles() {
        fileDisplayLimit += 500
    }

    func hideProject(_ project: ProjectItem) {
        hiddenProjectPaths.insert(project.url.path)
        saveHiddenProjects()
        if selectedProjectID == project.id {
            selectProject(displayedProjects.first?.id)
        }
        showToast(t("Hidden: \(project.name)", "Скрыт проект: \(project.name)"))
    }

    func unhideProject(_ project: ProjectItem) {
        hiddenProjectPaths.remove(project.url.path)
        saveHiddenProjects()
        showToast(t("Restored: \(project.name)", "Восстановлен: \(project.name)"))
    }

    func unhideAllProjects() {
        hiddenProjectPaths.removeAll()
        saveHiddenProjects()
        showToast(t("All hidden projects restored", "Все скрытые проекты восстановлены"))
    }

    func scanWholeMac() {
        let discovered = ProjectScanner.discoverMacProjectRoots()
        rootFolders = discovered
        saveRoots()
        rescan()
    }

    func pickAndAddFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = true
        panel.prompt = t("Add Folder", "Добавить папку")
        panel.message = t("Choose a project folder to add", "Выберите папку с проектами для сканирования")

        if panel.runModal() == .OK {
            for url in panel.urls {
                addFolderFromExternal(url)
            }
        }
    }

    /// Handles incoming URLs from Finder Quick Action (`projecthub://add?path=...`) or "Open With" (`file://...`).
    func handleIncomingURLs(_ urls: [URL]) {
        var foldersToAdd: [URL] = []

        for url in urls {
            if url.scheme == "folio" || url.scheme == "projecthub" {
                if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                   let pathItems = components.queryItems?.filter({ $0.name == "path" }) {
                    for item in pathItems {
                        if let path = item.value, !path.isEmpty {
                            foldersToAdd.append(URL(fileURLWithPath: path))
                        }
                    }
                }
            } else if url.isFileURL {
                var isDir: ObjCBool = false
                if FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) {
                    let target = isDir.boolValue ? url : url.deletingLastPathComponent()
                    foldersToAdd.append(target)
                }
            }
        }

        for folder in foldersToAdd {
            addStandaloneProject(folder)
        }

        if !foldersToAdd.isEmpty {
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    /// Adds a folder explicitly as ONE single standalone project (never split into subfolders).
    func addStandaloneProject(_ url: URL) {
        let std = url.standardizedFileURL
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: std.path, isDirectory: &isDir), isDir.boolValue else { return }

        if !standaloneProjectFolders.contains(std) {
            standaloneProjectFolders.append(std)
            saveStandaloneProjects()
        }

        if hiddenProjectPaths.contains(std.path) {
            hiddenProjectPaths.remove(std.path)
            saveHiddenProjects()
        }

        let ignoreBuild = ignoreBuildFolders
        let scannerRef = scanner
        Task {
            let item = await Task.detached(priority: .userInitiated) {
                scannerRef.scanProject(at: std, rootURL: std, ignoreBuildFolders: ignoreBuild)
            }.value

            if let item {
                if let idx = self.projects.firstIndex(where: { $0.id == item.id }) {
                    self.projects[idx] = item
                } else {
                    self.projects.append(item)
                }
                self.selectProject(item.id)
                self.showToast(self.t("Added project: \(item.name)", "Добавлен проект: \(item.name)"))
                self.persistCacheInBackground()
            }
        }
    }

    /// Quickly scans and adds a root folder from Open Panel.
    func addFolderFromExternal(_ url: URL) {
        addStandaloneProject(url)
    }

    func removeRootFolder(_ url: URL) {
        rootFolders.removeAll { $0 == url }
        saveRoots()
        rescan()
    }

    func note(for project: ProjectItem) -> String {
        projectNotes[project.url.path] ?? ""
    }

    func setNote(_ text: String, for project: ProjectItem) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            projectNotes.removeValue(forKey: project.url.path)
        } else {
            projectNotes[project.url.path] = text
        }
        UserDefaults.standard.set(projectNotes, forKey: Self.notesStorageKey)
    }

    var folderGroupsForSelectedProject: [FolderGroup] {
        var grouped: [String: [FileEntry]] = [:]
        for file in displayedFiles {
            let comps = file.relativePath.split(separator: "/", maxSplits: 1)
            let groupKey = comps.count > 1 ? String(comps[0]) : "(корень)"
            grouped[groupKey, default: []].append(file)
        }
        return grouped.map { key, items in
            let size = items.reduce(Int64(0)) { $0 + $1.size }
            return FolderGroup(
                name: key,
                pathPrefix: key == "(корень)" ? "" : key + "/",
                files: items,
                totalSize: size
            )
        }
        .sorted { $0.totalSize > $1.totalSize }
    }

    func selectProject(_ id: URL?) {
        selectedProjectID = id
        showOverview = (id == nil)
        selectedFileIDs.removeAll()
        selectedCategoryFilter = nil
        fileSearchText = ""
        fileDisplayLimit = 300
        previewFile = nil
        gitErrorBanner = nil
        checkpointMessage = ""
        refreshGitStatus()
    }

    // MARK: - Git & GitHub Actions

    func refreshGitStatus() {
        gitRefreshTask?.cancel()
        guard let project = selectedProject else {
            gitStatus = .empty
            return
        }
        let folderURL = project.url
        let service = gitService
        gitRefreshTask = Task {
            let info = await service.inspect(at: folderURL)
            guard !Task.isCancelled else { return }
            self.gitStatus = info
        }
    }

    func initLocalGitOnly() {
        guard let project = selectedProject else { return }
        runGitAction {
            let res = await self.gitService.createCheckpoint(at: project.url, message: "Initial checkpoint", pushAfter: false)
            // If not a repo yet, initialize first
            if !self.gitStatus.isGitRepo {
                let initRes = await self.gitService.linkToGitHub(at: project.url, remoteURL: "local-init-skip", pushNow: false)
                _ = initRes
            }
            return res
        }
    }

    func linkCurrentProjectToGitHub() {
        guard let project = selectedProject else { return }
        let remote = githubRemoteInput
        let pushNow = pushOnLink
        showLinkGitHubSheet = false
        runGitAction {
            await self.gitService.linkToGitHub(at: project.url, remoteURL: remote, pushNow: pushNow)
        }
    }

    func createCheckpoint(pushAfter: Bool) {
        guard let project = selectedProject else { return }
        let msg = checkpointMessage
        checkpointMessage = ""
        runGitAction {
            await self.gitService.createCheckpoint(at: project.url, message: msg, pushAfter: pushAfter)
        }
    }

    func discardAllUncommittedChanges() {
        guard let project = selectedProject else { return }
        confirmDiscardAll = false
        runGitAction {
            await self.gitService.discardAllChanges(at: project.url)
        }
    }

    func rollbackToCommit(_ commit: GitCommitInfo) {
        guard let project = selectedProject else { return }
        commitPendingRollback = nil
        runGitAction {
            await self.gitService.rollback(at: project.url, toCommitHash: commit.hash)
        }
    }

    func createSandboxBranch() {
        guard let project = selectedProject else { return }
        let name = newBranchName
        newBranchName = ""
        showNewBranchSheet = false
        runGitAction {
            await self.gitService.createSandboxBranch(at: project.url, name: name)
        }
    }

    func switchBranch(to branch: String) {
        guard let project = selectedProject else { return }
        runGitAction {
            await self.gitService.switchBranch(at: project.url, to: branch)
        }
    }

    func mergeCurrentBranchIntoMain() {
        guard let project = selectedProject else { return }
        let current = gitStatus.branch
        runGitAction {
            await self.gitService.mergeIntoMain(at: project.url, from: current)
        }
    }

    func gitPush() {
        guard let project = selectedProject else { return }
        runGitAction {
            await self.gitService.push(at: project.url)
        }
    }

    func gitPull() {
        guard let project = selectedProject else { return }
        runGitAction {
            await self.gitService.pull(at: project.url)
        }
    }

    func openDiff(for file: GitChangedFile) {
        guard let project = selectedProject else { return }
        diffPreviewFile = file
        diffPreviewText = "Загрузка diff..."
        let folderURL = project.url
        let service = gitService
        Task {
            let text = await service.diff(at: folderURL, file: file)
            self.diffPreviewText = text
        }
    }

    private func runGitAction(_ work: @escaping () async -> Result<String, GitActionError>) {
        isGitBusy = true
        gitErrorBanner = nil
        Task {
            let result = await work()
            self.isGitBusy = false
            switch result {
            case .success(let msg):
                self.showToast(msg)
                self.refreshGitStatus()
                if let project = self.selectedProject {
                    // Refresh file list for current project after git changes/rollback
                    let ignoreBuild = self.ignoreBuildFolders
                    let scannerRef = self.scanner
                    let updated = await Task.detached(priority: .userInitiated) {
                        scannerRef.scanProject(at: project.url, rootURL: project.rootURL, ignoreBuildFolders: ignoreBuild)
                    }.value
                    if let updated, let idx = self.projects.firstIndex(where: { $0.id == updated.id }) {
                        self.projects[idx] = updated
                    }
                }
            case .failure(let err):
                self.gitErrorBanner = err.message
                self.refreshGitStatus()
            }
        }
    }

    func toggleFileSelection(_ file: FileEntry) {
        if selectedFileIDs.contains(file.id) {
            selectedFileIDs.remove(file.id)
        } else {
            selectedFileIDs.insert(file.id)
        }
    }

    func clearFileSelection() {
        selectedFileIDs.removeAll()
    }

    func copyCurrentProjectTree() {
        guard let project = selectedProject else { return }
        let msg = ClipboardHelper.copyProjectTreeForAI(project)
        showToast(msg)
    }

    func copySelectedPaths(relative: Bool) {
        if !selectedFiles.isEmpty {
            let msg = ClipboardHelper.copyPaths(selectedFiles, relative: relative)
            showToast(msg)
        } else if let project = selectedProject {
            ClipboardHelper.copyText(project.url.path)
            showToast(t("Project path copied", "Путь к проекту скопирован"))
        }
    }

    func rescan() {
        scanTask?.cancel()
        let roots = rootFolders
        let standalones = standaloneProjectFolders
        let ignoreBuild = ignoreBuildFolders

        guard !roots.isEmpty || !standalones.isEmpty else {
            projects = []
            selectedProjectID = nil
            isScanning = false
            return
        }

        isScanning = true
        let scannerRef = scanner
        scanTask = Task {
            var scanned = await scannerRef.scanRoots(roots, ignoreBuildFolders: ignoreBuild)
            guard !Task.isCancelled else { return }

            // Also scan explicitly added standalone projects as single projects
            let standaloneItems = await Task.detached(priority: .userInitiated) {
                standalones.compactMap { url in
                    scannerRef.scanProject(at: url, rootURL: url, ignoreBuildFolders: ignoreBuild)
                }
            }.value
            guard !Task.isCancelled else { return }

            var existingIDs = Set(scanned.map(\.id))
            for item in standaloneItems {
                if existingIDs.insert(item.id).inserted {
                    scanned.append(item)
                } else if let idx = scanned.firstIndex(where: { $0.id == item.id }) {
                    scanned[idx] = item
                }
            }

            self.projects = scanned
            self.lastScannedAt = Date()
            self.isScanning = false
            self.persistCacheInBackground()

            if let currentID = self.selectedProjectID,
               !scanned.contains(where: { $0.id == currentID }) {
                self.selectedProjectID = self.displayedProjects.first?.id
            } else if self.selectedProjectID == nil {
                self.selectedProjectID = self.displayedProjects.first?.id
            }
        }
    }

    func showToast(_ message: String) {
        toastTask?.cancel()
        toastMessage = message
        toastTask = Task {
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            self.toastMessage = nil
        }
    }

    private func persistCacheInBackground() {
        let rootsCopy = rootFolders
        let projectsCopy = projects
        Task.detached(priority: .utility) {
            ProjectScanner.saveCache(roots: rootsCopy, projects: projectsCopy)
        }
    }

    private func loadSavedRoots() {
        guard let paths = UserDefaults.standard.stringArray(forKey: Self.rootsStorageKey) else { return }
        rootFolders = paths
            .map { URL(fileURLWithPath: $0).standardizedFileURL }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func saveRoots() {
        UserDefaults.standard.set(rootFolders.map(\.path), forKey: Self.rootsStorageKey)
    }

    private func loadHiddenProjects() {
        if let saved = UserDefaults.standard.stringArray(forKey: Self.hiddenProjectsKey) {
            hiddenProjectPaths = Set(saved)
        }
    }

    private func saveHiddenProjects() {
        UserDefaults.standard.set(Array(hiddenProjectPaths), forKey: Self.hiddenProjectsKey)
    }

    private func loadStandaloneProjects() {
        guard let paths = UserDefaults.standard.stringArray(forKey: Self.standaloneProjectsKey) else { return }
        standaloneProjectFolders = paths
            .map { URL(fileURLWithPath: $0).standardizedFileURL }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func saveStandaloneProjects() {
        UserDefaults.standard.set(standaloneProjectFolders.map(\.path), forKey: Self.standaloneProjectsKey)
    }

    private func loadNotes() {
        if let saved = UserDefaults.standard.dictionary(forKey: Self.notesStorageKey) as? [String: String] {
            projectNotes = saved
        }
    }
}
