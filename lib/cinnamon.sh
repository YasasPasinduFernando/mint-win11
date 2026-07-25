#!/usr/bin/env bash
# =============================================================================
# lib/cinnamon.sh — desktop behavior, effects, workspaces and shortcuts
# =============================================================================
# Everything here is a gsettings change that Cinnamon picks up live, so the
# session is never restarted and the desktop cannot be left broken.
# =============================================================================

[[ -n "${MW_LIB_CINNAMON:-}" ]] && return 0
MW_LIB_CINNAMON=1

MW_CUSTOM_KEYBINDING_PREFIX="mint-win11"

# -----------------------------------------------------------------------------
# cinnamon_apply — apply every desktop level tweak
# -----------------------------------------------------------------------------
cinnamon_apply() {
  cinnamon_apply_clock
  cinnamon_apply_workspaces
  cinnamon_apply_effects
  cinnamon_apply_window_behavior
  cinnamon_apply_hotcorners
  is_true "${WINDOWS_KEYBINDINGS}" && cinnamon_apply_keybindings
  log_success "Desktop behavior configured"
}

# -----------------------------------------------------------------------------
# cinnamon_apply_clock — panel clock format
# -----------------------------------------------------------------------------
cinnamon_apply_clock() {
  gset_bool org.cinnamon.desktop.interface clock-show-date    "${CLOCK_SHOW_DATE}"
  gset_bool org.cinnamon.desktop.interface clock-show-seconds "${CLOCK_SHOW_SECONDS}"
  gset_bool org.cinnamon.desktop.interface clock-use-24h      "${CLOCK_USE_24H}"
}

# -----------------------------------------------------------------------------
# cinnamon_apply_workspaces — workspace count and Expo layout
# -----------------------------------------------------------------------------
cinnamon_apply_workspaces() {
  gset org.cinnamon.desktop.wm.preferences num-workspaces "${NUMBER_WORKSPACES}"
  gset org.cinnamon number-workspaces "${NUMBER_WORKSPACES}"
  gset_bool org.cinnamon workspace-expo-view-as-grid "${WORKSPACE_EXPO_AS_GRID}"
  gset_bool org.cinnamon workspace-osd-visible "${ENABLE_ANIMATIONS}"
}

# -----------------------------------------------------------------------------
# cinnamon_apply_effects — animations and window effects
# -----------------------------------------------------------------------------
cinnamon_apply_effects() {
  gset_bool org.cinnamon.desktop.interface enable-animations "${ENABLE_ANIMATIONS}"
  gset_bool org.cinnamon startup-animation "${ENABLE_ANIMATIONS}"

  if is_true "${DESKTOP_EFFECTS}"; then
    gset org.cinnamon desktop-effects true
    # Windows 11 uses short, subtle transitions rather than dramatic ones
    gset org.cinnamon desktop-effects-map "traditional"
    gset org.cinnamon desktop-effects-close "traditional"
    gset org.cinnamon desktop-effects-minimize "traditional"
    gset org.cinnamon desktop-effects-change-size true
    gset org.cinnamon desktop-effects-on-dialogs true
    gset org.cinnamon desktop-effects-on-menus true
    gset org.cinnamon desktop-effects-workspace true
  else
    gset org.cinnamon desktop-effects false
  fi

  gset org.cinnamon window-effect-speed "${WINDOW_EFFECT_SPEED}"
  gset org.cinnamon alttab-switcher-style "${ALTTAB_STYLE}"
}

# -----------------------------------------------------------------------------
# cinnamon_apply_window_behavior — tiling, dialogs, scrollbars
# -----------------------------------------------------------------------------
cinnamon_apply_window_behavior() {
  gset_bool org.cinnamon.muffin edge-tiling "${EDGE_TILING}"
  gset_bool org.cinnamon.muffin tile-maximize "${EDGE_TILING}"
  gset_bool org.cinnamon.muffin attach-modal-dialogs "${ATTACH_MODAL_DIALOGS}"
  gset org.cinnamon.desktop.wm.preferences action-double-click-titlebar "toggle-maximize"
  gset org.cinnamon.desktop.interface gtk-overlay-scrollbars false
}

# -----------------------------------------------------------------------------
# cinnamon_apply_hotcorners — Windows 11 has no hot corners
# -----------------------------------------------------------------------------
cinnamon_apply_hotcorners() {
  is_true "${DISABLE_HOT_CORNERS}" || { log_debug "hot corners left unchanged"; return 0; }
  gset org.cinnamon hotcorner-layout \
    "['expo:false:0', 'scale:false:0', 'scale:false:0', 'desktop:false:0']"
}

# -----------------------------------------------------------------------------
# cinnamon_apply_keybindings — add the Windows shortcuts Mint does not ship
# Mint already provides Super+E (files) and Super+D (show desktop).
# -----------------------------------------------------------------------------
cinnamon_apply_keybindings() {
  # Win+Tab opens Scale, Cinnamon's window overview and the closest native
  # match to the Windows 11 Task View (Expo shows workspaces, not windows).
  # The stock Ctrl+Alt+Down binding is kept alongside.
  gset org.cinnamon.desktop.keybindings.wm switch-to-workspace-down \
    "['<Control><Alt>Down', '<Super>Tab']"

  local -a wanted=()

  # name|command|binding
  wanted+=("${MW_CUSTOM_KEYBINDING_PREFIX}-settings|cinnamon-settings|<Super>i")
  if has_cmd gnome-system-monitor; then
    wanted+=("${MW_CUSTOM_KEYBINDING_PREFIX}-taskmgr|gnome-system-monitor|<Primary><Shift>Escape")
  fi

  local existing
  existing="$(gget org.cinnamon.desktop.keybindings custom-list)"

  local -a slots=()
  local entry name command binding slot index=0
  for entry in "${wanted[@]}"; do
    name="${entry%%|*}"
    command="${entry#*|}"; command="${command%%|*}"
    binding="${entry##*|}"

    slot="$(cinnamon_keybinding_slot "${name}" "${existing}" "${index}")"
    index=$(( index + 1 ))
    slots+=("${slot}")

    local path="/org/cinnamon/desktop/keybindings/custom-keybindings/${slot}/"
    local schema="org.cinnamon.desktop.keybindings.custom-keybinding:${path}"

    gset "${schema}" name "${name}"
    gset "${schema}" command "${command}"
    gset "${schema}" binding "['${binding}']"
  done

  # Merge our slots into custom-list without dropping the user's own entries
  local merged
  merged="$(cinnamon_merge_custom_list "${existing}" "${slots[@]}")"
  gset org.cinnamon.desktop.keybindings custom-list "${merged}"
  log_debug "windows style shortcuts registered"
}

# -----------------------------------------------------------------------------
# cinnamon_keybinding_slot — reuse our slot if present, else pick a free one
# Arguments: $1 name, $2 current custom-list, $3 fallback index
# -----------------------------------------------------------------------------
cinnamon_keybinding_slot() {
  local name="$1" list="$2" fallback="$3"
  local slot existing_name

  # Reuse a slot that already belongs to this project
  while IFS= read -r slot; do
    [[ -z "${slot}" ]] && continue
    existing_name="$(gget \
      "org.cinnamon.desktop.keybindings.custom-keybinding:/org/cinnamon/desktop/keybindings/custom-keybindings/${slot}/" \
      name)"
    existing_name="${existing_name//\'/}"
    if [[ "${existing_name}" == "${name}" ]]; then
      printf '%s' "${slot}"
      return 0
    fi
  done < <(printf '%s' "${list}" | tr -d "[]' " | tr ',' '\n')

  # Otherwise take the first unused customN slot
  local candidate index=0
  while (( index < 100 )); do
    candidate="custom${index}"
    if [[ "${list}" != *"'${candidate}'"* ]]; then
      printf '%s' "${candidate}"
      return 0
    fi
    index=$(( index + 1 ))
  done

  printf 'custom%s' "$(( 90 + fallback ))"
}

# -----------------------------------------------------------------------------
# cinnamon_merge_custom_list — union of the existing list and our slots
# Arguments: $1 existing GVariant list, $2.. slot names
# -----------------------------------------------------------------------------
cinnamon_merge_custom_list() {
  local existing="$1"; shift
  local -a items=()
  local item

  while IFS= read -r item; do
    [[ -n "${item}" ]] && items+=("${item}")
  done < <(printf '%s' "${existing}" | tr -d "[]'@as " | tr ',' '\n')

  local slot found
  for slot in "$@"; do
    found=0
    for item in "${items[@]}"; do
      [[ "${item}" == "${slot}" ]] && { found=1; break; }
    done
    (( found == 0 )) && items+=("${slot}")
  done

  local out=''
  for item in "${items[@]}"; do
    [[ -n "${out}" ]] && out+=", "
    out+="'${item}'"
  done
  printf '[%s]' "${out}"
}

# -----------------------------------------------------------------------------
# cinnamon_reload_theme — ask a running Cinnamon to re-read theme assets
# Purely cosmetic; failures are harmless.
# -----------------------------------------------------------------------------
cinnamon_reload_theme() {
  is_dry_run && return 0
  detect_cinnamon_running || return 0
  gsettings set org.cinnamon.theme theme-cache-updated "$(date +%s)" 2>/dev/null || true
  log_debug "requested Cinnamon theme refresh"
}
