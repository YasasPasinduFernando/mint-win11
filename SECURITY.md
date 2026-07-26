# Security policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 1.0.x   | Yes |
| < 1.0   | No |

## Reporting a vulnerability

Please **do not** open a public GitHub issue for security problems.

Report privately via GitHub **Security Advisories** on this repository
(“Report a vulnerability”), or email the maintainer address listed on the
GitHub profile / release notes if advisories are unavailable.

Include:

- Affected version / commit
- Steps to reproduce
- Impact (what an attacker could do)
- Any suggested fix

You should receive an acknowledgement within **14 days**. We will coordinate a
fix release before public disclosure when possible.

## Security model (what this project does)

- Installs only into the **user home directory** by default
- Downloads only from **hardcoded upstream URLs** (GitHub projects listed in `lib/common.sh`), with URL verification before fetch
- Never downloads Microsoft fonts or cursors
- Never runs as a persistent daemon
- Never modifies system packages unless you explicitly confirm an optional `apt` install
- Keeps a backup of settings before changes; failed installs attempt rollback

## What this project is not

- Not a sandbox for untrusted themes — review upstream Fluent / Win11-icon-theme releases
- Not responsible for third-party Cinnamon Spices (e.g. MenuEleven) beyond optional install
- Not a guarantee against malicious local configuration in `config/user.conf` you edit yourself

## Out of scope

- Compromise of your user account or session bus
- Bugs solely in upstream themes or Cinnamon itself
- Social-engineering via fake forks of this repository — always clone from the official URL
