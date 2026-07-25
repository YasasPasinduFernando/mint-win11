# Assets

| Directory | Contents |
|-----------|----------|
| `icons/` | Start button artwork shipped with this project (original work, GPL-3.0). |
| `themes/` | Empty placeholder. Themes are downloaded from upstream at install time. |
| `wallpapers/` | Empty placeholder. Wallpapers are sourced or generated at install time. |
| `fonts/` | Empty placeholder. No font is ever bundled — see the note below. |
| `screenshots/` | Screenshots for the README. |

## Why most directories are empty

Bundling themes would mean shipping a stale copy of someone else's actively maintained project.
Instead the installer fetches the latest release of the Fluent themes at install time, verifies
it, and builds the variant you asked for.

## Fonts

No font file is included in this repository and none is ever downloaded. Segoe UI is proprietary
Microsoft software. The installer copies it only from a Windows installation mounted on your own
machine, into `~/.local/share/fonts/mint-win11/`, and removes it again on uninstall. When no such
installation is present, the free Noto Sans is used instead.

## Icon artwork

`icons/mint-win11-start*.svg` are original drawings created for this project: four rounded panes
in a 2x2 grid with a Fluent style blue gradient, in neutral, light-panel and dark-panel variants.
They are licensed under GPL-3.0-or-later like the rest of the repository, and are not Microsoft
artwork.
