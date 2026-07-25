#!/usr/bin/env bash
# =============================================================================
# lib/detect.sh — environment detection and hard requirement gate
# =============================================================================
# The pack targets exactly one platform. Anything else must abort before a
# single byte of the user's configuration is touched.
# =============================================================================

[[ -n "${MW_LIB_DETECT:-}" ]] && return 0
MW_LIB_DETECT=1

MW_TARGET_DISTRO_ID="linuxmint"
MW_TARGET_VERSION="22.3"
MW_TARGET_DE="cinnamon"

MW_OS_ID=""
MW_OS_VERSION=""
MW_OS_PRETTY=""
MW_DE=""
MW_SESSION_TYPE=""
MW_CINNAMON_VERSION=""
MW_NEMO_VERSION=""

# -----------------------------------------------------------------------------
# detect_environment — populate MW_* facts about the running system
# -----------------------------------------------------------------------------
detect_environment() {
  if [[ -r /etc/os-release ]]; then
    # shellcheck disable=SC1091
    MW_OS_ID="$(. /etc/os-release && printf '%s' "${ID:-}")"
    MW_OS_VERSION="$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")"
    MW_OS_PRETTY="$(. /etc/os-release && printf '%s' "${PRETTY_NAME:-}")"
  fi

  local desktop="${XDG_CURRENT_DESKTOP:-}"
  local session="${DESKTOP_SESSION:-}"
  if [[ "${desktop}" == *Cinnamon* || "${desktop}" == *cinnamon* || "${session}" == *cinnamon* ]]; then
    MW_DE="cinnamon"
  else
    MW_DE="${desktop:-${session:-unknown}}"
  fi

  MW_SESSION_TYPE="${XDG_SESSION_TYPE:-unknown}"

  if has_cmd cinnamon; then
    MW_CINNAMON_VERSION="$(cinnamon --version 2>/dev/null | awk '{print $2}' || true)"
  fi
  if has_cmd nemo; then
    MW_NEMO_VERSION="$(nemo --version 2>/dev/null | awk '{print $2}' || true)"
  fi
}

# -----------------------------------------------------------------------------
# detect_require_supported — abort unless this is Mint 22.3 Cinnamon
# -----------------------------------------------------------------------------
detect_require_supported() {
  detect_environment

  log_info "System: ${MW_OS_PRETTY:-unknown}"
  log_info "Desktop: ${MW_DE} (${MW_SESSION_TYPE} session)"
  [[ -n "${MW_CINNAMON_VERSION}" ]] && log_info "Cinnamon ${MW_CINNAMON_VERSION}, Nemo ${MW_NEMO_VERSION:-unknown}"

  if [[ "${MW_OS_ID}" != "${MW_TARGET_DISTRO_ID}" ]]; then
    log_error "Unsupported distribution: '${MW_OS_ID:-unknown}'"
    die "${MW_NAME} supports Linux Mint only. Nothing was changed."
  fi

  if [[ "${MW_OS_VERSION}" != "${MW_TARGET_VERSION}" ]]; then
    log_error "Unsupported Linux Mint release: '${MW_OS_VERSION:-unknown}'"
    die "${MW_NAME} targets Linux Mint ${MW_TARGET_VERSION} only. Nothing was changed."
  fi

  if [[ "${MW_DE}" != "${MW_TARGET_DE}" ]]; then
    log_error "Unsupported desktop environment: '${MW_DE}'"
    die "${MW_NAME} supports the Cinnamon desktop only. Nothing was changed."
  fi

  if [[ "${EUID}" -eq 0 ]]; then
    die "Do not run ${MW_NAME} as root. It installs into your home directory only."
  fi

  log_success "Target verified: Linux Mint ${MW_OS_VERSION} Cinnamon"
}

# -----------------------------------------------------------------------------
# detect_cinnamon_running — true when the Cinnamon session bus is live
# Used to decide between live applet updates and offline config edits.
# -----------------------------------------------------------------------------
detect_cinnamon_running() {
  has_cmd dbus-send || return 1
  timeout 5 dbus-send --session --print-reply --dest=org.Cinnamon \
    /org/Cinnamon org.freedesktop.DBus.Peer.Ping >/dev/null 2>&1
}

# -----------------------------------------------------------------------------
# detect_summary — human readable environment block for the log
# -----------------------------------------------------------------------------
detect_summary() {
  log_write "INFO" "os_id=${MW_OS_ID} version=${MW_OS_VERSION} de=${MW_DE} \
session=${MW_SESSION_TYPE} cinnamon=${MW_CINNAMON_VERSION} nemo=${MW_NEMO_VERSION}"
}
