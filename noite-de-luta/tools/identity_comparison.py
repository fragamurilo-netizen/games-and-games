"""Monta folhas e comparação local, sem retocar as capturas de identity_gallery.gd."""
import argparse
import html
import json
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--dir', type=Path, default=Path('imagens/1.16.0/visual'))
args = parser.parse_args()
root = args.dir
roster = json.loads((root / 'atletas.json').read_text())
font_path = '/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'
font = ImageFont.truetype(font_path, 13)
for phase in ('antes', 'depois'):
    sheet = Image.new('RGB', (1760, 1285), '#101116')
    draw = ImageDraw.Draw(sheet)
    draw.text((12, 10), f'NOITE DE LUTA · {phase.upper()} · 40 identidades fixas (20 homens / 20 mulheres)', font=font, fill='#ffcf0d')
    pages = [Image.open(root / phase / f'{i:02}.png').convert('RGB') for i in range(1, 5)]
    for index, fighter in enumerate(roster):
        slot = index % 10
        page = pages[index // 10]
        x, y = (slot % 5) * 360 + 4, (slot // 5) * 500 + 46
        portrait = page.crop((x, y, x + 220, y + 220))
        tx, ty = index % 8 * 220, index // 8 * 250 + 35
        sheet.paste(portrait, (tx, ty))
        name = f'{index+1:02} · {fighter["first"]} {fighter["last"]}'
        while draw.textlength(name, font=font) > 214:
            name = name[:-2].rstrip('…') + '…'
        draw.text((tx+4, ty+226), name, font=font, fill='#eeeeee')
    sheet.save(root / f'folha-{phase}.png')
    for page in pages:
        page.close()

cards = []
for i, f in enumerate(roster):
    name = html.escape(f'{f["first"]} {f["last"]}')
    page, slot = i // 10 + 1, i % 10
    style = f'background-position:{slot%5*25}% {slot//5*100}%;'
    cards.append(f'<article data-sex="{f["sex"]}"><h2>{i+1:02} · {name}</h2><div class="pair">'
                 + ''.join(f'<figure><figcaption>{phase.title()}</figcaption><div role="img" aria-label="{phase.title()}: retrato e corpo de {name}" class="capture" style="{style}background-image:url({phase}/{page:02}.png)"></div></figure>' for phase in ('antes', 'depois'))
                 + '</div></article>')
page = '''<!doctype html><html lang="pt-BR"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>Noite de Luta · Revisão visual 1.16</title>
<style>*{box-sizing:border-box}body{margin:0;background:#101116;color:#eee;font:16px system-ui,sans-serif}header{padding:20px;border-bottom:2px solid #ffcf0d}h1{font-size:26px;margin:0 0 10px}p{max-width:1100px;color:#c4c5cc;line-height:1.5}a{color:#ffcf0d}label,select{font:inherit}select{padding:10px;margin-left:12px;background:#22242a;color:#eee;border:1px solid #999}main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,680px),1fr));gap:20px;padding:20px}article{border:1px solid #35363c;padding:10px}article[hidden]{display:none}h2{font-size:17px;margin:5px 0 12px}.pair{display:grid;grid-template-columns:1fr 1fr;gap:8px}figure{margin:0}figcaption{color:#ffcf0d;margin-bottom:5px}.capture{aspect-ratio:360/500;background-size:500% 200%;background-repeat:no-repeat}a:focus-visible,select:focus-visible{outline:3px solid white;outline-offset:4px}</style>
<header><h1>NOITE DE LUTA · REVISÃO VISUAL 1.16</h1><p>Os mesmos 40 atletas nas duas versões. Antes: renderização exata de 7fe1f7d, cache 9. Depois: reconstrução local de olhos, nariz, orelhas, cabelo e roupa, cache 11. Os primeiros 20 nomes da comparação anterior foram preservados. Imagens procedurais; não são fotografias nem imagens geradas por IA.</p>
<p><a href="folha-antes.png">Folha antes</a> · <a href="folha-depois.png">Folha depois</a> · <a href="roupas.png">Sete apresentações</a> · <a href="miniaturas.png">64 / 112 / 220 px</a> · <a href="detalhes.png">Detalhes ampliados</a> · <a href="../../../docs/VALIDACAO-VISUAL-1.16.md">Validação e limites</a></p>
<label>Elenco<select id="sex"><option value="">Todos</option><option value="m">Homens</option><option value="f">Mulheres</option></select></label></header><main>CARDS</main>
<script>document.querySelector('#sex').addEventListener('change',e=>document.querySelectorAll('article').forEach(c=>c.hidden=!!e.target.value&&c.dataset.sex!==e.target.value));</script></html>'''
(root / 'index.html').write_text(page.replace('CARDS', '\n'.join(cards)), encoding='utf-8')
print(root / 'index.html')
