"""Prova de prensa: mostra uma peça como o jogo vai mostrar, sem abrir o jogo."""
import numpy as np
import cv2
import forja
import luz

METAIS = {
    "ouro": (1.00, 0.64, 0.225), "ouro_claro": (1.00, 0.79, 0.44), "ouro_velho": (0.80, 0.52, 0.22),
    "prata": (0.93, 0.92, 0.90), "aco": (0.62, 0.64, 0.67), "negro": (0.17, 0.175, 0.19),
    "cobre": (0.95, 0.52, 0.34), "rosa": (1.00, 0.66, 0.53), "bronze": (0.72, 0.43, 0.20),
}
_NV = {}


def ambiente(n="estudio"):
    if n not in _NV:
        _NV[n] = luz.niveis(getattr(luz, n)())
    return _NV[n]


def mapas(c, tam):
    """Relevo final da peça: inclinação, oclusão e materiais no tamanho do atlas."""
    nx, ny = c.normais(tam)
    meio = (c.pw // 2, c.ph // 2)
    alto = c.alt if getattr(c, "sombra", None) is None else np.maximum(c.alt, c.sombra)
    h2 = cv2.resize(cv2.GaussianBlur(alto, (0, 0), 0.8), meio, interpolation=cv2.INTER_AREA)
    ao = forja.oclusao(h2, c.k / 2) * cv2.resize(1.0 - c.velho, meio, interpolation=cv2.INTER_AREA)
    ao = cv2.resize(ao, tam, interpolation=cv2.INTER_AREA)
    r = lambda a: np.clip(cv2.resize(a, tam, interpolation=cv2.INTER_AREA), 0, 1)
    return {"nx": nx, "ny": ny, "ao": np.clip(ao, 0, 1), "m2": r(c.m2), "esm": r(c.esm), "fosco": r(c.fosco), "sil": r(c.sil)}


def prova(c, m1="ouro", m2="prata", esm=(0.012, 0.012, 0.014), R=250.0, px=900, amb="estudio", giro=0.0, pedra=(0.9, 0.95, 1.0), fundo=(0.045, 0.047, 0.055)):
    tam = (px, int(round(px * c.h / c.w)))
    m = mapas(c, tam)
    nv = ambiente(amb)
    x = (np.arange(tam[0]) + 0.5) / tam[0] * c.w - c.w / 2
    X = np.repeat(x[None, :], tam[1], 0)
    fi = X / R + giro
    nz = np.sqrt(np.maximum(0.02, 1 - m["nx"] ** 2 - m["ny"] ** 2))
    N = np.stack([m["nx"] * np.cos(fi) + nz * np.sin(fi), m["ny"], -m["nx"] * np.sin(fi) + nz * np.cos(fi)], -1)
    N /= np.linalg.norm(N, axis=-1, keepdims=True)
    V = np.array([0, 0.0, 1.0])
    nv_ = np.clip(N[..., 2], 0, 1)
    Rf = 2 * nv_[..., None] * N - V
    F0 = (np.array(METAIS[m1]) * (1 - m["m2"][..., None]) + np.array(METAIS[m2]) * m["m2"][..., None])
    asp = 0.20 + 0.42 * m["fosco"]
    asp = asp * (1 - m["esm"]) + 0.16 * m["esm"]
    ao = m["ao"]
    esp = luz.le(nv, Rf, asp)
    dif = luz.le(nv, N, np.ones_like(asp))
    F = F0 + (1 - F0) * ((1 - nv_) ** 5)[..., None]
    so = np.clip(np.power(nv_ + ao, np.exp2(-16 * asp - 1)) - 1 + ao, 0, 1)
    # Metal: no fundo do relevo a luz bate várias vezes no próprio ouro e fica mais quente e escura.
    metal = esp * F * (so[..., None] ** (1.0 + 0.9 * (1 - F0)))
    e0 = np.array(esm)
    verniz = esp * (0.045 + 0.955 * ((1 - nv_) ** 5)[..., None]) * so[..., None] + dif * e0 * ao[..., None]
    cor = metal * (1 - m["esm"][..., None]) + verniz * m["esm"][..., None]
    for g in c.pedras:
        gx, gy, r = g[:3]
        q = np.hypot(X - gx, (c.h / 2 - (np.arange(tam[1]) + 0.5) / tam[1] * c.h)[:, None] - gy)
        k = np.clip((r - q) * tam[0] / c.w + 0.5, 0, 1)[..., None]
        brilho = 0.30 + 1.5 * np.clip(1 - q / r, 0, 1)[..., None]
        cor = cor * (1 - k) + np.array(pedra) * brilho * k * 0.7
    s = m["sil"][..., None]
    f = np.array(fundo)
    cor = cor * s + f * (1 - s)
    return (np.clip(luz.tom(cor), 0, 1)[..., ::-1] * 255).astype(np.uint8)
