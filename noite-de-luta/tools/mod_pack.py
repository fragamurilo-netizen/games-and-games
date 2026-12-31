"""Fecha um pacote de mods e atualiza o catálogo que a aba Mods lê.

Uso: python3 tools/mod_pack.py mods/oficial        (pasta com manifesto.json e imagens)
     python3 tools/mod_pack.py PASTA --saida DIR   (grava em outro lugar, para teste)
"""

import argparse
import hashlib
import json
import re
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parents[1]
ap = argparse.ArgumentParser()
ap.add_argument("pasta", type=Path)
ap.add_argument("--saida", type=Path, default=root / "mods")
args = ap.parse_args()

m = json.loads((args.pasta / "manifesto.json").read_text("utf8"))
assert m["formato"] == "CagePulse/pacote/1" and re.fullmatch(r"[a-z0-9_-]{1,40}", m["id"]) and 1 <= m["revisao"] <= 999999
imagens = sorted({v[k] for grupo, k in (("atletas", "foto"), ("academias", "logo"), ("ligas", "logo")) for v in m.get(grupo, {}).values() if isinstance(v, dict) and k in v})
for i in imagens:
    assert (args.pasta / i).is_file() and ".." not in i, f"imagem ausente: {i}"

args.saida.mkdir(parents=True, exist_ok=True)
nome = f"{m['id']}-{m['revisao']}.cagemod"
with zipfile.ZipFile(args.saida / nome, "w") as z:
    for n in ["manifesto.json", *imagens]:
        item = zipfile.ZipInfo(n, (2026, 1, 1, 0, 0, 0))
        item.create_system = 3
        z.writestr(item, (args.pasta / n).read_bytes(), zipfile.ZIP_DEFLATED, 9)
dados = (args.saida / nome).read_bytes()

cat = args.saida / "catalogo.json"
lista = json.loads(cat.read_text("utf8"))["pacotes"] if cat.exists() else []
for velho in [p for p in lista if p["id"] == m["id"] and p["arquivo"] != nome]:
    (args.saida / velho["arquivo"]).unlink(missing_ok=True)
lista = [p for p in lista if p["id"] != m["id"]]
lista.append({"id": m["id"], "nome": m["nome"], "revisao": m["revisao"], "arquivo": nome, "tamanho": len(dados), "sha256": hashlib.sha256(dados).hexdigest(), "autor": m.get("autor", ""), "resumo": m.get("resumo", "")})
cat.write_text(json.dumps({"formato": "CagePulse/mods/1", "pacotes": lista}, ensure_ascii=False, indent=1) + "\n", "utf8")
print(nome, len(dados), "bytes,", len(m.get("atletas", {})), "atletas,", len(m.get("academias", {})), "academias,", len(m.get("ligas", {})), "ligas,", len(imagens), "imagens")
