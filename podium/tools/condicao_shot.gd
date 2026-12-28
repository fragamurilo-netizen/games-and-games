extends Node
## Lesão, pressão e cansaço no corpo, em tiras: uma linha por condição, uma coluna por instante.
## bash tools/run.sh --foto condicao_shot --c=andar --v=1.4 --quem=bem,coxa,joelho,tornozelo,costas,ombro --out=/tmp/c.jpg
## --quem aceita também nervoso, confiante e cansado · --v=0 parado · --frente filma de frente · --k=0.6 tamanho da lesão
func _ready() -> void:
	var g := {"v": "1.4", "quem": "bem,coxa,joelho,tornozelo,costas,ombro", "out": "/tmp/condicao.jpg", "n": "9", "w": "200", "k": "0.6", "dt": "0.125"}
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--"):
			g[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1) if "=" in s else "1"
	Gfx.apply(0)
	AthleteBody.warm_up()
	var w: Node = load("res://tools/gesto_shot.gd").new()
	w.w = Node3D.new()
	add_child(w.w)
	w._simples()
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#a8553c")
	fl.material_override = fm
	w.w.add_child(fl)
	var cam := Camera3D.new()
	w.w.add_child(cam)
	cam.fov = 30
	cam.make_current()
	var built := AthleteBody.build(w.SPEC)
	var n := int(g["n"])
	var cw := int(g["w"])
	var nomes: PackedStringArray = str(g["quem"]).split(",")
	var fotos: Array = []
	var v := float(g["v"])
	for q in nomes:
		var a := Athlete.create(w.SPEC, w.KIT, built)
		w.w.add_child(a)
		a.set_process(false)
		var tr := "timido" if q == "nervoso" else ("showman" if q == "confiante" else "calmo")
		var parte := q if not q in ["bem", "nervoso", "confiante", "cansado"] else ""
		a.info = {"traco": tr, "semente": 40, "cond": {"lesao": float(g["k"]) if parte != "" else 0.0, "lesao_onde": parte, "confianca": 0.2 if q == "nervoso" else (0.95 if q == "confiante" else 0.55), "experiencia": 0.5}}
		a.condicao.pressao = 1.0 if q in ["nervoso", "confiante"] else 0.0
		var passo := func(dt: float) -> void:
			if q == "cansado":
				a.cansaco = 1.0
			if v > 0.05:
				a.position.z += v * dt
				a.run_at(v)
			a.advance(dt)
		for i in 170:
			passo.call(1.0 / 60.0)
		for i in n:
			for j in int(float(g["dt"]) * 60.0):
				passo.call(1.0 / 60.0)
			var alvo := Vector3(a.position.x, 0.93, a.position.z)
			cam.position = alvo + (Vector3(0.5, 0.25, 4.2) if g.has("frente") else Vector3(4.2, 0.25, 0.9))
			cam.look_at(alvo)
			for j in 2:
				await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			var fr := img.get_region(Rect2i((img.get_width() - cw) / 2, 0, cw, img.get_height()))
			fr.convert(Image.FORMAT_RGB8)
			fotos.append(fr)
		a.visible = false
		print(q)
	var fh: int = fotos[0].get_height()
	var out := Image.create(cw * n, fh * nomes.size(), false, Image.FORMAT_RGB8)
	for i in fotos.size():
		out.blit_rect(fotos[i], Rect2i(0, 0, cw, fh), Vector2i(i % n * cw, i / n * fh))
	out.save_jpg(str(g["out"]), 0.88)
	OS.kill(OS.get_process_id())
