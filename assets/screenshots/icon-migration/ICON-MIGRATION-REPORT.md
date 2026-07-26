# Icon migration report — Fluent → Win11-icon-theme

**Date:** 2026-07-26  
**Pack version:** 2.5.0  
**Active theme after migration:** GTK `Fluent-round-Light`, icons `Win11`, cursors `Fluent-cursors`

## Verdict

Migration completed. Application, places, devices, MIME and desktop icons now use
[Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme). Fluent
application icon directories were removed; Fluent cursors were kept. Inheritance is
`Inherits=hicolor` only.

Success is declared with the before/after evidence under this directory.

## Category verification

| Category | Status | Notes |
|----------|--------|-------|
| Desktop — This PC | OK | `computer` → `devices/scalable/computer.svg` |
| Desktop — Home | OK | `user-home` → places scalable |
| Desktop — Recycle Bin | OK | `user-trash` → places scalable |
| Desktop — Network | OK | `network-workgroup` → devices/places |
| Desktop — Mounted drives | OK | `volumes-visible=true`; `drive-harddisk` present |
| Panel | OK | App icons from `apps/scalable`; StIcon/CinnamonSlicer `opacity=255` |
| Applications | OK | See app table below |
| Drives | OK | `drive-harddisk`, `media-optical`, … |
| Folders | OK | Yellow Win11 `folder` / `folder-*` |
| Network | OK | `network-workgroup`, `network-server`, `folder-remote` |
| System Settings | OK | Desktop `Icon=preferences-desktop` → Win11 preferences |
| Trash | OK | `user-trash` / `user-trash-full` |
| Removable devices | OK | `drive-removable-media` |
| Bookmarks | OK | `user-bookmarks`, `bookmark-new` |
| MIME types | OK | `mimes/scalable` (e.g. `text-x-generic`) |
| Places | OK | Documents, downloads, etc. |

Nemo desktop keys enabled and backed up: `computer-icon-visible`,
`home-icon-visible`, `trash-icon-visible`, `network-icon-visible`,
`volumes-visible`.

## Application icons

| App | Desktop `Icon=` | Resolved from | Full color @24 |
|-----|-----------------|---------------|----------------|
| Chrome | `google-chrome` | Win11 apps/scalable | sat≈0.76 |
| Firefox | `firefox` | Win11 apps/scalable | sat≈0.77 |
| Cursor | `co.anysphere.cursor` | App pixmap (`/usr/share/pixmaps/…`) via hicolor | App artwork |
| IntelliJ IDEA | absolute `/opt/intellij-idea/bin/idea.svg` | **Bypasses** icon theme | Vendor SVG |
| Terminal | `org.gnome.Terminal` | Win11 apps/scalable | Grey by design (sat≈0) |
| Files | `system-file-manager` | Win11 apps/scalable | sat≈0.82 |
| Settings | `preferences-desktop` | Win11 preferences/32 | sat≈0.25 (blue gear) |
| Software Manager | `mintinstall` | Win11 apps/scalable | sat≈0.83 |
| LibreOffice | `libreoffice-writer` | Win11 apps/scalable | sat≈0.26 |
| Calculator | `org.gnome.Calculator` | Win11 apps/scalable | sat≈0.63 |

## Inheritance and cache

- Upstream `Inherits=hicolor,breeze` → patched to **`Inherits=hicolor`**
- No Breeze / Mint-Y / Fluent app-icon mix for missing names
- `icon-theme.cache` rebuilt for `Win11` and `Win11-dark`
- Legacy Fluent app themes (`Fluent`, `Fluent-dark`, `Fluent-light`, `.Fluent-*`) removed
- Fluent cursors retained

## Full-color fix (important)

Upstream ships greyscale `places/{16,22,24}` and `devices/{16,22,24}`. GTK prefers
those exact sizes, so 24px folders/This PC looked washed out even though scalable
artwork is colourful.

**Installer now deletes those greyscale fixed-size trees** after install so every
size (24/32/48/HiDPI) resolves to scalable fullcolor SVGs.

| Icon | Before fix @24 (fixed file) | After fix @24 (scalable) |
|------|-----------------------------|--------------------------|
| folder | sat≈0.00, maxC≈56 | sat≈0.61, maxC=255 |
| computer | sat≈0.00, maxC≈55 | sat≈0.70, maxC=229 |
| user-trash | sat≈0.00, maxC≈58 | sat≈0.19, maxC=246 |

## Rendering measurements

| Check | Result |
|-------|--------|
| Panel `StIcon` / `CinnamonSlicer` opacity | **255** (sampled from live Cinnamon panel) |
| Icon theme | `Win11` |
| Lookups @24/32/48/96 | Scalable (or preferences/32) fullcolor paths |
| HiDPI | `*@2x` aliases present; 96px requests use scalable |
| Washed-out places @24 | Fixed by removing greyscale fixed sizes |

Detailed per-icon metrics: [`metrics.json`](./metrics.json).

## Comparison assets

| File | Contents |
|------|----------|
| [`before-bar.png`](./before-bar.png) / [`after-bar.png`](./after-bar.png) | Taskbar strip |
| [`before-icons-4x.png`](./before-icons-4x.png) / [`after-icons-4x.png`](./after-icons-4x.png) | 4× nearest-neighbour crop of centre taskbar |
| [`after-desktop.png`](./after-desktop.png) | Full desktop after migration |
| [`after-desktop-icons.png`](./after-desktop-icons.png) | Desktop places crop (This PC / Home / …) |
| [`fluent-vs-win11-48.png`](./fluent-vs-win11-48.png) | Side-by-side Fluent source vs Win11 @48 |
| [`win11-grid-{24,32,48}.png`](./win11-grid-24.png) | Size grids |
| [`compare-bar-before-after.png`](./compare-bar-before-after.png) | Taskbar before \| after |

**Note:** The original “before desktop” capture in `/tmp` was only a 1205×50 strip
(not a full 1080p frame). Taskbar before/after and the Fluent-vs-Win11 grid are the
reliable visual comparisons; after-desktop is a full 1920×1080 frame.

### Fluent → Win11 differences (summary)

- **Folders / places:** grey Fluent 24px → yellow Win11 folders (largest visual win)
- **This PC / drives:** greyscale panel glyphs → colourful Win11 devices (after fullcolor patch)
- **Chrome / Firefox / Files / Software:** higher saturation, sharper Win11 shapes
- **Terminal:** remains low-saturation dark window chrome (Win11 design, not CSS opacity)
- **GTK/window chrome:** still Fluent (unchanged by design)

## Regressions / trade-offs (not hidden)

1. **GTK accent no longer colours icon folders** — Win11 default yellow only.
2. **IntelliJ uses an absolute `Icon=` path** — theme cannot restyle it; Win11 has
   `idea.svg` but the `.desktop` never asks for it.
3. **Cursor IDE** uses its own pixmap via hicolor — correct, but not Win11-drawn.
4. **Terminal / some MIME icons** stay low-saturation by artwork design.
5. **Coverage gaps** fall back to hicolor (app-shipped), which may not match Win11.
6. **Removing greyscale 16/22/24 places/devices** may make some panel *status*
   place glyphs slightly less “symbolic”; apps/status/symbolic trees were kept.
7. **Uninstall dry-run** still runs `verify_removed` against a live tree, so it
   reports leftover Fluent/Win11 paths — expected for `-n`; a real uninstall clears them.

## Validation suite

| Check | Result |
|-------|--------|
| Unit / shellcheck / artwork tests | 136/136 (after SC2115 fix) |
| Installer dry-run | Pass — plan shows Icons `Win11` |
| Force install migration | Pass — 17/17 verify |
| Idempotent reinstall (`-y` no `-f`) | Pass — reuses installed Win11 |
| Icon cache rebuild | Pass (`gtk-update-icon-cache`) |
| `install.sh --verify-only` | Pass |
| Uninstall dry-run | Completes; leftover checks fail by design under `-n` |
| Backup listing | Pass — pre-install pin retained |

## Installer changes (this commit)

- `fetch_win11_icons` + `icon_variant_name` → `Win11` / `Win11-dark`
- Inherit patch, fullcolor places/devices fix, Fluent app-icon removal
- Nemo desktop places enabled + backup keys
- Docs / CHANGELOG 2.5.0
