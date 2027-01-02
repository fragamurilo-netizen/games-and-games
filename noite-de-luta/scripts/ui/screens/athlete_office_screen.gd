extends BaseScreen
## A agenda avança com a carreira. Cada pedido e cada aula usam a ficha viva
## do titular, inclusive ao voltar de uma luta ou reabrir o arquivo.
const Program := preload("res://scripts/systems/athlete_program.gd")
const Mode := preload("res://scripts/systems/athlete_career.gd")
const Turn := preload("res://scripts/ui/athlete_week.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const Profile := preload("res://scripts/ui/components/athlete_panel.gd")
const Desk := preload("res://scripts/ui/components/editor_ui.gd")
const DISCIPLINES := {"striking":"Trocação","wrestling":"Wrestling","jiujitsu":"Jiu-jítsu","fisico":"Preparo físico"}
var _w: GameWorld
var _f: Fighter
var _tab := "agenda"
var _advance := false
var _intense := false


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Agenda e contratos"
	_tab = String(p.get("tab","agenda"))
	max_content_width = 1500
	intro_enabled = false


func _change(key: String) -> void:
	_tab = key
	refresh()
	scroll_to_top()


func _save() -> void:
	GameManager.save_now()
	refresh()


func key() -> Dictionary:
	return Turn.key(world(), Mode.selected(world())) if world() != null else {}


func refresh() -> void:
	var c := reset()
	_w = world()
	_f = Program.athlete(_w)
	if _f == null or _f.retired:
		c.add_child(UIKit.state_block("empty","Atleta indisponível"))
		return
	screen_subtitle = _f.display_name() if not Desk.wide() else "%s   /   Fundo %s" % [_f.short_name(),Fmt.money(_w.user_team().balance)]
	UIManager.refresh_chrome()
	c.add_child(UIKit.segment([["agenda","Agenda"],["brands","Patrocínio"],["staff","Academia"],["social","Imprensa"]],_tab,_change))
	var cols := Desk.split(c,1.0)
	match _tab:
		"brands":
			_brands(cols[0],cols[1])
		"staff":
			_staff(cols[0],cols[1])
		"social":
			_social(cols[0],cols[1])
		_:
			_agenda(cols[0],cols[1])


func _sponsor(host: VBoxContainer, d: Dictionary) -> void:
	var box := Profile.card(host,d.brand)
	box.add_child(UIKit.label(Program.status(_w,d),"H3",true))
	if d.key != "vitoria":
		box.add_child(UIKit.bar(float(d.count),float(d.target),UIColors.GREEN,9))
	box.add_child(UIKit.kv("Bônus em jogo",Fmt.money(float(d.rest)),UIColors.GREEN))
	box.add_child(UIKit.kv("Prazo",GameWorld.week_short(int(d.until))))
	if _tab == "brands":
		box.add_child(UIKit.label(Program.terms(d),"Body",true))
		box.add_child(UIKit.button("Ver agenda","GhostButton",_change.bind("agenda")))
	else:
		box.add_child(UIKit.button("Ver contrato","GhostButton",_change.bind("brands")))


func _agenda(left: VBoxContainer,right: VBoxContainer) -> void:
	var d: Dictionary = _w.athlete.get("sponsor",{})
	if not d.is_empty():
		_sponsor(right if Desk.wide() else left,d)
	var schedule := Profile.card(left,"Próximas seis semanas")
	var fight := Camp.bout_of(_w,_f)
	var options := []
	for key: String in Program.ACTIVITIES:
		options.append([key,Mode.ACTIVITIES[key][0]])
	for i in Program.WEEKS:
		var wk := _w.week + i
		var label := GameWorld.week_short(wk)
		if i == 0:
			label += "   /   Agora"
		if fight != null and wk == fight.week:
			label += "   /   Luta"
		if int(d.get("until",-1)) == wk:
			label += "   /   Prazo"
		var key := Program.plan(_w,wk)
		schedule.add_child(UIKit.colored(label,UIColors.ink(UIColors.GOLD) if i == 0 else UIColors.TEXT,"Small",true))
		schedule.add_child(UIKit.segment(options,key,func(k: String): _schedule(wk,k)))
		if i == 0:
			var reason := Mode.unavailable(_w,_f,key)
			if not reason.is_empty():
				schedule.add_child(UIKit.label(reason,"Small",true))
	if d.is_empty():
		right.add_child(UIKit.button("Conferir patrocínios","PrimaryButton",_change.bind("brands"),"money"))
	var info := Profile.card(right,"Fora do treino")
	Profile.meter(info,"Condição",_f.condition,UIColors.GREEN)
	for k: String in Program.ACTIVITIES:
		var detail: String = Mode.ACTIVITIES[k][1]
		if k == "aula":
			detail = "Receba %s e gaste 6 de condição." % Fmt.money(Mode.seminar(_f))
		info.add_child(UIKit.label(Mode.ACTIVITIES[k][0] + "   /   " + detail,"Small",true))
	info.add_child(UIKit.label("Sem verba ou liberação, o compromisso vira folga e a meta da marca fica pendente.","Small",true))
	var mentor := Coach.mentor(_w.user_team(),_f.id)
	if not mentor.is_empty():
		info.add_child(UIKit.kv(Fighter.ATTR_NAMES[mentor.lesson.skill],"%d/4 sessões" % int(mentor.lesson.n)))
	_path(right)


func _schedule(week: int,key: String) -> void:
	if week == _w.week:
		var reason := Mode.unavailable(_w,_f,key)
		if not reason.is_empty():
			refresh()
			UIManager.toast(reason,UIColors.RED)
			return
	if Program.schedule(_w,week,key):
		_save()


func _path(host: VBoxContainer) -> void:
	var card := Profile.card(host,Profile.organization(_w,_f))
	if Promotions.on_roster(_w,_f) or Leagues.signed(_f):
		var deal := _f.promo if Promotions.on_roster(_w,_f) else _f.league
		card.add_child(UIKit.kv("Lutas no contrato",str(int(deal.get("n",0)))))
		if deal.has("k"):
			card.add_child(UIKit.kv("Multiplicador da bolsa",Fmt.dec(float(deal.k),2) + "×"))
		if deal.has("pay"):
			card.add_child(UIKit.kv("Bolsa",Fmt.money(float(deal.pay))))
	else:
		var p := UfcPath.status(_w,_f)
		card.add_child(UIKit.label(String(p.label).replace("UFC",Promotions.top_short()),"Body",true))
		for step: String in p.missing.slice(0,3):
			card.add_child(UIKit.label("•  " + step.replace("UFC",Promotions.top_short()),"Small",true))
		for route: String in p.route.slice(0,2):
			card.add_child(UIKit.label(route.replace("UFC",Promotions.top_short()),"Small",true))
	card.add_child(UIKit.button("Minhas propostas","GhostButton",UIManager.switch_area.bind("athlete_offers")))


func _brands(left: VBoxContainer,right: VBoxContainer) -> void:
	var sponsor: Dictionary = _w.athlete.get("sponsor",{})
	var until := int(_w.athlete.get("blocked",-1))
	if not sponsor.is_empty():
		_sponsor(left,sponsor)
	elif until > _w.week:
		left.add_child(UIKit.state_block("empty","Novas propostas em " + GameWorld.week_short(until),"A última campanha terminou sem atingir a meta."))
	else:
		var options := Profile.card(left,"Forma de pagamento")
		options.add_child(UIKit.segment([["normal","20% na assinatura"],["advance","50% na assinatura"]],"advance" if _advance else "normal",func(key: String):
			_advance = key=="advance"
			refresh()))
		options.add_child(UIKit.label("A entrada maior reduz em 15% o valor total da campanha. O pagamento vai para o fundo de treino.","Small",true))
		for key: String in Program.TYPES:
			var d := Program.quote(_w,key,_advance)
			if d.is_empty():
				continue
			var box := Profile.card(left if key == "midia" else right,d.brand)
			box.add_child(UIKit.label(Program.terms(d),"Body",true))
			box.add_child(UIKit.kv("Entrada",Fmt.money(float(d.down))))
			box.add_child(UIKit.kv("Bônus pela meta",Fmt.money(float(d.rest)),UIColors.GREEN))
			box.add_child(UIKit.button("Assinar por " + Fmt.money(float(d.down)+float(d.rest)),"GhostButton",_sign.bind(d)))
	var details := Profile.card(right,"Valor de mercado")
	details.add_child(UIKit.kv("Seguidores",Social.followers_text(_f)))
	details.add_child(UIKit.kv("Imagem",Repute.image_label(_f)))
	details.add_child(UIKit.label("Sua imagem, popularidade e torcida influenciam os valores. Só uma marca por vez. Com uma luta assinada, você pode apostar no bônus por vitória.","Small",true))
	details.add_child(UIKit.label("Se faltar a compromissos e perder a meta, sua imagem cai e as marcas se afastam por duas semanas.","Small",true))
	details.add_child(UIKit.button("Falar com a torcida","GhostButton",_change.bind("social")))


func _sign(d: Dictionary) -> void:
	var text := "%s\nEntrada de %s e mais %s se cumprir a meta até %s." % [Program.terms(d),Fmt.money(float(d.down)),Fmt.money(float(d.rest)),GameWorld.week_short(int(d.until))]
	if d.key != "vitoria":
		text += "\nPerder a meta afeta sua imagem e suspende novas propostas por duas semanas."
	UIManager.confirm("Assinar com " + d.brand + "?",text,"Assinar",func():
		if Program.sign(_w,d):
			GameManager.save_now()
			_change("agenda")
		else:
			UIManager.toast("Proposta expirada.",UIColors.RED))


func _staff(left: VBoxContainer,right: VBoxContainer) -> void:
	var team := _w.user_team()
	var mentor := Coach.mentor(team,_f.id)
	var active: Dictionary = _w.athlete.get("video",{})
	if not active.is_empty():
		var box := Profile.card(left,_w.team(int(active.gym)).name)
		box.add_child(UIKit.label("Análise de " + String(active.opp),"H3",true))
		box.add_child(UIKit.kv("Foco",Fighter.ATTR_NAMES[active.need]))
		box.add_child(UIKit.kv("A cada treino","+%d%% de preparação" % int(active.pct)))
		box.add_child(UIKit.kv("Sessões realizadas",str(int(active.n))))
		box.add_child(UIKit.kv("Preparação extra",Fmt.dec(float(active.extra),1)))
		box.add_child(UIKit.button("Encerrar análise","GhostButton",func():
			UIManager.confirm("Encerrar a análise?", "Receba de volta %s pelas aulas restantes." % Fmt.money(float(active.cost)*int(active.left)),"Encerrar",func():
				Program.finish_video(_w)
				_save())))
		_path(right)
		return
	var at_limit := _f.level() >= _f.potential
	var intro := Profile.card(left,"Análise de adversário" if at_limit else "Quatro sessões individuais")
	intro.add_child(UIKit.kv("Fundo disponível",Fmt.money(team.balance)))
	if Camp.in_window(_w,_f):
		var bout := Camp.bout_of(_w,_f)
		var opp := _w.fighter(bout.other(_f.id))
		intro.add_child(UIKit.kv("Adversário",opp.display_name()))
		intro.add_child(UIKit.kv("Prioridade",Fighter.ATTR_NAMES[Camp.counter_attr(opp)]))
		intro.add_child(UIKit.label("A análise de vídeo acelera o preparo por até quatro sessões. A especialidade certa dobra o bônus. Escolha entre vídeo e aulas particulares.","Small",true))
	elif at_limit:
		intro.add_child(UIKit.label("Você atingiu seu potencial técnico. Quando o camp começar, escolha uma escola para estudar o adversário em vídeo.","Body",true))
		intro.add_child(UIKit.button("Minhas propostas","GhostButton",UIManager.switch_area.bind("athlete_offers")))
		return
	if not at_limit or not mentor.is_empty():
		if mentor.is_empty():
			intro.add_child(UIKit.segment([["normal","Normal"],["hard","Intensivo"]],"hard" if _intense else "normal",func(k: String):
				_intense = k == "hard"
				refresh()))
		intro.add_child(UIKit.label("A intensidade extra custa 4 de condição por sessão e aumenta o ganho em 35 pontos percentuais. Com cansaço ou perto da luta, a carga volta ao normal.","Small",true))
		intro.add_child(UIKit.label("Lesão, folga do treino, camp fora e semana de luta pausam as aulas.","Small",true))
		var pause := Coach.paused(_w,_f)
		if not pause.is_empty():
			intro.add_child(UIKit.colored("Em pausa   /   " + pause,UIColors.ink(UIColors.ORANGE),"Body",true))
	if not mentor.is_empty():
		var d: Dictionary = mentor.lesson
		var box := Profile.card(right,_w.team(int(mentor.gym)).name)
		box.add_child(UIKit.label(mentor.name + "   /   " + Fighter.ATTR_NAMES[d.skill],"H3",true))
		box.add_child(UIKit.bar(float(d.n),4,UIColors.GREEN,9))
		box.add_child(UIKit.kv("Sessões",str(int(d.n)) + " / 4"))
		box.add_child(UIKit.kv("Progresso extra",Fmt.dec(float(d.extra),2)))
		box.add_child(UIKit.kv("Carga","Intensiva" if d.hard else "Normal"))
		var label := "Voltar ao normal   /   +" if d.hard else "Intensificar   /   −"
		box.add_child(UIKit.button(label + Fmt.money(absf(Coach.adjustment(mentor))),"GhostButton",func():
			var why := Coach.switch_load(_w,mentor)
			if why != "":
				UIManager.toast(why,UIColors.RED)
			else:
				_save()))
		box.add_child(UIKit.button("Encerrar ciclo","GhostButton",func():
			UIManager.confirm("Encerrar o ciclo?", "Receba de volta %s pelas aulas restantes." % Fmt.money(Coach.refund(mentor)),"Encerrar",func():
				Program.cancel_course(_w,mentor)
				_save())))
		return
	var schools := Program.schools(_w)
	for i in schools.size():
		var school: Dictionary = schools[i]
		var gym := _w.team(int(school.gym))
		var card := Profile.card(left if i % 2 else right,gym.name)
		if at_limit:
			card.add_child(UIKit.label(DISCIPLINES[school.role],"H3",true))
		else:
			card.add_child(UIKit.kv(DISCIPLINES[school.role],"+%d%% de progresso" % Coach.bonus(team,school,_intense),UIColors.GREEN))
		card.add_child(UIKit.label("%s   ·   Treina aqui   /   %s" % [gym.city,_w.fighter(int(school.example)).short_name()],"Small",true))
		var cost := Coach.price(school,_intense)
		var can_train := false
		for skill: String in Coach.SKILLS[school.role]:
			if Coach.can_gain(_f,skill):
				can_train = true
				break
		if can_train:
			var choose := UIKit.button("Escolher treino   /   " + Fmt.money(cost),"GhostButton",_course.bind(school))
			choose.disabled = team.balance < cost
			if choose.disabled:
				choose.text = "Faltam " + Fmt.money(cost-team.balance)
			card.add_child(choose)
		elif not at_limit:
			card.add_child(UIKit.label("Limite técnico atingido nesta modalidade.","Small",true))
		var video := Program.workshop(_w,school)
		if not video.is_empty():
			var video_price := float(video.cost) * int(video.left)
			var hire := UIKit.button("Vídeo   +%d%%   /   %s" % [int(video.pct),Fmt.money(video_price)],"GhostButton",_video.bind(school,video))
			hire.disabled = team.balance < video_price
			card.add_child(hire)
	if schools.is_empty():
		right.add_child(UIKit.state_block("empty","Nenhuma turma disponível"))


func _video(school: Dictionary, d: Dictionary) -> void:
	var text := "Prioridade   /   %s\n%d sessões de %s. Cada treino rende mais %d%% de preparação para esta luta. O valor de sessões não usadas volta ao fundo." % [Fighter.ATTR_NAMES[d.need],int(d.left),Fmt.money(float(d.cost)),int(d.pct)]
	UIManager.confirm("Estudar " + String(d.opp) + "?",text,"Contratar",func():
		if Program.hire_video(_w,school):
			_save()
		else:
			UIManager.toast("Análise indisponível.",UIColors.RED))


func _course(school: Dictionary) -> void:
	var box := UIKit.vbox(12)
	box.add_child(UIKit.label(_w.team(int(school.gym)).name,"H3",true))
	box.add_child(UIKit.label("Escolha uma habilidade para as quatro sessões. Aulas ao alcance do seu potencial ficam liberadas.","Small",true))
	for key: String in Coach.SKILLS[school.role]:
		var button := UIKit.button("%s   /   %d" % [Fighter.ATTR_NAMES[key],roundi(_f.a(key))],"GhostButton",_join.bind(school,key))
		button.disabled = not Coach.can_gain(_f,key)
		box.add_child(button)
	box.add_child(UIKit.button("Voltar","GhostButton",UIManager.close_modal))
	UIManager.show_modal(box)


func _join(school: Dictionary,key: String) -> void:
	UIManager.close_modal()
	UIManager.confirm("Treinar " + String(Fighter.ATTR_NAMES[key]).to_lower() + "?","As quatro sessões custam %s. Se encerrar o ciclo antes, o valor das aulas restantes volta para o fundo." % Fmt.money(Coach.price(school,_intense)),"Contratar",func():
		var reason := Program.enroll(_w,school,key,_intense)
		if reason != "":
			UIManager.toast(reason,UIColors.RED)
		else:
			_save())


func _social(left: VBoxContainer,right: VBoxContainer) -> void:
	var card := Profile.card(left,Social.handle(_f))
	card.add_child(UIKit.kv("Seguidores",Social.followers_text(_f)))
	card.add_child(UIKit.kv("Imagem",Repute.image_label(_f)))
	card.add_child(UIKit.kv("Respeito",Repute.respect_label(_f)))
	card.add_child(UIKit.label("Escolha uma publicação a cada quatro semanas. As ações nas redes são independentes da agenda de imprensa.","Small",true))
	var pitches := Social.pitches(_w,_f)
	if pitches.is_empty():
		var next := int(_f.social.get("campaign",-999)) + Social.CAMPAIGN_GAP
		card.add_child(UIKit.label("Próxima publicação em " + GameWorld.week_short(next) if next > _w.week else "Publicações indisponíveis nesta semana.","Body",true))
	for pitch: Dictionary in pitches:
		var text := Profile.card(right,pitch.title)
		text.add_child(UIKit.label("“%s”" % pitch.quote,"Body",true))
		text.add_child(UIKit.label(pitch.tag,"Small",true))
		text.add_child(UIKit.button("Publicar","GhostButton",_publish.bind(pitch)))
	var rivals := Rivalry.of(_w,_f,1.0)
	if not rivals.is_empty():
		var list := Profile.card(left,"Minhas rivalidades")
		for pair: Array in rivals.slice(0,6):
			var rival: Fighter = pair[0]
			list.add_child(UIKit.menu_row("bolt",rival.display_name(),Rivalry.label(float(pair[1].heat)),UIManager.push.bind("rivalidade",{"a":_f.id,"b":rival.id})))
	left.add_child(UIKit.button("Ver categoria","GhostButton",UIManager.switch_area.bind("rankings")))


func _publish(pitch: Dictionary) -> void:
	UIManager.confirm(pitch.title,pitch.quote + "\n" + pitch.tag,"Publicar",func():
		var entry := Social.publish(_w,_f,pitch.k,int(pitch.get("target",-1)))
		if entry.is_empty():
			UIManager.toast("Publicação indisponível.",UIColors.RED)
			return
		var detail := "%s\n%+d seguidores" % [pitch.quote,int(entry.gain)]
		if not String(entry.get("reply","")).is_empty():
			detail += "\nResposta   /   " + String(entry.reply)
		Program.note(_w,pitch.title,detail)
		_save()
		UIManager.info("Publicação",detail))
