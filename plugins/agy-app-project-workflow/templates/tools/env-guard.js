#!/usr/bin/env node
// Antigravity PreToolUse hook: blocks reading, editing, writing, or printing secret .env files
// while allowing safe template files (.env.example, .env.sample, .env.template).
let raw = "";
process.stdin.setEncoding("utf8");
process.stdin.on("data", (chunk) => { raw += chunk; });
process.stdin.on("end", () => {
  const safeTemplateRe = /(^|[\\/])\.env\.(example|sample|template)$/i;
  const envPathRe = /(^|[\\/])\.env(\.|$)/i;
  const envCmdTokenRe = /(?:^|[\s"'`=;(|&])([^\s"'`=;(|&]*[\\/])?(\.env(?:\.[a-zA-Z0-9_-]+)?)(?=$|[\s"'`;)|&])/gi;

  try {
    const input = JSON.parse(raw || "{}");
    const tc = input.toolCall || {};
    const args = tc.args || {};
    const pathArg = String(args.Path || "").trim();
    const cmdArg = String(args.CommandLine || "").trim();

    if (pathArg && envPathRe.test(pathArg) && !safeTemplateRe.test(pathArg)) {
      process.stdout.write(JSON.stringify({
        decision: "deny",
        reason: "Access to .env files is blocked by project workflow rules (env-guard). Use .env.example or .env.template for non-secret templates."
      }));
      return;
    }

    if (cmdArg && !/\bgit\s+ls-files\b/.test(cmdArg)) {
      let match;
      while ((match = envCmdTokenRe.exec(cmdArg)) !== null) {
        const token = (match[2] || "").toLowerCase();
        if (token !== ".env.example" && token !== ".env.sample" && token !== ".env.template") {
          process.stdout.write(JSON.stringify({
            decision: "deny",
            reason: "Shell commands referencing secret .env files are blocked by project workflow rules (env-guard)."
          }));
          return;
        }
      }
    }
  } catch (_) {
    process.stdout.write(JSON.stringify({
      decision: "ask",
      reason: "env-guard could not parse the hook payload; confirm this tool call does not access .env files."
    }));
    return;
  }

  process.stdout.write(JSON.stringify({ decision: "allow" }));
});
