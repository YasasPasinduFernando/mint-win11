#!/usr/bin/env bash
# =============================================================================
# lib/fonts.sh — typography
# =============================================================================
# Segoe UI is proprietary Microsoft software. This project NEVER downloads it.
# It is copied only when the user already owns a Windows installation that is
# mounted on this machine. Otherwise a high quality free fallback is used.
# =============================================================================

[[ -n "${MW_LIB_FONTS:-}" ]] && return 0
MW_LIB_FONTS=1

# Segoe UI family files as shipped by Windows
MW_SEGOE_FILES=(
  segoeui.ttf segoeuib.ttf segoeuii.ttf segoeuiz.ttf
  segoeuil.ttf segoeuisl.ttf seguisb.ttf seguisbi.ttf
  seguibl.ttf seguibli.ttf seguili.ttf seguisli.ttf
  seguisym.ttf seguiemj.ttf
)

MW_FONTS_SEGOE_READY=0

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
    manifest_add "${MW_FONTS_DIR}"
    return 0
  fi

  if fonts_copy_from_windows; then
    MW_FONTS_SEGOE_READY=1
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
# fonts_copy_from_windows — copy the Segoe UI family from a mounted Windows
# -----------------------------------------------------------------------------
fonts_copy_from_windows() {
  local -a font_dirs=()
  mapfile -t font_dirs < <(fonts_windows_font_dirs)

  (( ${#font_dirs[@]} == 0 )) && return 1
  log_info "Found Windows font directory: ${font_dirs[0]}"

  is_dry_run && { log_info "[dry-run] would import Segoe UI"; return 0; }

  mkdir -p "${MW_FONTS_DIR}"
  local copied=0 dir file found
  for dir in "${font_dirs[@]}"; do
    for file in "${MW_SEGOE_FILES[@]}"; do
      found="$(find "${dir}" -maxdepth 1 -iname "${file}" -type f 2>/dev/null | head -n1 || true)"
      [[ -z "${found}" ]] && continue
      if cp -f "${found}" "${MW_FONTS_DIR}/${file,,}" 2>/dev/null; then
        copied=$(( copied + 1 ))
      fi
    done
    (( copied > 0 )) && break
  done

  if (( copied == 0 )); then
    rmdir "${MW_FONTS_DIR}" 2>/dev/null || true
    return 1
  fi

  # A license reminder travels with the copied files
  cat >"${MW_FONTS_DIR}/README.txt" <<'EOF'
These font files were copied from a Windows installation mounted on this
computer. They remain the property of Microsoft Corporation and are covered by
the Windows licence that came with that installation.

They are used here only on the machine that already holds that licence.
Do not redistribute them. Removing this directory removes the fonts.
EOF

  log_info "Imported ${copied} Segoe UI font file(s)"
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
#
# The output is captured rather than piped into `grep -q`: under `pipefail`
# an early-exiting grep makes fc-list die with SIGPIPE, which would look like
# a genuine failure.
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
# fonts_apply — set interface, titlebar and rendering preferences
# -----------------------------------------------------------------------------
fonts_apply() {
  is_true "${APPLY_FONTS}" || { log_info "Font application skipped (APPLY_FONTS=false)"; return 0; }

  local ui_font title_font
  if (( MW_FONTS_SEGOE_READY )) && fonts_family_available "Segoe UI"; then
    ui_font="Segoe UI 10"
    title_font="Segoe UI Semibold 10"
  else
    ui_font="${FALLBACK_UI_FONT}"
    title_font="${FALLBACK_UI_FONT% *} Bold ${FALLBACK_UI_FONT##* }"
    if ! fonts_family_available "${FALLBACK_UI_FONT% [0-9]*}"; then
      log_warn "Font '${FALLBACK_UI_FONT}' is not installed; keeping the current font"
      return 0
    fi
  fi

  gset org.cinnamon.desktop.interface font-name "${ui_font}"
  gset org.cinnamon.desktop.wm.preferences titlebar-font "${title_font}"
  gset org.cinnamon.desktop.wm.preferences titlebar-uses-system-font "false"

  # Windows renders UI text with subpixel antialiasing and light hinting
  gset org.cinnamon.settings-daemon.plugins.xsettings antialiasing "${FONT_ANTIALIASING}"
  gset org.cinnamon.settings-daemon.plugins.xsettings hinting "${FONT_HINTING}"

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
