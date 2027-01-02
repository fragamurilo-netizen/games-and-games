#!/usr/bin/env python3
"""O coro "Uh, vai morrer!" das lutas em cidade brasileira (4.63): `torcida_morrer_*`.

Não existe gravação livre dele, então o coro é montado com gente que não existe: duas dúzias de vozes sintéticas (Piper e Kokoro, as
mesmas licenças da cabine) falam as sílabas, o vocoder WORLD põe cada uma no compasso e na altura de grito, e umas trezentas
variações (altura, corpo, atraso, lugar na arquibancada) cantam juntas sobre o rugido de torcida de verdade de gera_torcida.py.

    pip install pyworld piper-tts kokoro-onnx scipy
    python3 tools/audio/gera_coro.py --modelos=PASTA --fontes=/tmp/cagepulse_torcida
"""
import argparse, io, os, sys, wave
import numpy as np
import pyworld as pw
from scipy.signal import resample_poly
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gera_torcida as T

SR = 44100
WS = 24000
# Onde cada sílaba começa e acaba dentro do compasso, em segundos.
CICLO = 1.96
UH = (0.0, 0.50)
VAI = (0.70, 1.80)
# A torcida canta "vai morrê", sem o R do fim. Escrito com R, a voz sintética fecha a vogal e o coro vira "morrir".
TEXTOS = ["Uuuh!", "Vai morrê!"]
KOKORO = ["pm_alex", "pm_santa", "pf_dora", "em_alex", "em_santa", "am_michael", "am_fenrir", "am_puck", "am_eric", "am_liam", "am_adam", "am_echo", "bm_lewis", "bm_daniel"]
# O "ê" de cada voz, em Hz: primeiro formante baixo demais soa "i"; segundo fora daqui já é outra vogal.
E_F1 = (375, 560)
E_F2 = (1550, 2150)
# Estas falam português de nascença: entram sempre.
NATIVAS = ["pm_alex", "pm_santa", "pf_dora"]
# Quanto o primeiro formante sobe no grito, e o ganho em dB da vogal em 0, 300, 460, 700, 1000, 1700, 2300, 3000 e 12000 Hz.
ABRE = 0.12
BOCA = [-5, -4, 2, 2.5, 0.5, 2.5, 2, -2, -2]


def falas(modelos):
    """(voz, "uh", "vai morrer") de cada pessoa."""
    from piper import PiperVoice
    from kokoro_onnx import Kokoro
    out = []
    for nome in ["pt_BR-cadu-medium"]:
        v = PiperVoice.load(f"{modelos}/{nome}.onnx")
        par = []
        for t in TEXTOS:
            b = io.BytesIO()
            with wave.open(b, "wb") as w:
                v.synthesize_wav(t, w)
            b.seek(0)
            with wave.open(b) as w:
                x = np.frombuffer(w.readframes(w.getnframes()), np.int16) / 32768.0
                par.append(resample_poly(x, WS // 150, w.getframerate() // 150))
        out.append((nome, *par))
    k = Kokoro(f"{modelos}/kokoro.onnx", f"{modelos}/voices.bin")
    for nome in KOKORO:
        try:
            out.append((nome, *[np.asarray(k.create(t, voice=nome, speed=0.9, lang="pt-br")[0], np.float64) for t in TEXTOS]))
        except Exception as e:
            print(nome, "fora:", e)
    boas = []
    for nome, uh, vai in out:
        f1, f2 = vogal(vai, WS)
        serve = nome in NATIVAS or E_F1[0] <= f1 <= E_F1[1] and E_F2[0] <= f2 <= E_F2[1]
        print(f"{nome}: F1 {f1:.0f} F2 {f2:.0f} {'entra' if serve else 'fora'}", flush=True)
        if serve:
            boas.append((nome, uh, vai))
    return boas


def vogal(x, sr):
    """Os dois primeiros formantes do fim da fala (previsão linear)."""
    y = resample_poly(np.asarray(x, np.float64), 11025 // 75, sr // 75)
    y = np.append(y[0], y[1:] - 0.95 * y[:-1])
    w = int(0.03 * 11025)
    forca = [float(np.sum(y[i:i + w] ** 2)) for i in range(0, len(y) - w, 110)]
    out = []
    for i in [i for i, e in enumerate(forca) if e > max(forca) * 0.08][-16:]:
        q = y[i * 110:i * 110 + w] * np.hamming(w)
        c = np.correlate(q, q, "full")[len(q) - 1:len(q) + 12]
        a, e = np.array([1.0]), c[0]
        for k in range(1, 13):
            l = -np.dot(a, c[k:0:-1][:len(a)]) / e
            a = np.append(a, 0) + l * np.append(a, 0)[::-1]
            e *= 1 - l * l
        z = np.roots(a)
        z = z[np.imag(z) > 0]
        f = sorted(h for h, b in zip(np.angle(z) * 11025 / 2 / np.pi, -np.log(np.abs(z)) * 11025 / np.pi) if b < 500 and h > 200)
        if len(f) > 1:
            out.append(f[:2])
    return np.median(out, 0) if out else (0.0, 0.0)


def analisa(x):
    x = np.asarray(x, np.float64)
    x = x / (np.abs(x).max() + 1e-9) * 0.7
    f0, t = pw.harvest(x, WS, f0_floor=70, f0_ceil=420)
    sp = pw.cheaptrick(x, f0, t, WS)
    ap = pw.d4c(x, f0, t, WS)
    e = 10 * np.log10(sp.sum(1) + 1e-12)
    on = np.where(e > e.max() - 26)[0]
    return f0[on[0]:on[-1] + 1], sp[on[0]:on[-1] + 1], ap[on[0]:on[-1] + 1], e[on[0]:on[-1] + 1]


def erres(sp):
    """Onde a fala começa e onde o "rr" de "morrer" abre e fecha, pela queda da energia grave no meio dela."""
    hz = np.arange(sp.shape[1]) * WS / 2 / (sp.shape[1] - 1)
    b = 10 * np.log10(sp[:, (hz > 250) & (hz < 1100)].sum(1) + 1e-12)
    b = np.convolve(b - b.max(), np.ones(5) / 5, "same")
    m = len(b)
    c = int(m * 0.35) + int(np.argmin(b[int(m * 0.35):int(m * 0.72)]))
    abre = max(i for i in range(c) if b[i] > -11)
    fecha = min((i for i in range(c, m) if b[i] > -11), default=c + 4)
    return max(0, int(np.argmax(b > -22)) - 5), abre, fecha


def canta(voz, dur, notas, corpo, rouco, rng, segura, peso=((0, 1), (1, 1)), aberta=False):
    """Põe a fala no tempo `dur`, com a melodia `notas` [(momento 0..1, Hz)]. `segura` é quanto do tempo fica na vogal do fim."""
    f0, sp, ap, e = voz
    n = int(dur * 200)
    m = len(f0)
    # A vogal forte do fim estica; a consoante fica do tamanho que tinha.
    forte = m - 1 - int(np.argmax(e[::-1][:max(4, m // 2)]))
    t = np.linspace(0, 1, n)
    eixo = np.interp(t, [0, 1 - segura, 1], [0, forte, min(m - 1, forte + (m - 1 - forte) * 0.55)])
    if aberta:
        # Cada voz sintética faz o "rr" numa hora. Somadas assim, uma tapava o "rr" da outra e a palavra sumia: todas entram nele juntas.
        ini, rr, re = erres(sp)
        eixo = np.interp(t, [0, 0.40, 0.52, 0.60, 1], [ini, rr, re, min(m - 1, re + 9), min(m - 1, re + 9 + (m - 10 - re) * 0.42)])
    i = np.clip(eixo.round().astype(int), 0, m - 1)
    S, A, V = sp[i].copy(), ap[i].copy(), f0[i] > 0
    nb = S.shape[1]
    hz = np.arange(nb) * WS / 2 / (nb - 1)
    # Corpo maior ou menor: o timbre anda no eixo da frequência.
    for k in range(n):
        S[k] = np.interp(hz / corpo, hz, S[k])
    # Grito: a voz empurrada tem muito mais energia entre 1 e 4 kHz do que a falada.
    S *= 10 ** ((np.interp(hz, [0, 500, 1200, 2800, 4500, 12000], [-7, -2, 7, 11, 7, 0])) / 10)
    if aberta:
        # No grito a boca abre: o primeiro formante do "ê" sobe e a base perde peso. Sem isto a nota aguda cobre a vogal e soa "i".
        abre = np.interp(t, [0, 0.50, 0.60], [0, 0, 1])
        for k in np.where(abre > 0)[0]:
            eixo_f = np.interp(hz, [0, 540, 1300, 12000], [0, 540 / (1 + ABRE * abre[k]), 1300, 12000])
            S[k] = np.interp(eixo_f, hz, S[k]) * 10 ** (abre[k] * np.interp(hz, [0, 300, 460, 700, 1000, 1700, 2300, 3000, 12000], BOCA) / 10)
    A = np.clip(A + rouco * np.interp(hz, [0, 1500, 6000, 12000], [0.05, 0.35, 0.8, 1.0]), 0, 1)
    alvo = np.interp(t, [a for a, _ in notas], [h for _, h in notas])
    alvo = alvo * 2 ** ((np.cumsum(rng.standard_normal(n)) * 0.045 + 0.25 * np.sin(2 * np.pi * rng.uniform(4, 6.5) * t * dur + rng.uniform(0, 6))) / 12)
    y = pw.synthesize(np.where(V, alvo, 0.0), S, A, WS)
    g = np.minimum(1, np.arange(len(y)) / (0.018 * WS)) * np.minimum(1, (len(y) - np.arange(len(y))) / (0.13 * WS))
    y = y * g / (np.sqrt(np.mean(y ** 2)) + 1e-9)
    return y * np.interp(np.linspace(0, 1, len(y)), [a for a, _ in peso], [k for _, k in peso])


# Quantas vozes puxam o coro perto do microfone: dicção limpa, quase juntas, para a palavra passar por cima da massa.
PUXA = 26


def gente(vozes, quantos, rng):
    """Cada pessoa canta um compasso inteiro. As primeiras PUXA são as que puxam."""
    out = []
    for q in range(quantos):
        nome, uh, vai = vozes[q % len(vozes)]
        mulher = nome.split("_")[0].endswith("f") and "faber" not in nome
        puxa = q < PUXA
        base = (250 if mulher else 176 if puxa else 196) * 2 ** (rng.normal(0, 1.5 if puxa else 2.6) / 12)
        corpo = (1.04 if mulher else 1.0) * 2 ** rng.normal(0, 0.035 if puxa else 0.10)
        rouco = rng.uniform(0.05, 0.2 if puxa else 0.55)
        x = np.zeros(int((CICLO + 0.5) * WS))
        a = canta(uh, UH[1] - UH[0] + rng.uniform(-0.06, 0.08), [(0, base * 1.02), (0.25, base * 1.19), (1, base * 0.94)], corpo, rouco, rng, 0.6)
        b = canta(vai, VAI[1] - VAI[0] + rng.uniform(-0.05, 0.12), [(0, base * 0.94), (0.38, base * 0.97), (0.56, base * 1.20), (0.8, base * 1.16), (1, base * 0.88)], corpo, rouco, rng, 0.46, ((0, 0.9), (0.40, 0.85), (0.44, 1.2), (0.52, 1.2), (0.60, 1.3), (0.85, 1.2), (1, 0.9)), True)
        for y, at, g in [(a, UH[0], 1.0), (b, VAI[0], 0.95)]:
            k = int((at + 0.06) * WS)
            x[k:k + len(y)] += y[:len(x) - k] * g
        out.append(resample_poly(x, SR // 300, WS // 300))
    return out


def coro(pessoas, compassos, forca, rng):
    """`forca` é quanto da casa canta em cada compasso: começa num setor e pega a arquibancada toda."""
    n = int((compassos * CICLO + 2.2) * SR)
    seco = np.zeros((2, n))
    lugar = [(rng.uniform(-1, 1), rng.uniform(0, 1), rng.normal(0, 0.020), rng.uniform(0, 1)) for _ in pessoas]
    for k in range(min(PUXA, len(lugar))):
        lugar[k] = (rng.uniform(-0.6, 0.6), 0.0, rng.normal(0, 0.006), rng.uniform(0, forca[0]))
    for c in range(compassos):
        for k, (x, (lado, longe, atraso, vontade)) in enumerate(zip(pessoas, lugar)):
            if vontade > forca[c]:
                continue
            at = int((0.06 + c * CICLO + max(-0.05, atraso + longe * 0.05 + rng.normal(0, 0.005 if k < PUXA else 0.012))) * SR)
            g = (1.0 - 0.72 * longe ** 0.6) * 10 ** (rng.normal(0, 2.5) / 20) * (ARGS.puxa if k < PUXA else 1.0)
            m = min(len(x), n - at)
            seco[0, at:at + m] += x[:m] * g * np.cos((lado + 1) * np.pi / 4)
            seco[1, at:at + m] += x[:m] * g * np.sin((lado + 1) * np.pi / 4)
    return seco


def compasso(n, compassos, forca):
    """O rugido de verdade respira junto com o canto."""
    t = np.arange(n) / SR
    g = np.full(n, 0.30)
    for c in range(compassos):
        for a, b, k in [(UH[0], UH[1], 1.0), (VAI[0], VAI[0] + 0.42, 0.55), (VAI[0] + 0.45, VAI[1], 1.0)]:
            a, b = a + c * CICLO + 0.08, b + c * CICLO + 0.10
            g = np.maximum(g, forca[c] * k * np.clip((t - a) / 0.07, 0, 1) * np.clip((b - t) / 0.16 + 1, 0, 1) * (t > a))
    return g


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--modelos", required=True)
    ap.add_argument("--fontes", default=T.PASTA)
    ap.add_argument("--saida", default=T.SAIDA)
    ap.add_argument("--gente", type=int, default=220)
    ap.add_argument("--puxa", type=float, default=2.0, help="quanto as vozes que puxam soam mais que as outras")
    ap.add_argument("--solo", default="")
    ap.add_argument("--guarda", default="", help="arquivo .npy com as vozes prontas, para mudar só a mistura")
    T.ARGS = ARGS = ap.parse_args()
    T.PASTA = ARGS.fontes
    rng = np.random.default_rng(463)
    # Do "uuuh" só serve o começo: no fim a voz sintética abre para "uá".
    vozes = [] if ARGS.guarda and os.path.exists(ARGS.guarda) else [(nome, tuple(c[:max(8, int(len(c) * 0.55))] for c in analisa(u)), analisa(v)) for nome, u, v in falas(ARGS.modelos)]
    print(len(vozes), "vozes", flush=True)
    if ARGS.guarda and os.path.exists(ARGS.guarda):
        todos = list(np.load(ARGS.guarda))
    else:
        todos = gente(vozes, ARGS.gente, rng)
        if ARGS.guarda:
            np.save(ARGS.guarda, np.stack(todos).astype(np.float32))
    if ARGS.solo:
        for k in range(len(vozes)):
            T.ARGS.saida = ARGS.solo
            T.grava(f"solo_{k}", np.stack([todos[k], todos[k]]), -20.0)
        sys.exit()
    tomadas = [(5, [0.18, 0.55, 1.0, 1.0, 0.8], 611816, 89.0), (6, [0.35, 0.8, 1.0, 1.0, 1.0, 0.7], 829455, 16.0), (4, [0.6, 1.0, 1.0, 0.75], 528799, 8.0)]
    for k, (compassos, forca, fundo, a) in enumerate(tomadas):
        massa = todos[PUXA:]
        rng.shuffle(massa)
        seco = coro(todos[:PUXA] + massa[:int(len(massa) * 0.8)], compassos, forca, rng)
        n = seco.shape[1]
        canto = T.sala(T.cor(seco, T.GRITO, 0.35), 1.5, 0.20, 20 + k)
        rugido = T.nivela(T.largo(T.trecho(fundo, a, min(n / SR, 11.0)), semente=k))
        rugido = np.pad(rugido, ((0, 0), (0, max(0, n - rugido.shape[1]))), mode="reflect")[:, :n]
        casa = T.nivela(T.largo(T.trecho(438404, 6 + 14 * k, n / SR), semente=k + 5))
        x = canto / T.rms(canto) + rugido / T.rms(rugido) * compasso(n, compassos, forca) * T.db(-11.0) + casa / T.rms(casa) * T.db(-17.0)
        T.grava(f"torcida_morrer_{k + 1}", T.rampa(x, 0.05, 2.0), -17.0, 5)
