#!/usr/bin/env python3
"""Fotos livres do Wikimedia Commons, recortadas: crédito, download, recorte do fundo, medidas de cor e pacotes.

  python3 tools/pipeline/fotos_mundo.py creditos|baixar|recortar|empacotar [quantas]

Tudo retoma de onde parou (build/fotos). Ordem: do nome mais conhecido ao menos conhecido. Só detecta ONDE está o
rosto, para enquadrar; nada de reconhecimento. Foto com mais de uma pessoa em destaque é descartada, para nunca
trocar uma pessoa por outra. Precisa de: onnxruntime, opencv-python-headless, pillow, numpy (recortar).
"""
import hashlib, html, json, re, sys, time, urllib.error, urllib.parse, urllib.request, zipfile
from pathlib import Path
from rede import AGENTE, RAIZ, Recusado, _pedir

BUILD = RAIZ / "build" / "fotos"
MODELOS = RAIZ / "build" / "modelos"
CREDITOS = BUILD / "creditos.json"
FICHA = BUILD / "recortes.json"
SAIDA = RAIZ / "data" / "fotos"
LARG, ALT = 320, 400


def lista(quantas):
    g = json.loads((RAIZ / "build/coleta/gente.json").read_text(encoding="utf-8"))
    g = {p["id"]: p for p in g if p.get("img")}
    ordem = json.loads((RAIZ / "build/coleta/ordem.json").read_text(encoding="utf-8"))   # montar_mundo.py decide quem vem primeiro
    return [(q, urllib.parse.unquote(g[q]["img"].rsplit("/", 1)[-1]).replace("_", " ")) for q in ordem[:quantas] if q in g]


def limpa(t):
    t = re.sub(r"<[^>]+>", " ", html.unescape(t or ""))
    return re.sub(r"\s+", " ", t).strip()[:90]


def creditos(quantas):
    """Autor e licença, 50 arquivos por pedido, no ritmo que o servidor pedir."""
    BUILD.mkdir(parents=True, exist_ok=True)
    d = json.loads(CREDITOS.read_text(encoding="utf-8")) if CREDITOS.exists() else {}
    falta = [(q, n) for q, n in lista(quantas) if q not in d]
    for i in range(0, len(falta), 50):
        lote = falta[i:i + 50]
        por_nome = {}
        for q, n in lote:
            por_nome.setdefault(n, []).append(q)
        corpo = urllib.parse.urlencode({"action": "query", "format": "json", "formatversion": "2", "titles": "|".join("File:" + n for n in por_nome), "prop": "imageinfo",
                                        "iiprop": "extmetadata|size", "iiextmetadatafilter": "Artist|LicenseShortName|Credit", "maxlag": "5"}).encode()
        try:
            r = json.loads(_pedir("https://commons.wikimedia.org/w/api.php", corpo, tentativas=60, teto_espera=90))
        except Recusado as e:
            print("  recusado", e, flush=True)
            continue
        if "query" not in r:
            print("  resposta estranha", str(r)[:200], flush=True)
            time.sleep(30)
            continue
        volta = {x["to"]: x["from"] for x in r["query"].get("normalized", [])}
        for p in r["query"]["pages"]:
            n = p["title"]
            n = volta.get(n, n)[5:]
            qs = por_nome.get(n) or por_nome.get(p["title"][5:]) or []
            ii = (p.get("imageinfo") or [{}])[0]
            em = ii.get("extmetadata") or {}
            c = {"arq": n, "autor": limpa((em.get("Artist") or {}).get("value")) or limpa((em.get("Credit") or {}).get("value")) or "Autoria não informada",
                 "lic": limpa((em.get("LicenseShortName") or {}).get("value")), "w": ii.get("width", 0), "h": ii.get("height", 0)}
            for q in qs:
                d[q] = c
        CREDITOS.write_text(json.dumps(d, ensure_ascii=False), encoding="utf-8")
        print(f"  créditos: {len(d)}", flush=True)
        time.sleep(2)


class Espera(Exception):
    """O servidor pediu para voltar depois."""


def _pede(u):
    req = urllib.request.Request(u, headers={"User-Agent": AGENTE, "Accept": "image/*"})
    try:
        with urllib.request.urlopen(req, timeout=40) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        if e.code in (429, 500, 502, 503, 504):
            ra = e.headers.get("Retry-After", "")
            raise Espera(ra if ra.isdigit() else "10") from e
        return None


def _baixa(q, nome, larg):
    alvo = BUILD / "bruto" / f"{q}.jpg"
    if alvo.exists():
        return "ja"
    n = nome.replace(" ", "_")
    if n.lower().endswith((".svg", ".gif", ".pdf", ".djvu")):
        return "vetor"
    h = hashlib.md5(n.encode()).hexdigest()
    base, e = "https://upload.wikimedia.org/wikipedia/commons/", urllib.parse.quote(n, safe="")
    tif = n.lower().endswith((".tif", ".tiff"))
    fim = ".jpg" if tif or n.lower().endswith((".webp", ".xcf")) else ""
    for w in (larg, 250, 0):
        b = _pede(f"{base}thumb/{h[0]}/{h[:2]}/{e}/{'lossy-page1-' if tif else ''}{w}px-{e}{fim}" if w else f"{base}{h[0]}/{h[:2]}/{e}")
        if b is None:
            continue  # largura maior que o original: tenta a próxima
        if len(b) > 12_000_000:
            return "grande"
        t = alvo.with_suffix(".tmp")
        t.write_bytes(b)
        t.replace(alvo)
        return "ok"
    return "sem arquivo"


def baixar(quantas):
    """Uma conexão só. Quando o servidor pede para esperar, espera e passa para a próxima; a recusada volta ao fim da
    vez de 60, para o nome mais conhecido continuar vindo primeiro."""
    (BUILD / "bruto").mkdir(parents=True, exist_ok=True)
    t0, conta = time.time(), {}
    fila = [(q, n) for q, n in lista(quantas) if not (BUILD / "bruto" / f"{q}.jpg").exists()]
    while fila:
        q, n = fila.pop(0)
        try:
            r = _baixa(q, n, 500)
            time.sleep(1.0)
        except Espera as e:
            r = "espera"
            fila.insert(min(60, len(fila)), (q, n))
            time.sleep(float(str(e)) + 0.5)
        except Exception as e:
            r = "erro"
            fila.insert(min(300, len(fila)), (q, n))
            time.sleep(5)
        conta[r] = conta.get(r, 0) + 1
        if sum(conta.values()) % 20 == 0:
            print(f"  fotos: {conta} faltam {len(fila)} ({time.time() - t0:.0f}s)", flush=True)
    print("== fotos", conta, flush=True)


# ---------------------------------------------------------------- recorte

class Olho:
    """Detector de rosto (SCRFD): devolve caixa, nota e cinco pontos."""

    def __init__(self, ort, np, cv2):
        self.np, self.cv2 = np, cv2
        z = zipfile.ZipFile(MODELOS / "buffalo_sc.zip")
        so = ort.SessionOptions(); so.intra_op_num_threads = 1
        self.s = ort.InferenceSession(z.read("det_500m.onnx"), so, providers=["CPUExecutionProvider"])
        self.e = self.s.get_inputs()[0].name

    def ve(self, im, lado=640, corte=0.5):
        np, cv2 = self.np, self.cv2
        h, w = im.shape[:2]
        k = lado / max(h, w)
        r = cv2.resize(im, (int(w * k), int(h * k)))
        t = np.zeros((lado, lado, 3), np.uint8)
        t[:r.shape[0], :r.shape[1]] = r
        x = ((t.astype(np.float32) - 127.5) / 128.0).transpose(2, 0, 1)[None]
        o = self.s.run(None, {self.e: x})
        cx, nt, kp = [], [], []
        for i, p in enumerate((8, 16, 32)):
            s, b, l = o[i].reshape(-1), o[i + 3].reshape(-1, 4) * p, o[i + 6].reshape(-1, 10) * p
            n = lado // p
            g = np.stack(np.mgrid[:n, :n][::-1], -1).reshape(-1, 2) * p
            g = np.repeat(g, 2, 0).astype(np.float32)
            m = s > corte
            if m.any():
                a = g[m]
                cx.append(np.concatenate([a - b[m][:, :2], a + b[m][:, 2:]], 1)); nt.append(s[m]); kp.append(l[m].reshape(-1, 5, 2) + a[:, None])
        if not cx:
            return []
        cx, nt, kp = np.concatenate(cx) / k, np.concatenate(nt), np.concatenate(kp) / k
        q = cv2.dnn.NMSBoxes([[float(a), float(b), float(c - a), float(d - b)] for a, b, c, d in cx], nt.tolist(), corte, 0.4)
        return [(cx[i], float(nt[i]), kp[i]) for i in np.array(q).reshape(-1)]


def _um(q):
    """Recorta uma foto. Devolve as medidas, ou o motivo de ter sido descartada."""
    import cv2, numpy as np
    from PIL import Image, ImageOps
    g = _um.__dict__
    if "olho" not in g:
        import onnxruntime as ort
        ort.disable_telemetry_events()
        g["olho"] = Olho(ort, np, cv2)
        so = ort.SessionOptions(); so.intra_op_num_threads = 1
        g["rede"] = ort.InferenceSession(str(MODELOS / "u2net_human_seg.onnx"), so, providers=["CPUExecutionProvider"])
    try:
        im = ImageOps.exif_transpose(Image.open(BUILD / "bruto" / f"{q}.jpg")).convert("RGB")
    except Exception as e:
        return q, {"erro": "ilegivel"}
    a = np.asarray(im)
    rs = g["olho"].ve(a[:, :, ::-1].copy())
    if not rs:
        return q, {"erro": "sem rosto"}
    area = lambda r: (r[0][2] - r[0][0]) * (r[0][3] - r[0][1])
    rs.sort(key=area, reverse=True)
    if len(rs) > 1 and area(rs[1]) > area(rs[0]) * 0.42:
        return q, {"erro": "mais de uma pessoa"}
    cx, nota, kp = rs[0]
    H, W = a.shape[:2]
    alt = cx[3] - cx[1]
    if alt < 46:
        return q, {"erro": "rosto pequeno"}
    olhos = (kp[0] + kp[1]) / 2
    centro = float((cx[0] + cx[2]) / 2 * 0.6 + olhos[0] * 0.4)
    # Quadro padrão: o rosto ocupa a mesma altura em todas as fotos e os olhos ficam na mesma linha.
    ah = alt / 0.44
    aw = ah * LARG / ALT
    x0, y0 = centro - aw / 2, float(cx[1] + alt * 0.42) - ah * 0.40
    esc = ALT / ah
    M = np.float32([[esc, 0, -x0 * esc], [0, esc, -y0 * esc]])
    inter = cv2.INTER_AREA if esc < 0.75 else cv2.INTER_CUBIC
    if esc < 0.5:  # reduz antes, para não serrilhar
        k = esc * 1.6
        a = cv2.resize(a, None, fx=k, fy=k, interpolation=cv2.INTER_AREA)
        M = np.float32([[esc / k, 0, -x0 * esc], [0, esc / k, -y0 * esc]])
        inter = cv2.INTER_LINEAR
    qd = cv2.warpAffine(a, M, (LARG, ALT), flags=inter, borderMode=cv2.BORDER_REPLICATE)
    dentro = cv2.warpAffine(np.full(a.shape[:2], 255, np.uint8), M, (LARG, ALT), flags=cv2.INTER_LINEAR, borderValue=0)
    t = cv2.resize(qd, (320, 320), interpolation=cv2.INTER_AREA).astype(np.float32)
    t = (t / max(t.max(), 1) - np.float32([0.485, 0.456, 0.406])) / np.float32([0.229, 0.224, 0.225])
    o = g["rede"].run(None, {g["rede"].get_inputs()[0].name: t.transpose(2, 0, 1)[None]})[0][0, 0]
    o = (o - o.min()) / max(1e-6, o.max() - o.min())
    al = cv2.resize(o, (LARG, ALT), interpolation=cv2.INTER_CUBIC)
    al = np.clip((al - 0.18) / 0.64, 0, 1)
    b = (al > 0.5).astype(np.uint8)
    n, rot, st, _ = cv2.connectedComponentsWithStats(b)
    if n < 2:
        return q, {"erro": "sem recorte"}
    maior = 1 + int(np.argmax(st[1:, 4]))
    perto = cv2.dilate((rot == maior).astype(np.uint8), np.ones((9, 9), np.uint8))
    al = al * perto * (dentro / 255.0)
    fr = al[int(ALT * 0.28):int(ALT * 0.58), int(LARG * 0.34):int(LARG * 0.66)]
    if fr.mean() < 0.9 or al.mean() < 0.2:
        return q, {"erro": "recorte ruim"}
    # A cor do fundo vaza na borda do cabelo: puxa a cor de dentro para os pixels meio transparentes.
    forte = (al > 0.92).astype(np.float32)
    k = (9, 9)
    peso = cv2.blur(forte, k)
    med = cv2.blur(qd.astype(np.float32) * forte[..., None], k) / np.maximum(peso, 1e-3)[..., None]
    mist = np.clip((1 - al) * 1.25, 0, 1)[..., None] * (peso > 0.02)[..., None]
    rgb = (qd * (1 - mist) + med * mist).clip(0, 255).astype(np.uint8)
    s = Image.fromarray(np.dstack([rgb, (al * 255).astype(np.uint8)]), "RGBA")
    s.save(BUILD / "recorte" / f"{q}.webp", quality=80, method=4)
    # Medidas simples de cor, para o boneco ilustrado combinar com a foto.
    P = lambda x, y: ((np.float32([x, y]) - [x0, y0]) * esc)
    e, d, nz, be, bd = [P(*p) for p in kp]
    vao = max(8.0, float(np.linalg.norm(d - e)))
    def mancha(p, r):
        x, y, r = int(p[0]), int(p[1]), max(2, int(r))
        z = qd[max(0, y - r):y + r, max(0, x - r):x + r].reshape(-1, 3)
        return z if len(z) else np.zeros((1, 3), np.uint8)
    pele = np.concatenate([mancha((e + be) / 2 + [-0.05 * vao, 0], vao * 0.13), mancha((d + bd) / 2 + [0.05 * vao, 0], vao * 0.13)])
    pele = np.median(pele, 0)
    topo = P(centro, cx[1])
    faixa = []
    for dx in np.linspace(-0.7, 0.7, 9):
        for dy in (-0.28, -0.18, -0.08, 0.04):
            x, y = int(topo[0] + dx * vao), int(topo[1] + dy * vao * 2.0)
            if 0 <= x < LARG and 0 <= y < ALT and al[y, x] > 0.8:
                faixa.append(qd[y, x])
    cab = np.median(np.array(faixa), 0) if len(faixa) > 5 else pele
    dif = float(np.abs(cab - pele).sum())
    gris = float(np.abs(a[::7, ::7, 0].astype(int) - a[::7, ::7, 2]).mean())
    hx = lambda c: "%02x%02x%02x" % tuple(int(v) for v in c)
    return q, {"pele": hx(pele), "cabelo": hx(cab), "calvo": int(dif < 60), "pb": int(gris < 5), "nota": round(nota, 2), "alt": int(alt)}


def recortar(quantas):
    from multiprocessing import Pool
    (BUILD / "recorte").mkdir(parents=True, exist_ok=True)
    d = json.loads(FICHA.read_text(encoding="utf-8")) if FICHA.exists() else {}
    fila = [q for q, _ in lista(quantas) if q not in d and (BUILD / "bruto" / f"{q}.jpg").exists()]
    t0 = time.time()
    with Pool(int(sys.argv[3]) if len(sys.argv) > 3 else 3) as p:
        for i, (q, r) in enumerate(p.imap_unordered(_um, fila, chunksize=4)):
            d[q] = r
            if i % 200 == 199:
                FICHA.write_text(json.dumps(d), encoding="utf-8")
                print(f"  recortes: {i + 1}/{len(fila)} ({time.time() - t0:.0f}s)", flush=True)
    FICHA.write_text(json.dumps(d), encoding="utf-8")
    c = {}
    for r in d.values():
        c[r.get("erro", "ok")] = c.get(r.get("erro", "ok"), 0) + 1
    print("== recortes", c, flush=True)



def permissao(lic):
    if lic == "CC0":
        return "https://creativecommons.org/publicdomain/zero/1.0/"
    if lic == "Public domain":
        return "https://creativecommons.org/publicdomain/mark/1.0/"
    r = re.fullmatch(r"CC (BY(?:-SA)?) (1\.0|2\.0|2\.5|3\.0|4\.0)", lic)
    return f"https://creativecommons.org/licenses/{r[1].lower()}/{r[2]}/" if r else ""


def empacotar(quantas):
    """A leitura no jogo é local. O índice delimita os WebP e guarda os créditos de cada corte."""
    creditos = json.loads(CREDITOS.read_text(encoding="utf-8"))
    cortes = json.loads(FICHA.read_text(encoding="utf-8"))
    indice = {}
    pacotes = []
    # Se um pacote já está publicado, não o substitui por uma coleta incompleta.
    dest = RAIZ / "data/mundo/fotos.json"
    anterior = json.loads(dest.read_text(encoding="utf-8")) if dest.exists() else {}
    for q, nome in lista(quantas):
        c = creditos.get(q)
        arq = BUILD / "recorte" / f"{q}.webp"
        if not c or c["arq"] != nome or q not in cortes or "erro" in cortes[q] or not arq.exists():
            continue
        lic = permissao(c["lic"])
        if not lic or not c["autor"] or c["autor"] == "Autoria não informada":
            continue
        dados = arq.read_bytes()
        if not (dados.startswith(b"RIFF") and dados[8:12] == b"WEBP"):
            raise ValueError(f"WebP inválido em {arq}")
        if not pacotes or len(pacotes[-1]) + len(dados) > 320 * 1024:
            pacotes.append(bytearray())
        url = "https://commons.wikimedia.org/wiki/File:" + urllib.parse.quote(nome.replace(" ", "_"))
        indice[q[1:]] = [f"perfis-{len(pacotes):03}", len(pacotes[-1]), len(dados), c["autor"], c["lic"], url, lic]
        pacotes[-1].extend(dados)
    if set(anterior) - set(indice):
        raise ValueError("A coleta ainda não cobre todos os perfis já publicados. O pacote anterior foi preservado.")
    SAIDA.mkdir(exist_ok=True, parents=True)
    for i, pacote in enumerate(pacotes, 1):
        (SAIDA / f"perfis-{i:03}.bin").write_bytes(pacote)
    dest.write_text(json.dumps(indice, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"== {len(indice)} fotos individuais em {len(pacotes)} pacotes com créditos e origem")


if __name__ == "__main__":
    globals()[sys.argv[1]](int(sys.argv[2]) if len(sys.argv) > 2 else 9000)
