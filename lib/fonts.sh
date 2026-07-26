#!/usr/bin/env bash
# =============================================================================
# lib/fonts.sh — typography
# =============================================================================
# Segoe UI is proprietary Microsoft software. This project NEVER downloads it.
# It is copied only when the user already owns a Windows installation that is
# mounted on this machine. Otherwise a high quality free fallback is used.
#
# Priority when a Windows Fonts directory is present:
#   1. Segoe UI Variable (Windows 11)
#   2. Segoe UI (classic family)
# Segoe Fluent Icons / Segoe MDL2 are imported when found but never set as the
# UI face — they are symbol fonts, not text faces.
# =============================================================================

[[ -n "${MW_LIB_FONTS:-}" ]] && return 0
MW_LIB_FONTS=1

# Classic Segoe UI family files as shipped by Windows
MW_SEGOE_FILES=(
  segoeui.ttf segoeuib.ttf segoeuii.ttf segoeuiz.ttf
  segoeuil.ttf segoeuisl.ttf seguisb.ttf seguisbi.ttf
  seguibl.ttf seguibli.ttf seguili.ttf seguisli.ttf
  seguisym.ttf seguiemj.ttf
)

# Windows 11 variable / icon faces (copied when present; names vary by build)
MW_SEGOE_VARIABLE_GLOBS=(
  'SegoeUI-VF.ttf' 'segoeuivf.ttf' 'SegUIVar.ttf' 'seguivar.ttf'
  'Segoe UI Variable*.ttf' 'SegUI-VF*.ttf'
)
MW_SEGOE_ICON_GLOBS=(
  'SegoeIcons.ttf' 'segoeicons.ttf' 'Segoe Fluent Icons.ttf'
  'segmdl2.ttf' 'SegoeMDL2Assets.ttf'
)

MW_FONTS_SEGOE_READY=0
MW_FONTS_SEGOE_VARIABLE=0

# -----------------------------------------------------------------------------
# fonts_install — obtain fonts according to the configured policy
# -----------------------------------------------------------------------------
fonts_install() {
  case "${INSTALL_FONTS,,}" in
    never)
      log_info "Font import disabled (INSTALL_FONTS=never)"
      return 0
      ;;
    auto|force) ;;
    *) log_warn "Unknown INSTALL_FONTS='${INSTALL_FONTS}', treating as auto" ;;
  esac

  if fonts_segoe_installed; then
    log_info "Segoe UI already imported"
    MW_FONTS_SEGOE_READY=1
    fonts_detect_variable_ready
    manifest_add "${MW_FONTS_DIR}"
    return 0
  fi

  if fonts_copy_from_windows; then
    MW_FONTS_SEGOE_READY=1
    fonts_detect_variable_ready
    fonts_refresh_cache
    manifest_add "${MW_FONTS_DIR}"
    log_success "Segoe UI imported from your Windows installation"
    return 0
  fi

  log_info "No mounted Windows installation with Segoe UI found"
  log_info "Using the free fallback font instead: ${FALLBACK_UI_FONT}"
  ui_next_step "Using ${FALLBACK_UI_FONT} — Segoe UI can only be imported from a
    Windows partition you already own. Mount it and re-run to pick it up."
  return 0
}

# -----------------------------------------------------------------------------
# fonts_segoe_installed — true when Segoe files are already in our font dir
# -----------------------------------------------------------------------------
fonts_segoe_installed() {
  [[ -d "${MW_FONTS_DIR}" ]] && compgen -G "${MW_FONTS_DIR}/segoeui*.ttf" >/dev/null 2>&1
}

# -----------------------------------------------------------------------------
# fonts_detect_variable_ready — set MW_FONTS_SEGOE_VARIABLE when VF files exist
# -----------------------------------------------------------------------------
fonts_detect_variable_ready() {
  MW_FONTS_SEGOE_VARIABLE=0
  [[ -d "${MW_FONTS_DIR}" ]] || return 0
  if compgen -G "${MW_FONTS_DIR}/*[Vv][Ff]*.ttf" >/dev/null 2>&1 \
    || compgen -G "${MW_FONTS_DIR}/*[Vv]ar*.ttf" >/dev/null 2>&1; then
    MW_FONTS_SEGOE_VARIABLE=1
  fi
}

# -----------------------------------------------------------------------------
# fonts_windows_font_dirs — locate Windows font directories on mounted volumes
# -----------------------------------------------------------------------------
fonts_windows_font_dirs() {
  local -a roots=(/media /mnt "/run/media/${USER:-nobody}")
  local depth=6
  [[ "${INSTALL_FONTS,,}" == "force" ]] && depth=8

  local root
  for root in "${roots[@]}"; do
    [[ -d "${root}" ]] || continue
    find "${root}" -maxdepth "${depth}" -type d -ipath '*/Windows/Fonts' 2>/dev/null || true
  done
}

# -----------------------------------------------------------------------------
# fonts_copy_glob — copy matching files; print number copied
# Arguments: $1 source dir, $2 glob
# -----------------------------------------------------------------------------
fonts_copy_glob() {
  local dir="$1" pattern="$2" found base n=0
  while IFS= read -r found; do
    [[ -f "${found}" ]] || continue
    base="$(basename "${found}")"
    if cp -f "${found}" "${MW_FONTS_DIR}/${base}" 2>/dev/null; then
      n=$(( n + 1 ))
    fi
  done < <(find "${dir}" -maxdepth 1 -iname "${pattern}" -type f 2>/dev/null || true)
  printf '%s' "${n}"
}

# -----------------------------------------------------------------------------
# fonts_copy_from_windows — copy Segoe UI (+ Variable / Icons) from Windows
# -----------------------------------------------------------------------------
fonts_copy_from_windows() {
  local -a font_dirs=()
  mapfile -t font_dirs < <(fonts_windows_font_dirs)

  (( ${#font_dirs[@]} == 0 )) && return 1
  log_info "Found Windows font directory: ${font_dirs[0]}"

  is_dry_run && { log_info "[dry-run] would import Segoe UI"; return 0; }

  mkdir -p "${MW_FONTS_DIR}"
  local copied=0 dir file found pattern extra
  for dir in "${font_dirs[@]}"; do
    for file in "${MW_SEGOE_FILES[@]}"; do
      found="$(find "${dir}" -maxdepth 1 -iname "${file}" -type f 2>/dev/null | head -n1 || true)"
      [[ -z "${found}" ]] && continue
      if cp -f "${found}" "${MW_FONTS_DIR}/${file,,}" 2>/dev/null; then
        copied=$(( copied + 1 ))
      fi
    done
    for pattern in "${MW_SEGOE_VARIABLE_GLOBS[@]}" "${MW_SEGOE_ICON_GLOBS[@]}"; do
      extra="$(fonts_copy_glob "${dir}" "${pattern}")"
      copied=$(( copied + extra ))
    done
    (( copied > 0 )) && break
  done

  if (( copied == 0 )); then
    rmdir "${MW_FONTS_DIR}" 2>/dev/null || true
    return 1
  fi

  cat >"${MW_FONTS_DIR}/README.txt" <<'EOF'
These font files were copied from a Windows installation mounted on this
computer. They remain the property of Microsoft Corporation and are covered by
the Windows licence that came with that installation.

They are used here only on the machine that already holds that licence.
Do not redistribute them. Removing this directory removes the fonts.
EOF

  log_info "Imported ${copied} Windows font file(s)"
  return 0
}

# -----------------------------------------------------------------------------
# fonts_refresh_cache — rebuild the user font cache
# -----------------------------------------------------------------------------
fonts_refresh_cache() {
  has_cmd fc-cache || return 0
  is_dry_run && return 0
  fc-cache -f "${MW_FONTS_DIR}" >/dev/null 2>&1 || fc-cache -f >/dev/null 2>&1 || true
}

# -----------------------------------------------------------------------------
# fonts_family_available — true when fontconfig knows a family by exact name
# Arguments: $1 family name
# -----------------------------------------------------------------------------
fonts_family_available() {
  has_cmd fc-list || return 1

  local wanted="${1,,}" families entry
  families="$(fc-list : family 2>/dev/null || true)"
  [[ -n "${families}" ]] || return 1

  while IFS= read -r entry; do
    entry="${entry,,}"
    entry="${entry#"${entry%%[![:space:]]*}"}"
    entry="${entry%"${entry##*[![:space:]]}"}"
    [[ "${entry}" == "${wanted}" ]] && return 0
  done < <(printf '%s\n' "${families}" | tr ',' '\n' || true)

  return 1
}

# -----------------------------------------------------------------------------
# fonts_pick_ui — choose the best legal UI font string (family + size)
# Prints: ui_font|title_font
# -----------------------------------------------------------------------------
fonts_pick_ui() {
  local ui title

  # Prefer Segoe UI Variable Text when the VF face registered with fontconfig
  if (( MW_FONTS_SEGOE_READY )) && fonts_family_available "Segoe UI Variable Text"; then
    ui="Segoe UI Variable Text 10"
    title="Segoe UI Variable Text Semibold 10"
    if ! fonts_family_available "Segoe UI Variable Text Semibold"; then
      title="Segoe UI Variable Text 10"
    fi
    printf '%s|%s' "${ui}" "${title}"
    return 0
  fi

  if (( MW_FONTS_SEGOE_READY )) && fonts_family_available "Segoe UI Variable"; then
    printf '%s|%s' "Segoe UI Variable 10" "Segoe UI Variable 10"
    return 0
  fi

  if (( MW_FONTS_SEGOE_READY )) && fonts_family_available "Segoe UI"; then
    ui="Segoe UI 10"
    title="Segoe UI Semibold 10"
    if ! fonts_family_available "Segoe UI Semibold"; then
      title="Segoe UI Bold 10"
    fi
    printf '%s|%s' "${ui}" "${title}"
    return 0
  fi

  ui="${FALLBACK_UI_FONT}"
  title="${FALLBACK_UI_FONT% *} Bold ${FALLBACK_UI_FONT##* }"
  printf '%s|%s' "${ui}" "${title}"
}

# -----------------------------------------------------------------------------
# fonts_apply_terminal — optional monospace for GNOME Terminal / VTE
# Off by default. Not part of the settings backup component.
# -----------------------------------------------------------------------------
fonts_apply_terminal() {
  is_true "${APPLY_TERMINAL_FONT:-false}" || return 0

  local mono="Cascadia Mono 11"
  if (( MW_FONTS_SEGOE_READY )) && fonts_family_available "Cascadia Mono"; then
    mono="Cascadia Mono 11"
  elif fonts_family_available "Cascadia Code"; then
    mono="Cascadia Code 11"
  elif fonts_family_available "Ubuntu Mono"; then
    mono="Ubuntu Mono 11"
  elif fonts_family_available "Noto Sans Mono"; then
    mono="Noto Sans Mono 11"
  else
    log_info "No suitable monospace font for terminal; skipping"
    return 0
  fi

  # Default GNOME Terminal profile (Mint)
  local profile path
  profile="$(gsettings get org.gnome.Terminal.ProfilesList default 2>/dev/null | tr -d \' || true)"
  [[ -n "${profile}" ]] || return 0
  path="org.gnome.Terminal.Legacy.Profile:/org/gnome/terminal/legacy/profiles:/:${profile}/"
  if gkey_exists "${path}" use-system-font; then
    gset "${path}" use-system-font false
    gset "${path}" font "${mono}"
    log_info "Terminal font set to ${mono} (APPLY_TERMINAL_FONT=true)"
  fi
}

# -----------------------------------------------------------------------------
# fonts_apply — set interface, titlebar, document and rendering preferences
# -----------------------------------------------------------------------------
fonts_apply() {
  is_true "${APPLY_FONTS}" || { log_info "Font application skipped (APPLY_FONTS=false)"; return 0; }

  fonts_detect_variable_ready
  if fonts_segoe_installed; then
    MW_FONTS_SEGOE_READY=1
  fi

  local picked ui_font title_font
  picked="$(fonts_pick_ui)"
  ui_font="${picked%%|*}"
  title_font="${picked##*|}"

  if ! fonts_family_available "${ui_font% [0-9]*}"; then
    # Family string may include "Variable Text" — try the first two words
    local family="${ui_font% [0-9]*}"
    if ! fonts_family_available "${family}"; then
      log_warn "Font '${ui_font}' is not installed; keeping the current font"
      return 0
    fi
  fi

  # Desktop / panel / menus / dialogs / settings (GTK + Cinnamon)
  gset org.cinnamon.desktop.interface font-name "${ui_font}"
  gset org.gnome.desktop.interface font-name "${ui_font}"
  gset org.gnome.desktop.interface document-font-name "${ui_font}"

  # Window titles
  gset org.cinnamon.desktop.wm.preferences titlebar-font "${title_font}"
  gset org.cinnamon.desktop.wm.preferences titlebar-uses-system-font "false"

  # Windows renders UI text with subpixel antialiasing and light hinting
  gset org.cinnamon.settings-daemon.plugins.xsettings antialiasing "${FONT_ANTIALIASING}"
  gset org.cinnamon.settings-daemon.plugins.xsettings hinting "${FONT_HINTING}"

  fonts_apply_terminal

  log_success "Applied interface font: ${ui_font}"
}

# -----------------------------------------------------------------------------
# fonts_remove_files — remove only the fonts this project imported
# -----------------------------------------------------------------------------
fonts_remove_files() {
  [[ -d "${MW_FONTS_DIR}" ]] || return 0
  safe_rm "${MW_FONTS_DIR}"
  fonts_refresh_cache
}
