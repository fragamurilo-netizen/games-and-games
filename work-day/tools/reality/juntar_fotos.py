# Junta as fotos de cada pasta em folhas de contato e resume os logs: python juntar_fotos.py ENTRADA SAIDA
import os, sys, glob, re
from concurrent.futures import ProcessPoolExecutor
from PIL import Image, ImageDraw
src, dst = sys.argv[1:3]
os.makedirs(dst, exist_ok=True)
def folha(a):
    nome, k, fs, cols, w = a
    ims = []
    for f in fs:
        im = Image.open(f).convert("RGB"); im = im.resize((w, max(1, im.height * w // im.width)), Image.LANCZOS)
        ImageDraw.Draw(im).text((6, 4), os.path.splitext(os.path.basename(f))[0], fill=(255, 230, 60), stroke_width=2, stroke_fill=(0, 0, 0)); ims.append(im)
    h = max(i.height for i in ims); rows = -(-len(ims) // cols); s = Image.new("RGB", (w * cols, h * rows))
    for i, im in enumerate(ims): s.paste(im, (i % cols * w, i // cols * h))
    s.save("%s/%s_%d.jpg" % (dst, nome, k), quality=86)
def solta(a):
    Image.open(a[0]).convert("RGB").save(a[1], quality=88)
if __name__ == "__main__":
    t, u = [], []
    for d in sorted(x for x in glob.glob(src + "/**/", recursive=True)):
        fs = sorted(f for e in ("jpg", "png") for f in glob.glob(d + "*." + e)); nome = os.path.basename(os.path.normpath(d))
        big = [f for f in fs if Image.open(f).width > 1700]
        for f in big: u.append((f, "%s/%s_%s.jpg" % (dst, nome, os.path.splitext(os.path.basename(f))[0])))
        fs = [f for f in fs if f not in big]
        for k in range(0, len(fs), 6): t.append((nome, k // 6, fs[k:k + 6], min(2, len(fs[k:k + 6])), 960 if len(fs) > 1 else Image.open(fs[0]).width))
    with ProcessPoolExecutor() as ex: list(ex.map(folha, t)); list(ex.map(solta, u))
    out = []
    for f in sorted(glob.glob(src + "/**/*.log", recursive=True)):
        L = open(f, encoding="utf8", errors="replace").read().split("\n"); seen = {}
        for i, l in enumerate(L):
            if re.search(r"SCRIPT ERROR|Parse Error|Compile Error|SHADER ERROR|FALHA|NAO TERMINOU|^ERROR", l):
                k = re.sub(r"\d+(\.\d+)?", "#", l) + (L[i + 1].strip() if i + 1 < len(L) and L[i + 1].strip().startswith("at:") else ""); seen.setdefault(k, [0, l, L[i + 1:i + 4]]); seen[k][0] += 1
        out.append("=" * 20 + " " + os.path.basename(f)); out += [l for l in L if l.startswith("RESUMO")]
        for n, l, c in sorted(seen.values(), key=lambda x: -x[0])[:40]: out.append("%dx %s" % (n, l)); out += ["      " + x.strip() for x in c if x.strip().startswith("at:") or "gd:" in x]
        out.append("-- fim do log --"); out += [l[:1700] for l in L[-22:]]
    open(dst + "/resumo.txt", "w", encoding="utf8").write("\n".join(out))
