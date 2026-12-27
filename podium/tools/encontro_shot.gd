extends Node
## Folha dos encontros: cada coluna é uma dupla num instante do abraço, do toque de mãos, do aperto, do consolo...
## bash tools/run.sh --foto encontro_shot --e=abraco@1.2,toque@0.58 [--ev=100m] [--yaw=0] [--sd=3] --out=/tmp/enc.jpg
func _ready() -> void:
	var args := {"e": "abraco@1.2,toque@0.58,soquinho@0.58,aperto@0.9,consolo@1.6,reverencia@1.0,ombros@1.4", "out": "/tmp/enc.jpg", "yaw": "0", "ev": "100m,100m_f", "sd": "3", "vao": "2.1"}
	for a in OS.get_cmdline_user_args():
		if "=" in a:
			args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	Stage.studio(w)
	var evs: PackedStringArray = str(args["ev"]).split(",")
	var lista: PackedStringArray = str(args["e"]).split(",")
	var n := lista.size()
	var vao := float(args["vao"])
	for k in n:
		var ev := Roster.event(evs[k % evs.size()])
		var gente := Roster.make(ev, "BRA", int(args["sd"]) + k)
		var q: Array[Athlete] = []
		for i in 2:
			var a := Cast.make(gente[i], ev["kit"])
			a.set_process(false)
			w.add_child(a)
			a.play("parado", {"blend": 0.0})
			q.append(a)
		var tipo := lista[k].get_slice("@", 0)
		var c := Vector3((k - (n - 1) * 0.5) * vao, 0, 0)
		var d := Encontro.vao(tipo, q[0], q[1]) * 0.5
		q[0].position = c - Vector3(d, 0, 0)
		q[1].position = c + Vector3(d, 0, 0)
		for i in 2:
			Encontro.olha(q[i], c if tipo != "ombros" else q[i].position + Vector3(0, 0, 1))
		if tipo == "consolo":
			q[1].rotation.y = 0.0
		for i in 20:
			for a in q:
				a.advance(1.0 / 30.0)
		var e := Encontro.new(q[0], q[1], tipo)
		for i in int(float(lista[k].get_slice("@", 1)) * 60.0):
			e.passo(1.0 / 60.0)
			for a in q:
				a.advance(1.0 / 60.0)
		if args["yaw"] != "0":
			for a in q:
				var o := a.global_transform
				var r := Basis(Vector3.UP, deg_to_rad(float(args["yaw"])))
				a.global_transform = Transform3D(r * o.basis, c + r * (o.origin - c))
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tela := get_viewport().get_visible_rect().size
	cam.size = maxf(2.2, n * vao * tela.y / tela.x)
	cam.position = Vector3(0, 1.0, 12)
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg(args["out"], 0.92)
	OS.kill(OS.get_process_id())
