#!/usr/bin/env bash
# Manage a ticket worktree.
# Usage:
#   tools/wt.sh add <repo-alias> <TICKET-ID> [--fresh-deps]
#   tools/wt.sh check <repo-alias> <TICKET-ID> [ticket-path]
#   tools/wt.sh land <repo-alias> <TICKET-ID> "<commit-msg>" [ticket-path]
#   tools/wt.sh rm <repo-alias> <TICKET-ID>
#   tools/wt.sh status [repo-alias]
#
# Repos and working branches come from tools/workflow.conf:
#   alias|path relative to project root|working branch[|repo-specific install command]
# Worktree: <root>/_wt/<ID>-<alias>, branch t/<ID>.
# Files in COPY_FILES are copied by name only (never read).
# WORKTREE_LINK_DIRS in workflow.conf: optional newline-separated `dir|lockfile` pairs to link read-only
#   directories from main via NTFS junction (Windows) or symlink (POSIX) when lockfile matches.
# RESIDUAL_CACHE_DIRS in workflow.conf: space-separated ignored cache dir names safe to clean if git
#   worktree remove leaves behind an empty reparse-point shell on Windows.
# LAND_MODE in workflow.conf: 'merge' (default, merge --no-ff into working branch) or 'pr' (push branch and open PR).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
. "$ROOT/tools/workflow.conf"

usage() {
  echo "usage: wt.sh add|rm|check|land|status <repo-alias> [ID] [args...]; aliases: $(echo "$REPOS" | awk -F'|' 'NF>=3{printf "%s ", $1}')" >&2
  exit 2
}

is_windows() {
  case "$(uname -s 2>/dev/null || true)" in
    MINGW*|MSYS*|CYGWIN*) return 0 ;;
    *) return 1 ;;
  esac
}

is_link_or_junction() {
  local p="$1"
  if [ -L "$p" ]; then
    return 0
  fi
  if is_windows && [ -e "$p" ]; then
    local parent base
    parent="$(dirname "$p")"
    base="$(basename "$p")"
    if cmd //c dir //aL "$(cygpath -w "$parent")" 2>/dev/null | grep -Eiq "<(JUNCTION|SYMLINKD?)>.*${base}[[:space:]]*(\[|$)"; then
      return 0
    fi
  fi
  return 1
}

# Print normalized `dir|lockfile` entries from WORKTREE_LINK_DIRS (skipping blank and # comment lines).
list_link_entries() {
  [ -n "${WORKTREE_LINK_DIRS:-}" ] || return 0
  printf '%s\n' "$WORKTREE_LINK_DIRS" | tr -d '\r' | awk '
    {
      gsub(/^[[:space:]]+|[[:space:]]+$/, "", $0)
      if ($0 == "" || substr($0, 1, 1) == "#") next
      print $0
    }
  '
}

unlink_one_dir() {
  local target="$1"
  if ! is_link_or_junction "$target"; then
    return 0
  fi
  if is_windows; then
    cmd //c rmdir "$(cygpath -w "$target")" >/dev/null
  else
    rm -f "$target"
  fi
  if [ -e "$target" ] || [ -L "$target" ]; then
    echo "wt.sh: refused to remove worktree because linked directory could not be unlinked safely: $target" >&2
    exit 1
  fi
}

unlink_worktree_links() {
  local wt_dir="$1"
  local entry dir
  while IFS= read -r entry; do
    [ -z "$entry" ] && continue
    dir="$(printf '%s' "$entry" | cut -d'|' -f1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [ -n "$dir" ] || continue
    unlink_one_dir "$wt_dir/$dir"
  done < <(list_link_entries)
  # Defensive fallback if node_modules was linked earlier before workflow.conf changed.
  unlink_one_dir "$wt_dir/node_modules"
}

# On Windows, build caches (such as .next, .nuxt, .turbo) can create NTFS reparse points that
# `git worktree remove --force` leaves behind as an empty shell. Only clean up after git has
# unregistered the worktree and only when every remaining top-level entry is in RESIDUAL_CACHE_DIRS.
clean_residual_wt_dir() {
  local repo_dir="$1"
  local wt_dir="$2"
  local cache_dirs="${RESIDUAL_CACHE_DIRS:-.next .nuxt .turbo}"
  [ -d "$wt_dir" ] || return 0
  case "$wt_dir" in
    "$ROOT/_wt/"*) ;;
    *) return 0 ;;
  esac
  local wt_match="$wt_dir"
  if is_windows; then
    wt_match="$(cygpath -m "$wt_dir")"
  fi
  if git -C "$repo_dir" worktree list --porcelain | grep -Fiqx "worktree $wt_match"; then
    return 0
  fi

  local item name allowed found_other=0
  for item in "$wt_dir"/* "$wt_dir"/.[!.]* "$wt_dir"/..?*; do
    [ -e "$item" ] || [ -L "$item" ] || continue
    name="$(basename "$item")"
    allowed=0
    for c in $cache_dirs; do
      if [ "$name" = "$c" ]; then
        allowed=1
        break
      fi
    done
    if [ "$allowed" = 0 ]; then
      found_other=1
      break
    fi
  done

  if [ "$found_other" = 1 ]; then
    echo "wt.sh: residual files outside RESIDUAL_CACHE_DIRS remain in $wt_dir; leaving directory intact for inspection" >&2
    return 0
  fi

  for c in $cache_dirs; do
    if [ -e "$wt_dir/$c" ] || [ -L "$wt_dir/$c" ]; then
      if is_windows; then
        cmd //c "rd /s /q \"$(cygpath -w "$wt_dir/$c")\"" >/dev/null 2>&1 || true
      else
        rm -rf "$wt_dir/$c" 2>/dev/null || true
      fi
    fi
  done
  if is_windows; then
    cmd //c "rmdir \"$(cygpath -w "$wt_dir")\"" >/dev/null 2>&1 || true
  else
    rmdir "$wt_dir" 2>/dev/null || true
  fi
}

prepare_deps() {
  local repo_dir="$1"
  local wt_dir="$2"
  local fresh_deps="$3"
  local configured=0 linked=0 all_matched=1
  local entry dir lockfile

  if [ "$fresh_deps" != "1" ]; then
    while IFS= read -r entry; do
      [ -z "$entry" ] && continue
      dir="$(printf '%s' "$entry" | cut -d'|' -f1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
      lockfile="$(printf '%s' "$entry" | cut -d'|' -f2- | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
      [ "$lockfile" = "$entry" ] && lockfile=""
      [ -n "$dir" ] || continue
      configured=$((configured + 1))

      if [ ! -d "$repo_dir/$dir" ]; then
        all_matched=0
        continue
      fi
      if [ -e "$wt_dir/$dir" ] || [ -L "$wt_dir/$dir" ]; then
        all_matched=0
        continue
      fi
      if [ -n "$lockfile" ]; then
        if [ ! -f "$repo_dir/$lockfile" ] || [ ! -f "$wt_dir/$lockfile" ] || ! cmp -s "$repo_dir/$lockfile" "$wt_dir/$lockfile"; then
          all_matched=0
          continue
        fi
      fi

      mkdir -p "$(dirname "$wt_dir/$dir")"
      if is_windows; then
        cmd //c mklink //J "$(cygpath -w "$wt_dir/$dir")" "$(cygpath -w "$repo_dir/$dir")" >/dev/null
      else
        ln -s "$repo_dir/$dir" "$wt_dir/$dir"
      fi
      # A trailing-slash `.gitignore` rule (e.g. `node_modules/`) matches directories but NOT POSIX symlinks.
      # Record `/<dir>` in git's local info/exclude so symlinks stay ignored by status, guard.sh, and git add -A.
      local clean_dir exclude_dir exclude_file
      clean_dir="${dir#./}"
      clean_dir="${clean_dir%/}"
      exclude_dir="$(cd "$wt_dir" && cd "$(git rev-parse --git-common-dir)" && pwd)/info"
      exclude_file="$exclude_dir/exclude"
      mkdir -p "$exclude_dir"
      if [ ! -f "$exclude_file" ] || ! grep -Fqx "/$clean_dir" "$exclude_file"; then
        printf '/%s\n' "$clean_dir" >> "$exclude_file"
      fi
      linked=$((linked + 1))
      if [ -n "$lockfile" ]; then
        echo "deps: linked $dir (lockfile $lockfile matches; use --fresh-deps when changing dependencies)"
      else
        echo "deps: linked $dir (use --fresh-deps to skip linking)"
      fi
    done < <(list_link_entries)
  fi

  if [ "$configured" -gt 0 ] && [ "$linked" -eq "$configured" ] && [ "$all_matched" = "1" ]; then
    return 0
  fi

  if [ -n "$EFFECTIVE_INSTALL" ]; then
    (cd "$wt_dir" && bash -c "$EFFECTIVE_INSTALL")
    echo "deps: installed via $EFFECTIVE_INSTALL"
  fi
}

lockfile_changed_in_head() {
  local repo_dir="$1"
  local changed_files entry lockfile
  changed_files="$(git -C "$repo_dir" diff --name-only HEAD~1 HEAD 2>/dev/null || true)"
  [ -n "$changed_files" ] || return 1
  while IFS= read -r entry; do
    [ -z "$entry" ] && continue
    lockfile="$(printf '%s' "$entry" | cut -d'|' -f2- | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [ "$lockfile" = "$entry" ] && lockfile=""
    [ -n "$lockfile" ] || continue
    if printf '%s\n' "$changed_files" | grep -Fqx "$lockfile"; then
      echo "$lockfile"
      return 0
    fi
  done < <(list_link_entries)
  return 1
}

count_wt_links() {
  local wt_dir="$1"
  local count=0 entry dir
  while IFS= read -r entry; do
    [ -z "$entry" ] && continue
    dir="$(printf '%s' "$entry" | cut -d'|' -f1 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
    [ -n "$dir" ] || continue
    if is_link_or_junction "$wt_dir/$dir"; then
      count=$((count + 1))
    fi
  done < <(list_link_entries)
  echo "$count"
}

ACTION="${1:-}"
[ -n "$ACTION" ] || usage

# Read-only status inspection works with or without an explicit alias.
if [ "$ACTION" = "status" ]; then
  ALIAS="${2:-$(printf '%s\n' "$REPOS" | tr -d '\r' | awk -F'|' 'NF>=3{print $1; exit}')}"
  line="$(printf '%s\n' "$REPOS" | tr -d '\r' | awk -F'|' -v a="$ALIAS" 'NF>=3 && $1==a {print; exit}')"
  [ -n "$line" ] || usage
  REPO_REL="$(printf '%s' "$line" | cut -d'|' -f2 | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"
  REPO="$ROOT/$REPO_REL"
  BASE="$(printf '%s' "$line" | cut -d'|' -f3 | tr -d '[:space:]')"

  echo "=== Registered worktrees ($ALIAS, base=$BASE) ==="
  registered_names=""
  while IFS= read -r wt_line; do
    case "$wt_line" in
      "worktree "*)
        wt_path="${wt_line#worktree }"
        wt_branch="$(git -C "$wt_path" symbolic-ref --short HEAD 2>/dev/null || echo "DETACHED")"
        wt_head="$(git -C "$wt_path" rev-parse --short HEAD 2>/dev/null || echo "?")"
        wt_dirty="$(git -C "$wt_path" status --porcelain 2>/dev/null | wc -l | tr -d '[:space:]')"
        wt_ahead="$(git -C "$REPO" rev-list --count "$BASE..$wt_head" 2>/dev/null || echo "0")"
        link_cnt="$(count_wt_links "$wt_path")"
        printf '  %s  [%s @ %s]  dirty=%s  ahead=%s  links=%s\n' "$wt_path" "$wt_branch" "$wt_head" "$wt_dirty" "$wt_ahead" "$link_cnt"
        case "$wt_path" in
          *"/_wt/"*)
            registered_names="${registered_names}$(basename "$wt_path")"$'\n'
            ;;
        esac
        ;;
    esac
  done < <(git -C "$REPO" worktree list --porcelain)

  echo "=== Unregistered directories in _wt/ (read-only) ==="
  found_ghost=0
  if [ -d "$ROOT/_wt" ]; then
    for d in "$ROOT/_wt"/*; do
      [ -d "$d" ] || continue
      name="$(basename "$d")"
      if ! printf '%s' "$registered_names" | grep -Fqx "$name"; then
        found_ghost=1
        echo "  _wt/$name (unregistered leftover)"
      fi
    done
  fi
  [ "$found_ghost" = 0 ] && echo "  (none)"
  exit 0
fi

ALIAS="${2:-}"; ID="${3:-}"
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
    FRESH_DEPS=0
    if [ "${4:-}" = "--fresh-deps" ]; then
      FRESH_DEPS=1
    fi
    git -C "$REPO" worktree add -b "$BR" "$WT" "$BASE"
    for f in ${COPY_FILES:-}; do
      if [ -f "$REPO/$f" ]; then
        mkdir -p "$(dirname "$WT/$f")"
        cp "$REPO/$f" "$WT/$f"
      fi
    done
    prepare_deps "$REPO" "$WT" "$FRESH_DEPS"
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
        # Collect files modified or added in the ticket worktree.
        wt_files="$({
          git -C "$WT" diff --name-only "$BASE" 2>/dev/null || true
          git -C "$WT" ls-files --others --exclude-standard 2>/dev/null || true
        } | sort -u)"
        # Refuse only when uncommitted dirty files on main overlap with files touched by the ticket.
        main_dirty="$({
          git -C "$REPO" diff --name-only HEAD 2>/dev/null || true
          git -C "$REPO" ls-files --others --exclude-standard 2>/dev/null || true
        } | sort -u)"
        overlap=""
        while IFS= read -r mf; do
          [ -z "$mf" ] && continue
          if printf '%s\n' "$wt_files" | grep -Fqx "$mf"; then
            overlap="${overlap}${mf}"$'\n'
          fi
        done <<< "$main_dirty"
        if [ -n "$overlap" ]; then
          echo "wt.sh land: main checkout $REPO has uncommitted changes overlapping this ticket:" >&2
          printf '%s' "$overlap" >&2
          exit 1
        fi
        if [ -n "$main_dirty" ]; then
          echo "wt.sh land: main checkout has unrelated uncommitted changes (zero file overlap); preserving them"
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
        changed_lock="$(lockfile_changed_in_head "$REPO" || true)"
        if [ -n "$changed_lock" ] && [ -n "$EFFECTIVE_INSTALL" ]; then
          echo "wt.sh land: $changed_lock changed; updating dependencies on $BASE before post-merge verify"
          (cd "$REPO" && bash -c "$EFFECTIVE_INSTALL")
        fi
        if ! bash "$ROOT/tools/verify.sh" "$REPO" "$TICKET"; then
          echo "wt.sh land: post-merge verify failed on $BASE; rolling back merge and keeping worktree $WT" >&2
          git -C "$REPO" reset --merge HEAD~1
          git -C "$WT" reset --soft HEAD~1
          exit 1
        fi
        unlink_worktree_links "$WT"
        git -C "$REPO" worktree remove --force "$WT"
        clean_residual_wt_dir "$REPO" "$WT"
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
        unlink_worktree_links "$WT"
        git -C "$REPO" worktree remove --force "$WT"
        clean_residual_wt_dir "$REPO" "$WT"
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
    # (ignored files such as .env and linked dependency dirs do not count) or WT_DISCARD=1.
    dirty="$(git -C "$WT" status --porcelain 2>/dev/null)"
    if [ -n "$dirty" ] && [ "${WT_DISCARD:-0}" != 1 ]; then
      echo "wt.sh rm: $WT has uncommitted changes; commit them or rerun with WT_DISCARD=1:" >&2
      echo "$dirty" >&2
      exit 1
    fi
    unlink_worktree_links "$WT"
    git -C "$REPO" worktree remove --force "$WT"
    clean_residual_wt_dir "$REPO" "$WT"
    git -C "$REPO" branch -d "$BR"   # refuses if unmerged; use branch -D by hand after deciding
    ;;
  *) usage ;;
esac
