extends VBoxContainer
## As ações ficam sob a sala para que o celular preserve a vista dos atletas.
const FloorView := preload("res://scripts/ui/components/gym_floor.gd")
const Classes := preload("res://scripts/systems/gym_classes.gd")
const Session := preload("res://scripts/systems/gym_session.gd")
const Coach := preload("res://scripts/systems/coaching.gd")
const CoachUI := preload("res://scripts/ui/coaching_ui.gd")

var room := FloorView.new()
var panel := UIKit.vbox(10)
var w: GameWorld
var people := []
var a: Fighter
var partner: Fighter
var options := []
var drill := "maos"
var hard := false
var choose_tab: Callable
var _round := 1
var _routes: HBoxContainer
var _title: Label


func setup(world: GameWorld, select: Callable) -> void:
	w = world
	people = w.user_fighters()
	choose_tab = select
	add_theme_constant_override(&"separation", 0)
	room.setup(w, people)
	room.arrived.connect(_arrived)
	room.addressed.connect(_speak)
	room.complete.connect(_review)
	add_child(room)
	add_child(panel)
	_arrived(0)


func _button(text: String, cb: Callable, main: bool = false) -> Button:
	var b := UIKit.button(text, "InkButton" if main else "GhostButton", cb)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = UITokens.H_BUTTON_SM
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return b


func _pair(parent: Control, first: Button, second: Button) -> void:
	var row := UIKit.hbox(10)
	row.add_child(first)
	row.add_child(second)
	parent.add_child(row)


func _name(text: String, sub: String) -> VBoxContainer:
	var names := UIKit.vbox(2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(UIKit.fit_font(UIKit.label(text, "Section"), 20))
	names.add_child(UIKit.fit_font(UIKit.label(sub, "Small"), 17))
	return names


func _condition(f: Fighter) -> String:
	return I18n.t("%s · Condição %d%%") % [Matchmaker.division_title(f.division), roundi(f.condition)]


func _athlete(f: Fighter, detail: String, cb: Callable = Callable()) -> HBoxContainer:
	var h := UIKit.hbox(14)
	h.add_child(FightKit.portrait(w, f, 72))
	h.add_child(_name(f.display_name(), detail))
	if cb.is_valid():
		var btn := _button(I18n.t("Trocar"), cb)
		btn.custom_minimum_size.x = 114.0
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		h.add_child(btn)
	return h


func _arrived(at: int) -> void:
	a = room.members[at]
	_home()


func _walk(key: String) -> void:
	room.move_to(int(key))


func _home() -> void:
	room.reset_pair()
	UIKit.clear(panel)
	var locations := []
	for i in FloorView.AREAS.size():
		locations.append([str(i), I18n.t(FloorView.AREAS[i])])
	_routes = UIKit.tabs(locations, str(room.area), _walk)
	panel.add_child(_routes)
	var card := UIKit.card("Card", 11)
	if room.area == FloorView.CLASSROOM:
		_classroom(card)
		panel.add_child(UIKit.card_panel(card))
		return
	var mine := w.is_user_fighter(a)
	card.add_child(_athlete(a, _condition(a) if mine else I18n.t("Turma local · demonstração"),
		_picker if mine and people.size() > 1 else Callable()))
	if mine:
		var n := Session.rounds(w, a)
		var paused := Session.blocked(w, a)
		var done := n > 0 and paused != ""
		var caption := I18n.t("Sparring") if n == 0 else (I18n.t("Ver resumo") if done else I18n.t("2º round"))
		_pair(card, _button(I18n.t("Conversar"), _speak), _button(caption, _review if done else _setup_session, true))
		if n > 0 and not done:
			card.add_child(_button(I18n.t("Resumo do round %d") % n, _review))
		else:
			var action := [I18n.t("Sequências no saco"), I18n.t("Manoplas"), I18n.t("Agachamento"), I18n.t("Descanso")]
			card.add_child(UIKit.label(I18n.t("%s · Toque no chão para andar.") % (action[room.area] if paused == "" else paused), "Small", true))
	elif people.is_empty():
		card.add_child(UIKit.label(I18n.t("Toque no chão para andar. Contrate o primeiro atleta para conversar e fazer sparring."), "Small", true))
		card.add_child(_button(I18n.t("Ir ao Mercado"), func(): UIManager.switch_area("market"), true))
	else:
		card.add_child(UIKit.label(I18n.t("Chame alguém da equipe para esta área."), "Small", true))
		card.add_child(_button(I18n.t("Chamar atleta"), _picker, true))
	panel.add_child(UIKit.card_panel(card))


func _sheet(title: String) -> VBoxContainer:
	var v := UIKit.vbox(14)
	v.add_child(UIKit.label(title, "Section", true))
	return v


func _picker() -> void:
	if room.walking:
		return
	var v := _sheet(I18n.t("Chamar para o treino"))
	var rows := []
	for f: Fighter in people:
		var lock := Session.blocked(w, f)
		rows.append(FightKit.fighter_row(w, f, _seat.bind(f), _condition(f) if lock == "" else lock))
	v.add_child(UIKit.menu_group(rows))
	v.add_child(_button(I18n.t("Voltar"), UIManager.close_modal))
	UIManager.show_modal(v, true)


func _seat(f: Fighter) -> void:
	UIManager.close_modal()
	room.seat(f)
	a = f
	_home()


func _voice() -> String:
	var lock := Session.blocked(w, a)
	if lock != "":
		return I18n.t("Vou pegar leve hoje. %s.") % lock
	if not a.promise.is_empty():
		return I18n.t("E aquela luta que você me prometeu? Estou contando com ela.")
	var bout := Camp.bout_of(w, a)
	if bout != null:
		return I18n.t("Tenho luta em %s. Vamos acertar o plano no treino de hoje?") % GameWorld.week_short(bout.week)
	if a.morale < 42:
		return I18n.t("O treino não está encaixando. Podemos rever minha rotina?")
	if a.condition < 87:
		return I18n.t("Hoje senti as pernas pesadas. Uma folga cairia bem.")
	if Session.rounds(w, a) == 1:
		return I18n.t("Temos mais um round. Quer mudar o plano?")
	return [I18n.t("Estou acertando o tempo do direto. Vamos testar no tatame?"),
		I18n.t("No próximo round quero trabalhar a defesa. O que você acha?"),
		I18n.t("Quero chegar com mais gás no último round. Dá para rever meu treino?"),
		I18n.t("Estou aproveitando a pausa para pensar no próximo adversário.")][room.area]


func _speak() -> void:
	if room.walking:
		return
	if room.area == FloorView.CLASSROOM:
		_pick_teacher()
		return
	if not w.is_user_fighter(a):
		if not people.is_empty():
			_picker()
		return
	var v := _sheet(I18n.t("Conversa no treino"))
	v.add_child(_athlete(a, I18n.t("Moral · %s") % Morale.label(a)))
	v.add_child(UIKit.label("“%s”" % _voice(), "Body", true))
	var wait := Morale.talk_wait(w, a)
	if wait > 0:
		v.add_child(UIKit.label(I18n.t("Próxima conversa em %s.") % Fmt.plural(wait, "semana", "semanas"), "Small", true))
	else:
		var rows := []
		for opt: Dictionary in Morale.talk_options(w, a):
			rows.append(UIKit.menu_row("user", I18n.t(opt.title), I18n.t(opt.desc), _answer.bind(a, opt.key)))
		v.add_child(UIKit.menu_group(rows))
	_pair(v, _button(I18n.t("Ficha"), _profile), _button(I18n.t("Treino individual"), _train))
	UIManager.show_modal(v, true)


func _answer(f: Fighter, key: String) -> void:
	UIManager.close_modal()
	if not w.is_user_fighter(f) or Morale.talk_wait(w, f) > 0:
		return
	if not Morale.talk_options(w, f).any(func(opt: Dictionary): return opt.key == key):
		return
	var response := Morale.talk(w, f, key)
	GameManager.save_now()
	_home()
	var v := _sheet(f.display_name())
	v.add_child(UIKit.label(I18n.t(response.text), "Body", true))
	v.add_child(UIKit.label(I18n.t("Moral %+d · %s") % [int(response.delta), Morale.label(f)], "H3", true))
	v.add_child(_button(I18n.t("Voltar ao salão"), UIManager.close_modal, true))
	UIManager.show_modal(v, true)


func _profile() -> void:
	UIManager.close_modal()
	UIManager.push("fighter", {"id": a.id})


func _train() -> void:
	UIManager.close_modal()
	var available := w.user_team().staff.filter(func(s: Dictionary): return Coach.available(s, w.week) and Coach.SKILLS.has(s.role))
	if available.is_empty() or not Coach.mentor(w.user_team(), a.id).is_empty() or Coach.active(w.user_team()) >= Facilities.lesson_slots(w.user_team()):
		choose_tab.call("treino")
		return
	CoachUI._coaches(w, a, available, choose_tab.bind("treino"))


func _setup_session() -> void:
	if room.walking:
		return
	var reason := Session.blocked(w, a)
	if reason != "":
		if Session.rounds(w, a) > 0:
			_review()
		else:
			UIManager.toast(reason, UIColors.ORANGE)
		return
	options = Session.partners(w, a)
	if options.is_empty():
		UIManager.toast(I18n.t("O parceiro do primeiro round não está mais disponível."), UIColors.ORANGE)
		return
	_round = Session.rounds(w, a) + 1
	partner = options[0]
	hard = false
	drill = "maos"
	for k: String in Session.DRILLS:
		if Coach.can_gain(a, k) and (not Coach.can_gain(a, drill) or a.a(k) < a.a(drill)):
			drill = k
	_plan()


func _partners() -> void:
	var v := _sheet(I18n.t("Escolha a dupla"))
	v.add_child(UIKit.label(I18n.t("Atletas da casa com porte parecido e em condição de treinar."), "Small", true))
	var rows := []
	for b: Fighter in options:
		var note := _condition(b) if b.id != Session.GUEST else I18n.t("Convidado · %s por round") % Fmt.money(Session.FEE)
		rows.append(FightKit.fighter_row(w, b, _switch.bind(b), note))
	v.add_child(UIKit.menu_group(rows))
	v.add_child(_button(I18n.t("Voltar"), UIManager.close_modal))
	UIManager.show_modal(v, true)


func _switch(f: Fighter) -> void:
	UIManager.close_modal()
	partner = f
	_plan()


func _set_drill(key: String) -> void:
	drill = key
	_plan()


func _set_load(key: String) -> void:
	hard = key == "forte"
	_plan()


func _plan() -> void:
	room.prepare(a, partner)
	UIKit.clear(panel)
	var v := UIKit.card("Card", 8)
	var detail := I18n.t("Convidado · %s por round") % Fmt.money(Session.FEE) if partner.id == Session.GUEST else I18n.t("Equipe · %d%% de condição") % roundi(partner.condition)
	v.add_child(_athlete(partner, detail, _partners if options.size() > 1 else Callable()))
	v.add_child(UIKit.label(I18n.t("Plano de %s · round %d/2 · 45 s") % [a.short_name(), _round], "Caps", true))
	v.add_child(UIKit.tabs([["maos", Session.title("maos")], ["defesa", Session.title("defesa")], ["queda", Session.title("queda")]], drill, _set_drill))
	v.add_child(UIKit.tabs([["leve", I18n.t("Técnico")], ["forte", I18n.t("Forte")]], "forte" if hard else "leve", _set_load))
	var lock := Session.reason(w, a, partner, hard)
	var note := I18n.t("%s · −%d de condição por atleta. Se houver interrupção, −1 extra e fim do treino.") % [I18n.t(Fighter.ATTR_NAMES[drill]), Session.load_points(hard)]
	if hard:
		note = I18n.t("Progresso +28%. ") + note
	if not Coach.can_gain(a, drill):
		note = I18n.t("Habilidade no teto. ") + note
	v.add_child(UIKit.colored(lock if lock != "" else note, UIColors.ORANGE if lock != "" else UIColors.MUTED, "Small", true))
	var start := _button(I18n.t("Iniciar round"), _start.bind(_round), true)
	start.disabled = lock != ""
	_pair(v, _button(I18n.t("Voltar"), _home), start)
	panel.add_child(UIKit.card_panel(v))


func _start(expected: int) -> void:
	if room.spar:
		return
	var result := Session.start(w, a, partner, drill, hard, expected)
	if result.error != "":
		UIManager.toast(result.error, UIColors.ORANGE)
		_home()
		return
	GameManager.save_now()
	UIManager.refresh_chrome()
	room.play_round(a, partner, result.beats)
	Sfx.play("sino_round", -10.0)
	UIKit.clear(panel)
	var v := UIKit.card("Card", 10)
	v.add_child(UIKit.fit_font(UIKit.label("%s  vs  %s" % [a.short_name(), partner.short_name()], "Section"), 20))
	v.add_child(UIKit.label(I18n.t("Sparring · round %d/2 · %s") % [expected, Session.title(drill)], "Caps", true))
	var toggle := _button(I18n.t("Pausar"), Callable())
	toggle.pressed.connect(_pause.bind(toggle))
	_pair(v, toggle, _button(I18n.t("Ver resumo"), room.finish_round, true))
	panel.add_child(UIKit.card_panel(v))


func _pause(toggle: Button) -> void:
	room.paused = not room.paused
	toggle.text = I18n.t("Continuar") if room.paused else I18n.t("Pausar")


func _review() -> void:
	var d := Session.report(a)
	room.reset_pair()
	if d.is_empty():
		_home()
		return
	UIKit.clear(panel)
	var v := UIKit.card("Card", 9)
	v.add_child(UIKit.fit_font(UIKit.label(I18n.t("R%d · %s vs %s") % [int(d.n), a.short_name(), String(d.get("with", ""))], "Section"), 20))
	v.add_child(UIKit.label(I18n.t("Golpes %d × %d    /    Quedas %d × %d") % [int(d.hits), int(d.taken), int(d.td), int(d.td_opp)], "Body", true))
	var gain := I18n.t("%s · +%s%% de um ponto") % [I18n.t(Fighter.ATTR_NAMES[d.skill]), Fmt.dec(float(d.gain) * 100, 1)]
	if d.up:
		gain = I18n.t("%s subiu para %d") % [I18n.t(Fighter.ATTR_NAMES[d.skill]), int(a.a(d.skill))]
	v.add_child(UIKit.label(gain + I18n.t(" · Condição −%d") % int(d.fatigue), "Small", true))
	var tip := I18n.t("Aproveite o próximo round para mudar a distância.")
	if d.stop:
		tip = I18n.t("O treinador interrompeu o contato por segurança. Retome na próxima semana.")
	elif d.td_opp > d.td:
		tip = I18n.t("A dupla perdeu espaço em pé. Experimente responder de longe.")
	elif d.taken > d.hits:
		tip = I18n.t("A guarda ficou aberta. Treine a resposta na saída.")
	elif d.n == 2:
		tip = I18n.t("Sessão completa. Deixe a dupla se recuperar até a próxima semana.")
	v.add_child(UIKit.label(tip, "Small", true))
	var back := _button(I18n.t("Voltar ao salão"), _home)
	if Session.blocked(w, a) == "":
		_pair(v, back, _button(I18n.t("2º round"), _setup_session, true))
	else:
		v.add_child(back)
	panel.add_child(UIKit.card_panel(v))


func visit(key: String, fid: int) -> void:
	var f := w.fighter(fid)
	if f == null or not people.has(f) or not is_inside_tree():
		return
	room.seat(f)
	a = f
	_home()
	if key == "talk":
		_speak()
	elif key == "spar":
		_setup_session()


func _classroom(card: VBoxContainer) -> void:
	var s := room.instructor
	if s.is_empty():
		card.add_child(UIKit.label(I18n.t("Sala de aula"), "Section"))
		card.add_child(UIKit.label(I18n.t("Contrate um profissional para conduzir a primeira turma."), "Small", true))
		card.add_child(_button(I18n.t("Ver comissão"), choose_tab.bind("staff"), true))
		return
	var h := UIKit.hbox(10)
	h.add_child(FightKit.staff_portrait(s, 78, w.user_team().color1))
	h.add_child(_name(s.name, I18n.t(StaffMarket.role_name(s.role))))
	var btn := _button(I18n.t("Trocar"), _pick_teacher)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.custom_minimum_size.x = 110.0
	h.add_child(btn)
	card.add_child(h)
	var block := Classes.lead_block(w, s)
	var subtitle := I18n.t("%s · até %d atletas") % [I18n.t(Classes.TITLES[s.role]), Classes.capacity(w.user_team(), s)]
	card.add_child(UIKit.label(block if block != "" else subtitle, "Small", true))
	var staff := _button(I18n.t("Comissão"), choose_tab.bind("staff"))
	if int(s.get("group", {}).get("week", -1)) == w.week:
		_pair(card, staff, _button(I18n.t("Ver resumo"), CoachUI.group_report.bind(w, s), true))
	elif people.is_empty():
		_pair(card, staff, _button(I18n.t("Ir ao Mercado"), func(): UIManager.switch_area("market"), true))
	elif block != "":
		_pair(card, staff, _button(I18n.t("Ver treinos"), choose_tab.bind("treino"), true))
	else:
		_pair(card, staff, _button(I18n.t("Montar turma"), CoachUI.group_plan.bind(w, s, _home), true))


func _pick_teacher() -> void:
	if room.walking:
		return
	var v := _sheet(I18n.t("Comissão técnica"))
	var rows := []
	for s: Dictionary in w.user_team().staff:
		if Classes.keys(s).is_empty():
			continue
		var detail := Classes.lead_block(w, s)
		if detail == "":
			detail = I18n.t(Classes.TITLES[s.role])
		rows.append(CoachUI._person(FightKit.staff_portrait(s, 76, w.user_team().color1),
			s.name, detail, I18n.t("Nível %d") % Coach.rating(s), func():
				UIManager.close_modal()
				room.change_instructor(s)
				_home()))
	if not rows.is_empty():
		v.add_child(UIKit.menu_group(rows))
	v.add_child(_button(I18n.t("Ver comissão"), func():
		UIManager.close_modal()
		choose_tab.call("staff")))
	UIManager.show_modal(v, true)
