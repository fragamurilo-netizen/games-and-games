"""Base de síntese dos sons e da música do Noite de Luta (1.56.0). Tudo sai de conta, sem amostra
de terceiros: ruído filtrado, senoides com queda, modos ressonantes (sino, madeira, osso, grade),
corda dedilhada (Karplus-Strong) e vozes com formantes (torcida). Usado por gera_sons_mma.py e
gera_musica.py. Precisa de numpy e scipy; o OGG sai pelo ffmpeg (libvorbis).
"""
import os
import subprocess
import tempfile
import wave

import numpy as np
from scipy import signal

SR = 44100


def n_of(sec):
    return int(round(sec * SR))


def t_of(sec):
    return np.arange(n_of(sec)) / SR


class Rng:
    """Gerador com semente: cada som sai igual toda vez que o script roda."""

    def __init__(self, seed):
        self.g = np.random.default_rng(seed)

    def u(self, a, b):
        return float(self.g.uniform(a, b))

    def n(self, size):
        return self.g.standard_normal(size)

    def i(self, a, b):
        return int(self.g.integers(a, b + 1))

    def pick(self, seq):
        return seq[int(self.g.integers(0, len(seq)))]


# --- Filtros -----------------------------------------------------------------------------------

def _sos(kind, f, order=2):
    ny = SR / 2
    if kind == "bp":
        lo, hi = max(10.0, f[0]), min(ny * 0.98, f[1])
        return signal.butter(order, [lo / ny, hi / ny], btype="band", output="sos")
    f = min(ny * 0.98, max(10.0, f))
    return signal.butter(order, f / ny, btype="low" if kind == "lp" else "high", output="sos")


def lp(x, f, order=2):
    return signal.sosfilt(_sos("lp", f, order), x)


def hp(x, f, order=2):
    return signal.sosfilt(_sos("hp", f, order), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(_sos("bp", (lo, hi), order), x)


def peak_bp(x, fc, q):
    """Passa-faixa ressonante (biquad RBJ, ganho 0 dB no centro)."""
    w0 = 2 * np.pi * min(fc, SR * 0.45) / SR
    alpha = np.sin(w0) / (2 * q)
    b = np.array([alpha, 0.0, -alpha])
    a = np.array([1 + alpha, -2 * np.cos(w0), 1 - alpha])
    return signal.lfilter(b / a[0], a / a[0], x)


def peaking_eq(x, fc, q, gain_db):
    a_ = 10 ** (gain_db / 40)
    w0 = 2 * np.pi * fc / SR
    alpha = np.sin(w0) / (2 * q)
    b = np.array([1 + alpha * a_, -2 * np.cos(w0), 1 - alpha * a_])
    a = np.array([1 + alpha / a_, -2 * np.cos(w0), 1 - alpha / a_])
    return signal.lfilter(b / a[0], a / a[0], x)


def lowshelf(x, fc, gain_db):
    a_ = 10 ** (gain_db / 40)
    w0 = 2 * np.pi * fc / SR
    alpha = np.sin(w0) / 2 * np.sqrt(2)
    cw = np.cos(w0)
    b = np.array([a_ * ((a_ + 1) - (a_ - 1) * cw + 2 * np.sqrt(a_) * alpha), 2 * a_ * ((a_ - 1) - (a_ + 1) * cw),
                  a_ * ((a_ + 1) - (a_ - 1) * cw - 2 * np.sqrt(a_) * alpha)])
    a = np.array([(a_ + 1) + (a_ - 1) * cw + 2 * np.sqrt(a_) * alpha, -2 * ((a_ - 1) + (a_ + 1) * cw),
                  (a_ + 1) + (a_ - 1) * cw - 2 * np.sqrt(a_) * alpha])
    return signal.lfilter(b / a[0], a / a[0], x)


def sweep_bp(x, f0, f1, q=2.0, steps=48):
    """Passa-faixa com o centro andando de f0 a f1 (exponencial), em blocos com cruzamento."""
    n = len(x)
    out = np.zeros(n)
    edges = np.linspace(0, n, steps + 1).astype(int)
    for k in range(steps):
        a, b = edges[k], edges[k + 1]
        if b <= a:
            continue
        f = f0 * (f1 / f0) ** ((k + 0.5) / steps)
        lo = max(0, a - 256)
        seg = peak_bp(x[lo:b], f, q)
        out[a:b] = seg[a - lo:]
    return out


# --- Envelopes e osciladores ---------------------------------------------------------------------

def env_exp(n, tau, attack=0.0):
    t = np.arange(n) / SR
    e = np.exp(-t / max(tau, 1e-4))
    if attack > 0:
        a = n_of(attack)
        if a > 0:
            e[:a] *= np.linspace(0, 1, a) ** 1.5
    return e


def env_adsr(n, a, d, s, r, hold=None):
    """Ataque, queda até s, segura e solta no fim (segundos)."""
    na, nd, nr = n_of(a), n_of(d), n_of(r)
    ns = max(0, n - na - nd - nr) if hold is None else n_of(hold)
    e = np.concatenate([np.linspace(0, 1, na, endpoint=False) if na else np.zeros(0),
                        np.linspace(1, s, nd, endpoint=False) if nd else np.zeros(0),
                        np.full(ns, s),
                        np.linspace(s, 0, nr) if nr else np.zeros(0)])
    if len(e) < n:
        e = np.concatenate([e, np.zeros(n - len(e))])
    return e[:n]


def noise(rng, sec):
    return rng.n(n_of(sec))


def pink(rng, n):
    """Ruído rosa (1/f) pelo espectro."""
    w = rng.n(n)
    f = np.fft.rfft(w)
    fr = np.fft.rfftfreq(n, 1 / SR)
    f /= np.sqrt(np.maximum(fr, 20.0))
    p = np.fft.irfft(f, n)
    return p / (np.std(p) + 1e-9)


def sine_sweep(sec, f0, f1, drop, tau, phase=0.0, attack=0.0008):
    """Senoide que cai de f0 para f1 (constante de tempo `drop`) e some com `tau`: o "tum" do
    corpo, do bumbo, da lona."""
    t = t_of(sec)
    f = f1 + (f0 - f1) * np.exp(-t / max(drop, 1e-4))
    ph = 2 * np.pi * np.cumsum(f) / SR + phase
    return np.sin(ph) * env_exp(len(t), tau, attack)


def click(rng, sec=0.003, lo=2500.0, hi=12000.0):
    x = bp(rng.n(n_of(sec) + 64), lo, hi)[:n_of(sec)]
    x *= np.linspace(1, 0, len(x)) ** 2
    return x / (np.max(np.abs(x)) + 1e-9)


def burst(rng, sec, lo, hi, tau, attack=0.0008, order=2):
    """Ruído numa faixa, com queda exponencial: tapa, estalo, ar."""
    x = bp(rng.n(n_of(sec)), lo, hi, order)
    x /= np.max(np.abs(x)) + 1e-9
    return x * env_exp(len(x), tau, attack)


def reso_burst(rng, sec, fc, q, tau, attack=0.0005):
    x = peak_bp(rng.n(n_of(sec)), fc, q)
    x /= np.max(np.abs(x)) + 1e-9
    return x * env_exp(len(x), tau, attack)


def modal(sec, modes, rng=None, strike=None):
    """Soma de modos [(freq, amp, tau)] (sino, madeira, osso). `strike`: ruído curto da batida."""
    t = t_of(sec)
    out = np.zeros(len(t))
    for f, a, tau in modes:
        ph = rng.u(0, 6.28) if rng is not None else 0.0
        out += a * np.sin(2 * np.pi * f * t + ph) * np.exp(-t / tau)
    a = n_of(0.0006)
    out[:a] *= np.linspace(0, 1, a)
    if strike is not None:
        out[:len(strike)] += strike
    return out


def polyblep_saw(freq, n, phase0=0.0):
    """Dente de serra com pouco serrilhado (PolyBLEP). `freq` pode ser escalar ou vetor."""
    f = np.broadcast_to(np.asarray(freq, dtype=float), (n,)).copy()
    dt = f / SR
    ph = (phase0 + np.cumsum(dt)) % 1.0
    y = 2 * ph - 1
    m1 = ph < dt
    tt = ph[m1] / dt[m1]
    y[m1] -= tt + tt - tt * tt - 1
    m2 = ph > 1 - dt
    tt = (ph[m2] - 1) / dt[m2]
    y[m2] -= tt * tt + tt + tt + 1
    return y


def karplus(freq, sec, rng, decay=0.996, bright=0.5, pick_lp=6000.0):
    """Corda dedilhada (Karplus-Strong), calculada um período por vez (rápido no numpy)."""
    n = n_of(sec)
    p = max(2, int(round(SR / freq)))
    buf = lp(rng.n(p + 32), pick_lp)[32:]
    buf = buf / (np.max(np.abs(buf)) + 1e-9)
    out = np.zeros(n + p)
    out[:p] = buf
    i = p
    while i < n + p:
        j = min(i + p, n + p)
        prev = out[i - p:j - p]
        prev2 = out[i - p - 1:j - p - 1] if i - p - 1 >= 0 else np.concatenate([[0.0], out[i - p:j - p - 1]])
        if len(prev2) < len(prev):
            prev2 = np.concatenate([prev2, np.zeros(len(prev) - len(prev2))])
        out[i:j] = decay * ((1 - bright * 0.5) * prev + bright * 0.5 * prev2)
        i = j
    return out[:n]


# --- Espaço ------------------------------------------------------------------------------------

def room_ir(rng, rt60=1.6, pre=0.02, sec=None, damp=4500.0, early=8):
    """Resposta de um salão grande: reflexões iniciais + cauda de ruído que escurece com o tempo."""
    sec = sec or min(4.0, rt60 * 1.2)
    n = n_of(sec)
    t = np.arange(n) / SR
    tail = rng.n(n) * np.exp(-6.91 * t / rt60)
    # A cauda perde os agudos com o tempo (o ar e as paredes comem o brilho).
    lo = lp(tail, damp * 0.35)
    mixk = np.exp(-t / (rt60 * 0.35))
    tail = tail * mixk + lo * (1 - mixk)
    ir = np.zeros(n)
    p0 = n_of(pre)
    ir[p0:] = tail[:n - p0] * 0.6
    for k in range(early):
        d = n_of(pre * rng.u(0.3, 2.5))
        if d < n:
            ir[d] += rng.u(0.2, 0.6) * (1 if rng.u(0, 1) > 0.5 else -1)
    ir[0] = 0.0
    return ir / (np.sqrt(np.sum(ir ** 2)) + 1e-9)


def reverb(x, ir, wet):
    y = signal.fftconvolve(x, ir)[:len(x) + len(ir) - 1]
    dry = np.concatenate([x, np.zeros(len(y) - len(x))])
    return dry * (1 - wet * 0.35) + y * wet


def trim_tail(x, thresh=0.0008, min_sec=0.05):
    """Corta o silêncio do fim (com uma rampa curta)."""
    a = np.abs(x)
    idx = np.where(a > thresh * np.max(a))[0]
    end = max(n_of(min_sec), (idx[-1] + n_of(0.01)) if len(idx) else len(x))
    end = min(end, len(x))
    y = x[:end].copy()
    r = min(n_of(0.012), len(y))
    y[-r:] *= np.linspace(1, 0, r)
    return y


# --- Mistura e saída -----------------------------------------------------------------------------

def place(out, sig, at):
    i = n_of(at) if isinstance(at, float) else int(at)
    if i >= len(out):
        return out
    m = min(len(sig), len(out) - i)
    out[i:i + m] += sig[:m]
    return out


def mix(total, pieces):
    out = np.zeros(n_of(total))
    for at, sig in pieces:
        place(out, sig, float(at))
    return out


def soft_clip(x, drive=1.0):
    return np.tanh(x * drive) / np.tanh(drive) if drive > 0 else x


def normalize(x, peak=0.9):
    m = np.max(np.abs(x))
    return x / (m + 1e-9) * peak


def fade(x, a=0.002, r=0.012):
    y = x.copy()
    na, nr = min(n_of(a), len(y)), min(n_of(r), len(y))
    if na > 0:
        y[:na] *= np.linspace(0, 1, na)
    if nr > 0:
        y[-nr:] *= np.linspace(1, 0, nr)
    return y


def k_loudness(x):
    """Sonoridade aproximada (BS.1770, sem portão), em LUFS. x: mono ou (n, 2)."""
    chans = [x] if x.ndim == 1 else [x[:, 0], x[:, 1]]
    tot = 0.0
    for c in chans:
        y = lowshelf(c, 1500.0, 4.0)
        y = hp(y, 38.0, 2)
        tot += np.mean(y ** 2)
    return -0.691 + 10 * np.log10(tot + 1e-12)


def save_wav(path, x):
    x = np.clip(x, -1, 1)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1 if x.ndim == 1 else 2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def save_ogg(path, x, quality=3):
    """OGG Vorbis pelo ffmpeg (mono ou estéreo)."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with tempfile.TemporaryDirectory() as td:
        tmp = os.path.join(td, "x.wav")
        save_wav(tmp, x)
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", tmp, "-c:a", "libvorbis",
                        "-q:a", str(quality), path], check=True)


def bands(x):
    """Fração da energia em <250 Hz, 250-1k, 1k-4k e >4k, e o centro (pela potência)."""
    m = x if x.ndim == 1 else x.mean(axis=1)
    pw = np.abs(np.fft.rfft(m)) ** 2
    fr = np.fft.rfftfreq(len(m), 1 / SR)
    tot = np.sum(pw) + 1e-12
    edges = [0, 250, 1000, 4000, SR]
    fr_ = [float(np.sum(pw[(fr >= a) & (fr < b)]) / tot) for a, b in zip(edges[:-1], edges[1:])]
    cen = float(np.sum(fr * pw) / tot)
    return fr_, cen


def report(name, x):
    fr_, cen = bands(x)
    return "%-22s %5.2fs pico %.2f %6.1f LUFS centro %5.0f Hz  bandas %3.0f/%3.0f/%3.0f/%3.0f%%" % (
        name, len(x) / SR, np.max(np.abs(x)), k_loudness(x), cen, fr_[0] * 100, fr_[1] * 100, fr_[2] * 100, fr_[3] * 100)


def band_curve(x, target, max_db=12.0, iters=3):
    """Correção (dB nos centros 110, 500, 2000 e 7000 Hz) que aproxima a fração de energia de x em
    <250, 250-1k, 1k-4k e >4k do alvo."""
    target = np.asarray(target, dtype=float)
    target = target / target.sum()
    acc = np.zeros(4)
    y = x
    for _ in range(iters):
        cur, _cen = bands(y)
        cur = np.maximum(np.asarray(cur), 1e-6)
        acc = np.clip(acc + 10 * np.log10(target / cur) * 0.8, -max_db, max_db)
        y = apply_curve(x, acc)
    return acc


def apply_curve(x, acc, circular=False):
    """Aplica a curva (fase zero, pela FFT). `circular`: o sinal é um laço (o fim emenda no começo);
    senão ganha folga de silêncio dos dois lados para o filtro não jogar pré-eco no fim."""
    pad = 0 if circular else n_of(0.12)
    xx = np.concatenate([np.zeros(pad), x, np.zeros(pad)]) if pad else x
    n = len(xx)
    fr = np.fft.rfftfreq(n, 1 / SR)
    centers = np.log(np.array([110.0, 500.0, 2000.0, 7000.0]))
    curve = np.interp(np.log(np.maximum(fr, 20.0)), centers, acc)
    y = np.fft.irfft(np.fft.rfft(xx) * 10 ** (curve / 20), n)
    return y[pad:n - pad] if pad else y


def match_bands(x, target, max_db=12.0, iters=3, circular=False):
    """Acerta o equilíbrio do espectro (ver band_curve) e devolve o sinal corrigido."""
    return apply_curve(x, band_curve(x, target, max_db, iters), circular)
