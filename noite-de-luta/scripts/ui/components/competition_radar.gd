extends RefCounted
## A consulta é gratuita. O clube só paga ao confirmar uma viagem ou missão.
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Routes := preload("res://scripts/ui/components/athlete_routes_kit.gd")
const Package := preload("res://scripts/ui/brand/org_package.gd")


static func _modes() -> Dictionary:
	return {"off":I18n.t("Sem avisos"), "cards":I18n.t("Todos os cards"),
		"belts":I18n.t("Disputas de título"), "targets":I18n.t("Só meus alvos")}


static func favorites(c: VBoxContainer, w: GameWorld) -> void:
	if Watch.watches(w).is_empty():
		return
	c.add_child(UIKit.section_header(I18n.t("Meu radar")))
	for series: String in Watch.watches(w):
		var cfg := Watch.settings(w,series)
		var line := String(_modes()[cfg.mode])
		if cfg.get("div","") != "":
			line += "  •  " + Matchmaker.division_name(cfg.div)
		line += "  •  " + Fmt.plural(Watch.targets(w,series).size(),"alvo","alvos")
		c.add_child(UIKit.menu_row("bell",series,line,UIManager.push.bind("competicao",{"series":series,"tab":"radar"})))


static func draw(c: VBoxContainer, w: GameWorld, series: String, ident: Dictionary, refresh: Callable) -> void:
	var host := UIKit.vbox(14)
	host.name = "Radar"
	c.add_child(host)
	var cfg := Watch.settings(w,series)
	var state := {"div":cfg.get("div",""),"group":"hot","id":-1,"start":0}
	_render(host,w,series,ident,state,refresh)


static func _render(c: VBoxContainer, w: GameWorld, series: String, ident: Dictionary, state: Dictionary, refresh: Callable) -> void:
	UIKit.clear(c)
	var again := _render.bind(c,w,series,ident,state,refresh)
	var scope := Watch.pool(w,series,ident)
	var pins := Watch.targets(w,series)
	var mode := String(Watch.settings(w,series).get("mode","off"))
	var options := []
	for k: String in _modes():
		options.append([k,_modes()[k]])
	var divisions := [["",I18n.t("Todas as categorias")]]
	for div: String in scope.divisions:
		divisions.append([div, Matchmaker.division_name(div)])
	var row := UIKit.hbox(8)
	c.add_child(row)
	row.add_child(PickSheet.button(_modes()[mode],func():
		PickSheet.open(I18n.t("Avisos pelo correio"), options, mode, func(k: String):
			Watch.configure(w,series,k,state.div)
			GameManager.save_now()
			again.call()
		),mode != "off","Avisos"))
	row.add_child(PickSheet.button(Matchmaker.division_name(state.div) if state.div != "" else I18n.t("Todas as categorias"),func():
		PickSheet.open(I18n.t("Categoria"), divisions, state.div, func(k: String):
			state.div = k
			state.start = 0
			state.id = -1
			if mode != "off":
				Watch.configure(w,series,mode,k)
				GameManager.save_now()
			again.call()
		),state.div != "","Categoria"))
	var book := w.is_president() and not w.plays_ufc()
	var tabs := [["hot","Em alta"],["young","Até 25"],["offer","Escalar" if book else "Negociar"],["pins",I18n.t("Alvos (%d)") % pins.size()]]
	c.add_child(UIKit.segment(tabs,state.group,func(k: String):
		state.group = k
		state.start = 0
		state.id = -1
		again.call()))
	var candidates := []
	var focus: Fighter
	for f: Fighter in scope.list:
		if state.div != "" and f.division != state.div:
			continue
		if state.group == "pins" and not pins.has(str(f.id)):
			continue
		if f.retired and state.group != "pins":
			continue
		if state.group == "young" and w.age_of(f) > 25:
			continue
		if state.group == "offer" and not Watch.available(w,f):
			continue
		candidates.append(f)
		if f.id == state.id or (focus == null and pins.has(str(f.id))):
			focus = f
	if candidates.is_empty():
		var msg := "Mude a categoria ou consulte os próximos cards desta organização."
		if state.group == "pins":
			msg = "Toque em Marcar alvo para receber notícias das lutas e de oportunidades de contrato."
		elif state.group == "offer":
			msg = "Acompanhe os alvos para saber quando estiverem disponíveis para negociar."
			if book:
				msg = "Nenhum nome disponível no elenco do seu campeonato e sem combate marcado."
		c.add_child(UIKit.state_block("empty","Nenhum atleta neste filtro",msg))
		return
	if not focus:
		focus = candidates.front()
	state.id = focus.id
	var split := BoxContainer.new()
	split.vertical = true
	split.add_theme_constant_override(&"separation",18)
	split.resized.connect(func(): split.vertical = split.size.x < 875)
	c.add_child(split)
	var detail := UIKit.vbox(12)
	var list := UIKit.vbox(8)
	for col in [detail,list]:
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_child(col)
	var accent := Package.legible(ident.get("c1",UIColors.INK_ACCENT),UIColors.INK)
	var pinned := pins.has(str(focus.id))
	_comparison(detail,w,ident,focus,accent,pins.get(str(focus.id),{}))
	var actions := UIKit.hbox(8)
	detail.add_child(actions)
	var pin := UIKit.button("Remover alvo" if pinned else "Marcar alvo","GhostButton" if pinned else "PrimaryButton",func():
		Watch.toggle_target(w,series,focus)
		GameManager.save_now()
		again.call())
	pin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(pin)
	var file := UIKit.button("Ver ficha","GhostButton",UIManager.push.bind("talentos",{"id":focus.id}))
	file.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(file)
	detail.add_child(Routes.card(w,focus,refresh))
	_observe(detail,w,focus,scope.trips,again)
	list.add_child(UIKit.section_header(I18n.t("Atletas") + "   /   %d"%candidates.size()))
	var hint := "Por fase, vitórias por interrupção e popularidade. Inclui elenco e participantes de cards nos últimos 12 meses e na agenda."
	if mode == "off":
		hint = "Escolha quais lutas acompanhar no correio. Marcar o primeiro alvo ativa avisos das lutas dele e da abertura de negociação."
	elif mode == "targets":
		hint = "O correio avisa quando o alvo luta aqui ou fica disponível para negociar. Inclua outros cards no filtro de avisos."
	list.add_child(UIKit.label(hint,"Small",true))
	var start := clampi(state.start,0,((candidates.size()-1)/8)*8)
	for f: Fighter in candidates.slice(start,start+8):
		var line := "%s  •  %s  •  %s" % [f.record_text(),Matchmaker.division_name(f.division),f.style_label()]
		var tag := I18n.t("Alvo") if pins.has(str(f.id)) else ""
		list.add_child(FightKit.fighter_row(w,f,func():
			state.id = f.id
			again.call()
			var scroll := c.get_parent() as Control
			while scroll and not scroll is ScrollContainer:
				scroll = scroll.get_parent() as Control
			if scroll:
				(scroll as ScrollContainer).ensure_control_visible.call_deferred(c.get_child(0))
			,line,Color.TRANSPARENT,Fmt.plural(w.age_of(f),"ano","anos"),null,tag,UIColors.GOLD))
	if candidates.size() > 8:
		var nav := UIKit.hbox()
		list.add_child(nav)
		for step in [-8,8]:
			var btn := UIKit.button("Anterior" if step < 0 else "Próxima","GhostButton",func():
				state.start = start + step
				again.call())
			btn.disabled = start + step < 0 or start + step >= candidates.size()
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nav.add_child(btn)


static func _person(w: GameWorld, f: Fighter, caption: String, accent: Color) -> VBoxContainer:
	var v := UIKit.vbox(5)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(UIKit.kicker(caption,accent))
	var face := FightKit.portrait(w,f,142)
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(face)
	v.add_child(UIKit.fit_font(UIKit.colored(f.display_name(),UIColors.ON_INK,"H3"),16))
	v.add_child(UIKit.colored(f.record_text()+"  •  "+f.style_label(),UIColors.ON_INK_MUTED,"Small",true))
	return v


static func _comparison(c: VBoxContainer,w: GameWorld,ident: Dictionary,f: Fighter,accent: Color,mark: Dictionary) -> void:
	var champ := Watch.champion(w,ident,f.division)
	var title := "Campeã da liga" if f.sex == "f" else "Campeão da liga"
	if not champ:
		champ = w.fighter(int(w.champions.get(f.division,-1)))
		title = "Campeã mundial" if f.sex == "f" else "Campeão mundial"
	var compare := champ != null and not champ.retired and champ != f
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		var r := UIKit.hbox(14)
		v.add_child(r)
		r.add_child(_person(w,f,Matchmaker.division_name(f.division),accent))
		if compare:
			r.add_child(_person(w,champ,I18n.t(title),UIColors.GOLD))
		if not mark.is_empty():
			v.add_child(UIKit.colored(I18n.t("Cartel em %s ao entrar no radar • %s") % [GameWorld.week_short(int(mark.wk)),mark.record],UIColors.ON_INK_MUTED,"Small",true))
	))
	if compare:
		c.add_child(UIKit.versus_row(I18n.t("Envergadura"),"%d cm"%f.reach_cm,"%d cm"%champ.reach_cm,f.reach_cm,champ.reach_cm))
		var ka := int(f.record.ko_w)+int(f.record.sub_w)
		var kb := int(champ.record.ko_w)+int(champ.record.sub_w)
		c.add_child(UIKit.versus_row(I18n.t("Vitórias • KO e sub."),str(ka),str(kb),ka,kb))


static func _observe(c: VBoxContainer, w: GameWorld, f: Fighter, trips: Array, again: Callable) -> void:
	c.add_child(UIKit.section_header(I18n.t("Olheiro")))
	if Scouting.quality(w) <= 0.0:
		c.add_child(UIKit.button("Contratar olheiro","GhostButton",UIManager.push.bind("market",{"tab":"staff"})))
		return
	var why := Scouting.block_reason(w,f)
	if why == "":
		var label := I18n.t("Observar por %s") % Fmt.plural(Scouting.weeks_for(w,f),"semana","semanas")
		c.add_child(UIKit.button(label+"  •  "+Fmt.money(Scouting.cost_for(w,f)),"GhostButton",_send.bind(w,f,null,again)))
	else:
		var job := Scouting.job_of(w,f)
		if not job.is_empty():
			why = I18n.t("Relatório em %s") % Fmt.plural(int(job.left),"semana","semanas")
		c.add_child(UIKit.label(why,"Body",true))
	for ev: FightEvent in trips:
		if Scouting.visit_block(w,ev).is_empty():
			var label := I18n.t("Visitar card de %s") % GameWorld.week_short(ev.week)
			c.add_child(UIKit.button(label+"  •  "+Fmt.money(Scouting.travel_cost(w,ev)),"GhostButton",_send.bind(w,f,ev,again)))
			break


static func _send(w: GameWorld,f: Fighter,ev: FightEvent,again: Callable) -> void:
	var cost := Scouting.travel_cost(w,ev) if ev else Scouting.cost_for(w,f)
	var label := RealOrgs.title_of(w,ev) if ev else f.display_name()
	UIManager.confirm(I18n.t("Enviar olheiro"),label+"  •  "+Fmt.money(cost),I18n.t("Confirmar viagem"),func():
		if GameManager.world != w or w.fighter(f.id) != f or (ev and w.event(ev.id) != ev):
			return
		var error := Scouting.visit(w,ev) if ev else Scouting.assign(w,f)
		if error == "":
			GameManager.save_now()
			UIManager.toast(I18n.t("Olheiro enviado"),UIColors.GREEN)
		else:
			UIManager.toast(error)
		if again.is_valid():
			again.call())
