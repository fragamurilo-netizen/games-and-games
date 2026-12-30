// A mesa da presidência vista de cima, em peças soltas: o tampo, o livro-caixa, a bandeja, a carta do conselho e os objetos que levam
// a outros lugares. Tudo em branco: números, nomes e recados são escritos pelo jogo. A luz vem sempre do alto, à esquerda.
'use strict';
const solto = (w, h, fn) => Object.assign(fn, { w, h, q: 0.9 });
// Põe uma peça girada, com o próprio sistema de medida.
const posto = (P, x, y, a, fn) => { const g = P.x; g.save(); g.translate(x, y); g.rotate(a); fn(); g.restore(); };
const caida = (P, fn, dx = 8, dy = 12, borrao = 11, a = 0.6) => { const g = P.x.getTransform ? P.x.getTransform() : null; P.camada(p => { if (g) p.x.setTransform(g); p.x.translate(dx, dy); fn(p, cor('#120804', a)); }, { borrao }); };
const semGiro = (P, fn) => { const g = P.x.getTransform(); P.x.setTransform(1, 0, 0, 1, 0, 0); fn(g); P.x.setTransform(g); };
// Sombra solta de qualquer forma, respeitando o giro da peça.
const sombraDe = (P, fn, dx = 7, dy = 11, borrao = 9, a = 0.6) => semGiro(P, g => P.camada(p => { p.x.translate(dx, dy); p.x.transform(g.a, g.b, g.c, g.d, g.e, g.f); fn(p, cor('#120804', a)); }, { borrao }));
const latao = (P, x0, y0, x1, y1) => P.linear(x0, y0, x1, y1, [[0, '#fff0bd'], [0.18, '#e6bd68'], [0.46, '#a87630'], [0.62, '#d8ab58'], [0.82, '#8a5c22'], [1, '#5a3a14']]);
function costura(P, pts, c, passo = 9, l = 2.2) { const g = P.x; g.save(); g.setLineDash([passo * 0.6, passo * 0.4]); P.traco(pts, c, l, true); g.restore(); }
function papelVelho(P, x, y, w, h, c, { bordas = 0.3, manchas = 22 } = {}) {
  P.ret(x, y, w, h, P.linear(x, y, x + w, y + h, [[0, claro(c, 0.24)], [0.5, c], [1, escuro(c, 0.09)]]));
  P.camada(p => { for (let i = 0; i < w * h / 420; i++) p.oval(p.n(x, x + w), p.n(y, y + h), p.n(0.4, 1.6), p.n(0.3, 0.9), cor(p.r() < 0.6 ? '#a98a58' : '#ffffff', 0.3), p.n(3)); for (let i = 0; i < manchas; i++) { const r = p.n(0.08, 0.22) * w; p.luz(p.n(x, x + w), p.n(y, y + h), r, p.r() < 0.5 ? '#c8a468' : '#fffaf0', 0.1, r * 0.7, 'source-over'); } }, { recorte: g => g.rect(x, y, w, h) });
  for (const [a, b, l, m, u, v] of [[x, y, w, h * 0.06, 0, 1], [x, y + h - h * 0.08, w, h * 0.08, 0, -1], [x, y, w * 0.05, h, 1, 0], [x + w - w * 0.05, y, w * 0.05, h, -1, 0]]) { const g = u ? P.linear(u > 0 ? a : a + l, 0, u > 0 ? a + l : a, 0, [[0, '#a87a3c', bordas], [1, '#a87a3c', 0]]) : P.linear(0, v > 0 ? b : b + m, 0, v > 0 ? b + m : b, [[0, '#a87a3c', bordas], [1, '#a87a3c', 0]]); P.ret(a, b, l, m, g); }
}

// O tampo: nogueira com veios longos, risque de couro verde, a luz do abajur e a sombra da persiana.
CENAS.mesa = solto(1680, 820, P => {
  const W = P.w, H = P.h;
  P.ret(0, 0, W, H, P.linear(0, 0, W * 0.2, H, [[0, '#85502b'], [0.4, '#6c3d1f'], [1, '#45240f']]));
  const tab = 5; for (let i = 0; i < tab; i++) { const y = i * H / tab, h = H / tab; P.ret(0, y, W, h, cor(['#ffbe84', '#1a0803', '#ffa868', '#2a1006', '#ffc894'][i], [0.05, 0.14, 0.03, 0.08, 0.06][i])); }
  P.camada(p => { for (let i = 0; i < 420; i++) { const y0 = p.n(-10, H + 10), x0 = p.n(-500, W), l = p.n(300, 1500), o = p.n(-7, 7); p.curva([[x0, y0], [x0 + l * 0.3, y0 + o], [x0 + l * 0.65, y0 - o * 0.6], [x0 + l, y0 + p.n(-4, 4)]], cor(p.r() < 0.62 ? '#1c0a03' : '#ffb676', p.n(0.05, 0.2)), p.n(0.7, 3)); } }, { borrao: 0.6 });
  // olhos da madeira
  P.camada(p => { for (const [x, y, r] of [[1560, 120, 26], [96, 640, 20], [1180, 772, 18]]) for (let k = 7; k > 0; k--) p.anel(x, y, r * k * 0.62 * 1.9, r * k * 0.3, cor('#1c0a03', 0.24), 1.6 + k * 0.3, 0.06); }, { borrao: 0.8 });
  P.grao([[0, 0], [W, 0], [W, H], [0, H]], 0.36, 'overlay', 7, 1);
  for (let i = 1; i < tab; i++) { const y = i * H / tab; P.ret(0, y - 1.4, W, 2.8, cor('#140702', 0.7)); P.ret(0, y + 1.6, W, 1.4, cor('#ffc894', 0.2)); }
  // risque de couro
  const x = 300, y = 26, w = W - 340, h = H - 250;
  P.camada(p => p.redondo(x + 4, y + 9, w, h, 20, cor('#0a0402', 0.75)), { borrao: 12 });
  P.redondo(x, y, w, h, 16, P.linear(x, y, x + w * 0.5, y + h, [[0, '#33634c'], [0.4, '#214a38'], [1, '#12291f']])); P.grao([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], 0.38, 'overlay', 1, 1);
  P.x.strokeStyle = cor('#e2b863', 0.75); P.x.lineWidth = 2.4; P.x.beginPath(); P.x.roundRect(x + 16, y + 16, w - 32, h - 32, 8); P.x.stroke(); P.x.strokeStyle = cor('#e2b863', 0.35); P.x.lineWidth = 1.2; P.x.beginPath(); P.x.roundRect(x + 22, y + 22, w - 44, h - 44, 6); P.x.stroke();
  P.x.strokeStyle = cor('#8fc0a2', 0.35); P.x.lineWidth = 2; P.x.beginPath(); P.x.roundRect(x + 1, y + 1, w - 2, h - 2, 15); P.x.stroke();
  // luz: abajur no alto à esquerda, listras de persiana, marca de xícara
  P.luz(360, 40, 1050, '#ffcf8c', 0.42, 700); P.luz(300, 0, 480, '#ffe6b4', 0.3, 330);
  P.camada(p => { for (let i = 0; i < 9; i++) { const a = 920 + i * 74; p.poli([[a, -10], [a + 34, -10], [a - 330, H + 10], [a - 378, H + 10]], p.linear(0, 0, 0, H, [[0, '#ffb873', 0.3], [0.6, '#ff9f5c', 0.12], [1, '#ff9f5c', 0]])); } }, { modo: 'screen', borrao: 7 });
  P.camada(p => { p.anel(250, 706, 44, 43, cor('#1c0a03', 0.38), 5); p.anel(252, 708, 41, 40, cor('#1c0a03', 0.2), 2); }, { modo: 'multiply', borrao: 1 });
  P.poeira(60, 200, 0, 1400, H, '#ffe0ae', 0.3); P.vinheta(0.5, 0.4, 0.34, 0.86);
});

// Livro-caixa aberto: capa de couro vinho, folhas pautadas e a fita. As curvas e os números quem escreve é o jogo.
CENAS.mesa_livro = solto(1360, 880, P => {
  const W = P.w, H = P.h, m = 26, cx = W / 2;
  P.camada(p => p.redondo(m + 4, m + 10, W - m * 2 - 4, H - m * 2 - 6, 16, cor('#0a0302', 0.8)), { borrao: 12 });
  P.redondo(m, m - 8, W - m * 2, H - m * 2 + 4, 13, P.linear(0, 0, W, H, [[0, '#8f2d38'], [0.4, '#611722'], [1, '#340a12']])); P.grao([[m, m], [W - m, m], [W - m, H - m], [m, H - m]], 0.4, 'overlay', 1, 1);
  costura(P, [[m + 7, m], [W - m - 7, m], [W - m - 7, H - m - 12], [m + 7, H - m - 12]], cor('#e8a878', 0.5), 12, 2);
  // miolo: a pilha de folhas aparece nas beiradas
  for (let i = 7; i >= 0; i--) { const e = i * 1.7; P.ret(m + 17 - e * 0.1 + (7 - i) * 0.6, m + 6 + e * 0.7, W - m * 2 - 34 - (7 - i) * 1.2, H - m * 2 - 26, i % 2 ? '#d9c8a0' : '#f2e6c8'); }
  const x = m + 22, y = m + 5, w = W - x * 2, h = H - m * 2 - 26, c = '#f3e8cb';
  papelVelho(P, x, y, w, h, c, { bordas: 0.22, manchas: 30 });
  // pautas verdes e as colunas de dinheiro
  for (let k = 0; k < 25; k++) P.ret(x, y + 74 + k * 30, w, 1.3, cor('#6d9a86', 0.36));
  for (const s of [0, 1]) { const a = s ? cx + 22 : x; for (const q of [46, 50]) P.ret(a + q, y, 1.6, h, cor('#b8433a', 0.42)); }
  // lombada: as folhas mergulham no meio
  P.ret(cx - 120, y, 120, h, P.linear(cx - 120, 0, cx, 0, [[0, '#6a4a22', 0], [0.6, '#6a4a22', 0.12], [0.92, '#3c2410', 0.42], [1, '#1c0e05', 0.72]])); P.ret(cx, y, 120, h, P.linear(cx, 0, cx + 120, 0, [[0, '#1c0e05', 0.66], [0.07, '#5a3c1c', 0.3], [0.3, '#fffaf0', 0.26], [0.6, '#fffaf0', 0.06], [1, '#fffaf0', 0]])); P.ret(cx - 150, y, 70, h, P.linear(cx - 150, 0, cx - 80, 0, [[0, '#fffdf4', 0], [0.5, '#fffdf4', 0.3], [1, '#fffdf4', 0]]));
  // fita de cetim
  P.poli([[cx - 7, y], [cx + 9, y], [cx + 13, H - 24], [cx + 2, H - 36], [cx - 9, H - 22]], P.linear(cx - 9, 0, cx + 12, 0, [[0, '#7a1620'], [0.4, '#d83c46'], [1, '#6a101a']]));
  for (const [a, b, s, t] of [[x, y, 1, 1], [x + w, y, -1, 1], [x, y + h, 1, -1], [x + w, y + h, -1, -1]]) { P.poli([[a - s * 22, b - t * 10], [a + s * 34, b - t * 10], [a - s * 22, b + t * 46]], latao(P, a - 22, b - 10, a + 34, b + 40)); P.oval(a - s * 5, b + t * 5, 4, 4, '#5a3a14'); }
});

// Bandeja de entrada, de madeira com cantos de latão. Os recados ficam por cima.
CENAS.mesa_bandeja = solto(860, 720, P => {
  const W = P.w, H = P.h, m = 20, e = 30;
  P.camada(p => p.redondo(m + 6, m + 12, W - m * 2 - 4, H - m * 2 - 4, 16, cor('#0a0302', 0.8)), { borrao: 12 });
  P.redondo(m, m - 6, W - m * 2, H - m * 2 + 2, 14, P.linear(0, 0, W, H, [[0, '#b0703a'], [0.5, '#7a4520'], [1, '#48240e']])); P.grao([[m, m], [W - m, m], [W - m, H - m], [m, H - m]], 0.42, 'overlay', 6, 1);
  P.x.strokeStyle = cor('#ffd9a4', 0.5); P.x.lineWidth = 2; P.x.beginPath(); P.x.roundRect(m + 1.5, m - 4.5, W - m * 2 - 3, H - m * 2 - 1, 13); P.x.stroke();
  const x = m + e, y = m - 6 + e, w = W - x * 2, h = H - m * 2 + 2 - e * 2;
  P.redondo(x, y, w, h, 6, P.linear(0, y, 0, y + h, [[0, '#241108'], [0.12, '#3c2010'], [1, '#54301a']])); P.grao([[x, y], [x + w, y], [x + w, y + h], [x, y + h]], 0.4, 'overlay', 6, 1);
  P.ret(x, y, w, 26, P.linear(0, y, 0, y + 26, [[0, '#0a0402', 0.8], [1, '#0a0402', 0]])); P.ret(x, y, 20, h, P.linear(x, 0, x + 20, 0, [[0, '#0a0402', 0.7], [1, '#0a0402', 0]])); P.ret(x, y + h - 2, w, 3, cor('#ffcf95', 0.4));
  for (const [a, b, s, t] of [[m, m - 6, 1, 1], [W - m, m - 6, -1, 1], [m, H - m - 4, 1, -1], [W - m, H - m - 4, -1, -1]]) { P.poli([[a - s, b - t], [a + s * 60, b - t], [a + s * 60, b + t * 12], [a + s * 12, b + t * 12], [a + s * 12, b + t * 60], [a - s, b + t * 60]], latao(P, a, b, a + s * 60, b + t * 60)); for (const [u, v] of [[50, 5], [5, 50]]) P.oval(a + s * u, b + t * v, 3, 3, '#5a3a14'); }
});

// A carta do conselho: papel de linho dobrado em três, com selo de lacre.
CENAS.mesa_carta = solto(720, 960, P => {
  const W = P.w, H = P.h, m = 22, x = m, y = m - 8, w = W - m * 2, h = H - m * 2;
  P.camada(p => p.poli([[x + 6, y + 14], [x + w + 4, y + 8], [x + w + 9, y + h + 12], [x + 3, y + h + 16]], cor('#120804', 0.7)), { borrao: 10 });
  papelVelho(P, x, y, w, h, '#f7efdb', { bordas: 0.16, manchas: 24 });
  for (let i = 0; i < 160; i++) P.ret(x, y + i * h / 160, w, 1, cor('#b99a66', 0.05));
  for (const k of [1 / 3, 2 / 3]) { P.ret(x, y + h * k - 7, w, 7, P.linear(0, y + h * k - 7, 0, y + h * k, [[0, '#8a6a3c', 0], [1, '#8a6a3c', 0.24]])); P.ret(x, y + h * k, w, 8, P.linear(0, y + h * k, 0, y + h * k + 8, [[0, '#ffffff', 0.75], [1, '#ffffff', 0]])); }
  // filete em relevo e o lacre
  P.x.strokeStyle = cor('#b08a48', 0.45); P.x.lineWidth = 1.6; P.x.beginPath(); P.x.roundRect(x + 18, y + 18, w - 36, h - 36, 3); P.x.stroke();
  const sx = x + w - 92, sy = y + h - 88; P.camada(p => p.oval(sx + 5, sy + 8, 47, 46, cor('#2a0806', 0.6)), { borrao: 6 });
  P.x.beginPath(); for (let i = 0; i <= 40; i++) { const a = i / 40 * TAU, r = 45 + Math.sin(a * 5 + 1) * 3.6 + Math.sin(a * 9) * 2; P.x[i ? 'lineTo' : 'moveTo'](sx + Math.cos(a) * r, sy + Math.sin(a) * r); } P.x.fillStyle = P.radial(sx, sy, 50, [[0, '#d8433a'], [0.7, '#a81f1c'], [1, '#6a0e10']], sx - 14, sy - 16); P.x.fill();
  P.oval(sx, sy, 31, 31, P.linear(sx - 30, sy - 30, sx + 30, sy + 30, [[0, '#6e0f10'], [1, '#c9332c']])); P.oval(sx + 1, sy + 1.5, 28.5, 28.5, '#a01c1a'); P.estrela(sx + 1, sy + 2, 19, '#6e0f10'); P.estrela(sx, sy, 18, '#cf4038'); P.oval(sx - 24, sy - 28, 9, 4, cor('#ffd0c0', 0.6), -0.7);
});

// Pasta de couro da diretoria, com papéis escapando e a caneta-tinteiro atravessada.
CENAS.mesa_pasta = solto(560, 420, P => {
  for (const [x, y, a, c] of [[330, 205, 0.09, '#f4ead2'], [318, 212, 0.035, '#fffaf0']]) posto(P, x, y, a, () => { sombraDe(P, (p, c2) => p.ret(-190, -140, 380, 280, c2), 4, 7, 6, 0.45); P.ret(-190, -140, 380, 280, P.linear(-190, -140, 190, 140, [[0, claro(c, 0.3)], [1, escuro(c, 0.12)]])); for (let i = 0; i < 12; i++) P.ret(96, -112 + i * 19, 74 * P.n(0.5, 1), 3, cor('#5a4a38', 0.4)); });
  posto(P, 262, 210, -0.05, () => {
    sombraDe(P, (p, c) => p.redondo(-212, -150, 424, 300, 12, c), 8, 13, 10, 0.7);
    P.redondo(-212, -150, 424, 300, 12, P.linear(-212, -150, 212, 150, [[0, '#a83a34'], [0.35, '#7c1f22'], [1, '#3f0c12']])); P.grao([[-212, -150], [212, -150], [212, 150], [-212, 150]], 0.45, 'overlay', 1, 1);
    P.ret(-212, -150, 44, 300, P.linear(-212, 0, -168, 0, [[0, '#2c070c', 0.7], [0.75, '#2c070c', 0.25], [0.9, '#ff9a80', 0.2], [1, '#ff9a80', 0]]));
    costura(P, [[-154, -136], [198, -136], [198, 136], [-154, 136]], cor('#f0b98a', 0.65), 11, 2.2);
    P.x.strokeStyle = cor('#eec06a', 0.85); P.x.lineWidth = 2.4; P.x.strokeRect(-122, -104, 288, 208); P.x.lineWidth = 1; P.x.strokeRect(-115, -97, 274, 194);
    for (const [a, b, s, t] of [[212, -150, -1, 1], [212, 150, -1, -1]]) P.poli([[a, b], [a + s * 52, b], [a, b + t * 52]], latao(P, a - 52, b, a, b + t * 40));
    P.estrela(22, -34, 34, '#5a2a10'); P.estrela(21, -36, 33, '#efc36c'); P.texto('DIRETORIA', 23, 53, 48, 'LeagueGothic', '#4a1410', { esp: 5 }); P.texto('DIRETORIA', 22, 51, 48, 'LeagueGothic', '#f2c874', { esp: 5 });
    P.luz(-90, -110, 210, '#ffc8a0', 0.35, 130);
  });
  posto(P, 360, 318, -0.42, () => { // caneta-tinteiro
    sombraDe(P, (p, c) => p.redondo(-150, -11, 292, 22, 11, c), 5, 11, 6, 0.65);
    P.redondo(-60, -11, 200, 22, 11, P.linear(0, -11, 0, 11, [[0, '#5a6a86'], [0.28, '#1d2638'], [0.7, '#0a0e18'], [1, '#2c364a']])); P.redondo(-64, -12, 14, 24, 3, latao(P, 0, -12, 0, 12)); P.redondo(20, -12, 8, 24, 2, latao(P, 0, -12, 0, 12)); P.redondo(24, -7, 92, 6, 3, latao(P, 0, -7, 0, -1));
    P.poli([[-64, -9], [-104, -7], [-104, 7], [-64, 9]], P.linear(0, -9, 0, 9, [[0, '#4a5670'], [0.4, '#141a28'], [1, '#05070c']])); P.poli([[-104, -8], [-126, -6], [-152, 0], [-126, 6], [-104, 8]], latao(P, -150, -8, -104, 8)); P.traco([[-150, 0], [-118, 0]], '#4a2e0c', 1.4); P.oval(-117, 0, 2.6, 2.6, '#4a2e0c');
  });
});

// Porta-retrato deitado na mesa: o meio fica transparente para o boneco de quem fundou o estúdio.
CENAS.mesa_quadro = solto(420, 480, P => {
  const g = P.x, W = P.w, H = P.h; g.save(); g.translate(W / 2, H / 2 - 4); g.rotate(0.045);
  const L = 164, A = 194, e = 34;
  sombraDe(P, (p, c) => p.redondo(-L, -A, L * 2, A * 2, 10, c), 9, 15, 10, 0.7);
  P.redondo(-L, -A, L * 2, A * 2, 10, latao(P, -L, -A, L, A));
  for (const [i, c, l] of [[6, '#6a4416', 2], [9, '#fff0bd', 1.6], [e - 9, '#6a4416', 2.4], [e - 5, '#ffe9ae', 1.6]]) { g.strokeStyle = cor(c, 0.75); g.lineWidth = l; g.strokeRect(-L + i, -A + i, (L - i) * 2, (A - i) * 2); }
  P.camada(p => {}, {}); for (const s of [-1, 1]) for (const t of [-1, 1]) { const a = s * (L - 17), b = t * (A - 17); for (let k = 0; k < 8; k++) P.oval(a + Math.cos(k * TAU / 8) * 9, b + Math.sin(k * TAU / 8) * 9, 5, 5, P.radial(a, b, 16, [[0, '#7a5018'], [1, '#ffe2a0']])); P.oval(a, b, 5.5, 5.5, '#fff0bd'); }
  g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000'; g.fillRect(-L + e, -A + e, (L - e) * 2, (A - e) * 2); g.globalCompositeOperation = 'source-over';
  // sombra da moldura sobre a foto e o reflexo do vidro
  P.ret(-L + e, -A + e, (L - e) * 2, 16, P.linear(0, -A + e, 0, -A + e + 16, [[0, '#120804', 0.6], [1, '#120804', 0]])); P.ret(-L + e, -A + e, 13, (A - e) * 2, P.linear(-L + e, 0, -L + e + 13, 0, [[0, '#120804', 0.5], [1, '#120804', 0]]));
  P.poli([[-L + e, -A + e], [-L + e + 96, -A + e], [-L + e, -A + e + 190]], P.linear(-L + e, -A + e, -L + e + 70, -A + e + 90, [[0, '#ffffff', 0.34], [1, '#ffffff', 0.02]])); P.poli([[-L + e + 120, -A + e], [-L + e + 146, -A + e], [-L + e, -A + e + 290], [-L + e, -A + e + 238]], cor('#ffffff', 0.09));
  g.restore();
});

// Telefone de disco com o fichário de contatos: por aqui se contrata.
CENAS.mesa_fone = solto(600, 440, P => {
  const g = P.x;
  // fichas de contato atrás
  for (const [x, y, a, c] of [[462, 150, 0.2, '#e9dcc0'], [456, 164, 0.12, '#f7eed8'], [450, 180, 0.03, '#fffaf0']]) posto(P, x, y, a, () => { sombraDe(P, (p, k) => p.redondo(-112, -74, 224, 148, 5, k), 4, 7, 5, 0.45); P.redondo(-112, -74, 224, 148, 5, P.linear(-112, -74, 112, 74, [[0, claro(c, 0.3)], [1, escuro(c, 0.12)]])); P.ret(-112, -44, 224, 2.4, cor('#c2352b', 0.6)); for (let i = 0; i < 5; i++) P.ret(-112, -22 + i * 20, 224, 1.2, cor('#4a7ab0', 0.4)); P.redondo(20, -92, 62, 22, 5, escuro(c, 0.08)); });
  posto(P, 450, 180, 0.03, () => { P.ret(-20, -62, 90, 6, cor('#3b2d20', 0.55)); for (const [i, l] of [[0, 96], [1, 70], [2, 110], [3, 58]]) P.curva([[-10, -28 + i * 20], [-10 + l * 0.3, -34 + i * 20], [-10 + l * 0.6, -25 + i * 20], [-10 + l, -31 + i * 20]], cor('#27406f', 0.75), 2.4); });
  // fio enrolado
  P.camada(p => { for (let i = 0; i < 26; i++) p.anel(330 + i * 8.6, 372 - Math.sin(i / 25 * Math.PI) * 26 + 8, 9, 13, cor('#120804', 0.5), 5, 0.3); }, { borrao: 5 });
  for (let i = 0; i < 26; i++) { const x = 330 + i * 8.6, y = 372 - Math.sin(i / 25 * Math.PI) * 26; P.anel(x, y, 9, 13, '#0c0c10', 5.4, 0.3); P.anel(x - 1, y - 1, 9, 13, cor('#7c8496', 0.4), 1.2, 0.3); }
  posto(P, 214, 226, -0.06, () => {
    const corpo = p => { const q = p.x; q.beginPath(); q.moveTo(-118, -120); q.quadraticCurveTo(0, -140, 118, -120); q.quadraticCurveTo(142, -60, 164, 110); q.quadraticCurveTo(166, 146, 128, 150); q.quadraticCurveTo(0, 164, -128, 150); q.quadraticCurveTo(-166, 146, -164, 110); q.quadraticCurveTo(-142, -60, -118, -120); q.closePath(); };
    sombraDe(P, (p, c) => { p.x.fillStyle = c; corpo(p); p.x.fill(); }, 10, 17, 12, 0.75);
    corpo(P); g.fillStyle = P.linear(-150, -130, 130, 160, [[0, '#4e535f'], [0.22, '#23252d'], [0.65, '#0f1015'], [1, '#050507']]); g.fill();
    g.save(); corpo(P); g.clip(); P.luz(-70, -60, 190, '#b8c4da', 0.34, 120); P.ret(-170, 128, 340, 40, P.linear(0, 128, 0, 166, [[0, '#000000', 0], [1, '#000000', 0.5]])); g.restore();
    // disco: aro, furos e o centro de latão
    const cy = 36; P.oval(0, cy + 3, 96, 96, '#050507'); P.oval(0, cy, 94, 94, latao(P, -90, cy - 90, 90, cy + 90)); P.oval(0, cy, 88, 88, P.linear(-80, cy - 80, 80, cy + 80, [[0, '#f8f2e2'], [1, '#cbbd9a']]));
    for (let i = 0; i < 10; i++) { const a = -1.1 - i * 0.52, x = Math.cos(a) * 65, y = cy + Math.sin(a) * 65; P.oval(x, y, 15.5, 15.5, P.linear(x - 14, y - 14, x + 14, y + 14, [[0, '#5e4014'], [1, '#ffe6a6']])); P.oval(x, y, 13, 13, '#f3ead4'); P.texto(String((i + 1) % 10), x, y + 7, 20, 'LeagueGothic', '#241a12'); P.oval(x - 3, y - 5, 10, 5, cor('#4a3216', 0.18)); }
    P.oval(0, cy, 38, 38, latao(P, -36, cy - 36, 36, cy + 36)); P.oval(0, cy, 31, 31, P.linear(-30, cy - 30, 30, cy + 30, [[0, '#fffaf0'], [1, '#ded0ac']])); P.estrela(0, cy, 17, '#b3261e'); P.poli([[70, cy + 58], [92, cy + 50], [98, cy + 66], [76, cy + 74]], latao(P, 70, cy + 50, 98, cy + 74));
    // o fone por cima do gancho
    const tubo = p => { const q = p.x; q.beginPath(); q.moveTo(-178, -118); q.quadraticCurveTo(-186, -168, -138, -170); q.quadraticCurveTo(-100, -170, -92, -140); q.quadraticCurveTo(0, -122, 92, -140); q.quadraticCurveTo(100, -170, 138, -170); q.quadraticCurveTo(186, -168, 178, -118); q.quadraticCurveTo(172, -76, 134, -78); q.quadraticCurveTo(100, -80, 90, -106); q.quadraticCurveTo(0, -86, -90, -106); q.quadraticCurveTo(-100, -80, -134, -78); q.quadraticCurveTo(-172, -76, -178, -118); q.closePath(); };
    sombraDe(P, (p, c) => { p.x.fillStyle = c; tubo(p); p.x.fill(); }, 6, 15, 8, 0.8);
    tubo(P); g.fillStyle = P.linear(0, -172, 0, -76, [[0, '#737b8c'], [0.2, '#2c2f39'], [0.6, '#111217'], [1, '#2a2d36']]); g.fill();
    P.camada(p => {}, {}); P.curva([[-150, -156], [-120, -158], [-92, -132], [0, -113], [92, -132], [122, -158], [152, -154]], cor('#dfe8f8', 0.55), 4); for (const s of [-1, 1]) P.anel(s * 137, -122, 30, 32, cor('#000000', 0.5), 3);
  });
});

// Caderno de ideias aberto, com quadrinhos desenhados a lápis, e a claquete do lado.
CENAS.mesa_caderno = solto(600, 440, P => {
  const g = P.x;
  posto(P, 262, 218, -0.045, () => {
    sombraDe(P, (p, c) => p.redondo(-236, -160, 472, 320, 10, c), 8, 13, 10, 0.7);
    P.redondo(-236, -160, 472, 320, 10, P.linear(-236, -160, 236, 160, [[0, '#2f5d74'], [1, '#12283a']])); for (let i = 4; i >= 0; i--) P.ret(-226 + i, -150 + i * 1.4, 452 - i * 2, 298, i % 2 ? '#d8ccb0' : '#f6efde'); P.ret(-226, -150, 452, 298, P.linear(-226, -150, 226, 150, [[0, '#fffdf6'], [1, '#e9dfc6']]));
    P.ret(-50, -150, 50, 298, P.linear(-50, 0, 0, 0, [[0, '#5a4426', 0], [1, '#3a2814', 0.45]])); P.ret(0, -150, 50, 298, P.linear(0, 0, 50, 0, [[0, '#3a2814', 0.4], [1, '#5a4426', 0]]));
    for (let i = 0; i < 9; i++) { P.anel(0, -128 + i * 32, 9, 5, '#8a8f98', 3); P.anel(0, -129 + i * 32, 9, 5, cor('#ffffff', 0.7), 1); }
    const lapis = cor('#3a3634', 0.78), risca = (pts, l = 2) => { P.curva(pts, lapis, l); P.curva(pts.map(([a, b]) => [a + P.n(-1.4, 1.4), b + P.n(-1.4, 1.4)]), cor('#3a3634', 0.35), l * 0.7); };
    const quadro = (x, y, w, h) => risca([[x, y], [x + w * 0.5, y - 1], [x + w, y], [x + w + 1, y + h * 0.5], [x + w, y + h], [x + w * 0.5, y + h + 1], [x, y + h], [x - 1, y + h * 0.5], [x, y]], 2.2);
    // página esquerda: três quadros. Uma estrada, um rosto contra a luz, um beijo de sombras
    for (const [x, y] of [[-208, -132], [-208, -36], [-208, 60]]) P.ret(x, y, 158, 78, cor('#cfc4aa', 0.45));
    quadro(-208, -132, 158, 78); risca([[-206, -92], [-130, -96], [-52, -90]], 1.6); risca([[-160, -56], [-134, -94]], 1.8); risca([[-96, -56], [-126, -94]], 1.8); P.oval(-84, -112, 11, 11, cor('#3a3634', 0.18)); P.anel(-84, -112, 11, 11, lapis, 1.6); for (let i = 0; i < 6; i++) risca([[-204 + i * 9, -98], [-196 + i * 9, -114]], 1.3);
    quadro(-208, -36, 158, 78); P.ret(-206, -34, 154, 74, cor('#3a3634', 0.12)); P.poli([[-168, 40], [-164, 14], [-140, 6], [-116, 14], [-110, 40]], cor('#3a3634', 0.72)); P.oval(-139, -8, 15, 19, cor('#3a3634', 0.72)); for (let i = 0; i < 9; i++) { const a = -2.9 + i * 0.32; risca([[-139 + Math.cos(a) * 28, -8 + Math.sin(a) * 28], [-139 + Math.cos(a) * 40, -8 + Math.sin(a) * 34]], 1.2); }
    quadro(-208, 60, 158, 78); for (const [s, x] of [[1, -150], [-1, -112]]) { P.oval(x + s * 6, 94, 12, 14, cor('#3a3634', 0.6)); P.poli([[x - s * 26, 137], [x - s * 14, 108], [x + s * 8, 108], [x + s * 12, 137]], cor('#3a3634', 0.6)); } for (let i = 0; i < 14; i++) risca([[-204 + i * 11, 64], [-208 + i * 11, 76]], 1);
    // página direita: anotações e uma estrela circulada
    for (let i = 0; i < 9; i++) { const y = -124 + i * 26, l = P.n(90, 176); P.ret(22, y + 5, 190, 1, cor('#6a8fb0', 0.4)); if (i !== 3) risca([[26, y], [26 + l * 0.2, y - 5], [26 + l * 0.35, y + 3], [26 + l * 0.55, y - 4], [26 + l * 0.75, y + 3], [26 + l, y - 2]], 1.9); }
    g.strokeStyle = cor('#c2352b', 0.85); g.lineWidth = 3; g.beginPath(); g.ellipse(86, -98, 72, 17, -0.04, 0.2, TAU + 0.5); g.stroke(); P.estrela(188, 88, 16, cor('#c2352b', 0.8));
  });
  // claquete: a peça vai por cima do canto do caderno
  posto(P, 470, 286, 0.16, () => {
    sombraDe(P, (p, c) => p.redondo(-104, -92, 208, 184, 5, c), 8, 13, 8, 0.75);
    P.redondo(-104, -56, 208, 148, 5, P.linear(-104, -56, 104, 92, [[0, '#3b4048'], [0.5, '#1c1f25'], [1, '#0d0f13']])); for (const [x, y, w] of [[-90, -22, 180], [-90, 14, 180], [-90, 50, 180]]) P.ret(x, y, w, 1.8, cor('#ffffff', 0.55)); P.ret(-20, -52, 1.8, 66, cor('#ffffff', 0.55)); P.ret(38, 14, 1.8, 36, cor('#ffffff', 0.55)); P.texto('CENA', -56, -30, 20, 'LeagueGothic', cor('#ffffff', 0.75), { esp: 2 }); P.texto('1', 40, -28, 30, 'LeagueGothic', '#ffffff'); P.texto('TOMADA', -52, 40, 18, 'LeagueGothic', cor('#ffffff', 0.6), { esp: 2 });
    const regua = (y, a) => { g.save(); g.translate(-104, y); g.rotate(a); P.redondo(0, -28, 208, 28, 3, '#f7f2e4'); g.beginPath(); g.rect(0, -28, 208, 28); g.clip(); for (let i = -1; i < 6; i++) P.poli([[i * 44 + 8, 0], [i * 44 + 30, 0], [i * 44 + 46, -28], [i * 44 + 24, -28]], '#15171c'); P.ret(0, -28, 208, 28, P.linear(0, -28, 0, 0, [[0, '#ffffff', 0.35], [0.3, '#ffffff', 0], [1, '#000000', 0.35]])); g.restore(); };
    regua(-54, 0); sombraDe(P, (p, c) => { p.x.save(); p.x.translate(-104, -82); p.x.rotate(-0.2); p.ret(0, -28, 208, 28, c); p.x.restore(); }, 4, 9, 6, 0.6); regua(-82, -0.2); P.oval(-94, -76, 6, 6, latao(P, -100, -82, -88, -70)); P.luz(-60, -40, 120, '#c8d8f0', 0.2, 70);
  });
  posto(P, 372, 96, 0.62, () => { sombraDe(P, (p, c) => p.ret(-122, -7, 240, 14, c), 4, 9, 5, 0.6); P.ret(-100, -7, 196, 14, P.linear(0, -7, 0, 7, [[0, '#ffe27a'], [0.35, '#eeb02a'], [0.7, '#c47f12'], [1, '#8a5408']])); P.ret(96, -7, 16, 14, P.linear(0, -7, 0, 7, [[0, '#f4f6fa'], [1, '#7e858f']])); P.redondo(110, -7, 18, 14, 5, '#e08a86'); P.poli([[-100, -7], [-128, 0], [-100, 7]], '#ecd0a0'); P.poli([[-119, -2.4], [-129, 0], [-119, 2.4]], '#2a2622'); });
});

// O prédio do estúdio em corte: telhado com caixa-d'água, lajes, escada e seis salas vazias. O jogo pinta cada sala por cima.
// SALAS (partes da pintura) está repetido em scripts/ui/tela_escritorio.gd.
CENAS.predio = solto(1680, 860, P => {
  const W = P.w, H = P.h, x0 = 60, x1 = W - 60, topo = 100, chao = H - 34, parede = 26, laje = 24, nx = 3, ny = 2, g = P.x;
  const larg = (x1 - x0 - parede * (nx + 1)) / nx, alto = (chao - topo - laje * (ny + 1)) / ny;
  P.camada(p => p.ret(x0 + 10, topo + 14, x1 - x0, chao - topo, cor('#000000', 0.7)), { borrao: 14 });
  // telhado: caixa-d'água, dutos e o refletor de estreia
  P.ret(x0 - 16, topo - 14, x1 - x0 + 32, 18, P.linear(0, topo - 14, 0, topo + 4, [[0, '#f0c9a0'], [0.3, '#b98a66'], [1, '#5a3a2a']]));
  posto(P, 236, topo - 14, 0, () => { for (const s of [-34, 0, 34]) P.ret(s - 2.5, -26, 5, 26, '#2c1c16'); P.ret(-44, -60, 88, 38, P.linear(-44, 0, 44, 0, [[0, '#6b4a3a'], [0.3, '#c08a68'], [1, '#3a241c']])); P.poli([[-50, -58], [0, -74], [50, -58]], '#7a2a30'); });
  for (const a of [420, 470, 1290]) { P.ret(a, topo - 44, 22, 30, P.linear(a, 0, a + 22, 0, [[0, '#8a929c'], [0.4, '#d8dee6'], [1, '#4a5058']])); P.oval(a + 11, topo - 44, 15, 5, '#c4ccd6'); }
  P.feixe(1470, topo - 34, 14, 1610, -30, 90, '#fff0c0', 0.5, 6, 0.2); P.redondo(1450, topo - 44, 36, 26, 8, '#3a3f49'); P.oval(1482, topo - 36, 8, 13, '#fff6d8', -0.5); P.ret(1464, topo - 22, 6, 10, '#22252c');
  // paredes de tijolo e lajes
  P.tijolo(x0, topo, x1 - x0, chao - topo, '#a3523e', { l: 34, a: 13 }); P.ret(x0, topo, x1 - x0, chao - topo, P.linear(x0, 0, x1, 0, [[0, '#ffd0a0', 0.16], [0.5, '#000000', 0], [1, '#000000', 0.35]]));
  for (let j = 0; j <= ny; j++) { const y = topo + j * (alto + laje); P.ret(x0 - 8, y, x1 - x0 + 16, laje, P.linear(0, y, 0, y + laje, [[0, '#e9dcc4'], [0.24, '#b9a88c'], [1, '#6a5a46']])); P.ret(x0 - 8, y + laje, x1 - x0 + 16, 5, cor('#000000', 0.4)); for (let i = 0; i < 46; i++) P.ret(x0 + i * 34, y + laje * 0.45, 16, 3, cor('#3a2e22', 0.35)); }
  P.ret(0, chao, W, H - chao, P.linear(0, chao, 0, H, [[0, '#5a5148'], [1, '#2a2520']])); P.ret(0, chao, W, 3, cor('#ffe0b0', 0.4));
  // vãos das salas, transparentes, com sombra por dentro
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) {
    const x = x0 + parede + i * (larg + parede), y = topo + laje + j * (alto + laje);
    P.ret(x - 5, y - 1, larg + 10, alto + 2, '#2a1712'); g.save(); g.globalCompositeOperation = 'destination-out'; g.fillStyle = '#000'; g.fillRect(x, y, larg, alto); g.restore();
    P.ret(x, y, larg, 30, P.linear(0, y, 0, y + 30, [[0, '#0a0503', 0.7], [1, '#0a0503', 0]])); P.ret(x, y, 16, alto, P.linear(x, 0, x + 16, 0, [[0, '#0a0503', 0.6], [1, '#0a0503', 0]])); P.ret(x + larg - 16, y, 16, alto, P.linear(x + larg - 16, 0, x + larg, 0, [[0, '#0a0503', 0], [1, '#0a0503', 0.6]]));
  }
  console.log('SALAS', JSON.stringify([...Array(6)].map((_, k) => [(x0 + parede + k % 3 * (larg + parede)) / W, (topo + laje + (k / 3 | 0) * (alto + laje)) / H, larg / W, alto / H].map(v => +v.toFixed(4)))));
});

// Medalha de conquista com fita, para pendurar no quadro de quem conseguiu.
CENAS.medalha = solto(220, 300, P => {
  const cx = 110, cy = 196;
  for (const [s, c, d] of [[-1, '#8a1a24', '#c22c38'], [1, '#a8202c', '#e24a52']]) { sombraDe(P, (p, k) => p.poli([[cx + s * 58, 6], [cx + s * 14, 6], [cx - s * 20, 120], [cx + s * 16, 134]], k), 4, 7, 5, 0.5); P.poli([[cx + s * 58, 6], [cx + s * 14, 6], [cx - s * 20, 120], [cx + s * 16, 134]], P.linear(cx + s * 60, 0, cx, 0, [[0, c], [0.5, d], [1, c]])); P.poli([[cx + s * 42, 6], [cx + s * 30, 6], [cx - s * 6, 124], [cx + s * 4, 128]], cor('#f7e2b0', 0.85)); }
  sombraDe(P, (p, k) => p.oval(cx, cy, 80, 80, k), 6, 10, 8, 0.65);
  P.anel(cx, 118, 13, 13, '#b8862e', 6); P.oval(cx, cy, 80, 80, latao(P, cx - 80, cy - 80, cx + 80, cy + 80));
  for (let i = 0; i < 60; i++) { const a = i / 60 * TAU; P.traco([[cx + Math.cos(a) * 72, cy + Math.sin(a) * 72], [cx + Math.cos(a) * 78, cy + Math.sin(a) * 78]], cor('#5a3a10', 0.55), 1.6); }
  P.oval(cx, cy, 66, 66, P.linear(cx - 60, cy - 60, cx + 60, cy + 60, [[0, '#9a6a20'], [1, '#ffe9a8']])); P.oval(cx, cy, 61, 61, P.linear(cx - 60, cy - 60, cx + 60, cy + 60, [[0, '#ffe49a'], [0.5, '#d9a844'], [1, '#a87426']]));
  P.estrela(cx + 2, cy + 5, 46, '#8a5a18', 0.44); P.estrela(cx, cy + 2, 45, P.linear(cx - 40, cy - 40, cx + 40, cy + 40, [[0, '#fff8d8'], [1, '#e0aa40']]), 0.44); P.luz(cx - 30, cy - 34, 52, '#ffffff', 0.75);
});

// Passaporte aberto: papel de segurança com ondas e o brasão de película. Os carimbos quem bate é o jogo.
CENAS.passaporte = solto(1480, 940, P => {
  const W = P.w, H = P.h, m = 24, cx = W / 2, g = P.x;
  P.camada(p => p.redondo(m + 5, m + 12, W - m * 2, H - m * 2, 26, cor('#000000', 0.75)), { borrao: 13 });
  P.redondo(m, m - 6, W - m * 2, H - m * 2, 24, P.linear(0, 0, W, H, [[0, '#2a5a86'], [0.5, '#1a3a5e'], [1, '#0e2038']])); P.grao([[m, m], [W - m, m], [W - m, H - m], [m, H - m]], 0.35, 'overlay', 1, 1);
  const x = m + 13, y = m + 6, w = W - x * 2, h = H - m * 2 - 24; for (let i = 4; i >= 0; i--) P.redondo(x - 1 + i * 0.4, y - i + 5, w + 2 - i * 0.8, h, 16, i % 2 ? '#cfc3a6' : '#f3ead4');
  g.save(); g.beginPath(); g.roundRect(x, y, w, h, 16); g.clip(); papelVelho(P, x, y, w, h, '#efe4c8', { bordas: 0.2, manchas: 18 });
  for (const [a, c] of [[0.17, '#3f7aa0'], [0.15, '#b0603a']]) for (let k = -8; k < 42; k++) { const pts = []; for (let i = 0; i <= 90; i++) { const q = i / 90; pts.push([x + q * w, y + h * 0.5 + (k - 17) * 21 + Math.sin(q * 19 + k * 0.32 + (c === '#3f7aa0' ? 0 : 1.8)) * (15 + 11 * Math.sin(q * 6 + k * 0.1))]); } P.traco(pts, cor(c, a), 1.2); }
  for (const s of [-1, 1]) { const a = cx + s * w * 0.25, b = y + h * 0.5; for (const r of [150, 142, 62]) P.anel(a, b, r, r, cor('#3f6a8a', 0.16), 5); for (let k = 0; k < 6; k++) { const q = k / 6 * TAU + 0.2; P.oval(a + Math.cos(q) * 101, b + Math.sin(q) * 101, 28, 28, cor('#3f6a8a', 0.12)); } P.estrela(a, b, 42, cor('#3f6a8a', 0.16)); }
  P.ret(cx - 90, y, 90, h, P.linear(cx - 90, 0, cx, 0, [[0, '#5a4020', 0], [0.8, '#5a4020', 0.26], [1, '#2a1a08', 0.6]])); P.ret(cx, y, 90, h, P.linear(cx, 0, cx + 90, 0, [[0, '#2a1a08', 0.55], [0.15, '#5a4020', 0.22], [0.5, '#fffaf0', 0.25], [1, '#fffaf0', 0]]));
  g.restore(); for (let i = 0; i < 11; i++) P.traco([[cx, y + 26 + i * (h - 46) / 10.6], [cx, y + 50 + i * (h - 46) / 10.6]], cor('#8a2a2a', 0.8), 2.4);
  for (const [a, b, t] of [[x + 26, y + h - 18, 'start'], [x + w - 26, y + h - 18, 'end']]) P.texto(t === 'start' ? '18' : '19', a, b, 22, 'CourierPrime', cor('#3a3020', 0.6), { anc: t });
});

// Palco da sabatina: programa de auditório com letreiro, púlpito, plateia e cortina.
CENAS.sabatina = solto(1480, 760, P => {
  const W = P.w, H = P.h, cx = W / 2, chao = 560;
  P.ret(0, 0, W, chao, P.radial(cx, 300, 900, [[0, '#7a2a6a'], [0.45, '#3a1650'], [1, '#120824']]));
  // sol de raios no fundo, com lâmpadas na ponta
  for (let i = 0; i < 28; i++) { const a = Math.PI + i / 28 * Math.PI, b = a + Math.PI / 56; P.poli([[cx, chao], [cx + Math.cos(a) * 1100, chao + Math.sin(a) * 1100], [cx + Math.cos(b) * 1100, chao + Math.sin(b) * 1100]], cor(i % 2 ? '#ffb84a' : '#ff5a8a', 0.16)); }
  for (const [r, c, l] of [[500, '#ffcf6a', 16], [400, '#ff7a9a', 12]]) { P.x.strokeStyle = P.linear(cx - r, 0, cx + r, 0, [[0, escuro(c, 0.5)], [0.4, c], [1, escuro(c, 0.55)]]); P.x.lineWidth = l; P.x.beginPath(); P.x.arc(cx, chao, r, Math.PI, 0); P.x.stroke(); for (let i = 0; i <= 26; i++) { const a = Math.PI + i / 26 * Math.PI; P.lampada(cx + Math.cos(a) * r, chao + Math.sin(a) * r, 5); } }
  P.cortina(-30, -20, 260, chao + 30, '#8a1a34', { dobras: 7, luz: 0.6 }); P.cortina(W - 230, -20, 260, chao + 30, '#8a1a34', { dobras: 7, luz: 0.6 }); P.sanefa(0, -14, W, 84, '#a4203c', { gomos: 9 });
  // letreiro
  P.camada(p => p.redondo(cx - 330, 116, 660, 124, 16, cor('#000000', 0.7)), { borrao: 16 }); P.redondo(cx - 330, 104, 660, 124, 16, P.linear(0, 104, 0, 228, [[0, '#e2b04a'], [0.5, '#9a6a20'], [1, '#5a3a10']])); P.redondo(cx - 312, 122, 624, 88, 8, '#1c0c24'); P.luz(cx, 166, 330, '#ff4a7a', 0.5, 90); P.camada(p => p.texto('SABATINA', cx, 194, 82, 'Limelight', '#ff5a8a', { esp: 12 }), { borrao: 9 }); P.texto('SABATINA', cx, 194, 82, 'Limelight', '#ffe9f0', { esp: 12 });
  for (let i = 0; i <= 22; i++) for (const y of [113, 219]) P.lampada(cx - 319 + i * 29, y, 4.6);
  // piso brilhante
  P.poli([[0, chao], [W, chao], [W, H], [0, H]], P.linear(0, chao, 0, H, [[0, '#5a1f4a'], [0.25, '#2f1034'], [1, '#0e0616']])); P.ret(0, chao - 2, W, 4, cor('#ffcfe0', 0.5));
  for (let i = -9; i <= 9; i++) P.traco([[cx + i * 62, chao], [cx + i * 190, H]], cor('#ff9ac0', 0.13), 2); for (const y of [585, 622, 680]) P.ret(0, y, W, 2, cor('#ff9ac0', 0.12));
  P.camada(p => { for (let i = 0; i <= 26; i++) { const a = Math.PI + i / 26 * Math.PI; p.oval(cx + Math.cos(a) * 500, chao - Math.sin(a) * 90, 14, 26, cor('#ffcf6a', 0.4)); } }, { modo: 'screen', borrao: 12 });
  // púlpitos, com o botão vermelho e o microfone
  for (const [x, c, k] of [[330, '#2f8f8a', 0.9], [W - 330, '#d98a2a', 0.9]]) { P.camada(p => p.oval(x, chao + 96, 140, 20, cor('#000000', 0.7)), { borrao: 9 }); P.poli([[x - 100, chao - 116], [x + 100, chao - 116], [x + 82, chao + 92], [x - 82, chao + 92]], P.linear(x - 100, 0, x + 100, 0, [[0, escuro(c, 0.55)], [0.35, claro(c, 0.25)], [1, escuro(c, 0.6)]])); P.poli([[x - 116, chao - 116], [x + 116, chao - 116], [x + 98, chao - 146], [x - 98, chao - 146]], P.linear(0, chao - 146, 0, chao - 116, [[0, '#fff2d0'], [1, '#c09a5a']])); P.estrela(x, chao - 20, 46, cor('#ffffff', 0.9)); P.oval(x - 44, chao - 134, 24, 9, '#7a0c10'); P.oval(x - 44, chao - 140, 21, 11, P.radial(x - 44, chao - 142, 22, [[0, '#ff8a7a'], [1, '#c81e1e']])); P.luz(x - 44, chao - 142, 60, '#ff5a4a', 0.5); P.traco([[x + 42, chao - 130], [x + 34, chao - 196]], '#d0d6de', 5); P.oval(x + 32, chao - 208, 12, 17, P.linear(x + 20, 0, x + 44, 0, [[0, '#f0f4fa'], [1, '#5a626e']]), -0.12); }
  for (const [x, c] of [[250, '#ffd48a'], [W - 250, '#ffd48a'], [cx, '#ffc0da']]) P.feixe(x, -20, 30, cx + (x - cx) * 0.7, chao + 60, 420, c, 0.4, 14, 0.12);
  // plateia no escuro
  P.camada(p => { for (let i = 0; i < 20; i++) { const x = i * 80 - 10 + p.n(-10, 10), y = H - 28 + p.n(-10, 8); p.oval(x, y, 27, 33, '#08040e'); p.redondo(x - 48, y + 24, 96, 70, 30, '#08040e'); } }, { borrao: 2 });
  P.poeira(90, 100, 60, W - 100, chao, '#ffe0c0', 0.5); P.vinheta(0.5, 0.5, 0.42, 0.75);
});
