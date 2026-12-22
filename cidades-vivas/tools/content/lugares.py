#!/usr/bin/env python3
"""Autódromo, zoológico e hangar do aeroporto por dentro.

Gera:
  data/interiors/comodos.lugares.json   box da equipe, sala de telemetria, hospitalidade, direção de
                                        prova, cronometragem, camarote, bilheteria, loja de
                                        lembranças, clínica veterinária, quarentena, cozinha dos
                                        animais, hangar de manutenção...
  data/interiors/arranjos.lugares.json  móveis de cada um
  data/world/lugares.json               nomes, equipes, calendário de corridas, ingressos, dia de
                                        pista, horários e textos do VenueService
E acrescenta, sem reformatar, os empregos que faltam em data/jobs.json e os rótulos em
data/world/vida.json.

O fio do mapa marca cada lugar como área do mundo.json ("zoologico", "autodromo", "aeroporto")
com a lista "predios": [{"uso": ..., "c": [x, z]}]; o VenuePlan acha o prédio mais perto.

Rodar: python3 tools/content/lugares.py   (pode rodar de novo: só acrescenta o que falta)
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import comercio as cm  # noqa: E402

D, ALL = cm.D, cm.ALL_DAYS

LUZ = [{"obj": ["luminaria_tubo"], "onde": "teto", "grade": 3.5}]
BASE = [{"obj": ["extintor"], "onde": "parede_alta"}, {"obj": ["camera_seguranca"], "onde": "parede_alta", "p": 0.6}]
AR = [{"obj": ["ar_condicionado"], "onde": "parede_alta", "se": {"clima": ["quente"]}}]

ROOMS = {
    # autódromo · boxes
    "box_equipe": [{"chave": "elevador", "obj": ["elevador_automotivo"], "onde": "centro"},
                   {"obj": ["aquecedor_pneus"], "onde": "parede", "n": [1, 2]}, {"obj": ["carrinho_ferramentas_equipe"], "onde": "parede", "n": [1, 2]},
                   {"obj": ["painel_equipe"], "onde": "parede", "longe_porta": True}, {"obj": ["galao_combustivel"], "onde": "canto"},
                   {"obj": ["pilha_pneus"], "onde": "canto", "n": [1, 2]}, {"obj": ["compressor_ar"], "onde": "canto"},
                   {"obj": ["bancada_ferramentas"], "onde": "parede"}, {"obj": ["tv_parede"], "onde": "parede_alta"}],
    "sala_telemetria": [{"obj": ["monitor_telemetria"], "onde": "parede", "n": [1, 3]}, {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 2]},
                        {"obj": ["quadro_branco"], "onde": "parede"}] + AR,
    "sala_equipe": [{"obj": ["sofa_3", "sofa_2"], "onde": "parede"}, {"obj": ["mesa_redonda_2"], "onde": "centro"},
                    {"obj": ["armario_epi"], "onde": "parede", "n": [2, 4]}, {"obj": ["geladeira"], "onde": "canto"},
                    {"obj": ["cafeteira", "garrafa_termica"], "onde": "sobre"}, {"obj": ["tv_parede"], "onde": "parede_alta"}] + AR,
    "hospitalidade": [{"obj": ["sofa_couro"], "onde": "parede", "n": [2, 4]}, {"obj": ["mesa_centro"], "onde": "centro"},
                      {"obj": ["buffet_self_service"], "onde": "parede"}, {"obj": ["balcao_bar"], "onde": "parede"},
                      {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 3]}, {"obj": ["vaso_planta_grande"], "onde": "canto", "n": [1, 2]}] + AR,
    "sala_imprensa": [{"obj": ["cadeira_auditorio"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.0, "max": 8},
                      {"obj": ["mesa_escritorio"], "onde": "parede", "longe_porta": True}, {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 2]},
                      {"obj": ["baia_escritorio"], "onde": "parede", "n": [1, 4]}] + AR,
    # autódromo · torre de controle
    "direcao_prova": [{"chave": "mesa", "obj": ["mesa_direcao_prova"], "onde": "parede"}, {"obj": ["painel_cronometragem"], "onde": "parede"},
                      {"obj": ["tv_parede"], "onde": "parede_alta", "n": [2, 4]}, {"obj": ["suporte_bandeiras"], "onde": "canto"}] + AR,
    "sala_cronometragem": [{"obj": ["monitor_telemetria"], "onde": "parede", "n": [1, 3]}, {"obj": ["painel_cronometragem"], "onde": "parede"},
                           {"obj": ["rack_servidores"], "onde": "canto"}] + AR,
    # aeroporto · torre de controle
    "cabine_controle_aereo": [{"obj": ["monitor_telemetria"], "onde": "parede", "n": [2, 4]}, {"obj": ["mesa_direcao_prova"], "onde": "parede"},
                              {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 2]}] + AR,
    "controle_aproximacao": [{"obj": ["monitor_telemetria"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.2, "max": 6},
                             {"obj": ["painel_cronometragem"], "onde": "parede"}, {"obj": ["rack_servidores"], "onde": "canto"}] + AR,
    "sala_meteorologia": [{"obj": ["monitor_telemetria"], "onde": "parede"}, {"obj": ["arquivo"], "onde": "parede"},
                          {"obj": ["quadro_branco"], "onde": "parede"}] + AR,
    "sala_comissarios": [{"obj": ["mesa_reuniao"], "onde": "centro"}, {"obj": ["tv_parede"], "onde": "parede_alta"},
                         {"obj": ["arquivo"], "onde": "parede"}, {"obj": ["quadro_branco"], "onde": "parede"}] + AR,
    # autódromo · arquibancada
    "circulacao_arquibancada": [{"obj": ["bebedouro"], "onde": "parede", "n": [1, 3]}, {"obj": ["lixeira"], "onde": "parede", "n": [2, 4]},
                                {"obj": ["painel_cronometragem"], "onde": "parede", "p": 0.6}],
    "camarote": [{"obj": ["assento_camarote"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.0, "max": 4},
                 {"obj": ["buffet_self_service"], "onde": "parede"}, {"obj": ["balcao_bar"], "onde": "parede"},
                 {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 2]}] + AR,
    # zoológico e autódromo · entrada
    "bilheteria": [{"chave": "guiche", "obj": ["guiche_ingresso"], "onde": "parede", "longe_porta": True},
                   {"obj": ["guiche_ingresso"], "onde": "parede", "n": [1, 3]}, {"obj": ["catraca"], "onde": "parede", "n": [2, 3]},
                   {"obj": ["mapa_parque"], "onde": "parede"}, {"obj": ["cadeira_espera"], "onde": "parede", "p": 0.5}] + AR,
    "loja_lembrancas": [{"obj": ["expositor_lembrancas"], "onde": "parede", "n": [2, 4]}, {"obj": ["caixa_balcao", "balcao_recepcao"], "onde": "parede", "perto_porta": True},
                        {"obj": ["expositor_lembrancas"], "onde": "centro", "p": 0.7}] + AR,
    # camping
    "recepcao_camping": [{"chave": "guiche", "obj": ["guiche_ingresso"], "onde": "parede", "longe_porta": True},
                         {"obj": ["mapa_parque"], "onde": "parede"}, {"obj": ["freezer_horizontal"], "onde": "parede"},
                         {"obj": ["banco_espera", "cadeira_espera"], "onde": "parede"}, {"obj": ["bebedouro"], "onde": "canto"}],
    # zoológico · clínica veterinária
    "consultorio_veterinario": [{"chave": "mesa", "obj": ["mesa_exame_veterinaria"], "onde": "centro"},
                                {"obj": ["armario_medicamentos"], "onde": "parede"}, {"obj": ["geladeira_vacinas"], "onde": "canto"},
                                {"obj": ["mesa_escritorio"], "onde": "parede"}, {"obj": ["pia_banheiro", "bancada_pia"], "onde": "parede"},
                                {"obj": ["lixeira_hospitalar"], "onde": "canto"}] + AR,
    "centro_cirurgico_veterinario": [{"obj": ["mesa_cirurgica"], "onde": "centro"}, {"obj": ["monitor_sinais"], "onde": "parede"},
                                     {"obj": ["pia_cirurgica"], "onde": "parede"}, {"obj": ["carrinho_emergencia"], "onde": "canto"},
                                     {"obj": ["armario_medicamentos"], "onde": "parede"}, {"obj": ["lixeira_hospitalar"], "onde": "canto"}],
    "quarentena": [{"obj": ["baia_recuperacao"], "onde": "parede", "n": [2, 4]}, {"obj": ["incubadora"], "onde": "parede", "p": 0.7},
                   {"obj": ["tanque"], "onde": "canto"}, {"obj": ["aquario"], "onde": "parede", "p": 0.5}],
    "cozinha_animais": [{"obj": ["bancada_preparo_racao"], "onde": "parede", "n": [1, 3]}, {"obj": ["freezer_horizontal"], "onde": "parede", "n": [1, 2]},
                        {"obj": ["estante_racao"], "onde": "parede", "n": [1, 3]}, {"obj": ["geladeira_duplex", "geladeira"], "onde": "canto"},
                        {"obj": ["bancada_pia"], "onde": "parede"}, {"obj": ["lixeira"], "onde": "canto"}],
    # aeroporto · hangar
    "hangar_manutencao": [{"obj": ["plataforma_manutencao"], "onde": "centro", "n": [1, 3]}, {"obj": ["bancada_ferramentas"], "onde": "parede", "n": [2, 5]},
                          {"obj": ["estante_aco"], "onde": "parede", "n": [2, 5]}, {"obj": ["compressor_ar"], "onde": "canto"},
                          {"obj": ["carrinho_ferramentas_equipe"], "onde": "parede", "n": [1, 3]}, {"obj": ["caixa_ferramentas"], "onde": "parede", "n": [1, 3]}],
    "oficina_componentes": [{"obj": ["bancada_ferramentas"], "onde": "parede", "n": [1, 3]}, {"obj": ["estante_aco"], "onde": "parede", "n": [1, 3]},
                            {"obj": ["bancada_informatica", "bancada_laboratorio"], "onde": "parede"}] + AR,
}

NAO_JANELA = {"box_equipe", "sala_cronometragem", "controle_aproximacao", "centro_cirurgico_veterinario", "quarentena", "cozinha_animais", "hangar_manutencao", "circulacao_arquibancada"}
PRIVADO = {"box_equipe", "cabine_controle_aereo", "controle_aproximacao", "sala_meteorologia", "sala_telemetria", "sala_equipe", "direcao_prova", "sala_cronometragem", "sala_comissarios", "consultorio_veterinario",
           "centro_cirurgico_veterinario", "quarentena", "cozinha_animais", "hangar_manutencao", "oficina_componentes"}


def _repeat(rules):
    """Peça única com n [a, b]: o furnisher não repete a peça numa regra; "encher" com max repete."""
    out = []
    for r in rules:
        if len(r["obj"]) == 1 and isinstance(r.get("n"), list) and r.get("onde") in ("parede", "centro", "canto") and "chave" not in r:
            r = dict(r, n="encher", max=r["n"][1])
        out.append(r)
    return out


COMODOS = {"_doc": "Cômodos do autódromo, do zoológico e do hangar (tools/content/lugares.py)."}
ARRANJOS = {"_doc": "Móveis do autódromo, do zoológico e do hangar (tools/content/lugares.py)."}
for k, rules in ROOMS.items():
    COMODOS[k] = {"min": 6 if k in ("box_equipe", "hangar_manutencao", "camarote") else 3,
                  "janela": "nao" if k in NAO_JANELA else "sim", "privado": 2 if k in PRIVADO else 0,
                  "luz": "#f4f8ff" if k not in ("camarote", "hospitalidade") else "#ffe9c8"}
    ARRANJOS[k] = _repeat(rules) + LUZ + BASE

EQUIPES = ["Aurora Motorsport", "Equipe Serra Azul", "Litoral Competições", "Capim-Santo Racing", "Mendonça Motorsport",
           "Vieira Competições", "Equipe Bragança", "Ribeira Racing", "Paulânia Motorsport", "Cordeiro Competições",
           "Equipe Albuquerque", "Atlântica Motorsport", "Prado Competições", "Equipe Monteverde"]

CFG = {
    "_doc": "Autódromo, zoológico e hangar (tools/content/lugares.py). Áreas do mundo.json com a lista 'predios' "
            "dão o uso de cada prédio; nomes vêm da cidade.",
    "nomes": {"autodromo": "Autódromo Internacional de %s", "zoologico": "Parque Zoológico de %s", "aeroporto": "Aeroporto de %s"},
    "predios": {
        "boxes": "Boxes · %s", "torre_controle": "Torre de Controle · %s", "arquibancada": "Arquibancada Principal · %s",
        "centro_medico": "Centro Médico · %s", "bilheteria": "Bilheteria · %s", "veterinaria": "Hospital Veterinário · %s",
        "terminal": "%s", "hangar": "Hangar de Manutenção · %s",
    },
    "equipes": EQUIPES,
    "autodromo": {
        "ingresso": {"arquibancada": 90, "camarote": 420},
        "dia_de_pista": {"preco": 650, "dias": [2, 3, 4, 5], "horario": [9, 17]},
        "horario": [8, 19],
        "calendario": [
            {"nome": "Campeonato Costa Verde de Turismo", "dias": [6, 0], "largada": 14},
            {"nome": "Fórmula Litoral", "dias": [6], "largada": 11},
            {"nome": "Endurance Três Horas de Porto Aurora", "dias": [0], "largada": 10},
            {"nome": "Copa Aurora de Motovelocidade", "dias": [6, 0], "largada": 9},
        ],
    },
    "camping": {
        "ingresso": {"diaria": 60},
        "horario": [7, 22],
        "trilhas": ["Trilha da Cachoeira · 2,4 km, fácil", "Trilha do Mirante · 5 km, moderada", "Travessia da Serra · 11 km, difícil, sair até as 8h"],
        "regras": "Silêncio das 22h às 7h. Fogueira só nas churrasqueiras.",
    },
    "zoologico": {
        "ingresso": {"inteira": 45, "meia": 22},
        "horario": [9, 17],
        "dias": [2, 3, 4, 5, 6, 0],
        "alimentacao": ["10:00 · Onças-pintadas", "11:30 · Ariranhas", "14:00 · Aves do pantanal", "15:30 · Jacarés"],
    },
    "textos": {
        "ingresso_autodromo": "Ingresso da arquibancada comprado. Hoje: %s.",
        "ingresso_camarote": "Pulseira do camarote. Hoje: %s.",
        "ingresso_zoo": "Ingresso do zoológico. Alimentação dos animais: %s.",
        "ingresso_camping": "Diária paga: pode armar a barraca em qualquer área livre. %s",
        "mapa_trilhas": "Trilhas",
        "sem_evento": "sem corrida hoje; treinos livres e dia de pista",
        "fechado": "Fechado agora · abre às %02dh",
        "fechado_dia": "Fechado hoje",
        "dia_de_pista": "Inscrição feita no dia de pista da %s até as %02dh. Leve o carro até a saída dos boxes.",
        "dia_de_pista_ativo": "Você já está inscrito no dia de pista de hoje.",
        "sem_dia_de_pista": "Dia de pista só de terça a sexta, das %02dh às %02dh.",
        "calendario": "Calendário do autódromo",
        "sem_dinheiro": "Saldo insuficiente.",
        "mapa_parque": "Mapa do parque",
    },
}

JOBS = [
    ["mecanico_corrida", "Mecânico de equipe de corrida", "trabalhar_servico", [7, 19], [2, 3, 4, 5, 6, 0], 180, "", [20, 55]],
    ["engenheiro_pista", "Engenheiro de pista", "trabalhar_mesa", [8, 19], [2, 3, 4, 5, 6, 0], 320, "", [24, 60]],
    ["diretor_prova", "Diretor de prova", "trabalhar_mesa", [8, 18], [5, 6, 0], 380, "social", [30, 66]],
    ["cronometrista", "Cronometrista", "trabalhar_mesa", [8, 18], [5, 6, 0], 160, "", [20, 60]],
    ["fiscal_pista", "Fiscal de pista", "trabalhar_servico", [7, 18], [5, 6, 0], 110, "", [18, 60]],
    ["veterinario", "Médico veterinário", "trabalhar_servico", [7, 17], ALL, 260, "", [24, 64]],
    ["tratador", "Tratador de animais", "trabalhar_servico", [6, 16], ALL, 95, "", [18, 58]],
    ["biologo", "Biólogo", "trabalhar_mesa", [8, 17], [1, 2, 3, 4, 5], 210, "", [23, 64]],
    ["controlador_voo", "Controlador de tráfego aéreo", "trabalhar_mesa", [0, 24], ALL, 520, "social", [22, 55]],
    ["meteorologista", "Meteorologista", "trabalhar_mesa", [6, 18], ALL, 300, "", [24, 64]],
    ["mecanico_aeronaves", "Mecânico de aeronaves", "trabalhar_servico", [0, 24], ALL, 240, "", [20, 60]],
]
VIDA = {"autodromo": ["mecânico de equipe", "engenheiro de pista", "fiscal de pista", "cronometrista"],
        "zoologico": ["tratador", "veterinário", "bióloga", "bilheteira"],
        "hangar": ["mecânico de aeronaves"]}


def main():
    objs = set()
    for f in ["objects.json"] + ["objects/" + x for x in os.listdir(D("objects")) if x.endswith(".json")]:
        objs |= cm.ids_in(D(f))
    for k, rules in ARRANJOS.items():
        if k.startswith("_"):
            continue
        for r in rules:
            for o in r["obj"]:
                assert o in objs, "móvel desconhecido %s em %s" % (o, k)
    cm.dump(D("interiors", "comodos.lugares.json"), COMODOS)
    cm.dump(D("interiors", "arranjos.lugares.json"), ARRANJOS)
    cm.dump(D("world", "lugares.json"), CFG)
    n_jobs = cm.append_list(D("jobs.json"), [{"id": j[0], "nome": j[1], "atividade": j[2], "turno": j[3], "dias": j[4], "salario": j[5],
                                               "uniforme": j[6], "idade": j[7]} for j in JOBS])
    with open(D("world", "vida.json"), encoding="utf-8") as f:
        vida_txt = f.read()
    m = cm.re.search(r'\n(\s*)"empregos": \{\n(\s*)"', vida_txt)
    n_vida = cm.insert_block(D("world", "vida.json"), "empregos", VIDA, m.group(2) if m else "    ")
    print("%d cômodos; acrescentados: %d empregos, %d rótulos" % (len(ROOMS), n_jobs, n_vida))


if __name__ == "__main__":
    main()
