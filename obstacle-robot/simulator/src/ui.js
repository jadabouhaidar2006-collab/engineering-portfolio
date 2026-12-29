import { RobotSim, CAR, SENSOR } from './robot-sim.js';
import { WORLDS } from './world.js';
import { HEX } from './hexes.js';

const $ = (id) => document.getElementById(id);
const arena = $('arena'), ctx = arena.getContext('2d');
const chart = $('chart'), cctx = chart.getContext('2d');
const dial = $('dial'), dctx = dial.getContext('2d');

let sim, running = true, speed = 1, addMode = false, world, history = [], lastPings = 0;

const COLORS = {
  floor: '#f6f4ef', grid: '#e6e2d8', wall: '#3b3f4a', obstacle: '#8a6d4b', leg: '#5b4630',
  car: '#1f6feb', carDark: '#174ea6', trail: 'rgba(31,111,235,.35)', beam: 'rgba(124,58,237,.18)',
  beamEdge: 'rgba(124,58,237,.65)', hit: '#7c3aed', crash: '#dc2626', slow: '#ca8a04', stop: '#dc2626',
};

function cloneWorld(w) { return { ...w, obstacles: w.obstacles.map((o) => ({ ...o })) }; }

function reset() {
  world = cloneWorld(WORLDS[$('world').value]);
  sim = new RobotSim(HEX[$('fw').value], world, 1);
  history = []; lastPings = 0;
  $('serial').textContent = '';
  fit();
}

function fit() {
  const box = arena.parentElement.getBoundingClientRect();
  const scale = Math.min(box.width / world.W, 620 / world.H);
  arena.width = world.W * scale * devicePixelRatio;
  arena.height = world.H * scale * devicePixelRatio;
  arena.style.width = `${world.W * scale}px`;
  arena.style.height = `${world.H * scale}px`;
  arena.dataset.scale = scale;
}

// ---------- drawing ----------
function drawArena() {
  const s = +arena.dataset.scale * devicePixelRatio;
  ctx.setTransform(s, 0, 0, s, 0, 0);
  ctx.fillStyle = COLORS.floor; ctx.fillRect(0, 0, world.W, world.H);
  ctx.strokeStyle = COLORS.grid; ctx.lineWidth = 0.4;
  for (let x = 0; x <= world.W; x += 20) { ctx.beginPath(); ctx.moveTo(x, 0); ctx.lineTo(x, world.H); ctx.stroke(); }
  for (let y = 0; y <= world.H; y += 20) { ctx.beginPath(); ctx.moveTo(0, y); ctx.lineTo(world.W, y); ctx.stroke(); }

  for (const ob of world.obstacles) {
    if (ob.t === 'rect') {
      const isWall = ob.w <= 6 || ob.h <= 6;
      ctx.fillStyle = isWall ? COLORS.wall : COLORS.obstacle;
      ctx.fillRect(ob.x, ob.y, ob.w, ob.h);
    } else {
      ctx.fillStyle = ob.r < 3 ? COLORS.leg : COLORS.obstacle;
      ctx.beginPath(); ctx.arc(ob.x, ob.y, ob.r, 0, 7); ctx.fill();
    }
  }

  // path driven so far
  ctx.strokeStyle = COLORS.trail; ctx.lineWidth = 1.6; ctx.lineJoin = 'round';
  ctx.beginPath();
  sim.trail.forEach(([x, y], i) => (i ? ctx.lineTo(x, y) : ctx.moveTo(x, y)));
  ctx.stroke();

  for (const e of sim.events) {
    ctx.strokeStyle = COLORS.crash; ctx.lineWidth = 1.5;
    ctx.beginPath(); ctx.moveTo(e.x - 4, e.y - 4); ctx.lineTo(e.x + 4, e.y + 4);
    ctx.moveTo(e.x + 4, e.y - 4); ctx.lineTo(e.x - 4, e.y + 4); ctx.stroke();
  }

  drawBeam();
  drawCar();
}

function drawBeam() {
  const sp = sim.sensorPose();
  const d = Math.min(sim.measure(), SENSOR.maxCm);
  const h = SENSOR.halfCone * Math.PI / 180;
  ctx.fillStyle = COLORS.beam;
  ctx.beginPath(); ctx.moveTo(sp.x, sp.y);
  ctx.arc(sp.x, sp.y, d, sp.dir - h, sp.dir + h); ctx.closePath(); ctx.fill();
  ctx.strokeStyle = COLORS.beamEdge; ctx.lineWidth = 0.6; ctx.setLineDash([3, 2]);
  ctx.beginPath(); ctx.moveTo(sp.x, sp.y); ctx.lineTo(sp.x + Math.cos(sp.dir) * d, sp.y + Math.sin(sp.dir) * d); ctx.stroke();
  ctx.setLineDash([]);
  if (d < SENSOR.maxCm) {
    ctx.fillStyle = COLORS.hit;
    ctx.beginPath(); ctx.arc(sp.x + Math.cos(sp.dir) * d, sp.y + Math.sin(sp.dir) * d, 2.2, 0, 7); ctx.fill();
  }
  // 25 cm stop and 50 cm slow-down arcs in front of the car
  const p = sim.pose;
  const fx = p.x + Math.cos(p.th) * CAR.sensorOffset, fy = p.y + Math.sin(p.th) * CAR.sensorOffset;
  for (const [r, c] of [[25, COLORS.stop], [50, COLORS.slow]]) {
    ctx.strokeStyle = c; ctx.globalAlpha = 0.45; ctx.lineWidth = 0.8; ctx.setLineDash([2, 3]);
    ctx.beginPath(); ctx.arc(fx, fy, r, p.th - 0.5, p.th + 0.5); ctx.stroke();
  }
  ctx.globalAlpha = 1; ctx.setLineDash([]);
}

function wheelColor(v) {
  if (Math.abs(v) < 2) return '#9aa3b2';
  return v > 0 ? '#16a34a' : '#ea580c';
}

function drawCar() {
  const p = sim.pose, L = CAR.length, W = CAR.width;
  ctx.save(); ctx.translate(p.x, p.y); ctx.rotate(p.th);
  // wheels: green = forward, orange = reverse, grey = stopped (left = top side in car frame)
  for (const [x, y, v] of [[L * 0.3, -W / 2 - 2, sim.vL], [-L * 0.3, -W / 2 - 2, sim.vL], [L * 0.3, W / 2 + 2, sim.vR], [-L * 0.3, W / 2 + 2, sim.vR]]) {
    ctx.fillStyle = wheelColor(v); ctx.fillRect(x - 4, y - 2, 8, 4);
  }
  ctx.fillStyle = sim.inContact ? COLORS.crash : COLORS.car;
  ctx.beginPath(); ctx.roundRect(-L / 2, -W / 2, L, W, 3); ctx.fill();
  ctx.fillStyle = COLORS.carDark; ctx.fillRect(-L / 2 + 3, -W / 2 + 3, 9, W - 6);        // battery pack
  ctx.fillStyle = '#fff'; ctx.fillRect(-1, -4, 8, 8);                                     // Uno
  // servo + sensor head
  ctx.translate(CAR.sensorOffset, 0);
  ctx.rotate(-(sim.servoAngle - 90) * Math.PI / 180);
  ctx.fillStyle = '#2563eb'; ctx.fillRect(-1.5, -5, 3, 10);
  ctx.fillStyle = '#cbd5e1'; ctx.beginPath(); ctx.arc(1.5, -2.6, 1.6, 0, 7); ctx.arc(1.5, 2.6, 1.6, 0, 7); ctx.fill();
  ctx.restore();
}

function drawDial() {
  const w = dial.width = 180 * devicePixelRatio, h = dial.height = 100 * devicePixelRatio;
  dctx.setTransform(devicePixelRatio, 0, 0, devicePixelRatio, 0, 0);
  const cx = 90, cy = 88, r = 70;
  dctx.lineWidth = 10; dctx.strokeStyle = '#e5e7eb';
  dctx.beginPath(); dctx.arc(cx, cy, r, Math.PI, 0); dctx.stroke();
  // glance sweep (65-115) highlighted
  dctx.strokeStyle = '#ddd6fe';
  const rad = (deg) => (deg * Math.PI) / 180;
  // servo angle a is drawn a degrees counter-clockwise from the right, so 160 (= looking left) is on the left
  dctx.beginPath(); dctx.arc(cx, cy, r, rad(360 - 115), rad(360 - 65)); dctx.stroke();
  dctx.fillStyle = '#6b7280'; dctx.font = '10px system-ui'; dctx.textAlign = 'center';
  for (const a of [20, 55, 90, 125, 160]) dctx.fillText(a, cx + Math.cos(rad(a)) * (r + 12), cy - Math.sin(rad(a)) * (r + 12) + 3);
  const t = rad(sim.servoAngle);
  dctx.strokeStyle = '#7c3aed'; dctx.lineWidth = 3;
  dctx.beginPath(); dctx.moveTo(cx, cy); dctx.lineTo(cx + Math.cos(t) * (r - 4), cy - Math.sin(t) * (r - 4)); dctx.stroke();
  dctx.fillStyle = '#7c3aed'; dctx.beginPath(); dctx.arc(cx, cy, 4, 0, 7); dctx.fill();
}

function drawChart() {
  const W = chart.clientWidth, H = 150;
  chart.width = W * devicePixelRatio; chart.height = H * devicePixelRatio;
  cctx.setTransform(devicePixelRatio, 0, 0, devicePixelRatio, 0, 0);
  const now = sim.stats.time, span = 15, maxCm = 160;
  const X = (t) => 34 + ((t - (now - span)) / span) * (W - 44);
  const Y = (cm) => 10 + (1 - Math.min(cm, maxCm) / maxCm) * (H - 30);
  cctx.fillStyle = '#fff'; cctx.fillRect(0, 0, W, H);
  cctx.font = '10px system-ui'; cctx.fillStyle = '#6b7280'; cctx.textAlign = 'right';
  for (const cm of [0, 25, 50, 100, 150]) {
    cctx.strokeStyle = cm === 25 ? 'rgba(220,38,38,.6)' : cm === 50 ? 'rgba(202,138,4,.6)' : '#eef0f3';
    cctx.beginPath(); cctx.moveTo(34, Y(cm)); cctx.lineTo(W - 10, Y(cm)); cctx.stroke();
    cctx.fillText(cm, 28, Y(cm) + 3);
  }
  cctx.textAlign = 'left'; cctx.fillText('seconds →', W - 64, H - 4);
  const pts = history.filter((h) => h.t > now - span);
  for (const h of pts) {
    if (h.bad) {
      cctx.strokeStyle = '#dc2626'; cctx.beginPath();
      cctx.moveTo(X(h.t), Y(maxCm) ); cctx.lineTo(X(h.t), Y(maxCm) + 6); cctx.stroke();
      continue;
    }
    cctx.fillStyle = Math.abs(h.servo - 90) < 3 ? '#1f6feb' : '#a78bfa';
    cctx.fillRect(X(h.t) - 1.2, Y(h.cm) - 1.2, 2.4, 2.4);
  }
}

// ---------- side panel ----------
function behaviour() {
  if (sim.inContact) return ['COLLISION', '#dc2626'];
  const { L, R } = sim.modes || { L: 'coast', R: 'coast' };
  if (L === 'brake' || R === 'brake') return ['BRAKE', '#dc2626'];
  if (L === 'fwd' && R === 'fwd') return sim.pins.ENA > 0.55 ? ['CRUISE', '#16a34a'] : ['SLOW (obstacle 25–50 cm)', '#ca8a04'];
  if (L === 'rev' && R === 'rev') return ['REVERSE', '#ea580c'];
  if (L === 'fwd' && R === 'rev') return ['SPIN RIGHT', '#2563eb'];
  if (L === 'rev' && R === 'fwd') return ['SPIN LEFT', '#2563eb'];
  if (Math.abs(sim.servoAngle - 90) > 3 || Math.abs(sim.servoTarget - sim.servoAngle) > 1) return ['SCANNING', '#7c3aed'];
  return ['STOPPED', '#6b7280'];
}

function updatePanel() {
  const p = sim.pins || { IN1: 0, IN2: 0, IN3: 0, IN4: 0, ENA: 0, ENB: 0 };
  for (const k of ['IN1', 'IN2', 'IN3', 'IN4']) $(k).classList.toggle('on', !!p[k]);
  for (const k of ['ENA', 'ENB']) {
    $(k + 'bar').style.width = `${(p[k] * 100).toFixed(0)}%`;
    $(k + 'val').textContent = `${(p[k] * 100).toFixed(0)}% · PWM ${Math.round(p[k] * 255)}`;
  }
  $('servoval').textContent = `${sim.servoAngle.toFixed(0)}°`;
  const ld = sim.lastDistance;
  $('dist').textContent = ld ? (ld.bad ? 'no echo' : `${ld.cm.toFixed(0)} cm`) : '–';
  $('dist').style.color = ld && ld.bad ? '#dc2626' : '';
  const [b, c] = behaviour();
  $('behaviour').textContent = b; $('behaviour').style.background = c;
  const st = sim.stats;
  $('t').textContent = `${st.time.toFixed(1)} s`;
  $('m').textContent = `${(st.distanceCm / 100).toFixed(1)} m`;
  $('col').textContent = st.collisions;
  $('col').style.color = st.collisions ? '#dc2626' : '#16a34a';
  $('scans').textContent = st.avoids;
  $('traps').textContent = st.traps;
  $('cov').textContent = `${Math.round(sim.coverage() * 100)}%`;
  $('serial').textContent = sim.serialLines.slice(-40).join('\n');
  $('serial').scrollTop = 1e9;
}

// ---------- loop ----------
function advance(seconds) {
  const slice = 0.004;
  for (let t = 0; t < seconds; t += slice) {
    sim.run(slice);
    if (sim.stats.pings !== lastPings) {
      lastPings = sim.stats.pings;
      const ld = sim.lastDistance;
      if (ld) history.push({ t: sim.stats.time, cm: ld.cm, bad: ld.bad, servo: sim.servoAngle });
      if (history.length > 2000) history.shift();
    }
  }
}

function redraw() { drawArena(); drawDial(); drawChart(); updatePanel(); }

let lastFrame = performance.now();
function frame(now) {
  const dt = Math.min(0.05, (now - lastFrame) / 1000);
  lastFrame = now;
  if (running) advance(dt * speed);
  redraw();
  requestAnimationFrame(frame);
}

// debugging hook: fast-forward from the browser console, e.g. robotSim.step(10)
window.robotSim = { step(s) { advance(s); redraw(); return sim.stats; }, get sim() { return sim; } };

// ---------- controls ----------
for (const [k, w] of Object.entries(WORLDS)) $('world').add(new Option(w.name, k));
$('world').onchange = reset;
$('fw').onchange = reset;
$('reset').onclick = reset;
$('play').onclick = () => { running = !running; $('play').textContent = running ? 'Pause' : 'Play'; };
for (const b of document.querySelectorAll('[data-speed]')) {
  b.onclick = () => {
    speed = +b.dataset.speed;
    document.querySelectorAll('[data-speed]').forEach((x) => x.classList.toggle('sel', x === b));
  };
}
$('add').onclick = () => { addMode = !addMode; $('add').classList.toggle('sel', addMode); arena.style.cursor = addMode ? 'crosshair' : ''; };
arena.onclick = (e) => {
  if (!addMode) return;
  const r = arena.getBoundingClientRect(), s = +arena.dataset.scale;
  const x = (e.clientX - r.left) / s, y = (e.clientY - r.top) / s;
  world.obstacles.push({ t: 'rect', x: x - 15, y: y - 15, w: 30, h: 30 });
};
window.onresize = fit;
reset();
requestAnimationFrame(frame);
