"""Artes das placas de LED das arenas, com a marca do jogo: oito faixas de 4096 x 256 num arquivo só.
A placa física repete a arte, então o fim de cada faixa emenda com o começo. Precisa de cairosvg e Pillow."""
import io, json, math, os
import cairosvg
from PIL import Image, ImageDraw, ImageFont
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')) + '/'
W, H = 4096, 256
MARCA = json.load(open(RAIZ + 'data/marca.json'))
OURO, PRATA, BRONZE, TINTA, GIZ = '#F2B93B', '#DDE3E8', '#D08A54', '#101418', '#F1F4F5'
fonte = lambda s, n='cartaz': ImageFont.truetype(RAIZ + f'assets/fonts/{n}.ttf', s)


def svg(texto, w, h):
    return Image.open(io.BytesIO(cairosvg.svg2png(texto.encode(), output_width=w, output_height=h))).convert('RGBA')


def arte(n, h, cor=None):
    s, lw, lh = MARCA[n]
    im = svg(s, round(h * lw / lh), h)
    if cor:
        im.paste(Image.new('RGBA', im.size, cor), (0, 0), im.getchannel('A'))
    return im


def bandeira(cod, h):
    im = Image.open(io.BytesIO(cairosvg.svg2png(url=RAIZ + f'assets/flags/{cod}.svg', output_height=h, output_width=round(h * 1.5)))).convert('RGBA')
    ImageDraw.Draw(im).rectangle((0, 0, im.width - 1, h - 1), outline=(255, 255, 255, 70))
    return im


def fundo(desenho):
    """desenho em SVG de W x H, já com emenda nas pontas"""
    return svg(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{desenho}</svg>', W, H).convert('RGB')


def grad(i, *cores, vertical=False):
    p = ''.join(f'<stop offset="{k / (len(cores) - 1)}" stop-color="{c}"/>' for k, c in enumerate(cores))
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="{0 if vertical else 1}" y2="{1 if vertical else 0}">{p}</linearGradient>'


def monta(base, pecas, tam=118, letra=GIZ):
    """pecas: texto, imagem ou (texto, cor). A sobra vira espaço igual entre elas."""
    im = base.copy()
    d = ImageDraw.Draw(im)
    ps = [(p, letra) if isinstance(p, str) else p for p in pecas]
    larg = [p.width if isinstance(p, Image.Image) else d.textlength(p[0], font=fonte(tam)) for p in ps]
    vao = (W - sum(larg)) / len(ps)
    x = vao / 2
    for p, w in zip(ps, larg):
        if isinstance(p, Image.Image):
            im.paste(p, (int(x), (H - p.height) // 2), p)
        else:
            d.text((x, H / 2 + 4), p[0], font=fonte(tam), fill=p[1], anchor='lm')
        x += w + vao
    return im


def luz(im, k=0.16):
    """A faixa clareia no alto e escurece embaixo, bem pouco, para não parecer papel."""
    g = Image.linear_gradient('L').resize((W, H))
    alto = Image.blend(im, Image.new('RGB', im.size, 'white'), 0.10)
    baixo = Image.blend(im, Image.new('RGB', im.size, 'black'), k)
    return Image.composite(baixo, alto, g)


faixas = []
# 1. marca sobre tinta, com as raias passando
b = fundo(f'<rect width="{W}" height="{H}" fill="{TINTA}"/>' + ''.join(
    f'<path d="M{x + k * 52 + 118} -20L{x + k * 52} {H + 20}" stroke="{c}" stroke-width="30" fill="none"/>' for x in (1180, 3420, 3990 - W, 3990) for k, c in enumerate([OURO, PRATA, BRONZE])))
faixas.append(monta(b, [arte('marca', 172), 'JOGOS MUNDIAIS 2028', arte('simbolo', 172)]))
# 2. ouro com listras do cronômetro
list_ = ''.join(f'<path d="M{x} {H}l74 -{H}h30l-74 {H}z" fill="#ffffff" fill-opacity="{0.05 + 0.10 * (0.5 + 0.5 * math.cos(x / W * math.tau * 2)):.3f}"/>' for x in range(0, W, 64))
b = fundo('<defs>' + grad('g', '#E79A1C', '#F6C64E', '#E79A1C') + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/>' + list_)
faixas.append(monta(b, ['MAIS RÁPIDO', arte('marca_branca', 168, TINTA), 'MAIS ALTO', arte('simbolo_branco', 168, TINTA), 'MAIS LONGE'], 106, TINTA))
# 3. giz com os esportes
esp = [k for k in MARCA if k.startswith('i:') and k[2].isupper()]
b = fundo(f'<rect width="{W}" height="{H}" fill="{GIZ}"/>' + ''.join(f'<rect x="{x * 256}" y="0" width="256" height="{H}" fill="#101418" fill-opacity="{0.035 if x % 2 else 0}"/>' for x in range(16)))
cores = ['#E0522F', '#2394D6', '#3FA65A', '#E39A34', '#CF3F5C', '#8C6BE0', '#23B3A6']
ic = []
for k in range(5):
    ic.append([arte(esp[(k * 7 + j * 3) % len(esp)], 150, cores[(k * 2 + j) % 7]) for j in range(3)])
pecas = []
for k in range(2):
    pecas += ic[k * 2] + [('PODIUM 2028' if k == 0 else 'TODOS OS ESPORTES', TINTA)] + ic[k * 2 + 1]
faixas.append(monta(b, pecas, 92, TINTA))
# 4. água
ondas = ''
for k in range(5):
    pts = ' '.join(f'{x} {150 + k * 26 + 26 * math.sin(x / W * math.tau * (3 + k) + k * 1.7):.1f}' for x in range(0, W + 33, 32))
    ondas += f'<path d="M0 {H + 9}L{pts}L{W} {H + 9}z" fill="#7fd4ff" fill-opacity="0.13"/>'
b = fundo('<defs>' + grad('g', '#0E4E86', '#1D86C9', '#0E4E86') + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/>' + ondas)
faixas.append(monta(b, [arte('marca_branca', 168, '#ffffff'), 'TODO MUNDO NA MESMA RAIA'], 112, '#ffffff'))
# 5. fim de tarde em Los Angeles
def palma(x, h, k):
    t = f'<path d="M{x} {H}q{8 * k} {-h * 0.5} {4 * k} {-h}" stroke="#2a0f2b" stroke-width="7" fill="none"/>'
    for a in range(-80, 261, 34):
        r = math.radians(a)
        ex, ey = x + 4 * k + math.cos(r) * 62, H - h - math.sin(r) * 30 + 20
        t += f'<path d="M{x + 4 * k} {H - h}Q{(x + ex) / 2} {H - h - 34 - 10 * math.sin(r)} {ex:.0f} {ey:.0f}Q{(x + ex) / 2} {H - h - 14} {x + 4 * k} {H - h}" fill="#2a0f2b"/>'
    return t
morro = ' '.join(f'{x} {214 - 18 * math.sin(x / W * math.tau * 3) - 9 * math.sin(x / W * math.tau * 7 + 1):.0f}' for x in range(0, W + 65, 64))
b = fundo('<defs>' + grad('g', '#FFC163', '#F4703F', '#B8315E', vertical=True) + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/><circle cx="2050" cy="188" r="128" fill="#FFE7A8" fill-opacity="0.92"/>'
          + f'<path d="M0 {H}L{morro}L{W} {H}z" fill="#6b1f4f"/>' + ''.join(palma(x, h, k) for x, h, k in [(90, 176, 1), (3960, 150, -1), (1500, 176, -1), (1620, 140, 1), (2300, 150, 1), (2420, 184, -1)]))
faixas.append(monta(b, ['A CIDADE TODA', arte('simbolo_branco', 176, '#2a0f2b'), 'NA TORCIDA'], 116, '#FFF6E4'))
# 6. bandeiras
cod = 'BRA USA JAM KEN ETH JPN CHN FRA GBR GER ITA NED AUS NZL CAN CUB COL ARG MEX SWE NOR HUN KOR IND NGR RSA EGY MAR UKR POL ESP POR'.split()
b = fundo('<defs>' + grad('g', '#0a5f57', '#16998B', '#0a5f57') + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/>')
hb = 92
n = 15
for i, c in enumerate(cod[:30]):
    x = 60 + (i % n) * 162 + (81 if i // n else 0)
    f = bandeira(c, hb)
    b.paste(f, (x, 26 + (i // n) * 112), f)
d = ImageDraw.Draw(b)
d.text((2660, H / 2 + 4), '206 PAÍSES, UM PÓDIO', font=fonte(94), fill='#ffffff', anchor='lm')
faixas.append(b)
# 7. coral com arcos da pista
arcos = ''.join(f'<ellipse cx="{cx}" cy="{H + 40}" rx="{r}" ry="{r * 0.62}" fill="none" stroke="#ffffff" stroke-opacity="0.20" stroke-width="9"/>' for cx in (0, 2048, 4096) for r in range(180, 760, 56))
b = fundo('<defs>' + grad('g', '#C53A22', '#EE6A3C', '#C53A22') + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/>' + arcos)
faixas.append(monta(b, ['RESPIRE. SALTE. VENÇA.', arte('marca_branca', 168, '#ffffff')], 116, '#ffffff'))
# 8. noite roxa com degraus de pódio
deg = ''.join(f'<path d="M{x} {H}V{H - 60}h110V{H - 128}h110V{H - 40}h110V{H}z" fill="#ffffff" fill-opacity="0.09"/>' for x in range(90, W - 200, 512))
b = fundo('<defs>' + grad('g', '#2B1B58', '#6B47C9', '#2B1B58') + f'</defs><rect width="{W}" height="{H}" fill="url(#g)"/>' + deg)
faixas.append(monta(b, [arte('marca_branca', 168, '#ffffff'), ('OURO', OURO), ('PRATA', PRATA), ('BRONZE', BRONZE)], 122))

im = Image.new('RGB', (W, H * len(faixas)))
for k, f in enumerate(faixas):
    im.paste(luz(f), (0, k * H))
im.save(RAIZ + 'assets/ui/placas.png')
print(im.size)
