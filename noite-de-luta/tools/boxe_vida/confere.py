"""Confere as traduções das histórias do boxe: python3 tools/boxe_vida/confere.py en [boxeador empresario]"""
import os
import re
import sys

from gera import HERE, ROLES, load, strings


def blocks(path):
    out, cur = [], None
    with open(path, encoding="utf8") as f:
        for line in f.read().split("\n"):
            if line.startswith("# "):
                cur = (line[2:].strip(), [])
                out.append(cur)
            elif line.strip() != "" and cur:
                cur[1].append(line)
    return out


def pairs(role, lang):
    source = list(strings(load(role)))
    done = blocks(os.path.join(HERE, "%s_%s.txt" % (lang, role)))
    table = {}
    if [p[0] for p in source] != [t[0] for t in done]:
        a, b = [p[0] for p in source], [t[0] for t in done]
        print("ordem ou ids:", [i for i in a if i not in b], [i for i in b if i not in a])
    by_id = dict(done)
    for key, lines in source:
        if key not in by_id:
            continue
        if len(lines) != len(by_id[key]):
            print("TAMANHO", key, len(lines), len(by_id[key]))
            continue
        for pt, other in zip(lines, by_id[key]):
            skip = {"{Familia}", "{familia}"}
            x = sorted(set(re.findall(r"\{\w+\}", pt)) - skip)
            y = sorted(set(re.findall(r"\{\w+\}", other)) - skip)
            if x != y:
                print("NOME", key, pt, "=>", other)
            if pt in table and table[pt] != other and len(pt) > 14:
                print("DUPLO", key, pt, "=>", table[pt], "/", other)
            table.setdefault(pt, other)
    return table


if __name__ == "__main__":
    for name in sys.argv[2:] or ROLES:
        print(name, len(pairs(name, sys.argv[1])))
