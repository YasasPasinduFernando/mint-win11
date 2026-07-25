# Themes

This directory is intentionally empty. Themes are downloaded at install time rather than bundled,
so you always get the current upstream release instead of a stale copy.

| Component | Upstream | Installed to |
|-----------|----------|--------------|
| GTK, Cinnamon, window borders | [Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme) | `~/.themes/Fluent[-round][-accent][-Light\|-Dark]` |
| Icons | [Fluent-icon-theme](https://github.com/vinceliuice/Fluent-icon-theme) | `~/.local/share/icons/Fluent[-accent][-dark]` |
| Cursors | Fluent-icon-theme (`cursors/`) | `~/.local/share/icons/Fluent-cursors`, `Fluent-dark-cursors` |

Archives are cached in `~/.cache/mint-win11/` so re-running the installer does not re-download
them. Clear that directory to force a fresh fetch.

Note that the icon installer also creates hidden shared base directories
(`.Fluent-base`, `.Fluent-light-base`, `.Fluent-dark-base`) that the visible themes symlink into.
The uninstaller tracks and removes them too.
