class_name FieldFly
extends RefCounted
## Voo dos implementos de lançamento: gravidade, arrasto, sustentação (disco e dardo) e vento.
## O jogador e os rivais usam a mesma conta. Estado: {p, v, att, t} (att = inclinação do implemento, em radianos).

const RHO := 1.2
const DT := 1.0 / 120.0
## cda = arrasto x área (m²) de quem não plana; A = área de referência de quem plana
const K := {
	"peso": {"m": 7.26, "mf": 4.0, "cda": 0.0053},
	"martelo": {"m": 7.26, "mf": 4.0, "cda": 0.0125},
	"disco": {"m": 2.0, "mf": 1.0, "A": 0.038, "Af": 0.0254, "cl": 1.9, "cd0": 0.06, "cd2": 1.1},
	"dardo": {"m": 0.8, "mf": 0.6, "A": 0.034, "Af": 0.028, "cl": 0.85, "cd0": 0.045, "cd2": 1.6},
}


static func start(p: Vector3, speed: float, ang_deg: float, az: float, att_deg: float) -> Dictionary:
	var a := deg_to_rad(ang_deg)
	var v := Vector3(cos(a) * cos(az), sin(a), cos(a) * sin(az)) * speed
	return {"p": p, "v": v, "att": deg_to_rad(att_deg), "t": 0.0}


## Um passo de DT. wind: vento no mundo (m/s).
static func step(s: Dictionary, kind: String, fem: bool, wind: Vector3) -> void:
	var k: Dictionary = K[kind]
	var m := float(k["mf"] if fem else k["m"])
	var v: Vector3 = s["v"]
	var rel := v - wind
	var V := rel.length()
	var acc := Vector3(0, -9.81, 0)
	if V > 0.01:
		var d := rel / V
		if k.has("cda"):
			acc -= d * (0.5 * RHO * float(k["cda"]) * V * V / m)
		else:
			var A := float(k["Af"] if fem else k["A"])
			var hl := Vector2(d.x, d.z).length()
			var gam := atan2(d.y, hl)
			var al := float(s["att"]) - gam
			var stall := 1.0 - 0.65 * smoothstep(0.42, 0.75, absf(al))
			var cl := float(k["cl"]) * sin(al) * cos(al) * stall
			var cd := float(k["cd0"]) + float(k["cd2"]) * sin(al) * sin(al)
			var qd := 0.5 * RHO * A * V * V / m
			# sustentação: perpendicular ao vento relativo, no plano vertical do voo
			var hd := Vector3(d.x, 0, d.z) / maxf(hl, 0.001)
			var up := (Vector3.UP * hl - hd * d.y).normalized()
			acc += up * (cl * qd) - d * (cd * qd)
			if kind == "dardo":
				# o dardo procura o vento relativo e baixa a ponta aos poucos
				# (o feminino voa mais devagar, mas tem o peso mais à frente: vira no mesmo ritmo)
				s["att"] = float(s["att"]) - (0.75 * (V / (26.0 if not fem else 20.5)) * al + (0.04 if not fem else 0.062)) * DT
	v += acc * DT
	s["v"] = v
	s["p"] = (s["p"] as Vector3) + v * DT
	s["t"] = float(s["t"]) + DT


## Lançamento inteiro, do ponto de soltura até o chão. Devolve {x, z, t, att, top} relativos à soltura.
static func throw(kind: String, fem: bool, speed: float, ang_deg: float, az: float, h: float, att_deg: float, wind: Vector3) -> Dictionary:
	var s := start(Vector3(0, h, 0), speed, ang_deg, az, att_deg)
	var top := h
	var n := 0
	while (s["p"] as Vector3).y > 0.0 and n < 2400:
		step(s, kind, fem, wind)
		top = maxf(top, (s["p"] as Vector3).y)
		n += 1
	var p: Vector3 = s["p"]
	var v: Vector3 = s["v"]
	return {"x": p.x, "z": p.z, "t": float(s["t"]), "att": float(s["att"]), "top": top, "gam": atan2(v.y, Vector2(v.x, v.z).length())}


## Velocidade de soltura que alcança d metros (no eixo do lançamento, sem vento).
static func speed_for(kind: String, fem: bool, d: float, ang_deg: float, h: float, att_deg: float, wind := Vector3.ZERO) -> float:
	var lo := 4.0
	var hi := 48.0
	for i in 16:
		var mid := (lo + hi) * 0.5
		if float(throw(kind, fem, mid, ang_deg, 0.0, h, att_deg, wind)["x"]) < d:
			lo = mid
		else:
			hi = mid
	return (lo + hi) * 0.5
