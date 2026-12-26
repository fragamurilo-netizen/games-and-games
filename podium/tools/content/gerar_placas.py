"""Placas de publicidade das arenas, com a marca do jogo. Precisa de cairosvg e Pillow."""
import io, json, os
import cairosvg
from PIL import Image, ImageDraw, ImageFont
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')) + '/'
W, H = 2048, 128
MARCA = json.load(open(RAIZ + 'data/marca.json'))
fonte = lambda s: ImageFont.truetype(RAIZ + 'assets/fonts/cartaz.ttf', s)


def arte(n, h, cor=None):
    im = Image.open(io.BytesIO(cairosvg.svg2png(MARCA[n][0].encode(), output_height=h))).convert('RGBA')
    if cor:
        im.paste(Image.new('RGBA', im.size, cor), (0, 0), im.getchannel('A'))
    return im


LINHAS = [('#101418', None, '#F1F4F5', ['*', 'JOGOS MUNDIAIS 2028']), ('#F2B93B', '#101418', '#101418', ['MAIS RÁPIDO', '*', 'MAIS ALTO']),
          ('#F1F4F5', '#101418', '#101418', ['JOGOS MUNDIAIS 2028', '*']), ('#1D6FA8', '#ffffff', '#ffffff', ['*', 'TODOS OS ESPORTES'])]
im = Image.new('RGB', (W, H * 4))
d = ImageDraw.Draw(im)
for r, (fundo, cor, letra, itens) in enumerate(LINHAS):
    y = r * H
    d.rectangle((0, y, W, y + H), fill=fundo)
    pecas = [arte('marca' if cor is None else 'marca_branca', 92, cor) if t == '*' else t for t in itens]
    larg = [p.width if not isinstance(p, str) else d.textlength(p, font=fonte(62)) for p in pecas]
    # reparte a sobra entre as peças, para a placa emendar com a seguinte
    vao = (W - sum(larg)) / len(pecas)
    x = vao / 2
    for p, w in zip(pecas, larg):
        if isinstance(p, str):
            d.text((x, y + H / 2), p, font=fonte(62), fill=letra, anchor='lm')
        else:
            im.paste(p, (int(x), y + 24), p)
        x += w + vao
im.save(RAIZ + 'assets/ui/placas.png')
