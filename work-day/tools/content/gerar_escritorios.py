#!/usr/bin/env python3
"""Gera as plantas dos escritórios (data/escritorios/*.json), uma por tipo de empresa.

Uso: python3 tools/content/gerar_escritorios.py   (da pasta work-day)
Cada planta tem 1 caractere = 1 m. As salas, paredes de vidro, portas e móveis seguem o formato
descrito no _doc. Rodar de novo sobrescreve os arquivos.
"""
import json
import os

DOC = ("Planta do escritório. 1 caractere = 1 m; x cresce para a direita, z para baixo. Cada letra é uma sala "
       "('salas'). Paredes nascem entre salas diferentes: de vidro se o par estiver em 'vidro', nenhuma se estiver "
       "em 'aberto'. Portas: célula [x, z], lado (n, s, l, o) e largura a partir da célula. Fachada de vidro, menos "
       "nas salas de 'sem_janela'. Móveis: receita de moveis.json, posição [x, z] em metros, giro em graus "
       "(0 = frente para +z), 'id' para os que têm dono, 'mat' troca materiais da receita. Gerado por "
       "tools/content/gerar_escritorios.py.")


def band(spec, w=32):
    """[(letra, largura), ...] -> linha de 32 caracteres."""
    s = "".join(c * n for c, n in spec)
    assert len(s) == w, (spec, len(s))
    return s


def plan(north, depth_n, open_depth, south, depth_s):
    rows = [band(north)] * depth_n + ["O" * 32] * open_depth + [band(south)] * depth_s
    return rows


def ilha(moveis, cx, cz, n_lado, ids, recipe="estacao", pitch=1.5, mat=None, sep=0.4):
    """Ilha de estações frente a frente: n_lado mesas de cada lado, centro (cx, cz)."""
    x0 = cx - pitch * (n_lado - 1) / 2.0
    for side, (dz, rot) in enumerate(((sep, 0), (-sep, 180))):
        for i in range(n_lado):
            if not ids:
                return
            m = {"m": recipe, "id": ids.pop(0), "p": [round(x0 + i * pitch, 2), round(cz + dz, 2)], "r": rot}
            if mat:
                m["mat"] = mat
            moveis.append(m)


def desk_ids(n, prefix="mesa_"):
    return [f"{prefix}{i + 1}" for i in range(n)]


def agencia():
    rows = plan([("C", 10), ("M", 10), ("T", 5), ("B", 7)], 7, 11,
                [("R", 12), ("L", 10), ("K", 10)], 7)
    zs = 18  # primeira linha das salas de baixo
    mv = []
    ids = desk_ids(24)
    for cz in (10.0, 14.6):
        for cx in (4.6, 10.6, 16.6):
            ilha(mv, cx, cz, 2 if False else 2, ids)
    mv += [
        {"m": "luminaria_pendente", "p": [4.6, 10.0], "r": 0}, {"m": "luminaria_pendente", "p": [10.6, 10.0], "r": 0},
        {"m": "luminaria_pendente", "p": [16.6, 10.0], "r": 0}, {"m": "luminaria_pendente", "p": [4.6, 14.6], "r": 0},
        {"m": "luminaria_pendente", "p": [10.6, 14.6], "r": 0}, {"m": "luminaria_pendente", "p": [16.6, 14.6], "r": 0},
        {"m": "coluna", "p": [7.6, 12.3], "r": 0}, {"m": "coluna", "p": [13.6, 12.3], "r": 0}, {"m": "coluna", "p": [19.6, 12.3], "r": 0},
        {"m": "impressora", "p": [24.6, 7.6], "r": 0}, {"m": "bebedouro", "p": [26.2, 7.4], "r": 0},
        {"m": "armario_baixo", "p": [31.55, 9.6], "r": 270}, {"m": "armario_baixo", "p": [31.55, 11.6], "r": 270},
        {"m": "quadro_branco_pe", "p": [24.0, 13.2], "r": 0},
        {"m": "sofa", "p": [28.2, 16.4], "r": 180, "mat": {"estofado": "tecido_mostarda_sofa"}},
        {"m": "poltrona", "p": [26.2, 14.8], "r": 90}, {"m": "mesa_centro", "p": [28.2, 15.1], "r": 0},
        {"m": "planta_alta", "p": [0.5, 7.5], "r": 0}, {"m": "planta_alta", "p": [31.5, 7.5], "r": 0},
        {"m": "planta_alta", "p": [21.5, 17.4], "r": 0}, {"m": "planta_alta", "p": [0.5, 17.4], "r": 0},
        # sala do chefe
        {"m": "mesa_diretor", "id": "mesa_chefe", "p": [5.0, 2.6], "r": 180},
        {"m": "estante", "p": [5.0, 0.25], "r": 0}, {"m": "sofa", "p": [0.55, 4.6], "r": 90},
        {"m": "mesa_centro", "p": [1.7, 4.6], "r": 90}, {"m": "poltrona", "p": [2.9, 4.6], "r": 270},
        {"m": "frigobar", "p": [9.5, 0.4], "r": 0}, {"m": "planta_alta", "p": [8.8, 0.5], "r": 0},
        {"m": "planta_alta", "p": [0.5, 0.5], "r": 0},
        {"m": "tapete", "p": [5.0, 3.6], "r": 0, "tam": [3.2, 2.2], "mat": {"tapete": "tapete_chefe"}},
        {"m": "quadro_parede", "p": [9.93, 3.4], "r": 270},
        # reunião
        {"m": "mesa_reuniao", "p": [15.0, 3.5], "r": 0}, {"m": "tv_parede", "p": [15.0, 0.08], "r": 0},
        {"m": "quadro_branco", "p": [19.92, 3.4], "r": 270}, {"m": "aparador", "p": [10.3, 3.4], "r": 90},
        {"m": "planta_alta", "p": [19.4, 0.5], "r": 0},
        # TI
        {"m": "rack", "p": [20.5, 0.55], "r": 0}, {"m": "rack", "p": [21.3, 0.55], "r": 0},
        {"m": "estacao", "id": "mesa_ti", "p": [23.0, 3.6], "r": 0},
        {"m": "arquivo", "p": [24.6, 1.4], "r": 270}, {"m": "arquivo", "p": [24.6, 2.2], "r": 270},
        # banheiro
        {"m": "bancada_pia", "p": [27.4, 0.33], "r": 0}, {"m": "cabine", "p": [30.55, 1.0], "r": 270},
        {"m": "cabine", "p": [30.55, 2.5], "r": 270}, {"m": "cabine", "p": [30.55, 4.0], "r": 270},
        # recepção
        {"m": "balcao_recepcao", "id": "recepcao", "p": [6.0, zs + 2.2], "r": 180},
        {"m": "logo_parede", "p": [11.92, zs + 3.5], "r": 270},
        {"m": "sofa", "p": [1.5, zs + 5.4], "r": 0}, {"m": "mesa_centro", "p": [1.5, zs + 4.3], "r": 0},
        {"m": "planta_alta", "p": [11.4, zs + 6.4], "r": 0},
        {"m": "tapete", "p": [6.0, zs + 4.5], "r": 0, "tam": [3.0, 2.0], "mat": {"tapete": "tapete_recepcao"}},
        # lounge
        {"m": "sofa", "p": [14.8, zs + 1.8], "r": 180}, {"m": "poltrona", "p": [12.9, zs + 3.4], "r": 90},
        {"m": "mesa_centro", "p": [14.8, zs + 3.2], "r": 0}, {"m": "tv_parede", "p": [14.8, zs + 6.92], "r": 180},
        {"m": "rack_tv", "p": [14.8, zs + 6.7], "r": 180}, {"m": "sinuca", "p": [19.2, zs + 3.4], "r": 90},
        {"m": "puff", "p": [16.6, zs + 4.4], "r": 0},
        {"m": "tapete", "p": [14.8, zs + 3.2], "r": 0, "tam": [3.4, 2.6], "mat": {"tapete": "tapete_lounge"}},
        # copa
        {"m": "bancada_copa", "p": [26.6, zs + 6.65], "r": 180}, {"m": "geladeira", "p": [30.6, zs + 6.55], "r": 180},
        {"m": "mesa_redonda", "p": [25.0, zs + 3.2], "r": 0}, {"m": "mesa_redonda", "p": [28.6, zs + 3.2], "r": 0},
        {"m": "planta_alta", "p": [22.5, zs + 6.5], "r": 0},
    ]
    return {
        "_doc": DOC, "andar": 11, "pe_direito": 3.0, "planta": rows,
        "salas": {
            "C": {"nome": "Sala do chefe", "piso": "taco_nogueira", "parede": "tinta_grafite_suave", "luz": "#ffe2bc"},
            "M": {"nome": "Sala de reunião", "piso": "carpete_reuniao", "parede": "tinta_gelo", "luz": "#fff2e0"},
            "T": {"nome": "Servidor", "piso": "piso_elevado", "parede": "tinta_cinza", "luz": "#e8f0ff"},
            "B": {"nome": "Banheiro", "piso": "porcelanato_banheiro", "parede": "azulejo_banheiro", "luz": "#f4f7ff"},
            "O": {"nome": "Open space", "piso": "carpete_escritorio", "parede": "tinta_gelo", "luz": "#fff4e6"},
            "R": {"nome": "Recepção", "piso": "porcelanato_claro", "parede": "ripado_madeira", "luz": "#ffe8c8"},
            "L": {"nome": "Lounge", "piso": "laminado_carvalho", "parede": "tinta_verde_musgo", "luz": "#ffdcb0"},
            "K": {"nome": "Copa", "piso": "ladrilho_copa", "parede": "tinta_gelo", "luz": "#fff6ea"},
        },
        "vidro": [["C", "O"], ["M", "O"], ["L", "O"]], "aberto": [["R", "O"]], "sem_janela": ["B", "T"],
        "portas": [
            {"c": [4, 6], "lado": "s", "larg": 1.0}, {"c": [15, 6], "lado": "s", "larg": 1.0},
            {"c": [22, 6], "lado": "s", "larg": 1.0}, {"c": [28, 6], "lado": "s", "larg": 1.0},
            {"c": [16, zs], "lado": "n", "larg": 2.0}, {"c": [26, zs], "lado": "n", "larg": 2.0},
            {"c": [5, zs + 6], "lado": "s", "larg": 2.0, "entrada": True},
        ],
        "moveis": mv,
    }


def advocacia():
    # sócios em salas fechadas no norte, biblioteca e arquivo, open space menor e mais formal
    rows = plan([("P", 6), ("Q", 6), ("U", 6), ("C", 9), ("B", 5)], 7, 10,
                [("R", 10), ("M", 10), ("K", 6), ("A", 6)], 7)
    zs = 17
    mv = []
    for cx, rid in ((3.0, "mesa_socio_1"), (9.0, "mesa_socio_2"), (15.0, "mesa_socio_3")):
        mv += [{"m": "mesa_diretor", "id": rid, "p": [cx, 2.4], "r": 180,
                "mat": {"tampo": "madeira_escura", "pe": "madeira_escura", "visita": "couro_preto"}},
               {"m": "estante", "p": [cx, 0.25], "r": 0}, {"m": "planta_alta", "p": [cx + 2.4, 0.5], "r": 0},
               {"m": "arquivo", "p": [cx - 2.6, 4.8], "r": 90}]
    mv += [
        {"m": "mesa_diretor", "id": "mesa_chefe", "p": [22.5, 2.6], "r": 180,
         "mat": {"tampo": "madeira_escura", "pe": "madeira_escura"}},
        {"m": "estante", "p": [21.0, 0.25], "r": 0}, {"m": "estante", "p": [24.0, 0.25], "r": 0},
        {"m": "sofa", "p": [18.55, 4.5], "r": 90, "mat": {"estofado": "couro_preto"}},
        {"m": "poltrona", "p": [20.8, 4.5], "r": 270, "mat": {"estofado": "couro_preto"}},
        {"m": "mesa_centro", "p": [19.7, 4.5], "r": 90}, {"m": "frigobar", "p": [26.5, 0.4], "r": 0},
        {"m": "tapete", "p": [22.5, 3.6], "r": 0, "tam": [3.2, 2.2], "mat": {"tapete": "tapete_vinho"}},
        {"m": "quadro_parede", "p": [26.93, 3.4], "r": 270},
        {"m": "bancada_pia", "p": [29.5, 0.33], "r": 0, "larg": 1.6},
        {"m": "cabine", "p": [30.55, 2.0], "r": 270}, {"m": "cabine", "p": [30.55, 3.5], "r": 270},
    ]
    ids = desk_ids(18)
    mat_adv = {"tampo": "madeira_escura", "biombo": "tecido_vinho_escuro", "cadeira": "couro_preto"}
    for cz in (9.8, 14.0):
        for cx in (4.5, 10.5, 16.5, 22.5):
            ilha(mv, cx, cz, 1, ids, mat=mat_adv, sep=0.4)
    # duas mesas vagas para quem você contratar ou criar no editor
    ilha(mv, 28.0, 14.6, 1, ids, mat=mat_adv, sep=0.4)
    mv += [
        {"m": "estante", "p": [27.5, 7.25], "r": 0}, {"m": "estante", "p": [29.5, 7.25], "r": 0},
        {"m": "estante", "p": [31.75, 9.5], "r": 270}, {"m": "estante", "p": [31.75, 11.5], "r": 270},
        {"m": "impressora", "p": [31.4, 14.4], "r": 270}, {"m": "bebedouro", "p": [30.2, 16.4], "r": 180},
        {"m": "planta_alta", "p": [0.5, 7.5], "r": 0}, {"m": "planta_alta", "p": [25.6, 7.5], "r": 0},
        # recepção
        {"m": "balcao_recepcao", "id": "recepcao", "p": [5.0, zs + 2.2], "r": 180, "mat": {"corpo": "marmore_branco"}},
        {"m": "logo_parede", "p": [9.92, zs + 3.5], "r": 270}, {"m": "sofa", "p": [1.5, zs + 5.4], "r": 0, "mat": {"estofado": "couro_preto"}},
        {"m": "planta_alta", "p": [9.4, zs + 6.4], "r": 0},
        {"m": "tapete", "p": [5.0, zs + 4.5], "r": 0, "tam": [3.0, 2.0], "mat": {"tapete": "tapete_vinho"}},
        # sala de reunião grande
        {"m": "mesa_reuniao", "p": [15.0, zs + 3.6], "r": 0, "mat": {"tampo": "madeira_escura", "cadeira": "couro_preto"}},
        {"m": "tv_parede", "p": [15.0, zs + 6.92], "r": 180}, {"m": "aparador", "p": [10.3, zs + 3.5], "r": 90},
        # copa
        {"m": "bancada_copa", "p": [22.6, zs + 6.65], "r": 180, "larg": 2.6},
        {"m": "mesa_redonda", "p": [23.0, zs + 3.0], "r": 0},
        # arquivo e biblioteca
        {"m": "estante", "p": [29.0, zs + 6.75], "r": 180}, {"m": "arquivo", "p": [31.65, zs + 2.0], "r": 270},
        {"m": "arquivo", "p": [31.65, zs + 2.8], "r": 270}, {"m": "arquivo", "p": [31.65, zs + 3.6], "r": 270},
        {"m": "poltrona", "p": [28.0, zs + 3.0], "r": 90, "mat": {"estofado": "couro_preto"}},
    ]
    return {
        "_doc": DOC, "andar": 18, "pe_direito": 3.1, "planta": rows,
        "salas": {
            "P": {"nome": "Sala de sócio", "piso": "carpete_vinho", "parede": "lambri", "luz": "#ffe0b8"},
            "Q": {"nome": "Sala de sócio", "piso": "carpete_vinho", "parede": "lambri", "luz": "#ffe0b8"},
            "U": {"nome": "Sala de sócio", "piso": "carpete_vinho", "parede": "lambri", "luz": "#ffe0b8"},
            "C": {"nome": "Sala do sócio-diretor", "piso": "taco_nogueira", "parede": "lambri", "luz": "#ffdcb0"},
            "B": {"nome": "Banheiro", "piso": "porcelanato_banheiro", "parede": "marmore_travertino", "luz": "#f6f4ef"},
            "O": {"nome": "Salão dos associados", "piso": "carpete_vinho", "parede": "tinta_off_white", "luz": "#fff0dc"},
            "R": {"nome": "Recepção", "piso": "marmore_branco", "parede": "lambri", "luz": "#ffe4c0"},
            "M": {"nome": "Sala de reunião", "piso": "taco_nogueira", "parede": "tinta_off_white", "luz": "#fff0dc"},
            "K": {"nome": "Copa", "piso": "porcelanato_claro", "parede": "tinta_off_white", "luz": "#fff6ea"},
            "A": {"nome": "Biblioteca e arquivo", "piso": "taco_nogueira", "parede": "lambri", "luz": "#ffe0b8"},
        },
        "vidro": [["P", "O"], ["Q", "O"], ["U", "O"], ["M", "O"]], "aberto": [["R", "O"]], "sem_janela": ["B"],
        "portas": [
            {"c": [3, 6], "lado": "s", "larg": 1.0}, {"c": [9, 6], "lado": "s", "larg": 1.0},
            {"c": [15, 6], "lado": "s", "larg": 1.0}, {"c": [22, 6], "lado": "s", "larg": 1.0},
            {"c": [29, 6], "lado": "s", "larg": 1.0}, {"c": [14, zs], "lado": "n", "larg": 1.0},
            {"c": [22, zs], "lado": "n", "larg": 1.0}, {"c": [28, zs], "lado": "n", "larg": 1.0},
            {"c": [4, zs + 6], "lado": "s", "larg": 2.0, "entrada": True},
        ],
        "moveis": mv,
    }


def atendimento():
    rows = plan([("C", 8), ("M", 10), ("T", 5), ("B", 9)], 7, 12,
                [("R", 8), ("L", 10), ("K", 14)], 6)
    zs = 19
    mv = []
    ids = desk_ids(32, "baia_")
    for cz in (9.6, 13.0, 16.4):
        ilha(mv, 9.5, cz, 6, ids, recipe="baia", pitch=1.2, sep=0.36)
    mv += [
        {"m": "estacao", "id": "mesa_supervisor", "p": [21.0, 12.6], "r": 270, "mat": {"tampo": "mesa_carvalho"}},
        {"m": "estacao", "id": "mesa_supervisor_2", "p": [21.0, 14.2], "r": 270, "mat": {"tampo": "mesa_carvalho"}},
        {"m": "tv_parede", "p": [31.92, 12.0], "r": 270}, {"m": "tv_parede", "p": [31.92, 15.0], "r": 270},
        {"m": "quadro_branco_pe", "p": [27.0, 8.0], "r": 0}, {"m": "impressora", "p": [24.5, 7.6], "r": 0},
        {"m": "bebedouro", "p": [26.0, 17.6], "r": 180}, {"m": "bebedouro", "p": [1.0, 7.5], "r": 0},
        {"m": "armario_baixo", "p": [31.55, 9.2], "r": 270},
        {"m": "coluna", "p": [16.0, 11.3], "r": 0}, {"m": "coluna", "p": [16.0, 14.7], "r": 0},
        {"m": "planta_alta", "p": [31.4, 17.6], "r": 0},
        # chefe
        {"m": "mesa_diretor", "id": "mesa_chefe", "p": [4.0, 2.6], "r": 180},
        {"m": "estante", "p": [4.0, 0.25], "r": 0}, {"m": "sofa", "p": [0.55, 4.7], "r": 90},
        {"m": "planta_alta", "p": [7.5, 0.5], "r": 0},
        # treinamento
        {"m": "mesa_reuniao", "p": [13.0, 3.5], "r": 0}, {"m": "tv_parede", "p": [13.0, 0.08], "r": 0},
        {"m": "quadro_branco", "p": [17.92, 3.4], "r": 270},
        # TI
        {"m": "rack", "p": [18.5, 0.55], "r": 0}, {"m": "estacao", "id": "mesa_ti", "p": [21.0, 3.6], "r": 0},
        # banheiros
        {"m": "bancada_pia", "p": [26.0, 0.33], "r": 0}, {"m": "cabine", "p": [30.55, 1.0], "r": 270},
        {"m": "cabine", "p": [30.55, 2.5], "r": 270}, {"m": "cabine", "p": [30.55, 4.0], "r": 270},
        # recepção
        {"m": "balcao_recepcao", "id": "recepcao", "p": [4.0, zs + 2.0], "r": 180},
        {"m": "logo_parede", "p": [7.92, zs + 3.0], "r": 270},
        # descanso
        {"m": "sofa", "p": [11.0, zs + 1.0], "r": 180, "mat": {"estofado": "tecido_azul_petroleo"}},
        {"m": "sofa", "p": [15.0, zs + 1.0], "r": 180, "mat": {"estofado": "tecido_azul_petroleo"}},
        {"m": "puff", "p": [11.0, zs + 3.0], "r": 0}, {"m": "puff", "p": [13.0, zs + 3.4], "r": 0},
        {"m": "tv_parede", "p": [13.0, zs + 5.92], "r": 180},
        # refeitório
        {"m": "bancada_copa", "p": [27.5, zs + 5.65], "r": 180}, {"m": "geladeira", "p": [31.0, zs + 5.55], "r": 180},
        {"m": "geladeira", "p": [23.6, zs + 5.55], "r": 180},
        {"m": "mesa_redonda", "p": [21.0, zs + 2.4], "r": 0}, {"m": "mesa_redonda", "p": [24.2, zs + 2.4], "r": 0},
        {"m": "mesa_redonda", "p": [27.4, zs + 2.4], "r": 0}, {"m": "mesa_redonda", "p": [30.4, zs + 2.4], "r": 0},
    ]
    return {
        "_doc": DOC, "andar": 4, "pe_direito": 2.8, "planta": rows,
        "salas": {
            "C": {"nome": "Sala do chefe", "piso": "piso_vinilico", "parede": "tinta_cinza_claro", "luz": "#fff0dc"},
            "M": {"nome": "Sala de treinamento", "piso": "piso_vinilico", "parede": "tinta_cinza_claro", "luz": "#f4f8ff"},
            "T": {"nome": "Servidor", "piso": "piso_elevado", "parede": "tinta_cinza", "luz": "#e8f0ff"},
            "B": {"nome": "Banheiros", "piso": "ceramica_cinza", "parede": "azulejo_branco", "luz": "#f4f7ff"},
            "O": {"nome": "Salão de atendimento", "piso": "piso_vinilico", "parede": "tinta_azul_claro", "luz": "#f2f6ff"},
            "R": {"nome": "Recepção", "piso": "ceramica_cinza", "parede": "tinta_cinza_claro", "luz": "#fff4e6"},
            "L": {"nome": "Sala de descanso", "piso": "laminado_claro", "parede": "tinta_menta", "luz": "#ffe8c8"},
            "K": {"nome": "Refeitório", "piso": "ceramica_cinza", "parede": "tinta_off_white", "luz": "#fff6ea"},
        },
        "vidro": [["C", "O"], ["M", "O"]], "aberto": [["R", "O"]], "sem_janela": ["B", "T", "M"],
        "portas": [
            {"c": [3, 6], "lado": "s", "larg": 1.0}, {"c": [13, 6], "lado": "s", "larg": 1.0},
            {"c": [20, 6], "lado": "s", "larg": 1.0}, {"c": [26, 6], "lado": "s", "larg": 2.0},
            {"c": [12, zs], "lado": "n", "larg": 2.0}, {"c": [24, zs], "lado": "n", "larg": 2.0},
            {"c": [3, zs + 5], "lado": "s", "larg": 2.0, "entrada": True},
        ],
        "moveis": mv,
    }


def service_wing(d):
    """Acrescenta 5 m a leste sem deslocar entrada, postos ou mobília já existentes."""
    rows = d["planta"]
    x = len(rows[0])
    z_bath = next(i for i, row in enumerate(rows) if row[-1] == "O")
    z_hr = next(i for i in range(z_bath, len(rows)) if rows[i][-1] != "O")
    assert z_bath >= 5 and len(rows) - z_hr >= 6
    # A fachada leste agora fica 5 m adiante. Os televisores seguem a parede,
    # mantendo o corredor livre e a seleção sobre a tela.
    for item in d["moveis"]:
        if item["m"] == "tv_parede" and item["p"][0] == x - 0.08:
            item["p"][0] += 5
    d["planta"] = [r + ("J" if i < z_bath else "O" if i < z_hr else "H") * 5 for i, r in enumerate(rows)]
    bathroom = d["salas"]["B"]
    bathroom["navegacao"] = "banheiro"
    bathroom["nome"] = "Banheiro 1"
    d["salas"]["J"] = {**bathroom, "nome": "Banheiro 2"}
    d["salas"]["H"] = {"nome": "Recursos Humanos", "piso": "carpete_reuniao", "parede": "tinta_gelo",
                           "luz": "#fff2e4", "navegacao": "rh"}
    d["sem_janela"].extend(["J", "H"])
    # Na advocacia, a porta antiga de B desembocava dentro de uma estante.
    # Move o vão para o corredor já livre, sem deslocar os móveis existentes.
    if rows[0].startswith("P"):
        for door in d["portas"]:
            if door["c"] == [29, z_bath - 1] and door["lado"] == "s":
                door["c"] = [x - 1, z_bath - 1]
                break
    d["portas"].extend([
        {"c": [x + 2, z_bath - 1], "lado": "s", "larg": 1.0},
        {"c": [x + 2, z_hr], "lado": "n", "larg": 1.0},
    ])
    d["moveis"].extend([
        {"m": "bancada_pia", "p": [x + 2.5, 0.35], "r": 0},
        {"m": "cabine", "p": [x + 0.92, 2.05], "r": 90},
        {"m": "cabine", "p": [x + 0.92, 4.05], "r": 90},
        {"m": "balcao_rh", "p": [x + 2.5, z_hr + 3.7], "r": 0},
        {"m": "arquivo", "p": [x + 0.45, z_hr + 4.75], "r": 90},
        {"m": "arquivo", "p": [x + 1.25, z_hr + 5.40], "r": 180},
        {"m": "poltrona", "p": [x + 4.42, z_hr + 1.25], "r": 270},
        {"m": "planta_alta", "p": [x + 4.42, z_hr + 4.95], "r": 0},
    ])
    return d


# Áreas de convivência no salão: árvore com banco, canto de jogos, puffs e canteiros. Só peças que
# não fecham porta nem corredor (conferido por --tool=zoeira_test e pelos testes de rota).
CONVIVENCIA = {
    "agencia": [
        {"m": "tapete", "p": [28.0, 15.2], "r": 0, "tam": [5.0, 3.4], "mat": {"tapete": "tapete_lounge"}},
        {"m": "arvore", "p": [23.3, 10.6], "r": 0},
        {"m": "jardineira", "p": [23.7, 17.6], "r": 0},
        {"m": "planta_alta", "p": [30.7, 16.6], "r": 0},
        {"m": "fliperama", "p": [30.0, 7.5], "r": 0},
        {"m": "fliperama", "p": [30.75, 7.5], "r": 0},
        {"m": "cesta", "p": [36.3, 10.6], "r": 270},
        {"m": "tapete", "p": [34.4, 10.6], "r": 0, "tam": [4.4, 3.6], "mat": {"tapete": "tapete_quadra"}},
        {"m": "puff", "p": [33.2, 13.6], "r": 0, "mat": {"estofado": "tecido_azul_petroleo"}},
        {"m": "puff", "p": [34.1, 14.3], "r": 0},
        {"m": "planta_alta", "p": [36.4, 17.4], "r": 0},
        {"m": "jardineira", "p": [36.6, 14.4], "r": 90},
        {"m": "arvore", "p": [9.7, 23.1], "r": 0},
    ],
    "advocacia": [
        {"m": "arvore", "p": [34.6, 10.6], "r": 0},
        {"m": "tapete", "p": [34.6, 14.0], "r": 0, "tam": [4.0, 3.0], "mat": {"tapete": "tapete_chefe"}},
        {"m": "sofa", "p": [36.4, 14.0], "r": 270},
        {"m": "mesa_centro", "p": [34.8, 14.0], "r": 90},
        {"m": "poltrona", "p": [33.2, 14.0], "r": 90},
        {"m": "planta_alta", "p": [36.4, 16.4], "r": 0},
        {"m": "jardineira", "p": [36.6, 8.6], "r": 90},
        {"m": "jardineira", "p": [25.6, 12.0], "r": 90},
        {"m": "arvore", "p": [7.9, 22.3], "r": 0},
    ],
    "atendimento": [
        {"m": "arvore", "p": [24.6, 12.4], "r": 0},
        {"m": "fliperama", "p": [29.8, 7.5], "r": 0},
        {"m": "fliperama", "p": [30.55, 7.5], "r": 0},
        {"m": "cesta", "p": [36.3, 8.9], "r": 270},
        {"m": "tapete", "p": [34.6, 9.0], "r": 0, "tam": [4.0, 3.2], "mat": {"tapete": "tapete_quadra"}},
        {"m": "tapete", "p": [31.0, 14.0], "r": 0, "tam": [5.4, 3.6], "mat": {"tapete": "tapete_lounge"}},
        {"m": "poltrona", "p": [29.2, 13.2], "r": 90},
        {"m": "poltrona", "p": [29.2, 14.8], "r": 90},
        {"m": "puff", "p": [31.6, 12.9], "r": 0},
        {"m": "puff", "p": [32.4, 15.0], "r": 0, "mat": {"estofado": "tecido_azul_petroleo"}},
        {"m": "mesa_centro", "p": [30.8, 14.0], "r": 90},
        {"m": "jardineira", "p": [22.0, 17.7], "r": 0},
        {"m": "planta_alta", "p": [36.4, 17.4], "r": 0},
    ],
}


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "..", "data", "escritorios")
    os.makedirs(out, exist_ok=True)
    for name, fn in (("agencia", agencia), ("advocacia", advocacia), ("atendimento", atendimento)):
        d = service_wing(fn())
        d["identidade"] = name
        d["moveis"].extend(CONVIVENCIA[name])
        with open(os.path.join(out, name + ".json"), "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, indent=1)
        n_desks = sum(1 for m in d["moveis"] if m.get("id", "").startswith(("mesa_", "baia_")))
        print(f"{name}: {len(d['planta'][0])}x{len(d['planta'])} m, {len(d['moveis'])} móveis, {n_desks} postos")


if __name__ == "__main__":
    main()
