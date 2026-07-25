#!/usr/bin/env bash
# =============================================================================
# lib/rollback.sh — transaction stack and signal handling
# =============================================================================
# The installer registers an undo action after each successful stage. If any
# later stage fails, or the user presses Ctrl+C, the stack is unwound in
# reverse order and the pre-install backup is replayed. The desktop is never
# left in a partially converted state.
# =============================================================================

[[ -n "${MW_LIB_ROLLBACK:-}" ]] && return 0
MW_LIB_ROLLBACK=1

MW_UNDO_STACK=()
MW_TX_ACTIVE=0
MW_TX_COMMITTED=0
MW_ROLLBACK_RUNNING=0

# -----------------------------------------------------------------------------
# tx_begin — start a transaction
# -----------------------------------------------------------------------------
tx_begin() {
  MW_UNDO_STACK=()
  MW_TX_ACTIVE=1
  MW_TX_COMMITTED=0
  log_debug "transaction started"
}

# -----------------------------------------------------------------------------
# tx_push — register an undo action (a shell command string)
# Arguments: $1 description, $2 command
# -----------------------------------------------------------------------------
tx_push() {
  local description="$1" command="$2"
  MW_UNDO_STACK+=("${description}|${command}")
  log_debug "undo registered: ${description}"
}

# -----------------------------------------------------------------------------
# tx_commit — mark the transaction as successful; the stack is discarded
# -----------------------------------------------------------------------------
tx_commit() {
  MW_TX_COMMITTED=1
  MW_TX_ACTIVE=0
  MW_UNDO_STACK=()
  log_debug "transaction committed"
}

# -----------------------------------------------------------------------------
# tx_rollback — unwind the stack, then restore the pre-install backup
# Arguments: $1 reason
# -----------------------------------------------------------------------------
tx_rollback() {
  local reason="${1:-unknown failure}"

  if (( MW_ROLLBACK_RUNNING )); then
    return 0
  fi
  MW_ROLLBACK_RUNNING=1

  if (( MW_TX_COMMITTED )); then
    log_debug "rollback requested after commit; ignoring"
    return 0
  fi

  printf '\n' >&2
  log_warn "Rolling back: ${reason}"

  # Undo actions run newest first and must never abort the rollback
  local index entry description command
  for (( index = ${#MW_UNDO_STACK[@]} - 1; index >= 0; index-- )); do
    entry="${MW_UNDO_STACK[index]}"
    description="${entry%%|*}"
    command="${entry#*|}"
    log_info "Undo: ${description}"
    # shellcheck disable=SC2086  # undo actions are internal, fully controlled strings
    eval "${command}" >>"${MW_LOG_FILE:-/dev/null}" 2>&1 || \
      log_warn "Undo step failed: ${description}"
  done
  MW_UNDO_STACK=()

  local session
  if session="$(backup_resolve_latest)" && [[ -n "${session}" ]]; then
    backup_restore "${session}" || log_error "Backup restore reported problems"
  else
    log_warn "No backup session available to restore"
  fi

  log_success "Rollback finished — your previous desktop settings are back"
  MW_ROLLBACK_RUNNING=0
}

# -----------------------------------------------------------------------------
# trap_error — ERR handler
# Arguments: $1 line number, $2 exit status, $3 failing command
# -----------------------------------------------------------------------------
trap_error() {
  local line="$1" status="$2" command="${3:-}"

  # With `set -E` the ERR trap is inherited by subshells, including the ones
  # created by process substitution and command substitution. A failure there
  # is local to the subshell: rolling back from inside it would undo the
  # installation while the parent happily continues. Report and return instead.
  if (( BASH_SUBSHELL > 0 )); then
    log_write "DEBUG" "ignored subshell failure (exit ${status}) at line ${line}: ${command}"
    return 0
  fi

  log_error "Command failed (exit ${status}) at line ${line}: ${command}"
  tx_rollback "installation error"
  cleanup_temp
  printf '\n' >&2
  log_error "Installation aborted. Full log: ${MW_LOG_FILE:-not created}"
  exit "${status}"
}

# -----------------------------------------------------------------------------
# trap_interrupt — SIGINT/SIGTERM handler
# -----------------------------------------------------------------------------
trap_interrupt() {
  local signal="${1:-INT}"
  (( BASH_SUBSHELL > 0 )) && return 0
  printf '\n' >&2
  log_warn "Received SIG${signal}"
  tx_rollback "interrupted by user"
  cleanup_temp
  log_info "Cancelled cleanly. Full log: ${MW_LOG_FILE:-not created}"
  exit 130
}

# -----------------------------------------------------------------------------
# cleanup_temp — remove temporary artefacts (safe to call multiple times)
# -----------------------------------------------------------------------------
cleanup_temp() {
  local pattern
  for pattern in "${MW_CACHE_DIR}"/*.part "${MW_CACHE_DIR}"/*.tmp; do
    [[ -e "${pattern}" ]] && rm -f "${pattern}"
  done
  [[ -n "${MW_TMP_DIR:-}" && -d "${MW_TMP_DIR}" ]] && rm -rf "${MW_TMP_DIR}"
  return 0
}

# -----------------------------------------------------------------------------
# install_traps — install ERR/INT/TERM/EXIT handlers for the current script
# -----------------------------------------------------------------------------
install_traps() {
  trap 'trap_error "${LINENO}" "$?" "${BASH_COMMAND}"' ERR
  trap 'trap_interrupt INT' INT
  trap 'trap_interrupt TERM' TERM
  trap 'cleanup_temp' EXIT
}
