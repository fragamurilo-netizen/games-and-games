extends Node
## Fotos dos menus: percorre as telas do jogo. --telas=menu,pais,lista:arco,...
func _ready() -> void:
	var g: Node = (load("res://scripts/core/game.gd") as Script).new()
	get_tree().root.add_child.call_deferred(g)
	var telas := "titulo,menu,pais,programa,quadro,lista,recordes,opcoes,carrega,resultado,cerimonia"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--telas="):
			telas = s.substr(8)
	var t0 := Time.get_ticks_msec()           # o estádio do fundo é montado em segundo plano
	while g.back_ath.size() < 4 and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	seed(5)
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--marca="):
			Ctl.pad = true
			Ctl.icons = int(s.substr(8))
	for tl in telas.split(","):
		g.t = 3.0
		if tl in ["programa", "quadro"]:
			if g.games().is_empty():
				g.new_games("BRA")
				g.end_day()
				g.end_day()
		if tl in ["carrega", "resultado", "cerimonia"]:
			g.ev = Roster.event("100m")
			g.people = Roster.make(g.ev, "BRA", 5)
			g.results = Roster.simulate(g.ev, 5, "BRA")
			g.results.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["p"]["eu"])
			for k in g.results.size():
				g.results[k]["txt"] = Sport.fmt_time(9.8 + k * 0.04)
		if tl.begins_with("perfil"):
			# apresentação de uma prova com a ficha de um atleta: perfil:PROVA:N
			var q := tl.split(":")
			g.ev = Roster.event(q[1] if q.size() > 1 else "100m")
			g.people = Roster.make(g.ev, "BRA", 5)
			g.mode = "livre"
			g._clear_scene()
			g.state = "carrega"
			await g._load_event()
			var n := int(q[2]) if q.size() > 2 else 0
			g.sport.destaque = n
			g.sport.destaque_cam = n > 0
			g.set_process(false)          # na placa por software cada quadro leva um segundo: o tempo passa sem desenhar
			for i in 80:
				g.sport.step(1.0 / 30.0)
			for i in 3:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("/tmp/m_%s.jpg" % tl.replace(":", "_"), 0.9)
			g.set_process(true)
			g.sport.queue_free()
			g.sport = null
			continue
		if tl.begins_with("cerimonia"):
			# cerimonia ou cerimonia:SEGUNDOS: a premiação no instante pedido
			if g.state != "cerimonia":
				await g._ceremony()
			var until := float(tl.get_slice(":", 1)) if tl.contains(":") else 6.0
			g.set_process(false)
			while g.t < until:
				g.t += 1.0 / 30.0
				g._menus(1.0 / 30.0)
				for a: Node in g.back_ath:
					if a.has_method("_process"):
						a._process(1.0 / 30.0)
			for i in 3:
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_jpg("/tmp/m_%s.jpg" % tl.replace(":", "_"), 0.9)
			g.set_process(true)
			continue
		elif tl.begins_with("lista:"):
			# lista:PROVA mostra a ajuda daquela prova
			g.state = "lista"
			g._regras = false
			for k in DB.sports.size():
				if str(DB.sports[k]["id"]) == tl.get_slice(":", 1):
					g.sel = k
		elif tl == "regras":
			# a lista de provas com o regulamento aberto
			g.state = "lista"
			g._regras = true
			g.sel = 4
		else:
			g.state = tl
		if tl == "pais":
			g.sel = 3
		for i in 2:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("/tmp/m_%s.jpg" % tl.replace(":", "_"), 0.9)
	OS.kill(OS.get_process_id())
