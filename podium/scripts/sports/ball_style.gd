extends RefCounted
## O mesmo perfil vale para a escolha do pé, o primeiro toque e a batida.
## Lê a ficha atual do atleta, inclusive após uma substituição, sem sortear.

static func left(m: Mover) -> bool:
	return m.a.info.get("pe", m.a.info.get("mao", "D")) == "E"


## A bola fora do centro obriga a usar a perna mais próxima.
static func receiving_foot(m: Mover, ball: Vector3) -> String:
	var x := (Basis(Vector3.UP, -m.yaw) * (ball - m.p)).x
	return "pe_e" if (left(m) if absf(x) < 0.16 else x > 0.0) else "pe_d"


## Penalidade gradual. O domínio da perna de apoio melhora com a técnica.
static func weak(m: Mover, foot: String, skill: float) -> float:
	if foot.is_empty() or (foot == "pe_e") == left(m):
		return 0.0
	return lerpf(1.0, 0.30, clampf(skill, 0.0, 1.0))


## Perda de precisão se soltar sem terminar de girar ou em desequilíbrio lateral.
static func strain(m: Mover, target: Vector3, skill: float) -> float:
	var dir := (target - m.p).slide(Vector3.UP).normalized()
	var front := Vector3(sin(m.yaw), 0, cos(m.yaw))
	var turn := 1.0 - smoothstep(-0.8, 0.72, front.dot(dir))
	var lateral := smoothstep(1.9, 6.2, absf(m.v.dot(dir.cross(Vector3.UP))))
	return (turn * 0.22 + lateral * 0.14) * lerpf(1.0, 0.4, clampf(skill, 0.0, 1.0))


static func cadence(m: Mover) -> float:
	var style := Atributos.estilo(m.a.info)
	return 1.0 + (0.50 - float(style.ritmo)) * 0.22


## O jogador de transição firma o passe. O estrategista dá mais peso à recepção.
static func pace(m: Mover) -> float:
	var style := Atributos.estilo(m.a.info)
	return 1.0 + (float(style.ritmo) - 0.50) * 0.095 + (float(style.agr) - 0.50) * 0.07


static func cut_side(m: Mover, right_space: float, left_space: float, by_hand := false) -> float:
	var prefers_left: bool = m.a.info.get("mao", "D") == "E" if by_hand else left(m)
	var bias := -1.0 if prefers_left else 1.0
	return 1.0 if right_space + bias * 0.18 > left_space else -1.0
