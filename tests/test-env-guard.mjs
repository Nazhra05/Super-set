#!/usr/bin/env node
// Automated tests for agy-app-project-workflow/templates/.agents/hooks.json and tools/env-guard.js
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const agyRoot = path.resolve(__dirname, "..", "plugins", "agy-app-project-workflow", "templates");
const hooksPath = path.join(agyRoot, ".agents", "hooks.json");
const script = path.join(agyRoot, "tools", "env-guard.js");

let pass = 0;
let fail = 0;

function check(name, cond, detail = "") {
  if (cond) {
    console.log(`PASS: ${name}`);
    pass++;
  } else {
    console.error(`FAIL: ${name}${detail ? ` (${detail})` : ""}`);
    fail++;
  }
}

// 1. Validate hooks.json structure: matcher limited to read_file, portable relative path, timeout >= 15
const hooks = JSON.parse(fs.readFileSync(hooksPath, "utf8"));
const entry = hooks?.["env-guard"]?.PreToolUse?.[0];
const handler = entry?.hooks?.[0];
check("hooks.json matcher scoped to read_file only", entry?.matcher === "read_file", `got ${entry?.matcher}`);
check("hooks.json command uses relative path ../tools/env-guard.js", handler?.command === "node ../tools/env-guard.js", `got ${handler?.command}`);
check("hooks.json timeout >= 15s", typeof handler?.timeout === "number" && handler.timeout >= 15, `got ${handler?.timeout}`);
check("relative path resolves from .agents/ to tools/env-guard.js", fs.existsSync(path.resolve(path.dirname(hooksPath), "../tools/env-guard.js")));

// 2. Validate env-guard.js behavior
const cases = [
  ["read .env -> deny", { toolCall: { name: "read_file", args: { Path: "/proj/.env" } } }, "deny"],
  ["read .env.local -> deny", { toolCall: { name: "read_file", args: { Path: "proj\\.env.local" } } }, "deny"],
  ["read .env.production -> deny", { toolCall: { name: "read_file", args: { Path: ".env.production" } } }, "deny"],
  ["read lowercase path arg .env -> deny", { toolCall: { name: "read_file", args: { path: "apps/api/.env" } } }, "deny"],
  ["read .env.example -> allow", { toolCall: { name: "read_file", args: { Path: "/proj/.env.example" } } }, "allow"],
  ["read .env.template -> allow", { toolCall: { name: "read_file", args: { Path: "apps/api/.env.template" } } }, "allow"],
  ["read .env.sample -> allow", { toolCall: { name: "read_file", args: { Path: ".env.sample" } } }, "allow"],
  ["read normal source file -> allow", { toolCall: { name: "read_file", args: { Path: "src/index.ts" } } }, "allow"],
  ["read .gitignore -> allow", { toolCall: { name: "read_file", args: { Path: ".gitignore" } } }, "allow"],
  ["broken JSON -> ask", "NOT_JSON{{{", "ask"],
];

for (const [name, payload, expected] of cases) {
  const input = typeof payload === "string" ? payload : JSON.stringify(payload);
  const res = spawnSync(process.execPath, [script], { input, encoding: "utf8" });
  if (res.status !== 0) {
    console.error(`FAIL (${name}): non-zero exit ${res.status}: ${res.stderr}`);
    fail++;
    continue;
  }
  let out;
  try {
    out = JSON.parse(res.stdout);
  } catch (_) {
    console.error(`FAIL (${name}): invalid JSON output: ${res.stdout}`);
    fail++;
    continue;
  }
  check(name, out.decision === expected, `expected ${expected}, got ${JSON.stringify(out)}`);
}

console.log(`SUMMARY (test-env-guard.mjs): pass=${pass} fail=${fail}`);
if (fail > 0) process.exit(1);
