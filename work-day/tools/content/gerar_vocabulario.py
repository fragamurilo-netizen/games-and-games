#!/usr/bin/env python3
"""Gera data/ia/papo/vocabulario.json: todas as palavras em português que o próprio jogo já usa.

A conversa livre usa essa lista para não "corrigir" palavra que existe e para devolver o acento
certo quando o jogador digita sem ele. Rode de novo depois de acrescentar muito texto:
    python3 tools/content/gerar_vocabulario.py
"""
import collections
import json
import pathlib
import re
import unicodedata

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "data/ia/papo/vocabulario.json"
WORD = re.compile(r"[A-Za-zÀ-ÿ]+(?:-[A-Za-zÀ-ÿ]+)*")


def texts(node):
    if isinstance(node, dict):
        for key, value in node.items():
            if key not in ("id", "_doc", "se", "peso", "formula"):
                yield from texts(value)
    elif isinstance(node, list):
        for value in node:
            yield from texts(value)
    elif isinstance(node, str) and " " in node and "_" not in node and "==" not in node:
        yield node


def strip(word):
    plain = unicodedata.normalize("NFD", word)
    return "".join(c for c in plain if unicodedata.category(c) != "Mn")


count = collections.Counter()
for path in sorted((ROOT / "data").rglob("*.json")):
    if path == OUT:
        continue
    for text in texts(json.loads(path.read_text(encoding="utf-8"))):
        for word in WORD.findall(re.sub(r"\{[^}]*\}|#[^#]*#", " ", text)):
            if word[0].islower() and len(word) > 1:
                count[word.lower()] += 1

# "esta" e "está" existem: a forma sem acento fica com quem aparece mais, e a outra continua válida.
groups = collections.defaultdict(list)
for word, n in count.items():
    groups[strip(word)].append((n, word))
words = []
for plain in sorted(groups):
    words += [w for _, w in sorted(groups[plain], reverse=True)]
OUT.write_text(json.dumps({"_doc": "Gerado por tools/content/gerar_vocabulario.py a partir dos textos do jogo. Não edite à mão.",
                           "palavras": " ".join(words)}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print(len(words), "palavras,", OUT.stat().st_size, "bytes")
