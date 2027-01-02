extends Node
## O cinturão no ombro do campeão, nos enquadramentos que o jogo usa: ficha, quadro, recorte e listas.
##   --resolution 1500x900 --runner=cinturoes_retratos_runner --out=DIR [--loja] [--nome=arquivo]

var out_dir := "user://cinturoes"
var w: GameWorld
var champs: Array[Fighter] = []


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var mirror := "--loja" in OS.get_cmdline_user_args()
	var file := "retratos_loja" if mirror else "retratos"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nome="):
			file = a.substr(7)
	AppSettings.real_ufc = not mirror
	RealWorld.pending = true
	MirrorWorld.pending = mirror
	w = Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	for f: Fighter in w.fighters.values():
		if w.rank_of(f) == 0 and champs.size() < 6:
			champs.append(f)
	print("campeões: ", ", ".join(champs.map(func(f: Fighter) -> String: return f.display_name())))
	var bg := ColorRect.new()
	bg.color = Color("#1B1D22")
	bg.size = Vector2(get_window().size)
	add_child(bg)
	var x := 12.0
	for i in mini(4, champs.size()):
		var v := FightKit.cutout(w, champs[i], 360)
		v.bust = true
		v.flip = i % 2 == 1
		v.set_profile_belt()
		_put(v, x, 16, 360)
		x += 372.0
	x = 12.0
	for i in mini(3, champs.size()):
		_put(FightKit.portrait(w, champs[i], 232), x, 396, 232)
		x += 244.0
	for i in mini(3, champs.size()):
		_put(FightKit.cutout(w, champs[i], 232, i == 1, 1.12), x, 396, 232)
		x += 244.0
	x = 12.0
	for f: Fighter in champs:
		for px: int in [56, 84, 104]:
			if x + px < 1490.0:
				_put(FightKit.portrait(w, f, px), x, 650, px)
				x += px + 8.0
	for i in 400:
		await get_tree().process_frame
		if i > 60 and Portraits.pending() == 0:
			break
	for i in 40:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file + ".png"))
	print("ok")
	get_tree().quit()


func _put(v: Control, x: float, y: float, px: float) -> void:
	v.position = Vector2(x, y)
	v.size = Vector2(px, px)
	add_child(v)
