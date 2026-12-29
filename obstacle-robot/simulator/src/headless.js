// Batch test: every firmware version x every arena, N simulated seconds each, repeatable seeds.
// Usage: node src/headless.js [seconds] [seeds e.g. 1,2,3] [firmware]
import { readFileSync, writeFileSync } from 'node:fs';
import { RobotSim } from './robot-sim.js';
import { WORLDS } from './world.js';

const SECONDS = Number(process.argv[2] || 120);
const ALL = {
  v1: 'build/obstacle_robot.ino.hex',
  v2: 'build/obstacle_robot_v2.ino.hex',
  'final-before-sim': 'build/obstacle_robot_final_presim.ino.hex',
  final: 'build/obstacle_robot_final.ino.hex',
};
// optional 3rd argument: run one firmware only (lets several runs go in parallel)
const only = process.argv[4];
const FIRMWARE = only ? { [only]: ALL[only] } : ALL;
const SEEDS = (process.argv[3] || '1,2').split(',').map(Number);

const rows = [];
for (const [fw, path] of Object.entries(FIRMWARE)) {
  const hex = readFileSync(path, 'utf8');
  for (const [wk, world] of Object.entries(WORLDS)) {
    const acc = { collisions: 0, distanceCm: 0, coverage: 0, scans: 0, traps: 0, stuck: 0 };
    for (const seed of SEEDS) {
      const t0 = Date.now();
      const sim = new RobotSim(hex, world, seed);
      let stuckSec = 0, prev = sim.stats.distanceCm;
      for (let s = 0; s < SECONDS; s++) {
        sim.run(1);
        if (sim.stats.distanceCm - prev < 2) stuckSec++;     // < 2 cm progress in a whole second
        prev = sim.stats.distanceCm;
      }
      acc.collisions += sim.stats.collisions;
      acc.distanceCm += sim.stats.distanceCm;
      acc.coverage += sim.coverage();
      acc.scans += sim.stats.avoids;
      acc.traps += sim.stats.traps;
      acc.stuck += stuckSec;
      process.stderr.write(`${fw} ${wk} seed${seed}: ${((Date.now() - t0) / 1000).toFixed(1)} s wall\n`);
    }
    const n = SEEDS.length;
    rows.push({
      firmware: fw, world: world.name,
      collisions: +(acc.collisions / n).toFixed(1),
      metres: +(acc.distanceCm / n / 100).toFixed(1),
      coveragePct: Math.round((acc.coverage / n) * 100),
      scans: +(acc.scans / n).toFixed(1),
      cornerEscapes: +(acc.traps / n).toFixed(1),
      stuckSec: +(acc.stuck / n).toFixed(1),
    });
  }
}
console.table(rows);
writeFileSync(`build/results-${only || 'all'}.json`, JSON.stringify({ seconds: SECONDS, seeds: SEEDS, rows }, null, 2));
