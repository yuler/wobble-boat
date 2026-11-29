// Wobble Boat — Interactive Prototype v2
// Features:
// - Device initialization & connection lobby (Dual iPad, Steer Helm Phone, Apple Watch, Co-Pilot 1 & 2)
// - 10 progressive levels with river rocks, screen shake & controller vibration feedback
// - Ship's wheel gyro UI + Apple Watch compass takeover
// - Co-pilot tap-to-charge power ("攒力气踩船") + shake-to-gust stacking
// - Continuous Web Audio ambient flowing river + wind whoosh + rock thud + victory fanfare + dual-screen confetti

const VIEWPORT_WIDTH = 2.0;
const HALF_VIEWPORT = 1.0;
const BOAT_HOME_X = 0.55;

// --- 10 Handcrafted Storybook River Journey Levels (Difficulty ★ → ★★★★★) ---
const LEVELS = [
  {
    id: 1,
    icon: "🦆",
    name: "鸭鸭小浅溪",
    difficulty: 1,
    speedMult: 0.85,
    shoreX: 7.2,
    gates: [
      { x: 2.0, centerY: 0.50, width: 0.35 },
      { x: 3.9, centerY: 0.46, width: 0.33 },
      { x: 5.8, centerY: 0.54, width: 0.33 },
    ],
    rocks: [],
  },
  {
    id: 2,
    icon: "🌼",
    name: "蒲公英慢弯",
    difficulty: 1,
    speedMult: 0.90,
    shoreX: 7.5,
    gates: [
      { x: 2.1, centerY: 0.40, width: 0.31 },
      { x: 4.1, centerY: 0.60, width: 0.30 },
      { x: 6.1, centerY: 0.44, width: 0.30 },
    ],
    rocks: [{ x: 3.1, y: 0.74, r: 0.052 }],
  },
  {
    id: 3,
    icon: "🪨",
    name: "鹅卵石花滩",
    difficulty: 2,
    speedMult: 0.95,
    shoreX: 7.8,
    gates: [
      { x: 2.0, centerY: 0.60, width: 0.29 },
      { x: 4.2, centerY: 0.36, width: 0.28 },
      { x: 6.3, centerY: 0.58, width: 0.28 },
    ],
    rocks: [
      { x: 3.1, y: 0.64, r: 0.056 },
      { x: 5.2, y: 0.34, r: 0.056 },
    ],
  },
  {
    id: 4,
    icon: "🍃",
    name: "柳树风车渡",
    difficulty: 2,
    speedMult: 1.00,
    shoreX: 8.0,
    gates: [
      { x: 2.1, centerY: 0.34, width: 0.27 },
      { x: 4.3, centerY: 0.66, width: 0.27 },
      { x: 6.5, centerY: 0.36, width: 0.27 },
    ],
    rocks: [
      { x: 1.4, y: 0.68, r: 0.055 },
      { x: 3.2, y: 0.48, r: 0.058 },
      { x: 5.4, y: 0.52, r: 0.058 },
    ],
  },
  {
    id: 5,
    icon: "🐸",
    name: "青蛙跳石湾",
    difficulty: 3,
    speedMult: 1.05,
    shoreX: 8.2,
    gates: [
      { x: 2.1, centerY: 0.50, width: 0.26 },
      { x: 4.4, centerY: 0.34, width: 0.25 },
      { x: 6.6, centerY: 0.64, width: 0.25 },
    ],
    rocks: [
      { x: 1.35, y: 0.68, r: 0.056 },
      { x: 3.15, y: 0.34, r: 0.058 },
      { x: 3.55, y: 0.68, r: 0.056 },
      { x: 5.5, y: 0.48, r: 0.062 },
    ],
  },
  {
    id: 6,
    icon: "🚩",
    name: "彩旗急流口",
    difficulty: 3,
    speedMult: 1.10,
    shoreX: 8.4,
    gates: [
      { x: 2.0, centerY: 0.66, width: 0.25 },
      { x: 4.3, centerY: 0.32, width: 0.25 },
      { x: 6.7, centerY: 0.66, width: 0.25 },
    ],
    rocks: [
      { x: 1.4, y: 0.36, r: 0.058 },
      { x: 3.1, y: 0.54, r: 0.06 },
      { x: 5.2, y: 0.34, r: 0.058 },
      { x: 5.8, y: 0.68, r: 0.058 },
    ],
  },
  {
    id: 7,
    icon: "🐻",
    name: "大熊巨石峡",
    difficulty: 4,
    speedMult: 1.15,
    shoreX: 8.6,
    gates: [
      { x: 2.1, centerY: 0.36, width: 0.24 },
      { x: 4.4, centerY: 0.64, width: 0.24 },
      { x: 6.8, centerY: 0.40, width: 0.24 },
    ],
    rocks: [
      { x: 1.45, y: 0.64, r: 0.064 },
      { x: 3.2, y: 0.44, r: 0.068 },
      { x: 5.3, y: 0.32, r: 0.06 },
      { x: 5.7, y: 0.62, r: 0.068 },
      { x: 7.45, y: 0.66, r: 0.06 },
    ],
  },
  {
    id: 8,
    icon: "🌈",
    name: "彩虹三连闸",
    difficulty: 4,
    speedMult: 1.20,
    shoreX: 8.7,
    gates: [
      { x: 2.1, centerY: 0.66, width: 0.23 },
      { x: 4.4, centerY: 0.32, width: 0.23 },
      { x: 6.8, centerY: 0.64, width: 0.23 },
    ],
    rocks: [
      { x: 1.4, y: 0.34, r: 0.06 },
      { x: 3.0, y: 0.34, r: 0.062 },
      { x: 3.45, y: 0.72, r: 0.06 },
      { x: 5.4, y: 0.62, r: 0.064 },
      { x: 6.0, y: 0.28, r: 0.056 },
    ],
  },
  {
    id: 9,
    icon: "🌀",
    name: "旋涡暗礁阵",
    difficulty: 5,
    speedMult: 1.25,
    shoreX: 8.9,
    gates: [
      { x: 2.2, centerY: 0.34, width: 0.22 },
      { x: 4.5, centerY: 0.68, width: 0.22 },
      { x: 6.9, centerY: 0.34, width: 0.22 },
    ],
    rocks: [
      { x: 1.4, y: 0.52, r: 0.062 },
      { x: 3.1, y: 0.66, r: 0.064 },
      { x: 3.6, y: 0.32, r: 0.06 },
      { x: 5.5, y: 0.36, r: 0.064 },
      { x: 6.0, y: 0.68, r: 0.062 },
      { x: 7.8, y: 0.54, r: 0.062 },
    ],
  },
  {
    id: 10,
    icon: "🗼",
    name: "金色灯塔海湾",
    difficulty: 5,
    speedMult: 1.30,
    shoreX: 9.2,
    gates: [
      { x: 2.2, centerY: 0.50, width: 0.22 },
      { x: 4.6, centerY: 0.32, width: 0.22 },
      { x: 7.0, centerY: 0.68, width: 0.22 },
    ],
    rocks: [
      { x: 1.4, y: 0.30, r: 0.06 },
      { x: 1.5, y: 0.72, r: 0.06 },
      { x: 3.3, y: 0.54, r: 0.066 },
      { x: 5.5, y: 0.52, r: 0.066 },
      { x: 6.1, y: 0.28, r: 0.058 },
      { x: 7.9, y: 0.42, r: 0.062 },
      { x: 8.3, y: 0.70, r: 0.058 },
    ],
  },
];

// --- Config & Live Tuning ---
const config = {
  theme: "storybook",
  dualScreen: true,
  gateWaitOnRightSide: false,
  soundEnabled: true,
  baseSpeed: 0.095, // Slower kid-friendly default!
  gustPower: 1.15,
  windCooldown: 1.0,
  bezelWidth: 26,
  currentLevelIndex: 0,
};

const clearedLevels = new Set();

// --- Simulated Connected Devices ---
const devices = {
  steerPhoneConnected: true,
  watchConnected: false, // When true, Watch takes over steering!
  wind1Connected: true,
  wind2Connected: true,
};

function activeSteerSource() {
  if (devices.watchConnected) return "watch";
  if (devices.steerPhoneConnected) return "phone";
  return "none";
}

// --- Uploaded Local Photos for Bobbleheads ---
const avatars = { steerImg: null, windImg: null };

// --- Game State ---
let state = createLevelState(0, 1);

function createLevelState(levelIndex, runID) {
  const lvl = LEVELS[levelIndex];
  return {
    runID,
    levelIndex,
    shoreX: lvl.shoreX,
    phase: "sailing", // sailing | arrived
    isPaused: false,
    elapsed: 0,
    shoreElapsed: 0,
    boatX: BOAT_HOME_X,
    boatY: 0.5,
    boatHeading: 0,
    boatSpeed: config.baseSpeed,
    surgeEnergy: 0,
    isWaitingAtGate: false,
    cameraX: 0,
    cameraShake: 0,
    steerInput: 0,
    lastGustTime: -10,
    activeGustStack: 0,
    lastSurgeWindowTime: -10,
    gatesPassed: 0,
    rockHits: 0,
    gates: lvl.gates.map((g, idx) => ({
      id: idx + 1,
      x: g.x,
      centerY: g.centerY,
      width: g.width,
      status: "upcoming",
    })),
    rocks: lvl.rocks.map((r, idx) => ({
      id: idx + 1,
      x: r.x,
      y: r.y,
      r: r.r,
      cooldownUntil: 0,
    })),
    wake: [],
    splashes: [],
    confetti: [],
    // Co-pilot 1 tap-to-charge power meter (0..1)
    copilotPower1: 0,
    windStates: {
      wind1: { charge: 1.0, wiggleAt: -10 },
      wind2: { charge: 1.0, wiggleAt: -10 },
      fallback: { charge: 1.0, wiggleAt: -10 },
    },
    hapticMessage: "放平直行",
    hapticKind: "normal", // normal | pulse | rock
    hapticUntil: 0,
    copilotHaptic1: { text: "等待出力", kind: "normal", until: 0 },
    copilotHaptic2: { text: "等待叠风", kind: "normal", until: 0 },
  };
}

// --- Web Audio: Ambient Flowing River + Wind + Rock Thud + Chimes ---
let audioCtx = null;
let riverGainNode = null;
let riverStarted = false;

function ensureAudio() {
  if (!config.soundEnabled) return null;
  if (!audioCtx) {
    const Ctx = window.AudioContext || window.webkitAudioContext;
    if (Ctx) audioCtx = new Ctx();
  }
  if (audioCtx && audioCtx.state === "suspended") {
    audioCtx.resume();
  }
  if (audioCtx && !riverStarted) {
    startAmbientRiver(audioCtx);
  }
  if (riverGainNode && audioCtx) {
    riverGainNode.gain.setTargetAtTime(config.soundEnabled ? 0.065 : 0.0, audioCtx.currentTime, 0.15);
  }
  return audioCtx;
}

function startAmbientRiver(ctx) {
  riverStarted = true;
  // Looping gentle brown/pink filtered noise for continuous flowing river water
  const length = ctx.sampleRate * 3;
  const buffer = ctx.createBuffer(1, length, ctx.sampleRate);
  const data = buffer.getChannelData(0);
  let last = 0;
  for (let i = 0; i < length; i++) {
    const white = Math.random() * 2 - 1;
    last = (last + 0.03 * white) / 1.03;
    data[i] = last * 2.2;
  }

  const src = ctx.createBufferSource();
  src.buffer = buffer;
  src.loop = true;

  const bandpass = ctx.createBiquadFilter();
  bandpass.type = "bandpass";
  bandpass.frequency.value = 520;
  bandpass.Q.value = 0.7;

  riverGainNode = ctx.createGain();
  riverGainNode.gain.value = config.soundEnabled ? 0.065 : 0;

  src.connect(bandpass);
  bandpass.connect(riverGainNode);
  riverGainNode.connect(ctx.destination);
  src.start();
}

function playGustSound(intensity = 1.0) {
  const ctx = ensureAudio();
  if (!ctx) return;
  const dur = 0.28 + intensity * 0.22;
  const buffer = ctx.createBuffer(1, ctx.sampleRate * dur, ctx.sampleRate);
  const data = buffer.getChannelData(0);
  let lp = 0;
  for (let i = 0; i < data.length; i++) {
    const t = i / data.length;
    const env = Math.sin(t * Math.PI) * (1 - 0.25 * t);
    const white = Math.random() * 2 - 1;
    lp += (white - lp) * (0.05 + 0.13 * Math.sin(t * Math.PI));
    data[i] = lp * env * 0.34 * Math.min(1.4, intensity);
  }
  const src = ctx.createBufferSource();
  src.buffer = buffer;
  src.connect(ctx.destination);
  src.start();
}

function playTapPaddleSound(chargeRatio) {
  const ctx = ensureAudio();
  if (!ctx) return;
  const now = ctx.currentTime;
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = "sine";
  osc.frequency.setValueAtTime(240 + chargeRatio * 240, now);
  osc.frequency.exponentialRampToValueAtTime(160 + chargeRatio * 140, now + 0.09);
  gain.gain.setValueAtTime(0.11, now);
  gain.gain.exponentialRampToValueAtTime(0.001, now + 0.1);
  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.11);
}

function playRockBumpSound() {
  const ctx = ensureAudio();
  if (!ctx) return;
  const now = ctx.currentTime;
  // Low wooden thud
  const osc = ctx.createOscillator();
  const gain = ctx.createGain();
  osc.type = "triangle";
  osc.frequency.setValueAtTime(145, now);
  osc.frequency.exponentialRampToValueAtTime(52, now + 0.18);
  gain.gain.setValueAtTime(0.28, now);
  gain.gain.exponentialRampToValueAtTime(0.001, now + 0.2);
  osc.connect(gain);
  gain.connect(ctx.destination);
  osc.start(now);
  osc.stop(now + 0.21);
}

function playChime(freqs, step = 0.085, gainLevel = 0.15) {
  const ctx = ensureAudio();
  if (!ctx) return;
  const now = ctx.currentTime;
  freqs.forEach((f, idx) => {
    const osc = ctx.createOscillator();
    const gain = ctx.createGain();
    osc.type = "triangle";
    osc.frequency.setValueAtTime(f, now + idx * step);
    gain.gain.setValueAtTime(0.001, now + idx * step);
    gain.gain.linearRampToValueAtTime(gainLevel, now + idx * step + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.001, now + idx * step + 0.36);
    osc.connect(gain);
    gain.connect(ctx.destination);
    osc.start(now + idx * step);
    osc.stop(now + idx * step + 0.38);
  });
}

// --- Physical Shake & Haptic Helpers ---
function triggerCardAnim(cardId, className) {
  const el = document.getElementById(cardId);
  if (!el || el.classList.contains("disconnected")) return;
  el.classList.remove("shake", "tap-bump", "gust-buzz", "gate-pulse");
  void el.offsetWidth;
  el.classList.add(className);
}

function triggerCopilotHaptic(target, text, kind, animClass, vibratePattern) {
  const apply = (slot, cardId) => {
    slot.text = text;
    slot.kind = kind;
    slot.until = state.elapsed + 1.4;
    if (animClass) triggerCardAnim(cardId, animClass);
  };
  if (target === "wind1" || target === "all") {
    if (devices.wind1Connected) apply(state.copilotHaptic1, "windPhone1Card");
  }
  if (target === "wind2" || target === "all") {
    if (devices.wind2Connected) apply(state.copilotHaptic2, "windPhone2Card");
  }
  if (vibratePattern && navigator.vibrate) {
    navigator.vibrate(vibratePattern);
  }
}

function triggerDeviceImpactShake() {
  const ids = ["leftIpadFrame", "rightIpadFrame", "steerPhoneCard", "watchCard", "windPhone1Card", "windPhone2Card"];
  ids.forEach((id) => {
    const el = document.getElementById(id);
    if (!el || el.classList.contains("disconnected")) return;
    el.classList.remove("shake", "tap-bump", "gust-buzz", "gate-pulse");
    void el.offsetWidth;
    el.classList.add("shake");
  });
  triggerCopilotHaptic("all", "🪨 强震：撞到石头啦！", "rock", null, [55, 30, 75]);
}

function flashHaptic(text, kind = "pulse") {
  state.hapticMessage = text;
  state.hapticKind = kind;
  state.hapticUntil = state.elapsed + 1.5;
}

// --- Gameplay Actions ---
function gateContainsY(gate, y) {
  return Math.abs(y - gate.centerY) <= gate.width * 0.5 + 0.025;
}

// Co-Pilot tap-to-charge power ("一直点按钮攒力气，攒满就往前冲")
function tapChargePower() {
  if (state.phase === "arrived") {
    nextOrReplay();
    return;
  }
  if (state.isPaused) return;
  ensureAudio();

  state.copilotPower1 = Math.min(1.0, state.copilotPower1 + 0.34);
  playTapPaddleSound(state.copilotPower1);

  // Small immediate paddle nudge + Tier 1 light tap haptic
  state.surgeEnergy = Math.min(1.8, state.surgeEnergy + 0.14);
  state.lastGustTime = state.elapsed;
  triggerCopilotHaptic("wind1", `🦶 轻震：踩船 ${Math.round(state.copilotPower1 * 100)}%`, "wind", "tap-bump", 18);

  if (state.copilotPower1 >= 0.999) {
    // Full power burst!
    state.copilotPower1 = 0;
    fireBurst("wind1", true);
  }
}

// Shake-to-gust (or Co-pilot #2 / iPad fallback)
function triggerWind(peerKey) {
  if (state.phase === "arrived") {
    nextOrReplay();
    return;
  }
  if (state.isPaused) return;
  ensureAudio();

  const gauge = state.windStates[peerKey];
  if (!gauge) return;
  if (gauge.charge < 0.999) {
    gauge.wiggleAt = state.elapsed;
    wiggleButton(peerKey);
    return;
  }

  gauge.charge = 0;
  fireBurst(peerKey, false);
}

function fireBurst(peerKey, fromTapCharge) {
  if (state.elapsed - state.lastSurgeWindowTime <= 0.7) {
    state.activeGustStack = Math.min(4, state.activeGustStack + 1);
  } else {
    state.activeGustStack = 1;
  }
  state.lastSurgeWindowTime = state.elapsed;
  state.lastGustTime = state.elapsed;

  const alignedIdx = state.gates.findIndex(
    (g) => g.status === "glowing" && g.x >= state.boatX - 0.06 && gateContainsY(g, state.boatY)
  );

  if (alignedIdx !== -1) {
    const stackBonus = (state.activeGustStack - 1) * 0.28;
    state.surgeEnergy = Math.min(2.5, state.surgeEnergy + config.gustPower + stackBonus);
    state.isWaitingAtGate = false;
    playGustSound(1.1 + stackBonus);
    triggerCopilotHaptic(peerKey, "💨 推进强震：大风冲门！", "wind", "gust-buzz", [35, 20, 45]);
    if (state.gates[alignedIdx].x - state.boatX <= 0.65) {
      markGatePassed(alignedIdx);
    }
  } else {
    const stackBonus = (state.activeGustStack - 1) * 0.14;
    const push = fromTapCharge ? 0.55 : 0.40;
    state.surgeEnergy = Math.min(1.4, state.surgeEnergy + push + stackBonus);
    playGustSound(0.55 + stackBonus);
    triggerCopilotHaptic(peerKey, "💨 推进震：小冲一下！", "wind", "gust-buzz", 32);
  }
}

function markGatePassed(idx) {
  const g = state.gates[idx];
  if (g.status === "passed") return;
  g.status = "passed";
  state.gatesPassed = state.gates.filter((x) => x.status === "passed").length;
  playChime([523.25, 659.25, 783.99], 0.08, 0.16);
  flashHaptic("💥 强震：穿过门啦！", "pulse");
  if (navigator.vibrate) navigator.vibrate([40, 25, 60]);
}

function spawnConfetti() {
  const colors = ["#ffd93d", "#ff6b6b", "#53e3a3", "#4dc3e0", "#ff9642", "#c77dff"];
  state.confetti = [];
  for (let i = 0; i < 95; i++) {
    state.confetti.push({
      x: Math.random() * 2.0, // screen normalized across both iPads (0..2)
      y: -0.1 - Math.random() * 0.8,
      vx: (Math.random() - 0.5) * 0.22,
      vy: 0.28 + Math.random() * 0.35,
      size: 6 + Math.random() * 6,
      rot: Math.random() * Math.PI * 2,
      vrot: (Math.random() - 0.5) * 8,
      color: colors[i % colors.length],
    });
  }
}

function loadLevel(index) {
  config.currentLevelIndex = Math.max(0, Math.min(LEVELS.length - 1, index));
  state = createLevelState(config.currentLevelIndex, state.runID + 1);
  renderLevelBar();
  updateOverlays();
}

function nextOrReplay() {
  if (config.currentLevelIndex < LEVELS.length - 1) {
    loadLevel(config.currentLevelIndex + 1);
  } else {
    loadLevel(0);
  }
}

// --- Simulation Step ---
function stepSimulation(dt) {
  if (state.isPaused) return;
  state.elapsed += dt;

  // Decay camera shake
  state.cameraShake = Math.max(0, state.cameraShake - dt * 3.5);

  // Decay tap-charge slightly only if idle for a while, very forgiving for 3yo
  if (state.copilotPower1 > 0 && state.elapsed - state.lastGustTime > 2.2) {
    state.copilotPower1 = Math.max(0, state.copilotPower1 - dt * 0.08);
  }

  // Refill wind phones
  for (const key of Object.keys(state.windStates)) {
    const g = state.windStates[key];
    if (g.charge < 1.0) {
      g.charge = Math.min(1.0, g.charge + dt / config.windCooldown);
    }
  }

  // Update splash particles
  state.splashes.forEach((p) => {
    p.x += p.vx * dt;
    p.y += p.vy * dt;
    p.life -= dt;
  });
  state.splashes = state.splashes.filter((p) => p.life > 0);

  if (state.phase === "arrived") {
    state.shoreElapsed += dt;
    state.surgeEnergy = Math.max(0, state.surgeEnergy - dt * 1.5);
    state.confetti.forEach((c) => {
      c.x += c.vx * dt;
      c.y += c.vy * dt;
      c.rot += c.vrot * dt;
      if (c.y > 1.1) {
        c.y = -0.05;
        c.x = Math.random() * 2.0;
      }
    });
    return;
  }

  // Smooth steering
  const targetHeading = state.steerInput * 0.58;
  state.boatHeading += (targetHeading - state.boatHeading) * Math.min(1, dt * 10);

  // Gate glow & waiting
  const waitDist = config.gateWaitOnRightSide ? 0.62 : 0.28;
  const glowDist = config.gateWaitOnRightSide ? 0.95 : 0.78;
  let waiting = false;
  for (const g of state.gates) {
    if (g.status !== "upcoming" && g.status !== "glowing") continue;
    const dist = g.x - state.boatX;
    if (g.status === "upcoming" && dist <= glowDist && dist > -0.05) {
      g.status = "glowing";
      playChime([523.25], 0.05, 0.11);
      flashHaptic("✨ 轻震：门亮啦，稳住！", "pulse");
      triggerCopilotHaptic("all", "✨ 轻提示震：门亮啦快摇！", "pulse", "gate-pulse", [20, 40, 20]);
    }
    if (g.status === "glowing" && dist <= waitDist && dist > 0.02 && gateContainsY(g, state.boatY)) {
      if (state.surgeEnergy < 0.18) {
        waiting = true;
      }
    }
  }
  state.isWaitingAtGate = waiting;

  // Move boat (scales gently with level speedMult!)
  const levelBaseSpeed = config.baseSpeed * LEVELS[state.levelIndex].speedMult;
  const forwardSpeed =
    state.isWaitingAtGate && state.surgeEnergy < 0.15
      ? 0
      : levelBaseSpeed + state.surgeEnergy * 0.85;
  state.boatSpeed = forwardSpeed;
  state.boatX += forwardSpeed * dt;

  const lateralMult = state.isWaitingAtGate ? 0.55 : 1.0;
  state.boatY += Math.sin(state.boatHeading) * 0.42 * lateralMult * dt;
  state.boatY = Math.max(0.13, Math.min(0.87, state.boatY));

  // Rock collisions (forgiving bounce + screen shake + device vibration!)
  for (const rock of state.rocks) {
    if (state.elapsed < rock.cooldownUntil) continue;
    // Aspect-adjusted distance (x is stretched slightly relative to y)
    const dx = (state.boatX - rock.x) * 1.15;
    const dy = state.boatY - rock.y;
    const hitDist = rock.r + 0.068;
    if (Math.hypot(dx, dy) < hitDist) {
      rock.cooldownUntil = state.elapsed + 1.0;
      state.rockHits += 1;
      state.cameraShake = 1.0;
      state.surgeEnergy = Math.max(0, state.surgeEnergy * 0.35);

      // Gentle push vertically away from rock so boat never gets stuck
      const pushDir = dy >= 0 ? 1 : -1;
      state.boatY = Math.max(0.14, Math.min(0.86, state.boatY + pushDir * 0.08));

      // Splash particles
      for (let i = 0; i < 12; i++) {
        const ang = (Math.PI * 2 * i) / 12;
        state.splashes.push({
          x: rock.x,
          y: rock.y,
          vx: Math.cos(ang) * (0.18 + Math.random() * 0.15),
          vy: Math.sin(ang) * (0.22 + Math.random() * 0.18),
          life: 0.45 + Math.random() * 0.25,
        });
      }

      playRockBumpSound();
      triggerDeviceImpactShake();
      flashHaptic("🪨 震动：撞到石头啦！", "rock");
    }
  }

  // Surge decay
  if (state.surgeEnergy > 0) {
    const decay = state.surgeEnergy > 0.8 ? 0.78 : 1.05;
    state.surgeEnergy = Math.max(0, state.surgeEnergy - decay * dt);
  }
  if (state.surgeEnergy < 0.05) {
    state.activeGustStack = 0;
  }

  // Gate pass / miss
  state.gates.forEach((g, idx) => {
    if (g.status !== "glowing") return;
    if (state.boatX >= g.x) {
      if (gateContainsY(g, state.boatY) && state.surgeEnergy > 0.2) {
        markGatePassed(idx);
      } else if (state.boatX >= g.x + 0.12) {
        g.status = "missed";
      }
    }
  });

  // Wake trail
  const wakeIntensity = Math.min(1.0, state.surgeEnergy);
  const lastW = state.wake[state.wake.length - 1];
  if (!lastW || Math.hypot(state.boatX - lastW.x, state.boatY - lastW.y) > 0.032) {
    state.wake.push({ x: state.boatX, y: state.boatY, intensity: wakeIntensity });
    if (state.wake.length > 44) state.wake.shift();
  }

  // Camera follow
  const maxCam = Math.max(0, state.shoreX - 1.55);
  const desiredCam = Math.max(0, Math.min(maxCam, state.boatX - BOAT_HOME_X));
  const currentScreenX = state.boatX - state.cameraX;
  let followRate = 1.6;
  if (state.surgeEnergy > 0.45) {
    followRate = 0.52;
  } else if (currentScreenX > 0.86 && currentScreenX < 1.18) {
    followRate = 2.9;
  }
  state.cameraX += (desiredCam - state.cameraX) * Math.min(1, dt * followRate);
  if (state.cameraX < state.boatX - 1.68) state.cameraX = state.boatX - 1.68;
  state.cameraX = Math.max(0, Math.min(maxCam, state.cameraX));

  // Shore arrival + Confetti + Victory Fanfare
  if (state.boatX >= state.shoreX) {
    state.boatX = state.shoreX;
    state.phase = "arrived";
    state.shoreElapsed = 0;
    state.isWaitingAtGate = false;
    clearedLevels.add(state.levelIndex);
    renderLevelBar();
    spawnConfetti();
    playChime([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.095, 0.19);
    flashHaptic("🎉 通关撒花！", "pulse");
    triggerCopilotHaptic("all", "🎉 欢快连震：到岸撒花！", "pulse", "gust-buzz", [40, 30, 40, 30, 90]);
    updateOverlays();
  }
}

// --- Themes & Canvas Rendering ---
const THEMES = {
  storybook: {
    waterTop: "#4dc3e0",
    waterMid: "#2fa5cb",
    waterBot: "#3fb6d6",
    ripple: "rgba(255,255,255,0.28)",
    grass: "#73c46b",
    bankEdge: "#e6d49c",
    sand: "#f6dfa8",
    meadow: "#76c96c",
    hull: "#d4793a",
    hullStroke: "#8a481e",
    deck: "#f2ba77",
    rock: "#7f8c8d",
    rockLight: "#a7b3b4",
    postUpcoming: "#df8647",
    postGlow: "#ffd026",
    postPassed: "#53e3a3",
  },
  origami: {
    waterTop: "#77c5f0",
    waterMid: "#59aee3",
    waterBot: "#69b9e8",
    ripple: "rgba(255,255,255,0.45)",
    grass: "#9ad18b",
    bankEdge: "#fff6e5",
    sand: "#faecc8",
    meadow: "#a5d896",
    hull: "#fffaf2",
    hullStroke: "#e75a4d",
    deck: "#ffe3dc",
    rock: "#8b98a6",
    rockLight: "#b8c3ce",
    postUpcoming: "#e75a4d",
    postGlow: "#ffbe2e",
    postPassed: "#38c996",
  },
  woodtoy: {
    waterTop: "#89cfd4",
    waterMid: "#6cbcc2",
    waterBot: "#7cc6cc",
    ripple: "rgba(255,250,240,0.34)",
    grass: "#b5c989",
    bankEdge: "#ebd8b7",
    sand: "#f0dec0",
    meadow: "#b5c989",
    hull: "#e09f5a",
    hullStroke: "#a4662c",
    deck: "#f6d7a8",
    rock: "#9b8b7a",
    rockLight: "#bfb09f",
    postUpcoming: "#d97b38",
    postGlow: "#f5c542",
    postPassed: "#67b89c",
  },
};

const leftCanvas = document.getElementById("leftCanvas");
const rightCanvas = document.getElementById("rightCanvas");

function resizeCanvas(canvas) {
  const rect = canvas.getBoundingClientRect();
  const dpr = Math.min(window.devicePixelRatio || 1, 2);
  const w = Math.max(1, Math.floor(rect.width * dpr));
  const h = Math.max(1, Math.floor(rect.height * dpr));
  if (canvas.width !== w || canvas.height !== h) {
    canvas.width = w;
    canvas.height = h;
  }
  const ctx = canvas.getContext("2d");
  ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  return { ctx, w: rect.width, h: rect.height };
}

function drawRiver(canvas, windowStartX, windowWidth, screenOffsetNorm, time) {
  const { ctx, w, h } = resizeCanvas(canvas);
  const pal = THEMES[config.theme];

  ctx.save();
  // Subtle canvas shake when hitting a rock
  if (state.cameraShake > 0) {
    const mag = state.cameraShake * 7;
    ctx.translate((Math.random() - 0.5) * mag, (Math.random() - 0.5) * mag);
  }

  const toX = (wx) => ((wx - windowStartX) / windowWidth) * w;
  const toY = (wy) => wy * h;

  // Water
  const grad = ctx.createLinearGradient(0, 0, 0, h);
  grad.addColorStop(0, pal.waterTop);
  grad.addColorStop(0.5, pal.waterMid);
  grad.addColorStop(1, pal.waterBot);
  ctx.fillStyle = grad;
  ctx.fillRect(-10, -10, w + 20, h + 20);

  // Ripples
  const spacing = 0.36;
  const firstIdx = Math.floor(windowStartX / spacing) - 1;
  const lastIdx = Math.ceil((windowStartX + windowWidth) / spacing) + 1;
  ctx.strokeStyle = pal.ripple;
  ctx.lineWidth = config.theme === "origami" ? 2.5 : 3;
  ctx.lineCap = "round";
  for (let i = firstIdx; i <= lastIdx; i++) {
    const wx = i * spacing + Math.sin(time * 1.4 + i) * 0.03;
    const sx = toX(wx);
    const lane = ((Math.abs(i * 37) % 7) + 1) / 8;
    const sy = toY(0.14 + lane * 0.72);
    ctx.beginPath();
    if (config.theme === "origami") {
      ctx.moveTo(sx - 18, sy);
      ctx.lineTo(sx, sy - 6);
      ctx.lineTo(sx + 18, sy);
    } else {
      ctx.moveTo(sx - 20, sy);
      ctx.quadraticCurveTo(sx, sy - 7, sx + 20, sy);
    }
    ctx.stroke();
  }

  // Banks
  const bankH = h * 0.10;
  ctx.fillStyle = pal.grass;
  ctx.fillRect(0, 0, w, bankH);
  ctx.fillRect(0, h - bankH, w, bankH);
  ctx.fillStyle = pal.bankEdge;
  ctx.fillRect(0, bankH - 5, w, 7);
  ctx.fillRect(0, h - bankH - 2, w, 7);

  // Shore
  const shoreLeft = toX(state.shoreX);
  if (shoreLeft < w + 80) {
    ctx.fillStyle = pal.sand;
    ctx.fillRect(shoreLeft, 0, w - shoreLeft + 100, h);
    ctx.fillStyle = pal.meadow;
    ctx.fillRect(shoreLeft + 44, 0, w - shoreLeft + 80, h);

    const colors = ["#ff7aa2", "#ffd93d", "#ff9642", "#ffffff"];
    for (let i = 0; i < Math.max(4, state.gatesPassed * 6); i++) {
      const fx = shoreLeft + 68 + ((i * 41) % 150);
      const fy = h * (0.15 + (i % 7) * 0.11);
      const r = 5 + Math.sin(time * 3 + i) * 1.2;
      ctx.fillStyle = colors[i % colors.length];
      ctx.beginPath();
      ctx.arc(fx, fy, r, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  // River Rocks (Obstacles)
  for (const rock of state.rocks) {
    const rx = toX(rock.x);
    if (rx < -80 || rx > w + 80) continue;
    const ry = toY(rock.y);
    const rr = rock.r * h;

    // White foam ring around rock
    const foamPulse = 1 + 0.08 * Math.sin(time * 3.5 + rock.id);
    ctx.strokeStyle = "rgba(255,255,255,0.55)";
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.ellipse(rx, ry + 3, rr * 1.24 * foamPulse, rr * 0.92 * foamPulse, 0, 0, Math.PI * 2);
    ctx.stroke();

    // Rock body
    ctx.fillStyle = pal.rock;
    ctx.beginPath();
    ctx.ellipse(rx, ry, rr * 1.08, rr * 0.84, -0.15, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = pal.rockLight;
    ctx.beginPath();
    ctx.ellipse(rx - rr * 0.2, ry - rr * 0.2, rr * 0.52, rr * 0.36, -0.2, 0, Math.PI * 2);
    ctx.fill();
  }

  // Splash particles
  ctx.fillStyle = "rgba(255,255,255,0.88)";
  for (const p of state.splashes) {
    const sx = toX(p.x);
    const sy = toY(p.y);
    ctx.beginPath();
    ctx.arc(sx, sy, Math.max(2, p.life * 10), 0, Math.PI * 2);
    ctx.fill();
  }

  // Wake
  if (state.wake.length >= 2) {
    for (let i = 1; i < state.wake.length; i++) {
      const p0 = state.wake[i - 1];
      const p1 = state.wake[i];
      const age = i / state.wake.length;
      const alpha = Math.max(0.08, age * (0.25 + p1.intensity * 0.65));
      ctx.strokeStyle =
        p1.intensity > 0.5
          ? `rgba(255, 245, 165, ${alpha})`
          : `rgba(255, 255, 255, ${alpha * 0.85})`;
      ctx.lineWidth = 3 + age * (5 + p1.intensity * 14);
      ctx.lineCap = "round";
      ctx.beginPath();
      ctx.moveTo(toX(p0.x), toY(p0.y));
      ctx.lineTo(toX(p1.x), toY(p1.y));
      ctx.stroke();
    }
  }

  // Gates
  for (const g of state.gates) {
    const gx = toX(g.x);
    if (gx < -100 || gx > w + 100) continue;
    const topY = toY(g.centerY - g.width * 0.5);
    const botY = toY(g.centerY + g.width * 0.5);
    const gh = botY - topY;
    const pulse = 0.5 + 0.5 * Math.sin(time * 5.2);

    if (g.status === "glowing") {
      const gw = 36 + pulse * 14;
      ctx.fillStyle = `rgba(255, 224, 66, ${0.32 + pulse * 0.24})`;
      ctx.beginPath();
      ctx.roundRect(gx - gw / 2, topY, gw, gh, gw / 2);
      ctx.fill();
      ctx.fillStyle = `rgba(255, 255, 255, ${0.55 + pulse * 0.3})`;
      ctx.beginPath();
      ctx.roundRect(gx - 8, topY + 6, 16, Math.max(8, gh - 12), 8);
      ctx.fill();
    } else if (g.status === "passed") {
      ctx.fillStyle = "rgba(83, 227, 163, 0.45)";
      ctx.beginPath();
      ctx.roundRect(gx - 11, topY, 22, gh, 11);
      ctx.fill();
    } else {
      ctx.fillStyle = g.status === "missed" ? "rgba(255,255,255,0.10)" : "rgba(255,255,255,0.24)";
      ctx.beginPath();
      ctx.roundRect(gx - 5, topY, 10, gh, 5);
      ctx.fill();
    }

    const postColor =
      g.status === "glowing"
        ? pal.postGlow
        : g.status === "passed"
        ? pal.postPassed
        : g.status === "missed"
        ? "rgba(140,140,140,0.55)"
        : pal.postUpcoming;

    for (const py of [topY, botY]) {
      ctx.fillStyle = postColor;
      ctx.strokeStyle = "rgba(255,255,255,0.9)";
      ctx.lineWidth = 2.5;
      ctx.beginPath();
      if (config.theme === "woodtoy") {
        ctx.roundRect(gx - 11, py - 11, 22, 22, 6);
      } else {
        ctx.arc(gx, py, 11, 0, Math.PI * 2);
      }
      ctx.fill();
      ctx.stroke();
    }
  }

  // Boat & Two Big Bobbleheads
  const bx = toX(state.boatX);
  const by = toY(state.boatY);
  if (bx > -140 && bx < w + 140) {
    const scale = Math.min(w, h) / 420;
    const excited =
      state.phase === "arrived"
        ? 1.3 + state.gatesPassed * 0.4
        : 1.0 + Math.min(1.5, state.surgeEnergy * 1.1);

    ctx.save();
    ctx.translate(bx, by);
    ctx.rotate(state.boatHeading);
    ctx.scale(scale, scale);

    ctx.fillStyle = "rgba(0,0,0,0.15)";
    ctx.beginPath();
    ctx.ellipse(2, 6, 68, 34, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = pal.hull;
    ctx.strokeStyle = pal.hullStroke;
    ctx.lineWidth = 4;
    ctx.beginPath();
    if (config.theme === "origami") {
      ctx.moveTo(76, 0);
      ctx.lineTo(-46, -34);
      ctx.lineTo(-64, 0);
      ctx.lineTo(-46, 34);
      ctx.closePath();
    } else if (config.theme === "woodtoy") {
      ctx.roundRect(-62, -34, 128, 68, 30);
    } else {
      ctx.moveTo(76, 0);
      ctx.quadraticCurveTo(22, -40, -52, -34);
      ctx.lineTo(-64, -22);
      ctx.lineTo(-64, 22);
      ctx.lineTo(-52, 34);
      ctx.quadraticCurveTo(22, 40, 76, 0);
      ctx.closePath();
    }
    ctx.fill();
    ctx.stroke();

    ctx.fillStyle = pal.deck;
    ctx.beginPath();
    ctx.ellipse(-4, 0, 44, 22, 0, 0, Math.PI * 2);
    ctx.fill();

    const steerBob = Math.sin(time * 3.1 * excited) * 0.14 * excited;
    const steerAngle = steerBob + state.steerInput * 0.45;
    const sinceGust = Math.max(0, state.elapsed - state.lastGustTime);
    const gustNod = sinceGust < 0.55 ? Math.sin((sinceGust * Math.PI) / 0.55) * 0.48 : 0;
    const windBob = Math.sin(time * 3.7 * excited + 1.5) * 0.14 * excited;
    const windAngle = windBob + gustNod;

    drawHead(ctx, 16, -22, 29, steerAngle, avatars.steerImg, "#ffdc59", "rgba(255,145,77,0.45)", excited > 1.35);
    drawHead(ctx, 12, 23, 27, windAngle, avatars.windImg, "#ffe673", "rgba(255,120,165,0.42)", excited > 1.35 || sinceGust < 0.55);

    ctx.restore();
  }

  // Dual-screen Celebration Confetti ("撒花")
  if (state.phase === "arrived" && state.confetti.length > 0) {
    const span = config.dualScreen ? 1.0 : 2.0;
    for (const c of state.confetti) {
      const localX = (c.x - screenOffsetNorm) / span;
      if (localX < -0.05 || localX > 1.05) continue;
      ctx.save();
      ctx.translate(localX * w, c.y * h);
      ctx.rotate(c.rot);
      ctx.fillStyle = c.color;
      ctx.fillRect(-c.size / 2, -c.size * 0.32, c.size, c.size * 0.64);
      ctx.restore();
    }
  }

  ctx.restore();
}

function drawHead(ctx, x, y, r, angle, img, tint, cheek, excited) {
  ctx.save();
  ctx.translate(x, y);
  ctx.rotate(angle);
  if (img) {
    ctx.save();
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, Math.PI * 2);
    ctx.clip();
    const aspect = img.width / img.height;
    let dw = r * 2;
    let dh = r * 2;
    if (aspect > 1) dw = dh * aspect;
    else dh = dw / aspect;
    ctx.drawImage(img, -dw / 2, -dh / 2, dw, dh);
    ctx.restore();
    ctx.strokeStyle = "#fff";
    ctx.lineWidth = 3.5;
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, Math.PI * 2);
    ctx.stroke();
  } else {
    ctx.fillStyle = tint;
    ctx.strokeStyle = "#fff";
    ctx.lineWidth = 3;
    ctx.beginPath();
    ctx.arc(0, 0, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.stroke();

    ctx.fillStyle = cheek;
    ctx.beginPath();
    ctx.ellipse(-r * 0.45, 5, 5, 3.5, 0, 0, Math.PI * 2);
    ctx.ellipse(r * 0.45, 5, 5, 3.5, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.fillStyle = "#332924";
    ctx.beginPath();
    ctx.ellipse(-8, -7, 3.3, 4, 0, 0, Math.PI * 2);
    ctx.ellipse(8, -7, 3.3, 4, 0, 0, Math.PI * 2);
    ctx.fill();

    ctx.strokeStyle = "#332924";
    ctx.lineWidth = 3.2;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.moveTo(-10, 4);
    ctx.quadraticCurveTo(0, excited ? 17 : 12, 10, 4);
    ctx.stroke();
  }
  ctx.restore();
}

// --- UI Sync ---
function renderLevelBar() {
  const container = document.getElementById("levelPills");
  container.innerHTML = "";
  LEVELS.forEach((lvl, idx) => {
    const btn = document.createElement("button");
    btn.className = "lvl-btn";
    if (idx === config.currentLevelIndex) btn.classList.add("current");
    if (clearedLevels.has(idx)) btn.classList.add("cleared");
    btn.textContent = String(lvl.id);
    btn.title = `第 ${lvl.id} 关 · ${lvl.name}`;
    btn.addEventListener("click", () => {
      ensureAudio();
      loadLevel(idx);
    });
    container.appendChild(btn);
  });
  const cur = LEVELS[config.currentLevelIndex];
  const diffStars = "★".repeat(cur.difficulty) + "☆".repeat(5 - cur.difficulty);
  document.getElementById("levelDesc").textContent = `第 ${cur.id} 关 · ${cur.icon} ${cur.name}  难度 ${diffStars}（${cur.rocks.length} 块石头）`;
  document.getElementById("btnStartFromLobby").textContent = `⛵ 开始第 ${cur.id} 关 · ${cur.name}`;
}

function syncLobbyAndCards() {
  // Right iPad
  const rBtn = document.getElementById("lobbyRightIpadBtn");
  rBtn.classList.toggle("connected", config.dualScreen);
  document.getElementById("lobbyRightIpadTag").textContent = config.dualScreen ? "已加入" : "单屏模式";
  document.getElementById("lobbyRightIpadTag").className = `dev-tag ${config.dualScreen ? "green" : "gray"}`;

  // Steer Phone & Watch role sync
  const watchOn = devices.watchConnected;
  const steerOn = devices.steerPhoneConnected;
  document.getElementById("lobbyWatchBtn").classList.toggle("connected", watchOn);
  document.getElementById("lobbyWatchTag").textContent = watchOn ? "已接管方向" : "点击加入";
  document.getElementById("lobbyWatchTag").className = `dev-tag ${watchOn ? "orange" : "gray"}`;

  document.getElementById("lobbySteerPhoneBtn").classList.toggle("connected", steerOn);
  document.getElementById("lobbySteerTag").textContent = !steerOn
    ? "未连接"
    : watchOn
    ? "已让给手表"
    : "管方向";
  document.getElementById("lobbySteerTag").className = `dev-tag ${!steerOn ? "gray" : watchOn ? "blue" : "orange"}`;

  document.getElementById("lobbyCopilot1Btn").classList.toggle("connected", devices.wind1Connected);
  document.getElementById("lobbyCopilot1Tag").textContent = devices.wind1Connected ? "出力气" : "未连接";
  document.getElementById("lobbyCopilot1Tag").className = `dev-tag ${devices.wind1Connected ? "blue" : "gray"}`;

  document.getElementById("lobbyCopilot2Btn").classList.toggle("connected", devices.wind2Connected);
  document.getElementById("lobbyCopilot2Tag").textContent = devices.wind2Connected ? "出力气" : "未连接";
  document.getElementById("lobbyCopilot2Tag").className = `dev-tag ${devices.wind2Connected ? "blue" : "gray"}`;

  // Sync card checkboxes & classes
  document.getElementById("toggleSteerConnected").checked = steerOn;
  document.getElementById("steerPhoneCard").classList.toggle("disconnected", !steerOn);
  document.getElementById("steerCardTitle").textContent = watchOn
    ? "☸️ 轮舵手机（手表接管中）"
    : "☸️ 轮舵手机（船舵手）";
  document.getElementById("steerSlider").disabled = !steerOn || watchOn;

  document.getElementById("toggleWatchConnected").checked = watchOn;
  document.getElementById("watchCard").classList.toggle("disconnected", !watchOn);
  document.getElementById("watchSlider").disabled = !watchOn;
  document.getElementById("watchCaption").textContent = watchOn ? "罗盘控向中" : "未加入";

  document.getElementById("toggleWind1Connected").checked = devices.wind1Connected;
  document.getElementById("windPhone1Card").classList.toggle("disconnected", !devices.wind1Connected);
  document.getElementById("toggleWind2Connected").checked = devices.wind2Connected;

  updateOverlays();
}

function updateOverlays() {
  const needsSteer = activeSteerSource() === "none";
  const needsWind = !devices.wind1Connected && !devices.wind2Connected;
  const isSailing = state.phase === "sailing";
  const isArrived = state.phase === "arrived";

  document.getElementById("leftFallbackSteer").hidden = !(needsSteer && isSailing);
  document.getElementById("rightFallbackSteer").hidden = !(needsSteer && isSailing);
  document.getElementById("leftFallbackWind").hidden = !(needsWind && isSailing);
  document.getElementById("rightFallbackWind").hidden = !(needsWind && isSailing);

  document.getElementById("leftShoreOverlay").hidden = !isArrived;
  document.getElementById("rightShoreOverlay").hidden = !isArrived;

  const lvl = LEVELS[state.levelIndex];
  const title = `🎉 ${lvl.icon} ${lvl.name} · 到岸啦！`;
  const sub = `第 ${lvl.id} 关过了 ${state.gatesPassed}/3 道门 · 撞石头 ${state.rockHits} 次`;
  document.getElementById("leftShoreTitle").textContent = title;
  document.getElementById("rightShoreTitle").textContent = title;
  document.getElementById("leftShoreSub").textContent = sub;
  document.getElementById("rightShoreSub").textContent = sub;

  const isLast = state.levelIndex >= LEVELS.length - 1;
  const nextLvl = !isLast ? LEVELS[state.levelIndex + 1] : LEVELS[0];
  const nextLabel = isLast ? "🏆 从第 1 关再来" : `➡️ 第 ${nextLvl.id} 关 ${nextLvl.icon}${nextLvl.name}`;
  document.getElementById("leftNextBtn").textContent = nextLabel;
  document.getElementById("rightNextBtn").textContent = nextLabel;

  document.getElementById("leftPauseOverlay").hidden = !state.isPaused;
  document.getElementById("rightPauseOverlay").hidden = !state.isPaused;
}

function syncHUD() {
  const starsHtml = state.gates.map((g) => (g.status === "passed" ? "⭐" : "☆")).join(" ");
  document.getElementById("leftStars").textContent = starsHtml;
  document.getElementById("rightStars").textContent = starsHtml;

  // Ship's Helm Wheel rotation & Gyro bubble
  const wheelDeg = state.steerInput * 95;
  const wheelEl = document.getElementById("helmWheel");
  wheelEl.style.transform = `rotate(${wheelDeg}deg)`;
  wheelEl.classList.toggle("glowing", state.isWaitingAtGate);

  const bubble = document.getElementById("gyroBubble");
  bubble.style.left = `${50 + state.steerInput * 42}%`;

  // Watch compass needle
  const needle = document.getElementById("watchNeedle");
  needle.style.transform = `rotate(${90 + (state.boatHeading * 180) / Math.PI}deg)`;

  // Haptic badge
  const badge = document.getElementById("steerHapticBadge");
  if (state.elapsed < state.hapticUntil) {
    badge.textContent = state.hapticMessage;
    badge.className = `haptic-badge ${state.hapticKind}`;
  } else {
    badge.textContent = state.isWaitingAtGate ? "门亮啦！稳住等风" : "放平直行";
    badge.className = "haptic-badge";
  }

  // Co-Pilot 1 & 2 haptic badges
  const cb1 = document.getElementById("copilotHapticBadge1");
  if (state.elapsed < state.copilotHaptic1.until) {
    cb1.textContent = state.copilotHaptic1.text;
    cb1.className = `haptic-badge ${state.copilotHaptic1.kind}`;
  } else {
    cb1.textContent = state.isWaitingAtGate ? "✨ 等你出风！" : "准备出力";
    cb1.className = "haptic-badge";
  }

  const cb2 = document.getElementById("copilotHapticBadge2");
  if (state.elapsed < state.copilotHaptic2.until) {
    cb2.textContent = state.copilotHaptic2.text;
    cb2.className = `haptic-badge ${state.copilotHaptic2.kind}`;
  } else {
    cb2.textContent = state.isWaitingAtGate ? "✨ 一起叠风！" : "等待叠风";
    cb2.className = "haptic-badge";
  }

  // Co-Pilot 1 tap power bar & wind cooldown
  const pct = Math.round(state.copilotPower1 * 100);
  document.getElementById("powerPct1").textContent = `力气 ${pct}%`;
  document.getElementById("powerBar1").style.width = `${pct}%`;

  const g1 = state.windStates.wind1;
  const btn1 = document.getElementById("btnShakeWind1");
  btn1.classList.toggle("waiting", g1.charge >= 0.999 && state.isWaitingAtGate);
  document.getElementById("windCooldown1").textContent =
    g1.charge >= 0.999 ? (state.isWaitingAtGate ? "快摇！" : "鼓满了") : `${Math.round(g1.charge * 100)}%`;

  const g2 = state.windStates.wind2;
  const btn2 = document.getElementById("btnShakeWind2");
  btn2.classList.toggle("waiting", g2.charge >= 0.999 && state.isWaitingAtGate);
  document.getElementById("windCooldown2").textContent =
    g2.charge >= 0.999 ? "鼓满了" : `${Math.round(g2.charge * 100)}%`;

  // State inspector
  const screenX = state.boatX - state.cameraX;
  const whichScreen = !config.dualScreen
    ? "单屏"
    : screenX < 0.94
    ? "左屏"
    : screenX > 1.06
    ? "右屏 ✨"
    : "正在跨中缝 ➡️";
  document.getElementById("stateReadout").textContent = [
    `第 ${LEVELS[state.levelIndex].id}/10 关 · 过门 ${state.gatesPassed}/3 · 撞石 ${state.rockHits}`,
    `掌舵: ${activeSteerSource() === "watch" ? "Apple Watch" : activeSteerSource() === "phone" ? "轮舵手机" : "平板补位"} · 船位置: ${whichScreen}`,
    `大风能量: ${state.surgeEnergy.toFixed(2)} (叠×${state.activeGustStack}) · 等风: ${state.isWaitingAtGate ? "是" : "否"}`,
  ].join("\n");
}

function wiggleButton(key) {
  const id = key === "wind1" ? "btnShakeWind1" : key === "wind2" ? "btnShakeWind2" : null;
  if (!id) return;
  const el = document.getElementById(id);
  el.classList.remove("wiggle");
  void el.offsetWidth;
  el.classList.add("wiggle");
}

// --- Event Wiring ---
document.querySelectorAll("[data-theme-btn]").forEach((btn) => {
  btn.addEventListener("click", () => {
    config.theme = btn.dataset.themeBtn;
    document.body.dataset.theme = config.theme;
    document.querySelectorAll("[data-theme-btn]").forEach((b) => b.classList.toggle("active", b === btn));
  });
});

function toggleDualMode() {
  config.dualScreen = !config.dualScreen;
  const btn = document.getElementById("btnDualMode");
  btn.classList.toggle("active", config.dualScreen);
  btn.textContent = config.dualScreen ? "📱+📱 双 iPad" : "📱 单 iPad";
  document.getElementById("ipadRig").classList.toggle("single-mode", !config.dualScreen);
  document.getElementById("leftIpadLabel").textContent = config.dualScreen ? "左屏主机" : "单屏整条河";
  syncLobbyAndCards();
}
document.getElementById("btnDualMode").addEventListener("click", toggleDualMode);
document.getElementById("lobbyRightIpadBtn").addEventListener("click", toggleDualMode);

document.getElementById("btnGateSide").addEventListener("click", (e) => {
  config.gateWaitOnRightSide = !config.gateWaitOnRightSide;
  e.target.classList.toggle("active", config.gateWaitOnRightSide);
  e.target.textContent = config.gateWaitOnRightSide ? "🚪 门在右屏左侧等风" : "🚪 门在左屏边缘等风";
});

document.getElementById("btnSound").addEventListener("click", (e) => {
  config.soundEnabled = !config.soundEnabled;
  e.target.classList.toggle("active", config.soundEnabled);
  e.target.textContent = config.soundEnabled ? "🔊 流水+音效开" : "🔇 音效已静音";
  ensureAudio();
});

document.getElementById("btnPause").addEventListener("click", (e) => {
  state.isPaused = !state.isPaused;
  e.target.classList.toggle("active", state.isPaused);
  e.target.textContent = state.isPaused ? "▶️ 恢复亮屏" : "⏸ 左屏锁屏";
  updateOverlays();
});

document.getElementById("btnNewRun").addEventListener("click", () => loadLevel(config.currentLevelIndex));
document.querySelectorAll("[data-replay]").forEach((b) => b.addEventListener("click", () => loadLevel(config.currentLevelIndex)));
document.querySelectorAll("[data-next-level]").forEach((b) => b.addEventListener("click", nextOrReplay));

// Lobby open/close & device toggles
const lobbyModal = document.getElementById("lobbyModal");
document.getElementById("btnLobby").addEventListener("click", () => {
  lobbyModal.hidden = false;
  syncLobbyAndCards();
});
document.getElementById("btnCloseLobby").addEventListener("click", () => {
  ensureAudio();
  lobbyModal.hidden = true;
});
document.getElementById("btnStartFromLobby").addEventListener("click", () => {
  ensureAudio();
  lobbyModal.hidden = true;
});
document.getElementById("lobbySteerPhoneBtn").addEventListener("click", () => {
  devices.steerPhoneConnected = !devices.steerPhoneConnected;
  syncLobbyAndCards();
});
document.getElementById("lobbyWatchBtn").addEventListener("click", () => {
  devices.watchConnected = !devices.watchConnected;
  syncLobbyAndCards();
});
document.getElementById("lobbyCopilot1Btn").addEventListener("click", () => {
  devices.wind1Connected = !devices.wind1Connected;
  syncLobbyAndCards();
});
document.getElementById("lobbyCopilot2Btn").addEventListener("click", () => {
  devices.wind2Connected = !devices.wind2Connected;
  syncLobbyAndCards();
});

// Steer Phone & Watch sliders
const steerSlider = document.getElementById("steerSlider");
const watchSlider = document.getElementById("watchSlider");

steerSlider.addEventListener("input", () => {
  if (activeSteerSource() !== "phone") return;
  state.steerInput = parseFloat(steerSlider.value);
});
document.getElementById("btnSteerCenter").addEventListener("click", () => {
  steerSlider.value = "0";
  if (activeSteerSource() === "phone") state.steerInput = 0;
});

watchSlider.addEventListener("input", () => {
  if (activeSteerSource() !== "watch") return;
  state.steerInput = parseFloat(watchSlider.value);
});
document.getElementById("btnWatchCenter").addEventListener("click", () => {
  watchSlider.value = "0";
  if (activeSteerSource() === "watch") state.steerInput = 0;
});

document.getElementById("toggleSteerConnected").addEventListener("change", (e) => {
  devices.steerPhoneConnected = e.target.checked;
  syncLobbyAndCards();
});
document.getElementById("toggleWatchConnected").addEventListener("change", (e) => {
  devices.watchConnected = e.target.checked;
  syncLobbyAndCards();
});
document.getElementById("toggleWind1Connected").addEventListener("change", (e) => {
  devices.wind1Connected = e.target.checked;
  syncLobbyAndCards();
});
document.getElementById("toggleWind2Connected").addEventListener("change", (e) => {
  devices.wind2Connected = e.target.checked;
  syncLobbyAndCards();
});

// Co-Pilot 1 & 2 buttons
document.getElementById("btnTapPower1").addEventListener("click", () => {
  if (devices.wind1Connected) tapChargePower();
});
document.getElementById("btnShakeWind1").addEventListener("click", () => {
  if (devices.wind1Connected) triggerWind("wind1");
});
document.getElementById("btnShakeWind2").addEventListener("click", () => {
  if (devices.wind2Connected) triggerWind("wind2");
});

// Fallback iPad controls
document.querySelectorAll("[data-steer-hold]").forEach((btn) => {
  const val = parseFloat(btn.dataset.steerHold);
  const start = () => { if (activeSteerSource() === "none") state.steerInput = val; };
  const end = () => { if (activeSteerSource() === "none") state.steerInput = 0; };
  btn.addEventListener("pointerdown", start);
  btn.addEventListener("pointerup", end);
  btn.addEventListener("pointerleave", end);
});
["leftFallbackWind", "rightFallbackWind"].forEach((id) => {
  document.getElementById(id).addEventListener("click", () => triggerWind("fallback"));
});

// Keyboard shortcuts
const heldKeys = new Set();
window.addEventListener("keydown", (e) => {
  if (e.target.tagName === "INPUT") return;
  if (!lobbyModal.hidden) return;
  if (e.code === "ArrowUp" || e.code === "KeyW") {
    e.preventDefault();
    heldKeys.add("up");
    if (activeSteerSource() !== "none") {
      state.steerInput = -0.85;
      steerSlider.value = "-0.85";
      watchSlider.value = "-0.85";
    }
  } else if (e.code === "ArrowDown" || e.code === "KeyS") {
    e.preventDefault();
    heldKeys.add("down");
    if (activeSteerSource() !== "none") {
      state.steerInput = 0.85;
      steerSlider.value = "0.85";
      watchSlider.value = "0.85";
    }
  } else if (e.code === "Space") {
    e.preventDefault();
    if (devices.wind1Connected) triggerWind("wind1");
    else if (!devices.wind2Connected) triggerWind("fallback");
  } else if (e.code === "Enter") {
    e.preventDefault();
    if (devices.wind2Connected) triggerWind("wind2");
  }
});

window.addEventListener("keyup", (e) => {
  if (e.code === "ArrowUp" || e.code === "KeyW") heldKeys.delete("up");
  if (e.code === "ArrowDown" || e.code === "KeyS") heldKeys.delete("down");
  if (!heldKeys.has("up") && !heldKeys.has("down") && activeSteerSource() !== "none") {
    if (e.code === "ArrowUp" || e.code === "KeyW" || e.code === "ArrowDown" || e.code === "KeyS") {
      state.steerInput = 0;
      steerSlider.value = "0";
      watchSlider.value = "0";
    }
  }
});

// Photo upload
function bindPhotoUpload(inputId, previewId, targetKey) {
  document.getElementById(inputId).addEventListener("change", (e) => {
    const file = e.target.files?.[0];
    if (!file) return;
    const url = URL.createObjectURL(file);
    const img = new Image();
    img.onload = () => {
      avatars[targetKey] = img;
      const preview = document.getElementById(previewId);
      preview.textContent = "";
      preview.style.backgroundImage = `url(${url})`;
    };
    img.src = url;
  });
}
bindPhotoUpload("steerPhotoInput", "steerAvatarPreview", "steerImg");
bindPhotoUpload("windPhotoInput", "windAvatarPreview", "windImg");

// Tuning sliders
function bindSlider(inputId, valId, key, extra) {
  const el = document.getElementById(inputId);
  el.addEventListener("input", () => {
    const v = parseFloat(el.value);
    config[key] = v;
    document.getElementById(valId).textContent = el.value;
    if (extra) extra(v);
  });
}
bindSlider("paramBaseSpeed", "valBaseSpeed", "baseSpeed");
bindSlider("paramGustPower", "valGustPower", "gustPower");
bindSlider("paramBezelWidth", "valBezelWidth", "bezelWidth", (v) => {
  document.getElementById("ipadSeam").style.width = `${v}px`;
});

// --- Main Loop ---
let lastTime = performance.now();
function loop(now) {
  const dt = Math.min(0.05, (now - lastTime) / 1000);
  lastTime = now;

  if (lobbyModal.hidden) {
    stepSimulation(dt);
  }
  const t = now / 1000;
  if (config.dualScreen) {
    drawRiver(leftCanvas, state.cameraX, HALF_VIEWPORT, 0.0, t);
    drawRiver(rightCanvas, state.cameraX + HALF_VIEWPORT, HALF_VIEWPORT, 1.0, t);
  } else {
    drawRiver(leftCanvas, state.cameraX, VIEWPORT_WIDTH, 0.0, t);
  }
  syncHUD();
  requestAnimationFrame(loop);
}

renderLevelBar();
syncLobbyAndCards();
requestAnimationFrame(loop);
