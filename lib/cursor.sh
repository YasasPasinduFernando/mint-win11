#!/usr/bin/env bash
# =============================================================================
# lib/cursor.sh — Fluent cursor themes
# =============================================================================
# The cursors live inside the Fluent icon repository under cursors/dist and
# cursors/dist-dark. Both variants are installed so switching light/dark later
# does not require another download.
# =============================================================================

[[ -n "${MW_LIB_CURSOR:-}" ]] && return 0
MW_LIB_CURSOR=1

MW_CURSOR_THEMES=(Fluent-cursors Fluent-dark-cursors)

# -----------------------------------------------------------------------------
# cursor_is_present — true when a cursor theme contains real cursor files
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
cursor_is_present() {
  local name="$1" dir
  for dir in "${MW_ICONS_DIR}/${name}" "${HOME}/.icons/${name}"; do
    [[ -d "${dir}/cursors" ]] && compgen -G "${dir}/cursors/*" >/dev/null 2>&1 && return 0
  done
  return 1
}

# -----------------------------------------------------------------------------
# cursor_install — copy both cursor variants into the user icon directory
# -----------------------------------------------------------------------------
cursor_install() {
  local wanted src cursors
  wanted="$(cursor_variant_name)"

  if cursor_is_present "${wanted}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Cursor theme already installed: ${wanted}"
    cursor_record_manifest
    return 0
  fi

  src="$(fetch_fluent_icons)" || { log_error "Could not obtain the Fluent cursors"; return 1; }

  is_dry_run && { log_info "[dry-run] would install cursor themes"; return 0; }

  cursors="${src}/cursors"
  if [[ ! -d "${cursors}/dist" || ! -d "${cursors}/dist-dark" ]]; then
    log_error "Upstream cursor payload is missing (${cursors})"
    return 1
  fi

  safe_mkdir "${MW_ICONS_DIR}"

  local pair
  for pair in "dist:Fluent-cursors" "dist-dark:Fluent-dark-cursors"; do
    local from="${cursors}/${pair%%:*}"
    local to="${MW_ICONS_DIR}/${pair##*:}"
    rm -rf "${to}"
    cp -a "${from}" "${to}"
    cursor_write_index "${to}" "${pair##*:}"
  done

  if ! cursor_is_present "${wanted}"; then
    log_error "Cursor theme '${wanted}' is missing after installation"
    return 1
  fi

  cursor_record_manifest
  log_success "Cursor themes installed"
}

# -----------------------------------------------------------------------------
# cursor_write_index — ensure the theme advertises itself to settings tools
# Arguments: $1 directory, $2 theme name
# -----------------------------------------------------------------------------
cursor_write_index() {
  local dir="$1" name="$2"
  [[ -f "${dir}/index.theme" ]] && return 0
  cat >"${dir}/index.theme" <<EOF
[Icon Theme]
Name=${name}
Comment=Fluent cursor theme
Inherits=Adwaita
EOF
  cat >"${dir}/cursor.theme" <<EOF
[Icon Theme]
Name=${name}
Inherits=${name}
EOF
}

# -----------------------------------------------------------------------------
# cursor_record_manifest — track installed cursor directories
# -----------------------------------------------------------------------------
cursor_record_manifest() {
  local name
  for name in "${MW_CURSOR_THEMES[@]}"; do
    [[ -d "${MW_ICONS_DIR}/${name}" ]] && manifest_add "${MW_ICONS_DIR}/${name}"
  done
  return 0
}

# -----------------------------------------------------------------------------
# cursor_apply — apply the cursor theme and a Windows-like pointer size
# -----------------------------------------------------------------------------
cursor_apply() {
  local name
  name="$(cursor_variant_name)"
  gset org.cinnamon.desktop.interface cursor-theme "${name}"
  gset org.gnome.desktop.interface cursor-theme "${name}"
  gset org.cinnamon.desktop.interface cursor-size 24

  # X11 clients that read the Xcursor resources need the default theme link too
  if ! is_dry_run && [[ -d "${MW_ICONS_DIR}/${name}" ]]; then
    log_debug "cursor theme directory present: ${MW_ICONS_DIR}/${name}"
  fi

  log_success "Applied cursor theme ${name}"
}

# -----------------------------------------------------------------------------
# cursor_remove_files — delete both cursor themes
# -----------------------------------------------------------------------------
cursor_remove_files() {
  local name dir
  for name in "${MW_CURSOR_THEMES[@]}"; do
    for dir in "${MW_ICONS_DIR}/${name}" "${HOME}/.icons/${name}"; do
      [[ -d "${dir}" ]] && safe_rm "${dir}"
    done
  done
  return 0
}
