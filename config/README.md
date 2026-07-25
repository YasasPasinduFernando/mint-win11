# Configuration

| File | Purpose | Tracked in git |
|------|---------|----------------|
| `default.conf` | All defaults with documentation. Never edit. | yes |
| `user.conf.example` | Template for your own overrides. | yes |
| `user.conf` | Your overrides. Created by you. | no |

## Precedence

```
default.conf  <  user.conf  <  environment variables  <  command line flags
```

Example:

```bash
cp config/user.conf.example config/user.conf
$EDITOR config/user.conf
./install.sh

# one-off override without editing anything
COLOR_SCHEME=dark ./install.sh
./install.sh --dark --accent purple
```

## Parsing rules

The loader is deliberately strict and does **not** evaluate shell code:

- only `KEY=value` lines are read
- keys must match `[A-Za-z_][A-Za-z0-9_]*`
- surrounding single or double quotes are stripped
- unknown keys are reported as warnings and ignored
- values are validated before anything on your system is modified

This means a malformed config can never execute arbitrary commands.
