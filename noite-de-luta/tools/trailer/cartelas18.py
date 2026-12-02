# Legendas e cartela final do vídeo da 1.8.0, no visual de cartaz (preto, amarelo #FFCF0D).
# uso: python3 cartelas18.py PASTA [vertical|reddit]   (TR_LANG=en para os letreiros em inglês)
import os, sys
from PIL import Image, ImageDraw, ImageFont
D = os.path.dirname(os.path.abspath(__file__))
FONT = D + "/../../assets/fonts/Saira-Variable.ttf"
EMB = D + "/../../assets/brand/emblema.png"
OUT = sys.argv[1]
FMT = sys.argv[2] if len(sys.argv) > 2 else "vertical"
W, H = (1080, 1920) if FMT == "vertical" else (1080, 1350)
YEL = (255, 207, 13, 255); TXT = (243, 238, 228, 255); MUT = (185, 178, 166, 255); BLK = (10, 10, 10, 255)
os.makedirs(OUT, exist_ok=True)


def font(sz, wght=800, wdth=80):
    f = ImageFont.truetype(FONT, sz)
    try:
        f.set_variation_by_axes([wght, wdth])
    except Exception:
        pass
    return f


def caption(name, kicker, title, top=False):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    lines = title.upper().split("\n")
    bh = 330 if top else 560
    band = Image.new("RGBA", (W, bh))
    px = band.load()
    for y in range(bh):
        k = (bh - 1 - y) if top else y
        a = int(245 * min(1.0, k / (bh * 0.44)) ** 1.3)
        for x in range(W):
            px[x, y] = (10, 10, 10, a)
    img.alpha_composite(band, (0, 0 if top else H - bh))
    d = ImageDraw.Draw(img)
    ft = font(112, 800, 80)
    fk = font(40, 800, 87.5)
    bottom_pad = 110 if FMT == "vertical" else 70
    y = 92 if top else H - bottom_pad - len(lines) * 108
    if kicker:
        d.rectangle([56, y - 46, 66, y - 14], fill=YEL)
        d.text((80, y - 56), kicker.upper(), font=fk, fill=YEL)
    for ln in lines:
        d.text((56, y), ln, font=ft, fill=TXT, stroke_width=3, stroke_fill=BLK)
        y += 108
    img.save(f"{OUT}/cap_{name}.png")


CAPS = {
    "novo": ("Noite de Luta 1.8", "Está tudo\nnovo", False),
    "criacao": ("Nova carreira", "Sorteie sua\nacademia", False),
    "academia": ("Estrutura", "Sua academia\ncresce", False),
    "mercado": ("Mercado", "Contrate gente\nda sua terra", False),
    "proposta": ("Proposta", "Atleta paga\npra treinar", False),
    "ranking": ("Mundo real", "Brasil, EUA,\nDaguestão...", False),
    "historico": ("Histórico", "Cada luta\nfica marcada", False),
    "financas": ("Finanças", "Faça a academia\ndar lucro", False),
    "golpes": ("Luta 2D", "Artes marciais\nde verdade", True),
    "chao": ("No chão", "Finalização\nde verdade", True),
    "ko": ("Nocaute", "Com replay", True),
}
END = ("JOGO DE GESTÃO DE MMA", "Versão 1.8 · Android")
if os.environ.get("TR_LANG") == "en":
    CAPS = {
        "novo": ("Noite de Luta 1.8", "Everything\nis new", False),
        "criacao": ("New career", "Roll your\nown gym", False),
        "academia": ("Facilities", "Watch your\ngym grow", False),
        "mercado": ("Market", "Sign fighters\nfrom home", False),
        "proposta": ("Offer", "Athletes pay\nto train", False),
        "ranking": ("Real world", "Brazil, USA,\nDagestan...", False),
        "historico": ("Fight history", "Every fight\nis on record", False),
        "financas": ("Finances", "Make your gym\nturn a profit", False),
        "golpes": ("2D fights", "Real martial\narts", True),
        "chao": ("On the ground", "Real\nsubmissions", True),
        "ko": ("Knockout", "With replay", True),
    }
    END = ("MMA MANAGEMENT GAME", "Version 1.8 · Android")
for k, (a, b, top) in CAPS.items():
    caption(k, a, b, top)

# Cartela final.
img = Image.new("RGBA", (W, H), BLK)
emb = Image.open(EMB).convert("RGBA")
s = 430 / max(emb.size)
emb = emb.resize((int(emb.width * s), int(emb.height * s)), Image.LANCZOS)
oy = (H - 1350) // 2
img.alpha_composite(emb, ((W - emb.width) // 2, 250 + oy))
d = ImageDraw.Draw(img)


def center(text, y, f, fill):
    w = d.textlength(text, font=f)
    d.text(((W - w) / 2, y), text, font=f, fill=fill)


center("NOITE DE", 720 + oy, font(96, 800, 87.5), TXT)
center("LUTA", 800 + oy, font(220, 800, 87.5), TXT)
d.rectangle([W // 2 - 90, 1062 + oy, W // 2 + 90, 1072 + oy], fill=YEL)
center(END[0], 1110 + oy, font(50, 800, 80), YEL)
center(END[1], 1180 + oy, font(40, 500, 100), MUT)
img.save(f"{OUT}/final.png")
print("ok")
