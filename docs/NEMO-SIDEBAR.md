# Nemo sidebar width persistence

## Root cause

Nemo **already supports** persistent navigation-pane width natively:

| Layer | Role |
|-------|------|
| GTK `GtkPaned` | User drags the splitter |
| Nemo | On resize, writes `org.nemo.window-state sidebar-width` |
| dconf / gsettings | Survives new windows, logout, reboot |

Schema default: **170** (`org.nemo.gschema.xml`).

The pack was **overwriting** that key on every `nemo_apply`:

```bash
gset org.nemo.window-state sidebar-width 248
```

So a manual resize was saved by Nemo, then reset to 248 on the next installer re-run (or any apply path that calls `nemo_apply`). This was not a GTK paned bug and not a missing Cinnamon setting.

## Fix

`nemo_seed_sidebar_width` in `lib/nemo.sh`:

- If `sidebar-width` is still **170** (stock default) → seed **248** (Win11-like first-run width).
- Otherwise → **leave the user’s value alone**.

No auto-collapse, no auto-shrink, no reset on folder change or re-apply.

`sidebar-width` / `side-pane-view` are included in the nemo backup component so uninstall can restore the pre-pack value.

## Verify

1. Note width: `gsettings get org.nemo.window-state sidebar-width`
2. Resize the left pane in Nemo; close Nemo.
3. Confirm dconf updated: same `gsettings get` shows the new integer.
4. Reopen Nemo — pane matches.
5. Run `./install.sh -y` (re-apply) — width must **not** jump back to 248.
