class_name NpcEditor
extends Control
## Criador e editor de NPCs. Duas telas: a lista do elenco de uma empresa (aberta pelo menu) e a
## ficha de uma pessoa, com prévia 3D girando ao lado. A ficha mexe em tudo que o jogo usa:
## quem é, corpo, rosto e cabelo, roupa e acessórios, jeito (traços), vida fora do escritório e
## história. O que é salvo vai para NpcStore e vale na próxima partida; aberto de dentro do jogo,
## a mudança também entra na hora.

signal saved(data: Dictionary)
signal closed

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
var _auto_turn := true
var _turn_button: CheckButton
var _compare_button: CheckButton
var _mass_slider: HSlider
var _mass_value: Label
var _updating_mass := false
var _zoom := 1.0
var _tabs: TabContainer
var _status: Label
var _title: Label
var _list: ItemList
var _list_ids: Array = []
var _list_box: VBoxContainer
var _edit_box: VBoxContainer
var _cast: Array = []
var _limits := {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.07, 0.09, 0.97)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	theme = _theme()


func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.17, 0.19, 0.24)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 5
	sb.content_margin_bottom = 5
	t.set_stylebox("normal", "Button", sb)
	var sh := sb.duplicate()
	sh.bg_color = Color(0.24, 0.27, 0.34)
	t.set_stylebox("hover", "Button", sh)
	var sp := sb.duplicate()
	sp.bg_color = Color(0.85, 0.62, 0.2)
	t.set_stylebox("pressed", "Button", sp)
	return t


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
	_root.offset_left = 16
	_root.offset_top = 16
	_root.offset_right = -16
	_root.offset_bottom = -16
	_root.add_theme_constant_override("separation", 16)
	add_child(_root)
	# prévia 3D
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 0.9
	_root.add_child(left)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(1, 0.82, 0.4))
	left.add_child(_title)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.gui_input.connect(_on_view_input)
	left.add_child(svc)
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	svc.add_child(_view)
	_setup_stage()
	# Enquadramentos repetíveis: editar o rosto não depende de perseguir o giro automático.
	var vb := HFlowContainer.new()
	vb.add_theme_constant_override("h_separation", 6)
	_btn(vb, "Corpo inteiro", func() -> void: _focus_preview(false))
	_btn(vb, "Rosto", func() -> void: _focus_preview(true))
	_btn(vb, "Frente", func() -> void: _set_preview_angle(0.0))
	_btn(vb, "Perfil", func() -> void: _set_preview_angle(PI * 0.5))
	_btn(vb, "Costas", func() -> void: _set_preview_angle(PI))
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
	left.add_child(controls)
	var hint := Label.new()
	hint.text = "Arraste para girar · roda do mouse para aproximar"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.66))
	left.add_child(hint)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Color(0.6, 0.85, 0.6))
	left.add_child(_status)
	# lado direito: lista ou ficha
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.1
	_root.add_child(right)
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
	e.background_color = Color(0.2, 0.22, 0.26)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.78, 0.78, 0.82)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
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
	fm.albedo_color = Color(0.32, 0.34, 0.38)
	fm.roughness = 0.95
	floor_m.material_override = fm
	floor_m.position.y = -0.01
	w.add_child(floor_m)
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
	_title.text = "Criador de NPCs · %s" % company.get("nome", "")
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
	info.text = "%d pessoas no elenco · %d %s" % [_cast.size(), free.size(), "mesa livre" if free.size() == 1 else "mesas livres"]
	info.add_theme_color_override("font_color", Color(0.7, 0.75, 0.82))
	_list_box.add_child(info)
	_list = ItemList.new()
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.add_theme_font_size_override("font_size", 16)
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
	_btn(row, "Editar", func() -> void:
		var i := _sel()
		if i >= 0:
			_edit((_cast[i]["data"] as Dictionary).duplicate(true)))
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
		_list.select(0)
		data = (_cast[0]["data"] as Dictionary).duplicate(true)
		_changed()


func _sel() -> int:
	var s := _list.get_selected_items()
	return s[0] if s.size() > 0 else -1


func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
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
	data = d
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
	_list_box.visible = false
	_edit_box.visible = true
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
			_focus_preview(true))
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
	var sv := _btn(row, "Salvar", _save)
	sv.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	_btn(row, "Cancelar", func() -> void:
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
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs.add_child(sc)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 6)
	sc.add_child(vb)
	return vb


func _row(parent: Control, label: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(190, 0)
	l.add_theme_color_override("font_color", Color(0.78, 0.82, 0.88))
	h.add_child(l)
	parent.add_child(h)
	return h


func _head(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", Color(1, 0.82, 0.4))
	parent.add_child(l)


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
	s.custom_minimum_size = Vector2(200, 0)
	var vl := Label.new()
	vl.custom_minimum_size = Vector2(70, 0)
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
	var found := false
	for i in items.size():
		ob.add_item(str(names[i]) if i < names.size() else str(items[i]))
		if str(items[i]) == cur:
			ob.select(i)
			found = true
	if not found and cur != "":
		ob.add_item(cur)
		items = items.duplicate()
		items.append(cur)
		ob.select(ob.item_count - 1)
	var its := items
	ob.item_selected.connect(func(i: int) -> void:
		set_v.call(its[i])
		_changed(rebuild))
	_row(parent, label).add_child(ob)
	return ob


func _color(parent: Control, label: String, swatches: Array, get_v: Callable, set_v: Callable) -> void:
	var h := _row(parent, label)
	var cp := ColorPickerButton.new()
	cp.custom_minimum_size = Vector2(54, 28)
	cp.color = Color.html(str(get_v.call())) if Color.html_is_valid(str(get_v.call())) else Color.GRAY
	cp.edit_alpha = false
	cp.color_changed.connect(func(c: Color) -> void:
		set_v.call("#" + c.to_html(false))
		_changed())
	h.add_child(cp)
	for sw: String in swatches:
		var b := Button.new()
		b.custom_minimum_size = Vector2(26, 26)
		var st := StyleBoxFlat.new()
		st.bg_color = Color.html(sw)
		st.set_corner_radius_all(13)
		b.add_theme_stylebox_override("normal", st)
		b.add_theme_stylebox_override("hover", st)
		b.add_theme_stylebox_override("pressed", st)
		b.pressed.connect(func() -> void:
			cp.color = Color.html(sw)
			set_v.call(sw)
			_changed())
		h.add_child(b)


func _checks(parent: Control, ids: Array, names: Array, get_list: Callable, set_list: Callable, limit := 0, rebuild := false) -> void:
	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 10)
	parent.add_child(flow)
	var boxes: Array = []
	for i in ids.size():
		var cb := CheckBox.new()
		cb.text = str(names[i])
		cb.button_pressed = ids[i] in get_list.call()
		var id := str(ids[i])
		cb.toggled.connect(func(on: bool) -> void:
			var lst: Array = (get_list.call() as Array).duplicate()
			if on and not id in lst:
				if limit > 0 and lst.size() >= limit:
					cb.set_pressed_no_signal(false)
					_status.text = "No máximo %d." % limit
					return
				lst.append(id)
			elif not on:
				lst.erase(id)
			set_list.call(lst)
			_changed(rebuild))
		boxes.append(cb)
		flow.add_child(cb)


func _ap() -> Dictionary:
	return data["aparencia"]


func _vida() -> Dictionary:
	return data["vida"]


# ------------------------------------------------------------------ abas

func _tab_who() -> void:
	var p := _page("Quem é")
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
	note.add_theme_color_override("font_color", Color(0.55, 0.6, 0.66))
	h.add_child(note)
	_options(p, "Sexo", ["f", "m"], ["Mulher", "Homem"], func() -> Variant: return data.get("sexo", "f"), func(v: String) -> void:
		data["sexo"] = v
		_ap()["sexo"] = v)
	var cargos: Array = []
	for c: Dictionary in company.get("cargos", []):
		cargos.append(str(c.get("nome", "")))
	_options(p, "Cargo", cargos, cargos, func() -> Variant: return data.get("cargo", ""), func(v: String) -> void: data["cargo"] = v, false)
	_slider(p, "Salário (R$)", 1500, 40000, 50, func() -> Variant: return data.get("salario", 3000), func(v: float) -> void: data["salario"] = v, "%.0f", false)
	_slider(p, "Habilidade", 0.05, 0.95, 0.01, func() -> Variant: return data.get("habilidade", 0.5), func(v: float) -> void: data["habilidade"] = v, "%.2f", false)
	_slider(p, "Interesse em você", 0.0, 1.0, 0.01, func() -> Variant: return data.get("atracao_chefe", 0.2), func(v: float) -> void: data["atracao_chefe"] = v, "%.2f", false)
	var mesa := Label.new()
	mesa.text = "Mesa: %s" % str(data.get("mesa", "a primeira livre"))
	mesa.add_theme_color_override("font_color", Color(0.55, 0.6, 0.66))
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
	var hairs: Array = []
	for k: String in ["cabelo_f", "cabelo_m"]:
		for hs: String in (DB.looks.get(k, []) as Array):
			if not hs in hairs:
				hairs.append(hs)
	var hn: Array = hairs.map(func(x: String) -> String: return x.replace("_", " ").capitalize())
	_options(p, "Cabelo", hairs, hn, func() -> Variant: return _ap().get("cabelo", "curto"), func(v: String) -> void: _ap()["cabelo"] = v)
	var hc: Array = (DB.generation.get("cabelo_cores", []) as Array).duplicate()
	hc.append_array(DB.generation.get("grisalho", []))
	hc.append_array(["#e8d08a", "#7b1e1e", "#2e4a7a"])
	var uniq: Array = []
	for c: String in hc:
		if not c in uniq:
			uniq.append(c)
	_color(p, "Cor do cabelo", uniq, func() -> Variant: return _ap().get("cabelo_cor", "#2b1d15"), func(v: String) -> void: _ap()["cabelo_cor"] = v)
	var beards: Array = []
	for b: String in (DB.looks.get("barba", []) as Array):
		if not b in beards:
			beards.append(b)
	_options(p, "Barba", beards, beards.map(func(x: String) -> String: return x.capitalize()), func() -> Variant: return _ap().get("barba", "nenhuma"), func(v: String) -> void: _ap()["barba"] = v)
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
	var tops: Array = []
	var bottoms: Array = [""]
	for k: String in (DB.clothes.get("pecas", {}) as Dictionary):
		var is_bottom := false
		for pre: String in BOTTOM_PREFIX:
			if k.begins_with(pre):
				is_bottom = true
		if is_bottom:
			bottoms.append(k)
		else:
			tops.append(k)
	var nice := func(x: String) -> String: return "nenhuma (vestido)" if x == "" else x.replace("_", " ").capitalize()
	_options(p, "Parte de cima", tops, tops.map(nice), func() -> Variant: return _ap().get("blusa", "camiseta"), func(v: String) -> void:
		_ap()["blusa"] = v
		if v.begins_with("vestido"):
			_ap().erase("calca"))
	_color(p, "Cor de cima", ["#ecf0f1", "#d6eaf8", "#1c2833", "#7b241c", "#1a5276", "#145a32", "#4a235a", "#f5cba7"], func() -> Variant: return _ap().get("cor_blusa", "#2c3e50"), func(v: String) -> void: _ap()["cor_blusa"] = v)
	_options(p, "Parte de baixo", bottoms, bottoms.map(nice), func() -> Variant: return _ap().get("calca", ""), func(v: String) -> void:
		if v == "":
			_ap().erase("calca")
		else:
			_ap()["calca"] = v)
	_color(p, "Cor de baixo", ["#1c2833", "#17202a", "#2c3e50", "#5d6d7e", "#7e5109", "#273746", "#ecf0f1"], func() -> Variant: return _ap().get("cor_calca", "#1c2833"), func(v: String) -> void: _ap()["cor_calca"] = v)
	var shoes: Array = (DB.clothes.get("calcados", {}) as Dictionary).keys()
	_options(p, "Calçado", shoes, shoes.map(func(x: String) -> String: return x.capitalize()), func() -> Variant: return _ap().get("calcado", "sapato"), func(v: String) -> void: _ap()["calcado"] = v)
	_color(p, "Cor do calçado", ["#1c1c1c", "#4a2c1d", "#ecf0f1", "#7f8c8d", "#922b21"], func() -> Variant: return _ap().get("cor_calcado", "#1c1c1c"), func(v: String) -> void: _ap()["cor_calcado"] = v)
	var hb := _row(p, "Cinto")
	var cb := CheckBox.new()
	cb.button_pressed = bool(_ap().get("cinto", false))
	cb.toggled.connect(func(on: bool) -> void:
		_ap()["cinto"] = on
		_changed())
	hb.add_child(cb)
	_options(p, "Óculos", ["", "grau", "sol"], ["Sem óculos", "De grau", "Escuros"], func() -> Variant: return _ap().get("oculos", ""), func(v: String) -> void:
		if v == "":
			_ap().erase("oculos")
		else:
			_ap()["oculos"] = v)
	_head(p, "Acessórios")
	var acc: Dictionary = DB.details.get("acessorios", {})
	var ids: Array = acc.keys()
	var names: Array = ids.map(func(k: String) -> String: return str((acc[k] as Dictionary).get("nome", k)))
	_checks(p, ids, names, func() -> Variant: return _ap().get("acessorios", []), func(l: Array) -> void: _ap()["acessorios"] = l, 0, true)
	_color(p, "Cor da gravata", ["#7b241c", "#1a5276", "#1c2833", "#7d6608", "#4a235a"], func() -> Variant: return _ap().get("cor_gravata", "#7b241c"), func(v: String) -> void: _ap()["cor_gravata"] = v)
	_color(p, "Cor do batom", ["#a93226", "#922b3e", "#b0574f", "#7b3f3f", "#c0392b"], func() -> Variant: return _ap().get("cor_batom", "#a93226"), func(v: String) -> void: _ap()["cor_batom"] = v)
	_options(p, "Metal das joias", ["prata", "ouro"], ["Prata", "Ouro"], func() -> Variant: return _ap().get("metal", "prata"), func(v: String) -> void: _ap()["metal"] = v)


func _tab_traits() -> void:
	var p := _page("Jeito")
	var tr: Dictionary = data.get("tracos", {})
	data["tracos"] = tr
	var note := Label.new()
	note.text = "Os traços decidem o que a pessoa faz sozinha e como reage a você."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	p.add_child(note)
	for t: String in DB.traits:
		var td: Dictionary = DB.traits[t]
		var tt := t
		var label := OfficeSim.gtext("%s ↔ %s" % [str(td.get("baixo", "")), str(td.get("alto", t))], data.get("sexo") == "f")
		var s := _slider(p, str(td.get("nome", t)), 0.0, 1.0, 0.01, func() -> Variant: return tr.get(tt, 0.5), func(v: float) -> void: tr[tt] = v, "%.2f", false)
		s.tooltip_text = label
		var l := Label.new()
		l.text = "      " + label
		l.add_theme_font_size_override("font_size", 12)
		l.add_theme_color_override("font_color", Color(0.5, 0.55, 0.6))
		p.add_child(l)


func _tab_life() -> void:
	var p := _page("Vida")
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
	tip.add_theme_color_override("font_color", Color(0.55, 0.6, 0.66))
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
