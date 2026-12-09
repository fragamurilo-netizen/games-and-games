# Monta o vídeo de apresentação 4:5 (1080x1350) para o Reddit, com legendas em inglês.
# uso: python3 monta_video.py PASTA saida.mp4
# PASTA tem hd/{a,b,c,luta}.avi e .log (Movie Maker), trilha.wav; cart/ e seg/ são criadas aqui.
import os, re, subprocess, sys
from PIL import Image, ImageDraw, ImageFont
D = os.path.dirname(os.path.abspath(__file__))
FONT = D + "/../../assets/fonts/Saira-Variable.ttf"
EMB = D + "/../../assets/brand/emblema.png"
WD, OUT = sys.argv[1], sys.argv[2]
HD, CART, SEGD = WD + "/hd", WD + "/cart", WD + "/seg"
for p in (CART, SEGD):
    os.makedirs(p, exist_ok=True)
FPS, W, H = 30, 1080, 1350
PH = 2338  # 780x1688 escalado para 1080 de largura
YEL = (255, 207, 13, 255); TXT = (243, 238, 228, 255); MUT = (200, 194, 184, 255); BLK = (10, 10, 10, 255); RED = (210, 10, 10, 255)


def font(sz, wght=800, wdth=80):
    f = ImageFont.truetype(FONT, sz)
    try:
        f.set_variation_by_axes([wght, wdth])
    except Exception:
        pass
    return f


def wrap(d, text, f, maxw):
    out, cur = [], ""
    for wd in text.split():
        t = (cur + " " + wd).strip()
        if d.textlength(t, font=f) > maxw and cur:
            out.append(cur); cur = wd
        else:
            cur = t
    if cur:
        out.append(cur)
    return out


def band(img, y0, y1, down):
    h = y1 - y0
    b = Image.new("RGBA", (W, h))
    px = b.load()
    for y in range(h):
        k = y if down else h - 1 - y
        a = int(250 * min(1.0, k / (h * 0.3)) ** 1.1)
        for x in range(W):
            px[x, y] = (10, 10, 10, a)
    img.alpha_composite(b, (0, y0))


def text_block(d, x, y, kicker, title, sub):
    fk, ft, fs = font(40, 800, 87.5), font(104, 800, 78), font(40, 500, 100)
    if kicker:
        d.rectangle([x, y + 12, x + 10, y + 44], fill=RED)
        d.text((x + 24, y), kicker.upper(), font=fk, fill=YEL)
        y += 60
    for ln in wrap(d, title.upper(), ft, W - 2 * x):
        d.text((x, y), ln, font=ft, fill=TXT, stroke_width=3, stroke_fill=BLK)
        y += 104
    y += 14
    for ln in wrap(d, sub, fs, W - 2 * x):
        d.text((x, y), ln, font=fs, fill=MUT, stroke_width=2, stroke_fill=BLK)
        y += 50
    return y


def measure(kicker, title, sub):
    img = Image.new("RGBA", (W, 10))
    return text_block(ImageDraw.Draw(img), 56, 0, kicker, title, sub)


def cap_phone(name, kicker, title, sub):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    if title:
        h = measure(kicker, title, sub)
        band(img, H - h - 190, H, True)
        text_block(ImageDraw.Draw(img), 56, H - h - 56, kicker, title, sub)
    img.save(f"{CART}/{name}.png")


def cap_stage(name, kicker, title, sub, sy):
    # Fundo opaco com o palco (1080x720) em sy: título em cima, texto embaixo.
    img = Image.new("RGBA", (W, H), (11, 12, 16, 255))
    img.paste((0, 0, 0, 0), (0, sy, W, sy + 720))
    d = ImageDraw.Draw(img)
    text_block(d, 56, 60, kicker, title, "")
    fs = font(42, 500, 100)
    y = sy + 720 + 50
    for ln in wrap(d, sub, fs, W - 112):
        d.text((56, y), ln, font=fs, fill=MUT)
        y += 54
    d.rectangle([0, sy - 6, W, sy - 1], fill=RED)
    img.save(f"{CART}/{name}.png")


def clips():
    r = {}
    for n in ("a", "b", "c", "luta"):
        for m in re.finditer(r"\[trecho\] (\S+) (\d+) (\d+)", open(f"{HD}/{n}.log").read()):
            r[(n, m.group(1))] = (int(m.group(2)), int(m.group(3)))
    return r


C = clips()
SY = 380
# (fonte, trecho, deslocamento s, duração s, tipo, corte inicial, corte final, áudio do jogo, kicker, título, texto)
SEG = [
    ("luta", "ko_fem", 0.0, 4.6, "stage", 0, 0, 0.9, "", "Noite de Luta", "An MMA management game for Android, with fights you actually watch."),
    ("a", "abertura", 1.5, 3.0, "phone", 260, 260, 0.0, "", "", ""),
    ("b", "criacao", 0.3, 5.4, "phone", 0, 300, 0.0, "Career mode", "Found your gym", "Name, city, colors and a drawn logo: 16 symbols, 6 frames."),
    ("a", "inicio", 0.2, 3.9, "phone", 0, 300, 0.0, "", "Run your week", "Offers, rivalries, trash talk and the bank account."),
    ("b", "academia", 0.4, 5.6, "phone", 0, 500, 0.0, "", "Grow the gym", "Cage, video room, nutrition, media studio and a house specialty."),
    ("b", "atleta", 0.2, 3.6, "phone", 0, 260, 0.0, "", "Every fighter is unique", "Attributes, personality, backstory and nicknames from the fans."),
    ("b", "camp", 0.3, 4.2, "phone", 0, 350, 0.0, "", "Fight camp", "Fly to a camp abroad, pick a sparring partner, peak on fight week."),
    ("a", "plano", 0.2, 3.1, "phone", 0, 200, 0.0, "", "Game plan", "Read the opponent and choose how to win."),
    ("a", "luta_rapida", 0.3, 7.0, "phone", 500, 500, 0.8, "", "Fight night, live", "Shout from the corner: Push! Breathe! Take him down!"),
    ("a", "resultado", 0.2, 2.6, "phone", 120, 120, 0.0, "", "Win, lose, rematch", "Purses, rankings, title shots."),
    ("luta", "intro", 1.0, 5.6, "stage", 0, 0, 0.9, "The fights", "Broadcast-style 2D fights", "Walkouts, announcer, referee and a live scorebug."),
    ("luta", "troca", 0.0, 6.0, "stage", 0, 0, 0.9, "", "Real striking", "Boxing, Muay Thai, karate: every fighter fights like their base."),
    ("luta", "clinch", 0.0, 5.0, "stage", 0, 0, 0.9, "", "Clinch work", "Thai plum, knees and elbows, pressed against the cage."),
    ("luta", "chao", 0.0, 6.4, "stage", 0, 0, 0.9, "", "Takedowns & ground and pound", "Guard passes, mount, cuts and blood."),
    ("luta", "finalizacao", 0.0, 8.4, "stage", 0, 0, 0.9, "", "Submissions", "Locked in, squeezed... out cold."),
    ("luta", "ko", 0.0, 10.0, "stage", 0, 0, 0.9, "", "Knockouts & replays", "Follow-up shots until the ref dives in, then the replay."),
    ("a", "visual", 0.4, 4.6, "phone", 0, 0, 0.0, "", "Hair, beards, looks", "Around 200 real-life haircuts and a full look editor."),
    ("c", "ufc_criacao", 0.1, 3.3, "phone", 0, 0, 0.0, "President mode", "Or run the promotion", "Take over the UFC, or build your own league."),
    ("c", "card_cheio", 0.2, 3.3, "phone", 0, 300, 0.0, "", "Book the card", "Matchmaking, contracts, numbered events."),
    ("c", "noite", 0.2, 3.1, "phone", 0, 250, 0.0, "", "Sell the night", "Hype meter, venue and ticket prices."),
    ("c", "principal", 9.3, 4.6, "phone", 500, 500, 0.8, "", "Watch the main event", ""),
    ("c", "cinturoes", 0.2, 3.6, "phone", 0, 200, 0.0, "", "Crown champions", "Lineages, title defenses, legacy."),
    ("a", "gala", 0.3, 4.2, "phone", 0, 300, 0.0, "", "Year-end awards", "Fighter, female fighter and fight of the year."),
]

lst, t = [], 0.0
for i, (src, name, off, dur, kind, cy0, cy1, gain, kick, title, sub) in enumerate(SEG):
    s0, s1 = C[(src, name)]
    start = s0 / FPS + off
    if (s1 - s0) / FPS - off < dur - 0.01:
        print("AVISO trecho curto", name, (s1 - s0) / FPS - off, dur)
    cap = f"cap_{i:02d}"
    if kind == "stage":
        cap_stage(cap, kick, title, sub, SY)
        f = f"[0:v]scale={W}:720,pad={W}:{H}:0:{SY}:black,setsar=1,fps={FPS}[v];[v][1:v]overlay=0:0:shortest=1"
    else:
        cap_phone(cap, kick, title, sub)
        cy = f"{cy0}+({cy1}-{cy0})*min(t/{dur * 0.7:.3f}\\,1)" if cy0 != cy1 else str(cy0)
        f = f"[0:v]scale={W}:{PH}:flags=lanczos,crop={W}:{H}:0:'{cy}',setsar=1,fps={FPS}[v];[v][1:v]overlay=0:0:shortest=1"
    f += f",fade=t=in:st=0:d=0.12:color=black,trim=duration={dur:.3f}[o]"
    if gain > 0:
        f += f";[0:a]atrim=duration={dur:.3f},volume={gain},aresample=44100,aformat=channel_layouts=stereo,apad=whole_dur={dur:.3f}[a]"
        amap = ["-map", "[a]"]
        ain = []
    else:
        f += f";[2:a]atrim=duration={dur:.3f}[a]"
        amap = ["-map", "[a]"]
        ain = ["-f", "lavfi", "-t", f"{dur:.3f}", "-i", "anullsrc=r=44100:cl=stereo"]
    o = f"{SEGD}/{i:02d}.mp4"
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-ss", f"{start:.3f}", "-t", f"{dur + 0.2:.3f}", "-i", f"{HD}/{src}.avi",
                    "-loop", "1", "-t", f"{dur:.3f}", "-i", f"{CART}/{cap}.png", *ain, "-filter_complex", f, "-map", "[o]", *amap,
                    "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS),
                    "-c:a", "aac", "-ar", "44100", "-ac", "2", "-t", f"{dur:.3f}", o], check=True)
    lst.append(o)
    print(f"{t:6.1f}s {name} {dur}")
    t += dur

# Cartela final.
img = Image.new("RGBA", (W, H), BLK)
emb = Image.open(EMB).convert("RGBA")
s = 430 / max(emb.size)
emb = emb.resize((int(emb.width * s), int(emb.height * s)), Image.LANCZOS)
img.alpha_composite(emb, ((W - emb.width) // 2, 230))
d = ImageDraw.Draw(img)
def center(text, y, f, fill):
    d.text(((W - d.textlength(text, font=f)) / 2, y), text, font=f, fill=fill)
center("NOITE DE", 700, font(96, 800, 87.5), TXT)
center("LUTA", 780, font(220, 800, 87.5), TXT)
d.rectangle([W // 2 - 90, 1042, W // 2 + 90, 1052], fill=YEL)
center("MMA MANAGEMENT GAME", 1090, font(50, 800, 80), YEL)
center("Career mode · President mode · Android", 1160, font(40, 500, 100), MUT)
img.save(f"{CART}/final.png")
END = 4.2
o = f"{SEGD}/99.mp4"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-t", f"{END}", "-i", f"{CART}/final.png", "-f", "lavfi", "-t", f"{END}", "-i", "anullsrc=r=44100:cl=stereo",
                "-filter_complex", f"[0:v]scale={W*2}:{H*2},zoompan=z='1+0.05*on/{int(END*FPS)}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={W}x{H}:fps={FPS},fade=t=in:st=0:d=0.15:color=white,trim=duration={END}[o]",
                "-map", "[o]", "-map", "1:a", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS), "-c:a", "aac", "-ar", "44100", "-ac", "2", o], check=True)
lst.append(o)
print(f"{t:6.1f}s final {END}  total {t + END:.1f}")
with open(SEGD + "/lista.txt", "w") as fh:
    for p in lst:
        fh.write(f"file '{p}'\n")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", SEGD + "/lista.txt", "-i", WD + "/trilha.wav",
                "-filter_complex", "[1:a]volume=0.55[m];[0:a][m]amix=inputs=2:duration=first:normalize=0,alimiter=limit=0.95[a]",
                "-map", "0:v", "-map", "[a]", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", OUT], check=True)
print("ok", OUT)
