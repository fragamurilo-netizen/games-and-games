#!/usr/bin/env python3
"""Junta movimentos do CMU ao clipes.{bin,json} que já existe, sem precisar das outras fontes.

Uso: python3 tools/content/gerar_extras.py <pasta cmu-mocap/data>
Rodar de novo troca os extras; rode depois de gerar_clipes.py.
"""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(__file__))
import gerar_clipes as g  # noqa: E402

# nome: (arquivo, início, fim, laço) em quadros de 120 por segundo
EXTRAS = {
    "levantar_brucos": ("139_16", 190, 480, False),
    "levantar_costas": ("140_09", 150, 570, False),
}
BPF = 21 * 8 + 12


if __name__ == "__main__":
    js, bn = os.path.join(g.OUT, "clipes.json"), os.path.join(g.OUT, "clipes.bin")
    d = json.load(open(js))
    raw = open(bn, "rb").read()
    old = {k: v for k, v in d["clipes"].items() if k not in EXTRAS}
    # os extras ficam no fim do arquivo
    end = max(v["inicio"] + v["quadros"] for v in old.values())
    blob = bytearray(raw[:end * BPF])
    g.CMU = EXTRAS
    g.cmu(sys.argv[1], old, blob)
    # gerar_clipes conta que o primeiro quadro está de pé; estes começam deitados e só o fim está de pé
    for k in EXTRAS:
        v = old[k]
        at = [(v["inicio"] + i) * BPF + 172 for i in range(v["quadros"])]
        top = sum(struct.unpack_from("<f", blob, a)[0] for a in at[-6:]) / 6.0
        for a in at:
            struct.pack_into("<f", blob, a, struct.unpack_from("<f", blob, a)[0] - top + 0.985)
    open(bn, "wb").write(bytes(blob))
    d["clipes"] = old
    json.dump(d, open(js, "w"), indent=1)
    print(len(old), "clipes,", len(blob) // 1024, "KB")
