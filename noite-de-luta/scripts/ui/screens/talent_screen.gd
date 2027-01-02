extends BaseScreen
const DivisionMarket := preload("res://scripts/ui/components/division_market_kit.gd")
const Board := preload("res://scripts/systems/ufc_market.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const LegendReturn := preload("res://scripts/systems/legend_return.gd")
const ArchiveRoutes := preload("res://scripts/ui/components/archive_routes.gd")
## O empresário busca novos atletas para a equipe. Só a presidência do UFC pode
## alterar os contratos da organização. Viagens e relatórios usam Scouting; a aba Olheiros, o
## relatório completo e a nota das listas vêm de ScoutDesk (rede, pedidos, destaques e dicas).
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const MarketKit := preload("res://scripts/ui/components/athlete_market_kit.gd")
const AthleteRoutes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
const ScoutDesk := preload("res://scripts/ui/components/scout_desk_kit.gd")
const TYPES := {"entrada":"Contratação", "renovacao":"Renovação", "volta":"Retorno", "saida":"Saída"}
const GOLD := Color("#E6BC72")
var view := "radar"
var focus := "all"
var weight := ""
var query := ""
var school := ""
var countries := {}
var feature_id := -1
var listing: VBoxContainer
var source: Array = []
var hits: Array = []
var expanded := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	weight = p.get("div", "")
	feature_id = int(p.get("id", -1))
	expanded = Promotions.expanded(world()) and Promotions.licensed()
	if p.get("ufc",false) and expanded:
		view = "ufc"
	if p.has("view"):
		view = String(p.view)
		focus = String(p.get("focus", "all"))


func refresh() -> void:
	var w := world()
	var c := reset()
	c.add_theme_constant_override(&"separation", 10)
	screen_title = I18n.t("Buscar talentos")
	screen_subtitle = "%s   /   %s" % [w.league_short(), GameWorld.week_short(w.week)]
	if feature_id >= 0 and w.fighter(feature_id) != null:
		screen_title = I18n.t("Avaliação")
		UIManager.refresh_chrome()
		_profile(c,w,w.fighter(feature_id))
		return
	UIManager.refresh_chrome()
	var tabs := [["olheiros","Olheiros"], ["radar","Em alta"], ["events","Viagens"], ["reports","Relatórios"]]
	# 3.31: o radar de quem está fora do UFC e o que falta para cada um (UfcPath).
	if Promotions.ready(w):
		tabs.insert(0, ["rumo", "Rumo ao UFC"])
	if expanded:
		tabs.push_front(["ufc","Mercado UFC"])
		tabs.insert(1,["moves","Movimentações"])
	tabs.insert(1, ["divisions", I18n.t("Divisões")])
	c.add_child(UIKit.scroll_tabs(tabs, view, _section))
	if view == "divisions":
		DivisionMarket.build(c, w, weight, _division, _open, UILayout.is_landscape() and content_width() >= 1040)
		return
	if view == "events":
		_visits(w,c)
		return
	if view == "olheiros":
		_desk(w,c)
		return
	var controls := UIKit.vbox(8)
	listing = UIKit.vbox(6)
	if UILayout.is_landscape() and content_width() >= 920:
		var cols := UIKit.hbox(18)
		controls.custom_minimum_size.x = 418
		listing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(controls)
		cols.add_child(listing)
		c.add_child(cols)
	else:
		c.add_child(controls)
		c.add_child(listing)
	var filters := [["all","Todos"],["new","Até 24 anos"],["am","Amadores"],["streak","3+ vitórias seguidas"],["local","Do meu país"],["dwcs","Contender Series"],["follow","Seguindo"]]
	if not w.is_president():
		filters.insert(1,["free","Sem equipe"])
	if view == "moves":
		filters = [["all","Tudo"],["entrada","Contratações"],["saida","Saídas"],["volta","Retornos"],["renovacao","Renovações"]]
	elif view == "ufc":
		if w.plays_ufc():
			var grid := GridContainer.new()
			grid.columns = 2
			grid.add_theme_constant_override(&"h_separation", 6)
			grid.add_theme_constant_override(&"v_separation", 5)
			for k: String in Board.TABS:
				var button := UIKit.button(Board.TABS[k], "PrimaryButton" if focus == k else "InkButton", _filter.bind(k))
				button.custom_minimum_size.y = 64
				button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				UIKit.shrink_button(button)
				grid.add_child(button)
			controls.add_child(grid)
		filters = [["all","Candidatos"],["renew","Fim de contrato"],["comeback","Ex-UFC"],["roster","Elenco"]]
		if w.plays_ufc():
			filters.insert(1, ["legends", I18n.t("Lendas")])
	elif view == "reports":
		filters = [["all","Todos"],["finds","Indicações"],["visit","Viagens"],["seen","Observados"],["watch","Em estudo"],["follow","Seguindo"]]
	elif view == "rumo":
		filters = [["all","Todos"],["pronto","Prontos"],["perto","Perto"],["longe","Longe"],["follow","Seguindo"]]
		if not w.is_president():
			filters.insert(4, ["mine","Minha equipe"])
	controls.add_child(UIKit.scroll_tabs(filters, focus, _filter))
	var divs: Array = [["","Todas"]]
	for item: Dictionary in (Promotions.divisions(w) if view in ["ufc","moves","rumo"] else DataDB.divisions()):
		divs.append([item.id,Matchmaker.division_short(item.id)])
	controls.add_child(UIKit.scroll_tabs(divs,weight,_division))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Nome, país, cidade ou equipe")
	field.accessibility_name = field.placeholder_text
	field.text = query
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 64
	field.add_theme_font_size_override(&"font_size",22)
	field.text_changed.connect(_search)
	field.text_submitted.connect(func(_q: String): field.release_focus())
	var bar := UIKit.hbox(8)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(field)
	var style := UIKit.button(Styles.short(school) if school != "" else I18n.t("Estilo"), "GhostButton", _schools)
	style.custom_minimum_size.x = 130
	style.clip_text = true
	style.tooltip_text = I18n.t("Filtrar por modalidade de origem")
	bar.add_child(style)
	controls.add_child(bar)
	_build(w)
	_redraw()


func _restart() -> void:
	set_meta(&"scroll_y",0)
	scroll_to_top()
	refresh()


func _section(k: String) -> void:
	view = k
	focus = "all"
	weight = ""
	query = ""
	school = ""
	_restart()


func _filter(k: String) -> void:
	focus = k
	_restart()


func _goto(k: String, f: String) -> void:
	view = k
	focus = f
	weight = ""
	query = ""
	school = ""
	_restart()


## A aba Olheiros (ScoutDesk): em duas colunas na tela larga.
func _desk(w: GameWorld, c: VBoxContainer) -> void:
	if UILayout.is_landscape() and content_width() >= 920:
		var cols := UIKit.hbox(18)
		var left := UIKit.vbox(10)
		var right := UIKit.vbox(10)
		left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols.add_child(left)
		cols.add_child(right)
		c.add_child(cols)
		ScoutDesk.desk(left, w, _open, _goto, _staff, refresh, right)
	else:
		ScoutDesk.desk(c, w, _open, _goto, _staff, refresh)


func _division(k: String) -> void:
	weight = k
	_restart()


func _schools() -> void:
	var list := UIKit.vbox(12)
	list.add_child(UIKit.section_header(I18n.t("Base de luta")))
	var items := [["",I18n.t("Todos os estilos")]]
	for key: String in Styles.bases():
		items.append([key,Styles.name(key)])
	list.add_child(UIKit.option_grid(items,school,func(key: String):
		UIManager.close_modal()
		_school(key)))
	UIManager.show_modal(list,true)


func _school(key: String) -> void:
	school = key
	_restart()


func _search(q: String) -> void:
	query = q
	set_meta(&"scroll_y",0)
	scroll_to_top()
	_redraw()


func _entry(w: GameWorld, f: Fighter, note: String, tag: String = "", accent: Color = GOLD) -> void:
	var team := w.team(f.team_id)
	var formation := FighterGenerator.formation(f)
	var keys := " ".join([f.display_name(), f.nickname, f.nation, DataDB.nation_name(f.nation), f.city, team.name if team != null else "", formation, Styles.name(f.base), Styles.name(f.base2) if f.base2 != "" else "", note,tag])
	source.append({"id":f.id, "info":note,"tag":tag,"tone":accent,"search":RealPhotos.slug(keys,"").replace("-"," ")})


func _matches(w: GameWorld, f: Fighter) -> bool:
	if f.retired or (weight != "" and f.division != weight):
		return false
	if focus == "follow":
		return w.is_followed(f)
	if w.is_user_fighter(f):
		return false
	if focus == "free":
		return f.team_id < 0
	if Leagues.signed(f) or Rival.signed(f) or Reality.busy(f) or Promotions.on_roster(w,f):
		return false
	match focus:
		"new": return w.age_of(f) <= 24
		"am": return not f.is_pro()
		"local": return f.nation == w.user_team().nation
		"streak": return f.is_pro() and f.streak >= 3
		"dwcs": return Promotions.dwcs_eligible(w,f)
	return true


## A mesma janela de resultados da revisão. Sem antecipar o desfecho da próxima luta.
func _renewal_note(w: GameWorld, f: Fighter) -> String:
	var form := Promotions._form(w, f, true)
	if form.wins + form.losses + form.draws == 0:
		return FighterGenerator.formation(f)
	var record := I18n.t("Fase no UFC · %dV %dD %dE") % [form.wins, form.losses, form.draws]
	if form.misses >= 2:
		return record + " · " + I18n.t("Problemas na balança")
	if form.tests >= 2:
		return record + " · " + I18n.t("Derrotas atenuadas")
	if form.decisive >= 2:
		return record + " · " + I18n.t("Derrotas contundentes")
	return record


func _market_board() -> bool:
	return view == "ufc" and world().plays_ufc() and (focus in Board.TABS or focus == "comeback")


func _build(w: GameWorld) -> void:
	source.clear()
	if _market_board():
		var tones := {"alert":UIColors.D_ORANGE, "ready":UIColors.D_GREEN, "wait":GOLD, "exit":UIColors.D_RED, "legend":GOLD}
		for row: Dictionary in Board.rows(w, focus, weight):
			_entry(w, w.fighter(int(row.id)), row.info, row.tag, tones[row.tone])
	elif view == "moves":
		for m: Dictionary in Promotions.movements(w):
			if (focus != "all" and m.kind != focus) or (weight != "" and weight != m.div):
				continue
			var f := w.fighter(int(m.id))
			if f == null:
				continue
			var label := I18n.t(TYPES.get(m.kind,m.kind)) + "   /   " + GameWorld.week_short(int(m.week))
			var details := Matchmaker.division_short(m.div) + "  ·  " + String(m.reason)
			if int(m.fights) > 0:
				details += "  ·  " + Fmt.plural(int(m.fights),"luta","lutas")
			var place := Promotions.move_place(m)
			if place != "":
				details += "  ·  " + place
			_entry(w,f,details,label,UIColors.D_RED if m.kind == "saida" else UIColors.D_GREEN)
	elif view == "ufc":
		if focus == "legends":
			for f: Fighter in History.legend_fighters(w):
				if not LegendReturn.block(w,f).is_empty():
					continue
				if weight != "" and weight not in LegendReturn.divisions(w,f):
					continue
				var months := maxi(1, roundi((w.week - f.retired_week) / 4.35))
				_entry(w, f, I18n.t("Fora há %s") % Fmt.plural(months,"mês","meses"), I18n.t("Retorno"))
		elif focus in ["renew","roster"]:
			var roster := []
			for f: Fighter in w.fighters.values():
				if (weight == "" or f.division == weight) and Promotions.on_roster(w,f) and (focus == "roster" or int(f.promo.get("n",0)) <= 1):
					roster.append(f)
			roster.sort_custom(func(a: Fighter,b: Fighter) -> bool:
				var diff := int(a.promo.get("n",0)) - int(b.promo.get("n",0))
				return diff < 0 if diff != 0 else a.display_name() < b.display_name())
			for f: Fighter in roster:
				var note := _renewal_note(w, f) if focus == "renew" else FighterGenerator.formation(f)
				_entry(w,f,note,Fmt.plural(maxi(0,int(f.promo.get("n",0))),"luta restante","lutas restantes"),UIColors.D_ORANGE)
		else:
			for row: Dictionary in Promotions.prospects(w,weight):
				var f := w.fighter(int(row.id))
				if focus == "comeback" and not Board.former(w, f):
					continue
				var origin := I18n.t("Retorno") if Board.former(w,f) else Promotions.circuit_name(Promotions.circuit_of(f))
				_entry(w,f,row.reason,origin)
	elif view == "reports":
		_reports(w)
	elif view == "rumo":
		var pos := {}
		for row: Dictionary in UfcPath.board(w, weight):
			var f := w.fighter(int(row.id))
			if f == null or (focus in ["pronto","perto","longe"] and row.stage != focus) or (focus == "follow" and not w.is_followed(f)) or (focus == "mine" and not w.is_user_fighter(f)):
				continue
			pos[f.division] = int(pos.get(f.division, 0)) + 1
			var note := String(row.label)
			if not (row.missing as Array).is_empty():
				note += "  ·  falta: " + ", ".join(row.missing)
			elif not (row.route as Array).is_empty():
				note += "  ·  " + String(row.route[0])
			var mv := int(row.move)
			var tag := "Nº %d no radar" % int(pos[f.division]) if weight != "" else Matchmaker.division_short(f.division)
			if mv == 999:
				tag += "  ·  novo"
			elif mv > 0:
				tag += "  ·  subiu %d" % mv
			elif mv < 0:
				tag += "  ·  caiu %d" % -mv
			_entry(w, f, note, tag, UIColors.D_GREEN if row.stage == "pronto" else (UIColors.D_ORANGE if row.stage == "perto" else UIColors.D_MUTED))
	else:
		var pool := w.fighters.values().filter(func(f: Fighter) -> bool: return _matches(w,f))
		Scouting.sort_market(w,pool)
		for f: Fighter in pool:
			var place := f.city if f.city != "" else DataDB.nation_name(f.nation)
			var team := w.team(f.team_id)
			var team_name := team.name if team != null else I18n.t("Sem equipe")
			_entry(w,f,place + "  ·  " + team_name,FighterGenerator.formation(f))


func _reports(w: GameWorld) -> void:
	var seen := {}
	if focus in ["all","finds"]:
		for x: Dictionary in ScoutDesk.live_finds(w):
			var f := w.fighter(int(x.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				var src := String(x.get("brief","")) if String(x.get("src","")) == "pedido" else I18n.t("Indicação da rede")
				_entry(w,f,src,I18n.t("Indicação") + "   /   " + GameWorld.week_short(int(x.week)),GOLD)
				seen[f.id] = true
	if focus in ["all","watch"]:
		for job: Dictionary in Scouting.jobs(w):
			var f := w.fighter(int(job.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				_entry(w,f,FighterGenerator.formation(f),I18n.t("Em estudo") + "   /   " + Fmt.plural(int(job.left),"semana","semanas"),UIColors.D_BLUE)
				seen[f.id] = true
	if focus in ["all","visit"]:
		for r: Dictionary in w.scouting.get("relatorios",[]):
			var f := w.fighter(int(r.id))
			if f != null and not seen.has(f.id) and (weight == "" or weight == f.division):
				_entry(w,f,r.note,String(r.event) + "   /   " + GameWorld.fight_date_text(int(r.week)).trim_prefix("sáb, "),UIColors.D_GREEN)
				seen[f.id] = true
	if focus in ["all","seen","follow"]:
		for f: Fighter in w.fighters.values():
			if f.retired or seen.has(f.id) or (weight != "" and weight != f.division):
				continue
			var followed := w.is_followed(f)
			var known := f.known >= 0.4 and not w.is_user_fighter(f)
			if (focus == "follow" and followed) or (focus == "seen" and known) or (focus == "all" and (known or followed)):
				_entry(w,f,FighterGenerator.formation(f),I18n.t("Seguindo") if followed else I18n.t("Observado"))


func _redraw() -> void:
	UIKit.clear(listing)
	if countries.is_empty():
		for code: String in DataDB.nations_doc().nations:
			countries[RealPhotos.slug(DataDB.nation_name(code),"")] = code
			countries[code.to_lower()] = code
	var slug := RealPhotos.slug(query,"")
	var country: String = countries.get(slug,"")
	var terms := slug.split("-",false)
	var w := world()
	hits = source.filter(func(row: Dictionary) -> bool:
		var f := w.fighter(int(row.id))
		if school != "" and f.base != school and f.base2 != school:
			return false
		if country != "":
			return f.nation == country
		for word: String in terms:
			if not String(row.search).contains(word):
				return false
		return true)
	if hits.is_empty():
		if _market_board() and source.is_empty():
			var reasons := {"left":"Nenhuma saída registrada na carreira.", "back":"Nenhum ex-UFC disponível para voltar.", "watch":"Nenhum contrato em alerta.", "tracked":"Use a estrela para acompanhar contratos e liberações.", "real":"Sem promessas do catálogo real nesta seleção.", "open":"Nenhum contrato disponível agora."}
			listing.add_child(UIKit.state_block("empty", I18n.t(Board.TABS.get(focus,"Ex-UFC")), I18n.t(reasons.get(focus, "Sem ex-atletas nesta seleção."))))
			return
		var msg := I18n.t("Tente outra categoria ou outro filtro.")
		if view == "ufc" and focus == "legends" and source.is_empty():
			msg = I18n.t("Nenhuma lenda disponível para conversar sobre retorno nesta seleção.")
		if source.is_empty() and focus == "all" and weight == "":
			if view == "moves":
				msg = I18n.t("A primeira contratação, renovação ou saída aparecerá aqui.")
			elif view == "reports":
				listing.add_child(UIKit.menu_row("search",I18n.t("Enviar olheiro"),I18n.t("Escolha um evento para observar"),_section.bind("events")))
				return
		listing.add_child(UIKit.state_block("empty",I18n.t("Sem resultados"),msg,I18n.t("Limpar filtros"),_section.bind(view)))
		return
	var caption := "%d   /   %s" % [hits.size(),I18n.t({"moves":"Movimentações","reports":"Registros"}.get(view,"Atletas"))]
	if _market_board():
		caption = "%s   /   %d" % [I18n.t(Board.TABS.get(focus,"Ex-UFC")), hits.size()]
	elif view == "ufc" and focus != "legends" and weight != "":
		caption += "     •     " + Fmt.plural(Promotions.openings(world(),weight),"vaga em aberto","vagas em aberto")
	var header := UIKit.section_header(caption)
	if _market_board():
		Portrait.add_group_button(header, w, hits.map(func(r: Dictionary): return w.fighter(int(r.id))))
	listing.add_child(header)
	var entries := hits
	if view in ["radar","ufc"] and not _market_board() and not hits.is_empty():
		var lead: Dictionary = hits[0]
		listing.add_child(UIKit.ink_link(func(v: VBoxContainer): _hero(v,w.fighter(int(lead.id)),lead), _open.bind(int(lead.id)), 0))
		entries = hits.slice(1)
	if entries.is_empty():
		return
	var page := Progressive.new()
	listing.add_child(page)
	page.start(scroll(),UIKit.vbox(4),entries.size(),func(parent: Container, i: int):
		parent.add_child(_row(entries[i])),int(get_meta(&"scroll_y",0)))


func _label(txt: String, px: int, color: Color, fill := false) -> Label:
	var label := UIKit.colored(txt,color)
	label.add_theme_font_size_override(&"font_size",px)
	if px >= 25:
		label.add_theme_font_override(&"font",Fonts.display() if px >= 40 else Fonts.condensed(600))
		label.uppercase = true
	if fill:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.fit_font(label,17)
	return label


func _hero(v: VBoxContainer,f: Fighter,r: Dictionary) -> void:
	var band := MarginContainer.new()
	band.custom_minimum_size.y = 200
	var art := Control.new()
	art.clip_contents = true
	ArenaArt.mount(art, ArenaArt.profile(world(), f), 1.0, -1.0, f)
	ArenaArt.shade(art, 0.94, 0.15)
	var pic := FightKit.cutout(world(),f,220,false,1.06)
	pic.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	pic.offset_left = -209
	pic.offset_right = 11
	pic.offset_top = -212
	pic.offset_bottom = 8
	art.add_child(pic)
	band.add_child(art)
	var text := UIKit.vbox(0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	var header := UIKit.hbox(10)
	header.add_child(Flag.make(f.nation,38))
	header.add_child(_label(r.tag,24,GOLD,true))
	text.add_child(header)
	var title := f.display_name()
	var cut := title.rfind(" ")
	if cut > 0:
		text.add_child(_label(title.left(cut),29,UIColors.D_TEXT,true))
	text.add_child(_label(title.substr(cut+1),48,UIColors.D_TEXT,true))
	var detail := Matchmaker.division_short(f.division) + "  ·  " + Styles.short(f.base) + "  ·  " + I18n.t("%d anos") % world().age_of(f)
	text.add_child(_label(detail,21,UIColors.D_MUTED,true))
	var score := FightKit.record_detail(f).split(" · ")[0]
	if view == "ufc":
		var form := UIKit.hbox(10)
		form.add_child(_label(score, 25, GOLD, true))
		form.add_child(_form(world(), f))
		text.add_child(form)
		text.add_child(_label(r.info, 20, UIColors.D_TEXT, true))
	else:
		text.add_child(_label(score + "   /   " + String(r.info), 20, UIColors.D_TEXT, true))
	band.add_child(UIKit.margin(text,0,2,195,4))
	v.add_child(band)


## No mercado, o mesmo dado da ficha em vez de uma frase para cada sequência.
func _form(w: GameWorld, f: Fighter) -> HBoxContainer:
	var recent := UIKit.hbox(4)
	for result in AthleteKit.recent_results(w, f):
		recent.add_child(AthleteKit.result_square(result, 25))
	return recent


func _row(row: Dictionary) -> Control:
	var w := world()
	var f := w.fighter(int(row.id))
	var h := UIKit.hbox(14)
	var market := view == "ufc"
	var legends := market and focus == "legends"
	h.add_child(BrandBackdrop.portrait_panel(FightKit.cutout(w, f, 113 if market else 99, false, 1.13)))
	var lines := UIKit.vbox(3)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := UIKit.hbox(10)
	title.add_child(Flag.make(f.nation, 34))
	title.add_child(_label(f.display_name(), 30, UIColors.D_TEXT, true))
	var score := f.record_text() if f.is_pro() else "%d-%d AM" % [int(f.amateur.w),int(f.amateur.l)]
	title.add_child(_label(score, 24, GOLD if market else UIColors.D_TEXT))
	lines.add_child(title)
	var sub := Matchmaker.division_short(f.division) + "   ·   " + I18n.t("%d anos") % w.age_of(f)
	if not legends and not String(row.tag).is_empty():
		lines.add_child(_label(String(row.tag).to_upper(), 18, row.tone, true))
	if _market_board():
		lines.add_child(_label(sub, 19, UIColors.D_MUTED, true))
		lines.add_child(UIKit.colored(row.info, UIColors.D_TEXT, "Small", true))
	elif view == "moves":
		lines.add_child(UIKit.colored(row.info,UIColors.D_MUTED,"Small",true))
	else:
		lines.add_child(_label(sub + "   ·   " + Styles.short(f.base),20,UIColors.D_MUTED,true))
		var bottom := UIKit.hbox(10)
		if market:
			bottom.add_child(_form(w, f))
		bottom.add_child(_label(row.info,19, GOLD if legends else UIColors.D_MUTED,true))
		lines.add_child(bottom)
	h.add_child(lines)
	var g := ScoutDesk.row_grade(w,f) if not view in ["moves","ufc"] else ""
	if g != "":
		h.add_child(ScoutDesk.grade_tile(g,24))
	if legends:
		h.add_child(UIKit.icon_rect("chat", 26, GOLD))
	var tap := UIKit.tap_row(h,_open.bind(f.id))
	tap.find_child("Tap",true,false).accessibility_name = " ".join([f.display_name(),score,sub,row.tag,row.info,(I18n.t("Nota %s") % g) if g != "" else ""])
	if _market_board() and not f.retired:
		var wrap := UIKit.hbox(3)
		tap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wrap.add_child(tap)
		var follow := UIKit.button("", "GhostButton", _follow.bind(f), "star")
		follow.custom_minimum_size = Vector2(64, 74)
		follow.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		follow.accessibility_name = (I18n.t("Deixar de seguir") if w.is_followed(f) else I18n.t("Seguir")) + " " + f.display_name()
		follow.add_theme_color_override(&"icon_normal_color", UIColors.ORANGE if w.is_followed(f) else UIColors.DIM)
		wrap.add_child(follow)
		return wrap
	return tap


func _open(id: int) -> void:
	if view == "ufc" and (focus == "legends" or world().fighter(id).retired):
		_open_fighter(id)
		return
	UIManager.push("talentos",{"id":id, "from_market":view == "divisions" or _market_board()})


func _profile(c: VBoxContainer,w: GameWorld,f: Fighter) -> void:
	var head := UIKit.hbox(16)
	# No quadro largo o texto encosta no retrato, à esquerda: o cinturão do campeão fica do outro lado, e o escuro troca
	# de lado com ele.
	var champ := ArenaArt.profile(w, f) == ArenaArt.Scene.BELT and BeltStudio.available() and content_width() > 700.0
	ArenaArt.mount(head, ArenaArt.profile(w, f), 0.82, 0.66 if champ else -1.0, f)
	ArenaArt.shade(head, 0.72 if champ else 0.08, 0.20 if champ else 0.94)
	head.add_child(FightKit.cutout(w,f,166,false,1.08))
	var bio := UIKit.vbox(3)
	bio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bio.alignment = BoxContainer.ALIGNMENT_CENTER
	var place := UIKit.hbox(9)
	place.add_child(Flag.make(f.nation,32))
	place.add_child(_label((f.city if f.city != "" else DataDB.nation_name(f.nation)).to_upper(),19,GOLD,true))
	bio.add_child(place)
	bio.add_child(_label(f.display_name(),41,UIColors.D_TEXT,true))
	bio.add_child(_label(Matchmaker.division_short(f.division) + "   /   " + I18n.t("%d anos") % w.age_of(f),22,UIColors.D_MUTED,true))
	var form := UIKit.hbox(10)
	form.add_child(_label(FightKit.record_detail(f).split(" · ")[0], 25, GOLD, true))
	form.add_child(_form(w, f))
	bio.add_child(form)
	head.add_child(bio)
	c.add_child(head)
	var line := UIKit.hbox(10)
	line.add_child(UIKit.button(I18n.t("Ficha completa"),"InkButton",UIManager.push.bind("fighter",{"id":f.id})))
	line.add_child(UIKit.button(I18n.t("Seguindo") if w.is_followed(f) else I18n.t("Seguir"),"GhostButton",_follow.bind(f)))
	for ctrl: Control in line.get_children():
		ctrl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.shrink_button(ctrl as Button)
	c.add_child(line)
	var direct := bool(params.get("from_market", false))
	if direct:
		c.add_child(AthleteRoutes.card(w,f,refresh))
	# 3.36: o relatório do olheiro vem logo abaixo do nome: é o motivo de abrir a avaliação.
	if not f.retired:
		_report(c,w,f)
	if not direct:
		c.add_child(AthleteRoutes.card(w,f,refresh))
	var facts := UIKit.card("Card",5)
	if f.is_pro():
		facts.add_child(UIKit.kv(I18n.t("Vitórias"), FightKit.record_detail(f).get_slice(" · ", 1)))
	var formation := FighterGenerator.formation(f)
	if formation != Styles.describe(f):
		facts.add_child(UIKit.kv(I18n.t("Formação"), formation))
	if f.is_pro() and int(f.amateur.w) + int(f.amateur.l) > 0:
		facts.add_child(UIKit.kv(I18n.t("Amador"),"%d-%d" % [int(f.amateur.w),int(f.amateur.l)]))
	var team := w.team(f.team_id)
	facts.add_child(UIKit.kv(I18n.t("Academia"),team.name if team != null else I18n.t("Sem equipe")))
	facts.add_child(UIKit.kv(I18n.t("Base"),Styles.describe(f)))
	if not f.retired:
		var b := w.bout(f.bout_id)
		if b != null:
			var ev := w.event(b.event_id)
			if ev != null:
				facts.add_child(UIKit.kv(I18n.t("Próxima luta"),ev.name + "  ·  " + GameWorld.fight_date_text(b.week).trim_prefix("sáb, ")))
		if Promotions.on_roster(w,f):
			facts.add_child(UIKit.kv(Promotions.top_short(),Fmt.plural(maxi(0,int(f.promo.get("n",0))),"luta restante","lutas restantes"),GOLD))
		elif Leagues.signed(f):
			facts.add_child(UIKit.kv(I18n.t("Contrato"),Leagues.name_of(Leagues.org_of(f))))
		elif Rival.signed(f):
			facts.add_child(UIKit.kv(I18n.t("Contrato"),Rival.name(w)))
		elif Promotions.dwcs_eligible(w,f):
			facts.add_child(UIKit.kv("Contender Series",I18n.t("Elegível"),UIColors.D_GREEN))
		else:
			facts.add_child(UIKit.kv(I18n.t("Circuito"),Promotions.circuit_name(Promotions.circuit_of(f))))
	c.add_child(UIKit.card_panel(facts))
	c.add_child(MarketKit.card(w, f, true, false))
	if not f.retired:
		_contract(c,w,f)
	if not f.history.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Últimas lutas")))
		for i in range(f.history.size()-1,maxi(-1,f.history.size()-6),-1):
			var h: Dictionary = f.history[i]
			var color := UIColors.D_GREEN if h.res == "V" else (UIColors.D_RED if h.res == "D" else GOLD)
			var txt := "%s   ·   %s   /   %s" % [h.res,h.get("method",""),GameWorld.fight_date_text(int(h.week)).trim_prefix("sáb, ")]
			var rival := w.fighter(int(h.get("opp",-1)))
			if rival != null and rival != f:
				c.add_child(UIKit.menu_row("",rival.display_name(),h.get("event",""),_open.bind(rival.id),_label(txt,18,color)))
			else:
				c.add_child(UIKit.tap_row(UIKit.kv(h.get("opp_name",""),txt,color), ArchiveRoutes.from_history.bind(w, f, h)))


func _follow(f: Fighter) -> void:
	world().toggle_follow(f)
	GameManager.save_now()
	refresh()


func _report(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	c.add_child(UIKit.section_header(I18n.t("Avaliação do olheiro")))
	var job := Scouting.job_of(w,f)
	if not job.is_empty():
		c.add_child(UIKit.colored(I18n.t("Relatório em %s") % Fmt.plural(int(job.left),"semana","semanas"),UIColors.D_BLUE,"Body",true))
	ScoutDesk.report(c,w,f,_open_fighter)
	if not job.is_empty():
		return
	var reason := Scouting.block_reason(w,f)
	if reason == "":
		var when := Fmt.plural(Scouting.weeks_for(w,f),"semana","semanas")
		var price := Fmt.money(Scouting.cost_for(w,f))
		c.add_child(UIKit.button(I18n.t("Observar") + "  ·  " + when + "  /  " + price, "GhostButton",func():
			UIManager.confirm(I18n.t("Observar %s?") % f.short_name(),when + "   /   " + price,I18n.t("Confirmar"),_observe.bind(f))))
	elif not w.is_president() and Scouting.quality(w) <= 0:
		c.add_child(UIKit.menu_row("search",I18n.t("Contratar olheiro"),I18n.t("Ver candidatos"),_staff))
	elif not w.is_user_fighter(f) and f.known < Scouting.cap(w)-0.01:
		c.add_child(UIKit.label(reason,"Small",true))


func _open_fighter(id: int) -> void:
	UIManager.push("fighter",{"id":id})


func _observe(f: Fighter) -> void:
	_finish(Scouting.assign(world(),f),I18n.t("Observação iniciada."))


func _contract(c: VBoxContainer, w: GameWorld, f: Fighter) -> void:
	# A revisão de contratação agora é a mesma nas duas fichas. A dispensa
	# continua na gestão do atleta contratado, separada da agenda de lutas.
	if not w.is_president() or not w.plays_ufc() or not Promotions.on_roster(w,f):
		return
	var block := Promotions.dismiss_block(w,f)
	if block != "":
		c.add_child(UIKit.label(block,"Small",true))
		return
	footer().add_child(UIKit.button("Dispensar do UFC","DangerButton",func():
		var text := "O vínculo termina agora. O atleta precisará voltar a lutar fora do UFC antes de uma nova proposta."
		UIManager.confirm(f.display_name(),text,"Dispensar agora",_dismiss.bind(f))))


func _dismiss(f: Fighter) -> void:
	var w := world()
	if f != w.fighter(f.id):
		return
	var reason := Promotions.dismiss_block(w,f)
	if reason != "":
		UIManager.toast(reason,UIColors.RED)
		refresh()
		return
	var msg := Promotions.dismiss(w,f)
	var ok := not Promotions.on_roster(w,f)
	if ok:
		GameManager.save_now()
	UIManager.toast(msg,UIColors.GREEN if ok else UIColors.RED)
	refresh()


func _finish(err: String, text: String) -> void:
	if err.is_empty():
		GameManager.save_now()
		UIManager.toast(text,UIColors.GREEN)
	else:
		UIManager.toast(err,UIColors.RED)
	refresh()


func _staff() -> void:
	UIManager.push("market",{"tab":"staff"})


func _visits(w: GameWorld, c: VBoxContainer) -> void:
	var total := Scouting.slots_used(w)
	c.add_child(UIKit.section_header(I18n.t("Olheiros em campo") + "    %d / %d" % [total,Scouting.max_jobs(w)]))
	if Scouting.quality(w) <= 0:
		c.add_child(UIKit.menu_row("search",I18n.t("Contratar olheiro"),I18n.t("Ver candidatos"),_staff))
	for trip: Dictionary in Scouting.trips(w):
		c.add_child(UIKit.kv(trip.name,GameWorld.fight_date_text(int(trip.week)).trim_prefix("sáb, "),UIColors.D_GREEN))
	for task: Dictionary in Scouting.jobs(w):
		var f := w.fighter(int(task.id))
		if f != null:
			c.add_child(UIKit.menu_row("search",f.display_name(),Fmt.plural(int(task.left),"semana","semanas"),_open.bind(f.id)))
	var events := w.events.values().filter(func(ev: FightEvent) -> bool: return Scouting.visitable(w,ev))
	events.sort_custom(func(a: FightEvent,b: FightEvent) -> bool:
		if a.week == b.week:
			return a.tier > b.tier if a.tier != b.tier else a.id < b.id
		return a.week < b.week)
	if events.is_empty():
		c.add_child(UIKit.label(I18n.t("Nenhum card regional confirmado nas próximas semanas."),"Muted",true))
	var page := Progressive.new()
	c.add_child(page)
	page.start(scroll(),UIKit.vbox(10),events.size(),func(v: Container,i: int):
		var ev: FightEvent = events[i]
		if i == 0 or events[i-1].week != ev.week:
			v.add_child(UIKit.section_header(GameWorld.fight_date_text(ev.week, true, ev.weekday())))
		var cost := Fmt.money(Scouting.travel_cost(w,ev))
		var count := Fmt.plural(Card.bouts(w,ev).size(),"luta","lutas")
		var note := "%s  ·  %s" % [ev.city,count]
		v.add_child(UIKit.menu_row("",ev.name,note,_event.bind(ev),_label(cost,22,GOLD))), int(get_meta(&"scroll_y",0)))


func _event(ev: FightEvent) -> void:
	var w := world()
	var content_box := UIKit.vbox(12)
	content_box.add_child(UIKit.section_header(ev.name))
	content_box.add_child(UIKit.label(ev.city + "  ·  " + GameWorld.fight_date_text(ev.week, true, ev.weekday()),"Body",true))
	var bouts := Card.bouts(w,ev)
	bouts.reverse()
	for b: Bout in bouts:
		var a := w.fighter(b.a)
		var opponent := w.fighter(b.b)
		if a == null or opponent == null:
			continue
		var h := UIKit.hbox(8)
		h.add_child(FightKit.cutout(w,a,62))
		h.add_child(_label(a.short_name(),21,UIColors.D_TEXT,true))
		h.add_child(_label("VS",18,UIColors.D_RED))
		var name_b := _label(opponent.short_name(),21,UIColors.D_TEXT,true)
		name_b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(name_b)
		h.add_child(FightKit.cutout(w,opponent,62,true))
		content_box.add_child(h)
	var block := Scouting.visit_block(w,ev)
	if block == "":
		var price := Fmt.money(Scouting.travel_cost(w,ev))
		content_box.add_child(UIKit.button(I18n.t("Enviar olheiro") + "   /   " + price,"PrimaryButton",func():
			UIManager.close_modal()
			_finish(Scouting.visit(world(),ev),I18n.t("Viagem confirmada."))))
	else:
		content_box.add_child(UIKit.colored(block,GOLD,"Body",true))
	content_box.add_child(UIKit.button(I18n.t("Ver evento"),"GhostButton",func():
		UIManager.close_modal()
		UIManager.push("event",{"id":ev.id})))
	UIManager.show_modal(content_box,true)
