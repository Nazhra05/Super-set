#!/usr/bin/env bash
# Deterministic scope and test-integrity check. Usage: tools/guard.sh <worktree> <base-branch> <ticket.md>
# Fails (exit 1) on:
# - a file outside the ticket "## Allow" globs (* stays in one directory; ** crosses directories)
# - an empty "## Allow" list when files changed
# - deleted test files matching TEST_PATH_RE
# - skip/only/todo markers added in modified or newly created (untracked) test files
# - fewer assertion lines than the base across test files
# - any commit on the branch above the base (subagents must not commit; run guard before the router commits)
# Patterns come from tools/workflow.conf.
set -f
. "$(cd "$(dirname "$0")" && pwd)/workflow.conf"
WT="${1:?worktree}"; BASE="${2:?base branch}"; T="${3:?ticket}"
T="$(cd "$(dirname "$T")" && pwd)/$(basename "$T")"   # absolute: we cd into the worktree below
cd "$WT"
MB="$(git merge-base "$BASE" HEAD)"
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

fail=0
untracked="$(git ls-files --others --exclude-standard)"
tracked_changed="$(git diff --name-only "$MB")"
changed="$( { printf '%s\n' "$tracked_changed"; printf '%s\n' "$untracked"; } | sort -u)"

if [ -n "$changed" ] && [ -z "$allow_res" ]; then
  echo "NO-ALLOW-LIST: ticket has no ## Allow globs"
  fail=1
fi

while IFS= read -r f; do
  [ -z "$f" ] && continue
  ok=0
  while IFS= read -r re; do
    [ -z "$re" ] && continue
    if printf '%s\n' "$f" | grep -Eq "$re"; then ok=1; break; fi
  done <<< "$allow_res"
  if [ "$ok" = 0 ]; then echo "OUT-OF-SCOPE: $f"; fail=1; fi
done <<< "$changed"

while IFS= read -r f; do
  [ -z "$f" ] && continue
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

n="$(git rev-list --count "$MB"..HEAD)"
if [ "$n" -gt 0 ]; then echo "COMMITTED: $n commit(s) above base; subagents must not commit"; fail=1; fi
[ "$fail" = 0 ] && echo "guard: OK"
exit "$fail"
