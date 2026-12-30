"""Trilha do trailer do Filmdom, composta e mixada aqui com os instrumentos do próprio jogo (scripts/arte/som.gd).
   python3 tools/marca/trilha.py <pasta dos instrumentos> <saída.wav>     120 batidas por minuto, compasso de 2 s a partir dos 5 s."""
import sys, wave
import numpy as np

SR, FIM = 44100, 81.0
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


TEMA = [(0, 1.0, 7), (1.0, 0.5, 5), (1.5, 0.5, 3), (2.0, 1.5, 0), (3.5, 0.5, 3), (4.0, 1.0, 5), (5.0, 1.0, 7), (6.0, 2.0, 5)]

# 0 a 5: sala escura e contagem
for i in range(6): toca('projetor', i * 1.0 - 0.02, 0, 0.16 * min(1, i / 2 + 0.3), 0.3, 0.2)
naipe(0.2, 4.6, [-24, -12, -5], 0.09, 500, 1.2, 0.4, 0.5)
for t, s in ((2, 0), (3, 0), (4, 0)):
    n = int(0.12 * SR); poe(np.sin(2 * np.pi * 1000 * np.arange(n) / SR) * np.minimum(1, (n - np.arange(n)) / 300), t, 0.16, 0, 0.15); toca('tique', t, 0, 0.3)
toca('subida', 2.0, 0, 0.32)
# 5 a 17: personagem e marca
pancada(5)
for k in range(6):
    t = 5 + k * 2; compasso(t, piano=0.34, pizz=0.2 if k > 0 else 0, grave=0.42, tique=0.2, bat=0.55 if k > 2 else 0, cordas=0.035 if k > 2 else 0)
for i in range(12): toca('sopro', 5 + i * 0.5 - 0.14, 6, 0.13, (-1) ** i * 0.5)
for i in range(6): toca('boom', 11 + i, 2, 0.4); toca(['sino', 'estatica', 'pizzicato', 'prato', 'sino', 'sinte'][i], 11 + i, [0, 0, 14, 5, 7, 2][i], [0.2, 0.32, 0.4, 0.14, 0.16, 0.4][i], 0.2, 0.5)
toca('subida', 14, 0, 0.3)
# 17 a 31: estúdio e elenco, com o tema
pancada(17)
for k in range(7): t = 17 + k * 2; compasso(t, piano=0.22, pizz=0.22, grave=0.5, tique=0.14, bat=0.75 if k < 6 else 0.4, cordas=0.05)
melodia(17, TEMA, 0.085); melodia(25, TEMA[:5], 0.085)
pancada(28, 0.7); toca('sopro', 27.7, -4, 0.35)
for i in range(6): toca('sino', 28 + i * 0.45, 2 + [0, 3, 7, 10, 12, 15][i] - 12, 0.13, 0.3 - i * 0.1, 0.7)
# 31 a 37: luz, câmera, ação
naipe(31, 5.6, [-24, -12, 0], 0.075, 900, 0.3, 0.3, 0.7)
for t, v in ((31.3, 0.9), (33.0, 0.9), (35.0, 1.1)): pancada(t, v)
toca('braam', 31.3, -7, 0.3, 0, 0.4); toca('braam', 33.0, -7, 0.34, 0, 0.4); toca('braam', 35.0, 1, 0.46, 0, 0.4)
toca('tarola', 33.6, 6, 0.6, 0, 0.5); toca('subida', 34.0, 0, 0.45)
for i in range(16): toca('tique', 31 + i * 0.25, 0, 0.16, 0.4 if i % 2 else -0.4)
for i in range(16): toca('tarola', 35 + i * 0.125, 0, 0.08 + 0.018 * i, 0, 0.3)
# 37 a 47: um século, cada época com a sua banda
for i in range(16):    # 1926: pianista da sala
    x = 37 + i * 0.125; q = [0, 3, 7, 12, 7, 3, 8, 7, 0, 3, 7, 12, 10, 8, 7, 5][i]; toca('piano', x, 2 + q, 0.42, 0.1, 0.12)
    if i % 4 == 0: toca('piano', x, 2 - 24 + (0 if i % 8 == 0 else 7), 0.5, -0.1, 0.1)
    elif i % 4 == 2: [toca('piano', x, 2 - 12 + z, 0.26, -0.1, 0.1) for z in (0, 3, 7)]
for i in range(2): toca('projetor', 37 + i, 0, 0.13)
naipe(39, 1.8, [-4, 0, 3, 8, 12], 0.075, 1500, 0.1, 0.2); [toca('metais', 39 + z, D(q) + 12, 0.34, 0, 0.5) for z in (0, 0.75, 1.5) for q in (-4, 0, 3)]; toca('bumbo', 39, -6, 0.6); toca('prato', 39, 0, 0.18)    # 1947: orquestra
for i in range(8): x = 41 + i * 0.25; [toca('orgao', x, D(q) + 12, 0.17, -0.3, 0.2, 0.17) for q in (3, 7, 10)] if i % 2 else None; toca('baixo', x, [5, 5, 12, 5, 17, 12, 10, 8][i], 0.6); toca('tarola' if i % 4 == 2 else 'bumbo', x, 0, 0.4); toca('tique', x + 0.125, 4, 0.2, 0.4)    # 1968
for i in range(16): x = 43 + i * 0.125; toca('sinte', x, D([-2, 2, 5, 10][i % 4]) + 12, 0.42, 0.4 if i % 2 else -0.4, 0.4); toca('baixo', x, 0, 0.42, 0, 0.05); (toca('bumbo', x, 0, 0.7) if i % 4 == 0 else None); (toca('tarola', x, -3, 0.5, 0, 0.8) if i % 8 == 4 else None)    # 1987
naipe(43, 1.9, [-2, 2, 5], 0.04, 2500, 0.05, 0.1)
pancada(45, 1.15); toca('braam', 45, 5, 0.5, 0, 0.4); compasso(45, bat=1.0, cordas=0.075, grave=0.6, coro=0.12, metal=0.16)    # hoje
for t in (39, 41, 43): toca('sopro', t - 0.25, 0, 0.3)
# 47 a 59: cartazes e telas, tudo aceso
pancada(47)
for k in range(6): t = 47 + k * 2; compasso(t, pizz=0.26, grave=0.62, tique=0.14, bat=1.0, cordas=0.07, coro=0.07 if k > 2 else 0, metal=0.12)
melodia(47, TEMA, 0.11); melodia(55, TEMA[:5], 0.11)
for i in range(3): toca('boom', 47 + i * 0.5, 0, 0.5)
toca('sopro', 48.3, -6, 0.4)
for i in range(6): toca('sopro', 53 + i - 0.16, 3, 0.24, (-1) ** i * 0.5); toca('bumbo', 53 + i, -4, 0.4)
# 59 a 67: estreia. A rua respira, os flashes estouram
pancada(59, 0.9)
for k in range(4): compasso(59 + k * 2, piano=0.26, cordas=0.06, coro=0.14, grave=0.4, bat=0.5 if k > 1 else 0)
melodia(59, TEMA, 0.09)
ruido(59, 8, 0.10, 1100, pan=-0.3); ruido(59.3, 7.7, 0.09, 1500, pan=0.4)
for x in np.sort(rng.uniform(59.5, 66.6, 46)): toca('tique', x, rng.integers(2, 12), 0.17, rng.uniform(-0.9, 0.9), 0.3)
toca('subida', 64, 0, 0.36)
# 67 a 73: o envelope e o prêmio
for i in range(8): toca('tarola', 67 + i * 0.125, 0, 0.1 + 0.03 * i, 0, 0.4)
naipe(67, 1.0, [-12, 0, 7], 0.05, 1200, 0.2, 0.05, 0.8)
pancada(68, 1.15); toca('prato', 68, -2, 0.4, -0.3, 0.6)
for k, t in enumerate((69, 71)): compasso(t, pizz=0.26, grave=0.6, bat=1.0, cordas=0.085, coro=0.16, metal=0.2)
naipe(68, 1.0, [3, 7, 10, 15], 0.085, 2600, 0.03, 0.2); [toca('metais', 68, D(q) + 12, 0.34, 0, 0.5) for q in (3, 7, 10)]
melodia(69, [(0, 0.5, 7), (0.5, 0.5, 10), (1.0, 1.0, 12), (2.0, 1.0, 14), (3.0, 0.6, 10)], 0.13)
ruido(68, 5, 0.13, 1600, pan=-0.3); ruido(68.1, 4.6, 0.12, 1900, pan=0.4)
toca('subida', 69.7, 0, 0.5)
L[int(72.72 * SR):int(73 * SR)] *= np.linspace(1, 0, int(73 * SR) - int(72.72 * SR))[:, None] ** 2
# 73: o nome. Ré maior aberto
pancada(73, 1.35); toca('braam', 73, -7, 0.62, 0, 0.5); toca('boom', 73.02, -5, 0.7, 0, 0.5)
naipe(73, 4.2, [-12, 0, 4, 7, 12, 16], 0.075, 2600, 0.04, 2.6); [toca('metais', 73, D(q) + 12, 0.36, 0, 0.6) for q in (0, 4, 7, 12)]; [toca('coro', 73, D(q) + 12, 0.2, p, 0.7) for q, p in ((0, -0.4), (4, 0), (7, 0.4))]
for i, s in enumerate((0, 7, 12, 16, 19, 24)): toca('sino', 74.4 + i * 0.25, s + 2 - 12, 0.15, -0.5 + i * 0.2, 0.8)
toca('piano', 77, 2 - 12, 0.4, 0, 0.6); toca('piano', 77, 2 + 4, 0.26, 0, 0.6); toca('piano', 77, 2 - 24, 0.4, 0, 0.5)

# a sala: resposta curta e larga de ruído que morre em 2,2 s
n = int(2.4 * SR); x = np.arange(n) / SR; m = len(L) + n; f = 1 << int(np.ceil(np.log2(m)))
for c in (0, 1):
    ir = filtra(rng.normal(0, 1, n), 4200) * np.exp(-x * 2.9) * np.minimum(1, x / 0.012); ir /= np.sqrt((ir ** 2).sum())
    L[:, c] += np.fft.irfft(np.fft.rfft(R[:, c], f) * np.fft.rfft(ir, f), f)[:len(L)] * 0.62
L = L[:int(FIM * SR)]; q = np.fft.rfftfreq(len(L), 1 / SR)
for c in (0, 1): L[:, c] = np.fft.irfft(np.fft.rfft(L[:, c]) * (q > 28), len(L))
L[-int(1.4 * SR):] *= np.linspace(1, 0, int(1.4 * SR))[:, None]
g = L / np.percentile(np.abs(L), 99.6) * 0.8; g = np.tanh(g) * 0.92
w = wave.open(saida, 'w'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes((g * 32767).astype('<i2').tobytes()); w.close()
for i in range(0, 81, 4): print(i, '%.1f dB' % (20 * np.log10(np.sqrt((g[i * SR:(i + 4) * SR] ** 2).mean()) + 1e-9)))
