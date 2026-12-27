"""Tecidos esportivos com o fio modelado: cada laçada é uma curva no espaço, com torção, filamentos e falhas próprias.
O relevo sai da altura do fio mais alto em cada ponto. RGB = normal, A = luz que chega ao fundo da trama.
python3 tools/content/gerar_tecidos.py [nome...]    grava em assets/texturas/tecido_<nome>.png

  jersey  malha lisa de compressão e da perna da meia (V de laçadas)
  furos   malha de jogo com furinhos em losango, das camisas e regatas
  sarja   microfibra tecida dos calções, fio sobre fio
  pique   malha de camisa polo, com casinhas em colmeia
  cetim   fio de filamento longo que passa por cima de quatro, dos calções de boxe e das camisas dos anos 90
  canelado punho da meia, gola: duas colunas para fora, duas para dentro
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

N = 1024
SAIDA = Path(__file__).resolve().parents[2] / "assets" / "texturas"


class Tear:
	"""Tela de N x N que se repete. Guarda, por ponto, a altura do fio mais alto."""

	def __init__(self, semente):
		self.h = np.full((N, N), -9.0, np.float32)
		self.rng = np.random.default_rng(semente)

	def fio(self, p, raio, torcao=5.0, pelos=0.10, achata=1.0):
		"""p: pontos (n, 3) em pixels, bem próximos entre si. raio em pixels."""
		d = np.gradient(p[:, :2], axis=0)
		d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
		s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
		fase = self.rng.uniform(0, 6.28)
		r = int(np.ceil(raio)) + 1
		gy, gx = np.mgrid[-r:r + 1, -r:r + 1].astype(np.float32)
		for i in range(len(p)):
			cx, cy = int(np.floor(p[i, 0])), int(np.floor(p[i, 1]))
			dx, dy = gx - (p[i, 0] - cx), gy - (p[i, 1] - cy)
			ao_longo = dx * d[i, 0] + dy * d[i, 1]
			lado = -dx * d[i, 1] + dy * d[i, 0]
			dentro = (np.abs(ao_longo) < 1.2) & (np.abs(lado) < raio)
			q = np.clip(lado / raio, -1, 1)
			ang = np.arcsin(q)
			# dois cabos torcidos e os filamentos de cada cabo
			cabo = np.abs(np.sin(ang + fase + (s[i] + ao_longo) * torcao / raio * 0.35))
			filamento = np.sin(9.0 * ang + (s[i] + ao_longo) * torcao / raio * 1.3 + 2.0 * fase)
			z = p[i, 2] + achata * raio * np.sqrt(1 - q * q) + raio * (0.20 * cabo + pelos * filamento)
			ys, xs = (cy + gy.astype(int)) % N, (cx + gx.astype(int)) % N
			bloco = self.h[ys, xs]
			self.h[ys, xs] = np.where(dentro & (z > bloco), z, bloco)

	def pelinhos(self, quantos, tamanho, altura):
		"""Fibras soltas que atravessam a trama."""
		for _ in range(quantos):
			a = self.rng.uniform(0, 6.28)
			c = self.rng.normal(0, 0.05)
			t = np.arange(0, self.rng.uniform(0.4, 1.0) * tamanho)
			x = self.rng.uniform(0, N) + np.cumsum(np.cos(a + c * t))
			y = self.rng.uniform(0, N) + np.cumsum(np.sin(a + c * t))
			xi, yi = x.astype(int) % N, y.astype(int) % N
			self.h[yi, xi] = np.maximum(self.h[yi, xi], self.h[yi, xi] + altura)

	def grava(self, nome, fundo, forca, luz=1.0):
		h = np.maximum(self.h, fundo)
		h = gaussian_filter(h, 0.7, mode="wrap")
		gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5 * forca
		gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5 * forca
		n = np.dstack([-gx, gy, np.ones_like(gx)])
		n /= np.linalg.norm(n, axis=2, keepdims=True)
		# céu visível: quanto o ponto está abaixo da vizinhança, em três escalas
		ao = np.ones_like(h)
		for s, p in ((3, 0.35), (8, 0.40), (20, 0.25)):
			ao -= p * np.clip((gaussian_filter(h, s, mode="wrap") - h) / (s * 1.6), 0, 1)
		ao = np.clip(ao, 0, 1) ** luz
		img = np.dstack([(n * 0.5 + 0.5) * 255, ao * 255]).clip(0, 255).astype(np.uint8)
		Image.fromarray(img, "RGBA").save(SAIDA / f"tecido_{nome}.png")
		print(nome, "luz média %.2f" % ao.mean())


def lacada(larg, alt, cruz, prof, passos):
	"""Laçada de malha simples, de uma coluna para a seguinte. cruz: quanto as pernas se inclinam."""
	t = np.linspace(0, 2 * np.pi, passos, endpoint=False)
	x = larg * (t / (2 * np.pi)) + cruz * larg * np.sin(2 * t)
	y = -alt * np.cos(t)
	z = prof * np.cos(2 * t)
	return x, y, -z


def malha(t, colunas, fileiras, raio, prof, pula=None, avesso=None, solta=0.02):
	"""Malha simples. pula(c, f): laçada transferida, que abre um furo. avesso(c): coluna virada para trás."""
	W, H = N / colunas, N / fileiras
	x0, y0, z0 = lacada(W, H * 1.02, 0.25, prof, 56)
	for f in range(fileiras):
		pts = []
		for c in range(colunas):
			jx, jy, je = t.rng.normal(0, solta * W), t.rng.normal(0, solta * H), t.rng.normal(1, solta)
			x, y, z = c * W + x0 + jx, (f + 0.5) * H + y0 * je + jy, z0.copy()
			if avesso is not None:
				z = z * avesso(c)[0] + avesso(c)[1]
			if pula is not None and pula(c, f):
				# o fio passa reto pelo fundo e as colunas vizinhas se afastam
				y = (f + 0.5) * H + y0 * 0.24 + jy
				z = z0 * 0.2 - prof * 2.6
			pts.append(np.column_stack([x, y, z]))
		p = np.concatenate(pts)
		for k in range(3):
			p[:, k] = gaussian_filter(p[:, k] - (np.linspace(0, N, len(p)) if k == 0 else 0), 1.4, mode="wrap") + (np.linspace(0, N, len(p)) if k == 0 else 0)
		# pontos a cada pixel
		s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
		u = np.arange(0, s[-1], 1.0)
		t.fio(np.column_stack([np.interp(u, s, p[:, k]) for k in range(3)]), raio)


def jersey():
	t = Tear(3)
	malha(t, 20, 26, 11.5, 9.0)
	t.pelinhos(260, 90, 2.4)
	t.grava("jersey", -16, 0.62)


def furos():
	# poliéster de jogo: uma laçada transferida a cada quatro colunas, em losango
	t = Tear(5)
	malha(t, 24, 30, 9.6, 7.0, pula=lambda c, f: (f % 6 == 0 and c % 4 == 0) or (f % 6 == 3 and c % 4 == 2), solta=0.012)
	t.grava("furos", -26, 0.60, 1.15)


def canelado():
	t = Tear(9)
	# colunas de dentro afundam, viram de avesso e quase somem entre as de fora
	malha(t, 16, 24, 13.5, 9.0, avesso=lambda c: (1.0, 12.0) if c % 4 < 2 else (-0.8, -22.0))
	t.pelinhos(200, 80, 2.2)
	t.grava("canelado", -44, 0.55)


def sarja():
	# microfibra: urdume fino por cima de dois, por baixo de um
	t = Tear(12)
	n = 42
	P = N / n
	u = np.arange(0, N, 1.0)
	for i in range(n):
		o = t.rng.normal(0, 0.5)
		z = 5.5 * np.tanh(2.2 * np.sin(2 * np.pi * (u / P / 3 + i / 3)) + 1.0)
		t.fio(np.column_stack([u, np.full_like(u, (i + 0.5) * P + o) + gaussian_filter(t.rng.normal(0, 1.2, N), 40, mode="wrap") * 4, -z]), P * 0.56, 1.4, 0.05, 0.62)
	for i in range(n):
		o = t.rng.normal(0, 0.5)
		z = 5.5 * np.tanh(2.2 * np.sin(2 * np.pi * (u / P / 3 + i / 3)) + 1.0)
		t.fio(np.column_stack([np.full_like(u, (i + 0.5) * P + o) + gaussian_filter(t.rng.normal(0, 1.2, N), 40, mode="wrap") * 4, u, z]), P * 0.58, 1.4, 0.05, 0.62)
	t.grava("sarja", -12, 0.55)


def pique():
	# laçadas retidas alternadas: formam casinhas fundas com borda alta
	t = Tear(17)
	malha(t, 24, 32, 9.8, 7.5, pula=lambda c, f: (c // 2 + (f // 4)) % 2 == 0 and f % 4 in (1, 2) and c % 2 == 0, solta=0.012)
	y, x = np.mgrid[0:N, 0:N] / N * 2 * np.pi
	favo = np.cos(12 * x) * np.cos(8 * y) + 0.5 * np.cos(24 * x)
	t.h = np.where(t.h > -9, t.h + 5.0 * favo, t.h)
	t.grava("pique", -30, 0.56, 1.1)


def cetim():
	t = Tear(21)
	n = 64
	P = N / n
	u = np.arange(0, N, 1.0)
	for i in range(0, n, 1):
		z = -4.0 + 0.6 * np.sin(2 * np.pi * u / P / 4)
		t.fio(np.column_stack([u, np.full_like(u, (i + 0.5) * P), z]), P * 0.50, 0.8, 0.03, 0.4)
	for i in range(n):
		# flutua por cima de três e mergulha em um, em degraus de duas casas
		fase = (u / P + 2 * (i % 4) + 0.5 * (i % 3)) % 4
		z = 2.8 - 7.5 * np.exp(-((fase - 2.0) / 0.42) ** 2)
		t.fio(np.column_stack([np.full_like(u, (i + 0.5) * P + t.rng.normal(0, 0.3)), u, z]), P * 0.60, 0.8, 0.04, 0.5)
	t.grava("cetim", -9, 0.42)


if __name__ == "__main__":
	for nome in sys.argv[1:] or ["jersey", "furos", "canelado", "sarja", "pique", "cetim"]:
		globals()[nome]()
