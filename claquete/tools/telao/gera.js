// Pinta os telões e grava em assets/telao/<nome>.cena (WebP por dentro; a extensão evita a importação do Godot) e a versão
// miúda e desfocada em <nome>.fosco, que aparece na hora e serve de vidro para os painéis.
//   node tools/telao/gera.js                  todos
//   node tools/telao/gera.js escritorio,elenco /tmp/provas   só estes, em PNG de prova na pasta dada
//   node tools/telao/gera.js vida              as vinhetas da vida de quem fundou o estúdio e das decisões, em assets/vida
const { chromium } = require('playwright'), fs = require('fs'), path = require('path'), os = require('os');
const raiz = path.join(__dirname, '..', '..'), vida = process.argv[2] === 'vida', so = process.argv[2] && !['tudo', 'vida'].includes(process.argv[2]) ? process.argv[2].split(',') : null, prova = process.argv[3];
const saida = prova || path.join(raiz, 'assets', vida ? 'vida' : 'telao');
const fonte = n => `@font-face{font-family:${n};src:url(data:font/ttf;base64,${fs.readFileSync(path.join(raiz, 'assets/fontes', n + '.ttf')).toString('base64')})}`;
const FONTES = ['LeagueGothic', 'Anton', 'Limelight', 'Monoton', 'Pacifico', 'CourierPrime', 'PoiretOne', 'Righteous', 'BebasNeue', 'AbrilFatface', 'Lobster'].filter(n => fs.existsSync(path.join(raiz, 'assets/fontes', n + '.ttf')));
(async () => {
  fs.mkdirSync(saida, { recursive: true });
  const b = await chromium.launch(); const js = ['pintor.js', 'cenas.js', ...(vida ? ['vida.js', 'casos.js'] : [])].map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + `\nwindow.OBRAS=${vida ? 'VIDA' : 'CENAS'};window.Pintor=Pintor;`;
  const nova = async () => { const p = await b.newPage(); p.on('pageerror', e => console.log('ERRO', e.message)); p.on('console', m => console.log(m.text())); await p.setContent(`<style>${FONTES.map(fonte).join('')}</style>${FONTES.map(f => `<span style="font-family:${f}">Aa</span>`).join('')}`); await p.evaluate(() => document.fonts.ready); await p.addScriptTag({ content: js }); return p; };
  const p0 = await nova(); const nomes = (await p0.evaluate(() => Object.keys(OBRAS))).filter(n => (!so || so.includes(n)) && (!process.env.SO || n.startsWith(process.env.SO))); const fila = [...nomes], paginas = [p0]; while (paginas.length < Math.min(3, nomes.length)) paginas.push(await nova());
  await Promise.all(paginas.map(async p => { while (fila.length) { const n = fila.shift(), t = Date.now(); const r = await p.evaluate(([n, prova]) => { const c = OBRAS[n], w = c.w || 1920, h = c.h || 1080, P = new Pintor(w, h, c.semente || 7); c(P); const partes = P.partes || { '': P.tela }; const v = Object.entries(partes).map(([k, t]) => [k, t.toDataURL(prova ? 'image/png' : 'image/webp', c.q || 0.84)]); if (prova || P.partes || c.w) return v;
      const a = document.createElement('canvas'), b = document.createElement('canvas'), f = document.createElement('canvas'), m = 40, W = 256, H = 144; a.width = W; a.height = H; b.width = f.width = W; f.width += m * 2; f.height = H + m * 2; b.height = H;
      const x = a.getContext('2d'), y = f.getContext('2d'), z = b.getContext('2d'); x.imageSmoothingQuality = 'high'; x.drawImage(P.tela, 0, 0, W, H); y.drawImage(a, 0, 0, W, H, 0, 0, f.width, f.height); y.drawImage(a, m, m); z.filter = 'blur(4.5px)'; z.drawImage(f, -m, -m); return [...v, ['fosco', b.toDataURL('image/webp', 0.9)]]; }, [n, !!prova]);
    for (const [k, u] of r) { const arq = path.join(saida, k === 'fosco' ? n + '.fosco' : n + (k ? '_' + k : '') + (prova ? '.png' : '.cena')); fs.writeFileSync(arq, Buffer.from(u.split(',')[1], 'base64')); console.log(path.basename(arq), Math.round(fs.statSync(arq).size / 1024) + ' KB', Date.now() - t + ' ms'); } } }));
  await b.close();
})();
