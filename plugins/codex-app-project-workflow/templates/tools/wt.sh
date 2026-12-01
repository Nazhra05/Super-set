#!/usr/bin/env bash
# Manage a ticket worktree. Usage: tools/wt.sh add|rm|check|land <repo-alias> <TICKET-ID> [args...]
# Repos and working branches come from tools/workflow.conf:
#   alias|path relative to project root|working branch[|repo-specific install command]
# Worktree: <root>/_wt/<ID>-<alias>, branch t/<ID>.
# Files in COPY_FILES are copied by name only (never read).
# LAND_MODE in workflow.conf: 'merge' (default, merge --no-ff into working branch) or 'pr' (push branch and open PR).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/tools/workflow.conf"
usage() { echo "usage: wt.sh add|rm|check|land <repo-alias> <ID> [commit-msg] [ticket-path]; aliases: $(echo "$REPOS" | awk -F'|' 'NF>=3{printf "%s ", $1}')" >&2; exit 2; }
ACTION="${1:-}"; ALIAS="${2:-}"; ID="${3:-}"
[ -n "$ALIAS" ] && [ -n "$ID" ] || usage
line="$(printf '%s\n' "$REPOS" | tr -d '\r' | awk -F'|' -v a="$ALIAS" 'NF>=3 && $1==a {print; exit}')"
[ -n "$line" ] || usage
REPO_REL="$(printf '%s' "$line" | cut -d'|' -f2 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
REPO="$ROOT/$REPO_REL"
BASE="$(printf '%s' "$line" | cut -d'|' -f3 | tr -d '[:space:]')"
REPO_INSTALL_CMD="$(printf '%s' "$line" | cut -d'|' -f4- | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
EFFECTIVE_INSTALL="${REPO_INSTALL_CMD:-${INSTALL_CMD:-}}"
MODE="${LAND_MODE:-merge}"
WT="$ROOT/_wt/$ID-$ALIAS"; BR="t/$ID"

case "$ACTION" in
  add)
    git -C "$REPO" worktree add -b "$BR" "$WT" "$BASE"
    for f in ${COPY_FILES:-}; do
      if [ -f "$REPO/$f" ]; then
        mkdir -p "$(dirname "$WT/$f")"
        cp "$REPO/$f" "$WT/$f"
      fi
    done
    if [ -n "$EFFECTIVE_INSTALL" ]; then
      (cd "$WT" && bash -c "$EFFECTIVE_INSTALL")
    fi
    echo "worktree: $WT  branch: $BR  base: $BASE"
    ;;
  check)
    TICKET="${4:-$ROOT/tickets/$ID.md}"
    bash "$ROOT/tools/guard.sh" "$WT" "$BASE" "$TICKET"
    bash "$ROOT/tools/verify.sh" "$WT" "$TICKET"
    git -C "$WT" diff --stat "$BASE"
    ;;
  land)
    MSG="${4:?commit message required for wt.sh land}"
    TICKET="${5:-$ROOT/tickets/$ID.md}"
    case "$MODE" in
      merge)
        cur_br="$(git -C "$REPO" symbolic-ref --short HEAD 2>/dev/null || true)"
        if [ "$cur_br" != "$BASE" ]; then
          echo "wt.sh land: main checkout $REPO is on '${cur_br:-DETACHED}', expected '$BASE'; switch branches first" >&2
          exit 1
        fi
        # Allow uncommitted workflow docs (TODO.md, HANDOFF.md, PRD.md, DECISIONS.md, ARCHITECTURE.md, tickets/*)
        # in single-repo setups, but refuse if any other tracked/staged file is dirty in the main checkout.
        non_doc_dirty="$(git -C "$REPO" status --porcelain --untracked-files=no 2>/dev/null | awk '{
          p = substr($0, 4)
          if (p !~ /^(TODO|HANDOFF|PRD|DECISIONS|ARCHITECTURE)\.md$/ && p !~ /^tickets\//) print
        }')"
        if [ -n "$non_doc_dirty" ]; then
          echo "wt.sh land: main checkout $REPO has uncommitted non-doc changes; commit or stash them first:" >&2
          printf '%s\n' "$non_doc_dirty" >&2
          exit 1
        fi
        bash "$ROOT/tools/guard.sh" "$WT" "$BASE" "$TICKET"
        git -C "$WT" add -A
        git -C "$WT" commit -m "$MSG"
        if ! git -C "$REPO" merge --no-ff "$BR" -m "Merge branch '$BR' ($ID)"; then
          git -C "$REPO" merge --abort 2>/dev/null || true
          git -C "$WT" reset --soft HEAD~1
          echo "wt.sh land: merge failed; aborted merge on $BASE and restored uncommitted changes in $WT" >&2
          exit 1
        fi
        if ! bash "$ROOT/tools/verify.sh" "$REPO" "$TICKET"; then
          echo "wt.sh land: post-merge verify failed on $BASE; rolling back merge and keeping worktree $WT" >&2
          git -C "$REPO" reset --merge HEAD~1
          git -C "$WT" reset --soft HEAD~1
          exit 1
        fi
        git -C "$REPO" worktree remove --force "$WT"
        git -C "$REPO" branch -d "$BR"
        echo "landed: $ID on $BASE"
        ;;
      pr)
        bash "$ROOT/tools/guard.sh" "$WT" "$BASE" "$TICKET"
        bash "$ROOT/tools/verify.sh" "$WT" "$TICKET"
        git -C "$WT" add -A
        git -C "$WT" commit -m "$MSG"
        git -C "$WT" push -u origin "$BR"
        if command -v gh >/dev/null 2>&1 && gh auth status >/dev/null 2>&1; then
          (cd "$WT" && gh pr create --base "$BASE" --head "$BR" --title "$MSG" --body "Ticket: $ID (verified with tools/guard.sh and tools/verify.sh)")
        else
          echo "wt.sh land (pr): pushed branch '$BR' to origin; open a PR targeting '$BASE' (gh CLI not available or not authenticated)."
        fi
        git -C "$REPO" worktree remove --force "$WT"
        echo "landed (pr): $ID pushed as $BR targeting $BASE"
        ;;
      *)
        echo "wt.sh land: unknown LAND_MODE '$MODE' (expected 'merge' or 'pr')" >&2
        exit 2
        ;;
    esac
    ;;
  rm)
    # `worktree remove --force` discards uncommitted work. Refuse unless the tree is clean
    # (ignored files such as .env and node_modules do not count) or WT_DISCARD=1.
    dirty="$(git -C "$WT" status --porcelain 2>/dev/null)"
    if [ -n "$dirty" ] && [ "${WT_DISCARD:-0}" != 1 ]; then
      echo "wt.sh rm: $WT has uncommitted changes; commit them or rerun with WT_DISCARD=1:" >&2
      echo "$dirty" >&2
      exit 1
    fi
    git -C "$REPO" worktree remove --force "$WT"
    git -C "$REPO" branch -d "$BR"   # refuses if unmerged; use branch -D by hand after deciding
    ;;
  *) usage ;;
esac
