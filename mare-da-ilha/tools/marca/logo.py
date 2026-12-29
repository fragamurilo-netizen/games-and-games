#!/usr/bin/env python3
"""Logo SWELLBORN em SVG a partir do contorno das letras (Saira Extra Condensed Black, OFL). O "O" é um tubo."""
import sys, math
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.boundsPen import BoundsPen
fonte, saida = sys.argv[1:3]
F = TTFont(fonte); gs = F.getGlyphSet(); cm = F.getBestCmap(); cap = F['OS/2'].sCapHeight
S = 200 / cap; SK = 0.16
def letra(ch, x):
    g = gs[cm[ord(ch)]]; p = SVGPathPen(gs); g.draw(TransformPen(p, (S, 0, S * SK, -S, x, 200))); return p.getCommands(), g.width * S
def bolha(cx, cy, r, sol, mar, furo):
    # tubo de frente: o sol inteiro atrás, a onda dobra por cima e o lábio cai
    onda = "M-60,34 C-58,-14 -32,-52 8,-52 C36,-52 55,-32 50,4 C45,-14 32,-26 14,-26 C-10,-26 -23,-5 -18,13 C-12,33 14,38 32,31 C44,27 54,20 62,10 L60,60 L-60,60 Z"
    fio = "M-50,22 C-46,-12 -24,-39 8,-41"
    return f'''<g transform="translate({cx},{cy}) scale({r/50})"><clipPath id="c"><circle r="50"/></clipPath><g clip-path="url(#c)"><rect x="-60" y="-60" width="120" height="120" fill="{sol}"/><path d="{onda}" fill="{mar}"/><path d="{fio}" fill="none" stroke="{furo}" stroke-width="3.4" stroke-linecap="round" opacity=".9"/><path d="M-40,30 C-38,4 -26,-20 -2,-30" fill="none" stroke="{furo}" stroke-width="2.4" stroke-linecap="round" opacity=".6"/></g></g>'''
def palavra(cor, sol, mar, furo):
    x = 0; o = []; esp = 5
    for ch in "SWELLB":
        d, w = letra(ch, x); o.append(d); x += w + esp
    r = 106; cx = x + r + 14; bol = bolha(cx, 100, r, sol, mar, furo); x = cx + r - 12
    for ch in "RN":
        d, w = letra(ch, x); o.append(d); x += w + esp
    return f'<path d="{" ".join(o)}" fill="{cor}"/>' + bol, x + 36
def svg(dentro, w, h, x0=0, y0=0): return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0} {y0} {w:.1f} {h}" width="{w:.0f}" height="{h}">{dentro}</svg>'
a, w = palavra('#f7f4ec', '#ff5a36', '#f7f4ec', '#0b3445'); open(f'{saida}/logo.svg', 'w').write(svg(a, w + 24, 236, -12, -18))
a, w = palavra('#06131b', '#ff5a36', '#06131b', '#f7f4ec'); open(f'{saida}/logo_escuro.svg', 'w').write(svg(a, w + 24, 236, -12, -18))
ic = f'<defs><linearGradient id="g" x2="0" y2="1"><stop offset="0" stop-color="#0f5468"/><stop offset="1" stop-color="#041a26"/></linearGradient></defs><rect width="256" height="256" rx="56" fill="url(#g)"/>' + bolha(128, 128, 96, '#ff5a36', '#f7f4ec', '#0b3445')
open(f'{saida}/icone.svg', 'w').write(svg(ic, 256, 256))
