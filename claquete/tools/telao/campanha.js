// Vinhetas da campanha Sete Latas: o Cine Aurora, a cabine do seu Nicanor e as sete cidades.
// Mesma regra das outras (desenho em 720 por 420, gente em silhueta). Como enchem a tela nas sessões, são gravadas em dobro
// (1440 por 840) por tools/telao/gera_vida_node.js q_ ; gera.js vida também as pinta, no tamanho simples.
(() => {
const W = 720, H = 420, NEGRO = '#140a10';
const ceu = (P, ...cs) => P.ret(0, 0, W, H, P.linear(0, 0, 0, H, cs.map((c, i) => [i / (cs.length - 1), c])));
const sala = (P, a, b) => P.ret(0, 0, W, H, P.radial(W * 0.5, H * 0.35, W * 0.8, [[0, a], [1, b]]));
const fim = (P, a = 0.55) => P.vinheta(a, 0.5, 0.45, 0.82);
const lata = (P, x, y, r, c = '#9aa2aa', rotulo = null) => {
  P.oval(x + r * 0.06, y + r * 0.16, r, r * 0.42, cor('#000000', 0.45));
  P.ret(x - r, y - r * 0.2, r * 2, r * 0.36, P.linear(x - r, 0, x + r, 0, [[0, escuro(c, 0.55)], [0.3, claro(c, 0.25)], [0.62, c], [1, escuro(c, 0.6)]]));
  P.oval(x, y + r * 0.16, r, r * 0.4, escuro(c, 0.5));
  P.oval(x, y - r * 0.2, r, r * 0.4, P.radial(x - r * 0.3, y - r * 0.3, r * 1.3, [[0, claro(c, 0.45)], [0.6, c], [1, escuro(c, 0.4)]]));
  P.anel(x, y - r * 0.2, r * 0.82, r * 0.32, cor('#000000', 0.22), 2);
  P.anel(x, y - r * 0.2, r * 0.5, r * 0.2, cor('#ffffff', 0.16), 1.5);
  if (rotulo) { P.oval(x, y - r * 0.2, r * 0.44, r * 0.175, rotulo); P.oval(x, y - r * 0.2, r * 0.1, r * 0.04, escuro(c, 0.6)); }
};
const rolo = (P, x, y, r, c = '#aab2ba') => { P.oval(x + r * 0.08, y + r * 0.1, r, r, cor('#000000', 0.4)); P.oval(x, y, r, r, P.radial(x, y, r, [[0, claro(c, 0.3)], [1, escuro(c, 0.45)]])); for (let i = 0; i < 6; i++) { const a = i * TAU / 6; P.oval(x + Math.cos(a) * r * 0.58, y + Math.sin(a) * r * 0.58, r * 0.2, r * 0.2, cor('#0c0a10', 0.85)); } P.oval(x, y, r * 0.14, r * 0.14, '#1a1a20'); };
const projetor = (P, x, y, e = 1, vira = 1) => { const g = P.x; g.save(); g.translate(x, y); g.scale(e * vira, e); P.redondo(-90, -54, 180, 110, 10, P.linear(0, -54, 0, 56, [[0, '#5b6470'], [1, '#1b1e24']])); P.redondo(84, -36, 46, 36, 6, '#30343c'); P.oval(132, -18, 9, 16, '#fff3cf'); rolo(P, -64, -98, 58); rolo(P, 66, -106, 48); P.ret(-16, 56, 34, 190, '#1b1e24'); P.ret(-60, 240, 122, 12, '#15161a'); g.restore(); };
// Fachada de cinema de rua: a marquise com o nome, as lâmpadas e as portas. acesa = 0 a 1.
const fachada = (P, acesa) => {
  const pedra = acesa ? '#5a2a34' : '#2a2430';
  P.ret(110, 30, 500, 360, P.linear(0, 30, 0, 390, [[0, claro(pedra, 0.08)], [1, escuro(pedra, 0.5)]]));
  for (const x of [110, 580]) P.ret(x, 30, 30, 360, P.linear(x, 0, x + 30, 0, [[0, escuro(pedra, 0.3)], [0.5, claro(pedra, 0.16)], [1, escuro(pedra, 0.4)]]));
  P.poli([[180, 30], [360, -14], [540, 30]], escuro(pedra, 0.25));
  // letreiro vertical
  P.redondo(326, 14, 68, 104, 6, acesa ? '#8f1d2c' : '#241c26');
  for (let i = 0; i < 5; i++) acesa ? P.lampada(360, 30 + i * 18, 4, '#ffe2a0', acesa) : P.oval(360, 30 + i * 18, 4, 4, '#3a3440');
  // marquise
  P.poli([[84, 126], [636, 126], [660, 196], [60, 196]], acesa ? '#3a1420' : '#1c1820');
  P.redondo(100, 134, 520, 52, 4, acesa ? '#fff3d4' : '#57505c');
  P.texto('AURORA', 360, 177, 46, 'Anton', acesa ? '#a8242c' : '#2c2630', { esp: 12 });
  for (let i = 0; i <= 19; i++) { const x = 92 + i * 28.2; acesa ? P.lampada(x, 128, 4.5, '#ffe2a0', acesa) : P.oval(x, 128, 4, 4, i % 7 === 3 ? '#6a6068' : '#3a3440'); acesa ? P.lampada(x, 192, 4.5, '#ffe2a0', acesa) : P.oval(x, 192, 4, 4, '#3a3440'); }
  // portas e bilheteria
  for (let i = 0; i < 4; i++) { const x = 176 + i * 96; P.ret(x, 228, 80, 162, acesa ? P.linear(0, 228, 0, 390, [[0, '#ffd890'], [1, '#c8763a']]) : '#16121a'); P.ret(x + 38, 228, 4, 162, acesa ? '#7a3a1c' : '#0c0a0e'); if (!acesa) for (let k = 0; k < 9; k++) P.ret(x, 236 + k * 18, 80, 2, cor('#3a3440', 0.7)); }
  for (const x of [130, 560]) { P.ret(x - 3, 234, 36, 110, '#c9983f'); P.ret(x, 237, 30, 104, acesa ? P.linear(0, 237, 0, 341, [[0, '#e8a04a'], [1, '#7a2a3a']]) : '#221c26'); }
};
const calcada = (P, y, c = '#2a2030') => P.ret(0, y, W, H - y, P.linear(0, y, 0, H, [[0, claro(c, 0.1)], [1, escuro(c, 0.6)]]));

VIDA.q_fachada = P => {
  ceu(P, '#070a1c', '#141834', '#2a2440'); P.estrelas(70, 150, 0.6);
  P.camada(p => p.cidade(240, 170, { c: '#141a30', dens: 0.25, jw: 4 }));
  fachada(P, 0); calcada(P, 388);
  // o aviso colado na porta e o poste solitário
  P.ret(306, 280, 30, 38, '#e8dcc0'); for (let i = 0; i < 4; i++) P.ret(310, 288 + i * 6, 22, 1.5, cor('#3a3028', 0.6));
  P.ret(52, 150, 6, 240, '#0e0c12'); P.poli([[55, 150], [84, 140], [84, 148], [58, 158]], '#0e0c12'); P.lampada(84, 152, 6, '#bcd7ff', 0.9); P.luz(84, 300, 150, '#8aa8e0', 0.28, 190);
  P.figura(600, 404, 150, NEGRO, { chapeu: true, vira: -1 });
  for (let i = 0; i < 60; i++) { const x = P.n(W), y = P.n(H); P.traco([[x, y], [x - 5, y + 16]], cor('#a8c0e8', 0.16), 1); }
  P.banho('#3a4a8a', 0.22); fim(P, 0.7);
};

VIDA.q_cabine = P => {
  sala(P, '#4a2c22', '#100808'); P.tijolo(0, 0, W, H, '#5a3226', { l: 60, a: 24 }); P.ret(0, 0, W, H, cor('#0c0608', 0.5));
  P.estante(18, 40, 190, 250, { andares: 3, tipo: 'latas', madeira: '#3a2416' });
  P.ret(610, 110, 84, 62, '#fff3cf'); P.feixe(520, 142, 22, 650, 140, 66, '#fff0c8', 0.95, 6); P.luz(650, 140, 190, '#ffe9b8', 0.7);
  projetor(P, 420, 170, 0.92);
  // seu Nicanor de boné, com uma lata debaixo do braço
  P.figura(262, 404, 226, NEGRO, { braco: 2 }); P.poli([[244, 186], [282, 186], [300, 194], [244, 194]], NEGRO);
  lata(P, 306, 262, 24, '#b08a4a');
  P.lampada(300, 40, 7, '#ffcf80'); P.luz(300, 150, 240, '#ffb060', 0.35);
  P.poeira(90, 520, 100, 700, 200, '#fff3d4', 0.8); fim(P, 0.6);
};

VIDA.q_latas = P => {
  sala(P, '#5a3a22', '#120a06');
  P.ret(0, 0, W, H, P.linear(0, 0, 0, H, [[0, '#2a160c', 0.2], [1, '#0a0604', 0.6]]));
  for (const y of [150, 300]) { P.ret(0, y, W, 20, P.linear(0, y, 0, y + 20, [[0, '#8a5a30'], [0.2, '#6a4222'], [1, '#2a160a']])); P.ret(0, y + 20, W, 26, cor('#000000', 0.4)); }
  P.luz(360, 60, 420, '#ffcf80', 0.7);
  // sete latas sem rótulo, cada uma de um metal
  const cs = ['#b08a4a', '#9aa2aa', '#a8705a', '#8a9a8a', '#b0a070', '#8a8aa0', '#c0a060'];
  for (let i = 0; i < 4; i++) lata(P, 126 + i * 156, 128, 62, cs[i]);
  for (let i = 0; i < 3; i++) lata(P, 204 + i * 156, 278, 62, cs[4 + i]);
  for (let i = 0; i < 7; i++) { const x = i < 4 ? 126 + i * 156 : 204 + (i - 4) * 156, y = i < 4 ? 116 : 266; P.texto(String(i + 1), x, y + 9, 26, 'Anton', cor('#1a100a', 0.55)); }
  P.poeira(120, 0, 0, W, H, '#ffe9c0', 0.5, 1.8); fim(P, 0.6);
};

VIDA.q_feixe = P => {
  P.ret(0, 0, W, H, '#07060c');
  P.ret(470, 40, 250, 300, P.linear(470, 0, 720, 0, [[0, '#fff7e0'], [1, '#f0d8a8']])); P.luz(600, 190, 330, '#fff0c8', 0.8);
  P.feixe(60, 150, 16, 600, 190, 290, '#fff3d4', 0.75, 14);
  projetor(P, 78, 176, 0.5);
  // a pessoa entra na luz e começa a virar imagem
  P.figura(430, 386, 250, NEGRO, { braco: 1 });
  P.camada(p => { for (let i = 0; i < 150; i++) { const t = p.r(), x = 446 + t * 190 + p.n(-10, 10), y = 150 + p.n(0, 230) - t * 30, r = p.n(1.5, 6) * (1 - t * 0.6); p.ret(x, y, r, r, cor(t < 0.5 ? '#1a0e14' : '#fff3d4', 0.9 - t * 0.5)); } });
  P.ret(0, 386, W, 34, P.linear(0, 386, 0, H, [[0, '#2a2030'], [1, '#08060a']])); P.oval(430, 392, 120, 14, cor('#fff3d4', 0.28));
  P.poeira(160, 80, 60, 640, 360, '#fff3d4', 0.9, 2.4); fim(P, 0.5);
};

VIDA.q_reabre = P => {
  ceu(P, '#0c1236', '#33205a', '#a8405a'); P.estrelas(60, 120, 0.7);
  P.feixe(60, 420, 18, -60, -40, 150, '#ffe9b8', 0.35, 16); P.feixe(660, 420, 18, 780, -40, 150, '#ffd8a8', 0.35, 16);
  P.camada(p => p.cidade(240, 180, { c: '#241a44', dens: 0.6, jw: 4 }));
  fachada(P, 1); calcada(P, 388, '#4a2030');
  P.luz(360, 250, 420, '#ffc87a', 0.7);
  P.poli([[300, 390], [420, 390], [470, 420], [250, 420]], '#a8242c');
  for (let j = 0; j < 3; j++) for (let i = 0; i < 18; i++) { const e = 0.6 + j * 0.25, x = -10 + i * 44 + (j % 2) * 22 + P.n(-8, 8); if (j === 2 && x > 250 && x < 470) continue; P.busto(x, 356 + j * 34, 26 * e + 6, escuro('#5a2440', 0.2 + j * 0.2)); }
  fim(P, 0.4);
};

// ------------------------------------------------ as sete cidades
VIDA.q_rio = P => {
  ceu(P, '#3a2a7a', '#e8705a', '#ffc87a', '#ffe6a8'); P.oval(520, 214, 46, 46, '#fff3cf'); P.luz(520, 214, 320, '#ffd890', 0.75);
  // o Corcovado ao fundo e o Pão de Açúcar na baía
  P.poli([[0, 250], [70, 150], [118, 96], [150, 130], [230, 232], [300, 250]], '#6a3a6a'); P.ret(116, 80, 3, 18, '#6a3a6a'); P.ret(108, 84, 19, 3, '#6a3a6a');
  P.poli([[330, 250], [372, 204], [400, 196], [432, 250]], '#5a2f5e'); P.poli([[420, 250], [470, 150], [500, 124], [528, 150], [560, 250]], '#4a2752');
  P.ret(0, 250, W, 40, P.linear(0, 250, 0, 290, [[0, '#ffb070'], [1, '#a8506a']])); for (let i = 0; i < 16; i++) P.ret(430 + P.n(-90, 180), 254 + i * 2.2, P.n(20, 90), 1.6, cor('#fff3cf', 0.5));
  // os Arcos da Lapa com o bondinho
  P.ret(0, 286, W, 134, '#2a1630'); P.ret(0, 282, W, 12, '#3a2040');
  for (let i = 0; i < 9; i++) { const x = 10 + i * 82; P.x.save(); P.x.globalCompositeOperation = 'destination-out'; P.redondo(x, 304, 56, 130, 28, '#000'); P.x.restore(); }
  P.camada(p => { ceu(p, '#3a2a7a', '#e8705a', '#ffc87a', '#ffe6a8'); p.ret(0, 286, W, 134, p.linear(0, 286, 0, H, [[0, '#c86a5a'], [1, '#5a2a4a']])); }, { modo: 'destination-over' });
  P.redondo(250, 252, 104, 30, 5, '#f0c040'); P.ret(250, 248, 104, 6, '#7a2a1c'); for (let i = 0; i < 5; i++) P.ret(258 + i * 19, 258, 12, 14, '#3a2030'); P.ret(300, 236, 2, 14, '#2a1630');
  P.palmeira(668, 420, 250, '#1c1024', { incl: -0.1 }); P.figura(120, 416, 110, NEGRO, { saia: true }); P.figura(160, 416, 118, NEGRO, { chapeu: true });
  fim(P, 0.4);
};

VIDA.q_la = P => {
  ceu(P, '#1c2a6a', '#b85a7a', '#ffb070', '#ffe0a0'); P.estrelas(40, 110, 0.5);
  P.poli([[0, 240], [110, 176], [220, 214], [330, 160], [470, 210], [590, 170], [720, 226], [720, 260], [0, 260]], '#4a2a5a');
  P.feixe(150, 250, 10, 60, -40, 110, '#ffe9b8', 0.3, 14); P.feixe(560, 250, 10, 690, -40, 110, '#ffe9b8', 0.3, 14);
  P.ret(0, 252, W, 168, P.linear(0, 252, 0, H, [[0, '#7a4a52'], [1, '#2a1620']]));
  // galpões de filmagem com o teto em arco e a caixa-d'água
  for (const [x, w, n] of [[40, 220, '1'], [290, 200, '2']]) { P.redondo(x, 196, w, 150, 60, P.linear(0, 196, 0, 346, [[0, '#d8b888'], [1, '#8a5a4a']])); P.ret(x, 262, w, 120, P.linear(0, 262, 0, 382, [[0, '#c8a070'], [1, '#6a4038']])); P.ret(x + w * 0.36, 300, w * 0.28, 82, '#2a1620'); P.texto(n, x + w * 0.16, 300, 44, 'Anton', cor('#3a1c1c', 0.75)); }
  for (const d of [-24, 24]) P.traco([[590 + d, 170], [590 + d * 1.5, 372]], '#1c0e16', 5); P.traco([[566, 250], [614, 290]], '#1c0e16', 3); P.traco([[614, 250], [566, 290]], '#1c0e16', 3);
  P.redondo(548, 100, 84, 76, 8, P.linear(548, 0, 632, 0, [[0, '#7a3a3a'], [0.4, '#d88a6a'], [1, '#5a2a2e']])); P.poli([[540, 104], [590, 76], [640, 104]], '#4a2028');
  P.palmeira(500, 400, 230, '#1c0e1c', { incl: 0.06 }); P.palmeira(690, 410, 280, '#1c0e1c', { incl: -0.08 });
  P.ret(0, 380, W, 40, '#1c0e16'); P.figura(250, 414, 96, NEGRO, { chapeu: true }); P.figura(282, 414, 90, NEGRO, { saia: true, braco: 1 });
  fim(P, 0.4);
};

VIDA.q_hk = P => {
  ceu(P, '#0a0c2a', '#2a1a5a', '#7a2a6a');
  P.poli([[0, 190], [120, 110], [250, 150], [380, 90], [520, 140], [720, 100], [720, 220], [0, 220]], '#1a1438');
  P.camada(p => p.cidade(250, 150, { c: '#161434', dens: 0.7, jw: 4, lmin: 26, lmax: 70 }));
  P.ret(0, 250, W, 60, P.linear(0, 250, 0, 310, [[0, '#2a2a6a'], [1, '#141038']])); for (let i = 0; i < 30; i++) P.ret(P.n(W), 254 + P.n(50), P.n(10, 50), 1.5, cor(P.um(['#ff5a7a', '#ffd058', '#5ae0e8']), 0.4));
  // o junco de velas vermelhas na baía
  P.poli([[380, 280], [470, 280], [456, 296], [392, 296]], '#1a0c14'); for (const [x, h] of [[402, 70], [430, 88], [454, 60]]) { P.ret(x, 280 - h, 2, h, '#1a0c14'); P.poli([[x + 2, 280 - h], [x + 26, 280 - h * 0.86], [x + 28, 280 - h * 0.2], [x + 2, 280 - h * 0.12]], '#c8342a'); }
  // a rua de letreiros: placas de néon penduradas dos dois lados
  for (const [x0, vira] of [[0, 1], [W, -1]]) for (let i = 0; i < 4; i++) { const w = 150 - i * 26, x = vira > 0 ? x0 : x0 - w; P.ret(x, 0, w, H, escuro('#2a1a3a', 0.2 + i * 0.12)); }
  const neon = ['#ff4a6a', '#ffd058', '#4ae0e0', '#ff8a3a', '#b86aff', '#6aff9a'];
  for (let i = 0; i < 12; i++) { const esq = i % 2 === 0, w = P.n(28, 46), h = P.n(70, 150), x = esq ? P.n(30, 190) : P.n(500, 660), y = P.n(20, 220), c = P.um(neon); P.redondo(x, y, w, h, 3, '#140c1c'); P.redondo(x + 3, y + 3, w - 6, h - 6, 2, cor(c, 0.9)); for (let k = 0; k < Math.floor(h / 26); k++) P.redondo(x + 8, y + 10 + k * 26, w - 16, 16, 2, cor('#140c1c', 0.75)); P.luz(x + w / 2, y + h / 2, 90, c, 0.35); }
  P.ret(0, 372, W, 48, P.linear(0, 372, 0, H, [[0, '#3a1a4a'], [1, '#0c0614']])); for (let i = 0; i < 26; i++) P.ret(P.n(W), 378 + P.n(38), P.n(14, 60), 2, cor(P.um(neon), 0.22));
  for (let i = 0; i < 9; i++) P.figura(210 + i * 36 + P.n(-8, 8), 410 + P.n(-4, 6), P.n(74, 96), NEGRO, { saia: i % 3 === 0, chapeu: i % 4 === 1 });
  fim(P, 0.45);
};

VIDA.q_roma = P => {
  ceu(P, '#5a8ac0', '#f0c890', '#ffe0a8', '#f6c070'); P.oval(120, 120, 40, 40, '#fff6d8'); P.luz(120, 120, 300, '#fff0c0', 0.7);
  // o Coliseu: três andares de arcos, um lado mais alto
  const cc = '#b8804a'; P.poli([[170, 330], [170, 150], [360, 130], [470, 130], [470, 190], [600, 196], [600, 330]], P.linear(170, 0, 600, 0, [[0, escuro(cc, 0.3)], [0.4, claro(cc, 0.2)], [1, escuro(cc, 0.35)]]));
  for (let j = 0; j < 3; j++) for (let i = 0; i < 11; i++) { const x = 182 + i * 38, y = 160 + j * 56; if (j === 0 && i > 7) continue; P.redondo(x, y + (i > 7 ? 6 : 0), 24, 42, 12, cor('#3a1c14', 0.85)); }
  // pinheiros de copa chata
  for (const [x, h] of [[60, 190], [660, 220], [628, 160]]) { P.ret(x - 3, 330 - h, 6, h, '#2a1a14'); P.oval(x, 330 - h, 46, 16, '#1c3a2a'); P.oval(x - 16, 326 - h, 26, 12, '#24482f'); }
  P.ret(0, 326, W, 94, P.linear(0, 326, 0, H, [[0, '#c89a6a'], [1, '#5a3424']])); for (let i = 0; i < 40; i++) P.oval(P.n(W), 336 + P.n(80), P.n(8, 18), 3, cor('#3a2014', 0.18));
  // a lambreta com duas pessoas
  P.oval(318, 392, 16, 16, NEGRO); P.oval(398, 392, 16, 16, NEGRO); P.poli([[310, 384], [330, 350], [344, 350], [350, 372], [400, 372], [408, 388], [318, 392]], NEGRO); P.ret(326, 330, 4, 24, NEGRO); P.ret(318, 328, 20, 4, NEGRO);
  P.figura(352, 372, 96, NEGRO, { senta: true, braco: 2, vira: -1 }); P.figura(382, 372, 90, NEGRO, { senta: true, saia: true, vira: -1 });
  P.banho('#ffb060', 0.16); fim(P, 0.35);
};

VIDA.q_paris = P => {
  ceu(P, '#3a4a7a', '#8a7a9a', '#e8b0a0', '#ffd8b0');
  for (let i = 0; i < 6; i++) P.oval(P.n(W), P.n(30, 150), P.n(60, 120), P.n(8, 16), cor('#ffe8d8', 0.35));
  // a torre ao longe
  const tx = 500, base = 300; P.poli([[tx - 60, base], [tx - 22, 170], [tx - 8, 80], [tx - 2, 20], [tx + 2, 20], [tx + 8, 80], [tx + 22, 170], [tx + 60, base], [tx + 40, base], [tx + 14, 196], [tx - 14, 196], [tx - 40, base]], '#3a3050'); P.ret(tx - 26, 164, 52, 8, '#3a3050'); P.ret(tx - 12, 78, 24, 5, '#3a3050'); P.ret(tx - 1, 4, 2, 18, '#3a3050');
  P.camada(p => p.cidade(300, 60, { c: '#4a4060', dens: 0.25, jw: 3, lmin: 40, lmax: 90 }));
  // telhados de zinco com mansardas e chaminés
  for (const [x, y, w] of [[-20, 250, 300], [240, 290, 260], [470, 262, 280]]) { P.poli([[x, y + 60], [x + 24, y], [x + w - 24, y], [x + w, y + 60]], P.linear(0, y, 0, y + 60, [[0, '#6a7088'], [1, '#3a3e54']])); P.ret(x, y + 60, w, 200, P.linear(0, y + 60, 0, H, [[0, '#d8c8b0'], [1, '#7a6a64']]));
    for (let i = 0; i < Math.floor(w / 62); i++) { const wx = x + 34 + i * 62; P.ret(wx, y + 18, 26, 34, '#e8dcc8'); P.ret(wx + 3, y + 22, 20, 28, P.r() < 0.5 ? '#ffd890' : '#2a2c44'); P.poli([[wx - 4, y + 18], [wx + 13, y + 6], [wx + 30, y + 18]], '#4a4e66'); P.ret(wx - 2, y + 76, 30, 44, P.r() < 0.4 ? '#ffcf80' : '#3a3850'); for (let k = 0; k < 5; k++) P.ret(wx - 4 + k * 8, y + 108, 2, 14, '#1c1a26'); }
    for (let i = 0; i < 3; i++) { const cx = x + 60 + i * (w / 3.4); P.ret(cx, y - 26, 34, 28, '#8a5a4a'); for (let k = 0; k < 3; k++) P.ret(cx + 3 + k * 10, y - 38, 7, 14, '#b8704a'); } }
  P.lampada(96, 214, 5, '#ffe2a0'); P.ret(94, 218, 4, 36, '#1c1a26');
  P.figura(360, 292, 70, NEGRO, { chapeu: true }); P.banho('#8a6ab0', 0.14); fim(P, 0.4);
};

VIDA.q_ny = P => {
  ceu(P, '#0c1438', '#2a2a6a', '#b8506a', '#ffb070');
  P.estrelas(50, 120, 0.5);
  P.camada(p => p.cidade(300, 190, { c: '#1a1c3a', dens: 0.6, jw: 4, lmin: 30, lmax: 80 }));
  // dois arranha-céus de agulha
  const torre = (x, w, h, c, agulha) => { P.ret(x - w / 2, 300 - h, w, h, P.linear(x - w / 2, 0, x + w / 2, 0, [[0, escuro(c, 0.3)], [0.5, claro(c, 0.1)], [1, escuro(c, 0.4)]])); for (let k = 1; k <= 3; k++) P.ret(x - w / 2 + k * w * 0.12, 300 - h - k * 14, w - k * w * 0.24, 16, c); P.poli([[x - 3, 300 - h - 42], [x, 300 - h - 42 - agulha], [x + 3, 300 - h - 42]], c); for (let yy = 300 - h + 8; yy < 296; yy += 9) for (let xx = x - w / 2 + 5; xx < x + w / 2 - 5; xx += 8) if (P.r() < 0.45) P.ret(xx, yy, 3.5, 5, cor('#ffd58a', P.n(0.3, 0.9))); };
  torre(250, 62, 210, '#2a2c52', 44); torre(430, 46, 176, '#33305a', 60);
  for (let i = 0; i < 7; i++) P.poli([[430 - 20 + i * 2.6, 124 - i * 9], [430 + 20 - i * 2.6, 124 - i * 9], [430, 108 - i * 9]], cor('#c8d0e0', 0.35));
  // a ponte de pedra com os cabos
  P.ret(0, 300, W, 120, P.linear(0, 300, 0, H, [[0, '#4a3a6a'], [1, '#100c24']])); for (let i = 0; i < 40; i++) P.ret(P.n(W), 326 + P.n(90), P.n(10, 50), 1.6, cor(P.um(['#ffd58a', '#ffb070', '#bcd7ff']), 0.2));
  for (const x of [140, 580]) { P.ret(x - 22, 196, 44, 150, '#1c1426'); P.x.save(); P.x.globalCompositeOperation = 'destination-out'; P.redondo(x - 14, 224, 11, 60, 6, '#000'); P.redondo(x + 3, 224, 11, 60, 6, '#000'); P.x.restore(); }
  P.camada(p => { ceu(p, '#0c1438', '#2a2a6a', '#b8506a', '#ffb070'); }, { modo: 'destination-over' });
  P.ret(0, 318, W, 10, '#1c1426'); const cabo = (x0, x1) => { const v = []; for (let i = 0; i <= 24; i++) { const t = i / 24; v.push([lerp(x0, x1, t), 200 + Math.sin(t * Math.PI) * 112]); } P.traco(v, '#1c1426', 3); for (let i = 1; i < 24; i++) P.traco([v[i], [v[i][0], 318]], cor('#1c1426', 0.8), 1); };
  cabo(-300, 140); cabo(140, 580); cabo(580, 1020);
  // a caixa-d'água no telhado de quem assiste
  P.ret(0, 372, 250, 48, '#0c0a14'); for (const d of [-16, 16]) P.ret(96 + d, 330, 4, 44, '#0c0a14'); P.redondo(70, 280, 56, 54, 4, '#16121e'); P.poli([[64, 284], [98, 256], [132, 284]], '#0c0a14');
  P.figura(196, 374, 80, NEGRO, { braco: 2 }); fim(P, 0.45);
};

VIDA.q_sampa = P => {
  ceu(P, '#1c1a5a', '#6a3a8a', '#e8607a', '#ffb878'); P.estrelas(30, 90, 0.4);
  P.camada(p => p.cidade(290, 210, { c: '#241c4a', dens: 0.65, jw: 4, lmin: 36, lmax: 90 }));
  // as torres de antena com luzes vermelhas
  for (const [x, h] of [[96, 250], [628, 220], [560, 180]]) { P.poli([[x - 12, 290], [x - 2, 290 - h], [x + 2, 290 - h], [x + 12, 290]], '#16122e'); for (let k = 1; k < 7; k++) P.traco([[x - 12 + k * 1.4, 290 - k * h / 7], [x + 12 - k * 1.4, 290 - k * h / 7]], '#16122e', 1.5); P.lampada(x, 290 - h, 3, '#ff5a4a'); P.lampada(x, 290 - h * 0.55, 2.4, '#ff5a4a'); }
  // o museu de vão livre: a caixa suspensa entre dois pórticos vermelhos
  P.ret(0, 290, W, 130, P.linear(0, 290, 0, H, [[0, '#4a2a5a'], [1, '#140c20']]));
  P.ret(170, 196, 380, 70, P.linear(0, 196, 0, 266, [[0, '#9ab0c8'], [0.5, '#5a6a8a'], [1, '#2a3048']])); for (let i = 0; i < 19; i++) P.ret(170 + i * 20, 196, 2, 70, cor('#1c2034', 0.7)); for (let i = 0; i < 40; i++) if (P.r() < 0.5) P.ret(174 + (i % 19) * 20, 204 + Math.floor(i / 19) * 30, 14, 22, cor('#ffd890', P.n(0.3, 0.8)));
  for (const x of [150, 550]) P.ret(x, 170, 20, 190, '#c8342a'); P.ret(150, 170, 420, 16, '#c8342a'); P.ret(150, 264, 420, 8, '#a8242c');
  P.luz(360, 330, 300, '#ffb070', 0.4);
  P.ret(0, 356, W, 64, P.linear(0, 356, 0, H, [[0, '#33203e'], [1, '#0c0814']]));
  for (let i = 0; i < 12; i++) P.figura(200 + i * 30 + P.n(-8, 8), 352 + P.n(0, 50), P.n(50, 84), NEGRO, { saia: i % 3 === 0, braco: i % 5 === 0 ? 1 : 0 });
  for (let i = 0; i < 9; i++) { P.lampada(40 + i * 80, 372, 3, '#ffe2a0', 0.8); }
  fim(P, 0.4);
};

VIDA.q_rotulo = P => {
  sala(P, '#6a4426', '#160c08'); P.ret(0, 250, W, 170, P.linear(0, 250, 0, H, [[0, '#8a5a30'], [0.06, '#6a4222'], [1, '#2a160a']])); P.ret(0, 248, W, 3, cor('#ffe6b8', 0.5));
  P.luz(330, 150, 380, '#ffcf80', 0.8);
  lata(P, 330, 262, 150, '#b08a4a', '#f6ecd4');
  P.estrela(330, 232, 24, '#a8242c', 0.45); P.anel(330, 232, 58, 23, cor('#a8242c', 0.8), 2.5);
  // a mão que acaba de colar o rótulo e o lápis ao lado
  P.poli([[560, 120], [720, 60], [720, 180], [590, 190]], NEGRO); P.oval(566, 158, 58, 34, NEGRO, -0.3); for (let i = 0; i < 4; i++) P.traco([[530 + i * 4, 150 + i * 12], [470 + i * 6, 176 + i * 12]], NEGRO, 15);
  const g = P.x; g.save(); g.translate(120, 340); g.rotate(-0.3); P.ret(-70, -5, 140, 10, '#e8b84a'); P.poli([[70, -5], [92, 0], [70, 5]], '#f6dcb0'); P.ret(-78, -5, 10, 10, '#c8342a'); g.restore();
  P.poeira(70, 0, 0, W, 260, '#ffe9c0', 0.5, 1.8); fim(P, 0.55);
};
for (const k in VIDA) if (k.startsWith('q_')) { VIDA[k].w = W; VIDA[k].h = H; VIDA[k].q = 0.86; VIDA[k].dobro = 2; }
})();
