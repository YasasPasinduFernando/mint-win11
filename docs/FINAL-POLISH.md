# Final visual polish report (v2.6.0)

**Date:** 2026-07-26  
**Scope:** Visual fidelity only — installer architecture, backup, rollback and tests untouched.

## Verdict

The desktop is closer to Windows 11 in spacing, chrome and optional Windows-owned
assets. It is **not** pixel-identical Windows 11. Cinnamon/Muffin/GTK limits remain
honestly documented below.

## What changed

### 1. Typography
| Priority | Behaviour |
|----------|-----------|
| Segoe UI Variable | Imported from mounted `Windows/Fonts` when present; preferred for UI |
| Segoe UI | Classic family still imported |
| Segoe Fluent Icons / MDL2 | Copied when found; **not** used as the UI face |
| Fallback | `Noto Sans 10` (closest free metric neighbour) |
| Surfaces | Cinnamon + GNOME `font-name`, `document-font-name`, titlebar font |
| Terminal | Only if `APPLY_TERMINAL_FONT=true` (off by default; not in backup) |

**This machine:** no Windows system `Fonts` directory mounted → **Noto Sans 10**.

Never downloads Microsoft fonts.

### 2. This PC / Nemo (Explorer familiarity)
GTK3 sentinel in `~/.config/gtk-3.0/gtk.css` (`nemo-explorer-{light,dark}.css`):

- Accent selection (`#1A73E8` / dark `#4CC2FF`)
- Toolbar + path-bar padding / 4px button radii
- Sidebar row spacing and hover wash
- Status bar metrics
- Icon-view padding

Desktop places (This PC, Home, Network, volumes, Trash) remain enabled from the
icon migration. Sidebar width set to 220px; places / devices / network sections
expanded. Nemo is still Nemo — no Explorer features were added.
(`sidebar-width` / expand keys are visual-only and not in the backup component.)

### 3. Taskbar
- Launcher gap **6px** (was 8)
- Hover **120ms**; clearer hover/checked plates
- Tray / clock horizontal padding
- Start glyph **22px** at 48px panel (more plate padding)
- Solid `#F3F3F3` / `#202020` (no fake translucency)

**Blur:** unavailable in Cinnamon/St without washing icons — kept opaque on purpose.

### 4. Window corners
- Shell chrome (modal / run / OSD / notifications) → **8px**
- Window CSD corners still from **Fluent-round** (~8px)
- **Muffin has no corner-radius gsetting** — cannot tune top/bottom independently

### 5. Cursors
| Mode | Result on this machine |
|------|------------------------|
| `USE_WINDOWS_CURSORS=auto` | No `Windows/Cursors` mounted → **Fluent-cursors** |
| When Windows cursors exist | win2xcur (user venv) → `Win11-cursors`, Fluent as `Inherits` |

Pointer set mapped when conversion succeeds: arrow, busy, working, text, resize,
move, link, precision, hand, forbidden, crosshair, help.

### 6. Micro details
- Context menus already 4px rows / 8px surface
- Alt+Tab card 8px
- Dialog button padding nudged toward Win11

## Before / after evidence

| Asset | Path |
|-------|------|
| Taskbar before | [`before-bar.png`](./before-bar.png) |
| Taskbar after | [`after-bar.png`](./after-bar.png) |
| Taskbar compare | [`compare-bar-before-after.png`](./compare-bar-before-after.png) |
| Desktop after | [`after-desktop.png`](./after-desktop.png) |
| Desktop icons | [`after-desktop-icons.png`](./after-desktop-icons.png) |
| This PC window | [`after-this-pc.png`](./after-this-pc.png) |
| Icons 4× after | [`after-icons-4x.png`](./after-icons-4x.png) |

## Remaining Cinnamon / platform limits (honest)

1. **No mica / acrylic** on panel or Start — compositor cannot blur wallpaper under St.
2. **No true Windows Start** — MenuEleven is the closest maintained applet.
3. **No Task View** surface identical to Windows — Scale/Expo only.
4. **No Muffin radius API** — cannot match Win11 corner pixels beyond Fluent-round ≈ 8px.
5. **Nemo ≠ File Explorer** — tabs, Home gallery, command bar, and navigation pane
   behaviour stay Linux.
6. **Segoe / Windows cursors** require a mounted Windows install the user already owns.
7. **Quick Settings** flyout does not exist; tray stays individual applets.
8. **Terminal font** opt-in is not restored by uninstall backup (by design of this pass).

## Validation

| Check | Result |
|-------|--------|
| Unit / shellcheck suite | **136/136** (unchanged tests) |
| Force reinstall apply | Pass (17/17 verify) |
| GTK3 Nemo sentinel | Present once in `~/.config/gtk-3.0/gtk.css` |
| Cinnamon CSS spacing 6px + 8px dialogs | Present in Fluent-round-Light |
| Windows cursors / Segoe | Correctly skipped (no Windows system partition) |

## Config knobs (user.conf)

```bash
INSTALL_FONTS=auto          # auto|never|force
APPLY_TERMINAL_FONT=false
USE_WINDOWS_CURSORS=auto    # auto|never|force
```
