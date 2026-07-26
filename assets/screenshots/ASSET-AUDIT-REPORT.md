# Asset audit report — mint-win11 vs Windows 11

Date: 2026-07-26  
Branch: `ui-polish` @ `5f3ff32`  
Scope: evidence only. No further CSS/visual tweaks in this pass.

---

## 1. What causes the faded taskbar icons

### Ruled out (measured)

| Hypothesis | Evidence | Verdict |
|---|---|---|
| CSS `opacity` on taskbar icons | Live GWL actors: `Cinnamon_Slicer` and button boxes all report `opacity=255`. Override CSS has **no** icon opacity rules. | Not the cause |
| Symbolic icons used for apps | GTK lookup with default flags resolves `firefox`, `nemo`, `org.gnome.Terminal` to **fullcolor** `scalable/apps/*.svg`. GWL uses `create_icon_texture` / `St.IconType.FULLCOLOR`. | Not the cause for app icons |
| Broken icon cache | `~/.local/share/icons/Fluent/icon-theme.cache` exists and is valid; lookups succeed | Not the cause |
| Panel alpha washing icons | Panel was previously `rgba(..., 0.92)` (fixed in v2.4.0 to solid `#F3F3F3`). Top-edge sample is now `(243,243,243)`. Actor opacity still 255 either way. | Was a contributor; **already fixed**; residual fade remains |
| Compositor / muffin effects | No desaturate/dim effect on panel icons; `unredirect-fullscreen-windows=false` only | Not the cause |
| Wrong scaling size request | Zone icon size is 24px; Win11 default is also 24px; slicer renders 24×24 | Size request matches Win11 |

### Root cause (measured)

**The Fluent icon pack’s artwork at 24px.**

Rasterising Fluent SVGs at the taskbar size shows:

| Icon | Soft (AA) pixels @24 | Avg saturation | Avg value |
|---|---|---|---|
| Fluent `firefox` | 141 | 0.71 | 145 |
| Fluent `nemo` | 258 | 0.55 | 155 |
| Fluent `org.gnome.Terminal` | **342** | **0.03** | 193 |
| Fluent `folder` (24/places) | 26 | **0.00** | **54** |
| Fluent `computer` / `user-home` / `user-trash` | low | **0.00** | **54** |

Fluent’s 24px **places/devices** icons are effectively grey (saturation ≈ 0). Soft anti-aliased edges dominate app icons (especially Terminal). That reads as “faded / washed out” even at full opacity on an opaque panel.

Same check on **Win11-icon-theme** samples:

| Icon | Soft @24 | Avg saturation | Avg value |
|---|---|---|---|
| Win11 `firefox` | 86 | 0.76 | 146 |
| Win11 `folder` | 88 | **0.60** | **188** |
| Win11 `computer` | 86 | **0.71** | 131 |

Win11-icon-theme folders/devices are actually colourful. Fluent’s matching names are grey.

**Conclusion:** faded taskbar/desktop icons are an **icon-pack design/rasterisation** problem, not a Cinnamon CSS/opacity bug.

---

## 2. Should the current icon pack be replaced?

**Yes.**

Fluent is a good Fluent-Design companion to the Fluent GTK theme, but it is **not** the closest Windows 11 visual match:

- Places/devices at panel size are desaturated greys.
- App icons are flatter and softer than Win11 assets at 24px.
- Keeping Fluent optimises for theme-family consistency, not for “looks like Windows 11.”

Per project goal (“resemble Windows 11, not simply Fluent Design”), Fluent icons should be replaced.

---

## 3. Which icon pack is objectively closest to Windows 11?

### Ranking (actively maintained candidates)

| Rank | Theme | Stars | Last push | Completeness | Win11 likeness | Notes |
|---|---|---|---|---|---|---|
| **1** | [yeyushengfan258/Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme) | ~377 | 2025-11-14 | ~23k SVGs; apps/places/devices/status/symbolic | **Highest** — yellow folders, Win11 hardware, vivid apps | Explicitly “Win11”; still maintained; colour variants |
| 2 | [mjkim0727/Eleven-icon-theme](https://github.com/mjkim0727/Eleven-icon-theme) | ~20 | 2026-05-30 | Smaller; based on Segoe Fluent + Fluent + Cobalt | High intent | Newer maintainer activity but far less coverage/stars |
| 3 | [vinceliuice/Fluent-icon-theme](https://github.com/vinceliuice/Fluent-icon-theme) | ~849 | 2026-06-19 | Excellent coverage; best maintained overall | Medium — Fluent language, not Win11 chrome | **Current pack.** Best engineering, wrong target aesthetic |
| 4 | We10X / Win10Sur (yeyushengfan258) | 64–273 | 2022–2025 | Good | Win10-era | Wrong generation |
| — | Reversal (forks) | varies | 2026 | Colourful rectangles | Low Win11 fidelity | Not Win11 |
| — | Tela / Kora | high | 2026 | Excellent | Not Win11 | Out of scope |

### Recommendation

**Replace Fluent icons with `Win11-icon-theme` (default blue/yellow folder variant).**

Reasons:

1. Name and artwork target Windows 11, not generic Fluent.
2. Measured saturation of folders/devices matches Win11 expectations.
3. Still actively maintained (commits through 2025-11).
4. Large coverage (~23k SVGs) including symbolic/panel sets.
5. Eleven is closer in *intent* but too small/young for a default production dependency.

**Keep Fluent GTK/Cinnamon theme** (window chrome). Only the **icon theme** should switch.

Installer work required (not done in this STOP pass):

- `fetch_win11_icons` + `icons_install` targeting Win11-icon-theme  
- `icon_variant_name` → `Win11` / `Win11-dark`  
- manifest / uninstall paths for `Win11*`  
- enable Nemo desktop icons: This PC, Home, Trash, Network, volumes  

---

## 4. Can Windows cursors be improved?

### Current

`Fluent-cursors` / `Fluent-dark-cursors` from the Fluent icon repo. Maintained (same upstream, push 2026-06). Xcursor, includes animated `progress`/`wait`. HiDPI via multi-size Xcursor entries.

### Alternatives researched

| Cursor set | Maintained? | Win11-like? | Verdict |
|---|---|---|---|
| Fluent-cursors | Yes (2026) | Fluent arrow, not Win11 aero | Current; acceptable |
| Win10OS-cursors / We10XOS-cursors / WinSur-* | **No** (last push 2020–2021) | Win10-ish | Do not ship as default |
| Bibata | Yes | Material, not Win11 | Wrong look |
| Capitaine | Stale (2022) | macOS/Breeze | Wrong look |
| Dedicated “Win11 cursors” X11 theme | **None actively maintained with meaningful adoption** | — | Gap |

### Recommendation

1. **Default:** keep Fluent-cursors until a maintained Win11 Xcursor exists.  
2. **Best true Win11 cursors:** if the user has a Windows install, convert Microsoft’s cursor files with [win2xcur](https://github.com/quantum5/win2xcur) (same legal model as Segoe import). Optional future installer feature, not a download of Microsoft assets.  
3. Do **not** switch to abandoned Win10OS/We10XOS cursor repos.

---

## 5. Remaining differences caused by Cinnamon itself

These cannot be fixed with icons/CSS alone without patching Cinnamon:

| Gap | Why Cinnamon blocks it |
|---|---|
| Acrylic / mica blur on taskbar & Start | St/Cinnamon panel has no wallpaper blur pipeline |
| Quick Settings flyout (grouped Wi‑Fi/volume/battery pill) | Tray is separate applets, not one shell surface |
| Exact Task View (windows + desktop strip) | Expo = workspaces; Scale = windows; no combined surface |
| True Windows Start (animated tiles, account flyout, Microsoft search) | Even MenuEleven is a Cinnamenu fork, not Shell |
| GWL button padding from theme CSS | Applet forces `padding-left/right: 0` inline |
| Per-side border indicators | St does not paint per-side borders (workarounds only) |
| Snap layouts flyout on maximize hover | Not in Cinnamon |
| Pixel-identical Microsoft Start logo | Trademark; must stay original artwork |

**Not** Cinnamon’s fault (fixable with assets/config):

- Icon pack choice → **Win11-icon-theme**  
- Desktop icon visibility (This PC / Network / Trash / Home) → Nemo `org.nemo.desktop.*` keys (currently mostly `false`)  
- Cursor authenticity → optional win2xcur from owned Windows partition  

---

## Taskbar measurement snapshot (current session)

| Metric | Windows 11 default | Current mint-win11 | Match? |
|---|---|---|---|
| Panel height | 48px | 48px | Yes |
| Icon size | 24px | 24px | Yes |
| Button width | 44px | 44px (`min-width`) | Yes |
| Actor opacity | 255 | 255 | Yes |
| Panel fill | mica | solid `#F3F3F3` | Closest without blur |
| Start position | centred with apps | MenuEleven in centre zone | Yes (layout) |
| Logo | Microsoft mark | Original 4-pane SVG | Intentionally different |
| Icon artwork | Windows assets | **Fluent (grey places)** | **No — replace** |

---

## Decision summary

1. **Faded icons:** Fluent artwork/AA at 24px (places sat≈0). Not CSS opacity.  
2. **Replace Fluent icons:** **Yes.**  
3. **Closest maintained pack:** **Win11-icon-theme**.  
4. **Cursors:** keep Fluent-cursors; optional win2xcur from Windows partition for true Win11 pointers.  
5. **Cinnamon limits:** blur, Quick Settings, Task View, exact Start — cannot be asset-fixed.

**Stopped here.** No further visual tweaks until you approve switching the installer to Win11-icon-theme and enabling desktop icons.
