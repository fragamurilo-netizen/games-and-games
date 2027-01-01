class_name HubKit
extends RefCounted
## As peças do Início nos dois papéis: o cartaz da próxima luta, o que espera decisão, a equipe, a parede de
## cartazes do mundo, o recorte do Combate e as linhas do programa. Em pé tudo fica numa coluna; deitado e no
## computador, o que se olha vai para a esquerda e o que se resolve, para a direita.

const Circuit := preload("res://scripts/systems/circuit.gd")
const Desk := preload("res://scripts/ui/season_desk.gd")
const ProjectsPanel := preload("res://scripts/ui/screens/projects_screen.gd")
const Secretary := preload("res://scripts/systems/assistant_desk.gd")

enum { LOOK, ACT }

## O que o toque faz em cada pendência, na ponta da linha.
const VERB := {"offer": "Responder", "offer_set": "Comparar", "talk": "Conversar", "renew": "Renovar", "incident": "Decidir", "decision": "Decidir",
	"swap": "Decidir", "rival": "Responder", "reality": "Escolher", "camp": "Montar", "book_div": "Marcar", "org_event": "Montar", "night": "Abrir"}


static func wide() -> bool:
	return UILayout.viewport.x >= 1000.0 and UILayout.viewport.x > UILayout.viewport.y * 1.15


## `parts` = [[LOOK ou ACT, nó], ...] na ordem do celular em pé.
static func arrange(c: VBoxContainer, parts: Array) -> void:
	c.add_theme_constant_override(&"separation", 22)
	if not wide():
		for part: Array in parts:
			if part[1] != null:
				c.add_child(part[1])
		return
	var row := UIKit.hbox(36)
	var cols := [UIKit.vbox(22), UIKit.vbox(18)]
	for i in 2:
		cols[i].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cols[i].size_flags_stretch_ratio = 1.62 if i == 0 else 1.0
		row.add_child(cols[i])
	for part: Array in parts:
		if part[1] != null:
			cols[part[0]].add_child(part[1])
	c.add_child(row)


static func poster(w: GameWorld, b: Bout, ev: FightEvent, go: Callable) -> Control:
	var p := FightPoster.of_bout(w, b, ev).open(go)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var tall := UILayout.viewport.y
	p.custom_minimum_size.y = clampf(tall * 0.47, 290.0, 520.0) if wide() else clampf(tall * 0.445, 480.0, 590.0)
	return p


## Sem luta marcada: a foto do treino, rasgada, e o recado em letra de cartaz.
static func idle(words: String, key := "carreira") -> Control:
	var box := Control.new()
	box.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.42 if wide() else 0.33), 270.0, 460.0)
	var photo := InkPhoto.new()
	photo.torn = Vector4(0, 8, 0, 12)
	photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(photo)
	photo.paste(MenuShots.photo(key), MenuShots.focus(key), false)
	var line := PosterLabel.make(words, 74, Color.WHITE, 112.0)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.offset_left = 20
	line.offset_right = -20
	line.offset_top = -92
	line.offset_bottom = -22
	box.add_child(line)
	return box


## Fitas lado a lado debaixo do cartaz: [[texto, estilo, ação], ...]. Nenhuma é vermelha: a tecla do tempo já é.
static func tapes(list: Array) -> Control:
	var row := UIKit.hbox(UITokens.S2)
	for it: Array in list:
		var b := UIKit.button(String(it[0]), String(it[1]), it[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 54 if AppSettings.only_3d() else UITokens.H_BUTTON_SM
		b.clip_text = true
		row.add_child(b)
	return row


## O passo da vez dos primeiros passos: o que fazer e a fita que leva até lá.
static func guide(w: GameWorld, refresh: Callable) -> Control:
	if not Tutorial.active(w):
		return null
	var step := Tutorial.current(w)
	var v := UIKit.vbox(4)
	var head := UIKit.section_header(I18n.t("Primeiros passos · %d de %d") % [Tutorial.done_count(w) + 1, Tutorial.steps(w).size()], I18n.t("Pular"), func():
		UIManager.confirm("Pular os primeiros passos?", "", "Pular", func():
			Tutorial.skip(w)
			GameManager.save_now()
			refresh.call()))
	v.add_child(head)
	var row := UIKit.hbox(UITokens.S2)
	var words := UIKit.label(String(step[1]), "", true)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	var dest := String(step[4])
	if dest != "":
		var go := UIKit.button(String(step[3]), "InkButton", func(): TutorialKit._go(w, dest))
		go.custom_minimum_size.y = UITokens.H_BUTTON_SM
		row.add_child(go)
	v.add_child(row)
	return v


## O que espera decisão. Proposta de luta vem em papel de ingresso, com a resposta embaixo; o resto é uma linha.
static func pending(w: GameWorld, refresh: Callable, limit: int, skip: Array = []) -> Control:
	var all := Inbox.pending(w)
	var list := all.filter(func(m: Dictionary) -> bool: return not skip.has(String(m.get("key", "")).get_slice(":", 0)))
	if list.is_empty():
		return null
	var v := UIKit.vbox(0)
	v.add_child(UIKit.section_header(I18n.t("Para resolver"), I18n.t("Todas (%d)") % all.size() if all.size() > limit else I18n.t("Caixa de entrada"), UIManager.push.bind("inbox")))
	var tickets := 0
	for m: Dictionary in list.slice(0, limit):
		var t := _ticket(w, m, refresh) if String(m["act"]) == "offer" and tickets < 2 else null
		if t != null:
			tickets += 1
			if v.get_child_count() > 1:
				v.add_child(UIKit.gap(8))
			v.add_child(t)
			v.add_child(UIKit.gap(10))
			continue
		v.add_child(ProgrammeLine.say(I18n.t(String(m["t"])), I18n.t(String(VERB.get(String(m["act"]), "Ver"))), InboxKit.run.bind(w, m, refresh)))
	return v


static func _ticket(w: GameWorld, m: Dictionary, refresh: Callable) -> Control:
	var offer := InboxKit._offer(w, InboxKit._arg_id(m))
	if offer.is_empty():
		return null
	var paper := FightTicket.of_offer(w, offer)
	if paper == null:
		return null
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "RowOverlay"
	tap.accessibility_name = I18n.t(String(m["t"]))
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		Sfx.click()
		InboxKit.run(w, m, refresh))
	paper.add_child(tap)
	var v := UIKit.vbox(6)
	v.add_child(paper)
	var answers := []
	for spec: Dictionary in InboxKit.buttons(w, m, refresh):
		if spec.text != "Detalhes":
			answers.append([spec.text, InboxKit.card_style(spec.style), spec.cb])
	v.add_child(tapes(answers))
	return v


## A equipe numa faixa: o rosto, o nome e só a situação que muda a semana.
static func team(w: GameWorld, people: Array, title: String, action: String, go: Callable) -> Control:
	if people.is_empty():
		return null
	var v := UIKit.vbox(4)
	v.add_child(UIKit.section_header(title, action, go))
	var strip := _strip(v)
	for f: Fighter in people:
		strip.add_child(_face(w, f))
	return v


static func _strip(v: VBoxContainer) -> HBoxContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(12)
	sc.add_child(h)
	v.add_child(sc)
	return h


static func _face(w: GameWorld, f: Fighter) -> Control:
	var state := situation(w, f)
	return face(w, f, f.short_name(), state[0], state[1], UIManager.push.bind("fighter", {"id": f.id}))


## Rosto, uma linha forte e a situação. Sem atleta (cinturão vago), fica o lugar dele.
static func face(w: GameWorld, f: Fighter, strong: String, state: String, tint: Color, go: Callable) -> Control:
	var px := 124
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = px
	if f != null:
		v.add_child(FightKit.cutout(w, f, px, false, 1.08))
	else:
		var hole := Control.new()
		hole.custom_minimum_size = Vector2(px, px)
		hole.draw.connect(func(): hole.draw_texture_rect(Portraits.SILHOUETTE, Rect2(Vector2(6, 12), Vector2(px - 12, px - 12)), false, Color(1, 1, 1, 0.16)))
		v.add_child(hole)
	var name_l := UIKit.fit_font(UIKit.label(strong, "Section"), 17)
	name_l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name_l)
	var sub := UIKit.fit_font(UIKit.colored(state, tint, "Small"), 15)
	sub.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := UIKit.tap_row(v, go)
	row.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	row.find_child("Tap", true, false).accessibility_name = "%s, %s" % [f.display_name() if f != null else strong, state]
	return row


## Uma palavra ou duas: lesão, suspensão, a luta marcada, o cansaço, ou livre.
static func situation(w: GameWorld, f: Fighter) -> Array:
	if not f.injury.is_empty():
		return [I18n.t("Lesão · %d sem.") % int(f.injury["weeks"]), UIColors.RED]
	var out := maxi(f.suspension, int(f.dope.get("left", 0)))
	if out > 0:
		return [I18n.t("Suspenso · %d sem.") % out, UIColors.RED]
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		var left := b.week - w.week
		return [I18n.t("Luta hoje") if left <= 0 else I18n.t("Luta em %d sem.") % left, UIColors.TEXT]
	if f.team_id < 0:
		return [Matchmaker.division_short(f.division), UIColors.MUTED]
	if f.condition < 75.0:
		return [I18n.t("Cansaço · %d%%") % roundi(f.condition), UIColors.ORANGE]
	return [I18n.t("Livre"), UIColors.MUTED]


## Parede de cartazes: as próximas noites do mundo, uma por liga enquanto der.
static func wall(w: GameWorld, skip: FightEvent, limit := 8) -> Control:
	var picks: Array = []
	var rest: Array = []
	var seen := {}
	for ev: FightEvent in Circuit.cards(w, "all", false):
		if ev == skip:
			continue
		var b := Circuit.spotlight(w, ev)
		if b == null or w.fighter(b.a) == null or w.fighter(b.b) == null:
			continue
		var look := OrgLook.of_event(w, ev)
		var key := "%s|%s" % [look.get("key", ""), look.get("name", "")]
		if seen.has(key):
			rest.append([ev, b])
		else:
			seen[key] = true
			picks.append([ev, b])
		if picks.size() >= limit:
			break
	picks.append_array(rest.slice(0, maxi(0, limit - picks.size())))
	if picks.is_empty():
		return null
	picks.sort_custom(func(x: Array, y: Array) -> bool: return x[0].week < y[0].week)
	var v := UIKit.vbox(8)
	v.add_child(UIKit.section_header(I18n.t("Pelo mundo"), I18n.t("Ligas"), UIManager.push.bind("competicao")))
	var strip := _strip(v)
	for pick: Array in picks:
		var ev: FightEvent = pick[0]
		var p := FightPoster.of_bout(w, pick[1], ev, true).open(UIManager.push.bind("event", {"id": ev.id}))
		p.custom_minimum_size = Vector2(186, 250)
		strip.add_child(p)
	return v


## A manchete da semana no Combate.
static func clip(w: GameWorld) -> Control:
	var stories: Array = Combate.latest(w).get("a", [])
	if stories.is_empty():
		return null
	return NewsClip.of_story(w, stories[0], UIManager.push.bind("combate"))


static func index(lines: Array) -> Control:
	var v := UIKit.vbox(0)
	var rule := ColorRect.new()
	rule.color = UIColors.LINE
	rule.custom_minimum_size.y = 3
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rule)
	v.add_child(UIKit.gap(6))
	for l: Variant in lines:
		if l != null:
			v.add_child(l)
	return v


## As linhas que os dois papéis têm.
static func common(w: GameWorld, refresh: Callable) -> Array:
	var goals := Season.items(w)
	var done := goals.filter(func(g: Dictionary) -> bool: return bool(Season.progress(w, g).ok)).size()
	var score := I18n.t("%d de %d metas") % [done, goals.size()] if not goals.is_empty() else Season.meter_short(w)
	var lines: Array = []
	var goal := Scenarios.line(w)
	if goal != "":
		lines.append(ProgrammeLine.say(goal, "", UIManager.push.bind("season")))
	lines.append(ProgrammeLine.make(I18n.t("Temporada %d") % w.year(), score, desk.bind(w, refresh)))
	lines.append(ProgrammeLine.make(I18n.t("Projetos da casa"), ProjectsPanel.summary(w), UIManager.push.bind("projects")))
	var who := Secretary.secretary(w)
	lines.append(ProgrammeLine.make(I18n.t("Assistente"), String(who.name) if not who.is_empty() else I18n.t("Contratar"), UIManager.push.bind("assistant")))
	return lines


## A mesa da temporada numa folha: metas, verba e oportunidades da semana.
static func desk(w: GameWorld, refresh: Callable, goal := "", event_id := -1) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.section_header(I18n.t("Temporada %d") % w.year()))
	var d := Desk.new()
	v.add_child(d)
	d.setup(w, func(g: String, ev: int):
		UIManager.close_modal()
		refresh.call()
		desk(w, refresh, g, ev), goal, event_id)
	UIManager.show_modal(v, true)
