# Wallpapers

This directory is intentionally empty. Wallpapers are obtained at install time and stored in
`~/.local/share/backgrounds/mint-win11/`.

## Source priority

1. **Your Windows partition.** If a Windows installation is mounted, images are copied from
   `Windows/Web/Wallpaper`. These are files you already have a licence for.
2. **Verified download.** Windows 11 wallpapers mirrored by
   [bartekl1/windows-ui-assets](https://github.com/bartekl1/windows-ui-assets). Microsoft retains
   copyright; the URLs are verified before each download.
3. **Generated locally.** `lib/wallpaper_gen.py` renders original Fluent style gradients with
   Pillow — smooth radial blooms with noise dithering to prevent banding, at 2560x1440 or higher.
   These are original artwork with no licensing restrictions, and work completely offline.

Every candidate is resolution-checked against `WALLPAPER_MIN_WIDTH` and `WALLPAPER_MIN_HEIGHT`
before being accepted, so a low quality image never ends up stretched across your desktop.

Set `WALLPAPER_SOURCE=none` in `config/user.conf` to leave your background alone entirely.
