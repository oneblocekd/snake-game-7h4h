#!/usr/bin/env python3
"""
Adds "juice" (sound, particles, screen shake, vibration, mute button) and
power-ups (Ghost, Shield, 2x Score, combo multiplier) to The Snakes of JEE.

Usage (run in the folder that contains index.html):
    python apply_upgrade.py            # patches index.html
    python apply_upgrade.py game.html  # or name the file yourself

Safe by design: it makes index.backup.html first, and if ANY anchor in your
file doesn't match exactly once, it stops without changing anything.
"""
import pathlib
import shutil
import sys

path = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "index.html")
if not path.exists():
    sys.exit(f"Can't find {path}. Run this from the folder that has your index.html.")

raw = path.read_text(encoding="utf-8")
crlf = "\r\n" in raw
src = raw.replace("\r\n", "\n")

if "Juice + power-ups" in src:
    sys.exit("Already applied. Nothing to do.")

# ---------------------------------------------------------------- CSS
CSS = r"""
    .toolbar-actions { display: flex; align-items: center; gap: 8px; }
    #mute-button { min-width: 40px; font-size: 15px; }
  </style>"""

# ---------------------------------------------------------------- HTML
OLD_PAUSE = '<button class="icon-button" id="pause-button" type="button" aria-label="Pause game" hidden>Ⅱ <span>Pause</span></button>'
NEW_PAUSE = (
    '<div class="toolbar-actions">'
    '<button class="icon-button" id="mute-button" type="button" aria-label="Mute sound" aria-pressed="false">🔊</button>'
    + OLD_PAUSE +
    '</div>'
)

# ---------------------------------------------------------------- FX MODULE
FX = r"""/* ===== Juice + power-ups ===== */
      const reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
      const muteButton = document.querySelector("#mute-button");
      const COMBO_WINDOW = 4000;
      const POWER_TYPES = {
        ghost: { emoji: "👻", color: "#b78cff", label: "Ghost mode", duration: 6000 },
        shield: { emoji: "🛡️", color: "#6ad7ff", label: "Shield ready" },
        x2: { emoji: "✨", color: "#ffd166", label: "2× score", duration: 8000 }
      };
      const fx = { ghostUntil: 0, x2Until: 0, shield: false, graceUntil: 0, combo: 0, lastEatAt: -Infinity };
      let muted = localStorage.getItem("neon-snake-muted") === "1";
      let audioCtx = null;
      let gameClock = 0;
      let shakeTime = 0;
      let shakeTotal = 1;
      let shakePower = 0;
      let lastFxTs = 0;
      let particles = [];
      let popups = [];
      let power = null;

      function tone(freq, dur, type = "sine", vol = .06, slide = 0, delay = 0) {
        if (muted) return;
        try {
          audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)();
          if (audioCtx.state === "suspended") audioCtx.resume();
          const t = audioCtx.currentTime + delay;
          const osc = audioCtx.createOscillator();
          const gain = audioCtx.createGain();
          osc.type = type;
          osc.frequency.setValueAtTime(freq, t);
          if (slide) osc.frequency.exponentialRampToValueAtTime(Math.max(40, freq + slide), t + dur);
          gain.gain.setValueAtTime(vol, t);
          gain.gain.exponentialRampToValueAtTime(.0001, t + dur);
          osc.connect(gain);
          gain.connect(audioCtx.destination);
          osc.start(t);
          osc.stop(t + dur + .02);
        } catch { /* audio unavailable */ }
      }

      function buzz(pattern) {
        if (!muted && navigator.vibrate) navigator.vibrate(pattern);
      }

      function shake(amount, ms) {
        shakePower = amount;
        shakeTime = shakeTotal = ms;
      }

      function burst(cx, cy, color, count) {
        for (let i = 0; i < count; i += 1) {
          const angle = Math.random() * Math.PI * 2;
          const speed = 1 + Math.random() * 3.2;
          const life = 450 + Math.random() * 350;
          particles.push({
            x: (cx + .5) * cell, y: (cy + .5) * cell,
            vx: Math.cos(angle) * speed, vy: Math.sin(angle) * speed,
            life, max: life, color, size: 1.5 + Math.random() * 2.5
          });
        }
      }

      function popup(cx, cy, text, color) {
        popups.push({ x: (cx + .5) * cell, y: cy * cell, text, color, life: 900 });
      }

      function resetFx() {
        gameClock = 0;
        power = null;
        particles = [];
        popups = [];
        shakeTime = 0;
        fx.ghostUntil = 0;
        fx.x2Until = 0;
        fx.shield = false;
        fx.graceUntil = 0;
        fx.combo = 0;
        fx.lastEatAt = -Infinity;
      }

      function ghostActive() {
        return gameClock < fx.ghostUntil;
      }

      function scoreEaten() {
        fx.combo = gameClock - fx.lastEatAt <= COMBO_WINDOW ? Math.min(5, fx.combo + 1) : 1;
        fx.lastEatAt = gameClock;
        const gained = 10 * fx.combo * (gameClock < fx.x2Until ? 2 : 1);
        burst(food.x, food.y, "#ff5f91", 12 + fx.combo * 2);
        popup(food.x, food.y, fx.combo > 1 ? `+${gained} ×${fx.combo}` : `+${gained}`, fx.combo > 1 ? "#6affc5" : "#ffe5ed");
        tone(420 + fx.combo * 60, .09, "triangle", .06);
        buzz(12);
        return gained;
      }

      function maybeSpawnPower() {
        if (power || !food || Math.random() > .3) return;
        const free = [];
        for (let x = 0; x < columns; x += 1) {
          for (let y = 0; y < rows; y += 1) {
            if (food.x === x && food.y === y) continue;
            if (snake.some((s) => s.x === x && s.y === y)) continue;
            if (obstacles.some((o) => o.x === x && o.y === y)) continue;
            free.push({ x, y });
          }
        }
        if (!free.length) return;
        const spot = free[Math.floor(Math.random() * free.length)];
        const types = Object.keys(POWER_TYPES);
        power = { ...spot, type: types[Math.floor(Math.random() * types.length)], expiresAt: gameClock + 9000 };
      }

      function collectPower(head) {
        if (!power || head.x !== power.x || head.y !== power.y) return;
        const info = POWER_TYPES[power.type];
        if (power.type === "ghost") fx.ghostUntil = gameClock + info.duration;
        else if (power.type === "x2") fx.x2Until = gameClock + info.duration;
        else fx.shield = true;
        burst(power.x, power.y, info.color, 22);
        popup(power.x, power.y, info.label, info.color);
        [660, 880, 1100].forEach((f, i) => tone(f, .12, "sine", .06, 0, i * .07));
        buzz([20, 30, 20]);
        announcer.textContent = `${info.label}!`;
        power = null;
      }

      function absorbHit(head, body, hitObstacle) {
        const crash = head.x < 0 || head.x >= columns || head.y < 0 || head.y >= rows ||
          hitObstacle || body.some((s) => s.x === head.x && s.y === head.y);
        if (!crash) return false;
        if (fx.shield) {
          fx.shield = false;
          fx.graceUntil = gameClock + 1200;
          burst(snake[0].x, snake[0].y, "#6ad7ff", 26);
          shake(8, 220);
          tone(240, .3, "square", .05, -120);
          buzz(40);
          announcer.textContent = "Shield absorbed a hit.";
          return true;
        }
        return gameClock < fx.graceUntil;
      }

      function onCrash() {
        if (activeMode === "timed" && timeRemaining <= 0) {
          tone(520, .25, "sine", .06, -200);
          return;
        }
        tone(320, .45, "sawtooth", .07, -240);
        tone(160, .5, "square", .04, -80, .08);
        burst(snake[0].x, snake[0].y, "#6affc5", 30);
        shake(14, 380);
        buzz([70, 40, 110]);
      }

      function stepFx(dt) {
        if (shakeTime > 0) shakeTime = Math.max(0, shakeTime - dt);
        particles = particles.filter((p) => (p.life -= dt) > 0);
        particles.forEach((p) => {
          p.x += p.vx * dt / 16;
          p.y += p.vy * dt / 16;
          p.vy += .04 * dt / 16;
        });
        popups = popups.filter((p) => (p.life -= dt) > 0);
        popups.forEach((p) => { p.y -= .03 * dt; });
        if (power && gameClock >= power.expiresAt) power = null;
      }

      function drawFx(ts) {
        if (partySession) return;
        if (power) {
          const info = POWER_TYPES[power.type];
          const left = power.expiresAt - gameClock;
          if (left > 2000 || Math.floor(ts / 120) % 2) {
            const cx = (power.x + .5) * cell;
            const cy = (power.y + .5) * cell;
            const pulse = 1 + Math.sin(ts / 160) * .12;
            ctx.save();
            ctx.shadowColor = info.color;
            ctx.shadowBlur = 18;
            ctx.strokeStyle = info.color;
            ctx.lineWidth = 2;
            ctx.fillStyle = "rgba(8, 13, 18, .85)";
            ctx.beginPath();
            ctx.arc(cx, cy, cell * .4 * pulse, 0, Math.PI * 2);
            ctx.fill();
            ctx.stroke();
            ctx.shadowBlur = 0;
            ctx.font = `${Math.round(cell * .5)}px sans-serif`;
            ctx.textAlign = "center";
            ctx.textBaseline = "middle";
            ctx.fillText(info.emoji, cx, cy + 1);
            ctx.restore();
          }
        }
        if (snake) {
          if (ghostActive()) {
            ctx.save();
            ctx.globalAlpha = .5;
            ctx.fillStyle = "#b78cff";
            snake.forEach((s) => {
              roundedRect(ctx, s.x * cell + 3, s.y * cell + 3, cell - 6, cell - 6, 7);
              ctx.fill();
            });
            ctx.restore();
          }
          if (fx.shield || gameClock < fx.graceUntil) {
            const h = snake[0];
            ctx.save();
            ctx.strokeStyle = "#6ad7ff";
            ctx.shadowColor = "#6ad7ff";
            ctx.shadowBlur = 14;
            ctx.lineWidth = 2;
            ctx.globalAlpha = fx.shield ? 1 : .5 + Math.sin(ts / 60) * .4;
            ctx.beginPath();
            ctx.arc((h.x + .5) * cell, (h.y + .5) * cell, cell * .72, 0, Math.PI * 2);
            ctx.stroke();
            ctx.restore();
          }
        }
        ctx.save();
        particles.forEach((p) => {
          ctx.globalAlpha = Math.max(0, p.life / p.max);
          ctx.fillStyle = p.color;
          ctx.fillRect(p.x - p.size / 2, p.y - p.size / 2, p.size, p.size);
        });
        ctx.font = "bold 14px sans-serif";
        ctx.textAlign = "center";
        popups.forEach((p) => {
          ctx.globalAlpha = Math.max(0, p.life / 900);
          ctx.fillStyle = p.color;
          ctx.fillText(p.text, p.x, p.y);
        });
        ctx.restore();
      }

      function drawHud() {
        if (partySession || (state !== "playing" && state !== "paused")) return;
        const chips = [];
        if (fx.combo > 1 && gameClock - fx.lastEatAt <= COMBO_WINDOW) chips.push({ t: `🔥 Combo ×${fx.combo}`, c: "#6affc5" });
        if (ghostActive()) chips.push({ t: `👻 ${((fx.ghostUntil - gameClock) / 1000).toFixed(1)}s`, c: "#b78cff" });
        if (gameClock < fx.x2Until) chips.push({ t: `✨ 2× ${((fx.x2Until - gameClock) / 1000).toFixed(1)}s`, c: "#ffd166" });
        if (fx.shield) chips.push({ t: "🛡️ Shield", c: "#6ad7ff" });
        if (!chips.length) return;
        ctx.save();
        ctx.font = "bold 12px sans-serif";
        ctx.textBaseline = "middle";
        ctx.textAlign = "left";
        let x = 10;
        chips.forEach((chip) => {
          const w = ctx.measureText(chip.t).width + 16;
          ctx.fillStyle = "rgba(8, 13, 18, .78)";
          roundedRect(ctx, x, 10, w, 24, 12);
          ctx.fill();
          ctx.strokeStyle = chip.c;
          ctx.lineWidth = 1;
          ctx.stroke();
          ctx.fillStyle = chip.c;
          ctx.fillText(chip.t, x + 8, 22);
          x += w + 6;
        });
        ctx.restore();
      }

      function updateMuteButton() {
        muteButton.textContent = muted ? "🔇" : "🔊";
        muteButton.setAttribute("aria-label", muted ? "Unmute sound" : "Mute sound");
        muteButton.setAttribute("aria-pressed", String(muted));
      }
      muteButton.addEventListener("click", () => {
        muted = !muted;
        localStorage.setItem("neon-snake-muted", muted ? "1" : "0");
        updateMuteButton();
        if (!muted) tone(660, .08, "triangle");
        muteButton.blur();
      });
      updateMuteButton();
      /* ===== end Juice + power-ups ===== */

      function randomFood() {"""

DRAW = r"""function draw(timestamp = 0) {
        const dt = timestamp && lastFxTs ? Math.min(50, timestamp - lastFxTs) : 0;
        if (timestamp) lastFxTs = timestamp;
        stepFx(dt);
        ctx.setTransform(1, 0, 0, 1, 0, 0);
        ctx.clearRect(0, 0, canvas.width, canvas.height);
        ctx.save();
        if (shakeTime > 0 && !reduceMotion) {
          const m = shakePower * (shakeTime / shakeTotal);
          ctx.translate((Math.random() - .5) * m, (Math.random() - .5) * m);
        }
        drawBoard(timestamp);
        drawFx(timestamp);
        ctx.restore();
        drawHud();
      }

      function drawBoard(timestamp = 0) {"""

# ---------------------------------------------------------------- EDITS
edits = [
    ("</style>", CSS),
    (OLD_PAUSE, NEW_PAUSE),
    ("function randomFood() {", FX),
    ('obstacles = activeMode === "obstacles" ? generateObstacles(startY) : [];',
     'obstacles = activeMode === "obstacles" ? generateObstacles(startY) : [];\n        resetFx();'),
    ("function draw(timestamp = 0) {", DRAW),
    ("const body = eating ? snake : snake.slice(0, -1);",
     "const body = ghostActive() ? [] : (eating ? snake : snake.slice(0, -1));"),
    ("const hitObstacle = obstacles.some((obstacle) => obstacle.x === head.x && obstacle.y === head.y);",
     "const hitObstacle = !ghostActive() && obstacles.some((obstacle) => obstacle.x === head.x && obstacle.y === head.y);\n"
     "        if (absorbHit(head, body, hitObstacle)) return;"),
    ("score += 10;", "score += scoreEaten();"),
    ("speedEl.textContent = `${(initialInterval / interval).toFixed(1)}×`;",
     "speedEl.textContent = `${(initialInterval / interval).toFixed(1)}×`;\n          maybeSpawnPower();"),
    ("snake.unshift(head);", "snake.unshift(head);\n        collectPower(head);"),
    ("function endGame() {", "function endGame() {\n        onCrash();"),
    ('} else if (!partySession && state === "playing") {',
     '} else if (!partySession && state === "playing") {\n          gameClock += Math.min(frameDelta, 100);'),
    ("canvas.focus({ preventScroll: true });",
     'canvas.focus({ preventScroll: true });\n        tone(520, .08, "triangle");\n        tone(780, .1, "triangle", .06, 0, .08);'),
]

# Validate every anchor BEFORE changing anything.
for old, _ in edits:
    count = src.count(old)
    if count != 1:
        sys.exit(
            f"Anchor matched {count} times (expected 1), so nothing was changed.\n"
            f"Anchor: {old[:90]!r}\n"
            "Your index.html differs from the version I patched. Send me the current file."
        )

for old, new in edits:
    src = src.replace(old, new, 1)

backup = path.with_name(path.stem + ".backup.html")
shutil.copy(path, backup)
out = src.replace("\n", "\r\n") if crlf else src
path.write_text(out, encoding="utf-8", newline="")
print(f"Done! Patched {path} (backup saved as {backup.name}).")
