#!/usr/bin/env bash
# =============================================================================
# lib/cursor.sh — mouse pointer themes (Fluent fallback + optional Windows import)
# =============================================================================
# Exact Windows 11 cursors are Microsoft property and are NEVER downloaded.
#
# Research (2026): there is no actively maintained FOSS theme that ships the
# real Win11 aero_* assets legally. Converters (win2xcur, ani2xcursor, NekoCurX)
# are maintained; the legal source of Win11 pixels is the user's own
# C:\Windows\Cursors tree.
#
# Pipeline:
#   1. Install Fluent cursors (GPL, Win11 Fluent aesthetic) as baseline.
#   2. If USE_WINDOWS_CURSORS=auto|force and Windows\Cursors is available,
#      convert .cur/.ani with win2xcur (-s shadow) → Win11-cursors and prefer it.
#   3. Register ~/.icons/default + Xresources so X11 apps do not fall back to
#      the distro default (on Mint often Bibata — which reads as "Linux").
# =============================================================================

[[ -n "${MW_LIB_CURSOR:-}" ]] && return 0
MW_LIB_CURSOR=1

MW_CURSOR_THEMES=(Fluent-cursors Fluent-dark-cursors Win11-cursors)
MW_WIN_CURSOR_THEME="Win11-cursors"
MW_CURSOR_DEFAULT_DIR="${HOME}/.icons/default"
MW_CURSOR_XRESOURCES_MARK_BEGIN="# BEGIN mint-win11-cursors"
MW_CURSOR_XRESOURCES_MARK_END="# END mint-win11-cursors"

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
# cursor_size_value — configured pointer size (Windows-like default 32)
# -----------------------------------------------------------------------------
cursor_size_value() {
  local size="${CURSOR_SIZE:-32}"
  [[ "${size}" =~ ^[0-9]+$ ]] || size=32
  (( size < 16 )) && size=16
  (( size > 96 )) && size=96
  printf '%s' "${size}"
}

# -----------------------------------------------------------------------------
# cursor_windows_dirs — locate Windows Cursors directories on mounted volumes
# -----------------------------------------------------------------------------
cursor_windows_dirs() {
  local -a roots=(/media /mnt "/run/media/${USER:-nobody}")
  local depth=6
  [[ "${USE_WINDOWS_CURSORS,,}" == "force" ]] && depth=8
  local root found

  if [[ -n "${WINDOWS_CURSORS_DIR:-}" && -d "${WINDOWS_CURSORS_DIR}" ]]; then
    printf '%s\n' "${WINDOWS_CURSORS_DIR}"
  fi

  for root in "${roots[@]}"; do
    [[ -d "${root}" ]] || continue
    while IFS= read -r found; do
      [[ -n "${found}" ]] && printf '%s\n' "${found}"
    done < <(find "${root}" -maxdepth "${depth}" -type d -ipath '*/Windows/Cursors' 2>/dev/null || true)
    # Loose .cur dumps (copied scheme folders without the Windows parent)
    while IFS= read -r found; do
      [[ -n "${found}" ]] && printf '%s\n' "$(dirname "${found}")"
    done < <(find "${root}" -maxdepth "${depth}" -type f \( -iname 'aero_arrow.cur' -o -iname 'aero_link.cur' \) 2>/dev/null || true)
  done
}

# -----------------------------------------------------------------------------
# cursor_try_mount_ntfs_for_cursors — best-effort udisks mount of large NTFS
# volumes that may contain Windows\Cursors (never forces a password prompt).
# -----------------------------------------------------------------------------
cursor_try_mount_ntfs_for_cursors() {
  local dev mp size_bytes
  [[ "${USE_WINDOWS_CURSORS,,}" == "never" ]] && return 0
  has_cmd lsblk || return 0
  has_cmd udisksctl || return 0

  while IFS= read -r dev; do
    [[ -b "${dev}" ]] || continue
    mp="$(lsblk -no MOUNTPOINT "${dev}" 2>/dev/null | head -1 | tr -d '[:space:]')"
    [[ -n "${mp}" ]] && continue
    size_bytes="$(lsblk -bno SIZE "${dev}" 2>/dev/null | head -1 | tr -d '[:space:]')"
    [[ -n "${size_bytes}" ]] || continue
    # Skip tiny Recovery / OEM partitions (< 8 GiB)
    (( size_bytes < 8589934592 )) && continue
    udisksctl mount -b "${dev}" >/dev/null 2>&1 || true
  done < <(lsblk -pnro NAME,FSTYPE 2>/dev/null | awk '$2 ~ /ntfs|fuseblk/ {print $1}')
}

# -----------------------------------------------------------------------------
# cursor_ensure_win2xcur — install win2xcur into a user-local venv if needed
# -----------------------------------------------------------------------------
cursor_ensure_win2xcur() {
  local venv="${MW_CACHE_DIR}/win2xcur-venv"
  local bin="${venv}/bin/win2xcur"
  local pygetpip="${MW_CACHE_DIR}/get-pip.py"

  if [[ -x "${bin}" ]]; then
    printf '%s' "${bin}"
    return 0
  fi

  is_dry_run && { printf '%s' "${bin}"; return 0; }

  has_cmd python3 || { log_warn "python3 is required to convert Windows cursors"; return 1; }
  has_cmd curl || { log_warn "curl is required to bootstrap win2xcur"; return 1; }

  log_info "Preparing win2xcur (user-local venv) to convert Windows cursors"
  mkdir -p "${MW_CACHE_DIR}"
  rm -rf "${venv}"

  # Mint/Ubuntu often ship python3 without ensurepip (PEP 668). Create the
  # venv without pip, then bootstrap pip with get-pip.py into that venv only.
  if ! python3 -m venv --without-pip "${venv}" >/dev/null 2>&1; then
    if ! python3 -m venv "${venv}" >/dev/null 2>&1; then
      log_warn "Could not create a venv for win2xcur; keeping Fluent cursors"
      return 1
    fi
  fi

  if [[ ! -x "${venv}/bin/pip" ]]; then
    if ! curl -fsSL --retry 3 --retry-delay 2 \
      "https://bootstrap.pypa.io/get-pip.py" -o "${pygetpip}"; then
      log_warn "Could not download get-pip.py; keeping Fluent cursors"
      return 1
    fi
    if ! "${venv}/bin/python" "${pygetpip}" >/dev/null 2>&1; then
      log_warn "pip bootstrap failed in win2xcur venv; keeping Fluent cursors"
      return 1
    fi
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
    [hand2]="pointer link hand pointing_hand hand1"
    [crossed_circle]="not-allowed forbidden no-drop dnd-no-drop"
    [sb_v_double_arrow]="size_ver ns-resize v_double_arrow col-resize n-resize s-resize"
    [sb_h_double_arrow]="size_hor ew-resize h_double_arrow row-resize e-resize w-resize"
    [bottom_left_corner]="size_bdiag nesw-resize sw-resize ne-resize ll_angle"
    [bottom_right_corner]="size_fdiag nwse-resize se-resize nw-resize lr_angle"
    [top_left_corner]="ul_angle"
    [top_right_corner]="ur_angle"
    [fleur]="size_all move all-scroll dnd-move grabbing grab closedhand openhand"
    [crosshair]="cross cross_reverse tcross cell"
    [question_arrow]="help what's_this left_ptr_help context-menu"
    [pencil]="copy draft"
  )

  # Windows file basenames (aero_* / scheme names) → canonical X names
  local -A winmap=(
    [aero_arrow]=left_ptr
    [aero_arrow_xl]=left_ptr
    [aero_arrow_l]=left_ptr
    [aero_working]=left_ptr_watch
    [aero_working_xl]=left_ptr_watch
    [aero_busy]=watch
    [aero_busy_xl]=watch
    [aero_link]=hand2
    [aero_link_xl]=hand2
    [aero_text]=xterm
    [aero_text_xl]=xterm
    [aero_unavail]=crossed_circle
    [aero_unavail_xl]=crossed_circle
    [aero_sizens]=sb_v_double_arrow
    [aero_sizewe]=sb_h_double_arrow
    [aero_sizenesw]=bottom_left_corner
    [aero_sizenwse]=bottom_right_corner
    [aero_move]=fleur
    [aero_cross]=crosshair
    [aero_helpsel]=question_arrow
    [aero_pen]=pencil
    [aero_up]=top_side
    [arrow]=left_ptr
    [arrow_r]=right_ptr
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
    [cross]=crosshair
    [help]=question_arrow
    [up]=top_side
  )

  local src name canon al
  # Normalize filenames to lowercase basenames without extension when needed
  for src in "${dir}"/*; do
    [[ -e "${src}" ]] || continue
    name="$(basename "${src}")"
    name="${name%.*}"
    name="${name,,}"
    if [[ "$(basename "${src}")" != "${name}" && ! -e "${dir}/${name}" ]]; then
      ln -sfn "$(basename "${src}")" "${dir}/${name}" 2>/dev/null || \
        cp -f "${src}" "${dir}/${name}" 2>/dev/null || true
    fi
    canon="${winmap[${name}]:-}"
    if [[ -n "${canon}" && "${canon}" != "${name}" && ! -e "${dir}/${canon}" ]]; then
      ln -sfn "${name}" "${dir}/${canon}" 2>/dev/null || \
        cp -f "${dir}/${name}" "${dir}/${canon}" 2>/dev/null || true
    fi
  done

  # Diagonal corners: if only one diagonal exists, mirror aliases carefully
  if [[ -e "${dir}/bottom_right_corner" && ! -e "${dir}/top_left_corner" ]]; then
    ln -sfn bottom_right_corner "${dir}/top_left_corner" 2>/dev/null || true
  fi
  if [[ -e "${dir}/bottom_left_corner" && ! -e "${dir}/top_right_corner" ]]; then
    ln -sfn bottom_left_corner "${dir}/top_right_corner" 2>/dev/null || true
  fi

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

  cursor_try_mount_ntfs_for_cursors

  local -a dirs=()
  mapfile -t dirs < <(cursor_windows_dirs | awk 'NF && !seen[$0]++')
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

  # Prefer classic Win11 / Aero scheme files when present; otherwise all .cur/.ani
  local f count=0
  while IFS= read -r f; do
    cp -f "${f}" "${work}/in/" 2>/dev/null && count=$(( count + 1 ))
  done < <(
    find "${src}" -maxdepth 1 -type f \( \
      -iname 'aero_*.cur' -o -iname 'aero_*.ani' -o \
      -iname 'arrow.cur' -o -iname 'wait.ani' -o -iname 'appstarting.ani' -o \
      -iname 'ibeam.cur' -o -iname 'hand.cur' -o -iname 'no.cur' -o \
      -iname 'size*.cur' -o -iname 'cross.cur' -o -iname 'help.cur' \
    \) 2>/dev/null || true
  )

  if (( count == 0 )); then
    while IFS= read -r f; do
      cp -f "${f}" "${work}/in/" 2>/dev/null && count=$(( count + 1 ))
    done < <(find "${src}" -maxdepth 1 -type f \( -iname '*.cur' -o -iname '*.ani' \) 2>/dev/null || true)
  fi

  (( count == 0 )) && { log_warn "Windows Cursors folder has no .cur/.ani files"; return 1; }

  # -s replicates the Windows desktop shadow; hotspots/animation delays preserved
  if ! "${converter}" -s "${work}/in"/* -o "${work}/out" >/dev/null 2>&1; then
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
    cursor_import_windows || log_info "Windows cursors unavailable — using Fluent (closest legal FOSS match)"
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
# cursor_register_default — ~/.icons/default so libXcursor does not use Bibata
# Arguments: $1 theme name
# -----------------------------------------------------------------------------
cursor_register_default() {
  local name="$1"
  is_dry_run && return 0

  mkdir -p "${MW_CURSOR_DEFAULT_DIR}"
  cat >"${MW_CURSOR_DEFAULT_DIR}/index.theme" <<EOF
[Icon Theme]
Name=Default
Comment=mint-win11 pointer default (overrides distro Bibata/DMZ fallback)
Inherits=${name}
EOF
  # Some toolkits also read cursor.theme next to index.theme
  cat >"${MW_CURSOR_DEFAULT_DIR}/cursor.theme" <<EOF
[Icon Theme]
Name=Default
Inherits=${name}
EOF
  manifest_add "${MW_CURSOR_DEFAULT_DIR}"
  manifest_add "${MW_CURSOR_DEFAULT_DIR}/index.theme"
  manifest_add "${MW_CURSOR_DEFAULT_DIR}/cursor.theme"
}

# -----------------------------------------------------------------------------
# cursor_apply_xresources — X11 clients that ignore gsettings
# Arguments: $1 theme name, $2 size
# -----------------------------------------------------------------------------
cursor_apply_xresources() {
  local name="$1" size="$2"
  local file="${HOME}/.Xresources"
  local tmp
  is_dry_run && return 0

  tmp="$(mktemp)"
  if [[ -f "${file}" ]]; then
    awk -v b="${MW_CURSOR_XRESOURCES_MARK_BEGIN}" -v e="${MW_CURSOR_XRESOURCES_MARK_END}" '
      $0 == b {skip=1; next}
      $0 == e {skip=0; next}
      !skip {print}
    ' "${file}" >"${tmp}"
  else
    : >"${tmp}"
  fi

  {
    cat "${tmp}"
    printf '\n%s\n' "${MW_CURSOR_XRESOURCES_MARK_BEGIN}"
    printf 'Xcursor.theme: %s\n' "${name}"
    printf 'Xcursor.size: %s\n' "${size}"
    printf '%s\n' "${MW_CURSOR_XRESOURCES_MARK_END}"
  } >"${file}"
  rm -f "${tmp}"

  if has_cmd xrdb && [[ -n "${DISPLAY:-}" ]]; then
    xrdb -merge "${file}" >/dev/null 2>&1 || true
  fi
  # Never add ~/.Xresources to the delete manifest — we only edit a marked block.
}

# -----------------------------------------------------------------------------
# cursor_remove_xresources — strip our marked Xresources block on uninstall
# -----------------------------------------------------------------------------
cursor_remove_xresources() {
  local file="${HOME}/.Xresources"
  local tmp
  [[ -f "${file}" ]] || return 0
  tmp="$(mktemp)"
  awk -v b="${MW_CURSOR_XRESOURCES_MARK_BEGIN}" -v e="${MW_CURSOR_XRESOURCES_MARK_END}" '
    $0 == b {skip=1; next}
    $0 == e {skip=0; next}
    !skip {print}
  ' "${file}" >"${tmp}"
  mv "${tmp}" "${file}"
}

# -----------------------------------------------------------------------------
# cursor_apply — apply the cursor theme and a Windows-like pointer size
# -----------------------------------------------------------------------------
cursor_apply() {
  local name size
  name="$(cursor_active_name)"
  size="$(cursor_size_value)"

  gset org.cinnamon.desktop.interface cursor-theme "${name}"
  gset org.gnome.desktop.interface cursor-theme "${name}"
  gset org.cinnamon.desktop.interface cursor-size "${size}"
  gset org.gnome.desktop.interface cursor-size "${size}"

  cursor_register_default "${name}"
  cursor_apply_xresources "${name}" "${size}"

  # Export for the current installer shell and child processes
  export XCURSOR_THEME="${name}"
  export XCURSOR_SIZE="${size}"

  if ! is_dry_run && [[ -d "${MW_ICONS_DIR}/${name}" ]]; then
    log_debug "cursor theme directory present: ${MW_ICONS_DIR}/${name}"
  fi

  # Nudge Cinnamon to reload pointer assets without a full session restart
  if declare -F detect_cinnamon_running >/dev/null 2>&1 && detect_cinnamon_running; then
    gsettings set org.cinnamon.desktop.interface cursor-size "$((size + 1))" >/dev/null 2>&1 || true
    gsettings set org.cinnamon.desktop.interface cursor-size "${size}" >/dev/null 2>&1 || true
  fi

  log_success "Applied cursor theme ${name} (size ${size})"
}

# -----------------------------------------------------------------------------
# cursor_role_path — resolve a logical role to a file in the active theme
# Arguments: $1 theme, $2 role name
# -----------------------------------------------------------------------------
cursor_role_path() {
  local theme="$1" role="$2" dir
  for dir in "${MW_ICONS_DIR}/${theme}/cursors" "${HOME}/.icons/${theme}/cursors"; do
    if [[ -e "${dir}/${role}" ]]; then
      printf '%s' "${dir}/${role}"
      return 0
    fi
  done
  return 1
}

# -----------------------------------------------------------------------------
# cursor_verify_roles — check Win11-equivalent roles exist in the active theme
# -----------------------------------------------------------------------------
cursor_verify_roles() {
  local theme name missing=0
  theme="$(cursor_active_name)"
  local -a roles=(
    left_ptr xterm watch left_ptr_watch crosshair hand2 fleur
    sb_v_double_arrow sb_h_double_arrow bottom_left_corner bottom_right_corner
    top_left_corner top_right_corner question_arrow crossed_circle
  )

  log_debug "Verifying cursor roles in ${theme}"
  for name in "${roles[@]}"; do
    if cursor_role_path "${theme}" "${name}" >/dev/null; then
      log_debug "cursor role OK: ${name}"
    else
      log_debug "cursor role missing: ${name}"
      missing=$(( missing + 1 ))
    fi
  done

  (( missing == 0 ))
}

# -----------------------------------------------------------------------------
# cursor_remove_files — delete Fluent/Windows cursor themes and defaults
# -----------------------------------------------------------------------------
cursor_remove_files() {
  local name dir
  for name in "${MW_CURSOR_THEMES[@]}"; do
    for dir in "${MW_ICONS_DIR}/${name}" "${HOME}/.icons/${name}"; do
      [[ -d "${dir}" ]] && safe_rm "${dir}"
    done
  done
  if [[ -d "${MW_CURSOR_DEFAULT_DIR}" ]]; then
    safe_rm "${MW_CURSOR_DEFAULT_DIR}/index.theme"
    safe_rm "${MW_CURSOR_DEFAULT_DIR}/cursor.theme"
    rmdir "${MW_CURSOR_DEFAULT_DIR}" 2>/dev/null || true
  fi
  cursor_remove_xresources
  return 0
}
