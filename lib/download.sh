#!/usr/bin/env bash
# =============================================================================
# lib/download.sh — resilient network access
# =============================================================================
# Every download is: URL-verified, retried with backoff, written to a temporary
# file first, size-checked, and only then moved into place. Partial downloads
# can never be mistaken for complete ones, and Ctrl+C leaves no half files.
# =============================================================================

[[ -n "${MW_LIB_DOWNLOAD:-}" ]] && return 0
MW_LIB_DOWNLOAD=1

MW_NETWORK_OK=0

# -----------------------------------------------------------------------------
# net_curl — curl with the project's standard hardening flags
# -----------------------------------------------------------------------------
net_curl() {
  curl --silent --show-error --location \
       --connect-timeout "${CONNECT_TIMEOUT:-15}" \
       --max-time "${DOWNLOAD_TIMEOUT:-120}" \
       --proto '=https' --tlsv1.2 \
       --user-agent "${MW_NAME}/${MW_VERSION}" \
       "$@"
}

# -----------------------------------------------------------------------------
# net_check — verify general internet and GitHub availability
# -----------------------------------------------------------------------------
net_check() {
  local code
  code="$(net_curl -o /dev/null -w '%{http_code}' -I "https://github.com" 2>/dev/null || true)"
  if [[ "${code}" =~ ^[23] ]]; then
    MW_NETWORK_OK=1
    log_success "GitHub reachable (HTTP ${code})"
    return 0
  fi
  log_warn "GitHub returned HTTP ${code:-000}"
  return 1
}

# -----------------------------------------------------------------------------
# net_require — check connectivity with retries, abort when unreachable
# -----------------------------------------------------------------------------
net_require() {
  if retry "${DOWNLOAD_RETRIES:-4}" "${DOWNLOAD_RETRY_DELAY:-2}" net_check; then
    return 0
  fi
  log_error "GitHub is unreachable after ${DOWNLOAD_RETRIES:-4} attempts"
  die "Check your network, proxy or VPN and run the installer again. Nothing was changed."
}

# -----------------------------------------------------------------------------
# url_verify — confirm a URL resolves to a downloadable resource
# Arguments: $1 url
# -----------------------------------------------------------------------------
url_verify() {
  local url="$1" code

  code="$(net_curl -o /dev/null -w '%{http_code}' -I "${url}" 2>/dev/null || true)"
  if [[ ! "${code}" =~ ^[23] ]]; then
    # Some CDNs reject HEAD; retry with a one byte ranged GET
    code="$(net_curl -o /dev/null -w '%{http_code}' -r 0-0 "${url}" 2>/dev/null || true)"
  fi

  if [[ "${code}" =~ ^[23] ]]; then
    log_debug "URL verified (${code}): ${url}"
    return 0
  fi
  log_warn "URL not reachable (HTTP ${code:-000}): ${url}"
  return 1
}

# -----------------------------------------------------------------------------
# download_file — fetch a URL to a destination, atomically
# Arguments: $1 url, $2 destination path, $3 optional human label
# -----------------------------------------------------------------------------
download_file() {
  local url="$1" dest="$2"
  local label="${3:-$(basename "${dest}")}"
  local tmp="${dest}.part"

  is_dry_run && { log_info "[dry-run] would download ${url}"; return 0; }

  url_verify "${url}" || return 1
  mkdir -p "$(dirname "${dest}")"

  if retry "${DOWNLOAD_RETRIES:-4}" "${DOWNLOAD_RETRY_DELAY:-2}" download_attempt "${url}" "${tmp}"; then
    mv -f "${tmp}" "${dest}"
    log_debug "downloaded ${label} -> ${dest}"
    return 0
  fi

  rm -f "${tmp}"
  log_error "Download failed: ${url}"
  return 1
}

# -----------------------------------------------------------------------------
# download_attempt — single download attempt into a temporary file
# Arguments: $1 url, $2 temporary path
# Called indirectly through retry().
# -----------------------------------------------------------------------------
download_attempt() {
  local url="$1" tmp="$2"
  rm -f "${tmp}"
  net_curl --fail --output "${tmp}" "${url}" || return 1
  [[ -s "${tmp}" ]] || return 1
  return 0
}

# -----------------------------------------------------------------------------
# github_latest_tag_zip — resolve the newest release archive for a repository
# Arguments: $1 releases/latest API url, $2 repository url (fallback)
# Prints: archive URL
# -----------------------------------------------------------------------------
github_latest_tag_zip() {
  local api="$1" repo="$2"
  local json zipball tag

  json="$(net_curl -H 'Accept: application/vnd.github+json' "${api}" 2>/dev/null || true)"
  if [[ -n "${json}" ]]; then
    zipball="$(printf '%s' "${json}" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    print(data.get("zipball_url", ""))
except Exception:
    print("")
' 2>/dev/null || true)"
    tag="$(printf '%s' "${json}" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    print(data.get("tag_name", ""))
except Exception:
    print("")
' 2>/dev/null || true)"
  fi

  if [[ -n "${zipball:-}" ]]; then
    log_info "Latest upstream release: ${tag:-unknown}"
    printf '%s' "${zipball}"
    return 0
  fi

  # Modern repos default to main; master is kept as a second chance in
  # fetch_source when the first archive 404s.
  log_warn "GitHub API unavailable; falling back to the main branch archive"
  printf '%s' "${repo}/archive/refs/heads/main.zip"
}

# -----------------------------------------------------------------------------
# fetch_source — download and extract an upstream repository archive
# Arguments: $1 api url, $2 repo url, $3 cache name, $4 sentinel file
# Prints: path to the extracted source tree
# -----------------------------------------------------------------------------
fetch_source() {
  local api="$1" repo="$2" name="$3" sentinel="${4:-install.sh}"
  local work="${MW_CACHE_DIR}/${name}"
  local archive="${MW_CACHE_DIR}/${name}.zip"
  local inner=''

  # Reuse a previously extracted tree when it looks complete
  if is_true "${USE_DOWNLOAD_CACHE:-true}" && [[ -d "${work}" ]]; then
    inner="$(find "${work}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n1 || true)"
    if [[ -n "${inner}" && -f "${inner}/${sentinel}" ]]; then
      log_info "Using cached ${name} source"
      printf '%s' "${inner}"
      return 0
    fi
  fi

  local url
  url="$(github_latest_tag_zip "${api}" "${repo}")"

  if ! download_file "${url}" "${archive}" "${name}"; then
    # Repos without releases often use main while the fallback used to be
    # master only; try the other common default branch once.
    local alt=""
    case "${url}" in
      */heads/main.zip)   alt="${repo}/archive/refs/heads/master.zip" ;;
      */heads/master.zip) alt="${repo}/archive/refs/heads/main.zip" ;;
    esac
    if [[ -n "${alt}" ]] && download_file "${alt}" "${archive}" "${name}"; then
      :
    else
      return 1
    fi
  fi

  is_dry_run && { printf '%s' "${work}/dry-run"; return 0; }

  rm -rf "${work}"
  mkdir -p "${work}"
  if ! unzip -q -o "${archive}" -d "${work}"; then
    log_error "Archive is corrupt: ${archive}"
    rm -rf "${work}" "${archive}"
    return 1
  fi

  inner="$(find "${work}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n1 || true)"
  if [[ -z "${inner}" || ! -f "${inner}/${sentinel}" ]]; then
    log_error "Unexpected archive layout for ${name} (missing ${sentinel})"
    rm -rf "${work}"
    return 1
  fi

  chmod +x "${inner}/${sentinel}" 2>/dev/null || true
  log_success "Fetched ${name}"
  printf '%s' "${inner}"
}

# -----------------------------------------------------------------------------
# fetch_fluent_gtk / fetch_fluent_icons — typed wrappers used by the modules
# -----------------------------------------------------------------------------
fetch_fluent_gtk() {
  fetch_source "${MW_FLUENT_GTK_API}" "${MW_FLUENT_GTK_REPO}" "Fluent-gtk-theme" "install.sh"
}

fetch_fluent_icons() {
  # Still used for Fluent cursors only. Application icons come from Win11.
  fetch_source "${MW_FLUENT_ICON_API}" "${MW_FLUENT_ICON_REPO}" "Fluent-icon-theme" "install.sh"
}

# -----------------------------------------------------------------------------
# fetch_win11_icons — Windows 11 style application/places/devices icons
# -----------------------------------------------------------------------------
fetch_win11_icons() {
  # No GitHub Releases: prefer the pinned main-branch zip, with API as a no-op
  # probe so logging stays consistent with the other fetchers.
  local work="${MW_CACHE_DIR}/Win11-icon-theme"
  local archive="${MW_CACHE_DIR}/Win11-icon-theme.zip"
  local inner=""

  if is_true "${USE_DOWNLOAD_CACHE:-true}" && [[ -d "${work}" ]]; then
    inner="$(find "${work}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n1 || true)"
    if [[ -n "${inner}" && -f "${inner}/install.sh" ]]; then
      log_info "Using cached Win11-icon-theme source"
      printf '%s' "${inner}"
      return 0
    fi
  fi

  if ! download_file "${MW_WIN11_ICON_BRANCH_ZIP}" "${archive}" "Win11-icon-theme"; then
    # Fall through to the generic fetcher (API → main → master)
    fetch_source "${MW_WIN11_ICON_API}" "${MW_WIN11_ICON_REPO}" "Win11-icon-theme" "install.sh"
    return $?
  fi

  is_dry_run && { printf '%s' "${work}/dry-run"; return 0; }

  rm -rf "${work}"
  mkdir -p "${work}"
  if ! unzip -q -o "${archive}" -d "${work}"; then
    log_error "Archive is corrupt: ${archive}"
    rm -rf "${work}" "${archive}"
    return 1
  fi

  inner="$(find "${work}" -mindepth 1 -maxdepth 1 -type d 2>/dev/null | head -n1 || true)"
  if [[ -z "${inner}" || ! -f "${inner}/install.sh" ]]; then
    log_error "Unexpected archive layout for Win11-icon-theme (missing install.sh)"
    rm -rf "${work}"
    return 1
  fi

  chmod +x "${inner}/install.sh" 2>/dev/null || true
  log_success "Fetched Win11-icon-theme"
  printf '%s' "${inner}"
}

# -----------------------------------------------------------------------------
# download_cache_clear — drop cached archives and extracted trees
# -----------------------------------------------------------------------------
download_cache_clear() {
  is_dry_run && return 0
  rm -rf "${MW_CACHE_DIR:?}"/*
  log_info "Download cache cleared"
}
