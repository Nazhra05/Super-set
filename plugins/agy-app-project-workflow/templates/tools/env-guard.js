#!/usr/bin/env node
// Antigravity PreToolUse hook: blocks reading secret .env files (matched on read_file in .agents/hooks.json)
// while allowing non-secret templates (.env.example, .env.sample, .env.template).
// Scoped away from run_command/write tools so it never overrides Antigravity's Tool Execution Policy
// or causes false blocks on shell commands.
let raw = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { raw += chunk; });
process.stdin.on("end", () => {
  const safeTemplateRe = /(^|[\\/])\.env\.(example|sample|template)$/i;
  const envPathRe = /(^|[\\/])\.env(\.|$)/i;

  try {
    const input = JSON.parse(raw || "{}");
    const tc = input.toolCall || {};
    const args = tc.args || {};
    const pathArg = String(args.Path || args.path || "").trim();

    if (pathArg && envPathRe.test(pathArg) && !safeTemplateRe.test(pathArg)) {
      process.stdout.write(JSON.stringify({
        decision: "deny",
        reason: "Reading secret .env files is blocked by project workflow rules (env-guard). Use .env.example or .env.template for non-secret templates."
      }));
      return;
    }
  } catch (_) {
    process.stdout.write(JSON.stringify({
      decision: "ask",
      reason: "env-guard could not parse the hook payload; confirm this read does not access secret .env files."
    }));
    return;
  }

  process.stdout.write(JSON.stringify({ decision: "allow" }));
});
