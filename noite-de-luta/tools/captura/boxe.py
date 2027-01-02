"""Socos de corpo inteiro para a luta 3D, em data/corpo3d/socos.bin: o pé que entra, o quadril que gira, a mão que sai da
guarda, bate e volta, no tempo em que aconteceram.

    python tools/captura/boxe.py baixa PASTA
    python tools/captura/boxe.py PASTA data/corpo3d/socos.bin [--lista]

Fonte: seis sessões de boxe da base da Carnegie Mellon (mocap.cs.cmu.edu; atletas 13, 14 e 15), convertidas para BVH por
Bruce Hahne e para FBX por Ward Dewaele ("cMonkeys Huge FBX Mocap Library", archive.org/details/Huge_FBX_Mocap_Library), de
uso livre inclusive em produto comercial. O FBX traz 24 quadros por segundo; os trechos que já estavam em captura.bin entram
com o braço de lá, a 60.

O formato é o de `carate.py`: direções de osso num eixo parado, com x para onde ele olha e a origem no meio dos pés no
instante do contato. No lugar do tornozelo vai a bola do pé, que é o que fica na lona. Tudo é guardado com a esquerda na
frente. `hit` é o quadro do contato, `arma` o começo do soco, `livre` até onde a gravação só tem este soco (os dois em
quadros, a partir do contato) e `antes` a mão e a distância, em quadros, do soco anterior.
"""
import gzip, json, os, re, struct, sys, urllib.request
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d

FPS = 60
CAMPOS = 73
ESCALA = 8192.0
ONDE = "https://archive.org/download/Huge_FBX_Mocap_Library/Huge%20FBX%20Mocap%20Library/mocap%20animations/"
ANTES, DEPOIS = 0.60, 0.70  # segundos guardados em volta do contato
PE = 0.127  # com a sola na lona, o osso do pé da malha aponta isto para baixo, em radianos
BOLA = 0.150  # do tornozelo à bola do pé, em pernas
QUADRO = 1924423250.0  # um quadro de 24 por segundo no relógio do FBX
# Na conversão para FBX o antebraço girou em torno do braço, um tanto fixo por sessão (direito, esquerdo), em graus: medido
# contra captura.bin. Nos de quase meia volta o cotovelo dobrava ao contrário.
TORCE = {"13_17": (-10.0, -158.0), "13_18": (168.0, -166.0), "14_01": (-5.0, 13.0), "14_02": (157.0, 13.0), "14_03": (171.0, 12.5), "15_13": (-8.0, 13.0)}
# família: (sessão, segundo em que a mão vai mais depressa, mão que bate)
SOCOS = {
    "jab": [("14_01", 1.333, "r"), ("14_02", 41.225, "r"), ("14_03", 5.683, "r"), ("15_13", 1.250, "r"), ("15_13", 2.800, "r"), ("14_02", 1.350, "r"),
            ("14_02", 43.100, "r"), ("14_02", 13.017, "r"), ("14_02", 31.100, "r"), ("13_17", 21.600, "l"), ("14_01", 8.217, "l")],
    "jab_longo": [("15_13", 30.858, "r"), ("14_02", 41.225, "r"), ("14_03", 41.817, "l")],
    "jab_corpo": [("14_03", 27.150, "l"), ("14_03", 29.267, "l"), ("13_17", 2.975, "l")],
    "direto": [("14_03", 14.642, "r"), ("14_03", 36.392, "r"), ("13_17", 1.917, "r"), ("13_17", 8.833, "r"), ("13_17", 27.975, "r"), ("14_01", 21.675, "r"),
               ("14_03", 17.142, "r"), ("14_03", 23.433, "r"), ("14_02", 16.517, "l"), ("14_03", 9.558, "r"), ("13_17", 37.192, "r"), ("14_02", 23.433, "r")],
    "direto_corpo": [("14_03", 26.975, "r"), ("14_03", 27.308, "r"), ("14_03", 29.100, "r")],
    "gancho": [("15_13", 24.817, "r"), ("15_13", 26.117, "r"), ("15_13", 27.775, "r"), ("15_13", 46.892, "r"), ("14_01", 19.800, "l")],
    "gancho_tras": [("14_03", 33.942, "r"), ("14_03", 39.242, "r"), ("14_03", 20.692, "r"), ("14_01", 6.692, "r"), ("14_02", 8.442, "r"), ("14_01", 35.275, "r")],
    "overhand": [("14_03", 25.267, "r"), ("14_03", 29.733, "r"), ("14_01", 37.350, "r")],
    "uppercut": [("14_01", 13.817, "l"), ("13_17", 29.317, "l"), ("15_13", 8.267, "r"), ("15_13", 6.375, "r"), ("15_13", 39.617, "r"), ("15_13", 58.308, "l")],
    "uppercut_tras": [("13_17", 10.908, "r"), ("14_01", 13.392, "r"), ("14_02", 33.933, "r"), ("15_13", 54.758, "l")],
    "gancho_corpo": [("13_17", 20.392, "l"), ("13_17", 18.275, "l"), ("13_18", 14.558, "l"), ("13_17", 32.642, "l"), ("13_17", 38.525, "l")],
    "gancho_corpo_tras": [("13_17", 19.942, "r"), ("13_17", 20.658, "r"), ("13_17", 18.442, "r"), ("13_18", 14.375, "r"), ("13_18", 14.717, "r")],
}
# Trechos que captura.bin tem a 60 quadros: (sessão, segundo do quadro 26, família, número lá)
FINOS = [("13_17", 21.633, "jab", 0), ("14_01", 8.274, "jab", 1), ("15_13", 2.833, "jab", 2), ("14_03", 27.186, "jab_corpo", 0), ("13_17", 3.033, "jab_corpo", 1),
         ("13_17", 1.978, "direto", 0), ("13_17", 8.901, "direto", 1), ("14_03", 27.021, "direto_corpo", 0), ("14_03", 33.917, "gancho_tras", 0), ("14_01", 37.345, "gancho_tras", 1),
         ("14_03", 29.746, "overhand", 0), ("15_13", 8.337, "uppercut", 0), ("13_17", 29.358, "uppercut", 1), ("14_01", 13.446, "uppercut_tras", 0), ("13_17", 10.950, "uppercut_tras", 1),
         ("13_17", 20.463, "gancho_corpo", 0), ("13_17", 20.725, "gancho_corpo_tras", 0)]


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def roda(v, eixo, a):
    c, s = np.cos(a), np.sin(a)
    return v * c + np.cross(eixo, v) * s + eixo * (eixo * v).sum(-1, keepdims=True) * (1 - c)


def ler_fbx(path):
    """FBX 6.1 em texto: pais, valores parados e canais de translação e rotação de cada osso."""
    L = open(path, encoding="latin1").read().split("\n")
    fim = next(k for k, l in enumerate(L) if l.startswith("Takes:"))
    ossos, pai, canal, atual = {}, {}, {}, None
    for l in (x.strip() for x in L[:fim]):
        if l.startswith('Model: "Model::'):
            m = re.match(r'Model: "Model::([^"]*)", "([^"]*)"', l)
            atual = m.group(1) if m and m.group(2) == "Limb" and m.group(1) not in ossos else None
            if atual:
                ossos[atual] = {}
        elif atual and l.startswith('Property: "Lcl '):
            ossos[atual].setdefault(l.split('"')[1], [float(x) for x in l.split('"A+",')[1].split(",")])
        elif l.startswith('Connect: "OO"'):
            a = re.findall(r'"([^"]*)"', l)
            if a[1].startswith("Model::") and a[2].startswith("Model::"):
                pai[a[1][7:]] = a[2][7:]
    i, pilha = fim, []
    while i < len(L):
        l = L[i].strip()
        if l.startswith('Model: "Model::'):
            atual, pilha = l.split("::")[1].split('"')[0], []
        elif l.startswith("Channel:"):
            pilha.append(l.split('"')[1])
        elif l.startswith("Default:") and atual and len(pilha) == 3:
            canal[(atual, pilha[1], pilha[2])] = float(l.split(":")[1])
        elif l.startswith("KeyCount:") and len(pilha) == 3:
            n, j, v = int(l.split(":")[1]), i + 1, []
            while len(v) < n:
                s = L[j].strip().removeprefix("Key:").strip()
                if s:
                    v.append([float(x) for x in s.split(",")[:2]])
                j += 1
            canal[(atual, pilha[1], pilha[2])] = np.array(v)
            i = j - 1
        elif l == "}" and pilha:
            pilha.pop()
        i += 1
    return ossos, pai, canal


def euler(r):
    """XYZ do FBX: primeiro X, depois Y, depois Z."""
    a = np.radians(r)
    c, s = np.cos(a), np.sin(a)
    o, z = np.ones(len(a)), np.zeros(len(a))
    X = np.stack([o, z, z, z, c[:, 0], -s[:, 0], z, s[:, 0], c[:, 0]], 1).reshape(-1, 3, 3)
    Y = np.stack([c[:, 1], z, s[:, 1], z, o, z, -s[:, 1], z, c[:, 1]], 1).reshape(-1, 3, 3)
    Z = np.stack([c[:, 2], -s[:, 2], z, s[:, 2], c[:, 2], z, z, z, o], 1).reshape(-1, 3, 3)
    return Z @ Y @ X


class Sessao:
    """Uma sessão inteira a 120 quadros por segundo: direções e lugares no mundo da gravação (y para cima, metros)."""
    HZ = 120.0
    abertas = {}

    def __new__(cls, pasta, nome):
        if nome not in cls.abertas:
            o = super().__new__(cls)
            o._abre(pasta, nome)
            cls.abertas[nome] = o
        return cls.abertas[nome]

    def _abre(self, pasta, nome):
        ossos, pai, canal = ler_fbx("%s/%s.fbx" % (pasta, nome))
        n = max(len(v) for v in canal.values() if isinstance(v, np.ndarray))

        def col(b, k):
            out = np.zeros((n, 3))
            for a, eixo in enumerate("XYZ"):
                v = canal.get((b, k, eixo), ossos[b].get({"T": "Lcl Translation", "R": "Lcl Rotation"}[k], [0, 0, 0])[a])
                # Canal com menos chaves que quadros: a chave traz o instante dela.
                out[:, a] = np.interp(np.arange(n), np.round(v[:, 0] / QUADRO), v[:, 1]) if isinstance(v, np.ndarray) else v
            return out
        G, P = {}, {}

        def sobe(b):
            if b in G:
                return
            r, t, p = euler(col(b, "R")), col(b, "T") / 100.0, pai.get(b)
            if p in ossos:
                sobe(p)
                G[b], P[b] = G[p] @ r, P[p] + np.einsum("nij,nj->ni", G[p], t)
            else:
                G[b], P[b] = r, t
        for b in ossos:
            sobe(b)
        # O quadro 0 é a pose em T, olhando para +Z: a orientação de cada osso é a de agora contra a dela.
        quadro = np.arange(n) / 24.0
        t = self.t = np.arange(quadro[1], quadro[-1], 1 / self.HZ)
        le = lambda x: CubicSpline(quadro[1:], x[1:])(t)
        R = lambda b: G[b] @ np.linalg.inv(G[b][0])
        mede = lambda a, b: float(np.median(np.linalg.norm(P[a] - P[b], axis=1)))
        leg = self.leg = mede("lThigh", "lShin") + mede("lShin", "lFoot")
        D, J, self.alto = {}, {}, {}
        for k, b in (("pel", "hip"), ("che", "chest"), ("sku", "head")):
            r = R(b)
            D[k + "F"], D[k + "U"] = unit(le(r[:, :, 2])), unit(le(r[:, :, 1]))
        J["meio"] = le((P["lThigh"] + P["rThigh"]) * 0.5)
        J["neck"] = le(P["neck"])
        for lado, s, torce in (("r", -1.0, TORCE[nome][0]), ("l", 1.0, TORCE[nome][1])):
            up, fo, ha = (unit(le(R(lado + b) @ np.array([s, 0, 0]))) for b in ("Shldr", "ForeArm", "Hand"))
            a = np.radians(torce)
            D[lado + "up"], D[lado + "fo"], D[lado + "ha"] = up, roda(fo, up, a), roda(ha, up, a)
            D[lado + "th"], D[lado + "sh"] = (unit(le(R(lado + b) @ np.array([0, -1.0, 0]))) for b in ("Thigh", "Shin"))
            frente, alto = (unit(le(R(lado + "Foot")[:, :, k])) for k in (2, 1))
            J[lado + "sh"] = le(P[lado + "Shldr"])
            J[lado + "el"] = J[lado + "sh"] + up * mede(lado + "Shldr", lado + "ForeArm")
            J[lado + "wr"] = J[lado + "el"] + D[lado + "fo"] * mede(lado + "ForeArm", lado + "Hand")
            J[lado + "an"] = le(P[lado + "Foot"])
            # A sola chata da malha aponta `PE` para baixo.
            D[lado + "ft"] = unit(frente * np.cos(PE) - alto * np.sin(PE))
            J[lado + "to"] = J[lado + "an"] + frente * BOLA * leg
            self.alto[lado] = alto
        self.D, self.J, self.nome = D, J, nome
        self._lona()
        peito = np.stack([np.cross(D["cheU"], D["cheF"]), D["cheU"], D["cheF"]], -1)  # x é a esquerda dele
        self.ombro = {}
        for lado in "rl":
            de = np.einsum("nji,nj->ni", peito, J[lado + "sh"] - J["neck"])
            self.ombro[lado] = (de - np.median(de, 0)) / leg

    def _lona(self):
        """Tira da bola do pé a altura do tornozelo, pela inclinação do pé em cada quadro, e põe a lona em zero."""
        for lado in "rl":
            to = self.J[lado + "to"]
            parado = gaussian_filter1d(np.linalg.norm(np.gradient(to, axis=0), axis=1) * self.HZ, 3) < 0.25
            self.J[lado + "to"] = to - self.alto[lado] * float(np.median(to[parado, 1]))
            print(self.nome, lado, "tornozelo a %.3f m da lona, sola inclinada %.1f graus parado" % (np.median(to[parado, 1]), np.degrees(np.median(np.arccos(np.clip(self.alto[lado][parado, 1], -1, 1))))))

    def q(self, t):
        return int(np.clip(round((t - self.t[0]) * self.HZ), 0, len(self.t) - 1))

    def frente(self, t):
        i = self.q(t)
        return 1.0 if (self.J["lto"][i] - self.J["rto"][i]) @ unit(self.D["cheF"][i] * [1, 0, 1]) + (self.J["lto"][i] - self.J["rto"][i]) @ unit(self.D["skuF"][i] * [1, 0, 1]) > 0 else -1.0

    def forca(self, lado):
        """Velocidade da mão contra o pescoço, em metros por segundo."""
        v = np.linalg.norm(np.gradient(self.J[lado + "wr"] - self.J["neck"], axis=0), axis=1) * self.HZ
        return gaussian_filter1d(v, 1.5)

    def olho(self, c):
        """Para onde ele olha perto do contato: é onde está o adversário que ele imagina."""
        return unit(unit(self.D["skuF"][c - int(0.30 * self.HZ):c + int(0.03 * self.HZ)] * [1, 0, 1]).mean(0))

    def contato(self, t, lado, familia):
        """Quando a mão encosta, ainda depressa. O soco reto, quase no fim do avanço; o gancho e o overhand, ao chegar na linha
        do olhar; o uppercut, na subida."""
        w, i = self.J[lado + "wr"], self.q(t)
        if familia.startswith("uppercut"):
            y = w[i - 12:i + 34, 1]
            topo = int(np.argmax(y))
            baixo = y[:topo + 1].min()
            return i - 12 + int(np.argmax(y > baixo + 0.74 * (y[topo] - baixo)))
        v = unit(np.gradient(w, axis=0)[i])
        a = (w[i - 6:i + 28] - w[i - 6]) @ v
        d = unit(w[i - 6 + int(np.argmax(a))] - w[i - 6])
        a = (w[i - 6:i + 28] - w[i - 6]) @ d
        c = i - 6 + int(np.argmax(a >= (0.88 if "corpo" in familia else 0.92) * a.max()))
        if familia in ("gancho", "gancho_tras", "overhand"):
            F = self.olho(c)
            r = w - self.J["neck"]
            lado_ = r @ np.cross(F, [0, 1.0, 0]) * (1.0 if lado == "r" else -1.0)
            abre = np.degrees(np.arctan2(lado_, r @ F))
            k = i - 10
            while k < c + 6 and abre[k] > 6.0:
                k += 1
            c = k
        return c

    def soco(self, t, lado, familia):
        """CAMPOS números por quadro de 60 por segundo, e o que se sabe do soco."""
        J, D, leg = self.J, self.D, self.leg
        c = self.contato(t, lado, familia)
        tc = self.t[c]
        q = (tc + np.arange(-round(ANTES * FPS), round(DEPOIS * FPS) + 1) / FPS - self.t[0]) * self.HZ
        q = np.clip(q, 0, len(self.t) - 1.001)
        i, f = q.astype(int), (q % 1)[:, None]
        le = lambda x: x[i] * (1 - f) + x[i + 1] * f
        F = self.olho(c)
        M = np.stack([F, [0, 1.0, 0], np.cross(F, [0, 1.0, 0])])
        origem = (J["rto"][c] + J["lto"][c]) * [0.5, 0, 0.5]
        lugar = lambda k: (le(J[k]) - origem) @ M.T / leg
        rumo = lambda k: unit(le(D[k])) @ M.T
        meio = lugar("meio")
        cols = [meio]
        for k in ("pel", "che", "sku"):
            cols += [rumo(k + "F"), rumo(k + "U")]
        cols.append(unit(lugar("neck") - meio))
        for s in "rl":
            de = le(self.ombro[s])
            cols += [np.stack([de[:, 2], de[:, 1], -de[:, 0]], 1), rumo(s + "up"), rumo(s + "fo"), rumo(s + "ha")]
        for s in "rl":
            cols += [rumo(s + "th"), rumo(s + "sh"), rumo(s + "ft"), lugar(s + "to")]
        x = np.concatenate(cols + [np.zeros((len(q), 1))], 1)
        ficha = {"hit": round(ANTES * FPS), "quem": self.nome.split("_")[0], "de": "%s@%.2f" % (self.nome, tc)}
        ficha.update(self._marcas(c, lado))
        return x, ficha, tc

    def _marcas(self, c, lado):
        """Onde o soco começa, até onde a gravação só tem ele, e o soco anterior."""
        outro = "l" if lado == "r" else "r"
        hz = self.HZ
        gira = gaussian_filter1d(np.degrees(np.linalg.norm(np.gradient(self.D["cheF"], axis=0), axis=1)) * hz, 3)
        anda = gaussian_filter1d(np.linalg.norm(np.gradient(self.J["meio"], axis=0), axis=1) * hz, 3)
        mao = gaussian_filter1d(self.forca(lado), 2)
        agita = np.maximum(mao / 1.1, np.maximum(gira / 150.0, anda / 0.75))
        k, calmo = c - int(0.10 * hz), 0
        while k > c - int(0.55 * hz) and calmo < int(0.05 * hz):
            calmo = calmo + 1 if agita[k] < 1.0 else 0
            k -= 1
        arma = k + calmo - c

        def picos(s):
            v = self.forca(s)
            frente = ((self.J[s + "wr"] - self.J["neck"]) * unit(self.D["skuF"] * [1, 0, 1])).sum(1)
            abre = np.gradient(frente) * hz
            return [p for p in range(12, len(v) - 12) if v[p] > 2.7 and v[p] >= v[max(0, p - 22):p + 23].max() and abre[max(0, p - 8):p + 1].max() > 0.9]
        todos = sorted([(p, lado) for p in picos(lado)] + [(p, outro) for p in picos(outro)])
        antes = [(p, s) for p, s in todos if p < c - (int(0.30 * hz) if s == lado else int(0.10 * hz))]
        depois = [(p, s) for p, s in todos if p > c + (int(0.30 * hz) if s == lado else int(0.06 * hz))]
        ficha = {"arma": int(round(arma / hz * FPS)), "livre": int(round(min(DEPOIS, max(0.0, (depois[0][0] - c) / hz - 0.13) if depois else 9.0) * FPS))}
        if antes and (c - antes[-1][0]) / hz < 0.62:
            ficha["antes"] = [1 if antes[-1][1] == lado else 0, int(round((c - antes[-1][0]) / hz * FPS))]
            # O soco de agora não começa antes de o anterior bater.
            ficha["arma"] = max(ficha["arma"], -ficha["antes"][1] + 4)
        ficha["arma"] = min(ficha["arma"], -9)
        return ficha


def espelhar(x):
    y = x.copy()
    y[:, 24:36], y[:, 36:48] = x[:, 36:48], x[:, 24:36]
    y[:, 48:60], y[:, 60:72] = x[:, 60:72], x[:, 48:60]
    y[:, 2:72:3] *= -1
    return y


def passos(x):
    """Os trechos em que cada pé sai do lugar, direito e esquerdo: [quadro em que sai, quadro em que pisa]."""
    out = []
    for c in (57, 69):
        p = gaussian_filter1d(x[:, c:c + 3], 1.0, axis=0)
        v = np.linalg.norm(np.gradient(p[:, [0, 2]], axis=0), axis=1) * FPS
        anda = v > 0.42
        trechos, k = [], 0
        while k < len(x):
            if anda[k]:
                m = k
                while m + 1 < len(x) and anda[m + 1:m + 4].any():
                    m += 1
                if np.linalg.norm(p[m, [0, 2]] - p[k, [0, 2]]) > 0.045:
                    trechos.append([k, m])
                k = m + 1
            k += 1
        out.append(trechos)
    return out


def mao(x, i):
    """O punho contra o pescoço, em pernas, com o braço de quem foi gravado."""
    return x[:, i:i + 3] + x[:, i + 3:i + 6] * 0.345 + x[:, i + 6:i + 9] * 0.292


def fino(x, tc, nome, lado, captura):
    """Põe o braço de 60 quadros por segundo de captura.bin onde ele existe para este soco."""
    for arq, t26, familia, n in FINOS:
        if arq != nome or abs(t26 - tc) > 0.12:
            continue
        cab, A = captura
        c = cab["clipes"][familia][n]
        y = A[c["at"]:c["at"] + c["n"]].copy()
        # Em captura.bin quem bate é sempre a mão da família; aqui ainda está do lado em que foi gravado.
        tras = familia.startswith(("direto", "overhand")) or familia.endswith("_tras")
        if ("r" if tras else "l") != lado:
            y = espelhar(y)
        de = int(round((t26 - tc) * FPS)) + round(ANTES * FPS) - 26
        vao = np.arange(len(y)) + de
        ok = (vao >= 0) & (vao < len(x))
        y, vao = y[ok], vao[ok]
        # Os dois eixos diferem por uma guinada.
        a = np.arctan2(y[:, 5], y[:, 3]) - np.arctan2(x[vao, 5], x[vao, 3])
        a = float(np.median(np.arctan2(np.sin(a), np.cos(a))))
        co, si = np.cos(a), np.sin(a)
        w = np.clip(np.minimum(np.arange(len(y)), np.arange(len(y))[::-1]) / 6.0, 0, 1)[:, None]
        erro = []
        for k in (27, 30, 33, 39, 42, 45):
            v = y[:, k:k + 3]
            v = np.stack([v[:, 0] * co + v[:, 2] * si, v[:, 1], -v[:, 0] * si + v[:, 2] * co], 1)
            erro.append(int(np.degrees(np.median(np.arccos(np.clip((v * x[vao, k:k + 3]).sum(1), -1, 1))))))
            x[vao, k:k + 3] = unit(x[vao, k:k + 3] * (1 - w) + v * w)
        return "%s%d %s" % (familia, n, erro)
    return ""


def main():
    if sys.argv[1] == "baixa":
        os.makedirs(sys.argv[2], exist_ok=True)
        for nome in TORCE:
            urllib.request.urlretrieve("%s%s/%s.fbx" % (ONDE, nome.split("_")[0], nome), "%s/%s.fbx" % (sys.argv[2], nome))
        return
    pasta, destino = sys.argv[1:3]
    b = gzip.decompress(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../data/corpo3d/captura.bin"), "rb").read())
    n = struct.unpack("<I", b[4:8])[0]
    o = 8 + n
    captura = json.loads(b[8:o]), np.frombuffer(b, "<i2", offset=o + (-o) % 4).reshape(-1, 73) / ESCALA
    clipes, blocos, n = {}, [], 0
    for familia, lista in SOCOS.items():
        for nome, t, lado in lista:
            s = Sessao(pasta, nome)
            x, ficha, tc = s.soco(t, lado, familia)
            tem = fino(x, tc, nome, lado, captura)
            tras = familia.startswith(("direto", "overhand")) or familia.endswith("_tras")
            # Guardado com a esquerda na frente: o jab é dela e o direto é da direita.
            if lado != ("r" if tras else "l"):
                x = espelhar(x)
            if x[ficha["hit"], 69] < x[ficha["hit"], 57] - 0.05:
                print("AVISO", familia, ficha["de"], "pé direito na frente: %.2f %.2f" % (x[ficha["hit"], 57], x[ficha["hit"], 69]))
            ficha["passos"] = passos(x)
            blocos.append(np.clip(np.round(x * ESCALA), -32768, 32767).astype("<i2").tobytes())
            clipes.setdefault(familia, []).append({"at": n, "n": len(x), **ficha})
            n += len(x)
            if "--lista" in sys.argv:
                h = ficha["hit"]
                i = 24 if tras else 36
                dobra = np.degrees(np.arccos(np.clip(x[h, i + 3:i + 6] @ x[h, i + 6:i + 9], -1, 1)))
                v = np.linalg.norm(np.gradient(mao(x, i), axis=0), axis=1)[h] * FPS * s.leg
                m = mao(x, i)[h]
                print("%-18s %-12s arma %4d livre %3d antes %-8s dobra %3.0f punho %4.0f graus %.2f pernas %.1f m/s base %3.0f graus %.2f passos %s %s" % (familia, ficha["de"], ficha["arma"], ficha["livre"],
                    ficha.get("antes", ""), dobra, np.degrees(np.arctan2(-m[2], m[0])), np.hypot(m[0], m[2]), v, np.degrees(np.arctan2(x[h, 59] - x[h, 71], x[h, 69] - x[h, 57])),
                    np.hypot(x[h, 69] - x[h, 57], x[h, 59] - x[h, 71]), [[[a - h, b - h] for a, b in p] for p in ficha["passos"]], tem))
    cab = json.dumps({"campos": CAMPOS, "escala": ESCALA, "clipes": clipes}, separators=(",", ":")).encode()
    corpo = b"NLM1" + struct.pack("<I", len(cab)) + cab
    corpo += b"\0" * ((4 - len(corpo) % 4) % 4) + b"".join(blocos)
    pronto = gzip.compress(corpo, 9, mtime=0)
    with open(destino, "wb") as f:
        f.write(pronto)
    print({k: len(v) for k, v in clipes.items()}, "%d quadros, %d KB" % (n, len(pronto) // 1024))


if __name__ == "__main__":
    main()
