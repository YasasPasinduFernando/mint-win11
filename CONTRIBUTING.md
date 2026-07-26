# Contributing to mint-win11

Thanks for helping. This pack targets **Linux Mint 22.3 Cinnamon only**. Keep
changes focused, reversible, and honest about Windows 11 fidelity.

## Code of conduct

Participation is governed by [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md).

## Development setup

```bash
git clone https://github.com/<OWNER>/mint-win11.git
cd mint-win11
./tests/run-tests.sh
./install.sh --dry-run --yes
```

Do not commit `config/user.conf`, `.cache/`, `logs/latest`, or `backup/latest`.

## Coding standards

- Bash with `set -Eeuo pipefail` in entry scripts
- ShellCheck-clean (`./tests/run-tests.sh` runs it)
- Prefer small functions with a `# name — …` header comment
- User-facing strings via `lib/ui.sh` / `lib/logging.sh`
- Never download Microsoft fonts or cursors
- Never add application-specific hacks for a single third-party app
- Paths must use `${HOME}` / XDG — no hardcoded usernames or machine mounts

## Commit conventions

Use concise, imperative subjects:

```
feat: …
fix: …
docs: …
refactor: …
chore: …
test: …
```

Keep commits focused. Do not bundle unrelated refactors with features.

## Branch naming

```
feature/<short-topic>
fix/<short-topic>
docs/<short-topic>
release/vX.Y.Z
```

## Pull requests

1. Fork and branch from `main` (or the current release branch).
2. Run `./tests/run-tests.sh` and a dry-run install.
3. Update `CHANGELOG.md` under `[Unreleased]` when behaviour changes.
4. Fill in the PR template.
5. Keep diffs reviewable; screenshots welcome for UI changes.

## Issue reporting

Use the bug / feature templates under `.github/ISSUE_TEMPLATE/`.

Include Mint version (`/etc/linuxmint/info`), Cinnamon version, and a log from
`~/.local/share/mint-win11/logs/` when relevant.

## License

By contributing you agree your changes are licensed under **GPL-3.0-or-later**,
consistent with this repository.
