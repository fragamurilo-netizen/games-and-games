#!/usr/bin/env python3
"""Compara duas pastas da bancada (tools/bancada.sh): tabela de tempos e folhas antes | depois | diferença.

  python3 tools/bancada_compara.py ANTES DEPOIS --out=PASTA

Sai com código 3 se as duas medições foram feitas em máquinas, níveis ou resoluções diferentes: aí a
comparação de tempo não vale (as imagens ainda valem)."""
import argparse, json, pathlib, sys
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

ap = argparse.ArgumentParser()
ap.add_argument("antes"); ap.add_argument("depois"); ap.add_argument("--out", required=True)
a = ap.parse_args()
A, B, out = pathlib.Path(a.antes), pathlib.Path(a.depois), pathlib.Path(a.out)
out.mkdir(parents=True, exist_ok=True)
letra = ImageFont.truetype(str(next((pathlib.Path(__file__).parent.parent / "assets").rglob("Barlow-*.ttf"), "DejaVuSans.ttf")), 26) \
    if any((pathlib.Path(__file__).parent.parent / "assets").rglob("Barlow-*.ttf")) else ImageFont.load_default(24)
linhas, codigo = [], 0


def maquina(r):
    m = r["maquina"]
    return (m["sistema"], m["aparelho"], m["processador"], m["video"], r["nivel"], r["par"])


def tabela(ra, rb, medidas, titulo):
    global codigo
    m = rb["maquina"]
    linhas.append(f"\n## {titulo}\n\nVersão {ra['versao']} → {rb['versao']}, nível {rb['nivel']}. Medido em: {m['sistema']}, "
                  f"{m['processador']}, vídeo {m['video'] or 'nenhum'}" + (" (desenho por software, sem placa)" if m["video_por_software"] else "")
                  + ("." if m["celular"] else ". **Não é número de celular.**") + "\n")
    if maquina(ra) != maquina(rb):
        linhas.append("**As duas medições não são da mesma máquina ou do mesmo nível. Os tempos não são comparáveis.**\n")
        codigo = 3
    linhas.append("| Cena | " + " | ".join(n for _, n in medidas) + " |\n|---|" + "---|" * len(medidas))
    for cena, cb in rb["cenas"].items():
        ca = ra["cenas"].get(cena)
        if not ca:
            continue
        col = []
        for chave, _ in medidas:
            va, vb = ca[chave], cb[chave]
            if isinstance(va, dict):
                # A mediana resiste a um quadro que o sistema operacional atrasou.
                va, vb = va.get("p50", 0), vb.get("p50", 0)
            pct = f" ({100 * (vb - va) / va:+.0f}%)" if va else ""
            col.append(f"{va:g} → {vb:g}{pct}")
        linhas.append(f"| {cb['nome']} | " + " | ".join(col) + " |")


for pasta, titulo, medidas in [
    ("scripts", "Scripts por quadro (ms, mediana)", [("palco_ms", "Palco 2D"), ("cena_ms", "Vista 3D"), ("montagem_ms", "Montagem")]),
    (".", "Desenho por quadro", [("quadro_ms", "Quadro (ms)"), ("chamadas", "Chamadas"), ("triangulos", "Triângulos"), ("video_mb", "Vídeo (MB)")])]:
    for fb in sorted((B / pasta).glob("bancada_*.json")):
        fa = A / pasta / fb.name
        if fa.exists():
            tabela(json.loads(fa.read_text()), json.loads(fb.read_text()), medidas, titulo)

fotos = []
grupos = {}
for fb in sorted(B.glob("*.png")):
    if (A / fb.name).exists():
        grupos.setdefault(fb.name.rsplit("_", 1)[0], []).append(fb.name)
for nome, arquivos in grupos.items():
    tiras = []
    for arq in arquivos:
        ia, ib = Image.open(A / arq).convert("RGB"), Image.open(B / arq).convert("RGB")
        if ia.size != ib.size:
            ia = ia.resize(ib.size, Image.LANCZOS)
        dif = ImageChops.difference(ia, ib)
        d = np.asarray(dif).max(axis=2)
        fotos.append((arq, float(d.mean()), float((d > 8).mean() * 100)))
        calor = Image.fromarray(np.clip(d.astype(np.uint16) * 4, 0, 255).astype(np.uint8)).convert("RGB")
        w, h = ib.size
        tira = Image.new("RGB", (w * 3 + 16, h + 44), "#111")
        for k, (im, t) in enumerate([(ia, "ANTES"), (ib, "DEPOIS"), (calor, "DIFERENÇA x4")]):
            tira.paste(im, (k * (w + 8), 44))
            ImageDraw.Draw(tira).text((k * (w + 8) + 10, 6), t, fill="white", font=letra)
        tiras.append(tira)
    folha = Image.new("RGB", (tiras[0].width, sum(t.height for t in tiras)))
    y = 0
    for t in tiras:
        folha.paste(t, (0, y)); y += t.height
    folha.save(out / f"{nome}.jpg", quality=90)
if fotos:
    linhas.append("\n## Imagens\n\n| Quadro | Diferença média (0 a 255) | Pontos que mudaram |\n|---|---|---|")
    linhas += [f"| {n} | {m:.2f} | {p:.1f}% |" for n, m, p in fotos]
(out / "comparacao.md").write_text("# Antes e depois\n" + "\n".join(linhas) + "\n")
print("\n".join(linhas))
sys.exit(codigo)
