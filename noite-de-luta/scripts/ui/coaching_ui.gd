extends RefCounted
## Folhas da academia compartilhadas com o perfil do assistente. O estado de seleção
## pertence à folha, o save só muda na confirmação.
const Classes := preload("res://scripts/systems/gym_classes.gd")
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
	c.add_child(group_entry(w, done, select.bind("staff")))
	c.add_child(UIKit.section_header(I18n.t("Treino individual · %d/%d") % [used, slots]))
	for s: Dictionary in t.staff:
		if s.has("lesson"):
			var f := w.fighter(int(s.lesson.fid))
			if f != null:
				c.add_child(_track(w, f, s, done))
		elif Coach.available(s, w.week) and Coach.SKILLS.has(s.role):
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
			c.add_child(UIKit.label(I18n.t("Quatro sessões semanais com um técnico."), "Small", true))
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
	if int(s.get("group", {}).get("week", -1)) == w.week:
		return I18n.t("Turma · %s · %d atletas") % [Classes.label(s.group.skill), s.group.rows.size()]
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
		var line := UIKit.hbox(6)
		var free := 0
		for s: Dictionary in t.staff:
			if Classes.lead_block(w, s) == "":
				free += 1
			if line.get_child_count() < 6:
				var face := FightKit.staff_portrait(s, 76, t.color1)
				face.cutout = true
				line.add_child(face)
		if line.get_child_count() > 0:
			v.add_child(line)
		v.add_child(UIKit.kv(I18n.t("Folha semanal"), Fmt.money(t.weekly_wages())))
		v.add_child(UIKit.kv(I18n.t("Livres para turmas"), str(free)))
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
	if not Classes.keys(s).is_empty():
		if Classes.lead_block(w, s) == "" and not w.user_fighters().is_empty():
			v.add_child(UIKit.button(I18n.t("Montar turma"), "InkButton", group_plan.bind(w, s, done)))
		if s.has("group"):
			v.add_child(UIKit.button(I18n.t("Última turma · %s") % GameWorld.week_short(int(s.group.week)), "GhostButton", group_report.bind(w, s)))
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
	if int(s.get("group", {}).get("week", -1)) == w.week:
		v.add_child(UIKit.label(I18n.t("Novo horário na próxima semana"), "Small"))
	elif s.has("lesson"):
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
		if not cur.is_empty():
			var delta := float(cand.wage) - float(cur.wage)
			caption += "  ·  " + ("+" if delta > 0.0 else "") + Fmt.money(delta)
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


static func group_entry(w: GameWorld, done: Callable, staff: Callable) -> Control:
	var t := w.user_team()
	var completed := []
	var free := []
	for s: Dictionary in t.staff:
		if int(s.get("group", {}).get("week", -1)) == w.week:
			completed.append(s)
		elif Classes.lead_block(w, s) == "":
			free.append(s)
	return UIKit.ink_card(func(v: VBoxContainer):
		v.add_child(UIKit.label(I18n.t("Turmas da semana"), "Section"))
		if not completed.is_empty():
			for s: Dictionary in completed:
				var label := I18n.t("%s · %s") % [Classes.label(s.group.skill), s.name]
				var btn := UIKit.button(label, "GhostButton", group_report.bind(w, s))
				btn.clip_text = true
				v.add_child(btn)
		if not free.is_empty() and not w.user_fighters().is_empty():
			var line := UIKit.hbox(4)
			for s: Dictionary in free.slice(0, 5):
				var face := FightKit.staff_portrait(s, 84, t.color1)
				face.cutout = true
				line.add_child(face)
			v.add_child(line)
			v.add_child(UIKit.button(I18n.t("Montar turma"), "GhostButton", group_leads.bind(w, done)))
		elif free.is_empty():
			v.add_child(UIKit.button(I18n.t("Ver comissão"), "GhostButton", staff))
		else:
			v.add_child(UIKit.label(I18n.t("Aguardando o primeiro atleta"), "Small")))


static func group_leads(w: GameWorld, done: Callable) -> void:
	var v := UIKit.vbox(12)
	v.add_child(_heading(I18n.t("Quem conduz a turma?")))
	var rows := []
	for s: Dictionary in w.user_team().staff:
		if Classes.lead_block(w, s) != "":
			continue
		var sub := I18n.t("%s · até %d atletas") % [I18n.t(Classes.TITLES[s.role]), Classes.capacity(w.user_team(), s)]
		rows.append(_person(FightKit.staff_portrait(s, 78, w.user_team().color1), s.name, sub,
			I18n.t("Nível %d") % Coach.rating(s), group_plan.bind(w, s, done)))
	if not rows.is_empty():
		v.add_child(UIKit.menu_group(rows))
	else:
		v.add_child(UIKit.label(I18n.t("Nenhum profissional livre nesta semana."), "Small", true))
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
	var v := UIKit.vbox(12)
	v.add_child(_heading(Classes.label(d.skill)))
	v.add_child(_person(FightKit.staff_portrait(s, 92, w.user_team().color1), s.name,
		GameWorld.week_short(int(d.week)), Fmt.money(d.fee), Callable()))
	for r: Dictionary in d.rows:
		var f := w.fighter(int(r.id))
		v.add_child(UIKit.separator())
		if f != null:
			v.add_child(_person(FightKit.portrait(w, f, 64), f.display_name(), _outcome(r), "", Callable()))
		else:
			v.add_child(_name_line(r.name, _outcome(r)))
	v.add_child(UIKit.button(I18n.t("Concluir"), "InkButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


static func group_plan(w: GameWorld, s: Dictionary, done: Callable) -> void:
	var proposal := Classes.suggest(w, s)
	var skills := Classes.keys(s)
	var state := {"skill": proposal.get("key", skills[0]), "list": proposal.get("people", [])}
	var v := UIKit.vbox(12)
	v.add_child(_heading(I18n.t(Classes.TITLES[s.role])))
	var capacity := Classes.capacity(w.user_team(), s)
	var place := Classes.room(s)
	var room := Facilities.level_name(place, Facilities.level(w.user_team(), place))
	v.add_child(_person(FightKit.staff_portrait(s, 86, w.user_team().color1), s.name, I18n.t(room), "", Callable()))
	var line := UIKit.label("", "Caps", true)
	var controls := []
	var people := w.user_fighters()
	var err := UIKit.colored("", UIColors.ORANGE, "Small", true)
	var action := UIKit.button("", "InkButton", func():
		var error := Classes.hold(w, s, state.skill, state.list)
		_commit(error, I18n.t("Turma concluída."), done)
		if error == "":
			group_report(w, s))
	var update := func():
		var count: int = state.list.size()
		line.text = I18n.t("Atletas · %d/%d vagas") % [count, capacity]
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
		var grid := GridContainer.new()
		grid.columns = 2
		var switch := ButtonGroup.new()
		for k: String in skills:
			var b := UIKit.button(Classes.label(k), "GhostButton")
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.toggle_mode = true
			b.button_group = switch
			b.button_pressed = k == state.skill
			b.pressed.connect(func():
				state.skill = k
				state.list = state.list.filter(func(f: Fighter): return Classes.lock(w, f, k) == "")
				update.call())
			grid.add_child(b)
		v.add_child(grid)
	v.add_child(line)
	for f: Fighter in people:
		var h := UIKit.hbox(12)
		var names := _name_line(f.display_name(), "")
		h.add_child(FightKit.portrait(w, f, 68))
		h.add_child(names)
		var toggle := CheckBox.new()
		toggle.custom_minimum_size = Vector2(68, 68)
		toggle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		toggle.toggled.connect(func(on: bool):
			if on and not state.list.has(f):
				state.list.append(f)
			elif not on:
				state.list.erase(f)
			update.call())
		h.add_child(toggle)
		controls.append({"f": f, "info": names.get_child(1), "btn": toggle})
		v.add_child(h)
	v.add_child(UIKit.label(I18n.t("Uma turma por semana. A cada semana seguida, o mesmo treino rende mais, até a quarta."), "Small", true))
	v.add_child(err)
	v.add_child(action)
	update.call()
	UIManager.show_modal(v, true)
