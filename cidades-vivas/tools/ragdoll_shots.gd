extends Node
## Fotos do ragdoll e do pegar/arremessar na partida de verdade.
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=ragdoll_shots --out=/tmp/ragdoll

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
	g = load("res://scripts/game_root.gd").new()
	add_child(g)
	var pl: Player = g.player
	await _frames(30)
	# alguém adulto na rua, perto do jogador
	var target: NpcBody = null
	for i in 60:
		for nb: NpcBody in g.npcs.bodies.values():
			if nb.person.is_adult() and nb.person.alive() and nb.person.bid < 0:
				target = nb
				break
		if target:
			break
		await _frames(5)
	if target == null:
		print("ninguém na rua")
		get_tree().quit(1)
		return
	var spot: PhysProp = _find_prop(g, "lixeira")
	var base := spot.global_position + Vector3(3.0, 0.1, 0.0) if spot else target.global_position
	pl.global_position = base + Vector3(-2.0, 0.0, -2.0)
	target.person.pos = base
	target.person.state = Person.IDLE
	target.person.path = PackedVector3Array()
	target.person.act_until = Clock.minutes + 30.0
	g.camera.zoom = 7.0
	g.camera.set_target(pl)
	await _frames(30)
	await _shot("01_antes")
	# empurrão forte (como um carro devagar)
	var dir := (target.global_position - pl.global_position).normalized()
	dir.y = 0.0
	target.knock_down(dir * 160.0 + Vector3.UP * 60.0)
	target.sim.fall_down(target.person, 4.0)
	await _frames(12)
	await _shot("02_caindo")
	await _frames(30)
	await _shot("03_no_chao")
	await _frames(150)
	await _shot("04_levantou")
	# pegar uma lixeira e arremessar
	var bin: PhysProp = _find_prop(g, "lixeira")
	if bin:
		pl.global_position = bin.global_position + Vector3(0, 0.1, -1.0)
		pl.rotation.y = 0.0
		g.camera.set_target(pl)
		await _frames(20)
		pl._pick(bin)
		await _frames(20)
		await _shot("05_segurando")
		pl.aim_point = pl.global_position + Vector3(0, 0, 8)
		pl._throw()
		await _frames(14)
		await _shot("06_arremesso")
	get_tree().quit(0)


func _find_prop(n: Node, obj: String) -> PhysProp:
	if n is PhysProp and (n as PhysProp).obj_id == obj:
		return n
	for c in n.get_children():
		var r := _find_prop(c, obj)
		if r:
			return r
	return null
