extends Node
## Física da água (cap. 12.5 e 22.4). Sem tela, confere:
##   · ondas: crista anda para a praia, empina no raso e quebra na arrebentação, nada explode;
##   · maré sobe e desce o nível; retorno puxa para o fundo;
##   · empuxo: madeira e isopor boiam, metal afunda;
##   · nado: quem cai no fundo boia na superfície, cansa e a correnteza leva;
##   · lancha acompanha a onda; carro afoga o motor.
## godot --headless --path . -- --tool=water_test
## Com tela salva fotos da praia em várias condições do mar:
## xvfb-run -a -s "-screen 0 1600x900x24" godot --path . --rendering-driver vulkan \
##   --resolution 1600x900 -- --tool=water_test --out=/tmp/agua [--condicoes=normal,ressaca]

var _fails := 0
var _out := ""
var _conds: PackedStringArray = ["calmo", "normal", "agitado", "ressaca"]
var oc: Ocean
var res: CityBuilder.Result


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--condicoes="):
			_conds = a.substr(12).split(",")
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	printerr("FALHA: " + msg)


func _ok(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	if _out != "":
		var sky := SkyRig.new()
		sky.fixed_hour = 15.0
		world.add_child(sky)
	res = CityBuilder.build(DB.cities[DB.cfg("cidade_inicial", "porto_aurora")], world)
	oc = res.ocean
	_ok(oc != null and Ocean.current == oc, "oceano não foi montado")
	if oc == null:
		_finish()
		return
	if _out != "":
		await _photos(world)
		_finish()
		return
	_test_waves()
	_test_tide_and_rip()
	await _test_floaters(world)
	await _test_swimmer(world)
	_test_boat_and_car(world)
	_finish()


func _finish() -> void:
	if _fails > 0:
		printerr("água: %d falha(s)" % _fails)
		get_tree().quit(1)
	else:
		print("água: tudo certo")
		get_tree().quit(0)


func _shore_z(x: float) -> float:
	var z := oc.area.position.y
	while z < oc.area.end.y:
		if oc._sample(x, z).x > 0.0:
			return z
		z += 0.5
	return z


func _test_waves() -> void:
	oc.set_condition("normal")
	var x := 20.0
	var z0 := _shore_z(x)
	_ok(z0 > oc.area.position.y and z0 < oc.area.end.y, "não achou a linha da praia")
	# tempo de viagem cresce mar adentro
	var tprev := -1.0
	var mono := true
	for i in 20:
		var s := oc._sample(x, z0 + 6.0 + i * 12.0)
		if s.y < tprev - 0.05:
			mono = false
		tprev = s.y
	_ok(mono, "tempo de viagem da onda não cresce mar adentro")
	# varre 40 s: altura máxima por profundidade e quebra
	var max_deep := 0.0
	var max_mid := 0.0
	var broke_shallow := 0.0
	var broke_deep := 0.0
	var z_deep := z0 + 160.0
	var z_mid := z0
	while z_mid < z0 + 150.0 and oc._sample(x, z_mid).x < 3.6:
		z_mid += 1.0
	var z_surf := z0
	while z_surf < z0 + 150.0 and oc._sample(x, z_surf).x < 1.0:
		z_surf += 1.0
	var bad := false
	for k in 600:
		oc.t = k * 0.25
		var wd := oc.eval_wave(x, z_deep)
		var wm := oc.eval_wave(x, z_mid)
		var ws := oc.eval_wave(x, z_surf)
		max_deep = maxf(max_deep, float(wd["eta"]))
		max_mid = maxf(max_mid, float(wm["eta"]))
		broke_shallow = maxf(broke_shallow, float(ws["break"]))
		broke_deep = maxf(broke_deep, float(wd["break"]))
		var h := oc.height_at(x + k * 0.3, z0 + k * 0.7)
		if is_nan(h) or absf(h - oc.sea_level) > 6.0:
			bad = true
	print("ondas: prof %.1f m crista %.2f m | prof %.1f m crista %.2f m | quebra raso %.2f fundo %.2f" % [oc._sample(x, z_deep).x, max_deep, oc._sample(x, z_mid).x, max_mid, broke_shallow, broke_deep])
	_ok(not bad, "altura da água inválida (NaN ou absurda)")
	_ok(max_mid > max_deep * 1.05, "onda não empina ao chegar no raso (%.2f x %.2f)" % [max_mid, max_deep])
	_ok(broke_shallow > 0.5, "onda não quebra na arrebentação")
	_ok(broke_deep < 0.2, "onda quebrando no fundo")
	# a crista anda para a praia
	oc.t = 3.0
	var best_a := _crest_z(x, z0 + 30.0, z0 + 110.0)
	oc.t = 4.0
	var best_b := _crest_z(x, best_a - 20.0, best_a + 2.0)
	print("crista: z %.1f -> %.1f em 1 s" % [best_a, best_b])
	_ok(best_b < best_a - 1.0 and best_b > best_a - 16.0, "crista não anda para a praia numa velocidade crível")
	# condição muda a altura
	oc.set_condition("ressaca")
	var big := 0.0
	for k in 600:
		oc.t = k * 0.25
		big = maxf(big, float(oc.eval_wave(x, z_deep)["eta"]))
	oc.set_condition("normal")
	_ok(big > max_deep * 1.6, "ressaca não deixa o mar maior")


func _crest_z(x: float, za: float, zb: float) -> float:
	var best := -99.0
	var bz := za
	var z := za
	while z <= zb:
		var w := oc.eval_wave(x, z)
		var c := cos(float(w["psi"]))
		if c > best:
			best = c
			bz = z
		z += 0.25
	return bz


func _test_tide_and_rip() -> void:
	var m0 := Clock.minutes
	var lv: Array = []
	for h in [0.0, 3.1, 6.2, 9.3]:
		Clock.minutes = m0 + h * 60.0
		oc.step(0.0)
		lv.append(oc.tide)
	Clock.minutes = m0
	oc.step(0.0)
	var span := float(lv.max()) - float(lv.min())
	print("maré: ", lv)
	_ok(span > 0.4, "maré não muda o nível")
	_ok(not oc.rips.is_empty(), "nenhuma corrente de retorno colocada")
	if not oc.rips.is_empty():
		var r: Dictionary = oc.rips[0]
		var p: Vector2 = (r["o"] as Vector2) + (r["s"] as Vector2) * 20.0
		var c := oc.current_at(p.x, p.y)
		var out := Vector2(c.x, c.z).dot(r["s"])
		print("retorno: %.2f m/s para o fundo" % out)
		_ok(out > 0.4, "retorno não puxa para o fundo")


func _deep_point(min_d: float) -> Vector3:
	var x := 30.0
	var z := _shore_z(x)
	while oc._sample(x, z).x < min_d:
		z += 1.0
	return Vector3(x, oc.sea_level, z)


func _box(world: Node3D, p: Vector3, size: Vector3, tipo: String, mass: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = mass
	b.set_meta("tipo_fisico", tipo)
	b.collision_layer = 64
	b.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	b.add_child(cs)
	world.add_child(b)
	b.global_position = p
	return b


func _test_floaters(world: Node3D) -> void:
	oc.set_condition("calmo")
	var p := _deep_point(4.0)
	var wood := _box(world, p + Vector3(0, 2.0, 0), Vector3(1.0, 0.3, 0.6), "madeira", 108.0)
	var foam := _box(world, p + Vector3(3, 2.0, 0), Vector3(0.5, 0.5, 0.5), "isopor", 5.0)
	var iron := _box(world, p + Vector3(-3, 2.0, 0), Vector3(0.4, 0.4, 0.4), "metal", 500.0)
	for i in 60 * 9:
		await get_tree().physics_frame
	var sw := oc.height_at(wood.global_position.x, wood.global_position.z)
	var sf := oc.height_at(foam.global_position.x, foam.global_position.z)
	var si := oc.height_at(iron.global_position.x, iron.global_position.z)
	print("empuxo: madeira %.2f (água %.2f), isopor %.2f (água %.2f), metal %.2f (água %.2f)" % [wood.global_position.y, sw, foam.global_position.y, sf, iron.global_position.y, si])
	_ok(absf(wood.global_position.y - sw) < 0.35, "madeira não boia")
	_ok(foam.global_position.y > sf - 0.2, "isopor não boia")
	_ok(iron.global_position.y < si - 1.0, "metal não afunda")
	for b in [wood, foam, iron]:
		b.queue_free()
	oc.set_condition("normal")


func _test_swimmer(world: Node3D) -> void:
	oc.set_condition("calmo")
	var body := CharacterBody3D.new()
	body.collision_mask = 1
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.875, 0)
	body.add_child(cs)
	world.add_child(body)
	var p := _deep_point(3.0)
	body.global_position = Vector3(p.x, oc.terrain.height(p.x, p.z) + 0.1, p.z)
	var sw := Swimmer.new()
	var swam := false
	for i in 60 * 3:
		await get_tree().physics_frame
		var r := sw.update(body, Vector3.ZERO, false, 1.0 / 60.0)
		swam = swam or r["swim"]
	var surf := oc.height_at(body.global_position.x, body.global_position.z)
	print("nado: estado %d, pés %.2f, água %.2f" % [sw.state, body.global_position.y, surf])
	_ok(swam and sw.state == Swimmer.SWIM, "jogador no fundo não nada")
	_ok(absf(body.global_position.y - (surf - 0.16)) < 0.35, "nadador não boia na superfície")
	# nadar rápido cansa
	var st0 := sw.stamina
	for i in 60 * 4:
		await get_tree().physics_frame
		sw.update(body, Vector3(1, 0, 0), true, 1.0 / 60.0)
	_ok(sw.stamina < st0 - 0.03, "nadar rápido não cansa")
	# retorno leva para o fundo
	if not oc.rips.is_empty():
		var r: Dictionary = oc.rips[0]
		var o: Vector2 = (r["o"] as Vector2) + (r["s"] as Vector2) * 35.0
		body.global_position = Vector3(o.x, oc.height_at(o.x, o.y) - 0.16, o.y)
		sw.state = Swimmer.SWIM
		sw.stamina = 1.0
		var start := Vector2(body.global_position.x, body.global_position.z)
		for i in 60 * 4:
			await get_tree().physics_frame
			sw.update(body, Vector3.ZERO, false, 1.0 / 60.0)
		var moved := (Vector2(body.global_position.x, body.global_position.z) - start).dot(r["s"])
		print("retorno levou o nadador %.1f m para o fundo em 4 s" % moved)
		_ok(moved > 1.5, "retorno não leva o nadador")
	body.queue_free()
	oc.set_condition("normal")


func _test_boat_and_car(world: Node3D) -> void:
	var p := _deep_point(4.0)
	var boat := Node3D.new()
	world.add_child(boat)
	boat.global_position = p
	var ys: Array = []
	for i in 240:
		oc.t += 1.0 / 30.0
		var r := oc.boat_step(boat, Vector3.ZERO, 1.0 / 30.0)
		_ok(not r["stop"], "lancha encalhou no fundo")
		if i > 60:
			ys.append(boat.global_position.y - oc.height_at(boat.global_position.x, boat.global_position.z))
	var avg := 0.0
	for y in ys:
		avg += float(y)
	avg /= maxf(ys.size(), 1)
	print("lancha: casco %.2f m em relação à água (média)" % avg)
	_ok(avg > -0.8 and avg < 0.1, "lancha não acompanha a água")
	var shallow := Vector3(p.x, 0, _shore_z(p.x) + 2.0)
	boat.global_position = shallow
	_ok(oc.boat_step(boat, Vector3(0, 0, -3), 1.0 / 30.0)["stop"], "lancha não encalha na areia")
	var car := Node3D.new()
	world.add_child(car)
	var dp := _deep_point(1.5)
	car.global_position = Vector3(dp.x, oc.terrain.height(dp.x, dp.z), dp.z)
	var f := oc.car_step(car, 1.0 / 60.0)
	_ok(f == 0.0, "carro no fundo não afoga o motor")
	boat.queue_free()
	car.queue_free()


# ------------------------------------------------------------------ fotos

func _photos(world: Node3D) -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 1000.0
	var shots := [
		{"nome": "arrebentacao", "focus": Vector3(20, 0, 88), "zoom": 46.0, "yaw": 45.0},
		{"nome": "beira", "focus": Vector3(10, 0, 82), "zoom": 22.0, "yaw": 45.0},
		{"nome": "retorno", "focus": Vector3(-95, 0, 100), "zoom": 60.0, "yaw": 45.0},
		{"nome": "aberto", "focus": Vector3(0, 0, 120), "zoom": 140.0, "yaw": 45.0},
	]
	for c in _conds:
		oc.set_condition(c)
		for s: Dictionary in shots:
			rig.focus = s["focus"]
			rig.yaw_deg = s["yaw"]
			rig.zoom = s["zoom"]
			rig.distance = 160.0
			rig.cam.far = 600.0
			rig._apply(true)
			oc.t = 31.0
			for i in 6:
				await get_tree().process_frame
			oc.t = 31.0
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var path := "%s/%s_%s.png" % [_out, c, s["nome"]]
			img.save_png(path)
			print("foto: ", path)
