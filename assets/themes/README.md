# Themes

Fluent GTK themes are **downloaded at install time** (not bundled), so installs
track current upstream releases.

| Component | Upstream | Installed to |
|-----------|----------|--------------|
| GTK, Cinnamon, window borders | [Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme) | `~/.themes/Fluent…` |
| Icons | [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) | `~/.local/share/icons/Win11*` |
| Cursors | Fluent-icon-theme (`cursors/`) | `~/.local/share/icons/Fluent-*-cursors` |

This directory **does** ship small CSS/SVG overlays used by the installer:

- `appmenu-*.css` — panel / menu micro-polish
- `nemo-explorer-*.css` — Nemo Explorer-oriented styling
- `pill-*.svg` — taskbar indicator artwork

Archives cache under `~/.cache/mint-win11/`. The installer rewrites Win11
`Inherits=` to `hicolor` only and removes legacy Fluent *application* icon trees
while keeping Fluent cursors.
