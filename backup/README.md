# Runtime data — backups

Backups are **not** stored in the repository. They are written to:

```
~/.local/share/mint-win11/backups/<timestamp>/
```

After the first run, `backup/latest` in this directory is a symlink to that location.

```bash
./uninstall.sh --list-backups                 # show all snapshots
./uninstall.sh --backup 20260725-231500       # restore a specific one
./uninstall.sh --component panel              # restore one component
```

Each snapshot contains the gsettings values of all seven components, full dconf dumps, copies of
the themes and icons that were active, your applet settings JSON with an inventory, and your
wallpaper file. The oldest snapshots are pruned automatically once `MAX_BACKUPS` is exceeded.
