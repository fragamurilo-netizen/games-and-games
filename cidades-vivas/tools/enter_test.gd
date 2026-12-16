extends Node
## Interiores acessíveis: abre a partida e faz o jogador ANDAR (com os comandos de movimento,
## como quem joga) da calçada até dentro de prédios do mapa grande de vários tipos: chega perto,
## o prédio vira prédio de verdade, a porta abre (ou, trancada, é arrombada como o jogador faria),
## entra, o jogo reconhece que está lá dentro (recorte da câmera) e depois sai de novo.
##   godot --headless --path . -- --tool=enter_test [--n=9]
##   xvfb-run -a godot --path . --rendering-driver vulkan -- --tool=enter_test --out=/tmp/entrar

var _out := ""
var _n := 9
var _tall := false
var g: Node
var fails: Array = []
var _dirs := ["mover_esq", "mover_dir", "mover_frente", "mover_tras"]
var _trail: Array = []      ## por onde o jogador passou (para voltar pelo mesmo caminho)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--n="):
			_n = int(a.substr(4))
		elif a == "--alto":
			_tall = true
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _phys(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _shot(nm: String) -> void:
	await _frames(4)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _fail(msg: String) -> void:
	fails.append(msg)
	push_error(msg)


func _release() -> void:
	for a in _dirs:
		Input.action_release(a)


func _steer(pl: Player, target: Vector3) -> void:
	## Segura as teclas de movimento na direção do alvo (relativo à câmera, como no jogo).
	var cam: CameraRig = g.camera
	var d := target - pl.global_position
	d.y = 0.0
	if d.length() < 0.01:
		_release()
		return
	d = d.normalized()
	var ix := d.dot(cam.right_flat())
	var iy := -d.dot(cam.forward_flat())
	_release()
	if ix > 0.0:
		Input.action_press("mover_dir", ix)
	elif ix < 0.0:
		Input.action_press("mover_esq", -ix)
	if iy > 0.0:
		Input.action_press("mover_tras", iy)
	elif iy < 0.0:
		Input.action_press("mover_frente", -iy)


func _walk(pl: Player, target: Vector3, timeout: float, near := 0.45) -> bool:
	var t0 := Time.get_ticks_msec()
	var last := pl.global_position
	var still := 0.0
	while Time.get_ticks_msec() - t0 < timeout * 1000.0:
		var d := target - pl.global_position
		d.y = 0.0
		if d.length() < near:
			_release()
			return true
		_steer(pl, target)
		await _phys(3)
		if _trail.is_empty() or (_trail[-1] as Vector3).distance_to(pl.global_position) > 0.5:
			_trail.append(pl.global_position)
		if pl.global_position.distance_to(last) < 0.01:
			still += 3.0 / 60.0
			if still > 1.2:
				break
		else:
			still = 0.0
		last = pl.global_position
	_release()
	return false


func _main_door(b: Building) -> Door:
	var best: Door = null
	var bd := 1e9
	for d: Door in b.doors:
		var dist := d.global_position.distance_to(b.entrance_inside)
		if dist < bd:
			bd = dist
			best = d
	return best if bd < 2.5 else null


func _pick_targets(cv: CostaVerde, st: InteriorStreamer, spawn: Vector3) -> Array:
	var want := [WorldCell.K_CASA, WorldCell.K_COMERCIO, WorldCell.K_SOBRADO, WorldCell.K_PREDIO,
		WorldCell.K_BARRACO, WorldCell.K_BLOCO, WorldCell.K_GALPAO, WorldCell.K_MANSAO, WorldCell.K_IGREJA]
	var found := {}
	var c0 := CostaVerde.cell_of(spawn)
	for r in range(1, 16):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dz)) != r:
					continue
				for bd: Dictionary in cv.data.buildings_in_cell(c0.x + dx, c0.y + dz):
					var k: int = bd["kind"]
					if _tall:
						if int(bd["floors"]) >= 9 and st.supported(bd) and found.size() < _n:
							found[found.size() + 100] = bd
						continue
					if not (k in want) or found.has(k) or not st.supported(bd):
						continue
					found[k] = bd
		if found.size() >= (want.size() if not _tall else _n):
			break
	if _tall:
		return found.values()
	var out: Array = []
	for k in want:
		if found.has(k):
			out.append(found[k])
	return out.slice(0, _n)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	var cv: CostaVerde = g.costa
	var st: InteriorStreamer = g.interiors
	if cv == null or st == null:
		print("Costa Verde não carregou (sem dados do mapa): nada a testar")
		get_tree().quit(0)
		return
	var pl: Player = g.player
	Clock.minutes = 10.5 * 60.0
	await _frames(30)
	var targets := _pick_targets(cv, st, g.city.spawn)
	print("prédios escolhidos: ", targets.size())
	var ok := 0
	for i in targets.size():
		var bd: Dictionary = targets[i]
		var id: int = bd["id"]
		var tag := "%d_%s" % [i, st.USES[int(bd["kind"])]]
		# chega perto pela frente e espera o prédio virar prédio de verdade
		var basis := Basis(Vector3.UP, float(bd["rot"]))
		var front := Vector3(bd["x"], 0, bd["z"]) + basis * Vector3(0, 0, float(bd["d"]) * 0.5 + 6.0)
		front.y = cv.data.height(front.x, front.z) + 0.3
		cv.preload_around(front, 1)
		pl.global_position = front
		pl.velocity = Vector3.ZERO
		g.camera.set_target(pl)
		g.camera.zoom = 16.0
		var t := Time.get_ticks_msec()
		while not st.live.has(id) and Time.get_ticks_msec() - t < 40000:
			await _frames(2)
		if not st.live.has(id):
			_fail("%s: prédio não montou" % tag)
			continue
		var b: Building = st.live[id]["b"]
		if b.entrance_world == Vector3.ZERO:
			_fail("%s: prédio sem entrada" % tag)
			continue
		var outside := b.entrance_world + (b.entrance_world - b.entrance_inside).normalized() * 2.5
		outside.y = cv.data.height(outside.x, outside.z) + 0.3
		pl.global_position = outside
		pl.velocity = Vector3.ZERO
		await _phys(20)
		await _shot("%s_1_calcada" % tag)
		# anda até a porta e passa por ela
		_trail.clear()
		var broke := false
		var at_door := await _walk(pl, b.entrance_world, 8.0, 0.5)
		var in_ok := await _walk(pl, b.entrance_inside, 5.0, 0.4)
		if not in_ok:
			var d := _main_door(b)
			if d and d.locked:
				pl._break_door(d)
				broke = true
				await _phys(30)
				in_ok = await _walk(pl, b.entrance_inside, 5.0, 0.4)
		var room := _room_point(b)
		var deep_ok := in_ok and await _walk(pl, room, 10.0, 0.8)
		await _phys(10)
		var info: Dictionary = g.city.index.building_at(pl.global_position + Vector3(0, 0.3, 0))
		var inside: bool = info["building"] == b and bool(info["inside"])
		await _shot("%s_2_dentro" % tag)
		# sai de novo pela mesma porta
		# volta pelo mesmo caminho até a porta e sai
		var out_ok := inside
		if inside:
			var back := _trail.duplicate()
			back.reverse()
			for q: Vector3 in back:
				if (q - b.entrance_world).length() < 0.6:
					break
				if not await _walk(pl, q, 4.0, 0.35):
					out_ok = false
					break
			out_ok = out_ok and await _walk(pl, b.entrance_world, 5.0, 0.5) and await _walk(pl, outside, 5.0, 0.6)
		var info2: Dictionary = g.city.index.building_at(pl.global_position + Vector3(0, 0.3, 0))
		var outside_ok: bool = not (info2["building"] == b and bool(info2["inside"]))
		var res := "chegou na porta %s, entrou %s%s, foi ao cômodo %s, lá dentro %s, saiu %s" % [at_door, in_ok, " (arrombou)" if broke else "", deep_ok, inside, out_ok and outside_ok]
		print("%s (%s, %d andares): %s" % [tag, b.display_name, b.plan.floors.size(), res])
		if not inside:
			var space := pl.get_world_3d().direct_space_state
			for hh: float in [0.1, 0.3, 0.6, 1.0]:
				var q := PhysicsRayQueryParameters3D.create(pl.global_position + Vector3(0, hh, 0), b.entrance_inside + Vector3(0, hh, 0))
				q.exclude = [pl.get_rid()]
				var hit := space.intersect_ray(q)
				if not hit.is_empty():
					print("   raio a %.1f m bate em %s (%s) em %s" % [hh, hit["collider"], (hit["collider"] as Node).get_path() if hit["collider"] is Node else "", hit["position"]])
			_steer(pl, b.entrance_world)
			await _phys(6)
			for ci in pl.get_slide_collision_count():
				var col := pl.get_slide_collision(ci)
				var obj := col.get_collider()
				print("   encosta em %s normal %s em %s" % [(obj as Node).get_path() if obj is Node else str(obj), col.get_normal(), col.get_position()])
			print("   entrada %s, binóculo %s, água %s, pos antes/depois %s" % [Input.get_vector("mover_esq", "mover_dir", "mover_frente", "mover_tras"), pl.binoculars, pl.swim.update(pl, Vector3.FORWARD, false, 0.0), pl.global_position])
			var dirv := (b.entrance_world - pl.global_position)
			dirv.y = 0
			pl.velocity = dirv.normalized() * 2.0 + Vector3(0, -0.5, 0)
			var p0 := pl.global_position
			pl.move_and_slide()
			var up := Vector3(0, 0.34, 0)
			var t2 := pl.global_transform.translated(up)
			print("   na parede %s, sobe livre %s, frente livre %s" % [pl.is_on_wall(), not pl.test_move(pl.global_transform, up), not pl.test_move(t2, dirv.normalized() * 0.18)])
			print("   move_and_slide manual: %s -> %s, vel %s, colisões %d" % [p0, pl.global_position, pl.velocity, pl.get_slide_collision_count()])
			for ci in pl.get_slide_collision_count():
				var cl := pl.get_slide_collision(ci)
				print("     %s normal %s" % [(cl.get_collider() as Node).get_path(), cl.get_normal()])
			print("   térreo (porta principal %s):" % [b.plan.main_doors])
			for row in b.plan.floors[0]:
				print("     |%s|" % row)
			var lp := b.world_xf().affine_inverse() * pl.global_position
			print("   jogador na planta: %s" % lp)
			var q2 := PhysicsShapeQueryParameters3D.new()
			var sph := SphereShape3D.new()
			sph.radius = 0.45
			q2.shape = sph
			q2.transform = Transform3D(Basis.IDENTITY, pl.global_position + Vector3(0, 0.25, 0))
			q2.exclude = [pl.get_rid()]
			for h: Dictionary in pl.get_world_3d().direct_space_state.intersect_shape(q2, 16):
				var co: Object = h["collider"]
				var nm := ""
				if co is CollisionObject3D:
					var owner_id := (co as CollisionObject3D).shape_find_owner(int(h["shape"]))
					var on: Object = (co as CollisionObject3D).shape_owner_get_owner(owner_id)
					nm = (on as Node).name if on is Node else str(on)
				print("   toca: %s / %s" % [(co as Node).get_path() if co is Node else co, nm])
				if co is CollisionObject3D and nm != "":
					var on2: Node = (co as CollisionObject3D).shape_owner_get_owner((co as CollisionObject3D).shape_find_owner(int(h["shape"])))
					if on2 is CollisionShape3D:
						var sh2: Shape3D = (on2 as CollisionShape3D).shape
						print("     forma %s em %s" % [sh2, (on2 as CollisionShape3D).global_transform.origin])
						if sh2 is BoxShape3D:
							print("     caixa %s" % (sh2 as BoxShape3D).size)
			print("   física ligada %s, pausado %s, process_mode %s, _hurt_t %s" % [pl.is_physics_processing(), get_tree().paused, pl.process_mode, pl.get("_hurt_t")])
			print("   modo %s, velocidade %s, chão %s, na água %s" % [pl.mode, pl.velocity, Terrain.ground_at(pl.global_position), cv.data.is_water(pl.global_position.x, pl.global_position.z)])
			_release()
			for q: Vector3 in [pl.global_position, b.entrance_world]:
				var c0 := CostaVerde.cell_of(q)
				for bd2: Dictionary in cv.data.buildings_in_cell(c0.x, c0.y):
					if int(bd2["id"]) == id:
						continue
					var loc := Basis(Vector3.UP, float(bd2["rot"])).inverse() * (q - Vector3(bd2["x"], q.y, bd2["z"]))
					if absf(loc.x) < float(bd2["w"]) * 0.5 + 0.3 and absf(loc.z) < float(bd2["d"]) * 0.5 + 0.3:
						print("   ponto %s cai dentro do prédio vizinho %d (tipo %d, %.0f × %.0f m)" % [q, bd2["id"], bd2["kind"], bd2["w"], bd2["d"]])
			print("   chão no jogador %.2f, na entrada %.2f, piso %.2f" % [cv.data.height(pl.global_position.x, pl.global_position.z), cv.data.height(b.entrance_world.x, b.entrance_world.z), b.entrance_inside.y])
			_fail("%s: não conseguiu entrar andando (%s); jogador em %s, porta em %s" % [tag, res, pl.global_position, b.entrance_world])
		elif not (out_ok and outside_ok):
			_fail("%s: entrou mas não conseguiu sair andando (%s)" % [tag, res])
		else:
			ok += 1
	print("entrou e saiu andando de %d de %d prédios" % [ok, targets.size()])
	print("gerados: %d (%.0f ms em média, fora da tela), montados: %d (%.0f ms em média, em fatias; maior fatia %.0f ms)" % [st.stats["gerados"], st.stats["ms_gerar"] / maxf(1, st.stats["gerados"]), st.stats["montados"], st.stats["ms_montar"] / maxf(1, st.stats["montados"]), st.stats["ms_pico"]])
	if targets.size() < (4 if not _tall else 2):
		_fail("poucos prédios perto do começo (%d)" % targets.size())
	if fails.is_empty():
		print("enter_test: tudo certo")
	else:
		print("enter_test: %d problema(s)" % fails.size())
		for f in fails:
			print("  - ", f)
	get_tree().quit(0 if fails.is_empty() else 1)


func _room_point(b: Building) -> Vector3:
	var best := b.entrance_inside
	var bn := -1
	for k in b.rooms:
		var r: Dictionary = b.rooms[k]
		if int(r.get("floor", 0)) != 0 or bool(r.get("externo", false)):
			continue
		var n := (r.get("cells", []) as Array).size()
		if String(r.get("tipo", "")) in ["sala", "cozinha", "loja", "salao", "nave", "galpao", "hall", "corredor"]:
			n += 1000
		if n > bn:
			bn = n
			best = r.get("center", best)
	return Vector3(best.x, b.entrance_inside.y, best.z)
