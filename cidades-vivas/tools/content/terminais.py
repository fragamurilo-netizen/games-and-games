#!/usr/bin/env python3
"""Rodoviária e terminal do aeroporto por dentro.

Gera:
  data/interiors/comodos.terminais.json   saguões, guichês, check-in, raio-x, salas de embarque,
                                          esteira de bagagem, Polícia Federal, sala VIP...
  data/interiors/arranjos.terminais.json  móveis de cada um
  data/world/viagens.json                 viações e companhias aéreas, destinos, preços, tempos
                                          e textos do TerminalService
E acrescenta, sem reformatar, os empregos que faltam em data/jobs.json e os rótulos em
data/world/vida.json.

Rodar: python3 tools/content/terminais.py   (pode rodar de novo: só acrescenta o que falta)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import comercio as cm  # noqa: E402

D, ALL = cm.D, cm.ALL_DAYS

LUZ = [{"obj": ["luminaria_tubo"], "onde": "teto", "grade": 6.0}]
BASE = [{"obj": ["extintor"], "onde": "parede_alta"}, {"obj": ["camera_seguranca"], "onde": "parede_alta", "n": [1, 2]},
        {"obj": ["ar_condicionado"], "onde": "parede_alta", "n": [1, 2], "se": {"clima": ["quente"]}}]

ROOMS = {
    # rodoviária
    "saguao_rodoviaria": [{"obj": ["longarina_aeroporto"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.6, "max": 10},
                          {"obj": ["painel_horarios_onibus"], "onde": "parede", "n": [1, 3]}, {"obj": ["bebedouro"], "onde": "canto"},
                          {"obj": ["vaso_planta_grande"], "onde": "canto", "p": 0.5}],
    "guiche_viacao": [{"chave": "guiche", "obj": ["balcao_passagens"], "onde": "parede", "longe_porta": True},
                      {"obj": ["painel_horarios_onibus"], "onde": "parede"}, {"obj": ["quadro_alvara"], "onde": "parede_alta"}],
    "sala_embarque_rodoviaria": [{"obj": ["portao_embarque"], "onde": "parede", "n": [3, 5]},
                                 {"obj": ["longarina_aeroporto"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.4, "max": 12},
                                 {"obj": ["painel_horarios_onibus"], "onde": "parede"}, {"obj": ["tv_parede"], "onde": "parede_alta"},
                                 {"obj": ["bebedouro"], "onde": "canto"}],
    "guarda_volumes": [{"obj": ["armario_guarda_volumes"], "onde": "parede", "n": [2, 4]}, {"obj": ["balcao_recepcao"], "onde": "parede", "perto_porta": True}],
    "sala_motoristas": [{"obj": ["sofa_2", "sofa_3"], "onde": "parede"}, {"obj": ["mesa_redonda_2", "mesa_cozinha_formica"], "onde": "centro"},
                        {"obj": ["tv_parede"], "onde": "parede_alta"}, {"obj": ["armario_aco"], "onde": "parede", "n": [1, 2]},
                        {"obj": ["garrafa_termica", "cafeteira"], "onde": "sobre"}],
    # aeroporto
    "saguao_aeroporto": [{"obj": ["longarina_aeroporto"], "onde": "fileiras", "eixo": "atravessado", "corredor": 2.0, "max": 16},
                         {"obj": ["painel_voos"], "onde": "parede", "n": [2, 4]}, {"obj": ["carrinho_bagagem"], "onde": "parede", "n": [2, 5]},
                         {"obj": ["vaso_planta_grande"], "onde": "canto", "n": [1, 3]}, {"obj": ["bebedouro"], "onde": "canto"}],
    "saguao_aeroporto_alto": [{"obj": ["painel_voos"], "onde": "parede", "n": [2, 4]},
                              {"obj": ["vaso_planta_grande"], "onde": "canto", "n": [1, 3]}, {"obj": ["bebedouro"], "onde": "canto"}],
    "checkin": [{"chave": "checkin", "obj": ["balcao_checkin"], "onde": "fileiras", "eixo": "atravessado", "corredor": 2.2, "max": 12},
                {"obj": ["painel_voos"], "onde": "parede"}, {"obj": ["carrinho_bagagem"], "onde": "parede", "n": [1, 3]}],
    "inspecao_seguranca": [{"chave": "raio", "obj": ["esteira_raio_x"], "onde": "parede", "n": [1, 3]},
                           {"obj": ["detector_metais"], "onde": "parede", "n": [1, 3]}, {"obj": ["cadeira_espera"], "onde": "parede"}],
    "sala_embarque_aeroporto": [{"obj": ["portao_embarque"], "onde": "parede", "n": [4, 8]},
                                {"obj": ["longarina_aeroporto"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.6, "max": 20},
                                {"obj": ["painel_voos"], "onde": "parede", "n": [1, 2]}, {"obj": ["tv_parede"], "onde": "parede_alta"},
                                {"obj": ["bebedouro"], "onde": "canto"}],
    "restituicao_bagagem": [{"chave": "esteira", "obj": ["esteira_bagagem"], "onde": "centro", "n": [1, 2]},
                            {"obj": ["carrinho_bagagem"], "onde": "parede", "n": [3, 6]}, {"obj": ["painel_voos"], "onde": "parede"}],
    "policia_federal": [{"chave": "mesa", "obj": ["mesa_escritorio"], "onde": "parede", "longe_porta": True},
                        {"obj": ["cadeira_escritorio"], "onde": "frente_de", "frente": "mesa"}, {"obj": ["arquivo"], "onde": "parede", "n": [1, 2]},
                        {"obj": ["cadeira_espera"], "onde": "parede", "n": [1, 2]}, {"obj": ["computador_mesa"], "onde": "sobre", "sobre": "mesa"}],
    "locadora_carros": [{"chave": "balcao", "obj": ["balcao_locadora"], "onde": "parede", "n": [1, 3]}, {"obj": ["cadeira_espera"], "onde": "parede", "n": [1, 2]}],
    "sala_vip": [{"obj": ["sofa_couro"], "onde": "parede", "n": [2, 4]}, {"obj": ["poltrona"], "onde": "parede", "n": [1, 3]},
                 {"obj": ["mesa_centro"], "onde": "centro"}, {"obj": ["buffet_self_service"], "onde": "parede"},
                 {"obj": ["tv_parede"], "onde": "parede_alta"}, {"obj": ["vaso_planta_grande"], "onde": "canto", "n": [1, 2]}],
    "centro_operacoes": [{"obj": ["baia_escritorio"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.2, "max": 10},
                         {"obj": ["tv_parede"], "onde": "parede_alta", "n": [2, 4]}, {"obj": ["rack_servidores"], "onde": "parede"}],
    "mirante": [{"obj": ["longarina_aeroporto"], "onde": "parede", "n": [1, 3]}, {"obj": ["vaso_planta_grande"], "onde": "canto", "n": [1, 2]}],
}
COMODOS = {"_doc": "Cômodos da rodoviária e do terminal do aeroporto (tools/content/terminais.py)."}
ARRANJOS = {"_doc": "Móveis da rodoviária e do terminal do aeroporto (tools/content/terminais.py)."}
def _repeat(rules):
    """Uma peça só com n [a, b]: o furnisher usa cada peça uma vez por regra; "encher" com max repete."""
    out = []
    for r in rules:
        if len(r["obj"]) == 1 and isinstance(r.get("n"), list) and r.get("onde") in ("parede", "centro", "canto"):
            r = dict(r, n="encher", max=r["n"][1])
        out.append(r)
    return out


for k, rules in ROOMS.items():
    rules = _repeat(rules)
    big = k.startswith("saguao") or k in ("checkin", "sala_embarque_aeroporto", "sala_embarque_rodoviaria", "restituicao_bagagem")
    COMODOS[k] = {"min": 5 if big else 3, "janela": "nao" if k in ("guarda_volumes", "inspecao_seguranca", "centro_operacoes") else "sim",
                  "privado": 2 if k in ("sala_motoristas", "policia_federal", "centro_operacoes") else 0, "luz": "#eef6ff"}
    ARRANJOS[k] = rules + LUZ + BASE

CFG = {
    "_doc": "Viagens a partir da rodoviária e do aeroporto (tools/content/terminais.py). Ônibus para outra cidade do mapa leva o "
            "jogador até a praça principal dela; destino fora do mapa é ida e volta (o tempo passa e ele volta ao saguão).",
    "rodoviaria": {
        "empresas": ["Viação Costa Verde", "Expresso Litoral", "Auto Viação Aurora", "Viação Serra Azul", "Expresso Planalto", "Viação Capim-Santo"],
        "preco_km": 0.32, "preco_min": 14, "kmh": 52, "espera_min": 25,
        "partidas": [5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23],
        "fora": [{"nome": "Nova Paulânia", "horas": 5.5, "preco": 118, "dias": 2}, {"nome": "Serra Azul", "horas": 4.0, "preco": 86, "dias": 2},
                 {"nome": "Ribeira do Norte", "horas": 9.0, "preco": 164, "dias": 3}, {"nome": "Planalto Central", "horas": 14.0, "preco": 245, "dias": 4}],
    },
    "aeroporto": {
        "empresas": ["Atlântica Linhas Aéreas", "Aero Litoral", "Serra Azul Linhas Aéreas"],
        "espera_min": 90,
        "partidas": [6, 8, 10, 12, 14, 16, 18, 20, 22],
        "fora": [{"nome": "Planalto Central", "horas": 1.8, "preco": 640, "dias": 3}, {"nome": "Nova Paulânia", "horas": 1.1, "preco": 420, "dias": 3},
                 {"nome": "Ribeira do Norte", "horas": 2.6, "preco": 780, "dias": 4}, {"nome": "Serra Azul", "horas": 0.8, "preco": 360, "dias": 2}],
    },
    "textos": {
        "comprar_onibus": "Passagem comprada: %s, %s, saída às %s. Embarque na plataforma.",
        "comprar_voo": "Check-in feito: voo %s para %s, %s, às %s. Passe pelo raio-x e vá ao portão.",
        "sem_passagem": "Compre a passagem no guichê antes de embarcar.",
        "sem_raio_x": "Passe pela inspeção de segurança antes de ir ao portão.",
        "raio_x_ok": "Bagagem de mão liberada no raio-x.",
        "raio_x_arma": "O raio-x mostra a arma na bagagem. A Polícia Federal apreende tudo e registra a ocorrência.",
        "chegou": "Chegada em %s.",
        "voltou": "Você passou %d dias em %s e está de volta.",
        "sem_dinheiro": "Saldo insuficiente.",
        "painel": "Próximas partidas",
    },
}

JOBS = [
    ["bilheteiro", "Atendente de guichê", "trabalhar_caixa", [5, 23], ALL, 85, "", [18, 60]],
    ["agente_aeroporto", "Agente de aeroporto", "trabalhar_balcao", [5, 23], ALL, 140, "social", [19, 55]],
    ["agente_seguranca_aeroporto", "Agente de proteção da aviação", "trabalhar_servico", [5, 23], ALL, 125, "", [20, 55]],
    ["policial_federal", "Policial federal", "trabalhar_mesa", [0, 24], ALL, 420, "", [23, 60]],
    ["operador_bagagem", "Auxiliar de rampa", "trabalhar_servico", [5, 23], ALL, 95, "", [18, 50]],
    ["atendente_locadora", "Atendente de locadora", "trabalhar_balcao", [6, 23], ALL, 95, "", [18, 55]],
]
VIDA = {"rodoviaria": ["atendente de guichê", "fiscal de plataforma", "faxineira", "segurança"],
        "aeroporto": ["agente de aeroporto", "agente de proteção", "auxiliar de rampa", "policial federal", "atendente de locadora"]}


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
    cm.dump(D("interiors", "comodos.terminais.json"), COMODOS)
    cm.dump(D("interiors", "arranjos.terminais.json"), ARRANJOS)
    cm.dump(D("world", "viagens.json"), CFG)
    n_jobs = cm.append_list(D("jobs.json"), [{"id": j[0], "nome": j[1], "atividade": j[2], "turno": j[3], "dias": j[4], "salario": j[5],
                                               "uniforme": j[6], "idade": j[7]} for j in JOBS])
    with open(D("world", "vida.json"), encoding="utf-8") as f:
        vida_txt = f.read()
    m = cm.re.search(r'\n(\s*)"empregos": \{\n(\s*)"', vida_txt)
    n_vida = cm.insert_block(D("world", "vida.json"), "empregos", VIDA, m.group(2) if m else "    ")
    print("%d cômodos; acrescentados: %d empregos, %d rótulos" % (len(ROOMS), n_jobs, n_vida))


if __name__ == "__main__":
    main()
