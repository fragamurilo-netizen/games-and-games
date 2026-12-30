"""python3 tools/corner_summary.py /tmp/pares.csv"""
import csv
import sys
from collections import Counter, defaultdict
from math import isclose
from pathlib import Path
from statistics import mean, pstdev, quantiles

KEYS = {
    "distancia": ("distancia", "Longa → curta"),
    "postura": ("grade_s", "Cautelosa → agressiva"),
    "ritmo": ("ritmo_min", "Baixo → alto"),
    "combinacoes": ("tentativas", "Avulsos → longas"),
    "alvo": ("pernas", "Cabeça → pernas"),
    "jogo": ("tent_queda", "Em pé → queda"),
    "por_cima": ("ameacas", "Bater → finalizar"),
    "por_baixo": ("reversoes", "Levantar → raspar"),
    "contra": ("contras", "Desativado → ativo"),
    "base": ("acertos", "Ortodoxa → canhota"),
}


def read(source):
    pairs = defaultdict(lambda: defaultdict(dict))
    results = defaultdict(lambda: defaultdict(Counter))
    wins = defaultdict(lambda: [0, 0])
    with source.open(encoding="utf-8") as f:
        rows = csv.DictReader(f)
        fields = rows.fieldnames[10:-2]
        for row in rows:
            if row["lado"] != "0":
                continue
            key = row["instrucao"]
            rnd, branch = int(row["round"]), int(row["ramo"])
            pairs[key, rnd][row["par"]][branch] = row
            if row["desfecho"]:
                wins[key][branch] += int(row["vencedor"] == "0")
                results[key, rnd][branch][row["desfecho"]] += 1
    return pairs, results, wins, fields


def summarize(source):
    pairs, results, wins, fields = read(source)
    report = []
    ground = []
    with source.open(encoding="utf-8") as f:
        raw = list(csv.DictReader(f))
    for key, side, position in [("por_cima", "0", "por cima"), ("por_baixo", "1", "por baixo")]:
        rows = pairs[key, 2]
        same = {i for i, ab in rows.items() if all(ab[0][field] == ab[1][field] for field in fields)}
        control = {row["par"] for row in raw if row["round"] == "2" and row["instrucao"] == key
                   and row["lado"] == side and float(row["controle_s"]) > 0.0}
        ground.append(f"Na instrução {position}, {len(same)} de {len(rows)} pares não mudaram nenhuma métrica do segundo round. "
                      f"Em {len(same-control)} desses casos não houve sequer tempo de controle registrado "
                      f"para {'o atleta' if side == '0' else 'o adversário'}. O controle também inclui grade, "
                      "portanto é apenas um limite superior para a oportunidade no chão.")
    with source.with_name("distribuicao.csv").open("w", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow("instrucao round metrica n media_a media_b delta desvio_delta p10 p50 p90 sobe igual cai".split())
        for (key, rnd), branches in pairs.items():
            for metric in fields:
                sample = [(float(ab[0][metric]), float(ab[1][metric])) for ab in branches.values()
                          if len(ab) == 2 and ab[0][metric] and ab[1][metric]]
                if not sample:
                    continue
                a, b = zip(*sample)
                diff = [y - x for x, y in sample]
                if rnd == 1:
                    assert not any(diff), "Intervenção antecipada"
                q = quantiles(diff, n=10, method="inclusive") if len(diff) > 1 else diff * 9
                summary = [mean(a), mean(b), mean(diff), pstdev(diff), q[0], q[4], q[8]]
                plus = sum(x > 1e-7 for x in diff)
                equal = sum(isclose(x, 0.0, abs_tol=1e-7) for x in diff)
                writer.writerow([key, rnd, metric, len(diff)] + [round(x, 5) for x in summary]
                                + [plus, equal, len(diff)-plus-equal])
                if rnd == 2 and metric == KEYS[key][0]:
                    report.append(f"| {key} · {KEYS[key][1]} | {metric} | {len(diff)} | {mean(a):.2f} | "
                                  f"{mean(b):.2f} | {mean(diff):+.2f} | {q[0]:+.2f} a {q[8]:+.2f} | "
                                  f"{equal} | {wins[key][0]} / {wins[key][1]} |")
    with source.with_name("desfechos.csv").open("w", encoding="utf-8") as f:
        writer = csv.writer(f)
        writer.writerow("instrucao round ramo metodo n".split())
        for (key, rnd), branches in sorted(results.items()):
            for branch, counts in sorted(branches.items()):
                for method, count in counts.items():
                    writer.writerow([key, rnd, branch, method, count])
    count = sum(len(v) for (key, rnd), v in pairs.items() if rnd == 2)
    output = f"""# Córner · {count} pares com a mesma semente

Cada par repete o primeiro round sem intervenção. As estatísticas dos dois ramos foram idênticas nesse round.
Depois do primeiro intervalo, um único campo do atleta 0 muda entre A e B. Todos os demais campos dos dois atletas seguem fixos.
A amostra inclui apenas combates que chegaram ao intervalo. As vitórias são do combate completo e as médias abaixo são do segundo round.

| Instrução A → B | Indicador | Pares | A | B | Diferença | P10 a P90 da diferença | Sem variação no indicador | Vitórias A / B |
|---|---|---:|---:|---:|---:|---:|---:|---:|
""" + "\n".join(report) + """

A distância é o índice médio ponderado pelo tempo em pé, com 0 para longa, 1 para média e 2 para curta. Grade, controle, clinch e solo estão em segundos.
O ritmo é o número de tentativas de golpe por minuto. Evitados soma esquivas, erros do adversário e bloqueios. Desgaste mede a queda da reserva de fôlego ao longo do round.
A distribuição por round compara apenas pares em que os dois ramos alcançaram esse round. Os desfechos incluem todos os ramos, inclusive quando apenas um alcançou o terceiro round.
O sorteio pode divergir depois da primeira decisão diferente porque muda o número de ações. Os resultados descrevem a amostra, sem demonstrar superioridade universal.
"""
    output += "\n## Oportunidades no chão\n\n" + "\n\n".join(ground) + "\n"
    if all(max(score) < len(pairs[key, 2]) for key, score in wins.items()):
        output += "\nNenhum plano venceu todos os seus confrontos.\n"
    source.with_name("resumo.md").write_text(output, encoding="utf-8")


if __name__ == "__main__":
    summarize(Path(sys.argv[1]))
