"""Peças comuns para montar os sons do Podium: ler, filtrar, somar camadas, sala e gravar."""
import json, os, subprocess, numpy as np
from scipy import signal
SR = 44100
FONTES = os.environ.get("FONTES", "/tmp/fontes_som")
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../assets/sons"))
rng = np.random.default_rng(2028)


def ler(p, ch=1, sr=SR):
    """Lê qualquer áudio como float. Caminho curto: 'jogo/impact-sounds/x.mp3' ou 'cena/whooshes/x.flac'."""
    p = p if os.path.isabs(p) else os.path.join(FONTES, p)
    r = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", p, "-ac", str(ch), "-ar", str(sr), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(r, "<f4").astype(np.float64)
    return x if ch == 1 else x.reshape(-1, ch)


def T(d): return np.arange(int(SR * d)) / SR
def ruido(d): return rng.standard_normal(int(SR * d))


def filtro(x, lo=None, hi=None, ordem=2):
    if lo: x = signal.sosfilt(signal.butter(ordem, lo, "hp", fs=SR, output="sos"), x, axis=0)
    if hi and hi < SR * 0.49: x = signal.sosfilt(signal.butter(ordem, hi, "lp", fs=SR, output="sos"), x, axis=0)
    return x


def sino(x, f, g, q=1.0):
    """Realce em sino (g em dB)."""
    A = 10 ** (g / 40); w = 2 * np.pi * f / SR; a = np.sin(w) / (2 * q); c = np.cos(w)
    b = np.array([1 + a * A, -2 * c, 1 - a * A]); d = np.array([1 + a / A, -2 * c, 1 - a / A])
    return signal.lfilter(b / d[0], d / d[0], x, axis=0)


def tom(x, k):
    """Muda altura e duração juntas (k > 1 mais agudo e mais curto), como fita acelerada."""
    if abs(k - 1) < 1e-3: return x
    n = max(8, int(len(x) / k)); return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def env(d, a, r):
    t = T(d); return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / r)


def limpa(x, corta=True):
    """Tira o desvio do zero (várias fontes têm), o silêncio do começo e os estalos das pontas."""
    x = filtro(np.concatenate([np.zeros(200), x - np.mean(x)]), 32)
    if corta:
        m = np.abs(x).max(); i = int(np.argmax(np.abs(x) > m * 0.02)); x = x[max(0, i - 40):]
    k = min(len(x) // 4, 32); x[:k] *= np.linspace(0, 1, k)
    k = min(len(x) // 3, 900); x[-k:] *= np.linspace(1, 0, k) ** 1.5
    return x


def nivel(x):
    """O trecho mais forte de 50 ms, com o ouvido (corta o que é muito grave)."""
    m = x if x.ndim == 1 else x.mean(1); m = filtro(m, 120)
    k = min(len(m), int(SR * 0.05)); return np.sqrt(np.convolve(m * m, np.ones(k) / k, "valid").max() + 1e-12)


def soma(*camadas):
    """[(som, ganho, atraso)]"""
    n = max(len(s) + int(SR * d) for s, g, d in camadas); y = np.zeros(n)
    for s, g, d in camadas: i = int(SR * d); y[i:i + len(s)] += s * g
    return y


def norm(x, v=0.9): return x / (np.abs(x).max() + 1e-9) * v
def satura(x, k=1.5): return np.tanh(x * k) / np.tanh(k)


def sala(rt, d=None, brilho=5000, pre=0.012, sd=1):
    """Resposta de um lugar grande: ecos soltos e cauda que perde agudos. rt: segundos até sumir."""
    r = np.random.default_rng(sd); n = int(SR * (d or rt)); t = np.arange(n) / SR
    out = []
    for c in range(2):
        x = r.standard_normal(n) * 10 ** (-3 * t / rt)
        a = signal.sosfilt(signal.butter(1, brilho, "lp", fs=SR, output="sos"), x)
        g = signal.sosfilt(signal.butter(1, brilho * 0.3, "lp", fs=SR, output="sos"), x)
        w = np.minimum(1, t / (rt * 0.5)); y = a * (1 - w) + g * w
        for k in range(9): y[int(SR * r.uniform(0.008, 0.11))] += r.choice([-1, 1]) * r.uniform(2, 6)
        out.append(np.concatenate([np.zeros(int(SR * pre)), y]))
    h = np.stack(out, 1); return h / np.sqrt((h ** 2).sum(0).mean())


def na_sala(x, h, mix=0.3):
    x2 = x if x.ndim == 2 else np.stack([x, x], 1)
    w = np.stack([signal.fftconvolve(x2[:, c], h[:, c]) for c in (0, 1)], 1)
    y = np.zeros_like(w); y[:len(x2)] = x2 * (1 - mix * 0.5); return y + w * mix


def laco(x, d):
    """Fecha a volta com passagem de energia constante."""
    n = int(SR * d); y = x[:-n].copy(); w = np.linspace(0, 1, n)
    if x.ndim == 2: w = w[:, None]
    y[:n] = y[:n] * np.sqrt(w) + x[-n:] * np.sqrt(1 - w); return y


def estica(x, k, passo=0.012, jan=0.05):
    """Alonga sem mudar a altura (sobreposição de grãos alinhados)."""
    J = int(SR * jan); H = int(SR * passo); w = np.hanning(J); n = int(len(x) * k)
    y = np.zeros(n + J); g = np.zeros(n + J) + 1e-6; busca = int(SR * 0.006); ant = None
    x = np.concatenate([x, np.zeros(J + busca * 2)])
    for o in range(0, n, H):
        i = int(o / k)
        if ant is not None:
            alvo = x[ant + H:ant + H + J]; a = max(0, i - busca); z = x[a:i + busca + J]
            if len(alvo) == J and len(z) > J: i = a + int(np.argmax(signal.fftconvolve(z, alvo[::-1], "valid")))
        s = x[i:i + J]
        if len(s) < J: break
        y[o:o + J] += s * w; g[o:o + J] += w; ant = i
    return (y / g)[:n]


def grava(nome, x, q=4):
    x = np.clip(x, -1, 1); st = x.ndim == 2; os.makedirs(OUT, exist_ok=True)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "2" if st else "1", "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), "-map_metadata", "-1", f"{OUT}/{nome}.ogg"],
                   input=(x * 32767).astype("<i2").tobytes(), check=True)


def ficha(novo):
    """Junta nomes ao índice que o jogo lê: quantas variações cada som tem."""
    p = f"{OUT}/sons.json"; d = json.load(open(p)) if os.path.exists(p) else {}
    d.update(novo); json.dump(dict(sorted(d.items())), open(p, "w"), ensure_ascii=False, indent=0)
