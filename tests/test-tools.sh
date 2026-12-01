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

# Dirty non-doc file in main checkout refused
printf 'export const dirty = true;\n' >> "$PROJ/src/app.ts"
assert_fail_match "wt.sh land refuses dirty non-doc file in main checkout" "uncommitted non-doc changes" bash "$PROJ/tools/wt.sh" land app T1 "feat: T1"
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

# Normal land succeeds with uncommitted TODO.md
assert_ok "wt.sh land mode merge succeeds with uncommitted TODO.md" bash "$PROJ/tools/wt.sh" land app T1 "feat: update x to 2"
if [ ! -d "$PROJ/_wt/T1-app" ] && grep -q "x = 2" "$PROJ/src/app.ts"; then
  echo "PASS: worktree removed and change merged into main"
  pass=$((pass + 1))
else
  echo "FAIL: merge/cleanup incomplete"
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

echo "SUMMARY (test-tools.sh): pass=$pass fail=$fail"
[ "$fail" -eq 0 ]
