#!/usr/bin/env python3
"""Respiração de quem está cansado e pé que arrasta na lona (4.63). Só numpy.

    python3 tools/audio/gera_respiro.py

Ar: ruído de turbulência passando pela boca aberta. Puxar o ar é mais agudo, cresce e corta de repente; soltar é mais
grave, sai com força e vai sumindo. Arrasto: pano grosso raspando na sola, em grãos curtos que aceleram com o pé."""
import os
import wave

import numpy as np

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "assets/audio/luta")


def shape(x, curve):
    """Filtra pela curva de ganho `curve(frequência)` no domínio da frequência."""
    f = np.fft.rfftfreq(len(x), 1.0 / RATE)
    return np.fft.irfft(np.fft.rfft(x) * curve(f), len(x))


def peaks(f, spots):
    g = np.zeros_like(f)
    for centre, width, gain in spots:
        g += gain / (1.0 + ((f - centre) / (width * 0.5)) ** 2)
    return g


def breath(rng, out, woman):
    k = 1.16 if woman else 1.0
    k *= rng.uniform(0.94, 1.06)
    long_ = rng.uniform(0.44, 0.58) if out else rng.uniform(0.36, 0.48)
    n = int(long_ * RATE)
    t = np.arange(n) / n
    noise = rng.standard_normal(n + RATE // 4)
    if out:
        tract = lambda f: (peaks(f, [(430 * k, 260, 1.0), (1180 * k, 420, 0.72), (2450 * k, 700, 0.34), (3600 * k, 1100, 0.15)])) \
            * (f / (f + 190.0)) ** 2 / (1 + (f / 6200.0) ** 4)
        env = np.minimum(1.0, (t / 0.07) ** 1.4) * np.exp(-3.3 * np.maximum(0, t - 0.07)) * (1 - t ** 6)
    else:
        tract = lambda f: (peaks(f, [(640 * k, 380, 0.42), (1750 * k, 640, 0.95), (3100 * k, 1000, 0.72), (4700 * k, 1800, 0.34)])) \
            * (f / (f + 420.0)) ** 2 / (1 + (f / 8200.0) ** 4)
        env = np.minimum(1.0, t / 0.55) ** 1.7 * (1 - np.clip((t - 0.80) / 0.20, 0, 1) ** 1.6)
    x = shape(noise, tract)[:n]
    # A garganta não deixa o ar passar liso: um tremor irregular de 18 a 45 vezes por segundo.
    rough = shape(rng.standard_normal(n + RATE // 4), lambda f: ((f > 14) & (f < 46)).astype(float))[:n]
    rough /= np.abs(rough).max() + 1e-9
    x *= env * (1.0 + 0.34 * rough)
    return x


def scrape(rng):
    n = int(rng.uniform(0.16, 0.27) * RATE)
    t = np.arange(n) / n
    noise = rng.standard_normal(n + RATE // 4)
    body = shape(noise, lambda f: peaks(f, [(260, 240, 0.55), (900, 700, 0.8), (2300, 1700, 0.55), (4800, 3200, 0.22)]) * (f / (f + 120.0)) ** 2)[:n]
    grain = np.zeros(n)
    at = 0.0
    while at < n:
        i = int(at)
        m = min(n - i, int(0.006 * RATE))
        grain[i:i + m] += np.exp(-np.arange(m) / (0.0016 * RATE)) * rng.uniform(0.3, 1.0)
        at += RATE / (150 + 260 * np.sin(np.pi * min(1.0, at / n)) * rng.uniform(0.6, 1.4) + 30)
    env = np.sin(np.pi * np.clip(t, 0, 1) ** 0.72) ** 1.3
    return body * (0.42 + 0.8 * grain) * env


def save(name, x, peak_db, loud_db):
    """Iguala pela força média e só depois limita o pico: nenhuma tomada salta mais do que as outras."""
    x = x - x.mean()
    x = x / np.sqrt((x ** 2).mean()) * 10 ** (loud_db / 20)
    top = 10 ** (peak_db / 20)
    x = np.tanh(x / top * 0.9) * top
    edge = int(0.004 * RATE)
    x[:edge] *= np.linspace(0, 1, edge)
    x[-edge:] *= np.linspace(1, 0, edge)
    with wave.open(f"{OUT}/{name}.wav", "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    p = np.abs(np.fft.rfft(x)) ** 2
    print(f"{name:18s} {len(x) / RATE:.2f} s, pico {20 * np.log10(np.abs(x).max()):.1f} dB, média {20 * np.log10(np.sqrt((x ** 2).mean())):.1f} dB, "
          f"centro {(p * f).sum() / p.sum():.0f} Hz")


if __name__ == "__main__":
    rng = np.random.default_rng(463)
    for sex in ("m", "f"):
        for k in range(1, 6):
            save(f"ar_dentro_{sex}_{k}", breath(rng, False, sex == "f"), -3.0, -21.0)
            save(f"ar_fora_{sex}_{k}", breath(rng, True, sex == "f"), -3.0, -19.5)
    for k in range(1, 7):
        save(f"arrasto_{k}", scrape(rng), -3.0, -20.0)
