extends Node
## Fotos rápidas da vegetação, sem prova nem atleta: bash tools/run.sh --foto arvore_shot --out=/tmp/arv [--ceu=tarde]
## Saem _0 (coqueiros), _1 (árvores), _2 (pinheiros), _3 (arbustos e capim) e _4 (bosque ao longe).
func _ready() -> void:
	var a := {"out": "/tmp/arv", "ceu": "dia"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	Sport.draw_anim = true
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, str(a["ceu"]), 40.0)
	Stage.ground(w, "mato", Vector2(400, 400))
	Stage.trees(w, [Vector3(-9, 0, 0), Vector3(-3, 0, -3), Vector3(3, 0, 1), Vector3(9, 0, -2), Vector3(14, 0, -8), Vector3(-14, 0, -7), Vector3(0, 0, -12), Vector3(6, 0, -14), Vector3(-7, 0, -16)], "palmeira", 3)
	var k := 0
	for q: Array in [["arvore", 60.0], ["pinheiro", 120.0]]:
		var p: Array = []
		for i in 12:
			p.append(Vector3(q[1] + (i % 4) * 8.0 - 12.0, 0, -(i / 4) * 10.0))
		Stage.trees(w, p, q[0], 4)
	var ab: Array = []
	var cp: Array = []
	for i in 9:
		ab.append(Vector3(-60 + (i % 3) * 2.4, 0, -(i / 3) * 2.0))
	for i in 40:
		cp.append(Vector3(-57 + (i * 37 % 100) * 0.10, 0, 1.0 - (i * 53 % 100) * 0.05))
	Stage.trees(w, ab, "arbusto", 2)
	Stage.trees(w, cp, "capim", 2)
	var c := Camera3D.new()
	add_child(c)
	c.make_current()
	for v: Array in [[Vector3(0, 3, 19), Vector3(0, 6.0, 0), 55.0], [Vector3(60, 2.4, 20), Vector3(60, 4.2, 0), 55.0], [Vector3(120, 2.4, 20), Vector3(120, 4.6, 0), 55.0], [Vector3(-55, 1.3, 6), Vector3(-55, 0.4, 0), 50.0], [Vector3(60, 9, 95), Vector3(60, 5, 0), 40.0]]:
		c.global_position = v[0]
		c.look_at(v[1])
		c.fov = v[2]
		for i in 4:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [a["out"], k], 0.92)
		k += 1
	print("OK ", k)
	OS.kill(OS.get_process_id())
