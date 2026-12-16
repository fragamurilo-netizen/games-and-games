#!/usr/bin/env python3
"""Gera as regras dos interiores de serviço (data/interiors/*.servicos.json): tipos de cômodo,
arranjos de móveis, programas das lojas novas (supermercado, atacarejo, salas comerciais) e
acabamentos por tipo de sala. O DB soma cada "X.servicos.json" ao "X.json" de mesmo nome.

As regras seguem o formato de arranjos.json (veja o "_doc" de lá). Condições novas vindas do
prédio: predio (escola, hospital, hotel...), rede (publica | particular) e porte.
Rodar: python3 tools/content/interiores_servicos.py
"""
import glob
import json
import os

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
OUT = os.path.join(ROOT, "data", "interiors")


def R(obj, onde="parede", **kw):
    d = {"obj": obj if isinstance(obj, list) else [obj], "onde": onde}
    d.update(kw)
    return d


TUBO = R("luminaria_tubo", "teto", grade=2.8)
EXT = R("extintor", "parede_alta")
CAM = R("camera_seguranca", "parede_alta", p=0.7)
AR = R("ar_condicionado", "parede_alta", n=[1, 2], se={"clima": ["quente"], "rede": ["particular"]})
VENT = R("ventilador_teto", "teto", n=[1, 2], se={"clima": ["quente"], "rede": ["publica"]})
PERS = R("persiana", "janela", p=0.8)
RELOGIO = R("relogio_parede", "parede_alta", p=0.6)


def mesa_trabalho(n=(1, 1), extra=None):
    out = [R("mesa_escritorio", "parede", chave="mesa", n=list(n), longe_porta=True), R("cadeira_escritorio", "frente_de", frente="mesa"),
           R(["computador_mesa", "notebook"], "sobre", sobre="mesa"), R("arquivo", "parede", n=[1, 2]), R(["contas_mesa", "caneca_cafe", "porta_retrato"], "sobre", n=[1, 3])]
    return out + (extra or [])


# =================================================================== tipos de cômodo
COMODOS = {
    "_doc": "Tipos de cômodo dos prédios de serviço (mesmo formato de comodos.json).",
    "circulacao": {"min": 1, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "circulacao_saude": {"min": 1, "janela": "sim", "privado": 0, "luz": "#f2f8ff"},
    "circulacao_hotel": {"min": 1, "janela": "sim", "privado": 0, "luz": "#ffe6c4"},
    "entrada": {"min": 1, "janela": "nao", "privado": 2, "luz": "#ffe6c4"},
    "secretaria": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "sala_professores": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "coordenacao": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "refeitorio": {"min": 4, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "cantina": {"min": 4, "janela": "sim", "privado": 0, "luz": "#fff1d6"},
    "biblioteca": {"min": 4, "janela": "sim", "privado": 0, "luz": "#fff1d6"},
    "almoxarifado": {"min": 2, "janela": "nao", "privado": 1, "luz": "#eef6ff"},
    "auditorio": {"min": 6, "janela": "nao", "privado": 0, "luz": "#ffe2b8"},
    "sala_aula": {"min": 5, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "sala_aula_faculdade": {"min": 5, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "sala_informatica": {"min": 4, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "laboratorio": {"min": 4, "janela": "sim", "privado": 0, "luz": "#f2f8ff"},
    "sala_artes": {"min": 4, "janela": "sim", "privado": 0, "luz": "#fff1d6"},
    "bercario": {"min": 3, "janela": "sim", "privado": 1, "luz": "#ffe6c4"},
    "fraldario": {"min": 2, "janela": "basculante", "molhado": True, "privado": 1, "luz": "#f2f6ff"},
    "banheiro_infantil": {"min": 2, "janela": "basculante", "molhado": True, "privado": 1, "luz": "#f2f6ff"},
    "sala_infantil": {"min": 4, "janela": "sim", "privado": 0, "luz": "#fff1d6"},
    "recepcao_saude": {"min": 4, "janela": "sim", "privado": 0, "luz": "#f2f8ff"},
    "sala_vacina": {"min": 3, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "farmacia_posto": {"min": 3, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "curativo": {"min": 3, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "consultorio_odonto": {"min": 3, "janela": "sim", "privado": 2, "luz": "#f2f8ff"},
    "administracao": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "triagem": {"min": 3, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "raio_x": {"min": 4, "janela": "nao", "privado": 2, "luz": "#e8f0ff"},
    "sala_emergencia": {"min": 4, "janela": "sim", "privado": 1, "luz": "#f6faff"},
    "observacao": {"min": 4, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "pronto_socorro": {"min": 4, "janela": "sim", "privado": 1, "luz": "#f6faff"},
    "repouso_plantao": {"min": 3, "janela": "sim", "privado": 2, "luz": "#ffe6c4"},
    "expurgo": {"min": 2, "janela": "nao", "molhado": True, "privado": 1, "luz": "#f2f6ff"},
    "vestiario": {"min": 2, "janela": "basculante", "molhado": True, "privado": 2, "luz": "#f2f6ff"},
    "rouparia": {"min": 2, "janela": "nao", "privado": 1, "luz": "#eef6ff"},
    "preparo_cirurgico": {"min": 2, "janela": "nao", "molhado": True, "privado": 2, "luz": "#f6faff"},
    "centro_cirurgico": {"min": 4, "janela": "nao", "privado": 3, "luz": "#f6faff"},
    "uti": {"min": 5, "janela": "sim", "privado": 2, "luz": "#f2f8ff"},
    "posto_enfermagem": {"min": 3, "janela": "sim", "privado": 1, "luz": "#f2f8ff"},
    "enfermaria": {"min": 3, "janela": "sim", "privado": 2, "luz": "#f2f8ff"},
    "quarto_internacao": {"min": 3, "janela": "sim", "privado": 2, "luz": "#ffe6c4"},
    "garagem_viaturas": {"min": 4, "janela": "nao", "privado": 1, "luz": "#eef6ff"},
    "vestiario_epi": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "sala_radio": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "comando": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "alojamento": {"min": 3, "janela": "sim", "privado": 2, "luz": "#ffe6c4"},
    "plantao": {"min": 4, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
    "cartorio": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "sala_delegado": {"min": 3, "janela": "sim", "privado": 2, "luz": "#fff1d6"},
    "identificacao": {"min": 2, "janela": "nao", "privado": 1, "luz": "#f2f8ff"},
    "interrogatorio": {"min": 3, "janela": "nao", "privado": 2, "luz": "#f6f2e6"},
    "armaria": {"min": 2, "janela": "nao", "privado": 3, "luz": "#eef6ff"},
    "cela": {"min": 2, "janela": "nao", "privado": 2, "luz": "#e8e2d0"},
    "investigacao": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "arquivo": {"min": 2, "janela": "nao", "privado": 1, "luz": "#eef6ff"},
    "estoque_provas": {"min": 2, "janela": "nao", "privado": 3, "luz": "#eef6ff"},
    "sala_comando_base": {"min": 2, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "sala_operacoes": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "lobby_hotel": {"min": 4, "janela": "sim", "privado": 0, "luz": "#ffe2b8"},
    "bagageiro": {"min": 2, "janela": "nao", "privado": 1, "luz": "#fff1d6"},
    "bar_hotel": {"min": 4, "janela": "sim", "privado": 0, "luz": "#ffd8a0"},
    "restaurante": {"min": 4, "janela": "sim", "privado": 0, "luz": "#ffe2b8"},
    "quarto_hotel": {"min": 3, "janela": "sim", "privado": 3, "luz": "#ffe2b8"},
    "suite_hotel": {"min": 4, "janela": "sim", "privado": 3, "luz": "#ffe2b8"},
    "cafe_pousada": {"min": 3, "janela": "sim", "privado": 0, "luz": "#ffe2b8"},
    "camara_fria": {"min": 2, "janela": "nao", "privado": 1, "luz": "#e8f4ff"},
    "producao_acougue": {"min": 3, "janela": "basculante", "molhado": True, "privado": 1, "luz": "#f2f8ff"},
    "producao_padaria": {"min": 3, "janela": "basculante", "privado": 1, "luz": "#fff1d6"},
    "doca": {"min": 4, "janela": "nao", "privado": 1, "luz": "#eef6ff"},
    "sala_comercial": {"min": 3, "janela": "sim", "privado": 1, "luz": "#eef6ff"},
    "salao_festas": {"min": 4, "janela": "sim", "privado": 0, "luz": "#ffe2b8"},
    "escada": {"min": 2, "janela": "sim", "privado": 0, "luz": "#eef6ff"},
}

# =================================================================== arranjos
WC = [R("vaso_sanitario", "parede", longe_porta=True), R("pia_banheiro", "parede", chave="pia"), R("espelho_parede", "parede_alta", sobre="pia"), R("toalheiro", "parede_alta")]

A = {
    "_doc": "Arranjos dos cômodos de serviço (mesmo formato de arranjos.json).",
    "escada": [EXT, R("lixeira", "canto", p=0.3), R("luminaria_tubo", "teto", grade=3.5)],
    "circulacao": [
        R("bebedouro", "parede", n=[1, 2]), R(["cadeira_espera", "banco_espera"], "parede", n=[0, 3], se={"predio": ["escola", "faculdade", "delegacia", "posto_saude", "creche"]}),
        R("armario_escolar", "parede", n=[2, 6], se={"predio": ["escola"], "rede": ["particular"]}),
        R("armario_escolar", "parede", n=[0, 3], se={"predio": ["faculdade"]}),
        R("mural_avisos", "parede_alta", n=[1, 3], se={"predio": ["escola", "faculdade", "creche"]}),
        R("lixeira", "canto", n=[1, 2]), R("vaso_planta_grande", "canto", n=[0, 2], se={"rede": ["particular"]}), EXT, R("camera_seguranca", "parede_alta", p=0.6, se={"rede": ["particular"]}),
        R("luminaria_tubo", "teto", grade=3.2)],
    "circulacao_saude": [
        R("cadeira_espera", "parede", n=[2, 6]), R("bebedouro", "parede"), R("maca_transporte", "parede", n=[0, 2]), R("cadeira_rodas", "parede", n=[0, 2]),
        R("suporte_soro", "canto", p=0.5), R("lixeira_hospitalar", "parede", p=0.7), R("cartaz_saude", "parede_alta", n=[1, 3]), R("painel_senha", "parede_alta", p=0.4),
        R("tv_parede", "parede_alta", p=0.4), EXT, R("luminaria_tubo", "teto", grade=3.0)],
    "circulacao_hotel": [
        R("carrinho_camareira", "parede", p=0.5), R("vaso_planta_grande", "canto", n=[0, 2]), R(["quadro_paisagem", "quadro_abstrato", "quadro_mar"], "parede_alta", n=[1, 4]),
        R("aparador", "parede", p=0.4, se={"porte": ["luxo"]}), EXT, R("luminaria_tubo", "teto", grade=3.6, se={"porte": ["simples", "pousada"]}),
        R("lustre", "teto", n=[1, 2], se={"porte": ["luxo"]})],
    "entrada": [R("cabideiro", "canto", p=0.5), R("espelho_parede", "parede_alta", p=0.5)],
    "secretaria": mesa_trabalho((2, 3), [R("balcao_farmacia", "parede", p=0.0), R("arquivo", "parede", n=[1, 3]), R("impressora", "sobre"), R("copiadora", "parede", p=0.6),
                                         R("cadeira_espera", "parede", perto_porta=True), R("mural_avisos", "parede_alta"), RELOGIO, AR, VENT, PERS, TUBO]),
    "sala_professores": [R("mesa_reuniao", "centro"), R("armario_escolar", "parede", n=[1, 2]), R(["sofa_2", "poltrona"], "parede", p=0.6), R("bebedouro", "canto"),
                         R("cafeteira", "sobre"), R("caneca_cafe", "sobre", n=[1, 4]), R("livro_aberto", "sobre", n=[1, 3]), R("mural_avisos", "parede_alta"), RELOGIO, VENT, AR, PERS, TUBO],
    "coordenacao": mesa_trabalho((1, 1), [R("cadeira_espera", "parede"), R("estante_livros", "parede"), R("mural_avisos", "parede_alta"), PERS, TUBO]),
    "refeitorio": [R("mesa_refeitorio", "fileiras", eixo="atravessado", corredor=1.1, max=14), R("bebedouro", "canto"), R("lixeira", "canto", n=[1, 2]), R("cartaz_saude", "parede_alta", p=0.5),
                   VENT, R("luminaria_tubo", "teto", grade=3.0)],
    "cantina": [R("balcao_merenda", "parede", longe_porta=True), R("mesa_lanchonete", "fileiras", eixo="atravessado", corredor=1.0, max=10), R("expositor_bebidas", "parede"),
                R("lixeira", "canto"), R("luminaria_tubo", "teto", grade=3.0)],
    "biblioteca": [R("mesa_professor", "parede", p=0.0), R("caixa_balcao", "parede", perto_porta=True), R("estante_biblioteca", "fileiras", eixo="atravessado", corredor=1.2, max=8),
                   R("estante_livros", "parede", n=[2, 5]), R("mesa_biblioteca", "centro", n=[1, 3]), R("globo_terrestre", "sobre", p=0.5), R("mapa_brasil", "parede_alta", p=0.7),
                   RELOGIO, AR, VENT, PERS, TUBO],
    "almoxarifado": [R("estante_aco", "parede", n="encher", max=6), R("caixas_mudanca", "canto", n=[0, 3]), R("balde_rodo", "canto"), R("luminaria_tubo", "teto")],
    "auditorio": [R("cadeira_auditorio", "fileiras", eixo="atravessado", corredor=0.7, max=24, olha="porta"), R("tv_parede", "parede_alta", longe_porta=True),
                  R("cortina", "janela"), R("extintor", "parede_alta"), R("luminaria_tubo", "teto", grade=3.2)],
    "sala_aula": [R(["lousa", "lousa_branca"], "parede", chave="lousa", longe_porta=True), R("mesa_professor", "parede", longe_porta=True),
                  R("carteira_escolar", "fileiras", eixo="atravessado", corredor=0.62, central=True, max=40, olha="porta", se={"rede": ["publica"]}),
                  R("mesa_dupla_escolar", "fileiras", eixo="atravessado", corredor=0.65, central=True, max=16, olha="porta", se={"rede": ["particular"]}),
                  R("armario_aco", "parede", p=0.6), R("mapa_brasil", "parede_alta", p=0.5), R("mural_avisos", "parede_alta", p=0.7), R("lixeira", "canto"),
                  RELOGIO, VENT, AR, R("cortina", "janela", p=0.5), R("luminaria_tubo", "teto", grade=2.6)],
    "sala_aula_faculdade": [R("lousa_branca", "parede", chave="lousa", longe_porta=True), R("mesa_professor", "parede", longe_porta=True),
                            R("carteira_universitaria", "fileiras", eixo="atravessado", corredor=0.62, central=True, max=50, olha="porta"), R("tv_parede", "parede_alta", p=0.6),
                            R("ar_condicionado", "parede_alta", n=[1, 2]), R("persiana", "janela"), R("luminaria_tubo", "teto", grade=2.6)],
    "sala_informatica": [R("bancada_informatica", "fileiras", eixo="atravessado", corredor=0.9, max=10, olha="porta"), R("lousa_branca", "parede", longe_porta=True),
                         R("impressora", "parede", p=0.0), R("ar_condicionado", "parede_alta", n=[1, 2]), R("persiana", "janela"), TUBO],
    "laboratorio": [R("bancada_laboratorio", "fileiras", eixo="atravessado", corredor=1.0, max=6, olha="porta"), R("lousa_branca", "parede", longe_porta=True),
                    R("armario_medicamentos", "parede", n=[1, 2]), R("esqueleto_anatomico", "canto", p=0.7), R("pia_cirurgica", "parede", p=0.5), R("extintor", "parede_alta"), PERS, TUBO],
    "sala_artes": [R("mesa_biblioteca", "centro", n=[1, 3]), R("armario_aco", "parede", n=[1, 2]), R("estante_aco", "parede"), R("mural_avisos", "parede_alta", n=[2, 3]),
                   R("pia_banheiro", "parede"), TUBO],
    "bercario": [R("berco", "fileiras", eixo="frente", corredor=0.7, max=8), R("poltrona_acompanhante", "parede", n=[1, 2]), R("trocador_bebe", "parede"), R("brinquedos", "canto", p=0.6),
                 R("ventilador_teto", "teto", se={"clima": ["quente"]}), R("cortina", "janela"), R("luminaria_tubo", "teto")],
    "fraldario": [R("trocador_bebe", "parede", n=[1, 2]), R("pia_banheiro", "parede"), R("lixeira_hospitalar", "canto"), R("toalheiro", "parede_alta")],
    "banheiro_infantil": [R("vaso_sanitario", "parede", n=[2, 3]), R("pia_banheiro", "parede", n=[1, 2]), R("toalheiro", "parede_alta")],
    "sala_infantil": [R("tatame_infantil", "centro"), R("mesinha_infantil", "centro", n=[1, 3]), R("caixa_brinquedos", "parede", n=[1, 2]), R("brinquedos", "canto", n=[1, 2]),
                      R("estante_livros", "parede", p=0.5), R("mural_avisos", "parede_alta", n=[1, 2]), R("ventilador_teto", "teto", se={"clima": ["quente"]}), R("cortina", "janela"), TUBO],
    "recepcao_saude": [R("balcao_recepcao_hospital", "parede", chave="balcao", longe_porta=True), R("cadeira_espera", "fileiras", eixo="atravessado", corredor=0.9, max=8, olha="fundo"),
                       R("cadeira_espera", "parede", n=[1, 3]), R("bebedouro", "canto"), R("painel_senha", "parede_alta"), R("tv_parede", "parede_alta", p=0.7),
                       R("cartaz_saude", "parede_alta", n=[1, 3]), R("vaso_planta_grande", "canto", p=0.4), CAM, R("luminaria_tubo", "teto", grade=2.8)],
    "sala_vacina": [R("geladeira_vacinas", "parede"), R("mesa_escritorio", "parede", chave="mesa"), R("cadeira_escritorio", "frente_de", frente="mesa"),
                    R("cadeira_espera", "parede"), R("maca_consultorio", "parede", p=0.5), R("lixeira_hospitalar", "canto"), R("pia_banheiro", "parede"), R("cartaz_saude", "parede_alta", n=[1, 2]), TUBO],
    "farmacia_posto": [R("balcao_farmacia", "parede", perto_porta=True), R("armario_medicamentos", "parede", n="encher", max=5), R("estante_aco", "parede", n=[0, 2]), TUBO],
    "curativo": [R("maca_consultorio", "parede", longe_porta=True), R("carrinho_emergencia", "parede", p=0.4), R("armario_medicamentos", "parede"), R("pia_banheiro", "parede"),
                 R("suporte_soro", "canto"), R("lixeira_hospitalar", "canto"), TUBO],
    "consultorio_odonto": [R("cadeira_odontologica", "centro"), R("armario_medicamentos", "parede"), R("pia_cirurgica", "parede"), R("mesa_escritorio", "parede", chave="mesa"),
                           R("cadeira_escritorio", "frente_de", frente="mesa"), R("lixeira_hospitalar", "canto"), R("quadro_formatura", "parede_alta"), PERS, TUBO],
    "administracao": mesa_trabalho((2, 4), [R("copiadora", "parede", p=0.5), R("estante_aco", "parede"), R("mural_avisos", "parede_alta"), RELOGIO, AR, PERS, TUBO]),
    "triagem": [R("mesa_escritorio", "parede", chave="mesa"), R("cadeira_escritorio", "frente_de", frente="mesa"), R("cadeira_espera", "parede"), R("monitor_sinais", "canto"),
                R("maca_consultorio", "parede", p=0.6), R("pia_banheiro", "parede"), R("lixeira_hospitalar", "canto"), TUBO],
    "raio_x": [R("aparelho_raio_x", "centro"), R("mesa_escritorio", "parede", chave="mesa"), R("computador_mesa", "sobre", sobre="mesa"), R("biombo", "parede"), TUBO],
    "sala_emergencia": [R("leito_uti", "fileiras", eixo="frente", corredor=1.0, max=4), R("carrinho_emergencia", "parede"), R("monitor_sinais", "parede", n=[1, 2]),
                        R("armario_medicamentos", "parede"), R("pia_cirurgica", "parede"), R("lixeira_hospitalar", "canto"), R("luminaria_tubo", "teto", grade=2.4)],
    "observacao": [R("leito_hospitalar", "fileiras", eixo="frente", corredor=0.9, max=10), R("posto_enfermagem", "parede", perto_porta=True), R("suporte_soro", "canto", n=[1, 3]),
                   R("biombo", "parede", n=[1, 2]), R("poltrona_acompanhante", "parede", n=[0, 2]), R("lixeira_hospitalar", "canto"), R("luminaria_tubo", "teto", grade=2.6)],
    "pronto_socorro": [R("maca_transporte", "fileiras", eixo="frente", corredor=1.0, max=6), R("carrinho_emergencia", "parede"), R("monitor_sinais", "parede", n=[1, 3]),
                       R("armario_medicamentos", "parede"), R("biombo", "parede", n=[1, 2]), R("suporte_soro", "canto", n=[1, 3]), R("pia_cirurgica", "parede"),
                       R("lixeira_hospitalar", "canto"), R("luminaria_tubo", "teto", grade=2.4)],
    "repouso_plantao": [R("beliche", "parede", n=[1, 2]), R(["sofa_2", "poltrona"], "parede"), R("armario_aco", "parede"), R("tv_quarto", "parede", p=0.0), R("ventilador_chao", "canto", p=0.5), R("cortina", "janela")],
    "expurgo": [R("tanque", "parede"), R("lixeira_hospitalar", "parede"), R("balde_rodo", "canto")],
    "vestiario": [R("armario_escolar", "parede", n=[1, 3]), R("banco_espera", "centro", p=0.6), R("chuveiro_box", "canto", p=0.7), R("pia_banheiro", "parede"), R("espelho_parede", "parede_alta")],
    "rouparia": [R("estante_aco", "parede", n="encher", max=4), R("cesto_roupa", "canto", n=[1, 2]), R("luminaria_tubo", "teto")],
    "preparo_cirurgico": [R("pia_cirurgica", "parede"), R("armario_medicamentos", "parede"), R("lixeira_hospitalar", "canto")],
    "centro_cirurgico": [R("mesa_cirurgica", "centro"), R("foco_cirurgico", "teto"), R("aparelho_anestesia", "parede"), R("monitor_sinais", "parede"), R("carrinho_emergencia", "parede"),
                         R("armario_medicamentos", "parede"), R("lixeira_hospitalar", "canto")],
    "uti": [R("leito_uti", "fileiras", eixo="frente", corredor=1.2, max=8), R("posto_enfermagem", "parede", perto_porta=True), R("carrinho_emergencia", "parede"),
            R("poltrona_acompanhante", "parede", n=[0, 2]), R("lixeira_hospitalar", "canto"), R("pia_cirurgica", "parede", p=0.6), R("luminaria_tubo", "teto", grade=2.4)],
    "posto_enfermagem": [R("posto_enfermagem", "parede"), R("armario_medicamentos", "parede"), R("geladeira", "parede", p=0.5), R("carrinho_emergencia", "parede", p=0.5),
                         R("mural_avisos", "parede_alta"), RELOGIO, TUBO],
    "enfermaria": [R("leito_hospitalar", "fileiras", eixo="frente", corredor=0.9, max=4), R("poltrona_acompanhante", "parede", n=[1, 2]), R("suporte_soro", "canto", p=0.6),
                   R("biombo", "parede", p=0.5), R("tv_parede", "parede_alta", p=0.3), R("cortina", "janela"), TUBO],
    "quarto_internacao": [R("leito_hospitalar", "parede", longe_porta=True), R("poltrona_acompanhante", "parede"), R(["sofa_2", "sofa_cama"], "parede", p=0.6),
                          R("frigobar", "parede", p=0.6), R("tv_parede", "parede_alta"), R("quadro_paisagem", "parede_alta", p=0.6), R("ar_condicionado", "parede_alta", se={"clima": ["quente"]}),
                          R("persiana", "janela")],
    "garagem_viaturas": [R("armario_epi", "parede", n=[1, 2], se={"predio": ["bombeiros"]}), R("mangueiras_parede", "parede_alta", n=[1, 3], se={"predio": ["bombeiros"]}),
                         R("cilindros_ar", "parede", p=0.8, se={"predio": ["bombeiros"]}), R("cones_sinalizacao", "canto", n=[1, 3]), R("bancada_ferramentas", "parede", p=0.6),
                         R("pilha_pneus", "canto", p=0.5), R("estante_aco", "parede", n=[0, 2]), EXT, R("luminaria_tubo", "teto", grade=3.4)],
    "vestiario_epi": [R("armario_epi", "parede", n=[1, 2]), R("armario_aco", "parede", n=[1, 3]), R("banco_espera", "centro", p=0.7), R("cilindros_ar", "parede", p=0.5), TUBO],
    "sala_radio": [R("mesa_radio", "parede", longe_porta=True), R("mapa_area", "parede_alta"), R("arquivo", "parede"), R("cafeteira", "parede", p=0.0), R("bebedouro", "canto"),
                   R("ar_condicionado", "parede_alta", se={"clima": ["quente"]}), TUBO],
    "comando": mesa_trabalho((1, 1), [R("mapa_area", "parede_alta"), R("cadeira_espera", "parede"), R("quadro_formatura", "parede_alta", p=0.6), PERS, TUBO]),
    "alojamento": [R("beliche", "parede", n=[2, 4]), R("armario_aco", "parede", n=[1, 3]), R("ventilador_chao", "canto", p=0.6, se={"clima": ["quente"]}),
                   R("tv_quarto", "parede", p=0.0), R("cortina", "janela", p=0.6), TUBO],
    "plantao": [R("balcao_atendimento_policia", "parede", chave="balcao", longe_porta=True), R(["banco_espera", "cadeira_espera"], "parede", n=[1, 3]), R("bebedouro", "canto"),
                R("detector_metais", "porta", p=0.3, se={"predio": ["delegacia"]}), R("mural_avisos", "parede_alta"), R("camera_seguranca", "parede_alta", n=[1, 2]), RELOGIO, TUBO],
    "cartorio": mesa_trabalho((2, 3), [R("arquivo", "parede", n=[2, 4]), R("impressora", "sobre"), R("copiadora", "parede", p=0.4), R("cadeira_espera", "parede", p=0.6), TUBO]),
    "sala_delegado": mesa_trabalho((1, 1), [R("cadeira_espera", "parede"), R("estante_livros", "parede"), R("cofre", "canto", p=0.6), R("quadro_formatura", "parede_alta", n=[1, 2]),
                                             R("ar_condicionado", "parede_alta", se={"clima": ["quente"]}), PERS, TUBO]),
    "identificacao": [R("regua_identificacao", "parede_alta", longe_porta=True), R("mesa_escritorio", "parede", chave="mesa"), R("computador_mesa", "sobre", sobre="mesa"),
                      R("cadeira_escritorio", "frente_de", frente="mesa"), TUBO],
    "interrogatorio": [R("mesa_interrogatorio", "centro"), R("camera_seguranca", "parede_alta"), R("luminaria_tubo", "teto")],
    "armaria": [R("armario_armas", "parede", n=[1, 3]), R("cofre", "canto", p=0.5), R("luminaria_tubo", "teto")],
    "cela": [R(["beliche_cela", "cama_concreto"], "parede", n=[1, 2], longe_porta=True), R("vaso_inox_cela", "canto"), R("luminaria_tubo", "teto")],
    "investigacao": mesa_trabalho((2, 4), [R("quadro_investigacao", "parede_alta", n=[1, 2]), R("arquivo", "parede", n=[1, 3]), R("impressora", "sobre"), R("cafeteira", "sobre"), PERS, TUBO]),
    "arquivo": [R("arquivo", "parede", n="encher", max=8), R("estante_aco", "centro", n=[0, 2]), R("luminaria_tubo", "teto")],
    "estoque_provas": [R("estante_provas", "parede", n="encher", max=5), R("luminaria_tubo", "teto")],
    "sala_comando_base": mesa_trabalho((1, 2), [R("armario_armas", "parede"), R("mesa_radio", "parede", p=0.5), TUBO]),
    "sala_operacoes": [R("mesa_radio", "parede", n=[1, 2]), R("baia_escritorio", "fileiras", eixo="atravessado", corredor=1.1, max=6), R("mapa_area", "parede_alta", n=[1, 2]),
                       R("tv_parede", "parede_alta", n=[1, 2]), TUBO],
    "lobby_hotel": [R("balcao_recepcao_hotel", "parede", chave="balcao", longe_porta=True), R("quadro_chaves", "parede_alta", sobre="balcao"),
                    R(["sofa_couro", "sofa_2", "sofa_3"], "parede", n=[1, 2]), R("poltrona", "parede", n=[1, 3]), R("mesa_centro", "centro", p=0.7), R("tapete", "centro", p=0.5),
                    R("carrinho_malas", "canto", p=0.7), R("vaso_planta_grande", "canto", n=[1, 3]), R(["quadro_abstrato", "quadro_paisagem", "quadro_mar"], "parede_alta", n=[1, 3]),
                    R("relogio_parede", "parede_alta", p=0.4), R("lustre", "teto", se={"porte": ["luxo"]}), R("luminaria_tubo", "teto", grade=3.2, se={"porte": ["simples", "pousada"]})],
    "bagageiro": [R("estante_aco", "parede", n=[1, 3]), R("carrinho_malas", "centro"), R("mala_viagem", "canto", n=[1, 3]), R("luminaria_tubo", "teto")],
    "bar_hotel": [R("balcao_bar", "parede", longe_porta=True), R("prateleira_bebidas", "parede"), R("banqueta", "parede", n=[0, 2]), R("mesa_bar", "centro", n=[1, 3]),
                  R(["poltrona", "sofa_couro"], "parede", n=[1, 2]), R("lustre", "teto")],
    "restaurante": [R("buffet_cafe", "parede", longe_porta=True), R("mesa_restaurante", "fileiras", eixo="atravessado", corredor=0.8, max=10), R("aparador", "parede", p=0.5),
                    R(["quadro_paisagem", "quadro_mar"], "parede_alta", n=[1, 2]), R("cortina", "janela", p=0.6), R("lustre", "teto", n=[1, 2], se={"porte": ["luxo"]}),
                    R("luminaria_tubo", "teto", grade=3.2, se={"porte": ["simples", "pousada"]})],
    "quarto_hotel": [R(["cama_hotel_casal", "cama_hotel_king"], "parede", longe_porta=True, se={"porte": ["luxo"]}),
                     R(["cama_hotel_casal", "cama_hotel_solteiro"], "parede", longe_porta=True, se={"porte": ["simples", "pousada"]}),
                     R("cama_hotel_solteiro", "parede", p=0.35, se={"porte": ["simples"]}), R("criado_mudo", "parede", n=[1, 2]), R("escrivaninha_hotel", "parede", p=0.8),
                     R("frigobar", "parede"), R("bancada_malas", "parede", p=0.7), R("tv_parede", "parede_alta"), R("poltrona", "canto", p=0.6),
                     R("ar_condicionado", "parede_alta", se={"clima": ["quente"]}), R(["quadro_paisagem", "quadro_mar", "quadro_abstrato"], "parede_alta", p=0.8),
                     R("abajur", "sobre", n=[1, 2]), R("cortina", "janela")],
    "suite_hotel": [R("cama_hotel_king", "parede", longe_porta=True), R("criado_mudo", "parede", n=[2, 2]), R(["sofa_couro", "sofa_3"], "parede"), R("poltrona", "parede", n=[1, 2]),
                    R("mesa_centro", "centro"), R("tapete", "centro"), R("escrivaninha_hotel", "parede"), R("frigobar", "parede"), R("tv_parede", "parede_alta"),
                    R("ar_condicionado", "parede_alta", n=[1, 2], se={"clima": ["quente"]}), R(["quadro_paisagem", "quadro_abstrato"], "parede_alta", n=[1, 3]), R("abajur", "sobre", n=[1, 2]),
                    R("vaso_flores", "sobre"), R("cortina", "janela")],
    "cafe_pousada": [R("buffet_cafe", "parede", longe_porta=True), R("mesa_restaurante", "fileiras", eixo="atravessado", corredor=0.8, max=5), R("cristaleira", "parede", p=0.5),
                     R("quadro_paisagem", "parede_alta", n=[1, 2]), R("cortina", "janela")],
    "camara_fria": [R("estante_aco", "parede", n="encher", max=4), R("paleteira_caixas", "centro", p=0.6), R("luminaria_tubo", "teto")],
    "producao_acougue": [R("bancada_pia", "parede", n=[1, 2]), R("balcao_refrigerado", "parede"), R("freezer_horizontal", "parede"), R("lixeira_cozinha", "canto"), TUBO],
    "producao_padaria": [R("forno_padaria", "parede"), R("bancada_pia", "parede"), R("estante_aco", "parede", n=[1, 2]), R("estufa_salgados", "sobre", p=0.5), TUBO],
    "doca": [R("paleteira_caixas", "fileiras", eixo="frente", corredor=1.4, max=8), R("empilhadeira", "parede"), R("estante_aco", "parede", n=[1, 3]), R("luminaria_tubo", "teto", grade=3.6)],
    "salao_festas": [R("mesa_restaurante", "fileiras", eixo="atravessado", corredor=0.9, max=8), R("aparador", "parede", n=[1, 2]), R("geladeira_duplex", "parede"),
                     R("sofa_3", "parede", p=0.6), R("tv_parede", "parede_alta", p=0.6), R("quadro_abstrato", "parede_alta", n=[1, 2]), R("lustre", "teto", p=0.6)],
}

# =================================================================== programas (lojas e salas)
def tenant(nome, regras, empregos, horario=(8, 18)):
    return {"nome": nome, "horario": list(horario), "dias": [1, 2, 3, 4, 5], "empregos": empregos, "loja": regras}


P = {
    "_doc": "Programas das lojas grandes e das salas comerciais (mesmo formato de programas.json).",
    "supermercado": {
        "nome": "Supermercado", "horario": [7, 22], "dias": [0, 1, 2, 3, 4, 5, 6], "piso": "porcelanato", "parede": "tinta_branca",
        "empregos": [{"job": "caixa_mercado", "vagas": 3}, {"job": "repositor", "vagas": 2}],
        "loja": [R("checkout_mercado", "fileiras", eixo="atravessado", corredor=1.2, max=6, olha="fundo"),
                 R("caixa_autoatendimento", "parede", n=[0, 2], perto_porta=True, se={"classe": ["A", "B", "C"]}),
                 R("carrinhos_mercado", "parede", perto_porta=True), R("cestas_mercado", "canto", perto_porta=True),
                 R("expositor_refrigerado", "parede", n=[1, 3], longe_porta=True), R("balcao_frios", "parede", longe_porta=True), R("balcao_padaria", "parede"),
                 R("banca_hortifruti", "centro", n=[1, 3]), R("balanca_mercado", "parede", p=0.8), R("ilha_congelados", "centro", n=[1, 2]),
                 R("gondola_alta", "fileiras", eixo="frente", corredor=1.6, max=160, quebra=5, dupla=True), R("expositor_bebidas", "parede", n=[1, 3]), R("prateleira_mercado", "parede", n="encher", max=8),
                 R("luminaria_tubo", "teto", grade=3.0), EXT, R("camera_seguranca", "parede_alta", n=[2, 4]), R("quadro_alvara", "parede_alta")]},
    "atacarejo": {
        "nome": "Atacarejo", "horario": [7, 21], "dias": [0, 1, 2, 3, 4, 5, 6], "piso": "piso_industrial", "parede": "bloco_concreto",
        "empregos": [{"job": "caixa_mercado", "vagas": 3}, {"job": "repositor", "vagas": 2}],
        "loja": [R("checkout_mercado", "fileiras", eixo="atravessado", corredor=1.3, max=8, olha="fundo"), R("carrinhos_mercado", "parede", n=[1, 2], perto_porta=True),
                 R("porta_palete", "fileiras", eixo="frente", corredor=2.6, max=160, quebra=6, dupla=True), R("ilha_congelados", "parede", n=[1, 3]), R("expositor_refrigerado", "parede", n=[1, 2], longe_porta=True),
                 R("paleteira_caixas", "centro", n=[1, 4]), R("empilhadeira", "canto", p=0.7), R("luminaria_tubo", "teto", grade=3.6), EXT,
                 R("camera_seguranca", "parede_alta", n=[2, 4])]},
    "sala_advocacia": tenant("Escritório de advocacia", mesa_trabalho((1, 2), [R("estante_livros", "parede", n=[1, 3]), R("cadeira_espera", "parede", n=[1, 2]),
                             R("quadro_formatura", "parede_alta", n=[1, 2]), R("ar_condicionado", "parede_alta", se={"clima": ["quente"]}), PERS]), [{"job": "advogado", "vagas": 2}]),
    "sala_contabilidade": tenant("Escritório de contabilidade", mesa_trabalho((2, 4), [R("arquivo", "parede", n=[2, 4]), R("impressora", "sobre"), R("calendario_parede", "parede_alta"), PERS, TUBO]),
                                 [{"job": "contador", "vagas": 2}, {"job": "auxiliar_escritorio", "vagas": 1}]),
    "sala_dentista": tenant("Consultório odontológico", [R("cadeira_odontologica", "centro"), R("armario_medicamentos", "parede"), R("pia_cirurgica", "parede"),
                            R("mesa_escritorio", "parede", chave="mesa"), R("cadeira_escritorio", "frente_de", frente="mesa"), R("cadeira_espera", "parede", perto_porta=True),
                            R("quadro_formatura", "parede_alta"), PERS, TUBO], [{"job": "dentista", "vagas": 1}, {"job": "recepcionista", "vagas": 1}]),
    "sala_psicologia": tenant("Consultório de psicologia", [R("poltrona", "parede", n=[2, 2]), R(["sofa_2", "sofa_couro"], "parede"), R("mesa_centro", "centro", p=0.6),
                              R("estante_livros", "parede"), R("vaso_planta_grande", "canto"), R("quadro_abstrato", "parede_alta"), R("abajur", "sobre"), R("cortina", "janela")],
                              [{"job": "psicologo", "vagas": 1}], (9, 20)),
    "sala_imobiliaria": tenant("Imobiliária", mesa_trabalho((2, 3), [R("cadeira_espera", "parede", n=[1, 2]), R("mural_avisos", "parede_alta", n=[1, 2]), R("quadro_paisagem", "parede_alta"), PERS, TUBO]),
                               [{"job": "corretor_imoveis", "vagas": 2}], (9, 18)),
    "sala_medica": tenant("Consultório médico", [R("mesa_escritorio", "parede", chave="mesa", longe_porta=True), R("cadeira_escritorio", "frente_de", frente="mesa"),
                          R("maca_consultorio", "parede"), R("biombo", "parede", p=0.6), R("pia_banheiro", "parede", p=0.6), R("cadeira_espera", "parede", n=[1, 2]),
                          R("quadro_formatura", "parede_alta", n=[1, 2]), PERS, TUBO], [{"job": "medico", "vagas": 1}, {"job": "recepcionista", "vagas": 1}]),
    "sala_estetica": tenant("Clínica de estética", [R("maca_consultorio", "parede", n=[1, 2]), R("cadeira_cabeleireiro", "parede", p=0.5), R("armario_aco", "parede"),
                            R("vaso_planta_grande", "canto"), R("espelho_parede", "parede_alta"), R("cortina", "janela")], [{"job": "esteticista", "vagas": 2}], (9, 19)),
    "sala_seguros": tenant("Corretora de seguros", mesa_trabalho((1, 3), [R("cadeira_espera", "parede"), R("arquivo", "parede"), PERS, TUBO]), [{"job": "corretor_seguros", "vagas": 2}]),
    "sala_engenharia": tenant("Escritório de engenharia", mesa_trabalho((2, 3), [R("mesa_reuniao", "centro", p=0.5), R("estante_aco", "parede"), R("impressora", "parede", p=0.0),
                              R("mapa_area", "parede_alta"), PERS, TUBO]), [{"job": "engenheiro", "vagas": 2}]),
    "sala_despachante": tenant("Despachante", mesa_trabalho((2, 2), [R("cadeira_espera", "parede", n=[1, 3]), R("arquivo", "parede", n=[1, 2]), R("mural_avisos", "parede_alta"), TUBO]),
                               [{"job": "despachante", "vagas": 1}, {"job": "auxiliar_escritorio", "vagas": 1}]),
}

# =================================================================== acabamentos
def F(piso, parede, barrado=None, alt=1.5):
    d = {"piso": piso, "parede": parede}
    if barrado:
        d["barrado"] = barrado
        d["barrado_altura"] = alt
    return d


ESC_PUB = F(["granilite", "ceramica_bege", "piso_vinilico"], ["tinta_escola_amarela", "tinta_escola_azul", "tinta_verde_agua", "tinta_branca"], ["azulejo_branco", "tinta_cinza"], 1.2)
ESC_PAR = F(["porcelanato", "piso_vinilico", "laminado_claro"], ["tinta_off_white", "tinta_branca", "tinta_cinza_claro"])
SAU_PUB = F(["vinilico_hospitalar", "vinilico_verde", "granilite"], ["tinta_hospital", "tinta_verde_hospital"], ["azulejo_branco"], 1.5)
SAU_PAR = F(["vinilico_azul", "porcelanato_grande", "vinilico_hospitalar"], ["tinta_off_white", "tinta_hospital"])
WET = F(["ceramica_branca", "porcelanato"], ["azulejo_branco"], ["azulejo_branco", "azulejo_metro"], 2.85)
POL = F(["granilite", "ceramica_cinza", "piso_industrial"], ["tinta_cinza_policia", "tinta_branca", "tinta_cinza_claro"], ["tinta_cinza"], 1.2)
HOT_S = F(["porcelanato", "laminado_claro", "ceramica_bege"], ["tinta_bege_hotel", "tinta_off_white"])
HOT_L = F(["carpete_hotel", "carpete_hotel_azul", "porcelanato_madeira", "assoalho_largo"], ["papel_parede_hotel", "tinta_bege_hotel", "lambri"])
GAR = F(["epoxi_cinza", "piso_industrial"], ["tinta_vermelha_bombeiros", "bloco_concreto", "tinta_cinza"])

ACAB = {"servicos": {
    "_doc": "Piso e parede por tipo de sala de serviço: 'publica' para rede pública e bairro C a E, 'particular' para rede particular ou bairro A e B.",
    "circulacao": {"publica": ESC_PUB, "particular": ESC_PAR},
    "circulacao_saude": {"publica": SAU_PUB, "particular": SAU_PAR},
    "circulacao_hotel": {"publica": HOT_S, "particular": HOT_L},
    **{k: {"publica": ESC_PUB, "particular": ESC_PAR} for k in ["sala_aula", "sala_aula_faculdade", "sala_professores", "secretaria", "coordenacao", "biblioteca", "sala_informatica",
                                                              "laboratorio", "sala_artes", "refeitorio", "cantina", "sala_infantil", "bercario"]},
    **{k: {"publica": SAU_PUB, "particular": SAU_PAR} for k in ["recepcao_saude", "sala_vacina", "farmacia_posto", "curativo", "consultorio_odonto", "triagem", "raio_x",
                                                              "sala_emergencia", "observacao", "pronto_socorro", "centro_cirurgico", "uti", "posto_enfermagem", "enfermaria",
                                                              "quarto_internacao", "preparo_cirurgico"]},
    **{k: {"publica": WET} for k in ["expurgo", "vestiario", "fraldario", "banheiro_infantil", "producao_acougue", "camara_fria"]},
    **{k: {"publica": POL} for k in ["plantao", "cartorio", "sala_delegado", "identificacao", "interrogatorio", "armaria", "investigacao", "arquivo", "estoque_provas",
                                    "sala_comando_base", "sala_operacoes", "comando", "sala_radio", "alojamento", "vestiario_epi"]},
    "cela": {"publica": F(["piso_cela"], ["parede_cela"])},
    "garagem_viaturas": {"publica": GAR},
    "doca": {"publica": F(["piso_industrial"], ["bloco_concreto"])},
    **{k: {"publica": HOT_S, "particular": HOT_L} for k in ["lobby_hotel", "quarto_hotel", "suite_hotel", "restaurante", "bar_hotel", "cafe_pousada", "salao_festas"]},
    "auditorio": {"publica": F(["carpete_cinza", "piso_vinilico"], ["tinta_cinza_claro", "lambri"])},
    "producao_padaria": {"publica": F(["ceramica_branca"], ["azulejo_branco"])},
}}


def main():
    ids = set()
    for f in [os.path.join(ROOT, "data", "objects.json")] + glob.glob(os.path.join(ROOT, "data", "objects", "*.json")):
        with open(f, encoding="utf-8") as fh:
            ids |= {o["id"] for o in json.load(fh)}
    surf = set()
    for f in ["surfaces.json", "surfaces_interiores.json", "surfaces_servicos.json"]:
        with open(os.path.join(ROOT, "data", f), encoding="utf-8") as fh:
            surf |= set(json.load(fh).keys())
    bad = []
    for name, rules in list(A.items()) + [(k, v["loja"]) for k, v in P.items() if k != "_doc"]:
        if name == "_doc":
            continue
        for r in rules:
            for o in r["obj"]:
                if o not in ids:
                    bad.append("%s: %s" % (name, o))
    for k, v in ACAB["servicos"].items():
        if k == "_doc":
            continue
        for rede, f in v.items():
            for s in f["piso"] + f["parede"] + f.get("barrado", []):
                if s not in surf:
                    bad.append("acabamento %s/%s: %s" % (k, rede, s))
    if bad:
        raise SystemExit("objetos/superfícies que não existem:\n  " + "\n  ".join(sorted(set(bad))))
    # sala sem arranjo nem programa vira sala vazia: avisa
    for k in COMODOS:
        if k != "_doc" and k not in A and k not in ("sala_comercial",):
            print("aviso: cômodo sem arranjo:", k)
    for name, data in [("comodos", COMODOS), ("arranjos", A), ("programas", P), ("acabamentos", ACAB)]:
        path = os.path.join(OUT, name + ".servicos.json")
        with open(path, "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=1)
        print("escreveu", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
