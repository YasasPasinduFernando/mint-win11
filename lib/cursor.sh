#!/usr/bin/env bash
# =============================================================================
# lib/cursor.sh — cursor themes (Fluent fallback + optional Windows import)
# =============================================================================
# Default: Fluent cursors from the Fluent icon repository.
# Optional: when a mounted Windows installation provides C:\Windows\Cursors and
# USE_WINDOWS_CURSORS is auto/force, convert those .cur/.ani files with
# win2xcur (user-local venv) into an Xcursor theme named Win11-cursors.
# Microsoft cursors are NEVER downloaded.
# =============================================================================

[[ -n "${MW_LIB_CURSOR:-}" ]] && return 0
MW_LIB_CURSOR=1

MW_CURSOR_THEMES=(Fluent-cursors Fluent-dark-cursors Win11-cursors)
MW_WIN_CURSOR_THEME="Win11-cursors"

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
# cursor_windows_dirs — locate Windows Cursors directories on mounted volumes
# -----------------------------------------------------------------------------
cursor_windows_dirs() {
  local -a roots=(/media /mnt "/run/media/${USER:-nobody}")
  local depth=6
  [[ "${USE_WINDOWS_CURSORS,,}" == "force" ]] && depth=8
  local root
  for root in "${roots[@]}"; do
    [[ -d "${root}" ]] || continue
    find "${root}" -maxdepth "${depth}" -type d -ipath '*/Windows/Cursors' 2>/dev/null || true
  done
}

# -----------------------------------------------------------------------------
# cursor_ensure_win2xcur — install win2xcur into a user-local venv if needed
# -----------------------------------------------------------------------------
cursor_ensure_win2xcur() {
  local venv="${MW_CACHE_DIR}/win2xcur-venv"
  local bin="${venv}/bin/win2xcur"

  if [[ -x "${bin}" ]]; then
    printf '%s' "${bin}"
    return 0
  fi

  is_dry_run && { printf '%s' "${bin}"; return 0; }

  has_cmd python3 || { log_warn "python3 is required to convert Windows cursors"; return 1; }

  log_info "Preparing win2xcur (user-local venv) to convert Windows cursors"
  mkdir -p "${MW_CACHE_DIR}"
  if ! python3 -m venv "${venv}" >/dev/null 2>&1; then
    log_warn "Could not create a venv for win2xcur; keeping Fluent cursors"
    return 1
  fi
  if ! "${venv}/bin/pip" install -q --upgrade pip >/dev/null 2>&1; then
    log_warn "pip upgrade failed in win2xcur venv"
  fi
  if ! "${venv}/bin/pip" install -q 'win2xcur>=0.2.0' >/dev/null 2>&1; then
    log_warn "win2xcur install failed; keeping Fluent cursors"
    return 1
  fi
  [[ -x "${bin}" ]] || return 1
  printf '%s' "${bin}"
}

# -----------------------------------------------------------------------------
# cursor_link_x11_aliases — standard Xcursor name aliases for Win11 pointers
# Arguments: $1 cursors directory
# -----------------------------------------------------------------------------
cursor_link_x11_aliases() {
  local dir="$1"
  [[ -d "${dir}" ]] || return 0

  # Map converted basenames → the X11 names toolkits expect
  local -A aliases=(
    [left_ptr]="default arrow"
    [left_ptr_watch]="progress half-busy"
    [watch]="wait"
    [xterm]="text ibeam"
    [hand2]="pointer link hand"
    [crossed_circle]="not-allowed forbidden no-drop"
    [sb_v_double_arrow]="size_ver ns-resize v_double_arrow"
    [sb_h_double_arrow]="size_hor ew-resize h_double_arrow"
    [bottom_left_corner]="size_bdiag nesw-resize"
    [bottom_right_corner]="size_fdiag nwse-resize"
    [fleur]="size_all move all-scroll"
    [crosshair]="cross cross_reverse tcross"
    [question_arrow]="help what's_this"
    [pencil]="copy"
  )

  # Windows aero_* → canonical X names (after win2xcur keeps the basename)
  local -A winmap=(
    [aero_arrow]=left_ptr
    [aero_working]=left_ptr_watch
    [aero_busy]=watch
    [aero_link]=hand2
    [aero_text]=xterm
    [aero_unavail]=crossed_circle
    [aero_sizens]=sb_v_double_arrow
    [aero_sizewe]=sb_h_double_arrow
    [aero_sizenesw]=bottom_left_corner
    [aero_sizenwse]=bottom_right_corner
    [aero_move]=fleur
    [aero_cross]=crosshair
    [aero_helpsel]=question_arrow
    [aero_pen]=pencil
    [arrow]=left_ptr
    [wait]=watch
    [appstarting]=left_ptr_watch
    [no]=crossed_circle
    [ibeam]=xterm
    [hand]=hand2
    [size_ns]=sb_v_double_arrow
    [size_we]=sb_h_double_arrow
    [size_nwse]=bottom_right_corner
    [size_nesw]=bottom_left_corner
    [sizeall]=fleur
  )

  local src dst name canon al
  for src in "${dir}"/*; do
    [[ -f "${src}" ]] || continue
    name="$(basename "${src}")"
    name="${name%.*}"
    name="${name,,}"
    canon="${winmap[${name}]:-}"
    if [[ -n "${canon}" && "${canon}" != "${name}" && ! -e "${dir}/${canon}" ]]; then
      ln -sfn "${name}" "${dir}/${canon}" 2>/dev/null || \
        cp -f "${src}" "${dir}/${canon}" 2>/dev/null || true
    fi
  done

  for name in "${!aliases[@]}"; do
    [[ -e "${dir}/${name}" ]] || continue
    for al in ${aliases[${name}]}; do
      [[ -e "${dir}/${al}" ]] && continue
      ln -sfn "${name}" "${dir}/${al}" 2>/dev/null || true
    done
  done
}

# -----------------------------------------------------------------------------
# cursor_import_windows — convert mounted Windows cursors → Win11-cursors
# -----------------------------------------------------------------------------
cursor_import_windows() {
  case "${USE_WINDOWS_CURSORS,,}" in
    never) return 1 ;;
    auto|force|"") ;;
    *) log_warn "Unknown USE_WINDOWS_CURSORS='${USE_WINDOWS_CURSORS}', treating as auto" ;;
  esac

  if cursor_is_present "${MW_WIN_CURSOR_THEME}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Windows cursor theme already installed: ${MW_WIN_CURSOR_THEME}"
    return 0
  fi

  local -a dirs=()
  mapfile -t dirs < <(cursor_windows_dirs)
  (( ${#dirs[@]} == 0 )) && return 1

  local src="${dirs[0]}"
  log_info "Found Windows cursors: ${src}"

  local converter
  converter="$(cursor_ensure_win2xcur)" || return 1

  is_dry_run && { log_info "[dry-run] would convert Windows cursors with win2xcur"; return 0; }

  local dest="${MW_ICONS_DIR}/${MW_WIN_CURSOR_THEME}"
  local work="${MW_CACHE_DIR}/win-cursors-build"
  rm -rf "${work}"
  mkdir -p "${work}/in" "${work}/out" "${dest}/cursors"

  # Copy only .cur / .ani (skip .ini scheme files)
  local f count=0
  while IFS= read -r f; do
    cp -f "${f}" "${work}/in/" 2>/dev/null && count=$(( count + 1 ))
  done < <(find "${src}" -maxdepth 1 -type f \( -iname '*.cur' -o -iname '*.ani' \) 2>/dev/null || true)

  (( count == 0 )) && { log_warn "Windows Cursors folder has no .cur/.ani files"; return 1; }

  if ! "${converter}" "${work}/in"/* -o "${work}/out" >/dev/null 2>&1; then
    log_warn "win2xcur conversion failed; keeping Fluent cursors"
    return 1
  fi

  rm -rf "${dest}/cursors"
  mkdir -p "${dest}/cursors"
  cp -a "${work}/out"/. "${dest}/cursors/" 2>/dev/null || true
  cursor_link_x11_aliases "${dest}/cursors"

  cat >"${dest}/index.theme" <<EOF
[Icon Theme]
Name=${MW_WIN_CURSOR_THEME}
Comment=Windows cursors converted locally with win2xcur (not redistributed)
Inherits=Fluent-cursors,Adwaita
EOF
  cat >"${dest}/cursor.theme" <<EOF
[Icon Theme]
Name=${MW_WIN_CURSOR_THEME}
Inherits=${MW_WIN_CURSOR_THEME}
EOF
  cat >"${dest}/README.txt" <<'EOF'
These cursor files were converted from a Windows installation mounted on this
computer using win2xcur. They remain Microsoft property under your Windows
licence. Do not redistribute. Fluent cursors remain the fallback.
EOF

  if ! cursor_is_present "${MW_WIN_CURSOR_THEME}"; then
    log_warn "Windows cursor theme incomplete after conversion"
    return 1
  fi

  manifest_add "${dest}"
  log_success "Windows cursors converted → ${MW_WIN_CURSOR_THEME}"
  return 0
}

# -----------------------------------------------------------------------------
# cursor_install — Fluent cursors + optional Windows conversion
# -----------------------------------------------------------------------------
cursor_install() {
  local wanted src cursors
  wanted="$(cursor_variant_name)"

  # Always ensure Fluent is present (fallback + Inherits target)
  if cursor_is_present "${wanted}" && ! is_true "${FORCE_REAPPLY}"; then
    log_info "Cursor theme already installed: ${wanted}"
  else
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
    log_success "Cursor themes installed"
  fi

  # Best-effort Windows import; never fails the install
  if [[ "${USE_WINDOWS_CURSORS,,}" != "never" ]]; then
    cursor_import_windows || log_info "Windows cursors unavailable — using Fluent"
  fi

  cursor_record_manifest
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
# cursor_active_name — theme actually applied (Windows when present + allowed)
# -----------------------------------------------------------------------------
cursor_active_name() {
  if [[ "${USE_WINDOWS_CURSORS,,}" != "never" ]] \
    && cursor_is_present "${MW_WIN_CURSOR_THEME}"; then
    printf '%s' "${MW_WIN_CURSOR_THEME}"
  else
    cursor_variant_name
  fi
}

# -----------------------------------------------------------------------------
# cursor_apply — apply the cursor theme and a Windows-like pointer size
# -----------------------------------------------------------------------------
cursor_apply() {
  local name
  name="$(cursor_active_name)"
  gset org.cinnamon.desktop.interface cursor-theme "${name}"
  gset org.gnome.desktop.interface cursor-theme "${name}"
  gset org.cinnamon.desktop.interface cursor-size 24

  if ! is_dry_run && [[ -d "${MW_ICONS_DIR}/${name}" ]]; then
    log_debug "cursor theme directory present: ${MW_ICONS_DIR}/${name}"
  fi

  log_success "Applied cursor theme ${name}"
}

# -----------------------------------------------------------------------------
# cursor_remove_files — delete Fluent and converted Windows cursor themes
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
