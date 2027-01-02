extends SceneTree
## Folha da transmissão enxuta (EssentialTV): cada gráfico no seu lugar, no computador, no celular deitado e em pé.
## xvfb-run -a -s "-screen 0 2000x1500x24" godot --audio-driver Dummy --path . --script res://tools/tela_limpa_sheet.gd -- --out=/tmp/limpa [--w=1280 --h=720]
const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
const CASES := ["placar", "placar_folego", "placar_titulo", "placar_alto", "fim", "nome", "nome_direita", "fala", "numeros", "cartoes"]


class Board extends Control:
	var what := ""
	var back: Texture2D

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if back != null:
			draw_texture_rect(back, Rect2(Vector2.ZERO, size), false)
		else:
			draw_rect(Rect2(0, 0, w, h), Color(0.42, 0.44, 0.46))
			draw_rect(Rect2(0, 0, w, h * 0.45), Color(0.06, 0.065, 0.08))
		var d := {"a": "Topuria", "b": "Holloway", "r": 2, "clock": "3:07", "accent": UfcTv.RED}
		match what:
			"placar":
				TV.score(self, w, h, d)
			"placar_folego":
				d.merge({"gas": [0.82, 0.31], "burst": [0.55, 0.9], "mine": 0})
				TV.score(self, w, h, d)
			"placar_titulo":
				d.merge({"title": true, "clock": "0:08", "r": 5, "a": "Nurmagomedov", "b": "Du Plessis", "gas": [0.4, 0.18]})
				TV.score(self, w, h, d)
			"placar_alto":
				d.merge({"gas": [0.82, 0.61], "burst": [0.55, 0.9], "mine": 1})
				TV.score(self, w, h, d, 1.0, true)
			"fim":
				TV.finish(self, w, h, 0, "Topuria", "Nocaute técnico", 1.0)
			"nome":
				TV.lower(self, w, h, 1.0, TV.corner(0), "ILIA TOPURIA", "17–0   ·   Espanha", false, 0.0, "CAMPEÃO")
				TV.subtitle(self, w, h, "No canto vermelho... o atual campeão... de Alicante, Espanha...", "", TV.GOLD, 1.0, 118.0 * TV.unit(w, h))
			"nome_direita":
				TV.lower(self, w, h, 1.0, TV.corner(1), "MAX HOLLOWAY", "26–8   ·   Estados Unidos", true, 0.0, "#6")
			"fala":
				TV.subtitle(self, w, h, "Tá tomando muito na cabeça. Mexe essa cabeça e encurta a distância!", "DUTRA", TV.GOLD, 1.0)
			"numeros":
				TV.round_stats(self, w, h, ["Topuria", "Holloway"], [["GOLPES", "23", "14", 23, 14], ["QUEDAS", "1", "0", 1, 0], ["CONTROLE", "1:12", "0:20", 72.0, 20.0]], 1, 1.0)
			"cartoes":
				TV.cards(self, w, h, [["Sal D'Amato", 48, 47], ["Derek Cleary", 47, 48], ["Chris Lee", 49, 46]], 3, 1.0)


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	var out := _arg("out", "/tmp/limpa")
	OS.low_processor_usage_mode = false
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await process_frame
	var back: Texture2D
	if _arg("fundo", "") != "":
		var img := Image.load_from_file(_arg("fundo", ""))
		if img != null:
			back = ImageTexture.create_from_image(img)
	for frame: Array in [["pc", Vector2(1280, 720)], ["deitado", Vector2(1000, 450)], ["em_pe", Vector2(600, 1233)], ["mini", Vector2(360, 260)]]:
		for what: String in CASES:
			var vp := SubViewport.new()
			vp.size = Vector2i(frame[1])
			vp.disable_3d = true
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var b := Board.new()
			b.what = what
			b.back = back
			b.size = frame[1]
			vp.add_child(b)
			await process_frame
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, frame[0], what])
			vp.queue_free()
	print("TELA LIMPA folha em ", out)
	quit()
