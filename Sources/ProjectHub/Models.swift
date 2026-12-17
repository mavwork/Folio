import AppKit
import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case en = "EN"
    case ru = "RU"

    var id: String { rawValue }

    var locale: Locale {
        Locale(identifier: self == .en ? "en_US" : "ru_RU")
    }
}

enum FileCategory: String, CaseIterable, Sendable, Identifiable, Hashable, Codable {
    case code = "Код"
    case data = "Конфиги"
    case document = "Документы"
    case image = "Графика"
    case media = "Медиа"
    case archive = "Архивы"
    case other = "Прочее"

    var id: String { rawValue }

    func label(_ lang: AppLanguage) -> String {
        switch (self, lang) {
        case (.code, .en): return "Code"
        case (.data, .en): return "Config"
        case (.document, .en): return "Docs"
        case (.image, .en): return "Images"
        case (.media, .en): return "Media"
        case (.archive, .en): return "Archives"
        case (.other, .en): return "Other"
        default: return rawValue
        }
    }

    var color: Color {
        switch self {
        case .code: return BraunTheme.textPrimary
        case .data: return Color(nsColor: NSColor(name: nil) { app in
            app.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedRed: 0.52, green: 0.64, blue: 0.53, alpha: 1)
                : NSColor(calibratedRed: 0.357, green: 0.420, blue: 0.361, alpha: 1)
        })
        case .document: return Color(nsColor: NSColor(name: nil) { app in
            app.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedRed: 0.80, green: 0.63, blue: 0.43, alpha: 1)
                : NSColor(calibratedRed: 0.651, green: 0.486, blue: 0.322, alpha: 1)
        })
        case .image: return Color(nsColor: NSColor(name: nil) { app in
            app.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(calibratedRed: 0.72, green: 0.52, blue: 0.47, alpha: 1)
                : NSColor(calibratedRed: 0.494, green: 0.353, blue: 0.322, alpha: 1)
        })
        case .media: return BraunTheme.accent
        case .archive: return BraunTheme.textSecondary
        case .other: return BraunTheme.textMuted
        }
    }

    var systemImage: String {
        switch self {
        case .code: return "chevron.left.forwardslash.chevron.right"
        case .data: return "doc.badge.gearshape"
        case .document: return "doc.text"
        case .image: return "photo"
        case .media: return "play.rectangle"
        case .archive: return "archivebox"
        case .other: return "doc"
        }
    }

    static func classify(extension ext: String, fileName: String) -> FileCategory {
        let lowerExt = ext.lowercased()
        let lowerName = fileName.lowercased()

        if lowerName == "dockerfile" || lowerName == "makefile" || lowerName == "podfile" || lowerName == "gemfile" || lowerName == "rakefile" {
            return .code
        }

        if codeExtensions.contains(lowerExt) { return .code }
        if dataExtensions.contains(lowerExt) { return .data }
        if documentExtensions.contains(lowerExt) { return .document }
        if imageExtensions.contains(lowerExt) { return .image }
        if mediaExtensions.contains(lowerExt) { return .media }
        if archiveExtensions.contains(lowerExt) { return .archive }
        return .other
    }

    static func isTextLikely(extension ext: String, fileName: String) -> Bool {
        let lowerExt = ext.lowercased()
        let lowerName = fileName.lowercased()
        if lowerName == "dockerfile" || lowerName == "makefile" || lowerName == "readme" || lowerName == "license" || lowerName == ".gitignore" || lowerName == ".env" || lowerName.hasPrefix(".env.") {
            return true
        }
        return codeExtensions.contains(lowerExt)
            || dataExtensions.contains(lowerExt)
            || textDocumentExtensions.contains(lowerExt)
    }

    static let codeExtensions: Set<String> = [
        "swift", "m", "mm", "h", "hpp", "c", "cc", "cpp", "cs",
        "py", "js", "jsx", "ts", "tsx", "mjs", "cjs",
        "go", "rs", "java", "kt", "kts", "scala", "rb", "php",
        "sh", "zsh", "bash", "fish", "ps1", "bat",
        "html", "htm", "css", "scss", "sass", "less", "vue", "svelte",
        "sql", "graphql", "gql", "proto", "dart", "lua", "r", "zig", "ex", "exs", "erl", "clj"
    ]

    static let dataExtensions: Set<String> = [
        "json", "jsonc", "yaml", "yml", "toml", "xml", "plist",
        "ini", "cfg", "conf", "env", "properties", "csv", "tsv",
        "lock", "xcconfig", "pbxproj", "gradle"
    ]

    static let textDocumentExtensions: Set<String> = [
        "md", "markdown", "txt", "rst", "org", "tex", "log", "rtf"
    ]

    static let documentExtensions: Set<String> = [
        "md", "markdown", "txt", "rst", "org", "tex", "log", "rtf",
        "pdf", "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key", "epub"
    ]

    static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "svg", "ico", "icns",
        "heic", "heif", "bmp", "tiff", "tif", "psd", "ai", "fig", "sketch", "raw", "dng"
    ]

    static let mediaExtensions: Set<String> = [
        "mp4", "mov", "avi", "mkv", "webm", "m4v",
        "mp3", "wav", "aac", "flac", "ogg", "m4a", "aiff"
    ]

    static let archiveExtensions: Set<String> = [
        "zip", "tar", "gz", "tgz", "bz2", "xz", "7z", "rar", "dmg", "pkg", "iso", "ipa", "apk"
    ]
}

struct FileTypeStat: Identifiable, Sendable, Hashable, Codable {
    let category: FileCategory
    let count: Int
    let totalSize: Int64
    let share: Double

    var id: FileCategory { category }
}

struct ExtensionStat: Identifiable, Sendable, Hashable, Codable {
    let ext: String
    let count: Int
    let totalSize: Int64

    var id: String { ext }
}

struct FileEntry: Identifiable, Sendable, Hashable, Codable {
    let url: URL
    let relativePath: String
    let name: String
    let ext: String
    let category: FileCategory
    let size: Int64
    let modifiedDate: Date
    let isTextLikely: Bool

    var id: URL { url }

    var isHTML: Bool {
        ext == "html" || ext == "htm"
    }
}

struct ProjectItem: Identifiable, Sendable, Hashable, Codable {
    let url: URL
    let rootURL: URL
    let name: String
    let totalSize: Int64
    let fileCount: Int
    let folderCount: Int
    let modifiedDate: Date
    let createdDate: Date
    let typeBreakdown: [FileTypeStat]
    let topExtensions: [ExtensionStat]
    let detectedStack: [String]
    let files: [FileEntry]

    var id: URL { url }

    var displayPath: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if url.path.hasPrefix(home) {
            return "~" + url.path.dropFirst(home.count)
        }
        return url.path
    }
}

struct CachedScanSnapshot: Codable, Sendable {
    let scannedAt: Date
    let roots: [String]
    let projects: [ProjectItem]
}

enum ProjectSortOption: String, CaseIterable, Identifiable {
    case modifiedDesc = "Date ↓"
    case modifiedAsc = "Date ↑"
    case sizeDesc = "Size ↓"
    case sizeAsc = "Size ↑"
    case filesDesc = "Files ↓"
    case nameAsc = "Name A–Z"

    var id: String { rawValue }

    func label(_ lang: AppLanguage) -> String {
        if lang == .en { return rawValue }
        switch self {
        case .modifiedDesc: return "Дата ↓"
        case .modifiedAsc: return "Дата ↑"
        case .sizeDesc: return "Размер ↓"
        case .sizeAsc: return "Размер ↑"
        case .filesDesc: return "Файлы ↓"
        case .nameAsc: return "Имя А–Я"
        }
    }
}

enum FileSortOption: String, CaseIterable, Identifiable {
    case sizeDesc = "Size ↓"
    case modifiedDesc = "Date ↓"
    case nameAsc = "Name A–Z"
    case extAsc = "Type"

    var id: String { rawValue }

    func label(_ lang: AppLanguage) -> String {
        if lang == .en { return rawValue }
        switch self {
        case .sizeDesc: return "Размер ↓"
        case .modifiedDesc: return "Дата ↓"
        case .nameAsc: return "Имя А–Я"
        case .extAsc: return "Тип"
        }
    }
}

enum Formatters {
    private static let lock = NSLock()

    private nonisolated(unsafe) static let byteFormatter: ByteCountFormatter = {
        let f = ByteCountFormatter()
        f.countStyle = .file
        return f
    }()

    private static let shortDateFormatterEN: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private static let shortDateFormatterRU: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private nonisolated(unsafe) static let relativeDateFormatterEN: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "en_US")
        f.unitsStyle = .abbreviated
        return f
    }()

    private nonisolated(unsafe) static let relativeDateFormatterRU: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "ru_RU")
        f.unitsStyle = .abbreviated
        return f
    }()

    static func bytes(_ count: Int64) -> String {
        let kb = Double(count) / 1000.0
        let mb = kb / 1000.0
        let gb = mb / 1000.0
        if gb >= 1.0 { return String(format: "%.2f GB", gb) }
        if mb >= 1.0 { return String(format: "%.1f MB", mb) }
        if kb >= 1.0 { return String(format: "%.0f KB", kb) }
        return "\(count) B"
    }

    static func compactBytes(_ count: Int64) -> String {
        let kb = Double(count) / 1024.0
        let mb = kb / 1024.0
        let gb = mb / 1024.0
        if gb >= 1.0 { return String(format: "%.2fG", gb) }
        if mb >= 1.0 { return String(format: "%.1fM", mb) }
        if kb >= 1.0 { return String(format: "%.0fK", kb) }
        return "\(count)B"
    }

    static func shortDate(_ date: Date, lang: AppLanguage = .en) -> String {
        lock.withLock {
            (lang == .en ? shortDateFormatterEN : shortDateFormatterRU).string(from: date)
        }
    }

    static func relativeDate(_ date: Date, lang: AppLanguage = .en) -> String {
        lock.withLock {
            (lang == .en ? relativeDateFormatterEN : relativeDateFormatterRU).localizedString(for: date, relativeTo: Date())
        }
    }
}
