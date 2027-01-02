#!/usr/bin/env python3
"""A torcida do octógono, montada com gravações de torcida de verdade (4.63).

Todas as gravações são CC0 (domínio público), do Freesound. A lista, com autor e endereço, está em assets/audio/FONTES.md e em
FONTES, aqui embaixo. Elas não ficam no repositório: `--baixa` traz de novo.

    python3 tools/audio/gera_torcida.py --baixa                # traz as gravações para /tmp/cagepulse_torcida
    python3 tools/audio/gera_torcida.py                        # monta tudo em assets/audio/luta
    python3 tools/audio/gera_torcida.py --so=lacos,uuuh        # ou grito, explode, suspense, voz, aplauso, vaia, palmas
    (o coro "Uh, vai morrer!" tem o seu: tools/audio/gera_coro.py)

Cada reação é uma tomada inteira de arena, com o ataque alinhado, mais uma segunda gravação por trás para encher os dois lados.
Os laços somam três ou quatro trechos longos nivelados, sem momento que se destaque: um grito alto voltaria igual a cada volta.
"""
import argparse, os, re, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfilt, sosfiltfilt, resample_poly, fftconvolve

SR = 44100
PASTA = "/tmp/cagepulse_torcida"
SAIDA = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "luta")

# número no Freesound: (autor, o que é)
FONTES = {
    141704: ("felix.blume", "lucha libre no México, torcida gritando e assobiando"),
    438404: ("craigsmith", "torcida gritando numa luta"),
    706497: ("SEF7", "ambiente de arena de hóquei"),
    461254: ("Kinoton", "burburinho de ginásio"),
    486214: ("craigsmith", "evento esportivo, gritos constantes"),
    264291: ("joedeshon", "torcida de basquete"),
    611816: ("felix.blume", "futebol no Brasil, gol e gritos"),
    829455: ("itmightgetloud", "gol no estádio"),
    324897: ("deleted_user_2104797", "grupo sentindo a pancada"),
    528799: ("D.jones", "futebol, reação ao gol"),
    241630: ("felix.blume", "multidão gritando gol, México"),
    324756: ("FlatHill", "torcida de esporte, vários momentos"),
    353418: ("ckater", "futebol numa arena grande"),
    268932: ("icmusic", "reação no hóquei no gelo"),
    161996: ("producerdan", "pancada na tabela e a torcida do hóquei"),
    577098: ("TRP", "indignação e vaia no hóquei"),
    619065: ("mrrap4food", "torcidas de futebol"),
    706732: ("SEF7", "aplauso antes do jogo, hóquei"),
    130568: ("benfree", "multidão rugindo"),
    397434: ("FoolBoyMedia", "multidão comemorando"),
    397435: ("FoolBoyMedia", "multidão comemorando, tomada 2"),
    678541: ("mglennsound", "multidão comemorando"),
    678540: ("mglennsound", "multidão vaiando"),
    678539: ("mglennsound", "multidão vaiando, tomada 1"),
    504621: ("NeoSpica", "multidão vaiando"),
    557189: ("Julien_Matthey", "vaia em ginásio"),
    264378: ("HowardV", "vaia"),
    160493: ("Bansemer", "aplauso de multidão"),
    480689: ("craigsmith", "aplauso e assobios"),
    885693: ("lunaphilip77", "aplauso e gritos em casa grande"),
    488472: ("IENBA", "reações de grupo pequeno"),
    187673: ("ondrosik", "aplauso e assobio"),
}

# Graves que não são da torcida (pancada na tabela, surdo, caixa de som do ginásio): saem antes de tudo.
CORTA = {161996: 300, 611816: 210, 268932: 190, 706497: 120, 353418: 170, 577098: 110}

_cache = {}


def baixa():
    os.makedirs(PASTA, exist_ok=True)
    for i, (autor, _) in FONTES.items():
        alvo = f"{PASTA}/{i}.ogg"
        if os.path.exists(alvo):
            continue
        pagina = subprocess.run(["curl", "-sL", "-m", "40", "-A", "Mozilla/5.0", f"https://freesound.org/s/{i}/"], capture_output=True, text=True).stdout
        if "publicdomain/zero" not in pagina:
            print(i, autor, "a página não diz CC0: não baixei")
            continue
        url = re.search(r'data-ogg="([^"]*)"', pagina).group(1).replace("-lq.", "-hq.")
        subprocess.run(["curl", "-sL", "-m", "90", "-A", "Mozilla/5.0", "-o", alvo, url], check=True)
        print(i, autor, os.path.getsize(alvo) // 1024, "KB")


def le(i):
    if i not in _cache:
        raw = subprocess.run(["ffmpeg", "-v", "error", "-t", "420", "-i", f"{PASTA}/{i}.ogg", "-ac", "2", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, np.float32).reshape(-1, 2).T.astype(np.float64)
        _cache[i] = passa(x, CORTA.get(i, 75), "high", 3)
    return _cache[i]


def passa(x, f, tipo, ordem=2):
    return sosfiltfilt(butter(ordem, f, tipo, fs=SR, output="sos"), x, axis=-1)


def db(v):
    return 10.0 ** (v / 20.0)


def conv(x, k, modo):
    return np.maximum(fftconvolve(x, k, modo), 0.0)


def rms(x):
    return float(np.sqrt(np.mean(x ** 2)) + 1e-12)


def trecho(i, a, dur, tom=1.0):
    """Pedaço da gravação; `tom` muda altura e velocidade juntos, como fita."""
    x = le(i)
    n = int((dur * tom + 0.1) * SR)
    p = x[:, int(a * SR):int(a * SR) + n]
    if p.shape[1] < n:
        p = np.pad(p, ((0, 0), (0, n - p.shape[1])))
    if abs(tom - 1.0) > 1e-3:
        p = resample_poly(p, 1000, int(round(1000 * tom)), axis=-1)
    return p[:, :int(dur * SR)]


def largo(x, k=0.35, semente=1):
    """Gravação quase mono abre para os lados: o lateral é a própria cena, atrasada e sem grave."""
    m, s = (x[0] + x[1]) * 0.5, (x[0] - x[1]) * 0.5
    if rms(s) > 0.45 * rms(m):
        return x
    r = np.random.default_rng(semente)
    ir = np.zeros(int(0.055 * SR))
    for _ in range(26):
        ir[r.integers(int(0.006 * SR), len(ir))] = r.choice([-1, 1]) * r.uniform(0.3, 1.0)
    lado = passa(fftconvolve(m, ir)[:len(m)], 260, "high")
    s = s + lado / rms(lado) * rms(m) * k
    return np.stack([m + s, m - s])


def nivela(x, alvo=0.1, janela=1.2, piso=-16.0, teto=14.0):
    """Mesa de som: segura o que salta e levanta o que some, devagar."""
    n = int(janela * SR)
    e = conv(np.mean(x ** 2, axis=0), np.hanning(n) / np.hanning(n).sum(), "same")
    g = np.clip(20 * np.log10(alvo / np.sqrt(e + 1e-12)), piso, teto)
    return x * db(g)


def amansa(x, folga=7.0, janela=0.12):
    """Um grito isolado no microfone não pode voltar a cada volta do laço: acima de `folga` dB da média ele é contido, por faixa."""
    saida = np.zeros_like(x)
    cortes = [0, 500, 1100, 2200, 4500, SR / 2]
    for a, b in zip(cortes[:-1], cortes[1:]):
        f = x if a == 0 else passa(x, a, "high")
        f = f if b >= SR / 2 else passa(f, b, "low")
        n, m = int(janela * SR), int(4.0 * SR)
        p = np.mean(f ** 2, axis=0)
        curto = np.sqrt(conv(p, np.hanning(n) / np.hanning(n).sum(), "same") + 1e-12)
        longo = np.sqrt(conv(np.pad(p, m, mode="reflect"), np.ones(m) / m, "same")[m:-m] + 1e-12)
        passou = np.maximum(0.0, 20 * np.log10(curto / longo) - folga * 0.5)
        saida += f * db(-passou * 0.72)
    return saida


# Cor de uma arena cheia ouvida do lado da grade: médias fortes, corpo nos graves e ar nas palmas (dB por faixa, soma livre).
FAIXAS = [(75, 160), (160, 320), (320, 640), (640, 1250), (1250, 2500), (2500, 5000), (5000, 10000), (10000, 17000)]
CASA = np.array([-15.0, -9.0, -3.5, -1.0, -3.0, -9.5, -17.0, -27.0])
GRITO = np.array([-17.0, -10.0, -3.0, 0.0, -2.0, -8.0, -16.0, -27.0])


def cor(x, alvo=CASA, quanto=0.6, limite=8.0):
    """Aproxima a cor da gravação da cor da arena, sem passar de `limite` dB por faixa."""
    X = np.fft.rfft(x, axis=-1)
    f = np.fft.rfftfreq(x.shape[-1], 1 / SR)
    P = np.sum(np.abs(X) ** 2, axis=0)
    tem = np.array([10 * np.log10(P[(f >= a) & (f < b)].sum() + 1e-12) for a, b in FAIXAS])
    falta = (alvo - alvo.max()) - (tem - tem.max())
    falta = np.clip((falta - np.average(falta, weights=10 ** (alvo / 10))) * quanto, -limite, limite)
    meio = np.log([np.sqrt(a * b) for a, b in FAIXAS])
    return np.fft.irfft(X * db(np.interp(np.log(np.maximum(f, 20)), meio, falta)), x.shape[-1], axis=-1)


def sala(x, dur=1.5, molhado=0.22, semente=3):
    """Cauda de arena: ruído que perde o agudo primeiro. Junta gravações feitas em lugares diferentes."""
    r = np.random.default_rng(semente)
    n = int(dur * SR)
    t = np.arange(n) / SR
    out = []
    for c in range(2):
        ir = np.zeros(n)
        for a, b, t60 in [(120, 600, dur), (600, 2200, dur * 0.8), (2200, 7000, dur * 0.45)]:
            ruido = passa(passa(r.standard_normal(n), a, "high"), b, "low")
            ir += ruido * np.exp(-6.9 * t / t60)
        ir[:int(0.018 * SR)] = 0
        ir /= np.sqrt(np.sum(ir ** 2))
        out.append(fftconvolve(x[c], ir)[:x.shape[1]])
    y = np.stack(out)
    return x * (1 - molhado * 0.4) + y * molhado


def rampa(x, entra, sai):
    n = x.shape[1]
    g = np.ones(n)
    a, b = max(1, int(entra * SR)), max(1, int(sai * SR))
    g[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    g[-b:] *= np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x * g


def teto(x, pico=-1.0):
    """Limitador com olhar à frente de 4 ms: a onda não é cortada."""
    lim = db(pico)
    p = np.max(np.abs(x), axis=0)
    n = int(0.004 * SR)
    from scipy.ndimage import maximum_filter1d, uniform_filter1d
    g = np.minimum(1.0, lim / np.maximum(maximum_filter1d(p, 2 * n + 1), 1e-9))
    return np.clip(x * uniform_filter1d(g, n), -lim, lim)


def sonoridade(x):
    r = subprocess.run(["ffmpeg", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-af", "ebur128", "-f", "null", "-"],
        input=x.T.astype(np.float32).tobytes(), capture_output=True).stderr.decode()
    return float(r.split("I:")[-1].split("LUFS")[0])


def grava(nome, x, alvo, q=4):
    """Fica com a sonoridade (LUFS) que o arquivo antigo tinha: a mistura do jogo não muda."""
    x = x / np.abs(x).max() * 0.5
    x = teto(x * db(alvo - sonoridade(x)))
    os.makedirs(ARGS.saida, exist_ok=True)
    f = f"{ARGS.saida}/{nome}.ogg"
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "2", "-i", "-", "-c:a", "libvorbis", "-q:a", str(q), f],
        input=x.T.astype(np.float32).tobytes(), check=True)
    lv = np.sqrt(conv(np.mean(x ** 2, axis=0), np.ones(SR // 2) / (SR // 2), "valid")[::SR // 10])
    print(f"{nome:22s} {x.shape[1] / SR:5.1f} s  {alvo:6.1f} LUFS  pico {20 * np.log10(np.abs(x).max()):5.1f}  salto {20 * np.log10(lv.max() / np.median(lv)):4.1f} dB  {os.path.getsize(f) // 1024} KB", flush=True)


# --- Laços ------------------------------------------------------------------------------------

LACO = 48.0
# nome: (volume, cor, [camadas], onde cada camada é uma lista de (gravação, começo, duração, tom) e o ganho em dB)
LACOS = {
    "torcida_calma": (-25.6, CASA, [
        ([(706497, 0.5, 39, 1.0), (706497, 41.5, 12, 1.0)], 0.0),
        ([(461254, 2, 50, 1.0)], -1.5),
        ([(141704, 74.5, 13, 0.97), (141704, 17.5, 6.5, 0.97), (141704, 40, 12.5, 0.95), (141704, 102, 11, 1.0), (141704, 25.5, 8.0, 0.95)], -3.0),
        ([(264291, 154, 38, 1.0), (264291, 222, 20, 1.0)], -4.0),
    ]),
    "torcida_viva": (-21.7, CASA, [
        ([(438404, 4, 50, 1.0)], 0.0),
        ([(141704, 27, 26, 1.0), (141704, 56, 30, 1.0)], 0.0),
        ([(486214, 2, 24, 1.0), (486214, 3, 25, 0.95)], -2.0),
        ([(706497, 3, 50, 0.96)], -3.0),
        ([(324756, 13, 17, 1.0), (353418, 24, 17, 1.0), (268932, 133, 18, 1.0)], -2.0),
    ]),
    "torcida_quente": (-18.4, GRITO, [
        ([(611816, 3, 18, 1.0), (611816, 88, 24, 1.0), (241630, 4, 10, 1.0)], 0.0),
        ([(829455, 1.5, 9, 1.0), (528799, 7, 22, 1.0), (829455, 17, 9, 0.98), (829455, 39, 11, 1.0)], 0.0),
        ([(130568, 0.5, 18, 1.0), (397434, 1, 17, 1.0), (397435, 2, 17, 0.97)], -3.0),
        ([(438404, 20, 30, 1.03), (678541, 1, 22, 1.0)], -4.0),
    ]),
}


def camada(partes, n):
    """Emenda os trechos em roda, com 1,6 s de cruzamento, até fechar o laço."""
    cruza = int(1.6 * SR)
    pedacos = []
    total = 0
    k = 0
    while total < n:
        i, a, d, tom = partes[k % len(partes)]
        p = amansa(nivela(largo(trecho(i, a, d, tom), semente=i % 97)))
        pedacos.append(p)
        total += p.shape[1] - cruza
        k += 1
    saida = np.zeros((2, n + cruza))
    at = 0
    for p in pedacos:
        m = min(p.shape[1], n + cruza - at)
        if m <= cruza:
            break
        p = p[:, :m] * 1.0
        r = np.sin(np.linspace(0, np.pi / 2, cruza))
        p[:, :cruza] *= r
        p[:, -cruza:] *= r[::-1]
        saida[:, at:at + m] += p
        at += m - cruza
    fecha = saida[:, :n]
    fecha[:, :cruza] += saida[:, n:n + cruza]
    return fecha


def lacos():
    n = int(LACO * SR)
    for nome, (vol, c, camadas) in LACOS.items():
        x = np.zeros((2, n))
        for q, (partes, g) in enumerate(camadas):
            y = camada(partes, n)
            y = np.roll(y, int(q * 11.3 * SR) % n, axis=1)
            if q % 2:
                y = y[::-1]
            x += y / rms(y) * db(g)
        # Filtro e sala em roda: dá três voltas e fica com a do meio.
        y = np.concatenate([x[:, -4 * SR:], x, x[:, :4 * SR]], axis=1)
        y = sala(cor(y, c), 1.6, 0.25)
        y = nivela(y, 0.1, 2.5, -3.0, 3.0)
        grava(nome, y[:, 4 * SR:4 * SR + n], vol, 5)


# --- Reações ----------------------------------------------------------------------------------

# nome: (volume, cor, entra, sai, [tomadas]); tomada = (duração, [(gravação, começo, tom, ganho, atraso)])
REACOES = {
    "torcida_uuuh": (-19.0, GRITO, 0.03, 1.1, [
        (3.2, [(577098, 1.9, 1.0, 0, 0.0), (161996, 5.35, 1.0, -5, 0.0)]),
        (3.0, [(161996, 5.3, 1.0, 0, 0.0), (619065, 54.9, 1.0, -7, 0.06)]),
        (3.2, [(577098, 11.25, 1.0, 0, 0.0), (161996, 5.4, 0.94, -5, 0.05)]),
        (3.0, [(619065, 52.1, 1.0, 0, 0.0), (577098, 2.0, 0.95, -4, 0.08)]),
        (3.0, [(577098, 11.3, 0.93, 0, 0.0), (324897, 6.55, 1.0, -7, 0.04)]),
        (3.0, [(324897, 1.0, 1.0, -3, 0.0), (577098, 1.9, 1.06, 0, 0.0)]),
        (3.2, [(619065, 76.9, 1.0, 0, 0.0), (577098, 11.2, 1.05, -3, 0.0)]),
    ]),
    "torcida_grito": (-15.4, GRITO, 0.04, 1.4, [
        (4.4, [(324756, 5.1, 1.0, 0, 0.0), (397434, 1.2, 1.0, -6, 0.1)]),
        (4.6, [(268932, 20.0, 1.0, 0, 0.0), (141704, 24.8, 1.0, -7, 0.05)]),
        (4.8, [(268932, 176.2, 1.0, 0, 0.0), (397435, 1.6, 1.0, -7, 0.1)]),
        (4.4, [(141704, 54.6, 1.0, 0, 0.0), (324756, 92.8, 1.0, -4, 0.08)]),
        (4.6, [(268932, 125.6, 1.0, 0, 0.0), (141704, 121.0, 1.0, -5, 0.05)]),
        (4.8, [(324756, 92.7, 1.0, 0, 0.0), (397434, 3.0, 0.97, -6, 0.1)]),
        (4.4, [(268932, 25.8, 1.0, 0, 0.0), (141704, 113.3, 1.0, -3, 0.05)]),
    ]),
    "torcida_explode": (-13.9, GRITO, 0.03, 3.4, [
        (9.5, [(611816, 85.95, 1.0, 0, 0.0), (397434, 1.0, 1.0, -7, 0.3)]),
        (9.5, [(829455, 15.0, 1.0, 0, 0.0), (130568, 0.4, 1.0, -6, 0.2)]),
        (9.5, [(829455, 37.6, 1.0, 0, 0.0), (611816, 86.1, 0.96, -4, 0.1)]),
        (9.0, [(829455, 0.9, 1.0, 0, 0.0), (241630, 0.2, 1.0, -5, 0.2)]),
        (9.5, [(528799, 3.6, 1.0, 0, 0.0), (397435, 1.5, 1.0, -6, 0.3)]),
    ]),
    "torcida_suspense": (-19.0, GRITO, 1.4, 1.2, [
        (4.8, [(829455, 58.2, 1.0, 0, 0.0), (438404, 30.0, 1.04, -6, 0.0)]),
        (4.8, [(141704, 61.3, 1.0, 0, 0.0), (438404, 12.0, 0.97, -3, 0.0)]),
        (4.6, [(829455, 58.5, 0.94, 0, 0.0), (141704, 94.0, 1.0, -4, 0.0)]),
    ]),
    "aplauso": (-15.5, CASA, 0.35, 2.0, [
        (7.0, [(480689, 0.3, 1.0, 0, 0.0), (160493, 4.0, 1.0, -7, 0.2)]),
        (7.5, [(706732, 2.6, 1.0, 0, 0.0), (480689, 16.0, 1.0, -2, 0.1)]),
        (7.0, [(885693, 4.0, 1.0, 0, 0.0), (160493, 30.0, 1.0, -6, 0.2)]),
        (7.5, [(480689, 50.0, 1.0, 0, 0.0), (397435, 9.0, 1.0, -5, 0.1)]),
    ]),
    "vaia": (-20.3, CASA, 0.35, 1.8, [
        (5.5, [(678540, 2.0, 1.0, 0, 0.0), (577098, 17.6, 1.0, -2, 0.1)]),
        (5.5, [(504621, 14.0, 1.0, 0, 0.0), (557189, 3.0, 1.0, -3, 0.2)]),
        (5.5, [(678539, 9.0, 1.0, 0, 0.0), (264378, 5.0, 1.0, -5, 0.1)]),
        (5.5, [(577098, 17.4, 1.0, 0, 0.0), (504621, 30.0, 0.97, -3, 0.2)]),
    ]),
}


def reacoes(quais):
    for nome, (vol, c, entra, sai, tomadas) in REACOES.items():
        if nome.replace("torcida_", "") not in quais:
            continue
        for k, (dur, partes) in enumerate(tomadas):
            n = int(dur * SR)
            x = np.zeros((2, n))
            for q, (i, a, tom, g, atraso) in enumerate(partes):
                y = largo(trecho(i, a, dur, tom), semente=i % 97 + q)
                y = cor(y, c, 0.55)
                y = y / np.sqrt(np.sort(np.mean(y ** 2, axis=0))[-n // 3:].mean()) * db(g)
                if q % 2:
                    y = y[::-1]
                d = int(atraso * SR)
                x[:, d:] += y[:, :n - d]
            x = sala(x, 1.5, 0.28, 5 + k)
            grava(f"{nome}_{k + 1}", rampa(x, entra, sai), vol)


# --- Gente solta ------------------------------------------------------------------------------

# Gritos, assobios e palmas de quem está perto do microfone. (duração, gravação, começo, ganho)
VOZES = [(1.9, 488472, 6.45), (1.7, 488472, 12.5), (1.6, 488472, 14.7), (1.7, 488472, 17.2), (2.2, 488472, 26.0), (1.9, 488472, 28.7), (2.3, 141704, 8.6),
    (2.2, 141704, 131.8), (2.4, 264291, 68.0), (2.2, 264291, 96.0), (2.4, 264291, 101.8), (2.2, 264291, 115.4), (3.0, 187673, 2.0), (2.2, 141704, 15.9)]


def vozes():
    fundo = le(706497)
    for k, (dur, i, a) in enumerate(VOZES):
        n = int(dur * SR)
        y = largo(trecho(i, a, dur), 0.25, semente=k)
        y = cor(y, CASA, 0.4)
        # Uns metros para trás: menos agudo, mais sala.
        y = sala(passa(y, 5200, "low", 1), 1.3, 0.5, 9 + k)
        y = y / rms(y) + fundo[:, (k * 3 + 2) * SR:(k * 3 + 2) * SR + n] / rms(fundo) * db(-15)
        grava(f"torcida_voz_{k + 1}", rampa(y, 0.05, 0.7), -22.0)


# --- Palmas em coro ---------------------------------------------------------------------------

def palmas():
    """A casa batendo palma junto: cada batida é um pedaço curto de aplauso de verdade, e o compasso vai apertando."""
    for k, (batidas, de, ate) in enumerate([(19, 0.62, 0.44), (16, 0.58, 0.50)]):
        r = np.random.default_rng(60 + k)
        onde = np.cumsum(np.linspace(de, ate, batidas)) + 0.1
        n = int((onde[-1] + 1.6) * SR)
        x = np.zeros((2, n))
        for c, at in enumerate(onde):
            forca = min(1.0, 0.25 + 0.14 * c) * (1.0 if c < batidas - 4 else 0.8 - 0.16 * (c - batidas + 4))
            for fonte in (160493, 480689, 885693):
                for _ in range(3):
                    m = int(0.16 * SR)
                    a = r.uniform(2, 55 if fonte != 885693 else 15)
                    g = np.exp(-np.arange(m) / SR / 0.030) * np.minimum(1, np.arange(m) / (0.004 * SR))
                    p = passa(le(fonte)[:, int(a * SR):int(a * SR) + m], 500, "high") * g
                    i = int((at + r.normal(0, 0.020)) * SR)
                    x[:, i:i + m] += p / (rms(p) + 1e-9) * forca
        casa = nivela(largo(trecho(141704, 102 + 2 * k, n / SR)))
        y = sala(cor(x, CASA, 0.5), 1.5, 0.45, 40 + k)
        grava(f"torcida_canto_{k + 1}", rampa(y / rms(y) + casa / rms(casa) * db(-8), 0.4, 1.6), -22.8)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--baixa", action="store_true")
    ap.add_argument("--so", default="lacos,uuuh,grito,explode,suspense,aplauso,vaia,voz,palmas")
    ap.add_argument("--saida", default=SAIDA)
    ap.add_argument("--fontes", default=PASTA)
    ARGS = ap.parse_args()
    PASTA = ARGS.fontes
    if ARGS.baixa:
        baixa()
        sys.exit()
    quais = ARGS.so.split(",")
    if "lacos" in quais:
        lacos()
    reacoes(quais)
    if "voz" in quais:
        vozes()
    if "palmas" in quais:
        palmas()
