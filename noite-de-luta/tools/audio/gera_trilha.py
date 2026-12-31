"""Trilha do CagePulse (4.25): composta aqui, tocada com instrumentos gravados.

As faixas da 4.24 eram só síntese (guitarra de Karplus-Strong, metais de dente de serra). Estas
usam bateria, cordas, metais, piano, coro, baixo e guitarras gravados do banco FluidR3_GM (Frank
Wen, licença MIT), mais 808, subidas e estrondos de síntese. São mais longas (o tema tinha 55 s e
tocava em todos os menus), têm partes que entram e saem e foram equilibradas para o alto-falante
do celular. As composições são originais deste repositório.

Faixas (assets/audio/musica/, OGG em laço):
  tema       140 BPM, mi menor: abertura e menus. 4 compassos de introdução + 48 em laço.
  gestao     96 BPM, dó menor: telas de gestão (piano elétrico, baixo, bateria com balanço).
  academia   110 BPM, mi dórico: telas de gestão (baixo, guitarra limpa, metais, órgão).
  noite      150 BPM, ré menor: telas da noite de luta. 4 de introdução + 40 em laço.
  entrada    120 BPM, ré menor: entrada no octógono (tímpanos, cordas graves, metais, coro).
  entrada_rock 136, entrada_rua 92, entrada_latina 104, entrada_pista 128, entrada_cordas 112:
             a entrada de cada gênero (os BPM seguem Walkout.BPM, que marca os passos).
Vinhetas (assets/audio/efeitos/): win, lose, title, achievement.

Uso (na pasta noite-de-luta): python3 tools/audio/gera_trilha.py [--so=tema,noite,...]
"""
import os
import sys

import numpy as np

AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
sys.path.insert(0, os.path.join(AQUI, ".."))
import gera_musica as velha  # noqa: E402
from som_base import SR, Rng, bp, lp, n_of, report, save_ogg  # noqa: E402
from trilha import (CHINA, CLAP, CONGA_H, CONGA_L, COWBELL, CRASH, GUIRO, HAT, HAT_O, HAT_P, KICK, RIDE, RIM, SHAKER,  # noqa: E402
                    SNARE, SPLASH, TAMB, TIMBALE_H, TIMBALE_L, TOM_F, TOM_H, TOM_L, TOM_M, Faixa, chord, emenda, nn, root,
                    steps)

ROOT = os.path.join(AQUI, "..", "..")
OUT_MUS = os.path.join(ROOT, "assets", "audio", "musica")
OUT_FX = os.path.join(ROOT, "assets", "audio", "efeitos")

# Instrumentos General MIDI usados.
PIANO, EPIANO, VIBES, TUBULAR, ORGAN, ACCORDION, NYLON, STEEL, CLEAN, MUTED, OVERDRIVE, DIST = 0, 4, 11, 14, 17, 21, 24, 25, 27, 28, 29, 30
ACOUSTIC_BASS, FINGER_BASS, PICK_BASS, SLAP_BASS, SYNTH_BASS = 32, 33, 34, 36, 38
VIOLIN, CELLO, TREMOLO, PIZZ, HARP, TIMPANI, STRINGS, SLOW_STRINGS, CHOIR, ORCH_HIT = 40, 42, 44, 45, 46, 47, 48, 49, 52, 55
TRUMPET, TROMBONE, TUBA, MUTED_TRUMPET, HORN, BRASS, TENOR_SAX = 56, 57, 58, 59, 60, 61, 66
SAW_LEAD, POLY_PAD, TAIKO = 81, 90, 116


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def sub808(rng, midi, dur):
    """808 com harmônicos na faixa que o celular toca."""
    x = velha.bass808(rng, hz(midi), dur)
    low = lp(x, 220.0, 2)
    return x + 0.55 * bp(np.tanh(low * 6.0), 250.0, 900.0, 2)


def melody(bar0, phrase, octave=0, vel=96, legato=0.95):
    """phrase: [(compasso, batida, duração, nota)] relativo a bar0."""
    return [((bar0 + b) * 4 + q, d * legato, nn(name) + 12 * octave, vel) for b, q, d, name in phrase]


def chord_notes(bar, sym, octave, beat=0.0, dur=4.0, vel=84, spread=False):
    notes = chord(sym, octave)
    if spread and len(notes) >= 3:
        notes = [notes[0], notes[2], notes[1] + 12] + notes[3:]
    return [(bar * 4 + beat, dur, p, vel) for p in notes]


def hat_roll(bar, beat, n, v0=50, v1=105, pitch=HAT):
    return [(bar * 4 + beat + k / n, 0.1, pitch, v0 + (v1 - v0) * k / max(1, n - 1)) for k in range(n)]


def fill(bar, kind=0):
    """Virada de tons no último tempo (ou nos dois últimos)."""
    seq = [[TOM_H, TOM_H, TOM_M, TOM_M, TOM_L, TOM_L, TOM_F, TOM_F],
           [SNARE, SNARE, TOM_H, TOM_M, SNARE, TOM_L, TOM_F, TOM_F],
           [SNARE, TOM_H, SNARE, TOM_M, SNARE, TOM_L, SNARE, TOM_F]][kind % 3]
    return [(bar * 4 + 2 + k * 0.25, 0.2, p, 78 + 5 * k) for k, p in enumerate(seq)]


# --- Tema: abertura e menus ----------------------------------------------------------------------

TEMA_A = ["Em", "Em", "C", "D", "Em", "G", "C", "B"]
TEMA_E = ["Em", "C", "G", "D", "Em", "C", "G", "B"]
TEMA_MEL = [
    (0, 0, 1.5, "B4"), (0, 1.5, 0.5, "E5"), (0, 2, 1, "G5"), (0, 3, 1, "F#5"), (1, 0, 1.5, "E5"), (1, 1.5, 0.5, "D5"), (1, 2, 2, "E5"),
    (2, 0, 1.5, "C5"), (2, 1.5, 0.5, "E5"), (2, 2, 1, "G5"), (2, 3, 1, "F#5"), (3, 0, 1.5, "A5"), (3, 1.5, 0.5, "G5"), (3, 2, 2, "F#5"),
    (4, 0, 1.5, "B5"), (4, 1.5, 0.5, "A5"), (4, 2, 1, "G5"), (4, 3, 1, "E5"), (5, 0, 1.5, "D5"), (5, 1.5, 0.5, "G5"), (5, 2, 2, "B5"),
    (6, 0, 1, "C6"), (6, 1, 1, "B5"), (6, 2, 1, "A5"), (6, 3, 1, "G5"), (7, 0, 2, "F#5"), (7, 2, 1, "D#5"), (7, 3, 1, "B4")]
TEMA_MEL_E = [
    (0, 0, 2, "E5"), (0, 2, 1, "G5"), (0, 3, 1, "B5"), (1, 0, 3, "C6"), (1, 3, 1, "B5"),
    (2, 0, 2, "D6"), (2, 2, 1, "B5"), (2, 3, 1, "G5"), (3, 0, 3, "A5"), (3, 3, 1, "F#5"),
    (4, 0, 2, "E5"), (4, 2, 1, "G5"), (4, 3, 1, "B5"), (5, 0, 2, "C6"), (5, 2, 2, "E6"),
    (6, 0, 1.5, "D6"), (6, 1.5, 0.5, "B5"), (6, 2, 2, "G5"), (7, 0, 2, "F#5"), (7, 2, 2, "B5")]


def tema():
    f = Faixa(140, 52, 4201, intro_bars=4)
    r = f.rng
    kick, snare, hats, perc, sub, bass, ost, pad, choir, mel, mel2, stab, piano, bell, tai, low = ([] for _ in range(16))
    fx = []
    # Introdução: estrondo, sino, metal grave que cresce, taikos chamando.
    fx.append((0, velha.boom(r, 3.0), 1.0))
    bell.append((0, 6, nn("E4"), 110))
    bell.append((8, 6, nn("B4"), 96))
    low += [(0, 15.5, nn("E1"), 70), (0, 15.5, nn("E2"), 78), (8, 7.5, nn("B2"), 84)]
    pad += chord_notes(0, "Em", 3, 0, 15.5, 60)
    for q in (8, 9.5, 11, 12, 13, 13.5, 14, 14.5, 15, 15.25, 15.5, 15.75):
        tai.append((q, 0.4, nn("G2") if q % 1 == 0 else nn("C3"), 70 + 3.5 * q))
    fx.append((8, velha.riser(r, f.sec(8), 250.0, 7000.0), 0.8))
    for L in range(48):
        b = L + 4
        sec = L // 8
        sym = (TEMA_E if sec == 4 else TEMA_A)[L % 8]
        r1, r2 = root(sym, 1), root(sym, 2)
        full = sec in (1, 3, 4)
        if sec != 2:
            kick += steps("x.....x...x....." if L % 2 == 0 else "x..x..x.....x.x.", KICK, b, 112)
            snare += steps("........x.......", SNARE, b, 108) + steps("........x.......", CLAP, b, 96)
            hats += steps("x.x.x.x.x.x.x.x.", HAT, b, 74, accent=[1.0, 0.6, 0.8, 0.6])
            if L % 4 == 3:
                hats += hat_roll(b, 3.0, 8) if L % 8 == 3 else hat_roll(b, 3.5, 6, 60, 110)
            if L % 2 == 1:
                hats.append((b * 4 + 3.5, 0.4, HAT_O, 80))
            if full:
                hats += steps(".x.x.x.x.x.x.x.x", HAT, b, 46)
                perc += steps("....x.......x...", TAMB, b, 70)
            for q, d in ((0, 1.4), (1.5, 0.9), (2.5, 1.4)) if L % 2 == 0 else ((0, 0.7), (0.75, 0.7), (1.5, 1.4), (3, 0.45), (3.5, 0.45)):
                sub.append((b * 4 + q, sub808(r, r1, f.sec(d)), 1.0))
                bass.append((b * 4 + q, d * 0.9, r2, 96))
            if L % 8 == 7:
                snare += [(b * 4 + 3 + k * 0.25, 0.2, SNARE, 70 + 12 * k) for k in range(4)]
        else:
            kick += steps("x.........x.....", KICK, b, 96)
            snare += steps("........x.......", RIM, b, 96)
            hats += steps("..x...x...x...x.", HAT_P, b, 60)
            bass.append((b * 4, 3.6, r2, 84))
            arp = chord(sym, 4)
            arp = [arp[0], arp[1], arp[2], arp[0] + 12, arp[2], arp[1], arp[0] + 12, arp[2]]
            piano += [(b * 4 + k * 0.5, 0.55, p, 70 + (12 if k % 4 == 0 else 0)) for k, p in enumerate(arp)]
            piano.append((b * 4, 3.8, r2, 76))
        # Cordas em pizzicato: o motor da faixa.
        fifth = r2 + 19
        degs = [r2 + 12, r2 + 12, fifth, r2 + 12, r2 + 12, fifth, r2 + 12, r2 + 24]
        if sec != 2:
            ost += [(b * 4 + k * 0.5, 0.3, p, 86 if k % 2 == 0 else 70) for k, p in enumerate(degs)]
            if full:
                ost += [(b * 4 + k * 0.5 + 0.25, 0.2, p, 52) for k, p in enumerate(degs)]
        pad += chord_notes(b, sym, 3, 0, 4.0, 62 if sec in (0, 5) else 72, spread=True)
        if sec in (1, 3, 4):
            choir += chord_notes(b, sym, 4, 0, 4.0, 70)
        if sec in (3, 4):
            stab += [n for q in (0, 0.75, 1.5) for n in chord_notes(b, sym, 3, q, 0.4, 100)]
        if L % 8 == 0:
            bell.append((b * 4, 6, nn("E5") if sec != 4 else nn("B4"), 92))
            if sec in (0, 3, 4):
                fx.append((b * 4, velha.boom(r, 2.5), 0.8))
        if sec == 4:
            tai += steps("x..x..x.x..x.xx.", nn("A2"), b, 96, accent=[1.0, 0.8, 0.9, 0.75])
    for sec, phrase, vel in ((1, TEMA_MEL, 92), (3, TEMA_MEL, 104), (4, TEMA_MEL_E, 108)):
        mel += melody(4 + sec * 8, phrase, 0, vel)
        if sec >= 3:
            mel2 += melody(4 + sec * 8, phrase, -1, 96)
    # Última parte: a melodia volta sozinha no piano, uma oitava acima, e a subida devolve ao laço.
    piano += melody(4 + 40, TEMA_MEL[:14], 0, 78)
    fx.append((4 + 22 * 4 - 4, velha.riser(r, f.sec(8), 300.0, 8000.0), 0.9))
    fx.append(((4 + 46) * 4, velha.riser(r, f.sec(8), 300.0, 6000.0), 0.6))
    crash = [((4 + s * 8) * 4, 2.0, CRASH, 96) for s in (0, 1, 3, 4, 5)] + [((4 + 32) * 4, 2.0, CHINA, 84)]
    f.drums("bumbo", kick, -17.0, kit=16, rev=0.04)
    f.drums("caixa", snare, -19.0, kit=16, rev=0.22)
    f.drums("pratos", hats + crash, -27.0, kit=25, rev=0.08, lo=400)
    f.drums("pandeiro", perc, -30.0, rev=0.2)
    f.synth("808", sub, -19.5, hi=1400)
    f.inst("baixo", SYNTH_BASS, bass, -24.0, lo=90, hi=2200, duck=0.25, rev=0.0)
    f.inst("pizzicato", PIZZ, ost, -22.5, pan=-0.15, rev=0.3, lo=110)
    f.inst("cordas", STRINGS, pad, -25.0, rev=0.45, lo=160, duck=0.2, width=1.3)
    f.inst("coro", CHOIR, choir, -25.5, rev=0.5, lo=200, duck=0.15)
    f.inst("metais", BRASS, mel, -20.0, pan=0.1, rev=0.38, lo=180)
    f.inst("trompas", HORN, mel2, -23.0, pan=-0.2, rev=0.45, lo=120)
    f.inst("ataques", BRASS, stab, -23.5, pan=0.2, rev=0.3, lo=150)
    f.inst("piano", PIANO, piano, -21.5, pan=-0.1, rev=0.35, lo=100)
    f.inst("sino", TUBULAR, bell, -24.0, rev=0.55)
    f.inst("taiko", TAIKO, tai, -19.5, rev=0.35, hi=3000, drive=0.3)
    f.inst("graves", TROMBONE, low, -22.0, rev=0.4, lo=40)
    f.synth("efeitos", fx, -23.0, rev=0.3)
    return f.mix(-15.5, loop_from=f.sec(16)), f.sec(16)


# --- Noite: telas da noite de luta ----------------------------------------------------------------

NOITE_A = ["Dm", "Dm", "Bb", "C", "Dm", "F", "Gm", "A"]
NOITE_V = ["Dm", "Bb", "F", "C", "Dm", "Bb", "Gm", "A"]
NOITE_MEL = [
    (0, 0, 1, "A4"), (0, 1, 1, "D5"), (0, 2, 1.5, "F5"), (0, 3.5, 0.5, "E5"), (1, 0, 2, "D5"), (1, 2, 1, "C5"), (1, 3, 1, "D5"),
    (2, 0, 1, "Bb4"), (2, 1, 1, "D5"), (2, 2, 1.5, "F5"), (2, 3.5, 0.5, "G5"), (3, 0, 2, "E5"), (3, 2, 2, "C5"),
    (4, 0, 1, "D5"), (4, 1, 1, "F5"), (4, 2, 1.5, "A5"), (4, 3.5, 0.5, "G5"), (5, 0, 2, "F5"), (5, 2, 1, "A5"), (5, 3, 1, "C6"),
    (6, 0, 1.5, "Bb5"), (6, 1.5, 0.5, "A5"), (6, 2, 2, "G5"), (7, 0, 2, "E5"), (7, 2, 1, "C#5"), (7, 3, 1, "A4")]
NOITE_MEL_V = [
    (0, 0, 3, "D6"), (0, 3, 1, "A5"), (1, 0, 3, "Bb5"), (1, 3, 1, "D6"), (2, 0, 2, "C6"), (2, 2, 2, "A5"), (3, 0, 3, "G5"), (3, 3, 1, "E5"),
    (4, 0, 3, "F5"), (4, 3, 1, "A5"), (5, 0, 3, "Bb5"), (5, 3, 1, "D6"), (6, 0, 2, "D6"), (6, 2, 2, "Bb5"), (7, 0, 2, "A5"), (7, 2, 2, "C#6")]


def noite():
    f = Faixa(150, 44, 4202, intro_bars=4)
    r = f.rng
    kick, snare, hats, toms, bass, chug, gl, gr, pad, choir, lead, brass, bell = ([] for _ in range(13))
    fx = [(0, velha.boom(r, 3.0), 1.0), (8, velha.riser(r, f.sec(8), 300.0, 7000.0), 0.8)]
    gl += [(0, 15.5, nn("D2"), 80), (0, 15.5, nn("A2"), 80)]
    gr += [(0, 15.5, nn("D2"), 80), (0, 15.5, nn("D3"), 80)]
    bell.append((0, 6, nn("D5"), 100))
    for k in range(32):
        toms.append((8 + k * 0.25, 0.2, [TOM_F, TOM_F, TOM_L, TOM_F][k % 4] if k < 24 else [TOM_M, TOM_L, TOM_F, SNARE][k % 4], 56 + 2 * k))
    for L in range(40):
        b = L + 4
        sec = L // 8
        sym = (NOITE_V if sec == 4 else NOITE_A)[L % 8]
        r2 = root(sym, 2)
        half = sec == 2
        last = L % 8 == 7
        if half:
            kick += steps("x.........x.....", KICK, b, 112)
            snare += steps("........x.......", SNARE, b, 112)
            toms += steps("x.x.x.x.x.x.x.x.", TOM_F, b, 62, accent=[1.0, 0.7, 0.85, 0.7])
        else:
            kick += steps("x.....x.x.....x." if L % 2 == 0 else "x.....x.x..x....", KICK, b, 112)
            if last:
                snare += steps("....x...", SNARE, b, 110)
                toms += fill(b, L // 8)
            else:
                snare += steps("....x.......x...", SNARE, b, 110)
            hats += steps("x.x.x.x.x.x.x.x.", HAT_O if sec >= 3 else HAT, b, 78 if sec < 3 else 60, accent=[1.0, 0.7])
            if sec >= 3:
                hats += steps("x...x...x...x...", RIDE, b, 70)
        if L % 8 == 0:
            hats.append((b * 4, 2.0, CRASH, 100))
            fx.append((b * 4, velha.boom(r, 2.2), 0.7 if sec in (0, 3, 4) else 0.0))
        # Guitarra abafada em colcheias (a locomotiva) e acordes de quinta sustentados dos dois lados.
        for k in range(8):
            if half and k % 2:
                continue
            v = 100 if k % 2 == 0 else 84
            chug += [(b * 4 + k * 0.5, 0.32, r2, v), (b * 4 + k * 0.5, 0.32, r2 + 7, v - 6)]
            bass.append((b * 4 + k * 0.5, 0.42, r2 - 12 if r2 >= nn("F2") else r2, v))
        gl += [(b * 4, 3.9, r2, 92), (b * 4, 3.9, r2 + 7, 88)]
        gr += [(b * 4, 3.9, r2, 92), (b * 4, 3.9, r2 + 12, 86)]
        if sec >= 1:
            pad += chord_notes(b, sym, 4, 0, 4.0, 70, spread=True)
        if sec in (2, 4):
            choir += chord_notes(b, sym, 4, 0, 4.0, 76)
    lead += melody(4 + 8, NOITE_MEL, 0, 100) + melody(4 + 32, NOITE_MEL_V, 0, 106)
    brass += melody(4 + 24, NOITE_MEL, 0, 104) + melody(4 + 32, NOITE_MEL_V, -1, 96)
    lead += melody(4 + 16, [(0, 0, 4, "D5"), (1, 0, 4, "F5"), (2, 0, 4, "Bb5"), (3, 0, 4, "G5"), (4, 0, 4, "A5"), (5, 0, 4, "C6"),
                            (6, 0, 4, "D6"), (7, 0, 4, "C#6")], 0, 84)
    fx.append(((4 + 22) * 4, velha.riser(r, f.sec(8), 300.0, 8000.0), 0.9))
    fx.append(((4 + 38) * 4, velha.riser(r, f.sec(8), 300.0, 6000.0), 0.6))
    f.drums("bumbo", kick, -17.0, kit=16, rev=0.05)
    f.drums("caixa", snare, -18.5, kit=16, rev=0.25)
    f.drums("pratos", hats, -26.0, kit=16, rev=0.12, lo=350)
    f.drums("tons", toms, -20.5, kit=16, rev=0.3)
    f.inst("baixo", PICK_BASS, bass, -20.5, hi=2500, rev=0.0, drive=0.2)
    f.inst("abafada", MUTED, chug, -21.0, pan=0.0, rev=0.1, lo=90, hi=4200, drive=0.7)
    f.inst("guitarra E", DIST, gl, -23.0, pan=-0.55, rev=0.15, lo=100, hi=5000, drive=0.4)
    f.inst("guitarra D", OVERDRIVE, gr, -23.0, pan=0.55, rev=0.15, lo=100, hi=5000, drive=0.5)
    f.inst("cordas", STRINGS, pad, -25.5, rev=0.45, lo=200, width=1.3)
    f.inst("coro", CHOIR, choir, -25.0, rev=0.5, lo=200)
    f.inst("solo", OVERDRIVE, lead, -20.5, pan=0.1, rev=0.4, lo=250, hi=6500, drive=0.35)
    f.inst("metais", BRASS, brass, -21.5, pan=-0.15, rev=0.4, lo=180)
    f.inst("sino", TUBULAR, bell, -24.0, rev=0.5)
    f.synth("efeitos", fx, -23.0, rev=0.3)
    return f.mix(-15.5, loop_from=f.sec(16)), f.sec(16)


# --- Gestão: piano elétrico e balanço -------------------------------------------------------------

GEST_A = ["Cm7", "Abmaj7", "Fm7", "G7"]
GEST_B = ["Abmaj7", "Bb", "Cm7", "Cm7", "Abmaj7", "Bb", "G7", "G7"]
GEST_VIB = [
    (0, 0, 1, "G4"), (0, 1, 0.5, "Bb4"), (0, 1.5, 1.5, "C5"), (0, 3.5, 0.5, "Eb5"), (1, 0, 2, "C5"), (1, 2.5, 0.5, "Bb4"), (1, 3, 1, "Ab4"),
    (2, 0, 1, "F4"), (2, 1, 0.5, "Ab4"), (2, 1.5, 1.5, "C5"), (2, 3.5, 0.5, "Eb5"), (3, 0, 1.5, "D5"), (3, 1.5, 0.5, "B4"), (3, 2, 2, "G4"),
    (4, 0, 1, "C5"), (4, 1, 0.5, "Eb5"), (4, 1.5, 1.5, "G5"), (4, 3.5, 0.5, "F5"), (5, 0, 2, "Eb5"), (5, 2.5, 0.5, "C5"), (5, 3, 1, "Bb4"),
    (6, 0, 1, "Ab4"), (6, 1, 0.5, "C5"), (6, 1.5, 1.5, "F5"), (6, 3.5, 0.5, "Eb5"), (7, 0, 1.5, "D5"), (7, 1.5, 0.5, "F5"), (7, 2, 2, "G5")]
GEST_TRP = [
    (0, 0, 2, "Eb5"), (0, 2, 1, "C5"), (0, 3, 1, "Eb5"), (1, 0, 2, "F5"), (1, 2, 2, "D5"), (2, 0, 3, "G5"), (2, 3, 1, "Eb5"), (3, 0, 3, "C5"),
    (4, 0, 2, "Eb5"), (4, 2, 1, "C5"), (4, 3, 1, "Eb5"), (5, 0, 2, "F5"), (5, 2, 2, "Bb5"), (6, 0, 3, "G5"), (6, 3, 1, "F5"), (7, 0, 3, "D5")]


def gestao():
    f = Faixa(96, 32, 4203)
    kick, snare, hats, perc, bass, keys, vib, trp, pad = ([] for _ in range(9))
    for b in range(32):
        sec = b // 8
        sym = GEST_B[b % 8] if sec == 2 else GEST_A[b % 4]
        r2 = root(sym, 2)
        kick += steps("x.....x...x....." if b % 2 == 0 else "x..x......x..x..", KICK, b, 104)
        snare += steps("....x.......x...", RIM if sec == 0 else SNARE, b, 96)
        if sec > 0:
            snare += steps(".......-.-......", SNARE, b, 70)
        hats += steps("x.x.x.x.x.x.x.x.", HAT, b, 72, accent=[1.0, 0.65]) + steps(".-.-.-.-.-.-.-.-", HAT, b, 56)
        if b % 4 == 3:
            hats.append((b * 4 + 3.5, 0.4, HAT_O, 76))
        if sec >= 1:
            perc += steps("x.x.x.x.x.x.x.x.", SHAKER, b, 50, accent=[1.0, 0.7])
        if b % 8 == 7:
            snare += [(b * 4 + 3 + k * 0.25, 0.2, SNARE, 64 + 10 * k) for k in range(4)]
        fifth = r2 + 7
        bass += [(b * 4, 1.2, r2, 100), (b * 4 + 1.5, 0.4, r2 + 12, 84), (b * 4 + 2, 0.9, fifth, 92),
                 (b * 4 + 3.5, 0.4, r2, 78)]
        for q, d, v in ((0, 1.4, 82), (1.5, 0.9, 70), (3, 0.9, 76)):
            keys += chord_notes(b, sym, 3, q, d, v, spread=True)
        if sec == 2 or (sec == 3 and b % 8 < 6):
            pad += chord_notes(b, sym, 4, 0, 4.0, 62)
    vib += melody(8, GEST_VIB, 0, 88) + melody(24, GEST_VIB[14:], 0, 80, )
    vib = [(t, d, p, v) for t, d, p, v in vib if t < 32 * 4]
    trp += melody(16, GEST_TRP, 0, 90) + melody(24, GEST_VIB[:14], 0, 84)
    f.drums("bumbo", kick, -18.0, kit=0, rev=0.05, swing=0.16)
    f.drums("caixa", snare, -20.5, kit=0, rev=0.2, swing=0.16)
    f.drums("pratos", hats, -27.5, kit=0, rev=0.08, lo=400, swing=0.16)
    f.drums("ganza", perc, -31.0, kit=0, rev=0.1, swing=0.16)
    f.inst("baixo", FINGER_BASS, bass, -19.5, hi=2600, rev=0.0, drive=0.25)
    f.inst("piano eletrico", EPIANO, keys, -20.5, pan=-0.15, rev=0.3, lo=120, width=1.2)
    f.inst("vibrafone", VIBES, vib, -22.0, pan=0.25, rev=0.45)
    f.inst("trompete", MUTED_TRUMPET, trp, -21.5, pan=-0.05, rev=0.4, lo=200)
    f.inst("cordas", SLOW_STRINGS, pad, -26.5, rev=0.5, lo=220, width=1.3)
    return f.mix(-16.0, loop_from=0.0, rt60=1.5), 0.0


# --- Academia: baixo, guitarra limpa e metais -----------------------------------------------------

ACAD = ["Em7", "A7", "Em7", "A7", "Cmaj7", "D", "Em7", "B7"]
ACAD_SAX = [
    (0, 0, 0.5, "B4"), (0, 0.5, 0.5, "D5"), (0, 1, 1.5, "E5"), (0, 3, 1, "D5"), (1, 0, 1, "C#5"), (1, 1, 1, "A4"), (1, 2, 2, "E5"),
    (2, 0, 0.5, "B4"), (2, 0.5, 0.5, "D5"), (2, 1, 1.5, "E5"), (2, 3, 1, "G5"), (3, 0, 1, "F#5"), (3, 1, 1, "E5"), (3, 2, 2, "C#5"),
    (4, 0, 1.5, "E5"), (4, 1.5, 0.5, "G5"), (4, 2, 2, "B5"), (5, 0, 1.5, "A5"), (5, 1.5, 0.5, "F#5"), (5, 2, 2, "D5"),
    (6, 0, 1, "E5"), (6, 1, 1, "G5"), (6, 2, 1, "B5"), (6, 3, 1, "A5"), (7, 0, 2, "F#5"), (7, 2, 2, "D#5")]


def academia():
    f = Faixa(110, 32, 4204)
    kick, snare, hats, perc, bass, gtr, organ, stab, sax, trp = ([] for _ in range(10))
    for b in range(32):
        sec = b // 8
        sym = ACAD[b % 8]
        r2 = root(sym, 2)
        kick += steps("x..x..x...x....." if b % 2 == 0 else "x..x......x.x...", KICK, b, 108)
        snare += steps("....x..-.-..x...", SNARE, b, 104)
        hats += steps("xoxoxoxoxoxoxo.." if b % 2 else "xoxoxoxoxoxoxoxo", HAT, b, 70)
        if b % 2:
            hats.append((b * 4 + 3.5, 0.4, HAT_O, 78))
        if sec >= 1:
            perc += steps("..x..x.x..x..x..", CONGA_H, b, 72) + steps("........x......x", CONGA_L, b, 76)
        if sec == 3:
            perc += steps("x...x...x...x...", COWBELL, b, 66)
        if b % 8 == 7:
            snare += fill(b, 1)
        bass += [(b * 4, 0.4, r2, 104), (b * 4 + 0.75, 0.2, r2, 84), (b * 4 + 1.5, 0.2, r2 + 12, 96), (b * 4 + 2, 0.4, r2, 100),
                 (b * 4 + 2.75, 0.2, r2 + 7, 86), (b * 4 + 3.5, 0.2, r2 + 12, 96)]
        ch = chord(sym, 4)
        for i, c in enumerate("..x.x..x..x.x..x"):
            if c == "x":
                gtr += [(b * 4 + i * 0.25, 0.12, p, 84 if i % 4 == 2 else 72) for p in ch[:3]]
        if sec >= 1:
            organ += chord_notes(b, sym, 3, 0, 4.0, 64)
        if sec in (1, 3) and b % 2 == 0:
            stab += [n for q, d in ((0, 0.3), (1.5, 0.3), (3.5, 0.45)) for n in chord_notes(b, sym, 4, q, d, 100)]
    sax += melody(16, ACAD_SAX, 0, 96) + melody(24, ACAD_SAX, 0, 100)
    trp += melody(24, ACAD_SAX, 0, 88)
    f.drums("bumbo", kick, -17.5, kit=0, rev=0.05)
    f.drums("caixa", snare, -19.5, kit=0, rev=0.2)
    f.drums("pratos", hats, -27.0, kit=0, rev=0.08, lo=400)
    f.drums("percussao", perc, -26.0, kit=0, pan=0.3, rev=0.2)
    f.inst("baixo", SLAP_BASS, bass, -19.0, hi=3500, rev=0.0, drive=0.2)
    f.inst("guitarra", CLEAN, gtr, -22.5, pan=0.4, rev=0.2, lo=200)
    f.inst("orgao", ORGAN, organ, -26.0, pan=-0.3, rev=0.3, lo=180)
    f.inst("metais", BRASS, stab, -21.5, pan=-0.2, rev=0.3, lo=200)
    f.inst("sax", TENOR_SAX, sax, -20.5, pan=0.05, rev=0.38, lo=180)
    f.inst("trompete", TRUMPET, trp, -23.5, pan=-0.25, rev=0.38, lo=200)
    return f.mix(-16.0, loop_from=0.0, rt60=1.4), 0.0


# --- Entradas no octógono -------------------------------------------------------------------------

ENT = ["Dm", "Dm", "Bb", "A", "Dm", "Dm", "Gm", "A"]
ENT_MEL = [
    (0, 0, 1.5, "D5"), (0, 1.5, 0.5, "E5"), (0, 2, 1, "F5"), (0, 3, 1, "A5"), (1, 0, 3, "G5"), (1, 3, 1, "F5"),
    (2, 0, 1.5, "F5"), (2, 1.5, 0.5, "G5"), (2, 2, 2, "Bb5"), (3, 0, 2, "A5"), (3, 2, 2, "E5"),
    (4, 0, 1.5, "D5"), (4, 1.5, 0.5, "E5"), (4, 2, 1, "F5"), (4, 3, 1, "A5"), (5, 0, 2, "D6"), (5, 2, 2, "A5"),
    (6, 0, 1.5, "Bb5"), (6, 1.5, 0.5, "A5"), (6, 2, 2, "G5"), (7, 0, 2, "A5"), (7, 2, 2, "C#6")]


def entrada():
    f = Faixa(120, 16, 4205)
    r = f.rng
    timp, tai, snare, ost, horns, brass, choir, bell, low, crash = ([] for _ in range(10))
    fx = [(0, velha.boom(r, 2.5), 1.0), (24, velha.riser(r, f.sec(8), 300.0, 7000.0), 0.7), (56, velha.riser(r, f.sec(8), 300.0, 6000.0), 0.6)]
    for b in range(16):
        sym = ENT[b % 8]
        r2 = root(sym, 2)
        timp += [(b * 4, 1.5, r2, 104), (b * 4 + 2, 1.0, r2, 88)] + ([(b * 4 + 3, 0.5, r2 + 7, 84), (b * 4 + 3.5, 0.5, r2 + 7, 92)] if b % 2 else [])
        pat = "x.......x......." if b < 4 else ("x..x..x.x..x..x." if b < 8 else "x.xx.xx.x.xx.xxx")
        tai += steps(pat, nn("A2"), b, 100, accent=[1.0, 0.75, 0.85, 0.7])
        if b >= 8:
            snare += steps("x.xxx.xxx.xxx.xx", SNARE, b, 60, accent=[1.0, 0.6, 0.7, 0.6])
            choir += chord_notes(b, sym, 4, 0, 4.0, 78)
            if b % 4 == 0:
                crash.append((b * 4, 2.0, CRASH, 96))
        ost += [(b * 4 + k * 0.5, 0.3, r2 + (12 if k % 2 == 0 else 19), 92 if k % 2 == 0 else 76) for k in range(8)]
        low += [(b * 4, 3.9, r2 - 12 if r2 >= nn("F2") else r2, 80)]
        if b >= 4:
            horns += chord_notes(b, sym, 3, 0, 4.0, 82, spread=True)
        if b % 4 == 0:
            bell.append((b * 4, 5, nn("D5"), 96))
    brass += melody(8, ENT_MEL, 0, 104)
    f.inst("timpano", TIMPANI, timp, -19.0, rev=0.4)
    f.inst("taiko", TAIKO, tai, -18.5, rev=0.35, hi=3000, drive=0.3)
    f.drums("caixa", snare + crash, -24.0, kit=48, rev=0.3)
    f.inst("pizzicato", PIZZ, ost, -21.5, pan=-0.15, rev=0.3)
    f.inst("cellos", CELLO, [(t, 0.4, p - 12, v) for t, d, p, v in ost if p % 12 == root(ENT[int(t // 4) % 8], 2) % 12], -22.5, pan=0.2, rev=0.3)
    f.inst("graves", TUBA, low, -22.0, rev=0.35)
    f.inst("trompas", HORN, horns, -22.5, pan=-0.2, rev=0.45, lo=120)
    f.inst("metais", BRASS, brass, -19.5, pan=0.1, rev=0.4, lo=180)
    f.inst("coro", CHOIR, choir, -24.0, rev=0.5, lo=200)
    f.inst("sino", TUBULAR, bell, -23.5, rev=0.55)
    f.synth("efeitos", fx, -23.0, rev=0.3)
    return f.mix(-15.5, loop_from=0.0, rt60=2.2), 0.0


ROCK_RIFF = [0, 0, 3, 0, 5, 0, 7, 5]
ROCK_ROOTS = ["E", "E", "E", "E", "C", "C", "D", "D"]
ROCK_MEL = [
    (0, 0, 1, "E5"), (0, 1, 0.5, "G5"), (0, 1.5, 1.5, "A5"), (0, 3, 1, "B5"), (1, 0, 2, "G5"), (1, 2, 2, "E5"),
    (2, 0, 1, "E5"), (2, 1, 0.5, "G5"), (2, 1.5, 1.5, "A5"), (2, 3, 1, "D6"), (3, 0, 4, "B5"),
    (4, 0, 2, "C6"), (4, 2, 1, "B5"), (4, 3, 1, "G5"), (5, 0, 2, "E5"), (5, 2, 2, "G5"),
    (6, 0, 2, "A5"), (6, 2, 1, "F#5"), (6, 3, 1, "D5"), (7, 0, 4, "E5")]


def entrada_rock():
    f = Faixa(136, 16, 4206)
    kick, snare, hats, toms, bass, chug, gl, gr, lead = ([] for _ in range(9))
    for b in range(16):
        r2 = root(ROCK_ROOTS[b % 8] + "5", 2)
        kick += steps("x...x.x.x...x.x.", KICK, b, 112)
        if b % 8 == 7:
            snare += steps("....x...", SNARE, b, 110)
            toms += fill(b, b // 8)
        else:
            snare += steps("....x.......x...", SNARE, b, 110)
        hats += steps("x.x.x.x.x.x.x.x.", HAT_O if b >= 8 else HAT, b, 70, accent=[1.0, 0.7])
        if b % 4 == 0:
            hats.append((b * 4, 2.0, CRASH, 100))
        for k, iv in enumerate(ROCK_RIFF):
            v = 104 if k % 2 == 0 else 88
            chug += [(b * 4 + k * 0.5, 0.36, r2 + iv, v), (b * 4 + k * 0.5, 0.36, r2 + iv + 7, v - 8)]
            bass.append((b * 4 + k * 0.5, 0.42, r2 + iv, v))
        gl += [(b * 4, 3.9, r2, 90), (b * 4, 3.9, r2 + 7, 86)]
        gr += [(b * 4, 3.9, r2 + 12, 88), (b * 4, 3.9, r2 + 7, 86)]
    lead += melody(8, ROCK_MEL, 0, 104)
    f.drums("bumbo", kick, -17.0, kit=16, rev=0.05)
    f.drums("caixa", snare, -18.5, kit=16, rev=0.25)
    f.drums("pratos", hats, -25.5, kit=16, rev=0.12, lo=350)
    f.drums("tons", toms, -20.0, kit=16, rev=0.3)
    f.inst("baixo", PICK_BASS, bass, -20.0, hi=2500, rev=0.0, drive=0.25)
    f.inst("abafada", MUTED, chug, -20.5, rev=0.1, lo=90, hi=4200, drive=0.75)
    f.inst("guitarra E", DIST, gl, -22.5, pan=-0.55, rev=0.15, lo=100, hi=5000, drive=0.4)
    f.inst("guitarra D", OVERDRIVE, gr, -22.5, pan=0.55, rev=0.15, lo=100, hi=5000, drive=0.5)
    f.inst("solo", OVERDRIVE, lead, -20.0, pan=0.1, rev=0.4, lo=250, hi=6500, drive=0.35)
    return f.mix(-15.5, loop_from=0.0, rt60=1.6), 0.0


RUA = ["Cm", "Cm", "Ab", "G"]
RUA_RIFF = [(0, 0, 0.5, "C5"), (0, 0.75, 0.5, "C5"), (0, 1.5, 1, "Eb5"), (0, 3, 1, "D5"), (1, 0, 2, "C5"), (1, 2.5, 0.5, "Bb4"), (1, 3, 1, "G4"),
            (2, 0, 0.5, "Ab4"), (2, 0.75, 0.5, "Ab4"), (2, 1.5, 1, "C5"), (2, 3, 1, "Eb5"), (3, 0, 2, "D5"), (3, 2.5, 0.5, "B4"), (3, 3, 1, "G4")]


def entrada_rua():
    f = Faixa(92, 16, 4207)
    r = f.rng
    kick, snare, hats, sub, bass, piano, hit, brass, pad = ([] for _ in range(9))
    for b in range(16):
        sym = RUA[b % 4]
        r1, r2 = root(sym, 1), root(sym, 2)
        kpat = "x.....x.x......." if b % 2 == 0 else "x..x....x.x....."
        kick += steps(kpat, KICK, b, 112)
        snare += steps("....x.......x...", SNARE, b, 104) + steps("....x.......x...", CLAP, b, 96)
        hats += steps("x.x.x.x.x.x.x.x.", HAT, b, 76, accent=[1.0, 0.6]) + steps(".o.o.o.o.o.o.o.o", HAT, b, 48)
        if b % 2:
            hats += hat_roll(b, 3.0, 6, 56, 104)
        if b % 4 == 3:
            hats.append((b * 4 + 3.5, 0.4, HAT_O, 84))
        for i, c in enumerate(kpat):
            if c == "x":
                sub.append((b * 4 + i * 0.25, sub808(r, r1 + 12 if r1 < nn("G1") else r1, f.sec(0.9)), 1.0))
                bass.append((b * 4 + i * 0.25, 0.7, r2, 92))
        ch = chord(sym, 4)
        arp = [ch[0], ch[1], ch[2], ch[1], ch[0] + 12, ch[2], ch[1], ch[2]]
        piano += [(b * 4 + k * 0.5, 0.45, p, 78 if k % 4 == 0 else 64) for k, p in enumerate(arp)]
        piano.append((b * 4, 3.5, r2, 84))
        if b % 2 == 0:
            hit += chord_notes(b, sym, 3, 0, 0.8, 104)
        if b >= 8:
            pad += chord_notes(b, sym, 4, 0, 4.0, 66)
    brass += melody(8, RUA_RIFF, 0, 100) + melody(12, RUA_RIFF, 0, 104)
    f.drums("bumbo", kick, -17.0, kit=25, rev=0.03)
    f.drums("caixa", snare, -19.5, kit=25, rev=0.2)
    f.drums("pratos", hats, -26.5, kit=25, rev=0.06, lo=500)
    f.synth("808", sub, -18.5, hi=1400)
    f.inst("baixo", SYNTH_BASS, bass, -24.0, lo=90, hi=2200, rev=0.0)
    f.inst("piano", PIANO, piano, -20.5, pan=-0.1, rev=0.35, lo=100)
    f.inst("orquestra", ORCH_HIT, hit, -22.0, rev=0.35)
    f.inst("metais", BRASS, brass, -20.5, pan=0.1, rev=0.35, lo=180)
    f.inst("cordas", STRINGS, pad, -26.0, rev=0.45, lo=200, width=1.3)
    return f.mix(-15.5, loop_from=0.0, rt60=1.5), 0.0


LAT = ["Am", "F", "C", "E7", "Am", "F", "Dm", "E7"]
LAT_MEL = [
    (0, 0, 1, "E5"), (0, 1, 0.5, "A5"), (0, 1.5, 1.5, "C6"), (0, 3, 1, "B5"), (1, 0, 2, "A5"), (1, 2, 1, "F5"), (1, 3, 1, "A5"),
    (2, 0, 1, "G5"), (2, 1, 0.5, "E5"), (2, 1.5, 1.5, "G5"), (2, 3, 1, "C6"), (3, 0, 2, "B5"), (3, 2, 2, "G#5"),
    (4, 0, 1, "E5"), (4, 1, 0.5, "A5"), (4, 1.5, 1.5, "C6"), (4, 3, 1, "E6"), (5, 0, 2, "C6"), (5, 2, 2, "A5"),
    (6, 0, 1, "F5"), (6, 1, 1, "A5"), (6, 2, 2, "D6"), (7, 0, 2, "B5"), (7, 2, 2, "G#5")]


def entrada_latina():
    f = Faixa(104, 16, 4208)
    kick, snare, perc, bass, gtr, trp, stab, keys = ([] for _ in range(8))
    for b in range(16):
        sym = LAT[b % 8]
        r2 = root(sym, 2)
        kick += steps("x...x...x...x...", KICK, b, 110)
        snare += steps("...x..x....x..x.", SNARE, b, 100) + steps("...x..x....x..x.", RIM, b, 90)
        perc += steps("xoxoxoxoxoxoxoxo", SHAKER, b, 58) + steps("..x...x...x...x.", HAT, b, 70)
        perc += steps("....x..x....x.xx" if b % 2 else "..x..x.x..x..x..", CONGA_H, b, 76) + steps("x.......x.......", CONGA_L, b, 72)
        perc += steps("x..x..x...x.x...", GUIRO, b, 50)
        if b % 8 == 7:
            perc += [(b * 4 + 2 + k * 0.25, 0.2, TIMBALE_H if k % 3 else TIMBALE_L, 80 + 5 * k) for k in range(8)]
        for i in (0, 3, 6, 8, 11, 14):
            bass.append((b * 4 + i * 0.25, 0.55, r2 + (7 if i in (6, 14) else 0), 100 if i % 8 == 0 else 86))
        ch = chord(sym, 4)
        arp = [ch[0], ch[2], ch[1] + 12, ch[2], ch[0] + 12, ch[2], ch[1] + 12, ch[2]]
        gtr += [(b * 4 + k * 0.5, 0.45, p, 82 if k % 2 == 0 else 68) for k, p in enumerate(arp)]
        keys += [n for q in (0.5, 1.5, 2.5, 3.5) for n in chord_notes(b, sym, 4, q, 0.3, 66)]
        if b >= 8 and b % 2 == 0:
            stab += [n for q, d in ((0, 0.3), (0.75, 0.3), (1.5, 0.5)) for n in chord_notes(b, sym, 4, q, d, 98)]
    trp += melody(8, LAT_MEL, 0, 102) + melody(0, LAT_MEL[:13], -1, 84)
    f.drums("bumbo", kick, -17.0, kit=24, rev=0.04)
    f.drums("caixa", snare, -20.0, kit=0, rev=0.2)
    f.drums("percussao", perc, -24.5, kit=0, pan=0.2, rev=0.18)
    f.inst("baixo", SYNTH_BASS, bass, -19.5, hi=2400, rev=0.0, duck=0.3, drive=0.2)
    f.inst("violao", NYLON, gtr, -21.5, pan=-0.3, rev=0.3, lo=120)
    f.inst("piano", PIANO, keys, -24.5, pan=0.3, rev=0.25, lo=200)
    f.inst("trompete", TRUMPET, trp, -20.0, pan=0.05, rev=0.4, lo=200)
    f.inst("metais", BRASS, stab, -22.5, pan=-0.15, rev=0.3, lo=200)
    return f.mix(-15.5, loop_from=0.0, rt60=1.4), 0.0


PISTA = ["Fm", "Db", "Ab", "Eb"]


def entrada_pista():
    f = Faixa(128, 16, 4209)
    r = f.rng
    kick, clap, hats, bass, stab, lead, pad = ([] for _ in range(7))
    fx = [(24, velha.riser(r, f.sec(8), 300.0, 9000.0), 1.0), (56, velha.riser(r, f.sec(8), 300.0, 7000.0), 0.7), (32, velha.boom(r, 2.0), 0.8)]
    for b in range(16):
        sym = PISTA[b % 4]
        r2 = root(sym, 2)
        kick += steps("x...x...x...x...", KICK, b, 114)
        if b >= 2:
            clap += steps("....x.......x...", CLAP, b, 100)
        hats += steps("..x...x...x...x.", HAT_O, b, 84) + steps("xx.xxx.xxx.xxx.x", HAT, b, 50)
        if b == 7:
            clap += [(b * 4 + k * 0.25, 0.2, SNARE, 50 + 4 * k) for k in range(16)]
        for i in (2, 6, 10, 14):
            bass.append((b * 4 + i * 0.25, 0.4, r2, 104))
        if b >= 8:
            for i in (3, 7, 11, 15):
                bass.append((b * 4 + i * 0.25, 0.2, r2 + 12, 84))
        for i, c in enumerate("x..x..x...x..x.."):
            if c == "x":
                stab += chord_notes(b, sym, 4, i * 0.25, 0.3, 96 if b >= 8 else 78)
        pad += chord_notes(b, sym, 3, 0, 4.0, 70, spread=True)
        if b >= 8:
            ch = chord(sym, 5)
            arp = [ch[0], ch[1], ch[2], ch[1], ch[0] + 12, ch[2], ch[1], ch[2]] * 2
            lead += [(b * 4 + k * 0.25, 0.22, p, 92 if k % 4 == 0 else 76) for k, p in enumerate(arp)]
    crash = [(32, 2.0, CRASH, 100), (0, 2.0, CRASH, 90)]
    f.drums("bumbo", kick, -16.5, kit=24, rev=0.03)
    f.drums("palma", clap, -20.0, kit=24, rev=0.25)
    f.drums("pratos", hats + crash, -25.5, kit=24, rev=0.08, lo=500)
    f.inst("baixo", SYNTH_BASS, bass, -19.0, hi=2600, rev=0.0, duck=0.5, drive=0.3)
    f.inst("acordes", SAW_LEAD, stab, -22.0, rev=0.3, lo=200, duck=0.45, width=1.4)
    f.inst("arpejo", SAW_LEAD, lead, -22.5, pan=0.2, rev=0.4, lo=400, duck=0.3)
    f.inst("tapete", POLY_PAD, pad, -25.0, rev=0.45, lo=160, duck=0.55, width=1.4)
    f.synth("efeitos", fx, -22.0, rev=0.3)
    return f.mix(-15.5, loop_from=0.0, rt60=1.5), 0.0


CORDAS = ["G", "C", "D", "G", "Em", "C", "D", "G"]
CORDAS_MEL = [
    (0, 0, 1, "D5"), (0, 1, 0.5, "G5"), (0, 1.5, 1.5, "B5"), (0, 3, 1, "A5"), (1, 0, 2, "G5"), (1, 2, 1, "E5"), (1, 3, 1, "G5"),
    (2, 0, 1, "A5"), (2, 1, 0.5, "F#5"), (2, 1.5, 1.5, "A5"), (2, 3, 1, "C6"), (3, 0, 3, "B5"), (3, 3, 1, "D5"),
    (4, 0, 1, "E5"), (4, 1, 0.5, "G5"), (4, 1.5, 1.5, "B5"), (4, 3, 1, "G5"), (5, 0, 2, "E5"), (5, 2, 1, "G5"), (5, 3, 1, "C6"),
    (6, 0, 1, "A5"), (6, 1, 1, "F#5"), (6, 2, 2, "D5"), (7, 0, 4, "G5")]


def entrada_cordas():
    f = Faixa(112, 16, 4210)
    kick, snare, hats, bass, strum, acc, vio = ([] for _ in range(7))
    for b in range(16):
        sym = CORDAS[b % 8]
        r2 = root(sym, 2)
        kick += steps("x.......x.......", KICK, b, 104)
        snare += steps("....x.......x...", SNARE, b, 96) + steps("x.xxo.xxx.xxo.xx", SNARE, b, 38)
        hats += steps("x.x.x.x.x.x.x.x.", HAT, b, 60, accent=[1.0, 0.7])
        if b % 8 == 7:
            snare += [(b * 4 + 3 + k * 0.25, 0.2, SNARE, 70 + 10 * k) for k in range(4)]
        bass += [(b * 4, 1.6, r2, 100), (b * 4 + 2, 1.6, r2 + 7 if r2 + 7 <= nn("D3") else r2 - 5, 92)]
        for k, v in enumerate([92, 56, 76, 56, 92, 56, 76, 62]):
            strum += chord_notes(b, sym, 3, k * 0.5, 0.42, v)
            strum.append((b * 4 + k * 0.5, 0.42, chord(sym, 3)[0] + 12, v - 6))
    acc += melody(0, CORDAS_MEL, 0, 96) + melody(8, CORDAS_MEL, 0, 100)
    vio += [(t, d, p + (4 if (p % 12) in (7, 2, 0) else 3), v - 10) for t, d, p, v in melody(8, CORDAS_MEL, 0, 96)]
    f.drums("bumbo", kick, -18.0, kit=0, rev=0.05)
    f.drums("caixa", snare, -21.0, kit=40, rev=0.2)
    f.drums("pratos", hats, -28.0, kit=0, rev=0.08, lo=400)
    f.inst("baixo", ACOUSTIC_BASS, bass, -19.5, hi=2400, rev=0.05)
    f.inst("violao", STEEL, strum, -21.0, pan=-0.25, rev=0.2, lo=110)
    f.inst("sanfona", ACCORDION, acc, -20.5, pan=0.15, rev=0.3, lo=200)
    f.inst("rabeca", VIOLIN, vio, -23.5, pan=-0.1, rev=0.4, lo=250)
    return f.mix(-15.5, loop_from=0.0, rt60=1.3), 0.0


# --- Vinhetas -------------------------------------------------------------------------------------

def v_win():
    f = Faixa(120, 3, 4211)
    r = f.rng
    brass = [(0, 0.45, nn("D4"), 104), (0.5, 0.45, nn("F#4"), 106), (1.0, 0.45, nn("A4"), 110)]
    brass += [(1.5, 5.5, p, 112) for p in (nn("D4"), nn("A4"), nn("D5"), nn("F#5"))]
    trp = [(1.5, 1.4, nn("A5"), 108), (3.0, 4.0, nn("D6"), 112)]
    timp = [(k * 0.25, 0.25, nn("D2"), 60 + 8 * k) for k in range(6)] + [(1.5, 3.0, nn("D2"), 116), (3.0, 3.0, nn("A2"), 100)]
    choir = [(1.5, 5.5, p, 86) for p in chord("D", 4)]
    f.inst("metais", BRASS, brass, -18.5, rev=0.4, human=False)
    f.inst("trompete", TRUMPET, trp, -20.0, pan=0.15, rev=0.4, human=False)
    f.inst("timpano", TIMPANI, timp, -19.0, rev=0.4, human=False)
    f.inst("coro", CHOIR, choir, -24.0, rev=0.5)
    f.drums("prato", [(1.5, 3.0, CRASH, 108), (1.5, 0.5, KICK, 112)], -21.0, kit=48, rev=0.3, human=False)
    f.synth("estrondo", [(1.5, velha.boom(r, 2.5), 1.0)], -22.0, rev=0.2)
    return f.mix(-15.0, loop=False, end=4.4, rt60=1.8)


def v_lose():
    f = Faixa(120, 3, 4212)
    horn = [(0.5, 1.5, nn("F4"), 84), (2.0, 1.0, nn("E4"), 80), (3.0, 4.5, nn("D4"), 76)]
    strings = [(0, 3.0, p, 76) for p in chord("Dm", 3)] + [(3.0, 4.5, p, 70) for p in (nn("Bb2"), nn("D3"), nn("F3"))]
    f.inst("trompa", HORN, horn, -20.0, rev=0.5, human=False)
    f.inst("cordas", SLOW_STRINGS, strings, -21.5, rev=0.5, width=1.3)
    f.inst("timpano", TIMPANI, [(0, 3.0, nn("D2"), 104)], -20.0, rev=0.45, human=False)
    f.inst("cellos", CELLO, [(0, 3.0, nn("D2"), 84), (3.0, 4.5, nn("Bb1"), 80)], -22.0, rev=0.4)
    return f.mix(-18.0, loop=False, end=4.2, rt60=2.0)


def v_title():
    f = Faixa(120, 4, 4213)
    r = f.rng
    at = 3.2
    brass = [(at, 6.5, p, 112) for p in (nn("D3"), nn("A3"), nn("D4"), nn("A4"))]
    f.synth("subida", [(0, velha.riser(r, f.sec(at), 250.0, 8000.0), 1.0)], -21.0, rev=0.3)
    f.synth("estrondo", [(at, velha.boom(r, 3.0), 1.0)], -19.0, rev=0.2)
    f.inst("metais", BRASS, brass, -19.0, rev=0.4, human=False)
    f.inst("graves", TROMBONE, [(at, 6.5, nn("D2"), 100), (at, 6.5, nn("D1"), 96)], -21.0, rev=0.4, human=False)
    f.inst("orquestra", ORCH_HIT, [(at, 1.5, p, 116) for p in chord("Dm", 3)], -20.0, rev=0.4, human=False)
    f.inst("sino", TUBULAR, [(at, 6, nn("D5"), 104)], -22.0, rev=0.55, human=False)
    f.inst("taiko", TAIKO, [(at - 0.5, 0.4, nn("A2"), 80), (at - 0.25, 0.4, nn("A2"), 96), (at, 1.0, nn("G2"), 120)], -18.5, rev=0.35, drive=0.3, human=False)
    f.drums("prato", [(at, 3.0, CRASH, 108)], -23.0, kit=48, rev=0.3, human=False)
    return f.mix(-15.5, loop=False, end=5.4, rt60=2.2)


def v_achievement():
    f = Faixa(120, 2, 4214)
    scale = [nn("A4") + i for i in (0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24)]
    harp = [(0.3 + k * 0.07, 0.8, p, 70 + 2 * k) for k, p in enumerate(scale)]
    f.inst("sino", TUBULAR, [(0, 4, nn("A5"), 104), (0.45, 4, nn("E6"), 96)], -20.5, rev=0.5, human=False)
    f.inst("metais", BRASS, [(0.1, 2.6, p, 100) for p in chord("A", 3) + [nn("A4"), nn("C#5")]], -20.0, rev=0.4, human=False)
    f.inst("harpa", HARP, harp, -22.0, pan=0.2, rev=0.45, human=False)
    f.drums("prato", [(0.1, 2.0, SPLASH, 84)], -26.0, kit=0, rev=0.3, human=False)
    return f.mix(-16.5, loop=False, end=3.0, rt60=1.6)


FAIXAS = {"tema": tema, "noite": noite, "gestao": gestao, "academia": academia, "entrada": entrada,
          "entrada_rock": entrada_rock, "entrada_rua": entrada_rua, "entrada_latina": entrada_latina,
          "entrada_pista": entrada_pista, "entrada_cordas": entrada_cordas}
VINHETAS = {"win": v_win, "lose": v_lose, "title": v_title, "achievement": v_achievement}


def main():
    only = []
    for a in sys.argv[1:]:
        if a.startswith("--so="):
            only = a[5:].split(",")
    for name, fn in FAIXAS.items():
        if only and name not in only:
            continue
        x, loop_from = fn()
        save_ogg(os.path.join(OUT_MUS, name + ".ogg"), x, 4)
        print(report(name, x), " emenda %.3f  volta em %.6f s" % (emenda(x, loop_from), loop_from))
    for name, fn in VINHETAS.items():
        if only and name not in only:
            continue
        x = fn()
        save_ogg(os.path.join(OUT_FX, name + ".ogg"), x, 4)
        print(report(name, x))


if __name__ == "__main__":
    main()
