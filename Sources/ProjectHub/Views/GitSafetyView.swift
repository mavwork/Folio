import AppKit
import SwiftUI

struct GitSafetyView: View {
    @Bindable var state: AppState
    let project: ProjectItem

    var body: some View {
        VStack(spacing: 0) {
            if let err = state.gitErrorBanner {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(BraunTheme.accent)
                    Text(err)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .lineLimit(2)
                    Spacer()
                    Button {
                        state.gitErrorBanner = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10))
                            .foregroundStyle(BraunTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 9)
                .background(BraunTheme.accent.opacity(0.12))
                Rectangle().fill(BraunTheme.border).frame(height: 1)
            }

            if !state.gitStatus.isGitRepo {
                setupGitView
            } else {
                activeGitView
            }
        }
        .background(BraunTheme.bgCanvas)
        .sheet(isPresented: $state.showLinkGitHubSheet) {
            LinkGitHubSheet(state: state, project: project)
        }
        .sheet(isPresented: $state.showNewBranchSheet) {
            NewBranchSheet(state: state)
        }
        .sheet(item: $state.diffPreviewFile) { file in
            GitDiffSheet(file: file, state: state)
        }
        .alert(state.t("Discard all uncommitted changes?", "Откатить все несохранённые правки?"), isPresented: $state.confirmDiscardAll) {
            Button(state.t("Cancel", "Отмена"), role: .cancel) {}
            Button(state.t("Revert to Last Checkpoint", "Откатить к последнему чекпоинту"), role: .destructive) {
                state.discardAllUncommittedChanges()
            }
        } message: {
            Text(state.t(
                "All uncommitted edits and untracked files in \"\(project.name)\" will be removed, restoring the last checkpoint.",
                "Все текущие незакоммиченные изменения и новые файлы в «\(project.name)» будут удалены, проект вернётся к последнему чекпоинту."
            ))
        }
        .alert(
            state.t(
                "Rollback to checkpoint \(state.commitPendingRollback?.shortHash ?? "")?",
                "Откатиться к чекпоинту \(state.commitPendingRollback?.shortHash ?? "")?"
            ),
            isPresented: Binding(
                get: { state.commitPendingRollback != nil },
                set: { if !$0 { state.commitPendingRollback = nil } }
            )
        ) {
            Button(state.t("Cancel", "Отмена"), role: .cancel) {
                state.commitPendingRollback = nil
            }
            Button(state.t("Rollback", "Откатиться"), role: .destructive) {
                if let c = state.commitPendingRollback {
                    state.rollbackToCommit(c)
                }
            }
        } message: {
            Text(state.t(
                "A safety branch backup/before-rollback-... is created automatically before rolling back, so nothing is ever lost.",
                "Перед откатом автоматически создаётся страховочная ветка backup/before-rollback-..., так что ты ничего не потеряешь."
            ))
        }
    }

    // MARK: - Setup

    private var setupGitView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(state.t("PROJECT SAFETY & GITHUB", "ЗАЩИТА ПРОЕКТА И GITHUB"))
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(BraunTheme.textMuted)
                    Text(state.t("Link \"\(project.name)\" to GitHub", "Привяжи «\(project.name)» к GitHub"))
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(BraunTheme.textPrimary)
                    Text(state.t(
                        "Initializes Git, creates a clean .gitignore (excluding node_modules, .env, build artifacts), commits the initial checkpoint, and connects GitHub so you can snapshot before AI edits and roll back in 1 click.",
                        "Инициализирует Git, создаст чистый .gitignore (без node_modules, .env и мусора), сохранит начальный чекпоинт и подключит GitHub. После этого сможешь фиксировать рабочее состояние перед правками ИИ и откатываться за 1 клик."
                    ))
                    .font(.system(size: 12.5))
                    .foregroundStyle(BraunTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(state.t("GITHUB REPOSITORY URL", "URL РЕПОЗИТОРИЯ GITHUB"))
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(BraunTheme.textMuted)
                        Spacer()
                        Button(state.t("Create new on github.com ↗", "Создать новый на github.com ↗")) {
                            if let url = URL(string: "https://github.com/new") {
                                ClipboardHelper.openInBrowser(url)
                            }
                        }
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(BraunTheme.accent)
                        .buttonStyle(.plain)
                    }

                    TextField("https://github.com/username/project.git", text: $state.githubRemoteInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12.5, design: .monospaced))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 6))
                        .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(BraunTheme.border, lineWidth: 1))

                    Toggle(isOn: $state.pushOnLink) {
                        Text(state.t("Push initial commit immediately", "Сразу отправить первый коммит на GitHub (Push)"))
                            .font(.system(size: 12))
                            .foregroundStyle(BraunTheme.textSecondary)
                    }
                    .toggleStyle(.checkbox)

                    HStack(spacing: 10) {
                        Button {
                            state.linkCurrentProjectToGitHub()
                        } label: {
                            HStack(spacing: 6) {
                                if state.isGitBusy {
                                    ProgressView().controlSize(.mini)
                                }
                                Text(state.t("Link to GitHub", "Привязать к GitHub"))
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                        }
                        .buttonStyle(.plain)
                        .disabled(state.isGitBusy || state.githubRemoteInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    .padding(.top, 4)
                }
                .padding(16)
                .background(BraunTheme.bgCard, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(BraunTheme.border, lineWidth: 1))
            }
            .padding(24)
            .frame(maxWidth: 660, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Active Git Dashboard

    private var activeGitView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Menu {
                    ForEach(state.gitStatus.branches, id: \.self) { br in
                        Button {
                            if br != state.gitStatus.branch {
                                state.switchBranch(to: br)
                            }
                        } label: {
                            HStack {
                                Text(br)
                                if br == state.gitStatus.branch {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                    Divider()
                    Button(state.t("+ New Sandbox Branch...", "+ Новая ветка для ИИ...")) {
                        state.newBranchName = ""
                        state.showNewBranchSheet = true
                    }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.triangle.branch")
                            .font(.system(size: 11))
                            .foregroundStyle(BraunTheme.accent)
                        Text(state.gitStatus.branch)
                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                            .foregroundStyle(BraunTheme.textPrimary)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                            .foregroundStyle(BraunTheme.textMuted)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5.5)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()

                Button {
                    state.newBranchName = ""
                    state.showNewBranchSheet = true
                } label: {
                    Text(state.t("+ AI Branch", "+ Ветка для ИИ"))
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(BraunTheme.textPrimary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5.5)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(state.t("Create a sandbox branch so main stays untouched", "Создать отдельную ветку, чтобы ИИ не трогал main"))

                if state.gitStatus.branch != "main" && state.gitStatus.branch != "master" && !state.gitStatus.branch.isEmpty {
                    Button {
                        state.mergeCurrentBranchIntoMain()
                    } label: {
                        Text(state.t("Merge → main", "Слить → main"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(BraunTheme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.accent.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isGitBusy)
                    .help(state.t("Merge this branch into main", "Слить текущую ветку обратно в main"))
                }

                if let webURL = state.gitStatus.webURL {
                    Button {
                        ClipboardHelper.openInBrowser(webURL)
                    } label: {
                        HStack(spacing: 4) {
                            Text(state.gitStatus.repoDisplayName ?? "GitHub")
                                .font(.system(size: 11.5, design: .monospaced))
                            Text("↗")
                                .font(.system(size: 10))
                        }
                        .foregroundStyle(BraunTheme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5.5)
                        .background(BraunTheme.bgCard, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        state.githubRemoteInput = state.gitStatus.remoteURL ?? ""
                        state.showLinkGitHubSheet = true
                    } label: {
                        Text(state.t("Link GitHub...", "Привязать GitHub..."))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(BraunTheme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.accent.opacity(0.5), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if state.isGitBusy {
                    ProgressView().controlSize(.small)
                }

                if state.gitStatus.remoteURL != nil {
                    Button {
                        state.gitPull()
                    } label: {
                        Text(state.gitStatus.behind > 0 ? "Pull ↓\(state.gitStatus.behind)" : "Pull ↓")
                            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(BraunTheme.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5.5)
                            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isGitBusy)

                    Button {
                        state.gitPush()
                    } label: {
                        Text(state.gitStatus.ahead > 0 ? "Push ↑\(state.gitStatus.ahead)" : "Push ↑")
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(state.gitStatus.ahead > 0 ? BraunTheme.textOnDark : BraunTheme.textPrimary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5.5)
                            .background(state.gitStatus.ahead > 0 ? BraunTheme.bgSelected : BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isGitBusy)
                }

                Button {
                    state.refreshGitStatus()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11))
                        .foregroundStyle(BraunTheme.textSecondary)
                        .padding(6)
                        .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .help(state.t("Refresh Git status", "Обновить статус Git"))
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(BraunTheme.bgCard)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            // Checkpoint Creation Bar
            HStack(spacing: 8) {
                TextField(state.t("Checkpoint label (e.g. \"Before AI refactor\")", "Название чекпоинта (напр. «Перед рефакторингом ИИ»)"), text: $state.checkpointMessage)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(BraunTheme.textPrimary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))

                Button {
                    state.createCheckpoint(pushAfter: false)
                } label: {
                    Text(state.t("Save Checkpoint", "Сохранить чекпоинт"))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                }
                .buttonStyle(.plain)
                .disabled(state.isGitBusy)

                if state.gitStatus.remoteURL != nil {
                    Button {
                        state.createCheckpoint(pushAfter: true)
                    } label: {
                        Text("+ Push")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(BraunTheme.textOnDark)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(BraunTheme.bgSelected, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isGitBusy)
                }

                if !state.gitStatus.changedFiles.isEmpty {
                    Button {
                        state.confirmDiscardAll = true
                    } label: {
                        Text(state.t("Discard Changes", "Откатить правки"))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(BraunTheme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.accent.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .disabled(state.isGitBusy)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(BraunTheme.bgCanvas)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            // Split: Changed Files | Checkpoint History
            HStack(spacing: 0) {
                VStack(spacing: 0) {
                    HStack {
                        Text(state.t("UNCOMMITTED CHANGES (\(state.gitStatus.changedFiles.count))", "ИЗМЕНЕНИЯ СЕЙЧАС (\(state.gitStatus.changedFiles.count))"))
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .tracking(0.6)
                            .foregroundStyle(BraunTheme.textMuted)
                        Spacer()
                        Text(state.t("click → diff", "клик → diff"))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(BraunTheme.textMuted)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(BraunTheme.bgHeader)

                    Rectangle().fill(BraunTheme.border).frame(height: 1)

                    if state.gitStatus.changedFiles.isEmpty {
                        VStack(spacing: 6) {
                            Text(state.t("Working tree clean", "Рабочая копия чистая"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(BraunTheme.textPrimary)
                            Text(state.t("All changes are saved in a checkpoint.", "Все изменения сохранены в чекпоинте."))
                                .font(.system(size: 11))
                                .foregroundStyle(BraunTheme.textMuted)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(state.gitStatus.changedFiles) { file in
                                    Button {
                                        state.openDiff(for: file)
                                    } label: {
                                        HStack(spacing: 8) {
                                            Text(file.statusLabel)
                                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                                .foregroundStyle(file.statusLabel == "D" || file.statusLabel == "M" ? BraunTheme.accent : BraunTheme.textSecondary)
                                                .frame(width: 28, alignment: .leading)
                                            Text(file.path)
                                                .font(.system(size: 11.5, design: .monospaced))
                                                .foregroundStyle(BraunTheme.textPrimary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Spacer()
                                        }
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 7.5)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    Rectangle().fill(BraunTheme.borderSubtle).frame(height: 1)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                Rectangle().fill(BraunTheme.border).frame(width: 1)

                VStack(spacing: 0) {
                    HStack {
                        Text(state.t("CHECKPOINT HISTORY (\(state.gitStatus.commits.count))", "ИСТОРИЯ ЧЕКПОИНТОВ (\(state.gitStatus.commits.count))"))
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .tracking(0.6)
                            .foregroundStyle(BraunTheme.textMuted)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(BraunTheme.bgHeader)

                    Rectangle().fill(BraunTheme.border).frame(height: 1)

                    if state.gitStatus.commits.isEmpty {
                        VStack(spacing: 6) {
                            Text(state.t("No checkpoints yet", "Пока нет чекпоинтов"))
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(BraunTheme.textPrimary)
                            Text(state.t("Click \"Save Checkpoint\" above.", "Нажми «Сохранить чекпоинт» выше."))
                                .font(.system(size: 11))
                                .foregroundStyle(BraunTheme.textMuted)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(state.gitStatus.commits.enumerated()), id: \.element.id) { index, commit in
                                    HStack(spacing: 10) {
                                        VStack(alignment: .leading, spacing: 3) {
                                            HStack(spacing: 6) {
                                                if index == 0 {
                                                    Circle()
                                                        .fill(BraunTheme.accent)
                                                        .frame(width: 6, height: 6)
                                                }
                                                Text(commit.message)
                                                    .font(.system(size: 12, weight: index == 0 ? .semibold : .regular))
                                                    .foregroundStyle(BraunTheme.textPrimary)
                                                    .lineLimit(1)
                                            }
                                            HStack(spacing: 6) {
                                                Text(commit.shortHash)
                                                Text("·")
                                                Text(commit.relativeDate)
                                                Text("·")
                                                Text(commit.author)
                                            }
                                            .font(.system(size: 10.5, design: .monospaced))
                                            .foregroundStyle(BraunTheme.textMuted)
                                            .lineLimit(1)
                                        }

                                        Spacer()

                                        if index == 0 {
                                            Text(state.t("CURRENT", "ТЕКУЩИЙ"))
                                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                                .foregroundStyle(BraunTheme.textMuted)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2.5)
                                                .background(BraunTheme.bgCard, in: RoundedRectangle(cornerRadius: 3))
                                                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(BraunTheme.border, lineWidth: 1))
                                        } else {
                                            Button(state.t("Rollback", "Откатиться")) {
                                                state.commitPendingRollback = commit
                                            }
                                            .font(.system(size: 10.5, weight: .medium))
                                            .foregroundStyle(BraunTheme.textPrimary)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 4))
                                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(BraunTheme.border, lineWidth: 1))
                                            .buttonStyle(.plain)
                                            .disabled(state.isGitBusy)
                                        }
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 9)
                                    Rectangle().fill(BraunTheme.borderSubtle).frame(height: 1)
                                }
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}

struct LinkGitHubSheet: View {
    @Bindable var state: AppState
    let project: ProjectItem
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(state.t("Link \"\(project.name)\" to GitHub", "Привязать «\(project.name)» к GitHub"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(BraunTheme.textPrimary)

            HStack {
                Text(state.t("Paste an HTTPS or SSH repository URL:", "Вставь HTTPS или SSH ссылку на репозиторий:"))
                    .font(.system(size: 12))
                    .foregroundStyle(BraunTheme.textSecondary)
                Spacer()
                Button("github.com/new ↗") {
                    if let url = URL(string: "https://github.com/new") {
                        ClipboardHelper.openInBrowser(url)
                    }
                }
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(BraunTheme.accent)
                .buttonStyle(.plain)
            }

            TextField("https://github.com/user/repo.git", text: $state.githubRemoteInput)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(BraunTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))

            Toggle(isOn: $state.pushOnLink) {
                Text(state.t("Push to GitHub immediately", "Сразу отправить на GitHub (Push)"))
                    .font(.system(size: 12))
                    .foregroundStyle(BraunTheme.textSecondary)
            }
            .toggleStyle(.checkbox)

            HStack {
                Spacer()
                Button(state.t("Cancel", "Отмена")) {
                    dismiss()
                }
                .font(.system(size: 12))
                .foregroundStyle(BraunTheme.textSecondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                .buttonStyle(.plain)

                Button(state.t("Link", "Привязать")) {
                    state.linkCurrentProjectToGitHub()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                .buttonStyle(.plain)
                .disabled(state.githubRemoteInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 480)
        .background(BraunTheme.bgCanvas)
    }
}

struct NewBranchSheet: View {
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(state.t("New Sandbox Branch for AI", "Новая ветка для работы ИИ"))
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(BraunTheme.textPrimary)
            Text(state.t("All edits stay isolated in this branch — main remains untouched.", "Все правки будут идти в новой ветке — основная ветка main останется полностью целой."))
                .font(.system(size: 12))
                .foregroundStyle(BraunTheme.textSecondary)

            TextField(state.t("ai-feature (leave empty for auto-name)", "ai-feature (или оставь пустым для авто-имени)"), text: $state.newBranchName)
                .textFieldStyle(.plain)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(BraunTheme.textPrimary)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))

            HStack {
                Spacer()
                Button(state.t("Cancel", "Отмена")) { dismiss() }
                    .font(.system(size: 12))
                    .foregroundStyle(BraunTheme.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                    .buttonStyle(.plain)

                Button(state.t("Create Branch", "Создать ветку")) {
                    state.createSandboxBranch()
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(BraunTheme.accent, in: RoundedRectangle(cornerRadius: 5))
                .buttonStyle(.plain)
            }
        }
        .padding(20)
        .frame(width: 440)
        .background(BraunTheme.bgCanvas)
    }
}

struct GitDiffSheet: View {
    let file: GitChangedFile
    @Bindable var state: AppState
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(file.path)
                        .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(BraunTheme.textPrimary)
                    Text("Git Diff · \(file.statusLabel)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(BraunTheme.textMuted)
                }
                Spacer()
                Button(state.t("Close", "Закрыть")) { dismiss() }
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(BraunTheme.textSecondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(BraunTheme.bgElevated, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(BraunTheme.border, lineWidth: 1))
                    .buttonStyle(.plain)
            }
            .padding(14)
            .background(BraunTheme.bgHeader)

            Rectangle().fill(BraunTheme.border).frame(height: 1)

            ScrollView([.vertical, .horizontal]) {
                Text(state.diffPreviewText)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(BraunTheme.textPrimary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
            }
            .background(BraunTheme.bgCanvas)
        }
        .frame(width: 820, height: 560)
    }
}
