import test from "node:test";
import assert from "node:assert/strict";
import { isIosCiPath, shouldRunIosCi } from "./resolve-ci.mjs";

test("isIosCiPath matches iOS, scripts, mise, and workflow files", () => {
  assert.equal(isIosCiPath("ios/project.yml"), true);
  assert.equal(isIosCiPath("ios/WobbleBoatWatch/WatchSteerView.swift"), true);
  assert.equal(isIosCiPath("scripts/ios-test.sh"), true);
  assert.equal(isIosCiPath(".github/workflows/ci.yml"), true);
  assert.equal(isIosCiPath(".github/workflows/ios-release.yml"), true);
  assert.equal(isIosCiPath(".github/scripts/resolve-ci.mjs"), true);
  assert.equal(isIosCiPath("mise.toml"), true);
  assert.equal(isIosCiPath("docs/game.md"), false);
  assert.equal(isIosCiPath("prototypes/core-loop/index.html"), false);
  assert.equal(isIosCiPath("README.md"), false);
});

test("shouldRunIosCi skips iOS job for docs-only pull requests", () => {
  const res = shouldRunIosCi({
    eventName: "pull_request",
    changedFiles: ["README.md", "docs/game.md"],
  });
  assert.equal(res.runIos, false);
});

test("shouldRunIosCi runs iOS job when iOS or CI files change", () => {
  const res = shouldRunIosCi({
    eventName: "pull_request",
    changedFiles: ["README.md", "ios/WobbleBoat/Services/AppCoordinator.swift"],
  });
  assert.equal(res.runIos, true);
});

test("shouldRunIosCi always runs on workflow_dispatch", () => {
  const res = shouldRunIosCi({
    eventName: "workflow_dispatch",
    changedFiles: [],
  });
  assert.equal(res.runIos, true);
});
