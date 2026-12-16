extends Node
## Fotos do sistema de armas na partida de verdade: modelos das armas, mirar com pistola e fuzil,
## tiro com sangue que espirra e fica, espingarda que arranca o braço, facão, granada.
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=combat_shots --out=/tmp/armas

const Bn = preload("res://scripts/actors/body/bones.gd")

var _out := ""
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(2)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _run() -> void:
	await _lineup()
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	var pl: Player = g.player
	await _frames(40)
	var people: Array = []
	for i in 80:
		people.clear()
		for nb: NpcBody in g.npcs.bodies.values():
			if nb.person.is_adult() and nb.person.alive() and nb.person.bid < 0:
				people.append(nb)
		if people.size() >= 4:
			break
		await _frames(5)
	if people.size() < 2:
		print("pouca gente na rua")
		get_tree().quit(1)
		return
	# a cena acontece onde o jogador nasceu (o chão dali já está carregado)
	var base: Vector3 = pl.global_position + Vector3(1.0, 0.0, 4.5)
	pl.rotation.y = 0.0
	Clock.paused = true
	for i in people.size():
		var nb: NpcBody = people[i]
		nb.person.pos = base + Vector3(-2.4 + i * 1.6, 0, 0)
		nb.person.state = Person.ACT
		nb.person.goal = {"act": "parado", "bid": -1, "floor": 0}
		nb.person.pose = "em_pe"
		nb.person.path = PackedVector3Array()
		nb.person.yaw = PI
		nb.person.act_until = Clock.minutes + 600.0
		nb.global_position = nb.person.pos
	# a câmera olha para o meio entre o atirador e as vítimas
	var mid := Node3D.new()
	g.add_child(mid)
	mid.global_position = pl.global_position.lerp(base, 0.6)
	g.camera.zoom = 6.5
	g.camera.set_target(mid)
	await _frames(30)
	# 1. pistola na mira
	pl._set_weapon("pst_tapajos_t9")
	var t0: NpcBody = people[0]
	pl.aim = true
	pl.aim_lock = true
	pl.aim_point = t0.global_position
	await _frames(25)
	await _shot("01_pistola_mirando")
	var w: Weapon = pl.arsenal["pst_tapajos_t9"]
	for k in 3:
		w.cool = 0.0
		pl._shoot(w)
		await _frames(2)
		if k == 0:
			await _shot("02_tiro_sangue_no_ar")
		await _frames(8)
	await _frames(45)
	await _shot("03_depois_do_tiro")
	# 2. fuzil
	pl._set_weapon("fz_guapore_a556")
	pl.aim_point = (people[1] as NpcBody).global_position
	await _frames(25)
	await _shot("04_fuzil_mirando")
	# 3. espingarda de balote no braço até separar
	var t1: NpcBody = people[1]
	var gun := Weapon.make("esp_td_balote")
	var sep := false
	for k in 4:
		var sk: Skeleton3D = t1.body.get_node("esqueleto")
		var arm := (sk.global_transform * sk.get_bone_global_pose(Bn.ANTEBRACO_E)).origin
		var from := pl.held.muzzle() if pl.held else pl.global_position + Vector3(0, 1.4, 0)
		var r := Ballistics.fire(gun, pl, pl, from, (arm - from).normalized(), 0.0, RandomNumberGenerator.new(), [pl.get_rid()])
		g.fx.shot(from, r["fim"])
		pl.anim.play_action("disparo")
		for h: Dictionary in r["acertos"]:
			if h.has("separou"):
				sep = true
		await _frames(3)
		if sep:
			await _shot("05_braco_arrancado_no_ar")
			break
		await _frames(20)
	await _frames(50)
	await _shot("06_braco_no_chao")
	# 4. facão
	if people.size() > 2:
		var t2: NpcBody = people[2]
		pl._set_weapon("facao")
		pl.aim = false
		pl.global_position = t2.global_position + Vector3(0, 0.05, -1.0)
		pl.rotation.y = 0.0
		mid.global_position = t2.global_position
		g.camera.zoom = 4.0
		await _frames(10)
		var fac: Weapon = pl.arsenal["facao"]
		for k in 6:
			pl.anim.play_action("corte")
			await _frames(9)
			Ballistics.melee(fac, pl, pl, RandomNumberGenerator.new(), [t2])
			if k == 1:
				await _shot("07_facao_golpe")
			await _frames(16)
		await _frames(60)
		await _shot("08_facao_depois")
	# 5. granada
	if people.size() > 3:
		var t3: NpcBody = people[3]
		pl.global_position = t3.global_position + Vector3(0, 0.05, -7.0)
		mid.global_position = pl.global_position.lerp(t3.global_position, 0.6)
		g.camera.set_target(mid)
		g.camera.zoom = 9.0
		await _frames(20)
		Ballistics.explode(pl.get_world_3d(), t3.global_position + Vector3(0.8, 0.1, -0.5), DB.weapons["granada"], pl, pl)
		await _frames(4)
		await _shot("09_granada")
		await _frames(50)
		await _shot("10_granada_depois")
	# close no chão (sangue que ficou)
	g.camera.zoom = 3.2
	g.camera.set_target(t1)
	await _frames(40)
	await _shot("11_close_sangue_e_toco")
	get_tree().quit(0)


## Mesa com os modelos de 30 armas, de lado, com luz de estúdio.
func _lineup() -> void:
	var root := Node3D.new()
	add_child(root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.82, 0.81, 0.78)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.7, 0.72)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	root.add_child(sun)
	var ids := ["pst_tapajos_t9", "pst_serrana_s45", "pst_es_competicao", "pst_tapajos_t9r", "rev_cruzeiro_38", "rev_guapore_357", "rev_pa_44",
		"art_garrucha", "smg_tapajos_m9", "smg_im_57", "smg_ca_artesanal", "fz_guapore_a556", "fz_im_762c", "fz_tapajos_b762", "fz_pa_ferrolho",
		"fz_pa_precisao", "fz_im_50", "fz_sr_alavanca", "esp_cruzeiro_bomba", "esp_serrana_dois_canos", "esp_serrana_serrada", "esp_es_semi",
		"lg_td_40", "mt_im_762", "faca_tatica", "peixeira", "facao", "machado", "taco_madeira", "pe_de_cabra", "marreta", "motosserra",
		"granada", "coquetel", "dinamite", "arma_choque"]
	var cols := 6
	for i in ids.size():
		var def: Dictionary = DB.weapons[ids[i]]
		var mi := MeshInstance3D.new()
		mi.mesh = WeaponMesh.build(def)
		var x := float(i % cols) * 1.5
		var y := -float(i / cols) * 0.75
		root.add_child(mi)
		if def.get("classe", "") in ["fogo", "choque"]:
			mi.rotation_degrees = Vector3(0, 90, 0)
			var s := 1.0 if float(def.get("comprimento", 0.3)) > 0.5 else 2.2
			mi.scale = Vector3.ONE * s
			mi.position = Vector3(x - (float(def.get("comprimento", 0.3)) * s * 0.35), y, 0)
		else:
			mi.basis = Basis(Vector3.BACK, -PI * 0.5) * Basis(Vector3.UP, PI * 0.5)
			var s2 := 1.4 if def.get("empunhadura", "") in ["faca", "arremesso"] else 0.9
			mi.basis = mi.basis.scaled(Vector3.ONE * s2)
			mi.position = Vector3(x - 0.4, y, 0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.9
	cam.position = Vector3(cols * 1.5 * 0.5 - 0.7, -1.85, 5)
	root.add_child(cam)
	cam.current = true
	await _frames(6)
	await _shot("00_armas")
	root.queue_free()
	await _frames(2)
