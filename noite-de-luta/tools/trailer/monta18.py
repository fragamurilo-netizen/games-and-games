# Monta o vídeo da 1.8.0 a partir de uma gravação do trailer18_runner (780x1688).
# uso: TR_SEG=cortes.py python3 monta18.py PASTA saida.mp4 [vertical|reddit]
#   PASTA tem uma subpasta por gravação (c.avi e c.log), cart/ (de cartelas18.py no mesmo formato)
#   e trilha.wav. Cada corte em TR_SEG é (gravação, trecho, deslocamento s, duração s,
#   corte vertical início, corte fim, legenda, flash).
import re, subprocess, sys, os
W_DIR = sys.argv[1]
OUT = sys.argv[2]
FMT = sys.argv[3] if len(sys.argv) > 3 else "vertical"
FPS = 30
W, H = (1080, 1920) if FMT == "vertical" else (1080, 1350)
SCALED_H = 2338  # 780x1688 levado a 1080 de largura



def clips(src):
    log = open(f"{W_DIR}/{src}/c.log").read()
    return {m.group(1): (int(m.group(2)), int(m.group(3))) for m in re.finditer(r"\[trecho\] (\S+) (\d+) (\d+)", log)}


# Os cortes verticais valem para a imagem escalada a 1080x2338; no vertical o corte é 1920 de altura.
SEG = eval(open(os.environ["TR_SEG"]).read()) if os.environ.get("TR_SEG") else []
os.makedirs(W_DIR + "/seg", exist_ok=True)
lst = []
t = 0.0
for i, (src, name, off, dur, cy0, cy1, cap, flash) in enumerate(SEG):
    c = clips(src)[name]
    start = c[0] / FPS + off
    avail = (c[1] - c[0]) / FPS - off
    if avail < dur - 0.01:
        print("AVISO trecho curto", name, avail, dur)
    o = f"{W_DIR}/seg/{i:02d}.mp4"
    cy = f"{cy0}+({cy1}-{cy0})*min(t/{dur * 0.7:.3f}\\,1)" if cy0 != cy1 else str(cy0)
    f = f"[0:v]scale=1080:{SCALED_H}:flags=lanczos,crop={W}:{H}:0:'{cy}',setsar=1,fps={FPS}"
    inputs = ["-ss", f"{start:.3f}", "-t", f"{dur:.3f}", "-i", f"{W_DIR}/{src}/c.avi"]
    if cap:
        inputs += ["-loop", "1", "-t", f"{dur:.3f}", "-i", f"{W_DIR}/cart/cap_{cap}.png"]
        f += "[v];[v][1:v]overlay=0:0:shortest=1"
    if flash:
        f += ",fade=t=in:st=0:d=0.15:color=white"
    f += f",trim=duration={dur:.3f}[o]"
    subprocess.run(["ffmpeg", "-v", "error", "-y", *inputs, "-filter_complex", f, "-map", "[o]", "-an",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS), o], check=True)
    lst.append(o)
    print(f"{t:5.1f}s {name} {dur}")
    t += dur
END_DUR = 3.6
o = f"{W_DIR}/seg/99.mp4"
subprocess.run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-t", f"{END_DUR}", "-i", f"{W_DIR}/cart/final.png", "-filter_complex",
                f"[0:v]scale={W*2}:{H*2},zoompan=z='1+0.05*on/{int(END_DUR*FPS)}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s={W}x{H}:fps={FPS},fade=t=in:st=0:d=0.15:color=white,trim=duration={END_DUR}[o]",
                "-map", "[o]", "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p", "-r", str(FPS), o], check=True)
lst.append(o)
print(f"{t:5.1f}s final {END_DUR}  total {t + END_DUR:.1f}")
with open(W_DIR + "/seg/lista.txt", "w") as fh:
    for p in lst:
        fh.write(f"file '{p}'\n")
subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", W_DIR + "/seg/lista.txt", "-i", W_DIR + "/trilha.wav",
                "-map", "0:v", "-map", "1:a", "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-shortest", "-movflags", "+faststart", OUT], check=True)
print("ok", OUT)
