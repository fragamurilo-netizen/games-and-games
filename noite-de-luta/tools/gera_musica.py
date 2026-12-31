"""Música do Noite de Luta (1.56.0), feita por conta: bateria, baixo 808, guitarra distorcida
(corda dedilhada Karplus-Strong + amplificador), metais graves ("braams"), tambores taiko, pads e
efeitos de transição. Pedido da dona: "Musicas e toques mais próximos de um jogo de MMA".

Faixas (assets/audio/musica/, OGG em laço; o AudioManager sabe onde cada uma volta):
  tema     140 BPM, mi menor: trap pesado com guitarra (menus). Introdução de 4 compassos, laço do
           compasso 5 ao fim.
  noite    150 BPM, ré menor: rock de arena com galope de guitarra (telas da noite de luta).
  entrada  120 BPM, ré menor: entrada no octógono, taikos e metais (apresentação da luta).
Vinhetas (assets/audio/efeitos/, substituem as antigas sem licença registrada):
  win (vitória), lose (derrota), title (abertura da gala), achievement (conquista).

DESDE A 4.25: a trilha sai de tools/audio/gera_trilha.py (instrumentos gravados). Este arquivo
segue como base dos sons de síntese (808, subida, estrondo) e só regrava as faixas com --antigo.

Uso: python3 tools/gera_musica.py [--so=tema|noite|entrada|vinhetas]. Ninguém ouviu ainda: as
contas seguem receitas conhecidas de síntese, e o script confere sonoridade, pico e emenda do laço.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from som_base import (SR, Rng, bp, burst, env_adsr, env_exp, hp, k_loudness, karplus, lowshelf, lp,  # noqa: E402
                      apply_curve, band_curve, match_bands, n_of, peak_bp, peaking_eq, polyblep_saw, report, reverb, room_ir, save_ogg,
                      sine_sweep, soft_clip, sweep_bp)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT_MUS = os.path.join(ROOT, "assets", "audio", "musica")
OUT_FX = os.path.join(ROOT, "assets", "audio", "efeitos")

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(name):
    """'E2' -> 82,4 Hz."""
    n, o = (name[:2], name[2:]) if len(name) > 2 and name[1] in "#b" else (name[:1], name[1:])
    midi = 12 * (int(o) + 1) + NOTE[n]
    return 440.0 * 2 ** ((midi - 69) / 12)


class Mix:
    """Mesa estéreo com envio para reverb."""

    def __init__(self, sec):
        self.n = n_of(sec)
        self.main = np.zeros((self.n, 2))
        self.send = np.zeros((self.n, 2))

    def add(self, sig, t, gain=1.0, pan=0.0, rev=0.0):
        i = n_of(t)
        if i >= self.n or i < 0:
            return
        m = min(len(sig), self.n - i)
        if sig.ndim == 1:
            a = (pan + 1) * np.pi / 4
            st = np.stack([sig[:m] * np.cos(a), sig[:m] * np.sin(a)], axis=1) * np.sqrt(2)
        else:
            st = sig[:m]
        self.main[i:i + m] += st * gain
        if rev > 0:
            self.send[i:i + m] += st * gain * rev

    def add_bus(self, st, gain=1.0, rev=0.0):
        m = min(len(st), self.n)
        self.main[:m] += st[:m] * gain
        if rev > 0:
            self.send[:m] += st[:m] * gain * rev


# --- Bateria -----------------------------------------------------------------------------------

class Drums:
    def __init__(self, seed, style):
        self.r = Rng(seed)
        self.style = style
        self.cache = {}

    def _var(self, key, make, k=4):
        if key not in self.cache:
            self.cache[key] = [make() for _ in range(k)]
        return self.cache[key][self.r.i(0, k - 1)]

    def kick(self):
        r = self.r
        if self.style == "trap":
            def mk():
                body = sine_sweep(0.7, r.u(150, 170), r.u(44, 48), 0.04, 0.32)
                x = soft_clip(body * 1.6, 1.8) * 0.9
                c = 0.35 * burst(r, 0.012, 2500, 9000, 0.002)
                x[:len(c)] += c
                return x
        else:
            def mk():
                body = sine_sweep(0.35, r.u(140, 160), r.u(52, 58), 0.022, 0.11)
                beater = burst(r, 0.03, 1800, 6000, 0.005) * 0.55 + peak_bp(r.n(n_of(0.03)), 3200, 2.0) * env_exp(n_of(0.03), 0.004) * 0.2
                x = soft_clip(body * 1.5, 1.5)
                x[:len(beater)] += beater
                return x
        return self._var("kick", mk)

    def snare(self):
        r = self.r

        def mk():
            d = 0.45
            n = n_of(d)
            tone = sine_sweep(d, r.u(230, 250), r.u(175, 190), 0.02, 0.07) * 0.55
            wires = bp(r.n(n), 1800, 9500, 2) * env_exp(n, r.u(0.11, 0.14)) * 0.85
            body = bp(r.n(n), 250, 1500, 2) * env_exp(n, 0.05) * 0.6
            x = tone + wires / (np.max(np.abs(wires)) + 1e-9) + body / (np.max(np.abs(body)) + 1e-9) * 0.5
            return soft_clip(x * 0.9, 1.3)
        return self._var("snare", mk)

    def clap(self):
        r = self.r

        def mk():
            d = 0.4
            n = n_of(d)
            x = np.zeros(n)
            for k, at in enumerate([0.0, 0.009, 0.019, 0.031]):
                b = bp(r.n(n_of(0.02)), 900, 6000, 2) * env_exp(n_of(0.02), 0.004)
                i = n_of(at)
                x[i:i + len(b)] += b * (0.7 if k < 3 else 1.0)
            tail = bp(r.n(n), 1000, 5000, 2) * env_exp(n, 0.09)
            i = n_of(0.031)
            x[i:] += tail[:n - i] * 0.5
            return x / (np.max(np.abs(x)) + 1e-9)
        return self._var("clap", mk)

    def hat(self, open_=False):
        r = self.r

        def mk():
            d = 0.35 if open_ else 0.08
            n = n_of(d)
            t = np.arange(n) / SR
            metal = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in [205.3, 304.4, 369.6, 522.7, 540.0, 800.0])
            x = hp(metal * 0.4 + r.n(n), 7000.0, 2) * env_exp(n, 0.16 if open_ else r.u(0.018, 0.028), 0.0008)
            return x / (np.max(np.abs(x)) + 1e-9)
        return self._var("ohat" if open_ else "hat", mk, 6)

    def crash(self):
        r = self.r

        def mk():
            d = 2.6
            n = n_of(d)
            t = np.arange(n) / SR
            metal = sum(np.sin(2 * np.pi * f * t + r.u(0, 6)) for f in np.exp(np.linspace(np.log(3000), np.log(9500), 40)) * r.u(0.97, 1.03))
            x = hp(r.n(n) * 0.8 + metal * 0.05, 4500.0, 2) * env_exp(n, 0.75, 0.002)
            return x / (np.max(np.abs(x)) + 1e-9)
        return self._var("crash", mk, 2)

    def tom(self, f0):
        r = self.r
        key = "tom%.0f" % f0

        def mk():
            body = sine_sweep(0.6, f0 * 1.5, f0, 0.03, 0.22)
            skin = bp(r.n(n_of(0.6)), 300, 2500, 2) * env_exp(n_of(0.6), 0.025) * 0.35
            return soft_clip(body * 1.3 + skin, 1.4)
        return self._var(key, mk, 3)

    def taiko(self):
        r = self.r

        def mk():
            d = 1.6
            body = sine_sweep(d, r.u(105, 115), r.u(58, 64), 0.05, 0.45)
            skin = bp(r.n(n_of(d)), 150, 1400, 2) * env_exp(n_of(d), 0.05) * 0.5
            slap = burst(r, d, 1200, 5000, 0.008) * 0.25
            return soft_clip(body * 1.5 + skin + slap, 1.5)
        return self._var("taiko", mk, 3)


# --- Instrumentos ------------------------------------------------------------------------------

def bass808(rng, f, dur, glide_from=None):
    n = n_of(dur)
    t = np.arange(n) / SR
    if glide_from is not None:
        fr = f + (glide_from - f) * np.exp(-t / 0.05)
    else:
        fr = f * (1 + 0.06 * np.exp(-t / 0.015))
    x = np.sin(2 * np.pi * np.cumsum(fr) / SR)
    x = soft_clip(x * 2.2, 2.2)
    e = env_adsr(n, 0.004, 0.25, 0.65, min(0.12, dur * 0.3))
    return lp(x * e, 1800.0, 2)


def pick_bass(rng, f, dur, mute=0.0):
    """Baixo elétrico com palheta (rock): dente de serra que fecha rápido."""
    n = n_of(dur)
    x = polyblep_saw(f, n) * 0.6 + polyblep_saw(f * 1.003, n) * 0.4
    cut = 300.0 + 1800.0 * env_exp(n, 0.06 if mute else 0.15)
    # Filtro com o corte andando: em blocos (barato e sem clique).
    y = np.zeros(n)
    edges = np.linspace(0, n, 12).astype(int)
    for a, b in zip(edges[:-1], edges[1:]):
        if b > a:
            lo = max(0, a - 512)
            y[a:b] = lp(x[lo:b], float(cut[a]), 2)[a - lo:]
    e = env_adsr(n, 0.003, 0.08, 0.7 - 0.4 * mute, min(0.03, dur * 0.2))
    return soft_clip(y * e * 1.3, 1.2)


def guitar_notes(rng, notes, dur, mute):
    """Um acorde de força (tônica, quinta, oitava) numa corda dedilhada; `mute`: abafado com a mão."""
    out = np.zeros(n_of(dur + 0.05))
    for k, f in enumerate(notes):
        decay = 0.975 if mute else 0.9975
        s_ = karplus(f * rng.u(0.998, 1.002), dur + 0.05, rng, decay, 0.6 if mute else 0.85, 3500.0 if mute else 7000.0)
        i = n_of(0.004 * k)
        out[i:] += s_[:len(out) - i] * (1.0 if k == 0 else 0.8)
    e = env_adsr(len(out), 0.001, 0.05, 1.0, 0.03)
    return out * e


def amp_cab(x, gain=12.0, mute_lp=None):
    """Amplificador de rock: realce de médios, saturação forte e caixa 4x12."""
    y = hp(x, 110.0, 2)
    y = peaking_eq(y, 900.0, 0.8, 6.0)
    y = np.tanh(y * gain) * 0.6 + np.tanh(y * gain * 0.35) * 0.4
    y = lp(y, 5200.0, 4)
    y = hp(y, 85.0, 2)
    y = peaking_eq(y, 400.0, 1.0, -4.0)
    y = peaking_eq(y, 1800.0, 1.2, 3.0)
    y = peaking_eq(y, 3200.0, 2.0, -2.5)
    return y / (np.max(np.abs(y)) + 1e-9)


def pad(rng, freqs, dur, cutoff=1400.0, attack=0.8):
    n = n_of(dur)
    x = np.zeros(n)
    for f in freqs:
        for det in (-0.006, 0.0, 0.0065):
            x += polyblep_saw(f * (1 + det), n, rng.u(0, 1))
    x = lp(x, cutoff, 2)
    e = env_adsr(n, attack, 0.5, 0.8, min(1.0, dur * 0.35))
    return x * e / (len(freqs) * 3)


def braam(rng, root, dur=2.8, chord=(1.0, 1.5, 2.0, 0.5)):
    """Metais graves com o filtro abrindo (o "BRAAAM" de trailer)."""
    n = n_of(dur)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for r_ in chord:
        for det in (-0.004, 0.0, 0.004):
            x += polyblep_saw(root * r_ * (1 + det), n, rng.u(0, 1))
    cut = 250.0 + 2600.0 * np.clip(t / 0.35, 0, 1) * np.exp(-np.maximum(0, t - 0.35) / 1.4)
    y = np.zeros(n)
    edges = np.linspace(0, n, 48).astype(int)
    for a, b in zip(edges[:-1], edges[1:]):
        if b > a:
            lo = max(0, a - 512)
            y[a:b] = lp(x[lo:b], float(cut[a]), 2)[a - lo:]
    y = np.tanh(y * 0.6)
    y += 0.5 * np.sin(2 * np.pi * root * 0.5 * t)
    e = env_adsr(n, 0.04, 0.4, 0.75, 1.2)
    return y * e


def lead(rng, f, dur, bright=1.0):
    """Linha principal: serra + quadrada com vibrato que entra devagar."""
    n = n_of(dur)
    t = np.arange(n) / SR
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.5 * t) * np.clip((t - 0.15) / 0.3, 0, 1)
    x = polyblep_saw(f * vib, n) * 0.7 + polyblep_saw(f * vib * 1.004, n, 0.5) * 0.5
    x = lp(x, 2600.0 * bright, 2)
    e = env_adsr(n, 0.01, 0.12, 0.75, min(0.15, dur * 0.3))
    return np.tanh(x * e * 1.4)


def riser(rng, dur, f0=300.0, f1=6000.0):
    x = rng.n(n_of(dur))
    y = sweep_bp(x, f0, f1, 1.6, 64)
    e = np.linspace(0, 1, len(y)) ** 2.2
    return y / (np.max(np.abs(y)) + 1e-9) * e


def boom(rng, dur=2.5):
    sub = sine_sweep(dur, 70, 28, 0.25, 0.9)
    nz = lp(rng.n(n_of(dur)), 900.0, 2) * env_exp(n_of(dur), 0.25)
    return soft_clip(sub * 1.4 + nz / (np.max(np.abs(nz)) + 1e-9) * 0.4, 1.4)


def rev_cymbal(dr, dur=1.6):
    c = dr.crash()[:n_of(dur)]
    return c[::-1] * np.linspace(0, 1, len(c)) ** 2


# --- Acabamento ----------------------------------------------------------------------------------

def master(mix, ir, target_lufs=-15.0, loop_from=None, tail_sec=2.5):
    """Reverb, compressão leve, limite e laço sem emenda (o rabo do fim volta por cima do começo
    do laço)."""
    wet = np.stack([reverb(mix.send[:, 0], ir[0], 1.0), reverb(mix.send[:, 1], ir[1], 1.0)], axis=1)
    out = np.zeros((max(len(wet), mix.n), 2))
    out[:mix.n] += mix.main
    out[:len(wet)] += wet * 0.55
    for ch in range(2):
        out[:, ch] = hp(out[:, ch], 30.0, 2)
    # Compressor de mistura: ganho que segue a sonoridade com 80 ms.
    env = np.sqrt(lp(np.mean(out ** 2, axis=1), 12.0, 1).clip(1e-9))
    thr = np.percentile(env, 70)
    gain = np.where(env > thr, (thr / env) ** 0.35, 1.0)
    out *= gain[:, None]
    return out


# Equilíbrio do espectro pensado para alto-falante de celular (grave forte, mas com médios na frente):
# fração da energia em <250 Hz, 250-1k, 1k-4k, >4k.
MUSIC_BANDS = (50, 28, 18, 4)


def finish(out, body_sec, target_lufs, loop_from=None, intro=None, bands=MUSIC_BANDS):
    """Corta no fim da música; o que sobra (cauda) entra no começo do laço. `intro`: a mistura da
    introdução, cortada no ponto do laço (o laço nunca passa por ela de novo)."""
    body = n_of(body_sec)
    x = out[:body].copy()
    tail = out[body:]
    if loop_from is not None and len(tail):
        i = n_of(loop_from)
        m = min(len(tail), len(x) - i)
        x[i:i + m] += tail[:m]
    else:
        x[-n_of(0.05):] *= np.linspace(1, 0, n_of(0.05))[:, None]
    if intro is not None and loop_from:
        i = n_of(loop_from)
        f = n_of(0.03)
        it = intro[:i].copy()
        it[i - f:i] *= np.linspace(1, 0, f)[:, None]
        x[:i] += it
    if bands is not None:
        # Uma curva só para a faixa toda; o laço é filtrado como laço (o fim emenda no começo).
        i = n_of(loop_from) if loop_from is not None else 0
        acc = band_curve(x[i:].mean(axis=1), bands, 8.0, 2)
        for ch in range(2):
            if loop_from is not None:
                x[i:, ch] = apply_curve(x[i:, ch], acc, True)
                if i > 0:
                    x[:i, ch] = apply_curve(x[:i, ch], acc)
            else:
                x[:, ch] = apply_curve(x[:, ch], acc)
    cur = k_loudness(x)
    x *= 10 ** ((target_lufs - cur) / 20)
    pk = np.max(np.abs(x))
    if pk > 0.89:
        x = np.tanh(x / pk * 1.25) / np.tanh(1.25) * 0.89
    return x


def irs(seed, rt60):
    return (room_ir(Rng(seed), rt60=rt60, pre=0.025, damp=5000.0, early=10),
            room_ir(Rng(seed + 1), rt60=rt60, pre=0.031, damp=5000.0, early=10))


# --- Tema (menus): trap pesado com guitarra, mi menor, 140 BPM ---------------------------------

def tema():
    bpm = 140.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 32
    rng = Rng(14001)
    dr = Drums(14002, "trap")
    mix = Mix(bar * bars + 4.0)
    intro = Mix(bar * bars + 4.0)
    T = lambda b, q=0.0: (b * 4 + q) * beat  # noqa: E731
    # Progressão: A (Em Em C D), B (Em G Am B).
    prog_a = ["E", "E", "C", "D"]
    prog_b = ["E", "G", "A", "B"]
    roots2 = {"E": "E2", "C": "C2", "D": "D2", "G": "G2", "A": "A2", "B": "B1"}
    fifths = {"E": "B2", "C": "G2", "D": "A2", "G": "D3", "A": "E3", "B": "F#2"}

    def chord_of(b):
        if 12 <= b < 20:
            return prog_b[(b - 12) % 4]
        return prog_a[b % 4]

    # Introdução (0-3): pad, chimbal filtrado, subida, porrada no compasso 4.
    for b in range(0, 4):
        c = chord_of(b)
        intro.add(pad(rng, [hz(roots2[c]) * 2, hz(fifths[c]) * 2, hz(roots2[c]) * 4], bar + 0.6, 900.0 + 300 * b, 0.6), T(b), 0.7, 0.0, 0.5)
        for q in range(8):
            if b >= 2:
                intro.add(lp(dr.hat(), 3000.0 + 1500 * (b - 2) + 300 * q, 2), T(b, q * 0.5), 0.25, 0.3, 0.1)
    intro.add(riser(rng, bar * 2), T(2), 0.3, 0.0, 0.4)
    intro.add(rev_cymbal(dr), T(4) - 1.6, 0.4, 0.0, 0.3)
    # Corpo (4-31).
    for b in range(4, bars):
        c = chord_of(b)
        sec = "A" if b < 12 or b >= 24 else ("B" if b < 20 else "C")
        brk = sec == "C"
        # Bateria (meio tempo): bumbo no 1 e no "e" do 2, palma no 3, chimbal em colcheias com rajadas.
        kicks = [0.0, 1.5, 2.75] if not brk else [0.0]
        if b % 2 == 1 and not brk:
            kicks = [0.0, 0.75, 1.5, 3.5]
        for q in kicks:
            mix.add(dr.kick(), T(b, q), 0.6, 0.0, 0.0)
        if not brk or b >= 22:
            mix.add(dr.clap(), T(b, 2.0), 0.6, -0.05, 0.35)
            mix.add(dr.snare(), T(b, 2.0), 0.5, 0.05, 0.3)
        for q in range(8):
            g = 0.22 if q % 2 == 0 else 0.15
            mix.add(dr.hat(), T(b, q * 0.5), g, 0.35, 0.05)
        if b % 4 == 3:
            for q in range(6):
                mix.add(dr.hat(), T(b, 3.0 + q / 6.0), 0.12 + 0.02 * q, 0.35, 0.05)
        if b % 8 == 7:
            mix.add(dr.hat(True), T(b, 3.5), 0.18, 0.4, 0.1)
        if b in (4, 12, 24):
            mix.add(dr.crash(), T(b), 0.42, -0.3, 0.3)
            mix.add(boom(rng), T(b), 0.55, 0.0, 0.2)
        # 808: tônica com deslize na troca de acorde.
        prev = chord_of(b - 1)
        f = hz(roots2[c])
        mix.add(bass808(rng, f, beat * 1.4, hz(roots2[prev]) if prev != c else None), T(b), 0.34, 0.0, 0.0)
        mix.add(bass808(rng, f, beat * 1.0), T(b, 1.5), 0.27, 0.0, 0.0)
        if not brk:
            mix.add(bass808(rng, f, beat * 1.2), T(b, 2.75), 0.26, 0.0, 0.0)
        # Pad sempre por baixo.
        mix.add(pad(rng, [hz(roots2[c]) * 2, hz(fifths[c]) * 2, hz(roots2[c]) * 4 * (1.189 if c in "EAB" else 1.26)], bar + 0.4,
                    1100.0 if not brk else 700.0, 0.3), T(b), 0.5, 0.0, 0.6)
        # Melodia nos compassos B e no A final (motivo de 2 compassos).
        if sec == "B" or (sec == "A" and b >= 24):
            motif = [("E5", 0.0, 0.75), ("G5", 0.75, 0.75), ("F#5", 1.5, 0.5), ("E5", 2.0, 1.0), ("D5", 3.0, 0.5), ("B4", 3.5, 0.5)] \
                if b % 2 == 0 else [("E5", 0.0, 1.5), ("B4", 1.5, 0.5), ("C5", 2.0, 1.0), ("B4", 3.0, 1.0)]
            if sec == "A":
                motif = [(n, q, d) for n, q, d in motif]
            for nm, q, d in motif:
                mix.add(lead(rng, hz(nm), beat * d * 0.95), T(b, q), 0.34, 0.15, 0.55)
        if b in (12, 16):
            mix.add(braam(rng, hz("E2"), bar * 1.6), T(b), 0.42, 0.0, 0.4)
    mix.add(riser(rng, bar * 2), T(22), 0.22, 0.0, 0.4)
    # Guitarras: dois takes, um de cada lado.
    for side, seed in ((-0.75, 14010), (0.75, 14011)):
        gr = Rng(seed)
        bus = np.zeros(mix.n)
        for b in range(4, bars):
            c = chord_of(b)
            sec = "A" if b < 12 or b >= 24 else ("B" if b < 20 else "C")
            if sec == "C":
                continue
            r0 = hz(roots2[c])
            notes = [r0, r0 * 1.4983, r0 * 2]
            if sec == "A":
                # Galope abafado em semicolcheias, acento aberto no 1.
                pat = [0, 0.25, 0.75, 1.0, 1.5, 1.75, 2.25, 2.5, 3.0, 3.25, 3.5]
                for q in pat:
                    mute = q not in (0,)
                    sig = guitar_notes(gr, notes if not mute else notes[:2], beat * (0.24 if mute else 0.7), mute)
                    i = n_of(T(b, q) + gr.u(0.0, 0.007))
                    m = min(len(sig), mix.n - i)
                    bus[i:i + m] += sig[:m] * (0.75 if mute else 1.0)
            else:
                for q, d in ((0.0, 1.5), (1.5, 1.0), (2.5, 1.5)):
                    sig = guitar_notes(gr, notes, beat * d, False)
                    i = n_of(T(b, q) + gr.u(0.0, 0.007))
                    m = min(len(sig), mix.n - i)
                    bus[i:i + m] += sig[:m]
        g = amp_cab(bus, 14.0)
        mix.add(g, 0.0, 0.42, side, 0.12)
    out = master(mix, irs(14020, 1.6))
    return finish(out, bar * bars, -15.5, loop_from=bar * 4, intro=master(intro, irs(14020, 1.6)))


# --- Noite (telas da noite de luta): rock de arena, ré menor, 150 BPM --------------------------

def noite():
    bpm = 150.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 28
    rng = Rng(15001)
    dr = Drums(15002, "rock")
    mix = Mix(bar * bars + 4.0)
    intro = Mix(bar * bars + 4.0)
    T = lambda b, q=0.0: (b * 4 + q) * beat  # noqa: E731
    prog = ["D", "D", "Bb", "C", "D", "D", "F", "C"]
    roots = {"D": "D2", "Bb": "A#1", "C": "C2", "F": "F2", "G": "G2", "A": "A1"}

    def chord_of(b):
        if 20 <= b < 24:
            return ["G", "Bb", "C", "A"][b - 20]
        return prog[(b - 4) % 8] if b >= 4 else "D"

    # Introdução: tambores em crescendo e a guitarra sozinha.
    for b in range(0, 4):
        for q in range(4):
            intro.add(dr.tom(110.0 if q % 2 == 0 else 82.0), T(b, q), 0.35 + 0.1 * b, -0.2 if q % 2 else 0.2, 0.3)
        if b == 3:
            for q in range(8):
                intro.add(dr.snare(), T(b, 2 + q * 0.25), 0.25 + 0.05 * q, 0.0, 0.25)
    intro.add(riser(rng, bar * 2), T(2), 0.2, 0.0, 0.3)
    for b in range(4, bars):
        c = chord_of(b)
        brk = 20 <= b < 24
        # Rock: bumbo no 1 e 3 (e na colcheia antes do 3), caixa no 2 e 4, prato de condução.
        for q in ([0.0, 1.5, 2.0] if not brk else [0.0, 2.0]):
            mix.add(dr.kick(), T(b, q), 0.6, 0.0, 0.05)
        for q in (1.0, 3.0):
            mix.add(dr.snare(), T(b, q), 0.65, 0.05, 0.3)
        for q in range(8):
            mix.add(dr.hat(q % 4 == 2 and brk), T(b, q * 0.5), 0.2 if q % 2 == 0 else 0.13, -0.35, 0.05)
        if b % 4 == 3 and not brk:
            for k, q in enumerate([3.0, 3.25, 3.5, 3.75]):
                mix.add(dr.tom([200.0, 160.0, 120.0, 90.0][k]), T(b, q), 0.45, [-0.5, -0.2, 0.2, 0.5][k], 0.25)
        if b in (4, 12, 20, 24):
            mix.add(dr.crash(), T(b), 0.4, 0.3, 0.25)
        r0 = hz(roots[c])
        for q in [x * 0.5 for x in range(8)]:
            mix.add(pick_bass(rng, r0, beat * 0.48, 0.3), T(b, q), 0.3, 0.0, 0.0)
        if brk:
            mix.add(pad(rng, [r0 * 2, r0 * 3, r0 * 4], bar + 0.5, 1200.0, 0.4), T(b), 0.35, 0.0, 0.6)
        if b in (12, 16):
            mix.add(braam(rng, hz("D2"), bar * 1.5), T(b), 0.35, 0.0, 0.4)
        if 12 <= b < 20:
            # Melodia de guitarra solo (ré menor): duas frases de 4 compassos.
            phr = [("D5", 0, 1), ("F5", 1, 0.5), ("E5", 1.5, 0.5), ("D5", 2, 1), ("A4", 3, 1)] if b % 2 == 0 \
                else [("C5", 0, 1.5), ("D5", 1.5, 0.5), ("A4", 2, 2)]
            for nm, q, d in phr:
                mix.add(lead(rng, hz(nm), beat * d * 0.95, 1.2), T(b, q), 0.3, -0.1, 0.5)
    for side, seed in ((-0.8, 15010), (0.8, 15011)):
        gr = Rng(seed)
        bus = np.zeros(mix.n)
        ibus = np.zeros(mix.n)
        for b in range(0, bars):
            c = chord_of(b)
            r0 = hz(roots[c]) * (2 if hz(roots[c]) < 70 else 1)
            notes = [r0, r0 * 1.4983, r0 * 2]
            if b < 4:
                if b >= 2:
                    for q in (0.0, 2.0):
                        sig = guitar_notes(gr, notes, beat * 2, False)
                        i = n_of(T(b, q))
                        ibus[i:i + len(sig)] += sig[:mix.n - i]
                continue
            if 20 <= b < 24:
                sig = guitar_notes(gr, notes, bar, False)
                i = n_of(T(b))
                bus[i:i + len(sig)] += sig[:mix.n - i] * 0.8
                continue
            # Galope (colcheia e duas semicolcheias), abafado, com acento aberto no começo.
            for beat_i in range(4):
                for q, d in ((0.0, 0.5), (0.5, 0.25), (0.75, 0.25)):
                    mute = not (beat_i == 0 and q == 0.0)
                    sig = guitar_notes(gr, notes[:2] if mute else notes, beat * (d * 0.95 if mute else 0.9), mute)
                    i = n_of(T(b, beat_i + q) + gr.u(0.0, 0.006))
                    m = min(len(sig), mix.n - i)
                    bus[i:i + m] += sig[:m] * (0.7 if mute else 1.0)
        mix.add(amp_cab(bus, 16.0), 0.0, 0.4, side, 0.1)
        intro.add(amp_cab(ibus, 16.0) * (np.max(np.abs(ibus)) / (np.max(np.abs(bus)) + 1e-9)), 0.0, 0.4, side, 0.1)
    out = master(mix, irs(15020, 1.5))
    return finish(out, bar * bars, -15.0, loop_from=bar * 4, intro=master(intro, irs(15020, 1.5)))


# --- Entrada (apresentação da luta): taikos e metais, ré menor, 120 BPM ------------------------

def entrada():
    bpm = 120.0
    beat = 60.0 / bpm
    bar = beat * 4
    bars = 16
    rng = Rng(16001)
    dr = Drums(16002, "rock")
    mix = Mix(bar * bars + 5.0)
    T = lambda b, q=0.0: (b * 4 + q) * beat  # noqa: E731
    chords = ["D", "D", "Bb", "A", "D", "D", "G", "A"]
    roots = {"D": "D2", "Bb": "A#1", "A": "A1", "G": "G1"}
    for b in range(bars):
        c = chords[b % 8]
        r0 = hz(roots[c])
        # Taikos: o padrão cresce a cada 4 compassos.
        pat = [0.0, 2.0] if b < 4 else ([0.0, 1.5, 2.0, 3.0] if b < 8 else [0.0, 0.75, 1.5, 2.0, 2.5, 3.0, 3.5, 3.75])
        for q in pat:
            mix.add(dr.taiko(), T(b, q), 0.55 if q in (0.0, 2.0) else 0.38, -0.3 if q % 1 else 0.3, 0.45)
        if b >= 4:
            for q in range(8):
                mix.add(dr.hat(), T(b, q * 0.5), 0.1, 0.4, 0.1)
            mix.add(dr.snare(), T(b, 3.0), 0.3 if b < 8 else 0.45, 0.0, 0.5)
        if b >= 8:
            mix.add(dr.kick(), T(b), 0.7, 0.0, 0.1)
            mix.add(dr.kick(), T(b, 2.0), 0.6, 0.0, 0.1)
        # Cordas graves em ostinato (colcheias) e pad.
        for q in range(8):
            f = r0 * 2 if q % 2 == 0 else r0 * 2 * 1.4983
            mix.add(pick_bass(rng, f, beat * 0.45, 0.6), T(b, q * 0.5), 0.22, 0.2, 0.3)
        mix.add(pad(rng, [r0 * 4, r0 * 6, r0 * 8 * (1.189 if c == "D" else 1.26)], bar + 0.8, 1600.0, 0.5), T(b), 0.35, 0.0, 0.7)
        if b % 4 == 0:
            mix.add(braam(rng, r0, bar * 1.8), T(b), 0.42, 0.0, 0.45)
            mix.add(boom(rng), T(b), 0.4 if b else 0.6, 0.0, 0.3)
            mix.add(dr.crash(), T(b), 0.3 if b else 0.0, 0.2, 0.3)
        if b >= 8:
            phr = [("D5", 0, 1.5), ("E5", 1.5, 0.5), ("F5", 2, 1), ("A5", 3, 1)] if b % 2 == 0 else [("G5", 0, 1), ("F5", 1, 1), ("E5", 2, 2)]
            for nm, q, d in phr:
                mix.add(lead(rng, hz(nm), beat * d * 0.95, 0.9), T(b, q), 0.15, -0.1, 0.6)
    mix.add(riser(rng, bar * 2), T(6), 0.2, 0.0, 0.4)
    mix.add(riser(rng, bar * 2), T(14), 0.22, 0.0, 0.4)
    out = master(mix, irs(16020, 2.2))
    return finish(out, bar * bars, -16.0, loop_from=0.0)


# --- Vinhetas ------------------------------------------------------------------------------------

def vinhetas():
    s = {}
    rng = Rng(17001)
    dr = Drums(17002, "rock")
    # Vitória: porrada, metais em ré maior subindo, prato e um rufar de taiko.
    mix = Mix(5.0)
    mix.add(boom(rng), 0.0, 0.7, 0.0, 0.3)
    mix.add(dr.crash(), 0.0, 0.45, 0.0, 0.3)
    mix.add(braam(rng, hz("D2"), 2.0, (1.0, 1.26, 1.5, 2.0)), 0.0, 0.5, 0.0, 0.4)
    mix.add(braam(rng, hz("G2"), 2.4, (1.0, 1.26, 1.5, 2.0)), 0.9, 0.42, 0.0, 0.4)
    for k, q in enumerate([0.0, 0.25, 0.5, 0.62, 0.75, 0.87]):
        mix.add(dr.taiko(), q, 0.35 + 0.05 * k, -0.3 if k % 2 else 0.3, 0.4)
    for nm, q, d in [("D5", 0.9, 0.3), ("F#5", 1.2, 0.3), ("A5", 1.5, 1.4)]:
        mix.add(lead(rng, hz(nm), d, 1.1), q, 0.22, 0.1, 0.6)
    s["win"] = finish(master(mix, irs(17010, 1.8)), 4.2, -16.0)
    # Derrota: um golpe abafado e o acorde menor que desce.
    mix = Mix(4.5)
    mix.add(dr.taiko(), 0.0, 0.6, 0.0, 0.5)
    mix.add(pad(rng, [hz("D3"), hz("F3"), hz("A3")], 3.2, 900.0, 0.05), 0.0, 0.6, 0.0, 0.6)
    mix.add(pad(rng, [hz("A#2"), hz("D3"), hz("F3")], 2.4, 700.0, 0.3), 1.2, 0.5, 0.0, 0.6)
    mix.add(bass808(rng, hz("D2"), 2.5), 0.0, 0.5, 0.0, 0.0)
    s["lose"] = finish(master(mix, irs(17011, 2.0)), 4.0, -19.0)
    # Abertura da gala: subida, porrada, metais.
    mix = Mix(6.0)
    mix.add(riser(rng, 1.6), 0.0, 0.35, 0.0, 0.4)
    mix.add(rev_cymbal(dr, 1.6), 0.0, 0.3, 0.0, 0.3)
    mix.add(boom(rng), 1.6, 0.8, 0.0, 0.3)
    mix.add(dr.taiko(), 1.6, 0.6, 0.0, 0.4)
    mix.add(braam(rng, hz("D2"), 3.0), 1.6, 0.55, 0.0, 0.45)
    mix.add(dr.crash(), 1.6, 0.4, 0.2, 0.3)
    s["title"] = finish(master(mix, irs(17012, 2.2)), 5.2, -16.0)
    # Conquista: sino de ringue (duas batidas) e um acorde de metal maior.
    from gera_sons_mma import bell_strike
    mix = Mix(3.5)
    mix.add(bell_strike(rng, 1040.0, 2.5, 0.8), 0.0, 0.35, 0.0, 0.3)
    mix.add(bell_strike(rng, 1040.0, 2.3, 0.7), 0.22, 0.3, 0.0, 0.3)
    mix.add(braam(rng, hz("A2"), 1.6, (1.0, 1.26, 1.5, 2.0)), 0.05, 0.35, 0.0, 0.4)
    mix.add(dr.kick(), 0.05, 0.5, 0.0, 0.1)
    s["achievement"] = finish(master(mix, irs(17013, 1.6)), 3.0, -17.0)
    return s


def check_loop(x, loop_from):
    """Diferença entre o fim e o ponto de volta (quanto menor, menos clique na emenda)."""
    i = n_of(loop_from)
    return float(np.max(np.abs(x[-1] - x[i])))


def main():
    only = ""
    for a in sys.argv[1:]:
        if a.startswith("--so="):
            only = a[5:]
    if "--antigo" not in sys.argv:
        sys.exit("A trilha sai de tools/audio/gera_trilha.py desde a 4.25. Para as faixas antigas: --antigo.")
    jobs = []
    if only in ("", "tema"):
        jobs.append(("tema", tema, OUT_MUS, 6.857))
    if only in ("", "noite"):
        jobs.append(("noite", noite, OUT_MUS, 6.4))
    if only in ("", "entrada"):
        jobs.append(("entrada", entrada, OUT_MUS, 0.0))
    for name, fn, out, lf in jobs:
        x = fn()
        save_ogg(os.path.join(out, name + ".ogg"), x, 4)
        print(report(name, x), " emenda %.3f" % check_loop(x, lf))
    if only in ("", "vinhetas"):
        for name, x in vinhetas().items():
            for ext in (".wav", ".ogg"):
                p = os.path.join(OUT_FX, name + ext)
                if os.path.exists(p):
                    os.remove(p)
            save_ogg(os.path.join(OUT_FX, name + ".ogg"), x, 4)
            print(report(name, x))


if __name__ == "__main__":
    main()
