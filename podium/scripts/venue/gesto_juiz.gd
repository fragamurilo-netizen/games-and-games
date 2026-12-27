class_name GestoJuiz
extends RefCounted
## Sinais dos árbitros: para cada instante do gesto, onde fica cada mão, para onde vão os dedos e a palma. Espaço do atleta
## (x = esquerda dele, y = alto, z = frente), num corpo de 1,75 m. Quem usa mistura isso no corpo com `aplica`.
##
## Nomes terminados em _e ou _d escolhem o braço: alto (ponto, falta), lado (lado de quem saca ou vence), baixo (aponta o chão,
## bola dentro), yuko (45° para baixo), vence (braço em direção ao vencedor), varre (autoriza o saque), cesta (dois pontos).
## Sem lado: frente (parar), dupla (toque dos dois), cruz (acabou), conta (contagem do nocaute), osae (imobilização), abana
## (escapou), roda (falta de combatividade, andar), fora (bola fora), desvio (tocou no bloqueio), tres (cesta de três), tempo.


static func maos(g: String, u: float) -> Dictionary:
	var s := 1.0 if g.ends_with("_e") else -1.0
	var m := "mao_e" if s > 0.0 else "mao_d"
	match g.trim_suffix("_e").trim_suffix("_d"):
		"alto":
			return {m: [Vector3(s * 0.23, 2.09, 0.07), Vector3(0, 1, 0), Vector3(0, 0, 1)]}
		"lado":
			return {m: [Vector3(s * 0.84, 1.45, 0.09), Vector3(s, 0, 0.08), Vector3(0, -1, 0)]}
		"baixo":
			return {m: [Vector3(s * 0.50, 0.96, 0.44), Vector3(s * 0.45, -0.75, 0.5), Vector3(-s * 0.3, -0.5, -0.6)]}
		"yuko":
			return {m: [Vector3(s * 0.66, 1.02, 0.14), Vector3(s * 0.75, -0.66, 0.08), Vector3(-s * 0.66, -0.75, 0)]}
		"vence":
			return {m: [Vector3(s * 0.66, 1.76, 0.22), Vector3(s * 0.8, 0.6, 0.15), Vector3(-s * 0.3, 0.4, 0.8)]}
		"varre":
			# braço estendido do lado de quem saca, que dobra até o peito
			var v := smoothstep(0.32, 0.85, u)
			return {m: [Vector3(s * lerpf(0.82, -0.04, v), lerpf(1.44, 1.38, v), lerpf(0.12, 0.36, v) + 0.16 * sin(PI * v)), Vector3(s * cos(PI * v), 0, 0.15 + 0.7 * sin(PI * v)).normalized(), Vector3(-s * sin(PI * v), 0, cos(PI * v))]}
		"cesta":
			# braço no alto e punho que cai, como quem marca dois pontos
			var v := smoothstep(0.30, 0.48, u)
			return {m: [Vector3(s * 0.22, 2.02 - 0.05 * v, 0.12 + 0.07 * v), Vector3(0, lerpf(1.0, -0.55, v), lerpf(0.05, 0.8, v)).normalized(), Vector3(0, lerpf(0.0, -0.8, v), lerpf(1.0, -0.5, v)).normalized()]}
		"frente":
			return {"mao_d": [Vector3(-0.13, 1.44, 0.64), Vector3(0, 1, 0.12), Vector3(0, 0, 1)]}
		"dupla":
			return {"mao_e": [Vector3(0.36, 1.76, 0.16), Vector3(0, 1, 0), Vector3(0, 0, 1)], "mao_d": [Vector3(-0.36, 1.76, 0.16), Vector3(0, 1, 0), Vector3(0, 0, 1)]}
		"tres":
			return {"mao_e": [Vector3(0.24, 2.09, 0.08), Vector3(0, 1, 0), Vector3(0, 0, 1)], "mao_d": [Vector3(-0.24, 2.09, 0.08), Vector3(0, 1, 0), Vector3(0, 0, 1)]}
		"fora":
			return {"mao_e": [Vector3(0.27, 1.68, 0.24), Vector3(0, 1, -0.1), Vector3(0, 0, -1)], "mao_d": [Vector3(-0.27, 1.68, 0.24), Vector3(0, 1, -0.1), Vector3(0, 0, -1)]}
		"desvio":
			# a palma de uma mão raspa a ponta dos dedos da outra
			var v := sin(u * 7.5)
			return {"mao_e": [Vector3(0.12, 1.28, 0.40), Vector3(0, 1, 0), Vector3(-1, 0, 0)], "mao_d": [Vector3(0.02 + 0.10 * v, 1.49, 0.41), Vector3(1, 0, 0), Vector3(0, -1, 0)]}
		"tempo":
			return {"mao_e": [Vector3(0.10, 1.45, 0.38), Vector3(-1, 0, 0), Vector3(0, -1, 0)], "mao_d": [Vector3(-0.02, 1.24, 0.38), Vector3(0, 1, 0), Vector3(1, 0, 0)]}
		"cruz":
			var v := absf(cos(u * 4.6))
			return {"mao_e": [Vector3(lerpf(-0.09, 0.42, v), 1.90 - 0.06 * v, 0.24), Vector3(-0.35, 1, 0), Vector3(0, 0, 1)], "mao_d": [Vector3(lerpf(0.09, -0.42, v), 1.90 - 0.06 * v, 0.28), Vector3(0.35, 1, 0), Vector3(0, 0, 1)]}
		"conta":
			# a mão bate o tempo diante do caído a cada número
			var v := exp(-u * 7.0)
			return {"mao_d": [Vector3(-0.20, 1.62 + 0.30 * (1.0 - v), 0.50 - 0.16 * (1.0 - v)), Vector3(0, 1, 0.3 * v), Vector3(0, -0.2, 1)]}
		"osae":
			return {"mao_d": [Vector3(-0.08, 1.16, 0.62), Vector3(0, -0.35, 1), Vector3(0, -1, -0.35)]}
		"abana":
			return {"mao_d": [Vector3(-0.08 + 0.24 * sin(u * 11.0), 1.16, 0.60), Vector3(0.35 * cos(u * 11.0), -0.3, 1), Vector3(0, -1, -0.3)]}
		"roda":
			var c := Vector2(cos(u * 10.0), sin(u * 10.0)) * 0.085
			return {"mao_e": [Vector3(0.05, 1.27 + c.y, 0.33 + c.x), Vector3(-1, 0, 0.1), Vector3(0, 0, -1)], "mao_d": [Vector3(-0.05, 1.27 - c.y, 0.33 - c.x), Vector3(1, 0, 0.1), Vector3(0, 0, -1)]}
	return {}


## Põe o sinal no corpo. st guarda o que cada mão fazia, para um gesto emendar no outro sem salto; w é o peso pedido agora.
static func aplica(a: Athlete, st: Dictionary, g: String, u: float, w: float, dt: float, com_objeto := false) -> void:
	var k := a.hip_h / 0.95
	var quer := maos(g, u) if g != "" else {}
	var tem: Dictionary = st.get("maos", {})
	var ik := {}
	for m: String in ["mao_e", "mao_d"]:
		var e: Dictionary = tem.get(m, {"w": 0.0})
		var alvo := w if quer.has(m) else 0.0
		e["w"] = move_toward(float(e["w"]), alvo, dt * 5.0)
		if quer.has(m):
			var q: Array = quer[m]
			var f := 1.0 if not e.has("pos") or float(e["w"]) < 0.06 else 1.0 - exp(-dt * 16.0)
			e["pos"] = (q[0] as Vector3) if f >= 1.0 else (e["pos"] as Vector3).lerp(q[0], f)
			e["dedos"] = (q[1] as Vector3) if f >= 1.0 else (e["dedos"] as Vector3).lerp(q[1], f)
			e["palma"] = (q[2] as Vector3) if f >= 1.0 else (e["palma"] as Vector3).lerp(q[2], f)
		tem[m] = e
		if float(e["w"]) > 0.002 and e.has("pos"):
			var sg := 1.0 if m == "mao_e" else -1.0
			# cotovelo para baixo nos sinais à frente do peito, para fora quando o braço sobe
			var alta := smoothstep(1.50, 1.95, (e["pos"] as Vector3).y)
			var h := {"pos": (e["pos"] as Vector3) * k, "w": smoothstep(0.0, 1.0, float(e["w"])), "polo": Vector3(sg, lerpf(-0.9, 0.0, alta), -0.3)}
			if not com_objeto:
				h["dedos"] = (e["dedos"] as Vector3).normalized()
				h["palma"] = (e["palma"] as Vector3).normalized()
				h["palma_no_alvo"] = false
			ik[m] = h
	st["maos"] = tem
	a.ik = ik
