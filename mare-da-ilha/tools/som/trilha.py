#!/usr/bin/env python3
"""Trilha de surf original do jogo: composta aqui nota a nota, tocada com o FluidR3 GM (licença MIT) e
passada por amplificador, trêmolo e reverb de mola calculados neste arquivo.
Uso: trilha.py SAIDA [faixa ...]   Precisa de fluidsynth, FluidR3_GM.sf2, mido, numpy, scipy e ffmpeg."""
import sys, os, subprocess, tempfile, numpy as np, mido
from scipy.signal import butter, sosfilt, fftconvolve, lfilter
from scipy.io import wavfile
R = 44100; SF = '/usr/share/sounds/sf2/FluidR3_GM.sf2'; rng = np.random.default_rng(3)
NN = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
def nota(s):
    n = NN[s[0]]; k = 1
    while s[k] in '#b': n += 1 if s[k] == '#' else -1; k += 1
    return n + 12 * (int(s[k:]) + 1)
def mel(s, t=0.0, u=1.0, vel=96, leg=.94, sobe=0):
    """'A4/1.5 r/.5 C5/2~' -> [(tempo, duração, nota, força, jeito)]; '~' = alavanca, '!' = palhetada rápida, '^' = desliza de baixo"""
    o = []
    for w in s.replace('|', ' ').split():
        a, d = w.split('/'); j = ''
        while d[-1] in '~!^>': j += d[-1]; d = d[:-1]
        d = float(d) * u
        if a != 'r':
            for x in a.split('+'): o.append((t, d * leg, nota(x) + sobe, vel + (12 if '>' in j else 0), j))
        t += d
    return o
def fim(s, u=1.0): return sum(float(w.split('/')[1].rstrip('~!^>')) * u for w in s.replace('|', ' ').split())
AC = {'': (0, 4, 7), 'm': (0, 3, 7), '7': (0, 4, 7, 10), 'm7': (0, 3, 7, 10), 'maj7': (0, 4, 7, 11), '5': (0, 7, 12), '6': (0, 4, 7, 9), 'sus4': (0, 5, 7)}
def acorde(c, oit=3):
    k = 2 if len(c) > 1 and c[1] in '#b' else 1; r = nota(c[:k] + str(oit)); return r, [r + i for i in AC[c[k:]]]
def voz(c, baixo=52, n=5):
    """voicing de violão: notas do acorde espalhadas a partir de `baixo`"""
    r, a = acorde(c, 2); pcs = sorted({x % 12 for x in a}); v = []; x = r + (12 if r < baixo - 7 else 0); v.append(x)
    while len(v) < n:
        x += 1
        if x % 12 in pcs and x - v[-1] >= 3: v.append(x)
    return v
def hum(ev, t=.008, v=7, puxa=0.0, bpm=120):
    return [(max(a + puxa + rng.normal(0, t) * bpm / 60, 0), d, n, int(np.clip(ve + rng.normal(0, v), 20, 127)), j) for a, d, n, ve, j in ev]
def rapida(ev, sub=.25):
    """palhetada alternada: cada nota vira várias"""
    o = []
    for t, d, n, v, j in ev:
        if '!' not in j: o.append((t, d, n, v, j)); continue
        k = max(int(round(d / .94 / sub)), 1)
        for i in range(k): o.append((t + i * sub, sub * .92, n, v - (0 if i % 2 == 0 else 13) + (6 if i == 0 else 0), ''))
    return o
def toca(ev, prog, bpm, dur, bat=False, ganho=.7):
    """uma pista pelo sintetizador, seca"""
    TPB = 480; mf = mido.MidiFile(ticks_per_beat=TPB); tr = mido.MidiTrack(); mf.tracks.append(tr); tr.append(mido.MetaMessage('set_tempo', tempo=int(60e6 / bpm))); ch = 9 if bat else 0
    tr.append(mido.Message('program_change', program=prog, channel=ch, time=0)); m = []
    m += [(0, 0, mido.Message('control_change', control=c, value=v, channel=ch)) for c, v in ((101, 0), (100, 0), (6, 3), (91, 0), (93, 0))]   # bend de 3 semitons
    for t, d, n, v, j in ev:
        a = int(t * TPB); b = int((t + d) * TPB); m += [(a, 2, mido.Message('note_on', note=int(n), velocity=int(v), channel=ch)), (b, 1, mido.Message('note_off', note=int(n), velocity=0, channel=ch))]
        if '~' in j:                 # alavanca: treme e volta
            for k in range(24):
                f = k / 23; tt = a + int((b - a) * f); m.append((tt, 0, mido.Message('pitchwheel', pitch=int(-900 * np.sin(f * d * 60 / bpm * 2 * np.pi * 5.2) * min(f * 3, 1) * (1 - f * .2)), channel=ch)))
            m.append((b, 0, mido.Message('pitchwheel', pitch=0, channel=ch)))
        if '^' in j:                 # slide de baixo
            for k in range(10): m.append((a + int(k * .018 * bpm / 60 * TPB), 0, mido.Message('pitchwheel', pitch=int(-5400 * (1 - k / 9) ** 1.6), channel=ch)))
    m.sort(key=lambda x: (x[0], x[1])); at = 0
    for t, _, x in m: tr.append(x.copy(time=t - at)); at = t
    with tempfile.TemporaryDirectory() as D:
        mf.save(D + '/a.mid'); subprocess.run(['fluidsynth', '-ni', '-q', '-R', '0', '-C', '0', '-g', str(ganho), '-r', str(R), '-F', D + '/a.wav', SF, D + '/a.mid'], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        _, y = wavfile.read(D + '/a.wav')
    y = y.astype(np.float64).T / 32768; k = int(dur * R); o = np.zeros((2, k)); o[:, :min(k, y.shape[1])] = y[:, :k]; return o
# ---- efeitos
def fil(x, tipo, f, o=2): return sosfilt(butter(o, f, tipo, fs=R, output='sos'), x)
def eq(x, f, db, q=1.0):
    A = 10 ** (db / 40); w = 2 * np.pi * f / R; al = np.sin(w) / (2 * q); c = np.cos(w); b = [1 + al * A, -2 * c, 1 - al * A]; a = [1 + al / A, -2 * c, 1 - al / A]; return lfilter(np.array(b) / a[0], np.array(a) / a[0], x)
def mola(s=2.6, g=.80, brilho=4300, sem=1):
    """resposta de um tanque de molas: ecos que se repetem e se dispersam (o 'pingo' do som de surf)"""
    n = int(4 * R); f = np.fft.rfftfreq(n, 1 / R); w = 2 * np.pi * f / R; o = []
    for lado in range(2):
        H = 0
        for k, (td, na) in enumerate([(.0331, 74), (.0411, 92), (.0373, 60)]):
            td *= 1 + .021 * lado * (-1) ** k; a = .62 - .03 * k; z = np.exp(-1j * w * 1.0); ap = ((a + z ** 2) / (1 + a * z ** 2)); X = np.exp(-2j * np.pi * f * td) * ap ** na / (1 + (f / brilho) ** 6) * (f / (f + 90)); gg = 10 ** (-3 * td / s) * (1 if k % 2 == 0 else -1); H = H + X / (1 - gg * X)
        h = np.fft.irfft(H, n); h *= np.exp(-np.arange(n) / R * 1.1); o.append(h / np.sqrt((h ** 2).sum()))
    return np.stack(o)
MOLA = mola()
def sala(s, brilho=6000): m = int(s * R); h = np.stack([fil(rng.normal(size=m), 'low', brilho) * np.exp(-np.arange(m) / R * 6.9 / s) for _ in range(2)]); h[:, :int(.012 * R)] = 0; return h / np.sqrt((h ** 2).sum(1, keepdims=True))
def rev(x, h, q): y = np.stack([fftconvolve(x.mean(0), h[c])[:x.shape[1]] for c in range(2)]); return x + y * q
def amp(x, dr=2.0, tw=6.0):
    """amplificador valvulado de guitarra: médios cavados, agudo estalado, saturação leve e caixa de 12"""
    m = x.mean(0); m = m / (np.abs(m).max() + 1e-9); m = eq(eq(fil(m, 'high', 95), 450, -3, .8), 2700, tw, .9); m = np.tanh(m * dr + .10) - np.tanh(.10); m = fil(fil(m, 'low', 5400, 3), 'high', 80); m = eq(m, 3300, 2.5, 1.2); return np.stack([m, m]) / np.abs(m).max()
def tremolo(x, hz, p): t = np.arange(x.shape[1]) / R; return x * (1 - p * (.5 + .5 * np.sin(2 * np.pi * hz * t)))
def fase(x, hz=.35, q=.7):
    t = np.arange(x.shape[1]) / R; y = x.copy(); B = 128; z = np.zeros((6, 2, 1)); xx = x.copy(); out = np.zeros_like(x)
    for i in range(0, x.shape[1], B):
        fc = 500 * 5 ** (.5 + .5 * np.sin(2 * np.pi * hz * t[i])); a = (np.tan(np.pi * fc / R) - 1) / (np.tan(np.pi * fc / R) + 1); s = xx[:, i:i + B]
        for k in range(6): s, z[k] = lfilter([a, 1], [1, a], s, zi=z[k])
        out[:, i:i + B] = s
    return x * (1 - q * .5) + out * q * .5
def eco(x, t, g, q):
    d = int(t * R); y = np.zeros_like(x); w = x.mean(0)
    for k in range(1, 7):
        if d * k >= len(w): break
        y[k % 2, d * k:] += fil(w[:-d * k], 'low', 3200) * g ** (k - 1)
    return x + y * q
def pan(x, p): m = x.mean(0) if x.shape[0] == 2 else x; a = (p + 1) * np.pi / 4; return np.stack([m * np.cos(a), m * np.sin(a)]) * 1.2
def nivel(x, db): r = np.sqrt((x ** 2).mean()) + 1e-9; pico = np.abs(x)[np.abs(x) > r * .3]; ref = np.sqrt((pico ** 2).mean()) if len(pico) else r; return x / ref * 10 ** (db / 20)
def comp(x, lim=.25, raz=3.0, at=.006, sol=.12):
    e = np.abs(x).max(0); B = 64; e = e[:len(e) // B * B].reshape(-1, B).max(1); g = np.zeros_like(e); s = 0.0; ka, ks = np.exp(-B / R / at), np.exp(-B / R / sol)
    for i, v in enumerate(e): s = v + (s - v) * (ka if v > s else ks); g[i] = 1 if s < lim else (lim * (s / lim) ** (1 / raz)) / s
    return x * np.interp(np.arange(x.shape[1]), np.arange(len(g)) * B, g)
def mestre(x, alvo=-14.5):
    x = fil(x, 'high', 32); x = comp(x / np.abs(x).max(), .22, 2.2, .012, .18); m, s = (x[0] + x[1]) / 2, (x[0] - x[1]) / 2; s = fil(s, 'high', 160) * 1.15; x = np.stack([m + s, m - s]); x = np.stack([eq(eq(c, 850, 1.2, .7), 9000, 2, .7) for c in x])
    for _ in range(3): x = x * 10 ** ((alvo - 20 * np.log10(np.sqrt((x ** 2).mean()))) / 20); x = np.tanh(x * 1.05) * .93
    k = int(2.2 * R); x[:, -k:] *= np.linspace(1, 0, k) ** 1.4; return x
# ---- bateria (mapa GM): bumbo 36, caixa 38, aro 37, chimbal 42/46, condução 51/53, prato 49/57, tons 50 48 45 43 41
def bat(comp_, pad, t0=0, sub=.25):
    """pad: {nota: 'x...o...'} por tempo de `sub`; x forte, o médio, . nada, g fantasma"""
    o = []; F = {'x': 112, 'o': 88, 'g': 42, 'm': 70}
    for c in range(comp_):
        for n, p in pad.items():
            for i, q in enumerate(p):
                if q in F: o.append((t0 + c * len(p) * sub + i * sub, .2, n, F[q], ''))
    return o
def virada(t0, tempos=4, sub=.25):
    T = [38, 38, 50, 50, 48, 48, 45, 45, 45, 43, 43, 43, 41, 41, 41, 41]; n = int(tempos / sub); o = []
    for i in range(n): o.append((t0 + i * sub, .2, T[int(i * 16 / n)], 84 + int(34 * i / n) + (8 if i % 4 == 0 else 0), ''))
    return o + [(t0 + tempos, 2, 49, 118, ''), (t0 + tempos, .2, 36, 118, '')]
SURF = {36: 'x.....x.x.......', 38: '....x.x.....x...', 51: 'x.o.x.o.x.o.x.o.'}
SURF2 = {36: 'x.....x.x.....x.', 38: '....x.x.....x.g.', 51: 'x.o.x.o.x.o.x.o.'}
TOM = {36: 'x...x...x...x...', 41: 'x.gox.gox.gox.go', 38: '....o.......x...'}
def baixo8(cs, t0=0, oit=2, vel=98, passo=(0, 0, 7, 7, 12, 7, 0, 7)):
    o = []
    for i, c in enumerate(cs):
        r = acorde(c, oit)[0]; r -= 12 if r > 45 else 0
        for k, p in enumerate(passo): o.append((t0 + i * 4 + k * .5, .46, r + p, vel + (8 if k % 4 == 0 else 0), ''))
    return o
def batida(cs, t0, pad, dur=.45, vel=84, n=5, baixo=50, arr=.012):
    """mão direita no violão: pad de 8 colcheias, B baixo cima d, C cima, . nada, m abafado"""
    o = []
    for i, c in enumerate(cs):
        v = voz(c, baixo, n)
        for k, q in enumerate(pad):
            if q == '.': continue
            w = v if q != 'C' else v[::-1][:4]
            for z, x in enumerate(w): o.append((t0 + i * 4 + k * 4 / len(pad) + z * arr, .08 if q == 'm' else dur, x, vel - (14 if q == 'C' else 0) - (24 if q == 'm' else 0), ''))
    return o
def dedilha(cs, t0, ordem=(0, 2, 3, 4, 3, 2, 4, 3), vel=78, n=5, baixo=48):
    o = []
    for i, c in enumerate(cs):
        v = voz(c, baixo, n)
        for k, q in enumerate(ordem): o.append((t0 + i * 4 + k * 4 / len(ordem), 1.4, v[min(q, n - 1)], vel + (10 if k == 0 else 0), ''))
    return o
def pads(cs, t0, vel=70, oit=4, cada=4): return [(t0 + i * cada, cada * .98, x, vel, '') for i, c in enumerate(cs) for x in acorde(c, oit)[1]]
F = {}
def faixa(f): F[f.__name__] = f; return f
def junta(p, bpm, comp_, pistas):
    dur = comp_ * 4 * 60 / bpm + 4.0; mix = np.zeros((2, int(dur * R)))
    for nome, (ev, prog, fx, db) in pistas.items(): y = fx(toca(hum(ev, .005, 5, 0, bpm), prog, bpm, dur, prog < 0 or nome.startswith('bat'))); mix += nivel(y[:, :mix.shape[1]], db)
    return mestre(mix)
SALA = sala(.55); PLACA = sala(1.7)
def fx_bat(q=.16): return lambda x: rev(np.stack([eq(comp(x * 2, .3, 2.5)[c], 4500, 2.5) for c in range(2)]), SALA, q)
def fx_baixo(d=1.3): return lambda x: pan(np.tanh(fil(eq(x.mean(0) / np.abs(x).max(), 800, 3, .8), 'low', 3000) * d), 0)
def fx_solo(q=.55, dr=1.8, tr=0, p=.12, ec=0): return lambda x: rev(eco(pan(tremolo(amp(x, dr), 5.6, tr), p), .31, .4, ec), MOLA, q)
def fx_base(q=.28, p=-.45, dr=1.6): return lambda x: rev(pan(amp(x, dr, 4), p), MOLA, q)
def fx_ac(p=0, q=.14): return lambda x: rev(pan(fil(eq(x.mean(0), 5200, 4, .8), 'high', 110), p), PLACA, q)

@faixa
def reverb_na_serie():
    bpm = 162; A = 'A2/1> A2/.5 C3/.5 E3/1 D3/.5 C3/.5 | A2/1> A2/.5 C3/.5 D3/.5 C3/.5 A2/1 | G2/1> G2/.5 B2/.5 D3/1 C3/.5 B2/.5 | G2/1> B2/.5 D3/.5 G3/.5 F3/.5 D3/1 | F2/1> F2/.5 A2/.5 C3/1 D3/.5 C3/.5 | F2/.5> A2/.5 C3/.5 F3/.5 E3/.5 D3/.5 C3/.5 A2/.5 | E2/.5> G#2/.5 B2/.5 E3/.5 G#3/1 F3/.5 E3/.5 | E3/1! F3/1! G#3/1! B3/1!'
    B = 'A4/1.5!> B4/.5! C5/1! B4/.5! A4/.5! | E5/2! C5/1! A4/1! | D5/1.5! E5/.5! F5/1! E5/.5! D5/.5! | A5/2! F5/1! D5/1! | E5/1.5! D5/.5! C5/1! B4/.5! A4/.5! | C5/1! E5/1! A5/2! | G#5/1.5! F5/.5! E5/1! D5/.5! B4/.5! | G#4/1! B4/1! E5/2!'
    C = 'C5/3~ A4/1 | D5/3~ B4/1 | E5/4~ | r/1 C5/1 B4/1 A4/1 | F5/3~ C5/1 | G5/3~ D5/1 | G#5/2~ F5/1 E5/1 | E5/2~ D5/1 B4/1'
    cA = ['Am', 'Am', 'G', 'G', 'F', 'F', 'E', 'E']; cB = ['Am', 'Am', 'Dm', 'Dm', 'Am', 'Am', 'E', 'E7']; cC = ['F', 'G', 'Am', 'Am', 'F', 'G', 'E', 'E7']
    solo, base, bx, bt = [], [], [], []; t = 0.0
    bt += virada(0, 4); t = 4
    for k, s in enumerate(['i', 'A', 'A', 'B', 'A', 'C', 'B', 'A', 'q', 'B', 'A']):
        if s == 'i': bx += baixo8(['Am'] * 4, t); bt += bat(3, TOM, t) + virada(t + 12, 4); solo += mel('A2/8~ | r/8', t); t += 16; continue
        if s == 'q': bt += bat(2, TOM, t) + bat(1, {38: 'x.x.xxx.x.x.xxxx'}, t + 8) + virada(t + 12, 4); bx += baixo8(['E'] * 4, t, passo=(0,) * 8); solo += mel('E2/4~ F2/4~ G#2/4~ B2/2! E3/2!', t); t += 16; continue
        cs = {'A': cA, 'B': cB, 'C': cC}[s]; solo += rapida(mel({'A': A, 'B': B, 'C': C}[s], t, vel=100))
        if s == 'A' and k > 6: solo += rapida(mel(A, t, vel=80, sobe=12))
        if s == 'C': base += batida(cs, t, 'B...B.C.', 1.6, 86); bt += bat(7, {36: 'x.......x.x.....', 38: '........x.......', 53: 'x...o...x...o...'}, t) + virada(t + 28, 4)
        else: base += batida(cs, t, 'm.BCm.B.' if s == 'A' else 'B.mCB.BC', .3, 80); bt += bat(3, SURF, t) + bat(1, SURF2, t + 12) + bat(3, SURF, t + 16) + virada(t + 28, 4) + [(t, 2, 49, 105, '')]
        bx += baixo8(cs, t); t += 32
    solo += mel('A2+E3+A3+C4+E4/6~', t); bx += [(t, 5, 33, 110, '')]; bt += [(t, 3, 49, 120, ''), (t, .2, 36, 120, '')]
    return junta('', bpm, int(t / 4) + 1, {'solo': (solo, 27, fx_solo(.62, 2.0), -15), 'base': (base, 27, fx_base(.30, -.5), -23), 'baixo': (bx, 34, fx_baixo(1.5), -17.5), 'bat': (bt, 8, fx_bat(.20), -16)})
@faixa
def manha_de_gloria():
    bpm = 110; A = 'F#4/1.5 A4/.5 D5/2~ | C#5/1 A4/1 F#4/2~ | B4/1.5 C#5/.5 D5/2~ | F#5/1 D5/1 B4/2~ | G4/1.5 B4/.5 D5/2~ | E5/1 D5/1 B4/2~ | A4/1.5 B4/.5 C#5/2~ | E5/1^ C#5/1 A4/2~'
    B = 'B4/1 D5/1 G5/2~ | E5/1 C#5/1 A4/2~ | A4/1 C#5/1 F#5/2~ | D5/1 B4/1 F#4/2~ | G4/1 B4/1 D5/1 E5/1 | C#5/2~ E5/2~ | D5/4~ | r/2 A4/1 B4/1'
    cA = ['D', 'D', 'Bm', 'Bm', 'G', 'G', 'A', 'A']; cB = ['G', 'A', 'F#m', 'Bm', 'G', 'A', 'D', 'D7']; so, vi, no, bx, bt, gl, pd = [], [], [], [], [], [], []; t = 0.0
    KIT = {36: 'x.....o.x.......', 37: '....x.......x...', 42: 'o.g.o.g.o.g.o.go', 70: 'g.ogg.ogg.ogg.og'}
    for k, s in enumerate(['i', 'A', 'A', 'B', 'A', 'B', 'A']):
        if s == 'i': no += dedilha(cA[:4], t); t += 16; continue
        cs = cA if s == 'A' else cB; so += mel(A if s == 'A' else B, t, vel=88); no += dedilha(cs, t)
        if k > 1: vi += batida(cs, t, 'B..CB.BC', .9, 70, 5, 50, .016); bt += bat(8, KIT, t); bx += [e for i, c in enumerate(cs) for e in mel('X/1.5 X/.5 Y/1 X/1'.replace('X', c[0] + ('#' if '#' in c else '') + '2').replace('Y', c[0] + ('#' if '#' in c else '') + '3'), t + i * 4, vel=88)]
        if s == 'B': gl += mel(B, t, vel=58, sobe=12); pd += pads(cs, t, 52)
        t += 32
    so += mel('F#5/4~', t); no += [(t + i * .09, 4, x, 74, '') for i, x in enumerate(voz('D', 48, 6))]
    return junta('', bpm, int(t / 4) + 1, {'solo': (so, 27, fx_solo(.50, 1.2, .45, .1), -15), 'violao': (vi, 25, fx_ac(-.5), -21), 'nylon': (no, 24, fx_ac(.45, .22), -20), 'baixo': (bx, 32, fx_baixo(1.0), -18), 'bat': (bt, 0, fx_bat(.12), -21), 'sino': (gl, 11, fx_ac(.2, .35), -27), 'cordas': (pd, 89, fx_ac(0, .4), -29)})
@faixa
def tubo_verde():
    bpm = 134; A = 'E4/.5> G4/.5 B4/1 A4/.5 G4/.5 E4/1 | D4/.5 E4/.5 r/1 B3/1 D4/1 | E4/.5> G4/.5 C5/1 B4/.5 G4/.5 E4/1 | G4/1.5~ E4/.5 r/2 | D4/.5> G4/.5 B4/1 A4/.5 G4/.5 D4/1 | B3/.5 D4/.5 r/1 G4/1 B4/1 | A4/1 F#4/1 D4/1 F#4/1 | A4/2~ B4/.5 A4/.5 F#4/1'
    B = 'G5/2~ E5/2~ | F#5/2~ D5/1 E5/1 | B4/3~ D5/1 | D5/2~ B4/2~ | E5/1.5 G5/.5 E5/2~ | F#5/1.5 A5/.5 F#5/2~ | G5/1 F#5/1 E5/2~ | B4/4~'
    cA = ['Em', 'Em', 'C', 'C', 'G', 'G', 'D', 'D']; cB = ['C', 'D', 'Em', 'G', 'C', 'D', 'Em', 'Em']; so, ba, og, bx, bt = [], [], [], [], []; t = 0.0
    K = {36: 'x..x..x...x.x...', 38: '....x..g.g..x...', 42: 'x.o.x.o.x.o.x.o.'}; K2 = {36: 'x.x...x.x.x...x.', 38: '....x.......x..g', 51: 'x.o.x.o.x.o.x.o.'}
    for k, s in enumerate(['i', 'A', 'A', 'B', 'A', 'B', 'p', 'B', 'A']):
        if s == 'i': bx += baixo8(cA[:4], t, passo=(0, 0, 0, 0, 0, 0, 12, 7)); bt += bat(3, {42: 'x.o.x.o.x.o.x.o.', 36: 'x...x...x...x...'}, t) + virada(t + 12, 4); t += 16; continue
        if s == 'p': og += pads(['Em', 'C', 'G', 'D', 'Em', 'C', 'D', 'D'], t, 66); so += mel('B4/8~ G4/8~ A4/8~ F#4/4~ D5/4~', t, vel=80); bx += [(t + i * 4, 3.8, acorde(c, 2)[0] - (12 if acorde(c, 2)[0] > 45 else 0), 84, '') for i, c in enumerate(['Em', 'C', 'G', 'D', 'Em', 'C', 'D', 'D'])]; bt += bat(7, {53: 'o...o...o...o...', 37: '........x.......'}, t) + virada(t + 28, 4); t += 32; continue
        cs = cA if s == 'A' else cB; so += mel(A if s == 'A' else B, t, vel=96); bx += baixo8(cs, t, passo=(0, 0, 0, 7, 0, 0, 12, 7)); og += pads(cs, t, 64 if s == 'A' else 80); ba += batida(cs, t, '..B...BC' if s == 'A' else 'B.BCB.BC', .25 if s == 'A' else .5, 80); bt += bat(7, K if s == 'A' else K2, t) + virada(t + 28, 4) + [(t, 2, 57, 104, '')]; t += 32
    so += mel('E4+B4+E5/5~', t); bx += [(t, 5, 28, 104, '')]; bt += [(t, 3, 49, 116, '')]
    return junta('', bpm, int(t / 4) + 1, {'solo': (so, 27, lambda x: fx_solo(.45, 3.2, .0, .15, .35)(x), -15.5), 'base': (ba, 27, lambda x: fase(fx_base(.25, -.55)(x)), -22), 'orgao': (og, 16, lambda x: tremolo(rev(pan(eq(x.mean(0), 1200, 3), .4), PLACA, .25), 6.4, .3), -25), 'baixo': (bx, 34, fx_baixo(2.0), -17), 'bat': (bt, 8, fx_bat(.18), -16.5)})
@faixa
def asfalto_quente():
    bpm = 178; RF = [0, 0, 3, 4, 7, 9, 10, 9]; doze = ['E', 'E', 'E', 'E', 'A', 'A', 'E', 'E', 'B', 'A', 'E', 'B']
    A = 'E5/1!> G5/.5 E5/.5 D5/.5 B4/.5 D5/1 | E5/1!> D5/.5 B4/.5 A4/.5 G4/.5 E4/1~ | E5/1!> G5/.5 E5/.5 D5/.5 B4/.5 D5/1 | B4/.5 D5/.5 E5/3!~ | A5/1!> G5/.5 E5/.5 D5/.5 E5/.5 G5/1 | A5/1! C6/.5 A5/.5 G5/.5 E5/.5 D5/1 | E5/1!> G5/.5 E5/.5 D5/.5 B4/.5 D5/1 | B4/.5 D5/.5 E5/3!~ | F#5/1! A5/.5 F#5/.5 D#5/1 B4/1 | E5/1! G5/.5 E5/.5 C#5/1 A4/1 | B4/.5 D5/.5 E5/.5 G5/.5 E5/2~ | B4/1! D#5/1! F#5/1! B5/1!'
    B = 'B5/4!> | G#5/2! B5/2! | E5/2! G#5/2! | B5/4!~ | C#6/4!> | A5/2! E5/2! | B5/4! | G#5/2! E5/2! | D#5/2! F#5/2! | E5/2! C#5/2! | B4/1! C#5/1! D5/1! D#5/1! | E5/2! B4/2!'
    so, ba, bx, bt = [], [], [], []; t = 0.0; P = {36: 'x...x...x...x...', 38: '..x...x...x...x.', 51: 'x.x.x.x.x.x.x.x.'}; S = {36: 'x.....x.x.....x.', 38: '....x.......x...', 46: 'x.o.x.o.x.o.x.o.'}
    bt += bat(1, {38: 'x..x..x.x..xx.xx', 36: 'x.......x.......'}, 0); so += mel('E2/4~', 0, vel=112); t = 4
    for k, s in enumerate(['r', 'A', 'A', 'B', 'A', 'n', 'B', 'A']):
        cs = doze; rif = [(t + i * 4 + j * .5, .42, acorde(c, 2)[0] - (12 if acorde(c, 2)[0] > 46 else 0) + p, 102 + (8 if j % 4 == 0 else 0), '') for i, c in enumerate(cs) for j, p in enumerate(RF)]
        bx += [(a, d, n - (12 if n >= 40 else 0) if n - 12 >= 28 else n, v, j) for a, d, n, v, j in rif]; ba += rif if s in 'rAn' else batida([c + '5' for c in cs], t, 'BBBBBBBB', .4, 88, 3, 40)
        if s == 'A': so += rapida(mel(A, t, vel=102))
        if s == 'B': so += rapida(mel(B, t, vel=98))
        if s == 'n': bt += bat(6, TOM, t) + bat(2, {38: 'xxxxxxxxxxxxxxxx'}, t + 24) + bat(3, P, t + 32) + virada(t + 44, 4)
        else: bt += bat(11, P if s == 'B' else S, t) + virada(t + 44, 4) + [(t, 2, 49, 112, '')]
        t += 48
    so += mel('E3+B3+E4+G#4+D5/6~', t, vel=116); bx += [(t, 5, 28, 116, '')]; bt += [(t, 3, 49, 122, ''), (t, .3, 36, 122, '')]
    return junta('', bpm, int(t / 4) + 1, {'solo': (so, 27, fx_solo(.45, 3.6), -15.5), 'base': (ba, 27, lambda x: rev(pan(amp(x, 5.0, 3), -.5), MOLA, .15), -19.5), 'baixo': (bx, 34, fx_baixo(2.4), -18), 'bat': (bt, 16, fx_bat(.14), -15.5)})
@faixa
def lua_cheia():
    bpm = 63; u = 1 / 3   # doze por oito
    A = 'E5/6~^ D5/1 C5/1 D5/1 E5/3~ | C5/6~^ B4/1 A4/1 B4/1 C5/3~ | A4/6~^ C5/3 F5/3~ | E5/2 D5/4~ B4/3 G4/3 | E5/6~^ G5/1 E5/1 D5/1 C5/3~ | A4/3^ C5/3 E5/6~ | F5/3^ E5/1 D5/1 C5/1 D5/6~ | C5/12~'
    B = 'A5/6~^ G5/3 F5/3 | G5/6~^ E5/3 C5/3 | F5/6~^ E5/3 D5/3 | E5/12~ | A5/6~^ C6/3 A5/3 | G5/6~^ E5/3 G5/3 | F#5/6~^ E5/3 D5/3 | G5/6~ F5/3 D5/3'
    cA = ['C', 'Am', 'F', 'G', 'C', 'Am', 'F', 'C']; cB = ['F', 'C', 'Dm', 'C', 'F', 'C', 'D7', 'G7']; so, vi, bx, bt, pd = [], [], [], [], []; t = 0.0; K = {36: 'x.....o.....', 37: '...x.....x..', 51: 'o.go.go.go.g'}
    for k, s in enumerate(['i', 'A', 'B', 'A', 'B', 'A']):
        cs = cA[:4] if s == 'i' else (cA if s == 'A' else cB)
        for i, c in enumerate(cs): v = voz(c, 48, 6); vi += [(t + i * 4 + j * u, 1.2, v[[0, 2, 3, 4, 5, 4, 1, 2, 3, 4, 5, 3][j]], 74 + (10 if j % 6 == 0 else 0), '') for j in range(12)]; r = acorde(c, 2)[0]; r -= 12 if r > 45 else 0; bx += [(t + i * 4, 1.7, r, 88, ''), (t + i * 4 + 2, 1.0, r + 7, 76, ''), (t + i * 4 + 3, .9, r + (4 if 'm' not in c else 3), 74, '')]
        if s != 'i': so += mel(A if s == 'A' else B, t, u, 84); bt += bat(len(cs), K, t, u); pd += pads(cs, t, 50)
        t += len(cs) * 4
    so += mel('E5/4~', t); vi += [(t + i * .1, 4, x, 70, '') for i, x in enumerate(voz('C', 48, 6))]
    return junta('', bpm, int(t / 4) + 1, {'solo': (so, 26, fx_solo(.75, 1.2, .25, .0, .25), -15), 'dedo': (vi, 27, lambda x: rev(tremolo(pan(amp(x, 1.1, 3), -.4), 4.2, .5), MOLA, .35), -21), 'baixo': (bx, 32, fx_baixo(1.0), -18), 'bat': (bt, 40, fx_bat(.2), -22), 'coro': (pd, 52, fx_ac(.1, .5), -28)})
@faixa
def caldo():
    bpm = 78; A = 'E5/1.5 D5/.5 C5/1 A4/1 | D5/1.5 C5/.5 A4/2 | C5/1 D5/.5 E5/.5 G5/1 E5/1 | D5/1 B4/1 G4/2 | A4/.5 C5/.5 E5/1 D5/1 C5/1 | F5/1.5 E5/.5 D5/2 | E5/.5 D5/.5 C5/1 B4/1 G4/1 | A4/4'
    cA = ['Am', 'Dm', 'Am', 'Em', 'Am', 'Dm', 'Em', 'Am']; cB = ['F', 'G', 'Am', 'Am', 'F', 'G', 'Em', 'Am']; B = 'C5/1 A4/1 C5/1 F5/1 | D5/1 B4/1 G4/2 | E5/2 A5/2 | G5/1 E5/3 | F5/1 E5/1 C5/2 | D5/1 E5/.5 D5/.5 B4/2 | G4/1 B4/1 E5/2 | A4/4'
    BX = {'Am': 'A1/1 r/.5 A1/.5 C2/.5 E2/.5 G2/.5 E2/.5', 'Dm': 'D2/1 r/.5 D2/.5 F2/.5 A2/.5 C3/.5 A2/.5', 'Em': 'E2/1 r/.5 E2/.5 G2/.5 B2/.5 D3/.5 B2/.5', 'F': 'F2/1 r/.5 F2/.5 A2/.5 C3/.5 A2/.5 F2/.5', 'G': 'G2/1 r/.5 G2/.5 B2/.5 D3/.5 B2/.5 G2/.5'}
    so, sk, og, bx, bt = [], [], [], [], []; t = 0.0; K = {36: '........x.......', 37: '........x.......', 42: 'x.o.x.ogx.o.x.og'}; K2 = {36: '........x.....g.', 38: '........x.......', 42: 'x.o.x.ogx.o.x.og', 46: '......o.........'}
    for k, s in enumerate(['i', 'A', 'B', 'A', 'd', 'B', 'A']):
        cs = cA if s in 'iAd' else cB; cs = cs[:4] if s == 'i' else cs
        for i, c in enumerate(cs):
            bx += mel(BX[c], t + i * 4, vel=104, leg=.85)
            for q in (1, 3): sk += [(t + i * 4 + q + z * .008, .16, x, 92, '') for z, x in enumerate([n + 12 for n in voz(c, 50, 4)])]
            if s != 'd': og += [(t + i * 4 + q * .5 + .25 * (q % 2 == 1) * 0, .20, x, 70 + (12 if q % 2 else 0), '') for q in (1, 2, 3, 5, 6, 7) for x in acorde(c, 4)[1]]
        bt += bat(len(cs), K if s != 'B' else K2, t)
        if s in 'AB': so += mel(A if s == 'A' else B, t, vel=86)
        t += len(cs) * 4
    so += mel('A4/4', t); bx += [(t, 3, 33, 100, '')]; bt += [(t, 2, 49, 90, '')]
    return junta('', bpm, int(t / 4) + 1, {'solo': (so, 22, lambda x: eco(rev(pan(fil(x.mean(0), 'low', 5200), .12), PLACA, .3), 60 / bpm * .75, .5, .4), -17), 'skank': (sk, 27, lambda x: eco(rev(pan(amp(x, 1.4, 7), -.45), MOLA, .3), 60 / bpm * .75, .35, .25), -20), 'orgao': (og, 16, lambda x: rev(pan(fil(x.mean(0), 'low', 2600), .45), PLACA, .15), -24), 'baixo': (bx, 33, lambda x: pan(np.tanh(fil(x.mean(0) / np.abs(x).max(), 'low', 900) * 1.4), 0), -14.5), 'bat': (bt, 0, fx_bat(.2), -18)})
if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for k, f in F.items():
        if len(sys.argv) > 2 and k not in sys.argv[2:]: continue
        rng = np.random.default_rng(3); y = f(); subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'f32le', '-ar', str(R), '-ac', '2', '-i', '-', '-c:a', 'libvorbis', '-q:a', '5', f'{out}/{k}.ogg'], input=y.T.astype('<f4').tobytes(), check=True); print(k, round(y.shape[1] / R, 1), 's  pico', round(np.abs(y).max(), 2), ' rms', round(20 * np.log10(np.sqrt((y ** 2).mean())), 1), flush=True)
