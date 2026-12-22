#!/usr/bin/env node
// Generates assets/piece_sets and assets/boards from a lishogi checkout.
//
//   node scripts/convert_assets.mjs <path-to-lishogi> [--out <dir>] [--only <substring>]
//
//   --out   destination, defaults to the `assets` directory of this repository
//   --only  only convert outputs whose path contains the substring, e.g. standard/firi
//
// Needs `cwebp` and ImageMagick's `convert` on the PATH. The SVG renderer (resvg) is
// taken from the lishogi checkout's node_modules, so run `pnpm install` there first.
//
// How the art is used follows lishogi's ui/@build/pieces/src/*.ts. In a source file name
// a leading 0 means facing up and 1 facing down. Sets with `-1` files have different art
// for each side: the `-1` files are those used when the board is oriented for gote.
// The CSS background-size (cover or contain) is baked in, so that every image has the
// aspect ratio of a square and can simply be stretched over it.

import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync, readFileSync, rmSync, statSync } from 'node:fs';
import { createRequire } from 'node:module';
import { cpus } from 'node:os';
import { basename, dirname, extname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';

const WORKERS = Math.min(4, cpus().length);
const PIECE_QUALITY = 90;
const BOARD_QUALITY = 85;
const BOARD_MAX_WIDTH = 1200;

// width:height of a square, the same for every variant
const SQUARE_WIDTH = 11;
const SQUARE_HEIGHT = 12;

const csaRoles = {
  FU: 'pawn',
  GI: 'silver',
  GY: 'tama',
  HI: 'rook',
  KA: 'bishop',
  KE: 'knight',
  KI: 'gold',
  KY: 'lance',
  NG: 'promotedsilver',
  NK: 'promotedknight',
  NY: 'promotedlance',
  OU: 'king',
  RY: 'dragon',
  TO: 'tokin',
  UM: 'horse',
};

const pick = (...codes) => Object.fromEntries(codes.map(c => [c, csaRoles[c]]));

const chushogiRoles = Object.fromEntries(
  (
    'lance leopard copper silver gold elephant chariot bishop tiger phoenix kirin sidemover ' +
    'verticalmover rook horse dragon queen lion pawn gobetween king tama promotedpawn ox stag ' +
    'boar falcon prince eagle whale whitehorse dragonpromoted horsepromoted lionpromoted ' +
    'queenpromoted bishoppromoted elephantpromoted sidemoverpromoted verticalmoverpromoted ' +
    'rookpromoted'
  )
    .split(' ')
    .map(role => [`_${role.toUpperCase()}`, role]),
);

const variants = {
  standard: {
    width: 256,
    roles: csaRoles,
    contain: ['dewitt_1kanji', 'dewitt_2kanji', 'dewitt_czech', 'mnemonic', 'better_8_bit', 'characters'],
  },
  kyotoshogi: {
    width: 256,
    roles: pick('FU', 'GI', 'GY', 'HI', 'KA', 'KE', 'KI', 'KY', 'OU', 'TO'),
    contain: ['dewitt_1kanji', 'dewitt_2kanji', 'dewitt_czech', 'greenwade', 'mnemonic', 'better_8_bit'],
  },
  chushogi: {
    width: 160,
    roles: chushogiRoles,
    contain: ['dewitt_1kanji', 'dewitt_2kanji', 'dewitt_czech', 'greenwade', 'mnemonic', 'better_8_bit'],
  },
  dobutsu: {
    width: 512,
    roles: pick('FU', 'GY', 'HI', 'KA', 'OU', 'TO'),
    contain: [],
  },
};

const pixelArt = ['pixel', 'better_8_bit', 'characters'];

function pieceJobs(lishogi, out) {
  const jobs = [];
  for (const [variant, { width, roles, contain }] of Object.entries(variants)) {
    const variantDir = join(lishogi, 'ui/@build/pieces/assets', variant);
    for (const set of readdirSync(variantDir)) {
      const dir = join(variantDir, set);
      if (!statSync(dir).isDirectory()) continue;
      const files = readdirSync(dir).filter(f => ['.svg', '.png'].includes(extname(f)));
      const ext = extname(files[0]);
      const bidirectional = files.some(f => basename(f, ext).endsWith('-1'));

      const add = (source, name) => {
        const src = join(dir, source + ext);
        if (!existsSync(src)) throw new Error(`Missing piece: ${src}`);
        jobs.push({
          kind: 'piece',
          src,
          out: join(out, 'piece_sets', variant, set, `${name}.webp`),
          width,
          fit: contain.includes(set) ? 'contain' : 'cover',
          pixelated: pixelArt.includes(set),
        });
      };

      for (const [code, role] of Object.entries(roles)) {
        if (!bidirectional) {
          add(`0${code}`, `up_${role}`);
          add(`1${code}`, `down_${role}`);
        } else if (role !== 'tama') {
          // Chushogi mnemonic has no `-1` file for the pieces that move the same up and down.
          // Those look the same from both directions.
          const symmetric =
            variant === 'chushogi' &&
            set === 'mnemonic' &&
            !existsSync(join(dir, `0${code}-1${ext}`));
          add(`0${code}`, `sente_up_${role}`);
          add(symmetric ? `0${code}` : `1${code}-1`, `sente_down_${role}`);
          add(symmetric ? `1${code}` : `0${code}-1`, `gote_up_${role}`);
          add(`1${code}`, `gote_down_${role}`);
        }
      }
    }
  }
  return jobs;
}

function boardJobs(lishogi, out) {
  const dir = join(lishogi, 'public/images/boards');
  return readdirSync(dir)
    .filter(f => ['.png', '.jpg'].includes(extname(f)))
    .map(f => ({
      kind: 'board',
      src: join(dir, f),
      out: join(out, 'boards', `${basename(f, extname(f))}.webp`),
    }));
}

const run = (cmd, args, input) =>
  execFileSync(cmd, args, { input, maxBuffer: 1 << 28, stdio: ['pipe', 'pipe', 'pipe'] });

// Input is a file path or, as a Buffer, the PNG itself.
const imageMagick = (image, ...args) =>
  Buffer.isBuffer(image)
    ? run('convert', ['png:-', '-strip', ...args, 'png:-'], image)
    : run('convert', [image, '-strip', ...args, 'png:-']);

// The joyful sets are Display P3 images. WebP is written without a profile, so convert them.
const displayP3ToSrgb = [
  ...['-colorspace', 'RGB', '-color-matrix'],
  '1.2249 -0.2247 0  -0.0420 1.0419 0  -0.0197 -0.0786 1.0979',
  ...['-colorspace', 'sRGB'],
];

const colorConversion = src =>
  run('identify', ['-format', '%[icc:description]', src]).includes('Display P3')
    ? displayP3ToSrgb
    : [];

// Method 6 is 30 times slower than 4 with -sharp_yuv and saves about 3%.
const cwebp = (png, ...args) => run('cwebp', ['-quiet', '-m', '4', ...args, '-o', '-', '--', '-'], png);

const squareHeight = width => Math.round((width * SQUARE_HEIGHT) / SQUARE_WIDTH);

function renderSvg(Resvg, { src, width, fit }) {
  const height = squareHeight(width);
  const svg = readFileSync(src, 'utf8');
  const { width: w, height: h } = new Resvg(svg, { font: { loadSystemFonts: false } });
  const scale = (fit === 'cover' ? Math.max : Math.min)(width / w, height / h);

  // Nest the image in a canvas of the final size, placed the way CSS would.
  const root = svg.match(/<svg\b(?:"[^"]*"|'[^']*'|[^>"'])*>/)[0];
  let inner = root.replace(/\s(?:x|y|width|height)\s*=\s*(?:"[^"]*"|'[^']*')/g, '');
  if (!/\sviewBox\s*=/.test(inner)) inner = inner.replace('<svg', `<svg viewBox="0 0 ${w} ${h}"`);
  inner = inner.replace(
    '<svg',
    `<svg x="${(width - w * scale) / 2}" y="${(height - h * scale) / 2}" ` +
      `width="${w * scale}" height="${h * scale}"`,
  );
  // Lighting filters work on output pixels and get harsh outlines in small images.
  const zoom = /<fe(Diffuse|Specular)Lighting/.test(svg) ? 2 : 1;
  const canvas =
    `<svg xmlns="http://www.w3.org/2000/svg" width="${width * zoom}" height="${height * zoom}" ` +
    `viewBox="0 0 ${width} ${height}">`;
  const nested = `${svg.replace(root, () => canvas + inner)}</svg>`;
  const png = new Resvg(nested, { font: { loadSystemFonts: false } }).render().asPng();
  return zoom === 1 ? png : imageMagick(png, '-resize', `${width}x${height}!`);
}

function resizePng({ src, width, fit, pixelated }) {
  if (!pixelated) {
    const size = `${width}x${squareHeight(width)}`;
    return imageMagick(
      src,
      ...colorConversion(src),
      ...['-resize', fit === 'cover' ? `${size}^` : size],
      ...['-gravity', 'center', '-background', 'none', '-extent', size],
    );
  }
  // Scale by a whole number to keep the pixels even, which makes the width only approximate.
  const [w, h] = run('identify', ['-format', '%w %h', src]).toString().split(' ').map(Number);
  const ratio = SQUARE_WIDTH / SQUARE_HEIGHT;
  const byWidth = fit === 'cover' ? w / h < ratio : w / h > ratio;
  const canvasWidth = byWidth ? w : h * ratio;
  const factor = Math.max(1, Math.round(width / canvasWidth));
  const cw = Math.round(canvasWidth * factor);
  const ch = byWidth ? squareHeight(cw) : h * factor;
  return imageMagick(
    src,
    ...['-filter', 'point', '-resize', `${factor * 100}%`],
    ...['-gravity', 'center', '-background', 'none', '-extent', `${cw}x${ch}`],
  );
}

const smaller = (a, b) => (a.length <= b.length ? a : b);

function convert(Resvg, writeFileSync, job) {
  if (job.kind === 'board') {
    const png = imageMagick(job.src, '-resize', `${BOARD_MAX_WIDTH}x>`);
    const lossy = cwebp(png, '-q', `${BOARD_QUALITY}`, '-sharp_yuv');
    writeFileSync(job.out, smaller(cwebp(png, '-lossless'), lossy));
    return;
  }
  const png = job.src.endsWith('.svg') ? renderSvg(Resvg, job) : resizePng(job);
  const lossless = cwebp(png, '-lossless');
  writeFileSync(
    job.out,
    job.pixelated ? lossless : smaller(lossless, cwebp(png, '-q', `${PIECE_QUALITY}`, '-sharp_yuv')),
  );
}

function resvgPath(lishogi) {
  const store = join(lishogi, 'node_modules/.pnpm');
  const dir = existsSync(store) && readdirSync(store).find(d => d.startsWith('@resvg+resvg-js@'));
  if (!dir) throw new Error(`@resvg/resvg-js not found in ${store}, run pnpm install in lishogi`);
  return join(store, dir, 'node_modules/@resvg/resvg-js');
}

async function main() {
  const args = process.argv.slice(2);
  const option = name => {
    const i = args.indexOf(name);
    return i < 0 ? undefined : args.splice(i, 2)[1];
  };
  const only = option('--only');
  const repo = dirname(dirname(fileURLToPath(import.meta.url)));
  const out = resolve(option('--out') ?? join(repo, 'assets'));
  if (args.length !== 1) {
    console.error('Usage: convert_assets.mjs <path-to-lishogi> [--out <dir>] [--only <substring>]');
    process.exit(1);
  }
  const lishogi = resolve(args[0]);

  const jobs = [...pieceJobs(lishogi, out), ...boardJobs(lishogi, out)].filter(
    j => !only || j.out.slice(out.length + 1).includes(only),
  );
  // A full run starts clean, so that removed sets do not linger.
  if (!only) for (const d of ['piece_sets', 'boards']) rmSync(join(out, d), { recursive: true, force: true });
  for (const dir of new Set(jobs.map(j => dirname(j.out)))) mkdirSync(dir, { recursive: true });

  const start = Date.now();
  let next = 0;
  const failures = [];
  await Promise.all(
    Array.from({ length: WORKERS }, () => {
      const worker = new Worker(fileURLToPath(import.meta.url), {
        workerData: { resvg: resvgPath(lishogi) },
      });
      return new Promise((done, fail) => {
        const give = () => worker.postMessage(jobs[next++] ?? null);
        worker.on('message', error => {
          if (error) failures.push(error);
          give();
        });
        worker.on('error', fail);
        worker.on('exit', done);
        give();
      });
    }),
  );

  const bytes = jobs.reduce((sum, j) => sum + (existsSync(j.out) ? statSync(j.out).size : 0), 0);
  console.log(
    `${jobs.length - failures.length} images, ${(bytes / 1e6).toFixed(1)} MB, ` +
      `${((Date.now() - start) / 1000).toFixed(0)} s`,
  );
  if (failures.length) {
    console.error(failures.join('\n'));
    process.exit(1);
  }
}

if (isMainThread) {
  await main();
} else {
  const { writeFileSync } = await import('node:fs');
  const { Resvg } = createRequire(import.meta.url)(workerData.resvg);
  parentPort.on('message', job => {
    if (!job) return parentPort.close();
    let error = null;
    try {
      convert(Resvg, writeFileSync, job);
    } catch (e) {
      error = `${job.src}: ${e.stderr?.toString() || e.message}`;
    }
    parentPort.postMessage(error);
  });
}
