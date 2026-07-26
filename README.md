> [!IMPORTANT]
> This project recreates the look and feel of Windows 11 on Linux Mint Cinnamon. It is not affiliated with, endorsed by, or distributed by Microsoft. Microsoft trademarks and copyrighted assets are not included. Users may optionally import assets (such as fonts or cursors) from their own licensed Windows installation where supported.

<div align="center">

# mint-win11

**Windows 11 style for Linux Mint 22.3 Cinnamon — native, reversible, no root.**

[![CI](https://img.shields.io/badge/CI-ShellCheck%20%2B%20tests-brightgreen)](.github/workflows/lint.yml)
[![Target](https://img.shields.io/badge/Linux%20Mint-22.3%20Cinnamon-87CF3E?logo=linuxmint&logoColor=white)](https://linuxmint.com/)
[![License](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)
[![Version](https://img.shields.io/badge/version-1.0.0-blue)](CHANGELOG.md)

</div>

---

`mint-win11` transforms a stock **Linux Mint 22.3 Cinnamon** desktop into a clean Windows 11–inspired environment: centered taskbar, Fluent theme, Win11 icons, Fluent (or locally imported Windows) pointers, Explorer-like Nemo defaults, and an optional MenuEleven Start layout.

It stays a real Cinnamon session — no shell replacement, no system package swaps, no background daemons. Changes live under your home directory, are backed up first, and can be undone with one command.

## Features

| Area | What you get |
|------|----------------|
| Theme | Fluent GTK + Cinnamon + WM (light/dark, accents, optional rounded corners) |
| Icons | Win11 icon theme for apps, places, devices, and MIME types |
| Pointers | Fluent cursors at 32px; optional win2xcur import from `Windows\Cursors` |
| Fonts | Segoe UI only when copied from a Windows install you own; otherwise Noto Sans |
| Taskbar | 48px bottom panel, centered window list, Win11-style indicators |
| Start | Optional MenuEleven (Cinnamon Spices) with bundled start glyph |
| Files | Nemo Explorer-oriented defaults and CSS polish |
| Wallpapers | Windows partition, curated download, or generated art |
| Safety | Full backup, automatic rollback on failure, component restore, dry-run |

## Supported systems

| Supported | Unsupported |
|-----------|-------------|
| Linux Mint **22.3** + **Cinnamon** | Other Mint versions (untested) |
| | Ubuntu / Debian / Fedora / Arch as primary targets |
| | MATE, Xfce, GNOME Shell, KDE Plasma |
| | Servers / headless installs |

The installer **aborts** when the detected OS/DE is not Mint 22.x Cinnamon.

## Screenshots

All images are real **1920×1080** captures. Full gallery: [`docs/screenshots/`](docs/screenshots/).

### Desktop

| Light | Dark |
|-------|------|
| ![Light desktop](docs/screenshots/desktop-light.png) | ![Dark desktop](docs/screenshots/desktop-dark.png) |

*Clean desktops with centered taskbar and Win11-style system icons.*

![Wallpaper](docs/screenshots/wallpaper.png)

*Bloom wallpaper.*

### Start menu

| Open | Search |
|------|--------|
| ![Start menu](docs/screenshots/start-menu.png) | ![Start search](docs/screenshots/start-menu-search.png) |

*MenuEleven Start with Favorites and search.*

### File Explorer (Nemo)

| Computer | Documents |
|----------|-----------|
| ![This PC](docs/screenshots/this-pc.png) | ![Documents](docs/screenshots/documents.png) |

| Downloads | Pictures |
|-----------|----------|
| ![Downloads](docs/screenshots/downloads.png) | ![Pictures](docs/screenshots/pictures.png) |

### Taskbar & tray

| Taskbar | Calendar |
|---------|----------|
| ![Taskbar](docs/screenshots/taskbar.png) | ![Calendar](docs/screenshots/calendar.png) |

| Notifications | Quick settings |
|---------------|----------------|
| ![Notifications](docs/screenshots/notifications.png) | ![Quick settings](docs/screenshots/quick-settings.png) |

### Settings & apps

| Settings | Appearance | Themes |
|----------|------------|--------|
| ![Settings](docs/screenshots/settings.png) | ![Appearance](docs/screenshots/appearance-settings.png) | ![Themes](docs/screenshots/themes.png) |

| Terminal | Firefox |
|----------|---------|
| ![Terminal](docs/screenshots/terminal.png) | ![Firefox](docs/screenshots/firefox.png) |

### Chrome & pointers

| Context menu | Alt+Tab | Workspaces |
|--------------|---------|------------|
| ![Context menu](docs/screenshots/context-menu.png) | ![Alt+Tab](docs/screenshots/alt-tab.png) | ![Workspaces](docs/screenshots/workspaces.png) |

![Mouse cursors](docs/screenshots/cursors.png)

*Fluent pointers at 32px (`cursor-normal`, `cursor-text`, `cursor-hand`, `cursor-resize`, `cursor-busy`).*

### Installer

| Install | Uninstall | Rollback |
|---------|-----------|----------|
| ![Installer](docs/screenshots/installer.png) | ![Uninstall](docs/screenshots/uninstall.png) | ![Rollback](docs/screenshots/rollback.png) |

## Quick start

```bash
git clone https://github.com/YasasPasinduFernando/mint-win11.git
cd mint-win11
chmod +x install.sh uninstall.sh
./install.sh
```

Dry-run (no changes):

```bash
./install.sh --dry-run --yes
```

## Installation

1. Close important work (Cinnamon may reload applets).
2. Run `./install.sh` and confirm the summary.
3. Optional APT packages (`sassc`, etc.) are offered only when needed.
4. Log out/in only if a component asks you to; most changes apply live.

```bash
./install.sh --help
```

<details>
<summary><strong>Useful install flags</strong></summary>

| Flag | Effect |
|------|--------|
| `--light` / `--dark` | Color scheme |
| `--accent NAME` | Fluent accent colour |
| `--dry-run` | Print actions only |
| `--yes` | Non-interactive confirmations |
| `--force` | Re-apply even when already configured |
| `--no-fonts` / `--no-wallpaper` / `--no-panel` / `--no-nemo` | Skip components |

</details>

## Configuration

Defaults: [`config/default.conf`](config/default.conf)

```bash
cp config/user.conf.example config/user.conf
# edit config/user.conf
./install.sh
```

| Key | Purpose |
|-----|---------|
| `COLOR_SCHEME` | `light` / `dark` |
| `THEME_ACCENT` | Fluent accent name |
| `PANEL_HEIGHT` / `CENTER_TASKBAR` | Taskbar geometry |
| `USE_WINDOWS_CURSORS` | `auto` / `never` / `force` |
| `WINDOWS_CURSORS_DIR` | Path to `Windows/Cursors` |
| `CURSOR_SIZE` | Pointer size (default `32`) |
| `INSTALL_FONTS` | `auto` / `never` / `force` |
| `WALLPAPER_SOURCE` | `auto` / `windows-partition` / `download` / `generate` / `none` |
| `PINNED_APPS` | Comma-separated `.desktop` IDs |

## Customization

After install you can still use Cinnamon Settings (themes, panel, applets). Re-running `./install.sh` is idempotent and will not force-overwrite every key unless you pass `--force`.

For pointer import from a mounted Windows volume:

```bash
# in config/user.conf
USE_WINDOWS_CURSORS=force
WINDOWS_CURSORS_DIR=/path/to/Windows/Cursors
CURSOR_SIZE=32
```

Details: [`docs/CURSORS.md`](docs/CURSORS.md).

## Updating

```bash
git pull
./install.sh
```

## Rollback / uninstall

```bash
./uninstall.sh                  # restore pre-install snapshot
./uninstall.sh --list-backups
./uninstall.sh --component nemo # restore one area only
./uninstall.sh --keep-files     # settings only; keep downloaded themes
./uninstall.sh --purge          # also delete backups, logs, cache
```

Backups live in `~/.local/share/mint-win11/backups/` (never inside the git tree).

## Project structure

```
install.sh / uninstall.sh   Entry points
config/                     Defaults + user.conf.example
lib/                        Bash modules + wallpaper helper
assets/                     Shipped icons, CSS overlays
docs/screenshots/           Release gallery
docs/                       Deep-dive notes
tests/                      ShellCheck + unit checks
.github/                    Issue/PR templates + CI
```

## Known limitations

Cinnamon is not Windows. Honest gaps:

- No mica / acrylic blur, no real Win11 Start, no Explorer shell
- Window corner rounding is theme CSS, not a compositor API
- Exact Microsoft cursors/fonts are **never downloaded**; import only from Windows you own
- Alt+Tab / Task View are the closest *native* Cinnamon modes, restyled
- Some apps hard-code icons or cursors

More detail: [`docs/FINAL-POLISH.md`](docs/FINAL-POLISH.md), [`docs/CURSORS.md`](docs/CURSORS.md).

## Roadmap

- Broader Mint 22.x validation
- Optional HiDPI profile presets
- Community translations for installer strings
- Optional packaging for Mint repositories (not required for v1.0)

## FAQ

<details>
<summary><strong>Does this need root?</strong></summary>

No for the pack itself. Optional `sudo apt install …` is prompted and skippable.
</details>

<details>
<summary><strong>Will it break my desktop?</strong></summary>

Failed runs trigger automatic rollback. Keep the pre-install backup until you are happy.
</details>

<details>
<summary><strong>Can I use it on Ubuntu Cinnamon?</strong></summary>

Not supported. Detection requires Linux Mint.
</details>

<details>
<summary><strong>Are Microsoft assets redistributed?</strong></summary>

No. Segoe and Windows cursors are copied only from a local Windows install. Prefer a local Windows partition for wallpapers when possible.
</details>

<details>
<summary><strong>Is MenuEleven required?</strong></summary>

No. Without it you get the stock Mint menu with the pack’s start icon.
</details>

## Troubleshooting

| Symptom | What to try |
|---------|-------------|
| Still looks like Mint | Confirm Cinnamon session; re-run `./install.sh`; Alt+F2 → `r` → Enter |
| Pointer looks like Bibata | Finish install; check `~/.icons/default` inherits Fluent / Win11-cursors |
| Want exact Windows pointers | Mount `\Windows\Cursors`, set `USE_WINDOWS_CURSORS=force` |
| MenuEleven missing | Needs network once; falls back to stock Mint menu |
| Theme build failed | Install `sassc` or disable rounded/solid tweaks in config |
| Partial desktop after crash | Run `./uninstall.sh` — rollback should already have run |

Logs: `~/.local/share/mint-win11/logs/`

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Security

See [SECURITY.md](SECURITY.md).

## Credits

| Project | Role | License |
|---------|------|---------|
| [Fluent GTK theme](https://github.com/vinceliuice/Fluent-gtk-theme) | GTK/Cinnamon/WM | GPL-3.0 |
| [Fluent icon theme](https://github.com/vinceliuice/Fluent-icon-theme) | Cursors | GPL-3.0 |
| [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) | Application icons | GPL-3.0 |
| [MenuEleven](https://cinnamon-spices.linuxmint.com/applets/view/393) | Optional start menu | As published on Cinnamon Spices |
| [win2xcur](https://github.com/quantum5/win2xcur) | Optional Windows cursor conversion | GPL-3.0 |
| mint-win11 contributors | Installer, CSS, start glyph | GPL-3.0-or-later |

## License

[GPL-3.0-or-later](LICENSE) for original mint-win11 code and assets.

Upstream themes keep their own licenses. **Do not redistribute** Microsoft fonts or cursors.

## Disclaimer

This project is **not** affiliated with Microsoft Corporation or the Linux Mint team.
“Windows” and “Windows 11” are trademarks of Microsoft Corporation. The pack only
approximates a visual style using free/open themes and optional assets from a Windows
installation you already own.
