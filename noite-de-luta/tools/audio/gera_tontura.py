#!/usr/bin/env python3
"""Som de dentro da cabeça de quem foi sacudido: o zunido que some em três segundos e o coração batendo alto.
Tudo sintetizado aqui (numpy), sem gravação de ninguém. Uso, na pasta noite-de-luta: python3 tools/audio/gera_tontura.py"""
import wave

import numpy as np

SR = 44100
OUT = "assets/audio/luta/"


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(f"{OUT}{name}.wav", "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(name, round(len(x) / SR, 2), "s")


def low(x, hz, rounds=2):
    """Passa-baixa por transformada, sem defasar."""
    f = np.fft.rfftfreq(len(x), 1 / SR)
    return np.fft.irfft(np.fft.rfft(x) / (1 + (f / hz) ** 2) ** rounds, len(x))


def ring():
    t = np.arange(int(SR * 3.2)) / SR
    sway = 1 + 0.0009 * np.sin(2 * np.pi * 0.7 * t)
    tone = np.sin(2 * np.pi * np.cumsum(3120 * sway) / SR) + 0.6 * np.sin(2 * np.pi * np.cumsum(3131 * sway) / SR + 1.0)
    tone += 0.16 * np.sin(2 * np.pi * 4690 * t + 0.4)
    env = (1 - np.exp(-t / 0.09)) * np.exp(-t / 0.95) * np.clip((3.2 - t) / 0.5, 0, 1)
    # A pressão do golpe no ouvido: um sopro grave e curto na frente do zunido.
    rng = np.random.default_rng(4)
    press = low(rng.standard_normal(len(t)), 190) * np.exp(-((t - 0.10) / 0.13) ** 2)
    save("zunido", 0.55 * tone * env + 0.9 * press / np.abs(press).max(), 0.5)


def heart():
    beat = 0.47
    n = int(SR * beat)
    out = np.zeros(n * 4)
    rng = np.random.default_rng(9)
    for k in range(4):
        for at, f0, f1, fade, loud in ((0.012, 74, 42, 0.050, 1.0), (0.185, 92, 55, 0.034, 0.62)):
            m = int(SR * 0.19)
            t = np.arange(m) / SR
            f = f1 + (f0 - f1) * np.exp(-t / 0.03)
            x = np.sin(2 * np.pi * np.cumsum(f) / SR) * (1 - np.exp(-t / 0.004)) * np.exp(-t / fade)
            # O alto-falante do telefone não toca 50 Hz: a saturação deixa harmônicos que ele toca.
            x = np.tanh(2.6 * x) + 0.35 * np.tanh(5 * x) ** 2 * np.exp(-t / 0.05)
            s = k * n + int(SR * at) + int(rng.integers(-90, 90))
            out[s:s + m] += loud * (0.94 + 0.12 * rng.random()) * x[: len(out) - s]
    out = low(out - out.mean(), 420, 2)
    edge = int(SR * 0.006)
    out[:edge] *= np.linspace(0, 1, edge)
    out[-edge:] *= np.linspace(1, 0, edge)
    save("coracao", out, 0.8)


ring()
heart()
