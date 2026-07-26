# Security Policy

## Supported versions

| Version | Supported |
|---------|-----------|
| 2.x     | yes       |
| 1.x     | no        |

## Reporting a vulnerability

Please report security issues privately through GitHub's **Report a vulnerability** button on the
Security tab, rather than opening a public issue.

Include the affected file and function, how to reproduce it, and what an attacker could achieve.
Expect an acknowledgement within 72 hours and a fix or a plan within 14 days for anything
confirmed.

## Security design

These properties are deliberate and should be treated as invariants. A change that breaks one of
them is a security bug.

**No privilege escalation by default.** The installer refuses to run as root. `sudo` is used only
if you accept the optional package prompt, and only to run `apt-get install` with a fixed package
list.

**No arbitrary code from configuration.** `config_load_file` parses `KEY=value` lines with a
regular expression and assigns with `printf -v`. It never sources or evaluates the file, so a
malicious or corrupted config cannot execute commands. There is a unit test for this.

**No arbitrary code from the network.** Downloads go only to the hardcoded upstream URLs in
`lib/common.sh` and `lib/wallpaper.sh`. `curl` is invoked with `--proto '=https' --tlsv1.2`, so a
redirect to a plaintext or non-HTTPS protocol is refused. Archives are extracted into a cache
directory and their layout is validated before anything is executed.

**Deletion is allow-listed.** Every removal passes through `safe_rm`, which calls
`path_is_managed`. Only paths matching known patterns under `~/.themes`,
`~/.local/share/icons`, our wallpaper and font directories, and our own GTK4 links can be deleted.
`$HOME`, `/`, and anything under `/usr` are rejected outright.

**Backups are private.** Log files are created with mode 600. Backups live under
`~/.local/share/mint-win11/` and inherit your home directory's permissions.

**No persistent components.** The pack installs no services, timers, cron jobs or autostart
entries. Once the script exits there is no attack surface left running.

## Third party code

The installer downloads and runs the official installers from
[Fluent-gtk-theme](https://github.com/vinceliuice/Fluent-gtk-theme),
[Fluent-icon-theme](https://github.com/vinceliuice/Fluent-icon-theme) (cursors), and
[Win11-icon-theme](https://github.com/yeyushengfan258/Win11-icon-theme). Those scripts execute with
your user privileges. We pin to the projects' official release archives over HTTPS and verify the
archive layout, but we do not audit their contents on every release. If you need a stronger
guarantee, clone them yourself, review them, and point the cache at your reviewed copies.

## Out of scope

- Vulnerabilities in upstream Fluent projects — please report those to their maintainers.
- Anything requiring an attacker to already have write access to your home directory.
- Cosmetic issues in themes.
