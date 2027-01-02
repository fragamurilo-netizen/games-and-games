extends SceneTree
## Folha da transmissão enxuta (EssentialTV): cada gráfico no seu lugar, no computador, no celular deitado e em pé.
## xvfb-run -a -s "-screen 0 2000x1700x24" godot --audio-driver Dummy --path . --script res://tools/tela_limpa_sheet.gd -- --out=/tmp/limpa
##   [--fundo=pasta com vivo.png, entrada.png, canto.png, replay.png, papeleta.png, ring.png] [--so=placar,nome] [--tela=pc,em_pe]
##   [--abre: a mesma peça em seis instantes da abertura, lado a lado na pasta `abre`]
const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
## Peça e a cena que fica atrás dela.
const CASES := {"placar": "vivo", "placar_abre": "vivo", "placar_folego": "vivo", "placar_titulo": "vivo", "placar_alto": "vivo", "fim": "replay", "nome": "entrada",
	"nome_direita": "ring", "campeao": "papeleta", "fala": "canto", "numeros": "canto", "cartoes": "papeleta", "cartoes_div": "papeleta", "reprise": "replay", "luta": "ring",
	"vinheta": "vivo"}
const FRAMES := {"pc": Vector2(1600, 900), "deitado": Vector2(1000, 450), "em_pe": Vector2(600, 1298), "mini": Vector2(360, 260)}


class Board extends Control:
	var what := ""
	var back: Texture2D
	## Segundos desde que a peça entrou no ar.
	var t := 9.0

	func _in(open_s: float) -> Vector2:
		return Vector2(clampf(t / open_s, 0.0, 1.0), 0.0)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if back != null:
			var fill := maxf(w / back.get_width(), h / back.get_height())
			var box := back.get_size() * fill
			draw_texture_rect(back, Rect2((size - box) * 0.5, box), false)
		else:
			draw_rect(Rect2(0, 0, w, h), Color(0.42, 0.44, 0.46))
			draw_rect(Rect2(0, 0, w, h * 0.45), Color(0.06, 0.065, 0.08))
		var d := {"a": "Topuria", "b": "Holloway", "r": 2, "rounds": 3, "clock": "3:07", "tags": ["C", "6"], "kits": [Color("#15161A"), Color("#C2203A")],
			"line": "Luta principal peso-leve", "mark": OrgMarks.ufc(true) if OrgMarks.ufc(true) != null else OrgEmblems.texture("vanta", 96, Color.WHITE, Color.BLACK, true)}
		match what:
			"placar":
				TV.score(self, w, h, d)
			"placar_abre":
				d.merge({"age": t if t < 9.0 else 2.4, "clock": "4:58"}, true)
				TV.score(self, w, h, d)
			"placar_folego":
				d.merge({"gas": [0.82, 0.31], "burst": [0.55, 0.9], "mine": 0, "tags": ["11", ""], "kits": [Color("#E9B52C"), Color("#1B6B3A")], "line": "Peso-leve"}, true)
				TV.score(self, w, h, d)
			"placar_titulo":
				d.merge({"title": true, "clock": "0:08", "r": 5, "rounds": 5, "a": "Nurmagomedov", "b": "Du Plessis", "gas": [0.4, 0.18], "line": "Cinturão peso-leve"}, true)
				TV.score(self, w, h, d)
			"placar_alto":
				d.merge({"gas": [0.82, 0.61], "burst": [0.55, 0.9], "mine": 1, "age": 2.4, "label": "ÚLTIMO ROUND"})
				TV.score(self, w, h, d, 1.0, true)
			"fim":
				TV.finish(self, w, h, 0, "Topuria", "Nocaute técnico", _in(0.85), 0.0, "R2  3:07")
			"nome":
				TV.lower(self, w, h, _in(0.62), TV.corner(1), "MAX HOLLOWAY", "Estados Unidos   ·   26–8", false, 0.0, "#6", "USA")
			"nome_direita":
				TV.lower(self, w, h, _in(0.62), TV.corner(1), "JOANNE WOOD-CALDERWOOD", "Escócia   ·   16–8", true, 0.0, "CAMPEÃ", "SCO")
			"campeao":
				TV.lower(self, w, h, _in(0.62), TV.GOLD, "ILIA TOPURIA", "Nocaute técnico   ·   R2  3:07", false, 0.0, "E O NOVO CAMPEÃO", "", TV.GOLD)
			"fala":
				TV.subtitle(self, w, h, "Tá tomando muito na cabeça. Mexe essa cabeça e encurta a distância!", "DUTRA", TV.GOLD, 1.0)
			"numeros":
				TV.round_stats(self, w, h, ["Topuria", "Holloway"], [["GOLPES", "23", "14", 23, 14], ["QUEDAS", "1", "0", 1, 0], ["CONTROLE", "1:12", "0:20", 72.0, 20.0]], 1, _in(0.9), 0.0, [Color("#15161A"), Color("#C2203A")], minf(t, 2.0))
			"cartoes":
				TV.cards(self, w, h, [["Sal Prado", 48, 47], ["Derek Couto", 48, 47], ["Ivo Reis", 49, 46]], [t, t - 0.10, t - 0.20], 0.0)
			"cartoes_div":
				TV.cards(self, w, h, [["Sal Prado", 48, 47], ["Derek Couto", 47, 48], ["Ivo Reis", 49, 46]], [t, t - 0.10, t - 0.20], 0.0, 0.0, true)
			"reprise":
				TV.tag(self, w, h, Vector2.ZERO, UfcTv.RED, _in(0.4).x)
				TV.lower(self, w, h, _in(0.5), TV.corner(0), "ILIA TOPURIA", "Direto   ·   R2  3:07")
			"luta":
				TV.bout(self, w, h, _in(0.9), UfcTv.RED, "CAGEPULSE 12", "LUTA PRINCIPAL", "MEIO-MÉDIO   ·   5 ROUNDS")
			"vinheta":
				TV.sweep(self, w, h, clampf(t / 1.1, 0.0, 1.0) if t < 9.0 else 0.5, UfcTv.RED, null, "CagePulse", "MELHORES MOMENTOS")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var out := _arg("out", "/tmp/limpa")
	var only := _arg("so", "").split(",", false)
	var screens := _arg("tela", "").split(",", false)
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var backs := {}
	for place: String in CASES.values():
		var path := "%s/%s.png" % [_arg("fundo", "/nada"), place]
		if not backs.has(place) and FileAccess.file_exists(path):
			backs[place] = ImageTexture.create_from_image(Image.load_from_file(path))
	var times: Array = [9.0]
	if "--abre" in OS.get_cmdline_user_args():
		times = [0.12, 0.25, 0.40, 0.60, 0.85, 1.20]
	for frame: String in FRAMES:
		if not screens.is_empty() and frame not in screens:
			continue
		for what: String in CASES:
			if not only.is_empty() and what not in only:
				continue
			for t: float in times:
				var vp := SubViewport.new()
				vp.size = Vector2i(FRAMES[frame])
				vp.disable_3d = true
				vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
				root.add_child(vp)
				var b := Board.new()
				b.what = what
				b.t = t
				b.back = backs.get(CASES[what])
				b.size = FRAMES[frame]
				vp.add_child(b)
				await process_frame
				await RenderingServer.frame_post_draw
				vp.get_texture().get_image().save_png("%s/%s_%s%s.png" % [out, frame, what, "" if times.size() == 1 else "_%03d" % roundi(t * 100.0)])
				vp.queue_free()
	print("TELA LIMPA folha em ", out)
	quit()
