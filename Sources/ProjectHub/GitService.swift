import Foundation

struct GitChangedFile: Identifiable, Sendable, Hashable {
    let status: String
    let path: String
    var id: String { "\(status):\(path)" }

    var statusLabel: String {
        switch status.trimmingCharacters(in: .whitespaces) {
        case "M", "MM", "AM": return "M"
        case "A": return "A"
        case "D": return "D"
        case "R": return "R"
        case "??": return "NEW"
        default: return status.trimmingCharacters(in: .whitespaces)
        }
    }
}

struct GitCommitInfo: Identifiable, Sendable, Hashable {
    let hash: String
    let shortHash: String
    let message: String
    let relativeDate: String
    let author: String
    var id: String { hash }
}

struct GitStatusInfo: Sendable {
    let isGitRepo: Bool
    let branch: String
    let branches: [String]
    let remoteURL: String?
    let webURL: URL?
    let repoDisplayName: String?
    let ahead: Int
    let behind: Int
    let changedFiles: [GitChangedFile]
    let commits: [GitCommitInfo]

    static let empty = GitStatusInfo(
        isGitRepo: false,
        branch: "",
        branches: [],
        remoteURL: nil,
        webURL: nil,
        repoDisplayName: nil,
        ahead: 0,
        behind: 0,
        changedFiles: [],
        commits: []
    )
}

struct GitActionError: Error, LocalizedError, Sendable {
    let message: String
    var errorDescription: String? { message }
}

struct GitService: Sendable {
    private static let gitPath = "/usr/bin/git"

    private static let defaultGitIgnore = """
    .DS_Store
    node_modules/
    .venv/
    venv/
    __pycache__/
    .pytest_cache/
    .build/
    DerivedData/
    dist/
    .next/
    .nuxt/
    coverage/
    .env
    .env.local
    *.log
    """

    func inspect(at folderURL: URL) async -> GitStatusInfo {
        await Task.detached(priority: .userInitiated) {
            let check = Self.runGit(["rev-parse", "--is-inside-work-tree"], in: folderURL)
            guard check.exitCode == 0, check.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "true" else {
                return .empty
            }

            let branchOut = Self.runGit(["branch", "--show-current"], in: folderURL)
            var branch = branchOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            if branch.isEmpty {
                let revOut = Self.runGit(["rev-parse", "--short", "HEAD"], in: folderURL)
                branch = revOut.exitCode == 0 ? "HEAD (\(revOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines)))" : "main"
            }

            let branchesOut = Self.runGit(["branch", "--format=%(refname:short)"], in: folderURL)
            let branches = branchesOut.stdout
                .split(separator: "\n")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }

            let remoteOut = Self.runGit(["remote", "get-url", "origin"], in: folderURL)
            let rawRemote = remoteOut.exitCode == 0 ? remoteOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines) : nil
            let remoteURL = (rawRemote?.isEmpty == false) ? rawRemote : nil
            let (webURL, repoName) = Self.parseGitHubRemote(remoteURL)

            var ahead = 0
            var behind = 0
            let abOut = Self.runGit(["rev-list", "--left-right", "--count", "HEAD...@{upstream}"], in: folderURL)
            if abOut.exitCode == 0 {
                let parts = abOut.stdout.trimmingCharacters(in: .whitespacesAndNewlines).split(whereSeparator: \.isWhitespace)
                if parts.count == 2 {
                    ahead = Int(parts[0]) ?? 0
                    behind = Int(parts[1]) ?? 0
                }
            }

            let statusOut = Self.runGit(["status", "--porcelain=v1", "-uall"], in: folderURL)
            let changedFiles: [GitChangedFile] = statusOut.stdout
                .split(separator: "\n", omittingEmptySubsequences: true)
                .prefix(200)
                .compactMap { line in
                    guard line.count >= 4 else { return nil }
                    let idx = line.index(line.startIndex, offsetBy: 2)
                    let code = String(line[..<idx])
                    let path = String(line[line.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
                    return GitChangedFile(status: code, path: path)
                }

            let logOut = Self.runGit(
                ["log", "-n", "25", "--pretty=format:%H\u{1F}%h\u{1F}%s\u{1F}%cr\u{1F}%an"],
                in: folderURL
            )
            let commits: [GitCommitInfo] = logOut.exitCode == 0
                ? logOut.stdout.split(separator: "\n", omittingEmptySubsequences: true).compactMap { line in
                    let parts = line.split(separator: "\u{1F}", omittingEmptySubsequences: false).map(String.init)
                    guard parts.count >= 5 else { return nil }
                    return GitCommitInfo(
                        hash: parts[0],
                        shortHash: parts[1],
                        message: parts[2],
                        relativeDate: parts[3],
                        author: parts[4]
                    )
                }
                : []

            return GitStatusInfo(
                isGitRepo: true,
                branch: branch,
                branches: branches,
                remoteURL: remoteURL,
                webURL: webURL,
                repoDisplayName: repoName,
                ahead: ahead,
                behind: behind,
                changedFiles: changedFiles,
                commits: commits
            )
        }.value
    }

    func linkToGitHub(at folderURL: URL, remoteURL: String, pushNow: Bool) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let cleanURL = remoteURL.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanURL.isEmpty else {
                return .failure(GitActionError(message: "Укажите URL репозитория GitHub"))
            }

            let isRepo = Self.runGit(["rev-parse", "--is-inside-work-tree"], in: folderURL).exitCode == 0
            if !isRepo {
                let initRes = Self.runGit(["init", "-b", "main"], in: folderURL)
                if initRes.exitCode != 0 {
                    return .failure(GitActionError(message: "Ошибка git init: \(initRes.stderr)"))
                }

                // Create smart .gitignore if not present so node_modules / .env don't get pushed
                let gitIgnoreURL = folderURL.appendingPathComponent(".gitignore")
                if !FileManager.default.fileExists(atPath: gitIgnoreURL.path) {
                    try? Self.defaultGitIgnore.write(to: gitIgnoreURL, atomically: true, encoding: .utf8)
                }

                _ = Self.runGit(["add", "-A"], in: folderURL)
                let commitRes = Self.runGit(["commit", "-m", "Initial commit"], in: folderURL)
                if commitRes.exitCode != 0 && !commitRes.stdout.contains("nothing to commit") {
                    // Ensure git user is set if missing
                    if commitRes.stderr.contains("user.name") || commitRes.stderr.contains("user.email") {
                        return .failure(GitActionError(message: "Настрой git user.name и user.email в терминале (git config --global user.name ...)"))
                    }
                }
            }

            let existingOrigin = Self.runGit(["remote", "get-url", "origin"], in: folderURL)
            let remoteRes: CommandResult
            if existingOrigin.exitCode == 0 {
                remoteRes = Self.runGit(["remote", "set-url", "origin", cleanURL], in: folderURL)
            } else {
                remoteRes = Self.runGit(["remote", "add", "origin", cleanURL], in: folderURL)
            }
            if remoteRes.exitCode != 0 {
                return .failure(GitActionError(message: "Не удалось привязать origin: \(remoteRes.stderr)"))
            }

            if pushNow {
                let branch = Self.runGit(["branch", "--show-current"], in: folderURL).stdout.trimmingCharacters(in: .whitespacesAndNewlines)
                let targetBranch = branch.isEmpty ? "main" : branch
                let pushRes = Self.runGit(["push", "-u", "origin", targetBranch], in: folderURL)
                if pushRes.exitCode != 0 {
                    return .failure(GitActionError(message: "Репозиторий привязан, но push не прошёл: \(Self.shortError(pushRes.stderr))"))
                }
                return .success("Привязано к GitHub и отправлено (\(targetBranch))")
            }

            return .success("Папка привязана к GitHub")
        }.value
    }

    func createCheckpoint(at folderURL: URL, message: String, pushAfter: Bool) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let addRes = Self.runGit(["add", "-A"], in: folderURL)
            if addRes.exitCode != 0 {
                return .failure(GitActionError(message: "Ошибка git add: \(Self.shortError(addRes.stderr))"))
            }

            let commitMsg = message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? Self.defaultCheckpointName()
                : message.trimmingCharacters(in: .whitespacesAndNewlines)

            let commitRes = Self.runGit(["commit", "-m", commitMsg], in: folderURL)
            if commitRes.exitCode != 0 {
                if commitRes.stdout.contains("nothing to commit") || commitRes.stderr.contains("nothing to commit") {
                    return .success("Нет новых изменений — рабочее состояние уже сохранено")
                }
                return .failure(GitActionError(message: "Ошибка коммита: \(Self.shortError(commitRes.stderr))"))
            }

            if pushAfter {
                let branch = Self.runGit(["branch", "--show-current"], in: folderURL).stdout.trimmingCharacters(in: .whitespacesAndNewlines)
                let pushRes = Self.runGit(["push", "-u", "origin", branch.isEmpty ? "main" : branch], in: folderURL)
                if pushRes.exitCode != 0 {
                    return .failure(GitActionError(message: "Чекпоинт сохранён локально, но push не прошёл: \(Self.shortError(pushRes.stderr))"))
                }
                return .success("Чекпоинт сохранён и отправлен на GitHub")
            }

            return .success("Чекпоинт сохранён: \(commitMsg)")
        }.value
    }

    func discardAllChanges(at folderURL: URL) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let resetRes = Self.runGit(["reset", "--hard", "HEAD"], in: folderURL)
            if resetRes.exitCode != 0 {
                return .failure(GitActionError(message: "Ошибка отката: \(Self.shortError(resetRes.stderr))"))
            }
            _ = Self.runGit(["clean", "-fd"], in: folderURL)
            return .success("Все несохранённые правки откатаны к последнему чекпоинту")
        }.value
    }

    func rollback(at folderURL: URL, toCommitHash: String) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            // 1. Create a safety backup branch first so even the rollback can be undone!
            let formatter = DateFormatter()
            formatter.dateFormat = "HHmmss"
            let backupBranch = "backup/before-rollback-\(formatter.string(from: Date()))"
            _ = Self.runGit(["branch", backupBranch], in: folderURL)

            // 2. Hard reset to chosen checkpoint + clean untracked files
            let resetRes = Self.runGit(["reset", "--hard", toCommitHash], in: folderURL)
            if resetRes.exitCode != 0 {
                return .failure(GitActionError(message: "Ошибка отката: \(Self.shortError(resetRes.stderr))"))
            }
            _ = Self.runGit(["clean", "-fd"], in: folderURL)
            let short = String(toCommitHash.prefix(7))
            return .success("Откатились к \(short) (бэкап в ветке \(backupBranch))")
        }.value
    }

    func createSandboxBranch(at folderURL: URL, name: String) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let sanitized = name
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: " ", with: "-")
            let branchName: String
            if sanitized.isEmpty {
                let f = DateFormatter()
                f.dateFormat = "ddMM-HHmm"
                branchName = "ai-work-\(f.string(from: Date()))"
            } else {
                branchName = sanitized
            }

            let res = Self.runGit(["checkout", "-b", branchName], in: folderURL)
            if res.exitCode != 0 {
                return .failure(GitActionError(message: "Не удалось создать ветку: \(Self.shortError(res.stderr))"))
            }
            return .success("Создана и активна ветка: \(branchName)")
        }.value
    }

    func switchBranch(at folderURL: URL, to branch: String) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let res = Self.runGit(["checkout", branch], in: folderURL)
            if res.exitCode != 0 {
                return .failure(GitActionError(message: "Failed to switch branch: \(Self.shortError(res.stderr))"))
            }
            return .success("Switched to branch: \(branch)")
        }.value
    }

    func mergeIntoMain(at folderURL: URL, from sourceBranch: String) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let branchesOut = Self.runGit(["branch", "--format=%(refname:short)"], in: folderURL).stdout
            let branches = branchesOut.split(separator: "\n").map { String($0).trimmingCharacters(in: .whitespaces) }
            let target = branches.contains("main") ? "main" : (branches.contains("master") ? "master" : "main")
            guard sourceBranch != target else {
                return .failure(GitActionError(message: "Already on \(target)"))
            }

            let checkoutRes = Self.runGit(["checkout", target], in: folderURL)
            if checkoutRes.exitCode != 0 {
                return .failure(GitActionError(message: "Checkout \(target) failed: \(Self.shortError(checkoutRes.stderr))"))
            }

            let mergeRes = Self.runGit(["merge", "--no-ff", sourceBranch, "-m", "Merge branch '\(sourceBranch)' into \(target)"], in: folderURL)
            if mergeRes.exitCode != 0 {
                _ = Self.runGit(["merge", "--abort"], in: folderURL)
                _ = Self.runGit(["checkout", sourceBranch], in: folderURL)
                return .failure(GitActionError(message: "Merge conflict detected — merge aborted cleanly. Resolve in terminal or editor."))
            }
            return .success("Merged \(sourceBranch) into \(target)")
        }.value
    }

    func push(at folderURL: URL) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let branch = Self.runGit(["branch", "--show-current"], in: folderURL).stdout.trimmingCharacters(in: .whitespacesAndNewlines)
            let res = Self.runGit(["push", "-u", "origin", branch.isEmpty ? "main" : branch], in: folderURL)
            if res.exitCode != 0 {
                return .failure(GitActionError(message: "Ошибка push: \(Self.shortError(res.stderr))"))
            }
            return .success("Отправлено на GitHub (\(branch))")
        }.value
    }

    func pull(at folderURL: URL) async -> Result<String, GitActionError> {
        await Task.detached(priority: .userInitiated) {
            let res = Self.runGit(["pull", "--ff-only"], in: folderURL)
            if res.exitCode != 0 {
                return .failure(GitActionError(message: "Ошибка pull: \(Self.shortError(res.stderr))"))
            }
            return .success("Изменения получены с GitHub")
        }.value
    }

    func diff(at folderURL: URL, file: GitChangedFile) async -> String {
        await Task.detached(priority: .userInitiated) {
            if file.statusLabel == "NEW" {
                let fullURL = folderURL.appendingPathComponent(file.path)
                if let data = try? Data(contentsOf: fullURL),
                   let str = String(data: data.prefix(64 * 1024), encoding: .utf8) {
                    return "+++ Новый файл: \(file.path)\n\n" + str
                }
                return "Новый бинарный файл: \(file.path)"
            }
            let res = Self.runGit(["diff", "HEAD", "--", file.path], in: folderURL)
            if res.stdout.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "Нет текстового diff для \(file.path)"
            }
            return res.stdout
        }.value
    }

    // MARK: - Helpers

    private static func defaultCheckpointName() -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "Checkpoint \(f.string(from: Date()))"
    }

    private static func parseGitHubRemote(_ raw: String?) -> (URL?, String?) {
        guard let raw, !raw.isEmpty else { return (nil, nil) }
        var normalized = raw
        if normalized.hasPrefix("git@github.com:") {
            normalized = "https://github.com/" + normalized.dropFirst("git@github.com:".count)
        }
        if normalized.hasSuffix(".git") {
            normalized = String(normalized.dropLast(4))
        }
        let url = URL(string: normalized)
        var display: String? = nil
        if let range = normalized.range(of: "github.com/") {
            display = String(normalized[range.upperBound...])
        }
        return (url, display)
    }

    private static func shortError(_ stderr: String) -> String {
        let lines = stderr
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.first ?? "Неизвестная ошибка git"
    }

    private struct CommandResult {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    private static func runGit(_ args: [String], in directory: URL) -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: gitPath)
        process.arguments = args
        process.currentDirectoryURL = directory

        // Ensure git never hangs waiting for interactive terminal password prompt
        var env = ProcessInfo.processInfo.environment
        env["GIT_TERMINAL_PROMPT"] = "0"
        process.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return CommandResult(
                exitCode: process.terminationStatus,
                stdout: String(data: outData, encoding: .utf8) ?? "",
                stderr: String(data: errData, encoding: .utf8) ?? ""
            )
        } catch {
            return CommandResult(exitCode: -1, stdout: "", stderr: error.localizedDescription)
        }
    }
}
