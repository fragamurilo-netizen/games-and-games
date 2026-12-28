extends Node
## Levantar da cadeira e da cama, abrir porta com a mão e pegar do chão, no jogo de verdade: o jogador e um morador saem do assento
## andando até o ponto de saída, e o objeto só deixa o chão quando as mãos chegam nele.
##   godot --headless --path . -- --tool=pegar_test   (--so-porta para só a porta; com tela e --out=pasta, também tira fotos)

var _out := ""
var _fails := 0
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
			DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		_fails += 1
		print("FALHA: ", message)


func _shot(nm: String) -> void:
	if _out != "" and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])


func _run() -> void:
	await _door()
	if "--so-porta" in OS.get_cmdline_user_args():
		get_tree().quit(_fails)
		return
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	for i in 30:
		await get_tree().physics_frame
	await _player_seat("sentado")
	await _player_seat("deitado")
	await _npc_seat()
	await _floor()
	print("pegar_test: ", "ok" if _fails == 0 else "%d falha(s)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)


func _free_seat(pose: String) -> Array:
	for o: Dictionary in g.city.index.objects:
		if int(o["building"]) < 0 or int(o.get("floor", 0)) != 0:
			continue
		var s: int = g.city.index.free_slot(o)
		if s >= 0 and String(o["slots"][s]["pose"]) == pose:
			return [o, s]
	return []


func _player_seat(pose: String) -> void:
	var pl: Player = g.player
	var found := _free_seat(pose)
	_check(not found.is_empty(), "nenhum lugar livre na cidade: " + pose)
	if found.is_empty():
		return
	var slot: Dictionary = found[0]["slots"][found[1]]
	pl.global_position = slot["approach"] + Vector3(0, 0.05, 0)
	pl._use(found[0], found[1], false)
	for i in 100:
		await get_tree().physics_frame
	_check(pl.mode == Player.USE and pl.anim.pose == pose, "o jogador não ficou " + pose)
	pl._get_up()
	var last := pl.global_position
	var jump := 0.0
	var frames := 0
	while pl.mode == Player.USE and frames < 300:
		await get_tree().physics_frame
		frames += 1
		jump = maxf(jump, Vector2(pl.global_position.x - last.x, pl.global_position.z - last.z).length())
		last = pl.global_position
		if frames in [12, 30, 60]:
			await _shot("%s_%d" % [pose, frames])
			last = pl.global_position       # a foto demora: a física andou vários quadros
	print("jogador %s: levantou em %d quadros, maior passo %.0f mm" % [pose, frames, jump * 1000])
	_check(pl.mode == Player.FOOT and frames > 30, "o jogador não levantou andando")
	_check(jump < 0.06, "o corpo do jogador pulou %.2f m" % jump)
	_check(int(slot["user"]) == -1, "o assento continuou ocupado")


func _npc_seat() -> void:
	var sim: SimWorld = g.sim
	var who: Person
	for p: Person in sim.people:
		if p.is_adult() and p.alive() and p.bid >= 0 and p.ride.is_empty():
			who = p
			break
	var nb := NpcBody.new()
	add_child(nb)
	nb.setup(who, sim)
	nb.set_process(false)
	sim.process_mode = Node.PROCESS_MODE_DISABLED
	g.camera.set_target(g.player)
	g.camera.zoom = 6.0
	for i in 40:
		await get_tree().process_frame
	var start: Vector3 = g.player.global_position   # no meio da tela: longe dela a troca é direta
	who.pos = start
	who.yaw = 0.0
	who.fear = 0.0
	who.seat = 0.45
	who.state = Person.ACT
	who.pose = "sentado"
	who.goal = {}
	for i in 60:
		nb._process(1.0 / 60.0)
	# a rotina solta a vaga, põe a pessoa ao lado do móvel e já manda andar
	who.state = Person.WALK
	who.seat = 0.0
	who.pos = start + Vector3(0.6, 0, 0.2)
	who.path = PackedVector3Array([start + Vector3(0.6, 0, 6)])
	who.path_i = 0
	var last := nb.global_position
	var jump := 0.0
	var held := 0
	for i in 240:
		nb._process(1.0 / 60.0)
		held += 1 if nb._seat_exit else 0
		who.pace = 1.0
		sim._walk(who, 1.0 / 60.0)
		jump = maxf(jump, nb.global_position.distance_to(last))
		last = nb.global_position
	print("morador: %d quadros saindo do assento, maior passo %.0f mm, andou até z=%.1f" % [held, jump * 1000, who.pos.z - start.z])
	_check(held > 40, "o morador não levantou do assento")
	_check(jump < 0.1, "o corpo do morador pulou %.2f m" % jump)
	_check(who.rising <= 0.0 and who.pos.z - start.z > 1.5, "o morador não seguiu o caminho depois de levantar")
	# susto no meio: larga a animação e corre
	who.state = Person.ACT
	who.pose = "sentado"
	who.pos = start
	for i in 30:
		nb._process(1.0 / 60.0)
	who.state = Person.WALK
	who.pos = start + Vector3(0.6, 0, 0)
	for i in 10:
		nb._process(1.0 / 60.0)
	_check(nb._seat_exit != null, "o morador não começou a levantar")
	who.state = Person.FLEE
	nb._process(1.0 / 60.0)
	_check(nb._seat_exit == null and who.rising == 0.0, "quem foge continua preso no assento")
	nb.queue_free()
	sim.process_mode = Node.PROCESS_MODE_INHERIT


class Walker:
	extends CharacterBody3D
	var anim := HumanAnimator.new()


## Uma porta num lugar vazio, antes de a cidade montar: a pessoa vai até ela, põe a mão na maçaneta
## e só então a folha gira. Quando ela passa, já está aberta; depois fecha.
func _door() -> void:
	var world := Node3D.new()
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 60, 0)
	world.add_child(sun)
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.look_at_from_position(Vector3(2.6, 1.7, -1.6), Vector3(0, 1.0, 0))
	cam.make_current()
	var door := Door.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.38, 0.25)
	world.add_child(door)
	door.setup(0.9, 2.1, mat, mat)
	var looks: Array = preload("res://tools/preview_people.gd").PEOPLE
	for run: Array in [[-1.0, 1.35, 0], [1.0, 1.35, 1], [-1.0, 4.2, 0]]:
		var way: float = -run[0]
		var speed: float = run[1]
		var w := Walker.new()
		w.collision_layer = 2
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 1.7
		cs.shape = cap
		cs.position.y = 0.85
		w.add_child(cs)
		var body: Node3D = HumanBuilder.instantiate(looks[run[2]])
		w.add_child(body)
		w.position = Vector3(0, 0, -way * 2.8)
		w.rotation.y = 0.0 if way > 0.0 else PI
		world.add_child(w)
		w.anim.setup(body.get_node("esqueleto"), body.get_meta("j"), 7)
		w.anim.set_pose("correr" if speed > 2.6 else "andar", 0.01)
		w.anim.speed = speed
		var best := INF      # do punho; a mão tem uns 18 cm depois dele
		var crossed := -1.0
		var last := 0.0
		var shots := 0
		for i in 320:
			await get_tree().physics_frame
			w.position.z += way * speed / 60.0 if absf(w.position.z) < 4.0 else 0.0
			w.anim.update(1.0 / 60.0)
			if door._open < 0.6 and last <= door._open and crossed < 0.0:
				var handle: Vector3 = door._leaf_pivot.global_transform * Vector3(door.width - 0.14, 1.0, -0.09 * way)
				for bone in [HumanBuilder.MAO_E, HumanBuilder.MAO_D]:
					best = minf(best, (w.anim.sk.global_transform * w.anim.sk.get_bone_global_pose(bone).origin).distance_to(handle))
			last = door._open
			if crossed < 0.0 and w.position.z * way > -0.15:
				crossed = door._open
			if door._open > shots * 0.3 and shots < 4:
				shots += 1
				await _shot("porta_%d_%d_%d" % [speed, way, shots])
		print("porta a %.1f m/s: punho a %.0f mm da maçaneta, folha %.0f%% aberta ao passar" % [speed, best * 1000, crossed * 100])
		_check(speed > 2.6 or best < 0.21, "a mão não chegou na maçaneta (%.0f mm)" % [best * 1000])
		_check(crossed > 0.7, "passou com a porta %.0f%% aberta" % (crossed * 100))
		_check(door._open == 0.0, "a porta não fechou")
		_check(w.anim._touch_w <= 0.0, "a mão ficou presa na maçaneta")
		w.queue_free()
		await get_tree().physics_frame
	world.queue_free()


func _floor() -> void:
	g.crime.clear()
	var pl: Player = g.player
	var best: PhysProp
	for n: Node in get_tree().root.find_children("solto_*", "PhysProp", true, false):
		var p := n as PhysProp
		if p.pickable and p.mass <= pl.carry_limit() and p.size.y < 0.9 and (best == null or p.mass < best.mass):
			best = p
	_check(best != null, "nenhum objeto para pegar na cidade")
	if best == null:
		return
	var side := best.global_transform.basis.z.normalized()
	pl.global_position = best.global_position + side * 1.3 + Vector3(0, 0.05, 0)
	g.camera.set_target(pl)
	g.camera.zoom = 6.0
	for i in 30:
		await get_tree().physics_frame
	var rest := best.global_position
	pl._pick(best)
	var moved_at := -1
	var last := rest
	var jump := 0.0
	var frames := 0
	while pl._lift and frames < 240:
		await get_tree().physics_frame
		frames += 1
		if moved_at < 0 and best.global_position.distance_to(rest) > 0.01:
			moved_at = frames
		jump = maxf(jump, best.global_position.distance_to(last))
		last = best.global_position
		if frames % 15 == 0:
			await _shot("pegar_%03d" % frames)
			last = best.global_position
	for i in 30:
		await get_tree().physics_frame
		jump = maxf(jump, best.global_position.distance_to(last))
		last = best.global_position
	await _shot("pegar_fim")
	print("pegar %s: saiu do chão no quadro %d de %d, maior passo %.0f mm" % [best.obj_id, moved_at, frames, jump * 1000])
	_check(pl.carrying == best and pl._lift == null, "o objeto não ficou nas mãos")
	_check(moved_at > 20, "o objeto saiu do chão antes de as mãos chegarem")
	_check(jump < 0.2, "o objeto pulou %.2f m" % jump)
	pl._drop()
	_check(pl.carrying == null and not best.freeze, "o objeto não foi largado")
	# largar no meio do gesto não pode travar o jogador
	pl._pick(best)
	for i in 10:
		await get_tree().physics_frame
	pl._drop()
	for i in 10:
		await get_tree().physics_frame
	_check(pl._lift == null and pl.anim.pose != "pegar_chao", "largar no meio do gesto travou o jogador")
