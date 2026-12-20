extends RefCounted
## Efeitos curtos por personagem. A mancha é fixada no chão, não no pé.
## O relógio da simulação congela tanto as partículas quanto o clarão.
const B = preload("res://scripts/actors/body/bones.gd")
const Motion = preload("res://scripts/actors/confrontation_motion.gd")
const Sidearm = preload("res://scripts/actors/sidearm_prop.gd")
var prop: Sidearm
var flash: MeshInstance3D
const Stream = preload("res://scripts/actors/prank_stream.gd")
var _stream: Stream
var cover: CensorMosaic
var splash: MultiMeshInstance3D
var drops: MultiMeshInstance3D
var pool: MeshInstance3D
var _marked := false
var _start := 0.0
var _flash_at := -100.0
var _day := -1
var _origin := Vector3.ZERO
var _front := Vector3.ZERO
var _severity := 0.0


static func _remove(node: Node3D) -> void:
	if is_instance_valid(node):
		node.hide()
		node.queue_free()


func _wipe() -> void:
	_remove(drops)
	_remove(pool)
	drops = null
	pool = null


func _put_away() -> void:
	for node: Node3D in [prop, flash, cover, _stream]:
		_remove(node)
	prop = null
	flash = null
	cover = null
	_stream = null
	splash = null
	_flash_at = -100.0


func clear() -> void:
	_wipe()
	_put_away()
	_marked = false
	_day = -1


func active() -> bool:
	return prop != null or cover != null or pool != null or _marked


func sync(w: Worker) -> void:
	var action := w.anim.confront
	var now := w.sim.abs_min
	if _day != w.sim.day:
		clear()
		_day = w.sim.day
	if action.kind == "shoot" and action.role == "boss":
		_weapon(w, action, now)
	elif action.kind == "prank" and action.role == "boss":
		_gag(w,action)
	elif prop != null or cover != null:
		_put_away()
	if action.blood and not _marked:
		_wipe()
		_impact(w,action,now)
	_marked = action.blood
	if pool != null:
		var t := maxf(0.0,(now - _start)*1.5)
		if not action.fallen and t >= 7.0:
			_wipe()
			return
		_scatter(t, action.fallen)


static func _mesh(w: Worker, label: String, mb: MeshBatch, fixed := false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = label
	m.mesh = mb.commit()
	m.top_level = fixed
	w.add_child(m)
	return m


static func _particles(w: Worker, label: String, amount: int, mesh: Mesh, fixed := false) -> MultiMeshInstance3D:
	var pieces := MultiMesh.new()
	pieces.transform_format = MultiMesh.TRANSFORM_3D
	pieces.mesh = mesh
	pieces.instance_count = amount
	var m := MultiMeshInstance3D.new()
	m.name = label
	m.multimesh = pieces
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.top_level = fixed
	w.add_child(m)
	return m


func _weapon(w: Worker, act: Motion, now: float) -> void:
	if prop == null:
		prop = Sidearm.new()
		w.add_child(prop)
		flash = prop.add_flare(w)
	if act.relative >= 0 and _flash_at < 0.0 and act.relative < 0.41:
		_flash_at = now
	prop.perform(w,(now - _flash_at) * 1.5)


func _gag(w: Worker, act: Motion) -> void:
	# O personagem permanece vestido. A censura é obrigatória mesmo quando
	# a opção geral está desligada e acompanha a inclinação do esqueleto.
	var sk := w.anim.sk
	var center := sk.global_transform * sk.get_bone_global_pose(B.RAIZ).origin
	center += w.global_basis * Vector3(0,-0.045*w.anim.H,0.095)
	if cover == null:
		cover = CensorMosaic.new()
		cover.size = Vector2(0.73,0.65)
		cover.force_visible = true
		cover.cell_px = 21.0
		w.add_child(cover)
		_stream = Stream.new()
		w.add_child(_stream)
		_stream.build(center+w.global_basis.z*0.08,act.target,act.outcome == "miss")
		splash = _stream.jet
	cover.global_position = center
	cover.visible = act.relative >= -1.12 and act.relative < 2.83
	_stream.sample(act.relative)


func _impact(w: Worker, act: Motion, now: float) -> void:
	var sk := w.anim.sk
	var bone := B.CABECA if act.kind == "punch" else B.PEITO
	var hit := sk.global_transform * sk.get_bone_global_pose(bone)
	_front = w.global_basis.z
	_origin = hit.origin + _front * 0.095 + Vector3.UP * 0.06
	_severity = 1.0 if act.fallen else (0.62 if act.kind == "shoot" else 0.43)
	_start = now - maxf(0.0,act.counter_time if act.role == "boss" else act.relative)/1.5
	var bead := SphereMesh.new()
	bead.radius = 0.013
	bead.height = 0.033
	bead.radial_segments = 9
	bead.rings = 3
	bead.material = Mats.painted(Color("b60824"),0.48)
	drops = _particles(w,"Impacto",19,bead,true)
	drops.global_position = _origin
	var stain := MeshBatch.new()
	var wine := Mats.painted(Color("790c21"),0.42)
	var scarlet := Mats.painted(Color("ac1225"),0.42)
	for i in 20:
		var angle := 2.4 * i
		var radius := 0.115 if i < 8 else 0.19 + (i%5)*0.049
		var origin := Vector3(cos(angle)*radius,0.00021*i,sin(angle)*radius*0.81)
		var size := 0.125 if i < 8 else 0.018 + (i%4)*0.006
		stain.sphere(Transform3D(Basis.IDENTITY,origin),Vector3(size*1.24,0.004,size),wine if i<8 else scarlet,4,8)
	stain.sphere(Transform3D.IDENTITY,Vector3(0.205,0.01,0.134),wine,4,12)
	pool = _mesh(w,"Mancha",stain,true)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var where := w.global_position + _front * (-0.49 if act.fallen and not act.seated else 0.18)
	pool.global_position = where + Vector3(0,0.018,0) + w.global_basis.x*0.205


func _scatter(t: float, down: bool) -> void:
	var scale := maxf(0.002,smoothstep(0.18,1.02,t)*_severity * (1.0 if down else 1.0 - smoothstep(5.6,7.0,t)))
	pool.scale = Vector3(scale,1,scale)
	pool.visible = t > 0.18
	if drops == null:
		return
	if t > 0.85:
		_remove(drops)
		drops = null
		return
	for i in drops.multimesh.instance_count:
		var q := i*2.4
		var force := 0.38 + (i%5)*0.27
		var velocity := Vector3(cos(q)*force,0.88-0.22*(i%8),sin(q)*force) + _front * 0.32
		var p := velocity*t + Vector3.DOWN*4.905*t*t
		var size := _severity * (1.0 + 0.26*(i%4)) if p.y + _origin.y > 0.018 else 0.002
		var direction := (velocity + Vector3.DOWN*9.81*t).normalized()
		var axes := Basis(Quaternion(Vector3.UP,direction))*Basis.from_scale(Vector3(0.74,1.57,0.78)*size)
		drops.multimesh.set_instance_transform(i,Transform3D(axes,p))
