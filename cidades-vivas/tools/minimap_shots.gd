extends Node
## Fotos do minimapa em lugares diferentes (fatia de Porto Aurora, bairro do mapa grande, mata,
## estrada), a pé e dirigindo. Sem --out só confere que o minimapa desenha sem erro.
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=minimap_shots --out=/tmp/mm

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
	await _frames(4)
	if _out == "" or DisplayServer.get_name() == "headless":
		return
	var hud: Hud = g.hud
	hud.map_view.get_texture().get_image().save_png("%s/%s_mini.png" % [_out, nm])
	get_viewport().get_texture().get_image().save_png("%s/%s_tela.png" % [_out, nm])
	print("foto: ", nm)


func _go(p: Vector3) -> void:
	var pl: Player = g.player
	var cv: CostaVerde = g.costa
	if cv:
		cv.preload_around(p, 1)
		p.y = cv.ground_height(p.x, p.z)
	pl.global_position = p + Vector3(0, 1.0, 0)
	g.camera.set_target(pl)
	await _frames(90)


func _district(nome: String) -> Vector3:
	var cv: CostaVerde = g.costa
	for d: Dictionary in cv.data.meta.get("bairros", []):
		if String(d["nome"]) == nome:
			var c: Array = d["c"]
			return Vector3(float(c[0]), 0, float(c[1]))
	return Vector3.INF


func _run() -> void:
	g = load("res://scripts/game_root.gd").new()
	g.name = "Jogo"
	add_child(g)
	await _frames(60)
	await _shot("01_porto_aurora")
	var cv: CostaVerde = g.costa
	if cv == null:
		printerr("ERROR: sem mapa grande")
		get_tree().quit(1)
		return
	for nm in ["Canto do Forte"]:
		var p := _district(nm)
		if p != Vector3.INF:
			await _go(p)
			await _shot("02_" + nm.to_snake_case())
	# um bairro de outra cidade e um ponto de mata
	var others: Array = cv.data.meta.get("bairros", [])
	if others.size() > 40:
		var c: Array = (others[40] as Dictionary)["c"]
		await _go(Vector3(float(c[0]), 0, float(c[1])))
		await _shot("03_bairro_" + String((others[40] as Dictionary)["nome"]).to_snake_case())
	var d := cv.data
	for i in 400:
		var x := d.x0 + d.w * d.res * (0.3 + 0.4 * fmod(i * 0.618, 1.0))
		var z := d.z0 + d.h * d.res * (0.3 + 0.4 * fmod(i * 0.382, 1.0))
		if d.biome_at(x, z) == WorldData.MATA and d.biome_at(x + 60.0, z) == WorldData.MATA:
			await _go(Vector3(x, 0, z))
			await _shot("04_mata")
			break
	# procurado: a borda pisca
	g.crime.wanted = 2
	await _frames(10)
	await _shot("05_procurado")
	g.crime.wanted = 0
	get_tree().quit()
