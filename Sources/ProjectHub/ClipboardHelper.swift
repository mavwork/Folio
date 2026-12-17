import AppKit
import Foundation

@MainActor
enum ClipboardHelper {
    static func copyText(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    static func copyFileURLsForFinder(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(urls as [NSURL])
    }

    static func copyPaths(_ files: [FileEntry], relative: Bool) -> String {
        let text = files
            .map { relative ? $0.relativePath : $0.url.path }
            .joined(separator: "\n")
        copyText(text)
        let label = relative ? "отн. путей" : "путей"
        return "Скопировано \(files.count) \(label)"
    }

    static func copyFilesForAI(_ files: [FileEntry], projectName: String) -> String {
        let maxFileBytes: Int64 = 512 * 1024 // 512 KB per file safeguard
        var sections: [String] = []
        var includedCount = 0
        var skippedBinary = 0
        var skippedLarge = 0
        var totalChars = 0

        sections.append("# Проект: \(projectName)\n")

        for file in files {
            if !file.isTextLikely {
                skippedBinary += 1
                sections.append("### `\(file.relativePath)`\n_(бинарный файл, \(Formatters.bytes(file.size)) — пропущен)_\n")
                continue
            }
            if file.size > maxFileBytes {
                skippedLarge += 1
                sections.append("### `\(file.relativePath)`\n_(файл слишком большой: \(Formatters.bytes(file.size)) — пропущен)_\n")
                continue
            }

            if let data = try? Data(contentsOf: file.url),
               let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) {
                let lang = file.ext.isEmpty ? "" : file.ext
                sections.append("### `\(file.relativePath)`\n```\(lang)\n\(content)\n```\n")
                includedCount += 1
                totalChars += content.count
            } else {
                skippedBinary += 1
                sections.append("### `\(file.relativePath)`\n_(не удалось прочитать как текст)_\n")
            }
        }

        let finalOutput = sections.joined(separator: "\n")
        copyText(finalOutput)

        let approxTokens = max(1, totalChars / 4)
        var summary = "Скопировано для AI: \(includedCount) ф. (~\(approxTokens) токенов)"
        if skippedBinary > 0 || skippedLarge > 0 {
            summary += " · пропущено: \(skippedBinary + skippedLarge)"
        }
        return summary
    }

    static func copyProjectTreeForAI(_ project: ProjectItem) -> String {
        var lines: [String] = []
        lines.append("# \(project.name)")
        lines.append("Путь: \(project.url.path)")
        lines.append("Размер: \(Formatters.bytes(project.totalSize)) | Файлов: \(project.fileCount) | Папок: \(project.folderCount)")
        if !project.detectedStack.isEmpty {
            lines.append("Стек: \(project.detectedStack.joined(separator: ", "))")
        }
        lines.append("")
        lines.append("## Структура файлов:")

        let sortedPaths = project.files.map(\.relativePath).sorted()
        let limit = 400
        for path in sortedPaths.prefix(limit) {
            lines.append("- \(path)")
        }
        if sortedPaths.count > limit {
            lines.append("... и ещё \(sortedPaths.count - limit) файлов")
        }

        copyText(lines.joined(separator: "\n"))
        return "Скопирована структура проекта (\(min(sortedPaths.count, limit)) путей)"
    }

    static func revealInFinder(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }

    static func openFile(_ url: URL) {
        NSWorkspace.shared.open(url)
    }

    static func openInBrowser(_ url: URL) {
        if let probe = URL(string: "https://example.com"),
           let browserURL = NSWorkspace.shared.urlForApplication(toOpen: probe) {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = true
            NSWorkspace.shared.open([url], withApplicationAt: browserURL, configuration: config)
        } else {
            NSWorkspace.shared.open(url)
        }
    }

    static func openInTerminal(_ folderURL: URL) {
        let terminalURL = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app")
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open([folderURL], withApplicationAt: terminalURL, configuration: config)
    }

    struct InstalledEditor: Identifiable, Sendable {
        let name: String
        let appURL: URL
        var id: String { appURL.path }
    }

    static func detectInstalledEditors() -> [InstalledEditor] {
        let candidates: [(String, String)] = [
            ("Cursor", "/Applications/Cursor.app"),
            ("VS Code", "/Applications/Visual Studio Code.app"),
            ("Xcode", "/Applications/Xcode.app"),
            ("Zed", "/Applications/Zed.app")
        ]
        let fm = FileManager.default
        return candidates.compactMap { name, path in
            fm.fileExists(atPath: path) ? InstalledEditor(name: name, appURL: URL(fileURLWithPath: path)) : nil
        }
    }

    static func openInEditor(_ folderURL: URL, appURL: URL) {
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.open([folderURL], withApplicationAt: appURL, configuration: config)
    }

    static func readPreviewTextAsync(from file: FileEntry, maxBytes: Int = 64 * 1024) async -> String {
        await Task.detached(priority: .userInitiated) {
            guard file.isTextLikely else {
                return "Предпросмотр недоступен для бинарного файла (\(Formatters.bytes(file.size)))."
            }
            guard let handle = try? FileHandle(forReadingFrom: file.url) else {
                return "Не удалось открыть файл для чтения."
            }
            defer { try? handle.close() }
            let data = handle.readData(ofLength: maxBytes)
            guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else {
                return "Файл не является UTF-8 текстом."
            }
            if file.size > Int64(maxBytes) {
                return text + "\n\n... [показаны первые \(Formatters.bytes(Int64(maxBytes))) из \(Formatters.bytes(file.size))]"
            }
            return text
        }.value
    }

    static func readPreviewText(from file: FileEntry, maxBytes: Int = 64 * 1024) -> String {
        guard file.isTextLikely else {
            return "Предпросмотр недоступен для бинарного файла (\(Formatters.bytes(file.size)))."
        }
        guard let handle = try? FileHandle(forReadingFrom: file.url) else {
            return "Не удалось открыть файл для чтения."
        }
        defer { try? handle.close() }
        let data = handle.readData(ofLength: maxBytes)
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else {
            return "Файл не является UTF-8 текстом."
        }
        if file.size > Int64(maxBytes) {
            return text + "\n\n... [показаны первые \(Formatters.bytes(Int64(maxBytes))) из \(Formatters.bytes(file.size))]"
        }
        return text
    }
}
