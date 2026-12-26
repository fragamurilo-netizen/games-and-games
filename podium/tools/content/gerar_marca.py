"""Marca do Podium e ícones dos esportes, tudo em vetor. Grava data/marca.json (o jogo desenha no tamanho pedido,
sempre nítido) e icon.svg. Uso: python3 gerar_marca.py [folha.html]

A marca é um P feito de três raias de atletismo, com o fim escalonado como os degraus: ouro por fora, prata e bronze.
No nome, o símbolo é a primeira letra; as outras usam as mesmas curvas. Os ícones são o equipamento de cada esporte,
em traço da mesma família, numa grade de 24."""
import json, os, sys
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')) + '/'
OURO, PRATA, BRONZE = '#F2B93B', '#E3E8EC', '#C77B45'
TINTA = '#101418'


def tr(d, w, c='#fff'):
    return f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}"/>'


def faixa(k, c, w=14, p=18, W=126, R=50, pes=(150, 132, 114)):
    x = y = w / 2 + k * p
    r = R - k * p
    xr = W - w / 2 - R
    fim = x if k == 2 else 2 * p + w + (p - w)
    return tr(f'M{x} {pes[k]}V{y}H{xr}A{r} {r} 0 0 1 {xr} {y + 2 * r}H{fim}', w, c)


def simbolo(cs):
    return ''.join(faixa(k, cs[k]) for k in range(3))


def letras(txt, H, t, g):
    e, s, x = t / 2, '', 0
    for c in txt:
        if c == 'O':
            w, r = H * 1.20, (H - t) / 2
            s += tr(f'M{x+e+r} {e}H{x+w-e-r}a{r} {r} 0 0 1 0 {2*r}H{x+e+r}a{r} {r} 0 0 1 0 {-2*r}Z', t)
        elif c == 'D':
            w, r = H * 1.04, (H - t) / 2
            s += tr(f'M{x+e} {e}H{x+w-e-r}a{r} {r} 0 0 1 0 {2*r}H{x+e}Z', t)
        elif c == 'I':
            w = t
            s += tr(f'M{x+e} {H}V0', t)
        elif c == 'U':
            w = H * 1.0
            r = (w - t) / 2
            s += tr(f'M{x+e} 0V{H-e-r}a{r} {r} 0 0 0 {2*r} 0V0', t)
        elif c == 'M':
            w = H * 1.22
            r = (w - t) / 4
            s += tr(f'M{x+e} {H}V{e}H{x+w-e-r+1}', t) + tr(f'M{x+w-e-r} {e}a{r} {r} 0 0 1 {r} {r}V{H}', t) + tr(f'M{x+w/2} {e}V{H}', t)
        x += w + g
    return s, x - g


def svg(corpo, w, h):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{corpo}</svg>'


MED = (OURO, PRATA, BRONZE)
BR = ('#fff',) * 3
nome, larg = letras('ODIUM', 114, 28, 14)
arte = {
    'simbolo': [svg(simbolo(MED), 126, 150), 126, 150],
    'simbolo_branco': [svg(simbolo(BR), 126, 150), 126, 150],
    'marca': [svg(simbolo(MED) + f'<g transform="translate(142,0)">{nome}</g>', round(142 + larg), 150), round(142 + larg), 150],
    'marca_branca': [svg(simbolo(BR) + f'<g transform="translate(142,0)">{nome}</g>', round(142 + larg), 150), round(142 + larg), 150],
}
for k in range(3):   # cada raia sozinha, para a abertura desenhar uma de cada vez
    arte[f'raia{k}'] = [svg(faixa(k, '#fff'), 126, 150), 126, 150]
arte['nome'] = [svg(nome, round(larg), 114), round(larg), 114]

# ---------------------------------------------------------------- ícones: s traço, f cheio, c círculo, d disco
def ic(*ps, w=1.8):
    o = ''
    for p in ps:
        k, v = p[0], p[1:].strip()
        if k == 's': o += f'<path d="{v}" fill="none" stroke="#fff" stroke-width="{w}" stroke-linejoin="round"/>'
        if k == 'f': o += f'<path d="{v}" fill="#fff"/>'
        if k in 'cd':
            x, y, r = v.split()
            o += f'<circle cx="{x}" cy="{y}" r="{r}" ' + (f'fill="none" stroke="#fff" stroke-width="{w}"/>' if k == 'c' else 'fill="#fff"/>')
    return svg(o, 24, 24)


ONDA = 'M2 {y}q2.5 -2.6 5 0t5 0t5 0t5 0'
def onda(*ys): return ['s ' + ONDA.format(y=y) for y in ys]


E = {
 'Atletismo': ic('s M3 21V9a6 6 0 0 1 6 -6h12', 's M8 21V11a3 3 0 0 1 3 -3h10', 's M13 21v-7a1 1 0 0 1 1 -1h7'),
 'Natação': ic('d 17 7.5 2.4', 's M3 12.5l6 -6l6.5 6', *onda(17, 21)),
 'Ginástica artística': ic('s M7 2v8', 's M17 2v8', 'c 7 14.5 4.2', 'c 17 14.5 4.2'),
 'Tiro esportivo': ic('c 12 12 8.6', 'c 12 12 4', 's M12 1v6', 's M12 17v6', 's M1 12h6', 's M17 12h6'),
 'Saltos ornamentais': ic('s M2 5h10', 's M4 5v17', 's M14 5.5q5 1 5 9', 'f M15.6 13.5h6.8l-3.4 4z', 's M9 21q2.5 -2.6 5 0t5 0t3 -.6'),
 'Escalada esportiva': ic('s M12 2.5c-5 0 -7 3 -7 7v5a7 7 0 0 0 14 0v-5', 's M19 9.5l-4.6 -4.6', 's M15.5 2.8l-1.6 2l3 2.6'),
 'Skate': ic('s M2 8.5q1.5 4 5 4h10q3.500 0 5 -4', 'c 7.500 17 2.3', 'c 16.500 17 2.3'),
 'Ciclismo BMX': ic('c 5.500 16.500 4.200', 'c 18.500 16.500 4.200', 's M5.500 16.500l4.500 -7h6.500l-4 7z', 's M18.500 16.500l-2.800 -10.500h4', 's M8 7.500h4'),
 'Vela': ic('s M12 2v15', 'f M13.500 3.500q7 5 7 11.500h-7z', 's M10.300 6q-5 4 -6.300 9h6.300', 's M3 18.500h18l-2.500 3.500h-13z'),
 'Canoagem slalom': ic('s M6 2v9', 's M18 2v9', 's M6 4h12', *onda(15, 19.5)),
 'Hipismo': ic('s M6 21c-.5 -7 1.500 -11 6 -14l-.5 -4l4 3.500l5 6l-2.500 3l-5 -2c1 3.500 3 4.500 3.500 7.500z', 'd 14.800 9.300 1'),
 'Remo': ic('s M3 21L18 6', 'f M16 5.500l4.500 -4.500l2.500 2.500l-4.500 4.500z', 's M21 21L6 6', 'f M8 5.500l-4.500 -4.500l-2.500 2.500l4.500 4.500z'),
 'Canoagem velocidade': ic('s M1.500 14q10.500 7 21 0q-10.500 -3.500 -21 0z', 's M5 20L19 4', 'f M17 3.500q4 -3 4.500 -2t-2 4.500z', 'f M7 20.500q-4 3 -4.500 2t2 -4.500z'),
 'Maratona aquática': ic('c 12 8 4.500', 's M12 3.500v9', *onda(16.500, 21)),
 'Ciclismo de estrada': ic('c 5.500 16 4.300', 'c 18.500 16 4.300', 's M5.500 16l4 -8h7l-4.500 8z', 's M18.500 16l-3 -11h3.500q2 .5 1 3', 's M7.500 5.500h4'),
 'Ciclismo de pista': ic('c 12 12 9.500', 'c 12 12 2', 's M12 2.500v7.500', 's M20.200 16.700l-6.400 -3.700', 's M3.800 16.700l6.400 -3.700'),
 'Triatlo': ic('s M3 5.500q3 -3 6 0t6 0t6 0', 'c 7 13 0.100', 'c 6.500 16.500 4', 'c 17.500 16.500 4', 's M6.500 16.500l4 -6h4l3 6'),
 'Tiro com arco': ic('s M6 2q12 2 12 10t-12 10', 's M6 2v20', 's M2 12h18', 'f M19 8.500l4 3.500l-4 3.500z'),
 'Golfe': ic('s M9 21V2.500', 'f M10 2.500l9 3.500l-9 3.500z', 's M4 21h16', 'd 16 17.500 1.900'),
 'Levantamento de peso': ic('s M1 12h22', 's M6 4v16', 's M18 4v16', 's M3 7.500v9', 's M21 7.500v9', w=2.2),
 'Ginástica de trampolim': ic('s M2 13.500q10 4.500 20 0', 's M4 14v7', 's M20 14v7', 's M12 11V3', 's M8.500 6.300L12 2.800l3.500 3.500'),
 'Boxe': ic('s M7 16.500c-3 -2 -4 -5 -3.500 -8.500q1 -5 7 -5q8 0 9 5.500q.5 4.500 -2.500 8z', 's M7 16.500v4.500h10v-4.500', 's M4 10.500q4 2.500 7.500 0'),
 'Taekwondo': ic('s M3 21l6.500 -8.500', 's M9.500 12.500l11.500 -8', 's M9.500 12.500l-2.500 -5', 'd 5.200 5 2.300', 's M9.500 12.500l4 8.500'),
 'Esgrima': ic('s M3 21L20 2', 's M21 21L4 2', 's M4 15.500a5 5 0 0 0 5 5', 's M20 15.500a5 5 0 0 1 -5 5'),
 'Judô': ic('s M1.500 9h21', 's M1.500 13.500h21', 's M10 9l4 4.500', 's M14 9l-4 4.500', 's M10.500 13.500l-4 8', 's M13.500 13.500l4 8'),
 'Luta livre': ic('c 12 12 9.800', 'c 12 12 5.500', 's M9.500 12h5', 's M12 9.500v5'),
 'Tênis': ic('c 12 12 9.500', 's M4.500 6q7 6 0 12', 's M19.500 6q-7 6 0 12'),
 'Tênis de mesa': ic('s M14.500 15.500l5.500 5.500', 's M4.500 13.500a7.300 7.300 0 1 1 10.300 -10.300q3.500 5 0 11.300q-6.300 3.500 -10.300 -1z', 'd 20 13.500 2', w=2),
 'Badminton': ic('s M8 14.500L3 4.500', 's M10.700 15V3', 's M13.300 15V3', 's M16 14.500l5 -10', 's M5 8.500q7 2.500 14 0', 'f M7.500 15.500h9q0 6 -4.500 6t-4.500 -6z'),
 'Squash': ic('s M2.500 21V3h19v18', 's M2.500 10h19', 's M12 21v-6.500', 's M2.500 14.500h19', 'd 16.500 6.500 1.600'),
 'Vôlei': ic('c 12 12 9.500', 's M12 12q0 -6 5.500 -7.800', 's M12 12q5.200 3 4 8.500', 's M12 12q-5.200 3 -9.300 -1.200', 's M9 2.900q-1.500 4.500 3 9.100'),
 'Vôlei de praia': ic('c 10 9 6.800', 's M10 9q0 -4 4 -5.300', 's M10 9q3.500 2 3 6', 's M10 9q-3.500 2 -6.500 -.8', 's M1.500 21q5 -4 10.500 -1.500t10.500 -1.500'),
 'Futebol': ic('c 12 12 9.500', 'f M12 7.800l4 2.900l-1.500 4.700h-5l-1.500 -4.700z', 's M12 8V2.500', 's M16 10.700l5 -1.700', 's M14.500 15.400l3 4.200', 's M9.500 15.400l-3 4.200', 's M8 10.700l-5 -1.700'),
 'Handebol': ic('s M2.500 21V5h19v16', 's M7 5v16', 's M12 5v16', 's M17 5v16', 's M2.500 10.500h19', 's M2.500 16h19', w=1.5),
 'Hóquei sobre grama': ic('s M15 2v13.500a4 4 0 0 1 -8 0', 'd 17.500 19 2.300', w=2.6),
 'Polo aquático': ic('c 12 8 5.800', 's M6.500 6.500q5.500 3 11 0', 's M12 2.200v11.600', *onda(17, 21)),
 'Lacrosse': ic('s M2.500 21.500L12 12', 's M12 12q-1.500 -7 3.500 -9.500q4 -1 6 1t1 6q-2.500 5 -10.500 2.500z', 's M13.500 7.500l4.500 4', 's M16 4l5 4.500'),
 'Basquete': ic('c 12 12 9.500', 's M12 2.500v19', 's M2.500 12h19', 's M5.300 5.300q6 6.700 0 13.400', 's M18.700 5.300q-6 6.700 0 13.400'),
 'Basquete 3x3': ic('s M4 2.500h16v10h-4', 's M4 2.500v10h4', 's M7.500 12.500h9', 's M8 12.500l1.500 8', 's M16 12.500l-1.500 8', 's M8.500 16.500h7', 's M9.500 20.500h5'),
 'Rugby 7': ic('s M4 20q-2.500 -9 4 -13t12 -3q1.500 7 -3.500 12.500t-12.500 3.500z', 's M8 16l8 -8', 's M9.500 11.500l3 3', 's M12 9l3 3'),
 'Flag football': ic('s M2 8.500h20v5h-20z', 'f M4.500 13.500h4l-1 8.500l-2.500 -1.500z', 'f M15.500 13.500h4l-.5 7l-2.500 1.500z', 's M10 8.500v5', 's M14 8.500v5'),
 'Surfe': ic('s M2 20c0 -10 6 -16 13 -16c5 0 7 3 7 6c-2.500 -2.500 -7 -2 -7.500 2c-.4 4 3.500 7 7.500 8z', 's M6 20q.5 -6 4.500 -9'),
 'Mountain bike': ic('s M1.500 20l7 -13l4.500 8l3 -4.500l6.500 9.500z', 's M6 11.600l2.500 1.700l2.300 -1.900'),
 'Críquete': ic('s M5 22V7', 's M9.500 22V7', 's M14 22V7', 's M3.800 5.500h5', 's M10.200 5.500h5', 'd 19.500 9 2.500'),
 'Pentatlo moderno': ic('s M12 2.200l9.500 7l-3.600 11.200h-11.800l-3.600 -11.200z', 'd 12 2.700 1.900', 'd 21.200 9.300 1.900', 'd 17.900 20.200 1.900', 'd 6.100 20.200 1.900', 'd 2.800 9.300 1.900'),
 'Ginástica rítmica': ic('s M3 21L9 12', 's M9 12c3 -9 8 -9 7 -4.500s-6.500 3.500 -4 7s9 1.500 9.500 -3', 's M12 19q5 3 9 -1'),
 'Nado artístico': ic('s M9 15.500V6.500l3.500 -4.500', 's M15 15.500V8l4 -3.500', *onda(17, 21)),
 'Beisebol': ic('c 12 12 9.500', 's M5.500 4.700q5 7.300 0 14.600', 's M18.500 4.700q-5 7.300 0 14.600', 's M6 9.500l3 -.8', 's M6 14.500l3 .8', 's M18 9.500l-3 -.8', 's M18 14.500l-3 .8'),
 'Softbol': ic('s M4 21L17 8q3.500 -3.500 5 -2t-2 5L7 24', 's M2.500 19.500l3 3', 'c 6.500 7 4'),
 # interface
 'jogos': ic('s M2 21v-7h6.500', 's M8.500 21V8h7v13', 's M15.500 17H22v4', 's M1 21.100h22', 'd 12 4 1.900'),
 'livre': ic('c 12 13.500 8', 's M12 13.500V9', 's M9.500 2.500h5', 's M12 2.500v3', 's M18 6l1.800 1.800'),
 'carreira': ic('c 12 15.500 6', 's M8.800 10.400L5 2h4.500l2.500 6l2.500 -6H19l-3.800 8.400'),
 'opcoes': ic('s M2 6h10', 's M17 6h5', 's M2 12h3', 's M10 12h12', 's M2 18h11', 's M18 18h4', 'c 14.500 6 2.300', 'c 7.500 12 2.300', 'c 15.500 18 2.300'),
 'sair': ic('s M13 3H4v18h9', 's M9 12h12', 's M16.500 7.500L21 12l-4.500 4.500'),
 'recordes': ic('s M6 3h12v7a6 6 0 0 1 -12 0z', 's M6 5H2.500q0 5.500 4.500 6', 's M18 5h3.500q0 5.500 -4.500 6', 's M12 16v5', 's M7.500 21h9'),
 'historico': ic('s M4 7a9.500 9.500 0 1 1 -1.400 6', 's M3.500 2.500v5h5', 's M12 7v5.500l4 2'),
 'som': ic('s M3 9h4l5.500 -5v16l-5.500 -5h-4z', 's M16 8.500q3 3.500 0 7', 's M18.500 5.500q6 6.500 0 13'),
 'video': ic('s M2 4h20v13h-20z', 's M12 17v4', 's M7 21h10'),
 'jogo': ic('s M7 7h10q5 0 5 6t-2.500 6t-3.800 -3.500h-7.400q-1.300 3.500 -3.800 3.500t-2.500 -6t5 -6z', 's M8 9.500v4', 's M6 11.500h4', 'd 16.500 11.500 1.300'),
 'acesso': ic('d 12 4 2.200', 's M3.500 8.500q8.500 2.500 17 0', 's M12 9.700v5.300', 's M12 14.500l-4 7.500', 's M12 14.500l4 7.500'),
 'estrela': ic('f M12 2l3 6.800l7.300 .7l-5.500 4.900l1.600 7.300l-6.400 -3.800l-6.400 3.800l1.600 -7.300l-5.500 -4.900l7.300 -.7z'),
 'pausa': ic('s M8 4v16', 's M16 4v16', w=3),
}
for k, v in E.items():
    arte['i:' + k] = [v, 24, 24]
json.dump(arte, open(RAIZ + 'data/marca.json', 'w'), ensure_ascii=False, indent=0)
open(RAIZ + 'icon.svg', 'w').write(svg(f'<rect width="256" height="256" fill="{TINTA}" rx="0"/><path d="M0 0H166A90 90 0 0 1 256 90V256H0Z" fill="{TINTA}"/>'
    f'<g transform="translate(58,32) scale(1.28)">{simbolo(MED)}</g>', 256, 256).replace('rx="0"', 'rx="44"'))
esportes = {e['esporte'] for e in json.load(open(RAIZ + 'data/esportes.json'))['esportes']}
falta = [e for e in esportes if e not in E]
print(len(arte), 'peças;', 'faltam: ' + ', '.join(falta) if falta else 'todos os esportes têm ícone')
if len(sys.argv) > 1:
    h = '<body style="background:#101418;color:#aaa;font:11px sans-serif;margin:10px">'
    for k, (s, w, hh) in arte.items():
        if k.startswith('i:'):
            h += f'<div style="display:inline-block;width:104px;height:92px;text-align:center"><div style="zoom:2.5">{s}</div>{k[2:]}</div>'
        else:
            h += f'<div style="display:inline-block;margin:8px">{s}</div>'
    open(sys.argv[1], 'w').write(h + f'<img src="{RAIZ}icon.svg" width=128><img src="{RAIZ}icon.svg" width=32>')
