extends Node3D
## Ensaio de golpes da partida em duas malhas de treino.
## godot --path . -- --tool=preview_lutas --out=/tmp/lutas

const Fighter = preload("res://scripts/combat/fighter.gd")
const STUDIES := [
	["boxe", "direto", 1.07, 0.44, -13.0],
	["capoeira", "armada", 0.97, 0.41, 14.0],
	["jiu_jitsu", "queda", 0.91, 0.46, -17.0],
	["muay_thai", "chute_baixo", 1.13, 0.43, -12.0]
]

var output := ""
var errors := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out=") and DisplayServer.get_name() != "headless":
			output = a.substr(6)
			DirAccess.make_dir_recursive_absolute(output)
	_run.call_deferred()


func _gym() -> void:
	var m := MeshBatch.new()
	var neutral := Mats.painted(Color("#274860"), 0.8)
	var edge := Mats.painted(Color("#9c4845"), 0.8)
	var mat := Mats.painted(Color("#38687f"), 0.89)
	var white := Mats.painted(Color("#e0decf"), 0.89)
	m.box(Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.08), Vector3(40, 0.08, 40), Mats.surface("piso_borracha"))
	for x in range(-4, 5):
		for z in range(-4, 5):
			var row := maxi(absi(x), absi(z))
			m.rbox(Transform3D(Basis.IDENTITY, Vector3(x, -0.02, z)), Vector3(0.997, 0.04, 0.997),
				0.006, mat if row < 2 else (edge if row == 2 else neutral))
	for i in 128:
		var a := TAU * i / 128.0
		var center := Vector3(sin(a) * 1.32, 0.002, cos(a) * 1.32)
		m.box(Transform3D(Basis(Vector3.UP, a), center), Vector3(0.066, 0.002, 0.035), white)
	var obj := MeshInstance3D.new()
	obj.mesh = m.commit()
	add_child(obj)


func _actor(i: int) -> HumanAnimator:
	var skin := ["#78442d", "#b07750"]
	var looks := {"idade": 29 + i * 6, "sexo": "m", "altura": 1.78, "pele": skin[i],
		"musculo": 0.74, "peso": 0.42, "cabelo": "curto" if i == 0 else "militar",
		"cabelo_cor": "#241916", "blusa":"regata" if i == 0 else "malha_corrida",
		"cor_blusa": "#e9aa44" if i == 0 else "#12283b", "calca": "bermuda_corrida",
		"cor_calca":"#212632" if i == 0 else "#ca5944", "calcado":"descalco"}
	var actor := HumanBuilder.instantiate(looks)
	add_child(actor)
	actor.rotation.y = PI * (0.5 - i)
	var anim := HumanAnimator.new()
	anim.setup(actor.get_node("esqueleto"), actor.get_meta("j"), 7 + 51 * i)
	anim.smile = -0.4
	return anim


func _run() -> void:
	var sky := SkyRig.new()
	sky.fixed_hour = 13.3
	add_child(sky)
	_gym()
	var rig := CameraRig.new()
	add_child(rig)
	rig.focus = Vector3(0.0, 0.87, 0.0)
	rig.zoom = 2.55
	rig.pitch_deg = -19.0
	var a := _actor(0)
	var b := _actor(1)
	var fighter := Fighter.new()
	b.fight_style = "boxe"
	b.fight_guard = "alta"
	for shot: Array in STUDIES:
		rig.yaw_deg = shot[4]
		rig._apply(true)
		a.sk.get_parent().position.x = -float(shot[2]) * 0.5
		b.sk.get_parent().position.x = float(shot[2]) * 0.5
		fighter.style = shot[0]
		fighter.move = shot[1]
		fighter.active = 1.0
		fighter.length = fighter.catalog.golpes[fighter.move].tempo
		fighter.elapsed = float(shot[3]) * fighter.length
		fighter.pose(a)
		for j in 10:
			a.update(0.02)
			b.update(0.02)
		if output != "":
			for i in 3:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			if get_viewport().get_texture().get_image().save_png(output.path_join(shot[0] + ".png")) != OK:
				errors += 1
		print(fighter.style_name(), " · ", fighter.catalog.golpes[fighter.move].nome, " · ", fighter.tip(a))
	get_tree().quit(1 if errors else 0)
