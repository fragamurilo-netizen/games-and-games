class_name NpcEditor
extends Control
## Criador e editor de NPCs. Duas telas: a lista do elenco de uma empresa (aberta pelo menu) e a
## ficha de uma pessoa, com prévia 3D girando ao lado. A ficha mexe em tudo que o jogo usa:
## quem é, corpo, rosto e cabelo, roupa e acessórios, jeito (traços), vida fora do escritório e
## história. O que é salvo vai para NpcStore e vale na próxima partida; aberto de dentro do jogo,
## a mudança também entra na hora.

signal saved(data: Dictionary)
signal closed

const UI := preload("res://scripts/ui/office_theme.gd")
const CLOTH_COLORS := ["#ecf0f1", "#d6eaf8", "#a3bbb3", "#f5cba7", "#d19649", "#9c4e3f", "#7b241c", "#4a235a", "#1a5276", "#205345", "#263a4b", "#1c2833"]
const FACE_LABELS := {"cabeca_larg": "Largura da cabeça", "cabeca_comp": "Comprimento da cabeça", "rosto_comp": "Rosto comprido",
	"testa": "Testa", "sobrancelha_osso": "Arco da sobrancelha", "macas": "Maçãs do rosto", "bochechas": "Bochechas",
	"mandibula": "Mandíbula", "queixo": "Queixo", "queixo_proj": "Queixo para frente", "nariz_larg": "Nariz largo",
	"nariz_comp": "Nariz comprido", "nariz_ponte": "Ponte do nariz", "nariz_ponta": "Ponta do nariz", "olhos_tam": "Olhos grandes",
	"olhos_dist": "Olhos afastados", "olhos_incl": "Inclinação dos olhos", "palpebra": "Pálpebra", "olhos_fundo": "Olhos fundos",
	"labios": "Lábios cheios", "labio_sup": "Lábio de cima", "boca_larg": "Boca larga", "orelhas": "Orelhas grandes",
	"orelhas_abertas": "Orelhas de abano", "sobrancelha_grossa": "Sobrancelha grossa"}
const BODY_LABELS := {"ombros": "Ombros largos", "caixa": "Tórax", "cintura": "Cintura", "quadril": "Quadril", "busto": "Busto",
	"gluteo": "Glúteo", "barriga": "Barriga", "perna": "Pernas compridas", "braco": "Braços compridos", "pescoco": "Pescoço",
	"maos": "Mãos", "pes": "Pés", "cabeca": "Tamanho da cabeça"}
const BOTTOM_PREFIX := ["calca", "legging", "bermuda", "short", "saia"]
const PREVIEW_DELAY := 0.19
const BODY_SECTIONS := {
	"Tronco": ["ombros", "caixa", "busto", "m_peito", "cintura", "barriga"],
	"Quadril e pernas": ["quadril", "gluteo", "m_gluteos", "perna"],
	"Proporções": ["braco", "pescoco", "maos", "pes", "cabeca"],
	"Definição por região": ["m_ombros", "m_costas", "m_bracos", "m_abdomen", "m_coxas", "m_panturrilhas"],
}
const MUSCLE_LABELS := {"m_peito": "Contorno peitoral", "m_gluteos": "Contorno dos glúteos",
	"m_ombros": "Definição dos ombros", "m_costas": "Definição das costas", "m_bracos": "Definição dos braços",
	"m_abdomen": "Definição do abdômen", "m_coxas": "Definição das coxas", "m_panturrilhas": "Definição das panturrilhas"}
const FACE_SECTIONS := {
	"Contorno": ["cabeca_larg", "cabeca_comp", "rosto_comp", "testa", "macas", "bochechas", "mandibula", "queixo", "queixo_proj"],
	"Olhos e sobrancelhas": ["olhos_tam", "olhos_dist", "olhos_incl", "palpebra", "olhos_fundo", "sobrancelha_osso", "sobrancelha_grossa"],
	"Nariz": ["nariz_larg", "nariz_comp", "nariz_ponte", "nariz_ponta"],
	"Boca e orelhas": ["labios", "labio_sup", "boca_larg", "orelhas", "orelhas_abertas"],
}
# Ajustes moderados de três genes, não fichas novas nem rostos comerciais.
const FACE_PRESETS := {
	"Oval": {"rosto_comp": 0.34, "mandibula": -0.36, "bochechas": 0.15},
	"Anguloso": {"mandibula": 0.42, "macas": 0.32, "bochechas": -0.26},
	"Arredondado": {"rosto_comp": -0.28, "bochechas": 0.38, "queixo": -0.22},
}

var company: Dictionary = {}
var cid := ""
var data: Dictionary = {}          # ficha sendo editada
var in_game := false
var _appearance_origin: Dictionary = {}
var _appearance_slot: Dictionary = {}
var _preview_reference := false
var _preview_revision := 0
var _list_mode := false

var _root: HBoxContainer
var _view: SubViewport
var _turn: Node3D
var _cam: Camera3D
var _body: Node3D
var _anim: HumanAnimator
var _job: HumanBuilder.BuildJob
var _rebuild_t := -1.0
var _spin := 0.0
var _drag := false
var _face_cam := false
var _face_zone := ""
var _auto_turn := false
var _turn_button: CheckButton
var _compare_button: CheckButton
var _mass_slider: HSlider
var _mass_value: Label
var _updating_mass := false
var _zoom := 1.0
var _tabs: TabContainer
var _status: Label
var _title: Label
var _role: Label
var _section: Label
var _label_strip: Control
var _list: ItemList
var _list_ids: Array = []
var _list_box: VBoxContainer
var _edit_box: VBoxContainer
var _cast: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = UI.WELL
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	theme = _theme()


func _theme() -> Theme:
	var t := UI.create()
	t.set_constant("separation", "VBoxContainer", 11)
	t.set_font("font", "TabBar", UI.TITLE)
	t.set_font_size("font_size", "TabBar", 22)
	t.set_stylebox("tab_selected", "TabBar", UI.box(UI.GOLD, 0, Color.TRANSPARENT, 20, 8))
	t.set_stylebox("tab_unselected", "TabBar", UI.box(UI.WELL, 0, Color.TRANSPARENT, 20, 8))
	t.set_stylebox("tab_hovered", "TabBar", UI.box(UI.LINE, 0, Color.TRANSPARENT, 20, 8))
	t.set_stylebox("panel", "ItemList", UI.box(UI.WELL, 0, Color.TRANSPARENT, 8, 8))
	t.set_stylebox("selected", "ItemList", UI.box(Color("205554"), 0, Color.TRANSPARENT, 10, 6))
	t.set_stylebox("selected_focus", "ItemList", t.get_stylebox("selected", "ItemList"))
	t.set_stylebox("hovered", "ItemList", UI.box(UI.LINE, 0))
	t.set_constant("v_separation", "ItemList", 16)
	t.set_color("font_color", "ItemList", UI.PAPER)
	t.set_color("font_selected_color", "ItemList", UI.GOLD)
	for kind: String in ["TextEdit", "LineEdit", "OptionButton"]:
		t.set_color("font_color", kind, UI.TEXT)
		t.set_stylebox("normal", kind, UI.box(UI.WELL, 1, UI.LINE, 12, 9))
		t.set_stylebox("focus", kind, UI.box(Color.TRANSPARENT, 1, UI.MINT, 12, 9))
	t.set_stylebox("hover", "OptionButton", UI.box(UI.LINE, 1, UI.MINT, 12, 9))
	t.set_stylebox("pressed", "OptionButton", UI.box(UI.LINE, 1, UI.GOLD, 12, 9))
	t.set_stylebox("slider", "HSlider", UI.box(UI.WELL, 0, Color.TRANSPARENT, 0, 4))
	t.set_stylebox("grabber_area", "HSlider", UI.box(UI.MINT, 0, Color.TRANSPARENT, 0, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", UI.box(UI.GOLD, 0, Color.TRANSPARENT, 0, 4))
	return t


## Marcas do visor são desenhadas depois do SubViewport. Não capturam o arraste do modelo.
func _viewfinder(c: Control) -> void:
	for x: int in [0, 1]:
		for y: int in [0, 1]:
			var sign_x := 1 - 2 * x
			var sign_y := 1 - 2 * y
			var pos := Vector2(c.size.x*x + 20*sign_x, c.size.y*y + 20*sign_y)
			c.draw_line(pos, pos + Vector2(40*sign_x, 0), UI.PAPER, 3)
			c.draw_line(pos, pos + Vector2(0, 40*sign_y), UI.PAPER, 3)
	for i in 21:
		var y := c.size.y * (0.20 + 0.03 * i)
		c.draw_line(Vector2(20, y), Vector2(34 if i%5 == 0 else 25, y), Color("fff8e4b0"), 1.5)
	c.draw_circle(Vector2(41, 43), 7, UI.VERMILION, true, -1, true)
	c.draw_string(UI.NUMBERS, Vector2(60, 49), "360°", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.PAPER)


func _draw_badge() -> void:
	var w := _label_strip.size.x
	var h := _label_strip.size.y
	_label_strip.draw_rect(Rect2(0, 0, 7, h), UI.VERMILION)
	_label_strip.draw_dashed_line(Vector2(w-134, 4), Vector2(w-134, h-4), Color("ae9d76"), 1.5, 5)
	var x := w - 116
	var code := str(data.get("id", "")).hash()
	for i in 23:
		var d := 3 if (code >> i) & 1 else 1
		_label_strip.draw_rect(Rect2(x, 21, d, h - 42), UI.INK)
		x += d + 2


# ------------------------------------------------------------------ abrir

func open_company(company_id: String) -> void:
	## Tela da lista: o elenco da empresa, com o que foi editado, criado ou tirado.
	cid = company_id
	DB.use_company(cid)
	company = DB.company
	_list_mode = true
	_build_shell()
	_show_list()


func open_person(company_id: String, d: Dictionary, from_game: bool) -> void:
	cid = company_id
	if DB.company.get("id", "") != cid:
		DB.use_company(cid)
	company = DB.company
	in_game = from_game
	_list_mode = false
	_build_shell()
	_edit(d)


func _build_shell() -> void:
	if _root != null:
		return
	_root = HBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.offset_left = 34
	_root.offset_top = 32
	_root.offset_right = -34
	_root.offset_bottom = -25
	_root.add_theme_constant_override("separation", 28)
	add_child(_root)
	# prévia 3D
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.85
	_root.add_child(left)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UI.box(UI.PAPER, 0, Color.TRANSPARENT, 21, 9))
	badge.draw.connect(_draw_badge)
	_label_strip = badge
	left.add_child(badge)
	var id_text := VBoxContainer.new()
	id_text.add_theme_constant_override("separation", -2)
	badge.add_child(id_text)
	_title = Label.new()
	_title.add_theme_font_override("font", UI.TITLE)
	_title.add_theme_font_size_override("font_size", 35)
	_title.add_theme_color_override("font_color", UI.INK)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	id_text.add_child(_title)
	_role = Label.new()
	_role.add_theme_color_override("font_color", Color("8a3923"))
	_role.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	id_text.add_child(_role)
	var badge_style := badge.get_theme_stylebox("panel") as StyleBoxFlat
	badge_style.content_margin_right = 150
	var frame := Control.new()
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(frame)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.gui_input.connect(_on_view_input)
	frame.add_child(svc)
	svc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	svc.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var overlay := Control.new()
	frame.add_child(overlay)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_viewfinder.bind(overlay))
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_view)
	_setup_stage()
	# Enquadramentos repetíveis: editar o rosto não depende de perseguir o giro automático.
	var vb := HBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_btn(vb, "Corpo inteiro", func() -> void: _focus_preview(false))
	_btn(vb, "Rosto", func() -> void: _focus_preview(true))
	_btn(vb, "Frente", func() -> void: _set_preview_angle(0.0))
	_btn(vb, "Perfil", func() -> void: _set_preview_angle(PI * 0.5))
	_btn(vb, "Costas", func() -> void: _set_preview_angle(PI))
	for key: Button in vb.get_children():
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(vb)
	var controls := HBoxContainer.new()
	_turn_button = CheckButton.new()
	_turn_button.text = "Girar"
	_turn_button.button_pressed = _auto_turn
	_turn_button.toggled.connect(func(on: bool) -> void: _auto_turn = on)
	controls.add_child(_turn_button)
	_btn(controls, "Redefinir vista", _reset_preview)
	_compare_button = CheckButton.new()
	_compare_button.text = "Ver original"
	_compare_button.tooltip_text = "Compara só a aparência original; não muda nem salva a ficha."
	_compare_button.visible = false
	_compare_button.toggled.connect(func(on: bool) -> void:
		_preview_reference = on
		_queue_preview())
	controls.add_child(_compare_button)
	controls.alignment = BoxContainer.ALIGNMENT_CENTER
	left.add_child(controls)
	var hint := Label.new()
	hint.text = "Arraste para girar    /    Use a roda do mouse para aproximar"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", UI.SOFT)
	left.add_child(hint)
	_status = Label.new()
	_status.add_theme_color_override("font_color", UI.MINT)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 23
	left.add_child(_status)
	# lado direito: lista ou ficha
	var folder := PanelContainer.new()
	folder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	folder.size_flags_stretch_ratio = 1.15
	UI.drawer(folder)
	_root.add_child(folder)
	var right := VBoxContainer.new()
	folder.add_child(right)
	var line := HBoxContainer.new()
	right.add_child(line)
	_section = Label.new()
	_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_section.add_theme_font_override("font", UI.TITLE)
	_section.add_theme_font_size_override("font_size", 34)
	line.add_child(_section)
	var office := Label.new()
	office.text = company.get("nome", "")
	office.add_theme_color_override("font_color", UI.MINT)
	office.add_theme_font_override("font", UI.NUMBERS)
	office.add_theme_font_size_override("font_size", 18)
	line.add_child(office)
	_list_box = VBoxContainer.new()
	_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_list_box)
	_edit_box = VBoxContainer.new()
	_edit_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_edit_box)


func _setup_stage() -> void:
	var w := Node3D.new()
	_view.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("476868")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.78, 0.82)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.18
	e.tonemap_white = 6.0
	env.environment = e
	w.add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-30, 30, 0)
	key.light_energy = 0.95
	key.shadow_enabled = true
	key.light_angular_distance = 4.0
	w.add_child(key)
	# Preenchimento neutro revela olhos/tecido na sombra sem apagar o volume do rosto.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-15, -50, 0)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	w.add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.35
	rim.light_color = Color(0.75, 0.85, 1.0)
	w.add_child(rim)
	# chão de escritório: carpete redondo
	var floor_m := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 0.9
	cyl.height = 0.02
	floor_m.mesh = cyl
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("305253")
	fm.roughness = 0.95
	floor_m.material_override = fm
	floor_m.position.y = -0.01
	w.add_child(floor_m)
	var edge := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.85
	ring.outer_radius = 0.864
	edge.mesh = ring
	var brass := StandardMaterial3D.new()
	brass.albedo_color = UI.GOLD
	brass.metallic = 0.35
	brass.roughness = 0.48
	edge.material_override = brass
	w.add_child(edge)
	_turn = Node3D.new()
	w.add_child(_turn)
	_cam = Camera3D.new()
	_cam.fov = 32
	w.add_child(_cam)
	_cam.current = true
	_place_cam()


func _place_cam() -> void:
	if _cam == null:
		return
	var h := 1.7
	if _body != null:
		h = float((_body.get_meta("j") as Dictionary).get("H", 1.7))
	if _face_cam:
		var center := h * 0.91
		var distance := maxf(0.65, h * 0.56)
		if not _face_zone.is_empty() and _body != null:
			var j: Dictionary = _body.get_meta("j")
			var chin := float(j.get("chin", h * 0.86))
			var hh := float(j.get("head_h", 0.125 * h))
			var target := 0.50
			match _face_zone:
				"nariz": target = 0.39
				"boca": target = 0.26
				"contorno": target = 0.54
			center = chin + hh * target
			distance = h * (0.39 if _face_zone == "contorno" else 0.29)
		_cam.position = Vector3(0, center + h * 0.018, distance / _zoom)
		_cam.look_at(Vector3(0, center, 0))
	else:
		_cam.position = Vector3(0, h * 0.62, h * 2.15 / _zoom)
		_cam.look_at(Vector3(0, h * 0.5, 0))


func _focus_preview(face: bool) -> void:
	_face_cam = face
	_face_zone = ""
	_zoom = 1.0
	_set_preview_angle(0.0)
	_place_cam()


func _focus_feature(zone: String) -> void:
	_face_cam = true
	_face_zone = zone
	_zoom = 1.0
	_set_preview_angle(0.0)
	_place_cam()


func _set_preview_angle(angle: float) -> void:
	_turn.rotation.y = angle
	_auto_turn = false
	_turn_button.set_pressed_no_signal(false)
	_spin = 0.0


func _reset_preview() -> void:
	_focus_preview(false)


func _input(ev: InputEvent) -> void:
	# Soltar o mouse fora da prévia também encerra o arraste.
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		_drag = false


func _exit_tree() -> void:
	if _job != null:
		_job.drop()
		_job = null


func _on_view_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_drag = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = clampf(_zoom * 1.1, 0.7, 1.6)
			_place_cam()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = clampf(_zoom / 1.1, 0.7, 1.6)
			_place_cam()
	elif ev is InputEventMouseMotion and _drag:
		_turn.rotation.y += (ev as InputEventMouseMotion).relative.x * 0.01
		_spin = 2.5   # para de girar sozinho um tempo


func _process(delta: float) -> void:
	if _turn == null:
		return
	if _spin > 0.0:
		_spin -= delta
	elif _auto_turn and not _drag:
		_turn.rotation.y += delta * 0.25
	if _rebuild_t >= 0.0:
		_rebuild_t -= delta
		if _rebuild_t < 0.0:
			_start_build()
	if _job != null and _job.done():
		if int(_job.tag) != _preview_revision:
			_job.drop()
			_job = null
		else:
			var built := _job.take()
			_job = null
			if _body != null:
				_body.queue_free()
			_body = HumanBuilder.assemble(built)
			_turn.add_child(_body)
			_anim = HumanAnimator.new()
			_anim.setup(_body.get_node("esqueleto"), _body.get_meta("j"), 7)
			_anim.set_pose("em_pe", 0.0)
			_place_cam()
			_status.text = "Aparência original" if _preview_reference else ""
	if _anim != null:
		_anim.update(delta)


func _start_build() -> void:
	if _job != null:
		_rebuild_t = 0.1
		return
	var p := _appearance_origin.duplicate(true) if _preview_reference else _appearance_probe()
	_job = HumanBuilder.start(p, _preview_revision)
	_status.text = "Atualizando a prévia…"


func _appearance_probe() -> Dictionary:
	var p: Dictionary = (data.get("aparencia", {}) as Dictionary).duplicate(true)
	p["idade"] = maxi(22, int(data.get("idade", 30)))
	p["sexo"] = str(data.get("sexo", "f"))
	p["nome"] = str(data.get("nome", ""))
	return p


func _queue_preview() -> void:
	_preview_revision += 1
	_rebuild_t = PREVIEW_DELAY


func _changed(rebuild := true) -> void:
	_title.text = str(data.get("nome", "Novo funcionário"))
	_role.text = "%s    /    %d anos" % [data.get("cargo", ""), int(data.get("idade", 30))]
	_label_strip.queue_redraw()
	if rebuild:
		_preview_reference = false
		_compare_button.set_pressed_no_signal(false)
		_queue_preview()


# ------------------------------------------------------------------ lista do elenco

func _show_list() -> void:
	_preview_reference = false
	_compare_button.set_pressed_no_signal(false)
	_compare_button.visible = false
	_edit_box.visible = false
	_list_box.visible = true
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	_section.text = "EQUIPE"
	_focus_preview(false)
	var lay := OfficeLayout.new()
	lay.build(DB.office)
	var base := NpcStore.base_cast(company, lay)
	var ch := NpcStore.changes(cid)
	_cast.clear()
	_list_ids.clear()
	for d: Dictionary in base:
		var id := str(d["id"])
		var st := ""
		var shown := d
		if id in ch["removidos"]:
			st = "fora do elenco"
		elif (ch["editados"] as Dictionary).has(id):
			st = "editado"
			shown = ch["editados"][id]
		_cast.append({"data": shown, "estado": st, "base": d})
	for n: Dictionary in ch["novos"]:
		_cast.append({"data": n, "estado": "novo", "base": {}})
	var used: Array = []
	for c: Dictionary in _cast:
		if c["estado"] != "fora do elenco":
			used.append(str(c["data"].get("mesa", "")))
	var free := NpcStore.free_desks(lay, used)
	var info := Label.new()
	info.text = "%d pessoas na equipe   /   %d %s" % [used.size(), free.size(), "mesa livre" if free.size() == 1 else "mesas livres"]
	info.add_theme_color_override("font_color", UI.SOFT)
	_list_box.add_child(info)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", 19)
	for c: Dictionary in _cast:
		var d: Dictionary = c["data"]
		var tag := "" if c["estado"] == "" else "   [%s]" % c["estado"]
		_list.add_item("%s · %s, %d%s" % [d.get("nome", ""), d.get("cargo", ""), int(d.get("idade", 30)), tag])
		_list_ids.append(str(d["id"]))
		if c["estado"] == "fora do elenco":
			_list.set_item_custom_fg_color(_list.item_count - 1, Color(0.5, 0.5, 0.52))
		elif c["estado"] != "":
			_list.set_item_custom_fg_color(_list.item_count - 1, Color(1, 0.82, 0.4))
	_list.item_selected.connect(func(i: int) -> void:
		data = (_cast[i]["data"] as Dictionary).duplicate(true)
		_changed())
	_list.item_activated.connect(func(i: int) -> void: _edit((_cast[i]["data"] as Dictionary).duplicate(true)))
	_list_box.add_child(_list)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	_list_box.add_child(row)
	var edit := _btn(row, "Editar", func() -> void:
		var i := _sel()
		if i >= 0:
			_edit((_cast[i]["data"] as Dictionary).duplicate(true)))
	UI.primary(edit)
	var bn := _btn(row, "Novo funcionário", func() -> void: _edit(_new_person(free)))
	bn.disabled = free.is_empty()
	if free.is_empty():
		bn.tooltip_text = "Não tem mesa livre. Tire alguém do elenco para abrir vaga."
	_btn(row, "Tirar do elenco", func() -> void:
		var i := _sel()
		if i >= 0:
			NpcStore.remove_npc(cid, _list_ids[i])
			_show_list())
	_btn(row, "Voltar ao original", func() -> void:
		var i := _sel()
		if i >= 0 and _cast[i]["estado"] != "novo":
			NpcStore.restore_npc(cid, _list_ids[i])
			_show_list())
	_btn(row, "Desfazer tudo desta empresa", func() -> void:
		NpcStore.reset_company(cid)
		_show_list())
	_btn(row, "Fechar", func() -> void: closed.emit())
	if not _cast.is_empty():
		var index := maxi(0, _list_ids.find(str(data.get("id", ""))))
		_list.select(index)
		_list.ensure_current_is_visible.call_deferred()
		data = (_cast[index]["data"] as Dictionary).duplicate(true)
		_changed()


func _sel() -> int:
	var s := _list.get_selected_items()
	return s[0] if s.size() > 0 else -1


func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _new_person(free: Array) -> Dictionary:
	var gen := StaffGen.new()
	gen.rng.randomize()
	var used: Array = []
	for c: Dictionary in _cast:
		used.append({"nome": c["data"].get("nome", "")})
	var d: Dictionary = gen.generate(company, 1, free, used)[0]
	d["id"] = "novo_%d" % int(Time.get_unix_time_from_system())
	d["novo"] = true
	d["gerado"] = false
	return d


# ------------------------------------------------------------------ ficha

func _edit(d: Dictionary, new_session := true) -> void:
	var keep_tab := _tabs.current_tab if not new_session and is_instance_valid(_tabs) else 0
	data = d.duplicate(true) if new_session else d
	var probe := _appearance_probe()
	if new_session:
		_appearance_origin = probe
		_appearance_slot.clear()
	_compare_button.visible = true
	var ap: Dictionary = data.get("aparencia", {})
	var der := Anatomy.derive(probe)
	# Fixar os próprios genes derivados, sem arredondar: mudar altura, nome, cor de
	# pele ou cabelo não resorteia clavícula, mãos, rosto e os grupos fora da aba.
	var body: Dictionary = der["corpo"]
	body.merge(ap.get("corpo", {}), false)
	ap["corpo"] = body
	var face: Dictionary = der["rosto"]
	face.merge(ap.get("rosto", {}), false)
	ap["rosto"] = face
	if not ap.has("olhos_cor"):
		ap["olhos_cor"] = face.get("olhos_cor", "#5a3a22")
	data["aparencia"] = ap
	if not data.has("vida"):
		data["vida"] = {}
	_section.text = "FICHA DE FUNCIONÁRIO"
	_list_box.visible = false
	_edit_box.visible = true
	if new_session:
		_focus_preview(false)
	for c in _edit_box.get_children():
		_edit_box.remove_child(c)
		c.queue_free()
	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_edit_box.add_child(_tabs)
	_tab_who()
	_tab_body()
	_tab_face()
	_tab_clothes()
	_tab_traits()
	_tab_life()
	_tab_story()
	_tabs.current_tab = clampi(keep_tab, 0, _tabs.get_tab_count() - 1)
	if not new_session:
		# Recriar controles após um preset não deixa o teclado sem foco.
		_tabs.get_tab_bar().focus_mode = Control.FOCUS_ALL
		_tabs.get_tab_bar().grab_focus()
	_tabs.tab_changed.connect(func(i: int) -> void:
		if i == 1:
			_focus_preview(false)
		elif i == 2:
			_focus_preview(true)
		elif i == 3:
			_focus_preview(false))
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	_edit_box.add_child(row)
	_btn(row, "Sortear aparência", func() -> void:
		var gen := StaffGen.new()
		gen.rng.randomize()
		var keep_acc: Array = (data["aparencia"] as Dictionary).get("acessorios", [])
		var look := gen._look(str(data["sexo"]), int(data["idade"]), StaffGen.estilo_of(company, str(data.get("cargo", ""))))
		look["acessorios"] = keep_acc
		look["rosto"] = {}
		look["corpo"] = {}
		data["aparencia"] = look
		_edit(data, false))
	_btn(row, "Sortear vida", func() -> void:
		var gen := StaffGen.new()
		gen.rng.randomize()
		data["vida"] = {}
		gen.fill_life(data, StaffGen.estilo_of(company, str(data.get("cargo", ""))), cid)
		_edit(data, false))
	_btn(row, "Guardar rascunho visual", func() -> void:
		_appearance_slot = _ap().duplicate(true)
		_status.text = "Aparência guardada nesta edição.")
	_btn(row, "Restaurar rascunho visual", func() -> void:
		if _appearance_slot.is_empty():
			_status.text = "Guarde uma aparência antes de restaurar."
		else:
			data["aparencia"] = _appearance_slot.duplicate(true)
			_edit(data, false))
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	_edit_box.add_child(actions)
	var sv := _btn(actions, "Salvar", _save)
	UI.primary(sv)
	sv.custom_minimum_size.x = 160
	_btn(actions, "Cancelar", func() -> void:
		if _list_mode:
			_show_list()
		else:
			closed.emit())
	_changed()


func _save() -> void:
	data["idade"] = maxi(22, int(data.get("idade", 30)))   # Work Day só tem adultos
	if str(data.get("apelido", "")) == "":
		data["apelido"] = str(data.get("nome", "")).get_slice(" ", 0)
	NpcStore.save_npc(cid, data)
	_status.text = "Salvo. Vale a partir da próxima partida." if not in_game else "Salvo."
	saved.emit(data.duplicate(true))
	if _list_mode:
		_show_list()


# ------------------------------------------------------------------ controles

func _page(title: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.follow_focus = true
	sc.mouse_force_pass_scroll_events = false
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 10)
	sc.add_child(vb)
	return vb


func _row(parent: Control, label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(225, 0)
	l.add_theme_color_override("font_color", UI.SOFT)
	h.add_child(l)
	parent.add_child(h)
	return h


func _head(parent: Control, text: String) -> void:
	var l := Label.new()
	var heading := HBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(heading)
	l.text = text.to_upper()
	l.add_theme_font_override("font", UI.TITLE)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", UI.GOLD)
	heading.add_child(l)
	var rule := ColorRect.new()
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rule.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rule.custom_minimum_size.y = 1
	rule.color = UI.LINE
	heading.add_child(rule)


func _line(parent: Control, label: String, get_v: Callable, set_v: Callable, rebuild := false) -> LineEdit:
	var le := LineEdit.new()
	le.text = str(get_v.call())
	le.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	le.text_changed.connect(func(t: String) -> void:
		set_v.call(t)
		_changed(rebuild))
	_row(parent, label).add_child(le)
	return le


func _slider(parent: Control, label: String, lo: float, hi: float, step: float, get_v: Callable, set_v: Callable, fmt := "%.2f", rebuild := true, display_scale := 1.0) -> HSlider:
	var h := _row(parent, label)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(get_v.call())
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.accessibility_name = label
	s.custom_minimum_size = Vector2(200, 25)
	var vl := Label.new()
	vl.custom_minimum_size = Vector2(92, 0)
	vl.add_theme_font_override("font", UI.NUMBERS)
	vl.add_theme_color_override("font_color", UI.MINT)
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.text = fmt % (s.value * display_scale)
	s.value_changed.connect(func(v: float) -> void:
		set_v.call(v)
		vl.text = fmt % (v * display_scale)
		_changed(rebuild))
	h.add_child(s)
	h.add_child(vl)
	return s


func _options(parent: Control, label: String, items: Array, names: Array, get_v: Callable, set_v: Callable, rebuild := true) -> OptionButton:
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cur := str(get_v.call())
	ob.accessibility_name = label
	ob.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var found := false
	for i in items.size():
		ob.add_item(str(names[i]) if i < names.size() else str(items[i]))
		ob.set_item_metadata(i, items[i])
		if str(items[i]) == cur:
			ob.select(i)
			found = true
	if not found and cur != "":
		ob.add_item(cur)
		ob.set_item_metadata(ob.item_count - 1, cur)
		items = items.duplicate()
		items.append(cur)
		ob.select(ob.item_count - 1)
	var its := items
	ob.item_selected.connect(func(i: int) -> void:
		set_v.call(its[i])
		_changed(rebuild))
	_row(parent, label).add_child(ob)
	return ob


func _color(parent: Control, label: String, swatches: Array, get_v: Callable, set_v: Callable) -> HBoxContainer:
	var h := _row(parent, label)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(66, 34)
	cp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cp.color = Color.from_string(str(get_v.call()), Color.GRAY)
	cp.edit_alpha = false
	cp.tooltip_text = "Escolher cor personalizada"
	cp.accessibility_name = label
	cp.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cp.color_changed.connect(func(c: Color) -> void:
		set_v.call("#" + c.to_html(false))
		_changed())
	h.add_child(cp)
	var samples := HFlowContainer.new()
	samples.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	samples.add_theme_constant_override("h_separation", 5)
	samples.add_theme_constant_override("v_separation", 5)
	h.add_child(samples)
	for sw: String in swatches:
		var b := Button.new()
		b.custom_minimum_size = Vector2(32, 34)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.tooltip_text = sw.to_upper()
		b.accessibility_name = label + " " + sw
		for state: String in ["normal", "hover", "pressed"]:
			var st := UI.box(Color.html(sw), 1, UI.LINE if state == "normal" else UI.GOLD, 0, 0)
			st.set_border_width_all(1 if state == "normal" else 3)
			b.add_theme_stylebox_override(state, st)
		b.pressed.connect(func() -> void:
			cp.color = Color.html(sw)
			set_v.call(sw)
			_changed())
		samples.add_child(b)
	return h


## Os campos opcionais só entram no save ao escolher uma cor. Removê-los volta a
## seguir a cor-base do cabelo ou da camisa usada pela malha.
func _accent(parent: Control, key: String, label: String, palette: Array, fallback: Callable) -> HBoxContainer:
	var clear := Button.new()
	clear.text = "Padrão"
	clear.name = "Padrao_" + key
	clear.disabled = not _ap().has(key)
	clear.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var row := _color(parent, label, palette, func() -> Variant: return _ap().get(key, fallback.call()),
		func(value: String) -> void:
			_ap()[key] = value
			clear.disabled = false)
	var picker := row.get_child(1) as ColorPickerButton
	picker.name = key
	clear.pressed.connect(func() -> void:
		_ap().erase(key)
		picker.color = Color.from_string(str(fallback.call()), Color.GRAY)
		clear.disabled = true
		_changed())
	row.add_child(clear)
	return row


## Usa os nomes do catálogo de edição. _options mantém também uma escolha antiga
## que só exista na ficha, sem tocar nas probabilidades do gerador de pessoas.
func _look_choice(parent: Control, key: String, title: String, fallback: String, catalog := {}) -> OptionButton:
	var choices: Dictionary = (DB.looks.editor as Dictionary).get(key, catalog)
	var button := _options(parent, title, choices.keys(), choices.values(), func() -> Variant: return _ap().get(key, fallback),
		func(id: String) -> void:
			if id.is_empty():
				_ap().erase(key)
			else:
				_ap()[key] = id)
	button.name = key
	return button


func _fabric(parent: Control, key: String) -> void:
	var catalog: Dictionary = DB.looks.editor.estampa_blusa
	var value: Variant = _ap().get(key, "liso")
	var current := str(value.get("tipo", "liso")) if value is Dictionary else str(value)
	var pattern := _options(parent, "Estampa", catalog.keys(), catalog.values(), func() -> String: return current,
		func(id: String) -> void:
			# Fichas autorais também podem trazer cor e escala próprias.
			if _ap().get(key) is Dictionary:
				_ap()[key]["tipo"] = id
			else:
				_ap()[key] = id)
	pattern.name = key


func _checks(parent: Control, ids: Array, names: Array, get_list: Callable, set_list: Callable, limit := 0, rebuild := false) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	parent.add_child(flow)
	var boxes := {}
	for i in ids.size():
		var cb := CheckBox.new()
		cb.text = str(names[i])
		cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cb.button_pressed = ids[i] in get_list.call()
		var id := str(ids[i])
		cb.toggled.connect(func(on: bool) -> void:
			var lst: Array = (get_list.call() as Array).duplicate()
			if on and not id in lst:
				if limit > 0 and lst.size() >= limit:
					cb.set_pressed_no_signal(false)
					_status.text = "No máximo %d." % limit
					return
				if id in ["gravata", "gravata_borboleta"]:
					var other := "gravata_borboleta" if id == "gravata" else "gravata"
					lst.erase(other)
					if boxes.has(other):
						boxes[other].set_pressed_no_signal(false)
				lst.append(id)
			elif not on:
				lst.erase(id)
			set_list.call(lst)
			_changed(rebuild))
		boxes[id] = cb
		if rebuild:
			cb.name = "Acessorio_" + id
		flow.add_child(cb)


func _ap() -> Dictionary:
	return data["aparencia"]


func _vida() -> Dictionary:
	return data["vida"]


# ------------------------------------------------------------------ abas

func _tab_who() -> void:
	var p := _page("Quem é")
	_head(p, "Identificação")
	_line(p, "Nome", func() -> Variant: return data.get("nome", ""), func(v: String) -> void: data["nome"] = v)
	_line(p, "Apelido (como chamam)", func() -> Variant: return data.get("apelido", ""), func(v: String) -> void: data["apelido"] = v)
	var h := _row(p, "Idade")
	var sp := SpinBox.new()
	sp.min_value = 22
	sp.max_value = 75
	sp.value = maxi(22, int(data.get("idade", 30)))
	sp.value_changed.connect(func(v: float) -> void:
		data["idade"] = int(v)
		_changed())
	h.add_child(sp)
	var note := Label.new()
	note.text = "  Só adultos (22+)."
	note.add_theme_color_override("font_color", UI.SOFT)
	h.add_child(note)
	_options(p, "Sexo", ["f", "m"], ["Mulher", "Homem"], func() -> Variant: return data.get("sexo", "f"), func(v: String) -> void:
		data["sexo"] = v
		_ap()["sexo"] = v)
	_head(p, "Contrato")
	var cargos: Array = []
	for c: Dictionary in company.get("cargos", []):
		cargos.append(str(c.get("nome", "")))
	_options(p, "Cargo", cargos, cargos, func() -> Variant: return data.get("cargo", ""), func(v: String) -> void: data["cargo"] = v, false)
	_slider(p, "Salário (R$)", 1500, 40000, 50, func() -> Variant: return data.get("salario", 3000), func(v: float) -> void: data["salario"] = v, "%.0f", false)
	_slider(p, "Habilidade", 0.05, 0.95, 0.01, func() -> Variant: return data.get("habilidade", 0.5), func(v: float) -> void: data["habilidade"] = v, "%.2f", false)
	_slider(p, "Interesse em você", 0.0, 1.0, 0.01, func() -> Variant: return data.get("atracao_chefe", 0.2), func(v: float) -> void: data["atracao_chefe"] = v, "%.2f", false)
	var mesa := Label.new()
	mesa.text = "Mesa: %s" % str(data.get("mesa", "a primeira livre"))
	mesa.add_theme_color_override("font_color", UI.SOFT)
	p.add_child(mesa)


func _refresh_mass(scale: bool) -> void:
	if not is_instance_valid(_mass_slider):
		return
	var probe := _appearance_probe()
	_updating_mass = true
	if scale:
		var limits := Anatomy.kg_limits(probe)
		# Mudança de altura pode pôr o limite inferior acima do antigo limite superior.
		_mass_slider.max_value = maxf(_mass_slider.max_value, limits.y)
		_mass_slider.min_value = limits.x
		_mass_slider.max_value = limits.y
	var kg := Anatomy.kg(probe)
	_mass_slider.set_value_no_signal(kg)
	_mass_value.text = ("%.1f kg" % kg).replace(".", ",")
	_updating_mass = false


func _apply_mass(kg: float) -> float:
	var probe := _appearance_probe()
	var result := Anatomy.set_kg(probe, kg)
	_ap()["peso"] = probe["peso"]
	_ap()["corpo"] = probe["corpo"]
	return result


func _tab_body() -> void:
	var p := _page("Corpo")
	_head(p, "Medidas")
	var h := _slider(p, "Altura", 1.45, 2.05, 0.01, func() -> Variant: return _ap().get("altura", 1.72),
		func(v: float) -> void:
			var keep_kg := Anatomy.kg(_appearance_probe())
			_ap()["altura"] = v
			_apply_mass(keep_kg)
			_refresh_mass(true), "%.0f cm", true, 100.0)
	h.name = "Altura"
	h.tooltip_text = "Tenta preservar o peso ao mudar a altura, respeitando os limites do modelo."
	var row := _row(p, "Peso estimado")
	_mass_slider = HSlider.new()
	_mass_slider.name = "PesoKg"
	_mass_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mass_slider.step = 0.1
	_mass_slider.tooltip_text = "Estimativa do modelo, não medição clínica. Formas locais não mudam o peso."
	_mass_value = Label.new()
	_mass_value.custom_minimum_size.x = 80
	row.add_child(_mass_slider)
	row.add_child(_mass_value)
	_refresh_mass(true)
	_mass_slider.value_changed.connect(func(kg: float) -> void:
		if _updating_mass:
			return
		_apply_mass(kg)
		_refresh_mass(false)
		_changed())
	_color(p, "Pele", DB.generation.get("peles", []), func() -> Variant: return _ap().get("pele", "#d9a582"), func(v: String) -> void: _ap()["pele"] = v)
	for group: String in BODY_SECTIONS:
		_head(p, group)
		for k: String in BODY_SECTIONS[group]:
			var control := _slider(p, str(BODY_LABELS.get(k, MUSCLE_LABELS.get(k, k))), -1.0, 1.0, 0.02,
				func() -> Variant: return (_ap()["corpo"] as Dictionary).get(k, 0.0),
				func(v: float) -> void: (_ap()["corpo"] as Dictionary)[k] = v)
			control.name = "corpo_" + k


func _tab_face() -> void:
	var p := _page("Rosto e cabelo")
	_head(p, "Base do rosto")
	var presets := HFlowContainer.new()
	p.add_child(presets)
	for title: String in FACE_PRESETS:
		_btn(presets, title, func() -> void:
			(_ap()["rosto"] as Dictionary).merge(FACE_PRESETS[title], true)
			_edit(data, false)
			_focus_preview(true))
	_head(p, "Cabelo e olhar")
	var eyes: Dictionary = DB.anatomy.get("olhos", {}).get("cores", {})
	var eye_names: Array = []
	for k: String in eyes:
		eye_names.append(k.replace("_", " ").capitalize())
	_options(p, "Cor dos olhos", eyes.values(), eye_names, func() -> Variant: return _ap().get("olhos_cor", ""), func(v: String) -> void:
		_ap()["olhos_cor"] = v
		(_ap()["rosto"] as Dictionary)["olhos_cor"] = v)
	var hair_col := func() -> String: return str(_ap().get("cabelo_cor", "#2b1d15"))
	var palette: Array = (DB.looks.cabelo_cor as Array).duplicate()
	palette.append_array(["#e8d08a", "#7b1e1e", "#2e4a7a"])
	var hair := _look_choice(p, "cabelo", "Corte de cabelo", "curto")
	var base := _color(p, "Cor do cabelo", palette, hair_col, func(value: String) -> void:
		_ap()["cabelo_cor"] = value
		for key: String in ["barba_cor", "mechas_cor"]:
			if not _ap().has(key):
				var picker := p.find_child(key, true, false) as ColorPickerButton
				if picker != null:
					picker.color = Color.html(value))
	var streaks := _accent(p, "mechas_cor", "Mechas", palette, hair_col)
	var beard := _look_choice(p, "barba", "Barba", "nenhuma")
	var beard_tint := _accent(p, "barba_cor", "Cor da barba", palette, hair_col)
	var show_hair := func(_index := 0) -> void:
		base.visible = _ap().get("cabelo", "curto") != "careca"
		streaks.visible = base.visible
		beard_tint.visible = _ap().get("barba", "nenhuma") != "nenhuma"
	hair.item_selected.connect(show_hair)
	beard.item_selected.connect(show_hair)
	show_hair.call()
	var framing := {"Contorno": "contorno", "Olhos e sobrancelhas": "olhos", "Nariz": "nariz", "Boca e orelhas": "boca"}
	for group: String in FACE_SECTIONS:
		var head := HBoxContainer.new()
		p.add_child(head)
		_head(head, group)
		_btn(head, "Aproximar", func() -> void: _focus_feature(str(framing[group])))
		for k: String in FACE_SECTIONS[group]:
			var control := _slider(p, FACE_LABELS[k], -1.0, 1.0, 0.02,
				func() -> Variant: return (_ap()["rosto"] as Dictionary).get(k, 0.0),
				func(v: float) -> void: (_ap()["rosto"] as Dictionary)[k] = v)
			control.name = "rosto_" + k


func _tab_clothes() -> void:
	var p := _page("Roupa")
	_head(p, "Parte de cima")
	var top := _look_choice(p, "blusa", "Modelo", "camiseta")
	_color(p, "Cor da peça", CLOTH_COLORS, func() -> Variant: return _ap().get("cor_blusa", "#2980b9"), func(v: String) -> void: _ap()["cor_blusa"] = v)
	var shirt := _accent(p, "cor_camisa", "Camisa sob o blazer", CLOTH_COLORS, func() -> String: return "#ecf0f1")
	_fabric(p, "estampa_blusa")
	var lower := VBoxContainer.new()
	lower.add_theme_constant_override("separation", 9)
	p.add_child(lower)
	_head(lower, "Parte de baixo")
	var bottoms := {}
	for k: String in DB.clothes.pecas:
		for prefix: String in BOTTOM_PREFIX:
			if k.begins_with(prefix):
				bottoms[k] = k.capitalize().replace("Calca", "Calça")
				break
	var trousers := _look_choice(lower, "calca", "Modelo", "calca_jeans", bottoms)
	_color(lower, "Cor da peça", CLOTH_COLORS, func() -> Variant: return _ap().get("cor_calca", "#34495e"), func(v: String) -> void: _ap()["cor_calca"] = v)
	_fabric(lower, "estampa_calca")
	var show_outfit := func() -> void:
		var worn := str(_ap().get("blusa", "camiseta"))
		shirt.visible = worn == "blazer"
		lower.visible = not worn.begins_with("vestido")
	top.item_selected.connect(func(_index: int) -> void:
		show_outfit.call()
		if not lower.visible:
			_ap().erase("calca")
		elif not _ap().has("calca"):
			_ap()["calca"] = trousers.get_selected_metadata())
	show_outfit.call()
	_head(p, "Calçados e acessórios")
	var shoes := {}
	for k: String in DB.clothes.calcados:
		shoes[k] = {"tenis": "Tênis", "sapatenis": "Sapatênis", "sandalia": "Sandália", "descalco": "Descalço"}.get(k, k.capitalize())
	var default_shoe := "chinelo" if _ap().get("chinelo", false) else str(DB.clothes.padrao.get("calcado", "tenis"))
	_look_choice(p, "calcado", "Calçado", default_shoe, shoes)
	_color(p, "Cor do calçado", ["#1c1c1c", "#4a2c1d", "#ecf0f1", "#7f8c8d", "#922b21"], func() -> Variant: return _ap().get("cor_calcado", "#1c1c1c"), func(v: String) -> void: _ap()["cor_calcado"] = v)
	_look_choice(p, "oculos", "Óculos", "")
	var hb := _row(p, "Cinto")
	var cb := CheckBox.new()
	cb.button_pressed = bool(_ap().get("cinto", false))
	cb.accessibility_name = "Cinto"
	cb.toggled.connect(func(on: bool) -> void:
		_ap()["cinto"] = on
		_changed())
	hb.add_child(cb)
	var acc: Dictionary = DB.looks.editor.acessorios
	_checks(p, acc.keys(), acc.values(), func() -> Variant: return _ap().get("acessorios", []), func(l: Array) -> void: _ap()["acessorios"] = l, 0, true)
	_color(p, "Cor da gravata", CLOTH_COLORS, func() -> Variant: return _ap().get("cor_gravata", "#7b241c"), func(v: String) -> void: _ap()["cor_gravata"] = v)
	_color(p, "Cor do crachá", CLOTH_COLORS, func() -> Variant: return _ap().get("cor_cracha", "#1f4e8c"), func(v: String) -> void: _ap()["cor_cracha"] = v)
	_color(p, "Cor do batom", ["#a93226", "#922b3e", "#b0574f", "#7b3f3f", "#c0392b"], func() -> Variant: return _ap().get("cor_batom", "#a93226"), func(v: String) -> void: _ap()["cor_batom"] = v)
	_options(p, "Metal das joias", ["prata", "ouro"], ["Prata", "Ouro"], func() -> Variant: return _ap().get("metal", "prata"), func(v: String) -> void: _ap()["metal"] = v)


func _tab_traits() -> void:
	var p := _page("Jeito")
	var tr: Dictionary = data.get("tracos", {})
	data["tracos"] = tr
	var note := Label.new()
	note.text = "Os traços decidem o que a pessoa faz sozinha e como reage a você."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", UI.SOFT)
	p.add_child(note)
	for t: String in DB.traits:
		var td: Dictionary = DB.traits[t]
		var tt := t
		var label := OfficeSim.gtext("%s ↔ %s" % [str(td.get("baixo", "")), str(td.get("alto", t))], data.get("sexo") == "f")
		var s := _slider(p, str(td.get("nome", t)), 0.0, 1.0, 0.01, func() -> Variant: return tr.get(tt, 0.5), func(v: float) -> void: tr[tt] = v, "%.2f", false)
		s.tooltip_text = label
		var l := Label.new()
		l.text = "      " + label
		l.add_theme_font_size_override("font_size", 16)
		l.add_theme_color_override("font_color", UI.SOFT)
		p.add_child(l)


func _tab_life() -> void:
	var p := _page("Vida")
	_head(p, "Fora do escritório")
	var det: Dictionary = DB.details
	var v := _vida()
	var ec: Dictionary = det.get("estado_civil", {})
	var sx := str(data.get("sexo", "f")) == "f"
	_options(p, "Estado civil", ec.keys(), ec.values().map(func(x: String) -> String: return OfficeSim.gtext(x, sx)), func() -> Variant: return v.get("estado_civil", "solteiro"), func(x: String) -> void: v["estado_civil"] = x, false)
	var h := _row(p, "Filhos")
	var sp := SpinBox.new()
	sp.min_value = 0
	sp.max_value = 6
	sp.value = int(v.get("filhos", 0))
	sp.value_changed.connect(func(x: float) -> void: v["filhos"] = int(x))
	h.add_child(sp)
	var pets: Array = [""]
	for pt: Dictionary in det.get("pets", []):
		pets.append(str(pt["tipo"]))
	_options(p, "Bicho de estimação", pets, pets.map(func(x: String) -> String: return "nenhum" if x == "" else x), func() -> Variant: return (v.get("pet", {}) as Dictionary).get("tipo", ""), func(x: String) -> void:
		if x == "":
			v.erase("pet")
		else:
			var cur: Dictionary = v.get("pet", {})
			v["pet"] = {"tipo": x, "nome": str(cur.get("nome", "Bolinha"))}, false)
	_line(p, "Nome do bicho", func() -> Variant: return (v.get("pet", {}) as Dictionary).get("nome", ""), func(x: String) -> void:
		if v.has("pet"):
			v["pet"]["nome"] = x)
	var trs: Array = det.get("transportes", [])
	_options(p, "Como chega", trs.map(func(t: Dictionary) -> String: return str(t["id"])), trs.map(func(t: Dictionary) -> String: return str(t["nome"])), func() -> Variant: return v.get("transporte", ""), func(x: String) -> void: v["transporte"] = x, false)
	var times: Array = (det.get("times", []) as Array).map(func(t: Dictionary) -> String: return str(t["nome"]))
	_options(p, "Time", times, times, func() -> Variant: return v.get("time", ""), func(x: String) -> void: v["time"] = x, false)
	for k: String in ["cafe", "comidas", "musicas"]:
		var key := "cafe" if k == "cafe" else k.left(k.length() - 1)
		var lst: Array = det.get(k, [])
		var lbl: String = {"cafe": "Café", "comidas": "Comida favorita", "musicas": "Música"}[k]
		_options(p, lbl, lst, lst, func() -> Variant: return v.get(key, ""), func(x: String) -> void: v[key] = x, false)
	_head(p, "Gosta de (até 3)")
	var gl: Array = det.get("gostos", [])
	_checks(p, gl.map(func(gg: Dictionary) -> String: return str(gg["id"])), gl.map(func(gg: Dictionary) -> String: return str(gg["nome"])),
		func() -> Variant: return v.get("gostos", []), func(l: Array) -> void: v["gostos"] = l, 3)
	_head(p, "Manias (até 2)")
	var ml: Array = det.get("manias", [])
	_checks(p, ml.map(func(m: Dictionary) -> String: return str(m["id"])), ml.map(func(m: Dictionary) -> String: return str(m["nome"])),
		func() -> Variant: return v.get("manias", []), func(l: Array) -> void: v["manias"] = l, 2)
	var tip := Label.new()
	tip.text = "Manias mudam a rotina: fumante sai pra fumar, pontual chega cedo, workaholic fica até tarde. Gostos viram assunto com os colegas e objetos na mesa."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_color_override("font_color", UI.SOFT)
	p.add_child(tip)


func _tab_story() -> void:
	var p := _page("História")
	var l := Label.new()
	l.text = "O que o RH sabe da pessoa (aparece na ficha):"
	p.add_child(l)
	var te := TextEdit.new()
	te.text = str(data.get("historia", ""))
	te.custom_minimum_size = Vector2(0, 220)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.text_changed.connect(func() -> void: data["historia"] = te.text)
	p.add_child(te)
	var caps: Array = data.get("capitulos", [])
	_head(p, "Capítulos que ela conta quando confia em você")
	for i in caps.size():
		var c: Dictionary = caps[i]
		var ce := TextEdit.new()
		ce.text = str(c.get("texto", ""))
		ce.custom_minimum_size = Vector2(0, 70)
		ce.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		ce.text_changed.connect(func() -> void: c["texto"] = ce.text)
		p.add_child(ce)
	var segs: Array = data.get("segredos", [])
	if not segs.is_empty():
		_head(p, "Segredos")
		for s: Dictionary in segs:
			var se := TextEdit.new()
			se.text = str(s.get("texto", ""))
			se.custom_minimum_size = Vector2(0, 60)
			se.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
			se.text_changed.connect(func() -> void: s["texto"] = se.text)
			p.add_child(se)
