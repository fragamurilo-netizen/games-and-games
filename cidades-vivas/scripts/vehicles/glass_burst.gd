class_name GlassBurst
extends MultiMeshInstance3D
## Vidro temperado estourando: cubinhos que voam, quicam no chão e ficam ali um tempo. Uma malha só
## para todos (uma chamada de desenho) e conta simples de queda, sem corpo de física por caco.

const LIFE := 45.0

var _pos := PackedVector3Array()
var _vel := PackedVector3Array()
var _rot: Array[Basis] = []
var _spin := PackedVector3Array()
var _ground := PackedFloat32Array()
var _t := 0.0
var _resting := 0


## `area`: moldura do vidro no mundo (centro, com x = lado para fora, z = comprimento, y = altura).
static func burst(parent: Node, area: Transform3D, size: Vector2, inward: float, ground_y: float, floor_y: float) -> void:
	var g := GlassBurst.new()
	var count := clampi(int(size.x * size.y * 260.0), 40, 130)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cube := BoxMesh.new()
	cube.size = Vector3(0.011, 0.009, 0.005)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.72, 0.86, 0.83, 0.62)
	mat.roughness = 0.06
	mat.metallic_specular = 0.9
	cube.material = mat
	mm.mesh = cube
	mm.instance_count = count
	g.multimesh = mm
	g.top_level = true
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.visibility_range_end = 40.0
	parent.add_child(g)
	g.global_transform = Transform3D.IDENTITY
	g.custom_aabb = AABB(area.origin - Vector3.ONE * 4.0, Vector3.ONE * 8.0)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var out := area.basis.x.normalized()
	for i in count:
		var u := rng.randf_range(-0.5, 0.5)
		var w := rng.randf_range(-0.5, 0.5)
		g._pos.append(area.origin + area.basis.z.normalized() * u * size.x + Vector3.UP * w * size.y)
		# a pancada empurra para dentro; parte volta e cai do lado de fora
		var way := -1.0 if rng.randf() < inward else 0.5
		var hit := 1.0 - minf(Vector2(u, w).length() * 1.4, 0.8)
		g._vel.append(out * way * rng.randf_range(0.4, 2.6) * hit + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.2, 1.0), rng.randf_range(-0.5, 0.5)))
		g._spin.append(Vector3(rng.randf_range(-14, 14), rng.randf_range(-14, 14), rng.randf_range(-14, 14)))
		g._rot.append(Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.7)))
		g._ground.append(floor_y if way < 0.0 else ground_y)
		mm.set_instance_transform(i, Transform3D(g._rot[i], g._pos[i]))


func _process(delta: float) -> void:
	_t += delta
	if _t > LIFE:
		queue_free()
		return
	if _resting >= _pos.size():
		return
	var dt := minf(delta, 0.05)
	_resting = 0
	for i in _pos.size():
		var vel := _vel[i]
		if vel == Vector3.ZERO:
			_resting += 1
			continue
		vel.y -= 9.8 * dt
		var p := _pos[i] + vel * dt
		_rot[i] = Basis.from_euler(_spin[i] * dt) * _rot[i]
		if p.y < _ground[i]:
			p.y = _ground[i]
			vel = Vector3(vel.x * 0.45, -vel.y * 0.28, vel.z * 0.45)
			_spin[i] *= 0.4
			if vel.length() < 0.35:
				vel = Vector3.ZERO
		_pos[i] = p
		_vel[i] = vel
		multimesh.set_instance_transform(i, Transform3D(_rot[i], p))
