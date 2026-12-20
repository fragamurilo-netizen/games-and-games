extends RefCounted
## Tudo fica no espaço local do Worker. O vapor sai da bebida e a fumaça
## lançada mantém o próprio percurso depois que o braço desce.
const Meshes = preload("res://scripts/actors/break_meshes.gd")
const Motion = preload("res://scripts/actors/break_motion.gd")
const B = preload("res://scripts/actors/body/bones.gd")
const MAX_PUFFS := 46
var item: MeshInstance3D
var level: MeshInstance3D
var ember: MeshInstance3D
var vapor: MultiMeshInstance3D
var _glow: StandardMaterial3D
var _kind := ""
var _last := 0.0
var _plumes: Array[Dictionary] = []
var _emit := 0.0
var _seed := 0


func clear() -> void:
	if _kind.is_empty():
		return
	item.hide()
	if vapor != null:
		vapor.hide()
	_plumes.clear()
	_kind = ""
	_last = 0.0
	_emit = 0.0


func sync(w: Worker) -> void:
	var a := w.anim
	var m := a.break_motion
	if a.pose != "break_time":
		clear()
		return
	if m.kind != _kind or m.progress < _last:
		clear()
		_setup(w, m.kind)
		_last = m.progress
	# Durante a transição, usa a posição interpolada do pulso real.
	var xf := m.object
	xf.origin += a.sk.get_bone_global_pose(B.MAO_D).origin - m.wrist
	item.transform = xf
	match m.kind:
		"smoke":
			var burn := lerpf(0.060, 0.013, m.progress)
			level.position.z = Motion.FILTER
			level.scale.z = burn
			ember.position.z = Motion.FILTER + burn
			_glow.emission_energy_multiplier = 0.85 + m.inhale * 3.7
		"coffee":
			level.position.y = 0.029 - 0.060 * m.consumed
		"water":
			level.position.y = -0.087
			level.scale.y = 0.129 - 0.12 * m.consumed
		"snack":
			var size := m.snack_height() + 0.012
			level.position.y = -0.012 + size * 0.5
			level.scale.y = size / 0.085
	if m.kind in ["smoke", "coffee"] and m.progress > _last:
		_particles(m, (m.progress - _last) * 7.5)
	_last = m.progress


func _setup(w: Worker, kind: String) -> void:
	_kind = kind
	if item == null:
		item = MeshInstance3D.new()
		item.name = "BreakItem"
		w.add_child(item)
		level = MeshInstance3D.new()
		item.add_child(level)
	item.mesh = Meshes.get_mesh(kind)
	item.show()
	level.visible = kind != "beer"
	level.transform = Transform3D.IDENTITY
	if level.visible:
		level.mesh = Meshes.get_mesh(kind + "_level")
	if kind == "smoke" and ember == null:
		ember = MeshInstance3D.new()
		item.add_child(ember)
		ember.mesh = Meshes.get_mesh("ember")
		_glow = StandardMaterial3D.new()
		_glow.vertex_color_use_as_albedo = true
		_glow.emission_enabled = true
		_glow.emission = Color("ea460e")
		ember.material_override = _glow
	if ember != null:
		ember.visible = kind == "smoke"
	if kind in ["smoke", "coffee"] and vapor == null:
		_make_vapor(w)


## O lote de partículas não avança durante a pausa do relógio da empresa.
func _make_vapor(w: Worker) -> void:
	vapor = MultiMeshInstance3D.new()
	vapor.name = "BreakVapor"
	w.add_child(vapor)
	vapor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	var radial := GradientTexture2D.new()
	radial.gradient = Gradient.new()
	radial.gradient.offsets = PackedFloat32Array([0, 0.47, 1])
	radial.gradient.colors = PackedColorArray([Color.WHITE, Color(1,1,1,0.37), Color(1,1,1,0)])
	radial.fill = GradientTexture2D.FILL_RADIAL
	radial.fill_from = Vector2(0.5,0.5)
	radial.fill_to = Vector2(1.0,0.5)
	mat.albedo_texture = radial
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	quad.material = mat
	batch.mesh = quad
	batch.instance_count = MAX_PUFFS
	batch.visible_instance_count = 0
	vapor.multimesh = batch


func _particles(m: Motion, dt: float) -> void:
	var smoke := _kind == "smoke"
	_emit += minf(dt, 0.18)
	while _emit >= 0.061:
		_emit -= 0.061
		if smoke:
			_add(item.transform * (ember.position + Vector3.BACK * 0.009), 0.19, 0.044, Vector3.UP * 0.24)
			if m.exhale > 0.05:
				_add(m.mouth + Vector3.BACK * 0.02, 0.46 * m.exhale, 0.129, Vector3(-0.07, 0.11, 0.39))
		elif m.lift < 0.66:
			_add(item.transform * (Vector3.UP * 0.052), 0.14, 0.041, Vector3.UP * 0.17)
	for i in range(_plumes.size()-1, -1, -1):
		var puff := _plumes[i]
		puff.age += dt
		if puff.age > 1.48:
			_plumes.remove_at(i)
			continue
		var age: float = puff.age
		var v := Vector3(0.039 * sin(age * 6.9 + puff.phase), 0.162 * age, 0.028 * cos(age * 4.9 + puff.phase))
		puff.pos += (puff.speed / (1.0 + age) + v) * dt
	var batch := vapor.multimesh
	batch.visible_instance_count = _plumes.size()
	vapor.visible = not _plumes.is_empty()
	for i in _plumes.size():
		var p := _plumes[i]
		var alpha: float = p.alpha * (1.0 - smoothstep(0.09, 1.48, p.age))
		var size: float = p.radius * (0.31 + 1.75 * p.age)
		batch.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), p.pos))
		batch.set_instance_color(i, Color(0.88, 0.92, 0.98, alpha))


func _add(origin: Vector3, alpha: float, radius: float, speed: Vector3) -> void:
	if _plumes.size() == MAX_PUFFS:
		_plumes.pop_front()
	_seed += 1
	_plumes.append({"pos":origin, "speed":speed, "alpha":alpha, "radius":radius, "age":0.0, "phase":_seed * 2.377})
