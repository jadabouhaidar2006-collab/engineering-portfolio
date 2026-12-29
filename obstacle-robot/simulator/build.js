// Builds simulator.html: one standalone file with the emulator, the UI and all 4 firmware hex files inside.
// Usage: node build.js
import { readFileSync, writeFileSync, existsSync } from 'node:fs';
import { buildSync } from 'esbuild';

const hex = (f) => JSON.stringify(readFileSync(`build/${f}.ino.hex`, 'utf8'));
writeFileSync('src/hexes.js',
  `export const HEX = { final: ${hex('obstacle_robot_final')}, pre: ${hex('obstacle_robot_final_presim')}, v2: ${hex('obstacle_robot_v2')}, v1: ${hex('obstacle_robot')} };\n`);

const js = buildSync({ entryPoints: ['src/ui.js'], bundle: true, format: 'iife', minify: true, write: false })
  .outputFiles[0].text;

let results = '';
const parts = ['v1', 'v2', 'final-before-sim', 'final'].map((f) => `build/results-${f}.json`).filter(existsSync);
if (parts.length) {
  const all = parts.map((f) => JSON.parse(readFileSync(f, 'utf8')));
  const r = { seconds: all[0].seconds, seeds: all[0].seeds, rows: all.flatMap((x) => x.rows) };
  const body = r.rows.map((x) => `<tr class="${x.firmware === 'final' ? 'final' : ''}"><td>${x.firmware}</td><td>${x.world}</td>` +
    `<td>${x.collisions}</td><td>${x.metres}</td><td>${x.coveragePct}%</td><td>${x.scans}</td><td>${x.cornerEscapes}</td><td>${x.stuckSec}</td></tr>`).join('');
  results = `<div class="lower" style="grid-template-columns:1fr"><div class="card"><h2>Batch test: every firmware × every arena, ${r.seconds} s each, average of ${r.seeds.length} random seeds</h2>
<table><tr><th>Firmware</th><th>Arena</th><th>Collisions</th><th>Metres driven</th><th>Floor covered</th><th>Full scans</th><th>Corner escapes</th><th>Seconds standing still (scans, turns, stuck)</th></tr>${body}</table></div></div>`;
}

const html = readFileSync('src/template.html', 'utf8')
  .replace('<!--RESULTS-->', results)
  .replace('/*BUNDLE*/', () => js.replace(/<\/script/g, '<\\/script'));
writeFileSync('simulator.html', html);
console.log(`simulator.html written (${(html.length / 1024).toFixed(0)} KB)`);
