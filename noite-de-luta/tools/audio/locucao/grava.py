#!/usr/bin/env python3
"""Grava as falas da cabine (falas.txt) e os sobrenomes, e monta os bancos do jogo. Leia o LEIAME.md.

python3 grava.py --lingua=pt --modelos=PASTA --tmp=PASTA [--parte=0/2] [--nomes]   grava os trechos que faltam
python3 grava.py --lingua=pt --tmp=PASTA --junta                                   monta assets/audio/voz/cabine/
"""
import argparse, difflib, hashlib, json, re, subprocess, unicodedata
from pathlib import Path

AQUI = Path(__file__).resolve().parent
SAIDA = AQUI.parents[2] / "assets/audio/voz/cabine"
SR = 22050
VOZ = {  # (motor, voz, tom, ritmo) do narrador e do comentarista
    "pt": [("piper", "pt_BR-faber-medium", 1.0, 1.06), ("piper", "pt_BR-cadu-medium", 0.97, 1.02)],
    "en": [("kokoro", "am_fenrir", 1.0, 1.08), ("kokoro", "am_michael", 0.98, 1.06)],
    "es": [("kokoro", "em_alex", 1.0, 1.10), ("piper", "es_ES-davefx-medium", 0.98, 1.0)],
}
ANIMO = [(1.0, 1.0, 1.4), (1.045, 1.08, 2.2), (1.10, 1.14, 3.4)]  # tom, ritmo e saturação por energia
CANTO = {"pt": ["o canto vermelho", "o canto azul"], "en": ["the red corner", "the blue corner"], "es": ["la esquina roja", "la esquina azul"]}
JUNTA = [("de o ", "do "), ("para o ", "para o ")]
# Concordância no masculino: numa luta de mulheres a cabine escolhe outra variação.
MASC = {"pt": r"\b(dois|trocadores|campeão|dono|juntos)\b", "en": r"$^", "es": r"\b([Ll]os dos|Estos dos|golpeadores|campeón|dueño|[Ee]l que)\b"}


def chave(s):
    s = unicodedata.normalize("NFKD", s.casefold().replace("ł", "l").replace("ø", "o").replace("đ", "d").replace("ı", "i").replace("ß", "ss"))
    return re.sub(r"[^a-z0-9]", "", s)


def le(lingua):
    out, key = [], None
    for linha in (AQUI / "falas.txt").read_text("utf8").splitlines():
        if linha.startswith("#") or not linha.strip():
            continue
        if linha[:4] in ("pt: ", "en: ", "es: "):
            if linha[:2] == lingua:
                out.append((*key, linha[4:].split("|")))
        else:
            k, v, e = linha.split()
            key = (k, 0 if v == "N" else 1, int(e))
    return out


def partes(texto, lingua):
    """Os trechos a gravar de uma fala: o corpo sem nome e, quando o nome faz falta na frase, uma versão por canto."""
    if "@" not in texto:
        return {"c": texto}
    if re.search(r"[.!?] @$", texto):
        return {"c": texto[:-2]}
    d = {}
    for lado, nome in zip("rb", CANTO[lingua]):
        s = texto.replace("@", nome)
        s = s.replace(" de o ", " do ")
        s = re.sub(r"([.!?¡]\s*|^)([a-z])", lambda m: m.group(1) + m.group(2).upper(), s)
        d[lado] = s if s[-1] in ".!?" else s + "."
    if texto.endswith(" @"):
        d["c"] = texto[:-2]
    return d


def tarefas(lingua, nomes):
    out = []
    if nomes:
        for grupo in ("gerados", "reais"):
            for n in (AQUI / f"nomes_{grupo}.txt").read_text("utf8").split("\n"):
                if n.strip():
                    out.append((n.strip() + "!", 0, 1))
        return out[: 10**6]
    for _k, voz, e, vs in le(lingua):
        for v in vs:
            out += [(p, voz, e) for p in partes(v, lingua).values()]
    return out


def arq(tmp, lingua, texto, voz, e):
    return Path(tmp) / lingua / (hashlib.md5(f"{texto}|{voz}|{e}".encode()).hexdigest()[:16] + ".mp3")


def acaba(x, sr, tom, sat):
    """Tira o silêncio, põe no tom da energia, dá presença e pressão de locução e nivela."""
    import numpy as np
    from scipy.signal import butter, resample, sosfilt
    y = resample(x, max(1, int(len(x) * SR / sr / tom))).astype("float64")
    y = sosfilt(butter(2, 95, "hp", fs=SR, output="sos"), y)
    y += 0.45 * sosfilt(butter(1, [2200, 5200], "bp", fs=SR, output="sos"), y)
    env = np.sqrt(np.convolve(y ** 2, np.ones(441) / 441, "same"))
    vivo = np.nonzero(env > 0.02 * env.max())[0]
    y, env = y[max(0, vivo[0] - 330): vivo[-1] + 900], env[max(0, vivo[0] - 330): vivo[-1] + 900]
    y *= (np.maximum(env, 0.08 * env.max()) / env.max()) ** -0.35  # compressão suave
    y = np.tanh(sat * y / np.abs(y).max()) / np.tanh(sat)
    f = 110
    y[:f] *= np.linspace(0, 1, f); y[-700:] *= np.linspace(1, 0, 700)
    alto = np.sqrt((y[np.abs(y) > 0.05] ** 2).mean())
    return np.clip(y * min(0.2 / alto, 0.97 / np.abs(y).max()), -0.98, 0.98)


def _um_nucleo():
    """Uma linha de execução por sessão do ONNX: vários processos em paralelo rendem mais assim."""
    import onnxruntime as ort
    abre = ort.InferenceSession
    def nova(*args, **kw):
        op = kw.get("sess_options") or ort.SessionOptions()
        op.intra_op_num_threads = op.inter_op_num_threads = 1
        kw["sess_options"] = op
        return abre(*args, **kw)
    ort.InferenceSession = nova


def grava(a):
    import numpy as np
    _um_nucleo()
    todas = list(dict.fromkeys(tarefas(a.lingua, a.nomes)))
    i, n = map(int, a.parte.split("/"))
    todas = [t for t in todas[i::n] if not arq(a.tmp, a.lingua, *t).exists()]
    (Path(a.tmp) / a.lingua).mkdir(parents=True, exist_ok=True)
    motores, ouvido = {}, None
    if not a.nomes:
        from faster_whisper import WhisperModel
        ouvido = WhisperModel("small", device="cpu", compute_type="int8", cpu_threads=1)

    def diz(texto, voz, ritmo, solto):
        motor, nome, _t, _r = VOZ[a.lingua][voz]
        if motor == "piper":
            from piper import PiperVoice, SynthesisConfig
            v = motores.setdefault(nome, None) or motores.__setitem__(nome, PiperVoice.load(f"{a.modelos}/{nome}.onnx")) or motores[nome]
            c = list(v.synthesize(texto, SynthesisConfig(length_scale=1 / ritmo, noise_scale=solto, noise_w_scale=0.5)))
            return np.concatenate([p.audio_float_array for p in c]), c[0].sample_rate
        if "k" not in motores:
            from kokoro_onnx import Kokoro
            motores["k"] = Kokoro(f"{a.modelos}/kokoro.onnx", f"{a.modelos}/voices.bin")
        return motores["k"].create(texto, voice=nome, speed=ritmo, lang={"pt": "pt-br", "en": "en-us", "es": "es"}[a.lingua])

    def confere(x, sr, texto):
        from scipy.signal import resample
        y = np.pad(resample(x, int(len(x) * 16000 / sr)).astype("float32"), 6000)
        seg, _ = ouvido.transcribe(y, language=a.lingua, beam_size=2, initial_prompt={"pt": "Narração de uma luta de MMA.", "en": "Commentary of an MMA fight.", "es": "Narración de una pelea de MMA."}[a.lingua])
        ouviu = " ".join(s.text for s in seg)
        return difflib.SequenceMatcher(None, chave(texto), chave(ouviu)).ratio(), ouviu.strip()

    for texto, voz, e in todas:
        _m, _n, tom, ritmo = VOZ[a.lingua][voz]
        t2, r2, sat = ANIMO[e]
        tom, ritmo = tom * t2, ritmo * r2
        melhor = None
        for solto, freio in ([(0.7, 1.0)] if a.nomes else [(0.75, 1.0), (0.5, 0.93), (0.667, 0.86), (0.4, 0.8)]):
            x, sr = diz(texto, voz, ritmo * freio / tom, solto)
            nota, ouviu = (1.0, "") if a.nomes else confere(x, sr, texto)
            if melhor is None or nota > melhor[0]:
                melhor = (nota, x, sr, ouviu)
            if nota >= 0.88:
                break
        nota, x, sr, ouviu = melhor
        y = acaba(x, sr, tom, sat)
        alvo = arq(a.tmp, a.lingua, texto, voz, e)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libmp3lame", "-b:a", "32k",
                        "-write_xing", "0", "-id3v2_version", "0", "-f", "mp3", str(alvo)], input=y.astype("float32").tobytes(), check=True)
        if not a.nomes:
            print(f"{nota:.2f}\t{voz}\t{len(y)/SR:.2f}\t{texto}\t{ouviu}", flush=True)


def junta(a):
    SAIDA.mkdir(parents=True, exist_ok=True)
    def banco(nome):
        return {"dados": bytearray(), "nome": nome}
    def poe(b, t):
        f = arq(a.tmp, a.lingua, *t)
        if a.parcial and not f.exists():  # só para testar o jogo antes de a gravação acabar
            f = next(f.parent.glob("*.mp3"))
        d = f.read_bytes()
        b["dados"] += d
        return [len(b["dados"]) - len(d), len(d), round(len(d) * 8 / 32000, 2)]
    b = banco(a.lingua)
    falas = {}
    for k, voz, e, vs in le(a.lingua):
        tomadas = []
        for v in vs:
            t = {"s": v}
            if re.search(MASC[a.lingua], v):
                t["m"] = 1
            t.update({lado: poe(b, (p, voz, e)) for lado, p in partes(v, a.lingua).items()})
            tomadas.append(t)
        falas[k] = {"v": voz, "e": e, "t": tomadas}
    nomes = lambda b2, g: {chave(n): poe(b2, (n.strip() + "!", 0, 1)) for n in (AQUI / f"nomes_{g}.txt").read_text("utf8").split("\n") if n.strip() and arq(a.tmp, a.lingua, n.strip() + "!", 0, 1).exists()}
    ficha = {"falas": falas, "nomes": nomes(b, "gerados")}
    r = banco("reais_" + a.lingua)
    reais = {"nomes": nomes(r, "reais")}
    for bb, doc in ((b, ficha), (r, reais)):
        (SAIDA / f"{bb['nome']}.bin").write_bytes(bb["dados"])
        (SAIDA / f"{bb['nome']}.json").write_text(json.dumps(doc, ensure_ascii=False, separators=(",", ":")), "utf8")
        print(bb["nome"], len(bb["dados"]) // 1024, "KB", len(doc.get("falas", {})), "chaves", len(doc["nomes"]), "nomes")


p = argparse.ArgumentParser()
p.add_argument("--lingua", required=True); p.add_argument("--modelos", default="."); p.add_argument("--tmp", required=True)
p.add_argument("--parte", default="0/1"); p.add_argument("--nomes", action="store_true"); p.add_argument("--junta", action="store_true"); p.add_argument("--parcial", action="store_true")
a = p.parse_args()
junta(a) if a.junta else grava(a)
