extends Node3D
## A câmera fica dentro da sala. A cena usa cópias com esqueleto independente
## e malhas compartilhadas, sem interromper rotas nem reservar cadeiras da simulação.
const UI := preload("res://scripts/ui/office_theme.gd")
const POSITIONS := {"a": Vector3(-0.45, 0, -1), "b": Vector3(0.45, 0, -1), "boss": Vector3(-0.45, 0, 1)}
const MOODS := {"idea":"entusiasmado","hesitate":"preocupado","aliviado":"feliz","discorda":"irritado",
	"atento":"concentrado","explica":"confiante","stop":"irritado","surpreso":"ansioso","weigh":"concentrado"}

var camera := Camera3D.new()
var cast := {}
var time := 0.0
var duration := 0.0
var current: Array
var _folder := MeshInstance3D.new()
var _chairs := {}
var _hidden: Array[Worker] = []
var _from := Vector3.ZERO
var _target := Vector3.ZERO
var _distance := 0.08
var _cutaway: bool
var _rig: CameraRig
var _look: Dictionary = {}


func setup(office: OfficeBuilder, rig: CameraRig, workers: Dictionary, boss: Worker, actors: Dictionary, stamp: String, map_label := "") -> void:
	_rig = rig
	var table: Dictionary
	for item in office.objects.targets:
		if item.recipe == "mesa_reuniao":
			table = item
			break
	transform = table.xf
	# O televisor da advocacia fica na outra parede da sala. A mesa e
	# os assentos são simétricos, então viramos todos os planos da cena.
	for target in office.objects.targets:
		if target.recipe != "tv_parede":
			continue
		var screen_xf: Transform3D = target.xf
		var offset := transform.affine_inverse() * screen_xf.origin
		if absf(offset.x) < 1.0 and absf(offset.z) < 5.0:
			if offset.z > 0:
				rotate_y(PI)
			_presentation(transform.affine_inverse() * screen_xf, boss.sim.company.id, stamp)
			break
	for part in office.objects.parts:
		if part.index == table.index and part.motion == "chair":
			var chair: MeshInstance3D = part.node
			_chairs[chair] = chair.transform
			chair.transform = part.rest
	_cutaway = CameraRig.cutaway_enabled
	CameraRig.cutaway_enabled = false
	RenderingServer.global_shader_parameter_set("cv_cut_height", office.layout.height + 1.0)
	rig.set_process(false)
	camera.near = 0.04
	camera.far = 650.0
	add_child(camera)
	camera.make_current()
	for w: Worker in workers.values() + [boss]:
		if w.visible:
			w.hide()
			_hidden.append(w)
	for role: String in actors:
		var person: Dictionary = actors[role]
		var w: Worker = boss if role == "boss" else workers.get(person.id)
		var body: Node3D
		if w != null and w.ready_body() and (role == "boss" or w.emp.apelido == person.name):
			body = w.body.duplicate(0)
		else:
			# Uma reprise pode incluir alguém que saiu da empresa.
			body = HumanBuilder.instantiate(person.look)
		body.name = role
		add_child(body)
		body.position = POSITIONS[role]
		body.rotation.y = PI if role == "boss" else (0.14 if role == "a" else -0.14)
		var anim := HumanAnimator.new()
		anim.setup(body.get_node("esqueleto"), body.get_meta("j"), absi(str(person.id).hash()))
		anim.emo = NpcExpression.neutral()
		anim.seat_h = 0.48
		anim.snap_pose("sentado_reuniao")
		anim.update(0.0)
		var eyes := Vector3(body.position.x, anim.H * 0.915 + anim._cur_root.y, body.position.z)
		cast[role] = {"body": body, "anim": anim, "eyes": eyes, "expression": NpcExpression.new()}
		_look[role] = 0.0
	_dossier(stamp)
	if map_label != "":
		_route_map(boss.sim.company.id, map_label)


func restore() -> void:
	for chair: MeshInstance3D in _chairs:
		chair.transform = _chairs[chair]
	for w in _hidden:
		if is_instance_valid(w):
			w.show()
	camera.clear_current()
	_rig.cam.make_current()
	_rig.set_process(true)
	CameraRig.cutaway_enabled = _cutaway
	_rig._sync_cutaway()
	hide()


## A apresentação cobre a tela somente durante a reunião e desaparece com
## o palco. O jogador volta à TV no estado em que a deixou.
func _presentation(at: Transform3D, company: String, stamp: String) -> void:
	var display := MeshInstance3D.new()
	display.name = "Apresentacao"
	display.transform = at.translated_local(Vector3(0.0, 1.51, 0.063))
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mb := MeshBatch.new()
	var amber := Mats.emissive(UI.GOLD, 0.52)
	var mint := Mats.emissive(UI.MINT, 0.35)
	var dim := Mats.emissive(UI.LINE, 0.28)
	mb.box_at(Vector3.ZERO, Vector3(1.56, 0.86, 0.002), Mats.painted(UI.WELL, 0.82))
	mb.box_at(Vector3(0.0, 0.104, 0.003), Vector3(1.35, 0.006, 0.002), dim)
	match company:
		"agencia":
			# Quatro batidas da máquina e uma cauda de voz.
			for i in 88:
				var t := i / 88.0
				var pulse := exp(-fposmod(t * 6.0, 1.0) * 5.0) if t < 0.66 else pow(sin(PI * (t - 0.66) / 0.34), 2.0)
				var h := 0.012 + (0.32 + 0.10 * sin(i * 2.37)) * pulse
				mb.box_at(Vector3((t - 0.5) * 1.35, -0.15, 0.004), Vector3(0.009, h, 0.002), mint if t < 0.66 else amber)
		"advocacia":
			for i in 21:
				var x := float(i - 10) * 0.064
				mb.box_at(Vector3(x, -0.137, 0.004), Vector3(0.059, 0.324, 0.002), amber if i == 7 else mint)
				if i % 7 in [0, 1, 3, 4, 5]:
					mb.box_at(Vector3(x + 0.032, -0.075, 0.007), Vector3(0.037, 0.20, 0.002), dim)
		"atendimento":
			for i in 19:
				var x := float(i - 9) * 0.072
				var rise := clampf((i - 7.0) / 4.0, 0.0, 1.0)
				var p := Vector3(x, -0.23 + 0.18 * rise, 0.005)
				if i > 0:
					var step := Vector3(0.072, 0.045 if i > 7 and i <= 11 else 0.0, 0.0)
					mb.box(Transform3D(Basis(Vector3.BACK, atan2(step.y, step.x)), p - step * 0.5), Vector3(step.length(), 0.014, 0.002), mint)
				var d := 0.06 if i == 2 else 0.032
				mb.box_at(p + Vector3.BACK * 0.003, Vector3(d, d, 0.002), amber if i == 2 else mint)
	display.mesh = mb.commit()
	add_child(display)
	var caption := Label3D.new()
	caption.text = stamp
	caption.font = UI.NUMBERS
	caption.font_size = 64
	caption.pixel_size = 0.00135
	caption.outline_size = 0
	caption.modulate = UI.PAPER
	caption.position = Vector3(0.0, 0.254, 0.011)
	display.add_child(caption)


func _dossier(stamp: String) -> void:
	var mb := MeshBatch.new()
	var ivory := Mats.painted(UI.PAPER, 0.85)
	var ink := Mats.painted(UI.INK, 0.65)
	var red := Mats.painted(UI.VERMILION, 0.74)
	mb.box_at(Vector3.ZERO, Vector3(0.34, 0.009, 0.236), red)
	mb.box_at(Vector3(-0.098, 0, -0.122), Vector3(0.139, 0.006, 0.018), red)
	mb.box_at(Vector3(0, 0.008, 0), Vector3(0.316, 0.006, 0.218), ivory)
	mb.box_at(Vector3(-0.122, 0.0115, 0.004), Vector3(0.023, 0.001, 0.17), ink)
	mb.box_at(Vector3(0.015, 0.0115, -0.026), Vector3(0.222, 0.001, 0.003), red)
	for i in 7:
		var length := 0.21 if i % 3 != 2 else 0.156
		mb.box_at(Vector3(length * 0.5 - 0.096, 0.0114, -0.005 + i * 0.012), Vector3(length, 0.0008, 0.0018), ink)
	mb.tube(PackedVector3Array([Vector3(0.12, 0.014, -0.116), Vector3(0.12, 0.014, -0.063),
		Vector3(0.131, 0.014, -0.063), Vector3(0.131, 0.014, -0.1)]), PackedFloat32Array([0.0016,0.0016,0.0016,0.0016]), Mats.surface("inox"))
	_folder.mesh = mb.commit()
	add_child(_folder)
	_folder.position = Vector3(0.22, 0.783, -0.32)
	_folder.rotation.y = -0.08
	var title := Label3D.new()
	title.font = UI.TITLE
	title.font_size = 44
	title.outline_size = 0
	title.text = stamp
	title.modulate = UI.INK
	title.pixel_size = 0.00049
	title.position = Vector3(0.005, 0.013, -0.059)
	title.rotation.x = -PI * 0.5
	_folder.add_child(title)


func _map_caption(card: MeshInstance3D, text: String, color: Color, x: float, z: float, width: float) -> void:
	var label := Label3D.new()
	label.font = UI.TITLE
	label.font_size = 72
	label.outline_size = 0
	label.text = text.to_upper()
	label.modulate = color
	label.position = Vector3(x, 0.0055, z)
	label.rotation.x = -PI * 0.5
	label.pixel_size = minf(width / UI.TITLE.get_string_size(label.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 72).x, 0.00022)
	card.add_child(label)


func _route_map(company: String, destination: String) -> void:
	# A ordem das fachadas muda por empresa. A ficha reproduz a disposição
	# da própria praça, com a rua no meio e a baia fechada no outro lado.
	var street: Dictionary = DB._read("bairro.json", {})
	var stores: Array = street.empresas[company].vitrines
	var route := MeshInstance3D.new()
	route.name = "MapaDoDesvio"
	_folder.add_child(route)
	route.position = Vector3(0, 0.016, 0)
	var mb := MeshBatch.new()
	var ink := Mats.painted(UI.INK, 0.78)
	var gold := Mats.painted(UI.GOLD, 0.65)
	var red := Mats.painted(UI.VERMILION, 0.55)
	var paper := Mats.painted(UI.PAPER, 0.82)
	var gray := Mats.painted(Color("a8bdad"), 0.77)
	mb.box_at(Vector3.ZERO, Vector3(0.318, 0.002, 0.215), paper)
	mb.box_at(Vector3(0, 0.0017, -0.005), Vector3(0.31, 0.001, 0.026), ink)
	mb.box_at(Vector3(0, 0.0017, 0.053), Vector3(0.296, 0.001, 0.062), gray)
	mb.box_at(Vector3(0, 0.0026, -0.052), Vector3(0.052, 0.003, 0.041), ink)
	var focus := 0.0
	for i in stores.size():
		var x := (float([4.4, 12.6, 29.4, 37.6][i]) - 21.0) * 0.007
		var selected: bool = street.lojas[stores[i]].nome == destination
		mb.box_at(Vector3(x, 0.0026, -0.052), Vector3(0.049, 0.003, 0.041), gold if selected else gray)
		if selected:
			focus = x
	for x: float in [-0.105, 0.0, 0.105]:
		for j in 5:
			mb.box_at(Vector3(x, 0.003, -0.016 + j * 0.0055), Vector3(0.014, 0.0005, 0.0024), paper)
	# Itinerário de pedestres destacado e um alfinete de cada lado da via.
	var crossing := signf(focus) * 0.105
	for edge: Vector3 in [Vector3(0.084, 0, 0.047), Vector3(focus, 0, -0.042)]:
		mb.box_at(Vector3((crossing + edge.x) / 2, 0.005, edge.z), Vector3(absf(edge.x - crossing), 0.001, 0.004), red)
		mb.cyl(Transform3D(Basis.IDENTITY, edge + Vector3.UP * 0.012), 0.0012, 0.0012, 0.017, ink)
		mb.sphere(Transform3D(Basis.IDENTITY, edge + Vector3.UP * 0.021), Vector3.ONE * 0.006, red)
	mb.box_at(Vector3(crossing, 0.005, 0.002), Vector3(0.004, 0.001, 0.092), red)
	_map_caption(route, destination, UI.INK, clampf(focus, -0.078, 0.078), -0.089, 0.145)
	_map_caption(route, street.rua, UI.PAPER, -0.052, -0.005, 0.085)
	_map_caption(route, street.aviso, UI.INK, 0, 0.068, 0.16)
	route.mesh = mb.commit()


func frame(line: Array, length: float) -> void:
	current = line
	time = 0.0
	duration = length
	_distance = 0.1
	camera.fov = 36.0
	var eyes: Vector3 = cast[line[0]].eyes
	match line[2]:
		"map":
			_from = Vector3(0.215, 1.37, -0.122)
			_target = Vector3(0.22, 0.80, -0.292)
			_distance = 0.04
			camera.fov = 32.0
		"reaction":
			var other := "b" if line[0] == "a" else "a"
			var side := 1.0 if other == "a" else -1.0
			_from = Vector3(-0.23 * side, 1.30, 0.04)
			_target = cast[other].eyes + Vector3(0.06 * side, -0.06, 0)
			_distance = 0.04
			camera.fov = 30.0
		"insert":
			_from = Vector3(0.27, 1.34, 0.18)
			_target = Vector3(0.21, 0.78, -0.31)
			_distance = 0.025
		"pair":
			_from = Vector3(0.19, 1.34, 0.79)
			_target = Vector3(0, (cast.a.eyes.y + cast.b.eyes.y) * 0.5 - 0.11, -0.93)
			camera.fov = 38.0
		"boss":
			_from = Vector3(0.36, 1.32, -0.12)
			_target = eyes + Vector3(0.065, -0.09, 0)
		_:
			var side := 1.0 if line[0] == "a" else -1.0
			_from = Vector3(-0.08 * side, 1.34, 0.29)
			_target = eyes + Vector3(0.09 * side, -0.09, 0)
	camera.set_perspective(camera.fov, 0.04, 650.0)
	animate(0.0)


func animate(dt: float) -> void:
	time += dt
	var fraction := clampf(time / duration, 0.0, 1.0)
	var push := smoothstep(0.0, 1.0, fraction)
	camera.position = _from.move_toward(_target, push * _distance)
	camera.look_at(to_global(_target))
	var speaker: String = current[0]
	var toward := "boss" if speaker != "boss" else "a"
	if current[2] == "reaction":
		toward = "b" if speaker == "a" else "a"
	for role: String in cast:
		var actor: Dictionary = cast[role]
		var a: HumanAnimator = actor.anim
		var leads := role == speaker
		var speaking := leads and time > 0.12 and time < duration - 0.40
		var beat := time if leads else maxf(0, time - 0.45)
		var intensity := smoothstep(0, 0.28, beat) * (1.0 - 0.8 * smoothstep(1.2, 2.65, beat))
		var cue: String = current[1] if leads else "atento"
		if not leads and current[2] == "reaction" and role == toward:
			cue = "weigh"
		var face: NpcExpression = actor.expression
		face.forced = MOODS[cue]
		face.forced_intensity = intensity * (0.86 if leads else 0.3)
		face.update(null, 0, dt)
		a.emo = face.params
		a.social_cue = cue
		a.social_cue_time = beat
		a.social_cue_weight = intensity
		a.talking = speaking
		a.social_speak = 1.0 if speaking else 0.0
		a.social_listen = 0.0 if leads else 0.7
		var listener: Vector3 = cast[toward if leads else speaker].eyes
		var dir: Vector3 = (actor.body as Node3D).transform.affine_inverse() * listener
		var goal := clampf(atan2(dir.x, dir.z), -0.66, 0.66)
		_look[role] = lerpf(_look[role], goal, 1.0 - exp(-6.0 * dt))
		a.social_yaw = _look[role]
		a.look_pitch = lerpf(a.look_pitch, 0.36 if current[2] in ["insert", "map"] else -0.025, 1.0 - exp(-5.5 * dt))
		a.update(dt)
