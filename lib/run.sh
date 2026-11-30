# shellcheck shell=bash
# Shared by the scripts that make calls: print each meaningful command with a "+ " prefix, like `set -x` but readable.
# Source it:  . "$ROOT/lib/run.sh"
# Messages go to stderr, so they never end up in a file or variable that a command's output is captured into.
show() { printf '+ %s\n' "$*" >&2; }
run()  { show "$@"; "$@"; }

# For ssh to $SSH_USER@$HOST_IP: print one line, with a long remote script flattened and cut at 240 characters.
show_ssh() {
  local c="$*"
  c="${c//$'\n'/ }"
  [ "${#c}" -gt 240 ] && c="${c:0:240} ..."
  printf "+ ssh %s '%s'\n" "$SSH_USER@$HOST_IP" "$c" >&2
}
