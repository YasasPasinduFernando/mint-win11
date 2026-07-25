# Fonts

**This directory is empty and always will be.**

No font file is bundled with this project, and the installer never downloads one.

## Segoe UI

Segoe UI is proprietary Microsoft software. Redistributing it is not permitted, so this project
does not do it. What it does instead:

1. Looks for `Windows/Fonts` on volumes mounted under `/media`, `/mnt` and `/run/media/$USER`.
2. If found, copies the Segoe UI family into `~/.local/share/fonts/mint-win11/`, alongside a
   `README.txt` noting that the files remain Microsoft's property and are covered by the Windows
   licence attached to that installation.
3. Refreshes the user font cache and applies the font.
4. Removes those files again on uninstall.

Control this with `INSTALL_FONTS` in `config/user.conf`: `auto` (default), `never`, or `force`.

## Fallback

Without a Windows installation, the interface font falls back to **Noto Sans**, which ships with
Mint and is metrically the closest free neighbour to Segoe UI. Change it with `FALLBACK_UI_FONT`.
