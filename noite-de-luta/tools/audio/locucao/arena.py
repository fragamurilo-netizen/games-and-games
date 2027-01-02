#!/usr/bin/env python3
"""Grava o locutor da arena (falas_arena.txt, notas, rounds, cartéis e nomes) e monta os bancos do jogo. Leia o LEIAME.md.

python3 arena.py --modelos=PASTA --tmp=PASTA [--parte=0/4] [--so=falas|numeros|cartel|nomes]   grava o que falta
python3 arena.py --modelos=PASTA --tmp=PASTA --confere [--so=falas]                            transcreve e mostra o que não se entende
python3 arena.py --tmp=PASTA --junta                                                           monta os bancos
"""
import argparse, hashlib, json, subprocess, sys
from pathlib import Path

AQUI = Path(__file__).resolve().parent
JOGO = AQUI.parents[2]
SR = 24000
JANELA = 960  # 40 ms: a boca do locutor lê este desenho
BIT = 32000
# Duas vozes do Kokoro misturadas: a grave dá o peito, a outra a projeção. Nenhuma é a da cabine.
VOZ = [("am_onyx", 0.58), ("am_echo", 0.42)]
# tom, ritmo, saturação, quanto a vogal mais forte estica, cauda da arena (s)
ANIMO = [(1.02, 1.12, 1.5, 1.0, 0.5), (1.07, 1.03, 2.2, 1.12, 0.8), (1.13, 0.93, 3.2, 1.45, 1.0)]
NOME = [(1.08, 0.86, 2.4, 1.12, 0.5), (1.15, 0.80, 3.3, 1.75, 1.0)]  # o primeiro nome e o sobrenome

UNS = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
DEZ = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"]


def fala(n):
    if n < 20:
        return UNS[n]
    if n < 100:
        return DEZ[n // 10] + ("-" + UNS[n % 10] if n % 10 else "")
    return "one " + fala(n - 100) if n > 109 else ("one hundred" if n == 100 else "one oh " + UNS[n - 100])


def notas():
    """As notas que existem: três e cinco rounds no MMA; quatro, seis, oito, dez e doze no boxe."""
    return sorted({24} | {n for r in (3, 4, 5, 6, 8, 10, 12) for n in range(r * 9 - 2, r * 10 + 1)})


def falas():
    out = []
    for linha in (AQUI / "falas_arena.txt").read_text("utf8").splitlines():
        if linha.strip() and not linha.startswith("#"):
            k, e, texto = linha.split(" ", 2)
            out.append((k, texto, ANIMO[int(e)]))
    for n in (3, 4, 5, 6, 8, 10, 12):
        out.append((f"a_rounds{n}", f"Scheduled for {fala(n)} rounds!", ANIMO[1]))
        out.append((f"r_depois{n}", f"after {fala(n)} rounds,", ANIMO[0]))
    for n in range(1, 13):
        out.append((f"r_round{n}", f"in round number {fala(n)}.", ANIMO[1]))
    return out


def numeros():
    """Cada nota duas vezes: a primeira fica no ar, a segunda fecha."""
    jeito = (*ANIMO[0][:4], 0.32)
    return [x for n in notas() for x in ((f"n{n}", fala(n).capitalize() + ",", jeito), (f"f{n}", fala(n).capitalize() + ".", jeito))]


def cartel():
    out = []
    for n in range(0, 61):
        out.append((f"v{n}", ("No wins," if n == 0 else f"{fala(n)} win{'s' if n != 1 else ''},").capitalize(), ANIMO[1]))
    for n in range(0, 36):
        out.append((f"d{n}", ("no losses." if n == 0 else f"{fala(n)} loss{'es' if n != 1 else ''}.").capitalize(), ANIMO[1]))
    for n in range(1, 8):
        out.append((f"e{n}", f"and {fala(n)} draw{'s' if n != 1 else ''}.", ANIMO[1]))
    return out


def chave(s):
    sys.path.insert(0, str(AQUI))
    import unicodedata, re
    s = unicodedata.normalize("NFKD", s.casefold().replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("ı", "i").replace("ß", "ss"))
    return re.sub(r"[^a-z0-9]", "", s)


def nomes(grupo):
    """`nomes_arena_*.txt`: "p Nome" para o primeiro nome, "s Nome" para o sobrenome."""
    out = []
    arquivo = AQUI / f"nomes_arena_{grupo}.txt"
    for linha in (arquivo.read_text("utf8").splitlines() if arquivo.exists() else []):
        if linha.strip() and not linha.startswith("#"):
            t, n = linha.split(" ", 1)
            out.append((t + chave(n), n + ("," if t == "p" else "!"), NOME[0 if t == "p" else 1]))
    return out


def arq(tmp, texto, jeito):
    return Path(tmp) / "arena" / (hashlib.md5(f"{texto}|{jeito}|{VOZ}|{BIT}|4".encode()).hexdigest()[:16] + ".mp3")


def cru(tmp, texto, ritmo):
    """A voz antes do tratamento: mudar o som da arena não pede gravar de novo."""
    return Path(tmp) / "cru" / (hashlib.md5(f"{texto}|{ritmo:.4f}|{VOZ}".encode()).hexdigest()[:16] + ".npy")


def estica(y, k):
    """Segura a vogal mais forte `k` vezes: é assim que se chama um atleta. Sobreposição com busca do melhor encaixe."""
    import numpy as np
    if k <= 1.01:
        return y
    q = 480
    env = np.sqrt(np.convolve(y ** 2, np.ones(q) / q, "same"))
    n = len(y)
    # A última vogal forte pesa mais: o sobrenome cresce no fim.
    peso = env / env.max() * np.linspace(0.75, 1.0, n)
    pico = int(np.argmax(peso))
    a = b = pico
    while a > 0 and env[a] > 0.55 * env[pico]:
        a -= 120
    while b < n - 1 and env[min(n - 1, b)] > 0.55 * env[pico]:
        b += 120
    a, b = max(0, a), min(n, b)
    meio = y[a:b]
    if len(meio) < 2400:
        return y
    alvo = int(len(meio) * k)
    w, passo, busca = 1200, 600, 260
    jan = np.hanning(w)
    saida = np.zeros(alvo + w)
    soma = np.zeros(alvo + w)
    ant = None
    for t in range(0, alvo, passo):
        p = int(t / k)
        p = min(max(0, p), max(0, len(meio) - w))
        if ant is not None:
            melhor, onde = -1e9, p
            ref = meio[min(ant + passo, len(meio) - passo): min(ant + passo, len(meio) - passo) + passo]
            for d in range(-busca, busca + 1, 8):
                c = p + d
                if c < 0 or c + w > len(meio):
                    continue
                v = float(np.dot(meio[c: c + len(ref)], ref))
                if v > melhor:
                    melhor, onde = v, c
            p = onde
        trecho = meio[p: p + w]
        saida[t: t + len(trecho)] += trecho * jan[: len(trecho)]
        soma[t: t + len(trecho)] += jan[: len(trecho)]
        ant = p
    novo = saida[:alvo] / np.maximum(soma[:alvo], 0.35)
    f = 240
    r = np.linspace(0, 1, f)
    novo[:f] = novo[:f] * r + meio[:f] * (1 - r)
    novo[-f:] = novo[-f:] * (1 - r) + meio[-f:] * r
    return np.concatenate([y[:a], novo, y[b:]])


def acaba(x, jeito):
    """Tom da energia, presença, pressão de locução e o som da arena em volta."""
    import numpy as np
    from scipy.signal import butter, fftconvolve, resample, sosfilt
    tom, _ritmo, sat, vogal, cauda = jeito
    y = resample(x, max(1, int(len(x) / tom))).astype("float64")
    env = np.sqrt(np.convolve(y ** 2, np.ones(480) / 480, "same"))
    vivo = np.nonzero(env > 0.02 * env.max())[0]
    y = y[max(0, vivo[0] - 360): vivo[-1] + 720]
    y = estica(y, vogal)
    y = sosfilt(butter(2, 110, "hp", fs=SR, output="sos"), y)
    y += 0.55 * sosfilt(butter(1, [1900, 5200], "bp", fs=SR, output="sos"), y)
    env = np.sqrt(np.convolve(y ** 2, np.ones(480) / 480, "same"))
    y *= (np.maximum(env, 0.07 * env.max()) / env.max()) ** -0.42
    y = np.tanh(sat * y / np.abs(y).max()) / np.tanh(sat)
    f = 120
    y[:f] *= np.linspace(0, 1, f); y[-480:] *= np.linspace(1, 0, 480)
    seco = y.copy()
    # A arena: duas batidas do som nas arquibancadas e a cauda escura do prédio.
    n = int(cauda * SR)
    sorte = np.random.default_rng(7)
    ir = np.zeros(n + 1)
    t = np.arange(n) / SR
    ruido = sorte.standard_normal(n) * np.exp(-t * 6.9 / max(0.2, cauda * 1.15))
    ruido = sosfilt(butter(2, [220, 3600], "bp", fs=SR, output="sos"), ruido)
    ir[1:] = 0.060 * ruido / np.sqrt((ruido ** 2).mean() + 1e-9) * 0.16
    for s, g in ((0.071, 0.16), (0.118, 0.12), (0.187, 0.08)):
        if int(s * SR) < n:
            ir[int(s * SR)] += g
    ir[0] = 1.0
    z = fftconvolve(y, ir)
    z[-1200:] *= np.linspace(1, 0, 1200)
    alto = np.sqrt((seco[np.abs(seco) > 0.05] ** 2).mean())
    ganho = min(0.215 / alto, 0.95 / np.abs(z).max())
    return np.clip(z * ganho, -0.97, 0.97), seco


def boca(seco):
    """Energia por janela de 40 ms, de 0 a f: a boca abre com a voz, sem a cauda."""
    import numpy as np
    from scipy.signal import butter, sosfilt
    v = sosfilt(butter(2, [250, 3000], "bp", fs=SR, output="sos"), seco)
    e = np.array([np.sqrt((v[i: i + JANELA] ** 2).mean()) for i in range(0, len(v), JANELA)])
    e = np.clip(e / (np.percentile(e, 92) + 1e-9), 0, 1) ** 0.8
    return "".join("%x" % int(round(15 * q)) for q in e) + "0"


def _um_nucleo():
    import onnxruntime as ort
    abre = ort.InferenceSession
    def nova(*args, **kw):
        op = kw.get("sess_options") or ort.SessionOptions()
        op.intra_op_num_threads = op.inter_op_num_threads = 1
        kw["sess_options"] = op
        return abre(*args, **kw)
    ort.InferenceSession = nova


def grava(a):
    import numpy as np
    _um_nucleo()
    from kokoro_onnx import Kokoro
    todas = {"falas": falas, "numeros": numeros, "cartel": cartel, "nomes": lambda: nomes("gerados") + nomes("reais")}
    lista = [x for k in (a.so.split(",") if a.so else todas) for x in todas[k]()]
    i, n = map(int, a.parte.split("/"))
    lista = [x for x in list(dict.fromkeys(lista))[i::n] if not arq(a.tmp, x[1], x[2]).exists()]
    for pasta in ("arena", "cru"):
        (Path(a.tmp) / pasta).mkdir(parents=True, exist_ok=True)
    if not lista:
        return
    motor = Kokoro(f"{a.modelos}/kokoro.onnx", f"{a.modelos}/voices.bin")
    voz = sum(motor.get_voice_style(v) * p for v, p in VOZ)
    for feitos, (k, texto, jeito) in enumerate(lista):
        ritmo = jeito[1] / jeito[0]
        guardado = cru(a.tmp, texto, ritmo)
        if guardado.exists():
            x = np.load(guardado).astype("float32")
        else:
            x, sr = motor.create(texto, voice=voz, speed=ritmo, lang="en-us")
            assert sr == SR
            np.save(guardado, x.astype("float16"))
        y, seco = acaba(x, jeito)
        alvo = arq(a.tmp, texto, jeito)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libmp3lame", "-b:a", str(BIT),
                        "-write_xing", "0", "-id3v2_version", "0", "-f", "mp3", str(alvo)], input=y.astype("float32").tobytes(), check=True)
        alvo.with_suffix(".txt").write_text(f"{len(seco) / SR:.2f} {boca(seco)}")
        if feitos % 50 == 0:
            print(f"{feitos}/{len(lista)} {k} {len(seco) / SR:.2f}", flush=True)
    print("FIM", len(lista))


def confere(a):
    """Transcreve cada trecho já tratado. Mostra os piores: é o que precisa de outro texto ou outro ritmo."""
    import difflib
    import numpy as np
    from faster_whisper import WhisperModel
    ouvido = WhisperModel(f"{a.modelos}/../whisper", device="cpu", compute_type="int8", cpu_threads=1)
    todas = {"falas": falas, "numeros": numeros, "cartel": cartel, "nomes": lambda: nomes("gerados") + nomes("reais")}
    lista = [x for k in (a.so.split(",") if a.so else ["falas"]) for x in todas[k]()]
    i, n = map(int, a.parte.split("/"))
    for k, texto, jeito in lista[i::n]:
        f = arq(a.tmp, texto, jeito)
        if not f.exists():
            continue
        som = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", str(f), "-ac", "1", "-ar", "16000", "-f", "f32le", "-"], capture_output=True).stdout
        seg, _ = ouvido.transcribe(np.pad(np.frombuffer(som, dtype="float32"), 6000), language="en", beam_size=2, initial_prompt="Ring announcer at a fight night.")
        ouviu = " ".join(s.text for s in seg).strip()
        nota = difflib.SequenceMatcher(None, chave(texto), chave(ouviu)).ratio()
        print(f"{nota:.2f}\t{k}\t{texto}\t{ouviu}", flush=True)


def junta(a):
    def banco(destino, itens):
        dados, ficha = bytearray(), {}
        for k, texto, jeito in itens:
            f = arq(a.tmp, texto, jeito)
            if k in ficha or not f.exists():
                continue
            d = f.read_bytes()
            s, curva = f.with_suffix(".txt").read_text().split()
            # A boca parte fechada em todo trecho.
            ficha[k] = [len(dados), len(d), float(s), "0" + curva[1:]]
            dados += d
        destino.parent.mkdir(parents=True, exist_ok=True)
        destino.with_suffix(".bin").write_bytes(dados)
        destino.with_suffix(".json").write_text(json.dumps(ficha, separators=(",", ":")), "utf8")
        print(destino.name, len(dados) // 1024, "KB", len(ficha), "trechos")
    banco(JOGO / "assets/audio/voz/arena/arena", falas() + numeros())
    banco(JOGO / "pc/audio/locutor", cartel() + nomes("gerados"))
    banco(JOGO / "pc/audio/reais_locutor", nomes("reais"))


p = argparse.ArgumentParser()
p.add_argument("--modelos", default="."); p.add_argument("--tmp", required=True); p.add_argument("--parte", default="0/1")
p.add_argument("--so", default=""); p.add_argument("--junta", action="store_true"); p.add_argument("--confere", action="store_true")
a = p.parse_args()
junta(a) if a.junta else confere(a) if a.confere else grava(a)
