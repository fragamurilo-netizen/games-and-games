"""Gera o catálogo de download e o pacote offline de dados em uma revisão publicada."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import zipfile

root = Path(__file__).resolve().parents[1]
parser = argparse.ArgumentParser()
parser.add_argument("revision")
parser.add_argument("output", type=Path)
args = parser.parse_args()
rev = subprocess.check_output(["git", "rev-parse", "--verify", args.revision + "^{commit}"], cwd=root, text=True).strip()
files = ("mundo_real elenco_regional academias_reais historia_real arquivo_mma catalogo_verificado "
         "perfis_ufc perfis_ligas competicoes_reais ufc_ativos ufc_rankings ufc_sample "
         "lutas_ufc lutas_ligas carreiras atletas_refino recordes_ufc repertorio_real promessas scout indumentaria_ufc").split()
manifest = {"version": 1, "revision": rev, "files": {}}
with zipfile.ZipFile(args.output, 'w') as z:
    for key in files:
        name = key + ".json"
        data = (root / "data/world" / name).read_bytes()
        blob = subprocess.check_output(["git", "show", f"{rev}:noite-de-luta/data/world/{name}"], cwd=root)
        if data != blob or not isinstance(json.loads(data), dict):
            raise ValueError(f"{name} difere da revisão escolhida")
        manifest["files"][name] = {"size": len(data), "sha256": hashlib.sha256(data).hexdigest()}
        entry = zipfile.ZipInfo(name)
        entry.create_system = 3
        z.writestr(entry, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
manifest["package"] = hashlib.sha256(args.output.read_bytes()).hexdigest()
(root / 'data/mods/mundo_real.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(len(files), "itens", args.output.stat().st_size, "bytes")
