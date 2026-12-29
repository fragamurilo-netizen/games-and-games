"""Atribuições distribuídas com o executável. Não realiza requisições."""
import json
from pathlib import Path

raiz = Path(__file__).resolve().parents[2]
mundo = raiz / "data/mundo"
saida = raiz / "build/windows"
nomes = {str(r[0]): r[1] for r in json.loads((mundo / "gente.json").read_text(encoding="utf-8"))}
fotos = json.loads((mundo / "fotos.json").read_text(encoding="utf-8"))
with (saida / "FOTOS.txt").open("w", encoding="utf-8-sig", newline="\r\n") as arq:
    print("CLAQUETE  |  Retratos de arquivo", file=arq)
    print("Fotos do Wikimedia Commons com enquadramento e fundo recortados. Cada recorte mantém a licença indicada.", file=arq)
    for q, f in fotos.items():
        print("", nomes.get(q, "Q" + q), f[3], f[4], f[5], f[6], sep="\n", file=arq)
