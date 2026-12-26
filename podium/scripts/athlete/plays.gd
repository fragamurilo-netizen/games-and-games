class_name Plays
extends RefCounted
## Quadros-chave de jogadas com bola: vôlei, defesas de goleiro, entradas e arremessos altos.
## O contato com a bola acontece em t = 0.35 (quando houver).

const DIG := [
	[0.0, {"hip": Vector3(0, 0.72, -0.06), "spine": Vector3(34, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.18, 0.74, 0.44), "hr": Vector3(-0.18, 0.74, 0.44), "hlf": Vector3(0, -0.4, 1), "hrf": Vector3(0, -0.4, 1), "hln": Vector3(-1, 0.3, 0), "hrn": Vector3(1, 0.3, 0), "fl": Vector3(0.30, 0.085, 0.12), "fr": Vector3(-0.30, 0.085, -0.10), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.58, -0.08), "spine": Vector3(40, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.035, 0.46, 0.56), "hr": Vector3(-0.035, 0.46, 0.56), "hlf": Vector3(0, -0.6, 1), "hrf": Vector3(0, -0.6, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.32, 0.085, 0.16), "fr": Vector3(-0.32, 0.085, -0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.66, -0.02), "spine": Vector3(32, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.035, 0.66, 0.62), "hr": Vector3(-0.035, 0.66, 0.62), "hlf": Vector3(0, -0.3, 1), "hrf": Vector3(0, -0.3, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.32, 0.085, 0.16), "fr": Vector3(-0.32, 0.085, -0.12), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.80, 0.04), "spine": Vector3(20, 0, 0), "head": Vector3(-28, 0, 0), "hl": Vector3(0.035, 0.92, 0.62), "hr": Vector3(-0.035, 0.92, 0.62), "hlf": Vector3(0, 0.1, 1), "hrf": Vector3(0, 0.1, 1), "hln": Vector3(-1, 0.4, 0), "hrn": Vector3(1, 0.4, 0), "fl": Vector3(0.30, 0.085, 0.14), "fr": Vector3(-0.30, 0.10, -0.10), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.80, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.24, 0.96, 0.38), "hr": Vector3(-0.24, 0.96, 0.38), "hlf": Vector3(0, 0, 1), "hrf": Vector3(0, 0, 1), "hln": Vector3(-1, 0.2, 0), "hrn": Vector3(1, 0.2, 0), "fl": Vector3(0.26, 0.085, 0.06), "fr": Vector3(-0.26, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Mergulho para a frente (peixinho). Contato com a mão direita esticada.
const DIVE := [
	[0.0, {"hip": Vector3(0, 0.66, 0.05), "rot": Vector3(20, 0, 0), "spine": Vector3(34, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.18, 0.60, 0.60), "hr": Vector3(-0.18, 0.60, 0.60), "fl": Vector3(0.20, 0.085, 0.30), "fr": Vector3(-0.20, 0.085, -0.25), "flf": Vector3(0, 0, 1), "frf": Vector3(0, -0.4, 1)}],
	[0.20, {"hip": Vector3(0, 0.40, 0.35), "rot": Vector3(62, 0, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-46, 0, 0), "hl": Vector3(0.24, 0.30, 1.05), "hr": Vector3(-0.12, 0.30, 1.15), "fl": Vector3(0.18, 0.12, -0.15), "fr": Vector3(-0.18, 0.30, -0.45), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0)}],
	[0.35, {"hip": Vector3(0, 0.20, 0.55), "rot": Vector3(84, 0, 0), "spine": Vector3(-8, 0, 0), "head": Vector3(-52, 0, 0), "hl": Vector3(0.26, 0.08, 1.20), "hr": Vector3(-0.10, 0.14, 1.42), "fl": Vector3(0.14, 0.22, -0.30), "fr": Vector3(-0.16, 0.34, -0.32), "flf": Vector3(0, -0.2, -1), "frf": Vector3(0, 0.2, -1)}],
	[0.80, {"hip": Vector3(0, 0.13, 0.72), "rot": Vector3(88, 0, 0), "spine": Vector3(-14, 0, 0), "head": Vector3(-46, 0, 0), "hl": Vector3(0.36, 0.05, 1.30), "hr": Vector3(-0.30, 0.05, 1.42), "fl": Vector3(0.14, 0.10, -0.14), "fr": Vector3(-0.16, 0.12, -0.14), "flf": Vector3(0, -0.2, -1), "frf": Vector3(0, -0.2, -1)}],
	[1.25, {"hip": Vector3(0, 0.42, 0.62), "rot": Vector3(50, 0, 0), "spine": Vector3(20, 0, 0), "head": Vector3(-36, 0, 0), "hl": Vector3(0.24, 0.06, 1.10), "hr": Vector3(-0.24, 0.06, 1.10), "fl": Vector3(0.16, 0.085, 0.70), "fr": Vector3(-0.16, 0.12, -0.02), "flf": Vector3(0, 0, 1), "frf": Vector3(0, -1, 0.4)}],
	[1.6, {"hip": Vector3(0, 0.80, 0.60), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.26, 0.96, 0.90), "hr": Vector3(-0.26, 0.96, 0.90), "fl": Vector3(0.22, 0.085, 0.66), "fr": Vector3(-0.22, 0.085, 0.50), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const SET := [
	[0.0, {"hip": Vector3(0, 0.76, -0.02), "spine": Vector3(8, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.20, 1.45, 0.30), "hr": Vector3(-0.20, 1.45, 0.30), "hlf": Vector3(-0.3, 1, 0.1), "hrf": Vector3(0.3, 1, 0.1), "hln": Vector3(-0.5, 0.2, 0.8), "hrn": Vector3(0.5, 0.2, 0.8), "fl": Vector3(0.24, 0.085, 0.12), "fr": Vector3(-0.24, 0.085, -0.08), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.24, {"hip": Vector3(0, 0.68, -0.03), "spine": Vector3(2, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.13, 1.68, 0.20), "hr": Vector3(-0.13, 1.68, 0.20), "hlf": Vector3(-0.3, 1, -0.3), "hrf": Vector3(0.3, 1, -0.3), "hln": Vector3(-0.6, 0.5, 0.6), "hrn": Vector3(0.6, 0.5, 0.6), "fl": Vector3(0.24, 0.085, 0.12), "fr": Vector3(-0.24, 0.085, -0.08), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.82, 0.0), "spine": Vector3(0, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.13, 1.92, 0.22), "hr": Vector3(-0.13, 1.92, 0.22), "hlf": Vector3(-0.2, 1, -0.1), "hrf": Vector3(0.2, 1, -0.1), "hln": Vector3(-0.6, 0.5, 0.6), "hrn": Vector3(0.6, 0.5, 0.6), "fl": Vector3(0.20, 0.10, 0.10), "fr": Vector3(-0.20, 0.10, -0.06), "flf": Vector3(0.1, -0.2, 1), "frf": Vector3(-0.2, -0.2, 1)}],
	[0.50, {"hip": Vector3(0, 0.94, 0.04), "spine": Vector3(-2, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.18, 2.10, 0.28), "hr": Vector3(-0.18, 2.10, 0.28), "hlf": Vector3(0.1, 1, 0.3), "hrf": Vector3(-0.1, 1, 0.3), "hln": Vector3(-0.2, -0.3, 1), "hrn": Vector3(0.2, -0.3, 1), "fl": Vector3(0.20, 0.13, 0.10), "fr": Vector3(-0.20, 0.13, -0.06), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.2, -0.5, 1)}],
	[0.85, {"hip": Vector3(0, 0.86, 0), "spine": Vector3(12, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 1.05, 0.34), "hr": Vector3(-0.26, 1.05, 0.34), "hlf": Vector3(0, 0.2, 1), "hrf": Vector3(0, 0.2, 1), "hln": Vector3(-1, 0, 0), "hrn": Vector3(1, 0, 0), "fl": Vector3(0.22, 0.085, 0.06), "fr": Vector3(-0.22, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Cortada no ar.
const SPIKE := [
	[0.0, {"hip": Vector3(0, 0.80, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.34, 0.80, -0.30), "hr": Vector3(-0.34, 0.80, -0.30), "hrf": Vector3(0, -1, 0), "hrn": Vector3(1, 0, 0), "fl": Vector3(0.14, 0.085, 0.16), "fr": Vector3(-0.16, 0.085, -0.10), "flf": Vector3(-0.2, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.20, {"hip": Vector3(0, 0.98, 0), "rot": Vector3(-8, -30, 0), "spine": Vector3(-20, -26, 0), "head": Vector3(-12, 44, 0), "hl": Vector3(0.18, 1.98, 0.34), "hr": Vector3(-0.42, 1.72, -0.22), "hrp": Vector3(-1, 0.3, -0.5), "hrf": Vector3(0.1, 0.6, -0.8), "hrn": Vector3(0.3, 0.8, 0.5), "fl": Vector3(0.12, 0.26, -0.22), "fr": Vector3(-0.16, 0.44, -0.40), "flf": Vector3(0, -1, 0.1), "frf": Vector3(0, -1, -0.5)}],
	[0.35, {"hip": Vector3(0, 0.98, 0), "rot": Vector3(4, 0, 0), "spine": Vector3(6, 6, 6), "head": Vector3(-12, 0, 0), "hl": Vector3(0.26, 1.24, 0.24), "hr": Vector3(-0.16, 2.06, 0.26), "hrp": Vector3(-1, 0.2, 0.2), "hrf": Vector3(0, 1, 0.25), "hrn": Vector3(0, -0.3, 1), "fl": Vector3(0.12, 0.20, 0.0), "fr": Vector3(-0.16, 0.26, -0.12), "flf": Vector3(0, -1, 0.4), "frf": Vector3(0, -1, 0.2)}],
	[0.52, {"hip": Vector3(0, 0.95, 0), "rot": Vector3(10, 22, 0), "spine": Vector3(38, 14, 0), "head": Vector3(-20, -18, 0), "hl": Vector3(0.28, 1.00, 0.10), "hr": Vector3(0.10, 0.92, 0.52), "hrf": Vector3(0.2, -0.8, 0.5), "hrn": Vector3(0.3, -0.4, -0.8), "fl": Vector3(0.14, 0.12, 0.16), "fr": Vector3(-0.16, 0.12, 0.08), "flf": Vector3(0, -0.6, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.90, {"hip": Vector3(0, 0.74, 0), "spine": Vector3(28, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.28, 0.96, 0.32), "hr": Vector3(-0.26, 0.92, 0.34), "hrf": Vector3(0, 0, 1), "hrn": Vector3(1, 0, 0), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.20, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
const BLOCK := [
	[0.0, {"hip": Vector3(0, 0.72, -0.02), "spine": Vector3(16, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.28, 1.36, 0.26), "hr": Vector3(-0.28, 1.36, 0.26), "hlf": Vector3(0, 1, 0.1), "hrf": Vector3(0, 1, 0.1), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.18, 0.085, 0.04), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.30, {"hip": Vector3(0, 0.98, 0), "spine": Vector3(6, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.18, 2.18, 0.26), "hr": Vector3(-0.18, 2.18, 0.26), "hlf": Vector3(0, 1, 0.3), "hrf": Vector3(0, 1, 0.3), "hln": Vector3(0, -0.3, 1), "hrn": Vector3(0, -0.3, 1), "fl": Vector3(0.12, 0.12, -0.06), "fr": Vector3(-0.12, 0.12, -0.08), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.55, {"hip": Vector3(0, 0.98, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.18, 2.14, 0.32), "hr": Vector3(-0.18, 2.14, 0.32), "hlf": Vector3(0, 1, 0.4), "hrf": Vector3(0, 1, 0.4), "hln": Vector3(0, -0.4, 1), "hrn": Vector3(0, -0.4, 1), "fl": Vector3(0.12, 0.12, 0.02), "fr": Vector3(-0.12, 0.12, 0.0), "flf": Vector3(0, -1, 0.5), "frf": Vector3(0, -1, 0.5)}],
	[0.85, {"hip": Vector3(0, 0.76, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.28, 1.40, 0.28), "hr": Vector3(-0.28, 1.40, 0.28), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.2), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.18, 0.085, 0.04), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]


# ------------------------------------------------------------------ pé (futebol): contato em t = 0.35
# Destro, bola à frente (z ~ 0.5). O pé de apoio (esquerdo) planta ao lado da bola, a perna de chute arma atrás com o
# joelho dobrado, o quadril abre para a direita e volta girando; o braço esquerdo abre para equilibrar e o direito
# cruza na frente; depois do contato a perna segue para cima e para a frente e o corpo pousa sobre ela.
const KICK := [
	[0.0, {"hip": Vector3(0.02, 0.86, -0.04), "rot": Vector3(4, -8, 0), "spine": Vector3(10, -6, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.38, 1.05, 0.24), "hr": Vector3(-0.30, 0.98, -0.04), "fl": Vector3(0.18, 0.22, 0.20), "fr": Vector3(-0.14, 0.085, -0.28), "flf": Vector3(0.1, -0.3, 1), "frf": Vector3(-0.1, -0.2, 1), "flp": Vector3(0, 0.3, 1)}],
	[0.18, {"hip": Vector3(0.05, 0.83, 0.14), "rot": Vector3(-4, -20, -8), "spine": Vector3(4, 14, 0), "head": Vector3(-26, -6, 0), "hl": Vector3(0.62, 1.28, 0.16), "hr": Vector3(-0.36, 1.00, 0.24), "fl": Vector3(0.25, 0.085, 0.42), "fr": Vector3(-0.15, 0.30, -0.30), "flf": Vector3(0.15, 0, 1), "frf": Vector3(0, -1, -0.3), "frp": Vector3(0, 0.2, 1)}],
	[0.27, {"hip": Vector3(0.06, 0.82, 0.20), "rot": Vector3(-2, -26, -10), "spine": Vector3(2, 22, 0), "head": Vector3(-28, -10, 0), "hl": Vector3(0.66, 1.30, 0.14), "hr": Vector3(-0.38, 1.02, 0.34), "fl": Vector3(0.25, 0.085, 0.42), "fr": Vector3(-0.12, 0.50, -0.30), "flf": Vector3(0.15, 0, 1), "frf": Vector3(0, -1, -0.5), "frp": Vector3(0, 0.3, 1)}],
	[0.35, {"hip": Vector3(0.05, 0.85, 0.27), "rot": Vector3(6, 10, -8), "spine": Vector3(12, -6, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.62, 1.18, 0.34), "hr": Vector3(-0.22, 0.96, 0.44), "fl": Vector3(0.25, 0.085, 0.42), "fr": Vector3(-0.05, 0.13, 0.54), "flf": Vector3(0.15, 0, 1), "frf": Vector3(0, -0.6, 1), "frp": Vector3(0, 0.6, 1)}],
	[0.48, {"hip": Vector3(0.04, 0.90, 0.30), "rot": Vector3(-10, 24, -4), "spine": Vector3(2, -14, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.54, 1.10, 0.36), "hr": Vector3(-0.10, 1.10, 0.46), "fl": Vector3(0.25, 0.12, 0.42), "fr": Vector3(0.08, 0.80, 1.14), "flf": Vector3(0.15, -0.5, 1), "frf": Vector3(0, 0.5, 1), "frp": Vector3(0, 1, 0.1)}],
	[0.66, {"hip": Vector3(0.0, 0.86, 0.36), "rot": Vector3(4, 14, 0), "spine": Vector3(12, -6, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.38, 1.00, 0.36), "hr": Vector3(-0.24, 0.98, 0.42), "fl": Vector3(0.24, 0.12, 0.40), "fr": Vector3(-0.08, 0.085, 0.66), "flf": Vector3(0.1, -0.5, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.85, {"hip": Vector3(0, 0.85, 0.30), "rot": Vector3(2, 0, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 0.98, 0.42), "hr": Vector3(-0.26, 0.98, 0.42), "fl": Vector3(0.24, 0.085, 0.32), "fr": Vector3(-0.16, 0.085, 0.58), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Passe com a parte de dentro do pé: o pé de chute vira para fora (dedos para a direita) e empurra a bola
## com o joelho aberto; o corpo fica por cima da bola e o balanço é curto.
const PASS_IN := [
	[0.0, {"hip": Vector3(0.0, 0.86, 0.0), "rot": Vector3(4, -4, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.36, 1.02, 0.22), "hr": Vector3(-0.32, 0.98, 0.0), "fl": Vector3(0.20, 0.20, 0.20), "fr": Vector3(-0.15, 0.085, -0.16), "flf": Vector3(0.1, -0.3, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.2, {"hip": Vector3(0.04, 0.84, 0.14), "rot": Vector3(2, -10, -6), "spine": Vector3(16, 6, 0), "head": Vector3(-28, 0, 0), "hl": Vector3(0.48, 1.12, 0.20), "hr": Vector3(-0.38, 1.00, 0.10), "fl": Vector3(0.27, 0.085, 0.30), "fr": Vector3(-0.24, 0.20, -0.16), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-1, -0.2, 0.2), "frp": Vector3(-1, 0.3, 0.4)}],
	[0.35, {"hip": Vector3(0.04, 0.85, 0.20), "rot": Vector3(4, 4, -6), "spine": Vector3(18, -2, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.46, 1.08, 0.28), "hr": Vector3(-0.34, 0.98, 0.24), "fl": Vector3(0.27, 0.085, 0.30), "fr": Vector3(-0.06, 0.12, 0.42), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-1, 0, 0.2), "frp": Vector3(-1, 0.4, 0.4)}],
	[0.5, {"hip": Vector3(0.03, 0.86, 0.24), "rot": Vector3(2, 10, -4), "spine": Vector3(14, -6, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.40, 1.02, 0.30), "hr": Vector3(-0.28, 1.00, 0.32), "fl": Vector3(0.27, 0.10, 0.30), "fr": Vector3(-0.02, 0.22, 0.64), "flf": Vector3(0.2, -0.3, 1), "frf": Vector3(-0.8, 0.1, 0.6), "frp": Vector3(-1, 0.4, 0.4)}],
	[0.66, {"hip": Vector3(0.0, 0.85, 0.24), "rot": Vector3(2, 2, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.30, 0.98, 0.36), "hr": Vector3(-0.28, 0.98, 0.36), "fl": Vector3(0.24, 0.085, 0.24), "fr": Vector3(-0.14, 0.085, 0.50), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]

# ------------------------------------------------------------------ handebol: soltura em t = 0.35
## Arremesso em suspensão: sai do pé esquerdo, o joelho direito sobe, a bola vai alta atrás da cabeça com o cotovelo
## acima do ombro e o tronco girado para trás; o tronco volta girando, o braço estica alto à frente e cruza o corpo
## depois da soltura; cai primeiro no pé de impulsão.
const HAND_SHOT := [
	[0.0, {"hip": Vector3(0, 0.80, 0), "rot": Vector3(4, -10, 0), "spine": Vector3(16, -10, 0), "head": Vector3(-10, 10, 0), "hl": Vector3(0.26, 1.18, 0.34), "hr": Vector3(-0.32, 1.38, 0.02), "hrp": Vector3(-1, 0.2, -0.2), "fl": Vector3(0.12, 0.085, 0.12), "fr": Vector3(-0.14, 0.20, -0.16), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, -0.8, 0.4)}],
	[0.12, {"hip": Vector3(0, 0.95, 0), "rot": Vector3(-2, -28, 0), "spine": Vector3(-6, -24, 0), "head": Vector3(-8, 40, 0), "hl": Vector3(0.40, 1.46, 0.42), "hr": Vector3(-0.42, 1.84, -0.34), "hrp": Vector3(-1, 0.4, -0.3), "hrf": Vector3(0, 1, -0.2), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.12, 0.26, -0.18), "fr": Vector3(-0.16, 0.56, 0.24), "flf": Vector3(0, -0.8, 0.5), "frf": Vector3(0, -0.6, 1), "frp": Vector3(0, 0.3, 1)}],
	[0.26, {"hip": Vector3(0, 0.96, 0), "rot": Vector3(-2, -34, 0), "spine": Vector3(-12, -30, 4), "head": Vector3(-8, 48, 0), "hl": Vector3(0.42, 1.50, 0.40), "hr": Vector3(-0.40, 1.90, -0.44), "hrp": Vector3(-1, 0.4, -0.2), "hrf": Vector3(0, 1, -0.4), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.12, 0.30, -0.16), "fr": Vector3(-0.16, 0.50, 0.22), "flf": Vector3(0, -0.8, 0.5), "frf": Vector3(0, -0.6, 1), "frp": Vector3(0, 0.3, 1)}],
	[0.35, {"hip": Vector3(0, 0.96, 0), "rot": Vector3(6, 6, 0), "spine": Vector3(14, 8, 0), "head": Vector3(-6, -10, 0), "hl": Vector3(0.30, 1.08, 0.14), "hr": Vector3(-0.20, 2.04, 0.36), "hrp": Vector3(-1, 0.3, 0.3), "hrf": Vector3(0, 0.6, 1), "hrn": Vector3(0, -1, 0.3), "fl": Vector3(0.12, 0.30, -0.10), "fr": Vector3(-0.16, 0.42, 0.18), "flf": Vector3(0, -0.8, 0.5), "frf": Vector3(0, -0.6, 1)}],
	[0.5, {"hip": Vector3(0, 0.93, 0.02), "rot": Vector3(10, 18, 0), "spine": Vector3(28, 18, 0), "head": Vector3(-14, -16, 0), "hl": Vector3(0.30, 1.00, 0.04), "hr": Vector3(0.10, 1.02, 0.44), "hrp": Vector3(-0.6, -0.2, 0.6), "fl": Vector3(0.12, 0.20, 0.0), "fr": Vector3(-0.15, 0.34, 0.12), "flf": Vector3(0, -0.6, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.7, {"hip": Vector3(0, 0.78, 0.04), "rot": Vector3(8, 8, 0), "spine": Vector3(24, 8, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.34, 1.00, 0.24), "hr": Vector3(-0.20, 0.98, 0.36), "fl": Vector3(0.12, 0.085, 0.10), "fr": Vector3(-0.15, 0.20, -0.06), "flf": Vector3(0.1, 0, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.84, {"hip": Vector3(0, 0.82, 0.02), "rot": Vector3(4, 0, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 0.98, 0.32), "hr": Vector3(-0.26, 0.98, 0.32), "fl": Vector3(0.14, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Passe de ombro com uma mão: passo à frente com o pé esquerdo, bola armada ao lado da cabeça e braço que estica.
const HAND_PASS := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "rot": Vector3(2, -6, 0), "spine": Vector3(14, -6, 0), "head": Vector3(-10, 6, 0), "hl": Vector3(0.28, 1.12, 0.32), "hr": Vector3(-0.30, 1.22, 0.20), "fl": Vector3(0.14, 0.085, 0.14), "fr": Vector3(-0.16, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.16, {"hip": Vector3(0, 0.83, 0.04), "rot": Vector3(0, -20, 0), "spine": Vector3(6, -18, 0), "head": Vector3(-8, 26, 0), "hl": Vector3(0.36, 1.30, 0.40), "hr": Vector3(-0.38, 1.58, -0.18), "hrp": Vector3(-1, 0.2, -0.3), "fl": Vector3(0.14, 0.12, 0.30), "fr": Vector3(-0.16, 0.085, -0.14), "flf": Vector3(0.1, -0.2, 1), "frf": Vector3(-0.3, 0, 1)}],
	[0.35, {"hip": Vector3(0, 0.84, 0.10), "rot": Vector3(4, 10, 0), "spine": Vector3(14, 8, 0), "head": Vector3(-10, -6, 0), "hl": Vector3(0.30, 1.10, 0.24), "hr": Vector3(-0.18, 1.56, 0.52), "hrp": Vector3(-1, 0.2, 0.2), "hrf": Vector3(0, 0.3, 1), "hrn": Vector3(0, -0.6, 0.6), "fl": Vector3(0.14, 0.085, 0.32), "fr": Vector3(-0.16, 0.12, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, -0.5, 1)}],
	[0.5, {"hip": Vector3(0, 0.84, 0.12), "rot": Vector3(6, 14, 0), "spine": Vector3(20, 12, 0), "head": Vector3(-12, -8, 0), "hl": Vector3(0.30, 1.04, 0.22), "hr": Vector3(-0.04, 1.16, 0.52), "fl": Vector3(0.14, 0.085, 0.32), "fr": Vector3(-0.16, 0.13, -0.10), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, -0.5, 1)}],
	[0.66, {"hip": Vector3(0, 0.84, 0.08), "rot": Vector3(2, 2, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 1.00, 0.34), "hr": Vector3(-0.26, 1.00, 0.34), "fl": Vector3(0.16, 0.085, 0.28), "fr": Vector3(-0.18, 0.085, -0.04), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]


## Defesa do goleiro para o lado x (m, + é a esquerda dele) na altura y. Perto: passo lateral e mãos. Longe: impulsão
## da perna do lado da bola, corpo esticado em linha das mãos aos pés, girado de lado no ar, e queda de lado no chão
## (antebraço e quadril primeiro), com a bola puxada para o peito. Contato em t = 0.35, fim em 1.3.
static func dive(x: float, y: float, z := 0.30) -> Array:
	var sg := 1.0 if x >= 0.0 else -1.0
	var ax := absf(x)
	var k := smoothstep(0.7, 1.6, ax)
	var hy := clampf(y, 0.12, 2.50)
	var hnd := Vector3(x, hy, z)
	var near := "fl" if sg > 0 else "fr"
	var far := "fr" if sg > 0 else "fl"
	var nh := "hl" if sg > 0 else "hr"
	var fh := "hr" if sg > 0 else "hl"
	var rest := {"hip": Vector3(0, 0.74, -0.02), "spine": Vector3(24, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.40, 0.95, 0.34), "hr": Vector3(-0.40, 0.95, 0.34), "fl": Vector3(0.26, 0.085, 0.04), "fr": Vector3(-0.26, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}
	# impulsão: o peso desce sobre a perna do lado da bola, que dá um passo para fora
	var push := {"hip": Vector3(sg * 0.16, 0.64, 0.02), "rot": Vector3(4, 0, sg * 10.0), "spine": Vector3(18, 0, sg * 6.0), "head": Vector3(-10, 0, -sg * 6.0),
		"hl": Vector3(0.40 + sg * 0.15, 1.05 + 0.25 * k, 0.32), "hr": Vector3(-0.40 + sg * 0.15, 1.05 + 0.25 * k, 0.32), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}
	push[near] = Vector3(sg * 0.48, 0.085, 0.06)
	push[far] = Vector3(-sg * 0.20, 0.085, -0.02)
	# no ar: o corpo em linha, das mãos ao pé de trás
	var body_l := 0.98
	var up := clampf((hy - 0.2) / 1.9, 0.0, 1.0)
	var elev := lerpf(8.0, 52.0, up)
	var dir := Vector3(sg * cos(deg_to_rad(elev)), sin(deg_to_rad(elev)), 0.0)
	var hip_d := hnd - dir * body_l
	hip_d.y = maxf(hip_d.y, 0.42)
	hip_d.z = 0.10
	var fly_d := {"hip": hip_d, "rot": Vector3(6, 0, sg * (90.0 - elev)), "spine": Vector3(2, 0, sg * 6.0), "head": Vector3(-4, 0, sg * 8.0), "livre": true}
	fly_d[nh] = hnd + Vector3(0, 0.05, 0)
	fly_d[fh] = hnd + Vector3(-sg * 0.10, -0.10, 0.04)
	fly_d[far] = hip_d - dir * 0.88 + Vector3(0, 0.04, -0.06)
	fly_d[near] = hip_d - dir * 0.74 + Vector3(0, 0.26, 0.10)
	fly_d[far + "f"] = Vector3(-sg * 0.4, -0.3, 1)
	fly_d[near + "f"] = Vector3(-sg * 0.2, -0.2, 1)
	fly_d[near + "p"] = Vector3(0, 0.3, 1)
	# No centro, abaixa o quadril e cobre o chão com as mãos.
	# Para bolas acima da cabeça, estende as pernas e salta verticalmente.
	var low := 1.0 - smoothstep(0.22, 0.90, hy)
	var high := smoothstep(1.4, 2.0, hy)
	var lean := clampf(x / 0.72, -1.0, 1.0)
	var jump := maxf(hy - 1.93 + absf(lean) * 0.08, 0.0)
	var shift := clampf(x * 0.53, -0.46, 0.46)
	var fly_s := {"hip": Vector3(shift, 0.74 - 0.33 * low + 0.19 * high + jump, 0.04 - 0.09 * low),
		"rot": Vector3(4, 0, lean * 9.0), "spine": Vector3(16 + 36 * low - 19 * high, 0, lean * 8.0),
		"head": Vector3(-16 - 18 * low - 4 * high, 0, -lean * 6.0)}
	fly_s["hl"] = hnd + Vector3(0.093, 0, 0.025 * low)
	fly_s["hr"] = hnd + Vector3(-0.093, 0, 0.025 * low)
	fly_s[near] = Vector3(sg * (0.26 + minf(ax * 0.45, 0.36)), 0.085 + jump, 0.06)
	fly_s[far] = Vector3(-sg * 0.21 + shift * high, 0.085 + jump, -0.12 * low)
	fly_s["flf"] = Vector3(0.22 + lean * 0.25, -jump, 1)
	fly_s["frf"] = Vector3(-0.22 + lean * 0.25, -jump, 1)
	var fly := Moves.mix(fly_s, fly_d, k)
	fly["livre"] = k > 0.3 or jump > 0.0
	# Luvas abertas de frente para o chute. Abaixo da cintura as pontas
	# dos dedos descem ao chão. No mergulho acompanham a linha do corpo.
	for side: float in [-1, 1]:
		var hand := "hl" if side > 0 else "hr"
		var fingers := Vector3(lean * 0.42, lerpf(-1.0, 1.0, smoothstep(0.72, 1.13, hy)), 0.28)
		fly[hand + "f"] = fingers.lerp(dir, k)
		fly[hand + "n"] = Vector3(-side * 0.36, 0.0, 1.0)
	# queda de lado: antebraço de baixo e quadril tocam primeiro, o corpo deitado de lado e as pernas juntas
	var lx := hip_d.x + sg * 0.22
	var land_d := {"hip": Vector3(lx, 0.17, 0.12), "rot": Vector3(4, 0, sg * 86.0), "spine": Vector3(4, 0, sg * 4.0), "head": Vector3(-8, 0, sg * 16.0), "livre": true}
	land_d[nh] = Vector3(lx + sg * 0.95, 0.16, 0.36)
	land_d[fh] = Vector3(lx + sg * 0.82, 0.34, 0.30)
	land_d[far] = Vector3(lx - sg * 0.86, 0.14, 0.02)
	land_d[near] = Vector3(lx - sg * 0.80, 0.30, 0.16)
	land_d[near + "p"] = Vector3(0, 0.3, 1)
	land_d[far + "f"] = Vector3(-sg * 0.6, 0, 0.8)
	land_d[near + "f"] = Vector3(-sg * 0.6, 0, 0.8)
	# no chão: a bola vem para o peito e os joelhos dobram
	var hold_d := land_d.duplicate()
	hold_d["rot"] = Vector3(10, 0, sg * 80.0)
	hold_d["spine"] = Vector3(20, 0, sg * 6.0)
	hold_d[nh] = Vector3(lx + sg * 0.40, 0.30, 0.34)
	hold_d[fh] = Vector3(lx + sg * 0.30, 0.42, 0.30)
	hold_d[far] = Vector3(lx - sg * 0.62, 0.13, 0.26)
	hold_d[near] = Vector3(lx - sg * 0.56, 0.30, 0.34)
	var land_s := fly_s.duplicate()
	land_s["hip"] = Vector3(shift, 0.68 - 0.21 * low, 0.0)
	for foot: String in ["fl", "fr"]:
		land_s[foot] = (fly_s[foot] as Vector3) - Vector3.UP * jump
	land_s["hl"] = Vector3(shift + 0.13, 1.12 - 0.60 * low, 0.41)
	land_s["hr"] = Vector3(shift - 0.13, 1.12 - 0.60 * low, 0.41)
	var land := Moves.mix(land_s, land_d, k)
	var hold := Moves.mix(land_s, hold_d, k)
	land["livre"] = k > 0.3
	hold["livre"] = k > 0.3
	for key: Dictionary in [rest, push, fly, land, hold]:
		key["open_hands"] = 0.95
		key["hlp"] = Vector3(0.71, -0.60, -0.68)
		key["hrp"] = Vector3(-0.71, -0.60, -0.68)
		if key != fly:
			key["hlf"] = Vector3(-0.2, -0.15, 1)
			key["hrf"] = Vector3(0.2, -0.15, 1)
			key["hln"] = Vector3(-1, 0.30, 0.40)
			key["hrn"] = Vector3(1, 0.30, 0.40)
	return [[0.0, rest], [0.14, push], [0.35, fly], [0.62, land], [0.95, hold], [1.3, hold]]


## Rebote: braços que balançam de baixo para cima no impulso, as duas mãos altas na bola (contato em 0.30), a bola
## puxada para o queixo com os cotovelos abertos e queda com as pernas afastadas.
const REBOUND := [
	[0.0, {"hip": Vector3(0, 0.70, -0.04), "spine": Vector3(30, 0, 0), "head": Vector3(-30, 0, 0), "hl": Vector3(0.30, 0.78, -0.10), "hr": Vector3(-0.30, 0.78, -0.10), "fl": Vector3(0.22, 0.085, 0.04), "fr": Vector3(-0.22, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
	[0.16, {"hip": Vector3(0, 0.96, 0), "spine": Vector3(2, 0, 0), "head": Vector3(-36, 0, 0), "hl": Vector3(0.22, 1.90, 0.30), "hr": Vector3(-0.22, 1.90, 0.30), "fl": Vector3(0.16, 0.10, -0.04), "fr": Vector3(-0.16, 0.10, -0.06), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.30, {"hip": Vector3(0, 0.98, 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-34, 0, 0), "hl": Vector3(0.12, 2.22, 0.30), "hr": Vector3(-0.12, 2.22, 0.30), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.2), "hln": Vector3(-1, 0, 0.2), "hrn": Vector3(1, 0, 0.2), "fl": Vector3(0.14, 0.20, 0.02), "fr": Vector3(-0.14, 0.24, -0.02), "flf": Vector3(0, -1, 0.4), "frf": Vector3(0, -1, 0.4), "flp": Vector3(0.1, 0.2, 1), "frp": Vector3(-0.1, 0.2, 1)}],
	[0.44, {"hip": Vector3(0, 0.94, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.14, 1.52, 0.30), "hr": Vector3(-0.14, 1.52, 0.30), "hlp": Vector3(1, 0, -0.3), "hrp": Vector3(-1, 0, -0.3), "fl": Vector3(0.20, 0.22, 0.04), "fr": Vector3(-0.20, 0.24, 0.0), "flf": Vector3(0.2, -0.6, 1), "frf": Vector3(-0.2, -0.6, 1)}],
	[0.6, {"hip": Vector3(0, 0.70, -0.02), "spine": Vector3(26, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.14, 1.32, 0.32), "hr": Vector3(-0.14, 1.32, 0.32), "hlp": Vector3(1, 0, -0.3), "hrp": Vector3(-1, 0, -0.3), "fl": Vector3(0.30, 0.085, 0.06), "fr": Vector3(-0.30, 0.085, 0.0), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.3, 0, 1)}],
]
