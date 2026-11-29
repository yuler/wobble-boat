import test from "node:test";
import assert from "node:assert/strict";
import { mkdtempSync, mkdirSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { execFileSync } from "node:child_process";
import {
  parseSemver,
  bumpSemver,
  fmtSemver,
  detectBumpFromMessage,
  isReleasePath,
  resolveReleasePlan,
} from "./resolve-release.mjs";

function makeTempRepo() {
  const dir = mkdtempSync(join(tmpdir(), "wobble-boat-release-test-"));
  const run = (args) =>
    execFileSync("git", args, { cwd: dir, encoding: "utf8", stdio: ["ignore", "pipe", "pipe"] });
  run(["init", "-b", "main"]);
  run(["config", "user.email", "test@example.com"]);
  run(["config", "user.name", "Test User"]);

  const commitFile = (relPath, content, message) => {
    const full = join(dir, relPath);
    mkdirSync(dirname(full), { recursive: true });
    writeFileSync(full, content);
    run(["add", relPath]);
    run(["commit", "-m", message]);
  };

  return { dir, run, commitFile, cleanup: () => rmSync(dir, { recursive: true, force: true }) };
}

test("semver parsing and bumping", () => {
  assert.deepEqual(parseSemver("v1.2.3"), [1, 2, 3]);
  assert.equal(fmtSemver(bumpSemver([0, 0, 0], "patch")), "0.0.1");
  assert.equal(fmtSemver(bumpSemver([0, 1, 5], "minor")), "0.2.0");
  assert.equal(fmtSemver(bumpSemver([1, 2, 3], "major")), "2.0.0");
  assert.equal(detectBumpFromMessage("feat: add watch [minor]"), "minor");
  assert.equal(detectBumpFromMessage("breaking [major]"), "major");
  assert.equal(detectBumpFromMessage("fix bug"), "patch");
});

test("isReleasePath matches iOS and release scripts only", () => {
  assert.equal(isReleasePath("ios/WobbleBoat/Info.plist"), true);
  assert.equal(isReleasePath("scripts/resolve-version.sh"), true);
  assert.equal(isReleasePath(".github/workflows/ios-release.yml"), true);
  assert.equal(isReleasePath("README.md"), false);
  assert.equal(isReleasePath("docs/game.md"), false);
});

test("push to main with iOS change bumps patch from latest tag", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init ios");
    repo.run(["tag", "v0.1.0"]);
    repo.commitFile("ios/WobbleBoat/App.swift", "// v2\n", "fix ios");

    const plan = resolveReleasePlan({ cwd: repo.dir, eventName: "push", refName: "main" });
    assert.equal(plan.skip, false);
    assert.equal(plan.version, "0.1.1");
    assert.equal(plan.tag, "v0.1.1");
    assert.equal(plan.createTag, true);
    assert.equal(plan.uploadTestflight, true);
  } finally {
    repo.cleanup();
  }
});

test("push to main with [minor] bumps minor version", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init");
    repo.run(["tag", "v0.1.2"]);
    repo.commitFile("ios/WobbleBoat/App.swift", "// v3\n", "feat: new level [minor]");

    const plan = resolveReleasePlan({ cwd: repo.dir, eventName: "push", refName: "main" });
    assert.equal(plan.skip, false);
    assert.equal(plan.version, "0.2.0");
    assert.equal(plan.bump, "minor");
  } finally {
    repo.cleanup();
  }
});

test("push to main with docs-only change skips release", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init");
    repo.run(["tag", "v0.1.0"]);
    repo.commitFile("README.md", "# docs\n", "docs update");

    const plan = resolveReleasePlan({ cwd: repo.dir, eventName: "push", refName: "main" });
    assert.equal(plan.skip, true);
  } finally {
    repo.cleanup();
  }
});

test("push to main with [skip release] skips release", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init [skip release]");
    const plan = resolveReleasePlan({ cwd: repo.dir, eventName: "push", refName: "main" });
    assert.equal(plan.skip, true);
  } finally {
    repo.cleanup();
  }
});

test("manual tag push resolves tag without creating a new tag", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init");
    const plan = resolveReleasePlan({
      cwd: repo.dir,
      eventName: "push",
      refType: "tag",
      ref: "refs/tags/v0.2.0",
      refName: "v0.2.0",
    });
    assert.equal(plan.skip, false);
    assert.equal(plan.version, "0.2.0");
    assert.equal(plan.tag, "v0.2.0");
    assert.equal(plan.createTag, false);
    assert.equal(plan.uploadTestflight, true);
  } finally {
    repo.cleanup();
  }
});

test("workflow_dispatch supports explicit version and upload_testflight=false", () => {
  const repo = makeTempRepo();
  try {
    repo.commitFile("ios/project.yml", "name: WobbleBoat\n", "init");
    const plan = resolveReleasePlan({
      cwd: repo.dir,
      eventName: "workflow_dispatch",
      inputVersion: "1.0.0",
      inputTestflight: "false",
    });
    assert.equal(plan.skip, false);
    assert.equal(plan.version, "1.0.0");
    assert.equal(plan.tag, "v1.0.0");
    assert.equal(plan.createTag, true);
    assert.equal(plan.uploadTestflight, false);
  } finally {
    repo.cleanup();
  }
});
