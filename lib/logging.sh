#!/usr/bin/env bash
# =============================================================================
# lib/logging.sh — structured logging
# =============================================================================
# Writes INFO / WARNING / ERROR / SUCCESS / DEBUG records to a timestamped log
# file and mirrors a human friendly version to the terminal.
# Depends on lib/ui.sh for colors.
# =============================================================================

[[ -n "${MW_LIB_LOGGING:-}" ]] && return 0
MW_LIB_LOGGING=1

MW_LOG_FILE="${MW_LOG_FILE:-}"
MW_LOG_LEVEL="${MW_LOG_LEVEL:-info}"     # debug | info | quiet
MW_WARN_COUNT=0
MW_ERROR_COUNT=0

# -----------------------------------------------------------------------------
# logging_init — open a timestamped log file inside the runtime log directory
# Arguments: $1 log directory, $2 program name (install|uninstall|test)
# -----------------------------------------------------------------------------
logging_init() {
  local dir="$1"
  local program="${2:-mint-win11}"
  mkdir -p "${dir}"
  MW_LOG_FILE="${dir}/${program}-$(date +%Y%m%d-%H%M%S).log"
  : >"${MW_LOG_FILE}"
  chmod 600 "${MW_LOG_FILE}" 2>/dev/null || true

  {
    printf '# mint-win11 %s log\n' "${program}"
    printf '# started      : %s\n' "$(date -Iseconds)"
    printf '# user         : %s\n' "${USER:-unknown}"
    printf '# host         : %s\n' "$(uname -n)"
    printf '# kernel       : %s\n' "$(uname -r)"
    printf '# shell        : %s\n' "${BASH_VERSION}"
    printf '# command      : %s\n' "${0##*/} ${MW_CLI_ARGS:-}"
    printf '#%s\n' "-----------------------------------------------------------"
  } >>"${MW_LOG_FILE}"

  # Convenience pointer to the newest log
  ln -sfn "${MW_LOG_FILE}" "${dir}/latest.log" 2>/dev/null || true
}

# -----------------------------------------------------------------------------
# log_write — append one structured record (internal)
# Arguments: $1 level, $2.. message
# -----------------------------------------------------------------------------
log_write() {
  local level="$1"; shift
  [[ -z "${MW_LOG_FILE}" ]] && return 0
  printf '[%s] [%-7s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "${level}" "$*" \
    >>"${MW_LOG_FILE}" 2>/dev/null || true
}

# -----------------------------------------------------------------------------
# log_info / log_warn / log_error / log_success / log_debug
#
# All diagnostics go to stderr. Functions that print a value use stdout, so
# keeping the two streams separate means a log line can never be captured by
# a command substitution and mistaken for data.
# -----------------------------------------------------------------------------
log_info() {
  log_write "INFO" "$*"
  [[ "${MW_LOG_LEVEL}" == "quiet" ]] && return 0
  printf '  %s%s%s %s\n' "${C_BLUE}" "•" "${C_RESET}" "$*" >&2
}

log_warn() {
  MW_WARN_COUNT=$(( MW_WARN_COUNT + 1 ))
  log_write "WARNING" "$*"
  printf '  %s%s%s %s%s%s\n' "${C_YELLOW}" "!" "${C_RESET}" "${C_YELLOW}" "$*" "${C_RESET}" >&2
}

log_error() {
  MW_ERROR_COUNT=$(( MW_ERROR_COUNT + 1 ))
  log_write "ERROR" "$*"
  printf '  %s%s%s %s%s%s\n' "${C_RED}" "✗" "${C_RESET}" "${C_RED}" "$*" "${C_RESET}" >&2
}

log_success() {
  log_write "SUCCESS" "$*"
  [[ "${MW_LOG_LEVEL}" == "quiet" ]] && return 0
  printf '  %s%s%s %s\n' "${C_GREEN}" "✓" "${C_RESET}" "$*" >&2
}

log_debug() {
  log_write "DEBUG" "$*"
  [[ "${MW_LOG_LEVEL}" == "debug" ]] || return 0
  printf '  %s· %s%s\n' "${C_DIM}" "$*" "${C_RESET}" >&2
}

# -----------------------------------------------------------------------------
# log_cmd — log a command line without executing it (audit trail)
# -----------------------------------------------------------------------------
log_cmd() {
  log_write "CMD" "$*"
}

# -----------------------------------------------------------------------------
# log_counts — print the number of warnings/errors recorded so far
# -----------------------------------------------------------------------------
log_counts() {
  printf '%d warning(s), %d error(s)' "${MW_WARN_COUNT}" "${MW_ERROR_COUNT}"
}
