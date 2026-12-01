extends Node
## Capturas rápidas das telas principais, nos modos escuro e claro, para revisar o visual.
## xvfb-run godot --path . --resolution 720x1280 --script res://tools/design_shots.gd -- --out=DIR

var out_dir := ""
var shots := false
var lang := ""
## --tablet: simula um tablet (escala menor da interface); --prefix=: só as telas principais,
## no modo escuro, com esse prefixo no nome (capturas de paisagem e tablet).
var tablet := false
var prefix := ""
## --only=rota,rota:aba,...: só essas telas (depois de --rounds=N rodadas jogadas), modo escuro.
var only := ""
## --nt=BRA: o técnico também comanda essa seleção (telas de seleções e uniforme da seleção).
var nt := ""
var rounds := 3
## --seasons=N: joga N temporadas inteiras (com o fim de temporada) antes das rodadas.
var seasons := 0
## Com --only: modo claro, clube pelo nome (parte do nome basta) e tingimento do fundo (-1 = o salvo).
var light := false
## Dados feios de propósito (nomes enormes, clube de nome comprido, lesão, suspensão,
## empréstimo), só em memória, para testar colisões e cortes.
var ugly := false
var club_name := ""
var tint := -1


func _ready() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
	var deadline := Time.get_ticks_msec() + 180000
	while GameManager.is_busy() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await _frames(4)
	var t := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < t:
		await get_tree().process_frame
	print("[tela] ", shot_name)
	if not shots:
		return
	RenderingServer.force_draw() # Capture even when Windows occludes the review window.
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, shot_name])


func _screen() -> BaseScreen:
	return UIManager.current()


func _scroll(px: int) -> void:
	var s := _screen().scroll()
	if s != null:
		s.scroll_vertical = px


func _run() -> void:
	await _frames(2)
	if lang != "":
		I18n.apply(lang)
	UILayout.force_tablet = tablet
	get_tree().root.content_scale_factor = UILayout.device_scale()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(10)
	if only != "":
		await _only_pass()
		get_tree().quit()
		return
	await _shot(prefix + "01_menu")
	UIManager.push("new_career")
	await _frames(8)
	await _shot(prefix + "02_nova_carreira_1")
	var nc := _screen()
	nc.set("_step", 1)
	nc.call("_build")
	await _shot(prefix + "02_nova_carreira_2")
	var until := Time.get_ticks_msec() + 30000
	while nc.get("_world") == null and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	nc.set("_step", 2)
	nc.call("_build")
	await _frames(4)
	var nw: GameWorld = nc.get("_world")
	if nw != null:
		nc.set("_selected", nw.clubs_in_league("BRA1")[3].id)
		nc.call("_build")
	await _shot(prefix + "02_nova_carreira_3")
	UIManager.back()
	await _frames(4)
	var w := WorldGenerator.generate(WorldGenerator.DEFAULT_SEED, "padrao")
	var club_id := -1
	for c: Club in w.clubs_in_league("BRA1"):
		if c.archetype == "tradicional_decadente" or club_id < 0:
			club_id = c.id
	AppSettings.tutorial_done = true
	GameManager.start_career(w, club_id, "Murilo", GameWorld.DIFF_NORMAL, 5)
	GameManager.save_now()
	UIManager.goto("welcome")
	await _frames(8)
	await _shot(prefix + "03_boas_vindas")
	UIManager.push("load")
	await _frames(8)
	await _shot(prefix + "03b_carregar")
	UIManager.goto("settings")
	await _frames(8)
	await _shot(prefix + "03c_opcoes")
	if prefix != "":
		await _wide_pass(w)
		get_tree().quit()
		return
	for mode in ["claro", "escuro"]:
		AppSettings.theme_mode = AppSettings.THEME_LIGHT if mode == "claro" else AppSettings.THEME_DARK
		UIManager.apply_look()
		await _pass(w, mode)
	get_tree().quit()


func _pass(w: GameWorld, m: String) -> void:
	UIManager.goto("hub")
	await _frames(8)
	UIManager.close_all_modals()
	await _shot(m + "_04_hub")
	_scroll(1100)
	await _shot(m + "_04b_hub_rolado")
	UIManager.goto("squad")
	await _frames(8)
	await _shot(m + "_05_elenco")
	var star: Player = null
	for p in w.squad(w.user_club()):
		if star == null or p.ovr_f > star.ovr_f:
			star = p
	UIManager.push("player", {"id": star.id})
	await _frames(8)
	await _shot(m + "_06_perfil")
	_scroll(900)
	await _shot(m + "_06b_perfil_rolado")
	UIManager.goto("club")
	await _frames(8)
	await _shot(m + "_19_clube")
	_scroll(1000)
	await _shot(m + "_19b_clube_rolado")
	UIManager.goto("table")
	await _frames(8)
	await _shot(m + "_14_tabela")
	UIManager.goto("market")
	await _frames(8)
	await _shot(m + "_17_mercado")
	if m == "escuro":
		UIManager.goto("hub")
		UIManager.push("prematch")
		await _frames(8)
		await _shot(m + "_07_pre_jogo")
		GameManager.begin_match()
		UIManager.replace("match")
		await _frames(12)
		var ms := _screen()
		UIManager.close_all_modals()
		ms.call("_drain", false)
		ms.set("_pace", 2)
		var t := Time.get_ticks_msec() + 2500
		while Time.get_ticks_msec() < t:
			await get_tree().process_frame
		await _shot(m + "_08_partida")


func _wide_pass(w: GameWorld) -> void:
	UIManager.goto("hub")
	await _frames(10)
	UIManager.close_all_modals()
	await _shot(prefix + "04_hub")
	UIManager.goto("squad")
	await _frames(8)
	await _shot(prefix + "05_elenco")
	var star: Player = null
	for p in w.squad(w.user_club()):
		if star == null or p.ovr_f > star.ovr_f:
			star = p
	UIManager.push("player", {"id": star.id})
	await _frames(8)
	await _shot(prefix + "06_perfil")
	UIManager.goto("club")
	await _frames(8)
	await _shot(prefix + "19_clube")
	UIManager.goto("table")
	await _frames(8)
	await _shot(prefix + "14_tabela")
	UIManager.goto("market")
	await _frames(8)
	await _shot(prefix + "17_mercado")
	UIManager.goto("hub")
	UIManager.push("prematch")
	await _frames(8)
	await _shot(prefix + "07_pre_jogo")
	GameManager.begin_match()
	UIManager.replace("match")
	await _frames(12)
	var ms := _screen()
	UIManager.close_all_modals()
	ms.call("_drain", false)
	ms.set("_pace", 2)
	var t := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < t:
		await get_tree().process_frame
	await _shot(prefix + "08_partida")


func _only_pass() -> void:
	var w: GameWorld
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--reuse-save="):
			w = SaveManager.load_world(int(arg.substr(13)))
	if w == null:
		w = WorldGenerator.generate(WorldGenerator.DEFAULT_SEED, "padrao")
	var club_id := -1
	for c: Club in w.clubs_in_league("BRA1"):
		if c.archetype == "tradicional_decadente" or club_id < 0:
			club_id = c.id
	if club_name != "":
		# Nome exato primeiro ("Remo" não pode cair na Cremonese); senão, parte do nome.
		var partial := -1
		for c: Club in w.clubs:
			if c.name.to_lower() == club_name.to_lower():
				partial = c.id
				break
			if partial < 0 and c.name.to_lower().contains(club_name.to_lower()):
				partial = c.id
		if partial >= 0:
			club_id = partial
	AppSettings.tutorial_done = true
	AppSettings.color_source = 1
	if tint >= 0:
		AppSettings.bg_tint = tint
	AppSettings.theme_mode = AppSettings.THEME_LIGHT if light else AppSettings.THEME_DARK
	GameManager.start_career(w, club_id, "Murilo", GameWorld.DIFF_NORMAL, 5)
	if nt != "":
		NationalCoach.accept(w, nt, true)
	UIManager.apply_look()
	for _s in seasons:
		var guard := 0
		while not GameManager.season_over() and guard < 400:
			guard += 1
			var rep := GameManager.play_instant()
			if rep.is_empty():
				GameManager.advance_to_end()
			if guard % 10 == 0:
				await _frames(1)
		GameManager.end_season()
		await _frames(2)
	for i in rounds:
		GameManager.play_instant()
		await _frames(2)
	GameManager.save_blocking()
	UIManager.goto("hub")
	# Avisos de conquista das rodadas simuladas não entram nas capturas (cobririam as telas).
	w.pending_achievements.clear()
	var banner := get_tree().root.get_node_or_null("AchievementBanner")
	if banner != null:
		banner.queue_free()
	await _frames(6)
	UIManager.close_all_modals()
	if ugly:
		_uglify(w)
	# Capturas de layout sem avisos de conquista pendentes por cima (o aviso tem captura própria).
	w.pending_achievements.clear()
	for b in ["AchievementBanner", "AchievementBannerDone"]:
		var n := get_tree().root.get_node_or_null(b)
		if n != null:
			n.queue_free()
	for spec in only.split(","):
		if spec == "!promo":
			await _promo_match()
			continue
		if spec.begins_with("!pace="):
			await _pace_time(int(spec.substr(6)))
			continue
		if spec == "!maps":
			await _maps_match()
			continue
		if spec == "!plan":
			await _plan_shot(w)
			continue
		if spec == "!board":
			await _board_shot(w)
			continue
		if spec == "!taps":
			await _tap_check(w)
			continue
		if spec == "!nametap":
			await _name_tap_check(w)
			continue
		if spec.begins_with("!lineup"):
			await _lineup_check(w, spec.get_slice("=", 1) if spec.contains("=") else "C:4-3-3|1=RM,9=RW")
			continue
		if spec.begins_with("~article"):
			await _article_shot(w, spec.substr(9))
			continue
		if spec.begins_with("~"):
			await _dialog_shot(w, spec.substr(1))
			continue
		var pages := 2
		if spec.contains("@"):
			pages = int(spec.get_slice("@", 1))
			spec = spec.get_slice("@", 0)
		var parts := spec.split(":")
		var route := parts[0]
		var args := {}
		if parts.size() > 1:
			args["tab"] = parts[1]
		if route == "player":
			var star: Player = null
			for p in w.squad(w.user_club()):
				if star == null or p.ovr_f > star.ovr_f:
					star = p
			args["id"] = star.id
		if route == "editor_player":
			# Editor com o melhor jogador do elenco aberto (cartão de aparência)
			route = "editor"
			var best: Player = null
			for p in w.squad(w.user_club()):
				if best == null or p.ovr_f > best.ovr_f:
					best = p
			args = {"player": best.id}
		if route == "coach":
			var u2 := w.user_club()
			for oc: Club in w.clubs_in_league(u2.league_id):
				if oc.id != u2.id:
					args = {"club": oc.id}
					break
		if route == "kit" and nt != "":
			args["nation"] = nt
		if route == "compare":
			var sq := w.squad(w.user_club())
			sq.sort_custom(func(a, b): return a.overall > b.overall)
			args = {"a": sq[0].id, "b": sq[1].id}
		if route == "market" and String(args.get("tab", "")) == "scout" and Scouting.reports(w).is_empty() and Scouting.can_send(w):
			# Relatórios para a captura: uma missão aberta (qualquer setor, origem e idade).
			Scouting.send_mission(w, "all", -1, 99)
		if route == "rivalry":
			var u := w.user_club()
			args = {"a": u.id, "b": int(u.rivals[0]) if not u.rivals.is_empty() else w.clubs_in_league(u.league_id)[0].id}
		if route in UIManager.TABS:
			UIManager.goto(route, args)
		else:
			UIManager.goto("hub")
			await _frames(2)
			UIManager.push(route, args)
		await _frames(8)
		UIManager.close_all_modals()
		for prop in ["_deep_open", "_extras_open"]:
			if prop in _screen():
				_screen().set(prop, true)
				_screen().refresh()
		await _frames(4)
		var shot_name := prefix + spec.replace(":", "_")
		await _shot(shot_name)
		var sc := _screen().scroll()
		for pg in range(1, pages):
			if sc == null or sc.scroll_vertical + sc.size.y >= sc.get_v_scroll_bar().max_value - 20:
				break
			sc.scroll_vertical = int(sc.size.y * 0.85 * pg)
			await _shot(shot_name + "_" + "bcdefghij"[pg - 1])


## Quanto tempo uma partida inteira leva num ritmo (AppSettings.SPEED_*), sem capturas no meio.
func _pace_time(speed: int) -> void:
	AppSettings.match_speed = speed
	GameManager.begin_match()
	UIManager.goto("match")
	await _frames(12)
	UIManager.close_all_modals()
	var screen := _screen()
	var sim: MatchSimulation = screen.get("_sim")
	screen.call("_drain", false)
	var t0 := Time.get_ticks_msec()
	var frames := 0
	var hot := 0
	var last := -1
	while not bool(screen.get("_done")) and Time.get_ticks_msec() < t0 + 600000:
		await get_tree().process_frame
		frames += 1
		var key := sim.half * 1000 + sim.minute
		if key != last:
			last = key
			if bool(screen.get("_hl_hot")):
				hot += 1
		if bool(screen.get("_halftime")):
			UIManager.close_all_modals()
			screen.call("_start_second_half")
		elif UIManager.has_modal():
			UIManager.close_all_modals() # ordem dos pênaltis numa copa: segue com a automática
	var secs := float(Time.get_ticks_msec() - t0) / 1000.0
	if OS.has_environment("MAPS_DEBUG"):
		for ev: Dictionary in sim.events:
			if int(ev["t"]) in MatchMaps.SHOT_EVENTS:
				print("[ev] ", ev)
		for sh: Dictionary in MatchMaps.shots(sim.events, 99):
			print("[chute] ", sh)
	print("[ritmo] %s: %.1f s, %d quadros (%.0f por segundo), %d minutos encenados, placar %d x %d" % [
		AppSettings.SPEED_NAMES[speed], secs, frames, frames / maxf(0.1, secs), hot, sim.score[0], sim.score[1]])
	UIManager.close_all_modals()
	UIManager.goto("hub")
	await _frames(6)
	GameManager.play_instant()
	await _frames(4)


## Partida nos melhores momentos: um lance perigoso encenado, o intervalo com o mapa do jogo, a
## aba de números (finalizações e calor) e o resumo. Imprime quanto tempo o jogo levou, quantos
## minutos pararam para um lance e confere o mapa de finalizações contra as estatísticas.
## Painel de tática no meio do jogo com duas táticas salvas (troca com um toque).
func _plan_shot(w: GameWorld) -> void:
	var club := w.user_club()
	var a := club.sheet.duplicate_sheet()
	GameModels.save_current(w, a, "Segurar")
	var b := club.sheet.duplicate_sheet()
	b.mentality = TeamSheet.MENT_OFENSIVA
	b.style = TeamSheet.STYLE_PRESSAO
	GameModels.save_current(w, b, "Abafa")
	GameManager.begin_match()
	UIManager.goto("match")
	await _frames(12)
	UIManager.close_all_modals()
	var screen := _screen()
	screen.call("_open_tactics")
	await _frames(8)
	await _shot(prefix + "plan_01_tatica")
	var mine := GameModels.saved(w)
	var sim: MatchSimulation = screen.get("_sim")
	sim.apply_plan(int(screen.get("_user_side")), mine[0])
	screen.call("_render_tactics")
	await _frames(6)
	await _shot(prefix + "plan_02_aplicada")
	UIManager.close_all_modals()


## Prancheta tática: o menu de táticas antes e depois de uma mudança de mentalidade.
func _board_shot(w: GameWorld) -> void:
	UIManager.goto("tactics")
	await _frames(10)
	var screen := _screen()
	var sc: ScrollContainer = screen.call("scroll")
	sc.scroll_vertical = 640
	await _frames(4)
	await _shot(prefix + "board_01")
	w.user_club().sheet.mentality = TeamSheet.MENT_OFENSIVA
	screen.call("refresh")
	await _frames(3)
	sc.scroll_vertical = 640
	await get_tree().create_timer(0.6).timeout
	await _shot(prefix + "board_02")


func _maps_match() -> void:
	AppSettings.match_speed = AppSettings.SPEED_HIGHLIGHTS
	GameManager.begin_match()
	UIManager.goto("match")
	await _frames(12)
	UIManager.close_all_modals()
	var screen := _screen()
	var sim: MatchSimulation = screen.get("_sim")
	screen.call("_drain", false)
	var t0 := Time.get_ticks_msec()
	var deadline := t0 + 420000
	var hot_shot := false
	var half_shot := false
	var stats_shot := false
	var hot_minutes := 0
	var last_min := -1
	while not bool(screen.get("_done")) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var key := sim.half * 1000 + sim.minute
		if key != last_min:
			last_min = key
			if bool(screen.get("_hl_hot")):
				hot_minutes += 1
		if not hot_shot and bool(screen.get("_hl_hot")) and int(screen.get("_pace")) == 0:
			hot_shot = true
			var t := Time.get_ticks_msec() + 1600
			while Time.get_ticks_msec() < t:
				await get_tree().process_frame
			await _shot(prefix + "maps_01_lance")
		if bool(screen.get("_halftime")):
			if not half_shot:
				half_shot = true
				await _shot(prefix + "maps_02_intervalo")
				var modal: Control = UIManager.main.modal_host
				for sc in modal.find_children("*", "ScrollContainer", true, false):
					(sc as ScrollContainer).scroll_vertical = 520
				await _shot(prefix + "maps_03_intervalo_mapa")
			UIManager.close_all_modals()
			screen.call("_start_second_half")
		elif UIManager.has_modal():
			UIManager.close_all_modals()
		if sim.half == 2 and sim.minute >= 70 and not stats_shot:
			stats_shot = true
			screen.call("_set_tab", "stats")
			await _frames(4)
			await _shot(prefix + "maps_04_numeros")
			var tsc: ScrollContainer = screen.get("_tab_scroll")
			if tsc != null:
				tsc.scroll_vertical = 430
			await _shot(prefix + "maps_05_finalizacoes")
			screen.set("_map_mode", "heat%d" % int(screen.get("_user_side")))
			screen.call("_set_tab", "feed")
			screen.call("_set_tab", "stats")
			await _frames(4)
			if tsc != null:
				tsc.scroll_vertical = 430
			await _shot(prefix + "maps_06_calor")
			screen.set("_map_mode", "shots")
			screen.call("_set_tab", "feed")
	var secs := float(Time.get_ticks_msec() - t0) / 1000.0
	print("[mapas] partida em %.1f s, %d minutos com lance encenado" % [secs, hot_minutes])
	var list := MatchMaps.shots(sim.events, 99)
	var per := [0, 0]
	var goals := [0, 0]
	for sh: Dictionary in list:
		if OS.has_environment("MAPS_DEBUG"):
			print("[chute] ", sh)
		per[int(sh["s"])] += 1
		if String(sh["res"]) == "goal":
			goals[int(sh["s"])] += 1
	print("[mapas] finalizações no mapa %d x %d, nas estatísticas %d x %d; gols no mapa %d x %d, placar %d x %d" % [
		per[0], per[1], sim.teams[0].shots, sim.teams[1].shots, goals[0], goals[1], sim.score[0], sim.score[1]])
	if not bool(screen.get("_done")):
		push_error("A partida não terminou no prazo da captura")
		get_tree().quit(1)
		return
	UIManager.close_all_modals()
	await _frames(6)
	await _shot(prefix + "maps_07_resumo")
	var fsc: ScrollContainer = screen.get("_feed_scroll")
	if fsc != null:
		fsc.scroll_vertical = 500
	await _shot(prefix + "maps_08_resumo_mapa")
	UIManager.goto("hub")
	await _frames(6)


## Formação personalizada (padrão: o caso dos prints, LD virou MD e o centroavante virou PD):
## pré-jogo e partida em alguns momentos, para conferir que ninguém fica em cima de ninguém.
func _promo_match() -> void:
	GameManager.begin_match()
	UIManager.goto("match")
	await _frames(12)
	UIManager.close_all_modals()
	var screen := _screen()
	var sim: MatchSimulation = screen.get("_sim")
	sim.team_talk(int(screen.get("_user_side")), "motivar")
	screen.call("_drain", false)
	screen.set("_pace", 2)
	var deadline := Time.get_ticks_msec() + 120000
	var captured := false
	var field_captured := false
	while not bool(screen.get("_done")) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		if not field_captured and sim.minute >= 5:
			field_captured = true
			await _shot(prefix + "01_partida")
		var overlay: GoalOverlay = screen.get("_overlay")
		if not captured and overlay != null and overlay.is_playing():
			captured = true
			await get_tree().create_timer(0.25).timeout
			await _shot(prefix + "02_gol")
		if bool(screen.get("_halftime")):
			UIManager.close_all_modals()
			screen.call("_start_second_half")
	if not bool(screen.get("_done")):
		push_error("Promo match did not finish within the capture deadline")
		get_tree().quit(1)
		return
	UIManager.close_all_modals()
	UIManager.goto("hub")
	await _frames(6)
	GameManager.save_blocking()


func _lineup_check(w: GameWorld, fname: String) -> void:
	var club := w.user_club()
	club.sheet = ClubAI.auto_sheet(w, club, fname)
	UIManager.goto("hub")
	await _frames(2)
	UIManager.push("prematch")
	await _frames(8)
	UIManager.close_all_modals()
	await _shot(prefix + "lineup_pre")
	_scroll(400)
	await _shot(prefix + "lineup_pre_b")
	GameManager.begin_match()
	UIManager.replace("match")
	await _frames(12)
	var ms := _screen()
	UIManager.close_all_modals()
	ms.call("_drain", false)
	await _shot(prefix + "lineup_kickoff")
	ms.set("_pace", 2)
	for k in 4:
		var t := Time.get_ticks_msec() + 4000
		while Time.get_ticks_msec() < t:
			await get_tree().process_frame
		await _shot(prefix + "lineup_match_%d" % k)


## Diálogos e folhas por cima do hub (~confirm, ~event, ~sim, ~tutorial, ~buy, ~talk, ~toast).
func _dialog_shot(w: GameWorld, kind: String) -> void:
	UIManager.close_all_modals()
	UIManager.goto("hub")
	await _frames(6)
	UIManager.close_all_modals()
	var u := w.user_club()
	# ~event=tipo: monta um evento desse tipo (EventManager.KINDS) para a captura.
	if kind.begins_with("event="):
		if kind.begins_with("event=youth_"):
			# Dilemas da base: prepara um garoto de 16+ com o assédio, a saudade e o pai do caso.
			YouthManager.ensure_academy(w)
			for kp: Player in w.academy.values():
				if kp.age(w.year) >= 16:
					var e := YouthLife.of(w, kp)
					e["ag"] = 75.0
					e["hs"] = 60.0
					e["fm"] = "pai"
					break
		var ev := EventManager._build(w, kind.substr(6))
		if ev.is_empty():
			print("evento sem candidato: ", kind.substr(6))
			return
		ev["id"] = 9000 + w.events.size()
		ev["turn"] = w.current_turn()
		ev["exp"] = w.current_turn() + EventManager.LIFETIME
		w.events.append(ev)
		EventDialog.open(ev)
		await _frames(8)
		await _shot(prefix + "event_" + kind.substr(6))
		UIManager.close_all_modals()
		return
	match kind:
		"launch":
			# Lançamento dos uniformes: cada camisa vestida por um jogador
			SocialPost.show_launch(w)
			await _frames(30)
			await _shot(prefix + "launch")
			UIManager.close_all_modals()
			return
		"kid":
			# Ficha de um garoto da base (Vida na base: contrato, família, corpo).
			YouthManager.ensure_academy(w)
			var kid: Player = null
			for kp: Player in w.academy.values():
				if kp.age(w.year) >= 16 and (kid == null or kp.potential > kid.potential):
					kid = kp
			UIManager.goto("academy")
			await _frames(8)
			_screen().call("_actions", kid)
			await _frames(8)
			await _shot(prefix + "kid")
			UIManager.close_all_modals()
			return
		"interview":
			# Entrevista de emprego (JobMarket): marca a entrevista num clube da liga e abre a conversa.
			var target: Club = null
			for oc: Club in w.clubs_in_league(u.league_id):
				if oc.id != u.id and (target == null or oc.reputation > target.reputation):
					target = oc
			JobMarket.data(w)["apps"][target.id] = {"y": w.year, "st": "ent"}
			TalkDialog.open("interview", target.id)
			await _frames(8)
			await _shot(prefix + "interview")
			UIManager.close_all_modals()
			return
		"models":
			UIManager.goto("tactics")
			await _frames(8)
			_screen().call("_models_sheet")
			await _frames(8)
			await _shot(prefix + "models")
			UIManager.close_all_modals()
			return
		"unemployed":
			JobMarket.resign(w)
			UIManager.goto("hub")
			await _frames(8)
			await _shot(prefix + "unemployed_hub")
			UIManager.push("jobs")
			await _frames(8)
			await _shot(prefix + "unemployed_jobs")
			return
		"confirm":
			UIManager.confirm("Apagar o espaço 2?", "Isso apaga o Coritiba para sempre, incluindo a cópia de segurança.", "Apagar", func(): pass)
		"event":
			var evs := EventManager.pending(w)
			if evs.is_empty():
				return
			EventDialog.open(evs[0])
		"sim":
			SimDialog.open(func(): pass)
		"simdone", "simdone3":
			SimDialog.start(SimDialog.MODE_GAMES, 3 if kind == "simdone3" else 1, func(): pass)
			var until := Time.get_ticks_msec() + 60000
			while Time.get_ticks_msec() < until:
				await _frames(4)
				var done := false
				for n in get_tree().root.find_children("*", "", true, false):
					if n is SimDialog and not bool(n.get("_running")):
						done = true
				if done:
					break
			await _frames(6)
		"tutorial":
			Tutorial.show_all()
		"buy":
			for c: Club in w.clubs_in_league(u.league_id):
				if c.id != u.id:
					var sq := w.squad(c)
					sq.sort_custom(func(a, b): return a.overall > b.overall)
					Negotiation.open(w, sq[0], "buy", func(): pass)
					break
		"talk":
			TalkDialog.open("board", -1)
		"training", "training_st":
			var sq := w.squad(u)
			sq.sort_custom(func(a, b): return a.age(w.year) < b.age(w.year))
			var yp: Player = sq[0]
			yp.train["ld"] = 2
			var opts := PlayStyle.options_for(yp)
			for e: Dictionary in opts:
				if String(e["k"]) != String(PlayStyle.primary(yp)["k"]):
					TrainingManager.set_style_target(yp, String(e["k"]))
					break
			TrainingSheet.open(yp, Callable(), "st" if kind == "training_st" else "")
		"nav":
			NavMenu.open()
		"focus":
			# Contorno de foco de teclado: o primeiro botão visível da tela recebe foco.
			for b in _screen().find_children("*", "Button", true, false):
				if (b as Button).is_visible_in_tree() and (b as Button).focus_mode != Control.FOCUS_NONE:
					(b as Button).grab_focus()
					print("[tela] foco em: ", (b as Button).text, " ", (b as Button).theme_type_variation, " dono=", _screen().get_viewport().gui_get_focus_owner())
					break
		"toast":
			UIManager.toast("Proposta enviada. A resposta chega na próxima rodada.", UIColors.GREEN)
		"renew", "renew_terms":
			# Renovação com o melhor do elenco (documento do contrato com o retrato no topo)
			var best: Player = null
			for p0: Player in w.squad(u):
				if best == null or p0.ovr_f > best.ovr_f:
					best = p0
			Negotiation.open(w, best, "renew", func(): pass)
			await _frames(2)
			var rn: Negotiation = Negotiation.last
			if rn != null and kind == "renew_terms":
				rn.terms_tab = "extra"
				rn._render()
		"buy_cond", "buy_terms", "buy_loan", "buy_talk":
			for c: Club in w.clubs_in_league(u.league_id):
				if c.id != u.id and not u.is_rival(c.id):
					var sq := w.squad(c)
					sq.sort_custom(func(a, b): return a.overall > b.overall)
					Negotiation.open(w, sq[2], "buy", func(): pass)
					break
			await _frames(2)
			var neg: Negotiation = Negotiation.last
			if neg != null:
				match kind:
					"buy_cond":
						neg.buy_tab = "cond"
						neg.deal["inst"] = 2
						neg.deal["addon"] = 0.2
					"buy_terms":
						neg.agreed_fee = neg.fee
						neg.wage = TransferManager.wage_ask(w, neg.p, u)
						neg.terms_tab = "extra"
						neg.deal["abl"] = 1
						neg.deal["role"] = Player.STATUS_ROTATION
					"buy_loan":
						neg.loan_mode = true
						neg.loan_terms = {"kind": "obl", "ws": 0.75}
					"buy_talk":
						u.transfer_budget = maxi(u.transfer_budget, 200_000_000)
						neg.fee = Valuation.round_value(TransferManager.asking_price(w, neg.p) * 0.86)
						neg._send_bid()
						neg.fee = Valuation.round_value(neg.fee * 1.04)
						neg._send_bid()
				neg._render()
		"offer":
			var sq2 := w.squad(u)
			sq2.sort_custom(func(a, b): return a.age(w.year) < b.age(w.year))
			var r := TransferManager.shop_player(w, sq2[0])
			if TransferManager.pending_offers(w).is_empty():
				var o := TransferOffer.new()
				o.id = w.next_offer_id
				w.next_offer_id += 1
				o.player_id = sq2[0].id
				o.buyer_id = w.clubs_in_league("POR1")[0].id
				o.seller_id = u.id
				o.fee = Valuation.round_value(sq2[0].value * 1.1)
				o.max_fee = int(o.fee * 1.25)
				o.created_day = w.current_turn()
				o.expires_day = w.current_turn() + 2
				w.offers.append(o)
			for o: TransferOffer in w.offers:
				if o.is_pending():
					o.inst = 3
					o.addon = Valuation.round_value(o.fee * 0.15)
					break
			UIManager.goto("market", {"tab": "offers"})
			await _frames(6)
			print("[tela] propostas: ", r["msg"])
		"kid":
			UIManager.push("academy")
			await _frames(6)
			var kids := YouthManager.academy(w)
			kids.sort_custom(func(a, b): return a.stats[Player.S_APPS] > b.stats[Player.S_APPS])
			_screen().call("_actions", kids[0])
		"coach":
			UIManager.push("academy", {"tab": "staff"})
			await _frames(6)
			_screen().call("_coach_picker", YouthManager.CAT_U20)
	await _shot(prefix + "dlg_" + kind)
	UIManager.close_all_modals()


## Matéria completa aberta por cima do portal: ~article (a mais recente com blocos de dados) ou
## ~article:categoria / ~article:chave (a mais recente daquela categoria ou com aquela chave na mídia).
func _article_shot(w: GameWorld, what: String) -> void:
	UIManager.close_all_modals()
	UIManager.goto("hub")
	await _frames(2)
	UIManager.push("news")
	await _frames(6)
	var pick: NewsEvent = null
	for i in range(w.news.size() - 1, -1, -1):
		var n: NewsEvent = w.news[i]
		var ok := n.category == what or n.media.has(what)
		if what == "":
			var blocks := NewsExtras.blocks(w, n)
			ok = not blocks.is_empty()
			for b: Control in blocks:
				b.free()
		if ok:
			pick = n
			break
	if pick == null:
		print("[tela] sem notícia para ", what)
		return
	UIManager.show_modal(NewsRow.article(w, pick), true)
	await _frames(6)
	await _shot(prefix + "article_" + (what if what != "" else "any"))
	UIManager.close_all_modals()


func _uglify(w: GameWorld) -> void:
	var sq := w.squad(w.user_club())
	sq.sort_custom(func(a, b): return a.ovr_f > b.ovr_f)
	var names := [["Trenton", "Alexandre-Arnaldo"], ["João Pedro", "da Silva Oliveira Albuquerque"], ["Maximiliano", "Wojciechowski-Bergkamp"]]
	for i in mini(names.size(), sq.size()):
		var p: Player = sq[i]
		p.first_name = names[i][0]
		p.last_name = names[i][1]
		p.known_as = ""
	if sq.size() > 5:
		sq[3].injury_weeks = 6
		sq[3].injury_name = "Lesão muscular na coxa"
		sq[4].suspension = 2
		sq[5].contract_end = w.year
		sq[5].wage = 1_450_000
	var opp_ids := w.clubs_in_league(w.user_club().league_id)
	for c: Club in opp_ids.slice(0, 3):
		if not w.is_user_club(c.id):
			c.short_name = "Gimnasia y Esgrima de La Plata"
			c.name = "Club de Gimnasia y Esgrima de La Plata Sur"
			break
	var nf := FixtureManager.next_fixture_for(w, w.user_club_id)
	if nf != null:
		var o := w.club(nf.opponent_of(w.user_club_id))
		o.short_name = "Sportverein Mönchenwaldbach"
		o.name = "Sportverein Mönchenwaldbach 1900 e.V."


## !taps: toque simulado (aperta, treme alguns px como um dedo, solta) em cada botão visível das
## telas principais. Conta quantos dispararam e mede quanto o "apertar" custa (tudo o que roda em
## _input antes da GUI: rolagem por arrasto, foco...). Toque que não dispara = clique ruim.
func _tap_check(w: GameWorld) -> void:
	var routes := ["hub", "squad", "tactics", "market", "club", "player", "training", "table", "inbox"]
	var total := 0
	var ok := 0
	var worst_us := 0
	var sum_us := 0
	for route in routes:
		var fails: Array = []
		var n_route := 0
		for i in 14:
			await _open_route(w, route)
			var targets := _tap_targets()
			if i >= targets.size():
				break
			var b: BaseButton = targets[i]
			var label := _btn_label(b)
			var fired := [false]
			b.pressed.connect(func(): fired[0] = true, CONNECT_ONE_SHOT)
			var pos := b.get_global_rect().get_center()
			var t0 := Time.get_ticks_usec()
			_mouse(pos, true)
			var dt := Time.get_ticks_usec() - t0
			worst_us = maxi(worst_us, dt)
			sum_us += dt
			await get_tree().process_frame
			var j := float(OS.get_environment("TAP_JITTER")) if OS.get_environment("TAP_JITTER") != "" else 6.0
			_move(pos + Vector2(j * 0.6, j * 0.5))
			await get_tree().process_frame
			_move(pos + Vector2(j, j * 0.8))
			await get_tree().process_frame
			_mouse(pos + Vector2(j, j * 0.8), false)
			await _frames(2)
			total += 1
			n_route += 1
			if fired[0]:
				ok += 1
			else:
				fails.append(label)
			UIManager.close_all_modals()
		print("[toque] %s: %d alvos, falharam %d %s" % [route, n_route, fails.size(), str(fails)])
	await _name_tap_check(w)
	# Arrasto: começar em cima de uma linha e subir 160 px tem de rolar e não disparar nada.
	for route in ["squad", "hub", "inbox"]:
		await _open_route(w, route)
		var tg := _tap_targets()
		var sc := _screen().scroll()
		if tg.is_empty() or sc == null:
			continue
		var b2: BaseButton = tg[tg.size() / 2]
		var hit := [false]
		b2.pressed.connect(func(): hit[0] = true, CONNECT_ONE_SHOT)
		var p0 := b2.get_global_rect().get_center()
		var before := sc.scroll_vertical
		_mouse(p0, true)
		for k in 8:
			await get_tree().process_frame
			_move(p0 - Vector2(0, 20 * (k + 1)))
		_mouse(p0 - Vector2(0, 160), false)
		await _frames(3)
		print("[toque] arrasto em %s: rolou %d px, disparou botão: %s" % [route, sc.scroll_vertical - before, hit[0]])
	print("[toque] TOTAL %d/%d dispararam; apertar custa em média %d µs, pior %d µs" % [ok, total, sum_us / maxi(1, total), worst_us])


## Elenco: tocar em qualquer ponto da coluna do nome (retrato, nome, selos) abre o jogador.
func _name_tap_check(w: GameWorld) -> void:
	# Elenco: tocar em qualquer ponto da coluna do nome (retrato, nome, selos) abre o jogador.
	await _open_route(w, "squad")
	var name_ok := 0
	var name_total := 0
	var name_fail: Array = []
	for row_i in 6:
		for fx in [0.12, 0.45, 0.8]:
			await _open_route(w, "squad")
			var taps: Array = _screen().find_children("*", "Button", true, false).filter(func(b):
				return b.theme_type_variation == &"RowOverlay" and b.is_visible_in_tree() and b.get_global_rect().size.x < 400.0)
			if row_i >= taps.size():
				break
			var tb: Button = taps[row_i]
			var r: Rect2 = tb.get_global_rect()
			var pos := r.position + Vector2(r.size.x * fx, r.size.y * 0.5)
			var before_screen := UIManager.current()
			_mouse(pos, true)
			await get_tree().process_frame
			var j := float(OS.get_environment("TAP_JITTER")) if OS.get_environment("TAP_JITTER") != "" else 6.0
			_move(pos + Vector2(j * 0.6, j * 0.5))
			await get_tree().process_frame
			_mouse(pos + Vector2(j, j * 0.8), false)
			await _frames(3)
			name_total += 1
			if UIManager.current() != before_screen and UIManager.current().screen_name == "player":
				name_ok += 1
			else:
				name_fail.append("linha %d em %d%%" % [row_i, int(fx * 100)])
	print("[toque] elenco, coluna do nome: %d/%d abriram o jogador %s" % [name_ok, name_total, str(name_fail)])


func _open_route(w: GameWorld, route: String) -> void:
	UIManager.close_all_modals()
	var args := {}
	if route == "player":
		var sq := w.squad(w.user_club())
		args = {"id": sq[0].id}
	if route in UIManager.TABS:
		UIManager.goto(route, args)
	else:
		UIManager.goto("hub")
		await _frames(2)
		UIManager.push(route, args)
	await _frames(6)
	var sc := _screen().scroll()
	if sc != null:
		sc.scroll_vertical = 0
	await _frames(2)


## Botões habilitados e visíveis dentro da área útil da tela atual, de cima para baixo.
func _tap_targets() -> Array:
	var out: Array = []
	var vr := get_viewport().get_visible_rect()
	var sc := _screen().scroll()
	var clip: Rect2 = sc.get_global_rect() if sc != null else vr
	for n in _screen().find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.disabled or not b.is_visible_in_tree() or b.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			continue
		var r := b.get_global_rect()
		if r.size.x < 8 or r.size.y < 8:
			continue
		var c := r.get_center()
		if not clip.has_point(c) or not vr.has_point(c):
			continue
		out.append(b)
	out.sort_custom(func(a: BaseButton, b2: BaseButton): return a.get_global_rect().position.y < b2.get_global_rect().position.y)
	return out


func _btn_label(b: BaseButton) -> String:
	if b is Button and (b as Button).text != "":
		return (b as Button).text.left(24)
	var lbl := b.get_parent().find_child("*", true, false) if b.get_parent() != null else null
	for l in b.get_parent().get_parent().find_children("*", "Label", true, false) if b.get_parent() != null and b.get_parent().get_parent() != null else []:
		return "linha: " + (l as Label).text.left(20)
	return b.name


func _mouse(pos: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.position = pos
	e.global_position = pos
	_last_pos = pos
	get_viewport().push_input(e, true)


var _last_pos := Vector2.ZERO


func _move(pos: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = pos
	e.global_position = pos
	e.relative = pos - _last_pos
	_last_pos = pos
	get_viewport().push_input(e, true)
