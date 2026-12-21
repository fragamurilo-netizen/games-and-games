#!/usr/bin/env python3
"""Comércio de rua do mapa: cada loja, sobreloja e galpão vira um negócio de verdade.

Gera:
  data/interiors/programas.comercio.json  programa de cada tipo (salão de vendas, fundos, horário,
                                          piso, parede e empregos), mesmo formato de programas.json
  data/interiors/comodos.comercio.json    cômodos novos dos fundos (banho e tosa, bancada de conserto)
  data/interiors/arranjos.comercio.json   móveis desses cômodos
  data/world/comercio.json                como o CommercePlan distribui os tipos pelos bairros
                                          (cota por moradores, estilo, classe, área), nomes,
                                          letreiros e o que cada um vende ou faz (BusinessService)
E acrescenta, sem reformatar os arquivos, o que falta em data/jobs.json, data/items.json,
data/activities.json, data/life/cotidiano.json e data/world/vida.json.

Rodar: python3 tools/content/comercio.py   (pode rodar de novo: só acrescenta o que falta)
"""
import json
import os
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
D = lambda *p: os.path.join(ROOT, "data", *p)

ALL_DAYS = [0, 1, 2, 3, 4, 5, 6]
WEEK = [1, 2, 3, 4, 5, 6]
WORKDAYS = [1, 2, 3, 4, 5]


def common(extra_light=True):
    """Peças de toda loja: luz, extintor, alvará, câmera, ar ou ventilador, foto do fundador, planta."""
    r = []
    if extra_light:
        r.append({"obj": ["luminaria_tubo"], "onde": "teto", "grade": 2.6})
    r += [
        {"obj": ["extintor"], "onde": "parede_alta"},
        {"obj": ["quadro_alvara"], "onde": "parede_alta"},
        {"obj": ["camera_seguranca"], "onde": "parede_alta", "p": 0.6, "se": {"classe": ["A", "B", "C"]}},
        {"obj": ["ar_condicionado"], "onde": "parede_alta", "p": 0.55, "se": {"classe": ["A", "B"], "clima": ["quente"]}},
        {"obj": ["ventilador_teto"], "onde": "teto", "p": 0.5, "se": {"classe": ["C", "D", "E"], "clima": ["quente"]}},
        {"obj": ["foto_fundador", "calendario_parede"], "onde": "parede_alta", "p": 0.35},
        {"obj": ["planta_vaso", "vaso_planta_grande"], "onde": "canto", "p": 0.35},
    ]
    return r


def W(obj, **kw):
    d = {"obj": obj if isinstance(obj, list) else [obj], "onde": "parede"}
    d.update(kw)
    return d


def R(obj, eixo="frente", corredor=1.1, mx=6, **kw):
    d = {"obj": obj if isinstance(obj, list) else [obj], "onde": "fileiras", "eixo": eixo, "corredor": corredor, "max": mx}
    d.update(kw)
    return d


def job(j, n=1):
    return {"job": j, "vagas": n}


FUNDOS_LOJA = [{"tipo": "estoque", "area": 6.0}, {"tipo": "banheiro_publico", "area": 3.0}]
FUNDOS_COZINHA = [{"tipo": "cozinha_industrial", "area": 9.0}, {"tipo": "estoque", "area": 4.0}, {"tipo": "banheiro_publico", "area": 3.0}]

# ------------------------------------------------------------------ programas
# chave: id do tipo. "fundos" troca os cômodos de trás (estoque, banheiro, copa).
P = {}


def prog(id, nome, horario, dias, piso, parede, empregos, loja, fundos=None, luz=True):
    d = {"nome": nome, "horario": horario, "dias": dias, "piso": piso, "parede": parede, "empregos": empregos, "loja": loja + common(luz)}
    if fundos:
        d["fundos"] = fundos
    P[id] = d


prog("padaria", "Padaria", [5, 21], ALL_DAYS, "ceramica_bege", "azulejo_branco",
     [job("padeiro"), job("atendente_padaria"), job("caixa_padaria")],
     [W("balcao_padaria", chave="balcao", longe_porta=True),
      {"obj": ["estufa_salgados"], "onde": "sobre", "sobre": "balcao"},
      W("prateleira_mercado", n="encher", max=3),
      W("expositor_bebidas", n=[1, 2]),
      W("caixa_balcao", perto_porta=True),
      R(["mesa_lanchonete", "mesa_bar"], "atravessado", 0.9, 4),
      {"obj": ["painel_cardapio"], "onde": "parede_alta"},
      {"obj": ["tv_parede"], "onde": "parede_alta", "p": 0.5}],
     [{"tipo": "producao_padaria", "area": 8.0}, {"tipo": "estoque", "area": 4.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("bar", "Bar", [10, 2], ALL_DAYS, "ceramica_vermelha", "azulejo_branco",
     [job("bartender"), job("garcom")],
     [W("balcao_bar", chave="balcao", longe_porta=True),
      W("prateleira_bebidas", frente="balcao"),
      W(["freezer_horizontal"], n=[1, 2]),
      W("expositor_bebidas", p=0.6),
      R(["mesa_bar", "mesa_plastico"], "atravessado", 0.9, 6),
      {"obj": ["sinuca"], "onde": "centro", "p": 0.45},
      {"obj": ["tv_parede"], "onde": "parede_alta", "p": 0.85},
      {"obj": ["bandeira_time"], "onde": "parede_alta", "p": 0.6},
      {"obj": ["poster", "calendario_parede"], "onde": "parede_alta", "n": [1, 2]}],
     [{"tipo": "estoque", "area": 4.0}, {"tipo": "banheiro_publico", "area": 3.0}, {"tipo": "copa", "area": 3.0}])

prog("restaurante", "Restaurante por quilo", [11, 16], WEEK, "porcelanato", "tinta_off_white",
     [job("cozinheiro"), job("auxiliar_cozinha"), job("garcom"), job("caixa_restaurante")],
     [W("buffet_self_service", chave="buffet", longe_porta=True),
      W("balanca_mercado", frente="buffet"),
      W("caixa_registradora", perto_porta=True),
      W("expositor_bebidas", n=[1, 2]),
      R("mesa_restaurante", "atravessado", 1.0, 12),
      {"obj": ["tv_parede"], "onde": "parede_alta", "p": 0.6},
      {"obj": ["quadro_paisagem", "quadro_mar"], "onde": "parede_alta", "n": [1, 3]}],
     FUNDOS_COZINHA + [{"tipo": "vestiario", "area": 3.0}])

prog("pizzaria", "Pizzaria", [18, 24], ALL_DAYS, "ceramica_rustica", "tijolo_aparente",
     [job("pizzaiolo"), job("garcom"), job("entregador")],
     [W("forno_pizza", chave="forno", longe_porta=True),
      W(["balcao_bar", "balcao_padaria"], frente="forno"),
      W("caixa_balcao", perto_porta=True),
      W("expositor_bebidas"),
      R("mesa_restaurante", "atravessado", 1.0, 10),
      {"obj": ["painel_cardapio"], "onde": "parede_alta"},
      {"obj": ["quadro_paisagem", "foto_fundador"], "onde": "parede_alta", "n": [1, 2]}],
     FUNDOS_COZINHA)

prog("acaiteria", "Açaí e sorvete", [11, 23], ALL_DAYS, "porcelanato", "tinta_lilas",
     [job("atendente_lanchonete", 2)],
     [W("freezer_sorvete", chave="balcao", longe_porta=True),
      W("caixa_balcao", perto_porta=True),
      W("expositor_bebidas"),
      R(["mesa_lanchonete"], "atravessado", 0.9, 5),
      {"obj": ["painel_cardapio"], "onde": "parede_alta"}],
     FUNDOS_LOJA)

prog("hortifruti", "Hortifrúti", [7, 20], WEEK, "ceramica_antiderrapante", "tinta_verde_agua",
     [job("caixa_mercado"), job("repositor")],
     [W("caixa_mercado", chave="caixa", perto_porta=True),
      W("balanca_mercado", frente="caixa"),
      W(["expositor_refrigerado"], p=0.6),
      R("banca_hortifruti", "frente", 1.1, 8, quebra=4),
      W("cestas_mercado", perto_porta=True)],
     [{"tipo": "estoque", "area": 5.0}, {"tipo": "camara_fria", "area": 3.0}])

prog("agencia_banco", "Agência bancária", [10, 16], WORKDAYS, "porcelanato_grande", "tinta_cinza_claro",
     [job("caixa_banco", 2), job("gerente_banco"), job("vigilante")],
     [W("guiche_banco", chave="guiche", longe_porta=True, n=[2, 3]),
      W("caixa_eletronico", perto_porta=True, n=[2, 4]),
      W("mesa_gerente", n=[1, 3]),
      W("cadeira_espera", n=[1, 3]),
      {"obj": ["painel_senha"], "onde": "parede_alta"},
      W("detector_metais", perto_porta=True, p=0.7)],
     [{"tipo": "escritorio_loja", "area": 6.0}, {"tipo": "banheiro_publico", "area": 3.0}, {"tipo": "copa", "area": 3.0}])

prog("pet_shop", "Pet shop", [9, 19], WEEK, "porcelanato", "tinta_azul_claro",
     [job("atendente_pet"), job("tosador")],
     [W("balcao_vitrine", chave="caixa", perto_porta=True),
      W("estante_racao", n="encher", max=3),
      W("gaiola_passaros", n=[1, 3]),
      W("aquario", p=0.6),
      W(["cama_cachorro", "pote_racao"], n=[1, 3])],
     [{"tipo": "banho_tosa", "area": 6.0}, {"tipo": "estoque", "area": 3.0}])

prog("papelaria", "Papelaria e copiadora", [8, 19], WEEK, "piso_vinilico", "tinta_branca",
     [job("vendedor_loja"), job("operador_copiadora")],
     [W("balcao_vitrine", chave="caixa", longe_porta=True),
      W("prateleira_mercado", n="encher", max=5),
      W("copiadora", n=[1, 2]),
      W("impressora", p=0.6),
      W("mochila_escolar", p=0.5)],
     FUNDOS_LOJA)

prog("otica", "Ótica", [9, 19], WEEK, "porcelanato", "tinta_off_white",
     [job("vendedor_otica"), job("optometrista")],
     [W("balcao_vitrine_oculos", chave="caixa", longe_porta=True),
      W("expositor_oculos", n="encher", max=4),
      W("espelho_parede", n=[1, 2]),
      W("mesa_gerente", p=0.7),
      W("cadeira_espera")],
     [{"tipo": "consultorio", "area": 6.0}, {"tipo": "estoque", "area": 3.0}])

prog("material_construcao", "Material de construção", [7, 18], WEEK, "cimento_queimado", "tinta_cinza",
     [job("vendedor_material"), job("estoquista"), job("caixa_mercado")],
     [W("caixa_registradora", chave="caixa", perto_porta=True),
      W("estante_tintas", n="encher", max=3),
      R("estante_aco", "frente", 1.2, 8),
      W(["saco_cimento", "pilha_tijolos"], n=[2, 4]),
      W("carrinho_mao", p=0.6)],
     [{"tipo": "almoxarifado", "area": 8.0}, {"tipo": "escritorio_loja", "area": 3.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("autopecas", "Autopeças", [8, 18], WEEK, "cimento_queimado", "tinta_cinza_claro",
     [job("balconista_autopecas", 2)],
     [W("balcao_autopecas", chave="caixa", longe_porta=True),
      W("estante_aco", n="encher", max=6),
      W("pilha_pneus", n=[1, 2]),
      W("tambores_oleo", p=0.5),
      {"obj": ["poster"], "onde": "parede_alta", "p": 0.6}],
     FUNDOS_LOJA)

prog("oficina_mecanica", "Oficina mecânica", [8, 18], WEEK, "piso_industrial", "tinta_cinza",
     [job("mecanico", 2), job("auxiliar_mecanico"), job("recepcionista_oficina")],
     [W("elevador_automotivo", chave="elevador", n=[1, 3], longe_porta=True),
      W("balcao_recepcao", perto_porta=True),
      W("bancada_ferramentas", n="encher", max=3),
      W("mesa_alinhamento", p=0.5),
      W(["compressor_ar", "caixa_ferramentas"], n=[1, 3]),
      W(["pilha_pneus", "tambores_oleo"], n=[1, 3]),
      W("armario_aco", p=0.6),
      {"obj": ["calendario_parede", "poster"], "onde": "parede_alta", "n": [1, 2]}],
     [{"tipo": "escritorio_loja", "area": 4.0}, {"tipo": "almoxarifado", "area": 5.0}, {"tipo": "vestiario", "area": 3.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("borracharia", "Borracharia", [7, 19], WEEK, "cimento_queimado", "tinta_descascada",
     [job("borracheiro")],
     [W("pilha_pneus", n=[2, 4], chave="pneus"),
      W("compressor_ar"),
      W(["bancada_ferramentas", "caixa_ferramentas"], n=[1, 2]),
      W("cadeira_plastico", n=[1, 2]),
      {"obj": ["calendario_parede"], "onde": "parede_alta", "p": 0.6}],
     None, luz=False)

prog("igreja_evangelica", "Igreja", [18, 22], [0, 2, 4, 6], "ceramica_branca", "tinta_branca",
     [job("pastor"), job("obreiro")],
     [W("pulpito", chave="altar", longe_porta=True),
      W("instrumentos_louvor", frente="altar", p=0.85),
      R(["banco_igreja", "cadeira_plastico"], "frente", 0.9, 14, central=True),
      W("aparelho_som", p=0.7),
      {"obj": ["ventilador_teto"], "onde": "teto", "n": [1, 3]}],
     [{"tipo": "escritorio", "area": 4.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("distribuidora_bebidas", "Distribuidora de bebidas", [9, 23], ALL_DAYS, "cimento_queimado", "tinta_cinza",
     [job("atendente_distribuidora"), job("entregador")],
     [W("caixa_balcao", chave="caixa", perto_porta=True),
      R("paleteira_caixas", "frente", 1.1, 6),
      W("freezer_horizontal", n=[1, 3]),
      W("expositor_bebidas", n="encher", max=3),
      W(["mesa_plastico"], p=0.5)],
     [{"tipo": "estoque", "area": 8.0}])

prog("lavanderia", "Lavanderia", [8, 19], WEEK, "ceramica_branca", "azulejo_branco",
     [job("atendente_lavanderia", 2)],
     [W("balcao_recepcao", chave="balcao", perto_porta=True),
      W("lavadora_industrial", n=[2, 4]),
      W("secadora_industrial", n=[1, 3]),
      W("arara_lavanderia", n=[1, 2]),
      W("tabua_passar", p=0.8)],
     [{"tipo": "estoque", "area": 3.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("floricultura", "Floricultura", [8, 19], ALL_DAYS, "ceramica_rustica", "tinta_verde_agua",
     [job("florista")],
     [W("caixa_balcao", chave="caixa", perto_porta=True),
      W("baldes_flores", n="encher", max=4),
      W(["vaso_planta_grande", "planta_vaso"], n=[2, 4]),
      W("vaso_flores", n=[1, 3])],
     [{"tipo": "estoque", "area": 3.0}])

prog("clinica_odonto", "Consultório odontológico", [8, 19], WEEK, "porcelanato", "tinta_branca",
     [job("dentista"), job("auxiliar_saude_bucal"), job("recepcionista")],
     [W("balcao_recepcao", chave="balcao", longe_porta=True),
      W("cadeira_espera", n=[1, 3]),
      {"obj": ["tv_parede"], "onde": "parede_alta", "p": 0.7},
      {"obj": ["quadro_abstrato", "quadro_flores"], "onde": "parede_alta", "n": [1, 2]}],
     [{"tipo": "consultorio_odonto", "area": 9.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("assistencia_celular", "Celulares e assistência técnica", [9, 19], WEEK, "porcelanato", "tinta_branca",
     [job("tecnico_celular"), job("vendedor_loja")],
     [W("balcao_vitrine_celular", chave="caixa", longe_porta=True),
      W("painel_acessorios", n="encher", max=3),
      W("bancada_informatica", p=0.6)],
     [{"tipo": "bancada_conserto", "area": 4.0}])

prog("loja_calcados", "Loja de calçados", [9, 19], WEEK, "porcelanato", "tinta_off_white",
     [job("vendedor_loja", 2)],
     [W("caixa_registradora", chave="caixa", longe_porta=True),
      W("prateleira_calcados", n="encher", max=6),
      {"obj": ["banqueta"], "onde": "centro", "n": [1, 3]},
      W("espelho_parede", n=[1, 2])],
     FUNDOS_LOJA)

prog("loja_moveis", "Móveis e eletrodomésticos", [9, 19], WEEK, "porcelanato_grande", "tinta_off_white",
     [job("vendedor_loja", 3), job("caixa_mercado")],
     [W("mesa_gerente", chave="caixa", perto_porta=True),
      W(["sofa_3", "sofa_retratil", "sofa_2"], n=[2, 4]),
      W(["geladeira_duplex", "geladeira"], n=[1, 3]),
      W(["fogao", "maquina_lavar"], n=[1, 3]),
      W(["rack_tv_lcd", "tv_rack"], n=[1, 2]),
      {"obj": ["mesa_jantar_6", "mesa_jantar_4"], "onde": "centro", "n": [1, 2]},
      W(["guarda_roupa_6p", "guarda_roupa_2p"], p=0.7),
      {"obj": ["cama_casal_box", "cama_queen"], "onde": "centro", "p": 0.8}],
     [{"tipo": "almoxarifado", "area": 8.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("perfumaria", "Perfumaria e cosméticos", [9, 20], WEEK, "porcelanato", "tinta_rosa",
     [job("vendedor_loja", 2)],
     [W("balcao_vitrine_perfume", chave="caixa", longe_porta=True),
      W("prateleira_farmacia", n="encher", max=5),
      W("espelho_parede", n=[1, 2])],
     FUNDOS_LOJA)

prog("joalheria", "Joalheria", [10, 18], WEEK, "marmore_branco", "tinta_off_white",
     [job("vendedor_joalheria", 2), job("seguranca")],
     [W("balcao_vitrine_joias", chave="caixa", n=[2, 3]),
      W("cofre"),
      W("espelho_parede"),
      {"obj": ["camera_seguranca"], "onde": "parede_alta", "n": [1, 2]},
      {"obj": ["lustre"], "onde": "teto", "p": 0.6}],
     [{"tipo": "escritorio_loja", "area": 4.0}])

prog("autoescola", "Autoescola", [8, 20], WEEK, "piso_vinilico", "tinta_azul_claro",
     [job("instrutor_autoescola", 2), job("recepcionista")],
     [W("balcao_recepcao", chave="balcao", perto_porta=True),
      W("simulador_direcao", n=[1, 2]),
      W("cadeira_espera", n=[1, 2]),
      {"obj": ["poster"], "onde": "parede_alta", "n": [1, 3]}],
     [{"tipo": "sala_aula", "area": 12.0}, {"tipo": "banheiro_publico", "area": 3.0}])

prog("variedades", "Bazar e utilidades", [8, 19], WEEK, "ceramica_cinza", "tinta_branca",
     [job("vendedor_loja"), job("caixa_mercado")],
     [W("caixa_registradora", chave="caixa", perto_porta=True),
      W("prateleira_mercado", n="encher", max=6),
      R("gondola_alta", "frente", 1.1, 6, quebra=4)],
     FUNDOS_LOJA)

prog("serralheria", "Serralheria", [7, 17], WEEK, "piso_industrial", "tinta_cinza",
     [job("serralheiro", 2)],
     [W("bancada_ferramentas", chave="bancada", n="encher", max=4),
      W(["compressor_ar", "caixa_ferramentas"], n=[1, 3]),
      W(["armario_aco", "estante_aco"], n=[1, 3]),
      W("balcao_recepcao", perto_porta=True, p=0.6)],
     [{"tipo": "escritorio_loja", "area": 3.0}, {"tipo": "banheiro_publico", "area": 3.0}])

COMODOS = {
    "_doc": "Cômodos dos fundos dos comércios de rua (tools/content/comercio.py).",
    "banho_tosa": {"min": 4, "janela": "basculante", "molhado": True, "privado": 1, "luz": "#f2f6ff"},
    "bancada_conserto": {"min": 2, "janela": "nao", "privado": 2, "luz": "#f2f6ff"},
}
ARRANJOS = {
    "_doc": "Móveis dos cômodos novos dos comércios de rua.",
    "banho_tosa": [W("banheira_pet", chave="banheira"), W(["bancada_pia", "armario_aereo"], p=0.8), W("estante_aco", p=0.5),
                   {"obj": ["luminaria_tubo"], "onde": "teto", "grade": 2.6}],
    "bancada_conserto": [W("bancada_informatica", chave="bancada"), W(["estante_aco", "armario_aco"], n=[1, 2]),
                         {"obj": ["luminaria_tubo"], "onde": "teto", "grade": 2.6}],
}

# ------------------------------------------------------------------ distribuição no mapa
# por: moradores por unidade no bairro (cota). peso: preenche as lojas que sobrarem.
# area: [mín, máx] m² da caixa do prédio. em: "loja" (comércio de rua), "galpao".
# estilo/classe: multiplicador da cota ou do peso (0 = nunca).
CENTRO = ["centro_historico", "centro_alto", "eixo"]
TIPOS = {
    # cotas
    "padaria": {"por": 2600, "area": [40, 400], "classe": {"A": 0.7}},
    "farmacia": {"por": 3500, "area": [35, 500], "estilo": {"centro_historico": 1.6}},
    "acougue": {"por": 6000, "area": [30, 250], "classe": {"A": 0.4}},
    "hortifruti": {"por": 9000, "area": [60, 500], "estilo": {"favela": 0.4}},
    "loterica": {"por": 12000, "area": [30, 200], "estilo": {"centro_historico": 2.0, "favela": 0.5}},
    "agencia_banco": {"por": 22000, "area": [120, 900], "estilo": {"centro_historico": 3.0, "favela": 0, "palafitas": 0, "vila": 0.5}, "classe": {"E": 0}},
    "restaurante": {"por": 4500, "area": [70, 700], "estilo": {"centro_historico": 2.5, "industrial": 2.0, "porto": 2.0, "orla_alta": 1.5}},
    "pizzaria": {"por": 6000, "area": [60, 500]},
    "acaiteria": {"por": 9000, "area": [30, 250], "estilo": {"orla_alta": 2.0}},
    "pet_shop": {"por": 11000, "area": [40, 300], "classe": {"A": 2.0, "B": 1.5, "D": 0.4, "E": 0}},
    "papelaria": {"por": 11000, "area": [30, 250], "estilo": {"centro_historico": 1.5}},
    "otica": {"por": 16000, "area": [30, 250], "estilo": {"centro_historico": 3.0, "favela": 0}},
    "material_construcao": {"por": 12000, "area": [100, 1500], "estilo": {"favela": 1.6, "orla_alta": 0.2, "condominio": 0}},
    "autopecas": {"por": 18000, "area": [50, 400], "estilo": {"industrial": 2.5, "orla_alta": 0, "condominio": 0}},
    "oficina_mecanica": {"por": 9000, "area": [90, 3000], "em": ["loja", "galpao"], "estilo": {"industrial": 3.0, "orla_alta": 0, "condominio": 0, "mansoes": 0}},
    "borracharia": {"por": 14000, "area": [25, 200], "classe": {"A": 0, "B": 0.4}},
    "igreja_evangelica": {"por": 3200, "area": [40, 2000], "em": ["loja", "galpao"], "estilo": {"favela": 2.2, "palafitas": 2.0, "conjunto": 1.6, "orla_alta": 0.2, "condominio": 0, "mansoes": 0}, "classe": {"A": 0.2, "B": 0.6}},
    "distribuidora_bebidas": {"por": 10000, "area": [60, 3000], "em": ["loja", "galpao"], "estilo": {"favela": 1.6, "porto": 1.5}},
    "lavanderia": {"por": 18000, "area": [40, 300], "classe": {"A": 2.5, "B": 1.5, "D": 0.3, "E": 0}},
    "floricultura": {"por": 25000, "area": [30, 250], "classe": {"A": 2.0, "D": 0.4, "E": 0}},
    "clinica_odonto": {"por": 9000, "area": [50, 400], "classe": {"A": 1.8, "E": 0.3}},
    "assistencia_celular": {"por": 9000, "area": [20, 200], "estilo": {"centro_historico": 2.5, "favela": 1.4}},
    "loja_calcados": {"por": 14000, "area": [40, 400], "estilo": {"centro_historico": 3.0}},
    "loja_moveis": {"por": 28000, "area": [180, 2000], "estilo": {"centro_historico": 2.0, "favela": 0.3}},
    "perfumaria": {"por": 20000, "area": [30, 250], "estilo": {"centro_historico": 2.5, "orla_alta": 1.5}},
    "joalheria": {"por": 45000, "area": [25, 200], "estilo": {"centro_historico": 4.0, "orla_alta": 2.0, "favela": 0, "palafitas": 0, "conjunto": 0}, "classe": {"D": 0, "E": 0}},
    "autoescola": {"por": 30000, "area": [70, 400], "estilo": {"centro_historico": 2.0, "favela": 0.3}},
    "serralheria": {"por": 30000, "area": [90, 3000], "em": ["galpao", "loja"], "estilo": {"industrial": 3.0, "favela": 1.4, "orla_alta": 0, "condominio": 0}},
    # quem preenche o resto
    "bar": {"peso": 30, "area": [20, 400], "estilo": {"favela": 1.6, "palafitas": 1.6, "orla_alta": 0.6, "condominio": 0.3}, "classe": {"A": 0.5}},
    "mercadinho": {"peso": 18, "area": [40, 600], "estilo": {"favela": 1.3}},
    "lanchonete": {"peso": 16, "area": [25, 300], "estilo": {"centro_historico": 1.6, "orla_alta": 1.3}},
    "salao": {"peso": 14, "area": [25, 250]},
    "barbearia": {"peso": 10, "area": [20, 150], "estilo": {"favela": 1.4}},
    "loja_roupa": {"peso": 12, "area": [30, 600], "estilo": {"centro_historico": 3.0, "favela": 0.6}},
    "variedades": {"peso": 7, "area": [40, 800], "estilo": {"centro_historico": 2.0}},
}
# galpão que não virou nada da lista continua galpão (depósito, transportadora)
GALPAO_LIVRE = 0.45

NOMES = {
    "padaria": ["Panificadora {santo}", "Padaria {bairro}", "Padaria e Confeitaria {sobrenome}", "Panificadora Nova {bairro}",
                "Padaria {sobrenome}", "Panificadora Estrela", "Padaria Real", "Padaria Primavera", "Panificadora Ideal"],
    "farmacia": ["Drogaria {santo}", "Farmácia {sobrenome}", "Drogaria {bairro}", "Farmácia Popular {bairro}", "Drogaria Nova Aurora",
                 "Farmácia Central", "Drogaria Bem-Estar", "Farmácia {nome_f}"],
    "acougue": ["Açougue {sobrenome}", "Casa de Carnes {sobrenome}", "Açougue do {apelido}", "Casa de Carnes {bairro}", "Açougue Boi de Ouro"],
    "hortifruti": ["Hortifrúti {bairro}", "Sacolão {sobrenome}", "Hortifrúti Colheita", "Sacolão da Feira", "Frutas e Verduras {sobrenome}"],
    "loterica": ["Lotérica {bairro}", "Casa Lotérica {santo}", "Lotérica Trevo", "Lotérica Sorte Grande", "Lotérica {sobrenome}"],
    "agencia_banco": ["Banco Atlântico · Agência {bairro}", "Caixa Popular · Agência {bairro}", "Banco Costa Verde · Agência {bairro}",
                      "Banco do Litoral · Agência {bairro}"],
    "restaurante": ["Restaurante {sobrenome}", "Restaurante e Lanchonete {santo}", "Comida Caseira da {nome_f}", "Restaurante {bairro}",
                    "Cantina {sobrenome}", "Restaurante Sabor de Casa", "Restaurante do {apelido}"],
    "pizzaria": ["Pizzaria {sobrenome}", "Pizzaria {bairro}", "Pizzaria Forno a Lenha", "Pizzaria Napolitana", "Pizzaria e Esfiharia {sobrenome}",
                 "Pizzaria Bella Massa"],
    "acaiteria": ["Açaí {bairro}", "Açaí e Sorvetes {sobrenome}", "Sorveteria {santo}", "Açaí da Praia", "Sorveteria Gelato"],
    "pet_shop": ["Pet Shop {bairro}", "Casa de Rações {sobrenome}", "Pet Center {bairro}", "Rações e Pet {sobrenome}", "Clínica e Pet Amigo Fiel"],
    "papelaria": ["Papelaria {bairro}", "Papelaria e Copiadora {sobrenome}", "Papelaria Central", "Copiadora {santo}", "Papelaria Estudante"],
    "otica": ["Ótica {sobrenome}", "Ótica {bairro}", "Ótica Visão", "Ótica Central", "Ótica {santo}"],
    "material_construcao": ["Depósito {sobrenome}", "Materiais de Construção {bairro}", "Casa do Construtor {sobrenome}", "Depósito {santo}",
                            "Madeireira e Materiais {sobrenome}"],
    "autopecas": ["Autopeças {sobrenome}", "Autopeças {bairro}", "Distribuidora de Peças {sobrenome}", "Autopeças Estrada"],
    "oficina_mecanica": ["Oficina do {apelido}", "Auto Mecânica {sobrenome}", "Centro Automotivo {bairro}", "Oficina {sobrenome}",
                         "Mecânica {santo}", "Auto Center {sobrenome}"],
    "borracharia": ["Borracharia do {apelido}", "Borracharia {sobrenome}", "Borracharia {bairro}"],
    "igreja_evangelica": ["{lista:denominacao} {lista:igreja}", "{lista:denominacao} {lista:igreja} · {bairro}", "{lista:denominacao} · {bairro}",
                          "{lista:denominacao} {lista:igreja}"],
    "distribuidora_bebidas": ["Distribuidora {sobrenome}", "Depósito de Bebidas {bairro}", "Distribuidora do {apelido}", "Adega {sobrenome}"],
    "lavanderia": ["Lavanderia {bairro}", "Lavanderia {sobrenome}", "Lavanderia Bolha de Sabão", "Lavanderia Express {bairro}"],
    "floricultura": ["Floricultura {santo}", "Floricultura {sobrenome}", "Flores {bairro}", "Floricultura Jardim"],
    "clinica_odonto": ["Clínica Odontológica {sobrenome}", "Consultório Dr. {sobrenome}", "Consultório Dra. {sobrenome}", "Odonto {bairro}",
                       "Clínica Sorriso {bairro}"],
    "assistencia_celular": ["Celulares {bairro}", "Assistência Técnica {sobrenome}", "Cell {bairro}", "Conserto de Celulares do {apelido}",
                            "Mundo Celular"],
    "loja_calcados": ["Calçados {sobrenome}", "Calçados {bairro}", "Sapataria {santo}", "Calçados Passo Firme", "Casa dos Calçados"],
    "loja_moveis": ["Móveis {sobrenome}", "Móveis e Eletro {bairro}", "Casa {sobrenome} Móveis", "Lojas Lar Feliz", "Móveis Bom Preço"],
    "perfumaria": ["Perfumaria {bairro}", "Cosméticos {sobrenome}", "Perfumaria Essência", "Beleza {bairro}"],
    "joalheria": ["Joalheria {sobrenome}", "Joias {sobrenome}", "Relojoaria e Joalheria {sobrenome}"],
    "autoescola": ["Autoescola {bairro}", "Centro de Formação de Condutores {sobrenome}", "Autoescola {santo}", "Autoescola Direção"],
    "serralheria": ["Serralheria {sobrenome}", "Serralheria {bairro}", "Serralheria do {apelido}"],
    "bar": ["Bar do {apelido}", "Bar da {nome_f}", "Bar {bairro}", "Bar e Mercearia {sobrenome}", "Boteco do {apelido}", "Bar {sobrenome}",
            "Bar do {nome_m}", "Bar e Petiscaria {santo}"],
    "mercadinho": ["Mercadinho {sobrenome}", "Mercearia {santo}", "Minimercado {bairro}", "Mercadinho do {apelido}", "Mercearia {sobrenome}"],
    "lanchonete": ["Lanchonete {sobrenome}", "Lanchonete {bairro}", "Pastelaria {sobrenome}", "Lanchonete do {apelido}", "Lanches {santo}"],
    "salao": ["Salão da {nome_f}", "Studio {nome_f}", "Salão de Beleza {bairro}", "Cabeleireiros {sobrenome}", "Espaço {nome_f}"],
    "barbearia": ["Barbearia do {apelido}", "Barbearia {sobrenome}", "Barbearia {bairro}", "Barbearia Navalha"],
    "loja_roupa": ["Modas {nome_f}", "Confecções {sobrenome}", "Boutique {nome_f}", "Moda {bairro}", "Loja {sobrenome}"],
    "variedades": ["Bazar {sobrenome}", "Utilidades {bairro}", "Bazar e Presentes {santo}", "Casa {sobrenome} Utilidades"],
}

LISTAS = {
    "denominacao": ["Igreja Evangélica Assembleia de Deus", "Igreja Pentecostal", "Igreja Batista", "Comunidade Evangélica", "Ministério",
                    "Igreja Cristã Evangélica", "Igreja Evangélica Pentecostal", "Igreja do Evangelho Pleno", "Igreja Missionária",
                    "Igreja Presbiteriana", "Igreja Metodista Livre", "Assembleia Cristã"],
    "igreja": ["Fonte da Vida", "Monte Sião", "Chama Viva", "Novo Tempo", "Ágape", "Rocha Eterna", "Shalom", "Betel", "Monte das Oliveiras",
               "Vale de Bênçãos", "Nova Aliança", "Peniel", "Maranata", "Getsêmani", "Rio de Águas Vivas", "Porta Estreita", "Luz do Mundo",
               "Videira", "Sal da Terra", "Filadélfia", "Jerusalém", "Monte Horebe", "Árvore da Vida", "Bom Pastor", "Cordeiro de Deus",
               "Nova Jerusalém", "Pão da Vida", "Templo da Graça", "Seara", "Boas Novas"],
}

LETREIRO = {  # fundo, texto
    "padaria": ["#7a3a1a", "#f8e8c0"], "farmacia": ["#1f7a3a", "#ffffff"], "acougue": ["#8a1a1a", "#ffffff"], "hortifruti": ["#2f7a2a", "#f8f0a0"],
    "loterica": ["#1a4a8a", "#f8d020"], "agencia_banco": ["#123a6a", "#ffffff"], "restaurante": ["#5a2a1a", "#f8e8c0"],
    "pizzaria": ["#1a5a2a", "#ffffff"], "acaiteria": ["#4a1a5a", "#ffffff"], "pet_shop": ["#2a7ac0", "#ffffff"], "papelaria": ["#e8e8e2", "#1a3a8a"],
    "otica": ["#1a1a1a", "#ffffff"], "material_construcao": ["#e86a1a", "#1a1a1a"], "autopecas": ["#1a1a1a", "#f8d020"],
    "oficina_mecanica": ["#2a2a2a", "#f8f8f8"], "borracharia": ["#f8d020", "#1a1a1a"], "igreja_evangelica": ["#f2f2ee", "#1a2a5a"],
    "distribuidora_bebidas": ["#c8302a", "#ffffff"], "lavanderia": ["#2a8ad8", "#ffffff"], "floricultura": ["#f2f2ee", "#2a6a3a"],
    "clinica_odonto": ["#f2f6f8", "#1a6a8a"], "assistencia_celular": ["#1a1a1a", "#5ac8f8"], "loja_calcados": ["#3a2a1a", "#f8e8c0"],
    "loja_moveis": ["#1a3a6a", "#f8d020"], "perfumaria": ["#f2e2ea", "#6a1a4a"], "joalheria": ["#1a1a1a", "#e8c870"],
    "autoescola": ["#f8d020", "#1a3a8a"], "serralheria": ["#3a3a3a", "#f8f8f8"], "bar": ["#2a1a1a", "#f8c040"],
    "mercadinho": ["#c8302a", "#ffffff"], "lanchonete": ["#e86a1a", "#ffffff"], "salao": ["#f2e2ea", "#8a1a4a"], "barbearia": ["#1a1a1a", "#f2f2ee"],
    "loja_roupa": ["#f2f2ee", "#2a2a2a"], "variedades": ["#f8d020", "#c8302a"],
}

# ------------------------------------------------------------------ o que cada um vende ou faz
# objeto: tag do móvel que atende. quando: condição (hora mínima/máxima, ferido, tem item).
# item: compra (vai para a sacola ou é consumido na hora com "na_hora"). servico: ação do jogo.
V = {
    "padaria": [{"objeto": "balcao_padaria", "ate": 10.5, "item": "cafe_com_pao", "na_hora": True},
                {"objeto": "balcao_padaria", "item": "coxinha", "na_hora": True},
                {"objeto": "caixa", "item": "pao_frances"}],
    "lanchonete": [{"objeto": "caixa", "item": "pastel", "na_hora": True}, {"objeto": "balcao_padaria", "item": "coxinha", "na_hora": True},
                   {"objeto": "balcao_bar", "item": "refrigerante", "na_hora": True}],
    "bar": [{"objeto": "balcao_bar", "item": "cerveja", "na_hora": True}, {"objeto": "mesa_bar", "item": "porcao_calabresa", "na_hora": True},
            {"objeto": "caixa", "item": "cerveja"}],
    "restaurante": [{"objeto": "buffet", "item": "refeicao_quilo", "na_hora": True}, {"objeto": "caixa", "item": "marmita"}],
    "pizzaria": [{"objeto": "balcao_bar", "item": "pizza_grande"}, {"objeto": "balcao_padaria", "item": "pizza_grande"},
                 {"objeto": "caixa", "item": "pizza_grande"}, {"objeto": "mesa_refeicao", "item": "pizza_media", "na_hora": True}],
    "acaiteria": [{"objeto": "sorveteria", "item": "acai_tigela", "na_hora": True}, {"objeto": "caixa", "item": "sorvete_casquinha", "na_hora": True}],
    "mercadinho": [{"objeto": "caixa", "item": "compras_rapidas"}],
    "hortifruti": [{"objeto": "caixa", "item": "sacola_frutas"}],
    "acougue": [{"objeto": "acougue", "item": "carne_churrasco"}, {"objeto": "caixa", "item": "carne_churrasco"}],
    "distribuidora_bebidas": [{"objeto": "caixa", "item": "engradado_cerveja"}],
    "farmacia": [{"objeto": "caixa", "ferido": True, "item": "kit_curativo", "servico": "curar", "cura": 25},
                 {"objeto": "caixa", "item": "analgesico"}],
    "pet_shop": [{"objeto": "caixa", "item": "racao"}],
    "papelaria": [{"objeto": "caixa", "item": "material_escolar"}, {"objeto": "eletronico", "servico": "copias", "rotulo": "Tirar cópias", "preco": 4, "min": 5}],
    "otica": [{"objeto": "otica", "item": "oculos_sol"}, {"objeto": "caixa", "item": "oculos_sol"}],
    "material_construcao": [{"objeto": "caixa", "item": "saco_cimento_compra"}],
    "autopecas": [{"objeto": "caixa", "item": "oleo_motor"}],
    "oficina_mecanica": [{"objeto": "recepcao", "servico": "consertar_carro"}, {"objeto": "elevador", "servico": "consertar_carro"}],
    "borracharia": [{"objeto": "oficina", "servico": "consertar_carro", "fator": 0.35}],
    "serralheria": [],
    "igreja_evangelica": [],
    "lavanderia": [{"objeto": "recepcao", "servico": "lavar_roupa", "rotulo": "Deixar roupa para lavar", "preco": 45, "min": 10}],
    "floricultura": [{"objeto": "caixa", "item": "buque_flores"}],
    "clinica_odonto": [{"objeto": "recepcao", "servico": "consulta_dentista", "rotulo": "Marcar consulta com o dentista", "preco": 180, "min": 50}],
    "assistencia_celular": [{"objeto": "caixa", "tem": "celular_molhado", "servico": "consertar_celular", "rotulo": "Consertar o celular molhado", "preco": 220, "min": 40},
                            {"objeto": "caixa", "item": "capinha_celular"}],
    "loja_calcados": [{"objeto": "caixa", "item": "tenis"}],
    "loja_roupa": [{"objeto": "caixa", "item": "roupa_nova"}],
    "loja_moveis": [{"objeto": "atendimento", "servico": "olhar_vitrine"}],
    "perfumaria": [{"objeto": "caixa", "item": "perfume"}],
    "joalheria": [{"objeto": "caixa", "item": "relogio_pulso"}],
    "autoescola": [{"objeto": "recepcao", "servico": "matricula_cnh", "rotulo": "Matricular no curso de habilitação", "preco": 2800, "min": 20}],
    "variedades": [{"objeto": "caixa", "item": "utilidades"}],
    "salao": [{"objeto": "salao", "servico": "corte_cabelo", "rotulo": "Cortar o cabelo", "preco": 70, "min": 50}],
    "barbearia": [{"objeto": "barbearia", "servico": "corte_cabelo", "rotulo": "Cortar o cabelo", "preco": 40, "min": 30}],
    "loterica": [{"objeto": "caixa", "servico": "aposta", "preco": 6, "min": 2}],
    "agencia_banco": [{"objeto": "atendimento_banco", "servico": "banco"}, {"objeto": "caixa_eletronico", "servico": "banco"}],
}

# itens novos: [id, nome, tipo, fome, preço, kcal, água, proteína, porções]
ITENS = [
    ["cafe_com_pao", "Pão na chapa e café com leite", "comida", 0.3, 12, 380, 0.2, 10, 1],
    ["pastel", "Pastel de carne e caldo de cana", "comida", 0.35, 16, 520, 0.3, 14, 1],
    ["refrigerante", "Refrigerante em lata", "comida", 0.05, 6, 140, 0.33, 0, 1],
    ["porcao_calabresa", "Porção de calabresa acebolada", "comida", 0.45, 38, 900, 0.05, 40, 1],
    ["refeicao_quilo", "Prato do restaurante por quilo", "comida", 0.7, 36, 820, 0.2, 42, 1],
    ["pizza_grande", "Pizza grande para viagem", "comida", 0.5, 68, 700, 0.05, 30, 4],
    ["pizza_media", "Pizza média no salão", "comida", 0.75, 52, 1100, 0.05, 44, 1],
    ["acai_tigela", "Tigela de açaí com granola", "comida", 0.35, 24, 560, 0.25, 8, 1],
    ["sorvete_casquinha", "Sorvete de casquinha", "comida", 0.1, 9, 220, 0.1, 4, 1],
    ["sacola_frutas", "Sacola de frutas e verduras", "comida", 0.2, 28, 300, 0.4, 4, 5],
    ["carne_churrasco", "Carne para o churrasco", "comida", 0.5, 85, 900, 0.1, 80, 4],
    ["engradado_cerveja", "Engradado de cerveja", "comida", 0.05, 96, 150, 0.04, 1, 12],
    ["kit_curativo", "Curativo e antisséptico", "saude", 0.0, 24, 0, 0, 0, 1],
    ["analgesico", "Caixa de analgésico", "saude", 0.0, 14, 0, 0, 0, 1],
    ["racao", "Saco de ração", "casa", 0.0, 95, 0, 0, 0, 1],
    ["material_escolar", "Caderno, canetas e pasta", "casa", 0.0, 32, 0, 0, 0, 1],
    ["oculos_sol", "Óculos de sol", "roupa", 0.0, 140, 0, 0, 0, 1],
    ["saco_cimento_compra", "Saco de cimento", "casa", 0.0, 42, 0, 0, 0, 1],
    ["oleo_motor", "Galão de óleo de motor", "casa", 0.0, 58, 0, 0, 0, 1],
    ["buque_flores", "Buquê de flores", "presente", 0.0, 75, 0, 0, 0, 1],
    ["capinha_celular", "Capinha e película", "casa", 0.0, 40, 0, 0, 0, 1],
    ["tenis", "Par de tênis", "roupa", 0.0, 280, 0, 0, 0, 1],
    ["roupa_nova", "Sacola de roupas", "roupa", 0.0, 160, 0, 0, 0, 1],
    ["perfume", "Perfume", "presente", 0.0, 210, 0, 0, 0, 1],
    ["relogio_pulso", "Relógio de pulso", "presente", 0.0, 650, 0, 0, 0, 1],
    ["utilidades", "Sacola de utilidades para casa", "casa", 0.0, 45, 0, 0, 0, 1],
]

# empregos novos: id, nome, atividade, turno, dias, salário/dia, uniforme, idade
JOBS = [
    ["garcom", "Garçom", "trabalhar_bar", [11, 23], WEEK, 95, "", [18, 66]],
    ["auxiliar_cozinha", "Auxiliar de cozinha", "trabalhar_balcao", [8, 16], WEEK, 85, "", [18, 66]],
    ["caixa_restaurante", "Caixa de restaurante", "trabalhar_caixa", [10, 17], WEEK, 85, "", [18, 66]],
    ["pizzaiolo", "Pizzaiolo", "trabalhar_forno", [17, 24], ALL_DAYS, 120, "", [18, 66]],
    ["caixa_banco", "Caixa de banco", "trabalhar_caixa", [9, 17], WORKDAYS, 160, "social", [20, 60]],
    ["gerente_banco", "Gerente de agência", "trabalhar_mesa", [9, 18], WORKDAYS, 320, "social", [25, 65]],
    ["atendente_pet", "Atendente de pet shop", "trabalhar_caixa", [9, 19], WEEK, 85, "", [18, 60]],
    ["tosador", "Tosador", "trabalhar_servico", [9, 18], WEEK, 95, "", [18, 60]],
    ["operador_copiadora", "Operador de copiadora", "trabalhar_caixa", [8, 18], WEEK, 80, "", [17, 60]],
    ["vendedor_otica", "Vendedor de ótica", "trabalhar_caixa", [9, 19], WEEK, 100, "social", [18, 60]],
    ["optometrista", "Optometrista", "trabalhar_mesa", [9, 18], WEEK, 180, "social", [22, 66]],
    ["vendedor_material", "Vendedor de material de construção", "trabalhar_caixa", [7, 17], WEEK, 95, "", [18, 64]],
    ["balconista_autopecas", "Balconista de autopeças", "trabalhar_caixa", [8, 18], WEEK, 95, "", [18, 64]],
    ["mecanico", "Mecânico", "trabalhar_servico", [8, 18], WEEK, 150, "", [18, 68]],
    ["auxiliar_mecanico", "Auxiliar de mecânico", "trabalhar_servico", [8, 18], WEEK, 85, "", [17, 50]],
    ["recepcionista_oficina", "Recepcionista de oficina", "trabalhar_balcao", [8, 18], WEEK, 90, "", [18, 60]],
    ["borracheiro", "Borracheiro", "trabalhar_servico", [7, 19], WEEK, 100, "", [18, 70]],
    ["pastor", "Pastor", "trabalhar_mesa", [17, 22], [0, 2, 4, 6], 120, "social", [25, 80]],
    ["obreiro", "Obreiro da igreja", "trabalhar_balcao", [17, 22], [0, 2, 4, 6], 40, "social", [18, 80]],
    ["atendente_distribuidora", "Atendente de distribuidora", "trabalhar_caixa", [9, 23], ALL_DAYS, 80, "", [18, 60]],
    ["atendente_lavanderia", "Atendente de lavanderia", "trabalhar_servico", [8, 19], WEEK, 80, "", [18, 64]],
    ["florista", "Florista", "trabalhar_caixa", [8, 19], ALL_DAYS, 90, "", [18, 70]],
    ["auxiliar_saude_bucal", "Auxiliar de saúde bucal", "trabalhar_balcao", [8, 18], WEEK, 95, "saude", [18, 60]],
    ["tecnico_celular", "Técnico de celular", "trabalhar_mesa", [9, 19], WEEK, 120, "", [18, 60]],
    ["vendedor_joalheria", "Vendedor de joalheria", "trabalhar_caixa", [10, 18], WEEK, 140, "social", [20, 64]],
    ["instrutor_autoescola", "Instrutor de autoescola", "trabalhar_mesa", [8, 20], WEEK, 130, "social", [21, 66]],
    ["serralheiro", "Serralheiro", "trabalhar_servico", [7, 17], WEEK, 130, "", [18, 66]],
]

# rótulos dos empregos dos moradores do mapa (vida.json → empregos)
VIDA = {
    "padaria": ["padeiro", "atendente de padaria", "caixa"], "bar": ["dono do bar", "garçom", "balconista"],
    "restaurante": ["cozinheiro", "auxiliar de cozinha", "garçom", "caixa"], "pizzaria": ["pizzaiolo", "garçom", "entregador"],
    "acaiteria": ["atendente"], "hortifruti": ["caixa", "repositor"], "agencia_banco": ["caixa de banco", "gerente", "vigilante"],
    "pet_shop": ["atendente", "tosador"], "papelaria": ["vendedor"], "otica": ["vendedor", "optometrista"],
    "material_construcao": ["vendedor", "estoquista", "caixa"], "autopecas": ["balconista"], "oficina_mecanica": ["mecânico", "auxiliar de mecânico"],
    "borracharia": ["borracheiro"], "igreja_evangelica": ["pastor", "obreiro"], "distribuidora_bebidas": ["atendente", "entregador"],
    "lavanderia": ["atendente"], "floricultura": ["florista"], "clinica_odonto": ["dentista", "auxiliar de saúde bucal", "recepcionista"],
    "assistencia_celular": ["técnico de celular", "vendedor"], "loja_calcados": ["vendedor"], "loja_moveis": ["vendedor", "caixa"],
    "perfumaria": ["vendedor"], "joalheria": ["vendedor", "segurança"], "autoescola": ["instrutor", "recepcionista"],
    "variedades": ["vendedor", "caixa"], "serralheria": ["serralheiro"], "mercadinho": ["caixa", "repositor", "dono do mercadinho"],
    "farmacia": ["balconista de farmácia", "farmacêutico"], "acougue": ["açougueiro"], "loterica": ["atendente de lotérica"],
    "lanchonete": ["chapeiro", "atendente"], "salao": ["cabeleireiro", "manicure"], "barbearia": ["barbeiro"], "loja_roupa": ["vendedor"],
}

# entrega por aplicativo (cotidiano.json → comercios): onde dá para pedir comida
ENTREGA = {
    "restaurante": ["Restaurante", [11, 16], "refeicao_quilo", 6], "pizzaria": ["Pizzaria", [18, 24], "pizza_grande", 7],
    "acaiteria": ["Açaí", [11, 23], "acai_tigela", 5],
}

CFG = {
    "_doc": "Comércio de rua do mapa (gerado por tools/content/comercio.py). O CommercePlan dá a cada loja, sobreloja e galpão "
            "um tipo de negócio, por bairro: primeiro as cotas ('por' moradores, com multiplicadores por estilo e classe), "
            "depois o resto pelos pesos, sem repetir o mesmo tipo colado. O BusinessService usa 'vendas'.",
    "tipos": TIPOS, "galpao_livre": GALPAO_LIVRE, "vizinho_m": 28.0,
    # cidade pequena também tem o básico: com 30 lojas ou mais, nenhuma fica sem estes tipos
    "minimo_cidade": {"lojas": 30, "tipos": ["mercadinho", "padaria", "farmacia", "bar", "oficina_mecanica", "igreja_evangelica"]}, "nomes": NOMES, "listas": LISTAS, "letreiros": LETREIRO, "vendas": V,
    "loteria": {"chance_pequena": 0.06, "premio_pequeno": [20, 120], "chance_grande": 0.0008, "premio_grande": [8000, 40000]},
    "conserto": {"por_ponto": 9, "minimo": 120, "min_por_ponto": 1.2, "raio": 18.0},
    "textos": {
        "fechado": "Fechado agora · abre às %02dh",
        "sem_dinheiro": "Saldo insuficiente.",
        "sem_carro": "Traga o carro até a porta da oficina.",
        "carro_bom": "O mecânico olha o carro e não acha nada para fazer.",
        "copias": "Cópias e impressão prontas.",
        "lavar_roupa": "Roupa deixada para lavar e passar. Fica pronta em dois dias.",
        "consulta_dentista": "Consulta e limpeza feitas. Retorno em seis meses.",
        "matricula_cnh": "Matrícula feita no curso de habilitação. Aulas teóricas às terças e quintas.",
        "consertar_celular": "Celular desmontado, seco e com a placa limpa. Voltou a ligar.",
        "corte_cabelo": "Cabelo cortado e acertado na navalha.",
        "olhar_vitrine": "O vendedor mostra os sofás e as geladeiras e oferece o carnê em doze vezes.",
        "aposta_perdeu": "Aposta registrada. Resultado conferido: nenhum acerto desta vez.",
        "aposta_ganhou": "Aposta premiada: R$ %d na conta.",
    },
}


# ------------------------------------------------------------------ escrita

def dump(path, obj):
    with open(path, "w", encoding="utf-8") as f:
        json.dump(obj, f, ensure_ascii=False, indent=1)
        f.write("\n")


def ids_in(path):
    with open(path, encoding="utf-8") as f:
        return {e["id"] for e in json.load(f)}


def append_list(path, rows):
    """Acrescenta objetos no fim de uma lista JSON sem reformatar o resto do arquivo."""
    have = ids_in(path)
    new = [r for r in rows if r["id"] not in have]
    if not new:
        return 0
    with open(path, encoding="utf-8") as f:
        txt = f.read().rstrip()
    assert txt.endswith("]"), path
    body = txt[:-1].rstrip()
    one_line = "\n {" in txt[:200] or txt.startswith("[\n{")
    sep = ",\n"
    chunks = [json.dumps(r, ensure_ascii=False) for r in new] if one_line else [json.dumps(r, ensure_ascii=False, indent=1) for r in new]
    txt = body + sep + sep.join((" " + c if one_line else c) for c in chunks) + "\n]\n"
    with open(path, "w", encoding="utf-8") as f:
        f.write(txt)
    json.loads(txt)
    return len(new)


def insert_block(path, block, rows, indent="    "):
    """Acrescenta chaves num bloco "block": { ... } (uma chave por linha) sem reformatar."""
    with open(path, encoding="utf-8") as f:
        txt = f.read()
    data = json.loads(txt)
    have = set(data.get(block, {}).keys())
    new = {k: v for k, v in rows.items() if k not in have}
    if not new:
        return 0
    m = re.search(r'\n(\s*)"%s": \{\n' % re.escape(block), txt)
    assert m, (path, block)
    start = m.end()
    close = re.compile(r"\n%s\}" % re.escape(m.group(1)))
    e = close.search(txt, start)
    head = txt[:e.start()].rstrip()
    lines = ",\n".join('%s"%s": %s' % (indent, k, json.dumps(v, ensure_ascii=False)) for k, v in new.items())
    txt = head + ",\n" + lines + txt[e.start():]
    json.loads(txt)
    with open(path, "w", encoding="utf-8") as f:
        f.write(txt)
    return len(new)


def main():
    objs = set()
    for f in ["objects.json"] + ["objects/" + x for x in os.listdir(D("objects")) if x.endswith(".json")]:
        objs |= ids_in(D(f))
    with open(D("surfaces.json"), encoding="utf-8") as f:
        mats = set(json.load(f))
    for sf in ("surfaces_interiores.json", "surfaces_servicos.json"):
        with open(D(sf), encoding="utf-8") as f:
            mats |= set(json.load(f))
    with open(D("interiors", "comodos.json"), encoding="utf-8") as f:
        rooms = set(json.load(f))
    with open(D("interiors", "comodos.servicos.json"), encoding="utf-8") as f:
        rooms |= set(json.load(f))
    rooms |= set(COMODOS)
    jobs_have = ids_in(D("jobs.json")) | {j[0] for j in JOBS}
    with open(D("interiors", "programas.json"), encoding="utf-8") as f:
        base_prog = json.load(f)
    # confere tudo antes de escrever
    for pid, p in P.items():
        assert pid not in base_prog, "programa já existe: " + pid
        assert p["piso"] in mats and p["parede"] in mats, (pid, p["piso"], p["parede"])
        for r in p["loja"]:
            for o in r["obj"]:
                assert o in objs, "móvel desconhecido %s em %s" % (o, pid)
        for fr in p.get("fundos", []):
            assert fr["tipo"] in rooms, "cômodo desconhecido %s em %s" % (fr["tipo"], pid)
        for e in p["empregos"]:
            assert e["job"] in jobs_have, "emprego desconhecido %s em %s" % (e["job"], pid)
    for rid, rules in ARRANJOS.items():
        if rid.startswith("_"):
            continue
        for r in rules:
            for o in r["obj"]:
                assert o in objs, (rid, o)
    all_types = set(P) | (set(base_prog) - {"_doc"})
    for t in TIPOS:
        assert t in all_types, "tipo sem programa: " + t
        assert t in NOMES and t in LETREIRO and t in VIDA, t
    item_ids = ids_in(D("items.json")) | {i[0] for i in ITENS}
    for t, rows in V.items():
        assert t in all_types, t
        for r in rows:
            if "item" in r:
                assert r["item"] in item_ids, (t, r["item"])
    dump(D("interiors", "programas.comercio.json"), dict({"_doc": "Programas do comércio de rua do mapa (tools/content/comercio.py)."}, **P))
    dump(D("interiors", "comodos.comercio.json"), COMODOS)
    dump(D("interiors", "arranjos.comercio.json"), ARRANJOS)
    dump(D("world", "comercio.json"), CFG)
    n_jobs = append_list(D("jobs.json"), [{"id": j[0], "nome": j[1], "atividade": j[2], "turno": j[3], "dias": j[4], "salario": j[5],
                                            "uniforme": j[6], "idade": j[7]} for j in JOBS])
    n_items = append_list(D("items.json"), [{"id": i[0], "nome": i[1], "tipo": i[2], "fome": i[3], "preco": i[4]} for i in ITENS])
    n_act = append_list(D("activities.json"), [{"id": "trabalhar_servico", "nome": "Trabalhando no serviço", "pose": "em_pe_usando",
                                                 "efeitos": {"diversao": -0.04, "social": 0.06}, "duracao": [60, 60], "contexto": "trabalho",
                                                 "alvo": "servico", "trabalho": True}])
    food = {i[0]: dict({"proteina": i[7], "kcal": i[5], "agua": i[6]}, **({"porcoes": i[8]} if i[8] > 1 else {})) for i in ITENS if i[2] == "comida"}
    n_food = insert_block(D("life", "cotidiano.json"), "alimentos", food)
    n_ent = insert_block(D("life", "cotidiano.json"), "comercios", {k: {"nome": v[0], "horas": v[1], "item": v[2], "frete": v[3]} for k, v in ENTREGA.items()})
    with open(D("world", "vida.json"), encoding="utf-8") as f:
        vida_txt = f.read()
    m = re.search(r'\n(\s*)"empregos": \{\n(\s*)"', vida_txt)
    n_vida = insert_block(D("world", "vida.json"), "empregos", VIDA, m.group(2) if m else "    ")
    print("%d programas, %d tipos no mapa; acrescentados: %d empregos, %d itens, %d atividade, %d alimentos, %d entregas, %d rótulos"
          % (len(P), len(TIPOS), n_jobs, n_items, n_act, n_food, n_ent, n_vida))


if __name__ == "__main__":
    main()
