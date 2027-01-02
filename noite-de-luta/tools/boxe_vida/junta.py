"""Leva as traduções das histórias do boxe para data/i18n/en.json e es.json.

Só acrescenta o que falta e troca o que veio daqui; frase que o jogo já traduz em outro lugar fica como está.
"""
import json
import os

from confere import pairs
from gera import HERE, ROLES


def main():
    for lang in ("en", "es"):
        path = os.path.join(HERE, "..", "..", "data", "i18n", lang + ".json")
        with open(path, encoding="utf8") as f:
            table = json.load(f)
        new = {}
        for role in ROLES:
            for pt, other in pairs(role, lang).items():
                if pt not in table:
                    new[pt] = other
                elif table[pt] != other and len(pt) > 24:
                    table[pt] = other
        # As chaves entram no meio da tabela: o fim do arquivo é onde as outras frentes escrevem.
        keys = list(table)
        cut = max(1, int(len(keys) * 0.61))
        out = {}
        for k in keys[:cut]:
            out[k] = table[k]
        out.update(new)
        for k in keys[cut:]:
            out[k] = table[k]
        with open(path, "w", encoding="utf8") as f:
            f.write(json.dumps(out, ensure_ascii=False, indent="\t") + "\n")
        print(lang, "novas:", len(new), "total:", len(out))


if __name__ == "__main__":
    main()
