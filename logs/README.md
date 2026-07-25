# Runtime data — logs

Actual log files are **not** stored in the repository. They are written to:

```
~/.local/share/mint-win11/logs/
```

After the first run, `logs/latest` in this directory is a symlink to that location, so you can
read the newest log without leaving the project:

```bash
less logs/latest/latest.log
```

Each run creates `install-<timestamp>.log` or `uninstall-<timestamp>.log` containing the
environment, every command executed, every setting changed and every warning. Log files are
created with mode 600.
