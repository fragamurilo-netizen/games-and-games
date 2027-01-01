extends Node
## O modo Atleta vivido por dentro, numa carreira de verdade: entra na academia, conversa, treina e fecha a semana.
## godot --script res://tools/design_shots.gd -- --runner=vida_atleta_runner --out=DIR [--pc] [--real] [--cena=academia] [--tier=0..2]
## Somente em perfil de teste. Com uma carreira já salva no perfil, continua dela (mais rápido).
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Creation := preload("res://scripts/ui/screens/new_career_screen.gd")
const M := 4.08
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
	await frames(2)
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
		if screen._talk.visible:
			screen._talk._process(0.034)
		if until.is_valid() and bool(until.call()):
			break
	await get_tree().process_frame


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
		"celular":
			await _phone()
		"camp":
			await _camp()
		"nada":
			pass
	print("fotos ", photos, " falhas ", failures)
	get_tree().quit(1 if failures > 0 else 0)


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
func _drill(id: String) -> void:
	UIManager.push("place")
	var s := UIManager.current()
	s._pad.touch = not "--pc" in OS.get_cmdline_user_args()
	await run(3.0)
	var spot: Dictionary = s._spot(arg("lugar", String({"manopla": "tatame", "sprawl": "tatame"}.get(id, id))))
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
		print("pontos ", s._result.points, "  quadro ", s._result.board, "  partes ", s._result.parts, "  ganhos ", s._result.gains)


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
