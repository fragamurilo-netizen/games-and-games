extends RefCounted
## Acesso da laje à rua. O eixo +Z local sempre aponta para fora da porta.
## Em encosta, os lances voltam sobre o próprio patamar ao longo da fachada
## para não jogar uma escadaria comprida no meio da rua.

const HALF := 0.56
const LIP := 0.5
const LANDING := LIP + HALF
const MAX_GRADE := 0.84
const CLEARANCE := 2.52

var frame: Transform3D
var ground: Callable
var building: Building
var root_body: StaticBody3D
var mesh := MeshBatch.new()
var stone: Material
var iron: Material
var path := PackedVector3Array([Vector3.ZERO])


func build(b: Building, body: StaticBody3D, at: Vector3, outside: Vector3, sample: Callable, main: bool) -> void:
	building = b
	root_body = body
	ground = sample
	frame = Transform3D(Basis(Vector3.UP, atan2(outside.x, outside.z)), at)
	var height := _drop(0.0, LIP + 0.35)
	if height < 0.055:
		return
	stone = Mats.surface("cimento_liso")
	iron = Mats.surface("metal_escuro")
	var start := Vector3(0, 0, LIP)
	var foot := _foot(start, Vector3.BACK, 2.18)
	if foot.is_finite():
		_span(start, foot)
	elif main:
		_switchback()
	if mesh.is_empty():
		return
	var instance := MeshInstance3D.new()
	instance.name = "acesso_principal" if main else "acesso_secundario"
	instance.mesh = mesh.commit()
	instance.transform = frame
	b.floor_nodes[0].add_child(instance)
	if main:
		path.reverse()
		b.entry_path = (b.transform * frame) * path


func _drop(x: float, z: float) -> float:
	var pos := building.transform * (frame * Vector3(x, 0, z))
	return pos.y - float(ground.call(pos.x, pos.z))


func _foot(p: Vector3, dir: Vector3, max_run: float) -> Vector3:
	# Procura o primeiro ponto de encontro com o chão sem atravessar
	# a guia. A ponta entra 3 cm no relevo para não deixar fresta.
	var run := 0.48
	for i in 6:
		var q := p + dir * run
		var drop := maxf(0.035, _drop(q.x, q.z) + p.y + 0.03)
		if drop <= run * (MAX_GRADE if run >= max_run - 0.005 else 0.64):
			q.y = p.y - drop
			return q
		if run >= max_run:
			break
		run = minf(max_run, maxf(run + 0.12, drop * 1.60))
	return Vector3.INF


func _switchback() -> void:
	var along := frame.basis.x
	var extent := absf(along.x) * float(building.plan.w) + absf(along.z) * float(building.plan.d)
	var u := frame.origin.dot(along)
	var side := -1.0 if u > 0 else 1.0
	# Uma volta completa precisa deixar vão para a cabeça sob o lance superior.
	var run := clampf(extent * 0.5 + absf(u) - HALF * 3.0 - 1.0, CLEARANCE / MAX_GRADE, 5.6)
	var center := Vector3(0, 0, LANDING)
	path.append(center)
	var forward := Vector3.RIGHT * side
	_deck(center, HALF)
	for i in 9:
		var top := center + forward * HALF
		var foot := _foot(top, forward, run)
		if foot.is_finite():
			_span(top, foot)
			return
		var bottom := top + forward * run
		var gap := _drop(bottom.x, bottom.z) + bottom.y
		bottom.y -= clampf(gap, CLEARANCE, run * MAX_GRADE)
		_span(top, bottom)
		var next_z := LANDING + (2.0 * HALF if i % 2 == 0 else 0.0)
		var mid := bottom + forward * HALF
		path.append(mid)
		mid.z = LANDING + HALF
		_deck(mid, HALF * 2.0)
		center = Vector3(mid.x, mid.y, next_z)
		path.append(center)
		forward = -forward


func _solid(basis: Basis, top: Vector3, width: float, depth: float, thickness: float, visible: bool) -> void:
	var xf := Transform3D(basis, top - basis.y * (thickness * 0.5))
	var size := Vector3(width, thickness, depth)
	if visible:
		mesh.box(xf, size, stone)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.name = "acesso_%d" % root_body.get_child_count()
	cs.transform = frame * xf
	root_body.add_child(cs)


func _deck(center: Vector3, half_depth: float) -> void:
	_solid(Basis.IDENTITY, center, 2.0 * HALF, half_depth * 2.0, 0.14, true)


func _span(a: Vector3, b: Vector3) -> void:
	var delta := b - a
	var run := Vector2(delta.x, delta.z).length()
	var basis := Basis(Vector3.UP, atan2(delta.x, delta.z))
	var pitch := atan2(-delta.y, run)
	var slope := basis * Basis(Vector3.RIGHT, pitch)
	var flat := -delta.y < 0.24
	_solid(slope, (a + b) * 0.5, HALF * 2.0, delta.length(), 0.12, flat)
	path.append(a)
	path.append(b)
	if flat:
		return
	# Física lisa, degraus de até 18 cm e dois perfis de apoio por baixo.
	var n := ceili(-delta.y / 0.18)
	for i in n:
		var mid := a.lerp(b, (i + 0.5) / n)
		var thick := -delta.y / n + 0.045
		mesh.box(Transform3D(basis, mid - Vector3.UP * (thick * 0.5)), Vector3(2.0 * HALF, thick, run / n), stone)
	for sign_x: float in [-1.0, 1.0]:
		var side := basis.x * sign_x
		var mid := (a + b) * 0.5
		mesh.box(Transform3D(slope, mid + side * 0.42 - Vector3.UP * 0.18), Vector3(0.09, 0.15, delta.length()), iron)
		if -delta.y < 0.54:
			continue
		var edge := side * (HALF - 0.045)
		mesh.box(Transform3D(slope, mid + edge + Vector3.UP * 0.88), Vector3(0.048, 0.055, delta.length()), iron)
		var count := ceili(run / 1.2)
		for i in count + 1:
			var foot := a.lerp(b, lerpf(0.06, 0.94, float(i) / count))
			mesh.box_at(foot + edge + Vector3.UP * 0.39, Vector3(0.043, 0.985, 0.043), iron)
