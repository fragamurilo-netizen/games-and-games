extends Node
## Grava o esqueleto dos atletas numa sequência de instantes, sem tela, para tools/content/ossos.py desenhar. Sai em segundos,
## enquanto fotografar a mesma sequência sem placa de vídeo leva minutos.
## bash tools/run.sh ossos_test --ev=judo_m --de=4.4 --dt=0.15 --n=16 --log=/tmp/x.json [--sd=1] [--foco=0,1] [--fase=ponto [--vez=2]]
## --foco escolhe os atletas (índice em `ath`); sem ele vão os oito mais perto da bola ou do primeiro. --fase conta o --de a
## partir da entrada em uma fase do jogo (st), na vez pedida.
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	seed(int(a.get("sd", 1)))
	var ev := Roster.event(str(a.get("ev", "fut_m")))
	Sport.draw_anim = true
	Cast.stub = true
	Athlete.lod = false
	var hud := Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	s.setup(ev, Roster.make(ev, "BRA", int(a.get("sd", 1))), hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var de := float(a.get("de", 2.0))
	var passo := float(a.get("dt", 0.15))
	var n := int(a.get("n", 16))
	var fase := str(a.get("fase", ""))
	var vez := int(a.get("vez", 1))
	var zero := 0.0 if fase == "" else -1.0
	var ant := ""
	var qd: Array = []
	var foco: Array = []
	for k in str(a.get("foco", "")).split(",", false):
		foco.append(int(k))
	var tt := 0.0
	while qd.size() < n and not fim[0] and tt < 400.0:
		Ctl.poll()
		s.step(1.0 / 60.0)
		tt += 1.0 / 60.0
		var f := str(s.get("st")) if "st" in s else str(s.phase)
		if zero < 0.0 and f == fase and ant != fase:
			vez -= 1
			if vez <= 0:
				zero = tt
		ant = f
		if zero < 0.0 or tt < zero + de + passo * qd.size():
			continue
		if foco.is_empty():
			var c: Vector3 = s.get("bp") if "bp" in s and s.get("bp") is Vector3 else s.ath[0].position
			var ord := range(s.ath.size())
			ord.sort_custom(func(x: int, y: int) -> bool: return s.ath[x].position.distance_to(c) < s.ath[y].position.distance_to(c))
			foco = ord.slice(0, int(a.get("gente", 8)))
		var q := {"t": snappedf(tt, 0.01), "st": f, "a": [], "cam": [s.cam.pos.x, s.cam.pos.y, s.cam.pos.z]}
		if "bp" in s and s.get("bp") is Vector3:
			var b: Vector3 = s.get("bp")
			q["b"] = [b.x, b.y, b.z]
		for i: int in foco:
			if i >= s.ath.size() or not is_instance_valid(s.ath[i]) or not s.ath[i].visible:
				continue
			var at: Athlete = s.ath[i]
			var P: Array = []
			for b in 30:
				var p := at.bone_pos(b)
				P.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
			q["a"].append({"i": i, "P": P})
		qd.append(q)
	var arq := FileAccess.open(str(a.get("log", "/tmp/ossos.json")), FileAccess.WRITE)
	arq.store_string(JSON.stringify(qd))
	arq.close()
	print("%d instantes, de %.2f s" % [qd.size(), qd[0]["t"] if not qd.is_empty() else -1.0])
	get_tree().quit()
