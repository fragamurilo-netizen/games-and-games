"""Monta os vídeos de lançamento a partir dos quadros gravados pelos runners desta pasta.
Uso: python3 monta_lancamento.py ROTEIRO.py VIDEO IDIOMA FORMATO SAIDA.mp4   (FORMATO: h = 1920x1080, v = 1080x1920)
O roteiro define VIDEOS[nome] = {"musica": "iir…", "cenas": [...]} e a pasta REC das gravações.
Cada cena dura em compassos (1,875 s) e diz de onde vem a imagem, o texto e os sons."""
import hashlib
import importlib.util
import glob
import os
import subprocess
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..")
FPS = 30
BAR = 1.875
RED = (224, 28, 44)
WHITE = (246, 246, 248)
GOLD = (255, 206, 84)
INK = (7, 8, 12)


def font(name, size):
    return ImageFont.truetype(os.path.join(GAME, "assets/fonts", name + ".ttf"), int(size))


def brand(size):
    """A letra da marca: Saira pesada e comprimida, inclinada como no jogo (BrandLogo)."""
    f = ImageFont.truetype(os.path.join(GAME, "assets/fonts/Saira-Variable.ttf"), int(size))
    by = {(a["name"].decode() if isinstance(a["name"], bytes) else a["name"]): a for a in f.get_variation_axes()}
    f.set_variation_by_axes([900 if "eight" in k else 72 for k in by])
    return f


def wordmark(width):
    f = brand(300)
    w = int(f.getlength("CAGEPULSE"))
    im = Image.new("L", (w + 160, 420), 0)
    ImageDraw.Draw(im).text((90, 20), "CAGEPULSE", font=f, fill=255)
    im = im.transform(im.size, Image.AFFINE, (1, 0.14, -30, 0, 1, 0), Image.BICUBIC)
    im = im.crop(im.getbbox())
    return im.resize((int(width), int(im.height * width / im.width)), Image.LANCZOS)


def fit(text, name, size, width):
    f = font(name, size)
    while f.getlength(text) > width and size > 20:
        size -= 2
        f = font(name, size)
    return f


def ease(x):
    x = min(1.0, max(0.0, x))
    return 1 - (1 - x) ** 3


class Title:
    """Título em letra de cartaz: cada linha sobe por trás de uma máscara, a faixa vermelha abre antes."""

    def __init__(self, W, H, kicker, lines, place, gold=False, scale=1.0, sub=""):
        self.W, self.H = W, H
        tall = H > W
        big = (150 if tall else 128) * scale * (0.82 if tall and place == "topo" else 1.0)
        room = W * (0.86 if tall or place != "lado" else 0.47)
        self.rows = []
        if kicker:
            f = fit(kicker.upper(), "BarlowCondensed-Bold", 50 if tall else 44, room)
            self.rows.append((kicker.upper(), f, RED if not gold else GOLD, 1.34))
        for ln in lines:
            f = fit(ln.upper(), "Anton-Regular", big, room)
            self.rows.append((ln.upper(), f, GOLD if gold else WHITE, 1.16))
        if sub:
            f = fit(sub, "BarlowCondensed-Bold", 56 if tall else 46, room)
            self.rows.append((sub, f, (206, 210, 220), 1.55))
        self.hts = [int(f.size * k) for _, f, _, k in self.rows]
        total = sum(self.hts)
        self.center = place in ("meio", "baixo", "alto", "chao", "topo")
        self.x = W // 2 if self.center else int(W * 0.065)
        if place == "meio":
            self.y = (H - total) // 2
        elif place == "baixo":
            self.y = int(H * (0.735 if tall else 0.90)) - total
        elif place == "chao":
            self.y = int(H * 0.80) - total
        elif place in ("alto", "topo"):
            self.y = int(H * (0.105 if tall else 0.08))
        else:
            self.y = (H - total) // 2
        self.imgs = []
        for (t, f, col, _), h in zip(self.rows, self.hts):
            w = int(f.getlength(t)) + 24
            im = Image.new("RGBA", (w, h + 24), (0, 0, 0, 0))
            ImageDraw.Draw(im).text((12, int(f.size * 0.3) if col == (206, 210, 220) else 0), t, font=f, fill=col + (255,))
            sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
            sh.putalpha(im.getchannel("A").filter(ImageFilter.GaussianBlur(10)).point(lambda a: min(255, int(a * 1.5))))
            sh.alpha_composite(im)
            self.imgs.append(sh)

    def draw(self, img, i, n):
        y = self.y
        out = ease((i - (n - 6)) / 6.0) if n > 24 else 0.0
        for k, (im, h) in enumerate(zip(self.imgs, self.hts)):
            p = ease((i - 1 - 2 * k) / 8.0)
            if p > 0:
                off = int((1 - p) * im.height) + int(out * 40)
                part = im.crop((0, 0, im.width, max(1, im.height - int((1 - p) * im.height))))
                if out > 0:
                    a = part.getchannel("A").point(lambda v, o=out: int(v * (1 - o)))
                    part.putalpha(a)
                x = self.x - im.width // 2 if self.center else self.x - 12
                img.paste(part, (int(x), int(y + off)), part)
            y += h
        # Barra vermelha embaixo do título.
        p = ease(i / 10.0) * (1 - out)
        if p > 0.02:
            w = int((self.W * (0.16 if self.H > self.W else 0.09)) * p)
            x = self.x - w // 2 if self.center else self.x
            ImageDraw.Draw(img).rectangle([x, y + 16, x + w, y + 24], fill=RED)


_bg = {}


def backdrop(W, H, key, img=None):
    """Fundo das telas: a própria imagem desfocada e escura, com o vermelho e o azul da casa."""
    if (W, H, key) in _bg:
        return _bg[(W, H, key)]
    base = Image.new("RGB", (W // 8, H // 8), INK)
    if img is not None:
        s = max(W / img.width, H / img.height) / 8 * 1.3
        t = img.resize((int(img.width * s), int(img.height * s)))
        base.paste(t, ((W // 8 - t.width) // 2, (H // 8 - t.height) // 2))
    a = np.asarray(base.filter(ImageFilter.GaussianBlur(9))).astype(float) * 0.22 + 6
    yy, xx = np.mgrid[0:H // 8, 0:W // 8]
    for cx, cy, col, r in ((0.0, 0.1, (150, 14, 28), 0.75), (1.0, 0.95, (18, 44, 120), 0.75)):
        d = np.hypot((xx / (W // 8) - cx), (yy / (H // 8) - cy) * H / W * (0.6 if H > W else 1.0)) / r
        a += np.clip(1 - d, 0, 1)[..., None] ** 1.6 * np.array(col) * 0.8
    out = Image.fromarray(np.clip(a, 0, 255).astype("uint8")).resize((W, H), Image.BICUBIC)
    _bg[(W, H, key)] = out
    return out


def rounded(size, r):
    m = Image.new("L", (size[0] * 2, size[1] * 2), 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, size[0] * 2 - 1, size[1] * 2 - 1], r * 2, fill=255)
    return m.resize(size, Image.LANCZOS)


_ph = [None, None]


def phone(img, h):
    """A tela dentro de um aparelho simples, sem marca. A última fica guardada: tela parada não é refeita."""
    if _ph[0] is not img:
        _ph[:] = [img, _phone(img, h)]
    return _ph[1]


def _phone(img, h):
    w = int(img.width * h / img.height)
    b = max(8, int(h * 0.012))
    body = Image.new("RGBA", (w + 2 * b, h + 2 * b), (0, 0, 0, 0))
    ImageDraw.Draw(body).rounded_rectangle([0, 0, body.width - 1, body.height - 1], int(h * 0.05), fill=(24, 26, 32, 255), outline=(92, 98, 112, 255), width=3)
    body.paste(img.resize((w, h), Image.LANCZOS), (b, b), rounded((w, h), int(h * 0.04)))
    return body


def cover(img, W, H, zoom=1.0, dx=0.0, dy=0.0):
    s = max(W / img.width, H / img.height) * zoom
    cw, ch = W / s, H / s
    x = (img.width - cw) / 2 + dx * img.width
    y = (img.height - ch) / 2 + dy * img.height
    x = min(max(0, x), img.width - cw)
    y = min(max(0, y), img.height - ch)
    return img.resize((W, H), Image.BICUBIC if zoom < 1.02 else Image.LANCZOS, box=(x, y, x + cw, y + ch))


def logo(W, H, i, big=True, y=None):
    """Emblema e nome, com a batida do pulso."""
    img = backdrop(W, H, "logo").copy()
    k = 1.0 + 0.10 * max(0.0, 1 - i / 7.0) ** 2 + 0.0006 * i
    emb = Image.open(os.path.join(GAME, "assets/brand/emblema.png")).convert("RGBA")
    tall = H > W
    e = int((400 if tall else 300) * k)
    emb = emb.resize((e, int(e * emb.height / emb.width)), Image.LANCZOS)
    cy = y if y is not None else int(H * (0.40 if tall else 0.40))
    img.paste(emb, ((W - emb.width) // 2, cy - emb.height), emb)
    m = wordmark((860 if tall else 900) * k)
    img.paste(WHITE, ((W - m.width) // 2, cy + 44), m)
    return img, cy + 44 + int(m.height * 1.45)


def end_card(W, H, i, n, lang, tr):
    img, y = logo(W, H, i, y=int(H * (0.42 if H > W else 0.44)))
    d = ImageDraw.Draw(img)
    tall = H > W
    p = ease((i - 14) / 12)
    rows = [(tr["fim1"], "Anton-Regular", 74 if tall else 60, GOLD, 1.5), (tr["fim2"], "BarlowCondensed-Bold", 48 if tall else 40, WHITE, 1.35)]
    if p > 0:
        for t, name, size, col, k in rows:
            f = fit(t, name, size, W * 0.86)
            c = tuple(int(INK[j] + (col[j] - INK[j]) * p) for j in range(3))
            d.text((W / 2, y + (1 - p) * 24), t, font=f, fill=c, anchor="ma")
            y += int(size * k)
    f = font("Barlow-Medium", 26 if tall else 22)
    base = H * (0.80 if tall else 0.93)
    d.text((W / 2, base), tr["rodape"], font=fit(tr["rodape"], "Barlow-Medium", 26 if tall else 22, W * 0.9), fill=(150, 156, 168), anchor="ma")
    return img


def frames_of(rec, src, a, b):
    out = [f"{rec}/{src}/{i:05d}.jpg" for i in range(a, b + 1) if os.path.exists(f"{rec}/{src}/{i:05d}.jpg")]
    if not out:
        raise SystemExit(f"sem quadros: {src} {a}-{b}")
    return out


def render_scene(job):
    rec, sc, lang, fmt, tr, out, n = job
    W, H = (1920, 1080) if fmt == "h" else (1080, 1920)
    # Cena igual à da última montagem não é refeita (regravou os quadros? apague a pasta de TMP).
    code = open(os.path.abspath(__file__), "rb").read()
    words = tr["textos"].get(sc.get("texto")) if sc.get("texto") else (tr["fim1"], tr["fim2"], tr["rodape"])
    mark = hashlib.md5(code + repr((sc, words, lang, fmt, n)).encode()).hexdigest()
    if os.path.exists(out + ".md5") and open(out + ".md5").read() == mark:
        return out
    enc = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", str(FPS), "-i", "-",
                            "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-profile:v", "high", "-g", "30", "-pix_fmt", "yuv420p", "-color_primaries", "bt709",
                            "-color_trc", "bt709", "-colorspace", "bt709", out], stdin=subprocess.PIPE)
    sc = {**sc, **sc.get(fmt, {})}
    kind = sc["tipo"]
    txt = sc.get("texto")
    title = None
    if txt:
        kicker, lines = tr["textos"][txt][:2]
        sub = tr["textos"][txt][2] if len(tr["textos"][txt]) > 2 else ""
        place = sc.get("lugar", "baixo")
        if kind == "tela":
            place = "topo" if fmt == "v" else "lado"
        title = Title(W, H, kicker, lines, place, sc.get("ouro", False), sc.get("escala", 1.0), sub)
    src = []
    if kind in ("luta", "tela", "cheia"):
        for part in sc["quadros"]:
            name, a, b = part[:3]
            sp = part[3] if len(part) > 3 else 1.0
            name = name.replace("{f}", fmt).replace("{l}", lang)
            fr = frames_of(rec, name, a, b)
            src.append((fr, sp))
    cache = (None, None)
    rng = np.random.default_rng(4)
    cut, was = 0, 0
    for i in range(n):
        if kind == "marca":
            img = Image.new("RGB", (W, H), (0, 0, 0))
            p = ease(i / 12) * (1 - ease((i - n + 9) / 9))
            d = ImageDraw.Draw(img)
            for t, name, size, dy in ((tr["estudio"], "BarlowCondensed-Bold", 62, -44), (tr["apresenta"], "Barlow-Medium", 30, 40)):
                f = fit(t, name, size, W * 0.8)
                v = int(235 * p)
                d.text((W / 2, H / 2 + dy), t, font=f, fill=(v, v, v), anchor="mm")
        elif kind == "logo":
            img, _ = logo(W, H, i)
            if title:
                pass
        elif kind == "fim":
            img = end_card(W, H, i, n, lang, tr)
        else:
            # Divide a cena entre os pedaços pedidos.
            total = sum((len(fr) - 1) / sp for fr, sp in src)
            t = i / max(1, n - 1) * total if sc.get("estica") else float(i)
            k = 0
            while k < len(src) - 1 and t >= (len(src[k][0])) / src[k][1]:
                t -= len(src[k][0]) / src[k][1]
                k += 1
            fr, sp = src[k]
            if k != was:
                cut, was = i, k
            idx = min(len(fr) - 1, t * sp)
            if cache[0] != fr[int(idx)]:
                cache = (fr[int(idx)], Image.open(fr[int(idx)]).convert("RGB"))
            pic = cache[1]
            frac = idx - int(idx)
            if kind != "tela" and sp < 0.95 and frac > 0.05 and int(idx) + 1 < len(fr):
                pic = Image.blend(pic, Image.open(fr[int(idx) + 1]).convert("RGB"), frac)
            if kind == "tela":
                tall = fmt == "v"
                img = backdrop(W, H, fr[0], pic).copy()
                inn = ease(i / 9)
                pop = int(26 * max(0.0, 1 - (i - cut) / 6) ** 2) if cut else 0
                if tall:
                    w = int(W * 0.80)
                    below = title.y + sum(title.hts) + (190 if sc.get("pulo") else 72)
                    h = int(pic.height * w / pic.width) if not sc.get("inteiro") else int(H * 0.95 - below)
                    ph = phone(pic, h)
                    y = int(below + (1 - inn) * 220 + 44 * (1 - i / n)) + pop
                    img.paste(ph, ((W - ph.width) // 2, y), ph)
                else:
                    ph = phone(pic, int(H * 0.90))
                    x = int(W * 0.735 - ph.width / 2)
                    img.paste(ph, (x, int(H * 0.05 - 12 + (1 - inn) * 160) + pop), ph)
            else:
                z = sc.get("zoom", 1.0) + (0.05 * max(0.0, 1 - i / 7) ** 2 if sc.get("soco", True) else 0) + sc.get("anda", 0.0) * i / n
                dx = dy = 0.0
                for hit in sc.get("treme", []):
                    a = i - hit
                    if 0 <= a < 9:
                        z += 0.05 * (1 - a / 9)
                        dx += rng.uniform(-1, 1) * 0.010 * (1 - a / 9)
                        dy += rng.uniform(-1, 1) * 0.010 * (1 - a / 9)
                img = cover(pic, W, H, max(1.0, z), dx + sc.get("dx", 0.0), dy + sc.get("dy", 0.0))
                if title:
                    img = shade(img, title, sc.get("lugar", "baixo"))
                for hit in sc.get("treme", []):
                    if 0 <= i - hit < 3:
                        img = Image.blend(img, Image.new("RGB", (W, H), (255, 255, 255)), 0.42 * (1 - (i - hit) / 3))
        if title:
            title.draw(img, i, n)
            if sc.get("pulo"):
                year(img, title, 2027 + was, i, i - cut if cut else 9)
        if sc.get("clarao") and i < 5:
            img = Image.blend(img, Image.new("RGB", (W, H), (255, 255, 255)), 0.8 * (1 - i / 5) ** 1.5)
        enc.stdin.write(img.tobytes())
    enc.stdin.close()
    if enc.wait():
        raise SystemExit("ffmpeg falhou em " + out)
    with open(out + ".md5", "w") as fh:
        fh.write(mark)
    return out


def year(img, title, y, i, since):
    """O ano da carreira, que pula junto com a tela."""
    W, H = img.size
    tall = H > W
    p = ease(i / 9)
    size = int((104 if tall else 150) * (1 + 0.22 * max(0.0, 1 - since / 6)))
    f = font("Anton-Regular", size)
    col = tuple(int(INK[j] + (GOLD[j] - INK[j]) * p) for j in range(3))
    if tall:
        ImageDraw.Draw(img).text((W // 2, title.y + sum(title.hts) + 108), str(y), font=f, fill=col, anchor="mm", stroke_width=6, stroke_fill=INK)
    else:
        ImageDraw.Draw(img).text((title.x, title.y + sum(title.hts) + 130), str(y), font=f, fill=col, anchor="lm")


_sh = {}


def shade(img, title, place):
    """Escurece só a faixa do texto, para a letra ler sobre qualquer imagem."""
    W, H = img.size
    key = (W, H, title.y, sum(title.hts))
    if key not in _sh:
        y = np.arange(H)[:, None]
        mid = title.y + sum(title.hts) / 2
        a = np.clip(1 - np.abs(y - mid) / (sum(title.hts) * 0.95 + 90), 0, 1) ** 1.1 * 165
        _sh[key] = Image.fromarray(np.repeat(a, W, 1).astype("uint8"))
    out = img.copy()
    out.paste((4, 5, 9), (0, 0), _sh[key])
    return out


def sound(path, sr=44100):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "2", "-ar", str(sr), "-"], capture_output=True, check=True).stdout
    return np.frombuffer(raw, "<f4").reshape(-1, 2)


def mix_audio(music, events, dur, out):
    sr = 44100
    n = int(dur * sr)
    m = np.zeros((n, 2))
    s = sound(music)[:n]
    m[:len(s)] += s * 0.80
    fx = np.zeros((n, 2))
    for t, name, gain in events:
        path = os.path.join(GAME, "assets/audio", name)
        path = path if os.path.exists(path) else glob.glob(path + ".*")[0]
        x = sound(path)
        i = max(0, int(t * sr))
        k = min(len(x), n - i)
        if k > 0:
            fx[i:i + k] += x[:k] * gain
    # A música cede um pouco quando um golpe entra.
    env = np.convolve(np.abs(fx).max(axis=1)[::64], np.ones(24) / 24, "same")
    duck = 1 - 0.35 * np.clip(np.interp(np.arange(n), np.arange(len(env)) * 64, env) * 2.2, 0, 1)
    y = m * duck[:, None] + fx
    pk = np.abs(y).max()
    y = np.tanh(y / max(pk, 1e-6) * 1.35) / np.tanh(1.35) * 0.93
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "2", "-ar", str(sr), "-i", "-", "-af", "loudnorm=I=-14:TP=-1.2:LRA=9", "-ar", "48000", out], stdin=subprocess.PIPE)
    p.stdin.write(y.astype("<f4").tobytes())
    p.stdin.close()
    p.wait()


def main():
    script, video, lang, fmt, out = sys.argv[1:6]
    spec = importlib.util.spec_from_file_location("roteiro", script)
    R = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(R)
    V = R.VIDEOS[video]
    tr = R.TEXTOS[lang]
    work = f"{R.TMP}/{video}_{lang}_{fmt}"
    os.makedirs(work, exist_ok=True)
    jobs, events, t = [], [], 0.0
    cenas = [sc for sc in V["cenas"] if sc.get("so", fmt) == fmt]
    for k, sc in enumerate(cenas):
        end = t + sc["comp"] * BAR
        n = round(end * FPS) - round(t * FPS)
        jobs.append((R.REC, sc, lang, fmt, tr, f"{work}/{k:02d}.mp4", n))
        for ev in sc.get("som", []):
            events.append((t + ev[0], ev[1], ev[2]))
        t = end
    only = os.environ.get("SO")
    with ProcessPoolExecutor(4) as ex:
        list(ex.map(render_scene, [j for k, j in enumerate(jobs) if not only or str(k) in only.split(",")]))
    music = f"{R.TMP}/{video}.wav"
    if not os.path.exists(music):
        subprocess.run([sys.executable, os.path.join(HERE, "trilha_lancamento.py"), music, V["musica"]], check=True)
    mix_audio(music, events, t, f"{work}/som.wav")
    with open(f"{work}/lista.txt", "w") as fh:
        fh.writelines(f"file '{j[5]}'\n" for j in jobs)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", f"{work}/lista.txt", "-i", f"{work}/som.wav", "-map", "0:v", "-map", "1:a",
                    "-c:v", "copy", "-c:a", "aac", "-b:a", "256k", "-movflags", "+faststart", out], check=True)
    print("%s %.2f s" % (out, t))


if __name__ == "__main__":
    main()
