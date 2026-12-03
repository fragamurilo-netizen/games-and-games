"""Empacota as capturas de identity_gallery.gd numa galeria local com comparação."""
import html
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'build'
roster = json.loads((BUILD / 'galeria-2.2-final/roster.json').read_text())
cards = []
for i, f in enumerate(roster):
    age = 2027 - f['by'] - (1 if f['bm'] > 1 else 0)
    name = html.escape(f.get('first', f.get('fn', '')) + ' ' + f.get('last', f.get('ln', '')))
    page, slot = i // 10 + 1, i % 10
    col, row = slot % 5, slot // 5
    cards.append(f'''<article data-sex="{'m' if i < 30 else 'f'}" data-age="{age}" data-div="{f['div']}" data-page="{page:02}">
    <div class="picture" role="img" aria-label="Retrato e corpo inteiro de {name}" style="background-image:url('galeria-2.2-final/{page:02}.png');background-position:{col * 25}% {row * 100}%"></div>
    <div class="tag">{i+1:02} · {html.escape(f['div'])} · {age} anos · {html.escape(f.get('nation', ''))}</div></article>''')
divs = sorted({f['div'] for f in roster})
page = '''<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Noite de Luta · Galeria 2.2</title><style>
*{box-sizing:border-box}body{margin:0;background:#101116;color:#eee;font:16px system-ui,sans-serif}header{padding:24px;position:sticky;top:0;z-index:2;background:#101116f5;border-bottom:2px solid #ffcf0d}h1{font-size:25px;margin:0 0 8px}p{color:#c4c5cc;margin:4px 0 16px;max-width:900px;line-height:1.5}.controls{display:flex;gap:12px;flex-wrap:wrap;align-items:center}select,button,a{font:inherit;color:inherit}select,button{background:#202126;border:1px solid #73747c;padding:10px}button[aria-pressed=true]{background:#ffcf0d;color:#101116}a{color:#ffcf0d;margin-right:12px}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(320px,1fr));gap:12px;padding:20px;max-width:1800px;margin:auto}.picture{aspect-ratio:360/500;background-size:500% 200%;background-repeat:no-repeat}.tag{padding:10px;color:#c4c5cc}article{border:1px solid #35363c}article[hidden]{display:none}button:focus-visible,select:focus-visible,a:focus-visible{outline:3px solid #fff;outline-offset:3px}#count{color:#ffcf0d}
</style><header><h1>NOITE DE LUTA · IDENTIDADES 2.2</h1><p>60 atletas, 30 homens e 30 mulheres. Retrato e pesagem compartilham a identidade. As seis páginas cobrem as 12 divisões do jogo e idades de 18 a 60 anos. A comparação usa as mesmas sementes da versão 2.1.</p>
<div class="controls"><label>Elenco <select id="sex"><option value="">Todos</option><option value="m">Homens</option><option value="f">Mulheres</option></select></label>
<label>Categoria <select id="division"><option value="">Todas</option>DIVISIONS</select></label>
<label>Idade <select id="age"><option value="">Todas</option><option value="young">18–29</option><option value="adult">30–44</option><option value="old">45–60</option></select></label>
<button id="before" aria-pressed="false">Ver versão 2.1</button><button id="catalog" aria-pressed="false">Catálogo de cabelos e barbas</button><span id="count" aria-live="polite">60 atletas</span></div>
<p style="margin-top:14px;margin-bottom:0"><a href="NoiteDeLuta-2.2.0.apk">APK 2.2</a><a href="editor-2.2/03-corpo.png">Editor de anatomia</a><a href="editor-2.2/04-roupa.png">Editor de roupas</a></p></header><main>CARDS</main>
<script>const cards=[...document.querySelectorAll('article')],sex=document.querySelector('#sex'),division=document.querySelector('#division'),age=document.querySelector('#age'),before=document.querySelector('#before'),catalog=document.querySelector('#catalog');
function filter(){let count=0;cards.forEach(c=>{const n=+c.dataset.age;c.hidden=!!((sex.value&&sex.value!==c.dataset.sex)||(division.value&&division.value!==c.dataset.div)||(age.value==='young'&&n>=30)||(age.value==='adult'&&(n<30||n>=45))||(age.value==='old'&&n<45));if(!c.hidden)count++});document.querySelector('#count').textContent=count+' atletas'}
[sex,division,age].forEach(e=>e.addEventListener('change',filter));
function render(){const old=before.getAttribute('aria-pressed')==='true',cat=catalog.getAttribute('aria-pressed')==='true',dir=old?'galeria-2.1':(cat?'catalogo-2.2':'galeria-2.2-final');cards.forEach(c=>c.querySelector('.picture').style.backgroundImage=`url('${dir}/${c.dataset.page}.png')`);before.textContent=old?'Voltar à versão 2.2':'Ver versão 2.1'}
before.addEventListener('click',()=>{before.setAttribute('aria-pressed',before.getAttribute('aria-pressed')!=='true');catalog.setAttribute('aria-pressed','false');render()});catalog.addEventListener('click',()=>{catalog.setAttribute('aria-pressed',catalog.getAttribute('aria-pressed')!=='true');before.setAttribute('aria-pressed','false');render()});</script></html>'''
page = page.replace('DIVISIONS', ''.join(f'<option>{d}</option>' for d in divs)).replace('CARDS', '\n'.join(cards))
(BUILD / 'Galeria-2.2.html').write_text(page)
print('build/Galeria-2.2.html')
