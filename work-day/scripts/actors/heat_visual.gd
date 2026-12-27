extends RefCounted
## Suor e gestos de calor. A umidade é da simulação, mas os movimentos são
## apenas visuais, calculados sobre o braço livre depois da pose do quadro.
const B = preload("res://scripts/actors/body/bones.gd")
const DROP_COUNT := 6
const START_Y := [0.038,0.012,0.040]
const WIPE := 1
const FAN := 2
static var _bead: ArrayMesh

var _drops: MultiMeshInstance3D
var _body: MeshInstance3D
var _anim: HumanAnimator
var _eyes := Vector3.ZERO
var _span := 0.03
var _time := 0.0
var _variation := 0.0
var _wait := -1.0
var _gesture := 0
var _next := WIPE
var _elapsed := 0.0
var _cooldown := 0.0


static func _drop_shape() -> ArrayMesh:
	if _bead != null:
		return _bead
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.16
	mat.clearcoat_enabled = true
	mat.clearcoat = 0.88
	mat.emission_enabled = true
	mat.emission = Color("62c6e7")
	mat.emission_energy_multiplier = 0.15
	var mb := MeshBatch.new()
	var water := Color("78cce7").srgb_to_linear()
	mb.sphere(Transform3D.IDENTITY,Vector3(1,1.11,0.78),mat,water,5,8)
	mb.cyl(Transform3D.IDENTITY,1.0,0.07,1.97,mat,water,8)
	mb.sphere(Transform3D(Basis.IDENTITY,Vector3(-0.26,0.35,0.71)),Vector3(0.31,0.47,0.18),mat,Color.WHITE,4,6)
	_bead = mb.commit()
	return _bead


func _attach(w: Worker) -> void:
	var sk := w.anim.sk
	_body = sk.get_node("malha")
	_anim = w.anim
	var left := sk.get_bone_rest(B.OLHO_E).origin
	var right := sk.get_bone_rest(B.OLHO_D).origin
	_eyes = left.lerp(right,0.5)
	_span = clampf(absf(left.x-right.x)*0.5,0.024,0.038)
	_variation = fposmod(absf(sin(w._seed*0.351))*11,1)
	_wait = 1.2+_variation*4.2
	_next = WIPE if w.is_boss or _variation < 0.5 else FAN
	_gesture = 0
	_drops = MultiMeshInstance3D.new()
	_drops.name = "Gotas"
	_drops.layers = _body.layers
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.multimesh = MultiMesh.new()
	_drops.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_drops.multimesh.mesh = _drop_shape()
	_drops.multimesh.instance_count = DROP_COUNT
	w.body.add_child(_drops)


func sync(w: Worker, delta: float) -> void:
	# As navegações temporárias do elevador e das cenas externas não têm clima.
	var climate := w.sim.climate
	var heat := 0.0
	if climate != null:
		heat = clampf(climate.sweat("boss" if w.is_boss else w.emp.id),0,1)
	if heat < 0.10 or w.anim.confront.fallen or not _in_range(w):
		if is_instance_valid(_drops):
			_drops.hide()
		if _gesture != 0:
			_cancel(w.anim)
		return
	if not is_instance_valid(_drops) or _anim != w.anim:
		_attach(w)
	# O rig pode ter trocado de camada depois da criação assíncrona do corpo.
	if _drops.layers != _body.layers:
		_drops.layers = _body.layers
	_drops.visible = _body.visible
	var dt := minf(maxf(delta,0),0.085)
	_time += dt
	_cooldown = maxf(0.0,_cooldown-dt)
	var head := w.anim.sk.get_bone_global_pose(B.CABECA)
	_drops.transform = head
	_animate(w,heat,dt,head)
	_condensation(heat)


# Em um primeiro plano, o tronco pode já estar fora da imagem.
func _in_range(w: Worker) -> bool:
	if w.anim.lod <= 1:
		return true
	return w.anim.face_on and is_instance_valid(Worker.view_cam) and Worker.view_cam.is_position_in_frustum(
		w.global_position+Vector3.UP*(w.head_h-0.13+w.anim._cur_root.y))


func _condensation(heat: float) -> void:
	var count := clampi(ceili(heat*DROP_COUNT),1,DROP_COUNT)
	var zoom := 1.0
	if is_instance_valid(Worker.view_cam):
		var distance := Worker.view_cam.global_position.distance_to(_drops.global_position)
		zoom = clampf(0.76+distance*0.094,1.0,2.25)
	var size := lerpf(0.0030,0.0057,heat)*zoom
	var batch := _drops.multimesh
	if batch.visible_instance_count != count:
		batch.visible_instance_count = count
	for i in count:
		var side := -1.0 if i%2 == 0 else 1.0
		var phase := fposmod(_time*(0.26+0.21*heat)+i*0.413+_variation,1.0)
		var slide := smoothstep(0.21,0.96,phase)
		var seed_y: float = START_Y[i>>1]
		var temple := i < 4
		# As gotas maiores descem pelas têmporas. As outras permanecem sobre as
		# sobrancelhas, em vez de surgir nos olhos mesmo em rostos com óculos.
		var offset := Vector3.ZERO
		offset.x = side*(_span+0.020+0.014*slide+0.006*(i>>1)) if temple else side*(0.013+0.019*slide)
		offset.y = seed_y-(0.095 if temple else 0.014)*slide
		offset.z = (0.006-0.017*slide if temple else 0.020) + 0.003*zoom
		var scale := size*(0.82+0.12*(i%3))*smoothstep(0,0.14,phase)*(1-smoothstep(0.84,1,phase))
		scale *= 1-smoothstep(0.0,0.46,_cooldown)
		var tilt := Basis(Vector3.BACK,side*(0.15 if temple else 0.32))
		batch.set_instance_transform(i,Transform3D(tilt.scaled(Vector3.ONE*maxf(scale,0.00001)),_eyes+offset))


func _free(w: Worker) -> bool:
	var a := w.anim
	var speaking: bool = (w.sim.boss.talking or w.sim.boss.fala != "") if w.is_boss else (w.emp.talking or w.emp.fala != "")
	return not speaking and a.pose in ["em_pe","sentado","relaxar"] and a._blend >= 0.99 \
		and not a.talking and not a.aiming and a.hold == "" and a.action == "" and a.prop == "" \
		and not a.office_cup and a.hand_contacts.is_empty() and a.encounter.weight <= 0.001 \
		and a.improv.kind == "" and a.confront.kind == "" and w.chat_performance.is_empty() \
		and w._visual_speed < 0.055 and (not w.is_boss or w.sim.boss.task.is_empty())


func _cancel(a: HumanAnimator) -> void:
	if a == _anim:
		var start := B.BRACO_D if _gesture == WIPE else B.BRACO_E
		for i in range(start,start+3):
			a.sk.set_bone_pose_rotation(i,a._cur_rot[i])
	_gesture = 0
	_wait = 2.5+_variation*3.6


func _animate(w: Worker, heat: float, dt: float, head: Transform3D) -> void:
	var a := w.anim
	if heat < 0.36 or not _free(w):
		if _gesture:
			_cancel(a)
		return
	if not _gesture:
		_wait -= dt
		if _wait > 0:
			return
		_elapsed = 0.0
		_gesture = _next
		_next = FAN if _gesture == WIPE else WIPE
	var duration := 1.63 if _gesture == WIPE else 2.17
	_elapsed += dt
	if _elapsed >= duration:
		_cancel(a)
		_wait = lerpf(27.0,9.5,heat)*(0.81+0.38*_variation)
		return
	var weight := smoothstep(0,0.42,_elapsed)*(1-smoothstep(duration-0.43,duration,_elapsed))
	var side := -1 if _gesture == WIPE else 1
	# Não gravar em _cur_rot. A animação de locomoção, a pose de partida
	# de uma transição e as mãos da próxima atividade continuam intactas.
	var pose := a._cur_rot.duplicate()
	var at: Vector3
	var wrist: Quaternion
	if _gesture == WIPE:
		var pass_ := smoothstep(0.42,1.15,_elapsed)
		var approach := smoothstep(0.16,0.56,_elapsed)*(1-smoothstep(1.10,1.51,_elapsed))
		var brow := _eyes+Vector3(-0.133+pass_*0.118,0.051,0.054)
		at = head*(_eyes+Vector3(-0.157,-0.148,0.195)).lerp(brow,approach)
		wrist = head.basis.get_rotation_quaternion()*a.qz(97-pass_*15)*a.qy(-67)
		if pass_ > 0.85 and _elapsed < 1.20:
			_cooldown = 0.93
	else:
		var wave := sin((_elapsed-0.4)*12.2)
		at = head*(_eyes+Vector3(0.135+0.024*wave,-0.172,0.15+0.064*wave))
		wrist = a.qx(-157+28*wave)*a.qz(-18)*a.qy(26)
	a._reach_handle(pose,a._cur_root,side,at,weight,wrist,1)
	var start := B.BRACO_D if _gesture == WIPE else B.BRACO_E
	for i in range(start,start+3):
		a.sk.set_bone_pose_rotation(i,pose[i])
