# Contributing to mint-win11

Thanks for wanting to help. This project has one job: make Linux Mint 22.3 Cinnamon look like
Windows 11 **without ever putting a user's desktop at risk**. Every contribution is judged against
that second half first.

## Ground rules

1. **Nothing outside `$HOME`.** No writes to `/usr`, no package replacement, no system services.
2. **Everything reversible.** If your change writes a setting, add its key to the right component
   in `lib/backup.sh`. If it creates a file, record it with `manifest_add`.
3. **Idempotent.** Running the installer twice must be a no-op the second time.
4. **No daemons, no polling, no cron.** The pack must cost nothing when it is not running.
5. **Verify, do not guess.** Check the schema exists (`gsettings list-keys`), check the enum range
   (`gsettings range`), check the upstream installer's actual arguments. Guessed keys are the main
   source of bugs in projects like this one.
6. **Mint 22.3 Cinnamon only.** Portability requests will be declined; a single tested target is
   what makes the safety guarantees credible.

## Development setup

```bash
git clone https://github.com/YOUR-USERNAME/mint-win11.git
cd mint-win11
sudo apt install shellcheck        # for the quality gate
./tests/run-tests.sh
./install.sh --dry-run --debug
```

Work on a VM or a spare account when testing real installs. `./uninstall.sh` restores your
settings, but a VM snapshot is faster to iterate with.

## Code style

- `#!/usr/bin/env bash` and `set -Eeuo pipefail` in every entry point.
- ShellCheck clean with `-x`. No new `disable=` directives without a comment explaining why.
- Quote every expansion: `"${variable}"`, not `$variable`.
- `local` for every function variable.
- Function names are `module_action`, e.g. `panel_apply_geometry`.
- A comment block above each function: what it does, what its arguments are, what it prints.
- Comments explain *why*, never *what the next line does*.
- Modules start with a `[[ -n "${MW_LIB_X:-}" ]] && return 0` source guard.
- No feature may abort the installer for a non-essential failure. Warn and continue.

## Adding a setting

1. Add the key to the correct array in `lib/backup.sh` so it is snapshotted.
2. Apply it with `gset`, which validates the schema and honours `--dry-run` for you.
3. Add an assertion to `lib/verify.sh` if the setting is user visible.
4. Document the option in `config/default.conf` with a comment.
5. Add a unit test to `tests/run-tests.sh` if there is any logic involved.

## Adding a configuration option

1. Define it in `config/default.conf` with a comment and a sensible default.
2. Validate it in `config_validate` (`lib/common.sh`) — enums and integers both have helpers.
3. Add a CLI flag in `install.sh` if it is something people will want to try quickly.
4. Mention it in the README options table.

## Pull requests

Before opening one:

```bash
./tests/run-tests.sh          # must pass, including shellcheck
./install.sh --dry-run        # must complete cleanly
./install.sh                  # on a VM
./install.sh                  # again — must report no changes
./uninstall.sh                # must restore and verify
```

In the PR description, state what you verified and on which Cinnamon version. Include a screenshot
for anything visual.

## Reporting bugs

Include:

- Linux Mint and Cinnamon versions (`cinnamon --version`)
- The command you ran
- The log file from `logs/latest/` (it contains no personal data beyond paths)
- What you expected and what happened instead

## Licence

Contributions are accepted under [GPL-3.0-or-later](LICENSE), the same licence as the project.
