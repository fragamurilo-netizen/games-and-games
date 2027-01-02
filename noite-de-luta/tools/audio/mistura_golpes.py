#!/usr/bin/env python3
"""Mais tomadas de cada pancada, para a mesma batida não voltar na luta. Cada uma junta a frente (os primeiros 14 ms) de
uma tomada do próprio jogo com o corpo de outra, em outra velocidade e com outro brilho. Nenhum som vem de fora.
Uso, na pasta noite-de-luta: python3 tools/audio/mistura_golpes.py"""
import glob
import re
import wave

import numpy as np

SR = 44100
AT = "assets/audio/luta/"
# nome: quantas tomadas gravadas existem e com quantas ele fica
TAKES = {"golpe_jab": (6, 14), "golpe_forte": (6, 14), "golpe_corpo": (5, 11), "gnp": (5, 12), "chute_perna": (6, 12),
         "chute_corpo": (5, 10), "chute_cabeca": (4, 8), "joelhada": (4, 8), "cotovelada": (4, 8), "defesa_luva": (5, 12),
         "defesa_braco": (4, 9), "defesa_canela": (4, 8), "contato_pele": (5, 10), "contato_couro": (4, 10)}


def read(path):
    with wave.open(path) as f:
        x = np.frombuffer(f.readframes(f.getnframes()), np.int16).astype(float) / 32768
        return x.reshape(-1, f.getnchannels()).mean(1)


def onset(x):
    return int(np.argmax(np.abs(x) > 0.22 * np.abs(x).max()))


def speed(x, k):
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def tilt(x, db):
    """Mais ou menos brilho acima de 1,2 kHz, sem mexer no grave."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    g = 10 ** (db / 20 * (f / 1200) ** 2 / (1 + (f / 1200) ** 2))
    return np.fft.irfft(np.fft.rfft(x) * g, len(x))


def face(x):
    """Assinatura do som: energia em 24 faixas por 6 instantes."""
    x = np.pad(x, (0, max(0, 13230 - len(x))))[:13230]
    out = []
    for k in range(6):
        s = np.abs(np.fft.rfft(x[k * 2205:(k + 1) * 2205] * np.hanning(2205))) ** 2
        edge = np.geomspace(2, len(s) - 1, 25).astype(int)
        out += [np.log10(s[a:max(b, a + 1)].mean() + 1e-7) for a, b in zip(edge, edge[1:])]
    return np.array(out)


def main():
    for name, (have, want) in TAKES.items():
        rng = np.random.default_rng(sum(map(ord, name)))
        takes = [read(f"{AT}{name}_{k}.wav") for k in range(1, have + 1)]
        faces = [face(x) for x in takes]
        near = np.mean([min(np.abs(a - b).mean() for j, b in enumerate(faces) if j != i) for i, a in enumerate(faces)])
        loud = np.mean([np.sqrt((x ** 2).mean()) for x in takes])
        peak = np.mean([np.abs(x).max() for x in takes])
        for k in range(have + 1, want + 1):
            best = None
            for _ in range(24):
                i, j = rng.choice(have, 2, replace=False)
                a, b = speed(takes[i], rng.uniform(0.95, 1.06)), speed(takes[j], rng.uniform(0.91, 1.10))
                oa, ob = onset(a), onset(b)
                front, mix = int(SR * rng.uniform(0.008, 0.016)), int(SR * 0.006)
                n = min(len(a) - oa, len(b) - ob)
                w = np.clip((np.arange(n) - front) / mix, 0, 1)
                w = 0.5 - 0.5 * np.cos(np.pi * w)
                lead = min(oa, 200)
                x = np.concatenate([a[oa - lead:oa], a[oa:oa + n] * (1 - w) + b[ob:ob + n] * w])
                x = tilt(x, rng.uniform(-2.6, 2.6))
                x *= loud / np.sqrt((x ** 2).mean())
                x *= min(1.0, min(0.97, peak * 1.12) / np.abs(x).max())
                fade = min(len(x) // 4, 900)
                x[-fade:] *= np.linspace(1, 0, fade)
                far = min(np.abs(face(x) - f).mean() for f in faces)
                if best is None or far > best[0]:
                    best = (far, x)
            far, x = best
            faces.append(face(x))
            with wave.open(f"{AT}{name}_{k}.wav", "wb") as f:
                f.setnchannels(1)
                f.setsampwidth(2)
                f.setframerate(SR)
                f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        made = [min(np.abs(faces[i] - faces[j]).mean() for j in range(len(faces)) if j != i) for i in range(have, want)]
        print(f"{name}: {have} -> {want}; distância entre tomadas: gravadas {near:.2f}, novas {np.mean(made):.2f} (menor {min(made):.2f})")


main()
