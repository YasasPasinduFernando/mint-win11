#!/usr/bin/env bash
# =============================================================================
# lib/common.sh — paths, configuration, gsettings helpers, manifest
# =============================================================================
# Every other module builds on this one. It owns:
#   * canonical filesystem locations
#   * safe configuration loading and validation
#   * dry-run aware gsettings and filesystem primitives
#   * the install manifest used by the uninstaller
# =============================================================================

[[ -n "${MW_LIB_COMMON:-}" ]] && return 0
MW_LIB_COMMON=1

# -----------------------------------------------------------------------------
# Project identity
# -----------------------------------------------------------------------------
MW_NAME="mint-win11"
MW_VERSION="1.0.0"

# -----------------------------------------------------------------------------
# Repository layout (MW_ROOT is exported by install.sh / uninstall.sh)
# -----------------------------------------------------------------------------
MW_ROOT="${MW_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
MW_LIB_DIR="${MW_ROOT}/lib"
MW_CONFIG_DIR="${MW_ROOT}/config"
MW_ASSETS_DIR="${MW_ROOT}/assets"

# -----------------------------------------------------------------------------
# Runtime layout (XDG). Nothing is ever written inside the git tree.
# -----------------------------------------------------------------------------
MW_DATA_DIR="${XDG_DATA_HOME:-${HOME}/.local/share}/${MW_NAME}"
MW_CACHE_DIR="${XDG_CACHE_HOME:-${HOME}/.cache}/${MW_NAME}"
MW_BACKUP_ROOT="${MW_DATA_DIR}/backups"
MW_LOG_DIR="${MW_DATA_DIR}/logs"
MW_STATE_DIR="${MW_DATA_DIR}/state"
MW_MANIFEST="${MW_STATE_DIR}/manifest.list"
MW_STATE_FILE="${MW_STATE_DIR}/install.state"
MW_ACTIVE_BACKUP_FILE="${MW_STATE_DIR}/active-backup"

# -----------------------------------------------------------------------------
# Destinations for installed artefacts (all user-local, no root required)
# -----------------------------------------------------------------------------
MW_THEMES_DIR="${HOME}/.themes"
MW_ICONS_DIR="${HOME}/.local/share/icons"
MW_FONTS_DIR="${HOME}/.local/share/fonts/${MW_NAME}"
MW_WALLPAPER_DIR="${HOME}/.local/share/backgrounds/${MW_NAME}"
MW_HICOLOR_APPS="${HOME}/.local/share/icons/hicolor/scalable/apps"
MW_START_ICON_NAME="${MW_START_ICON_NAME:-mint-win11-start}"
MW_GTK4_DIR="${HOME}/.config/gtk-4.0"

# -----------------------------------------------------------------------------
# Verified upstream sources (checked at runtime before every download)
# -----------------------------------------------------------------------------
MW_FLUENT_GTK_REPO="https://github.com/vinceliuice/Fluent-gtk-theme"
MW_FLUENT_ICON_REPO="https://github.com/vinceliuice/Fluent-icon-theme"
MW_FLUENT_GTK_API="https://api.github.com/repos/vinceliuice/Fluent-gtk-theme/releases/latest"
MW_FLUENT_ICON_API="https://api.github.com/repos/vinceliuice/Fluent-icon-theme/releases/latest"
# Application icons: Win11-icon-theme (Windows 11 artwork). Fluent icons remain
# the source for cursors only. This repo has no GitHub Releases; we fetch main.
MW_WIN11_ICON_REPO="https://github.com/yeyushengfan258/Win11-icon-theme"
MW_WIN11_ICON_API="https://api.github.com/repos/yeyushengfan258/Win11-icon-theme/releases/latest"
MW_WIN11_ICON_BRANCH_ZIP="${MW_WIN11_ICON_REPO}/archive/refs/heads/main.zip"

# -----------------------------------------------------------------------------
# Runtime flags (set from the command line)
# -----------------------------------------------------------------------------
MW_DRY_RUN=0
MW_ASSUME_YES=0
MW_CLI_ARGS=""

# Allowed values used by validation
MW_VALID_ACCENTS="default purple pink red orange yellow green teal grey"
MW_VALID_SCHEMES="light dark"
MW_VALID_POSITIONS="top bottom left right"
MW_VALID_NEMO_VIEWS="compact-view list-view icon-view"
MW_VALID_WALLPAPER_SOURCES="auto windows-partition download generate none"
MW_VALID_FONT_POLICIES="auto never force"
MW_VALID_ALTTAB="icons icons+preview icons+thumbnails preview thumbnails coverflow timeline"
MW_VALID_WALLPAPER_MODES="zoom scaled stretched centered wallpaper spanned"

# =============================================================================
# Small utilities
# =============================================================================

# -----------------------------------------------------------------------------
# has_cmd — true when a command exists in PATH
# -----------------------------------------------------------------------------
has_cmd() { command -v "$1" >/dev/null 2>&1; }

# -----------------------------------------------------------------------------
# is_true — interpret a configuration flag as boolean
# -----------------------------------------------------------------------------
is_true() {
  case "${1,,}" in
    1|true|yes|on|y|enabled) return 0 ;;
    *) return 1 ;;
  esac
}

# -----------------------------------------------------------------------------
# is_dry_run — true when no changes must be made
# -----------------------------------------------------------------------------
is_dry_run() { [[ "${MW_DRY_RUN}" -eq 1 ]]; }

# -----------------------------------------------------------------------------
# in_list — true when $1 appears in the whitespace separated list $2
# -----------------------------------------------------------------------------
in_list() {
  local needle="$1" haystack="$2" item
  for item in ${haystack}; do
    [[ "${item}" == "${needle}" ]] && return 0
  done
  return 1
}

# -----------------------------------------------------------------------------
# die — log a fatal error and abort with status 1
# -----------------------------------------------------------------------------
die() {
  log_error "$*"
  exit 1
}

# -----------------------------------------------------------------------------
# ensure_dirs — create every runtime directory
# -----------------------------------------------------------------------------
ensure_dirs() {
  mkdir -p \
    "${MW_DATA_DIR}" "${MW_CACHE_DIR}" "${MW_BACKUP_ROOT}" \
    "${MW_LOG_DIR}" "${MW_STATE_DIR}" \
    "${MW_THEMES_DIR}" "${MW_ICONS_DIR}"
}

# -----------------------------------------------------------------------------
# link_runtime_dirs — expose runtime data through the repository tree
# Creates logs/latest and backup/latest symlinks for convenience. Both are
# git-ignored; the real data always lives under ~/.local/share/mint-win11.
# -----------------------------------------------------------------------------
link_runtime_dirs() {
  is_dry_run && return 0
  if [[ -d "${MW_ROOT}/logs" ]]; then
    ln -sfn "${MW_LOG_DIR}" "${MW_ROOT}/logs/latest" 2>/dev/null || true
  fi
  if [[ -d "${MW_ROOT}/backup" ]]; then
    ln -sfn "${MW_BACKUP_ROOT}" "${MW_ROOT}/backup/latest" 2>/dev/null || true
  fi
  return 0
}

# -----------------------------------------------------------------------------
# retry — run a command with exponential backoff
# Arguments: $1 attempts, $2 initial delay seconds, $3.. command
# -----------------------------------------------------------------------------
retry() {
  local attempts="$1" delay="$2"; shift 2
  local attempt=1 rc=0
  while true; do
    rc=0
    "$@" && return 0 || rc=$?
    if (( attempt >= attempts )); then
      log_debug "retry: giving up after ${attempt} attempt(s): $*"
      return "${rc}"
    fi
    log_warn "Attempt ${attempt}/${attempts} failed, retrying in ${delay}s"
    sleep "${delay}"
    attempt=$(( attempt + 1 ))
    delay=$(( delay * 2 ))
  done
}

# =============================================================================
# Configuration
# =============================================================================

# -----------------------------------------------------------------------------
# config_load_file — parse a KEY=value file without evaluating shell code
# Arguments: $1 path
# -----------------------------------------------------------------------------
config_load_file() {
  local file="$1"
  [[ -f "${file}" ]] || return 0

  local line key value lineno=0
  while IFS= read -r line || [[ -n "${line}" ]]; do
    lineno=$(( lineno + 1 ))
    line="${line%$'\r'}"
    [[ -z "${line}" || "${line}" =~ ^[[:space:]]*# ]] && continue
    if [[ ! "${line}" =~ ^[[:space:]]*([A-Za-z_][A-Za-z0-9_]*)[[:space:]]*=(.*)$ ]]; then
      log_warn "Ignoring malformed line ${lineno} in ${file##*/}: ${line}"
      continue
    fi
    key="${BASH_REMATCH[1]}"
    value="${BASH_REMATCH[2]}"
    # Trim surrounding whitespace then matching quotes
    value="${value#"${value%%[![:space:]]*}"}"
    value="${value%"${value##*[![:space:]]}"}"
    if [[ "${value}" =~ ^\"(.*)\"$ || "${value}" =~ ^\'(.*)\'$ ]]; then
      value="${BASH_REMATCH[1]}"
    fi
    printf -v "${key}" '%s' "${value}"
  done <"${file}"

  log_debug "Loaded configuration file: ${file}"
}

# -----------------------------------------------------------------------------
# config_load — defaults, then user overrides, then a custom file
# Arguments: $1 optional extra config file
# -----------------------------------------------------------------------------
config_load() {
  local extra="${1:-}"
  local defaults="${MW_CONFIG_DIR}/default.conf"

  [[ -f "${defaults}" ]] || die "Missing ${defaults} — the repository is incomplete"
  config_load_file "${defaults}"
  config_load_file "${MW_CONFIG_DIR}/user.conf"
  [[ -n "${extra}" ]] && {
    [[ -f "${extra}" ]] || die "Config file not found: ${extra}"
    config_load_file "${extra}"
  }
  return 0
}

# -----------------------------------------------------------------------------
# config_validate — reject invalid values before touching the system
# -----------------------------------------------------------------------------
config_validate() {
  local errors=0

  _cfg_check_enum() {
    local name="$1" value="$2" allowed="$3"
    if ! in_list "${value}" "${allowed}"; then
      log_error "Invalid ${name}='${value}' (allowed: ${allowed})"
      errors=$(( errors + 1 ))
    fi
  }

  _cfg_check_int() {
    local name="$1" value="$2" min="$3" max="$4"
    if [[ ! "${value}" =~ ^[0-9]+$ ]] || (( value < min || value > max )); then
      log_error "Invalid ${name}='${value}' (expected integer ${min}..${max})"
      errors=$(( errors + 1 ))
    fi
  }

  _cfg_check_enum "COLOR_SCHEME"      "${COLOR_SCHEME,,}"     "${MW_VALID_SCHEMES}"
  _cfg_check_enum "THEME_ACCENT"      "${THEME_ACCENT,,}"     "${MW_VALID_ACCENTS}"
  _cfg_check_enum "PANEL_POSITION"    "${PANEL_POSITION,,}"   "${MW_VALID_POSITIONS}"
  _cfg_check_enum "NEMO_DEFAULT_VIEW" "${NEMO_DEFAULT_VIEW}"  "${MW_VALID_NEMO_VIEWS}"
  _cfg_check_enum "WALLPAPER_SOURCE"  "${WALLPAPER_SOURCE}"   "${MW_VALID_WALLPAPER_SOURCES}"
  _cfg_check_enum "WALLPAPER_MODE"    "${WALLPAPER_MODE}"     "${MW_VALID_WALLPAPER_MODES}"
  _cfg_check_enum "INSTALL_FONTS"     "${INSTALL_FONTS,,}"    "${MW_VALID_FONT_POLICIES}"
  _cfg_check_enum "ALTTAB_STYLE"      "${ALTTAB_STYLE}"       "${MW_VALID_ALTTAB}"

  _cfg_check_int "PANEL_HEIGHT"             "${PANEL_HEIGHT}"             20 128
  _cfg_check_int "NUMBER_WORKSPACES"        "${NUMBER_WORKSPACES}"        1  36
  _cfg_check_int "WINDOW_EFFECT_SPEED"      "${WINDOW_EFFECT_SPEED}"      0  2
  _cfg_check_int "WALLPAPER_DOWNLOAD_COUNT" "${WALLPAPER_DOWNLOAD_COUNT}" 0  20
  _cfg_check_int "DOWNLOAD_RETRIES"         "${DOWNLOAD_RETRIES}"         1  10
  _cfg_check_int "DOWNLOAD_TIMEOUT"         "${DOWNLOAD_TIMEOUT}"         10 900
  _cfg_check_int "CONNECT_TIMEOUT"          "${CONNECT_TIMEOUT}"          1  120
  _cfg_check_int "MAX_BACKUPS"              "${MAX_BACKUPS}"              0  100
  _cfg_check_int "WALLPAPER_MIN_WIDTH"      "${WALLPAPER_MIN_WIDTH}"      640 7680
  _cfg_check_int "WALLPAPER_MIN_HEIGHT"     "${WALLPAPER_MIN_HEIGHT}"     480 4320

  unset -f _cfg_check_enum _cfg_check_int

  (( errors == 0 )) || die "${errors} configuration error(s); nothing was changed"
  log_success "Configuration validated"
}

# -----------------------------------------------------------------------------
# theme_variant_name — Fluent GTK/Cinnamon theme directory name
# Mirrors upstream naming: Fluent[-round][-accent][-Light|-Dark]
# -----------------------------------------------------------------------------
theme_variant_name() {
  local round='' accent='' color=''
  is_true "${ROUNDED_CORNERS}" && has_cmd sassc && round='-round'
  [[ "${THEME_ACCENT,,}" != "default" ]] && accent="-${THEME_ACCENT,,}"
  case "${COLOR_SCHEME,,}" in
    dark) color='-Dark' ;;
    *)    color='-Light' ;;
  esac
  printf 'Fluent%s%s%s' "${round}" "${accent}" "${color}"
}

# -----------------------------------------------------------------------------
# icon_variant_name — Win11-icon-theme directory name
# Upstream naming: Win11[-dark]. Folder colour accents are ignored so the
# desktop always gets the default yellow Windows 11 folders.
# -----------------------------------------------------------------------------
icon_variant_name() {
  if [[ "${COLOR_SCHEME,,}" == "dark" ]]; then
    printf 'Win11-dark'
  else
    printf 'Win11'
  fi
}

# -----------------------------------------------------------------------------
# icon_color_variant — reserved; Win11-icon-theme uses its own -t flags
# Kept so existing call sites and tests remain stable.
# -----------------------------------------------------------------------------
icon_color_variant() {
  printf 'default'
}

# -----------------------------------------------------------------------------
# cursor_variant_name — Fluent cursor theme name
# -----------------------------------------------------------------------------
cursor_variant_name() {
  if [[ "${COLOR_SCHEME,,}" == "dark" ]]; then
    printf 'Fluent-dark-cursors'
  else
    printf 'Fluent-cursors'
  fi
}

# =============================================================================
# gsettings helpers (dry-run aware)
# =============================================================================

# -----------------------------------------------------------------------------
# gget — read a key, printing nothing when the schema/key is absent
# Arguments: $1 schema, $2 key
# -----------------------------------------------------------------------------
gget() {
  gsettings get "$1" "$2" 2>/dev/null || true
}

# -----------------------------------------------------------------------------
# gkey_exists — true when schema and key are installed on this system
# The key list is captured instead of piped, so an early-exiting reader cannot
# make gsettings die with SIGPIPE and look like a missing schema.
# -----------------------------------------------------------------------------
gkey_exists() {
  local keys
  keys="$(gsettings list-keys "$1" 2>/dev/null || true)"
  [[ -n "${keys}" ]] || return 1
  [[ $'\n'"${keys}"$'\n' == *$'\n'"$2"$'\n'* ]]
}

# -----------------------------------------------------------------------------
# gset — write a key, honoring dry-run, verifying the schema first
# Arguments: $1 schema, $2 key, $3 value
# Returns non-zero only for unexpected failures (missing keys are warnings).
# -----------------------------------------------------------------------------
gset() {
  local schema="$1" key="$2" value="$3"

  if ! gkey_exists "${schema}" "${key}"; then
    log_warn "Skipping unknown setting ${schema} ${key}"
    return 0
  fi

  local current
  current="$(gget "${schema}" "${key}")"
  if [[ "${current}" == "${value}" ]]; then
    log_debug "unchanged ${schema} ${key} = ${value}"
    return 0
  fi

  log_cmd "gsettings set ${schema} ${key} ${value}"
  if is_dry_run; then
    log_debug "[dry-run] ${schema} ${key} ${current} -> ${value}"
    return 0
  fi

  if gsettings set "${schema}" "${key}" "${value}" 2>/dev/null; then
    log_debug "set ${schema} ${key} = ${value}"
    return 0
  fi

  log_warn "Failed to set ${schema} ${key} = ${value}"
  return 0
}

# -----------------------------------------------------------------------------
# gset_bool — convenience wrapper turning a config flag into true/false
# Arguments: $1 schema, $2 key, $3 config value
# -----------------------------------------------------------------------------
gset_bool() {
  if is_true "$3"; then
    gset "$1" "$2" "true"
  else
    gset "$1" "$2" "false"
  fi
}

# -----------------------------------------------------------------------------
# gvariant_string_array — build a GVariant array from comma separated input
# Arguments: $1 comma separated values
# -----------------------------------------------------------------------------
gvariant_string_array() {
  local raw="$1"
  local -a parts=()
  local IFS=','
  read -r -a parts <<<"${raw}"
  local out='' item
  for item in "${parts[@]}"; do
    item="${item#"${item%%[![:space:]]*}"}"
    item="${item%"${item##*[![:space:]]}"}"
    [[ -z "${item}" ]] && continue
    [[ -n "${out}" ]] && out+=", "
    out+="'${item//\'/\\\'}'"
  done
  printf '[%s]' "${out}"
}

# =============================================================================
# Filesystem helpers (dry-run aware)
# =============================================================================

# -----------------------------------------------------------------------------
# safe_mkdir — create a directory unless dry-running
# -----------------------------------------------------------------------------
safe_mkdir() {
  log_cmd "mkdir -p $1"
  is_dry_run && return 0
  mkdir -p "$1"
}

# -----------------------------------------------------------------------------
# safe_rm — remove a path only when it lives under an allowed prefix
# Arguments: $1 path
# -----------------------------------------------------------------------------
safe_rm() {
  local path="$1"
  [[ -z "${path}" || "${path}" == "/" || "${path}" == "${HOME}" ]] && {
    log_error "Refusing to remove '${path}'"
    return 1
  }
  if ! path_is_managed "${path}"; then
    log_warn "Refusing to remove unmanaged path: ${path}"
    return 0
  fi
  log_cmd "rm -rf ${path}"
  is_dry_run && return 0
  rm -rf -- "${path}"
}

# -----------------------------------------------------------------------------
# path_is_managed — true when a path is one this project is allowed to delete
# This is the safety net that guarantees user files are never touched.
# -----------------------------------------------------------------------------
path_is_managed() {
  local path="$1"
  case "${path}" in
    "${MW_THEMES_DIR}"/Fluent*|\
    "${HOME}/.local/share/themes"/Fluent*|\
    "${MW_ICONS_DIR}"/Fluent*|\
    "${MW_ICONS_DIR}"/.Fluent*|\
    "${HOME}/.icons"/Fluent*|\
    "${HOME}/.icons"/.Fluent*|\
    "${MW_ICONS_DIR}"/Win11*|\
    "${HOME}/.icons"/Win11*|\
    "${MW_WALLPAPER_DIR}"|"${MW_WALLPAPER_DIR}"/*|\
    "${MW_FONTS_DIR}"|"${MW_FONTS_DIR}"/*|\
    "${MW_HICOLOR_APPS}/${MW_NAME}"-*|\
    "${HOME}/.icons/default"|"${HOME}/.icons/default"/*|\
    "${MW_GTK4_DIR}/assets"|"${MW_GTK4_DIR}/gtk.css"|"${MW_GTK4_DIR}/gtk-dark.css")
      return 0
      ;;
  esac
  return 1
}

# =============================================================================
# Install manifest — the uninstaller only removes what is recorded here
# =============================================================================

# -----------------------------------------------------------------------------
# manifest_add — record a path created by this project
# -----------------------------------------------------------------------------
manifest_add() {
  local path="$1"
  is_dry_run && return 0
  mkdir -p "${MW_STATE_DIR}"
  touch "${MW_MANIFEST}"
  grep -Fxq "${path}" "${MW_MANIFEST}" 2>/dev/null || printf '%s\n' "${path}" >>"${MW_MANIFEST}"
}

# -----------------------------------------------------------------------------
# manifest_read — print recorded paths (newest last)
# -----------------------------------------------------------------------------
manifest_read() {
  [[ -f "${MW_MANIFEST}" ]] && cat "${MW_MANIFEST}"
  return 0
}

# -----------------------------------------------------------------------------
# state_write — persist details of a successful installation
# -----------------------------------------------------------------------------
state_write() {
  is_dry_run && return 0
  mkdir -p "${MW_STATE_DIR}"
  cat >"${MW_STATE_FILE}" <<EOF
version=${MW_VERSION}
installed_at=$(date -Iseconds)
color_scheme=${COLOR_SCHEME}
accent=${THEME_ACCENT}
gtk_theme=$(theme_variant_name)
icon_theme=$(icon_variant_name)
cursor_theme=$(cursor_active_name)
panel_height=${PANEL_HEIGHT}
panel_position=${PANEL_POSITION}
backup=$(backup_current_path)
EOF
}

# -----------------------------------------------------------------------------
# state_get — read one field from the install state file
# -----------------------------------------------------------------------------
state_get() {
  local key="$1"
  [[ -f "${MW_STATE_FILE}" ]] || return 1
  local line
  line="$(grep -m1 "^${key}=" "${MW_STATE_FILE}" 2>/dev/null || true)"
  [[ -n "${line}" ]] || return 1
  printf '%s' "${line#*=}"
}

# -----------------------------------------------------------------------------
# is_installed — true when a previous run completed successfully
# -----------------------------------------------------------------------------
is_installed() { [[ -f "${MW_STATE_FILE}" ]]; }
