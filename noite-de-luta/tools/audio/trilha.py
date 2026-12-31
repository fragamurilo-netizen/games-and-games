"""Mesa de mixagem da trilha do CagePulse (4.25).

Cada faixa é uma lista de pistas. Uma pista é um instrumento gravado do banco FluidR3_GM (MIT),
tocado pelo FluidSynth (tools/audio/sf.py), ou um som de síntese (808, subida, estrondo). Cada
pista tem sonoridade-alvo própria (LUFS), posição, envio para o salão e, se quiser, o "bombeio"
que abaixa a pista a cada bumbo. No fim: compressão leve da mistura, equilíbrio do espectro
pensado para alto-falante de celular, sonoridade final e laço sem emenda.
"""
import os
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.path.insert(0, os.path.join(AQUI, ".."))
import sf  # noqa: E402
from som_base import (SR, Rng, apply_curve, band_curve, hp, k_loudness, lp, n_of, reverb, room_ir)  # noqa: E402

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}
# Bateria General MIDI.
KICK, RIM, SNARE, CLAP, SNARE2 = 36, 37, 38, 39, 40
TOM_F, HAT, TOM_L, HAT_P, TOM_M, HAT_O, TOM_H = 41, 42, 45, 44, 47, 46, 50
CRASH, RIDE, CHINA, TAMB, SPLASH, COWBELL = 49, 51, 52, 54, 55, 56
CONGA_H, CONGA_L, TIMBALE_H, TIMBALE_L, SHAKER, GUIRO = 63, 64, 65, 66, 70, 73
# Equilíbrio do espectro da faixa pronta: <250 Hz, 250 a 1k, 1k a 4k, >4k (em %). Menos grave que
# a 4.24 (50/28/18/4): metade da energia ficava onde o celular não toca.
BANDS = (33, 31, 26, 10)


def nn(name):
    """'E2' -> 40 (número MIDI)."""
    n, o = (name[:2], name[2:]) if len(name) > 2 and name[1] in "#b" else (name[:1], name[1:])
    return 12 * (int(o) + 1) + NOTE[n]


QUAL = {"": (0, 4, 7), "m": (0, 3, 7), "5": (0, 7, 12), "7": (0, 4, 7, 10), "m7": (0, 3, 7, 10),
        "maj7": (0, 4, 7, 11), "sus4": (0, 5, 7), "sus2": (0, 2, 7), "dim": (0, 3, 6), "m9": (0, 3, 7, 10, 14),
        "9": (0, 4, 7, 10, 14), "6": (0, 4, 7, 9), "m6": (0, 3, 7, 9)}


def chord(sym, octave=3):
    """'Em' -> [E3, G3, B3]; 'Am7', 'D5', 'Gsus4'..."""
    root = sym[:2] if len(sym) > 1 and sym[1] in "#b" else sym[:1]
    base = 12 * (octave + 1) + NOTE[root]
    return [base + i for i in QUAL[sym[len(root):]]]


def root(sym, octave=2):
    r = sym[:2] if len(sym) > 1 and sym[1] in "#b" else sym[:1]
    return 12 * (octave + 1) + NOTE[r]


def steps(pattern, pitch, bar, vel=100, step=0.25, dur=0.2, accent=None):
    """'x...x.o.' -> notas no compasso. x forte, o fraco, - fantasma; `accent` multiplica por passo."""
    out = []
    for i, c in enumerate(pattern.replace(" ", "")):
        if c == ".":
            continue
        v = {"x": 1.0, "X": 1.15, "o": 0.72, "-": 0.45}[c] * vel
        if accent:
            v *= accent[i % len(accent)]
        out.append((bar * 4 + i * step, dur, pitch, v))
    return out


def humanize(rng, notes, time=0.012, vel=7.0, swing=0.0):
    """Tira a cara de máquina: atraso de milésimos, força variando, balanço nas semicolcheias."""
    out = []
    for t, d, p, v in notes:
        frac = (t * 4) % 2
        if swing and abs(frac - 1.0) < 0.01:
            t += swing * 0.25
        out.append((max(0.0, t + rng.u(-time, time)), d, p, max(1, min(127, v + rng.u(-vel, vel)))))
    return out


class Faixa:
    def __init__(self, bpm, bars, seed=1, intro_bars=0):
        self.bpm = float(bpm)
        self.beat = 60.0 / self.bpm
        self.bars = bars
        self.intro_bars = intro_bars
        self.rng = Rng(seed)
        self.body = bars * 4 * self.beat
        self.n = n_of(self.body + 6.0)
        self.stems = []
        self.kicks = []

    def sec(self, beats):
        return beats * self.beat

    # --- Pistas -----------------------------------------------------------------------------

    def inst(self, name, prog, notes, lufs, pan=0.0, rev=0.2, lo=None, hi=None, duck=0.0, bank=0, drive=0.0,
             width=1.0, cc=None, bends=None, human=True):
        if not notes:
            return
        if human:
            notes = humanize(self.rng, notes)
        tr = {"ch": 0, "prog": prog, "notes": notes}
        if bank:
            tr["bank"] = bank
        if cc:
            tr["cc"] = cc
        if bends:
            tr["bends"] = bends
            tr["bend_range"] = 2
        x = sf.render([tr], self.bpm, 0.4, 4.0)
        self._add(name, x, lufs, pan, rev, lo, hi, duck, drive, width)

    def drums(self, name, notes, lufs, kit=0, pan=0.0, rev=0.1, lo=None, hi=None, drive=0.0, human=True, swing=0.0):
        if not notes:
            return
        self.kicks += [t for t, _d, p, v in notes if p in (35, 36) and v > 60]
        if human:
            notes = humanize(self.rng, notes, 0.006, 6.0, swing)
        x = sf.render([{"ch": 9, "prog": kit, "notes": notes}], self.bpm, 0.4, 3.0)
        self._add(name, x, lufs, pan, rev, lo, hi, 0.0, drive, 1.0)

    def synth(self, name, events, lufs, pan=0.0, rev=0.0, lo=None, hi=None, duck=0.0, drive=0.0):
        """events: [(batida, sinal mono ou estéreo, ganho)]."""
        x = np.zeros((self.n, 2))
        for t, sig, g in events:
            i = n_of(t * self.beat)
            if sig.ndim == 1:
                sig = np.stack([sig, sig], axis=1)
            m = min(len(sig), self.n - i)
            if m > 0:
                x[i:i + m] += sig[:m] * g
        self._add(name, x, lufs, pan, rev, lo, hi, duck, drive, 1.0)

    def _add(self, name, x, lufs, pan, rev, lo, hi, duck, drive, width):
        if len(x) < self.n:
            x = np.concatenate([x, np.zeros((self.n - len(x), 2))])
        x = x[:self.n].copy()
        for ch in range(2):
            if lo:
                x[:, ch] = hp(x[:, ch], lo, 2)
            if hi:
                x[:, ch] = lp(x[:, ch], hi, 2)
        if drive > 0:
            pk = np.max(np.abs(x)) + 1e-9
            x = np.tanh(x / pk * (1.0 + drive * 6.0)) * pk
        if width != 1.0:
            mid, side = (x[:, 0] + x[:, 1]) * 0.5, (x[:, 0] - x[:, 1]) * 0.5
            x = np.stack([mid + side * width, mid - side * width], axis=1)
        if pan:
            x[:, 0] *= min(1.0, 1.0 - pan)
            x[:, 1] *= min(1.0, 1.0 + pan)
        # Sonoridade medida só onde a pista toca: uma pista que entra pouco não fica alta demais.
        env = np.abs(x).max(axis=1)
        on = env > 0.02 * env.max() if env.max() > 0 else env > 1
        if on.sum() < 2000:
            print("  pista muda:", name)
            return
        cur = k_loudness(x[on])
        x *= 10 ** ((lufs - cur) / 20)
        if os.environ.get("CAGEPULSE_PISTAS"):
            print("  %-16s toca %5.1f s, pico %.2f" % (name, on.sum() / SR, np.max(np.abs(x))))
        self.stems.append({"name": name, "x": x, "rev": rev, "duck": duck})

    # --- Mistura ----------------------------------------------------------------------------

    def _pump(self, depth):
        g = np.ones(self.n)
        for t in self.kicks:
            i = n_of(t * self.beat)
            m = min(n_of(0.32), self.n - i)
            if m > 0:
                g[i:i + m] = np.minimum(g[i:i + m], 1.0 - depth * np.exp(-np.arange(m) / (0.085 * SR)))
        return g

    def mix(self, lufs=-15.5, loop_from=0.0, bands=BANDS, rt60=1.9, loop=True, end=None):
        main = np.zeros((self.n, 2))
        send = np.zeros((self.n, 2))
        for st in self.stems:
            x = st["x"]
            if st["duck"] > 0 and self.kicks:
                x = x * self._pump(st["duck"])[:, None]
            main += x
            if st["rev"] > 0:
                send += x * st["rev"]
        ir = (room_ir(Rng(7701), rt60=rt60, pre=0.022, damp=5200.0, early=10),
              room_ir(Rng(7702), rt60=rt60, pre=0.029, damp=5200.0, early=10))
        wet = np.stack([reverb(send[:, 0], ir[0], 1.0)[:self.n], reverb(send[:, 1], ir[1], 1.0)[:self.n]], axis=1)
        for ch in range(2):
            wet[:, ch] = hp(wet[:, ch], 220.0, 2)
        out = main + wet * 0.5
        for ch in range(2):
            out[:, ch] = hp(out[:, ch], 32.0, 2)
        # Cola da mistura: o ganho segue a sonoridade com ~80 ms e segura só o terço mais alto.
        env = np.sqrt(lp(np.mean(out ** 2, axis=1), 12.0, 1).clip(1e-9))
        thr = np.percentile(env[env > env.max() * 0.05], 68)
        out *= np.where(env > thr, (thr / env) ** 0.4, 1.0)[:, None]
        body = n_of(end if end else self.body)
        x = out[:body].copy()
        tail = out[body:]
        i = n_of(loop_from)
        if loop:
            m = min(len(tail), len(x) - i)
            x[i:i + m] += tail[:m]
        else:
            f = n_of(0.25)
            x[-f:] *= np.linspace(1, 0, f)[:, None]
        if bands is not None:
            acc = band_curve(x[i:].mean(axis=1), bands, 7.0, 2)
            for ch in range(2):
                if loop:
                    x[i:, ch] = apply_curve(x[i:, ch], acc, True)
                    if i > 0:
                        x[:i, ch] = apply_curve(x[:i, ch], acc)
                else:
                    x[:, ch] = apply_curve(x[:, ch], acc)
        x *= 10 ** ((lufs - k_loudness(x)) / 20)
        # Limite suave: só os picos acima de -3 dB dobram.
        pk = np.max(np.abs(x))
        if pk > 0.7:
            over = np.abs(x) > 0.7
            x[over] = np.sign(x[over]) * (0.7 + 0.22 * np.tanh((np.abs(x[over]) - 0.7) / 0.22))
        return x


def emenda(x, loop_from):
    """Diferença entre o fim e o ponto de volta (quanto menor, menos clique na emenda)."""
    return float(np.max(np.abs(x[-1] - x[n_of(loop_from)])))
