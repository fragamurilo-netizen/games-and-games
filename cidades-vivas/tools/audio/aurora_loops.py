"""Gera dois sinais musicais próprios para Aurora OS (Python 3 + ffmpeg)."""
from array import array
from math import exp, sin, sqrt, tanh, tau
from pathlib import Path
from random import Random
import subprocess
import sys
import wave

RATE = 24000
ROOT = Path(__file__).resolve().parents[2] / 'assets/audio/aurora'


def build(name, tempo, notes, lead, warm):
    beat = 60.0 / tempo
    n = round(RATE * beat * 32)
    left = [0.0] * n
    right = [0.0] * n
    rng = Random(4702 + tempo)

    def tone(at, pitch, length, volume, shape, pan=0):
        start = round(RATE * beat * at)
        hz = 440 * 2 ** ((pitch - 69) / 12)
        for i in range(round(RATE * length)):
            t = i / RATE
            a = min(1, t / .012, (length - t) / .068)
            x = t * hz * tau
            if shape == 'pluck':
                val = (sin(x) + .24 * sin(2*x + .4) + .12 * sin(3*x + .6)) * exp(-3.7*t)
            elif shape == 'pad':
                val = .52*sin(x) + .21*sin(x*.994) + .19*sin(x*1.006) + .08*sin(3*x)
                a *= min(1, t/.18, (length-t)/.22)
            elif shape == 'kick':
                val = sin(tau * (43*t + 3.5*(1-exp(-31*t)))) * exp(-18*t)
            elif shape == 'hat':
                val = rng.uniform(-1, 1) * exp(-43*t)
            elif shape == 'snare':
                val = (.65*rng.uniform(-1, 1) + .35*sin(tau*155*t)) * exp(-22*t)
            else:
                val = (.8*sin(x) + .15*sin(2*x) + .05*sin(3*x)) * exp(-1.4*t)
            sample = val * volume * a
            p = (start + i) % n
            left[p] += sample * sqrt((1-pan)*.5)
            right[p] += sample * sqrt((1+pan)*.5)

    for bar in range(8):
        chord = notes[bar % len(notes)]
        at = bar * 4
        for j, pc in enumerate(chord):
            tone(at, pc, 4*beat+.02, .05, 'pad', .55*(j - 1.5)/1.5)
        for step, pc in [(0, chord[0]-24), (1.5, chord[0]-24), (2.5, chord[2]-24), (3.5, chord[0]-12)]:
            tone(at+step, pc, beat*.68, .15, 'bass')
        for k in (0, 1.5 if warm else 1, 2.5, 3.5 if warm else 3):
            tone(at+k, 0, .18, .25, 'kick')
        for k in (1, 3):
            tone(at+k, 0, .17, .14, 'snare', .14)
        for k in range(8):
            tone(at+.5*k + (.055 if k%2 else 0), 0, .105, .067 if k%2 else .036, 'hat', -.38)
        for j, idx in enumerate(lead[bar % len(lead)]):
            if idx >= 0:
                offs = [0, .75, 1.5, 2.25, 3, 3.5][j]
                tone(at+offs, chord[idx%4] + (12 if idx>=4 else 0), beat*.74, .10, 'pluck', .22)
                if warm:
                    tone(at+offs+.75, chord[idx%4] + (12 if idx>=4 else 0), beat*.58, .024, 'pluck', -.40)
    pcm = array('h')
    for l, r in zip(left, right):
        pcm.extend((round(tanh(l*.9)*17000), round(tanh(r*.9)*17000)))
    if sys.byteorder != 'little':
        pcm.byteswap()
    ROOT.mkdir(parents=True, exist_ok=True)
    out = subprocess.Popen(
        ['ffmpeg','-v','error','-y','-f','s16le','-ar',str(RATE),'-ac','2','-i','pipe:0',
         '-c:a','libvorbis','-q:a','4','-map_metadata','-1',str(ROOT / (name + '.ogg'))],
         stdin=subprocess.PIPE)
    out.communicate(pcm.tobytes())
    if out.returncode:
        raise RuntimeError(out.returncode)


if __name__ == '__main__':
    build('mar_de_dentro', 96, [[57,60,64,67],[55,59,62,65],[53,57,60,64],[52,56,59,62]],
          [[-1,2,4,6,2,-1],[4,3,-1,4,2,1],[2,-1,4,5,3,2],[-1,3,2,1,-1,3]], True)
    build('avenida_laranja', 114, [[50,53,57,60],[58,62,65,69],[53,57,60,64],[55,58,62,65]],
          [[4,3,-1,2,4,6],[-1,4,2,-1,4,3],[2,7,6,-1,4,3],[4,5,-1,3,2,-1]], False)
