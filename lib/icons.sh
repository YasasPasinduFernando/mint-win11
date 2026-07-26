#!/usr/bin/env bash
# =============================================================================
# lib/icons.sh — Win11-icon-theme application icons and the start glyph
# =============================================================================
# Application / places / devices icons come from Win11-icon-theme. Fluent icon
# directories (not cursors) are removed on install so styles never mix.
# Inherits is forced to hicolor only — never breeze — so Mint never falls back
# to an unrelated KDE pack for missing names.
# =============================================================================

[[ -n "${MW_LIB_ICONS:-}" ]] && return 0
MW_LIB_ICONS=1

: "${MW_START_ICON_NAME:=mint-win11-start}"

# -----------------------------------------------------------------------------
# icons_installed_dirs — every Win11 icon theme directory we manage
# -----------------------------------------------------------------------------
icons_installed_dirs() {
  find "${MW_ICONS_DIR}" "${HOME}/.icons" -maxdepth 1 -type d \
    -name 'Win11*' 2>/dev/null | sort -u || true
}

# -----------------------------------------------------------------------------
# icons_legacy_fluent_dirs — Fluent *application* icon trees (never cursors)
# -----------------------------------------------------------------------------
icons_legacy_fluent_dirs() {
  find "${MW_ICONS_DIR}" "${HOME}/.icons" -maxdepth 1 -type d \
    \( -name 'Fluent' -o -name 'Fluent-*' -o -name '.Fluent-*' \) \
    ! -name '*cursors' 2>/dev/null | sort -u || true
}

# -----------------------------------------------------------------------------
# icons_is_present — true when the named icon theme is usable
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
icons_is_present() {
  local name="$1" dir
  for dir in "${MW_ICONS_DIR}/${name}" "${HOME}/.icons/${name}"; do
    [[ -f "${dir}/index.theme" ]] && return 0
  done
  return 1
}

# -----------------------------------------------------------------------------
# icons_patch_inherits — keep fallbacks to hicolor only (no breeze mix)
# -----------------------------------------------------------------------------
icons_patch_inherits() {
  local dir
  is_dry_run && return 0
  while IFS= read -r dir; do
    [[ -f "${dir}/index.theme" ]] || continue
    if grep -q '^Inherits=' "${dir}/index.theme" 2>/dev/null; then
      sed -i 's/^Inherits=.*/Inherits=hicolor/' "${dir}/index.theme"
    else
      # Insert after the [Icon Theme] header if upstream ever omits Inherits
      sed -i '/^\[Icon Theme\]/a Inherits=hicolor' "${dir}/index.theme"
    fi
  done < <(icons_installed_dirs)
}

# -----------------------------------------------------------------------------
# icons_prefer_fullcolor — drop greyscale fixed-size places/devices panels
# -----------------------------------------------------------------------------
# Upstream ships places/{16,22,24} and devices/{16,22,24} as near-monochrome
# panel glyphs. GTK prefers those exact sizes over scalable fullcolor SVGs, so
# 24px folders/This PC/trash look washed out. Removing the grey fixed sizes
# forces the colourful scalable artwork at every size (including HiDPI).
# Symbolic/ and apps/ trees are left untouched.
# -----------------------------------------------------------------------------
icons_prefer_fullcolor() {
  local dir context size
  is_dry_run && return 0
  while IFS= read -r dir; do
    [[ -d "${dir}" ]] || continue
    for context in places devices; do
      for size in 16 22 24; do
        local fixed="${dir:?}/${context}/${size}"
        local fixed2x="${dir:?}/${context}@2x/${size}"
        if [[ -d "${fixed}" ]]; then
          rm -rf "${fixed}"
        fi
        # Matching @2x HiDPI aliases point at the same trees
        if [[ -L "${fixed2x}" || -d "${fixed2x}" ]]; then
          rm -rf "${fixed2x}"
        fi
      done
    done
  done < <(icons_installed_dirs)
}

# -----------------------------------------------------------------------------
# icons_remove_legacy_fluent_icons — drop Fluent app icons; keep Fluent cursors
# -----------------------------------------------------------------------------
icons_remove_legacy_fluent_icons() {
  local dir
  is_dry_run && { log_info "[dry-run] would remove legacy Fluent application icons"; return 0; }
  while IFS= read -r dir; do
    [[ -n "${dir}" ]] || continue
    log_info "Removing legacy Fluent icon theme: $(basename "${dir}")"
    safe_rm "${dir}"
  done < <(icons_legacy_fluent_dirs)
}

# -----------------------------------------------------------------------------
# icons_install — install Win11-icon-theme (light + dark bases)
# -----------------------------------------------------------------------------
icons_install() {
  local wanted src
  wanted="$(icon_variant_name)"

  if icons_is_present "${wanted}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Icon theme already installed: ${wanted}"
  else
    src="$(fetch_win11_icons)" || { log_error "Could not obtain Win11-icon-theme"; return 1; }

    safe_mkdir "${MW_ICONS_DIR}"

    if is_dry_run; then
      log_info "[dry-run] would install Win11-icon-theme into ${MW_ICONS_DIR}"
      return 0
    fi

    # Default upstream install (no -t): Win11 + Win11-dark with yellow folders.
    if ! ui_spinner_run "Installing Win11-icon-theme" \
        env -C "${src}" ./install.sh -d "${MW_ICONS_DIR}"; then
      log_error "The upstream Win11 icon installer failed (see ${MW_LOG_FILE})"
      return 1
    fi

    if ! icons_is_present "${wanted}"; then
      log_error "Icon theme '${wanted}' is missing after installation"
      return 1
    fi
  fi

  icons_patch_inherits
  icons_prefer_fullcolor
  icons_remove_legacy_fluent_icons
  icons_record_manifest
  icons_install_start_icon
  icons_refresh_cache
  log_success "Icon theme installed: ${wanted}"
}

# -----------------------------------------------------------------------------
# icons_record_manifest — track Win11 theme directories we own
# -----------------------------------------------------------------------------
icons_record_manifest() {
  local dir
  while IFS= read -r dir; do
    [[ -n "${dir}" ]] && manifest_add "${dir}"
  done < <(icons_installed_dirs)
}

# -----------------------------------------------------------------------------
# icons_install_start_icon — place the Windows 11 style start glyph
# -----------------------------------------------------------------------------
icons_install_start_icon() {
  is_true "${USE_START_ICON}" || return 0

  local variant="light"
  [[ "${COLOR_SCHEME,,}" == "dark" ]] && variant="dark"
  local source="${MW_ASSETS_DIR}/icons/${MW_START_ICON_NAME}-${variant}.svg"
  [[ -f "${source}" ]] || source="${MW_ASSETS_DIR}/icons/${MW_START_ICON_NAME}.svg"

  if [[ ! -f "${source}" ]]; then
    log_warn "Start icon asset is missing; keeping the current menu icon"
    return 0
  fi

  if ! icons_svg_renders "${source}"; then
    log_warn "Start icon asset does not render; keeping the current menu icon"
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would install the start icon"; return 0; }

  mkdir -p "${MW_HICOLOR_APPS}"
  local dest="${MW_HICOLOR_APPS}/${MW_START_ICON_NAME}.svg"
  install -m 644 "${source}" "${dest}"
  manifest_add "${dest}"

  if has_cmd gtk-update-icon-cache; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  log_debug "installed start icon (${variant})"
}

# -----------------------------------------------------------------------------
# icons_svg_renders — true when an SVG can actually be rasterised
# Arguments: $1 path
# -----------------------------------------------------------------------------
icons_svg_renders() {
  local file="$1"
  python3 - "${file}" <<'PY' 2>/dev/null
import sys
try:
    import gi
    gi.require_version("GdkPixbuf", "2.0")
    from gi.repository import GdkPixbuf
except Exception:
    sys.exit(0)          # no bindings: do not block the installation
try:
    GdkPixbuf.Pixbuf.new_from_file_at_size(sys.argv[1], 24, 24)
except Exception as error:
    sys.stderr.write(f"{error}\n")
    sys.exit(1)
PY
}

# -----------------------------------------------------------------------------
# icons_refresh_cache — refresh icon caches for the installed themes
# -----------------------------------------------------------------------------
icons_refresh_cache() {
  has_cmd gtk-update-icon-cache || return 0
  is_dry_run && return 0
  local dir
  while IFS= read -r dir; do
    [[ -d "${dir}" ]] || continue
    gtk-update-icon-cache -f -t "${dir}" >/dev/null 2>&1 || true
  done < <(icons_installed_dirs)
  if [[ -d "${HOME}/.local/share/icons/hicolor" ]]; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
  return 0
}

# -----------------------------------------------------------------------------
# icons_apply — apply the icon theme and the menu button icon
# -----------------------------------------------------------------------------
icons_apply() {
  local name
  name="$(icon_variant_name)"
  gset org.cinnamon.desktop.interface icon-theme "${name}"
  gset org.gnome.desktop.interface icon-theme "${name}"

  if is_true "${USE_START_ICON}" && [[ -f "${MW_HICOLOR_APPS}/${MW_START_ICON_NAME}.svg" ]]; then
    gset org.cinnamon app-menu-icon-name "${MW_START_ICON_NAME}"
  fi
  gset org.cinnamon app-menu-label "${MENU_LABEL}"

  log_success "Applied icon theme ${name}"
}

# -----------------------------------------------------------------------------
# icons_remove_files — delete Win11 icons and the start icon
# -----------------------------------------------------------------------------
icons_remove_files() {
  local dir
  while IFS= read -r dir; do
    [[ -n "${dir}" ]] && safe_rm "${dir}"
  done < <(icons_installed_dirs)

  safe_rm "${MW_HICOLOR_APPS}/${MW_START_ICON_NAME}.svg"

  if has_cmd gtk-update-icon-cache && ! is_dry_run; then
    gtk-update-icon-cache -f -t "${HOME}/.local/share/icons/hicolor" >/dev/null 2>&1 || true
  fi
}
