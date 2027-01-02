extends RefCounted
## Folhas da academia compartilhadas com o mercado e com o perfil do assistente. O estado de seleção
## pertence à folha, o save só muda na confirmação.
const Classes := preload("res://scripts/systems/gym_classes.gd")
const Coach := preload("res://scripts/systems/coaching.gd")


static func _heading(text: String) -> Control:
	return UIKit.label(text, "Title", true)


static func _commit(err: String, msg: String, done: Callable) -> void:
	if not err.is_empty():
		UIManager.toast(err, UIColors.RED)
		return
	UIManager.close_all_modals()
	Sfx.play("sign", -5.0)
	GameManager.save_now()
	UIManager.refresh_chrome()
	done.call()
	UIManager.toast(msg, UIColors.GREEN)


## Nome em letra de cartaz e uma linha embaixo. O segundo filho é sempre a linha.
static func _name_line(title: String, subtitle: String) -> VBoxContainer:
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(NamePlate.of(title, 26 if AppSettings.only_3d() else 30))
	v.add_child(UIKit.label(subtitle, "Small", true))
	return v


static func _person(head: Control, title: String, subtitle: String, right: String, cb: Callable) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	row.add_child(head)
	var names := _name_line(title, subtitle)
	row.add_child(names)
	if right != "":
		var end := UIKit.label(right, "Stat")
		end.add_theme_font_size_override(&"font_size", 28 if AppSettings.only_3d() else 32)
		end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(end)
	if not cb.is_valid():
		return row
	var panel := UIKit.tap_row(row, cb)
	var tap := panel.find_child("Tap", true, false) as Button
	tap.accessibility_name = title
	tap.accessibility_description = subtitle
	(names.get_child(0) as NamePlate).watch(tap)
	return panel


static func _duo(w: GameWorld, f: Fighter, s: Dictionary, sub: String, cb := Callable()) -> Control:
	var h := UIKit.hbox(8)
	h.add_child(FightKit.cutout(w, f, 112))
	var names := _name_line(f.short_name(), sub)
	h.add_child(names)
	var coach := FightKit.staff_portrait(s, 100, w.user_team().color1)
	coach.cutout = true
	h.add_child(coach)
	if not cb.is_valid():
		return h
	var panel := UIKit.tap_row(h, cb)
	(names.get_child(0) as NamePlate).watch(panel.find_child("Tap", true, false))
	return panel


static func _tapes(list: Array) -> Control:
	return HubKit.tapes(list)


## Um treino individual em andamento: a dupla, as quatro sessões e o que dá para mudar.
static func _track(w: GameWorld, f: Fighter, s: Dictionary, done: Callable) -> Control:
	var d: Dictionary = s.lesson
	var status := Coach.paused(w, f)
	var hard := bool(d.hard) and Coach.can_push(w, f)
	var load_ := I18n.t("Intensivo") if hard else (I18n.t("Carga reduzida") if bool(d.hard) else I18n.t("Fundamentos"))
	var v := UIKit.vbox(UITokens.S1)
	v.add_child(_duo(w, f, s, I18n.t("%s com %s") % [I18n.t(Fighter.ATTR_NAMES[d.skill]), s.name], UIManager.push.bind("fighter", {"id": f.id})))
	var bar := UIKit.hbox(6)
	for i in Coach.SESSIONS:
		var seg := ColorRect.new()
		seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		seg.color = UIColors.TEXT if i < int(d.n) else UIColors.LINE
		seg.custom_minimum_size.y = 8
		bar.add_child(seg)
	v.add_child(bar)
	v.add_child(DuelSheet.facts([
		[I18n.t("Sessões"), I18n.t("%d de %d") % [int(d.n), Coach.SESSIONS]],
		[I18n.t("Carga"), I18n.t("Pausa · %s") % status if status != "" else "%s, +%d%%" % [load_, Coach.bonus(w.user_team(), s, hard)], UIColors.ORANGE if status != "" else UIColors.TEXT],
		[I18n.t("Ganho extra"), "+%s" % Fmt.dec(float(d.extra), 2), UIColors.GREEN if float(d.extra) > 0.0 else UIColors.TEXT]]))
	v.add_child(_tapes([
		[I18n.t("Carga"), "GhostButton", func():
			var delta := Coach.adjustment(s)
			var target := I18n.t("Intensivo") if delta > 0.0 else I18n.t("Fundamentos")
			var bill := I18n.t("Pague %s a mais. Cada sessão intensa custa 4 de condição.") % Fmt.money(delta) if delta > 0.0 else I18n.t("Receba %s de volta. As sessões restantes deixam de consumir condição extra.") % Fmt.money(-delta)
			UIManager.confirm(I18n.t("Mudar para %s?") % target, bill, I18n.t("Mudar carga"), func():
				_commit(Coach.switch_load(w, s), I18n.t("Carga ajustada."), done))],
		[I18n.t("Encerrar"), "GhostButton", func():
			UIManager.confirm(I18n.t("Encerrar o treino de %s?") % f.short_name(),
				I18n.t("Você recebe %s pelas sessões restantes e mantém os ganhos.") % Fmt.money(Coach.refund(s)), I18n.t("Encerrar"), func():
					Coach.cancel(w, s)
					_commit("", I18n.t("Horário liberado."), done))]]))
	return v


## Turmas da semana, treinos individuais e quem ainda pode entrar num. Com a coluna fixa (`look`), ela mostra o cartaz
## de quem está em foco.
static func training(w: GameWorld, c: VBoxContainer, select: Callable, look: LookColumn = null) -> void:
	var t := w.user_team()
	var done := select.bind("treino")
	var slots := Facilities.lesson_slots(t)
	var used := Coach.active(t)
	var free_coaches := []
	var reports := []
	var groups := UIKit.vbox(0)
	for l: Control in group_lines(w, done, select.bind("staff")):
		groups.add_child(l)
	c.add_child(groups)
	var lessons := UIKit.vbox(UITokens.S3)
	lessons.add_child(UIKit.section_header(I18n.t("Treino individual (%d de %d)") % [used, slots]))
	for s: Dictionary in t.staff:
		if s.has("lesson"):
			var f := w.fighter(int(s.lesson.fid))
			if f != null:
				lessons.add_child(_track(w, f, s, done))
		elif Coach.available(s, w.week) and Coach.SKILLS.has(s.role):
			free_coaches.append(s)
		if s.has("report"):
			reports.append(s)
	c.add_child(lessons)
	var roster := w.user_fighters()
	if roster.is_empty():
		lessons.add_child(UIKit.button(I18n.t("Buscar atletas"), "InkButton", func(): UIManager.switch_area("market")))
	elif used >= slots:
		if slots <= Facilities.MAX:
			lessons.add_child(ProgrammeLine.make(I18n.t("Abrir outro horário"), I18n.t("Ampliar o tatame"), select.bind("sede")))
	elif free_coaches.is_empty():
		lessons.add_child(ProgrammeLine.make(I18n.t("Sem técnico livre"), I18n.t("Contratar"), select.bind("staff")))
	else:
		var rows := UIKit.vbox(0)
		for f: Fighter in roster:
			if not Coach.mentor(t, f.id).is_empty():
				continue
			var status := Coach.paused(w, f)
			var focus := String(f.training.get("focus", "equilibrado"))
			var line := status if status != "" else I18n.t(Development.FOCUS.get(focus, {}).get("name", ""))
			var row := FightKit.fighter_row(w, f, _coaches.bind(w, f, free_coaches, done), line, UIColors.ORANGE if status != "" else Color(0, 0, 0, 0), "%d%%" % roundi(f.condition))
			if look != null:
				look.follow(row.find_child("Tap", true, false), str(f.id), sized_poster.bind(w, f))
			rows.add_child(row)
		lessons.add_child(rows)
	if not reports.is_empty():
		reports.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.report.week) > int(b.report.week))
		var box := UIKit.vbox(0)
		box.add_child(UIKit.section_header(I18n.t("Últimos ciclos")))
		box.add_child(DuelSheet.facts(reports.map(func(s: Dictionary) -> Array:
			var d: Dictionary = s.report
			return ["%s, %s" % [d.fighter, I18n.t(Fighter.ATTR_NAMES[d.skill]).to_lower()], "+%s" % Fmt.dec(float(d.extra), 2), UIColors.GREEN])))
		c.add_child(box)


## O cartaz de um atleta na altura da coluna fixa.
static func sized_poster(w: GameWorld, f: Fighter) -> Control:
	var p := AthletePoster.of_athlete(w, f)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y * 0.62, 300.0, 640.0)
	return p


static func _coaches(w: GameWorld, f: Fighter, available: Array, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_heading(I18n.t("Técnico de %s") % f.short_name()))
	var rows := UIKit.vbox(0)
	for s: Dictionary in available:
		var skills := []
		for k: String in Coach.SKILLS[s.role]:
			if Coach.can_gain(f, k):
				skills.append(k)
		if skills.is_empty():
			continue
		skills.sort_custom(func(a: String, b: String): return f.a(a) < f.a(b))
		rows.add_child(_person(FightKit.staff_portrait(s, 84, w.user_team().color1), s.name, I18n.t(StaffMarket.role_name(s.role)),
			"+%d%%" % Coach.bonus(w.user_team(), s, false), _plan.bind(w, f, s, skills, done)))
	if rows.get_child_count() == 0:
		rows.queue_free()
		v.add_child(UIKit.label(I18n.t("Não há técnico livre para uma habilidade que este atleta ainda possa desenvolver."), "", true))
	else:
		v.add_child(rows)
	UIManager.show_modal(v, true)


## Habilidades em pares de botões. O escolhido leva a fita branca.
static func _skill_grid(items: Array, now: String, pick: Callable) -> Control:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", UITokens.S1)
	grid.add_theme_constant_override(&"v_separation", UITokens.S1)
	var group := ButtonGroup.new()
	for it: Array in items:
		var b := UIKit.button(String(it[1]), "GhostButton")
		b.button_group = group
		b.toggle_mode = true
		b.button_pressed = String(it[0]) == now
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(func(): pick.call(String(it[0])))
		grid.add_child(b)
	return grid


static func _plan(w: GameWorld, f: Fighter, s: Dictionary, keys: Array, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	var t := w.user_team()
	v.add_child(_heading(I18n.t("Plano individual")))
	v.add_child(_duo(w, f, s, I18n.t("Com %s") % s.name))
	var state := {"skill": keys[0], "hard": false}
	var info := UIKit.label("", "", true)
	var go := UIKit.button("", "PrimaryButton", func():
		_commit(Coach.start(w, s, f, state.skill, state.hard), I18n.t("Treino individual agendado."), done))
	var update := func():
		var hard := bool(state.hard)
		var fee := Coach.price(s, hard)
		info.text = I18n.t("+%d%% de progresso em %s.") % [Coach.bonus(t, s, hard), I18n.t(Fighter.ATTR_NAMES[state.skill]).to_lower()]
		if hard:
			info.text += " " + I18n.t("Cada sessão custa 4 de condição. Perto da luta ou abaixo de 75%, volta à carga normal.")
		go.text = (I18n.t("Quatro sessões · %s") % Fmt.money(fee)).to_upper()
		go.disabled = t.balance < fee
		if go.disabled:
			info.text += " " + I18n.t("Caixa insuficiente.")
	v.add_child(_skill_grid(keys.map(func(k: String) -> Array: return [k, "%s  %d" % [I18n.t(Fighter.ATTR_NAMES[k]), roundi(f.a(k))]]), state.skill, func(key: String):
		state.skill = key
		update.call()))
	v.add_child(UIKit.segment([["normal", I18n.t("Fundamentos")], ["hard", I18n.t("Intensivo")]], "normal", func(key: String):
		state.hard = key == "hard"
		update.call()))
	v.add_child(info)
	var status := Coach.paused(w, f)
	if status != "":
		v.add_child(DuelSheet.warn(I18n.t("Início adiado · %s") % status))
	v.add_child(go)
	update.call()
	UIManager.show_modal(v, true)


# --- Comissão técnica --------------------------------------------------------------------

static func _course_name(d: Dictionary) -> String:
	return I18n.t(String(Assistant.ATTR_NAMES.get(d.key, "Qualidade")))


static func _course_status(d: Dictionary) -> String:
	return I18n.t("%s de %d para %d, semana %d de %d") % [_course_name(d), int(d.from), int(d.to), int(d.n), int(d.weeks)]


## O que o profissional faz nesta semana.
static func _current(w: GameWorld, s: Dictionary) -> String:
	if int(s.get("group", {}).get("week", -1)) == w.week:
		return I18n.t("Turma de %s, %d atletas") % [Classes.label(s.group.skill), s.group.rows.size()]
	if s.has("course"):
		return I18n.t("Em curso: %s") % _course_status(s.course)
	if s.has("lesson"):
		var f := w.fighter(int(s.lesson.fid))
		if f != null:
			return I18n.t("Com %s, %d de %d sessões") % [f.short_name(), int(s.lesson.n), Coach.SESSIONS]
	if s.role == "assistente":
		return I18n.t("Assistente · %d áreas delegadas") % Assistant.count_on(w)
	return I18n.t(StaffMarket.role_name(s.role))


## O cartaz do corner: quem trabalha na casa, lado a lado na cor dela.
static func crew_poster(w: GameWorld) -> Control:
	var t := w.user_team()
	if t.staff.is_empty():
		return null
	return AthletePoster.of_crew(w, t)


## Uma linha por função: quem está nela (com o que faz na semana) ou a vaga. O mercado e a academia mostram a mesma.
static func staff(w: GameWorld, c: VBoxContainer, select: Callable) -> void:
	StaffMarket.ensure_assistants(w)
	StaffMarket.ensure_late(w)
	var t := w.user_team()
	var done := select.bind("staff")
	var pair := Crew.conflict_pair(t)
	if not pair.is_empty():
		c.add_child(DuelSheet.warn(I18n.t("%s e %s não se bicam.") % [pair[0].name, pair[1].name]))
	var members := UIKit.vbox(0)
	var roles := UIKit.vbox(0)
	for role: String in StaffMarket.ORDER:
		var s := t.staff_of(role)
		if not s.is_empty():
			members.add_child(StaffRow.make(w, s, _profile.bind(w, s, done), _current(w, s)))
			continue
		var n := 0
		for candidate: Dictionary in w.staff_market:
			n += int(candidate.role == role)
		var go := UIManager.push.bind("assistant") if role == "assistente" else _candidates.bind(w, role, done)
		roles.add_child(ProgrammeLine.make(I18n.t(StaffMarket.role_name(role)), I18n.t("Contratar") if n > 0 or role == "assistente" else I18n.t("Ninguém neste mês"), go))
	if members.get_child_count() > 0:
		c.add_child(members)
	else:
		members.queue_free()
	if roles.get_child_count() > 0:
		var box := UIKit.vbox(0)
		box.add_child(UIKit.section_header(I18n.t("Vagas")))
		box.add_child(roles)
		c.add_child(box)
	else:
		roles.queue_free()


static func _profile(w: GameWorld, s: Dictionary, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_person(FightKit.staff_portrait(s, 132, w.user_team().color1), s.name, I18n.t(StaffMarket.role_name(s.role)), str(int(s.quality)), Callable()))
	v.add_child(UIKit.label(I18n.t(Crew.pers_desc(s)), "", true))
	v.add_child(DuelSheet.facts([
		[I18n.t("Idade"), Fmt.plural(int(s.age), "ano", "anos")],
		[I18n.t("Jeito"), I18n.t(Crew.pers_name(s))],
		[I18n.t("Salário semanal"), Fmt.money(s.wage)],
		[I18n.t("Na casa desde"), GameWorld.week_short(int(s.get("since", 0)))]]))
	if not Classes.keys(s).is_empty() and Classes.lead_block(w, s) == "" and not w.user_fighters().is_empty():
		v.add_child(UIKit.button(I18n.t("Montar turma"), "InkButton", group_plan.bind(w, s, done)))
	elif s.role == "assistente":
		v.add_child(UIKit.button(I18n.t("Delegar tarefas"), "InkButton", func(): UIManager.push("assistant")))
	var lines := UIKit.vbox(0)
	if s.has("group") and not Classes.keys(s).is_empty():
		lines.add_child(ProgrammeLine.make(I18n.t("Última turma"), GameWorld.week_short(int(s.group.week)), group_report.bind(w, s)))
	lines.add_child(course_control(w, s, done))
	if s.role != "assistente":
		lines.add_child(ProgrammeLine.make(I18n.t("Trocar por outro"), I18n.t("Ver candidatos"), _candidates.bind(w, s.role, done)))
	lines.add_child(ProgrammeLine.make(I18n.t("Dispensar"), Fmt.money(-2.0 * float(s.wage)), func():
		UIManager.confirm(I18n.t("Dispensar %s?") % s.name, exit_terms(s), I18n.t("Dispensar"), func():
			StaffMarket.fire(w, int(s.id))
			_commit("", I18n.t("Vaga aberta."), done))))
	v.add_child(lines)
	UIManager.show_modal(v, true)


static func exit_terms(s: Dictionary) -> String:
	var txt := I18n.t("Rescisão de %s.") % Fmt.money(2.0 * float(s.wage))
	if s.has("lesson"):
		txt += " " + I18n.t("Devolução de %s pelas aulas restantes.") % Fmt.money(Coach.refund(s))
	if s.has("course"):
		txt += " " + I18n.t("O curso em andamento será perdido.")
	return txt


## A linha do curso: fazer um, o que está em andamento, ou por que agora não dá.
static func course_control(w: GameWorld, s: Dictionary, done: Callable) -> Control:
	var title := I18n.t("Curso")
	if int(s.get("group", {}).get("week", -1)) == w.week:
		return ProgrammeLine.make(title, I18n.t("Na semana que vem"), Callable())
	if s.has("lesson"):
		return ProgrammeLine.make(title, I18n.t("Depois das sessões"), Callable())
	if s.has("course"):
		var v := UIKit.vbox(6)
		v.add_child(UIKit.label(_course_status(s.course), "H3", true))
		v.add_child(UIKit.meter(float(s.course.n) / maxf(1.0, float(s.course.weeks)) * 100.0))
		v.add_child(UIKit.label(I18n.t("Depois da formação, o salário sobe %s por semana.") % Fmt.money(float(s.course.raise)), "Small", true))
		return v
	var keys := []
	for key: String in (Assistant.ATTRS if s.role == "assistente" else ["quality"]):
		if not Coach.course(s, key).is_empty():
			keys.append(key)
	if keys.is_empty():
		return ProgrammeLine.make(title, I18n.t("Formação concluída"), Callable())
	return ProgrammeLine.make(I18n.t("Fazer curso"), I18n.t("%d de %d feitos") % [int(s.get("diplomas", 0)), Coach.LIMIT], _courses.bind(w, s, keys, done))


static func _courses(w: GameWorld, s: Dictionary, keys: Array, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_heading(I18n.t("Curso de %s") % s.name))
	var first := Coach.course(s, keys[0])
	v.add_child(DuelSheet.facts([
		[I18n.t("Duração"), Fmt.plural(int(first.weeks), "semana", "semanas")],
		[I18n.t("Salário depois do curso"), I18n.t("%s por semana") % Fmt.money(float(s.wage) + float(first.raise))]]))
	v.add_child(UIKit.label(I18n.t("O trabalho normal continua, sem aulas individuais."), "Small", true))
	var lines := UIKit.vbox(0)
	for key: String in keys:
		var d := Coach.course(s, key)
		var title := I18n.t("%s de %d para %d") % [_course_name(d), int(d.from), int(d.to)]
		lines.add_child(ProgrammeLine.make(title, Fmt.money(float(d.cost)), func():
			UIManager.confirm(I18n.t("Confirmar matrícula?"), I18n.t("%s por %s. Depois do curso, o salário sobe %s por semana.") % [title, Fmt.money(float(d.cost)), Fmt.money(d.raise)], I18n.t("Matricular"), func():
				_commit(Coach.enroll(w, s, key), I18n.t("Matrícula confirmada."), done))))
	v.add_child(lines)
	UIManager.show_modal(v, true)


static func _candidates(w: GameWorld, role: String, done: Callable) -> void:
	var v := UIKit.vbox(UITokens.S2)
	var cur := w.user_team().staff_of(role)
	v.add_child(_heading(I18n.t(StaffMarket.role_name(role))))
	v.add_child(UIKit.label(I18n.t(StaffMarket.ROLES[role].help), "", true))
	if not cur.is_empty():
		v.add_child(StaffRow.make(w, cur, Callable(), I18n.t("Na casa hoje")))
		v.add_child(UIKit.label(exit_terms(cur), "Small", true))
	var rows := UIKit.vbox(0)
	for cand: Dictionary in w.staff_market:
		if cand.role != role:
			continue
		var note := "%s, %s" % [Fmt.plural(int(cand.age), "ano", "anos"), I18n.t(Crew.pers_name(cand)).to_lower()]
		if not cur.is_empty():
			note += " · %+d" % (int(cand.quality) - int(cur.quality))
		rows.add_child(StaffRow.make(w, cand, func():
			var body := I18n.t(Crew.pers_desc(cand)) + "\n" + I18n.t("%s por semana") % Fmt.money(cand.wage) + "."
			if not cur.is_empty():
				body += "\n" + exit_terms(cur)
			UIManager.confirm(I18n.t("Contratar %s?") % cand.name, body, I18n.t("Contratar"), func():
				_commit(StaffMarket.replace_member(w, cur, cand), I18n.t("%s chegou à academia.") % cand.name, done)), note))
	if rows.get_child_count() == 0:
		rows.queue_free()
		v.add_child(UIKit.label(I18n.t("Novos candidatos no mês que vem."), "", true))
	else:
		v.add_child(UIKit.section_header(I18n.t("Candidatos do mês")))
		v.add_child(rows)
	UIManager.show_modal(v, true)


# --- Turmas ------------------------------------------------------------------------------

## As turmas desta semana: o que já foi dado, e a linha que monta a próxima.
static func group_lines(w: GameWorld, done: Callable, staff_tab: Callable) -> Array:
	var out := []
	var free := 0
	for s: Dictionary in w.user_team().staff:
		if int(s.get("group", {}).get("week", -1)) == w.week:
			out.append(ProgrammeLine.make(I18n.t("Turma de %s") % Classes.label(s.group.skill), s.name, group_report.bind(w, s)))
		elif Classes.lead_block(w, s) == "":
			free += 1
	if w.user_fighters().is_empty():
		out.append(ProgrammeLine.make(I18n.t("Turma da semana"), I18n.t("Sem atletas"), Callable()))
	elif free > 0:
		out.append(ProgrammeLine.make(I18n.t("Turma da semana"), I18n.t("Montar turma"), group_leads.bind(w, done)))
	elif out.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Turma da semana"), I18n.t("Sem técnico livre"), staff_tab))
	return out


## Com um profissional livre só, a turma dele abre direto.
static func group_leads(w: GameWorld, done: Callable) -> void:
	var free: Array = w.user_team().staff.filter(func(s: Dictionary) -> bool: return Classes.lead_block(w, s) == "")
	if free.size() == 1:
		group_plan(w, free[0], done)
		return
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_heading(I18n.t("Quem conduz a turma?")))
	var rows := UIKit.vbox(0)
	for s: Dictionary in free:
		var sub := I18n.t("%s, até %d atletas") % [I18n.t(Classes.TITLES[s.role]), Classes.capacity(w.user_team(), s)]
		rows.add_child(_person(FightKit.staff_portrait(s, 84, w.user_team().color1), s.name, sub, str(Coach.rating(s)), group_plan.bind(w, s, done)))
	if free.is_empty():
		rows.add_child(UIKit.label(I18n.t("Nenhum profissional livre nesta semana."), "", true))
	v.add_child(rows)
	UIManager.show_modal(v, true)


static func _outcome(d: Dictionary) -> String:
	var desc := []
	if float(d.gain) > 0.0:
		desc.append(I18n.t("+%s%% de um ponto") % Fmt.dec(float(d.gain) * 100.0, 1))
	if float(d.condition) != 0.0:
		desc.append(I18n.t("%+d condição") % roundi(d.condition))
	if float(d.morale) != 0.0:
		desc.append(I18n.t("%+d moral") % roundi(d.morale))
	return " · ".join(desc)


static func group_report(w: GameWorld, s: Dictionary) -> void:
	var d: Dictionary = s.group
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_heading(Classes.label(d.skill)))
	v.add_child(UIKit.label(I18n.t("Com %s, em %s, por %s.") % [s.name, GameWorld.week_short(int(d.week)), Fmt.money(d.fee)], "", true))
	var rows := UIKit.vbox(UITokens.S2)
	for r: Dictionary in d.rows:
		var f := w.fighter(int(r.id))
		rows.add_child(_person(FightKit.portrait(w, f, 72), f.display_name(), _outcome(r), "", Callable()) if f != null else _name_line(r.name, _outcome(r)))
	v.add_child(rows)
	UIManager.show_modal(v, true)


## Monta a turma: a aula, quem entra (a linha inteira marca o atleta) e quanto custa.
static func group_plan(w: GameWorld, s: Dictionary, done: Callable) -> void:
	var proposal := Classes.suggest(w, s)
	var skills := Classes.keys(s)
	var state := {"skill": proposal.get("key", skills[0]), "list": proposal.get("people", [])}
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(_heading(I18n.t(Classes.TITLES[s.role])))
	var capacity := Classes.capacity(w.user_team(), s)
	var line := UIKit.section_header("")
	var controls := []
	var err := UIKit.colored("", UIColors.ORANGE, "Small", true)
	var action := UIKit.button("", "PrimaryButton", func():
		var error := Classes.hold(w, s, state.skill, state.list)
		_commit(error, I18n.t("Turma concluída."), done)
		if error == "":
			group_report(w, s))
	var update := func():
		var count: int = state.list.size()
		(line.get_child(0) as Label).text = I18n.t("Atletas (%d de %d)") % [count, capacity]
		var total := Classes.charge(s, count)
		action.text = (I18n.t("Dar aula · %s") % Fmt.money(total) if count else I18n.t("Escolha os atletas")).to_upper()
		err.text = Classes.reason(w, s, state.skill, state.list) if count else ""
		err.visible = not err.text.is_empty()
		action.disabled = count == 0 or err.visible
		for row: Dictionary in controls:
			var f: Fighter = row.f
			var chosen: bool = state.list.has(f)
			var blocked := Classes.lock(w, f, state.skill)
			var d := Classes.forecast(w, s, f, state.skill, count + int(not chosen))
			row.btn.set_pressed_no_signal(chosen)
			row.btn.disabled = not blocked.is_empty() or (count >= capacity and not chosen)
			row.plate.queue_redraw()
			var text := blocked
			if blocked == "":
				if chosen:
					text = _outcome(d)
					if int(d.streak) > 1:
						text += I18n.t(" · %dª semana") % int(d.streak)
				else:
					text = I18n.t("Moral %d · Condição %d%%") % [roundi(f.morale), roundi(f.condition)]
			row.info.text = text
	if skills.size() > 1:
		v.add_child(_skill_grid(skills.map(func(k: String) -> Array: return [k, Classes.label(k)]), state.skill, func(k: String):
			state.skill = k
			state.list = state.list.filter(func(f: Fighter): return Classes.lock(w, f, k) == "")
			update.call()))
	v.add_child(line)
	var rows := UIKit.vbox(0)
	for f: Fighter in w.user_fighters():
		var h := UIKit.hbox(UITokens.S2)
		var names := _name_line(f.display_name(), "")
		h.add_child(FightKit.portrait(w, f, 72))
		h.add_child(names)
		var panel := UIKit.tap_row(h, Callable(), "RowPanel", true)
		var tap := panel.find_child("Tap", true, false) as Button
		tap.accessibility_name = f.display_name()
		tap.toggled.connect(func(on: bool):
			Sfx.click()
			if on and not state.list.has(f):
				state.list.append(f)
			elif not on:
				state.list.erase(f)
			update.call())
		var plate := names.get_child(0) as NamePlate
		plate.watch(tap)
		controls.append({"f": f, "info": names.get_child(1), "btn": tap, "plate": plate})
		rows.add_child(panel)
	v.add_child(rows)
	v.add_child(err)
	v.add_child(action)
	update.call()
	UIManager.show_modal(v, true)
