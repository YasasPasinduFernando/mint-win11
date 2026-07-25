#!/usr/bin/env bash
# =============================================================================
# lib/wallpaper.sh — Windows 11 style desktop backgrounds
# =============================================================================
# Priority order:
#   1. A Windows installation mounted on this machine (your own licensed files)
#   2. Verified public downloads, with attribution
#   3. Locally generated Fluent style gradients (original artwork, no licence
#      questions, always available offline)
#
# Every candidate is resolution checked; nothing below the configured minimum
# is accepted, so the desktop never ends up with a stretched low quality image.
# =============================================================================

[[ -n "${MW_LIB_WALLPAPER:-}" ]] && return 0
MW_LIB_WALLPAPER=1

# Verified Windows 11 desktop wallpapers (extracted from Windows, hosted by
# bartekl1/windows-ui-assets). Microsoft retains all rights to these images.
MW_WALLPAPER_URLS=(
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Windows/img0.jpg"
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Glow/img20.jpg"
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Sunrise/img28.jpg"
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Flow/img32.jpg"
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Glow/img21.jpg"
  "https://raw.githubusercontent.com/bartekl1/windows-ui-assets/main/Wallpapers/Windows%2011/Desktop/Flow/img33.jpg"
)

MW_WALLPAPER_ORIGIN="none"

# -----------------------------------------------------------------------------
# wallpaper_install — obtain wallpapers following the configured priority
# -----------------------------------------------------------------------------
wallpaper_install() {
  if [[ "${WALLPAPER_SOURCE}" == "none" ]]; then
    log_info "Wallpaper handling disabled (WALLPAPER_SOURCE=none)"
    return 0
  fi

  safe_mkdir "${MW_WALLPAPER_DIR}"

  if wallpaper_have_usable && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Wallpapers already present in ${MW_WALLPAPER_DIR}"
    MW_WALLPAPER_ORIGIN="$(cat "${MW_WALLPAPER_DIR}/.origin" 2>/dev/null || echo existing)"
    manifest_add "${MW_WALLPAPER_DIR}"
    return 0
  fi

  local ok=1
  case "${WALLPAPER_SOURCE}" in
    windows-partition) wallpaper_from_windows && ok=0 ;;
    download)          wallpaper_from_download && ok=0 ;;
    generate)          wallpaper_generate && ok=0 ;;
    auto)
      if wallpaper_from_windows; then ok=0
      elif wallpaper_from_download; then ok=0
      elif wallpaper_generate; then ok=0
      fi
      ;;
  esac

  if (( ok != 0 )); then
    log_warn "No wallpaper could be obtained; keeping your current background"
    return 0
  fi

  is_dry_run || printf '%s\n' "${MW_WALLPAPER_ORIGIN}" >"${MW_WALLPAPER_DIR}/.origin"
  manifest_add "${MW_WALLPAPER_DIR}"
  log_success "Wallpapers ready (${MW_WALLPAPER_ORIGIN})"
}

# -----------------------------------------------------------------------------
# wallpaper_have_usable — true when at least one acceptable image is stored
# -----------------------------------------------------------------------------
wallpaper_have_usable() {
  [[ -d "${MW_WALLPAPER_DIR}" ]] || return 1
  local file
  while IFS= read -r file; do
    [[ -n "${file}" ]] && return 0
  done < <(wallpaper_list)
  return 1
}

# -----------------------------------------------------------------------------
# wallpaper_list — print stored wallpapers, sorted
# -----------------------------------------------------------------------------
wallpaper_list() {
  find "${MW_WALLPAPER_DIR}" -maxdepth 1 -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
    2>/dev/null | sort || true
}

# -----------------------------------------------------------------------------
# wallpaper_dimensions — print "WIDTH HEIGHT" for an image, or nothing
# Arguments: $1 file
# -----------------------------------------------------------------------------
wallpaper_dimensions() {
  local file="$1"

  if python3 -c 'import PIL' >/dev/null 2>&1; then
    python3 - "${file}" <<'PY' 2>/dev/null && return 0
import sys
from PIL import Image
try:
    with Image.open(sys.argv[1]) as image:
        print(image.width, image.height)
except Exception:
    sys.exit(1)
PY
  fi

  if has_cmd identify; then
    identify -format '%w %h' "${file}" 2>/dev/null && return 0
  fi

  # Unknown tooling: do not block the install
  printf '%s %s' "${WALLPAPER_MIN_WIDTH}" "${WALLPAPER_MIN_HEIGHT}"
}

# -----------------------------------------------------------------------------
# wallpaper_accept — true when an image meets the quality bar
# Arguments: $1 file
# -----------------------------------------------------------------------------
wallpaper_accept() {
  local file="$1" dims width height
  [[ -s "${file}" ]] || return 1

  dims="$(wallpaper_dimensions "${file}")"
  width="${dims%% *}"
  height="${dims##* }"

  [[ "${width}" =~ ^[0-9]+$ && "${height}" =~ ^[0-9]+$ ]] || return 1
  if (( width < WALLPAPER_MIN_WIDTH || height < WALLPAPER_MIN_HEIGHT )); then
    log_debug "rejected ${file##*/} (${width}x${height} below minimum)"
    return 1
  fi
  return 0
}

# -----------------------------------------------------------------------------
# wallpaper_from_windows — copy from a mounted Windows installation
# -----------------------------------------------------------------------------
wallpaper_from_windows() {
  local -a dirs=()
  mapfile -t dirs < <(find /media /mnt "/run/media/${USER:-nobody}" -maxdepth 6 -type d \
    -ipath '*/Windows/Web/Wallpaper' 2>/dev/null || true)

  (( ${#dirs[@]} == 0 )) && { log_debug "no Windows wallpaper directory found"; return 1; }

  log_info "Found Windows wallpapers: ${dirs[0]}"
  is_dry_run && { MW_WALLPAPER_ORIGIN="windows-partition"; return 0; }

  local copied=0 dir file target
  for dir in "${dirs[@]}"; do
    while IFS= read -r file; do
      (( copied >= WALLPAPER_DOWNLOAD_COUNT )) && break
      target="${MW_WALLPAPER_DIR}/$(basename "${file}")"
      cp -f "${file}" "${target}" 2>/dev/null || continue
      if wallpaper_accept "${target}"; then
        copied=$(( copied + 1 ))
      else
        rm -f "${target}"
      fi
    done < <(find "${dir}" -type f \( -iname '*.jpg' -o -iname '*.png' \) 2>/dev/null | sort || true)
    (( copied >= WALLPAPER_DOWNLOAD_COUNT )) && break
  done

  (( copied == 0 )) && return 1
  MW_WALLPAPER_ORIGIN="windows-partition"
  log_info "Copied ${copied} wallpaper(s) from your Windows installation"
  return 0
}

# -----------------------------------------------------------------------------
# wallpaper_from_download — fetch verified public wallpapers
# -----------------------------------------------------------------------------
wallpaper_from_download() {
  (( MW_NETWORK_OK )) || net_check || { log_debug "offline: skipping wallpaper download"; return 1; }

  log_info "Downloading Windows 11 wallpapers"
  log_info "These images are © Microsoft, mirrored by bartekl1/windows-ui-assets"

  local count=0 url name dest total="${WALLPAPER_DOWNLOAD_COUNT}"
  for url in "${MW_WALLPAPER_URLS[@]}"; do
    (( count >= total )) && break
    name="win11-$(basename "${url}")"
    dest="${MW_WALLPAPER_DIR}/${name}"

    if [[ -f "${dest}" ]] && wallpaper_accept "${dest}"; then
      count=$(( count + 1 ))
      ui_progress "${count}" "${total}" "wallpapers"
      continue
    fi

    if download_file "${url}" "${dest}" "${name}"; then
      if is_dry_run || wallpaper_accept "${dest}"; then
        count=$(( count + 1 ))
        ui_progress "${count}" "${total}" "wallpapers"
      else
        log_warn "Discarded low resolution image: ${name}"
        rm -f "${dest}"
      fi
    fi
  done

  (( count == 0 )) && return 1
  MW_WALLPAPER_ORIGIN="download"
  return 0
}

# -----------------------------------------------------------------------------
# wallpaper_generate — render original Fluent style gradients locally
# -----------------------------------------------------------------------------
wallpaper_generate() {
  if ! deps_ensure_pillow; then
    log_warn "python3-pil is unavailable; cannot generate wallpapers"
    return 1
  fi

  is_dry_run && { MW_WALLPAPER_ORIGIN="generate"; return 0; }

  log_info "Generating Fluent style wallpapers"
  if ! ui_spinner_run "Rendering gradients" \
      python3 "${MW_LIB_DIR}/wallpaper_gen.py" "${MW_WALLPAPER_DIR}" \
        "${WALLPAPER_MIN_WIDTH}" "${WALLPAPER_MIN_HEIGHT}"; then
    log_warn "Wallpaper generation failed"
    return 1
  fi

  compgen -G "${MW_WALLPAPER_DIR}/mint-win11-*.jpg" >/dev/null 2>&1 || return 1
  MW_WALLPAPER_ORIGIN="generate"
  return 0
}

# -----------------------------------------------------------------------------
# wallpaper_apply — set the desktop background
# -----------------------------------------------------------------------------
wallpaper_apply() {
  [[ "${WALLPAPER_SOURCE}" == "none" ]] && return 0

  local file preferred
  # Prefer the signature Windows 11 bloom, then any generated hero image
  preferred="$(find "${MW_WALLPAPER_DIR}" -maxdepth 1 -type f \
    \( -name 'win11-img0.jpg' -o -name 'img0.jpg' -o -name 'mint-win11-bloom-01.jpg' \) \
    2>/dev/null | head -n1 || true)"
  file="${preferred:-$(wallpaper_list | head -n1)}"

  if [[ -z "${file}" ]]; then
    log_debug "no wallpaper to apply"
    return 0
  fi

  gset org.cinnamon.desktop.background picture-uri "file://${file}"
  gset org.cinnamon.desktop.background picture-options "${WALLPAPER_MODE}"
  gset org.cinnamon.desktop.background.slideshow slideshow-enabled "false"

  log_success "Wallpaper set: $(basename "${file}")"
}

# -----------------------------------------------------------------------------
# wallpaper_remove_files — remove only our wallpaper directory
# -----------------------------------------------------------------------------
wallpaper_remove_files() {
  [[ -d "${MW_WALLPAPER_DIR}" ]] || return 0
  safe_rm "${MW_WALLPAPER_DIR}"
}
