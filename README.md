<div align="center">

# mint-win11

**A Windows 11 desktop experience for Linux Mint 22.3 Cinnamon — without giving up Linux.**

[![Shell](https://img.shields.io/badge/shell-bash%205.2-4EAA25?logo=gnubash&logoColor=white)](https://www.gnu.org/software/bash/)
[![ShellCheck](https://img.shields.io/badge/shellcheck-clean-brightgreen)](https://www.shellcheck.net/)
[![Target](https://img.shields.io/badge/Linux%20Mint-22.3%20Cinnamon-87CF3E?logo=linuxmint&logoColor=white)](https://linuxmint.com/)
[![License](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)

</div>

---

`mint-win11` restyles Linux Mint 22.3 Cinnamon to look and behave like a clean Windows 11
installation: a centered 48px taskbar, a Fluent start menu, rounded windows, Win11 icons and
cursors, Windows 11 wallpapers and Explorer-like file manager defaults.

It stays a native Cinnamon desktop the whole time. No shell replacement, no system packages
swapped out, no background daemons, no root install. Everything happens inside your home
directory, everything is backed up first, and everything can be undone with one command.

## Table of contents

- [Highlights](#highlights)
- [What it changes](#what-it-changes)
- [Requirements](#requirements)
- [Install](#install)
- [Configuration](#configuration)
- [Uninstall and partial restore](#uninstall-and-partial-restore)
- [How safety works](#how-safety-works)
- [Architecture](#architecture)
- [Testing](#testing)
- [Troubleshooting](#troubleshooting)
- [FAQ](#faq)
- [Credits and licensing](#credits-and-licensing)

## Highlights

| | |
|---|---|
| **Reversible** | Every setting is snapshotted before it changes. `./uninstall.sh` puts it all back. |
| **Idempotent** | Run it twice, ten times; the second run detects the existing state and changes nothing. |
| **Crash safe** | An error or Ctrl+C triggers an automatic rollback. The desktop is never half-converted. |
| **Component restore** | Undo just the panel, or just Nemo, without touching anything else. |
| **No root** | Installs into `~/.themes`, `~/.local/share/icons` and friends. `sudo` is only ever offered for optional packages. |
| **No daemons** | One-shot script. No services, no cron jobs, no polling, zero idle memory cost. |
| **Legally clean** | Segoe UI is never downloaded. It is copied only from a Windows install you already own. |
| **Verified** | 60+ preflight and postflight assertions, plus a static-analysis and unit test suite. |

## What it changes

### Appearance

- **GTK, Cinnamon and window border theme** — [Fluent](https://github.com/vinceliuice/Fluent-gtk-theme),
  built from source for your chosen variant: light or dark, nine accent colors, optional rounded
  corners, solid or transparent panels, optional blur build.
- **Icons** — [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) for
  applications, places, devices and MIME types (`Win11` / `Win11-dark`). Inheritance is
  patched to `hicolor` only so missing names never fall through to an unrelated pack.
- **Cursors** — Fluent by default; optional conversion of a mounted
  `Windows/Cursors` tree with win2xcur into `Win11-cursors` (`USE_WINDOWS_CURSORS=auto`).
  Microsoft cursors are never downloaded.
- **Fonts** — Segoe UI / Segoe UI Variable imported only from a mounted
  `Windows/Fonts` directory; otherwise Noto Sans. Never downloaded.
- **GTK4 / libadwaita** — linked into `~/.config/gtk-4.0` so modern apps match too.
- **Nemo** — Explorer-like spacing/selection via a GTK3 CSS sentinel (still Nemo).
- **Start button** — an original Fluent style start glyph shipped with this repository.

### Taskbar

- 48px panel at the bottom, height and position both configurable.
- **Window list centered**, start button left, tray and clock right — the Windows 11 arrangement,
  built from Cinnamon's own panel zones.
- Icon-only grouped window buttons with configurable pinned apps.
- Optional **MenuEleven** start menu (Cinnamon Spices) for a Windows 11-style layout
  (search top, pinned grid, Recommended). Still a Cinnamon applet, not Windows Start.
- Panel icon sizes scaled to the panel height so nothing looks cramped or oversized.

### Desktop behavior

- Alt+Tab uses Cinnamon's `icons+thumbnails` switcher (best native thumbnail mode), restyled;
  Snap Assist style edge tiling; no hot corners. Not the Windows 11 switcher.
- `Super+Tab` opens Scale, Cinnamon's window overview — the closest native match to the Windows 11
  Task View. The stock `Ctrl+Alt+Down` binding keeps working.
- Short, subtle window animations at Windows-like speed.
- Two workspaces instead of four, Expo shown as a grid.
- `Super+I` for settings and `Ctrl+Shift+Esc` for the task manager, added without disturbing the
  shortcuts you already have.

### Nemo

- Compact (Explorer details style) view by default, natural name sorting.
- Double-click by default, single-click one config line away.
- Double-clicking empty space goes up a folder, like Explorer.
- Performance tuning: thumbnails and item counts for local files only, 64 MiB thumbnail ceiling.
- Genuinely useful context menu entries enabled; "Open as root" deliberately left off.

### Typography

- Segoe UI when you legally have it, otherwise Noto Sans, the closest free metric neighbour.
- Subpixel antialiasing with slight hinting, matching how Windows renders UI text.

## Requirements

| | |
|---|---|
| OS | Linux Mint **22.3** (the installer refuses anything else) |
| Desktop | **Cinnamon** only |
| Tools | `bash`, `curl`, `unzip`, `rsync`, `python3`, `gsettings`, `dconf` — all preinstalled on Mint |
| Optional | `sassc` for rounded corners and accent GTK builds, `python3-pil` for generated wallpapers |
| Disk | ~500 MiB free in your home directory |
| Network | Access to `github.com` for the first run only |

Optional packages are offered during installation; declining just disables that one feature.

## Install

```bash
git clone https://github.com/YOUR-USERNAME/mint-win11.git
cd mint-win11
./install.sh
```

Preview everything without touching your system:

```bash
./install.sh --dry-run --debug
```

Common variations:

```bash
./install.sh --dark --accent purple      # dark Windows 11 with a purple accent
./install.sh --panel-height 52           # taller taskbar
./install.sh --no-center                 # keep the window list left aligned
./install.sh --no-fonts --no-wallpaper   # theme only, leave fonts and background alone
./install.sh --verify-only               # check an existing installation
./install.sh --force                     # rebuild and re-apply everything
```

Full flag list: `./install.sh --help`.

## Configuration

Every option lives in [`config/default.conf`](config/default.conf), fully commented. Never edit
that file — create your own overrides instead:

```bash
cp config/user.conf.example config/user.conf
$EDITOR config/user.conf
./install.sh
```

Precedence, lowest to highest:

```
config/default.conf  <  config/user.conf  <  environment  <  command line flags
```

A selection of what you can change:

| Key | Default | Notes |
|-----|---------|-------|
| `COLOR_SCHEME` | `light` | `light` or `dark` |
| `THEME_ACCENT` | `default` | 9 accents, applied to both GTK and icons |
| `ROUNDED_CORNERS` | `true` | Needs `sassc`; degrades gracefully without it |
| `TRANSPARENCY` / `BLUR` | `true` / `false` | Panel and menu material |
| `PANEL_HEIGHT` | `48` | 20–128 px |
| `PANEL_POSITION` | `bottom` | `top`, `bottom`, `left`, `right` |
| `CENTER_TASKBAR` | `true` | The signature Windows 11 layout |
| `PINNED_APPS` | nemo, firefox, terminal | Missing apps are skipped automatically |
| `CLOCK_STACKED` | `true` | Two-line tray clock: time above a short date |
| `NEMO_SINGLE_CLICK` | `false` | Windows uses double click |
| `NEMO_HIDE_MENUBAR` | `true` | Explorer-style chrome; Alt shows the menubar |
| `INSTALL_FONTS` | `auto` | `auto`, `never`, `force` — never downloads Segoe UI |
| `WALLPAPER_SOURCE` | `auto` | Windows partition → download → generate |
| `MAX_BACKUPS` | `10` | Older snapshots are pruned automatically |

The config parser only accepts `KEY=value` lines and never evaluates shell code, so a malformed
config file cannot execute anything.

## Uninstall and partial restore

```bash
./uninstall.sh                      # restore your pre-installation desktop, remove our files
./uninstall.sh --list-backups       # show every snapshot with its timestamp
./uninstall.sh --backup 20260725-231500
./uninstall.sh --component nemo     # restore only Nemo settings
./uninstall.sh --keep-files         # revert settings but keep the themes on disk
./uninstall.sh --purge              # also delete backups, logs and the cache
```

Restorable components: `interface`, `wm`, `panel`, `effects`, `background`, `nemo`, `keybindings`.

The uninstaller deletes only paths recorded in its own manifest, and every deletion additionally
passes an allow-list check (`path_is_managed`). A theme you installed yourself, or anything under
`/usr`, cannot be removed by it even if something goes wrong.

## How safety works

**Backups.** Before the first change, a timestamped snapshot is written to
`~/.local/share/mint-win11/backups/<timestamp>/`:

```
components/interface.keys      every gsettings key, with its exact GVariant value
components/wm.keys             window manager and muffin
components/panel.keys          panel geometry, zones, applet list, favorites
components/effects.keys        animations, Alt+Tab, hot corners, workspaces
components/background.keys     wallpaper and colors
components/nemo.keys           all Nemo preferences
components/keybindings.keys    shortcuts we may add to
dconf/*.dump                   full dconf dumps as a second safety net
files/themes, files/icons      your current themes, copied verbatim
files/spices/                  applet settings JSON, plus an inventory
files/wallpaper/               your current wallpaper file
```

**The pre-installation snapshot is pinned.** Every run takes a snapshot, but the *first* one — the
only copy of the desktop you had before any of this existed — is pinned and never overwritten or
pruned. Without it, running the installer twice and then uninstalling would faithfully restore the
Windows 11 look rather than your own desktop. `./uninstall.sh` defaults to the pinned snapshot and
marks it in `--list-backups`; `--backup <timestamp>` still selects any other. The pin is released
once you fully uninstall, so a later install starts a fresh one.

**Transactions.** Each stage registers an undo action. On failure or Ctrl+C the stack unwinds in
reverse and the snapshot taken by *that run* is replayed — a rollback undoes the run, not your whole
installation — then the script exits non-zero.

**Manifest.** Every file created is appended to `~/.local/share/mint-win11/state/manifest.list`.
That list, filtered through the allow-list, is what the uninstaller acts on.

**Live application.** All changes go through `gsettings` and Cinnamon's own DBus settings API, so
they apply immediately. The session is never restarted, and a bad value can never prevent Cinnamon
from starting.

## Architecture

```
mint-win11/
├── install.sh              orchestration, CLI, staged installation
├── uninstall.sh            restore, component restore, removal
├── config/
│   ├── default.conf        every option, documented
│   └── user.conf.example   your overrides template
├── lib/
│   ├── ui.sh               colors, banner, progress bars, spinner, prompts
│   ├── logging.sh          structured logging to file and terminal
│   ├── common.sh           paths, config parsing/validation, gsettings, manifest
│   ├── detect.sh           OS/DE gate, Cinnamon liveness
│   ├── deps.sh             required and optional tooling, apt handling
│   ├── download.sh         URL verification, retries, atomic downloads, cache
│   ├── backup.sh           component backup and restore engine
│   ├── rollback.sh         transaction stack, ERR/INT/TERM traps
│   ├── theme.sh            Fluent GTK / Cinnamon / window borders
│   ├── icons.sh            Win11-icon-theme and the start glyph
│   ├── cursor.sh           Fluent cursors
│   ├── fonts.sh            Segoe UI import policy and typography
│   ├── wallpaper.sh        three-tier wallpaper sourcing
│   ├── wallpaper_gen.py    original Fluent gradient generator
│   ├── cinnamon.sh         effects, workspaces, shortcuts
│   ├── panel.sh            taskbar geometry, zones, applet settings
│   ├── nemo.sh             file manager defaults
│   └── verify.sh           preflight and postflight assertions
├── assets/icons/           start button artwork
├── tests/run-tests.sh      static analysis and unit tests
├── logs/latest             symlink to the runtime log directory
└── backup/latest           symlink to the runtime backup directory
```

Runtime data never lives in the git tree. Logs, backups, state and cache go to
`~/.local/share/mint-win11` and `~/.cache/mint-win11`; `logs/latest` and `backup/latest` are
convenience symlinks created during installation.

## Testing

```bash
./tests/run-tests.sh
```

Covers `bash -n` on every script, ShellCheck (`-x`, following sourced files), theme-name
computation against upstream's naming rules, config parsing including a shell-injection attempt,
the panel layout algorithm including idempotency, the path-safety allow-list, repository
completeness and the CLI surface.

Manual verification performed on Linux Mint 22.3 Cinnamon 6.6.4 / Nemo 6.6.3: install, re-install
(idempotency), `--dry-run`, uninstall, restore verification, and confirmation that Cinnamon and
Nemo keep working throughout.

## Troubleshooting

**The panel or menu still looks like the old theme.**
Reload Cinnamon: `Alt+F2`, type `r`, press Enter. This never closes your windows.

**Rounded corners were skipped.**
`sassc` was missing and you declined the install. Run `sudo apt install sassc` then
`./install.sh --force`.

**Some apps ignore the theme.**
Flatpak and Snap apps have their own runtimes. For Flatpak:
`flatpak override --user --filesystem=~/.themes` then set `GTK_THEME` for the app.

**Wallpapers were not downloaded.**
Check the log at `logs/latest/latest.log`. Without network access the installer generates its own
Fluent gradients, which needs `python3-pil`.

**I want my old desktop back right now.**
`./uninstall.sh` — or restore a single piece, e.g. `./uninstall.sh --component panel`.

**Something went wrong mid-install.**
It already rolled back. The log file printed at the end has the full story, including every
command that ran.

## FAQ

**Does this replace Cinnamon or install a different shell?**
No. It changes themes and settings that Cinnamon already supports.

**Will it touch system files?**
No. Everything goes into your home directory. `sudo` is only used if you accept the optional
package prompt.

**Can I run it on Mint 22.2, Ubuntu, or Cinnamon on another distro?**
It will refuse. Supporting only one tested configuration is what makes the safety guarantees real.

**Does it slow the desktop down?**
No. There is no resident component. After installation the pack consumes zero CPU and zero memory.

**Is Segoe UI included?**
No, and it never will be. It is copied only from a Windows installation mounted on your machine,
which you already hold a licence for.

**Can I safely run it again after a Mint update?**
Yes. It is idempotent and re-verifies everything.

## Credits and licensing

This project is a packaging, automation and safety layer around outstanding upstream work:

- [Fluent GTK theme](https://github.com/vinceliuice/Fluent-gtk-theme) — vinceliuice, GPL-3.0
- [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) — yeyushengfan258, GPL-3.0
- [Fluent icon theme and cursors](https://github.com/vinceliuice/Fluent-icon-theme) — vinceliuice, GPL-3.0 (cursors)
- [windows-ui-assets](https://github.com/bartekl1/windows-ui-assets) — wallpaper mirror

`mint-win11` itself is licensed under [GPL-3.0-or-later](LICENSE).

**Trademarks.** Windows, Windows 11 and Segoe UI are trademarks of Microsoft Corporation. This
project is not affiliated with, endorsed by, or sponsored by Microsoft. Wallpapers sourced from
Microsoft remain their copyright and are used only on machines whose owners already have them.
No proprietary font is ever downloaded.

See [CONTRIBUTING.md](CONTRIBUTING.md) to get involved and [SECURITY.md](SECURITY.md) for the
security policy.
