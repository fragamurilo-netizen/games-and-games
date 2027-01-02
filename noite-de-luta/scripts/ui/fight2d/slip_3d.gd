extends RefCounted
## A cabeça que sai da linha do soco, com o corpo inteiro atrás dela. Na luta de boxe jogada o motor diz onde cada cabeça está
## (`boxing_slip.gd`, em metros de um atleta de 1,78 m: x para o outro, y para a própria esquerda, z para baixo). Aqui a bacia
## acha o lugar de onde o tronco, sem mudar de tamanho, alcança esse ponto: de lado o peso passa para a perna daquele lado e o
## ombro oposto vem na frente; por baixo os joelhos dobram e a bacia vai para trás; no recuo o peso senta na perna de trás. Os
## pés ficam onde estão, e as luvas seguem o queixo.
##
## É a pose de onde o soco sai: a resposta nasce do corpo já fora da linha e se desfaz dentro do próprio soco.
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Reel := preload("res://scripts/ui/fight2d/reel_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
## Da parte de lado, quanto a bacia leva; o resto é o tronco que tomba.
const SIDE_HIP := 0.34
## Quanto a bacia vai com a cabeça para a frente ou para trás, e quanto recua a cada palmo que ela desce.
const WITH := 0.30
const SIT := 0.42
## Até onde a coxa deixa a bacia baixar, em pernas.
const LOWEST := 0.30
## Giro do tronco e da bacia com a cabeça toda de um lado, em radianos.
const TURN := 0.50
const PELVIS := 0.20
## Onde a luva fica junto do queixo: à frente, para o lado e abaixo do centro da cabeça, em U.
const CHEEK := Vector3(0.62, 0.40, 0.50)

static var _still: Reel.Body = Reel.Body.new()


## Quanto cada luva sobe para o rosto com a cabeça parada (a da frente e a de trás). No ringue não há queda para vigiar, e as
## mãos moram no alto; quem vive do contra-ataque chama com a da frente baixa.
static func guard_of(r: Rig2D) -> Vector2:
	match String(r.style_motion.boxing_style):
		"contra":
			return Vector2(0.18, 0.78)
		"distancia":
			return Vector2(0.52, 0.80)
	return Vector2(0.72, 0.84)


## A pose do atleta com a cabeça onde o motor a pôs e as luvas na guarda de ringue. `ahead` é a frente dele no chão.
static func over(place: Vector3, fall: float, r: Rig2D, g: PackedVector3Array, line: Array, u: float, ahead: Vector3) -> Dictionary:
	var gone := place.length()
	var left := Vector3.UP.cross(ahead)
	# Quem errou o soco tomba atrás dele.
	var off := Vector3(place.x / 0.215 + 0.72 * fall, place.y / 0.215, place.z / 0.215 + 0.34 * fall)
	var go := (ahead * off.x + left * off.y + Vector3.DOWN * off.z) * u
	var spine := g[HEAD] - g[HIP]
	var long := spine.length()
	var head := g[HEAD] + go
	var hip := g[HIP] + (ahead * (WITH * off.x - SIT * maxf(0.0, off.z)) + left * SIDE_HIP * off.y) * u
	var leg := g[HP].distance_to(g[LooseBody.KN]) + g[LooseBody.KN].distance_to(g[LooseBody.AN])
	var flat := Vector2(head.x - hip.x, head.z - hip.z).length()
	# A bacia desce só o que o tronco tombado não resolve.
	hip.y = clampf(head.y - sqrt(maxf(0.04, long * long - flat * flat)), g[HIP].y - LOWEST * leg, g[HIP].y)
	var lean := Quaternion(spine / long, (head - hip).normalized())
	var wing := clampf(off.y / 1.12, -1.0, 1.0)
	var ribs := Quaternion((head - hip).normalized(), TURN * wing) * lean
	var pelvis := Quaternion(Vector3.UP, PELVIS * wing) * Quaternion.IDENTITY.slerp(lean, 0.42)
	var p := g.duplicate()
	p[HIP] = hip
	p[NECK] = hip + lean * (g[NECK] - g[HIP])
	# O pescoço devolve parte do tombo: os olhos ficam no outro.
	var nape := Quaternion.IDENTITY.slerp(lean, 0.72)
	p[HEAD] = p[NECK] + nape * (g[HEAD] - g[NECK])
	for s in 2:
		p[HP + s] = hip + pelvis * (g[HP + s] - g[HIP])
		p[SH + s] = p[NECK] + ribs * (g[SH + s] - g[NECK])
	Reel._legs(_still, r, p, g, u, Vector2(-1, 0))
	var near := smoothstep(0.05, 0.20, gone)
	var keep := guard_of(r)
	var front := 0 if (r.lead() == "n") == (r.dir > 0.0) else 1
	var tired := 1.0 - 0.35 * clampf(r.winded, 0.0, 1.0)
	for s in 2:
		var out := left * (-1.0 if s == 0 else 1.0)
		var up := maxf((keep.x if s == front else keep.y) * tired, 0.84 * near)
		var hand := p[NECK] + ribs * (g[WR + s] - g[NECK])
		hand = hand.lerp(p[HEAD] + (ahead * CHEEK.x + out * CHEEK.y + Vector3.DOWN * CHEEK.z) * u, up)
		var guide := (ribs * (g[EL + s] - (g[SH + s] + g[WR + s]) * 0.5)).lerp((Vector3.DOWN + out * 0.35) * 0.7 * u, 0.72 * up)
		var arm := Motion.solve(p[SH + s], p[SH + s] + ribs * (g[EL + s] - g[SH + s]), hand, guide, g[SH + s].distance_to(g[EL + s]), g[EL + s].distance_to(g[WR + s]), 0.1, 1.0)
		p[EL + s] = arm[0]
		p[WR + s] = arm[1]
	var skull := Quaternion.IDENTITY.slerp(lean, 0.45)
	if skull.w < 0.0:
		skull = -skull
	return {"points": p, "spine": [pelvis * (line[0] as Vector3), ribs * (line[1] as Vector3)], "roll": 0.0, "gaze": Vector3.ZERO, "palms": Vector3.ZERO, "w": 0.0,
		"air": float(line[2]), "turn": skull.get_axis() * skull.get_angle() if skull.get_angle() > 0.0001 else Vector3.ZERO, "stem": g[HEAD] - g[NECK]}
