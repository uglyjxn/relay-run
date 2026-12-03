// Hunter icon candidates. Each design -> an SVG string. Used by the pick page and by the .ico export.
(function (root) {
const PNG = "__HUNTER_B64__";

// ---------- pixel helpers ----------
function grid(rows, pal, bg) {
  const h = rows.length, w = rows[0].length;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" shape-rendering="crispEdges">`;
  if (bg) s += bg;
  rows.forEach((r, y) => {
    let x = 0;
    while (x < w) {
      const c = r[x];
      let n = 1;
      while (x + n < w && r[x + n] === c) n++;
      if (c !== "." && pal[c]) s += `<rect x="${x}" y="${y}" width="${n}" height="1" fill="${pal[c]}"/>`;
      x += n;
    }
  });
  return s + "</svg>";
}

const HOUSE = { o: "#2a2418", H: "#dbe9a4", L: "#c4d48a", M: "#9aae5e", D: "#5d6644", E: "#ddf570", B: "#4a3a2d",
  T: "#f5ebd4", m: "#2e3a21", S: "#4a3a2d", K: "#bea897", G: "#43443f" };

const BODY16 = [
  "o..............o",
  "oHo..........oDo",
  ".oHooooooooooDo.",
  ".oLHHHHHHHHHHDo.",
  ".oLMMMMMMMMMMDo.",
  ".oLBBBMMMMBBBDo.",
  ".oLEoBMMMMBoEDo.",
  ".oLMMMMMMMMMMDo.",
  ".oLTMmmmmmMTMDo.",
  ".oLMMMMMMMMMMDo.",
  ".oSSMMMMMMMMMDo.",
  ".oLMSSSKSMMMMDo.",
  ".oLMMMMMSSSSSDo.",
  ".oLMDoooooDMMDo.",
  ".oGGGo...oGGGGo.",
  ".ooooo...oooooo.",
];

const BUST16 = [
  "o..............o",
  "oHo..........oDo",
  "oHLooooooooooMDo",
  ".oLHHHHHHHHHHMo.",
  ".oLBBBBMMBBBBDo.",
  ".oLMEEBMMBEEMDo.",
  ".oLMooMMMMooMDo.",
  ".oLMMMMMMMMMMDo.",
  ".oLTMMMMMMMMTDo.",
  ".oLTmmmmmmmmTDo.",
  ".oLMMMMMMMMMMDo.",
  ".oSSSMMMMMMMMDo.",
  ".oLMSSSKSMMMMDo.",
  ".oLMMMMMSSSSSSo.",
  ".oDDDDDDDDDDDDo.",
  "..oooooooooooo..",
];

const GB = { o: "#0f380f", H: "#c4d86a", L: "#9bbc0f", M: "#8bac0f", D: "#306230", E: "#e0f8d0", B: "#0f380f",
  T: "#e0f8d0", m: "#0f380f", S: "#306230", K: "#9bbc0f", G: "#306230" };

// ---------- vector base (64 x 64) ----------
const G0 = {
  hornL: "M15,17 L5,3 L21,14 Z", hornR: "M49,17 L59,3 L43,14 Z",
  body: "M11,14 H53 L50,52 H14 Z",
  legL: "M17,50 H29 V60 H17 Z", legR: "M35,50 H48 V60 H35 Z",
  browL: "M17,24 L30,28 L30,31 L17,28 Z", browR: "M47,24 L34,28 L34,31 L47,28 Z",
  tuskL: "M24,43 L27.5,43 L25.5,38 Z", tuskR: "M36.5,43 L40,43 L38.5,38 Z",
  strap: "M12,38 L51,45 L50.5,50 L12.5,43 Z",
  shade: "M44,14 H53 L50,52 H42 Z", hi: "M12.5,14 H51.5 L51.2,18.5 H12.8 Z",
};
const SIL = [G0.legL, G0.legR, G0.hornL, G0.hornR, G0.body];

function hunter(c, o = {}) {
  const ow = o.ow ?? 3;
  let s = "";
  if (o.sticker) SIL.forEach(d => s += `<path d="${d}" fill="${o.sticker}" stroke="${o.sticker}" stroke-width="${o.sw ?? 9}" stroke-linejoin="round"/>`);
  if (ow > 0) SIL.forEach(d => s += `<path d="${d}" fill="${c.outline}" stroke="${c.outline}" stroke-width="${ow}" stroke-linejoin="round"/>`);
  s += `<path d="${G0.legL}" fill="${c.boot}"/><path d="${G0.legR}" fill="${c.boot}"/>`;
  s += `<path d="M17,50 H29 V54 H17 Z" fill="${c.leg ?? c.dark}"/><path d="M35,50 H48 V54 H35 Z" fill="${c.leg ?? c.dark}"/>`;
  s += `<path d="${G0.hornL}" fill="${c.horn ?? c.light}"/><path d="${G0.hornR}" fill="${c.hornR ?? c.dark}"/>`;
  s += `<path d="${G0.body}" fill="${c.body}"/>`;
  if (c.dark) s += `<path d="${G0.shade}" fill="${c.dark}"/>`;
  if (c.light) s += `<path d="${G0.hi}" fill="${c.light}"/>`;
  if (!o.noStrap) {
    s += `<path d="${G0.strap}" fill="${c.strap}"/>`;
    s += `<rect x="29" y="40.5" width="5" height="5" fill="${c.buckle}" transform="rotate(10 31.5 43)"/>`;
  }
  if (o.noFace) return s;
  s += `<path d="${G0.browL}" fill="${c.brow}"/><path d="${G0.browR}" fill="${c.brow}"/>`;
  s += `<ellipse cx="23" cy="32.5" rx="3.2" ry="2" fill="${c.eye}"/><ellipse cx="41" cy="32.5" rx="3.2" ry="2" fill="${c.eye}"/>`;
  if (c.pupil) s += `<rect x="23.6" y="31.2" width="1.6" height="2.6" fill="${c.pupil}"/><rect x="38.8" y="31.2" width="1.6" height="2.6" fill="${c.pupil}"/>`;
  s += `<path d="M23,41 H41" stroke="${c.mouth}" stroke-width="2.4"/>`;
  s += `<path d="${G0.tuskL}" fill="${c.tusk}"/><path d="${G0.tuskR}" fill="${c.tusk}"/>`;
  return s;
}
const svg = (inner, defs = "") => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">${defs ? "<defs>" + defs + "</defs>" : ""}${inner}</svg>`;

// ---------- designs ----------
const D = [];

D.push({ id: "original", name: "Original sprite", style: "The in-game 21 px Warm & Soft sprite, as is (title-screen logo look)", pixel: true,
  svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 21 21"><image href="data:image/png;base64,${PNG}" width="21" height="21" style="image-rendering:pixelated" image-rendering="optimizeSpeed"/></svg>` });

D.push({ id: "pix16", name: "16 px redraw", style: "Warm & Soft pixel art redrawn for 16 px: fewer, bigger pixels so the eyes and horns survive the taskbar", pixel: true,
  svg: grid(BODY16, HOUSE) });

D.push({ id: "bust16", name: "16 px bust", style: "Pixel close-up: head and shoulders fill the whole icon, biggest face at small sizes", pixel: true,
  svg: grid(BUST16, HOUSE) });

D.push({ id: "gilded", name: "Gilded tile", style: "The original sprite on a gold-framed tile, like the in-game Gilded UI cards", pixel: true,
  svg: `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 32 32" shape-rendering="crispEdges">
<rect x="1" y="1" width="30" height="30" fill="#5c3a16"/><rect x="2" y="2" width="28" height="28" fill="#e9be5c"/>
<rect x="3" y="3" width="26" height="26" fill="#a06d26"/><rect x="4" y="4" width="24" height="24" fill="#2b1d2a"/>
<rect x="4" y="4" width="24" height="1" fill="#3e2a3c"/><rect x="2" y="2" width="2" height="2" fill="#fff2b8"/><rect x="28" y="2" width="2" height="2" fill="#fff2b8"/>
<rect x="2" y="28" width="2" height="2" fill="#fff2b8"/><rect x="28" y="28" width="2" height="2" fill="#fff2b8"/>
<image href="data:image/png;base64,${PNG}" x="5" y="6" width="21" height="21" style="image-rendering:pixelated" image-rendering="optimizeSpeed"/></svg>` });

D.push({ id: "gameboy", name: "Handheld green", style: "Retro 4-shade green handheld palette, pixel art on a screen tile", pixel: true,
  svg: grid(BODY16.map(r => r), GB, `<rect width="16" height="16" fill="#d6dfae"/>`) });

D.push({ id: "sticker", name: "Bold sticker", style: "Flat vector, thick dark outline and a white die-cut sticker border",
  svg: svg(hunter({ outline: "#1d140e", body: "#8fd14f", dark: "#5a9a35", light: "#c6ee8a", brow: "#3a2416", eye: "#ffe94a",
    strap: "#6b3f22", buckle: "#e8c170", boot: "#3c3c44", mouth: "#1d140e", tusk: "#fff6dc" }, { ow: 5, sticker: "#ffffff", sw: 11 }), "") });

D.push({ id: "silhouette", name: "Minimal silhouette", style: "One dark shape on an amber disc, only the glowing eyes and tusks left",
  svg: svg(`<circle cx="32" cy="32" r="31" fill="#f0a830"/><circle cx="32" cy="32" r="31" fill="none" stroke="#b86a12" stroke-width="2"/>
<g transform="translate(32 33) scale(0.84) translate(-32 -32)">${SIL.map(d => `<path d="${d}" fill="#1d1410" stroke="#1d1410" stroke-width="1.5" stroke-linejoin="round"/>`).join("")}
<path d="M17,27 L30,31 L29,33 L18,30 Z" fill="#fff36b"/><path d="M47,27 L34,31 L35,33 L46,30 Z" fill="#fff36b"/>
<path d="${G0.tuskL}" fill="#f5ebd4"/><path d="${G0.tuskR}" fill="#f5ebd4"/></g>`) });

D.push({ id: "painterly", name: "Painterly", style: "Soft shaded vector: gradients, rim light, glowing eyes and a ground shadow",
  svg: svg(`<ellipse cx="32" cy="60" rx="21" ry="3.2" fill="#000" opacity="0.3"/>` +
    hunter({ outline: "#2b2a1c", body: "url(#pb)", dark: "url(#ps)", light: "#e3f0b0", brow: "#43301f", eye: "#fbff9a",
      strap: "url(#pst)", buckle: "#e7d3a4", boot: "#4a4a52", leg: "#5f7340", mouth: "#2d3520", tusk: "#fbf3e0", hornR: "#7f9450" }, { ow: 2 }) +
    `<circle cx="23" cy="32.5" r="6" fill="url(#pg)"/><circle cx="41" cy="32.5" r="6" fill="url(#pg)"/>
<path d="M14,20 L15.5,46" stroke="#f2ffd0" stroke-width="1.6" opacity="0.5" stroke-linecap="round"/>`,
    `<radialGradient id="pb" cx="0.35" cy="0.3" r="0.8"><stop offset="0" stop-color="#d4e69a"/><stop offset="0.55" stop-color="#93ad58"/><stop offset="1" stop-color="#4e6332"/></radialGradient>
<linearGradient id="ps" x1="0" x2="1"><stop offset="0" stop-color="#4e6332" stop-opacity="0"/><stop offset="1" stop-color="#3b4b26" stop-opacity="0.85"/></linearGradient>
<linearGradient id="pst" x1="0" x2="0" y1="0" y2="1"><stop offset="0" stop-color="#7a5236"/><stop offset="1" stop-color="#3f2a1c"/></linearGradient>
<radialGradient id="pg"><stop offset="0" stop-color="#fbff9a" stop-opacity="0.55"/><stop offset="1" stop-color="#fbff9a" stop-opacity="0"/></radialGradient>`) });

{
  const neon = (col, w, op) => SIL.map(d => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linejoin="round" opacity="${op}"/>`).join("");
  const line = (d, col, w) => [[w * 3, 0.2], [w * 1.8, 0.4], [w, 1]].map(([ww, op]) => `<path d="${d}" fill="none" stroke="${col}" stroke-width="${ww}" stroke-linecap="round" stroke-linejoin="round" opacity="${op}"/>`).join("");
  D.push({ id: "neon", name: "Neon sign", style: "Glowing tube outline on a dark rounded tile, arcade-night look",
    svg: svg(`<rect x="1" y="1" width="62" height="62" rx="12" fill="#150f22"/><g transform="translate(32 32) scale(0.86) translate(-32 -32)">` +
      SIL.map(d => `<path d="${d}" fill="#1c2a24" stroke="#1c2a24" stroke-width="1"/>`).join("") +
      neon("#4dff88", 6, 0.18) + neon("#4dff88", 3.5, 0.35) + neon("#b8ffc8", 1.6, 1) +
      line("M18,26 L29,29.5", "#ff5fd2", 1.6) + line("M46,26 L35,29.5", "#ff5fd2", 1.6) +
      `<circle cx="23" cy="33" r="5" fill="#fff36b" opacity="0.25"/><circle cx="41" cy="33" r="5" fill="#fff36b" opacity="0.25"/>
<ellipse cx="23" cy="33" rx="2.6" ry="1.8" fill="#fffbd0"/><ellipse cx="41" cy="33" rx="2.6" ry="1.8" fill="#fffbd0"/>` +
      line("M24,41.5 H40", "#4dff88", 1.4) + line("M13,39 L50,46", "#ffb347", 1.4) + `</g>`) });
}

D.push({ id: "chibi", name: "Chibi mascot", style: "Cute big-head cartoon with huge angry eyes: same Hunter, friendlier mascot",
  svg: svg(`<g stroke="#2a2418" stroke-width="2.6" stroke-linejoin="round" stroke-linecap="round">
<path d="M13,18 L6,4 L22,13 Z" fill="#c9e08e"/><path d="M51,18 L58,4 L42,13 Z" fill="#8fae5a"/>
<ellipse cx="24" cy="59" rx="6.5" ry="3" fill="#4a4a52"/><ellipse cx="40" cy="59" rx="6.5" ry="3" fill="#4a4a52"/>
<rect x="19" y="44" width="26" height="14" rx="5" fill="#9cbc62"/>
<rect x="8" y="10" width="48" height="38" rx="14" fill="#b4d276"/></g>
<path d="M44,12 Q55,14 55,26 L55,34 Q54,45 44,47 Z" fill="#8fae5a" opacity="0.7"/>
<path d="M14,14 Q20,11.5 34,11.5" stroke="#e6f6b8" stroke-width="2.4" fill="none" stroke-linecap="round"/>
<ellipse cx="22.5" cy="29" rx="7" ry="7.5" fill="#fff" stroke="#2a2418" stroke-width="2"/><ellipse cx="41.5" cy="29" rx="7" ry="7.5" fill="#fff" stroke="#2a2418" stroke-width="2"/>
<circle cx="24" cy="30.5" r="4" fill="#d9e83c"/><circle cx="40" cy="30.5" r="4" fill="#d9e83c"/>
<circle cx="24.5" cy="31" r="2" fill="#1d1410"/><circle cx="39.5" cy="31" r="2" fill="#1d1410"/>
<circle cx="25.6" cy="29.6" r="0.9" fill="#fff"/><circle cx="40.6" cy="29.6" r="0.9" fill="#fff"/>
<path d="M14,19 L30,24" stroke="#3a2416" stroke-width="4" stroke-linecap="round"/><path d="M50,19 L34,24" stroke="#3a2416" stroke-width="4" stroke-linecap="round"/>
<path d="M27,41 Q32,38.5 37,41" stroke="#2a2418" stroke-width="2" fill="none" stroke-linecap="round"/>
<path d="M27,41.3 L28.3,37.8 L29.6,40.4 Z" fill="#fff6dc"/><path d="M37,41.3 L35.7,37.8 L34.4,40.4 Z" fill="#fff6dc"/>
<path d="M20,47 L44,53" stroke="#6b3f22" stroke-width="3.4"/><rect x="30" y="48" width="4" height="4" fill="#e8c170" transform="rotate(14 32 50)"/>
<ellipse cx="15" cy="37" rx="3" ry="1.8" fill="#ff8f7a" opacity="0.45"/><ellipse cx="49" cy="37" rx="3" ry="1.8" fill="#ff8f7a" opacity="0.45"/>`) });

D.push({ id: "linocut", name: "Linocut stamp", style: "Two-colour carved print: red-brown ink on a cream disc, cut lines for shading",
  svg: svg(`<circle cx="32" cy="32" r="31" fill="#efe2c4"/><circle cx="32" cy="32" r="28.5" fill="none" stroke="#8f2a1d" stroke-width="2"/>
<g transform="translate(32 33) scale(0.78) translate(-32 -32)">${SIL.map(d => `<path d="${d}" fill="#8f2a1d" stroke="#8f2a1d" stroke-width="2" stroke-linejoin="round"/>`).join("")}
<g stroke="#efe2c4" stroke-linecap="round" fill="none">
<path d="M17,26.5 L29,29.5" stroke-width="1.4"/><path d="M47,26.5 L35,29.5" stroke-width="1.4"/>
<path d="M44,20 L49,24 M44,26 L49,30 M44,32 L48.5,36 M44,47 L48,50" stroke-width="1.1"/>
<path d="M13,37 L51,44 M13,44 L50,51" stroke-width="1.3"/>
<path d="M23,41.5 H41" stroke-width="1.8"/></g>
<path d="M18.5,31 L28.5,33.5 L26,35 L19.5,33.5 Z" fill="#efe2c4"/><path d="M45.5,31 L35.5,33.5 L38,35 L44.5,33.5 Z" fill="#efe2c4"/>
<path d="M24.5,41 L27,41 L25.7,37 Z M37,41 L39.5,41 L38.3,37 Z" fill="#efe2c4"/></g>`) });

D.push({ id: "shield", name: "Gilded crest", style: "Heraldic gold shield with the Hunter's head, matching the ornate in-game frames",
  svg: svg(`<path d="M7,6 H57 V29 C57,46 45,55 32,61 C19,55 7,46 7,29 Z" fill="#33192a" stroke="url(#sg)" stroke-width="4.5" stroke-linejoin="round"/>
<path d="M10.5,9.5 H53.5 V29 C53.5,43.5 43,51.5 32,57" fill="none" stroke="#5a2e45" stroke-width="1.2"/>
<clipPath id="sc"><path d="M9,8 H55 V29 C55,45 44,53.5 32,59 C20,53.5 9,45 9,29 Z"/></clipPath>
<g clip-path="url(#sc)"><g transform="translate(32 20) scale(0.92) translate(-32 -14)">` +
    hunter({ outline: "#1d140e", body: "#9dbb5f", dark: "#647a3c", light: "#d6ea9e", brow: "#3a2416", eye: "#ffe94a",
      strap: "#5a3420", buckle: "#f0cd72", boot: "#3c3c44", mouth: "#1d140e", tusk: "#fff6dc" }, { ow: 2.5 }) +
    `</g></g><circle cx="32" cy="6" r="4" fill="#c23b3b" stroke="#f6d77a" stroke-width="1.8"/><circle cx="31" cy="5" r="1.1" fill="#ffb3a8"/>`,
    `<linearGradient id="sg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#fff0a8"/><stop offset="0.45" stop-color="#e3b44e"/><stop offset="1" stop-color="#8a5a1c"/></linearGradient>`) });

D.push({ id: "apptile", name: "App tile", style: "Modern rounded app icon: face close-up on a teal gradient with a long shadow",
  svg: svg(`<clipPath id="tc"><rect x="2" y="2" width="60" height="60" rx="14"/></clipPath>
<rect x="2" y="2" width="60" height="60" rx="14" fill="url(#tg)"/>
<g clip-path="url(#tc)"><path d="M54,12 L80,38 L80,90 L30,90 L10,70 L12,40 Z" fill="#0d3c4c" opacity="0.35"/>
<g transform="translate(32 36) scale(1.18) translate(-32 -30)">` +
    hunter({ outline: "#1b2a16", body: "#a6d066", dark: "#6e9a3e", light: "#dcf3a8", brow: "#2f2216", eye: "#fff35a",
      strap: "#704526", buckle: "#f2d27e", boot: "#2f3238", mouth: "#1b2a16", tusk: "#ffffff" }, { ow: 2.5 }) +
    `</g></g><rect x="2" y="2" width="60" height="60" rx="14" fill="none" stroke="#ffffff" stroke-opacity="0.25" stroke-width="1"/>`,
    `<linearGradient id="tg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#36c2a8"/><stop offset="1" stop-color="#1a5f86"/></linearGradient>`) });

// ---------- round 2 (jan): cute ones ----------
D.push({ id: "plushie", name: "Plushie", style: "Stuffed-toy Hunter: felt horns, button eyes, stitched seams and a belly patch", group: "cute",
  svg: svg(`<ellipse cx="32" cy="61" rx="20" ry="2.6" fill="#000" opacity="0.25"/>
<g stroke="#5e7a3c" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round">
<path d="M14,18 Q8,10 9,4 Q16,7 22,13 Z" fill="#c7e39a"/><path d="M50,18 Q56,10 55,4 Q48,7 42,13 Z" fill="#a9cf7a"/>
<ellipse cx="22" cy="56" rx="8" ry="5" fill="#8fb862"/><ellipse cx="42" cy="56" rx="8" ry="5" fill="#8fb862"/>
<rect x="9" y="12" width="46" height="42" rx="14" fill="#a9cf7a"/></g>
<rect x="13.5" y="16" width="37" height="33.5" rx="10" fill="none" stroke="#6f9447" stroke-width="1.2" stroke-dasharray="2 2"/>
<path d="M45,14 Q55,16 54,30 L53,46 Q50,53 42,53" fill="none" stroke="#8fb862" stroke-width="4" opacity="0.6"/>
<rect x="37" y="40" width="10" height="8.5" rx="2" fill="#f2b8c6" stroke="#b06a7d" stroke-width="1.2"/>
<path d="M38.5,41.5 l2,2 m0,-2 l-2,2 M43.5,45 l2,2 m0,-2 l-2,2" stroke="#b06a7d" stroke-width="0.9"/>
<circle cx="23" cy="30" r="4.4" fill="#2a1d24" stroke="#4a3640" stroke-width="1.2"/><circle cx="41" cy="30" r="4.4" fill="#2a1d24" stroke="#4a3640" stroke-width="1.2"/>
<path d="M21.3,28.3 l3.4,3.4 m0,-3.4 l-3.4,3.4 M39.3,28.3 l3.4,3.4 m0,-3.4 l-3.4,3.4" stroke="#8a7480" stroke-width="0.9"/>
<circle cx="21.6" cy="28.2" r="1.1" fill="#fff" opacity="0.8"/><circle cx="39.6" cy="28.2" r="1.1" fill="#fff" opacity="0.8"/>
<path d="M17,22.5 L27,24.5" stroke="#6b4a33" stroke-width="3.2" stroke-linecap="round"/><path d="M47,22.5 L37,24.5" stroke="#6b4a33" stroke-width="3.2" stroke-linecap="round"/>
<path d="M27.5,41 Q32,38 36.5,41" fill="none" stroke="#2a1d24" stroke-width="2" stroke-linecap="round"/>
<path d="M27.6,40.6 L28.6,37.4 L30,39.6 Z M36.4,40.6 L35.4,37.4 L34,39.6 Z" fill="#fffaf0"/>
<ellipse cx="16" cy="37" rx="3" ry="1.8" fill="#f29aa8" opacity="0.6"/><ellipse cx="48" cy="37" rx="3" ry="1.8" fill="#f29aa8" opacity="0.6"/>
<path d="M54.5,36 L60,34 L61,41 L55.5,42 Z" fill="#e8584c" stroke="#9c3328" stroke-width="1"/><circle cx="58.6" cy="36.6" r="0.9" fill="#fff"/>`) });

D.push({ id: "blob", name: "Kawaii blob", style: "Round mint blob with tiny horns, sparkly eyes, blush and one little fang", group: "cute",
  svg: svg(`<g stroke="#3b2d2a" stroke-width="2.5" stroke-linejoin="round" stroke-linecap="round">
<path d="M16,25 L11,11 L24,19 Z" fill="#e8f7d6"/><path d="M48,25 L53,11 L40,19 Z" fill="#d3eec0"/>
<ellipse cx="22" cy="58" rx="6" ry="3.4" fill="#9fd187"/><ellipse cx="42" cy="58" rx="6" ry="3.4" fill="#9fd187"/>
<ellipse cx="32" cy="38" rx="26" ry="21" fill="#bfe8a4"/></g>
<ellipse cx="32" cy="46" rx="14" ry="9.5" fill="#e3f6d2"/>
<path d="M14,30 Q18,21 30,18.5" fill="none" stroke="#f2fbe9" stroke-width="2.4" stroke-linecap="round"/>
<ellipse cx="23" cy="35" rx="4.6" ry="5.6" fill="#2b1e2a"/><ellipse cx="41" cy="35" rx="4.6" ry="5.6" fill="#2b1e2a"/>
<circle cx="24.6" cy="33" r="1.9" fill="#fff"/><circle cx="42.6" cy="33" r="1.9" fill="#fff"/>
<circle cx="21.8" cy="37.6" r="0.9" fill="#fff"/><circle cx="39.8" cy="37.6" r="0.9" fill="#fff"/>
<path d="M17.5,26.5 L25.5,28.5 M46.5,26.5 L38.5,28.5" stroke="#3b2d2a" stroke-width="2.2" stroke-linecap="round"/>
<ellipse cx="15" cy="42" rx="3.6" ry="2.2" fill="#ff9fb0" opacity="0.75"/><ellipse cx="49" cy="42" rx="3.6" ry="2.2" fill="#ff9fb0" opacity="0.75"/>
<path d="M28.5,41.5 Q30.25,43.6 32,41.5 Q33.75,43.6 35.5,41.5" fill="none" stroke="#3b2d2a" stroke-width="1.8" stroke-linecap="round"/>
<path d="M33.2,42.4 L35.2,42.2 L34.3,44.8 Z" fill="#fff" stroke="#3b2d2a" stroke-width="0.6"/>
<path d="M55,6 l1.4,3.4 3.4,1.4 -3.4,1.4 -1.4,3.4 -1.4,-3.4 -3.4,-1.4 3.4,-1.4 Z" fill="#ffd166"/>
<path d="M8,48 l0.9,2.1 2.1,0.9 -2.1,0.9 -0.9,2.1 -0.9,-2.1 -2.1,-0.9 2.1,-0.9 Z" fill="#ffd166"/>`) });

D.push({ id: "cutepix", name: "Cute 16 px", style: "Pixel art for 16 px with big shiny eyes, blush and a tiny fang", pixel: true, group: "cute",
  svg: grid([
    "................",
    ".oo..........oo.",
    ".oHo........oDo.",
    ".oHLoooooooooDo.",
    ".oLHHHHHHHHHHMo.",
    ".oLMMMMMMMMMMMo.",
    ".oLMooMMMMooMMo.",
    ".oLMoWMMMMoWMMo.",
    ".oLMooMMMMooMMo.",
    ".oLPPMMmmMMPPMo.",
    ".oLMMMMMTMMMMMo.",
    ".oLMMMMMMMMMMDo.",
    "..oLMMMMMMMMDo..",
    "...oMMooooMMo...",
    "...oGGo..oGGo...",
    "...oooo..oooo...",
  ], Object.assign({}, HOUSE, { M: "#aac86e", W: "#ffffff", P: "#f0a0a8", m: "#2a2418" })) });

// ---------- round 2 (jan): chud ones ----------
const CHUDC = { outline: "#1d140e", body: "#93b85a", dark: "#5f7d36", light: "#c6e08e", boot: "#3c3c44", strap: "#5a3420", buckle: "#e8c170" };
const tusks = `<path d="${G0.tuskL}" fill="#fff6dc" stroke="#1d140e" stroke-width="0.6"/><path d="${G0.tuskR}" fill="#fff6dc" stroke="#1d140e" stroke-width="0.6"/>`;

D.push({ id: "chud", name: "Chud Hunter", style: "Beanie, unibrow, scraggly beard and a permanent scowl", group: "chud",
  svg: svg(hunter(CHUDC, { ow: 3, noFace: true, noStrap: true }) +
    `<path d="M17,15.5 Q32,1 47,15.5 Z" fill="#3d4450" stroke="#1d140e" stroke-width="2" stroke-linejoin="round"/>
<rect x="15" y="12" width="34" height="5.5" rx="2" fill="#2b3038" stroke="#1d140e" stroke-width="1.5"/><circle cx="32" cy="5" r="2.6" fill="#c0463a" stroke="#1d140e" stroke-width="1.2"/>
<path d="M16,24 L30,28.5 L34,28.5 L48,24 L48,28.5 L34,32 L30,32 L16,28.5 Z" fill="#2e1f14"/>
<ellipse cx="23" cy="33.5" rx="3" ry="1.1" fill="#ffe94a"/><ellipse cx="41" cy="33.5" rx="3" ry="1.1" fill="#ffe94a"/>
<path d="M20,36 Q23,37.5 26,36 M38,36 Q41,37.5 44,36" fill="none" stroke="#4f6a2b" stroke-width="1"/>
<path d="M13.5,35 L20,37.5 L26,40 H38 L44,37.5 L50.5,35 L49.5,46 L45,52.5 L40,50 L36.5,55.5 L32,51.5 L27.5,55.5 L24,50 L19,52.5 L14.5,46 Z" fill="#4a2e1c" stroke="#1d140e" stroke-width="1.4" stroke-linejoin="round"/>
<path d="M19,42 L21,47 M24,43 L25,49 M40,43 L39,49 M45,42 L43,47 M30,47 L31,51 M34,47 L33,51" stroke="#6e4a30" stroke-width="1"/>
<path d="M26.5,44 Q32,40.5 37.5,44" fill="none" stroke="#1d140e" stroke-width="2" stroke-linecap="round"/>` + tusks) });

D.push({ id: "shades", name: "Shades chud", style: "Wraparound shades, goatee, smug grin and a gold chain on a red disc", group: "chud",
  svg: svg(`<circle cx="32" cy="32" r="31" fill="#c8402f"/><circle cx="32" cy="32" r="29" fill="none" stroke="#8c2a1f" stroke-width="2"/>
<g transform="translate(32 33) scale(0.84) translate(-32 -32)">` + hunter(CHUDC, { ow: 3.5, noFace: true, noStrap: true }) +
    `<path d="M13,25 H51 L49,34 Q42,37.5 36,32.5 H28 Q22,37.5 15,34 Z" fill="#141217" stroke="#1d140e" stroke-width="1.5" stroke-linejoin="round"/>
<path d="M17,27.5 L23,27.5 M40,27.5 L44,27.5" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" opacity="0.85"/>
<path d="M24,41.5 Q33,45 41,39" fill="none" stroke="#1d140e" stroke-width="2.2" stroke-linecap="round"/>
<path d="M37,41.5 L39.5,40.3 L39.2,36.2 Z" fill="#fff6dc" stroke="#1d140e" stroke-width="0.6"/>
<path d="M28,45 H36 L34.5,51 H29.5 Z" fill="#4a2e1c" stroke="#1d140e" stroke-width="1.2" stroke-linejoin="round"/>
<path d="M16,46 Q32,57 48,46" fill="none" stroke="#f2c94c" stroke-width="2.6" stroke-dasharray="2.2 1.2"/>
<circle cx="32" cy="52" r="2.6" fill="#f2c94c" stroke="#8a6a1c" stroke-width="1"/></g>`) });

D.push({ id: "paint", name: "MS-paint chud", style: "Deliberately crude, wobbly-mouse meme drawing: unibrow, tired eyes, scribble beard, grey hoodie", group: "chud",
  svg: svg(`<rect x="2" y="2" width="60" height="60" rx="4" fill="#ffffff" stroke="#c9c9c9" stroke-width="1.5"/>
<path d="M14,51 L9,62 H55 L50,50 Z" fill="#7a7a7a" stroke="#000" stroke-width="2" stroke-linejoin="round"/>
<path d="M12,17 L7,5 L20,13 C28,11.5 36,14.5 44,12.5 L57,5 L52,17.5 C54,28 51,40 50.5,50.5 C40,53.5 24,54 14,51.5 C13,40 10,28 12,17 Z" fill="#a3d36b" stroke="#000" stroke-width="2.2" stroke-linejoin="round"/>
<path d="M16.5,26 L24,28.3 L31,29.2 L33.5,29 L40.5,27.8 L47.5,24.6" fill="none" stroke="#000" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="23.5" cy="32.2" r="1.4"/><circle cx="40.5" cy="31.8" r="1.4"/>
<path d="M20,35.2 Q23.5,36.8 27,35 M37,34.8 Q40.5,36.6 44,34.6" fill="none" stroke="#000" stroke-width="0.9"/>
<path d="M32,32.5 L29.8,38.5 L33.4,38.6" fill="none" stroke="#000" stroke-width="1.1" stroke-linejoin="round"/>
<path d="M14,40 L17,47.5 L19,41 L22,49.5 L25,42.5 L28,51.5 L31,44.5 L34,52 L37,44.5 L40,50.5 L43,42.5 L46,48.5 L49.5,40" fill="none" stroke="#3b2a1e" stroke-width="1.8" stroke-linejoin="round"/>
<path d="M26,44 Q32,40.6 38.4,43.8" fill="none" stroke="#000" stroke-width="1.8" stroke-linecap="round"/>
<path d="M25.5,43.6 L27.4,43 L26.1,39.8 Z M38.6,43.4 L36.8,42.9 L38,39.6 Z" fill="#fff" stroke="#000" stroke-width="0.8"/>`) });

root.HUNTER_ICONS = D;
if (typeof module !== "undefined") module.exports = D;
})(typeof window !== "undefined" ? window : globalThis);
