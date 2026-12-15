// Regenerates the notification icons from the current app logo.
//
// Android's status-bar icon must be a flat white silhouette, and the large
// icon is the badge shown expanded — both were still built from the previous
// green "M" mark, so notifications carried an old logo. Run this after the
// launcher artwork changes:
//
//   bun tools/make_notification_icons.js
//
// Writes drawable-*/ic_notification.png (white silhouette) and
// assets/images/ic_notification_large.png (the mark on a dark disc).
import fs from 'node:fs';
import path from 'node:path';
import { inflateSync, deflateSync } from 'node:zlib';

const root = path.resolve(import.meta.dir, '..');
const source = path.join(root, 'assets/branding/app_icon_512.png');

function readPng(file) {
  const buf = fs.readFileSync(file);
  let off = 8;
  let w, h, bitDepth, colorType, interlace;
  let trns = null;
  const idat = [];
  while (off < buf.length) {
    const len = buf.readUInt32BE(off);
    const type = buf.toString('ascii', off + 4, off + 8);
    const data = buf.subarray(off + 8, off + 8 + len);
    if (type === 'IHDR') {
      w = data.readUInt32BE(0);
      h = data.readUInt32BE(4);
      bitDepth = data[8];
      colorType = data[9];
      interlace = data[12];
    } else if (type === 'tRNS' && colorType === 2) {
      // Black is often stored as the transparent colour rather than as an
      // alpha channel; without this the background becomes a solid square.
      trns = [data.readUInt16BE(0) >> 8, data.readUInt16BE(2) >> 8, data.readUInt16BE(4) >> 8];
    } else if (type === 'IDAT') {
      idat.push(data);
    } else if (type === 'IEND') {
      break;
    }
    off += 12 + len;
  }
  if (bitDepth !== 8 || interlace !== 0 || (colorType !== 2 && colorType !== 6)) {
    throw new Error(`${file}: unsupported PNG (depth ${bitDepth}, type ${colorType})`);
  }
  const channels = colorType === 6 ? 4 : 3;
  const raw = inflateSync(Buffer.concat(idat));
  const stride = w * channels;
  const pixels = Buffer.alloc(w * h * 4);
  let prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) {
    const filter = raw[y * (stride + 1)];
    const line = Buffer.from(raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)));
    for (let x = 0; x < stride; x++) {
      const a = x >= channels ? line[x - channels] : 0;
      const b = prev[x];
      const c = x >= channels ? prev[x - channels] : 0;
      let v = line[x];
      if (filter === 1) v = (v + a) & 255;
      else if (filter === 2) v = (v + b) & 255;
      else if (filter === 3) v = (v + ((a + b) >> 1)) & 255;
      else if (filter === 4) {
        const p = a + b - c;
        const pa = Math.abs(p - a);
        const pb = Math.abs(p - b);
        const pc = Math.abs(p - c);
        v = (v + (pa <= pb && pa <= pc ? a : pb <= pc ? b : c)) & 255;
      } else if (filter !== 0) {
        throw new Error(`${file}: bad filter ${filter}`);
      }
      line[x] = v;
    }
    for (let x = 0; x < w; x++) {
      const si = x * channels;
      const di = (y * w + x) * 4;
      pixels[di] = line[si];
      pixels[di + 1] = line[si + 1];
      pixels[di + 2] = line[si + 2];
      pixels[di + 3] = channels === 4 ? line[si + 3] : 255;
    }
    prev = line;
  }
  return { w, h, pixels, trns };
}

let crcTable;
function crc32(buf) {
  if (!crcTable) {
    crcTable = new Int32Array(256);
    for (let n = 0; n < 256; n++) {
      let c = n;
      for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
      crcTable[n] = c;
    }
  }
  let c = -1;
  for (let i = 0; i < buf.length; i++) c = crcTable[(c ^ buf[i]) & 255] ^ (c >>> 8);
  return (c ^ -1) >>> 0;
}

function chunk(type, data) {
  const len = Buffer.alloc(4);
  len.writeUInt32BE(data.length, 0);
  const body = Buffer.concat([Buffer.from(type, 'ascii'), data]);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(body), 0);
  return Buffer.concat([len, body, crc]);
}

function writePng(file, w, h, pixels) {
  const stride = w * 4;
  const raw = Buffer.alloc((stride + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (stride + 1)] = 0;
    pixels.copy(raw, y * (stride + 1) + 1, y * stride, (y + 1) * stride);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0);
  ihdr.writeUInt32BE(h, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  const out = Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', ihdr),
    chunk('IDAT', deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, out);
}

// The app icon is the mark on a background (black here, white on older art).
// Alpha for the silhouette comes from how far a pixel is from that background
// — plus the tRNS colour when the file marks one — which keeps the letter, the
// leaf and their anti-aliased edges and drops the background.
const src = readPng(source);
const corner = [src.pixels[0], src.pixels[1], src.pixels[2]];
const darkBackground = Math.max(...corner) < 40;
const alpha = new Float32Array(src.w * src.h);
for (let i = 0; i < src.w * src.h; i++) {
  const r = src.pixels[i * 4];
  const g = src.pixels[i * 4 + 1];
  const b = src.pixels[i * 4 + 2];
  const isTransparentColour =
    src.trns != null &&
    Math.abs(r - src.trns[0]) < 3 &&
    Math.abs(g - src.trns[1]) < 3 &&
    Math.abs(b - src.trns[2]) < 3;
  let a;
  if (isTransparentColour) {
    a = 0;
  } else if (darkBackground) {
    // Brightness is the coverage: the mark is bright, the background is not.
    a = Math.max(r, g, b);
  } else {
    a = Math.min(255, (255 - Math.min(r, g, b)) * 1.45);
  }
  alpha[i] = a < 14 ? 0 : a / 255;
}

/// Area-averaged alpha of the source over a target pixel's footprint.
function sampleAlpha(x0, y0, x1, y1) {
  const left = Math.floor(x0);
  const right = Math.min(src.w, Math.ceil(x1));
  const top = Math.floor(y0);
  const bottom = Math.min(src.h, Math.ceil(y1));
  let sum = 0;
  let count = 0;
  for (let y = top; y < bottom; y++) {
    for (let x = left; x < right; x++) {
      sum += alpha[y * src.w + x];
      count++;
    }
  }
  return count === 0 ? 0 : sum / count;
}

// ── White status-bar silhouette, one per density bucket ──────────────────
const densities = { mdpi: 24, hdpi: 36, xhdpi: 48, xxhdpi: 72, xxxhdpi: 96 };
for (const [bucket, size] of Object.entries(densities)) {
  const out = Buffer.alloc(size * size * 4);
  const scale = src.w / size;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const a = sampleAlpha(x * scale, y * scale, (x + 1) * scale, (y + 1) * scale);
      const di = (y * size + x) * 4;
      out[di] = 255;
      out[di + 1] = 255;
      out[di + 2] = 255;
      out[di + 3] = Math.round(a * 255);
    }
  }
  const file = path.join(
    root,
    'android/app/src/main/res',
    `drawable-${bucket}`,
    'ic_notification.png',
  );
  writePng(file, size, size, out);
  console.log('wrote', path.relative(root, file));
}

// ── Large icon: the colourful mark on a dark disc ─────────────────────────
const large = 256;
const out = Buffer.alloc(large * large * 4);
const cx = large / 2;
const cy = large / 2;
const radius = large / 2 - 4;
const logoSize = large * 0.72;
const logoLeft = (large - logoSize) / 2;
const logoTop = (large - logoSize) / 2;

function bilinear(x, y) {
  const clampedX = Math.min(src.w - 1, Math.max(0, x));
  const clampedY = Math.min(src.h - 1, Math.max(0, y));
  const x0 = Math.floor(clampedX);
  const y0 = Math.floor(clampedY);
  const x1 = Math.min(src.w - 1, x0 + 1);
  const y1 = Math.min(src.h - 1, y0 + 1);
  const fx = clampedX - x0;
  const fy = clampedY - y0;
  const at = (xx, yy) => {
    const i = (yy * src.w + xx) * 4;
    return [src.pixels[i], src.pixels[i + 1], src.pixels[i + 2], alpha[yy * src.w + xx]];
  };
  const [r00, g00, b00, a00] = at(x0, y0);
  const [r10, g10, b10, a10] = at(x1, y0);
  const [r01, g01, b01, a01] = at(x0, y1);
  const [r11, g11, b11, a11] = at(x1, y1);
  const mix = (v00, v10, v01, v11) =>
    (v00 * (1 - fx) + v10 * fx) * (1 - fy) + (v01 * (1 - fx) + v11 * fx) * fy;
  return [mix(r00, r10, r01, r11), mix(g00, g10, g01, g11), mix(b00, b10, b01, b11), mix(a00, a10, a01, a11)];
}

for (let y = 0; y < large; y++) {
  for (let x = 0; x < large; x++) {
    const dx = x + 0.5 - cx;
    const dy = y + 0.5 - cy;
    const dist = Math.hypot(dx, dy);
    const coverage = Math.max(0, Math.min(1, radius + 0.5 - dist));
    if (coverage <= 0) continue;
    let r = 18;
    let g = 22;
    let b = 28;
    const lx = ((x + 0.5 - logoLeft) / logoSize) * src.w;
    const ly = ((y + 0.5 - logoTop) / logoSize) * src.h;
    if (lx >= 0 && ly >= 0 && lx < src.w && ly < src.h) {
      const [lr, lg, lb, la] = bilinear(lx, ly);
      if (la > 0) {
        r = r * (1 - la) + lr * la;
        g = g * (1 - la) + lg * la;
        b = b * (1 - la) + lb * la;
      }
    }
    const di = (y * large + x) * 4;
    out[di] = Math.round(r);
    out[di + 1] = Math.round(g);
    out[di + 2] = Math.round(b);
    out[di + 3] = Math.round(255 * coverage);
  }
}
const largeFile = path.join(root, 'assets/images/ic_notification_large.png');
writePng(largeFile, large, large, out);
console.log('wrote', path.relative(root, largeFile));
