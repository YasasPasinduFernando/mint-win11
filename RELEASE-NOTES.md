# Release notes — v1.0.0

**mint-win11** first public release: a reversible Windows 11–style makeover for **Linux Mint 22.3 Cinnamon**.

## Highlights

- Fluent GTK / Cinnamon / WM theme with light and dark variants
- Win11 icon theme and Fluent pointers (optional import of *your* Windows cursors)
- Centered 48px taskbar and optional MenuEleven Start layout
- Explorer-oriented Nemo defaults
- Timestamped backups, dry-run mode, crash rollback, and one-command uninstall
- No root required for the core install
- Microsoft fonts and cursors are **never** downloaded

## Install

```bash
git clone https://github.com/YasasPasinduFernando/mint-win11.git
cd mint-win11
./install.sh
```

Dry-run:

```bash
./install.sh --dry-run --yes
```

## Screenshots

Full 1920×1080 gallery: [`docs/screenshots/`](docs/screenshots/)

## Honest limits

This remains Cinnamon. Expect a strong visual approximation, not a Windows clone. See the README “Known limitations” section.

## Thanks

Upstream authors of Fluent GTK theme, Fluent icon cursors, Win11-icon-theme, MenuEleven, and early testers.
