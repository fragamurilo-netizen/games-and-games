class_name Golpe
extends RefCounted
## Golpes do tênis, montados pela cadeia do movimento: o quadril gira primeiro, puxa os ombros, que puxam o braço, que
## arrasta a raquete. O tempo é contado em segundos a partir da batida (negativo é preparação).
## Cada quadro-chave traz, no espaço do atleta (metros para quadril a 0,95 m; esquerda +X, rede +Z):
##   hip, rot, spine, head, pés (fl, fr, flf, frf), hr (palma no cabo), hl (mão livre), hrp/hlp (cotovelos),
##   rk (do punho à ponta da raquete) e rn (para onde a palma direita olha: na direita, o lado que bate; na esquerda, o oposto),
##   two = (distância no cabo, peso) da mão esquerda na raquete.
## O giro da raquete vira quaternion: entre um quadro e outro ela roda pelo caminho curto, sem encolher.

const L := 0.44                     # da palma ao centro das cordas
const PEGA := 0.42                  # a raquete cruza a palma na diagonal (rad)
const GARGANTA := 0.27              # onde a mão esquerda segura o colo da raquete
const CABO := 0.098                 # e o cabo, na esquerda de duas mãos

const PE_E := Vector3(0.27, 0.085, 0.03)
const PE_D := Vector3(-0.27, 0.085, 0.0)
const PRONTO := {"hip": Vector3(0, 0.815, -0.02), "rot": Vector3(4, 0, 0), "spine": Vector3(21, 0, 0), "head": Vector3(-14, 0, 0),
	"hr": Vector3(-0.05, 0.98, 0.37), "hl": Vector3(0.16, 1.16, 0.44), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
	"rk": Vector3(0.50, 0.62, 0.52), "rn": Vector3(0.72, -0.10, -0.60), "two": Vector2(0.27, 1),
	"fl": PE_E, "fr": PE_D, "flf": Vector3(0.22, 0, 1), "frf": Vector3(-0.22, 0, 1)}

## Direita com topspin. Base aberta: o peso carrega na perna de trás, o braço esquerdo atravessa apontando a bola, a raquete cai
## abaixo dela, chega atrasada, sobe pela batida e termina por cima do ombro esquerdo.
const DIREITA := [
	[-0.95, PRONTO],
	[-0.66, {"hip": Vector3(-0.05, 0.79, -0.02), "rot": Vector3(3, -30, 0), "spine": Vector3(16, -30, 0), "head": Vector3(-6, 44, 0),
		"hr": Vector3(-0.35, 1.17, 0.14), "hl": Vector3(-0.12, 1.30, 0.34), "hrp": Vector3(-1, -0.5, -0.5), "hlp": Vector3(0.6, -1, 0.2),
		"rk": Vector3(0.28, 0.88, 0.38), "rn": Vector3(0.30, -0.42, 0.85), "two": Vector2(0.27, 1),
		"fl": Vector3(0.22, 0.085, 0.10), "fr": Vector3(-0.32, 0.085, -0.10), "flf": Vector3(-0.1, 0, 1), "frf": Vector3(-0.8, 0, 0.6)}],
	[-0.42, {"hip": Vector3(-0.11, 0.755, -0.03), "rot": Vector3(2, -50, 2), "spine": Vector3(13, -42, 0), "head": Vector3(0, 74, 0),
		"hr": Vector3(-0.56, 1.33, -0.24), "hl": Vector3(-0.26, 1.24, 0.50), "hrp": Vector3(-0.8, 0.1, -1), "hlp": Vector3(0.4, -1, 0.3),
		"rk": Vector3(0.10, 0.93, 0.30), "rn": Vector3(-0.70, -0.25, 0.66), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.10, 0.13), "fr": Vector3(-0.33, 0.085, -0.11), "flf": Vector3(-0.1, -0.15, 1), "frf": Vector3(-0.9, 0, 0.5)}],
	[-0.20, {"hip": Vector3(-0.09, 0.745, 0.0), "rot": Vector3(2, -42, 3), "spine": Vector3(13, -40, 0), "head": Vector3(2, 66, 0),
		"hr": Vector3(-0.62, 1.02, -0.34), "hl": Vector3(-0.10, 1.20, 0.52), "hrp": Vector3(-0.7, -0.2, -1), "hlp": Vector3(0.6, -1, 0.2),
		"rk": Vector3(-0.42, 0.20, -0.88), "rn": Vector3(-0.60, -0.76, 0.12), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.10, 0.14), "fr": Vector3(-0.33, 0.085, -0.10), "flf": Vector3(0.0, -0.15, 1), "frf": Vector3(-0.9, 0, 0.5)}],
	[-0.075, {"hip": Vector3(-0.04, 0.78, 0.04), "rot": Vector3(2, -18, 2), "spine": Vector3(12, -24, 0), "head": Vector3(5, 34, 0),
		"hr": Vector3(-0.62, 0.83, -0.02), "hl": Vector3(0.18, 1.20, 0.40), "hrp": Vector3(-0.6, -0.6, -0.8), "hlp": Vector3(1, -0.6, -0.1),
		"rk": Vector3(-0.50, -0.34, -0.80), "rn": Vector3(-0.72, -0.32, 0.60), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.085, 0.15), "fr": Vector3(-0.31, 0.10, -0.08), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.6, -0.2, 0.8)}],
	[0.0, {"hip": Vector3(0.0, 0.83, 0.08), "rot": Vector3(3, 0, 0), "spine": Vector3(10, -2, -2), "head": Vector3(8, 0, 0),
		"hr": Vector3(-0.56, 0.98, 0.42), "hl": Vector3(0.30, 1.22, 0.24), "hrp": Vector3(-0.5, -0.9, -0.5), "hlp": Vector3(1, -0.5, -0.4),
		"rk": Vector3(-0.96, -0.16, 0.12), "rn": Vector3(0.0, -0.06, 1.0), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.085, 0.15), "fr": Vector3(-0.28, 0.13, -0.04), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.2, -0.4, 0.9)}],
	[0.055, {"hip": Vector3(0.02, 0.855, 0.10), "rot": Vector3(3, 9, 0), "spine": Vector3(8, 12, -2), "head": Vector3(8, -10, 0),
		"hr": Vector3(-0.40, 1.19, 0.60), "hl": Vector3(0.34, 1.24, 0.16), "hrp": Vector3(-0.6, -0.8, -0.2), "hlp": Vector3(1, -0.5, -0.5),
		"rk": Vector3(-0.78, 0.38, 0.42), "rn": Vector3(0.42, -0.28, 0.86), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.085, 0.15), "fr": Vector3(-0.24, 0.15, 0.0), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.05, -0.5, 0.9)}],
	[0.15, {"hip": Vector3(0.04, 0.875, 0.12), "rot": Vector3(3, 24, 0), "spine": Vector3(7, 32, 0), "head": Vector3(4, -34, 0),
		"hr": Vector3(-0.02, 1.43, 0.50), "hl": Vector3(0.35, 1.30, 0.08), "hrp": Vector3(-0.8, -0.2, 0.5), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.42, 0.72, 0.42), "rn": Vector3(0.62, -0.66, 0.42), "two": Vector2(0.27, 0),
		"fl": Vector3(0.20, 0.085, 0.15), "fr": Vector3(-0.19, 0.16, 0.05), "flf": Vector3(0.45, 0, 1), "frf": Vector3(0.2, -0.6, 0.8)}],
	[0.30, {"hip": Vector3(0.05, 0.865, 0.11), "rot": Vector3(3, 32, 0), "spine": Vector3(8, 44, 0), "head": Vector3(3, -56, 0),
		"hr": Vector3(0.23, 1.46, 0.25), "hl": Vector3(0.36, 1.26, 0.06), "hrp": Vector3(-0.5, 0.2, 1), "hlp": Vector3(1, -0.7, -0.3),
		"rk": Vector3(0.52, 0.02, -0.84), "rn": Vector3(0.25, -0.95, 0.12), "two": Vector2(0.27, 0),
		"fl": Vector3(0.21, 0.085, 0.14), "fr": Vector3(-0.16, 0.15, 0.10), "flf": Vector3(0.45, 0, 1), "frf": Vector3(0.25, -0.55, 0.85)}],
	[0.50, {"hip": Vector3(0.03, 0.835, 0.07), "rot": Vector3(3, 16, 0), "spine": Vector3(14, 22, 0), "head": Vector3(-4, -30, 0),
		"hr": Vector3(0.10, 1.20, 0.38), "hl": Vector3(0.28, 1.28, 0.30), "hrp": Vector3(-0.9, -0.4, 0.3), "hlp": Vector3(1, -0.7, -0.2),
		"rk": Vector3(0.66, 0.68, 0.20), "rn": Vector3(0.55, -0.68, -0.40), "two": Vector2(0.27, 0.6),
		"fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.22, 0.10, 0.08), "flf": Vector3(0.3, 0, 1), "frf": Vector3(0.0, -0.1, 1)}],
	[0.75, PRONTO],
]

## Esquerda de duas mãos. O ombro direito gira até quase ficar de costas, o pé direito entra na frente, as mãos descem juntas e a
## esquerda empurra a batida; termina por cima do ombro direito.
const ESQUERDA := [
	[-0.95, PRONTO],
	[-0.66, {"hip": Vector3(0.05, 0.79, -0.02), "rot": Vector3(3, 32, 0), "spine": Vector3(17, 28, 0), "head": Vector3(-6, -46, 0),
		"hr": Vector3(0.24, 1.10, 0.24), "hl": Vector3(0.34, 1.20, 0.20), "hrp": Vector3(-0.5, -1, 0.1), "hlp": Vector3(1, -0.7, -0.5),
		"rk": Vector3(0.30, 0.86, -0.25), "rn": Vector3(-0.72, 0.06, -0.62), "two": Vector2(0.098, 1),
		"fl": Vector3(0.30, 0.085, -0.02), "fr": Vector3(-0.14, 0.085, 0.16), "flf": Vector3(0.8, 0, 0.6), "frf": Vector3(0.2, 0, 1)}],
	[-0.40, {"hip": Vector3(0.09, 0.765, -0.03), "rot": Vector3(2, 54, -2), "spine": Vector3(15, 44, 0), "head": Vector3(0, -78, 0),
		"hr": Vector3(0.47, 1.05, -0.12), "hl": Vector3(0.50, 1.12, -0.18), "hrp": Vector3(-0.2, -1, 0.5), "hlp": Vector3(0.7, -0.5, -1),
		"rk": Vector3(0.12, 0.60, -0.78), "rn": Vector3(-0.96, 0.02, -0.12), "two": Vector2(0.098, 1),
		"fl": Vector3(0.31, 0.085, -0.04), "fr": Vector3(-0.04, 0.10, 0.30), "flf": Vector3(0.9, 0, 0.5), "frf": Vector3(0.55, -0.1, 0.85)}],
	[-0.18, {"hip": Vector3(0.06, 0.755, 0.02), "rot": Vector3(2, 46, -2), "spine": Vector3(15, 38, 0), "head": Vector3(2, -66, 0),
		"hr": Vector3(0.48, 0.82, -0.12), "hl": Vector3(0.50, 0.86, -0.20), "hrp": Vector3(0.0, -1, 0.5), "hlp": Vector3(0.7, -0.6, -0.8),
		"rk": Vector3(0.20, -0.22, -0.95), "rn": Vector3(-0.90, 0.36, -0.26), "two": Vector2(0.098, 1),
		"fl": Vector3(0.31, 0.085, -0.04), "fr": Vector3(-0.02, 0.085, 0.34), "flf": Vector3(0.9, 0, 0.5), "frf": Vector3(0.5, 0, 0.9)}],
	[-0.07, {"hip": Vector3(0.03, 0.785, 0.06), "rot": Vector3(2, 26, -1), "spine": Vector3(13, 20, 0), "head": Vector3(5, -36, 0),
		"hr": Vector3(0.46, 0.79, 0.16), "hl": Vector3(0.50, 0.80, 0.08), "hrp": Vector3(0.1, -1, 0.1), "hlp": Vector3(0.9, -0.7, -0.5),
		"rk": Vector3(0.60, -0.40, -0.70), "rn": Vector3(-0.70, 0.18, -0.68), "two": Vector2(0.098, 1),
		"fl": Vector3(0.31, 0.10, -0.03), "fr": Vector3(-0.02, 0.085, 0.35), "flf": Vector3(0.7, -0.2, 0.7), "frf": Vector3(0.4, 0, 0.95)}],
	[0.0, {"hip": Vector3(0.01, 0.83, 0.10), "rot": Vector3(3, 10, 0), "spine": Vector3(11, 2, 1), "head": Vector3(8, -8, 0),
		"hr": Vector3(0.31, 0.94, 0.47), "hl": Vector3(0.40, 0.93, 0.48), "hrp": Vector3(-0.2, -1, -0.1), "hlp": Vector3(1, -0.7, -0.3),
		"rk": Vector3(0.97, -0.14, 0.16), "rn": Vector3(0.12, 0.05, -1.0), "two": Vector2(0.098, 1),
		"fl": Vector3(0.30, 0.13, 0.0), "fr": Vector3(-0.02, 0.085, 0.35), "flf": Vector3(0.45, -0.45, 0.8), "frf": Vector3(0.3, 0, 1)}],
	[0.06, {"hip": Vector3(0.0, 0.855, 0.12), "rot": Vector3(3, 0, 0), "spine": Vector3(9, -12, 1), "head": Vector3(8, 8, 0),
		"hr": Vector3(0.14, 1.13, 0.60), "hl": Vector3(0.20, 1.15, 0.64), "hrp": Vector3(-0.5, -0.9, 0.0), "hlp": Vector3(1, -0.7, 0.0),
		"rk": Vector3(0.62, 0.34, 0.70), "rn": Vector3(0.74, 0.02, -0.66), "two": Vector2(0.098, 1),
		"fl": Vector3(0.28, 0.15, 0.03), "fr": Vector3(-0.02, 0.085, 0.35), "flf": Vector3(0.25, -0.5, 0.85), "frf": Vector3(0.2, 0, 1)}],
	[0.16, {"hip": Vector3(-0.02, 0.875, 0.13), "rot": Vector3(3, -14, 0), "spine": Vector3(7, -30, 0), "head": Vector3(4, 32, 0),
		"hr": Vector3(-0.16, 1.42, 0.46), "hl": Vector3(-0.16, 1.48, 0.50), "hrp": Vector3(-1, -0.3, 0.2), "hlp": Vector3(0.8, -0.3, 0.8),
		"rk": Vector3(-0.36, 0.78, 0.40), "rn": Vector3(0.86, 0.42, -0.05), "two": Vector2(0.098, 1),
		"fl": Vector3(0.24, 0.16, 0.06), "fr": Vector3(-0.02, 0.085, 0.34), "flf": Vector3(0.0, -0.55, 0.85), "frf": Vector3(0.1, 0, 1)}],
	[0.30, {"hip": Vector3(-0.03, 0.865, 0.12), "rot": Vector3(3, -22, 0), "spine": Vector3(8, -40, 0), "head": Vector3(3, 50, 0),
		"hr": Vector3(-0.27, 1.47, 0.20), "hl": Vector3(-0.26, 1.50, 0.16), "hrp": Vector3(-1, 0.0, 0.1), "hlp": Vector3(0.6, 0.1, 1),
		"rk": Vector3(-0.42, 0.10, -0.90), "rn": Vector3(0.36, 0.92, -0.06), "two": Vector2(0.098, 1),
		"fl": Vector3(0.22, 0.14, 0.08), "fr": Vector3(-0.04, 0.085, 0.33), "flf": Vector3(-0.05, -0.5, 0.9), "frf": Vector3(0.05, 0, 1)}],
	[0.52, {"hip": Vector3(-0.02, 0.835, 0.07), "rot": Vector3(3, -10, 0), "spine": Vector3(14, -18, 0), "head": Vector3(-4, 24, 0),
		"hr": Vector3(-0.17, 1.16, 0.36), "hl": Vector3(-0.02, 1.28, 0.42), "hrp": Vector3(-1, -0.7, 0.0), "hlp": Vector3(1, -0.4, 0.3),
		"rk": Vector3(0.05, 0.92, 0.32), "rn": Vector3(0.97, 0.05, -0.20), "two": Vector2(0.20, 1),
		"fl": Vector3(0.24, 0.10, 0.06), "fr": Vector3(-0.18, 0.085, 0.20), "flf": Vector3(0.1, -0.1, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.75, PRONTO],
]

## Esquerda cortada, de uma mão: raquete alta atrás da cabeça, face aberta, desce por trás da bola e segue para a frente enquanto o
## braço esquerdo abre para trás e segura o giro dos ombros.
const CORTADA := [
	[-0.95, PRONTO],
	[-0.66, {"hip": Vector3(0.04, 0.80, -0.02), "rot": Vector3(3, 32, 0), "spine": Vector3(15, 28, 0), "head": Vector3(-6, -46, 0),
		"hr": Vector3(0.20, 1.20, 0.24), "hl": Vector3(0.36, 1.40, 0.14), "hrp": Vector3(-0.6, -1, 0.2), "hlp": Vector3(1, -0.5, -0.5),
		"rk": Vector3(0.34, 0.90, -0.10), "rn": Vector3(-0.70, 0.20, -0.66), "two": Vector2(0.27, 1),
		"fl": Vector3(0.30, 0.085, -0.02), "fr": Vector3(-0.12, 0.085, 0.18), "flf": Vector3(0.8, 0, 0.6), "frf": Vector3(0.2, 0, 1)}],
	[-0.34, {"hip": Vector3(0.07, 0.79, -0.02), "rot": Vector3(2, 52, 0), "spine": Vector3(12, 44, 0), "head": Vector3(0, -78, 0),
		"hr": Vector3(0.36, 1.40, -0.04), "hl": Vector3(0.44, 1.52, -0.26), "hrp": Vector3(-0.2, -0.6, 1), "hlp": Vector3(1, -0.1, -0.7),
		"rk": Vector3(0.22, 0.56, -0.80), "rn": Vector3(-0.80, -0.30, -0.44), "two": Vector2(0.27, 1),
		"fl": Vector3(0.30, 0.085, -0.04), "fr": Vector3(0.0, 0.085, 0.34), "flf": Vector3(0.9, 0, 0.5), "frf": Vector3(0.55, 0, 0.85)}],
	[-0.10, {"hip": Vector3(0.04, 0.785, 0.05), "rot": Vector3(2, 40, 0), "spine": Vector3(13, 30, 0), "head": Vector3(4, -58, 0),
		"hr": Vector3(0.48, 1.22, 0.10), "hl": Vector3(0.50, 1.24, -0.28), "hrp": Vector3(0.1, -0.9, 0.5), "hlp": Vector3(0.8, -0.3, -1),
		"rk": Vector3(0.62, 0.50, -0.62), "rn": Vector3(-0.56, -0.44, -0.70), "two": Vector2(0.27, 0),
		"fl": Vector3(0.30, 0.09, -0.03), "fr": Vector3(0.0, 0.085, 0.38), "flf": Vector3(0.8, -0.1, 0.6), "frf": Vector3(0.45, 0, 0.9)}],
	[0.0, {"hip": Vector3(0.02, 0.795, 0.10), "rot": Vector3(3, 32, 0), "spine": Vector3(14, 14, 0), "head": Vector3(7, -34, 0),
		"hr": Vector3(0.33, 0.99, 0.47), "hl": Vector3(0.55, 1.14, -0.32), "hrp": Vector3(0.0, -1, 0.1), "hlp": Vector3(0.8, -0.4, -1),
		"rk": Vector3(0.94, 0.26, 0.10), "rn": Vector3(0.05, -0.34, -0.94), "two": Vector2(0.27, 0),
		"fl": Vector3(0.29, 0.12, 0.0), "fr": Vector3(0.0, 0.085, 0.40), "flf": Vector3(0.6, -0.35, 0.7), "frf": Vector3(0.3, 0, 1)}],
	[0.12, {"hip": Vector3(0.01, 0.80, 0.14), "rot": Vector3(3, 27, 0), "spine": Vector3(15, 4, 0), "head": Vector3(8, -22, 0),
		"hr": Vector3(0.12, 0.89, 0.72), "hl": Vector3(0.62, 1.12, -0.38), "hrp": Vector3(-0.2, -1, 0.1), "hlp": Vector3(0.8, -0.4, -1),
		"rk": Vector3(0.80, 0.22, 0.55), "rn": Vector3(0.30, -0.66, -0.68), "two": Vector2(0.27, 0),
		"fl": Vector3(0.28, 0.14, 0.02), "fr": Vector3(0.0, 0.085, 0.40), "flf": Vector3(0.5, -0.45, 0.75), "frf": Vector3(0.25, 0, 1)}],
	[0.30, {"hip": Vector3(0.0, 0.82, 0.13), "rot": Vector3(3, 20, 0), "spine": Vector3(14, -6, 0), "head": Vector3(4, -6, 0),
		"hr": Vector3(-0.22, 1.06, 0.68), "hl": Vector3(0.62, 1.14, -0.30), "hrp": Vector3(-0.8, -0.8, 0.0), "hlp": Vector3(0.9, -0.4, -0.9),
		"rk": Vector3(0.36, 0.62, 0.70), "rn": Vector3(0.62, -0.68, -0.30), "two": Vector2(0.27, 0),
		"fl": Vector3(0.27, 0.13, 0.03), "fr": Vector3(-0.02, 0.085, 0.38), "flf": Vector3(0.4, -0.4, 0.8), "frf": Vector3(0.15, 0, 1)}],
	[0.52, {"hip": Vector3(0.0, 0.82, 0.07), "rot": Vector3(3, 8, 0), "spine": Vector3(17, 0, 0), "head": Vector3(-6, -2, 0),
		"hr": Vector3(-0.14, 1.06, 0.46), "hl": Vector3(0.34, 1.20, 0.26), "hrp": Vector3(-1, -0.8, 0.0), "hlp": Vector3(1, -0.7, -0.3),
		"rk": Vector3(0.42, 0.72, 0.52), "rn": Vector3(0.76, -0.20, -0.42), "two": Vector2(0.27, 0.6),
		"fl": Vector3(0.27, 0.10, 0.04), "fr": Vector3(-0.18, 0.085, 0.20), "flf": Vector3(0.3, -0.1, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.75, PRONTO],
]

## Direita cortada: bola curta, defesa esticada. Raquete alta e face aberta, corta por baixo.
const DIREITA_CORTADA := [
	[-0.95, PRONTO],
	[-0.66, {"hip": Vector3(-0.04, 0.80, -0.02), "rot": Vector3(3, -28, 0), "spine": Vector3(16, -28, 0), "head": Vector3(-6, 42, 0),
		"hr": Vector3(-0.34, 1.20, 0.18), "hl": Vector3(-0.08, 1.30, 0.38), "hrp": Vector3(-1, -0.5, -0.4), "hlp": Vector3(0.6, -1, 0.2),
		"rk": Vector3(0.10, 0.94, 0.20), "rn": Vector3(-0.10, -0.20, 0.97), "two": Vector2(0.27, 0.8),
		"fl": Vector3(0.22, 0.085, 0.10), "fr": Vector3(-0.31, 0.085, -0.08), "flf": Vector3(-0.1, 0, 1), "frf": Vector3(-0.7, 0, 0.7)}],
	[-0.30, {"hip": Vector3(-0.07, 0.785, 0.0), "rot": Vector3(2, -42, 0), "spine": Vector3(13, -36, 0), "head": Vector3(0, 66, 0),
		"hr": Vector3(-0.52, 1.36, -0.08), "hl": Vector3(-0.10, 1.24, 0.50), "hrp": Vector3(-1, -0.2, -0.6), "hlp": Vector3(0.5, -1, 0.2),
		"rk": Vector3(-0.20, 0.86, -0.42), "rn": Vector3(-0.64, 0.24, 0.72), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.085, 0.30), "fr": Vector3(-0.31, 0.085, -0.08), "flf": Vector3(-0.3, 0, 1), "frf": Vector3(-0.8, 0, 0.6)}],
	[-0.09, {"hip": Vector3(-0.03, 0.775, 0.06), "rot": Vector3(3, -28, 0), "spine": Vector3(15, -26, 0), "head": Vector3(5, 46, 0),
		"hr": Vector3(-0.58, 1.20, 0.12), "hl": Vector3(0.12, 1.22, 0.44), "hrp": Vector3(-0.8, -0.5, -0.6), "hlp": Vector3(0.9, -0.8, 0.0),
		"rk": Vector3(-0.66, 0.52, -0.50), "rn": Vector3(-0.46, 0.34, 0.82), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.085, 0.38), "fr": Vector3(-0.30, 0.10, -0.06), "flf": Vector3(-0.2, 0, 1), "frf": Vector3(-0.6, -0.2, 0.8)}],
	[0.0, {"hip": Vector3(0.0, 0.785, 0.12), "rot": Vector3(4, -16, 0), "spine": Vector3(17, -14, 0), "head": Vector3(8, 24, 0),
		"hr": Vector3(-0.52, 1.00, 0.46), "hl": Vector3(0.30, 1.20, 0.30), "hrp": Vector3(-0.6, -0.9, -0.4), "hlp": Vector3(1, -0.6, -0.2),
		"rk": Vector3(-0.92, 0.26, 0.14), "rn": Vector3(0.0, 0.34, 0.94), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.085, 0.40), "fr": Vector3(-0.28, 0.13, -0.03), "flf": Vector3(-0.1, 0, 1), "frf": Vector3(-0.4, -0.4, 0.8)}],
	[0.13, {"hip": Vector3(0.02, 0.79, 0.16), "rot": Vector3(4, -4, 0), "spine": Vector3(18, 0, 0), "head": Vector3(8, 4, 0),
		"hr": Vector3(-0.26, 0.86, 0.68), "hl": Vector3(0.38, 1.20, 0.18), "hrp": Vector3(-0.7, -0.9, -0.1), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(-0.66, 0.20, 0.70), "rn": Vector3(0.44, 0.66, 0.42), "two": Vector2(0.27, 0),
		"fl": Vector3(0.11, 0.085, 0.40), "fr": Vector3(-0.26, 0.15, 0.0), "flf": Vector3(0.0, 0, 1), "frf": Vector3(-0.2, -0.5, 0.8)}],
	[0.32, {"hip": Vector3(0.02, 0.81, 0.13), "rot": Vector3(3, 6, 0), "spine": Vector3(17, 10, 0), "head": Vector3(2, -8, 0),
		"hr": Vector3(0.08, 1.02, 0.58), "hl": Vector3(0.38, 1.22, 0.16), "hrp": Vector3(-0.8, -0.7, 0.2), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.10, 0.60, 0.78), "rn": Vector3(0.90, 0.30, -0.30), "two": Vector2(0.27, 0),
		"fl": Vector3(0.14, 0.085, 0.36), "fr": Vector3(-0.24, 0.13, 0.02), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.4, 0.9)}],
	[0.75, PRONTO],
]

## Voleio de direita e de esquerda: meia volta de ombros, sem levar a raquete para trás, e um passo à frente com o peso.
const VOLEIO_D := [
	[-0.60, {"hip": Vector3(0, 0.79, 0.0), "rot": Vector3(5, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"hr": Vector3(-0.06, 1.08, 0.42), "hl": Vector3(0.14, 1.26, 0.48), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
		"rk": Vector3(0.44, 0.74, 0.44), "rn": Vector3(0.66, -0.05, -0.66), "two": Vector2(0.27, 1),
		"fl": PE_E, "fr": PE_D, "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[-0.22, {"hip": Vector3(-0.05, 0.775, 0.02), "rot": Vector3(5, -22, 0), "spine": Vector3(16, -22, 0), "head": Vector3(-4, 34, 0),
		"hr": Vector3(-0.44, 1.32, 0.24), "hl": Vector3(-0.04, 1.28, 0.50), "hrp": Vector3(-0.9, -0.7, -0.5), "hlp": Vector3(0.8, -0.9, 0.0),
		"rk": Vector3(-0.34, 0.92, -0.05), "rn": Vector3(-0.30, 0.10, 0.95), "two": Vector2(0.27, 0),
		"fl": Vector3(0.22, 0.10, 0.12), "fr": Vector3(-0.28, 0.085, 0.0), "flf": Vector3(-0.1, 0, 1), "frf": Vector3(-0.6, 0, 0.8)}],
	[0.0, {"hip": Vector3(0.0, 0.76, 0.14), "rot": Vector3(5, -12, 0), "spine": Vector3(16, -10, 0), "head": Vector3(4, 16, 0),
		"hr": Vector3(-0.44, 1.14, 0.54), "hl": Vector3(0.24, 1.22, 0.36), "hrp": Vector3(-0.8, -0.9, -0.3), "hlp": Vector3(1, -0.6, -0.2),
		"rk": Vector3(-0.78, 0.60, 0.16), "rn": Vector3(0.02, 0.22, 0.97), "two": Vector2(0.27, 0),
		"fl": Vector3(0.08, 0.085, 0.50), "fr": Vector3(-0.27, 0.12, 0.02), "flf": Vector3(-0.15, 0, 1), "frf": Vector3(-0.5, -0.35, 0.8)}],
	[0.12, {"hip": Vector3(0.0, 0.765, 0.18), "rot": Vector3(5, -8, 0), "spine": Vector3(17, -4, 0), "head": Vector3(4, 8, 0),
		"hr": Vector3(-0.36, 1.05, 0.70), "hl": Vector3(0.28, 1.22, 0.32), "hrp": Vector3(-0.8, -0.9, -0.2), "hlp": Vector3(1, -0.6, -0.2),
		"rk": Vector3(-0.70, 0.60, 0.38), "rn": Vector3(0.24, 0.40, 0.88), "two": Vector2(0.27, 0),
		"fl": Vector3(0.08, 0.085, 0.50), "fr": Vector3(-0.26, 0.14, 0.05), "flf": Vector3(-0.1, 0, 1), "frf": Vector3(-0.4, -0.45, 0.8)}],
	[0.50, {"hip": Vector3(0, 0.79, 0.05), "rot": Vector3(5, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"hr": Vector3(-0.06, 1.08, 0.42), "hl": Vector3(0.14, 1.26, 0.48), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
		"rk": Vector3(0.44, 0.74, 0.44), "rn": Vector3(0.66, -0.05, -0.66), "two": Vector2(0.27, 1),
		"fl": PE_E, "fr": PE_D, "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const VOLEIO_E := [
	[-0.60, {"hip": Vector3(0, 0.79, 0.0), "rot": Vector3(5, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"hr": Vector3(-0.06, 1.08, 0.42), "hl": Vector3(0.14, 1.26, 0.48), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
		"rk": Vector3(0.44, 0.74, 0.44), "rn": Vector3(0.66, -0.05, -0.66), "two": Vector2(0.27, 1),
		"fl": PE_E, "fr": PE_D, "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[-0.22, {"hip": Vector3(0.05, 0.775, 0.02), "rot": Vector3(5, 28, 0), "spine": Vector3(16, 26, 0), "head": Vector3(-4, -42, 0),
		"hr": Vector3(0.22, 1.28, 0.26), "hl": Vector3(0.34, 1.46, 0.12), "hrp": Vector3(-0.5, -1, 0.1), "hlp": Vector3(1, -0.4, -0.6),
		"rk": Vector3(0.42, 0.86, -0.24), "rn": Vector3(-0.48, -0.08, -0.86), "two": Vector2(0.27, 1),
		"fl": Vector3(0.28, 0.085, 0.0), "fr": Vector3(-0.18, 0.10, 0.14), "flf": Vector3(0.6, 0, 0.8), "frf": Vector3(0.1, 0, 1)}],
	[0.0, {"hip": Vector3(0.0, 0.76, 0.14), "rot": Vector3(5, 20, 0), "spine": Vector3(16, 12, 0), "head": Vector3(4, -26, 0),
		"hr": Vector3(0.28, 1.12, 0.54), "hl": Vector3(0.44, 1.22, -0.10), "hrp": Vector3(-0.1, -1, 0.0), "hlp": Vector3(1, -0.4, -0.8),
		"rk": Vector3(0.80, 0.56, 0.16), "rn": Vector3(0.05, -0.24, -0.97), "two": Vector2(0.27, 0),
		"fl": Vector3(0.27, 0.12, 0.02), "fr": Vector3(-0.06, 0.085, 0.50), "flf": Vector3(0.5, -0.35, 0.8), "frf": Vector3(0.2, 0, 1)}],
	[0.12, {"hip": Vector3(0.0, 0.765, 0.18), "rot": Vector3(5, 17, 0), "spine": Vector3(17, 6, 0), "head": Vector3(4, -18, 0),
		"hr": Vector3(0.20, 1.03, 0.72), "hl": Vector3(0.48, 1.20, -0.18), "hrp": Vector3(-0.2, -1, 0.0), "hlp": Vector3(1, -0.4, -0.8),
		"rk": Vector3(0.74, 0.56, 0.38), "rn": Vector3(0.26, -0.44, -0.85), "two": Vector2(0.27, 0),
		"fl": Vector3(0.26, 0.14, 0.05), "fr": Vector3(-0.06, 0.085, 0.50), "flf": Vector3(0.4, -0.45, 0.8), "frf": Vector3(0.15, 0, 1)}],
	[0.50, {"hip": Vector3(0, 0.79, 0.05), "rot": Vector3(5, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0),
		"hr": Vector3(-0.06, 1.08, 0.42), "hl": Vector3(0.14, 1.26, 0.48), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
		"rk": Vector3(0.44, 0.74, 0.44), "rn": Vector3(0.66, -0.05, -0.66), "two": Vector2(0.27, 1),
		"fl": PE_E, "fr": PE_D, "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]

## Saque. Mãos juntas, a esquerda solta a bola lá no alto, joelhos dobram e o quadril vai para a frente (troféu), a raquete cai nas
## costas enquanto as pernas empurram, o braço estica no ar e o corpo aterrissa dentro da quadra na perna esquerda.
const SAQUE := [
	[-1.45, {"hip": Vector3(0.0, 0.875, 0.0), "rot": Vector3(2, -62, 0), "spine": Vector3(9, 6, 0), "head": Vector3(-4, 52, 0),
		"hr": Vector3(-0.02, 1.02, 0.36), "hl": Vector3(0.12, 1.06, 0.42), "hrp": Vector3(-1, -0.9, -0.4), "hlp": Vector3(1, -0.9, 0.2),
		"rk": Vector3(0.52, 0.22, 0.82), "rn": Vector3(0.80, -0.10, -0.55), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.085, 0.20), "fr": Vector3(-0.20, 0.085, -0.16), "flf": Vector3(-0.55, 0, 0.8), "frf": Vector3(-1, 0, 0.1)}],
	[-1.12, {"hip": Vector3(-0.03, 0.87, -0.06), "rot": Vector3(2, -66, 0), "spine": Vector3(11, -2, 0), "head": Vector3(-4, 58, 0),
		"hr": Vector3(-0.22, 0.76, 0.12), "hl": Vector3(0.02, 0.80, 0.34), "hrp": Vector3(-1, 0.1, -0.7), "hlp": Vector3(1, -0.3, -0.1),
		"rk": Vector3(-0.10, -0.86, 0.38), "rn": Vector3(0.92, -0.20, -0.30), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.10, 0.20), "fr": Vector3(-0.20, 0.085, -0.16), "flf": Vector3(-0.55, 0.1, 0.8), "frf": Vector3(-1, 0, 0.1)}],
	[-0.88, {"hip": Vector3(-0.01, 0.84, -0.02), "rot": Vector3(0, -70, 0), "spine": Vector3(2, -10, 2), "head": Vector3(-20, 62, 0),
		"hr": Vector3(-0.50, 0.96, -0.24), "hl": Vector3(0.06, 1.66, 0.50), "hrp": Vector3(-1, 0.0, -0.6), "hlp": Vector3(0.9, -0.6, 0.0),
		"rk": Vector3(-0.44, -0.28, -0.85), "rn": Vector3(0.10, -0.95, 0.26), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.085, 0.20), "fr": Vector3(-0.17, 0.085, -0.12), "flf": Vector3(-0.5, 0, 0.85), "frf": Vector3(-1, 0, 0.1)}],
	[-0.50, {"hip": Vector3(0.03, 0.745, 0.07), "rot": Vector3(-7, -76, 0), "spine": Vector3(-16, -14, 9), "head": Vector3(-34, 62, 0),
		"hr": Vector3(-0.50, 1.44, -0.24), "hl": Vector3(0.10, 1.98, 0.34), "hrp": Vector3(-0.7, -0.3, -1), "hlp": Vector3(0.9, -0.5, -0.3),
		"rk": Vector3(-0.06, 0.95, 0.30), "rn": Vector3(-0.60, -0.28, 0.74), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.10, 0.20), "fr": Vector3(-0.09, 0.10, -0.02), "flf": Vector3(-0.4, -0.2, 0.9), "frf": Vector3(-0.9, -0.2, 0.35)}],
	[-0.26, {"hip": Vector3(0.04, 0.80, 0.12), "rot": Vector3(-8, -66, 0), "spine": Vector3(-17, -10, 12), "head": Vector3(-36, 54, 0),
		"hr": Vector3(-0.46, 1.50, -0.24), "hl": Vector3(0.22, 1.78, 0.30), "hrp": Vector3(-0.8, 0.1, -0.8), "hlp": Vector3(1, -0.7, -0.2),
		"rk": Vector3(0.34, 0.46, -0.80), "rn": Vector3(-0.76, -0.30, -0.50), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.13, 0.20), "fr": Vector3(-0.09, 0.13, 0.0), "flf": Vector3(-0.3, -0.5, 0.9), "frf": Vector3(-0.8, -0.45, 0.4)}],
	[-0.12, {"hip": Vector3(0.04, 0.955, 0.17), "rot": Vector3(-3, -42, 0), "spine": Vector3(-12, -2, 16), "head": Vector3(-36, 32, 0),
		"hr": Vector3(-0.40, 1.68, -0.10), "hl": Vector3(0.30, 1.42, 0.28), "hrp": Vector3(-0.8, 0.6, -0.3), "hlp": Vector3(1, -0.7, -0.2),
		"rk": Vector3(0.20, -0.92, -0.34), "rn": Vector3(-0.95, -0.22, 0.06), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.20, 0.22), "fr": Vector3(-0.08, 0.21, 0.0), "flf": Vector3(-0.1, -0.8, 0.7), "frf": Vector3(-0.5, -0.8, 0.5)}],
	[-0.045, {"hip": Vector3(0.03, 1.03, 0.21), "rot": Vector3(3, -22, 0), "spine": Vector3(-3, 4, 19), "head": Vector3(-34, 14, 0),
		"hr": Vector3(-0.28, 1.98, 0.16), "hl": Vector3(0.30, 1.28, 0.26), "hrp": Vector3(-0.9, 0.5, 0.2), "hlp": Vector3(1, -0.6, -0.3),
		"rk": Vector3(-0.28, 0.02, -0.96), "rn": Vector3(-0.74, 0.62, 0.22), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.27, 0.24), "fr": Vector3(-0.09, 0.30, -0.06), "flf": Vector3(0.0, -0.85, 0.6), "frf": Vector3(-0.3, -0.85, 0.5)}],
	[0.0, {"hip": Vector3(0.02, 1.06, 0.25), "rot": Vector3(9, -10, 0), "spine": Vector3(5, 8, 20), "head": Vector3(-28, 2, 0),
		"hr": Vector3(-0.13, 2.17, 0.42), "hl": Vector3(0.28, 1.20, 0.26), "hrp": Vector3(-1, 0.2, 0.4), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.02, 0.98, 0.20), "rn": Vector3(0.05, -0.16, 0.98), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.28, 0.26), "fr": Vector3(-0.10, 0.36, -0.14), "flf": Vector3(0.05, -0.8, 0.65), "frf": Vector3(-0.2, -0.85, 0.4)}],
	[0.06, {"hip": Vector3(0.02, 1.03, 0.32), "rot": Vector3(16, 2, 0), "spine": Vector3(16, 14, 14), "head": Vector3(-24, -8, 0),
		"hr": Vector3(-0.02, 1.94, 0.70), "hl": Vector3(0.27, 1.14, 0.26), "hrp": Vector3(-1, -0.1, 0.4), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.16, 0.10, 0.98), "rn": Vector3(-0.88, -0.44, 0.18), "two": Vector2(0.27, 0),
		"fl": Vector3(0.10, 0.22, 0.38), "fr": Vector3(-0.12, 0.42, -0.24), "flf": Vector3(0.05, -0.6, 0.8), "frf": Vector3(-0.1, -0.9, 0.2)}],
	[0.17, {"hip": Vector3(0.02, 0.90, 0.43), "rot": Vector3(24, 14, 0), "spine": Vector3(30, 24, 4), "head": Vector3(-26, -20, 0),
		"hr": Vector3(0.24, 1.12, 0.92), "hl": Vector3(0.28, 1.10, 0.34), "hrp": Vector3(-1, 0.0, 0.3), "hlp": Vector3(1, -0.5, -0.5),
		"rk": Vector3(0.42, -0.78, 0.46), "rn": Vector3(-0.72, -0.60, -0.36), "two": Vector2(0.27, 0),
		"fl": Vector3(0.09, 0.10, 0.58), "fr": Vector3(-0.14, 0.44, -0.18), "flf": Vector3(0.05, -0.2, 1), "frf": Vector3(-0.05, -0.95, 0.1)}],
	[0.32, {"hip": Vector3(0.03, 0.80, 0.52), "rot": Vector3(24, 22, 0), "spine": Vector3(32, 28, 0), "head": Vector3(-30, -24, 0),
		"hr": Vector3(0.40, 0.86, 0.66), "hl": Vector3(0.30, 1.10, 0.52), "hrp": Vector3(-0.8, 0.4, 0.5), "hlp": Vector3(1, -0.4, -0.6),
		"rk": Vector3(0.40, -0.52, -0.75), "rn": Vector3(-0.45, -0.85, 0.35), "two": Vector2(0.27, 0),
		"fl": Vector3(0.09, 0.085, 0.60), "fr": Vector3(-0.16, 0.38, 0.0), "flf": Vector3(0.08, 0, 1), "frf": Vector3(-0.02, -0.85, 0.4)}],
	[0.55, {"hip": Vector3(0.0, 0.80, 0.56), "rot": Vector3(9, 8, 0), "spine": Vector3(23, 10, 0), "head": Vector3(-18, -10, 0),
		"hr": Vector3(0.12, 0.96, 0.88), "hl": Vector3(0.26, 1.14, 0.90), "hrp": Vector3(-0.9, -0.5, 0.2), "hlp": Vector3(1, -0.7, -0.2),
		"rk": Vector3(0.80, 0.42, 0.40), "rn": Vector3(0.30, -0.90, 0.10), "two": Vector2(0.27, 0.6),
		"fl": Vector3(0.20, 0.085, 0.60), "fr": Vector3(-0.24, 0.12, 0.54), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, -0.1, 1)}],
	[0.85, {"hip": Vector3(0, 0.815, 0.54), "rot": Vector3(4, 0, 0), "spine": Vector3(21, 0, 0), "head": Vector3(-14, 0, 0),
		"hr": Vector3(-0.05, 0.98, 0.93), "hl": Vector3(0.16, 1.16, 1.0), "hrp": Vector3(-1, -0.9, -0.2), "hlp": Vector3(1, -0.7, -0.1),
		"rk": Vector3(0.50, 0.62, 0.52), "rn": Vector3(0.72, -0.10, -0.60), "two": Vector2(0.27, 1),
		"fl": Vector3(0.27, 0.085, 0.59), "fr": Vector3(-0.27, 0.085, 0.56), "flf": Vector3(0.22, 0, 1), "frf": Vector3(-0.22, 0, 1)}],
]

## Smash: de lado, a mão esquerda aponta a bola, raquete já armada, e a mesma chicotada do saque com menos salto.
const SMASH := [
	[-0.95, PRONTO],
	[-0.62, {"hip": Vector3(-0.03, 0.84, -0.04), "rot": Vector3(0, -48, 0), "spine": Vector3(4, -18, 2), "head": Vector3(-22, 50, 0),
		"hr": Vector3(-0.42, 1.34, -0.04), "hl": Vector3(0.0, 1.60, 0.46), "hrp": Vector3(-0.9, -0.3, -0.8), "hlp": Vector3(0.8, -0.8, 0.0),
		"rk": Vector3(0.05, 0.94, 0.30), "rn": Vector3(-0.45, -0.24, 0.85), "two": Vector2(0.27, 0),
		"fl": Vector3(0.14, 0.085, 0.24), "fr": Vector3(-0.22, 0.085, -0.18), "flf": Vector3(-0.3, 0, 1), "frf": Vector3(-0.9, 0, 0.4)}],
	[-0.30, {"hip": Vector3(-0.02, 0.80, -0.02), "rot": Vector3(-4, -58, 0), "spine": Vector3(-10, -14, 6), "head": Vector3(-34, 54, 0),
		"hr": Vector3(-0.48, 1.50, -0.20), "hl": Vector3(0.10, 1.92, 0.36), "hrp": Vector3(-0.8, 0.0, -0.9), "hlp": Vector3(0.9, -0.5, -0.3),
		"rk": Vector3(0.10, 0.90, -0.20), "rn": Vector3(-0.84, -0.10, 0.10), "two": Vector2(0.27, 0),
		"fl": Vector3(0.13, 0.10, 0.24), "fr": Vector3(-0.22, 0.10, -0.16), "flf": Vector3(-0.3, -0.2, 1), "frf": Vector3(-0.9, -0.2, 0.4)}],
	[-0.12, {"hip": Vector3(0.02, 0.90, 0.02), "rot": Vector3(-2, -38, 0), "spine": Vector3(-8, -4, 12), "head": Vector3(-34, 30, 0),
		"hr": Vector3(-0.40, 1.64, -0.10), "hl": Vector3(0.28, 1.46, 0.28), "hrp": Vector3(-0.8, 0.6, -0.3), "hlp": Vector3(1, -0.7, -0.2),
		"rk": Vector3(0.22, -0.90, -0.36), "rn": Vector3(-0.94, -0.24, 0.05), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.13, 0.25), "fr": Vector3(-0.18, 0.14, -0.10), "flf": Vector3(-0.1, -0.6, 0.8), "frf": Vector3(-0.5, -0.6, 0.6)}],
	[-0.045, {"hip": Vector3(0.03, 0.97, 0.05), "rot": Vector3(3, -20, 0), "spine": Vector3(-1, 4, 15), "head": Vector3(-32, 12, 0),
		"hr": Vector3(-0.28, 1.92, 0.12), "hl": Vector3(0.30, 1.30, 0.24), "hrp": Vector3(-0.9, 0.5, 0.2), "hlp": Vector3(1, -0.6, -0.3),
		"rk": Vector3(-0.28, 0.02, -0.96), "rn": Vector3(-0.74, 0.62, 0.22), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.15, 0.26), "fr": Vector3(-0.17, 0.18, -0.10), "flf": Vector3(0.0, -0.7, 0.7), "frf": Vector3(-0.3, -0.7, 0.6)}],
	[0.0, {"hip": Vector3(0.03, 0.99, 0.08), "rot": Vector3(7, -8, 0), "spine": Vector3(5, 8, 16), "head": Vector3(-26, 0, 0),
		"hr": Vector3(-0.14, 2.09, 0.34), "hl": Vector3(0.28, 1.22, 0.24), "hrp": Vector3(-1, 0.2, 0.4), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.0, 0.96, 0.26), "rn": Vector3(0.05, -0.24, 0.96), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.15, 0.27), "fr": Vector3(-0.16, 0.20, -0.08), "flf": Vector3(0.05, -0.6, 0.8), "frf": Vector3(-0.2, -0.7, 0.6)}],
	[0.07, {"hip": Vector3(0.03, 0.95, 0.14), "rot": Vector3(13, 4, 0), "spine": Vector3(17, 14, 10), "head": Vector3(-22, -10, 0),
		"hr": Vector3(-0.02, 1.80, 0.62), "hl": Vector3(0.27, 1.16, 0.22), "hrp": Vector3(-1, -0.1, 0.4), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.16, 0.05, 0.98), "rn": Vector3(-0.88, -0.44, 0.18), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.10, 0.32), "fr": Vector3(-0.15, 0.22, -0.02), "flf": Vector3(0.05, -0.2, 1), "frf": Vector3(-0.1, -0.7, 0.6)}],
	[0.19, {"hip": Vector3(0.03, 0.85, 0.20), "rot": Vector3(17, 16, 0), "spine": Vector3(28, 22, 2), "head": Vector3(-20, -20, 0),
		"hr": Vector3(0.24, 1.04, 0.70), "hl": Vector3(0.28, 1.10, 0.24), "hrp": Vector3(-1, 0.0, 0.3), "hlp": Vector3(1, -0.5, -0.5),
		"rk": Vector3(0.42, -0.78, 0.46), "rn": Vector3(-0.72, -0.60, -0.36), "two": Vector2(0.27, 0),
		"fl": Vector3(0.12, 0.085, 0.36), "fr": Vector3(-0.15, 0.20, 0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0.0, -0.6, 0.8)}],
	[0.42, {"hip": Vector3(0.01, 0.82, 0.14), "rot": Vector3(10, 12, 0), "spine": Vector3(24, 14, 0), "head": Vector3(-14, -14, 0),
		"hr": Vector3(0.26, 0.92, 0.42), "hl": Vector3(0.26, 1.14, 0.34), "hrp": Vector3(-0.9, -0.2, 0.4), "hlp": Vector3(1, -0.6, -0.4),
		"rk": Vector3(0.90, 0.0, 0.10), "rn": Vector3(0.0, -1, 0.0), "two": Vector2(0.27, 0.4),
		"fl": Vector3(0.20, 0.085, 0.24), "fr": Vector3(-0.22, 0.10, 0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.1, -0.1, 1)}],
	[0.75, PRONTO],
]

const TODOS := {"direita": DIREITA, "esquerda": ESQUERDA, "cortada": CORTADA, "direita_cortada": DIREITA_CORTADA, "voleio_d": VOLEIO_D,
	"voleio_e": VOLEIO_E, "saque": SAQUE, "smash": SMASH}

static var _q := {}                 # nome -> giros da raquete em cada quadro-chave


## Quadros-chave do golpe n: os de tênis moram aqui, os de mesa, badminton e squash em `GolpeLeve`.
static func lista(n: String) -> Array:
	return TODOS[n] if TODOS.has(n) else GolpeLeve.todos()[n]


## Da palma ao centro da raquete com que se bate o golpe n.
static func haste(n: String) -> float:
	return L if TODOS.has(n) else float(GolpeLeve.HASTE[n.left(1)])


## Golpes por cima da cabeça: o corpo não se agacha nem inclina a raquete para achar a bola.
static func por_cima(n: String) -> bool:
	return n in ["saque", "smash", "b_alto", "b_smash", "s_alto"]


## Giro da raquete: X = dedos sem a diagonal, Y = do cabo à ponta, Z = para fora da palma.
static func giro(rk: Vector3, rn: Vector3) -> Quaternion:
	var y := rk.normalized()
	var z := (rn - y * rn.dot(y)).normalized()
	return Basis(y.cross(z), y, z).get_rotation_quaternion()


static func _giros(n: String) -> Array:
	if not _q.has(n):
		var o: Array[Quaternion] = []
		for k: Array in lista(n):
			var g := giro(k[1]["rk"], k[1]["rn"])
			if not o.is_empty() and o[-1].dot(g) < 0.0:
				g = -g
			o.append(g)
		_q[n] = o
	return _q[n]


static func inicio(n: String) -> float:
	return float(lista(n)[0][0])


static func fim(n: String) -> float:
	return float(lista(n)[-1][0])


## Marionete do golpe n no instante t, na escala de um atleta com o quadril em k * 0,95 m. "q" é o giro da raquete.
static func quadro(n: String, t: float, k := 1.0) -> Dictionary:
	var keys: Array = lista(n)
	t = clampf(t, float(keys[0][0]), float(keys[-1][0]))
	var r := Athlete.sample_keys(keys, t)
	var i := 0
	while i < keys.size() - 2 and t >= float(keys[i + 1][0]):
		i += 1
	var g := _giros(n)
	var t0 := float(keys[i][0])
	var t1 := float(keys[i + 1][0])
	var ia := maxi(i - 1, 0)
	var ib := mini(i + 2, keys.size() - 1)
	var u := clampf((t - t0) / (t1 - t0), 0.0, 1.0)
	r["q"] = (g[i] as Quaternion).spherical_cubic_interpolate_in_time(g[i + 1], g[ia], g[ib], u, t1 - t0,
		minf(float(keys[ia][0]) - t0, -1e-3), maxf(float(keys[ib][0]) - t0, t1 - t0 + 1e-3)).normalized()
	r.erase("rk")
	r.erase("rn")
	for c: String in ["hip", "hr", "hl", "fl", "fr"]:
		r[c] = (r[c] as Vector3) * k
	return r


## Acrescenta a marionete os alvos das duas mãos (palma, dedos) a partir do giro da raquete.
static func maos(r: Dictionary) -> void:
	var B := Basis(r["q"] as Quaternion)
	var c := B.y
	var n := B.z
	var f0 := n.cross(c)
	r["hrn"] = n
	r["hrf"] = c * sin(PEGA) + f0 * cos(PEGA)
	var tw: Vector2 = r["two"]
	var w := clampf(tw.y, 0.0, 1.0)
	if w > 0.001:
		# a esquerda segura a raquete por baixo: palma para o lado oposto ao da direita
		var e := (r["hr"] as Vector3) + c * tw.x
		r["hl"] = (r["hl"] as Vector3).lerp(e, smoothstep(0.0, 1.0, w))
		var m := -n
		if tw.x > 0.18:
			# no colo a mão é só apoio: os dedos por baixo, na direção do antebraço
			m = (-n + Vector3(0, 0.6, 0) - c * 0.6 * c.y).normalized()
		var f := c.cross(m)
		var g := 0.30 if tw.x < 0.18 else 0.75
		r["hlf"] = c * sin(g) + f * cos(g)
		r["hln"] = m
	r["w2"] = w


## Centro das cordas em relação ao atleta no instante t.
static func cordas(n: String, t: float, k := 1.0) -> Vector3:
	var r := quadro(n, t, k)
	return (r["hr"] as Vector3) + Basis(r["q"] as Quaternion).y * haste(n)


static var _ct := {}

## O mesmo no instante da batida: de onde o corpo precisa estar para acertar a bola.
static func contato(n: String, k := 1.0) -> Vector3:
	if not _ct.has(n):
		_ct[n] = cordas(n, 0.0)
	var c: Vector3 = _ct[n]
	return c * k + Basis(giro_batida(n)).y * haste(n) * (1.0 - k)


static func giro_batida(n: String) -> Quaternion:
	for i in lista(n).size():
		if absf(float(lista(n)[i][0])) < 1e-4:
			return _giros(n)[i]
	return Quaternion.IDENTITY


## Leva a batida até a bola. alvo: onde a bola estará no instante da batida (espaço do atleta). O joelho e o quadril pagam a
## diferença de altura, o tronco inclina para a bola longe, a ponta da raquete sobe ou desce e o braço cobre o resto.
static func ajusta(r: Dictionary, n: String, t: float, alvo: Vector3, k := 1.0) -> void:
	var alto := por_cima(n)
	var w := smoothstep(-0.46, -0.05, t) * (1.0 - smoothstep(0.03, 0.27, t))
	if w <= 0.0:
		return
	var g0 := giro_batida(n)
	var c0 := Basis(g0).y
	var d := alvo - contato(n, k)
	d = d.limit_length(1.3)
	var incl := 0.0
	if not alto:
		incl = clampf(d.y * 0.62, -0.42, 0.50)
		var eixo := c0.cross(Vector3.UP)
		if eixo.length() > 0.1:
			var gi := Quaternion(eixo.normalized(), incl)
			r["q"] = Quaternion.IDENTITY.slerp(gi, w) * (r["q"] as Quaternion)
			d -= (Basis(gi) * c0 - c0) * haste(n)
	var h := Vector3(clampf(d.x * 0.42, -0.40, 0.40), clampf(d.y * 0.62, -0.34 if not alto else -0.10, 0.045 if not alto else 0.12), clampf(d.z * 0.45, -0.14, 0.34))
	if not alto:
		# Na devolução baixa e aberta o peso passa ao joelho do lado
		# da bola. Aproxima a mão sem alongar o braço ou mover as cordas.
		var low := 1.0 - smoothstep(0.25 * k, 0.60 * k, alvo.y)
		var wide := smoothstep(0.55 * k, 0.98 * k, absf(alvo.x))
		h += Vector3(signf(alvo.x) * 0.085, -0.025, 0.0) * (low * wide * k)
	r["hip"] = (r["hip"] as Vector3) + h * w
	r["spine"] = (r["spine"] as Vector3) + Vector3(clampf(-d.y * 34.0, -5.0, 22.0), 0, clampf(-d.x * 24.0, -15.0, 15.0)) * w
	r["hr"] = (r["hr"] as Vector3) + d * w
	r["hl"] = (r["hl"] as Vector3) + Vector3(h.x, d.y * 0.35, h.z) * w
	# bola longe: o pé daquele lado abre junto
	var lado := "fr" if d.x < 0.0 else "fl"
	if absf(d.x) > 0.18:
		r[lado] = (r[lado] as Vector3) + Vector3(clampf(d.x * 0.62, -0.5, 0.5), 0, 0) * smoothstep(-0.34, -0.12, t) * (1.0 - smoothstep(0.10, 0.45, t))
