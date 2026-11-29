import { appendFileSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { pathToFileURL } from "node:url";

export function isIosCiPath(file) {
  const normalized = String(file || "").trim();
  if (!normalized) return false;
  return (
    normalized.startsWith("ios/") ||
    normalized.startsWith("scripts/") ||
    normalized === ".github/workflows/ci.yml" ||
    normalized === ".github/workflows/ios-release.yml" ||
    normalized === ".github/scripts/resolve-ci.mjs" ||
    normalized === "mise.toml"
  );
}

export function shouldRunIosCi({ eventName = "", changedFiles = [] } = {}) {
  if (eventName !== "pull_request") {
    return { runIos: true, reason: `event=${eventName || "manual"}` };
  }
  const matched = changedFiles.filter(isIosCiPath);
  if (matched.length === 0) {
    return { runIos: false, reason: "no iOS or CI files changed in pull request" };
  }
  return {
    runIos: true,
    reason: `matched ${matched.slice(0, 5).join(", ")}`,
  };
}

function getPrChangedFiles(baseRef, cwd = process.cwd()) {
  const out = execFileSync(
    "git",
    ["diff", "--name-only", `origin/${baseRef}...HEAD`],
    { cwd, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] }
  ).trim();
  return out ? out.split(/\r?\n/).map((line) => line.trim()).filter(Boolean) : [];
}

if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  const eventName = process.env.GITHUB_EVENT_NAME || "";
  const baseRef = process.env.GITHUB_BASE_REF || "main";
  const changedFiles =
    eventName === "pull_request" ? getPrChangedFiles(baseRef) : [];
  const result = shouldRunIosCi({ eventName, changedFiles });
  console.log(`iOS CI decision: run_ios=${result.runIos} (${result.reason})`);
  if (process.env.GITHUB_OUTPUT) {
    appendFileSync(process.env.GITHUB_OUTPUT, `run_ios=${result.runIos}\n`);
  }
}
