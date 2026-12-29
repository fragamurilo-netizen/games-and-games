"""Audita o conteúdo versionável sem abrir uma janela. Rode em podium/ com Python 3."""
from collections import Counter, defaultdict
from hashlib import sha256
from pathlib import Path
import json
import re
import subprocess
import sys
import xml.etree.ElementTree as ET


def audit():
    root = Path(__file__).resolve().parent.parent
    listing = subprocess.check_output(
        ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "."],
        cwd=root,
    ).decode("utf-8")
    paths = set(listing.split("\0")) - {""}
    types = Counter()
    contents = defaultdict(list)
    links = defaultdict(set)
    errors = []
    size = 0
    for key in sorted(paths):
        path = root / key
        if not path.is_file():
            errors.append(f"Arquivo ausente · {key}")
            continue
        raw = path.read_bytes()
        size += len(raw)
        ext = path.suffix.lower()
        types[ext] += 1
        contents[sha256(raw).hexdigest()].append(key)
        if ext in {".exe", ".pck", ".import", ".uid", ".apk"}:
            errors.append(f"Arquivo local fora do filtro · {key}")
        try:
            if ext == ".json":
                json.loads(raw.decode("utf-8-sig"))
            if ext == ".svg":
                ET.fromstring(raw)
            if ext in {".gd", ".tscn", ".godot", ".gdshader", ".gdshaderinc", ".glsl"}:
                text = raw.decode("utf-8-sig")
                for m in re.finditer(r'"res://([^"%\n]+\.[a-zA-Z0-9]+)"', text):
                    links[key].add(m[1])
                for m in re.finditer(r'^\s*#include\s+"([^"]+)"', text, re.M):
                    if not m[1].startswith("res://"):
                        links[key].add((path.parent / m[1]).resolve().relative_to(root).as_posix())
        except (UnicodeError, ValueError, ET.ParseError) as exc:
            errors.append(f"{key} · {exc}")
    for owner, refs in links.items():
        for ref in refs - paths:
            errors.append(f"{owner} aponta para {ref} ausente")

    def data(name):
        return json.loads((root / "data" / (name + ".json")).read_text(encoding="utf-8"))

    events = data("esportes")["esportes"]
    rules = data("regras")
    powers = data("potencias")
    countries = {c["cod"] for c in data("paises")["paises"]}
    attributes = data("atributos")
    keys = Counter(i for group in attributes["provas"].values() for i in group)
    seen = set()
    for event in events:
        key = event["id"]
        # a modalidade vem da lista de atributos.json ou do campo "mod" da própria prova, nunca das duas
        own = event.get("mod", "")
        known = keys[key] == 0 and own in attributes["modalidades"] if own else keys[key] == 1
        if key in seen or event["esporte"] not in rules or not known:
            errors.append(f"{key} · conferir identificador, regra e cadastro de atributos")
        seen.add(key)
        if f'scripts/sports/{event["script"]}.gd' not in paths:
            errors.append(f"{key} · falta o motor da prova")
        if event["script"] == "winter":
            order = powers.get(key, [])
            if not order or len(order) != len(set(order)) or set(order) - countries:
                errors.append(f"{key} · lista de países inválida")
    duplicates = [items for items in contents.values() if len(items) > 1]
    print(f"{len(paths)} arquivos · {size} bytes · {sum(map(len, links.values()))} referências estáticas")
    print(f"{len(events)} provas · {len(set(e['esporte'] for e in events))} esportes · "
          f"{len(set(e['script'] for e in events))} famílias de simulação")
    print("Tipos", dict(sorted(types.items())))
    for items in duplicates:
        print("Conteúdo idêntico para revisão", ", ".join(items))
    for error in errors:
        print("FALHA", error)
    print(f"Inventário · {len(errors)} falhas")
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(audit())
