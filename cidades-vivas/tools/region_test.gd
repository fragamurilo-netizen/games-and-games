extends Node
## Confere a vida no mapa gerado: começa a partida, mede moradores e carros em volta do jogador,
## avança o relógio por um dia e (com --out e tela) tira fotos da rua.
##   godot --headless --path . -- --tool=region_test
##   xvfb-run godot --path . --rendering-driver vulkan -- --tool=region_test --out=/tmp/regiao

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
	await _frames(3)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _report(tag: String) -> void:
	var r: RegionSim = g.region
	var walking := 0
	var outside := 0
	for p: Person in r.people:
		if p.state == Person.WALK:
			walking += 1
		if p.state != Person.AWAY:
			outside += 1
	var mine := 0
	for id in g.npcs.bodies:
		if int(id) >= RegionSim.ID0:
			mine += 1
	print("%s %s: %d moradores ativos (%d na rua, %d andando), %d corpos, %d carros, grafo %d nós / %.1f km de via de carro, %.2f ms por quadro" % [
		tag, Clock.hhmm(), r.people.size(), outside, walking, mine, g.region_traffic.cars.size(),
		r.graph.pos.size() if r.graph else 0, (r.graph.car_len / 1000.0) if r.graph else 0.0, r.cost_ms])


func _run() -> void:
	var t0 := Time.get_ticks_msec()
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	print("partida montada em %d ms; jogador em %s (%s)" % [Time.get_ticks_msec() - t0, g.player.global_position, g.place_name(g.player.global_position) if g.has_method("place_name") else ""])
	if g.region == null:
		print("FALHA: sem RegionSim")
		get_tree().quit(1)
		return
	await _frames(60)
	_report("início")
	g.camera.zoom = 40.0
	await _frames(30)
	await _shot("01_inicio")
	# dá uma volta pelo dia
	for h in [8, 12, 18, 21]:
		Clock.advance(maxf((h * 60.0) - Clock.minute_of_day(), 0.0))
		await _frames(120)
		_report("hora")
	g.camera.zoom = 24.0
	await _frames(40)
	await _shot("02_noite")
	# o dossiê de um morador e uma agressão (adulto)
	var target: Person = null
	for p: Person in g.region.people:
		if p.state != Person.AWAY and p.is_adult():
			target = p
			break
	if target:
		g.hud.show_person(target)
		await _frames(2)
		print("dossiê: %s, %d anos, %s, mora em %s" % [target.full_name(), target.age, target.job, target.get_meta("endereco", "?")])
		g.region.hurt(target, 30.0, target.pos + Vector3(1, 0, 0))
		await _frames(30)
		print("depois da agressão: %s (%s)" % [target.label, "fugindo" if target.state == Person.FLEE else str(target.state)])
		g.hud.show_person(null)
	# vai para longe e volta (troca de células e de grafo)
	g.player.global_position += Vector3(600, 0, 0)
	await _frames(90)
	_report("longe")
	print("ok em %d ms" % (Time.get_ticks_msec() - t0))
	get_tree().quit(0)
