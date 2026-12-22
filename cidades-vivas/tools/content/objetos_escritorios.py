#!/usr/bin/env python3
"""Gera data/objects/escritorios.json: móveis dos prédios de escritórios do centro (portaria com
catraca, elevador, quadro de empresas, call center, escritório de advocacia, engenharia, TI,
corretora, coworking...).

Mesmo formato de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z, altura], t das
caixas no centro, t dos cilindros na base). Tags que o jogo usa:
  elevador            porta do elevador: o jogador escolhe o andar (OfficeService)
  portaria            balcão do térreo: o porteiro identifica quem sobe
  diretorio_predio    quadro com as empresas por andar
  recepcao_empresa    balcão de recepção da empresa do andar: serviço ao público e vagas
  atendimento_empresa mesa em que um funcionário atende cliente (seguradora, imobiliária)
Rodar: python3 tools/content/objetos_escritorios.py   (reescreve data/objects/escritorios.json)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402

box, rbox, cyl, sph, glass, emit, tube, ref = oi.box, oi.rbox, oi.cyl, oi.sph, oi.glass, oi.emit, oi.tube, oi.ref
chair_parts, books_row, packs_row = oi.chair_parts, oi.books_row, oi.packs_row
slot, LEVE, MEDIO, FIXO, r3 = oi.slot, oi.LEVE, oi.MEDIO, oi.FIXO, oi.r3

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "objects", "escritorios.json")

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


def seat_worker(x=0.0, z=0.45, rot=180):
    return slot((x, 0, z), (x, 0, z + (0.5 if rot == 180 else -0.5)), rot, "sentado_mesa", 0.47, "funcionario")


def seat_client(x=0.0, z=-0.55, rot=0):
    return slot((x, 0, z), (x, 0, z - 0.5), rot, "sentado", 0.46, "cliente")


def stand_worker(x=0.0, z=-0.6):
    return slot((x, 0, z), (x, 0, z - 0.05), 0, "em_pe_usando", None, "funcionario")


def stand_client(x=0.0, z=0.6):
    return slot((x, 0, z), (x, 0, z + 0.1), 180, "em_pe_usando", None, "cliente")


def monitor(x, y, z, w=0.52):
    return [box((x, y + 0.2, z), (w, 0.32, 0.03), "plastico_preto"), emit((x, y + 0.2, z + 0.017), (w - 0.04, 0.28, 0.003), "#cfe6ff", 0.9),
            box((x, y + 0.03, z - 0.02), (0.05, 0.1, 0.05), "plastico_preto"), box((x, y + 0.005, z - 0.02), (0.22, 0.01, 0.16), "plastico_preto")]


# =================================================================== TÉRREO DO PRÉDIO

add("balcao_portaria", "Balcão da portaria", (2.4, 0.8, 1.15),
    [rbox((0, 0.55, 0.05), (2.4, 1.1, 0.7), "$frente", 0.02), box((0, 1.12, 0.05), (2.44, 0.04, 0.78), "granito_preto"),
     box((0, 0.74, -0.25), (2.3, 0.03, 0.4), "mdf_preto")] + monitor(-0.5, 0.76, -0.22) + monitor(0.25, 0.76, -0.22, 0.4) +
    [box((0.8, 0.77, -0.2), (0.25, 0.04, 0.18), "plastico_preto"), box((-1.0, 1.15, 0.2), (0.3, 0.02, 0.22), "tinta_branca", "#f4f4ee")] +
    chair_parts(0, -0.75, 0, "tecido_grafite", "plastico_preto"),
    FIXO(180), ["portaria", "balcao"], ["trabalhar_balcao"], [stand_worker(0.0, -0.75), stand_client(0.0, 0.75)],
    {"$frente": ["madeira_escura", "marmore_travertino", "mdf_preto"]}, 9000, monta="chao",
    descricao="O porteiro pede o documento, tira a foto na webcam e libera a catraca.")

add("catraca", "Catraca de acesso", (0.35, 1.1, 1.05),
    [rbox((0, 0.5, 0), (0.3, 1.0, 1.1), "inox", 0.03), glass((0.4, 0.62, 0), (0.02, 0.75, 0.9), "#d8ecf2", 0.25),
     emit((0, 1.01, 0.4), (0.12, 0.01, 0.12), "#3aff6a", 1.5), box((0, 1.01, -0.3), (0.16, 0.01, 0.2), "plastico_preto")],
    FIXO(90), ["catraca"], [], [], None, 6500, monta="chao",
    descricao="O leitor aceita o crachá ou o QR do visitante; a luz verde acende quando libera.")

add("quadro_empresas", "Quadro de empresas do prédio", (0.9, 0.06, 1.2),
    [rbox((0, 1.6, 0.03), (0.9, 1.2, 0.04), "metal_escuro", 0.01)] +
    [box((0, 2.08 - 0.09 * k, 0.052), (0.78, 0.055, 0.004), "placa_branca") for k in range(11)],
    FIXO(8), ["diretorio_predio"], [], [], None, 1200, monta="parede", bloqueia=False,
    descricao="Andar por andar, o nome de cada empresa em letra de acrílico.")

add("porta_elevador", "Elevador", (1.3, 0.12, 2.3),
    [box((0, 1.1, 0.02), (1.3, 2.2, 0.05), "inox"), box((-0.23, 1.0, 0.05), (0.45, 2.0, 0.02), "inox"),
     box((0.23, 1.0, 0.05), (0.45, 2.0, 0.02), "inox"), box((0, 1.0, 0.062), (0.01, 2.0, 0.004), "plastico_preto"),
     rbox((0.78, 1.05, 0.04), (0.1, 0.22, 0.03), "inox", 0.01), emit((0.78, 1.1, 0.058), (0.04, 0.04, 0.003), "#ffd36a", 1.4),
     emit((0.78, 1.0, 0.058), (0.04, 0.04, 0.003), "#ffd36a", 0.6), box((0, 2.28, 0.04), (0.4, 0.1, 0.03), "plastico_preto"),
     emit((0, 2.28, 0.058), (0.3, 0.06, 0.003), "#ff4a2a", 1.2)],
    FIXO(400), ["elevador"], [], [], None, 90000, monta="parede", bloqueia=False,
    descricao="Painel com os andares; o visor de cima mostra em que andar a cabine está.")

# =================================================================== EMPRESAS

add("balcao_recepcao_empresa", "Recepção da empresa", (2.0, 0.75, 1.1),
    [rbox((0, 0.55, 0.05), (2.0, 1.1, 0.6), "$frente", 0.02), box((0, 1.12, 0.12), (2.04, 0.03, 0.42), "$tampo"),
     box((0, 0.74, -0.2), (1.9, 0.03, 0.4), "$tampo"), box((0, 0.8, 0.36), (1.2, 0.18, 0.01), "tinta_branca", "$logo")] +
    monitor(-0.3, 0.76, -0.2) + chair_parts(0, -0.65, 0, "tecido_grafite", "plastico_preto"),
    FIXO(120), ["recepcao_empresa", "balcao", "recepcao"], ["trabalhar_balcao", "esperar"],
    [stand_worker(0.0, -0.7), stand_client(0.0, 0.7)],
    {"$frente": ["madeira_ripada", "mdf_preto", "madeira_clara", "marmore_branco"], "$tampo": ["madeira_clara", "granito_preto", "plastico_branco"],
     "$logo": ["#1d3a6a", "#7a1d2a", "#1d5a3a", "#2a2a2a", "#c8a24a"]}, 6000, monta="chao",
    descricao="Logo da empresa na frente do balcão, telefone e o livro de visitas.")

add("mesa_atendimento", "Mesa de atendimento", (1.5, 1.6, 1.0),
    [rbox((0, 0.74, 0), (1.5, 0.03, 0.75), "$tampo", 0.005), box((-0.7, 0.37, 0), (0.04, 0.74, 0.7), "metal_escuro"),
     box((0.7, 0.37, 0), (0.04, 0.74, 0.7), "metal_escuro"), box((0, 0.45, -0.34), (1.4, 0.5, 0.02), "mdf_cinza")] +
    monitor(-0.2, 0.76, -0.2) + [box((0.4, 0.77, 0.05), (0.21, 0.02, 0.3), "tinta_branca", "#f4f4ee")] +
    chair_parts(0, -0.6, 0, "tecido_grafite", "plastico_preto") + chair_parts(-0.35, 0.65, 180, "tecido_cinza", "metal_escuro") +
    chair_parts(0.35, 0.65, 180, "tecido_cinza", "metal_escuro"),
    FIXO(70), ["atendimento_empresa", "mesa_trabalho"], ["trabalhar_mesa", "esperar"],
    [seat_worker(0, -0.55, 0), seat_client(-0.35, 0.6, 180), seat_client(0.35, 0.6, 180)],
    {"$tampo": ["madeira_clara", "plastico_branco", "mdf_cinza"]}, 2600, monta="chao",
    descricao="Duas cadeiras para o cliente; a proposta impressa espera assinatura.")

add("baia_call_center", "Ilha de atendimento (call center)", (2.6, 1.7, 1.25),
    [rbox((0, 0.73, 0), (2.6, 0.03, 1.5), "plastico_branco", 0.005), box((0, 0.98, 0), (2.6, 0.5, 0.04), "tecido_azul"),
     box((0, 0.98, 0), (0.04, 0.5, 1.5), "tecido_azul")] +
    [p for x in (-0.65, 0.65) for z in (-0.4, 0.4) for p in monitor(x, 0.75, z * 0.6, 0.42)] +
    [cyl((x, 0.75, z * 0.85), 0.06, 0.05, "plastico_preto", None, 10) for x in (-0.3, 0.95) for z in (-0.4, 0.4)] +
    [p for x in (-0.65, 0.65) for p in chair_parts(x, 1.05, 180, "tecido_grafite", "plastico_preto") + chair_parts(x, -1.05, 0, "tecido_grafite", "plastico_preto")],
    FIXO(140), ["mesa_trabalho", "computador", "call_center"], ["trabalhar_mesa"],
    [seat_worker(x, 0.95, 180) for x in (-0.65, 0.65)] + [seat_worker(x, -0.95, 0) for x in (-0.65, 0.65)],
    None, 9000, monta="chao",
    descricao="Quatro posições com headset; o roteiro de atendimento está colado na divisória.")

add("mesa_advogado", "Mesa de advogado", (1.8, 1.7, 1.0),
    [rbox((0, 0.75, -0.1), (1.8, 0.05, 0.85), "$madeira", 0.01), box((-0.75, 0.37, -0.1), (0.25, 0.74, 0.8), "$madeira"),
     box((0.75, 0.37, -0.1), (0.25, 0.74, 0.8), "$madeira"), box((0, 0.5, -0.48), (1.3, 0.5, 0.03), "$madeira"),
     rbox((0, 0.78, -0.05), (0.6, 0.004, 0.4), "couro_preto", 0.002), box((0.55, 0.8, -0.2), (0.24, 0.1, 0.32), "tinta_branca", "#f2efe4"),
     box((0.55, 0.86, -0.2), (0.24, 0.02, 0.32), "tinta_branca", "#e8e0cc"), cyl((-0.65, 0.78, -0.3), 0.07, 0.3, "metal_amarelo", 0.02, 10),
     sph((-0.65, 1.12, -0.3), (0.2, 0.14, 0.2), "tecido_bege")] + monitor(-0.1, 0.78, -0.35) +
    chair_parts(0, -0.75, 0, "couro_preto", "metal_escuro") + chair_parts(-0.4, 0.7, 180, "couro_marrom", "madeira_escura") +
    chair_parts(0.4, 0.7, 180, "couro_marrom", "madeira_escura"),
    FIXO(110), ["mesa_trabalho", "atendimento_empresa"], ["trabalhar_mesa", "esperar"],
    [seat_worker(0, -0.7, 0), seat_client(-0.4, 0.65, 180), seat_client(0.4, 0.65, 180)],
    {"$madeira": ["madeira_escura", "madeira_movel"]}, 7800, monta="chao",
    descricao="Processo aberto em cima do mata-borrão e o Código Civil marcado com post-it.")

add("estante_processos", "Estante de processos", (1.8, 0.4, 2.1),
    [box((0, 1.05, 0), (1.8, 2.1, 0.4), "$madeira")] +
    [box((0, 0.05 + 0.42 * k, 0.02), (1.72, 0.03, 0.38), "$madeira") for k in range(6)] +
    [box((-0.75 + 0.1 * i, 0.22 + 0.42 * k, 0.04), (0.08, 0.32, 0.3), "tinta_branca",
         ["#2a4a7a", "#8a2a2a", "#e8e0c8", "#2a6a4a", "#c8a24a"][(i + k) % 5]) for k in range(5) for i in range(15)],
    FIXO(140), ["estante", "arquivo"], [], [], {"$madeira": ["madeira_escura", "mdf_cinza"]}, 2400, monta="chao", recipiente="papelada",
    descricao="Pastas de processo com o número na lombada, da 1ª à 9ª vara.")

add("mesa_projeto", "Mesa de projeto (engenharia)", (1.8, 1.4, 1.2),
    [rbox((0, 0.92, -0.05), (1.8, 0.04, 1.1), "plastico_branco", 0.005, None, [12, 0, 0]),
     box((-0.8, 0.45, 0), (0.06, 0.9, 0.8), "metal_escuro"), box((0.8, 0.45, 0), (0.06, 0.9, 0.8), "metal_escuro"),
     box((0, 0.97, -0.05), (1.4, 0.004, 0.9), "tinta_branca", "#e6eef6"), box((0, 0.99, 0.25), (1.6, 0.02, 0.03), "aluminio"),
     cyl((0.6, 0.94, -0.45), 0.04, 0.9, "tinta_branca", None, 10, "#f0efe6", [0, 0, 90])] +
    chair_parts(0, 0.75, 180, "tecido_grafite", "plastico_preto"),
    FIXO(60), ["mesa_trabalho", "projeto"], ["trabalhar_mesa"], [slot((0, 0, 0.6), (0, 0, 1.1), 180, "sentado_alto", 0.7, "funcionario")],
    None, 3200, monta="chao",
    descricao="Prancha da planta de fundação com as cotas revisadas a lápis vermelho.")

add("plotter", "Plotter de grande formato", (1.5, 0.7, 1.1),
    [rbox((0, 0.95, 0), (1.5, 0.3, 0.55), "plastico_cinza", 0.04), box((-0.65, 0.4, 0), (0.06, 0.8, 0.5), "plastico_preto"),
     box((0.65, 0.4, 0), (0.06, 0.8, 0.5), "plastico_preto"), box((0, 0.72, 0.15), (1.3, 0.004, 0.4), "tinta_branca", "#f4f4ee", [-30, 0, 0]),
     emit((0.6, 1.08, 0.2), (0.1, 0.004, 0.05), "#3aff6a", 1.2)],
    FIXO(70), ["eletronico", "projeto"], [], [], None, 18000, monta="chao")

add("rack_servidores", "Rack de servidores", (0.65, 1.05, 2.0),
    [rbox((0, 1.0, 0), (0.65, 2.0, 1.05), "metal_escuro", 0.01), glass((0, 1.0, 0.53), (0.6, 1.9, 0.01), "#2a3a4a", 0.5)] +
    [emit((-0.2 + 0.08 * (k % 5), 0.2 + 0.09 * k, 0.5), (0.02, 0.01, 0.003), "#3aff6a" if k % 3 else "#3a9aff", 1.6) for k in range(19)] +
    [box((0, 0.15 + 0.09 * k, 0.45), (0.55, 0.06, 0.05), "plastico_preto") for k in range(19)],
    FIXO(320), ["eletronico", "servidor"], [], [], None, 60000, monta="chao",
    luz={"t": [0, 1.0, 0.6], "cor": "#6ab0ff", "energia": 0.25, "alcance": 1.6},
    descricao="Ventoinhas zunindo; a etiqueta diz 'não desligar sem falar com o TI'.")

add("mesa_coworking", "Bancada de coworking", (3.2, 1.6, 1.0),
    [rbox((0, 0.74, 0), (3.2, 0.04, 1.2), "madeira_clara", 0.01)] +
    [box((x, 0.37, 0), (0.06, 0.74, 1.0), "metal_escuro") for x in (-1.5, 0, 1.5)] +
    [box((0, 0.88, 0), (3.1, 0.25, 0.02), "tecido_verde")] +
    [ref("notebook", (x, 0.76, s * 0.3)) for x in (-1.05, 0.0, 1.05) for s in (-1, 1) if (x + s) % 2 != 0] +
    [p for x in (-1.05, 0.0, 1.05) for p in chair_parts(x, 0.85, 180, "tecido_mostarda", "metal_escuro") + chair_parts(x, -0.85, 0, "tecido_mostarda", "metal_escuro")],
    FIXO(110), ["mesa_trabalho", "assento"], ["trabalhar_mesa", "usar_computador"],
    [seat_worker(x, 0.8, 180) for x in (-1.05, 0.0, 1.05)] + [seat_worker(x, -0.8, 0) for x in (-1.05, 0.0, 1.05)],
    None, 6200, monta="chao",
    descricao="Cada lugar com tomada e cabo de rede; o café do coworking fica no fundo.")

add("cabine_telefone", "Cabine acústica", (1.1, 1.1, 2.2),
    [rbox((0, 1.1, 0), (1.1, 2.2, 1.1), "madeira_clara", 0.04), glass((0, 1.15, 0.56), (0.9, 1.8, 0.02), "#d8ecf2", 0.22),
     box((0, 0.74, -0.3), (0.9, 0.03, 0.4), "madeira_clara"), emit((0, 2.12, 0), (0.6, 0.01, 0.6), "#fff1d6", 1.4)],
    FIXO(260), ["assento"], ["ligar_amigo"], [slot((0, 0, 0.0), (0, 0, 0.9), 0, "em_pe_usando", None)], None, 22000, monta="chao")

add("quadro_branco", "Quadro branco", (1.8, 0.05, 1.2),
    [rbox((0, 1.45, 0.025), (1.8, 1.2, 0.03), "aluminio", 0.005), box((0, 1.45, 0.042), (1.72, 1.12, 0.004), "plastico_branco"),
     box((0, 0.86, 0.06), (1.0, 0.03, 0.06), "aluminio")] +
    [box((-0.5 + 0.2 * k, 1.6 - 0.12 * (k % 3), 0.046), (0.15, 0.015, 0.002), "tinta_branca", ["#2a4a9a", "#c8302a", "#2a2a2a"][k % 3]) for k in range(6)],
    FIXO(10), ["decoracao"], [], [], None, 600, monta="parede", bloqueia=False)

add("maquete_predio", "Maquete de empreendimento", (1.2, 1.2, 1.3),
    [box((0, 0.45, 0), (1.2, 0.9, 1.2), "mdf_preto"), glass((0, 1.12, 0), (1.18, 0.44, 1.18), "#e6f2f6", 0.15),
     box((0, 0.91, 0), (1.1, 0.02, 1.1), "grama_aparada")] +
    [box((-0.3 + 0.3 * (k % 3), 0.92 + 0.06 * (k + 2), -0.3 + 0.3 * (k // 3)), (0.18, 0.12 * (k + 2), 0.18), "tinta_branca", "#f4f2ec") for k in range(5)],
    FIXO(60), ["decoracao", "vitrine"], [], [], None, 8000, monta="chao",
    descricao="Residencial com lazer completo: a placa promete entrega em 36 meses.")

add("maca_exame", "Maca de exame com escada", (0.7, 1.95, 0.9),
    [rbox((0, 0.72, 0), (0.65, 0.12, 1.9), "couro_preto", 0.04), box((0, 0.35, 0), (0.55, 0.62, 1.7), "metal_cinza"),
     box((0, 0.8, 0.0), (0.6, 0.004, 1.85), "tinta_branca", "#f4f4ee"), box((0.5, 0.12, 0.6), (0.3, 0.24, 0.35), "metal_cinza")],
    FIXO(70), ["leito", "consultorio"], ["descansar"], [slot((0, 0.8, 0), (0.6, 0, 0), 90, "deitado", 0.8, "cliente")],
    None, 2500, monta="chao")


def main():
    base_ids = set()
    with open(os.path.join(ROOT, "data", "objects.json"), encoding="utf-8") as fh:
        base_ids |= {o["id"] for o in json.load(fh)}
    for f in os.listdir(os.path.join(ROOT, "data", "objects")):
        if f.endswith(".json") and f != os.path.basename(OUT):
            with open(os.path.join(ROOT, "data", "objects", f), encoding="utf-8") as fh:
                base_ids |= {o["id"] for o in json.load(fh)}
    with open(os.path.join(ROOT, "data", "surfaces.json"), encoding="utf-8") as fh:
        mats = set(json.load(fh))
    for f in ("surfaces_interiores.json", "surfaces_servicos.json"):
        with open(os.path.join(ROOT, "data", f), encoding="utf-8") as fh:
            mats |= set(json.load(fh))
    acts = set()
    with open(os.path.join(ROOT, "data", "activities.json"), encoding="utf-8") as fh:
        acts = {a["id"] for a in json.load(fh)}
    seen = set()
    for o in OBJ:
        assert o["id"] not in seen, o["id"]
        assert o["id"] not in base_ids, "já existe: " + o["id"]
        seen.add(o["id"])
        for a in o["atividades"]:
            assert a in acts, "atividade desconhecida %s em %s" % (a, o["id"])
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
