extends RefCounted
## Folhas da academia compartilhadas com o perfil do assistente. O estado de seleção
## pertence à folha, o save só muda na confirmação.
const Coach := preload("res://scripts/systems/coaching.gd")


static func _heading(text: String) -> HBoxContainer:
	var h := UIKit.hbox(8)
	var title := UIKit.fit_font(UIKit.label(text, "Section"), 21)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(title)
	h.add_child(UIKit.icon_button("close", UIManager.close_modal, I18n.t("Fechar")))
	return h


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


static func _name_line(title: String, subtitle: String) -> VBoxContainer:
	var v := UIKit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var label := UIKit.fit_font(UIKit.label(title, "H3"), 18)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(label)
	v.add_child(UIKit.label(subtitle, "Small", true))
	return v


static func _person(head: Control, title: String, subtitle: String, right: String, cb: Callable) -> Control:
	var row := UIKit.hbox(12)
	row.add_child(head)
	row.add_child(_name_line(title, subtitle))
	if right != "":
		var end := UIKit.label(right, "Caps")
		end.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(end)
	if cb.is_valid():
		row.add_child(UIKit.icon_rect("forward", 18, UIColors.DIM))
		return UIKit.tap_row(row, cb)
	return row


static func _duo(w: GameWorld, f: Fighter, s: Dictionary) -> Control:
	var h := UIKit.hbox(8)
	h.add_child(FightKit.cutout(w, f, 108))
	h.add_child(_name_line(f.short_name(), I18n.t("Com %s") % s.name))
	var coach := FightKit.staff_portrait(s, 100, w.user_team().color1)
	coach.cutout = true
	h.add_child(coach)
	return h


static func _track(w: GameWorld, f: Fighter, s: Dictionary, done: Callable) -> Control:
	var d: Dictionary = s.lesson
	return UIKit.ink_card(func(v: VBoxContainer):
		var status := Coach.paused(w, f)
		var hard := bool(d.hard) and Coach.can_push(w, f)
		var method := I18n.t("Intensivo") if hard else I18n.t("Fundamentos")
		if status != "":
			method = I18n.t("Pausa · %s") % status
		elif bool(d.hard) and not hard:
			method = I18n.t("Carga reduzida")
		if status.is_empty():
			method += "  ·  +%d%%" % Coach.bonus(w.user_team(), s, hard)
		v.add_child(UIKit.label("%s  ·  %s" % [I18n.t(Fighter.ATTR_NAMES[d.skill]), method], "Caps", true))
		v.add_child(_duo(w, f, s))
		var bar := UIKit.hbox(6)
		for i in Coach.SESSIONS:
			var seg := ColorRect.new()
			seg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			seg.color = UIColors.L_RED if i < int(d.n) else UIColors.LINE
			seg.custom_minimum_size.y = 8
			bar.add_child(seg)
		v.add_child(bar)
		v.add_child(UIKit.kv(I18n.t("%d de %d sessões") % [int(d.n), Coach.SESSIONS], I18n.t("Ganho extra +%s") % Fmt.dec(float(d.extra), 2)))
		var row := UIKit.hbox(8)
		var athlete := UIKit.button(I18n.t("Ver atleta"), "GhostButton", func(): UIManager.push("fighter", {"id": f.id}))
		athlete.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(athlete)
		var change := UIKit.button(I18n.t("Carga"), "GhostButton", func():
			var delta := Coach.adjustment(s)
			var target := I18n.t("Intensivo") if delta > 0.0 else I18n.t("Fundamentos")
			var bill := I18n.t("Pague %s a mais. Cada sessão intensa custa 4 de condição.") % Fmt.money(delta) if delta > 0.0 else I18n.t("Receba %s de volta. As sessões restantes deixam de consumir condição extra.") % Fmt.money(-delta)
			UIManager.confirm(I18n.t("Mudar para %s?") % target, bill, I18n.t("Mudar carga"), func():
				_commit(Coach.switch_load(w, s), I18n.t("Carga ajustada."), done)))
		change.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(change)
		var stop := UIKit.button(I18n.t("Encerrar"), "GhostButton", func():
			UIManager.confirm(I18n.t("Encerrar o treino de %s?") % f.short_name(),
				I18n.t("Você recebe %s pelas sessões restantes e mantém os ganhos.") % Fmt.money(Coach.refund(s)), I18n.t("Encerrar"), func():
					Coach.cancel(w, s)
					_commit("", I18n.t("Horário liberado."), done)))
		stop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(stop)
		v.add_child(row))


static func training(w: GameWorld, c: VBoxContainer, select: Callable) -> void:
	var t := w.user_team()
	var done := select.bind("treino")
	var slots := Facilities.lesson_slots(t)
	var used := Coach.active(t)
	var free_coaches := []
	var reports := []
	c.add_child(UIKit.section_header(I18n.t("Treino individual · %d/%d") % [used, slots]))
	for s: Dictionary in t.staff:
		if s.has("lesson"):
			var f := w.fighter(int(s.lesson.fid))
			if f != null:
				c.add_child(_track(w, f, s, done))
		elif Coach.available(s) and Coach.SKILLS.has(s.role):
			free_coaches.append(s)
		if s.has("report"):
			reports.append(s)
	var roster := w.user_fighters()
	if roster.is_empty():
		c.add_child(UIKit.button(I18n.t("Buscar atletas"), "InkButton", func(): UIManager.switch_area("market")))
	elif used >= slots:
		if slots <= Facilities.MAX:
			c.add_child(UIKit.menu_group([UIKit.menu_row("plus", I18n.t("Abrir outro horário"), I18n.t("Ampliar o tatame"), select.bind("casa"))]))
	elif free_coaches.is_empty():
		c.add_child(UIKit.menu_group([UIKit.menu_row("users", I18n.t("Contratar técnico"), I18n.t("Sem técnicos livres para aulas"), select.bind("staff"))]))
	else:
		if used == 0:
			c.add_child(UIKit.ink_card(func(v: VBoxContainer):
				v.add_child(UIKit.label(I18n.t("Quatro sessões, uma habilidade"), "Section", true))
				v.add_child(UIKit.label(I18n.t("O atleta treina com o mesmo técnico toda semana. Lesão, folga, camp fora e semana da luta pausam o ciclo."), "Small", true))))
		c.add_child(UIKit.section_header(I18n.t("Escolher atleta")))
		var rows := []
		for f: Fighter in roster:
			if not Coach.mentor(t, f.id).is_empty():
				continue
			var status := Coach.paused(w, f)
			var line := I18n.t("Condição %d%%") % roundi(f.condition)
			var focus := String(f.training.get("focus", "equilibrado"))
			line += "  ·  " + (status if status != "" else I18n.t(Development.FOCUS.get(focus, {}).get("name", "")))
			rows.append(_person(FightKit.portrait(w, f, 74), f.display_name(), line, "", _coaches.bind(w, f, free_coaches, done)))
		if not rows.is_empty():
			c.add_child(UIKit.menu_group(rows))
	if not reports.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Último ciclo de cada técnico")))
		reports.sort_custom(func(a: Dictionary, b: Dictionary): return int(a.report.week) > int(b.report.week))
		var recap := UIKit.card("Card", 10)
		for s: Dictionary in reports:
			var d: Dictionary = s.report
			recap.add_child(_person(FightKit.staff_portrait(s, 60, t.color1), d.fighter,
				"%s  ·  %s" % [s.name, GameWorld.week_short(int(d.week))], "%s +%s" % [I18n.t(Fighter.ATTR_NAMES[d.skill]), Fmt.dec(float(d.extra), 2)], Callable()))
		c.add_child(UIKit.card_panel(recap))


static func _coaches(w: GameWorld, f: Fighter, available: Array, done: Callable) -> void:
	var v := UIKit.vbox(14)
	v.add_child(_heading(I18n.t("Técnico de %s") % f.short_name()))
	var rows := []
	for s: Dictionary in available:
		var skills := []
		for k: String in Coach.SKILLS[s.role]:
			if Coach.can_gain(f, k):
				skills.append(k)
		if skills.is_empty():
			continue
		skills.sort_custom(func(a: String, b: String): return f.a(a) < f.a(b))
		var label := I18n.t(StaffMarket.role_name(s.role))
		rows.append(_person(FightKit.staff_portrait(s, 76, w.user_team().color1), s.name, label,
			"+%d%%" % Coach.bonus(w.user_team(), s, false), _plan.bind(w, f, s, skills, done)))
	if rows.is_empty():
		v.add_child(UIKit.label(I18n.t("Não há técnico livre para uma habilidade que este atleta ainda possa desenvolver."), "Muted", true))
	else:
		v.add_child(UIKit.label(I18n.t("Bônus de treino com carga normal"), "Small"))
		v.add_child(UIKit.menu_group(rows))
	UIManager.show_modal(v, true)


static func _plan(w: GameWorld, f: Fighter, s: Dictionary, keys: Array, done: Callable) -> void:
	var v := UIKit.vbox(12)
	var t := w.user_team()
	v.add_child(_heading(I18n.t("Plano individual")))
	v.add_child(_duo(w, f, s))
	v.add_child(UIKit.label(I18n.t("Habilidade") + "  ·  " + Facilities.level_name(Coach.room(s), Facilities.level(t, Coach.room(s))), "Caps", true))
	var state := {"skill": keys[0], "hard": false}
	var quote := UIKit.label("", "H3", true)
	var info := UIKit.label("", "Small", true)
	var go := UIKit.button("", "InkButton", func():
		_commit(Coach.start(w, s, f, state.skill, state.hard), I18n.t("Treino individual agendado."), done))
	var update := func():
		var hard := bool(state.hard)
		var fee := Coach.price(s, hard)
		quote.text = I18n.t("+%d%% de progresso em %s") % [Coach.bonus(t, s, hard), I18n.t(Fighter.ATTR_NAMES[state.skill])]
		info.text = I18n.t("Uma sessão semanal, sem desgaste extra.") if not hard else I18n.t("−4 de condição por sessão. Volta à carga normal no treino leve, abaixo de 75% ou a duas semanas da luta.")
		go.text = (I18n.t("Quatro sessões · %s") % Fmt.money(fee)).to_upper()
		go.disabled = t.balance < fee
		if go.disabled:
			info.text += "  " + I18n.t("Caixa insuficiente.")
	var grid := GridContainer.new()
	grid.columns = 2
	var group := ButtonGroup.new()
	for key: String in keys:
		var btn := UIKit.button("%s  %d" % [I18n.t(Fighter.ATTR_NAMES[key]), roundi(f.a(key))], "GhostButton")
		btn.button_group = group
		btn.toggle_mode = true
		btn.button_pressed = key == state.skill
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func():
			state.skill = key
			update.call())
		grid.add_child(btn)
	v.add_child(grid)
	v.add_child(UIKit.segment([["normal", I18n.t("Fundamentos")], ["hard", I18n.t("Intensivo")]], "normal", func(key: String):
		state.hard = key == "hard"
		update.call()))
	v.add_child(quote)
	v.add_child(info)
	var status := Coach.paused(w, f)
	if status != "":
		v.add_child(UIKit.colored(I18n.t("Início adiado · %s") % status, UIColors.ORANGE, "Small"))
	v.add_child(go)
	update.call()
	UIManager.show_modal(v, true)


static func _course_name(d: Dictionary) -> String:
	return I18n.t(String(Assistant.ATTR_NAMES.get(d.key, "Qualidade")))


static func _course_status(d: Dictionary) -> String:
	return I18n.t("%s %d → %d  ·  %d/%d sem.") % [_course_name(d), int(d.from), int(d.to), int(d.n), int(d.weeks)]


static func _current(w: GameWorld, s: Dictionary) -> String:
	if s.has("course"):
		return I18n.t(StaffMarket.role_name(s.role)) + "\n" + _course_status(s.course)
	if s.has("lesson"):
		var f := w.fighter(int(s.lesson.fid))
		if f != null:
			return I18n.t(StaffMarket.role_name(s.role)) + "\n" + I18n.t("%s · %d/%d sessões") % [f.short_name(), int(s.lesson.n), Coach.SESSIONS]
	if s.role == "assistente":
		return I18n.t("Assistente · %d áreas delegadas") % Assistant.count_on(w)
	return I18n.t(StaffMarket.role_name(s.role))


static func staff(w: GameWorld, c: VBoxContainer, select: Callable) -> void:
	var t := w.user_team()
	var done := select.bind("staff")
	c.add_child(UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(UIKit.label(I18n.t("Comissão técnica"), "Section"))
		v.add_child(UIKit.kv(I18n.t("Folha semanal"), Fmt.money(t.weekly_wages())))
		v.add_child(UIKit.kv(I18n.t("Clima"), I18n.t(Crew.climate_label(t.climate))))
		v.add_child(UIKit.bar(t.climate, 100, Crew.climate_color(t.climate), 8))
		var pair := Crew.conflict_pair(t)
		if not pair.is_empty():
			v.add_child(UIKit.colored(I18n.t("%s e %s não se bicam.") % [pair[0].name, pair[1].name], UIColors.ORANGE, "Small", true))))
	var members := []
	var roles := []
	for role: String in StaffMarket.ORDER:
		var s := t.staff_of(role)
		if not s.is_empty():
			members.append(_person(FightKit.staff_portrait(s, 80, t.color1), s.name, _current(w, s),
				I18n.t("Nível %d") % int(s.quality), _profile.bind(w, s, done)))
			continue
		var entry := INF
		for candidate: Dictionary in w.staff_market:
			if candidate.role == role:
				entry = minf(entry, float(candidate.wage))
		if entry == INF:
			continue
		var cb := _candidates.bind(w, role, done)
		if role == "assistente":
			cb = func(): UIManager.push("assistant")
		roles.append(UIKit.menu_row("plus", I18n.t(StaffMarket.role_name(role)), I18n.t("A partir de %s por semana") % Fmt.money(entry), cb))
	if not members.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Na casa · %d") % t.staff.size()))
		c.add_child(UIKit.menu_group(members))
	if not roles.is_empty():
		c.add_child(UIKit.section_header(I18n.t("Vagas abertas")))
		c.add_child(UIKit.menu_group(roles))


static func _profile(w: GameWorld, s: Dictionary, done: Callable) -> void:
	var v := UIKit.vbox(12)
	v.add_child(_heading(I18n.t(StaffMarket.role_name(s.role))))
	v.add_child(_person(FightKit.staff_portrait(s, 108, w.user_team().color1), s.name,
		I18n.t("%d anos  ·  %s") % [int(s.age), I18n.t(Crew.pers_name(s))], I18n.t("Nível %d") % int(s.quality), Callable()))
	v.add_child(UIKit.label(I18n.t(Crew.pers_desc(s)), "Small", true))
	v.add_child(UIKit.kv(I18n.t("Salário semanal"), Fmt.money(s.wage)))
	v.add_child(UIKit.kv(I18n.t("Na casa desde"), GameWorld.week_short(int(s.get("since", 0)))))
	v.add_child(UIKit.separator())
	v.add_child(course_control(w, s, done))
	if s.role == "assistente":
		v.add_child(UIKit.button(I18n.t("Delegar e ver candidatos"), "InkButton", func(): UIManager.push("assistant")))
	else:
		v.add_child(UIKit.button(I18n.t("Comparar candidatos"), "GhostButton", _candidates.bind(w, s.role, done), "swap"))
	v.add_child(UIKit.button(I18n.t("Dispensar"), "TextButton", func():
		UIManager.confirm(I18n.t("Dispensar %s?") % s.name, exit_terms(s), I18n.t("Dispensar"), func():
			StaffMarket.fire(w, int(s.id))
			_commit("", I18n.t("Vaga aberta."), done))))
	UIManager.show_modal(v, true)


static func exit_terms(s: Dictionary) -> String:
	var txt := I18n.t("Rescisão de %s.") % Fmt.money(2.0 * float(s.wage))
	if s.has("lesson"):
		txt += " " + I18n.t("Devolução de %s pelas aulas restantes.") % Fmt.money(Coach.refund(s))
	if s.has("course"):
		txt += " " + I18n.t("O curso em andamento será perdido.")
	return txt


static func course_control(w: GameWorld, s: Dictionary, done: Callable) -> Control:
	var v := UIKit.vbox(8)
	if s.has("lesson"):
		v.add_child(UIKit.label(_current(w, s), "H3", true))
		v.add_child(UIKit.label(I18n.t("Conclua as sessões individuais antes de iniciar um curso."), "Small", true))
	elif s.has("course"):
		v.add_child(UIKit.label(_course_status(s.course), "H3", true))
		v.add_child(UIKit.bar(float(s.course.n), float(s.course.weeks), UIColors.ACCENT))
		v.add_child(UIKit.label(I18n.t("Aumento após a formação · %s por semana") % Fmt.money(float(s.course.raise)), "Small", true))
	else:
		var count := int(s.get("diplomas", 0))
		var keys := []
		for key: String in (Assistant.ATTRS if s.role == "assistente" else ["quality"]):
			if not Coach.course(s, key).is_empty():
				keys.append(key)
		if keys.is_empty():
			v.add_child(UIKit.label(I18n.t("Formação concluída"), "Caps"))
		else:
			v.add_child(UIKit.button(I18n.t("Fazer curso · %d/%d concluídos") % [count, Coach.LIMIT], "GhostButton", _courses.bind(w, s, keys, done), "book"))
	return v


static func _courses(w: GameWorld, s: Dictionary, keys: Array, done: Callable) -> void:
	var v := UIKit.vbox(12)
	v.add_child(_heading(I18n.t("Formação profissional")))
	var first := Coach.course(s, keys[0])
	v.add_child(_person(FightKit.staff_portrait(s, 94, w.user_team().color1), s.name,
		I18n.t("%d semanas sem dar aulas individuais") % int(first.weeks), "", Callable()))
	v.add_child(UIKit.kv(I18n.t("Salário após o curso"), I18n.t("%s por semana") % Fmt.money(float(s.wage) + float(first.raise))))
	v.add_child(UIKit.label(I18n.t("O trabalho normal continua durante o curso."), "Small", true))
	for key: String in keys:
		var d := Coach.course(s, key)
		var title := "%s  ·  %d → %d" % [_course_name(d), int(d.from), int(d.to)]
		var fee := I18n.t("US$ %s") % Fmt.thousands(int(d.cost))
		var cb := func():
			UIManager.confirm(I18n.t("Confirmar matrícula?"), I18n.t("%s por %s. Depois do curso, o salário sobe %s por semana.") % [title, fee, Fmt.money(d.raise)], I18n.t("Matricular"), func():
				_commit(Coach.enroll(w, s, key), I18n.t("Matrícula confirmada."), done))
		v.add_child(UIKit.menu_row("book", title, fee, cb))
	UIManager.show_modal(v, true)


static func _candidates(w: GameWorld, role: String, done: Callable) -> void:
	var v := UIKit.vbox(12)
	var t := w.user_team()
	var cur := t.staff_of(role)
	v.add_child(_heading(I18n.t(StaffMarket.role_name(role))))
	v.add_child(UIKit.label(I18n.t(StaffMarket.ROLES[role].help), "Small", true))
	if not cur.is_empty():
		v.add_child(UIKit.label(I18n.t("Na casa · %s · nível %d") % [cur.name, int(cur.quality)], "H3", true))
		v.add_child(UIKit.label(exit_terms(cur), "Small", true))
	var any := false
	for cand: Dictionary in w.staff_market:
		if cand.role != role:
			continue
		any = true
		var caption := I18n.t("%s por semana") % Fmt.money(cand.wage)
		var note := I18n.t("Nível %d  ·  %s") % [int(cand.quality), I18n.t(Crew.pers_name(cand))]
		if not cur.is_empty():
			note = I18n.t("Nível %d (%+d)  ·  %s") % [int(cand.quality), int(cand.quality) - int(cur.quality), I18n.t(Crew.pers_name(cand))]
		var cb := func():
			var body := note + "\n" + I18n.t(Crew.pers_desc(cand)) + "\n" + caption + "."
			if not cur.is_empty():
				body += "\n" + exit_terms(cur)
			UIManager.confirm(I18n.t("Contratar %s?") % cand.name, body, I18n.t("Contratar"), func():
				_commit(StaffMarket.replace_member(w, cur, cand), I18n.t("%s chegou à academia.") % cand.name, done))
		v.add_child(_person(FightKit.staff_portrait(cand, 82, t.color1), cand.name, note + "\n" + caption, "", cb))
	if not any:
		v.add_child(UIKit.label(I18n.t("Novos candidatos no mês que vem."), "Muted", true))
	UIManager.show_modal(v, true)
