# Pre-release validation (v1.0.0)

Recorded on Linux Mint 22.3 Cinnamon prior to the public tag.

| Check | Result |
|-------|--------|
| `./tests/run-tests.sh` | Pass |
| `bash -n` on entry scripts and `lib/*.sh` | Pass |
| `shellcheck -x` on the same set | Pass |
| `./install.sh --dry-run --yes` | Pass |
| `./uninstall.sh --dry-run --yes` | Completes (leftover-theme warnings expected if a live install remains) |
| `./uninstall.sh --list-backups` | Lists XDG backups |
| Hardcoded `/home/<user>` in sources | Absent |
| Microsoft fonts/cursors in repository | Absent |
| Application-specific IDE hacks | Absent |

CI: [`.github/workflows/lint.yml`](../.github/workflows/lint.yml) runs ShellCheck, `bash -n`, and the unit suite on push and pull requests to `main`.
