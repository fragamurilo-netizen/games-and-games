class_name Hud
extends CanvasLayer
## Interface do expediente: barra de cima (empresa, dia, hora, caixa, fama de chefe, velocidade),
## projetos, notícias do escritório, ficha de quem está selecionado com as ações do chefe,
## lista da equipe, janela de evento e relatório do fim do dia.

signal speed_changed(i: int)
signal select_request(id: String)
signal action_request(id: String, action: String)
signal follow_request(id: String)
signal edit_request(id: String)
signal boss_desk_request
signal hr_request
signal desk_request(desk: String)
signal chat_request(id: String)
signal next_day_request
signal event_choice(index: int)

var report_goes_home := false

const GROUPS := {"conversa": "Conversar", "elogio": "Elogiar", "cobranca": "Cobrar", "duro": "Pegar pesado",
	"pessoal": "Pessoal", "dinheiro": "Dinheiro e cargo", "demissao": "Demitir"}
const GROUP_ORDER := ["conversa", "elogio", "cobranca", "duro", "pessoal", "dinheiro", "demissao"]
const KIND_COL := {"bom": Color(0.55, 0.9, 0.6), "ruim": Color(1.0, 0.5, 0.45), "romance": Color(1.0, 0.6, 0.85),
	"segredo": Color(0.85, 0.7, 1.0), "historia": Color(0.6, 0.85, 1.0), "evento": Color(1.0, 0.85, 0.45), "info": Color(0.85, 0.87, 0.9)}

var sim: OfficeSim
var selected_id := ""
var speed_i := 1

var _top: Label
var _money: Label
var _style: Label
var _coffee_btn: Button
var _destinations: MenuButton
var _use_fixture: Button
var _leave_fixture: Button
var _speed_btns: Array = []
var _projects: VBoxContainer
var _feed: VBoxContainer
var _panel: PanelContainer
var _panel_box: VBoxContainer
var _team: PanelContainer
var _team_box: VBoxContainer
var _modal: PanelContainer
var _modal_box: VBoxContainer
var _refresh_t := 0.0
var _panel_sig := ""


func _ready() -> void:
	layer = 5
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = _theme()
	add_child(root)
	# barra de cima
	var bar := PanelContainer.new()
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.88), 0))
	root.add_child(bar)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	bar.add_child(hb)
	_top = Label.new()
	_top.add_theme_font_size_override("font_size", 19)
	hb.add_child(_top)
	_money = Label.new()
	_money.add_theme_font_size_override("font_size", 19)
	hb.add_child(_money)
	_style = Label.new()
	_style.add_theme_font_size_override("font_size", 17)
	hb.add_child(_style)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(sp)
	var team_btn := Button.new()
	team_btn.text = "Equipe"
	team_btn.pressed.connect(func() -> void: _team.visible = not _team.visible; _fill_team())
	hb.add_child(team_btn)
	var hiring := Button.new()
	hiring.text = "RH"
	hiring.tooltip_text = "H: vá à sala de RH para cuidar de vagas, candidatos e folha."
	hiring.focus_mode = Control.FOCUS_NONE
	hiring.pressed.connect(func() -> void: hr_request.emit())
	hb.add_child(hiring)
	var desk := Button.new()
	desk.text = "Voltar pra sua mesa"
	desk.pressed.connect(func() -> void: boss_desk_request.emit())
	hb.add_child(desk)
	var pc := Button.new()
	pc.text = "Seu computador"
	pc.pressed.connect(func() -> void: desk_request.emit(DeskInteractions.OWN_DESK))
	hb.add_child(pc)
	_coffee_btn = Button.new()
	_coffee_btn.visible = false
	_coffee_btn.pressed.connect(func() -> void:
		if sim != null and not modal_open() and sim.pending_event.is_empty() and not sim.day_over:
			if not sim.boss_drink_coffee():
				sim.boss_cancel_coffee())
	hb.add_child(_coffee_btn)
	_destinations = MenuButton.new()
	_destinations.text = "Locais"
	_destinations.get_popup().id_pressed.connect(func(i: int) -> void:
		if sim == null or modal_open():
			return
		var row: Dictionary = _destinations.get_popup().get_item_metadata(i)
		var why := sim.boss_go_service(row["room"], row.get("tag", ""), int(row.get("slot", -1)))
		if why != "":
			sim._feed("Não deu: " + why))
	hb.add_child(_destinations)
	_use_fixture = Button.new()
	_use_fixture.visible = false
	_use_fixture.pressed.connect(func() -> void:
		if sim != null and not modal_open():
			sim.boss_use_fixture())
	hb.add_child(_use_fixture)
	_leave_fixture = Button.new()
	_leave_fixture.visible = false
	_leave_fixture.pressed.connect(func() -> void:
		if sim != null and not modal_open():
			sim.boss_leave_fixture())
	hb.add_child(_leave_fixture)
	for i in 5:
		var b := Button.new()
		b.text = ["❚❚", "▶", "▶▶", "▶▶▶", "▶▶▶▶"][i]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(46, 0)
		b.pressed.connect(func() -> void: set_speed(i))
		hb.add_child(b)
		_speed_btns.append(b)
	# projetos
	var pp := PanelContainer.new()
	pp.position = Vector2(12, 52)
	pp.custom_minimum_size = Vector2(330, 0)
	pp.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.78)))
	root.add_child(pp)
	_projects = VBoxContainer.new()
	pp.add_child(_projects)
	# notícias
	var fp := PanelContainer.new()
	fp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	fp.position = Vector2(12, -12)
	fp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	fp.custom_minimum_size = Vector2(470, 0)
	fp.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.72)))
	root.add_child(fp)
	_feed = VBoxContainer.new()
	_feed.add_theme_constant_override("separation", 3)
	fp.add_child(_feed)
	# ficha
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_panel.offset_left = -420
	_panel.offset_top = 52
	_panel.offset_right = -10
	_panel.offset_bottom = -10
	_panel.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.9)))
	_panel.visible = false
	root.add_child(_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(sc)
	_panel_box = VBoxContainer.new()
	_panel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel_box.add_theme_constant_override("separation", 6)
	sc.add_child(_panel_box)
	# equipe
	_team = PanelContainer.new()
	_team.position = Vector2(360, 52)
	_team.custom_minimum_size = Vector2(430, 560)
	_team.add_theme_stylebox_override("panel", _box(Color(0.07, 0.08, 0.1, 0.94)))
	_team.visible = false
	root.add_child(_team)
	var tsc := ScrollContainer.new()
	tsc.custom_minimum_size = Vector2(420, 550)
	_team.add_child(tsc)
	_team_box = VBoxContainer.new()
	_team_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tsc.add_child(_team_box)
	# janela
	_modal = PanelContainer.new()
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.custom_minimum_size = Vector2(600, 0)
	_modal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_modal.grow_vertical = Control.GROW_DIRECTION_BOTH
	_modal.add_theme_stylebox_override("panel", _box(Color(0.1, 0.11, 0.14, 0.97), 14, Color(1.0, 0.8, 0.35, 0.6)))
	_modal.visible = false
	root.add_child(_modal)
	_modal_box = VBoxContainer.new()
	_modal_box.add_theme_constant_override("separation", 10)
	_modal.add_child(_modal_box)


func bind(s: OfficeSim) -> void:
	sim = s
	var menu := _destinations.get_popup()
	menu.clear()
	for site: Dictionary in sim.internal_destinations():
		if site["tag"] != "banheiro":
			menu.add_item(site["name"])
			menu.set_item_metadata(menu.item_count - 1, {"room": site["room"]})
			continue
		for tag: String in ["banheiro", "pia"]:
			var number := 0
			for slot: Dictionary in sim.layout.slots_by_tag(tag):
				if slot["room"] != site["room"]:
					continue
				number += 1
				menu.add_item("%s · %s %d" % [site["name"], "cabine" if tag == "banheiro" else "pia", number])
				menu.set_item_metadata(menu.item_count - 1, {"room": site["room"], "tag": tag, "slot": slot["i"]})
	_destinations.visible = menu.item_count > 0
	sim.feed.connect(func(_t: String, _k: String, _w: String) -> void: _fill_feed())
	sim.event_ready.connect(show_event)
	sim.day_ended.connect(show_report)
	set_speed(1)
	_fill_feed()


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.18, 0.2, 0.25)
	b.set_corner_radius_all(6)
	b.content_margin_left = 10
	b.content_margin_right = 10
	b.content_margin_top = 5
	b.content_margin_bottom = 5
	t.set_stylebox("normal", "Button", b)
	var h := b.duplicate() as StyleBoxFlat
	h.bg_color = Color(0.28, 0.31, 0.38)
	t.set_stylebox("hover", "Button", h)
	var p := b.duplicate() as StyleBoxFlat
	p.bg_color = Color(0.85, 0.62, 0.18)
	t.set_stylebox("pressed", "Button", p)
	var d := b.duplicate() as StyleBoxFlat
	d.bg_color = Color(0.13, 0.14, 0.17)
	t.set_stylebox("disabled", "Button", d)
	t.set_color("font_disabled_color", "Button", Color(0.45, 0.47, 0.5))
	var pb := StyleBoxFlat.new()
	pb.bg_color = Color(0.2, 0.22, 0.26)
	pb.set_corner_radius_all(3)
	t.set_stylebox("background", "ProgressBar", pb)
	var pf := StyleBoxFlat.new()
	pf.bg_color = Color(0.4, 0.75, 0.95)
	pf.set_corner_radius_all(3)
	t.set_stylebox("fill", "ProgressBar", pf)
	return t


func _box(c: Color, r := 10, border := Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	if border.a > 0:
		s.border_color = border
		s.set_border_width_all(2)
	return s


func set_speed(i: int) -> void:
	speed_i = i
	for k in _speed_btns.size():
		(_speed_btns[k] as Button).button_pressed = k == i
	speed_changed.emit(i)


func _process(delta: float) -> void:
	if sim == null:
		return
	_top.text = "%s   ·   Dia %d   ·   %s" % [sim.company.get("nome", ""), sim.day, sim.clock_text()]
	_money.text = "Caixa R$ %s" % OfficeSim._money(sim.money)
	_money.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6) if sim.money >= 0 else Color(1, 0.45, 0.4))
	_style.text = "Fama: %s" % sim.style_label()
	var mug := not (sim.boss.get("coffee", {}) as Dictionary).is_empty()
	_coffee_btn.visible = mug or sim._coffee_active()
	_coffee_btn.text = "Beber café" if mug else "Cancelar café"
	_coffee_btn.tooltip_text = "Xícara entregue" if mug else "Pedido de café a caminho"
	var service: Dictionary = sim.boss.get("task", {})
	var stage := str(service.get("service_stage", ""))
	_use_fixture.visible = service.get("manual", false) and stage == "at_door"
	_leave_fixture.visible = service.get("manual", false) and stage != "leaving"
	_use_fixture.text = "Lavar as mãos" if (service.get("slot", {}) as Dictionary).get("tag", "") == "pia" else "Abrir e usar cabine"
	_leave_fixture.text = "Abrir e sair" if stage in ["ready_exit", "using"] and (service.get("slot", {}) as Dictionary).get("tag", "") == "banheiro" else ("Sair" if stage == "ready_exit" else "Cancelar visita")
	_refresh_t -= delta
	if _refresh_t <= 0.0:
		_refresh_t = 0.5
		_fill_projects()
		if _panel.visible:
			_fill_panel(false)
		if _team.visible:
			_fill_team()


func _clear(c: Node) -> void:
	# tira já da árvore: só queue_free deixa o texto velho um quadro por baixo do novo
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()


func _label(text: String, size := 15, col := Color(0.9, 0.92, 0.95), wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _fill_projects() -> void:
	_clear(_projects)
	_projects.add_child(_label("Projetos", 16, Color(1, 0.82, 0.4)))
	for p: Dictionary in sim.projects:
		var left := int(p["prazo_dia"]) - sim.day
		var due := "entrega hoje" if left == 0 else ("atrasado %d dia(s)" % -left if left < 0 else "faltam %d dias" % left)
		var col := Color(1, 0.5, 0.45) if left < 0 else (Color(1, 0.85, 0.45) if left <= 1 else Color(0.85, 0.87, 0.9))
		var pl := _label("%s · %s\nR$ %s · %s" % [p["nome"], p["cliente"], OfficeSim._money(p["valor"]), due], 13, col)
		pl.custom_minimum_size = Vector2(306, 0)
		_projects.add_child(pl)
		var pb := ProgressBar.new()
		pb.max_value = float(p["pontos"])
		pb.value = float(p["feito"])
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(300, 8)
		_projects.add_child(pb)


func _fill_feed() -> void:
	if sim == null:
		return
	_clear(_feed)
	for i in mini(7, sim.log.size()):
		var it: Dictionary = sim.log[6 - i] if 6 - i < sim.log.size() else {}
		if it.is_empty():
			continue
		var l := _label("%s  %s" % [it["hora"], it["texto"]], 14, KIND_COL.get(it["tipo"], Color(0.85, 0.87, 0.9)))
		l.custom_minimum_size = Vector2(450, 0)
		_feed.add_child(l)


# ------------------------------------------------------------------ ficha

func show_person(id: String) -> void:
	selected_id = id
	_panel.visible = id != ""
	_panel_sig = ""
	_fill_panel(true)


func _bar(name: String, v: float, good_high := true) -> HBoxContainer:
	var hb := HBoxContainer.new()
	var l := _label(name, 13, Color(0.75, 0.78, 0.82), false)
	l.custom_minimum_size = Vector2(150, 0)
	hb.add_child(l)
	var pb := ProgressBar.new()
	pb.max_value = 1.0
	pb.value = v
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(210, 10)
	pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var f := StyleBoxFlat.new()
	var good := v if good_high else 1.0 - v
	f.bg_color = Color(0.9, 0.35, 0.3).lerp(Color(0.35, 0.85, 0.45), good)
	f.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", f)
	hb.add_child(pb)
	return hb


func _fill_panel(force: bool) -> void:
	var e: Employee = sim.by_id.get(selected_id)
	if e == null:
		_panel.visible = false
		return
	# só remonta se algo visível mudou (para não piscar os botões)
	var sig := "%s|%d|%d|%d|%s|%s|%d|%s|%d|%d|%s" % [e.id, int(e.v("humor") * 20), int(e.v("simpatia") * 20), e.capitulos_vistos,
		e.status, e.act.get("id", ""), e.segredos_conhecidos.size(), str(sim.boss["task"].has("acao")), int(sim.abs_min / 30.0),
		e.conhecidos.size(), e.nome + e.cargo]
	if sig == _panel_sig and not force:
		return
	_panel_sig = sig
	_clear(_panel_box)
	var head := HBoxContainer.new()
	head.add_child(_label("%s" % e.nome, 21, Color(1, 1, 1)))
	var x := Button.new()
	x.text = "✕"
	x.pressed.connect(func() -> void: select_request.emit(""))
	head.add_child(x)
	_panel_box.add_child(head)
	_panel_box.add_child(_label("%s · %d anos · R$ %s/mês" % [e.cargo, e.idade, OfficeSim._money(e.salario)], 14, Color(0.75, 0.8, 0.88)))
	var doing := "em casa"
	if e.gone():
		doing = "não trabalha mais aqui"
	elif e.status == "fora":
		doing = "fora do escritório (%s)" % e.act.get("nome", "")
	elif e.status == "saindo":
		doing = "indo embora"
	elif e.ocupado_chefe:
		doing = "falando com você"
	elif not e.act.is_empty():
		doing = str(e.act.get("nome", e.act.get("id", ""))).to_lower()
	_panel_box.add_child(_label("Agora: %s · %s" % [doing, e.feeling_word()], 14, Color(1, 0.85, 0.5)))
	var fb := HBoxContainer.new()
	var follow := Button.new()
	follow.text = "Seguir com a câmera"
	follow.pressed.connect(func() -> void: follow_request.emit(e.id))
	fb.add_child(follow)
	var edit := Button.new()
	edit.text = "Editar ficha"
	edit.tooltip_text = "Abre o criador de NPCs com esta pessoa (o jogo pausa)."
	edit.pressed.connect(func() -> void: edit_request.emit(e.id))
	fb.add_child(edit)
	_panel_box.add_child(fb)
	if e.present() and not e.gone():
		var chat := Button.new()
		chat.text = "Conversar por texto"
		chat.tooltip_text = "Chegue perto da pessoa em uma área comum."
		chat.pressed.connect(func() -> void: chat_request.emit(e.id))
		_panel_box.add_child(chat)

	if not e.gone() and e.mesa != "":
		var workstation := Button.new()
		workstation.text = "Ver computador e objetos da mesa"
		workstation.pressed.connect(func() -> void: desk_request.emit(e.mesa))
		_panel_box.add_child(workstation)
	_panel_box.add_child(_bar("Humor", e.v("humor")))
	_panel_box.add_child(_bar("Estresse", e.v("estresse"), false))
	_panel_box.add_child(_bar("Energia", e.v("energia")))
	_panel_box.add_child(_bar("Motivação", e.v("motivacao")))
	_panel_box.add_child(_bar("Satisfação", e.v("satisfacao")))
	_panel_box.add_child(_bar("Gosta de você", e.v("simpatia")))
	_panel_box.add_child(_bar("Respeita você", e.v("respeito")))
	_panel_box.add_child(_bar("Medo de você", e.v("medo"), false))
	_panel_box.add_child(_bar("Habilidade", e.habilidade))
	# ações
	if e.present() and e.status != "saindo":
		_panel_box.add_child(_label("O que você faz?", 16, Color(1, 0.82, 0.4)))
		var by_group: Dictionary = {}
		for a: Dictionary in DB.boss_actions.values():
			var g := str(a.get("grupo", "conversa"))
			if not by_group.has(g):
				by_group[g] = []
			by_group[g].append(a)
		for g: String in GROUP_ORDER:
			if not by_group.has(g):
				continue
			_panel_box.add_child(_label(GROUPS.get(g, g), 13, Color(0.65, 0.7, 0.78)))
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 6)
			for a: Dictionary in by_group[g]:
				var why := sim.can_act(e, str(a["id"]))
				if why.begins_with("não se aplica"):
					continue
				var b := Button.new()
				b.text = str(a["nome"])
				b.tooltip_text = str(a.get("desc", "")) + ("" if why == "" else "\n(" + why + ")")
				b.disabled = why != ""
				if g == "demissao" or a["id"] in ["xingar", "humilhar", "ameacar", "cortar_salario"]:
					b.add_theme_color_override("font_color", Color(1, 0.6, 0.55))
				if g == "pessoal" and a["id"] in ["flertar", "sair_junto"]:
					b.add_theme_color_override("font_color", Color(1, 0.7, 0.88))
				var aid := str(a["id"])
				b.pressed.connect(func() -> void: action_request.emit(e.id, aid))
				flow.add_child(b)
			_panel_box.add_child(flow)
	# personalidade
	_panel_box.add_child(_label("Jeito", 16, Color(1, 0.82, 0.4)))
	var words: Array = []
	for t: String in DB.traits:
		var v := e.t(t)
		var td: Dictionary = DB.traits[t]
		if v >= 0.68:
			words.append(str(td.get("alto", t)))
		elif v <= 0.32:
			words.append(str(td.get("baixo", t)))
	_panel_box.add_child(_label(", ".join(PackedStringArray(words)) if not words.is_empty() else "equilibrado(a)", 14))
	# vida fora daqui: o RH sabe o básico, o resto você descobre conversando
	_panel_box.add_child(_label("Quem é", 16, Color(1, 0.82, 0.4)))
	var all_facts := e.life_facts(true)
	var shown := 0
	for f: Array in all_facts:
		if f[0] in e.conhecidos or f[0] == "estado_civil":
			_panel_box.add_child(_label("• " + str(f[1]), 14, Color(0.82, 0.9, 0.82)))
			shown += 1
	var acc: Array = e.aparencia.get("acessorios", [])
	if not acc.is_empty():
		var names: Array = []
		for a: String in acc:
			names.append(str(((DB.details.get("acessorios", {}) as Dictionary).get(a, {}) as Dictionary).get("nome", a)).to_lower())
		_panel_box.add_child(_label("• Usa " + ", ".join(PackedStringArray(names)), 13, Color(0.7, 0.75, 0.8)))
	var missing := all_facts.size() - shown
	if missing > 0:
		_panel_box.add_child(_label("Você ainda não sabe %d %s da vida %s. Pergunte." % [missing, "coisa" if missing == 1 else "coisas", "dela" if e.sexo == "f" else "dele"], 13, Color(0.55, 0.6, 0.66)))
	_panel_box.add_child(_label("História", 16, Color(1, 0.82, 0.4)))
	_panel_box.add_child(_label(e.historia, 14))
	for i in e.capitulos_vistos:
		_panel_box.add_child(_label("• " + str(e.capitulos[i]["texto"]), 14, Color(0.6, 0.85, 1.0)))
	if e.capitulos_vistos < e.capitulos.size():
		_panel_box.add_child(_label("Tem mais para contar, se confiar em você.", 13, Color(0.55, 0.6, 0.66)))
	var known: Array = []
	for s: Dictionary in e.segredos:
		if str(s["id"]) in e.segredos_conhecidos:
			known.append(s)
	if not known.is_empty():
		_panel_box.add_child(_label("O que você sabe", 16, Color(0.85, 0.7, 1.0)))
		for s: Dictionary in known:
			var done := str(s["id"]) in e.segredos_resolvidos
			_panel_box.add_child(_label("• %s%s" % [s["texto"], " (confessou)" if done else ""], 14, Color(0.85, 0.7, 1.0)))
	# relações
	var rels: Array = []
	for k: String in e.relacoes:
		var o: Employee = sim.by_id.get(k)
		if o == null or o.gone():
			continue
		var r: Dictionary = e.relacoes[k]
		rels.append([absf(float(r["amizade"])) + float(r["atracao"]) * 1.5, o, r])
	rels.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	if not rels.is_empty():
		_panel_box.add_child(_label("Relações", 16, Color(1, 0.82, 0.4)))
		for i in mini(5, rels.size()):
			var o: Employee = rels[i][1]
			var r: Dictionary = rels[i][2]
			var am := float(r["amizade"])
			var w := "melhor amigo(a)" if am > 60 else ("amigo(a)" if am > 25 else ("não suporta" if am < -45 else ("não vai com a cara" if am < -15 else "colega")))
			if float(r["atracao"]) > 45:
				w += ", gosta de %s" % ("dela" if o.sexo == "f" else "dele")
			var bt := Button.new()
			bt.text = "%s: %s" % [o.apelido, OfficeSim.gtext(w, e.sexo == "f")]
			bt.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var oid := o.id
			bt.pressed.connect(func() -> void: select_request.emit(oid))
			_panel_box.add_child(bt)
	if e.caso:
		_panel_box.add_child(_label("Vocês estão tendo um caso.", 14, Color(1, 0.6, 0.85)))
	if not e.memoria.is_empty():
		_panel_box.add_child(_label("Lembra de", 16, Color(1, 0.82, 0.4)))
		for i in mini(5, e.memoria.size()):
			_panel_box.add_child(_label("Dia %d: %s" % [e.memoria[i]["dia"], e.memoria[i]["texto"]], 13, Color(0.75, 0.78, 0.82)))


func _fill_team() -> void:
	_clear(_team_box)
	_team_box.add_child(_label("Equipe (%d)" % sim.active_staff().size(), 18, Color(1, 0.82, 0.4)))
	var list := sim.active_staff()
	list.sort_custom(func(a: Employee, b: Employee) -> bool: return a.v("satisfacao") < b.v("satisfacao"))
	for e in list:
		var b := Button.new()
		var where := "presente" if e.present() else ("fora" if e.status == "fora" else "em casa")
		b.text = "%s · %s · %s · %s" % [e.apelido, e.cargo, e.feeling_word(), where]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_color", Color(1, 0.55, 0.5).lerp(Color(0.6, 0.95, 0.65), e.v("satisfacao")))
		var id := e.id
		b.pressed.connect(func() -> void: select_request.emit(id); _team.visible = false)
		_team_box.add_child(b)


# ------------------------------------------------------------------ janelas

func show_event(ev: Dictionary) -> void:
	_clear(_modal_box)
	_modal_box.add_child(_label(str(ev["titulo"]), 22, Color(1, 0.85, 0.45)))
	_modal_box.add_child(_label(str(ev["texto"]), 16))
	for i in (ev["escolhas"] as Array).size():
		var ch: Dictionary = ev["escolhas"][i]
		var b := Button.new()
		b.text = str(ch["texto"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var idx := i
		b.pressed.connect(func() -> void:
			_modal.visible = false
			event_choice.emit(idx))
		_modal_box.add_child(b)
	_modal.visible = true


func show_report(r: Dictionary, notice := "") -> void:
	_clear(_modal_box)
	_modal_box.add_child(_label("Fim do dia %d" % int(r["dia"]), 24, Color(1, 0.85, 0.45)))
	var lines := PackedStringArray()
	lines.append("Entrou: R$ %s    Salários do dia: R$ %s    Outros custos: R$ %s" % [OfficeSim._money(r["receita"]), OfficeSim._money(r["salarios"]), OfficeSim._money(r["custos"])])
	lines.append("Caixa: R$ %s" % OfficeSim._money(r["dinheiro"]))
	lines.append("Humor da equipe: %d%%    Satisfação: %d%%    Sua fama: %s" % [int(float(r["humor"]) * 100), int(float(r["satisfacao"]) * 100), sim.style_label()])
	_modal_box.add_child(_label("\n".join(lines), 16))
	for k: String in ["entregues", "atrasados", "saidas", "fatos"]:
		var arr: Array = r.get(k, [])
		if arr.is_empty():
			continue
		var title: String = {"entregues": "Entregues", "atrasados": "Atrasados", "saidas": "Quem saiu", "fatos": "Depois do expediente"}[k]
		_modal_box.add_child(_label("%s: %s" % [title, ", ".join(PackedStringArray(arr))], 15, Color(1, 0.6, 0.55) if k in ["atrasados", "saidas"] else Color(0.7, 0.95, 0.75)))
	var performance: Array = r.get("staff_performance", [])
	if not performance.is_empty():
		var details := Button.new()
		details.text = "Ver desempenho por pessoa"
		details.toggle_mode = true
		_modal_box.add_child(details)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(0, 180)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.visible = false
		_modal_box.add_child(scroll)
		var results := VBoxContainer.new()
		results.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(results)
		results.add_child(_label("Tempo em trabalho · pontos aplicados ao projeto (não inclui validações)", 13))
		for person: Dictionary in performance:
			var line := "%s  ·  %.0f min  ·  %.2f pts" % [str(person.get("name", "")),
				float(person.get("work_minutes", 0.0)), float(person.get("applied_points", 0.0))]
			if person.get("left_early", false): line += "  ·  saída antecipada"
			elif person.get("overtime", false): line += "  ·  hora extra"
			results.add_child(_label(line, 14))
		details.toggled.connect(func(opened: bool) -> void:
			scroll.visible = opened
			details.text = "Ocultar desempenho por pessoa" if opened else "Ver desempenho por pessoa")
	if int(r.get("queixas", 0)) > 0:
		_modal_box.add_child(_label("Queixas no RH hoje: %d" % int(r["queixas"]), 15, Color(1, 0.55, 0.5)))
	if sim.money < 0:
		_modal_box.add_child(_label("O caixa está negativo. O banco cobra juros e a equipe já desconfia.", 15, Color(1, 0.5, 0.45)))
	if not notice.is_empty():
		var warning := _label(notice, 16, Color(1.0, 0.72, 0.54))
		warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		warning.custom_minimum_size.x = 520.0
		_modal_box.add_child(warning)
	var b := Button.new()
	b.text = "Sair do expediente" if report_goes_home else "Começar o dia %d" % (int(r["dia"]) + 1)
	b.pressed.connect(func() -> void:
		_modal.visible = false
		next_day_request.emit())
	_modal_box.add_child(b)
	_modal.visible = true


func dismiss_report() -> void:
	_modal.visible = false


func show_checkpoint_block(message: String) -> void:
	_clear(_modal_box)
	_modal_box.add_child(_label("Campanha pausada", 24, Color(1.0, 0.85, 0.5)))
	var note := _label(message, 16)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 520.0
	_modal_box.add_child(note)
	_modal.visible = true


func modal_open() -> bool:
	return _modal.visible


func over_ui(p: Vector2) -> bool:
	for c: Control in [_panel, _team, _modal]:
		if c.visible and c.get_global_rect().has_point(p):
			return true
	return p.y < 46
