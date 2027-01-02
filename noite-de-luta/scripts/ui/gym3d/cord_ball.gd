extends Node3D
## Teto-solo: a bola de couro presa por elástico em cima e embaixo. Leve e nervosa, volta na cara de quem bate.
const M := ArenaBowl.METER
## Ida e volta completa, em segundos, e o quanto o elástico segura.
const LAP := 0.96
const DRAG := 0.62

var off := Vector2.ZERO ## fuga no piso, em metros (x e z do mundo)
var pace := Vector2.ZERO
var height := 1.55 ## altura da bola, em metros
var _ball := MeshInstance3D.new()
var _cords: Array[MeshInstance3D] = []
var _top := 3.2
var _spin := 0.0


func hang(parent: Node3D, at: Vector3, top: float, tint: Color, band: Color) -> void:
	parent.add_child(self)
	position = at * M
	_top = top
	var skin := StandardMaterial3D.new()
	skin.albedo_color = tint
	skin.roughness = 0.38
	skin.metallic_specular = 0.6
	skin.rim_enabled = true
	skin.rim = 0.3
	var s := SphereMesh.new()
	s.radius = 0.115 * M
	s.height = 0.25 * M
	s.radial_segments = 28
	s.rings = 14
	_ball.mesh = s
	_ball.material_override = skin
	add_child(_ball)
	var seam := StandardMaterial3D.new()
	seam.albedo_color = band
	seam.roughness = 0.6
	for turn: float in [0.0, PI * 0.5]:
		var t := MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 0.112 * M
		ring.outer_radius = 0.1195 * M
		ring.rings = 28
		ring.ring_segments = 6
		t.mesh = ring
		t.material_override = seam
		t.rotation = Vector3(PI * 0.5, turn, 0)
		t.scale = Vector3(1, 1, 1.08)
		_ball.add_child(t)
	var rubber := StandardMaterial3D.new()
	rubber.albedo_color = Color("#1B1C1F")
	rubber.roughness = 0.7
	var rope := CylinderMesh.new()
	rope.top_radius = 0.009 * M
	rope.bottom_radius = 0.009 * M
	rope.height = 1.0
	rope.radial_segments = 6
	rope.rings = 0
	for i in 2:
		var c := MeshInstance3D.new()
		c.mesh = rope
		c.material_override = rubber
		add_child(c)
		_cords.append(c)
	var hook := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.10 * M
	disc.bottom_radius = 0.12 * M
	disc.height = 0.05 * M
	disc.radial_segments = 20
	disc.rings = 0
	hook.mesh = disc
	hook.material_override = rubber
	hook.position.y = 0.025 * M
	add_child(hook)
	_lay()


func fit(y: float) -> void:
	height = y
	_lay()


func _lay() -> void:
	var at := Vector3(off.x, height - off.length() * 0.10, off.y) * M
	_ball.position = at
	_ball.rotation.y = _spin
	_cords[0].transform = ArenaSet.aim_beam(Vector3(0, _top, 0) * M, at + Vector3(0, 0.12 * M, 0))
	_cords[1].transform = ArenaSet.aim_beam(Vector3(0, 0.04, 0) * M, at - Vector3(0, 0.12 * M, 0))


func middle() -> Vector3:
	return _ball.global_position


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	if off.length_squared() + pace.length_squared() < 0.00001:
		return
	var w := TAU / LAP
	# Passo curto: a mola é dura e o quadro do celular é longo.
	var n := maxi(1, ceili(delta / 0.012))
	for i in n:
		var d := delta / n
		pace -= off * w * w * d
		pace *= exp(-DRAG * d)
		off += pace * d
	off = off.limit_length(0.95)
	_spin += pace.length() * delta * 2.0
	_lay()


func hit(dir: Vector2, force: float) -> void:
	pace = pace * 0.15 + dir.normalized() * force


## [quanto fugiu para longe de quem bate, velocidade nesse rumo], em metros e metros por segundo.
func drive(way: Vector2) -> Vector2:
	return Vector2(off.dot(way), pace.dot(way))
