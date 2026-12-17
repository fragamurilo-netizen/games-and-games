#!/usr/bin/env python3
"""Gera data/vehicles/frota.json: o catálogo de veículos além dos básicos de data/vehicles.json.
Todo modelo tem cabine por dentro (bancos, painel, volante) e lugares para quem vai dentro.
Os nomes são fictícios e brasileiros, sem marca real. Rode: python3 tools/content/frota.py"""
import json, os

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "data", "vehicles", "frota.json")
BASE = os.path.join(HERE, "..", "..", "data", "vehicles.json")

SEDAN_LOW = [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.34], [0.485, 0.45], [0.44, 0.5], [0.2, 0.55], [-0.27, 0.57], [-0.45, 0.55], [-0.5, 0.48], [-0.5, 0.36]]
PERUA = {"low": [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.34], [0.485, 0.45], [0.44, 0.5], [0.2, 0.55], [-0.44, 0.58], [-0.5, 0.56], [-0.5, 0.36]],
         "cab": [[0.2, 0.55], [0.02, 1.0], [-0.44, 0.99], [-0.49, 0.58]]}
CUPE = {"low": SEDAN_LOW, "cab": [[0.18, 0.55], [-0.04, 1.0], [-0.2, 0.99], [-0.38, 0.57]]}
VAN = {"low": [[-0.5, 0.18], [0.5, 0.18], [0.5, 0.33], [0.49, 0.43], [0.44, 0.5], [0.37, 0.53], [-0.49, 0.54], [-0.5, 0.5], [-0.5, 0.3]],
       "cab": [[0.37, 0.53], [0.22, 1.0], [-0.49, 1.0], [-0.5, 0.54]]}
MINIVAN = {"low": [[-0.5, 0.2], [0.5, 0.2], [0.5, 0.36], [0.49, 0.46], [0.44, 0.53], [0.27, 0.57], [-0.48, 0.59], [-0.5, 0.56], [-0.5, 0.36]],
           "cab": [[0.27, 0.57], [0.08, 1.0], [-0.46, 0.98], [-0.49, 0.6]]}
PICAPE_DUPLA = {"low": [[-0.5, 0.24], [0.5, 0.24], [0.5, 0.4], [0.49, 0.52], [0.45, 0.6], [0.24, 0.64], [-0.5, 0.65], [-0.5, 0.42]],
                "cab": [[0.24, 0.64], [0.1, 1.0], [-0.17, 1.0], [-0.2, 0.64]]}
SUV_GRANDE = {"low": [[-0.5, 0.25], [0.5, 0.25], [0.5, 0.42], [0.49, 0.53], [0.45, 0.6], [0.26, 0.63], [-0.46, 0.64], [-0.5, 0.61], [-0.5, 0.42]],
              "cab": [[0.26, 0.63], [0.1, 1.0], [-0.46, 1.0], [-0.49, 0.64]]}

PASTEIS = ["#ecf0f1", "#bdc3c7", "#7f8c8d", "#2c3e50", "#17202a", "#922b21", "#1f618d", "#7d6608", "#5d6d7e", "#d5d8dc"]

def car(id, nome, perfil, comp, larg, alt, massa, valor, transito, cores=None, **kw):
    d = {"id": id, "nome": nome, "classe": "carro", "perfil": perfil, "comp": comp, "larg": larg, "alt": alt,
         "massa": massa, "cores": cores or PASTEIS, "vel_max": kw.pop("vel_max", 44), "acel": kw.pop("acel", 7.8),
         "freio": kw.pop("freio", 16), "giro": kw.pop("giro", 2.0), "assentos": kw.pop("assentos", 5), "valor": valor}
    if transito:
        d["transito"] = transito
    d.update(kw)
    return d

F = []
# ---- carros de passeio
F += [
    car("hatch_popular", "Bento 1.0 · Hatch 2008", "hatch", 3.75, 1.64, 1.46, 930, 24000, 0.12, ["#ecf0f1", "#bdc3c7", "#922b21", "#1f3a5f", "#7f8c8d", "#f4f6f7"], interior="#3a3a3c", vel_max=38, acel=6.5),
    car("hatch_premium", "Lago GT · Hatch turbo", "hatch", 4.1, 1.78, 1.47, 1250, 115000, 0.05, ["#17202a", "#ecf0f1", "#7b241c", "#566573", "#1a5276"], interior="#1d1e21", vel_max=48, acel=9.0),
    car("sedan_compacto", "Amparo LS · Sedã compacto", "sedan", 4.3, 1.7, 1.47, 1080, 72000, 0.09, interior="#2b2d31"),
    car("sedan_executivo", "Montevila · Sedã executivo", "sedan", 4.9, 1.85, 1.46, 1550, 260000, 0.03, ["#17202a", "#212f3c", "#f4f6f7", "#5d6d7e"], interior="#c9b38f", vel_max=52, acel=9.5),
    car("perua", "Colina GL · Perua", "perua", 4.55, 1.74, 1.5, 1220, 58000, 0.04, lateral=PERUA, interior="#3b3b3d", coluna_c=0.08),
    car("cupe", "Estrela 2.0 · Cupê esportivo", "cupe", 4.45, 1.82, 1.32, 1400, 310000, 0.015, ["#c0392b", "#f1c40f", "#17202a", "#ecf0f1", "#1f618d"], lateral=CUPE, portas=2, fileiras=2, interior="#1a1a1c", vel_max=60, acel=11.5, giro=2.4),
    car("suv_compacto", "Campo Belo · SUV compacto", "suv", 4.25, 1.78, 1.62, 1280, 110000, 0.09, interior="#2a2c30", roda=0.34),
    car("suv_grande", "Rochedo XL · SUV de sete lugares", "suv", 4.95, 1.92, 1.8, 2150, 330000, 0.025, ["#17202a", "#f4f6f7", "#5d6d7e", "#4a235a"], lateral=SUV_GRANDE, interior="#3e2f25", fileiras=3, passo_fileira=0.82, roda=0.38, assentos=7),
    car("minivan", "Travessia 7 · Minivan", "minivan", 4.6, 1.8, 1.68, 1500, 95000, 0.02, lateral=MINIVAN, interior="#33353a", fileiras=3, passo_fileira=0.8, assentos=7),
    car("picape_pequena", "Mangue 1.6 · Picape leve", "picape", 4.45, 1.7, 1.55, 1150, 82000, 0.05, ["#f4f6f7", "#c0392b", "#7f8c8d", "#17202a"], interior="#2e3034", fileiras=1, roda=0.32),
    car("picape_cabine_dupla", "Porteira CD · Picape 4x4", "picape", 5.35, 1.9, 1.84, 2100, 270000, 0.04, ["#f4f6f7", "#17202a", "#7d6608", "#566573", "#922b21"], lateral=PICAPE_DUPLA, cacamba=True, portas=4, interior="#2b2b2b", roda=0.38),
    car("autoescola", "Bento Escola · Autoescola", "hatch", 3.9, 1.7, 1.48, 1000, 40000, 0.01, ["#f4f6f7"], interior="#3a3a3c",
        pintura={"faixa": "#1f5aa6", "faixa_y": [0.36, 0.42], "texto": "AUTOESCOLA", "texto_cor": "#1f5aa6", "texto_y": 0.3, "texto_tam": 0.003}),
]
# ---- vans e utilitários
F += [
    car("van_passageiros", "Guaicá 16 · Van de passageiros", "van", 5.4, 2.0, 2.4, 2400, 230000, 0.025, ["#f4f6f7", "#d5d8dc", "#17202a"], lateral=VAN, interior="#2e3238", fileiras=5, passo_fileira=0.84, banco_frente=0.8, roda=0.36, eixos=0.34, assentos=15, vel_max=36, acel=5.5, giro=1.6, coluna_b=0.82),
    car("van_escolar", "Guaicá E · Van escolar", "van", 5.4, 2.0, 2.4, 2400, 220000, 0.01, ["#f4d03f"], lateral=VAN, interior="#2e3238", fileiras=5, passo_fileira=0.84, banco_frente=0.8, roda=0.36, eixos=0.34, assentos=15, vel_max=34, acel=5.0, giro=1.6, coluna_b=0.82,
        pintura={"faixa": "#17202a", "faixa_y": [0.38, 0.45], "texto": "ESCOLAR", "texto_cor": "#17202a", "texto_y": 0.3, "texto_tam": 0.006}),
    car("furgao", "Guaicá Cargo · Furgão", "van", 5.2, 1.98, 2.45, 2300, 190000, 0.04, ["#f4f6f7", "#d5d8dc", "#1f618d", "#c0392b"], lateral=VAN, painel_traseiro=True, fileiras=1, banco_frente=0.8, interior="#2e3238", roda=0.36, eixos=0.34, assentos=3, vel_max=36, acel=5.2, giro=1.6, coluna_b=0.82),
    car("utilitario", "Travessia F · Utilitário", "minivan", 4.3, 1.75, 1.85, 1250, 78000, 0.03, ["#f4f6f7", "#bdc3c7"], lateral=MINIVAN, painel_traseiro=True, fileiras=1, interior="#2e3238", assentos=2),
    car("ambulancia", "Guaicá Resgate · Ambulância", "van", 5.6, 2.0, 2.55, 2700, 280000, 0, ["#f4f6f7"], lateral=VAN, painel_traseiro=True, fileiras=1, banco_frente=0.8, interior="#2e3238", roda=0.36, eixos=0.34, assentos=4, vel_max=44, acel=6.5, giro=1.7, coluna_b=0.82, servico="ambulancia",
        pintura={"faixa": "#c0392b", "faixa_y": [0.36, 0.44], "faixa2": "#e67e22", "faixa2_y": [0.45, 0.48], "texto": "AMBULÂNCIA", "texto_cor": "#c0392b", "texto_y": 0.6, "texto_tam": 0.006, "sirene": True, "sirene_cores": ["#ff1a1a", "#ff1a1a"]},
        tripulacao={"motorista": "socorrista", "extra": ["socorrista"]}),
    car("camburao", "Guaicá PM · Transporte policial", "van", 5.2, 1.98, 2.45, 2500, 210000, 0, ["#f4f6f7"], lateral=VAN, painel_traseiro=True, fileiras=1, banco_frente=0.8, interior="#2e3238", roda=0.36, eixos=0.34, assentos=3, vel_max=44, acel=6.0, giro=1.7, coluna_b=0.82, servico="policia",
        pintura={"faixa": "#1b2a4a", "faixa_y": [0.3, 0.46], "texto": "POLÍCIA MILITAR", "texto_cor": "#1b2a4a", "texto_y": 0.62, "texto_tam": 0.005, "sirene": True},
        tripulacao={"motorista": "policial", "extra": ["policial"]}),
]
# ---- polícia
F += [
    car("viatura_suv", "Rochedo FT · Força Tática", "suv", 4.5, 1.86, 1.72, 1900, 190000, 0, ["#f4f6f7"], interior="#1d1e21", roda=0.36, servico="policia", vel_max=50, acel=9.0,
        pintura={"faixa": "#1b2a4a", "faixa_y": [0.3, 0.48], "texto": "FORÇA TÁTICA", "texto_y": 0.4, "sirene": True},
        tripulacao={"motorista": "policial", "extra": ["policial", "policial", "policial"]}),
    car("policia_civil", "Montevila PC · Polícia Civil", "sedan", 4.6, 1.78, 1.45, 1350, 90000, 0, ["#17202a", "#2c3e50"], interior="#1d1e21", servico="policia", vel_max=50, acel=9.0,
        pintura={"texto": "POLÍCIA CIVIL", "texto_y": 0.4, "texto_tam": 0.003, "sirene": True},
        tripulacao={"motorista": "policial", "extra": ["policial"]}),
]
# ---- motos
def moto(id, nome, estilo, comp, massa, valor, transito, cores, **kw):
    d = {"id": id, "nome": nome, "classe": "moto", "perfil": "moto", "estilo": estilo, "comp": comp, "larg": 0.78,
         "alt": 1.15, "massa": massa, "cores": cores, "vel_max": kw.pop("vel_max", 40), "acel": kw.pop("acel", 9.0),
         "freio": 14, "giro": 2.8, "assentos": kw.pop("assentos", 2), "valor": valor}
    if transito:
        d["transito"] = transito
    d.update(kw)
    return d

F += [
    moto("moto_entrega", "Viração 150 F · Entregas", "entrega", 2.0, 170, 15000, 0.06, ["#c0392b", "#17202a", "#f4f6f7"], assentos=1, cor_bau="#c0392b"),
    moto("scooter", "Urca 150 · Scooter", "scooter", 1.9, 130, 17000, 0.03, ["#f4f6f7", "#17202a", "#a9cce3", "#e59866"], vel_max=34),
    moto("moto_trail", "Uru 300 · Trail", "trail", 2.15, 160, 28000, 0.02, ["#d35400", "#1e8449", "#f4f6f7"], vel_max=44),
    moto("moto_policia", "Uru 400 P · Patrulhamento", "policia", 2.1, 220, 45000, 0, ["#f4f6f7"], servico="policia", assentos=1, vel_max=48, tripulacao={"motorista": "policial"}),
]
# ---- ônibus
def bus(id, nome, tipo, comp, larg, alt, piso, janela, massa, cores, faixa, **kw):
    d = {"id": id, "nome": nome, "classe": "onibus", "perfil": "onibus", "tipo_onibus": tipo, "comp": comp, "larg": larg,
         "alt": alt, "piso": piso, "janela": janela, "massa": massa, "cores": cores, "faixa": faixa,
         "vel_max": kw.pop("vel_max", 30), "acel": kw.pop("acel", 3.2), "freio": 8, "giro": kw.pop("giro", 1.0),
         "assentos": kw.pop("assentos", 40), "valor": kw.pop("valor", 500000)}
    d.update(kw)
    return d

F += [
    bus("micro_onibus", "Estiva M8 · Micro-ônibus", "micro", 8.2, 2.3, 2.95, 0.78, [1.26, 2.5], 7500, ["#2e86c1", "#e67e22", "#f4f6f7"], "#17202a", roda=0.42, eixo_frente=1.6, eixo_tras=2.2, passo_janela=1.2, assentos=26, vel_max=32, acel=3.8, giro=1.3,
        tripulacao={"motorista": "motorista_onibus", "passageiros": [4, 20]}),
    bus("onibus_rodoviario", "Estiva R14 · Rodoviário", "rodoviario", 13.2, 2.6, 3.6, 1.25, [1.85, 3.25], 15500, ["#f4f6f7", "#1f618d", "#922b21"], "#1f618d", roda=0.52, eixo_frente=2.4, eixo_tras=3.2, passo_janela=1.7, portas=[5.5], assentos=44, valor=1200000, vel_max=34,
        tripulacao={"motorista": "motorista_onibus", "passageiros": [8, 26]}),
    bus("onibus_escolar", "Estiva E10 · Escolar", "micro", 9.0, 2.35, 3.0, 0.82, [1.3, 2.55], 8200, ["#f4d03f"], "#17202a", roda=0.44, eixo_frente=1.7, eixo_tras=2.4, passo_janela=1.25, assentos=30, vel_max=30, ar=False,
        pintura={"texto": "ESCOLAR", "texto_cor": "#17202a", "texto_tam": 0.007},
        tripulacao={"motorista": "motorista_onibus", "passageiros": [8, 26], "idade_passageiros": [6, 15], "monitor": True}),
]
# ---- caminhões
def truck(id, nome, carga, comp, larg, alt, massa, cores, cor_carga, **kw):
    d = {"id": id, "nome": nome, "classe": "caminhao", "perfil": "caminhao", "carga": carga, "comp": comp, "larg": larg,
         "alt": alt, "massa": massa, "cores": cores, "cor_carga": cor_carga, "vel_max": kw.pop("vel_max", 28),
         "acel": kw.pop("acel", 2.8), "freio": kw.pop("freio", 7), "giro": kw.pop("giro", 1.0),
         "assentos": kw.pop("assentos", 3), "valor": kw.pop("valor", 380000), "fragil": 0.5}
    d.update(kw)
    return d

F += [
    truck("caminhao_bau", "Várzea 7 · Baú urbano", "bau", 6.6, 2.2, 3.2, 6500, ["#f4f6f7", "#1f618d", "#c0392b"], "#ecf0f1", transito=0.025, roda=0.42, comp_cabine=1.85, alt_cabine=2.6, eixo_tras=-1.4, vel_max=30, acel=3.2, giro=1.2),
    truck("truck_bau", "Várzea 23 · Truck baú", "bau", 9.8, 2.5, 3.8, 14000, ["#f4f6f7", "#922b21", "#1f618d", "#7d6608"], "#d5d8dc", transito=0.01, comp_cabine=2.1, alt_cabine=3.0, truck=True, eixo_tras=-2.4, defletor=True, valor=620000),
    truck("caminhao_carroceria", "Várzea 12 · Carroceria aberta", "carroceria", 8.2, 2.45, 3.0, 9000, ["#1f618d", "#922b21", "#f4f6f7", "#196f3d"], "#8a6a4a", transito=0.012, comp_cabine=2.0, alt_cabine=2.95, eixo_tras=-1.9),
    truck("caminhao_frigorifico", "Várzea 14 F · Frigorífico", "frigorifico", 7.6, 2.4, 3.5, 9000, ["#f4f6f7"], "#f4f6f7", transito=0.008, comp_cabine=2.0, alt_cabine=2.9, eixo_tras=-1.8),
    truck("caminhao_tanque", "Pedreira 22 T · Caminhão-tanque", "tanque", 8.6, 2.45, 3.2, 11000, ["#f4f6f7", "#922b21"], "#d5d8dc", transito=0.006, comp_cabine=2.0, alt_cabine=2.95, eixo_tras=-2.0, truck=True),
    truck("caminhao_cacamba", "Pedreira 26 C · Caçamba", "cacamba", 7.8, 2.45, 3.0, 12000, ["#f39c12", "#922b21", "#f4f6f7"], "#e67e22", transito=0.008, comp_cabine=2.0, alt_cabine=2.95, eixo_tras=-1.7, truck=True),
    truck("caminhao_lixo", "Pedreira 17 L · Coleta urbana", "lixo", 8.4, 2.5, 3.4, 13000, ["#f4f6f7"], "#1e8449", comp_cabine=2.0, alt_cabine=2.95, eixo_tras=-1.8, servico="lixo",
          pintura={"texto": "COLETA DE LIXO", "texto_cor": "#f4f6f7", "texto_tam": 0.009, "sirene": True, "sirene_cores": ["#ffb000", "#ffb000"]},
          tripulacao={"motorista": "motorista_caminhao", "extra": ["gari", "gari", "gari"]}),
    truck("guincho", "Várzea 10 P · Guincho plataforma", "plataforma", 7.4, 2.4, 2.9, 7800, ["#f4f6f7", "#f39c12", "#17202a"], "#7f8c8d", transito=0.004, comp_cabine=1.9, alt_cabine=2.75, eixo_tras=-1.6, servico="guincho",
          pintura={"sirene": True, "sirene_cores": ["#ffb000", "#ffb000"]}),
    truck("auto_bomba", "Pedreira 21 B · Auto-bomba", "bombeiro", 8.8, 2.5, 3.3, 15000, ["#b71c1c"], "#b71c1c", comp_cabine=2.4, alt_cabine=3.0, eixo_tras=-2.0, servico="bombeiros", bancos_cabine=[0.68, 0.0, -0.68], vel_max=34, acel=3.4,
          pintura={"faixa": "#f4f6f7", "texto": "BOMBEIROS", "texto_cor": "#f4f6f7", "texto_tam": 0.009, "sirene": True, "sirene_cores": ["#ff1a1a", "#ff1a1a"]},
          tripulacao={"motorista": "bombeiro", "extra": ["bombeiro", "bombeiro"]}),
    truck("carro_forte", "Muralha 12 · Carro-forte", "forte", 6.8, 2.3, 3.0, 9500, ["#7f8c8d"], "#7f8c8d", comp_cabine=1.9, alt_cabine=2.7, eixo_tras=-1.5, servico="valores",
          pintura={"texto": "TRANSPORTE DE VALORES", "texto_cor": "#f4d03f", "texto_tam": 0.006},
          tripulacao={"motorista": "vigilante", "extra": ["vigilante", "vigilante"]}),
]

os.makedirs(os.path.dirname(OUT), exist_ok=True)
# Mantém os modelos autorais adicionados diretamente ao catálogo, com seus nomes.
if os.path.exists(OUT):
    generated = {v["id"] for v in F}
    with open(OUT, encoding="utf-8") as current:
        F.extend(v for v in json.load(current) if v["id"] not in generated)
ids = [f["id"] for f in F]
assert len(ids) == len(set(ids)), "id repetido"
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(F, fh, ensure_ascii=False, indent=1)
    fh.write("\n")
print(len(F), "modelos em", os.path.relpath(OUT))

# pesos de trânsito e tripulação dos modelos básicos (data/vehicles.json), sem mudar o formato
base = json.load(open(BASE, encoding="utf-8"))
extra = {
    "hatch": {"transito": 0.2}, "sedan": {"transito": 0.17}, "suv": {"transito": 0.1}, "picape": {"transito": 0.06},
    "moto": {"transito": 0.08},
    "taxi": {"tripulacao": {"motorista": "taxista"}},
    "viatura": {"tripulacao": {"motorista": "policial", "extra": ["policial"]}},
    "onibus": {"tripulacao": {"motorista": "motorista_onibus", "cobrador": "cobrador", "passageiros": [5, 22]}},
    "lancha": {"tripulacao": {"motorista": "marinheiro"}},
}
FROTA = {"ambulancia": 1, "caminhao_lixo": 1, "viatura_suv": 1, "policia_civil": 1, "moto_policia": 1, "camburao": 1, "carro_forte": 1, "guincho": 1, "onibus_rodoviario": 1, "micro_onibus": 1, "onibus_escolar": 1}
for f in F:
    if f["id"] in FROTA:
        f["frota_cidade"] = FROTA[f["id"]]
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(F, fh, ensure_ascii=False, indent=1)
    fh.write("\n")
for v in base:
    for k, val in extra.get(v["id"], {}).items():
        v[k] = val
with open(BASE, "w", encoding="utf-8") as fh:
    fh.write(json.dumps(base, indent=1, ensure_ascii=False))
