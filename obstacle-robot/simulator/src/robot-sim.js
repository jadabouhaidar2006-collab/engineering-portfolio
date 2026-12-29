// Runs the REAL compiled sketch (.hex) on an emulated ATmega328P (avr8js, the engine behind Wokwi)
// and connects its pins to a modelled car: L298N + 4 TT motors, HC-SR04, SG90 servo.
import {
  CPU, avrInstruction, AVRTimer, timer0Config, timer1Config, timer2Config,
  AVRIOPort, portBConfig, portDConfig, AVRUSART, usart0Config,
} from 'avr8js';

const F_CPU = 16e6;
const PHYS_DT = 0.001;                       // physics step: 1 ms
const PHYS_CYCLES = F_CPU * PHYS_DT;

// ---- car model (assumed values; shown on the page) ----
export const CAR = {
  length: 26, width: 15,     // LAFVIN 4WD chassis footprint, cm
  track: 13,                 // left-right wheel spacing, cm
  vmax: 70,                  // wheel speed at 100 % PWM, cm/s (TT motor ~200 rpm, 65 mm wheel)
  deadband: 0.2,             // below ~20 % duty a TT motor doesn't turn
  slip: 0.55,                // 4WD skid-steer: wheels scrub sideways, so it turns slower than 2-wheel
  tauRun: 0.12,              // motor + inertia time constant, s
  tauBrake: 0.03,            // IN1 = IN2 with EN high shorts the motor: fast stop
  tauCoast: 0.25,            // EN = 0: motor freewheels
  sensorOffset: 12,          // HC-SR04 is ~12 cm ahead of the car centre
};
export const SENSOR = { halfCone: 7.5, maxCm: 400, noiseCm: 0.6, dropout: 0.03 };

// Intel-HEX -> 16-bit program memory
export function loadHex(hex) {
  const mem = new Uint8Array(0x8000);
  for (const line of hex.split('\n')) {
    if (line[0] !== ':') continue;
    const n = parseInt(line.substr(1, 2), 16);
    const addr = parseInt(line.substr(3, 4), 16);
    if (parseInt(line.substr(7, 2), 16) !== 0) continue;
    for (let i = 0; i < n; i++) mem[addr + i] = parseInt(line.substr(9 + i * 2, 2), 16);
  }
  return new Uint16Array(mem.buffer);
}

// seeded RNG so a test run is repeatable
function rng(seed) {
  return () => {
    seed |= 0; seed = (seed + 0x6D2B79F5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

// ---------- geometry ----------
function rayHit(ox, oy, dx, dy, ob) {
  if (ob.t === 'circle') {
    const fx = ox - ob.x, fy = oy - ob.y;
    const b = fx * dx + fy * dy, c = fx * fx + fy * fy - ob.r * ob.r;
    const disc = b * b - c;
    if (disc < 0) return Infinity;
    const t = -b - Math.sqrt(disc);
    return t >= 0 ? t : Infinity;
  }
  let tmin = -Infinity, tmax = Infinity;
  for (const [o, d, lo, hi] of [[ox, dx, ob.x, ob.x + ob.w], [oy, dy, ob.y, ob.y + ob.h]]) {
    if (Math.abs(d) < 1e-9) { if (o < lo || o > hi) return Infinity; continue; }
    let t1 = (lo - o) / d, t2 = (hi - o) / d;
    if (t1 > t2) [t1, t2] = [t2, t1];
    tmin = Math.max(tmin, t1); tmax = Math.min(tmax, t2);
  }
  return tmax >= Math.max(tmin, 0) ? Math.max(tmin, 0) : Infinity;
}

function carCorners(p) {
  const c = Math.cos(p.th), s = Math.sin(p.th), hl = CAR.length / 2, hw = CAR.width / 2;
  return [[hl, hw], [hl, -hw], [-hl, -hw], [-hl, hw]].map(([a, b]) => [p.x + a * c - b * s, p.y + a * s + b * c]);
}

function carHits(p, ob) {
  const c = Math.cos(p.th), s = Math.sin(p.th), hl = CAR.length / 2, hw = CAR.width / 2;
  if (ob.t === 'circle') {
    const dx = ob.x - p.x, dy = ob.y - p.y;
    const lx = Math.max(-hl, Math.min(hl, dx * c + dy * s));
    const ly = Math.max(-hw, Math.min(hw, -dx * s + dy * c));
    const px = p.x + lx * c - ly * s, py = p.y + lx * s + ly * c;
    return (px - ob.x) ** 2 + (py - ob.y) ** 2 < ob.r * ob.r;
  }
  // separating-axis test: car (oriented box) vs obstacle (axis-aligned box)
  const cs = carCorners(p);
  const rs = [[ob.x, ob.y], [ob.x + ob.w, ob.y], [ob.x + ob.w, ob.y + ob.h], [ob.x, ob.y + ob.h]];
  for (const [ax, ay] of [[1, 0], [0, 1], [c, s], [-s, c]]) {
    const a = cs.map(([x, y]) => x * ax + y * ay), b = rs.map(([x, y]) => x * ax + y * ay);
    if (Math.max(...a) < Math.min(...b) || Math.max(...b) < Math.min(...a)) return false;
  }
  return true;
}

// ---------- the simulator ----------
export class RobotSim {
  constructor(hexText, world, seed = 1) {
    this.world = world;
    this.rand = rng(seed);
    this.cpu = new CPU(loadHex(hexText));
    new AVRTimer(this.cpu, timer0Config);    // millis(), delay(), PWM on D5/D6
    new AVRTimer(this.cpu, timer1Config);    // Servo library
    new AVRTimer(this.cpu, timer2Config);
    this.portB = new AVRIOPort(this.cpu, portBConfig);
    this.portD = new AVRIOPort(this.cpu, portDConfig);
    this.usart = new AVRUSART(this.cpu, usart0Config, F_CPU);

    this.pose = { ...world.start };
    this.vL = 0; this.vR = 0;
    this.servoAngle = 90; this.servoTarget = 90;
    this.lastDistance = null;              // what the HC-SR04 physically measured on the last ping
    this.serialLines = []; this.lineBuf = '';
    this.trail = [];
    this.stats = { time: 0, collisions: 0, distanceCm: 0, pings: 0, avoids: 0, traps: 0, cells: new Set() };
    this.inContact = false;
    this.events = [];

    // PWM duty measurement on D5 (PD5 = ENA) and D6 (PD6 = ENB)
    this.pwm = { 5: { level: 0, since: 0, high: 0, duty: 0 }, 6: { level: 0, since: 0, high: 0, duty: 0 } };
    this.servoRise = null;
    this.trigRise = null;
    this.echoBusy = false;

    this.usart.onByteTransmit = (b) => this.onSerial(String.fromCharCode(b));
    this.portD.addListener((v) => this.onPortD(v));
    this.portB.addListener((v) => this.onPortB(v));
    this.nextPhys = PHYS_CYCLES;
  }

  onSerial(ch) {
    if (ch === '\n') {
      const line = this.lineBuf.trim(); this.lineBuf = '';
      this.serialLines.push(line);
      if (this.serialLines.length > 300) this.serialLines.shift();
      if (line.includes('deg=')) this.stats.avoids++;
      if (line.includes('corner trap')) this.stats.traps++;
    } else if (ch !== '\r') this.lineBuf += ch;
  }

  onPortD(v) {
    const cyc = this.cpu.cycles;
    for (const pin of [5, 6]) {
      const lv = (v >> pin) & 1, p = this.pwm[pin];
      if (lv !== p.level) { if (p.level) p.high += cyc - p.since; p.level = lv; p.since = cyc; }
    }
    // Servo: pulse width on D3 (PD3) -> angle (Servo.h maps 544..2400 us to 0..180 deg)
    const s = (v >> 3) & 1;
    if (s && this.servoRise === null) this.servoRise = cyc;
    if (!s && this.servoRise !== null) {
      const us = (cyc - this.servoRise) / 16;
      this.servoRise = null;
      if (us > 400 && us < 2600) this.servoTarget = Math.max(0, Math.min(180, (us - 544) / (2400 - 544) * 180));
    }
  }

  // HC-SR04: TRIG on D12 (PB4), ECHO on D11 (PB3)
  onPortB(v) {
    const trig = (v >> 4) & 1, cyc = this.cpu.cycles;
    if (trig && this.trigRise === null) this.trigRise = cyc;
    if (!trig && this.trigRise !== null) {
      const widthUs = (cyc - this.trigRise) / 16;
      this.trigRise = null;
      if (widthUs >= 9 && !this.echoBusy) this.startEcho();
    }
  }

  startEcho() {
    this.echoBusy = true;
    this.stats.pings++;
    let d = this.measure();
    let echoUs;
    if (this.rand() < SENSOR.dropout || d > SENSOR.maxCm) {
      echoUs = 38000;                         // no echo: the module holds ECHO high ~38 ms
      this.lastDistance = { cm: null, bad: true };
    } else {
      d = Math.max(2, d + (this.rand() - 0.5) * 2 * SENSOR.noiseCm);
      echoUs = d * 58;
      this.lastDistance = { cm: d, bad: false };
    }
    const riseDelay = 250 * 16;               // 8 bursts at 40 kHz before ECHO goes high
    this.cpu.addClockEvent(() => {
      this.portB.setPin(3, true);
      this.cpu.addClockEvent(() => { this.portB.setPin(3, false); this.echoBusy = false; }, Math.round(echoUs * 16));
    }, riseDelay);
  }

  sensorPose() {
    const p = this.pose;
    const dir = p.th - (this.servoAngle - 90) * Math.PI / 180;   // servo 160 = looking left
    return { x: p.x + Math.cos(p.th) * CAR.sensorOffset, y: p.y + Math.sin(p.th) * CAR.sensorOffset, dir };
  }

  measure() {
    const sp = this.sensorPose();
    let best = Infinity;
    for (let a = -SENSOR.halfCone; a <= SENSOR.halfCone + 1e-6; a += 1.5) {
      const r = sp.dir + a * Math.PI / 180, dx = Math.cos(r), dy = Math.sin(r);
      for (const ob of this.world.obstacles) best = Math.min(best, rayHit(sp.x, sp.y, dx, dy, ob));
    }
    return best;
  }

  motorState(inA, inB, duty, v) {
    if (duty < 0.01) return { target: 0, tau: CAR.tauCoast, mode: 'coast' };
    if (inA === inB) return { target: 0, tau: CAR.tauBrake, mode: 'brake' };
    const eff = Math.max(0, (duty - CAR.deadband) / (1 - CAR.deadband));
    return { target: (inA ? 1 : -1) * eff * CAR.vmax, tau: CAR.tauRun, mode: inA ? 'fwd' : 'rev' };
  }

  readPins() {
    const cyc = this.cpu.cycles;
    for (const pin of [5, 6]) {
      const p = this.pwm[pin];
      if (p.level) p.high += cyc - p.since;
      p.since = cyc;
      const raw = p.high / PHYS_CYCLES;
      p.high = 0;
      p.duty += (raw - p.duty) * 0.25;     // smooth over a few ms: one 1 ms window holds ~1 PWM period
    }
    const hi = (port, i) => (port.pinState(i) === 1 ? 1 : 0);
    return {
      IN1: hi(this.portD, 7), IN2: hi(this.portB, 0), IN3: hi(this.portB, 1), IN4: hi(this.portB, 2),
      ENA: this.pwm[5].duty, ENB: this.pwm[6].duty,
    };
  }

  physics() {
    const pins = this.pins = this.readPins();
    const L = this.motorState(pins.IN1, pins.IN2, pins.ENA, this.vL);
    const R = this.motorState(pins.IN3, pins.IN4, pins.ENB, this.vR);
    this.modes = { L: L.mode, R: R.mode };
    this.vL += (L.target - this.vL) * (PHYS_DT / L.tau);
    this.vR += (R.target - this.vR) * (PHYS_DT / R.tau);

    // servo slews at ~0.1 s per 60 deg
    const step = 600 * PHYS_DT, diff = this.servoTarget - this.servoAngle;
    this.servoAngle += Math.max(-step, Math.min(step, diff));

    const v = (this.vL + this.vR) / 2;
    const w = (this.vR - this.vL) / CAR.track * CAR.slip;      // right faster -> turn left
    const np = {
      x: this.pose.x + v * Math.cos(this.pose.th) * PHYS_DT,
      y: this.pose.y + v * Math.sin(this.pose.th) * PHYS_DT,
      th: this.pose.th - w * PHYS_DT,
    };
    const hit = this.world.obstacles.some((ob) => carHits(np, ob));
    if (hit) {
      if (!this.inContact) { this.stats.collisions++; this.events.push({ t: this.stats.time, type: 'collision', x: np.x, y: np.y }); }
      this.inContact = true;
    } else {
      this.inContact = false;
      this.stats.distanceCm += Math.hypot(np.x - this.pose.x, np.y - this.pose.y);
      this.pose = np;
    }
    this.stats.time += PHYS_DT;
    this.stats.cells.add(`${Math.floor(this.pose.x / 20)},${Math.floor(this.pose.y / 20)}`);
    if (Math.round(this.stats.time * 1000) % 50 === 0) {
      this.trail.push([this.pose.x, this.pose.y]);
      if (this.trail.length > 4000) this.trail.shift();
    }
  }

  // run the emulated Uno for `seconds` of simulated time
  run(seconds) {
    const end = this.cpu.cycles + seconds * F_CPU;
    const cpu = this.cpu;
    while (cpu.cycles < end) {
      avrInstruction(cpu);
      cpu.tick();
      if (cpu.cycles >= this.nextPhys) { this.physics(); this.nextPhys += PHYS_CYCLES; }
    }
  }

  coverage() {
    const total = Math.floor(this.world.W / 20) * Math.floor(this.world.H / 20);
    return this.stats.cells.size / total;
  }
}
