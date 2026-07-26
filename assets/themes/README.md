# Themes

This directory is intentionally empty. Themes are downloaded at install time rather than bundled,
so you always get the current upstream release instead of a stale copy.

| Component | Upstream | Installed to |
|-----------|----------|--------------|
| GTK, Cinnamon, window borders | [Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme) | `~/.themes/Fluent[-round][-accent][-Light\|-Dark]` |
| Icons | [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) | `~/.local/share/icons/Win11`, `Win11-dark` |
| Cursors | Fluent-icon-theme (`cursors/`) | `~/.local/share/icons/Fluent-cursors`, `Fluent-dark-cursors` |

Archives are cached in `~/.cache/mint-win11/` so re-running the installer does not re-download
them. Clear that directory to force a fresh fetch.

`index.theme` ships with `Inherits=hicolor,breeze`; the installer rewrites that to
`Inherits=hicolor` so Mint never mixes in KDE Breeze artwork for missing names. Legacy
Fluent *application* icon directories are removed on install; Fluent cursors are kept.
