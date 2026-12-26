extends Control
## Editor de personagem: corpo ao vivo no centro, categorias à esquerda e controles à direita.
## open(ficha) antes de entrar na árvore. Emite saved(ficha) ou canceled.

signal saved(card: Dictionary)
signal canceled

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Hair = preload("res://scripts/reality/view/avatar_hair.gd")
const TABS := [["pessoa", "Pessoa"], ["rosto", "Rosto"], ["olhos", "Olhos"], ["nariz", "Nariz e boca"], ["pele", "Pele"], ["make", "Maquiagem"], ["cabelo", "Cabelo"], ["barba", "Barba"], ["corpo", "Corpo"], ["roupa", "Roupas"], ["enfeite", "Acessórios"],
	["tatuagem", "Tatuagens"], ["historia", "História"], ["mente", "Personalidade"], ["voz", "Voz"]]
const FACE_TABS := ["rosto", "olhos", "nariz", "pele", "make", "cabelo", "barba", "voz"]
## Genes do MakeHuman (looks.rosto) por aba; as formas extras (looks.formas) entram pelo grupo de formas.json.
const FORMAT := {"cabeca_larg": "Largura da cabeça", "cabeca_comp": "Profundidade da cabeça", "rosto_comp": "Comprimento do rosto", "testa": "Altura da testa", "macas": "Maçãs do rosto", "bochechas": "Bochechas", "mandibula": "Mandíbula", "queixo": "Largura do queixo", "queixo_proj": "Projeção do queixo"}
const EYES := {"olhos_tam": "Tamanho", "olhos_dist": "Distância", "olhos_incl": "Inclinação", "palpebra": "Dobra da pálpebra", "olhos_fundo": "Profundidade", "sobrancelha_osso": "Osso da sobrancelha", "sobrancelha_grossa": "Grossura da sobrancelha"}
const NOSE := {"nariz_larg": "Largura", "nariz_comp": "Comprimento", "nariz_ponte": "Ponte", "nariz_ponta": "Largura da ponta"}
const MOUTH := {"boca_larg": "Largura da boca", "labios": "Lábio de baixo", "labio_sup": "Lábio de cima"}
const EARS := {"orelhas": "Tamanho", "orelhas_abertas": "Abertura"}
const BODY_PARTS := {"ombros": "Largura dos ombros", "quadril": "Quadril", "cintura": "Cintura", "barriga": "Barriga", "busto": "Busto", "gluteo": "Glúteos", "perna": "Pernas", "braco": "Braços", "pescoco": "Altura do pescoço", "m_peito": "Músculo do peito", "m_bracos": "Músculo dos braços"}
const HAIR_COL := ["#0c0a0a", "#14100e", "#2b1d15", "#4a3122", "#6e4a2c", "#8c5a34", "#a97142", "#c49a5a", "#e2c98f", "#f0e2bd", "#f4f1ea", "#7a341c", "#a8401f", "#d0642c", "#5e1a28", "#8f8b85", "#d3d0ca", "#b0436a", "#ff5fa2", "#35508f", "#2f8fd0", "#4d3172", "#8a5bd0", "#2f7a5a", "#6fd3a0", "#c1121f"]
const EYE_COL := ["#1a100a", "#2b1a10", "#4a2c18", "#6b4423", "#8a5a2a", "#a5793a", "#8a6a3a", "#7a7a3c", "#5f6b3a", "#4f7a5a", "#3f8f80", "#5b7f99", "#4a8fc4", "#7fb0cf", "#7a8b96", "#9aa3a8"]
const MAKE_COL := ["#d9707a", "#c4574f", "#e08a7a", "#a8433f", "#8c2f45", "#5b1a2c", "#c1121f", "#ff2e7e", "#b0327a", "#7a4b2f", "#b98a3a", "#e8c26a", "#5b3a4a", "#3b4a63", "#1f5fae", "#2ab7a9", "#3f8f4f", "#17181c", "#cfd3da", "#f3d9c4"]
const BEARD := {"nenhuma": "Sem barba", "rala": "Por fazer", "curta": "Curta", "cheia": "Cheia", "lenhador": "Lenhador", "desenhada": "Desenhada", "cavanhaque": "Cavanhaque", "circular": "Circular", "vandyke": "Van Dyke", "ancora": "Âncora", "bigode": "Bigode", "ferradura": "Ferradura", "mosca": "Mosca", "costeletas": "Costeletas"}
const BROWS := {"": "Natural", "fina": "Fina", "grossa": "Cheia", "raspada": "Raspada"}
const GLASSES := {"": "Sem óculos", "grau": "De grau", "redondo": "Redondos", "quadrado": "Quadrados", "sol": "Escuros"}
const MOODS := {"neutro": "Neutro", "felicidade": "Feliz", "raiva": "Bravo", "tristeza": "Triste", "desconfianca": "Desconfiado", "euforia": "Eufórico", "medo": "Assustado", "vergonha": "Sem graça"}
const POSES := {"em_pe": "Parado", "conversar": "Conversando", "discutir": "Discutindo", "rir": "Rindo", "dancar": "Dançando", "sentado": "Sentado", "treinar": "Treinando"}
const LIGHTS := {"estudio": "Estúdio", "dia": "Dia", "noite": "Noite", "festa": "Festa"}
const STYLE := {"basico": "Básico", "praiano": "Praiano", "urbano": "Urbano", "sertanejo": "Sertanejo", "fashion": "Fashion", "social": "Social", "esportivo": "Esportivo", "alternativo": "Alternativo", "romantico": "Romântico"}
const WEAR := {"casual": "Dia a dia", "festa": "Festa", "treino": "Treino", "prova": "Prova", "banho": "Piscina", "pijama": "Pijama"}
const ACC := {"brincos": "Brincos", "colar": "Colar", "pulseira": "Pulseira", "relogio": "Relógio", "anel": "Anel", "argola": "Argolas", "alargador": "Alargador", "gargantilha": "Gargantilha", "piercing_nariz": "Piercing no nariz", "septo": "Piercing no septo", "piercing_sobrancelha": "Piercing na sobrancelha", "piercing_labio": "Piercing no lábio", "batom": "Batom"}
const STORY := [["motivo", "Por que veio", "motivos"], ["familia", "Família", "familias"], ["situacao", "Lá fora", "familia_atual"], ["sonho", "Sonho", "sonhos"], ["medo", "Medo", "medos"], ["inseguranca", "Insegurança", "insegurancas"],
	["conquista", "Conquista", "conquistas"], ["frustracao", "Frustração", "frustracoes"], ["segredo", "Segredo", "segredos"], ["musica", "Música", "musicas"], ["comida", "Comida", "comidas"], ["time", "Time", "times"]]

var _scroll: ScrollContainer
var ctx: Dictionary = {}
var rng_tema := "anonimos"
var card: Dictionary = {}
var looks: Dictionary = {}
var tab := "pessoa"
var _av: Avatar
var _vp: SubViewport
var _cam: Camera3D
var _panel: VBoxContainer
var _title: Label
var _tabs: Dictionary = {}
var _dirty := -1.0
var _yaw := 0.15
var _spin := 0.0
var _zoom := 1.0
var _focus := 0.0               # 0 corpo inteiro, 1 rosto
var _outfit := "casual"
var _rng := RandomNumberGenerator.new()
var _drag := false
var _load: Label
var _set := 0                   # conjunto do armário em edição
var _tat := 0                   # tatuagem em edição
var _mood := "felicidade"
var _pose := ""
var _undo: Array = []           # aparências anteriores
var _redo: Array = []
var _last := ""                 # retrato do estado para saber o que mudou
var _hold := 0.0
var _env: Environment
var _keys: Array[SpotLight3D] = []
const PRESETS := "user://vigiados/aparencias.json"


func open(c: Dictionary) -> void:
	card = c.duplicate(true)
	looks = L.looks_of(card)
	_rng.randomize()
	_fill()
	_last = JSON.stringify(looks)


func _fill() -> void:
	## Ficha antiga ou importada pode vir sem os campos novos.
	for k: String in ["rosto", "corpo", "formas", "pele_det", "make", "cabelo_fx", "armario"]:
		if not looks.get(k) is Dictionary:
			looks[k] = {}
	for k: String in ["tatuagens", "acessorios"]:
		if not looks.get(k) is Array:
			looks[k] = []
	for q: Array in [["cabelo", "curto"], ["textura", "liso"], ["barba", "nenhuma"], ["oculos", ""], ["cabelo_cor", "#2b1d15"], ["cabeca", ""], ["altura", 1.7], ["peso", 0.4], ["musculo", 0.35]]:
		if not looks.has(q[0]):
			looks[q[0]] = q[1]


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = K.DEEP
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	_stage()
	var v := K.vbox(18)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var top := K.hbox(16)
	top.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(top)
	var cb := L.btn("Cancelar", func() -> void: canceled.emit(), 24)
	cb.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(cb)
	_title = K.label(card["nome"], 60, K.WHITE, K.TITLE)
	_title.clip_text = true
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_title)
	for q: Array in [["Desfazer", undo], ["Refazer", redo], ["Sortear aparência", random_face], ["Sortear personalidade", random_mind], ["Sortear tudo", random_all]]:
		var b := L.btn(q[0], q[1], 24)
		b.size_flags_vertical = SIZE_SHRINK_CENTER
		top.add_child(b)
	var ok := L.btn("Salvar", _save, 30, K.PINK)
	ok.custom_minimum_size = Vector2(200, 62)
	top.add_child(ok)
	var h := K.hbox(0)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.mouse_filter = MOUSE_FILTER_IGNORE
	v.add_child(h)
	var rail := K.vbox(5)
	rail.custom_minimum_size.x = 236
	h.add_child(rail)
	for t: Array in TABS:
		var b := L.btn(t[1], show_tab.bind(t[0]), 25)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size.y = 46
		_tabs[t[0]] = b
		rail.add_child(b)
	var mid := L.spring()
	h.add_child(mid)
	_load = K.label("Montando o corpo...", 24, K.SOFT)
	_load.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 10)
	_load.grow_horizontal = GROW_DIRECTION_BOTH
	mid.add_child(_load)
	var look := K.vbox(6)
	look.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 8)
	look.grow_vertical = GROW_DIRECTION_BEGIN
	mid.add_child(look)
	for q: Array in [["Expressão", MOODS, func(k: String) -> void: _mood = k], ["Pose", POSES, func(k: String) -> void: _pose = k], ["Luz", LIGHTS, _light]]:
		var ob := OptionButton.new()
		L.wire(ob)
		ob.custom_minimum_size = Vector2(200, 40)
		var ks: Array = q[1].keys()
		for k: String in ks:
			ob.add_item("%s: %s" % [q[0], q[1][k]])
		if q[0] == "Expressão":
			ob.select(1)
		var pick: Callable = q[2]
		ob.item_selected.connect(func(i: int) -> void: pick.call(ks[i]))
		look.add_child(ob)
	var p := PanelContainer.new()
	p.custom_minimum_size.x = 640
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.94), 16, 0, K.LINE, 24))
	h.add_child(p)
	_panel = K.vbox(12)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", 14)
	m.add_child(_panel)
	_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll = K.scroll(m)
	p.add_child(_scroll)
	add_child(L.margin(v, 60, 36))
	show_tab("pessoa")
	(_tabs["pessoa"] as Control).grab_focus()


func _save() -> void:
	saved.emit(result())


func result() -> Dictionary:
	if str(card["nome"]).strip_edges() == "":
		card["nome"] = card["apelido"] if str(card["apelido"]).strip_edges() != "" else "Sem Nome"
	if str(card["apelido"]).strip_edges() == "":
		card["apelido"] = str(card["nome"]).get_slice(" ", 0)
	looks["idade"] = card["idade"]
	card["looks"] = Wardrobe.outfit(looks, L.seed_of(card), "casual")
	card["taken"] = "namorando" in str(card["bio"]["situacao"]) or "casad" in str(card["bio"]["situacao"])
	card["bio"]["origem"] = "%s, %s" % [card["cidade"], card["uf"]]
	card["bio"]["bordao"] = card["voz"]["bordao"]
	return card.duplicate(true)


# ------------------------------------------------------------------ estúdio

func _stage() -> void:
	var sc := SubViewportContainer.new()
	sc.stretch = true
	sc.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sc.gui_input.connect(_orbit)
	sc.mouse_default_cursor_shape = CURSOR_DRAG
	add_child(sc)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.mesh_lod_threshold = 0.0
	sc.add_child(_vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("0c1230")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.66, 0.7, 0.85)
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.tonemap_exposure = 1.05
	e.ssao_enabled = true
	e.ssao_radius = 0.15
	we.environment = e
	_env = e
	_vp.add_child(we)
	for q: Array in [[Vector3(-1.7, 2.6, 2.9), 5.5, Color(1.0, 0.93, 0.85), true], [Vector3(2.4, 1.5, 2.4), 1.7, Color(0.8, 0.88, 1.0), false], [Vector3(1.7, 2.5, -2.0), 6.0, Color("ff6fa6"), false], [Vector3(-1.9, 2.3, -2.0), 5.0, Color("6fe9ff"), false]]:
		var l := SpotLight3D.new()
		l.light_color = q[2]
		l.light_energy = q[1]
		l.spot_range = 9.0
		l.spot_angle = 40.0
		l.spot_attenuation = 0.6
		l.shadow_enabled = q[3]
		l.shadow_bias = 0.01
		l.shadow_normal_bias = 0.4
		_vp.add_child(l)
		_keys.append(l)
		l.look_at_from_position(q[0], Vector3(0, 1.05, 0))
	# palco redondo e fundo em degradê
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.78
	cm.bottom_radius = 0.84
	cm.height = 0.08
	cm.radial_segments = 96
	disc.mesh = cm
	disc.position.y = -0.04
	disc.material_override = _mat(Color("1a2350"), 0.35)
	_vp.add_child(disc)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.8
	tm.outer_radius = 0.825
	tm.rings = 96
	ring.mesh = tm
	ring.position.y = -0.005
	var rm := _mat(K.PINK, 0.4)
	rm.emission_enabled = true
	rm.emission = K.PINK
	rm.emission_energy_multiplier = 1.6
	ring.material_override = rm
	_vp.add_child(ring)
	var back := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(16, 9)
	back.mesh = qm
	back.position = Vector3(0, 1.2, -4.0)
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color("3a2f86"))
	g.gradient.set_color(1, Color("0c1230"))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 1.0)
	bm.albedo_texture = g
	back.material_override = bm
	_vp.add_child(back)
	_cam = Camera3D.new()
	_cam.cull_mask = 0x7FFFF                # estúdio: sem a luz da casa (reality_luz.gdshaderinc)
	_cam.fov = 24.0
	_vp.add_child(_cam)
	_av = Avatar.new()
	_vp.add_child(_av)
	_av.setup(looks, L.seed_of(card))
	_av.selected = true
	_frame(1.0)


func _light(id: String) -> void:
	## A mesma pessoa em luzes diferentes: o rosto precisa funcionar em todas.
	var t: Dictionary = {"estudio": [[5.5, Color(1.0, 0.93, 0.85)], [1.7, Color(0.8, 0.88, 1.0)], [6.0, Color("ff6fa6")], [5.0, Color("6fe9ff")], 0.4, Color(0.66, 0.7, 0.85)],
		"dia": [[8.0, Color(1.0, 0.97, 0.9)], [3.2, Color(0.75, 0.86, 1.0)], [2.0, Color(1.0, 0.95, 0.85)], [2.0, Color(0.85, 0.93, 1.0)], 0.9, Color(0.72, 0.80, 0.92)],
		"noite": [[2.6, Color(1.0, 0.72, 0.45)], [0.6, Color(0.45, 0.55, 0.9)], [1.6, Color(0.5, 0.6, 1.0)], [1.2, Color(1.0, 0.7, 0.45)], 0.14, Color(0.35, 0.42, 0.7)],
		"festa": [[3.6, Color("ff2e7e")], [3.2, Color("19e3ff")], [7.0, Color("ffc93c")], [7.0, Color("8a5bff")], 0.12, Color(0.5, 0.35, 0.7)]}
	var q: Array = []
	var all: Array = t.values()
	q = all[LIGHTS.keys().find(id)]
	for i in 4:
		_keys[i].light_energy = q[i][0]
		_keys[i].light_color = q[i][1]
	_env.ambient_light_energy = q[4]
	_env.ambient_light_color = q[5]


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(JSON.stringify(looks))
	_restore(_undo.pop_back())


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(JSON.stringify(looks))
	_restore(_redo.pop_back())


func _restore(t: String) -> void:
	var d: Variant = JSON.parse_string(t)
	if d is Dictionary:
		looks = d
		_fill()
		_last = JSON.stringify(looks)
		_dirty = 0.02
		show_tab(tab)


func _mat(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _orbit(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_drag = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom = maxf(0.6, _zoom * 0.92)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom = minf(1.4, _zoom * 1.08)
	elif e is InputEventMouseMotion and _drag:
		_yaw += e.relative.x * 0.009
		_spin = e.relative.x * 0.009


func _process(dt: float) -> void:
	if _av == null:
		return
	if not _drag:
		_spin *= exp(-5.0 * dt)
		_yaw += _spin
	if _dirty >= 0.0:
		_dirty -= dt
		if _dirty < 0.0:
			if _av._job != null:
				_dirty = 0.05          # espera o corpo que está sendo montado e refaz com o último ajuste
			else:
				_av.seed_v = L.seed_of(card)
				looks["idade"] = card["idade"]
				_av.set_looks(looks)
	if _hold > 0.0:
		# guarda um passo de desfazer quando a mão para de mexer no controle
		_hold -= dt
		if _hold <= 0.0:
			var now := JSON.stringify(looks)
			if now != _last:
				_undo.append(_last)
				if _undo.size() > 60:
					_undo.pop_front()
				_redo.clear()
				_last = now
	var close := tab in FACE_TABS
	var pose := _pose if _pose != "" else ("conversar" if tab in ["voz", "historia"] else "em_pe")
	_av.tick({"pos": Vector3.ZERO, "yaw": _yaw, "warp": true, "pose": pose, "seat": 0.46, "talking": tab == "voz" or pose in ["conversar", "discutir"], "emotion": _mood, "emo_w": 0.0 if _mood == "neutro" else (0.35 if _mood == "felicidade" else 0.85),
		"look_at": _cam.global_position if absf(angle_difference(0.0, _yaw)) < 0.9 else Vector3.INF}, dt, dt)
	_focus = lerpf(_focus, 1.0 if close else 0.0, 1.0 - exp(-6.0 * dt))
	_frame(dt)
	_load.visible = not _av.ready_body()


func _frame(_dt: float) -> void:
	var H := _av.head_h if _av.ready_body() else float(looks.get("altura", 1.7))
	var body_c := Vector3(0, H * 0.5, 0)
	var head_c := Vector3(0, H * 0.925, 0)
	var c := body_c.lerp(head_c, _focus)
	var dist := lerpf(H * 1.18 / (2.0 * tan(deg_to_rad(12.0))), 1.15, _focus) * _zoom
	# o centro livre entre o menu e o painel fica à esquerda do meio da tela
	var shift := dist * tan(deg_to_rad(12.0)) * 0.36
	_cam.position = c + Vector3(shift, 0.04, dist)
	_cam.look_at(c + Vector3(shift, 0, 0))


func touch() -> void:
	_dirty = 0.12
	_hold = 0.6


# ------------------------------------------------------------------ painel

func _keep_scroll(y: int) -> void:
	## Refazer a aba não pode jogar a pessoa de volta para o topo da lista.
	await get_tree().process_frame
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = y


func show_tab(id: String) -> void:
	var keep := _scroll.scroll_vertical if tab == id else 0
	tab = id
	_keep_scroll.call_deferred(keep)
	for t: String in _tabs:
		L.dressed(_tabs[t], t == id)
	K.clear(_panel)
	if not id in ["roupa", "tatuagem"] and _outfit != "casual":
		_set = 0
		_wear("casual")
	match id:
		"pessoa": _tab_person()
		"rosto": _tab_face()
		"olhos": _tab_eyes()
		"nariz": _tab_nose()
		"pele": _tab_skin()
		"make": _tab_make()
		"cabelo": _tab_hair()
		"barba": _tab_beard()
		"corpo": _tab_body()
		"roupa": _tab_clothes()
		"enfeite": _tab_extras()
		"tatuagem": _tab_tattoo()
		"historia": _tab_story()
		"mente": _tab_mind()
		"voz": _tab_voice()


func _head(t: String) -> void:
	if _panel.get_child_count() > 0:
		_panel.add_child(L.gap(0, 8))
	_panel.add_child(K.label(t, 30, K.CYAN, K.HEAD))


func _field(name_: String, c: Control) -> void:
	var h := K.hbox(14)
	var l := K.label(name_, 21, K.WHITE)
	l.custom_minimum_size.x = 150
	h.add_child(l)
	c.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(c)
	_panel.add_child(h)


func _tab_person() -> void:
	_head("Quem é")
	_field("Nome", L.edit(card["nome"], func(t: String) -> void:
		card["nome"] = t.left(40)
		_title.text = t
		touch()))
	_field("Apelido", L.edit(card["apelido"], func(t: String) -> void: card["apelido"] = t.left(18)))
	_field("Profissão", L.edit(card["profissao"], func(t: String) -> void: card["profissao"] = t.left(44)))
	var city := OptionButton.new()
	L.wire(city)
	city.fit_to_longest_item = false
	var all: Array = Defs.db().elenco["cidades"]
	for i in all.size():
		city.add_item("%s, %s" % all[i])
		if all[i][0] == card["cidade"]:
			city.select(i)
	city.item_selected.connect(func(i: int) -> void:
		card["cidade"] = all[i][0]
		card["uf"] = all[i][1]
		for rg: String in Defs.db().elenco["regioes"]:
			if card["uf"] in Defs.db().elenco["regioes"][rg]:
				card["regiao"] = rg
				card["voz"]["regiao"] = rg)
	_field("Cidade", city)
	_panel.add_child(L.slider("Idade", card["idade"], 21, 75, func(x: float) -> void:
		card["idade"] = int(x)
		touch(), func(x: float) -> String: return "%d anos" % int(x), 1.0, 150))
	_head("Gênero")
	_panel.add_child(L.seg([["f", "Mulher"], ["m", "Homem"]], card["sexo"], func(x: String) -> void:
		if x != card["sexo"]:
			card["sexo"] = x
			var alt := looks["altura"] as float
			random_face()
			looks["altura"] = clampf(alt + (0.12 if x == "m" else -0.12), 1.45, 2.05)))
	_head("Sente atração por")
	_panel.add_child(L.seg([["h", "Gênero oposto"], ["g", "Mesmo gênero"], ["b", "Os dois"]], card["orientacao"], func(x: String) -> void: card["orientacao"] = x))


func _pct(x: float) -> String:
	return "%d" % roundi(x * 100.0)


func _gene(part: String, key: String, name_: String) -> void:
	var d: Dictionary = looks if part == "_barba" else looks[part]
	_panel.add_child(L.slider(name_, float(d.get(key, 0.0)), -1.0, 1.0, func(x: float) -> void:
		d[key] = x
		touch(), func(x: float) -> String: return ("+" if x > 0.004 else "") + _pct(x), 0.01, 250))


func _swatches(cols: Array, cur: String, cb: Callable) -> void:
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	var all: Array = []
	var paint := func(b: Button, on: bool) -> void:
		var s := K.box(Color(b.get_meta("c")), 30, 5 if on else 2, K.WHITE if on else K.LINE, 0)
		for n: String in ["normal", "pressed"]:
			b.add_theme_stylebox_override(n, s)
		var hv := s.duplicate() as StyleBoxFlat
		hv.border_color = K.CYAN
		b.add_theme_stylebox_override("hover", hv)
	for c: String in cols:
		var b := Button.new()
		L.wire(b)
		b.custom_minimum_size = Vector2(56, 56)
		b.set_meta("c", c)
		paint.call(b, c == cur)
		all.append(b)
		b.pressed.connect(func() -> void:
			for x: Button in all:
				paint.call(x, x == b)
			cb.call(c)
			touch())
		g.add_child(b)
	_panel.add_child(g)


func _chips(d: Dictionary, cur: String, cols: int, cb: Callable) -> void:
	_panel.add_child(L.seg(d.keys().map(func(k: String) -> Array: return [k, d[k]]), cur, func(x: String) -> void:
		cb.call(x)
		touch(), 22, cols))


func _forms(groups: Array) -> void:
	## As formas extras do grupo, na ordem de formas.json.
	var all: Dictionary = Wardrobe.shapes_data()
	var d: Dictionary = looks["formas"]
	for id: String in all:
		if all[id]["grupo"] in groups:
			_panel.add_child(L.slider(all[id]["nome"], float(d.get(id, 0.0)), -1.0, 1.0, func(x: float) -> void:
				if absf(x) < 0.015:
					d.erase(id)
				else:
					d[id] = x
				touch(), func(x: float) -> String: return ("+" if x > 0.004 else "") + _pct(x), 0.01, 250))


func _amount(part: String, key: String, name_: String, def := 0.0) -> void:
	## Controle de 0 a 100 dentro de um grupo da aparência.
	var d: Dictionary = looks[part]
	_panel.add_child(L.slider(name_, float(d.get(key, def)), 0.0, 1.0, func(x: float) -> void:
		d[key] = x
		touch(), _pct, 0.01, 250))


func _reset(txt: String, what: Callable) -> void:
	_panel.add_child(L.btn(txt, func() -> void:
		what.call()
		touch()
		show_tab(tab), 20))


func _tab_face() -> void:
	_head("Começar por um tipo")
	var types: Array = Wardrobe.data()["aparencia"]["rostos"]
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	for i in types.size():
		fl.add_child(L.btn("Tipo %d" % (i + 1), func() -> void:
			for k: String in types[i]:
				if types[i][k] is float or types[i][k] is int:
					looks["rosto"][k] = clampf(float(types[i][k]), -1.0, 1.0)
			touch()
			show_tab("rosto"), 20))
	_panel.add_child(fl)
	var h := K.hbox(8)
	h.add_child(L.btn("Misturar com outro rosto", mix_face, 21))
	h.add_child(L.btn("Mudar só um pouco", nudge_face, 21))
	_panel.add_child(h)
	_head("Formato")
	for k: String in FORMAT:
		_gene("rosto", k, FORMAT[k])
	_forms(["Formato"])
	_head("Orelhas")
	for k: String in EARS:
		_gene("rosto", k, EARS[k])
	_forms(["Orelhas"])
	_head("Assimetria")
	_panel.add_child(K.label("Rosto de verdade não é igual dos dois lados. Um pouco disso tira a cara de boneco.", 20, K.SOFT, K.BODY, true))
	_forms(["Assimetria"])
	_reset("Zerar o rosto", func() -> void:
		var keep := {"olhos_cor": looks["rosto"].get("olhos_cor", "#4a2c18")}
		looks["rosto"] = keep
		for id: String in (looks["formas"] as Dictionary).keys():
			if Wardrobe.shapes_data().get(id, {}).get("grupo", "") in ["Formato", "Olhos", "Nariz", "Boca", "Orelhas", "Assimetria"]:
				looks["formas"].erase(id))
	_head("Aparências guardadas")
	_saved_looks()


func _tab_eyes() -> void:
	_head("Cor dos olhos")
	_swatches(EYE_COL, str(looks.get("olhos_cor", "")), func(c: String) -> void:
		looks["olhos_cor"] = c
		looks["rosto"]["olhos_cor"] = c)
	_head("Outro olho")
	_swatches(["#000000"] + EYE_COL.slice(2, 14), str(looks.get("olhos_cor2", "#000000")), func(c: String) -> void: looks["olhos_cor2"] = "" if c == "#000000" else c)
	_panel.add_child(K.label("Preto deixa os dois iguais.", 19, K.SOFT))
	_head("Olhos")
	for k: String in EYES:
		_gene("rosto", k, EYES[k])
	_forms(["Olhos"])
	_head("Sobrancelha")
	_chips(BROWS, str(looks.get("sobrancelha", "")), 4, func(x: String) -> void: looks["sobrancelha"] = x)
	_swatches(HAIR_COL.slice(0, 16), str(looks.get("sobrancelha_cor", looks["cabelo_cor"])), func(c: String) -> void: looks["sobrancelha_cor"] = c)


func _tab_nose() -> void:
	_head("Nariz")
	for k: String in NOSE:
		_gene("rosto", k, NOSE[k])
	_forms(["Nariz"])
	_head("Boca")
	for k: String in MOUTH:
		_gene("rosto", k, MOUTH[k])
	_forms(["Boca"])


func _tab_skin() -> void:
	_head("Tom")
	var skin := func() -> void:
		looks["pele"] = Anatomy.skin_color(float(looks.get("melanina", 0.4)), float(looks.get("subtom", 0.0)))
		touch()
	_panel.add_child(L.slider("Tom", float(looks.get("melanina", 0.4)), 0.08, 1.0, func(x: float) -> void:
		looks["melanina"] = x
		skin.call(), _pct))
	_panel.add_child(L.slider("Subtom frio ou quente", float(looks.get("subtom", 0.0)), -1.0, 1.0, func(x: float) -> void:
		looks["subtom"] = x
		skin.call(), _pct))
	_head("Marcas")
	for q: Array in [["sardas", "Sardas"], ["pintas", "Pintas"], ["olheiras", "Olheiras"], ["rugas", "Rugas"], ["vermelhidao", "Vermelhidão e espinhas"], ["oleosidade", "Brilho da pele"], ["manchas", "Manchas de sol"], ["vitiligo", "Vitiligo"]]:
		_amount("pele_det", q[0], q[1], 0.15 if q[0] == "pintas" else (0.25 if q[0] == "oleosidade" else 0.0))
	_head("Cicatriz")
	_chips(_named("cicatrizes"), str(looks["pele_det"].get("cicatriz", "")), 3, func(x: String) -> void: looks["pele_det"]["cicatriz"] = x)


func _named(list: String) -> Dictionary:
	var d: Variant = L.read("res://data/reality/pele.json", {})
	var out := {}
	for q: Array in d.get(list, []):
		out[q[0]] = q[1]
	return out


func _tint(key: String, name_: String) -> void:
	## Cor e força de um item de maquiagem.
	_head(name_)
	var cur: Array = looks["make"].get(key, ["#d9707a", 0.0])
	_swatches(MAKE_COL, str(cur[0]), func(c: String) -> void:
		var v: Array = looks["make"].get(key, [c, 0.0])
		looks["make"][key] = [c, maxf(0.35, float(v[1]))])
	_panel.add_child(L.slider("Força", float(cur[1]), 0.0, 1.0, func(x: float) -> void:
		var v: Array = looks["make"].get(key, ["#d9707a", 0.0])
		looks["make"][key] = [v[0], x]
		touch(), _pct))


func _tab_make() -> void:
	_head("Batom")
	_swatches(["#000000"] + MAKE_COL, str(looks["make"].get("batom", "#000000")), func(c: String) -> void: looks["make"]["batom"] = "" if c == "#000000" else c)
	_panel.add_child(K.label("Preto deixa a cor natural dos lábios.", 19, K.SOFT))
	_amount("make", "gloss", "Brilho nos lábios")
	_tint("sombra", "Sombra")
	_head("Delineado")
	_chips(_named("delineado"), str(looks["make"].get("delineado", "")), 3, func(x: String) -> void: looks["make"]["delineado"] = x)
	_tint("blush", "Blush")
	_head("Contorno e iluminador")
	_amount("make", "contorno", "Força")
	_reset("Tirar a maquiagem", func() -> void: looks["make"] = {})


func _tab_hair() -> void:
	_panel.add_child(K.label("Todo penteado serve para qualquer pessoa.", 21, K.SOFT))
	var groups := {}
	for id: String in Hair.STYLES:
		var g := str(Hair.STYLES[id][1])
		if not groups.has(g):
			groups[g] = {}
		groups[g][id] = Hair.STYLES[id][0]
	for g: String in groups:
		_head(g)
		_chips(groups[g], str(looks["cabelo"]), 3, func(x: String) -> void:
			looks["cabelo"] = x
			show_tab.call_deferred("cabelo"))
	_head("Ajuste")
	for q: Array in [["comp", "Comprimento"], ["volume", "Volume"], ["topo", "Altura no topo"], ["lado", "Jogado para o lado"], ["frizz", "Frizz"]]:
		_gene("cabelo_fx", q[0], q[1])
	_head("Raspado")
	_chips(Hair.SHAVES, str(looks["cabelo_fx"].get("raspa", "")), 3, func(x: String) -> void: looks["cabelo_fx"]["raspa"] = x)
	_head("Fio")
	_chips({"liso": "Liso", "ondulado": "Ondulado", "cacheado": "Cacheado", "crespo": "Crespo"}, looks["textura"], 4, func(x: String) -> void: looks["textura"] = x)
	_head("Cor")
	_swatches(HAIR_COL, str(looks["cabelo_cor"]), func(c: String) -> void: looks["cabelo_cor"] = c)
	_field("Cor exata", _picker(str(looks["cabelo_cor"]), func(c: String) -> void: looks["cabelo_cor"] = c))
	_head("Segunda cor")
	_chips(Hair.TINTS, str(looks["cabelo_fx"].get("tinta", "luzes")), 3, func(x: String) -> void: looks["cabelo_fx"]["tinta"] = x)
	_swatches(["#000000"] + HAIR_COL.slice(4), str(looks.get("mechas_cor", "#000000")), func(c: String) -> void:
		if c == "#000000":
			looks.erase("mechas_cor")
		else:
			looks["mechas_cor"] = c)
	_panel.add_child(K.label("O primeiro quadro tira a segunda cor.", 19, K.SOFT))


func _picker(cur: String, cb: Callable) -> ColorPickerButton:
	var b := ColorPickerButton.new()
	b.color = Color.html(cur) if Color.html_is_valid(cur) else Color.WHITE
	b.custom_minimum_size = Vector2(120, 44)
	b.edit_alpha = false
	b.color_changed.connect(func(c: Color) -> void:
		cb.call("#" + c.to_html(false))
		touch())
	return b


func _tab_beard() -> void:
	_head("Barba")
	_chips(BEARD, looks["barba"], 3, func(x: String) -> void: looks["barba"] = x)
	_gene("_barba", "barba_comp", "Comprimento")
	_head("Cor da barba")
	_swatches(HAIR_COL.slice(0, 17), str(looks.get("barba_cor", looks["cabelo_cor"])), func(c: String) -> void: looks["barba_cor"] = c)


func _tab_body() -> void:
	_head("Começar por um tipo")
	var fl := HFlowContainer.new()
	fl.add_theme_constant_override("h_separation", 8)
	fl.add_theme_constant_override("v_separation", 8)
	for q: Array in [["Magro", 0.16, 0.25, {}], ["Atlético", 0.24, 0.66, {"ombros": 0.3, "cintura": -0.2}], ["Forte", 0.36, 0.92, {"ombros": 0.6, "m_peito": 0.7, "m_bracos": 0.8}], ["Médio", 0.42, 0.36, {}], ["Curvilíneo", 0.48, 0.32, {"quadril": 0.7, "gluteo": 0.7, "cintura": -0.4, "busto": 0.5}], ["Cheio", 0.66, 0.32, {"barriga": 0.35, "cintura": 0.25}], ["Gordo", 0.88, 0.36, {"barriga": 0.7, "cintura": 0.5}]]:
		fl.add_child(L.btn(q[0], func() -> void:
			for k: String in BODY_PARTS:
				looks["corpo"].erase(k)
			looks["corpo"].merge(q[3], true)
			looks["peso"] = q[1]
			looks["corpo"]["gordura"] = q[1]
			looks["musculo"] = q[2]
			looks["corpo"]["musculo"] = q[2]
			touch()
			show_tab("corpo"), 20))
	_panel.add_child(fl)
	_head("Medidas")
	_panel.add_child(L.slider("Altura", float(looks["altura"]), 1.40, 2.10, func(x: float) -> void:
		looks["altura"] = x
		touch(), func(x: float) -> String: return ("%.2f m" % x).replace(".", ",")))
	_panel.add_child(L.slider("Peso", float(looks["peso"]), 0.05, 1.0, func(x: float) -> void:
		looks["peso"] = x
		looks["corpo"]["gordura"] = x
		touch(), func(x: float) -> String:
			var q := looks.duplicate(true)
			q["peso"] = x
			q["corpo"]["gordura"] = x
			return "%d kg" % roundi(Anatomy.kg(q))))
	_panel.add_child(L.slider("Músculo", float(looks["musculo"]), 0.05, 1.0, func(x: float) -> void:
		looks["musculo"] = x
		looks["corpo"]["musculo"] = x
		touch(), _pct))
	_head("Proporção")
	_forms(["Proporção"])
	_head("Tronco")
	for k: String in ["ombros", "m_peito", "busto", "cintura", "barriga", "pescoco"]:
		if k != "busto" or card["sexo"] == "f":
			_gene("corpo", k, BODY_PARTS[k])
	_forms(["Tronco"])
	_head("Braços")
	_gene("corpo", "m_bracos", BODY_PARTS["m_bracos"])
	_gene("corpo", "braco", BODY_PARTS["braco"])
	_forms(["Braços"])
	_head("Quadril e pernas")
	for k: String in ["quadril", "gluteo", "perna"]:
		_gene("corpo", k, BODY_PARTS[k])
	_forms(["Pernas"])
	_head("Na prova")
	for k: String in ["forca", "resistencia", "agilidade", "equilibrio", "natacao"]:
		_panel.add_child(L.slider({"forca": "Força", "resistencia": "Resistência", "agilidade": "Agilidade", "equilibrio": "Equilíbrio", "natacao": "Natação"}[k], float(card["skills"][k]), 0.05, 0.98, func(x: float) -> void: card["skills"][k] = x, _pct))


func _wear(id: String) -> void:
	_outfit = id
	_av.set_outfit("%s:%d" % [id, _set] if _set > 0 else id)


func _piece(side: String, key: String) -> void:
	## Escolha de uma peça: grupos do catálogo, cor, cor exata e estampa.
	var cat: Dictionary = Wardrobe.data()["catalogo"][side]
	var c := _current()
	for g: String in cat:
		_panel.add_child(K.label(g, 19, K.SOFT, K.HEAD))
		_chips(cat[g], str(c.get(key, "")), 3, func(x: String) -> void:
			_current()[key] = x
			if key == "blusa" and x.begins_with("vestido") or x in ["maio", "camisola"]:
				_current()["calca"] = "nenhuma"
			elif key == "blusa" and str(_current().get("calca", "")) == "nenhuma":
				_current()["calca"] = "calca_jeans"
			show_tab.call_deferred("roupa"))
	var ck: String = {"blusa": "cor_blusa", "calca": "cor_calca", "calcado": "cor_calcado"}[key]
	_swatches(Wardrobe.data()["paleta"], str(c.get(ck, "")), func(x: String) -> void: _current()[ck] = x)
	_field("Cor exata", _picker(str(c.get(ck, "#ffffff")), func(x: String) -> void: _current()[ck] = x))
	if key == "calcado":
		return
	var ek := "estampa_" + key
	var pat: Variant = c.get(ek, "liso")
	var now := {"tipo": str(pat), "cor2": "#f0e3c8", "escala": 1.0}
	if pat is Dictionary:
		now.merge(pat, true)
	var names := {}
	for q: Array in Wardrobe.data()["estampas"]:
		if key == "blusa" or q[0] != "faixa_peito":
			names[q[0]] = q[1]
	_panel.add_child(K.label("Estampa", 19, K.SOFT, K.HEAD))
	_chips(names, now["tipo"], 4, func(x: String) -> void:
		now["tipo"] = x
		_current()[ek] = now
		show_tab.call_deferred("roupa"))
	if now["tipo"] != "liso":
		_field("Cor da estampa", _picker(str(now["cor2"]), func(x: String) -> void:
			now["cor2"] = x
			_current()[ek] = now))
		_panel.add_child(L.slider("Tamanho", float(now["escala"]), 0.4, 2.5, func(x: float) -> void:
			now["escala"] = x
			_current()[ek] = now
			touch(), func(x: float) -> String: return ("%.1f" % x).replace(".", ",")))


func _current() -> Dictionary:
	## O conjunto que está sendo montado. Na primeira mexida copia o que a pessoa já vestia.
	var arm: Dictionary = looks["armario"]
	if not arm.has(_outfit) or (arm[_outfit] as Array).is_empty():
		var base := Wardrobe.outfit(looks, L.seed_of(card), _outfit)
		var c := {}
		for k: String in ["blusa", "cor_blusa", "estampa_blusa", "calca", "cor_calca", "estampa_calca", "calcado", "cor_calcado"]:
			if base.has(k):
				c[k] = base[k]
		arm[_outfit] = [c]
		_set = 0
	_set = clampi(_set, 0, arm[_outfit].size() - 1)
	return arm[_outfit][_set]


func _tab_clothes() -> void:
	_head("Ocasião")
	var wear := WEAR.duplicate()
	wear.erase("prova")
	_panel.add_child(L.seg(wear.keys().map(func(k: String) -> Array: return [k, wear[k]]), _outfit, func(x: String) -> void:
		_set = 0
		_wear(x)
		show_tab.call_deferred("roupa"), 22, 3))
	var own: Array = looks["armario"].get(_outfit, [])
	if own.is_empty():
		_panel.add_child(K.label("Hoje o jogo escolhe pelo estilo. Monte os conjuntos aqui e a pessoa passa a usar só o que está no armário dela.", 21, K.SOFT, K.BODY, true))
		_head("Estilo")
		_chips(STYLE, str(looks.get("estilo", "basico")), 3, func(x: String) -> void: looks["estilo"] = x)
		_panel.add_child(L.btn("Montar o armário de " + str(WEAR[_outfit]).to_lower(), func() -> void:
			_current()
			touch()
			show_tab("roupa"), 24, K.PINK))
		return
	_head("Conjuntos")
	var h := K.hbox(8)
	for i in own.size():
		h.add_child(L.btn(str(i + 1), func() -> void:
			_set = i
			_wear(_outfit)
			show_tab("roupa"), 24, K.PINK if i == _set else Color(0, 0, 0, 0)))
	if own.size() < 6:
		h.add_child(L.btn("Mais um", func() -> void:
			looks["armario"][_outfit].append(_current().duplicate(true))
			_set = looks["armario"][_outfit].size() - 1
			_wear(_outfit)
			show_tab("roupa"), 22))
	h.add_child(L.btn("Tirar este", func() -> void:
		looks["armario"][_outfit].remove_at(_set)
		if looks["armario"][_outfit].is_empty():
			looks["armario"].erase(_outfit)
		_set = 0
		_wear(_outfit)
		touch()
		show_tab("roupa"), 22))
	_panel.add_child(h)
	_head("Parte de cima")
	_piece("cima", "blusa")
	if str(_current().get("calca", "")) != "nenhuma" or not str(_current().get("blusa", "")).begins_with("vestido"):
		_head("Parte de baixo")
		_piece("baixo", "calca")
	_head("Nos pés")
	_piece("pe", "calcado")


func _tab_extras() -> void:
	_head("Na cabeça")
	_chips(Hair.HATS, str(looks.get("cabeca", "")), 3, func(x: String) -> void: looks["cabeca"] = x)
	_field("Cor", _picker(str(looks.get("cor_cabeca", "#1c1c22")), func(c: String) -> void: looks["cor_cabeca"] = c))
	_field("Detalhe", _picker(str(looks.get("cor_cabeca2", "#d8d2c4")), func(c: String) -> void: looks["cor_cabeca2"] = c))
	_head("Óculos")
	_chips(GLASSES, looks["oculos"], 3, func(x: String) -> void: looks["oculos"] = x)
	_head("Acessórios")
	for k: String in ACC:
		if k == "batom":
			continue
		var h := K.hbox(14)
		h.add_child(L.sw(k in looks["acessorios"], func(v: bool) -> void:
			(looks["acessorios"] as Array).erase(k)
			if v:
				looks["acessorios"].append(k)
			touch()))
		h.add_child(K.label(ACC[k], 23, K.WHITE))
		_panel.add_child(h)
	_head("Metal")
	_chips({"ouro": "Dourado", "prata": "Prateado"}, str(looks.get("metal", "ouro")), 2, func(x: String) -> void: looks["metal"] = x)


func _tab_tattoo() -> void:
	var ts: Array = looks["tatuagens"]
	_head("Tatuagens")
	var h := K.hbox(8)
	for i in ts.size():
		h.add_child(L.btn(str(i + 1), func() -> void:
			_tat = i
			show_tab("tatuagem"), 24, K.PINK if i == _tat else Color(0, 0, 0, 0)))
	if ts.size() < 4:
		h.add_child(L.btn("Nova", func() -> void:
			ts.append({"desenho": "rosa", "lugar": "antebraco_fora_e", "tam": 0.045, "giro": 0.0, "forca": 0.9, "tinta": "preto"})
			_tat = ts.size() - 1
			touch()
			show_tab("tatuagem"), 24))
	_panel.add_child(h)
	if ts.is_empty():
		_panel.add_child(K.label("Até quatro. O corpo inteiro aparece melhor com roupa de piscina.", 21, K.SOFT, K.BODY, true))
		return
	_tat = clampi(_tat, 0, ts.size() - 1)
	var t: Dictionary = ts[_tat]
	h.add_child(L.btn("Tirar", func() -> void:
		ts.remove_at(_tat)
		touch()
		show_tab("tatuagem"), 24))
	if _outfit != "banho":
		_wear("banho")
	_head("Desenho")
	_chips(_named("desenhos"), t["desenho"], 3, func(x: String) -> void: t["desenho"] = x)
	_head("Lugar")
	_chips(_named("lugares"), t["lugar"], 2, func(x: String) -> void: t["lugar"] = x)
	_head("Ajuste")
	_panel.add_child(L.slider("Tamanho", float(t["tam"]), 0.012, 0.11, func(x: float) -> void:
		t["tam"] = x
		touch(), func(x: float) -> String: return "%d cm" % roundi(x * 200.0), 0.001))
	_panel.add_child(L.slider("Giro", float(t["giro"]), -180.0, 180.0, func(x: float) -> void:
		t["giro"] = x
		touch(), func(x: float) -> String: return "%d°" % int(x), 1.0))
	_panel.add_child(L.slider("Tinta gasta ou nova", float(t["forca"]), 0.2, 0.99, func(x: float) -> void:
		t["forca"] = x
		touch(), _pct))
	_chips(_named("tinta"), str(t.get("tinta", "preto")), 3, func(x: String) -> void: t["tinta"] = x)


# ------------------------------------------------------------------ guardar e misturar

func _saved_looks() -> void:
	## Aparências prontas para usar em qualquer personagem.
	var all: Array = L.read(PRESETS, [])
	_panel.add_child(L.btn("Guardar esta aparência", func() -> void:
		var list: Array = L.read(PRESETS, [])
		list.push_front({"nome": card["apelido"], "looks": HM._enc(looks)})
		L.write(PRESETS, list.slice(0, 40))
		show_tab("rosto"), 22))
	for i in all.size():
		var h := K.hbox(8)
		var n := K.label(str(all[i]["nome"]), 22, K.WHITE)
		n.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(L.btn("Usar", func() -> void:
			looks = HM.dec(all[i]["looks"])
			_fill()
			touch()
			show_tab("rosto"), 20))
		h.add_child(L.btn("Apagar", func() -> void:
			var list: Array = L.read(PRESETS, [])
			if i < list.size():
				list.remove_at(i)
			L.write(PRESETS, list)
			show_tab("rosto"), 20))
		_panel.add_child(h)


func mix_face() -> void:
	## Meio termo entre este rosto e um rosto novo, como filho dos dois.
	var o := Wardrobe.random_looks(card["sexo"], card["idade"], _rng)
	for part: String in ["rosto", "formas"]:
		var a: Dictionary = looks[part]
		var b: Dictionary = o.get(part, {})
		for k: String in b:
			if b[k] is float or b[k] is int:
				var body: bool = part == "formas" and Wardrobe.shapes_data().get(k, {}).get("grupo", "") in ["Proporção", "Tronco", "Braços", "Pernas"]
				if not body:
					a[k] = lerpf(float(a.get(k, 0.0)), float(b[k]), _rng.randf_range(0.25, 0.75))
	touch()
	show_tab(tab)


func nudge_face() -> void:
	for k: String in FORMAT.keys() + EYES.keys() + NOSE.keys() + MOUTH.keys() + EARS.keys():
		looks["rosto"][k] = clampf(float(looks["rosto"].get(k, 0.0)) + _rng.randfn(0.0, 0.13), -1.0, 1.0)
	for k: String in Wardrobe.shapes_data():
		if not Wardrobe.shapes_data()[k]["grupo"] in ["Proporção", "Tronco", "Braços", "Pernas"]:
			looks["formas"][k] = clampf(float(looks["formas"].get(k, 0.0)) + _rng.randfn(0.0, 0.11), -1.0, 1.0)
	touch()
	show_tab(tab)


func _draw_from(list: String) -> Array:
	## Sorteia um item de elenco.json: [texto, id].
	var a: Array = Defs.db().elenco[list]
	var x: Variant = a[_rng.randi() % a.size()]
	var g := CastGen.new()
	return [g.g(str(x["t"] if x is Dictionary else x), card["sexo"]), x.get("id", "") if x is Dictionary else ""]


func _tab_story() -> void:
	_head("História")
	for s: Array in STORY:
		_panel.add_child(K.label(s[1], 20, K.SOFT, K.HEAD))
		var h := K.hbox(10)
		var e := L.edit(str(card["bio"].get(s[0], "")), func(t: String) -> void: card["bio"][s[0]] = t, 21)
		h.add_child(e)
		h.add_child(L.btn("Outro", func() -> void:
			var q := _draw_from(s[2])
			e.text = q[0]
			card["bio"][s[0]] = q[0]
			if q[1] != "":
				card["bio"]["motivo_id"] = q[1], 20))
		_panel.add_child(h)
	_panel.add_child(K.label("Passatempos, separados por vírgula", 20, K.SOFT, K.HEAD))
	_panel.add_child(L.edit(", ".join(card["bio"].get("hobbies", [])), func(t: String) -> void:
		card["bio"]["hobbies"] = Array(t.split(",", false)).map(func(x: String) -> String: return x.strip_edges()), 21))


func _tab_mind() -> void:
	var CV: Script = load("res://scripts/reality/ui/cast_view.gd")
	_head("Em resumo")
	var sum := K.label("", 23, K.WHITE, K.BODY, true)
	_panel.add_child(sum)
	var say := func() -> void: sum.text = ". ".join(CV.persona(card, 4)) + "."
	say.call()
	var names: Dictionary = Defs.db().tracos["nomes"]
	for g: Array in CV.GROUPS:
		_head(g[0])
		for k: String in g[1]:
			_panel.add_child(L.slider(names[k], float(card["traits"][k]), 0.03, 0.97, func(x: float) -> void:
				card["traits"][k] = x
				say.call(), _pct))


func _tab_voice() -> void:
	_head("Voz")
	for q: Array in [["tom", "Grave ou aguda"], ["ritmo", "Devagar ou rápida"], ["giria", "Gíria"], ["formal", "Formalidade"], ["verboso", "Fala muito"], ["humor", "Piadas"], ["palavrao", "Palavrão"]]:
		_panel.add_child(L.slider(q[1], float(card["voz"][q[0]]), 0.0, 1.0, func(x: float) -> void: card["voz"][q[0]] = x, _pct))
	_head("Bordão")
	_panel.add_child(L.edit(card["voz"]["bordao"], func(t: String) -> void: card["voz"]["bordao"] = t.left(40), 24))
	_head("Muleta de linguagem")
	_panel.add_child(L.edit(card["voz"]["vicio"], func(t: String) -> void: card["voz"]["vicio"] = t.left(16), 24))
	_panel.add_child(L.gap(0, 6))
	_panel.add_child(L.btn("Ouvir", func() -> void:
		var a: Variant = ctx.get("audio")
		if a != null and is_instance_valid(a) and a.has_method("say"):
			a.say("Oi, eu sou %s. %s!" % [card["apelido"], card["voz"]["bordao"]], card["voz"], "felicidade"), 28, K.PINK))


# ------------------------------------------------------------------ sortear

func random_face() -> void:
	var h: Variant = looks.get("altura", 1.7)
	looks = Wardrobe.random_looks(card["sexo"], card["idade"], _rng)
	_fill()
	if tab != "pessoa":
		looks["altura"] = h
	touch()
	show_tab(tab)


func random_mind() -> void:
	var g := CastGen.new()
	g.rng = _rng
	var c := CastGen.card(g._person(card["sexo"], rng_tema, 1))
	card["traits"] = c["traits"]
	for k: String in ["humor", "verboso", "palavrao", "ritmo"]:
		card["voz"][k] = c["voz"][k]
	show_tab(tab)


func random_all() -> void:
	var g := CastGen.new()
	g.rng = _rng
	card = CastGen.card(g._person(card["sexo"], rng_tema, 1))
	looks = L.looks_of(card)
	_fill()
	_title.text = card["nome"]
	touch()
	show_tab(tab)
