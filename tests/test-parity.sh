#!/usr/bin/env bash
# Cross-harness parity, manifest JSON, placeholder EN/ID, stage.sh, and LF checks for all 3 app plugins.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_PLUGINS=("app-project-workflow" "agy-app-project-workflow" "codex-app-project-workflow")
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "=== 1. Validate JSON manifests and configs ==="
node -e '
const fs = require("fs");
const path = require("path");
const root = process.argv[1];
const files = [
  ".claude-plugin/marketplace.json",
  "plugins/app-project-workflow/.claude-plugin/plugin.json",
  "plugins/app-project-workflow/templates/.claude/settings.json",
  "plugins/agy-app-project-workflow/plugin.json",
  "plugins/agy-app-project-workflow/templates/.agents/hooks.json",
  "plugins/codex-app-project-workflow/plugin.json"
];
for (const rel of files) {
  const full = path.join(root, rel);
  JSON.parse(fs.readFileSync(full, "utf8"));
  console.log("JSON OK:", rel);
}
' "$ROOT"

echo "=== 2. Cross-harness tools parity, bash syntax, and LF check ==="
for f in guard.sh verify.sh wt.sh vault.sh workflow.conf; do
  ref="$ROOT/plugins/app-project-workflow/templates/tools/$f"
  if grep -q $'\r' "$ref"; then
    echo "FAIL: CRLF found in $ref" >&2
    exit 1
  fi
  if [[ "$f" == *.sh ]]; then
    bash -n "$ref"
  fi
  for p in agy-app-project-workflow codex-app-project-workflow; do
    cur="$ROOT/plugins/$p/templates/tools/$f"
    if ! cmp -s "$ref" "$cur"; then
      echo "FAIL: $f differs between app-project-workflow and $p" >&2
      diff -u "$ref" "$cur" || true
      exit 1
    fi
  done
  echo "PARITY + LF OK: $f"
done

echo "=== 2b. Cross-harness first-time-user-review companion parity, LF, and em-dash check ==="
for rel in browser-protocol.md report-structure.md personas/01-first-time-user.md personas/02-task-skeptic.md personas/03-ui-ux-expert.md personas/04-domain-expert.md; do
  ref="$ROOT/plugins/app-project-workflow/templates/.claude/skills/first-time-user-review/$rel"
  if grep -q $'\r' "$ref"; then
    echo "FAIL: CRLF found in $ref" >&2
    exit 1
  fi
  for pair in "agy-app-project-workflow|.agents" "codex-app-project-workflow|.codex"; do
    p="${pair%|*}"
    d="${pair#*|}"
    cur="$ROOT/plugins/$p/templates/$d/skills/first-time-user-review/$rel"
    if ! cmp -s "$ref" "$cur"; then
      echo "FAIL: first-time-user-review/$rel differs between app-project-workflow and $p" >&2
      diff -u "$ref" "$cur" || true
      exit 1
    fi
  done
  echo "PARITY + LF OK: first-time-user-review/$rel"
done
for pair in "app-project-workflow|.claude" "agy-app-project-workflow|.agents" "codex-app-project-workflow|.codex"; do
  p="${pair%|*}"
  d="${pair#*|}"
  sk="$ROOT/plugins/$p/templates/$d/skills/first-time-user-review/SKILL.md"
  if [ ! -f "$sk" ] || grep -q $'\r' "$sk"; then
    echo "FAIL: missing or CRLF in $sk" >&2
    exit 1
  fi
done
echo "SKILL.md PRESENCE + LF OK: first-time-user-review (3 harnesses)"

echo "=== 3. stage.sh checks across all 3 app harnesses ==="
for p in "${APP_PLUGINS[@]}"; do
  st="$ROOT/plugins/$p/scripts/stage.sh"
  if grep -q $'\r' "$st"; then
    echo "FAIL: CRLF found in $st" >&2
    exit 1
  fi
  bash -n "$st"
  d="$TMP/$p"
  mkdir -p "$d"
  bash "$st" "$d" >/dev/null
  for req in plugin.json README.md templates/ARCHITECTURE.md templates/id/ARCHITECTURE.md templates/tools/vault.sh reference/architecture.md reference/vault.md; do
    if [ ! -f "$d/.workflow-setup/$req" ]; then
      echo "FAIL: $p stage.sh did not copy $req" >&2
      exit 1
    fi
  done
  echo "STAGE OK: $p"
done

echo "=== 4. EN/ID placeholder parity, em-dash, and removed UI design checks ==="
node -e '
const fs = require("fs");
const path = require("path");
const root = process.argv[1];
const plugins = ["app-project-workflow", "agy-app-project-workflow", "codex-app-project-workflow"];

function walk(dir) {
  const out = [];
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, ent.name);
    if (ent.isDirectory()) out.push(...walk(full));
    else out.push(full);
  }
  return out;
}

for (const p of plugins) {
  const tDir = path.join(root, "plugins", p, "templates");
  const idDir = path.join(tDir, "id");
  const idFiles = walk(idDir).filter((f) => f.endsWith(".md"));
  const enSet = new Set();
  const idSet = new Set();
  for (const idFile of idFiles) {
    const rel = path.relative(idDir, idFile);
    const enFile = path.join(tDir, rel);
    if (!fs.existsSync(enFile)) {
      console.error(`FAIL: missing EN template ${rel} in ${p}`);
      process.exit(1);
    }
    const enText = fs.readFileSync(enFile, "utf8");
    const idText = fs.readFileSync(idFile, "utf8");
    for (const m of enText.matchAll(/\{\{[A-Z_]+\}\}/g)) enSet.add(m[0]);
    for (const m of idText.matchAll(/\{\{[A-Z_]+\}\}/g)) idSet.add(m[0]);
    if (enText.includes("\u2014") || idText.includes("\u2014")) {
      console.error(`FAIL: em dash found in ${p}/templates/${rel}`);
      process.exit(1);
    }
  }
  const missingInId = [...enSet].filter((x) => !idSet.has(x));
  const missingInEn = [...idSet].filter((x) => !enSet.has(x));
  if (missingInId.length || missingInEn.length) {
    console.error(`FAIL: placeholder mismatch in ${p}`, { missingInId, missingInEn });
    process.exit(1);
  }
  console.log(`EN/ID PARITY OK: ${p} (${enSet.size} placeholders, ${idFiles.length} docs)`);

  // Ensure removed UI design artifacts did not leak back (excluding historical CHANGELOG.md)
  const designRe = /DESIGN\.md|ui-design|taste-skill|3-mockup|99\.99%|references\/mockups|agents\/designer/i;
  for (const f of walk(path.join(root, "plugins", p))) {
    if (path.basename(f) === "CHANGELOG.md") continue;
    const text = fs.readFileSync(f, "utf8");
    if (designRe.test(text)) {
      console.error(`FAIL: unexpected UI design reference in ${path.relative(root, f)}`);
      process.exit(1);
    }
  }
  console.log(`CLEAN DESIGN CHECK OK: ${p}`);
}

// Generic local-path leak check across all app plugins and tests
const localPathRe = /([A-Z]:\\|[A-Z]:\/|\/Users\/[a-zA-Z0-9._-]+\/|\/home\/[a-zA-Z0-9._-]+\/)/;
for (const sub of ["plugins/app-project-workflow", "plugins/agy-app-project-workflow", "plugins/codex-app-project-workflow", "tests"]) {
  for (const f of walk(path.join(root, sub))) {
    const rel = path.relative(root, f);
    if (rel.endsWith("test-parity.sh")) continue;
    const text = fs.readFileSync(f, "utf8");
    if (localPathRe.test(text)) {
      console.error(`FAIL: local path pattern found in ${rel}`);
      process.exit(1);
    }
  }
}
console.log("LOCAL PATH CHECK OK");
' "$ROOT"

echo "ALL PARITY CHECKS PASSED"
