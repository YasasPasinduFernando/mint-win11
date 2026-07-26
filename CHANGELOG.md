# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0] — 2026-07-26

First public release.

### Added

- Reversible installer and uninstaller for Linux Mint 22.3 Cinnamon
- Fluent GTK / Cinnamon / WM theme install with accent and light/dark variants
- Win11 icon theme integration (`Win11` / `Win11-dark`) with `Inherits=hicolor` only
- Fluent mouse pointers; optional win2xcur import from a local `Windows\Cursors` tree
- User `~/.icons/default` + Xresources registration so apps do not fall back to Bibata
- Configurable pointer size (`CURSOR_SIZE`, default 32)
- Optional Segoe UI import from a mounted Windows `Fonts` directory (never downloaded)
- Wallpapers from Windows partition, verified download, or generated art
- 48px bottom taskbar, centered window list, Win11-style indicators
- Optional MenuEleven start menu with original start glyph
- Nemo Explorer-oriented defaults and CSS polish
- Timestamped settings backups, crash rollback, component restore, dry-run mode
- ShellCheck-clean Bash modules and automated test suite
- GitHub issue/PR templates and lint workflow
- Release screenshot gallery under `docs/screenshots/`

### Changed

- Icon pack migrated from Fluent application icons to Win11-icon-theme
- Greyscale fixed-size places/devices icons removed so 24px resolves to fullcolor scalable art
- Nemo sidebar width is seeded once (stock 170 → 248) instead of forced every apply

### Removed

- Application-specific IDE launcher/icon hacks (pack stays generic)
- Development audit drafts, machine-local metrics, and duplicate screenshot trees

### Fixed

- X11 clients ignoring Cinnamon cursor settings (Bibata distro default)
- win2xcur bootstrap on Mint without apt `python3-venv` (`venv --without-pip` + get-pip)
- Panel pin list no longer injects application-specific desktop IDs

### Security

- No Microsoft fonts or cursors are downloaded or redistributed
- Downloads limited to hardcoded upstream GitHub project URLs with verification

[Unreleased]: https://github.com/YasasPasinduFernando/mint-win11/compare/v1.0.0...HEAD
[1.0.0]: https://github.com/YasasPasinduFernando/mint-win11/releases/tag/v1.0.0
