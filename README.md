<div align="center">

# mint-win11

**Windows 11 style for Linux Mint 22.3 Cinnamon — native, reversible, no root.**

[![ShellCheck](https://img.shields.io/badge/shellcheck-clean-brightgreen)](https://www.shellcheck.net/)
[![Target](https://img.shields.io/badge/Linux%20Mint-22.3%20Cinnamon-87CF3E?logo=linuxmint&logoColor=white)](https://linuxmint.com/)
[![License](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)
[![Version](https://img.shields.io/badge/version-1.0.0-blue)](CHANGELOG.md)

</div>

---

`mint-win11` restyles a stock **Linux Mint 22.3 Cinnamon** desktop toward Windows 11:
centered taskbar, Fluent GTK theme, Win11 icons, Fluent (or imported Windows) pointers,
Explorer-like Nemo defaults, and optional MenuEleven start layout.

It stays a real Cinnamon session. No shell replacement, no system package swaps, no
background daemons. Changes live under your home directory, are backed up first, and
can be undone with one command.

## Screenshots

All images are real 1920×1080 captures from an installed desktop. Full set:
[`docs/screenshots/`](docs/screenshots/).

### Before & after

![Before vs after](docs/screenshots/before-after.png)

*Stock Linux Mint Cinnamon compared with mint-win11 1.0 (Fluent theme, Win11 icons, centered taskbar, bloom wallpaper).*

### Desktop

| Light | Dark |
|-------|------|
| ![Light desktop](docs/screenshots/desktop-light.png) | ![Dark desktop](docs/screenshots/desktop-dark.png) |

*Clean desktops with centered taskbar and Win11-style system icons.*

![Wallpaper](docs/screenshots/wallpaper.png)

*Bloom wallpaper with a quiet desktop chrome.*

### Start menu

| Open | Search |
|------|--------|
| ![Start menu](docs/screenshots/start-menu.png) | ![Start search](docs/screenshots/start-menu-search.png) |

*MenuEleven Start with Favorites, search, and footer actions.*

### File Explorer (Nemo)

| Computer | Documents |
|----------|-----------|
| ![This PC](docs/screenshots/this-pc.png) | ![Documents](docs/screenshots/documents.png) |

| Downloads | Pictures |
|-----------|----------|
| ![Downloads](docs/screenshots/downloads.png) | ![Pictures](docs/screenshots/pictures.png) |

*Explorer-oriented Nemo layout — sidebar, toolbar, and common folders.*

### Taskbar & tray

| Taskbar | Calendar |
|---------|----------|
| ![Taskbar](docs/screenshots/taskbar.png) | ![Calendar](docs/screenshots/calendar.png) |

![Notifications](docs/screenshots/notifications.png)

*Centered taskbar, calendar flyout, and notification center.*

### Apps & system

| Terminal | Settings |
|----------|----------|
| ![Terminal](docs/screenshots/terminal.png) | ![Settings](docs/screenshots/settings.png) |

| Firefox | Calculator |
|---------|------------|
| ![Firefox](docs/screenshots/firefox.png) | ![Calculator](docs/screenshots/calculator.png) |

### Pointers & extras

![Mouse cursors](docs/screenshots/cursors.png)

*Fluent / Win11 pointer roles (normal, text, resize, busy, hand, precision).*

| Context menu | Workspaces |
|--------------|------------|
| ![Context menu](docs/screenshots/context-menu.png) | ![Workspaces](docs/screenshots/workspaces.png) |

| Installer | Uninstall |
|-----------|-----------|
| ![Installer](docs/screenshots/installer.png) | ![Uninstall](docs/screenshots/uninstall.png) |

## Features

- **Fluent GTK + Cinnamon + WM** theme (light/dark, accent colours, optional rounded corners)
- **Win11 icon theme** for apps, places, devices, and MIME types
- **Mouse pointers** — Fluent by default; optional local conversion of `Windows\Cursors` via win2xcur
- **Fonts** — Segoe UI only when copied from a Windows install you already own; otherwise Noto Sans
- **48px bottom taskbar**, centered window list, Win11-style indicators
- **Optional MenuEleven** start menu (Cinnamon Spices)
- **Nemo** Explorer-oriented defaults and CSS polish
- **Wallpapers** from a mounted Windows partition, curated download, or generated art
- **Full backup + automatic rollback** on failure or Ctrl+C
- **Idempotent** installer; **component restore** in the uninstaller
- **No root required** for the core install (`sudo` only for optional APT packages you confirm)

## Requirements

| Item | Requirement |
|------|-------------|
| OS | Linux Mint **22.3** |
| Desktop | **Cinnamon** (session must be running for live apply) |
| Shell | Bash 4.4+ |
| Tools | `curl`, `tar`, `unzip`, `rsync`, `python3`, `gsettings`, `dconf` |
| Optional | `sassc` (theme tweaks), Pillow (wallpaper generation / icon resize), ImageMagick (win2xcur shadows) |

## Supported / unsupported systems

| Supported | Unsupported |
|-----------|-------------|
| Linux Mint 22.3 Cinnamon | Other Mint versions (not tested) |
| | Ubuntu, Debian, Fedora, Arch, … |
| | MATE, Xfce, GNOME Shell, KDE Plasma, Wayland-only sessions as primary target |
| | Servers / headless installs |

The installer **aborts** when the detected OS/DE is not Mint 22.x Cinnamon.

## Quick start

```bash
git clone https://github.com/<OWNER>/mint-win11.git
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

Flags: `./install.sh --help`

## Configuration

Defaults: [`config/default.conf`](config/default.conf)

Overrides (git-ignored):

```bash
cp config/user.conf.example config/user.conf
# edit config/user.conf
./install.sh
```

Useful keys:

| Key | Purpose |
|-----|---------|
| `COLOR_SCHEME` | `light` / `dark` |
| `THEME_ACCENT` | Fluent accent name |
| `PANEL_HEIGHT` / `CENTER_TASKBAR` | Taskbar geometry |
| `USE_WINDOWS_CURSORS` | `auto` / `never` / `force` |
| `WINDOWS_CURSORS_DIR` | Explicit path to `Windows/Cursors` |
| `CURSOR_SIZE` | Pointer size (default `32`) |
| `INSTALL_FONTS` | `auto` / `never` / `force` |
| `WALLPAPER_SOURCE` | `auto` / `windows-partition` / `download` / `generate` / `none` |
| `PINNED_APPS` | Comma-separated `.desktop` IDs |

## Updating

```bash
git pull
./install.sh
```

The installer is idempotent. Settings you changed in Cinnamon after install are not
force-overwritten unless you use `--force` (see `--help`).

## Rollback / uninstall

```bash
./uninstall.sh                  # restore pre-install snapshot
./uninstall.sh --list-backups
./uninstall.sh --component nemo # restore one area only
./uninstall.sh --keep-files     # settings only; keep downloaded themes
./uninstall.sh --purge          # also delete backups, logs, cache
```

Backups live in `~/.local/share/mint-win11/backups/` (never inside the git tree).

## Troubleshooting

| Symptom | What to try |
|---------|-------------|
| Still looks like Mint | Confirm Cinnamon session; run `./install.sh` again; Alt+F2 → `r` → Enter |
| Pointer looks like Bibata | Ensure install finished; check `~/.icons/default` inherits Fluent / Win11-cursors |
| Want exact Windows pointers | Mount a Windows volume with `\Windows\Cursors`, set `USE_WINDOWS_CURSORS=force` |
| MenuEleven missing | Needs network once; falls back to stock Mint menu |
| Theme build failed | Install `sassc` or disable rounded/solid tweaks in config |
| Partial desktop after crash | Re-run `./uninstall.sh` — rollback should already have run |

Logs: `~/.local/share/mint-win11/logs/`

## Known limitations

Cinnamon is not Windows. Honest gaps:

- No mica / acrylic blur, no real Win11 Start, no Explorer shell
- Window corner rounding is theme CSS, not a compositor API
- Exact Microsoft cursors/fonts are **never downloaded**; import only from Windows you own
- Alt+Tab / Task View are the closest *native* Cinnamon modes, restyled
- Some apps hard-code icons or cursors

Details: [`docs/FINAL-POLISH.md`](docs/FINAL-POLISH.md), [`docs/CURSORS.md`](docs/CURSORS.md).

## FAQ

**Does this need root?**  
No for the pack itself. Optional `sudo apt install …` is prompted and skippable.

**Will it break my desktop?**  
Failed runs trigger automatic rollback. Keep the pre-install backup until you are happy.

**Can I use it on Ubuntu Cinnamon?**  
Not supported. Detection requires Linux Mint.

**Are Microsoft assets redistributed?**  
No. Segoe and Windows cursors are copied only from a local Windows install. Wallpaper downloads use third-party curated URLs with verification — prefer a local Windows partition when possible.

**Is MenuEleven required?**  
No. Without it you get the stock Mint menu with the pack’s start icon.

## Roadmap

- Broader Mint 22.x validation
- Optional HiDPI profile presets
- Community translations for installer strings
- Packaging (optional) for Mint repositories — not required for v1.0

## Project layout

```
install.sh / uninstall.sh
config/             defaults + user.conf.example
lib/                Bash modules + wallpaper helper
assets/             shipped icons, CSS, helpers
docs/screenshots/   release gallery (1920×1080)
docs/               deep-dive notes
tests/              ShellCheck + unit checks
.github/            issue/PR templates + lint workflow
LICENSE CHANGELOG.md CONTRIBUTING.md SECURITY.md CODE_OF_CONDUCT.md
```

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

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Security

See [SECURITY.md](SECURITY.md).

## Disclaimer

This project is **not** affiliated with Microsoft Corporation or the Linux Mint team.
“Windows” and “Windows 11” are trademarks of Microsoft Corporation. The pack only
approximates a visual style using free/open themes and optional assets from a Windows
installation you already own.
