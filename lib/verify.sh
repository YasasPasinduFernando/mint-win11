#!/usr/bin/env bash
# =============================================================================
# lib/verify.sh — preflight and postflight verification
# =============================================================================
# Preflight refuses to start when something would obviously fail. Postflight
# proves the desktop is in the intended state and reports anything that is not.
# =============================================================================

[[ -n "${MW_LIB_VERIFY:-}" ]] && return 0
MW_LIB_VERIFY=1

MW_VERIFY_PASSED=0
MW_VERIFY_FAILED=0

# -----------------------------------------------------------------------------
# verify_reset — clear the counters
# -----------------------------------------------------------------------------
verify_reset() {
  MW_VERIFY_PASSED=0
  MW_VERIFY_FAILED=0
}

# -----------------------------------------------------------------------------
# verify_check — record one assertion
# Arguments: $1 description, $2 result (0 = pass)
# -----------------------------------------------------------------------------
verify_check() {
  local description="$1" result="$2"
  if (( result == 0 )); then
    MW_VERIFY_PASSED=$(( MW_VERIFY_PASSED + 1 ))
    log_success "${description}"
    return 0
  fi
  MW_VERIFY_FAILED=$(( MW_VERIFY_FAILED + 1 ))
  log_error "${description}"
  return 1
}

# -----------------------------------------------------------------------------
# verify_setting — assert a gsettings key equals an expected value
# Arguments: $1 schema, $2 key, $3 expected (unquoted), $4 label
# -----------------------------------------------------------------------------
verify_setting() {
  local schema="$1" key="$2" expected="$3" label="$4"
  local actual
  actual="$(gget "${schema}" "${key}")"
  actual="${actual//\'/}"
  if [[ "${actual}" == "${expected}" ]]; then
    verify_check "${label}: ${actual}" 0
    return 0
  fi
  verify_check "${label}: expected '${expected}', found '${actual}'" 1
  return 1
}

# -----------------------------------------------------------------------------
# verify_preflight — everything that must hold before any change is made
# -----------------------------------------------------------------------------
verify_preflight() {
  verify_reset

  verify_check "Writable home directory" \
    "$( [[ -w "${HOME}" ]] && echo 0 || echo 1 )"

  local free_kb
  free_kb="$(df -Pk "${HOME}" 2>/dev/null | awk 'NR==2 {print $4}')"
  if [[ "${free_kb}" =~ ^[0-9]+$ ]] && (( free_kb > 512000 )); then
    verify_check "Free disk space: $(( free_kb / 1024 )) MiB" 0
  else
    verify_check "At least 500 MiB of free space in ${HOME}" 1
  fi

  verify_check "Cinnamon settings schemas present" \
    "$( gkey_exists org.cinnamon.desktop.interface gtk-theme && echo 0 || echo 1 )"
  verify_check "Nemo settings schemas present" \
    "$( gkey_exists org.nemo.preferences default-folder-viewer && echo 0 || echo 1 )"
  verify_check "Theme directory writable (${MW_THEMES_DIR})" \
    "$( mkdir -p "${MW_THEMES_DIR}" 2>/dev/null && [[ -w "${MW_THEMES_DIR}" ]] && echo 0 || echo 1 )"
  verify_check "Icon directory writable (${MW_ICONS_DIR})" \
    "$( mkdir -p "${MW_ICONS_DIR}" 2>/dev/null && [[ -w "${MW_ICONS_DIR}" ]] && echo 0 || echo 1 )"

  if (( MW_VERIFY_FAILED > 0 )); then
    die "${MW_VERIFY_FAILED} preflight check(s) failed; nothing was changed"
  fi
  log_success "Preflight checks passed (${MW_VERIFY_PASSED})"
}

# -----------------------------------------------------------------------------
# verify_files — assert the artefacts exist on disk
# -----------------------------------------------------------------------------
verify_files() {
  local theme icons cursor
  theme="$(theme_name)"
  icons="$(icon_variant_name)"
  cursor="$(cursor_active_name)"

  verify_check "GTK/Cinnamon theme files: ${theme}" \
    "$( theme_is_present "${theme}" && echo 0 || echo 1 )"
  verify_check "Icon theme files: ${icons}" \
    "$( icons_is_present "${icons}" && echo 0 || echo 1 )"
  verify_check "Cursor theme files: ${cursor}" \
    "$( cursor_is_present "${cursor}" && echo 0 || echo 1 )"
  verify_check "Core pointer roles present (${cursor})" \
    "$( cursor_verify_roles && echo 0 || echo 1 )"

  # Window borders come from the metacity part of the theme
  local dir found=1
  for dir in "${MW_THEMES_DIR}/${theme}" "${HOME}/.local/share/themes/${theme}"; do
    [[ -d "${dir}/metacity-1" ]] && { found=0; break; }
  done
  verify_check "Window border theme present" "${found}"

  if [[ "${WALLPAPER_SOURCE}" != "none" ]]; then
    verify_check "Wallpapers available" \
      "$( wallpaper_have_usable && echo 0 || echo 1 )"
  fi
}

# -----------------------------------------------------------------------------
# verify_settings — assert the desktop actually uses what we installed
# -----------------------------------------------------------------------------
verify_settings() {
  local theme icons cursor
  theme="$(theme_name)"
  icons="$(icon_variant_name)"
  cursor="$(cursor_active_name)"

  verify_setting org.cinnamon.desktop.interface gtk-theme    "${theme}"  "GTK theme"
  verify_setting org.cinnamon.theme             name         "${theme}"  "Cinnamon theme"
  verify_setting org.cinnamon.desktop.wm.preferences theme   "${theme}"  "Window borders"
  verify_setting org.cinnamon.desktop.interface icon-theme   "${icons}"  "Icon theme"
  verify_setting org.cinnamon.desktop.interface cursor-theme "${cursor}" "Cursor theme"

  local height
  height="$(gget org.cinnamon panels-height)"
  if [[ "${height}" == *"${PANEL_HEIGHT}"* ]]; then
    verify_check "Panel height: ${PANEL_HEIGHT}px" 0
  else
    verify_check "Panel height: expected ${PANEL_HEIGHT}px, found ${height}" 1
  fi

  local position
  position="$(gget org.cinnamon panels-enabled)"
  if [[ "${position}" == *"${PANEL_POSITION,,}"* ]]; then
    verify_check "Panel position: ${PANEL_POSITION,,}" 0
  else
    verify_check "Panel position: expected ${PANEL_POSITION,,}, found ${position}" 1
  fi

  if is_true "${CENTER_TASKBAR}"; then
    local applets
    applets="$(gget org.cinnamon enabled-applets)"
    # Start may occupy center:0 (Windows 11 layout); the window list just needs
    # to live somewhere in the centre zone.
    if [[ "${applets}" == *":center:"*":grouped-window-list@cinnamon.org:"* \
       || "${applets}" == *":center:"*":window-list@cinnamon.org:"* ]]; then
      verify_check "Window list centered" 0
    else
      verify_check "Window list centered" 1
    fi
  fi

  verify_setting org.nemo.preferences default-folder-viewer "${NEMO_DEFAULT_VIEW}" "Nemo view"
}

# -----------------------------------------------------------------------------
# verify_desktop_health — confirm the session is still functional
# -----------------------------------------------------------------------------
verify_desktop_health() {
  if detect_cinnamon_running; then
    verify_check "Cinnamon session responding on DBus" 0
  else
    # Not fatal: the user may be running the installer from a TTY or over SSH
    log_warn "Cinnamon is not responding on DBus (fine outside a desktop session)"
  fi

  if has_cmd nemo; then
    verify_check "Nemo binary available" 0
  else
    verify_check "Nemo binary available" 1
  fi

  # A broken theme directory is the classic way to end up with a black desktop
  local theme dir
  theme="$(theme_name)"
  for dir in "${MW_THEMES_DIR}/${theme}" "${HOME}/.local/share/themes/${theme}"; do
    [[ -d "${dir}" ]] || continue
    if [[ -f "${dir}/cinnamon/cinnamon.css" ]]; then
      verify_check "Cinnamon stylesheet readable" 0
    else
      verify_check "Cinnamon stylesheet missing in ${theme}" 1
    fi
    break
  done
}

# -----------------------------------------------------------------------------
# verify_postflight — full verification after installation
# Returns non-zero when anything failed.
# -----------------------------------------------------------------------------
verify_postflight() {
  verify_reset
  verify_files
  verify_settings
  verify_desktop_health

  if (( MW_VERIFY_FAILED > 0 )); then
    log_error "${MW_VERIFY_FAILED} verification check(s) failed"
    return 1
  fi
  log_success "All ${MW_VERIFY_PASSED} verification checks passed"
  return 0
}

# -----------------------------------------------------------------------------
# verify_removed — confirm the uninstall left nothing behind
# -----------------------------------------------------------------------------
verify_removed() {
  verify_reset

  local leftovers
  leftovers="$(find "${MW_THEMES_DIR}" "${HOME}/.local/share/themes" "${MW_ICONS_DIR}" "${HOME}/.icons" \
    -maxdepth 1 \( -name 'Fluent*' -o -name '.Fluent-*' -o -name 'Win11*' \) 2>/dev/null | wc -l || true)"
  verify_check "No Fluent/Win11 theme or icon leftovers" "$(( leftovers == 0 ? 0 : 1 ))"

  verify_check "Wallpaper directory removed" \
    "$( [[ ! -d "${MW_WALLPAPER_DIR}" ]] && echo 0 || echo 1 )"
  verify_check "Imported fonts removed" \
    "$( [[ ! -d "${MW_FONTS_DIR}" ]] && echo 0 || echo 1 )"
  verify_check "Start icon removed" \
    "$( [[ ! -f "${MW_HICOLOR_APPS}/${MW_START_ICON_NAME}.svg" ]] && echo 0 || echo 1 )"

  local gtk_theme
  gtk_theme="$(gget org.cinnamon.desktop.interface gtk-theme)"
  gtk_theme="${gtk_theme//\'/}"
  if [[ "${gtk_theme}" == Fluent* ]]; then
    verify_check "GTK theme restored (still ${gtk_theme})" 1
  else
    verify_check "GTK theme restored: ${gtk_theme}" 0
  fi

  (( MW_VERIFY_FAILED == 0 ))
}
