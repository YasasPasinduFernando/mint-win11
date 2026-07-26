# Mouse pointers (Xcursor)

## Research summary

| Candidate | Status | Notes |
|-----------|--------|-------|
| Microsoft Win11 `aero_*` cursors | **Not redistributable** | Exact match only via the user’s own `C:\Windows\Cursors` |
| [win2xcur](https://github.com/quantum5/win2xcur) | Actively maintained | Preferred converter; hotspots, ANI delays; `-s` Windows shadow |
| [ani2xcursor](https://github.com/yuzujr/ani2xcursor) / [NekoCurX](https://github.com/AikoAii/NekoCurX) | Maintained | Alternatives; this pack standardizes on win2xcur |
| Bibata / GoogleDot / XCursor-Pro | FOSS | Modern Linux looks — not Win11 |
| Fluent cursors (vinceliuice) | FOSS | Closest **legal** Win11 Fluent aesthetic we ship |

**Conclusion:** no actively maintained theme may ship real Windows 11 pointer art.
Legal exact match = convert the user’s own Windows cursors; otherwise Fluent.

## Why Fluent alone can still look “wrong”

Many Linux Mint installs set the system default (`/usr/share/icons/default`) to
**Bibata**. Apps that ignore Cinnamon’s gsettings then show Bibata even when
`org.cinnamon.desktop.interface cursor-theme` is Fluent.

The installer therefore also writes:

- `~/.icons/default/index.theme` → `Inherits=<active theme>`
- a marked block in `~/.Xresources` (`Xcursor.theme` / `Xcursor.size`)

## Pipeline (optional, reversible)

1. `USE_WINDOWS_CURSORS=auto|force` (never downloads Microsoft cursors).
2. Discover `*/Windows/Cursors` or honour `WINDOWS_CURSORS_DIR`.
3. `force` may try `udisksctl mount` on large unmounted NTFS volumes.
4. Bootstrap a user-local win2xcur venv (`python3 -m venv --without-pip` + get-pip.py).
5. Convert with `win2xcur -s` → `~/.local/share/icons/Win11-cursors`.
6. Alias map covers Normal / Text / Busy / AppStarting / Hand / Move / Resize / Help / Unavailable.
7. Apply theme + `CURSOR_SIZE` (default 32).
8. Uninstall removes managed cursor themes and strips the Xresources block.

## Roles verified after install

Normal Select, Text Select, Busy, Working in Background, Precision, Hand, Move,
Resize (NS/EW/NESW/NWSE), Help, Unavailable — see
[`screenshots/07-mouse-cursors.png`](../screenshots/07-mouse-cursors.png).

## Limitations

- Exact aero art needs a mounted Windows install
- Linux has no Windows-style per-monitor cursor DPI engine; themes embed sizes
- Some apps hard-code cursors
- Wayland clients use the compositor API; XWayland still benefits from `~/.icons/default`
