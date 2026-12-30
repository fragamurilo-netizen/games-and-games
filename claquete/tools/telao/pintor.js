// Pintor: a caixa de tintas dos telões. Roda dentro da página (Chromium sem janela) e desenha tudo em canvas 2D:
// perspectiva de um ponto, luz com desfoque e mistura, tecido, madeira, janelas, cidade, poeira.
// Nada aqui vem de fotografia. Cada cenário é uma função em cenas.js que recebe um Pintor.
'use strict';
const TAU = Math.PI * 2;
const lerp = (a, b, t) => a + (b - a) * t;
const lim = (v, a = 0, b = 1) => Math.max(a, Math.min(b, v));
function mulberry(a) { return () => { a |= 0; a = a + 0x6D2B79F5 | 0; let t = Math.imul(a ^ a >>> 15, 1 | a); t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t; return ((t ^ t >>> 14) >>> 0) / 4294967296; }; }
function hex(c) { if (Array.isArray(c)) return c; let h = c.replace('#', ''); if (h.length === 3) h = [...h].map(x => x + x).join(''); return [0, 2, 4].map(i => parseInt(h.substr(i, 2), 16)); }
const cor = (c, a = 1) => { const q = hex(c); return `rgba(${q[0] | 0},${q[1] | 0},${q[2] | 0},${a})`; };
const mistura = (a, b, t) => { const p = hex(a), q = hex(b); return [0, 1, 2].map(i => lerp(p[i], q[i], t)); };
const claro = (c, t) => mistura(c, '#ffffff', t);
const escuro = (c, t) => mistura(c, '#000000', t);

class Pintor {
  constructor(w, h, semente = 7) {
    this.w = w; this.h = h;
    this.tela = document.createElement('canvas'); this.tela.width = w; this.tela.height = h;
    this.x = this.tela.getContext('2d'); this.pilha = [];
    this.r = mulberry(semente);
    this.cam({});
  }
  // ---------- acaso
  n(a = 1, b) { return b === undefined ? this.r() * a : lerp(a, b, this.r()); }
  um(v) { return v[Math.floor(this.r() * v.length)]; }
  // ---------- câmera de um ponto de fuga: x para a direita, y para cima, z para longe, em metros
  cam({ vx = 0.5, vy = 0.45, f = 1100, alt = 1.6 }) { this.vx = vx * this.w; this.vy = vy * this.h; this.f = f * this.w / 1920; this.alt = alt; return this; }
  p(x, y, z) { const k = this.f / Math.max(0.05, z); return [this.vx + x * k, this.vy - (y - this.alt) * k]; }
  k(z) { return this.f / z; }
  // ---------- camadas: tudo que o fn desenha é composto de uma vez, com desfoque, mistura e transparência
  camada(fn, { borrao = 0, modo = 'source-over', alfa = 1, recorte = null } = {}) {
    const c = document.createElement('canvas'); c.width = this.w; c.height = this.h;
    const antes = this.x; this.x = c.getContext('2d'); fn(this); const feito = this.x; this.x = antes;
    this.x.save(); if (recorte) { this.x.beginPath(); recorte(this.x); this.x.clip(); }
    this.x.globalCompositeOperation = modo; this.x.globalAlpha = alfa; if (borrao) this.x.filter = `blur(${borrao}px)`;
    this.x.drawImage(c, 0, 0); this.x.restore(); return feito.canvas;
  }
  // ---------- preenchimentos
  linear(x0, y0, x1, y1, paradas) { const g = this.x.createLinearGradient(x0, y0, x1, y1); for (const [o, c, a = 1] of paradas) g.addColorStop(o, cor(c, a)); return g; }
  radial(x, y, r, paradas, x2 = x, y2 = y) { const g = this.x.createRadialGradient(x2, y2, 0, x, y, r); for (const [o, c, a = 1] of paradas) g.addColorStop(o, cor(c, a)); return g; }
  tinta(c) { this.x.fillStyle = Array.isArray(c) || typeof c === 'string' && c[0] === '#' ? cor(c) : c; }
  ret(x, y, w, h, c) { this.tinta(c); this.x.fillRect(x, y, w, h); }
  redondo(x, y, w, h, r, c) { this.tinta(c); this.x.beginPath(); this.x.roundRect(x, y, w, h, r); this.x.fill(); }
  poli(pts, c) { this.tinta(c); const x = this.x; x.beginPath(); pts.forEach((q, i) => i ? x.lineTo(q[0], q[1]) : x.moveTo(q[0], q[1])); x.closePath(); x.fill(); }
  traco(pts, c, l = 2, fecha = false) { const x = this.x; x.strokeStyle = Array.isArray(c) || c[0] === '#' ? cor(c) : c; x.lineWidth = l; x.lineJoin = x.lineCap = 'round'; x.beginPath(); pts.forEach((q, i) => i ? x.lineTo(q[0], q[1]) : x.moveTo(q[0], q[1])); if (fecha) x.closePath(); x.stroke(); }
  curva(pts, c, l = 2) { const x = this.x; x.strokeStyle = Array.isArray(c) || c[0] === '#' ? cor(c) : c; x.lineWidth = l; x.lineCap = 'round'; x.beginPath(); x.moveTo(...pts[0]); for (let i = 1; i < pts.length - 1; i++) { const m = [(pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2]; x.quadraticCurveTo(...pts[i], ...m); } x.lineTo(...pts[pts.length - 1]); x.stroke(); }
  oval(x, y, rx, ry, c, giro = 0) { this.tinta(c); this.x.beginPath(); this.x.ellipse(x, y, Math.max(0.1, rx), Math.max(0.1, ry), giro, 0, TAU); this.x.fill(); }
  anel(x, y, rx, ry, c, l = 2, giro = 0) { this.x.strokeStyle = Array.isArray(c) || c[0] === '#' ? cor(c) : c; this.x.lineWidth = l; this.x.beginPath(); this.x.ellipse(x, y, rx, ry, giro, 0, TAU); this.x.stroke(); }
  estrela(x, y, r, c, k = 0.42, giro = 0) { const v = []; for (let i = 0; i < 10; i++) { const a = giro - Math.PI / 2 + i * Math.PI / 5, q = i % 2 ? r * k : r; v.push([x + q * Math.cos(a), y + q * Math.sin(a)]); } this.poli(v, c); }
  texto(t, x, y, tam, fam, c, { anc = 'center', esp = 0, giro = 0, peso = '', sx = 1 } = {}) { const g = this.x; g.save(); g.translate(x, y); g.rotate(giro); g.scale(sx, 1); g.font = `${peso} ${tam}px ${fam}`; g.textAlign = anc; g.letterSpacing = esp + 'px'; this.tinta(c); const novo = this.troca && this.troca[t]; if (this.troca && !novo && globalThis.FALTAS && /[A-Za-zÀ-ÿ]{3}/.test(t)) globalThis.FALTAS(t); if (novo) { const l0 = g.measureText(t).width * 1.04, l1 = g.measureText(novo).width; if (l1 > l0) g.scale(l0 / l1, Math.max(l0 / l1, 0.82)); this.trocou = true; } g.fillText(novo || t, 0, 0); g.restore(); }
  // ---------- luz
  luz(x, y, r, c, a = 1, ry = r, modo = 'screen') { const g = this.x; g.save(); g.globalCompositeOperation = modo; g.translate(x, y); g.scale(1, ry / r); g.fillStyle = (() => { const q = g.createRadialGradient(0, 0, 0, 0, 0, r); q.addColorStop(0, cor(c, a)); q.addColorStop(0.18, cor(c, a * 0.62)); q.addColorStop(0.42, cor(c, a * 0.25)); q.addColorStop(0.72, cor(c, a * 0.06)); q.addColorStop(1, cor(c, 0)); return q; })(); g.beginPath(); g.arc(0, 0, r, 0, TAU); g.fill(); g.restore(); }
  sombra(x, y, rx, ry, a = 0.5, borrao = 18) { this.camada(p => p.oval(x, y, rx, ry, cor('#000000', a)), { borrao }); }
  // Facho: de uma abertura estreita até uma larga, some no caminho
  feixe(x0, y0, l0, x1, y1, l1, c, a = 0.5, borrao = 10, fim = 0) {
    this.camada(p => { const dx = x1 - x0, dy = y1 - y0, d = Math.hypot(dx, dy), nx = -dy / d, ny = dx / d; p.poli([[x0 + nx * l0 / 2, y0 + ny * l0 / 2], [x0 - nx * l0 / 2, y0 - ny * l0 / 2], [x1 - nx * l1 / 2, y1 - ny * l1 / 2], [x1 + nx * l1 / 2, y1 + ny * l1 / 2]], p.linear(x0, y0, x1, y1, [[0, c, a], [0.35, c, a * 0.5], [1, c, a * fim]])); }, { borrao, modo: 'screen' });
  }
  poeira(n, x0, y0, x1, y1, c = '#fff1d0', a = 0.5, tam = 2.2) { this.camada(p => { for (let i = 0; i < n; i++) { const r = p.n(0.4, tam) * (p.r() < 0.06 ? 2.6 : 1); p.oval(p.n(x0, x1), p.n(y0, y1), r, r, cor(c, a * p.n(0.15, 1))); } }, { modo: 'screen', borrao: 0.6 }); }
  bokeh(n, x0, y0, x1, y1, cores, rmin = 14, rmax = 46, a = 0.22) { this.camada(p => { for (let i = 0; i < n; i++) { const r = p.n(rmin, rmax), x = p.n(x0, x1), y = p.n(y0, y1), c = p.um(cores), q = a * p.n(0.4, 1); p.oval(x, y, r, r, cor(c, q)); p.anel(x, y, r, r, cor(c, q * 0.8), 1.5); } }, { modo: 'screen', borrao: 1.6 }); }
  // ---------- acabamento
  vinheta(a = 0.7, x = 0.5, y = 0.45, r = 0.78) { this.ret(0, 0, this.w, this.h, this.radial(this.w * x, this.h * y, this.w * r, [[0, '#000000', 0], [0.45, '#000000', 0], [1, '#000000', a]])); }
  banho(c, a = 0.2, modo = 'soft-light') { this.x.save(); this.x.globalCompositeOperation = modo; this.ret(0, 0, this.w, this.h, cor(c, a)); this.x.restore(); }
  // Mancha irregular de pincel sobre a tela inteira, para tirar o liso do computador
  manchas(a = 0.10, escala = 1, modo = 'soft-light') {
    const t = Pintor.ruido(this.r); this.x.save(); this.x.globalCompositeOperation = modo; this.x.globalAlpha = a; this.x.imageSmoothingQuality = 'high';
    this.x.drawImage(t, 0, 0, t.width, t.height, 0, 0, this.w * escala, this.h * escala * 1.3); this.x.restore();
  }
  static ruido(r) {
    const n = 256, c = document.createElement('canvas'); c.width = c.height = n; const g = c.getContext('2d'), d = g.createImageData(n, n), a = new Float32Array(n * n);
    for (let o = 0, passo = 64, f = 1; passo >= 2; passo /= 2, f *= 0.58, o++) { const m = n / passo, v = Array.from({ length: m * m }, () => r()); for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) { const fx = x / passo, fy = y / passo, ix = fx | 0, iy = fy | 0, s = t => t * t * (3 - 2 * t), tx = s(fx - ix), ty = s(fy - iy), q = (i, j) => v[(j % m) * m + i % m]; a[y * n + x] += f * lerp(lerp(q(ix, iy), q(ix + 1, iy), tx), lerp(q(ix, iy + 1), q(ix + 1, iy + 1), tx), ty); } }
    let mn = 9, mx = -9; for (const v of a) { mn = Math.min(mn, v); mx = Math.max(mx, v); }
    for (let i = 0; i < a.length; i++) { const v = (a[i] - mn) / (mx - mn) * 255; d.data.set([v, v, v, 255], i * 4); } g.putImageData(d, 0, 0); return c;
  }
  // Ruído recortado em uma forma: madeira velha, concreto, tijolo sujo
  grao(pts, a = 0.25, modo = 'overlay', ex = 1, ey = 1) { const t = Pintor.ruido(this.r), g = this.x; g.save(); g.beginPath(); pts.forEach((q, i) => i ? g.lineTo(...q) : g.moveTo(...q)); g.clip(); g.globalCompositeOperation = modo; g.globalAlpha = a; const xs = pts.map(q => q[0]), ys = pts.map(q => q[1]), x0 = Math.min(...xs), y0 = Math.min(...ys), w = Math.max(...xs) - x0, h = Math.max(...ys) - y0; for (let y = y0; y < y0 + h; y += 256 * ey) for (let x = x0; x < x0 + w; x += 256 * ex) g.drawImage(t, x, y, 256 * ex + 1, 256 * ey + 1); g.restore(); }

  // ---------- peças em perspectiva
  quad(a, b, c, d, t) { this.poli([this.p(...a), this.p(...b), this.p(...c), this.p(...d)], t); return [a, b, c, d].map(q => this.p(...q)); }
  // Bloco: frente (z menor), topo se a câmera vê, lado visível. tons: {f, t, l}
  bloco(x0, x1, y0, y1, z0, z1, c, { topo, lado, frente, brilho = 0.1 } = {}) {
    const f = frente || c, t = topo || claro(c, 0.14), l = lado || escuro(c, 0.42);
    if (this.alt < y0) this.quad([x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], escuro(c, 0.6));
    if (x0 > 0 && this.p(x0, 0, z0)[0] > this.vx) this.quad([x0, y0, z0], [x0, y1, z0], [x0, y1, z1], [x0, y0, z1], l);
    if (x1 < 0) this.quad([x1, y0, z0], [x1, y1, z0], [x1, y1, z1], [x1, y0, z1], l);
    if (this.alt > y1) this.quad([x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1], t);
    const a = this.p(x0, y1, z0), b = this.p(x1, y0, z0);
    this.ret(a[0], a[1], b[0] - a[0], b[1] - a[1], this.linear(0, a[1], 0, b[1], [[0, claro(f, brilho)], [0.12, f], [1, escuro(f, 0.34)]]));
    return [a[0], a[1], b[0] - a[0], b[1] - a[1]];
  }
  // Chão de tábuas, ladrilho ou liso até o fundo
  chao({ x0 = -8, x1 = 8, z0 = 0.9, z1 = 12, y = 0, c = '#4a3020', tipo = 'tabua', passo = 0.32, c2 = null, junta = 0.35 } = {}) {
    const a = this.p(0, y, z1)[1], b = this.p(0, y, z0)[1];
    this.poli([this.p(x0, y, z1), this.p(x1, y, z1), this.p(x1, y, z0), this.p(x0, y, z0)], this.linear(0, a, 0, b, [[0, escuro(c, 0.5)], [0.3, c], [1, escuro(c, 0.25)]]));
    if (tipo === 'tabua') { let i = 0; for (let x = x0; x < x1; x += passo, i++) { const t = this.n(-0.12, 0.12); this.quad([x, y, z1], [x + passo, y, z1], [x + passo, y, z0], [x, y, z0], t > 0 ? cor('#ffffff', t * 0.4) : cor('#000000', -t * 1.6)); this.traco([this.p(x, y, z1), this.p(x, y, z0)], cor('#000000', junta), 1.2); for (let z = z0 + this.n(2); z < z1; z += this.n(1.6, 3.4)) this.traco([this.p(x, y, z), this.p(x + passo, y, z)], cor('#000000', junta * 0.8), 1); } }
    if (tipo === 'xadrez') for (let i = 0, x = x0; x < x1; x += passo, i++) for (let j = 0, z = z0; z < z1; z += passo, j++) if ((i + j) % 2) this.quad([x, y, z], [x + passo, y, z], [x + passo, y, z + passo], [x, y, z + passo], c2 || cor('#ffffff', 0.12));
    if (tipo === 'ladrilho') { for (let x = x0; x <= x1; x += passo) this.traco([this.p(x, y, z1), this.p(x, y, z0)], cor('#000000', junta), 1.2); for (let z = z0; z <= z1; z += passo) this.traco([this.p(x0, y, z), this.p(x1, y, z)], cor('#000000', junta), 1); }
  }
  // Reflexo no chão molhado ou encerado: copia de cabeça para baixo o que está acima da linha y
  reflexo(y, altura, a = 0.35, borrao = 6, modo = 'screen', estica = 1) { const c = document.createElement('canvas'); c.width = this.w; c.height = altura; const g = c.getContext('2d'); g.translate(0, altura); g.scale(1, -1); g.drawImage(this.tela, 0, y - altura / estica, this.w, altura / estica, 0, 0, this.w, altura); g.setTransform(1, 0, 0, 1, 0, 0); g.globalCompositeOperation = 'destination-in'; const q = g.createLinearGradient(0, 0, 0, altura); q.addColorStop(0, 'rgba(0,0,0,1)'); q.addColorStop(1, 'rgba(0,0,0,0)'); g.fillStyle = q; g.fillRect(0, 0, this.w, altura); this.x.save(); this.x.globalCompositeOperation = modo; this.x.globalAlpha = a; this.x.filter = `blur(${borrao}px)`; this.x.drawImage(c, 0, y); this.x.restore(); }
  // Cortina de veludo com dobras
  cortina(x, y, w, h, c, { dobras = 12, onda = 10, luz = 0.5, barra = null, vira = 0 } = {}) {
    const g = this.x; g.save(); g.beginPath(); g.moveTo(x, y); g.lineTo(x + w, y);
    if (vira > 0) { g.bezierCurveTo(x + w, y + h * 0.45, x + w * (1 - vira * 0.3), y + h * 0.7, x + w * (1 - vira), y + h); } else if (vira < 0) { g.lineTo(x + w, y + h); } else g.lineTo(x + w, y + h);
    for (let i = dobras; i >= 0; i--) { const t = i / dobras, bx = (vira < 0 ? lerp(x - w * vira, x + w, t) : lerp(x, x + w * (1 - vira), t)); g.quadraticCurveTo(bx + w / dobras / 2, y + h + onda, bx, y + h); }
    if (vira < 0) g.bezierCurveTo(x - w * vira * 0.3, y + h * 0.7, x, y + h * 0.45, x, y); g.closePath(); g.clip();
    this.ret(x, y, w, h + onda * 2, this.linear(0, y, 0, y + h, [[0, escuro(c, 0.55)], [0.25, c], [1, escuro(c, 0.35)]]));
    for (let i = 0; i < dobras; i++) { const l = w / dobras, a = x + i * l + this.n(-l * 0.1, l * 0.1), q = this.linear(a, 0, a + l, 0, [[0, '#000000', 0.55], [0.32, claro(c, 0.55), luz * 0.5], [0.46, claro(c, 0.8), luz * 0.34], [0.7, '#000000', 0.1], [1, '#000000', 0.6]]); if (vira) { const k = v => vira > 0 ? x + (v - x) * (1 - vira) : x + w - (x + w - v) * (1 + vira); g.fillStyle = q; g.beginPath(); g.moveTo(a, y); g.lineTo(a + l * 1.02, y); g.bezierCurveTo(a + l, y + h * 0.5, k(a + l), y + h * 0.7, k(a + l), y + h + onda * 2); g.lineTo(k(a), y + h + onda * 2); g.bezierCurveTo(k(a), y + h * 0.7, a, y + h * 0.5, a, y); g.fill(); } else { this.ret(a, y, l * 1.02, h + onda * 2, q); } }
    if (barra) this.ret(x, y + h - 26, w, 9, cor(barra, 0.85));
    g.restore();
  }
  // Sanefa: o babado de cima, em gomos
  sanefa(x, y, w, h, c, { gomos = 7, franja = '#e8b84a' } = {}) {
    const l = w / gomos; for (let i = 0; i < gomos; i++) { const a = x + i * l, g = this.x; g.save(); g.beginPath(); g.moveTo(a, y); g.lineTo(a + l, y); g.lineTo(a + l, y + h * 0.5); g.quadraticCurveTo(a + l / 2, y + h * 1.45, a, y + h * 0.5); g.closePath(); g.clip(); this.ret(a, y, l, h * 1.2, this.radial(a + l / 2, y - h * 0.2, h * 1.3, [[0, claro(c, 0.2)], [0.6, c], [1, escuro(c, 0.55)]])); for (let k = 1; k < 5; k++) { g.strokeStyle = cor('#000000', 0.28); g.lineWidth = 5; g.beginPath(); g.moveTo(a + 4, y + h * 0.1 * k); g.quadraticCurveTo(a + l / 2, y + h * 0.2 * k + h * 0.36, a + l - 4, y + h * 0.1 * k); g.stroke(); } g.restore(); this.x.strokeStyle = cor(franja, 0.9); this.x.lineWidth = 6; this.x.beginPath(); this.x.moveTo(a, y + h * 0.5); this.x.quadraticCurveTo(a + l / 2, y + h * 1.45, a + l, y + h * 0.5); this.x.stroke(); }
  }
  // Quadro na parede com um cartaz inventado: manchas de cor, um símbolo e linhas de letra
  cartaz(x, y, w, h, { moldura = '#2a1c12', cores = null, brilho = 0.12, m = 0.05 } = {}) {
    const pal = cores || this.um([['#1d3557', '#e63946', '#f1faee'], ['#2b2d42', '#ef8354', '#edf2f4'], ['#3d1f2f', '#f2a65a', '#ffe8d6'], ['#143642', '#a1c181', '#fcca46'], ['#5f0f40', '#fb8b24', '#fff1d0'], ['#22333b', '#c6ac8f', '#eae0d5'], ['#0b3954', '#ff6663', '#e0ff4f'], ['#3a0f1b', '#d9a441', '#fff3d2']]);
    const b = Math.max(3, w * m); this.ret(x - b, y - b, w + b * 2, h + b * 2, this.linear(x, y, x + w, y + h, [[0, claro(moldura, 0.25)], [0.5, moldura], [1, escuro(moldura, 0.4)]]));
    const g = this.x; g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    this.ret(x, y, w, h, this.linear(x, y, x, y + h, [[0, claro(pal[0], 0.1)], [0.6, pal[0]], [1, escuro(pal[0], 0.5)]]));
    const t = Math.floor(this.n(7)), cx = x + w / 2, cy = y + h * 0.42;
    if (t === 0) { this.oval(cx, cy, w * 0.33, w * 0.33, pal[1]); this.poli([[x, y + h * 0.72], [x + w * 0.3, y + h * 0.45], [x + w * 0.55, y + h * 0.66], [x + w * 0.8, y + h * 0.4], [x + w, y + h * 0.7], [x + w, y + h], [x, y + h]], escuro(pal[0], 0.55)); }
    else if (t === 1) { for (let i = 0; i < 9; i++) this.poli([[cx, cy], [cx + Math.cos(i * TAU / 9) * w * 1.3, cy + Math.sin(i * TAU / 9) * w * 1.3], [cx + Math.cos((i + 0.5) * TAU / 9) * w * 1.3, cy + Math.sin((i + 0.5) * TAU / 9) * w * 1.3]], cor(pal[1], 0.75)); this.busto(cx, y + h * 0.86, w * 0.4, escuro(pal[0], 0.6)); }
    else if (t === 2) { this.busto(x + w * 0.36, y + h * 0.84, w * 0.36, pal[1]); this.busto(x + w * 0.66, y + h * 0.88, w * 0.32, escuro(pal[0], 0.6)); }
    else if (t === 3) { for (let i = 0; i < 6; i++) this.anel(cx, cy, w * 0.08 * (i + 1), w * 0.08 * (i + 1), cor(pal[1], 0.9), w * 0.025); this.oval(cx, cy, w * 0.05, w * 0.05, pal[2]); }
    else if (t === 4) { this.poli([[x, y + h * 0.25], [x + w, y + h * 0.05], [x + w, y + h * 0.4], [x, y + h * 0.62]], pal[1]); this.busto(cx, y + h * 0.84, w * 0.3, escuro(pal[0], 0.65)); }
    else if (t === 5) { this.oval(cx, y + h * 0.3, w * 0.2, w * 0.2, pal[2]); for (let i = 0; i < 7; i++) this.ret(x + w * (0.06 + i * 0.13), y + h * this.n(0.4, 0.62), w * 0.11, h, escuro(pal[0], 0.5)); }
    else { this.estrela(cx, cy, w * 0.36, pal[1]); this.busto(cx, y + h * 0.86, w * 0.26, escuro(pal[0], 0.7)); }
    this.ret(x, y + h * 0.78, w, h * 0.22, this.linear(0, y + h * 0.7, 0, y + h, [[0, pal[0], 0], [0.5, escuro(pal[0], 0.4), 0.95], [1, escuro(pal[0], 0.6), 1]]));
    this.ret(x + w * 0.12, y + h * 0.83, w * 0.76, h * 0.055, pal[2]); this.ret(x + w * 0.22, y + h * 0.905, w * 0.56, h * 0.018, cor(pal[2], 0.6)); this.ret(x + w * 0.28, y + h * 0.935, w * 0.44, h * 0.014, cor(pal[2], 0.45));
    this.poli([[x, y], [x + w * 0.55, y], [x + w * 0.1, y + h], [x, y + h]], cor('#ffffff', brilho)); g.restore();
  }
  // Silhueta de gente, sempre genérica
  busto(x, base, r, c) { this.tinta(c); const g = this.x; g.beginPath(); g.moveTo(x - r, base); g.bezierCurveTo(x - r * 0.95, base - r * 0.62, x - r * 0.3, base - r * 0.62, x - r * 0.26, base - r * 0.86); g.lineTo(x + r * 0.26, base - r * 0.86); g.bezierCurveTo(x + r * 0.3, base - r * 0.62, x + r * 0.95, base - r * 0.62, x + r, base); g.closePath(); g.fill(); g.beginPath(); g.ellipse(x, base - r * 1.28, r * 0.4, r * 0.52, 0, 0, TAU); g.fill(); }
  figura(x, base, h, c, { braco = 0, saia = false, chapeu = false, vira = 1, senta = false } = {}) {
    const g = this.x, u = h / 7.6; g.save(); g.translate(x, base); g.scale(vira, 1); this.tinta(c);
    const o = (a, b, rx, ry, q = 0) => { g.beginPath(); g.ellipse(a * u, b * u, rx * u, ry * u, q, 0, TAU); g.fill(); };
    o(0, -7.05, 0.42, 0.55); g.fillRect(-0.16 * u, -6.6 * u, 0.32 * u, 0.4 * u);
    g.beginPath(); g.moveTo(-0.92 * u, -5.95 * u); g.quadraticCurveTo(0, -6.55 * u, 0.92 * u, -5.95 * u); g.lineTo(0.66 * u, -4.0 * u); g.lineTo(saia ? 1.05 * u : 0.7 * u, saia ? -1.9 * u : -3.4 * u); g.lineTo(saia ? -1.05 * u : -0.7 * u, saia ? -1.9 * u : -3.4 * u); g.lineTo(-0.66 * u, -4.0 * u); g.closePath(); g.fill();
    if (!senta) { g.beginPath(); g.moveTo(-0.68 * u, -3.7 * u); g.lineTo(-0.1 * u, -3.7 * u); g.lineTo(-0.2 * u, 0); g.lineTo(-0.72 * u, 0); g.closePath(); g.fill(); g.beginPath(); g.moveTo(0.68 * u, -3.7 * u); g.lineTo(0.05 * u, -3.7 * u); g.lineTo(0.24 * u, 0); g.lineTo(0.76 * u, 0); g.closePath(); g.fill(); }
    g.lineCap = 'round'; g.lineWidth = 0.38 * u; g.strokeStyle = g.fillStyle;
    const linha = v => { g.beginPath(); v.forEach((q, i) => i ? g.lineTo(q[0] * u, q[1] * u) : g.moveTo(q[0] * u, q[1] * u)); g.stroke(); };
    linha(braco === 1 ? [[0.78, -5.8], [1.5, -6.5], [1.3, -7.6]] : braco === 2 ? [[0.78, -5.8], [1.6, -5.0], [2.3, -5.6]] : [[0.82, -5.8], [1.05, -4.6], [0.92, -3.3]]); linha(braco === 2 ? [[-0.78, -5.8], [-0.2, -4.9], [1.2, -5.3]] : [[-0.82, -5.8], [-1.05, -4.6], [-0.92, -3.3]]);
    if (chapeu) { g.fillRect(-0.78 * u, -7.42 * u, 1.56 * u, 0.13 * u); g.fillRect(-0.42 * u, -7.95 * u, 0.84 * u, 0.6 * u); }
    g.restore();
  }
  // Janelas acesas de cidade ao longe
  cidade(base, alt, { n = 26, c = '#1b2038', acesas = ['#ffd58a', '#ffe7b8', '#ffb562', '#bcd7ff'], dens = 0.4, x0 = 0, x1 = this.w, lmin = 34, lmax = 110, jw = 5, neblina = null } = {}) {
    let x = x0; while (x < x1) { const w = this.n(lmin, lmax), h = alt * this.n(0.25, 1) * (0.7 + 0.3 * Math.sin((x - x0) / (x1 - x0) * Math.PI)); this.ret(x, base - h, w, h + 4, this.linear(0, base - h, 0, base, [[0, claro(c, 0.05)], [1, neblina || escuro(c, 0.2)]])); if (this.r() < 0.18) this.ret(x + w * 0.45, base - h - h * 0.18, 3, h * 0.18, c); if (this.r() < 0.3) this.ret(x + w * 0.2, base - h - 10, w * 0.6, 12, c);
      const d = dens * this.n(0.3, 1.3); for (let yy = base - h + jw * 1.6; yy < base - jw; yy += jw * 2.1) for (let xx = x + jw; xx < x + w - jw; xx += jw * 1.9) if (this.r() < d) this.ret(xx, yy, jw, jw * 1.2, cor(this.um(acesas), this.n(0.25, 0.95))); x += w * this.n(0.85, 1.08); }
  }
  estrelas(n, y1, a = 0.8) { for (let i = 0; i < n; i++) { const r = this.n(0.4, 1.5) * (this.r() < 0.04 ? 1.8 : 1); this.oval(this.n(this.w), this.n(y1) * this.n(0.3, 1), r, r, cor(this.um(['#ffffff', '#dfe9ff', '#fff0d5']), a * this.n(0.2, 1))); } }
  palmeira(x, base, h, c, { incl = 0, folhas = 13 } = {}) {
    const g = this.x, tx = x + incl * h, ty = base - h; this.tinta(c); g.beginPath(); g.moveTo(x - h * 0.022, base); g.quadraticCurveTo(x + incl * h * 0.2 - h * 0.012, base - h * 0.5, tx - h * 0.009, ty); g.lineTo(tx + h * 0.009, ty); g.quadraticCurveTo(x + incl * h * 0.2 + h * 0.014, base - h * 0.5, x + h * 0.022, base); g.fill();
    for (let i = 0; i < folhas; i++) { const a = -Math.PI * (0.02 + 0.96 * i / (folhas - 1)) + this.n(-0.1, 0.1), l = h * this.n(0.24, 0.34), ex = tx + Math.cos(a) * l, ey = ty + Math.sin(a) * l * 0.62 + l * 0.42, mx = tx + Math.cos(a) * l * 0.55, my = ty + Math.sin(a) * l * 0.95; g.strokeStyle = cor(c); g.lineWidth = Math.max(1, h * 0.006); g.beginPath(); g.moveTo(tx, ty); g.quadraticCurveTo(mx, my, ex, ey); g.stroke(); for (let k = 0.12; k < 1; k += 0.045) { const px = (1 - k) * (1 - k) * tx + 2 * (1 - k) * k * mx + k * k * ex, py = (1 - k) * (1 - k) * ty + 2 * (1 - k) * k * my + k * k * ey, q = l * 0.3 * Math.sin(Math.PI * Math.min(1, k * 0.9 + 0.12)); g.beginPath(); g.moveTo(px, py); g.lineTo(px + Math.cos(a) * q * 0.35 + this.n(-2, 2), py + q); g.moveTo(px, py); g.lineTo(px + Math.cos(a) * q * 0.75, py + q * 0.42 * (Math.sin(a) + 0.6)); g.stroke(); } }
  }
  // Estante cheia: livros, latas ou pastas
  estante(x, y, w, h, { andares = 5, madeira = '#3a2416', tipo = 'livros', luzc = null } = {}) {
    this.ret(x, y, w, h, escuro(madeira, 0.55)); const b = Math.max(4, w * 0.03), a = (h - b) / andares;
    for (let i = 0; i < andares; i++) { const y0 = y + b + i * a, y1 = y0 + a - b; let px = x + b * 1.4; const cs = ['#7a2b2b', '#28465f', '#4b5f3a', '#b08a3f', '#5a3b52', '#8c5a34', '#cdbf9c', '#2f3a44'];
      while (px < x + w - b * 2) { if (tipo === 'livros') { const l = this.n(a * 0.07, a * 0.17), t = (a - b) * this.n(0.62, 0.92); if (px + l > x + w - b) break; if (this.r() < 0.06) { px += l * 2.2; continue; } const c = this.um(cs); this.ret(px, y1 - t, l - 1, t, this.linear(px, 0, px + l, 0, [[0, escuro(c, 0.35)], [0.35, claro(c, 0.12)], [1, escuro(c, 0.45)]])); if (l > 7) { this.ret(px + 1, y1 - t * 0.82, l - 3, 2, cor('#e9c98a', 0.55)); this.ret(px + 1, y1 - t * 0.3, l - 3, 2, cor('#e9c98a', 0.4)); } px += l; }
        else { const l = a * 0.92; if (px + l > x + w - b) break; const n = 5 + Math.floor(this.n(4)), e = (a - b) * 0.92 / 9; for (let k = 0; k < n; k++) { const yy = y1 - (k + 1) * e, c = this.um(['#8d949b', '#a7aeb4', '#6f7780', '#b99a55', '#7d5a45']); this.redondo(px + 3, yy, l - 8, e - 1.5, 3, this.linear(px, 0, px + l, 0, [[0, escuro(c, 0.5)], [0.3, claro(c, 0.3)], [0.55, c], [1, escuro(c, 0.6)]])); if (this.r() < 0.5) this.ret(px + l * 0.3, yy + e * 0.25, l * 0.3, e * 0.4, cor('#f1e8d3', 0.7)); } px += l; } }
      this.ret(x, y1, w, b, this.linear(0, y1, 0, y1 + b, [[0, claro(madeira, 0.2)], [1, escuro(madeira, 0.3)]])); this.ret(x, y0, w, a * 0.35, this.linear(0, y0, 0, y0 + a * 0.35, [[0, '#000000', 0.55], [1, '#000000', 0]])); }
    for (const px of [x, x + w - b]) this.ret(px, y, b, h, this.linear(px, 0, px + b, 0, [[0, claro(madeira, 0.16)], [1, escuro(madeira, 0.35)]]));
    this.ret(x - b * 0.4, y - b * 0.6, w + b * 0.8, b * 1.2, claro(madeira, 0.1)); if (luzc) this.luz(x + w / 2, y, w * 0.7, luzc, 0.4, h * 0.6);
  }
  tijolo(x, y, w, h, c, { l = 46, a = 18, rejunte = 0.45 } = {}) { this.ret(x, y, w, h, escuro(c, rejunte)); for (let j = 0; j * a < h; j++) for (let i = -1; i * l < w; i++) { const px = x + i * l + (j % 2 ? l / 2 : 0), t = this.n(-0.16, 0.13), g = this.x; const x0 = Math.max(x, px + 1), x1 = Math.min(x + w, px + l - 1); if (x1 <= x0) continue; g.fillStyle = cor(t > 0 ? claro(c, t) : escuro(c, -t * 1.6)); g.fillRect(x0, y + j * a + 1, x1 - x0, Math.min(a - 2, y + h - (y + j * a + 1))); } }
  // Lâmpada redonda de letreiro ou espelho
  lampada(x, y, r, c = '#ffe2a0', a = 1) { this.luz(x, y, r * 7, c, 0.42 * a); this.luz(x, y, r * 2.8, '#fff3cf', 0.8 * a); this.oval(x, y, r, r, this.radial(x, y, r, [[0, '#ffffff'], [0.6, '#fff4d2'], [1, c]])); }
  // Refletor de estúdio visto de lado, com o facho
  refletor(x, y, t, giro, { c = '#24262c', luzc = '#ffe6b0', alcance = 900, abre = 0.5, a = 0.42, tripe = 0 } = {}) {
    const g = this.x, dx = Math.cos(giro), dy = Math.sin(giro); if (alcance) this.feixe(x + dx * t * 0.7, y + dy * t * 0.7, t * 0.8, x + dx * alcance, y + dy * alcance, alcance * abre, luzc, a, 14);
    if (tripe) { this.traco([[x, y], [x, y + tripe]], '#15161a', t * 0.1); this.traco([[x, y + tripe * 0.55], [x - t * 1.1, y + tripe]], '#15161a', t * 0.07); this.traco([[x, y + tripe * 0.55], [x + t * 1.1, y + tripe]], '#15161a', t * 0.07); }
    g.save(); g.translate(x, y); g.rotate(giro); this.redondo(-t * 0.75, -t * 0.42, t * 1.2, t * 0.84, t * 0.16, this.linear(0, -t * 0.42, 0, t * 0.42, [[0, claro(c, 0.35)], [0.4, c], [1, escuro(c, 0.5)]])); for (let i = 0; i < 5; i++) this.ret(-t * 0.62 + i * t * 0.13, -t * 0.42, t * 0.04, t * 0.84, cor('#000000', 0.4)); this.poli([[t * 0.42, -t * 0.42], [t * 0.86, -t * 0.72], [t * 0.86, -t * 0.62], [t * 0.44, -t * 0.32]], escuro(c, 0.2)); this.poli([[t * 0.42, t * 0.42], [t * 0.86, t * 0.72], [t * 0.86, t * 0.62], [t * 0.44, t * 0.32]], escuro(c, 0.45)); this.oval(t * 0.46, 0, t * 0.1, t * 0.36, '#fff6da'); g.restore(); if (alcance) this.luz(x + dx * t * 0.5, y + dy * t * 0.5, t * 2.2, luzc, 0.75);
  }
}
if (typeof module !== 'undefined') module.exports = { Pintor };
