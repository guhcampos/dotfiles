#!/bin/bash
# Runs routine workstation maintenance tasks, typically from launchd.
#
# Optionally reports every execution to a healthchecks.io ping URL, configured
# via WORKSTATION_HEALTHCHECK_URL or maintenance.healthchecks.url in the
# workstation config: /start when the run begins, /fail on errors, and the
# bare URL on success. When the homebrew-upgrade task records pending
# auto-updating casks, its list is sent as the ping body. When no URL is
# configured, nothing is pinged.
set -euo pipefail

# Resolves the path of the installed symlink so task paths and the dotfiles
# root refer to the module.
_resolve_script_path() {
  local _path="$1" _directory _target

  while [[ -L "$_path" ]]; do
    _directory="$(cd "$(dirname "$_path")" && pwd -P)"
    _target="$(readlink "$_path")"
    if [[ "$_target" == /* ]]; then
      _path="$_target"
    else
      _path="$_directory/$_target"
    fi
  done

  printf '%s\n' "$_path"
}

# Resolves the healthcheck ping URL into HEALTHCHECK_URL. The
# WORKSTATION_HEALTHCHECK_URL environment variable wins; otherwise the URL
# falls back to maintenance.healthchecks.url in the workstation config,
# because the launchd agent does not inherit the user's shell environment.
_resolve_healthcheck_url() {
  HEALTHCHECK_URL="${WORKSTATION_HEALTHCHECK_URL:-}"
  if [[ -z "$HEALTHCHECK_URL" && -r "$CONFIG_FILE" ]]; then
    HEALTHCHECK_URL="$(yq -r '.maintenance.healthchecks.url // ""' "$CONFIG_FILE" 2>/dev/null || true)"
  fi
}

# Pings the healthchecks.io URL with an optional endpoint suffix (e.g. /fail).
# When the homebrew-upgrade task recorded a pending-updates file, its contents
# are sent as the ping body. No-op when no URL is configured, and ping
# failures never affect the run.
hc_ping() {
  local endpoint="${1:-}"
  [[ -n "$HEALTHCHECK_URL" ]] || return 0
  local curl_args=(
    curl --fail --silent --output /dev/null --max-time 10 --connect-timeout 5
  )
  if [[ -s "$PENDING_UPDATES_FILE" ]]; then
    curl_args+=(--request POST --data-binary "@$PENDING_UPDATES_FILE")
  fi
  "${curl_args[@]}" "$HEALTHCHECK_URL$endpoint" || true
}

log_error() {
  local message="$1"
  guh_log "$message" | tee -a "$ERROR_LOG" >&2
}

run_task() {
  local script_path="$1"
  local task
  task="$(basename "$script_path")"
  local stdout_file stderr_file status
  stdout_file="$(mktemp "$STATE_DIR/stdout.XXXXXX")"
  stderr_file="$(mktemp "$STATE_DIR/stderr.XXXXXX")"

  guh_log "starting task: $task"
  if /bin/bash "$script_path" "$CONFIG_FILE" "$DOTFILES_ROOT" \
    >"$stdout_file" 2>"$stderr_file"; then
    status=0
  else
    status="$?"
  fi

  cat "$stdout_file"
  cat "$stderr_file" >&2
  if [[ -s "$stderr_file" ]] || ((status != 0)); then
    {
      guh_log "task $task reported an error"
      cat "$stderr_file"
      if ((status != 0)); then
        guh_log "task $task exited with status $status"
      fi
    } >>"$ERROR_LOG"
  fi

  rm -f "$stdout_file" "$stderr_file"
  guh_log "finished task: $task (status $status)"
  return "$status"
}

###############################################################################
# MAIN FLOW
###############################################################################

# launchd's default PATH excludes Homebrew; tools from the Brewfile (e.g. yq)
# are assumed installed there.
PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
export PATH

# Resolve the installed symlink so task paths and the dotfiles root refer to the module.
SCRIPT_PATH="$(_resolve_script_path "${BASH_SOURCE[0]}")"
SCRIPT_DIR="$(cd "$(dirname "$SCRIPT_PATH")" && pwd -P)"
DOTFILES_ROOT="$(cd "$SCRIPT_DIR/.." && pwd -P)"
TASK_DIR="$SCRIPT_DIR/workstation-maintenance-tasks"
STATE_DIR="${HOME}/.local/state/workstation-maintenance"
PENDING_UPDATES_FILE="$STATE_DIR/pending-updates"
CONFIG_FILE="${WORKSTATION_CONFIG_FILE:-${XDG_CONFIG_HOME:-${HOME}/.config}/guhcampos/config.yaml}"
ERROR_LOG="$STATE_DIR/error.log"

_resolve_healthcheck_url

# Extra task directories from the workstation config: wrapper repositories
# can provide their own maintenance tasks without adding them to the module.
extra_task_dirs=()
while IFS= read -r extra_task_dir; do
  [[ -n "$extra_task_dir" ]] || continue
  extra_task_dirs+=("$extra_task_dir")
done < <(yq -r '.maintenance.extra_task_dirs // [] | .[]' "$CONFIG_FILE" 2>/dev/null || true)

# Resolves a task name to its script path: built-in tasks first, then the
# extra task directories.
find_task() {
  local task="$1" extra_task_dir
  if [[ -f "$TASK_DIR/$task" ]]; then
    printf '%s\n' "$TASK_DIR/$task"
    return 0
  fi
  for extra_task_dir in ${extra_task_dirs[@]+"${extra_task_dirs[@]}"}; do
    if [[ -f "$extra_task_dir/$task" ]]; then
      printf '%s\n' "$extra_task_dir/$task"
      return 0
    fi
  done
  return 1
}

mkdir -p "$STATE_DIR"

# The error log holds only the latest execution - this is by design
: >"$ERROR_LOG"

FUNCTIONS_FILE="${XDG_CONFIG_HOME:-${HOME}/.config}/bash.d/30_functions.bash"
if [[ ! -r "$FUNCTIONS_FILE" ]]; then
  printf 'Required shell functions file is not readable: %s\n' "$FUNCTIONS_FILE" >&2
  hc_ping /fail
  exit 1
fi
# shellcheck disable=SC1090
source "$FUNCTIONS_FILE"

printf '\n'
guh_log 'workstation maintenance started'
hc_ping /start

if (($# > 1)); then
  log_error 'usage: workstation-maintenance [all|task]'
  hc_ping /fail
  exit 2
fi

REQUESTED_TASK="${1:-all}"

if [[ "$REQUESTED_TASK" == 'all' ]]; then
  TASKS=("$TASK_DIR/homebrew-upgrade" "$TASK_DIR/git-repo-maintenance" "$TASK_DIR/opencode-agents")
  for extra_task_dir in ${extra_task_dirs[@]+"${extra_task_dirs[@]}"}; do
    [[ -d "$extra_task_dir" ]] || continue
    for extra_task_path in "$extra_task_dir"/*; do
      [[ -f "$extra_task_path" ]] || continue
      TASKS+=("$extra_task_path")
    done
  done
else
  if ! requested_task_path="$(find_task "$REQUESTED_TASK")"; then
    log_error "unknown task: $REQUESTED_TASK"
    log_error 'usage: workstation-maintenance [all|task]'
    hc_ping /fail
    exit 2
  fi
  TASKS=("$requested_task_path")
fi

FAILURES=0
for task in "${TASKS[@]}"; do
  if ! run_task "$task"; then
    FAILURES=1
  fi
done

if ((FAILURES != 0)); then
  guh_log "workstation maintenance completed with errors; see $ERROR_LOG"
  hc_ping /fail
else
  guh_log 'workstation maintenance completed successfully'
  hc_ping
fi

# Keep the next run's /start ping free of a stale pending-updates body.
rm -f "$PENDING_UPDATES_FILE"
