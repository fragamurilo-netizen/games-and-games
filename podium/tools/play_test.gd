extends Node
## Joga uma prova sozinho. --ev=ID  --fotos=1.5,4,9 (com --foto no run.sh)  --out=/tmp/x  --max=240
## --plano=-1 ou 1 para exercitar as duas alternativas de estratégia.
## --intro=4.5 fotografa a apresentação no instante escolhido.
## --sem3d fotografa só o placar (com --stub, várias provas por minuto).
## --pad: o robô joga por eventos de um controle (alavancas, gatilhos e botões), lidos como os de uma pessoa.
## Sem fotos, roda sem tela o mais rápido possível e confere o resultado.
## --tv testa a narração, a ficha de resultado e o enquadramento mesmo sem tela.
## --borrao=0..2 escolhe o desfoque de movimento; --parado tira a foto sem ele.
var hud: Hud
var _agora: Sport = null

func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if s in ["--stub", "--parado", "--novato"]:
			a[s.trim_prefix("--")] = "1"
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	TvCam.mode = int(a.get("cam", 0))
	TeamSport.novato = a.has("novato")     # coletivos: robô ingênuo, para medir a dificuldade sem a cabeça tática do nosso lado
	if OS.get_cmdline_user_args().has("--leve"):
		# foto barata sem placa de vídeo: o custo aqui é de vértices, então a malha distante simplifica antes
		get_viewport().mesh_lod_threshold = 5.0
	if a.has("q"):
		Gfx.apply(int(a["q"]))      # 0 a 4: fotos em sequência saem muito mais depressa com menos qualidade
	if OS.get_cmdline_user_args().has("--sem3d"):
		# só o placar, sobre um fundo liso: rápido, para conferir muitas provas
		get_viewport().disable_3d = true
		RenderingServer.set_default_clear_color(Color("#5b7a62"))
	if a.has("borrao"):
		Borrao.nivel = int(a["borrao"])
	if a.has("nivel"):
		Gfx.apply(int(a["nivel"]))      # 0 a 4: Baixa a Cinematográfica
	var ids: PackedStringArray = str(a.get("ev", "100m")).split(",")
	var bad := 0
	for id in ids:
		if not await _run(id, a):
			bad += 1
	if a.has("fotos") or a.has("intro"):
		OS.kill(OS.get_process_id())   # sair da placa de vídeo por software às vezes trava
	get_tree().quit(1 if bad > 0 else 0)


func _run(id: String, a: Dictionary) -> bool:
	var ev := Roster.event(id)
	if ev.is_empty():
		print("SEM PROVA ", id)
		return false
	var shots: Array = []
	for s in str(a.get("fotos", "")).split(",", false):
		shots.append(float(s))
	var photo := not shots.is_empty() or a.has("intro")
	Sport.draw_anim = photo or a.has("anim")
	Cast.stub = not photo or a.has("stub")
	var t0 := Time.get_ticks_msec()
	hud = Hud.new()
	var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
	add_child(s)
	_agora = s if photo and not a.has("parado") else null
	if photo and Gfx.at(Gfx.ALTA) and not get_viewport().disable_3d:
		s.add_child(Gfx.broadcast_grade())
	add_child(hud)
	hud.sport = s
	hud.set_process(false)
	var ps := Roster.make(ev, str(a.get("pais", "BRA")), int(a.get("sd", 1)))
	s.dif = int(a.get("dif", 1))
	s.game_plan = clampf(float(a.get("plano", 0.0)), -1.0, 1.0)
	s.setup(ev, ps, hud, int(a.get("sd", 1)) + 77)
	Cast.wait(Cast.start(s.specs()))
	s.build()
	var t1 := Time.get_ticks_msec()
	Ctl.clear()
	Ctl.bot_on = true
	Ctl.bot_pad = OS.get_cmdline_user_args().has("--pad")
	Ctl.bot_gain = 2.3 if str(ev["script"]) == "skeet" else 9.0
	var res: Array = [null]
	s.finished.connect(func(r: Array) -> void: res[0] = r)
	var check_tv := OS.get_cmdline_user_args().has("--tv")
	var stream := LiveCommentary.new()
	var spoken := {}
	var framed := 0
	var frames := 0
	var tt := 0.0
	var mx := float(a.get("max", 400))
	var k := 0
	var intro_shot: bool = a.has("intro")
	if intro_shot:
		Ctl.bot_on = false
		for i in maxi(1, roundi(float(a["intro"]) * 60.0)):
			s.step(1.0 / 60.0)
		await _snap("%s_%s_intro.jpg" % [a.get("out", "/tmp/s"), id])
		if shots.is_empty():
			hud.queue_free()
			s.queue_free()
			return true
		Ctl.bot_on = true
	while res[0] == null and tt < mx:
		# só anima perto da foto: o resto da prova passa depressa
		if photo and not a.has("anim"):
			Sport.draw_anim = k < shots.size() and s.t + (s.pt if s.phase == "fim" else 0.0) > float(shots[k]) - 1.5
		Ctl.poll()
		s.step(1.0 / 60.0)
		if check_tv:
			var message := stream.choose(s,tt,false)
			if message != "":
				spoken[message] = true
			if s.cam.sideline and s.st == "jogo":
				frames += 1
				if s.cam.is_position_in_frustum(s.bp):
					framed += 1
		hud._process(1.0 / 60.0)
		tt += 1.0 / 60.0
		if photo and k < shots.size() and s.t + (s.pt if s.phase == "fim" else 0.0) > shots[k] - 0.5:
			Cloth.tick()     # o tecido já chega balançando na foto
		if photo and k < shots.size() and s.phase != "intro" and s.t + (s.pt if s.phase == "fim" else 0.0) >= shots[k]:
			if a.has("perto"):
				# foto de perto do atleta do jogador, com o que ele veste e segura
				var who: Athlete = s.athlete_of(s.me) if s.athlete_of(s.me) != null else (s.ath[0] if not s.ath.is_empty() else null)
				if who != null:
					var c2 := Camera3D.new()
					add_child(c2)
					var g := who.global_transform
					var hp := g.origin + Vector3(0, who.hip_h, 0)
					var dist := float(a.get("perto", 3.2))
					c2.global_position = hp + g.basis.z * dist + g.basis.x * dist * 0.45 + Vector3(0, 0.45, 0)
					c2.look_at(hp + Vector3(0, 0.15, 0))
					c2.fov = 32
					c2.make_current()
					hud.visible = false
					await _snap("%s_%s_%d.jpg" % [a.get("out", "/tmp/s"), id, k])
					hud.visible = true
					c2.queue_free()
					s.cam.make_current()
			else:
				await _snap("%s_%s_%d.jpg" % [a.get("out", "/tmp/s"), id, k])
			k += 1
			if k >= shots.size() and not a.has("tudo"):
				break
	var ok := res[0] != null or photo
	if check_tv and res[0] != null:
		var pages := s.report.games.size() if s is Duel else s.report.individual(s,res[0]).size()
		for name: String in spoken:
			if not Locutor.existe(name):
				print("FALHOU sem gravação ",name)
				ok = false
		print("TV ",id," • bola ",framed,"/",frames," • dados ",pages," • ",spoken.keys())
		ok = ok and pages > 0 and not spoken.is_empty() and framed >= frames * 0.98
	var line := "%s %-22s monta %4d ms, joga %5d ms, %5.1f s de prova: " % ["OK " if ok else "FALHOU", id, t1 - t0, Time.get_ticks_msec() - t1, s.t]
	if res[0] != null:
		for i in mini(4, res[0].size()):
			var r: Dictionary = res[0][i]
			line += "%d %s %s%s | " % [i + 1, r["p"]["pais"], r["txt"], " (eu)" if r["p"]["eu"] else ""]
		for i in res[0].size():
			if res[0][i]["p"]["eu"]:
				line += "EU %dº %s" % [i + 1, res[0][i]["txt"]]
	print(line)
	Ctl.bot_on = false
	hud.queue_free()
	s.queue_free()
	Sfx.stop_loops()
	await get_tree().process_frame
	return ok


func _snap(path: String) -> void:
	hud.queue_redraw()
	var tq := Time.get_ticks_msec()
	for i in 2:
		await get_tree().process_frame
		if OS.has_environment("TEMPOS"):
			print("quadro %d: %d ms (desde o começo %d)" % [i, Time.get_ticks_msec() - tq, Time.get_ticks_msec()])
	if _agora != null and Borrao.ligado():
		# mais um passo do jogo entre dois quadros desenhados: é dele que sai o rastro do movimento
		_agora.step(1.0 / 60.0)
		Cloth.tick()
		await get_tree().process_frame
	if OS.get_environment("MS") != "":
		# MS=1: mede o custo do quadro parado (ms por quadro, desenho por software) antes da foto
		var t0 := Time.get_ticks_usec()
		for i in 6:
			await RenderingServer.frame_post_draw
		print("MS %s %.0f ms por quadro" % [path.get_file(), (Time.get_ticks_usec() - t0) / 6000.0])
	if OS.has_environment("TEMPOS"):
		var v := get_viewport().get_viewport_rid()
		for k in 2:
			print("%s: %d mil triângulos, %d desenhos" % [["cena", "sombra"][k], RenderingServer.viewport_get_render_info(v, k, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.viewport_get_render_info(v, k, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		print("foto aos %d ms" % Time.get_ticks_msec())
	get_viewport().get_texture().get_image().save_jpg(path, 0.9)
