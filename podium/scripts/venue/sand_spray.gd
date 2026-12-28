extends MultiMeshInstance3D
## Grupos de grãos úmidos ou soltos. O mesmo relógio da prova controla
## a gravidade, a desaceleração do ar e o instante em que voltam à areia.
const LIMIT := 460
var _rand := RandomNumberGenerator.new()
var _p := PackedVector3Array()
var _v := PackedVector3Array()
var _r := PackedFloat32Array()
var _skips := PackedByteArray()
var _cap := 0
var count := 0


func _init() -> void:
	_rand.seed = 55413
	_cap = LIMIT if Stage.quality >= 2 else LIMIT / 2
	_p.resize(_cap)
	_v.resize(_cap)
	_r.resize(_cap)
	_skips.resize(_cap)
	var mat := StandardMaterial3D.new()
	mat.roughness = 0.89
	mat.vertex_color_use_as_albedo = true
	var clump := SphereMesh.new()
	clump.radius = 1.0
	clump.height = 1.62
	clump.radial_segments = 5
	clump.rings = 2
	clump.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = clump
	multimesh.instance_count = _cap
	multimesh.visible_instance_count = 0
	for i in _cap:
		multimesh.set_instance_color(i, Color("#b0915d").lerp(Color("#f3deb0"), _rand.randf()).srgb_to_linear())
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func emit(p: Vector3, dir: Vector3, strength: float) -> void:
	var d := Vector3(dir.x, 0.0, dir.z).normalized()
	var power := clampf(strength, 0.10, 1.55)
	# A cova já foi aberta neste passo. Os grãos saem da crista ou do plano
	# anterior ao golpe, sem brotar abaixo da nova depressão.
	var bed := get_parent()
	var y := maxf(bed.surface(p), bed.level(p)) + 0.022
	# A água aglomera os grãos. Menos grupos, mais pesados e menos dispersos.
	var wet: float = bed.wetness
	var n := roundi(0.19 * _cap * power * (1.0 - 0.47 * wet))
	for i in range(count, mini(count + n, _cap)):
		_skips[i] = 0
		var ray := Vector3.BACK.rotated(Vector3.UP, _rand.randf() * TAU)
		var speed := _rand.randf_range(0.3, 1.0) * sqrt(power) * (1.0 - 0.30 * wet)
		_p[i] = Vector3(p.x, y, p.z) + ray * _rand.randf_range(0.02, 0.105)
		_v[i] = (d * 2.05 + ray * _rand.randf_range(0.55, 2.4) + Vector3.UP * _rand.randf_range(1.1, 3.6)) * speed
		_r[i] = _rand.randf_range(0.003, 0.011) * (0.68 + 0.32 * power) * (1.0 + 0.23 * wet)
		count += 1


## Grãos finos deixam o pé com parte da velocidade da passada.
func shed(p: Vector3, velocity: Vector3, side: int) -> void:
	for i in range(count, mini(count + 5, _cap)):
		_skips[i] = 1
		var jitter := Vector3(_rand.randf_range(-0.038,0.038), _rand.randf_range(-0.048,0.0), _rand.randf_range(-0.054,0.054))
		_p[i] = p + jitter
		_v[i] = velocity.limit_length(7.0) * _rand.randf_range(0.24,0.52) + jitter * 6.0 + Vector3.RIGHT * (side - 0.5) * 0.27
		_r[i] = _rand.randf_range(0.0012,0.0031)
		count += 1


func advance(dt: float, bed: Node3D) -> void:
	if count == 0:
		return
	var i := 0
	while i < count:
		var p := _p[i]
		var v := _v[i]
		# Trajetória com arrasto linear. Passo analítico evita saltos em câmera lenta.
		var drag := 0.009 / _r[i]
		var terminal := Vector3.DOWN * (9.81 / drag)
		var decay := exp(-dt * drag)
		p += terminal * dt + (v - terminal) * ((1.0 - decay) / drag)
		_v[i] = terminal + (v - terminal) * decay
		_p[i] = p
		var surface_y: float = bed.surface(p) + _r[i] if v.y < 0.0 else -INF
		if p.y <= surface_y:
			# Um grão compacto pode saltar uma vez. A areia fofa dissipa a maior parte da energia.
			if _skips[i]==0 and _r[i]>0.005 and _v[i].y < -1.15 - 1.55 * bed.wetness:
				_skips[i] = 1
				p.y = surface_y + 0.0005
				_p[i] = p
				_v[i] *= Vector3(0.39,-0.18,0.39) * (1.0 - 0.72 * bed.wetness)
				multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*_r[i]),p))
				i += 1
				continue
			if _r[i] >= 0.008:
				bed.deposit(p, _r[i] * 0.14)
			count -= 1
			_p[i] = _p[count]
			_v[i] = _v[count]
			_r[i] = _r[count]
			_skips[i] = _skips[count]
			continue
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * _r[i]), p))
		i += 1
	multimesh.visible_instance_count = count
