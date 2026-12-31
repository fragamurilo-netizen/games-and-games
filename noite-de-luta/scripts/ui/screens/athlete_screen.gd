extends BaseScreen
const OfferPreview := preload("res://scripts/ui/components/offer_preview.gd")

## Cinco áreas da carreira individual. A navegação, a simulação, a pesagem e
## o motor de luta são os mesmos usados nas demais carreiras.
const Corner := preload("res://scripts/systems/athlete_corner.gd")
const Program := preload("res://scripts/systems/athlete_program.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Profile := preload("res://scripts/ui/components/athlete_panel.gd")
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const Art := preload("res://scripts/ui/components/menu_art.gd")
const TITLES := {"hub":"Meu camp", "athlete_train":"Treino", "athlete_offers":"Propostas",
	"inbox":"Propostas", "rankings":"Ranking", "athlete_history":"Trajetória", "fighter":"Adversário"}
var _w: GameWorld
var _f: Fighter
var _bout: Bout
var _rank_tab := "div"
var _history_tab := "fights"
var _turning := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	if p.get("div","") == "p4p":
		_rank_tab = "p4p"
	screen_title = TITLES.get(screen_name, "Modo Atleta")
	max_content_width = 1500
	intro_enabled = false


func refresh() -> void:
	_w = world()
	if _w == null:
		return
	var c := reset()
	_f = Mode.selected(_w)
	if _f == null:
		c.add_child(UIKit.state_block("empty", "Atleta indisponível"))
		return
	_bout = Camp.bout_of(_w, _f)
	screen_subtitle = GameWorld.week_text(_w.week)
	UIManager.refresh_chrome()
	var columns := Desk.split(c, 0.96)
	var left: VBoxContainer = columns[0]
	var right: VBoxContainer = columns[1]
	match screen_name:
		"athlete_train":
			_training(left,right)
		"rankings":
			_ranking(left,right)
		"athlete_offers","inbox":
			_offers(left,right)
		"athlete_history":
			_history(left,right)
		"fighter":
			var opponent := _w.fighter(int(params.get("id",-1)))
			if opponent == null or opponent == _f:
				_history(left,right)
			else:
				_rival(left,opponent)
				right.add_child(FightKit.attr_card(_f,opponent))
			return
		_:
			_home(left,right)
	if screen_name in ["hub","athlete_train","athlete_offers","inbox"]:
		_actions()


func _save() -> void:
	GameManager.save_now()
	refresh()


func editor_back() -> bool:
	if screen_name != "hub" or UIManager.stack.size() > 1:
		return false
	_exit_to_menu()
	return true


func _exit_to_menu() -> void:
	UIManager.confirm("Salvar e sair?", "Sua carreira com %s fica guardada no espaço %d." % [_f.display_name(), GameManager.slot], "Salvar e sair", func():
		GameManager.close_career()
		UIManager.goto("menu"))


func _actions() -> void:
	var row := UIKit.hbox(14)
	footer().add_child(row)
	if screen_name == "hub":
		row.add_child(UIKit.button("Salvar e sair","GhostButton",_exit_to_menu,"save"))
	else:
		row.add_child(UIKit.button("Início","GhostButton", UIManager.switch_area.bind("hub"),"home"))
	var button: Button
	if _f.retired:
		button = UIKit.button("Ver trajetória","PrimaryButton",UIManager.switch_area.bind("athlete_history"))
	elif _bout != null and _bout.week == _w.week:
		button = UIKit.button("Plano de luta","PrimaryButton",_fight,"glove")
	else:
		button = UIKit.button("Avançar semana","PrimaryButton",_advance,"play")
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)


func _fight() -> void:
	if _bout != null and _bout.week == _w.week and _bout.status == "marcada":
		GameManager.flush()
		UIManager.push("fight_plan",{"bout":_bout.id})


func _advance() -> void:
	if _turning or GameManager.turning or _f.retired:
		return
	if FullCareer.locked(_w):
		UIManager.push("full_career")
		return
	if not Career.pending_user_bouts(_w).is_empty():
		_fight()
		return
	for d: Dictionary in Decisions.of_fighter(_w,_f.id):
		if int(d.due) == _w.week:
			UIManager.confirm("Decisão vence hoje", "%s\nSe avançar, a escolha será “%s”." % [d.t,Decisions.default_label(d)], "Avançar", _next_week)
			return
	for o: Dictionary in Mode.offers(_w,_f):
		if int(o.expires) == _w.week:
			UIManager.confirm("Proposta vence hoje", "Ao avançar a semana você perde a proposta. Confira os termos em Propostas.", "Avançar", _next_week)
			return
	await _next_week()


func _next_week() -> void:
	if _turning or GameManager.turning or not Career.pending_user_bouts(_w).is_empty():
		return
	_turning = true
	await UIManager.busy("Fechando a semana…", "Treinos, recuperação e resultados dos eventos.")
	await GameManager.advance_week_async()
	UIManager.busy_done()
	_turning = false
	DashKit.free_year_notice(_w)
	if is_inside_tree():
		if screen_name == "hub":
			refresh()
			scroll_to_top()
		else:
			UIManager.switch_area("hub")


func _home(left: VBoxContainer, right: VBoxContainer) -> void:
	left.add_child(Profile.identity(_w,_f))
	var status := Profile.card(left,"Estado físico")
	Profile.meter(status,"Condição",_f.condition, UIColors.GREEN if _f.condition >= 75 else UIColors.ORANGE)
	Profile.meter(status,"Moral",_f.morale,UIColors.GOLD)
	var note := FightKit.status_text(_w,_f)
	status.add_child(UIKit.colored(note[0], UIColors.ink(note[1]),"Small",true))
	if _f.retired:
		right.add_child(UIKit.state_block("empty","Carreira encerrada","Veja suas lutas, títulos e evolução na trajetória."))
		return
	left.add_child(UIKit.button("Agenda e contratos","GhostButton",UIManager.push.bind("athlete_office"),"clock"))
	var decisions := Decisions.of_fighter(_w,_f.id)
	var offers := Mode.offers(_w,_f)
	if _bout != null:
		_booked(right)
	elif _f.last_fight_week == _w.week and not _f.history.is_empty():
		var h: Dictionary = _f.history.back()
		var report := Profile.card(right,"Resultado da noite  /  " + String({"V":"Vitória","D":"Derrota","E":"Empate"}.get(h.res,h.res)))
		report.add_child(UIKit.label(h.event,"H3",true))
		report.add_child(UIKit.label("%s  ·  %s" % [h.opp_name,FightKit.result_text_hist(h)],"Body",true))
		report.add_child(UIKit.button("Ver trajetória","GhostButton",UIManager.switch_area.bind("athlete_history")))
	elif not offers.is_empty():
		var lead: Dictionary = offers.front()
		var opponent := _w.fighter(int(lead.opp))
		var box := Profile.card(right,"Proposta de luta")
		if opponent != null:
			box.add_child(FightKit.fighter_row(_w,opponent,_compare.bind(opponent)))
		box.add_child(UIKit.label("%s  ·  %s + %s se vencer" % [GameWorld.fight_date_text(int(lead.week)),Fmt.money(float(lead.show)),Fmt.money(float(lead.win))],"Body",true))
		box.add_child(UIKit.button("Conferir propostas","PrimaryButton",UIManager.switch_area.bind("athlete_offers"),"mail"))
	else:
		var goal := Profile.card(right,"Próximo passo")
		goal.add_child(UIKit.label(_goal(),"H3",true))
		goal.add_child(UIKit.button("Estudar a categoria","GhostButton",UIManager.switch_area.bind("rankings"),"belt"))
	if not decisions.is_empty():
		right.add_child(UIKit.button("Decisões pendentes  ·  %d" % decisions.size(),"PrimaryButton",UIManager.switch_area.bind("athlete_offers"),"mail"))
	var sponsor: Dictionary = _w.athlete.get("sponsor",{})
	if not sponsor.is_empty():
		left.add_child(UIKit.label(sponsor.brand + "   /   " + Program.status(_w,sponsor),"Small",true))
	elif not _w.athlete.get("log",[]).is_empty():
		var last: Dictionary = _w.athlete.log.front()
		if int(last.week) == _w.week - 1:
			left.add_child(UIKit.label(last.title + "   /   " + last.text,"Small",true))
	var routine := Profile.card(left if _bout != null and Desk.wide() else right,"Minha semana")
	routine.add_child(UIKit.kv("Treino", "%s  ·  %s" % [Development.FOCUS[_f.training.focus].name,Development.INTENSITY[Camp.intensity_for(_f)]]))
	routine.add_child(UIKit.kv("Atividade",Mode.ACTIVITIES[_w.athlete.activity][0]))
	routine.add_child(UIKit.kv("Fundo de treino",Fmt.money(_w.user_team().balance)))
	var dues := Mode.Money.dues(_w,_f)
	if dues > 0.0:
		routine.add_child(UIKit.kv("Mensalidade da equipe",Fmt.money(-dues) + "/sem",UIColors.RED))
	var owed := Mode.Money.debt(_w)
	if not owed.is_empty():
		var late := int(owed.late)
		routine.add_child(UIKit.kv("Parcela da academia","%s em %s" % [Fmt.money(Mode.Money.part(_w)),GameWorld.week_short(int(owed.due))],UIColors.RED if late > 0 else UIColors.TEXT))
		if late > 0:
			routine.add_child(UIKit.colored("Atraso %d de %d" % [late,Mode.Money.STRIKES],UIColors.RED,"Small"))
	var teacher := Program.Coach.mentor(_w.user_team(),_f.id)
	if not teacher.is_empty():
		routine.add_child(UIKit.kv(Fighter.ATTR_NAMES[teacher.lesson.skill],"%d/4 aulas" % int(teacher.lesson.n)))
	elif _w.athlete.has("video"):
		routine.add_child(UIKit.kv("Análise de vídeo","+%s de preparação" % Fmt.dec(float(_w.athlete.video.extra),1)))
	routine.add_child(UIKit.button("Planejar a semana","GhostButton",UIManager.switch_area.bind("athlete_train"),"glove"))
	if not _w.athlete.diary.is_empty():
		var past: Dictionary = _w.athlete.diary.back()
		left.add_child(UIKit.label("Última semana  ·  " + _entry(past),"Small",true))


func _entry(item: Dictionary) -> String:
	var info := "%s  ·  %+d de condição" % [Mode.ACTIVITIES[item.activity][0], int(item.change)]
	if float(item.cash) != 0:
		info += "  ·  " + Fmt.money(float(item.cash))
	if item.activity == "midia":
		info += "  ·  Imprensa"
	if not String(item.reason).is_empty():
		info += "  ·  " + String(item.reason)
	return info


func _goal() -> String:
	if Leagues.signed(_f):
		return "Seu contrato com a %s é exclusivo. A liga agenda sua próxima luta." % Profile.organization(_w,_f)
	if not Matchmaker.bookable(_w,_f):
		return "Recupere a condição enquanto a comissão avalia sua volta."
	if not _f.is_pro():
		return "Prepare sua estreia. Os promotores regionais vão avaliar seu nome a cada semana."
	var rank := _w.rank_of(_f)
	if rank == 0:
		return "Defenda o cinturão contra um dos três primeiros da categoria."
	if rank > 0 and rank <= 3:
		return "Você está entre os três primeiros. Estude o campeão e tente uma disputa de título."
	if Promotions.on_roster(_w,_f):
		return "Um adversário acima de você pode abrir caminho até o cinturão."
	return "Some vitórias no circuito ou desafie outro profissional disponível."


func _booked(host: VBoxContainer) -> void:
	var ev := _w.event(_bout.event_id)
	var opponent := _w.fighter(_bout.other(_f.id))
	var days := _bout.week - _w.week
	var fight := Profile.card(host, "Noite de luta" if days == 0 else "Próxima luta   /   %s" % _w.weeks_from_now(_bout.week))
	fight.add_child(Desk.line(RealOrgs.title_of(_w,ev).to_upper(),30,UIColors.TEXT))
	fight.add_child(UIKit.label("%s  ·  %s  ·  %d rounds%s" % [GameWorld.fight_date_text(_bout.week),ev.city,_bout.rounds,"  ·  Cinturão" if _bout.title or _bout.interim else ""],"Small",true))
	fight.add_child(UIKit.ink_card(func(v: VBoxContainer): v.add_child(Art.duel(_w,_bout,118))))
	fight.add_child(UIKit.button("Estudar " + opponent.display_name(),"GhostButton",_compare.bind(opponent)))
	if days > 0:
		Profile.meter(fight,"Preparação",float(_f.camp.get("pts",0.0)),UIColors.GREEN)


func _training(left: VBoxContainer, right: VBoxContainer) -> void:
	if _f.retired:
		left.add_child(UIKit.label("A carreira terminou.","H2"))
		return
	var practice := Profile.card(left, "Treino semanal")
	Profile.meter(practice,"Condição",_f.condition,UIColors.GREEN)
	var opts := []
	for key: String in Development.FOCUS:
		opts.append([key, {"equilibrado":"Geral","wrestling":"Queda","jiujitsu":"Chão"}.get(key,Development.FOCUS[key].name)])
	practice.add_child(UIKit.segment(opts,String(_f.training.focus),func(k: String):
		_f.training.focus = k
		_save()))
	practice.add_child(UIKit.label(Development.FOCUS[_f.training.focus].help,"Small",true))
	var c := Camp.ensure(_w,_f)
	var taper := not c.is_empty() and bool(c.get("taper",true)) and Camp.weeks_left(_w,_f) <= Camp.TAPER_WEEKS
	if not Camp.contact_ok(_f) or taper:
		practice.add_child(UIKit.label("Carga reduzida no fim do camp." if taper else "Treino restrito pelo departamento médico.","Small",true))
	else:
		practice.add_child(UIKit.segment([["0","Leve"],["1","Normal"],["2","Pesado"]],str(Camp.intensity_for(_f)),func(k: String):
			_f.training.intensity = int(k)
			_save()))
		practice.add_child(UIKit.label(["Mais recuperação e menos evolução.","Equilíbrio entre evolução e desgaste.","Evolução acelerada com mais fadiga e risco de lesão."][Camp.intensity_for(_f)],"Small",true))
	left.add_child(UIKit.button("Academia e aulas particulares","GhostButton",UIManager.push.bind("athlete_office",{"tab":"staff"}),"glove"))
	var activity := Profile.card(left,"Atividade extra")
	var extras := []
	for key: String in Mode.ACTIVITIES:
		extras.append([key, Mode.ACTIVITIES[key][0]])
	activity.add_child(UIKit.option_grid(extras, String(_w.athlete.activity),func(k: String):
		var reason := Mode.unavailable(_w,_f,k)
		if not reason.is_empty():
			UIManager.toast(reason,UIColors.ORANGE)
			return
		_w.athlete.activity = k
		_save()))
	var text := String(Mode.ACTIVITIES[_w.athlete.activity][1])
	if _w.athlete.activity == "aula":
		text = "Receba %s no fundo e gaste 6 de condição." % Fmt.money(Mode.seminar(_f))
	activity.add_child(UIKit.label(text + " Válido por uma semana.","Small",true))
	if not c.is_empty() and _bout.week > _w.week:
		_camp(right,c)
	else:
		var stats := Profile.card(right,"Minhas habilidades")
		Profile.skills(stats,_f)
		stats.add_child(UIKit.button("Ver evolução","GhostButton",func():
			UIManager.switch_area("athlete_history")
			UIManager.current().call("_history_change","skills")))
	var weight := Profile.card(right,"Controle de peso")
	var cut := WeightPlan.cut_for(_f,_f.division)
	weight.add_child(UIKit.kv("%.1f kg  /  %.1f kg" % [WeightPlan.walk_kg(_f),WeightPlan.limit_of(_f.division)], "Corte de %.1f%%" % (cut*100),UIColors.ink(WeightPlan.cut_color(cut))))
	weight.add_child(UIKit.segment([["relaxado","Relaxado"],["controlado","Controlado"],["rigido","Rígido"]],_f.diet,func(k: String):
		WeightPlan.set_diet(_w,_f,k)
		_save()))
	weight.add_child(UIKit.label(WeightPlan.diet_of(_f).desc,"Small",true))


func _camp(host: VBoxContainer,c: Dictionary) -> void:
	var opp := _w.fighter(_bout.other(_f.id))
	var box := Profile.card(host,"Camp contra " + opp.short_name())
	var response := Corner.selected(_f,_bout)
	var action := I18n.t("Estudar a abertura") if response.is_empty() else I18n.t("Abertura") + "  ·  " + I18n.t(Corner.RESPONSES[response].name)
	var study := UIKit.button(action, "InkButton", _study.bind(_bout,opp))
	UIKit.shrink_button(study)
	box.add_child(study)
	var left := Camp.weeks_left(_w,_f)
	var forecast := Camp.week_gain(_w,_f,_w.user_team())
	var video: Dictionary = _w.athlete.get("video",{})
	if int(video.get("bout",-1)) == _bout.id:
		forecast *= 1.0 + float(video.pct) / 100.0
		box.add_child(UIKit.label("Análise de vídeo   ·   %d sessões restantes" % int(video.left),"Small",true))
	if Camp.starts_in(_w,_f) > 0:
		box.add_child(UIKit.label("O camp começa em %d semanas." % Camp.starts_in(_w,_f),"Small",true))
	else:
		Profile.meter(box, "Preparação  ·  %d sem. restantes" % left,float(c.pts),UIColors.GREEN)
		box.add_child(UIKit.label("Ganho previsto de %.1f pontos por semana na carga atual." % forecast,"Small",true))
	var items := [["plano","Estudo"],["forte","Ponto forte"],["folego","Fôlego"],["peso","Peso"]]
	box.add_child(UIKit.segment(items,String(c.focus),func(k: String):
		c.focus = k
		_save()))
	box.add_child(UIKit.label(Camp.FOCUS[c.focus].help,"Small",true))
	box.add_child(UIKit.button(Camp.place_name(Camp.place_of(c)) + "  ·  Trocar local","GhostButton",_choose_place.bind(c)))
	box.add_child(UIKit.segment([["off","Sem parceiro"],["on","Sparring pago"]],"on" if c.spar else "off",func(k: String):
		c.spar = k == "on"
		_save()))
	if c.spar:
		box.add_child(UIKit.label("Sparring dá 20% a mais de preparação e pode causar lesão. Só ocorre com liberação médica.","Small",true))
	box.add_child(UIKit.kv("Previsão do camp", Fmt.money(Camp.remaining_cost(_w,_f))))
	box.add_child(UIKit.kv("Fundo de treino",Fmt.money(_w.user_team().balance)))
	if Camp.remaining_cost(_w,_f) > _w.user_team().balance:
		box.add_child(UIKit.label("Sem saldo para uma semana, o camp volta para casa, sem sparring pago.","Small",true))


func _study(b: Bout, opp: Fighter) -> void:
	var v := UIKit.vbox(UITokens.S2)
	var report := Corner.report(_w,_f,opp)
	v.add_child(UIKit.section_header(I18n.t("Abertura contra %s") % opp.short_name()))
	if report.n > 0:
		v.add_child(UIKit.label(FightStudy.summary(report), "Small", true))
		v.add_child(UIKit.kv(I18n.t("Golpes significativos"), "%d / %d" % [report.landed, report.attempts]))
		v.add_child(UIKit.kv(I18n.t("Quedas"), "%d / %d" % [report.td, report.shots]))
		v.add_child(UIKit.kv(I18n.t("Tentativas de finalização"), str(report.sub)))
	else:
		v.add_child(UIKit.label(I18n.t("Sem súmula recente. O córner considera o perfil do rival e as revanches."), "Small", true))
	if not report.loss.is_empty():
		v.add_child(UIKit.label(report.loss,"Small",true))
	v.add_child(UIKit.label(I18n.t("Escolha o foco do treino semanal e o plano do primeiro round. Você pode ajustar os dois depois."),"Body",true))
	var keys := Corner.RESPONSES.keys()
	keys.erase(report.focus)
	keys.push_front(report.focus)
	for key: String in keys:
		var option: Dictionary = Corner.RESPONSES[key]
		var title := I18n.t(option.name)
		if key == report.focus:
			title += "   ·   " + I18n.t("Sugestão")
		var button := UIKit.button(title, "InkButton" if key == report.focus else "GhostButton", func():
			UIManager.close_modal()
			if Corner.rehearse(_w,b,opp,key):
				_save())
		UIKit.shrink_button(button)
		button.disabled = Corner.selected(_f,b) == key and _f.training.focus == key
		v.add_child(button)
		v.add_child(UIKit.label(I18n.t(option.hint), "Small", true))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v,true)


func _choose_place(c: Dictionary) -> void:
	var choices := UIKit.vbox(11)
	choices.add_child(UIKit.label("Local do camp","H2"))
	for key: String in Camp.PLACE_ORDER:
		var place: Dictionary = Camp.PLACES[key]
		var cost := Camp.away_cost(_w,_f,key)
		choices.add_child(UIKit.button(place.name + ("   ·   " + Fmt.money(cost) + "/sem." if cost > 0 else ""), "PrimaryButton" if key == Camp.place_of(c) else "GhostButton",func():
			UIManager.close_modal()
			c.place = key
			_save()))
		choices.add_child(UIKit.label(place.help,"Small",true))
	choices.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(choices)


func _offers(left: VBoxContainer, right: VBoxContainer) -> void:
	var items := Mode.offers(_w,_f)
	var rows := Decisions.of_fighter(_w,_f.id)
	var n := 0
	for d: Dictionary in rows:
		var decision := Profile.card(left if n % 2 == 0 else right, Decisions.sender(_w,d))
		decision.add_child(UIKit.label(d.t,"H3",true))
		decision.add_child(UIKit.label(d.x,"Body",true))
		decision.add_child(UIKit.label("Responder até %s  ·  Automático se vencer o prazo — %s" % [GameWorld.week_short(int(d.due)),Decisions.default_label(d)],"Small",true))
		for i in d.o.size():
			var choice: Array = d.o[i]
			decision.add_child(UIKit.button(choice[0],"GhostButton",_decision.bind(int(d.id),i)))
			decision.add_child(UIKit.label(choice[1],"Small",true))
		n += 1
	for o: Dictionary in items:
		var opponent := _w.fighter(int(o.opp))
		var night := _w.event(int(o.event))
		if opponent == null or night == null:
			continue
		var box := Profile.card(left if n % 2 == 0 else right,RealOrgs.title_of(_w,night))
		box.add_theme_constant_override(&"separation",6)
		n += 1
		box.add_child(UIKit.label("%s  ·  %s  ·  %d rounds" % [GameWorld.fight_date_text(night.week),night.city,int(o.rounds)],"Body",true))
		box.add_child(FightKit.fighter_row(_w,opponent,_compare.bind(opponent)))
		box.add_child(UIKit.label(OfferRead.selection_reason(_w,o),"Small",true))
		var why := Matchmaker.offer_reason(_w,o)
		if why == "":
			# 4.29: bolsa, bônus e chance em números grandes, como na proposta do empresário.
			var tiles := UIKit.hbox(0)
			tiles.add_child(UIKit.stat_tile(Fmt.money(float(o["show"])), "Para lutar"))
			tiles.add_child(UIKit.stat_tile(Fmt.money(float(o["win"])), "Bônus de vitória", UIColors.GREEN))
			for row: Array in OfferRead.rows(_w,o):
				if String(row[0]) == "Chance pelas apostas":
					tiles.add_child(UIKit.stat_tile(String(row[1]), "Chance", row[2]))
			box.add_child(tiles)
			for row: Array in OfferRead.rows(_w,o):
				if String(row[0]) not in ["Chance pelas apostas", "Bolsa"]:
					box.add_child(UIKit.kv(row[0],row[1],UIColors.ink(row[2])))
		box.add_child(UIKit.label("Prazo até %s" % GameWorld.week_short(int(o.expires)),"Small"))
		if why.is_empty():
			OfferPreview.append_to(box, _w, o)
			box.add_child(UIKit.button("Negociar bolsa e data","GhostButton",_terms.bind(o)))
		var buttons := UIKit.hbox(12)
		buttons.add_child(UIKit.button("Recusar","GhostButton",func():
			UIManager.confirm("Recusar esta luta?",opponent.display_name(),"Recusar",func():
				_w.offers.erase(o)
				_save())))
		var accept := UIKit.button("Aceitar luta","PrimaryButton",func():
			var text := "%s  ·  %s\nAo aceitar, você encerra as outras negociações desta rodada." % [opponent.display_name(),GameWorld.fight_date_text(night.week)]
			UIManager.confirm("Confirmar luta?",text,"Assinar",_book.bind(o)))
		accept.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		accept.disabled = not why.is_empty()
		buttons.add_child(accept)
		box.add_child(buttons)
	if _bout != null:
		_booked(left if n % 2 == 0 else right)
		n += 1
	if n == 0:
		left.add_child(UIKit.state_block("empty","Nenhuma proposta aberta",_goal(),"Ver categoria",UIManager.switch_area.bind("rankings")))
	if n <= 1:
		var overview := Profile.card(right,"Minha situação")
		overview.add_child(UIKit.kv("Circuito", Profile.organization(_w,_f)))
		overview.add_child(UIKit.kv("Fundo de treino",Fmt.money(_w.user_team().balance)))
		overview.add_child(UIKit.label("Você recebe 85% da bolsa. Os outros 15% financiam seu camp, viagens e tratamento.","Small",true))
		overview.add_child(UIKit.label(FightKit.status_text(_w,_f)[0],"Small",true))
		overview.add_child(UIKit.button("Ver trajetória","GhostButton",UIManager.switch_area.bind("athlete_history")))


func _terms(o: Dictionary) -> void:
	var box := UIKit.vbox(12)
	var lev := Negotiation.leverage(_w,o)
	box.add_child(UIKit.label("Negociação   /   " + _w.fighter(int(o.opp)).short_name(),"H3",true))
	box.add_child(UIKit.kv("Para lutar",Fmt.money(float(o.show))))
	box.add_child(UIKit.kv("Se vencer","+" + Fmt.money(float(o.win))))
	box.add_child(UIKit.kv("Poder de negociação", Negotiation.leverage_label(lev.value)))
	for reason: Array in lev.reasons.slice(0,3):
		box.add_child(UIKit.colored(reason[0], UIColors.ink(UIColors.GREEN if reason[1] > 0 else UIColors.ORANGE),"Small",true))
	box.add_child(UIKit.label("Paciência   %d/%d   ·   Um pedido por categoria. Você pode perder a proposta." % [Negotiation.patience(o),Negotiation.PATIENCE],"Small",true))
	for key: String in Negotiation.ORDER:
		var item: Dictionary = Negotiation.ASKS[key]
		var why := Negotiation.block_reason(_w,o,key)
		var label: String = item.name if why != "" else item.name + "   ·   " + Fmt.percent(Negotiation.chance(_w,o,key))
		var button := UIKit.button(label,"GhostButton",_ask.bind(o,key))
		button.disabled = why != ""
		box.add_child(button)
		box.add_child(UIKit.label(why if why != "" else item.help,"Small",true))
	box.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box)


func _ask(o: Dictionary,key: String) -> void:
	UIManager.close_modal()
	var result := Program.negotiate(_w,o,key)
	_save()
	UIManager.info("Resposta da organização",result.text)


func _book(o: Dictionary) -> void:
	var reason := Mode.book(_w,o)
	if reason.is_empty():
		Program.note(_w,"Luta assinada", "%s   ·   %s + %s pela vitória" % [_w.fighter(int(o.opp)).display_name(),Fmt.money(float(o.show)),Fmt.money(float(o.win))])
	GameManager.save_now()
	if not reason.is_empty():
		UIManager.toast(reason,UIColors.RED)
		refresh()
		return
	UIManager.switch_area("athlete_train")
	UIManager.toast("Luta marcada. Prepare o camp.",UIColors.GREEN)


func _decision(id: int, index: int) -> void:
	var d := Decisions.by_id(_w,id)
	if d.is_empty() or int(d.f) != _f.id:
		return
	var result := Decisions.resolve(_w,id,index)
	_save()
	UIManager.dialog("Decisão registrada",result,[{"text":"Continuar"}])


func _ranking(left: VBoxContainer, right: VBoxContainer) -> void:
	var standings := Profile.card(left,Matchmaker.division_name(_f.division))
	standings.add_child(UIKit.kv("Minha posição",_w.rank_text(_f)))
	var p4p := Rankings.p4p_rank(_w,_f)
	standings.add_child(UIKit.kv("Peso por peso","#%d" % p4p if p4p > 0 else "Fora dos 15"))
	standings.add_child(UIKit.label(_goal(),"Small",true))
	right.add_child(UIKit.segment([["div","Categoria"],["near","Desafiar"],["p4p","P4P"],["watch","Seguindo"]],_rank_tab,func(k: String):
		_rank_tab = k
		refresh()
		scroll_to_top()))
	var ids: Array = (_w.rankings.get(_f.division,[]) as Array).duplicate()
	if _rank_tab == "watch":
		ids = _w.followed.duplicate()
	elif _rank_tab == "p4p":
		ids = Rankings.p4p(_w,_f.sex).duplicate()
	elif _rank_tab == "near":
		ids = ids.filter(func(id: int):
			return Matchmaker.challenge_block_reason(_w,_f,_w.fighter(id),false).is_empty())
		ids.sort_custom(func(a: int,b: int):
			return absf(_w.fighter(a).rating-_f.rating) < absf(_w.fighter(b).rating-_f.rating))
	else:
		ids = ids.slice(0,15)
	if _rank_tab not in ["p4p","watch"]:
		var champion := int(_w.champions.get(_f.division,-1))
		if champion > 0 and (_rank_tab == "div" or Matchmaker.challenge_block_reason(_w,_f,_w.fighter(champion)).is_empty()):
			ids.push_front(champion)
	if ids.is_empty() and _rank_tab == "watch":
		right.add_child(UIKit.state_block("empty","Nenhum atleta acompanhado","Abra um perfil e selecione Acompanhar atleta.","Buscar atleta",UIManager.push.bind("secoes")))
	elif ids.is_empty():
		right.add_child(UIKit.state_block("empty","Sem adversários disponíveis","Confira as propostas ou aguarde a abertura de novas vagas."))
	for i in mini(60 if _rank_tab == "watch" else 16,ids.size()):
		var opp := _w.fighter(int(ids[i]))
		if opp == null:
			continue
		var order := "#%d" % (i+1) if _rank_tab == "p4p" else _w.rank_text(opp)
		var show := _compare.bind(opp) if opp != _f else UIManager.switch_area.bind("athlete_history")
		right.add_child(FightKit.fighter_row(_w,opp,show, "%s  ·  %s" % [opp.record_text(),Matchmaker.division_short(opp.division)], Color.TRANSPARENT,order))
	if Desk.wide():
		left.add_child(Profile.identity(_w,_f))
		left.add_child(UIKit.label("Selecione um nome para comparar atributos e propor o confronto.","Small",true))


func _compare(opp: Fighter) -> void:
	var box := UIKit.vbox(12)
	_rival(box,opp)
	box.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	box.add_child(FightKit.attr_card(_f,opp))
	UIManager.show_modal(box)


func _rival(box: VBoxContainer, opp: Fighter) -> void:
	box.add_child(Profile.identity(_w,opp))
	box.add_child(UIKit.label("Você  /  %s" % opp.short_name(),"H3"))
	for attr: String in ["maos","queda","finalizacao","cardio"]:
		box.add_child(UIKit.versus_row(Fighter.ATTR_NAMES[attr],str(roundi(_f.a(attr))),str(roundi(opp.a(attr))),_f.a(attr),opp.a(attr)))
	box.add_child(UIKit.label(FightKit.status_text(_w,opp)[0],"Small",true))
	var follow := UIKit.button("Deixar de seguir" if _w.is_followed(opp) else "Acompanhar atleta","GhostButton",Callable(),"star")
	follow.pressed.connect(func():
		_w.toggle_follow(opp)
		follow.text = I18n.t("Deixar de seguir" if _w.is_followed(opp) else "Acompanhar atleta")
		GameManager.save_now())
	box.add_child(follow)
	if Rivalry.heat(_w,_f,opp) > 0:
		box.add_child(UIKit.button("Ver rivalidade","GhostButton",func():
			UIManager.close_all_modals()
			UIManager.push("rivalidade",{"a":_f.id,"b":opp.id})))
	var why := Matchmaker.challenge_block_reason(_w,_f,opp)
	if _bout != null and opp.id == _bout.other(_f.id):
		box.add_child(UIKit.label("Prioridade defensiva  ·  " + String(Fighter.ATTR_NAMES.get(Camp.counter_attr(opp),"Defesa")),"Body",true))
	elif why.is_empty():
		var p := Matchmaker.challenge_chance(_w,_f,opp)
		box.add_child(UIKit.label("Chance de aceite  ·  " + Fmt.percent(p),"Small"))
		box.add_child(UIKit.button("Lançar desafio","PrimaryButton",func():
			UIManager.close_all_modals()
			UIManager.push("challenge",{"mine":_f.id,"target":opp.id})))
	else:
		box.add_child(UIKit.label(why,"Small",true))


func _history_change(key: String) -> void:
	_history_tab = key
	refresh()
	scroll_to_top()


func _history(left: VBoxContainer,right: VBoxContainer) -> void:
	left.add_child(Profile.identity(_w,_f))
	var summary := Profile.card(left,"Desde o início")
	var delta := _f.level() - int(_w.athlete.level)
	summary.add_child(UIKit.kv("Nível geral","%d  (%+d)" % [_f.level(),delta]))
	summary.add_child(UIKit.kv("Vitórias",str(int(_f.record.w) - int(_w.athlete.wins))))
	summary.add_child(UIKit.kv("Bolsas e prêmios",Fmt.money(Fortuna.career_total(_f)-float(_w.athlete.earned))))
	summary.add_child(UIKit.kv("Fundo de treino",Fmt.money(_w.user_team().balance)))
	right.add_child(UIKit.segment([["fights","Lutas"],["skills","Evolução"],["diary","Diário"],["money","Fundo"]],_history_tab,_history_change))
	match _history_tab:
		"skills":
			var attr := Profile.card(right,"Evolução por habilidade")
			for key: String in Fighter.ATTRS:
				var score := _f.a(key)
				var gain := roundi(score - float(_w.athlete.attrs.get(key,score)))
				var progress := float(_f.progress.get(key,0.0))
				attr.add_child(UIKit.kv(Fighter.ATTR_NAMES[key],"%d  (%+d)" % [roundi(score),gain]))
				attr.add_child(UIKit.bar(progress,1.0,UIColors.GREEN,6))
		"diary":
			for decision: Dictionary in _w.athlete.get("log",[]):
				var entry := Profile.card(left,GameWorld.week_short(int(decision.week)) + "   /   " + String(decision.title))
				entry.add_child(UIKit.label(decision.text,"Body",true))
			var weeks: Array = _w.athlete.diary.duplicate()
			weeks.reverse()
			if weeks.is_empty():
				right.add_child(UIKit.label("Seu primeiro resumo chega ao final da semana.","Small",true))
			for item: Dictionary in weeks:
				var week := Profile.card(right,GameWorld.week_short(int(item.week)))
				week.add_child(UIKit.label("Treino  ·  " + String(Development.FOCUS[item.focus].name),"Small",true))
				week.add_child(UIKit.label(_entry(item),"Body",true))
		"money":
			var ledger := Profile.card(right,"Últimos lançamentos")
			var lines := _w.user_team().ledger.duplicate()
			lines.reverse()
			for entry: Dictionary in lines.slice(0,30):
				ledger.add_child(UIKit.label("%s  ·  %s" % [GameWorld.week_short(int(entry.week)),entry.label],"Small",true))
				ledger.add_child(UIKit.colored(Fmt.money(float(entry.value)), UIColors.ink(UIColors.GREEN if entry.value >= 0 else UIColors.RED),"H3"))
		_:
			var log := _f.history.duplicate()
			log.reverse()
			if log.is_empty():
				right.add_child(UIKit.label("Sua primeira luta aparecerá aqui.","Small",true))
			for h: Dictionary in log:
				var result := String({"V":"Vitória","D":"Derrota","E":"Empate"}.get(h.res,h.res))
				var record := Profile.card(right,"%s  ·  %s" % [result,h.opp_name])
				record.add_child(UIKit.label("%s  ·  %s" % [h.event,FightKit.result_text_hist(h)],"Small",true))
				var fight := _w.bout(int(h.get("bout",-1)))
				if fight != null and preload("res://scripts/systems/fight_reel.gd").playable(_w,fight):
					record.add_child(UIKit.button("Assistir à luta","GhostButton",UIManager.push.bind("replay",{"bout":fight.id}),"play"))
