extends Node
## Costa Verde por dentro: abre a partida, leva o jogador até prédios do mapa grande de vários
## tipos (casa, sobrado, prédio, comércio, barraco...) e confere que cada um vira um prédio de
## verdade ao chegar perto: planta e móveis únicos, colisão da caixa do mapa desligada, recorte
## funcionando lá dentro e tudo desmontado de novo ao se afastar.
##   godot --headless --path . -- --tool=cv_interior_test
##   xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=cv_interior_test --out=/tmp/cv

var _out := ""
var _n := 6
var g: Node
var fails: Array = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--n="):
			_n = int(a.substr(4))
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(nm: String) -> void:
	await _frames(4)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	fails.append(msg)
	push_error(msg)


func _pick_targets(cv: CostaVerde, st: InteriorStreamer, spawn: Vector3) -> Array:
	## Um prédio de cada tipo, o mais perto do começo, fora da fatia feita à mão. Para as fotos,
	## prefere bairros de casas (menos prédio alto tapando a vista).
	var want := [WorldCell.K_CASA, WorldCell.K_SOBRADO, WorldCell.K_PREDIO, WorldCell.K_COMERCIO,
		WorldCell.K_BARRACO, WorldCell.K_BLOCO, WorldCell.K_GALPAO, WorldCell.K_MANSAO, WorldCell.K_IGREJA]
	var calm := ["casas", "vila", "residencial_medio", "favela", "mansoes", "chales", "casas_nobres", "centro_historico", "conjunto"]
	var found := {}
	var c0 := CostaVerde.cell_of(spawn)
	for r in range(1, 16):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				for bd: Dictionary in cv.data.buildings_in_cell(c0.x + dx, c0.y + dz):
					var k: int = bd["kind"]
					if not (k in want) or found.has(k) or not st.supported(bd) or int(bd["floors"]) > 5:
						continue
					var di: Dictionary = cv.data.district_info(float(bd["x"]), float(bd["z"]))
					if _out != "" and not (String(di.get("estilo", "")) in calm):
						continue
					found[k] = bd
		if found.size() >= want.size():
			break
	var out: Array = []
	for k in want:
		if found.has(k):
			out.append(found[k])
	return out.slice(0, _n)


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	print("partida montada em %d ms" % (Time.get_ticks_msec() - t0))
	var cv: CostaVerde = g.costa
	var st: InteriorStreamer = g.interiors
	if cv == null or st == null:
		print("Costa Verde não carregou (sem dados do mapa): nada a testar")
		get_tree().quit(0)
		return
	var pl: Player = g.player
	if _out != "":
		Clock.minutes = 10.5 * 60.0     # fotos com luz do dia
		await _frames(300)              # deixa o letreiro da cidade sumir
	var targets := _pick_targets(cv, st, g.city.spawn)
	print("prédios do mapa escolhidos: ", targets.size())
	var seen_sigs := {}
	for i in targets.size():
		var bd: Dictionary = targets[i]
		var id: int = bd["id"]
		var tag := "%d_%s" % [i, st.USES[int(bd["kind"])]]
		# chega pela frente do prédio (frente = +Z local)
		var basis := Basis(Vector3.UP, float(bd["rot"]))
		var front := Vector3(bd["x"], 0, bd["z"]) + basis * Vector3(0, 0, float(bd["d"]) * 0.5 + 5.0)
		front.y = cv.data.height(front.x, front.z) + 0.2
		cv.preload_around(front, 1)
		pl.global_position = front
		pl.velocity = Vector3.ZERO
		g.camera.set_target(pl)
		g.camera.zoom = 20.0
		var t := Time.get_ticks_msec()
		while not st.live.has(id) and Time.get_ticks_msec() - t < 40000:
			await _frames(2)
		if not st.live.has(id):
			_fail("%s: prédio %d não montou em 40 s" % [tag, id])
			continue
		var b: Building = st.live[id]["b"]
		var ms := Time.get_ticks_msec() - t
		var nobj := 0
		var sig := PackedStringArray()
		for o: Dictionary in g.city.index.objects:
			if int(o["building"]) == b.bid and not o.get("removido", false):
				nobj += 1
				sig.append("%s@%.1f,%.1f" % [o["def"], (o["pos"] as Vector3).x - float(bd["x"]), (o["pos"] as Vector3).z - float(bd["z"])])
		var key := ",".join(sig)
		if seen_sigs.has(key):
			_fail("%s: interior igual ao de %s" % [tag, seen_sigs[key]])
		seen_sigs[key] = tag
		if nobj < 8:
			_fail("%s: só %d objetos dentro" % [tag, nobj])
		if b.doors.is_empty():
			_fail("%s: sem portas" % tag)
		if (st.live[id]["owner"] as Array).is_empty():
			_fail("%s: a caixa de colisão do mapa continua ligada" % tag)
		# dentro: o recorte acha o prédio e o andar
		var inside := b.world_xf() * Vector3(0, Plan.GROUND_Y + 0.3, 0)
		var info: Dictionary = g.city.index.building_at(inside)
		if info["building"] != b:
			_fail("%s: building_at não acha o prédio pelo centro" % tag)
		print("%s: id %d, %d andares, %.0f × %.0f m, %d objetos, %d portas, montado em %d ms (%s)" % [tag, id, b.plan.floors.size(), float(bd["w"]), float(bd["d"]), nobj, b.doors.size(), ms, b.display_name])
		await _shot("%s_fora" % tag)
		# entra: põe o jogador no meio e mostra o recorte
		var room_pt := _room_point(b)
		pl.global_position = room_pt
		g.camera.zoom = 9.0
		await _frames(20)
		await _shot("%s_dentro" % tag)
	# sai para longe: tudo desmonta e as caixas voltam
	var far: Vector3 = g.city.spawn
	pl.global_position = far + Vector3(0, 0.5, 0)
	await _frames(30)
	var t2 := Time.get_ticks_msec()
	while not st.live.is_empty() and Time.get_ticks_msec() - t2 < 5000:
		await _frames(2)
	for id in st.live:
		_fail("prédio %d não desmontou ao se afastar" % id)
	var stray := 0
	for b2 in g.city.index.buildings:
		if b2 != null and b2.get_parent() == st:
			stray += 1
	print("gerados: %d (%.0f ms em média, fora da tela), montados: %d (%.0f ms em média, em fatias; maior fatia %.0f ms)" % [st.stats["gerados"], st.stats["ms_gerar"] / maxf(1, st.stats["gerados"]), st.stats["montados"], st.stats["ms_montar"] / maxf(1, st.stats["montados"]), st.stats["ms_pico"]])
	if targets.size() < 3:
		_fail("poucos prédios do mapa perto do começo (%d)" % targets.size())
	if fails.is_empty():
		print("cv_interior_test: tudo certo")
	else:
		print("cv_interior_test: %d problema(s)" % fails.size())
		for f in fails:
			print("  - ", f)
	get_tree().quit(0 if fails.is_empty() else 1)


func _room_point(b: Building) -> Vector3:
	## Centro do maior cômodo do térreo (já em coordenadas do mundo).
	var best := Vector3.ZERO
	var bn := -1
	for k in b.rooms:
		var r: Dictionary = b.rooms[k]
		if int(r.get("floor", 0)) != 0:
			continue
		var n := (r.get("cells", []) as Array).size()
		if String(r.get("tipo", "")) in ["sala", "cozinha", "loja", "salao", "nave", "galpao"]:
			n += 1000
		if n > bn:
			bn = n
			best = r.get("center", Vector3.ZERO)
	if bn < 0:
		return b.world_xf() * Vector3(0, Plan.GROUND_Y + 0.1, 0)
	return Vector3(best.x, b.world_xf().origin.y + Plan.GROUND_Y + 0.1, best.z)
