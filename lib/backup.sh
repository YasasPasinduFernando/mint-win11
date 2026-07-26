#!/usr/bin/env bash
# =============================================================================
# lib/backup.sh — component aware backup and restore engine
# =============================================================================
# A backup "session" is a timestamped directory containing one file per
# component. Components can be restored individually, which makes partial
# recovery and selective rollback possible.
#
#   ~/.local/share/mint-win11/backups/20260725-231500/
#     ├── meta.txt
#     ├── components/interface.keys
#     ├── components/wm.keys
#     ├── dconf/org-cinnamon.dump
#     ├── files/themes/<name>/...
#     └── files/cinnamon-configs/...
#
# Values are stored exactly as `gsettings get` prints them, so restoring is a
# byte-for-byte `gsettings set`.
# =============================================================================

[[ -n "${MW_LIB_BACKUP:-}" ]] && return 0
MW_LIB_BACKUP=1

MW_BACKUP_SESSION=""

# Component definitions: each entry is "schema key"
MW_BK_INTERFACE=(
  "org.cinnamon.desktop.interface gtk-theme"
  "org.cinnamon.desktop.interface icon-theme"
  "org.cinnamon.desktop.interface cursor-theme"
  "org.cinnamon.desktop.interface cursor-size"
  "org.cinnamon.desktop.interface font-name"
  "org.cinnamon.desktop.interface enable-animations"
  "org.cinnamon.desktop.interface clock-show-date"
  "org.cinnamon.desktop.interface clock-show-seconds"
  "org.cinnamon.desktop.interface clock-use-24h"
  "org.cinnamon.desktop.interface gtk-overlay-scrollbars"
  "org.cinnamon.theme name"
  "org.gnome.desktop.interface color-scheme"
  "org.gnome.desktop.interface gtk-theme"
  "org.gnome.desktop.interface icon-theme"
  "org.gnome.desktop.interface cursor-theme"
  "org.gnome.desktop.interface cursor-size"
  "org.cinnamon.settings-daemon.plugins.xsettings antialiasing"
  "org.cinnamon.settings-daemon.plugins.xsettings hinting"
)

MW_BK_WM=(
  "org.cinnamon.desktop.wm.preferences theme"
  "org.cinnamon.desktop.wm.preferences button-layout"
  "org.cinnamon.desktop.wm.preferences titlebar-font"
  "org.cinnamon.desktop.wm.preferences titlebar-uses-system-font"
  "org.cinnamon.desktop.wm.preferences num-workspaces"
  "org.cinnamon.desktop.wm.preferences action-double-click-titlebar"
  "org.cinnamon.muffin attach-modal-dialogs"
  "org.cinnamon.muffin edge-tiling"
  "org.cinnamon.muffin tile-maximize"
  "org.cinnamon.muffin center-new-windows"
  "org.cinnamon.muffin workspace-cycle"
)

MW_BK_PANEL=(
  "org.cinnamon panels-enabled"
  "org.cinnamon panels-height"
  "org.cinnamon panels-autohide"
  "org.cinnamon panels-hide-delay"
  "org.cinnamon panels-show-delay"
  "org.cinnamon panel-zone-icon-sizes"
  "org.cinnamon panel-zone-symbolic-icon-sizes"
  "org.cinnamon panel-zone-text-sizes"
  "org.cinnamon enabled-applets"
  "org.cinnamon app-menu-icon-name"
  "org.cinnamon app-menu-label"
  "org.cinnamon favorite-apps"
  "org.cinnamon panel-edit-mode"
)

MW_BK_EFFECTS=(
  "org.cinnamon desktop-effects"
  "org.cinnamon desktop-effects-close"
  "org.cinnamon desktop-effects-map"
  "org.cinnamon desktop-effects-minimize"
  "org.cinnamon desktop-effects-change-size"
  "org.cinnamon desktop-effects-workspace"
  "org.cinnamon desktop-effects-on-dialogs"
  "org.cinnamon desktop-effects-on-menus"
  "org.cinnamon window-effect-speed"
  "org.cinnamon startup-animation"
  "org.cinnamon alttab-switcher-style"
  "org.cinnamon hotcorner-layout"
  "org.cinnamon number-workspaces"
  "org.cinnamon workspace-expo-view-as-grid"
  "org.cinnamon workspace-osd-visible"
)

MW_BK_BACKGROUND=(
  "org.cinnamon.desktop.background picture-uri"
  "org.cinnamon.desktop.background picture-options"
  "org.cinnamon.desktop.background primary-color"
  "org.cinnamon.desktop.background secondary-color"
  "org.cinnamon.desktop.background.slideshow slideshow-enabled"
)

MW_BK_NEMO=(
  "org.nemo.preferences default-folder-viewer"
  "org.nemo.preferences click-policy"
  "org.nemo.preferences show-hidden-files"
  "org.nemo.preferences default-sort-order"
  "org.nemo.preferences default-sort-in-reverse-order"
  "org.nemo.preferences click-double-parent-folder"
  "org.nemo.preferences show-full-path-titles"
  "org.nemo.preferences show-image-thumbnails"
  "org.nemo.preferences show-directory-item-counts"
  "org.nemo.preferences thumbnail-limit"
  "org.nemo.preferences show-location-entry"
  "org.nemo.preferences quick-renames-with-pause-in-between"
  "org.nemo.preferences date-format"
  "org.nemo.window-state start-with-menu-bar"
  "org.nemo.window-state start-with-sidebar"
  "org.nemo.window-state start-with-status-bar"
  "org.nemo.window-state sidebar-width"
  "org.nemo.window-state side-pane-view"
  "org.nemo.preferences.menu-config selection-menu-open-in-terminal"
  "org.nemo.preferences.menu-config selection-menu-make-link"
  "org.nemo.preferences.menu-config selection-menu-open-as-root"
  "org.nemo.preferences.menu-config selection-menu-duplicate"
  "org.nemo.preferences.menu-config background-menu-create-new-folder"
  "org.nemo.preferences.menu-config background-menu-open-in-terminal"
  "org.nemo.preferences.menu-config background-menu-show-hidden-files"
  "org.nemo.compact-view default-zoom-level"
  "org.nemo.compact-view all-columns-have-same-width"
  "org.nemo.icon-view default-zoom-level"
  "org.nemo.list-view default-zoom-level"
  "org.nemo.desktop show-desktop-icons"
  "org.nemo.desktop computer-icon-visible"
  "org.nemo.desktop home-icon-visible"
  "org.nemo.desktop trash-icon-visible"
  "org.nemo.desktop network-icon-visible"
  "org.nemo.desktop volumes-visible"
)

MW_BK_KEYBINDINGS=(
  "org.cinnamon.desktop.keybindings custom-list"
  "org.cinnamon.desktop.keybindings.media-keys home"
  "org.cinnamon.desktop.keybindings.media-keys www"
  "org.cinnamon.desktop.keybindings.media-keys search"
  "org.cinnamon.desktop.keybindings.media-keys screensaver"
  "org.cinnamon.desktop.keybindings.media-keys terminal"
  "org.cinnamon.desktop.keybindings.wm show-desktop"
  "org.cinnamon.desktop.keybindings.wm panel-run-dialog"
  "org.cinnamon.desktop.keybindings.wm switch-to-workspace-down"
)

# Ordered list of every component this project can back up and restore
MW_BACKUP_COMPONENTS=(interface wm panel effects background nemo keybindings)

# -----------------------------------------------------------------------------
# backup_component_keys — print the "schema key" pairs of a component
# Arguments: $1 component name
# -----------------------------------------------------------------------------
backup_component_keys() {
  case "$1" in
    interface)   printf '%s\n' "${MW_BK_INTERFACE[@]}" ;;
    wm)          printf '%s\n' "${MW_BK_WM[@]}" ;;
    panel)       printf '%s\n' "${MW_BK_PANEL[@]}" ;;
    effects)     printf '%s\n' "${MW_BK_EFFECTS[@]}" ;;
    background)  printf '%s\n' "${MW_BK_BACKGROUND[@]}" ;;
    nemo)        printf '%s\n' "${MW_BK_NEMO[@]}" ;;
    keybindings) printf '%s\n' "${MW_BK_KEYBINDINGS[@]}" ;;
    *)           return 1 ;;
  esac
}

# -----------------------------------------------------------------------------
# backup_current_path — path of the session created by this run (may be empty)
# -----------------------------------------------------------------------------
backup_current_path() { printf '%s' "${MW_BACKUP_SESSION}"; }

# -----------------------------------------------------------------------------
# backup_create — snapshot everything this project can modify
# Sets MW_BACKUP_SESSION and updates the active-backup pointer.
# -----------------------------------------------------------------------------
backup_create() {
  local stamp
  stamp="$(date +%Y%m%d-%H%M%S)"
  local session="${MW_BACKUP_ROOT}/${stamp}"

  if is_dry_run; then
    MW_BACKUP_SESSION="${session}"
    log_info "[dry-run] would create backup ${session}"
    return 0
  fi

  mkdir -p "${session}"/{components,dconf,files,meta}

  local total=$(( ${#MW_BACKUP_COMPONENTS[@]} + 4 ))
  local done_count=0
  local component

  for component in "${MW_BACKUP_COMPONENTS[@]}"; do
    backup_save_component "${session}" "${component}"
    done_count=$(( done_count + 1 ))
    ui_progress "${done_count}" "${total}" "backing up ${component}"
  done

  backup_save_dconf "${session}"
  done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "backing up dconf"

  backup_save_theme_files "${session}"
  done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "backing up theme files"

  backup_save_cinnamon_configs "${session}"
  done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "backing up applet configs"

  backup_save_meta "${session}" "${stamp}"
  done_count=$(( done_count + 1 )); ui_progress "${done_count}" "${total}" "writing metadata"

  printf '%s\n' "${session}" >"${MW_ACTIVE_BACKUP_FILE}"
  MW_BACKUP_SESSION="${session}"
  backup_mark_pristine "${session}"

  backup_prune
  log_success "Backup created: ${session}"
}

# -----------------------------------------------------------------------------
# backup_mark_pristine — remember the snapshot taken before the first install
#
# Re-running the installer snapshots an already converted desktop. Without a
# marker, uninstalling later would faithfully restore... the Windows 11 look.
# The first snapshot is therefore pinned and never overwritten until a full
# uninstall clears it.
# Arguments: $1 session path
# -----------------------------------------------------------------------------
backup_mark_pristine() {
  local session="$1"
  local pointer="${MW_STATE_DIR}/pristine-backup"

  if [[ -f "${pointer}" ]]; then
    local existing
    existing="$(<"${pointer}")"
    [[ -d "${existing}" ]] && return 0      # still valid, keep it
  fi

  mkdir -p "${MW_STATE_DIR}"
  printf '%s\n' "${session}" >"${pointer}"
  log_debug "pristine backup pinned: ${session}"
}

# -----------------------------------------------------------------------------
# backup_pristine_path — the pinned pre-installation snapshot, if any
# -----------------------------------------------------------------------------
backup_pristine_path() {
  local pointer="${MW_STATE_DIR}/pristine-backup"
  [[ -f "${pointer}" ]] || return 1
  local path
  path="$(<"${pointer}")"
  [[ -d "${path}" ]] || return 1
  printf '%s' "${path}"
}

# -----------------------------------------------------------------------------
# backup_clear_pristine — forget the pin after a full uninstall
# -----------------------------------------------------------------------------
backup_clear_pristine() {
  is_dry_run && return 0
  rm -f "${MW_STATE_DIR}/pristine-backup"
}

# -----------------------------------------------------------------------------
# backup_save_component — store every key of one component
# Arguments: $1 session, $2 component
# -----------------------------------------------------------------------------
backup_save_component() {
  local session="$1" component="$2"
  local out="${session}/components/${component}.keys"
  local pair schema key value

  : >"${out}"
  while IFS= read -r pair; do
    [[ -z "${pair}" ]] && continue
    schema="${pair%% *}"
    key="${pair#* }"
    gkey_exists "${schema}" "${key}" || continue
    value="$(gget "${schema}" "${key}")"
    [[ -z "${value}" ]] && continue
    printf '%s\t%s\t%s\n' "${schema}" "${key}" "${value}" >>"${out}"
  done < <(backup_component_keys "${component}")

  log_debug "backed up component ${component} ($(wc -l <"${out}") keys)"
}

# -----------------------------------------------------------------------------
# backup_save_dconf — full dconf dumps as a safety net beyond known keys
# -----------------------------------------------------------------------------
backup_save_dconf() {
  local session="$1"
  dconf dump /org/cinnamon/ >"${session}/dconf/org-cinnamon.dump" 2>/dev/null || true
  dconf dump /org/nemo/     >"${session}/dconf/org-nemo.dump" 2>/dev/null || true
  dconf dump /org/gnome/desktop/interface/ >"${session}/dconf/gnome-interface.dump" 2>/dev/null || true
  dconf dump /org/cinnamon/desktop/keybindings/ >"${session}/dconf/keybindings.dump" 2>/dev/null || true
}

# -----------------------------------------------------------------------------
# backup_save_theme_files — copy the currently active user themes and icons
# System themes under /usr are never copied: they cannot be damaged by us.
# -----------------------------------------------------------------------------
backup_save_theme_files() {
  local session="$1"
  local dest="${session}/files"
  mkdir -p "${dest}/themes" "${dest}/icons" "${dest}/gtk4"

  local names=()
  local value
  for value in \
    "$(gget org.cinnamon.desktop.interface gtk-theme)" \
    "$(gget org.cinnamon.theme name)" \
    "$(gget org.cinnamon.desktop.wm.preferences theme)"
  do
    value="${value//\'/}"
    [[ -n "${value}" ]] && names+=("${value}")
  done

  local name dir
  for name in "${names[@]}"; do
    for dir in "${MW_THEMES_DIR}/${name}" "${HOME}/.local/share/themes/${name}"; do
      if [[ -d "${dir}" ]]; then
        rsync -a --exclude '.git' "${dir}" "${dest}/themes/" 2>/dev/null || true
      fi
    done
  done

  for value in \
    "$(gget org.cinnamon.desktop.interface icon-theme)" \
    "$(gget org.cinnamon.desktop.interface cursor-theme)"
  do
    value="${value//\'/}"
    [[ -z "${value}" ]] && continue
    for dir in "${MW_ICONS_DIR}/${value}" "${HOME}/.icons/${value}"; do
      if [[ -d "${dir}" ]]; then
        rsync -a "${dir}" "${dest}/icons/" 2>/dev/null || true
      fi
    done
  done

  if [[ -d "${MW_GTK4_DIR}" ]]; then
    rsync -a "${MW_GTK4_DIR}/" "${dest}/gtk4/" 2>/dev/null || true
  fi

  # Record the wallpaper file itself so it survives even if the user deletes it
  local uri
  uri="$(gget org.cinnamon.desktop.background picture-uri)"
  uri="${uri//\'/}"
  if [[ "${uri}" == file://* ]]; then
    local path="${uri#file://}"
    path="$(printf '%b' "${path//%/\\x}")"
    if [[ -f "${path}" ]]; then
      mkdir -p "${dest}/wallpaper"
      cp -a "${path}" "${dest}/wallpaper/" 2>/dev/null || true
    fi
  fi
}

# Applet settings location on Cinnamon 6.x (the ~/.cinnamon path is legacy)
MW_SPICES_DIR="${MW_SPICES_DIR:-${HOME}/.config/cinnamon/spices}"

# -----------------------------------------------------------------------------
# backup_save_cinnamon_configs — applet/desklet configuration JSON
# Also records which files existed, so restore can delete files we created.
# -----------------------------------------------------------------------------
backup_save_cinnamon_configs() {
  local session="$1"
  local dest="${session}/files/spices"
  local inventory="${session}/meta/spices.list"

  mkdir -p "${dest}"
  : >"${inventory}"

  if [[ -d "${MW_SPICES_DIR}" ]]; then
    rsync -a "${MW_SPICES_DIR}/" "${dest}/" 2>/dev/null || true
    ( cd "${MW_SPICES_DIR}" && find . -type f -name '*.json' | sort ) >"${inventory}" 2>/dev/null || true
    log_debug "backed up $(wc -l <"${inventory}") applet config file(s)"
  fi

  # Legacy path, still used by very old third party applets
  if [[ -d "${HOME}/.cinnamon/configs" ]]; then
    mkdir -p "${session}/files/legacy-configs"
    rsync -a "${HOME}/.cinnamon/configs/" "${session}/files/legacy-configs/" 2>/dev/null || true
  fi
}

# -----------------------------------------------------------------------------
# backup_save_meta — session metadata
# -----------------------------------------------------------------------------
backup_save_meta() {
  local session="$1" stamp="$2"
  cat >"${session}/meta/info.txt" <<EOF
timestamp=${stamp}
created_at=$(date -Iseconds)
tool_version=${MW_VERSION}
user=${USER:-unknown}
host=$(uname -n)
os=${MW_OS_PRETTY:-unknown}
cinnamon=${MW_CINNAMON_VERSION:-unknown}
components=${MW_BACKUP_COMPONENTS[*]}
EOF
}

# -----------------------------------------------------------------------------
# backup_list — print available sessions, newest first
# -----------------------------------------------------------------------------
backup_list() {
  [[ -d "${MW_BACKUP_ROOT}" ]] || return 0
  find "${MW_BACKUP_ROOT}" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' 2>/dev/null | sort -r || true
}

# -----------------------------------------------------------------------------
# backup_resolve — session to restore when undoing the installation
# Prefers the pinned pre-installation snapshot, so uninstalling returns the
# desktop the user actually started with, not an intermediate state.
# Arguments: $1 optional timestamp
# -----------------------------------------------------------------------------
backup_resolve() {
  local wanted="${1:-}"

  if [[ -n "${wanted}" ]]; then
    local path="${MW_BACKUP_ROOT}/${wanted}"
    [[ -d "${path}" ]] || return 1
    printf '%s' "${path}"
    return 0
  fi

  local pristine
  if pristine="$(backup_pristine_path)"; then
    printf '%s' "${pristine}"
    return 0
  fi

  backup_resolve_latest
}

# -----------------------------------------------------------------------------
# backup_resolve_latest — the snapshot taken by the most recent run
# This is what a rollback needs: undo *this* run, not the whole installation.
# -----------------------------------------------------------------------------
backup_resolve_latest() {
  if [[ -n "${MW_BACKUP_SESSION}" && -d "${MW_BACKUP_SESSION}" ]]; then
    printf '%s' "${MW_BACKUP_SESSION}"
    return 0
  fi

  if [[ -f "${MW_ACTIVE_BACKUP_FILE}" ]]; then
    local active
    active="$(<"${MW_ACTIVE_BACKUP_FILE}")"
    if [[ -d "${active}" ]]; then
      printf '%s' "${active}"
      return 0
    fi
  fi

  local newest
  newest="$(backup_list | head -n1)"
  [[ -n "${newest}" ]] || return 1
  printf '%s' "${MW_BACKUP_ROOT}/${newest}"
}

# -----------------------------------------------------------------------------
# backup_restore_component — replay one component's stored keys
# Arguments: $1 session path, $2 component name
# -----------------------------------------------------------------------------
backup_restore_component() {
  local session="$1" component="$2"
  local file="${session}/components/${component}.keys"

  if [[ ! -f "${file}" ]]; then
    log_warn "Backup has no '${component}' component"
    return 1
  fi

  local restored=0 failed=0
  local schema key value
  local saved=$'\n'
  while IFS=$'\t' read -r schema key value; do
    [[ -z "${schema}" || -z "${key}" ]] && continue
    saved+="${schema} ${key}"$'\n'
    gkey_exists "${schema}" "${key}" || continue
    if is_dry_run; then
      log_debug "[dry-run] restore ${schema} ${key} = ${value}"
      restored=$(( restored + 1 ))
      continue
    fi
    if gsettings set "${schema}" "${key}" "${value}" 2>/dev/null; then
      restored=$(( restored + 1 ))
    else
      failed=$(( failed + 1 ))
      log_debug "restore failed: ${schema} ${key} = ${value}"
    fi
  done <"${file}"

  # Keys this version manages that an older snapshot never captured are reset
  # to their schema defaults. Without this, upgrading the pack and then
  # uninstalling with a pre-upgrade snapshot would leave the newer tweaks
  # behind.
  local pair
  while IFS= read -r pair; do
    [[ -z "${pair}" ]] && continue
    [[ "${saved}" == *$'\n'"${pair}"$'\n'* ]] && continue
    schema="${pair%% *}"
    key="${pair#* }"
    gkey_exists "${schema}" "${key}" || continue
    if is_dry_run; then
      log_debug "[dry-run] reset ${schema} ${key} (not in snapshot)"
      continue
    fi
    gsettings reset "${schema}" "${key}" 2>/dev/null || true
    log_debug "reset ${schema} ${key} (not in snapshot)"
  done < <(backup_component_keys "${component}")

  if (( failed > 0 )); then
    log_warn "Restored ${component}: ${restored} key(s), ${failed} failed"
  else
    log_success "Restored ${component} (${restored} keys)"
  fi
  return 0
}

# -----------------------------------------------------------------------------
# backup_restore_cinnamon_configs — put applet settings back exactly as found
# Files that did not exist before are deleted again.
# -----------------------------------------------------------------------------
backup_restore_cinnamon_configs() {
  local session="$1"
  local src="${session}/files/spices"
  local inventory="${session}/meta/spices.list"
  local live="${MW_SPICES_DIR}"

  [[ -d "${src}" ]] || return 0
  is_dry_run && { log_info "[dry-run] would restore applet configs"; return 0; }

  # Remove config files that only exist because of us
  if [[ -f "${inventory}" && -d "${live}" ]]; then
    local current relative
    while IFS= read -r current; do
      relative="${current#"${live}/"}"
      if ! grep -Fxq "./${relative}" "${inventory}" 2>/dev/null; then
        rm -f "${current}"
        log_debug "removed applet config created by us: ${relative}"
      fi
    done < <(find "${live}" -type f -name '*.json' 2>/dev/null || true)
  fi

  if compgen -G "${src}/*" >/dev/null 2>&1; then
    mkdir -p "${live}"
    rsync -a "${src}/" "${live}/" 2>/dev/null || true
    backup_reload_applets
    log_success "Restored applet configuration"
  fi
}

# -----------------------------------------------------------------------------
# backup_reload_applets — make a running Cinnamon re-read every applet config
# Cinnamon's remoteUpdate() re-reads the whole settings file, so the key name
# passed here is irrelevant; only the notification matters.
# -----------------------------------------------------------------------------
backup_reload_applets() {
  has_cmd cinnamon-dbus-command || return 0
  detect_cinnamon_running || return 0

  local file uuid instance
  while IFS= read -r file; do
    [[ -n "${file}" ]] || continue
    instance="$(basename "${file}" .json)"
    uuid="$(basename "$(dirname "${file}")")"
    timeout 6 cinnamon-dbus-command updateSetting \
      "${uuid}" "${instance}" "reload" "0" >/dev/null 2>&1 || true
  done < <(find "${MW_SPICES_DIR}" -mindepth 2 -maxdepth 2 -name '*.json' 2>/dev/null || true)
  log_debug "asked Cinnamon to reload applet settings"
}

# -----------------------------------------------------------------------------
# backup_restore — restore all components (and optionally the dconf dumps)
# Arguments: $1 session path, $2 optional single component name
# -----------------------------------------------------------------------------
backup_restore() {
  local session="$1"
  local only="${2:-}"

  [[ -d "${session}" ]] || { log_error "Backup not found: ${session}"; return 1; }
  log_info "Restoring from $(basename "${session}")"

  if [[ -n "${only}" ]]; then
    backup_restore_component "${session}" "${only}"
    [[ "${only}" == "panel" ]] && backup_restore_cinnamon_configs "${session}"
    return 0
  fi

  local component total=${#MW_BACKUP_COMPONENTS[@]} idx=0
  for component in "${MW_BACKUP_COMPONENTS[@]}"; do
    backup_restore_component "${session}" "${component}" || true
    idx=$(( idx + 1 ))
    log_debug "restore progress ${idx}/${total}"
  done

  backup_restore_cinnamon_configs "${session}"
  return 0
}

# -----------------------------------------------------------------------------
# backup_prune — keep only the newest MAX_BACKUPS sessions
# The pinned pre-installation snapshot is exempt: it is the only route back to
# the user's original desktop and must outlive any number of re-runs.
# -----------------------------------------------------------------------------
backup_prune() {
  local keep="${MAX_BACKUPS:-10}"
  (( keep <= 0 )) && return 0

  local -a sessions=()
  mapfile -t sessions < <(backup_list)
  (( ${#sessions[@]} <= keep )) && return 0

  local pristine=""
  pristine="$(backup_pristine_path 2>/dev/null || true)"
  pristine="${pristine##*/}"

  local index=0 name
  for name in "${sessions[@]}"; do
    index=$(( index + 1 ))
    (( index <= keep )) && continue
    [[ -n "${pristine}" && "${name}" == "${pristine}" ]] && continue
    rm -rf "${MW_BACKUP_ROOT:?}/${name}"
    log_debug "pruned old backup ${name}"
  done
}
