"""Cortes e barbas usados em 2026 e 2027, em medida de barbeiro. Lido por gera.py.

Cabelo: alto [frente, meio, coroa] em cm de fio; lado e nuca em cm; degrade {tipo taper, baixo, medio, alto, burst, drop,
temporal ou undercut, pente em mm}; franja {tipo reta, edgar, lateral, cortina, V ou texturizada, cm}; risca {lado meio,
esquerda, direita ou baixa, navalha}; sentido frente, tras, lado, cima, topete, cai ou natural; cacho em mm de diâmetro
(0 liso, 22 ou mais é onda, 8 a 21 cacho, menos de 8 crespo); mecha em mm; desalinho de 0 a 1; volume em cm acima do
couro; tranca {tipo nago, costura, embutida, twist ou box, fileiras, mm de grossura, vao em mm, desenho, cm, presa};
preso coque alto, samurai, coque baixo, rabo, puff, puffs ou dois coques; cor {raiz, ponta, mechas}.
pesos: quanto o corte aparece em cabelo [liso, ondulado, cacheado, crespo].

Barba: mm de pelo em cada parte; linhas da bochecha e do pescoço; forma do queixo; formato do bigode; falhas de 0 a 1.
genetica é a barba mínima para conseguir usar; peso, o quanto aparece.

A ordem é a do save: corte novo entra sempre no fim.
"""

CABELOS = [
    dict(nome="Crop desfiado com franja em V e degradê baixo", sexo="m", familia="crop", alto=[4.5, 4.0, 3.0], lado=1.4, nuca=.6, volume=2.0,
         degrade={"tipo": "baixo", "pente": 1.0}, franja={"tipo": "V", "cm": 3.5}, sentido="frente", mecha=7, desalinho=.55, pesos=[1.3, 1.1, .2, 0]),
    dict(nome="Ondas soltas atrás da orelha com taper", sexo="m", familia="flow", alto=[12, 11, 9], lado=6, nuca=4.5, volume=3.2, volume_lado=1.3,
         degrade={"tipo": "taper", "pente": 4.0}, sentido="tras", cacho=38, mecha=12, desalinho=.45, orelha="atras", pesos=[.5, 1.4, .3, 0]),
    dict(nome="Mullet moderno com burst e franja picotada", sexo="m", familia="mullet", alto=[5.5, 5.0, 6.0], lado=.9, nuca=11, volume=2.6,
         degrade={"tipo": "burst", "pente": .5}, franja={"tipo": "texturizada", "cm": 4.5}, sentido="frente", mecha=8, desalinho=.6, mullet=True, pesos=[.9, 1.1, .3, 0]),
    dict(nome="Cachos caídos na testa com low taper", sexo="m", familia="cacho", alto=[9, 8, 6], lado=2.2, nuca=.6, volume=4.2, volume_lado=.9,
         degrade={"tipo": "taper", "pente": 1.5}, franja={"tipo": "texturizada", "cm": 6.5}, sentido="frente", cacho=14, mecha=14, desalinho=.4, pesos=[.1, .7, 1.8, .2]),
    dict(nome="Afro redondo com degradê temporal", sexo="m", familia="afro", alto=[5.5, 6.0, 5.5], lado=4.0, nuca=2.0, volume=4.8, volume_lado=3.0,
         degrade={"tipo": "temporal", "pente": .5}, contorno=True, cacho=4, mecha=4, desalinho=.15, pesos=[0, 0, .2, 1.3]),
    dict(nome="Nagô de costura em curva até a nuca", sexo="m", familia="tranca", alto=[1.2, 1.2, 1.2], lado=1.0, nuca=1.0,
         degrade={"tipo": "taper", "pente": 1.0}, contorno=True, tranca={"tipo": "costura", "fileiras": 8, "mm": 10.0, "vao": 3.0, "desenho": "curva", "cm": 9.0, "presa": "nuca"},
         cacho=4, mecha=10, desalinho=0, pesos=[0, .02, .25, 1.0]),
    dict(nome="Twists de duas pernas na altura da orelha", sexo="", familia="twist", alto=[11, 11, 11], lado=1.0, nuca=1.0, volume=3.0,
         degrade={"tipo": "medio", "pente": .8}, contorno=True, tranca={"tipo": "twist", "fileiras": 0, "mm": 7.0, "vao": 2.0, "desenho": "quadrado", "cm": 11.0, "presa": "solta"},
         cacho=4, mecha=7, desalinho=.25, sentido="cai", pesos=[0, 0, .25, 1.1]),
    dict(nome="Bob reto na linha do queixo", sexo="f", familia="bob", alto=[25, 24, 22], lado=19, nuca=11, volume=1.4, volume_lado=1.8,
         risca={"lado": "meio", "navalha": False}, sentido="cai", ponta="reta", mecha=6, desalinho=.05, pesos=[1.0, .6, .05, 0]),
    dict(nome="Quatro tranças de luta em dois coques baixos", sexo="f", familia="tranca", alto=[40, 40, 40], lado=40, nuca=40,
         tranca={"tipo": "embutida", "fileiras": 4, "mm": 18.0, "vao": 4.0, "desenho": "reto", "cm": 42.0, "presa": "dois coques baixos"}, preso="coque baixo", no="trancado",
         mecha=18, desalinho=.1, pesos=[.5, .5, .5, .5]),
    dict(nome="Camadas borboleta com franja cortina", sexo="f", familia="longo", alto=[24, 38, 46], lado=34, nuca=48, volume=2.4, volume_lado=2.2, camadas=[24, 34, 48],
         franja={"tipo": "cortina", "cm": 14}, sentido="cai", cacho=55, mecha=16, desalinho=.2, ponta="camadas", pesos=[.8, 1.0, .2, 0]),
]

BARBAS = [
    dict(nome="Rente desenhada com costeleta em degradê", bochecha=2.5, costeleta=1.0, mandibula=4, queixo=5, bigode=4, mosca=4, linha_bochecha="media", linha_pescoco="alta",
         forma="quadrada", bigode_forma="natural", nitidez=.75, degrade=.95, genetica=.6, peso=1.5),
    dict(nome="Bigode cheio com barba por fazer de 2 mm", bochecha=2, costeleta=2, mandibula=2, queixo=2.2, bigode=11, mosca=2, linha_bochecha="natural", linha_pescoco="media",
         forma="natural", bigode_forma="chevron", nitidez=.15, genetica=.6, peso=.8),
    dict(nome="Cheia em bico com laterais curtas", bochecha=9, costeleta=6, mandibula=24, queixo=55, bigode=12, mosca=18, linha_bochecha="media", linha_pescoco="media",
         forma="ponta", bigode_forma="natural", nitidez=.4, degrade=.5, genetica=.78, peso=.5),
    dict(nome="Cavanhaque solto com bochecha limpa", bochecha=0, costeleta=0, mandibula=0, queixo=13, bigode=7, mosca=8, linha_pescoco="alta",
         forma="redonda", bigode_forma="natural", nitidez=.35, genetica=.45, peso=.5),
]
