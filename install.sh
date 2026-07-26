#!/usr/bin/env bash
# =============================================================================
# mint-win11 — install.sh
# =============================================================================
# Turns Linux Mint 22.3 Cinnamon into a Windows 11 style desktop.
#
#   chmod +x install.sh
#   ./install.sh
#
# Safe by design:
#   * refuses to run on anything except Mint 22.3 Cinnamon
#   * backs up every setting it can change, before changing it
#   * rolls back automatically on error or Ctrl+C
#   * installs into your home directory only, never into /usr
#   * is idempotent: running it twice changes nothing the second time
#
# Copyright (C) 2026 mint-win11 contributors — GPL-3.0-or-later
# =============================================================================

set -Eeuo pipefail

MW_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export MW_ROOT

# shellcheck source=lib/ui.sh
source "${MW_ROOT}/lib/ui.sh"
# shellcheck source=lib/logging.sh
source "${MW_ROOT}/lib/logging.sh"
# shellcheck source=lib/common.sh
source "${MW_ROOT}/lib/common.sh"
# shellcheck source=lib/detect.sh
source "${MW_ROOT}/lib/detect.sh"
# shellcheck source=lib/deps.sh
source "${MW_ROOT}/lib/deps.sh"
# shellcheck source=lib/download.sh
source "${MW_ROOT}/lib/download.sh"
# shellcheck source=lib/backup.sh
source "${MW_ROOT}/lib/backup.sh"
# shellcheck source=lib/rollback.sh
source "${MW_ROOT}/lib/rollback.sh"
# shellcheck source=lib/theme.sh
source "${MW_ROOT}/lib/theme.sh"
# shellcheck source=lib/icons.sh
source "${MW_ROOT}/lib/icons.sh"
# shellcheck source=lib/cursor.sh
source "${MW_ROOT}/lib/cursor.sh"
# shellcheck source=lib/fonts.sh
source "${MW_ROOT}/lib/fonts.sh"
# shellcheck source=lib/wallpaper.sh
source "${MW_ROOT}/lib/wallpaper.sh"
# shellcheck source=lib/cinnamon.sh
source "${MW_ROOT}/lib/cinnamon.sh"
# shellcheck source=lib/panel.sh
source "${MW_ROOT}/lib/panel.sh"
# shellcheck source=lib/nemo.sh
source "${MW_ROOT}/lib/nemo.sh"
# shellcheck source=lib/verify.sh
source "${MW_ROOT}/lib/verify.sh"

# Feature switches driven by command line flags
MW_DO_FONTS=1
MW_DO_WALLPAPER=1
MW_DO_PANEL=1
MW_DO_NEMO=1
MW_VERIFY_ONLY=0
MW_CONFIG_OVERRIDE=""

# -----------------------------------------------------------------------------
# usage — command line help
# -----------------------------------------------------------------------------
usage() {
  cat <<EOF
${MW_NAME} ${MW_VERSION} — Windows 11 transformation pack for Linux Mint 22.3 Cinnamon

Usage: ./install.sh [options]

Appearance
  --light | --dark          Force the color scheme
  --accent NAME             default|purple|pink|red|orange|yellow|green|teal|grey
  --no-round                Do not build the rounded corner variant
  --solid                   Opaque panel and menus instead of transparency
  --blur                    Build the blur friendly variant

Layout
  --panel-height PX         Taskbar height (20-128, default 48)
  --panel-position POS      top|bottom|left|right
  --no-center               Keep the window list left aligned

Components
  --no-fonts                Skip font import and font settings
  --no-wallpaper            Leave the current desktop background alone
  --no-panel                Do not touch the panel or applets
  --no-nemo                 Do not touch Nemo settings

Behavior
  -c, --config FILE         Load an additional configuration file
  -n, --dry-run             Show what would happen, change nothing
  -y, --yes                 Assume yes for every prompt
  -f, --force               Reinstall and re-apply even if already installed
      --verify-only         Only run the verification checks
      --debug               Verbose logging
      --no-color            Disable colored output
  -h, --help                Show this help
  -V, --version             Show the version

Examples
  ./install.sh
  ./install.sh --dark --accent purple
  ./install.sh --dry-run --debug
  ./install.sh --panel-height 52 --no-fonts
EOF
}

# -----------------------------------------------------------------------------
# parse_args — read the command line into configuration overrides
# Overrides are applied after the config files, so flags always win.
# -----------------------------------------------------------------------------
parse_args() {
  MW_CLI_ARGS="$*"
  local -a overrides=()

  while (( $# > 0 )); do
    case "$1" in
      --light)           overrides+=("COLOR_SCHEME=light") ;;
      --dark)            overrides+=("COLOR_SCHEME=dark") ;;
      --accent)          [[ -n "${2:-}" ]] || die "--accent needs a value"
                         overrides+=("THEME_ACCENT=$2"); shift ;;
      --no-round)        overrides+=("ROUNDED_CORNERS=false") ;;
      --solid)           overrides+=("TRANSPARENCY=false") ;;
      --blur)            overrides+=("BLUR=true") ;;
      --panel-height)    [[ -n "${2:-}" ]] || die "--panel-height needs a value"
                         overrides+=("PANEL_HEIGHT=$2"); shift ;;
      --panel-position)  [[ -n "${2:-}" ]] || die "--panel-position needs a value"
                         overrides+=("PANEL_POSITION=$2"); shift ;;
      --no-center)       overrides+=("CENTER_TASKBAR=false") ;;
      --no-fonts)        MW_DO_FONTS=0 ;;
      --no-wallpaper)    MW_DO_WALLPAPER=0 ;;
      --no-panel)        MW_DO_PANEL=0 ;;
      --no-nemo)         MW_DO_NEMO=0 ;;
      -c|--config)       [[ -n "${2:-}" ]] || die "--config needs a file"
                         MW_CONFIG_OVERRIDE="$2"; shift ;;
      -n|--dry-run)      MW_DRY_RUN=1 ;;
      -y|--yes)          MW_ASSUME_YES=1 ;;
      -f|--force)        overrides+=("FORCE_REAPPLY=true") ;;
      --verify-only)     MW_VERIFY_ONLY=1 ;;
      --debug)           MW_LOG_LEVEL=debug ;;
      --no-color)        MW_NO_COLOR=1; ui_init ;;
      -h|--help)         usage; exit 0 ;;
      -V|--version)      printf '%s %s\n' "${MW_NAME}" "${MW_VERSION}"; exit 0 ;;
      *)                 printf 'Unknown option: %s\n\n' "$1" >&2; usage; exit 2 ;;
    esac
    shift
  done

  MW_CLI_OVERRIDES=("${overrides[@]:-}")
}

# -----------------------------------------------------------------------------
# apply_cli_overrides — apply flag values on top of the configuration files
# -----------------------------------------------------------------------------
apply_cli_overrides() {
  local item key value
  for item in "${MW_CLI_OVERRIDES[@]:-}"; do
    [[ -z "${item}" ]] && continue
    key="${item%%=*}"
    value="${item#*=}"
    printf -v "${key}" '%s' "${value}"
    log_debug "cli override ${key}=${value}"
  done
}

# -----------------------------------------------------------------------------
# show_plan — tell the user exactly what is about to happen
# -----------------------------------------------------------------------------
show_plan() {
  local tweaks
  tweaks="$(theme_tweak_args | tr '\n' ' ')"
  ui_summary "Installation plan" \
    "Theme|$(theme_variant_name)${tweaks:+  (${tweaks% })}" \
    "Icons|$(icon_variant_name)" \
    "Cursor|$(cursor_variant_name)" \
    "Taskbar|${PANEL_POSITION,,}, ${PANEL_HEIGHT}px$(is_true "${CENTER_TASKBAR}" && printf ', centered')" \
    "Wallpaper|$( (( MW_DO_WALLPAPER )) && printf '%s' "${WALLPAPER_SOURCE}" || printf 'skipped')" \
    "Fonts|$( (( MW_DO_FONTS )) && printf '%s' "${INSTALL_FONTS}" || printf 'skipped')" \
    "Nemo|$( (( MW_DO_NEMO )) && printf '%s' "${NEMO_DEFAULT_VIEW}" || printf 'skipped')" \
    "Backups|${MW_BACKUP_ROOT}" \
    "Log|${MW_LOG_FILE}"

  if is_dry_run; then
    ui_note "Dry run: nothing on your system will be modified."
  fi
}

# -----------------------------------------------------------------------------
# stage_install_artifacts — download and install theme, icons and cursors
# -----------------------------------------------------------------------------
stage_install_artifacts() {
  theme_install || die "Theme installation failed"
  tx_push "remove installed themes" "theme_remove_files"

  icons_install || die "Icon installation failed"
  tx_push "remove installed icons" "icons_remove_files"

  cursor_install || die "Cursor installation failed"
  tx_push "remove installed cursors" "cursor_remove_files"
}

# -----------------------------------------------------------------------------
# stage_apply_look — apply everything to the live session
# -----------------------------------------------------------------------------
stage_apply_look() {
  theme_apply
  icons_apply
  cursor_apply
  (( MW_DO_WALLPAPER )) && wallpaper_apply
  (( MW_DO_FONTS )) && fonts_apply
  cinnamon_apply
  (( MW_DO_PANEL )) && panel_apply
  (( MW_DO_NEMO )) && nemo_apply
  cinnamon_reload_theme
  return 0
}

# -----------------------------------------------------------------------------
# print_result — closing summary
# -----------------------------------------------------------------------------
print_result() {
  local theme icons cursor
  theme="$(theme_name)"
  icons="$(icon_variant_name)"
  cursor="$(cursor_variant_name)"

  ui_summary "Your desktop is ready" \
    "Theme|${theme}" \
    "Icons|${icons}" \
    "Cursor|${cursor}" \
    "Taskbar|${PANEL_POSITION,,}, ${PANEL_HEIGHT}px" \
    "Wallpapers|${MW_WALLPAPER_ORIGIN}" \
    "Backup|$(backup_current_path)" \
    "Log|${MW_LOG_FILE}" \
    "Result|$(log_counts)"

  ui_print_next_steps

  printf '  %sIf anything looks stale, reload Cinnamon:%s Alt+F2, type %sr%s, press Enter\n' \
    "${C_DIM}" "${C_RESET}" "${C_BOLD}" "${C_RESET}" >&2
  printf '  %sFull rollback at any time:%s ./uninstall.sh\n\n' "${C_DIM}" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# main
# -----------------------------------------------------------------------------
main() {
  ui_init
  parse_args "$@"

  ensure_dirs
  logging_init "${MW_LOG_DIR}" "install"
  link_runtime_dirs

  ui_banner "Windows 11 transformation pack ${MW_VERSION}"

  config_load "${MW_CONFIG_OVERRIDE}"
  apply_cli_overrides

  ui_set_total_steps 9

  # --- 1. environment -------------------------------------------------------
  ui_step "Checking the system"
  detect_require_supported
  detect_summary
  deps_check_required
  deps_report_optional
  config_validate

  # --- verification only ----------------------------------------------------
  if (( MW_VERIFY_ONLY )); then
    ui_step "Verifying the current installation"
    if verify_postflight; then
      log_success "Everything is in place"
      exit 0
    fi
    exit 1
  fi

  # --- 2. preflight ---------------------------------------------------------
  ui_step "Running preflight checks"
  verify_preflight
  show_plan

  if ! is_dry_run && ! ui_confirm "Continue with the installation?" "y"; then
    log_info "Cancelled at the user's request. Nothing was changed."
    exit 0
  fi

  # From here on every failure must roll back
  install_traps
  tx_begin

  # --- 3. network -----------------------------------------------------------
  ui_step "Verifying network access to the upstream projects"
  net_require
  url_verify "${MW_FLUENT_GTK_REPO}"  || die "Fluent GTK theme repository is unreachable"
  url_verify "${MW_FLUENT_ICON_REPO}" || die "Fluent icon/cursor repository is unreachable"
  url_verify "${MW_WIN11_ICON_REPO}"  || die "Win11-icon-theme repository is unreachable"
  log_success "Upstream repositories verified"

  # --- 4. backup ------------------------------------------------------------
  ui_step "Backing up your current configuration"
  backup_create

  # --- 5. themes ------------------------------------------------------------
  ui_step "Installing theme, icons and cursors"
  stage_install_artifacts

  # --- 6. wallpapers --------------------------------------------------------
  ui_step "Preparing wallpapers"
  if (( MW_DO_WALLPAPER )); then
    wallpaper_install
    tx_push "remove installed wallpapers" "wallpaper_remove_files"
  else
    log_info "Skipped (--no-wallpaper)"
  fi

  # --- 7. fonts -------------------------------------------------------------
  ui_step "Setting up fonts"
  if (( MW_DO_FONTS )); then
    fonts_install
    tx_push "remove imported fonts" "fonts_remove_files"
  else
    log_info "Skipped (--no-fonts)"
  fi

  # --- 8. apply -------------------------------------------------------------
  ui_step "Applying the Windows 11 look"
  stage_apply_look

  # --- 9. verify ------------------------------------------------------------
  ui_step "Verifying the result"
  if is_dry_run; then
    log_info "Dry run finished — nothing was installed, so there is nothing to verify"
    log_success "All ${MW_UI_STEP_TOTAL} stages completed without errors"
    exit 0
  fi
  if ! verify_postflight; then
    die "Verification failed after installation"
  fi

  state_write
  tx_commit
  # The desktop is converted; the EXIT trap only cleans temporary files now
  trap 'cleanup_temp' EXIT

  print_result
}

main "$@"
