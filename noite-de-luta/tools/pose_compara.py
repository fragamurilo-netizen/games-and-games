#!/usr/bin/env python3
"""Compara duas gravações de tools/pose_igual.gd: python3 tools/pose_compara.py ANTES DEPOIS
Diz, por cena, em quantos quadros a pose mudou e o maior desvio de um osso. Sai com 1 se algo mudou."""
import array, pathlib, struct, sys


def quadros(p):
    d = p.read_bytes()
    i, out = 0, []
    while i < len(d):
        n = struct.unpack_from('<I', d, i)[0]
        a = array.array('f'); a.frombytes(d[i + 4:i + 4 + 4 * n])
        out.append(a); i += 4 + 4 * n
    return out


antes, depois = map(pathlib.Path, sys.argv[1:3])
mudou = 0
nomes = sorted(p.stem for p in antes.glob('*.f32'))
if not nomes:
    sys.exit('nada gravado em %s' % antes)
for nome in nomes:
    if not (depois / (nome + '.f32')).exists():
        print(nome, 'falta em', depois); mudou = 1; continue
    a, b = quadros(antes / (nome + '.f32')), quadros(depois / (nome + '.f32'))
    ea, eb = [(d / (nome + '.txt')).read_text().splitlines() for d in (antes, depois)]
    pior, primeiro, dif = 0.0, None, 0
    for i, (x, y) in enumerate(zip(a, b)):
        if x == y and ea[i] == eb[i]:
            continue
        dif += 1
        primeiro = i if primeiro is None else primeiro
        pior = max(pior, max((abs(p - q) for p, q in zip(x, y)), default=0.0)) if len(x) == len(y) else float('inf')
    ok = dif == 0 and len(a) == len(b)
    mudou |= not ok
    print(f"{nome:18s} {len(a)} quadros: " + ("idênticos" if ok else f"{dif} diferentes, desde o {primeiro}, maior desvio {pior:.6f}"))
sys.exit(int(mudou))
