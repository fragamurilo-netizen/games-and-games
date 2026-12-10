extends SceneTree
## Guardas de cada escola (1.61.0): um lutador da mesma categoria em cada arte de base, parado na
## guarda dela, com o nome da arte embaixo. Serve para conferir se a postura lembra a arte (o
## boxeador de perfil, o tailandês alto e de frente, o karateca de lado e de base longa, o
## wrestler baixo...).
## xvfb-run -a -s "-screen 0 1900x1300x24" godot --path . --resolution 1800x1200 --script res://tools/guard_sheet.gd -- --out=/tmp/guardas.png [--fem]

const BASES := ["boxe", "muay_thai", "dutch_kb", "kickboxing", "karate", "kyokushin", "taekwondo", "capoeira",
	"wrestling", "greco", "judo", "sambo", "bjj", "sumo", "mma", "sanda"]

class Sheet extends Control:
	var rigs: Array = []
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 1800, 1200), Color("#8A8D93"))
		for row in 2:
			draw_rect(Rect2(0, 540.0 + row * 600.0, 1800, 60), Color("#C9C6BE"))
		for it: Array in rigs:
			(it[0] as Rig2D).draw(self, float(it[1]), float(it[2]), 46.0)
			draw_string(ThemeDB.fallback_font, Vector2(float(it[1]) - 100.0, float(it[2]) + 44.0), String(it[3]), HORIZONTAL_ALIGNMENT_CENTER, 200.0, 22, Color("#111111"))


func _initialize() -> void:
	var out := "/tmp/guardas.png"
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--fem":
			fem = true
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 21
	var sh := Sheet.new()
	sh.size = Vector2(1800, 1200)
	for i in BASES.size():
		var f := FighterGenerator.make(w, "F57" if fem else "M77", 72.0, 27, false, "BRA")
		f.base = String(BASES[i])
		f.base2 = ""
		f.southpaw = false
		var r := Rig2D.from_fighter(w, f, 1.0)
		sh.rigs.append([r, 120.0 + (i % 8) * 222.0, 545.0 + (i / 8) * 600.0, Styles.name(f.base)])
	root.add_child(sh)
	for i in 3:
		await process_frame
	root.get_texture().get_image().save_png(out)
	quit()
