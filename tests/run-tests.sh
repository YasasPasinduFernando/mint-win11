#!/usr/bin/env bash
# =============================================================================
# tests/run-tests.sh — quality gate
# =============================================================================
# Static analysis plus unit tests for the pure helper functions. Nothing here
# modifies the desktop, so it is safe to run anywhere, including CI.
#
#   ./tests/run-tests.sh
# =============================================================================

set -Eeuo pipefail

MW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export MW_ROOT

# shellcheck source=../lib/ui.sh
source "${MW_ROOT}/lib/ui.sh"
# shellcheck source=../lib/logging.sh
source "${MW_ROOT}/lib/logging.sh"
# shellcheck source=../lib/common.sh
source "${MW_ROOT}/lib/common.sh"
# shellcheck source=../lib/theme.sh
source "${MW_ROOT}/lib/theme.sh"
# shellcheck source=../lib/panel.sh
source "${MW_ROOT}/lib/panel.sh"
# shellcheck source=../lib/icons.sh
source "${MW_ROOT}/lib/icons.sh"
# shellcheck source=../lib/backup.sh
source "${MW_ROOT}/lib/backup.sh"

ui_init

TESTS_RUN=0
TESTS_FAILED=0

# -----------------------------------------------------------------------------
# assert_equals — compare two strings
# Arguments: $1 label, $2 expected, $3 actual
# -----------------------------------------------------------------------------
assert_equals() {
  local label="$1" expected="$2" actual="$3"
  TESTS_RUN=$(( TESTS_RUN + 1 ))
  if [[ "${expected}" == "${actual}" ]]; then
    printf '  %s✓%s %s\n' "${C_GREEN}" "${C_RESET}" "${label}"
    return 0
  fi
  TESTS_FAILED=$(( TESTS_FAILED + 1 ))
  printf '  %s✗%s %s\n      expected: %s\n      actual:   %s\n' \
    "${C_RED}" "${C_RESET}" "${label}" "${expected}" "${actual}"
  return 0
}

# -----------------------------------------------------------------------------
# assert_true / assert_false — evaluate a command
# -----------------------------------------------------------------------------
assert_true() {
  local label="$1"; shift
  TESTS_RUN=$(( TESTS_RUN + 1 ))
  if "$@"; then
    printf '  %s✓%s %s\n' "${C_GREEN}" "${C_RESET}" "${label}"
  else
    TESTS_FAILED=$(( TESTS_FAILED + 1 ))
    printf '  %s✗%s %s (expected success)\n' "${C_RED}" "${C_RESET}" "${label}"
  fi
  return 0
}

assert_false() {
  local label="$1"; shift
  TESTS_RUN=$(( TESTS_RUN + 1 ))
  if "$@"; then
    TESTS_FAILED=$(( TESTS_FAILED + 1 ))
    printf '  %s✗%s %s (expected failure)\n' "${C_RED}" "${C_RESET}" "${label}"
  else
    printf '  %s✓%s %s\n' "${C_GREEN}" "${C_RESET}" "${label}"
  fi
  return 0
}

section() { printf '\n%s%s%s\n' "${C_BOLD}" "$1" "${C_RESET}"; }

# =============================================================================
# 1. Syntax
# =============================================================================
test_syntax() {
  section "Syntax (bash -n)"
  local file
  while IFS= read -r file; do
    if bash -n "${file}" 2>/dev/null; then
      assert_true "${file#"${MW_ROOT}/"}" true
    else
      assert_true "${file#"${MW_ROOT}/"}" false
    fi
  done < <(find "${MW_ROOT}" -name '*.sh' -not -path '*/.git/*' | sort)

  if command -v python3 >/dev/null 2>&1; then
    assert_true "lib/wallpaper_gen.py compiles" \
      python3 -m py_compile "${MW_ROOT}/lib/wallpaper_gen.py"
  fi
}

# =============================================================================
# 2. ShellCheck
# =============================================================================
test_shellcheck() {
  section "Static analysis (shellcheck)"
  if ! command -v shellcheck >/dev/null 2>&1; then
    printf '  %s!%s shellcheck not installed, skipping\n' "${C_YELLOW}" "${C_RESET}"
    return 0
  fi
  local file
  while IFS= read -r file; do
    if shellcheck -x "${file}" >/dev/null 2>&1; then
      assert_true "${file#"${MW_ROOT}/"}" true
    else
      TESTS_RUN=$(( TESTS_RUN + 1 ))
      TESTS_FAILED=$(( TESTS_FAILED + 1 ))
      printf '  %s✗%s %s\n' "${C_RED}" "${C_RESET}" "${file#"${MW_ROOT}/"}"
      shellcheck -x "${file}" 2>&1 | head -20 | sed 's/^/      /'
    fi
  done < <(find "${MW_ROOT}" -name '*.sh' -not -path '*/.git/*' | sort)
}

# =============================================================================
# 3. Naming logic
# =============================================================================
test_theme_names() {
  section "Theme name computation"

  COLOR_SCHEME=light THEME_ACCENT=default ROUNDED_CORNERS=false
  assert_equals "light + default accent" "Fluent-Light" "$(theme_variant_name)"

  COLOR_SCHEME=dark THEME_ACCENT=default ROUNDED_CORNERS=false
  assert_equals "dark + default accent" "Fluent-Dark" "$(theme_variant_name)"

  COLOR_SCHEME=dark THEME_ACCENT=purple ROUNDED_CORNERS=false
  assert_equals "dark + purple accent" "Fluent-purple-Dark" "$(theme_variant_name)"

  COLOR_SCHEME=light THEME_ACCENT=default
  assert_equals "icon theme, light" "Win11" "$(icon_variant_name)"

  COLOR_SCHEME=dark THEME_ACCENT=default
  assert_equals "icon theme, dark" "Win11-dark" "$(icon_variant_name)"

  COLOR_SCHEME=dark THEME_ACCENT=teal
  assert_equals "icon theme, teal dark (accent ignored)" "Win11-dark" "$(icon_variant_name)"
  assert_equals "icon installer argument" "default" "$(icon_color_variant)"

  COLOR_SCHEME=light
  assert_equals "cursor, light" "Fluent-cursors" "$(cursor_variant_name)"
  COLOR_SCHEME=dark
  assert_equals "cursor, dark" "Fluent-dark-cursors" "$(cursor_variant_name)"
}

# =============================================================================
# 4. Configuration parsing and validation
# =============================================================================
test_config() {
  section "Configuration"

  config_load ""
  assert_true "default.conf loads" test -n "${PANEL_HEIGHT}"
  assert_equals "default panel height" "48" "${PANEL_HEIGHT}"

  local tmp
  tmp="$(mktemp)"
  cat >"${tmp}" <<'EOF'
# comment line
PANEL_HEIGHT=52
THEME_ACCENT="purple"
COLOR_SCHEME='dark'
EOF
  config_load_file "${tmp}"
  assert_equals "override integer" "52" "${PANEL_HEIGHT}"
  assert_equals "strip double quotes" "purple" "${THEME_ACCENT}"
  assert_equals "strip single quotes" "dark" "${COLOR_SCHEME}"
  rm -f "${tmp}"

  # A malformed file must never execute anything
  tmp="$(mktemp)"
  # shellcheck disable=SC2016  # the literal command substitution is the point
  printf 'PANEL_HEIGHT=$(touch /tmp/mint-win11-should-not-exist)\n' >"${tmp}"
  config_load_file "${tmp}"
  assert_false "config values are not executed" test -f /tmp/mint-win11-should-not-exist
  rm -f "${tmp}"

  config_load ""
}

test_boolean_helpers() {
  section "Boolean and list helpers"
  assert_true  "is_true true"    is_true "true"
  assert_true  "is_true YES"     is_true "YES"
  assert_true  "is_true 1"       is_true "1"
  assert_false "is_true false"   is_true "false"
  assert_false "is_true empty"   is_true ""
  assert_true  "in_list hit"     in_list "teal" "default purple teal"
  assert_false "in_list miss"    in_list "cyan" "default purple teal"
  assert_equals "gvariant array" "['a.desktop', 'b.desktop']" \
    "$(gvariant_string_array "a.desktop, b.desktop")"
}

# =============================================================================
# 5. Panel layout algorithm
# =============================================================================
test_panel_layout() {
  section "Panel layout algorithm"

  local input expected actual
  input="['panel1:left:0:menu@cinnamon.org:0', 'panel1:left:2:grouped-window-list@cinnamon.org:2', 'panel1:right:0:systray@cinnamon.org:3', 'panel1:right:1:calendar@cinnamon.org:13']"
  expected="['panel1:left:0:menu@cinnamon.org:0', 'panel1:center:0:grouped-window-list@cinnamon.org:2', 'panel1:right:0:systray@cinnamon.org:3', 'panel1:right:1:calendar@cinnamon.org:13']"
  actual="$(panel_rebuild_applets "${input}")"
  assert_equals "window list moves to the centre" "${expected}" "${actual}"

  # A second pass must be a no-op (idempotency)
  assert_equals "layout is idempotent" "${actual}" "$(panel_rebuild_applets "${actual}")"

  # A separator beside a lone start button is a visual glitch: it belongs
  # in front of the tray instead.
  input="['panel1:left:0:menu@cinnamon.org:0', 'panel1:left:1:separator@cinnamon.org:1', 'panel1:left:2:grouped-window-list@cinnamon.org:2', 'panel1:right:0:systray@cinnamon.org:3']"
  expected="['panel1:left:0:menu@cinnamon.org:0', 'panel1:center:0:grouped-window-list@cinnamon.org:2', 'panel1:right:0:separator@cinnamon.org:1', 'panel1:right:1:systray@cinnamon.org:3']"
  actual="$(panel_rebuild_applets "${input}")"
  assert_equals "separator moves in front of the tray" "${expected}" "${actual}"
  assert_equals "separator layout is idempotent" "${actual}" "$(panel_rebuild_applets "${actual}")"

  # Applets on other panels must be preserved untouched
  input="['panel1:left:0:menu@cinnamon.org:0', 'panel2:left:0:menu@cinnamon.org:9']"
  actual="$(panel_rebuild_applets "${input}")"
  assert_true "other panels are preserved" \
    grep -q "panel2:left:0:menu@cinnamon.org:9" <<<"${actual}"

  assert_equals "json array helper" '["a.desktop", "b.desktop"]' \
    "$(panel_json_string_array "a.desktop,b.desktop")"
}

# =============================================================================
# 6. Path safety
# =============================================================================
test_path_safety() {
  section "Path safety guard"
  assert_true  "manages our themes"    path_is_managed "${MW_THEMES_DIR}/Fluent-Light"
  assert_true  "manages Win11 icons"   path_is_managed "${MW_ICONS_DIR}/Win11"
  assert_true  "manages Fluent cursors" path_is_managed "${MW_ICONS_DIR}/Fluent-cursors"
  assert_true  "manages our fonts"     path_is_managed "${MW_FONTS_DIR}/segoeui.ttf"
  assert_false "refuses home"          path_is_managed "${HOME}"
  assert_false "refuses documents"     path_is_managed "${HOME}/Documents"
  assert_false "refuses other themes"  path_is_managed "${MW_THEMES_DIR}/Mint-Y"
  assert_false "refuses system paths"  path_is_managed "/usr/share/themes/Adwaita"
}

# =============================================================================
# 7. Repository completeness
# =============================================================================
test_repository() {
  section "Repository completeness"
  local file
  for file in install.sh uninstall.sh README.md CHANGELOG.md LICENSE \
              CONTRIBUTING.md SECURITY.md .gitignore .shellcheckrc \
              config/default.conf config/user.conf.example \
              assets/icons/mint-win11-start.svg lib/wallpaper_gen.py \
              assets/themes/appmenu-light.css assets/themes/appmenu-dark.css
  do
    assert_true "${file} exists" test -f "${MW_ROOT}/${file}"
  done

  for file in install.sh uninstall.sh tests/run-tests.sh; do
    assert_true "${file} is executable" test -x "${MW_ROOT}/${file}"
  done

  # Every module must be double-source safe
  local module
  while IFS= read -r module; do
    assert_true "$(basename "${module}") has a source guard" \
      grep -Eq '^\[\[ -n "\$\{MW_LIB_[A-Z_]+:-\}" \]\] && return 0$' "${module}"
  done < <(find "${MW_ROOT}/lib" -name '*.sh' | sort)
}

# =============================================================================
# 8. Bundled artwork
# =============================================================================
test_assets() {
  section "Bundled artwork"
  # A malformed SVG passes `bash -n` and `file` but silently fails to render,
  # leaving the default menu icon in place. Rasterise it for real.
  local svg
  while IFS= read -r svg; do
    assert_true "$(basename "${svg}") rasterises" icons_svg_renders "${svg}"
    assert_true "$(basename "${svg}") is pure ASCII" \
      bash -c "LC_ALL=C grep -qP '^[\x00-\x7F]*$' '${svg}'"
  done < <(find "${MW_ROOT}/assets/icons" -name '*.svg' | sort)

  # The menu override stylesheets are appended between sentinel comments; a
  # missing sentinel would break the idempotency check in theme_style_mint_menu
  local sheet
  for sheet in appmenu-light.css appmenu-dark.css; do
    assert_true "${sheet} has BEGIN sentinel" \
      grep -q 'mint-win11 appmenu overrides -- BEGIN' "${MW_ROOT}/assets/themes/${sheet}"
    assert_true "${sheet} has END sentinel" \
      grep -q 'mint-win11 appmenu overrides -- END' "${MW_ROOT}/assets/themes/${sheet}"
    assert_true "${sheet} styles the sidebar" \
      grep -q '.appmenu-sidebar' "${MW_ROOT}/assets/themes/${sheet}"
    assert_true "${sheet} is pure ASCII" \
      bash -c "LC_ALL=C grep -qP '^[\x00-\x7F]*$' '${MW_ROOT}/assets/themes/${sheet}'"
  done
}

# =============================================================================
# 9. Pre-installation snapshot pinning
# =============================================================================
test_pristine_backup() {
  section "Pre-installation snapshot"
  # Re-running the installer snapshots an already themed desktop, so the pin
  # must survive later runs or uninstalling would restore the wrong desktop.
  local sandbox
  sandbox="$(mktemp -d)"

  local real_state="${MW_STATE_DIR}" real_root="${MW_BACKUP_ROOT}"
  MW_STATE_DIR="${sandbox}/state"
  MW_BACKUP_ROOT="${sandbox}/backups"
  mkdir -p "${MW_BACKUP_ROOT}/first" "${MW_BACKUP_ROOT}/second"

  backup_mark_pristine "${MW_BACKUP_ROOT}/first"
  assert_equals "first run pins the snapshot" \
    "${MW_BACKUP_ROOT}/first" "$(backup_pristine_path)"

  backup_mark_pristine "${MW_BACKUP_ROOT}/second"
  assert_equals "later runs do not move the pin" \
    "${MW_BACKUP_ROOT}/first" "$(backup_pristine_path)"

  assert_equals "uninstall defaults to the pinned snapshot" \
    "${MW_BACKUP_ROOT}/first" "$(backup_resolve "")"

  # A pin left dangling by a manual deletion must not wedge the uninstaller
  rm -rf "${MW_BACKUP_ROOT}/first"
  assert_false "dangling pin is rejected" backup_pristine_path
  backup_mark_pristine "${MW_BACKUP_ROOT}/second"
  assert_equals "pin recovers after deletion" \
    "${MW_BACKUP_ROOT}/second" "$(backup_pristine_path)"

  backup_clear_pristine
  assert_false "clearing the pin works" backup_pristine_path

  MW_STATE_DIR="${real_state}"
  MW_BACKUP_ROOT="${real_root}"
  rm -rf "${sandbox}"
}

# =============================================================================
# 10. Help output
# =============================================================================
test_cli() {
  section "Command line interface"
  assert_true "install.sh --help"    "${MW_ROOT}/install.sh" --help
  assert_true "uninstall.sh --help"  "${MW_ROOT}/uninstall.sh" --help
  assert_true "install.sh --version" "${MW_ROOT}/install.sh" --version
}

# =============================================================================
main() {
  ui_banner "Test suite"

  test_syntax
  test_shellcheck
  test_theme_names
  test_config
  test_boolean_helpers
  test_panel_layout
  test_path_safety
  test_repository
  test_assets
  test_pristine_backup
  test_cli

  printf '\n'
  ui_rule
  if (( TESTS_FAILED == 0 )); then
    printf '  %s%d/%d checks passed%s\n' "${C_GREEN}" "${TESTS_RUN}" "${TESTS_RUN}" "${C_RESET}"
    ui_rule
    printf '\n'
    return 0
  fi
  printf '  %s%d of %d checks failed%s\n' "${C_RED}" "${TESTS_FAILED}" "${TESTS_RUN}" "${C_RESET}"
  ui_rule
  printf '\n'
  return 1
}

main "$@"
