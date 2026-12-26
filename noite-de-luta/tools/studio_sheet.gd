extends SceneTree
## Ficha 3D do editor: frente, perfil, costas e rosto do mesmo atleta.
## xvfb-run -a godot --path . --resolution 1200x700 --script res://tools/studio_sheet.gd -- --out=X.png [--seed=5] [--div=M77] [--cabelo=22,240,241] (só a cabeça)
const Preview := preload("res://scripts/ui/components/fit_preview_3d.gd")


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	AppSettings.fight_quality = 2
	var w := GameWorld.new()
	w.rng.seed = int(_arg("seed", "5"))
	var x := 0
	var cuts := _arg("cabelo", "")
	for cut in cuts.split(",", false):
		var f := FighterGenerator.make(w, _arg("div", "F57"), 74.0, 0, false, "BRA")
		for angle: float in [0.5, PI * 0.72]:
			var p := Preview.new()
			root.add_child(p)
			p.setup(w, f, {"hs": int(cut)}, 420, angle, true)
			p.position = Vector2((x % 4) * 424, x / 4 * 424)
			p.size = Vector2(420, 420)
			x += 1
	for div in ("" if cuts != "" else _arg("div", "M77,F57")).split(",", false):
		var f := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
		for pick: Array in [[0.22, false], [PI * 0.5, false], [PI, false], [0.0, true]]:
			var p := Preview.new()
			root.add_child(p)
			p.setup(w, f, {}, 420, pick[0], pick[1])
			p.position = Vector2((x % 4) * 424, x / 4 * 424)
			p.size = Vector2(420, 420)
			x += 1
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_png(_arg("out", "/tmp/studio.png"))
	print("ok")
	quit()
