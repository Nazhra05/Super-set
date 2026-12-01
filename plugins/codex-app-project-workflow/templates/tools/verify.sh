#!/usr/bin/env bash
# Run the ticket's Done criteria. Usage: tools/verify.sh <worktree> <ticket.md>
# Runs each non-comment line of the ```verify block inside the worktree.
# Quiet on pass (last 3 non-empty lines + exit=0; set VERIFY_VERBOSE=1 for full tail);
# verbose on failure (last 30 lines + exit code) so logs stay lean in agent context.
# Fails (exit 1) if no ```verify block or no runnable commands are found.
WT="${1:?worktree}"; T="${2:?ticket}"
CONF="$(cd "$(dirname "$0")" && pwd)/workflow.conf"
ENV_TIMEOUT="${VERIFY_TIMEOUT:-}"
VERIFY_TIMEOUT=0
if [ -f "$CONF" ]; then
  . "$CONF"
fi
if [ -n "$ENV_TIMEOUT" ]; then
  VERIFY_TIMEOUT="$ENV_TIMEOUT"
fi
T="$(cd "$(dirname "$T")" && pwd)/$(basename "$T")"   # absolute: we cd into the worktree below
cd "$WT"
cmds="$(tr -d '\r' < "$T" | awk '/^```verify[[:space:]]*$/{f=1;next} /^```[[:space:]]*$/{f=0} f')"
rc=0
ran=0
while IFS= read -r c; do
  trimmed="$(printf '%s' "$c" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  [ -z "$trimmed" ] && continue
  case "$trimmed" in
    \#*) continue ;;
  esac
  ran=$((ran + 1))
  echo "\$ $c"
  if [ "${VERIFY_TIMEOUT:-0}" -gt 0 ] 2>/dev/null && command -v timeout >/dev/null 2>&1; then
    out="$(timeout "$VERIFY_TIMEOUT" bash -c "$c" 2>&1)"; e=$?
    if [ "$e" -eq 124 ]; then
      out="$out"$'\n'"verify.sh: command timed out after ${VERIFY_TIMEOUT}s"
    fi
  else
    out="$(bash -c "$c" 2>&1)"; e=$?
  fi
  if [ "$e" -eq 0 ] && [ "${VERIFY_VERBOSE:-0}" != 1 ]; then
    if [ -n "$out" ]; then
      non_empty="$(printf '%s\n' "$out" | grep -cv '^[[:space:]]*$' || true)"
      if [ "${non_empty:-0}" -gt 3 ]; then
        echo "... ($((non_empty - 3)) lines hidden on pass; set VERIFY_VERBOSE=1 for full tail)"
      fi
      printf '%s\n' "$out" | grep -v '^[[:space:]]*$' | tail -n 3 || true
    fi
  else
    if [ -n "$out" ]; then
      printf '%s\n' "$out" | tail -n 30
    fi
  fi
  echo "exit=$e"
  [ "$e" -eq 0 ] || rc=1
done <<< "$cmds"
if [ "$ran" -eq 0 ]; then
  echo "verify.sh: no runnable commands found in \`\`\`verify block of $T" >&2
  exit 1
fi
exit "$rc"
