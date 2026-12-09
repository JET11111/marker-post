#!/usr/bin/env node
// Draw the Live Activity (Lock Screen card and CarPlay Dashboard panel) from
// its real SwiftUI views, for sample posts, and check the card's height.
// Used by the "ios" workflow on one of GitHub's Macs; it needs Xcode, so it
// cannot run on Windows.
//
//   node scripts/surface-pictures.mjs
//
// It copies the widget extension's view files into ios/SurfacePictures, runs
// that package's test in an iPhone simulator, and leaves the pictures in
// ios/SurfacePictures/out. It fails if the views do not compile there or a
// Lock Screen card is taller than iOS allows.

import { spawnSync } from 'node:child_process';
import { copyFileSync, existsSync, readdirSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const ROOT = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const PKG = join(ROOT, 'ios', 'SurfacePictures');
const DEST = join(PKG, 'Sources', 'SurfaceViews');
const OUT = join(PKG, 'out');

// Exactly what the Live Activity is drawn with. LastPostWidget.swift and the
// bundle (@main) are left out: they are not part of the Live Activity.
const SOURCES = [
  'ios/App/MarkerPostWidgets/PostViews.swift',
  'ios/App/MarkerPostWidgets/MarkerPostLiveActivity.swift',
  'native/marker-post-plugin/ios/Sources/MarkerPostCore/Shared/PostSnapshot.swift',
  'native/marker-post-plugin/ios/Sources/MarkerPostCore/Shared/MarkerPostActivityAttributes.swift',
];

function run(cmd, args, { cwd = ROOT, capture = false } = {}) {
  const r = spawnSync(cmd, args, {
    cwd,
    encoding: 'utf8',
    stdio: capture ? ['ignore', 'pipe', 'inherit'] : 'inherit',
    maxBuffer: 64 * 1024 * 1024,
    timeout: 30 * 60 * 1000,
  });
  if (r.error) throw r.error;
  if (r.status !== 0) {
    console.error(`${cmd} ${args.join(' ')} failed (exit ${r.status})`);
    process.exit(r.status || 1);
  }
  return r.stdout;
}

// Fresh copies of the view files, and no pictures from an earlier run.
for (const name of readdirSync(DEST)) {
  if (name.endsWith('.swift') && name !== 'Placeholder.swift') rmSync(join(DEST, name));
}
for (const file of SOURCES) {
  const from = join(ROOT, file);
  if (!existsSync(from)) throw new Error(`Missing ${file}`);
  copyFileSync(from, join(DEST, basename(file)));
}
rmSync(OUT, { recursive: true, force: true });

// The newest iPhone simulator on this machine.
const devices = JSON.parse(run('xcrun', ['simctl', 'list', 'devices', 'available', '--json'], { capture: true })).devices;
let best = null;
for (const [runtime, list] of Object.entries(devices)) {
  const m = /iOS-(\d+)-(\d+)/.exec(runtime);
  if (!m) continue;
  const version = Number(m[1]) * 1000 + Number(m[2]);
  for (const d of list) {
    if (!/^iPhone \d+( Pro)?$/.test(d.name)) continue;
    const model = Number(/^iPhone (\d+)/.exec(d.name)[1]) + (d.name.endsWith('Pro') ? 0.5 : 0);
    if (!best || version > best.version || (version === best.version && model > best.model)) {
      best = { udid: d.udid, name: d.name, runtime: `iOS ${m[1]}.${m[2]}`, version, model };
    }
  }
}
if (!best) throw new Error('No iPhone simulator is available on this machine');
console.log(`Simulator: ${best.name}, ${best.runtime}`);

// Xcode makes the package's schemes itself. With more than one, the one that
// runs every test ends in "-Package".
const schemes = JSON.parse(run('xcodebuild', ['-list', '-json'], { cwd: PKG, capture: true })).workspace?.schemes ?? [];
const scheme = schemes.find((s) => s.endsWith('-Package')) ?? schemes.find((s) => s === 'SurfacePictures') ?? schemes[0];
if (!scheme) throw new Error('Xcode found no scheme in ios/SurfacePictures');
console.log(`Schemes: ${schemes.join(', ')}; using ${scheme}`);

run('xcodebuild', [
  'test',
  '-scheme', scheme,
  '-destination', `platform=iOS Simulator,id=${best.udid}`,
  '-derivedDataPath', join(process.env.RUNNER_TEMP || tmpdir(), 'SurfacePicturesDerivedData'),
], { cwd: PKG });

const pictures = existsSync(OUT) ? readdirSync(OUT) : [];
console.log(`\nIn ios/SurfacePictures/out: ${pictures.join(', ') || 'nothing'}`);
if (!pictures.some((p) => p.endsWith('.png'))) {
  console.error('The test passed but wrote no pictures.');
  process.exit(1);
}
