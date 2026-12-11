extends Node
## Os mesmos lutadores nos tamanhos em que o jogo mostra o retrato (linha de lista, cartão, ficha)
## e no recorte do topo da ficha, lado a lado, para conferir que o enquadramento é um só em todos
## os tamanhos (1.75). Também mede quanto o retrato leva para aparecer com o disco vazio.
## XDG_DATA_HOME=/tmp/vazio xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --resolution 820x1640 \
##   --script res://tools/design_shots.gd -- --runner=retrato_sizes_runner --out=DIR --in=SAVE.json

var out_dir := "user://shots"
var prefix := ""
const SIZES := [52, 72, 112, 160]
const CUT := 300


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _pick(w: GameWorld) -> Array:
	# Dois homens (leve e pesado), duas mulheres e um campeão, sempre os mesmos para o mesmo save.
	var men: Array = []
	var women: Array = []
	var champ: Fighter = null
	for f: Fighter in w.fighters.values():
		if not f.is_pro() or f.retired:
			continue
		if w.rank_of(f) == 0 and champ == null and not f.is_female():
			champ = f
		elif f.is_female():
			women.append(f)
		else:
			men.append(f)
	men.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	women.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id)
	var light: Fighter = null
	var heavy: Fighter = null
	for f: Fighter in men:
		var kg := float(DataDB.division(f.division).get("limit_kg", 70.0))
		if light == null and kg <= 62.0:
			light = f
		if heavy == null and kg >= 100.0:
			heavy = f
	var out: Array = []
	for f in [light, heavy, champ, women[0] if women.size() > 0 else null, women[7] if women.size() > 7 else null]:
		if f != null:
			out.append(f)
	return out


func _run() -> void:
	var in_path := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="):
			in_path = a.substr(5)
	var raw := FileAccess.get_file_as_string(in_path)
	if raw.find("\n") > 0 and raw.find("\n") < 400:
		raw = raw.substr(raw.find("\n") + 1)
	var w := GameWorld.from_dict(JSON.parse_string(raw))
	GameManager.world = w
	# Um pixel da imagem por pixel lógico (sem a escala da tela do celular).
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _frames(4)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(root)
	var bg := ColorRect.new()
	bg.color = UIColors.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var y := 12.0
	var t0 := Time.get_ticks_msec()
	var all: Array = []
	for f: Fighter in _pick(w):
		var x := 12.0
		for px: int in SIZES:
			var p := FightKit.portrait(w, f, px)
			p.position = Vector2(x, y + (CUT - px) * 0.5)
			p.size = Vector2(px, px)
			root.add_child(p)
			all.append(p)
			x += px + 16
		var ink := ColorRect.new()
		ink.color = UIColors.INK
		ink.position = Vector2(x, y)
		ink.size = Vector2(CUT + 40, CUT)
		root.add_child(ink)
		var cut := FightKit.cutout(w, f, CUT, false, 1.1)
		cut.position = Vector2(x + 20, y)
		cut.size = Vector2(CUT, CUT)
		root.add_child(cut)
		all.append(cut)
		var nm := Label.new()
		nm.text = "%s · %s" % [f.short_name(), Matchmaker.division_short(f.division)]
		nm.position = Vector2(12, y + CUT - 22)
		nm.add_theme_color_override(&"font_color", Color("#555555"))
		root.add_child(nm)
		y += CUT + 12
	var guard := 0
	while Portraits.pending() > 0 and guard < 3000:
		await get_tree().process_frame
		guard += 1
	print("[medida] %d retratos prontos em %d ms" % [all.size(), Time.get_ticks_msec() - t0])
	await _frames(20)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%stamanhos.png" % [out_dir, prefix])
	print("[tela] tamanhos")
	get_tree().quit()
