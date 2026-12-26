class_name Volume
extends RefCounted
## O espaço que o corpo ocupa, medido na malha de cada atleta: tronco em fatias elípticas e coxas em cone. Serve para o
## braço não atravessar a barriga, o quadril nem a perna (Athlete._desvia) e para o corpo_test medir isso.

const Bn = preload("res://scripts/athlete/bones.gd")
const FATIAS := 10
const LADO := 0.045                # raio do cotovelo, em corpo de 1,75 m
const PUNHO := 0.030
const PALMA := 0.024


## [altura da 1ª fatia, passo, raio da coxa em cima, raio perto do joelho, depois meia largura, frente e costas de cada fatia]
static func measure(P: PackedVector3Array, sv: PackedInt32Array, arm: PackedFloat32Array, head: PackedFloat32Array, J: Dictionary, H: float) -> PackedFloat32Array:
	var hip: Vector3 = J["l-upper-leg"]
	var knee: Vector3 = J["l-knee"]
	var y0 := hip.y - 0.02 * H
	var y1 := (J["l-shoulder"] as Vector3).y - 0.035 * H
	var dy := (y1 - y0) / (FATIAS - 1)
	var o := PackedFloat32Array()
	o.resize(4 + FATIAS * 3)
	o[0] = y0
	o[1] = dy
	var top := Vector2.ZERO
	var low := Vector2.ZERO
	for i in FATIAS:
		o[4 + i * 3 + 1] = -1.0
		o[4 + i * 3 + 2] = 1.0
	for i in sv:
		if arm[i] > 0.22 or head[i] > 0.3:
			continue
		var v := P[i]
		if v.y > y0 - dy * 0.5 and v.y < y1 + dy * 0.5:
			var k := 4 + clampi(roundi((v.y - y0) / dy), 0, FATIAS - 1) * 3
			o[k] = maxf(o[k], absf(v.x))
			o[k + 1] = maxf(o[k + 1], v.z)
			o[k + 2] = minf(o[k + 2], v.z)
		if v.x > 0.0 and v.y < hip.y and v.y > knee.y:
			var u := (hip.y - v.y) / (hip.y - knee.y)
			var ax := hip.lerp(knee, u)
			var r := Vector2(v.x - ax.x, v.z - ax.z).length()
			if u > 0.22 and u < 0.40:
				top += Vector2(r, 1)
			elif u > 0.80 and u < 0.95:
				low += Vector2(r, 1)
	o[2] = top.x / maxf(top.y, 1.0)
	o[3] = low.x / maxf(low.y, 1.0)
	return o


## Quanto falta para o ponto p (no repouso do osso do tronco) sair da fatia dele, com folga r. Zero quando já está fora.
static func _fatia(o: PackedFloat32Array, p: Vector3, r: float) -> Vector3:
	var t := (p.y - o[0]) / o[1]
	if t < -0.6 or t > FATIAS - 0.4:
		return Vector3.ZERO
	var i := clampi(int(t), 0, FATIAS - 2)
	var u := clampf(t - i, 0.0, 1.0)
	var a := 4 + i * 3
	var hw := lerpf(o[a], o[a + 3], u)
	var zf := lerpf(o[a + 1], o[a + 4], u)
	var zb := lerpf(o[a + 2], o[a + 5], u)
	if hw < 0.03 or zf <= zb:
		return Vector3.ZERO
	var zc := (zf + zb) * 0.5
	var ex := hw + r
	var ez := (zf - zb) * 0.5 + r
	var q := Vector2(p.x / ex, (p.z - zc) / ez)
	var k := q.length()
	if k >= 1.0:
		return Vector3.ZERO
	if k < 0.08:
		q = Vector2(1.0 if p.x >= 0.0 else -1.0, 0.0) * 0.08
		k = 0.08
	var fora := q / k
	# as pontas do tronco são redondas: a correção some aos poucos
	var fade := smoothstep(-0.6, 0.1, t) * (1.0 - smoothstep(FATIAS - 1.2, FATIAS - 0.4, t))
	return Vector3(fora.x * ex - p.x, 0, fora.y * ez + zc - p.z) * fade


## Empurrão (espaço do atleta) que tira o ponto p de dentro do tronco e das coxas. P e Q vêm de Athlete.fk.
static func push(o: PackedFloat32Array, gp: Array, P: PackedVector3Array, Q: Array[Quaternion], p: Vector3, r: float, coxas := true) -> Vector3:
	var out := Vector3.ZERO
	var pc := (gp[Bn.PEITO] as Vector3) + Q[Bn.PEITO].inverse() * (p - P[Bn.PEITO])
	var limite: float = (gp[Bn.PEITO] as Vector3).y
	var w := smoothstep(limite - 0.05, limite + 0.05, pc.y)
	if w > 0.0:
		out += Q[Bn.PEITO] * _fatia(o, pc, r) * w
	if w < 1.0:
		var ps := (gp[Bn.COLUNA] as Vector3) + Q[Bn.COLUNA].inverse() * (p - P[Bn.COLUNA])
		var meio: float = (gp[Bn.COLUNA] as Vector3).y
		var pr := (gp[0] as Vector3) + Q[0].inverse() * (p - P[0])
		var v := smoothstep(meio - 0.04, meio + 0.04, pr.y)
		out += (Q[Bn.COLUNA] * _fatia(o, ps, r) * v + Q[0] * _fatia(o, pr, r) * (1.0 - v)) * (1.0 - w)
	if coxas:
		for a: int in [Bn.COXA_E, Bn.COXA_D]:
			var s := P[a]
			var d := P[a + 1] - s
			var u := clampf((p - s).dot(d) / maxf(d.length_squared(), 0.0001), 0.0, 1.0)
			if u <= 0.02:
				continue
			var q := p - (s + d * u)
			q -= d.normalized() * q.dot(d.normalized())
			var raio := lerpf(o[2] * 1.06, o[3], u) + r
			var L := q.length()
			if L < raio:
				var dir := q / L if L > 0.01 else Q[a] * Vector3.BACK
				out += dir * (raio - L) * smoothstep(0.02, 0.14, u)
	return out
