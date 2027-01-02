class_name BeltProp
extends Node3D
## O cinturão em cena: na cintura, aberto entre as duas mãos, no ombro ou pendurado numa mão só.
##
## Quem dirige a cena escolhe o jeito a cada quadro. Cada jeito (`waist`, `hands`, `shoulder`, `dangle`) devolve a
## linha do couro no espaço do pai deste nó, e `put` mostra. Passar de um para outro: `put(mix(a, b, k))`.
## O couro nunca estica: dobra onde a mão segura, e a ponta solta cai com o peso e balança com o movimento.
##
##   var prop := BeltProp.make(figura.root, {"look": visual_da_casa, "info": {"name": "Silva", "wins": 2}})
##   prop.put(prop.hands(mao_a, mao_b, Vector3.UP, para_a_camera))

## Quanto vale 1 mm na cena da luta 3D, para um atleta de `height_k` 1 (1,78 m = 6,24 unidades).
const MM := 0.0035
const Line := Belt3D.Line
const SUB := 6

## look, kind (ver BeltDesigns.of), vacant e info (ver Belt3D.engrave).
var spec := {}
var mm := MM
var small := false
var belt: Belt3D
## Para onde o peso puxa a ponta solta do lado esquerdo e do direito de quem olha.
var pull: Array[Vector3] = [Vector3.DOWN, Vector3.DOWN]
var _speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _grip: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _grip_speed: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _task := -1
var _raw := {}
var _style := {}
var _girth := PackedVector3Array()
var _girth_tee := PackedVector3Array()
var _girth_loose := PackedVector3Array()
var _girth_mid := Vector2.ZERO
var _girth_r := PackedFloat32Array()
var _round := 0.0
var _girth_of: Human3D
var _pinch := 0.0
var _yokes := {}
var _yoke_of: Human3D


static func make(parent: Node, p_spec: Dictionary, unit := MM, p_small := false) -> BeltProp:
	var b := BeltProp.new()
	b.spec = p_spec
	b.mm = unit
	b.small = p_small
	b.visible = false
	parent.add_child(b)
	b.prepare()
	return b


## Começa a ler o desenho fora da linha principal. A cena pede o cinturão minutos depois e ele já está pronto.
func prepare() -> void:
	if spec.is_empty():
		return
	_style = BeltDesigns.of(spec.get("look", {}), String(spec.get("kind", "")))
	set_process(true)
	if _style.id.is_empty() or belt != null or _task >= 0 or BeltForge.ready(_style.id, small):
		return
	_task = WorkerThreadPool.add_task(func() -> void: _raw = BeltForge.read(_style.id, small), false, "cinturão")


## Monta assim que a leitura acaba: quando a cena pedir, o cinturão já está gravado.
func _process(_dt: float) -> void:
	if belt == null and not spec.is_empty():
		if _task >= 0 and not WorkerThreadPool.is_task_completed(_task):
			return
		_build()
	set_process(false)


func _build() -> bool:
	if belt != null:
		return true
	if spec.is_empty():
		return false
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		BeltForge.keep(_raw)
		_raw = {}
	belt = Belt3D.make(_style.id, small)
	if belt == null:
		return false
	belt.environment("arena")
	belt.mat.set_shader_parameter("calma", 1.0)
	belt.dress(BeltStudio.vacant(_style) if spec.get("vacant", false) else _style)
	belt.layers = 2
	add_child(belt)
	engrave(spec.get("info", {}))
	return true


## Troca o nome, a categoria, a bandeira e as pedras (o campeão novo recebe a placa dele).
func engrave(info: Dictionary) -> void:
	spec.info = info
	if belt != null:
		belt.engrave(spec.look, BeltDesigns.inscription(info, _style), 768 if small else (2048 if PcAssets.on() else 1024))


## Luz da cena sobre o metal (1 = ginásio aceso).
func shine(light: Vector3) -> void:
	if belt != null:
		belt.mat.set_shader_parameter("luz", light)


func put(l: Line) -> void:
	visible = l != null and _build()
	if visible:
		belt.pose(l, mm)
	# Fora da cintura a camiseta volta a cair solta.
	if _girth_of != null and _girth_of.tee != null:
		_tie(_girth_of, _pinch)
	_pinch = 0.0


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# ---------- jeitos ----------

## Onde o couro passa na mão `side` do atleta (0 = a direita), no espaço da figura. Chamar depois de `body.settle`.
static func palm(body: Human3D, side: int) -> Vector3:
	return (body._world[Human3D.B_HAND + side] as Transform3D) * (Vector3.UP * .31 * body.rig.height_k)


## Fechado na cintura do atleta, justo no corpo dele e preso à coluna. Por cima da camiseta, `tight` (0 a 1) diz quanto
## o couro já apertou o pano.
func waist(body: Human3D, tight := 1.0) -> Line:
	if _girth_of != body:
		_girth_of = body
		_measure(body)
	var dressed := body.tee != null and body.tee.visible
	_pinch = tight if dressed else 0.0
	var loop := _girth_tee if dressed else _girth
	if dressed and tight < 1.0 and _build():
		# O couro corre por fora do pano solto e vem junto com ele quando aperta.
		if _girth_loose.is_empty():
			_loosen(body)
		loop = PackedVector3Array()
		for i in _girth_tee.size():
			loop.append(_girth_loose[i].lerp(_girth_tee[i], tight))
	return ring(loop, body.block(Human3D.B_WAIST))


## Colocar no campeão, de `k` = 0 a 1. Com `from` = 0 quem coloca está na frente: a placa encosta na barriga e as pontas
## dão a volta até fechar. Com 1 ou -1 quem coloca está atrás: o cinturão corre em volta do corpo por esse lado (1 = a
## direita de quem olha o campeão) até a placa chegar à frente, e fecha nas costas.
func wrap(body: Human3D, k: float, from := 0) -> Line:
	var worn := waist(body, smoothstep(.55, 1.0, k))
	if worn == null or k >= 1.0:
		return worn
	# Tudo em passos do couro: o trecho encostado vai de `lo` a `hi`; fora dele o couro segue reto.
	var mid := Belt3D.N / 2
	var edge := lerpf(wide() / step(), float(mid), maxf(0.0, k))
	var lo := -edge
	var hi := edge
	var slide := 0.0
	if from != 0:
		var flank := _round * .25 / (step() * mm)
		var side := lerpf(flank, float(mid), smoothstep(.62, 1.0, k))
		lo = -float(mid) if from > 0 else -side
		hi = side if from > 0 else float(mid)
		slide = (flank + mid) * (1.0 - smoothstep(0.0, .74, k)) * from
	var l := Line.new()
	for i in Belt3D.N:
		var u := float(i - mid) + slide
		var c := clampf(u, lo, hi)
		var at := clampf(c + mid, 0.0, float(Belt3D.N - 1))
		var a := int(at)
		var b := mini(a + 1, Belt3D.N - 1)
		l.front[i] = worn.front[a].lerp(worn.front[b], at - a).normalized()
		l.up[i] = worn.up[a].lerp(worn.up[b], at - a).normalized()
		l.path[i] = worn.path[a].lerp(worn.path[b], at - a) + l.up[i].cross(l.front[i]) * (u - c) * step() * mm
	return l


## Aberto entre as duas mãos, com a placa de frente para `facing`. `up` é para onde aponta a borda de cima. As pontas
## passam das mãos e caem. Com as mãos mais perto do que a placa, ela fica apoiada na frente delas.
func hands(a: Vector3, b: Vector3, up: Vector3, facing: Vector3) -> Line:
	if not _build():
		return null
	var t := b - a
	if t.length_squared() < .000001:
		t = up.cross(facing)
	t = t.normalized()
	var u := (up - t * up.dot(t)).normalized()
	if t.cross(u).dot(facing) < 0.0:
		var other := a
		a = b
		b = other
		t = -t
	var n := t.cross(u)
	_sway(0, a)
	_sway(1, b)
	# A metade do vão diz em que ponto do couro cada mão fecha e quanto a placa avança na frente delas.
	var span := clampf(a.distance_to(b) / mm * .5, 60.0, half() - 40.0)
	var ds := 4.0
	var s := 0.0
	var x := 0.0
	var z := 0.0
	while x < span and s < half() - 30.0:
		var an := _taut(s)
		x += cos(an) * ds
		z += sin(an) * ds
		s += ds
	var l := Line.new()
	var from := (a + b) * .5 + n * z * mm
	for sd: float in [-1.0, 1.0]:
		_walk(l, sd, from, t, n, u, s, pull[0 if sd < 0.0 else 1])
	return l


## Por cima do ombro `side` (0 = o direito do atleta, 1 = o esquerdo): a placa descansa no peito, uma ponta passa por cima
## e desce pelas costas, a outra pende na frente. Segue o peitoral, o trapézio e as costas de cada corpo.
func shoulder(body: Human3D, side: int) -> Line:
	if not _build():
		return null
	var dressed := body.tee != null and body.tee.visible
	var key := side + (2 if dressed else 0)
	if _yoke_of != body:
		_yoke_of = body
		_yokes = {}
	if not _yokes.has(key):
		_yokes[key] = _drape(body, side, 26.0 if dressed else 8.0)
	var rest: Line = _yokes[key]
	var chest := body.block(Body3D.B_CHEST)
	# O ombro que sobe leva o couro junto.
	var bone := Human3D.B_CLAV + side
	var l := Line.new()
	var z := 1.0 if side == 0 else -1.0
	var hang := 1 if z > 0.0 else -1
	var top: Vector3 = body.rest_pos[Body3D.side_bone(side, Body3D.P_UARM)]
	var lift := (body.block(bone) * top - chest * top).limit_length(120.0 * mm)
	var mid := Belt3D.N / 2
	for i in Belt3D.N:
		var far := (float((i - mid) * -hang) * step() - REST_AT) / 130.0
		l.path[i] = chest * rest.path[i] + lift * exp(-far * far)
		l.front[i] = (chest.basis * rest.front[i]).normalized()
		l.up[i] = (chest.basis * rest.up[i]).normalized()
	_sway(side, l.path[mid])
	# Da borda da placa para baixo o couro é livre, a não ser onde a barriga segura.
	var start := mid + hang * (ceili(wide() / step()) + 1)
	var t := (l.path[start] - l.path[start - hang]).normalized()
	_drop(l, start, hang, l.path[start], t, l.front[start], pull[side])
	return l


## Pendurado numa mão só, pela ponta. `grip` é a que distância do meio da placa (mm) a mão segura.
func dangle(hand: Vector3, facing: Vector3, grip := 430.0) -> Line:
	if not _build():
		return null
	_sway(0, hand)
	var d := pull[0].normalized()
	var n := (facing - d * facing.dot(d)).normalized()
	var u := d.cross(n) * -1.0
	# t (sentido crescente do couro) desce; a ponta curta dobra por cima da mão e cai atrás.
	var l := Line.new()
	var first := clampi(Belt3D.N / 2 - roundi(grip / step()), 1, Belt3D.N / 2 - 1)
	var off := (Belt3D.N / 2 - first) * step() - grip
	l.path[first] = hand + d * off * mm
	l.front[first] = n
	l.up[first] = u
	var p := l.path[first]
	for i in range(first + 1, Belt3D.N):
		p += d * step() * mm
		l.path[i] = p
		l.front[i] = n
		l.up[i] = u
	_drop(l, first, -1, l.path[first], (-d - n * .6).normalized(), (n - d * .6).normalized(), d)
	return l


## Entre dois jeitos (`k` de 0 a 1), sem encolher o couro no caminho.
func mix(a: Line, b: Line, k: float) -> Line:
	if a == null or b == null or k <= 0.0 or k >= 1.0:
		return a if k < .5 or b == null else b
	var l := Belt3D.blend(a, b, k)
	var mid := Belt3D.N / 2
	var size := step() * mm
	for sd: int in [-1, 1]:
		var at := l.path[mid]
		var before := l.path[mid]
		for j in range(1, mid + 1):
			var i := mid + sd * j
			var d := l.path[i] - before
			before = l.path[i]
			at += d.normalized() * size if d.length_squared() > .0000001 else Vector3.ZERO
			l.path[i] = at
	return l


## Uma volta fechada: `loop` vem de `_measure` (x = frente, z = lado, em unidades da cena) e `to` leva para a pose.
func ring(loop: PackedVector3Array, to: Transform3D) -> Line:
	if not _build() or loop.is_empty():
		return null
	var l := Line.new()
	var n := loop.size()
	var round_ := 0.0
	for i in n:
		round_ += loop[i].distance_to(loop[(i + 1) % n])
	var mid := Belt3D.N / 2
	for sd: int in [-1, 1]:
		var k := 0
		var left := 0.0
		for j in mid + 1:
			var want := float(j) * step() * mm
			while true:
				var a := loop[posmod(-sd * k, n)]
				var b := loop[posmod(-sd * (k + 1), n)]
				var piece := a.distance_to(b)
				if left + piece >= want or k > n * 2:
					var f := clampf((want - left) / maxf(.000001, piece), 0.0, 1.0)
					var p := a.lerp(b, f)
					var out := ((b - a).cross(Vector3.UP) * float(sd)).normalized()
					# A volta fecha atrás com uma ponta por cima da outra.
					var over := smoothstep(round_ * .5 - 60.0 * mm, round_ * .5, want) * (5.0 if sd > 0 else 0.0)
					l.path[mid + sd * j] = to * (p + out * over * mm)
					l.front[mid + sd * j] = (to.basis * out).normalized()
					l.up[mid + sd * j] = (to.basis * Vector3.UP).normalized()
					break
				left += piece
				k += 1
	return l


## Distância (mm, pelo couro) do alto do ombro ao meio da placa.
const REST_AT := 215.0


## O couro assentado no tronco em repouso, por dois cortes verticais: um perto do pescoço e outro perto do braço. Os dois
## juntos dão a inclinação do trapézio.
func _drape(body: Human3D, side: int, gap: float) -> Line:
	var z := 1.0 if side == 0 else -1.0
	var mid_z := body.sw * .62
	var cuts: Array = []
	for off: float in [-40.0, 40.0]:
		cuts.append(_cut(body, z * (mid_z + off * mm), gap))
	var l := Line.new()
	var mid := Belt3D.N / 2
	var hang := 1 if z > 0.0 else -1
	for i in Belt3D.N:
		var u := (REST_AT + float((i - mid) * hang) * step()) * mm
		var inner := _along(cuts[0], u)
		var outer := _along(cuts[1], u)
		var p := (inner[0] as Vector3).lerp(outer[0], .5)
		var w := ((inner[0] as Vector3) - (outer[0] as Vector3)).normalized()
		var n := ((inner[1] as Vector3) + (outer[1] as Vector3)).normalized()
		l.path[i] = p
		l.front[i] = (n - w * n.dot(w)).normalized()
		l.up[i] = w
	_seat(l)
	return l


## O contorno do tronco num corte vertical, do lado `z`: dois caminhos que saem do alto do ombro, um pela frente e outro
## pelas costas.
func _cut(body: Human3D, z: float, gap: float) -> Array:
	var d := HumanData.get_one()
	var h := body.rig.height_k
	var flat := PackedVector2Array()
	for t: int in d.tris["body"]:
		var p := body.shape_pos[d.rpos[t]]
		if absf(p.z - z) < 17.0 * mm and p.y > .40 * h and p.y < body.rest_pos[Body3D.B_CHEST].y + .30 * h:
			flat.append(Vector2(p.x, p.y))
	var hull := Geometry2D.convex_hull(flat)
	var n := hull.size() - 1
	if n < 4:
		return []
	var top := 0
	for i in n:
		if hull[i].y > hull[top].y:
			top = i
	var ways := []
	for dir: int in [1, -1]:
		var way := PackedVector3Array()
		var normals := PackedVector3Array()
		for k in n:
			var at := hull[posmod(top + dir * k, n)]
			var next := hull[posmod(top + dir * (k + 1), n)]
			var before := hull[posmod(top + dir * (k - 1), n)]
			var along := (next - before).normalized()
			var out := Vector2(along.y, -along.x)
			if out.dot(at - hull[top] + Vector2(0, .6 * h)) < 0.0:
				out = -out
			at += out * gap * mm
			way.append(Vector3(at.x, at.y, z))
			normals.append(Vector3(out.x, out.y, 0))
			if k > 1 and next.y > at.y:
				break
		ways.append([way, normals])
	# O caminho da frente é o que tem o maior x.
	if (ways[0][0] as PackedVector3Array)[1].x < (ways[1][0] as PackedVector3Array)[1].x:
		ways.reverse()
	return ways


## Ponto e normal a `u` unidades do alto (positivo pela frente, negativo pelas costas). Depois do fim o couro desce reto.
func _along(ways: Array, u: float) -> Array:
	if ways.is_empty():
		return [Vector3.ZERO, Vector3.RIGHT]
	var way: PackedVector3Array = ways[0 if u >= 0.0 else 1][0]
	var ns: PackedVector3Array = ways[0 if u >= 0.0 else 1][1]
	var left := absf(u)
	for i in way.size() - 1:
		var piece := way[i].distance_to(way[i + 1])
		if left <= piece:
			var f := left / maxf(.00001, piece)
			return [way[i].lerp(way[i + 1], f), ns[i].lerp(ns[i + 1], f).normalized()]
		left -= piece
	return [way[-1] + Vector3.DOWN * left, Vector3.RIGHT if u >= 0.0 else Vector3.LEFT]


## A placa do meio é rígida: o couro embaixo dela toma a curva do metal, encostado no ponto mais alto do corpo.
func _seat(l: Line) -> void:
	var mid := Belt3D.N / 2
	var reach := ceili(wide() / step())
	var t := (l.path[mid + reach] - l.path[mid - reach]).normalized()
	var w := (l.up[mid] - t * l.up[mid].dot(t)).normalized()
	var n := t.cross(w)
	var at := (l.path[mid + reach] + l.path[mid - reach]) * .5
	var curve := belt.curve * mm
	var high := -INF
	for k in range(-reach, reach + 1):
		var off := l.path[mid + k] - at
		var x := clampf(off.dot(t) / curve, -1.0, 1.0)
		high = maxf(high, off.dot(n) - curve * (cos(asin(x)) - 1.0))
	at += n * high
	for k in range(-reach - 2, reach + 3):
		var a := float(k) * step() * mm / curve
		var hold := 1.0 - smoothstep(float(reach) - .5, float(reach) + 2.5, absf(k))
		var p := at + t * sin(a) * curve + n * (cos(a) - 1.0) * curve
		l.path[mid + k] = l.path[mid + k].lerp(p, hold)
		l.front[mid + k] = l.front[mid + k].lerp(n * cos(a) + t * sin(a), hold).normalized()
		l.up[mid + k] = l.up[mid + k].lerp(w, hold).normalized()


# ---------- couro ----------

func half() -> float:
	return belt.half if belt != null else 600.0


func step() -> float:
	return half() / float(Belt3D.N / 2)


## Meia largura da placa do meio: até ali o couro acompanha o metal.
func wide() -> float:
	return float(belt.meta.campos.placa[0]) * .5 * .94 if belt != null else 140.0


## Ângulo do couro esticado entre as mãos: curva com a placa e depois vai quase reto para a mão.
func _taut(s: float) -> float:
	var edge := wide()
	var a := minf(s, edge) / belt.curve
	return lerpf(a, .20, smoothstep(edge, edge + 70.0, s))


func _walk(l: Line, sd: float, from: Vector3, t0: Vector3, n0: Vector3, u: Vector3, grip: float, down: Vector3) -> void:
	var mid := Belt3D.N / 2
	var p := from
	var ds := step() / SUB
	var t := t0 * sd
	var n := n0
	var w := u
	for j in mid + 1:
		var i := mid + int(sd) * j
		l.path[i] = p
		l.front[i] = n
		l.up[i] = w
		if j == mid:
			break
		for k in SUB:
			var s := (float(j) + (float(k) + .5) / SUB) * step()
			if s < grip:
				var a := _taut(s)
				t = t0 * sd * cos(a) - n0 * sin(a)
				n = t0 * sd * sin(a) + n0 * cos(a)
			else:
				var turn := _weigh(t, n, w, down, ds, smoothstep(grip, grip + 50.0, s))
				t = turn * t
				n = turn * n
				w = turn * w
			p += t * ds * mm


## A ponta solta a partir do ponto `first`, no sentido `dir` do couro.
func _drop(l: Line, first: int, dir: int, p: Vector3, t: Vector3, n: Vector3, down: Vector3) -> void:
	var w := n.cross(t) * float(dir)
	var ds := step() / SUB
	var i := first
	while i + dir >= 0 and i + dir < Belt3D.N:
		for k in SUB:
			var turn := _weigh(t, n, w, down, ds, 1.0)
			t = turn * t
			n = turn * n
			w = turn * w
			p += t * ds * mm
		i += dir
		l.path[i] = p
		l.front[i] = n
		l.up[i] = w


## O giro de um pedacinho de couro solto. Ele dobra fácil na espessura, quase nada na largura, e torce para
## conseguir cair.
func _weigh(t: Vector3, n: Vector3, w: Vector3, down: Vector3, ds: float, k: float) -> Quaternion:
	var axis := t.cross(down)
	if t.dot(down) < -.98:
		axis = w * signf(w.dot(t.cross(n)) + .001) * -.4
	var spin := w * axis.dot(w) * (ds / 62.0) + n * axis.dot(n) * (ds / 420.0) + t * n.cross(w).dot(t) * w.dot(down) * (ds / 330.0)
	spin *= k
	var size := spin.length()
	return Quaternion(spin / size, size) if size > .00001 else Quaternion.IDENTITY


## A mão puxa e a ponta atrasa: um pêndulo amortecido para cada lado.
func _sway(side: int, at: Vector3) -> void:
	var dt := clampf(get_process_delta_time() if is_inside_tree() else 0.0, 0.0, .05)
	if _grip[side] == Vector3.INF or dt <= 0.0 or _grip[side].distance_to(at) > 400.0 * mm:
		_grip[side] = at
		_grip_speed[side] = Vector3.ZERO
		return
	var v := (at - _grip[side]) / dt
	var acc := (v - _grip_speed[side]) / dt
	_grip[side] = at
	_grip_speed[side] = _grip_speed[side].lerp(v, .6)
	# 9,8 m/s² na escala da cena.
	var g := 9800.0 * mm
	var want := (Vector3.DOWN * g - acc.limit_length(g * 1.2)).normalized()
	_speed[side] += ((want - pull[side]) * 95.0 - _speed[side] * 7.5) * dt
	pull[side] = (pull[side] + _speed[side] * dt).normalized()


## Altura do cinturão no corpo em repouso, a partir do quadril.
const LEVEL := .50
const RAYS := 64


## A volta da cintura no corpo em repouso, pela casca convexa do tronco na altura do cós, com a folga do pano.
func _measure(body: Human3D) -> void:
	var d := HumanData.get_one()
	var h := body.rig.height_k
	var level := LEVEL * h
	var seen := {}
	var flat := PackedVector2Array()
	for t: int in d.tris["body"]:
		var q := d.rpos[t]
		if seen.has(q):
			continue
		seen[q] = true
		var p := body.shape_pos[q]
		if absf(p.y - level) < .13 * h and absf(p.z) < 1.05 * h:
			flat.append(Vector2(p.x, p.z))
	_girth = PackedVector3Array()
	_girth_tee = PackedVector3Array()
	_girth_loose = PackedVector3Array()
	if flat.size() < 8:
		return
	var hull := Geometry2D.convex_hull(flat)
	var mid := Vector2.ZERO
	for p in hull:
		mid += p / hull.size()
	var radius := PackedFloat32Array()
	radius.resize(RAYS)
	for i in RAYS:
		var dir := Vector2.from_angle(TAU * i / RAYS)
		for j in hull.size() - 1:
			var hit: Variant = Geometry2D.segment_intersects_segment(mid, mid + dir * 9.0, hull[j], hull[j + 1])
			if hit != null:
				radius[i] = maxf(radius[i], mid.distance_to(hit))
	_girth_mid = mid
	_girth_r.resize(RAYS)
	for i in RAYS:
		# Um couro grosso não marca cada quina da casca.
		var r := 0.0
		for k in range(-3, 4):
			r += radius[posmod(i + k, RAYS)] / 7.0
		_girth_r[i] = maxf(r, radius[i] - 2.0 * mm)
		var out := Vector2.from_angle(TAU * i / RAYS)
		for over: bool in [false, true]:
			# A placa pesa e fica um dedo à frente da barriga.
			var front := 6.0 * smoothstep(.45, .9, cos(TAU * i / RAYS))
			var at := mid + out * (_girth_r[i] + (16.0 + front if over else 9.0) * mm)
			(_girth_tee if over else _girth).append(Vector3(at.x, level, at.y))
	_round = 0.0
	for i in RAYS:
		_round += _girth[i].distance_to(_girth[(i + 1) % RAYS])


## Por fora da camiseta solta: o ponto mais saído do pano em cada direção, na faixa que o couro cobre e, na frente, na
## altura toda da placa.
func _loosen(body: Human3D) -> void:
	var arr := (body.tee.mesh as ArrayMesh).surface_get_arrays(0)
	var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var rows: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var level := LEVEL * body.rig.height_k
	var tall := float(belt.meta.campos.placa[1]) * .5 + 6.0
	var far := _girth_r.duplicate()
	for i in at.size():
		if rows[i * 4] > .5:
			continue
		var flat := Vector2(at[i].x, at[i].z) - _girth_mid
		var front := 1.0 - smoothstep(.55, .95, absf(flat.angle()) * flat.length() / (wide() * mm))
		if absf(at[i].y - level) > lerpf(62.0, maxf(62.0, tall), front) * mm:
			continue
		var turn := roundi(fposmod(flat.angle() / TAU, 1.0) * RAYS)
		for k in range(-2, 3):
			var j := posmod(turn + k, RAYS)
			far[j] = maxf(far[j], flat.length() + _ease(body))
	for i in RAYS:
		var r := 0.0
		for k in range(-2, 3):
			r += far[posmod(i + k, RAYS)] / 5.0
		var out := Vector2.from_angle(TAU * i / RAYS)
		var p := _girth_mid + out * (r + (16.0 + 6.0 * smoothstep(.45, .9, out.x)) * mm)
		_girth_loose.append(Vector3(p.x, level, p.y))


## Quanto o shader da camiseta afasta o pano da pele, na direção da normal.
static func _ease(body: Human3D) -> float:
	return (.035 + .27 * .85 + .025) * body.unit


## A camiseta do anúncio é solta e cobriria o cinturão. Aqui a malha dela ganha uma forma a mais, com o pano puxado para
## a cintura e franzido logo acima e abaixo do couro. `k` é o quanto apertou.
func _tie(body: Human3D, k: float) -> void:
	var tee := body.tee
	if k <= 0.0 and tee.mesh.get_blend_shape_count() == 0:
		return
	if tee.mesh.get_blend_shape_count() == 0:
		var old := tee.mesh as ArrayMesh
		var arr := old.surface_get_arrays(0)
		var at: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var rows: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
		var moved := PackedVector3Array()
		moved.resize(at.size())
		var level := LEVEL * body.rig.height_k
		var tall := float(belt.meta.campos.placa[1]) * .5 + 6.0
		for i in at.size():
			if rows[i * 4] > .5:
				continue
			var far := (at[i].y - level) / mm
			var flat := Vector2(at[i].x, at[i].z) - _girth_mid
			# Na frente o pano fica preso até o pé da placa, que é bem mais alta que o couro.
			var hold := lerpf(62.0, maxf(62.0, tall), 1.0 - smoothstep(.55, .95, absf(flat.angle()) * flat.length() / (wide() * mm)))
			# Embaixo do couro o pano abre logo: preso mais para baixo, o cós do calção furava a camiseta.
			var w := 1.0 - smoothstep(hold, maxf(190.0, hold + 70.0), far) if far > 0.0 else 1.0 - smoothstep(hold - 8.0, hold + 20.0, -far)
			if w <= 0.0:
				continue
			var turn := fposmod(flat.angle() / TAU, 1.0) * RAYS
			var r := lerpf(_girth_r[int(turn) % RAYS], _girth_r[(int(turn) + 1) % RAYS], fposmod(turn, 1.0))
			# Abaixo do couro o pano ainda passa por cima do cós do calção; ali ele se esconde na espessura do couro da placa.
			r += lerpf(10.0, 22.0, smoothstep(40.0, 95.0, -far)) * mm
			# O shader ainda afasta o pano da pele: descontar aqui.
			var ease_ := _ease(body)
			# Pregas do pano apertado, que somem embaixo do couro.
			var fold := (.5 + .5 * sin(flat.angle() * 15.0 + 2.0 * sin(flat.angle() * 4.0))) * 9.0 * mm * (1.0 - w) * w * 4.0
			var to := _girth_mid + flat.normalized() * minf(flat.length() + ease_, r + fold)
			var goal := Vector3(to.x, at[i].y, to.y) - ns[i] * ease_
			moved[i] = (goal - at[i]) * w
		var shape := []
		shape.resize(3)
		shape[0] = moved
		shape[1] = ns
		var m := ArrayMesh.new()
		m.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_RELATIVE
		m.add_blend_shape("cinto")
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [shape], {}, Human3D.FMT)
		m.custom_aabb = old.custom_aabb
		tee.mesh = m
	tee.set_blend_shape_value(0, k)
