extends Node
## O modo Atleta vivido por dentro, numa carreira de verdade: entra na academia, conversa, treina e fecha a semana.
## godot --script res://tools/design_shots.gd -- --runner=vida_atleta_runner --out=DIR [--pc] [--real] [--cena=academia] [--tier=0..2]
## Somente em perfil de teste. Com uma carreira já salva no perfil, continua dela (mais rápido).
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Creation := preload("res://scripts/ui/screens/new_career_screen.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Origin := preload("res://scripts/systems/athlete_origin.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Arms := preload("res://scripts/systems/athlete_arsenal.gd")
const M := ArenaBowl.METER
var out_dir := "user://vida"
var failures := 0
var photos := 0


func arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + name + "="):
			return a.substr(name.length() + 3)
	return fallback


func check(ok: bool, label: String) -> bool:
	print("ok    " if ok else "FALHA ", label)
	if not ok:
		failures += 1
	return ok


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## Foto do jogo como ele está. Sem tela (headless) só deixa passar os quadros.
func shot(label: String) -> void:
	await frames(3)
	var only := arg("so", "")
	if DisplayServer.get_name() == "headless" or only != "" and not Array(only.split(",")).any(func(k: String) -> bool: return label.begins_with(k)):
		return
	RenderingServer.render_loop_enabled = true
	await frames(1)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	RenderingServer.render_loop_enabled = false
	photos += 1


## Deixa o lugar andar sem desenhar: o relógio do jogo corre, a placa de vídeo descansa.
func run(seconds: float, until := Callable()) -> void:
	var screen := UIManager.current()
	var t := 0.0
	while t < seconds and is_instance_valid(screen):
		t += 0.034
		screen._process(0.034)
		if screen._view != null:
			screen._view._process(0.034)
		if "_talk" in screen and screen._talk.visible:
			screen._talk._process(0.034)
		if until.is_valid() and bool(until.call()):
			break
	await get_tree().process_frame


## Espera de relógio, para tela sem lugar em 3D.
func rest(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _ready() -> void:
	# Só desenha na hora da foto: sem placa de vídeo, quase todo o tempo ia em quadros que ninguém vê.
	RenderingServer.render_loop_enabled = false
	AppSettings.fight_quality = int(arg("quality", "2"))
	AppSettings.reduce_motion = true
	AppSettings.world_real = "--real" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(6)
	await UIManager.screens_ready()
	if arg("cena", "") == "cadastro":
		await _enroll()
		await _bye()
		return
	if GameManager.slot_used(2):
		GameManager.use_slot(2)
		GameManager.load_save()
	else:
		var w := Creation._make_world({"role": "atleta", "real": AppSettings.world_real, "seed": 409})
		var f: Fighter = null
		for c: Fighter in w.fighters.values():
			if c.division == "M70" and Mode.eligible(c) and Matchmaker.bookable(w, c) and not Leagues.signed(c) and w.age_of(c) <= 25 and c.fights() >= 3 and c.team_id >= 0:
				if f == null or c.level() > f.level():
					f = c
		check(f != null and Mode.begin(w, f), "Carreira de atleta")
		GameManager.use_slot(2)
		GameManager.start_career(w)
		GameManager.flush()
	UIManager.restart_career()
	await frames(4)
	var w := GameManager.world
	print("atleta ", Mode.selected(w).display_name(), " semana ", w.week, " academia ", Day.gym_name(w), " tier ", Day.tier(w))
	match arg("cena", "academia"):
		"academia":
			await _gym()
		"fala":
			await _faces()
		"treino":
			await _drill(arg("treino", "saco"))
		"golpes":
			await _moves()
		"marcas":
			await _brands()
		"escritorio":
			await _office()
		"viradas":
			await _turns()
		"despedida":
			await _farewell()
		"tatame":
			await _tatame()
		"trajetoria":
			await _path()
		"ranking":
			await _ranking()
		"celular":
			await _phone()
		"celular_am":
			await _phone_novice()
		"redes":
			await _social()
		"semana":
			await _week()
		"camp":
			await _camp()
		"promo":
			await _promo()
		"contender":
			await _contender()
		"convite":
			await _invite()
		"poses":
			await _poses()
		"mural":
			await _mural()
		"ginasio":
			await _hall()
		"mesa":
			await _table()
		"camp_amador":
			await _novice_camp()
		"profissional":
			await _pro()
		"casa":
			await _home()
		"fotos_casa":
			await _stills()
		"saida":
			await _leave()
		"nada":
			pass
	await _bye()


## Espera o que ainda roda em segundo plano (retratos, fotos, gravação) antes de fechar.
func _bye() -> void:
	print("fotos ", photos, " falhas ", failures)
	if DisplayServer.get_name() != "headless":
		await get_tree().create_timer(1.5).timeout
	get_tree().quit(1 if failures > 0 else 0)


## Espera os rostos que a tela pediu ficarem prontos.
func faces(most := 14.0) -> void:
	var t0 := Time.get_ticks_msec()
	await frames(4)
	RenderingServer.render_loop_enabled = true
	while Portraits.pending() > 0 and Time.get_ticks_msec() - t0 < most * 1000.0:
		await get_tree().process_frame
	await frames(4)
	RenderingServer.render_loop_enabled = false


## Uma carreira amadora pronta para as telas: atleta criado do zero e --semanas de circuito já vividas.
func _novice() -> Array:
	var w := GameManager.world
	if not check(Am.on(w), "Carreira amadora no perfil (rode antes --cena=cadastro --fim)"):
		return []
	var me := Mode.selected(w)
	for i in int(arg("semanas", "0")):
		var open: Array = Am.calendar(w, me, w.week, w.week + 8).filter(func(ev: Dictionary) -> bool: return Am.gate(w, me, ev) == "")
		if Am.entry(w).is_empty() and not open.is_empty():
			Am.enter(w, me, open[0])
		Am.week(w, me)
		w.week += 1
	return [w, me]


## Um campeonato marcado para hoje, do tipo pedido em --tipo, com o peso de --peso.
func _cup_today(w: GameWorld, f: Fighter) -> void:
	var kind := arg("tipo", "copa")
	var s0 := Am.state(w)
	if (s0.cup as Dictionary).is_empty():
		f.suspension = 0
		f.injury = {}
		f.condition = 96.0
		for ev: Dictionary in Am.calendar(w, f, w.week, w.week + 60):
			if String(ev.k) == kind:
				ev["week"] = w.week
				s0["entry"] = ev
				break
	load("res://scripts/systems/athlete_camp.gd").state(w, f)["kg"] = Am.limit(f) + float(arg("peso", "-0.3"))
	check(Am.today(w), "Campeonato hoje: " + Am.title(Am.entry(w)))


## O quadro do técnico para quem treina para um campeonato amador: semanas antes, na semana e depois dele.
func _novice_camp() -> void:
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	var f: Fighter = got[1]
	const Rt := preload("res://scripts/systems/athlete_camp.gd")
	Am.state(w)["entry"] = {}
	f.suspension = 0
	f.injury = {}
	f.condition = 92.0
	for ev: Dictionary in Am.calendar(w, f, w.week + 2, w.week + 30):
		if String(ev.k) == arg("tipo", "inter") and Am.gate(w, f, ev) == "":
			Am.enter(w, f, ev)
			break
	check(not Am.entry(w).is_empty(), "Inscrito: " + str(Am.entry(w)))
	var b := Rt.bout(w, f)
	print("rival ", Rt.rival(w, f, b), " sessões ", Day.left(w, f))
	UIManager.switch_area("athlete_train")
	await frames(8)
	await faces()
	await shot("01_camp")
	w.week = b.week
	Rt.reset_plan(w, f)
	UIManager.current().refresh()
	await frames(8)
	await shot("02_semana")
	print("sessões na semana ", Day.left(w, f), " trava ", Day.blocked(w, f, "chao"))
	Am.auto(w, f)
	Am.close(w)
	print("depois: sessões ", Day.left(w, f), " trava ", Day.blocked(w, f, "saco"))
	UIManager.current().refresh()
	await frames(8)
	await shot("03_depois")


## Sai da academia de verdade e volta para a tela inicial com a foto tirada na porta.
func _leave() -> void:
	const Feed := preload("res://scripts/systems/athlete_feed.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	f.condition = float(arg("condicao", "88"))
	if arg("luta", "") != "":
		_book_fight()
	UIManager.goto("hub")
	await frames(6)
	UIManager.push("place")
	await frames(20)
	var s := UIManager.current()
	check(s.screen_name == "place", "Na academia")
	await run(1.5)
	RenderingServer.render_loop_enabled = true
	s._door("menu")
	for i in 30:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	check(UIManager.current().screen_name == "hub", "De volta à tela inicial")
	check(Feed.home(w, f) != null, "Foto da saída guardada: %s" % (Feed.home(w, f).get_size() if Feed.home(w, f) != null else Vector2.ZERO))
	UIManager.current().refresh()
	await faces()
	await shot("01_casa_com_foto")
	if Feed.home_shot != null:
		Feed.home_shot.get_image().save_png(out_dir.path_join("02_foto.png"))


## As fotos da academia vazia de dono que vão no pacote (assets/ui/atleta/academia_N.webp), do mesmo lugar da câmera da tela inicial.
func _stills() -> void:
	var w := GameManager.world
	var f := Mode.selected(w)
	for tier in 3:
		var s: Control = load("res://scripts/ui/home/home_stage.gd").new()
		get_tree().root.add_child(s)
		s.size = Vector2(1600, 900)
		s.area = Rect2(0.347, 0.035, 0.387, 0.90)
		s.build(w, f, tier, true)
		s._queue.pop_front()
		await frames(3)
		s._view.hero.root.visible = false
		for i in 200:
			s._process(0.034)
			s._view._process(0.034)
			if i % 20 == 0:
				await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in 4:
			s._view._process(0.05)
			await RenderingServer.frame_post_draw
		var img: Image = s._view._view.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		img.convert(Image.FORMAT_RGB8)
		img.save_png(out_dir.path_join("academia_%d.png" % tier))
		photos += 1
		print("academia ", tier, " ", img.get_size())
		s.queue_free()
		await frames(3)


## A tela inicial em cada momento da carreira. --estados=livre,inscrito,luta,semana,lesao,venceu,perdeu,cansado,fim
func _home() -> void:
	const Rt := preload("res://scripts/systems/athlete_camp.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	if Am.on(w):
		_novice()
	var n := 0
	for k: String in arg("estados", "livre,inscrito" if Am.on(w) else "livre,luta,semana,lesao").split(","):
		f.injury = {}
		f.suspension = 0
		f.condition = 88.0
		f.retired = false
		f.last_fight_week = w.week - 9
		if f.bout_id >= 0:
			w.bouts.erase(f.bout_id)
			f.bout_id = -1
		match k:
			"inscrito":
				Am.state(w)["entry"] = {}
				for ev: Dictionary in Am.calendar(w, f, w.week + 1, w.week + 30):
					if Am.gate(w, f, ev) == "" and String(ev.k) != "inter":
						Am.enter(w, f, ev)
						break
			"luta", "semana":
				var b := _book_fight()
				b.week = w.week + (5 if k == "luta" else 0)
				var ev := w.event(b.event_id)
				if ev != null:
					ev.week = b.week
				Rt.reset_plan(w, f)
			"lesao":
				f.injury = {"name": "Lesão no joelho", "weeks": 6}
			"venceu", "perdeu":
				f.last_fight_week = w.week
				f.history.append({"week": w.week, "opp": -1, "opp_name": "Rival", "res": "V" if k == "venceu" else "D", "method": "ko", "round": 2, "time": 120.0, "event": "", "title": false, "tier": 0, "bout": -1})
			"cansado":
				f.condition = 44.0
			"fim":
				f.retired = true
		GameManager.rev += 1
		UIManager.goto("hub")
		await frames(10)
		var s := UIManager.current()
		check(s.get_script().resource_path.ends_with("athlete_home_screen.gd"), "Tela inicial: " + k)
		if n == 0:
			print("tela ", s.size, " logo ao abrir, cena ", s._stage != null)
			await shot("%02d_%s_foto" % [n, k])
		var t0 := Time.get_ticks_msec()
		if s._live():
			while s._stage == null or s._stage._view == null or s._stage._view.hero == null:
				await get_tree().process_frame
			print("cena montada em ", Time.get_ticks_msec() - t0, " ms")
			await frames(4)
			# A casa chega aos poucos; depois o lugar anda um pouco antes da foto.
			for i in 160:
				s._stage._process(0.034)
				s._stage._view._process(0.034)
				if i % 20 == 0:
					await get_tree().process_frame
			print("gente ", s._stage._view.people.size())
		await faces()
		await shot("%02d_%s" % [n, k])
		if s.scroll() != null and s.scroll().is_visible_in_tree() and s.scroll().get_v_scroll_bar().max_value > s.scroll().size.y + 10.0:
			s.scroll().scroll_vertical = 100000
			await frames(4)
			await shot("%02d_%s_baixo" % [n, k])
		if k in ["venceu", "perdeu"]:
			f.history.pop_back()
		n += 1


## O mesmo dia de campeonato no quadro de papel, para aparelho sem bonecos: do peso à súmula.
func _table() -> void:
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	var f: Fighter = got[1]
	_cup_today(w, f)
	AppSettings.no_rigs = not "--com-bonecos" in OS.get_cmdline_user_args()
	AppSettings.reduce_motion = "--parado" in OS.get_cmdline_user_args()
	if AppSettings.no_rigs:
		check(Turn.to_hall(w, f), "Tecla do campeonato abre o quadro")
	else:
		UIManager.push("amateur_table")
	await frames(20)
	var s: BaseScreen = UIManager.current()
	if not check(s != null and s.screen_name == "amateur_table", "Quadro aberto: %s, tela %s" % [s.screen_name if s != null else "-", s.size if s != null else Vector2.ZERO]):
		return
	await shot("01_peso")
	var c: Dictionary = s._c
	var n := 1
	for guard in 40:
		if UIManager.current() != s:
			break
		if s._folio != null:
			await rest(4.0)
			n += 1
			await shot("%02d_folha" % n)
			s._folio.turn()
			await rest(0.3)
			if is_instance_valid(s) and s._folio != null:
				s._folio.turn()
			await rest(0.3)
			continue
		match String(c.phase):
			"espera":
				if int(c.left) > 0:
					var k := Am.advice(w, f)
					for a: Control in s._acts:
						if a.id == k:
							a.pressed.emit()
					await rest(0.6)
					if int(c.left) == 1 or int(c.r) == 0:
						n += 1
						await faces()
						await shot("%02d_espera_%s" % [n, k])
				else:
					s._fight("ja")
					await rest(0.4)
			_:
				s._go.pressed.emit()
				await rest(2.9)
				if String(c.phase) in ["peso", "noite", "podio"] and s._folio == null and UIManager.current() == s:
					n += 1
					await shot("%02d_%s" % [n, String(c.phase)])
	check(UIManager.current() != s, "Voltou para casa: " + Am.record_text(f))


## O mural da academia: cartazes, inscrição, ranking e a ficha de um rival.
func _mural() -> void:
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	UIManager.push("amateur")
	await frames(30)
	var s := UIManager.current()
	check(s.screen_name == "amateur" and s._sheets.size() >= 4, "Mural com %d cartazes, tela %s" % [s._sheets.size(), s.size])
	await faces()
	await shot("01-mural")
	if Am.entry(w).is_empty():
		for i in s._sheets.size():
			if String(s._sheets[i].lock) == "":
				s._choose(i, false)
				break
		s._sign_up()
		await get_tree().create_timer(1.0).timeout
		await frames(20)
		check(not Am.entry(w).is_empty(), "Inscrição feita")
		await faces()
	await shot("02-inscrito")
	if s._scroll.get_v_scroll_bar().max_value > s.size.y + 20.0:
		s._scroll.scroll_vertical = 100000
		await frames(6)
		await shot("03-embaixo")
	var ids: Array = (Am.state(w).pool as Array).filter(func(p: Dictionary) -> bool: return int(p.met[0]) + int(p.met[1]) > 0)
	if not ids.is_empty():
		s._rank.asked.emit(int(ids[0].id))
		await frames(20)
		check(UIManager.has_modal(), "Ficha do rival")
		await faces()
		await shot("04-rival")
		UIManager.close_modal()


## Virar profissional: a conversa, a pasta com o contrato, a assinatura e a foto. Rode com --semanas=60 para ter medalhas.
func _pro() -> void:
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	var me: Fighter = got[1]
	print("amador ", Am.record_text(me), " medalhas ", (me.vida.get("medalhas", []) as Array).size(), " fase ", Am.stage(w, me), " olheiros ", Am.state(w).scout)
	UIManager.push("turn_pro")
	await frames(10)
	var s: BaseScreen = UIManager.current()
	if not check(s != null and s.screen_name == "turn_pro" and s._view != null, "Canto da matrícula"):
		return
	AppSettings.reduce_motion = "--parado" in OS.get_cmdline_user_args()
	await run(0.9)
	s._look(true)
	await shot("01_fala")
	var ask := func() -> void:
		await run(90.0, func() -> bool:
			if s._talk._asking or not s._talk.visible:
				return true
			s._talk.advance()
			return false)
	await ask.call()
	await frames(4)
	await shot("02_escolhas")
	for k: String in ["muda", "casa"]:
		var rows: Array = s._talk._scene.options
		for i in rows.size():
			if String(rows[i].k) == k:
				s._talk._choose(i)
				await run(0.6)
				await shot("03_" + k)
				break
		await ask.call()
	check((s._talk._scene.options as Array).size() == 2, "Sobram assinar e esperar")
	s._talk._choose(0)
	await run(90.0, func() -> bool:
		s._talk.advance()
		return not s._talk.visible)
	check(s._mode == "folha", "Pasta aberta")
	await run(2.4)
	await get_tree().create_timer(2.6).timeout
	s._look(true)
	await shot("04_contrato")
	s._auto_sign()
	await get_tree().create_timer(1.3).timeout
	await shot("05_assinado")
	s._finish()
	await get_tree().create_timer(1.2).timeout
	await shot("06_carimbo")
	check(not Am.on(w), "Não há mais amador")
	RenderingServer.render_loop_enabled = true
	var t0 := Time.get_ticks_msec()
	while s._mode != "foto" and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame
	await get_tree().create_timer(0.9).timeout
	await shot("07_golpe")
	RenderingServer.render_loop_enabled = true
	while s._mode != "fim" and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	await get_tree().create_timer(1.4).timeout
	await shot("08_foto")
	check(s._mode == "fim", "Foto revelada")
	print("propostas ", Mode.offers(w, me).size(), " botão ", s._go.words)
	s._leave()
	await frames(20)
	await faces()
	await shot("09_depois")
	check(UIManager.current().screen_name in ["athlete_phone", "hub", "athlete"], "Voltou: " + UIManager.current().screen_name)


## O dia do campeonato. `--tipo=inter|copa|est|nac|cont|mun`, `--ate=peso|chave|pausa|luta|noite|podio|fim` para parar antes.
func _hall() -> void:
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	var f: Fighter = got[1]
	var kind := arg("tipo", "copa")
	var s0 := Am.state(w)
	if (s0.cup as Dictionary).is_empty():
		f.suspension = 0
		f.injury = {}
		f.condition = 96.0
		for ev: Dictionary in Am.calendar(w, f, w.week, w.week + 60):
			if String(ev.k) == kind:
				ev["week"] = w.week
				s0["entry"] = ev
				break
	if arg("peso", "") != "":
		load("res://scripts/systems/athlete_camp.gd").state(w, f)["kg"] = Am.limit(f) + float(arg("peso", "0"))
	else:
		load("res://scripts/systems/athlete_camp.gd").state(w, f)["kg"] = Am.limit(f) - 0.3
	check(Am.today(w), "Campeonato hoje: " + Am.title(Am.entry(w)))
	var until := arg("ate", "fim")
	AppSettings.reduce_motion = false
	var c: Dictionary = Am.open_cup(w, f)
	# Pular direto para uma parte do dia.
	var skip := arg("pula", "")
	if skip != "":
		Am.weigh(w, f)
		Am.seen_draw(w)
		if skip == "podio":
			for r in c.ev.n:
				if String(c.phase) != "espera":
					break
				var m := Am.mine(f, c)
				m[2] = 0 if int(m[0]) == f.id else 1
				m[3] = "TKO"
				m[4] = 2
				m[5] = 71
				(c.fights as Array).append({"opp": Am.foe(w, f).id, "name": Am.foe(w, f).display_name(), "nat": Am.foe(w, f).nation, "won": true, "m": "TKO", "d": "", "r": 2, "t": 71, "al": Am.alive(c), "goal": String(c.goal), "ok": r % 2 == 0, "land": [22, 9]})
				if r % 2 == 0:
					c["stars"] = int(c.stars) + 1
				Am._others(w, f)
				if int(c.r) + 1 < (Am.KINDS[kind].plan as Array).size():
					Am._next(w, f)
					if String(c.phase) == "noite":
						Am.sleep(w, f)
						Am.weigh(w, f)
				else:
					Am._out(w, f)
		elif skip == "gasto":
			c.body = {"head": 0.5, "body": 0.4, "legs": 0.9, "calf": 0.6, "cut": 0.3, "swell": 0.4, "gas": 0.55, "marks": [0.2, 0.0, 0.0, 0.1], "sites": [0.0, 0.0, 0.0, 0.0]}
	var t0 := Time.get_ticks_msec()
	UIManager.push("amateur_hall")
	await frames(3)
	var s: BaseScreen = UIManager.current()
	if not check(s.screen_name == "amateur_hall" and s._view != null, "Ginásio aberto"):
		return
	s._pad.touch = not "--pc" in OS.get_cmdline_user_args()
	print("montado em ", Time.get_ticks_msec() - t0, " ms; tela ", s.size, " fase ", c.phase, " adversário ", Am.foe(w, f).display_name() if Am.foe(w, f) != null else "-")
	await run(1.6)
	if "--volta" in OS.get_cmdline_user_args():
		# Um passeio de câmera para ver o lugar inteiro.
		var at := 0
		for id: String in ["entrada", "balanca", "chave", "aquece", "podio", "fisio", "gelo", "deita", "come", "video", "jaula", "familia"]:
			at += 1
			var sp: Dictionary = s._spot(id)
			var look := ((sp.mark as Vector2) - (sp.at as Vector2)).angle()
			s._view.put_hero(s._view.hero, sp.at, look)
			await run(0.5)
			await shot("v%02d-%s" % [at, id])
		var eye := Vector3(s._view.place.size.x * 0.46, 5.2, s._view.place.size.z * 0.30) * M
		s._view.shot(eye, Vector3(s._gym.cage_at.x - 1.0, 0.8, s._gym.cage_at.y) * M, 62.0, true)
		await run(0.2)
		await shot("v20-alto")
		return
	await shot("01-chegada")
	if String(c.phase) == "peso":
		s._open(s._spot("balanca"))
		await run(1.1)
		await shot("02-balanca")
		await run(1.3)
		await shot("03-peso")
		await run(4.0, func() -> bool: return s._mode != "cena" and s._mode != "espera")
		if Am.heavy(f, c) > 0.0:
			check(s._mode == "conversa", "Passou do peso: o técnico fala")
			await answer(s, 0, "04-passou")
			await run(0.3)
			check(s._drill != null, "Corda aberta")
			var t := 0.0
			var drill_shots := 0
			while s._drill != null and t < 40.0:
				s._drill.bot(t, false)
				s._process(0.034)
				s._view._process(0.034)
				t += 0.034
				if t > [4.0, 9.0, 99.0][drill_shots]:
					drill_shots += 1
					await shot("05-corda-%d" % drill_shots)
			check(s._drill == null, "Corda terminada")
			print("peso ", c.kg, " limite ", Am.limit(f), " suor ", c.sweat)
			if Am.heavy(f, c) > 0.0:
				s._sweated(0.9)
			s._open(s._spot("balanca"))
			await run(4.5)
		check(String(c.phase) != "peso", "Peso batido: " + String(c.phase))
	if until == "peso":
		return
	if String(c.phase) == "chave":
		s._phone()
		await run_folio(s, 0.9)
		await shot("06-sorteio")
		await run_folio(s, 3.0)
		await shot("07-sorteado")
		s._folio.turn()
		await run(0.3)
		if s._folio != null:
			s._folio.turn()
			await run(0.3)
		check(String(c.phase) == "espera" and s._mode == "anda", "Sorteio visto")
	await run(0.8)
	await shot("08-espera")
	if until == "chave":
		return
	for k: String in arg("pausas", "gelo,deita,come").split(","):
		if k == "aquece":
			s._loosen()
		else:
			s._rest(k)
		await run(1.5)
		await shot("10-" + k)
		await run(5.0, func() -> bool: return s._mode == "anda")
		check(s._mode == "anda", "Pausa: %s, sobram %d" % [k, int(c.left)])
	await run(0.9)
	await shot("20-chamada")
	if until == "pausa":
		return
	while String(c.phase) == "espera" and int(c.fights.size()) < 4:
		s._call_fight()
		await run(0.4)
		if arg("luta", "") != "" and c.fights.is_empty():
			await answer(s, 1, "21-tecnico")
			await run(1.4)
			await shot("22-entrada")
			for i in 400:
				await run(0.1)
				if UIManager.current() != s:
					break
			var fs: BaseScreen = UIManager.current()
			check(fs.screen_name == "fight", "Luta aberta")
			for i in 60:
				await get_tree().process_frame
			await shot("23-luta")
			if "--sai" in OS.get_cmdline_user_args():
				# Levanta no meio da luta e volta para o ginásio.
				UIManager.back()
				await frames(20)
				print("voltou para ", UIManager.current().screen_name, " modo ", UIManager.current().get("_mode"), " lutas ", c.fights.size(), " fase ", c.phase)
				await run(1.0)
				await shot("24-saiu")
			return
		var had: int = c.fights.size()
		await answer(s, 2, "21-tecnico" if c.fights.is_empty() else "")
		await run(4.0, func() -> bool: return c.fights.size() > had)
		if not check(c.fights.size() > had, "Luta resolvida"):
			return
		await run_folio(s, 0.7)
		if c.fights.size() == 1:
			await shot("30-rodada")
		await run_folio(s, 6.0)
		await shot("31-chave-%d" % c.fights.size())
		s._folio.turn()
		await run(0.5)
		if s._folio != null:
			s._folio.turn()
			await run(0.4)
		print("luta ", c.fights.size(), ": ", c.fights.back().won, " ", c.fights.back().m, " fase ", c.phase, " corpo ", c.body)
		await shot("32-depois-%d" % c.fights.size())
		if String(c.phase) == "noite":
			if until == "noite":
				return
			s._sleep()
			await get_tree().create_timer(0.8).timeout
			await run(1.0)
			await shot("33-manha")
			s._open(s._spot("balanca"))
			await run(4.6)
	if until == "luta":
		return
	if String(c.phase) == "podio":
		s._open({"id": "podio"})
		for one: Array in [[1.2, "40-podio"], [2.35, "41-entrega"], [2.95, "42-medalha"], [5.2, "43-pescoco"]]:
			await run(6.0, func() -> bool: return s._t >= float(one[0]))
			await shot(one[1])
		if String(s._c.ev.k) in ["cont", "mun"]:
			await run(3.0, func() -> bool: return s._t < 1.0)
			for one: Array in [[1.5, "45-hino"], [4.0, "46-hino"], [6.6, "47-hino"]]:
				await run(8.0, func() -> bool: return s._t >= float(one[0]))
				await shot(one[1])
		await run(10.0, func() -> bool: return s._mode == "conversa")
		await run(0.5)
		await shot("48-foto")
		for i in 3:
			s._talk._choose(i)
			await run(0.9)
			await shot("44-pose-%d" % i)
		s._go_home()
	else:
		s._go_home()
	await run_folio(s, 1.1)
	await shot("50-sumula")
	await run_folio(s, 5.0)
	await shot("51-sumula")
	s._folio.turn()
	await frames(6)
	check((Am.state(w).cup as Dictionary).is_empty() and UIManager.current() != s, "De volta para casa")


## Lê a conversa até a pergunta e responde.
func answer(s: BaseScreen, i: int, label := "") -> void:
	await run(90.0, func() -> bool:
		if s._talk._asking:
			return true
		s._talk.advance()
		return false)
	if label != "":
		await shot(label)
	s._talk._choose(i)


## Deixa a folha por cima do ginásio correr.
func run_folio(s: BaseScreen, seconds: float) -> void:
	var t := 0.0
	while t < seconds and is_instance_valid(s):
		t += 0.034
		if s._folio != null:
			for n: Node in s._folio.get_children():
				if n.has_method(&"writing") or n.has_method(&"busy"):
					n._process(0.034)
	await get_tree().process_frame


## A ficha de matrícula: as quatro páginas, a conversa com o treinador e, com --fim, o mundo criado com o atleta dentro.
func _enroll() -> void:
	const Origin := preload("res://scripts/systems/athlete_origin.gd")
	UIManager.push("athlete_create", {"seed": int(arg("semente", "11")), "slot": 2, "world": 409})
	await frames(8)
	var s: BaseScreen = UIManager.current()
	if not check(s != null and s.screen_name == "athlete_create" and s._view != null, "Ficha aberta"):
		return
	if arg("fem", "") != "":
		s._set_sex(1)
	if arg("pais", "") != "":
		s._s.nation = arg("pais", "BRA")
		s._s.city = ""
		Origin.names(s._rng, s._s)
		Origin.face(s._rng, s._s)
		s._room.put_home(String(s._s.city), String(s._s.nation))
		s._fill()
		s._touch(0.01)
	await run(1.2)
	var was := Time.get_ticks_usec()
	s._make_hero()
	print("corpo refeito em ", (Time.get_ticks_usec() - was) / 1000, " ms; ", s._f.display_name(), " ", s._s.city, " nível ", s._f.level(), " tela ", s.size)
	s._look_page(true)
	await shot("01_quem")
	s._go(1)
	await run(1.0)
	s._look_page(true)
	await shot("02_corpo")
	s._go(2)
	s._look_page(true)
	s._choose_origin(arg("origem", "bairro"))
	await run(0.95)
	await shot("03_origem")
	s._start_talk()
	await run(0.9)
	await shot("04_fala")
	await run(90.0, func() -> bool:
		if s._talk._asking:
			return true
		s._talk.advance()
		return false)
	await frames(4)
	await shot("05_pergunta")
	var options: Array = s._talk._scene.options
	check(options.size() == 4, "Quatro respostas")
	s._talk._choose(1)
	await run(90.0, func() -> bool:
		if s._talk._asking:
			return true
		s._talk.advance()
		return false)
	check(String(s._s.a1) != "", "Primeira resposta vira traço")
	s._talk._choose(0)
	await run(90.0, func() -> bool:
		s._talk.advance()
		return s._mode != "conversa")
	await run(1.2)
	check(s._page == 3 and String(s._s.a2) != "", "Depois da conversa vem a assinatura")
	s._auto_sign()
	s._look_page(true)
	await shot("06_assina")
	s._seal.position = Vector2(s._pen.size.x - s._seal.size.x - 6.0, 4.0)
	s._seal.hit()
	await shot("07_carimbo")
	if "--fim" in OS.get_cmdline_user_args():
		s._seal.visible = false
		var t0 := Time.get_ticks_msec()
		s._finish()
		while Time.get_ticks_msec() - t0 < 90000 and (UIManager.current() == null or is_instance_valid(s) and UIManager.current() == s or UIManager.current().world() == null):
			await get_tree().process_frame
		await frames(12)
		var w := GameManager.world
		var f := Mode.selected(w)
		print("carreira em ", Time.get_ticks_msec() - t0, " ms: ", f.display_name(), " ", f.age_text(w) if f.has_method("age_text") else "", " nível ", f.level(), " casa ", Day.gym_name(w), " técnico ", Day.coach(w).name)
		await shot("08_carreira")


## A semana da luta ligada de ponta a ponta: o quadro do camp, a tecla vermelha, cada compromisso pulado e o plano de luta.
func _week() -> void:
	const Promo := preload("res://scripts/systems/athlete_promo.gd")
	const Poster := preload("res://scripts/ui/fightweek/shoot_poster.gd")
	const Turn := preload("res://scripts/ui/athlete_week.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	f.popularity = maxf(f.popularity, 46.0)
	if Camp.bout_of(w, f) == null:
		for o: Dictionary in Matchmaker._offer_set(w, f):
			w.offers.append(o)
		for o: Dictionary in Mode.offers(w, f):
			if Mode.book(w, o) == "":
				break
	var b := Camp.bout_of(w, f)
	if not check(b != null, "Luta marcada"):
		return
	# Um cartaz de mentira no arquivo, para a parede e a conversa terem o que mostrar.
	var img := Image.create(160, 240, false, Image.FORMAT_RGB8)
	img.fill(Color("#7A1010"))
	var path := Promo.file(w, "cartaz_%d" % b.id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(Promo.FOLDER))
	img.save_webp(path)
	check(Poster.stored({"p": path}) != null, "Cartaz guardado abre: " + path)
	var before := float(b.promo.get("v", 0.0))
	w.week = b.week
	UIManager.switch_area("athlete_train")
	await frames(4)
	var s := UIManager.current()
	await shot("00-quadro")
	var steps := Promo.road(w, f, b)
	print("semana ", steps, " palco ", Promo.size_of(w, b))
	var key: Dictionary = AdvanceKey.next(w, s)
	check(String(key.get("id", "")) == "promo_" + String(steps[0]), "Tecla vermelha: " + String(key.get("full", "")))
	(key.go as Callable).call()
	await frames(3)
	var p := UIManager.current()
	if not check(p.screen_name == "promo", "A tecla abre a cena"):
		return
	for k: String in steps:
		# A cena espera o corpo dos dois ficar pronto: conta tempo, não quadros (PC com placa roda 90 quadros num piscar).
		var wait := Time.get_ticks_msec()
		while not (p._act != null and String(p._step) == k and p._jobs.is_empty()) and Time.get_ticks_msec() - wait < 30000:
			await frames(1)
		check(String(p._step) == k and p._act != null, "Cena aberta: " + k)
		Promo.skip(w, f, k)
		p._after(true)
		await frames(2)
	await frames(4)
	check(UIManager.current().screen_name == "athlete_train", "Com tudo feito, volta ao quadro")
	UIManager.current().refresh()
	await frames(3)
	await shot("01-quadro-feito")
	check(not b.weigh.is_empty(), "A balança foi registrada")
	check(Turn.key(w, f).is_empty() and float(b.promo.get("v", 0.0)) > before, "Nada mais na agenda e a divulgação vendeu")
	UIManager.switch_area("athlete_offers")
	await frames(2)
	UIManager.current()._open(-3)
	await frames(3)
	await shot("02-producao")
	Turn.to_night(w, f)
	await frames(4)
	check(UIManager.current().screen_name == "fight_plan", "Depois da semana vem o plano de luta")
	await shot("03-plano")
	print("ingressos ", Promo.bonus(b, f), " promo ", b.promo)


## O perfil nas redes: antes do post, a chegada, a conversa de quem passou e a semana em que o adversário cutucou.
func _social() -> void:
	const Feed := preload("res://scripts/systems/athlete_feed.gd")
	const Crew := preload("res://scripts/systems/athlete_crew.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	if Camp.bout_of(w, f) == null:
		for o: Dictionary in Matchmaker._offer_set(w, f):
			w.offers.append(o)
		for o: Dictionary in Mode.offers(w, f):
			if Mode.book(w, o) == "":
				break
	var b := Camp.bout_of(w, f)
	check(b != null, "Luta marcada")
	UIManager.switch_area("athlete_offers")
	await frames(3)
	var s := UIManager.current()
	s._open(0)
	await frames(3)
	await shot("00-lista")
	s._open(-2)
	await frames(3)
	await shot("01-antes")
	check(Feed.choices(w, f).size() >= 3, "Legendas: %d" % Feed.choices(w, f).size())
	AppSettings.reduce_motion = false
	# Cada assunto numa semana: a página mostra a chegada do primeiro e a pilha dos outros.
	var wants := PackedStringArray()
	for n in 5:
		var all := Feed.choices(w, f)
		var k := Feed.want(w, f)
		wants.append(k)
		var at := 0
		for i in all.size():
			if String(all[i].k) == (k if n % 2 == 0 else "humor"):
				at = i
		s._post(at)
		await frames(2)
		if n == 0:
			await shot("02-saiu")
		for i in 60:
			for p: Node in s.find_children("*", "PanelContainer", true, false):
				if "shot" in p:
					p._process(0.08)
			for t: Node in s.find_children("*", "Control", true, false):
				if "aim" in t and "value" in t:
					t._process(0.08)
		await frames(2)
		if n in [0, 4]:
			await shot("0%d-chegou" % (3 + n / 4))
		var row: Dictionary = Feed.last(w, f)
		print("post ", n, " quer ", k, " foi ", row.k, " nota ", row.g, " curtidas ", row.lk, " ganhou ", row.n, " seguidores ", Social.followers(f))
		if n < 4:
			w.week += 1
			b.week += 1
			w.event(b.event_id).week += 1
			if n == 2:
				SemanaLuta.aplica(w, b, w.fighter(b.other(f.id)), "redes", "provocar", 0.7)
			s._who = -2
			s.refresh()
			await frames(3)
			if n == 2:
				await shot("05-cutucada")
			if n == 3:
				await shot("06-conversa")
	AppSettings.reduce_motion = true
	s._open(-3)
	await frames(3)
	await shot("07-producao")
	check(Crew.chat(w, f).size() > 0, "Produção escreveu")
	Crew.Promo.skip(w, f, "anuncio")
	s.refresh()
	await frames(3)
	await shot("08-filmagem")
	s._film("cena")
	await frames(3)
	check(Crew.filming(w, f) == "cena" or not Crew.Promo.open(w, f, b, "bastidores"), "Treino que vem é filmado")
	await shot("09-combinado")
	print("quer ", wants)


## O celular do amador: inscrição feita, chefe, mãe e rival escrevendo, e a medalha virando mensagem e post.
## --lugar=1|2|3|9 força o resultado; --historias=am_rifa,am_turno escolhe quem escreve.
func _phone_novice() -> void:
	const Story := preload("res://scripts/systems/athlete_story.gd")
	const Feed := preload("res://scripts/systems/athlete_feed.gd")
	const Novice := preload("res://scripts/systems/athlete_amateur_stories.gd")
	var got := _novice()
	if got.is_empty():
		return
	var w: GameWorld = got[0]
	var f: Fighter = got[1]
	People.ensure(w, f)
	_cup_today(w, f)
	var ids := arg("historias", "am_medo,am_turno,am_rifa,am_rival").split(",")
	for id: String in ids:
		check(not Story.launch(w, f, id).is_empty(), "História " + id)
	UIManager.switch_area("athlete_offers")
	await frames(3)
	var s := UIManager.current()
	s._open(0)
	await frames(3)
	await shot("00-lista")
	for fio: Dictionary in Story.threads(w).duplicate():
		var p := People.by_id(w, int(fio.get("quem", fio.p)))
		s._open(int(p.id))
		await frames(3)
		await shot("10-" + String(fio.id))
		Story.answer(w, f, p, 0)
	# O resultado do dia, sem passar pelo ginásio.
	var c := Am.open_cup(w, f)
	c["phase"] = "podio"
	c["place"] = int(arg("lugar", "1"))
	while (c.fights as Array).size() < 2:
		c.fights.append({"opp": -1, "name": "Rival", "nat": f.nation, "won": true, "m": "DEC", "r": 3, "t": 180, "al": 0, "ok": true})
	(c.fights as Array).back()["won"] = int(c.place) == 1
	var out := Am.finish(w, f)
	check(not out.is_empty(), "Campeonato fechado: " + Novice.mood(out))
	Am.close(w)
	s._open(0)
	await frames(3)
	await shot("20-depois")
	var mom := People.one(w, "mae")
	s._open(int(mom.id))
	await frames(3)
	await shot("21-mae")
	s._open(-2)
	await frames(3)
	await shot("22-perfil")
	check(Feed.want(w, f) == ("podio" if int(c.place) <= 3 else Feed.want(w, f)), "A torcida pede a medalha")
	s._post(0)
	await frames(2)
	for i in 60:
		for p: Node in s.find_children("*", "PanelContainer", true, false):
			if "shot" in p:
				p._process(0.08)
		for t: Node in s.find_children("*", "Control", true, false):
			if "aim" in t and "value" in t:
				t._process(0.08)
	await frames(3)
	await shot("23-post")


## O celular com gente de verdade dentro: histórias abertas, propostas na mesa e empresário contratado.
func _phone() -> void:
	const Story := preload("res://scripts/systems/athlete_story.gd")
	const Manager := preload("res://scripts/systems/athlete_manager.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	Fortuna.earn(w, f, 9000.0)
	Story.launch(w, f, "almoco")
	Story.launch(w, f, "luz")
	Story.launch(w, f, "emprego_amigo")
	w.week += 1
	Story.launch(w, f, "jornalista")
	UIManager.switch_area("athlete_offers")
	await frames(3)
	var s := UIManager.current()
	check(s.screen_name == "athlete_offers" and s.get_script().resource_path.ends_with("athlete_phone_screen.gd"), "Celular aberto")
	await shot("00-lista")
	s._open(-1)
	await frames(3)
	await shot("01-empresarios")
	var cards: Array = Manager.candidates(w, f)
	check(cards.size() >= 1, "Empresários que atendem: %d" % cards.size())
	var p := Manager.hire(w, f, cards.back())
	if Mode.offers(w, f).is_empty():
		for o: Dictionary in Matchmaker._offer_set(w, f):
			w.offers.append(o)
	Manager.week(w, f)
	print("propostas ", Mode.offers(w, f).size())
	s._open(int(p.id))
	await frames(3)
	await shot("02-proposta")
	s._asking = true
	s.refresh()
	await frames(3)
	await shot("03-pedidos")
	s._asking = false
	var mom := People.one(w, "mae")
	if mom.is_empty():
		mom = People.one(w, "pai")
	s._open(int(mom.id))
	await frames(3)
	await shot("04-familia")
	var n: int = Story.options(w, f, mom).size()
	check(n >= 2, "Respostas para a família: %d" % n)
	AppSettings.reduce_motion = false
	s._answer(mom, 0)
	await frames(2)
	await shot("05-escrevendo")
	s._later = 0
	AppSettings.reduce_motion = true
	s.refresh()
	await shot("06-respondido")
	check(s.find_children("*", "Button", true, false).size() > 3, "Dá para puxar outro assunto")
	s._open(0)
	await frames(3)
	await shot("07-lista")
	var offers: Array = Mode.offers(w, f)
	if not offers.is_empty():
		s._open(int(p.id))
		s._ask(p, offers[0], "bolsa15")
		await frames(3)
		await shot("08-negociou")
		offers = Mode.offers(w, f)
		if not offers.is_empty():
			s._sign(p, offers[0])
			await frames(4)
			await shot("09-assinar")
			for b: Node in get_tree().root.find_children("*", "Button", true, false):
				if is_instance_valid(b) and (b as Button).text.to_lower() == I18n.t("Assinar").to_lower() and (b as Button).is_visible_in_tree():
					(b as Button).pressed.emit()
					break
			await frames(4)
			check(f.bout_id >= 0, "Luta assinada pelo celular")
			await shot("10-assinada")


## Uma luta de verdade na semana dela, do tamanho pedido (`--n=0..3`).
func _book_fight() -> Bout:
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	if f.bout_id < 0:
		for o: Dictionary in Mode.offers(w, f) + Matchmaker._offer_set(w, f):
			if o not in w.offers:
				w.offers.append(o)
			if Matchmaker.accept_offer(w, o) == "":
				break
	var b := Camp.bout_of(w, f)
	if b == null:
		return null
	var ev := w.event(b.event_id)
	var n := int(arg("n", "-1"))
	if n >= 0:
		ev.tier = 2 if n >= 2 else n
		b.main_event = n == 3
		b.title = false
	return b


## Uma noite do Contender Series com cinco lutas, a dele na posição --pos (0 abre a noite). --res=sim|nao|perdeu muda a resposta.
func _series_night(w: GameWorld, f: Fighter, pos: int, res: String) -> FightEvent:
	f.bout_id = -1
	f.promo = {} # Fora do elenco: é o que a noite decide.
	Promotions.dwcs_event(w, w.week)
	var ev: FightEvent = null
	for e: FightEvent in Calendar.events_in_week(w, w.week):
		if e.kind == "dwcs":
			ev = e
	var pool: Array = w.fighters.values().filter(func(c: Fighter) -> bool: return c.id != f.id and c.bout_id < 0 and not c.retired and c.injury.is_empty() and Promotions.dwcs_eligible(w, c))
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return absf(a.level() - f.level()) < absf(b.level() - f.level()))
	var pair := func(div: String) -> Array:
		var got: Array = []
		for c: Fighter in pool:
			if (div == "" or c.division == div) and (got.is_empty() or c.division == (got[0] as Fighter).division):
				got.append(c)
				if got.size() == 2:
					break
		for c: Fighter in got:
			pool.erase(c)
		return got
	var foe: Array = pair.call(f.division)
	if foe.is_empty():
		foe = w.in_division(f.division).filter(func(c: Fighter) -> bool: return c.id != f.id and c.bout_id < 0)
	var mine: Bout = null
	for i in 5:
		if i == pos:
			mine = Matchmaker.make_bout(w, ev, f, foe[0])
		else:
			var two: Array = pair.call("")
			if two.size() == 2:
				Matchmaker.make_bout(w, ev, two[0], two[1])
	# A ordem da noite é a da criação; a lista guarda a principal primeiro.
	ev.bouts.sort()
	ev.bouts.reverse()
	Career.weigh_in(w, mine)
	Career.simulate(w, mine)
	for bid: int in ev.bouts:
		w.bout(bid).result.erase("contrato")
	mine.result["winner_id"] = mine.other(f.id) if res == "perdeu" else f.id
	mine.result["method"] = "KO" if res == "sim" else "DEC"
	mine.result["detail"] = "Nocaute" if res == "sim" else "Decisão unânime"
	mine.result["round"] = 2 if res == "sim" else 3
	mine.result["time"] = 143.0 if res == "sim" else 300.0
	ContenderSeries.close(w, ev)
	var note := ContenderSeries.nota_de(mine, f.id)
	if res != "sim" and not note.is_empty():
		note.merge({"ok": false, "why": "morna" if res == "nao" else "perdeu", "like": 0.3, "say": I18n.t("Ganhou, mas não me tirou da cadeira. Hoje não.") if res == "nao" else I18n.t("Não foi hoje. A porta fica aberta.")}, true)
		f.vida.dwcs["ok"] = false
	return ev


func _contender() -> void:
	const Cs := preload("res://scripts/systems/athlete_contender.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	var res := arg("res", "sim")
	var ev := _series_night(w, f, int(arg("pos", "2")), res)
	if not check(Cs.pending(w, f) == ev and ev != null, "Noite fechada, resposta por ouvir"):
		return
	for b: Bout in Cs.night(w, ev):
		print("  ", w.fighter(b.a).short_name(), " x ", w.fighter(b.b).short_name(), " -> ", w.fighter(int(b.result.winner_id)).short_name() if int(b.result.winner_id) >= 0 else "-", " ", b.result.method, " ", b.result.contrato)
	var start := Time.get_ticks_msec()
	if "--papel" in OS.get_cmdline_user_args():
		AppSettings.no_rigs = true
	UIManager.push("contender_night")
	var s := UIManager.current()
	if not check(s.screen_name == "contender_night", "Tela da noite"):
		return
	if AppSettings.no_rigs:
		await rest(3.0)
		await shot("papel")
		return
	while s._act == null and Time.get_ticks_msec() - start < 40000:
		await get_tree().process_frame
		s._process(0.034)
	if not check(s._act != null, "Bastidores montados em %d ms" % (Time.get_ticks_msec() - start)):
		return
	var a: Control = s._act
	a.touch = not "--pc" in OS.get_cmdline_user_args()
	a.get_script().ROBOT = int(arg("escolha", "1"))
	var times: Array = Array(arg("fotos", "3,6,12,20,28,36,44,52").split(",")).map(func(t: String) -> float: return float(t))
	var t := 0.0
	var taken := 0
	var last := ""
	var stop := float(arg("ate", "200"))
	if arg("ir", "") == "contrato":
		s._heard({"ok": res == "sim"})
	while s._mode == "cena" and t < stop:
		t += 0.034
		s._process(0.034)
		s._view._process(0.034)
		if a.phase != last:
			last = a.phase
			print("  %.1f s %s" % [t, last])
		if taken < times.size() and t > float(times[taken]):
			taken += 1
			await shot("%s-%02d-%s" % [res, taken, a.phase])
	a.get_script().ROBOT = -1
	if t >= stop:
		return
	check(s._mode != "cena", "Cena fechada em %.0f s" % t)
	if res != "sim":
		check(Cs.pending(w, f) == null and UIManager.current().screen_name != "contender_night", "De volta para casa")
		return
	check(s._mode == "folha", "Contrato na mesa")
	await _walk_night(s, 2.5)
	await shot("sim-contrato")
	s._finish()
	await _walk_night(s, 1.6)
	await shot("sim-assinado")
	await _walk_night(s, 8.0, func() -> bool: return s._mode == "fim")
	await _walk_night(s, 1.2)
	await shot("sim-foto")
	check(Promotions.on_roster(w, f) and Cs.pending(w, f) == null, "No elenco, estreia %s" % [s._debut])


func _walk_night(s: Control, seconds: float, until := Callable()) -> void:
	var t := 0.0
	while t < seconds and not (until.is_valid() and until.call()):
		t += 0.034
		s._process(0.034)
		if s._view != null:
			s._view._process(0.034)
		if s._mode == "foto":
			RenderingServer.render_loop_enabled = true
		await get_tree().create_timer(0.02).timeout
	RenderingServer.render_loop_enabled = false


## O convite no celular: quem ligou, por que e o que está em jogo.
func _invite() -> void:
	const Manager := preload("res://scripts/systems/athlete_manager.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	f.bout_id = -1
	w.offers.clear()
	Promotions.dwcs_event(w, w.week + 4)
	var ev: FightEvent = null
	for e: FightEvent in Calendar.events_in_week(w, w.week + 4):
		if e.kind == "dwcs":
			ev = e
	var o: Fighter = w.in_division(f.division).filter(func(c: Fighter) -> bool: return c.id != f.id and c.bout_id < 0 and Promotions.dwcs_eligible(w, c))[0]
	w.offers.append(ContenderSeries._proposta(w, f, o, ev, w.week + 2))
	Manager.week(w, f)
	UIManager.push("athlete_phone", {"who": int(Manager.voice(w, f).id)})
	await faces()
	await rest(1.0)
	await shot("convite")


## Folha das poses de palco, de frente e de três quartos, para conferir mão, punho e rosto.
func _poses() -> void:
	const View := preload("res://scripts/ui/gym3d/place_view.gd")
	const Stage := preload("res://scripts/ui/fightweek/week_stage.gd")
	const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	var img := Image.create(8, 4, false, Image.FORMAT_RGB8)
	img.fill(Color("#23303C"))
	var tex := ImageTexture.create_from_image(img)
	var hotel := "--hotel" in OS.get_cmdline_user_args()
	var hold := Control.new()
	hold.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(hold)
	var v := View.new()
	hold.add_child(v)
	var st := Stage.new()
	v.build(func(place: Node3D) -> void: st.build(place, "quarto" if hotel else "palco", {"n": 1, "left": Color("#B3202A"), "right": Color("#2356B8"), "led": tex, "logo": null, "seed": 3}))
	v.mood("quarto" if hotel else "palco", Color("#B3202A"), Color("#2356B8"))
	v.busy = true
	var b := Body.new()
	b.athlete(v.room, f, arg("roupa", "balanca"))
	b.lead = true
	v.put_hero(b, Vector2(0, 0), PI * 0.5)
	v.near_ok = [b]
	var list: Array = [["encara", {}, 1.0], ["encara", {"fists": 1.0}, 1.0], ["muque", {"kind": 0}, 1.0], ["muque", {"kind": 1}, 1.0], ["muque", {"kind": 2}, 1.0], ["plateia", {}, 0.6], ["orelha", {}, 1.0],
		["aponta", {}, 1.0], ["quieto", {}, 1.0], ["aperto", {"met": 1.0}, 1.0], ["empurra", {}, 0.22], ["cambaleia", {}, 0.22], ["mesa", {"mic": 1.0}, 1.0], ["mesa", {"rise": 1.0}, 1.0], ["anota", {}, 1.0], ["cruza", {}, 1.0],
		["peito", {}, 1.0], ["baixa", {}, 1.0], ["foto", {}, 1.0], ["guarda", {}, 1.0], ["calmo", {}, 1.0], ["calmo", {}, 4.0], ["fala", {}, 1.0], ["cintura", {}, 1.0]]
	if arg("pose", "") != "":
		list = list.filter(func(q: Array) -> bool: return String(q[0]) in arg("pose", "").split(","))
	if hotel:
		list = [["banho", {"floor": 0.55, "rim": 2.38}, 1.0], ["banho", {"floor": 0.55, "rim": 2.38, "dip": 1.0}, 1.0], ["banho", {"floor": 0.55, "rim": 2.38, "limp": 1.0}, 1.0], ["toalha", {"seat": 1.86}, 1.0]]
	for i in list.size():
		var q: Array = list[i]
		if hotel:
			var spot: Vector2 = st.spots.cadeira if q[0] == "toalha" else st.spots.banho
			b.place(spot * M, PI if q[0] == "toalha" else 0.0)
		b.perform(String(q[0]), (q[1] as Dictionary).duplicate())
		b._from = {}
		b._blend = 1.0
		b.act_t = float(q[2]) - 0.034
		b.tick(0.034)
		b.tick(0.0)
		for side in 2:
			var turn: float = b.yaw + [0.12, 0.95][side]
			var at := b.at / M
			var look := Vector3(at.x, 0.92 if not hotel else 0.75, at.y) * M
			v.shot(look + Vector3(cos(turn), 0.16 if not hotel else 0.5, sin(turn)) * (3.3 if not hotel else 2.4) * M, look, 36.0, true)
			for j in 2:
				st.step(0.034)
				v._process(0.034)
			await shot("%02d-%s-%d" % [i, q[0], side])


## Luta do Contender Series daqui a três semanas: pesagem fechada na segunda e luta na terça.
func _book_series() -> Bout:
	var w := GameManager.world
	var f := Mode.selected(w)
	w.bouts.erase(f.bout_id)
	f.bout_id = -1
	f.promo = {}
	Promotions.dwcs_event(w, w.week + 3)
	var foe: Fighter = w.in_division(f.division).filter(func(c: Fighter) -> bool: return c.id != f.id and c.bout_id < 0 and not c.retired)[0]
	for e: FightEvent in Calendar.events_in_week(w, w.week + 3):
		if e.kind == "dwcs":
			return Matchmaker.make_bout(w, e, f, foe)
	return null


## A semana da luta jogada: `--passo=coletiva --n=2 --fotos=1,4,8`. O robô responde certo; `--mal` responde errado.
func _promo() -> void:
	const Promo := preload("res://scripts/systems/athlete_promo.gd")
	const Rt := preload("res://scripts/systems/athlete_camp.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	var b := _book_series() if "--serie" in OS.get_cmdline_user_args() else _book_fight()
	if not check(b != null, "Luta marcada"):
		return
	var step := arg("passo", "coletiva")
	Camp.ensure(w, f)
	if step not in ["anuncio", "bastidores"]:
		w.week = b.week
	if step == "corte":
		Rt.state(w, f)["kg"] = Rt.limit(w, f) * 1.045
	elif step != "anuncio":
		Rt.state(w, f)["kg"] = Rt.limit(w, f) - 0.2
	print("luta ", f.short_name(), " x ", w.fighter(b.other(f.id)).short_name(), " tamanho ", Promo.size_of(w, b), " agenda ", Promo.agenda(w, f).map(func(a: Dictionary) -> String: return String(a.k)))
	var start := Time.get_ticks_msec()
	UIManager.push("promo", {"step": step})
	var s := UIManager.current()
	if not check(s.screen_name == "promo", "Tela da promoção"):
		return
	while s._act == null and Time.get_ticks_msec() - start < 30000:
		await get_tree().process_frame
		s._process(0.034)
	if not check(s._act != null, "Cena montada em %d ms" % (Time.get_ticks_msec() - start)):
		return
	var a: Control = s._act
	a.touch = not "--pc" in OS.get_cmdline_user_args()
	if "ROBOT" in a:
		a.get_script().ROBOT = int(arg("escolha", "0"))
	var bad := "--mal" in OS.get_cmdline_user_args()
	var times: Array = Array(arg("fotos", "1.5,4,9").split(",")).map(func(t: String) -> float: return float(t))
	var t := 0.0
	var taken := 0
	while s._card == null and t < 120.0:
		t += 0.034
		if is_instance_valid(a) and a.has_method(&"bot"):
			a.bot(t, bad)
		s._process(0.034)
		s._view._process(0.034)
		if is_instance_valid(a) and a.drawing > 0:
			RenderingServer.render_loop_enabled = DisplayServer.get_name() != "headless"
			while a.drawing > 0:
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = false
		if taken < times.size() and t > float(times[taken]):
			taken += 1
			await shot("%s-%02d" % [step, taken])
	check(s._card != null, "Cena fechada em %.0f s" % t)
	if s._card == null:
		return
	for i in 60:
		s._process(0.034)
		s._view._process(0.034)
	await shot(step + "-cartao")
	print("cartao ", s._card.head, " | ", s._card.news, " | ", s._card.rows, " | marca ", s._card.mark, " | proximo ", s._card.next_name)


## O quadro do técnico: sem luta, no meio do camp, trocando uma sessão e com o corpo cobrando.
func _camp() -> void:
	const Rt := preload("res://scripts/systems/athlete_camp.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	if f.bout_id >= 0:
		w.bouts.erase(f.bout_id)
		f.bout_id = -1
	UIManager.switch_area("athlete_train")
	await frames(4)
	await shot("00-sem-luta")
	var opp: Fighter = null
	for o: Fighter in w.in_division(f.division):
		if o.id != f.id and not o.retired and o.bout_id < 0 and not Leagues.signed(o) and (opp == null or absi(o.level() - f.level()) < absi(opp.level() - f.level())):
			opp = o
	var b := Bout.new()
	b.id = w.new_id()
	b.a = f.id
	b.b = opp.id
	b.division = f.division
	b.rounds = 3
	b.week = w.week + 7
	b.status = "marcada"
	w.bouts[b.id] = b
	f.bout_id = b.id
	w.user_team().balance = 20000.0
	Camp.ensure(w, f)
	Rt.reset_plan(w, f)
	for i in 3:
		Rt.close_week(w, f)
		w.week += 1
	Rt.sync(w, f)
	var s := UIManager.current()
	check(s.get_script().resource_path.ends_with("athlete_camp_screen.gd"), "Quadro do camp aberto")
	s.refresh()
	await frames(4)
	await shot("01-camp")
	if s._scroll_node.get_v_scroll_bar().max_value > s._scroll_node.size.y + 4.0:
		s._scroll_node.scroll_vertical = 99999
		await frames(2)
		await shot("02-camp-baixo")
		s._scroll_node.scroll_vertical = 0
	s._open_pick(1, 0)
	await frames(4)
	s._try("off")
	await frames(3)
	await shot("03-trocar")
	var was := float(Rt.night(w, f).form)
	s._take("off")
	await frames(3)
	check(String(Rt.plan(w, f)[1][0]) == "off" and absf(float(Rt.night(w, f).form) - was) > 0.0005, "A troca muda a noite")
	Rt.played(w, f, "saco", 0.9)
	Rt.state(w, f)["sore"] = 2
	s.refresh()
	await frames(3)
	await shot("04-marcas")
	s._open_pick(6, 0)
	await frames(3)
	await shot("05-domingo")
	s._take_sunday("familia")
	w.week = b.week
	Rt.state(w, f)["kg"] = Rt.limit(w, f) * 1.075
	s.refresh()
	await frames(3)
	await shot("06-semana-da-luta")


func _pick(key: String) -> void:
	var talk: Control = UIManager.current()._talk
	var opts: Array = talk._scene.get("options", [])
	for i in opts.size():
		if String(opts[i].k) == key:
			talk._choose(i)
			return
	check(false, "opção %s na conversa" % key)


func _say_all() -> void:
	var talk: Control = UIManager.current()._talk
	for i in 8:
		if talk._asking or not talk.visible:
			break
		talk._born = 0
		talk.advance()
	await frames(2)


func _gym() -> void:
	var w := GameManager.world
	var f := Mode.selected(w)
	var tier := arg("tier", "")
	if tier != "":
		Day.home(w).reputation = [20.0, 50.0, 80.0][int(tier)]
	await shot("00-inicio")
	var start := Time.get_ticks_msec()
	UIManager.push("place")
	var s := UIManager.current()
	s._pad.touch = not "--pc" in OS.get_cmdline_user_args()
	check(s.screen_name == "place" and s._view != null, "Academia aberta em %d ms" % (Time.get_ticks_msec() - start))
	await run(0.5)
	await shot("01-chegada")
	await run(3.0)
	check(s._view.people.size() >= 2, "Gente na academia: %d" % s._view.people.size())
	await shot("02-salao")
	# Anda até o técnico e conversa.
	var coach: RefCounted = s._view.person("tecnico")
	check(coach != null, "Técnico no lugar")
	s._view.go_to(coach.at / M, {"who": coach, "name": coach.label})
	await run(14.0, func() -> bool: return s._mode == "conversa")
	check(s._mode == "conversa" and s._talk.visible, "Conversa com o técnico")
	await run(1.4)
	await shot("03-tecnico")
	print("fala: ", s._talk._text)
	await _say_all()
	await shot("04-opcoes")
	for o: Dictionary in s._talk._scene.options:
		print("   - ", o.t)
	_pick("dica")
	await run(0.6)
	print("dica: ", s._talk._text, "  ", Day.state(w).tip)
	await _say_all()
	_pick("")
	await frames(2)
	check(s._mode == "anda", "Fim da conversa")
	# Treino no saco, jogado até o fim.
	var bag: Dictionary = s._spot("saco")
	s._view.go_to(bag.at, bag)
	await run(14.0, func() -> bool: return s._mode == "treino")
	check(s._mode == "treino", "Treino no saco")
	if s._mode == "treino":
		await _play(s, "05-saco")
	check(s._mode == "nota", "Nota do treino")
	await run(1.2)
	await shot("06-nota")
	if s._result != null:
		s._result.closed.emit()
	await run(0.6)
	await shot("07-depois")
	# Um colega, se houver.
	for b: RefCounted in s._view.people:
		if b.role == "colega":
			s._view.go_to(b.at / M, {"who": b, "name": b.label})
			await run(14.0, func() -> bool: return s._mode == "conversa")
			if check(s._mode == "conversa", "Conversa com colega"):
				await run(1.2)
				print("colega: ", b.label, " fala ", s._talk._text)
				await shot("08-colega")
				await _say_all()
				for o: Dictionary in s._talk._scene.options:
					print("   - ", o.t)
				_pick("")
			break
	# Porta: fecha a semana e volta ao mesmo salão.
	var before := w.week
	s._ask_leave()
	await frames(2)
	await _say_all()
	await shot("09-porta")
	_pick("semana")
	# A virada roda em outra thread: espera pelo relógio, não por quadros.
	var clock := Time.get_ticks_msec()
	while Time.get_ticks_msec() - clock < 40000:
		await get_tree().create_timer(0.1).timeout
		if w.week > before and not GameManager.turning and UIManager.current() != s:
			break
	check(w.week == before + 1, "Semana fechada pela porta")
	check(UIManager.current().screen_name == "place", "Semana nova na academia")
	await run(3.0)
	await shot("10-semana-nova")


## Cara a cara com o técnico e com cada colega: confere o enquadramento.
func _faces() -> void:
	UIManager.push("place")
	var s := UIManager.current()
	s._pad.touch = not "--pc" in OS.get_cmdline_user_args()
	await run(3.0)
	for b: RefCounted in s._view.people.duplicate():
		s._view.go_to(b.at / M, {"who": b, "name": b.label})
		await run(14.0, func() -> bool: return s._mode == "conversa")
		await run(1.0)
		var hero: RefCounted = s._view.hero
		var cam: Camera3D = s._view.cam
		var eye := Vector2(cam.global_position.x, cam.global_position.z)
		print(b.role, " distancia ", snappedf(hero.at.distance_to(b.at) / M, 0.01), " camera-atleta ", snappedf(eye.distance_to(hero.at) / M, 0.01), " camera-outro ", snappedf(eye.distance_to(b.at) / M, 0.01), " rumo atleta ", snappedf(hero.yaw, 0.01), " rumo outro ", snappedf(b.yaw, 0.01), " linha ", snappedf((b.at - hero.at).angle(), 0.01), " cabeca ", s._view.on_screen(hero.head), " ", s._view.on_screen(b.head), " tela ", s._view.size)
		await shot("fala-" + b.role + str(b.fid))
		await _say_all()
		await run(0.3)
		await shot("opcoes-" + b.role + str(b.fid))
		_pick("")
		await run(0.5)


## Um aparelho só, do começo à nota: `--cena=treino --treino=saco --fotos=3,12,30,38`.
## `--golpe=chute_corpo` põe um golpe em treino; com `--pronto`, faltando um dia para ficar no ponto.
func _put_study(w: GameWorld, f: Fighter) -> void:
	var k := arg("golpe", "")
	if k == "":
		return
	Arms.offers(w, f)
	(Arms.state(w, f).know as Dictionary).erase(k)
	Arms.take(w, f, {"k": k, "r": "tecnico", "n": String(Day.coach(w).name)})
	Arms.studying(w, f)["x"] = 97.0 if "--pronto" in OS.get_cmdline_user_args() else 38.0


## O ranking e a ficha de um rival, do jeito que o atleta vê; depois a ficha dele mesmo.
func _ranking() -> void:
	var w := GameManager.world
	var f := Mode.selected(w)
	UIManager.switch_area("rankings")
	RenderingServer.render_loop_enabled = true
	await rest(2.5)
	await shot("1-ranking")
	var near: Array = (w.rankings.get(f.division, []) as Array).filter(func(id: int) -> bool: return Matchmaker.challenge_block_reason(w, f, w.fighter(id), false).is_empty())
	print("pode desafiar ", near.size())
	for id: int in [near[0] if not near.is_empty() else int((w.rankings[f.division] as Array)[0]), f.id]:
		UIManager.push("fighter", {"id": id})
		RenderingServer.render_loop_enabled = true
		await rest(2.0)
		await shot("2-ficha-%s" % ("dele" if id == f.id else "rival"))
		UIManager.back()


## Espera os rostos do cartaz ficarem impressos.
func _inked(s: Control) -> void:
	RenderingServer.render_loop_enabled = true
	var t := 0.0
	while t < 6.0:
		await rest(0.25)
		t += 0.25
		var faces: Array = s._photo._faces if "_faces" in s._photo else []
		if faces.all(func(p: Control) -> bool: return p._tex != null) and t >= 0.5:
			break
	RenderingServer.render_loop_enabled = false


## A trajetória: joga umas semanas para haver luta de verdade, pendura medalhas e passa por cada página.
func _path() -> void:
	var w := GameManager.world
	var f := Mode.selected(w)
	var tries := 0
	while not Am.on(w) and f.history.size() < int(arg("lutas", "1")) and tries < int(arg("semanas", "30")) and not f.retired:
		tries += 1
		var offers := Mode.offers(w, f)
		if not offers.is_empty():
			Mode.book(w, offers[0])
		for d: Dictionary in Decisions.of_fighter(w, f.id):
			Decisions.resolve(w, int(d.id), 0)
		Career.advance_week(w, true)
		if tries % 4 == 0:
			await frames(1)
	if tries > 0:
		GameManager.flush()
	print("lutas no jogo ", f.history.size(), " em ", tries, " semanas, ", f.record_text())
	var trail: Array = []
	for i in 14:
		var at := {}
		for k: String in Fighter.ATTRS:
			at[k] = clampi(roundi(f.a(k) - (13 - i) * (float(hash(k) % 9) - 1.5) * 0.12 + sin(i * 1.7 + hash(k) % 7)), 20, 99)
		trail.append([w.week - (14 - i) * 8, at])
	w.athlete["trail"] = trail
	f.alog.append([w.week - 3, "maos", 2.0, "camp"])
	f.vida["medalhas"] = [[3, "copa", 1, "Copa da Cidade"], [20, "est", 2, "Estadual"], [44, "nac", 3, "Nacional"]]
	(Am.state(w) as Dictionary)["log"] = [{"w": w.week - 60, "k": "est", "id": 1, "name": "Estadual", "city": "Lima", "place": 2, "f": [[-1, "Diego Salas", "PE", true, "KO", 2, 61.0, 4], [-1, "Iván Rojas", "PE", false, "DEC", 3, 180.0, 2]]},
		{"w": w.week - 30, "k": "nac", "id": 2, "name": "Nacional", "city": "Cusco", "place": 1, "f": [[-1, "Luis Peña", "PE", true, "FIN", 1, 100.0, 8], [-1, "Iván Rojas", "PE", true, "DEC", 3, 180.0, 2]]}] if Am.state(w).has("log") else []
	UIManager.restart_career()
	await frames(3)
	UIManager.switch_area("athlete_history")
	var s := UIManager.current()
	check(s.screen_name == "athlete_path" or s is BaseScreen and "_mode" in s, "A trajetória nova abre")
	for part: String in arg("partes", "indice,lutas,evolucao,caca,ganhos").split(","):
		s._open(part)
		await _inked(s)
		await shot("%s-1" % part)
		if s._rows.size() > 1 and part != "indice":
			print(part, " ", s._rows.map(func(r: Control) -> String: return String(r.accessibility_name)))
			s._pick(s._rows.size() - 1 if part != "evolucao" else 7, true)
			await _inked(s)
			await shot("%s-2" % part)
	s._open("indice")
	check(not s.editor_back(), "Voltar do índice sai da página")


## A página dos golpes: o arsenal, quem ensina, a folha de trocar e o golpe que acabou de ficar pronto.
## Os patrocínios: três propostas na mesa, duas marcas costuradas, e depois a assinatura de uma terceira.
func _brands() -> void:
	const Brands := preload("res://scripts/systems/athlete_brands.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	if "--liga" not in OS.get_cmdline_user_args():
		f.promo = {}
	w.user_team().balance = 20000.0
	var s := Brands.state(w)
	for i in 5:
		var o := Brands._make(w, f, Brands._dice(w, ["foto", i]), 0.3)
		if not o.is_empty():
			s.offers.append(o)
	for place: String in ["lateral", "camisa"] if "--liga" not in OS.get_cmdline_user_args() else ["treino"]:
		print("assina ", Brands.sign_deal(w, f, int(s.offers[0].id), place, "fixo"))
	for d: Dictionary in s.deals:
		d.got = float(d.wk) * 9.0
	UIManager.push("athlete_brands")
	var page := UIManager.current()
	await _brand_turn(page)
	await shot("01-lugares")
	for place: String in arg("lugares", "lateral,tras,camisa").split(","):
		page._pick(place)
		await _brand_turn(page)
		await shot("02-" + place)
	if s.offers.is_empty():
		return
	page._open_offer(int(s.offers[0].id))
	await _brand_turn(page)
	await shot("03-proposta")
	var at: String = page._place
	page._pick("frente" if "--liga" not in OS.get_cmdline_user_args() else "redes")
	await _brand_turn(page)
	await shot("04-outro-lugar")
	page._haggle()
	print("pediu mais: ", page._said, " melhor lugar era ", at)
	if page._mode == "proposta":
		page._sign_now()
	await _brand_turn(page, 0.25)
	await shot("05-assinado")
	check(s.deals.size() >= 2, "Contratos %s" % [s.deals.map(func(d: Dictionary) -> String: return "%s %s %s" % [d.n, d.at, d.wk])])
	page._pick(String(s.deals[0].at))
	page._open("contrato")
	await _brand_turn(page)
	await shot("06-contrato")


## O escritório: dinheiro e agenda, a escolha da semana e as aulas.
func _office() -> void:
	const Brands := preload("res://scripts/systems/athlete_brands.gd")
	const Program := preload("res://scripts/systems/athlete_program.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	f.promo = {}
	w.user_team().balance = 8200.0
	var s := Brands.state(w)
	for i in 3:
		var o := Brands._make(w, f, Brands._dice(w, ["foto", i]), 0.3)
		o.ask = "presenca" if i == 0 else "posts"
		s.offers.append(o)
	Brands.sign_deal(w, f, int(s.offers[0].id), "lateral", "fixo")
	s.deals[0].next = w.week + 4
	_book_fight()
	Program.schedule(w, w.week + 1, "fisio")
	Program.schedule(w, w.week + 2, "familia")
	await rest(0.3)
	await shot("00-casa")
	UIManager.push("athlete_office")
	await rest(0.4)
	await shot("01-agenda")
	UIManager.current()._pick_week(4)
	await rest(0.3)
	await shot("02-semana")
	UIManager.current()._change("staff")
	await rest(0.3)
	await shot("03-aulas")
	var school: Dictionary = Program.schools(w)[0]
	for k: String in preload("res://scripts/systems/coaching.gd").SKILLS[school.role]:
		if Program.enroll(w, school, k, false) == "":
			break
	UIManager.current().refresh()
	await rest(0.3)
	await shot("04-em-aula")


## As decisões de carreira: categoria, sair da luta, parar, depois e quem segue.
func _turns() -> void:
	const Turns := preload("res://scripts/systems/athlete_turns.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	f.vida.erase("cats")
	var b := _book_fight()
	UIManager.push("athlete_turn", {"parte": "sair"})
	await rest(0.5)
	await shot("01-sair")
	UIManager.back()
	await rest(0.2)
	if b != null:
		Turns.pull_out(w, f, "corpo")
	UIManager.push("athlete_turn", {"parte": "categoria"})
	await rest(0.5)
	await shot("02-categoria")
	UIManager.current()._pick(UIManager.current()._items.size() - 1)
	await rest(0.5)
	await shot("03-subir")
	UIManager.back()
	f.ko_log = [1, 2, 3]
	UIManager.push("athlete_turn", {"parte": "parar"})
	await rest(0.5)
	await shot("04-parar")
	Turns.stop(w, f)
	w.user_team().balance = 60000.0
	UIManager.current().refresh()
	await rest(0.5)
	await shot("05-depois")
	Turns.choose(w, f, "academia")
	UIManager.current()._open("aluno")
	await rest(0.6)
	await shot("06-aluno")
	check(UIManager.current()._items.size() > 0, "Tem quem siga")
	UIManager.goto("hub")
	await rest(0.6)
	await shot("07-casa-parado")


## A última noite: a cena inteira, do microfone à porta da jaula.
func _farewell() -> void:
	const Turns := preload("res://scripts/systems/athlete_turns.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	f.titles_won = int(arg("cintas", "1"))
	Turns.announce(w, f)
	f.last_fight_week = w.week + 1
	check(Turns.due(w, f), "Falta tirar as luvas")
	if "--papel" in OS.get_cmdline_user_args():
		AppSettings.no_rigs = true
	UIManager.push("farewell")
	var s := UIManager.current()
	if AppSettings.no_rigs:
		await rest(1.5)
		await shot("papel")
		return
	var start := Time.get_ticks_msec()
	while s._act == null and Time.get_ticks_msec() - start < 40000:
		await get_tree().process_frame
		s._process(0.034)
	if not check(s._act != null, "Jaula montada em %d ms" % (Time.get_ticks_msec() - start)):
		return
	var a: Control = s._act
	a.touch = not "--pc" in OS.get_cmdline_user_args()
	var robot: GDScript = a.get_script()
	robot.ROBOT = int(arg("escolha", "1"))
	var times: Array = Array(arg("fotos", "2,7,14,16,21,24,27,28.4,31,34,38,43,46").split(",")).map(func(t: String) -> float: return float(t))
	var t := 0.0
	var taken := 0
	var last := ""
	while is_instance_valid(s) and not s._done and t < float(arg("ate", "90")):
		t += 0.034
		s._process(0.034)
		s._view._process(0.034)
		if a.phase != last:
			last = a.phase
			print("  %.1f s %s" % [t, last])
		if taken < times.size() and t > float(times[taken]):
			taken += 1
			await shot("%02d-%s" % [taken, a.phase])
	robot.ROBOT = -1
	check(f.retired and UIManager.current().screen_name == "athlete_turn", "Carreira fechada em %.0f s" % t)
	await rest(0.5)
	await shot("99-depois")


## O sparring da carreira: a página, um treino jogado por robô, a fila e o que fica.
func _tatame() -> void:
	const Spar := preload("res://scripts/systems/athlete_sparring.gd")
	var w := GameManager.world
	var f := Mode.selected(w)
	People.ensure(w, f)
	f.condition = 92.0
	UIManager.push("athlete_spar")
	await faces(6.0)
	var s := UIManager.current()
	print("treinos ", s._jobs, " parceiros ", s._mates.map(func(m: Fighter) -> String: return "%s %.0f" % [m.short_name(), m.level()]), " atleta %.0f" % f.level())
	check(s._jobs.size() >= 5 and s._mates.size() >= 2, "Há treinos e parceiros")
	for i in s._jobs.size():
		s._pick(i)
		var why := Spar.blocked(w, f, s._jobs[i])
		check(why == "", "%s livre %s" % [s._jobs[i], why])
	s._pick(0)
	await rest(0.4)
	await shot("01-escolha")
	var only := arg("treino", "")
	if only != "":
		s._jobs = [only]
		s._at = 0
	else:
		s._pick(1)
	s._start()
	await _spar_round("02-round")
	check(UIManager.current() == s and s._mode == "nota", "O treino voltou com a nota")
	print("  nota %.2f tempo %.0f s linhas " % [float(s._got.get("score", -1)), float(s._got.get("secs", 0))], s._got.get("lines", []))
	for r: Dictionary in s._all:
		print("  ", r.landed, " de ", r.thrown, " pontos ", r.points, " pedidos ", r.calls, " metas ", r.goals.map(func(g: Dictionary) -> String: return "%s %d/%d" % [g.k, g.at, g.n]))
	await rest(0.4)
	await shot("03-nota")
	# A fila, com o resumo inventado: o que se confere aqui é a conta e a tela entre um parceiro e outro.
	s._mode = "escolha"
	s.refresh()
	s._pick(s._jobs.find("rei"))
	await rest(0.4)
	await shot("04-rei")
	s._job = "rei"
	s._line = Spar.queue(w, f)
	s._faced = []
	s._all = []
	var fake := func(mine: int, his: int) -> Dictionary:
		return {"finished": true, "rounds": 1, "seconds": 60.0, "landed": [mine, his], "thrown": [30, 30], "takedowns": [0, 0], "taps": [0, 0], "control_s": [0.0, 0.0],
			"goals": [], "by": {"jab": 6}, "taken": {"head": his, "body": 2, "legs": 1}, "points": mine * 130, "calls": [3, 5], "knockout": false, "winner": -1}
	for i in 3:
		s._faced.append(s._mate_now())
		s._back_from(fake.call(18 - i, 9 + i))
	check(s._mode == "fila", "Ganhou, fica no tatame")
	s.refresh()
	await rest(0.5)
	await shot("05-fila")
	s._faced.append(s._mate_now())
	s._back_from(fake.call(6, 15))
	check(s._mode == "nota" and int(Spar.state(w).rei) == 3, "Perdeu, sai: recorde %d" % int(Spar.state(w).rei))
	s.refresh()
	await rest(0.5)
	await shot("06-nota-rei")


func _spar_round(name_: String) -> void:
	var scr: Control = UIManager.current()
	if not check(scr.screen_name == "sparring", "O octógono da academia abriu"):
		return
	scr.set_process(false)
	var n := 0
	var took := 0
	while scr._phase != "fim" and n < 9000:
		n += 1
		if scr._phase == "descanso":
			scr._again()
		if scr._pad != null and scr._phase == "luta":
			var ev := InputEventJoypadMotion.new()
			ev.axis = JOY_AXIS_LEFT_X
			ev.axis_value = clampf(1.1 - scr._e.direct_range, -0.9, 0.9) if scr._e.pos == "solto" else 0.0
			scr._pad.handle(ev)
			if n % 16 == 0:
				for down: bool in [true, false]:
					var tap := InputEventJoypadButton.new()
					tap.button_index = [JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_X, JOY_BUTTON_B][(n / 16) % 4]
					tap.pressed = down
					scr._pad.handle(tap)
		scr._process(1.0 / 30.0)
		scr._stage._process(1.0 / 30.0)
		if took < 2 and n > 300 + took * 260:
			took += 1
			await shot("%s-%d" % [name_, took])
	await rest(0.3)
	await shot(name_ + "-fim")
	scr._finish()
	await rest(0.5)


func _brand_turn(page: Control, seconds := 1.3) -> void:
	var t := 0.0
	while t < seconds:
		t += 0.05
		if page._stage != null:
			page._stage._process(0.05)
			page._stage._view._process(0.05)
		await get_tree().process_frame


func _moves() -> void:
	var w := GameManager.world
	var f := Mode.selected(w)
	for k: String in ["chute_corpo", "direto"]:
		if Arms.edge(w, f, k) > 0.0:
			Arms.state(w, f).know[k]["ko"] = 2
	_put_study(w, f)
	if arg("parte", "") == "novo":
		await _new_move(w, f)
		return
	UIManager.push("athlete_moves")
	var s := UIManager.current()
	await _stage_ready(s)
	for slot: String in arg("lugares", "mf,pt,queda,fin").split(","):
		s._pick_slot(slot)
		await _spin(s, float(arg("tempo", "0.75")) if slot in Arms.LIMBS else 2.6)
		await shot("01-" + slot)
	if not Arms.studying(w, f).is_empty():
		s._pick_study()
		await _spin(s, 0.8)
		await shot("02-treino")
	s._learn()
	await _spin(s, 0.8)
	for i in mini(int(arg("ofertas", "4")), s._rows.size()):
		s._pick_offer(i)
		await _spin(s, 0.75)
		print("oferta ", s._rows[i].title, " | ", s._rows[i].under, " | ", s._rows[i].when)
		await shot("03-oferta-%d" % (i + 1))
	s.editor_back()
	for slot: String in Arms.SLOTS:
		print(slot, " ", Arms.known(w, f, slot).map(func(k: String) -> String: return "%s %d" % [k, roundi(Arms.edge(w, f, k))]))
		if Arms.known(w, f, slot).size() > 1:
			s._open_slot(slot)
			await frames(6)
			await shot("04-trocar")
			UIManager.close_modal()
			break


func _new_move(w: GameWorld, f: Fighter) -> void:
	var got := arg("novo", "chute_alto")
	Arms.state(w, f).know[got] = {"x": 14.0, "w": w.week, "r": "tecnico", "n": String(Day.coach(w).name)}
	UIManager.push("athlete_moves", {"novo": got})
	var s := UIManager.current()
	await _stage_ready(s)
	await _spin(s, float(arg("tempo", "0.75")))
	await shot("05-novo")


## Espera os rostos e a montagem da cena do golpe.
func _stage_ready(s: Control) -> void:
	var t0 := Time.get_ticks_msec()
	await frames(4)
	while s._stage != null and s._stage._shown != s._stage.scene and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame


func _spin(s: Control, seconds: float) -> void:
	await frames(2)
	if s._stage == null:
		return
	for i in roundi(seconds / 0.034):
		s._stage._process(0.034)
	await get_tree().process_frame


func _drill(id: String) -> void:
	_put_study(GameManager.world, Mode.selected(GameManager.world))
	UIManager.push("place")
	var s := UIManager.current()
	s._pad.touch = not "--pc" in OS.get_cmdline_user_args()
	await run(3.0)
	var spot: Dictionary = s._spot(arg("lugar", String({"manopla": "tatame", "sprawl": "tatame", "chutes": "tatame"}.get(id, id))))
	s._view.put_hero(s._view.hero, spot.at, ((spot.mark as Vector2) - (spot.at as Vector2)).angle())
	s._try_drill(id, spot)
	check(s._mode == "treino", "Treino aberto: " + id)
	if s._mode != "treino":
		return
	await _play(s, id)
	check(s._mode == "nota", "Nota do treino")
	await run(2.2)
	await shot(id + "-nota")
	if s._result != null:
		print("pontos ", s._result.points, "  quadro ", s._result.board, "  partes ", s._result.parts, "  ganhos ", s._result.gains, "  golpe ", s._result.study, "  nota ", s._result.note)
		if bool(s._result.study.get("now", 0.0) >= 100.0):
			s._result.closed.emit()
			await frames(6)
			var page := UIManager.current()
			if check(page.screen_name == "athlete_moves", "Golpe novo abre a página"):
				await _stage_ready(page)
				await _spin(page, 0.75)
				await shot(id + "-golpe-novo")


## Joga o treino aberto do jeito mais simples que pontua, para percorrer a tela inteira.
func _play(s: Control, label: String) -> void:
	var d: Control = s._drill
	var press := 0.0
	var clock := 0.0
	var taken := 0
	var times: Array = Array(arg("fotos", "3,10").split(",")).map(func(t: String) -> float: return float(t))
	while s._mode == "treino" and clock < 90.0:
		clock += 0.034
		press -= 0.034
		if d.on and not d.over and d.has_method("bot"):
			# `--lento=0.3`: reação de gente, para acertar as marcas da casa por jogo de verdade.
			if clock >= press:
				d.bot(clock)
				press = clock + float(arg("lento", "0")) * randf_range(0.4, 1.6)
		elif d.on and not d.over and "combo" in d and press <= 0.0 and d.rest <= 0.0 and d.step_i < d.combo.size():
			d._down(String(d.combo[d.step_i]))
			press = 0.34
		s._process(0.034)
		s._view._process(0.034)
		if taken < times.size() and clock > float(times[taken]):
			taken += 1
			await shot("%s-%d" % [label, taken])
		if not is_instance_valid(d):
			break
	await frames(2)
