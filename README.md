<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Folio App Icon" />
</p>

<h1 align="center">Folio</h1>

<p align="center">
  <strong>Native macOS project organizer, file inspector & Git safety companion.</strong><br/>
  Built with Swift &amp; SwiftUI in a Braun / Dieter Rams industrial aesthetic (adaptive Light &amp; Dark themes, EN / RU).
</p>

<p align="center">
  <img src="docs/screenshot-light.png" alt="Folio Light Theme — Files & Analytics" width="100%" />
</p>

<p align="center">
  <img src="docs/screenshot-dark-git.png" alt="Folio Dark Theme — GitHub & AI Safety Checkpoints" width="100%" />
</p>

---

## Features

- **Whole-Mac Project Discovery & Instant Cache** — automatically finds your projects across `~` (skipping `node_modules`, `.git`, `.build`, `DerivedData`, `venv`, `dist`, etc.) and caches results for instant startup.
- **File Analytics & Breakdown** — size, file & folder counts, last modified timestamps, auto-detected tech stack, interactive category breakdown, and top extensions.
- **Fast File Operations** — copy full or relative paths, copy project file tree, copy files to Finder clipboard (`Cmd+V`), inline text preview, and 1-click **Open HTML in default browser**.
- **Native Finder Integration** — right-click any folder in Finder → **Добавить в ProjectHub** (or drag & drop a folder into the window) to add it as a standalone project.
- **GitHub & AI Safety Checkpoints** — link any folder to GitHub in 1 click (auto `git init` + smart `.gitignore`), create instant checkpoints before AI edits, view live `git diff`, spin up sandbox branches, and safely roll back to any commit (with automatic backup branch creation).
- **Hide Noise** — hide non-project folders (like game or archive folders) and restore them anytime from the sidebar.
- **Adaptive Braun Theme** — automatically follows macOS Light (warm anodized stone `#F7F5F0`) and Dark (matte charcoal `#141412`) appearance with signal-orange (`#E85D26`) accents.

## Requirements

- macOS 14.0+ (Apple Silicon / Intel)
- Swift 6 toolchain (Xcode or macOS Command Line Tools)
- `/usr/bin/git` (for GitHub & Checkpoint features)

## Build & Install

```bash
git clone https://github.com/mavwork/Folio.git
cd Folio
./build_app.sh
cp -R ProjectHub.app /Applications/
```

To pre-scan your Mac headlessly before first launch:

```bash
/Applications/ProjectHub.app/Contents/MacOS/ProjectHub --prescan
```

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘K` | Command Palette (search projects, files, actions) |
| `⌘O` | Add folder as a standalone project |
| `⌘R` | Rescan projects |
| `⌘⇧R` | Auto-discover & scan whole Mac |
| `⌘⇧C` | Copy path of project or selected files |
| `⌘T` | Copy project file tree |

## License

[MIT](LICENSE)
