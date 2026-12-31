// As vinhetas de assets/vida sem navegador: o mesmo Pintor, com o canvas do pacote @napi-rs/canvas no lugar do Chromium.
// Serve onde o Playwright não tem navegador instalado. O traço sai quase igual ao de gera.js; na dúvida, prefira gera.js.
// As vinhetas da campanha (q_) enchem a tela inteira nas sessões, então saem daqui com o dobro do tamanho: VIDA.q_x.dobro.
//   node tools/telao/gera_vida_node.js q_           só as que começam com q_ (as da campanha)
//   node tools/telao/gera_vida_node.js q_ /tmp/p    em PNG de prova na pasta dada
//   LINGUA=en node tools/telao/gera_vida_node.js q_ só as que têm palavra a trocar, em <nome>.en.cena
const { createCanvas, GlobalFonts } = require('@napi-rs/canvas'), fs = require('fs'), path = require('path'), vm = require('vm');
const raiz = path.join(__dirname, '..', '..'), so = process.argv[2] || '', prova = process.argv[3];
const lingua = process.env.LINGUA || '', sufixo = lingua ? '.' + lingua : '';
const saida = prova || path.join(raiz, 'assets', 'vida');
for (const n of ['LeagueGothic', 'Anton', 'Limelight', 'Monoton', 'Pacifico', 'CourierPrime', 'PoiretOne', 'Righteous', 'BebasNeue', 'AbrilFatface', 'Lobster']) { const a = path.join(raiz, 'assets/fontes', n + '.ttf'); if (fs.existsSync(a)) GlobalFonts.registerFromPath(a, n); }
globalThis.document = { createElement: () => createCanvas(1, 1) };
globalThis.window = globalThis;
const js = ['linguas.js', 'pintor.js', 'cenas.js', 'mesa.js', 'vida.js', 'casos.js', 'cartoes.js', 'campanha.js'].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + `\nglobalThis.OBRAS=VIDA;globalThis.Pintor=Pintor;Pintor.prototype.troca=TROCA['${lingua}'];`;
vm.runInThisContext(js);
fs.mkdirSync(saida, { recursive: true });
// Pintura em dobro: a tela e cada camada nascem com o dobro de pontos, e o desenho continua nas medidas de sempre.
const camada1 = Pintor.prototype.camada;
function camada2(fn, { borrao = 0, modo = 'source-over', alfa = 1, recorte = null } = {}) {
  const S = this.dobro, c = createCanvas(this.w * S, this.h * S), antes = this.x; this.x = c.getContext('2d'); this.x.scale(S, S); fn(this); const feito = this.x; this.x = antes;
  this.x.save(); if (recorte) { this.x.beginPath(); recorte(this.x); this.x.clip(); }
  this.x.globalCompositeOperation = modo; this.x.globalAlpha = alfa; if (borrao) this.x.filter = `blur(${borrao * S}px)`;
  this.x.drawImage(c, 0, 0, this.w, this.h); this.x.restore(); return feito.canvas;
}
for (const n of Object.keys(OBRAS).filter(n => n.startsWith(so))) {
  const c = OBRAS[n], S = c.dobro || 1, P = new Pintor(c.w || 1920, c.h || 1080, c.semente || 7);
  Pintor.prototype.camada = S > 1 ? camada2 : camada1;
  if (S > 1) { P.dobro = S; P.tela.width = P.w * S; P.tela.height = P.h * S; P.x = P.tela.getContext('2d'); P.x.scale(S, S); }
  c(P);
  if (P.troca && !P.trocou) continue;
  const arq = path.join(saida, n + sufixo + (prova ? '.png' : '.cena'));
  fs.writeFileSync(arq, prova ? P.tela.toBuffer('image/png') : P.tela.toBuffer('image/webp', 84));
  console.log(path.basename(arq), Math.round(fs.statSync(arq).size / 1024) + ' KB');
}
