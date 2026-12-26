class_name Basket
extends TeamSport
## Basquete 5x5 e 3x3. No 3x3 os dois times atacam a mesma cesta e quem recupera a bola precisa sair do arco.
## O arremesso é no tempo: segure {x} e solte na faixa verde. Perto da cesta vira bandeja ou enterrada.

const RULES := {
	"basquete": {"n": 5, "HL": 14.0, "HW": 7.5, "gw": 0.23, "gh": 3.05, "gd": 1.0, "bola": "basquete", "modo": "mao", "run": 5.0, "sprint": 7.0, "passe": 13.5, "chute": 9.0,
		"alcance": 8.2, "area": 0.0, "min": 40, "gk": 0.0, "R": 0.12, "corpo": "alto", "kit": "basquete", "defesa": 0.88, "craque": 1, "roubo": 0.22, "cam": [6.4, 10.0, 38.0]},
	"3x3": {"n": 3, "HL": 11.0, "HW": 7.5, "gw": 0.23, "gh": 3.05, "gd": 1.0, "bola": "basquete", "modo": "mao", "run": 5.0, "sprint": 7.0, "passe": 13.5, "chute": 9.0,
		"alcance": 8.2, "area": 0.0, "min": 10, "gk": 0.0, "R": 0.12, "corpo": "alto", "kit": "basquete", "defesa": 0.92, "craque": 0, "roubo": 0.22, "cam": [5.2, 8.5, 38.0]},
}
const FORMS := {
	"basquete": [[Vector2(0.0, 0.66), Vector2(-0.62, 0.72), Vector2(0.62, 0.72), Vector2(-0.90, 0.90), Vector2(0.34, 0.90)],
		[Vector2(0.0, 0.26), Vector2(-0.48, 0.20), Vector2(0.48, 0.20), Vector2(-0.30, 0.12), Vector2(0.22, 0.12)]],
	"3x3": [[Vector2(0.0, 0.18), Vector2(-0.74, 0.50), Vector2(0.70, 0.58)], [Vector2(0.0, 0.46), Vector2(-0.40, 0.62), Vector2(0.40, 0.66)]],
}
const RIM := 3.05
const RIM_R := 0.235               # raio do aro no centro do tubo
const TUBE := 0.014
## Desvio da mira (m) para cada chance de acerto, medido simulando 1500 arremessos por ponto com esta mesma física.
const AIM := [[1.0, 0.02], [0.9, 0.06], [0.79, 0.09], [0.65, 0.12], [0.48, 0.16], [0.36, 0.20], [0.25, 0.26], [0.19, 0.34], [0.12, 0.45], [0.03, 0.7]]
## Arremesso em suspensão (soltura em 0,62 s): joelhos dobram com a bola no peito, a bola sobe pela frente do rosto
## até acima da testa com o cotovelo embaixo dela, as pernas empurram e, no alto do salto, o braço estica e o punho
## quebra para baixo; a mão fica no alto até a queda. A mão esquerda só apoia do lado.
const JUMPER := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.14, 1.12, 0.30), "hr": Vector3(-0.10, 1.08, 0.32), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.70, -0.02), "spine": Vector3(26, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.13, 1.08, 0.30), "hr": Vector3(-0.09, 1.04, 0.30), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.40, {"hip": Vector3(0, 0.94, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.05, 1.62, 0.24), "hr": Vector3(-0.12, 1.56, 0.22), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.4, -1), "hrn": Vector3(0, 1, 0.2), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.10, 0.08), "fr": Vector3(-0.16, 0.10, -0.02), "flf": Vector3(0.1, -0.6, 1), "frf": Vector3(-0.1, -0.6, 1)}],
	[0.55, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(-2, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.04, 1.88, 0.16), "hr": Vector3(-0.12, 1.84, 0.14), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.3, -1), "hrn": Vector3(0, 1, 0.3), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.16, 0.02), "fr": Vector3(-0.14, 0.17, -0.04), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.62, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(0, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.10, 1.98, 0.16), "hr": Vector3(-0.10, 2.24, 0.40), "hrp": Vector3(-0.2, -0.2, 1), "hrf": Vector3(0, -0.6, 1), "hrn": Vector3(0, -1, 0.2), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.16, 0.16, 0.02), "fr": Vector3(-0.14, 0.17, -0.04), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.80, {"hip": Vector3(0, 0.95, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.14, 1.86, 0.18), "hr": Vector3(-0.10, 2.20, 0.42), "hrf": Vector3(0, -0.8, 0.8), "hrn": Vector3(0, -1, -0.2), "fl": Vector3(0.17, 0.12, 0.06), "fr": Vector3(-0.15, 0.12, 0.0), "flf": Vector3(0, -0.6, 1), "frf": Vector3(0, -0.6, 1)}],
	[0.92, {"hip": Vector3(0, 0.76, 0.0), "spine": Vector3(14, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.22, 1.40, 0.24), "hr": Vector3(-0.10, 1.80, 0.40), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.16, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.25, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 1.00, 0.32), "hr": Vector3(-0.26, 1.00, 0.32), "fl": Vector3(0.20, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Lance livre: o mesmo gesto sem o salto; sobe na ponta dos pés na soltura e segura a mão no alto.
const FREE_THROW := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(14, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.14, 1.10, 0.30), "hr": Vector3(-0.10, 1.06, 0.32), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.22, {"hip": Vector3(0, 0.72, -0.02), "spine": Vector3(22, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.13, 1.06, 0.30), "hr": Vector3(-0.09, 1.02, 0.30), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.42, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.04, 1.78, 0.16), "hr": Vector3(-0.12, 1.74, 0.14), "hrp": Vector3(-0.2, -0.3, 1), "hrf": Vector3(0, 0.3, -1), "hrn": Vector3(0, 1, 0.3), "hlf": Vector3(0, 1, 0), "hln": Vector3(-1, 0, 0), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.55, {"hip": Vector3(0, 0.90, 0.02), "spine": Vector3(2, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.10, 1.84, 0.16), "hr": Vector3(-0.10, 2.12, 0.42), "hrp": Vector3(-0.2, -0.2, 1), "hrf": Vector3(0, -0.6, 1), "hrn": Vector3(0, -1, 0.2), "fl": Vector3(0.17, 0.12, 0.10), "fr": Vector3(-0.15, 0.12, 0.0), "flf": Vector3(0.1, -0.7, 1), "frf": Vector3(-0.1, -0.7, 1)}],
	[0.85, {"hip": Vector3(0, 0.86, 0.02), "spine": Vector3(6, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.16, 1.70, 0.20), "hr": Vector3(-0.10, 2.08, 0.42), "hrf": Vector3(0, -0.8, 0.8), "hrn": Vector3(0, -1, -0.2), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[1.1, {"hip": Vector3(0, 0.84, 0.0), "spine": Vector3(12, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.24, 1.10, 0.30), "hr": Vector3(-0.14, 1.40, 0.38), "fl": Vector3(0.17, 0.085, 0.10), "fr": Vector3(-0.15, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
const CHEST := [
	[0.0, {"hip": Vector3(0, 0.84, 0), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.12, 1.24, 0.26), "hr": Vector3(-0.12, 1.24, 0.26), "fl": Vector3(0.16, 0.085, 0.14), "fr": Vector3(-0.16, 0.085, -0.12), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.17, {"hip": Vector3(0, 0.86, 0.08), "spine": Vector3(20, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.11, 1.30, 0.66), "hr": Vector3(-0.11, 1.30, 0.66), "fl": Vector3(0.16, 0.085, 0.26), "fr": Vector3(-0.16, 0.10, -0.14), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.4, 1)}],
	[0.48, {"hip": Vector3(0, 0.84, 0.04), "spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.28, 1.05, 0.34), "hr": Vector3(-0.28, 1.05, 0.34), "fl": Vector3(0.18, 0.085, 0.16), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, 0, 1)}],
]
## Bandeja (destro) com a passada de dois tempos: pé direito recolhe a bola, o esquerdo planta baixo e impulsiona,
## o joelho direito sobe alto, a bola vai na mão direita até o aro (soltura em 0,38 s) e a esquerda protege; cai nos dois pés.
const LAY := [
	[0.0, {"hip": Vector3(0, 0.82, 0.02), "spine": Vector3(14, 0, 0), "head": Vector3(-16, 0, 0), "hl": Vector3(0.14, 1.10, 0.32), "hr": Vector3(-0.12, 1.12, 0.34), "fl": Vector3(0.14, 0.20, -0.26), "fr": Vector3(-0.12, 0.085, 0.30), "flf": Vector3(0.1, -0.6, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.12, {"hip": Vector3(0, 0.76, 0.06), "spine": Vector3(18, 0, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.02, 1.10, 0.34), "hr": Vector3(-0.18, 1.06, 0.30), "fl": Vector3(0.12, 0.085, 0.32), "fr": Vector3(-0.12, 0.22, -0.22), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.7, 1)}],
	[0.22, {"hip": Vector3(0, 0.98, 0.06), "spine": Vector3(-2, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.10, 1.62, 0.34), "hr": Vector3(-0.14, 1.72, 0.36), "fl": Vector3(0.12, 0.06, 0.02), "fr": Vector3(-0.13, 0.56, 0.32), "flf": Vector3(0, -1, 0.4), "frf": Vector3(0, -0.6, 1), "frp": Vector3(-0.1, 0.4, 1)}],
	[0.38, {"hip": Vector3(0, 1.0, 0.04), "spine": Vector3(-4, -10, 0), "head": Vector3(-28, 0, 0), "hl": Vector3(0.34, 1.42, 0.30), "hr": Vector3(-0.10, 2.32, 0.36), "hrf": Vector3(0, 1, 0.3), "hrn": Vector3(0, 0, 1), "fl": Vector3(0.12, 0.10, -0.12), "fr": Vector3(-0.13, 0.48, 0.28), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -0.6, 1), "frp": Vector3(-0.1, 0.4, 1)}],
	[0.56, {"hip": Vector3(0, 0.98, 0.02), "spine": Vector3(4, -4, 0), "head": Vector3(-20, 0, 0), "hl": Vector3(0.32, 1.30, 0.28), "hr": Vector3(-0.14, 1.86, 0.38), "fl": Vector3(0.14, 0.14, 0.0), "fr": Vector3(-0.14, 0.24, 0.10), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}],
	[0.85, {"hip": Vector3(0, 0.78, 0), "spine": Vector3(18, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.34, 0.98, 0.28), "hr": Vector3(-0.32, 1.06, 0.34), "fl": Vector3(0.18, 0.085, 0.10), "fr": Vector3(-0.18, 0.085, 0.0), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.15, 0, 1)}],
]
## Enterrada com as duas mãos: penúltima passada baixa, recolhe a bola na cintura, sobe com os dois pés levando a
## bola atrás da cabeça, crava no aro em 0,40 s e fica pendurado no aro enquanto o corpo desce, solta e cai flexionado.
const DUNK := [
	[0.0, {"hip": Vector3(0, 0.76, 0), "spine": Vector3(22, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.16, 1.04, 0.34), "hr": Vector3(-0.16, 1.04, 0.34), "fl": Vector3(0.14, 0.20, -0.24), "fr": Vector3(-0.14, 0.085, 0.26), "flf": Vector3(0.1, -0.6, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.14, {"hip": Vector3(0, 0.68, 0.0), "spine": Vector3(30, 0, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.14, 0.92, 0.38), "hr": Vector3(-0.14, 0.92, 0.38), "fl": Vector3(0.17, 0.085, 0.16), "fr": Vector3(-0.17, 0.085, 0.10), "flf": Vector3(0.15, 0, 1), "frf": Vector3(-0.15, 0, 1)}],
	[0.27, {"hip": Vector3(0, 1.0, 0), "spine": Vector3(-12, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.12, 2.06, -0.04), "hr": Vector3(-0.12, 2.06, -0.04), "fl": Vector3(0.16, 0.40, -0.30), "fr": Vector3(-0.16, 0.44, -0.26), "flf": Vector3(0, -1, -0.2), "frf": Vector3(0, -1, -0.2)}],
	[0.40, {"hip": Vector3(0, 0.98, 0.02), "spine": Vector3(16, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.12, 2.12, 0.48), "hr": Vector3(-0.12, 2.12, 0.48), "hlf": Vector3(0, 0.3, 1), "hrf": Vector3(0, 0.3, 1), "fl": Vector3(0.18, 0.26, 0.10), "fr": Vector3(-0.18, 0.28, 0.14), "flf": Vector3(0, -1, 0.4), "frf": Vector3(0, -1, 0.4)}],
	[0.55, {"hip": Vector3(0, 0.98, 0.0), "spine": Vector3(4, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.12, 2.28, 0.48), "hr": Vector3(-0.12, 2.28, 0.48), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.2), "fl": Vector3(0.14, 0.10, 0.08), "fr": Vector3(-0.14, 0.10, 0.10), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.70, {"hip": Vector3(0, 0.98, -0.02), "spine": Vector3(0, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.12, 2.42, 0.46), "hr": Vector3(-0.12, 2.42, 0.46), "hlf": Vector3(0, 1, 0.1), "hrf": Vector3(0, 1, 0.1), "fl": Vector3(0.16, 0.30, -0.08), "fr": Vector3(-0.16, 0.30, -0.06), "flf": Vector3(0, -1, 0), "frf": Vector3(0, -1, 0)}],
	[0.80, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(10, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.30, 1.70, 0.36), "hr": Vector3(-0.30, 1.70, 0.36), "fl": Vector3(0.18, 0.12, 0.04), "fr": Vector3(-0.18, 0.12, 0.06), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}],
	[1.0, {"hip": Vector3(0, 0.72, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.42, 1.0, 0.30), "hr": Vector3(-0.42, 1.0, 0.30), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]
## Enterrada com uma mão (em velocidade): sai do pé esquerdo com o joelho direito alto, a bola sobe na direita e
## desce no aro em 0,40 s; o braço esquerdo abre para equilibrar; pendura com a direita um instante.
const DUNK1 := [
	[0.0, {"hip": Vector3(0, 0.80, 0.02), "spine": Vector3(16, 0, 0), "head": Vector3(-18, 0, 0), "hl": Vector3(0.14, 1.08, 0.32), "hr": Vector3(-0.14, 1.10, 0.34), "fl": Vector3(0.14, 0.20, -0.26), "fr": Vector3(-0.12, 0.085, 0.30), "flf": Vector3(0.1, -0.6, 1), "frf": Vector3(-0.1, 0, 1)}],
	[0.14, {"hip": Vector3(0, 0.72, 0.06), "spine": Vector3(22, 0, 0), "head": Vector3(-22, 0, 0), "hl": Vector3(0.06, 1.04, 0.34), "hr": Vector3(-0.20, 1.00, 0.30), "fl": Vector3(0.12, 0.085, 0.32), "fr": Vector3(-0.12, 0.22, -0.22), "flf": Vector3(0.1, 0, 1), "frf": Vector3(-0.1, -0.7, 1)}],
	[0.27, {"hip": Vector3(0, 1.0, 0.04), "spine": Vector3(-8, -6, 0), "head": Vector3(-24, 0, 0), "hl": Vector3(0.38, 1.50, 0.26), "hr": Vector3(-0.14, 2.20, 0.04), "fl": Vector3(0.12, 0.10, -0.16), "fr": Vector3(-0.13, 0.58, 0.30), "flf": Vector3(0, -1, 0.2), "frf": Vector3(0, -0.6, 1), "frp": Vector3(-0.1, 0.4, 1)}],
	[0.40, {"hip": Vector3(0, 1.0, 0.02), "spine": Vector3(10, -8, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.48, 1.46, 0.18), "hr": Vector3(-0.10, 2.14, 0.50), "hrf": Vector3(0, 0.2, 1), "fl": Vector3(0.12, 0.16, -0.10), "fr": Vector3(-0.14, 0.36, 0.20), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.5)}],
	[0.58, {"hip": Vector3(0, 0.98, 0.0), "spine": Vector3(2, -4, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.46, 1.40, 0.16), "hr": Vector3(-0.10, 2.34, 0.48), "hrf": Vector3(0, 1, 0.2), "fl": Vector3(0.14, 0.10, 0.02), "fr": Vector3(-0.14, 0.14, 0.08), "flf": Vector3(0, -1, 0.3), "frf": Vector3(0, -1, 0.3)}],
	[0.76, {"hip": Vector3(0, 0.96, 0.0), "spine": Vector3(10, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.40, 1.30, 0.22), "hr": Vector3(-0.22, 1.80, 0.40), "fl": Vector3(0.18, 0.12, 0.04), "fr": Vector3(-0.18, 0.12, 0.06), "flf": Vector3(0, -0.8, 0.6), "frf": Vector3(0, -0.8, 0.6)}],
	[1.0, {"hip": Vector3(0, 0.72, 0), "spine": Vector3(26, 0, 0), "head": Vector3(-12, 0, 0), "hl": Vector3(0.42, 1.0, 0.30), "hr": Vector3(-0.42, 1.0, 0.30), "fl": Vector3(0.24, 0.085, 0.10), "fr": Vector3(-0.24, 0.085, 0.0), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}],
]

var half := false                  # 3x3, meia quadra
var clear_need := false            # quem recuperou ainda não saiu do arco
var nets: Array = []
var lay := false
var ft := {}                       # lance livre: {s, m, n, k, t, fase}
var scr_t := 2.0                   # próximo corta-luz
var _bp1 := Vector3.ZERO
var hoops: Array = []              # [nó, lado]
var clocks: Array = []             # cestas (PropsJogo.hoop), para o relógio de posse em cima da tabela
## Jogadas chamadas com {l} + direção: {up} pick and roll, {left} isolamento, {right} corte pela linha de fundo,
## {down} abrir para o três. Os rivais chamam as mesmas.
const PLAYS := {"pick": "PICK AND ROLL", "iso": "ISOLAMENTO", "corte": "CORTE PELO FUNDO", "tres": "ABRIR PARA O TRÊS"}
var play: Array = [{}, {}]         # jogada em curso de cada time: {k, t, m}
var called: Array = [false, false] # já chamou nesta posse
var defz: Array = ["indiv", "indiv"]   # defesa de cada time: individual ou zona 2-3
var tf: Array = [0, 0]             # faltas coletivas cometidas no período (no 3x3, no jogo)
var tf_per := 0
var ot0: Array = [0, 0]            # placar no começo da prorrogação do 3x3
var scr_sw := -1.0                 # janela para o jogador trocar no corta-luz
var scr_d: Mover = null
var ftq := {}                      # lance livre de bônus a cobrar no próximo quadro
var refs_p: Array = []             # árbitros (três no 5x5, dois no 3x3), atletas de uniforme no fim de `ath`
var refs: Array = []               # [{a, st}]
var boards: Array = []             # placar da mesa
var faces: Array = []              # telão
var _sc_t := 0.0


func _rules() -> void:
	half = kind == "3x3"
	C = RULES[kind]
	F = FORMS[kind][0]
	D = FORMS[kind][1]
	has_gk = false
	charge_rate = 1.0 / 0.92
	stand_shot = true
	drib = 0.55
	zone = Vector2(0.64, 0.80)
	gold_txt = "PRORROGAÇÃO"
	sprint_l = false
	hint_on = "{dir} corre  ·  {a} passe  {x} segure e solte no verde  {y} por cima  {b} drible  {r} arranca  ·  {l}+{dir} jogada"
	hint_off = "{dir} corre  ·  {a} rouba  {x} toco  {b} troca de jogador  {r} arranca  ·  {l} zona ou individual"


func _extra() -> Array:
	if refs_p.is_empty():
		for i in (2 if str(ev["p"]["tipo"]) == "3x3" else 3):
			refs_p.append(PropsLutas.ref_person(int(rng.seed % 97) + i * 13))
	var o: Array = []
	for rp: Dictionary in refs_p:
		o.append([rp, "arbitro"])
	return o


func W(s: int, q: Vector2) -> Vector3:
	if half:
		return Vector3(q.x * HW, 0, _z3(q))
	return super.W(s, q)


## No 3x3 a quadra inteira fica entre z = -HL (fundo) e z = 0.
func _z3(q: Vector2) -> float:
	return -q.y * HL


func prog(s: int, p: Vector3) -> float:
	return clampf(-p.z / HL, 0.0, 1.0) if half else super.prog(s, p)


func dz(s: int) -> float:
	return -1.0 if half else super.dz(s)


func goal_of(s: int) -> Vector3:
	return Vector3(0, 0, dz(s) * (HL - 1.575))


func arc(p: Vector3, s: int) -> float:
	return Vector2(p.x, p.z - goal_of(s).z).length()


# ------------------------------------------------------------------ quadra

func _venue() -> void:
	if half:
		Stage.sky(self, "dia", 35.0)
		Stage.ground(self, "asfalto", Vector2(300, 300), Vector3(0, -0.05, 0))
		Stage.ground(self, "lona", Vector2(HW * 2 + 6, HL + 6), Vector3(0, 0, -HL / 2), {"col": Color("#e0603a"), "col2": Color("#d85a36")})
		Stage.ground(self, "lona", Vector2(HW * 2, HL), Vector3(0, 0.004, -HL / 2), {"col": Color("#2a4fa8"), "col2": Color("#274a9e")})
		var x := HW + 3.4
		Stage.stand(self, Vector3(x + 1, 0, -HL - 3.6), Vector3(-x - 1, 0, -HL - 3.6), 14, {"seed": 4})
		Stage.stand(self, Vector3(-x, 0, -HL - 3), Vector3(-x, 0, 8), 11, {"seed": 5})
		Stage.stand(self, Vector3(x, 0, 8), Vector3(x, 0, -HL - 3), 11, {"seed": 6})
		Stage.boards(self, Vector3(-x, 0, -HL - 3.5), Vector3(x, 0, -HL - 3.5), 0.9, 0)
		Stage.boards(self, Vector3(-x + 0.1, 0, 8), Vector3(-x + 0.1, 0, -HL - 3), 0.9, 1)
		Stage.boards(self, Vector3(x - 0.1, 0, -HL - 3), Vector3(x - 0.1, 0, 8), 0.9, 2)
		Stage.skyline(self, Vector3(0, 0, -190), 420)
		preload("res://scripts/venue/perimeter.gd").back(self,x,9.0,9)
	else:
		Stage.sky(self, "interno", 40.0)
		Stage.arena(self, HW + 4.0, HL + 4.0, 16, {"seat": Color("#7a3fd0"), "seat2": Color("#ff5a4e")})
		Stage.ground(self, "lona", Vector2(HW * 2 + 8, HL * 2 + 8), Vector3.ZERO, {"col": Color("#1c2c6a"), "col2": Color("#1b2a65")})
		Stage.ground(self, "madeira", Vector2(HW * 2, HL * 2), Vector3(0, 0.004, 0))
		preload("res://scripts/venue/perimeter.gd").court(self, HW+4.0, HL+4.0)
	var it: Array = [["r", -HW, -HL, HW, 0.0 if half else HL]]
	for s: float in ([-1.0] if half else [-1.0, 1.0]):
		var hz := s * (HL - 1.575)
		var a := 0.0 if s < 0 else 180.0
		it.append(["r", -2.45, s * HL, 2.45, s * (HL - 5.8)])
		it.append(["c", 0.0, s * (HL - 5.8), 1.8, 0.0, 360.0])
		it.append(["c", 0.0, hz, 6.75, 12.0 + a, 168.0 + a])
		for sx: float in [-6.6, 6.6]:
			it.append(["l", sx, s * HL, sx, s * (HL - 2.98)])
		it.append(["c", 0.0, hz, 1.25, a, 180.0 + a])
		Stage.patch(self, "lona", PackedVector2Array([Vector2(-2.45, minf(s * HL, s * (HL - 5.8))), Vector2(2.45, minf(s * HL, s * (HL - 5.8))), Vector2(2.45, maxf(s * HL, s * (HL - 5.8))), Vector2(-2.45, maxf(s * HL, s * (HL - 5.8)))]), 0.008,
			{"col": Color("#d84a3a") if half else Color("#2a3f9a"), "col2": Color("#cf4637") if half else Color("#273b91")})
		_hoop(s)
	if not half:
		it.append(["l", -HW, 0.0, HW, 0.0])
		it.append(["c", 0.0, 0.0, 1.8, 0.0, 360.0])
	Stage.lines(self, it, 0.05, Color.WHITE, 0.014)
	_surround()


## Entorno: mesa de súmula com placar, bancos com reservas, técnicos, fotógrafos atrás das cestas, telão, câmeras
## e os árbitros em quadra.
func _surround() -> void:
	var b := Build.new()
	var ca := Person.col(P()["pais"], 0)
	var cb := Person.col(foe_p()["pais"], 0)
	if half:
		# 3x3: mesa e os dois bancos curtos do mesmo lado, cercas de rua e torre de câmera no fundo
		Props.officials(self, Props.xf(Vector3(-HW - 1.7, 0, -5.5), 90), 2.6, {"mon": 2, "col": Color("#2a4fa8"), "faixa": Color("#e0603a")})
		PropsQuadra.team_bench(self, Props.xf(Vector3(-HW - 1.9, 0, -1.4), 90), 1.7, ca, 31, false)
		PropsQuadra.team_bench(self, Props.xf(Vector3(-HW - 1.9, 0, -9.6), 90), 1.7, cb, 37, false)
		var sb := Props.scoreboard(self, Props.xf(Vector3(HW + 2.4, 0, -5.5), -90), 2.6, 1.3, 1.0, "3x3")
		boards = [sb]
		Props.barrier(b, Vector3(-HW - 3.0, 0, 1.8), Vector3(HW + 3.0, 0, 1.8))
		Props.photo_row(b, Vector3(-4.6, 0, -HL - 1.2), Vector3(-1.6, 0, -HL - 1.2), 3, Vector3(0, 0, -5))
		Props.camera_crew(self, Props.facing(Vector3(HW + 2.0, 0, -HL - 1.6), Vector3(0, 0, -5)), 1.8)
		Props.people(self, [Props.facing(Vector3(-3.1, 0, -HL - 1.2), Vector3(0, 0, -5)), Props.facing(Vector3(-2.1, 0, -HL - 1.2), Vector3(0, 0, -5))], true, 19)
		PropsQuadra.ball_cart(b, Props.xf(Vector3(-HW - 1.6, 0, -12.4), 20), Color("#e0603a"), Color("#2a4fa8"))
	else:
		Props.officials(self, Props.xf(Vector3(-HW - 1.6, 0, 0), 90), 4.4, {"mon": 3, "col": Color("#1c2c6a")})
		var sb := Props.scoreboard(self, Props.xf(Vector3(HW + 3.0, 0, 0), -90), 3.4, 1.5, 1.3, "BASQUETE")
		boards = [sb]
		for sz: float in [-1.0, 1.0]:
			# enxugadores: toalha no chão perto da linha de fundo
			PropsQuadra.towel(b, Props.xf(Vector3(HW + 1.2, -0.45, sz * (HL - 2.0)), 0))
			PropsQuadra.team_bench(self, Props.xf(Vector3(-HW - 2.4, 0, sz * 6.4), 90), 4.4, ca if sz < 0 else cb, 23 + int(sz * 4), false)
			# fotógrafos sentados atrás da cesta do fundo (na outra ponta ficariam na frente da câmera da TV)
			if sz > 0.0:
				continue
			var seats := Props.photo_row(b, Vector3(-5.2, 0, sz * (HL + 1.3)), Vector3(-1.4, 0, sz * (HL + 1.3)), 4, Vector3(0, 0, sz * (HL - 4.0)))
			seats += Props.photo_row(b, Vector3(1.4, 0, sz * (HL + 1.3)), Vector3(5.2, 0, sz * (HL + 1.3)), 4, Vector3(0, 0, sz * (HL - 4.0)))
			Props.people(self, seats, true, 61 + int(sz * 3))
		PropsQuadra.ball_cart(b, Props.xf(Vector3(-HW - 2.6, 0, -11.0), 15), Color("#e07a2c"), Color("#c96424"))
		faces = Props.arena_kit(self, HW + 4.0, HL + 4.0, {"rows": 16, "title": "BASQUETE"})
	add_child(b.node())
	_score_boards()
	# árbitros: atletas no fim da lista
	var n := refs_p.size()
	refs.clear()
	for i in n:
		var a: Athlete = ath[ath.size() - n + i]
		refs.append({"a": a, "st": PropsLutas.ref_new(a, Vector3((HW + 0.7) * (1.0 if i % 2 == 0 else -1.0), 0, -2.0 * i))})


func _score_boards() -> void:
	if boards.is_empty() and faces.is_empty():
		return
	var sub := "Faltas %d · %d" % [tf[0], tf[1]]
	PropsLutas.score(boards, faces, str(P()["pais"]), str(pts[0]), str(foe_p()["pais"]), str(pts[1]), _clock(), sub)


## Os árbitros acompanham a jogada: no 5x5, o da frente na linha de fundo do ataque, o de trás e o do centro nas
## laterais; no 3x3, um em cada lateral.
func _refs_step(dt: float) -> void:
	if refs.is_empty():
		return
	var atk := int(own.data["s"]) if own != null else (int(last.data["s"]) if last != null else 0)
	var g := goal_of(atk)
	var sg := signf(g.z)
	for i in refs.size():
		var r: Dictionary = refs[i]
		var to := Vector3.ZERO
		if half:
			to = Vector3((HW + 0.7) * (1.0 if i == 0 else -1.0), 0, clampf(bp.z + (0.0 if i == 0 else 1.6), -HL + 0.8, -0.6))
		else:
			match i:
				0: to = Vector3(clampf(-2.2 - bp.x * 0.2, -4.0, -1.4), 0, sg * (HL + 0.9))
				1: to = Vector3(HW + 0.7, 0, clampf(bp.z - sg * 3.5, -HL + 1.0, HL - 1.0))
				_: to = Vector3(-HW - 0.7, 0, clampf(bp.z - sg * 1.0, -HL + 2.0, HL - 2.0))
		PropsLutas.ref_step(r["a"], r["st"], dt, to, bp, 3.2)


## O árbitro mais perto da bola sinaliza.
func _ref_sign(g: String, dur := 1.3) -> void:
	var best: Dictionary = {}
	var bd := 1e9
	for r: Dictionary in refs:
		var d := ((r["a"] as Athlete).position - bp).length()
		if d < bd:
			bd = d
			best = r
	if not best.is_empty():
		PropsLutas.ref_sign(best["st"], g, dur)


func _hoop(s: float) -> void:
	# a cesta inteira (tabela, aro, rede de pano, braço, base e relógio de posse) vem de PropsJogo
	var h := PropsJogo.hoop(self, s, HL, RIM, {"meia": half, "posse": 12 if half else 24})
	(h["rede"] as HoopNet).src = func() -> Vector3: return bp
	hoops.append([h["no"], s])
	nets.append(h["rede"])
	clocks.append(h)


# ------------------------------------------------------------------ regras

func _kickoff(s: int) -> void:
	super._kickoff(s)
	if half:
		for m: Mover in all:
			var i: int = m.data["i"]
			var q: Vector2 = F[i] if m.data["s"] == s else D[i]
			m.p = Vector3(q.x * HW, 0, _z3(q))
			m.go(m.p)
			m.yaw = PI if m.data["s"] == s else 0.0
		var tk: Mover = M[s][0]
		tk.p = Vector3(0, 0, -1.4)
		tk.go(tk.p)
		bp = Vector3(0, 1.0, -1.6)
		kick = {"s": s, "pos": tk.p, "m": tk, "tipo": "saida"}
		clear_need = false


func gain(m: Mover) -> void:
	var other: bool = last == null or last.data["s"] != m.data["s"]
	var miss := missed or not shot.is_empty()
	var s: int = m.data["s"]
	super.gain(m)
	if other and not half:
		poss[s] = 0.0
	elif not other and miss and st == "jogo":
		_stat("rebotes", s)
		_stat("ofensivos", s)
		# rebote de ataque: o relógio de posse volta a 14 (no 3x3, a 12)
		poss[s] = 0.0 if half else minf(float(poss[s]), 15.0 * 10.0 / 24.0)
	if other:
		play = [{}, {}]
		called = [false, false]
		if not half and st == "jogo":
			# contra-ataque: os alas saem correndo
			for o: Mover in M[s]:
				if o != m and int(o.data["i"]) in [1, 2]:
					o.data["run"] = 1.5
	lay = false
	var left: bool = m.a.info.get("mao","D") == "E"
	m.data["mao"] = 0.0 if left else 1.0
	m.data["lado"] = -1.0 if left else 1.0
	m.data["qu"] = 0.0
	m.data.erase("gather")
	m.data.erase("receive")
	if half and other and st == "jogo":
		clear_need = arc(m.p, 0) < 6.9


## A bandeja canhota inverte também a passada de impulsão. Na rotação do
## tronco, o espelho troca os sinais de giro e inclinação, preserva o avanço.
static func _shooting_keys(source: Array, left: bool) -> Array:
	if not left:
		return source
	var out := []
	for row: Array in source:
		var pose := {}
		for name: String in row[1]:
			var v: Vector3 = row[1][name]
			var dest := name
			if name in ["spine", "head"]:
				v *= Vector3(1,-1,-1)
			else:
				if name != "hip":
					dest = name.left(1) + ("r" if name[1] == "l" else "l") + name.substr(2)
				v.x = -v.x
			pose[dest] = v
		out.append([row[0],pose])
	return out


func _gather(m: Mover, keys: Array, motion: String) -> void:
	m.data.erase("cut")
	m.data["gather"] = motion
	m.data["receive"] = (bp - m.p).limit_length(2.6)
	m.act(_shooting_keys(keys, m.a.info.get("mao","D") == "E"))


## Cada passe sai de um plano diferente. A perna da frente recebe o peso,
## os polegares terminam apontados para baixo no passe reto e no picado.
static func _delivery(height: float) -> Array:
	var keys := CHEST.duplicate(true)
	var high := height > 1.55
	for side: String in ["hl", "hr"]:
		var sign_x := 1.0 if side == "hl" else -1.0
		var before: Dictionary = keys[0][1]
		var push: Dictionary = keys[1][1]
		var follow: Dictionary = keys[2][1]
		before[side] = Vector3(sign_x * 0.128, 1.47 if high else 1.21, 0.39)
		push[side] = Vector3(sign_x * 0.107, height, 0.57 if high else 0.68)
		push[side + "f"] = Vector3(sign_x * 0.27, clampf((height - 1.38)*1.6,-0.58,0.65),1.0)
		push[side + "n"] = Vector3(-sign_x, -0.48, 0.26)
		push[side + "p"] = Vector3(0.51 * sign_x, -0.90, -0.13)
		follow[side] = Vector3(0.30 * sign_x, 1.26 if high else 1.03, 0.37)
	keys[1][1]["spine"] = Vector3(7 if high else (26 if height < 1.2 else 17), -5, 0)
	return keys


func _pass(m: Mover, r: Mover, lob := false) -> void:
	if not pend.is_empty():
		return
	var low := not lob and fixo <= 0.0 and m.dist(r.p) > 2.1 and (
		Ctl.held("r") if m == ctl else (_lane(m,r.p) < 1.24 and _pressure(r) < 0.47 and m.dist(r.p) < 7.6))
	super._pass(m, r, lob)
	if pend.get("m") == m:
		var h := 1.84 if lob else (1.02 if low else 1.30)
		_gather(m, _delivery(h), "passe")
		m.k_spd = 0.17 / float(pend.t)


## O instante de quique pertence ao quadro que contém o impacto. Entre
## a soltura e o piso vale a gravidade. A mão amortece o retorno antes de
## empurrar de novo. A mesma conta vale para a quadra inteira e a meia quadra.
static func _dribble_height(phase: float, period: float, high: float, radius: float) -> float:
	if phase < 0.24:
		return high + 0.052 * sin(phase * PI / 0.24)
	var up := phase >= 0.60
	var q := (phase - 0.60) / 0.40 if up else (0.60 - phase) / 0.36
	var duration := period * (0.40 if up else 0.36)
	return lerpf(radius, high, q) + 4.9 * duration * duration * q * (1.0 - q)


func _bounce(m: Mover, f: Vector3, r: Vector3, sp: float, dt: float) -> Vector3:
	if m.data.has("cut") and (m.data.cut.get("especial",false) or m.data.cut.get("ritmo",false)):
		return super._bounce(m,f,r,sp,dt)
	var speed := smoothstep(0.55,6.8,sp)
	var period := lerpf(0.60,0.46,speed)
	var prev := float(m.data.get("qu",0.0))
	var u := fposmod(prev + dt / period, 1.0)
	var side := float(m.data.get("lado",1.0))
	var dest := 1.0 if float(m.data.get("mao",1.0)) > 0.5 else -1.0
	var crossing := m.data.has("cut")
	if crossing:
		var cut: Dictionary = m.data.cut
		if not cut.has("hand_start"):
			cut["hand_start"] = side
		var progress := clampf(float(cut.t) / float(cut.len), 0.0, 1.0)
		u = 0.20 + progress * 0.80
		period = float(cut.len) / 0.80
		side = lerpf(float(cut.hand_start),dest,smoothstep(0.18,0.85,progress))
	elif u > 0.26:
		side = move_toward(side,dest,dt*7.2)
	if prev < 0.60 and u >= 0.60:
		Sfx.play("quique",0.26 + speed*0.11)
		m.data["qs"] = true
	elif u < prev:
		m.data["qs"] = false
	m.data["qu"] = u
	m.data["lado"] = side
	var top := (0.82 + speed*0.12) * m.a.hip_h / 0.95
	var amount := 1.0 - absf(side)
	var height := _dribble_height(u,period,top*(1.0-0.23*amount),float(C.R))
	if absf(u-0.60) <= 0.5*dt/period:
		height = float(C.R)
	var ahead := 0.28 + 0.16*speed + 0.165*amount
	ahead += (0.062 + 0.21*speed) * smoothstep(0.22,0.63,u) * (1.0 - smoothstep(0.63,1.0,u))
	return m.p + f*ahead + r*side*(0.34 + 0.036*speed) + Vector3.UP*height


## O centro da bola segue o gesto de recolher e estender, inclusive nos
## testes sem desenho. Não consulta os ossos atrasados do quadro anterior.
func _held_center(m: Mover, motion: String) -> Vector3:
	var basis := Basis(Vector3.UP, m.yaw)
	var scale := m.a.hip_h / 0.95
	var center := Vector3(0,1.17,0.40)
	if not motion.is_empty():
		var pose := Athlete.sample_keys(m.keys, m.k)
		var lead: Vector3 = pose.hl if m.a.info.get("mao","D") == "E" else pose.hr
		var both: Vector3 = ((pose.hl as Vector3) + pose.hr) * 0.5
		if motion == "passe":
			center = both + Vector3.BACK*0.04
		elif motion == "dupla":
			center = both
			center.z = maxf(center.z,0.28 * (1.0 - smoothstep(1.75,2.00,center.y)))
		else:
			var single := motion == "bandeja" or motion == "cravada"
			var transfer := smoothstep(0.10,0.24,m.k) if single else smoothstep(0.25,0.46,m.k)
			var support := Vector3(0,0.078,0.078)
			center = (both + Vector3.BACK*0.056).lerp(lead + support,transfer)
			var face := smoothstep(1.32,1.52,center.y) * (1.0-smoothstep(1.78,1.97,center.y))
			center.z = maxf(center.z,face*0.365)
	# A altura do quadril não determina a envergadura. No fim da
	# extensão, evita que a bola continue subindo depois da ponta dos dedos.
	center *= scale
	if motion in ["suspensao", "livre", "bandeja"]:
		var ceiling := m.a.height() * (1.205 if motion == "bandeja" else 1.18)
		center.y = minf(center.y, ceiling)
	var at := m.p + Vector3.UP*m.y + basis*center
	if not motion.is_empty() and m.data.has("receive"):
		at = (m.p + (m.data.receive as Vector3)).lerp(at,smoothstep(0.0,0.138,m.k))
	return at


func _place_ball(dt: float) -> void:
	if own == null:
		super._place_ball(dt)
		return
	var m := own
	var motion := str(m.data.get("gather","")) if m.k >= 0.0 else ""
	var dribbling := motion.is_empty() and st == "jogo" and not m.busy() and fixo <= 0.0 and (own_t >= 0.20 or m.data.has("cut"))
	var f := Vector3(sin(m.yaw),0,cos(m.yaw))
	if dribbling:
		bp = _bounce(m, f, Vector3(-f.z,0,f.x), m.v.length(), dt)
		var settle := smoothstep(0.20,0.30,own_t) if not m.data.has("cut") else 1.0
		if settle < 1.0:
			bp = _held_center(m,"").lerp(bp,settle)
	else:
		var target := _held_center(m,motion)
		bp = bp.lerp(target,1.0-exp(-dt*29.0)) if own_t < 0.13 and motion.is_empty() else target
	if not draw_anim:
		return
	ball.position = bp
	if dribbling:
		ball.rotate(Vector3.UP.cross(f),dt*(3.5+0.61*m.v.length()))
	trail.clear()
	_handle(m, dribbling, motion)


## Corrige só a folga visual residual depois da trava anatômica do punho.
## A trajetória física continua idêntica nas partidas sem desenho.
func _after_pose(_dt: float) -> void:
	if own == null or own.k < 0.0 or not is_instance_valid(ball):
		return
	var action := str(own.data.get("gather",""))
	if action not in ["suspensao", "livre", "bandeja", "cravada"]:
		return
	var point := own.a.palm(0 if own.a.info.get("mao","D") == "E" else 1)
	var delta := bp-point
	var w := smoothstep(0.16,0.36,own.k)
	if delta.length_squared() > 0.0001:
		ball.position = bp + ((point + delta.normalized()*float(C.R))-bp).limit_length(0.112)*w


func _handle(m: Mover, dribbling: bool, motion: String) -> void:
	for o: Mover in all:
		o.a.ik.clear()
		if o.stance == "marca" and o != m and not o.busy() and o.dist(m.p)<2.1 and o.data.s != m.data.s:
			var q := o.a.global_transform.affine_inverse()*bp
			if q.z > 0.0:
				var sg := 1.0 if q.x > 0.0 else -1.0
				var lift := smoothstep(1.3,2.2,q.y)
				var elbow := Vector3(sg*0.53,-0.41,-0.56)
				var pos := Vector3(sg*(0.42-0.14*lift),1.14+0.74*lift,0.47)
				o.a.ik["mao_e" if sg > 0.0 else "mao_d"] = {"pos":pos * (o.a.hip_h / 0.95),"polo":elbow,"w":0.80,"alcance":true,"dedos":Vector3(0,0.3+lift,1.0),"palma":Vector3(-sg,0,0.32)}
	var local := m.a.global_transform.affine_inverse()*bp
	var u := float(m.data.get("qu",0.0))
	var hand := float(m.data.get("lado",1.0))
	var single := motion == "bandeja" or motion == "cravada"
	var shooting := single or motion in ["suspensao","livre"]
	var transfer := smoothstep(0.12,0.25,m.k) if single else smoothstep(0.25,0.53,m.k)
	for side in 2:
		var sg := 1.0 if side == 0 else -1.0
		var normal := Vector3(-sg,0.04,0.28).normalized()
		var fingers := Vector3(0,0.82,0.66)
		var elbow := Vector3(sg*0.55,-0.76,-0.51)
		var pos := local - normal * float(C.R)
		var weight := 1.0
		if dribbling:
			if hand*sg >= 0.0 or local.z < -0.16:
				continue
			var push := smoothstep(0.20,0.40,u)*(1.0-smoothstep(0.62,0.98,u))
			normal = Vector3(0,-1,0.15)
			fingers = Vector3(0,-0.05-push*0.66,1)
			pos = local - normal*float(C.R)
			pos.y = maxf(pos.y, (0.95 - 0.125*push) * m.a.hip_h / 0.95)
			pos.z = minf(pos.z,0.45)
			weight = smoothstep(0.0,0.59,absf(hand))
		elif shooting:
			var lead: bool = (side==0) == (m.a.info.get("mao","D")=="E")
			if lead:
				normal = normal.lerp(Vector3(0,0.82,0.58),transfer).normalized()
				pos = local-normal*float(C.R)
				fingers = fingers.lerp(Vector3(0,0.96,-0.24),transfer)
				elbow = elbow.lerp(Vector3(0.17*sg,-0.35,1.0),transfer)
			else:
				weight = 1.0 - (transfer if single else smoothstep(0.49,0.61,m.k))
		elif motion == "passe":
			fingers = fingers.lerp(Vector3(0,clampf(local.y-1.3,-0.55,0.6),1.0),smoothstep(0.08,0.17,m.k))
		if weight > 0.01:
			m.a.ik["mao_e" if side==0 else "mao_d"] = {"pos":pos,"w":weight,"polo":elbow,"dedos":fingers,"palma":normal,"alcance":true,"bounded":true}


func _tick(dt: float) -> void:
	if not ftq.is_empty() and st == "jogo":
		var q := ftq
		ftq = {}
		_ft_start(int(q["s"]), q["m"], 2)
	if per != tf_per:
		tf = [0, 0]
		tf_per = per
		_ai_defense_pick()
	super._tick(dt)
	if interval_active():
		return
	for m: Mover in all:
		if m.data.has("cst"):
			m.data["cst"] = maxf(0.0, float(m.data["cst"]) - dt)
	for h: Array in hoops:
		(h[0] as Node3D).visible = not (float(h[1]) > 0.0 and cam.position.z > HL - 3.5)
	# relógio de posse em cima das tabelas, na mesma conta do placar da tela
	var full := 12.0 if half else 24.0
	for h: Dictionary in clocks:
		PropsJogo.hoop_clock(h, clampf(1.0 - float(poss[own.data["s"]]) / (12.0 if half else 15.0), 0.0, 1.0) * full if st == "jogo" and own != null and shot.is_empty() else full)
	if st == "ll":
		_ft_tick(dt)
	elif st == "jogo":
		_rebound()
	_bp1 = bp
	_refs_step(dt)
	_sc_t -= dt
	if _sc_t <= 0.0:
		_sc_t = 0.5
		_score_boards()
	if st == "cesta" and st_t > 1.0:
		var s := int(shot["s"])
		if shot.has("falta"):
			_ft_start(s, shot["quem"], 1)
			return
		_restart(1 - s, Vector3(1.1, 0, goal_of(s).z - signf(goal_of(s).z) * (2.2 if half else -1.4)), "fundo")
		clear_need = half
	if half and clear_need and own != null and arc(own.p, 0) > 6.95:
		clear_need = false
	# relógio de posse
	if st == "jogo" and own != null and shot.is_empty() and pend.is_empty() and charge < 0.0:
		if float(poss[own.data["s"]]) > (12.0 if half else 15.0):
			hud.pop("ESTOUROU O TEMPO", Hud.CORAL if own.data["s"] == 0 else Hud.TEAL)
			Sfx.play("apito")
			poss = [0.0, 0.0]
			_restart(1 - int(own.data["s"]), Vector3(HW, 0, own.p.z), "lateral")


func _restart(s: int, pos: Vector3, tipo: String) -> void:
	# 3x3: bola morta (fora, falta sem lance livre, tempo de posse) recomeça com o "check" no topo do arco
	var check := half and tipo == "lateral"
	if check:
		pos = Vector3(0, 0, goal_of(s).z + 7.6)
	super._restart(s, pos, tipo)
	if half:
		bp.z = minf(bp.z, -0.6)
		(kick["pos"] as Vector3).z = bp.z
		kick["pos"] = Vector3(bp.x, 0, bp.z)
		clear_need = not check
		if check:
			hud.pop("CHECK", Hud.GOLD if s == 0 else Hud.WHITE)


func _carry_limits() -> void:
	own.p.x = clampf(own.p.x, -HW + 0.15, HW - 0.15)
	own.p.z = clampf(own.p.z, -HL + 0.15, -0.2 if half else HL - 0.15)


func _in_net() -> void:
	pass


func _catchable() -> bool:
	return shot.is_empty() or bool(shot.get("bateu", false)) and bp.y < RIM - 0.12 or bp.y < 2.2 and float(shot["t"]) > 0.6


## Toco no trecho que a bola percorreu entre dois quadros. Os braços
## acompanham a extensão da animação, a altura do atleta e a fase do salto.
func _block_contact(from: Vector3, to: Vector3, origin: Vector3, yaw: float, frame: float, scale: float) -> Vector3:
	var pose := Athlete.sample_keys(Plays.BLOCK, frame)
	var facing := Basis(Vector3.UP, yaw)
	for name: String in ["hl", "hr"]:
		var hand := origin + facing * (pose[name] as Vector3) * scale
		var arm := facing * Vector3(0, 0.24, 0.08) * scale
		var q := Geometry3D.get_closest_points_between_segments(from, to, hand - arm, hand + arm * 0.45)
		if q[0].distance_squared_to(q[1]) <= 0.20 * 0.20:
			return q[0]
	return Vector3.INF


## Bola no ar: toco, aro, cesta e saída de quadra.
func _end_line(_from: Vector3) -> bool:
	if not shot.is_empty():
		var s := int(shot["s"])
		var u := float(shot["t"])
		if u < 0.22 and not shot.has("falta") and not shot.get("bateu", false):
			for m: Mover in M[1 - s]:
				if float(m.data["blk"]) <= 0.0 or m.y <= 0.12 or m.dist(bp) > 1.15 or m.k < 0.0 or m.keys != Plays.BLOCK:
					continue
				var body := m.p + Vector3.UP * m.y
				var hit := _block_contact(_from, bp, body, m.yaw, m.k, m.a.hip_h / 0.95 * float(m.a.fitness().reach))
				if not hit.is_finite():
					continue
				var normal := Vector3(hit.x - body.x, 0.12, hit.z - body.z).normalized()
				bp = hit
				last = m
				lock = 0.2
				bv = (normal * 0.7 - bv.normalized() * 0.3).normalized() * bv.length() * 0.64
				bspin *= 0.46
				shot = {}
				path_t = 0.0
				Sfx.play("quique", 1.0)
				cam.shake = maxf(cam.shake, 0.25)
				hype = 0.95
				_stat("tocos", int(m.data["s"]))
				hud.pop("TOCO!", Hud.TEAL if m.data["s"] == 0 else Hud.CORAL)
				return true
		if _scored(_from):
			_basket(s)
			return true
		if shot.has("falta") and (shot.get("bateu", false) and bp.y < RIM - 0.25 or bp.y < 2.0):
			_ft_start(s, shot["quem"], int(shot["pts"]))
			return true
		if bp.y < 1.7:
			if s == 0 and not shot.get("bateu", false):
				hud.pop("NEM NO ARO", Hud.WHITE)
				Sfx.aww(0.4)
			shot = {}
			missed = true
			return false
		if absf(bp.z) < HL + 0.3 and (not half or bp.z < 0.5):
			return false
	if bp.z < -HL - 0.3 or bp.z > (0.5 if half else HL + 0.3):
		_restart(1 - int(last.data["s"]) if last != null else 0, bp, "lateral")
		return true
	return false


## A bola passou por dentro do aro, de cima para baixo?
func _scored(from: Vector3) -> bool:
	if shot.is_empty() or from.y < RIM or bp.y >= RIM:
		return false
	var g := goal_of(int(shot["s"]))
	var c := from.lerp(bp, (from.y - RIM) / maxf(from.y - bp.y, 1e-4))
	# A passagem é da esfera inteira. Dois milímetros cobrem a interpolação
	# dos subpassos ao raspar na borda interna do tubo.
	return Vector2(c.x - g.x, c.z - g.z).length() <= RIM_R - TUBE - float(C["R"]) + 0.002


## Voo da bola em passos curtos, com aro, tabela e chão.
func _advance_ball(q: Array, dt: float) -> void:
	var n := maxi(1, int(ceilf(dt * 240.0 - 0.01)))
	var h := dt / n
	var p: Vector3 = q[0]
	var u: Vector3 = q[1]
	var R := float(C["R"])
	var kd: float = DRAG[kind]
	for i in n:
		var ac := -u * u.length() * kd + Vector3.DOWN * 9.8
		p += u * h + ac * h * h * 0.5
		u += ac * h
		if p.y < R:
			p.y = R
			if u.y < -1.0:
				u = _impact(u, Vector3.UP, R, 0.79, 0.16)
			else:
				u = Vector3(u.x * exp(-h * 0.4), 0, u.z * exp(-h * 0.4))
		elif p.y > 2.55 and p.y < 4.3 and absf(p.z) > HL - 3.2:
			if st == "cesta" and p.y < RIM:
				# O funil segura o passo da bola e reduz o desvio horizontal.
				var center := Vector3(0, p.y, signf(p.z) * (HL - 1.575))
				var depth := (RIM - p.y) / 0.42
				if depth < 1.0 and p.distance_squared_to(center) < RIM_R * RIM_R:
					var pull := sin(PI * depth)
					u += (center - p) * 145.0 * pull * h
					u *= exp(-h * pull * 18.0)
					u.y = minf(-1.5, u.y)
			else:
				var o := _hit_hoop(p, u, R)
				p = o[0]
				u = o[1]
	q[0] = p
	q[1] = u


## Impulso em uma bola de casca fina (I = 2 m R² / 3). O atrito
## tangencial é limitado pelo choque normal. O giro para trás amortece a
## tabela e o giro que sobra do aro acompanha a bola até o rebote.
func _impact(u: Vector3, normal: Vector3, radius: float, bounce: float, friction: float) -> Vector3:
	var incoming := -u.dot(normal)
	if incoming <= 0.0:
		return u
	var j := incoming * (1.0 + bounce)
	var surf := u + normal * incoming - bspin.cross(normal) * radius
	var slide := (-surf * 0.4).limit_length(friction * j)
	bspin -= normal.cross(slide) * (1.5 / radius)
	return u + normal * j + slide


## Choque com o tubo circular e o ponto mais próximo do retângulo da tabela,
## inclusive nas quinas. Um raspão na lateral pode desviar a bola para fora.
func _hit_hoop(p: Vector3, u: Vector3, R: float) -> Array:
	var sg := signf(p.z)
	if half and sg > 0.0:
		return [p, u]
	var g := Vector3(0, RIM, sg * (HL - 1.575))
	var flat := Vector3(p.x, 0, p.z - g.z)
	for surface in 2:
		var center: Vector3
		var reach := R
		if surface == 0:
			if flat.length_squared() < 0.000001:
				continue
			center = g + flat.normalized() * RIM_R
			reach += TUBE
		else:
			center = Vector3(clampf(p.x, -0.90, 0.90), clampf(p.y, 2.9, 3.95), sg * (HL - 1.2))
			reach += 0.0065
		var delta := p - center
		if delta.length_squared() >= reach * reach:
			continue
		var normal := delta.normalized() if delta.length_squared() > 1e-10 else -u.normalized()
		var speed := -u.dot(normal)
		if speed > 0.0:
			_hit = maxf(_hit, speed)
			if surface == 0:
				u = _impact(u, normal, R, 0.54, 0.13)
				_rim = maxf(_rim, speed)
			else:
				u = _impact(u, normal, R, 0.68, 0.19)
		p = center + normal * (reach + 0.0003)
	return [p, u]


var _rim := 0.0
var _hit := 0.0
func _free_ball(dt: float) -> void:
	_hit = 0.0
	_rim = 0.0
	super._free_ball(dt)
	if _hit > 0.4:
		if not shot.is_empty():
			shot["bateu"] = true
		Sfx.play("trave", clampf(_hit * 0.09, 0.12, 0.6))
		if _rim > 0.4 and nets.size() > 0:
			var basket := 0 if bp.z < 0.0 or half else 1
			if basket < nets.size():
				(nets[basket] as HoopNet).strike(bp, bv, minf(0.18, _rim * 0.025))


## Ninguém adivinha o rebote antes de a bola tocar no aro.
func _predict() -> void:
	var h0 := _hit
	var r0 := _rim
	var spin := bspin
	super._predict()
	bspin = spin
	_hit = h0
	_rim = r0
	if not shot.is_empty() and not shot.get("bateu", false):
		chase = [null, null]


## A velocidade certa para cair no aro, resolvida com o mesmo voo do jogo.
func _launch_v(from: Vector3, to: Vector3, T: float, _spin := Vector3.ZERO) -> Vector3:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	bspin = flat.normalized().cross(Vector3.UP) * lerpf(8.0, 16.0, smoothstep(1.0, 5.5, flat.length())) if to.y > RIM - 0.2 else _spin
	var v := (to - from) / T + Vector3.UP * 4.9 * T
	var kd: float = DRAG[kind]
	var n := maxi(8, int(T * 240.0))
	var h := T / n
	for it in 4:
		var p := from
		var u := v
		for i in n:
			var ac := -u * u.length() * kd + Vector3.DOWN * 9.8
			p += u * h + ac * h * h * 0.5
			u += ac * h
		v += (to - p) / T
	return v


## Rebote: quem está perto de onde a bola vai cair salta para pegar no alto.
func _rebound() -> void:
	if own != null or bp.y < 2.0 or rcv != null:
		return
	if not shot.is_empty() and not shot.get("bateu", false):
		return
	var tc := 0.28
	var q := bp + bv * tc + Vector3.DOWN * 4.9 * tc * tc
	if q.y < 2.25 or q.y > 3.0:
		return
	for m: Mover in all:
		if m.air() or m.busy() or float(m.data["cool"]) > 0.0 or m.dist(q) > 0.95 or (m == ctl and not Ctl.bot_on and dif > 0):
			continue
		m.data["cool"] = 0.7
		if rng.randf() < 0.45 + 0.5 * skill(m):
			_leap_ball(m, q, tc)


func _leap_ball(m: Mover, q: Vector3, tc: float) -> void:
	var standing := float(m.a.info.get("spec",{}).get("altura",1.95))*1.21
	var lift := clampf(q.y-standing,0.20,0.58*float(m.a.fitness().power))
	m.leap(lift,maxf(tc,sqrt(2.0*lift/9.8)))
	m.act(Plays.REBOUND, 0.0, 0.6, q, 0.30, 1.05)
	m.data["blk"] = 0.5


## Resolve a altura do passe com o mesmo choque que a partida usa.
## A bola tem de quicar antes da recepção. Não se toca na rotação real
## durante as tentativas do solucionador.
func floor_velocity(from: Vector3, target: Vector3, duration: float) -> Vector3:
	var flat := (target-from).slide(Vector3.UP)
	var start := flat/clampf(duration,0.32,1.05)*1.10
	var saved := bspin
	var lo := 0.0
	var hi := 17.0
	var radius := float(C["R"])
	var t_pass := clampf(duration,0.32,1.05)
	for i in 9:
		start.y = -(lo+hi)*0.5
		bspin = Vector3.ZERO
		var trial := [from,start]
		_advance_ball(trial,t_pass)
		var end: Vector3 = trial[0]
		var hit: bool = from.y + start.y*t_pass - 4.9*t_pass*t_pass < radius
		if end.y < target.y or not hit:
			lo = -start.y
		else:
			hi = -start.y
		start += (target-end).slide(Vector3.UP)/t_pass
	bspin = saved
	return start


func _user(dt: float) -> void:
	if scr_sw > 0.0:
		scr_sw -= dt
		if Ctl.hit("y") and scr_d != null:
			scr_sw = -1.0
			hud.pop("TROCOU NO CORTA-LUZ", Hud.TEAL)
		elif scr_sw <= 0.0 and scr_d != null:
			scr_d.data["stun"] = 0.6
			hud.pop("PRESO NO CORTA-LUZ", Hud.WHITE)
			scr_sw = -1.0
	if st == "jogo" and Ctl.hit("l") and own != null:
		if own == ctl and not called[0]:
			_call(0, _pick_dir(Ctl.dir))
		elif int(own.data["s"]) == 1:
			defz[0] = "zona" if defz[0] == "indiv" else "indiv"
			hud.pop("DEFESA POR ZONA" if defz[0] == "zona" else "DEFESA INDIVIDUAL", Hud.TEAL)
	super._user(dt)
	# bola solta: saltar no rebote é com o jogador
	if own == null and ctl != null and rcv != ctl and not ctl.air() and float(ctl.data["cool"]) <= 0.0 and (Ctl.hit("a") or Ctl.hit("x")):
		ctl.data["cool"] = 0.7
		_leap_ball(ctl, bp + bv * 0.28 + Vector3.DOWN * 0.38, 0.28)


# ------------------------------------------------------------------ lance livre

func _ft_start(s: int, m: Mover, n: int) -> void:
	ft = {"s": s, "m": m, "n": n, "k": 0, "t": 0.0, "fase": ""}
	st = "ll"
	st_t = 0.0
	hud.say("LANCE LIVRE", "%s · %d arremesso%s" % [m.a.info.get("sobrenome", ""), n, "s" if n > 1 else ""], Hud.GOLD if s == 0 else Hud.CORAL, 1.5)
	var g := goal_of(s)
	var back := -signf(g.z)
	for o: Mover in all:
		o.release()
		o.v = Vector3.ZERO
	# corredor: dois de quem defende perto da cesta, um de quem ataca, o resto atrás
	var k := [0, 0]
	for o: Mover in all:
		if o == m:
			continue
		var df: bool = int(o.data["s"]) != s
		var j: int = k[1 if df else 0]
		k[1 if df else 0] += 1
		var side := 1.0 if j % 2 == 0 else -1.0
		var q := Vector3(2.75 * side, 0, g.z + back * (1.0 if df else 2.0))
		if df and j > 1 or not df and j > 1:
			q = Vector3((1.6 + j * 0.9) * side, 0, g.z + back * (6.9 + (0.8 if df else 0.0)))
		o.data["ll"] = q
	_ft_next()


func _ft_next() -> void:
	var m: Mover = ft["m"]
	var g := goal_of(int(ft["s"]))
	var spot := Vector3(0, 0, g.z - signf(g.z) * 4.35)
	ft["fase"] = "mira"
	ft["t"] = 0.0
	shot = {}
	pend = {}
	charge = -1.0
	trail.clear()
	m.release()
	m.data.erase("gather")
	m.go(spot, 5.0)
	own = m
	own_t = 1.0
	last = m
	bv = Vector3.ZERO
	if int(ft["s"]) == 0:
		ctl = m


func _ft_tick(dt: float) -> void:
	ft["t"] = float(ft["t"]) + dt
	var u := float(ft["t"])
	var m: Mover = ft["m"]
	var s := int(ft["s"])
	var g := goal_of(s)
	for o: Mover in all:
		if o != m and o.data.has("ll"):
			o.go(o.data["ll"], 5.0)
			o.face = g
	match str(ft["fase"]):
		"mira":
			m.face = g
			if not m.at_goal(0.3) and u < 2.5:
				return
			if charge < 0.0 and pend.is_empty():
				if (Ctl.hit("x") or Ctl.hit("a") or u > 7.0) if s == 0 else u > 1.6:
					charge = 0.0
					m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
					_gather(m, FREE_THROW, "livre")
					ft["alvo"] = 0.72 + rng.randfn(0, 0.05 * (1.4 - skill(m)))
				return
			if pend.is_empty():
				charge = minf(charge + dt * charge_rate, 1.0)
				var held := Ctl.held("x") or Ctl.held("a")
				if (held and charge < 1.0) if s == 0 and u < 7.0 else charge < float(ft["alvo"]):
					return
				pend = {"t": maxf(0.0, (0.72 - charge) * 0.9), "pw": charge}
				charge = -1.0
				return
			pend["t"] = float(pend["t"]) - dt
			if float(pend["t"]) <= 0.0:
				var e := float(pend["pw"]) - 0.72
				pend = {}
				var p := 0.80 + 0.14 * skill(m)
				_launch(m, p, _time_for(4.35), false, 0.0 if absf(e) < byd(0.06, 0.045, 0.035) else e * 1.4)
				_stat("ll", s)
				shot["pts"] = 1
				shot.erase("falta")
				ft["fase"] = "voo"
				ft["t"] = 0.0
		"voo":
			if _scored(_bp1):
				_stat("ll_ok", s)
				ft["k"] = int(ft["k"]) + 1
				if int(ft["k"]) >= int(ft["n"]):
					_ft_end()
					_basket(s)
				else:
					pts[s] += 1
					_net_hit(bp, bv)
					Sfx.play("rede")
					hud.pop("+1", Hud.GOLD if s == 0 else Hud.CORAL)
					bv = Vector3(0, -2.0, 0)
					shot = {}
					ft["fase"] = "fim"
					ft["t"] = 0.0
			elif shot.get("bateu", false) and bp.y < RIM - 0.10 or bp.y < 1.8:
				ft["k"] = int(ft["k"]) + 1
				if s == 0:
					Sfx.aww(0.4)
				if int(ft["k"]) >= int(ft["n"]):
					# errou o último: bola viva
					_ft_end()
					missed = true
					shot = {}
					path_t = 0.0
					st = "jogo"
				else:
					shot = {}
					ft["fase"] = "fim"
					ft["t"] = 0.0
		"fim":
			if u > 1.0:
				_ft_next()


func _ft_end() -> void:
	ft = {}
	for o: Mover in all:
		o.data.erase("ll")


func _time_for(d: float, deg := 46.0, h0 := 2.35) -> float:
	return sqrt(2.0 * maxf(d * tan(deg_to_rad(deg)) + RIM - h0, 0.4) / 9.8)


## Desvio da mira para a chance p de acerto.
func _sigma(p: float) -> float:
	for i in AIM.size() - 1:
		if p >= float(AIM[i + 1][0]):
			return remap(p, AIM[i + 1][0], AIM[i][0], AIM[i + 1][1], AIM[i][1])
	return 0.7


func _net_hit(p: Vector3, v: Vector3) -> void:
	var i := 0 if half or p.z < 0.0 else 1
	if i < nets.size():
		(nets[i] as HoopNet).strike(p, v, 1.0)


func _basket(s: int) -> void:
	var n := int(shot["pts"])
	pts[s] += n
	st = "cesta"
	st_t = 0.0
	_net_hit(bp, bv)
	if shot.has("tipo"):
		_stat("cestas", s)
	shot["cesta"] = 0 if s == 0 or half else 1
	pend = {}
	rcv = null
	bv = Vector3(bv.x * 0.37, clampf(bv.y * 0.78, -5.6, -1.8), bv.z * 0.37)
	_ref_sign("cruz" if n == (2 if half else 3) else ("alto_d" if shot.has("falta") else "lado_e" if s == 0 else "lado_d"), 1.3)
	if shot.has("falta"):
		hud.pop("CESTA E FALTA!", Hud.GOLD if s == 0 else Hud.CORAL)
	note("cesta %d de %d (%d a %d)" % [s, n, pts[0], pts[1]])
	Sfx.play("rede")
	var big: bool = shot.get("enterrada", false)
	if big or n == (2 if half else 3):
		exchange(shot.get("quem"), M[s], st, [["Boa leitura!", "Livre ali!"], ["Volta!", "Tô contigo!"]])
	if shot.has("tipo"):
		_stat(str(shot["tipo"]) + "_ok", s)
	hud.pop("ENTERRADA!" if big else "+%d" % n, Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.3 if big else 1.0)
	if s == 0:
		cheer(0.95 if big or n == 3 else 0.6)
	else:
		hype = maxf(hype, 0.55)
	crowd_reaction(bp, (0.95 if big or n == 3 else 0.6) if s == 0 else 0.52)
	if half and pts[s] >= 21:
		_end()
	elif half and golden:
		# prorrogação do 3x3: vence quem fizer 2 pontos primeiro
		if pts[s] - int(ot0[s]) >= 2:
			after(1.0, func() -> void:
				if st in ["cesta", "parada"]:
					_end())
	elif pts[0] != pts[1] and (golden or tm >= T_all) and not shot.has("falta"):
		after(1.0, func() -> void:
			if st in ["cesta", "parada"]:
				_end())


# ------------------------------------------------------------------ arremesso

func _worth(m: Mover) -> int:
	var far := arc(m.p, m.data["s"]) > 6.75
	return (2 if far else 1) if half else (3 if far else 2)


func _charge_begin(m: Mover) -> void:
	m.data["bal"] = m.v.length()
	m.data["cs"] = own_t
	if half and clear_need:
		charge = -1.0
		hud.pop("SAIA DO ARCO", Hud.WHITE)
		return
	if m.dist(goal_of(0)) < 3.0:
		charge = -1.0
		_layup(m, Ctl.sprint())
		return
	_jumper(m)


func _jumper(m: Mover) -> void:
	var g := goal_of(m.data["s"])
	m.face = g
	m.yaw = atan2(g.x - m.p.x, g.z - m.p.z)
	m.go(m.p)
	_gather(m, JUMPER, "suspensao")
	m.leap(0.26, 0.62)
	_contest(m)


## Quem marca de perto pula para o toco.
func _contest(m: Mover) -> void:
	for o: Mover in M[1 - int(m.data["s"])]:
		if o != ctl and o.dist(m.p) < 1.7 and not o.air() and rng.randf() < 0.35 + 0.4 * skill(o):
			after(rng.randf_range(0.18, 0.42), func() -> void: _jump_block(o))
			return


func _jump_block(o: Mover) -> void:
	if o.air() or own == o:
		return
	var height := 0.48 * float(o.a.fitness().power)
	o.leap(height,sqrt(2.0*height/9.8))
	o.act(Plays.BLOCK, 0.0, -1.0, null, 0.35, 1.2)
	o.data["blk"] = 0.55


func _defend(m: Mover, alt: bool) -> void:
	if alt:
		m.data["cool"] = 0.9
		_jump_block(m)
	else:
		_tackle(m)


func _shoot(m: Mover, _aim: float, pw: float, _head := false) -> void:
	if half and clear_need:
		return
	var s: int = m.data["s"]
	if m.dist(goal_of(s)) < (3.0 if m == ctl else 2.7):
		_layup(m, rng.randf() < 0.5)
		return
	var arc_shot := high_arc if m==ctl else (_contested(m) and m.dist(goal_of(s))<5.9 and skill(m)>0.56)
	high_arc = false
	var wait := 0.0
	var e := 0.0
	if m != ctl:
		# o robô junta os pés antes de subir: só a metade do embalo atrapalha
		m.data["bal"] = m.v.length() * 0.5
		m.data["cs"] = own_t
	var bal := float(m.data.get("bal", 0.0))
	var cs := float(m.data.get("cs", 9.0)) < 1.3 and bal < 2.4
	if m == ctl:
		e = absf(pw - 0.72)
		wait = maxf(0.0, 0.55 - pw * 0.92)
	else:
		_jumper(m)
		wait = 0.62
		e = absf(rng.randfn(0, 0.075 * (1.45 - skill(m))))
	pend = {"m": m, "t": wait, "f": func() -> void:
		var d := arc(m.p, s)
		var bias := 0.0
		var base := lerpf(0.60, 0.52, smoothstep(3.0, 7.0, d)) - 0.10 * maxf(0.0, d - 7.4)
		base *= 0.80 + 0.40 * skill(m)
		base -= 0.18 * _pressure(m)
		# quem arremessa correndo ou desequilibrado erra mais; quem recebe parado e solta logo acerta mais
		base -= 0.16 * smoothstep(2.4, 5.0, bal)
		if _contested(m):
			base -= 0.035 if arc_shot else 0.10
		if arc_shot:
			base -= 0.055*smoothstep(4.2,8.0,d)
			_stat("arco_alto",s)
		if cs:
			base += 0.06
		var good := byd(0.075, 0.055, 0.04) if m == ctl else 0.045
		if e < good:
			base += 0.24 if m == ctl else 0.08
			if m == ctl:
				hud.pop("NO TEMPO!", Hud.TEAL)
		elif e > 0.13:
			if m == ctl:
				# soltou cedo, a bola fica curta; tarde, passa do aro
				bias = (pw - 0.72) * 1.5
				hud.pop("CEDO" if pw < 0.72 else "TARDE", Hud.WHITE)
			else:
				base -= 0.34
		_launch(m, clampf(base, 0.03, 0.95), _time_for(d) + (0.18 if arc_shot else 0.0), false, bias)}


func _layup(m: Mover, run: bool) -> void:
	var s: int = m.data["s"]
	var g := goal_of(s)
	var dir := g - m.p
	dir.y = 0.0
	var dunk: bool = run and (str(ev["sexo"]) == "m" or skill(m) > 0.85) and m.dist(g) < 2.9 and m.v.length() > 2.4 and skill(m) > 0.45
	m.face = g
	m.yaw = atan2(dir.x, dir.z)
	var stop := g - dir.normalized() * (0.55 if dunk else 0.75)
	var tt := 0.40 if dunk else 0.38
	m.v = (stop - m.p) / tt * 0.95
	m.go(stop, 6.0)
	var one := dunk and (m.v.length() > 4.6 or rng.randf() < 0.3)
	_gather(m, (DUNK1 if one else DUNK) if dunk else LAY, ("cravada" if one else "dupla") if dunk else "bandeja")
	var extension := float(m.a.info.get("spec",{}).get("altura",1.95))*1.235
	m.leap(clampf(3.27-extension,0.60,0.87) if dunk else 0.46*float(m.a.fitness().power), tt)
	lay = true
	_contest(m)
	pend = {"m": m, "t": tt, "f": func() -> void:
		var p := (0.95 if dunk else 0.88) - (0.18 if dunk else 0.26) * _pressure(m) + 0.10 * (skill(m) - 0.6)
		_launch(m, p, 0.10 if dunk else 0.55, dunk)}


func aim_at(from: Vector3, g: Vector3, p: float, bias: float) -> Vector3:
	var dir := (g - from) * Vector3(1, 0, 1)
	dir = dir.normalized() if dir.length() > 0.05 else Vector3(0, 0, signf(g.z))
	# Perto e de frente, a tabela resgata mais bolas com o giro para trás.
	# Calibração do desvio em 34.800 tentativas com o mesmo voo e contatos.
	var bank := (1.0 - smoothstep(3.5, 5.5, (g + Vector3.UP * from.y).distance_to(from))) * smoothstep(0.65, 0.98, absf(dir.z))
	var sg := _sigma(p) * lerpf(0.925, 1.11, bank)
	return g + Vector3.UP * RIM + dir * (rng.randfn(0, sg) + bias) + dir.cross(Vector3.UP) * rng.randfn(0, sg * 0.55)


## A bola sai das mãos acima do aro. A pressão na subida afeta a precisão
## e um erro de poucos centímetros pode resultar em rebote no ferro.
func _dunk_target(g: Vector3, p: float) -> Vector3:
	var center := g + Vector3.UP * RIM
	var offset := (bp - center) * Vector3(1, 0, 1)
	bp = center + offset.limit_length(0.135) + Vector3.UP * maxf(0.22, bp.y - RIM)
	var sigma := lerpf(0.095, 0.036, smoothstep(0.50, 1.0, p))
	return center + Vector3(rng.randfn(0, sigma), 0, rng.randfn(0, sigma))


func _launch(m: Mover, p: float, T: float, dunk := false, bias := 0.0) -> void:
	var s: int = m.data["s"]
	var n := _worth(m)
	var g := goal_of(s)
	var to := _dunk_target(g, p) if dunk else aim_at(bp, g, p, bias)
	bv = _launch_v(bp, to, T)
	if dunk:
		bspin *= 0.24
	_let_go(m)
	rcv = null
	shot = {"s": s, "T": T, "t": 0.0, "to": to, "pts": n, "enterrada": dunk, "quem": m}
	# contato no arremesso
	for o: Mover in M[1 - s]:
		if o.dist(m.p) < 0.95 and not half_ft() and rng.randf() < (0.13 if lay else 0.07) * (1.0 if o != ctl or o.air() else 0.3):
			shot["falta"] = true
			var away := (m.p-o.p).normalized()
			m.contact(away*1.47,0.81,0.62)
			o.contact(-away*1.02,0.64,-0.35)
			tf[1 - s] += 1
			_stat("faltas", 1 - s)
			Sfx.play("apito", 0.7)
			break
	if st == "jogo":
		stats["chutes"][s] += 1
		_count(n, arc(m.p, s))
	note("arremesso %d de %.1f m (%.0f%%) %s" % [s, arc(m.p, s), p * 100, [bp, bv, to, T, bias]])
	Sfx.play("vento_passa", 0.4)


func half_ft() -> bool:
	return st == "ll"


func _count(n: int, d: float) -> void:
	var k := "tri" if n == (2 if half else 3) else ("perto" if d < 3.2 else "meia")
	shot["tipo"] = k
	_stat(k, int(shot["s"]))


func _quality(m: Mover) -> float:
	if half and clear_need:
		return 0.0
	var s: int = m.data["s"]
	var d := arc(m.p, s)
	if d > 8.3 or absf(goal_of(s).z) < absf(m.p.z) - 0.6:
		return 0.0
	var pr := _pressure(m)
	var q := 0.0
	if d < 2.7:
		q = 0.9
	elif d < 6.2:
		q = 0.22 * (1.0 - pr * 0.6)
	elif d > 6.8 and d < 7.7:
		q = 0.55 * (1.0 - pr * 0.7)
	if m != ctl:
		q *= byd(1.0, 1.35, 1.6) if s == 1 else 1.2
	# recebeu livre na jogada: arremessa de primeira
	if float(m.data.get("cst", 0.0)) > 0.0 and own_t < 1.2 and pr < 0.45 and (d < 2.7 or d > 6.8):
		q += 0.5
	return clampf(q + smoothstep(7.0, 13.0, float(poss[s])) * 0.6 if not half else q + smoothstep(5.0, 10.0, float(poss[s])) * 0.6, 0.0, 1.0)


## No 3x3 quem recupera a bola primeiro sai do arco.
func _ai_owner(dt: float) -> void:
	if half and clear_need and own != null and own != ctl and pend.is_empty():
		own.go(Vector3(own.p.x * 0.8, 0, -1.6), float(C["sprint"]))
		return
	if own != null and own != ctl and pend.is_empty() and fixo <= 0.0 and charge < 0.0:
		var s := int(own.data["s"])
		var pl: Dictionary = play[s]
		if not pl.is_empty() and pl.has("m") and rng.randf() < dt * 4.0:
			var r: Mover = pl["m"]
			var near: bool = str(pl["k"]) == "tres" or arc(r.p, s) < 3.4
			if r != own and near and _lane(own, r.p) > 1.1 and _pressure(r) < 0.45:
				r.data["cst"] = 1.6
				_pass(own, r)
				return
	super._ai_owner(dt)


func _ai_shape(dt: float) -> void:
	super._ai_shape(dt)
	var atk := int(own.data["s"]) if own != null else (int(shot["s"]) if not shot.is_empty() else -1)
	for m: Mover in all:
		# marcação desliza de lado, de frente para a bola
		m.slide = atk >= 0 and int(m.data["s"]) != atk
		if m.stance == "base" and m.slide:
			m.stance = "marca"
		elif m.stance == "marca" and not m.slide and float(m.data["scr"]) <= 0.0:
			m.stance = "base"
	if not shot.is_empty() and st == "jogo":
		_box_out()
	elif own != null and st == "jogo":
		_screen(dt)
	if own != null and st == "jogo":
		var s := int(own.data["s"])
		_espaco(s, dt)
		_run_play(s, dt)
		_team_defense(1 - s)
	if half:
		for m: Mover in all:
			m.goal.z = minf(m.goal.z, -0.4)


## Arremesso no ar: a defesa bloqueia o caminho do rebote e os altos de quem ataca entram no garrafão.
func _box_out() -> void:
	var s := int(shot["s"])
	var g := goal_of(s)
	var top := float(C["sprint"]) * 0.9
	# As funções seguem a ordem da escalação. Se o pivô arremessou,
	# o próximo disponível assume a disputa. No 3x3 um fica na cobertura.
	var ready: Array[Mover] = []
	for m: Mover in M[s]:
		if m != ctl and not m.busy() and float(m.data["stun"]) <= 0.0 and chase[s] != m:
			ready.append(m)
	var normal := 1 if half else 2
	var count := clampi(normal + (int(game_plan) if s == 0 else 0), 0, ready.size())
	for m: Mover in all:
		if m == ctl or m.busy() or float(m.data["stun"]) > 0.0 or chase[int(m.data["s"])] == m:
			continue
		var i: int = m.data["i"]
		if int(m.data["s"]) == s:
			var role := ready.size() - 1 - ready.find(m)
			if role < count:
				var x := [1.5, -1.5, 0.0][role] as float
				m.go(g + Vector3(x, 0, -signf(g.z) * (2.4 if role == 2 else 1.0)), top)
			else:
				m.go(Vector3((i % 2 * 2 - 1) * 1.9, 0, -0.65 if half else signf(g.z) * 1.5), top)
			m.face = g
			continue
		var o: Mover = pairs.get(m)
		if o == null:
			o = m
		var v := (g - o.p) * Vector3(1, 0, 1)
		var L := v.length()
		m.go(o.p + v.normalized() * minf(0.9, maxf(L - 1.3, 0.0)), top)
		m.face = g


# ------------------------------------------------------------------ jogadas, defesa e faltas

## Vagas do ataque armado: x para o lado e distância da cesta em direção ao meio. Quatro abertos e um perto do aro; no 3x3, dois abertos.
const VAGAS := [Vector2(-6.75, 0.3), Vector2(-5.6, 4.7), Vector2(0.0, 7.5), Vector2(5.6, 4.7), Vector2(6.75, 0.3), Vector2(-3.2, 7.0), Vector2(3.2, 7.0)]


## Espaçamento: cada um guarda uma vaga aberta longe da bola e dos colegas, o pivô fica do lado fraco perto do aro. Quem
## passa pode cortar para a cesta, e a vaga que ele deixa é reposta. Quando alguém infiltra, os outros abrem para o canto.
func _espaco(s: int, dt: float) -> void:
	if tat.modo == "contra" or prog(s, own.p) < (0.0 if half else 0.44):
		return
	var g := goal_of(s)
	var back := -signf(g.z)
	var pivo: Mover = M[s][int(C["n"]) - 1]
	if pivo == own:
		pivo = M[s][int(C["n"]) - 2]
	var usadas: Array[int] = []
	var gente: Array[Mover] = []
	for m: Mover in M[s]:
		if m == own or m == ctl and s == 0 or m.busy() or float(m.data["stun"]) > 0.0 or float(m.data["scr"]) > 0.0:
			continue
		gente.append(m)
	# quem já está mais perto de uma vaga escolhe primeiro
	gente.sort_custom(func(a: Mover, b: Mover) -> bool: return int(a.data["i"]) < int(b.data["i"]))
	var dentro := own.data.has("infiltra") or arc(own.p, s) < 5.0
	for m: Mover in gente:
		var corta := float(m.data["run"]) > 0.25
		if m == pivo and not half:
			# lado fraco: embaixo do aro ou na cabeça do garrafão, conforme a bola
			var fraco := -signf(own.p.x + 0.01)
			var alto := fmod(t * 0.13 + float(m.data["ph"]), 1.0) < 0.42 and not dentro
			var q := Vector3(fraco * (1.4 if alto else 2.7), 0, g.z + back * (4.7 if alto else 0.9))
			if corta:
				q = Vector3(g.x + signf(own.p.x) * 0.9, 0, g.z + back * 1.2)
			_vai(m, q, corta)
			continue
		if corta:
			# corte: por trás do marcador até o aro; no fim da corrida repõe uma vaga
			_vai(m, Vector3(signf(m.p.x) * 0.7, 0, g.z + back * 1.0), true)
			m.data.erase("vaga")
			continue
		var melhor := -1
		var nota := 1e9
		var antes := int(m.data.get("vaga", -1))
		for i in VAGAS.size():
			if i in usadas:
				continue
			var v: Vector2 = VAGAS[i]
			var c := Vector3(v.x, 0, g.z + back * v.y)
			var db := own.dist(c)
			var n := m.dist(c) * 0.55 + maxf(0.0, 5.2 - db) * 2.6 - (1.6 if i == antes else 0.0) + (0.9 if i >= 5 else 0.0)
			if dentro:
				n += 0.6 * v.y          # a bola entrou: abre para o canto e para a ala
			for o: Mover in gente:
				if o != m and o.data.has("vaga") and int(o.data["vaga"]) != i:
					var w: Vector2 = VAGAS[int(o.data["vaga"])]
					n += maxf(0.0, 4.0 - w.distance_to(v)) * 0.9
			if n < nota:
				nota = n
				melhor = i
		m.data["vaga"] = melhor
		usadas.append(melhor)
		var v2: Vector2 = VAGAS[melhor]
		var to := Vector3(v2.x, 0, g.z + back * v2.y)
		# parado na vaga ele não é poste: finge que entra e volta para receber
		var ciclo := fmod(t * 0.27 + float(m.data["ph"]), 1.0)
		if ciclo < 0.20 and m.dist(to) < 2.4 and not dentro:
			to += (g - to).normalized() * 1.9
		_vai(m, to, false)


func _vai(m: Mover, to: Vector3, corta: bool) -> void:
	var d := m.dist(to)
	m.go(to, float(C["sprint"]) * 0.88 if corta else lerpf(1.8, float(C["run"]), smoothstep(0.6, 4.0, d)))
	m.face = own.p

func _pick_dir(d: Vector2) -> String:
	if d.length() < 0.3:
		return "pick"
	if absf(d.x) > absf(d.y):
		return "iso" if d.x < 0.0 else "corte"
	return "pick" if d.y > 0.0 else "tres"


func _call(s: int, k: String) -> void:
	play[s] = {"k": k, "t": 0.0}
	called[s] = true
	if s == 0:
		hud.pop(PLAYS[k], Hud.TEAL, Vector2(hud.W * 0.5, hud.H * 0.22), 1.2)
	note("jogada %d %s" % [s, k])


## Quem marca a bola trombou no corta-luz: troca (a defesa segue inteira) ou fica preso um instante.
func _screened(d: Mover) -> void:
	if d == ctl and int(d.data["s"]) == 0:
		scr_sw = 0.75
		scr_d = d
		return
	var sw := 0.5 if int(d.data["s"]) == 0 else 0.30 + 0.45 * lv()
	if rng.randf() >= sw:
		d.data["stun"] = 0.55


## Os quatro companheiros de quem tem a bola seguem a jogada chamada.
func _run_play(s: int, dt: float) -> void:
	var pl: Dictionary = play[s]
	if pl.is_empty():
		# o rival chama uma jogada quando passa do meio da quadra
		if s == 1 and not called[1] and own_t > 1.0 and prog(1, own.p) > 0.5:
			var r := rng.randf()
			_call(1, "pick" if r < 0.4 else ("iso" if r < 0.58 else ("corte" if r < 0.78 else "tres")))
		return
	pl["t"] = float(pl["t"]) + dt
	if float(pl["t"]) > 7.0:
		play[s] = {}
		return
	var g := goal_of(s)
	var back := -signf(g.z)
	var side := signf(own.p.x + 0.001)
	var sp := float(C["sprint"])
	var mates: Array = M[s].filter(func(m: Mover) -> bool: return m != own and not m.busy() and float(m.data["stun"]) <= 0.0)
	match str(pl["k"]):
		"iso":
			# todos abrem para o lado fraco e deixam o um contra um
			var spots := [Vector2(-side * 6.4, 0.9), Vector2(-side * 5.0, 5.4), Vector2(-side * 2.4, 7.6), Vector2(side * 6.6, 0.9)]
			for i in mates.size():
				var m: Mover = mates[i]
				var q: Vector2 = spots[i % spots.size()]
				m.go(Vector3(q.x, 0, g.z + back * q.y), sp * 0.9)
		"corte":
			# o mais longe da bola desce pelo fundo e corta por baixo da cesta
			if not pl.has("m"):
				var far: Mover = null
				for m: Mover in mates:
					if far == null or absf(m.p.x - own.p.x) > absf(far.p.x - own.p.x):
						far = m
				pl["m"] = far
			var c: Mover = pl["m"]
			if c != null and mates.has(c):
				var sx := signf(c.p.x + 0.001)
				var to := Vector3(sx * 5.4, 0, g.z + back * 0.6) if float(pl["t"]) < 1.4 else Vector3(-sx * 0.9, 0, g.z + back * 1.1)
				c.go(to, sp)
		"tres":
			# dois nos cantos e um no topo, para o passe e o arremesso de primeira
			var spots := [Vector2(-6.5, 1.0), Vector2(6.5, 1.0), Vector2(0.0, 7.5), Vector2(-4.8, 5.6)]
			if half:
				spots = [Vector2(-6.4, 1.0), Vector2(6.4, 1.0)]
			for i in mates.size():
				var m: Mover = mates[i]
				var q: Vector2 = spots[i % spots.size()]
				m.go(Vector3(q.x, 0, g.z + back * q.y), sp)
			if not pl.has("m") and float(pl["t"]) > 1.3 and not mates.is_empty():
				var best: Mover = null
				for m: Mover in mates:
					if best == null or _pressure(m) < _pressure(best):
						best = m
				pl["m"] = best


## Defesa por zona 2-3 (no 3x3, 1-2) e ajuda na individual quando o marcador é batido.
func _team_defense(d: int) -> void:
	var g := goal_of(1 - d)
	var back := -signf(g.z)
	var press_m := _nearest(d, own.p, ctl if d == 0 else null)
	var sp := float(C["sprint"]) * (_pace(d) if d == 1 else 1.0)
	if defz[d] == "zona":
		var spots := [Vector2(1.9, 5.4), Vector2(-1.9, 5.4), Vector2(2.9, 1.5), Vector2(-2.9, 1.5), Vector2(0.0, 1.0)]
		if half:
			spots = [Vector2(0.0, 5.6), Vector2(2.2, 1.6), Vector2(-2.2, 1.6)]
		for m: Mover in M[d]:
			if m == press_m or (m == ctl and d == 0) or m.busy() or float(m.data["stun"]) > 0.0:
				continue
			var q: Vector2 = spots[int(m.data["i"]) % spots.size()]
			m.go(Vector3(q.x + own.p.x * 0.3, 0, g.z + back * q.y), sp * 0.9)
			m.face = own.p
		return
	if press_m == null or arc(own.p, 1 - d) > 4.6 or press_m.dist(own.p) < 1.4:
		return
	if Vector2(press_m.p.x - g.x, press_m.p.z - g.z).length() < Vector2(own.p.x - g.x, own.p.z - g.z).length():
		return
	# o marcador ficou para trás: o mais perto sai do seu homem e fecha o caminho
	var help: Mover = null
	for m: Mover in M[d]:
		if m == press_m or (m == ctl and d == 0) or m.busy() or float(m.data["stun"]) > 0.0:
			continue
		if help == null or m.dist(own.p) < help.dist(own.p):
			help = m
	if help != null:
		help.go(own.p.lerp(Vector3(g.x, 0, g.z), 0.35), sp)
		help.face = own.p


func _ai_defense_pick() -> void:
	defz[1] = "zona" if not half and rng.randf() < 0.20 + 0.20 * lv() else "indiv"


## Alguém de frente, perto e no ar (ou com os braços para cima) contesta o arremesso.
func _contested(m: Mover) -> bool:
	var g := goal_of(int(m.data["s"]))
	var fw := (g - m.p) * Vector3(1, 0, 1)
	fw = fw.normalized() if fw.length() > 0.05 else Vector3(0, 0, -1)
	for o: Mover in M[1 - int(m.data["s"])]:
		var v := (o.p - m.p) * Vector3(1, 0, 1)
		if v.length() < 1.4 and v.normalized().dot(fw) > 0.3 and (o.air() or float(o.data["blk"]) > 0.0 or o.stance == "marca"):
			return true
	return false


## Tentativa de roubo: além do sorteio do roubo, a mão no braço vira falta (mais vezes por trás).
func _tackle(m: Mover, slide := false) -> void:
	var o := own
	super._tackle(m, slide)
	if o == null or own != o or int(o.data["s"]) == int(m.data["s"]) or st != "jogo" or safe > 0.0 or m.dist(o.p) > 1.5:
		return
	var beh := (o.p - m.p).normalized().dot(Vector3(sin(o.yaw), 0, cos(o.yaw)))
	var ch := (0.10 + 0.14 * maxf(beh, 0.0)) * (1.0 if m == ctl and not Ctl.bot_on else 0.42)
	if rng.randf() < ch:
		_bfoul(m, o)


## Falta pessoal fora do arremesso: reposição na lateral ou, com o time no bônus, dois lances livres.
func _bfoul(m: Mover, o: Mover) -> void:
	var fs: int = m.data["s"]
	var s := 1 - fs
	tf[fs] += 1
	_stat("faltas", fs)
	_ref_sign("alto_d", 1.4)
	Sfx.play("apito")
	o.data["stun"] = 0.5
	m.data["stun"] = 0.6
	var axis := (o.p-m.p).normalized()
	var speed := maxf(0.0,(m.v-o.v).dot(axis))
	if not _clash(m,o,speed,speed <= 4.3):
		m.contact(-axis*clampf(0.75+speed*0.18,0.75,2.1),0.75,0.3)
		if speed > 4.3 and not o.air():
			o.body_fall((axis*1.75+o.v*0.27).limit_length(3.15),1.6)
		else:
			o.contact(axis*clampf(0.95+speed*0.2,0.9,2.2),0.7,-0.55)
	note("falta de %d (%d no período)" % [fs, tf[fs]])
	var lim := 7 if half else 5
	if int(tf[fs]) >= lim:
		hud.pop("FALTA · BÔNUS: 2 LANCES", Hud.GOLD if s == 0 else Hud.CORAL, Vector2(-1, -1), 1.3)
		pend = {}
		safe = 1.0
		ftq = {"s": s, "m": o}
	else:
		hud.pop("FALTA", Hud.GOLD if s == 0 else Hud.CORAL)
		_restart(s, Vector3(signf(o.p.x + 0.01) * HW, 0, o.p.z), "lateral")


## 3x3 empatado no tempo: prorrogação em que vence quem fizer 2 pontos primeiro.
func _tied() -> void:
	if not half:
		super._tied()
		return
	Sfx.play("apito")
	golden = true
	ot0 = pts.duplicate()
	hud.say("PRORROGAÇÃO", "Vence quem fizer 2 pontos primeiro", Hud.GOLD, 2.0)


## Corta-luz: um dos altos para ao lado de quem marca a bola e depois rola para a cesta.
func _screen(dt: float) -> void:
	scr_t -= dt
	var s: int = own.data["s"]
	var big: Mover = M[s][int(C["n"]) - 1]
	if big == own or big == ctl:
		return
	if float(big.data["scr"]) > 0.0:
		big.go(big.p)
		big.stance = "marca"
		if float(big.data["scr"]) < 0.08:
			big.data["scr"] = 0.0
			big.data["run"] = 1.6
		return
	var want: bool = str(play[s].get("k", "")) == "pick" and float(play[s].get("t", 0.0)) > 0.4
	if scr_t < -4.0:
		scr_t = rng.randf_range(2.0, 4.5)
	if want:
		if arc(own.p, s) < 4.0 or prog(s, own.p) < 0.4:
			return
	elif scr_t > 0.0 or arc(own.p, s) < 5.0 or prog(s, own.p) < 0.5:
		return
	var d: Mover = _nearest(1 - s, own.p)
	if d.dist(own.p) > 2.6:
		return
	var side := 1.0 if own.p.x < 0.0 else -1.0
	var at := d.p + Vector3(side * 0.75, 0, dz(s) * 0.1)
	big.go(at, float(C["sprint"]))
	if big.dist(at) < 0.45:
		big.data["scr"] = 0.95
		big.v = Vector3.ZERO
		scr_t = rng.randf_range(4.0, 7.0)
		if want:
			play[s]["m"] = big
		_screened(d)


func _bot_charge() -> float:
	return clampf(0.72 + rng.randfn(0, 0.07), 0.4, 0.98)


func _match() -> void:
	tf = [0, 0]
	tf_per = 0
	play = [{}, {}]
	called = [false, false]
	defz = ["indiv", "indiv"]
	ot0 = [0, 0]
	scr_sw = -1.0
	ftq = {}
	super._match()
	_ai_defense_pick()


func _bot(dt: float) -> void:
	super._bot(dt)
	if st == "jogo" and own != null:
		# chama uma jogada no começo da posse; na defesa às vezes troca para zona; no corta-luz às vezes troca
		if own == ctl and not called[0] and own_t > 0.7 and pend.is_empty() and charge < 0.0:
			Ctl.bot_btn = {"l": true}
			Ctl.bot_dir = [Vector2(0, 1), Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2.ZERO][rng.randi() % 5]
		elif int(own.data["s"]) == 1 and rng.randf() < dt * 0.03:
			Ctl.bot_btn["l"] = true
		if scr_sw > 0.0:
			if not _bq.has("sw"):
				_bq["sw"] = rng.randf() < 0.6
			Ctl.bot_btn["y"] = bool(_bq["sw"]) and scr_sw < 0.5
		else:
			_bq.erase("sw")
	if st == "ll":
		if int(ft["s"]) == 0 and str(ft["fase"]) == "mira" and pend.is_empty() and float(ft["t"]) > 1.2:
			if charge < 0.0:
				_bq["ll"] = _bot_charge()
			Ctl.bot_btn["x"] = (charge < 0.0 and fmod(t, 0.2) < 0.1) or charge >= 0.0 and charge < float(_bq["ll"])
		return
	if half and clear_need and own == ctl and own != null and st == "jogo":
		Ctl.bot_btn = {}
		Ctl.bot_dir = Vector2(0, -1)


# ------------------------------------------------------------------ câmera e placar

func _cams() -> void:
	if st == "ll":
		var g := goal_of(int(ft["s"]))
		var b := -signf(g.z)
		cam.to(Vector3(2.6, 2.5, g.z + b * 8.4), g + Vector3(0, 2.2, 0), 42, 3.0)
		return
	if not half:
		if st == "cesta":
			var g := goal_of(int(shot["s"]))
			cam.to(Vector3(g.x + 4.4, 2.6, g.z + 6.4), g + Vector3(0, 2.3, 0), 40, 3.0)
			return
		super._cams()
		return
	var f := own.p if own != null else bp
	var c: Array = C["cam"]
	cam.to(Vector3(f.x * 0.45, float(c[0]), maxf(f.z, -6.0) * 0.5 + 6.4), Vector3(f.x * 0.55, 1.0, f.z * 0.5 - 4.4), float(c[2]), 2.6)


func _hud(h: Hud) -> void:
	super._hud(h)
	if interval_active():
		return
	if phase == "play" and st != "pen":
		var lim := 7 if half else 5
		var ft := "Faltas  %d · %d" % [tf[0], tf[1]]
		h.text(Vector2(h.W * 0.5, 160), ft, 19, Hud.WHITE, "texto_forte", 0, 4)
		var dtx := "Defesa: %s" % (("zona 1-2" if half else "zona 2-3") if defz[0] == "zona" else "individual")
		var ptx: String = ("Jogada: " + PLAYS[play[0]["k"]]) if not (play[0] as Dictionary).is_empty() else ""
		h.text(Vector2(48, h.H - 116), dtx + ("   " + ptx if ptx != "" else ""), 19, Hud.WHITE, "texto_forte", -1, 4)
		if int(tf[1]) >= lim:
			h.text(Vector2(h.W * 0.5, 184), "Rival estourou as faltas: cada falta dele vale 2 lances", 18, Hud.GOLD, "texto_forte", 0, 4)
		elif int(tf[0]) >= lim:
			h.text(Vector2(h.W * 0.5, 184), "Seu time estourou as faltas: cuidado no roubo", 18, Hud.CORAL, "texto_forte", 0, 4)
		if scr_sw > 0.0:
			h.hint("CORTA-LUZ!  {y} troca de marcação", h.H * 0.3, 28)
	if phase == "play" and st == "ll" and int(ft["s"]) == 0 and str(ft["fase"]) == "mira":
		h.hint("Segure {x} e solte na faixa verde", h.H - 90, 26)
	if phase == "play" and st == "jogo" and own != null:
		var lim := 12.0 if half else 15.0
		var r := clampf(1.0 - float(poss[own.data["s"]]) / lim, 0.0, 1.0) * (12.0 if half else 24.0)
		h.text(Vector2(h.W * 0.5, 132), "Posse %d" % ceili(r), 24, Hud.CORAL if r < 5.0 else Hud.WHITE, "texto_forte", 0, 5)
		if ctl != null and own == ctl and charge >= 0.0 and draw_anim:
			var c := _spt(ctl.p + Vector3(0, 2.15 + ctl.y, 0))
			var lab := "DESEQUILIBRADO" if float(ctl.data.get("bal", 0.0)) > 3.4 else ("CONTESTADO" if _contested(ctl) else ("MARCADO" if _pressure(ctl) > 0.55 else "LIVRE"))
			h.text(c + Vector2(0, -96), lab, 20, Hud.TEAL if lab == "LIVRE" else Hud.CORAL, "texto_forte", 0, 4)
		if half and clear_need and own.data["s"] == 0:
			h.text(Vector2(h.W * 0.5, h.H * 0.26), "Leve a bola para fora do arco", 30, Hud.GOLD, "texto_forte", 0, 6)
