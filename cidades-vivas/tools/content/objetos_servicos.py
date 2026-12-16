#!/usr/bin/env python3
"""Gera data/objects/servicos.json: móveis e equipamentos dos prédios de serviço (escola, creche,
posto de saúde, UPA, hospital, bombeiros, polícia, hotel, supermercado, atacarejo e parque).

Mesmo formato e mesmas peças de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z,
altura]). As tags novas que o jogo usa para dar função aos prédios:
  atendimento_saude  balcão de recepção de UPA, posto ou hospital (pedir atendimento)
  recepcao_hotel     balcão de hotel ou pousada (alugar quarto)
  atendimento_policia balcão de delegacia ou base (se entregar, registrar ocorrência)
  autoatendimento    caixa que cobra sem funcionário
Rodar: python3 tools/content/objetos_servicos.py   (reescreve data/objects/servicos.json)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402  (peças de montar: box, rbox, cyl, cabinet...)

box, rbox, cyl, sph, glass, emit, tube, ref = oi.box, oi.rbox, oi.cyl, oi.sph, oi.glass, oi.emit, oi.tube, oi.ref
cabinet, chair_parts, books_row, jars_row, packs_row, frame_pic, handle_bar = oi.cabinet, oi.chair_parts, oi.books_row, oi.jars_row, oi.packs_row, oi.frame_pic, oi.handle_bar
slot, LEVE, MEDIO, FIXO, r3 = oi.slot, oi.LEVE, oi.MEDIO, oi.FIXO, oi.r3

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "objects", "servicos.json")

OBJ = []


def add(id, nome, tam, parts, fisica=None, tags=None, atividades=None, slots=None, cores=None, valor=50, **kw):
    d = {"id": id, "nome": nome, "fisica": fisica or {"tipo": "fixo", "massa": 30}, "tam": r3(tam),
         "tags": tags or [], "atividades": atividades or [], "slots": slots or [], "partes": parts, "valor": valor}
    if cores:
        d["cores"] = cores
    for k, v in kw.items():
        if v is not None:
            d[k] = v
    OBJ.append(d)
    return d


def legs4(w, d, h, m="metal_escuro", r=0.018, inset=0.04):
    return [cyl((sx * (w * 0.5 - inset), 0, sz * (d * 0.5 - inset)), r, h, m, None, 8) for sx in (-1, 1) for sz in (-1, 1)]


def wheels4(w, d, m="plastico_preto"):
    return [cyl((sx * (w * 0.5 - 0.06), 0.04, sz * (d * 0.5 - 0.08)), 0.04, 0.03, m, None, 10, None, (0, 0, 90)) for sx in (-1, 1) for sz in (-1, 1)]


def stool(x, z, h=0.62, m="plastico_preto"):
    return [cyl((x, 0, z), 0.16, 0.02, "metal_escuro", None, 12), cyl((x, 0.02, z), 0.02, h - 0.04, "inox", None, 8), cyl((x, h - 0.03, z), 0.17, 0.05, m, None, 14)]


def bench(x0, x1, z, h=0.45, m="madeira_movel", depth=0.32):
    w = x1 - x0
    return [rbox(((x0 + x1) * 0.5, h, z), (w, 0.04, depth), m, 0.01)] + [box((x, h * 0.5, z), (0.05, h, depth - 0.04), "metal_escuro") for x in (x0 + 0.1, x1 - 0.1)]


def sheet(t, s, col="#f4f4ee", rot=None):
    return box(t, s, "tinta_branca", col, rot)


# =================================================================== ESCOLA E CRECHE

add("carteira_universitaria", "Cadeira universitária", (0.62, 0.7, 0.85),
    [rbox((0, 0.44, 0.08), (0.44, 0.035, 0.42), "plastico_azul", 0.015, "$assento"), rbox((0, 0.72, 0.29), (0.42, 0.34, 0.03), "plastico_azul", 0.015, "$assento", (-8, 0, 0)),
     rbox((0.17, 0.7, -0.12), (0.3, 0.02, 0.42), "madeira_clara", 0.008, None, (0, -6, 0)), tube([(0.25, 0.44, 0.1), (0.25, 0.68, -0.05)], [0.012], "metal_escuro")] +
    [cyl((sx * 0.19, 0, sz * 0.18 + 0.08), 0.012, 0.44, "metal_escuro", None, 6) for sx in (-1, 1) for sz in (-1, 1)] +
    [box((0, 0.2, 0.08), (0.36, 0.02, 0.3), "metal_escuro")],
    FIXO(9), ["carteira", "assento", "escola"], ["estudar"], [slot((0, 0, 0.12), (0, 0, 0.6), 180, "sentado_mesa", 0.45)],
    {"$assento": ["#2f5fa8", "#3a3a3a", "#8a2c2c", "#2f6f4f"]}, 220, monta="chao")

add("mesa_dupla_escolar", "Mesa dupla de colégio", (1.2, 0.95, 0.8),
    [rbox((0, 0.74, -0.12), (1.2, 0.03, 0.5), "$tampo", 0.008), box((0, 0.6, -0.35), (1.16, 0.25, 0.02), "metal_escuro")] + legs4(1.16, 0.46, 0.73, "metal_escuro", 0.014) +
    chair_parts(-0.3, 0.3, 180, "plastico_preto", "metal_escuro", 0.45, "plastico") + chair_parts(0.3, 0.3, 180, "plastico_preto", "metal_escuro", 0.45, "plastico") +
    [sheet((-0.3, 0.757, -0.1), (0.21, 0.004, 0.29), "#f6f6f0", (0, 8, 0)), box((0.32, 0.765, -0.15), (0.17, 0.02, 0.24), "livros", "#2f4f8c")],
    FIXO(25), ["carteira", "assento", "escola"], ["estudar"],
    [slot((-0.3, 0, 0.3), (-0.3, 0, 0.75), 180, "sentado_mesa", 0.45), slot((0.3, 0, 0.3), (0.3, 0, 0.75), 180, "sentado_mesa", 0.45)],
    {"$tampo": ["madeira_clara", "plastico_branco", "mdf_cinza"]}, 900, monta="chao")

add("mesinha_infantil", "Mesinha redonda da creche", (1.3, 1.3, 0.55),
    [cyl((0, 0.48, 0), 0.45, 0.03, "plastico_amarelo", None, 20, "$tampo"), cyl((0, 0, 0), 0.05, 0.48, "plastico_branco", None, 10)] +
    [p for k in range(4) for p in (
        rbox((math.cos(k * math.pi / 2) * 0.56, 0.28, math.sin(k * math.pi / 2) * 0.56), (0.28, 0.03, 0.28), "plastico_vermelho", 0.02, ["#d84a3a", "#3a8fd8", "#3ab05a", "#e8b03a"][k]),
        rbox((math.cos(k * math.pi / 2) * 0.7, 0.42, math.sin(k * math.pi / 2) * 0.7), (0.26 if k % 2 == 0 else 0.03, 0.26, 0.03 if k % 2 == 0 else 0.26), "plastico_vermelho", 0.02, ["#d84a3a", "#3a8fd8", "#3ab05a", "#e8b03a"][k]))] +
    [cyl((math.cos(k * math.pi / 2) * 0.56, 0, math.sin(k * math.pi / 2) * 0.56), 0.012, 0.27, "plastico_branco", None, 6) for k in range(4)] +
    [box((0.1, 0.515, 0.05), (0.2, 0.004, 0.28), "tinta_branca", "#f6f6f0", (0, 20, 0)), cyl((-0.15, 0.51, -0.1), 0.02, 0.1, "plastico_vermelho", None, 6, "#3a8fd8", (0, 0, 80))],
    FIXO(12), ["carteira", "creche"], ["brincar"],
    [slot((0, 0, 0.56), (0, 0, 0.9), 180, "sentado_mesa", 0.3), slot((0, 0, -0.56), (0, 0, -0.9), 0, "sentado_mesa", 0.3)],
    {"$tampo": ["plastico_amarelo", "plastico_verde", "plastico_azul", "plastico_vermelho"]}, 450, monta="chao")

add("lousa_branca", "Quadro branco", (2.6, 0.06, 1.25),
    [rbox((0, 1.5, 0.02), (2.6, 1.15, 0.03), "aluminio", 0.01), box((0, 1.5, 0.037), (2.52, 1.07, 0.004), "plastico_branco", "#f8f8f6"),
     box((0, 0.92, 0.06), (2.4, 0.025, 0.07), "aluminio"), box((-0.4, 0.94, 0.06), (0.12, 0.02, 0.05), "plastico_preto"),
     box((0.6, 1.7, 0.04), (0.8, 0.01, 0.002), "tinta_branca", "#2f4f9c"), box((-0.5, 1.45, 0.04), (0.9, 0.01, 0.002), "tinta_branca", "#c83a2a")],
    FIXO(15), ["lousa", "escola"], [], [], None, 600, monta="parede", bloqueia=False)

add("armario_escolar", "Armário de escaninhos", (1.2, 0.45, 1.8),
    [rbox((0, 0.9, 0), (1.2, 1.8, 0.45), "metal_escuro", 0.008, "$cor")] +
    [p for i in range(3) for j in range(4) for p in (
        box((-0.4 + i * 0.4, 0.25 + j * 0.42, 0.226), (0.37, 0.39, 0.008), "metal_escuro", "$cor"),
        box((-0.4 + i * 0.4 + 0.13, 0.25 + j * 0.42, 0.233), (0.03, 0.08, 0.01), "metal_escuro", "#2a2a2a"),
        box((-0.4 + i * 0.4, 0.38 + j * 0.42, 0.232), (0.22, 0.04, 0.004), "metal_escuro", "#1c1c1c"))],
    FIXO(70), ["armario", "escola"], [], [], {"$cor": ["#2f6fa8", "#7a8a96", "#a83a2a", "#3a7a4a"]}, 1400, monta="chao", recipiente="armario")

add("estante_biblioteca", "Estante de biblioteca", (2.0, 0.6, 2.1),
    [box((sx * 0.98, 1.05, 0), (0.04, 2.1, 0.6), "madeira_clara") for sx in (-1, 1)] + [box((0, 1.05, 0), (1.96, 2.1, 0.02), "madeira_clara")] +
    [p for i in range(6) for p in ([box((0, 0.06 + i * 0.38, 0), (1.96, 0.025, 0.6), "madeira_clara")] +
                                   books_row(-0.95, 0.95, 0.075 + i * 0.38, 0.15, 0.22, 11 + i * 7) + books_row(-0.95, 0.95, 0.075 + i * 0.38, -0.15, 0.22, 31 + i * 5)) if i < 5] +
    [box((0, 2.1, 0), (2.0, 0.03, 0.6), "madeira_clara")],
    FIXO(90), ["estante", "livros"], ["ler"], [slot((0, 0, 0.65), (0, 0, 0.7), 180, "em_pe_usando")], None, 1600, monta="chao")

add("mesa_biblioteca", "Mesa de estudo", (1.6, 1.8, 0.8),
    [rbox((0, 0.74, 0), (1.6, 0.04, 0.9), "madeira_clara", 0.01)] + legs4(1.56, 0.86, 0.72, "madeira_clara", 0.025) +
    chair_parts(-0.4, 0.68, 180) + chair_parts(0.4, 0.68, 180) + chair_parts(-0.4, -0.68, 0) + chair_parts(0.4, -0.68, 0) +
    [box((-0.35, 0.77, 0.12), (0.22, 0.03, 0.3), "livros", "#8c2f2f", (0, 12, 0)), box((0.4, 0.77, -0.15), (0.3, 0.02, 0.22), "tinta_branca", "#f4f4ee", (0, -10, 0))],
    FIXO(45), ["mesa_trabalho", "escola"], ["estudar", "ler"],
    [slot((x, 0, s * 0.62), (x, 0, s * 1.05), 180 if s > 0 else 0, "sentado_mesa", 0.47) for x in (-0.4, 0.4) for s in (1, -1)],
    None, 1300, monta="chao", superficie=[0.76, 1.5, 0.8])

add("mesa_refeitorio", "Mesa de refeitório com bancos", (2.4, 1.6, 0.78),
    [rbox((0, 0.74, 0), (2.4, 0.035, 0.75), "$tampo", 0.01), box((-1.0, 0.37, 0), (0.06, 0.74, 0.6), "metal_escuro"), box((1.0, 0.37, 0), (0.06, 0.74, 0.6), "metal_escuro")] +
    bench(-1.2, 1.2, 0.62) + bench(-1.2, 1.2, -0.62) +
    [box((-0.6, 0.765, 0.15), (0.32, 0.02, 0.24), "plastico_branco", "#e8e2d6"), box((0.5, 0.765, -0.18), (0.32, 0.02, 0.24), "plastico_branco", "#e8e2d6")],
    FIXO(70), ["mesa_refeicao", "mesa_cafe"], ["comer_fora", "lanchar"],
    [slot((x, 0, s * 0.6), (x, 0, s * 1.0), 180 if s > 0 else 0, "sentado_mesa", 0.45) for x in (-0.7, 0.0, 0.7) for s in (1, -1)],
    {"$tampo": ["granito_cinza", "plastico_branco", "madeira_clara", "inox"]}, 1200, monta="chao")

add("balcao_merenda", "Balcão de servir (passa-pratos)", (2.4, 0.7, 1.2),
    cabinet(2.4, 0.7, 0.9, "inox", "inox", ndoors=3, y0=0.08, top="inox") +
    [glass((0, 1.15, 0.2), (2.3, 0.45, 0.01), "#e8f2f6", 0.2, (-25, 0, 0))] +
    [p for k in range(4) for p in (box((-0.85 + k * 0.57, 0.92, -0.05), (0.5, 0.06, 0.32), "inox"), box((-0.85 + k * 0.57, 0.955, -0.05), (0.44, 0.01, 0.26), "comida", ["#e8d8a8", "#7a3a1a", "#c8a040", "#5a8a3a"][k]))],
    FIXO(110), ["balcao", "cozinha_industrial"], ["trabalhar_balcao"],
    [slot((0, 0, -0.65), (0, 0, -0.7), 0, "em_pe_usando", None, "funcionario"), slot((0, 0, 0.65), (0, 0, 0.75), 180, "em_pe_usando", None, "cliente")],
    None, 5200, monta="chao")

add("fogao_industrial", "Fogão industrial de seis bocas", (1.5, 0.8, 0.95),
    [rbox((0, 0.42, 0), (1.5, 0.8, 0.8), "inox", 0.01), box((0, 0.84, 0), (1.46, 0.04, 0.76), "metal_escuro")] +
    [p for i in range(3) for j in range(2) for p in (cyl((-0.5 + i * 0.5, 0.86, -0.18 + j * 0.36), 0.12, 0.02, "metal_escuro", None, 12), cyl((-0.5 + i * 0.5, 0.88, -0.18 + j * 0.36), 0.04, 0.01, "metal_escuro", None, 8, "#3a3a3a"))] +
    [cyl((-0.5, 0.88, -0.18), 0.2, 0.3, "inox", None, 16), cyl((0.0, 0.88, 0.18), 0.16, 0.18, "inox", None, 14)] +
    [cyl((-0.6 + k * 0.24, 0.65, 0.41), 0.025, 0.03, "plastico_preto", None, 8, None, (90, 0, 0)) for k in range(6)],
    FIXO(120), ["fogao", "cozinha_industrial"], ["cozinhar", "trabalhar_forno"], [slot((0, 0, 0.65), (0, 0, 0.7), 180, "cozinhar", None, "funcionario")],
    None, 3800, monta="chao")

add("bancada_laboratorio", "Bancada de laboratório", (2.4, 0.75, 1.0),
    cabinet(2.4, 0.75, 0.9, "madeira_branca", "madeira_branca", ndoors=4, y0=0.08, top="granito_preto") +
    [box((0.8, 0.93, -0.1), (0.4, 0.02, 0.35), "inox"), tube([(0.8, 0.93, -0.3), (0.8, 1.2, -0.3), (0.8, 1.2, -0.15)], [0.012], "inox"),
     cyl((-0.7, 0.93, 0.0), 0.04, 0.16, "glass" if False else "loucas", None, 10, "#cfe8ef"), cyl((-0.55, 0.93, 0.05), 0.03, 0.22, "loucas", None, 10, "#e8f0f2"),
     cyl((-0.4, 0.93, -0.05), 0.05, 0.12, "loucas", None, 10, "#d8f0d8"), rbox((0.1, 1.0, -0.1), (0.18, 0.14, 0.24), "plastico_preto", 0.02),
     cyl((0.1, 1.07, 0.02), 0.02, 0.2, "metal_escuro", None, 8, None, (60, 0, 0))] +
    stool(-0.6, 0.62, 0.68) + stool(0.3, 0.62, 0.68),
    FIXO(150), ["mesa_trabalho", "laboratorio", "escola"], ["estudar"],
    [slot((-0.6, 0, 0.62), (-0.6, 0, 0.95), 180, "sentado_alto", 0.68), slot((0.3, 0, 0.62), (0.3, 0, 0.95), 180, "sentado_alto", 0.68)],
    None, 4800, monta="chao")

add("bancada_informatica", "Bancada de informática", (2.4, 1.3, 1.2),
    [rbox((0, 0.74, -0.15), (2.4, 0.03, 0.7), "plastico_branco", 0.008, "#e2e2de")] + [box((sx * 1.15, 0.37, -0.15), (0.05, 0.74, 0.66), "plastico_branco", "#d8d8d4") for sx in (-1, 0, 1)] +
    [p for x in (-0.6, 0.6) for p in ([ref("computador_mesa", (x, 0.755, -0.3))] + chair_parts(x, 0.4, 180, "tecido_grafite", "plastico_preto"))],
    FIXO(60), ["mesa_trabalho", "computador", "escola"], ["usar_computador", "estudar"],
    [slot((x, 0, 0.38), (x, 0, 0.85), 180, "sentado_mesa", 0.47) for x in (-0.6, 0.6)], None, 6400, monta="chao")

add("trocador_bebe", "Trocador de fraldas", (1.2, 0.65, 1.0),
    cabinet(1.2, 0.65, 0.88, "madeira_branca", "madeira_branca", ndoors=2, drawers=1, y0=0.08) +
    [rbox((0, 0.94, 0), (1.15, 0.1, 0.6), "couro_preto", 0.04, "#8ac0e0"), rbox((-0.55, 1.02, 0), (0.05, 0.1, 0.6), "couro_preto", 0.02, "#8ac0e0"),
     cyl((0.45, 0.99, -0.2), 0.05, 0.12, "plastico_branco", None, 10), box((0.3, 1.0, -0.2), (0.15, 0.08, 0.1), "plastico_branco", "#f2c8d8")],
    FIXO(35), ["creche"], [], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando", None, "funcionario")], None, 900, monta="chao")

add("tatame_infantil", "Tatame colorido", (2.0, 2.0, 0.04),
    [box((-0.75 + 0.5 * (k % 4), 0.015, -0.75 + 0.5 * (k // 4)), (0.49, 0.03, 0.49), "piso_borracha", ["#e84a3a", "#3a8fd8", "#3ab05a", "#f2c12e"][(k + k // 4) % 4]) for k in range(16)],
    FIXO(6), ["creche", "brinquedo"], ["brincar"], [slot((0, 0, 0), (0, 0, 1.1), 0, "sentado", 0.05)], None, 300, monta="chao", bloqueia=False)

add("mural_avisos", "Mural de cortiça", (1.2, 0.04, 0.8),
    [rbox((0, 1.55, 0.015), (1.2, 0.8, 0.025), "madeira_escura", 0.005), box((0, 1.55, 0.029), (1.12, 0.72, 0.004), "madeira_clara", "#b98a5a")] +
    [sheet((-0.4 + 0.27 * (k % 4), 1.72 - 0.3 * (k // 4), 0.033), (0.2, 0.26, 0.003), ["#f6f6f0", "#f2e27a", "#9ad0f2", "#f6f6f0", "#f2b8c8", "#f6f6f0", "#c8f2a8", "#f6f6f0"][k], (0, 0, (k * 13) % 9 - 4)) for k in range(7)],
    FIXO(3), ["decoracao", "papelada"], [], [], None, 120, monta="parede", bloqueia=False,
    descricao="Mural com o calendário de provas, um bilhete sobre a reunião de pais e o cardápio da merenda.")

add("mapa_brasil", "Mapa do Brasil", (1.3, 0.03, 1.0),
    [rbox((0, 1.75, 0.012), (1.3, 1.0, 0.02), "madeira_escura", 0.004), box((0, 1.75, 0.024), (1.22, 0.92, 0.003), "tinta_branca", "#cfe3ee"),
     box((0.05, 1.72, 0.027), (0.55, 0.62, 0.002), "tinta_branca", "#8ac07a", (0, 0, 8)), box((-0.12, 1.88, 0.028), (0.25, 0.22, 0.002), "tinta_branca", "#d8c87a", (0, 0, -12))],
    FIXO(2), ["decoracao", "escola"], [], [], None, 90, monta="parede", bloqueia=False)

add("globo_terrestre", "Globo terrestre", (0.3, 0.3, 0.45),
    [cyl((0, 0, 0), 0.09, 0.02, "madeira_escura", None, 12), cyl((0, 0.02, 0), 0.012, 0.12, "metal_amarelo", None, 6),
     sph((0, 0.28, 0), (0.14, 0.14, 0.14), "plastico_azul", "#3a7ab8"), sph((0.03, 0.31, 0.06), (0.09, 0.07, 0.08), "plastico_verde", "#6aa64a"),
     tube([(0, 0.12, 0), (-0.12, 0.2, 0), (-0.12, 0.38, 0), (0, 0.44, 0)], [0.006], "metal_amarelo")],
    LEVE(1.2), ["decoracao", "escola"], [], [], None, 180, monta="sobre")

add("esqueleto_anatomico", "Esqueleto de anatomia", (0.5, 0.5, 1.75),
    [cyl((0, 0, 0), 0.2, 0.03, "metal_escuro", None, 12), cyl((0, 0.03, 0), 0.015, 1.65, "metal_escuro", None, 6),
     sph((0, 1.58, 0.02), (0.09, 0.11, 0.1), "loucas", "#efe8d8"), box((0, 1.25, 0.02), (0.26, 0.32, 0.14), "loucas", "#efe8d8"),
     box((0, 0.95, 0.02), (0.06, 0.32, 0.06), "loucas", "#efe8d8"), box((0, 0.84, 0.02), (0.3, 0.12, 0.12), "loucas", "#efe8d8")] +
    [box((sx * 0.1, 0.45, 0.02), (0.05, 0.75, 0.05), "loucas", "#efe8d8") for sx in (-1, 1)] +
    [box((sx * 0.2, 1.15, 0.02), (0.04, 0.55, 0.04), "loucas", "#efe8d8", (0, 0, sx * 8)) for sx in (-1, 1)],
    MEDIO(6), ["laboratorio", "escola"], [], [], None, 900, monta="chao")

add("cadeira_auditorio", "Fileira de poltronas de auditório", (2.2, 0.75, 1.0),
    [box((0, 0.2, -0.05), (2.2, 0.04, 0.5), "metal_escuro")] +
    [p for x in (-0.75, 0.0, 0.75) for p in (rbox((x, 0.45, 0.06), (0.62, 0.1, 0.48), "$estofado", 0.04), rbox((x, 0.82, -0.2), (0.6, 0.6, 0.08), "$estofado", 0.05, None, (-10, 0, 0)))] +
    [box((x, 0.32, 0.0), (0.06, 0.64, 0.55), "metal_escuro") for x in (-1.08, -0.38, 0.38, 1.08)],
    FIXO(70), ["assento", "auditorio"], ["descansar"], [slot((x, 0, 0.06), (x, 0, 0.55), 0, "sentado", 0.48) for x in (-0.75, 0.0, 0.75)],
    {"$estofado": ["tecido_vinho", "tecido_azul", "tecido_grafite"]}, 2400, monta="chao")

# =================================================================== SAÚDE

def leito(id, nome, uti=False, valor=6000):
    w, l = 0.95, 2.05
    parts = [box((0, 0.3, 0), (w - 0.1, 0.08, l - 0.1), "metal_escuro", "#c8ccd0"), rbox((0, 0.42, 0.05), (w - 0.14, 0.16, l - 0.2), "colchao", 0.05, "#e8eef2"),
             rbox((0, 0.51, 0.2), (w - 0.12, 0.03, l - 0.6), "lencol_branco", 0.02), rbox((0, 0.53, 0.6), (w - 0.1, 0.06, 0.7), "tecido_azul", 0.03, "#8fb4d0"),
             rbox((0, 0.62, -0.68), (0.5, 0.12, 0.34), "lencol_branco", 0.05, None, (-25, 0, 0)), rbox((0, 0.55, -0.55), (w - 0.16, 0.05, 0.6), "colchao", 0.03, "#e8eef2", (-30, 0, 0)),
             rbox((0, 0.65, -l * 0.5 + 0.02), (w, 0.7, 0.05), "plastico_branco", 0.02, "#e0e4e8"), rbox((0, 0.55, l * 0.5 - 0.02), (w, 0.45, 0.05), "plastico_branco", 0.02, "#e0e4e8")]
    parts += [tube([(sx * (w * 0.5 - 0.02), 0.55, -0.3), (sx * (w * 0.5 - 0.02), 0.75, -0.3), (sx * (w * 0.5 - 0.02), 0.75, 0.4), (sx * (w * 0.5 - 0.02), 0.55, 0.4)], [0.012], "inox") for sx in (-1, 1)]
    parts += [cyl((sx * (w * 0.5 - 0.1), 0.05, sz * (l * 0.5 - 0.12)), 0.05, 0.035, "plastico_preto", None, 10, None, (0, 0, 90)) for sx in (-1, 1) for sz in (-1, 1)]
    parts += [box((sx * (w * 0.5 - 0.1), 0.17, sz * (l * 0.5 - 0.12)), (0.04, 0.25, 0.04), "inox") for sx in (-1, 1) for sz in (-1, 1)]
    # suporte de soro preso na cabeceira
    parts += [cyl((w * 0.5 - 0.05, 0.3, -l * 0.5 + 0.08), 0.012, 1.7, "inox", None, 6), tube([(w * 0.5 - 0.15, 1.98, -l * 0.5 + 0.08), (w * 0.5 + 0.05, 1.98, -l * 0.5 + 0.08)], [0.008], "inox"),
              rbox((w * 0.5 - 0.12, 1.82, -l * 0.5 + 0.08), (0.1, 0.16, 0.04), "plastico_branco", 0.02, "#f2f6f8"), tube([(w * 0.5 - 0.12, 1.74, -l * 0.5 + 0.08), (w * 0.5 - 0.2, 1.0, -0.6), (0.1, 0.6, -0.3)], [0.003], "plastico_branco")]
    if uti:
        parts += [rbox((-w * 0.5 - 0.25, 1.2, -l * 0.5 + 0.2), (0.32, 0.26, 0.1), "plastico_preto", 0.02), emit((-w * 0.5 - 0.25, 1.22, -l * 0.5 + 0.255), (0.26, 0.18, 0.004), "#3aff8a", 1.4),
                  cyl((-w * 0.5 - 0.25, 0, -l * 0.5 + 0.2), 0.02, 1.08, "inox", None, 6), rbox((-w * 0.5 - 0.3, 0.75, -l * 0.5 + 0.45), (0.38, 0.5, 0.35), "plastico_branco", 0.03, "#d8dde2"),
                  emit((-w * 0.5 - 0.3, 0.9, -l * 0.5 + 0.63), (0.2, 0.1, 0.004), "#6ab8ff", 1.0), tube([(-w * 0.5 - 0.2, 0.9, -l * 0.5 + 0.5), (-0.1, 0.7, -0.75)], [0.012], "plastico_branco")]
    return add(id, nome, (w + (0.6 if uti else 0.15), l, 2.0), parts, FIXO(90), ["cama", "leito", "saude"], ["descansar", "cochilar", "internado"],
               [slot((0, 0, 0.05), (w * 0.5 + 0.45, 0, 0.3), 0, "deitado", 0.62, "cliente"), slot((-w * 0.5 - 0.45, 0, 0.1), (-w * 0.5 - 0.5, 0, 0.3), 90, "em_pe_usando", None, "funcionario")],
               None, valor, monta="chao", descricao="Leito com grade, cabeceira regulável e prontuário pendurado no pé da cama.")


leito("leito_hospitalar", "Leito hospitalar")
leito("leito_uti", "Leito de UTI com monitor e respirador", True, 48000)

add("maca_transporte", "Maca de transporte", (0.7, 2.0, 0.95),
    [rbox((0, 0.78, 0), (0.62, 0.08, 1.9), "colchao", 0.03, "#2f5f8a"), box((0, 0.83, 0.1), (0.58, 0.004, 1.5), "lencol_branco"),
     box((0, 0.68, 0), (0.6, 0.04, 1.85), "inox"), tube([(-0.32, 0.8, -0.7), (-0.32, 0.95, -0.7), (-0.32, 0.95, 0.7), (-0.32, 0.8, 0.7)], [0.012], "inox"),
     box((0, 0.36, -0.75), (0.06, 0.64, 0.06), "inox"), box((0, 0.36, 0.75), (0.06, 0.64, 0.06), "inox")] + wheels4(0.56, 1.8),
    MEDIO(35), ["saude", "maca"], ["descansar"], [slot((0, 0, 0), (0.6, 0, 0), 0, "deitado", 0.83, "cliente")], None, 3200, monta="chao")

add("suporte_soro", "Suporte de soro", (0.45, 0.45, 2.0),
    [cyl((0, 0.05, 0), 0.22, 0.02, "inox", None, 5), cyl((0, 0.06, 0), 0.012, 1.9, "inox", None, 6), tube([(-0.15, 1.96, 0), (0.15, 1.96, 0)], [0.008], "inox"),
     rbox((-0.12, 1.8, 0), (0.1, 0.18, 0.04), "plastico_branco", 0.02, "#f2f6f8"), tube([(-0.12, 1.7, 0), (-0.1, 1.2, 0.05), (0.05, 0.9, 0.15)], [0.003], "plastico_branco")] +
    [cyl((math.cos(k * 1.256) * 0.2, 0.02, math.sin(k * 1.256) * 0.2), 0.025, 0.025, "plastico_preto", None, 8, None, (0, 0, 90)) for k in range(5)],
    MEDIO(5, True), ["saude"], [], [], None, 380, monta="chao", bloqueia=False)

add("monitor_sinais", "Monitor de sinais vitais", (0.5, 0.5, 1.4),
    [cyl((0, 0.05, 0), 0.24, 0.03, "plastico_branco", None, 5, "#d8dde2"), cyl((0, 0.08, 0), 0.02, 1.0, "inox", None, 8),
     rbox((0, 1.2, 0.02), (0.36, 0.3, 0.14), "plastico_branco", 0.02, "#e8ecef"), box((0, 1.21, 0.092), (0.3, 0.22, 0.004), "tela_desligada"),
     emit((0, 1.24, 0.096), (0.26, 0.012, 0.002), "#3aff6a", 2.0), emit((0, 1.19, 0.096), (0.26, 0.012, 0.002), "#ffd23a", 1.6), emit((0, 1.15, 0.096), (0.26, 0.012, 0.002), "#3ad8ff", 1.6)],
    MEDIO(14), ["saude", "eletronico"], [], [], None, 18000, monta="chao")

add("carrinho_emergencia", "Carrinho de parada", (0.75, 0.55, 1.15),
    cabinet(0.75, 0.55, 1.0, "plastico_vermelho", "plastico_vermelho", ndoors=0, drawers=5, y0=0.12) + wheels4(0.7, 0.5) +
    [rbox((0, 1.08, 0), (0.6, 0.12, 0.35), "plastico_branco", 0.02, "#e8e8e2"), rbox((0.2, 1.2, -0.05), (0.24, 0.2, 0.1), "plastico_preto", 0.02),
     emit((0.2, 1.22, 0.003), (0.16, 0.1, 0.004), "#3aff6a", 1.0), cyl((-0.22, 1.08, -0.15), 0.05, 0.4, "metal_verde", None, 10)],
    MEDIO(45), ["saude"], [], [], None, 9000, monta="chao", recipiente="remedios")

add("mesa_cirurgica", "Mesa cirúrgica", (0.65, 2.0, 1.0),
    [box((0, 0.05, 0), (0.6, 0.1, 0.8), "inox"), cyl((0, 0.1, 0), 0.14, 0.65, "inox", None, 14), rbox((0, 0.82, 0), (0.55, 0.12, 1.95), "couro_preto", 0.03, "#2a3a4a"),
     box((0, 0.89, 0.2), (0.6, 0.004, 1.3), "tecido_verde", "#3a8a7a"), rbox((0, 0.92, -0.85), (0.28, 0.06, 0.2), "couro_preto", 0.03, "#2a3a4a")] +
    [box((sx * 0.45, 0.85, -0.35), (0.6, 0.04, 0.15), "couro_preto", "#2a3a4a", (0, sx * 30, 0)) for sx in (-1, 1)],
    FIXO(200), ["saude", "cirurgia"], [], [slot((0, 0, 0), (0.7, 0, 0), 0, "deitado", 0.9, "cliente"), slot((-0.6, 0, 0.2), (-0.7, 0, 0.3), 90, "em_pe_usando", None, "funcionario")],
    None, 85000, monta="chao")

add("foco_cirurgico", "Foco cirúrgico", (1.2, 1.2, 0.9),
    [cyl((0, 2.75, 0), 0.08, 0.1, "plastico_branco", None, 12), tube([(0, 2.75, 0), (0, 2.45, 0), (0.35, 2.3, 0.2)], [0.03], "plastico_branco"),
     cyl((0.35, 2.12, 0.2), 0.32, 0.12, "plastico_branco", 0.26, 20, "#eef0f2"), emit((0.35, 2.06, 0.2), (0.4, 0.01, 0.4), "#ffffff", 3.0),
     tube([(0, 2.6, 0), (-0.3, 2.4, -0.25)], [0.025], "plastico_branco"), cyl((-0.3, 2.28, -0.25), 0.24, 0.1, "plastico_branco", 0.2, 18, "#eef0f2"),
     emit((-0.3, 2.22, -0.25), (0.3, 0.01, 0.3), "#ffffff", 2.4)],
    FIXO(40), ["luz", "saude"], [], [], None, 32000, monta="teto", bloqueia=False, luz={"t": [0.2, 2.0, 0.1], "cor": "#ffffff", "energia": 1.6, "alcance": 3.5})

add("aparelho_anestesia", "Aparelho de anestesia", (0.8, 0.7, 1.5),
    [rbox((0, 0.55, 0), (0.7, 0.9, 0.6), "plastico_branco", 0.03, "#dfe4e8"), box((0, 1.02, 0.0), (0.72, 0.04, 0.62), "inox"),
     rbox((0, 1.28, -0.15), (0.45, 0.32, 0.12), "plastico_preto", 0.02), emit((0, 1.3, -0.088), (0.38, 0.25, 0.004), "#6ab8ff", 1.0),
     cyl((-0.25, 1.04, 0.15), 0.05, 0.25, "metal_verde", None, 10), cyl((-0.12, 1.04, 0.15), 0.05, 0.25, "plastico_branco", None, 10),
     tube([(0.3, 0.9, 0.3), (0.45, 1.0, 0.5), (0.5, 0.9, 0.7)], [0.02], "plastico_azul")] + wheels4(0.66, 0.56),
    FIXO(120), ["saude", "cirurgia"], [], [], None, 60000, monta="chao")

add("aparelho_raio_x", "Aparelho de raio X", (2.2, 1.6, 2.2),
    [rbox((0, 0.4, 0), (2.0, 0.12, 0.75), "plastico_branco", 0.03, "#e8ecef"), box((0, 0.2, 0), (0.5, 0.4, 0.5), "plastico_branco", "#d0d6da"),
     box((0, 0.47, 0), (1.9, 0.02, 0.6), "couro_preto", "#3a4a5a"), box((-0.6, 1.4, -0.6), (0.12, 2.8, 0.12), "plastico_branco", "#d8dde2"),
     rbox((-0.2, 1.65, -0.1), (0.4, 0.3, 0.35), "plastico_branco", 0.04, "#e8ecef"), box((-0.6, 2.2, -0.35), (0.12, 0.12, 0.5), "plastico_branco", "#d8dde2"),
     rbox((0.95, 1.3, -0.7), (0.5, 1.6, 0.12), "plastico_branco", 0.03, "#e0e4e8")],
    FIXO(400), ["saude", "eletronico"], [], [slot((0, 0, 0), (0, 0, 0.8), 0, "deitado", 0.5, "cliente")], None, 220000, monta="chao")

add("cadeira_odontologica", "Cadeira de dentista", (1.0, 2.0, 1.6),
    [rbox((0, 0.15, 0.1), (0.5, 0.3, 0.6), "plastico_branco", 0.04, "#e8ecef"), rbox((0, 0.5, 0.25), (0.55, 0.12, 0.7), "couro_preto", 0.05, "$estofado"),
     rbox((0, 0.7, -0.25), (0.5, 0.12, 0.55), "couro_preto", 0.05, "$estofado", (-35, 0, 0)), rbox((0, 0.92, -0.5), (0.25, 0.1, 0.2), "couro_preto", 0.04, "$estofado"),
     rbox((0, 0.4, 0.75), (0.35, 0.08, 0.4), "couro_preto", 0.04, "$estofado", (15, 0, 0)),
     cyl((0.5, 0, -0.3), 0.05, 1.3, "plastico_branco", None, 10), tube([(0.5, 1.3, -0.3), (0.3, 1.55, 0.1)], [0.025], "plastico_branco"),
     cyl((0.3, 1.5, 0.1), 0.16, 0.08, "plastico_branco", None, 14), emit((0.3, 1.46, 0.1), (0.15, 0.01, 0.15), "#fffbe8", 2.0),
     cyl((-0.45, 0.6, 0.0), 0.14, 0.18, "loucas", 0.1, 14), box((0.45, 0.85, 0.35), (0.4, 0.03, 0.3), "plastico_branco", "#e8ecef")],
    FIXO(150), ["saude", "assento"], ["descansar"], [slot((0, 0, 0.15), (0.7, 0, 0.3), 0, "reclinado", 0.55, "cliente"), slot((-0.6, 0, -0.2), (-0.7, 0, -0.1), 90, "sentado", 0.5, "funcionario")],
    {"$estofado": ["#3a8aa8", "#4a6aa8", "#6a8a5a"]}, 26000, monta="chao")

add("balcao_recepcao_hospital", "Balcão de recepção e triagem", (2.6, 0.8, 1.15),
    [rbox((0, 0.55, 0), (2.6, 1.1, 0.7), "plastico_branco", 0.02, "#e8ecef"), box((0, 1.12, 0.12), (2.65, 0.04, 0.5), "granito_cinza"), box((0, 0.76, -0.1), (2.5, 0.03, 0.55), "granito_cinza"),
     box((0, 0.5, 0.36), (2.5, 0.12, 0.01), "tinta_branca", "#2f8a7a")] +
    [p for x in (-0.7, 0.7) for p in (ref("computador_mesa", (x, 0.775, -0.2)), )] + chair_parts(-0.7, -0.62, 0, "tecido_grafite", "plastico_preto") + chair_parts(0.7, -0.62, 0, "tecido_grafite", "plastico_preto") +
    [sheet((0.0, 1.145, 0.2), (0.21, 0.004, 0.3), "#f4f4ee"), cyl((0.3, 1.14, 0.25), 0.025, 0.1, "plastico_branco", None, 8, "#3a8fc9")],
    FIXO(120), ["balcao", "recepcao", "atendimento_saude", "saude"], ["trabalhar_balcao", "esperar"],
    [slot((-0.7, 0, -0.62), (-0.7, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"), slot((0.7, 0, -0.62), (0.7, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"),
     slot((-0.5, 0, 0.62), (-0.5, 0, 0.8), 180, "em_pe_usando", None, "cliente"), slot((0.5, 0, 0.62), (0.5, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    None, 7500, monta="chao", descricao="Recepção com a fila de senhas, um cartaz de vacinação e um vidro de álcool em gel pela metade.")

add("posto_enfermagem", "Posto de enfermagem", (2.4, 1.6, 1.15),
    [rbox((0, 0.55, 0.45), (2.4, 1.1, 0.5), "plastico_branco", 0.02, "#e8ecef"), box((0, 1.12, 0.5), (2.45, 0.04, 0.45), "granito_cinza"),
     rbox((1.0, 0.55, -0.1), (0.45, 1.1, 0.9), "plastico_branco", 0.02, "#e8ecef"), box((0, 0.76, 0.2), (2.3, 0.03, 0.6), "plastico_branco", "#d8dde2"),
     ref("computador_mesa", (-0.4, 0.775, 0.25)), box((0.3, 0.8, 0.3), (0.32, 0.06, 0.24), "plastico_branco", "#e8c547"),
     box((0.5, 0.83, 0.25), (0.3, 0.12, 0.22), "plastico_branco", "#7ab0e0")] + chair_parts(-0.4, -0.3, 0, "tecido_grafite", "plastico_preto") +
    [box((-0.6 + 0.12 * k, 0.82, 0.05), (0.06, 0.1, 0.25), "plastico_branco", ["#e84a3a", "#3a8fd8", "#e8c547", "#3ab05a"][k % 4]) for k in range(4)],
    FIXO(140), ["balcao", "mesa_trabalho", "saude"], ["trabalhar_mesa", "trabalhar_balcao"],
    [slot((-0.4, 0, -0.3), (-0.4, 0, -0.7), 0, "sentado_mesa", 0.47, "funcionario"), slot((0.4, 0, -0.3), (0.4, 0, -0.7), 0, "em_pe_usando", None, "funcionario")],
    None, 8800, monta="chao", recipiente="papelada")

add("armario_medicamentos", "Armário de medicamentos", (1.2, 0.45, 2.0),
    [rbox((0, 1.0, 0), (1.2, 2.0, 0.45), "plastico_branco", 0.01, "#eef0f2")] +
    [p for i in range(5) for p in ([box((0, 0.2 + i * 0.37, 0.02), (1.14, 0.015, 0.4), "plastico_branco", "#e0e4e8")] + packs_row(-0.55, 0.55, 0.21 + i * 0.37, 0.05, 0.25, 17 + i * 3, 0.06, 0.16))] +
    [glass((sx * 0.3, 1.1, 0.226), (0.58, 1.8, 0.008), "#e6f0f2", 0.2) for sx in (-1, 1)] + [handle_bar(sx * 0.04, 1.1, 0.24, True, 0.2) for sx in (-1, 1)],
    FIXO(70), ["armario", "saude", "remedios"], [], [], None, 2600, monta="chao", recipiente="remedios")

add("geladeira_vacinas", "Câmara de vacinas", (0.7, 0.7, 1.8),
    [rbox((0, 0.9, 0), (0.7, 1.8, 0.7), "plastico_branco", 0.02, "#f2f4f6"), glass((0, 1.0, 0.352), (0.6, 1.4, 0.01), "#dff0f6", 0.25),
     emit((0, 1.68, 0.36), (0.3, 0.06, 0.004), "#3aff6a", 1.2)] +
    [p for i in range(4) for p in [box((0, 0.5 + i * 0.32, 0.0), (0.6, 0.015, 0.6), "inox")] + jars_row(-0.25, 0.25, 0.51 + i * 0.32, 0.05, 50 + i, ["#f2f2f2", "#e8d8a8", "#c8e0f2"])],
    FIXO(90), ["geladeira", "saude"], [], [], None, 15000, monta="chao", descricao="Câmara refrigerada com o controle de temperatura anotado à mão três vezes por dia.")

add("biombo", "Biombo hospitalar", (1.6, 0.4, 1.7),
    [p for k in range(3) for p in (tube([(-0.55 + k * 0.55, 0.15, 0), (-0.55 + k * 0.55, 1.7, 0)], [0.012], "inox"), box((-0.55 + k * 0.55 + 0.27, 1.0, 0), (0.5, 1.3, 0.01), "tecido_verde", "#bfe0d8"))] +
    [tube([(-0.55, 1.7, 0), (0.55, 1.7, 0)], [0.01], "inox")] + [cyl((-0.55 + k * 0.55, 0.0, 0), 0.03, 0.05, "plastico_preto", None, 8) for k in range(3)],
    MEDIO(8, True), ["saude"], [], [], None, 400, monta="chao", bloqueia=False)

add("poltrona_acompanhante", "Poltrona do acompanhante", (0.8, 0.9, 1.05),
    [rbox((0, 0.25, 0.05), (0.72, 0.5, 0.75), "couro_preto", 0.05, "$estofado"), rbox((0, 0.55, 0.1), (0.6, 0.14, 0.6), "couro_preto", 0.06, "$estofado"),
     rbox((0, 0.85, -0.3), (0.62, 0.6, 0.16), "couro_preto", 0.06, "$estofado", (-12, 0, 0))] +
    [rbox((sx * 0.36, 0.65, 0.05), (0.1, 0.16, 0.7), "couro_preto", 0.04, "$estofado") for sx in (-1, 1)],
    FIXO(35), ["assento", "poltrona", "saude"], ["descansar", "cochilar", "esperar"], [slot((0, 0, 0.1), (0, 0, 0.7), 0, "sentado", 0.55)],
    {"$estofado": ["#4a6a8a", "#6a5a4a", "#3a5a5a"]}, 1700, monta="chao")

add("pia_cirurgica", "Lavabo cirúrgico", (1.4, 0.6, 1.4),
    [rbox((0, 0.85, 0), (1.4, 0.35, 0.55), "inox", 0.03), box((0, 0.45, -0.1), (1.3, 0.9, 0.3), "inox"), box((0, 1.0, 0.0), (1.2, 0.02, 0.4), "metal_escuro")] +
    [tube([(x, 1.02, -0.25), (x, 1.32, -0.25), (x, 1.32, -0.1)], [0.012], "inox") for x in (-0.35, 0.35)] +
    [box((0, 1.5, -0.27), (0.25, 0.2, 0.04), "plastico_branco", "#f4f4ee")],
    FIXO(60), ["pia", "saude"], ["lavar_maos"], [slot((0, 0, 0.6), (0, 0, 0.65), 180, "em_pe_usando")], None, 4200, monta="chao")

add("lixeira_hospitalar", "Lixeiras de resíduos", (0.9, 0.45, 0.75),
    [rbox((-0.24, 0.32, 0), (0.4, 0.64, 0.4), "plastico_branco", 0.04, "#f2f2f2"), rbox((0.24, 0.32, 0), (0.4, 0.64, 0.4), "plastico_amarelo", 0.04, "#f2c12e"),
     box((-0.24, 0.66, 0), (0.42, 0.04, 0.42), "plastico_branco", "#e8e8e8"), box((0.24, 0.66, 0), (0.42, 0.04, 0.42), "plastico_amarelo", "#e0b020"),
     box((-0.24, 0.4, 0.205), (0.2, 0.2, 0.004), "tinta_branca", "#c83a2a"), box((0.24, 0.4, 0.205), (0.2, 0.2, 0.004), "tinta_branca", "#2a2a2a")],
    MEDIO(6), ["lixeira", "saude"], [], [], None, 260, monta="chao")

add("painel_senha", "Painel de senhas", (0.9, 0.08, 0.4),
    [rbox((0, 2.2, 0.04), (0.9, 0.4, 0.07), "plastico_preto", 0.02), emit((-0.15, 2.22, 0.077), (0.45, 0.2, 0.004), "#ff3a2a", 1.8), emit((0.3, 2.22, 0.077), (0.2, 0.2, 0.004), "#3aff6a", 1.6)],
    FIXO(4), ["eletronico", "espera"], [], [], None, 1800, monta="parede", bloqueia=False)

add("cartaz_saude", "Cartaz de campanha", (0.6, 0.02, 0.85),
    [box((0, 1.55, 0.008), (0.6, 0.85, 0.004), "tinta_branca", "$cor"), box((0, 1.8, 0.011), (0.5, 0.12, 0.002), "tinta_branca", "#f6f6f0"),
     box((0, 1.4, 0.011), (0.42, 0.36, 0.002), "tinta_branca", "#f6f6f0")],
    FIXO(0.2), ["decoracao", "papelada", "saude"], [], [], {"$cor": ["tinta_azul_claro", "tinta_verde_agua", "tinta_amarelo", "tinta_rosa"]}, 0, monta="parede", bloqueia=False,
    descricao="Campanha de vacinação, com o calendário do ano e o aviso de que a carteirinha precisa vir junto.")

# =================================================================== BOMBEIROS

add("armario_epi", "Rack de roupas de combate", (2.4, 0.6, 2.1),
    [box((0, 1.05, -0.28), (2.4, 2.1, 0.04), "metal_escuro", "#3a3a3a"), box((0, 2.05, 0), (2.4, 0.05, 0.6), "metal_escuro", "#3a3a3a"), box((0, 0.3, 0), (2.4, 0.04, 0.6), "metal_escuro", "#3a3a3a")] +
    [box((x, 1.05, 0), (0.04, 2.1, 0.6), "metal_escuro", "#3a3a3a") for x in (-1.2, -0.6, 0.0, 0.6, 1.2)] +
    [p for k in range(4) for p in (
        rbox((-0.9 + k * 0.6, 1.3, 0.02), (0.42, 0.85, 0.3), "tecido_mostarda", 0.08, "#c8a040"),
        box((-0.9 + k * 0.6, 1.05, 0.18), (0.42, 0.06, 0.004), "tinta_branca", "#e8f0a8"), box((-0.9 + k * 0.6, 1.4, 0.18), (0.42, 0.06, 0.004), "tinta_branca", "#e8f0a8"),
        sph((-0.9 + k * 0.6, 1.95, 0.05), (0.16, 0.12, 0.18), "plastico_amarelo", "#d8a020" if k % 2 else "#e84a3a", 0.0),
        rbox((-0.97 + k * 0.6, 0.45, 0.05), (0.14, 0.3, 0.26), "couro_preto", 0.03), rbox((-0.83 + k * 0.6, 0.45, 0.05), (0.14, 0.3, 0.26), "couro_preto", 0.03),
        rbox((-0.9 + k * 0.6, 0.6, 0.0), (0.4, 0.5, 0.25), "tecido_mostarda", 0.06, "#b89030"))],
    FIXO(180), ["armario", "bombeiros"], ["trocar_roupa"], [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando", None, "funcionario")], None, 18000, monta="chao",
    descricao="Capas, calças e botas arrumadas com as calças já dobradas por cima das botas, para vestir em segundos.")

add("mangueiras_parede", "Mangueiras enroladas", (1.8, 0.35, 1.2),
    [box((0, 1.6, 0.02), (1.8, 0.04, 0.3), "metal_escuro")] +
    [cyl((-0.6 + k * 0.4, 1.15 + 0.32 * (k % 2), 0.17), 0.17, 0.12, "tecido_bege", None, 16, ["#e8e2d6", "#c8382a"][k % 2], (90, 0, 0)) for k in range(4)] +
    [cyl((-0.6 + k * 0.4, 1.15 + 0.32 * (k % 2), 0.17), 0.05, 0.13, "metal_amarelo", None, 10, None, (90, 0, 0)) for k in range(4)],
    FIXO(40), ["bombeiros"], [], [], None, 3200, monta="parede", bloqueia=False)

add("cilindros_ar", "Rack de cilindros de ar", (1.3, 0.4, 1.4),
    [box((0, 0.7, -0.15), (1.3, 1.4, 0.04), "metal_escuro", "#4a4a4a"), box((0, 0.05, 0), (1.3, 0.1, 0.35), "metal_escuro")] +
    [p for k in range(5) for p in (cyl((-0.5 + k * 0.25, 0.1, 0.03), 0.09, 0.72, "metal_escuro", None, 14, "#2a2a2a" if k % 2 else "#d8d8d8"), cyl((-0.5 + k * 0.25, 0.82, 0.03), 0.03, 0.08, "metal_amarelo", None, 8))],
    FIXO(90), ["bombeiros"], [], [], None, 12000, monta="chao")

add("mesa_radio", "Mesa de rádio e despacho", (2.2, 1.1, 1.4),
    [rbox((0, 0.74, -0.1), (2.2, 0.04, 0.8), "mdf_cinza", 0.01), box((-1.05, 0.37, -0.1), (0.05, 0.74, 0.78), "mdf_cinza"), box((1.05, 0.37, -0.1), (0.05, 0.74, 0.78), "mdf_cinza"),
     rbox((-0.5, 0.86, -0.3), (0.4, 0.2, 0.3), "plastico_preto", 0.02), emit((-0.5, 0.9, -0.148), (0.3, 0.05, 0.004), "#ffb43a", 1.3),
     rbox((0.1, 0.86, -0.32), (0.35, 0.18, 0.25), "plastico_preto", 0.02), emit((0.1, 0.89, -0.19), (0.25, 0.04, 0.004), "#3aff6a", 1.3),
     tube([(-0.2, 0.76, -0.1), (-0.25, 0.85, 0.1)], [0.006], "plastico_preto"), rbox((-0.25, 0.8, 0.12), (0.06, 0.12, 0.04), "plastico_preto", 0.01),
     ref("computador_mesa", (0.65, 0.76, -0.3)), box((0, 1.45, -0.48), (1.6, 0.9, 0.02), "tinta_branca", "#e8e2c8")] +
    chair_parts(0, 0.45, 180, "tecido_grafite", "plastico_preto"),
    FIXO(70), ["mesa_trabalho", "radio", "bombeiros"], ["trabalhar_mesa"], [slot((0, 0, 0.42), (0, 0, 0.9), 180, "sentado_mesa", 0.47, "funcionario")],
    None, 14000, monta="chao", descricao="Rádio, telefone de emergência e o mapa da área com os hidrantes marcados em vermelho.")

add("mapa_area", "Mapa da área de atuação", (1.6, 0.03, 1.1),
    [rbox((0, 1.7, 0.012), (1.6, 1.1, 0.02), "aluminio", 0.004), box((0, 1.7, 0.024), (1.52, 1.02, 0.003), "tinta_branca", "#efe8d2")] +
    [box((-0.6 + 0.2 * k, 1.7, 0.027), (0.015, 0.95, 0.002), "tinta_branca", "#c8b890") for k in range(7)] +
    [box((0, 1.3 + 0.18 * k, 0.027), (1.45, 0.015, 0.002), "tinta_branca", "#c8b890") for k in range(5)] +
    [cyl((-0.5 + 0.17 * k, 1.35 + (k * 37 % 7) * 0.1, 0.03), 0.015, 0.01, "plastico_vermelho", None, 6, None, (90, 0, 0)) for k in range(7)],
    FIXO(3), ["decoracao", "papelada"], [], [], None, 200, monta="parede", bloqueia=False)

add("poste_descida", "Poste de descida", (0.6, 0.6, 2.85),
    [cyl((0, 0, 0), 0.04, 2.85, "inox", None, 12), cyl((0, 0, 0), 0.4, 0.08, "piso_borracha", None, 18, "#2a2a2a")],
    FIXO(60), ["bombeiros"], [], [], None, 2500, monta="chao", bloqueia=False,
    descricao="O poste de latão que desce do alojamento direto para a garagem, gasto onde as mãos seguram.")

add("cones_sinalizacao", "Cones de sinalização", (0.5, 0.5, 0.8),
    [p for k in range(3) for p in (box((0, 0.015 + k * 0.08, 0), (0.42, 0.03, 0.42), "plastico_preto"), cyl((0, 0.03 + k * 0.08, 0), 0.17, 0.65, "plastico_vermelho", 0.03, 12, "#e86a1a"))] +
    [cyl((0, 0.4, 0), 0.115, 0.08, "plastico_branco", 0.1, 12)],
    MEDIO(5, True), ["sinalizacao"], [], [], None, 120, monta="chao")

# =================================================================== POLÍCIA

add("balcao_atendimento_policia", "Balcão de atendimento da delegacia", (2.4, 0.8, 2.0),
    [rbox((0, 0.55, 0), (2.4, 1.1, 0.7), "mdf_cinza", 0.015), box((0, 1.12, 0.08), (2.45, 0.04, 0.6), "granito_preto"),
     glass((0, 1.6, 0.12), (2.3, 0.9, 0.012), "#e0eaee", 0.22), box((0, 2.06, 0.12), (2.4, 0.04, 0.06), "aluminio"), box((0, 1.17, 0.3), (0.5, 0.06, 0.15), "aluminio"),
     box((0, 0.76, -0.1), (2.3, 0.03, 0.55), "mdf_cinza"), ref("computador_mesa", (-0.5, 0.775, -0.2)), box((0.5, 0.8, -0.2), (0.3, 0.06, 0.24), "plastico_branco", "#f4f4ee")] +
    chair_parts(-0.5, -0.62, 0, "tecido_grafite", "plastico_preto") + [box((0, 0.6, 0.355), (0.6, 0.18, 0.004), "tinta_branca", "#1f3a5f")],
    FIXO(150), ["balcao", "recepcao", "atendimento_policia", "policia"], ["trabalhar_balcao", "esperar"],
    [slot((-0.5, 0, -0.62), (-0.5, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"), slot((0.0, 0, 0.62), (0.0, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    None, 9000, monta="chao", descricao="Balcão do plantão com vidro, livro de ocorrências e um aviso de que o atendimento é por ordem de chegada.")

add("mesa_interrogatorio", "Mesa de interrogatório", (1.2, 1.8, 0.85),
    [rbox((0, 0.74, 0), (1.2, 0.04, 0.8), "inox", 0.005), box((0, 0.37, 0), (0.1, 0.74, 0.1), "metal_escuro"), box((0, 0.02, 0), (0.6, 0.04, 0.6), "metal_escuro"),
     tube([(-0.06, 0.77, 0.25), (-0.06, 0.82, 0.25), (0.06, 0.82, 0.25), (0.06, 0.77, 0.25)], [0.008], "inox"),
     box((-0.25, 0.765, -0.15), (0.3, 0.01, 0.22), "tinta_branca", "#f4f4ee"), cyl((0.35, 0.76, -0.2), 0.035, 0.09, "plastico_branco", None, 8, "#e8e2d6")] +
    chair_parts(0, 0.68, 180, "metal_escuro", "metal_escuro") + chair_parts(0, -0.68, 0, "metal_escuro", "metal_escuro"),
    FIXO(80), ["mesa_trabalho", "policia"], ["trabalhar_mesa", "conversar"],
    [slot((0, 0, 0.6), (0, 0, 1.05), 180, "sentado_mesa", 0.47, "cliente"), slot((0, 0, -0.6), (0, 0, -1.05), 0, "sentado_mesa", 0.47, "funcionario")],
    None, 1800, monta="chao")

add("armario_armas", "Armário da reserva de armas", (1.6, 0.5, 2.0),
    [rbox((0, 1.0, 0), (1.6, 2.0, 0.5), "metal_escuro", 0.01, "#4a5248"), box((0, 1.0, 0.252), (1.5, 1.88, 0.01), "metal_escuro", "#3a4038"),
     box((0, 1.0, 0.26), (0.06, 0.2, 0.02), "inox"), box((-0.6, 1.0, 0.262), (0.2, 0.2, 0.004), "tinta_branca", "#d8c86a")] +
    [box((-0.6 + k * 0.17, 1.2, 0.13), (0.05, 0.95, 0.08), "metal_escuro", "#1c1c1c", (0, 0, 3)) for k in range(8)],
    FIXO(220), ["armario", "policia", "armas"], [], [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando", None, "funcionario")], None, 12000, monta="chao",
    recipiente="armas", trancado=True)

add("quadro_investigacao", "Quadro de investigação", (1.8, 0.04, 1.1),
    [rbox((0, 1.6, 0.015), (1.8, 1.1, 0.025), "madeira_escura", 0.005), box((0, 1.6, 0.029), (1.72, 1.02, 0.004), "madeira_clara", "#b98a5a")] +
    [sheet((-0.7 + 0.28 * (k % 6), 1.85 - 0.35 * (k // 6), 0.033), (0.16, 0.2, 0.003), ["#f6f6f0", "#d8d0c0", "#c8c8c8"][k % 3], (0, 0, (k * 11) % 9 - 4)) for k in range(14)] +
    [box((-0.35 + 0.3 * k, 1.6, 0.036), (0.6, 0.006, 0.002), "tinta_branca", "#c8281a", (0, 0, (k * 29) % 50 - 25)) for k in range(4)],
    FIXO(4), ["decoracao", "papelada", "policia"], [], [], None, 150, monta="parede", bloqueia=False,
    descricao="Fotos, endereços e linhas vermelhas ligando nomes que se repetem em três inquéritos.")

add("regua_identificacao", "Parede de identificação", (1.2, 0.02, 2.0),
    [box((0, 1.15, 0.006), (1.2, 2.0, 0.004), "tinta_branca", "#e8e8e2")] +
    [box((0, 0.5 + 0.1 * k, 0.009), (1.1 if k % 5 == 0 else 0.3, 0.008, 0.002), "tinta_branca", "#2a2a2a") for k in range(15)],
    FIXO(1), ["policia"], [], [], None, 80, monta="parede", bloqueia=False)

add("estante_provas", "Estante de provas apreendidas", (1.2, 0.5, 2.0),
    [box((sx * 0.58, 1.0, sz * 0.22), (0.035, 2.0, 0.035), "metal_escuro") for sx in (-1, 1) for sz in (-1, 1)] +
    [p for i in range(5) for p in ([box((0, 0.1 + 0.45 * i, 0), (1.18, 0.02, 0.48), "metal_escuro", "#8a8a8a")] +
                                   [rbox((-0.45 + 0.3 * k, 0.1 + 0.45 * i + 0.1 + 0.02 * (k % 2), 0.0), (0.22, 0.2 + 0.04 * (k % 2), 0.3), "plastico_branco", 0.02, ["#d8c89a", "#c8c8c0", "#a8b8c8"][(i + k) % 3]) for k in range(4)])],
    FIXO(60), ["estoque", "policia"], [], [], None, 600, monta="chao", recipiente="armario", trancado=True)

add("vaso_inox_cela", "Vaso de inox da cela", (0.5, 0.6, 0.45),
    [rbox((0, 0.2, 0), (0.45, 0.4, 0.55), "inox", 0.06), box((0, 0.4, 0.02), (0.36, 0.01, 0.42), "metal_escuro")],
    FIXO(40), ["vaso"], ["usar_banheiro"], [slot((0, 0, 0.1), (0, 0, 0.6), 0, "sentado", 0.42)], None, 900, monta="chao")

add("cama_concreto", "Jega de concreto", (0.8, 2.0, 0.5),
    [box((0, 0.22, 0), (0.8, 0.44, 2.0), "cimento_liso"), rbox((0, 0.47, 0.1), (0.7, 0.05, 1.7), "colchao", 0.02, "#6a6a5a"), rbox((0.05, 0.52, 0.3), (0.6, 0.04, 0.8), "tecido_cinza", 0.02, "#5a5a6a", (0, 6, 0))],
    FIXO(400), ["cama", "cela"], ["dormir", "cochilar", "descansar"], [slot((0, 0, 0.05), (0.7, 0, 0.2), 0, "deitado", 0.5)], None, 0, monta="chao")

add("detector_metais", "Pórtico detector de metais", (0.95, 0.6, 2.2),
    [rbox((sx * 0.42, 1.05, 0), (0.1, 2.1, 0.55), "plastico_branco", 0.03, "#d8dde2") for sx in (-1, 1)] +
    [rbox((0, 2.15, 0), (0.95, 0.12, 0.55), "plastico_branco", 0.03, "#d8dde2"), emit((0, 2.21, 0.2), (0.3, 0.02, 0.1), "#3aff6a", 1.5)],
    FIXO(70), ["seguranca"], [], [], None, 14000, monta="chao", bloqueia=False)

# =================================================================== HOTEL E POUSADA

add("balcao_recepcao_hotel", "Balcão de recepção do hotel", (2.8, 0.8, 1.15),
    [rbox((0, 0.55, 0), (2.8, 1.1, 0.7), "$frente", 0.02), box((0, 1.12, 0.05), (2.9, 0.05, 0.8), "$tampo"), box((0, 0.76, -0.12), (2.7, 0.03, 0.5), "$tampo"),
     ref("computador_mesa", (-0.6, 0.775, -0.2)), cyl((0.5, 1.145, 0.25), 0.05, 0.04, "metal_amarelo", 0.02, 12), sph((0.5, 1.19, 0.25), (0.045, 0.035, 0.045), "metal_amarelo", None, 0.0),
     box((0.9, 1.15, 0.2), (0.25, 0.01, 0.2), "tinta_branca", "#f4f4ee"), rbox((-1.1, 1.24, 0.2), (0.16, 0.2, 0.16), "loucas", 0.04, "#e8f0f2"),
     sph((-1.1, 1.45, 0.2), (0.14, 0.16, 0.14), "folha_verde", None, 0.0)] + chair_parts(-0.6, -0.62, 0, "couro_preto", "plastico_preto"),
    FIXO(160), ["balcao", "recepcao", "recepcao_hotel", "hotel"], ["trabalhar_balcao"],
    [slot((-0.6, 0, -0.62), (-0.6, 0, -1.0), 0, "em_pe_usando", None, "funcionario"), slot((0.3, 0, 0.62), (0.3, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    {"$frente": ["madeira_escura", "marmore_branco", "madeira_movel", "mdf_preto"], "$tampo": ["granito_preto", "marmore_branco", "madeira_escura"]}, 12000, monta="chao")

add("quadro_chaves", "Quadro de chaves", (1.0, 0.06, 0.7),
    [rbox((0, 1.75, 0.025), (1.0, 0.7, 0.04), "madeira_escura", 0.006)] +
    [p for i in range(6) for j in range(4) for p in (cyl((-0.4 + i * 0.16, 1.98 - j * 0.16, 0.05), 0.006, 0.03, "metal_amarelo", None, 6, None, (90, 0, 0)),
                                                       box((-0.4 + i * 0.16, 1.93 - j * 0.16, 0.06), (0.03, 0.07, 0.01), "metal_amarelo")) if (i * 7 + j * 3) % 5 != 0],
    FIXO(3), ["hotel", "decoracao"], [], [], None, 350, monta="parede", bloqueia=False)

add("carrinho_malas", "Carrinho de bagagem", (0.9, 0.6, 1.9),
    [box((0, 0.2, 0), (0.85, 0.04, 0.55), "metal_amarelo"), tube([(-0.4, 0.2, 0), (-0.4, 1.85, 0), (0.4, 1.85, 0), (0.4, 0.2, 0)], [0.022], "metal_amarelo"),
     rbox((-0.15, 0.48, 0.05), (0.45, 0.55, 0.28), "tecido_grafite", 0.04, "#2a3a4a"), rbox((0.22, 0.38, 0.0), (0.3, 0.35, 0.22), "couro_marrom", 0.03),
     rbox((0.0, 0.9, 0.05), (0.38, 0.28, 0.2), "tecido_vinho", 0.04)] + wheels4(0.8, 0.5),
    MEDIO(30, True), ["hotel"], [], [], None, 1900, monta="chao")

add("carrinho_camareira", "Carrinho da camareira", (1.2, 0.55, 1.2),
    [box((0, 0.6, 0), (1.0, 1.0, 0.5), "plastico_preto", "#3a3a3a"), box((0, 1.12, 0), (1.05, 0.03, 0.52), "plastico_preto", "#2a2a2a")] +
    [p for i in range(3) for p in packs_row(-0.45, 0.45, 0.15 + i * 0.33, 0.1, 0.4, 7 + i * 5, 0.12, 0.2)] +
    [rbox((0.58, 0.6, 0), (0.15, 0.75, 0.45), "tecido_bege", 0.04, "#e8e2d6"), cyl((-0.6, 0.1, 0), 0.15, 0.5, "plastico_amarelo", None, 12)] + wheels4(0.95, 0.45),
    MEDIO(35, False), ["hotel", "limpeza"], [], [slot((0, 0, -0.55), (0, 0, -0.6), 0, "em_pe_usando", None, "funcionario")], None, 1600, monta="chao")

add("frigobar", "Frigobar", (0.5, 0.5, 0.85),
    [rbox((0, 0.42, 0), (0.48, 0.84, 0.48), "plastico_branco", 0.02, "$cor"), box((0, 0.42, 0.245), (0.44, 0.8, 0.01), "plastico_branco", "$cor"), handle_bar(0.18, 0.55, 0.26, True, 0.2)],
    FIXO(25), ["geladeira", "hotel"], ["lanchar"], [slot((0, 0, 0.55), (0, 0, 0.6), 180, "em_pe_usando")], {"$cor": ["#f2f2f2", "#2a2a2a", "#c8c8c8"]}, 1100, monta="chao", recipiente="geladeira")

def cama_hotel(id, nome, w, l, valor):
    parts = [rbox((0, 0.22, 0), (w, 0.36, l), "tecido_bege", 0.03, "#d8d2c4"), rbox((0, 0.48, 0.02), (w - 0.04, 0.2, l - 0.06), "colchao", 0.06),
             rbox((0, 0.6, 0.15), (w + 0.04, 0.05, l - 0.3), "lencol_branco", 0.02), rbox((0, 0.63, l * 0.5 - 0.45), (w + 0.06, 0.04, 0.45), "$peseira", 0.02),
             rbox((0, 0.85, -l * 0.5 - 0.04), (w + 0.4, 1.2, 0.08), "$cabeceira", 0.03)]
    n = 2 if w > 1.2 else 1
    pw = (w - 0.12) / n
    for k in range(n):
        x = -w * 0.5 + 0.06 + pw * (k + 0.5)
        parts += [rbox((x, 0.72, -l * 0.5 + 0.25), (pw - 0.05, 0.16, 0.36), "lencol_branco", 0.07, None, (-15, 0, 0)), rbox((x, 0.68, -l * 0.5 + 0.48), (pw - 0.12, 0.12, 0.25), "$peseira", 0.06, None, (-10, 0, 0))]
    slots = [slot((-0.4, 0, 0.05), (-w * 0.5 - 0.45, 0, 0.3), 0, "deitado", 0.62), slot((0.4, 0, 0.05), (w * 0.5 + 0.45, 0, 0.3), 0, "deitado", 0.62)] if n == 2 else [slot((0, 0, 0.05), (w * 0.5 + 0.45, 0, 0.2), 0, "deitado", 0.62)]
    return add(id, nome, (w + 0.4, l, 1.45), parts, FIXO(60), ["cama", "hotel"] + (["cama_casal"] if n == 2 else []), ["dormir", "cochilar"] + (["intimidade"] if n == 2 else []), slots,
               {"$peseira": ["tecido_vinho", "tecido_grafite", "tecido_mostarda", "tecido_azul", "tecido_terracota"], "$cabeceira": ["madeira_escura", "tecido_grafite", "madeira_movel", "tecido_bege", "couro_marrom"]},
               valor, monta="chao")


cama_hotel("cama_hotel_casal", "Cama de casal de hotel", 1.6, 2.0, 3800)
cama_hotel("cama_hotel_king", "Cama king de suíte", 1.95, 2.05, 7600)
cama_hotel("cama_hotel_solteiro", "Cama de solteiro de hotel", 0.95, 1.95, 1600)

add("bancada_malas", "Bancada de malas", (0.9, 0.5, 0.5),
    [rbox((0, 0.45, 0), (0.9, 0.04, 0.48), "madeira_escura", 0.01)] + legs4(0.86, 0.44, 0.44, "madeira_escura", 0.018) + [box((0, 0.2, 0), (0.8, 0.02, 0.4), "madeira_escura")],
    FIXO(10), ["hotel"], [], [], None, 400, monta="chao", superficie=[0.47, 0.85, 0.45])

add("escrivaninha_hotel", "Escrivaninha com espelho", (1.3, 0.55, 1.6),
    cabinet(1.3, 0.5, 0.75, "$madeira", "$madeira", ndoors=0, drawers=2, y0=0.0, top="$madeira") + [rbox((0, 1.35, -0.22), (1.1, 0.65, 0.03), "$madeira", 0.01), box((0, 1.35, -0.2), (1.0, 0.55, 0.004), "inox")] +
    chair_parts(0, 0.45, 180, "tecido_bege", "madeira_escura"),
    FIXO(40), ["mesa_trabalho", "hotel"], ["usar_computador", "ler"], [slot((0, 0, 0.42), (0, 0, 0.9), 180, "sentado_mesa", 0.47)],
    {"$madeira": ["madeira_escura", "madeira_movel", "madeira_branca", "mdf_preto"]}, 1600, monta="chao", superficie=[0.78, 1.2, 0.45])

add("buffet_cafe", "Bufê do café da manhã", (2.8, 0.75, 1.3),
    cabinet(2.8, 0.75, 0.88, "$frente", "$frente", ndoors=4, y0=0.08, top="granito_preto") +
    [p for k in range(4) for p in (cyl((-1.0 + k * 0.66, 0.92, -0.05), 0.2, 0.12, "inox", 0.18, 16), cyl((-1.0 + k * 0.66, 1.04, -0.05), 0.19, 0.06, "inox", 0.04, 16))] +
    [sph((-0.7 + 0.12 * k, 0.95, 0.22), (0.05, 0.04, 0.05), "pao", "#d89a4a") for k in range(6)] +
    [box((0.4, 0.93, 0.22), (0.5, 0.03, 0.18), "comida", "#e8c8a8"), cyl((1.1, 0.92, 0.2), 0.06, 0.28, "inox", None, 10), cyl((1.25, 0.92, 0.2), 0.06, 0.28, "inox", None, 10),
     sph((0.0, 0.96, 0.22), (0.06, 0.05, 0.06), "comida", "#e8a020"), sph((0.1, 0.96, 0.24), (0.06, 0.05, 0.06), "comida", "#c8302a")],
    FIXO(130), ["balcao", "comida", "hotel"], ["comer_fora", "tomar_cafe"],
    [slot((0, 0, 0.62), (0, 0, 0.75), 180, "em_pe_usando", None, "cliente"), slot((0, 0, -0.62), (0, 0, -0.7), 0, "em_pe_usando", None, "funcionario")],
    {"$frente": ["madeira_escura", "madeira_movel", "plastico_branco"]}, 8000, monta="chao")

add("mesa_restaurante", "Mesa de restaurante com toalha", (1.6, 1.6, 0.85),
    [rbox((0, 0.74, 0), (0.95, 0.04, 0.95), "madeira_escura", 0.01), box((0, 0.69, 0), (1.0, 0.12, 1.0), "tecido_bege", "$toalha"), box((0, 0.763, 0), (0.98, 0.006, 0.98), "tecido_bege", "$toalha"),
     cyl((0, 0, 0), 0.04, 0.72, "metal_escuro", None, 8), cyl((0, 0, 0), 0.25, 0.02, "metal_escuro", None, 14), cyl((0, 0.766, 0), 0.04, 0.12, "loucas", None, 10, "#e8f0f2")] +
    [p for a in (0, 90, 180, 270) for p in chair_parts(math.sin(math.radians(a)) * 0.66, math.cos(math.radians(a)) * 0.66, a + 180, "tecido_bege", "madeira_escura")] +
    [cyl((math.sin(math.radians(a)) * 0.3, 0.766, math.cos(math.radians(a)) * 0.3), 0.11, 0.012, "loucas", None, 14) for a in (0, 90, 180, 270)],
    FIXO(40), ["mesa_refeicao", "mesa_cafe", "restaurante"], ["comer_fora", "tomar_cafe", "conversar"],
    [slot((math.sin(math.radians(a)) * 0.58, 0, math.cos(math.radians(a)) * 0.58), (math.sin(math.radians(a)) * 1.0, 0, math.cos(math.radians(a)) * 1.0), a + 180, "sentado_mesa", 0.47, "cliente") for a in (0, 90, 180, 270)],
    {"$toalha": ["#f4f2ec", "#e8e0d0", "#c8382a", "#2a4a3a"]}, 1500, monta="chao")

add("lustre", "Lustre", (0.9, 0.9, 0.8),
    [cyl((0, 2.6, 0), 0.015, 0.25, "metal_amarelo", None, 6), cyl((0, 2.35, 0), 0.08, 0.1, "metal_amarelo", None, 10)] +
    [p for k in range(6) for p in (tube([(0, 2.38, 0), (math.cos(k * 1.047) * 0.35, 2.3, math.sin(k * 1.047) * 0.35)], [0.01], "metal_amarelo"),
                                   cyl((math.cos(k * 1.047) * 0.35, 2.3, math.sin(k * 1.047) * 0.35), 0.05, 0.1, "loucas", 0.035, 10, "#f8f0e0"),
                                   emit((math.cos(k * 1.047) * 0.35, 2.42, math.sin(k * 1.047) * 0.35), (0.04, 0.06, 0.04), "#ffe2b0", 2.5))],
    FIXO(12), ["luz", "decoracao"], [], [], None, 4200, monta="teto", bloqueia=False, luz={"t": [0, 2.2, 0], "cor": "#ffe2b8", "energia": 1.2, "alcance": 5.0})

add("espreguicadeira", "Espreguiçadeira", (0.7, 1.95, 0.8),
    [rbox((0, 0.3, 0.25), (0.65, 0.06, 1.35), "$cor", 0.02), rbox((0, 0.55, -0.65), (0.65, 0.06, 0.7), "$cor", 0.02, None, (40, 0, 0))] +
    [box((sx * 0.3, 0.14, sz * 0.7), (0.04, 0.28, 0.04), "inox") for sx in (-1, 1) for sz in (-1, 1)] +
    [rbox((0, 0.35, 0.2), (0.6, 0.04, 1.2), "tecido_bege", 0.02, "$colchonete")],
    MEDIO(12), ["assento", "piscina"], ["descansar", "tomar_sol"], [slot((0, 0, 0.1), (0.6, 0, 0.1), 0, "reclinado", 0.4)],
    {"$cor": ["plastico_branco", "madeira_escura", "aluminio"], "$colchonete": ["#2a6a8a", "#f2f2f2", "#c8a040", "#3a3a3a"]}, 700, monta="chao")

# =================================================================== SUPERMERCADO E ATACAREJO

add("checkout_mercado", "Caixa de supermercado com esteira", (2.6, 1.0, 1.4),
    [rbox((0, 0.42, 0), (2.6, 0.84, 0.55), "mdf_cinza", 0.01, "$cor"), box((0.35, 0.86, 0.0), (1.8, 0.04, 0.45), "plastico_preto"),
     box((-0.95, 0.87, 0.0), (0.6, 0.06, 0.45), "inox"), glass((-0.95, 0.9, 0.0), (0.35, 0.002, 0.3), "#3a3a3a", 0.6),
     rbox((-1.05, 1.08, -0.3), (0.35, 0.22, 0.25), "plastico_preto", 0.02), emit((-1.05, 1.1, -0.17), (0.25, 0.08, 0.004), "#3aff8a", 1.0),
     cyl((-0.6, 0.86, -0.45), 0.025, 0.95, "inox", None, 8), rbox((-0.6, 1.85, -0.45), (0.3, 0.3, 0.06), "plastico_branco", 0.02, "#e8e8e2"),
     emit((-0.6, 1.85, -0.415), (0.15, 0.15, 0.004), "#3aff6a", 1.2), box((-1.3, 0.6, 0.4), (0.04, 1.2, 0.6), "inox"),
     box((-1.3, 1.25, 0.4), (0.3, 0.4, 0.2), "plastico_branco", "#e83a2a")] +
    packs_row(0.2, 1.1, 0.88, 0.05, 0.25, 41, 0.06, 0.16) + stool(-1.0, -0.55, 0.65),
    FIXO(140), ["caixa", "mercado"], ["trabalhar_caixa", "pagar"],
    [slot((-1.0, 0, -0.55), (-1.0, 0, -0.9), 0, "sentado_alto", 0.65, "funcionario"), slot((-0.4, 0, 0.62), (0.2, 0, 0.75), 180, "em_pe_usando", None, "cliente")],
    {"$cor": ["#d8d8d4", "#3a3a3a", "#c8302a", "#2a5aa8"]}, 9800, monta="chao", recipiente="caixa_registradora")

add("caixa_autoatendimento", "Caixa de autoatendimento", (0.9, 0.8, 1.6),
    [rbox((0, 0.45, 0), (0.8, 0.9, 0.6), "plastico_branco", 0.02, "#e8e8e4"), box((0, 0.92, 0.05), (0.85, 0.04, 0.65), "inox"),
     rbox((0, 1.3, -0.2), (0.4, 0.35, 0.08), "plastico_preto", 0.02, None, (-15, 0, 0)), emit((0, 1.31, -0.155), (0.34, 0.28, 0.004), "#6ab8ff", 1.2),
     glass((0.0, 0.95, 0.15), (0.25, 0.002, 0.2), "#3a3a3a", 0.6), box((0.32, 0.8, 0.31), (0.1, 0.06, 0.02), "plastico_preto"),
     cyl((0, 0.94, 0), 0.02, 0.7, "inox", None, 8), box((0, 1.7, 0), (0.4, 0.1, 0.05), "plastico_branco", "#3a8a3a")],
    FIXO(90), ["caixa", "autoatendimento", "mercado"], ["pagar"], [slot((0, 0, 0.55), (0, 0, 0.7), 180, "em_pe_usando", None, "cliente")],
    None, 22000, monta="chao")

add("gondola_alta", "Gôndola de supermercado", (2.0, 1.0, 2.2),
    oi.OBJ[[o["id"] for o in oi.OBJ].index("gondola_dupla")]["partes"][:2] and
    [box((0, 1.1, 0), (2.0, 2.2, 0.04), "metal_escuro", "#e8e8e4"), box((0, 0.05, 0), (2.0, 0.1, 1.0), "plastico_branco"), box((0, 2.24, 0), (2.0, 0.08, 1.0), "plastico_branco", "$faixa")] +
    [p for i in range(6) for side in (1, -1) for p in [box((0, 0.12 + 0.36 * i, side * 0.25), (1.98, 0.02, 0.46), "metal_escuro", "#e0e0dc")] +
     packs_row(-0.97, 0.97, 0.132 + 0.36 * i, side * 0.25, 0.4, 3 + i * 7 + side, 0.12, 0.28)],
    FIXO(90), ["prateleira", "mercado"], ["fazer_compras", "repor_prateleira"],
    [slot((0, 0, 0.8), (0, 0, 0.85), 180, "em_pe_usando", None, "cliente"), slot((0.5, 0, 0.8), (0.5, 0, 0.85), 180, "em_pe_usando", None, "funcionario"),
     slot((0, 0, -0.8), (0, 0, -0.85), 0, "em_pe_usando", None, "cliente")],
    {"$faixa": ["#c8302a", "#2a5aa8", "#e8a020", "#2a8a4a"]}, 2200, monta="chao")

add("ilha_congelados", "Ilha de congelados", (2.4, 1.0, 0.95),
    [rbox((0, 0.4, 0), (2.4, 0.8, 1.0), "plastico_branco", 0.03, "#e8ecef"), glass((0, 0.86, 0), (2.3, 0.12, 0.92), "#dff0f6", 0.25),
     box((0, 0.65, 0), (2.25, 0.02, 0.88), "metal_escuro", "#c8d8e0")] +
    [rbox((-1.0 + 0.2 * k, 0.72, -0.25 + 0.5 * (k % 2)), (0.18, 0.1, 0.4), "plastico_branco", 0.01, ["#2a6ad8", "#e8e8e2", "#c8302a", "#f2c12e", "#3a8a3a"][k % 5]) for k in range(11)] +
    [emit((0, 0.92, 0), (2.2, 0.01, 0.04), "#e8f8ff", 1.5)],
    FIXO(180), ["geladeira", "prateleira", "mercado"], ["fazer_compras"],
    [slot((0, 0, 0.75), (0, 0, 0.8), 180, "em_pe_usando", None, "cliente"), slot((0, 0, -0.75), (0, 0, -0.8), 0, "em_pe_usando", None, "cliente")],
    None, 11000, monta="chao")

add("expositor_refrigerado", "Expositor refrigerado de laticínios", (2.4, 0.9, 2.0),
    [rbox((0, 1.0, -0.1), (2.4, 2.0, 0.7), "plastico_branco", 0.02, "#2a2a2a"), box((0, 0.5, 0.25), (2.4, 1.0, 0.4), "plastico_branco", "#2a2a2a"),
     emit((0, 1.95, 0.2), (2.3, 0.03, 0.04), "#e8f8ff", 2.0)] +
    [p for i in range(4) for p in [box((0, 1.0 + 0.24 * i, 0.08), (2.3, 0.015, 0.5), "inox")] + jars_row(-1.1, 1.1, 1.01 + 0.24 * i, 0.12, 60 + i * 9, ["#f2f2f2", "#e8d8a8", "#c8e0f2", "#f2c8d8", "#2a6ad8"])],
    FIXO(200), ["geladeira", "prateleira", "mercado"], ["fazer_compras", "repor_prateleira"],
    [slot((0, 0, 0.7), (0, 0, 0.8), 180, "em_pe_usando", None, "cliente"), slot((0.7, 0, 0.7), (0.7, 0, 0.8), 180, "em_pe_usando", None, "funcionario")],
    None, 16000, monta="chao", luz={"t": [0, 1.8, 0.45], "cor": "#e8f8ff", "energia": 0.6, "alcance": 2.5})

add("banca_hortifruti", "Banca de hortifrúti", (2.0, 1.3, 1.1),
    [box((0, 0.35, 0), (2.0, 0.7, 1.2), "madeira_clara", "#b8946a")] +
    [p for k in range(8) for p in (box((-0.75 + 0.5 * (k % 4), 0.82, -0.28 + 0.56 * (k // 4)), (0.46, 0.22, 0.5), "madeira_clara", "#c8a478", (12 if k // 4 == 0 else -12, 0, 0)),)] +
    [sph((-0.75 + 0.5 * (k % 4) + 0.12 * ((j % 3) - 1), 0.95, -0.28 + 0.56 * (k // 4) + 0.12 * (j // 3 - 0.5)), (0.06, 0.055, 0.06), "comida",
         ["#e8302a", "#f2a020", "#3a9a3a", "#f2e23a", "#8a3a8a", "#e86a2a", "#5aa83a", "#c8302a"][k]) for k in range(8) for j in range(6)],
    FIXO(80), ["prateleira", "mercado", "hortifruti"], ["fazer_compras"],
    [slot((0, 0, 0.85), (0, 0, 0.9), 180, "em_pe_usando", None, "cliente"), slot((0, 0, -0.85), (0, 0, -0.9), 0, "em_pe_usando", None, "cliente")],
    None, 1400, monta="chao")

add("balanca_mercado", "Balança do hortifrúti", (0.5, 0.5, 1.3),
    [box((0, 0.45, 0), (0.45, 0.9, 0.45), "inox"), box((0, 0.92, 0.0), (0.4, 0.02, 0.35), "inox"), rbox((0, 1.15, -0.15), (0.3, 0.2, 0.06), "plastico_branco", 0.02, "#e8e8e2"),
     emit((0, 1.16, -0.118), (0.22, 0.06, 0.004), "#ff3a2a", 1.4), box((0.12, 0.95, 0.12), (0.12, 0.08, 0.1), "plastico_branco", "#f4f4ee")],
    FIXO(25), ["mercado", "balcao"], ["trabalhar_balcao"], [slot((0, 0, -0.5), (0, 0, -0.55), 0, "em_pe_usando", None, "funcionario")], None, 1600, monta="chao")

add("balcao_frios", "Balcão de frios e laticínios", (2.2, 0.9, 1.3),
    [rbox((0, 0.45, 0), (2.2, 0.9, 0.9), "plastico_branco", 0.02, "#e8e8e2"), glass((0, 1.08, 0.33), (2.16, 0.4, 0.01), "#e6f4f8", 0.2, (-15, 0, 0)),
     box((0, 0.9, 0.0), (2.1, 0.02, 0.8), "inox"), emit((0, 1.25, -0.1), (2.0, 0.01, 0.05), "#f0faff", 2.0)] +
    [cyl((-0.85 + 0.28 * k, 0.94, 0.05), 0.08, 0.25, "comida", None, 12, ["#f2d8a8", "#c84a4a", "#f2c87a", "#d8a890", "#f2e8c8", "#b03a3a", "#e8c8a8"][k], (0, 0, 90)) for k in range(7)] +
    [box((0.6, 1.0, -0.38), (0.45, 0.25, 0.1), "inox")],
    FIXO(170), ["balcao", "acougue", "mercado"], ["trabalhar_balcao", "fazer_compras"],
    [slot((0, 0, -0.7), (0, 0, -0.75), 0, "em_pe_usando", None, "funcionario"), slot((-0.5, 0, 0.7), (-0.5, 0, 0.8), 180, "em_pe_usando", None, "cliente")],
    None, 8500, monta="chao")

add("carrinhos_mercado", "Fila de carrinhos", (0.6, 2.0, 1.0),
    [p for k in range(5) for p in (tube([(-0.26, 0.35, -0.7 + k * 0.3), (-0.26, 0.95, -0.85 + k * 0.3), (0.26, 0.95, -0.85 + k * 0.3), (0.26, 0.35, -0.7 + k * 0.3)], [0.008], "inox"),
                                   box((0, 0.5, -0.55 + k * 0.3), (0.5, 0.35, 0.5), "inox", "#c8c8c8"), cyl((0, 0.98, -0.95 + k * 0.3), 0.02, 0.5, "plastico_vermelho", None, 8, None, (0, 0, 90)))] +
    wheels4(0.5, 1.9),
    MEDIO(60), ["mercado"], [], [], None, 1500, monta="chao")

add("cestas_mercado", "Pilha de cestinhas", (0.5, 0.4, 0.6),
    [rbox((0, 0.05 + 0.07 * k, 0), (0.45, 0.2, 0.35), "plastico_vermelho", 0.03, "$cor") for k in range(6)],
    MEDIO(4, True), ["mercado"], [], [], {"$cor": ["#c8302a", "#2a5aa8", "#2a8a4a"]}, 120, monta="chao")

add("porta_palete", "Porta-palete", (2.8, 1.1, 4.5),
    [box((sx * 1.38, 2.25, sz * 0.5), (0.08, 4.5, 0.08), "metal_azul" if False else "metal_escuro", "#2a5aa8") for sx in (-1, 1) for sz in (-1, 1)] +
    [p for i in range(3) for p in ([box((0, 0.15 + 1.45 * i, sz * 0.5), (2.8, 0.1, 0.06), "metal_escuro", "#e86a1a") for sz in (-1, 1)] +
                                   [box((sx * 0.68, 0.27 + 1.45 * i, 0), (1.2, 0.12, 1.0), "madeira_clara", "#c8a878") for sx in (-1, 1)] +
                                   [rbox((sx * 0.68, 0.33 + 1.45 * i + 0.5, 0), (1.15, 1.0 - 0.2 * ((i + sx) % 2), 0.95), "tecido_bege", 0.01, ["#bf9f70", "#d8d8d0", "#a8c0d8"][(i + (1 if sx > 0 else 0)) % 3]) for sx in (-1, 1)])],
    FIXO(900), ["estoque", "prateleira", "mercado"], ["fazer_compras", "repor_prateleira"],
    [slot((0, 0, 0.85), (0, 0, 0.95), 180, "em_pe_usando", None, "cliente"), slot((0.8, 0, 0.85), (0.8, 0, 0.95), 180, "em_pe_usando", None, "funcionario")],
    None, 6000, monta="chao")

add("empilhadeira", "Empilhadeira", (1.2, 2.6, 2.2),
    [rbox((0, 0.55, 0.2), (1.1, 0.7, 1.8), "metal_amarelo", 0.06), rbox((0, 1.0, 0.75), (1.0, 0.5, 0.6), "metal_escuro", 0.08, "#2a2a2a"),
     rbox((0, 0.95, 0.0), (0.5, 0.12, 0.45), "couro_preto", 0.04), tube([(-0.48, 0.9, 0.4), (-0.48, 2.1, 0.4), (-0.48, 2.1, -0.45), (-0.48, 1.0, -0.6)], [0.03], "metal_escuro"),
     tube([(0.48, 0.9, 0.4), (0.48, 2.1, 0.4), (0.48, 2.1, -0.45), (0.48, 1.0, -0.6)], [0.03], "metal_escuro"),
     box((0, 1.1, -0.75), (0.7, 2.2, 0.1), "metal_escuro"), box((-0.22, 0.1, -1.2), (0.12, 0.06, 0.9), "metal_escuro"), box((0.22, 0.1, -1.2), (0.12, 0.06, 0.9), "metal_escuro"),
     cyl((0, 1.25, -0.35), 0.15, 0.03, "plastico_preto", None, 12, None, (60, 0, 0))] +
    [cyl((sx * 0.5, 0.22, sz), 0.22, 0.18, "plastico_preto", None, 14, None, (0, 0, 90)) for sx in (-1, 1) for sz in (-0.45, 0.85)],
    FIXO(3000), ["galpao", "veiculo_parado"], [], [], None, 95000, monta="chao")

# =================================================================== PARQUE E PRAÇA

add("gangorra", "Gangorra", (0.5, 3.0, 0.8),
    [box((0, 0.25, 0), (0.25, 0.5, 0.25), "metal_escuro", "#2a5aa8"), box((0, 0.5, 0), (0.28, 0.06, 2.9), "madeira_clara", "#c8302a", (6, 0, 0))] +
    [p for s in (-1, 1) for p in (tube([(-0.12, 0.5 + s * -0.15, s * 1.2), (-0.12, 0.75 + s * -0.15, s * 1.2), (0.12, 0.75 + s * -0.15, s * 1.2), (0.12, 0.5 + s * -0.15, s * 1.2)], [0.012], "metal_amarelo"),)],
    FIXO(60), ["brinquedo", "parque"], ["brincar"], [slot((0, 0, 1.3), (0.5, 0, 1.3), 0, "sentado", 0.5), slot((0, 0, -1.3), (0.5, 0, -1.3), 180, "sentado", 0.5)], None, 900, monta="chao")

add("gira_gira", "Gira-gira", (2.0, 2.0, 1.0),
    [cyl((0, 0.0, 0), 0.08, 0.3, "metal_escuro", None, 10), cyl((0, 0.3, 0), 0.95, 0.06, "metal_escuro", None, 20, "#2a8a4a")] +
    [tube([(math.cos(k * 1.571) * 0.85, 0.36, math.sin(k * 1.571) * 0.85), (math.cos(k * 1.571) * 0.85, 0.85, math.sin(k * 1.571) * 0.85), (0, 0.85, 0)], [0.02], "metal_amarelo") for k in range(4)],
    FIXO(120), ["brinquedo", "parque"], ["brincar"], [slot((math.cos(k * 1.571) * 0.6, 0, math.sin(k * 1.571) * 0.6), (math.cos(k * 1.571) * 1.3, 0, math.sin(k * 1.571) * 1.3), 0, "sentado", 0.36) for k in range(2)],
    None, 1500, monta="chao")

add("trepa_trepa", "Trepa-trepa", (2.4, 1.6, 1.8),
    [tube([(x, 0, z), (x, 1.7, z)], [0.025], "metal_vermelho") for x in (-1.1, -0.37, 0.37, 1.1) for z in (-0.7, 0.7)] +
    [tube([(-1.1, y, z), (1.1, y, z)], [0.02], "metal_amarelo") for y in (0.6, 1.15, 1.7) for z in (-0.7, 0.7)] +
    [tube([(x, y, -0.7), (x, y, 0.7)], [0.02], "metal_amarelo") for y in (0.6, 1.15, 1.7) for x in (-1.1, -0.37, 0.37, 1.1)],
    FIXO(150), ["brinquedo", "parque"], ["brincar"], [slot((0, 0, 0), (0, 0, 1.2), 0, "exercicio")], None, 1800, monta="chao")

add("caixa_areia", "Tanque de areia", (2.4, 2.4, 0.4),
    [box((0, 0.15, sz * 1.15), (2.4, 0.3, 0.12), "cimento_liso") for sz in (-1, 1)] + [box((sx * 1.15, 0.15, 0), (0.12, 0.3, 2.2), "cimento_liso") for sx in (-1, 1)] +
    [box((0, 0.1, 0), (2.2, 0.2, 2.2), "areia"), box((0.4, 0.22, -0.3), (0.2, 0.06, 0.15), "plastico_vermelho"), box((-0.5, 0.22, 0.4), (0.12, 0.1, 0.12), "plastico_amarelo", "#f2c12e")],
    FIXO(800), ["brinquedo", "parque"], ["brincar"], [slot((0, 0, 0), (0, 0, 1.6), 0, "sentado", 0.2)], None, 600, monta="chao", bloqueia=False)


def ati(id, nome, parts, pose="exercicio", altura=None, desc=None):
    base = [cyl((0, 0, 0), 0.12, 0.08, "cimento_liso", None, 10), cyl((0, 0.08, 0), 0.06, 1.0, "metal_amarelo", None, 10, "#2a8a4a")]
    return add(id, nome, (1.2, 1.3, 1.6), base + parts, FIXO(120), ["barra", "academia", "parque"], ["malhar"],
               [slot((0, 0, 0.45), (0, 0, 0.95), 180, pose, altura)], None, 3500, monta="chao", descricao=desc)


ati("ati_pedal", "Aparelho de pedalar (ATI)",
    [rbox((0, 0.55, 0.45), (0.4, 0.06, 0.35), "plastico_amarelo", 0.03, "#f2c12e"), rbox((0, 0.85, 0.62), (0.4, 0.45, 0.05), "plastico_amarelo", 0.03, "#f2c12e", (-10, 0, 0)),
     cyl((0, 0.35, -0.15), 0.18, 0.05, "metal_escuro", None, 16, None, (0, 0, 90)), tube([(0, 0.45, 0.4), (0, 0.35, -0.15)], [0.03], "metal_amarelo", 8, "#2a8a4a")], "sentado", 0.55,
    "Bicicleta da academia ao ar livre, com a pintura verde descascando nos pedais.")
ati("ati_remada", "Aparelho de remada (ATI)",
    [rbox((0, 0.5, 0.4), (0.4, 0.06, 0.4), "plastico_amarelo", 0.03, "#f2c12e"), tube([(-0.3, 1.05, -0.1), (-0.3, 0.8, 0.25), (0.3, 0.8, 0.25), (0.3, 1.05, -0.1)], [0.022], "metal_amarelo", 8, "#f2c12e"),
     box((0, 0.3, -0.25), (0.35, 0.05, 0.2), "metal_escuro")], "sentado", 0.5)
ati("ati_esqui", "Simulador de caminhada (ATI)",
    [tube([(sx * 0.15, 1.0, 0), (sx * 0.15, 0.2, 0.25)], [0.025], "metal_amarelo", 8, "#f2c12e") for sx in (-1, 1)] +
    [box((sx * 0.15, 0.22, 0.3), (0.12, 0.03, 0.28), "metal_escuro") for sx in (-1, 1)] + [tube([(-0.3, 1.25, 0.05), (0.3, 1.25, 0.05)], [0.02], "metal_amarelo", 8, "#f2c12e")])
ati("ati_rotacao", "Rotação diagonal (ATI)",
    [cyl((0, 1.25, 0.15), 0.3, 0.04, "metal_amarelo", None, 18, "#f2c12e", (90, 0, 0)), tube([(-0.25, 1.25, 0.2), (0.25, 1.25, 0.2)], [0.018], "metal_escuro")])

add("mesa_xadrez", "Mesa de jogos de concreto", (1.8, 1.8, 0.8),
    [cyl((0, 0, 0), 0.15, 0.7, "cimento_liso", None, 12), box((0, 0.73, 0), (0.85, 0.06, 0.85), "cimento_liso")] +
    [box((-0.28 + 0.08 * (k % 8), 0.765, -0.28 + 0.08 * (k // 8)), (0.08, 0.004, 0.08), "tinta_branca", "#2a2a2a" if (k + k // 8) % 2 else "#e8e2d6") for k in range(64)] +
    [p for a in (0, 90, 180, 270) for p in (cyl((math.sin(math.radians(a)) * 0.75, 0, math.cos(math.radians(a)) * 0.75), 0.18, 0.45, "cimento_liso", None, 10),)],
    FIXO(600), ["mesa_cafe", "parque", "assento"], ["conversar", "descansar"],
    [slot((math.sin(math.radians(a)) * 0.75, 0, math.cos(math.radians(a)) * 0.75), (math.sin(math.radians(a)) * 1.15, 0, math.cos(math.radians(a)) * 1.15), a + 180, "sentado_mesa", 0.45) for a in (0, 180)],
    None, 900, monta="chao", descricao="Mesa de concreto com tabuleiro pintado. De manhã cedo os aposentados já estão no dominó.")

add("bicicletario", "Bicicletário", (2.4, 0.6, 0.85),
    [tube([(-1.1 + k * 0.44, 0, 0), (-1.1 + k * 0.44, 0.75, 0), (-0.85 + k * 0.44, 0.75, 0), (-0.85 + k * 0.44, 0, 0)], [0.025], "metal_escuro", 8, "#3a3a3a") for k in range(5)],
    FIXO(80), ["parque"], [], [], None, 800, monta="chao", bloqueia=False)

add("lixeira_coleta", "Lixeiras de coleta seletiva", (1.6, 0.5, 1.1),
    [box((0, 0.9, -0.15), (1.6, 0.06, 0.06), "metal_escuro")] +
    [p for k in range(4) for p in (cyl((-0.6 + k * 0.4, 0.3, 0.05), 0.17, 0.62, "plastico_branco", 0.15, 14, ["#2a5aa8", "#c8302a", "#2a8a4a", "#f2c12e"][k]), box((-0.6 + k * 0.4, 0.6, -0.1), (0.05, 0.6, 0.05), "metal_escuro"))],
    FIXO(30), ["lixeira", "parque"], [], [], None, 600, monta="chao")

add("quiosque_lanches", "Quiosque de lanches", (3.0, 2.6, 3.0),
    [box((0, 1.0, -0.6), (3.0, 2.0, 1.2), "plastico_branco", "$cor"), box((0, 1.05, 0.15), (3.0, 0.05, 0.6), "granito_cinza"),
     box((0, 0.55, 0.1), (3.0, 1.0, 0.2), "plastico_branco", "$cor"), box((0, 2.6, 0.0), (3.4, 0.12, 2.6), "telha_cinza" if False else "metal_escuro", "#c8c8c0", (-6, 0, 0)),
     rbox((-0.8, 1.25, 0.1), (0.5, 0.35, 0.4), "inox", 0.02), glass((-0.8, 1.25, 0.31), (0.46, 0.3, 0.01), "#fff4d8", 0.2),
     box((0.6, 1.4, -0.9), (1.2, 0.7, 0.03), "tinta_branca", "#f4f4ee"), cyl((0.9, 1.08, 0.2), 0.03, 0.18, "plastico_vermelho", None, 8)],
    FIXO(600), ["balcao", "balcao_quiosque", "parque"], ["trabalhar_balcao", "comprar_bebida"],
    [slot((0, 0, -0.1), (0, 0, -0.2), 180, "em_pe_usando", None, "funcionario"), slot((0.4, 0, 0.75), (0.4, 0, 0.9), 180, "em_pe_usando", None, "cliente")],
    {"$cor": ["#2a8a4a", "#c8302a", "#2a5aa8", "#e8a020"]}, 18000, monta="chao")

add("placa_parque", "Placa do parque", (1.4, 0.2, 2.0),
    [box((sx * 0.6, 1.0, 0), (0.08, 2.0, 0.08), "madeira_escura") for sx in (-1, 1)] +
    [rbox((0, 1.55, 0.0), (1.4, 0.7, 0.06), "madeira_movel", 0.02), box((0, 1.55, 0.035), (1.25, 0.55, 0.004), "tinta_branca", "#2a5a3a")],
    FIXO(30), ["parque", "decoracao"], [], [], None, 400, monta="chao", bloqueia=False,
    descricao="Horário de funcionamento, proibido animais soltos e o telefone da administração regional.")

add("pergolado_bancos", "Pergolado com bancos", (3.2, 2.4, 2.6),
    [box((sx * 1.5, 1.3, sz * 1.1), (0.15, 2.6, 0.15), "madeira_escura") for sx in (-1, 1) for sz in (-1, 1)] +
    [box((0, 2.55, sz * 1.1), (3.2, 0.12, 0.12), "madeira_escura") for sz in (-1, 1)] +
    [box((-1.4 + 0.35 * k, 2.65, 0), (0.08, 0.08, 2.5), "madeira_movel") for k in range(9)] +
    bench(-1.3, 1.3, 0.85, 0.45, "madeira_movel", 0.4) + bench(-1.3, 1.3, -0.85, 0.45, "madeira_movel", 0.4),
    FIXO(400), ["banco", "assento", "parque"], ["descansar", "conversar"],
    [slot((x, 0, s * 0.85), (x, 0, s * 0.3), 180 if s > 0 else 0, "sentado", 0.47) for x in (-0.6, 0.6) for s in (1, -1)], None, 6000, monta="chao")


def main():
    seen = set()
    base_ids = set()
    for f in ("objects.json",):
        with open(os.path.join(ROOT, "data", f), encoding="utf-8") as fh:
            base_ids |= {o["id"] for o in json.load(fh)}
    base_ids |= {o["id"] for o in oi.OBJ}
    for o in OBJ:
        assert o["id"] not in seen, o["id"]
        assert o["id"] not in base_ids, "já existe: " + o["id"]
        seen.add(o["id"])
        for part in o["partes"]:
            if isinstance(part.get("c"), str) and part["c"].startswith("$"):
                part["m"] = part.pop("c")
        if o.get("superficie") is None:
            o.pop("superficie", None)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(OBJ, f, ensure_ascii=False, indent=1)
    print("%d objetos em %s" % (len(OBJ), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
