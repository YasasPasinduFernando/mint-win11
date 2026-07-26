# GitHub release package (v1.0.0)

Copy-paste helpers for the first public release.

## Repository description (short)

> Windows 11–style desktop for Linux Mint 22.3 Cinnamon — reversible, no root, no Microsoft asset downloads.

## Topics

```
linux-mint
cinnamon
windows-11
desktop-customization
fluent
bash
rice
gtk-theme
icon-theme
linux
```

## Release title

```
v1.0.0 — Windows 11 Transformation Pack for Linux Mint Cinnamon
```

## Release summary

```markdown
First public release of **mint-win11**.

Transform Linux Mint 22.3 Cinnamon into a clean Windows 11–inspired desktop:
Fluent theme, Win11 icons, centered taskbar, Explorer-like Nemo defaults, and
optional import of *your own* Windows fonts/cursors.

### Install
```bash
git clone https://github.com/<OWNER>/mint-win11.git
cd mint-win11
./install.sh
```

### Notes
- Fully reversible (`./uninstall.sh`)
- Microsoft fonts/cursors are never downloaded
- Cinnamon ≠ Windows — see README known limitations
```

## Visibility

Recommend **public**.

## Git tags

```bash
git tag -a v1.0.0 -m "mint-win11 v1.0.0"
git push origin v1.0.0
```

Also keep branch `main` (rename from `ui-polish` when publishing).

## First release version

**v1.0.0** (semantic versioning; this tag is the baseline).
