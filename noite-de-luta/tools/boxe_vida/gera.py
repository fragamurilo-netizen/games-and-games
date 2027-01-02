"""Gera data/boxing/vida_boxeador.json e vida_empresario.json a partir de ev_*.py.

As histórias são escritas em ev_boxeador.py e ev_empresario.py (português). As traduções ficam em
en_*.txt e es_*.txt, um bloco "# id" por história e as linhas na mesma ordem. Depois de mexer:

    python3 tools/boxe_vida/gera.py            # grava os dois JSON
    python3 tools/boxe_vida/confere.py en      # confere o inglês (e es)
    python3 tools/boxe_vida/junta.py           # leva as traduções para data/i18n
"""
import json
import os

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = os.path.join(HERE, "..", "..", "data", "boxing")
ROLES = ["boxeador", "empresario"]


def load(role):
    ns = {}
    with open(os.path.join(HERE, "ev_%s.py" % role), encoding="utf8") as f:
        exec(f.read(), ns)
    return ns["E"]


def strings(events):
    for e in events:
        lines = [e["title"], e["text"]]
        for o in e["opts"]:
            lines.append(o["t"])
            if o.get("out"):
                lines.append(o["out"])
            for b in ("ok", "bad"):
                if b in o:
                    lines.append(o[b]["out"])
        yield e["id"], lines


if __name__ == "__main__":
    for role in ROLES:
        events = load(role)
        with open(os.path.join(BASE, "vida_%s.json" % role), "w", encoding="utf8") as f:
            f.write(json.dumps({"eventos": events}, ensure_ascii=False, indent="\t") + "\n")
        print(role, len(events), "histórias", sum(len(t) for _i, t in strings(events)), "textos")
