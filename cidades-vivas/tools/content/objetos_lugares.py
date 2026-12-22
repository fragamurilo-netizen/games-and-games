#!/usr/bin/env python3
"""Gera data/objects/lugares.json: móveis do autódromo (boxes, torre de controle, camarote da
arquibancada), do zoológico (bilheteria, loja, clínica veterinária, cozinha dos animais) e do
hangar do aeroporto.

Mesmo formato de tools/content/objetos_interiores.py (frente = +Z, tam = [x, z, altura]).
Tags que o jogo usa (VenueService):
  bilheteria          guichê que vende o ingresso do lugar (zoológico ou autódromo)
  dia_de_pista        painel da equipe no box: inscrição no dia de pista
  direcao_prova       mesa da direção de prova: calendário de corridas
  painel_cronometragem telão com os tempos
  lembrancas          expositor da loja de lembranças
  mapa_parque         mapa do zoológico na parede
Rodar: python3 tools/content/objetos_lugares.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import objetos_interiores as oi  # noqa: E402
import objetos_escritorios as oe  # noqa: E402

box, rbox, cyl, sph, glass, emit, tube = oi.box, oi.rbox, oi.cyl, oi.sph, oi.glass, oi.emit, oi.tube
chair_parts = oi.chair_parts
slot, LEVE, MEDIO, FIXO, r3 = oi.slot, oi.LEVE, oi.MEDIO, oi.FIXO, oi.r3
monitor, stand_worker, stand_client, seat_worker = oe.monitor, oe.stand_worker, oe.stand_client, oe.seat_worker

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "objects", "lugares.json")
oe.OBJ.clear()
OBJ = oe.OBJ
add = oe.add


def wheel(x, y, z, cover="#2a2f38"):
    """Roda de corrida deitada, com a manta térmica por cima."""
    return [cyl((x, y, z), 0.33, 0.3, "plastico_preto", seg=18), cyl((x, y + 0.3, z), 0.34, 0.06, "tecido_grafite", seg=18, c=cover),
            cyl((x, y + 0.36, z), 0.12, 0.02, "metal_cinza", seg=10)]


# =================================================================== AUTÓDROMO · BOX

add("monitor_telemetria", "Mesa de telemetria", (2.0, 0.8, 1.35),
    [rbox((0, 0.74, 0), (2.0, 0.04, 0.8), "metal_escuro", 0.01), box((-0.95, 0.37, 0), (0.06, 0.74, 0.7), "metal_escuro"),
     box((0.95, 0.37, 0), (0.06, 0.74, 0.7), "metal_escuro"), box((0, 0.2, 0.25), (1.8, 0.4, 0.25), "plastico_preto")] +
    monitor(-0.6, 0.76, -0.2, 0.56) + monitor(0.0, 0.76, -0.2, 0.56) + monitor(0.6, 0.76, -0.2, 0.56) +
    [box((-0.6, 1.1, -0.25), (0.56, 0.3, 0.03), "plastico_preto"), emit((-0.6, 1.1, -0.233), (0.52, 0.26, 0.003), "#7cffb2", 0.9),
     box((0.6, 1.1, -0.25), (0.56, 0.3, 0.03), "plastico_preto"), emit((0.6, 1.1, -0.233), (0.52, 0.26, 0.003), "#ffd36a", 0.9),
     box((0.3, 0.77, 0.15), (0.45, 0.02, 0.15), "plastico_preto"), box((-0.3, 0.77, 0.15), (0.45, 0.02, 0.15), "plastico_preto")] +
    chair_parts(-0.45, 0.75, 180, "tecido_grafite", "plastico_preto") + chair_parts(0.45, 0.75, 180, "tecido_grafite", "plastico_preto"),
    FIXO(90), ["telemetria", "mesa_trabalho"], ["trabalhar_mesa"], [seat_worker(-0.45, 0.75), seat_worker(0.45, 0.75)], None, 42000,
    monta="chao", descricao="Engenheiros acompanham volta a volta a temperatura dos pneus, o combustível e os setores.")

add("aquecedor_pneus", "Rack de pneus com mantas térmicas", (1.5, 0.8, 1.6),
    [box((0, 0.02, 0), (1.5, 0.04, 0.8), "metal_cinza"), box((-0.72, 0.8, 0), (0.05, 1.6, 0.05), "metal_cinza"),
     box((0.72, 0.8, 0), (0.05, 1.6, 0.05), "metal_cinza"), box((0, 0.8, 0), (1.44, 0.04, 0.75), "metal_cinza")] +
    wheel(-0.36, 0.06, 0) + wheel(0.36, 0.06, 0) + wheel(-0.36, 0.84, 0) + wheel(0.36, 0.84, 0) +
    [emit((0.7, 1.45, 0.4), (0.08, 0.04, 0.01), "#ff5a3a", 1.4), box((0.66, 1.45, 0.38), (0.16, 0.1, 0.05), "plastico_preto")],
    FIXO(140), ["pneus"], ["trabalhar_servico"], [stand_worker(0.0, 0.7)], None, 18000,
    monta="parede", descricao="Quatro jogos de pneus slick esquentando a 80 graus antes de ir para o carro.")

add("carrinho_ferramentas_equipe", "Carro de ferramentas da equipe", (1.1, 0.55, 1.15),
    [rbox((0, 0.58, 0), (1.1, 1.0, 0.55), "metal_vermelho", 0.02, c="#b3261e")] +
    [box((0, 0.2 + 0.16 * k, 0.28), (1.0, 0.012, 0.01), "aluminio") for k in range(6)] +
    [box((0, 1.1, 0), (1.12, 0.04, 0.57), "piso_borracha"), cyl((-0.45, 0.04, 0.2), 0.05, 0.05, "plastico_preto", seg=10),
     cyl((0.45, 0.04, 0.2), 0.05, 0.05, "plastico_preto", seg=10), cyl((-0.45, 0.04, -0.2), 0.05, 0.05, "plastico_preto", seg=10),
     cyl((0.45, 0.04, -0.2), 0.05, 0.05, "plastico_preto", seg=10), box((0.2, 1.15, 0), (0.35, 0.06, 0.1), "metal_escuro"),
     box((-0.25, 1.14, 0.05), (0.25, 0.04, 0.12), "plastico_amarelo")],
    MEDIO(160), ["ferramentas"], ["trabalhar_servico"], [stand_worker(0.0, 0.55)], None, 9000,
    monta="chao", descricao="Cada gaveta com as chaves da equipe, na espuma recortada no formato de cada uma.")

add("painel_equipe", "Painel da equipe", (2.4, 0.06, 1.4),
    [box((0, 1.6, 0), (2.4, 1.4, 0.05), "placa_branca", c="#1d2a3a"), emit((0, 2.05, 0.03), (1.9, 0.18, 0.003), "#ffffff", 0.6),
     box((-0.7, 1.4, 0.03), (0.8, 0.5, 0.01), "tinta_branca", "#f4f4ee"), box((0.5, 1.4, 0.03), (1.0, 0.5, 0.01), "tela_desligada")],
    FIXO(25), ["dia_de_pista", "quadro"], [], [stand_client(0.0, 0.5)], None, 3000,
    monta="parede", descricao="Nome da equipe, pilotos do fim de semana e a folha de inscrição do dia de pista.")

add("galao_combustivel", "Tanque de reabastecimento", (0.8, 0.8, 1.6),
    [cyl((0, 0.02, 0), 0.34, 1.2, "metal_amarelo", seg=18), cyl((0, 1.22, 0), 0.2, 0.15, "metal_cinza", seg=14),
     box((0, 0.02, 0), (0.8, 0.04, 0.8), "metal_escuro"), tube([(0.2, 1.3, 0), (0.45, 1.1, 0.2), (0.4, 0.6, 0.35)], [0.03, 0.03, 0.03], "plastico_preto")],
    FIXO(220), ["combustivel"], ["trabalhar_servico"], [stand_worker(0.0, 0.6)], None, 7000, monta="chao",
    descricao="Gasolina de competição; aterrado e com extintor ao lado, como manda o regulamento.")

# =================================================================== AUTÓDROMO · TORRE E CAMAROTE

add("mesa_direcao_prova", "Mesa da direção de prova", (3.6, 0.9, 1.3),
    [rbox((0, 0.74, 0), (3.6, 0.05, 0.9), "madeira_escura", 0.01), box((0, 0.37, 0.15), (3.5, 0.7, 0.5), "mdf_preto")] +
    sum([monitor(x, 0.77, -0.25, 0.5) for x in (-1.35, -0.8, -0.25, 0.3, 0.85, 1.4)], []) +
    [box((-1.0, 0.78, 0.15), (0.4, 0.02, 0.15), "plastico_preto"), box((0.0, 0.78, 0.15), (0.4, 0.02, 0.15), "plastico_preto"),
     box((1.0, 0.78, 0.15), (0.4, 0.02, 0.15), "plastico_preto"), box((0.4, 0.8, 0.25), (0.25, 0.05, 0.2), "plastico_vermelho")] +
    chair_parts(-1.0, 0.85, 180, "couro_preto", "plastico_preto") + chair_parts(0.0, 0.85, 180, "couro_preto", "plastico_preto") +
    chair_parts(1.0, 0.85, 180, "couro_preto", "plastico_preto"),
    FIXO(180), ["direcao_prova", "mesa_trabalho"], ["trabalhar_mesa"], [seat_worker(-1.0, 0.85), seat_worker(0.0, 0.85), seat_worker(1.0, 0.85)],
    None, 60000, monta="chao", descricao="Câmeras de cada curva, rádio com os fiscais de pista e o botão do safety car.")

add("painel_cronometragem", "Telão de cronometragem", (3.2, 0.1, 1.9),
    [box((0, 1.95, 0), (3.2, 1.9, 0.08), "plastico_preto")] +
    [emit((-0.2, 2.7 - 0.16 * k, 0.045), (2.6, 0.1, 0.003), "#ffd36a" if k == 0 else ("#ffffff" if k % 2 else "#9fd8ff"), 1.1) for k in range(10)] +
    [emit((1.35, 2.7 - 0.16 * k, 0.045), (0.3, 0.1, 0.003), "#7cffb2", 1.1) for k in range(10)],
    FIXO(80), ["painel_cronometragem"], [], [stand_client(0.0, 1.2)], None, 38000, monta="parede",
    descricao="Posição, piloto, número de voltas, melhor volta e diferença para o líder.")

add("suporte_bandeiras", "Suporte de bandeiras de sinalização", (0.9, 0.3, 1.5),
    [box((0, 0.04, 0), (0.9, 0.06, 0.3), "metal_escuro")] +
    sum([[cyl((x, 0.06, 0), 0.012, 1.3, "aluminio", seg=6), box((x + 0.17, 1.15, 0), (0.32, 0.24, 0.005), "tecido_cinza", c=c)]
         for x, c in ((-0.35, "#f2c230"), (-0.15, "#2f6b3a"), (0.05, "#b3261e"), (0.25, "#1f5fa8"), (0.4, "#ffffff"))], []),
    LEVE(12, False), ["bandeiras"], [], [], None, 1500, monta="chao",
    descricao="Amarela, verde, vermelha, azul e a quadriculada, prontas para os fiscais de pista.")

add("assento_camarote", "Fila de assentos do camarote", (2.6, 0.7, 1.0),
    [box((0, 0.2, 0.05), (2.6, 0.4, 0.6), "metal_escuro")] +
    sum([[rbox((x, 0.46, 0.05), (0.56, 0.08, 0.5), "couro_preto", 0.03), rbox((x, 0.78, -0.2), (0.56, 0.55, 0.08), "couro_preto", 0.03)]
         for x in (-0.95, -0.32, 0.32, 0.95)], []) + [box((0, 0.98, 0.33), (2.6, 0.03, 0.06), "aluminio")],
    FIXO(120), ["assento", "camarote"], ["assistir_tv", "descansar"],
    [slot((x, 0, 0.1), (x, 0, 0.55), 0, "sentado", 0.46, "cliente") for x in (-0.95, -0.32, 0.32, 0.95)], None, 8000, monta="chao",
    descricao="Couro, porta-copos e a reta principal inteira pelo vidro.")

# =================================================================== ZOOLÓGICO

add("guiche_ingresso", "Guichê de ingressos", (2.0, 0.9, 1.35),
    [rbox((0, 0.55, 0.1), (2.0, 1.1, 0.7), "madeira_clara", 0.02), box((0, 1.12, 0.1), (2.04, 0.04, 0.78), "granito_preto"),
     glass((0, 1.62, 0.38), (1.9, 0.95, 0.02), "#d8ecf2", 0.25), box((0, 1.15, 0.42), (0.35, 0.03, 0.12), "aluminio"),
     box((0, 2.12, 0.38), (2.0, 0.08, 0.05), "metal_escuro")] + monitor(-0.4, 0.76, -0.2, 0.4) +
    [box((0.45, 0.78, -0.2), (0.28, 0.05, 0.22), "plastico_preto"), box((0.45, 0.81, -0.22), (0.12, 0.02, 0.08), "plastico_branco")] +
    chair_parts(0, -0.75, 0, "tecido_grafite", "plastico_preto"),
    FIXO(160), ["bilheteria", "balcao"], ["trabalhar_caixa"], [stand_worker(0.0, -0.75), stand_client(0.0, 0.9)], None, 7000,
    monta="chao", descricao="Inteira, meia-entrada para estudante e idoso; criança até cinco anos não paga.")

add("mapa_parque", "Mapa do parque", (2.0, 0.08, 1.6),
    [box((0, 1.5, 0), (2.0, 1.6, 0.06), "madeira_escura"), box((0, 1.5, 0.035), (1.86, 1.46, 0.005), "tinta_branca", "#e9e4cf"),
     box((-0.5, 1.7, 0.04), (0.6, 0.4, 0.004), "tinta_branca", "#7fa86a"), box((0.4, 1.3, 0.04), (0.7, 0.5, 0.004), "tinta_branca", "#6aa0c8"),
     box((-0.3, 1.1, 0.04), (0.5, 0.3, 0.004), "tinta_branca", "#c8a46a"), box((0.55, 1.9, 0.04), (0.4, 0.25, 0.004), "tinta_branca", "#a8c86a")],
    FIXO(30), ["mapa_parque", "quadro"], [], [stand_client(0.0, 0.6)], None, 1200, monta="parede",
    descricao="Recintos, horários da alimentação dos animais e o caminho até a lanchonete.")

add("expositor_lembrancas", "Expositor de lembranças", (1.4, 0.5, 1.8),
    [box((0, 0.9, -0.2), (1.4, 1.8, 0.05), "madeira_clara")] +
    sum([[box((0, 0.35 + 0.42 * k, 0), (1.36, 0.03, 0.45), "madeira_clara")] +
         [sph((-0.5 + 0.25 * j, 0.47 + 0.42 * k, 0.02), (0.18, 0.2, 0.16), "tecido_bege",
              c=["#b8864e", "#7a7a7a", "#e0c48a", "#4e6b3a", "#c8a46a"][(j + k) % 5]) for j in range(5)] for k in range(4)], []),
    FIXO(60), ["lembrancas", "prateleira"], ["fazer_compras"], [stand_client(0.0, 0.6)], None, 2500, monta="parede",
    descricao="Bichos de pelúcia, bonés e a caneca com a onça-pintada do parque.")

add("mesa_exame_veterinaria", "Mesa de exame veterinário", (1.4, 0.7, 0.95),
    [box((0, 0.88, 0), (1.4, 0.04, 0.7), "inox"), box((0, 0.45, 0), (0.25, 0.86, 0.25), "inox"), box((0, 0.03, 0), (0.7, 0.06, 0.5), "inox"),
     box((0.5, 0.92, 0.2), (0.3, 0.04, 0.2), "plastico_branco"), emit((0.5, 0.945, 0.2), (0.12, 0.003, 0.05), "#7cffb2", 1.0)],
    FIXO(90), ["veterinaria", "mesa_trabalho"], ["trabalhar_servico"], [stand_worker(0.0, -0.6)], None, 8000, monta="chao",
    descricao="Inox com balança embutida; aguenta de jabuti a filhote de anta.")

add("baia_recuperacao", "Baias de recuperação", (1.8, 0.8, 1.7),
    [box((0, 0.85, -0.38), (1.8, 1.7, 0.04), "inox"), box((0, 0.02, 0), (1.8, 0.04, 0.8), "inox"), box((0, 0.85, 0), (1.8, 0.03, 0.8), "inox"),
     box((0, 1.68, 0), (1.8, 0.04, 0.8), "inox"), box((0, 0.85, 0), (0.03, 1.7, 0.8), "inox")] +
    [box((x, 0.44 + 0.83 * k, 0.39), (0.01, 0.78, 0.01), "aluminio") for k in range(2) for x in (-0.8 + 0.1 * i for i in range(17))] +
    [box((-0.45, 0.07, 0.0), (0.7, 0.05, 0.6), "tecido_bege"), box((0.45, 0.9, 0.0), (0.7, 0.05, 0.6), "tecido_verde")],
    FIXO(200), ["baia_animal"], ["trabalhar_servico"], [stand_worker(0.0, 0.7)], None, 6000, monta="parede",
    descricao="Quatro baias de inox com grade, para o animal operado ou recém-chegado passar a quarentena.")

add("bancada_preparo_racao", "Bancada de preparo da alimentação", (2.2, 0.75, 0.95),
    [box((0, 0.88, 0), (2.2, 0.04, 0.75), "inox"), box((0, 0.45, -0.3), (2.1, 0.86, 0.04), "inox"), box((0, 0.15, 0), (2.1, 0.03, 0.7), "inox"),
     box((-0.6, 0.92, 0.05), (0.45, 0.02, 0.3), "plastico_branco"), box((0.1, 0.94, 0.05), (0.4, 0.06, 0.3), "plastico_verde"),
     sph((0.0, 0.99, 0.05), (0.08, 0.08, 0.08), "plastico_vermelho", c="#d9352a"), sph((0.15, 0.99, 0.08), (0.09, 0.08, 0.09), "plastico_amarelo"),
     box((0.7, 0.93, 0.05), (0.4, 0.05, 0.3), "inox"), box((0.7, 0.98, 0.05), (0.3, 0.03, 0.22), "tinta_branca", "#8a3b2a")],
    FIXO(110), ["preparo_racao", "mesa_trabalho"], ["trabalhar_servico"], [stand_worker(-0.4, -0.6), stand_worker(0.5, -0.6)], None, 5000,
    monta="chao", descricao="A dieta de cada recinto pesada e separada em bandejas com o nome do animal.")

add("incubadora", "Incubadora", (0.8, 0.6, 1.25),
    [box((0, 0.4, 0), (0.8, 0.8, 0.6), "metal_cinza"), glass((0, 1.0, 0), (0.75, 0.4, 0.55), "#f4f0d8", 0.35),
     emit((0, 1.19, 0), (0.6, 0.01, 0.4), "#ffcf8a", 0.8), box((0.3, 0.6, 0.31), (0.15, 0.08, 0.01), "plastico_preto"),
     emit((0.3, 0.6, 0.316), (0.1, 0.04, 0.002), "#ff5a3a", 1.2)],
    FIXO(60), ["incubadora"], [], [stand_worker(0.0, 0.5)], None, 9000, monta="chao",
    descricao="Ovos de arara e de jacaré a temperatura constante; o display mostra 37,5 graus.")

# =================================================================== HANGAR

add("plataforma_manutencao", "Plataforma de manutenção", (2.4, 1.4, 3.2),
    [box((0, 2.4, 0), (2.4, 0.06, 1.4), "piso_industrial"), box((0, 3.0, 0.68), (2.4, 0.04, 0.04), "metal_amarelo"),
     box((0, 3.0, -0.68), (2.4, 0.04, 0.04), "metal_amarelo")] +
    [box((x, 1.2, z), (0.06, 2.4, 0.06), "metal_amarelo") for x in (-1.15, 1.15) for z in (-0.65, 0.65)] +
    [box((x, 2.7, z), (0.04, 0.6, 0.04), "metal_amarelo") for x in (-1.15, 0.0, 1.15) for z in (-0.68, 0.68)] +
    [box((-1.6, 0.15 + 0.3 * k, 0), (0.8, 0.04, 0.9), "metal_cinza") for k in range(8)] +
    [cyl((x, 0.0, z), 0.07, 0.08, "plastico_preto", seg=10) for x in (-1.1, 1.1) for z in (-0.6, 0.6)],
    FIXO(450), ["plataforma"], ["trabalhar_servico"], [stand_worker(0.0, 0.9)], None, 25000, monta="chao",
    descricao="Andaime com escada para alcançar o motor e o bordo de ataque da asa.")


def main():
    oe.OUT = OUT
    base_ids = set()
    with open(os.path.join(ROOT, "data", "objects.json"), encoding="utf-8") as fh:
        base_ids |= {o["id"] for o in json.load(fh)}
    for f in os.listdir(os.path.join(ROOT, "data", "objects")):
        if f.endswith(".json") and f != os.path.basename(OUT):
            with open(os.path.join(ROOT, "data", "objects", f), encoding="utf-8") as fh:
                base_ids |= {o["id"] for o in json.load(fh)}
    mats = set()
    for f in ("surfaces.json", "surfaces_interiores.json", "surfaces_servicos.json"):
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
        for vals in (o.get("cores") or {}).values():
            for v in vals:
                assert v.startswith("#") or v in mats, (o["id"], v)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump(OBJ, f, ensure_ascii=False, indent=1)
    print("%d objetos em %s" % (len(OBJ), os.path.relpath(OUT, ROOT)))


if __name__ == "__main__":
    main()
