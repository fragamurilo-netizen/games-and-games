#!/usr/bin/env python3
"""Grava as falas dos moradores com voz sintetizada (Kokoro-82M, Apache 2.0, roda local).

Junta as falas dos JSON do jogo, grava cada uma em cada voz de data/life/vozes.json e guarda
tudo em assets/vozes/<voz>.voz. Só grava o que é novo ou mudou de voz; fala que saiu dos JSON
sai do arquivo.

  python3 -m venv /tmp/vozes && /tmp/vozes/bin/pip install kokoro-onnx soundfile numpy scipy
  # kokoro-v1.0.onnx e voices-v1.0.bin: github.com/thewh1teagle/kokoro-onnx, release model-files-v1.0
  /tmp/vozes/bin/python tools/content/vozes.py --modelo PASTA            # grava o que falta
  python3 tools/content/vozes.py --conferir                             # só diz o que falta

Formato .voz: "CVV1", u32 tamanho do índice, índice JSON {"voz": ..., "falas": {texto: [posição,
tamanho, ms]}} e, em cada posição (contada depois do índice), u16 n, n bytes de abertura da boca
(25 por segundo, 0 a 255) e o som em Ogg Vorbis mono de 24 kHz.
"""
import argparse, io, json, os, re, struct, sys
from multiprocessing import Pool
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/vozes"
ENV_HZ = 25
MAGIC = b"CVV1"
# Quem não é criança não fala isto, e criança só fala o que está em KID (o resto é de adulto).
KID_ONLY = {"casa/jantar_crianca", "casa/tv_crianca", "casa/deitar_crianca", "casa/chegar_crianca",
            "vida/crianca_medo", "rodas/brincar"}
KID = KID_ONLY | {"casa/estudar", "casa/cafe", "casa/deitar", "casa/acordar", "familia/*",
                  "rodas/praia", "rodas/praca", "rodas/turma", "simlish/*", "vida/medo", "vida/curioso",
                  "vida/chuva", "vida/evita_jogador", "vida/gosta_jogador", "vida/cumprimento",
                  "vida/cumprimento_tarde", "vida/cumprimento_noite", "vida/papo", "vida/papo_resposta",
                  "vida/fofoca_resposta", "vida/despedida", "lines/cumprimento", "lines/cumprimento_noite",
                  "lines/fome", "lines/escola", "lines/panico", "lines/agredido", "lines/esbarrao",
                  "lines/esbarrao_desculpa", "lines/esbarrao_tudo_bem", "lines/empurrado_carro",
                  "lines/resgatado", "lines/fuga_onda", "lines/susto_travessia", "lines/agradecer_travessia"}


# Vogal sozinha o sintetizador soletra ("ó circunflexo"), e número longo ele emenda.
SPOKEN = [(r"\bô\b", "oh"), (r"\bÔ\b", "Oh"), (r"\bê\b", "êh"), (r"\bÊ\b", "Êh"), (r", é\?", ", éh?"),
          (r"\b42\b", "quarenta e dois"), (r"\b102\b", "cento e dois")]


def spoken(text):
    for a, b in SPOKEN:
        text = re.sub(a, b, text)
    return text


def load(rel):
    return json.loads((ROOT / "data" / rel).read_text(encoding="utf-8"))


def collect():
    """texto -> grupos onde aparece. O texto é a chave: tem de ser igual ao que o jogo manda falar."""
    out = {}

    def add(group, texts):
        for t in [texts] if isinstance(texts, str) else texts:
            if t and "{" not in t:          # com lugar ou nome no meio o jogo usa o simlish
                out.setdefault(t, set()).add(group)

    for k, v in load("lines.json").items():
        if isinstance(v, list) and not k.startswith("lembranca"):
            add("lines/" + k, v)
    vida = load("life/vida.json")
    for k, v in vida["falas"].items():
        add("vida/" + k, v)
    for k, items in vida["rodas"]["assuntos"].items():
        for it in items:
            add("rodas/" + k, it["falas"])
    for name in ("casa", "consequencias", "familia"):
        for k, v in load(f"life/{name}.json")["falas"].items():
            add(f"{name}/{k}", v)
    for v in load("life/cuidados.json")["reacoes"].values():
        add("cuidados", v)
    role = load("life/role.json")
    for a in role["atividades"].values():
        add("role", [a["fala"], a["sucesso"]])
    add("role", list(role["avisos"].values()))
    for f in sorted((ROOT / "data/life/carreiras").glob("*.json")):
        def walk(o):
            if isinstance(o, dict):
                for k, v in o.items():
                    if k == "resposta" and isinstance(v, str):
                        add("carreiras", v)
                    walk(v)
            elif isinstance(o, list):
                for v in o:
                    walk(v)
        walk(json.loads(f.read_text(encoding="utf-8")))
    rua = load("events/rua.json")["comercio"]
    for b in rua["bancas"]:
        add("rua", b["pregao"])
    add("rua", rua["pedido"])
    add("rua", rua["agradecimento"])
    add("rua", load("life/rotina.json")["ambulante"].get("pregao", []))
    for k, v in load("life/vozes.json")["simlish"].items():
        add("simlish/" + k, v)
    return out


def wanted(bank, lines):
    kid = bank["quem"] == "crianca"

    def ok(g):
        if kid:
            return g in KID or g.split("/")[0] + "/*" in KID
        return g not in KID_ONLY
    return sorted(t for t, gs in lines.items() if any(ok(g) for g in gs))


def recipe(bank):
    return {k: bank[k] for k in ("mistura", "ritmo", "tom") if k in bank}


def read_pack(path):
    if not path.exists():
        return None, {}
    raw = path.read_bytes()
    if raw[:4] != MAGIC:
        return None, {}
    n = struct.unpack("<I", raw[4:8])[0]
    head = json.loads(raw[8:8 + n])
    base = 8 + n
    return head["voz"], {t: (raw[base + o:base + o + s], ms) for t, (o, s, ms) in head["falas"].items()}


def write_pack(path, voice, clips):
    index, blob = {}, bytearray()
    for t in sorted(clips):
        data, ms = clips[t]
        index[t] = [len(blob), len(data), ms]
        blob += data
    head = json.dumps({"voz": voice, "falas": index}, ensure_ascii=False, separators=(",", ":")).encode()
    tmp = path.with_suffix(".parte")
    tmp.write_bytes(MAGIC + struct.pack("<I", len(head)) + head + blob)
    tmp.replace(path)


def _init(model_dir):
    global K
    import onnxruntime as ort
    from kokoro_onnx import Kokoro
    so = ort.SessionOptions()
    so.intra_op_num_threads = 1
    K = Kokoro.from_session(ort.InferenceSession(os.path.join(model_dir, "kokoro-v1.0.onnx"), so),
                            os.path.join(model_dir, "voices-v1.0.bin"))


def _speak(job):
    import numpy as np
    import soundfile as sf
    from scipy.signal import resample_poly
    bank, text = job
    style = sum(K.voices[n] * w for n, w in bank["mistura"].items())
    tone = float(bank.get("tom", 1.0))
    # criança: fala mais devagar e depois sobe o tom, para o timbre encolher sem acelerar
    speed = float(bank.get("ritmo", 1.0)) * (1.06 if text.endswith("!") else 1.0) / tone
    a, sr = K.create(spoken(text), voice=style, speed=max(speed, 0.5), lang="pt-br")
    a = np.asarray(a, dtype=np.float32).ravel()
    if tone != 1.0:
        a = resample_poly(a, 100, round(100 * tone)).astype(np.float32)
    # corta o silêncio das pontas e nivela o volume entre as vozes
    loud = np.flatnonzero(np.abs(a) > 0.012)
    if not len(loud):
        raise SystemExit(f"saiu mudo: {bank['id']} {text!r}")
    a = a[max(loud[0] - sr // 50, 0):loud[-1] + sr // 16]
    fade = sr // 200
    a[:fade] *= np.linspace(0, 1, fade)
    a[-fade * 4:] *= np.linspace(1, 0, fade * 4)
    voiced = a[np.abs(a) > 0.02]
    a *= 0.13 / max(float(np.sqrt((voiced ** 2).mean())), 1e-4)
    a = np.tanh(a * 1.05) * 0.95
    hop = sr // ENV_HZ
    env = np.array([np.sqrt((a[i:i + hop] ** 2).mean()) for i in range(0, len(a), hop)])
    env = np.clip(env / max(np.percentile(env, 92), 1e-4), 0, 1)
    buf = io.BytesIO()
    sf.write(buf, a, sr, format="OGG", subtype="VORBIS", compression_level=0.8)
    data = struct.pack("<H", len(env)) + (env * 255).astype(np.uint8).tobytes() + buf.getvalue()
    return bank["id"], text, data, round(len(a) * 1000 / sr)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--modelo", help="pasta com kokoro-v1.0.onnx e voices-v1.0.bin")
    ap.add_argument("--conferir", action="store_true")
    ap.add_argument("--refazer", metavar="REGEX", help="grava de novo as falas que combinam")
    ap.add_argument("--processos", type=int, default=os.cpu_count() or 1)
    a = ap.parse_args()
    lines = collect()
    banks = load("life/vozes.json")["bancos"]
    packs, jobs = {}, []
    for b in banks:
        voice, old = read_pack(OUT / f"{b['id']}.voz")
        want = wanted(b, lines)
        keep = {t: old[t] for t in want if t in old and not (a.refazer and re.search(a.refazer, t))} if voice == recipe(b) else {}
        packs[b["id"]] = keep
        missing = [t for t in want if t not in keep]
        jobs += [(b, t) for t in missing]
        print(f"{b['id']}: {len(want)} falas, faltam {len(missing)}, sobram {len(old) - len(keep)}")
    if a.conferir:
        sys.exit(1 if jobs else 0)
    if jobs and not a.modelo:
        ap.error("--modelo é preciso para gravar")
    OUT.mkdir(parents=True, exist_ok=True)

    def save():
        for b in banks:
            write_pack(OUT / f"{b['id']}.voz", recipe(b), packs[b["id"]])
    if jobs:
        with Pool(a.processos, _init, (a.modelo,)) as pool:
            for i, (vid, text, data, ms) in enumerate(pool.imap_unordered(_speak, jobs, chunksize=4), 1):
                packs[vid][text] = (data, ms)
                if i % 400 == 0:
                    save()
                    print(f"{i}/{len(jobs)}", flush=True)
    save()


if __name__ == "__main__":
    main()
