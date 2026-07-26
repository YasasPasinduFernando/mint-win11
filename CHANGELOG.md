# Changelog

All notable changes to this project are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and this project
adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] — 2026-07-26

**Windows 11 Transformation Pack — stable release.**

Visual polish on top of the 2.x line. Installer architecture, backup, rollback
and the test suite are unchanged from the last development builds.

### Polished
- **Nemo / This PC** — Win11 Explorer pixel metrics: soft `#CCE8FF` selection
  (not inverted solid blue), 248px nav pane, 36px sidebar rows, 40px toolbar,
  32px list headers, `#E5E5E5` separators, 8px menu/popover radius.
- **Taskbar** — clock pad/centering, denser tray spacing, combo-menu 8px radius.
- **Fonts / cursors** — Segoe UI (+ Variable) and win2xcur Windows cursors when a
  Windows partition is mounted; Noto Sans + Fluent cursors otherwise. Never
  downloads Microsoft assets.

### Known Cinnamon limitations
See [RELEASE-NOTES.md](RELEASE-NOTES.md).

## [2.6.0] — 2026-07-26

Final visual fidelity pass before the stable line. No installer architecture,
backup, rollback or test changes.

### Changed
- **Typography.** Imports Segoe UI Variable and Segoe Fluent Icons when present
  on a mounted Windows `Fonts` directory (never downloaded). Applies the UI face
  to Cinnamon + GNOME interface/document fonts and titlebars. Optional terminal
  monospace via `APPLY_TERMINAL_FONT` (off by default).
- **This PC / Nemo.** GTK3 Explorer-like chrome (toolbar, path bar, sidebar,
  selection, status bar spacing) via `~/.config/gtk-3.0/gtk.css` sentinel.
- **Taskbar.** Tighter launcher gaps (6px), 120ms hover, tray/clock padding,
  Start glyph 22px at 48px panel, pressed/checked plates.
- **Corners.** Shell dialogs/notifications/OSD forced to 8px; window CSD still
  from Fluent-round (Muffin has no radius setting).
- **Cursors.** Optional `USE_WINDOWS_CURSORS=auto` converts mounted
  `Windows/Cursors` with win2xcur into `Win11-cursors`; Fluent remains fallback.

### Honest limitations
- No mica/acrylic blur on the panel (Cinnamon/St).
- No Muffin corner-radius API — themed CSD ≈ 8px, not pixel-identical to Win11.
- This machine may have no Windows system partition; Segoe/Windows cursors then
  stay on Noto Sans + Fluent cursors.
- Nemo remains Nemo — visual familiarity only, not Explorer behaviour.

## [2.5.0] — 2026-07-26

### Changed
- **Icon theme migration.** Application, places, devices, MIME and category icons
  now come from [Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme)
  (`Win11` / `Win11-dark`) instead of Fluent. Fluent GTK/Cinnamon theme and Fluent
  cursors are unchanged.
- **Inheritance.** Upstream `Inherits=hicolor,breeze` is rewritten to
  `Inherits=hicolor` so missing icons never pull KDE Breeze artwork.
- **Desktop places.** Nemo now shows This PC, Home, Recycle Bin, Network and
  mounted volumes with the Win11 places artwork.
- Legacy Fluent application icon directories are removed on install so styles do
  not mix; Fluent cursors remain.

### Honest trade-offs
- Win11-icon-theme coverage is large but not universal; rare apps still fall
  back to hicolor (app-shipped) icons, which may not match the Win11 look.
- Folder accent colours from the Fluent GTK accent are no longer mirrored in
  the icon pack (Win11 default yellow folders).
- Some symbolic panel glyphs are still greyscale by design (status icons).

## [2.4.0] — 2026-07-26

Ruthless Windows 11 visual audit. Stops claiming visual identity; documents
every remaining gap. Fixes that survived measurement:

### Fixed
- **Faded taskbar icons (panel alpha).** The panel was `rgba(..., 0.92)`, so
  wallpaper colour bled through every icon. Cinnamon cannot blur mica behind
  the panel, so the panel is now solid `#F3F3F3` / `#202020`.
- **Taskbar button width.** GWL forces `padding-left/right: 0` as an inline
  style, so earlier CSS padding never applied. `min-width: 44px` matches the
  Windows 11 default button width and actually lands.
- **Start button position.** Start was on the far left; Windows 11 centres it
  with the pinned apps. The start applet now shares the centre zone with the
  window list.
- **Start menu structure.** Restyling Mint Menu cannot produce a pinned grid
  + Recommended layout. The pack now installs **MenuEleven** (`menueleven@djb`,
  actively maintained on Cinnamon Spices, last updated 2026-06-15) — a
  Cinnamenu fork preconfigured for a Windows 11 layout. Still not Windows 11.

### Honest limitations (unchanged by this pack)
- Start logo is original artwork, not the Microsoft trademarked logo.
- Fluent icons at 24px are softer than Windows 11's own assets (SVG AA + a
  flatter design language). No CSS opacity was dimming them.
- No acrylic/mica blur on panel or Start (Cinnamon/St limitation).
- No Quick Settings flyout; tray icons stay individual applets.
- Window radius is already Fluent's 8px; Windows 11 is also ~8px — matched.
- Exact Task View (windows + desktops in one surface) needs Cinnamon patches.

## [2.3.0] — 2026-07-26

A final taskbar and window-switching polish pass. No installer, backup,
rollback or test logic changed.

### Added

- **Windows 11 taskbar state indicators.** Focused apps get the wide accent
  pill, running apps the small grey dot, both centered under the icon with
  the same 4px bottom gap Windows uses. St paints neither per-side borders
  nor positioned gradients, so the pills are tiny SVGs placed with
  `background-position`; they live in the theme's own assets folder and are
  removed with it on uninstall.
- **Win+Tab opens Scale**, Cinnamon's window overview and the closest native
  match to the Windows 11 Task View (Expo shows workspaces, not windows).
  The stock `Ctrl+Alt+Down` binding is kept alongside, and the key is part
  of the keybindings backup component.

### Changed

- **Start logo geometry.** The 2x2 squares now use a 4/18/4
  margin/square/gap grid: at the applet's 24px every edge lands on an
  integer pixel (2/9/2), verified to rasterise with zero anti-aliased
  pixels. The old 6/17/2 grid produced 8.5px squares at 24px, which is why
  the logo looked soft and washed out.
- **Taskbar buttons.** No more numeric window-count badges (Windows marks
  extra windows with indicators, never numbers), 38px icon-only buttons
  (7px side padding around the 24px icon, matching Win11's button
  proportions), and animated hover thumbnails.
- **Alt+Tab switcher.** Style is now `icons+thumbnails` — app icons,
  window titles and a live thumbnail in one popup — restyled as a Windows
  11 card: rounded 8px surface, hairline border, fluent shadow, rounded
  item plates with 150ms hover transitions and accent-outlined selection.
- **Dark mode tray contrast.** Tray glyphs and the clock are pure white on
  the dark taskbar instead of 87% white, matching Windows 11 dark.

### Verified

- Fluent icon lookups resolve to exact-size or scalable SVGs inside the
  theme (no bitmap upscaling), symbolic icons are only used where panels
  expect them, the icon cache is valid, and `Inherits=hicolor` is correct:
  hicolor is what carries the app-shipped fullcolor icons.

## [2.2.0] — 2026-07-26

A Fluent UI polish pass driven by target mockups: every shell surface now
follows one set of Windows 11 metrics. No installer, backup, rollback or test
logic changed; the delta is the override stylesheets plus a refresh-aware
injector.

### Changed

- **Start menu surface.** 8px corners, an opaque mica-style surface
  (`#f9f9f9` light / `#202020` dark) with a hairline border and a soft fluent
  shadow. The previous 3% translucency read as ghosting because Cinnamon
  cannot blur behind popups without the sassc-built theme, so text from
  windows underneath bled through.
- **Start menu search.** The entry is now a Windows 11 pill: fully rounded,
  white with a hairline border, and a constant 1px border so it no longer
  shifts by a pixel when it gains focus.
- **Context menus and applet popups.** Rows use Win11 metrics — 4px radius,
  7px vertical padding, a soft 6% hover instead of the theme's heavy 12%
  grey, and 150ms hover transitions.
- **Taskbar.** The heavy drop shadow above the panel is gone, replaced by the
  hairline top edge Windows 11 uses; the surface is now `#F3F3F3`/`#202020`
  at 92% opacity. Taskbar buttons, launchers and tray applets highlight as
  rounded 4px pills with 3px margins and 150ms transitions, matching the
  Win11 hover pill.
- **Menu style injector refreshes.** `theme_style_mint_menu` now compares the
  injected block against the shipped stylesheet and replaces an outdated
  block instead of skipping, so upgrades reach already-installed themes.
  Sentinel comments still make the operation idempotent.

## [2.1.0] — 2026-07-26

A visual polish pass: the goal is a desktop that is hard to tell apart from
Windows 11 at a glance, without giving up any stability or reversibility.

### Added

- **Complete Mint menu styling.** Linux Mint's menu applet uses its own
  `appmenu-*` style classes that the upstream Fluent Cinnamon theme does not
  cover, so the menu rendered as a patchwork of light theme and Cinnamon's
  built-in dark defaults: dark sidebar on a light menu, an invisible username,
  translucent regions showing the window behind. Palette-matched override
  stylesheets (`assets/themes/appmenu-*.css`) are appended to the theme this
  installer builds, between sentinel comments so re-runs are idempotent. They
  are removed with the theme on uninstall.
- **Stacked taskbar clock.** Time above a short locale date, exactly like the
  Windows 11 tray clock (`CLOCK_STACKED=true`, uses the calendar applet's own
  custom-format setting).
- **Explorer-style Nemo chrome.** The File/Edit menubar is hidden like Windows
  11 Explorer — Alt brings it back (`NEMO_HIDE_MENUBAR=true`). A slow second
  click renames, and dates use the locale short format like Explorer's date
  column.

### Changed

- **Pixel-perfect start logo.** The start button is now the flat four-square
  Windows 11 mark instead of rounded gradient panes: sharp corners, a 2/17 gap
  ratio matching the original glyph, deep azure `#0078D4` on light panels and
  luminous `#4CC2FF` on dark ones. Geometry is chosen so the gap rasterises as
  a clean 1px line at the applet's 24px and every edge lands on an integer
  pixel at 48px, keeping HiDPI rendering crisp.
- **Windows 11 taskbar icon sizing.** Launcher icons are pinned at half the
  panel height capped at 24px (Windows' own ratio) instead of growing with the
  panel, and tray icons stay at 16px. The taskbar no longer looks crowded at
  48px.
- Fluent icons were re-evaluated against alternatives (`Win11-icon-theme`,
  `We10X`); Fluent remains the choice: it is the same design language as
  Windows 11, more actively maintained, complete with symbolic variants, and
  avoids mixing icon styles.

## [2.0.0] — 2026-07-25

A full rewrite around a component-based backup engine and a transactional installer.

### Added

- **Centered taskbar.** The window list is moved into the panel's centre zone, giving the
  signature Windows 11 layout while the start button stays left and the tray stays right. Applets
  on other panels and monitors are preserved untouched.
- **Live applet configuration.** Menu icon, menu label, icon-only window buttons and pinned apps
  are written to `~/.config/cinnamon/spices/` and reloaded through Cinnamon's official
  `updateSetting` DBus method — the same path the settings UI uses.
- **Pinned pre-installation snapshot.** The first snapshot taken is pinned, exempt from pruning and
  never overwritten by later runs, so uninstalling always restores the desktop you actually started
  with instead of an already themed intermediate state. Rollback, by contrast, replays the snapshot
  from the current run so a failure undoes only that run.
- **Deferred next steps.** Optional features that had to be skipped (missing `sassc`, no Segoe UI
  available to import) are collected and printed as actionable suggestions at the end, rather than
  as warnings that scroll away mid-installation.
- **Component-level backup and restore.** Seven independently restorable components: `interface`,
  `wm`, `panel`, `effects`, `background`, `nemo`, `keybindings`.
  `./uninstall.sh --component nemo` reverts one piece without touching the rest.
- **Transaction rollback engine.** Each stage registers an undo action; failure or Ctrl+C unwinds
  the stack in reverse and replays the snapshot. `SIGINT` and `SIGTERM` are handled, not just
  errors.
- **Full CLI.** `--dry-run`, `--dark`, `--accent`, `--panel-height`, `--panel-position`,
  `--no-center`, `--no-fonts`, `--no-wallpaper`, `--no-panel`, `--no-nemo`, `--verify-only`,
  `--force`, `--yes`, `--debug`, `--config`.
- **Configuration validation.** Enums and integer ranges are checked before anything is modified,
  so a typo aborts the run instead of producing a broken desktop.
- **Safe config parser.** `KEY=value` parsing with `printf -v`; configuration files are never
  sourced or evaluated. Covered by a shell-injection unit test.
- **Path allow-list.** Every deletion passes `path_is_managed`, so files that are not ours cannot
  be removed even if the manifest is wrong.
- **Test suite** (`tests/run-tests.sh`): `bash -n`, ShellCheck with `-x`, theme naming, config
  parsing, panel layout idempotency, path safety, repository completeness, CLI surface.
- **Preflight and postflight verification** covering disk space, schema availability, directory
  permissions, installed files, applied settings and desktop health.
- Windows shortcuts that Mint does not ship: `Super+I` (settings) and `Ctrl+Shift+Esc` (task
  manager), merged into `custom-list` without disturbing existing user shortcuts.
- Nemo performance tuning: local-only thumbnails and item counts, 64 MiB thumbnail ceiling.
- Typography settings: subpixel antialiasing and slight hinting, matching Windows text rendering.
- GTK4/libadwaita theme linking so modern apps follow the theme.
- `CONTRIBUTING.md`, `SECURITY.md`, `config/README.md`, `assets/*/README.md`.
- Progress bars, spinners and a step counter in the installer UI.
- `logs/latest` and `backup/latest` convenience symlinks into the XDG runtime directories.

### Changed

- **Project layout** now follows the standard open-source shape: `config/`, `lib/`, `assets/`,
  `logs/`, `backup/`, `tests/`.
- **Configuration** moved from a single `config.conf` to `config/default.conf` plus a git-ignored
  `config/user.conf` for overrides, so user settings survive `git pull`.
- **Applet config path** corrected to `~/.config/cinnamon/spices/`; `~/.cinnamon/configs/` is
  legacy on Cinnamon 6.x and is now only backed up, not written.
- Default workspace count reduced from 4 to 2, matching Windows' single-desktop default more
  closely while keeping Expo useful.
- Window effect speed defaults to fast, matching Windows 11's short transitions.
- Alt+Tab defaults to `icons+preview`.
- Downloads are atomic: written to `.part` and moved into place only after a size check, so a
  partial transfer can never be mistaken for a complete one.
- `curl` is restricted to `--proto '=https' --tlsv1.2`.
- Runtime data moved entirely out of the repository tree into XDG directories.

### Fixed

- **Icon uninstall leaked data.** The upstream icon installer creates hidden shared base
  directories (`.Fluent-base`, `.Fluent-light-base`, `.Fluent-dark-base`) that the visible themes
  symlink into. These were not tracked, so uninstalling left hundreds of megabytes behind and
  turned the remaining themes into dangling links. They are now tracked and removed.
- **Start icon never appeared.** The bundled SVGs carried a non-ASCII character ahead of the root
  element, which made GdkPixbuf's content sniffing reject the file — silently, leaving the Mint
  logo in place. The artwork is now strict ASCII with the `<svg>` element first, the installer
  rasterises each icon before installing it, and the menu applet is pointed at an absolute path so
  it cannot pick up a stale icon-theme cache entry. A test rasterises the artwork on every run.
- **A re-run could not refresh a broken icon.** Writing an unchanged value emits no change event, so
  an applet that once failed to load an icon kept showing the old one forever. `--force` now clears
  the value before rewriting it.
- **Stray separator next to the start button.** With a centered window list the separator applet was
  left stranded in the left zone; separators now move to the right zone, ahead of the tray.
- **`find` inside command substitution could trigger a rollback.** With `set -E` an inherited `ERR`
  trap fired for non-zero exits that the caller already handled, aborting healthy installs. Traps
  now ignore subshell failures and the affected calls are explicitly tolerant.
- **`grep -q` in a pipeline could misreport results.** Under `pipefail`, `grep -q` exiting early
  gives the producer `SIGPIPE` (141), which made font, schema-key and package checks report false
  negatives. These now capture output and match in the shell.
- **`sudo` could hang a non-interactive run.** Optional package installation now probes with
  `sudo -n` and skips with a clear message when no TTY is available.
- **Theme name computation** now mirrors upstream's exact rules
  (`Fluent[-round][-accent][-Light|-Dark]`), including the fact that only the `round` tweak
  changes the directory name.
- **Accent colors** are applied to the icon theme as well, not just GTK.
- Rounded corners, solid, blur and no-border variants now correctly detect that they require
  `sassc`, and degrade to the standard build with a clear message instead of failing.
- Pinned apps and favorites are filtered against installed `.desktop` files, including Flatpak and
  Snap locations, so a missing app cannot produce an empty taskbar slot.
- Panel geometry preserves the monitor the panel currently lives on.
- `gsettings` writes are skipped when the value is already correct, making re-runs genuinely silent
  and much faster.

### Security

- Installer refuses to run as root.
- Log files are created with mode 600.
- See [SECURITY.md](SECURITY.md) for the full model.

## [1.0.0] — 2026-07-25

Initial release: Fluent theme, icons and cursors, wallpapers, Cinnamon and Nemo tweaks, a
timestamped backup, logging and an uninstaller.

[1.0.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v1.0.0
[2.6.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.6.0
[2.5.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.5.0
[2.4.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.4.0
[2.3.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.3.0
[2.2.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.2.0
[2.1.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.1.0
[2.0.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v2.0.0
[1.0.0]: https://github.com/YOUR-USERNAME/mint-win11/releases/tag/v1.0.0
