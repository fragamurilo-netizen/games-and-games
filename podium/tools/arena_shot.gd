extends Node
## Fotos do ginásio ou do estádio vazio, de quatro ângulos:
## bash tools/run.sh --foto arena_shot --tipo=arena --porte=2 --planta=oval --teto=arco --hw=14 --hd=12 --rows=16 --out=/tmp/arq
## --tipo=arena | estadio | campo | velodromo | beisebol | cricket | estrada. Saem /tmp/arq_0.jpg a _3.jpg.
## --q=0..2 força a qualidade gráfica; --cam=N tira só um dos ângulos. No fim imprime triângulos e desenhos do quadro.
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	var w := Node3D.new()
	add_child(w)
	Sport.draw_anim = true
	if a.has("q"):
		Stage.quality = int(a["q"])      # 0 baixa, 1 média, 2 alta: para medir o corte de custo
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))           # 0 a 4: Baixa a Cinematográfica
	var tipo := str(a.get("tipo", "arena"))
	var hw := float(a.get("hw", 14.0))
	var hd := float(a.get("hd", 12.0))
	var rows := int(a.get("rows", 16))
	var cams: Array = []
	match tipo:
		"arena":
			Stage.sky(w, "interno", 40.0)
			Stage.ground(w, "madeira", Vector2(hw * 2, hd * 2))
			var o := {"seat": Color("#2f6fd0"), "seat2": Color("#ff5a4e")}
			for k: String in ["porte", "planta", "teto"]:
				if a.has(k):
					o[k] = int(a[k]) if k == "porte" else str(a[k])
			if a.has("open"):
				o["open"] = [int(a["open"])]
			if a.has("height"):
				o["height"] = float(a["height"])
			Stage.arena(w, hw, hd, rows, o)
			var far := maxf(hw, hd)
			cams = [[Vector3(hw * 0.9, 2.2, hd * 0.9), Vector3(-hw * 2.0, 12.0, -hd * 2.0), 70.0], [Vector3(0, 9.0, hd + 9.0), Vector3(0, 9.0, -hd - 12.0), 75.0],
				[Vector3(-hw - (2.0 if str(a.get("planta", "")) == "aquatico" else 8.0), 16.0, 0), Vector3(hw + 10.0, 9.0, 0), 80.0], [Vector3(0, 1.7, 0), Vector3(far * 0.5, 16.0, -far * 0.8), 85.0]]
		"estadio":
			Venues.athletics(w, str(a.get("ceu", "dia")))
			cams = [[Vector3(30, 3.0, 20), Vector3(-80, 18, -50), 65.0], [Vector3(0, 38.0, 75.0), Vector3(0, 5.0, -40.0), 70.0],
				[Vector3(-150, 45.0, 120), Vector3(0, 10, 0), 55.0], [Vector3(-40, 1.8, 0), Vector3(80, 22, 0), 75.0]]
		"campo":
			var sx := 34.0 + 9.0
			var sz := 52.5 + 10.0
			Stage.sky(w, "dia", 35.0)
			Stage.ground(w, "mato", Vector2(700, 700), Vector3(0, -0.06, 0))
			Stage.ground(w, "grama", Vector2(84, 121))
			Stage.stand(w, Vector3(sx, 0, -sz), Vector3(-sx, 0, -sz), 20, {"seed": 4})
			Stage.stand(w, Vector3(-sx, 0, -sz), Vector3(-sx, 0, sz), 20, {"seed": 5})
			Stage.stand(w, Vector3(sx, 0, sz), Vector3(sx, 0, -sz), 20, {"seed": 6})
			Stage.hills(w)
			Stage.skyline(w, Vector3(-120, 0, -330), 420)
			ArchOut.field_lights(w, sx, sz, 46.0, 20)
			cams = [[Vector3(10, 2.5, 30), Vector3(-60, 14, -70), 65.0], [Vector3(0, 30.0, 95.0), Vector3(0, 6.0, -30.0), 65.0],
				[Vector3(120, 40.0, 150), Vector3(0, 8, 0), 55.0], [Vector3(-20, 1.8, 0), Vector3(60, 16, -10), 75.0]]
		"velodromo":
			Venues.velodrome(w)
			cams = [[Vector3(20, 3, 10), Vector3(-60, 12, -30), 70.0], [Vector3(0, 16, 20), Vector3(0, 8, -40), 75.0], [Vector3(-60, 20, 0), Vector3(40, 6, 0), 75.0], [Vector3(0, 1.8, 0), Vector3(40, 16, -20), 85.0]]
		"beisebol":
			Venues.diamond(w, {"base": 27.43, "mound": 18.44, "line": 100.0, "center": 122.0, "wall": 2.6, "soft": false})
			cams = [[Vector3(-8, 4, 0), Vector3(80, 6, 0), 70.0], [Vector3(60, 30, 80), Vector3(40, 0, -10), 70.0], [Vector3(150, 60, -120), Vector3(40, 0, 0), 60.0], [Vector3(70, 2, 0), Vector3(-40, 12, 0), 70.0]]
		"cricket":
			Venues.cricket(w, 10.0, 68.0, 20.12)
			cams = [[Vector3(-10, 4, 0), Vector3(80, 10, 10), 70.0], [Vector3(10, 40, 110), Vector3(10, 0, -20), 70.0], [Vector3(160, 60, -130), Vector3(10, 0, 0), 55.0], [Vector3(10, 2, 0), Vector3(90, 14, 40), 75.0]]
		"estrada":
			var c := Venues.curve([Vector3(0, 0, 0), Vector3(0, 0, 150), Vector3(40, 0, 300), Vector3(40, 0, 500)])
			Stage.sky(w, "dia", 35.0)
			Stage.ground(w, "mato", Vector2(1500, 1500), Vector3(0, -1.2, 250))
			Venues.road(w, c, {"cidade": true, "w": 9.0, "publico": 200.0, "publico_antes": 0.4})
			Stage.hills(w)
			Stage.skyline(w, Vector3(0, 0, 900), 600)
			cams = [[Vector3(0, 1.8, 40), Vector3(4, 6, 140), 65.0], [Vector3(-3, 12, 100), Vector3(20, 2, 260), 65.0], [Vector3(-90, 60, 60), Vector3(20, 0, 220), 60.0], [Vector3(2.5, 1.7, 118), Vector3(-9, 5.5, 131), 70.0]]
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.far = 3000.0
	var out := str(a.get("out", "/tmp/arq"))
	var only := int(a.get("cam", -1))
	for i in cams.size():
		if only >= 0 and i != only:
			continue
		cam.position = cams[i][0]
		cam.fov = float(cams[i][2])
		cam.look_at(cams[i][1])
		for k in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%d.jpg" % [out, i], 0.9)
	print("OK arena_shot ", tipo, " tris ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), " desenhos ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	OS.kill(OS.get_process_id())
