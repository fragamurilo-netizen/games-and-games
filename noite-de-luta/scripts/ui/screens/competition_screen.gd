extends BaseScreen
## Página de uma competição (1.62.0): a vitrine que as ligas têm no site delas. Sem parâmetro, é o
## diretório "Organizações do mundo" (o topo, o Contender, os circuitos continentais e as
## promoções de cada país, cada um com a marca). Com `series` (o nome sem número, ex.:
## "Amazônia Fight", "Imperium FC", "UFC"), mostra a faixa da casa com a marca e a textura, a ficha
## (desde, sede, lema, regras, pesagem, canal), o cinturão desenhado e quem o tem, quem manda na
## casa, quem saiu dali para a organização de topo, as próximas noites e as últimas.


const Circuit := preload("res://scripts/systems/circuit.gd")
const STAGES := ["qf", "sf", "f"]
const BLUE := Color("#80C5FF")
const GOLD := Color("#F8D18A")
const ScaleKit = preload("res://scripts/ui/scale_kit.gd")

var _tab := "home"
var _div := ""
var _stage := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Organizações"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	var series := String(params.get("series", ""))
	if series == "":
		_directory(w)
	else:
		_page(w, series)


# --- Diretório ----------------------------------------------------------------------------

func _directory(w: GameWorld) -> void:
	screen_title = "Organizações do mundo"
	screen_subtitle = "Da liga de bairro ao topo"
	UIManager.refresh_chrome()
	var c := reset()
	var tops: Array = [Promotions.top_short(), "Contender Series"]
	c.add_child(UIKit.menu_row("globe", "Circuito mundial", "Agenda e resultados por organização", UIManager.push.bind("circuito", {"tab": "agenda"})))
	var rows: Array = []
	for s: String in tops:
		rows.append(_org_row(w, s, Promotions.ident_of_name(w, s + " 1")))
	c.add_child(UIKit.section_header("No topo"))
	c.add_child(UIKit.menu_group(rows))
	var leagues: Array = []
	for league: String in Leagues.KINDS:
		var idn := Promotions._league_ident(league)
		var spec := Leagues.spec(w, league)
		var line := "%s  ·  %s" % [spec.sede, Fmt.money(Leagues.prize(w)) if league == "vfl" else I18n.t("Cinturão")]
		leagues.append(_org_row(w, Leagues.short_of(league), idn, line))
	c.add_child(UIKit.section_header("Ligas mundiais"))
	c.add_child(UIKit.menu_group(leagues))
	c.add_child(UIKit.section_header("Circuitos continentais"))
	var crow: Array = []
	var cont: Dictionary = DataDB.mma()["continental"]
	for confed: String in cont:
		crow.append(_org_row(w, String(cont[confed]), Promotions.circuit_ident(confed)))
	c.add_child(UIKit.menu_group(crow))
	# Promoções de cada país, agrupadas pelo continente da nação.
	var by_conf := {}
	for nat: String in DataDB.mma().get("national_promos", {}):
		if nat.begins_with("_"):
			continue
		var confed := Promotions.circuit_of_nation(nat)
		if not by_conf.has(confed):
			by_conf[confed] = []
		for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
			(by_conf[confed] as Array).append([String(pr[0]), nat])
	for confed: String in cont:
		if not by_conf.has(confed):
			continue
		c.add_child(UIKit.section_header(I18n.t("Promoções · %s") % I18n.t(String({"UEFA": "Europa", "CONMEBOL": "América do Sul", "CONCACAF": "América do Norte e Central",
			"CAF": "África", "AFC": "Ásia", "OFC": "Oceania"}.get(confed, confed)))))
		var prow: Array = []
		for it: Array in by_conf[confed]:
			prow.append(_org_row(w, String(it[0]), Promotions.ident_of_name(w, String(it[0]) + " 1"), DataDB.nation_name(String(it[1]))))
		c.add_child(UIKit.menu_group(prow))


func _org_row(w: GameWorld, series: String, ident: Dictionary, sub: String = "") -> Control:
	var p := Promotions.profile_of(w, ident)
	var line := sub
	if not p.is_empty():
		line = ("%s · " % sub if sub != "" else "") + I18n.t("Desde %d · %s") % [int(p.get("desde", 1993)), String(p.get("sede", ""))]
	var badge := OrgBadge.make(ident, 30.0)
	return UIKit.menu_row("", String(ident.get("name", series)), line, UIManager.push.bind("competicao", {"series":series}), badge)


# --- Página da competição ---------------------------------------------------------------------

func _page(w: GameWorld, series: String) -> void:
	var ident := Promotions.ident_of_name(w, series + " 1")
	if ident.is_empty():
		reset().add_child(UIKit.state_block("empty", "Organização não encontrada"))
		return
	var lk := OrgLook.of(ident)
	var league := OrgMarks.league(ident)
	screen_title = String(ident.get("name", series))
	var p := Promotions.profile_of(w, ident)
	var org := String(ident.get("league", ""))
	if org in Leagues.KINDS:
		p = Leagues.spec(w, org)
	screen_subtitle = String(p.get("sede", ""))
	UIManager.refresh_chrome()
	var c := reset()
	# Eventos da casa (pelo nome da identidade de cada noite).
	var mine: Array = []
	var names := {}
	for ev: FightEvent in w.events.values():
		if org != "" and ev.kind != org:
			continue
		var idn := Promotions.identity(w, ev)
		if String(idn.get("name", "")) == String(ident.get("name", "")) and String(idn.get("key", "")) == String(ident.get("key", "")):
			mine.append(ev)
			names[ev.name.rstrip("0123456789 ").strip_edges()] = true
	# Próximas e últimas noites.
	var next := mine.filter(func(e: FightEvent) -> bool: return not e.done and e.week >= w.week)
	next.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week < y.week)
	var past := mine.filter(func(e: FightEvent) -> bool: return e.done)
	past.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week > y.week)
	var lead: FightEvent = next.front() if not next.is_empty() else null
	if org in Leagues.KINDS:
		c.add_theme_constant_override(&"separation", UITokens.S2)
		_league_home(w, c, lk, p, org, league, mine, lead)
		if _tab == "agenda":
			if next.is_empty() and past.is_empty():
				c.add_child(UIKit.state_block("empty", "Sem eventos marcados"))
			_agenda(w, c, next, past, false)
			return
		if _tab == "home":
			return
	else:
		c.add_child(OrgHero.make(lk, p))
		if ident.key == "ufc":
			c.add_child(UIKit.button("Elenco UFC", "InkButton", UIManager.push.bind("ufc_roster", {"career":true})))
		if lead != null:
			_next_event(w, c, lead, lk)
	# Ficha.
	var fc := UIKit.card("Card", UITokens.S1)
	fc.add_child(UIKit.label("Ficha", "Section"))
	if org != "":
		fc.add_child(UIKit.kv("Sede", String(p.sede)))
		fc.add_child(UIKit.kv("Desde", str(p.desde)))
		fc.add_child(UIKit.label(p.lema, "Muted", true))
	var rules_ev: FightEvent = mine[0] if not mine.is_empty() else null
	if rules_ev != null:
		var r := Promotions.rules(w, rules_ev)
		var stage := "Octógono" if bool(r.get("cage", true)) else "Ringue com cordas"
		fc.add_child(UIKit.kv("Palco", "Gaiola circular ou ringue" if league == "one" else stage))
		fc.add_child(UIKit.kv("Regras", I18n.t(String(r.get("name", "")))))
		fc.add_child(UIKit.kv("Pesagem", I18n.t(String(Promotions.WEIGH_TEXT.get(String(r.get("weigh", "vespera")), "")))))
		fc.add_child(UIKit.kv("Pontuação", "Por round" if String(r.get("judging", "round")) == "round" else "Pela luta inteira"))
	if String(lk.get("channel", "")) != "":
		fc.add_child(UIKit.kv("Transmissão", String(lk["channel"])))
	fc.add_child(UIKit.kv("Noites no calendário", str(mine.filter(func(e: FightEvent) -> bool: return not e.done).size())))
	fc.add_child(UIKit.separator())
	fc.add_child(ScaleKit.promoter(ScaleKit.Desk.profile(String(ident.get("league",ident.get("key",""))),String(ident.get("name","")))))
	c.add_child(UIKit.card_panel(fc))
	# Cinturão e campeões.
	var bc := UIKit.card("Card", UITokens.S1)
	bc.add_child(UIKit.label("Cinturão", "Section"))
	var belt := BeltArt.make(lk, 220.0)
	belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bc.add_child(belt)
	var key := String(ident.get("key", ""))
	var champs: Array = []
	for d: Dictionary in DataDB.divisions():
		var div := String(d["id"])
		var f: Fighter = null
		if key in ["ufc", "lgc", "org"]:
			f = w.fighter(int(w.champions.get(div, -1)))
		elif org != "" and w.leagues.has(org):
			f = Leagues.champion(w, ident.league, div)
		elif OrgEmblems.has(key) and key != "dwcs":
			f = Promotions.cont_champ(w, key, div)
		if f != null:
			champs.append([div, f])
	if champs.is_empty():
		if key != "reg":
			bc.add_child(UIKit.label("Sem campeões agora.", "Muted", true))
	for it: Array in champs:
		var cf: Fighter = it[1]
		var cid := cf.id
		bc.add_child(FightKit.fighter_row(w, cf, func(): UIManager.push("fighter", {"id": cid}), "%s · %s" % [Matchmaker.division_name(String(it[0])), cf.record_text()], UIColors.GOLD, "Campeã" if cf.is_female() else "Campeão"))
	if key != "dwcs":
		c.add_child(UIKit.card_panel(bc))
	else:
		UIKit.card_panel(bc).free()
	# Quem manda na casa e quem saiu dali para o topo (pelo histórico dos lutadores).
	var wins := {}
	var grads: Array = []
	# A nação da promoção (as lutas de antes do jogo só entram para quem é dali: são caras de montar).
	var home := ""
	for nat: String in DataDB.mma().get("national_promos", {}):
		if nat.begins_with("_"):
			continue
		for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
			if String(pr[0]) == series:
				home = nat
	for f: Fighter in w.fighters.values():
		var n := 0
		var fought := false
		var hist: Array = f.history
		if (home != "" and f.nation == home) or (OrgEmblems.has(key) and key not in ["lgc", "dwcs"] and Promotions.circuit_of(f) == key):
			hist = f.history + PastFights.of(w, f)
		for h: Dictionary in hist:
			var s := String(h.get("event", "")).rstrip("0123456789 ").strip_edges()
			if names.has(s) or s == series:
				fought = true
				if String(h.get("res", "")) in ["W", "V"]:
					n += 1
		if n > 0:
			wins[f.id] = n
		if fought and (key == "reg" or (OrgEmblems.has(key) and key != "lgc")):
			if Promotions.on_roster(w, f) and not f.retired:
				grads.append(f)
	if not wins.is_empty():
		var ids := wins.keys()
		ids.sort_custom(func(x: int, y: int) -> bool: return int(wins[x]) > int(wins[y]) or (int(wins[x]) == int(wins[y]) and w.fighter(x).popularity > w.fighter(y).popularity))
		var mc := UIKit.card("Card", UITokens.S1)
		mc.add_child(UIKit.label("Quem manda na casa", "Section"))
		for fid: int in ids.slice(0, 5):
			var f := w.fighter(fid)
			mc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), Matchmaker.division_name(f.division)], Color(0, 0, 0, 0),
				Fmt.plural(int(wins[fid]), "vitória", "vitórias")))
		c.add_child(UIKit.card_panel(mc))
	if not grads.is_empty():
		grads.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.popularity > y.popularity)
		var gc := UIKit.card("Card", UITokens.S1)
		gc.add_child(UIKit.label(I18n.t("Daqui para o %s") % Promotions.top_short(), "Section"))
		gc.add_child(UIKit.label(Fmt.plural(grads.size(), "atleta que passou por aqui está no elenco de cima", "atletas que passaram por aqui estão no elenco de cima"), "Muted", true))
		for f: Fighter in grads.slice(0, 4):
			var fid := f.id
			gc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [w.rank_text(f), f.record_text()]))
		c.add_child(UIKit.card_panel(gc))
	if org == "":
		_agenda(w, c, next, past)
	columnize(c, 2 if org != "" else 1, 2)


func _agenda(w: GameWorld, c: VBoxContainer, next: Array, past: Array, compact := true) -> void:
	for blk: Array in [["Próximas noites", next.slice(0, 3) if compact else next], ["Últimas noites", past.slice(0, 3) if compact else past.slice(0, 20)]]:
		if (blk[1] as Array).is_empty():
			continue
		c.add_child(UIKit.section_header(String(blk[0])))
		var rows: Array = []
		for ev: FightEvent in blk[1]:
			var eid := ev.id
			var sub := "%s · %s" % [GameWorld.fight_date_text(ev.week), ev.city]
			if Leagues.is_league_event(ev):
				var phase := Leagues.stage_of(ev)
				var kind := String(Leagues.STAGE_NAMES[phase]) if phase != "" else String(Promotions.rules_lines(Promotions.rules(w, ev))[0])
				sub += " · " + I18n.t(kind)
			var me := _main_line(w, ev)
			if me != "":
				sub = me + " · " + sub
			rows.append(UIKit.menu_row("clock", ev.name, sub, func(): UIManager.push("event", {"id": eid})))
		c.add_child(UIKit.menu_group(rows))


func _choose_tab(key: String) -> void:
	_tab = key
	scroll_to_top()
	refresh()


func _choose_div(key: String) -> void:
	_div = key
	_stage = ""
	refresh()


func _choose_stage(key: String) -> void:
	_stage = key
	refresh()


func _league_home(w: GameWorld, c: VBoxContainer, lk: Dictionary, spec: Dictionary, org: String, mark: String, events: Array, lead: FightEvent) -> void:
	var tournament := org == "vfl"
	var tabs := [["home", "Torneio" if tournament else "Títulos"], ["agenda", "Agenda"], ["info", "Liga"]]
	if mark != "":
		tabs.append(["files", "Perfis reais"])
	var divisions: Array = spec.divs
	if _div not in divisions:
		_div = String(params.get("div", ""))
		if _div not in divisions:
			_div = divisions[0]
			if tournament and lead != null and not Leagues.stage_divs(lead, w).is_empty():
				_div = Leagues.stage_divs(lead, w)[0]
			elif not tournament and lead != null:
				for b: Bout in Card.bouts(w, lead):
					if b.lg == "zen:t" and b.division in divisions:
						_div = b.division
						break
	var holder := Leagues.champion(w, org, _div) if w.leagues.has(org) else null
	var season: Dictionary = w.leagues.get("vfl", {}).get("season", {})
	var year := int(season.get("y", w.year()))
	var head := LeagueBanner.new()
	head.look = lk
	head.playoffs = tournament
	head.mark = OrgLook.mark(lk, 200)
	head.clip_contents = true
	head.custom_minimum_size.y = 164 if tournament else 232
	if tournament:
		head.line = "World Tournament" if Leagues.world_tournament(w) else I18n.t("Temporada")
		head.title = Fmt.money(Leagues.prize(w))
		head.detail = "%d  /  %s" % [year, I18n.t("Prêmio pelo título")]
	else:
		head.line = Matchmaker.division_title(_div)
		head.title = I18n.t("Cinturão vago" if w.leagues.has(org) else "Elenco em formação")
		if holder != null:
			head.title = holder.display_name()
			head.detail = "%s   /   %s" % [I18n.t("Campeã" if holder.is_female() else "Campeão"), holder.record_text()]
			var face := FightKit.cutout(w, holder, 216, true)
			face.belt = false
			head.add_child(face)
			face.size = face.custom_minimum_size
			face.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			face.position = Vector2(head.size.x - 224, 8)
		var belt := BeltArt.make(lk, 196, holder == null)
		head.add_child(belt)
		belt.size = belt.custom_minimum_size
		belt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		belt.position = Vector2(head.size.x - 214, head.size.y - 77)
	if not tournament and holder != null:
		c.add_child(_tap(head, UIManager.push.bind("fighter", {"id":holder.id}), Color.TRANSPARENT))
	else:
		c.add_child(head)
	var switches := UIKit.tabs(tabs, _tab, func(k: String):
		if k == "files":
			UIManager.push("perfis_mma", {"league": mark.to_upper()})
		else:
			_choose_tab(k))
	if mark != "":
		var files := switches.get_child(tabs.size() - 1) as Button
		files.button_group = null
		files.toggle_mode = false
	c.add_child(switches)
	if _tab != "home":
		return
	var options := []
	for div: String in divisions:
		options.append([div, Matchmaker.division_short(div)])
	c.add_child(UIKit.scroll_tabs(options, _div, _choose_div))
	if tournament:
		_playoffs(w, c, events, season.get("b", {}).get(_div, {}), year, holder, lk)
	else:
		_challengers(w, c, lead, holder, lk)


func _tap(inner: Control, cb: Callable, color: Color) -> PanelContainer:
	var p := UIKit.tap_row(inner, cb)
	var style := StyleBoxFlat.new()
	style.bg_color = color
	p.add_theme_stylebox_override(&"panel", style)
	return p


func _line(value: String, color: Color, px: int, weight := 750) -> Label:
	var label := UIKit.colored(value, color)
	label.add_theme_font_override(&"font", BrandLogo.font(weight, 80))
	label.add_theme_font_size_override(&"font_size", px)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return UIKit.fit_font(label, 17)


func _next_event(w: GameWorld, c: VBoxContainer, ev: FightEvent, lk: Dictionary) -> void:
	var row := UIKit.hbox(14)
	row.add_child(UIKit.flag(ev.nation, 44))
	var copy := UIKit.vbox(2)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(_line("%s   /   %s" % [ev.name, ev.city.to_upper()], Color.WHITE, 27))
	var label := I18n.t(String(Promotions.rules_lines(Promotions.rules(w, ev))[0]))
	copy.add_child(_line("%s   ·   %s" % [GameWorld.fight_date_text(ev.week, false), label], lk.accent, 21, 610))
	# A luta principal de outra divisão não pertence à chave selecionada.
	var matchup := "" if ev.kind == "vfl" else _main_line(w, ev)
	if matchup != "":
		copy.add_child(_line(matchup, Color("#E5E6EA"), 22))
	row.add_child(copy)
	row.add_child(UIKit.icon_rect("forward", 26, Color.WHITE))
	var next := _tap(UIKit.margin(row, 18, 14, 16, 14), UIManager.push.bind("event", {"id":ev.id}), lk.panel)
	var style := next.get_theme_stylebox(&"panel") as StyleBoxFlat
	style.border_width_left = 5
	style.border_color = lk.stripe
	c.add_child(next)


func _challengers(w: GameWorld, c: VBoxContainer, lead: FightEvent, holder: Fighter, lk: Dictionary) -> void:
	if lead != null:
		_next_event(w, c, lead, lk)
	var queue := Leagues.zen_order(w, _div)
	queue.erase(holder)
	if queue.is_empty():
		c.add_child(UIKit.state_block("empty", "Sem desafiante definido"))
		return
	c.add_child(UIKit.section_header("Fila do título"))
	var list := UIKit.vbox(2)
	var pos := 0
	for f: Fighter in queue:
		pos += 1
		var bout := w.bout(f.bout_id)
		var title := bout != null and bout.lg == "zen:t" and bout.status == "marcada"
		var link := UIManager.push.bind("fighter", {"id":f.id})
		var info := String(Leagues.zen_form(w, f).form)
		if info.is_empty():
			info = f.style_label()
		if title:
			info = I18n.t("Disputa de cinturão")
		var row := UIKit.hbox(12)
		row.add_child(UIKit.colored("%02d" % pos, GOLD if title else Color("#B3A99C"), "H2"))
		row.add_child(FightKit.cutout(w, f, 85))
		var details := UIKit.vbox(1)
		details.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		details.add_child(_line(f.display_name(), Color.WHITE, 26))
		details.add_child(_line("%s  ·  %s" % [f.record_text(), info], Color("#D7D0C8"), 20, 550))
		row.add_child(details)
		row.add_child(UIKit.icon_rect("forward", 24, GOLD))
		list.add_child(_tap(UIKit.margin(row, 16, 0, 16, 0), link, Color("#231D16") if title else Color("#181818")))
		if title and w.event(bout.event_id) != null and w.event(bout.event_id) != lead:
			var clash := w.event(bout.event_id)
			list.add_child(UIKit.menu_row("belt", clash.name, GameWorld.fight_date_text(clash.week), UIManager.push.bind("event", {"id":clash.id})))
	c.add_child(list)


func _playoffs(w: GameWorld, c: VBoxContainer, events: Array, bracket: Dictionary, year: int, holder: Fighter, lk: Dictionary) -> void:
	var matches: Array = bracket.get("qf", [])
	if matches.is_empty():
		matches = Leagues._pairs(bracket.get("q", []))
	if _stage not in STAGES:
		_stage = "qf"
		for step: String in ["sf","f"]:
			if not bracket.get(step, []).is_empty() or (not matches.is_empty() and Leagues._winners(matches).size() == matches.size()):
				_stage = step
				matches = bracket.get(step, [])
	# Antes da abertura, exibe os inscritos elegíveis, sem consumir o sorteio da carreira.
	if bracket.is_empty():
		c.add_child(UIKit.section_header("Candidatos à temporada"))
		var candidates := Leagues.roster(w, "vfl", _div).filter(func(f: Fighter) -> bool: return w.age_of(f) <= 38)
		if candidates.is_empty():
			c.add_child(UIKit.state_block("empty", "Elenco em formação"))
		for f: Fighter in candidates:
			c.add_child(FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id":f.id}), f.record_text()))
		return
	c.add_child(UIKit.segment([["qf", "Quartas de final"], ["sf", "Semifinal"], ["f", "Final"]], _stage, _choose_stage))
	var night: FightEvent
	for ev: FightEvent in events:
		if Leagues.stage_of(ev) == _stage and int(GameWorld.date_of(ev.week).year) == year and _div in Leagues.stage_divs(ev, w):
			night = ev
			break
	if night != null:
		_next_event(w, c, night, lk)
	else:
		var day := Circuit.stage_date(w, year, _div, _stage)
		if day != "":
			c.add_child(UIKit.kv(Matchmaker.division_title(_div), day))
	matches = bracket.get(_stage, [])
	if _stage == "qf" and matches.is_empty():
		matches = Leagues._pairs(bracket.get("q", []))
	if matches.is_empty():
		var prev := "qf" if _stage == "sf" else "sf"
		var won := Leagues._winners(bracket.get(prev, []))
		c.add_child(UIKit.state_block("empty", "Aguardando confirmação", "", Leagues.STAGE_NAMES[prev], _choose_stage.bind(prev)))
		for id in won:
			var f := w.fighter(int(id))
			if f != null:
				c.add_child(FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id":f.id}), f.record_text()))
	else:
		for start in range(0, matches.size(), 2):
			var block := UIKit.vbox(10)
			for pair: Dictionary in matches.slice(start, start + 2):
				block.add_child(_pair(w, pair, bracket.get("q", [])))
			if block.get_child_count() == 2:
				var group := UIKit.hbox(0)
				block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				group.add_child(block)
				var wire := Control.new()
				wire.custom_minimum_size.x = 32
				wire.draw.connect(func():
					var h := wire.size.y
					wire.draw_polyline(PackedVector2Array([Vector2(0,h * 0.24),Vector2(18,h * 0.24),Vector2(18,h * 0.76),Vector2(0,h * 0.76)]),BLUE,2)
					wire.draw_line(Vector2(18,h * 0.5),Vector2(32,h * 0.5),BLUE,2))
				group.add_child(wire)
				c.add_child(group)
			else:
				c.add_child(block)
	var winner := w.fighter(int(bracket.get("ch", -1)))
	if winner != null:
		holder = winner
	if holder != null:
		c.add_child(FightKit.fighter_row(w, holder, UIManager.push.bind("fighter", {"id":holder.id}), holder.record_text(), Color.TRANSPARENT, "Título" if winner != null else "Atual"))


func _pair(w: GameWorld, pair: Dictionary, seeds: Array) -> HBoxContainer:
	var row := UIKit.hbox(0)
	for side: String in ["a","b"]:
		var fid := int(pair[side])
		var f := w.fighter(fid)
		var won := fid >= 0 and fid == int(pair.w)
		var box := UIKit.hbox(8)
		var place := "—"
		for i in seeds.size():
			if int(seeds[i]) == fid:
				place = str(i + 1)
		var copy := UIKit.vbox(0)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tag := _line(f.short_name() if f != null else I18n.t("Vaga"), GOLD if won else Color.WHITE, 23)
		var info := _line(f.record_text() if f != null else "—", Color("#BDD0EB"), 18, 580)
		var seed_label := UIKit.colored("✓" if won else place, GOLD if won else BLUE, "Small")
		seed_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		copy.add_child(tag)
		copy.add_child(info)
		if side == "a":
			box.add_child(seed_label)
		else:
			row.add_child(UIKit.colored("×", UIColors.MUTED, "H3"))
			tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			box.add_child(copy)
		if f != null:
			box.add_child(FightKit.cutout(w, f, 78, side == "b"))
		if side == "a":
			box.add_child(copy)
		else:
			box.add_child(seed_label)
		var pad := UIKit.margin(box, 10, 4, 10, 4)
		var side_panel: Control = pad
		if f != null:
			side_panel = _tap(pad, UIManager.push.bind("fighter", {"id":fid}), Color("#302714") if won else Color("#0F213F"))
		side_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(side_panel)
	return row


class LeagueBanner:
	extends Control
	var look: Dictionary
	var playoffs := false
	var mark: Texture2D
	var line: String
	var title: String
	var detail := ""

	func _type(value: String, pos: Vector2, width: float, px: int, ink: Color, heavy := false) -> void:
		var font := BrandLogo.font(850 if heavy else 650, 76 if heavy else 85)
		while px > 16 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
			px -= 1
		draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, width, px, ink)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var accent := Color("#93CEFF") if playoffs else Color("#FFE59D")
		var base := Color("#06112B") if playoffs else Color("#180F08")
		draw_rect(Rect2(Vector2.ZERO, size), base)
		if playoffs:
			OrgLook.draw_pattern(self, Rect2(Vector2.ZERO, size), "grade", Color(0.3,0.55,1,0.09), 0.75)
			for i in 7:
				var x := w * 0.35 + float(i) * 14
				draw_colored_polygon(PackedVector2Array([Vector2(x,0), Vector2(x+9,0),Vector2(x-h*0.48+9,h),Vector2(x-h*0.48,h)]), Color(0.17,0.42,0.99,0.16-i*0.018))
			draw_rect(Rect2(0, h-5,w,5), Color("#1762D9"))
			draw_rect(Rect2(0, h-5, w * 0.28,5), look.stripe)
			OrgMarks.draw_centered(self, mark, Vector2(w*0.19,h*0.5), minf(110, w*0.31/OrgMarks.aspect(mark)))
			var tx := w*0.405
			_type(line.to_upper(), Vector2(tx,48),w-tx-15,30,Color.WHITE,true)
			_type(title, Vector2(tx,103),w-tx-15,51,Color.WHITE,true)
			_type(detail.to_upper(), Vector2(tx,134),w-tx-15,19,accent)
		else:
			var center := Vector2(w-116, h*0.49)
			for i in range(52,0,-1):
				draw_circle(center, 6.0*i, Color(1.0,0.62,0.14,0.002 + 0.04 * (1.0 - i / 52.0)))
			for radius in [125,132,148,180]:
				draw_arc(center, radius, 0, TAU, 100, Color(1,0.76,0.35,0.34 if radius == 132 else 0.13), 1.4, true)
			for i in 70:
				var ray := Vector2.from_angle(TAU*i/70.0)
				draw_line(center+ray*135, center+ray*143, Color(1,0.75,0.34,0.31), 1.5)
			draw_rect(Rect2(0,h-3,w,3), look.stripe)
			OrgMarks.draw_centered(self, mark, Vector2(99,56), minf(80,154/OrgMarks.aspect(mark)))
			var room := w-258.0
			_type(line.to_upper(), Vector2(24,126),room,21,accent)
			_type(title.to_upper(), Vector2(24,172),room,42,Color.WHITE,true)
			_type(detail.to_upper(), Vector2(24,205),room,22,accent)


## "Silva × Petrov" (ou "Silva venceu Petrov") da luta principal.
func _main_line(w: GameWorld, ev: FightEvent) -> String:
	for b: Bout in Card.bouts(w, ev):
		if not b.main_event:
			continue
		var fa := w.fighter(b.a)
		var fb := w.fighter(b.b)
		if fa == null or fb == null:
			return ""
		var wid := int(b.result.get("winner_id", -1))
		if b.status == "feita" or not b.result.is_empty():
			if wid == fa.id:
				return I18n.t("%s venceu %s") % [fa.short_name(), fb.short_name()]
			if wid == fb.id:
				return I18n.t("%s venceu %s") % [fb.short_name(), fa.short_name()]
		return "%s × %s" % [fa.short_name(), fb.short_name()]
	return ""


## Faixa de abertura da página: a textura e as cores da casa, a marca grande, o nome na letra da
## casa, o lema e "desde · sede".
class OrgHero:
	extends Control
	var look: Dictionary
	var prof: Dictionary
	var _tex: Texture2D

	static func make(lk: Dictionary, p: Dictionary) -> OrgHero:
		var h := OrgHero.new()
		h.look = lk
		h.prof = p
		h.custom_minimum_size = Vector2(0, 170)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h._tex = OrgLook.mark(lk, 256)
		return h

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c1: Color = look.get("c1", Color.RED)
		var panel: Color = look.get("panel", Color(0.05, 0.05, 0.06))
		var acc: Color = look.get("accent", UIColors.GOLD)
		draw_colored_polygon(OrgLook.plate_points(Rect2(0, 0, w, h), String(look.get("cut", "reta")), false, 28.0), panel)
		OrgLook.draw_pattern(self, Rect2(16, 0, w - 32, h), String(look.get("pattern", "riscos")), Color(1, 1, 1, 0.05), 1.3)
		# A cor da casa subindo de baixo.
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]),
			PackedVector2Array([Vector2(0, h * 0.4), Vector2(w, h * 0.4), Vector2(w, h), Vector2(0, h)]),
			PackedColorArray([Color(c1, 0.0), Color(c1, 0.0), Color(c1.darkened(0.25), 0.5), Color(c1.darkened(0.25), 0.5)]))
		draw_rect(Rect2(0, 0, w, 3), look.get("stripe", c1))
		var x := 18.0
		if _tex != null:
			var mh := h * 0.62
			var mw := minf(mh * OrgMarks.aspect(_tex), w * 0.4)
			mh = mw / OrgMarks.aspect(_tex)
			draw_texture_rect(_tex, Rect2(Vector2(x, (h - mh) * 0.5), Vector2(mw, mh)), false)
			x += mw + 16.0
		var font := OrgLook.title_font(look)
		var nm := String(look.get("name", "")).to_upper()
		var maxw := w - x - 14.0
		var fs := 30
		while fs > 12 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > maxw:
			fs -= 1
		draw_string(font, Vector2(x, h * 0.42), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
		var small := BrandLogo.font(640.0, 94.0)
		var motto := String(prof.get("lema", ""))
		if motto == "":
			motto = String(look.get("motto", ""))
		if motto != "":
			draw_string(small, Vector2(x, h * 0.42 + 24), I18n.t(motto), HORIZONTAL_ALIGNMENT_LEFT, maxw, 14, acc)
		if not prof.is_empty():
			var l := I18n.t("Desde %d · %s") % [int(prof.get("desde", 1993)), String(prof.get("sede", ""))]
			draw_string(small, Vector2(x, h * 0.42 + 46), l, HORIZONTAL_ALIGNMENT_LEFT, maxw, 13, Color(1, 1, 1, 0.75))
