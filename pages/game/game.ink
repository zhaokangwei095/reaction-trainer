<script def>
{
  "navigationBarTitleText": "Reaction Trainer"
}
</script>

<script setup>
import wx from 'wx';

const W = 480;
const H = 352;
const CY = H / 2;
const PERFECT = 40;
const GOOD = 80;
const MAX_LIVES = 3;

const GREEN = '#40ff5e';
const G72 = 'rgba(64,255,94,0.72)';
const G48 = 'rgba(64,255,94,0.48)';
const G24 = 'rgba(64,255,94,0.24)';
const G12 = 'rgba(64,255,94,0.12)';

function strokeLine(ctx, x1, y1, x2, y2) {
  ctx.beginPath();
  ctx.moveTo(x1, y1);
  ctx.lineTo(x2, y2);
  ctx.stroke();
}

function comboMultiplier(combo) {
  return Math.min(5, 1 + Math.floor(combo / 5));
}

export default {
  data: {
    phase: 'idle',
    showHud: false,
    countdown: 3,
    score: 0,
    combo: 0,
    lives: 3,
    level: 1,
    scoreText: '00000',
    livesDots: '●●●',
    bestScore: 0,
    maxCombo: 0
  },

  onLoad() {
    this._ctx = null;
    this._target = null;
    this._effects = [];
    this._score = 0;
    this._combo = 0;
    this._maxCombo = 0;
    this._lives = MAX_LIVES;
    this._level = 1;
    this._elapsed = 0;
    this._paused = false;
    this._running = false;
    this._rafId = 0;
    this._lastTs = 0;
    this._spawnCooldown = 0;
    this._countdownTimer = 0;
    this._best = 0;
  },

  onReady() {
    this._ctx = wx.createCanvasContext('gameCanvas');
    this.render(0);
  },

  onShow() {
    if (this.data.phase === 'playing' && this._paused) {
      this._paused = false;
      this.startLoop();
    }
  },

  onHide() {
    this._paused = true;
    this.stopLoop();
  },

  onUnload() {
    this.stopLoop();
    if (this._countdownTimer) {
      clearTimeout(this._countdownTimer);
      this._countdownTimer = 0;
    }
  },

  onKeyDown(event) {
    const code = event && event.code;
    if (code === 'Enter') {
      if (this.data.phase === 'idle' || this.data.phase === 'over') {
        this.startGame();
      }
      return;
    }
    if (this.data.phase === 'playing') {
      if (code === 'ArrowUp') {
        this.handleHit('up');
      } else if (code === 'ArrowDown') {
        this.handleHit('down');
      }
    }
  },

  onKeyUp(event) {
    const code = event && event.code;
    const handled = code === 'Enter' || code === 'ArrowUp' || code === 'ArrowDown';
    if (handled && event && typeof event.preventDefault === 'function') {
      event.preventDefault();
    }
  },

  startGame() {
    this._score = 0;
    this._combo = 0;
    this._maxCombo = 0;
    this._lives = MAX_LIVES;
    this._level = 1;
    this._elapsed = 0;
    this._target = null;
    this._effects = [];
    this._spawnCooldown = 0.6;
    this._paused = false;
    this.setData({
      phase: 'countdown',
      countdown: 3,
      showHud: true,
      score: 0,
      combo: 0,
      lives: this._lives,
      level: 1,
      scoreText: '00000',
      livesDots: this.buildDots(this._lives),
      maxCombo: 0
    });
    this.render(0);
    this.runCountdown(3);
  },

  runCountdown(n) {
    this.setData({ countdown: n });
    if (n <= 0) {
      this.beginPlay();
      return;
    }
    this._countdownTimer = setTimeout(() => {
      this.runCountdown(n - 1);
    }, 700);
  },

  beginPlay() {
    this.setData({ phase: 'playing' });
    this._elapsed = 0;
    this._lastTs = 0;
    this._spawnCooldown = 0.6;
    this.startLoop();
  },

  endGame() {
    this.stopLoop();
    this._target = null;
    this.render(0);
    if (this._score > this._best) {
      this._best = this._score;
    }
    this.setData({
      phase: 'over',
      showHud: false,
      score: this._score,
      scoreText: this.padScore(this._score),
      bestScore: this._best,
      maxCombo: this._maxCombo
    });
  },

  startLoop() {
    if (this._running) {
      return;
    }
    this._running = true;
    this._lastTs = 0;
    const loop = (ts) => {
      if (!this._running) {
        return;
      }
      if (!this._lastTs) {
        this._lastTs = ts;
      }
      let dt = (ts - this._lastTs) / 1000;
      this._lastTs = ts;
      if (dt < 0) {
        dt = 0;
      }
      if (dt > 0.1) {
        dt = 0.1;
      }
      this.update(dt, ts);
      this.render(ts);
      if (this._running) {
        this._rafId = requestAnimationFrame(loop);
      }
    };
    this._rafId = requestAnimationFrame(loop);
  },

  stopLoop() {
    this._running = false;
    if (this._rafId) {
      cancelAnimationFrame(this._rafId);
      this._rafId = 0;
    }
  },

  update(dt, ts) {
    this._elapsed += dt;
    const newLevel = 1 + Math.floor(this._elapsed / 15);
    if (newLevel !== this._level) {
      this._level = newLevel;
      this.syncHud();
    }
    if (!this._target) {
      this._spawnCooldown -= dt;
      if (this._spawnCooldown <= 0) {
        this.spawnTarget();
      }
    }
    if (this._target) {
      const t = this._target;
      t.y += t.vy * dt;
      if ((t.dir === 'down' && t.y > CY + GOOD) || (t.dir === 'up' && t.y < CY - GOOD)) {
        this.registerMiss();
      }
    }
    const alive = [];
    for (let i = 0; i < this._effects.length; i++) {
      const p = this._effects[i];
      p.t += dt;
      if (p.type === 'ripple') {
        p.r += p.vr * dt;
      } else if (p.type === 'spark') {
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        p.vy += 220 * dt;
      } else if (p.type === 'float') {
        p.y += p.vy * dt;
      }
      if (p.t < p.dur) {
        alive.push(p);
      }
    }
    this._effects = alive;
  },

  spawnTarget() {
    const dir = Math.random() < 0.5 ? 'up' : 'down';
    const speed = Math.min(560, 150 + this._level * 22 + Math.min(this._combo, 20) * 2);
    const r = 20;
    const t = dir === 'down'
      ? { x: W / 2, y: -r, vy: speed, dir: dir }
      : { x: W / 2, y: H + r, vy: -speed, dir: dir };
    this._target = t;
    this._spawnCooldown = Math.max(0.45, 1.1 - this._level * 0.06);
  },

  handleHit(key) {
    const t = this._target;
    if (!t) {
      return;
    }
    const dy = Math.abs(t.y - CY);
    if (dy > GOOD) {
      return;
    }
    if (key === t.dir) {
      if (dy <= PERFECT) {
        this._score += 100 * comboMultiplier(this._combo);
        this._combo += 1;
        if (this._combo > this._maxCombo) {
          this._maxCombo = this._combo;
        }
        this.emitFeedback(t.x, t.y, 'PERFECT');
        this.speak('好', 'immediate');
      } else {
        this._score += 100;
        this._combo = 0;
        this.emitFeedback(t.x, t.y, 'GOOD');
        this.speak('过', 'immediate');
      }
      this._target = null;
      this._spawnCooldown = Math.max(0.4, 0.9 - this._level * 0.05);
      this.syncHud();
    } else {
      this.emitFeedback(t.x, t.y, 'WRONG');
      this.speak('错', 'immediate');
      this._combo = 0;
      this._target = null;
      this.loseLife();
    }
  },

  registerMiss() {
    const t = this._target;
    if (!t) {
      return;
    }
    const y = t.dir === 'down' ? CY + GOOD : CY - GOOD;
    this.emitFeedback(t.x, y, 'MISS');
    this._target = null;
    this._combo = 0;
    this._spawnCooldown = 0.5;
    this.speak('错', 'immediate');
    this.loseLife();
  },

  loseLife() {
    this._lives -= 1;
    if (this._lives < 0) {
      this._lives = 0;
    }
    this.syncHud();
    if (this._lives <= 0) {
      this.endGame();
    }
  },

  emitFeedback(x, y, text) {
    this._effects.push({ type: 'ripple', x: x, y: y, r: 8, vr: 130, t: 0, dur: 0.45 });
    this._effects.push({ type: 'float', x: x, y: y - 14, vy: -34, t: 0, dur: 0.6, text: text });
    for (let i = 0; i < 7; i++) {
      const ang = Math.random() * Math.PI * 2;
      const sp = 60 + Math.random() * 120;
      this._effects.push({
        type: 'spark',
        x: x,
        y: y,
        vx: Math.cos(ang) * sp,
        vy: Math.sin(ang) * sp - 40,
        t: 0,
        dur: 0.4
      });
    }
  },

  speak(text, mode) {
    try {
      if (typeof speechSynthesis !== 'undefined' && typeof SpeechSynthesisUtterance !== 'undefined') {
        const u = new SpeechSynthesisUtterance(text);
        try {
          u.voice = 'female-tianmei';
        } catch (e) {
          // ignore voice assignment failure
        }
        speechSynthesis.speak(u, mode || 'immediate');
      }
    } catch (e) {
      // ignore speech failures; the game must keep working silently
    }
  },

  padScore(n) {
    let s = '' + n;
    while (s.length < 5) {
      s = '0' + s;
    }
    return s;
  },

  buildDots(lives) {
    let s = '';
    for (let i = 0; i < MAX_LIVES; i++) {
      s += i < lives ? '●' : '○';
    }
    return s;
  },

  syncHud() {
    this.setData({
      score: this._score,
      combo: this._combo,
      lives: this._lives,
      level: this._level,
      scoreText: this.padScore(this._score),
      livesDots: this.buildDots(this._lives)
    });
  },

  render(ts) {
    const ctx = this._ctx;
    if (!ctx) {
      return;
    }
    ctx.clearRect(0, 0, W, H);
    this.drawZone(ctx);
    if (this._target) {
      this.drawTarget(ctx, this._target);
    }
    this.drawEffects(ctx);
    ctx.flush();
  },

  drawZone(ctx) {
    ctx.lineWidth = 1;
    ctx.strokeStyle = G24;
    strokeLine(ctx, 40, CY - GOOD, W - 40, CY - GOOD);
    strokeLine(ctx, 40, CY + GOOD, W - 40, CY + GOOD);
    ctx.strokeStyle = G48;
    strokeLine(ctx, 60, CY - PERFECT, W - 60, CY - PERFECT);
    strokeLine(ctx, 60, CY + PERFECT, W - 60, CY + PERFECT);
    ctx.strokeStyle = G72;
    strokeLine(ctx, 20, CY, W - 20, CY);
    ctx.strokeStyle = G24;
    strokeLine(ctx, 20, CY - GOOD, 20, CY + GOOD);
    strokeLine(ctx, W - 20, CY - GOOD, W - 20, CY + GOOD);
  },

  drawTarget(ctx, t) {
    const r = 20;
    ctx.fillStyle = G12;
    ctx.beginPath();
    ctx.arc(t.x, t.y, r, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = GREEN;
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.arc(t.x, t.y, r, 0, Math.PI * 2);
    ctx.stroke();
    ctx.fillStyle = GREEN;
    ctx.beginPath();
    if (t.dir === 'up') {
      ctx.moveTo(t.x, t.y - 10);
      ctx.lineTo(t.x - 8, t.y + 6);
      ctx.lineTo(t.x + 8, t.y + 6);
    } else {
      ctx.moveTo(t.x, t.y + 10);
      ctx.lineTo(t.x - 8, t.y - 6);
      ctx.lineTo(t.x + 8, t.y - 6);
    }
    ctx.closePath();
    ctx.fill();
  },

  drawEffects(ctx) {
    for (let i = 0; i < this._effects.length; i++) {
      const p = this._effects[i];
      const k = 1 - p.t / p.dur;
      if (p.type === 'ripple') {
        ctx.strokeStyle = 'rgba(64,255,94,' + (0.7 * k).toFixed(3) + ')';
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(p.x, p.y, p.r, 0, Math.PI * 2);
        ctx.stroke();
      } else if (p.type === 'spark') {
        ctx.fillStyle = 'rgba(64,255,94,' + (0.9 * k).toFixed(3) + ')';
        ctx.fillRect(p.x - 1.5, p.y - 1.5, 3, 3);
      } else if (p.type === 'float') {
        ctx.fillStyle = 'rgba(64,255,94,' + (0.95 * k).toFixed(3) + ')';
        ctx.font = '500 13px monospace';
        ctx.textAlign = 'center';
        ctx.textBaseline = 'middle';
        ctx.fillText(p.text, p.x, p.y);
      }
    }
  }
};
</script>

<page>
  <view class="stage">
    <canvas id="gameCanvas" width="480" height="352" class="game-canvas"></canvas>

    <view class="hud" ink:if="{{showHud}}">
      <view class="hud-top">
        <text class="hud-score">SCORE {{scoreText}}</text>
        <text class="hud-level">LV {{level}}</text>
      </view>
      <view class="hud-combo" ink:if="{{combo > 1}}">
        <text class="hud-combo-text">{{combo}} COMBO</text>
      </view>
      <view class="hud-lives">
        <text class="hud-label">LIVES</text>
        <text class="hud-dots">{{livesDots}}</text>
      </view>
    </view>

    <view class="overlay" ink:if="{{phase === 'idle'}}">
      <text class="ov-title">REACTION TRAINER</text>
      <text class="ov-sub">反应训练 · 视觉反应测试</text>
      <text class="rule">靶标从上下边缘飞向中央击打区，进入击打区时按下对应方向键。</text>
      <text class="rule">▲ 向上靶标 → 上方向键</text>
      <text class="rule">▼ 向下靶标 → 下方向键</text>
      <text class="prompt">按 ENTER 开始</text>
    </view>

    <view class="overlay" ink:if="{{phase === 'countdown'}}">
      <text class="ov-sub">准备</text>
      <text class="countdown-num">{{countdown}}</text>
    </view>

    <view class="overlay" ink:if="{{phase === 'over'}}">
      <text class="ov-title">GAME OVER</text>
      <text class="result-score">{{scoreText}}</text>
      <text class="result-line">最高连击 {{maxCombo}}</text>
      <text class="result-line">最高分 {{bestScore}}</text>
      <text class="prompt">按 ENTER 重新开始</text>
    </view>
  </view>
</page>

<style>
.stage {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  background-color: #000000;
  overflow: hidden;
}
.game-canvas {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
}
.hud {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
}
.hud-top {
  position: absolute;
  top: 12px;
  left: 16px;
  right: 16px;
  display: flex;
  justify-content: space-between;
  align-items: center;
}
.hud-score {
  font-family: monospace;
  font-size: 13px;
  font-weight: 500;
  color: #40ff5e;
}
.hud-level {
  font-family: monospace;
  font-size: 11px;
  color: rgba(64,255,94,0.48);
}
.hud-combo {
  position: absolute;
  top: 38px;
  left: 0;
  width: 100%;
  display: flex;
  justify-content: center;
}
.hud-combo-text {
  font-family: monospace;
  font-size: 13px;
  font-weight: 500;
  color: #40ff5e;
}
.hud-lives {
  position: absolute;
  bottom: 12px;
  left: 16px;
  display: flex;
  align-items: center;
  gap: 8px;
}
.hud-label {
  font-family: sans-serif;
  font-size: 11px;
  font-weight: 500;
  color: rgba(64,255,94,0.48);
}
.hud-dots {
  font-family: sans-serif;
  font-size: 14px;
  color: #40ff5e;
}
.overlay {
  position: absolute;
  top: 0;
  left: 0;
  width: 100%;
  height: 100%;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  padding: 0 24px;
  box-sizing: border-box;
}
.ov-title {
  font-family: sans-serif;
  font-size: 22px;
  font-weight: 500;
  color: #40ff5e;
  text-align: center;
}
.ov-sub {
  font-family: sans-serif;
  font-size: 12px;
  color: rgba(64,255,94,0.48);
  margin-top: 8px;
  text-align: center;
}
.rule {
  font-family: sans-serif;
  font-size: 14px;
  line-height: 1.5;
  color: rgba(64,255,94,0.72);
  margin-top: 12px;
  text-align: center;
}
.prompt {
  font-family: sans-serif;
  font-size: 11px;
  font-weight: 500;
  color: #40ff5e;
  margin-top: 22px;
  text-align: center;
}
.countdown-num {
  font-family: monospace;
  font-size: 64px;
  font-weight: 500;
  color: #40ff5e;
  margin-top: 8px;
}
.result-score {
  font-family: monospace;
  font-size: 44px;
  font-weight: 500;
  color: #40ff5e;
  margin-top: 6px;
}
.result-line {
  font-family: sans-serif;
  font-size: 12px;
  color: rgba(64,255,94,0.72);
  margin-top: 8px;
  text-align: center;
}
</style>
