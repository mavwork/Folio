import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @Bindable var state: AppState

    var body: some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                topBar
                Rectangle().fill(BraunTheme.border).frame(height: 1)

                HStack(spacing: 0) {
                    sidebar
                        .frame(width: 300)
                    Rectangle().fill(BraunTheme.border).frame(width: 1)

                    Group {
                        if let project = state.selectedProject {
                            ProjectDetailView(state: state, project: project)
                        } else if state.isScanning {
                            VStack(spacing: 10) {
                                ProgressView()
                                    .controlSize(.regular)
                                Text("Сканирование проектов...")
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(BraunTheme.textSecondary)
                            }
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .background(BraunTheme.bgCanvas)
                        } else {
                            emptyState
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(BraunTheme.bgCanvas)

            // Crisp Industrial Toast
            if let toast = state.toastMessage {
                HStack(spacing: 8) {
                    Circle()
                        .fill(BraunTheme.accent)
                        .frame(width: 7, height: 7)
                    Text(toast)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(BraunTheme.textOnDark)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(BraunTheme.bgSelected, in: RoundedRectangle(cornerRadius: 6))
                .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                .padding(.bottom, 18)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if state.isCommandPaletteOpen {
                CommandPaletteView(state: state)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.16), value: state.toastMessage)
        .animation(.easeOut(duration: 0.14), value: state.isCommandPaletteOpen)
        .sheet(item: $state.previewFile) { file in
            FilePreviewSheet(file: file, state: state)
        }
        .onDrop(of: [.fileURL], isTargeted: nil) { providers in
            for provider in providers {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in
                        state.handleIncomingURLs([url])
                    }
                }
            }
            return true
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(BraunTheme.accent)
                        .frame(width: 8, height: 8)
                    Text("PROJECTHUB")
                        .font(.system(size: 12, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(BraunTheme.textPrimary)
                }

                Rectangle()
                    .fill(BraunTheme.border)
                    .frame(width: 1, height: 14)

                Text("\(state.visibleProjects.count) проектов · \(Formatters.bytes(state.totalProjectsSize)) · \(state.totalFilesCount) ф.")
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(BraunTheme.textSecondary)

                if state.isScanning {
                    ProgressView()
                        .controlSize(.mini)
                        .padding(.leading, 4)
                }
            }

            Spacer()

            // Ignore cache switch
            Button {
                state.ignoreBuildFolders.toggle()
            } label: {
                HStack(spacing: 6) {
                    Circle()
                        .fill(state.ignoreBuildFolders ? BraunTheme.accent : BraunTheme.border)
                        .frame(width: 6, height: 6)
                    Text("Без кэша")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .foregroundStyle(BraunTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Игнорировать node_modules, .git, .build, DerivedData, venv, dist")

            // Whole Mac scan
            Button {
                state.scanWholeMac()
            } label: {
                Text("Весь Mac")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(BraunTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(state.isScanning)
            .help("Пересканировать все папки проектов на Mac (⌘⇧R)")

            // Add Folder
            Button {
                state.pickAndAddFolder()
            } label: {
                Text("+ Папка")
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(BraunTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .help("Добавить папку с проектами (⌘O)")

            // Braun Signal Orange ⌘K Action
            Button {
                state.commandQuery = ""
                state.isCommandPaletteOpen = true
            } label: {
                HStack(spacing: 5) {
                    Text("⌘K")
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    Text("Поиск")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 5.5)
                .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .background(BraunTheme.bgHeader)
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundStyle(BraunTheme.textMuted)
                    TextField("Фильтр проектов...", text: $state.projectSearchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .foregroundStyle(BraunTheme.textPrimary)
                    if !state.projectSearchText.isEmpty {
                        Button {
                            state.projectSearchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(BraunTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(BraunTheme.bgCanvas, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))

                HStack {
                    Text("ПРОЕКТЫ · \(state.filteredProjects.count)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.6)
                        .foregroundStyle(BraunTheme.textMuted)
                    Spacer()
                    Menu {
                        ForEach(ProjectSortOption.allCases) { opt in
                            Button {
                                state.projectSort = opt
                            } label: {
                                HStack {
                                    Text(opt.rawValue)
                                    if state.projectSort == opt {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(state.projectSort.rawValue)
                                .font(.system(size: 11, design: .monospaced))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9))
                        }
                        .foregroundStyle(BraunTheme.textSecondary)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                if !state.rootFolders.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Button {
                            state.showRootsSection.toggle()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: state.showRootsSection ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 9, weight: .semibold))
                                Text("Источники (\(state.rootFolders.count))")
                                    .font(.system(size: 11, design: .monospaced))
                                Spacer()
                            }
                            .foregroundStyle(BraunTheme.textMuted)
                        }
                        .buttonStyle(.plain)

                        if state.showRootsSection {
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(state.rootFolders, id: \.self) { root in
                                    HStack(spacing: 6) {
                                        Text(root.path.replacingOccurrences(of: FileManager.default.homeDirectoryForCurrentUser.path, with: "~"))
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(BraunTheme.textSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Spacer()
                                        Button {
                                            state.removeRootFolder(root)
                                        } label: {
                                            Image(systemName: "xmark")
                                                .font(.system(size: 9))
                                                .foregroundStyle(BraunTheme.textMuted)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(BraunTheme.bgCanvas, in: RoundedRectangle(cornerRadius: 4))
                                }
                            }
                        }
                    }
                }
            }
            .padding(12)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            // Clean Braun Project List
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(state.filteredProjects) { project in
                        let isSelected = state.selectedProjectID == project.id
                        BraunProjectRow(project: project, isSelected: isSelected)
                            .contentShape(Rectangle())
                            .onTapGesture {
                                state.selectProject(project.id)
                            }
                            .contextMenu {
                                Button("Открыть в Finder") {
                                    ClipboardHelper.revealInFinder([project.url])
                                }
                                Button("Копировать путь") {
                                    ClipboardHelper.copyText(project.url.path)
                                    state.showToast("Путь скопирован")
                                }
                                Button("Копировать структуру") {
                                    let msg = ClipboardHelper.copyProjectTreeForAI(project)
                                    state.showToast(msg)
                                }
                                Divider()
                                Button("Скрыть проект") {
                                    state.hideProject(project)
                                }
                            }

                        if !isSelected {
                            Rectangle()
                                .fill(BraunTheme.borderSubtle)
                                .frame(height: 1)
                                .padding(.horizontal, 12)
                        }
                    }
                }
                .padding(.vertical, 6)
            }

            // Hidden Projects Footer
            if !state.hiddenProjects.isEmpty {
                Rectangle().fill(BraunTheme.border).frame(height: 1)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Button {
                            state.showHiddenSection.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: state.showHiddenSection ? "chevron.down" : "chevron.right")
                                    .font(.system(size: 9, weight: .semibold))
                                Text("Скрытые (\(state.hiddenProjects.count))")
                                    .font(.system(size: 11, design: .monospaced))
                            }
                            .foregroundStyle(BraunTheme.textSecondary)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        if state.showHiddenSection {
                            Button("Показать все") {
                                state.unhideAllProjects()
                            }
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(BraunTheme.accent)
                            .buttonStyle(.plain)
                        }
                    }

                    if state.showHiddenSection {
                        ScrollView {
                            VStack(spacing: 4) {
                                ForEach(state.hiddenProjects) { hidden in
                                    HStack(spacing: 6) {
                                        Text(hidden.name)
                                            .font(.system(size: 11, design: .monospaced))
                                            .foregroundStyle(BraunTheme.textPrimary)
                                            .lineLimit(1)
                                        Spacer()
                                        Button("Вернуть") {
                                            state.unhideProject(hidden)
                                        }
                                        .font(.system(size: 10.5, weight: .medium))
                                        .foregroundStyle(BraunTheme.accent)
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(BraunTheme.bgCanvas, in: RoundedRectangle(cornerRadius: 4))
                                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.borderSubtle, lineWidth: 1))
                                }
                            }
                        }
                        .frame(maxHeight: 130)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(BraunTheme.bgHeader)
            }
        }
        .background(BraunTheme.bgSidebar)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Text("Проекты не найдены")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(BraunTheme.textPrimary)
            Text("Нажмите «Весь Mac» или добавьте папку с проектами.")
                .font(.system(size: 12))
                .foregroundStyle(BraunTheme.textSecondary)

            HStack(spacing: 8) {
                Button("Сканировать весь Mac") {
                    state.scanWholeMac()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                .buttonStyle(.plain)

                Button("Выбрать папку") {
                    state.pickAndAddFolder()
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(BraunTheme.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(BraunTheme.bgCanvas)
    }
}

struct BraunProjectRow: View {
    let project: ProjectItem
    let isSelected: Bool

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    if isSelected {
                        Circle()
                            .fill(BraunTheme.accent)
                            .frame(width: 7, height: 7)
                    }
                    Text(project.name)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? BraunTheme.textOnDark : BraunTheme.textPrimary)
                        .lineLimit(1)
                }

                HStack(spacing: 6) {
                    Text("\(project.fileCount) ф.")
                    Text("·")
                    Text(Formatters.relativeDate(project.modifiedDate))
                    if let stack = project.detectedStack.first {
                        Text("·")
                        Text(stack)
                    }
                }
                .font(.system(size: 10.5, design: .monospaced))
                .foregroundStyle(isSelected ? BraunTheme.textOnDark.opacity(0.65) : BraunTheme.textMuted)
                .lineLimit(1)
            }

            Spacer(minLength: 6)

            Text(Formatters.compactBytes(project.totalSize))
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(isSelected ? BraunTheme.textOnDark : BraunTheme.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: isSelected ? 6 : 0)
                .fill(isSelected ? BraunTheme.bgSelected : Color.clear)
                .padding(.horizontal, isSelected ? 6 : 0)
        )
    }
}
