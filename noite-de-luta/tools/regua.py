#!/usr/bin/env python3
"""Régua de qualidade 0 a 100 (docs/REGUA.md).
python3 tools/regua.py docs/regua/AVALIACAO.json [ANTERIOR.json]   imprime a tabela, com a diferença se houver anterior.
Pergunta não avaliada (null) fica fora da conta. Com menos de três respostas o item não recebe nota."""
import json, pathlib, sys

base = pathlib.Path(__file__).resolve().parent.parent / 'docs/regua'
crit = json.loads((base / 'criterios.json').read_text())['itens']


def notas(caminho):
    d = json.loads(pathlib.Path(caminho).read_text())
    out = {}
    for c in crit:
        a = d['itens'].get(c['id'])
        if not a:
            sys.exit(f"falta o item {c['id']} em {caminho}")
        p = a['pontos']
        if len(p) != 5 or any(v not in (0, 1, 2, None) for v in p):
            sys.exit(f"{c['id']}: são cinco respostas, cada uma 0, 1, 2 ou null")
        if not a.get('porque', '').strip():
            sys.exit(f"{c['id']}: nota sem justificativa não vale")
        ok = [v for v in p if v is not None]
        out[c['id']] = (round(100 * sum(ok) / (2 * len(ok))) if len(ok) >= 3 else None, len(ok), a['porque'])
    return d, out


d, agora = notas(sys.argv[1])
antes = notas(sys.argv[2])[1] if len(sys.argv) > 2 else None
print(f"Versão {d['versao']} · {d['quando']} · {d['quem']}\n")
print('| Item | Nota | Respostas |' + (' Antes |' if antes else '') + ' Por quê |\n|---|---|---|' + ('---|' if antes else '') + '---|')
for c in crit:
    n, k, porque = agora[c['id']]
    linha = f"| {c['nome']} | {'sem nota' if n is None else n} | {k} de 5 |"
    if antes:
        v = antes[c['id']][0]
        linha += f" {'sem nota' if v is None else v} |"
    print(linha + f' {porque} |')
com = [v[0] for v in agora.values() if v[0] is not None]
print(f"\nMédia dos {len(com)} itens com nota: {round(sum(com) / len(com))}. Itens sem nota: {len(crit) - len(com)}.")
