#!/usr/bin/env bash
# Deterministic scope and test-integrity check.
# Usage:
#   tools/guard.sh [--baseline <file>] <workspace> <base-branch> <ticket.md>
#   tools/guard.sh --snapshot <workspace> <out-file>
#
# Fails (exit 1) on:
# - a file outside the ticket "## Allow" globs (* stays in one directory; ** crosses directories)
# - an empty "## Allow" list when files changed
# - a pre-existing baseline dirty file that overlaps "## Allow" (Direct Execution)
# - a pre-existing baseline dirty file outside "## Allow" that was modified or reverted (Direct Execution)
# - deleted test files matching TEST_PATH_RE
# - skip/only/todo markers added in modified or newly created (untracked) test files
# - fewer assertion lines than the base across test files
# - any commit above the base (or any HEAD movement from the snapshot HEAD in Direct Execution)
# Patterns come from tools/workflow.conf. Bash 3.2+ compatible (macOS, Linux, Windows Git Bash).
set -f
. "$(cd "$(dirname "$0")" && pwd)/workflow.conf"

NL=$'\n'

abs_path() {
  local p="$1"
  local dir
  dir="$(dirname "$p")"
  mkdir -p "$dir"
  printf '%s/%s\n' "$(cd "$dir" && pwd)" "$(basename "$p")"
}

# Batch-hash an array of paths in one `git hash-object --stdin-paths` call (fast on Windows, Bash 3.2 safe).
# Populates global indexed array `HASH_RESULTS` aligned 1:1 with the input arguments.
compute_hashes_array() {
  HASH_RESULTS=()
  local exist_list=""
  local -a exist_idx=()
  local i=0 f
  for f in "$@"; do
    if [ -e "$f" ] || [ -L "$f" ]; then
      HASH_RESULTS[$i]="UNHASHABLE"
      exist_idx+=("$i")
      exist_list="${exist_list}${f}${NL}"
    else
      HASH_RESULTS[$i]="DELETED"
    fi
    i=$((i + 1))
  done
  if [ -n "$exist_list" ]; then
    local j=0 h
    while IFS= read -r h; do
      h="${h%$'\r'}"
      if [ "$j" -lt "${#exist_idx[@]}" ]; then
        HASH_RESULTS[${exist_idx[$j]}]="$h"
      fi
      j=$((j + 1))
    done < <(printf '%s' "$exist_list" | git hash-object --stdin-paths 2>/dev/null || true)
  fi
}

# Snapshot mode: lock current HEAD commit SHA and record current dirty (tracked + untracked) files for Direct Execution.
if [ "${1:-}" = "--snapshot" ]; then
  WS="${2:?workspace required for --snapshot}"
  OUT="${3:?output file required for --snapshot}"
  OUT="$(abs_path "$OUT")"
  cd "$WS"
  snap_head="$(git rev-parse HEAD)"
  printf '#HEAD\t%s\n' "$snap_head" > "$OUT"
  snap_files=()
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    snap_files+=("$f")
  done < <({
    git diff --name-only HEAD 2>/dev/null || true
    git ls-files --others --exclude-standard 2>/dev/null || true
  } | sort -u)
  if [ "${#snap_files[@]}" -gt 0 ]; then
    compute_hashes_array "${snap_files[@]}"
    for ((i = 0; i < ${#snap_files[@]}; i++)); do
      printf '%s\t%s\n' "${HASH_RESULTS[$i]}" "${snap_files[$i]}" >> "$OUT"
    done
  fi
  short_head="$(git rev-parse --short HEAD)"
  echo "guard snapshot: HEAD=$short_head, ${#snap_files[@]} dirty file(s) recorded -> $OUT"
  exit 0
fi

BASELINE=""
if [ "${1:-}" = "--baseline" ]; then
  BASELINE="${2:?baseline file required after --baseline}"
  if [ ! -f "$BASELINE" ]; then
    echo "guard.sh: baseline file not found: $BASELINE" >&2
    exit 2
  fi
  BASELINE="$(cd "$(dirname "$BASELINE")" && pwd)/$(basename "$BASELINE")"
  shift 2
fi

if [ "$#" -lt 3 ]; then
  echo "usage: guard.sh [--baseline <file>] <workspace> <base-branch> <ticket.md>" >&2
  echo "       guard.sh --snapshot <workspace> <out-file>" >&2
  exit 2
fi

WT="$1"; BASE="$2"; T="$3"
T="$(cd "$(dirname "$T")" && pwd)/$(basename "$T")"   # absolute: we cd into the workspace below
cd "$WT"
allow="$(tr -d '\r' < "$T" | awk '/^## Allow/{f=1;next} /^## /{f=0} f && /^- `/{sub(/^- `/,"");sub(/`.*$/,"");print}')"

# Convert each Allow glob to a POSIX ERE (* = non-slash, **/ = optional subdirs, ** = any, ? = single non-slash).
allow_res="$(printf '%s\n' "$allow" | awk '
  NF == 0 { next }
  {
    g = $0
    sub(/^\.\//, "", g)
    n = length(g)
    out = "^"
    i = 1
    while (i <= n) {
      c = substr(g, i, 1)
      if (c == "*") {
        if (substr(g, i + 1, 1) == "*") {
          if (substr(g, i + 2, 1) == "/") {
            out = out "(.*/)?"
            i += 3
          } else {
            out = out ".*"
            i += 2
          }
        } else {
          out = out "[^/]*"
          i += 1
        }
      } else if (c == "?") {
        out = out "[^/]"
        i += 1
      } else if (index(".+^$()|[]{}\\", c) > 0) {
        out = out "\\" c
        i += 1
      } else {
        out = out c
        i += 1
      }
    }
    print out "$"
  }
')"

is_allowed() {
  local f="$1"
  local re
  while IFS= read -r re; do
    [ -z "$re" ] && continue
    if printf '%s\n' "$f" | grep -Eq "$re"; then return 0; fi
  done <<< "$allow_res"
  return 1
}

fail=0
SNAP_HEAD=""
base_files=()
base_hashes=()
untouched_baseline=""

if [ -n "$BASELINE" ]; then
  while IFS=$'\t' read -r col1 col2; do
    col1="${col1%$'\r'}"
    col2="${col2%$'\r'}"
    [ -z "$col1" ] && continue
    if [ "$col1" = "#HEAD" ]; then
      SNAP_HEAD="$col2"
      continue
    fi
    [ -z "$col2" ] && continue
    base_hashes+=("$col1")
    base_files+=("$col2")
  done < "$BASELINE"
fi

if [ -n "$SNAP_HEAD" ]; then
  MB="$SNAP_HEAD"
else
  MB="$(git merge-base "$BASE" HEAD)"
fi

# Compare baseline dirty files against current state (zero per-file forks).
if [ "${#base_files[@]}" -gt 0 ]; then
  compute_hashes_array "${base_files[@]}"
  untouched_baseline="$NL"
  for ((i = 0; i < ${#base_files[@]}; i++)); do
    bf="${base_files[$i]}"
    bh="${base_hashes[$i]}"
    ch="${HASH_RESULTS[$i]}"
    if is_allowed "$bf"; then
      echo "BASELINE-ALLOW-OVERLAP: $bf (pre-existing dirty file overlaps ## Allow; commit/stash it or use Isolated Execution)"
      fail=1
    elif [ "$ch" != "$bh" ]; then
      echo "BASELINE-MODIFIED: $bf (pre-existing dirty file altered or reverted outside Allow)"
      fail=1
    else
      untouched_baseline="${untouched_baseline}${bf}${NL}"
    fi
  done
fi

is_untouched_baseline() {
  [ -n "$untouched_baseline" ] || return 1
  case "$untouched_baseline" in
    *"${NL}$1${NL}"*) return 0 ;;
    *) return 1 ;;
  esac
}

raw_untracked="$(git ls-files --others --exclude-standard)"
raw_tracked="$(git diff --name-only "$MB")"

untracked=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if is_untouched_baseline "$f"; then continue; fi
  untracked="${untracked}${f}${NL}"
done <<< "$raw_untracked"

tracked_changed=""
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if is_untouched_baseline "$f"; then continue; fi
  tracked_changed="${tracked_changed}${f}${NL}"
done <<< "$raw_tracked"

changed="$( { printf '%s' "$tracked_changed"; printf '%s' "$untracked"; } | sort -u)"

if [ -n "$changed" ] && [ -z "$allow_res" ]; then
  echo "NO-ALLOW-LIST: ticket has no ## Allow globs"
  fail=1
fi

while IFS= read -r f; do
  [ -z "$f" ] && continue
  if ! is_allowed "$f"; then echo "OUT-OF-SCOPE: $f"; fail=1; fi
done <<< "$changed"

while IFS= read -r f; do
  [ -z "$f" ] && continue
  if is_untouched_baseline "$f"; then continue; fi
  printf '%s\n' "$f" | grep -Eq "$TEST_PATH_RE" && { echo "TEST-DELETED: $f"; fail=1; }
done <<< "$(git diff --diff-filter=D --name-only "$MB")"

# Inspect only files matching TEST_PATH_RE for SKIP_RE and ASSERT_RE.
test_diff_files=()
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if printf '%s\n' "$f" | grep -Eq "$TEST_PATH_RE"; then
    test_diff_files+=("$f")
  fi
done <<< "$tracked_changed"

d=""
if [ "${#test_diff_files[@]}" -gt 0 ]; then
  d="$(git diff -U0 "$MB" -- "${test_diff_files[@]}")"
fi

skip_hit=0
if [ -n "$d" ] && printf '%s\n' "$d" | grep -E '^\+' | grep -Ev '^\+\+\+ ' | sed 's/^+//' | grep -Eq "$SKIP_RE"; then
  skip_hit=1
fi

# Also scan newly created (untracked) test files for skip markers and assertion additions.
add_untracked=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  if printf '%s\n' "$f" | grep -Eq "$TEST_PATH_RE" && [ -f "$f" ]; then
    if grep -Eq "$SKIP_RE" "$f"; then
      skip_hit=1
    fi
    c="$(grep -Ec "$ASSERT_RE" "$f" || true)"
    add_untracked=$((add_untracked + c))
  fi
done <<< "$untracked"

if [ "$skip_hit" = 1 ]; then
  echo "TEST-WEAKENED: skip/only/todo marker added"
  fail=1
fi

rem=0
add_diff=0
if [ -n "$d" ]; then
  rem="$(printf '%s\n' "$d" | grep -E '^-' | grep -Ev '^--- ' | sed 's/^-//' | grep -Ec "$ASSERT_RE" || true)"
  add_diff="$(printf '%s\n' "$d" | grep -E '^\+' | grep -Ev '^\+\+\+ ' | sed 's/^+//' | grep -Ec "$ASSERT_RE" || true)"
fi
add=$((add_diff + add_untracked))
if [ "$rem" -gt "$add" ]; then
  echo "ASSERTIONS-REDUCED: removed $rem assertion lines, added $add"
  fail=1
fi

if [ -n "$SNAP_HEAD" ]; then
  cur_head="$(git rev-parse HEAD)"
  if [ "$cur_head" != "$SNAP_HEAD" ]; then
    echo "COMMITTED: HEAD moved from $SNAP_HEAD to $cur_head; subagents must not commit"
    fail=1
  fi
else
  n="$(git rev-list --count "$MB"..HEAD)"
  if [ "$n" -gt 0 ]; then
    echo "COMMITTED: $n commit(s) above base; subagents must not commit"
    fail=1
  fi
fi

[ "$fail" = 0 ] && echo "guard: OK"
exit "$fail"
