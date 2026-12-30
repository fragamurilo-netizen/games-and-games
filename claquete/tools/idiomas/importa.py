#!/usr/bin/env python3
"""Junta as folhas de tradução (id EN ^ ES) em data/idiomas/en.json e es.json.
Uso: python3 -I tools/idiomas/importa.py LISTA.json PASTA_DAS_FOLHAS
Confere se cada tradução tem os mesmos %s e {nomes} do português."""
import glob, json, re, sys
ESP = re.compile(r"%[+0-9.]*[sdf]")
NOME = re.compile(r"\{[A-Za-z_][A-Za-z_0-9]*\}")

def confere(pt, v):
    if sorted(n for n in NOME.findall(pt) if n != "{xo}") != sorted(NOME.findall(v)): return "nomes"
    if re.search(r"\{\d+\}|\[\d+:", v):
        n = len(ESP.findall(pt.replace("%%", "")))
        if any(int(a or b) > n for a, b in re.findall(r"\{(\d+)\}|\[(\d+):", v)): return "posição"
        return ""
    if ESP.findall(pt.replace("%%", "")) != ESP.findall(v.replace("%%", "")): return "especificadores"
    return ""

def main():
    lista = json.load(open(sys.argv[1])); en, es, erros, vistos = {}, {}, [], set()
    for f in sorted(glob.glob(sys.argv[2] + "/*.txt")):
        for ln in open(f):
            ln = ln.rstrip("\n")
            if not ln.strip(): continue
            m = re.match(r"= (.*?) \^ (.*?) \^ (.*)$", ln)       # folha de sobras: = português ^ EN ^ ES
            if m: lista.append([m[1].replace("\\n", "\n")]); ln = f"{len(lista) - 1} {m[2]} ^ {m[3]}"
            m = re.match(r"(\d+) (.*?) \^ (.*)$", ln)
            if not m: erros.append(("formato", f, ln[:80])); continue
            i = int(m[1]); pt = lista[i][0]; vistos.add(i)
            for v, d in ((m[2], en), (m[3], es)):
                v = v.replace("\\n", "\n")
                v = pt[:len(pt) - len(pt.lstrip())] + v.strip() + pt[len(pt.rstrip()):] if pt.strip() else v
                e = confere(pt, v)
                if e: erros.append((e, i, pt[:90], v[:90]))
                else: d[pt] = v
    for n, d in (("en", en), ("es", es)):
        # cada frase de um texto comprido também vale sozinha: na tela elas se juntam a outras
        for pt, v in list(d.items()):
            a, b = (re.split(r"(?<=[.!?]) (?=[A-ZÀ-Ú%¿¡\"])", x) for x in (pt, v))
            if len(a) < 2 or len(a) != len(b) or re.search(r"\{\d+\}|\[\d+:", v): continue
            for x, y in zip(a, b):
                if ESP.findall(x.replace("%%", "")) == ESP.findall(y.replace("%%", "")) and len(x) > 6: d.setdefault(x, y)
        json.dump(d, open(f"data/idiomas/{n}.json", "w"), ensure_ascii=False, indent=0, sort_keys=False)
        print(n, len(d))
    print(len(erros), "problemas"); [print(e) for e in erros[:60]]
if __name__ == "__main__": main()
