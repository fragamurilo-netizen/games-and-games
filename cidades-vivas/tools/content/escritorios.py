#!/usr/bin/env python3
"""Prédios de escritórios do centro: cada andar é uma empresa de verdade.

Gera:
  data/interiors/comodos.escritorios.json   salões e salas por setor (call center, advocacia, TI...)
  data/interiors/arranjos.escritorios.json  móveis de cada um (e o elevador do hall)
  data/world/escritorios.json               como o OfficePlan escolhe o nome do prédio e a empresa
                                            de cada andar (setores, pesos, andares, nomes), a planta
                                            do andar de cada setor, horário, empregos e o que a
                                            recepção faz pelo jogador (OfficeService)
  data/life/carreiras/{call_center,escritorio,advocacia}.json  tarefas das vagas do jogador
E acrescenta, sem reformatar, o que falta em data/jobs.json, data/world/vida.json e
data/life/carreiras.json.

Rodar: python3 tools/content/escritorios.py   (pode rodar de novo: só acrescenta o que falta)
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import comercio as cm  # noqa: E402

D, WORKDAYS, WEEK = cm.D, cm.WORKDAYS, cm.WEEK

LUZ = [{"obj": ["luminaria_tubo"], "onde": "teto", "grade": 2.6}]
BASE = [
    {"obj": ["extintor"], "onde": "parede_alta"},
    {"obj": ["ar_condicionado"], "onde": "parede_alta", "n": [1, 3], "se": {"clima": ["quente"]}},
    {"obj": ["camera_seguranca"], "onde": "parede_alta", "p": 0.7},
    {"obj": ["vaso_planta_grande", "planta_vaso"], "onde": "canto", "n": [1, 3]},
    {"obj": ["persiana"], "onde": "janela"},
]
RECEPCAO = {"chave": "recepcao", "obj": ["balcao_recepcao_empresa"], "onde": "parede", "perto_porta": True}

# ------------------------------------------------------------------ cômodos novos

COMODOS = {
    "_doc": "Salões e salas dos andares de escritório (tools/content/escritorios.py).",
}
SALOES = {
    # salão do andar por setor: regras do mobiliador
    "secretaria_juridica": [RECEPCAO, {"obj": ["baia_escritorio"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.2, "max": 10},
                            {"obj": ["estante_processos"], "onde": "parede", "n": [2, 5]}, {"obj": ["copiadora"], "onde": "parede"},
                            {"obj": ["cadeira_espera"], "onde": "parede", "perto_porta": True, "n": [2, 3]},
                            {"obj": ["quadro_formatura", "quadro_paisagem"], "onde": "parede_alta", "n": [1, 3]}],
    "open_space_contabil": [RECEPCAO, {"obj": ["baia_escritorio"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.2, "max": 20},
                            {"obj": ["arquivo"], "onde": "parede", "n": [3, 6]}, {"obj": ["estante_aco"], "onde": "parede", "n": [1, 2]},
                            {"obj": ["copiadora"], "onde": "parede"}, {"obj": ["quadro_branco"], "onde": "parede", "p": 0.6},
                            {"obj": ["calendario_parede"], "onde": "parede_alta"}],
    "atendimento_seguros": [RECEPCAO, {"obj": ["mesa_atendimento"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 8},
                            {"obj": ["cadeira_espera"], "onde": "parede", "n": [2, 4]}, {"obj": ["painel_senha"], "onde": "parede_alta"},
                            {"obj": ["arquivo"], "onde": "parede", "n": [1, 3]}, {"obj": ["tv_parede"], "onde": "parede_alta", "p": 0.6}],
    "atendimento_imoveis": [RECEPCAO, {"obj": ["mesa_atendimento"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 6},
                            {"obj": ["maquete_predio"], "onde": "centro", "p": 0.7}, {"obj": ["sofa_couro", "sofa_2"], "onde": "parede"},
                            {"obj": ["cadeira_espera"], "onde": "parede", "n": [1, 3]}, {"obj": ["quadro_mar", "quadro_abstrato"], "onde": "parede_alta", "n": [1, 3]}],
    "call_center": [RECEPCAO, {"obj": ["baia_call_center"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.1, "max": 30},
                    {"obj": ["tv_parede"], "onde": "parede_alta", "n": [1, 2]}, {"obj": ["quadro_branco"], "onde": "parede", "n": [1, 2]},
                    {"obj": ["bebedouro"], "onde": "canto"}, {"obj": ["relogio_ponto"], "onde": "parede_alta", "perto_porta": True}],
    "open_space_ti": [RECEPCAO, {"obj": ["mesa_coworking"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 8},
                      {"obj": ["cabine_telefone"], "onde": "parede", "n": [1, 2], "p": 0.8}, {"obj": ["quadro_branco"], "onde": "parede", "n": [1, 2]},
                      {"obj": ["sofa_2", "poltrona"], "onde": "parede", "p": 0.6}, {"obj": ["tv_parede"], "onde": "parede_alta"},
                      {"obj": ["bebedouro"], "onde": "canto"}],
    "open_space_engenharia": [RECEPCAO, {"obj": ["mesa_projeto"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 8},
                              {"obj": ["plotter"], "onde": "parede"}, {"obj": ["maquete_predio"], "onde": "canto", "p": 0.6},
                              {"obj": ["arquivo"], "onde": "parede", "n": [2, 4]}, {"obj": ["estante_aco"], "onde": "parede"},
                              {"obj": ["quadro_branco"], "onde": "parede", "p": 0.6}],
    "coworking": [RECEPCAO, {"obj": ["mesa_coworking"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 10},
                  {"obj": ["cabine_telefone"], "onde": "parede", "n": [1, 3]}, {"obj": ["sofa_couro", "sofa_2"], "onde": "parede", "n": [1, 2]},
                  {"obj": ["quadro_abstrato"], "onde": "parede_alta", "n": [1, 2]},
                  {"obj": ["bebedouro"], "onde": "canto"}],
    "open_space_criativo": [RECEPCAO, {"obj": ["mesa_coworking"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 6},
                            {"obj": ["quadro_branco"], "onde": "parede", "n": [1, 3]}, {"obj": ["sofa_2", "poltrona"], "onde": "parede", "n": [1, 2]},
                            {"obj": ["tv_parede"], "onde": "parede_alta"}, {"obj": ["quadro_abstrato"], "onde": "parede_alta", "n": [1, 3]}],
    "espera_clinica": [RECEPCAO, {"obj": ["cadeira_espera"], "onde": "parede", "n": [3, 8]}, {"obj": ["painel_senha"], "onde": "parede_alta", "p": 0.7},
                       {"obj": ["tv_parede"], "onde": "parede_alta"}, {"obj": ["bebedouro"], "onde": "canto"},
                       {"obj": ["cartaz_saude"], "onde": "parede", "n": [1, 2]}],
    "atendimento_rh": [RECEPCAO, {"obj": ["mesa_atendimento"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.3, "max": 6},
                       {"obj": ["cadeira_espera"], "onde": "parede", "n": [3, 6]}, {"obj": ["painel_senha"], "onde": "parede_alta"},
                       {"obj": ["quadro_branco"], "onde": "parede", "n": [1, 2]}],
    "secretaria_idiomas": [RECEPCAO, {"obj": ["cadeira_espera"], "onde": "parede", "n": [2, 4]}, {"obj": ["mesa_atendimento"], "onde": "parede", "n": [1, 2]},
                           {"obj": ["estante_livros"], "onde": "parede"}, {"obj": ["quadro_paisagem"], "onde": "parede_alta", "n": [1, 2]}],
    "open_space_escritorio": [RECEPCAO, {"obj": ["baia_escritorio"], "onde": "fileiras", "eixo": "atravessado", "corredor": 1.2, "max": 24},
                              {"obj": ["copiadora"], "onde": "parede"}, {"obj": ["arquivo"], "onde": "parede", "n": [1, 4]},
                              {"obj": ["bebedouro"], "onde": "canto"}, {"obj": ["quadro_abstrato", "quadro_paisagem"], "onde": "parede_alta", "n": [1, 3]},
                              {"obj": ["caneca_cafe", "contas_mesa", "porta_retrato"], "onde": "sobre", "n": [2, 6]}],
    "andar_vazio": [{"obj": ["extintor"], "onde": "parede_alta"}],
    # térreo do prédio: portaria, catracas e o quadro com as empresas de cada andar
    "lobby_escritorio": [{"chave": "portaria", "obj": ["balcao_portaria"], "onde": "parede", "longe_porta": True},
                         {"obj": ["quadro_empresas"], "onde": "parede", "perto_porta": True},
                         {"obj": ["catraca"], "onde": "parede", "n": [2, 3]},
                         {"obj": ["sofa_couro", "sofa_2"], "onde": "parede", "n": [1, 2]},
                         {"obj": ["quadro_abstrato", "quadro_mar"], "onde": "parede_alta", "n": [1, 2]}],
}
SALAS = {
    "sala_advogado": [{"chave": "mesa", "obj": ["mesa_advogado"], "onde": "parede", "longe_porta": True},
                      {"obj": ["estante_processos", "estante_livros"], "onde": "parede"}, {"obj": ["quadro_formatura"], "onde": "parede_alta"},
                      {"obj": ["persiana"], "onde": "janela"}],
    "sala_servidores": [{"obj": ["rack_servidores"], "onde": "parede", "n": [2, 4]}, {"obj": ["ar_condicionado"], "onde": "parede_alta", "n": [1, 2]},
                        {"obj": ["extintor"], "onde": "parede_alta"}],
    "consultorio_medico": [{"chave": "mesa", "obj": ["mesa_escritorio"], "onde": "parede", "longe_porta": True},
                           {"obj": ["cadeira_escritorio"], "onde": "frente_de", "frente": "mesa"}, {"obj": ["maca_exame"], "onde": "parede"},
                           {"obj": ["computador_mesa"], "onde": "sobre", "sobre": "mesa"}, {"obj": ["quadro_formatura"], "onde": "parede_alta"},
                           {"obj": ["cadeira_espera"], "onde": "parede"}, {"obj": ["persiana"], "onde": "janela"}],
    "sala_treinamento": [{"obj": ["mesa_reuniao"], "onde": "centro"}, {"obj": ["tv_parede"], "onde": "parede_alta"},
                         {"obj": ["quadro_branco"], "onde": "parede"}, {"obj": ["persiana"], "onde": "janela"}],
    "supervisao": [{"chave": "mesa", "obj": ["mesa_escritorio"], "onde": "parede", "longe_porta": True},
                   {"obj": ["cadeira_escritorio"], "onde": "frente_de", "frente": "mesa"}, {"obj": ["computador_mesa"], "onde": "sobre", "sobre": "mesa"},
                   {"obj": ["quadro_branco"], "onde": "parede"}, {"obj": ["tv_parede"], "onde": "parede_alta"}],
    "biblioteca_juridica": [{"obj": ["estante_livros", "estante_biblioteca"], "onde": "parede", "n": [2, 4]},
                            {"obj": ["mesa_biblioteca"], "onde": "centro"}, {"obj": ["persiana"], "onde": "janela"}],
    "sala_aula_idiomas": [{"obj": ["mesa_reuniao"], "onde": "centro"}, {"obj": ["quadro_branco"], "onde": "parede"},
                          {"obj": ["tv_parede"], "onde": "parede_alta"}, {"obj": ["persiana"], "onde": "janela"}],
    "arquivo_morto": [{"obj": ["estante_aco", "arquivo"], "onde": "parede", "n": [3, 6]}, {"obj": ["extintor"], "onde": "parede_alta"}],
}
ARRANJOS = {"_doc": "Móveis dos andares de escritório (tools/content/escritorios.py)."}
for k, rules in SALOES.items():
    COMODOS[k] = {"min": 4, "janela": "sim", "privado": 1, "luz": "#eef6ff"}
    ARRANJOS[k] = rules + (LUZ + BASE if k != "andar_vazio" else LUZ)
for k, rules in SALAS.items():
    COMODOS[k] = {"min": 2, "janela": "nao" if k in ("sala_servidores", "arquivo_morto") else "sim", "privado": 2,
                  "luz": "#ffe2b8" if k in ("sala_advogado", "biblioteca_juridica") else "#eef6ff"}
    ARRANJOS[k] = rules + LUZ
# o hall do núcleo de prédio alto ganha o elevador (cond "elevador" vem do InteriorGen)
ELEVADOR = [{"chave": "elevador", "obj": ["porta_elevador"], "onde": "parede", "se": {"elevador": True}}]


# ------------------------------------------------------------------ setores

def faixa(*items):
    return [{"tipo": t, "w": w, "min": m} for t, w, m in items]


FX_PADRAO = faixa(("diretoria", 4.0, 3), ("sala_reuniao", 4.0, 3), ("copa", 2.0, 2), ("banheiro_publico", 1.5, 1))
SETORES = {
    "advocacia": {"nome": "Escritório de advocacia", "peso": 14, "andares": [1, 2], "classe": {"A": 1.6, "B": 1.3, "D": 0.4, "E": 0.2},
                  "salao": "secretaria_juridica", "faixa": faixa(("sala_advogado", 3.0, 3), ("sala_advogado", 3.0, 3), ("sala_advogado", 3.0, 3),
                                                                 ("sala_reuniao", 3.5, 3), ("biblioteca_juridica", 3.0, 3), ("banheiro_publico", 1.5, 1)),
                  "horario": [8, 19], "empregos": [["advogado", 3], ["estagiario_direito", 2], ["recepcionista", 1]]},
    "contabilidade": {"nome": "Escritório de contabilidade", "peso": 12, "andares": [1, 1], "salao": "open_space_contabil",
                      "faixa": faixa(("diretoria", 4.0, 3), ("arquivo_morto", 3.0, 2), ("copa", 2.0, 2), ("banheiro_publico", 1.5, 1)),
                      "horario": [8, 18], "empregos": [["contador", 2], ["auxiliar_escritorio", 4], ["recepcionista", 1]]},
    "seguradora": {"nome": "Corretora de seguros", "peso": 7, "andares": [1, 2], "salao": "atendimento_seguros", "faixa": FX_PADRAO,
                   "horario": [9, 18], "empregos": [["corretor_seguros", 3], ["analista", 2], ["recepcionista", 1]]},
    "imobiliaria": {"nome": "Imobiliária", "peso": 7, "andares": [1, 1], "classe": {"A": 1.4, "B": 1.2}, "salao": "atendimento_imoveis",
                    "faixa": FX_PADRAO, "horario": [9, 19], "dias": WEEK, "empregos": [["corretor_imoveis", 4], ["recepcionista", 1]]},
    "call_center": {"nome": "Central de atendimento", "peso": 8, "andares": [1, 4], "classe": {"A": 0.4, "C": 1.4, "D": 1.6},
                    "salao": "call_center", "faixa": faixa(("supervisao", 3.5, 3), ("sala_treinamento", 4.5, 3), ("copa", 3.0, 2), ("banheiro_publico", 2.0, 1)),
                    "horario": [7, 22], "dias": WEEK, "empregos": [["operador_telemarketing", 16], ["supervisor_call_center", 1]]},
    "tecnologia": {"nome": "Empresa de tecnologia", "peso": 8, "andares": [1, 2], "classe": {"A": 1.5, "B": 1.3, "D": 0.3, "E": 0.2},
                   "salao": "open_space_ti", "faixa": faixa(("sala_servidores", 2.5, 2), ("sala_reuniao", 4.0, 3), ("copa", 3.0, 2), ("banheiro_publico", 1.5, 1)),
                   "horario": [9, 19], "empregos": [["programador", 6], ["analista", 2], ["gerente_escritorio", 1]]},
    "engenharia": {"nome": "Construtora e engenharia", "peso": 6, "andares": [1, 2], "salao": "open_space_engenharia", "faixa": FX_PADRAO,
                   "horario": [8, 18], "empregos": [["engenheiro", 3], ["arquiteto", 2], ["auxiliar_escritorio", 2]]},
    "agencia_maritima": {"nome": "Agência marítima e despacho aduaneiro", "peso": 0.5, "andares": [1, 1], "porto": 12.0,
                         "salao": "open_space_escritorio", "faixa": FX_PADRAO, "horario": [8, 18],
                         "empregos": [["despachante_aduaneiro", 3], ["analista", 2], ["recepcionista", 1]]},
    "clinica": {"nome": "Consultórios médicos", "peso": 9, "andares": [1, 1], "salao": "espera_clinica",
                "faixa": faixa(("consultorio_medico", 3.0, 3), ("consultorio_medico", 3.0, 3), ("consultorio_medico", 3.0, 3), ("banheiro_publico", 1.5, 1)),
                "horario": [8, 19], "dias": WEEK, "empregos": [["medico", 3], ["secretaria_clinica", 2]]},
    "coworking": {"nome": "Coworking", "peso": 4, "unico_predio": True, "andares": [1, 1], "classe": {"A": 1.4, "B": 1.3, "D": 0.2, "E": 0.1}, "salao": "coworking",
                  "faixa": faixa(("sala_reuniao", 4.0, 3), ("sala_reuniao", 3.0, 3), ("copa", 3.0, 2), ("banheiro_publico", 1.5, 1)),
                  "horario": [7, 22], "dias": WEEK, "empregos": [["recepcionista", 1]]},
    "publicidade": {"nome": "Agência de publicidade", "peso": 4, "andares": [1, 1], "classe": {"A": 1.4, "B": 1.2}, "salao": "open_space_criativo",
                    "faixa": FX_PADRAO, "horario": [9, 20], "empregos": [["publicitario", 4], ["designer", 3], ["gerente_escritorio", 1]]},
    "recursos_humanos": {"nome": "Agência de empregos", "peso": 4, "andares": [1, 1], "classe": {"C": 1.3, "D": 1.4}, "salao": "atendimento_rh",
                         "faixa": faixa(("sala_reuniao", 4.0, 3), ("sala_treinamento", 4.0, 3), ("banheiro_publico", 1.5, 1)),
                         "horario": [8, 18], "empregos": [["analista_rh", 3], ["recepcionista", 1]]},
    "idiomas": {"nome": "Escola de idiomas", "peso": 3, "andares": [1, 1], "salao": "secretaria_idiomas",
                "faixa": faixa(("sala_aula_idiomas", 3.5, 3), ("sala_aula_idiomas", 3.5, 3), ("sala_aula_idiomas", 3.5, 3), ("banheiro_publico", 1.5, 1)),
                "horario": [8, 22], "dias": WEEK, "empregos": [["professor_idiomas", 3], ["recepcionista", 1]]},
    "despachante": {"nome": "Despachante de veículos", "peso": 3, "andares": [1, 1], "classe": {"C": 1.3, "D": 1.3}, "salao": "atendimento_rh",
                    "faixa": faixa(("arquivo_morto", 3.0, 2), ("copa", 2.0, 2), ("banheiro_publico", 1.5, 1)),
                    "horario": [8, 17], "empregos": [["despachante", 2], ["auxiliar_escritorio", 1]]},
    "banco_regional": {"nome": "Superintendência regional de banco", "peso": 2, "andares": [2, 4], "classe": {"A": 1.6, "B": 1.3}, "max_cidade": 3, "unico_predio": True,
                       "salao": "open_space_escritorio", "faixa": FX_PADRAO, "horario": [9, 18],
                       "empregos": [["analista", 8], ["gerente_escritorio", 2]]},
    "vago": {"nome": "Andar disponível para locação", "peso": 6, "andares": [1, 1], "salao": "andar_vazio", "faixa": [],
             "horario": [8, 18], "empregos": []},
}

LISTAS = {
    "predio": ["Atlântico", "Almirante Barroso", "Ilha Grande", "Farol", "Sete de Setembro", "Rio Branco", "Barão de Mauá",
               "Visconde de Inhaúma", "Marquês de Herval", "Cidade Nova", "Avenida Central", "Cais do Porto", "Tiradentes",
               "Ipiranga", "Guanabara", "Itaúna", "Juréia", "Bandeirantes", "Ouro Verde", "Mirante", "Porto Seguro",
               "Comendador Teixeira", "Conselheiro Lafayette", "Praça da Bandeira", "Santa Luzia", "São Bento"],
    "seguro": ["Aurora", "Atlântica", "Litoral", "Previdência", "Horizonte", "Garantia", "Confiança", "Brasil Sul"],
    "tech": ["Vértice", "Nexo", "Atlas", "Lumen", "Órbita", "Prisma", "Cobalto", "Ancora", "Tríade", "Veloz", "Ápice", "Sigma"],
    "clinica": ["São Lucas", "Santa Clara", "Bom Pastor", "Vida", "Santa Mônica", "São Francisco", "Nossa Senhora das Graças", "Integrada"],
    "agencia": ["Maré", "Farol", "Coral", "Marco", "Brisa", "Alvorada", "Contorno", "Rota"],
    "banco": ["Banco Sol", "Banco do Litoral", "Banco Atlântico"],
    "idioma": ["Instituto de Idiomas Atlântico", "Aliança Idiomas", "Centro de Línguas do Litoral", "Escola de Inglês Horizonte"],
}
NOMES = {
    "predio": ["Edifício {lista:predio}", "Centro Empresarial {lista:predio}", "Torre {lista:predio}", "Edifício Comendador {sobrenome}",
               "{lista:predio} Business Center", "Condomínio Empresarial {bairro}", "Edifício {sobrenome}", "Edifício {lista:predio} Office"],
    "advocacia": ["{sobrenome} & {sobrenome} Advogados Associados", "{sobrenome}, {sobrenome} e {sobrenome} Advogados", "{sobrenome} Advocacia",
                  "Escritório {sobrenome} de Advocacia"],
    "contabilidade": ["{sobrenome} Contabilidade", "Contábil {sobrenome}", "{sobrenome} & {sobrenome} Assessoria Contábil", "Escritório Contábil {bairro}"],
    "seguradora": ["{lista:seguro} Corretora de Seguros", "{sobrenome} Corretora de Seguros", "{lista:seguro} Seguros"],
    "imobiliaria": ["Imobiliária {sobrenome}", "{sobrenome} Imóveis", "{lista:predio} Imóveis", "{sobrenome} Negócios Imobiliários"],
    "call_center": ["Central de Atendimento {lista:agencia}", "{lista:agencia} Contact Center", "{lista:tech} Atendimento e Cobrança"],
    "tecnologia": ["{lista:tech} Tecnologia", "{lista:tech} Sistemas", "{lista:tech} Software", "{sobrenome} Informática"],
    "engenharia": ["Construtora {sobrenome}", "{sobrenome} Engenharia", "{sobrenome} & {sobrenome} Construções", "{lista:predio} Empreendimentos"],
    "agencia_maritima": ["{sobrenome} Agência Marítima", "{lista:agencia} Logística e Comércio Exterior", "{sobrenome} Despachos Aduaneiros"],
    "clinica": ["Clínica {lista:clinica}", "Consultórios {lista:clinica}", "Centro Médico {lista:clinica}", "Clínica Dr. {sobrenome}"],
    "coworking": ["Cowork {bairro}", "{lista:tech} Coworking", "Espaço {lista:agencia} de Trabalho"],
    "publicidade": ["{lista:agencia} Comunicação", "{sobrenome} Propaganda", "Agência {lista:agencia}"],
    "recursos_humanos": ["{lista:agencia} Recursos Humanos", "{sobrenome} RH e Seleção", "Agência de Empregos {bairro}"],
    "idiomas": ["{lista:idioma}"],
    "despachante": ["Despachante {sobrenome}", "{sobrenome} Documentação de Veículos"],
    "banco_regional": ["{lista:banco} · Superintendência Regional"],
    "vago": ["Disponível para locação"],
}

SERVICOS = {
    # o que a recepção (ou a mesa de atendimento) faz pelo jogador
    "advocacia": [{"objeto": "recepcao_empresa", "servico": "consulta_juridica", "rotulo": "Marcar consulta com advogado", "preco": 350, "min": 40}],
    "contabilidade": [{"objeto": "recepcao_empresa", "servico": "imposto_renda", "rotulo": "Fazer a declaração do imposto de renda", "preco": 250, "min": 45}],
    "seguradora": [{"objeto": "recepcao_empresa", "servico": "seguro_carro", "rotulo": "Contratar seguro do carro (30 dias)", "preco": 280, "min": 30},
                   {"objeto": "atendimento_empresa", "servico": "seguro_carro", "rotulo": "Contratar seguro do carro (30 dias)", "preco": 280, "min": 30}],
    "imobiliaria": [{"objeto": "recepcao_empresa", "servico": "ver_imoveis", "rotulo": "Ver imóveis para alugar", "preco": 0, "min": 20},
                    {"objeto": "atendimento_empresa", "servico": "ver_imoveis", "rotulo": "Ver imóveis para alugar", "preco": 0, "min": 20}],
    "clinica": [{"objeto": "recepcao_empresa", "servico": "consulta_medica", "rotulo": "Consulta particular", "preco": 280, "min": 50}],
    "coworking": [{"objeto": "recepcao_empresa", "servico": "diaria_coworking", "rotulo": "Diária do coworking", "preco": 60, "min": 5}],
    "recursos_humanos": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Ver vagas de emprego", "preco": 0, "min": 10},
                         {"objeto": "atendimento_empresa", "servico": "vagas", "rotulo": "Ver vagas de emprego", "preco": 0, "min": 10}],
    "idiomas": [{"objeto": "recepcao_empresa", "servico": "matricula_idiomas", "rotulo": "Matricular no curso de inglês", "preco": 390, "min": 15}],
    "despachante": [{"objeto": "recepcao_empresa", "servico": "licenciamento", "rotulo": "Licenciar o carro", "preco": 160, "min": 25},
                    {"objeto": "atendimento_empresa", "servico": "licenciamento", "rotulo": "Licenciar o carro", "preco": 160, "min": 25}],
    "agencia_maritima": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
    "call_center": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
    "tecnologia": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
    "engenharia": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
    "publicidade": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
    "banco_regional": [{"objeto": "recepcao_empresa", "servico": "vagas", "rotulo": "Deixar currículo", "preco": 0, "min": 5}],
}
TEXTOS = {
    "consulta_juridica": "Consulta feita. O advogado anota o caso e pede os documentos para a próxima semana.",
    "imposto_renda": "Declaração entregue à Receita. O recibo chega no e-mail.",
    "seguro_carro": "Seguro contratado por 30 dias. Na oficina, o conserto sai pela franquia de R$ %d.",
    "seguro_ativo": "O seguro do carro vale até %s.",
    "ver_imoveis": "A corretora mostra três apartamentos no bairro e marca a visita para sábado.",
    "consulta_medica": "Consulta feita: pressão medida, exame físico e a receita na mão.",
    "diaria_coworking": "Diária paga. A mesa e o Wi-Fi ficam liberados até as 22h.",
    "vagas": "O atendente pega o currículo e mostra as vagas abertas no celular.",
    "matricula_idiomas": "Matrícula feita. A turma começa na segunda, às 19h.",
    "licenciamento": "Licenciamento pago e o documento digital do carro atualizado.",
    "portaria": "Documento conferido. A catraca libera a subida.",
    "fechado": "Fechado agora · abre às %02dh",
    "sem_dinheiro": "Saldo insuficiente.",
    "elevador": "Elevador",
}

CFG = {
    "_doc": "Prédios de escritórios do centro (tools/content/escritorios.py). O OfficePlan dá ao prédio um nome e a cada andar "
            "uma empresa: o setor sai pelo peso (multiplicado pela classe do bairro e pela distância do porto), ocupa de 'andares[0]' "
            "a 'andares[1]' andares seguidos e não repete no mesmo prédio, exceto 'vago'. O InteriorGen monta o andar com o 'salao' "
            "e a 'faixa' de salas do setor; o OfficeService usa 'servicos'.",
    "setores": SETORES, "listas": LISTAS, "nomes": NOMES, "servicos": SERVICOS, "textos": TEXTOS,
    "seguro": {"franquia": 300, "dias": 30},
    "repeticao": 0.35,
    "elevador": {"min_andares": 5, "segundos_por_andar": 2.0},
}

# empregos novos: id, nome, atividade, turno, dias, salário/dia, uniforme, idade
JOBS = [
    ["estagiario_direito", "Estagiário de direito", "trabalhar_mesa", [9, 15], WORKDAYS, 70, "social", [19, 28]],
    ["corretor_seguros", "Corretor de seguros", "trabalhar_mesa", [9, 18], WORKDAYS, 190, "social", [22, 66]],
    ["corretor_imoveis", "Corretor de imóveis", "trabalhar_mesa", [9, 19], WEEK, 210, "social", [21, 70]],
    ["operador_telemarketing", "Operador de telemarketing", "trabalhar_mesa", [8, 14], WEEK, 75, "", [18, 45]],
    ["supervisor_call_center", "Supervisor de atendimento", "trabalhar_mesa", [8, 17], WEEK, 140, "social", [22, 55]],
    ["programador", "Programador", "trabalhar_mesa", [9, 18], WORKDAYS, 260, "", [19, 55]],
    ["arquiteto", "Arquiteto", "trabalhar_mesa", [9, 18], WORKDAYS, 240, "", [24, 68]],
    ["despachante_aduaneiro", "Despachante aduaneiro", "trabalhar_mesa", [8, 18], WORKDAYS, 230, "social", [24, 68]],
    ["secretaria_clinica", "Secretária de clínica", "trabalhar_balcao", [8, 19], WEEK, 95, "", [18, 60]],
    ["publicitario", "Publicitário", "trabalhar_mesa", [9, 20], WORKDAYS, 210, "", [21, 55]],
    ["designer", "Designer", "trabalhar_mesa", [9, 19], WORKDAYS, 180, "", [20, 55]],
    ["analista_rh", "Analista de recursos humanos", "trabalhar_mesa", [8, 18], WORKDAYS, 170, "social", [21, 60]],
    ["professor_idiomas", "Professor de inglês", "dar_aula", [8, 22], WEEK, 150, "", [20, 66]],
    ["despachante", "Despachante", "trabalhar_mesa", [8, 17], WORKDAYS, 140, "social", [21, 70]],
]

VIDA = {"escritorio_" + k: v for k, v in {
    "advocacia": ["advogado", "estagiária de direito", "secretária"],
    "contabilidade": ["contador", "auxiliar contábil", "recepcionista"],
    "seguradora": ["corretor de seguros", "analista de sinistros"],
    "imobiliaria": ["corretor de imóveis", "recepcionista"],
    "call_center": ["operador de telemarketing", "supervisor de atendimento"],
    "tecnologia": ["programador", "analista de sistemas", "gerente de projetos"],
    "engenharia": ["engenheiro civil", "arquiteta", "desenhista"],
    "agencia_maritima": ["despachante aduaneiro", "analista de comércio exterior"],
    "clinica": ["médico", "secretária de clínica"],
    "coworking": ["recepcionista", "zelador"],
    "publicidade": ["publicitário", "designer", "redatora"],
    "recursos_humanos": ["analista de RH", "recrutadora"],
    "idiomas": ["professor de inglês", "secretária"],
    "despachante": ["despachante", "auxiliar"],
    "banco_regional": ["analista de crédito", "gerente regional"],
}.items()}

CARREIRAS = {
    "call_center": {"titulo": "Central de atendimento", "setores": ["call_center"], "uniforme": "social", "salario": 105,
                    "horario": [8, 20], "graus": ["Operador", "Operador sênior", "Supervisor"], "livre": True,
                    "resumo": "Atenda clientes pelo telefone, registre os protocolos e resolva as reclamações sem passar do tempo."},
    "escritorio": {"titulo": "Auxiliar administrativo", "setores": ["contabilidade", "seguradora", "imobiliaria", "engenharia", "agencia_maritima", "banco_regional", "despachante"],
                   "uniforme": "social", "salario": 125, "horario": [8, 18], "graus": ["Auxiliar", "Assistente", "Analista"], "livre": True,
                   "resumo": "Organize documentos, confira notas e prazos e atenda quem chega na recepção da empresa."},
    "advocacia": {"titulo": "Estágio em advocacia", "setores": ["advocacia"], "uniforme": "social", "salario": 95,
                  "horario": [9, 18], "graus": ["Estagiário", "Advogado júnior", "Advogado"],
                  "resumo": "Acompanhe prazos, prepare petições simples e atenda os clientes do escritório."},
}
TAREFAS = {
    "call_center": {"tarefas": [
        {"acao": "Atender a primeira ligação", "pergunta": "Uma cliente liga porque a fatura veio com R$ {total} a mais. O sistema mostra uma cobrança de serviço que ela não contratou. O que fazer?",
         "opcoes": ["Cancelar o serviço, abrir o estorno e passar o protocolo", "Dizer que o valor está certo", "Transferir a ligação sem explicar"], "min": 20,
         "retorno": "Cobrança sem contratação é estornada. Informe o protocolo e o prazo antes de encerrar."},
        {"acao": "Registrar uma reclamação", "pergunta": "Um cliente irritado xinga e pede para falar com o gerente. Qual a conduta?",
         "opcoes": ["Manter a calma, registrar a reclamação e acionar a supervisão", "Desligar na cara", "Responder no mesmo tom"], "min": 25,
         "retorno": "Ouça, registre e escale para a supervisão. A ligação é gravada."},
        {"acao": "Fazer uma ligação de cobrança", "pergunta": "O devedor diz que pagou ontem e não tem o comprovante em mãos. Como seguir?",
         "opcoes": ["Anotar, pedir o comprovante por e-mail e suspender a cobrança por 48 h", "Ameaçar negativar o nome hoje", "Ligar para os parentes dele"], "min": 25,
         "retorno": "Cobrança não pode constranger. Registre a alegação e aguarde o comprovante."},
        {"acao": "Fechar o turno", "pergunta": "Faltam três protocolos sem resposta no fim do turno. O que fazer?",
         "opcoes": ["Repassar os três para o próximo turno com anotação", "Fechar os protocolos como resolvidos", "Deixar sem registro"], "min": 15,
         "retorno": "Protocolo aberto é repassado com o histórico; fechar sem resolver gera nova reclamação."},
    ]},
    "escritorio": {"tarefas": [
        {"acao": "Conferir as notas do mês", "pergunta": "A soma das notas fiscais dá R$ {reserva}, mas o lançamento no sistema está em R$ {extra}. O que fazer?",
         "opcoes": ["Revisar nota por nota e corrigir o lançamento", "Manter o valor do sistema", "Apagar o lançamento"], "min": 40,
         "retorno": "O lançamento precisa bater com os documentos. Confira cada nota antes de corrigir."},
        {"acao": "Atender a recepção", "pergunta": "Um fornecedor chega para entregar um contrato e pede para falar com a diretora, que está em reunião. Como agir?",
         "opcoes": ["Receber o documento com protocolo e avisar a diretora depois", "Interromper a reunião", "Pedir para ele voltar outro dia sem receber"], "min": 20,
         "retorno": "Protocole o recebimento com data e hora e entregue a mensagem no fim da reunião."},
        {"acao": "Organizar o arquivo", "pergunta": "Há pastas de clientes antigos misturadas com as do ano. Qual a ordem certa?",
         "opcoes": ["Separar por ano e por cliente e mandar o antigo para o arquivo morto", "Jogar fora o que é antigo", "Guardar tudo na mesma gaveta"], "min": 35,
         "retorno": "Documento fiscal tem prazo de guarda. Separe por ano e cliente."},
        {"acao": "Fechar o expediente", "pergunta": "Um boleto de um cliente vence hoje e ainda não foi enviado. O que fazer?",
         "opcoes": ["Enviar agora e confirmar o recebimento por telefone", "Mandar amanhã", "Mudar a data de vencimento sozinho"], "min": 15,
         "retorno": "Boleto que vence hoje precisa sair hoje, com confirmação do cliente."},
    ]},
    "advocacia": {"tarefas": [
        {"acao": "Conferir os prazos", "pergunta": "Uma intimação publicada há 12 dias úteis abre prazo de 15 dias úteis para contestar. Quantos dias restam?",
         "opcoes": ["3 dias úteis", "15 dias úteis", "O prazo já venceu"], "min": 30,
         "retorno": "Conte os dias úteis a partir da publicação: dos 15, já passaram 12."},
        {"acao": "Atender um cliente", "pergunta": "Um cliente pergunta se vai ganhar a causa trabalhista. Como responder?",
         "opcoes": ["Explicar os riscos e dizer que o resultado depende das provas", "Garantir a vitória", "Dizer que não vale a pena"], "min": 30,
         "retorno": "O advogado não promete resultado. Explique o caminho e o que depende das provas."},
        {"acao": "Preparar a petição", "pergunta": "Falta a procuração assinada no processo que será protocolado hoje. O que fazer?",
         "opcoes": ["Pedir a procuração ao cliente antes de protocolar", "Protocolar sem procuração", "Assinar no lugar do cliente"], "min": 40,
         "retorno": "Sem procuração não há representação. Nunca assine pelo cliente."},
        {"acao": "Fechar o dia", "pergunta": "O sócio pediu um resumo das audiências da semana. Onde buscar a informação?",
         "opcoes": ["Na agenda do escritório e nos andamentos de cada processo", "Na memória", "Nas redes sociais dos clientes"], "min": 20,
         "retorno": "A agenda e os andamentos oficiais são a fonte; confira as datas no sistema do tribunal."},
    ]},
}


def main():
    objs = set()
    for f in ["objects.json"] + ["objects/" + x for x in os.listdir(D("objects")) if x.endswith(".json")]:
        objs |= cm.ids_in(D(f))
    rooms = set()
    for f in os.listdir(D("interiors")):
        if f.startswith("comodos") and f.endswith(".json") and f != "comodos.escritorios.json":
            with open(D("interiors", f), encoding="utf-8") as fh:
                rooms |= set(json.load(fh))
    rooms |= set(COMODOS)
    jobs_have = cm.ids_in(D("jobs.json")) | {j[0] for j in JOBS}
    for k, rules in ARRANJOS.items():
        if k.startswith("_"):
            continue
        for r in rules:
            for o in r["obj"]:
                assert o in objs, "móvel desconhecido %s em %s" % (o, k)
    for r in ELEVADOR:
        for o in r["obj"]:
            assert o in objs, o
    for sid, s in SETORES.items():
        assert s["salao"] in rooms, (sid, s["salao"])
        for fx in s["faixa"]:
            assert fx["tipo"] in rooms, (sid, fx["tipo"])
        for j, _n in s["empregos"]:
            assert j in jobs_have, (sid, j)
        assert sid in NOMES, sid
        assert sid == "vago" or ("escritorio_" + sid) in VIDA, sid
    for sid in SERVICOS:
        assert sid in SETORES, sid
        for r in SERVICOS[sid]:
            assert r["servico"] in TEXTOS, r["servico"]
    for cid, c in CARREIRAS.items():
        for s in c["setores"]:
            assert s in SETORES, (cid, s)
        assert cid in TAREFAS
    cm.dump(D("interiors", "comodos.escritorios.json"), COMODOS)
    cm.dump(D("interiors", "arranjos.escritorios.json"), ARRANJOS)
    cm.dump(D("world", "escritorios.json"), CFG)
    for cid, t in TAREFAS.items():
        cm.dump(D("life", "carreiras", cid + ".json"), t)
    # o elevador vai no fim das regras do hall (só vale com a condição "elevador")
    arr_path = D("interiors", "arranjos.json")
    with open(arr_path, encoding="utf-8") as fh:
        arr_txt = fh.read()
    n_hall = 0
    if '"porta_elevador"' not in arr_txt:
        arr = json.loads(arr_txt)
        key = '"hall": ['
        a = arr_txt.find(key)
        assert a >= 0
        depth = 0
        i = a + len(key) - 1
        while True:
            ch = arr_txt[i]
            if ch == "[":
                depth += 1
            elif ch == "]":
                depth -= 1
                if depth == 0:
                    break
            i += 1
        body = arr_txt[:i].rstrip()
        arr_txt = body + ",\n  " + json.dumps(ELEVADOR[0], ensure_ascii=False) + "\n " + arr_txt[i:]
        assert len(json.loads(arr_txt)["hall"]) == len(arr["hall"]) + 1
        with open(arr_path, "w", encoding="utf-8") as fh:
            fh.write(arr_txt)
        n_hall = 1
    n_jobs = cm.append_list(D("jobs.json"), [{"id": j[0], "nome": j[1], "atividade": j[2], "turno": j[3], "dias": j[4], "salario": j[5],
                                               "uniforme": j[6], "idade": j[7]} for j in JOBS])
    with open(D("world", "vida.json"), encoding="utf-8") as f:
        vida_txt = f.read()
    m = cm.re.search(r'\n(\s*)"empregos": \{\n(\s*)"', vida_txt)
    n_vida = cm.insert_block(D("world", "vida.json"), "empregos", VIDA, m.group(2) if m else "    ")
    car_path = D("life", "carreiras.json")
    with open(car_path, encoding="utf-8") as f:
        car_txt = f.read()
    car = json.loads(car_txt)
    new = {k: v for k, v in CARREIRAS.items() if k not in car}
    n_car = len(new)
    if new:
        # uma carreira por linha, como o resto do arquivo
        body = car_txt.rstrip()
        assert body.endswith("}")
        body = body[:-1].rstrip()
        lines = ",\n".join('  "%s": %s' % (k, json.dumps(v, ensure_ascii=False, separators=(",", ":"))) for k, v in new.items())
        car_txt = body + ",\n" + lines + "\n}\n"
        json.loads(car_txt)
        with open(car_path, "w", encoding="utf-8") as f:
            f.write(car_txt)
    print("%d setores, %d cômodos; acrescentados: %d empregos, %d rótulos, %d carreiras, %d regra de elevador"
          % (len(SETORES), len(COMODOS) - 1, n_jobs, n_vida, n_car, n_hall))


if __name__ == "__main__":
    main()
