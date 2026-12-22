extends Node
## Ícones de lugares (MapPlaces) no minimapa e no mapa (M): confere que saem dos prédios do
## jogo, que o "➜ mais perto" traça o GPS com o nome do lugar, que a legenda esconde uma
## categoria e que o horário diz aberto/fechado. Com --out tira fotos.
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=map_icons_test --out=/tmp/icones

var _out := ""
var g: Node
var _fails := 0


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


func _fail(m: String) -> void:
	printerr("ERROR: " + m)
	_fails += 1


func _shot(nm: String, mini := false) -> void:
	await _frames(4)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	if mini:
		(g.hud as Hud).map_view.get_texture().get_image().save_png("%s/%s_mini.png" % [_out, nm])
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
	print("foto: ", nm)


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(30)
	MapPlaces.shared = null
	var mp := MapPlaces.of(g)
	print("lugares: %d (pronto=%s)" % [mp.places.size(), mp._built])
	var line := ""
	for c: Dictionary in mp.cats:
		line += "%s %d  " % [c["id"], mp.count(String(c["id"]))]
	print(line)
	for need in ["saude", "policia", "mercado", "escola"]:
		if mp.count(need) == 0:
			_fail("nenhum lugar de " + need)
	# horário: padaria do centro abre de manhã e fecha de madrugada
	var pad := mp.nearest("padaria", g.player.global_position, false)
	if not pad.is_empty():
		print("padaria: %s · %s" % [pad["nome"], mp.status(pad)])
	# minimapa perto de um lugar com nome embaixo
	var pl: Player = g.player
	var merc := mp.nearest("mercado", pl.global_position, false)
	if not merc.is_empty():
		var at: Vector2 = merc["pos"]
		pl.global_position = Vector3(at.x, float(merc["y"]) + 0.5, at.y + 6.0)
		g.camera.set_target(pl)
		await _frames(60)
		await _shot("01_minimapa", true)
	# mapa M: legenda, ➜ mais perto, cartão do lugar
	var sm: StateMap = g.state_map
	if sm:
		sm.open()
		sm.zoom = 0.7
		var p := pl.global_position
		sm.center = Vector2(p.x, p.z)
		await _frames(6)
		sm.nearest_of("saude")
		await _frames(6)
		var hud: Hud = g.hud
		if not hud.waypoint.is_finite() or hud.waypoint_name == "":
			_fail("➜ mais perto não marcou o GPS com o nome")
		else:
			print("GPS até: %s" % hud.waypoint_name)
		await _frames(30)
		await _shot("02_mapa_rota_saude")
		sm.zoom = 0.9
		sm.center = Vector2(p.x, p.z)
		sm.queue_redraw()
		await _frames(6)
		if not sm._drawn_places.is_empty():
			var e: Array = sm._drawn_places[0]
			sm._mouse = e[0]
			sm._hover_place = e[1]
			sm.queue_redraw()
			await _frames(4)
			print("cartão: %s · %s" % [e[1]["nome"], mp.status(e[1])])
		else:
			_fail("mapa M sem ícones perto do jogador")
		await _shot("03_mapa_cartao")
		var before := sm._drawn_places.size()
		sm._toggle_cat("onibus")
		sm._toggle_cat("loja")
		await _frames(4)
		print("ícones no mapa: %d → %d sem ônibus e lojas" % [before, sm._drawn_places.size()])
		for e: Array in sm._drawn_places:
			if e[1]["cat"] in ["onibus", "loja"]:
				_fail("legenda não escondeu a categoria")
				break
		sm._toggle_cat("onibus")
		sm._toggle_cat("loja")
		sm.close()
	print("ícones do mapa ok" if _fails == 0 else "%d falha(s)" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)
