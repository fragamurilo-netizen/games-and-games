"""Instrumentos gravados para a trilha e para as camadas dos sons de luta.

Toca notas no FluidSynth com o banco FluidR3_GM (Frank Wen, licença MIT) e devolve o áudio
como matriz numpy estéreo. O banco não entra no jogo: só o áudio já pronto.

Ubuntu: apt install fluidsynth fluid-soundfont-gm
"""
import hashlib
import os
import struct
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
SF2 = os.environ.get("CAGEPULSE_SF2", "/usr/share/sounds/sf2/FluidR3_GM.sf2")
CACHE = os.environ.get("CAGEPULSE_SF_CACHE", os.path.join(tempfile.gettempdir(), "cagepulse_sf"))
TPQ = 480


def _vlq(n):
    out = [n & 0x7F]
    n >>= 7
    while n:
        out.append((n & 0x7F) | 0x80)
        n >>= 7
    return bytes(reversed(out))


def midi_bytes(tracks, bpm=120.0):
    """tracks: lista de dicts {ch, prog, bank, notes:[(t_beats, dur_beats, pitch, vel)],
    bends:[(t_beats, valor -1..1)], cc:[(t_beats, cc, valor)], bend_range}."""
    chunks = []
    tempo = int(round(60_000_000 / bpm))
    ev0 = b"\x00\xff\x51\x03" + struct.pack(">I", tempo)[1:] + b"\x00\xff\x2f\x00"
    chunks.append(b"MTrk" + struct.pack(">I", len(ev0)) + ev0)
    for tr in tracks:
        ch = tr.get("ch", 0)
        evs = []
        if "bank" in tr:
            evs.append((0, 0, bytes([0xB0 | ch, 0, tr["bank"]])))
        evs.append((0, 1, bytes([0xC0 | ch, tr.get("prog", 0)])))
        br = tr.get("bend_range")
        if br:
            for cc, v in ((101, 0), (100, 0), (6, int(br)), (38, 0)):
                evs.append((0, 2, bytes([0xB0 | ch, cc, v])))
        for t, cc, v in tr.get("cc", []):
            evs.append((int(round(t * TPQ)), 3, bytes([0xB0 | ch, cc, int(max(0, min(127, v)))])))
        for t, v in tr.get("bends", []):
            val = int(round(8192 + max(-1.0, min(1.0, v)) * 8191))
            evs.append((int(round(t * TPQ)), 3, bytes([0xE0 | ch, val & 0x7F, (val >> 7) & 0x7F])))
        for t, d, p, v in tr["notes"]:
            a = int(round(t * TPQ))
            b = max(a + 1, int(round((t + d) * TPQ)))
            evs.append((a, 5, bytes([0x90 | ch, int(p), int(max(1, min(127, v)))])))
            evs.append((b, 4, bytes([0x80 | ch, int(p), 0])))
        evs.sort(key=lambda e: (e[0], e[1]))
        data = b""
        last = 0
        for tick, _o, msg in evs:
            data += _vlq(tick - last) + msg
            last = tick
        data += b"\x00\xff\x2f\x00"
        chunks.append(b"MTrk" + struct.pack(">I", len(data)) + data)
    head = b"MThd" + struct.pack(">IHHH", 6, 1, len(chunks), TPQ)
    return head + b"".join(chunks)


def _read_wav(path):
    with wave.open(path, "rb") as w:
        n, c, sw = w.getnframes(), w.getnchannels(), w.getsampwidth()
        raw = w.readframes(n)
    x = np.frombuffer(raw, dtype="<i2" if sw == 2 else "<i4").astype(np.float64)
    x /= 32768.0 if sw == 2 else 2147483648.0
    return x.reshape(-1, c) if c > 1 else np.stack([x, x], axis=1)


def render(tracks, bpm=120.0, gain=0.5, tail=3.0):
    """Renderiza as trilhas MIDI e devolve (n, 2). Sem reverb nem chorus do FluidSynth."""
    data = midi_bytes(tracks, bpm)
    key = hashlib.sha1(data + repr((gain, SF2)).encode()).hexdigest()[:20]
    os.makedirs(CACHE, exist_ok=True)
    out = os.path.join(CACHE, key + ".wav")
    if not os.path.exists(out):
        mid = os.path.join(CACHE, key + ".mid")
        with open(mid, "wb") as f:
            f.write(data)
        tmp = out + ".tmp.wav"
        subprocess.run(["fluidsynth", "-ni", "-q", "-F", tmp, "-r", str(SR), "-g", str(gain), "-R", "0", "-C", "0",
                        "-o", "synth.polyphony=512", SF2, mid], check=True, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL)
        os.replace(tmp, out)
        os.remove(mid)
    x = _read_wav(out)
    end = 0.0
    for tr in tracks:
        for t, d, _p, _v in tr["notes"]:
            end = max(end, t + d)
    n = int((end * 60.0 / bpm + tail) * SR)
    if len(x) < n:
        x = np.concatenate([x, np.zeros((n - len(x), 2))])
    return x[:n]


def one(prog, pitch, dur=1.0, vel=100, bank=0, drum=False, tail=2.0, gain=0.5, bends=None, bend_range=None):
    """Uma nota só (segundos)."""
    tr = {"ch": 9 if drum else 0, "prog": prog, "notes": [(0.0, dur * 2.0, pitch, vel)]}
    if bank:
        tr["bank"] = bank
    if bends:
        tr["bends"] = [(t * 2.0, v) for t, v in bends]
        tr["bend_range"] = bend_range or 12
    return render([tr], 120.0, gain, tail)
