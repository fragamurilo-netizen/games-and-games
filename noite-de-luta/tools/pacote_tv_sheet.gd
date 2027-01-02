extends SceneTree
## Folha dos pacotes de transmissão da Oficina: cada pacote pronto (ou cada opção de um campo) com todos os gráficos, um
## quadro por gráfico, no computador, no celular deitado e em pé.
## xvfb-run -a -s "-screen 0 2000x1700x24" godot --audio-driver Dummy --path . --script res://tools/pacote_tv_sheet.gd -- --out=/tmp/pacotes
##   [--so=sabado,arena] [--campo=placar: um quadro por opção, sobre o pacote de --so ou o do jogo] [--tela=pc,deitado,em_pe]
##   [--cenas=placar,nome] [--fundo=foto.png] [--t=segundos desde que a peça entrou] [--soltas: também um arquivo por gráfico]
const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
const SCENES := ["abre", "placar", "folego", "titulo", "nome", "nome_direita", "campeao", "numeros", "cartoes", "fim", "reprise", "luta", "vinheta", "fala"]
const FRAMES := {"pc": [Vector2(1600, 900), 0.34, 4], "deitado": [Vector2(1000, 450), 0.55, 4], "em_pe": [Vector2(600, 1298), 0.36, 7]}


class Board extends Control:
	var what := ""
	var back: Texture2D
	var t := 9.0
	var skin: TvSkin

	func _in(open_s: float) -> Vector2:
		return Vector2(clampf(t / open_s, 0.0, 1.0), 0.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		TvSkin.on_air = skin
		if back != null:
			var fill := maxf(w / back.get_width(), h / back.get_height())
			var box := back.get_size() * fill
			draw_texture_rect(back, Rect2((size - box) * 0.5, box), false)
		else:
			draw_rect(Rect2(0, 0, w, h), Color(0.50, 0.51, 0.52))
			draw_rect(Rect2(0, 0, w, h * 0.45), Color(0.09, 0.095, 0.11))
		var u := TV.unit(w, h)
		var accent := skin.house if skin.has_house else UfcTv.RED
		var d := {"a": "TOPURIA", "b": "HOLLOWAY", "r": 2, "rounds": 3, "clock": "3:07", "accent": accent, "na": "ESP", "nb": "USA", "dur": 300,
			"full": ["ILIA TOPURIA", "MAX HOLLOWAY"] if skin.capital else ["Ilia Topuria", "Max Holloway"], "ranks": ["C", "3"], "faces": [null, null]}
		if not skin.capital:
			d.merge({"a": "Topuria", "b": "Holloway"}, true)
		var say := func(s: String) -> String: return skin.say(s)
		match what:
			"abre":
				d.merge({"age": t if t < 9.0 else 2.4, "clock": "4:58"}, true)
				TV.score(self, w, h, d)
			"placar":
				TV.tag(self, w, h, Vector2.ZERO, accent, 1.0, TV.score(self, w, h, d))
				TV.Boards.seal(self, w, h, 1.0, null, String(skin.pick("canal", "")) if skin.pick("canal", "") != "" else "CAGEPULSE", false, Vector2.ZERO, TV.score(self, w, h, d, 0.0), skin, u)
			"folego":
				d.merge({"gas": [0.82, 0.31], "burst": [0.55, 0.9], "mine": 0, "age": 9.0})
				TV.score(self, w, h, d, 1.0, h > w)
			"titulo":
				d.merge({"title": true, "clock": "0:08", "r": 5, "rounds": 5, "a": say.call("Nurmagomedov"), "b": say.call("Du Plessis"), "na": "RUS", "nb": "RSA",
					"full": [say.call("Khabib Nurmagomedov"), say.call("Dricus Du Plessis")], "gas": [0.4, 0.18], "age": 3.0, "label": "ÚLTIMO ROUND"}, true)
				TV.score(self, w, h, d)
			"fim":
				TV.finish(self, w, h, 0, "Topuria", "Nocaute técnico", _in(0.85), 0.0, "R2  3:07")
			"nome":
				TV.lower(self, w, h, _in(0.62), TV.corner(1), say.call("Max Holloway"), "Estados Unidos   ·   26–8", false, 0.0, "#6", "USA")
			"nome_direita":
				TV.lower(self, w, h, _in(0.62), TV.corner(0), say.call("Joanne Wood-Calderwood"), "Escócia   ·   16–8   ·   34 anos", true, 0.0, "CAMPEÃ", "SCO")
			"campeao":
				TV.lower(self, w, h, _in(0.62), skin.gold, say.call("Ilia Topuria"), "Nocaute técnico   ·   R2  3:07", false, 0.0, "E O NOVO CAMPEÃO", "", skin.gold)
			"fala":
				TV.subtitle(self, w, h, "Tá tomando muito na cabeça. Mexe essa cabeça e encurta a distância!", "DUTRA", skin.gold, 1.0)
			"numeros":
				var stat := [{"g": 23, "a": 41, "h": 15, "c": 5, "p": 3, "kd": 1, "q": 1, "sub": 0}, {"g": 14, "a": 39, "h": 9, "c": 2, "p": 3, "kd": 0, "q": 0, "sub": 1}]
				TV.round_stats(self, w, h, ["Topuria", "Holloway"], TV.figures(stat, [{"ctrl": 72.0}, {"ctrl": 20.0}], false, skin.pick("numeros", [])), 1, _in(0.9), 0.0, ["ESP", "USA"])
			"cartoes":
				TV.cards(self, w, h, [["Sal Prado", 48, 47], ["Derek Couto", 47, 48], ["Ivo Reis", 49, 46]], [t, t - 0.10, t - 0.20], 0.0, 0.0, true)
			"reprise":
				TV.tag(self, w, h, Vector2.ZERO, accent, _in(0.4).x)
				TV.lower(self, w, h, _in(0.5), TV.corner(0), say.call("Ilia Topuria"), "Direto   ·   R2  3:07")
			"luta":
				TV.bout(self, w, h, _in(0.9), accent, "CAGEPULSE 12", "LUTA PRINCIPAL", "MEIO-MÉDIO   ·   5 ROUNDS")
			"vinheta":
				TV.Boards.sweep(self, w, h, clampf(t / 1.1, 0.0, 1.0) if t < 9.0 else 0.36, accent, null, "CagePulse", "MELHORES MOMENTOS", skin)


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.trim_prefix("--%s=" % k)
	return d


func _initialize() -> void:
	var out := _arg("out", "/tmp/pacotes")
	var only := _arg("so", "").split(",", false)
	var screens := _arg("tela", "").split(",", false)
	var scenes: Array = Array(_arg("cenas", ",".join(SCENES)).split(",", false))
	var at := _arg("t", "9").to_float()
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var back: Texture2D
	if _arg("fundo", "") != "":
		back = ImageTexture.create_from_image(Image.load_from_file(_arg("fundo", "")))
	var looks := []
	var base := {}
	for p: Array in TvPackage.presets():
		if only.is_empty() or p[0] in only:
			looks.append([p[0], TvPackage.clean(p[2])])
	var k := _arg("campo", "")
	if k != "":
		base = looks[0][1] if not only.is_empty() else {}
		looks = []
		for o: Array in DesignSpec.field(TvPackage.fields(), k).ops:
			var one := base.duplicate()
			one[k] = o[0]
			looks.append(["%s_%s" % [k, o[0]], one])
	for frame: String in FRAMES:
		if not screens.is_empty() and frame not in screens:
			continue
		var view: Vector2 = FRAMES[frame][0]
		var cell := Vector2i(view * float(FRAMES[frame][1]))
		var cols := mini(int(FRAMES[frame][2]), scenes.size())
		for look: Array in looks:
			var skin := TvSkin.of(look[1])
			if not skin.own:
				skin = TvSkin.of({"fundo": "#060608"})
			var boards: Array[SubViewport] = []
			for what: String in scenes:
				var vp := SubViewport.new()
				vp.size = Vector2i(view)
				vp.disable_3d = true
				vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				root.add_child(vp)
				var b := Board.new()
				b.what = what
				b.t = at
				b.skin = skin
				b.back = back
				b.size = view
				vp.add_child(b)
				boards.append(vp)
			await process_frame
			await RenderingServer.frame_post_draw
			var sheet := Image.create(cell.x * cols + 4 * (cols - 1), ceili(float(scenes.size()) / cols) * (cell.y + 4), false, Image.FORMAT_RGBA8)
			for i in boards.size():
				var img := boards[i].get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				img.resize(cell.x, cell.y, Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, cell), Vector2i((i % cols) * (cell.x + 4), (i / cols) * (cell.y + 4)))
				boards[i].queue_free()
				if "--soltas" in OS.get_cmdline_user_args():
					boards[i].get_texture().get_image().save_png("%s/%s_%s_%s.png" % [out, frame, look[0], scenes[i]])
			sheet.save_png("%s/%s_%s.png" % [out, frame, look[0]])
	print("PACOTES DE TV folha em ", out)
	quit()
