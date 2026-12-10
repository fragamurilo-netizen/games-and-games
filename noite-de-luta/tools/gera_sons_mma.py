"""Sons da luta, da torcida e da interface (1.56.0), feitos por conta (sem amostras de terceiros).

Pedido da dona: "Sons de luta precisam ser muito semelhantes a uma luta de verdade de MMA". O que se
ouve numa transmissão de MMA e virou som aqui:
  - o golpe que entra: estalo de contato, o tapa da luva (ou da canela) na pele e o "tum" do corpo,
    com variações para o mesmo golpe não soar igual duas vezes (jab, soco forte, soco no corpo,
    chute na coxa, no corpo e na cabeça, joelhada, cotovelada, golpe por cima no chão);
  - o golpe defendido (luva na luva, canela na canela) e o golpe no vento;
  - o sopro de quem bate ("tss", "shh"), de homem e de mulher;
  - a queda na lona, o corpo nocauteado caindo, a grade balançando, os pés na lona, a batida de
    quem desiste;
  - o sino do round (três batidas), a batida de madeira dos 10 segundos;
  - a torcida: o burburinho da arena em dois níveis (calma e viva, em laço), o "uuuh" do golpe
    grande, o grito do knockdown, a explosão do nocaute, aplausos e vaia;
  - os toques da interface com cara de noite de luta (luva, sino, chicote de ar).

Uso: python3 tools/gera_sons_mma.py [--so=luta|torcida|ui] (na pasta noite-de-luta).
Saída: assets/audio/luta/ (luta e torcida) e assets/audio/efeitos/ (interface). Imprime pico,
sonoridade (LUFS) e centro do espectro de cada arquivo. Ninguém ouviu ainda: o ajuste foi pelo
espectro, pela duração e pela sonoridade.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from som_base import (SR, Rng, bp, burst, click, env_adsr, env_exp, fade, hp, k_loudness, lp, match_bands, mix,  # noqa: E402
                      modal, n_of, normalize, peak_bp, pink, place, polyblep_saw, report, reso_burst,
                      reverb, room_ir, save_ogg, save_wav, sine_sweep, soft_clip, sweep_bp, t_of, trim_tail)

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT_LUTA = os.path.join(ROOT, "assets", "audio", "luta")
OUT_UI = os.path.join(ROOT, "assets", "audio", "efeitos")

# Sonoridade-alvo de cada família (LUFS de curto prazo do arquivo inteiro). A mistura final no jogo
# ainda passa pelo volume de cada chamada; aqui só deixa as famílias coerentes entre si.
TARGET = {"leve": -20.0, "forte": -16.0, "chute": -15.0, "defesa": -24.0, "sopro": -30.0, "vento": -30.0,
          "lona": -16.0, "grade": -20.0, "passo": -34.0, "sino": -18.0, "madeira": -18.0}


def level(x, lufs, peak=0.97):
    """Ajusta a sonoridade sem passar do pico."""
    cur = k_loudness(x)
    y = x * 10 ** ((lufs - cur) / 20)
    m = np.max(np.abs(y))
    if m > peak:
        # Golpe é pico curto: se passar, baixa tudo junto (sem esmagar o estalo).
        y = y * (peak / m)
    return y


ARENA_IR = None
HALL_IR = None


def arena_ir():
    global ARENA_IR
    if ARENA_IR is None:
        ARENA_IR = room_ir(Rng(901), rt60=0.85, pre=0.016, damp=4000.0)
    return ARENA_IR


def hall_ir(seed=902):
    return room_ir(Rng(seed), rt60=2.1, pre=0.03, damp=3800.0, early=12)


# --- Golpes ------------------------------------------------------------------------------------

def impact(rng, dur, *, click_amp=0.4, click_lo=2200.0, slap=(900.0, 3200.0, 0.016, 0.9), reso=(1400.0, 1.4, 0.014, 0.45),
           thump=(200.0, 90.0, 0.012, 0.035, 0.6), thump_drive=2.2, flesh=(450.0, 0.022, 0.25), crack=None, bone=None,
           wet=0.1, delay_thump=0.0, body=(260.0, 900.0, 0.024, 0.8), target=None):
    """Um golpe que encosta: estalo + tapa + ressonância + "tum" (saturado para aparecer no alto-falante
    do celular, que não toca grave) + carne + (estalo de osso)."""
    n = n_of(dur)
    out = np.zeros(n)
    j = lambda v, k=0.12: v * rng.u(1 - k, 1 + k)  # noqa: E731
    if click_amp > 0:
        place(out, j(click_amp) * click(rng, 0.0025, click_lo, 14000.0), 0)
    lo, hi, tau, amp = slap
    place(out, j(amp) * burst(rng, dur, j(lo), j(hi), j(tau), 0.0006), 0)
    if reso is not None:
        fc, q, tau2, amp2 = reso
        place(out, j(amp2) * reso_burst(rng, dur, j(fc, 0.15), q, j(tau2), 0.0006), 0)
    if thump is not None:
        f0, f1, drop, tau3, amp3 = thump
        th = sine_sweep(dur, j(f0), j(f1), drop, j(tau3), rng.u(0, 6.28))
        th = soft_clip(th, thump_drive)
        place(out, j(amp3) * th, n_of(delay_thump))
    if flesh is not None:
        fh, tau4, amp4 = flesh
        fl = lp(rng.n(n), fh, 2)
        fl /= np.max(np.abs(fl)) + 1e-9
        place(out, j(amp4) * fl * env_exp(n, j(tau4), 0.001), 0)
    if body is not None:
        # O "corpo" do tapa (250 a 900 Hz): é o que faz soar carne, e não bumbo.
        b0, b1, tau6, amp6 = body
        place(out, j(amp6) * burst(rng, dur, j(b0), j(b1), j(tau6), 0.0008), 0)
    if crack is not None:
        fc, q, tau5, amp5 = crack
        place(out, j(amp5) * reso_burst(rng, dur, j(fc, 0.1), q, tau5, 0.0003), 0)
    if bone is not None:
        modes = [(j(f, 0.08), a, t) for f, a, t in bone]
        place(out, modal(dur, modes, rng), 0)
    if target is not None:
        out = match_bands(out, target, 10.0)
    out = reverb(out, arena_ir(), wet)
    return trim_tail(out, 0.004)


def golpes(rng):
    """Todos os golpes, com variações (nome_1, nome_2...)."""
    s = {}
    for k in range(5):
        # Jab na cabeça: estalo seco de luva de 4 onças, pouco corpo.
        s["golpe_jab_%d" % (k + 1)] = level(impact(rng, 0.28, click_amp=0.2, slap=(600, 2400, 0.013, 0.9),
            reso=(1100, 1.5, 0.011, 0.45), thump=(260, 120, 0.01, 0.02, 0.45), flesh=(450, 0.02, 0.3), target=(45, 30, 22, 3)), TARGET["leve"])
    for k in range(5):
        # Direto, cruzado, gancho, overhand: tapa mais cheio, o osso do rosto estala, o "tum" pesa.
        s["golpe_forte_%d" % (k + 1)] = level(impact(rng, 0.42, click_amp=0.3, slap=(500, 2200, 0.02, 1.0),
            reso=(1000, 1.2, 0.018, 0.6), thump=(200, 80, 0.014, 0.04, 0.8), thump_drive=2.6, flesh=(500, 0.035, 0.45),
            crack=(3200, 3.0, 0.004, 0.2), wet=0.1, body=(250, 900, 0.03, 0.9), target=(55, 27, 16, 2)), TARGET["forte"])
    for k in range(4):
        # Soco no corpo: pancada surda, o ar saindo da barriga.
        s["golpe_corpo_%d" % (k + 1)] = level(impact(rng, 0.46, click_amp=0.15, click_lo=1500, slap=(300, 1200, 0.02, 0.55),
            reso=(650, 1.0, 0.024, 0.45), thump=(140, 48, 0.018, 0.07, 1.0), thump_drive=2.3, flesh=(360, 0.05, 0.6), body=(200, 700, 0.035, 0.9), target=(70, 22, 7, 1)), TARGET["forte"] - 1.5)
    for k in range(5):
        # Chute na coxa (e na panturrilha): o "PÁ" mais alto da noite, canela na pele.
        s["chute_perna_%d" % (k + 1)] = level(impact(rng, 0.4, click_amp=0.4, slap=(800, 3600, 0.02, 1.0),
            reso=(1700, 1.4, 0.018, 0.65), thump=(180, 70, 0.012, 0.035, 0.7), flesh=(500, 0.026, 0.38),
            crack=(4200, 2.5, 0.004, 0.18), bone=[(330, 0.25, 0.03)], wet=0.1, body=(300, 1000, 0.022, 0.9), target=(35, 30, 30, 5)), TARGET["chute"])
    for k in range(4):
        # Chute no corpo: tapa largo e o tronco que afunda.
        s["chute_corpo_%d" % (k + 1)] = level(impact(rng, 0.5, click_amp=0.35, slap=(650, 3000, 0.026, 1.0),
            reso=(1400, 1.2, 0.022, 0.6), thump=(130, 45, 0.02, 0.08, 1.0), thump_drive=2.4, flesh=(380, 0.06, 0.6), wet=0.1, body=(250, 900, 0.03, 0.9), target=(55, 27, 16, 2)), TARGET["chute"])
    for k in range(3):
        # Chute na cabeça: tapa, estalo de osso e o tranco.
        s["chute_cabeca_%d" % (k + 1)] = level(impact(rng, 0.46, click_amp=0.4, slap=(700, 3200, 0.024, 1.0),
            reso=(1500, 1.3, 0.02, 0.6), thump=(210, 80, 0.012, 0.045, 0.8), thump_drive=2.4, flesh=(500, 0.03, 0.38),
            crack=(3600, 3.0, 0.005, 0.3), wet=0.1, body=(280, 1000, 0.026, 0.9), target=(45, 28, 24, 3)), TARGET["chute"])
    for k in range(3):
        # Joelhada: pancada funda, osso no osso.
        s["joelhada_%d" % (k + 1)] = level(impact(rng, 0.46, click_amp=0.3, click_lo=1500, slap=(500, 2000, 0.018, 0.6),
            reso=None, thump=(120, 45, 0.015, 0.07, 1.0), thump_drive=2.6, flesh=(400, 0.045, 0.45),
            bone=[(420, 0.4, 0.02), (980, 0.25, 0.012)], body=(220, 800, 0.03, 0.8), target=(65, 25, 9, 1)), TARGET["forte"])
    for k in range(3):
        # Cotovelada: "toc" de osso, curto e claro (é o golpe que abre o supercílio).
        s["cotovelada_%d" % (k + 1)] = level(impact(rng, 0.3, click_amp=0.45, click_lo=2500, slap=(1000, 3800, 0.012, 0.6),
            reso=None, thump=(230, 110, 0.008, 0.03, 0.6), flesh=(500, 0.02, 0.25),
            bone=[(950, 0.6, 0.018), (1900, 0.4, 0.012), (3000, 0.25, 0.008)], target=(30, 35, 30, 5)), TARGET["forte"] - 1.0)
    for k in range(4):
        # Por cima, no chão: o soco que encontra a cabeça encostada na lona (a lona responde).
        x = impact(rng, 0.42, click_amp=0.25, slap=(550, 2300, 0.018, 0.9), reso=(950, 1.2, 0.016, 0.5),
                   thump=(180, 70, 0.014, 0.04, 0.8), thump_drive=2.5, flesh=(480, 0.03, 0.42), wet=0.08, target=(50, 30, 17, 3))
        lona = soft_clip(sine_sweep(0.3, 95, 44, 0.02, 0.06, rng.u(0, 6)), 2.0) * 0.55 + burst(rng, 0.3, 280, 900, 0.025) * 0.35
        place(x, lona, n_of(0.005))
        s["gnp_%d" % (k + 1)] = level(match_bands(x, (55, 28, 15, 2), 8.0), TARGET["forte"])
    for k in range(4):
        # Soco na guarda: luva na luva (ou no antebraço), abafado.
        s["defesa_luva_%d" % (k + 1)] = level(impact(rng, 0.2, click_amp=0.1, click_lo=1500, slap=(250, 900, 0.016, 0.9),
            reso=(550, 1.2, 0.015, 0.4), thump=(170, 110, 0.01, 0.02, 0.5), flesh=None, wet=0.06, body=(250, 800, 0.016, 0.7), target=(40, 45, 13, 2)), TARGET["defesa"])
    for k in range(3):
        # Chute checado: canela na canela, "toc" duro.
        s["defesa_canela_%d" % (k + 1)] = level(impact(rng, 0.32, click_amp=0.35, slap=(900, 3200, 0.014, 0.6),
            reso=None, thump=(160, 80, 0.01, 0.03, 0.6), flesh=None,
            bone=[(520, 0.6, 0.03), (1200, 0.45, 0.02), (2400, 0.3, 0.012)], target=(30, 35, 30, 5)), TARGET["defesa"] + 3.0)
    for k in range(3):
        # Golpe no vento: o ar cortado (só nos golpes grandes que erram).
        d = rng.u(0.18, 0.28)
        x = noise(rng, d)
        h = len(x) // 2
        up_ = sweep_bp(x[:h], rng.u(500, 700), rng.u(1400, 1900), 1.3, 24)
        dn = sweep_bp(x[h:], rng.u(1400, 1900), rng.u(600, 800), 1.3, 24)
        y = np.concatenate([up_, dn]) * np.sin(np.pi * np.arange(len(x)) / len(x)) ** 2
        s["vento_%d" % (k + 1)] = level(fade(y), TARGET["vento"])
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
    """Sopro curto na hora do golpe (lutador de MMA solta o ar em cada golpe)."""
    if kind == "ts":
        d = rng.u(0.09, 0.14)
        n = n_of(d)
        fc = rng.u(5600, 6800) * (1.06 if fem else 1.0)
        s_ = bp(rng.n(n), fc * 0.7, min(10500.0, fc * 1.6), 2) + 0.6 * peak_bp(rng.n(n), fc, 2.5)
        s_ /= np.max(np.abs(s_)) + 1e-9
        e = env_adsr(n, 0.006, 0.025, 0.65, rng.u(0.04, 0.06))
        x = s_ * e
        place(x, 0.5 * click(rng, 0.004, 2500, 9000), 0)
    elif kind == "sh":
        d = rng.u(0.1, 0.16)
        n = n_of(d)
        fc = rng.u(2900, 3500) * (1.08 if fem else 1.0)
        s_ = bp(rng.n(n), fc * 0.65, fc * 2.0, 2) + 0.7 * peak_bp(rng.n(n), fc, 2.0)
        s_ /= np.max(np.abs(s_)) + 1e-9
        x = s_ * env_adsr(n, 0.01, 0.03, 0.6, rng.u(0.05, 0.07))
    else:
        # "hff"/"hup": ar com um fio de voz (mais agudo na lutadora).
        d = rng.u(0.1, 0.15)
        n = n_of(d)
        f0 = rng.u(200, 250) if fem else rng.u(105, 140)
        fs = (rng.u(650, 800), rng.u(1150, 1350), 2500.0)
        if fem:
            fs = (fs[0] * 1.15, fs[1] * 1.17, 2900.0)
        air = formants(bp(rng.n(n), 500, 4000, 2), fs, (180, 220, 300), (1.0, 0.6, 0.3))
        voice = formants(glottal(f0, n, rng), fs)
        air /= np.max(np.abs(air)) + 1e-9
        voice /= np.max(np.abs(voice)) + 1e-9
        x = (air + (0.35 if kind == "hup" else 0.16) * voice) * env_adsr(n, 0.008, 0.03, 0.55, 0.06)
    return level(trim_tail(reverb(fade(x, 0.001), arena_ir(), 0.05), 0.004), TARGET["sopro"])


def sopros(rng):
    s = {}
    kinds = ["ts", "ts", "sh", "hff", "ts", "hup"]
    for k, kind in enumerate(kinds):
        s["sopro_m_%d" % (k + 1)] = sopro(rng, kind, False)
    for k, kind in enumerate(kinds):
        s["sopro_f_%d" % (k + 1)] = sopro(rng, kind, True)
    return s


# --- Lona, grade, pés, batida ---------------------------------------------------------------------

def lona(rng, heavy):
    """Corpo jogado na lona: estrondo do tablado, o tapa da pele, o ar que sai do peito."""
    d = 0.8
    n = n_of(d)
    x = np.zeros(n)
    place(x, 1.0 * burst(rng, d, 800, 3000, 0.02), 0)
    boom = sine_sweep(d, rng.u(80, 92), rng.u(34, 40), 0.03, rng.u(0.12, 0.15) * (1.2 if heavy else 1.0), rng.u(0, 6))
    place(x, (1.15 if heavy else 1.0) * soft_clip(boom, 2.0), 0)
    place(x, 0.9 * reso_burst(rng, d, rng.u(200, 240), 2.0, 0.06), 0)
    place(x, 0.6 * reso_burst(rng, d, rng.u(440, 520), 3.0, 0.04), 0)
    place(x, 0.8 * burst(rng, d, 300, 1200, 0.04), 0)
    mat = lp(rng.n(n), 300.0, 2)
    place(x, 0.4 * mat / (np.max(np.abs(mat)) + 1e-9) * env_exp(n, 0.12, 0.002), 0)
    place(x, 0.22 * burst(rng, 0.2, 500, 1800, 0.06), n_of(0.012))
    for k in range(rng.i(1, 3)):
        place(x, rng.u(0.15, 0.3) * burst(rng, 0.08, 1000, 3000, 0.01), n_of(rng.u(0.05, 0.16)))
    x = match_bands(x, (72, 20, 7, 1), 10.0)
    x = reverb(x, arena_ir(), 0.15)
    return level(trim_tail(x, 0.003), TARGET["lona"] + (1.5 if heavy else 0.0))


def queda_ko(rng):
    """Corpo mole caindo: as costas e o quadril, a cabeça que quica, os braços que batem depois."""
    d = 1.0
    n = n_of(d)
    x = np.zeros(n)
    place(x, soft_clip(sine_sweep(d, rng.u(76, 86), 36, 0.03, 0.12, rng.u(0, 6)), 2.0), 0)
    place(x, 0.85 * reso_burst(rng, d, rng.u(220, 260), 2.0, 0.05), 0)
    place(x, 0.7 * burst(rng, d, 700, 2500, 0.018), 0)
    place(x, 0.8 * burst(rng, d, 280, 1100, 0.045), 0)
    hb = n_of(rng.u(0.07, 0.1))
    place(x, 0.45 * soft_clip(sine_sweep(0.2, 150, 80, 0.01, 0.03), 1.8) + 0.25 * burst(rng, 0.2, 900, 2600, 0.01), hb)
    for at in (rng.u(0.13, 0.17), rng.u(0.2, 0.26)):
        place(x, 0.3 * burst(rng, 0.1, 900, 2500, 0.012) + 0.2 * sine_sweep(0.1, 140, 90, 0.01, 0.02), n_of(at))
    x = match_bands(x, (72, 20, 7, 1), 10.0)
    x = reverb(x, arena_ir(), 0.16)
    return level(trim_tail(x, 0.003), TARGET["lona"])


def grade(rng):
    """Alguém prensado (ou jogado) na grade: a tela de arame chacoalha e o poste responde."""
    d = 1.0
    n = n_of(d)
    t = np.arange(n) / SR
    x = np.zeros(n)
    place(x, 0.7 * soft_clip(sine_sweep(d, rng.u(100, 120), 68, 0.02, 0.07), 1.8), 0)
    place(x, 0.3 * reso_burst(rng, d, rng.u(140, 165), 4.0, 0.15), 0)
    m = rng.i(45, 80)
    for k in range(m):
        at = min(0.85, rng.g.exponential(0.13))
        f = rng.u(1900, 6200)
        amp = rng.u(0.05, 0.22) * np.exp(-at / 0.25)
        modes = [(f, 1.0, rng.u(0.003, 0.012)), (f * rng.u(1.42, 1.58), 0.6, rng.u(0.002, 0.008)),
                 (f * rng.u(2.2, 2.45), 0.35, 0.003)]
        place(x, amp * modal(0.06, modes, rng), n_of(at))
    sh = bp(rng.n(n), 3000, 9000, 2)
    sh /= np.max(np.abs(sh)) + 1e-9
    # A tela vibra sem compasso: tremor de 12 a 25 Hz que muda o tempo todo.
    rate = rng.u(14, 20) * (1 + 0.35 * np.clip(lp(rng.n(n), 3.0, 1) * 30, -1, 1))
    trem = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(rate) / SR)
    place(x, 0.22 * sh * trem * np.exp(-t / 0.22), 0)
    x = match_bands(x, (40, 12, 28, 20), 10.0)
    x = reverb(x, arena_ir(), 0.12)
    return level(trim_tail(x, 0.003), TARGET["grade"])


def passo(rng):
    """Pé descalço na lona: arrasto curto e, às vezes, o chiado do giro."""
    d = 0.12
    x = 0.6 * burst(rng, d, 1200, 5000, rng.u(0.008, 0.014), 0.002)
    if rng.u(0, 1) > 0.5:
        f0 = rng.u(1700, 2100)
        sq = np.sin(2 * np.pi * np.cumsum(np.linspace(f0, f0 * rng.u(1.1, 1.25), n_of(d))) / SR) * env_exp(n_of(d), 0.018, 0.004)
        x = x + 0.18 * sq
    x = x + 0.3 * sine_sweep(d, 120, 90, 0.01, 0.015)
    return level(fade(x), TARGET["passo"])


def bate(rng):
    """Quem desiste bate três vezes (na lona ou no corpo de quem finaliza)."""
    x = np.zeros(n_of(0.8))
    at = 0.0
    for k in range(3):
        hit = 0.9 * burst(rng, 0.12, 900, 3200, 0.014) + 0.4 * sine_sweep(0.12, 160, 100, 0.01, 0.02)
        place(x, hit * rng.u(0.8, 1.0), n_of(at))
        at += rng.u(0.18, 0.24)
    x = match_bands(x, (35, 35, 27, 3), 10.0)
    x = reverb(x, arena_ir(), 0.1)
    return level(trim_tail(x, 0.003), TARGET["leve"])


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
    rng = Rng(156)
    groups = []
    if only in ("", "luta"):
        s = {}
        s.update(golpes(Rng(1561)))
        s.update(sopros(Rng(1562)))
        r = Rng(1563)
        for k in range(3):
            s["queda_lona_%d" % (k + 1)] = lona(r, False)
        for k in range(2):
            s["queda_arremesso_%d" % (k + 1)] = lona(r, True)
        for k in range(2):
            s["queda_ko_%d" % (k + 1)] = queda_ko(r)
        for k in range(3):
            s["grade_%d" % (k + 1)] = grade(r)
        for k in range(4):
            s["passo_%d" % (k + 1)] = passo(r)
        s["bate"] = bate(r)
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
