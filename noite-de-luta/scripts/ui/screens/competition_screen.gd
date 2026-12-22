extends BaseScreen
## Página de uma competição (1.62.0): a vitrine que as ligas têm no site delas. Sem parâmetro, é o
## diretório "Organizações do mundo" (o topo, o Contender, os circuitos continentais e as
## promoções de cada país, cada um com a marca). Com `series` (o nome sem número, ex.:
## "Amazônia Fight", "Imperium FC", "UFC"), mostra a faixa da casa com a marca e a textura, a ficha
## (desde, sede, lema, regras, pesagem, canal), o cinturão desenhado e quem o tem, quem manda na
## casa, quem saiu dali para a organização de topo, as próximas noites e as últimas.


var Studio: GDScript
const STUDIO_PATH := "res://scripts/ui/studio/studio_ui.gd"
var _catalog: Array[String] = []
var _saved_views := {}
var _switch_generation := 0

const Circuit := preload("res://scripts/systems/circuit.gd")
const Tournament := preload("res://scripts/systems/tournament_path.gd")
const STAGES := ["qf", "sf", "f"]
const BLUE := Color("#80C5FF")
const GOLD := Color("#F8D18A")
const Book := preload("res://scripts/ui/components/house_book.gd")
const ScaleKit = preload("res://scripts/ui/scale_kit.gd")

var _tab := "home"
var _div := ""
var _stage := ""


func setup(p: Dictionary) -> void:
	super.setup(p)
	Studio = load(STUDIO_PATH) as GDScript
	screen_title = "Organizações"
	_stage = String(p.get("stage",""))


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
	_site_mode(false)
	screen_title = "Organizações do mundo"
	screen_subtitle = "Da liga de bairro ao topo"
	UIManager.refresh_chrome()
	var c := reset()
	var directory_scope: Dictionary = Studio.scope()
	Studio.header(c,directory_scope,I18n.t("Circuito"),I18n.t("Organizações do mundo"))
	var pick: Button = Studio.button(c,directory_scope,I18n.t("Buscar organização"),_picker.bind("",{}),"secondary")
	pick.name = "DirectoryPicker"
	pick.custom_minimum_size.y = 84
	var tops: Array = [Promotions.top_short(), I18n.in_world("Contender Series")]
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
		# 3.35: as promoções nacionais seguem a mesma lista das ligas de cima (escudo, sede e ano),
		# em vez de uma pilha de botões largos sem identidade.
		var rows_n: Array = []
		for it: Array in by_conf[confed]:
			var series := String(it[0])
			rows_n.append(_org_row(w, series, Promotions.ident_of_name(w, series + " 1"), DataDB.nation_name(String(it[1]))))
		c.add_child(UIKit.menu_group(rows_n))
	# Mundo real: as promoções que pararam ficam como história, sem noite nova.
	var past := RealWorld.historic_promos()
	if not past.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Promoções históricas")))
		var rows_h: Array = []
		for nat: String in past:
			for nm: Variant in (past[nat] as Array):
				var series := String(nm)
				rows_h.append(_org_row(w, series, Promotions.ident_of_name(w, series + " 1"), DataDB.nation_name(nat) + " · " + I18n.t("Parada")))
		c.add_child(UIKit.menu_group(rows_h))


## Identificadores de rota, não o letreiro traduzido. A ordem acompanha o diretório.
func _other_series(w: GameWorld) -> Array[String]:
	if not _catalog.is_empty():
		return _catalog
	_catalog.append(Promotions.top_short())
	_catalog.append(I18n.in_world("Contender Series"))
	for kind: String in Leagues.KINDS:
		_catalog.append(Leagues.short_of(kind))
	var data := DataDB.mma()
	var continents: Dictionary = data.get("continental", {})
	for confed: String in continents:
		_catalog.append(String(continents[confed]))
	var national: Dictionary = data.get("national_promos", {})
	for confed: String in continents:
		for nat: String in national:
			if nat.begins_with("_") or Promotions.circuit_of_nation(nat) != confed:
				continue
			for promotion: Array in national[nat]:
				var route := String(promotion[0])
				if not _catalog.has(route):
					_catalog.append(route)
	var past := RealWorld.historic_promos()
	for nat: String in past:
		for nm: Variant in (past[nat] as Array):
			if not _catalog.has(String(nm)):
				_catalog.append(String(nm))
	return _catalog


func _switch_series(wanted: String) -> void:
	var old := String(params.get("series",""))
	if wanted.is_empty() or old == wanted or not _other_series(world()).has(wanted):
		return
	var prior := get_viewport().gui_get_focus_owner()
	var nav_focus := String(prior.name) if is_instance_valid(prior) and is_ancestor_of(prior) and String(prior.name) in ["OrgPrev","OrgNext","OrgPicker"] else ""
	var sc := scroll()
	_saved_views[old] = {"params":params.duplicate(), "tab":_tab, "rtab":_rtab,
		"div":_div, "stage":_stage, "y":sc.scroll_vertical if sc != null else 0}
	var cache: Dictionary = _saved_views.get(wanted, {})
	params = (cache.get("params", {"series":wanted}) as Dictionary).duplicate()
	_tab = String(cache.get("tab","home"))
	_rtab = String(cache.get("rtab",""))
	_roster_div = ""
	_div = String(cache.get("div",""))
	_stage = String(cache.get("stage",""))
	_switch_generation += 1
	var generation := _switch_generation
	set_meta(&"scroll_y",int(cache.get("y",0)))
	# Não iniciar um tween da tela antiga: ele atropelaria a rolagem restituída.
	if sc != null: sc.scroll_vertical = 0
	refresh()
	if is_inside_tree():
		get_tree().process_frame.connect(_restore_switch.bind(generation,nav_focus,int(cache.get("y",0))),CONNECT_ONE_SHOT)


func _restore_switch(generation:int, nav_focus:String, y:int) -> void:
	if not is_inside_tree() or generation != _switch_generation: return
	if not nav_focus.is_empty():
		var candidate := find_child(nav_focus,true,false) as Button
		if candidate == null or candidate.disabled:
			candidate = find_child("OrgPicker",true,false) as Button
		if candidate != null and candidate.is_visible_in_tree():
			candidate.grab_focus()
	if y > 0 and is_instance_valid(scroll()):
		scroll().scroll_vertical = y


func _picker(series: String, ident: Dictionary) -> void:
	var choices := _other_series(world())
	var box := UIKit.vbox(UITokens.S1)
	var scope_: Dictionary = Studio.scope(ident)
	Studio.header(box,scope_,I18n.t("Circuito"),I18n.t("Trocar organização"))
	var search := LineEdit.new()
	search.placeholder_text = I18n.t("Buscar organização")
	search.accessibility_name = search.placeholder_text
	search.clear_button_enabled = true
	box.add_child(search)
	var list := ScrollContainer.new()
	list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list.custom_minimum_size.y = minf(480.0,get_viewport_rect().size.y * 0.38)
	box.add_child(list)
	var rows := UIKit.vbox(0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_child(rows)
	var items: Array[Dictionary] = []
	for choice: String in choices:
		var target := choice
		var tag := String(Promotions.ident_of_name(world(),choice+" 1").get("name",choice))
		var b: Button = Studio.button(rows,scope_,tag,func():
			UIManager.close_modal()
			if series.is_empty():
				UIManager.push("competicao",{"series":target})
			else:
				_switch_series(target), "secondary")
		b.custom_minimum_size.y = 84
		b.disabled = choice == series
		b.accessibility_name = tag + (" · "+I18n.t("Atual") if b.disabled else "")
		if b.disabled: b.text += " · " + I18n.t("Atual")
		items.append({"node":b,"key":tag.to_lower()+" "+choice.to_lower()})
	var no_match: VBoxContainer = Studio.state(rows,scope_,"empty",I18n.t("Nenhuma organização encontrada"))
	no_match.hide()
	search.text_changed.connect(func(value:String):
		var term := value.strip_edges().to_lower()
		var count := 0
		for it: Dictionary in items:
			var match_: bool = String(it.key).contains(term)
			(it.node as Button).visible = match_
			if match_: count += 1
		no_match.visible = count == 0
		list.scroll_vertical = 0)
	Studio.button(box,scope_,I18n.t("Fechar"),UIManager.close_modal,"secondary")
	UIManager.show_modal(box,true)


func _switch_bar(c:VBoxContainer,w:GameWorld,series:String,ident:Dictionary) -> void:
	var choices := _other_series(w)
	var idx := choices.find(series)
	var scope_: Dictionary = Studio.scope(ident)
	var bar := UIKit.hbox(UITokens.S1)
	c.add_child(bar)
	var prior := String(choices[idx-1]) if idx > 0 else ""
	var next := String(choices[idx+1]) if idx >= 0 and idx < choices.size()-1 else ""
	for spec: Array in [[prior,"OrgPrev","Anterior"],["*","OrgPicker","Organizações"],[next,"OrgNext","Próxima"]]:
		var route := String(spec[0])
		var cb := _picker.bind(series,ident) if route == "*" else _switch_series.bind(route)
		var b: Button = Studio.button(bar,scope_,I18n.t(String(spec[2])),cb,"secondary")
		b.name = String(spec[1])
		b.custom_minimum_size.y = 84
		b.disabled = route == ""
		b.accessibility_name = I18n.t("Trocar organização") if route == "*" else I18n.t(String(spec[2])) + " · " + route
		b.tooltip_text = b.accessibility_name

func _org_row(w: GameWorld, series: String, ident: Dictionary, sub: String = "") -> Control:
	var p := Promotions.profile_of(w, ident)
	var line := sub
	if not p.is_empty():
		var sede := String(p.get("sede", ""))
		line = ("%s · " % sub if sub != "" else "") + (I18n.t("Desde %d · %s") % [int(p.get("desde", 1993)), sede] if sede != "" else I18n.t("Desde %d") % int(p.get("desde", 1993)))
	var badge := OrgBadge.make(ident, 30.0)
	return UIKit.menu_row("", String(ident.get("name", series)), line, UIManager.push.bind("competicao", {"series":series}), badge)


# --- Página da competição ---------------------------------------------------------------------

func _page(w: GameWorld, series: String) -> void:
	var ident := Promotions.ident_of_name(w, series + " 1")
	if ident.is_empty():
		_site_mode(false)
		reset().add_child(UIKit.state_block("empty", "Organização não encontrada"))
		return
	# Mundo real: a página copia o site da casa (3.13.0).
	var real := RealOrgs.of(ident)
	if not real.is_empty():
		_real_page(w, series, ident, real)
		return
	_site_mode(false)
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
	_switch_bar(c,w,series,ident)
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
		_league_home(w, c, lk, p, org, league, lead)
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
			var faces: Control = null
			var pair := _main_pair(w, ev)
			if pair[0] != null and pair[1] != null:
				faces = UIKit.hbox(4)
				faces.add_child(FightKit.portrait(w, pair[0], 48))
				faces.add_child(FightKit.portrait(w, pair[1], 48))
			rows.append(UIKit.agenda_row(ev.week, RealOrgs.title_of(w, ev), sub, func(): UIManager.push("event", {"id": eid}), faces))
		c.add_child(UIKit.menu_group(rows))


func _choose_tab(key: String) -> void:
	_tab = key
	scroll_to_top()
	refresh()


func _choose_div(key: String) -> void:
	_div = key
	_stage = ""
	_all_reigns = false
	params.erase("edition")
	refresh()


func _choose_stage(key: String) -> void:
	_stage = key
	refresh()


func _league_home(w: GameWorld, c: VBoxContainer, lk: Dictionary, spec: Dictionary, org: String, mark: String, lead: FightEvent, own_tabs := true) -> void:
	var tournament := org == "vfl"
	var tabs := [["home", "Torneio" if tournament else "Títulos"], ["agenda", "Agenda"], ["info", "Liga"]]
	if mark != "" and not MirrorWorld.is_mirror(w):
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
	if own_tabs:
		var switches := UIKit.tabs(tabs, _tab, func(k: String):
			if k == "files":
				UIManager.push("perfis_mma", {"league": mark.to_upper()})
			else:
				_choose_tab(k))
		if mark != "" and not MirrorWorld.is_mirror(w):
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
		_playoffs(w, c, season.get("b", {}).get(_div, {}), year, holder)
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
	copy.add_child(_line("%s   /   %s" % [RealOrgs.title_of(w, ev, false), ev.city.to_upper()], Color.WHITE, 27))
	var label := I18n.t(String(Promotions.rules_lines(Promotions.rules(w, ev))[0]))
	copy.add_child(_line("%s   ·   %s" % [GameWorld.fight_date_text(ev.week, false), label], lk.accent, 21, 610))
	# A luta principal de outra divisão não pertence à chave selecionada.
	var matchup := "" if Leagues.stage_of(ev) != "" else _main_line(w, ev)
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
	if Houses.active(w) and not Houses.lineage(w, "one", _div).is_empty():
		c.add_child(UIKit.section_header("Linhagem"))
		var past := PanelContainer.new()
		var back := StyleBoxFlat.new()
		back.bg_color = Color("#181818")
		past.add_theme_stylebox_override(&"panel", back)
		past.add_child(UIKit.margin(Book.lineage(w, "one", _div, Color.WHITE, GOLD, _all_reigns, func():
			_all_reigns = true
			refresh()), 16, 4, 16, 8))
		c.add_child(past)


func _playoffs(w: GameWorld, c: VBoxContainer, bracket: Dictionary, year: int, holder: Fighter) -> void:
	var requested := int(params.get("edition",year))
	if requested != year:
		c.add_child(UIKit.state_block("empty", "Temporada anterior", "%d · %s" % [requested, Matchmaker.division_title(_div)],
			"Ver temporada atual", func():
				params.erase("edition")
				_stage = ""
				refresh()))
		return
	var winner := w.fighter(int(bracket.get("ch", -1)))
	if winner != null:
		holder = winner
	if holder != null:
		var title := "Campeã" if holder.is_female() else "Campeão"
		c.add_child(FightKit.fighter_row(w, holder, UIManager.push.bind("fighter", {"id":holder.id}), holder.record_text(), Color.TRANSPARENT, title))
	elif w.leagues.has("vfl"):
		c.add_child(UIKit.label("Cinturão vago", "H3"))
	c.add_child(UIKit.label("Resultados simulados nesta carreira.", "Small", true))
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
	matches = bracket.get(_stage, [])
	if _stage == "qf" and matches.is_empty():
		matches = Leagues._pairs(bracket.get("q", []))
	if not matches.any(func(pair: Dictionary) -> bool:
		var b := w.bout(int(pair.get("bt",-1)))
		return b != null and b.status != "cancelada" and w.event(b.event_id) != null):
		var day := Circuit.stage_date(w, year, _div, _stage)
		if day != "":
			c.add_child(UIKit.kv(Matchmaker.division_title(_div), I18n.t("Previsão: %s") % day))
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
				var tile := UIKit.vbox(4)
				tile.add_child(_pair(w, pair, bracket.get("q", [])))
				var bout := w.bout(int(pair.get("bt",-1)))
				var card := w.event(bout.event_id) if bout != null and bout.status != "cancelada" else null
				if card != null:
					tile.add_child(UIKit.menu_row("clock",RealOrgs.title_of(w, card, false),GameWorld.fight_date_text(card.week),
						UIManager.push.bind("event", Tournament.card_route(card,bout))))
				block.add_child(tile)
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
			row.add_child(UIKit.colored("VS", UIColors.MUTED, "H3"))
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
			OrgMarks.draw_centered(self, mark, Vector2(99,56), minf(80,154/OrgMarks.aspect(mark)))
			var room := w-258.0
			_type(line.to_upper(), Vector2(24,126),room,21,accent)
			_type(title.to_upper(), Vector2(24,172),room,42,Color.WHITE,true)
			_type(detail.to_upper(), Vector2(24,205),room,22,accent)


## "Silva × Petrov" (ou "Silva venceu Petrov") da luta principal.
func _main_pair(w: GameWorld, ev: FightEvent) -> Array:
	for b: Bout in Card.bouts(w, ev):
		if not b.main_event:
			continue
		return [w.fighter(b.a), w.fighter(b.b)]
	return [null, null]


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
		return "%s vs %s" % [fa.short_name(), fb.short_name()]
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


# --- Página no estilo do site (Mundo real, 3.13.0) ---------------------------------------------
# A casa real ganha a página que ela tem na internet: o cabeçalho com o logo, o menu com as abas
# na ordem do site, a capa do tipo que o site usa (cartaz de encarada, cartão do próximo evento ou
# faixa com o nome da noite) e as cores, a letra e o fundo da casa. As abas mostram o que o jogo
# tem de verdade: noites, campeões, atletas, regulamento e a estrutura da organização.

var _rtab := ""
var _roster_div := ""
## Categoria aberta na aba de campeões ("" mostra todas) e a linhagem inteira aberta.
var _belt_div := ""
var _all_reigns := false
const RosterPage := preload("res://scripts/ui/components/progressive_roster.gd")
var _site_bg: ColorRect = null


func _site_mode(on: bool, real: Dictionary = {}) -> void:
	if on and _site_bg == null:
		_site_bg = ColorRect.new()
		_site_bg.name = "SiteBg"
		_site_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_site_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(_site_bg)
		move_child(_site_bg, 0)
	if _site_bg != null:
		_site_bg.visible = on
		if on:
			_site_bg.color = RealOrgs.color(real, "fundo", Color("#111111"))
	_margin_node.add_theme_constant_override(&"margin_left", 0 if on else UITokens.GUTTER)
	_margin_node.add_theme_constant_override(&"margin_right", 0 if on else UITokens.GUTTER)
	_margin_node.add_theme_constant_override(&"margin_top", 0 if on else UITokens.S3)


## As noites da casa (pelo nome da identidade de cada uma): todas, as próximas, as últimas e a
## primeira da fila.
func _events_of(w: GameWorld, ident: Dictionary, org: String) -> Dictionary:
	var mine: Array = []
	var names := {}
	for ev: FightEvent in w.events.values():
		if org != "" and ev.kind != org:
			continue
		var idn := Promotions.identity(w, ev)
		if String(idn.get("name", "")) == String(ident.get("name", "")) and String(idn.get("key", "")) == String(ident.get("key", "")):
			mine.append(ev)
			names[ev.name.rstrip("0123456789 ").strip_edges()] = true
	var next := mine.filter(func(e: FightEvent) -> bool: return not e.done and e.week >= w.week)
	next.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week < y.week)
	var past := mine.filter(func(e: FightEvent) -> bool: return e.done)
	past.sort_custom(func(x: FightEvent, y: FightEvent) -> bool: return x.week > y.week)
	return {"mine": mine, "names": names, "next": next, "past": past, "lead": next.front() if not next.is_empty() else null}


## As abas do site que o jogo sabe mostrar, sempre com Regras e Sobre no fim quando o menu do
## site não tem.
func _site_tabs(real: Dictionary) -> Array:
	var out: Array = []
	var seen := {}
	for it: Array in real.get("menu", []):
		var kind := String(it[1])
		if kind in RealOrgs.TABS and not seen.has(kind):
			var label := "Chave do torneio" if kind == "campeoes" and real.get("id","") == "pfl" else String(it[0])
			out.append([kind, label])
			seen[kind] = true
	if not seen.has("eventos"):
		out.push_front(["eventos", "Eventos"])
	if not seen.has("campeoes") and not real.get("historica", false) and real.get("id") not in ["ufc", "one", "pfl"]:
		out.insert(1, ["campeoes", "Campeões"])
	if not seen.has("atletas") and not real.get("historica", false):
		out.insert(1, ["atletas", "Atletas"])
	if not seen.has("regras") and not (real.get("regras", {}) as Dictionary).is_empty():
		out.append(["regras", "Regras"])
	if not seen.has("sobre"):
		out.append(["sobre", "Sobre"])
	return out


func _choose_rtab(kind: String) -> void:
	_rtab = kind
	scroll_to_top()
	refresh()


func _real_page(w: GameWorld, series: String, ident: Dictionary, real: Dictionary) -> void:
	var lk := OrgLook.of(ident)
	var org := String(ident.get("league", ""))
	var evs := _events_of(w, ident, org)
	screen_title = String(ident.get("name", series))
	screen_subtitle = String(real.get("site", real.get("sede", "")))
	UIManager.refresh_chrome()
	_site_mode(true, real)
	var c := reset()
	c.add_theme_constant_override(&"separation", 0)
	var tabs := _site_tabs(real)
	var kinds := tabs.map(func(t: Array) -> String: return String(t[0]))
	if _rtab not in kinds:
		_rtab = String(params.get("tab", kinds[0]))
		if _rtab not in kinds:
			_rtab = kinds[0]
	c.add_child(SiteBar.make(real, lk))
	_switch_bar(c,w,series,ident)
	c.add_child(_site_nav(real, tabs))
	var dark := RealOrgs.color(real, "fundo").get_luminance() < 0.5
	var ink := RealOrgs.color(real, "tinta", Color.WHITE if dark else Color("#111111"))
	var body := UIKit.vbox(UITokens.S3)
	match _rtab:
		"eventos":
			c.add_child(SiteHero.make(w, real, lk, evs.lead, evs.past.front() if not (evs.past as Array).is_empty() else null))
			_site_events(w, body, real, ink, "Próximos eventos", (evs.next as Array).slice(0, 6))
			_site_events(w, body, real, ink, "Resultados", (evs.past as Array).slice(0, 8))
			if (evs.mine as Array).is_empty():
				# Sem noite no calendário: a página mostra o elenco da casa ou quem manda nela, como
				# o site faz entre um evento e outro.
				if not _site_roster(w, body, real, ink, 8):
					_site_champions(w, body, real, ink, ident, lk, evs)
		"campeoes":
			if org in Leagues.KINDS:
				_tab = "home"
				_league_home(w, body, lk, Leagues.spec(w, org), org, OrgMarks.league(ident), evs.lead, false)
			else:
				_site_champions(w, body, real, ink, ident, lk, evs)
		"atletas":
			_site_athletes(w, body, real, ink, ident, series, evs)
		"regras":
			_site_rules(w, body, real, ink, evs)
		"sobre":
			_site_about(w, body, real, ink, ident, evs)
	c.add_child(UIKit.margin(body, UITokens.GUTTER, UITokens.S4, UITokens.GUTTER, UITokens.S4))


## A família tipográfica da casa identifica as seções do site.
func _site_head(real: Dictionary, text: String, ink: Color) -> Control:
	var l := UIKit.colored(I18n.t(text).to_upper(), ink)
	var f := RealOrgs.font(real)
	if f != null:
		l.add_theme_font_override(&"font", f)
	l.add_theme_font_size_override(&"font_size", 31)
	return UIKit.fit_font(l, 20)


func _site_text(text: String, color: Color, px: int, weight := 560.0) -> Label:
	var l := UIKit.colored(I18n.t(text), color, "", true)
	l.add_theme_font_override(&"font", BrandLogo.font(weight, 96))
	l.add_theme_font_size_override(&"font_size", px)
	return l


## O menu do site: as abas na ordem da casa, na letra dela, com o destaque embaixo da aba aberta
## (ou a pílula, nos sites que usam botão redondo).
func _site_nav(real: Dictionary, tabs: Array) -> Control:
	var bar := RealOrgs.color(real, "barra", Color("#111111"))
	var ink := OrgLook.ink_on(bar)
	var accent := RealOrgs.color(real, "destaque", Color.RED)
	var pill := String(real.get("botao", "")) == "pilula"
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bar
	sb.border_width_bottom = 1
	sb.border_color = Color(ink, 0.14)
	panel.add_theme_stylebox_override(&"panel", sb)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = 66
	var row := UIKit.hbox(2)
	var font := RealOrgs.font(real)
	for t: Array in tabs:
		var kind := String(t[0])
		var on := kind == _rtab
		var b := Button.new()
		b.text = I18n.t(String(t[1])).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 50 if on and pill else 64)
		if font != null:
			b.add_theme_font_override(&"font", font)
		b.add_theme_font_size_override(&"font_size", 21)
		var st := StyleBoxFlat.new()
		st.bg_color = Color(0, 0, 0, 0)
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 10
		st.content_margin_bottom = 10
		var col := Color(ink, 0.7)
		if on and pill:
			st.bg_color = accent
			st.set_corner_radius_all(26)
			st.content_margin_top = 8
			st.content_margin_bottom = 8
			col = OrgLook.ink_on(accent)
		elif on:
			st.border_width_bottom = 4
			st.border_color = accent
			col = ink
		for sname: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
			b.add_theme_stylebox_override(sname, st)
		for cname: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(cname, col)
		b.pressed.connect(_choose_rtab.bind(kind))
		if on and pill:
			var holder := CenterContainer.new()
			holder.add_child(b)
			row.add_child(holder)
		else:
			row.add_child(b)
	sc.add_child(UIKit.margin(row, 8, 0, 8, 0))
	panel.add_child(sc)
	return panel


## Lista de noites como no site: a data em bloco na cor da casa, o nome como a casa escreve e a
## luta principal.
func _site_events(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, title: String, list: Array) -> void:
	if list.is_empty():
		return
	body.add_child(_site_head(real, title, ink))
	var accent := RealOrgs.color(real, "destaque", Color.RED)
	var date_ink := accent if absf(accent.get_luminance() - RealOrgs.color(real, "fundo").get_luminance()) > 0.25 else ink
	var font := RealOrgs.font(real)
	var rows := UIKit.vbox(0)
	for ev: FightEvent in list:
		var d := GameWorld.date_of(ev.week, 5)
		var row := UIKit.hbox(18)
		var day := UIKit.vbox(0)
		day.custom_minimum_size.x = 66
		var dn := UIKit.colored("%02d" % int(d["day"]), date_ink)
		dn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dn.add_theme_font_override(&"font", font if font != null else BrandLogo.font(860, 90))
		dn.add_theme_font_size_override(&"font_size", 38)
		day.add_child(dn)
		var mn := UIKit.colored(Fmt.month(int(d["month"])).to_upper(), Color(ink, 0.7))
		mn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mn.add_theme_font_override(&"font", BrandLogo.font(700, 90))
		mn.add_theme_font_size_override(&"font_size", 17)
		day.add_child(mn)
		row.add_child(day)
		var copy := UIKit.vbox(2)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tl := UIKit.colored(RealOrgs.title_of(w, ev, false).to_upper(), ink)
		tl.add_theme_font_override(&"font", font if font != null else BrandLogo.font(820, 90))
		tl.add_theme_font_size_override(&"font_size", 26)
		copy.add_child(UIKit.fit_font(tl, 17))
		var sub := ev.city
		var me := _main_line(w, ev)
		if me != "":
			sub = me + "  ·  " + sub
		copy.add_child(_site_text(sub, Color(ink, 0.72), 21))
		row.add_child(copy)
		var eid := ev.id
		rows.add_child(_tap(UIKit.margin(row, 0, 16, 0, 16), func(): UIManager.push("event", {"id": eid}), Color(0, 0, 0, 0)))
		var line := ColorRect.new()
		line.color = Color(ink, 0.12)
		line.custom_minimum_size.y = 1
		rows.add_child(line)
	body.add_child(rows)


## Campeões da casa: o cinturão desenhado e quem tem cada um. Promoção sem cinturão no jogo mostra
## os nomes que mais venceram ali (o ranking da casa).
func _site_champions(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, ident: Dictionary, lk: Dictionary, evs: Dictionary) -> void:
	var key := String(ident.get("key", ""))
	var house := String(real.get("elenco", real.get("id", "")))
	if Houses.active(w) and Houses.data().has(house):
		_site_belts(w, body, real, ink, lk, house)
		return
	var champs: Array = []
	if OrgEmblems.has(key) and key not in ["dwcs", "lgc"]:
		for d: Dictionary in DataDB.divisions():
			var f := Promotions.cont_champ(w, key, String(d["id"]))
			if f != null:
				champs.append([String(d["id"]), f])
	if key == "reg" or key == "real":
		var code := String(real.get("elenco", real.get("id", "")))
		for d: Dictionary in DataDB.divisions():
			var owner := RealOrgs.champion(w, code, String(d.id))
			if owner != null:
				champs.append([String(d.id), owner])
	body.add_child(_site_head(real, "Cinturão" if not champs.is_empty() else "Ranking da casa", ink))
	if not champs.is_empty():
		var belt := BeltArt.make(lk, 300.0)
		belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(belt)
		var cc := UIKit.card("Card", UITokens.S1)
		for it: Array in champs:
			var cf: Fighter = it[1]
			var cid := cf.id
			cc.add_child(FightKit.fighter_row(w, cf, func(): UIManager.push("fighter", {"id": cid}), "%s · %s" % [Matchmaker.division_name(String(it[0])), cf.record_text()], UIColors.GOLD, "Campeã" if cf.is_female() else "Campeão"))
		body.add_child(UIKit.card_panel(cc))
		return
	_site_winners(w, body, real, ink, ident, String(ident.get("name", "")), evs, 8)


## O destaque do site, ou a tinta quando ele some no fundo.
func _site_accent(real: Dictionary, ink: Color) -> Color:
	var accent := RealOrgs.color(real, "destaque", Color.RED)
	return ink if absf(accent.get_luminance() - RealOrgs.color(real, "fundo").get_luminance()) < 0.18 else accent


## Os cinturões da casa: todos os campeões ou uma categoria com dono, fila e linhagem (Houses).
func _site_belts(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, lk: Dictionary, code: String) -> void:
	var accent := _site_accent(real, ink)
	var options := [["", I18n.t("Todos")]]
	for div: String in Houses.divisions(w, code):
		options.append([div, Matchmaker.division_short(div)])
	if _belt_div != "" and _belt_div not in Houses.divisions(w, code):
		_belt_div = ""
	body.add_child(Book.tabs(options, _belt_div, _choose_belt, ink, accent))
	if _belt_div == "":
		var belt := BeltArt.make(lk, 300.0)
		belt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		body.add_child(belt)
		body.add_child(Book.champions(w, code, ink, accent, _choose_belt))
		return
	var champ := Houses.champion(w, code, _belt_div)
	body.add_child(_site_head(real, Matchmaker.division_name(_belt_div, true), ink))
	body.add_child(Book.holder(w, code, _belt_div, champ, false, ink, accent))
	var second := Houses.interim(w, code, _belt_div)
	if second != null:
		body.add_child(Book.holder(w, code, _belt_div, second, true, ink, accent))
	body.add_child(_site_head(real, "Ranking", ink))
	body.add_child(Book.ranking(w, code, _belt_div, ink, accent))
	if not Houses.lineage(w, code, _belt_div).is_empty():
		body.add_child(_site_head(real, "Linhagem", ink))
		body.add_child(Book.lineage(w, code, _belt_div, ink, accent, _all_reigns, func():
			_all_reigns = true
			refresh()))


func _choose_belt(div: String) -> void:
	_belt_div = div
	_all_reigns = false
	scroll_to_top()
	refresh()


func _site_winners(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, ident: Dictionary, series: String, evs: Dictionary, n: int) -> Array:
	var key := String(ident.get("key", ""))
	var names: Dictionary = evs.names
	var home := ""
	for nat: String in DataDB.mma().get("national_promos", {}):
		if nat.begins_with("_"):
			continue
		for pr: Array in (DataDB.mma()["national_promos"] as Dictionary)[nat]:
			if String(pr[0]) == series:
				home = nat
	var wins := {}
	var grads: Array = []
	for f: Fighter in w.fighters.values():
		var won := 0
		var fought := false
		var hist: Array = f.history
		if (home != "" and f.nation == home) or (OrgEmblems.has(key) and key not in ["lgc", "dwcs"] and Promotions.circuit_of(f) == key):
			hist = f.history + PastFights.of(w, f)
		for h: Dictionary in hist:
			var s := String(h.get("event", "")).rstrip("0123456789 ").strip_edges()
			if names.has(s) or s == series:
				fought = true
				if String(h.get("res", "")) in ["W", "V"]:
					won += 1
		if won > 0:
			wins[f.id] = won
		if fought and Promotions.on_roster(w, f) and not f.retired:
			grads.append(f)
	if wins.is_empty():
		body.add_child(_site_text("Ninguém venceu aqui ainda.", Color(ink, 0.7), 22))
		return grads
	var ids := wins.keys()
	ids.sort_custom(func(x: int, y: int) -> bool: return int(wins[x]) > int(wins[y]) or (int(wins[x]) == int(wins[y]) and w.fighter(x).popularity > w.fighter(y).popularity))
	var cc := UIKit.card("Card", UITokens.S1)
	var pos := 0
	for fid: int in ids.slice(0, n):
		pos += 1
		var f := w.fighter(fid)
		var num := UIKit.colored("%d" % pos, RealOrgs.color(real, "destaque", UIColors.GOLD), "H2")
		num.custom_minimum_size.x = 30
		cc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [f.record_text(), Matchmaker.division_name(f.division)], Color(0, 0, 0, 0),
			Fmt.plural(int(wins[fid]), "vitória", "vitórias"), null, "", Color(0, 0, 0, 0), num))
	body.add_child(UIKit.card_panel(cc))
	return grads


## Contratos e aposentadorias são lidos da carreira, sem recolocar um
## contratado pelo UFC na antiga casa. Cada filtro abre o elenco inteiro.
func _site_roster(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, n: int) -> bool:
	var code := String(real.get("elenco", real.get("id", "")))
	if code.is_empty():
		return false
	var roster: Array = []
	var divisions := {}
	var scores := {}
	var owners := {}
	for f: Fighter in w.fighters.values():
		if RealOrgs.roster_code(w, f) != code:
			continue
		roster.append(f)
		divisions[f.division] = int(divisions.get(f.division, 0)) + 1
		scores[f.id] = Rankings.score(w, f)
		if code == "ufc":
			var rank := w.rank_of(f)
			if rank >= 0 and rank <= 15:
				scores[f.id] = 10000.0 - rank * 100.0
				if rank == 0:
					owners[f.division] = f.id
		elif code in ["pfl", "one"]:
			var league := "vfl" if code == "pfl" else "zen"
			if int(w.leagues.get(league, {}).get("champ", {}).get(f.division, -1)) == f.id:
				scores[f.id] += 10000.0
				owners[f.division] = f.id
			elif code == "pfl" and w.week <= Leagues.VFL_QF[0] and f.league.has("seed"):
				scores[f.id] = 8000.0 - int(f.league.seed) * 100.0
		elif RealOrgs.champion(w, code, f.division) == f:
			scores[f.id] += 5000.0
			owners[f.division] = f.id
		elif f.vida.has("liga_real_c") and not w.event_counters.has("_circuitos_reais"):
			scores[f.id] += maxf(0.0, 100.0 - w.week * 2.0)
	if roster.is_empty():
		return false
	body.add_child(_site_head(real, I18n.t("Elenco · %d") % roster.size(), ink))
	var full := _rtab == "atletas"
	if full:
		var choices := [["", I18n.t("Todos")]]
		for d: Dictionary in DataDB.divisions():
			var div := String(d.id)
			if divisions.has(div):
				choices.append([div, "%s · %d" % [Matchmaker.division_short(div), divisions[div]]])
		if not divisions.has(_roster_div):
			_roster_div = ""
		body.add_child(Book.tabs(choices, _roster_div, func(div: String):
			_roster_div = div
			_choose_rtab("atletas"), ink, _site_accent(real, ink)))
		if _roster_div != "":
			roster = roster.filter(func(f: Fighter) -> bool: return f.division == _roster_div)
	roster.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		return scores[a.id] > scores[b.id] if scores[a.id] != scores[b.id] else a.id < b.id)
	var page := RosterPage.new()
	body.add_child(page)
	var fill := func(rows: Container, i: int):
		var f: Fighter = roster[i]
		var line := "%s · %s" % [f.record_text(), Matchmaker.division_name(f.division)]
		var b := w.bout(f.bout_id)
		if b != null and b.status == "marcada":
			line += " · " + GameWorld.fight_date_text(b.week, false)
		var crowned := int(owners.get(f.division, -1)) == f.id
		var place := ""
		if crowned:
			place = "C"
			line = ("Campeã · " if f.is_female() else "Campeão · ") + line
		elif full and _roster_div != "":
			place = str(i if owners.has(f.division) else i + 1)
		if code == "pfl" and f.league.has("circuito"):
			line = Leagues.short_of("vfl") + " " + String(f.league.circuito) + " · " + line
		rows.add_child(Book.athlete(w, f, line, place, ink, _site_accent(real, ink)))
	page.start(scroll(), UIKit.vbox(UITokens.S1), roster.size() if full else mini(n, roster.size()), fill)
	return true


func _site_athletes(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, ident: Dictionary, series: String, evs: Dictionary) -> void:
	_site_roster(w, body, real, ink, 12)
	if Houses.active(w):
		var moves := Book.moves(w, String(real.get("elenco", real.get("id", ""))), ink)
		if moves != null:
			body.add_child(_site_head(real, "Chegadas e saídas", ink))
			body.add_child(moves)
	body.add_child(_site_head(real, "Quem manda na casa", ink))
	var grads := _site_winners(w, body, real, ink, ident, String(ident.get("name", series)), evs, 6)
	if grads.is_empty():
		return
	grads.sort_custom(func(x: Fighter, y: Fighter) -> bool: return x.popularity > y.popularity)
	body.add_child(_site_head(real, I18n.t("Daqui para o %s") % Promotions.top_short(), ink))
	var gc := UIKit.card("Card", UITokens.S1)
	for f: Fighter in grads.slice(0, 5):
		var fid := f.id
		gc.add_child(FightKit.fighter_row(w, f, func(): UIManager.push("fighter", {"id": fid}), "%s · %s" % [w.rank_text(f), f.record_text()]))
	body.add_child(UIKit.card_panel(gc))


## O regulamento da casa: seis fichas curtas (palco, cotoveladas, chão, juízes, pesagem e rounds)
## e embaixo só o que é dela.
func _site_rules(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, evs: Dictionary) -> void:
	var rg: Dictionary = real.get("regras", {})
	body.add_child(_site_head(real, String(rg.get("nome", "Regras")), ink))
	var r: Dictionary = {}
	if not (evs.mine as Array).is_empty():
		r = Promotions.rules(w, (evs.mine as Array)[0])
	else:
		r = RealOrgs.apply_rules((Promotions.RULES["unificadas"] as Dictionary).duplicate(), real)
	var rounds: Array = r.get("rounds", [3, 5])
	var ground := "Joelhada na cabeça" if bool(r.get("ground_knees", false)) else "Joelhada só no corpo"
	if bool(r.get("soccer", false)):
		ground = "Chute, pisão e joelhada" if bool(r.get("ground_knees", false)) else "Chute e pisão, sem joelhada"
	var weigh := String({"vespera": "Na véspera", "mesmo_dia": "No dia da luta", "hidratacao": "Com hidratação"}.get(String(r.get("weigh", "vespera")), "Na véspera"))
	var tiles := [["Palco", RealOrgs.stage_name(r)], ["Cotoveladas", "Liberadas" if bool(r.get("elbows", true)) else "Proibidas"],
		["No chão", ground], ["Juízes", "Luta inteira" if String(r.get("judging", "round")) == "luta" else "Round a round"],
		["Pesagem", weigh], ["Rounds", ("%d × 5 min" % int(rounds[0])) + ("" if rounds.size() < 2 or int(rounds[1]) == int(rounds[0]) else ("  ·  " + I18n.t("título %d") % int(rounds[1])))]]
	var accent := RealOrgs.color(real, "destaque", Color.RED)
	var dark := RealOrgs.color(real, "fundo").get_luminance() < 0.5
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	for it: Array in tiles:
		var p := PanelContainer.new()
		var st := StyleBoxFlat.new()
		st.bg_color = Color(1, 1, 1, 0.06) if dark else Color(0, 0, 0, 0.045)
		st.border_width_left = 4
		st.border_color = accent
		st.content_margin_left = 16
		st.content_margin_right = 12
		st.content_margin_top = 12
		st.content_margin_bottom = 12
		p.add_theme_stylebox_override(&"panel", st)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := UIKit.vbox(2)
		v.add_child(_site_text(String(it[0]).to_upper(), Color(ink, 0.55), 17, 720.0))
		var val := _site_text(String(it[1]), ink, 24, 700.0)
		v.add_child(val)
		p.add_child(v)
		grid.add_child(p)
	body.add_child(grid)
	var own: Array = rg.get("extra", [])
	var house := []
	for x: String in ["Árbitro pode rever o lance no vídeo", "Quem perde o peso começa com 1 ponto a menos", "Cartão amarelo por falta ou passividade",
			"Juízes sempre apontam um vencedor", "Disputa de título não termina empatada", "Luta principal em 5 rounds, mesmo sem cinturão"]:
		if x in RealOrgs.rule_lines(r):
			house.append(x)
	if own.is_empty() and house.is_empty():
		return
	body.add_child(_site_head(real, I18n.t("Diferenças das regras unificadas"), ink))
	var list := UIKit.vbox(12)
	for line: Variant in own + house.filter(func(x: String) -> bool: return not own.any(func(o: Variant) -> bool: return String(o).begins_with(x.left(14)))):
		var row := UIKit.hbox(12)
		var dot := ColorRect.new()
		dot.color = accent
		dot.custom_minimum_size = Vector2(8, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var l := _site_text(String(line), ink, 22)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		list.add_child(row)
	body.add_child(list)


## Estrutura da organização: ficha, transmissão, patrocínio, numeração e o que a faz diferente.
func _site_about(w: GameWorld, body: VBoxContainer, real: Dictionary, ink: Color, ident: Dictionary, evs: Dictionary) -> void:
	var p := Promotions.profile_of(w, ident)
	body.add_child(_site_head(real, String(real.get("completo", ident.get("name", ""))), ink))
	var lema := String(real.get("lema", p.get("lema", "")))
	var accent := RealOrgs.color(real, "destaque", ink)
	var readable := accent if absf(accent.get_luminance() - RealOrgs.color(real, "fundo").get_luminance()) > 0.25 else ink
	if lema != "":
		body.add_child(_site_text(lema, readable, 26, 760.0))
	var facts: Array = []
	if int(p.get("desde", 0)) > 0:
		facts.append(["Desde", str(int(p["desde"]))])
	if String(p.get("sede", "")) != "":
		facts.append(["Sede", String(p["sede"])])
	if String(real.get("canal", "")) != "":
		facts.append(["Transmissão", String(real["canal"])])
	if String(real.get("patrocinio", "")) != "":
		facts.append(["Patrocínio", String(real["patrocinio"])])
	var lead: FightEvent = evs.lead
	if lead != null:
		facts.append(["Próxima noite", RealOrgs.title_of(w, lead)])
	facts.append(["Noites marcadas", str((evs.next as Array).size())])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 22)
	grid.add_theme_constant_override(&"v_separation", 12)
	for it: Array in facts:
		var k := _site_text(String(it[0]).to_upper(), Color(ink, 0.55), 18, 720.0)
		k.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(k)
		var v := _site_text(String(it[1]), ink, 23, 660.0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(v)
	body.add_child(grid)
	var st: Array = real.get("estrutura", [])
	if not st.is_empty():
		body.add_child(_site_head(real, "Estrutura", ink))
		var list := UIKit.vbox(14)
		# Três linhas no máximo: o que faz a casa diferente, sem virar a página da Wikipedia.
		for line: Variant in st.slice(0, 3):
			var row := UIKit.hbox(12)
			var dot := ColorRect.new()
			dot.color = accent
			dot.custom_minimum_size = Vector2(8, 8)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(dot)
			var l := _site_text(String(line), ink, 22)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(l)
			list.add_child(row)
		body.add_child(list)
	var promoter := ScaleKit.promoter(ScaleKit.Desk.profile(String(ident.get("league", ident.get("key", ""))), String(ident.get("name", ""))))
	body.add_child(UIKit.card_panel(_wrap_card(promoter)))


func _wrap_card(inner: Control) -> VBoxContainer:
	var c := UIKit.card("Card", UITokens.S1)
	c.add_child(inner)
	return c


## Cabeçalho do site: a barra da casa com o logo oficial.
class SiteBar:
	extends Control
	var real: Dictionary
	var look: Dictionary
	var _logo: Array = []

	static func make(r: Dictionary, lk: Dictionary) -> SiteBar:
		var b := SiteBar.new()
		b.real = r
		b.look = lk
		b.custom_minimum_size = Vector2(0, 100)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b._logo = RealOrgs.logo_on(r, RealOrgs.color(r, "barra", Color("#111111")))
		return b

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var bar := RealOrgs.color(real, "barra", Color("#111111"))
		draw_rect(Rect2(Vector2.ZERO, size), bar)
		var tex: Texture2D = _logo[0] if not _logo.is_empty() else null
		if tex != null:
			var asp := OrgMarks.aspect(tex)
			var mh := h * (0.8 if asp < 1.6 else 0.56)
			var mw := minf(mh * asp, w * 0.62)
			mh = mw / asp
			draw_texture_rect(tex, Rect2(Vector2(22, (h - mh) * 0.5), Vector2(mw, mh)), false, _logo[1])
		else:
			var f := OrgLook.title_font(look)
			var nm := String(look.get("name", "")).to_upper()
			var fs := 46
			while fs > 20 and f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w * 0.8:
				fs -= 1
			draw_string(f, Vector2(22, h * 0.5 + fs * 0.36), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OrgLook.ink_on(bar))


## A capa do site: cartaz da encarada (KSW, PFL, Jungle), cartão do próximo evento (ONE, Oktagon)
## ou faixa com o nome da noite (Cage Warriors, LFA).
class SiteHero:
	extends Control
	var real: Dictionary
	var look: Dictionary
	var kind := "faixa"
	var tag := ""
	var title := ""
	var when := ""
	var matchup := ""
	var countdown := ""
	var sponsor := ""
	var hashtag := ""
	var _logo: Array = []

	static func make(w: GameWorld, r: Dictionary, lk: Dictionary, ev: FightEvent, last: FightEvent) -> SiteHero:
		var h := SiteHero.new()
		h.real = r
		h.look = lk
		h.kind = String(r.get("capa", "faixa"))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.clip_contents = true
		h.sponsor = String(r.get("patrocinio", ""))
		var shown := ev if ev != null else last
		var fa: Fighter = null
		var fb: Fighter = null
		if shown != null:
			h.tag = I18n.t("Próximo evento" if ev != null else "Último evento")
			h.title = RealOrgs.title_of(w, shown, false)
			h.hashtag = RealOrgs.hashtag(r, shown.name)
			h.when = "%s  ·  %s" % [GameWorld.fight_date_text(shown.week, false), shown.city]
			for b: Bout in Card.bouts(w, shown):
				if b.main_event:
					fa = w.fighter(b.a)
					fb = w.fighter(b.b)
					if fa != null and fb != null:
						h.matchup = "%s  vs  %s" % [fa.short_name().to_upper(), fb.short_name().to_upper()]
					break
			if ev != null:
				var days := maxi(0, (ev.week - w.week) * 7)
				h.countdown = I18n.t("Esta semana") if days == 0 else I18n.t("Em %s") % Fmt.plural(days, "dia", "dias")
		else:
			h.kind = "vazio"
			h._logo = RealOrgs.logo_on(r, RealOrgs.color(r, "painel", Color("#111111")))
			h.tag = I18n.t("Calendário")
			h.when = I18n.t("Sem noite marcada")
		var poster := h.kind == "cartaz" and fa != null and fb != null
		if h.kind == "cartaz" and not poster:
			h.kind = "faixa"
		h.custom_minimum_size = Vector2(0, {"cartaz": 470, "cartao": 300, "faixa": 290, "vazio": 230}.get(h.kind, 290))
		if poster:
			for i in 2:
				var f: Fighter = fa if i == 0 else fb
				var cut := FightKit.cutout(w, f, 300, i == 1)
				cut.belt = false
				h.add_child(cut)
				cut.size = cut.custom_minimum_size
				cut.set_meta(&"side", i)
			# Nomes e contagem por cima dos dois recortes.
			var over := Control.new()
			over.mouse_filter = Control.MOUSE_FILTER_IGNORE
			over.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			h.add_child(over)
			over.draw.connect(h._draw_names.bind(over, fa, fb))
		return h

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			for ch: Node in get_children():
				var c := ch as Control
				if c != null and c.has_meta(&"side"):
					var side := int(c.get_meta(&"side"))
					c.position = Vector2(-30.0 if side == 0 else size.x - c.size.x + 30.0, size.y - c.size.y)
				elif c != null:
					c.queue_redraw()

	func _fit(f: Font, text: String, px: int, maxw: float) -> int:
		while px > 16 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > maxw:
			px -= 1
		return px

	func _center(f: Font, text: String, y: float, px: int, col: Color) -> void:
		var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2((size.x - tw) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)

	func _draw_names(ci: Control, fa: Fighter, fb: Fighter) -> void:
		var w := ci.size.x
		var h := ci.size.y
		var panel := RealOrgs.color(real, "painel", Color("#111111"))
		var accent := RealOrgs.color(real, "destaque", Color.RED)
		var font := OrgLook.title_font(look)
		var small := BrandLogo.font(700.0, 92.0)
		# Faixa lisa embaixo para os nomes (sem degradê, como manda o jeito dos menus).
		ci.draw_rect(Rect2(0, h - 96, w, 96), Color(panel, 0.94))
		for i in 2:
			var f: Fighter = fa if i == 0 else fb
			var nm := f.last.to_upper() if f.last != "" else f.short_name().to_upper()
			var fs := _fit(font, nm, 44, w * 0.4)
			var tw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			ci.draw_string(font, Vector2(22.0 if i == 0 else w - 22.0 - tw, h - 56), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			var rec := f.record_text()
			var rw := small.get_string_size(rec, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			ci.draw_string(small, Vector2(22.0 if i == 0 else w - 22.0 - rw, h - 28), rec, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(1, 1, 1, 0.72))
		var vs := "VS"
		var vw := font.get_string_size(vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		ci.draw_string(font, Vector2((w - vw) * 0.5, h - 60), vs, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, accent if accent.get_luminance() > 0.2 else Color.WHITE)
		if countdown != "":
			var ct := countdown.to_upper()
			var cw := small.get_string_size(ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26
			var r := Rect2((w - cw) * 0.5, h - 42, cw, 28)
			ci.draw_rect(r, accent)
			ci.draw_string(small, Vector2(r.position.x + 13, r.position.y + 21), ct, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, OrgLook.ink_on(accent))

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var panel := RealOrgs.color(real, "painel", Color("#111111"))
		var bar := RealOrgs.color(real, "barra", panel)
		var accent := RealOrgs.color(real, "destaque", Color.RED)
		var accent2 := RealOrgs.color(real, "destaque2", accent)
		var font := OrgLook.title_font(look)
		var small := BrandLogo.font(700.0, 92.0)
		var pill := String(real.get("botao", "")) == "pilula"
		match kind:
			"cartao":
				draw_rect(Rect2(Vector2.ZERO, size), RealOrgs.color(real, "fundo", panel))
				var card := Rect2(20, 20, w - 40, h - 40)
				draw_rect(card, accent)
				var ink := OrgLook.ink_on(accent)
				draw_string(small, Vector2(card.position.x + 24, card.position.y + 40), tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(ink, 0.75))
				var box_w := 128.0 if countdown != "" else 0.0
				var tw := card.size.x - 48 - box_w
				var fs := _fit(font, title.to_upper(), 50, tw)
				draw_string(font, Vector2(card.position.x + 24, card.position.y + 96), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
				draw_string(small, Vector2(card.position.x + 24, card.position.y + 134), when, HORIZONTAL_ALIGNMENT_LEFT, tw, 21, ink)
				if matchup != "":
					var ms := _fit(font, matchup, 32, card.size.x - 48)
					draw_string(font, Vector2(card.position.x + 24, card.end.y - 32), matchup, HORIZONTAL_ALIGNMENT_LEFT, -1, ms, ink)
				if countdown != "":
					var bx := Rect2(card.end.x - 24 - box_w, card.position.y + 24, box_w, 92)
					draw_rect(bx, Color("#111111"))
					var txt := countdown.to_upper().replace(I18n.t("Em").to_upper() + " ", "")
					var parts := txt.split(" ", false)
					var num := parts[0] if not parts.is_empty() else txt
					var unit := " ".join(parts.slice(1))
					var ns := _fit(font, num, 46, bx.size.x - 14)
					var nw := font.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns).x
					draw_string(font, Vector2(bx.get_center().x - nw * 0.5, bx.position.y + 54), num, HORIZONTAL_ALIGNMENT_LEFT, -1, ns, accent)
					var us := _fit(small, unit, 16, bx.size.x - 12)
					var uw := small.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, us).x
					draw_string(small, Vector2(bx.get_center().x - uw * 0.5, bx.end.y - 14), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, us, Color.WHITE)
			"cartaz":
				draw_rect(Rect2(Vector2.ZERO, size), panel)
				var y := 48.0
				if sponsor != "":
					_center(small, sponsor.to_upper(), y, 19, accent2 if accent2.get_luminance() > 0.3 else Color(1, 1, 1, 0.8))
					y += 8
				var fs := _fit(font, title.to_upper(), 58, w - 48)
				_center(font, title.to_upper(), y + fs * 0.92, fs, Color.WHITE)
				_center(small, when.to_upper(), y + fs * 0.92 + 32, 19, Color(1, 1, 1, 0.78))
			"vazio":
				draw_rect(Rect2(Vector2.ZERO, size), panel)
				var tex: Texture2D = _logo[0] if not _logo.is_empty() else null
				if tex != null:
					var asp := OrgMarks.aspect(tex)
					var mh := minf(h * 0.5, (w * 0.6) / asp)
					draw_texture_rect(tex, Rect2(Vector2((w - mh * asp) * 0.5, h * 0.42 - mh * 0.5), Vector2(mh * asp, mh)), false, _logo[1])
				else:
					var nm := String(look.get("name", "")).to_upper()
					_center(font, nm, h * 0.48, _fit(font, nm, 54, w - 48), Color.WHITE)
				_center(small, when.to_upper(), h - 34, 19, Color(1, 1, 1, 0.7))
			_:
				draw_rect(Rect2(Vector2.ZERO, size), bar if bar.get_luminance() < 0.5 else panel)
				var tag_t := tag.to_upper()
				var tgw := small.get_string_size(tag_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 30
				var tr := Rect2(24, 30, tgw, 34)
				var sb := StyleBoxFlat.new()
				sb.bg_color = accent
				sb.set_corner_radius_all(17 if pill else 0)
				draw_style_box(sb, tr)
				draw_string(small, Vector2(tr.position.x + 15, tr.position.y + 24), tag_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, OrgLook.ink_on(accent))
				if hashtag != "":
					var hw := small.get_string_size(hashtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
					draw_string(small, Vector2(w - 24 - hw, 54), hashtag, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 1, 1, 0.6))
				var fs := _fit(font, title.to_upper(), 62, w - 48)
				draw_string(font, Vector2(24, 92 + fs * 0.9), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
				var line := when.to_upper() + ("" if countdown == "" else "  ·  " + countdown.to_upper())
				draw_string(small, Vector2(24, 92 + fs * 0.9 + 40), line, HORIZONTAL_ALIGNMENT_LEFT, w - 48, 20, Color(1, 1, 1, 0.75))
				if matchup != "":
					var ms := _fit(font, matchup, 32, w - 48)
					draw_string(font, Vector2(24, h - 34), matchup, HORIZONTAL_ALIGNMENT_LEFT, -1, ms, accent if accent.get_luminance() > 0.25 else Color.WHITE)
