#!/usr/bin/env bash
# =============================================================================
# lib/panel.sh — taskbar geometry, applet layout and applet settings
# =============================================================================
# This is what makes a Cinnamon panel closer to a Windows 11 taskbar:
#   * 48px bottom panel
#   * start button + window list centered together (not Start on the far left)
#   * system tray, clock and show-desktop corner on the right
#
# Applet settings live in ~/.config/cinnamon/spices/<uuid>/<instance>.json.
# We edit the JSON, then ask the running Cinnamon to re-read it through its
# official DBus method, which is exactly what the settings UI does.
# =============================================================================

[[ -n "${MW_LIB_PANEL:-}" ]] && return 0
MW_LIB_PANEL=1

MW_SPICES_DIR="${MW_SPICES_DIR:-${HOME}/.config/cinnamon/spices}"
MW_PANEL_ID=1
MW_MENU_ELEVEN_UUID="menueleven@djb"
MW_MENU_ELEVEN_URL="https://cinnamon-spices.linuxmint.com/files/applets/menueleven@djb.zip"

# Applets that belong in the centre, in this order.
# MenuEleven (Win11-layout start) sits with the pinned apps — the Windows 11
# arrangement. The stock Mint menu stays on the left as a fallback so existing
# layout tests and users without MenuEleven keep a stable start button.
MW_CENTER_APPLETS=(
  menueleven@djb
  grouped-window-list@cinnamon.org
  window-list@cinnamon.org
)
MW_LEFT_APPLETS=(menu@cinnamon.org)
# Separators are moved to the front of the tray: next to a lone start button
# they read as a stray vertical line, which Windows 11 does not have.
MW_DIVIDER_APPLETS=(separator@cinnamon.org)

# -----------------------------------------------------------------------------
# panel_apply — geometry, zone sizes and applet arrangement
# -----------------------------------------------------------------------------
panel_apply() {
  panel_apply_geometry
  panel_apply_zone_sizes
  panel_install_menu_eleven
  is_true "${CENTER_TASKBAR}" && panel_apply_layout
  panel_apply_favorites
  panel_apply_applet_settings
  log_success "Taskbar configured"
}

# -----------------------------------------------------------------------------
# panel_apply_geometry — position, height and auto-hide
# -----------------------------------------------------------------------------
panel_apply_geometry() {
  local monitor=0 position="${PANEL_POSITION,,}"

  # Preserve the monitor the panel already lives on
  local current
  current="$(gget org.cinnamon panels-enabled)"
  if [[ "${current}" =~ \'${MW_PANEL_ID}:([0-9]+): ]]; then
    monitor="${BASH_REMATCH[1]}"
  fi

  gset org.cinnamon panels-enabled "['${MW_PANEL_ID}:${monitor}:${position}']"
  gset org.cinnamon panels-height "['${MW_PANEL_ID}:${PANEL_HEIGHT}']"

  if is_true "${PANEL_AUTOHIDE}"; then
    gset org.cinnamon panels-autohide "['${MW_PANEL_ID}:true']"
  else
    gset org.cinnamon panels-autohide "['${MW_PANEL_ID}:false']"
  fi

  gset org.cinnamon panel-edit-mode false
  log_debug "panel ${MW_PANEL_ID}: ${position}, ${PANEL_HEIGHT}px, monitor ${monitor}"
}

# -----------------------------------------------------------------------------
# panel_apply_zone_sizes — icon sizes scaled to the panel height
# -----------------------------------------------------------------------------
panel_apply_zone_sizes() {
  # Windows 11 sizing: 24px launcher icons on the 48px taskbar, 16px tray
  # icons. A fullcolor size of 0 would mean "grow with the panel", which
  # renders ~32px icons at 48px and reads as crowded next to the real thing.
  local apps=$(( PANEL_HEIGHT / 2 ))
  (( apps < 16 )) && apps=16
  (( apps > 24 )) && apps=24

  local tray=$(( PANEL_HEIGHT / 3 ))
  (( tray < 16 )) && tray=16
  (( tray > 24 )) && tray=24

  gset org.cinnamon panel-zone-icon-sizes \
    "[{\"panelId\": ${MW_PANEL_ID}, \"left\": ${apps}, \"center\": ${apps}, \"right\": ${tray}}]"
  gset org.cinnamon panel-zone-symbolic-icon-sizes \
    "[{\"panelId\": ${MW_PANEL_ID}, \"left\": ${apps}, \"center\": ${apps}, \"right\": ${tray}}]"
}

# -----------------------------------------------------------------------------
# panel_apply_layout — move the window list to the centre zone
# Third party applets keep their relative order and are never dropped.
# -----------------------------------------------------------------------------
panel_apply_layout() {
  local current
  current="$(gget org.cinnamon enabled-applets)"
  [[ -z "${current}" ]] && { log_warn "Could not read the applet list"; return 0; }

  local rebuilt
  rebuilt="$(panel_rebuild_applets "${current}")" || {
    log_warn "Applet layout unchanged (could not parse the current list)"
    return 0
  }

  if [[ "${rebuilt}" == "${current}" ]]; then
    log_debug "applet layout already correct"
    return 0
  fi

  gset org.cinnamon enabled-applets "${rebuilt}"
  log_debug "window list centered"
}

# -----------------------------------------------------------------------------
# panel_rebuild_applets — compute the Windows 11 zone assignment
# Arguments: $1 current enabled-applets GVariant
# Prints the new GVariant list.
# -----------------------------------------------------------------------------
panel_rebuild_applets() {
  local current="$1"

  MW_PANEL_ID="${MW_PANEL_ID}" \
  MW_CENTER_LIST="${MW_CENTER_APPLETS[*]}" \
  MW_LEFT_LIST="${MW_LEFT_APPLETS[*]}" \
  MW_DIVIDER_LIST="${MW_DIVIDER_APPLETS[*]}" \
  python3 - "${current}" <<'PY'
import os
import re
import sys

raw = sys.argv[1]
panel_id = os.environ.get("MW_PANEL_ID", "1")
center = set(os.environ.get("MW_CENTER_LIST", "").split())
left_priority = os.environ.get("MW_LEFT_LIST", "").split()
dividers = set(os.environ.get("MW_DIVIDER_LIST", "").split())

entries = re.findall(r"'([^']+)'", raw)
if not entries:
    sys.exit(1)

left, middle, right, divider, foreign = [], [], [], [], []
# Prefer MenuEleven over the stock Mint menu when both are present.
have_menu_eleven = any(e.split(":")[3] == "menueleven@djb"
                       for e in entries if len(e.split(":")) >= 5)

for entry in entries:
    parts = entry.split(":")
    if len(parts) < 5:
        foreign.append(entry)
        continue
    panel, zone, order, uuid, instance = parts[0], parts[1], parts[2], parts[3], ":".join(parts[4:])
    if panel != f"panel{panel_id}":
        foreign.append(entry)          # other monitors/panels stay untouched
        continue
    # Drop the stock menu when MenuEleven is the active start button.
    if have_menu_eleven and uuid == "menu@cinnamon.org":
        continue
    if uuid in center:
        middle.append((uuid, instance))
    elif uuid in dividers:
        divider.append((uuid, instance))
    elif uuid in left_priority:
        left.append((uuid, instance))
    else:
        right.append((uuid, instance))

center_priority = os.environ.get("MW_CENTER_LIST", "").split()
left.sort(key=lambda item: left_priority.index(item[0])
          if item[0] in left_priority else len(left_priority))
middle.sort(key=lambda item: center_priority.index(item[0])
            if item[0] in center_priority else len(center_priority))
right = divider + right

rebuilt = []
for zone, items in (("left", left), ("center", middle), ("right", right)):
    for index, (uuid, instance) in enumerate(items):
        rebuilt.append(f"panel{panel_id}:{zone}:{index}:{uuid}:{instance}")

rebuilt.extend(foreign)
print("[" + ", ".join(f"'{item}'" for item in rebuilt) + "]")
PY
}

# -----------------------------------------------------------------------------
# panel_install_menu_eleven — download and install the Win11-layout menu applet
#
# MenuEleven (menueleven@djb) is a Cinnamenu fork published on Cinnamon Spices
# with a Windows 11 layout (search top, pinned grid, Recommended, user + power
# at the bottom). It is still not Windows 11 — it is the closest maintained
# native alternative. Falls back silently to the stock Mint menu on failure.
# -----------------------------------------------------------------------------
panel_install_menu_eleven() {
  is_true "${USE_MENU_ELEVEN}" || { log_debug "MenuEleven disabled by config"; return 0; }

  local dest="${HOME}/.local/share/cinnamon/applets/${MW_MENU_ELEVEN_UUID}"
  if [[ -f "${dest}/metadata.json" ]]; then
    log_debug "MenuEleven already installed"
    panel_ensure_menu_eleven_on_panel
    return 0
  fi

  is_dry_run && { log_info "[dry-run] would install MenuEleven from Cinnamon Spices"; return 0; }

  if ! has_cmd cinnamon-install-spice; then
    log_warn "cinnamon-install-spice missing; keeping the stock Mint menu"
    return 0
  fi

  local archive extract
  archive="${MW_CACHE_DIR}/menueleven@djb.zip"
  extract="${MW_CACHE_DIR}/menueleven@djb"
  safe_mkdir "${MW_CACHE_DIR}"
  rm -rf "${extract}"

  log_info "Downloading MenuEleven (Windows 11 layout menu applet)"
  if ! download_file "${MW_MENU_ELEVEN_URL}" "${archive}" "MenuEleven"; then
    log_warn "MenuEleven download failed; keeping the stock Mint menu"
    return 0
  fi

  if ! unzip -qo "${archive}" -d "${extract}"; then
    log_warn "MenuEleven archive could not be extracted; keeping the stock Mint menu"
    return 0
  fi

  local src
  src="$(find "${extract}" -maxdepth 2 -type d -name "${MW_MENU_ELEVEN_UUID}" | head -n1 || true)"
  if [[ -z "${src}" || ! -f "${src}/metadata.json" ]]; then
    log_warn "MenuEleven archive layout unexpected; keeping the stock Mint menu"
    return 0
  fi

  if ! cinnamon-install-spice applet "${src}" >/dev/null 2>&1; then
    log_warn "MenuEleven install failed; keeping the stock Mint menu"
    return 0
  fi

  log_success "MenuEleven installed"
  panel_ensure_menu_eleven_on_panel
}

# -----------------------------------------------------------------------------
# panel_ensure_menu_eleven_on_panel — add the applet if it is not enabled yet
# -----------------------------------------------------------------------------
panel_ensure_menu_eleven_on_panel() {
  local current
  current="$(gget org.cinnamon enabled-applets)"
  [[ "${current}" == *"${MW_MENU_ELEVEN_UUID}"* ]] && return 0

  is_dry_run && { log_info "[dry-run] would enable MenuEleven on the panel"; return 0; }

  # Mint assigns the next free instance id; start from a high unused slot and
  # let panel_apply_layout place it in the centre zone.
  local next=80
  while [[ "${current}" == *":${next}'"* || "${current}" == *":${next}\""* ]]; do
    next=$(( next + 1 ))
  done

  local entry="panel${MW_PANEL_ID}:center:0:${MW_MENU_ELEVEN_UUID}:${next}"
  if [[ "${current}" == "[]" || -z "${current}" ]]; then
    gset org.cinnamon enabled-applets "['${entry}']"
  else
    # Insert before the closing bracket
    current="${current%]}"
    current="${current%,}"
    gset org.cinnamon enabled-applets "${current}, '${entry}']"
  fi
  log_debug "enabled MenuEleven as instance ${next}"
}

# -----------------------------------------------------------------------------
# panel_apply_favorites — menu favorites, skipping apps that are not installed
# -----------------------------------------------------------------------------
panel_apply_favorites() {
  [[ -z "${FAVORITE_APPS}" ]] && { log_debug "favorites left unchanged"; return 0; }

  local resolved
  resolved="$(panel_filter_desktop_ids "${FAVORITE_APPS}")"
  if [[ -z "${resolved}" ]]; then
    log_warn "None of the configured favorites are installed; leaving them unchanged"
    return 0
  fi
  gset org.cinnamon favorite-apps "$(gvariant_string_array "${resolved}")"
}

# -----------------------------------------------------------------------------
# panel_filter_desktop_ids — keep only .desktop IDs that exist on this system
# Arguments: $1 comma separated ids
# -----------------------------------------------------------------------------
panel_filter_desktop_ids() {
  local raw="$1"
  local -a keep=()
  local -a search=(
    "/usr/share/applications"
    "${HOME}/.local/share/applications"
    "/var/lib/flatpak/exports/share/applications"
    "${HOME}/.local/share/flatpak/exports/share/applications"
    "/var/lib/snapd/desktop/applications"
  )

  local IFS=','
  local -a items=()
  read -r -a items <<<"${raw}"

  local item dir
  for item in "${items[@]}"; do
    item="${item// /}"
    [[ -z "${item}" ]] && continue
    for dir in "${search[@]}"; do
      if [[ -f "${dir}/${item}" ]]; then
        keep+=("${item}")
        break
      fi
    done
  done

  (( ${#keep[@]} == 0 )) && return 0
  local out
  printf -v out '%s,' "${keep[@]}"
  printf '%s' "${out%,}"
}

# -----------------------------------------------------------------------------
# panel_applet_instance — instance id of an applet on our panel
# Arguments: $1 uuid
# -----------------------------------------------------------------------------
panel_applet_instance() {
  local uuid="$1" entry
  while IFS= read -r entry; do
    if [[ "${entry}" == *":${uuid}:"* ]]; then
      printf '%s' "${entry##*:}"
      return 0
    fi
  done < <(gget org.cinnamon enabled-applets | tr -d '[]' | tr ',' '\n' | tr -d "' ")
  return 1
}

# -----------------------------------------------------------------------------
# panel_applet_set — change one applet setting and reload it live
# Arguments: $1 uuid, $2 key, $3 JSON encoded value
# -----------------------------------------------------------------------------
panel_applet_set() {
  local uuid="$1" key="$2" value="$3"
  local instance config

  instance="$(panel_applet_instance "${uuid}")" || {
    log_debug "applet not on the panel: ${uuid}"
    return 0
  }

  # Most applets use <instance>.json; some single-instance spices (MenuEleven)
  # write <uuid>.json instead.
  config="${MW_SPICES_DIR}/${uuid}/${instance}.json"
  if [[ ! -f "${config}" ]]; then
    config="${MW_SPICES_DIR}/${uuid}/${uuid}.json"
  fi
  if [[ ! -f "${config}" ]]; then
    log_debug "no settings file for ${uuid} (instance ${instance}); skipping ${key}"
    return 0
  fi

  if is_dry_run; then
    log_info "[dry-run] would set ${uuid}.${key} = ${value}"
    return 0
  fi

  # The exit status must be captured directly: inside `if ! cmd; then` the
  # value of $? is the status of the negation, not of the command.
  local status=0
  python3 - "${config}" "${key}" "${value}" <<'PY' || status=$?
import json
import os
import sys

path, key, raw = sys.argv[1], sys.argv[2], sys.argv[3]

with open(path, "r", encoding="utf-8") as handle:
    data = json.load(handle)

if key not in data or not isinstance(data[key], dict):
    sys.exit(3)          # unknown key: caller treats this as a skip

try:
    value = json.loads(raw)
except json.JSONDecodeError:
    value = raw

if data[key].get("value") == value:
    sys.exit(4)          # already correct

data[key]["value"] = value

temp = path + ".mint-win11.tmp"
with open(temp, "w", encoding="utf-8") as handle:
    json.dump(data, handle, indent=4)
    handle.write("\n")
os.replace(temp, path)
PY

  if (( status != 0 )); then
    case "${status}" in
      3) log_debug "applet ${uuid} has no key '${key}'" ;;
      4) log_debug "applet ${uuid}.${key} already set" ;;
      *) log_warn "Could not update ${uuid}.${key} (exit ${status})" ;;
    esac
    return 0
  fi

  panel_applet_reload "${uuid}" "${instance}" "${key}" "${value}"
  log_debug "applet ${uuid}.${key} = ${value}"
}

# -----------------------------------------------------------------------------
# panel_applet_reload — tell a running Cinnamon to re-read an applet setting
# -----------------------------------------------------------------------------
panel_applet_reload() {
  local uuid="$1" instance="$2" key="$3" value="$4"
  has_cmd cinnamon-dbus-command || return 0
  # detect.sh is always sourced by install/uninstall; tolerate a missing helper
  # when this module is exercised in isolation.
  if declare -F detect_cinnamon_running >/dev/null 2>&1; then
    detect_cinnamon_running || return 0
  fi
  # Most applets register settings under the numeric panel instance id. Some
  # single-instance spices (MenuEleven) register under the uuid string instead.
  if timeout 6 cinnamon-dbus-command updateSetting \
      "${uuid}" "${instance}" "${key}" "${value}" >/dev/null 2>&1; then
    return 0
  fi
  timeout 6 cinnamon-dbus-command updateSetting \
    "${uuid}" "${uuid}" "${key}" "${value}" >/dev/null 2>&1 || true
}

# -----------------------------------------------------------------------------
# panel_apply_applet_settings — menu button and window list appearance
# -----------------------------------------------------------------------------
panel_apply_applet_settings() {
  local start_icon="${MW_HICOLOR_APPS}/${MW_START_ICON_NAME}.svg"
  local icon_size=$(( PANEL_HEIGHT / 2 ))
  (( icon_size < 16 )) && icon_size=16
  (( icon_size > 32 )) && icon_size=32
  # Windows 11's Start glyph sits with a little breathing room inside the
  # 44–48px plate; 22px at the default 48px panel matches that padding better
  # than a full half-height 24px glyph.
  (( PANEL_HEIGHT <= 48 && icon_size > 22 )) && icon_size=22

  # Prefer MenuEleven when it is on the panel; otherwise style the stock menu.
  if panel_applet_instance "${MW_MENU_ELEVEN_UUID}" >/dev/null 2>&1; then
    panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-label" "\"${MENU_LABEL}\""
    if is_true "${USE_START_ICON}"; then
      panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-icon-custom" "true"
      panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-icon-size-custom" "true"
      panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-icon-size" "${icon_size}"
      if [[ -f "${start_icon}" ]] || is_dry_run; then
        is_true "${FORCE_REAPPLY}" && panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-icon" '""'
        panel_applet_set "${MW_MENU_ELEVEN_UUID}" "menu-icon" "\"${start_icon}\""
      fi
    fi
    # Windows 11 layout knobs already defaulted in MenuEleven; reinforce them.
    panel_applet_set "${MW_MENU_ELEVEN_UUID}" "searchbox-placement" "0"
    panel_applet_set "${MW_MENU_ELEVEN_UUID}" "sidebar-placement" "1"
    panel_applet_set "${MW_MENU_ELEVEN_UUID}" "show-categories" "false"
    panel_applet_set "${MW_MENU_ELEVEN_UUID}" "show-sidebar" "true"
  else
    # Stock Mint menu fallback: custom Windows style icon, no text label.
    # Absolute path bypasses GTK icon-theme cache on long-running Cinnamon.
    if is_true "${USE_START_ICON}"; then
      panel_applet_set "menu@cinnamon.org" "menu-custom" "true"
      if [[ -f "${start_icon}" ]] || is_dry_run; then
        is_true "${FORCE_REAPPLY}" && panel_applet_set "menu@cinnamon.org" "menu-icon" '""'
        panel_applet_set "menu@cinnamon.org" "menu-icon" "\"${start_icon}\""
      else
        panel_applet_set "menu@cinnamon.org" "menu-icon" "\"${MW_START_ICON_NAME}\""
      fi
      panel_applet_set "menu@cinnamon.org" "menu-icon-size" "${icon_size}"
    fi
    panel_applet_set "menu@cinnamon.org" "menu-label" "\"${MENU_LABEL}\""
  fi

  # Window list: grouped, icon-only buttons
  panel_applet_set "grouped-window-list@cinnamon.org" "group-apps" "true"
  panel_applet_set "grouped-window-list@cinnamon.org" "title-display" "1"
  panel_applet_set "grouped-window-list@cinnamon.org" "show-apps-order-hotkey" "\"<Super>grave\""
  # Windows 11 marks extra windows with an indicator line, never a numeric badge
  panel_applet_set "grouped-window-list@cinnamon.org" "enable-window-count-badges" "false"
  panel_applet_set "grouped-window-list@cinnamon.org" "animate-thumbnails" "true"

  if [[ -n "${PINNED_APPS}" ]]; then
    local resolved
    resolved="$(panel_filter_desktop_ids "${PINNED_APPS}")"
    if [[ -n "${resolved}" ]]; then
      local json
      json="$(panel_json_string_array "${resolved}")"
      panel_applet_set "grouped-window-list@cinnamon.org" "pinned-apps" "${json}"
    else
      log_warn "None of the configured pinned apps are installed; leaving them unchanged"
    fi
  fi

  panel_apply_clock_format
}

# -----------------------------------------------------------------------------
# panel_apply_clock_format — Windows 11 stacked clock: time above a short date
#
# The calendar applet accepts a GLib DateTime format string, and %n stacks the
# two lines exactly like the Windows 11 tray clock. %x keeps the date in the
# user's own locale rather than hardcoding an American order.
# -----------------------------------------------------------------------------
panel_apply_clock_format() {
  is_true "${CLOCK_STACKED}" || return 0

  local fmt
  if is_true "${CLOCK_USE_24H}"; then
    fmt="%H:%M%n%x"
  else
    fmt="%l:%M %p%n%x"
  fi

  panel_applet_set "calendar@cinnamon.org" "use-custom-format" "true"
  panel_applet_set "calendar@cinnamon.org" "custom-format" "\"${fmt}\""
  panel_applet_set "calendar@cinnamon.org" "custom-tooltip-format" "\"%A, %B %e, %Y\""
}

# -----------------------------------------------------------------------------
# panel_json_string_array — comma separated list to a JSON array literal
# -----------------------------------------------------------------------------
panel_json_string_array() {
  local raw="$1"
  MW_JSON_INPUT="${raw}" python3 -c '
import json, os
items = [item.strip() for item in os.environ["MW_JSON_INPUT"].split(",") if item.strip()]
print(json.dumps(items))
'
}
