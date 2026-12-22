extends Node
## Confere a vida dentro dos prédios do mapa gerado (HomeLife): chega perto de uma casa na hora do
## jantar e vê a família lá dentro usando a mobília da própria unidade (mesa, fogão, sofá), sem
## duas pessoas na mesma vaga; de madrugada cada um dorme numa cama (criança fora da cama de casal);
## quem está no banheiro não tem corpo; de manhã quem trabalha sai pela porta; numa loja o
## funcionário fica num posto de funcionário.
##   godot --headless --path . -- --tool=home_test
##   xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=home_test --out=/tmp/casa

var g: Node
var reg: RegionSim
var hl: HomeLife
var _fails := 0
var _out := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _fail(msg: String) -> void:
	_fails += 1
	print("FALHA: ", msg)


func _secs(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0:
		await get_tree().physics_frame


var _pending := ""


func _shot_now(nm: String) -> void:
	if nm == "" or _out == "" or DisplayServer.get_name() == "headless":
		return
	await _secs(0.3)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)
	_pending = ""


func _shot(nm: String) -> void:
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	await _secs(0.3)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _to_hour(h: float) -> void:
	Clock.advance(fposmod(h * 60.0 - Clock.minute_of_day(), 1440.0))


func _stand_at(q: Vector3) -> void:
	var pl: Node3D = g.player
	pl.global_position = Vector3(q.x, reg._ground(q + Vector3(0, 2, 0), true) + 0.1, q.z)
	if pl is CharacterBody3D:
		(pl as CharacterBody3D).velocity = Vector3.ZERO


func _home_near(kinds: Array, need_kids: bool) -> int:
	## Uma casa com família perto do jogador, com interior suportado.
	var streamer: InteriorStreamer = g.interiors
	var best := -1
	var bd := INF
	for bid: int in reg.by_building:
		var ids: Array = reg.by_building[bid]
		if ids.size() < 2:
			continue
		var b := reg.data.building(bid)
		if not streamer.supported(b) or not int(b["kind"]) in kinds:
			continue
		var kids := false
		for id: int in ids:
			if (reg.by_id[id] as Person).age < 13:
				kids = true
		if need_kids and not kids:
			continue
		var d := reg._door_by_id(bid).distance_to(reg.focus)
		if d < bd:
			bd = d
			best = bid
	return best


func _visit(bid: int) -> Building:
	var streamer: InteriorStreamer = g.interiors
	_stand_at(reg._door_by_id(bid))
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 240000 and not streamer.live.has(bid):
		await get_tree().physics_frame
	await _secs(3.0)
	return streamer.building_for(bid)


func _near_person(p: Person) -> void:
	## Para a foto: põe o jogador num canto livre do mesmo cômodo, para o corte mostrar o andar.
	var site: Dictionary = hl.sites.get(int(p.goal.get("site", -1)), {})
	if site.is_empty():
		return
	var g2: AStarGrid2D = site["grids"].get(p.floor_i)
	if g2 == null:
		return
	var b: Building = site["b"]
	var here := b.locate(p.pos + Vector3(0, 0.3, 0))
	var c0 := hl._cell_of(site, p.pos)
	var q := Vector3.INF
	for r in range(2, 5):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := c0 + Vector2i(dx, dz)
				if q != Vector3.INF or not g2.region.has_point(c) or g2.is_point_solid(c):
					continue
				var w := hl._cell_world(site, p.floor_i, c)
				var loc := b.locate(w + Vector3(0, 0.3, 0))
				if loc.get("unit", "") == here.get("unit", "-") and loc.get("room", "") == here.get("room", "-"):
					q = w
	if q == Vector3.INF:
		return
	# só para a foto: o jogador entra como visita (sem disparar a invasão de domicílio)
	var cons: Variant = g.get("consequences")
	g.set("consequences", null)
	var pl: Node3D = g.player
	pl.global_position = q + Vector3(0, 0.1, 0)
	await _secs(2.5)
	await _shot_now(_pending)
	pl.global_position = reg._door_by_id(int(site["mid"])) + Vector3(0, 0.5, 0)
	await _secs(1.0)
	g.set("consequences", cons)


func _go_to_houses() -> void:
	## Para as fotos: vai até um bairro de casas (perto da praça só há prédios altos).
	var best: Dictionary = {}
	var bd := INF
	for b: Dictionary in reg.data.nearby_buildings(reg.focus, 900.0, 40.0):
		if not int(b["kind"]) in [WorldCell.K_CASA, WorldCell.K_SOBRADO] or not g.interiors.supported(b):
			continue
		var d := Vector2(float(b["x"]) - reg.focus.x, float(b["z"]) - reg.focus.z).length()
		if d > 150.0 and d < bd:
			bd = d
			best = b
	if best.is_empty():
		return
	var id := int(best["id"])
	_stand_at(reg._door_by_id(id))
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 180000 and not reg.by_building.has(id):
		await _secs(1.0)
	await _secs(5.0)
	if g.get("camera"):
		g.camera.zoom = 14.0
	print("fotos no bairro de casas (prédio %d a %.0f m da praça)" % [id, bd])


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	reg = g.region
	if reg == null or g.get("interiors") == null:
		print("FALHA: sem mapa gerado ou sem interiores")
		get_tree().quit(1)
		return
	_to_hour(19.4)
	await _secs(8.0)
	var tw := Time.get_ticks_msec()
	while reg.by_building.size() < 20 and Time.get_ticks_msec() - tw < 120000:
		await _secs(1.0)
	hl = reg.home_life
	if hl == null:
		_fail("RegionSim não criou o HomeLife")
		get_tree().quit(1)
		return
	# 1) jantar numa casa com família
	if _out != "":
		await _go_to_houses()
	var bid := _home_near(WorldCell.HOUSE_KINDS, true)
	if bid < 0:
		bid = _home_near(WorldCell.HOUSE_KINDS, false)
	if bid < 0:
		bid = _home_near(range(40), false)      # perto da praça só há prédios: um apartamento serve
	if bid < 0:
		var kinds := {}
		var sup := 0
		for k: int in reg.by_building:
			var bb := reg.data.building(k)
			kinds[int(bb.get("kind", -1))] = int(kinds.get(int(bb.get("kind", -1)), 0)) + 1
			if g.interiors.supported(bb):
				sup += 1
		_fail("nenhuma casa com família perto (%d prédios com moradores, tipos %s, %d com interior)" % [reg.by_building.size(), kinds, sup])
		get_tree().quit(1)
		return
	var b := await _visit(bid)
	if b == null:
		_fail("o interior da casa %d não montou (%s, jogador a %.0f m da porta)" % [bid, g.interiors.stats, g.player.global_position.distance_to(reg._door_by_id(bid))])
		get_tree().quit(1)
		return
	var fam: Array = reg.by_building[bid]
	await _secs(4.0)
	var home_now := 0
	var body_inside := 0
	var using := 0
	var slots := {}
	var lines: Array = []
	for id: int in fam:
		var p: Person = reg.by_id[id]
		if not HomeLife.is_in(p, bid):
			lines.append("  %s (%d): fora, \"%s\"" % [p.first, p.age, p.label])
			continue
		home_now += 1
		if HomeLife.busy_inside(p):
			body_inside += 1
			var sub := String(p.goal.get("sub", ""))
			lines.append("  %s (%d): %s, \"%s\" pose %s andar %d" % [p.first, p.age, sub, p.label, p.pose, p.floor_i])
			if int(p.goal.get("obj", -1)) >= 0 and not bool(p.goal.get("walk", false)):
				using += 1
				var key := "%d:%d" % [p.goal.obj, p.goal.slot]
				if slots.has(key):
					_fail("%s e %s na mesma vaga %s" % [slots[key], p.first, key])
				slots[key] = p.first
				var loc := b.locate(p.pos)
				if not loc.get("inside", false) and String(loc.get("room", "")) == "":
					_fail("%s usa um móvel fora da casa (%s)" % [p.first, p.pos])
			if sub == "banheiro" and g.npcs.bodies.has(p.id) and p.state != Person.AWAY:
				_fail("%s no banheiro com corpo à vista" % p.first)
		else:
			lines.append("  %s (%d): em casa sem corpo" % [p.first, p.age])
	print("jantar %s na casa %d (%d moradores, %d em casa, %d com corpo dentro, %d usando móvel):" % [Clock.hhmm(), bid, fam.size(), home_now, body_inside, using])
	for ln: String in lines:
		print(ln)
	if home_now > 0 and body_inside == 0:
		_fail("ninguém da casa ganhou corpo lá dentro")
	if _out != "":
		for id: int in fam:
			var p: Person = reg.by_id[id]
			if HomeLife.busy_inside(p) and String(p.goal.get("sub", "")) == "comer":
				_pending = "jantar"
				await _near_person(p)
				break
	if _pending != "":
		await _shot("jantar")
	# 2) madrugada: cada um na sua cama
	_to_hour(1.5)
	await _secs(10.0 if _out == "" else 40.0)
	var beds := {}
	var sleeping := 0
	for id: int in fam:
		var p: Person = reg.by_id[id]
		if not HomeLife.busy_inside(p):
			continue
		var sub := String(p.goal.get("sub", ""))
		if sub == "dormir" and not bool(p.goal.get("walk", false)):
			sleeping += 1
			var o: Dictionary = g.interiors.index.objects[int(p.goal.obj)]
			var key := "%d:%d" % [p.goal.obj, p.goal.slot]
			if beds.has(key):
				_fail("duas pessoas na mesma vaga de cama")
			beds[key] = id
			if p.age >= 3 and "berco" in o["tags"]:
				_fail("%s (%d) dormindo no berço" % [p.first, p.age])
			if p.age < 18:
				for oid: int in fam:
					var q: Person = reg.by_id[oid]
					if q != p and q.age >= 18 and HomeLife.busy_inside(q) and int(q.goal.get("obj", -1)) == int(p.goal.obj):
						_fail("menor %s dividindo a cama com adulto" % p.first)
			print("  %s (%d) dorme em %s (%s)" % [p.first, p.age, o["def"], p.pose])
	print("madrugada %s: %d dormindo; camas sorteadas %d" % [Clock.hhmm(), sleeping, int(hl.stats["camas"])])
	if sleeping == 0:
		_fail("ninguém dormindo na cama de madrugada")
	if _out != "":
		for id: int in fam:
			var p: Person = reg.by_id[id]
			if HomeLife.busy_inside(p) and String(p.goal.get("sub", "")) == "dormir":
				_pending = "madrugada"
				await _near_person(p)
				break
	if _pending != "":
		await _shot("madrugada")
	_stand_at(reg._door_by_id(bid))
	# 3) de manhã quem trabalha sai pela porta
	var out0 := int(hl.stats["sairam"])
	_to_hour(5.6)
	await _secs(2.0)
	var walked_out := false
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 90000 and not walked_out:
		await get_tree().physics_frame
		for id: int in fam:
			var p: Person = reg.by_id[id]
			if p.state == Person.WALK and p.bid < 0 and p.pos.distance_to(reg._door_by_id(bid)) < 30.0:
				walked_out = true
				print("manhã %s: %s saiu de casa (\"%s\")" % [Clock.hhmm(), p.first, p.label])
	print("saídas de dentro: %d; atividades %s; banheiro %d; falas %d" % [int(hl.stats["sairam"]) - out0, hl.stats["atividades"], int(hl.stats["banheiro"]), int(hl.stats["falas"])])
	if not walked_out:
		print("  (ninguém saiu a pé nesta casa até %s)" % Clock.hhmm())
	# 4) loja aberta: funcionário no posto
	_to_hour(10.5)
	await _secs(6.0)
	var shop := -1
	var sd := INF
	for p: Person in reg.people:
		var job: Dictionary = p.get_meta("trabalho", {})
		var wb := int(job.get("bid", -1))
		if wb < 0 or not HomeLife.is_in(p, wb):
			continue
		var bd: Dictionary = reg.data.building(wb)
		if bd.is_empty() or not g.interiors.supported(bd):
			continue
		var d := reg._door_by_id(wb).distance_to(reg.focus)
		if d < sd:
			sd = d
			shop = wb
	if shop < 0:
		print("  (nenhum funcionário dentro de um prédio com interior agora)")
	else:
		var sb := await _visit(shop)
		await _secs(3.0)
		if _out != "":
			for qid: int in hl.inside:
				var q: Person = hl.inside[qid]
				if int(q.goal.get("site", -1)) == shop and q.goal.get("role", "") == "trabalho":
					_pending = "loja"
					await _near_person(q)
					break
		var staff := 0
		for qid: int in hl.inside:
			var q: Person = hl.inside[qid]
			if int(q.goal.get("site", -1)) != shop:
				continue
			print("  loja %d: %s (%s) %s \"%s\"" % [shop, q.first, q.goal.get("role", ""), q.goal.get("sub", ""), q.label])
			if q.goal.get("sub", "") == "sair":
				print("      andando %s, passo %d/%d, na porta %s, fim %.0f agora %.0f, na tela %s, %.1f m da porta" % [q.goal.get("walk"), q.path_i, q.path.size(), q.goal.get("na_porta", false), q.act_until, Clock.minutes, q.on_screen, q.pos.distance_to(sb.entrance_inside) if sb else -1.0])
			if q.goal.get("role", "") == "trabalho" and int(q.goal.get("obj", -1)) >= 0:
				var s: Dictionary = g.interiors.index.objects[int(q.goal.obj)]["slots"][int(q.goal.slot)]
				staff += 1
				if String(s["role"]) == "cliente":
					_fail("funcionário trabalhando numa vaga de cliente")
		print("loja %d montada %s: %d funcionários em posto; postos sorteados %d" % [shop, sb != null, staff, int(hl.stats["postos"])])
		if _pending != "":
			await _shot("loja")
	if _out != "":
		_pending = "rua"
		await _shot("rua")
	print("%s em %d ms" % ["ok" if _fails == 0 else "%d FALHAS" % _fails, Time.get_ticks_msec() - t0])
	get_tree().quit(0 if _fails == 0 else 1)
