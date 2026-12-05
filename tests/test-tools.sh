#!/usr/bin/env bash
# Deterministic cross-OS tests for guard.sh, verify.sh, and wt.sh (Ubuntu, macOS, Windows Git Bash).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/plugins/app-project-workflow/templates/tools"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0
fail=0

assert_ok() {
  local name="$1"; shift
  if out=$("$@" 2>&1); then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL (expected exit 0): $name"
    printf '%s\n' "$out"
    fail=$((fail + 1))
  fi
}

assert_fail_match() {
  local name="$1"; local pattern="$2"; shift 2
  set +e
  out=$("$@" 2>&1)
  rc=$?
  set -e
  if [ "$rc" -ne 0 ] && printf '%s\n' "$out" | grep -Eq "$pattern"; then
    echo "PASS: $name"
    pass=$((pass + 1))
  else
    echo "FAIL (expected exit != 0 matching '$pattern', got rc=$rc): $name"
    printf '%s\n' "$out"
    fail=$((fail + 1))
  fi
}

echo "=== Part 1: guard.sh and verify.sh ==="
REPO="$TMP/guard_repo"
TKT="$TMP/guard_tickets"
mkdir -p "$REPO/tools" "$TKT" "$REPO/src/auth" "$REPO/src/app/[id]" "$REPO/tests"
cp "$SRC/guard.sh" "$SRC/verify.sh" "$REPO/tools/"
cat > "$REPO/tools/workflow.conf" <<'EOF'
WORKFLOW_VERSION='test'
WORKFLOW_HARNESS='claude'
REPOS='
app|.|main
'
COPY_FILES=''
INSTALL_CMD=''
LAND_MODE='merge'
VERIFY_TIMEOUT=0
TEST_PATH_RE='(\.test\.|\.spec\.|(^|/)(tests?|e2e)/)'
SKIP_RE='(\.skip\(|\.only\(|(^|[^[:alnum:]_])xit\(|(^|[^[:alnum:]_])xdescribe\(|\.todo\(|markTestSkipped)'
ASSERT_RE='expect\('
EOF

(
  cd "$REPO"
  git init -q -b main
  git config user.email "ci@example.com"
  git config user.name "CI"
  git config core.autocrlf false
  printf 'export const a = 1;\n' > src/a.ts
  printf 'export const secret = 1;\n' > src/auth/deep.ts
  printf 'export const page = 1;\n' > 'src/app/[id]/page.ts'
  cat > tests/auth.test.ts <<'EOF'
test("ok", () => {
  expect(1).toBe(1);
  expect(2).toBe(2);
});
EOF
  git add -A
  git commit -q -m "init"
)

# 1. Glob * vs ** and literal bracket paths
cat > "$TKT/T1.md" <<'EOF'
# T1
## Allow
- `src/*.ts`
- `src/app/[id]/page.ts`
EOF

printf 'export const b = 2;\n' >> "$REPO/src/a.ts"
printf 'export const page2 = 2;\n' >> "$REPO/src/app/[id]/page.ts"
assert_ok "Allow src/*.ts matches src/a.ts and literal [id] path" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T1.md"

printf 'export const c = 3;\n' >> "$REPO/src/auth/deep.ts"
assert_fail_match "Allow src/*.ts rejects nested src/auth/deep.ts" "OUT-OF-SCOPE: src/auth/deep.ts" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T1.md"
git -C "$REPO" checkout -- src/auth/deep.ts src/a.ts 'src/app/[id]/page.ts'

cat > "$TKT/T1B.md" <<'EOF'
# T1B
## Allow
- `src/**/*.ts`
EOF
printf 'export const c = 3;\n' >> "$REPO/src/auth/deep.ts"
assert_ok "Allow src/**/*.ts matches nested src/auth/deep.ts" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T1B.md"
git -C "$REPO" checkout -- src/auth/deep.ts

# 2. Empty Allow rejected
cat > "$TKT/T_EMPTY.md" <<'EOF'
# T_EMPTY
## Allow
EOF
printf 'export const b = 2;\n' >> "$REPO/src/a.ts"
assert_fail_match "Empty Allow fails with NO-ALLOW-LIST" "NO-ALLOW-LIST" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T_EMPTY.md"
git -C "$REPO" checkout -- src/a.ts

# 3. Deleted test caught (root-level tests/)
cat > "$TKT/T_DEL.md" <<'EOF'
# T_DEL
## Allow
- `tests/*.test.ts`
EOF
rm -f "$REPO/tests/auth.test.ts"
assert_fail_match "Deleted root-level test caught as TEST-DELETED" "TEST-DELETED: tests/auth.test.ts" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T_DEL.md"
git -C "$REPO" checkout -- tests/auth.test.ts

# 4. Untracked test file containing .skip() caught
cat > "$REPO/tests/new.test.ts" <<'EOF'
it.skip("broken", () => {
  expect(1).toBe(1);
});
EOF
assert_fail_match "Untracked test file with it.skip caught" "TEST-WEAKENED" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T_DEL.md"
rm -f "$REPO/tests/new.test.ts"

# 5. Non-test expect( cannot mask reduced assertion in test file
cat > "$TKT/T_ASSERT.md" <<'EOF'
# T_ASSERT
## Allow
- `src/*.ts`
- `tests/*.test.ts`
EOF
cat > "$REPO/tests/auth.test.ts" <<'EOF'
test("ok", () => {
  expect(1).toBe(1);
});
EOF
printf '// expect(fake) expect(fake)\n' >> "$REPO/src/a.ts"
assert_fail_match "Reduced test assertions not masked by non-test file" "ASSERTIONS-REDUCED" bash "$REPO/tools/guard.sh" "$REPO" main "$TKT/T_ASSERT.md"
git -C "$REPO" checkout -- src/a.ts tests/auth.test.ts

# 5b. Direct Execution guard.sh --snapshot and --baseline (HEAD lock, overlap, baseline integrity)
BASE_SNAP="$TMP/direct.baseline"
assert_ok "guard.sh --snapshot records HEAD and 0 dirty files on clean tree" bash "$REPO/tools/guard.sh" --snapshot "$REPO" "$BASE_SNAP"
printf 'export const b = 2;\n' >> "$REPO/src/a.ts"
assert_ok "Direct Execution guard --baseline passes on allowed edit" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
git -C "$REPO" checkout -- src/a.ts

# Rogue subagent commits directly on main (advancing both HEAD and main): must fail COMMITTED and OUT-OF-SCOPE
printf 'export const rogue = 1;\n' >> "$REPO/src/auth/deep.ts"
git -C "$REPO" add src/auth/deep.ts
git -C "$REPO" commit -q -m "rogue subagent commit"
assert_fail_match "Direct Execution --baseline catches rogue commit on main (COMMITTED)" "COMMITTED: HEAD moved" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
assert_fail_match "Direct Execution --baseline still catches OUT-OF-SCOPE across rogue commit" "OUT-OF-SCOPE: src/auth/deep.ts" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
git -C "$REPO" reset -q --hard HEAD~1

# Pre-existing unrelated dirty file outside Allow is tolerated when untouched, rejected if altered
printf 'export const unrelated = 1;\n' >> "$REPO/src/auth/deep.ts"
assert_ok "guard.sh --snapshot records pre-existing dirty file" bash "$REPO/tools/guard.sh" --snapshot "$REPO" "$BASE_SNAP"
printf 'export const b = 2;\n' >> "$REPO/src/a.ts"
assert_ok "Direct Execution --baseline ignores untouched unrelated dirty file" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
printf 'export const tampered = 2;\n' >> "$REPO/src/auth/deep.ts"
assert_fail_match "Direct Execution --baseline catches BASELINE-MODIFIED outside Allow" "BASELINE-MODIFIED: src/auth/deep.ts" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
git -C "$REPO" checkout -- src/a.ts src/auth/deep.ts

# Pre-existing dirty file overlapping Allow is refused deterministically
printf 'export const owner_wip = 1;\n' >> "$REPO/src/a.ts"
assert_ok "guard.sh --snapshot records Allow-overlapping dirty file" bash "$REPO/tools/guard.sh" --snapshot "$REPO" "$BASE_SNAP"
assert_fail_match "Direct Execution --baseline refuses BASELINE-ALLOW-OVERLAP" "BASELINE-ALLOW-OVERLAP: src/a.ts" bash "$REPO/tools/guard.sh" --baseline "$BASE_SNAP" "$REPO" main "$TKT/T1.md"
git -C "$REPO" checkout -- src/a.ts

# 6. verify.sh empty/missing/comment/timeout
cat > "$TKT/V_EMPTY.md" <<'EOF'
# V_EMPTY
```verify
# comment only
```
EOF
assert_fail_match "verify.sh fails on empty/comment-only verify block" "no runnable commands" bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_EMPTY.md"

cat > "$TKT/V_MISSING.md" <<'EOF'
# V_MISSING
No verify block here.
EOF
assert_fail_match "verify.sh fails when verify block missing" "no runnable commands" bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_MISSING.md"

cat > "$TKT/V_OK.md" <<'EOF'
# V_OK
```verify
# ignored comment
echo verify-ok
```
EOF
assert_ok "verify.sh runs non-comment command and succeeds" bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_OK.md"

cat > "$TKT/V_QUIET.md" <<'EOF'
# V_QUIET
```verify
for i in 1 2 3 4 5 6 7 8 9 10; do echo "pass-$i"; done; echo ""; echo ""
```
EOF
quiet_out="$(bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_QUIET.md" 2>&1)"
if printf '%s\n' "$quiet_out" | grep -q "7 lines hidden on pass" \
  && printf '%s\n' "$quiet_out" | grep -q "^pass-10$" \
  && ! printf '%s\n' "$quiet_out" | grep -q "^pass-1$" \
  && printf '%s\n' "$quiet_out" | grep -q "^exit=0$"; then
  echo "PASS: verify.sh stays quiet on pass (shows last 3 non-empty lines only)"
  pass=$((pass + 1))
else
  echo "FAIL: verify.sh quiet-on-pass output unexpected"
  printf '%s\n' "$quiet_out"
  fail=$((fail + 1))
fi

verbose_out="$(env VERIFY_VERBOSE=1 bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_QUIET.md" 2>&1)"
if printf '%s\n' "$verbose_out" | grep -q "^pass-1$" \
  && printf '%s\n' "$verbose_out" | grep -q "^pass-10$" \
  && ! printf '%s\n' "$verbose_out" | grep -q "hidden on pass"; then
  echo "PASS: VERIFY_VERBOSE=1 shows full tail on pass"
  pass=$((pass + 1))
else
  echo "FAIL: VERIFY_VERBOSE=1 did not show full tail"
  printf '%s\n' "$verbose_out"
  fail=$((fail + 1))
fi

cat > "$TKT/V_FAIL_VERBOSE.md" <<'EOF'
# V_FAIL_VERBOSE
```verify
for i in 1 2 3 4 5 6 7 8 9 10; do echo "err-$i"; done; exit 1
```
EOF
set +e
fail_out="$(bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_FAIL_VERBOSE.md" 2>&1)"
fail_rc=$?
set -e
if [ "$fail_rc" -ne 0 ] \
  && printf '%s\n' "$fail_out" | grep -q "^err-1$" \
  && printf '%s\n' "$fail_out" | grep -q "^err-10$" \
  && printf '%s\n' "$fail_out" | grep -q "^exit=1$"; then
  echo "PASS: verify.sh prints full failure tail on non-zero exit"
  pass=$((pass + 1))
else
  echo "FAIL: verify.sh failure tail unexpected (rc=$fail_rc)"
  printf '%s\n' "$fail_out"
  fail=$((fail + 1))
fi

if command -v timeout >/dev/null 2>&1; then
  cat > "$TKT/V_TIMEOUT.md" <<'EOF'
# V_TIMEOUT
```verify
sleep 5
```
EOF
  assert_fail_match "verify.sh enforces VERIFY_TIMEOUT=1" "timed out after 1s" env VERIFY_TIMEOUT=1 bash "$REPO/tools/verify.sh" "$REPO" "$TKT/V_TIMEOUT.md"
else
  echo "SKIP: VERIFY_TIMEOUT test (timeout binary not installed on this OS)"
fi

echo "=== Part 2: workflow.conf framework presets (fail-first) ==="
test_preset() {
  local label="$1" test_path="$2" orig_line="$3" skip_line="$4" p_path="$5" p_skip="$6" p_assert="$7"
  local d="$TMP/preset_$label"
  local pt="$TMP/preset_tkt_${label}.md"
  mkdir -p "$d/tools" "$(dirname "$d/$test_path")"
  cp "$SRC/guard.sh" "$d/tools/"
  cat > "$d/tools/workflow.conf" <<EOF
TEST_PATH_RE='$p_path'
SKIP_RE='$p_skip'
ASSERT_RE='$p_assert'
EOF
  (
    cd "$d"
    git init -q -b main
    git config user.email "ci@example.com"
    git config user.name "CI"
    git config core.autocrlf false
    printf '%s\n%s\n' "$orig_line" "$orig_line" > "$test_path"
    git add -A && git commit -q -m "init"
    cat > "$pt" <<EOF
# P
## Allow
- \`$test_path\`
EOF
  )
  printf '%s\n' "$orig_line" > "$d/$test_path"
  assert_fail_match "Preset $label catches ASSERTIONS-REDUCED" "ASSERTIONS-REDUCED" bash "$d/tools/guard.sh" "$d" main "$pt"
  git -C "$d" checkout -- "$test_path"
  printf '%s\n%s\n%s\n' "$orig_line" "$orig_line" "$skip_line" > "$d/$test_path"
  assert_fail_match "Preset $label catches TEST-WEAKENED" "TEST-WEAKENED" bash "$d/tools/guard.sh" "$d" main "$pt"
}

test_preset "node_test" "tests/app.test.mjs" "assert.strictEqual(1, 1);" "test('x', { skip: true }, () => {});" \
  '(\.test\.|\.spec\.|(^|/)tests?/)' \
  '(\.skip\(|\.only\(|skip:[[:space:]]*true|only:[[:space:]]*true|todo:[[:space:]]*true)' \
  'assert\.'

test_preset "pytest" "tests/test_auth.py" "    assert user.is_active" "@pytest.mark.skip(reason='later')" \
  '((^|/)test_[^/]*\.py$|_test\.py$|(^|/)tests?/)' \
  '(pytest\.mark\.skip|pytest\.mark\.xfail|pytest\.skip\(|@unittest\.skip)' \
  '(^[[:space:]]*assert([[:space:]]|\()|pytest\.raises\()'

test_preset "phpunit" "tests/AuthTest.php" '        $this->assertTrue(true);' '        $this->markTestSkipped();' \
  '(Test\.php$|(^|/)tests?/)' \
  '(markTestSkipped|markTestIncomplete|->skip\(|->only\(|->todo\()' \
  '(->assert[A-Z]|::assert[A-Z]|expect\()'

test_preset "go" "pkg/auth_test.go" '	t.Errorf("bad")' '	t.Skip("later")' \
  '(_test\.go$)' \
  '((^|[^[:alnum:]_])t\.Skip(f|Now)?\()' \
  '((^|[^[:alnum:]_])(t\.(Error|Errorf|Fatal|Fatalf|Fail|FailNow)|require\.|assert\.)[[:alnum:]_]*\()'

test_preset "rust" "tests/auth_test.rs" '    assert_eq!(1, 1);' '#[ignore = "later"]' \
  '((^|/)tests?/|test\.rs$)' \
  '(#\[ignore([[:space:]]*=|\])|todo!\()' \
  '((^|[^[:alnum:]_])assert(_eq|_ne)?!\()'

echo "=== Part 3: wt.sh safety, rollback, multi-repo, and PR mode ==="
PROJ="$TMP/proj_merge"
mkdir -p "$PROJ/tools" "$PROJ/tickets" "$PROJ/src" "$PROJ/apps/api"
cp "$SRC/guard.sh" "$SRC/verify.sh" "$SRC/wt.sh" "$PROJ/tools/"
cat > "$PROJ/tools/workflow.conf" <<'EOF'
WORKFLOW_VERSION='test'
WORKFLOW_HARNESS='claude'
REPOS='
app|.|main
'
COPY_FILES='.env apps/api/.env'
INSTALL_CMD=''
LAND_MODE='merge'
VERIFY_TIMEOUT=0
TEST_PATH_RE='(\.test\.|\.spec\.|(^|/)(tests?|e2e)/)'
SKIP_RE='(\.skip\(|\.only\()'
ASSERT_RE='expect\('
EOF

(
  cd "$PROJ"
  git init -q -b main
  git config user.email "ci@example.com"
  git config user.name "CI"
  git config core.autocrlf false
  printf '_wt/\n.env*\n!.env.example\n' > .gitignore
  printf 'SECRET=1\n' > .env
  printf 'API_SECRET=2\n' > apps/api/.env
  printf 'export const x = 1;\n' > src/app.ts
  printf '# TODO\n' > TODO.md
  git add -A
  git commit -q -m "init"
)

cat > "$PROJ/tickets/T1.md" <<'EOF'
# T1
## Allow
- `src/app.ts`
## Verify
```verify
grep -q "x = 2" src/app.ts
```
EOF

assert_ok "wt.sh add creates worktree and copies nested COPY_FILES" bash "$PROJ/tools/wt.sh" add app T1
if [ -f "$PROJ/_wt/T1-app/apps/api/.env" ]; then
  echo "PASS: nested apps/api/.env copied into worktree"
  pass=$((pass + 1))
else
  echo "FAIL: nested apps/api/.env not copied"
  fail=$((fail + 1))
fi

printf 'export const x = 2;\n' > "$PROJ/_wt/T1-app/src/app.ts"
assert_ok "wt.sh check succeeds on valid worktree" bash "$PROJ/tools/wt.sh" check app T1

# Subagent commit caught by guard.sh
assert_fail_match "wt.sh rm refuses dirty worktree without WT_DISCARD=1" "uncommitted changes" bash "$PROJ/tools/wt.sh" rm app T1

# Overlapping dirty file in main checkout refused
printf 'export const dirty = true;\n' >> "$PROJ/src/app.ts"
assert_fail_match "wt.sh land refuses overlapping dirty file in main checkout" "overlapping this ticket" bash "$PROJ/tools/wt.sh" land app T1 "feat: T1"
git -C "$PROJ" checkout -- src/app.ts

# Wrong branch in main checkout refused
git -C "$PROJ" checkout -q -b other
assert_fail_match "wt.sh land refuses wrong branch in main checkout" "expected 'main'" bash "$PROJ/tools/wt.sh" land app T1 "feat: T1"
git -C "$PROJ" checkout -q main

# Post-merge verify failure triggers rollback, keeps worktree, preserves uncommitted TODO.md
printf -- '- T1 in progress\n' >> "$PROJ/TODO.md"
cat > "$PROJ/tickets/T1_FAIL.md" <<'EOF'
# T1_FAIL
## Allow
- `src/app.ts`
## Verify
```verify
pwd | grep -q "_wt/"
```
EOF
before_sha="$(git -C "$PROJ" rev-parse HEAD)"
assert_fail_match "wt.sh land rolls back on post-merge verify failure" "rolling back merge" bash "$PROJ/tools/wt.sh" land app T1 "feat: T1" "$PROJ/tickets/T1_FAIL.md"
after_sha="$(git -C "$PROJ" rev-parse HEAD)"
if [ "$before_sha" = "$after_sha" ] && [ -d "$PROJ/_wt/T1-app" ] && grep -q "T1 in progress" "$PROJ/TODO.md"; then
  echo "PASS: rollback restored main HEAD, kept worktree, preserved TODO.md"
  pass=$((pass + 1))
else
  echo "FAIL: rollback state mismatch"
  fail=$((fail + 1))
fi
assert_ok "guard.sh still passes after rollback soft-reset in worktree" bash "$PROJ/tools/guard.sh" "$PROJ/_wt/T1-app" main "$PROJ/tickets/T1.md"

# Normal land succeeds with uncommitted TODO.md and unrelated dirty file (preserved intact)
printf 'export const other = 99;\n' > "$PROJ/src/unrelated.ts"
assert_ok "wt.sh land mode merge succeeds with unrelated uncommitted files" bash "$PROJ/tools/wt.sh" land app T1 "feat: update x to 2"
if [ ! -d "$PROJ/_wt/T1-app" ] && grep -q "x = 2" "$PROJ/src/app.ts" && grep -q "other = 99" "$PROJ/src/unrelated.ts"; then
  echo "PASS: worktree removed, change merged, and unrelated dirty file preserved"
  pass=$((pass + 1))
else
  echo "FAIL: merge/cleanup or unrelated file preservation mismatch"
  fail=$((fail + 1))
fi
rm -f "$PROJ/src/unrelated.ts"

# WORKTREE_LINK_DIRS (Option A: dir|lockfile), --fresh-deps, safe unlink, lockfile refresh, and wt.sh status
LPROJ="$TMP/proj_link"
mkdir -p "$LPROJ/tools" "$LPROJ/tickets" "$LPROJ/src" "$LPROJ/node_modules/demo-pkg"
cp "$SRC/guard.sh" "$SRC/verify.sh" "$SRC/wt.sh" "$LPROJ/tools/"
cat > "$LPROJ/tools/workflow.conf" <<'EOF'
WORKFLOW_VERSION='test'
WORKFLOW_HARNESS='claude'
REPOS='
app|.|main
'
COPY_FILES=''
INSTALL_CMD='echo FRESH_INSTALL > .fresh_marker'
WORKTREE_LINK_DIRS='
node_modules|package-lock.json
'
RESIDUAL_CACHE_DIRS='.next .nuxt .turbo'
LAND_MODE='merge'
VERIFY_TIMEOUT=0
TEST_PATH_RE='(\.test\.)'
SKIP_RE='(\.skip\()'
ASSERT_RE='expect\('
EOF
(
  cd "$LPROJ"
  git init -q -b main
  git config user.email "ci@example.com"
  git config user.name "CI"
  git config core.autocrlf false
  printf '_wt/\nnode_modules/\n.fresh_marker\n' > .gitignore
  printf '{"lockfileVersion":3,"v":1}\n' > package-lock.json
  printf 'module.exports = 42;\n' > node_modules/demo-pkg/index.js
  printf 'export const v = 1;\n' > src/index.ts
  git add -A && git commit -q -m "init"
)

assert_ok "wt.sh add links WORKTREE_LINK_DIRS when lockfile matches" bash "$LPROJ/tools/wt.sh" add app L1
if [ -f "$LPROJ/_wt/L1-app/node_modules/demo-pkg/index.js" ] && [ ! -f "$LPROJ/_wt/L1-app/.fresh_marker" ]; then
  echo "PASS: linked node_modules accessible and INSTALL_CMD skipped"
  pass=$((pass + 1))
else
  echo "FAIL: WORKTREE_LINK_DIRS link or install skip mismatch"
  fail=$((fail + 1))
fi

cat > "$LPROJ/tickets/L1.md" <<'EOF'
# L1
## Allow
- `src/index.ts`
EOF
assert_ok "guard.sh ignores linked WORKTREE_LINK_DIRS symlink cleanly" bash "$LPROJ/tools/guard.sh" "$LPROJ/_wt/L1-app" main "$LPROJ/tickets/L1.md"

mkdir -p "$LPROJ/_wt/GHOST-app"
status_out="$(bash "$LPROJ/tools/wt.sh" status app 2>&1)"
if printf '%s\n' "$status_out" | grep -q "links=1" && printf '%s\n' "$status_out" | grep -q "_wt/GHOST-app (unregistered leftover)"; then
  echo "PASS: wt.sh status reports linked count and unregistered _wt/ leftover"
  pass=$((pass + 1))
else
  echo "FAIL: wt.sh status output unexpected"
  printf '%s\n' "$status_out"
  fail=$((fail + 1))
fi
rmdir "$LPROJ/_wt/GHOST-app"

assert_ok "wt.sh rm unlinks WORKTREE_LINK_DIRS safely without harming main dir" bash "$LPROJ/tools/wt.sh" rm app L1
if [ ! -d "$LPROJ/_wt/L1-app" ] && grep -q "42" "$LPROJ/node_modules/demo-pkg/index.js"; then
  echo "PASS: main node_modules preserved intact after linked worktree removal"
  pass=$((pass + 1))
else
  echo "FAIL: main node_modules damaged or worktree not removed"
  fail=$((fail + 1))
fi

assert_ok "wt.sh add --fresh-deps skips linking and runs INSTALL_CMD" bash "$LPROJ/tools/wt.sh" add app L2 --fresh-deps
if [ -f "$LPROJ/_wt/L2-app/.fresh_marker" ] && [ ! -L "$LPROJ/_wt/L2-app/node_modules" ]; then
  echo "PASS: --fresh-deps bypassed link and executed INSTALL_CMD"
  pass=$((pass + 1))
else
  echo "FAIL: --fresh-deps did not bypass link or run INSTALL_CMD"
  fail=$((fail + 1))
fi

cat > "$LPROJ/tickets/L2.md" <<'EOF'
# L2
## Allow
- `package-lock.json`
## Verify
```verify
grep -q '"v":2' package-lock.json
```
EOF
printf '{"lockfileVersion":3,"v":2}\n' > "$LPROJ/_wt/L2-app/package-lock.json"
assert_ok "wt.sh land refreshes main deps when configured lockfile changes" bash "$LPROJ/tools/wt.sh" land app L2 "chore: update lockfile"
if [ -f "$LPROJ/.fresh_marker" ] && grep -q '"v":2' "$LPROJ/package-lock.json"; then
  echo "PASS: main dependencies refreshed on lockfile change before post-merge verify"
  pass=$((pass + 1))
else
  echo "FAIL: main dependencies not refreshed on lockfile change"
  fail=$((fail + 1))
fi

# Multi-repo with per-repo 4th-column INSTALL_CMD
MULTI="$TMP/proj_multi"
mkdir -p "$MULTI/tools" "$MULTI/tickets" "$MULTI/api" "$MULTI/web"
cp "$SRC/guard.sh" "$SRC/verify.sh" "$SRC/wt.sh" "$MULTI/tools/"
cat > "$MULTI/tools/workflow.conf" <<'EOF'
WORKFLOW_VERSION='test'
WORKFLOW_HARNESS='claude'
REPOS='
api|api|main|echo API_INSTALLED > .install_marker
web|web|main|echo WEB_INSTALLED > .install_marker
'
COPY_FILES=''
INSTALL_CMD='echo DEFAULT_INSTALLED > .install_marker'
LAND_MODE='merge'
VERIFY_TIMEOUT=0
TEST_PATH_RE='(\.test\.)'
SKIP_RE='(\.skip\()'
ASSERT_RE='expect\('
EOF

for sub in api web; do
  (
    cd "$MULTI/$sub"
    git init -q -b main
    git config user.email "ci@example.com"
    git config user.name "CI"
    git config core.autocrlf false
    printf 'init\n' > README.md
    git add -A && git commit -q -m "init"
  )
done
assert_ok "multi-repo add runs api 4th-column INSTALL_CMD" bash "$MULTI/tools/wt.sh" add api M1
assert_ok "multi-repo add runs web 4th-column INSTALL_CMD" bash "$MULTI/tools/wt.sh" add web M2
if grep -q "API_INSTALLED" "$MULTI/_wt/M1-api/.install_marker" && grep -q "WEB_INSTALLED" "$MULTI/_wt/M2-web/.install_marker"; then
  echo "PASS: per-repo INSTALL_CMD ran distinctly for api and web"
  pass=$((pass + 1))
else
  echo "FAIL: per-repo INSTALL_CMD mismatch"
  fail=$((fail + 1))
fi

# PR mode pushes t/<ID> to bare remote without modifying local main (uses fake gh shim so offline CI is deterministic)
FAKEBIN="$TMP/fakebin"
mkdir -p "$FAKEBIN"
cat > "$FAKEBIN/gh" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
chmod +x "$FAKEBIN/gh"

BARE="$TMP/remote.git"
git init -q --bare "$BARE"
PRPROJ="$TMP/proj_pr"
mkdir -p "$PRPROJ/tools" "$PRPROJ/tickets" "$PRPROJ/src"
cp "$SRC/guard.sh" "$SRC/verify.sh" "$SRC/wt.sh" "$PRPROJ/tools/"
cat > "$PRPROJ/tools/workflow.conf" <<'EOF'
WORKFLOW_VERSION='test'
WORKFLOW_HARNESS='claude'
REPOS='
app|.|main
'
COPY_FILES=''
INSTALL_CMD=''
LAND_MODE='pr'
VERIFY_TIMEOUT=0
TEST_PATH_RE='(\.test\.)'
SKIP_RE='(\.skip\()'
ASSERT_RE='expect\('
EOF

(
  cd "$PRPROJ"
  git init -q -b main
  git config user.email "ci@example.com"
  git config user.name "CI"
  git config core.autocrlf false
  printf '_wt/\n' > .gitignore
  printf 'v1\n' > src/f.txt
  git add -A && git commit -q -m "init"
  git remote add origin "$BARE"
  git push -q -u origin main
)

cat > "$PRPROJ/tickets/P1.md" <<'EOF'
# P1
## Allow
- `src/f.txt`
## Verify
```verify
grep -q "v2" src/f.txt
```
EOF
assert_ok "PR mode wt.sh add succeeds" bash "$PRPROJ/tools/wt.sh" add app P1
printf 'v2\n' > "$PRPROJ/_wt/P1-app/src/f.txt"
assert_ok "PR mode wt.sh land pushes t/P1 without modifying local main" env PATH="$FAKEBIN:$PATH" bash "$PRPROJ/tools/wt.sh" land app P1 "feat: P1"
if grep -q "v1" "$PRPROJ/src/f.txt" && git --git-dir="$BARE" show-ref --verify --quiet refs/heads/t/P1; then
  echo "PASS: PR mode pushed refs/heads/t/P1 and left main untouched"
  pass=$((pass + 1))
else
  echo "FAIL: PR mode remote/main state wrong"
  fail=$((fail + 1))
fi

echo "=== Part 4: vault.sh (optional external Agent Vault, spaces, filtering, precedence) ==="
VPROJ="$TMP/proj_vault"
mkdir -p "$VPROJ/tools"
cp "$SRC/vault.sh" "$VPROJ/tools/"

# 1. Unconfigured vault is dormant (exits 0 without creating .vault-cache)
assert_ok "vault.sh status exits 0 when unconfigured" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" status
assert_ok "vault.sh sync exits 0 quietly when unconfigured" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" sync
if [ ! -d "$VPROJ/.vault-cache" ]; then
  echo "PASS: unconfigured sync does not create .vault-cache"
  pass=$((pass + 1))
else
  echo "FAIL: unconfigured sync unexpectedly created .vault-cache"
  fail=$((fail + 1))
fi

# 2. link rejects nonexistent dir
assert_fail_match "vault.sh link rejects nonexistent dir" "does not exist" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" link "$TMP/no-such-vault"

# 3. init with spaces in path + --link creates starter files and local conf
EXT_VAULT="$TMP/My Agent Vault"
assert_ok "vault.sh init creates starter vault with spaces and links workflow.local.conf" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" init "$EXT_VAULT" --link
if [ -f "$EXT_VAULT/index.md" ] && [ -f "$EXT_VAULT/_TEMPLATE.md" ] && [ -f "$EXT_VAULT/_INBOX.md" ] && [ -f "$VPROJ/tools/workflow.local.conf" ]; then
  echo "PASS: starter vault files and tools/workflow.local.conf created"
  pass=$((pass + 1))
else
  echo "FAIL: starter vault files or workflow.local.conf missing"
  fail=$((fail + 1))
fi

# 4. Re-running init preserves edited files
printf '\nCUSTOM_MARKER\n' >> "$EXT_VAULT/index.md"
assert_ok "vault.sh init does not overwrite existing index.md" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" init "$EXT_VAULT"
if grep -q "CUSTOM_MARKER" "$EXT_VAULT/index.md"; then
  echo "PASS: existing index.md preserved across init"
  pass=$((pass + 1))
else
  echo "FAIL: init overwrote existing index.md"
  fail=$((fail + 1))
fi

# 5. status reports linked vault
assert_ok "vault.sh status succeeds for linked vault" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" status

# 6. sync copies markdown only (including paths with spaces) and excludes hidden dirs, node_modules, and .env
mkdir -p "$EXT_VAULT/ui" "$EXT_VAULT/domain with spaces" "$EXT_VAULT/.git" "$EXT_VAULT/.obsidian" "$EXT_VAULT/node_modules/pkg"
printf '# UI Index\n' > "$EXT_VAULT/ui/index.md"
printf '# Macro Spacing\n' > "$EXT_VAULT/ui/macro-spacing.md"
printf '# Spaced Rule\n' > "$EXT_VAULT/domain with spaces/rule one.md"
printf '# Hidden Git\n' > "$EXT_VAULT/.git/leak.md"
printf '# Hidden Obsidian\n' > "$EXT_VAULT/.obsidian/notes.md"
printf '# Dependency Doc\n' > "$EXT_VAULT/node_modules/pkg/readme.md"
printf 'SECRET=123\n' > "$EXT_VAULT/.env"

assert_ok "vault.sh sync mirrors markdown files from external vault" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" sync
if [ -f "$VPROJ/.vault-cache/index.md" ] \
  && [ -f "$VPROJ/.vault-cache/ui/macro-spacing.md" ] \
  && [ -f "$VPROJ/.vault-cache/domain with spaces/rule one.md" ] \
  && [ ! -e "$VPROJ/.vault-cache/.git" ] \
  && [ ! -e "$VPROJ/.vault-cache/.obsidian" ] \
  && [ ! -e "$VPROJ/.vault-cache/node_modules" ] \
  && [ ! -e "$VPROJ/.vault-cache/.env" ]; then
  echo "PASS: sync copied markdown (with spaces) and excluded hidden dirs, node_modules, and .env"
  pass=$((pass + 1))
else
  echo "FAIL: sync cache contents mismatch"
  fail=$((fail + 1))
fi

# 7. sync cleans up deleted files from .vault-cache
rm -f "$EXT_VAULT/ui/macro-spacing.md"
assert_ok "vault.sh sync cleans deleted files from cache" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" sync
if [ ! -e "$VPROJ/.vault-cache/ui/macro-spacing.md" ] && [ -f "$VPROJ/.vault-cache/ui/index.md" ]; then
  echo "PASS: deleted external rule removed from .vault-cache"
  pass=$((pass + 1))
else
  echo "FAIL: stale file remained in .vault-cache"
  fail=$((fail + 1))
fi

# 8. CRLF in tools/workflow.local.conf is handled cleanly
awk '{printf "%s\r\n", $0}' "$VPROJ/tools/workflow.local.conf" > "$VPROJ/tools/workflow.local.conf.crlf"
mv "$VPROJ/tools/workflow.local.conf.crlf" "$VPROJ/tools/workflow.local.conf"
assert_ok "vault.sh sync handles CRLF in tools/workflow.local.conf" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" sync

# 9. AGENT_VAULT_PATH overrides tools/workflow.local.conf
ENV_VAULT="$TMP/Env Override Vault"
mkdir -p "$ENV_VAULT"
printf '# Env Vault\n' > "$ENV_VAULT/index.md"
printf '# Env Rule\n' > "$ENV_VAULT/env-rule.md"
assert_ok "AGENT_VAULT_PATH overrides workflow.local.conf" env AGENT_VAULT_PATH="$ENV_VAULT" bash "$VPROJ/tools/vault.sh" sync
if [ -f "$VPROJ/.vault-cache/env-rule.md" ] && [ ! -e "$VPROJ/.vault-cache/ui/index.md" ]; then
  echo "PASS: AGENT_VAULT_PATH precedence verified"
  pass=$((pass + 1))
else
  echo "FAIL: AGENT_VAULT_PATH override did not take effect"
  fail=$((fail + 1))
fi

# 10. Missing configured path fails loudly
assert_fail_match "vault.sh sync fails when configured path is missing" "does not exist" env AGENT_VAULT_PATH="$TMP/missing-vault" bash "$VPROJ/tools/vault.sh" sync
assert_fail_match "vault.sh status fails when configured path is missing" "MISSING" env AGENT_VAULT_PATH="$TMP/missing-vault" bash "$VPROJ/tools/vault.sh" status

# 11. vault.sh inbox (append-only to _INBOX.md, leaves index.md untouched)
VPROJ_UNCONF="$TMP/proj_vault_unconf"
mkdir -p "$VPROJ_UNCONF/tools"
cp "$SRC/vault.sh" "$VPROJ_UNCONF/tools/"
assert_fail_match "vault.sh inbox fails when unconfigured" "not configured" env -u AGENT_VAULT_PATH bash "$VPROJ_UNCONF/tools/vault.sh" inbox ui "broken button"

idx_before="$(cat "$EXT_VAULT/index.md")"
assert_ok "vault.sh inbox appends formatted note and removes placeholder" env -u AGENT_VAULT_PATH bash "$VPROJ/tools/vault.sh" inbox ui "Modal close target 24px" "dashboard/settings" "Enforce 44x44px min touch target"
idx_after="$(cat "$EXT_VAULT/index.md")"
if grep -q '(ui) Modal close target 24px | dashboard/settings | Enforce 44x44px min touch target' "$EXT_VAULT/_INBOX.md" \
  && ! grep -q '(None yet.' "$EXT_VAULT/_INBOX.md" \
  && [ "$idx_before" = "$idx_after" ]; then
  echo "PASS: vault.sh inbox formatted entry, cleared placeholder, and left index.md untouched"
  pass=$((pass + 1))
else
  echo "FAIL: vault.sh inbox output or index.md integrity mismatch"
  fail=$((fail + 1))
fi

# 12. vault.sh inbox creates _INBOX.md when missing and collapses newlines to one bullet
assert_ok "vault.sh inbox creates missing _INBOX.md and flattens newlines" env AGENT_VAULT_PATH="$ENV_VAULT" bash "$VPROJ/tools/vault.sh" inbox backend $'Missing 422\nstatus check' "api/orders" "Validate error contract"
if [ -f "$ENV_VAULT/_INBOX.md" ] && grep -q '(backend) Missing 422 status check | api/orders | Validate error contract' "$ENV_VAULT/_INBOX.md"; then
  echo "PASS: vault.sh inbox created _INBOX.md and sanitized newlines"
  pass=$((pass + 1))
else
  echo "FAIL: vault.sh inbox missing-file creation or newline sanitization failed"
  fail=$((fail + 1))
fi

echo "SUMMARY (test-tools.sh): pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
