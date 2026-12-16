class_name Hud
extends CanvasLayer
## Interface da partida. Visual próprio: painéis escuros translúcidos, cantos arredondados,
## tipografia Barlow (condensada nos números), um acento coral do pôr do sol de Porto Aurora.
##   · minimapa arredondado que gira com a câmera (ruas, quarteirões, prédios, mar), com o
##     jogador, táxi chamado, polícia e destino; nome da rua/lugar em cima
##   · hora, data, dinheiro e estrelas de procurado no canto de cima
##   · avisos à esquerda (crime em vermelho, dinheiro em verde), dica de tecla embaixo
##   · arma/munição ou velocímetro e vida no canto de baixo
##   · dossiê da pessoa espiada no binóculo, menu de destino do táxi, pausa com os comandos

const ACCENT := Color("ff6b4a")
const TEAL := Color("3cc8c0")
const PANEL := Color(0.05, 0.06, 0.08, 0.78)
const TXT := Color(0.95, 0.95, 0.93)
const DIM := Color(0.72, 0.74, 0.76)
const KIND_COL := {"crime": Color("ff4d5a"), "dinheiro": Color("58d68d"), "info": Color(0.9, 0.9, 0.9), "arma": Color("f5b041"), "missao": ACCENT}

var game: Node
var f_cond: Font
var f_body: Font
var f_med: Font
var root: Control
var map: MiniMap
var map_view: SubViewport
var lbl_place: Label
var lbl_time: Label
var lbl_date: Label
var lbl_money: Label
var stars: Stars
var toasts: VBoxContainer
var prompt_box: HBoxContainer
var lbl_weapon: Label
var lbl_ammo: Label
var lbl_speed: Label
var lbl_unit: Label
var health_bar: ProgressBar
var breath_bar: ProgressBar      # fôlego na água (some em terra quando cheio)
var dossier: PanelContainer
var dossier_body: VBoxContainer
var taxi_panel: PanelContainer
var taxi_list: VBoxContainer
var pause: Control
var intro: Control
var bubbles: Control
var dialogue: DialogueBox             # retrato + fala dos personagens da história
var _bubble_pool: Array = []
var _money_shown := -1
var _dossier_id := -1


func setup(g: Node) -> void:
	game = g
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	f_cond = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_med = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	bubbles = Control.new()
	bubbles.set_anchors_preset(Control.PRESET_FULL_RECT)
	bubbles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bubbles)
	_build_map()
	_build_status()
	_build_toasts()
	_build_prompt()
	_build_weapon()
	_build_dossier()
	_build_taxi()
	_build_pause()
	_build_intro()
	dialogue = DialogueBox.new()
	root.add_child(dialogue)
	dialogue.setup(f_cond, f_body, f_med)
	Bus.money_changed.connect(func(_m: int) -> void: _bump_money())


# ------------------------------------------------------------------ peças

static func panel_style(radius := 10, col := PANEL, border := Color(1, 1, 1, 0.07)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(1)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	s.anti_aliasing = true
	return s


func label(text: String, font: Font, size: int, col := TXT, shadow := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 2)
		l.add_theme_constant_override("shadow_outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _build_map() -> void:
	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	holder.position = Vector2(36, -36 - 236)
	holder.size = Vector2(340, 236)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(holder)
	map_view = SubViewport.new()
	map_view.size = Vector2i(340, 236)
	map_view.transparent_bg = true
	map_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(map_view)
	map = MiniMap.new()
	map.size = Vector2(340, 236)
	map.game = game
	map_view.add_child(map)
	map.build_image()
	var tr := TextureRect.new()
	tr.texture = map_view.get_texture()
	tr.size = Vector2(340, 236)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
uniform vec2 size = vec2(340.0, 236.0);
uniform float radius = 18.0;
uniform vec4 border : source_color = vec4(1.0, 1.0, 1.0, 0.16);
float sd_round(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = sd_round(p, size * 0.5 - 1.0, radius);
	vec4 c = texture(TEXTURE, UV);
	float inside = 1.0 - smoothstep(-0.8, 0.8, d);
	float edge = 1.0 - smoothstep(0.0, 1.4, abs(d + 1.2));
	vec3 rgb = mix(c.rgb, border.rgb, edge * border.a * 3.0);
	float vig = smoothstep(0.0, -40.0, d);
	COLOR = vec4(rgb * mix(0.82, 1.0, vig), max(c.a, 0.92) * inside);
}"""
	var m := ShaderMaterial.new()
	m.shader = sh
	tr.material = m
	holder.add_child(tr)
	lbl_place = label("", f_med, 26, TXT)
	lbl_place.position = Vector2(4, -40)
	lbl_place.size = Vector2(600, 36)
	holder.add_child(lbl_place)
	health_bar = ProgressBar.new()
	health_bar.show_percentage = false
	health_bar.position = Vector2(0, 244)
	health_bar.size = Vector2(340, 7)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.5)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = Color("58d68d")
	fg.set_corner_radius_all(4)
	health_bar.add_theme_stylebox_override("background", bg)
	health_bar.add_theme_stylebox_override("fill", fg)
	holder.add_child(health_bar)
	breath_bar = ProgressBar.new()
	breath_bar.show_percentage = false
	breath_bar.position = Vector2(0, 256)
	breath_bar.size = Vector2(340, 5)
	breath_bar.max_value = 1.0
	breath_bar.step = 0.0
	var bbg := bg.duplicate() as StyleBoxFlat
	var bfg := fg.duplicate() as StyleBoxFlat
	bfg.bg_color = Color("5dade2")
	breath_bar.add_theme_stylebox_override("background", bbg)
	breath_bar.add_theme_stylebox_override("fill", bfg)
	breath_bar.visible = false
	holder.add_child(breath_bar)


func _build_status() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.position = Vector2(-420, 28)
	box.size = Vector2(384, 200)
	box.alignment = BoxContainer.ALIGNMENT_BEGIN
	box.add_theme_constant_override("separation", -6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	stars = Stars.new()
	stars.custom_minimum_size = Vector2(384, 34)
	box.add_child(stars)
	lbl_time = label("07:00", f_cond, 64)
	lbl_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_time)
	lbl_date = label("", f_med, 22, DIM)
	lbl_date.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_date)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 12)
	box.add_child(sp)
	lbl_money = label("R$ 0", f_cond, 40, Color("7ee0a1"))
	lbl_money.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_money)


func _build_toasts() -> void:
	toasts = VBoxContainer.new()
	toasts.position = Vector2(36, 32)
	toasts.size = Vector2(520, 400)
	toasts.add_theme_constant_override("separation", 8)
	toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toasts)


func _build_prompt() -> void:
	prompt_box = HBoxContainer.new()
	prompt_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_box.position = Vector2(-500, -128)
	prompt_box.size = Vector2(1000, 54)
	prompt_box.alignment = BoxContainer.ALIGNMENT_CENTER
	prompt_box.add_theme_constant_override("separation", 26)
	prompt_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_box)


func _build_weapon() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.position = Vector2(-420, -170)
	box.size = Vector2(384, 140)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", -8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	lbl_speed = label("", f_cond, 72)
	lbl_speed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_speed)
	lbl_unit = label("", f_med, 22, DIM)
	lbl_unit.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_unit)
	lbl_weapon = label("PUNHOS", f_cond, 34)
	lbl_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_weapon)
	lbl_ammo = label("", f_med, 22, DIM)
	lbl_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(lbl_ammo)


func _build_dossier() -> void:
	dossier = PanelContainer.new()
	dossier.add_theme_stylebox_override("panel", panel_style(14))
	dossier.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	dossier.position = Vector2(-446, -250)
	dossier.custom_minimum_size = Vector2(410, 0)
	dossier.visible = false
	dossier.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dossier)
	dossier_body = VBoxContainer.new()
	dossier_body.add_theme_constant_override("separation", 4)
	dossier.add_child(dossier_body)


func _build_taxi() -> void:
	taxi_panel = PanelContainer.new()
	taxi_panel.add_theme_stylebox_override("panel", panel_style(14))
	taxi_panel.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	taxi_panel.position = Vector2(36, -220)
	taxi_panel.custom_minimum_size = Vector2(430, 0)
	taxi_panel.visible = false
	root.add_child(taxi_panel)
	taxi_list = VBoxContainer.new()
	taxi_list.add_theme_constant_override("separation", 2)
	taxi_panel.add_child(taxi_list)


func _build_pause() -> void:
	pause = Control.new()
	pause.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause.visible = false
	root.add_child(pause)
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.78)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause.add_child(bg)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.position = Vector2(-520, -380)
	col.size = Vector2(1040, 760)
	col.add_theme_constant_override("separation", 6)
	pause.add_child(col)
	var title := label("CIDADES VIVAS", f_cond, 92, TXT)
	col.add_child(title)
	var bar := ColorRect.new()
	bar.color = ACCENT
	bar.custom_minimum_size = Vector2(120, 6)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	col.add_child(bar)
	var sub := label("Porto Aurora  ·  cidade 1 de 5", f_med, 30, DIM)
	col.add_child(sub)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 26)
	col.add_child(sp)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	var keys := [
		["WASD", "Andar / dirigir"], ["Shift", "Correr"], ["C", "Agachar (sem barulho)"], ["E", "Interagir / segure para arrombar"],
		["F", "Entrar, roubar ou sair do veículo"], ["T", "Chamar táxi"], ["B", "Binóculo (espiar e ver o dossiê)"], ["Q / R", "Girar a câmera"],
		["Roda", "Zoom"], ["1 2 3", "Punhos, pé de cabra, pistola"], ["Clique", "Bater / atirar"], ["Botão dir.", "Mirar"],
		["Espaço", "Freio de mão / pular corrida"], ["H", "Buzina"], ["G", "Sirene (viatura)"], ["Esc", "Pausa"],
	]
	for k: Array in keys:
		grid.add_child(_keycap(k[0]))
		var l := label(k[1], f_body, 22, DIM, false)
		l.custom_minimum_size = Vector2(320, 0)
		grid.add_child(l)
	var sp2 := Control.new()
	sp2.custom_minimum_size = Vector2(0, 30)
	col.add_child(sp2)
	var hint := label("Esc para voltar  ·  F10 para sair do jogo", f_med, 26, TXT)
	col.add_child(hint)


func _build_intro() -> void:
	intro = Control.new()
	intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(intro)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_CENTER)
	col.position = Vector2(-600, -150)
	col.size = Vector2(1200, 300)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	intro.add_child(col)
	var t := label("PORTO AURORA", f_cond, 128, TXT)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(t)
	var s := label("", f_med, 32, Color(1, 1, 1, 0.85))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.name = "sub"
	col.add_child(s)
	intro.modulate.a = 0.0


func show_intro(city_name: String, sub: String) -> void:
	(intro.get_child(0).get_child(0) as Label).text = city_name.to_upper()
	(intro.get_child(0).get_node("sub") as Label).text = sub
	var tw := create_tween()
	tw.tween_property(intro, "modulate:a", 1.0, 1.2)
	tw.tween_interval(3.0)
	tw.tween_property(intro, "modulate:a", 0.0, 1.5)


func _keycap(k: String) -> PanelContainer:
	var pc := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1, 1, 1, 0.08)
	s.border_color = Color(1, 1, 1, 0.85)
	s.set_border_width_all(2)
	s.set_corner_radius_all(6)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	pc.add_theme_stylebox_override("panel", s)
	var l := label(k, f_cond, 24, TXT, false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pc.add_child(l)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return pc


# ------------------------------------------------------------------ API

func toast(text: String, kind := "info") -> void:
	var pc := PanelContainer.new()
	var s := panel_style(8)
	s.border_color = KIND_COL.get(kind, TXT)
	s.border_width_left = 5
	s.border_width_top = 0
	s.border_width_right = 0
	s.border_width_bottom = 0
	s.content_margin_left = 18
	pc.add_theme_stylebox_override("panel", s)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, f_body, 24, TXT, false)
	pc.add_child(l)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toasts.add_child(pc)
	pc.modulate.a = 0.0
	var tw := pc.create_tween()
	tw.tween_property(pc, "modulate:a", 1.0, 0.2)
	tw.tween_interval(4.5)
	tw.tween_property(pc, "modulate:a", 0.0, 0.6)
	tw.tween_callback(pc.queue_free)
	while toasts.get_child_count() > 5:
		toasts.get_child(0).queue_free()
		toasts.remove_child(toasts.get_child(0))


func set_prompt(text: String) -> void:
	for c in prompt_box.get_children():
		c.queue_free()
	if text == "":
		return
	for part in text.split("     "):
		var kv := part.split("  ", true, 1)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		if kv.size() == 2:
			hb.add_child(_keycap(kv[0]))
			hb.add_child(label(kv[1], f_body, 26, TXT))
		else:
			hb.add_child(label(part, f_body, 26, DIM))
		prompt_box.add_child(hb)


func mark_taxi(t: Vehicle) -> void:
	map.taxi = t


func show_taxi_menu(open: bool, options: Array) -> void:
	taxi_panel.visible = open
	for c in taxi_list.get_children():
		c.queue_free()
	if not open:
		return
	taxi_list.add_child(label("TÁXI  ·  para onde?", f_cond, 34, TXT, false))
	var bar := ColorRect.new()
	bar.color = Color("f4d03f")
	bar.custom_minimum_size = Vector2(70, 4)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	taxi_list.add_child(bar)
	var p: Player = game.player
	for i in options.size():
		var o: Dictionary = options[i]
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		hb.add_child(_keycap(str(i + 1)))
		hb.add_child(label(o["nome"], f_body, 24, TXT, false))
		var fare := 6 + int(p.global_position.distance_to(o["pos"]) * 0.035)
		var lf := label("R$ %d" % fare, f_med, 22, DIM, false)
		lf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lf.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(lf)
		taxi_list.add_child(hb)


func _input(ev: InputEvent) -> void:
	# com a caixa de fala aberta, interagir avança a fala (e não abre porta nem pega objeto)
	if dialogue and dialogue.visible and ev.is_action_pressed("interagir"):
		dialogue.advance()
		get_viewport().set_input_as_handled()


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("pausar"):
		if taxi_panel.visible and game.player.mode == Player.TAXI:
			game.player._taxi_leave()
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
	elif ev.is_action_pressed("sair") and get_tree().paused:
		get_tree().quit()


func toggle_pause() -> void:
	pause.visible = not pause.visible
	get_tree().paused = pause.visible


func show_person(p: Person) -> void:
	if p == null:
		dossier.visible = false
		_dossier_id = -1
		return
	dossier.visible = true
	if _dossier_id == p.id and Engine.get_process_frames() % 20 != 0:
		return
	_dossier_id = p.id
	for c in dossier_body.get_children():
		c.queue_free()
	var sim: SimWorld = game.sim
	var name_l := label(p.full_name().to_upper(), f_cond, 38, TXT, false)
	dossier_body.add_child(name_l)
	var job_name := "Sem emprego" if p.age >= 18 else ("Estudante" if p.age >= 6 else "Criança")
	var jd: Dictionary = DB.jobs.get(p.job, {})
	if not jd.is_empty():
		job_name = String(jd.get("nome", p.job))
	if p.job == "" and p.age >= 62:
		job_name = "Aposentad" + ("o" if p.sex == "m" else "a")
	var region: RegionSim = game.region if p.has_meta("regiao") else null
	if p.has_meta("regiao") and jd.is_empty() and p.job != "" and p.job != "aposentado":
		job_name = p.job.capitalize() if p.job != "estudante" else "Estudante"
	var sub := "%d anos  ·  %s  ·  %.2f m" % [p.age, job_name, float(p.looks.get("altura", 1.7))]
	if p.nick != "":
		sub = "\"%s\"  ·  " % p.nick + sub
	dossier_body.add_child(label(sub, f_med, 22, ACCENT, false))
	var bar := ColorRect.new()
	bar.color = Color(1, 1, 1, 0.1)
	bar.custom_minimum_size = Vector2(0, 1)
	dossier_body.add_child(bar)
	var b: Building = game.city.index.building(p.home_bid) if p.home_bid >= 0 else null
	var home := "—"
	if b:
		home = b.display_name + ("" if p.home_unit == "casa" else " · ap %s" % p.home_unit)
	elif p.has_meta("endereco"):
		home = String(p.get_meta("endereco")) + ("" if p.home_unit == "casa" else " · ap %s" % p.home_unit)
	_row("Mora", home)
	var fam: Array = []
	var friends := 0
	for oid in p.rel:
		if oid < 0:
			continue
		var tipo: String = p.rel[oid]["tipo"]
		if tipo in ["conjuge", "filho", "filha", "pai", "mae", "irmao", "irma"]:
			var o: Person = sim.people[oid]
			var tl := {"conjuge": "cônjuge", "filho": "filho", "filha": "filha", "pai": "pai", "mae": "mãe", "irmao": "irmão", "irma": "irmã"}
			fam.append("%s (%s%s)" % [o.first, tl[tipo], ", falecid" + ("o" if o.sex == "m" else "a") if not o.alive() else ""])
		elif tipo == "amigo":
			friends += 1
	if region and p.has_meta("regiao"):
		var ft := region.family_text(p)
		if ft != "":
			fam = [ft]
	_row("Família", ", ".join(fam) if not fam.is_empty() else "mora sozinho" if p.sex == "m" else "mora sozinha")
	_row("Amigos", "%d  ·  conhece %d pessoas" % [friends, p.rel.size()])
	var tn: Array = []
	for t in p.traits:
		tn.append((DB.traits.get(t, {}) as Dictionary).get("nome", t))
	_row("Jeito", ", ".join(tn))
	_row("Humor", p.mood_label())
	_row("Agora", p.label)
	if p.money > 0 and p.is_adult():
		_row("Carteira", "R$ %d" % p.money)
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	dossier_body.add_child(sp)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 3)
	for nd: Dictionary in DB.needs:
		grid.add_child(label(String(nd["nome"]), f_body, 18, DIM, false))
		var pb := ProgressBar.new()
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(240, 8)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.max_value = 1.0
		pb.value = float(p.needs.get(nd["id"], 0.5))
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.08)
		bg.set_corner_radius_all(4)
		var fg := StyleBoxFlat.new()
		fg.bg_color = Color(String(nd.get("cor", "#ffffff")))
		fg.set_corner_radius_all(4)
		pb.add_theme_stylebox_override("background", bg)
		pb.add_theme_stylebox_override("fill", fg)
		grid.add_child(pb)
	dossier_body.add_child(grid)
	if not p.memory.is_empty():
		_row("Lembra", String(p.memory[-1]["texto"]))


func _row(k: String, v: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	var kl := label(k.to_upper(), f_med, 18, DIM, false)
	kl.custom_minimum_size = Vector2(92, 0)
	hb.add_child(kl)
	var vl := label(v, f_body, 20, TXT, false)
	vl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vl.custom_minimum_size = Vector2(280, 0)
	hb.add_child(vl)
	dossier_body.add_child(hb)


func _bump_money() -> void:
	var tw := lbl_money.create_tween()
	lbl_money.scale = Vector2(1.08, 1.08)
	tw.tween_property(lbl_money, "scale", Vector2.ONE, 0.25)


# ------------------------------------------------------------------ quadro a quadro

func _process(_delta: float) -> void:
	if game == null or game.player == null:
		return
	var p: Player = game.player
	lbl_time.text = Clock.hhmm()
	lbl_date.text = Clock.date_label() + ("  ·  " + Weather.current.label() if Weather.current else "")
	if Game.money != _money_shown:
		_money_shown = Game.money
		lbl_money.text = "R$ " + _fmt(Game.money)
	stars.level = game.crime.wanted
	stars.searching = game.crime.searching
	health_bar.value = p.health
	(health_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("58d68d") if p.health > 35 else Color("ff4d5a")
	var air: float = p.swim.breath if p.swim.state == Swimmer.DIVE else p.swim.stamina
	breath_bar.visible = p.mode == Player.SURF or p.mode == Player.DRIVE and p.vehicle and p.vehicle.ride != null or p.swim.state != Swimmer.DRY or p.swim.stamina < 0.99 or p.swim.breath < 0.99
	breath_bar.value = air
	(breath_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("ff4d5a") if air <= 0.25 else (Color("a9dcf5") if p.swim.state == Swimmer.DIVE else Color("5dade2"))
	if p.mode == Player.DRIVE and is_instance_valid(p.vehicle) and p.vehicle.ride:
		lbl_speed.text = "%d" % int(absf(p.vehicle.speed) * 3.6)
		lbl_unit.text = "KM/H  ·  " + String(p.vehicle.def.get("nome", "")).to_upper()
		lbl_weapon.text = ""
		if p.vehicle.ride is BikeRide:
			var br := p.vehicle.ride as BikeRide
			lbl_ammo.text = "Marcha %s  ·  %d rpm  ·  %d W" % [br.gear_label(), int(br.cadence), int(br.power)]
		else:
			lbl_ammo.text = "Tremendo" if (p.vehicle.ride as SkateRide).wobble > 0.2 else ""
	elif p.mode == Player.SURF:
		lbl_speed.text = "%d" % int(p.surf.vel.length() * 3.6)
		lbl_unit.text = "KM/H  ·  " + (String(p.board.def.get("nome", "")).to_upper() if p.board else "PRANCHA")
		lbl_weapon.text = ""
		var info: Dictionary = p.surf.ride_info()
		if p.surf.state == SurfRide.STAND and not info.is_empty():
			lbl_ammo.text = "%.0f s em pé  ·  %d manobras%s" % [float(info["t"]), int(info["turns"]), ("  ·  TUBO" if p.surf.in_tube else "")]
		else:
			lbl_ammo.text = "Onda a %.1f m/s" % p.surf.wave_speed
	elif p.mode == Player.DRIVE and is_instance_valid(p.vehicle):
		lbl_speed.text = "%d" % int(absf(p.vehicle.speed) * 3.6)
		lbl_unit.text = "KM/H  ·  " + String(p.vehicle.def.get("nome", "")).to_upper()
		lbl_weapon.text = ""
		lbl_ammo.text = "Lataria %d%%" % int(clampf(p.vehicle.health, 0, 100))
	else:
		lbl_speed.text = ""
		lbl_unit.text = ""
		lbl_weapon.text = String((DB.items.get(p.weapon, {}) as Dictionary).get("nome", p.weapon)).to_upper()
		lbl_ammo.text = "%d balas" % p.ammo if p.weapon == "pistola" else ""
	lbl_place.text = game.place_name(p.global_position)
	map.queue_redraw()
	_update_bubbles()


func _bubble(i: int) -> PanelContainer:
	while _bubble_pool.size() <= i:
		var pc := PanelContainer.new()
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.98, 0.97, 0.94, 0.94)
		s.set_corner_radius_all(12)
		s.content_margin_left = 12
		s.content_margin_right = 12
		s.content_margin_top = 5
		s.content_margin_bottom = 6
		s.shadow_color = Color(0, 0, 0, 0.3)
		s.shadow_size = 5
		s.anti_aliasing = true
		pc.add_theme_stylebox_override("panel", s)
		pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := label("", f_body, 19, Color(0.1, 0.11, 0.13), false)
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
		pc.add_child(l)
		bubbles.add_child(pc)
		_bubble_pool.append(pc)
	return _bubble_pool[i]


func _update_bubbles() -> void:
	var cam: Camera3D = game.camera.cam
	var n := 0
	for nb: NpcBody in game.npcs.bodies.values():
		var pr := nb.person
		if pr.line == "" or not nb.visible:
			continue
		var wp := nb.global_position + Vector3(0, nb.head_h + 0.35, 0)
		if cam.is_position_behind(wp):
			continue
		var sp := cam.unproject_position(wp)
		var pc := _bubble(n)
		(pc.get_child(0) as Label).text = pr.line
		pc.reset_size()
		pc.position = sp - Vector2(pc.size.x * 0.5, pc.size.y)
		pc.visible = true
		n += 1
	for i in range(n, _bubble_pool.size()):
		(_bubble_pool[i] as Control).visible = false


static func _fmt(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if v < 0 else "") + s + out


# ------------------------------------------------------------------ minimapa

class MiniMap:
	extends Control
	var game: Node
	var tex: ImageTexture
	var origin := Vector2.ZERO
	var scale_px := 2.1
	var taxi: Vehicle

	func build_image() -> void:
		var nav: Nav = game.nav
		var city: CityBuilder.Result = game.city
		var img := Image.create(nav.size.x, nav.size.y, false, Image.FORMAT_RGBA8)
		origin = nav.origin
		var c_land := Color("27302a")
		var c_hill := Color("2f3b2f")
		var c_sand := Color("8a7d5f")
		var c_water := Color("1d4a66")
		var c_block := Color("3b434d")
		var c_road := Color("858d98")
		var c_bld := Color("5b6573")
		var c_yard := Color("46505c")
		var c_cross := Color("c9cdd2")
		var tr := city.terrain
		for z in nav.size.y:
			for x in nav.size.x:
				var cc := Vector2i(x, z)
				var wp := nav.cell_pos(cc)
				var col := c_land
				var h := tr.height(wp.x, wp.z)
				if h < tr.sea_level - 0.05:
					col = c_water.lerp(Color("133447"), clampf((tr.sea_level - h) / 6.0, 0.0, 1.0))
				elif wp.z > tr.sand_z - 1.0:
					col = c_sand
				elif h > 2.5:
					col = c_hill
				var w := nav.grid.get_point_weight_scale(cc)
				if w > 5.0:
					col = c_road
				var bid := nav.bid_map[z * nav.size.x + x]
				if bid >= 0:
					col = c_bld if nav.grid.is_point_solid(cc) else c_yard
				img.set_pixel(x, z, col)
		for q in city.quadras:
			var rc: Rect2 = q["rect"]
			for z in range(int(rc.position.y - origin.y), int(rc.end.y - origin.y)):
				for x in range(int(rc.position.x - origin.x), int(rc.end.x - origin.x)):
					if x >= 0 and z >= 0 and x < nav.size.x and z < nav.size.y and nav.bid_map[z * nav.size.x + x] < 0:
						img.set_pixel(x, z, c_block)
		for cw: Rect2 in city.crosswalks:
			for z in range(int(cw.position.y - origin.y), int(cw.end.y - origin.y)):
				for x in range(int(cw.position.x - origin.x), int(cw.end.x - origin.x)):
					if x >= 0 and z >= 0 and x < nav.size.x and z < nav.size.y and nav.grid.get_point_weight_scale(Vector2i(x, z)) < 5.0 and nav.bid_map[z * nav.size.x + x] < 0:
						var on_road: bool = city.net.on_road(nav.cell_pos(Vector2i(x, z)))
						if on_road:
							img.set_pixel(x, z, c_cross)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)

	func _to_map(p: Vector3) -> Vector2:
		return Vector2(p.x - origin.x, p.z - origin.y)

	func _draw() -> void:
		if tex == null or game.player == null:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color("1b2026"))
		var cam: CameraRig = game.camera
		var f := cam.forward_flat()
		var ang := -PI * 0.5 - atan2(f.z, f.x)
		var c := size * 0.5 + Vector2(0, 30)
		var pp: Vector2 = _to_map(game.player.global_position)
		draw_set_transform(c, ang, Vector2(scale_px, scale_px))
		# o estado inteiro por baixo (mapa de Costa Verde + ruas das células de perto)
		var costa: CostaVerde = game.get("costa")
		if costa:
			var ppos: Vector3 = game.player.global_position
			StateMap.draw_world(self, costa, Vector2(ppos.x, ppos.z), ppos)
		draw_texture(tex, -pp)
		# pontos de ônibus
		for st: Dictionary in game.city.bus_stops:
			draw_circle(_to_map(st["pos"]) - pp, 1.6, Color("3cc8c0"))
		# polícia
		for car: Vehicle in game.crime.cars:
			if is_instance_valid(car):
				draw_circle(_to_map(car.global_position) - pp, 3.0, Color("2e86ff") if Engine.get_process_frames() % 30 < 15 else Color("ff4d5a"))
		for cop in game.crime.cops:
			if is_instance_valid(cop) and cop.alive():
				draw_circle(_to_map(cop.global_position) - pp, 1.8, Color("4d8dff"))
		if is_instance_valid(taxi):
			draw_circle(_to_map(taxi.global_position) - pp, 3.2, Color("f4d03f"))
		var home: Building = game.city.index.building(int(game.sim.player_home.get("bid", -1)))
		if home:
			var hp := _to_map(home.entrance_world) - pp
			draw_rect(Rect2(hp - Vector2(2.5, 2.5), Vector2(5, 5)), Color("ff6b4a"))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# jogador: seta na direção em que olha
		var yaw: float = game.player.rotation.y
		if game.player.mode == Player.DRIVE and is_instance_valid(game.player.vehicle):
			yaw = game.player.vehicle.rotation.y
		var wd := Vector2(sin(yaw), cos(yaw)).rotated(ang)
		var side := Vector2(-wd.y, wd.x)
		var tip := c + wd * 11.0
		var pts := PackedVector2Array([tip, c - wd * 7.0 + side * 7.0, c - wd * 3.0, c - wd * 7.0 - side * 7.0])
		draw_colored_polygon(pts, Color.WHITE)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.6), 1.5, true)
		# norte
		var n := Vector2(0, -1).rotated(ang) * (minf(size.x, size.y) * 0.5 - 16.0) + size * 0.5
		draw_circle(n, 11.0, Color(0, 0, 0, 0.55))
		draw_string(game.hud.f_cond, n + Vector2(-5, 7), "N", HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color.WHITE)


class Stars:
	extends Control
	var level := 0
	var searching := false

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var r := 15.0
		var blink := searching and int(Time.get_ticks_msec() / 350) % 2 == 0
		for i in 5:
			var c := Vector2(size.x - r - i * (r * 2.3), size.y * 0.5)
			var pts := PackedVector2Array()
			for k in 10:
				var a := -PI * 0.5 + k * PI / 5.0
				var rr := r if k % 2 == 0 else r * 0.45
				pts.append(c + Vector2(cos(a), sin(a)) * rr)
			var filled := (4 - i) < level
			if filled and not blink:
				draw_colored_polygon(pts, Color(1, 1, 1, 0.97))
			elif level > 0:
				pts.append(pts[0])
				draw_polyline(pts, Color(1, 1, 1, 0.45 if not filled else 0.9), 2.0, true)
