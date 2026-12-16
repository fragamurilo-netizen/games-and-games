#!/usr/bin/env python3
"""Empregos e uniformes dos prédios de serviço (escola, saúde, polícia, bombeiros, hotel, mercado,
salas comerciais). Acrescenta em data/jobs.json e data/appearance.json (estilos) sem mexer no que
já existe; rodar de novo não duplica.  Uso: python3 tools/content/empregos_servicos.py"""
import json, os

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
SEG_SEX = [1, 2, 3, 4, 5]
SEG_SAB = [1, 2, 3, 4, 5, 6]
TODOS = [0, 1, 2, 3, 4, 5, 6]
PLANTAO_A = [1, 3, 5, 0]          # 12x36: dia sim, dia não
PLANTAO_B = [2, 4, 6]


def J(id, nome, atividade, turno, dias, salario, uniforme, idade, **kw):
    d = {"id": id, "nome": nome, "atividade": atividade, "turno": turno, "dias": dias, "salario": salario,
         "uniforme": uniforme, "idade": idade}
    d.update(kw)
    return d


JOBS = [
    # saúde
    J("medico", "Médico plantonista", "trabalhar_mesa", [7, 19], PLANTAO_A, 650, "saude", [26, 70]),
    J("medico_noite", "Médica plantonista (noite)", "trabalhar_mesa", [19, 7], PLANTAO_B, 700, "saude", [26, 70]),
    J("enfermeiro", "Enfermeiro", "trabalhar_balcao", [7, 19], PLANTAO_A, 300, "enfermagem", [22, 66]),
    J("tecnico_enfermagem", "Técnica de enfermagem", "trabalhar_balcao", [7, 19], PLANTAO_B, 170, "enfermagem", [19, 64]),
    J("recepcionista_saude", "Recepcionista de unidade de saúde", "trabalhar_balcao", [7, 19], SEG_SAB, 105, "social", [18, 62]),
    J("dentista", "Dentista", "trabalhar_mesa", [8, 17], SEG_SEX, 380, "saude", [24, 70]),
    J("agente_saude", "Agente comunitária de saúde", "patrulhar", [8, 17], SEG_SEX, 110, "agente_saude", [18, 64], na_rua=True),
    J("telefonista_emergencia", "Telefonista do 192", "trabalhar_mesa", [7, 19], PLANTAO_A, 120, "social", [19, 60]),
    # escola
    J("professor_universitario", "Professor universitário", "dar_aula", [8, 22], SEG_SEX, 420, "social", [27, 72]),
    J("secretario_escolar", "Secretária escolar", "trabalhar_mesa", [7, 16], SEG_SEX, 120, "social", [20, 64]),
    J("merendeira", "Merendeira", "trabalhar_forno", [6, 14], SEG_SEX, 95, "merendeira", [20, 66]),
    J("inspetor_escolar", "Inspetor de alunos", "patrulhar", [7, 17], SEG_SEX, 100, "social", [20, 66]),
    J("bibliotecario", "Bibliotecária", "trabalhar_balcao", [8, 17], SEG_SEX, 160, "social", [23, 68]),
    J("educadora_infantil", "Educadora infantil", "dar_aula", [7, 17], SEG_SEX, 120, "creche", [19, 64]),
    J("servente", "Auxiliar de limpeza", "repor_prateleira", [6, 15], SEG_SAB, 85, "limpeza", [18, 66]),
    # polícia e bombeiros
    J("policial_militar", "Policial militar", "patrulhar", [7, 19], PLANTAO_A, 200, "policia", [21, 55], policia=True, arma="pistola"),
    J("policial_militar_noite", "Policial militar (noite)", "patrulhar", [19, 7], PLANTAO_B, 220, "policia", [21, 55], policia=True, arma="pistola"),
    J("comandante_pm", "Comandante de batalhão", "trabalhar_mesa", [8, 18], SEG_SEX, 520, "policia", [38, 60], policia=True, arma="pistola"),
    J("escrivao", "Escrivã de polícia", "trabalhar_mesa", [8, 18], SEG_SEX, 280, "social", [23, 64], policia=True, arma="pistola"),
    J("investigador", "Investigador de polícia", "trabalhar_mesa", [9, 19], SEG_SEX, 300, "policia_civil", [23, 60], policia=True, arma="pistola"),
    J("bombeiro_noite", "Bombeiro militar (noite)", "trabalhar_mesa", [19, 7], PLANTAO_A, 200, "bombeiro", [21, 52]),
    # hotel
    J("recepcionista_hotel", "Recepcionista de hotel", "trabalhar_balcao", [7, 15], TODOS, 115, "hotel", [18, 60]),
    J("recepcionista_hotel_noite", "Recepcionista de hotel (noite)", "trabalhar_balcao", [23, 7], TODOS, 125, "hotel", [18, 60]),
    J("camareira", "Camareira", "repor_prateleira", [7, 15], SEG_SAB, 95, "camareira", [18, 62]),
    J("gerente_hotel", "Gerente de hotel", "trabalhar_mesa", [9, 18], SEG_SEX, 380, "social", [28, 66]),
    J("cozinheiro", "Cozinheiro", "trabalhar_forno", [6, 15], SEG_SAB, 130, "padeiro", [18, 66]),
    J("porteiro", "Porteiro", "trabalhar_balcao", [7, 19], PLANTAO_A, 105, "vigilante", [20, 70]),
    J("porteiro_noite", "Porteiro (noite)", "trabalhar_balcao", [19, 7], PLANTAO_B, 115, "vigilante", [20, 70]),
    J("seguranca", "Segurança", "patrulhar", [7, 19], PLANTAO_A, 130, "vigilante", [21, 58]),
    # mercado
    J("gerente_mercado", "Gerente de supermercado", "trabalhar_mesa", [8, 18], SEG_SAB, 340, "mercado", [25, 64]),
    J("operador_empilhadeira", "Operador de empilhadeira", "repor_prateleira", [6, 15], SEG_SAB, 130, "mercado", [20, 60]),
    # salas comerciais
    J("advogado", "Advogada", "trabalhar_mesa", [9, 19], SEG_SEX, 480, "social", [25, 75]),
    J("contador", "Contador", "trabalhar_mesa", [8, 18], SEG_SEX, 340, "social", [23, 72]),
    J("psicologo", "Psicóloga", "trabalhar_mesa", [9, 20], SEG_SEX, 300, "social", [24, 72]),
    J("corretor_imoveis", "Corretor de imóveis", "trabalhar_mesa", [9, 18], SEG_SAB, 260, "social", [21, 70]),
    J("corretor_seguros", "Corretora de seguros", "trabalhar_mesa", [9, 18], SEG_SEX, 260, "social", [22, 70]),
    J("engenheiro", "Engenheiro civil", "trabalhar_mesa", [8, 18], SEG_SEX, 450, "social", [24, 70]),
    J("despachante", "Despachante", "trabalhar_mesa", [8, 17], SEG_SEX, 200, "social", [22, 72]),
    J("esteticista", "Esteticista", "atender_salao", [9, 19], SEG_SAB, 150, "", [19, 66]),
    J("auxiliar_escritorio", "Auxiliar de escritório", "trabalhar_mesa", [8, 17], SEG_SEX, 110, "social", [18, 60]),
]

ESTILOS = {
    "saude": {"blusa": ["camisa"], "calca": ["calca_social"], "cores_blusa": ["#f7f9fa"], "cores_calca": ["#e9eef1", "#c9d6df"], "calcado": ["#f2f3f4", "#1c1c1c"]},
    "enfermagem": {"blusa": ["camiseta"], "calca": ["calca_social"], "cores_blusa": ["#7fb7a8", "#8fb3d1", "#f2f3f4"], "cores_calca": ["#7fb7a8", "#8fb3d1", "#f2f3f4"], "calcado": ["#f2f3f4"]},
    "agente_saude": {"blusa": ["camiseta"], "calca": ["calca_jeans"], "cores_blusa": ["#2e86c1"], "cores_calca": ["#2c3e50"], "calcado": ["#1c1c1c"], "chapeu": "bone"},
    "merendeira": {"blusa": ["camiseta"], "calca": ["calca_social"], "cores_blusa": ["#ffffff"], "cores_calca": ["#ffffff"], "calcado": ["#ecf0f1"], "chapeu": "touca_branca"},
    "creche": {"blusa": ["camiseta"], "calca": ["calca_jeans"], "cores_blusa": ["#f5b041", "#58d68d", "#5dade2"], "cores_calca": ["#2c3e50"], "calcado": ["#ecf0f1", "#1c1c1c"]},
    "limpeza": {"blusa": ["camiseta"], "calca": ["calca_social"], "cores_blusa": ["#5d6d7e"], "cores_calca": ["#34495e"], "calcado": ["#1c1c1c"]},
    "policia_civil": {"blusa": ["camisa", "camiseta"], "calca": ["calca_jeans"], "cores_blusa": ["#1c2833", "#566573", "#f2f3f4"], "cores_calca": ["#212f3d"], "calcado": ["#17202a"], "cinto": True},
    "hotel": {"blusa": ["camisa", "blusa_social"], "calca": ["calca_social", "saia_social"], "cores_blusa": ["#1c2833"], "cores_calca": ["#1c2833"], "calcado": ["#0f0f0f"]},
    "camareira": {"blusa": ["camisa_polo"], "calca": ["calca_social"], "cores_blusa": ["#a9cce3", "#d5dbdb"], "cores_calca": ["#2c3e50"], "calcado": ["#ecf0f1"]},
}


def _append_list(path, items):
    if not items:
        return
    txt = open(path, encoding="utf-8").read().rstrip()
    assert txt.endswith("]")
    body = ",\n".join(json.dumps(i, ensure_ascii=False) for i in items)
    txt = txt[:-1].rstrip() + ",\n" + body + "\n]\n"
    json.loads(txt)
    open(path, "w", encoding="utf-8").write(txt)


def _add_keys(path, key, new):
    ## Põe chaves novas dentro do objeto "key" (no fim dele), sem reformatar o arquivo.
    if not new:
        return
    txt = open(path, encoding="utf-8").read()
    data = json.loads(txt)
    data[key].update(new)
    # o objeto "key" é o último do arquivo em appearance.json: fecha nele
    tail = txt.rstrip()
    assert tail.endswith("}")
    inner = tail[:-1].rstrip()
    assert inner.endswith("}")
    inner = inner[:-1].rstrip()
    body = ",\n".join("  %s: %s" % (json.dumps(k, ensure_ascii=False), json.dumps(v, ensure_ascii=False)) for k, v in new.items())
    out = inner + ",\n" + body + "\n }\n}\n"
    assert json.loads(out) == data, "appearance.json mudou de forma: confira"
    open(path, "w", encoding="utf-8").write(out)


def main():
    jp = os.path.join(ROOT, "data", "jobs.json")
    jobs = json.load(open(jp, encoding="utf-8"))
    have = {j["id"] for j in jobs}
    n = 0
    for j in JOBS:
        if j["id"] in have:
            jobs = [j if x["id"] == j["id"] else x for x in jobs]
        else:
            jobs.append(j)
            n += 1
    ap = os.path.join(ROOT, "data", "appearance.json")
    app = json.load(open(ap, encoding="utf-8"))
    acts = json.load(open(os.path.join(ROOT, "data", "activities.json"), encoding="utf-8"))
    act_ids = set(acts.keys()) if isinstance(acts, dict) else {a["id"] for a in acts}
    for j in JOBS:
        assert j["atividade"] in act_ids, j["atividade"]
        assert j["uniforme"] == "" or j["uniforme"] in app["estilos"] or j["uniforme"] in ESTILOS, j["uniforme"]
    # acrescenta no fim do texto, sem reformatar o resto (outras frentes também mexem nesses arquivos)
    _append_list(jp, [j for j in JOBS if j["id"] not in have])
    _add_keys(ap, "estilos", {k: v for k, v in ESTILOS.items() if k not in app["estilos"]})
    print("empregos novos: %d (total %d); estilos de uniforme: %d" % (n, len(jobs), len(ESTILOS)))


if __name__ == "__main__":
    main()
