#!/usr/bin/env python3
"""Gera data/objects/terminais.json: móveis da rodoviária e do terminal do aeroporto (guichê de
passagens, balcão de check-in, raio-x, portão de embarque, esteira de bagagem, painéis de
horários, longarinas, carrinho de malas, guarda-volumes).

Mesmo formato de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z, altura]).
Tags que o jogo usa (TerminalService):
  guiche_passagem  compra da passagem de ônibus
  checkin          compra e check-in do voo
  raio_x           inspeção de segurança do aeroporto (arma é apreendida)
  portao_embarque  embarque (ônibus ou avião) com a passagem
  painel_horarios  quadro de partidas
Rodar: python3 tools/content/objetos_terminais.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402
import objetos_escritorios as oe  # noqa: E402

box, rbox, cyl, sph, glass, emit, ref = oi.box, oi.rbox, oi.cyl, oi.sph, oi.glass, oi.emit, oi.ref
chair_parts = oi.chair_parts
slot, LEVE, MEDIO, FIXO, r3 = oi.slot, oi.LEVE, oi.MEDIO, oi.FIXO, oi.r3
monitor, stand_worker, stand_client = oe.monitor, oe.stand_worker, oe.stand_client

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "objects", "terminais.json")
oe.OBJ.clear()
OBJ = oe.OBJ
add = oe.add


def screen_rows(x0, y0, z, w, rows, cor="#ffd36a"):
    out = []
    for k in range(rows):
        out.append(emit((x0, y0 - 0.09 * k, z), (w, 0.05, 0.003), cor if k % 2 == 0 else "#9fd8ff", 1.1))
    return out


add("balcao_passagens", "Guichê de passagens", (2.0, 0.8, 2.3),
    [rbox((0, 0.55, 0.05), (2.0, 1.1, 0.6), "$frente", 0.02), box((0, 1.12, 0.1), (2.04, 0.04, 0.5), "granito_cinza"),
     glass((0, 1.6, 0.32), (1.9, 0.9, 0.02), "#d8ecf2", 0.2), box((0, 1.22, 0.33), (0.4, 0.06, 0.03), "inox"),
     box((0, 2.2, 0.0), (2.0, 0.22, 0.7), "$frente"), emit((0, 2.2, 0.36), (1.6, 0.14, 0.004), "#fff1d6", 1.3)] +
    monitor(-0.4, 0.76, -0.2) + [box((0.5, 0.78, -0.15), (0.3, 0.12, 0.25), "plastico_preto")] +
    chair_parts(0, -0.65, 0, "tecido_grafite", "plastico_preto"),
    FIXO(160), ["guiche_passagem", "balcao"], ["trabalhar_caixa", "pagar"], [stand_worker(0, -0.7), stand_client(0, 0.75)],
    {"$frente": ["fibra_azul", "metal_verde", "metal_vermelho", "mdf_cinza"]}, 7000, monta="chao",
    descricao="O atendente imprime a passagem com o número da poltrona e o horário do embarque.")

add("balcao_checkin", "Balcão de check-in", (2.2, 1.6, 1.3),
    [rbox((0, 0.55, -0.1), (1.4, 1.1, 0.7), "plastico_cinza", 0.02), box((0, 1.12, -0.1), (1.44, 0.04, 0.74), "granito_preto"),
     box((0.95, 0.12, 0.3), (0.7, 0.24, 1.1), "metal_cinza"), box((0.95, 0.25, 0.3), (0.65, 0.02, 1.05), "piso_borracha"),
     emit((0.95, 0.27, 0.7), (0.3, 0.004, 0.08), "#3aff6a", 0.8), box((0, 1.7, -0.45), (1.0, 0.35, 0.05), "plastico_preto"),
     emit((0, 1.7, -0.42), (0.9, 0.28, 0.004), "#2a6ad8", 1.2)] + monitor(-0.3, 0.78, -0.3),
    FIXO(220), ["checkin", "balcao"], ["trabalhar_balcao"], [stand_worker(-0.2, -0.75), stand_client(-0.2, 0.7)],
    None, 18000, monta="chao",
    descricao="A balança da esteira marca o peso da mala; acima de 23 kg paga excesso.")

add("esteira_raio_x", "Raio-x de bagagem de mão", (1.0, 3.2, 1.5),
    [box((0, 0.42, 0), (0.9, 0.84, 3.2), "metal_cinza"), box((0, 0.86, 0), (0.8, 0.02, 3.1), "piso_borracha"),
     rbox((0, 1.15, 0), (1.0, 0.65, 1.1), "plastico_branco", 0.05), box((0, 1.05, 0.56), (0.7, 0.4, 0.02), "plastico_preto"),
     box((0, 1.05, -0.56), (0.7, 0.4, 0.02), "plastico_preto")] + monitor(0.75, 0.9, -0.3) +
    [box((-0.3, 0.92, 1.3), (0.45, 0.1, 0.35), "plastico_cinza"), box((0.25, 0.92, -1.3), (0.45, 0.1, 0.35), "plastico_cinza")],
    FIXO(600), ["raio_x"], ["trabalhar_servico"], [slot((0.95, 0, -0.3), (1.4, 0, -0.3), 270, "em_pe_usando", None, "funcionario"),
                                                   slot((0, 0, 1.9), (0, 0, 2.4), 180, "em_pe_usando", None, "cliente")],
    None, 450000, monta="chao",
    descricao="Bandejas cinza, cinto e celular na bandeja; o agente aponta o pórtico.")

add("portao_embarque", "Portão de embarque", (2.4, 1.0, 2.6),
    [rbox((-0.5, 0.55, 0.1), (1.2, 1.1, 0.55), "plastico_cinza", 0.02), box((-0.5, 1.12, 0.1), (1.24, 0.04, 0.6), "granito_preto")] +
    monitor(-0.5, 1.14, 0.05, 0.36) +
    [box((0.7, 1.1, 0.4), (1.0, 2.2, 0.05), "aluminio"), glass((0.7, 1.1, 0.42), (0.9, 2.0, 0.01), "#d8ecf2", 0.25),
     box((0, 2.45, 0.2), (1.2, 0.3, 0.05), "plastico_preto"), emit((0, 2.45, 0.23), (1.1, 0.22, 0.003), "#ffd36a", 1.3)],
    FIXO(180), ["portao_embarque", "balcao"], ["trabalhar_balcao"], [stand_worker(-0.5, -0.4), stand_client(-0.5, 0.7)],
    None, 22000, monta="chao",
    descricao="O visor mostra o número do voo, o destino e 'EMBARQUE IMEDIATO' quando chamam.")

add("esteira_bagagem", "Esteira de restituição de bagagem", (3.2, 7.0, 0.8),
    [rbox((0, 0.3, 0), (3.2, 0.6, 7.0), "inox", 0.4), box((0, 0.61, 0), (2.6, 0.02, 6.4), "piso_borracha"),
     box((0, 0.6, 0), (1.6, 0.05, 5.4), "inox")] +
    [rbox((-1.0 + 0.5 * (k % 5), 0.75, -2.6 + 1.3 * (k // 5) * 2 + (k % 2) * 0.6), (0.45, 0.25, 0.65), "tecido_grafite" if k % 3 else "plastico_vermelho", 0.05)
     for k in range(7)],
    FIXO(1500), ["esteira"], [], [], None, 120000, monta="chao",
    descricao="As malas do voo de Planalto Central ainda estão chegando.")

add("painel_voos", "Painel de partidas", (2.4, 0.15, 1.6),
    [rbox((0, 2.2, 0.06), (2.4, 1.6, 0.1), "plastico_preto", 0.02), emit((0, 2.85, 0.112), (2.2, 0.14, 0.003), "#ffffff", 1.0)] +
    screen_rows(0, 2.7, 0.112, 2.2, 12),
    FIXO(40), ["painel_horarios", "eletronico"], [], [], None, 26000, monta="parede", bloqueia=False,
    descricao="Horário, voo, destino, portão e situação: confirmado, embarque, atrasado.")

add("painel_horarios_onibus", "Quadro de horários dos ônibus", (1.8, 0.1, 1.2),
    [rbox((0, 1.9, 0.04), (1.8, 1.2, 0.06), "metal_escuro", 0.01), box((0, 2.42, 0.075), (1.7, 0.1, 0.004), "placa_branca")] +
    [box((0, 2.28 - 0.085 * k, 0.074), (1.66, 0.055, 0.004), "placa_branca" if k % 2 else "placa_amarela") for k in range(11)],
    FIXO(25), ["painel_horarios"], [], [], None, 2500, monta="parede", bloqueia=False,
    descricao="Destino, viação, horário e plataforma; as linhas da madrugada em vermelho.")

add("longarina_aeroporto", "Longarina de espera", (2.6, 0.75, 0.85),
    [box((x, 0.44, 0.02), (0.6, 0.06, 0.5), "$assento") for x in (-0.95, -0.32, 0.32, 0.95)] +
    [rbox((x, 0.7, -0.22), (0.58, 0.45, 0.05), "$assento", 0.02) for x in (-0.95, -0.32, 0.32, 0.95)] +
    [box((0, 0.36, 0), (2.6, 0.05, 0.08), "aluminio"), box((-1.2, 0.18, 0), (0.06, 0.36, 0.5), "aluminio"), box((1.2, 0.18, 0), (0.06, 0.36, 0.5), "aluminio")],
    FIXO(55), ["assento", "espera"], ["esperar", "descansar"], [slot((x, 0, 0.05), (x, 0, 0.55), 0, "sentado", 0.46) for x in (-0.95, -0.32, 0.32, 0.95)],
    {"$assento": ["couro_preto", "tecido_azul", "tecido_grafite", "plastico_cinza"]}, 2200, monta="chao")

add("carrinho_bagagem", "Carrinho de bagagem", (0.6, 1.1, 1.0),
    [box((0, 0.2, 0), (0.55, 0.03, 0.9), "metal_cinza"), box((0, 0.6, -0.45), (0.55, 0.8, 0.03), "metal_cinza"),
     cyl((0, 1.0, -0.5), 0.02, 0.55, "plastico_preto", None, 8, None, [0, 0, 90])] +
    [cyl((sx * 0.22, 0.0, sz * 0.38), 0.07, 0.04, "plastico_preto", None, 10, None, [0, 0, 90]) for sx in (-1, 1) for sz in (-1, 1)],
    MEDIO(18), ["carrinho"], [], [], None, 900, monta="chao")

add("armario_guarda_volumes", "Guarda-volumes", (1.8, 0.55, 2.0),
    [box((0, 1.0, 0), (1.8, 2.0, 0.55), "metal_cinza")] +
    [box((-0.6 + 0.6 * i, 0.35 + 0.65 * j, 0.28), (0.56, 0.6, 0.02), "fibra_azul") for i in range(3) for j in range(3)] +
    [box((-0.45 + 0.6 * i, 0.4 + 0.65 * j, 0.295), (0.05, 0.08, 0.01), "inox") for i in range(3) for j in range(3)],
    FIXO(120), ["armario"], [], [], None, 3800, monta="chao", recipiente="malas")

add("balcao_locadora", "Balcão de locadora de carros", (1.8, 0.75, 1.1),
    [rbox((0, 0.55, 0.05), (1.8, 1.1, 0.6), "$frente", 0.02), box((0, 1.12, 0.1), (1.84, 0.04, 0.5), "plastico_branco")] +
    monitor(-0.3, 0.76, -0.2),
    FIXO(110), ["balcao", "locadora"], ["trabalhar_balcao"], [stand_worker(0, -0.7), stand_client(0, 0.7)],
    {"$frente": ["metal_verde", "metal_vermelho", "fibra_laranja"]}, 4800, monta="chao")


def main():
    oe.OUT = OUT
    # mesma validação dos móveis de escritório, sem contar os ids deste arquivo como "já existentes"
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
    with open(os.path.join(ROOT, "data", "activities.json"), encoding="utf-8") as fh:
        acts = {a["id"] for a in json.load(fh)}
    seen = set()
    for o in OBJ:
        assert o["id"] not in seen and o["id"] not in base_ids, o["id"]
        seen.add(o["id"])
        for a in o["atividades"]:
            assert a in acts, (o["id"], a)
        for part in o["partes"]:
            if isinstance(part.get("c"), str) and part["c"].startswith("$"):
                part["m"] = part.pop("c")
            m = part.get("m")
            if m and not m.startswith("$"):
                assert m in mats, "superfície desconhecida %s em %s" % (m, o["id"])
            if part["f"] == "ref":
                assert part["obj"] in base_ids or part["obj"] in seen, part["obj"]
        for vals in (o.get("cores") or {}).values():
            for v in vals:
                assert v.startswith("#") or v in mats, (o["id"], v)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(OBJ, f, ensure_ascii=False, indent=1)
    print("%d objetos em %s" % (len(OBJ), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
