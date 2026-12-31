"""Sons da luta, da torcida e da interface, feitos por conta (sem amostras de terceiros).

Pedido da dona: "Sons de luta precisam ser muito semelhantes a uma luta de verdade de MMA". O que se
ouve numa transmissão de MMA e virou som aqui:
  - o golpe que entra: estalo de contato, o tapa da luva (ou da canela) na pele e o peso do corpo,
    com variações para o mesmo golpe não soar igual duas vezes (jab, soco forte, soco no corpo,
    chute na coxa, no corpo e na cabeça, joelhada, cotovelada, golpe por cima no chão);
  - o golpe defendido (luva, braço, canela, desvio) e o golpe no vento;
  - o sopro de quem bate ("tss", "shh"), de homem e de mulher;
  - a queda na lona, o corpo nocauteado caindo, o atrito da grade, os pés na lona, a batida de
    quem desiste;
  - o sino do round (três batidas), a batida de madeira dos 10 segundos;
  - a torcida: o burburinho da arena em dois níveis (calma e viva, em laço), o "uuuh" do golpe
    grande, o grito do knockdown, a explosão do nocaute, aplausos e vaia;
  - os toques da interface com cara de noite de luta (luva, sino, chicote de ar).

DESDE A 4.25: os golpes, as quedas, os sinos e a torcida saem de tools/audio/gera_luta.py, que usa
este arquivo como base e põe camadas gravadas por cima. Rodar este script sozinho devolve os sons
antigos por cima dos novos: ele só roda com --antigo. A interface (--so=ui) segue aqui.

Uso: python3 tools/gera_sons_mma.py [--so=golpes|contato|luta|torcida|ui] (na pasta noite-de-luta).
Saída: assets/audio/luta/ (luta e torcida) e assets/audio/efeitos/ (interface). Imprime pico,
sonoridade (LUFS) e centro do espectro de cada arquivo. --so=contato exclui sinos e torcida.
"""
import os
import sys

import numpy as np
from scipy.signal import fftconvolve

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from som_base import (SR, Rng, bp, burst, click, env_adsr, env_exp, fade, hp, k_loudness, lp, match_bands, mix,  # noqa: E402
                      modal, n_of, normalize, peak_bp, pink, place, polyblep_saw, report,
                      reverb, room_ir, save_ogg, save_wav, sine_sweep, soft_clip, sweep_bp, t_of, trim_tail)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT_LUTA = os.path.join(ROOT, "assets", "audio", "luta")
OUT_UI = os.path.join(ROOT, "assets", "audio", "efeitos")

# Sonoridade-alvo de cada família (LUFS de curto prazo do arquivo inteiro). A mistura final no jogo
# ainda passa pelo volume de cada chamada; aqui só deixa as famílias coerentes entre si.
TARGET = {"leve": -20.0, "sopro": -29.0, "vento": -30.0,
          "lona": -16.0, "grade": -23.0, "passo": -27.5, "sino": -18.0, "madeira": -18.0}


def level(x, lufs, peak=0.97):
    """Ajusta a sonoridade sem passar do pico."""
    cur = k_loudness(x)
    y = x * 10 ** ((lufs - cur) / 20)
    m = np.max(np.abs(y))
    if m > peak:
        # Golpe é pico curto: se passar, baixa tudo junto (sem esmagar o estalo).
        y = y * (peak / m)
    return y


def hall_ir(seed=902):
    return room_ir(Rng(seed), rt60=2.1, pre=0.03, damp=3800.0, early=12)


# --- Golpes ------------------------------------------------------------------------------------

# Quantidade, pressão (Hz), acomodação (ms), borda do tapa (Hz), distribuição
# aproximada de energia em quatro bandas e teto de pico da tomada. A ponta da
# luva fecha antes da espuma, a canela varre uma área maior da pele e o tronco
# cede por mais tempo. As bandas orientam o balanço e deixam variar as tomadas.
CONTACTS = {
    "golpe_jab":     (5, 179, 21, 5300, (25, 31, 36, 8), 0.76),
    "golpe_forte":   (5, 133, 33, 4200, (41, 31, 23, 5), 0.89),
    "golpe_corpo":   (4, 106, 39, 2500, (55, 30, 14, 1), 0.83),
    "chute_perna":   (5, 155, 28, 7100, (26, 19, 42, 13), 0.92),
    "chute_corpo":   (4, 106, 46, 4400, (44, 27, 24, 5), 0.94),
    "chute_cabeca":  (3, 130, 35, 6100, (38, 28, 26, 8), 0.93),
    "joelhada":      (3, 101, 43, 2100, (57, 33, 9, 1), 0.86),
    "cotovelada":    (3, 170, 21, 5800, (24, 29, 37, 10), 0.83),
    "gnp":           (4, 128, 26, 4100, (41, 37, 19, 3), 0.82),
    "defesa_luva":   (4, 196, 17, 2150, (25, 44, 28, 3), 0.63),
    "defesa_braco":  (3, 150, 21, 3950, (29, 33, 32, 6), 0.71),
    "defesa_canela": (3, 194, 16, 5100, (21, 28, 42, 9), 0.76),
    "resvala":       (4, 228, 14, 6500, (5, 25, 53, 17), 0.55),
}


def pressure(hz, release=1.45):
    """Uma compressão assimétrica seguida de alívio, sem oscilador ou nota sustentada."""
    t = t_of(0.046)
    u = (t * hz - 0.48) * np.pi
    u = np.where(u > 0, u / release, u)
    return (1.0 - 2.0 * u ** 2) * np.exp(-u ** 2)


def rub(rng, duration, low, high, grains):
    """Atrito descontínuo. O contato prende e solta à medida que a velocidade cai."""
    t = t_of(duration)
    u = t / t[-1]
    slip = (1 - np.exp(-u * 14)) * (1 - u) ** 1.35
    raw = rng.n(len(t))
    x = bp(raw, low, high) * (1 - u) + bp(raw, low, high * 0.52) * u
    envelope = np.full(len(t), 0.24)
    for _ in range(grains):
        center = rng.u(0.02, 0.88)
        width = rng.u(0.012, 0.070) * (1 + center)
        envelope += rng.u(0.25, 1.0) * np.exp(-((u - center) / width) ** 2)
    return normalize(x * slip * envelope, 1.0)


def damp(x):
    """Abaixa picos estreitos nos médios e graves sem realçar vales nem fechar um laço."""
    n = SR // 4 if len(x) < SR // 4 else SR
    step = SR / n
    spectrum = np.fft.rfft(x, n)
    power = np.abs(spectrum) ** 2

    def average(width_hz):
        width = int(width_hz // step) | 1
        return np.convolve(power, np.ones(width) / width, "same")

    gain = np.minimum(1, np.sqrt(1.89 * average(230) / (average(30) + 1e-15)))
    gain[int(2400 / step):] = 1
    return np.fft.irfft(spectrum * gain, n)[:len(x)]


def ringside(rng, x, amount):
    """Primeiras reflexões difusas. Pequenos percursos pela lona e arquibancada
    têm atrasos e polaridades distintos. A cauda perde os agudos primeiro.
    A resposta fica no arquivo e dispensa reverberação em tempo real no celular.
    """
    ir = np.zeros(n_of(0.122))
    for at, end, count, weight in [(0.006, 0.018, 9, 0.57), (0.018, 0.055, 43, 0.83), (0.055, 0.122, 127, 0.48)]:
        indices = rng.g.integers(n_of(at), n_of(end), count)
        np.add.at(ir, indices, weight * rng.n(count) / np.sqrt(count))
    early = fftconvolve(x, ir)[:len(x)]
    u = np.clip(t_of(len(x) / SR) / 0.126, 0, 1)
    room = lp(early, 3800) * (1 - u) + lp(early, 1370) * u
    return x + room * (amount * np.linalg.norm(x) / (np.linalg.norm(room) + 1e-9))


def slap(rng, width, edge, leather):
    """Fechamento em pequenas áreas irregulares, com uma frente dominante.
    A frequência de corte cai à medida que o tecido absorve o movimento.
    """
    x = np.zeros(n_of(0.067))
    focus = rng.u(0.08, 0.43)
    for _ in range(rng.i(9, 15)):
        pos = rng.u(0, 1)
        center = np.exp(-((pos - focus) / 0.27) ** 2)
        tau = rng.u(0.0010, 0.0033) * (1.0 + 0.42 * pos)
        attack = 0.00043 if leather else 0.00014
        slap_noise = burst(rng, 0.024, 730, edge * (1.25 - 0.48 * pos), tau, attack)
        place(x, (0.22 + center) * slap_noise, width * pos)
    # Desprendimento de pequenas dobras de pele, curto e sem série periódica.
    for _ in range(rng.i(3, 8)):
        place(x, rng.u(0.09, 0.34) * pressure(rng.u(1150, edge), 1.16), rng.u(0.0006, width * 1.9))
    return normalize(x, 1.0)


def compress(rng, hz, tau):
    """A pressão inicial desloca a superfície. Porções vizinhas cedem depois,
    com amortecimento mais lento nos tecidos fundos.
    """
    x = np.zeros(n_of(0.184))
    place(x, pressure(hz, rng.u(1.15, 1.71)), rng.u(0.0003, 0.0011))
    for _ in range(5):
        place(x, rng.u(0.16, 0.39) * pressure(hz * rng.u(0.82, 2.9), rng.u(1.2, 1.76)),
              rng.u(0.001, tau * 0.61))
    place(x, 0.92 * burst(rng, 0.157, 65, 460, tau, 0.005), rng.u(0.004, 0.008))
    place(x, 0.72 * burst(rng, 0.133, 236, 1080, tau * 0.68, 0.002), 0.002)
    return x


def compact(rng, hz, tau, glove, body):
    """O ar sai sob a luva, a superfície cede e a massa deslocada se acomoda.
    A maior parte da pressão está no primeiro ciclo. Não há oscilador nem
    repiques discretos com a mesma frequência no fim do som.
    """
    x = np.zeros(n_of(0.16))
    pulse = pressure(hz, rng.u(1.17, 1.49))
    place(x, pulse, 0.0013)
    # Bordas de contato em oposição. Uma frente arredondada e assimétrica
    # mantém o impacto audível em aparelhos que pouco reproduzem abaixo de 180 Hz.
    rim = pressure(hz * rng.u(2.37, 3.62), 1.12)
    place(x, -0.51 * rim, rng.u(0.0014, 0.003))
    base = burst(rng, 0.15, 65, 480 if body else 635, tau * 0.76, 0.0025)
    place(x, normalize(base, 0.72), 0.0028)
    bulk = burst(rng, 0.103, 183, 960 if glove else 1350, tau * 0.48, 0.0015)
    place(x, normalize(bulk, 0.82), 0.0006)
    return x


def contact(rng, name, hz, ms, edge, bands, peak):
    """Transiente, pressão e arrasto com curvas próprias em cada superfície."""
    hz *= rng.u(0.91, 1.09)
    tau = ms * 0.001 * rng.u(0.89, 1.10)
    edge *= rng.u(0.88, 1.13)
    kick = name.startswith("chute")
    guard = name.startswith("defesa")
    glove = name.startswith("golpe") or name in ("gnp", "defesa_luva")
    body = name in ("golpe_corpo", "chute_corpo", "joelhada")
    width = rng.u(0.005, 0.009) if kick else rng.u(0.002, 0.004) if glove else rng.u(0.001, 0.003)
    x = np.zeros(n_of(0.231))
    if name == "resvala":
        place(x, rub(rng, rng.u(0.073, 0.119), 320, edge, 16), 0.001)
        place(x, 0.41 * slap(rng, 0.013, edge, True), 0.005)
    else:
        delay = rng.u(0.002, 0.004) if body else rng.u(0.0005, 0.0021)
        place(x, compact(rng, hz, tau, glove, body), delay)
        place(x, rng.u(0.85, 1.15) * slap(rng, width, edge, glove), 0.0002)
        # Frente larga da canela deslizando. A guarda redistribui o contato
        # entre couro e espuma. O deslizamento não se prolonga no ar.
        if kick:
            place(x, 0.49 * rub(rng, 0.038, 1050, edge, 14), width * 0.55)
        if glove or guard:
            place(x, (0.46 if guard else 0.17) * rub(rng, 0.057, 520, 2740, 8), 0.005)
        if body:
            place(x, 0.31 * rub(rng, 0.089, 80, 650, 14), 0.007)
    # Retirar o som oco de médios estreitos. O ruído de alta frequência
    # morre antes do deslocamento de ar. As reflexões longas ficam no jogo.
    x = damp(match_bands(hp(x, 52), bands, 10.0))
    x = soft_clip(normalize(x, 1.0), 1.69 if guard else 1.91)
    x = ringside(rng, x, 0.085 if name == "gnp" else rng.u(0.09, 0.143))
    return normalize(fade(x, 0.00034, 0.025), peak * rng.u(0.96, 1.0))


def accent(rng, material):
    """Camadas curtas disparadas pelo contato real, com tomadas independentes."""
    x = np.zeros(n_of(0.16))
    if material == "pele":
        place(x, slap(rng, rng.u(0.004, 0.008), rng.u(5100, 8200), False), 0.0006)
        place(x, 0.47 * rub(rng, 0.032, 580, 4800, 11), rng.u(0.003, 0.009))
        target, peak = (6, 17, 58, 19), 0.68
    elif material == "couro":
        place(x, 0.51 * compact(rng, rng.u(135, 210), 0.017, True, False), 0.0012)
        place(x, rub(rng, 0.047, 410, 2710, 8), rng.u(0.007, 0.011))
        place(x, 0.23 * rub(rng, 0.071, 540, 2230, 7), rng.u(0.021, 0.038))
        target, peak = (21, 38, 37, 4), 0.55
    else:
        # O apoio de quem está por baixo transmite o segundo pulso à lona.
        place(x, 0.77 * pressure(rng.u(84, 133)), rng.u(0.009, 0.017))
        place(x, burst(rng, 0.12, 67, 430, 0.043, 0.005), 0.013)
        place(x, 0.58 * rub(rng, 0.107, 190, 1600, 12), 0.021)
        target, peak = (63, 29, 7, 1), 0.61
    return normalize(fade(damp(match_bands(x, target, 8.0)), 0.0006, 0.016), peak)


def golpes(rng):
    s = {}
    for name, (count, *profile) in CONTACTS.items():
        for k in range(count):
            s[f"{name}_{k+1}"] = contact(rng, name, *profile)
    for k in range(4):
        x = np.zeros(n_of(0.213))
        place(x, compact(rng, rng.u(81, 117), rng.u(0.027, 0.039), True, True), rng.u(0.002, 0.005))
        x = soft_clip(normalize(damp(bp(x, 48, 498)), 1.0), 1.49)
        s[f"peso_{k+1}"] = 0.76 * fade(ringside(rng, x, 0.09), 0.003)
    for material in ("pele", "couro", "apoio"):
        for k in range(4):
            s[f"contato_{material}_{k+1}"] = accent(rng, material)
    for k in range(3):
        t = t_of(rng.u(0.156, 0.232))
        u = t / t[-1]
        at = rng.u(0.34, 0.51)
        # A passagem perto do microfone traz o ar mais agudo por um instante.
        e = np.exp(-((u - at) / 0.22) ** 2)
        dry = rng.n(len(t))
        air = bp(dry, 110, rng.u(730, 1320))
        edge = bp(dry, 1060, 3540)
        x = (air + 0.35 * edge * e) * e
        place(x, 0.16 * rub(rng, len(t) / SR, 210, 1460, 9), float(t[-1]) * at)
        s[f"vento_{k+1}"] = level(fade(x), TARGET["vento"])
    return s


def noise(rng, sec):
    return rng.n(n_of(sec))


# --- Sopro de quem bate --------------------------------------------------------------------------

def glottal(f0, n, rng, jitter=0.012, bright=0.0, breath=0.08):
    """Fonte da voz: dente de serra suavizado, com tremor e ar. `bright` abre os agudos (grito)."""
    t = np.arange(n) / SR
    drift = 1 + jitter * lp(rng.n(n), 18.0, 1) * 6
    src = polyblep_saw(f0 * drift, n, rng.u(0, 1))
    src = lp(src, 1100.0 + 2600.0 * bright, 1)
    src /= np.std(src) + 1e-9
    src += breath * 3.0 * hp(rng.n(n), 900.0) * (0.6 + 0.4 * np.abs(src))
    return src * (1 + 0.04 * np.sin(2 * np.pi * rng.u(4, 6) * t))


def formants(x, fs, bws=(90.0, 110.0, 160.0), amps=(1.0, 0.55, 0.28)):
    out = np.zeros(len(x))
    for f, b, a in zip(fs, bws, amps):
        out += a * peak_bp(x, f, max(1.5, f / b))
    return out


def sopro(rng, kind, fem):
    """Pressão do ar, garganta e dentes. Cada expiração abre e fecha em tempos distintos."""
    d = rng.u(0.145, 0.205) if kind in ("ts", "sh") else rng.u(0.185, 0.255)
    t = t_of(d)
    u = t / t[-1]
    shape = rng.u(0.88, 1.10) * (1.13 if fem else 1)
    # A boca abre, o ruído de garganta cresce e sobra uma pequena fuga de ar.
    key = rng.u(0.15, 0.25)
    drive = np.interp(u, [0, key * 0.36, key, 0.41, 0.63, 0.85, 1],
                      [0, 0.32, 1, rng.u(0.45, 0.82), 0.26, 0.09, 0])
    fluct = normalize(lp(rng.n(len(t)), 44, 1), 0.24)
    drive *= 1 + fluct
    air = rng.n(len(t))
    low = bp(air, 235, 890 * shape)
    mid = bp(air, 550 * shape, 1750 * shape)
    throat = normalize(low * (1 + u) + mid * (1.4 - u))
    # O "hup" tem uma oclusão labial e o "ts" fecha mais cedo. Nada de notas
    # sustentadas de sintetizador por baixo da respiração.
    fc, strength, width = {"ts": (4400, 1.65, 0.18), "sh": (3200, 1.3, 0.32),
                           "hff": (2350, 0.73, 0.34), "hup": (1750, 0.42, 0.21)}[kind]
    teeth = normalize(bp(air, fc * shape * 0.54, fc * shape * 1.52))
    hiss = np.exp(-((u - key * 1.35) / width) ** 2)
    # A saída de ar se estreita. A parte aguda sobe brevemente e a
    # garganta quase fecha no final. Os canais usam a mesma pressão.
    jet = normalize(bp(air, fc * shape * 0.86, fc * shape * 1.92))
    air_edge = teeth * (1.0 - u) + jet * u
    neck = normalize(bp(air, 185 * shape, 490 * shape))
    grip = 1.0 + normalize(lp(rng.n(len(t)), 98), 0.59)
    throat = throat + (0.62 if kind in ("hup", "hff") else 0.29) * neck * grip
    x = (throat + strength * air_edge * hiss) * drive
    if kind == "hup":
        x *= np.interp(u, [0, 0.34, 0.43, 0.51, 1], [1, 1, 0.14, 0.53, 0])
    return level(fade(ringside(rng, x, 0.12)), TARGET["sopro"] + rng.u(-0.9, 0.8))


def sopros(rng):
    s = {}
    kinds = ["ts", "hff", "sh", "hff", "sh", "hup"]
    for k, kind in enumerate(kinds):
        s["sopro_m_%d" % (k + 1)] = sopro(rng, kind, False)
    for k, kind in enumerate(kinds):
        s["sopro_f_%d" % (k + 1)] = sopro(rng, kind, True)
    return s


# --- Lona, grade, pés, batida ---------------------------------------------------------------------

def lona(rng, heavy=False, ko=False):
    """Ombro e quadril tocam em tempos diferentes. A lona cede e as mãos chegam por último."""
    x = np.zeros(n_of(0.57))
    depth = 0.084 if heavy else 0.069
    gap = rng.u(0.042, 0.088) if ko else rng.u(0.013, 0.035)
    for at, gain in [(0.0, 1.0), (gap, rng.u(0.54, 0.78))]:
        place(x, gain * pressure(rng.u(74, 108)), at)
        place(x, gain * burst(rng, 0.18, 380, 3200, 0.017, 0.001), at)
        place(x, 1.12 * gain * burst(rng, 0.48, 52, 174, depth, 0.007), at + 0.002)
        place(x, 1.34 * gain * burst(rng, 0.25, 148, 680, 0.037, 0.003), at + 0.005)
    for at in (rng.u(0.097, 0.13), rng.u(0.15, 0.22)):
        place(x, (0.39 if ko else 0.19) * burst(rng, 0.12, 245, 2400, 0.015), at)
    # A roupa arrasta na lona entre as duas batidas e na acomodação do corpo.
    place(x, 0.34 * rub(rng, 0.17, 340, 3300, 20), gap)
    place(x, 0.14 * rub(rng, 0.18, 246, 1780, 12), rng.u(0.124, 0.175))
    x = match_bands(hp(x, 45), (60 if heavy else 51, 32, 15, 2))
    x = soft_clip(normalize(damp(x)), 1.36)
    return level(fade(ringside(rng, x, 0.23)[:n_of(0.466)]), TARGET["lona"] + (1.5 if heavy else 0.0))


def grade(rng):
    """A malha revestida recebe a pressão e roça na volta, sem sinos metálicos."""
    x = np.zeros(n_of(0.244))
    place(x, burst(rng, 0.2, 93, 370, 0.033, 0.009), 0.004)
    place(x, 0.67 * burst(rng, 0.14, 260, 910, 0.023, 0.004), 0.008)
    for at, gain in [(0.012, 0.42), (rng.u(0.073, 0.11), 0.23)]:
        place(x, gain * rub(rng, 0.13, 450, 3330, 18), at)
    # Poucas junções da tela encostam em sequência quando ela estica e
    # quando volta à posição original. A malha absorve as vibrações.
    for start, gain in [(0.022, 0.30), (rng.u(0.102, 0.153), 0.17)]:
        for _ in range(rng.i(4, 9)):
            tap = burst(rng, 0.029, 1200, rng.u(3200, 5400), rng.u(0.001, 0.0038), 0.0004)
            place(x, gain * tap, start + rng.u(0, 0.043))
    return level(fade(ringside(rng, x, 0.21)), TARGET["grade"])


def passo(rng, pivot):
    """Pivô roça a lona antes do apoio. Passada assenta o pé e termina nos dedos."""
    x = np.zeros(n_of(0.248))
    at = rng.u(0.031, 0.067) if pivot else 0.0
    drag = rub(rng, rng.u(0.121, 0.19), 320, 2970, 16)
    place(x, (0.49 if pivot else 0.27) * drag, 0.0 if pivot else rng.u(0.015, 0.028))
    # A pressão no piso precede o arrasto dos dedos. No pivô a carga é
    # menor, o pé já vinha encostado.
    plant = compress(rng, rng.u(89, 129), rng.u(0.024, 0.038))
    place(x, (0.49 if pivot else 0.91) * plant, at)
    place(x, 0.32 * burst(rng, 0.08, 290, 1550, 0.009), at + rng.u(0.012, 0.033))
    for _ in range(rng.i(2, 5)):
        place(x, 0.19 * pressure(rng.u(222, 520)), at + rng.u(0.025, 0.064))
    x = damp(hp(x, 64))
    return level(fade(ringside(rng, x, 0.18)), TARGET["passo"] + rng.u(-1.9, 0.8))


def bate(rng):
    """Três toques curtos da desistência."""
    x = np.zeros(n_of(0.8))
    at = 0.0
    for _ in range(3):
        hit = burst(rng, 0.12, 490, 3800, 0.011) + 0.52 * burst(rng, 0.12, 120, 480, 0.016)
        place(x, hit * rng.u(0.8, 1.0), at)
        at += rng.u(0.18, 0.24)
    return level(fade(x[:n_of(at + 0.02)]), TARGET["leve"])


# --- Sino e batida de madeira ----------------------------------------------------------------------

def bell_strike(rng, f0, dur, amp=1.0, bright=1.0):
    modes = []
    for ratio, a, tau in [(0.5, 0.22, 2.2), (1.0, 1.0, 1.8), (1.19, 0.32, 1.2), (1.5, 0.42, 1.1), (2.0, 0.5, 0.9),
                          (2.52, 0.3 * bright, 0.6), (3.0, 0.24 * bright, 0.45), (4.07, 0.17 * bright, 0.3), (5.36, 0.11 * bright, 0.2)]:
        modes.append((f0 * ratio, a, tau))
        modes.append((f0 * ratio * 1.0013, a * 0.6, tau * 0.9))
    strike = 0.6 * burst(rng, 0.02, 3000, 12000, 0.002, 0.0002)
    return amp * modal(dur, modes, rng, strike)


def sino(rng, hits, gap=0.27, f0=1040.0):
    """Sino do round: batidas rápidas, uma por cima do toque da outra."""
    dur = gap * hits + 2.6
    x = np.zeros(n_of(dur))
    for k in range(hits):
        place(x, bell_strike(rng, f0 * rng.u(0.998, 1.002), dur - gap * k, rng.u(0.8, 1.0) * (1.0 if k == 0 else 0.92)), n_of(gap * k))
    x = reverb(x, hall_ir(), 0.3)
    return level(trim_tail(x, 0.002), TARGET["sino"])


def madeira(rng, hits=3, gap=0.3):
    """Batida dos 10 segundos: as duas tábuas de madeira, três vezes."""
    x = np.zeros(n_of(gap * hits + 1.2))
    for k in range(hits):
        f1 = rng.u(1150, 1350)
        modes = [(f1, 1.0, rng.u(0.024, 0.032)), (f1 * rng.u(1.68, 1.78), 0.6, 0.02), (f1 * rng.u(2.65, 2.85), 0.35, 0.012),
                 (rng.u(480, 560), 0.3, 0.03)]
        clap = modal(0.2, modes, rng, 0.7 * click(rng, 0.003, 1500, 10000)) + 0.4 * burst(rng, 0.2, 1000, 5000, 0.006)
        place(x, clap * rng.u(0.85, 1.0), n_of(gap * k + rng.u(-0.01, 0.01) * (k > 0)))
    x = reverb(x, hall_ir(903), 0.35)
    return level(trim_tail(x, 0.002), TARGET["madeira"])


# --- Torcida -------------------------------------------------------------------------------------

VOWELS = {
    "a": (730, 1090, 2440), "e": (530, 1840, 2480), "eh": (660, 1720, 2410), "i": (390, 1990, 2550),
    "o": (570, 840, 2410), "u": (440, 1020, 2240), "uu": (300, 870, 2240),
}


def voice_formants(v, fem):
    f = VOWELS[v]
    k = 1.17 if fem else 1.0
    return (f[0] * k, f[1] * k, f[2] * (1.1 if fem else 1.0))


def stereo(x, pan):
    """pan -1 (esquerda) a 1 (direita), lei de potência constante."""
    a = (pan + 1) * np.pi / 4
    return np.stack([x * np.cos(a), x * np.sin(a)], axis=1)


def reverb_st(x, wet, seed=904, rt60=2.1):
    irl = room_ir(Rng(seed), rt60=rt60, pre=0.03, damp=3800.0, early=12)
    irr = room_ir(Rng(seed + 1), rt60=rt60, pre=0.034, damp=3800.0, early=12)
    l = reverb(x[:, 0], irl, wet)
    r = reverb(x[:, 1], irr, wet)
    m = min(len(l), len(r))
    return np.stack([l[:m], r[:m]], axis=1)


def crowd_voice(rng, sec, vowel_seq, f0, contour, shout=0.0, fem=False):
    """Uma voz da arquibancada cantando uma vogal (ou uma sequência), com o contorno de altura dado."""
    n = n_of(sec)
    tt = np.linspace(0, 1, n)
    f = f0 * np.interp(tt, contour[0], contour[1])
    # Grito: mais força nos agudos e mais ar (voz de arquibancada é rouca).
    src = glottal(f, n, rng, 0.02 + 0.02 * shout, 0.35 + 0.65 * shout, 0.12 + 0.3 * shout)
    if len(vowel_seq) == 1:
        y = formants(src, voice_formants(vowel_seq[0], fem))
    else:
        y = np.zeros(n)
        k = len(vowel_seq)
        for i, v in enumerate(vowel_seq):
            w = np.clip(1 - np.abs(tt * (k - 1) - i), 0, 1)
            y += formants(src, voice_formants(v, fem)) * w
    return y / (np.std(y) + 1e-9)


def crowd_reaction(rng, kind, sec, voices):
    """'uuuh' (golpe grande), 'grito' (knockdown), 'explode' (nocaute), 'vaia'."""
    out = np.zeros((n_of(sec), 2))
    for k in range(voices):
        fem = rng.u(0, 1) < 0.3
        f0 = rng.u(180, 290) if fem else rng.u(95, 175)
        start = max(0.0, rng.g.normal(0.08, 0.07))
        if kind == "uuuh":
            d = rng.u(0.9, 1.5)
            seq = [rng.pick(["uu", "u", "o"]), "o"]
            cont = ([0, 0.3, 1], [1.0, rng.u(1.1, 1.22), rng.u(0.78, 0.9)])
            env_a, shout = rng.u(0.06, 0.2), 0.15
        elif kind == "grito":
            d = rng.u(1.6, 2.6)
            seq = [rng.pick(["a", "eh", "e", "o"])]
            cont = ([0, 0.15, 0.7, 1], [1.0, rng.u(1.25, 1.45), rng.u(1.1, 1.3), rng.u(0.8, 0.95)])
            env_a, shout = rng.u(0.05, 0.15), rng.u(0.4, 0.9)
            f0 *= 1.35
        elif kind == "explode":
            d = rng.u(2.8, 4.6)
            seq = [rng.pick(["a", "eh", "a", "o", "e"]), rng.pick(["a", "eh", "o"])]
            cont = ([0, 0.1, 0.5, 1], [1.0, rng.u(1.35, 1.6), rng.u(1.2, 1.4), rng.u(0.85, 1.0)])
            env_a, shout = rng.u(0.04, 0.12), rng.u(0.6, 1.0)
            f0 *= 1.45
            start = max(0.0, rng.g.normal(0.05, 0.05)) + (rng.u(0.0, 1.2) if rng.u(0, 1) < 0.25 else 0.0)
        else:  # vaia
            d = rng.u(1.2, 2.4)
            seq = ["uu", "u"]
            cont = ([0, 0.3, 1], [1.0, rng.u(0.95, 1.05), rng.u(0.85, 0.95)])
            env_a, shout = rng.u(0.1, 0.3), 0.1
            f0 *= 0.85
            start = max(0.0, rng.g.normal(0.3, 0.4))
        d = min(d, sec - start - 0.05)
        if d <= 0.2:
            continue
        v = crowd_voice(rng, d, seq, f0, cont, shout, fem)
        nn = len(v)
        e = env_adsr(nn, env_a, 0.2, rng.u(0.6, 0.85), min(d * 0.5, rng.u(0.3, 0.7)))
        dist = rng.u(0.3, 1.0)
        v = v * e * dist
        if dist < 0.6:
            v = lp(v, 2500.0, 1)
        st = stereo(v, rng.u(-0.9, 0.9))
        i = n_of(start)
        m = min(nn, len(out) - i)
        out[i:i + m] += st[:m]
    return out


def applause(rng, sec, clappers, env_pts=None, cheer=0.0):
    """Palmas: cada pessoa bate num ritmo próprio, mais perto ou mais longe."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    tmpl = []
    for k in range(24):
        c = bp(rng.n(n_of(0.03)), rng.u(700, 1600), rng.u(2200, 5200), 2)
        c = c / (np.max(np.abs(c)) + 1e-9) * env_exp(len(c), rng.u(0.004, 0.009), 0.0005)
        tmpl.append(c)
    t_env = env_pts or ([0, 0.08, 0.6, 1.0], [0, 1, 0.8, 0])
    for k in range(clappers):
        rate = rng.u(3.4, 6.0)
        dist = rng.u(0.25, 1.0)
        pan = rng.u(-1, 1)
        at = rng.u(0, 0.25)
        stop = rng.u(0.6, 1.0) * sec
        while at < stop:
            g = np.interp(at / sec, t_env[0], t_env[1])
            if g > 0.02 and rng.u(0, 1) < g:
                c = tmpl[rng.i(0, len(tmpl) - 1)] * dist * rng.u(0.6, 1.0)
                i = n_of(at)
                m = min(len(c), n - i)
                a = (pan + 1) * np.pi / 4
                out[i:i + m, 0] += c[:m] * np.cos(a)
                out[i:i + m, 1] += c[:m] * np.sin(a)
            at += 1.0 / rate * rng.u(0.9, 1.1)
    return out


def whistle(rng, sec):
    """Assobio de dedo na arquibancada."""
    d = rng.u(0.35, 0.9)
    n = n_of(d)
    tt = np.linspace(0, 1, n)
    f0 = rng.u(2100, 3200)
    f = f0 * (1 + 0.08 * np.sin(np.pi * tt) + 0.01 * np.sin(2 * np.pi * rng.u(5, 8) * tt * d)) * (1 + rng.u(-0.08, 0.12) * tt)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.08 * hp(rng.n(n), 2000)
    return x * env_adsr(n, 0.03, 0.05, 0.8, 0.12)


def babble(rng, sec, voices, excite):
    """Burburinho da arena: muita gente falando ao mesmo tempo, cada uma no seu ritmo."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    vowel_names = list(VOWELS.keys())
    for k in range(voices):
        fem = rng.u(0, 1) < 0.32
        f0 = (rng.u(170, 260) if fem else rng.u(90, 150)) * (1 + 0.25 * excite * rng.u(0.4, 1.0))
        # Entonação: a altura passeia devagar.
        drift = 1 + 0.12 * lp(rng.n(n), 0.6, 1) * 25
        src = glottal(f0 * np.clip(drift, 0.75, 1.3), n, rng, 0.02, 0.3 + 0.4 * excite, 0.1 + 0.15 * excite)
        filt = {v: formants(src, voice_formants(v, fem)) for v in rng.g.choice(vowel_names, 4, replace=False)}
        keys = list(filt.keys())
        # Sílabas: vogais trocando com cruzamento, pausas de quem respira e de quem escuta.
        sel = np.zeros((len(keys), n))
        cons = np.zeros(n)
        at = rng.u(0, 1.5)
        while at < sec:
            if rng.u(0, 1) < 0.22 - 0.1 * excite:
                at += rng.u(0.3, 1.6)
                continue
            d = rng.u(0.1, 0.28)
            i, j = n_of(at), min(n, n_of(at + d))
            if j - i < 20:
                break
            seg = np.sin(np.linspace(0, np.pi, j - i)) ** 0.8 * rng.u(0.55, 1.0)
            sel[rng.i(0, len(keys) - 1), i:j] = seg
            if rng.u(0, 1) < 0.35:
                # Consoante no começo da sílaba (s, t, ch): um sopro curto e agudo.
                m = min(n_of(0.035), n - i)
                cons[i:i + m] += bp(rng.n(m), 2000, 7000, 2) * env_exp(m, 0.01) * 0.35
            at += d + rng.u(0.0, 0.08)
        voice = np.zeros(n)
        for ki, v in enumerate(keys):
            w = lp(sel[ki], 30.0, 1)
            voice += filt[v] * w
        voice /= np.std(voice) + 1e-9
        voice += cons * 1.5
        dist = rng.u(0.2, 1.0) ** 1.5
        voice = voice * dist * (0.6 + 0.4 * excite)
        if dist < 0.5:
            voice = lp(voice, 1800.0 + 2500.0 * dist, 1)
        out += stereo(voice, rng.u(-1, 1))
    return out


def crowd_bed(rng, sec, excite):
    """O fundo de milhares de vozes longe (ruído com cara de fala), que respira devagar."""
    n = n_of(sec)
    out = np.zeros((n, 2))
    for ch in range(2):
        p = pink(rng, n)
        p = bp(p, 180, 4200, 2)
        p = peak_bp(p, 520, 1.2) * 0.8 + peak_bp(p, 1500, 1.0) * 0.5 + p * 0.3
        mod = 1 + (0.18 + 0.15 * excite) * lp(rng.n(n), 0.5, 1) * 40
        out[:, ch] = p / (np.std(p) + 1e-9) * np.clip(mod, 0.4, 1.8)
    return out


def loopify(x, xfade):
    """Laço sem emenda: o rabo depois do fim entra por cima do começo."""
    f = n_of(xfade)
    body = x[:-f].copy()
    tail = x[-f:]
    w = np.linspace(0, 1, f)[:, None] if x.ndim == 2 else np.linspace(0, 1, f)
    body[:f] = body[:f] * w + tail * (1 - w)
    return body


def torcida_laco(rng, excite):
    sec = 32.0
    x = 0.5 * crowd_bed(rng, sec + 2, excite)
    x += 0.9 * babble(rng, sec + 2, 70 if excite < 0.5 else 110, excite) / 8.0
    if excite > 0.5:
        # Torcida viva: assobios, palmas soltas e gritos que sobem de vez em quando.
        for k in range(10):
            w = whistle(rng, sec)
            place_st(x, stereo(w * rng.u(0.15, 0.4), rng.u(-1, 1)), rng.u(0.5, sec - 1))
        for k in range(5):
            at = rng.u(0.5, sec - 4)
            sh = crowd_reaction(rng, "grito", 2.4, 6) / 6.0
            place_st(x, sh * rng.u(0.3, 0.6), at)
        cl = applause(rng, sec + 2, 18, ([0, 0.2, 0.4, 0.6, 0.8, 1.0], [0.1, 0.5, 0.15, 0.6, 0.2, 0.3]))
        x += cl * 0.12
    x = reverb_st(x, 0.55, 905 if excite < 0.5 else 907)[:n_of(sec + 2)]
    x = loopify(x, 2.0)
    for ch in range(2):
        x[:, ch] = lp(hp(x[:, ch], 90.0), 9000.0)
    return x


def place_st(out, sig, at):
    i = n_of(at)
    m = min(len(sig), len(out) - i)
    if m > 0:
        out[i:i + m] += sig[:m]


def level_st(x, lufs, peak=0.95):
    cur = k_loudness(x)
    y = x * 10 ** ((lufs - cur) / 20)
    m = np.max(np.abs(y))
    if m > peak:
        y = np.tanh(y / m * 1.1) / np.tanh(1.1) * peak
    return y


def bands_st(x, target):
    out = x.copy()
    for ch in range(2):
        out[:, ch] = match_bands(x[:, ch], target, 9.0)
    return out


def torcida(rng):
    s = {}
    s["torcida_calma"] = level_st(bands_st(torcida_laco(rng, 0.2), (8, 58, 31, 3)), -24.0)
    s["torcida_viva"] = level_st(bands_st(torcida_laco(rng, 0.85), (7, 54, 35, 4)), -20.0)
    for k in range(3):
        x = crowd_reaction(rng, "uuuh", 2.4, 140)
        x = reverb_st(x, 0.5, 910 + k)
        s["torcida_uuuh_%d" % (k + 1)] = level_st(fade_st(trim_st(bands_st(x, (10, 64, 24, 2)))), -19.0)
    for k in range(2):
        x = crowd_reaction(rng, "grito", 3.6, 160)
        x += applause(rng, 3.6, 60, ([0, 0.15, 0.5, 1], [0, 0.6, 0.5, 0])) * 0.25
        for j in range(3):
            place_st(x, stereo(whistle(rng, 3.6) * 0.3, rng.u(-1, 1)), rng.u(0.2, 2.0))
        x = reverb_st(x, 0.5, 913 + k)
        s["torcida_grito_%d" % (k + 1)] = level_st(fade_st(trim_st(bands_st(x, (6, 50, 40, 4)))), -16.0)
    x = crowd_reaction(rng, "explode", 6.5, 260)
    x += applause(rng, 6.5, 120, ([0, 0.1, 0.5, 0.8, 1], [0, 0.9, 0.7, 0.4, 0])) * 0.35
    for j in range(8):
        place_st(x, stereo(whistle(rng, 6.0) * 0.35, rng.u(-1, 1)), rng.u(0.3, 4.5))
    x = reverb_st(x, 0.55, 916)
    s["torcida_explode"] = level_st(fade_st(trim_st(bands_st(x, (5, 48, 42, 5)))), -14.0)
    x = applause(rng, 4.5, 140, ([0, 0.06, 0.5, 0.8, 1], [0, 1, 0.8, 0.45, 0]))
    x += crowd_reaction(rng, "grito", 4.5, 60) / 3.0 * 0.5
    x = reverb_st(x, 0.45, 918)
    s["aplauso"] = level_st(fade_st(trim_st(bands_st(x, (3, 44, 46, 7)))), -17.0)
    x = crowd_reaction(rng, "vaia", 4.2, 180)
    x = reverb_st(x, 0.5, 919)
    s["vaia"] = level_st(fade_st(trim_st(bands_st(x, (18, 64, 16, 2)))), -19.0)
    return s


def trim_st(x, thresh=0.001):
    a = np.abs(x).max(axis=1)
    idx = np.where(a > thresh * a.max())[0]
    end = min(len(x), (idx[-1] + n_of(0.02)) if len(idx) else len(x))
    return x[:end]


def fade_st(x, a=0.005, r=0.4):
    y = x.copy()
    na, nr = n_of(a), min(n_of(r), len(y))
    y[:na] *= np.linspace(0, 1, na)[:, None]
    y[-nr:] *= np.linspace(1, 0, nr)[:, None]
    return y


# --- Interface ---------------------------------------------------------------------------------

def ui(rng):
    """Toques da interface com cara de noite de luta: toque de luva, chicote de ar, sino pequeno."""
    s = {}
    tap = lambda f0=240.0, amp=1.0: amp * (soft_clip(sine_sweep(0.06, f0, f0 * 0.66, 0.008, 0.012), 1.6) * 0.8  # noqa: E731
                                           + 0.5 * burst(rng, 0.06, 1800, 8000, 0.0025))
    # Toque: luva encostando (no celular o grave some; o "tic" do couro é o que se ouve).
    s["click"] = level(match_bands(fade(tap(420.0) + 0.5 * burst(rng, 0.06, 900, 4000, 0.004)), (25, 40, 30, 5), 12.0), -26.0)
    # Sino de abertura do jogo: uma batida só do sino do round.
    s["gongo"] = sino(rng, 1)
    def whoosh(f0, f1, d):
        x = noise(rng, d)
        y = sweep_bp(x, f0, f1, 1.4, 16) * np.sin(np.pi * np.arange(len(x)) / len(x)) ** 1.5
        return y / (np.max(np.abs(y)) + 1e-9)
    s["tab"] = level(fade(mix(0.13, [(0.0, 0.5 * whoosh(800, 2600, 0.08)), (0.07, tap(300.0))])), -27.0)
    s["back"] = level(fade(mix(0.13, [(0.0, 0.5 * whoosh(2400, 700, 0.08)), (0.07, tap(220.0))])), -27.0)
    wood = lambda f: modal(0.08, [(f, 1.0, 0.02), (f * 1.72, 0.5, 0.012), (f * 2.7, 0.25, 0.006)], rng, 0.4 * click(rng, 0.002))  # noqa: E731
    s["toggle_on"] = level(fade(mix(0.16, [(0.0, wood(1200.0)), (0.06, wood(1650.0))])), -26.0)
    s["toggle_off"] = level(fade(mix(0.16, [(0.0, wood(1650.0)), (0.06, wood(1200.0))])), -26.0)
    small_bell = lambda f0, d, a=1.0: bell_strike(rng, f0, d, a, 0.6)  # noqa: E731
    x = reverb(small_bell(1560.0, 0.9), room_ir(Rng(930), 1.0), 0.2)
    s["notify"] = level(trim_tail(x, 0.002), -22.0)
    x = reverb(mix(1.1, [(0.0, small_bell(1560.0, 1.0, 0.9)), (0.12, small_bell(2080.0, 0.95))]), room_ir(Rng(931), 1.0), 0.2)
    s["notify_good"] = level(trim_tail(x, 0.002), -21.0)
    x = mix(1.0, [(0.0, soft_clip(sine_sweep(0.5, 120, 60, 0.02, 0.12), 2.0)), (0.0, 0.7 * bell_strike(rng, 520.0, 0.9, 1.0, 0.3))])
    s["notify_bad"] = level(trim_tail(reverb(x, room_ir(Rng(932), 1.2), 0.2), 0.002), -21.0)
    # Assinatura: a caneta riscando e o carimbo (com o sino pequeno de "fechado").
    d = 0.42
    pen = bp(noise(rng, d), 2200, 7000, 2) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 11 * t_of(d)))) * env_adsr(n_of(d), 0.02, 0.05, 0.7, 0.08)
    pen /= np.max(np.abs(pen)) + 1e-9
    stamp = soft_clip(sine_sweep(0.3, 160, 70, 0.012, 0.05), 2.2) + 0.5 * burst(rng, 0.3, 600, 2400, 0.012)
    x = mix(1.4, [(0.0, 0.35 * pen), (0.46, stamp), (0.5, 0.45 * small_bell(1560.0, 0.9))])
    s["sign"] = level(trim_tail(reverb(x, room_ir(Rng(933), 1.0), 0.15), 0.002), -20.0)
    return s


def main():
    only = ""
    for a in sys.argv[1:]:
        if a.startswith("--so="):
            only = a[5:]
    if only != "ui" and "--antigo" not in sys.argv:
        sys.exit("Os sons de luta e a torcida saem de tools/audio/gera_luta.py desde a 4.25. "
                 "Para a interface: --so=ui. Para os sons antigos: --antigo.")
    rng = Rng(156)
    groups = []
    if only == "golpes":
        groups.append((OUT_LUTA, golpes(Rng(1561))))
    if only in ("", "luta", "contato"):
        s = {}
        s.update(golpes(Rng(1561)))
        s.update(sopros(Rng(1562)))
        r = Rng(1563)
        for k in range(3):
            s["queda_lona_%d" % (k + 1)] = lona(r, False)
        for k in range(2):
            s["queda_arremesso_%d" % (k + 1)] = lona(r, True)
        for k in range(2):
            s["queda_ko_%d" % (k + 1)] = lona(r, ko=True)
        for k in range(3):
            s["grade_%d" % (k + 1)] = grade(r)
        for k in range(4):
            s["passo_%d" % (k + 1)] = passo(r, pivot=k % 2 == 0)
        s["bate"] = bate(r)
        if only != "contato":
            s["sino_round"] = sino(Rng(1564), 3)
            s["sino_fim"] = sino(Rng(1565), 4, 0.24)
            s["batida_10s"] = madeira(Rng(1566))
        groups.append((OUT_LUTA, s))
    if only in ("", "torcida"):
        groups.append((OUT_LUTA, torcida(Rng(1567))))
    if only in ("", "ui"):
        groups.append((OUT_UI, ui(Rng(1568))))
    for out, s in groups:
        for name, x in s.items():
            long_ = len(x) / SR > 1.6 or x.ndim == 2
            path = os.path.join(out, name + (".ogg" if long_ else ".wav"))
            # Arquivo velho com a outra extensão sai, para o jogo não achar os dois.
            other = os.path.join(out, name + (".wav" if long_ else ".ogg"))
            if os.path.exists(other):
                os.remove(other)
            if long_:
                save_ogg(path, x, 3 if x.ndim == 2 else 4)
            else:
                save_wav(path, x)
            print(report(name, x))
    del rng


if __name__ == "__main__":
    main()
