extends Node
## Fotos do desenho das ruas no mapa (M) e no minimapa em vários pontos da cidade, para achar
## trechos quebrados (vias cortadas, cruzamentos abertos, emendas entre células).
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=map_roads_shots --out=/tmp/ruas [--zoom=1.6]

var _out := ""
var _zoom := 1.6
var _only := ""
var g: Node


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--zoom="):
			_zoom = float(a.substr(7))
		elif a.begins_with("--so="):
			_only = a.substr(5)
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


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(30)
	var cv: CostaVerde = g.costa
	var sm: StateMap = g.state_map
	if cv == null or sm == null:
		printerr("ERROR: sem mapa")
		get_tree().quit(1)
		return
	var spots: Array = []
	var p: Vector3 = g.player.global_position
	spots.append(["jogador", Vector2(p.x, p.z)])
	# a cidade inicial (montada à mão) e a emenda dela com o mapa do estado
	var nav: Nav = g.nav
	spots.append(["inicio", nav.origin + Vector2(nav.size) * 0.5])
	for d: Dictionary in cv.data.meta.get("bairros", []):
		var c: Array = d["c"]
		var at := Vector2(float(c[0]), float(c[1]))
		if absf(at.x) < 6000.0 and absf(at.y + 2000.0) < 6000.0:
			spots.append([String(d["nome"]), at])
	spots = spots.slice(0, 13)
	if _only != "":
		spots = spots.filter(func(sp: Array) -> bool: return String(sp[0]).to_snake_case() in _only.split(","))
	sm.open()
	for s: Array in spots:
		sm.zoom = _zoom
		sm.center = s[1]
		sm._hover_place = {}
		sm.queue_redraw()
		# as células do mapa montam algumas por quadro
		await _frames(60)
		await _shot("m_" + String(s[0]).to_snake_case())
	sm.close()
	print("fotos das ruas ok")
	get_tree().quit()
