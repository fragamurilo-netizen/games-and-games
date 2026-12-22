#!/usr/bin/env python3
"""Gera data/objects/comercio.json: móveis e equipamentos dos comércios de rua do mapa (restaurante,
pizzaria, sorveteria, agência bancária, oficina, pet shop, ótica, lavanderia, loja de calçados,
material de construção, floricultura, igreja de salão...).

Mesmo formato e mesmas peças de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z,
altura], t das caixas no centro, t dos cilindros na base). Tags que o jogo usa:
  servico            equipamento em que o funcionário trabalha (atividade trabalhar_servico)
  atendimento_banco  guichê de agência (sacar, pagar conta)
  caixa_eletronico   terminal de autoatendimento do banco
  vitrine            balcão de vidro de loja (caixa da papelaria, ótica, joalheria, celular...)
Rodar: python3 tools/content/objetos_comercio.py   (reescreve data/objects/comercio.json)
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402

box, rbox, cyl, sph, glass, emit, tube, ref = oi.box, oi.rbox, oi.cyl, oi.sph, oi.glass, oi.emit, oi.tube, oi.ref
cabinet, chair_parts, jars_row, packs_row, frame_pic = oi.cabinet, oi.chair_parts, oi.jars_row, oi.packs_row, oi.frame_pic
slot, LEVE, MEDIO, FIXO, r3 = oi.slot, oi.LEVE, oi.MEDIO, oi.FIXO, oi.r3

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "objects", "comercio.json")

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


def worker(x=0.0, z=-0.6, pose="em_pe_usando", h=None):
    return slot((x, 0, z), (x, 0, z - 0.05), 0, pose, h, "funcionario")


def client(x=0.0, z=0.6, pose="em_pe_usando", h=None):
    return slot((x, 0, z), (x, 0, z + 0.1), 180, pose, h, "cliente")


PALETTE = ["#c8302a", "#2a5aa8", "#e8c547", "#3a9a5a", "#8a3a8a", "#e86a2a", "#f2f2ee", "#2a2a2a", "#d87aa8", "#5ac8d8"]

# =================================================================== COMIDA

add("buffet_self_service", "Bufê de comida por quilo", (2.4, 0.9, 1.35),
    [rbox((0, 0.42, 0), (2.4, 0.84, 0.86), "inox", 0.02), box((0, 0.86, 0), (2.4, 0.04, 0.88), "inox"),
     glass((0, 1.12, 0.2), (2.3, 0.02, 0.5), "#e6f4f8", 0.22), box((0, 1.0, 0.2), (2.3, 0.02, 0.02), "inox"),
     box((-1.15, 1.06, 0.2), (0.03, 0.4, 0.03), "inox"), box((1.15, 1.06, 0.2), (0.03, 0.4, 0.03), "inox"),
     emit((0, 1.1, 0.0), (2.2, 0.01, 0.05), "#fff1d6", 1.6), box((0, 0.9, 0.48), (2.4, 0.03, 0.18), "inox")] +
    [box((-0.95 + 0.38 * k, 0.89, -0.02 + 0.32 * (j - 0.5)), (0.34, 0.05, 0.28), "comida",
         ["#f2e8c8", "#7a4a2a", "#c8302a", "#3a8a3a", "#f2c87a", "#a87a4a", "#e8d8a8", "#5a3a2a", "#f2a020", "#c8a878", "#4a7a3a", "#e8e2d0"][(k * 2 + j) % 12])
     for k in range(6) for j in range(2)],
    FIXO(160), ["balcao", "buffet", "restaurante"], ["trabalhar_balcao", "comer_fora"],
    [worker(-0.6, -0.65), client(-0.7, 0.7), client(0.0, 0.7), client(0.7, 0.7)], None, 14000, monta="chao",
    descricao="Cubas de arroz, feijão, farofa e as carnes do dia; a de salada já está pela metade.")

add("forno_pizza", "Forno de pizza a lenha", (1.6, 1.4, 1.9),
    [box((0, 0.45, 0), (1.6, 0.9, 1.4), "tijolo_aparente"), sph((0, 0.9, -0.05), (0.75, 0.6, 0.65), "tijolo_aparente", None, 0.0),
     box((0, 0.92, 0.6), (0.6, 0.06, 0.2), "cimento_liso"), box((0, 1.12, 0.62), (0.5, 0.36, 0.05), "metal_escuro", "#1a1a1a"),
     emit((0, 1.06, 0.55), (0.4, 0.16, 0.02), "#ff7a2a", 2.6), cyl((0.25, 1.4, -0.35), 0.1, 0.55, "metal_escuro", None, 10),
     box((-0.55, 0.3, 0.71), (0.4, 0.4, 0.02), "madeira_obra"), box((0.55, 0.12, 0.62), (0.4, 0.22, 0.25), "madeira_obra", "#6a4a2a")],
    FIXO(1200), ["forno", "pizzaria", "servico"], ["trabalhar_forno"], [worker(0, 0.95)], None, 9000, monta="chao",
    luz={"t": [0, 1.1, 0.8], "cor": "#ff9a4a", "energia": 0.9, "alcance": 3.0},
    descricao="Boca do forno preta de fuligem; a lenha de eucalipto fica empilhada embaixo.")

add("freezer_sorvete", "Balcão refrigerado de sorvete e açaí", (1.8, 0.8, 1.05),
    [rbox((0, 0.42, 0), (1.8, 0.84, 0.78), "plastico_branco", 0.03, "$corpo"), glass((0, 0.95, 0.05), (1.7, 0.02, 0.62), "#e6f4f8", 0.25, (-8, 0, 0)),
     box((0, 0.86, 0), (1.75, 0.03, 0.7), "inox"), emit((0, 0.9, -0.3), (1.6, 0.01, 0.03), "#e8f8ff", 1.2)] +
    [cyl((-0.72 + 0.24 * k, 0.78, -0.15 + 0.3 * j), 0.1, 0.1, "comida", None, 12,
         ["#5a1a4a", "#f2e8c8", "#e8a0b8", "#7a4a2a", "#f2d23a", "#3a8a3a", "#c8302a"][(k + j * 3) % 7]) for k in range(7) for j in range(2)],
    FIXO(110), ["balcao", "sorveteria", "geladeira"], ["trabalhar_balcao"], [worker(0, -0.6), client(-0.4, 0.62), client(0.4, 0.62)],
    {"$corpo": ["#5a1a4a", "#2a5aa8", "#f2f2ee"]}, 7800, monta="chao")

add("painel_cardapio", "Painel de cardápio iluminado", (1.6, 0.06, 0.8),
    [box((0, 0.4, 0), (1.6, 0.8, 0.05), "metal_escuro", "#1a1a1a"), emit((0, 0.4, 0.028), (1.52, 0.72, 0.004), "#fff4e0", 1.2)] +
    [box((-0.5 + 0.5 * k, 0.55, 0.032), (0.4, 0.22, 0.004), "comida", ["#c8902a", "#c8302a", "#7a4a2a"][k]) for k in range(3)] +
    [box((-0.5 + 0.5 * k, 0.22 - 0.0, 0.032), (0.38, 0.03, 0.004), "plastico_preto") for k in range(3)],
    FIXO(8), ["decoracao", "cardapio"], [], [], None, 900, monta="parede_alta")

# =================================================================== BANCO

add("caixa_eletronico", "Caixa eletrônico", (0.8, 0.75, 1.7),
    [rbox((0, 0.85, -0.05), (0.78, 1.7, 0.65), "metal_cinza", 0.03, "$marca"), box((0, 1.25, 0.28), (0.6, 0.45, 0.08), "metal_escuro", "#2a2a2a", (-15, 0, 0)),
     emit((0, 1.27, 0.32), (0.4, 0.28, 0.004), "#bfe0ff", 1.4), box((0, 0.98, 0.32), (0.4, 0.05, 0.2), "metal_escuro"),
     box((0, 0.9, 0.29), (0.3, 0.02, 0.02), "plastico_preto"), box((0.2, 1.05, 0.33), (0.1, 0.02, 0.02), "plastico_preto"),
     box((0, 1.62, 0.25), (0.78, 0.15, 0.03), "plastico_branco", "$marca")],
    FIXO(400), ["caixa_eletronico", "banco"], ["pagar"], [client(0, 0.6)],
    {"$marca": ["#1a4a8a", "#c8302a", "#e8a020", "#2a7a4a"]}, 38000, monta="chao",
    descricao="Tela riscada de tanto dedo, um adesivo avisando para não aceitar ajuda de estranhos.")

add("guiche_banco", "Guichê de caixa de agência", (1.8, 0.85, 1.6),
    [rbox((0, 0.55, 0), (1.8, 1.1, 0.75), "madeira_clara", 0.02, "#d8d2c2"), box((0, 1.12, 0.1), (1.85, 0.04, 0.55), "granito_cinza"),
     glass((0, 1.38, 0.08), (1.7, 0.5, 0.02), "#dfeef2", 0.2), box((0, 1.14, 0.12), (0.4, 0.02, 0.06), "inox"),
     ref("computador_mesa", (-0.3, 0.775, -0.2)), box((0.4, 0.82, -0.15), (0.25, 0.1, 0.2), "plastico_preto")] +
    chair_parts(0, -0.62, 0, "tecido_grafite", "plastico_preto"),
    FIXO(180), ["caixa", "balcao", "banco", "atendimento_banco"], ["trabalhar_caixa", "pagar"],
    [slot((0, 0, -0.62), (0, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"), client(0, 0.65)], None, 9500, monta="chao")

add("mesa_gerente", "Mesa de atendimento com cadeiras", (1.6, 1.9, 0.8),
    [rbox((0, 0.74, 0), (1.6, 0.04, 0.8), "mdf_cinza", 0.01), box((-0.75, 0.37, 0), (0.04, 0.72, 0.75), "mdf_cinza"), box((0.75, 0.37, 0), (0.04, 0.72, 0.75), "mdf_cinza"),
     box((0, 0.45, -0.36), (1.45, 0.5, 0.02), "mdf_cinza"), ref("computador_mesa", (-0.35, 0.76, -0.15)), box((0.35, 0.775, 0.05), (0.21, 0.01, 0.3), "plastico_branco", "#f4f4ee"),
     cyl((0.6, 0.76, -0.2), 0.035, 0.1, "plastico_preto", None, 8)] +
    chair_parts(0, -0.65, 0, "tecido_grafite", "plastico_preto") + chair_parts(-0.4, 0.7, 180, "tecido_azul", "metal_escuro") + chair_parts(0.4, 0.7, 180, "tecido_azul", "metal_escuro"),
    FIXO(70), ["mesa_trabalho", "banco", "atendimento"], ["trabalhar_mesa", "esperar"],
    [slot((0, 0, -0.65), (0, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"), slot((-0.4, 0, 0.7), (-0.4, 0, 1.0), 180, "sentado_mesa", 0.47, "cliente"),
     slot((0.4, 0, 0.7), (0.4, 0, 1.0), 180, "sentado_mesa", 0.47, "cliente")], None, 3200, monta="chao")

# =================================================================== OFICINA E AUTOPEÇAS

add("elevador_automotivo", "Elevador automotivo de duas colunas", (3.6, 4.2, 2.9),
    [box((sx * 1.6, 1.45, 0), (0.32, 2.9, 0.32), "metal_escuro", "#c8302a") for sx in (-1, 1)] +
    [box((0, 2.82, 0), (3.5, 0.14, 0.2), "metal_escuro", "#c8302a")] +
    [box((sx * 1.05, 0.15, sz * 0.75), (0.9, 0.06, 0.12), "metal_escuro", "#2a2a2a", (0, sz * sx * 25, 0)) for sx in (-1, 1) for sz in (-1, 1)] +
    [box((sx * 1.6, 0.03, 0), (0.6, 0.06, 0.6), "metal_escuro") for sx in (-1, 1)] +
    [box((-1.6, 1.4, 0.2), (0.18, 0.3, 0.06), "plastico_preto"), emit((-1.6, 1.45, 0.24), (0.06, 0.06, 0.004), "#3aff6a", 1.5)],
    FIXO(900), ["oficina", "servico", "elevador"], ["trabalhar_servico"],
    [slot((0, 0, 1.4), (0, 0, 1.6), 180, "em_pe_usando", None, "funcionario"), slot((0, 0, -1.4), (0, 0, -1.6), 0, "em_pe_usando", None, "funcionario")],
    None, 28000, monta="chao", bloqueia=False,
    descricao="Coluna vermelha manchada de graxa; o braço da esquerda já foi soldado uma vez.")

add("tambores_oleo", "Tambores de óleo e estopa", (1.3, 0.7, 1.0),
    [cyl((-0.33, 0, 0), 0.29, 0.88, "metal_escuro", None, 16, "$tambor"), cyl((0.33, 0, 0), 0.29, 0.88, "metal_escuro", None, 16, "#2a5aa8"),
     cyl((-0.33, 0.88, 0), 0.27, 0.01, "metal_escuro", None, 16, "#1a1a1a"), box((0.33, 0.93, 0.05), (0.3, 0.1, 0.25), "tecido_bege", "#c8b8a0"),
     box((-0.2, 0.9, -0.15), (0.12, 0.2, 0.08), "plastico_preto")],
    FIXO(180), ["oficina", "estoque"], [], [], {"$tambor": ["#2a6a3a", "#c8302a", "#e8a020"]}, 500, monta="chao")

add("mesa_alinhamento", "Computador de alinhamento e balanceadora", (1.4, 0.8, 1.6),
    [rbox((-0.35, 0.5, 0), (0.6, 1.0, 0.6), "plastico_branco", 0.03, "#e8e8e2"), box((-0.35, 1.3, -0.05), (0.5, 0.4, 0.06), "plastico_preto", None, (-10, 0, 0)),
     emit((-0.35, 1.3, -0.01), (0.44, 0.32, 0.004), "#7ac0ff", 1.0), box((0.4, 0.45, 0), (0.6, 0.9, 0.6), "metal_escuro", "#2a5aa8"),
     cyl((0.4, 0.9, 0.0), 0.06, 0.3, "inox", None, 10, None, (90, 0, 0)), cyl((0.4, 0.95, 0.34), 0.3, 0.2, "plastico_preto", None, 18, None, (90, 0, 0))],
    FIXO(260), ["oficina", "servico"], ["trabalhar_servico"], [worker(0, 0.6)], None, 22000, monta="chao")

# =================================================================== VITRINES E BALCÕES DE LOJA

def vitrine(id, nome, conteudo, valor, extra_tags=(), desc=None):
    parts = [rbox((0, 0.48, 0), (1.8, 0.96, 0.6), "madeira_clara", 0.02, "$base"), box((0, 0.98, 0), (1.82, 0.03, 0.62), "aluminio"),
             glass((0, 0.75, 0.29), (1.76, 0.42, 0.01), "#e6f4f8", 0.18), glass((0, 0.97, 0), (1.76, 0.01, 0.56), "#e6f4f8", 0.18),
             emit((0, 0.94, 0.0), (1.6, 0.01, 0.03), "#fffaf0", 1.4), box((0, 0.56, 0.05), (1.7, 0.02, 0.5), "vidro_escuro")]
    for k in range(9):
        x = -0.75 + 0.19 * k
        if conteudo == "oculos":
            parts += [box((x, 0.6, 0.05), (0.13, 0.04, 0.01), "plastico_preto", PALETTE[k % 4 + 6] if k % 3 else "#2a2a2a"),
                      glass((x, 0.6, 0.06), (0.12, 0.035, 0.005), "#3a3a4a", 0.5)]
        elif conteudo == "joias":
            parts += [cyl((x, 0.58, 0.05), 0.03, 0.05, "tecido_vinho", None, 10, "#4a1a2a"), sph((x, 0.65, 0.05), (0.02, 0.02, 0.02), "inox", "#e8c870")]
        elif conteudo == "celular":
            parts += [box((x, 0.58, 0.05), (0.08, 0.005, 0.15), "plastico_preto", PALETTE[k % 10])]
        elif conteudo == "perfume":
            parts += [cyl((x, 0.57, 0.05), 0.03, 0.1, "plastico_branco", None, 8, ["#e8c8a8", "#c8a8e8", "#a8d8e8", "#f2e2a8"][k % 4]),
                      cyl((x, 0.67, 0.05), 0.012, 0.03, "inox", None, 6, "#d8b870")]
        elif conteudo == "pecas":
            parts += [box((x, 0.59, 0.05), (0.14, 0.06, 0.12), "plastico_branco", ["#2a5aa8", "#e8a020", "#c8302a", "#f2f2ee"][k % 4])]
        else:  # papelaria
            parts += [box((x, 0.59, 0.05), (0.15, 0.05, 0.2), "plastico_branco", PALETTE[k % 10])]
    parts += [box((0.55, 1.06, -0.12), (0.3, 0.12, 0.25), "plastico_preto"), box((-0.5, 1.0, -0.1), (0.14, 0.02, 0.07), "plastico_preto")]
    return add(id, nome, (1.8, 0.6, 1.05), parts, FIXO(90), ["balcao", "caixa", "vitrine"] + list(extra_tags), ["trabalhar_caixa", "pagar"],
               [worker(0, -0.55), client(0, 0.55)], {"$base": ["#d8d2c2", "#2a2a2a", "#f2f2ee", "#8a6a4a"]}, valor, monta="chao", descricao=desc)


vitrine("balcao_vitrine", "Balcão de vidro da papelaria", "papelaria", 3200, ("papelaria",))
vitrine("balcao_vitrine_oculos", "Balcão de vidro com armações", "oculos", 5200, ("otica",))
vitrine("balcao_vitrine_joias", "Vitrine de joias trancada", "joias", 12000, ("joalheria",),
        "Fechadura de latão na porta de correr e o feltro vinho já gasto nas pontas.")
vitrine("balcao_vitrine_celular", "Balcão de celulares e acessórios", "celular", 4200, ("celular",))
vitrine("balcao_vitrine_perfume", "Balcão de perfumes", "perfume", 4800, ("perfumaria",))
vitrine("balcao_autopecas", "Balcão de autopeças", "pecas", 3800, ("autopecas",))


def painel(id, nome, kind, valor, tags):
    parts = [box((0, 1.0, -0.1), (1.2, 2.0, 0.04), "mdf_cinza", "$fundo"), box((0, 0.05, 0.0), (1.2, 0.1, 0.25), "mdf_cinza", "$fundo")]
    for row in range(6):
        y = 0.4 + row * 0.27
        for k in range(5):
            x = -0.44 + 0.22 * k
            if kind == "oculos":
                parts += [box((x, y, -0.06), (0.14, 0.045, 0.01), "plastico_preto", PALETTE[(row + k) % 10]), glass((x, y, -0.055), (0.13, 0.04, 0.004), "#2a2a3a", 0.45)]
            elif kind == "acessorios":
                parts += [box((x, y, -0.05), (0.12, 0.18, 0.02), "plastico_branco", "#f2f2ee"), box((x, y - 0.02, -0.035), (0.07, 0.1, 0.01), "plastico_preto", PALETTE[(row * 2 + k) % 10])]
            else:  # tintas
                parts += [cyl((x, y - 0.12, -0.02), 0.08, 0.2, "metal_cinza", None, 12, PALETTE[(row + k * 3) % 10])]
    return add(id, nome, (1.2, 0.3, 2.0), parts, FIXO(40), ["prateleira"] + tags, ["fazer_compras", "repor_prateleira"],
               [client(0, 0.45), slot((0.4, 0, 0.45), (0.4, 0, 0.55), 180, "em_pe_usando", None, "funcionario")],
               {"$fundo": ["#f2f2ee", "#2a2a2a", "#d8d2c2"]}, valor, monta="chao")


painel("expositor_oculos", "Expositor de parede com armações", "oculos", 4200, ["otica"])
painel("painel_acessorios", "Painel de capinhas e carregadores", "acessorios", 1800, ["celular"])

add("estante_tintas", "Estante de latas de tinta", (2.0, 0.5, 2.0),
    [box((sx * 0.97, 1.0, 0), (0.06, 2.0, 0.5), "metal_escuro", "#e86a1a") for sx in (-1, 1)] +
    [box((0, 0.1 + 0.48 * i, 0), (2.0, 0.03, 0.5), "metal_cinza") for i in range(4)] +
    [cyl((-0.8 + 0.32 * k, 0.12 + 0.48 * i, 0.0), 0.13, 0.3 if i < 2 else 0.2, "metal_cinza", None, 14, PALETTE[(k + i * 2) % 10]) for i in range(4) for k in range(6)],
    FIXO(160), ["prateleira", "material_construcao"], ["fazer_compras", "repor_prateleira"],
    [client(0, 0.6), slot((0.6, 0, 0.6), (0.6, 0, 0.7), 180, "em_pe_usando", None, "funcionario")], None, 2600, monta="chao")

add("prateleira_calcados", "Prateleira de calçados", (2.0, 0.45, 2.0),
    [box((0, 1.0, -0.2), (2.0, 2.0, 0.04), "mdf_cinza", "$fundo")] +
    [box((0, 0.15 + 0.36 * i, 0), (2.0, 0.025, 0.42), "madeira_clara", None, (-8, 0, 0)) for i in range(5)] +
    [p for i in range(5) for k in range(6) for p in (
        rbox((-0.8 + 0.32 * k - 0.05, 0.22 + 0.36 * i, 0.02), (0.1, 0.1, 0.26), "couro_preto", 0.03, PALETTE[(i * 3 + k) % 10] if (i + k) % 3 else "#3a2a1a"),
        rbox((-0.8 + 0.32 * k + 0.07, 0.22 + 0.36 * i, 0.02), (0.1, 0.1, 0.26), "couro_preto", 0.03, PALETTE[(i * 3 + k) % 10] if (i + k) % 3 else "#3a2a1a"))],
    FIXO(70), ["prateleira", "calcados"], ["fazer_compras", "repor_prateleira"],
    [client(0, 0.55), slot((0.6, 0, 0.55), (0.6, 0, 0.65), 180, "em_pe_usando", None, "funcionario")],
    {"$fundo": ["#f2f2ee", "#d8d2c2", "#2a2a2a"]}, 2200, monta="chao")

add("balcao_recepcao", "Balcão de recepção", (1.8, 0.75, 1.1),
    [rbox((0, 0.55, 0.05), (1.8, 1.1, 0.6), "mdf_cinza", 0.02, "$frente"), box((0, 1.12, 0.12), (1.85, 0.04, 0.4), "granito_cinza"),
     box((0, 0.76, -0.1), (1.7, 0.03, 0.5), "mdf_cinza"), ref("computador_mesa", (-0.3, 0.775, -0.15)), box((0.4, 0.8, -0.1), (0.25, 0.04, 0.2), "plastico_branco", "#f4f4ee")] +
    chair_parts(-0.3, -0.6, 0, "tecido_grafite", "plastico_preto"),
    FIXO(110), ["balcao", "recepcao"], ["trabalhar_balcao", "esperar"],
    [slot((-0.3, 0, -0.6), (-0.3, 0, -1.0), 0, "sentado_mesa", 0.47, "funcionario"), client(0.3, 0.6)],
    {"$frente": ["#f2f2ee", "#2a5aa8", "#d8d2c2", "#2a2a2a"]}, 4200, monta="chao")

# =================================================================== PET SHOP

add("banheira_pet", "Banheira de banho e tosa", (1.4, 0.75, 1.5),
    [box((0, 0.45, 0), (1.4, 0.04, 0.7), "inox"), rbox((0, 0.7, 0), (1.35, 0.5, 0.65), "inox", 0.04)] + legs4(1.3, 0.6, 0.45, "inox") +
    [tube([(0.55, 0.95, -0.3), (0.55, 1.45, -0.3), (0.35, 1.45, -0.1)], [0.012], "inox"), cyl((0.35, 1.3, -0.1), 0.03, 0.15, "plastico_preto", None, 8),
     box((-0.4, 1.2, -0.3), (0.4, 0.03, 0.04), "inox"), cyl((-0.5, 0.95, -0.25), 0.04, 0.18, "plastico_branco", None, 8, "#2a8ad8")],
    FIXO(60), ["pet_shop", "servico"], ["trabalhar_servico"], [slot((0, 0, 0.6), (0, 0, 0.75), 180, "em_pe_usando", None, "funcionario")], None, 3600, monta="chao")

add("gaiola_passaros", "Gaiola de pássaros no pedestal", (0.6, 0.6, 1.7),
    [cyl((0, 0, 0), 0.25, 0.03, "metal_escuro", None, 12), cyl((0, 0.03, 0), 0.02, 1.0, "metal_escuro", None, 8)] +
    [tube([(math.cos(k * 0.524) * 0.2, 1.05, math.sin(k * 0.524) * 0.2), (math.cos(k * 0.524) * 0.2, 1.5, math.sin(k * 0.524) * 0.2)], [0.004], "inox", 4) for k in range(12)] +
    [cyl((0, 1.03, 0), 0.22, 0.03, "metal_escuro", None, 14), sph((0, 1.5, 0), (0.21, 0.12, 0.21), "inox", None, 0.0), cyl((0, 1.25, 0), 0.005, 0.2, "madeira_clara", None, 4, None, (0, 0, 90)),
     sph((0.05, 1.3, 0), (0.035, 0.035, 0.05), "tecido_verde", "#f2c12e"), sph((-0.06, 1.3, 0.02), (0.035, 0.035, 0.05), "tecido_verde", "#3ab05a")],
    MEDIO(8), ["pet_shop", "decoracao"], [], [], None, 380, monta="chao")

add("estante_racao", "Estante de sacos de ração", (2.0, 0.6, 1.8),
    [box((sx * 0.97, 0.9, 0), (0.06, 1.8, 0.6), "metal_escuro") for sx in (-1, 1)] +
    [box((0, 0.08 + 0.6 * i, 0), (2.0, 0.03, 0.6), "metal_cinza") for i in range(3)] +
    [rbox((-0.66 + 0.44 * k, 0.32 + 0.6 * i, 0.0), (0.4, 0.45, 0.22), "tecido_bege", 0.04, PALETTE[(k + i * 2 + 1) % 10]) for i in range(3) for k in range(4)],
    FIXO(200), ["prateleira", "pet_shop"], ["fazer_compras", "repor_prateleira"],
    [client(0, 0.65), slot((0.6, 0, 0.65), (0.6, 0, 0.75), 180, "em_pe_usando", None, "funcionario")], None, 1500, monta="chao")

# =================================================================== LAVANDERIA

add("lavadora_industrial", "Lavadora industrial de porta frontal", (1.0, 1.0, 1.5),
    [rbox((0, 0.75, 0), (1.0, 1.5, 0.95), "inox", 0.03), cyl((0, 0.7, 0.47), 0.32, 0.04, "inox", None, 20, None, (90, 0, 0)),
     glass((0, 0.7, 0.5), (0.5, 0.5, 0.01), "#9ab0c0", 0.4), box((0, 1.35, 0.48), (0.8, 0.18, 0.02), "plastico_preto"),
     emit((0.25, 1.35, 0.495), (0.12, 0.05, 0.004), "#3aff6a", 1.2)],
    FIXO(400), ["lavanderia", "servico"], ["trabalhar_servico"], [worker(0, 0.7)], None, 21000, monta="chao")

add("secadora_industrial", "Secadora industrial", (0.9, 1.0, 1.85),
    [rbox((0, 0.92, 0), (0.9, 1.85, 0.95), "plastico_branco", 0.03, "#e8e8e2"), cyl((0, 0.9, 0.47), 0.33, 0.04, "inox", None, 20, None, (90, 0, 0)),
     glass((0, 0.9, 0.5), (0.52, 0.52, 0.01), "#9ab0c0", 0.45), box((0, 1.65, 0.48), (0.7, 0.2, 0.02), "plastico_preto"),
     box((0, 0.2, 0.48), (0.7, 0.18, 0.02), "metal_cinza")],
    FIXO(320), ["lavanderia", "servico"], ["trabalhar_servico"], [worker(0, 0.7)], None, 18000, monta="chao")

add("arara_lavanderia", "Arara de roupas passadas no plástico", (1.8, 0.6, 1.8),
    [tube([(-0.85, 0, 0), (-0.85, 1.75, 0), (0.85, 1.75, 0), (0.85, 0, 0)], [0.018], "inox")] +
    [p for k in range(12) for p in (box((-0.75 + 0.135 * k, 1.2, 0), (0.06, 1.0, 0.45), "tecido_azul", PALETTE[(k * 7) % 10]),
                                    glass((-0.75 + 0.135 * k, 1.2, 0), (0.1, 1.05, 0.5), "#f2f2f2", 0.25))],
    MEDIO(30), ["lavanderia", "roupa"], [], [], None, 900, monta="chao")

# =================================================================== FLORICULTURA

add("baldes_flores", "Degraus com baldes de flores", (1.6, 0.8, 1.2),
    [box((0, 0.15, 0.2), (1.6, 0.3, 0.4), "madeira_clara"), box((0, 0.4, -0.15), (1.6, 0.8, 0.4), "madeira_clara")] +
    [p for row, (y, z) in enumerate(((0.3, 0.2), (0.8, -0.15))) for k in range(5) for p in (
        cyl((-0.64 + 0.32 * k, y, z), 0.12, 0.22, "plastico_preto", 0.1, 12, "#3a3a3a"),
        sph((-0.64 + 0.32 * k, y + 0.42, z), (0.15, 0.16, 0.15), "folha_verde", ["#e8302a", "#f2e8f0", "#f2c12e", "#d87aa8", "#8a3ab0"][(k + row * 2) % 5]),
        cyl((-0.64 + 0.32 * k, y + 0.2, z), 0.07, 0.2, "folha_verde", None, 8))],
    FIXO(60), ["prateleira", "floricultura"], ["fazer_compras"], [client(0, 0.65)], None, 1300, monta="chao")

# =================================================================== IGREJA DE SALÃO

add("instrumentos_louvor", "Teclado, bateria e caixas de som do louvor", (2.4, 1.6, 1.5),
    [box((-0.75, 0.78, 0.1), (1.0, 0.08, 0.32), "plastico_preto"), box((-0.75, 0.83, 0.18), (0.95, 0.01, 0.14), "plastico_branco", "#f2f2ee"),
     tube([(-1.15, 0, 0.1), (-0.75, 0.75, 0.1), (-0.35, 0, 0.1)], [0.015], "metal_escuro"),
     cyl((0.6, 0, -0.2), 0.25, 0.4, "plastico_preto", None, 16, "#8a1a1a", (90, 0, 0)), cyl((0.35, 0.55, 0.1), 0.17, 0.15, "plastico_branco", None, 14, "#8a1a1a"),
     cyl((0.85, 0.55, 0.1), 0.17, 0.15, "plastico_branco", None, 14, "#8a1a1a"), cyl((1.05, 0.0, 0.25), 0.01, 1.1, "metal_escuro", None, 6),
     cyl((1.05, 1.1, 0.25), 0.22, 0.01, "metal_amarelo", None, 16, "#d8b040"), box((-1.05, 0.6, -0.6), (0.4, 1.2, 0.35), "plastico_preto"),
     box((1.05, 0.6, -0.6), (0.4, 1.2, 0.35), "plastico_preto")],
    FIXO(120), ["igreja", "decoracao"], [], [], None, 9000, monta="chao")

# =================================================================== AUTOESCOLA

add("simulador_direcao", "Simulador de direção", (1.3, 1.6, 1.5),
    [rbox((0, 0.25, 0.1), (1.0, 0.5, 1.3), "plastico_preto", 0.05), rbox((0, 0.6, 0.35), (0.55, 0.12, 0.55), "couro_preto", 0.04),
     rbox((0, 0.95, 0.6), (0.55, 0.6, 0.12), "couro_preto", 0.04, None, (12, 0, 0)), cyl((0, 0.85, -0.2), 0.18, 0.03, "plastico_preto", None, 16, None, (60, 0, 0)),
     box((0, 1.15, -0.6), (1.2, 0.65, 0.05), "plastico_preto"), emit((0, 1.15, -0.57), (1.1, 0.55, 0.004), "#9ad0ff", 1.0)],
    FIXO(200), ["autoescola", "assento"], ["estudar"], [slot((0, 0, 0.3), (0.6, 0, 0.3), 180, "sentado", 0.6, "cliente")], None, 26000, monta="chao")


def main():
    base_ids = set()
    with open(os.path.join(ROOT, "data", "objects.json"), encoding="utf-8") as fh:
        base_ids |= {o["id"] for o in json.load(fh)}
    for f in os.listdir(os.path.join(ROOT, "data", "objects")):
        if f.endswith(".json") and f != "comercio.json":
            with open(os.path.join(ROOT, "data", "objects", f), encoding="utf-8") as fh:
                base_ids |= {o["id"] for o in json.load(fh)}
    with open(os.path.join(ROOT, "data", "surfaces.json"), encoding="utf-8") as fh:
        mats = set(json.load(fh))
    for f in ("surfaces_interiores.json", "surfaces_servicos.json"):
        with open(os.path.join(ROOT, "data", f), encoding="utf-8") as fh:
            mats |= set(json.load(fh))
    seen = set()
    for o in OBJ:
        assert o["id"] not in seen, o["id"]
        assert o["id"] not in base_ids, "já existe: " + o["id"]
        seen.add(o["id"])
        for part in o["partes"]:
            if isinstance(part.get("c"), str) and part["c"].startswith("$"):
                part["m"] = part.pop("c")
            m = part.get("m")
            if m and not m.startswith("$"):
                assert m in mats, "superfície desconhecida %s em %s" % (m, o["id"])
            if part["f"] == "ref":
                assert part["obj"] in base_ids or part["obj"] in seen, part["obj"]
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(OBJ, f, ensure_ascii=False, indent=1)
    print("%d objetos em %s" % (len(OBJ), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
