extends Node
## Física da água (cap. 12.5 e 22.4). Sem tela, confere:
##   · ondas: crista anda para a praia, empina no raso e quebra na arrebentação, nada explode;
##   · maré sobe e desce o nível; retorno puxa para o fundo;
##   · empuxo: madeira e isopor boiam, metal afunda;
##   · nado: quem cai no fundo boia na superfície, cansa e a correnteza leva;
##   · lancha acompanha a onda; carro afoga o motor.
##   · clima muda o mar sem salto; bandeiras; moradores no mar (retorno, onda, bandeira vermelha);
##   · salva-vidas resgata quem se afoga; roupa molhada seca; pistola molhada falha.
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
	_test_weather_blend(world)
	_test_beach(world)
	_test_wet()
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


# ------------------------------------------------------------------ clima, praia e molhado

func _test_weather_blend(world: Node3D) -> void:
	# a troca de condição pelo clima não pode fazer a onda saltar
	oc.set_condition("normal")
	oc.t = 20.0
	var p := _deep_point(6.0)
	var worst := 0.0
	var h0 := oc.height_at(p.x, p.z)
	oc.blend_to("ressaca", 30.0)
	for i in 60 * 32:
		oc.step(1.0 / 60.0)
		var h := oc.height_at(p.x, p.z)
		worst = maxf(worst, absf(h - h0))
		h0 = h
	print("clima: maior salto da água num quadro %.3f m, swell %.2f m" % [worst, oc.swell_h])
	_ok(worst < 0.12, "transição de clima faz a onda saltar (%.3f m)" % worst)
	_ok(absf(oc.swell_h - float(oc.cfg["condicoes"]["ressaca"]["swell_altura"])) < 0.01, "transição não chega na ressaca")
	_ok(oc.flag() == "vermelha", "ressaca sem bandeira vermelha")
	# o clima decide o mar
	var wx := Weather.build(world, 7)
	wx.force("temporal")
	_ok(oc.condition in ["agitado", "ressaca"], "temporal com mar %s" % oc.condition)
	wx.force("sol", 20.0)
	_ok(oc.condition == "ressaca", "ressaca (swell de longe) não vale com sol")
	wx.force("sol")
	_ok(oc.condition in ["calmo", "normal"], "sol com mar %s" % oc.condition)
	print("clima: sol -> mar %s, bandeira %s" % [oc.condition, oc.flag()])
	oc.set_condition("normal")


func _test_beach(world: Node3D) -> void:
	var nav := Nav.new()
	nav.build(res)
	var sim := SimWorld.new()
	sim.set_process(false)
	world.add_child(sim)
	sim.setup(res, nav)
	var bs := BeachSafety.build(world, res, sim, null)
	bs.set_process(false)
	var rip_flags := bs.flags.filter(func(f: Dictionary) -> bool: return f["rip"])
	print("praia: %d bandeiras (%d nos retornos)" % [bs.flags.size(), rip_flags.size()])
	_ok(bs.flags.size() > rip_flags.size(), "posto do salva-vidas sem bandeira")
	_ok(rip_flags.size() == oc.rips.size(), "retorno sem bandeira")
	oc.set_condition("calmo")
	bs.step(0.1)
	_ok(bs.color == "verde" and not (rip_flags[0]["root"] as Node3D).visible, "mar calmo devia ter bandeira verde e sem bandeira no retorno")
	oc.set_condition("normal")
	bs.step(0.1)
	_ok((rip_flags[0]["root"] as Node3D).visible, "retorno sem bandeira vermelha com mar normal")
	# um salva-vidas de plantão no posto e dois banhistas
	var guard: Person = null
	var swimmers: Array = []
	for p: Person in sim.people:
		if p.job == "salva_vidas" and guard == null:
			guard = p
		elif p.is_adult() and p.job != "salva_vidas" and swimmers.size() < 2:
			swimmers.append(p)
	_ok(guard != null, "nenhum salva-vidas na cidade")
	if guard == null or oc.rips.is_empty():
		return
	var post: Dictionary = res.index.objects[res.index.by_activity["vigiar_praia"][0]]
	guard.pos = post["pos"]
	guard.state = Person.ACT
	guard.goal = {"act": "vigiar_praia"}
	guard.act_until = Clock.minutes + 600.0
	var r: Dictionary = oc.rips[0]
	var o: Vector2 = (r["o"] as Vector2) + (r["s"] as Vector2) * 10.0
	while oc.water_depth_at(o.x, o.y) < 1.8 and o.distance_to(r["o"]) < 70.0:
		o += (r["s"] as Vector2)
	# quem não sabe sair do retorno nada contra, cansa e se afoga
	var a: Person = swimmers[0]
	var b: Person = swimmers[1]
	for q: Person in [a, b]:
		q.state = Person.ACT
		q.goal = {"act": "nadar", "pos": Vector3(o.x, 0, o.y)}
		q.act_until = Clock.minutes + 600.0
		q.pos = Vector3(o.x, oc.terrain.height(o.x, o.y), o.y)
		q.swim = {}
	NpcWater.update(a, 0.0)
	NpcWater.update(b, 0.0)
	a.swim["sabe"] = false
	b.swim["sabe"] = true
	b.pos += Vector3(1.5, 0, 0)
	var b0 := Vector2(b.pos.x, b.pos.z)
	var drowned := false
	for i in 30 * 120:
		oc.step(1.0 / 30.0)
		NpcWater.update(a, 1.0 / 30.0)
		NpcWater.update(b, 1.0 / 30.0)
		if a.swim.get("afogando", false):
			drowned = true
			break
	var across := absf((Vector2(b.pos.x, b.pos.z) - b0).dot(Vector2(-(r["s"] as Vector2).y, (r["s"] as Vector2).x)))
	print("praia: quem não sabe afogou=%s, quem sabe nadou %.1f m de lado" % [drowned, across])
	_ok(drowned, "banhista que nada contra o retorno não cansa")
	_ok(across > 8.0, "banhista que sabe não sai do retorno nadando de lado")
	# o salva-vidas vai até ele e reboca para a areia
	var rescued := false
	var started := false
	for i in 30 * 150:
		oc.step(1.0 / 30.0)
		bs.step(1.0 / 30.0)
		started = started or not bs.rescue.is_empty()
		if started and bs.rescue.is_empty():
			rescued = true
			break
	var depth := oc.water_depth_at(a.pos.x, a.pos.z)
	print("praia: resgate terminou=%s, vítima em %.2f m de água, salva-vidas: %s" % [rescued, depth, guard.label])
	_ok(rescued and depth < 0.6, "salva-vidas não trouxe o banhista para a areia")
	_ok(a.swim.is_empty() and a.act_until <= Clock.minutes, "banhista resgatado continua no banho")
	# bandeira vermelha: quem está na água sai
	b.swim = {}
	b.state = Person.ACT
	b.goal = {"act": "nadar", "pos": b.pos}
	b.act_until = Clock.minutes + 600.0
	oc.set_condition("ressaca")
	bs.step(0.1)
	var left := false
	for i in 30 * 200:
		oc.step(1.0 / 30.0)
		NpcWater.update(b, 1.0 / 30.0)
		if b.act_until <= Clock.minutes:
			left = true
			break
	print("praia: bandeira %s, banhista saiu=%s" % [bs.color, left])
	_ok(left, "banhista não sai da água com bandeira vermelha")
	_ok(not bs.allows_swim(RandomNumberGenerator.new()), "morador entra no mar com bandeira vermelha")
	oc.set_condition("normal")
	bs.step(0.1)


func _test_wet() -> void:
	var sw := Swimmer.new()
	var dummy := Node3D.new()
	sw._soak(dummy, 2.2)
	_ok(sw.wet == 1.0 and sw.gun_wet == 1.0, "nadar não molha a roupa e a pistola")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var fails := 0
	for i in 100:
		if sw.gun_misfires(rng):
			fails += 1
	for i in 60 * 400:
		sw.dry(dummy, 1.0 / 60.0)
	print("molhado: pistola falhou %d/100 molhada; depois de 400 s roupa %.2f, pistola %.2f" % [fails, sw.wet, sw.gun_wet])
	_ok(fails > 50, "pistola molhada quase não falha")
	_ok(sw.wet < 0.05 and sw.gun_wet < 0.05, "roupa e pistola não secam")
	dummy.free()


# ------------------------------------------------------------------ fotos

func _photos(world: Node3D) -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 1000.0
	BeachSafety.build(world, res, null, null)
	# um banhista saindo da água: roupa molhada até a cintura
	var lk := {"sexo": "m", "idade": 34, "altura": 1.78, "peso": 0.4, "musculo": 0.5, "pele": "#b07a55",
		"cabelo": "curto", "cabelo_cor": "#1b1410", "blusa": "camiseta", "cor_blusa": "#c8553d",
		"calca": "bermuda", "cor_calca": "#2c3e50", "cor_calcado": "#ecf0f1"}
	var guy := HumanBuilder.instantiate(lk)
	world.add_child(guy)
	guy.position = Vector3(7, res.terrain.height(7, 74), 74)
	Swimmer.apply_wet(guy, 1.0, 0.95)
	var dry_guy := HumanBuilder.instantiate(lk)
	world.add_child(dry_guy)
	dry_guy.position = Vector3(8.2, res.terrain.height(8.2, 74), 74)
	var shots := [
		{"nome": "arrebentacao", "focus": Vector3(20, 0, 88), "zoom": 46.0, "yaw": 45.0},
		{"nome": "beira", "focus": Vector3(10, 0, 82), "zoom": 22.0, "yaw": 45.0},
		{"nome": "retorno", "focus": Vector3(-95, 0, 100), "zoom": 60.0, "yaw": 45.0},
		{"nome": "aberto", "focus": Vector3(0, 0, 120), "zoom": 140.0, "yaw": 45.0},
		{"nome": "posto", "focus": Vector3(3, 1, 71), "zoom": 9.0, "yaw": 45.0},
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
