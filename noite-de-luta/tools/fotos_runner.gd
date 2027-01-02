extends Node
## Fotos de telas escolhidas, em segundos: abre carreiras já salvas em vez de criar o mundo a cada vez.
## Use pastas XDG descartáveis. Uma vez, para gravar as três carreiras (espaços 1, 2 e 3):
##   godot --headless … --runner=fotos_runner --preparar [--mundo=real|espelho] [--semanas=12]
## Depois, quantas vezes quiser, copiando essa pasta:
##   --runner=fotos_runner --papel=empresario|presidente|atleta|nenhum --out=PASTA --telas=LISTA
## Cada item da LISTA (separados por vírgula): `nome`, `area.nome` (troca a aba), com opções coladas:
##   `:chave=valor` (repete) · `~600` rola até 600 · `!metodo` chama um método da tela depois de abrir ·
##   `?Texto` aperta o botão que tem esse texto (repete: `?Equipe?Miller` aperta um e depois o outro).
## Valores especiais: @me (primeiro atleta da casa), @rival, @champ, @bout, @event, @noite, @bonus, @fechada, @offer, @alvo (quem aceita ouvir um desafio);
## na presidência, @vago, @vez e @interino (uma categoria nessa situação) e, em `com=`, @rival_viva, @reality, @reality_no_ar e @propostas_tv.
## Com --fixed-fps 60 o desenho fica desligado nas esperas. Não use partículas de GPU nas telas fotografadas.

const AthleteCareer := preload("res://scripts/systems/athlete_career.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")

var out_dir := "user://shots"
var prefix := ""
var _role := "nenhum"
var _list := PackedStringArray()
var _n := 0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			_role = a.substr(8)
		elif a.begins_with("--telas="):
			_list = a.substr(8).split(",", false)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	if "--preparar" in OS.get_cmdline_user_args():
		_prepare()
		return
	AppSettings.intro = false
	AppSettings.reduce_motion = "--parado" in OS.get_cmdline_user_args()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	RenderingServer.render_loop_enabled = false
	await _frames(10)
	await UIManager.screens_ready()
	var slot := ["empresario", "presidente", "atleta"].find(_role) + 1
	if slot > 0:
		GameManager.use_slot(slot, false)
		if not await GameManager.load_save_async():
			print("sem carreira no espaço %d: rode --preparar antes" % slot)
			get_tree().quit(1)
			return
		UIManager.goto("hub")
		await _frames(6)
	for item in _list:
		await _take(item)
	get_tree().quit()


func _take(whole: String) -> void:
	var item := whole.get_slice("?", 0)
	var taps := whole.split("?", false).slice(1)
	var method := item.get_slice("!", 1) if "!" in item else ""
	var rest := item.get_slice("!", 0)
	var down := int(rest.get_slice("~", 1)) if "~" in rest else 0
	var parts := rest.get_slice("~", 0).split(":")
	var name := parts[0]
	var params := {}
	for i in range(1, parts.size()):
		params[parts[i].get_slice("=", 0)] = _value(parts[i].get_slice("=", 1))
	UIManager.close_all_modals()
	if name.begins_with("area."):
		UIManager.switch_area(name.substr(5))
	else:
		UIManager.goto("hub" if GameManager.has_career() else "menu")
		await _frames(2)
		if name not in ["hub", "menu"] or not params.is_empty():
			UIManager.push(name, params)
	await _frames(10)
	# As telas de exibição leem os elencos antes de montar.
	var guard := 0
	while UIManager.current().get("_loaded") == false and guard < 6000:
		await get_tree().process_frame
		guard += 1
	await _frames(6)
	if method != "":
		UIManager.current().call(method)
		await _frames(6)
	for words in taps:
		_press(words)
		await _frames(12)
	if down > 0 and UIManager.current().scroll() != null:
		UIManager.current().scroll().scroll_vertical = down
		await _frames(4)
	# Retrato novo é fotografado num SubViewport: precisa do desenho ligado.
	RenderingServer.render_loop_enabled = Portraits.pending() > 0
	guard = 0
	while Portraits.pending() > 0 and guard < 1200:
		await get_tree().process_frame
		guard += 1
	# A vitrine do cinturão lê a peça em segundo plano e imprime a gravação num SubViewport.
	guard = 0
	while guard < 600 and get_tree().get_nodes_in_group(BeltStage.SIDE).any(func(s: Node) -> bool: return s.is_visible_in_tree() and (s._belt == null or s._belt.ink.texture == null)):
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		guard += 1
	# O corpo em 3D da seleção é montado e fotografado um por vez.
	guard = 0
	while guard < 600 and UIManager.current().find_children("*", "Control", true, false).any(_body_due):
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		guard += 1
	RenderingServer.render_loop_enabled = false
	await _frames(40)
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	_n += 1
	var label := whole.replace("?", "_").replace("/", "-").replace(" ", "-").replace(":", "_").replace("=", "-").replace("~", "_r").replace("!", "_").replace("@", "").replace(".", "_")
	get_viewport().get_texture().get_image().save_png("%s/%s%02d_%s.png" % [out_dir, prefix, _n, label])
	RenderingServer.render_loop_enabled = false
	print("[foto] ", whole)


func _body_due(n: Node) -> bool:
	return n.get_script() == Figure and n.is_visible_in_tree() and n._f != null and n._tex == null and n._flat == null


func _press(words: String) -> void:
	var under: Node = get_tree().root if UIManager._modals.is_empty() else UIManager._modals.back()
	for b: BaseButton in under.find_children("*", "BaseButton", true, false):
		var said := (String(b.get(&"text")) if b is Button else "") + "|" + b.accessibility_name
		if b.is_visible_in_tree() and not b.disabled and words.to_lower() in said.to_lower():
			b.pressed.emit()
			return
	print("[foto] sem botão: ", words)


func _value(v: String) -> Variant:
	var w := GameManager.world
	match v:
		"@me":
			return w.user_fighters()[0].id
		"@rival", "@champ":
			for div: String in w.champions:
				var c := w.fighter(int(w.champions[div]))
				if c != null and not w.is_user_fighter(c):
					return c.id
		"@bout":
			var mine := Career.pending_user_bouts(w)
			if not mine.is_empty():
				return (mine[0] as Bout).id
			for b: Bout in w.bouts.values():
				if b.status == "marcada":
					return b.id
		"@event":
			var next: FightEvent = null
			for e: FightEvent in (Org.upcoming_events(w) if w.is_president() else w.events.values()):
				if not e.done and (next == null or e.week < next.week):
					next = e
			return next.id if next != null else -1
		"@vaga", "@livre":
			# Uma noite com lugar no card e, em @livre, um lutador dela que ainda não tem luta.
			for e: FightEvent in Org.upcoming_events(w):
				if e.week < w.week + 5:
					continue
				for b: Bout in Org.event_bouts(w, e).slice(0, 4):
					if Org.event_bouts(w, e).size() > e.slots - 4:
						Org.cancel(w, b)
				if v == "@vaga":
					return e.id
				for d: Dictionary in Promotions.divisions(w):
					for f: Fighter in Org.roster(w, String(d.id)):
						if w.rank_of(f) in range(1, 16) and not Org.suggestions(w, e, f, 3).is_empty():
							return f.id
			return -1
		"@estadio", "@ginasio":
			# A mesma noite numa casa grande demais (e cara) ou pequena demais.
			var house := w.event(int(_value("@vaga")))
			Venue.set_type(w, house, v.substr(1))
			Venue.set_ticket(w, house, 3 if v == "@estadio" else 0)
			return house.id
		"@noite", "@bonus", "@fechada":
			# A noite de luta: o mundo anda até a semana do card. Em @bonus as lutas já aconteceram; em @fechada, as contas.
			var ev := w.event(int(_value("@event")))
			w.week = ev.week
			FightWeek.resolve_default(w, ev)
			if v != "@noite":
				for b: Bout in Org.event_bouts(w, ev):
					if b.status == "marcada":
						Career.simulate(w, b)
			if v == "@fechada":
				Org.close_event(w, ev, Org.auto_bonuses(w, ev))
			return ev.id
		"@offer":
			return int(w.offers[0]["id"]) if not w.offers.is_empty() else -1
		"@alvo":
			# Alguém que aceitaria ouvir o desafio de um atleta da casa.
			for mine: Fighter in w.user_fighters():
				for f: Fighter in w.fighters.values():
					if f.division == mine.division and Matchmaker.challenge_block_reason(w, mine, f) == "":
						return f.id
			return -1
		"@vago", "@vez", "@interino":
			# Uma categoria da presidência à espera de decisão: cinturão sem dono, a vez prometida ou o campeão machucado.
			for d: Dictionary in Promotions.divisions(w):
				var div := String(d.id)
				var c := w.fighter(int(w.champions.get(div, -1)))
				if c == null or c.bout_id >= 0 or Org.title_booked(w, div) != null:
					continue
				if v == "@vago":
					Org.record_vacate(w, div, c, "deixou o cinturão")
					w.champions[div] = -1
					return div
				if v == "@interino":
					c.injury = {"name": "Ligamento do joelho", "weeks": 22}
					return div
				for b: Bout in w.bouts.values():
					if b.status == "marcada" and b.division == div and not b.title and mini(w.rank_of(w.fighter(b.a)), w.rank_of(w.fighter(b.b))) > 0:
						Career.simulate(w, b)
						Org.Eliminators.promise(w, b)
						if Org.Eliminators.priority(w, div) >= 0:
							return div
						Org.Eliminators.entries(w).erase(div)
		"@rival_viva", "@reality", "@reality_no_ar", "@propostas_tv":
			if v == "@propostas_tv":
				TVDeal.ensure(w)
				TVDeal.make_offers(w)
				return v
			if v == "@rival_viva":
				Rival._born(w)
				for i in 8:
					Rival._month(w)
				w.rival.erase("raid")
				var at := w.week + 2
				while at % 4 != 2:
					at += 1
				Rival.make_event(w, at)
				Rival.book(w)
				return v
			Reality._open(w)
			if v == "@reality_no_ar":
				Reality.choose(w, 0, Reality.available_options(w))
			return v
		"@set":
			for o: Dictionary in w.offers:
				if int(o.get("set", -1)) >= 0:
					return int(o["set"])
			return -1
		"true", "false":
			return v == "true"
	return int(v) if v.is_valid_int() else v


## As três carreiras de sempre, cada uma no seu espaço. No mundo real a presidência é a do UFC; no espelho, a da VANTA.
func _prepare() -> void:
	var world := ""
	var weeks := 3
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--mundo="):
			world = a.substr(8)
		elif a.begins_with("--semanas="):
			weeks = int(a.substr(10))
	_dress(world)
	var w := Career.new_career("Equipe Nova Era", "", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var y := w.year()
	var m := w.month()
	var free := func(x: GameWorld) -> Array:
		var out: Array = x.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.retired and f.stage(y, m) == "profissional")
		out.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
		return out
	var pros: Array = free.call(w)
	var ams: Array = w.fighters.values().filter(func(f: Fighter) -> bool: return f.team_id < 0 and not f.is_pro())
	for f: Fighter in [pros[2], pros[5], ams[0]]:
		f.team_id = w.user_team_id
		f.contract = {"cut": 0.2, "fights": 5}
	StaffMarket.hire(w, w.staff_market[0])
	GameManager.use_slot(1)
	GameManager.start_career(w)
	var guard := 0
	while Career.pending_user_bouts(w).is_empty() and guard < 30:
		guard += 1
		if w.offers.size() > 1 and guard > 2:
			Matchmaker.accept_offer(w, w.offers[0])
		Career.advance_week(w)
	for i in range(guard, weeks):
		Career.advance_week(w)
	GameManager.save_now()
	GameManager.close_career()
	_dress(world)
	var p: GameWorld
	if world == "":
		p = Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	else:
		var top := "UFC" if world == "real" else "VANTA"
		p = Org.new_career(top, top, "USA", Color("#D20A0A" if world == "real" else "#18D9D0"), Color("#0B0B0D" if world == "real" else "#07172F"),
			Org.UFC_FUNDS[1], 2027, "Las Vegas", "UFC APEX" if world == "real" else "VANTA Forum", true, true)
	GameManager.use_slot(2)
	GameManager.start_career(p)
	for i in weeks:
		Career.advance_week(p)
	GameManager.save_now()
	GameManager.close_career()
	_dress(world)
	var a := WorldGenerator.generate(2027)
	if AthleteCareer.begin(a, (free.call(a) as Array)[3]):
		GameManager.use_slot(3)
		GameManager.start_career(a)
		for i in weeks:
			Career.advance_week(a)
		GameManager.save_now()
		GameManager.close_career()
	print("carreiras prontas")
	get_tree().quit()


## O próximo mundo gerado: o inventado, o de verdade ou o espelho (nomes da loja sobre os dados de verdade).
func _dress(world: String) -> void:
	if world != "":
		MirrorWorld.pending = world == "espelho"
		RealWorld.pending = true
