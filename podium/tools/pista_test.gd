extends Node
const Bn := preload("res://scripts/athlete/bones.gd")
## Confere a cena das corridas de pista sem tela: quem atravessa quem, quem dá salto de um quadro para o outro e como
## estão os dois na hora do bastão. bash tools/run.sh pista_test --ev=4x400_x --sd=1 [--dif=1]
## Fotos (com --foto no run.sh): --fotos=t2.5,m395,x1,p1 --equipes=3 --nivel=1 --out=/tmp/x, em ordem: t segundos depois do
## tiro, m metros do jogador, x1 mãos no bastão da primeira passagem, p1 meio segundo depois dela. --menu=1: a escolha.
## --mede=1 (sem tela): em vez da foto, escreve a altura das mãos, dos pés, do ombro e do quadril de quem corre.
## --vista=0 a câmera da prova; 1 de lado, 2 de frente, 3 do alto, sempre no atleta do jogador, a --dist=6 m.

## --lote=ARQ: uma linha de opções por foto pedida, tudo num processo só (a fila de fotos da máquina é longa).
## --sem_estadio=1 troca o estádio por um estúdio claro: poses saem em segundos. --tira=1.067 desenha a passagem da barreira.
func _ready() -> void:
	var linhas: Array = [OS.get_cmdline_user_args()]
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--lote="):
			linhas.clear()
			for l in FileAccess.get_file_as_string(s.substr(7)).split("\n", false):
				linhas.append(l.split(" ", false))
	for l: PackedStringArray in linhas:
		var a := {}
		for s in l:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1) if "=" in s else "1"
		await _um(a)
	if linhas.size() > 1 or _tirou:
		OS.kill(OS.get_process_id())
	get_tree().quit()


var _tirou := false


func _um(a: Dictionary) -> void:
	get_viewport().disable_3d = false
	if a.has("tira"):
		await _tira(a)
		return
	if a.has("sem_estadio"):
		OS.set_environment("SEM_CENA", "1")
	elif not a.has("tabela"):
		OS.unset_environment("SEM_CENA")
	if a.has("tabela"):
		await _tabela(a)
		return
	Sport.draw_anim = true
	var fotos: Array = []
	for q in str(a.get("fotos", "")).split(",", false):
		fotos.append(q)
	var tira := not fotos.is_empty() or a.has("menu")
	Cast.stub = not tira or a.has("stub")
	_tirou = tira and not a.has("mede")
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))
	var out := str(a.get("out", "/tmp/pista_x"))
	var nf := 0
	var hud := Hud.new()
	var ev := Roster.event(str(a.get("ev", "4x400_x")))
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	add_child(hud)
	if a.has("sem_estadio"):
		Stage.studio(s)
		_chao(s)
	hud.sport = s
	hud.set_process(false)
	var sd := int(a.get("sd", 1))
	s.dif = int(a.get("dif", 1))
	var gente := Roster.make(ev, "BRA", sd)
	if a.has("equipes"):
		var g2: Array = gente.filter(func(q: Dictionary) -> bool: return bool(q["eu"]))
		for q: Dictionary in gente:
			if not bool(q["eu"]) and g2.size() < int(a["equipes"]):
				g2.append(q)
		gente = g2
	s.setup(ev, gente, hud, sd + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	Ctl.clear()
	Ctl.bot_on = true
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	if str(ev["script"]) == "combined":
		await _combinada(s, hud, fotos, out, a)
		_fecha(s, hud)
		return
	var era: Array = []
	var perto := {}
	var saltos := {}
	var pernas: Array = []
	var tt := 0.0
	var n := s.ath.size()
	var rl: bool = s.get("relay") == true
	var por := 4 if rl else 1
	if rl:
		for i in s.people.size():
			var sx := ""
			for k in 4:
				sx += str(s.get("leg_people")[i][int(s.get("ordem")[i][k])]["sexo"])
			print("%s %s" % [s.people[i]["pais"], sx])
	pernas.resize(s.people.size())
	pernas.fill(0)
	while res[0] == null and tt < float(a.get("max", 400)):
		var gt := float(s.get("gun"))
		if tira:
			var hora := nf < fotos.size() and _hora(s, str(fotos[nf]), gt, 0.0)
			Sport.draw_anim = nf < fotos.size() and _hora(s, str(fotos[nf]), gt, 1.2)
			hud._process(1.0 / 60.0)
			if a.has("menu") and s.phase == "play" and s.t > 0.5:
				await _foto("%s_menu.jpg" % out, s, hud, 0, 0.0)
				a.erase("menu")
				if fotos.is_empty():
					break
			if hora and a.has("mede"):
				_mede(s, str(fotos[nf]))
				nf += 1
				if nf >= fotos.size():
					_fecha(s, hud)
					return
			elif hora:
				for v in str(a.get("vista", "0")).split(","):
					await _foto("%s_%d_v%s.jpg" % [out, nf, v], s, hud, int(v), float(a.get("dist", 5.0)))
				nf += 1
				if nf >= fotos.size():
					break
		s.advance(1.0 / 60.0, true)
		tt += 1.0 / 60.0
		if s.phase != "play" or str(s.get("state")) != "corrida":
			era.clear()
			continue
		var now: Array = []
		for k in n:
			now.append(s.ath[k].position)
		for k in n:
			if not s.ath[k].visible:
				continue
			if not era.is_empty() and (now[k] as Vector3).distance_to(era[k]) > 0.30:
				var c := "%s.%d" % [s.people[k / por]["pais"], k % por]
				if not saltos.has(c):
					saltos[c] = []
				saltos[c].append("%.1f m aos %.1f s" % [(now[k] as Vector3).distance_to(era[k]), float(s.get("gun"))])
			for j in range(k + 1, n):
				if not s.ath[j].visible or j / por == k / por:
					continue
				var d := (now[k] as Vector3).distance_to(now[j])
				if d < 0.42:
					var c := "%s.%d x %s.%d" % [s.people[k / por]["pais"], k % por, s.people[j / por]["pais"], j % por]
					if not perto.has(c):
						perto[c] = [0, d, float(s.get("gun")), s.ath[k].clip, s.ath[j].clip]
					perto[c][0] += 1
					perto[c][1] = minf(perto[c][1], d)
		if rl:
			for i in s.people.size():
				var r: Dictionary = s.get("run")[i]
				if int(r["leg"]) != int(pernas[i]):
					pernas[i] = int(r["leg"])
					var v: Athlete = s.runner(i, int(r["leg"]) - 1)
					var w: Athlete = s.runner(i, int(r["leg"]))
					var o := v.transform.affine_inverse() * w.position
					print("%s passa a %d aos %.1f s: frente %.2f lado %.2f  y=%.2f lugar %s  v=%.1f" % [s.people[i]["pais"], int(r["leg"]) + 1, float(s.get("gun")), o.z, o.x, float(r.get("y", 0.0)), str(r.get("lug", "")), float(r["v"])])
		era = now
	for c: String in perto:
		print("PERTO %s: %d quadros, mínimo %.2f m, desde %.1f s (%s, %s)" % [c, perto[c][0], perto[c][1], perto[c][2], perto[c][3], perto[c][4]])
	for c: String in saltos:
		print("SALTO %s: %s" % [c, ", ".join((saltos[c] as Array).slice(0, 5))])
	print("fim aos %.0f s, atravessam %d, saltos %d" % [s.t, perto.size(), saltos.size()])
	_fecha(s, hud)


func _fecha(s: Sport, hud: Hud) -> void:
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()


## Chão de tartan para as fotos sem estádio.
func _chao(p: Node3D) -> void:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(260, 200)
	var t := StandardMaterial3D.new()
	t.albedo_color = Color("#b5573f")
	t.roughness = 0.95
	q.material = t
	m.mesh = q
	m.position.y = -0.004
	p.add_child(m)


## Tira da passagem de barreira (Cena.barreirista): --tira=1.067 --h=1.86 --sexo=m --esq=1 --out=/tmp/x (lado e frente).
func _tira(a: Dictionary) -> void:
	_tirou = true
	Gfx.apply(int(a.get("nivel", 0)))
	AthleteBody.warm_up()
	var spec := {"sexo": a.get("sexo", "m"), "altura": float(a.get("h", 1.86)), "musculo": 0.8, "gordura": 0.25, "cabelo": "curto2", "pele": "#b87a50"}
	var kit := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.1, "bot_col": Color("#1540a0"), "sock": 0.15}
	var built := AthleteBody.build(spec)
	var alt := float(a["tira"])
	for vista: String in ["lado", "frente"]:
		var frente := vista == "frente"
		var w := Node3D.new()
		add_child(w)
		Stage.studio(w)
		var zs := [-2.1, -1.6, -1.1, -0.7, -0.35, -0.05, 0.25, 0.6, 1.0, 1.4]
		for k in zs.size():
			var q := Athlete.create(spec, kit, built)
			q.set_process(false)
			w.add_child(q)
			q.set_rig(preload("res://scripts/venue/props_fundo.gd").barreirista(zs[k], 2.1, 1.45, q.hip_h, alt, a.has("esq")), 0.0)
			q.advance(0.02)
			q.position = Vector3((k % 5 - 2) * (1.7 if frente else 2.5), -2.4 * int(k / 5.0), 0)
			q.rotation_degrees.y = 14.0 if frente else 90.0
			var b := PropsPista.hurdle(alt)
			w.add_child(b)
			b.transform = q.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0, -zs[k]))
		var cam := Camera3D.new()
		w.add_child(cam)
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = 5.0 if frente else 6.8
		cam.position = Vector3(0, -0.1, 12)
		cam.make_current()
		for i in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("%s_%s.jpg" % [a.get("out", "/tmp/tira"), vista], 0.88)
		print("foto tira ", vista)
		w.queue_free()
		await get_tree().process_frame


## Decatlo e heptatlo: c0 = quadro depois da primeira prova, c8 = depois da nona, r9:300 = décima prova aos 300 m,
## i2 = apresentação da terceira prova, f = quadro final. --sem3d deixa só o grafismo (rápido).
func _combinada(s: Sport, hud: Hud, fotos: Array, out: String, a: Dictionary) -> void:
	if a.has("sem3d"):
		get_viewport().disable_3d = true
		RenderingServer.set_default_clear_color(Color("#5b7a62"))
	var nf := 0
	var fim := [false]
	s.finished.connect(func(_r: Array) -> void: fim[0] = true)
	var extra := 0
	while nf < fotos.size() and extra < 200:
		var q := str(fotos[nf])
		var k := int(q.substr(1).get_slice(":", 0))
		var modo := str(s.get("mode"))
		var c: Sport = s.get("cur")
		var ja := false
		match q.left(1):
			"c": ja = modo == "placar" and int(s.get("stage")) == k and float(s.get("mode_t")) > 0.35
			"i": ja = int(s.get("stage")) == k and modo == "etapa" and c.phase == "intro" and c.pt > 0.25
			"f": ja = modo == "fim" and float(s.get("mode_t")) > 1.0
			"r":
				if int(s.get("stage")) == k and modo == "etapa" and c.phase == "play" and c.get("run") is Array and not (c.get("run") as Array).is_empty():
					var rr: Dictionary = c.run[c.me]
					ja = float(rr.get("s", rr.get("d", 0.0))) >= float(q.get_slice(":", 1))
			"t": ja = int(s.get("stage")) == k and modo == "etapa" and c.phase == "play" and c.t >= float(q.get_slice(":", 1))
		if q.left(1) != "f" and int(s.get("stage")) > k:
			print("perdeu a foto ", q)
			nf += 1
			continue
		Sport.draw_anim = k == int(s.get("stage")) and not a.has("sem3d")
		if ja:
			Sport.draw_anim = true
			for z in (3 if q.left(1) == "c" else 12):
				s.advance(1.0 / 60.0, true)
			await _foto("%s_%d.jpg" % [out, nf], s, hud, 0, 0.0)
			nf += 1
			continue
		hud._process(1.0 / 60.0)
		s.advance(1.0 / 60.0, true)
		extra += int(fim[0])
		if str(s.get("mode")) != modo:
			await get_tree().process_frame      # solta da memória a prova que saiu


var _pt := 0.0

## Já é hora da foto (ou faltam menos de antes segundos)?
func _hora(s: Sport, q: String, gt: float, antes: float) -> bool:
	if gt < 0.0:
		# t-1: nos blocos, 0,9 s depois de "prontos"; t-2: às suas marcas
		var e := str(s.get("state"))
		if antes > 0.0 and e in ["marcas", "prontos"]:
			return true
		return q == "t-1" and e == "prontos" and float(s.get("st_t")) > 0.9 or q == "t-2" and e == "marcas" and float(s.get("st_t")) > 1.2
	var r: Dictionary = s.get("run")[s.me]
	var x := float(q.substr(1))
	var v := maxf(2.0, float(r["v"]))
	match q.left(1):
		"m":
			var lugar := float(r["s"]) if r.has("s") else float(r["d"]) + float(s.get("off"))
			return lugar >= x - v * antes
		"d":          # distância de verdade, com a imagem em tempo real (a pista desenhada anda deslocada no miolo)
			return float(s.get("W")) <= 1.0 and float(r["d"]) >= x - v * antes
		"x":
			if int(r["leg"]) >= int(x):
				return true
			return int(r["leg"]) == int(x) - 1 and bool(r["rgo"]) and float(r["rs"]) - float(r["s"]) < 1.35 + antes * 3.0
		"p":
			if int(r["leg"]) < int(x):
				_pt = gt
				return antes > 0.0 and bool(r["rgo"])
			return gt - _pt > 0.35 - antes
	return gt >= x - antes


## --tabela=1 --ev=100m,110mb --sd=1,2,3 --dif=1: joga tudo num processo só, sem estádio (SEM_CENA=1), e resume.
func _tabela(a: Dictionary) -> void:
	Sport.draw_anim = false
	Cast.stub = true
	OS.set_environment("SEM_CENA", "1")
	for id in str(a["ev"]).split(","):
		var ev := Roster.event(id)
		if a.has("faixa"):
			ev = ev.duplicate(true)
			ev["p"]["faixa"] = [float(str(a["faixa"]).get_slice("-", 0)), float(str(a["faixa"]).get_slice("-", 1))]
		var l := ""
		var soma := 0.0
		var n := 0
		var conta := {}
		for sd in str(a.get("sd", "1,2,3")).split(","):
			var hud := Hud.new()
			var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
			add_child(s)
			add_child(hud)
			hud.sport = s
			hud.set_process(false)
			s.dif = int(a.get("dif", 1))
			s.setup(ev, Roster.make(ev, "BRA", int(sd)), hud, int(sd) + 77)
			Cast.wait(Cast.start(s.specs()))
			s.build()
			Ctl.clear()
			Ctl.bot_on = true
			Ctl.bot_pad = OS.get_cmdline_user_args().has("--pad")
			var res: Array = [null]
			s.finished.connect(func(r: Array) -> void: res[0] = r)
			var tt := 0.0
			while res[0] == null and tt < 900.0:
				s.advance(1.0 / 60.0, true)
				tt += 1.0 / 60.0
			if res[0] == null:
				l += " TRAVA"
			else:
				var ts: Array = []
				for i in res[0].size():
					var r: Dictionary = res[0][i]
					ts.append(r["txt"])
					if r["p"]["eu"]:
						l += "\n   sd%s %dº %s (%d s)" % [sd, i + 1, r["txt"], roundi(s.t)]
						soma += i + 1
						n += 1
				l += "  " + " ".join(ts)
				for r: Dictionary in s.run:
					for k: String in ["card", "fall"]:
						conta[k] = int(conta.get(k, 0)) + int(float(r.get(k, 0.0)) > 0.0)
			hud.queue_free()
			s.queue_free()
			await get_tree().process_frame
		print("%s média %.1f %s%s" % [id, soma / maxi(n, 1), str(conta), l])


func _quem(s: Sport, i: int) -> Athlete:
	return s.runner(i) if s.has_method("runner") else s.ath[i]


func _mede(s: Sport, q: String) -> void:
	for i in s.people.size():
		var v := _quem(s, i)
		var inv := v.global_transform.affine_inverse()
		var l := "%s %s %-4s %.2f m " % [q, str(s.people[i]["sexo"]), s.people[i]["pais"], v.height()]
		for b: Array in [["mão", Bn.MAO_E], ["mão", Bn.MAO_D], ["ombro", Bn.BRACO_E], ["quadril", Bn.COXA_E], ["pé", Bn.PE_E], ["pé", Bn.PE_D]]:
			var o := inv * v.bone_pos(int(b[1]))
			l += " %s(%.2f %.2f %.2f)" % [b[0], o.x, o.y, o.z]
		l += " sola %.3f %.3f" % [minf(v.sole_point(0, true).y, v.sole_point(0, false).y), minf(v.sole_point(1, true).y, v.sole_point(1, false).y)]
		print(l)


func _foto(path: String, s: Sport, hud: Hud, vista: int, dist: float) -> void:
	var c: Camera3D = null
	if vista > 0:
		c = Camera3D.new()
		add_child(c)
		var g := _quem(s, s.me).global_transform
		var hp := g.origin + Vector3(0, 0.95, 0)
		var d: Vector3 = [Vector3.ZERO, -g.basis.x * 0.95 + g.basis.z * 0.3, g.basis.z + g.basis.x * 0.35, g.basis.x * 0.4 - g.basis.z * 0.5 + Vector3.UP * 1.2][vista]
		c.position = hp + d.normalized() * dist + Vector3(0, 0.35, 0)
		c.look_at(hp)
		c.fov = 40
		c.make_current()
		hud.visible = false
	hud.queue_redraw()
	for i in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
	print("foto ", path, " aos ", Time.get_ticks_msec() / 1000, " s")
	if c != null:
		c.queue_free()
		hud.visible = true
		s.cam.make_current()
