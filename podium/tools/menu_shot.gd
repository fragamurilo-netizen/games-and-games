extends Node
## Fotos dos menus: percorre as telas do jogo e grava /tmp/m_TELA.jpg. --telas=menu,pais,lista:arco,...
## --uhd usa um alvo de 3840 × 2160 mesmo em monitores menores. Inicie em 1600 × 900.
## --t=S segundos de tela antes da foto (3). --op=texto:1.3,contraste:true muda opções. --marca=1 a 3: botões de controle.
## --out=PASTA define o destino. --sem3d não desenha o cenário (rápido). O tempo passa sem desenhar; só o quadro da foto custa.
## Além dos nomes de tela: lista:PROVA, menu:ITEM, opcoes:ITEM, recordes:ABA, pais:SIGLA, pausa, regras, dia:N,
## comparar:PROVA:N, perfil:PROVA:N e carreira:PROVA:N (apresentação com a ficha ou a carreira do atleta N) e cerimonia:SEGUNDOS.
var g: Node
var secs := 3.0
var out_dir := "/tmp"
var uhd := false


func _ready() -> void:
	Save.dry = true
	var telas := "titulo,menu,pais,programa,quadro,lista,recordes:0,recordes:1,recordes:2,opcoes,acesso,controles,creditos,carrega,resultado,pausa"
	RenderingServer.render_loop_enabled = false
	g = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	await _frames(3)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			out_dir = s.substr(6)
			if DirAccess.make_dir_recursive_absolute(out_dir) != OK:
				push_error("Falha ao preparar a pasta de fotos " + out_dir)
				get_tree().quit(1)
				return
		elif s.begins_with("--telas="):
			telas = s.substr(8)
		elif s.begins_with("--t="):
			secs = float(s.substr(4))
		elif s.begins_with("--marca="):
			Ctl.pad = true
			Ctl.icons = int(s.substr(8))
		elif s == "--sem3d":
			get_viewport().disable_3d = true
			RenderingServer.set_default_clear_color(Color("#3a4a44"))
		elif s == "--uhd":
			uhd = true
		elif s.begins_with("--op="):
			for q in s.substr(5).split(","):
				Save.d["opcoes"][q.get_slice(":", 0)] = str_to_var(q.get_slice(":", 1))
			Save.apply()
			get_tree().root.content_scale_factor = float(Save.opt("texto"))
	g.set_process(false)
	seed(5)
	for tl in telas.split(","):
		await _shot(tl)
	OS.kill(OS.get_process_id())


func _shot(tl: String) -> void:
	var st := tl.get_slice(":", 0)
	var arg := tl.get_slice(":", 1) if tl.contains(":") else ""
	g.paused = false
	g.sel = 0
	if st in ["comite", "programa", "quadro", "dia", "final", "menu"] and g.games().is_empty():
		g.new_games("BRA")
		g.games()["sd"] = 4321
		for i in 2:
			g.end_day()
	if st == "dia":
		while int(g.games()["dia"]) < int(arg) - 1:
			g.end_day()
		st = "programa"
	if st in ["treino", "elite", "guia", "ouro", "rivalidade"]:
		g.mode = "livre"
		g.format = g.Format.TRAINING if st in ["treino", "guia"] else g.Format.ELITE
		if st == "rivalidade":
			g.format = g.Format.SERIES
		if st == "guia":
			g.ev = Roster.event(arg if arg != "" else "100m")
			g.state = "prova"
			g.lesson = 0
			await _save(tl)
			g.lesson = -1
			return
		if st == "ouro":
			g.new_gold = true
			Save.d["elite"]["100m"] = true
			st = "resultado"
		else:
			st = "lista"
	else:
		g.format = g.Format.STANDARD
		g.new_gold = false
	if st == "programa":
		var es: Array = g.day_events(int(g.games()["dia"]))
		for i in 3:
			g.store(es[i], Roster.simulate(es[i], 11 + i, "BRA"), true)
		g.sel = 4
	if st in ["carrega", "resultado", "cerimonia"]:
		g.ev = Roster.event("100m")
		g.people = Roster.make(g.ev, "BRA", 5)
		g.results = Roster.simulate(g.ev, 5, "BRA")
		g.results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["p"]["eu"])
		g.flash_rec = true
		for k in g.results.size():
			g.results[k]["txt"] = Sport.fmt_time(9.8 + k * 0.04)
	if st in ["caminho", "fase"]:
		# caminho:PROVA:FASE:SEMENTE, com o quadro das séries; fase:… mostra o resultado daquela fase
		var alvo := int(tl.get_slice(":", 2)) if tl.count(":") > 1 else 0
		g.mode = "livre"
		g.base_ev = Roster.event(arg if arg != "" else "100m")
		g.ev = g.base_ev
		g.route = Percurso.new()
		g.route.comeca(g.base_ev, "BRA", int(tl.get_slice(":", 3)) if tl.count(":") > 2 else 1)
		for k in alvo:
			g.route.registra([])
		g._open_route()
		if st == "fase":
			g.route.registra([])
			g.state = "fase"
		await _save(tl)
		return
	if st == "recordes":
		# carreira de exemplo: algumas provas disputadas
		var rg := RandomNumberGenerator.new()
		rg.seed = 3
		for e: Dictionary in DB.sports:
			if rg.randf() < 0.4 and not Save.d["total"].has(e["id"]):
				Save.d["total"][e["id"]] = rg.randi_range(1, 7)
				if e.has("rm") and rg.randf() < 0.8:
					Save.d["recordes"][e["id"]] = {"v": 1, "txt": g.mark(e, float(e["rm"]) * (1.03 if e.get("menor", false) else 0.96)), "nome": "Ana Souza", "pais": "BRA"}
		Save.d["historico"]["lista"] = [{"pais": "KEN", "pos": 7, "medalhas": [4, 6, 3], "jogadas": 61}, {"pais": "BRA", "pos": 2, "medalhas": [21, 9, 12], "jogadas": 118}]
		g.ctab = int(arg)
	if st in ["plano", "tatica"]:
		g.ev = Roster.event(arg if arg != "" else "100m")
		g.people = Roster.make(g.ev, "BRA", 5)
		g._clear_scene()
		g.state = "prova"
		g.sport = Sport.new()
		g.add_child(g.sport)
		g.sport.setup(g.ev, g.people, g.hud, 5)
		g.sport.pt = 2.0
		g.sport.game_plan = float(tl.get_slice(":", 2))
		g.plan_bests.clear()
		if tl.get_slice(":", 3) == "revanche":
			g.plan_bests[int(g.sport.game_plan)] = {"score": 9.94, "txt": "9,94"}
		if st == "tatica":
			g.sport.phase = "play"
			g.paused = true
		await _save(tl)
		g._clear_scene()
		g.state = "menu"
		return
	if st in ["partida", "escalacao"]:
		# partida:PROVA:LINHA:PÁGINA (0 partida, 1 lugar, 2 regras) e escalacao:PROVA:ATLETA:MARCADO
		g.format = g.Format.STANDARD
		g.partida.abre(g, Roster.event(arg if arg != "" else "fut_m"))
		if st == "partida" and tl.count(":") > 2:
			g.partida.pagina = int(tl.get_slice(":", 3))
		if st == "escalacao":
			g.partida.abre_escala(g, 0)
			if tl.count(":") > 2:
				g.partida.pega = int(tl.get_slice(":", 3))
		g.sel = int(tl.get_slice(":", 2)) if tl.count(":") > 1 else 0
		await _save(tl)
		return
	if st in ["perfil", "pausa", "comparar", "carreira"]:
		g.ev = Roster.event(arg if arg != "" else "100m")
		g.people = Roster.make(g.ev, "BRA", 5)
		g._clear_scene()
		g.state = "carrega"
		await g._load_event()
		var n := int(tl.get_slice(":", 2)) if tl.count(":") > 1 else 0
		# A foto da ficha precisa vir depois da vinheta da transmissão.
		var replay: int = Save.opt("replay")
		Save.d["opcoes"]["replay"] = 2
		if st == "comparar":
			g.sport.destaque = n
			g._clicked = true
			g._hover = "matchup"
			g._matchup_input()
			g._clicked = false
			n = g.sport.destaque
		g.show_career = st == "carreira"
		g.sport.destaque = n
		g.sport.destaque_cam = n > 0
		for i in 80:
			g.sport.step(1.0 / 30.0)
		Save.d["opcoes"]["replay"] = replay
		g.paused = st == "pausa"
		await _save(tl)
		g._backdrop()
		return
	if st == "cerimonia":
		await g._ceremony()
		g.t = maxf(0.0, float(arg) - 3.0)          # só os últimos três segundos são andados
		while g.t < (float(arg) if arg != "" else 6.0):
			g.t += 1.0 / 30.0
			g._menus(1.0 / 30.0)
			for a: Node in g.back_ath:
				a._process(1.0 / 30.0)
		await _save(tl)
		g._backdrop()
		return
	if st.begins_with("vida"):
		# vida, vida_treino, vida_evento, vida_tempo:PROVA:PAÍS:ETAPAS já vividas
		var o := tl.split(":")
		seed(11)
		g._backdrop()
		if st != "vida_nova":
			var q := Roster.event(o[1] if o.size() > 1 else "100m_f")
			var v := VidaAtleta.nova(q, o[2] if o.size() > 2 else "BRA", 18)
			for k in (int(o[3]) if o.size() > 3 else 3):
				if not v.evento().is_empty():
					v.responde(0)
				v.treina(k % 4)
				v.treina(4)
				var rows := Sport.rank(v.elenco(q, int(q["n"])).map(func(p: Dictionary) -> Dictionary: return {"p": p, "valor": float(p["forca"]) + randfn(0.0, 0.09), "txt": ""}))
				if v.vaga()[0]:
					v.registra(rows)
				else:
					v.pula()
			if st == "vida_evento":
				v.d["evento"] = {"k": "rival"}
			TelasVida.aviso = ""
	g._regras = st == "regras"
	g.state = {"regras": "lista"}.get(st, st)
	if st == "duelo":
		g.format = g.Format.LOCAL
		g.local_match.reset()
		g.open_event(Roster.event("100m"),"livre")
		for j in clampi(int(arg),0,2):
			if j == 1:
				g.local_match.take_over()
			var mark := [10.14,10.02][j] as float
			g._on_finished([{"p":g.people[0],"txt":Sport.fmt_time(mark),"valor":mark}])
	g.grade.visible = st in ["atletas","editor"] and Gfx.at(Gfx.ALTA) and not get_viewport().disable_3d
	if st in ["atletas", "editor"]:
		g.state = "atletas"
		g.editor.open("BRA")
		g.editor.choose(int(tl.get_slice(":", 2)) if tl.count(":") >= 2 else 0)
		if st == "atletas" and arg == "historia":
			g.editor.biography = Person.profile(g.editor.draft)
		if st == "editor":
			g.editor.editing = true
			g.editor.step_tab(int(arg))
			if tl.get_slice(":", 3) == "porte":
				g.editor.row = g.editor.rows().size()-1
				g.editor.apply_body(tl.get_slice(":",4))
			if tl.get_slice(":", 3) == "tatuagem":
				for i in 7:
					g.editor.adjust(1)
			if tl.get_slice(":", 3) == "grade":        # editor:ABA:FICHA:grade:LINHA:OPÇÃO
				g.editor.row = int(tl.get_slice(":", 4))
				g.editor.open_picker()
				g.editor.pick(int(tl.get_slice(":", 5)))
			if tl.get_slice(":", 3) == "nome":
				g.editor.adjust(1)
	elif st == "comite":
		g.committee.open(g)
		g.committee.work = 2
		g.committee.refresh(g)
		g.sel = 2
		if arg == "convocacao":
			g.committee.intro = 1.6 + secs
	elif st == "atlas":
		g.book.open(g, arg if arg != "" else "fut_m")
		g.book.page = clampi(int(tl.get_slice(":",2)),0,3)
		g.sel = 4
		if tl.get_slice(":",3) == "pose":
			g.book.pose = posmod(int(tl.get_slice(":",4)),Studio.POSES.size())
			if tl.count(":") > 4:
				g.book.index = posmod(int(tl.get_slice(":",5)),g.book.team.size())
				g.book.select_athlete()
			g.sel = 5
		elif tl.get_slice(":",3) in ["editar","visual"]:
			g.book.index = mini(5,g.book.team.size()-1)
			g.book.select_athlete()
			g.book.sheet.begin(g.book.team[g.book.index])
			g.book.sheet.outfit = clampi(int(tl.get_slice(":",4)),0,g.book.sheet.Collection.LABELS.size()-1)
			g.book.sheet.look_page = tl.get_slice(":",3) == "visual"
			g.sel = 0 if g.book.sheet.look_page else 7
	elif st == "rede":
		g.online.open(g)
		if arg != "":
			g.online.page = arg
	elif st in ["lista", "regras"]:
		for k in DB.sports.size():
			if str(DB.sports[k]["id"]) == (arg if arg != "" else "100mb_f"):
				g.sel = k
	elif st.begins_with("pais"):
		for k in DB.ordem.size():
			if DB.ordem[k]["cod"] == (arg if arg != "" else "JPN"):
				g.sel = k
	elif arg != "" and st in ["menu", "opcoes", "acesso", "controles"]:
		g.sel = int(arg)
	elif st == "recordes" and g.ctab == 1:
		g.sel = 4
	g.t = 0.0
	# o tempo da tela passa sem desenhar, até o atleta pedido estar em cena
	var n := 0
	while g.t < secs or (n < 400 and g.back is Studio and (g.back.trio.size() < 3 or (g.back._want != "" and g.back._want != g.back._have))):
		n += 1
		g.t += 1.0 / 20.0
		g._menus(1.0 / 20.0)
		await get_tree().process_frame
	g.t = secs
	await _save(tl)


func _save(tl: String) -> void:
	# o Hud precisa de alguns quadros para as peças que deslizam chegarem ao lugar
	for i in 25:
		g.hud._process(0.05)
		await get_tree().process_frame
	var vp := get_viewport()
	var original := vp.global_canvas_transform
	if uhd:
		var canvas := vp.get_visible_rect().size
		if not is_equal_approx(canvas.aspect(),16.0/9.0):
			push_error("A captura UHD exige uma janela 16:9.")
			return
		Gfx.target = 0
		Gfx.scale = 1.0
		Gfx._rescale(vp)
		vp.global_canvas_transform = original.scaled(Vector2(3840,2160)/Vector2(get_tree().root.size))
		RenderingServer.viewport_set_size(vp.get_viewport_rid(),3840,2160)
	RenderingServer.force_draw(false)
	var path := out_dir.path_join("m_%s.jpg" % tl.replace(":", "_"))
	var frame := vp.get_texture().get_image()
	if uhd:
		vp.global_canvas_transform = original
		if frame.get_size() != Vector2i(3840,2160) or vp.scaling_3d_scale != 1.0:
			push_error("Tamanho ou escala de cena incorreta na captura UHD.")
			return
	if frame.save_jpg(path, 0.95 if uhd else 0.9) != OK:
		push_error("Falha ao gravar a foto " + path)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
