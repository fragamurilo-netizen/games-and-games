#!/usr/bin/env python3
"""Frases do locutor da arena, com a voz pm_alex do Kokoro-82M (licença Apache 2.0) e os fonemas do eSpeak. python3 locucao.py"""
import re, sys, unicodedata
from concurrent.futures import ThreadPoolExecutor
import onnxruntime
from piper_tts.phonemize_espeak import EspeakPhonemizer
from base import *
DADOS = os.path.join(OUT, "../../data"); K = FONTES + "/kokoro/"; VOZ = 43
_o = onnxruntime.SessionOptions(); _o.intra_op_num_threads = 1
MODELO = onnxruntime.InferenceSession(K + "model.onnx", _o); FON = EspeakPhonemizer()
ESTILO = np.fromfile(K + "voices.bin", "<f4").reshape(-1, 510, 256)[VOZ]
SIMBOLO = {(q[0] or " "): int(q[1]) for q in (l.rstrip("\n").rsplit(" ", 1) for l in open(K + "tokens.txt", encoding="utf8"))}
DITONGO = [("tʃ", "ʧ"), ("dʒ", "ʤ"), ("eɪ", "A"), ("aɪ", "I"), ("aʊ", "W"), ("oʊ", "O"), ("ɔɪ", "Y"), ("aʎɐ", "aljɐ")]
def fala(txt, ritmo):
    s = unicodedata.normalize("NFD", " ".join("".join(x) for x in FON.phonemize("pt-br", txt))).replace("c\u0327", "ç")
    for a, b in DITONGO: s = s.replace(a, b)
    k = [SIMBOLO[c] for c in s if c in SIMBOLO]
    return MODELO.run(None, {"tokens": np.array([[0] + k + [0]], dtype=np.int64), "style": ESTILO[len(k)][None], "speed": np.array([1 / ritmo], dtype=np.float32)})[0].reshape(-1)
DE = {"Brasil": "do", "Estados Unidos": "dos", "Japão": "do", "Países Baixos": "dos", "Canadá": "do", "Quênia": "do", "Uzbequistão": "do", "Cazaquistão": "do", "Irã": "do", "Azerbaijão": "do", "Egito": "do", "Marrocos": "do", "Paquistão": "do", "México": "do", "Chile": "do", "Equador": "do",
      "Cuba": "de", "Portugal": "de", "Israel": "de", "Uganda": "de", "Botsuana": "de", "Fiji": "de", "Taipé Chinesa": "de", "Filipinas": "das"}
TROCA = [(r"4x100 m", "quatro por cem metros"), (r"Basquete 3x3", "Basquete três contra três"), (r"\bT20\b", "tê vinte"), (r"K1 (\d+) m", r"cá um, \1 metros"), (r"\bK1\b", "cá um"), (r"\bkg\b", "quilos"), (r"(\d) m\b", r"\1 metros"), (r"(\d) km\b", r"\1 quilômetros"), (r"\bBMX\b", "bê eme xis"), (r"Rugby 7", "Râgbi de sete"), (r"Boulder", "Bôulder"), (r"Skeet", "Esquite"), (r"Keirin", "Quêirin"), (r"Street", "Istrít"), (r"Freestyle", "Fri istáil"), (r"Flag football", "Flég futbol"), (r"Mountain bike", "Mauntem baique"), (r"Cross-country", "Cróss cântri"), (r"Skiff", "Isquife"), (r"Windsurf", "Uindisârfi"), (r"Lacrosse", "Lacróss")]


def diz(txt, ritmo=1.0):
    for a, b in TROCA: txt = re.sub(a, b, txt)
    x = fala(txt, ritmo); x = x / np.abs(x).max()
    x = signal.resample_poly(x, SR, 24000); i = np.flatnonzero(np.abs(x) > .01); x = x[max(0, i[0] - 2600):i[-1] + 5000]; k = 1200; x[:k] *= np.linspace(0, 1, k); x[-k:] *= np.linspace(1, 0, k)
    x = sino(sino(filtro(x, 90), 220, 2, .8), 3000, 3, .8); return satura(x / nivel(x) * .30, 1.4) * .82


def main():
    F = {"largada_marcas": ("Às suas marcas!", 1.15), "largada_prontos": ("Prontos!", 1.1), "gol": ("Gol!", 1.7), "ouro": ("Medalha de ouro!", 1.05), "prata": ("Medalha de prata:", 1.05), "bronze": ("Medalha de bronze:", 1.05), "fase_q": ("Quartas de final.", 1.05), "fase_s": ("Semifinal.", 1.05), "fase_f": ("É a grande final!", 1.05), "fase_b": ("Disputa da medalha de bronze.", 1.05),
         "cerimonia": ("Senhoras e senhores, a cerimônia de premiação.", 1.1), "podium": ("Podium!", 1.15), "recorde": ("Novo recorde pessoal!", 1.0)}
    for p in json.load(open(DADOS + "/paises.json"))["paises"]:
        n = p["nome"].replace("Rep.", "República"); F["pais_" + p["cod"]] = (n + "!", 1.1); F["de_" + p["cod"]] = (DE.get(n, "da").capitalize() + " " + n + "!", 1.05)
    for e in json.load(open(DADOS + "/esportes.json"))["esportes"]:
        s = {"m": "masculino", "f": "feminino", "x": "misto"}[e["sexo"]]; pr = e["prova"]; tem = re.search(r"(masculin|feminin)[oa]", pr); t = e["esporte"]
        if pr.split(" ")[0] != e["esporte"].split(" ")[0]: t += ". " + pr
        else: t = pr
        F["prova_" + e["id"]] = (t + ("." if tem else ", " + s + "."), 1.08)
    # comentários de data/comentarios.json que ainda não têm gravação
    for k, v in json.load(open(DADOS + "/comentarios.json", encoding="utf8")).items():
        if isinstance(v, str) and not os.path.exists(OUT + "/voz/" + k + ".ogg"): F[k] = (v, 1.0)
    so = sys.argv[1:]; os.makedirs(OUT + "/voz", exist_ok=True)
    def um(k): grava("voz/" + k, diz(*F[k]), 2)
    with ThreadPoolExecutor(3) as ex: list(ex.map(um, [k for k in F if not so or k in so]))
    print(len(F), "frases")
if __name__ == "__main__": main()
