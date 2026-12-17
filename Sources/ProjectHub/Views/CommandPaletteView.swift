import SwiftUI

struct CommandPaletteView: View {
    @Bindable var state: AppState

    private var matchingProjects: [ProjectItem] {
        let q = state.commandQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return Array(state.filteredProjects.prefix(8)) }
        return state.visibleProjects.filter {
            $0.name.lowercased().contains(q)
                || $0.displayPath.lowercased().contains(q)
                || $0.detectedStack.contains(where: { $0.lowercased().contains(q) })
        }
        .prefix(8)
        .map { $0 }
    }

    private var matchingFiles: [FileEntry] {
        guard let project = state.selectedProject else { return [] }
        let q = state.commandQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return project.files.filter {
            $0.relativePath.lowercased().contains(q)
        }
        .prefix(6)
        .map { $0 }
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture {
                    state.isCommandPaletteOpen = false
                }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Circle()
                        .fill(BraunTheme.accent)
                        .frame(width: 8, height: 8)
                    TextField(state.t("Find project, file, or action...", "Найти проект, файл или действие..."), text: $state.commandQuery)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13.5))
                        .foregroundStyle(BraunTheme.textPrimary)
                    Text("ESC")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(BraunTheme.textMuted)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(BraunTheme.bgHeader, in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(BraunTheme.bgElevated)

                Rectangle().fill(BraunTheme.border).frame(height: 1)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            sectionHeader(state.t("ACTIONS", "ДЕЙСТВИЯ"))
                            paletteActionRow(title: state.t("Copy path of project / selected files", "Копировать путь к проекту / выбранным файлам"), shortcut: "⌘⇧C") {
                                state.isCommandPaletteOpen = false
                                state.copySelectedPaths(relative: false)
                            }
                            paletteActionRow(title: state.t("Copy project file tree", "Копировать структуру текущего проекта"), shortcut: "⌘T") {
                                state.isCommandPaletteOpen = false
                                state.copyCurrentProjectTree()
                            }
                            if let project = state.selectedProject {
                                paletteActionRow(title: state.t("Hide \"\(project.name)\"", "Скрыть проект «\(project.name)»"), shortcut: "") {
                                    state.isCommandPaletteOpen = false
                                    state.hideProject(project)
                                }
                            }
                            paletteActionRow(title: state.t("Scan whole Mac", "Пересканировать весь Mac"), shortcut: "⌘⇧R") {
                                state.isCommandPaletteOpen = false
                                state.scanWholeMac()
                            }
                            paletteActionRow(title: state.t("Add project folder...", "Добавить папку с проектами..."), shortcut: "⌘O") {
                                state.isCommandPaletteOpen = false
                                state.pickAndAddFolder()
                            }
                        }

                        if !matchingProjects.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                sectionHeader(state.t("PROJECTS (\(matchingProjects.count))", "ПРОЕКТЫ (\(matchingProjects.count))"))
                                ForEach(matchingProjects) { project in
                                    Button {
                                        state.selectProject(project.id)
                                        state.isCommandPaletteOpen = false
                                    } label: {
                                        HStack(spacing: 10) {
                                            VStack(alignment: .leading, spacing: 1) {
                                                Text(project.name)
                                                    .font(.system(size: 12.5, weight: .semibold))
                                                    .foregroundStyle(BraunTheme.textPrimary)
                                                Text(project.displayPath)
                                                    .font(.system(size: 10.5, design: .monospaced))
                                                    .foregroundStyle(BraunTheme.textMuted)
                                                    .lineLimit(1)
                                            }
                                            Spacer()
                                            Text(Formatters.compactBytes(project.totalSize))
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(BraunTheme.textSecondary)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.borderSubtle, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }

                        if !matchingFiles.isEmpty {
                            VStack(alignment: .leading, spacing: 4) {
                                sectionHeader(state.t("FILES", "ФАЙЛЫ"))
                                ForEach(matchingFiles) { file in
                                    Button {
                                        if file.isHTML {
                                            ClipboardHelper.openInBrowser(file.url)
                                        } else {
                                            state.previewFile = file
                                        }
                                        state.isCommandPaletteOpen = false
                                    } label: {
                                        HStack(spacing: 10) {
                                            Text(file.relativePath)
                                                .font(.system(size: 11.5, design: .monospaced))
                                                .foregroundStyle(BraunTheme.textPrimary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Spacer()
                                            if file.isHTML {
                                                Text(state.t("Browser ↗", "Браузер ↗"))
                                                    .font(.system(size: 10, weight: .semibold))
                                                    .foregroundStyle(BraunTheme.accent)
                                            }
                                            Text(Formatters.compactBytes(file.size))
                                                .font(.system(size: 11, design: .monospaced))
                                                .foregroundStyle(BraunTheme.textMuted)
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.borderSubtle, lineWidth: 1))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(12)
                }
                .frame(maxHeight: 380)
                .background(BraunTheme.bgCanvas)
            }
            .frame(width: 560)
            .background(BraunTheme.bgCanvas, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(BraunTheme.border, lineWidth: 1))
            .shadow(color: .black.opacity(0.22), radius: 30, y: 14)
        }
        .onExitCommand {
            state.isCommandPaletteOpen = false
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(0.6)
            .foregroundStyle(BraunTheme.textMuted)
            .padding(.horizontal, 4)
    }

    private func paletteActionRow(title: String, shortcut: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(title)
                    .font(.system(size: 12.5))
                    .foregroundStyle(BraunTheme.textPrimary)
                Spacer()
                if !shortcut.isEmpty {
                    Text(shortcut)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundStyle(BraunTheme.textSecondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(BraunTheme.bgHeader, in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.borderSubtle, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
