extends RefCounted
## Componentes compartilhados pelo diretório, página da liga e card.
const Circuit := preload("res://scripts/systems/circuit.gd")
const Guide := preload("res://scripts/ui/components/competition_guide.gd")
const Cover := preload("res://scripts/ui/components/competition_cover.gd")
const Index := preload("res://scripts/ui/components/league_index.gd")
const Pack := preload("res://scripts/ui/brand/org_package.gd")
const Media := preload("res://scripts/ui/components/combate_media.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Reel := preload("res://scripts/systems/fight_reel.gd")
const PrintMark := preload("res://scripts/ui/studio/print_mark.gd")


static func columns(parent: VBoxContainer, wide: bool, ratio := 1.4) -> Array[VBoxContainer]:
	if not wide:
		return [parent,parent]
	var row := UIKit.hbox(22)
	var a := UIKit.vbox(12)
	var b := UIKit.vbox(12)
	for col in [a,b]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
	a.size_flags_stretch_ratio = ratio
	parent.add_child(row)
	return [a,b]


static func panel(child: Control, pack: Dictionary, inset := 12, cb := Callable(), title := "") -> PanelContainer:
	var p: PanelContainer
	if cb.is_valid():
		p = Index.link(child,cb,title,false)
	else:
		p = PanelContainer.new()
		p.add_child(child)
	var sb := StyleBoxFlat.new()
	sb.set_content_margin_all(inset)
	sb.bg_color = pack.panel
	sb.border_color = pack.stripe
	match pack.shape:
		"rail","cut":
			sb.border_width_left = 6
		"notch","double":
			sb.border_width_left = 4
			sb.border_width_right = 4
		"frame":
			sb.set_border_width_all(2)
		"split":
			sb.border_width_top = 4
		_:
			sb.border_width_bottom = 4
	p.add_theme_stylebox_override(&"panel",sb)
	return p


static func emblem(p: Dictionary, px: int) -> TextureRect:
	var logo := TextureRect.new()
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(px * 1.62,px)
	logo.texture = OrgLook.mark(p,px*2,true)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return logo


static func mast(p: Dictionary, cb: Callable, caption: String, extra := "") -> PanelContainer:
	var line := UIKit.hbox(12)
	line.add_child(emblem(p,48))
	var words := UIKit.vbox(0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nameplate := Index.line(String(p.name).to_upper(),23 if String(p.name).length()>=17 else 27,Color.WHITE,"headline")
	nameplate.add_theme_font_override(&"font",OrgLook.title_font(p))
	words.add_child(nameplate)
	words.add_child(Index.line(caption.to_upper(),18,p.highlight))
	line.add_child(words)
	if not extra.is_empty():
		var detail := Index.line(extra.to_upper(),22,p.highlight,"headline")
		detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(detail)
	var engraving := PrintMark.new()
	engraving.custom_minimum_size.x = 64
	engraving.paper = p.panel
	engraving.foil = p.highlight
	engraving.pattern = p.motif
	engraving.sides = p.sides
	line.add_child(engraving)
	return panel(line,p,10,cb,String(p.name))


static func style_tabs(tabs: Control, p: Dictionary) -> void:
	var plate := StyleBoxFlat.new()
	plate.bg_color = p.panel
	plate.border_color = Pack.legible(p.stripe,p.panel,3.0)
	plate.border_width_bottom = 5
	plate.content_margin_left = 10
	plate.content_margin_right = 10
	for b: Button in tabs.find_children("*","Button",true,false):
		for state: String in ["pressed","hover_pressed"]:
			b.add_theme_stylebox_override(state,plate)
			b.add_theme_color_override("font_"+state+"_color",p.highlight)


static func organization(w: GameWorld, guide: Guide, route: String) -> Control:
	var idn: Dictionary = guide.houses[route]
	var p := Pack.of(OrgLook.of(idn))
	var calendar := guide.schedule(idn,w.week)
	var lead: FightEvent = calendar.lead
	var line := String(p.channel)
	if lead:
		line = GameWorld.week_short(lead.week) + "    /    " + lead.city
	elif not calendar.past.is_empty():
		line = I18n.t("Última noite") + "    /    " + GameWorld.week_short(calendar.past[0].week)
	elif not String(guide.nations[route]).is_empty():
		line = DataDB.nation_name(guide.nations[route])
	if guide.groups[route] == "past":
		line += "    /    " + I18n.t("Histórica")
	var block := UIKit.hbox(13)
	block.add_child(emblem(p,58))
	var names := UIKit.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(Index.line(String(p.name).to_upper(),25,Color.WHITE,"headline"))
	names.add_child(Index.line(line,19,p.highlight))
	block.add_child(names)
	var tile := panel(block,p,14,UIManager.push.bind("competicao",{"series":route}),String(p.name))
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return tile


static func showpiece(w: GameWorld, p: Dictionary, ev: FightEvent, wide: bool, cb: Callable, caption: String) -> Control:
	var image := Cover.new().setup(w,p,ev,360 if wide else 346)
	var stack := UIKit.vbox(0)
	stack.add_child(image)
	var bar := UIKit.hbox(15)
	bar.add_child(Index.line(String(p.channel).to_upper(),20,p.highlight,"headline"))
	var text := Index.line(caption.to_upper()+"   ›",22,Color.WHITE,"headline")
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(text)
	stack.add_child(UIKit.margin(bar,17,7,17,8))
	return panel(stack,p,0,cb,caption)


static func match_line(w: GameWorld, b: Bout) -> String:
	if not b:
		return ""
	var a := w.fighter(b.a)
	var f := w.fighter(b.b)
	if not a or not f:
		return ""
	return "%s vs %s" % [a.short_name(), f.short_name()]


static func event_link(w: GameWorld, ev: FightEvent, mark := false) -> Control:
	var b := Guide.main(w,ev)
	var line := match_line(w,b)
	var title := RealOrgs.title_of(w,ev,false)
	var accent := Pack.legible(OrgLook.of_event(w,ev).stripe,UIColors.BG)
	var row := UIKit.hbox(12)
	if mark:
		var p := Pack.of(OrgLook.of_event(w,ev))
		var flag := panel(emblem(p,36),p,8)
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(flag)
	elif b:
		row.add_child(Index.pair(w,b,54))
	var text := UIKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.add_child(Index.line((GameWorld.week_short(ev.week)+"   /   "+title).to_upper(),18,accent,"headline"))
	text.add_child(Index.line((ev.city if line.is_empty() else line).to_upper(),27,UIColors.TEXT,"headline"))
	if not line.is_empty():
		var sub := Circuit.result_line(w,b) if ev.done and b.status == "feita" else Matchmaker.division_name(b.division)
		text.add_child(Index.line(ev.city+"    /    "+sub,18,UIColors.MUTED))
	row.add_child(text)
	return Index.link(UIKit.margin(row,0,8,0,10),UIManager.push.bind("event",{"id":ev.id}),title)


static func event_list(w: GameWorld, c: VBoxContainer, next: Array, past: Array, wide: bool, limit: int, more: Callable) -> void:
	var pair := columns(c,wide and not next.is_empty() and not past.is_empty(),1.0)
	if next.is_empty() and past.is_empty():
		c.add_child(UIKit.state_block("empty",I18n.t("Sem eventos marcados")))
	for i in 2:
		var rows := next if i==0 else past
		if rows.is_empty():
			continue
		pair[i].add_child(UIKit.section_header(I18n.t("Próximos eventos" if i==0 else "Resultados")))
		for ev: FightEvent in rows.slice(0,limit):
			pair[i].add_child(event_link(w,ev))
	if maxi(next.size(),past.size()) > limit:
		c.add_child(UIKit.button(I18n.t("Ver mais eventos"),"GhostButton",more))


## Abrir uma categoria leva à própria chave, sem simular nenhuma luta.
static func bracket(w: GameWorld, c: VBoxContainer, p: Dictionary, go: Callable) -> void:
	var season: Dictionary = w.leagues.get("vfl",{}).get("season",{})
	var divisions: Dictionary = season.get("b",{})
	var year := int(season.get("y",w.year()))
	var block := UIKit.vbox(8)
	var heading := I18n.t("Temporada %d") % year
	block.add_child(Index.line(heading.to_upper(),23,p.highlight,"headline"))
	block.add_child(Index.line(Fmt.money(Leagues.prize(w)),48,Color.WHITE,"headline"))
	block.add_child(Index.line(I18n.t("Prêmio pelo título").to_upper()+"    /    "+I18n.t("Ver chave").to_upper()+"   ›",18,p.highlight))
	c.add_child(panel(block,p,15,go.bind("home"),heading))
	for div: String in divisions:
		var tree: Dictionary = divisions[div]
		var medalist := w.fighter(int(tree.get("ch",-1)))
		var line := medalist.short_name() if medalist else I18n.t("%d na disputa") % Leagues._alive(tree).size()
		var label := Matchmaker.division_title(div)
		var cb := UIManager.push.bind("competicao",{"series":Leagues.short_of("vfl"),"div":div})
		c.add_child(Index.link(UIKit.margin(UIKit.kv(label,line+"    ›"),0,15,0,15),cb,label))


static func cover_page(w: GameWorld, c: VBoxContainer, p: Dictionary, schedule: Dictionary, wide: bool, go: Callable) -> void:
	var next: Array = schedule.next
	var past: Array = schedule.past
	var lead: FightEvent = schedule.lead
	for night: FightEvent in next:
		if Guide.main(w,night):
			lead = night
			break
	if not lead and not past.is_empty():
		lead = past.front()
	var cols := columns(c,wide)
	var primary := cols[0]
	var side := cols[1]
	var cb := UIManager.push.bind("event",{"id":lead.id}) if lead else go.bind("info")
	primary.add_child(showpiece(w,p,lead,wide,cb,I18n.t("Conhecer a liga" if not lead else ("Ver resultado" if lead.done else "Ver card"))))
	var related := []
	if lead:
		for b: Bout in Card.bouts(w,lead):
			if b.status in ["marcada","feita"] and not match_line(w,b).is_empty():
				related.push_front(b)
	var league := String(p.ident.get("league",""))
	if league == "vfl":
		bracket(w,side,p,go)
	var agenda := UIKit.vbox(8)
	var rest := (next + past).filter(func(e: FightEvent):return e != lead)
	if not rest.is_empty():
		agenda.add_child(UIKit.section_header(I18n.t("Agenda da liga"),I18n.t("Ver tudo"),go.bind("agenda")))
		for ev: FightEvent in rest.slice(0,3):
			agenda.add_child(event_link(w,ev))
	# A casa de cinturões abre com os campeões. A de torneio prioriza a chave.
	if league != "zen":
		side.add_child(agenda)
	if not related.is_empty():
		primary.add_child(UIKit.section_header(I18n.t("Lutas do card"),I18n.t("Ver card"),cb))
		for b: Bout in related.slice(0,4):
			var label := Matchmaker.division_name(b.division)
			if Watch.title(b):
				label += "   /   " + I18n.t("Cinturão")
			var opens := UIManager.push.bind("event",{"id":lead.id,"bout":b.id})
			if lead.done and Reel.playable(w,b):
				label += "   /   "+I18n.t("Replay")
				opens = UIManager.push.bind("replay",{"bout":b.id})
			primary.add_child(UIKit.menu_row("",match_line(w,b),label,opens,Index.pair(w,b,58)))
	var champs := []
	for d: Dictionary in DataDB.divisions():
		var f := Watch.champion(w,p.ident,d.id)
		if f and not f.retired:
			champs.append(FightKit.fighter_row(w,f,UIManager.push.bind("fighter",{"id":f.id}),Matchmaker.division_name(d.id)+"   /   "+f.record_text()))
		if champs.size() == 3:
			break
	if not champs.is_empty():
		side.add_child(UIKit.section_header(I18n.t("Campeões"),I18n.t("Ver todos"),go.bind("titles")))
		side.add_child(UIKit.menu_group(champs))
	if league == "zen":
		side.add_child(agenda)
	if not lead:
		var pool := Watch.pool(w,Promotions.series_route(p.ident),p.ident)
		if not pool.list.is_empty():
			primary.add_child(UIKit.section_header(I18n.t("Atletas em alta"),I18n.t("Radar"),go.bind("radar")))
			for f: Fighter in pool.list.slice(0,4):
				primary.add_child(FightKit.fighter_row(w,f,UIManager.push.bind("fighter",{"id":f.id}),Matchmaker.division_name(f.division)+"   /   "+f.record_text()))
		else:
			primary.add_child(UIKit.menu_row("clock",I18n.t("Sem eventos marcados"),I18n.t("Acompanhar no Radar"),go.bind("radar")))
	if lead:
		var rules := Promotions.rules(w,lead)
		var details := UIKit.vbox(5)
		details.add_child(UIKit.section_header(I18n.t("Regulamento"), I18n.t("Detalhes"),go.bind("info")))
		for line: String in Promotions.rules_lines(rules):
			details.add_child(UIKit.label(line,"Small",true))
		side.add_child(details)
	if not past.is_empty():
		var summary := Guide.form(w,past,52,"")
		if not summary.bouts.is_empty():
			primary.add_child(UIKit.menu_row("chart",I18n.t("Últimas 52 semanas"),I18n.t("%d lutas e %d disputas de título") % [summary.bouts.size(),summary.titles],go.bind("forma")))


static func form(w: GameWorld, c: VBoxContainer, p: Dictionary, report: Dictionary, wide: bool) -> void:
	var total: int = report.bouts.size()
	if total == 0:
		c.add_child(UIKit.state_block("empty",I18n.t("Sem resultados neste período"),I18n.t("Escolha outro período ou categoria para consultar as súmulas.")))
		return
	var cols := columns(c,wide,1.04)
	var line := UIKit.hbox(4)
	for pair: Array in [[report.nights,"Eventos"],[total,"Lutas"],[report.titles,"Cinturões"],[report.leaders.size(),"Atletas"]]:
		var unit := UIKit.vbox(0)
		unit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var number := Index.line(str(pair[0]),41,p.highlight,"headline")
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unit.add_child(number)
		var key := Index.line(I18n.t(pair[1]).to_upper(),19,Color.WHITE,"headline")
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		unit.add_child(key)
		line.add_child(unit)
	cols[0].add_child(panel(line,p,14))
	cols[0].add_child(UIKit.section_header(I18n.t("Como terminam as lutas")))
	for it: Array in [["KO","Nocaute ou nocaute técnico"],["FIN","Finalização"],["DEC","Decisão"],["other","Outros desfechos"]]:
		var ids: Array = report.methods[it[0]]
		var n := ids.size()
		if it[0] == "other" and n == 0:
			continue
		var fraction := float(n)/total
		var group := UIKit.vbox(5)
		var share := "%d    /    %d%%" % [n,roundi(100*fraction)]
		if n > 0:
			share += "    ›"
		group.add_child(UIKit.kv(I18n.t(it[1]),share))
		var track := ColorRect.new()
		track.color = UIColors.LINE
		track.custom_minimum_size.y = 7
		var bar := ColorRect.new()
		bar.color = Pack.legible(p.stripe,UIColors.BG,3.0)
		bar.anchor_right = fraction
		bar.anchor_bottom = 1.0
		track.add_child(bar)
		if report.benchmark > 0:
			var historic := float(report.previous[it[0]])/float(report.benchmark)
			var mark := ColorRect.new()
			mark.color = UIColors.TEXT
			mark.anchor_left = historic
			mark.anchor_right = historic
			mark.anchor_bottom = 1.0
			mark.offset_left = -2
			mark.offset_right = 2
			mark.offset_top = -4
			mark.offset_bottom = 4
			track.add_child(mark)
		group.add_child(track)
		var block := UIKit.margin(group,0,12,0,15)
		if n > 0:
			var target := UIManager.push.bind("competicao",{"series":Promotions.series_route(p.ident),"tab":"results","bouts":ids,"method":it[1]})
			cols[0].add_child(Index.link(block,target,I18n.t(it[1]),false))
		else:
			cols[0].add_child(block)
	if report.benchmark > 0:
		cols[0].add_child(UIKit.colored(I18n.t("A marca vertical indica a proporção nas %d semanas anteriores (%d lutas).") % [report.weeks,report.benchmark],UIColors.MUTED,"Small",true))
	cols[0].add_child(UIKit.colored(I18n.t("Somente lutas concluídas com súmula disponível na carreira."),UIColors.MUTED,"Small",true))
	cols[1].add_child(UIKit.section_header(I18n.t("Mais vitórias no período")))
	var rows := []
	for leader: Dictionary in report.leaders.slice(0,10):
		if leader.wins == 0: break
		var f := w.fighter(leader.id)
		var label := I18n.t("%d vitórias em %d lutas") % [leader.wins,leader.appearances]
		if leader.wins == 1:
			label = I18n.t("1 vitória em %d lutas") % leader.appearances if leader.appearances > 1 else I18n.t("1 vitória em 1 luta")
		rows.append(FightKit.fighter_row(w,f,UIManager.push.bind("fighter",{"id":f.id}),label+"   /   "+Matchmaker.division_short(f.division)))
	if not rows.is_empty():
		cols[1].add_child(UIKit.menu_group(rows))


static func broadcasts(w: GameWorld, c: VBoxContainer, report: Dictionary, wide: bool, selected: int, choose: Callable, limit: int, more: Callable) -> void:
	var clips: Array = report.clips
	if clips.is_empty():
		c.add_child(UIKit.state_block("empty",I18n.t("Sem lances gravados nesta seleção"),I18n.t("O arquivo recebe as gravações da liga depois dos eventos.")))
		return
	var cols := columns(c,wide,1.22)
	var id: int = selected if clips.has(selected) else clips.front()
	var player := Media.feature(w,id)
	if player != null:
		cols[0].add_child(player)
	cols[0].add_child(UIKit.button(I18n.t("Rever a luta"),"InkButton",UIManager.push.bind("replay",{"bout":id}),"play"))
	cols[1].add_child(UIKit.section_header(I18n.t("Lances de arquivo")))
	for bid: int in clips.slice(0,limit):
		var b := w.bout(bid)
		var ev := w.event(b.event_id)
		var line := GameWorld.week_short(ev.week)+"   /   "+RealOrgs.title_of(w,ev,false)
		cols[1].add_child(UIKit.menu_row("play" if bid==id else "",match_line(w,b),line,choose.bind(bid),Index.pair(w,b,52)))

	if clips.size() > limit:
		cols[1].add_child(UIKit.button(I18n.t("Ver mais lances"),"GhostButton",more))


static func results(w: GameWorld, c: VBoxContainer, selection: Dictionary, limit: int, more: Callable) -> void:
	var ids: Array = selection.get("bouts",[])
	c.add_child(UIKit.section_header(I18n.t(selection.get("method","Resultados"))))
	for id: int in ids.slice(0,limit):
		var b := w.bout(id)
		if not b or b.status != "feita" or not w.event(b.event_id):
			continue
		var cb := UIManager.push.bind("event",{"id":b.event_id,"bout":id})
		var label := match_line(w,b)
		var note := GameWorld.week_short(w.event(b.event_id).week) + "    /    " + Circuit.result_line(w,b)
		if Reel.playable(w,b):
			cb = UIManager.push.bind("replay",{"bout":id})
			note += "    /    " + I18n.t("Replay")
		if label.is_empty():
			label = RealOrgs.title_of(w,w.event(b.event_id))
			c.add_child(UIKit.menu_row("",label,note,cb))
		else:
			c.add_child(UIKit.menu_row("",label,note,cb,Index.pair(w,b,56)))
	if ids.size()>limit:
		c.add_child(UIKit.button(I18n.t("Ver mais resultados"),"GhostButton",more))
