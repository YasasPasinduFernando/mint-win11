# Pre-release validation (v1.0.0)

Recorded on a Linux Mint 22.3 Cinnamon host prior to the public tag.

| Check | Result |
|-------|--------|
| `./tests/run-tests.sh` | **136/136 passed** |
| `bash -n` on `install.sh`, `uninstall.sh`, `tests/run-tests.sh`, `lib/*.sh` | Pass |
| `shellcheck -x` on the same set | Pass |
| `./install.sh --dry-run --yes` | Pass (9/9 stages) |
| `./uninstall.sh --dry-run --yes` | Completes; leftover-theme warnings expected when a live install remains |
| `./uninstall.sh --list-backups` | Lists XDG backups |
| Idempotent re-apply | Covered by unit tests + dry-run second pass in suite |
| Application-specific hacks | Absent from tree (grep clean) |
| Hardcoded `/home/<user>` in sources | Absent |
| Microsoft fonts/cursors in repo | Absent |

GitHub Actions workflow `.github/workflows/lint.yml` re-runs ShellCheck, `bash -n`, and the unit suite on push/PR.
