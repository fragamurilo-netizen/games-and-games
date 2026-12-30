# Trailer da loja, 1920x1080 e 30 s, a partir dos quadros gravados na edição da loja com
# tools/loja_shots_runner.gd (--video). Uso: python3 loja.py ENSAIO.json SAIDA.mp4
# O JSON traz "trilha" (WAV de trilha.py) e "cenas": [{"quadros": PASTA, "de": N, "dur": s, "texto": "", "sons": [[arquivo, s]]}].
import json, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(os.path.dirname(HERE))
W, H, FPS = 1920, 1080, 30
RED = (225, 29, 46, 255); TXT = (244, 243, 239, 255); MUT = (178, 184, 194, 255)


def font(size, weight=800, width=100):
    f = ImageFont.truetype(GAME + "/assets/fonts/Saira-Variable.ttf", size)
    f.set_variation_by_axes([weight, width])
    return f


def caption(path, text):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    fade = Image.linear_gradient("L").resize((W, 420)).point(lambda v: min(246, int(v * 2.3)))
    img.paste(Image.new("RGBA", (W, 420), (8, 10, 15, 255)), (0, H - 420), fade)
    d = ImageDraw.Draw(img)
    d.rectangle([110, H - 196, 122, H - 92], fill=RED)
    d.text((150, H - 144), text.upper(), font=font(88, 850), fill=TXT, anchor="lm")
    img.save(path)


def end_card(path):
    img = Image.new("RGBA", (W, H), (9, 11, 17, 255))
    glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([560, 60, 1360, 760], fill=(179, 24, 40, 110))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(150)))
    emb = Image.open(GAME + "/assets/brand/emblema.png").convert("RGBA")
    emb = emb.crop(emb.getbbox())
    emb.thumbnail((620, 520), Image.LANCZOS)
    img.alpha_composite(emb, ((W - emb.width) // 2, 400 - emb.height // 2))
    d = ImageDraw.Draw(img)
    d.text((W / 2, 780), "CAGEPULSE MMA", font=font(124, 850), fill=TXT, anchor="mm")
    d.text((W / 2, 880), "MANAGER", font=font(56, 700, 120), fill=RED, anchor="mm")
    img.convert("RGB").save(path)


def run(args):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *args], check=True)


plan = json.load(open(sys.argv[1]))
tmp = tempfile.mkdtemp()
parts, sounds, at = [], [], 0.0
for i, s in enumerate(plan["cenas"]):
    out = f"{tmp}/{i:02d}.mp4"
    dur = float(s["dur"])
    enc = ["-frames:v", str(round(dur * FPS)), "-r", str(FPS), "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "17", "-pix_fmt", "yuv420p", out]
    if s.get("final"):
        end_card(f"{tmp}/fim.png")
        run(["-loop", "1", "-framerate", str(FPS), "-i", f"{tmp}/fim.png", "-vf",
             f"zoompan=z='1+0.0004*on':x='(iw-iw/zoom)/2':y='(ih-ih/zoom)/2':d=1:s={W}x{H}:fps={FPS},fade=t=in:d=0.25:color=white,fade=t=out:st={dur - 0.5}:d=0.5", *enc])
    else:
        speed = float(s.get("ritmo", 1.0))
        have = len([f for f in os.listdir(s["quadros"]) if int(s["de"]) <= int(f[:-4])])
        if have < dur * FPS * speed:
            sys.exit(f"faltam quadros em {s['quadros']}: {have}")
        src = ["-framerate", str(FPS * speed), "-start_number", str(s["de"]), "-i", s["quadros"] + "/%05d.jpg"]
        f = f"[0:v]fps={FPS},setsar=1[v]"
        if s.get("texto"):
            caption(f"{tmp}/c{i}.png", s["texto"])
            src += ["-loop", "1", "-framerate", str(FPS), "-i", f"{tmp}/c{i}.png"]
            t0 = float(s.get("entra", 0.25))
            f += f";[1:v]format=rgba,fade=t=in:st={t0}:d=0.2:alpha=1[c];[v][c]overlay=0:0[v2]"
        run([*src, "-filter_complex", f, "-map", "[v2]" if s.get("texto") else "[v]", *enc])
    parts.append(out)
    for name, when in s.get("sons", []):
        sounds.append((name, at + when))
    print(f"{at:5.1f} s  {s.get('texto') or s.get('quadros', 'final')}")
    at += dur
open(f"{tmp}/lista.txt", "w").write("".join(f"file '{p}'\n" for p in parts))
args = ["-f", "concat", "-safe", "0", "-i", f"{tmp}/lista.txt", "-i", plan["trilha"]]
mix = "[1:a]volume=0.85[m]"; names = "[m]"
for n, (name, when) in enumerate(sounds):
    args += ["-i", f"{GAME}/assets/audio/luta/{name}"]
    mix += f";[{n + 2}:a]aresample=44100,aformat=channel_layouts=stereo,volume=1.6,adelay={int(when * 1000)}:all=1[s{n}]"
    names += f"[s{n}]"
mix += f";{names}amix=inputs={len(sounds) + 1}:duration=first:normalize=0,alimiter=limit=0.95,atrim=duration={at}[a]"
run([*args, "-filter_complex", mix, "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", sys.argv[2]])
print("ok", sys.argv[2], at)
