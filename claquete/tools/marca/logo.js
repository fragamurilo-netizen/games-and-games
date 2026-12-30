// Gera o logo e o ícone em assets/marca a partir das letras do próprio jogo.
//   node tools/marca/logo.js [pasta de saída]     provas: node tools/marca/logo.js /tmp/x provas
const { chromium } = require('playwright'), fs = require('fs'), path = require('path');
const raiz = path.join(__dirname, '..', '..'), saida = process.argv[2] || path.join(raiz, 'assets', 'marca');
const fonte = n => `@font-face{font-family:${n};src:url(data:font/ttf;base64,${fs.readFileSync(path.join(raiz, 'assets/fontes', n + '.ttf')).toString('base64')})}`;
const estrela = (x, y, r, k = 0.44) => { let d = ''; for (let i = 0; i < 10; i++) { const a = -Math.PI / 2 + i * Math.PI / 5, q = i % 2 ? r * k : r; d += (i ? 'L' : 'M') + (x + q * Math.cos(a)).toFixed(1) + ' ' + (y + q * Math.sin(a)).toFixed(1); } return d + 'Z'; };
const defs = `<defs>
<linearGradient id="ouro" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff6d6"/><stop offset=".42" stop-color="#ffd15c"/><stop offset=".5" stop-color="#f3a51f"/><stop offset=".56" stop-color="#ffc94a"/><stop offset="1" stop-color="#e2801a"/></linearGradient>
<linearGradient id="feixe" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fffbe9"/><stop offset=".55" stop-color="#ffe49a"/><stop offset="1" stop-color="#f7b13a"/></linearGradient>
<linearGradient id="lado" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#a3222d"/><stop offset="1" stop-color="#4c0d1d"/></linearGradient>
<radialGradient id="halo"><stop offset="0" stop-color="#ffe9a8" stop-opacity=".95"/><stop offset=".35" stop-color="#ffbf47" stop-opacity=".38"/><stop offset="1" stop-color="#ff9d2e" stop-opacity="0"/></radialGradient>
<radialGradient id="fundo" cx=".5" cy=".34" r=".8"><stop offset="0" stop-color="#b5232f"/><stop offset=".6" stop-color="#6d1224"/><stop offset="1" stop-color="#2c0813"/></radialGradient>
</defs>`;
// peças: letras (texto) e o A, que é um refletor aceso debaixo de uma estrela
const alto = 300, base = 400;
function palavra(p, larg, fam, esp) {
  let x = 0, letras = '', a = [];
  for (const c of p) {
    if (c === '*') { a.push(x + 104); x += 208 + esp; continue; }
    letras += `<text x="${x.toFixed(1)}" y="${base}" font-family="${fam}" font-size="${alto / 0.7365 * 1}">${c}</text>`; x += larg[c] + esp;
  }
  return { w: x - esp, letras, a };
}
const feixe = (cx, topo) => `M${cx - 17} ${topo + 96}L${cx + 17} ${topo + 96}L${cx + 104} ${base}L${cx + 52} ${base}L${cx} ${topo + 190}L${cx - 52} ${base}L${cx - 104} ${base}Z`;
function logo(p, larg, linha, op = {}) {
  const o = palavra(p, larg, 'Anton', 12), topo = base - alto, mx = 90, W = o.w + mx * 2, H = 740, cima = 150;   // folga para o brilho da estrela não cortar
  const corpo = o.letras + o.a.map(c => `<path d="${feixe(c, topo)}"/>`).join('') , est = o.a.map(c => `<path d="${estrela(c, topo + 14, 82)}"/>`).join('');
  let ex = ''; for (let i = 26; i > 0; i--) ex += `<g transform="translate(0 ${i})">${corpo}${est}</g>`;
  const chapa = op.chapa === false ? '' : `<g transform="translate(${o.w / 2} 496)"><path d="M${-o.w / 2 + 6} -32H${o.w / 2 + 14}L${o.w / 2 - 14} 32H${-o.w / 2 - 22}Z" fill="#17131a"/>${Array.from({ length: 5 }, (_, i) => `<path d="M${-o.w / 2 + 10 + i * 54} -32h27l-28 64h-27z" fill="#fff3d2"/><path d="M${o.w / 2 - 19 - i * 54} -32h27l-28 64h-27z" fill="#fff3d2"/>`).join('')}<text x="-3" y="15" text-anchor="middle" font-family="LeagueGothic" font-size="46" letter-spacing="9" fill="#fff3d2">${linha}</text></g>`;
  return { W, H, svg: `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="${-mx} ${-cima} ${W} ${H}">${defs}
${o.a.map(c => `<circle cx="${c}" cy="${topo + 14}" r="${op.halo || 250}" fill="url(#halo)" opacity=".75"/>`).join('')}
<g stroke="#1a0710" stroke-width="30" stroke-linejoin="round" fill="#1a0710">${corpo}${est}<g transform="translate(0 26)">${corpo}${est}</g></g>
<g fill="url(#lado)">${ex}</g>
<g fill="url(#ouro)" >${o.letras}</g><g fill="url(#feixe)">${o.a.map(c => `<path d="${feixe(c, topo)}"/>`).join('')}</g>
<g stroke="#5c1020" stroke-width="12" stroke-linejoin="round" fill="#5c1020">${est}</g><g fill="#fffdf2">${est}</g>
${chapa}</svg>` };
}
// FILMDOM: o O é um rolo de filme com a estrela no eixo, e a película dele corre por baixo da palavra
const rolo = (x, y, r) => { let f = ''; for (let i = 0; i < 5; i++) { const a = -Math.PI / 2 + Math.PI / 5 + i * Math.PI * 2 / 5; f += `M${(x + r * .63 * Math.cos(a) + r * .2).toFixed(1)} ${(y + r * .63 * Math.sin(a)).toFixed(1)}a${r * .2} ${r * .2} 0 1 0 ${-r * .4} 0a${r * .2} ${r * .2} 0 1 0 ${r * .4} 0Z`; } return `M${x + r} ${y}a${r} ${r} 0 1 0 ${-2 * r} 0a${r} ${r} 0 1 0 ${2 * r} 0Z${f}`; };
function marca(larg, linha, op = {}) {
  let x = 0, letras = '', R = 178, cx = 0;
  for (const c of 'FILMDOM') { if (c === 'O') { cx = x + R - 6; x += 2 * R - 12 + 14; continue; } letras += `<text x="${x.toFixed(1)}" y="${base}" font-family="Anton" font-size="${alto / 0.7365}">${c}</text>`; x += larg[c] + 14; }
  const w = x - 14, cy = base - larg.alto / 2, mx = 110, cima = 110, W = w + 2 * mx, H = 710, corpo = letras + `<path fill-rule="evenodd" d="${rolo(cx, cy, R)}"/>`;
  let ex = ''; for (let i = 26; i > 0; i--) ex += `<g transform="translate(0 ${i})">${corpo}</g>`;
  const y0 = 462, h = 92, furos = Array.from({ length: Math.floor((w + 40) / 30) }, (_, i) => `<rect x="${-14 + i * 30}" y="${y0 + 8}" width="15" height="10" rx="2.5"/><rect x="${-14 + i * 30}" y="${y0 + h - 18}" width="15" height="10" rx="2.5"/>`).join('');
  const fita = op.semfita ? '' : `<path d="M-28 ${y0}H${w + 28}V${y0 + h}H-28Z" fill="#17131a" stroke="#1a0710" stroke-width="10" stroke-linejoin="round"/><g fill="#fff3d2">${furos}</g><text x="${w / 2 + 5}" y="${y0 + 65}" text-anchor="middle" font-family="LeagueGothic" font-size="52" letter-spacing="11" fill="#ffd15c">${linha}</text>`;
  return { W, H, svg: `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="${-mx} ${-cima + 40} ${W} ${H}">${defs}
<circle cx="${cx}" cy="${cy}" r="300" fill="url(#halo)" opacity=".7"/>
<g stroke="#1a0710" stroke-width="30" stroke-linejoin="round" fill="#1a0710">${corpo}<g transform="translate(0 26)">${corpo}</g></g>
<circle cx="${cx}" cy="${cy}" r="${R}" fill="#4c0d1d"/>${fita}<g fill="url(#lado)">${ex}</g><g fill="url(#ouro)">${corpo}</g>
<path d="${estrela(cx, cy + 2, R * .36)}" fill="#7d1424" stroke="#7d1424" stroke-width="9" stroke-linejoin="round"/><path d="${estrela(cx, cy + 2, R * .33)}" fill="#fffdf2"/></svg>` };
}
const icone = `<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">${defs}
<rect x="24" y="24" width="976" height="976" rx="212" fill="url(#fundo)" stroke="#ffc94a" stroke-width="22"/>
<clipPath id="q"><rect x="35" y="35" width="954" height="954" rx="201"/></clipPath>
<g clip-path="url(#q)"><circle cx="512" cy="480" r="560" fill="url(#halo)" opacity=".55"/>
<path d="M512 752H1010V882H512Z" fill="#17131a"/><g fill="#fff3d2">${Array.from({ length: 9 }, (_, i) => `<rect x="${560 + i * 52}" y="768" width="27" height="19" rx="5"/><rect x="${560 + i * 52}" y="847" width="27" height="19" rx="5"/>`).join('')}</g></g>
<circle cx="512" cy="538" r="372" fill="#360812"/><circle cx="512" cy="510" r="372" fill="#5a1020"/><path fill-rule="evenodd" d="${rolo(512, 510, 372)}" fill="url(#ouro)"/>
<path d="${estrela(512, 516, 150)}" fill="#7d1424" stroke="#7d1424" stroke-width="22" stroke-linejoin="round"/><path d="${estrela(512, 516, 142)}" fill="#fffdf2"/></svg>`;
// Android: a frente (só o rolo, dentro da área que nenhum recorte de ícone corta), o fundo e a silhueta de uma cor
const pecaRolo = k => `<g transform="translate(512 512) scale(${k}) translate(-512 -520)"><circle cx="512" cy="538" r="372" fill="#360812"/><circle cx="512" cy="510" r="372" fill="#5a1020"/><path fill-rule="evenodd" d="${rolo(512, 510, 372)}" fill="url(#ouro)"/><path d="${estrela(512, 516, 150)}" fill="#7d1424" stroke="#7d1424" stroke-width="22" stroke-linejoin="round"/><path d="${estrela(512, 516, 142)}" fill="#fffdf2"/></g>`;
const quadro = (d, l) => `<svg xmlns="http://www.w3.org/2000/svg" width="${l}" height="${l}" viewBox="0 0 1024 1024" style="display:block">${defs}${d}</svg>`;
const frente = quadro(pecaRolo(.8), 432), atras = quadro('<rect width="1024" height="1024" fill="url(#fundo)"/><circle cx="512" cy="512" r="560" fill="url(#halo)" opacity=".55"/>', 432);
const mono = quadro(`<g transform="translate(512 512) scale(.8) translate(-512 -510)"><path fill-rule="evenodd" d="${rolo(512, 510, 372)}${estrela(512, 516, 142)}" fill="#fff"/></g>`, 432);
(async () => {
  fs.mkdirSync(saida, { recursive: true });
  const b = await chromium.launch(), p = await b.newPage({ deviceScaleFactor: 1 });
  const css = `<style>${['Anton', 'LeagueGothic'].map(fonte).join('')}*{margin:0}body{background:transparent}</style>`;
  await p.setContent(css + '<span style="font-family:Anton">a</span><span style="font-family:LeagueGothic">a</span>'); await p.evaluate(() => document.fonts.ready);
  const larg = await p.evaluate(t => { const c = document.createElement('canvas').getContext('2d'); c.font = t + 'px Anton'; const r = {}; for (const k of 'ABCDEFGHIJKLMNOPQRSTUVWXYZ ') r[k] = c.measureText(k).width; const m = c.measureText('E'); r.alto = m.actualBoundingBoxAscent; return r; }, alto / 0.7365);
  const grava = async (nome, svg, w, h, fundo) => { await p.setViewportSize({ width: Math.ceil(w), height: Math.ceil(h) }); await p.setContent(css + `<div style="${fundo || ''}">${svg}</div>`); await p.evaluate(() => document.fonts.ready); await p.screenshot({ path: path.join(saida, nome), omitBackground: !fundo }); };
  if (process.argv[3] === 'provas') {
    const v = [['ESTREL*TO', 'CEM ANOS DE CINEMA, UM ESTÚDIO: O SEU'], ['CINEMAGN*TA', 'CEM ANOS DE CINEMA, UM ESTÚDIO: O SEU'], ['EM CART*Z', 'CEM ANOS DE CINEMA, UM ESTÚDIO: O SEU']].map(q => logo(q[0], larg, q[1]));
    let y = 0; const W = 2100; const t = v.map(o => { const k = Math.min(1700 / o.W, 1.1); const s = `<g transform="translate(${(W - o.W * k) / 2 + 90 * k} ${y + 30 + 150 * k}) scale(${k})">${o.svg.replace(/^<svg[^>]*>/, '').replace(/<\/svg>$/, '')}</g>`; y += o.H * k + 10; return s; }).join('');
    await grava('nomes.png', `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${y}"><rect width="${W}" height="${y}" fill="#131722"/>${t}</svg>`, W, y, 'background:#131722');
  }
  for (const [lg, fr] of [['en', 'MAKE FILMS. MAKE HISTORY.'], ['es', 'HAZ CINE. HAZ HISTORIA.']]) { const o = marca(larg, fr); await grava('logo.' + lg + '.png', o.svg, o.W, o.H); }
  const l = marca(larg, 'FAÇA FILMES. FAÇA HISTÓRIA.'), curto = marca(larg, '', { semfita: true });
  await grava('logo.png', l.svg, l.W, l.H);
  await grava('logo_curto.png', curto.svg, curto.W, curto.H);
  await grava('icone.png', icone, 1024, 1024);
  await grava('icone_192.png', icone.replace('width="1024" height="1024"', 'width="192" height="192" style="display:block"'), 192, 192);
  await grava('icone_frente_432.png', frente, 432, 432); await grava('icone_fundo_432.png', atras, 432, 432); await grava('icone_mono_432.png', mono, 432, 432);
  if (process.argv[3] === 'provas') await grava('logo_fundo.png', l.svg, l.W, l.H, 'background:#131722');
  await b.close();
})();
