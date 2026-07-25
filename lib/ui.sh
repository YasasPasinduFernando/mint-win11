#!/usr/bin/env bash
# =============================================================================
# lib/ui.sh — terminal presentation layer
# =============================================================================
# Colors, banners, step headers, progress bars, spinners and prompts.
# This module never writes to the log file; see lib/logging.sh for that.
# All widgets degrade gracefully when stdout is not a terminal.
# =============================================================================

[[ -n "${MW_LIB_UI:-}" ]] && return 0
MW_LIB_UI=1

# Global UI state
MW_UI_STEP_CURRENT=0
MW_UI_STEP_TOTAL=0
MW_UI_WIDTH=80
MW_UI_NEXT_STEPS=()

# -----------------------------------------------------------------------------
# ui_init — detect terminal capabilities and populate color variables
# Honors NO_COLOR (https://no-color.org) and MW_NO_COLOR.
# -----------------------------------------------------------------------------
ui_init() {
  if [[ -t 1 && -z "${NO_COLOR:-}" && -z "${MW_NO_COLOR:-}" && "${TERM:-dumb}" != "dumb" ]]; then
    C_RESET=$'\033[0m'; C_BOLD=$'\033[1m';  C_DIM=$'\033[2m'
    C_RED=$'\033[38;5;203m'; C_GREEN=$'\033[38;5;114m'
    C_YELLOW=$'\033[38;5;221m'; C_BLUE=$'\033[38;5;75m'
    C_CYAN=$'\033[38;5;80m'; C_MAGENTA=$'\033[38;5;176m'
    C_GREY=$'\033[38;5;245m'; C_ACCENT=$'\033[38;5;39m'
    MW_UI_FANCY=1
  else
    C_RESET=''; C_BOLD=''; C_DIM=''
    C_RED=''; C_GREEN=''; C_YELLOW=''; C_BLUE=''
    C_CYAN=''; C_MAGENTA=''; C_GREY=''; C_ACCENT=''
    MW_UI_FANCY=0
  fi

  if [[ -t 1 ]]; then
    MW_UI_WIDTH="$(tput cols 2>/dev/null || echo 80)"
    (( MW_UI_WIDTH < 60 )) && MW_UI_WIDTH=60
    (( MW_UI_WIDTH > 100 )) && MW_UI_WIDTH=100
  fi

  # Unicode widgets only when the locale can render them
  if [[ "${LANG:-}${LC_ALL:-}" == *[Uu][Tt][Ff]* && "${MW_UI_FANCY}" -eq 1 ]]; then
    MW_UI_UNICODE=1
  else
    MW_UI_UNICODE=0
  fi
}

# -----------------------------------------------------------------------------
# ui_banner — project banner
# -----------------------------------------------------------------------------
ui_banner() {
  local subtitle="${1:-Windows 11 transformation pack}"
  if (( MW_UI_UNICODE )); then
    printf '%s' "${C_ACCENT}${C_BOLD}" >&2
    printf '\n' >&2
    printf '   ███╗   ███╗██╗███╗   ██╗████████╗    ██╗    ██╗ ██╗ ██╗\n' >&2
    printf '   ████╗ ████║██║████╗  ██║╚══██╔══╝    ██║    ██║███║███║\n' >&2
    printf '   ██╔████╔██║██║██╔██╗ ██║   ██║       ██║ █╗ ██║╚██║╚██║\n' >&2
    printf '   ██║╚██╔╝██║██║██║╚██╗██║   ██║       ██║███╗██║ ██║ ██║\n' >&2
    printf '   ██║ ╚═╝ ██║██║██║ ╚████║   ██║       ╚███╔███╔╝ ██║ ██║\n' >&2
    printf '   ╚═╝     ╚═╝╚═╝╚═╝  ╚═══╝   ╚═╝        ╚══╝╚══╝  ╚═╝ ╚═╝\n' >&2
    printf '%s' "${C_RESET}" >&2
  else
    printf '\n=== mint-win11 ===\n' >&2
  fi
  printf '   %s%s%s\n' "${C_GREY}" "${subtitle}" "${C_RESET}" >&2
  printf '   %s%s%s\n\n' "${C_GREY}" "Linux Mint 22.3 Cinnamon" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# ui_rule — horizontal separator
# -----------------------------------------------------------------------------
ui_rule() {
  local char='-'
  (( MW_UI_UNICODE )) && char='─'
  local line=''
  local i
  for (( i = 0; i < MW_UI_WIDTH; i++ )); do line+="${char}"; done
  printf '%s%s%s\n' "${C_GREY}" "${line}" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# ui_set_total_steps — declare how many steps the run has
# Arguments: $1 total
# -----------------------------------------------------------------------------
ui_set_total_steps() {
  MW_UI_STEP_TOTAL="$1"
  MW_UI_STEP_CURRENT=0
}

# -----------------------------------------------------------------------------
# ui_step — print a numbered step header and advance the counter
# Arguments: $1 description
# -----------------------------------------------------------------------------
ui_step() {
  local desc="$1"
  MW_UI_STEP_CURRENT=$(( MW_UI_STEP_CURRENT + 1 ))
  printf '\n%s%s[%d/%d]%s %s%s%s\n' \
    "${C_ACCENT}" "${C_BOLD}" "${MW_UI_STEP_CURRENT}" "${MW_UI_STEP_TOTAL}" \
    "${C_RESET}" "${C_BOLD}" "${desc}" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# ui_progress — render a progress bar on one line
# Arguments: $1 current, $2 total, $3 label
# -----------------------------------------------------------------------------
ui_progress() {
  local current="$1" total="$2" label="${3:-}"
  [[ ! -t 1 ]] && return 0
  (( total <= 0 )) && return 0

  local width=28
  local filled=$(( current * width / total ))
  (( filled > width )) && filled=width
  local empty=$(( width - filled ))
  local pct=$(( current * 100 / total ))

  local fchar='#' echar='.'
  if (( MW_UI_UNICODE )); then fchar='━'; echar='━'; fi

  local bar='' pad='' i
  for (( i = 0; i < filled; i++ )); do bar+="${fchar}"; done
  for (( i = 0; i < empty; i++ )); do pad+="${echar}"; done

  printf '\r  %s%s%s%s%s%s %3d%% %s%s%s\033[K' \
    "${C_ACCENT}" "${bar}" "${C_RESET}" \
    "${C_GREY}" "${pad}" "${C_RESET}" \
    "${pct}" "${C_DIM}" "${label}" "${C_RESET}" >&2

  (( current >= total )) && printf '\n' >&2
  return 0
}

# -----------------------------------------------------------------------------
# ui_spinner_run — run a command while showing a spinner
# Arguments: $1 label, remaining args = command
# Output of the command is appended to MW_LOG_FILE when available.
# Returns the command's exit status.
# -----------------------------------------------------------------------------
ui_spinner_run() {
  local label="$1"; shift
  local sink="${MW_LOG_FILE:-/dev/null}"

  if [[ ! -t 1 ]]; then
    "$@" >>"${sink}" 2>&1
    return $?
  fi

  local frames="|/-\\"
  (( MW_UI_UNICODE )) && frames='⠋⠙⠹⠸⠼⠴⠦⠧'
  local nframes=${#frames}

  "$@" >>"${sink}" 2>&1 &
  local pid=$!
  local i=0
  while kill -0 "${pid}" 2>/dev/null; do
    printf '\r  %s%s%s %s%s%s\033[K' \
      "${C_ACCENT}" "${frames:$(( i % nframes )):1}" "${C_RESET}" \
      "${C_DIM}" "${label}" "${C_RESET}" >&2
    i=$(( i + 1 ))
    sleep 0.12
  done
  printf '\r\033[K' >&2

  local rc=0
  wait "${pid}" || rc=$?
  return "${rc}"
}

# -----------------------------------------------------------------------------
# ui_confirm — yes/no prompt
# Arguments: $1 question, $2 default (y|n)
# Returns 0 for yes. Non-interactive sessions and --yes return the default.
# -----------------------------------------------------------------------------
ui_confirm() {
  local question="$1"
  local default="${2:-y}"

  if [[ "${MW_ASSUME_YES:-0}" -eq 1 ]]; then
    return 0
  fi
  if [[ ! -t 0 ]]; then
    [[ "${default}" == "y" ]] && return 0
    return 1
  fi

  local hint='[Y/n]'
  [[ "${default}" == "n" ]] && hint='[y/N]'

  local answer=''
  printf '%s%s?%s %s %s%s%s ' \
    "${C_YELLOW}" "${C_BOLD}" "${C_RESET}" "${question}" "${C_DIM}" "${hint}" "${C_RESET}" >&2
  read -r answer || answer=''
  answer="${answer,,}"
  [[ -z "${answer}" ]] && answer="${default}"
  [[ "${answer}" == y || "${answer}" == yes ]]
}

# -----------------------------------------------------------------------------
# ui_kv — aligned key/value line
# Arguments: $1 key, $2 value
# -----------------------------------------------------------------------------
ui_kv() {
  printf '  %s%-22s%s %s\n' "${C_GREY}" "$1" "${C_RESET}" "$2" >&2
}

# -----------------------------------------------------------------------------
# ui_summary — boxed summary of "key=value" strings
# Arguments: $1 title, remaining args "key|value"
# -----------------------------------------------------------------------------
ui_summary() {
  local title="$1"; shift
  printf '\n%s%s%s%s\n' "${C_BOLD}" "${C_ACCENT}" "${title}" "${C_RESET}" >&2
  ui_rule
  local entry
  for entry in "$@"; do
    ui_kv "${entry%%|*}" "${entry#*|}"
  done
  ui_rule
  printf '\n' >&2
}

# -----------------------------------------------------------------------------
# ui_note — indented secondary information
# -----------------------------------------------------------------------------
ui_note() {
  printf '  %s%s%s\n' "${C_DIM}" "$*" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# ui_next_step / ui_print_next_steps — deferred, actionable follow-ups
#
# A warning printed during stage 5 has scrolled away by stage 9. Anything the
# user could still act on is collected here and shown once, at the end.
# -----------------------------------------------------------------------------
ui_next_step() {
  MW_UI_NEXT_STEPS+=("$*")
}

ui_print_next_steps() {
  (( ${#MW_UI_NEXT_STEPS[@]} )) || return 0

  printf '\n  %s%sSuggested next steps%s\n' "${C_BOLD}" "${C_YELLOW}" "${C_RESET}" >&2
  local item
  for item in "${MW_UI_NEXT_STEPS[@]}"; do
    printf '  %s-%s %s\n' "${C_YELLOW}" "${C_RESET}" "${item}" >&2
  done
  printf '\n' >&2
}
