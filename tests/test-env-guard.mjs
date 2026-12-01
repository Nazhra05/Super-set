#!/usr/bin/env node
// Automated tests for agy-app-project-workflow/templates/tools/env-guard.js
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const script = path.resolve(
  __dirname,
  "..",
  "plugins",
  "agy-app-project-workflow",
  "templates",
  "tools",
  "env-guard.js"
);

const cases = [
  ["read .env -> deny", { toolCall: { name: "read_file", args: { Path: "/proj/.env" } } }, "deny"],
  ["read .env.local -> deny", { toolCall: { name: "read_file", args: { Path: "proj\\.env.local" } } }, "deny"],
  ["edit .env.production -> deny", { toolCall: { name: "edit_file", args: { Path: ".env.production" } } }, "deny"],
  ["shell cat .env -> deny", { toolCall: { name: "run_command", args: { CommandLine: "cat .env" } } }, "deny"],
  ["shell cat apps/api/.env.local -> deny", { toolCall: { name: "run_command", args: { CommandLine: "cat apps/api/.env.local" } } }, "deny"],
  ["read .env.example -> allow", { toolCall: { name: "read_file", args: { Path: "/proj/.env.example" } } }, "allow"],
  ["edit .env.template -> allow", { toolCall: { name: "edit_file", args: { Path: "apps/api/.env.template" } } }, "allow"],
  ["shell cat .env.sample -> allow", { toolCall: { name: "run_command", args: { CommandLine: "cat .env.sample" } } }, "allow"],
  ["shell git ls-files .env -> allow", { toolCall: { name: "run_command", args: { CommandLine: "git ls-files | grep .env" } } }, "allow"],
  ["shell npm test -> allow", { toolCall: { name: "run_command", args: { CommandLine: "npm test" } } }, "allow"],
  ["broken JSON -> ask", "NOT_JSON{{{", "ask"],
];

let pass = 0;
let fail = 0;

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
  } catch (err) {
    console.error(`FAIL (${name}): invalid JSON output: ${res.stdout}`);
    fail++;
    continue;
  }
  if (out.decision === expected) {
    console.log(`PASS: ${name}`);
    pass++;
  } else {
    console.error(`FAIL: ${name} (expected ${expected}, got ${JSON.stringify(out)})`);
    fail++;
  }
}

console.log(`SUMMARY (test-env-guard.mjs): pass=${pass} fail=${fail}`);
if (fail > 0) process.exit(1);
