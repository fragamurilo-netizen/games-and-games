"""Instrumentos e mesa de som das trilhas dos trailers. Quem importa compõe com toca(), naipe(), compasso() e termina em fecha().
   120 batidas por minuto; os acordes trocam a cada 2 s, contados a partir dos 5 s. DUR muda a duração (segundos)."""
import os, sys, wave
import numpy as np

SR = 44100
FIM = float(os.environ.get('DUR', 81))
pasta, saida = sys.argv[1], sys.argv[2]
L = np.zeros((int(SR * (FIM + 4)), 2)); R = np.zeros_like(L)      # seco e o que vai para a sala (eco)
rng = np.random.default_rng(4)
_c = {}


def som(n):
    if n not in _c:
        w = wave.open(f'{pasta}/{n}.wav'); d = np.frombuffer(w.readframes(w.getnframes()), '<i2') / 32768; k = w.getframerate()
        _c[n] = np.interp(np.arange(0, len(d), k / SR), np.arange(len(d)), d)
    return _c[n]


def poe(d, t, vol, pan=0.0, eco=0.25):
    i = int(t * SR)
    if i < 0: d, i = d[-i:], 0
    d = d[:len(L) - i]; e = np.stack([d * np.cos((pan + 1) * np.pi / 4), d * np.sin((pan + 1) * np.pi / 4)], 1) * vol * 1.3
    L[i:i + len(d)] += e; R[i:i + len(d)] += e * eco


def toca(n, t, semi=0, vol=0.5, pan=0.0, eco=0.25, corta=0.0):
    d = som(n)
    if semi: d = np.interp(np.arange(0, len(d) - 1, 2 ** (semi / 12)), np.arange(len(d)), d)
    if corta: k = int(corta * SR); d = d[:k] * np.minimum(1, (k - np.arange(min(k, len(d)))) / (0.05 * SR))
    poe(d, t, vol, pan, eco)


def hz(semi): return 146.83 * 2 ** (semi / 12)      # ré = 0


def filtra(d, corte):
    f = np.fft.rfft(d); q = np.fft.rfftfreq(len(d), 1 / SR); return np.fft.irfft(f / (1 + (q / corte) ** 4) ** 0.5, len(d))


def naipe(t, dur, semis, vol, corte=1800, ataque=0.18, solta=0.5, cresce=0.0):
    """Cordas largas: muitas serras desafinadas de leve, com vibrato."""
    n = int((dur + solta) * SR); x = np.arange(n) / SR
    env = np.minimum(1, x / ataque) * np.clip((dur + solta - x) / solta, 0, 1) * (1 - cresce + cresce * np.minimum(1, x / dur) ** 2)
    for s in semis:
        for lado in (-1, 1):
            d = np.zeros(n)
            for k in range(4):
                f = hz(s) * (1 + rng.normal(0, 0.0028)); fase = np.cumsum(f * (1 + 0.0022 * np.sin(2 * np.pi * (4.7 + k * 0.3) * x + k))) / SR + rng.random()
                d += 2 * (fase % 1) - 1
            poe(filtra(d, corte) * env / 4, t, vol, lado * 0.62, 0.42)


def ruido(t, dur, vol, corte, sobe=False, pan=0.0):
    n = int(dur * SR); u = np.linspace(0, 1, n); d = filtra(rng.normal(0, 1, n), corte); poe(d / np.abs(d).max() * (u ** 2.5 if sobe else np.sin(np.pi * u) ** 0.6), t, vol, pan, 0.3)


# ré menor: i, VI, III, VII
ACORDES = [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5]]
BAIXO = [0, -4, 3, -2]
D = lambda s: s + 2 - 12           # as amostras estão em dó (o braam em lá); ré uma oitava abaixo
ac = lambda t: int(round((t - 5) / 2)) % 4


def pancada(t, v=1.0): toca('boom', t, 0, 0.95 * v, 0, 0.4); toca('prato', t, 0, 0.3 * v, 0.2, 0.5); toca('bumbo', t, -3, 0.6 * v)


def compasso(t, piano=0, pizz=0, cordas=0, bat=0, grave=0, coro=0, metal=0, tique=0):
    a, b = ACORDES[ac(t)], BAIXO[ac(t)]
    for i in range(16):
        x = t + i * 0.125
        if piano and i % 2 == 0: toca('piano', x, D([a[0], a[1], a[2], a[1] + 12, a[2], a[1], a[2], a[0] + 12][i // 2]) + 12, piano * (1 if i == 0 else 0.7), -0.25, 0.35)
        if pizz: toca('pizzicato', x, D([a[0], a[2], a[1], a[2]][i % 4]) + (12 if i % 8 > 3 else 0), pizz * (1 if i % 4 == 0 else 0.55), 0.35, 0.25)
        if grave and i % 2 == 0: toca('baixo', x, b + 2 + (12 if i % 8 == 6 else 0), grave * (1 if i % 4 == 0 else 0.7), 0, 0.05)
        if tique and i % 2 == 0: toca('tique', x, 0 if i % 4 else 5, tique, 0.4 if i % 4 else -0.4, 0.1)
        if bat:
            if i in (0, 4, 8, 12): toca('bumbo', x, 0, 0.72 * bat, 0, 0.06)
            if i in (4, 12): toca('tarola', x, -2, 0.42 * bat, 0.05, 0.3)
            if bat > 0.8 and i in (7, 14, 15): toca('bumbo', x, 5, 0.34 * bat, -0.3, 0.25)
            if i % 2: toca('tique', x, 9, 0.12 * bat, 0.5, 0.05)
    if cordas: naipe(t, 2.0, [a[0], a[1], a[2], a[0] + 12], cordas, 2100)
    if coro: [toca('coro', t, D(q) + 12, coro, p, 0.6, 2.6) for q, p in zip(a, (-0.5, 0, 0.5))]
    if metal: [toca('metais', t + z, D(q) + 12, metal, p, 0.4) for z in (0, 0.75, 1.5) for q, p in zip(a[:2] + [a[2]], (-0.4, 0.1, 0.4))]


def melodia(t, notas, vol, n='cordas'):
    for dt, dur, s in notas:
        if n == 'cordas': naipe(t + dt, dur, [s + 12], vol, 3200, 0.07, 0.25)
        else: toca(n, t + dt, D(s) + 24, vol, 0.1, 0.5)



def fecha():
    """A sala, o corte de graves, o volume e o arquivo."""
    n = int(2.4 * SR); x = np.arange(n) / SR; m = len(L) + n; f = 1 << int(np.ceil(np.log2(m)))
    for c in (0, 1):
        ir = filtra(rng.normal(0, 1, n), 4200) * np.exp(-x * 2.9) * np.minimum(1, x / 0.012); ir /= np.sqrt((ir ** 2).sum())
        L[:, c] += np.fft.irfft(np.fft.rfft(R[:, c], f) * np.fft.rfft(ir, f), f)[:len(L)] * 0.62
    d = L[:int(FIM * SR)].copy(); q = np.fft.rfftfreq(len(d), 1 / SR)
    for c in (0, 1): d[:, c] = np.fft.irfft(np.fft.rfft(d[:, c]) * (q > 28), len(d))
    d[-int(1.4 * SR):] *= np.linspace(1, 0, int(1.4 * SR))[:, None]
    g = d / np.percentile(np.abs(d), 99.6) * 0.8; g = np.tanh(g) * 0.92
    w = wave.open(saida, 'w'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((g * 32767).astype('<i2').tobytes()); w.close()
    for i in range(0, int(FIM), 4): print(i, '%.1f dB' % (20 * np.log10(np.sqrt((g[i * SR:(i + 4) * SR] ** 2).mean()) + 1e-9)))
