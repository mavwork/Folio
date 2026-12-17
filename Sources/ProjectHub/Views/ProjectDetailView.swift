import SwiftUI

struct ProjectDetailView: View {
    @Bindable var state: AppState
    let project: ProjectItem

    var body: some View {
        VStack(spacing: 0) {
            // Header
            headerRow
                .padding(.horizontal, 20)
                .padding(.vertical, 16)
                .background(BraunTheme.bgCanvas)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            // Braun Technical Spec Strip
            specStrip

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            // Mode Switcher: Файлы | GitHub и Сейф
            modeTabBar
            Rectangle().fill(BraunTheme.border).frame(height: 1)

            if state.detailViewMode == .git {
                GitSafetyView(state: state, project: project)
            } else {
                // Type Breakdown Strip
                if !project.typeBreakdown.isEmpty {
                    breakdownStrip
                    Rectangle().fill(BraunTheme.border).frame(height: 1)
                }

                // Files Toolbar
                filesToolbar
                Rectangle().fill(BraunTheme.border).frame(height: 1)

                // File Table
                filesTable

                // Bottom Action Bar
                Rectangle().fill(BraunTheme.border).frame(height: 1)
                bottomBar
            }
        }
        .background(BraunTheme.bgCanvas)
    }

    // MARK: - Header

    private var headerRow: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 8) {
                    Text(project.name)
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .lineLimit(1)

                    ForEach(project.detectedStack.prefix(4), id: \.self) { tag in
                        Text(tag.uppercased())
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(BraunTheme.textSecondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2.5)
                            .background(BraunTheme.bgHeader, in: RoundedRectangle(cornerRadius: 3))
                            .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(BraunTheme.border, lineWidth: 1))
                    }
                }

                Button {
                    ClipboardHelper.copyText(project.url.path)
                    state.showToast("Путь к проекту скопирован")
                } label: {
                    HStack(spacing: 5) {
                        Text(project.displayPath)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(BraunTheme.textMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                            .foregroundStyle(BraunTheme.textMuted)
                    }
                }
                .buttonStyle(.plain)
                .help("Нажмите, чтобы скопировать полный путь")
            }

            Spacer()

            HStack(spacing: 6) {
                if let primaryEditor = state.installedEditors.first {
                    braunButton(title: primaryEditor.name, shortcut: nil) {
                        ClipboardHelper.openInEditor(project.url, appURL: primaryEditor.appURL)
                    }
                }
                braunButton(title: "Терминал", shortcut: nil) {
                    ClipboardHelper.openInTerminal(project.url)
                }
                braunButton(title: "Finder", shortcut: nil) {
                    ClipboardHelper.revealInFinder([project.url])
                }
                braunButton(title: "Путь", shortcut: "⌘⇧C") {
                    state.copySelectedPaths(relative: false)
                }
                braunButton(title: "Дерево", shortcut: "⌘T") {
                    state.copyCurrentProjectTree()
                }
                Button {
                    state.hideProject(project)
                } label: {
                    Text("Скрыть")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(BraunTheme.textMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(BraunTheme.bgCard, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help("Скрыть проект из списка")
            }
        }
    }

    // MARK: - Braun Spec Strip

    private var specStrip: some View {
        HStack(spacing: 0) {
            specCell(label: "РАЗМЕР", value: Formatters.bytes(project.totalSize))
            Rectangle().fill(BraunTheme.border).frame(width: 1)
            specCell(label: "ФАЙЛЫ", value: "\(project.fileCount)")
            Rectangle().fill(BraunTheme.border).frame(width: 1)
            specCell(label: "ПАПКИ", value: "\(project.folderCount)")
            Rectangle().fill(BraunTheme.border).frame(width: 1)
            if let top = project.typeBreakdown.first {
                specCell(label: "ОСНОВНОЙ ТИП", value: "\(top.category.rawValue) \(Int(round(top.share * 100)))%")
                Rectangle().fill(BraunTheme.border).frame(width: 1)
            }
            specCell(label: "ОБНОВЛЁН", value: Formatters.shortDate(project.modifiedDate))
        }
        .frame(height: 54)
        .background(BraunTheme.bgCard)
    }

    private func specCell(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                .tracking(0.6)
                .foregroundStyle(BraunTheme.textMuted)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .monospaced))
                .foregroundStyle(BraunTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
    }

    // MARK: - Mode Tab Bar

    private var modeTabBar: some View {
        HStack(spacing: 6) {
            ForEach(DetailViewMode.allCases) { mode in
                let active = state.detailViewMode == mode
                Button {
                    state.detailViewMode = mode
                    if mode == .git {
                        state.refreshGitStatus()
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(mode.rawValue)
                            .font(.system(size: 11.5, weight: active ? .semibold : .medium))
                        if mode == .git {
                            if !state.gitStatus.isGitRepo {
                                Text("не привязан")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(active ? BraunTheme.textOnDark.opacity(0.75) : BraunTheme.textMuted)
                            } else if !state.gitStatus.changedFiles.isEmpty {
                                HStack(spacing: 4) {
                                    Circle()
                                        .fill(BraunTheme.accent)
                                        .frame(width: 6, height: 6)
                                    Text("\(state.gitStatus.changedFiles.count) изм.")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                }
                                .foregroundStyle(active ? BraunTheme.textOnDark : BraunTheme.accent)
                            } else {
                                Text(state.gitStatus.branch)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundStyle(active ? BraunTheme.textOnDark.opacity(0.75) : BraunTheme.textMuted)
                            }
                        }
                    }
                    .foregroundStyle(active ? BraunTheme.textOnDark : BraunTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(active ? BraunTheme.bgSelected : BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(active ? BraunTheme.bgSelected : BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }

            Spacer()

            if state.gitStatus.isGitRepo && state.detailViewMode == .list {
                Button {
                    state.detailViewMode = .git
                    state.refreshGitStatus()
                } label: {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(state.gitStatus.changedFiles.isEmpty ? Color.green : BraunTheme.accent)
                            .frame(width: 6, height: 6)
                        Text(state.gitStatus.changedFiles.isEmpty ? "Git: \(state.gitStatus.branch)" : "Сделать чекпоинт (\(state.gitStatus.changedFiles.count) изм.)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(BraunTheme.textSecondary)
                    }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(BraunTheme.bgHeader)
    }

    // MARK: - Type Breakdown

    private var breakdownStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { geo in
                HStack(spacing: 1.5) {
                    ForEach(project.typeBreakdown) { stat in
                        let active = state.selectedCategoryFilter == nil || state.selectedCategoryFilter == stat.category
                        Rectangle()
                            .fill(stat.category.color.opacity(active ? 1.0 : 0.25))
                            .frame(width: max(4, geo.size.width * stat.share))
                            .onTapGesture {
                                state.selectedCategoryFilter = (state.selectedCategoryFilter == stat.category) ? nil : stat.category
                            }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 2))
            }
            .frame(height: 5)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    if state.selectedCategoryFilter != nil {
                        Button("Все") {
                            state.selectedCategoryFilter = nil
                        }
                        .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3.5)
                        .background(BraunTheme.bgHeader, in: RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.border, lineWidth: 1))
                        .buttonStyle(.plain)
                    }

                    ForEach(project.typeBreakdown) { stat in
                        let selected = state.selectedCategoryFilter == stat.category
                        Button {
                            state.selectedCategoryFilter = selected ? nil : stat.category
                        } label: {
                            HStack(spacing: 5) {
                                Rectangle()
                                    .fill(stat.category.color)
                                    .frame(width: 7, height: 7)
                                Text(stat.category.rawValue)
                                    .foregroundStyle(selected ? BraunTheme.textOnDark : BraunTheme.textPrimary)
                                Text("\(stat.count)")
                                    .foregroundStyle(selected ? BraunTheme.textOnDark.opacity(0.7) : BraunTheme.textMuted)
                            }
                            .font(.system(size: 10.5, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(selected ? BraunTheme.bgSelected : BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 4))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(selected ? BraunTheme.bgSelected : BraunTheme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }

                    if !project.topExtensions.isEmpty {
                        Rectangle()
                            .fill(BraunTheme.border)
                            .frame(width: 1, height: 14)
                            .padding(.horizontal, 2)

                        ForEach(project.topExtensions.prefix(8)) { extStat in
                            Button {
                                if extStat.ext != "(без расш.)" {
                                    let clean = extStat.ext.replacingOccurrences(of: ".", with: "")
                                    state.fileSearchText = (state.fileSearchText == clean) ? "" : clean
                                }
                            } label: {
                                Text("\(extStat.ext) \(extStat.count)")
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(BraunTheme.textSecondary)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3.5)
                                    .background(BraunTheme.bgCard, in: RoundedRectangle(cornerRadius: 4))
                                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.borderSubtle, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .help("Размер: \(Formatters.bytes(extStat.totalSize))")
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(BraunTheme.bgCanvas)
    }

    // MARK: - Files Toolbar

    private var filesToolbar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11))
                    .foregroundStyle(BraunTheme.textMuted)
                TextField("Фильтр файлов...", text: $state.fileSearchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(BraunTheme.textPrimary)
                if !state.fileSearchText.isEmpty {
                    Button {
                        state.fileSearchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(BraunTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
            .frame(maxWidth: 300)

            Menu {
                ForEach(FileSortOption.allCases) { opt in
                    Button {
                        state.fileSort = opt
                    } label: {
                        HStack {
                            Text(opt.rawValue)
                            if state.fileSort == opt {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                HStack(spacing: 4) {
                    Text(state.fileSort.rawValue)
                        .font(.system(size: 11, design: .monospaced))
                    Image(systemName: "chevron.down")
                        .font(.system(size: 9))
                }
                .foregroundStyle(BraunTheme.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()

            Spacer()

            Text("\(state.filteredFiles.count) файлов")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(BraunTheme.textMuted)

            if !state.selectedFileIDs.isEmpty {
                Button {
                    state.clearFileSelection()
                } label: {
                    Text("Снять (\(state.selectedFileIDs.count))")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(BraunTheme.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4.5)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.accent.opacity(0.5), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(BraunTheme.bgCard)
    }

    // MARK: - File Table

    private var filesTable: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Text("ФАЙЛ")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("ИЗМЕНЁН")
                    .frame(width: 88, alignment: .trailing)
                Text("РАЗМЕР")
                    .frame(width: 68, alignment: .trailing)
                Text("ДЕЙСТВИЯ")
                    .frame(width: 146, alignment: .trailing)
            }
            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
            .tracking(0.6)
            .foregroundStyle(BraunTheme.textMuted)
            .padding(.horizontal, 20)
            .padding(.vertical, 7)
            .background(BraunTheme.bgHeader)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(state.visibleFilesSlice) { file in
                        let isSelected = state.selectedFileIDs.contains(file.id)
                        BraunFileRow(
                            file: file,
                            isSelected: isSelected,
                            state: state
                        )
                        Rectangle()
                            .fill(BraunTheme.borderSubtle)
                            .frame(height: 1)
                    }

                    if state.hasMoreFiles {
                        Button {
                            state.loadMoreFiles()
                        } label: {
                            Text("Показать ещё (показано \(state.visibleFilesSlice.count) из \(state.filteredFiles.count))")
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(BraunTheme.accent)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(BraunTheme.bgCard)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .background(BraunTheme.bgCanvas)
        }
    }

    // MARK: - Bottom Action Bar

    private var bottomBar: some View {
        let selected = state.selectedFiles
        let totalSelectedBytes = selected.reduce(Int64(0)) { $0 + $1.size }

        return HStack(spacing: 10) {
            if !selected.isEmpty {
                HStack(spacing: 8) {
                    Circle()
                        .fill(BraunTheme.accent)
                        .frame(width: 7, height: 7)
                    Text("Выбрано: \(selected.count)")
                        .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(BraunTheme.textPrimary)
                    Text("·")
                        .foregroundStyle(BraunTheme.textMuted)
                    Text(Formatters.bytes(totalSelectedBytes))
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(BraunTheme.textSecondary)
                }

                Spacer()

                braunButton(title: "Отн. пути", shortcut: nil) {
                    state.copySelectedPaths(relative: true)
                }
                braunButton(title: "В Finder", shortcut: nil) {
                    ClipboardHelper.revealInFinder(selected.map(\.url))
                }
                braunButton(title: "Файлы (⌘V)", shortcut: nil) {
                    ClipboardHelper.copyFileURLsForFinder(selected.map(\.url))
                    state.showToast("Скопировано файлов для Finder: \(selected.count)")
                }

                Button {
                    state.copySelectedPaths(relative: false)
                } label: {
                    Text("Копировать пути")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(BraunTheme.textOnDark)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(BraunTheme.bgSelected, in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
            } else {
                Text("Клик — выбрать · Двойной клик — предпросмотр")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(BraunTheme.textMuted)
                Spacer()
                Text("⌘K поиск · ⌘⇧C путь · ⌘T дерево · ⌘⇧R весь Mac")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(BraunTheme.textMuted)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 9)
        .background(BraunTheme.bgHeader)
    }

    private func braunButton(title: String, shortcut: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(BraunTheme.textMuted)
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(BraunTheme.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5.5)
            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

struct BraunFileRow: View {
    let file: FileEntry
    let isSelected: Bool
    let state: AppState

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: isSelected ? "square.fill" : "square")
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? BraunTheme.accent : BraunTheme.border)

                Text(file.relativePath)
                    .font(.system(size: 12, design: .monospaced))
                    .fontWeight(isSelected ? .medium : .regular)
                    .foregroundStyle(BraunTheme.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(Formatters.relativeDate(file.modifiedDate))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(BraunTheme.textMuted)
                .frame(width: 88, alignment: .trailing)

            Text(Formatters.compactBytes(file.size))
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(BraunTheme.textSecondary)
                .frame(width: 68, alignment: .trailing)

            HStack(spacing: 8) {
                if file.isHTML {
                    Button {
                        ClipboardHelper.openInBrowser(file.url)
                    } label: {
                        Text("Браузер ↗")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                    .help("Открыть HTML в браузере")
                }

                if file.isTextLikely {
                    Button {
                        state.previewFile = file
                    } label: {
                        Image(systemName: "eye")
                    }
                    .buttonStyle(.plain)
                    .help("Предпросмотр")
                }

                Button {
                    let msg = ClipboardHelper.copyPaths([file], relative: false)
                    state.showToast(msg)
                } label: {
                    Image(systemName: "doc.on.doc")
                }
                .buttonStyle(.plain)
                .help("Копировать путь")

                Button {
                    ClipboardHelper.revealInFinder([file.url])
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(.plain)
                .help("Показать в Finder")
            }
            .font(.system(size: 11))
            .foregroundStyle(BraunTheme.textMuted)
            .frame(width: 146, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .background(isSelected ? BraunTheme.bgRowSelected : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            if file.isHTML {
                ClipboardHelper.openInBrowser(file.url)
            } else if file.isTextLikely {
                state.previewFile = file
            } else {
                ClipboardHelper.openFile(file.url)
            }
        }
        .onTapGesture(count: 1) {
            state.toggleFileSelection(file)
        }
        .contextMenu {
            if file.isHTML {
                Button("Открыть в браузере") {
                    ClipboardHelper.openInBrowser(file.url)
                }
            }
            Button("Предпросмотр") {
                state.previewFile = file
            }
            Divider()
            Button("Копировать полный путь") {
                let msg = ClipboardHelper.copyPaths([file], relative: false)
                state.showToast(msg)
            }
            Button("Копировать относительный путь") {
                let msg = ClipboardHelper.copyPaths([file], relative: true)
                state.showToast(msg)
            }
            if file.isTextLikely {
                Button("Копировать содержимое файла") {
                    ClipboardHelper.copyText(ClipboardHelper.readPreviewText(from: file, maxBytes: 512 * 1024))
                    state.showToast("Содержимое «\(file.name)» скопировано")
                }
            }
            Button("Копировать файл (для Finder)") {
                ClipboardHelper.copyFileURLsForFinder([file.url])
                state.showToast("Файл скопирован в буфер Finder")
            }
            Divider()
            Button("Показать в Finder") {
                ClipboardHelper.revealInFinder([file.url])
            }
            Button("Открыть") {
                ClipboardHelper.openFile(file.url)
            }
        }
    }
}

struct FilePreviewSheet: View {
    let file: FileEntry
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.name)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(BraunTheme.textPrimary)
                    Text("\(file.relativePath) · \(Formatters.bytes(file.size))")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(BraunTheme.textMuted)
                }
                Spacer()

                if file.isHTML {
                    Button {
                        ClipboardHelper.openInBrowser(file.url)
                    } label: {
                        Text("Открыть в браузере ↗")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                }

                Button {
                    ClipboardHelper.copyText(state.previewText)
                    state.showToast("Содержимое «\(file.name)» скопировано")
                } label: {
                    Text("Копировать текст")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(BraunTheme.textOnDark)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(BraunTheme.bgSelected, in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)

                Button {
                    let msg = ClipboardHelper.copyPaths([file], relative: false)
                    state.showToast(msg)
                } label: {
                    Text("Путь")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)

                Button {
                    dismiss()
                } label: {
                    Text("Закрыть")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(BraunTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
            .padding(14)
            .background(BraunTheme.bgHeader)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            ScrollView([.vertical, .horizontal]) {
                Text(state.previewText)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(BraunTheme.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
            .background(BraunTheme.bgCanvas)
        }
        .frame(width: 800, height: 560)
        .task(id: file.id) {
            state.previewText = "Загрузка..."
            state.previewText = await ClipboardHelper.readPreviewTextAsync(from: file)
        }
    }
}
