extends RefCounted
## Braços e pernas medidos como juntas, e não como pontos: para onde a ponta sai da raiz, quanto a dobra dobra e para que lado ela
## pende. Duas poses misturadas ponto a ponto levavam a mão em linha reta: da frente para trás ela atravessava o ombro, o braço
## fechava em cima dele mesmo e saía do outro lado virado. Misturadas junta a junta, a mão dá a volta por fora e por baixo, como a
## de quem recolhe o braço, e o joelho continua na frente da perna.
##
## A descida do cotovelo foi medida em 38 mil quadros de caratecas, boxeadores e lutadores (ver `joints_3d.gd`).

## Com a mão à frente (`REACH`) o cotovelo pende para baixo, para trás e para fora (`HANG`), no quadro do peito (frente, alto, fora).
const REACH := Vector3(0.958, 0.0, 0.287)
const HANG := Vector3(-0.8, -1.0, 0.6)
## Por onde a mão passa quando vai da frente para trás do corpo: por baixo e por fora.
const DETOUR := Vector3(0.25, -0.85, 0.50)


## Leva `v` pela menor rotação que leva `a` até `b`.
static func swing(a: Vector3, b: Vector3, v: Vector3) -> Vector3:
	var c := a.dot(b)
	if c > 0.99999 or c < -0.9995:
		return v
	var axis := a.cross(b)
	return v + axis.cross(v) + axis.cross(axis.cross(v)) / (1.0 + c)


## Para onde o cotovelo pende com a mão no rumo `axis`. `side`: 1 no braço direito, -1 no esquerdo.
static func droop(chest: Basis, axis: Vector3, side: float) -> Vector3:
	var ahead := chest * Vector3(REACH.x, REACH.y, REACH.z * side).normalized()
	var rest := swing(ahead, axis, (chest * Vector3(HANG.x, HANG.y, HANG.z * side)).slide(ahead)).slide(axis)
	return rest.normalized() if rest.length() > 0.05 else axis.cross(chest.z * side).normalized()


## Para onde o joelho aponta com a perna no rumo `axis` sem o quadril girar.
static func ahead(pelvis: Basis, axis: Vector3) -> Vector3:
	var rest := swing(-pelvis.y, axis, pelvis.x).slide(axis)
	return rest.normalized() if rest.length() > 0.01 else pelvis.x


## Um braço como ele é: o rumo da mão no quadro do peito (com z para fora), a dobra do cotovelo e a volta dele, em radianos.
static func arm_of(chest: Basis, sh: Vector3, el: Vector3, wr: Vector3, side: float) -> Array:
	var a := el - sh
	var line := wr - sh
	var axis := line.normalized() if line.length_squared() > 0.000001 else a.normalized()
	var bend := a.slide(axis)
	var turn := droop(chest, axis, side).signed_angle_to(bend, axis) * side if bend.length_squared() > 0.0000001 else 0.0
	var way := chest.transposed() * axis
	way.z *= side
	return [way, a.angle_to(wr - el), turn]


## O braço `arm` posto no ombro `sh`, com os ossos `upper` e `fore`: [cotovelo, punho].
static func arm_at(chest: Basis, sh: Vector3, arm: Array, upper: float, fore: float, side: float) -> PackedVector3Array:
	var way: Vector3 = arm[0]
	var axis := (chest * Vector3(way.x, way.y, way.z * side)).normalized()
	return _limb(sh, axis, droop(chest, axis, side).rotated(axis, float(arm[2]) * side), float(arm[1]), upper, fore)


static func _limb(root: Vector3, axis: Vector3, way: Vector3, flex: float, a: float, b: float) -> PackedVector3Array:
	flex = clampf(flex, 0.0, 3.0)
	var d := sqrt(maxf(0.000001, a * a + b * b + 2.0 * a * b * cos(flex)))
	var along := (d * d + a * a - b * b) / (2.0 * d)
	return PackedVector3Array([root + axis * along + way * sqrt(maxf(0.0, a * a - along * along)), root + axis * d])


## Entre dois braços, de `a` (0) a `b` (1).
static func mix(a: Array, b: Array, w: float) -> Array:
	var from: Vector3 = a[0]
	var to: Vector3 = b[0]
	var far := from.angle_to(to)
	var way := from.slerp(to, w) if far > 0.001 and far < 3.1 else from.lerp(to, w)
	var round_it := smoothstep(1.40, 2.60, far) * sin(PI * w)
	if round_it > 0.0:
		way += DETOUR * 0.9 * round_it
	return [way.normalized() if way.length_squared() > 0.0001 else from, lerpf(a[1], b[1], w), lerpf(a[2], b[2], w)]


## Entre duas pernas: `p` e `q` são [quadril, joelho, tornozelo], e `hip` onde o quadril fica. Devolve [joelho, tornozelo].
static func leg(from: Basis, p: PackedVector3Array, to: Basis, q: PackedVector3Array, now: Basis, hip: Vector3, w: float, thigh: float, shin: float) -> PackedVector3Array:
	var a := p[2] - p[0]
	var b := q[2] - q[0]
	var ankle := p[2].lerp(q[2], w)
	var wide := smoothstep(0.9, 1.7, a.angle_to(b))
	if wide > 0.0 and a.length_squared() > 0.0001 and b.length_squared() > 0.0001:
		# A perna que dá meia-volta vai pelo arco, e não em linha reta por cima do quadril.
		var arc := hip + a.normalized().slerp(b.normalized(), w) * lerpf(a.length(), b.length(), w)
		ankle = ankle.lerp(arc, wide)
	var line := ankle - hip
	var d := clampf(line.length(), absf(thigh - shin) + 0.002, (thigh + shin) * 0.999)
	var axis := line.normalized() if line.length_squared() > 0.000001 else -now.y
	var flex := acos(clampf((d * d - thigh * thigh - shin * shin) / (2.0 * thigh * shin), -1.0, 1.0))
	var turn := lerpf(_knee(from, p), _knee(to, q), w)
	return _limb(hip, axis, ahead(now, axis).rotated(axis, turn), flex, thigh, shin)


## A volta do joelho em relação à frente da bacia. Quase esticada, a perna não diz para que lado dobra: vale a frente.
static func _knee(pelvis: Basis, p: PackedVector3Array) -> float:
	var axis := (p[2] - p[0]).normalized()
	var bend := (p[1] - p[0]).slide(axis)
	var size := bend.length() / maxf(0.001, p[0].distance_to(p[1]))
	if size < 0.01:
		return 0.0
	return ahead(pelvis, axis).signed_angle_to(bend, axis) * smoothstep(0.01, 0.10, size)
