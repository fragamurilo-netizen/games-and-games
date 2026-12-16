extends Node
## Fotos dos cavalos: raças e pelagens lado a lado, cada um num andamento ou estado, um selado
## com o cavaleiro montado, e de perto. Para conferir o visual.
## xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=preview_horses --out=/tmp/cavalos

var _out := "/tmp/cavalos"

const HORSES := [
	{"raca": "mangalarga_marchador", "pelagem": "castanho", "marca": "estrela", "calcado": 1, "sela": true},
	{"raca": "crioulo", "pelagem": "gateado", "marca": "nenhuma", "calcado": 0},
	{"raca": "quarto_de_milha", "pelagem": "alazao", "marca": "frente_aberta", "calcado": 3},
	{"raca": "campolina", "pelagem": "tordilho", "marca": "nenhuma", "calcado": 0},
	{"raca": "srd", "pelagem": "pampa_castanho", "marca": "filete", "calcado": 2},
	{"raca": "pantaneiro", "pelagem": "baio", "marca": "estrela", "calcado": 0},
	{"raca": "mangalarga_marchador", "pelagem": "preto", "marca": "nenhuma", "calcado": 0, "sela": true},
]
const STATES := [["parado", ""], ["andar", "passo"], ["andar", "trote"], ["andar", "galope"], ["pastar", ""], ["andar", "corrida"], ["empinar", ""]]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 15.5
	world.add_child(sky)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	ground.mesh = pm
	ground.material_override = Mats.surface("grama") if DB.surfaces.has("grama") else Mats.vertex_colored()
	world.add_child(ground)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var anims: Array = []
	var t0 := Time.get_ticks_msec()
	for i in HORSES.size():
		var lk := HorseBuilder.roll(rng, HORSES[i]["raca"], HORSES[i])
		var n := HorseBuilder.instantiate(lk)
		n.position = Vector3(i * 2.6 - 7.8, 0, 0)
		n.rotation.y = PI * 0.5
		world.add_child(n)
		var an := HorseAnimator.new()
		an.setup(n.get_node("esqueleto"), float(n.get_meta("s")), i * 31)
		anims.append(an)
	print("%d cavalos em %d ms" % [HORSES.size(), Time.get_ticks_msec() - t0])
	# cavaleiro no primeiro
	var rider := HumanBuilder.instantiate({"sexo": "m", "idade": 40, "altura": 1.76, "pele": "#b07a55", "cabelo": "curto", "blusa": "camisa", "cor_blusa": "#8a6d4a", "calca": "calca_jeans", "cor_calca": "#2c3e50", "cor_calcado": "#4a2c1d", "chapeu": "chapeu_palha"})
	world.add_child(rider)
	var ra := HumanAnimator.new()
	ra.setup(rider.get_node("esqueleto"), rider.get_meta("j"), 5)
	ra.set_pose("montado", 0.01)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.focus = Vector3(0, 1.0, 0)
	rig.zoom = 12.0
	rig.yaw_deg = 0.0
	rig._apply(true)
	if rig.outline and RenderingServer.get_current_rendering_method() != "forward_plus":
		rig.outline.visible = false   # contorno só existe no Forward+ (máquina sem Vulkan)
	await _settle(anims, ra, rider, 20)
	await _shot("%s/fila_parados.png" % _out)
	for i in anims.size():
		var an: HorseAnimator = anims[i]
		var st: Array = STATES[i]
		an.set_state(st[0])
		if st[1] != "":
			an.gait = st[1]
			an.speed = float((DB.horses["racas"]["mangalarga_marchador"]["andamentos"] as Dictionary).get(st[1], 2.0))
	await _settle(anims, ra, rider, 17)
	await _shot("%s/andamentos.png" % _out)
	rig.yaw_deg = 40.0
	rig._apply(true)
	await _settle(anims, ra, rider, 6)
	await _shot("%s/andamentos_34.png" % _out)
	# de perto: cabeça e sela
	rig.zoom = 3.2
	rig.focus = Vector3(-7.8, 1.6, 0.0)
	rig.yaw_deg = 60.0
	rig._apply(true)
	await _settle(anims, ra, rider, 4)
	await _shot("%s/perto_montado.png" % _out)
	rig.focus = Vector3(-5.2, 1.6, 0.8)
	rig.yaw_deg = -50.0
	rig._apply(true)
	await _settle(anims, ra, rider, 4)
	await _shot("%s/perto_cabeca.png" % _out)
	# distância de jogo
	rig.zoom = 24.0
	rig.focus = Vector3(0, 1.0, 0)
	rig.yaw_deg = 45.0
	rig._apply(true)
	await _settle(anims, ra, rider, 4)
	await _shot("%s/longe.png" % _out)
	get_tree().quit()


func _settle(anims: Array, ra: HumanAnimator, rider: Node3D, frames: int) -> void:
	var h0: Node3D = (anims[0] as HorseAnimator).sk.get_parent()
	for k in frames:
		for an: HorseAnimator in anims:
			an.update(1.0 / 30.0)
		ra.update(1.0 / 30.0)
		rider.global_transform = Horse.rider_xform(Horse.saddle_xform(h0, anims[0]), rider)
		await get_tree().process_frame


func _shot(path: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("foto: ", path)
