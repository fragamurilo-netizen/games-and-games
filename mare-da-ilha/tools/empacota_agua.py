#!/usr/bin/env python3
"""Refaz as partes de pacote-agua/ que saem do jogo (mar, perfis, respingo, shaders e texturas).

O pacote é uma pasta que outro projeto Godot 4.7 copia para res://agua/. As classes ganham o prefixo
Agua para não brigar com as do projeto que recebe. piscina.gd, surf.gd e os shaders próprios do pacote
são escritos à mão lá dentro e este script não toca neles.
"""
import json, re, shutil
from pathlib import Path

JOGO = Path(__file__).resolve().parent.parent
DEST = JOGO / "pacote-agua"
SCRIPTS = {"scripts/mar/mar.gd": "mar.gd", "scripts/mar/perfis.gd": "perfis.gd", "scripts/mar/texturas.gd": "texturas.gd", "scripts/mar/spray.gd": "spray.gd"}
SHADERS = ["agua.gdshader", "mar.gdshaderinc", "spray.gdshader", "spray_proc.gdshader", "fundo.gdshader"]
DADOS = ["marola.png", "espuma.png", "espuma_n.png", "ruido.png", "rolo.png", "nevoa.png", "respingo.png", "perfis.bin"]
AREIA = ["sand_03_diff_2k.jpg", "sand_03_nor_gl_2k.jpg", "sand_03_arm_2k.jpg", "damp_beach_sand_02_diff_2k.jpg", "damp_beach_sand_02_nor_gl_2k.jpg", "pisada.png"]
CLASSES = {"Mar": "AguaMar", "Perfis": "AguaPerfis", "Texturas": "AguaTexturas", "Spray": "AguaSpray"}
DO_PICO = ["id", "nome", "lugar", "lado", "altura", "periodo", "vento", "z_pico", "corrida", "corrida_tras", "alcance", "alcance_tras", "arredonda", "tipo", "tubos", "secoes", "variacao", "tubo_dura", "declive", "gama", "plato", "coral", "areia_declive", "areia_topo", "areia_tinta", "obliquo", "recorte", "passo_x", "mexido", "semente", "agua"]


def troca(txt: str) -> str:
    txt = txt.replace("res://assets/shaders/", "res://agua/shaders/").replace("res://assets/ondas/", "res://agua/dados/").replace("res://assets/texturas/", "res://agua/dados/")
    return txt


def main() -> None:
    for de, para in SCRIPTS.items():
        t = troca((JOGO / de).read_text())
        for a, b in CLASSES.items():
            t = re.sub(r"(?<![\w\"'])%s(?=\b(?!\"))" % a, b, t)
        t = t.replace("var relevo: Relevo = null", "var relevo: Node3D = null     # opcional: nó com altura(x, z) do terreno")
        t = t.replace('.png" %', '.png.bin" %').replace('caminho.ends_with("jpg")', 'caminho.contains(".jpg")')
        (DEST / para).write_text(t)
    for s in SHADERS:
        (DEST / "shaders" / s).write_text(troca((JOGO / "assets/shaders" / s).read_text()))
    for pasta, nomes in (("assets/ondas", DADOS), ("assets/texturas", AREIA)):
        for n in nomes:
            # terminam em .bin para o Godot não converter: o jogo lê o arquivo cru
            shutil.copyfile(JOGO / pasta / n, DEST / "dados" / (n if n.endswith(".bin") else n + ".bin"))
    for f in sorted((JOGO / "data/picos").glob("*.json")):
        p = json.loads(f.read_text())
        q = {k: p[k] for k in DO_PICO if k in p}
        if p.get("cenario", {}).get("sem_praia"):
            q["cenario"] = {"sem_praia": True}
        (DEST / "picos" / f.name).write_text(json.dumps(q, ensure_ascii=False, indent=1) + "\n")
    print("pacote-agua atualizado")


if __name__ == "__main__":
    main()
