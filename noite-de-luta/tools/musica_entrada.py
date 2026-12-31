"""Trilhas instrumentais das entradas até a 4.24. Desde a 4.25 elas saem de tools/audio/gera_trilha.py."""
import os
from gera_musica import (Drums, Mix, OUT_MUS, Rng, amp_cab, bass808, finish, guitar_notes,
                         hz, irs, lead, master, pad, pick_bass, riser, save_ogg)

# Andamento, raízes, bumbo, caixa, tons do motivo (em semitons).
ARRANJOS = {
    "rock": (136, "E2 E2 G2 D2", (0, .75, 2, 2.5), (1, 3), (0, 0, 7, 10, 7)),
    "rua": (92, "F2 C2 D#2 C2", (0, .75, 1.5, 2.75), (1, 3), (12, 7, 3, 0, 7)),
    "latina": (104, "A2 G2 F2 E2", (0, 1.5, 2, 3.5), (.75, 1, 2.75, 3), (7, 12, 14, 12, 7)),
    "pista": (128, "D2 F2 A2 G2", (0, 1, 2, 3), (1, 3), (0, 7, 12, 19, 12)),
    "cordas": (112, "D2 B2 G2 A2", (0, 2, 2.5), (1, 3), (4, 7, 12, 7, 4)),
}


def compor(nome, seed):
    bpm, notas, bumbos, caixas, frase = ARRANJOS[nome]
    beat = 60 / bpm
    rng = Rng(seed)
    dr = Drums(seed + 1, "trap" if nome in ("pista", "rua") else "rock")
    mix = Mix(32 * beat + 4)
    for bar in range(8):
        f = hz(notas.split()[bar % 4])
        virada = bar % 4 == 3

        def tempo(q):
            return max(0, (bar * 4 + q) * beat + rng.u(-.008, .008))

        def tocar(sinal, q, volume, pan=0, sala=.12):
            mix.add(sinal, tempo(q), volume * rng.u(.89, 1.08), pan, sala)

        if bar % 4 == 0:
            tocar(dr.crash(), 0, .21, -.28, .48)
        for q in bumbos:
            tocar(dr.kick(), q, .68 if q % 1 == 0 else .51)
        for q in caixas:
            tocar(dr.snare(), q, .49 if q % 1 == 0 else .27, -.06, .28)
            if nome != "rock":
                tocar(dr.clap(), q + .022, .33, .15, .35)
        for n in range(8):
            swing = .043 if nome in ("rua", "cordas") else .01
            tocar(dr.hat(n == 7 and bar % 2 == 1), n / 2 + swing * (n % 2),
                  .135 if n % 2 else .21, .32)
        if virada:
            for j in range(4):
                tocar(dr.tom(176 - 22 * j), 3 + j / 4, .18 + .07 * j, .48 - j * .32, .33)
        if nome == "rock":
            for n, q in enumerate((0, .75, 1.5, 2, 2.5)):
                root = f * 2 ** (frase[n] / 12)
                curto = n in (1, 2, 3)
                dur = beat * (.31 if curto else (.65 if n == 0 else 1.32))
                tocar(pick_bass(rng, root / 2, dur), q, .48)
                for pan in (-.82, .82):
                    guitarra = guitar_notes(rng, [root, root * 1.5, root * 2], dur, curto)
                    tocar(amp_cab(guitarra, 9), q, .19, pan, .2)
        elif nome in ("pista", "rua"):
            tocar(pad(rng, [f * k for k in (2, 3, 4)], beat * 4, 1800, .25), 0, .26, .12, .35)
            for q in ((.5, 1.5, 2.5, 3.5) if nome == "pista" else (0, 1.5, 2.75)):
                tocar(bass808(rng, f / 2, beat * (.49 if nome == "pista" else 1.2),
                              f * .75 if q == 2.75 else None), q, .43)
            if nome == "pista" and virada:
                tocar(riser(rng, beat * 2), 2, .13, .1, .37)
            if nome == "rua":
                for j in range(3):
                    tocar(dr.hat(), 3.5 + j / 6, .14, -.21)
        else:
            terceira = 3 if (nome == "latina" and bar % 4 == 0) or (nome == "cordas" and bar % 4 == 1) else 4
            acorde = [f * 2 ** (k / 12) for k in (12, 12 + terceira, 19, 24)]
            for q in (0, 1.5, 2.5, 3.5):
                tocar(pick_bass(rng, f * (.75 if q == 2.5 else .5), beat * .63), q, .52)
            for q in (.5, 1.25, 2.5, 3, 3.75):
                tocar(guitar_notes(rng, acorde, beat * .42, q == 3), q, .5, -.5, .32)
            for q in (.25, 1.5, 2.25, 3.5):
                tocar(dr.tom(228 if q % 1 == .25 else 156), q, .22, .51)
        if nome != "rock":
            ritmo = (0, .75, 1.5, 2.75, 3.5) if nome != "pista" else (.25, .75, 1.25, 1.75, 2.5)
            for j, q in enumerate(ritmo):
                if bar % 2 == 1 and j in (1, 4):
                    continue
                k = frase[j] - (1 if nome == "cordas" and bar % 4 == 1 and frase[j] == 4 else 0)
                nota = 4 * f * 2 ** (k / 12)
                melodia = (guitar_notes(rng, [nota], .48, False) if nome in ("cordas", "latina")
                           else lead(rng, nota, beat * .41, .76))
                tocar(melodia, q, .32 if nome in ("cordas", "latina") else .14, .2, .48)
                tocar(melodia, q + .75, .046, -.58, .22)
    return finish(master(mix, irs(seed + 2, 1.35)), beat * 32, -16, loop_from=0.0)


if __name__ == "__main__":
    for idx, estilo in enumerate(ARRANJOS):
        print(estilo, flush=True)
        save_ogg(os.path.join(OUT_MUS, "entrada_" + estilo + ".ogg"), compor(estilo, 18800 + idx * 10), 4)
