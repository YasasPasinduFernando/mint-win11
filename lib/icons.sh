#!/usr/bin/env bash
# =============================================================================
# lib/icons.sh — Fluent icon theme and the Windows style start icon
# =============================================================================
# The upstream installer also creates hidden shared base directories
# (.Fluent-base, .Fluent-light-base, .Fluent-dark-base) that the visible themes
# symlink into. They must be tracked, or an uninstall leaves dead data behind.
# =============================================================================

[[ -n "${MW_LIB_ICONS:-}" ]] && return 0
MW_LIB_ICONS=1

: "${MW_START_ICON_NAME:=mint-win11-start}"

# -----------------------------------------------------------------------------
# icons_installed_dirs — every Fluent icon directory, hidden bases included
# -----------------------------------------------------------------------------
icons_installed_dirs() {
  find "${MW_ICONS_DIR}" "${HOME}/.icons" -maxdepth 1 -type d \
    \( -name 'Fluent*' -o -name '.Fluent-*base' \) 2>/dev/null | sort -u || true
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
# icons_install — install the Fluent icon theme for the configured accent
# -----------------------------------------------------------------------------
icons_install() {
  local wanted color src
  wanted="$(icon_variant_name)"
  color="$(icon_color_variant)"

  if icons_is_present "${wanted}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Icon theme already installed: ${wanted}"
    icons_record_manifest
    icons_install_start_icon
    return 0
  fi

  src="$(fetch_fluent_icons)" || { log_error "Could not obtain the Fluent icon theme"; return 1; }

  safe_mkdir "${MW_ICONS_DIR}"

  if is_dry_run; then
    log_info "[dry-run] would install icon theme variant '${color}'"
    return 0
  fi

  if ! ui_spinner_run "Installing Fluent icons (${color})" \
      env -C "${src}" ./install.sh -d "${MW_ICONS_DIR}" "${color}"; then
    log_error "The upstream icon installer failed (see ${MW_LOG_FILE})"
    return 1
  fi

  if ! icons_is_present "${wanted}"; then
    log_error "Icon theme '${wanted}' is missing after installation"
    return 1
  fi

  icons_record_manifest
  icons_install_start_icon
  icons_refresh_cache
  log_success "Icon theme installed: ${wanted}"
}

# -----------------------------------------------------------------------------
# icons_record_manifest — track visible themes and hidden shared bases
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
# A file can be well-formed XML and still be unusable: librsvg rejects invalid
# byte sequences, and GdkPixbuf only recognises SVG from a short prefix, so a
# long leading comment makes the root element invisible to type detection.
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
    [[ -d "${dir}" && "${dir}" != *"/.Fluent"* ]] || continue
    gtk-update-icon-cache -f -t "${dir}" >/dev/null 2>&1 || true
  done < <(icons_installed_dirs)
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
# icons_remove_files — delete Fluent icons, hidden bases and the start icon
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
