<script def>
{
  "navigationBarTitleText": "STAR RAID"
}
</script>

<script setup>
import wx from 'wx';

const W = 480;
const H = 352;
const PX = 62;
const Y_MIN = 34;
const Y_MAX = H - 34;
const STEP = 44;

const GREEN = '#40ff5e';
const GREEN_DIM = 'rgba(64,255,94,0.72)';
const GREEN_MID = 'rgba(64,255,94,0.48)';
const GREEN_LOW = 'rgba(64,255,94,0.24)';
const GREEN_FAINT = 'rgba(64,255,94,0.12)';

function clamp(v, a, b) { return v < a ? a : (v > b ? b : v); }
function rand(a, b) { return a + Math.random() * (b - a); }
function pad(n, len) { let s = '' + n; while (s.length < len) s = '0' + s; return s; }

function rgba(a) { return 'rgba(64,255,94,' + a + ')'; }

export default {
  data: {
    phase: 'idle',
    showHud: false,
    countdown: 3,
    score: 0,
    wave: 1,
    lives: 3,
    bombs: 2,
    weapon: 1,
    scoreText: '000000',
    waveText: '01',
    bestText: '000000',
    livesDots: '●●●',
    bombsDots: '◉◉',
    finalScore: '000000',
    finalWave: 1
  },

  onLoad() {
    this._ctx = null;
    this._phase = 'idle';
    this._running = false;
    this._rafId = 0;
    this._lastTs = 0;
    this._paused = false;
    this._countdownTimer = 0;
    this._initStars();
    this._resetState();
  },

  onReady() {
    this._ctx = wx.createCanvasContext('gameCanvas');
    this.render(0);
  },

  onShow() {
    if (this._phase === 'playing' && this._paused) {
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
    if (this._countdownTimer) { clearTimeout(this._countdownTimer); this._countdownTimer = 0; }
  },

  onKeyDown(event) {
    const code = event && event.code;
    if (code === 'Enter') {
      if (this._phase === 'idle' || this._phase === 'over') {
        this.startGame();
      } else if (this._phase === 'playing') {
        this.useBomb();
      }
      return;
    }
    if (this._phase === 'playing') {
      if (code === 'ArrowUp') { this._targetY = clamp(this._targetY - STEP, Y_MIN, Y_MAX); }
      else if (code === 'ArrowDown') { this._targetY = clamp(this._targetY + STEP, Y_MIN, Y_MAX); }
    }
  },

  onKeyUp(event) {
    const code = event && event.code;
    if ((code === 'Enter' || code === 'ArrowUp' || code === 'ArrowDown') && event && typeof event.preventDefault === 'function') {
      event.preventDefault();
    }
  },

  // ---------------- lifecycle ----------------
  _resetState() {
    this._score = 0;
    this._wave = 1;
    this._elapsed = 0;
    this._lives = 3;
    this._bombs = 2;
    this._weapon = 1;
    this._best = this._best || 0;
    this._playerY = H / 2;
    this._targetY = H / 2;
    this._invuln = 0;
    this._fireCd = 0;
    this._spawnCd = 0.8;
    this._bossPending = false;
    this._boss = null;
    this._bullets = [];
    this._ebullets = [];
    this._enemies = [];
    this._powerups = [];
    this._particles = [];
    this._rings = [];
    this._shake = 0;
  },

  _initStars() {
    this._stars = [];
    for (let i = 0; i < 46; i++) {
      this._stars.push({
        x: Math.random() * W,
        y: Math.random() * H,
        z: Math.random(),
        sp: rand(18, 70)
      });
    }
  },

  startGame() {
    this._resetState();
    this._phase = 'countdown';
    this.setData({
      phase: 'countdown',
      showHud: true,
      countdown: 3,
      score: 0,
      wave: 1,
      lives: this._lives,
      bombs: this._bombs,
      weapon: this._weapon,
      scoreText: '000000',
      waveText: '01',
      livesDots: this.buildDots(this._lives, 3),
      bombsDots: this.buildBombs(this._bombs)
    });
    this.render(0);
    this.runCountdown(3);
  },

  runCountdown(n) {
    this.setData({ countdown: n });
    if (n <= 0) { this.beginPlay(); return; }
    this._countdownTimer = setTimeout(() => this.runCountdown(n - 1), 650);
  },

  beginPlay() {
    this._phase = 'playing';
    this.setData({ phase: 'playing' });
    this._elapsed = 0;
    this._lastTs = 0;
    this._spawnCd = 0.7;
    this.startLoop();
  },

  endGame() {
    this.stopLoop();
    this._phase = 'over';
    if (this._score > this._best) { this._best = this._score; }
    this.render(0);
    this.setData({
      phase: 'over',
      showHud: false,
      finalScore: pad(this._score, 6),
      finalWave: this._wave,
      bestText: pad(this._best, 6)
    });
  },

  // ---------------- loop ----------------
  startLoop() {
    if (this._running) { return; }
    this._running = true;
    this._lastTs = 0;
    const loop = (ts) => {
      if (!this._running) { return; }
      if (!this._lastTs) { this._lastTs = ts; }
      let dt = (ts - this._lastTs) / 1000;
      this._lastTs = ts;
      if (!(dt > 0)) { dt = 0; }
      if (dt > 0.05) { dt = 0.05; }
      this.update(dt);
      this.render(ts);
      if (this._running) { this._rafId = requestAnimationFrame(loop); }
    };
    this._rafId = requestAnimationFrame(loop);
  },

  stopLoop() {
    this._running = false;
    if (this._rafId) { cancelAnimationFrame(this._rafId); this._rafId = 0; }
  },

  // ---------------- update ----------------
  update(dt) {
    this._elapsed += dt;
    const newWave = 1 + Math.floor(this._elapsed / 18);
    if (newWave !== this._wave) {
      this._wave = newWave;
      this.setData({ wave: this._wave, waveText: pad(this._wave, 2) });
    }

    // stars scroll
    for (let i = 0; i < this._stars.length; i++) {
      const s = this._stars[i];
      s.x -= s.sp * dt * (0.4 + s.z);
      if (s.x < 0) { s.x += W; s.y = Math.random() * H; }
    }

    // player easing
    const k = clamp(dt * 16, 0, 1);
    this._playerY += (this._targetY - this._playerY) * k;
    if (this._invuln > 0) { this._invuln -= dt; }

    // auto fire
    this._fireCd -= dt;
    if (this._fireCd <= 0) {
      this._fireCd = Math.max(0.08, 0.17 - this._weapon * 0.012);
      this.fire();
    }

    // spawn enemies
    this._spawnCd -= dt;
    if (this._spawnCd <= 0 && !this._boss) {
      this._spawnCd = Math.max(0.42, 1.1 - this._wave * 0.07);
      this.spawnEnemy();
    }

    this.updateBullets(dt);
    this.updateEnemies(dt);
    this.updateEnemyBullets(dt);
    this.updatePowerups(dt);
    this.updateEffects(dt);

    if (this._shake > 0) { this._shake = Math.max(0, this._shake - dt * 60); }
  },

  fire() {
    const w = this._weapon;
    const y = this._playerY;
    const x = PX + 20;
    if (w <= 1) {
      this._bullets.push({ x: x, y: y, r: 5 });
    } else if (w === 2) {
      this._bullets.push({ x: x, y: y - 7, r: 5 });
      this._bullets.push({ x: x, y: y + 7, r: 5 });
    } else if (w === 3) {
      this._bullets.push({ x: x, y: y - 10, r: 5 });
      this._bullets.push({ x: x, y: y, r: 5 });
      this._bullets.push({ x: x, y: y + 10, r: 5 });
    } else {
      this._bullets.push({ x: x, y: y - 12, r: 5 });
      this._bullets.push({ x: x, y: y - 4, r: 5 });
      this._bullets.push({ x: x, y: y + 4, r: 5 });
      this._bullets.push({ x: x, y: y + 12, r: 5 });
    }
  },

  spawnEnemy() {
    const wave = this._wave;
    // boss every 5 waves
    if (wave % 5 === 0 && !this._boss && this._enemies.length === 0 && Math.random() < 0.5) {
      this.spawnBoss();
      return;
    }
    const r = Math.random();
    let type = 'grunt';
    if (wave >= 2 && r > 0.55 && r <= 0.8) { type = 'zig'; }
    else if (wave >= 2 && r > 0.8) { type = 'shooter'; }
    else if (wave >= 4 && r > 0.72 && r <= 0.8) { type = 'heavy'; }
    const y = rand(Y_MIN, Y_MAX);
    const baseSpeed = Math.min(250, 92 + wave * 12);
    let e;
    if (type === 'grunt') {
      e = { type: type, x: W + 24, y: y, r: 14, hp: 1, vy: 0, sp: baseSpeed, pts: 10, shootCd: 0 };
    } else if (type === 'zig') {
      e = { type: type, x: W + 24, y: y, r: 13, hp: 1, vy: 0, sp: baseSpeed * 0.95, pts: 15, shootCd: 0, amp: rand(24, 46), phase: Math.random() * 6.28, baseY: y };
    } else if (type === 'shooter') {
      e = { type: type, x: W + 26, y: y, r: 15, hp: 2, vy: 0, sp: baseSpeed * 0.7, pts: 20, shootCd: rand(0.8, 1.6) };
    } else {
      e = { type: 'heavy', x: W + 30, y: y, r: 22, hp: 4, vy: 0, sp: baseSpeed * 0.5, pts: 50, shootCd: rand(1.0, 1.8) };
    }
    this._enemies.push(e);
  },

  spawnBoss() {
    const wave = this._wave;
    this._boss = {
      x: W + 60, y: H / 2, r: 34, hp: 24 + wave * 8, maxhp: 24 + wave * 8,
      phase: 1, t: 0, shootCd: 1.2, entering: true, baseY: H / 2, pts: 300 + wave * 40
    };
  },

  updateBullets(dt) {
    const out = [];
    for (let i = 0; i < this._bullets.length; i++) {
      const b = this._bullets[i];
      b.x += 560 * dt;
      if (b.x > W + 12) { continue; }
      out.push(b);
    }
    this._bullets = out;
    // collisions with enemies
    for (let bi = this._bullets.length - 1; bi >= 0; bi--) {
      const b = this._bullets[bi];
      let hit = false;
      for (let ei = 0; ei < this._enemies.length; ei++) {
        const e = this._enemies[ei];
        if (Math.abs(b.x - e.x) < e.r + 4 && Math.abs(b.y - e.y) < e.r + 3) {
          e.hp -= 1;
          e.flash = 0.08;
          hit = true;
          if (e.hp <= 0) {
            this.addScore(e.pts);
            this.explode(e.x, e.y, e.r);
            this.maybeDrop(e.x, e.y);
            this._enemies.splice(ei, 1);
          }
          break;
        }
      }
      if (!hit && this._boss) {
        const bs = this._boss;
        if (Math.abs(b.x - bs.x) < bs.r + 4 && Math.abs(b.y - bs.y) < bs.r + 3) {
          bs.hp -= 1;
          bs.flash = 0.08;
          hit = true;
          if (bs.hp <= 0) {
            this.addScore(bs.pts);
            this.explode(bs.x, bs.y, 46);
            this._rings.push({ x: bs.x, y: bs.y, r: 10, vr: 260, life: 0.7, max: 0.7 });
            this._boss = null;
            this.setData({ waveText: pad(this._wave, 2) });
          }
        }
      }
      if (hit) { this._bullets.splice(bi, 1); }
    }
  },

  updateEnemies(dt) {
    const py = this._playerY;
    for (let i = this._enemies.length - 1; i >= 0; i--) {
      const e = this._enemies[i];
      e.x -= e.sp * dt;
      if (e.type === 'zig') {
        e.phase += dt * 3;
        e.y = e.baseY + Math.sin(e.phase) * e.amp;
        e.baseY = clamp(e.baseY, Y_MIN, Y_MAX);
      }
      if (e.flash > 0) { e.flash -= dt; }
      if (e.type === 'shooter' || e.type === 'heavy') {
        e.shootCd -= dt;
        if (e.shootCd <= 0 && e.x < W - 20) {
          e.shootCd = e.type === 'heavy' ? rand(1.1, 1.8) : rand(1.4, 2.2);
          this._ebullets.push({ x: e.x - e.r, y: e.y, r: 5, sp: 210 });
        }
      }
      // collide with player
      if (this._invuln <= 0 && Math.abs(e.x - PX) < e.r + 12 && Math.abs(e.y - py) < e.r + 10) {
        this.explode(e.x, e.y, e.r);
        this._enemies.splice(i, 1);
        this.hitPlayer();
        continue;
      }
      if (e.x < -40) { this._enemies.splice(i, 1); }
    }
    // boss update
    if (this._boss) {
      const bs = this._boss;
      bs.t += dt;
      if (bs.entering) {
        bs.x -= 90 * dt;
        if (bs.x <= W - 70) { bs.x = W - 70; bs.entering = false; }
      } else {
        bs.y = bs.baseY + Math.sin(bs.t * 1.3) * 80;
        bs.y = clamp(bs.y, Y_MIN + 10, Y_MAX - 10);
        bs.shootCd -= dt;
        if (bs.shootCd <= 0) {
          bs.shootCd = 1.1;
          for (let d = -1; d <= 1; d++) {
            this._ebullets.push({ x: bs.x - bs.r, y: bs.y + d * 16, r: 5, sp: 190, vy: d * 26 });
          }
        }
        if (this._invuln <= 0 && Math.abs(bs.x - PX) < bs.r + 12 && Math.abs(bs.y - py) < bs.r + 10) {
          this.hitPlayer();
        }
      }
      if (bs.flash > 0) { bs.flash -= dt; }
    }
  },

  updateEnemyBullets(dt) {
    const py = this._playerY;
    for (let i = this._ebullets.length - 1; i >= 0; i--) {
      const b = this._ebullets[i];
      b.x -= b.sp * dt;
      if (b.vy) { b.y += b.vy * dt; }
      if (b.x < -12 || b.y < 0 || b.y > H) { this._ebullets.splice(i, 1); continue; }
      if (this._invuln <= 0 && Math.abs(b.x - PX) < 12 && Math.abs(b.y - py) < 11) {
        this._ebullets.splice(i, 1);
        this.hitPlayer();
      }
    }
  },

  updatePowerups(dt) {
    const py = this._playerY;
    for (let i = this._powerups.length - 1; i >= 0; i--) {
      const p = this._powerups[i];
      p.x -= 95 * dt;
      p.t += dt;
      if (p.x < -20) { this._powerups.splice(i, 1); continue; }
      if (Math.abs(p.x - PX) < 20 && Math.abs(p.y - py) < 18) {
        this.applyPowerup(p.type);
        this._rings.push({ x: p.x, y: p.y, r: 6, vr: 160, life: 0.4, max: 0.4 });
        this._powerups.splice(i, 1);
      }
    }
  },

  updateEffects(dt) {
    const ps = [];
    for (let i = 0; i < this._particles.length; i++) {
      const p = this._particles[i];
      p.life -= dt;
      if (p.life <= 0) { continue; }
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vx *= (1 - 1.6 * dt);
      p.vy *= (1 - 1.6 * dt);
      ps.push(p);
    }
    this._particles = ps;
    const rs = [];
    for (let i = 0; i < this._rings.length; i++) {
      const r = this._rings[i];
      r.life -= dt;
      if (r.life <= 0) { continue; }
      r.r += r.vr * dt;
      rs.push(r);
    }
    this._rings = rs;
  },

  // ---------------- gameplay helpers ----------------
  addScore(n) {
    this._score += n;
    this.setData({ score: this._score, scoreText: pad(this._score, 6) });
  },

  hitPlayer() {
    if (this._invuln > 0) { return; }
    this._lives -= 1;
    this._invuln = 1.6;
    this._shake = 10;
    this._weapon = 1;
    this.speak('错');
    this.setData({ lives: Math.max(0, this._lives), livesDots: this.buildDots(Math.max(0, this._lives), 3) });
    if (this._lives <= 0) { this.endGame(); }
  },

  useBomb() {
    if (this._bombs <= 0) { return; }
    this._bombs -= 1;
    this._shake = 8;
    this._invuln = Math.max(this._invuln, 1.0);
    this._ebullets = [];
    this._rings.push({ x: PX + 10, y: this._playerY, r: 20, vr: 700, life: 0.5, max: 0.5 });
    for (let i = this._enemies.length - 1; i >= 0; i--) {
      const e = this._enemies[i];
      this.explode(e.x, e.y, e.r);
      this.addScore(Math.floor(e.pts * 0.5));
      this._enemies.splice(i, 1);
    }
    if (this._boss) { this._boss.hp -= 8; this._boss.flash = 0.1; if (this._boss.hp <= 0) { this.explode(this._boss.x, this._boss.y, 46); this.addScore(this._boss.pts); this._boss = null; } }
    this.speak('好');
    this.setData({ bombs: this._bombs, bombsDots: this.buildBombs(this._bombs) });
  },

  applyPowerup(type) {
    if (type === 'weapon') {
      this._weapon = Math.min(4, this._weapon + 1);
      this.setData({ weapon: this._weapon });
    } else if (type === 'bomb') {
      this._bombs = Math.min(5, this._bombs + 1);
      this.setData({ bombs: this._bombs, bombsDots: this.buildBombs(this._bombs) });
    } else {
      this._lives = Math.min(5, this._lives + 1);
      this.setData({ lives: this._lives, livesDots: this.buildDots(this._lives, 3) });
    }
    this.speak('好');
  },

  maybeDrop(x, y) {
    const r = Math.random();
    if (r < 0.12) { this._powerups.push({ x: x, y: y, type: 'weapon', t: 0 }); }
    else if (r < 0.18) { this._powerups.push({ x: x, y: y, type: 'bomb', t: 0 }); }
    else if (r < 0.21) { this._powerups.push({ x: x, y: y, type: 'life', t: 0 }); }
  },

  explode(x, y, r) {
    const n = 10 + Math.floor(r / 3);
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2;
      const sp = rand(40, 220);
      this._particles.push({ x: x, y: y, vx: Math.cos(a) * sp, vy: Math.sin(a) * sp, life: rand(0.25, 0.6), max: 0.6, size: rand(1.5, 3.5) });
    }
    this._rings.push({ x: x, y: y, r: r * 0.4, vr: 220, life: 0.4, max: 0.4 });
    if (r >= 20) { this._shake = Math.max(this._shake, 6); }
  },

  buildDots(v, max) {
    let s = '';
    for (let i = 0; i < max; i++) { s += i < v ? '●' : '○'; }
    return s;
  },
  buildBombs(v) {
    let s = '';
    if (v <= 0) { return '·'; }
    for (let i = 0; i < v; i++) { s += '◉'; }
    return s;
  },

  speak(text) {
    try {
      if (typeof speechSynthesis !== 'undefined' && typeof SpeechSynthesisUtterance !== 'undefined') {
        const u = new SpeechSynthesisUtterance(text);
        try { u.voice = 'female-tianmei'; } catch (e) {}
        speechSynthesis.speak(u, 'immediate');
      }
    } catch (e) {}
  },

  // ---------------- render ----------------
  render(ts) {
    const ctx = this._ctx;
    if (!ctx) { return; }
    ctx.clearRect(0, 0, W, H);
    let ox = 0, oy = 0;
    if (this._shake > 0) { ox = rand(-this._shake, this._shake) * 0.4; oy = rand(-this._shake, this._shake) * 0.4; }
    ctx.save();
    if (ox || oy) { ctx.translate(ox, oy); }
    this.drawStars(ctx);
    this.drawPowerups(ctx);
    this.drawEnemies(ctx);
    this.drawBoss(ctx);
    this.drawBullets(ctx);
    this.drawEnemyBullets(ctx);
    this.drawShip(ctx);
    this.drawEffects(ctx);
    ctx.restore();
    ctx.flush();
  },

  drawStars(ctx) {
    for (let i = 0; i < this._stars.length; i++) {
      const s = this._stars[i];
      const a = 0.18 + s.z * 0.6;
      ctx.fillStyle = rgba(a.toFixed(2));
      const sz = 0.8 + s.z * 1.8;
      ctx.fillRect(s.x, s.y, sz, sz);
    }
  },

  drawShip(ctx) {
    const x = PX;
    const y = this._playerY;
    const blink = this._invuln > 0 && (Math.floor(this._invuln * 12) % 2 === 0);
    const flick = 0.5 + Math.random() * 0.5;
    // engine flame
    ctx.fillStyle = rgba((0.45 * flick).toFixed(2));
    ctx.beginPath();
    ctx.moveTo(x - 10, y - 6);
    ctx.lineTo(x - 26 - 10 * flick, y);
    ctx.lineTo(x - 10, y + 6);
    ctx.closePath();
    ctx.fill();
    if (blink) { return; }
    ctx.save();
    ctx.shadowColor = GREEN;
    ctx.shadowBlur = 18;
    ctx.fillStyle = GREEN;
    ctx.beginPath();
    ctx.moveTo(x + 20, y);
    ctx.lineTo(x - 12, y - 13);
    ctx.lineTo(x - 4, y);
    ctx.lineTo(x - 12, y + 13);
    ctx.closePath();
    ctx.fill();
    ctx.restore();
    // cockpit
    ctx.fillStyle = 'rgba(0,18,7,0.85)';
    ctx.beginPath();
    ctx.arc(x + 2, y, 4, 0, Math.PI * 2);
    ctx.fill();
  },

  drawBullets(ctx) {
    ctx.save();
    ctx.shadowColor = GREEN;
    ctx.shadowBlur = 12;
    ctx.fillStyle = GREEN;
    for (let i = 0; i < this._bullets.length; i++) {
      const b = this._bullets[i];
      ctx.fillRect(b.x - 7, b.y - 1.5, 14, 3);
    }
    ctx.restore();
  },

  drawEnemyBullets(ctx) {
    ctx.fillStyle = GREEN_DIM;
    for (let i = 0; i < this._ebullets.length; i++) {
      const b = this._ebullets[i];
      ctx.beginPath();
      ctx.arc(b.x, b.y, 4, 0, Math.PI * 2);
      ctx.fill();
    }
  },

  drawEnemies(ctx) {
    for (let i = 0; i < this._enemies.length; i++) {
      const e = this._enemies[i];
      const hot = e.flash > 0;
      ctx.save();
      ctx.shadowColor = GREEN;
      ctx.shadowBlur = hot ? 22 : 12;
      ctx.lineWidth = 2;
      ctx.strokeStyle = hot ? GREEN : GREEN_DIM;
      ctx.fillStyle = GREEN_FAINT;
      ctx.beginPath();
      if (e.type === 'grunt') {
        ctx.moveTo(e.x - e.r, e.y);
        ctx.lineTo(e.x, e.y - e.r);
        ctx.lineTo(e.x + e.r, e.y);
        ctx.lineTo(e.x, e.y + e.r);
        ctx.closePath();
      } else if (e.type === 'zig') {
        ctx.moveTo(e.x - e.r, e.y - e.r);
        ctx.lineTo(e.x + e.r, e.y);
        ctx.lineTo(e.x - e.r, e.y + e.r);
        ctx.closePath();
      } else if (e.type === 'shooter') {
        const rr = e.r;
        for (let s = 0; s < 6; s++) {
          const ang = Math.PI / 3 * s + Math.PI / 6;
          const px = e.x + Math.cos(ang) * rr;
          const py = e.y + Math.sin(ang) * rr;
          if (s === 0) { ctx.moveTo(px, py); } else { ctx.lineTo(px, py); }
        }
        ctx.closePath();
      } else {
        const rr = e.r;
        for (let s = 0; s < 8; s++) {
          const ang = Math.PI / 4 * s;
          const px = e.x + Math.cos(ang) * rr;
          const py = e.y + Math.sin(ang) * rr;
          if (s === 0) { ctx.moveTo(px, py); } else { ctx.lineTo(px, py); }
        }
        ctx.closePath();
      }
      ctx.fill();
      ctx.stroke();
      ctx.restore();
      // core dot for shooter/heavy
      if (e.type === 'shooter' || e.type === 'heavy') {
        ctx.fillStyle = hot ? GREEN : GREEN_MID;
        ctx.beginPath();
        ctx.arc(e.x, e.y, 3, 0, Math.PI * 2);
        ctx.fill();
      }
    }
  },

  drawBoss(ctx) {
    const bs = this._boss;
    if (!bs) { return; }
    const hot = bs.flash > 0;
    ctx.save();
    ctx.shadowColor = GREEN;
    ctx.shadowBlur = hot ? 28 : 18;
    ctx.lineWidth = 2.5;
    ctx.strokeStyle = hot ? GREEN : GREEN_DIM;
    ctx.fillStyle = GREEN_FAINT;
    ctx.beginPath();
    const rr = bs.r;
    for (let s = 0; s < 8; s++) {
      const ang = Math.PI / 4 * s + Math.PI / 8;
      const rad = (s % 2 === 0) ? rr : rr * 0.7;
      const px = bs.x + Math.cos(ang) * rad;
      const py = bs.y + Math.sin(ang) * rad;
      if (s === 0) { ctx.moveTo(px, py); } else { ctx.lineTo(px, py); }
    }
    ctx.closePath();
    ctx.fill();
    ctx.stroke();
    ctx.restore();
    // core
    ctx.fillStyle = GREEN;
    ctx.beginPath();
    ctx.arc(bs.x, bs.y, 7, 0, Math.PI * 2);
    ctx.fill();
    // hp bar
    const bw = 120;
    const bx = bs.x - bw / 2;
    const by = bs.y - rr - 16;
    ctx.strokeStyle = GREEN_LOW;
    ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx + bw, by); ctx.stroke();
    ctx.strokeStyle = GREEN;
    ctx.beginPath(); ctx.moveTo(bx, by); ctx.lineTo(bx + bw * clamp(bs.hp / bs.maxhp, 0, 1), by); ctx.stroke();
  },

  drawPowerups(ctx) {
    for (let i = 0; i < this._powerups.length; i++) {
      const p = this._powerups[i];
      const pulse = 0.5 + 0.5 * Math.sin(p.t * 8);
      ctx.save();
      ctx.strokeStyle = GREEN;
      ctx.lineWidth = 2;
      ctx.shadowColor = GREEN;
      ctx.shadowBlur = 12 + pulse * 8;
      ctx.beginPath();
      ctx.arc(p.x, p.y, 9 + pulse * 1.5, 0, Math.PI * 2);
      ctx.stroke();
      ctx.restore();
      ctx.fillStyle = GREEN;
      ctx.font = '500 10px monospace';
      ctx.textAlign = 'center';
      ctx.textBaseline = 'middle';
      const ch = p.type === 'weapon' ? 'W' : (p.type === 'bomb' ? 'B' : '+');
      ctx.fillText(ch, p.x, p.y + 0.5);
    }
  },

  drawEffects(ctx) {
    for (let i = 0; i < this._particles.length; i++) {
      const p = this._particles[i];
      const a = clamp(p.life / p.max, 0, 1);
      ctx.fillStyle = rgba(a.toFixed(2));
      ctx.fillRect(p.x, p.y, p.size, p.size);
    }
    for (let i = 0; i < this._rings.length; i++) {
      const r = this._rings[i];
      const a = clamp(r.life / r.max, 0, 1);
      ctx.strokeStyle = rgba((a * 0.8).toFixed(2));
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.arc(r.x, r.y, r.r, 0, Math.PI * 2);
      ctx.stroke();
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
        <text class="hud-wave">WAVE {{waveText}}</text>
      </view>
      <view class="hud-bottom">
        <text class="hud-label">LIVES</text>
        <text class="hud-dots">{{livesDots}}</text>
        <text class="hud-label hud-gap">BOMB</text>
        <text class="hud-dots">{{bombsDots}}</text>
        <text class="hud-wpn">WPN {{weapon}}</text>
      </view>
    </view>

    <view class="overlay" ink:if="{{phase === 'idle'}}">
      <text class="ov-title">STAR RAID</text>
      <text class="ov-sub">星际突击 · 太空射击</text>
      <text class="rule">向前 / 向后滑动 = 战机上下移动</text>
      <text class="rule">自动开火 · 对准同高度敌机 · 躲避敌弹</text>
      <text class="rule">游戏内单击 = 释放必杀，双击 = 退出</text>
      <text class="prompt">按 ENTER 开始</text>
    </view>

    <view class="overlay" ink:if="{{phase === 'countdown'}}">
      <text class="ov-sub">准备</text>
      <text class="countdown-num">{{countdown}}</text>
    </view>

    <view class="overlay" ink:if="{{phase === 'over'}}">
      <text class="ov-title">GAME OVER</text>
      <text class="result-score">{{finalScore}}</text>
      <text class="result-line">BOSS/WAVE · {{finalWave}}</text>
      <text class="result-line">BEST · {{bestText}}</text>
      <text class="prompt">按 ENTER 再来</text>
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
  top: 10px;
  left: 16px;
  right: 16px;
  display: flex;
  justify-content: space-between;
  align-items: center;
}
.hud-score {
  font-family: monospace;
  font-size: 14px;
  font-weight: 500;
  color: #40ff5e;
}
.hud-wave {
  font-family: monospace;
  font-size: 12px;
  color: rgba(64,255,94,0.72);
}
.hud-bottom {
  position: absolute;
  bottom: 10px;
  left: 16px;
  right: 16px;
  display: flex;
  align-items: center;
}
.hud-label {
  font-family: sans-serif;
  font-size: 10px;
  font-weight: 500;
  color: rgba(64,255,94,0.48);
  margin-right: 6px;
}
.hud-gap {
  margin-left: 16px;
}
.hud-dots {
  font-family: sans-serif;
  font-size: 13px;
  color: #40ff5e;
}
.hud-wpn {
  margin-left: auto;
  font-family: monospace;
  font-size: 11px;
  color: rgba(64,255,94,0.72);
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
  font-size: 26px;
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
  font-size: 13px;
  line-height: 1.5;
  color: rgba(64,255,94,0.72);
  margin-top: 10px;
  text-align: center;
}
.prompt {
  font-family: sans-serif;
  font-size: 12px;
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
  font-size: 46px;
  font-weight: 500;
  color: #40ff5e;
  margin-top: 6px;
}
.result-line {
  font-family: monospace;
  font-size: 12px;
  color: rgba(64,255,94,0.72);
  margin-top: 8px;
  text-align: center;
}
</style>
