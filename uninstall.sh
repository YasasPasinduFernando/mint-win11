#!/usr/bin/env bash
# =============================================================================
# mint-win11 — uninstall.sh
# =============================================================================
# Restores the desktop exactly as it was before the pack was installed and
# removes only the files this project created.
#
#   ./uninstall.sh                     restore the desktop you had before installing
#   ./uninstall.sh --list-backups      show every stored snapshot
#   ./uninstall.sh --backup TIMESTAMP  restore a specific snapshot
#   ./uninstall.sh --component nemo    restore one component only
#   ./uninstall.sh --keep-files        restore settings but keep the themes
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

MW_KEEP_FILES=0
MW_PURGE=0
MW_COMPONENT=""
MW_BACKUP_CHOICE=""
MW_LIST_ONLY=0

# -----------------------------------------------------------------------------
# usage — command line help
# -----------------------------------------------------------------------------
usage() {
  cat <<EOF
${MW_NAME} ${MW_VERSION} — uninstaller

Usage: ./uninstall.sh [options]

  -l, --list-backups        List available backup snapshots and exit
  -b, --backup TIMESTAMP    Restore a specific snapshot (see --list-backups).
                            Without it the pre-installation snapshot is used.
      --component NAME      Restore one component only:
                            ${MW_BACKUP_COMPONENTS[*]}
      --keep-files          Restore settings but keep the downloaded themes
      --purge               Also delete backups, logs and the download cache
  -n, --dry-run             Show what would happen, change nothing
  -y, --yes                 Assume yes for every prompt
      --debug               Verbose logging
      --no-color            Disable colored output
  -h, --help                Show this help
  -V, --version             Show the version
EOF
}

# -----------------------------------------------------------------------------
# parse_args
# -----------------------------------------------------------------------------
parse_args() {
  MW_CLI_ARGS="$*"
  while (( $# > 0 )); do
    case "$1" in
      -l|--list-backups) MW_LIST_ONLY=1 ;;
      -b|--backup)       [[ -n "${2:-}" ]] || die "--backup needs a timestamp"
                         MW_BACKUP_CHOICE="$2"; shift ;;
      --component)       [[ -n "${2:-}" ]] || die "--component needs a name"
                         MW_COMPONENT="$2"; shift ;;
      --keep-files)      MW_KEEP_FILES=1 ;;
      --purge)           MW_PURGE=1 ;;
      -n|--dry-run)      MW_DRY_RUN=1 ;;
      -y|--yes)          MW_ASSUME_YES=1 ;;
      --debug)           MW_LOG_LEVEL=debug ;;
      --no-color)        MW_NO_COLOR=1; ui_init ;;
      -h|--help)         usage; exit 0 ;;
      -V|--version)      printf '%s %s\n' "${MW_NAME}" "${MW_VERSION}"; exit 0 ;;
      *)                 printf 'Unknown option: %s\n\n' "$1" >&2; usage; exit 2 ;;
    esac
    shift
  done
}

# -----------------------------------------------------------------------------
# list_backups — human readable snapshot list
# -----------------------------------------------------------------------------
list_backups() {
  local -a stamps=()
  mapfile -t stamps < <(backup_list)

  if (( ${#stamps[@]} == 0 )); then
    log_info "No backups found in ${MW_BACKUP_ROOT}"
    return 0
  fi

  local pristine
  pristine="$(backup_pristine_path 2>/dev/null || true)"
  pristine="${pristine##*/}"

  printf '\n%sAvailable backups%s\n' "${C_BOLD}" "${C_RESET}" >&2
  ui_rule
  local stamp info created tag
  for stamp in "${stamps[@]}"; do
    info="${MW_BACKUP_ROOT}/${stamp}/meta/info.txt"
    created="$(grep -m1 '^created_at=' "${info}" 2>/dev/null | cut -d= -f2- || echo unknown)"
    tag=""
    [[ "${stamp}" == "${pristine}" ]] && tag="  ${C_GREEN}<- your desktop before installing (default)${C_RESET}"
    printf '  %s%-18s%s %s%s\n' "${C_ACCENT}" "${stamp}" "${C_RESET}" "${created}" "${tag}" >&2
  done
  ui_rule
  printf '\n' >&2
}

# -----------------------------------------------------------------------------
# remove_manifest_paths — delete recorded artefacts, newest entries first
# -----------------------------------------------------------------------------
remove_manifest_paths() {
  local -a paths=()
  mapfile -t paths < <(manifest_read)

  if (( ${#paths[@]} == 0 )); then
    log_debug "manifest is empty; falling back to module cleanup"
  fi

  local total=$(( ${#paths[@]} + 5 ))
  local done_count=0 path

  for path in "${paths[@]}"; do
    [[ -e "${path}" || -L "${path}" ]] && safe_rm "${path}"
    done_count=$(( done_count + 1 ))
    ui_progress "${done_count}" "${total}" "removing files"
  done

  # Module level cleanup catches anything installed outside the manifest
  theme_remove_files;     done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "themes"
  icons_remove_files;     done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "icons"
  cursor_remove_files;    done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "cursors"
  wallpaper_remove_files; done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "wallpapers"
  fonts_remove_files;     done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "fonts"

  is_dry_run || rm -f "${MW_MANIFEST}"
  log_success "Removed the files installed by ${MW_NAME}"
}

# -----------------------------------------------------------------------------
# purge_runtime_data — optional removal of backups, logs and cache
# -----------------------------------------------------------------------------
purge_runtime_data() {
  (( MW_PURGE )) || return 0

  if ! ui_confirm "Delete all backups, logs and cached downloads?" "n"; then
    log_info "Keeping backups, logs and cache"
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would purge ${MW_DATA_DIR} and ${MW_CACHE_DIR}"; return 0; }

  download_cache_clear
  rm -rf "${MW_BACKUP_ROOT}"
  rm -rf "${MW_STATE_DIR}"
  rm -rf "${MW_LOG_DIR}"
  rm -f "${MW_ROOT}/logs/latest" "${MW_ROOT}/backup/latest" 2>/dev/null || true
  log_success "Runtime data purged"
}

# -----------------------------------------------------------------------------
# main
# -----------------------------------------------------------------------------
main() {
  ui_init
  parse_args "$@"

  ensure_dirs
  logging_init "${MW_LOG_DIR}" "uninstall"
  config_load ""

  ui_banner "Uninstaller ${MW_VERSION}"

  if (( MW_LIST_ONLY )); then
    list_backups
    exit 0
  fi

  detect_environment

  if is_installed; then
    log_info "Removing an existing ${MW_NAME} installation"
  else
    log_info "No install state file found — restoring settings from backup if available"
  fi

  local session
  if ! session="$(backup_resolve "${MW_BACKUP_CHOICE}")" || [[ -z "${session}" ]]; then
    if [[ -n "${MW_BACKUP_CHOICE}" ]]; then
      die "Backup '${MW_BACKUP_CHOICE}' not found. Try ./uninstall.sh --list-backups"
    fi
    log_warn "No backup found — settings will be reset to the Mint defaults instead"
    session=""
  fi

  # Restoring a single component is a surgical operation, not an uninstall
  if [[ -n "${MW_COMPONENT}" ]]; then
    [[ -n "${session}" ]] || die "Component restore needs a backup"
    in_list "${MW_COMPONENT}" "${MW_BACKUP_COMPONENTS[*]}" || \
      die "Unknown component '${MW_COMPONENT}' (available: ${MW_BACKUP_COMPONENTS[*]})"

    ui_set_total_steps 1
    ui_step "Restoring component: ${MW_COMPONENT}"
    backup_restore "${session}" "${MW_COMPONENT}"
    log_success "Component '${MW_COMPONENT}' restored from $(basename "${session}")"
    exit 0
  fi

  ui_set_total_steps 4

  ui_step "Reviewing what will be undone"
  ui_summary "Uninstall plan" \
    "Backup|${session:-none (defaults will be used)}" \
    "Files|$( (( MW_KEEP_FILES )) && printf 'kept' || printf 'removed')" \
    "Purge data|$( (( MW_PURGE )) && printf 'yes' || printf 'no')" \
    "Log|${MW_LOG_FILE}"

  if ! is_dry_run && ! ui_confirm "Restore your previous desktop?" "y"; then
    log_info "Cancelled. Nothing was changed."
    exit 0
  fi

  ui_step "Restoring your settings"
  if [[ -n "${session}" ]]; then
    backup_restore "${session}"
  else
    restore_defaults
  fi

  ui_step "Removing installed files"
  if (( MW_KEEP_FILES )); then
    log_info "Keeping theme files (--keep-files)"
  else
    remove_manifest_paths
  fi

  ui_step "Verifying the rollback"
  if (( MW_KEEP_FILES )); then
    log_info "Skipping file checks because files were kept"
  elif verify_removed; then
    log_success "Rollback verified"
  else
    log_warn "Some checks did not pass; see ${MW_LOG_FILE}"
  fi

  purge_runtime_data
  is_dry_run || rm -f "${MW_STATE_FILE}"
  # The desktop is back to its original state, so the next install starts a
  # fresh pin rather than treating today's snapshot as pristine forever.
  (( MW_KEEP_FILES )) || backup_clear_pristine

  ui_summary "Uninstall complete" \
    "Restored from|${session:-Mint defaults}" \
    "Log|${MW_LOG_FILE}" \
    "Result|$(log_counts)"

  printf '  %sIf the panel looks odd, reload Cinnamon:%s Alt+F2, type %sr%s, press Enter\n\n' \
    "${C_DIM}" "${C_RESET}" "${C_BOLD}" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# restore_defaults — last resort when no backup exists
# Resets only the keys this project is able to change.
# -----------------------------------------------------------------------------
restore_defaults() {
  log_warn "Resetting the affected keys to their Mint defaults"

  local component pair schema key
  for component in "${MW_BACKUP_COMPONENTS[@]}"; do
    while IFS= read -r pair; do
      [[ -z "${pair}" ]] && continue
      schema="${pair%% *}"
      key="${pair#* }"
      gkey_exists "${schema}" "${key}" || continue
      is_dry_run && continue
      gsettings reset "${schema}" "${key}" 2>/dev/null || true
    done < <(backup_component_keys "${component}")
  done

  log_success "Settings reset to the Mint defaults"
}

main "$@"
