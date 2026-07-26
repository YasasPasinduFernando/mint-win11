#!/usr/bin/env bash
# =============================================================================
# lib/nemo.sh — file manager defaults and performance
# =============================================================================
# Explorer-like defaults without changing anything destructive. Every setting
# is recorded by the backup engine and reverted on uninstall.
# =============================================================================

[[ -n "${MW_LIB_NEMO:-}" ]] && return 0
MW_LIB_NEMO=1

# -----------------------------------------------------------------------------
# nemo_apply — apply all Nemo tweaks
# -----------------------------------------------------------------------------
nemo_apply() {
  nemo_apply_view
  nemo_apply_behavior
  nemo_apply_context_menus
  is_true "${NEMO_PERFORMANCE_TUNING}" && nemo_apply_performance
  # GTK3 Explorer-like chrome (toolbar / sidebar / selection) lives in the
  # theme module so light/dark tracks the Fluent scheme.
  if declare -F theme_style_gtk3_nemo >/dev/null 2>&1; then
    theme_style_gtk3_nemo "$(theme_name 2>/dev/null || theme_variant_name)"
  fi
  log_success "Nemo configured"
}

# -----------------------------------------------------------------------------
# nemo_apply_view — default view, zoom and sorting
# -----------------------------------------------------------------------------
nemo_apply_view() {
  gset org.nemo.preferences default-folder-viewer "${NEMO_DEFAULT_VIEW}"

  if is_true "${NEMO_NATURAL_SORT}"; then
    gset org.nemo.preferences default-sort-order "name"
    gset org.nemo.preferences default-sort-in-reverse-order false
  fi

  # Compact view reads best at the smaller zoom step, like Explorer details view
  case "${NEMO_DEFAULT_VIEW}" in
    compact-view)
      gset org.nemo.compact-view default-zoom-level "small"
      gset org.nemo.compact-view all-columns-have-same-width false
      ;;
    list-view)
      gset org.nemo.list-view default-zoom-level "small"
      ;;
    icon-view)
      gset org.nemo.icon-view default-zoom-level "standard"
      ;;
  esac

  gset_bool org.nemo.preferences show-hidden-files "${NEMO_SHOW_HIDDEN_FILES}"
  gset_bool org.nemo.preferences show-full-path-titles "${NEMO_FULL_PATH_TITLE}"
}

# -----------------------------------------------------------------------------
# nemo_apply_behavior — click policy and navigation
# -----------------------------------------------------------------------------
nemo_apply_behavior() {
  if is_true "${NEMO_SINGLE_CLICK}"; then
    gset org.nemo.preferences click-policy "single"
  else
    gset org.nemo.preferences click-policy "double"
  fi

  # Double clicking empty space goes to the parent folder, like Explorer
  gset org.nemo.preferences click-double-parent-folder true
  # A slow second click on a selected file starts a rename, like Explorer
  gset org.nemo.preferences quick-renames-with-pause-in-between true
  # Dates in the locale's own short format, matching Explorer's date column
  gset org.nemo.preferences date-format "locale"
  # Ctrl+L style editable location bar stays available on demand
  gset org.nemo.preferences show-location-entry false
  gset org.nemo.desktop show-desktop-icons true

  # Windows 11 style desktop places: This PC, Home, Recycle Bin, Network, mounts
  gset org.nemo.desktop computer-icon-visible true
  gset org.nemo.desktop home-icon-visible true
  gset org.nemo.desktop trash-icon-visible true
  gset org.nemo.desktop network-icon-visible true
  gset org.nemo.desktop volumes-visible true

  # Explorer has no File/Edit menubar; Alt or the toolbar brings it back
  if is_true "${NEMO_HIDE_MENUBAR}"; then
    gset org.nemo.window-state start-with-menu-bar false
  fi
  gset org.nemo.window-state start-with-sidebar true
  gset org.nemo.window-state start-with-status-bar true
  nemo_seed_sidebar_width
  gset org.nemo.window-state side-pane-view "places"
  gset org.nemo.window-state my-computer-expanded true
  gset org.nemo.window-state devices-expanded true
  gset org.nemo.window-state network-expanded true
}

# -----------------------------------------------------------------------------
# nemo_seed_sidebar_width — Win11-like default without fighting user resizes
#
# Root cause of "sidebar not persistent": Nemo already saves the paned width to
# org.nemo.window-state sidebar-width (dconf) whenever the user drags the
# splitter. Schema default is 170. We previously forced 248 on every apply,
# which overwrote the user's value on each install/re-run.
#
# Fix: only seed 248 when the key is still at Nemo's stock default. Never
# auto-collapse, auto-shrink, or reset a user-chosen width.
# -----------------------------------------------------------------------------
nemo_seed_sidebar_width() {
  local current
  current="$(gget org.nemo.window-state sidebar-width)"
  current="${current//\'/}"
  # Stock Nemo default from org.nemo.gschema.xml
  if [[ "${current}" == "170" ]]; then
    gset org.nemo.window-state sidebar-width 248
    log_debug "seeded sidebar-width 248 (was Nemo default 170)"
  else
    log_debug "keeping user sidebar-width=${current}"
  fi
}

# -----------------------------------------------------------------------------
# nemo_apply_context_menus — expose the genuinely useful actions
# -----------------------------------------------------------------------------
nemo_apply_context_menus() {
  local key
  for key in \
    selection-menu-open-in-terminal \
    selection-menu-make-link \
    selection-menu-duplicate \
    background-menu-create-new-folder \
    background-menu-open-in-terminal \
    background-menu-show-hidden-files
  do
    gset org.nemo.preferences.menu-config "${key}" true
  done

  # "Open as root" stays off by default: it is a foot-gun, not a feature
  gset org.nemo.preferences.menu-config selection-menu-open-as-root false
}

# -----------------------------------------------------------------------------
# nemo_apply_performance — keep browsing snappy on large and remote folders
# -----------------------------------------------------------------------------
nemo_apply_performance() {
  # Never thumbnail or count items over the network
  gset org.nemo.preferences show-image-thumbnails "local-only"
  gset org.nemo.preferences show-directory-item-counts "local-only"
  # 64 MiB thumbnail ceiling: large enough for photos, small enough to stay fast
  gset org.nemo.preferences thumbnail-limit "uint64 67108864"
  log_debug "nemo performance tuning applied"
}
