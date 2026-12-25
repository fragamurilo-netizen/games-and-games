"""Recorta a Archivo variável (Omnibus-Type, SIL OFL 1.1) nos seis cortes que o jogo usa.
Uso: npm pack @fontsource-variable/archivo; extrair; python3 gerar_fontes.py PASTA/package/files
Precisa de fonttools e brotli. Um só tipo, do estreito dos números ao largo dos títulos."""
import os, sys
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.merge import Merger
RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')) + '/assets/fonts/'
CORTES = {  # arquivo: (peso, largura, nome)
    'cartaz': (820, 125, 'Podium Cartaz'),        # títulos de tela e marca
    'destaque': (800, 65, 'Podium Destaque'),     # nomes e avisos no placar
    'titulo': (650, 66, 'Podium Titulo'),
    'numero': (720, 68, 'Podium Numero'),         # tempos e placares
    'texto': (430, 93, 'Podium Texto'),
    'texto_forte': (620, 91, 'Podium Texto Forte'),
}
def main(src):
    for arq, (w, d, nome) in CORTES.items():
        tmp = []
        for sub in ('latin', 'latin-ext'):
            f = instantiateVariableFont(TTFont(f'{src}/archivo-{sub}-standard-normal.woff2'), {'wght': w, 'wdth': d})
            f.flavor = None
            p = f'/tmp/_{arq}_{sub}.ttf'; f.save(p); tmp.append(p)
        m = Merger().merge(tmp)
        # o espaço original some entre as palavras nos tamanhos de tela
        for g in ('space', 'uni00A0'):
            m['hmtx'][g] = (max(m['hmtx'][g][0], int(m['head'].unitsPerEm * (0.205 if d < 80 else 0.235))), 0)
        if arq == 'numero':
            # algarismos de largura igual e sem kerning, para o relógio não tremer
            cm, mt = m.getBestCmap(), m['hmtx']
            gs = [cm[c] for c in range(48, 58)]
            larg = max(mt[g][0] for g in gs)
            for g in gs:
                av, lsb = mt[g]
                dx = (larg - av) // 2
                m['glyf'][g].coordinates.translate((dx, 0)); m['glyf'][g].recalcBounds(m['glyf'])
                mt[g] = (larg, lsb + dx)
            del m['GPOS']
        for r in m['name'].names:
            if r.nameID in (1, 3, 4, 6, 16):
                r.string = nome if r.nameID != 6 else nome.replace(' ', '')
        m.save(RAIZ + arq + '.ttf')
        print(arq, len(m.getGlyphOrder()), 'letras')
if __name__ == '__main__':
    main(sys.argv[1])
