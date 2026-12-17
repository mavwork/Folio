<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="Folio App Icon" />
</p>

<h1 align="center">Folio</h1>

<p align="center">
  <strong>Braun-inspired native macOS project organizer &amp; 1-click Git rollback safety net for AI coding.</strong>
</p>

<p align="center">
  <a href="https://github.com/mavwork/Folio/releases/latest">
    <img src="https://img.shields.io/badge/Download-macOS%2014%2B-E85D26?style=for-the-badge" alt="Download Folio for macOS" />
  </a>
  <img src="https://img.shields.io/badge/SwiftUI-Native%20App-1B1A17?style=for-the-badge" alt="Native SwiftUI" />
  <img src="https://img.shields.io/badge/License-MIT-5C584F?style=for-the-badge" alt="MIT License" />
</p>

<p align="center">
  <img src="docs/screenshot-light.png" alt="Folio Light Theme — Files & Analytics" width="100%" />
</p>

<p align="center">
  <img src="docs/screenshot-dark-git.png" alt="Folio Dark Theme — GitHub & AI Safety Checkpoints" width="100%" />
</p>

---

## Why Folio?

Most project tools are either heavy Electron apps or overloaded purple-gradient dashboards. **Folio** is a fast, native SwiftUI utility inspired by **Dieter Rams / Braun** industrial design — built to keep all your local projects organized and give you an instant **Git safety net** when AI coding agents edit your code.

## Features

- **Whole-Mac Project Discovery & Instant Cache** — scans your Mac projects automatically (skipping `node_modules`, `.git`, `.build`, `DerivedData`, `venv`, `dist`, etc.) and loads cached results in 0ms on launch.
- **File Analytics & Fast Actions** — size, file/folder counts, tech stack detection, interactive type & extension filters, quick text preview, path/tree copy, Finder copy (`⌘V`), and **1-click Open HTML in default browser**.
- **GitHub & AI Safety Checkpoints** — link any folder to GitHub in 1 click (auto `git init` + smart `.gitignore`), save checkpoints before AI edits, inspect live `git diff`, spin up isolated **AI sandbox branches**, **Merge → main**, or **Roll back** to any commit (with automatic safety backup branches).
- **Native Finder Integration** — right-click any folder in Finder → **Add to Folio** (or drag & drop a folder into the window) to add it as a standalone project.
- **Hide Clutter** — hide non-project folders (games, archives, temp folders) with 1-click restore from the sidebar.
- **Adaptive Braun Light & Dark Themes** — automatically follows macOS system appearance, plus instant **EN / RU** language switch (`⌘⇧L`).

## Download & Install

### Option 1: Download DMG Installer
1. Download `Folio-1.0.0.dmg` from [**Latest Release**](https://github.com/mavwork/Folio/releases/latest).
2. Open the DMG and drag **Folio** into **Applications**.
3. Since Folio is open-source and ad-hoc signed (no paid Apple Developer notarization yet), if macOS Gatekeeper blocks the first launch, run:
   ```bash
   xattr -cr /Applications/Folio.app
   ```

### Option 2: Build from Source (macOS 14+, Swift 6)
```bash
git clone https://github.com/mavwork/Folio.git
cd Folio
./build_app.sh
cp -R Folio.app /Applications/
```

To pre-scan your Mac headlessly before first launch:
```bash
/Applications/Folio.app/Contents/MacOS/Folio --prescan
```

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘K` | Command Palette (search projects, files, actions) |
| `⌘⇧L` | Switch Language (`EN` / `RU`) |
| `⌘O` | Add folder as a standalone project |
| `⌘R` | Rescan projects |
| `⌘⇧R` | Auto-discover & scan whole Mac |
| `⌘⇧C` | Copy path of project or selected files |
| `⌘T` | Copy project file tree |

## License

[MIT](LICENSE)
