#!/usr/bin/env bash
# =============================================================================
# lib/theme.sh — Fluent GTK / Cinnamon / window border theme
# =============================================================================
# Builds the requested Fluent variant with the upstream installer, into the
# user's ~/.themes only. System themes under /usr are never touched.
# =============================================================================

[[ -n "${MW_LIB_THEME:-}" ]] && return 0
MW_LIB_THEME=1

# -----------------------------------------------------------------------------
# theme_tweak_args — translate configuration into upstream --tweaks arguments
# Prints the arguments, or nothing when no tweak is requested/possible.
# -----------------------------------------------------------------------------
theme_tweak_args() {
  local -a tweaks=()
  is_true "${ROUNDED_CORNERS}"       && tweaks+=(round)
  is_true "${TRANSPARENCY}"          || tweaks+=(solid)
  is_true "${BLUR}"                  && tweaks+=(blur)
  is_true "${NO_WINDOW_BORDERS}"     && tweaks+=(noborder)
  is_true "${SQUARE_WINDOW_BUTTONS}" && tweaks+=(square)
  (( ${#tweaks[@]} == 0 )) && return 0
  printf '%s\n' "${tweaks[@]}"
}

# -----------------------------------------------------------------------------
# theme_needs_sassc — true when the chosen options require a SCSS build
# -----------------------------------------------------------------------------
theme_needs_sassc() {
  local args
  args="$(theme_tweak_args)"
  [[ -n "${args}" ]] && return 0
  [[ "${THEME_ACCENT,,}" != "default" ]] && return 0
  return 1
}

# -----------------------------------------------------------------------------
# theme_installed_variants — list Fluent theme directories currently installed
# -----------------------------------------------------------------------------
theme_installed_variants() {
  find "${MW_THEMES_DIR}" "${HOME}/.local/share/themes" \
    -maxdepth 1 -type d -name 'Fluent*' 2>/dev/null | sort -u || true
}

# -----------------------------------------------------------------------------
# theme_is_present — true when a named theme is installed and usable
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
theme_is_present() {
  local name="$1" dir
  for dir in "${MW_THEMES_DIR}/${name}" "${HOME}/.local/share/themes/${name}"; do
    [[ -f "${dir}/index.theme" && -d "${dir}/cinnamon" && -d "${dir}/gtk-3.0" ]] && return 0
  done
  return 1
}

# -----------------------------------------------------------------------------
# theme_install — download and build the requested Fluent variant
# -----------------------------------------------------------------------------
theme_install() {
  local wanted
  local -a tweak_args=() color_args=() accent_args=()
  local -a tweaks=()

  # Resolve build capabilities before computing the final name
  if theme_needs_sassc; then
    if ! deps_ensure_theme_build true; then
      log_warn "sassc is unavailable — installing the standard Fluent build"
      log_warn "Rounded corners, solid and blur variants require: sudo apt install sassc"
      ui_next_step "Rounded corners, transparency and blur need the SCSS compiler:
    sudo apt install sassc && ./install.sh --force"
      ROUNDED_CORNERS=false
      TRANSPARENCY=true
      BLUR=false
      NO_WINDOW_BORDERS=false
      SQUARE_WINDOW_BUTTONS=false
      if [[ "${THEME_ACCENT,,}" != "default" ]]; then
        log_warn "Accent '${THEME_ACCENT}' needs sassc for GTK; using the default blue accent"
        THEME_ACCENT=default
      fi
    fi
  else
    deps_ensure_theme_build false || true
  fi

  wanted="$(theme_variant_name)"

  if theme_is_present "${wanted}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Theme already installed: ${wanted}"
    theme_record_manifest
    theme_link_libadwaita "${wanted}"
    theme_style_mint_menu "${wanted}"
    theme_style_gtk3_nemo "${wanted}"
    printf '%s' "${wanted}" >"${MW_STATE_DIR}/theme-name" 2>/dev/null || true
    return 0
  fi

  local src
  src="$(fetch_fluent_gtk)" || { log_error "Could not obtain the Fluent GTK theme"; return 1; }

  case "${COLOR_SCHEME,,}" in
    dark) color_args=(-c dark) ;;
    *)    color_args=(-c light) ;;
  esac
  [[ "${THEME_ACCENT,,}" != "default" ]] && accent_args=(-t "${THEME_ACCENT,,}")

  mapfile -t tweaks < <(theme_tweak_args)
  (( ${#tweaks[@]} > 0 )) && tweak_args=(--tweaks "${tweaks[@]}")

  safe_mkdir "${MW_THEMES_DIR}"

  if is_dry_run; then
    log_info "[dry-run] would run: install.sh -d ${MW_THEMES_DIR} -s standard ${color_args[*]} ${accent_args[*]} ${tweak_args[*]}"
    return 0
  fi

  log_info "Building ${wanted} (this can take a minute)"
  if ! ui_spinner_run "Compiling Fluent theme" \
      env -C "${src}" ./install.sh -d "${MW_THEMES_DIR}" -s standard \
        "${color_args[@]}" "${accent_args[@]}" "${tweak_args[@]}"; then
    log_error "The upstream Fluent installer failed (see ${MW_LOG_FILE})"
    return 1
  fi

  if ! theme_is_present "${wanted}"; then
    log_warn "Expected '${wanted}' was not produced; searching for a usable variant"
    local fallback
    fallback="$(theme_resolve_fallback)"
    if [[ -z "${fallback}" ]]; then
      log_error "No usable Fluent theme was installed"
      return 1
    fi
    wanted="${fallback}"
    log_warn "Using '${wanted}' instead"
  fi

  printf '%s' "${wanted}" >"${MW_STATE_DIR}/theme-name"
  theme_record_manifest
  theme_link_libadwaita "${wanted}"
  theme_style_mint_menu "${wanted}"
  theme_style_gtk3_nemo "${wanted}"
  log_success "Theme installed: ${wanted}"
}

# -----------------------------------------------------------------------------
# theme_style_mint_menu — cover Mint's menu applet style classes
#
# Mint's menu applet uses its own "appmenu-*" classes that upstream Fluent does
# not style, so the menu renders with Cinnamon's built-in dark defaults mixed
# into a light theme. A palette-matched block is appended to the cinnamon.css
# that this installer built. Sentinel comments delimit the block: any previous
# version is stripped before the current one is appended, so re-runs stay
# idempotent and upgrades refresh the styles. The file lives inside the theme
# directory we own, so uninstall removes it with the theme and an upstream
# rebuild simply gets the block re-appended.
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
theme_style_mint_menu() {
  local name="$1"
  local scheme="light"
  [[ "${name}" == *-Dark ]] && scheme="dark"

  local override="${MW_ASSETS_DIR}/themes/appmenu-${scheme}.css"
  if [[ ! -f "${override}" ]]; then
    log_warn "Menu style override missing: ${override}"
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would style the Mint menu applet"; return 0; }

  local dir css
  for dir in "${MW_THEMES_DIR}/${name}" "${HOME}/.local/share/themes/${name}"; do
    css="${dir}/cinnamon/cinnamon.css"
    [[ -f "${css}" ]] || continue

    # Taskbar state pills referenced by the stylesheet. They live inside the
    # theme's own assets folder, so uninstall removes them with the theme.
    if [[ -d "${dir}/cinnamon/assets" ]]; then
      cp -f "${MW_ASSETS_DIR}/themes/pill-run-${scheme}.svg" \
        "${dir}/cinnamon/assets/mw-pill-run.svg" 2>/dev/null || true
      cp -f "${MW_ASSETS_DIR}/themes/pill-focus-${scheme}.svg" \
        "${dir}/cinnamon/assets/mw-pill-focus.svg" 2>/dev/null || true
    fi

    if grep -q 'mint-win11 appmenu overrides' "${css}"; then
      if cmp -s <(sed -n '/mint-win11 appmenu overrides -- BEGIN/,/mint-win11 appmenu overrides -- END/p' "${css}") "${override}"; then
        log_debug "menu styles already current in ${name}"
        continue
      fi
      # An older block is present: strip it so the refreshed one lands clean.
      sed -i '/mint-win11 appmenu overrides -- BEGIN/,/mint-win11 appmenu overrides -- END/d' "${css}"
      log_debug "removed outdated menu styles from ${css}"
    fi
    printf '\n' >>"${css}"
    cat "${override}" >>"${css}"
    log_debug "appended menu styles to ${css}"
  done
  return 0
}

# -----------------------------------------------------------------------------
# theme_style_gtk3_nemo — Windows 11 Explorer-like spacing for Nemo (GTK3)
# Idempotent sentinel block in ~/.config/gtk-3.0/gtk.css. Does not replace any
# user CSS outside the mint-win11 markers.
# Arguments: $1 theme name (used to pick light/dark palette)
# -----------------------------------------------------------------------------
theme_style_gtk3_nemo() {
  local name="$1"
  local scheme="light"
  [[ "${name}" == *-Dark || "${COLOR_SCHEME,,}" == "dark" ]] && scheme="dark"

  local override="${MW_ASSETS_DIR}/themes/nemo-explorer-${scheme}.css"
  if [[ ! -f "${override}" ]]; then
    log_warn "Nemo GTK3 override missing: ${override}"
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would style Nemo via gtk-3.0/gtk.css"; return 0; }

  local gtk3="${HOME}/.config/gtk-3.0"
  local css="${gtk3}/gtk.css"
  mkdir -p "${gtk3}"

  if [[ -f "${css}" ]] && grep -q 'mint-win11 gtk3 overrides' "${css}"; then
    if cmp -s <(sed -n '/mint-win11 gtk3 overrides -- BEGIN/,/mint-win11 gtk3 overrides -- END/p' "${css}") "${override}"; then
      log_debug "Nemo GTK3 styles already current"
      return 0
    fi
    sed -i '/mint-win11 gtk3 overrides -- BEGIN/,/mint-win11 gtk3 overrides -- END/d' "${css}"
  fi

  # Ensure the file exists even when the user had no prior gtk.css
  touch "${css}"
  printf '\n' >>"${css}"
  cat "${override}" >>"${css}"
  log_debug "appended Nemo GTK3 styles to ${css}"
  return 0
}

# -----------------------------------------------------------------------------
# theme_unstyle_gtk3_nemo — strip our gtk-3.0 sentinel block on uninstall
# -----------------------------------------------------------------------------
theme_unstyle_gtk3_nemo() {
  local css="${HOME}/.config/gtk-3.0/gtk.css"
  [[ -f "${css}" ]] || return 0
  is_dry_run && return 0
  if grep -q 'mint-win11 gtk3 overrides' "${css}"; then
    sed -i '/mint-win11 gtk3 overrides -- BEGIN/,/mint-win11 gtk3 overrides -- END/d' "${css}"
  fi
  # Remove the file only when it is empty / whitespace after stripping
  if [[ ! -s "${css}" ]] || [[ -z "$(tr -d '[:space:]' <"${css}")" ]]; then
    rm -f "${css}"
  fi
  return 0
}

# -----------------------------------------------------------------------------
# theme_resolve_fallback — closest installed Fluent variant for the scheme
# -----------------------------------------------------------------------------
theme_resolve_fallback() {
  local suffix='-Light'
  [[ "${COLOR_SCHEME,,}" == "dark" ]] && suffix='-Dark'
  local candidate
  candidate="$(find "${MW_THEMES_DIR}" -maxdepth 1 -type d -name "Fluent*${suffix}" 2>/dev/null | sort | head -n1 || true)"
  [[ -n "${candidate}" ]] && basename "${candidate}"
}

# -----------------------------------------------------------------------------
# theme_name — the theme name that should be applied
# -----------------------------------------------------------------------------
theme_name() {
  if [[ -f "${MW_STATE_DIR}/theme-name" ]]; then
    cat "${MW_STATE_DIR}/theme-name"
  else
    theme_variant_name
  fi
}

# -----------------------------------------------------------------------------
# theme_record_manifest — remember every Fluent directory we created
# -----------------------------------------------------------------------------
theme_record_manifest() {
  local dir
  while IFS= read -r dir; do
    [[ -n "${dir}" ]] && manifest_add "${dir}"
  done < <(theme_installed_variants)
}

# -----------------------------------------------------------------------------
# theme_link_libadwaita — make GTK4/libadwaita apps follow the theme
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
theme_link_libadwaita() {
  local name="$1" theme_dir='' candidate

  is_true "${LINK_LIBADWAITA}" || return 0

  for candidate in "${MW_THEMES_DIR}/${name}" "${HOME}/.local/share/themes/${name}"; do
    [[ -d "${candidate}/gtk-4.0" ]] && { theme_dir="${candidate}"; break; }
  done

  if [[ -z "${theme_dir}" ]]; then
    log_debug "no gtk-4.0 directory in ${name}; skipping libadwaita link"
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would link GTK4 theme"; return 0; }

  mkdir -p "${MW_GTK4_DIR}"
  local item
  for item in assets gtk.css gtk-dark.css; do
    if [[ -e "${theme_dir}/gtk-4.0/${item}" ]]; then
      ln -sfn "${theme_dir}/gtk-4.0/${item}" "${MW_GTK4_DIR}/${item}"
      manifest_add "${MW_GTK4_DIR}/${item}"
    fi
  done
  log_debug "linked GTK4 theme from ${name}"
}

# -----------------------------------------------------------------------------
# theme_apply — apply GTK, Cinnamon and window manager themes
# -----------------------------------------------------------------------------
theme_apply() {
  local name
  name="$(theme_name)"

  gset org.cinnamon.desktop.interface gtk-theme "${name}"
  gset org.cinnamon.theme name "${name}"
  gset org.cinnamon.desktop.wm.preferences theme "${name}"
  gset org.cinnamon.desktop.wm.preferences button-layout "${BUTTON_LAYOUT}"

  # Keep GNOME-based apps in sync with the Cinnamon choice
  gset org.gnome.desktop.interface gtk-theme "${name}"
  if [[ "${COLOR_SCHEME,,}" == "dark" ]]; then
    gset org.gnome.desktop.interface color-scheme "prefer-dark"
  else
    gset org.gnome.desktop.interface color-scheme "prefer-light"
  fi

  # Override /etc/gtk-3.0/settings.ini (often Yaru) for apps that read this file.
  theme_write_gtk3_settings_ini "${name}"

  log_success "Applied theme ${name}"
}

# -----------------------------------------------------------------------------
# theme_write_gtk3_settings_ini — user GTK3 settings matching the active scheme
# -----------------------------------------------------------------------------
theme_write_gtk3_settings_ini() {
  local name="$1"
  local prefer="0"
  [[ "${COLOR_SCHEME,,}" == "dark" ]] && prefer="1"
  is_dry_run && return 0
  mkdir -p "${HOME}/.config/gtk-3.0"
  cat >"${HOME}/.config/gtk-3.0/settings.ini" <<EOF
[Settings]
gtk-theme-name = ${name}
gtk-application-prefer-dark-theme = ${prefer}
EOF
}

# -----------------------------------------------------------------------------
# theme_remove_files — delete Fluent themes and our GTK4 links
# -----------------------------------------------------------------------------
theme_remove_files() {
  local dir
  while IFS= read -r dir; do
    [[ -n "${dir}" ]] && safe_rm "${dir}"
  done < <(theme_installed_variants)

  local item target
  for item in assets gtk.css gtk-dark.css; do
    local path="${MW_GTK4_DIR}/${item}"
    [[ -L "${path}" ]] || continue
    target="$(readlink -f "${path}" 2>/dev/null || true)"
    if [[ "${target}" == *"/Fluent"* ]]; then
      safe_rm "${path}"
    fi
  done
  theme_unstyle_gtk3_nemo
  rm -f "${MW_STATE_DIR}/theme-name" 2>/dev/null || true
}
