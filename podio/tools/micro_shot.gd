extends Node
## Foto de perto dos microdetalhes de cenário num estúdio: bash tools/run.sh --foto micro_shot --o=grama
## --o=grama (gramado, linhas, desgaste e grama alta), cesta, traves, torcida. Sai em /tmp/micro_<o>.jpg
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var what := str(a.get("o", "grama"))
	var w := Node3D.new()
	add_child(w)
	Sport.draw_anim = true
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 45
	match what:
		"grama":
			Stage.sky(w, "dia", 30.0)
			Stage.ground(w, "mato", Vector2(200, 200), Vector3(0, -0.02, 0), {"alt": 0.14})
			Stage.ground(w, "grama", Vector2(24, 30), Vector3.ZERO, {"gasto": [Vector4(3, -4, 3, 2.5)]})
			Stage.patch(w, "terra", PackedVector2Array([Vector2(-6, -8), Vector2(-3, -8), Vector2(-3, -3), Vector2(-6, -3)]), 0.012)
			Stage.lines(w, [["l", -8.0, -2.0, 8.0, -2.0], ["c", 0.0, -2.0, 3.0, 0.0, 360.0]], 0.10, Color.WHITE, 0.014)
			var b := Build.new()
			b.color(Color("#f4f4f4"), 0.5)
			b.ball(Vector3(0.6, 0.11, -0.6), 0.11, 16)
			b.color(Color("#d8202c"), 0.5)
			b.box(Vector3(-1.2, 0.15, -1.5), Vector3(0.3, 0.3, 0.3))
			w.add_child(b.node())
			cam.position = Vector3(float(a.get("x", 0.0)), float(a.get("h", 0.9)), float(a.get("z", 3.2)))
			cam.look_at(Vector3(float(a.get("x", 0.0)) * 0.5, 0.0, -3.0))
	for i in 14:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/micro_%s%s.jpg" % [what, str(a.get("n", ""))], 0.9)
	OS.kill(OS.get_process_id())
