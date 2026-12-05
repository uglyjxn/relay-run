// Builds a multi-size Windows .ico (and a 256 px PNG) from a pixel design in icons.js.
// Usage: node tools/icon/make_ico.js <design id> <out.ico> [out.png]
// Pixel designs are grids of 1x1 rects; each size is a whole-number nearest-neighbour scale.
const fs = require("fs"), zlib = require("zlib");
const D = require("./icons.js");
const [id, outIco, outPng] = process.argv.slice(2);
const d = D.find(x => x.id === id);
if (!d || !d.pixel) { console.error("unknown or non-pixel design: " + id); process.exit(1); }

const vb = d.svg.match(/viewBox="0 0 (\d+) (\d+)"/);
const W = +vb[1], H = +vb[2];
const px = new Uint8Array(W * H * 4);
for (const m of d.svg.matchAll(/<rect x="(\d+)" y="(\d+)" width="(\d+)" height="(\d+)" fill="#([0-9a-f]{6})"\/>/g)) {
  const [x, y, w, h] = [+m[1], +m[2], +m[3], +m[4]];
  const c = [0, 2, 4].map(i => parseInt(m[5].substr(i, 2), 16));
  for (let yy = y; yy < y + h; yy++) for (let xx = x; xx < x + w; xx++) px.set([...c, 255], (yy * W + xx) * 4);
}

function png(size) {
  const k = size / W;
  const raw = Buffer.alloc((size * 4 + 1) * size);
  for (let y = 0; y < size; y++) {
    raw[y * (size * 4 + 1)] = 0;
    for (let x = 0; x < size; x++) {
      const s = (Math.floor(y / k) * W + Math.floor(x / k)) * 4;
      px.copy ? 0 : 0;
      for (let i = 0; i < 4; i++) raw[y * (size * 4 + 1) + 1 + x * 4 + i] = px[s + i];
    }
  }
  const chunk = (t, b) => {
    const len = Buffer.alloc(4); len.writeUInt32BE(b.length);
    const tb = Buffer.concat([Buffer.from(t), b]);
    const crc = Buffer.alloc(4); crc.writeUInt32BE(zlib.crc32(tb) >>> 0);
    return Buffer.concat([len, tb, crc]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(size, 0); ihdr.writeUInt32BE(size, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr),
    chunk("IDAT", zlib.deflateSync(raw, { level: 9 })), chunk("IEND", Buffer.alloc(0))]);
}

const sizes = [16, 32, 48, 64, 128, 256];
const imgs = sizes.map(png);
const head = Buffer.alloc(6); head.writeUInt16LE(0, 0); head.writeUInt16LE(1, 2); head.writeUInt16LE(sizes.length, 4);
let off = 6 + 16 * sizes.length;
const dir = sizes.map((s, i) => {
  const e = Buffer.alloc(16);
  e[0] = s === 256 ? 0 : s; e[1] = s === 256 ? 0 : s; e[2] = 0; e[3] = 0;
  e.writeUInt16LE(1, 4); e.writeUInt16LE(32, 6); e.writeUInt32LE(imgs[i].length, 8); e.writeUInt32LE(off, 12);
  off += imgs[i].length;
  return e;
});
fs.writeFileSync(outIco, Buffer.concat([head, ...dir, ...imgs]));
if (outPng) fs.writeFileSync(outPng, imgs[imgs.length - 1]);
console.log(`${id}: ${W}x${H} grid -> ${outIco} (${sizes.join(", ")} px)`);
