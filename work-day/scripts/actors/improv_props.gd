extends RefCounted
## Objetos temporários das cenas. Bases e detalhes vão na mesma malha.
## A mão acompanha o esqueleto e a bola se torna independente ao ser solta.
const B = preload("res://scripts/actors/body/bones.gd")
const Motion = preload("res://scripts/actors/improv_motion.gd")
const PAPER := Color("f5edde")
const RED := Color("d84331")
const TEAL := Color("167580")
const GOLD := Color("ffc342")
const INK := Color("102332")
static var _jingles := {}
var speaker: AudioStreamPlayer3D
var held: MeshInstance3D
var extra: MeshInstance3D
var basket: MeshInstance3D
var confetti: MultiMeshInstance3D
var _key := ""
var _from := Vector3.ZERO
var _spray := Vector3.ZERO
var _shot := -1
var _burst := -1
var _finish := Vector3.ZERO


func clear() -> void:
	if _key == "":
		return
	if is_instance_valid(speaker):
		speaker.stop()
		speaker.stream = null
		speaker = null
	for node: Node in [held, extra, basket, confetti]:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	held = null
	extra = null
	basket = null
	confetti = null
	_key = ""
	_shot = -1
	_burst = -1


static func _xf(x := 0.0, y := 0.0, z := 0.0) -> Transform3D:
	return Transform3D(Basis.IDENTITY, Vector3(x, y, z))


static func _add(w: Worker, mesh: ArrayMesh, label: String, attached := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.name = label
	if attached:
		part.layers = 1 << (CameraRig.PLAYER_LAYER - 1)
	w.add_child(part)
	return part


func _build(w: Worker, act: Motion) -> void:
	var mb := MeshBatch.new()
	var paint := Mats.vertex_colored(0.54)
	var gold := Mats.painted(Color("f5b938"), 0.23, 0.82, 0.2)
	var dark := Mats.painted(INK, 0.41, 0.31)
	var variant := act.choice == 1
	match act.kind:
		"printer":
			mb.box(_xf(0.099,0,0),Vector3(0.21,0.293,0.002),paint,PAPER)
			mb.box(_xf(0.099,0.11,0.0015),Vector3(0.18,0.034,0.001),paint,RED if variant else TEAL)
			for k in 10:
				var line := 0.18 - 0.009 * (k%4)
				mb.box(_xf(0.009 + line * 0.5,0.073-k*0.019,0.0015),Vector3(line,0.006,0.001),paint,INK)
			mb.cyl(_xf(0.151,-0.089,0.002).rotated_local(Vector3.RIGHT,PI/2),0.029,0.029,0.002,paint,RED)
			mb.cyl(_xf(0.151,-0.089,0.004).rotated_local(Vector3.RIGHT,PI/2),0.023,0.023,0.001,paint,PAPER)
		"radio":
			mb.cyl(_xf(0,-0.088),0.017,0.023,0.155,dark)
			mb.cyl(_xf(0,0.049),0.024,0.024,0.018,gold)
			mb.sphere(_xf(0,0.089),Vector3(0.043,0.052,0.043),paint,INK)
			mb.cyl(_xf(0,0.085),0.044,0.044,0.009,gold)
			var box := MeshBatch.new()
			box.rbox(_xf(0,-0.152),Vector3(0.36,0.199,0.134),0.017,paint,TEAL if variant else RED)
			box.tube(PackedVector3Array([Vector3(-0.093,-0.06,0),Vector3(-0.093,0,0),Vector3(0.093,0,0),Vector3(0.093,-0.06,0)]),PackedFloat32Array([0.012,0.011,0.011,0.012]),dark)
			for side: int in [-1,1]:
				var xf := _xf(0.096*side,-0.165,0.063).rotated_local(Vector3.RIGHT,PI/2)
				box.cyl(xf,0.071,0.071,0.009,gold)
				box.cyl(xf.translated_local(Vector3(0,0.009,0)),0.064,0.058,0.008,dark)
				box.cyl(xf.translated_local(Vector3(0,0.017,0)),0.027,0.027,0.005,paint,TEAL if variant else RED)
			box.box(_xf(0,-0.077,0.067),Vector3(0.197,0.023,0.005),paint,PAPER)
			for k in 13:
				box.box(_xf((k-6)*0.014,-0.077,0.072),Vector3(0.003,0.017 if k%2 == 0 else 0.009,0.003),paint,INK)
			extra = _add(w, box.commit(), "RadioPortatil")
			speaker = AudioStreamPlayer3D.new()
			speaker.max_distance = 18
			speaker.volume_db = -11.0
			extra.add_child(speaker)
			speaker.stream = _jingle(act.choice)
			speaker.play()
		"birthday":
			mb.cyl(_xf(0,0.008),0.165,0.175,0.013,paint,TEAL,32)
			mb.cyl(_xf(0,0.021),0.138,0.138,0.09,paint,Color("623019"),32)
			mb.cyl(_xf(0,0.054),0.141,0.141,0.021,paint,Color("f09787"),32)
			mb.cyl(_xf(0,0.111),0.142,0.142,0.019,paint,PAPER,32)
			for k in 19:
				var angle := TAU*k/19
				mb.sphere(_xf(0.121*cos(angle),0.13,0.121*sin(angle)),Vector3(0.016,0.022,0.016),paint,RED if k%3==0 else PAPER,4,7)
			if not variant:
				var card := _xf(0,0.168,0.065).rotated_local(Vector3.RIGHT,-0.27)
				mb.box(card,Vector3(0.122,0.078,0.004),paint,GOLD)
				for k in 3:
					mb.box(card.translated_local(Vector3(0,0.017-k*0.017,0.003)),Vector3(0.087,0.005,0.002),paint,INK)
			var fire := MeshBatch.new()
			for i in (3 if variant else 1):
				var x := (i-1) * 0.058 if variant else 0.0
				mb.cyl(_xf(x,0.127),0.009,0.009,0.073,paint,TEAL if i%2 else RED,10)
				fire.sphere(_xf(x,0.013),Vector3(0.01,0.02,0.01),Mats.emissive(Color("ffb223"),2.3),Color.WHITE,4,8)
			extra = _add(w, fire.commit(), "Velas")
		"party":
			mb.cyl(_xf(0,-0.095), 0.023, 0.033, 0.184, paint, TEAL)
			for k in 4:
				mb.cyl(_xf(0, k*0.042 - 0.081), 0.025 + k*0.0023, 0.026 + k*0.0023, 0.014, paint, GOLD)
			mb.cyl(_xf(0,0.075), 0.034, 0.041, 0.044, paint, RED)
			var hat := MeshBatch.new()
			hat.cyl(_xf(), 0.088, 0.004, 0.196, paint, RED)
			for k in 3:
				hat.cyl(_xf(0,0.017 + 0.046*k), 0.082 - 0.0197*k, 0.077 - 0.0197*k, 0.012, paint, GOLD if k % 2 else TEAL)
			hat.sphere(_xf(0,0.198), Vector3.ONE * 0.019, gold)
			extra = _add(w, hat.commit(), "Chapeu")
			_sprinkles(w)
		"trophy":
			mb.rbox(_xf(0,-0.085), Vector3(0.187,0.049,0.127), 0.012, dark)
			mb.box_at(Vector3(0,-0.085,0.064),Vector3(0.092,0.024,0.003),gold)
			mb.cyl(_xf(0,-0.061),0.06,0.024,0.066,gold)
			mb.cyl(_xf(),0.024,0.041,0.077,gold)
			if variant:
				# Um caracol dourado para o troféu da enrolação.
				mb.sphere(_xf(0,0.09),Vector3(0.112,0.028,0.045),gold)
				mb.sphere(_xf(-0.017,0.145),Vector3(0.067,0.067,0.04),gold)
				mb.cyl(_xf(-0.017,0.145,0.033).rotated_local(Vector3.RIGHT, PI/2),0.026,0.026,0.009,dark)
				for s: float in [-1.0,1.0]:
					mb.cyl(_xf(0.089,0.099,s*0.016),0.006,0.005,0.049,gold)
					mb.sphere(_xf(0.089,0.15,s*0.016),Vector3.ONE * 0.011,dark)
			else:
				mb.cyl(_xf(0,0.06),0.045,0.105,0.161,gold,Color.WHITE,28)
				mb.cyl(_xf(0,0.218),0.11,0.11,0.011,gold,Color.WHITE,28)
				for s: float in [-1.0,1.0]:
					mb.tube(PackedVector3Array([Vector3(0.06*s,0.117,0),Vector3(0.131*s,0.14,0),Vector3(0.148*s,0.196,0),Vector3(0.091*s,0.202,0)]), PackedFloat32Array([0.01,0.01,0.01,0.01]),gold)
		"meeting":
			if variant:
				mb.rbox(_xf(0,0.029),Vector3(0.185,0.073,0.136),0.014,paint, TEAL)
				mb.rbox(_xf(0,0.069),Vector3(0.196,0.013,0.145),0.006,paint, PAPER)
				mb.box_at(Vector3(0,0.032,0.068),Vector3(0.096,0.044,0.002),paint,GOLD)
			else:
				var cookie := _xf(0,0.051,-0.012).rotated_local(Vector3.RIGHT,PI/2)
				mb.cyl(cookie,0.074,0.074,0.025,paint,Color("cf8d43"),24)
				for k in 9:
					mb.sphere(_xf(cos(k*2.9)*0.053, 0.052+sin(k*2.9)*0.049,0.013),Vector3(0.009,0.011,0.007),paint,Color("573121"))
		"announcement", "release":
			mb.rbox(_xf(0,0.015),Vector3(0.039,0.128,0.043),0.009,dark)
			var vertical := _xf(0,0.094,-0.038).rotated_local(Vector3.RIGHT,PI/2)
			mb.cyl(vertical,0.038,0.048,0.08,paint,TEAL if act.kind == "release" else RED)
			mb.cyl(vertical.translated_local(Vector3(0,0.077,0)),0.042,0.113,0.135,paint,PAPER,24)
			mb.cyl(vertical.translated_local(Vector3(0,0.209,0)),0.117,0.117,0.014,dark,Color.WHITE,24)
			mb.cyl(vertical.translated_local(Vector3(0,0.223,0)),0.031,0.031,0.015,paint,RED)
		"bonus":
			for i in 5:
				var card := _xf(0,0.018,0.003*i).rotated_local(Vector3.BACK, (i-2)*0.36).translated_local(Vector3(0,0.066,0))
				mb.rbox(card,Vector3(0.068,0.135,0.0025),0.001,paint,TEAL if variant else RED)
				mb.box(card.translated_local(Vector3(0,0.043,0.002)),Vector3(0.063,0.036,0.001),paint,PAPER)
				mb.box(card.translated_local(Vector3(0,0.001,0.002)),Vector3(0.043,0.008,0.001),paint,GOLD)
		"game":
			mb.rbox(_xf(),Vector3(0.202,0.041,0.086),0.019,dark)
			for s: float in [-1.0,1.0]:
				mb.rbox(_xf(0.088*s,-0.01,-0.023),Vector3(0.054,0.05,0.106),0.02,paint,RED if s > 0 else TEAL)
				mb.cyl(_xf(0.044*s,0.017,0.007),0.016,0.018,0.013,dark)
			for i in 4:
				mb.cyl(_xf(-0.086+0.013*cos(i*PI/2),0.014,0.009+0.013*sin(i*PI/2)),0.005,0.005,0.006,paint,GOLD)
			for angle: float in [0.0, PI*0.5]:
				mb.box(_xf(0.086,0.02,0.008).rotated_local(Vector3.UP,angle),Vector3(0.032,0.006,0.011),paint,PAPER)
		"sport":
			mb.sphere(_xf(),Vector3.ONE*0.048,paint,PAPER,5,8)
			for i in 7:
				mb.box(_xf().rotated_local(Vector3(0.32,0.45,0.78).normalized(),i * 1.93),Vector3(0.077,0.052,0.067),paint,PAPER)
			var bin := MeshBatch.new()
			bin.cyl(_xf(),0.155,0.155,0.018,dark)
			for i in 20:
				var theta := i * TAU / 20.0
				var xf := _xf().rotated_local(Vector3.UP,theta).translated_local(Vector3(0,0.189,0.186))
				bin.box(xf.rotated_local(Vector3.RIGHT,0.17),Vector3(0.009,0.381,0.009),dark)
			for i in 4:
				bin.cyl(_xf(0,0.107 + i*0.089), 0.178+i*0.015,0.179+i*0.015,0.013,paint,RED if i == 3 else INK,30,false)
			basket = _add(w, bin.commit(), "Cesto", false)
			basket.global_position = act.target
		_:
			return
	held = _add(w, mb.commit(), act.kind)


## Duas vinhetas originais curtas, geradas uma vez para o alto-falante.
static func _jingle(option: int) -> AudioStreamWAV:
	if _jingles.has(option):
		return _jingles[option]
	var audio := AudioStreamWAV.new()
	audio.mix_rate = 16000
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	var notes := [64,67,71,74,71,69,67,64,66,69,72,71,67,64,60] if option == 0 else [57,64,64,67,69,67,64,57,60,59,60,64,67,69,69]
	var pcm := PackedByteArray()
	var count := 4230 if option == 0 else 3072
	pcm.resize(2 * count * notes.size())
	for n in notes.size():
		var pitch := 440.0 * pow(2.0, (notes[n] - 69) / 12.0)
		for i in count:
			var t := i / float(audio.mix_rate)
			var envelope := minf(1.0, t*170) * exp(-11.0*t) * minf(1.0,(count-i)*0.015)
			var phase := TAU*t*pitch
			pcm.encode_s16(2*(count*n+i),int(14300*envelope*(sin(phase)+0.22*sin(phase*2)+0.26*sin(phase*0.5))))
	audio.data = pcm
	_jingles[option] = audio
	return audio


func _sprinkles(w: Worker) -> void:
	var bits := MultiMesh.new()
	bits.transform_format = MultiMesh.TRANSFORM_3D
	bits.use_colors = true
	bits.instance_count = 42
	var piece := BoxMesh.new()
	piece.size = Vector3(0.013,0.032,0.001)
	piece.material = Mats.vertex_colored(0.65)
	bits.mesh = piece
	for i in bits.instance_count:
		bits.set_instance_color(i, [GOLD,RED,PAPER,TEAL][i%4])
	confetti = MultiMeshInstance3D.new()
	confetti.multimesh = bits
	confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(confetti)


func sync(w: Worker) -> void:
	var act := w.anim.improv
	if act.kind.is_empty() or act.role != "boss" or act.weight < 0.005:
		clear()
		return
	var key := act.kind + str(act.choice)
	if _key != key:
		clear()
		_key = key
		_build(w, act)
	if held == null:
		return
	var sk := w.anim.sk
	var scale := smoothstep(0.0,0.72,act.weight)
	var right := sk.global_transform * sk.get_bone_global_pose(B.MAO_D)
	var palm := right * Vector3(0.022, -0.047*w.anim.H, 0.003)
	var orient := w.global_basis
	if act.kind in ["game", "birthday"]:
		var left := sk.global_transform * sk.get_bone_global_pose(B.MAO_E)
		var other := left * Vector3(-0.022, -0.047*w.anim.H, 0.003)
		orient *= Basis(Vector3.BACK,asin(clampf((other.y - palm.y) / 0.25,-0.48,0.48)))
		palm = palm.lerp(other,0.5)
	if act.kind == "printer":
		# A folha emerge do compartimento e a mão gira o papel para a plateia.
		var start := w.to_global(Vector3(0.04,0.856,0.365-0.19*smoothstep(0.1,1.15,act.time)))
		var turn := smoothstep(1.12,2.10,act.time)
		palm = start.lerp(palm, turn)
		orient *= Basis(Vector3.UP, 0.65 * turn) * Basis(Vector3.RIGHT, -PI*0.5*(1.0-turn))
	elif act.kind == "radio":
		var left := sk.global_transform * sk.get_bone_global_pose(B.MAO_E)
		var handle := left * Vector3(-0.022, -0.047*w.anim.H, 0.003)
		extra.global_transform = Transform3D((orient * Basis(Vector3.BACK,sin(act.time*6.3)*0.13)).scaled(Vector3.ONE*scale),handle)
		orient *= Basis(Vector3.RIGHT,-0.45 + 1.12*act._gesture*act.choice)
	elif act.kind == "birthday":
		extra.visible = act.flame > 0.01
		var fire := Vector3(scale,scale*maxf(0.001,act.flame)*(1.0+0.11*sin(act.time*28)),scale)
		extra.global_transform = Transform3D(orient.scaled_local(fire),palm+orient.y*0.2*scale)
	if act.kind == "bonus":
		orient *= Basis(Vector3.BACK, 0.21 * sin(act.time*8.6))
	if act.kind == "party":
		var head := sk.global_transform * sk.get_bone_global_pose(B.CABECA)
		var crown := w.anim.H - sk.get_bone_global_rest(B.CABECA).origin.y - 0.019
		extra.global_transform = head * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * scale), Vector3(0,crown,0))
		orient *= Basis(Vector3.BACK, 0.34)
		_party(act, palm)
	held.global_transform = Transform3D(orient.scaled(Vector3.ONE * scale), palm)
	if act.kind == "sport":
		_throw(w, act, palm)


func _party(act: Motion, palm: Vector3) -> void:
	var burst := floori(act.time / act.period)
	var t := fposmod(act.time, act.period) - 0.61
	confetti.visible = t >= 0.0 and t < 1.77
	if not confetti.visible:
		return
	if burst != _burst:
		_spray = palm + Vector3.UP * 0.12
		_burst = burst
	confetti.global_position = _spray
	for i in confetti.multimesh.instance_count:
		var angle := 2.4 * i
		var reach := (1.0 - exp(-2.85*t)) * (0.34 + 0.097 * (i%8))
		var height := (1.0 - exp(-4.65*t)) * (0.69 + (i%7)*0.051) - 1.14 * t * t
		var shrink := 1.0 - smoothstep(1.19,1.53,t)
		var xf := Transform3D(Basis(Vector3(0.58,0.45,0.81).normalized(), angle + t*9.0).scaled(Vector3.ONE * maxf(0.001,shrink)), Vector3(cos(angle)*reach, maxf(-_spray.y+0.02,height),sin(angle)*reach))
		confetti.multimesh.set_instance_transform(i, xf)


func _throw(w: Worker, act: Motion, palm: Vector3) -> void:
	var t := act.relative
	if _shot != act.attempt:
		_shot = act.attempt
		_from = palm
	held.layers = 1 if t >= 0.0 else 1 << (CameraRig.PLAYER_LAYER - 1)
	if t < 0.0:
		held.show()
		_from = palm
		return
	var right := w.global_basis.x
	_finish = act.target + Vector3.UP * 0.393 + right * (0.038 if act.hit else 0.227)
	var u := clampf(t/act.flight, 0.0, 1.0)
	var p := _from.lerp(_finish,u) + Vector3.UP * 4.905 * t * (act.flight - t)
	if t > act.flight:
		var bounce := t - act.flight
		var speed := 1.72 if not act.hit else 0.15
		var y := maxf(0.056, 0.393 + speed * bounce - 4.905 * bounce * bounce)
		p = act.target + Vector3.UP * y + right * (0.038 if act.hit else 0.227 + 0.37 * (1.0 - exp(-3.6*bounce)))
	held.global_transform = Transform3D(Basis(w.global_basis.x, -13.5 * t), p)
	held.visible = t < act.flight + 1.22
