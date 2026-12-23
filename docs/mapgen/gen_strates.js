// Village : générateur de cartes à flanc de montagne, et sa note stratégique.
// Pur JavaScript, sans DOM : tourne dans la page comme dans Node (module.exports).
(function (root) {
'use strict';

// ---------- hasard et bruit ----------
function mulberry32(a) {
  return function () {
    a |= 0; a = a + 0x6D2B79F5 | 0;
    let t = Math.imul(a ^ a >>> 15, 1 | a);
    t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t;
    return ((t ^ t >>> 14) >>> 0) / 4294967296;
  };
}
function hashSeed(s) {
  if (typeof s === 'number' && isFinite(s)) return s >>> 0;
  let h = 2166136261;
  for (const ch of String(s)) { h ^= ch.charCodeAt(0); h = Math.imul(h, 16777619); }
  return h >>> 0;
}
function makeNoise(rand) {
  const p = []; for (let i = 0; i < 256; i++) p.push(i);
  for (let i = 255; i > 0; i--) { const j = Math.floor(rand() * (i + 1)); const t = p[i]; p[i] = p[j]; p[j] = t; }
  const perm = new Uint16Array(512); for (let i = 0; i < 512; i++) perm[i] = p[i & 255];
  const gx = new Float32Array(256), gy = new Float32Array(256);
  for (let i = 0; i < 256; i++) { const a = rand() * Math.PI * 2; gx[i] = Math.cos(a); gy[i] = Math.sin(a); }
  const fade = t => t * t * t * (t * (t * 6 - 15) + 10);
  return function (x, y) {
    const xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi;
    const X = xi & 255, Y = yi & 255;
    const g = (ix, iy, dx, dy) => { const k = perm[ix + perm[iy]]; return gx[k] * dx + gy[k] * dy; };
    const n00 = g(X, Y, xf, yf), n10 = g(X + 1, Y, xf - 1, yf), n01 = g(X, Y + 1, xf, yf - 1), n11 = g(X + 1, Y + 1, xf - 1, yf - 1);
    const u = fade(xf), v = fade(yf);
    const a = n00 + (n10 - n00) * u, b = n01 + (n11 - n01) * u;
    return (a + (b - a) * v) * 1.41;
  };
}
function fbm(n, x, y, oct) {
  let s = 0, a = 1, f = 1, t = 0;
  for (let i = 0; i < oct; i++) { s += a * n(x * f, y * f); t += a; a *= 0.5; f *= 2.03; }
  return s / t;
}
const clamp = (v, a, b) => v < a ? a : v > b ? b : v;
const smooth = (a, b, x) => { const t = clamp((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); };
// 1 dans [lo, hi], puis descend jusqu'à 0 à « soft » de distance
const band = (x, lo, hi, soft) => x < lo ? clamp(1 - (lo - x) / soft, 0, 1) : x > hi ? clamp(1 - (x - hi) / soft, 0, 1) : 1;

// ---------- constantes ----------
const B = { MEADOW: 0, FOREST: 1, DEEP: 2, ROCK: 3, WATER: 4, FIELD: 5, VILLAGE: 6, ALPAGE: 7, MARSH: 8 };
const SPEED = [0.8, 0.62, 0.45, 0, 0, 0.75, 1.0, 0.75, 0.4]; // cases par seconde hors chemin
const CELL_M = 5;        // une case = 5 m
const DEF = { W: 160, H: 136, forest: 0.88, deep: 0.45, relief: 1.0, village: 1.0, mountain: 0.5, cliffs: 1.0, houseSpacing: 1.0,
  scale: 1.0, center: 1.0, height: 1.0, strata: 0, strataStep: 9, ridges: 0, naturalPosts: 0, postNearMin: 0.12, postFarMin: 0.2, postFar2Min: 0.15, spread: 0, uphill: -1, glades: 0, nearForestMax: 0.5, forestStart: 8, forestFull: 24, workMin: 32, workMax: 58,
  fieldsMin: 30, fieldsMax: 40, walnutMin: 32, walnutMax: 44, farMin: 56, farMax: 70,
  homesCenter: 3, homesHamlet: 3, homesIsolated: 2, lanterns: 12, lanternGap: 6, farPosts: 2, postEye: 6, farPostEye: 22,
  roadSpeed: 5, roundMin: 150, roundMax: 240, legMin: 50, loops: 0, cliffWidth: 0.14 };

const METIERS = [
  { id: 'bucheron', nom: 'Bûcheron', color: '#f0892b', s1: ['coupeA', 'coupeB'], s2: ['lisiere'], s3: 'bucher' },
  { id: 'chasseur', nom: 'Chasseur', color: '#e2463f', s1: ['piegesA', 'piegesB'], s2: ['lisiere'], s3: 'garde' },
  { id: 'mineur', nom: 'Mineur', color: '#8f72e6', s1: ['mine', 'galerie'], s2: ['carreau'], s3: 'forge' },
  { id: 'allumeur', nom: 'Allumeur', color: '#e8b51c', s1: ['noyeraie', 'noyers'], s2: ['moulin'], s3: 'place' },
  { id: 'pecheur', nom: 'Pêcheur', color: '#1db3a5', s1: ['lac', 'etang'], s2: ['nassesBas', 'nassesHaut'], s3: 'garde' },
  { id: 'fermier', nom: 'Fermier', color: '#86bf2f', s1: ['champA', 'champB'], s2: ['moulin'], s3: 'garde' },
];

const CRITERES = [
  { id: 'foret', nom: 'Forêt', w: 1.0, cible: '78 à 90 % de forêt, dont 38 à 52 % de forêt profonde, en au moins 4 taches' },
  { id: 'degrade', nom: 'Forêt en dégradé', w: 1.2, cible: 'clairsemée près du village (15 à 50 %), dense plus loin (70 à 92 %), presque fermée au loin (88 à 99 %)' },
  { id: 'clairieres', nom: 'Clairières', w: 0.8, cible: '2 à 4 petites plaines au milieu de la forêt, dont une très reculée' },
  { id: 'relief', nom: 'Relief', w: 1.0, cible: 'au moins 50 m entre le lac et la mine, village sur une terrasse plate, 6 structures ou plus' },
  { id: 'angles', nom: 'Angles morts', w: 1.0, cible: 'depuis la place, 55 à 85 % des alentours restent cachés par le relief ou la forêt' },
  { id: 'rondes', nom: 'Rondes justes', w: 1.5, cible: 'chaque ronde entre 2 min 30 et 4 min de marche, écarts faibles' },
  { id: 'isolement', nom: 'Premières étapes isolées', w: 1.2, cible: 'éloignées entre elles, au moins 4 sur 6 invisibles depuis la place' },
  { id: 'sombre', nom: 'Zones sombres de jour', w: 0.8, cible: '2 ou 3 premières étapes en forêt profonde ou à la mine' },
  { id: 'traversee', nom: 'Grandes forêts à traverser', w: 1.3, cible: 'pour rejoindre son premier lieu de travail : au moins 50 s de marche, surtout en forêt. Le loup a du répit' },
  { id: 'carrefours', nom: 'Carrefours', w: 1.0, cible: 'au moins 5 paires de rondes qui partagent un bout de chemin' },
  { id: 'guet', nom: 'Postes de guet', w: 1.0, cible: 'un poste près du village qui voit peu, deux tours reculées et menacées qui voient plus loin' },
  { id: 'lanternes', nom: 'Lanternes', w: 0.6, cible: '12 lanternes éclairent le centre, les maisons isolées restent dans le noir' },
  { id: 'prison', nom: 'Prison visible', w: 0.4, cible: 'on voit la prison depuis la place' },
  { id: 'maisons', nom: 'Maisons dispersées', w: 1.0, cible: 'au moins 40 m entre voisins en moyenne, un hameau, des maisons isolées, la moitié en vue d’un voisin' },
];

// ---------- tas binaire pour A* ----------
function Heap(n) { this.k = new Int32Array(n + 1); this.p = new Float64Array(n + 1); this.n = 0; }
Heap.prototype.push = function (k, p) {
  let i = ++this.n; this.k[i] = k; this.p[i] = p;
  while (i > 1) { const j = i >> 1; if (this.p[j] <= this.p[i]) break; this.sw(i, j); i = j; }
};
Heap.prototype.pop = function () {
  const top = this.k[1]; this.k[1] = this.k[this.n]; this.p[1] = this.p[this.n]; this.n--;
  let i = 1;
  for (;;) { const l = i * 2, r = l + 1; let m = i;
    if (l <= this.n && this.p[l] < this.p[m]) m = l;
    if (r <= this.n && this.p[r] < this.p[m]) m = r;
    if (m === i) break; this.sw(i, m); i = m; }
  return top;
};
Heap.prototype.sw = function (a, b) { const k = this.k[a], p = this.p[a]; this.k[a] = this.k[b]; this.p[a] = this.p[b]; this.k[b] = k; this.p[b] = p; };

const DIRS = [[1, 0, 1], [-1, 0, 1], [0, 1, 1], [0, -1, 1], [1, 1, Math.SQRT2], [1, -1, Math.SQRT2], [-1, 1, Math.SQRT2], [-1, -1, Math.SQRT2]];

// ---------- génération ----------
function generate(seedIn, optsIn) {
  const o = Object.assign({}, DEF, optsIn || {});
  const seed = hashSeed(seedIn);
  const rand = mulberry32(seed);
  const W = o.W, H = o.H, N = W * H;
  // K rapproche tous les lieux, Q leur taille ; KC ne touche que le centre du village
  const K = o.scale, Q = Math.sqrt(K), KC = o.center;
  const far = r => K * (o.workMin + (r - 32) * (o.workMax - o.workMin) / 26);
  const nA = makeNoise(rand), nB = makeNoise(rand), nC = makeNoise(rand), nD = makeNoise(rand);
  const id = (x, y) => y * W + x;
  const inB = (x, y) => x >= 0 && y >= 0 && x < W && y < H;
  const rr = (a, b) => a + (b - a) * rand();

  // axe de la pente : on monte vers u (vers le haut de la carte, un peu de biais)
  const ang = -Math.PI / 2 + rr(-0.55, 0.55);
  const ux = Math.cos(ang), uy = Math.sin(ang);
  const vx = -uy, vy = ux;                              // perpendiculaire
  const side = rand() < 0.5 ? 1 : -1;                   // côté de la forêt autour du village
  const cx = Math.round(W / 2 + (rr(-6, 6) + ux * 8 * o.uphill) * K), cy = Math.round(H / 2 + (rr(-4, 4) + uy * 10 * o.uphill) * K);
  const relOf = (x, y) => ((x - cx) * ux + (y - cy) * uy) / (54 * K);
  const latOf = (x, y) => ((x - cx) * vx + (y - cy) * vy) / (44 * K);

  // --- hauteur (0..1) puis mètres ---
  const h = new Float32Array(N);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const rel = relOf(x, y), lat = latOf(x, y);
    // éperons qui descendent la pente : bruit étiré le long de la pente
    const sx = (x - cx) * vx + (y - cy) * vy, sy = (x - cx) * ux + (y - cy) * uy;
    const ridge = 1 - Math.abs(fbm(nB, sx / (13 * K), sy / (34 * K), 3));
    let v = 0.40 + 0.27 * rel + 0.30 * o.mountain * smooth(0.45, 1.35, rel);
    v += o.relief * (0.085 * fbm(nA, x / (26 * K), y / (26 * K), 4) + 0.075 * (ridge - 0.55) * smooth(-0.9, 0.4, rel));
    v -= 0.05 * smooth(-0.4, -1.4, rel) * (1 - 0.5 * Math.abs(lat)); // fond de vallée plus doux
    h[id(x, y)] = v;
  }
  // terrasse du village
  const hc = h[id(cx, cy)];
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const d = Math.hypot(x - cx, y - cy), t = Math.exp(-(d * d) / (2 * 10.5 * 10.5 * o.village * o.village * KC * KC));
    h[id(x, y)] = h[id(x, y)] * (1 - 0.96 * t) + hc * 0.96 * t;
  }

  const rockLine = 1.05 - 0.25 * o.mountain;
  // --- strates : des plateaux étagés qui descendent de la montagne, séparés par des à-pics ---
  if (o.strata > 0) {
    const st = o.strataStep / (120 * o.relief * o.height), base = h[id(cx, cy)] - st * 0.5; // le village est au milieu d'une strate
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = id(x, y), v = (h[i] - base) / st + 0.22 * nC(x / (9 * Q) + 3, y / (9 * Q) + 5), f = Math.floor(v), t = v - f;
      const flat = base + st * (f + 0.18 * t + 0.82 * smooth(1 - o.cliffWidth, 1, t));   // dessus en pente douce, puis la marche
      h[i] = h[i] + (flat - h[i]) * o.strata;
    }
  }
  // --- crêtes : des murs de roche qui traversent la vallée, percés de passages ---
  const wall = new Uint8Array(N), crests = [];
  for (let k = 0, tries = 0; k < o.ridges && tries < 80; tries++) {
    const a = rand() * Math.PI * 2, r0 = rr(15, 24) * K, len = rr(28, 44) * K, bend = rr(-0.5, 0.5);
    if (crests.some(c => { let d = Math.abs(c.a - a) % (2 * Math.PI); d = Math.min(d, 2 * Math.PI - d); return d < 0.8; })) continue;
    const x1 = cx + Math.cos(a) * r0, y1 = cy + Math.sin(a) * r0;
    if (relOf(x1 + Math.cos(a) * len, y1 + Math.sin(a) * len) > rockLine + 0.1) continue;
    const hgt = rr(9, 15), gap = rr(0.35, 0.65), line = [];
    for (let q = 0; q <= len; q += 0.5) {
      const b = a + bend * q / len + 0.35 * nB(q / 9 + k * 7, 3.3), px = x1 + Math.cos(b) * q, py = y1 + Math.sin(b) * q;
      if (px < 0 || py < 0 || px > W - 1 || py > H - 1) break;
      line.push([px, py]);
      if (Math.abs(q / len - gap) * len < 2.2) continue;               // le passage
      const w = 1.1 + 0.5 * nA(q / 5, k * 3);
      for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) { const nx = Math.round(px) + dx, ny = Math.round(py) + dy; if (inB(nx, ny) && Math.hypot(nx - px, ny - py) <= w) wall[id(nx, ny)] = 1; }
    }
    crests.push({ a, hgt, line, gap }); k++;
  }
  // --- structures : mini-falaises, plateaux rocheux, creux (des meshes dans Godot) ---
  const structures = crests.map(c => ({ type: 'crete', x: c.line[0][0], y: c.line[0][1], hauteur_m: c.hgt, passage: c.gap, ligne: c.line.filter((_, q) => q % 6 === 0).map(p => p.map(v => Math.round(v * 10) / 10)) }));
  const M2H = 1 / (120 * o.relief * o.height);       // mètres -> unités de hauteur
  const nStruct = Math.round(rr(7, 11) * (o.cliffs == null ? 1 : o.cliffs));
  for (let k = 0, tries = 0; k < nStruct && tries < 200; tries++) {
    const r = (Math.sqrt(rand()) * 54 + 12) * K, a = rand() * Math.PI * 2;
    const x0 = cx + Math.cos(a) * r, y0 = cy + Math.sin(a) * r;
    if (x0 < 4 || y0 < 4 || x0 > W - 5 || y0 > H - 5) continue;
    if (structures.some(s => Math.hypot(s.x - x0, s.y - y0) < 9 * Q)) continue;
    if (relOf(x0, y0) > rockLine - 0.2) continue; // pas dans la roche du mont
    const roll = rand();
    if (roll < 0.5) {
      // marche : une falaise en travers de la pente, le haut côté montagne
      const len = rr(7, 16) * Q, hgt = rr(4, 9), ta = Math.atan2(vy, vx) + rr(-0.5, 0.5);
      const tx = Math.cos(ta), ty = Math.sin(ta), nx = -ty, ny = tx; // normale
      const sgn = (nx * ux + ny * uy) > 0 ? 1 : -1;
      for (let y = Math.max(0, Math.floor(y0 - len)); y < Math.min(H, y0 + len); y++) for (let x = Math.max(0, Math.floor(x0 - len)); x < Math.min(W, x0 + len); x++) {
        const along = (x - x0) * tx + (y - y0) * ty, across = ((x - x0) * nx + (y - y0) * ny) * sgn;
        const fall = smooth(len, len * 0.6, Math.abs(along));
        if (fall <= 0) continue;
        const step = clamp(across / 0.9 + 0.5, 0, 1) * smooth(-0.2, 1, 1 - Math.max(0, across - 6) / 10);
        h[id(x, y)] += hgt * M2H * fall * step - hgt * M2H * fall * 0.5;
      }
      structures.push({ type: 'falaise', x: x0, y: y0, angle: ta, longueur: len, hauteur_m: hgt });
    } else if (roll < 0.78) {
      // plateau rocheux : un dessus plat, des bords à pic
      const rad = rr(2.6, 4.8) * Q, hgt = rr(5, 11);
      for (let y = Math.floor(y0 - rad - 2); y <= y0 + rad + 2; y++) for (let x = Math.floor(x0 - rad - 2); x <= x0 + rad + 2; x++) {
        if (!inB(x, y)) continue;
        const d = Math.hypot(x - x0, y - y0) / (rad * (1 + 0.25 * nC(x / 3 + k, y / 3)));
        h[id(x, y)] += hgt * M2H * smooth(1.08, 0.9, d);
      }
      structures.push({ type: 'plateau', x: x0, y: y0, rayon: rad, hauteur_m: hgt });
    } else {
      // creux : un fond plus bas, d'où on ne voit pas le village et où on n'est pas vu
      const rad = rr(3.5, 6) * Q, dep = rr(5, 9);
      for (let y = Math.floor(y0 - rad - 2); y <= y0 + rad + 2; y++) for (let x = Math.floor(x0 - rad - 2); x <= x0 + rad + 2; x++) {
        if (!inB(x, y)) continue;
        const d = Math.hypot(x - x0, y - y0) / (rad * (1 + 0.2 * nC(x / 3, y / 3 + k)));
        h[id(x, y)] -= dep * M2H * smooth(1.1, 0.75, d);
      }
      structures.push({ type: 'creux', x: x0, y: y0, rayon: rad, profondeur_m: dep });
    }
    k++;
  }

  // --- lac au fond de la vallée ---
  const lakeR = rr(8.5, 12) * K;
  const lkx = Math.round(cx - ux * rr(40, 48) * K + vx * -side * rr(6, 18) * K), lky = Math.round(cy - uy * rr(40, 48) * K + vy * -side * rr(6, 18) * K);
  const water = new Uint8Array(N); // 1 lac, 2 rivière, 3 étang
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const d = Math.hypot(x - lkx, y - lky);
    const a = Math.atan2(y - lky, x - lkx);
    const r = lakeR * (1 + 0.28 * nC(Math.cos(a) * 1.3 + 7, Math.sin(a) * 1.3 + 7));
    const i = id(x, y);
    h[i] -= 0.10 * Math.exp(-(d * d) / (2 * (lakeR * 1.8) ** 2));
    if (d < r) water[i] = 1;
  }
  let lakeLevel = 1e9;
  for (let i = 0; i < N; i++) if (water[i] === 1) lakeLevel = Math.min(lakeLevel, h[i]);
  for (let i = 0; i < N; i++) if (water[i] === 1) h[i] = lakeLevel;

  // --- rivière : de la source sous la mine jusqu'au lac ---
  const srcLat = side * rr(0.45, 0.9);
  let sx0 = Math.round(cx + ux * 42 * K * rr(0.72, 0.85) + vx * 34 * K * srcLat * 0.55), sy0 = Math.round(cy + uy * 42 * K * rr(0.72, 0.85) + vy * 34 * K * srcLat * 0.55);
  sx0 = clamp(sx0, 3, W - 4); sy0 = clamp(sy0, 3, H - 4);
  const wallH = (crests.length ? crests.reduce((m, c) => m + c.hgt, 0) / crests.length : 0) * M2H;
  const river = (function () {
    const g = new Float64Array(N).fill(Infinity), from = new Int32Array(N).fill(-1), hp = new Heap(N * 8);
    const s = id(sx0, sy0); g[s] = 0; hp.push(s, 0);
    while (hp.n) {
      const c = hp.pop(); if (water[c] === 1) { const path = []; let k = c; while (k >= 0) { path.push(k); k = from[k]; } return path.reverse(); }
      const x = c % W, y = (c / W) | 0;
      for (const [dx, dy, dl] of DIRS) {
        const nx = x + dx, ny = y + dy; if (!inB(nx, ny)) continue;
        const n = id(nx, ny);
        const up = Math.max(0, h[n] - h[c]);
        const dc = Math.hypot(nx - cx, ny - cy);
        const cost = dl * (1 + 260 * up + 2.5 * h[n] + (dc < 12 * KC ? 40 : 0) + (wall[n] ? 25 : 0) + 0.6 * (nD(nx / 6, ny / 6) + 1));
        if (g[c] + cost < g[n]) { g[n] = g[c] + cost; from[n] = c; hp.push(n, g[n]); }
      }
    }
    return [];
  })();
  // creuser la gorge et forcer la pente descendante
  for (let k = 0; k < river.length; k++) {
    const c = river[k], x = c % W, y = (c / W) | 0;
    for (let dy = -3; dy <= 3; dy++) for (let dx = -3; dx <= 3; dx++) {
      const nx = x + dx, ny = y + dy; if (!inB(nx, ny)) continue;
      const d = Math.hypot(dx, dy); if (d > 3) continue;
      const n = id(nx, ny); if (water[n] === 1) continue;
      h[n] -= 0.028 * (1 - d / 3.2);
    }
  }
  for (let k = 1; k < river.length; k++) { const a = river[k - 1], b = river[k]; if (h[b] > h[a] - 0.0008) h[b] = h[a] - 0.0008; }
  for (const c of river) if (water[c] !== 1) water[c] = 2;
  if (crests.length) for (let i = 0; i < N; i++) if (wall[i] && !water[i]) h[i] += wallH; else wall[i] = 0;

  // mètres et pente
  const HS = 120 * o.relief * o.height;
  const hm = new Float32Array(N);
  let hmin = Infinity; for (let i = 0; i < N; i++) hmin = Math.min(hmin, h[i]);
  for (let i = 0; i < N; i++) hm[i] = (h[i] - hmin) * HS;
  const slope = new Float32Array(N);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const xa = Math.max(0, x - 1), xb = Math.min(W - 1, x + 1), ya = Math.max(0, y - 1), yb = Math.min(H - 1, y + 1);
    const gx = (hm[id(xb, y)] - hm[id(xa, y)]) / ((xb - xa) * CELL_M), gy = (hm[id(x, yb)] - hm[id(x, ya)]) / ((yb - ya) * CELL_M);
    slope[id(x, y)] = Math.hypot(gx, gy);
  }

  // --- étang dans un creux, de l'autre côté ---
  const etx = Math.round(cx - ux * rr(16, 30) * K + vx * side * rr(36, 46) * K), ety = Math.round(cy - uy * rr(16, 30) * K + vy * side * rr(36, 46) * K);
  const etR = rr(2.6, 3.6) * Q;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const d = Math.hypot(x - etx, y - ety), i = id(x, y);
    if (d < etR && !water[i]) water[i] = 3;
  }

  // --- biomes : une forêt qui s'épaissit en partant du village ---
  // clairières : une ou deux à mi-distance, une très reculée
  const clear = [];
  const addClear = (r0, r1, rad, minAng) => {
    for (let t = 0; t < 60; t++) {
      const a = rand() * Math.PI * 2, r = rr(r0, r1), x = cx + Math.cos(a) * r, y = cy + Math.sin(a) * r;
      if (x < 5 || y < 5 || x > W - 6 || y > H - 6) continue;
      if (relOf(x, y) > rockLine - 0.15) continue;
      if (clear.some(c => adiff(Math.atan2(c.y - cy, c.x - cx), a) < minAng)) continue;
      const c = { x, y, r: rad, d: r }; clear.push(c); return c;
    }
    return null;
  };
  const adiff = (a, b) => { let d = Math.abs(a - b) % (2 * Math.PI); return d > Math.PI ? 2 * Math.PI - d : d; };
  const clearMid = addClear(o.fieldsMin * K, o.fieldsMax * K, rr(6.5, 8) * Q, 0);          // la plaine des champs, loin du village
  const clearMid2 = addClear(o.walnutMin * K, o.walnutMax * K, rr(4, 5.2) * Q, 1.4);        // la noyeraie
  const clearFar = addClear(o.farMin * K, o.farMax * K, rr(5, 6.5) * Q, 0.9);         // la prairie reculée
  const bio = new Uint8Array(N);
  const fval = new Float32Array(N), dval = new Float32Array(N);
  const land = [];
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = id(x, y), rel = relOf(x, y), lat = latOf(x, y);
    if (water[i]) { bio[i] = B.WATER; continue; }
    const rockN = rockLine + 0.14 * fbm(nC, x / (14 * K), y / (14 * K), 3);
    if (wall[i] || rel > rockN || (o.strata > 0 ? false : slope[i] > 1.05)) { bio[i] = B.ROCK; continue; }
    // creux (ravins) : plus bas que la moyenne autour
    let m = 0, k = 0;
    for (let dy = -3; dy <= 3; dy += 3) for (let dx = -3; dx <= 3; dx += 3) { const nx = x + dx, ny = y + dy; if (inB(nx, ny)) { m += h[id(nx, ny)]; k++; } }
    const concave = (m / k - h[i]) * 40;
    const dc = Math.hypot(x - cx, y - cy);
    // f ne décide que l'ordre des cases dans leur anneau ; la densité de chaque anneau est fixée plus bas
    let f = fbm(nB, x / (11 * Q) + 31, y / (11 * Q) + 17, 4)
      + 0.2 * clamp(side * lat, -1, 1)                        // un léger penchant d'un côté
      + 0.25 * clamp(concave, -1, 1)
      + 0.15 * smooth(0.05, 0.4, slope[i]);
    let forced = rel > rockN - 0.05;                           // une mince bande d'alpage sous la roche
    for (const c of clear) { const d = Math.hypot(x - c.x, y - c.y) / (c.r * (1 + 0.3 * nC(x / 4 + 9, y / 4 + 3))); if (d < 1) forced = true; }
    fval[i] = forced ? -9 : f;
    // taches de forêt profonde, plus fréquentes en s'éloignant du village
    dval[i] = fbm(nD, x / (10 * Q) + 5, y / (10 * Q) + 11, 3) + 0.75 * smooth(12 * K, 46 * K, dc) + 0.2 * clamp(concave, -1, 1);
    land.push(i);
  }
  // densité par anneau : presque rien près de la place, puis de plus en plus dense
  const shape = d => d < o.forestStart * K ? 0 : Math.pow(smooth(o.forestStart * K, o.forestFull * K, d), 0.6);
  const bins = new Map();
  for (const i of land) { const d = Math.hypot(i % W - cx, ((i / W) | 0) - cy), b = Math.floor(d / 3); if (!bins.has(b)) bins.set(b, []); bins.get(b).push(i); }
  let klo = 0.3, khi = 4, kk = 1;
  for (let it = 0; it < 30; it++) { kk = (klo + khi) / 2; let tot = 0; for (const [b, arr] of bins) tot += arr.length * Math.min(b * 3 > 21 * K ? 0.995 : 0.96, kk * shape(b * 3 + 1.5)); if (tot / land.length < o.forest) klo = kk; else khi = kk; }
  const isForest = new Uint8Array(N);
  for (const [b, arr] of bins) {
    arr.sort((a, c) => fval[c] - fval[a]);
    const nF = Math.round(arr.length * Math.min(b * 3 > 21 * K ? 0.995 : 0.96, kk * shape(b * 3 + 1.5)));
    for (let j = 0; j < nF; j++) if (fval[arr[j]] > -9) isForest[arr[j]] = 1;
  }
  const forestCells = land.filter(i => isForest[i]);
  const ds = forestCells.map(i => dval[i]).sort((a, b) => a - b);
  const nDeepWanted = Math.min(forestCells.length, Math.round(o.deep * land.length));
  const tD = ds.length ? ds[clamp(ds.length - nDeepWanted, 0, ds.length - 1)] : Infinity;
  for (const i of land) {
    const x = i % W, y = (i / W) | 0, rel = relOf(x, y);
    if (isForest[i]) bio[i] = dval[i] >= tD ? B.DEEP : B.FOREST;
    else if (rel > rockLine - 0.2) bio[i] = B.ALPAGE;
    else bio[i] = B.MEADOW;
  }
  // marais autour de l'étang
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const d = Math.hypot(x - etx, y - ety), i = id(x, y);
    if (d < etR + 2.2 && bio[i] !== B.WATER) bio[i] = B.MARSH;
  }

  // --- bords des à-pics : la roche affleure, pas d'arbre ---
  const bare = new Uint8Array(N);
  if (o.strata > 0 || o.ridges > 0) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = id(x, y);
    for (let dy = -1; dy <= 1 && !bare[i]; dy++) for (let dx = -1; dx <= 1; dx++) { const nx = x + dx, ny = y + dy; if (inB(nx, ny) && Math.abs(hm[id(nx, ny)] - hm[i]) > 5.5) { bare[i] = 1; break; } }
  }

  // --- utilitaires de sélection ---
  const dist = (a, b) => Math.hypot(a.x - b.x, a.y - b.y);
  const walk = i => bio[i] !== B.WATER && bio[i] !== B.ROCK;
  const C = { x: cx, y: cy };
  const angOf = (x, y) => Math.atan2(y - cy, x - cx);
  function pick(filter, score, tries) {
    let best = null, bs = -Infinity;
    for (let t = 0; t < (tries || 900); t++) {
      const x = 2 + Math.floor(rand() * (W - 4)), y = 2 + Math.floor(rand() * (H - 4)), i = id(x, y);
      if (!filter(x, y, i)) continue;
      const s = score(x, y, i) + rand() * 0.5;
      if (s > bs) { bs = s; best = { x, y }; }
    }
    return best;
  }
  const near = (x, y, r, pred) => { for (let dy = -r; dy <= r; dy++) for (let dx = -r; dx <= r; dx++) { const nx = x + dx, ny = y + dy; if (inB(nx, ny) && pred(id(nx, ny))) return true; } return false; };
  const isF = i => bio[i] === B.FOREST || bio[i] === B.DEEP;

  const P = {}; // lieux
  const put = (key, nom, pt, extra) => { if (pt) P[key] = Object.assign({ key, nom, x: pt.x, y: pt.y }, extra || {}); };

  // village
  put('place', 'La place', C);
  for (let y = -4; y <= 4; y++) for (let x = -4; x <= 4; x++) if (x * x + y * y <= 13 * KC * KC && inB(cx + x, cy + y)) bio[id(cx + x, cy + y)] = B.VILLAGE;
  P.bucher = { key: 'bucher', nom: 'Bûcher', x: cx + 2, y: cy + 1, hidden: true };

  // anneau de bâtiments
  const ring = [];
  const ringOk = (x, y, i, r0, r1) => { const d = Math.hypot(x - cx, y - cy); return d >= r0 && d <= r1 && walk(i) && slope[i] < 0.22 && ring.every(b => Math.hypot(b.x - x, b.y - y) >= 3.6 * KC); };
  const ringPut = (key, nom, score, r0, r1, extra) => { const pt = pick((x, y, i) => ringOk(x, y, i, r0 || 6 * KC, r1 || 13 * KC), score, 1400); if (pt) { put(key, nom, pt, Object.assign({ bat: true }, extra)); ring.push(P[key]); } };
  const toMine = { x: cx + ux, y: cy + uy };
  ringPut('forge', 'Forge et charbon', (x, y) => -dist({ x, y }, { x: cx + ux * 9 * KC, y: cy + uy * 9 * KC }));
  ringPut('taverne', 'Taverne', (x, y) => -Math.abs(Math.hypot(x - cx, y - cy) - 6.5 * KC));
  ringPut('garde', 'Garde-manger', (x, y) => -Math.abs(Math.hypot(x - cx, y - cy) - 6.5 * KC) - 0.3 * Math.abs(latOf(x, y) * 34 * K));
  ringPut('prison', 'Prison', (x, y) => -Math.abs(Math.hypot(x - cx, y - cy) - 7 * KC) + 2 * side * latOf(x, y));
  ringPut('eglise', 'Église', (x, y, i) => hm[i] * 0.4 - Math.abs(Math.hypot(x - cx, y - cy) - 10 * KC));
  if (P.eglise) put('cimetiere', 'Cimetière', pick((x, y, i) => walk(i) && dist({ x, y }, P.eglise) >= 3 * KC && dist({ x, y }, P.eglise) <= 5 * KC && ring.every(b => dist(b, { x, y }) >= 2.8 * KC), (x, y) => Math.hypot(x - cx, y - cy), 600));
  // une clairière autour de chaque bâtiment, pour que la forêt puisse passer entre eux
  const glade = p => { const g = o.glades; if (g > 0 && p) for (let dy = -Math.ceil(g); dy <= g + 1; dy++) for (let dx = -Math.ceil(g); dx <= g + 1; dx++) { const nx = p.x + dx, ny = p.y + dy; if (dx * dx + dy * dy <= g * g && inB(nx, ny) && isF(id(nx, ny))) bio[id(nx, ny)] = B.MEADOW; } };
  for (const b of ring) glade(b);
  glade(P.cimetiere);
  // maisons : quelques-unes près de la place, un hameau, et des maisons isolées
  const homes = [];
  const homeOk = (x, y, i, r0, r1, sp) => { const d = Math.hypot(x - cx, y - cy); return d >= r0 && d <= r1 && walk(i) && bio[i] !== B.DEEP && slope[i] < 0.25 && ring.concat(homes).every(b => Math.hypot(b.x - x, b.y - y) >= sp); };
  const addHome = (pt, groupe) => { if (!pt) return; const k = homes.length; const hb = { key: 'maison' + k, nom: 'Maison', x: pt.x, y: pt.y, bat: true, maison: true, groupe }; P[hb.key] = hb; homes.push(hb);
    for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const nx = pt.x + dx, ny = pt.y + dy; if (inB(nx, ny) && isFor(id(nx, ny))) bio[id(nx, ny)] = B.MEADOW; } };
  const isFor = i => bio[i] === B.FOREST || bio[i] === B.DEEP;
  const HS2 = o.houseSpacing;
  for (let k = 0; k < o.homesCenter; k++) addHome(pick((x, y, i) => homeOk(x, y, i, 6 * KC, 13 * KC, 5 * HS2 * KC), (x, y) => (k % 2 ? 1 : -1) * side * latOf(x, y) - Math.abs(Math.hypot(x - cx, y - cy) - 9 * KC) * 0.3, 1200), 'centre');
  const ham = pick((x, y, i) => homeOk(x, y, i, 18 * K, 30 * K, 9 * HS2 * Q) && slope[i] < 0.15, (x, y) => -Math.abs(Math.hypot(x - cx, y - cy) - 22 * K) * 0.2, 1500);
  if (ham) { addHome(ham, 'hameau'); for (let k = 0; k < o.homesHamlet - 1; k++) addHome(pick((x, y, i) => dist({ x, y }, ham) <= 7 * HS2 * Q && homeOk(x, y, i, 12 * K, 30 * K, 4.5 * HS2 * Q), () => 0, 800), 'hameau'); }
  for (let k = 0; k < o.homesIsolated; k++) addHome(pick((x, y, i) => homeOk(x, y, i, 24 * K, 44 * K, 15 * HS2 * K), (x, y) => { let m = 99; for (const b of homes) m = Math.min(m, dist(b, { x, y })); return Math.min(m, 16) * 0.3; }, 1500), 'isolee');
  for (const hb of homes) if (hb.groupe === 'centre') ring.push(hb);

  // lieux de travail
  const sideOK = (x, y, s) => s * side * latOf(x, y) > 0.15;
  put('lisiere', 'Lisière', pick((x, y, i) => walk(i) && !isF(i) && near(x, y, 1, isF) && Math.hypot(x - cx, y - cy) >= 10 * K && Math.hypot(x - cx, y - cy) <= 22 * K, (x, y, i) => -slope[i] * 8 - Math.abs(Math.hypot(x - cx, y - cy) - 14 * K) * 0.3 + (sideOK(x, y, 1) ? 4 : 0), 2000));
  put('mine', 'Mine', pick((x, y, i) => walk(i) && near(x, y, 1, j => bio[j] === B.ROCK) && Math.hypot(x - cx, y - cy) >= far(40) && Math.hypot(x - cx, y - cy) <= far(62) && relOf(x, y) > 0.5, (x, y) => -Math.abs(Math.hypot(x - cx, y - cy) - far(48)) * 0.3 - Math.abs(latOf(x, y)) * 2), { sombre: true });
  if (P.mine) {
    put('galerie', 'Galerie du fond', pick((x, y, i) => walk(i) && (near(x, y, 1, j => bio[j] === B.ROCK) || relOf(x, y) > 0.7) && dist({ x, y }, P.mine) >= 8 * K && dist({ x, y }, P.mine) <= 18 * K, (x, y, i) => hm[i] * 0.2 - Math.abs(dist({ x, y }, P.mine) - 12 * K) * 0.2), { sombre: true });
    const t = 0.32;
    put('carreau', 'Carreau de la mine', pick((x, y, i) => walk(i) && bio[i] !== B.DEEP && slope[i] < 0.4 && dist({ x, y }, { x: P.mine.x + (cx - P.mine.x) * t, y: P.mine.y + (cy - P.mine.y) * t }) < 9 * Q, (x, y, i) => -slope[i] * 6 - dist({ x, y }, { x: P.mine.x + (cx - P.mine.x) * t, y: P.mine.y + (cy - P.mine.y) * t }) * 0.3));
  }
  const usedAng = [];
  const farSite = (key, nom, pred, r0, r1, extra) => {
    put(key, nom, pick((x, y, i) => { const d = Math.hypot(x - cx, y - cy); return d >= r0 && d <= r1 && pred(x, y, i); },
      (x, y) => { const a = angOf(x, y); let m = 9; for (const b of usedAng) m = Math.min(m, adiff(a, b)); let e = 99; if (o.spread > 0) for (const k in P) e = Math.min(e, dist(P[k], { x, y })); return Math.min(m, 1.2) * 6 - Math.abs(Math.hypot(x - cx, y - cy) - (r0 + r1) / 2) * 0.08 + (o.spread > 0 ? o.spread * Math.min(e, 20) : 0); }, 1500), extra);
    if (P[key]) usedAng.push(angOf(P[key].x, P[key].y));
  };
  if (P.mine) usedAng.push(angOf(P.mine.x, P.mine.y));
  for (const c of [clearMid, clearMid2]) if (c) usedAng.push(Math.atan2(c.y - cy, c.x - cx));
  usedAng.push(Math.atan2(lky - cy, lkx - cx));
  farSite('coupeA', 'Coupe', (x, y, i) => bio[i] === B.FOREST, far(32), far(50));
  farSite('piegesA', 'Pièges', (x, y, i) => bio[i] === B.DEEP, far(36), far(56), { sombre: true });
  farSite('coupeB', 'Coupe', (x, y, i) => isF(i), far(32), far(52), { sombre: false });
  farSite('piegesB', 'Pièges', (x, y, i) => bio[i] === B.DEEP, far(36), far(58), { sombre: true });
  const inClear = (c, x, y, i) => c && (bio[i] === B.MEADOW || bio[i] === B.ALPAGE) && Math.hypot(x - c.x, y - c.y) <= c.r;
  if (clearMid2) put('noyeraie', 'Noyeraie', pick((x, y, i) => inClear(clearMid2, x, y, i), (x, y) => -Math.hypot(x - clearMid2.x, y - clearMid2.y), 1500));
  if (!P.noyeraie) farSite('noyeraie', 'Noyeraie', (x, y, i) => (bio[i] === B.MEADOW || bio[i] === B.ALPAGE) && near(x, y, 2, isF), far(30), far(46));
  else usedAng.push(angOf(P.noyeraie.x, P.noyeraie.y));
  farSite('ruine', 'Cabane abandonnée', (x, y, i) => bio[i] === B.DEEP, far(30), far(56), { sombre: true });
  if (P.coupeB && bio[id(P.coupeB.x, P.coupeB.y)] === B.DEEP) P.coupeB.sombre = true;
  put('noyers', 'Vieux noyers', pick((x, y, i) => walk(i) && !isF(i) && Math.hypot(x - cx, y - cy) >= 13 * K && Math.hypot(x - cx, y - cy) <= 22 * K && ring.every(b => dist(b, { x, y }) >= 3), (x, y) => P.cimetiere ? -dist({ x, y }, P.cimetiere) * 0.2 : 0));
  // rivière : moulin et nasses
  const bank = [];
  for (let k = 0; k < river.length; k++) { const c = river[k]; if (water[c] !== 2) continue; const x = c % W, y = (c / W) | 0;
    for (const [dx, dy] of DIRS) { const nx = x + dx, ny = y + dy; if (inB(nx, ny) && walk(id(nx, ny))) { bank.push({ x: nx, y: ny, k }); break; } } }
  let mo = null, ms = -Infinity;
  for (const b of bank) { const d = Math.hypot(b.x - cx, b.y - cy); const s = -Math.abs(d - 16 * K) - slope[id(b.x, b.y)] * 10; if (d >= 11 * K && d <= Math.max(26 * K, 16) && s > ms) { ms = s; mo = b; } }
  if (mo) {
    put('moulin', 'Moulin', mo, { maisonIsolee: true });
    const up = bank.filter(b => b.k < mo.k - 6 * K && dist(b, mo) >= 8 * K && dist(b, mo) <= Math.max(22 * K, 14));
    const dn = bank.filter(b => b.k > mo.k + 6 * K && dist(b, mo) >= 8 * K && dist(b, mo) <= Math.max(24 * K, 15));
    const up2 = up.length ? up : bank.filter(b => b.k < mo.k - 2), dn2 = dn.length ? dn : bank.filter(b => b.k > mo.k + 2);
    if (up2.length) put('nassesHaut', 'Nasses du haut', up2[Math.floor(up2.length / 2)]);
    if (dn2.length) put('nassesBas', 'Nasses du bas', dn2[Math.floor(dn2.length / 2)]);
  }
  // lac et étang
  let lp = null, ld = Infinity, lakeH = Infinity;
  for (let i = 0; i < N; i++) if (water[i] === 1) lakeH = Math.min(lakeH, hm[i]);
  for (let i = 0; i < N; i++) if (walk(i) && water[i] === 0) { const x = i % W, y = (i / W) | 0; if (near(x, y, 1, j => water[j] === 1)) { let d = Math.hypot(x - cx, y - cy) + rand() * 3; if (o.strata > 0) d += Math.max(0, hm[i] - lakeH - 2) * 3; if (d < ld) { ld = d; lp = { x, y }; } } }
  put('lac', 'Ponton du lac', lp);
  if (lp) put('pecheurM', 'Maison du pêcheur', pick((x, y, i) => walk(i) && !isF(i) && dist({ x, y }, lp) >= 2 && dist({ x, y }, lp) <= 4 && water[i] === 0, () => 0, 400), { bat: true, maisonIsolee: true });
  let ep = null, ed = Infinity;
  for (let i = 0; i < N; i++) if (walk(i)) { const x = i % W, y = (i / W) | 0; if (near(x, y, 1, j => water[j] === 3)) { const d = Math.hypot(x - cx, y - cy); if (d < ed) { ed = d; ep = { x, y }; } } }
  put('etang', 'Étang', ep);
  // champs, sur le côté prairie, en bas
  const fields = [];
  for (const key of ['champA', 'champB']) {
    const c0 = clearMid ? pick((x, y, i) => bio[i] === B.MEADOW && Math.hypot(x - clearMid.x, y - clearMid.y) <= clearMid.r - 2 * Q && fields.every(f => dist(f, { x, y }) >= 6 * Q), (x, y, i) => -slope[i] * 8 + Math.min(8, fields.reduce((m, f) => Math.min(m, dist(f, { x, y })), 9)), 1500) : pick((x, y, i) => bio[i] === B.MEADOW && slope[i] < 0.14 && Math.hypot(x - cx, y - cy) >= 17 * K && Math.hypot(x - cx, y - cy) <= 38 * K && fields.every(f => dist(f, { x, y }) >= 13 * K) && ring.every(b => dist(b, { x, y }) >= 7 * K),
      (x, y, i) => -side * latOf(x, y) * 2 - relOf(x, y) - slope[i] * 8, 1500);
    let cc = c0;
    if (!cc && clearMid) cc = pick((x, y, i) => (bio[i] === B.MEADOW || bio[i] === B.FOREST) && Math.hypot(x - clearMid.x, y - clearMid.y) <= clearMid.r + 1 && fields.every(f => dist(f, { x, y }) >= 4.5 * Q), () => 0, 1500);
    if (!cc) continue;
    const c0b = cc;
    fields.push(c0b);
    const rx = rr(3, 4.2) * Q, ry = rr(2.2, 3.2) * Q, a = rr(0, Math.PI);
    for (let dy = -7; dy <= 7; dy++) for (let dx = -7; dx <= 7; dx++) {
      const nx = c0b.x + dx, ny = c0b.y + dy; if (!inB(nx, ny)) continue;
      const px = dx * Math.cos(a) + dy * Math.sin(a), py = -dx * Math.sin(a) + dy * Math.cos(a);
      const i = id(nx, ny);
      if ((px / rx) ** 2 + (py / ry) ** 2 <= 1 && (bio[i] === B.MEADOW || bio[i] === B.FOREST) && slope[i] < 0.3) bio[i] = B.FIELD;
    }
    put(key, key === 'champA' ? 'Champ' : 'Champ', c0b);
  }
  if (P.champA) put('ferme', 'Ferme', pick((x, y, i) => walk(i) && bio[i] !== B.FIELD && bio[i] !== B.DEEP && dist({ x, y }, P.champA) >= 3 * Q && dist({ x, y }, P.champA) <= 9 * Q && ring.every(b => dist(b, { x, y }) >= 6), (x, y, i) => -slope[i] * 6 - (isF(i) ? 3 : 0) - (P.moulin ? dist({ x, y }, P.moulin) * 0.05 : 0), 1200), { bat: true, maisonIsolee: true });
  if (P.ferme) for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) { const nx = P.ferme.x + dx, ny = P.ferme.y + dy; if (inB(nx, ny) && isF(id(nx, ny))) bio[id(nx, ny)] = B.MEADOW; }
  // autel et prairie reculée
  farSite('autel', 'Pierres levées', (x, y, i) => bio[i] === B.DEEP, 50 * K, 80 * K, { sombre: true });
  if (P.autel) for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) { const nx = P.autel.x + dx, ny = P.autel.y + dy; if (inB(nx, ny) && dx * dx + dy * dy <= 5) bio[id(nx, ny)] = B.MEADOW; }
  if (clearFar) put('prairie', 'Prairie reculée', pick((x, y, i) => inClear(clearFar, x, y, i), (x, y) => -Math.hypot(x - clearFar.x, y - clearFar.y), 1500));
  if (!P.prairie) put('prairie', 'Prairie reculée', pick((x, y, i) => (bio[i] === B.MEADOW || bio[i] === B.ALPAGE) && Math.hypot(x - cx, y - cy) >= 32 * K && near(x, y, 3, isF), (x, y) => Math.hypot(x - cx, y - cy) * 0.1 + (P.autel ? Math.min(12, dist({ x, y }, P.autel)) * 0.2 : 0), 2000));
  // cascade : la plus forte chute de la rivière
  let cas = null, cd = 0;
  for (let k = 3; k < river.length; k++) { const a = river[k - 3], b = river[k]; if (water[b] !== 2) continue; const d = hm[a] - hm[b]; if (d > cd) { cd = d; cas = b; } }
  if (cas !== null) put('cascade', 'Cascade', { x: cas % W, y: (cas / W) | 0 }, { chute: Math.round(cd) });

  // ---------- chemins ----------
  const road = new Uint8Array(N); // 1 route, 2 sentier
  const bridge = new Uint8Array(N);
  // passages : une rampe franchit un à-pic, une passerelle enjambe un vide entre deux bords à la même hauteur
  const links = new Map(), passages = [], ramp = new Uint8Array(N), strat = o.strata > 0 || o.ridges > 0;
  const spans = new Map();
  if (strat) for (let y = 1; y < H - 1; y++) for (let x = 1; x < W - 1; x++) {
    const i = id(x, y); if (!walk(i)) continue;
    for (const [dx, dy, dl] of DIRS) for (let q = 3; q <= 6; q++) {
      const nx = x + dx * q, ny = y + dy * q; if (!inB(nx, ny)) break;
      const n = id(nx, ny); if (!walk(n) || Math.abs(hm[n] - hm[i]) > 1.6 || dl * q > 7) continue;
      let low = 0, block = false;
      for (let p = 1; p < q; p++) { const m = id(x + dx * p, y + dy * p), z = Math.min(hm[i], hm[n]) - hm[m]; low = Math.max(low, z); if (z < 1) block = true; }
      if (block || low < 5) continue;
      if (!spans.has(i)) spans.set(i, []); spans.get(i).push([n, dl * q, dx, dy, q, low]); break;
    }
  }
  function astar(a, b, mode) {
    // mode 'build' : construit les routes (réutilise l'existant, traverse l'eau en payant un pont)
    // mode 'walk'  : temps réel de marche sur le réseau fini
    const s = id(a.x, a.y), t = id(b.x, b.y);
    const g = new Float64Array(N).fill(Infinity), from = new Int32Array(N).fill(-1), hp = new Heap(N * 8);
    g[s] = 0; hp.push(s, 0);
    const vmax = mode === 'build' ? 2.4 : 1.15;
    while (hp.n) {
      const c = hp.pop();
      if (c === t) break;
      const x = c % W, y = (c / W) | 0;
      if (strat) for (const [n, len] of (mode === 'build' ? spans : links).get(c) || []) {
        const cost = mode === 'build' ? (links.has(c) && links.get(c).some(l => l[0] === n) ? len * 0.45 : len + 7) : len;
        if (g[c] + cost < g[n]) { g[n] = g[c] + cost; from[n] = c; hp.push(n, g[n] + Math.hypot(n % W - b.x, ((n / W) | 0) - b.y) / vmax); }
      }
      for (const [dx, dy, dl] of DIRS) {
        const nx = x + dx, ny = y + dy; if (!inB(nx, ny)) continue;
        const n = id(nx, ny);
        let sp;
        const wet = bio[n] === B.WATER;
        if (wet) {
          if (mode === 'walk') { if (!bridge[n]) continue; sp = 1; }
          else { if (water[n] === 1 || water[n] === 3) continue; sp = 0.05; }
        } else if (bio[n] === B.ROCK) { if (n !== t) continue; sp = 0.5; }
        else sp = road[n] === 1 ? 1 : road[n] === 2 ? 0.88 : SPEED[bio[n]];
        const sl = (hm[n] - hm[c]) / (dl * CELL_M);
        const steep = Math.abs(sl) > (strat ? 0.7 : 0.9);
        if (strat) { if (steep && mode === 'walk' && !(ramp[n] && ramp[c])) continue; }
        else if (steep && road[n] !== 1) continue; // falaise
        const tob = steep && strat ? 0.4 : Math.exp(-2.6 * Math.abs(sl + 0.05)) / 0.878;
        let cost = dl / (sp * tob);
        if (steep && strat && mode === 'build' && !(ramp[n] && ramp[c])) cost += 9;
        if (mode === 'build') cost *= road[n] ? reuse : 1;
        if (g[c] + cost < g[n]) { g[n] = g[c] + cost; from[n] = c; hp.push(n, g[n] + Math.hypot(nx - b.x, ny - b.y) / vmax); }
      }
    }
    if (!isFinite(g[t])) return null;
    const path = []; let k = t; while (k >= 0) { path.push(k); k = from[k]; }
    path.reverse();
    return { path, t: g[t] };
  }
  let reuse = 0.45;
  const roads = [], trails = [];
  function build(a, b, kind) {
    if (!a || !b) return;
    const r = astar(a, b, 'build'); if (!r) return;
    if (strat) for (let q = 1; q < r.path.length; q++) {
      const c = r.path[q - 1], n = r.path[q], dx = n % W - c % W, dy = ((n / W) | 0) - ((c / W) | 0), L = Math.hypot(dx, dy);
      if (L > 1.5) { if (!links.has(c) || !links.get(c).some(l => l[0] === n)) { for (const [u, v] of [[c, n], [n, c]]) { if (!links.has(u)) links.set(u, []); links.get(u).push([v, L]); } passages.push({ type: 'passerelle', a: c, b: n, longueur_m: L * CELL_M }); } }
      else if (Math.abs(hm[n] - hm[c]) / (L * CELL_M) > 0.7 && !(ramp[c] && ramp[n])) { ramp[c] = ramp[n] = 1; passages.push({ type: 'rampe', a: c, b: n, hauteur_m: Math.abs(hm[n] - hm[c]) }); }
    }
    for (const c of r.path) { if (bio[c] === B.WATER) { bridge[c] = 1; road[c] = 1; } else if (kind === 1 || !road[c]) road[c] = Math.max(road[c] === 1 ? 1 : 0, kind); }
    (kind === 1 ? roads : trails).push(r.path);
  }
  // routes principales
  build(C, P.carreau, 1); build(P.carreau, P.mine, 1);
  build(C, P.moulin, 1); build(P.moulin, P.ferme, 1); build(P.ferme, P.champA, 1); build(P.ferme, P.champB, 1);
  build(C, P.lisiere, 1); build(C, P.lac, 1); build(C, P.eglise, 1); build(P.eglise, P.cimetiere, 1);
  // chemin de ronde autour du village : relie les bâtiments par angle
  const rs = ring.slice().sort((a, b) => angOf(a.x, a.y) - angOf(b.x, b.y));
  for (let k = 0; k < rs.length; k++) build(rs[k], rs[(k + 1) % rs.length], 1);
  for (const b of ring) build(C, b, 1);
  for (const hb of homes) if (hb.groupe !== 'centre') build(C, hb, 1);
  // sentiers
  for (const k of ['coupeA', 'coupeB', 'piegesA', 'piegesB', 'noyeraie', 'galerie', 'etang', 'autel', 'prairie', 'nassesHaut', 'nassesBas', 'noyers']) build(P.lisiere && (k.startsWith('coupe') || k.startsWith('pieges')) ? P.lisiere : C, P[k], 2);
  // croisements : des sentiers d'un lieu de travail à l'autre, en faisant le tour
  const wv = ['coupeA', 'coupeB', 'lisiere', 'piegesA', 'piegesB', 'mine', 'galerie', 'carreau', 'noyeraie', 'noyers', 'moulin', 'lac', 'etang', 'nassesBas', 'nassesHaut', 'champA', 'champB']
    .filter(k => P[k]).map(k => P[k]).sort((a, b) => angOf(a.x, a.y) - angOf(b.x, b.y));
  reuse = 1;
  for (let turn = 1; turn <= o.loops; turn++) for (let k = 0; k < wv.length; k++) build(wv[k], wv[(k + turn) % wv.length], 2);
  reuse = 0.45;

  const M = {}, TS = CELL_M / o.roadSpeed; // secondes par case sur route
  // ---------- postes de guet, comme les jumelles d'Among Us ----------
  // un poste près du village qui voit peu, et deux postes reculés, menacés, qui voient loin
  const targets = [...new Set(METIERS.flatMap(m => [...m.s1, ...m.s2]))].filter(k => P[k]).map(k => P[k]).concat(homes);
  const EYE = o.postEye, EYE_L = o.farPostEye, STEP = K < 0.8 ? 2 : 3; // près du village : un clocher bas ; reculé : une haute tour, un piton rocheux
  // guets naturels : au pied d'un à-pic d'au moins 9 m, jamais au bord d'un vide (d'en haut, on verrait trop)
  const foot = (x, y, i) => near(x, y, 2, j => hm[j] - hm[i] >= 9) && !near(x, y, 2, j => hm[i] - hm[j] >= 5);
  const edge = (x, y, i) => near(x, y, 2, j => hm[i] - hm[j] >= 4.5); // au bord d'une falaise, en haut
  const gc = [];
  for (let y = 2; y < H - 2; y += STEP) for (let x = 2; x < W - 2; x += STEP) {
    const i = id(x, y), d = Math.hypot(x - cx, y - cy);
    if (d < 6 * KC || d > 64 * K || !walk(i) || (o.naturalPosts === 1 && !foot(x, y, i)) || (o.naturalPosts === 2 && !edge(x, y, i)) || bio[i] === B.DEEP || bio[i] === B.FIELD || bio[i] === B.MARSH) continue;
    let seen = 0, seenL = 0; for (const t of targets) { if (los({ x, y }, t, EYE_L, 1.7)) { seenL++; if (d <= 16 * KC && los({ x, y }, t, EYE, 1.7)) seen++; } }
    gc.push({ x, y, d, seen, seenL, frac: seen / targets.length, fracL: seenL / targets.length, alt: hm[i] });
  }
  gc.sort((a, b) => b.seen - a.seen || b.alt - a.alt);
  const gcL = gc.slice().sort((a, b) => b.seenL - a.seenL || b.alt - a.alt);
  const remote = c => c.d >= 32 * K && near(c.x, c.y, 3, isF) && !los(C, c, 1.7, 1.7);
  const gP = gc.find(c => c.d <= 16 * KC);
  const gL1 = o.farPosts > 0 && gcL.find(c => remote(c));
  const gL2 = gL1 && o.farPosts > 1 ? gcL.find(c => c !== gL1 && remote(c) && dist(c, gL1) >= 22 * K) : null;
  if (gL1) gL1.frac = gL1.fracL; if (gL2) gL2.frac = gL2.fracL;
  const guet = [];
  if (gP) { put('guetProche', 'Poste de guet', gP); guet.push(Object.assign({ kind: 'proche' }, gP)); }
  if (gL1) { put('guetLoin', 'Guet reculé', gL1, { sombre: true }); guet.push(Object.assign({ kind: 'loin' }, gL1)); }
  if (gL2) { put('guetLoin2', 'Guet reculé', gL2, { sombre: true }); guet.push(Object.assign({ kind: 'loin' }, gL2)); }
  for (const g of guet) structures.push({ type: 'guet', x: g.x, y: g.y, poste: g.kind, voit: Math.round(g.frac * 100) / 100 });
  if (o.naturalPosts) for (const k of ['guetProche', 'guetLoin', 'guetLoin2']) build(C, P[k], 2);
  // ce que voit le meilleur guet reculé, pour la vue Relief
  const guetMask = new Uint8Array(N);
  if (gL1) for (let y = 0; y < H; y += 2) for (let x = 0; x < W; x += 2) { const i = id(x, y); if (Math.hypot(x - gL1.x, y - gL1.y) > 45 || !walk(i)) continue; if (los(gL1, { x, y }, EYE_L, 1.7)) guetMask[i] = 1; }
  M.guetProche = gP ? gP.frac : 0; M.guetLoin = gL1 ? gL1.frac : 0; M.guetLoin2 = gL2 ? gL2.frac : 0;

  // ---------- rondes ----------
  const rondes = [];
  let broken = [];
  for (const m of METIERS) {
    const opts = [];
    for (let a = 0; a < m.s1.length; a++) {
      const s1 = P[m.s1[a]], s2 = P[m.s2[Math.min(a, m.s2.length - 1)]], s3 = P[m.s3];
      if (!s1 || !s2 || !s3) { broken.push(m.nom); opts.push(null); continue; }
      const l1 = astar(C, s1, 'walk'), l2 = astar(s1, s2, 'walk'), l3 = astar(s2, s3, 'walk');
      if (!l1 || !l2 || !l3) { broken.push(m.nom); opts.push(null); continue; }
      opts.push({ s1: m.s1[a], s2: m.s2[Math.min(a, m.s2.length - 1)], s3: m.s3, legs: [l1.path, l2.path, l3.path], t: l1.t + l2.t + l3.t, t1: l1.t });
    }
    rondes.push({ id: m.id, nom: m.nom, color: m.color, opts });
  }

  // ---------- visibilité ----------
  function los(a, b, eyeA, eyeB) {
    const ia = id(a.x, a.y), ib = id(b.x, b.y);
    const za = hm[ia] + eyeA, zb = hm[ib] + eyeB;
    const L = Math.hypot(b.x - a.x, b.y - a.y), n = Math.ceil(L * 2);
    for (let s = 1; s < n; s++) {
      const t = s / n, x = Math.round(a.x + (b.x - a.x) * t), y = Math.round(a.y + (b.y - a.y) * t);
      const i = id(x, y), dA = t * L, dB = (1 - t) * L;
      const z = za + (zb - za) * t;
      let top = hm[i];
      if ((bio[i] === B.FOREST || bio[i] === B.DEEP) && !bare[i] && dA > 1.5 && dB > 1.5) top += 14;
      if (top > z) return false;
    }
    return true;
  }

  // ---------- lanternes ----------
  const lit = ring.filter(b => ['taverne', 'forge', 'prison', 'garde', 'eglise'].includes(b.key)).concat(homes.filter(b => b.groupe === 'centre'));
  const lcand = [];
  for (let i = 0; i < N; i++) if (road[i] === 1 && !bridge[i]) { const x = i % W, y = (i / W) | 0; const d = Math.hypot(x - cx, y - cy); if (d > 4 * KC && d <= 15 * KC) lcand.push({ x, y }); }
  const lanterns = [], R_L = 5;
  const covered = new Set();
  for (let k = 0; k < o.lanterns && lcand.length; k++) {
    let best = null, bg = -1;
    for (let j = 0; j < lcand.length; j += 2) {
      const c = lcand[j]; if (lanterns.some(l => dist(l, c) < o.lanternGap)) continue;
      let gsum = 0; for (const b of lit) if (!covered.has(b.key) && dist(b, c) <= R_L) gsum++;
      const gain = gsum + 0.02 * Math.hypot(c.x - cx, c.y - cy);
      if (gain > bg) { bg = gain; best = c; }
    }
    if (!best) break;
    lanterns.push(best);
    for (const b of lit) if (dist(b, best) <= R_L) covered.add(b.key);
  }
  const lightAt = p => dist(p, C) <= 6 * KC || lanterns.some(l => dist(l, p) <= R_L);
  const isolated = ['moulin', 'ferme', 'pecheurM'].filter(k => P[k]).map(k => P[k]).concat(homes.filter(b => b.groupe === 'isolee'));
  if (P.lisiere) isolated.push(Object.assign({}, P.lisiere, { key: 'cabane' }));

  // ---------- note ----------
  let nF = 0, nDp = 0, nL = 0, nRing = 0, nRingF = 0, sideA = 0, sideB = 0, steep = 0, tSl = 0, tN = 0;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = id(x, y); if (bio[i] === B.WATER || bio[i] === B.ROCK) continue;
    nL++; if (isF(i)) nF++; if (bio[i] === B.DEEP) nDp++;
    if (slope[i] > 0.25) steep++;
    const d = Math.hypot(x - cx, y - cy);
    if (d <= 7 * KC) { tSl += slope[i]; tN++; }
    if (d >= 10 * K && d <= 24 * K) { nRing++; if (isF(i)) { nRingF++; if (side * latOf(x, y) > 0) sideA++; else sideB++; } }
  }
  M.forestPct = nF / nL; M.deepPct = nDp / nL;
  M.ringForest = nRing ? nRingF / nRing : 0;
  M.oneSide = (sideA + sideB) ? sideA / (sideA + sideB) : 0;
  M.dElev = P.mine && P.lac ? hm[id(P.mine.x, P.mine.y)] - hm[id(P.lac.x, P.lac.y)] : 0;
  M.terrace = tN ? tSl / tN : 1;
  M.steepPct = steep / nL;
  const okR = rondes.map(r => r.opts[0]).filter(Boolean);
  M.times = rondes.map(r => r.opts.map(op => op ? Math.round(op.t * TS) : null));
  const T = okR.map(r => r.t * TS);
  const mean = T.reduce((a, b) => a + b, 0) / Math.max(1, T.length);
  const sd = Math.sqrt(T.reduce((a, b) => a + (b - mean) ** 2, 0) / Math.max(1, T.length));
  M.meanTime = mean; M.cv = mean ? sd / mean : 1;
  const s1A = rondes.map(r => r.opts[0] && P[r.opts[0].s1]).filter(Boolean);
  let dmin = Infinity; for (let a = 0; a < s1A.length; a++) for (let b = a + 1; b < s1A.length; b++) dmin = Math.min(dmin, dist(s1A[a], s1A[b]));
  M.s1MinDist = isFinite(dmin) ? dmin : 0;
  M.hidden = s1A.filter(p => !los(C, p, 1.7, 1.5)).length;
  M.darkS1 = s1A.filter(p => p.sombre || bio[id(p.x, p.y)] === B.DEEP).length;
  // carrefours : paires de rondes qui partagent au moins 3 cases hors de la place
  const cellSets = rondes.map(r => { const s = new Set(); const op = r.opts[0]; if (op) for (const leg of op.legs) for (const c of leg) { const x = c % W, y = (c / W) | 0; if (Math.hypot(x - cx, y - cy) > 9 * K) s.add(c); } return s; });
  let pairs = 0;
  for (let a = 0; a < cellSets.length; a++) for (let b = a + 1; b < cellSets.length; b++) { let n = 0; for (const c of cellSets[a]) if (cellSets[b].has(c) && ++n >= 3) break; if (n >= 3) pairs++; }
  M.pairs = pairs;
  let ff = 0, ft = 0, t1 = 0, nt = 0;
  for (const r of rondes) { const op = r.opts[0]; if (!op) continue; t1 += op.t1 * TS; nt++; for (const c of op.legs[0]) { const x = c % W, y = (c / W) | 0; if (Math.hypot(x - cx, y - cy) < 8 * K) continue; ft++; if (isF(c)) ff++; } }
  M.leg1Forest = ft ? ff / ft : 0; M.leg1Time = nt ? t1 / nt : 0;
  M.guet = guet.length;
  M.litCov = lit.length ? lit.filter(b => lightAt(b)).length / lit.length : 0;
  M.isoDark = isolated.length ? isolated.filter(b => !lightAt(b)).length / isolated.length : 1;
  M.prisonVue = P.prison ? los(C, P.prison, 1.7, 2) : false;
  // forêt par anneaux autour du village
  const rings = [[8, 16], [16, 28], [28, 60]].map(() => [0, 0]);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const i = id(x, y); if (!walk(i)) continue; const d = Math.hypot(x - cx, y - cy); const r = d < 8 * K ? -1 : d < 16 * K ? 0 : d < 28 * K ? 1 : 2; if (r < 0) continue; rings[r][0]++; if (isF(i)) rings[r][1]++; }
  M.ring1 = rings[0][0] ? rings[0][1] / rings[0][0] : 0; M.ring2 = rings[1][0] ? rings[1][1] / rings[1][0] : 0; M.ring3 = rings[2][0] ? rings[2][1] / rings[2][0] : 0;
  // taches de forêt profonde et clairières : composantes connexes
  const comp = (pred, minSize) => { const seen = new Uint8Array(N), out = []; for (let s0 = 0; s0 < N; s0++) { if (seen[s0] || !pred(s0)) continue; const st = [s0]; seen[s0] = 1; let n = 0, sx = 0, sy = 0; while (st.length) { const c = st.pop(); n++; sx += c % W; sy += (c / W) | 0; const x = c % W, y = (c / W) | 0; for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { const nx = x + dx, ny = y + dy; if (!inB(nx, ny)) continue; const j = id(nx, ny); if (!seen[j] && pred(j)) { seen[j] = 1; st.push(j); } } } if (n >= minSize) out.push({ n, x: sx / n, y: sy / n }); } return out; };
  M.deepPatches = comp(i => bio[i] === B.DEEP, 15 * K * K).length;
  const cl = comp(i => bio[i] === B.MEADOW && Math.hypot(i % W - cx, ((i / W) | 0) - cy) >= 22 * K, 45 * K * K).filter(c => Math.hypot(c.x - cx, c.y - cy) >= 26 * K);
  M.clearings = cl.length; M.clearFar = cl.some(c => Math.hypot(c.x - cx, c.y - cy) >= 38 * K);
  let nn = 0; for (const a of homes) { let m = 99; for (const b of homes) if (a !== b) m = Math.min(m, dist(a, b)); nn += m; }
  M.homeSpread = homes.length ? nn / homes.length : 0;
  M.homesFar = homes.filter(b => dist(b, C) > 13 * KC).length;
  M.homesSeen = homes.length ? homes.filter(a => homes.some(b => b !== a && dist(a, b) < 14 * Q && los(a, b, 1.7, 1.7)) || los(C, a, 1.7, 1.7)).length / homes.length : 0;
  let vis = 0, visN = 0;
  const seenMask = new Uint8Array(N);
  for (let y = 0; y < H; y += 2) for (let x = 0; x < W; x += 2) { const i = id(x, y), d = Math.hypot(x - cx, y - cy); if (d < 8 * K || d > 30 * K || !walk(i)) continue; visN++; if (los(C, { x, y }, 1.7, 1.7)) { vis++; seenMask[i] = 1; } }
  M.hiddenPct = visN ? 1 - vis / visN : 0;
  M.structures = structures.length;

  const S = {
    foret: 0.35 * band(M.forestPct, 0.78, 0.9, 0.12) + 0.35 * band(M.deepPct, 0.38, 0.52, 0.1) + 0.3 * band(M.deepPatches, 4, 20, 3),
    degrade: (band(M.ring1, 0.15, o.nearForestMax, 0.2) + band(M.ring2, 0.7, 0.92, 0.2) + band(M.ring3, 0.88, 0.99, 0.15)) / 3,
    clairieres: 0.6 * band(M.clearings, 2, 4, 2) + 0.4 * (M.clearFar ? 1 : 0),
    relief: (band(M.dElev, 50 * o.height, 400, 40 * o.height) + band(M.terrace, 0, 0.06, 0.08) + band(M.steepPct, 0.12, 0.35, 0.15) + band(M.structures, 6, 14, 4)) / 4,
    angles: band(M.hiddenPct, 0.55, 0.85, 0.25),
    rondes: okR.length < 6 ? 0 : 0.6 * (T.map(t => band(t, o.roundMin, o.roundMax, 50)).reduce((a, b) => a + b, 0) / T.length) + 0.4 * band(M.cv, 0, 0.12, 0.18),
    isolement: 0.5 * band(M.s1MinDist, 22 * K, 999, 12 * K) + 0.5 * band(M.hidden, 4, 6, 3),
    sombre: band(M.darkS1, 2, 3, 2),
    carrefours: band(M.pairs, 5, 15, 4),
    traversee: 0.5 * band(M.leg1Forest, 0.5, 1, 0.25) + 0.5 * band(M.leg1Time, o.legMin, 130, 25),
    guet: (band(M.guetProche, o.postNearMin, 0.45, 0.12) + band(M.guetLoin, o.postFarMin, 0.7, 0.15) + band(M.guetLoin2, o.postFar2Min, 0.7, 0.15)) / 3,
    lanternes: 0.6 * band(M.litCov, 0.85, 1, 0.4) + 0.4 * band(M.isoDark, 0.75, 1, 0.5),
    prison: M.prisonVue ? 1 : 0,
    maisons: (band(M.homeSpread, 8 * Q, 18, 4 * Q) + band(M.homesFar, 4, 6, 2) + band(M.homesSeen, 0.4, 0.75, 0.3)) / 3,
  };
  let sw = 0, ss = 0; for (const c of CRITERES) { sw += c.w; ss += c.w * S[c.id]; }
  const missing = ['nassesBas', 'nassesHaut', 'mine', 'lac', 'moulin', 'lisiere', 'champA', 'champB', 'coupeA', 'coupeB', 'piegesA', 'piegesB', 'noyeraie', 'etang', 'carreau', 'galerie', 'forge', 'garde', 'prison', 'eglise'].filter(k => !P[k]);
  let score = 100 * ss / sw;
  if (missing.length || broken.length) score *= 0.3;

  return {
    seed, seedIn: String(seedIn), opts: o, W, H, cell: CELL_M, cx, cy, side, up: [ux, uy],
    h, hm, slope, bio, water, road, bridge, river, roads, trails, P, ring, homes, rondes, lanterns, guet, isolated, structures, passages, wall, bare, seenMask, guetMask,
    M, S, score: Math.round(score * 10) / 10, missing, broken: [...new Set(broken)],
  };
}

function toJSON(m) {
  const pts = Object.values(m.P).map(p => ({ id: p.key, nom: p.nom, x: p.x, y: p.y, altitude_m: Math.round(m.hm[p.y * m.W + p.x] * 10) / 10 }));
  const enc = path => path.map(c => [c % m.W, (c / m.W) | 0]);
  let hmax = 0; for (const v of m.hm) hmax = Math.max(hmax, v);
  return {
    graine: m.seedIn, note: m.score, case_m: m.cell, largeur: m.W, hauteur: m.H,
    altitude_max_m: Math.round(hmax),
    hauteurs_0_255: Array.from(m.hm, v => Math.round(v / hmax * 255)),
    biomes: Array.from(m.bio), biomes_codes: B,
    lieux: pts,
    routes: m.roads.map(enc), sentiers: m.trails.map(enc), riviere: enc(m.river),
    lanternes: m.lanterns.map(l => [l.x, l.y]),
    structures: m.structures.map(s => Object.fromEntries(Object.entries(s).map(([k, v]) => [k, typeof v === 'number' ? Math.round(v * 100) / 100 : v]))),
    ...(m.passages.length ? { passages: m.passages.map(p => ({ type: p.type, de: [p.a % m.W, (p.a / m.W) | 0], a: [p.b % m.W, (p.b / m.W) | 0], m: Math.round(p.longueur_m || p.hauteur_m) })) } : {}),
    rondes: m.rondes.map(r => ({ metier: r.nom, options: r.opts.map(op => op && { etapes: [op.s1, op.s2, op.s3], secondes: Math.round(op.t * 5 / m.opts.roadSpeed) }) })),
  };
}

const API = { generate, toJSON, METIERS, CRITERES, BIOMES: B, DEF, hashSeed };
if (typeof module !== 'undefined' && module.exports) module.exports = API; else root.VillageGen = API;
})(typeof window !== 'undefined' ? window : globalThis);
