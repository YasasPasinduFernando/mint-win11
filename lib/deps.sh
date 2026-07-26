#!/usr/bin/env bash
# =============================================================================
# lib/deps.sh — dependency discovery and optional package installation
# =============================================================================
# Required tools must already exist (they ship with Mint). Optional tools are
# only needed for specific features and degrade gracefully when missing.
# System packages are never replaced, only added on explicit confirmation.
# =============================================================================

[[ -n "${MW_LIB_DEPS:-}" ]] && return 0
MW_LIB_DEPS=1

# Tools that ship with a default Linux Mint 22.3 Cinnamon install
MW_REQUIRED_BINS=(bash curl tar unzip rsync find sed awk grep python3 gsettings dconf)

# Optional tools mapped to the feature they unlock
MW_OPTIONAL_BINS=(
  "sassc|themed tweaks (rounded corners, solid, blur, no-border)"
  "gtk-update-icon-cache|icon cache refresh"
  "fc-cache|font cache refresh"
  "dbus-send|live Cinnamon applet updates"
  "convert|wallpaper resolution checks without Pillow"
)

MW_SASSC_AVAILABLE=0
MW_PILLOW_AVAILABLE=0

# -----------------------------------------------------------------------------
# deps_check_required — abort when a mandatory tool is missing
# -----------------------------------------------------------------------------
deps_check_required() {
  local missing=() bin
  for bin in "${MW_REQUIRED_BINS[@]}"; do
    has_cmd "${bin}" || missing+=("${bin}")
  done

  if (( ${#missing[@]} > 0 )); then
    log_error "Missing required tools: ${missing[*]}"
    die "Install them first: sudo apt install ${missing[*]}"
  fi
  log_success "Required tools present"
}

# -----------------------------------------------------------------------------
# deps_report_optional — log which optional features are available
# -----------------------------------------------------------------------------
deps_report_optional() {
  local entry bin feature
  for entry in "${MW_OPTIONAL_BINS[@]}"; do
    bin="${entry%%|*}"
    feature="${entry#*|}"
    if has_cmd "${bin}"; then
      log_debug "optional: ${bin} available (${feature})"
    else
      log_debug "optional: ${bin} missing (${feature} unavailable)"
    fi
  done

  has_cmd sassc && MW_SASSC_AVAILABLE=1
  if python3 -c 'import PIL' >/dev/null 2>&1; then
    MW_PILLOW_AVAILABLE=1
  fi
}

# -----------------------------------------------------------------------------
# deps_apt_missing — print packages from the argument list that are not installed
# -----------------------------------------------------------------------------
deps_apt_missing() {
  local pkg out=()
  for pkg in "$@"; do
    deps_apt_installed "${pkg}" || out+=("${pkg}")
  done
  printf '%s\n' "${out[@]:-}"
}

# -----------------------------------------------------------------------------
# deps_apt_installed — true when a package is installed and configured
# The dpkg-query output is captured rather than piped, so `pipefail` cannot
# turn an early-exiting reader into a false negative.
# -----------------------------------------------------------------------------
deps_apt_installed() {
  local status
  status="$(dpkg-query -W -f='${Status}' "$1" 2>/dev/null || true)"
  [[ "${status}" == *"ok installed"* ]]
}

# -----------------------------------------------------------------------------
# deps_install_apt — install packages from the official Mint/Ubuntu repositories
# Arguments: package names
# Returns 0 when everything requested is present afterwards, 1 otherwise.
# -----------------------------------------------------------------------------
deps_install_apt() {
  local requested=("$@")
  local -a missing=()

  mapfile -t missing < <(deps_apt_missing "${requested[@]}")
  # Drop empty line mapfile can produce when nothing is missing
  if (( ${#missing[@]} == 1 )) && [[ -z "${missing[0]:-}" ]]; then
    missing=()
  fi

  if (( ${#missing[@]} == 0 )); then
    log_debug "apt packages already installed: ${requested[*]}"
    return 0
  fi

  if is_dry_run; then
    log_info "[dry-run] would install APT packages: ${missing[*]}"
    return 0
  fi

  if ! has_cmd apt-get; then
    log_warn "apt-get unavailable; cannot install: ${missing[*]}"
    return 1
  fi

  log_info "These optional packages are missing: ${missing[*]}"
  if is_true "${ASK_APT_INSTALL}" && [[ "${MW_ASSUME_YES}" -ne 1 ]]; then
    if ! ui_confirm "Install ${missing[*]} from the official repositories?" "y"; then
      log_warn "Skipping installation of: ${missing[*]}"
      return 1
    fi
  fi

  if ! has_cmd sudo; then
    log_warn "sudo unavailable; install manually: sudo apt install ${missing[*]}"
    return 1
  fi

  # Never block on a password prompt in a non-interactive session (CI, cron,
  # a pipeline). Use a cached credential if there is one, otherwise skip.
  if ! sudo -n true 2>/dev/null; then
    if [[ ! -t 0 ]]; then
      log_warn "Not an interactive session; skipping. Run: sudo apt install ${missing[*]}"
      return 1
    fi
    log_info "Requesting administrator privileges for apt"
    if ! sudo -v; then
      log_warn "Could not obtain sudo privileges; continuing without ${missing[*]}"
      return 1
    fi
  fi

  if ! ui_spinner_run "Updating package lists" sudo apt-get update -qq; then
    log_warn "apt-get update failed; trying to install anyway"
  fi

  if ui_spinner_run "Installing ${missing[*]}" \
      sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}"; then
    log_success "Installed: ${missing[*]}"
    return 0
  fi

  log_warn "Failed to install: ${missing[*]}"
  return 1
}

# -----------------------------------------------------------------------------
# deps_ensure_theme_build — make sure the theme build prerequisites exist
# Any Fluent "--tweaks" build needs sassc; GTK2 apps need the murrine engine.
# Returns 0 when tweaks can be built, 1 when the caller must fall back.
# -----------------------------------------------------------------------------
deps_ensure_theme_build() {
  local need_tweaks="$1"   # true|false
  local packages=(gnome-themes-extra gtk2-engines-murrine)

  if is_true "${need_tweaks}"; then
    packages+=(sassc)
  fi

  deps_install_apt "${packages[@]}" || true

  if is_true "${need_tweaks}"; then
    if has_cmd sassc; then
      MW_SASSC_AVAILABLE=1
      return 0
    fi
    MW_SASSC_AVAILABLE=0
    return 1
  fi
  return 0
}

# -----------------------------------------------------------------------------
# deps_ensure_pillow — try to provide python3-pil for wallpaper generation
# -----------------------------------------------------------------------------
deps_ensure_pillow() {
  if python3 -c 'import PIL' >/dev/null 2>&1; then
    MW_PILLOW_AVAILABLE=1
    return 0
  fi
  deps_install_apt python3-pil || true
  if python3 -c 'import PIL' >/dev/null 2>&1; then
    MW_PILLOW_AVAILABLE=1
    return 0
  fi
  MW_PILLOW_AVAILABLE=0
  return 1
}
