# mint-win11 1.0.0 — Release notes

**Windows 11 Transformation Pack for Linux Mint 22.3 Cinnamon**

A reversible, evidence-driven visual pack. It makes Cinnamon *feel* like
Windows 11. It does not claim to *be* Windows 11.

## Installation summary

```bash
git clone <this-repo> && cd mint-win11
./install.sh
```

Useful flags: `--dark`, `--accent purple`, `--dry-run`, `--yes`, `--force`.

Full rollback:

```bash
./uninstall.sh
```

| Component | Default |
|-----------|---------|
| GTK / Cinnamon / borders | Fluent-round (light or dark) |
| Icons | Win11-icon-theme (`Win11`) |
| Cursors | Fluent; or `Win11-cursors` if Windows `Cursors` is mounted |
| Fonts | Segoe UI / Variable if Windows `Fonts` is mounted; else Noto Sans |
| Taskbar | 48px bottom, centered Start + window list, solid surface |
| Start menu | MenuEleven when available |
| File manager | Nemo with Explorer-like CSS metrics |

Microsoft fonts and cursors are **never downloaded**. Mount a Windows install
you already own and re-run to import them.

## What 1.0 polishes

- Nemo selection, sidebar width (248px), toolbar/breadcrumb/list-header spacing
  aligned to Win11 Explorer ~100% DPI measurements
- Taskbar clock/tray micro-spacing
- Shell popup / combo-menu radii at 8px

## Known Cinnamon limitations (honest)

1. **No mica / acrylic blur** on the panel or Start — St cannot blur the wallpaper behind the panel without washing icons.
2. **No real Windows Start menu** — MenuEleven is the closest maintained applet.
3. **No Windows Task View** — Scale / Expo only.
4. **No Muffin corner-radius API** — window CSD radius comes from Fluent-round (~8px), not pixel-tunable.
5. **Nemo ≠ File Explorer** — no Home gallery, command bar, or Explorer navigation semantics.
6. **Quick Settings** flyout does not exist; tray icons stay separate applets.
7. **Segoe / Windows cursors** require a mounted Windows partition.
8. **Not trademark-identical** — Start glyph is original artwork, not the Microsoft logo.

## Validation

- Unit / shellcheck suite: unchanged, expected green
- Before / after screenshots: `assets/screenshots/v1-release/`

## License

See [LICENSE](LICENSE). Upstream Fluent / Win11-icon-theme retain their own licences.
