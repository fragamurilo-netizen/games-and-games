class_name RaceTrack
extends RefCounted
## Circuito fechado a partir da linha central: distância na volta, linha de corrida e a velocidade
## que cabe em cada ponto para um carro (aderência, asas e freio). s = 0 na linha de largada e cresce
## no sentido da prova; lateral positiva = esquerda de quem corre.

const STEP := 4.0
const MARGIN := 1.9            ## o eixo do carro nunca passa disto da borda

var pts := PackedVector3Array()      ## centro da pista, a cada STEP metros
var left := PackedVector3Array()     ## direção da esquerda em cada ponto
var line := PackedFloat32Array()     ## linha de corrida: deslocamento lateral
var bends := PackedFloat32Array()    ## curvatura da linha (1/m, + = esquerda)
var speed := PackedFloat32Array()    ## velocidade possível na linha (m/s)
var total := 0.0
var half := 7.0


static func cfg() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/corrida.json"))


## Circuito do mapa, ou null se o mapa ainda não tem a via do autódromo.
static func of(data: WorldData) -> RaceTrack:
	var c: Dictionary = cfg()["pista"]
	var pieces: Array[PackedVector3Array] = []
	for id: int in data.roads_named(String(c["nome"])):
		pieces.append(data.road(id)["pts"])
	var ring := join(pieces)
	if ring.size() < 20 or ring[0].distance_to(ring[-1]) > 30.0:
		return null
	var t := RaceTrack.new()
	t.build(ring, Vector2(c["largada"][0], c["largada"][1]), Vector2(c["sentido"][0], c["sentido"][1]), float(c["meia_largura"]))
	return t


## O mapa guarda a volta cortada em trechos: emenda pelas pontas, virando o que estiver ao contrário.
static func join(pieces: Array[PackedVector3Array]) -> PackedVector3Array:
	var out := PackedVector3Array()
	var rest := pieces.duplicate()
	if not rest.is_empty():
		out = rest.pop_front()
	while true:
		var hit := -1
		for i in rest.size():
			if rest[i][-1].distance_to(out[-1]) < 1.0:
				rest[i].reverse()
			if rest[i][0].distance_to(out[-1]) < 1.0:
				hit = i
				break
		if hit < 0:
			return out
		out.append_array(rest[hit].slice(1))
		rest.remove_at(hit)
	return out


func build(center: PackedVector3Array, start: Vector2, dir: Vector2, half_width: float) -> void:
	half = half_width
	var ring := center.duplicate()
	if ring[0].distance_to(ring[-1]) < 1.0:
		ring.remove_at(ring.size() - 1)
	# começa no ponto da largada e segue no sentido da prova
	var n := ring.size()
	var at := 0
	for i in n:
		if Vector2(ring[i].x, ring[i].z).distance_squared_to(start) < Vector2(ring[at].x, ring[at].z).distance_squared_to(start):
			at = i
	var ahead := ring[(at + 1) % n] - ring[(at - 1 + n) % n]
	var way := 1 if Vector2(ahead.x, ahead.z).dot(dir) >= 0.0 else -1
	var turned := PackedVector3Array()
	for i in n + 1:
		turned.append(ring[posmod(at + i * way, n)])
	# a linha de largada cai no meio de um trecho: corta exatamente nela
	var d := (turned[1] - turned[0]).normalized()
	var shift := Vector2(start.x - turned[0].x, start.y - turned[0].z).dot(Vector2(d.x, d.z))
	var length := 0.0
	var sums := PackedFloat32Array([0.0])
	for i in n:
		length += turned[i].distance_to(turned[i + 1])
		sums.append(length)
	var m := int(round(length / STEP))
	total = length
	pts.resize(m)
	var k := 0
	for i in m:
		var s := fposmod(i * length / m + shift, length)
		if i == 0 or s < sums[k]:
			k = 0
		while sums[k + 1] < s:
			k += 1
		var f := (s - sums[k]) / maxf(sums[k + 1] - sums[k], 0.001)
		pts[i] = _smooth(turned, k, f, n)
	left.resize(m)
	for i in m:
		var t := pts[(i + 1) % m] - pts[(i - 1 + m) % m]
		left[i] = Vector3(t.z, 0.0, -t.x).normalized()
	_relax()


static func _smooth(p: PackedVector3Array, k: int, f: float, n: int) -> Vector3:
	return p[k].cubic_interpolate(p[k + 1], p[posmod(k - 1, n)], p[(k + 2) % n], f)


## Linha de corrida de menor curvatura: cada ponto procura a curva mais aberta entre os vizinhos
## (fora, dentro, fora), do trecho longo para o curto, sem sair da pista.
func _relax() -> void:
	var m := pts.size()
	line.resize(m)
	line.fill(0.0)
	var lim := half - MARGIN
	for span: int in [24, 12, 6, 3, 1]:
		for pass_i in 36:
			for i in m:
				var near := racing(posmod(i - span, m)) + racing((i + span) % m)
				var wide := racing(posmod(i - span * 2, m)) + racing((i + span * 2) % m)
				var want := ((near * 4.0 - wide) / 6.0 - pts[i]).dot(left[i])
				line[i] = clampf(line[i] + (want - line[i]) * 0.55, -lim, lim)


## Curvatura com sinal da linha de corrida (1/m, + = esquerda).
func bend(i: int) -> float:
	var m := pts.size()
	var a := racing((i - 3 + m) % m)
	var b := racing(i)
	var c := racing((i + 3) % m)
	var u := Vector2(b.x - a.x, b.z - a.z)
	var v := Vector2(c.x - b.x, c.z - b.z)
	var w := Vector2(c.x - a.x, c.z - a.z)
	return -2.0 * u.cross(v) / maxf(u.length() * v.length() * w.length(), 0.001)


func racing(i: int) -> Vector3:
	return pts[i] + left[i] * line[i]


## Velocidade em cada ponto: o que os pneus aguentam na curva e o que o freio consegue tirar antes.
func plan(def: Dictionary, corner: float, braking: float) -> void:
	var m := pts.size()
	var p := Powertrain.new()
	p.setup(def, float(def["massa"]))
	var top := float(def["vel_max"])
	var a0 := 9.8 * p.tire * corner
	speed.resize(m)
	bends.resize(m)
	for i in m:
		bends[i] = bend(i)
		var k := absf(bends[i])
		var den := k - a0 * p.downforce / (top * top)
		speed[i] = minf(top, sqrt(a0 / den)) if den > 0.0001 else top
	var ds := total / m
	for lap in 2:
		for i in range(m - 1, -1, -1):
			var next := speed[(i + 1) % m]
			# o pneu que está fazendo curva sobra menos para frear (elipse de atrito)
			var tire := 9.8 * p.tire * p.wing(next)
			var side := minf(next * next * absf(bends[i]) / tire, 0.97)
			var stop := minf(float(def["freio"]), tire * sqrt(1.0 - side * side)) * braking
			speed[i] = minf(speed[i], sqrt(next * next + 2.0 * stop * ds))


func _i(s: float) -> Array:
	var u := fposmod(s, total) / total * pts.size()
	var i := int(u) % pts.size()
	return [i, (i + 1) % pts.size(), u - floorf(u)]


## Ponto da pista a `s` metros da largada, `lat` metros à esquerda do centro.
func at(s: float, lat := 0.0) -> Vector3:
	var q := _i(s)
	return pts[q[0]].lerp(pts[q[1]], q[2]) + left[q[0]].lerp(left[q[1]], q[2]) * lat


func line_at(s: float) -> float:
	var q := _i(s)
	return lerpf(line[q[0]], line[q[1]], q[2])


func bend_at(s: float) -> float:
	var q := _i(s)
	return lerpf(bends[q[0]], bends[q[1]], q[2])


func speed_at(s: float) -> float:
	var q := _i(s)
	return lerpf(speed[q[0]], speed[q[1]], q[2])


func heading(s: float) -> Vector3:
	return (at(s + 3.0) - at(s - 3.0)).normalized()


## [s, lateral] do ponto mais próximo. `hint` = s anterior (procura só em volta); negativo = tudo.
func locate(p: Vector3, hint := -1.0) -> Vector2:
	var m := pts.size()
	var from := 0
	var count := m
	if hint >= 0.0:
		from = int(hint / total * m) - 14
		count = 34
	var best := 0
	var near := INF
	for k in count:
		var i := posmod(from + k, m)
		var d := Vector2(pts[i].x - p.x, pts[i].z - p.z).length_squared()
		if d < near:
			near = d
			best = i
	var off := p - pts[best]
	var fwd := Vector3(-left[best].z, 0.0, left[best].x)
	return Vector2(fposmod(best * total / m + clampf(off.dot(fwd), -STEP, STEP), total), off.dot(left[best]))


## Diferença com sinal entre duas distâncias na volta (a - b), pelo caminho curto.
func gap(a: float, b: float) -> float:
	return wrapf(a - b, -total * 0.5, total * 0.5)


## Vaga `i` do grid: fila dupla escalonada atrás da linha.
func slot(i: int, step: float, side: float) -> Transform3D:
	var s := -(5.0 + i * step)
	var lat := side if i % 2 == 0 else -side
	return Transform3D(Basis.looking_at(-heading(s), Vector3.UP), at(s, lat))
