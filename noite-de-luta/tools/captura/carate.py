"""Golpes de corpo inteiro para a luta 3D, em data/corpo3d/golpes.bin: chutes com força, o pé de apoio girando e a volta, e
as defesas de quem recebeu.

    python tools/captura/carate.py baixa PASTA
    python tools/captura/carate.py PASTA data/corpo3d/golpes.bin

Fonte: "Multimodal dataset of 37 Kyokushin karate athletes", de A. Szczęsna, M. Błaszczyszyn e M. Pawlyta
(doi.org/10.6084/m9.figshare.12315629, domínio público, CC0; artigo em Scientific Data 2021, 8:12). São 39 marcadores a
200 e 250 quadros por segundo, com chute no ar, no escudo e em outro atleta, também marcado. `baixa` busca por pedaços só
os ensaios de `USA` dentro do zip de 9,9 GB e guarda os centros das juntas (precisa de `pip install c3d`).

O formato é o de `assar.py`, mas num eixo parado: a bacia e os tornozelos têm lugar, e não só distância até o meio dos pés.
A direita sempre chuta. `hit` é o quadro em que a canela ou a sola encosta. As defesas saem do atleta que recebeu o golpe, no
eixo dele, com o mesmo `hit`.
"""
import gzip, io, json, os, struct, sys, time, urllib.request, zipfile
import numpy as np
from scipy.ndimage import gaussian_filter1d

FPS = 60
CAMPOS = 73
ESCALA = 8192.0
ZIP = "https://ndownloader.figshare.com/files/24601187"
JUNTAS = {"Hips": "PELO", "LeftUpLeg": "LFEP", "RightUpLeg": "RFEP", "LeftLeg": "LFEO", "RightLeg": "RFEO", "LeftFoot": "LTIO", "RightFoot": "RTIO",
    "LeftToeBase": "LTOE", "RightToeBase": "RTOE", "LeftArm": "LCLO", "RightArm": "RCLO", "LeftForeArm": "LHUO", "RightForeArm": "RHUO",
    "LeftHand": "LRAO", "RightHand": "RRAO", "LeftTip": "LHNO", "RightTip": "RHNO", "C7": "C7", "Clav": "CLAV", "Head": "HEDO"}
EIXOS = {"Hips": ("PELO", "PELA", "PELP", 1.0), "Chest": ("TRXO", "TRXA", "TRXP", -1.0), "Skull": ("HEDO", "HEDA", "HEDP", 1.0)}
PONTOS = sorted(set(JUNTAS.values()) | {p for e in EIXOS.values() for p in e[:3]})
ANTES, VOLTA = 0.55, 0.85  # segundos antes e depois do contato
PE = 0.127  # com a sola na lona, o osso do pé da malha aponta isto para baixo, em radianos


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Pedacos(io.RawIOBase):
    """Um arquivo na rede lido por faixas: o zip inteiro não desce."""

    def __init__(self, url):
        self.url, self.em, self.onde, self.quando = url, 0, None, 0.0
        self._endereco()

    def _endereco(self):
        r = urllib.request.urlopen(urllib.request.Request(self.url, headers={"Range": "bytes=0-0"}))
        self.n, self.onde, self.quando = int(r.headers["Content-Range"].split("/")[1]), r.geturl(), time.time()

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.em

    def seek(self, o, de=0):
        self.em = o if de == 0 else self.em + o if de == 1 else self.n + o
        return self.em

    def readinto(self, b):
        n = min(len(b), self.n - self.em)
        if n <= 0:
            return 0
        d = b""
        for vez in range(8):
            try:
                if time.time() - self.quando > 8:
                    self._endereco()
                faixa = {"Range": "bytes=%d-%d" % (self.em, self.em + n - 1)}
                d = urllib.request.urlopen(urllib.request.Request(self.onde, headers=faixa), timeout=60).read()
                break
            except OSError:
                self.quando = 0.0
                time.sleep(1 + 2 * vez)
        if not d:
            raise OSError("a rede não devolveu o pedaço %d" % self.em)
        b[:len(d)] = d
        self.em += len(d)
        return len(d)


def baixa(pasta, nomes):
    import c3d
    os.makedirs(pasta, exist_ok=True)
    z = zipfile.ZipFile(io.BufferedReader(Pedacos(ZIP), 1 << 20))
    for item in z.namelist():
        nome = item.split("/")[-1][:-4]
        if nome not in nomes or os.path.exists("%s/%s.npz" % (pasta, nome)):
            continue
        r = c3d.Reader(io.BytesIO(z.read(item)))
        rot = [l.strip() for l in r.point_labels]
        P = np.stack([p[:, :4] for _, p, _ in r.read_frames()]).astype(np.float32)
        if "PELO" in rot:  # quem foi gravado sozinho não traz o nome nos pontos
            rot = [nome.split("-")[3] + ":" + l for l in rot]
        quem = [s for s in dict.fromkeys(l.split(":")[0] for l in rot if ":" in l) if s + ":PELO" in rot]
        d = {"fps": r.point_rate, "suj": np.array(quem), "pts": np.array(PONTOS)}
        for s in quem:
            x = np.full((len(P), len(PONTOS), 3), np.nan, np.float32)
            for k, p in enumerate(PONTOS):
                if s + ":" + p in rot:
                    v = P[:, rot.index(s + ":" + p)]
                    x[:, k] = np.where(v[:, 3:] < 0, np.nan, v[:, :3])
            d[s] = x
        np.savez_compressed("%s/%s.npz" % (pasta, nome), **d)
        print(nome, quem, len(P))


class Atleta:
    """Um dos atletas de um ensaio: juntas em metros, com y para cima, e a frente e o alto da bacia, do peito e da cabeça."""

    def __init__(self, d, quem):
        pts, x, self.fps = list(d["pts"]), d[quem].astype(float) / 1000, float(d["fps"])
        x = np.stack([x[..., 0], x[..., 2], -x[..., 1]], -1)
        for k in range(x.shape[1]):
            for c in range(3):
                v = x[:, k, c]
                ruim = np.isnan(v)
                if ruim.any() and not ruim.all():
                    x[ruim, k, c] = np.interp(np.flatnonzero(ruim), np.flatnonzero(~ruim), v[~ruim])
        x = gaussian_filter1d(x, 0.008 * self.fps, axis=0)
        g = lambda p: x[:, pts.index(p)]
        self.P = {k: g(v) for k, v in JUNTAS.items()}
        self.leg = float(np.median(sum(np.linalg.norm(self.P["Left" + a] - self.P["Left" + b], axis=1) for a, b in (("UpLeg", "Leg"), ("Leg", "Foot")))))
        self.R = {}
        for k, (o, a, p, sinal) in EIXOS.items():
            z, y = unit(g(a) - g(o)), unit(g(p) - g(o)) * sinal
            z = unit(z - y * (z * y).sum(1, keepdims=True))
            self.R[k] = np.stack([np.cross(y, z), y, z], -1)
        self.P["Neck"] = (self.P["C7"] + self.P["Clav"]) * 0.5
        # Parado em guarda a bacia e o peito seguem a linha do tronco, e o rosto olha reto: é dali que sai o zero de cada eixo.
        quieto = self._quieto()
        linha = unit(self.P["Neck"] - self.P["Hips"])[quieto]
        for k, curva in (("Hips", -2.0), ("Chest", 8.0), ("Skull", 0.0)):
            alto = linha if k != "Skull" else np.tile([0, 1.0, 0], (len(linha), 1))
            r = self.R[k][quieto]
            local = np.einsum("nji,nj->ni", r, alto).mean(0)
            inclina = np.arctan2(local[2], local[1]) - np.radians(curva)
            c, s = np.cos(inclina), np.sin(inclina)
            self.R[k] = self.R[k] @ np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
        self.P["Hips"] = self.P["Hips"] + self.R["Hips"][:, :, 1] * 0.10 * self.leg
        escapula = {}
        for lado in ("Right", "Left"):
            de = np.einsum("nji,nj->ni", self.R["Chest"], self.P[lado + "Arm"] - self.P["Neck"])
            escapula[lado] = de - de[quieto].mean(0)
        self.ombro = escapula

    def _quieto(self):
        v = sum(np.linalg.norm(np.gradient(self.P[k], axis=0), axis=1) for k in ("Hips", "LeftHand", "RightHand", "LeftFoot", "RightFoot")) * self.fps
        v = gaussian_filter1d(v, 0.1 * self.fps)
        return np.flatnonzero(v <= np.quantile(v, 0.12))

    def lona(self):
        """Altura da lona: a ponta do pé apoiado, menos a grossura dela."""
        return min(np.percentile(self.P["LeftToeBase"][:, 1], 5), np.percentile(self.P["RightToeBase"][:, 1], 5))

    def vel(self, junta):
        return np.linalg.norm(np.gradient(self.P[junta], axis=0), axis=1) * self.fps

    def pe_chato(self, lado):
        """Quanto falta ao osso do pé, em radianos, para ficar como o da malha quando a sola está na lona."""
        d = unit(self.P[lado + "ToeBase"] - self.P[lado + "Foot"])
        y = self.P[lado + "ToeBase"][:, 1]
        baixo = d[y < np.percentile(y, 30)]
        return -PE - float(np.percentile(np.arcsin(baixo[:, 1]), 88))

    def cena(self, t, antes, depois, frente, origem):
        """`t` em segundos. CAMPOS números por quadro de 60 por segundo, num eixo parado: x é `frente`, a origem fica na lona em
        `origem`. Bacia (o meio dos dois quadris) e tornozelos em pernas; o resto são direções."""
        q = np.clip((t + np.arange(-round(antes * FPS), round(depois * FPS) + 1) / FPS) * self.fps, 0, len(self.P["Hips"]) - 1.001)
        i, f = q.astype(int), (q % 1)[:, None]
        le = lambda x: x[i] * (1 - f) + x[i + 1] * f
        F = unit(frente * np.array([1.0, 0, 1.0]))
        M = np.stack([F, [0, 1.0, 0], np.cross(F, [0, 1.0, 0])])
        J = {k: (le(v) - origem) @ M.T for k, v in self.P.items()}
        eixo = lambda k, c: unit(le(self.R[k][:, :, c])) @ M.T
        meio = (J["LeftUpLeg"] + J["RightUpLeg"]) * 0.5
        cols = [meio / self.leg]
        for k in ("Hips", "Chest", "Skull"):
            cols += [eixo(k, 2), eixo(k, 1)]
        cols.append(unit(J["Neck"] - meio))
        for lado in ("Right", "Left"):
            sh, el, wr = J[lado + "Arm"], J[lado + "ForeArm"], J[lado + "Hand"]
            de = le(self.ombro[lado])
            cols += [np.stack([de[:, 2], de[:, 1], -de[:, 0]], 1) / self.leg, unit(el - sh), unit(wr - el), unit(J[lado + "Tip"] - wr)]
        for lado in ("Right", "Left"):
            hi, kn, an, to = (J[lado + k] for k in ("UpLeg", "Leg", "Foot", "ToeBase"))
            pe = unit(to - an)
            # O marcador fica em cima dos dedos: o osso do pé gira em torno do próprio eixo até a sola chata ser a da malha.
            lat = unit(np.cross(pe, np.array([0, 1.0, 0])) + 1e-6)
            g = self.pe_chato(lado)
            pe = pe * np.cos(g) + np.cross(lat, pe) * np.sin(g)
            cols += [unit(kn - hi), unit(an - kn), unit(pe), an / self.leg]
        return np.concatenate(cols + [np.zeros((len(q), 1))], 1)


def espelhar(x):
    y = x.copy()
    y[:, 24:36], y[:, 36:48] = x[:, 36:48], x[:, 24:36]
    y[:, 48:60], y[:, 60:72] = x[:, 60:72], x[:, 48:60]
    y[:, 2:72:3] *= -1
    return y


def abre(pasta, nome):
    d = np.load("%s/%s.npz" % (pasta, nome))
    return {str(s): Atleta(d, str(s)) for s in d["suj"]}


# família: (ensaio, contato em segundos, perna que chuta). Os de escudo (E02) são com força inteira; os de E01, no ar.
CHUTES = {
    "baixo": [("2017-01-31-B0367-S03-E02-T01", 5.330, "R"), ("2017-01-31-B0367-S03-E02-T02", 6.075, "R"),
              ("2017-02-20-B0372-S03-E02-T01", 2.912, "R"), ("2017-02-20-B0372-S03-E02-T01", 4.132, "R"),
              ("2017-02-20-B0382-S03-E02-T01", 3.388, "R"), ("2017-02-20-B0382-S03-E02-T01", 4.692, "R"),
              ("2017-01-31-B0370-S03-E02-T02", 4.795, "L"), ("2017-01-31-B0370-S03-E02-T01", 4.710, "L"),
              ("2017-01-31-B0368-S03-E02-T01", 8.420, "R"), ("2017-01-31-B0368-S03-E02-T02", 4.895, "R"),
              ("2017-01-31-B0369-S03-E02-T01", 4.115, "L"), ("2017-01-31-B0369-S03-E02-T02", 2.585, "L"),
              ("2017-03-07-B0392-S03-E02-T02", 2.464, "R"), ("2017-03-07-B0392-S03-E02-T01", 5.908, "R"),
              ("2017-03-28-B0398-S03-E02-T01", 5.528, "R")],
    "alto": [("2017-01-31-B0367-S04-E02-T02", 5.585, "R"), ("2017-01-31-B0367-S04-E02-T01", 6.145, "R"),
             ("2017-01-31-B0368-S04-E02-T02", 5.335, "R"), ("2017-01-31-B0368-S04-E02-T02", 3.545, "R"),
             ("2017-02-20-B0382-S04-E02-T02", 3.512, "L"), ("2017-02-20-B0382-S04-E02-T02", 5.340, "L"),
             ("2017-02-20-B0371-S04-E02-T01", 5.060, "R"), ("2017-01-31-B0369-S04-E02-T01", 2.715, "L"),
             ("2017-03-07-B0391-S04-E02-T02", 6.676, "R"), ("2017-03-07-B0392-S04-E02-T02", 6.220, "R"),
             ("2017-03-07-B0392-S04-E02-T01", 6.556, "R"), ("2017-03-28-B0398-S04-E02-T02", 4.240, "L")],
    "frontal": [("2017-01-31-B0370-S02-E02-T02", 3.980, "L"), ("2017-01-31-B0370-S02-E02-T01", 4.055, "L"),
                ("2017-01-31-B0367-S02-E02-T01", 1.045, "R"), ("2017-01-31-B0367-S02-E02-T02", 5.515, "R"),
                ("2017-01-31-B0369-S02-E02-T01", 5.695, "L"), ("2017-01-31-B0368-S02-E02-T01", 3.440, "R"),
                ("2017-02-20-B0371-S02-E02-T01", 2.572, "R"), ("2017-03-07-B0391-S02-E02-T02", 9.628, "R")],
    "giratorio": [("2017-01-31-B0367-S05-E02-T01", 4.735, "R"), ("2017-02-20-B0372-S05-E02-T02", 3.868, "R"),
                  ("2017-01-31-B0368-S05-E02-T01", 4.985, "R"), ("2017-02-20-B0382-S05-E02-T02", 4.616, "R"),
                  ("2017-03-07-B0392-S05-E02-T01", 9.516, "R")],
    # No ar: a perna que não acha nada e passa.
    "baixo_ar": [("2017-01-31-B0367-S03-E01-T02", 1.76, "R"), ("2017-01-31-B0367-S03-E01-T01", 3.87, "R"),
                 ("2017-01-31-B0368-S03-E01-T02", 3.71, "R"), ("2017-01-31-B0368-S03-E01-T02", 5.37, "R"),
                 ("2017-02-20-B0372-S03-E01-T01", 5.02, "R"),
                 ("2017-02-20-B0382-S03-E01-T02", 3.94, "R"), ("2017-02-20-B0382-S03-E01-T01", 3.55, "R"),
                 ("2017-03-07-B0392-S03-E01-T01", 2.23, "R"), ("2017-03-28-B0398-S03-E01-T01", 5.24, "L")],
    "alto_ar": [("2017-01-31-B0367-S04-E01-T02", 5.22, "R"), ("2017-01-31-B0368-S04-E01-T01", 5.68, "R"),
                ("2017-02-20-B0371-S04-E01-T01", 5.46, "R"), ("2017-02-20-B0372-S04-E01-T02", 2.19, "R"),
                ("2017-02-20-B0382-S04-E01-T01", 9.88, "L"), ("2017-03-07-B0392-S04-E01-T01", 4.26, "R"),
                ("2017-03-28-B0398-S04-E01-T01", 1.98, "L")],
    "frontal_ar": [("2017-01-31-B0367-S02-E01-T01", 3.96, "R"), ("2017-01-31-B0368-S02-E01-T02", 3.29, "R"),
                   ("2017-02-20-B0371-S02-E01-T01", 3.48, "R"), ("2017-02-20-B0372-S02-E01-T01", 3.55, "R"),
                   ("2017-03-07-B0392-S02-E01-T02", 4.65, "R"), ("2017-03-28-B0398-S02-E01-T02", 3.59, "R")],
    "giratorio_ar": [("2017-01-31-B0367-S05-E01-T01", 5.16, "R"), ("2017-02-20-B0382-S05-E01-T01", 7.49, "R"),
                     ("2017-03-07-B0392-S05-E01-T02", 2.44, "R"), ("2017-01-31-B0368-S05-E01-T02", 4.25, "R")],
}


def chute(pasta, nome, t, perna):
    """Um chute com a origem na bola do pé de apoio, já com a direita chutando."""
    antes = ANTES if "-S05-" not in nome else 0.85  # virar de costas começa bem antes
    a = abre(pasta, nome)[nome.split("-")[3]]
    i = int(round(t * a.fps))
    lado, outro = ("Right", "Left") if perna == "R" else ("Left", "Right")
    frente = (a.P[lado + "Foot"] - a.P["Hips"])[i]
    apoio = a.P[outro + "ToeBase"][i] * np.array([1.0, 0, 1.0])
    x = a.cena(t, antes, VOLTA, frente, apoio + [0, a.lona(), 0])
    x = x if perna == "R" else espelhar(x)
    # Quando a ponta do pé que chuta larga a lona e quando ela volta.
    y = a.P[lado + "ToeBase"][:, 1]
    y = y - np.percentile(y, 8)
    k = m = i
    while k > 0 and y[k] > 0.05:
        k -= 1
    while m < len(y) - 1 and y[m] > 0.05:
        m += 1
    return x, {"hit": round(antes * FPS), "sai": round((k - i) / a.fps * FPS), "volta": round((m - i) / a.fps * FPS), "quem": nome.split("-")[3]}


# família: (ensaio, contato, perna de quem chuta). Aqui entra só quem recebeu: a canela que sobe para checar, o antebraço que
# tampa o chute alto e a mão que desvia o chute de frente com o corpo saindo.
DEFESAS = {
    "checa": [("2017-03-07-B0391-S03-E03-T04", 4.33, "R"), ("2017-02-20-B0371-S03-E03-T02", 3.37, "R"), ("2017-03-28-B0398-S03-E03-T02", 4.88, "R"),
              ("2017-03-28-B0399-S03-E03-T01", 6.03, "R"), ("2017-04-04-B0404-S03-E03-T01", 4.58, "R"), ("2017-04-04-B0405-S03-E03-T01", 8.62, "R")],
    "tampa": [("2017-03-07-B0391-S04-E03-T03", 3.85, "R"), ("2017-03-07-B0391-S04-E03-T04", 8.10, "R"), ("2017-02-20-B0372-S04-E03-T01", 1.68, "R"),
              ("2017-02-20-B0371-S04-E03-T01", 3.42, "R"), ("2017-03-28-B0398-S04-E03-T02", 4.45, "L"), ("2017-04-04-B0404-S04-E03-T02", 4.11, "L")],
    "apara": [("2017-03-07-B0391-S02-E03-T04", 1.99, "R"), ("2017-03-28-B0398-S02-E03-T01", 3.63, "R"), ("2017-03-28-B0398-S02-E03-T02", 3.48, "R"),
              ("2017-04-04-B0404-S02-E03-T02", 3.35, "R"), ("2017-02-20-B0372-S02-E03-T02", 2.93, "R"), ("2017-02-20-B0371-S02-E03-T01", 3.76, "R")],
}


def defesa(pasta, nome, t, perna):
    """Quem recebeu, com a origem no meio dos pés antes do golpe e como se a direita do outro tivesse chutado."""
    todos = abre(pasta, nome)
    bate = todos.pop(nome.split("-")[3])
    quem, b = next(iter(todos.items()))
    i = int(round(t * b.fps))
    de = max(0, i - round(0.5 * b.fps))
    frente = (bate.P["Hips"] - b.P["Hips"])[i]
    meio = (b.P["LeftToeBase"] + b.P["RightToeBase"])[de] * np.array([0.5, 0, 0.5])
    x = b.cena(t, ANTES, VOLTA, frente, meio + [0, b.lona(), 0])
    return (x if perna == "R" else espelhar(x)), {"hit": round(ANTES * FPS), "quem": quem}


def main():
    if sys.argv[1] == "baixa":
        baixa(sys.argv[2], {e[0] for grupo in (CHUTES, DEFESAS) for lista in grupo.values() for e in lista})
        return
    pasta, destino = sys.argv[1:3]
    clipes, blocos, n = {}, [], 0
    for grupo, faz in ((CHUTES, chute), (DEFESAS, defesa)):
        for nome, lista in grupo.items():
            for e in lista:
                x, ficha = faz(pasta, *e)
                blocos.append(np.clip(np.round(x * ESCALA), -32768, 32767).astype("<i2").tobytes())
                clipes.setdefault(nome, []).append({"at": n, "n": len(x), **ficha})
                n += len(x)
    cab = json.dumps({"campos": CAMPOS, "escala": ESCALA, "clipes": clipes}, separators=(",", ":")).encode()
    corpo = b"NLM1" + struct.pack("<I", len(cab)) + cab
    corpo += b"\0" * ((4 - len(corpo) % 4) % 4) + b"".join(blocos)
    pronto = gzip.compress(corpo, 9, mtime=0)
    with open(destino, "wb") as f:
        f.write(pronto)
    print({k: len(v) for k, v in clipes.items()}, "%d quadros, %d KB" % (n, len(pronto) // 1024))


if __name__ == "__main__":
    main()
