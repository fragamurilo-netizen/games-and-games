class_name DialogueBox
extends Control
## Caixa de fala dos personagens da história (cap. 20.2, "Retrato e caixa de fala"): retrato
## em moldura à esquerda, nome e papel, e a fala escrita aos poucos. O retrato vem de
## res://assets/retratos/<id_personagem>_<expressao>.png (512×512); sem a expressão pedida usa
## a neutra; sem nenhum arquivo desenha a silhueta. Moradores comuns não usam esta caixa (ficam
## com o balão sobre a cabeça).
##   hud.dialogue.show_line("rosangela_bastos", "Eu sei. Por isso que eu joguei.", "brava")

const PORTRAIT_DIR := "res://assets/retratos"
const EXPRESSIONS := ["neutra", "feliz", "brava", "triste"]
const CHARS_PER_SEC := 45.0
const UI := preload("res://scripts/ui/aurora.gd")
const ACCENT := UI.ACCENT
const TEAL := UI.TEAL

signal finished

var portrait: TextureRect
var _profile_name := ""
var _profile_face: Texture2D
var silhouette: Control
var frame: PanelContainer
var lbl_name: Label
var lbl_role: Label
var lbl_text: Label
var _queue: Array = []
var _t := 0.0
var _hold := 0.0
var current_id := ""
var current_expr := ""
var used_fallback := false
var cinematic := false  # o diretor mantém só a atuação e a leitura durante a cena
var _hint: Label
var _instant := false
var _panel: PanelContainer


func setup(f_title: Font, f_body: Font, f_small: Font) -> void:
	set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -560
	offset_right = 560
	offset_top = -300
	offset_bottom = -40
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_panel = PanelContainer.new()
	var panel := _panel
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var ps := UI.panel(18, UI.PANEL, UI.EDGE, 22, 18)
	ps.border_width_bottom = 3
	ps.border_color = UI.EDGE
	panel.add_theme_stylebox_override("panel", ps)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed and not get_tree().paused:
			advance()
			panel.accept_event())
	add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	panel.add_child(hb)
	# moldura do retrato: borda verde-água, cantos arredondados
	frame = PanelContainer.new()
	var fs := UI.panel(14, UI.INK, UI.EDGE, 3, 3)
	fs.set_border_width_all(3)
	fs.shadow_size = 0
	frame.add_theme_stylebox_override("panel", fs)
	frame.custom_minimum_size = Vector2(216, 216)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hb.add_child(frame)
	portrait = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.mouse_filter = Control.MOUSE_FILTER_PASS
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2(210, 210)
	frame.add_child(portrait)
	silhouette = _Silhouette.new()
	silhouette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	silhouette.custom_minimum_size = Vector2(210, 210)
	frame.add_child(silhouette)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	vb.add_child(row)
	lbl_name = UI.label("", f_title, 40, UI.TXT)
	lbl_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(lbl_name)
	_hint = UI.label("", f_small, 22, ACCENT)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_hint)
	lbl_role = UI.label("", f_small, 23, TEAL)
	lbl_role.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(lbl_role)
	vb.add_child(UI.rule())
	lbl_text = UI.label("", f_body, 28, UI.TXT)
	lbl_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_text.add_theme_constant_override("line_spacing", 3)
	lbl_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_text.visible_ratio = 0.0
	vb.add_child(lbl_text)
	apply_options(TitleScreen.load_options())


func apply_options(o: Dictionary) -> void:
	lbl_text.add_theme_font_size_override("font_size", 36 if o.get("legendas_grandes", false) else 28)
	_instant = bool(o.get("texto_imediato", false)) or bool(o.get("reduzir_movimento", false))
	if _instant:
		lbl_text.visible_ratio = 1.0


func _update_hint() -> void:
	var action := "Continuar" if lbl_text.visible_ratio >= 1.0 else "Ler tudo"
	_hint.text = "%s    %s" % [Pad.label("a") if Pad.active else Keymap.label("interagir"), action]


## Caminho do arquivo de retrato de um personagem numa expressão.
func set_profile(profile: Dictionary) -> void:
	_profile_name = String(profile.get("nome", "")).strip_edges()
	_profile_face = null
	var data := String(profile.get("retrato", ""))
	if data.is_empty() or data.length() > 520000:
		return
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(data)) == OK:
		_profile_face = ImageTexture.create_from_image(img)


static func portrait_path(char_id: String, expr: String) -> String:
	return "%s/%s_%s.png" % [PORTRAIT_DIR, char_id, expr]


## Retrato pela ordem: expressão pedida, neutra, nada (silhueta).
static func find_portrait(char_id: String, expr: String) -> Texture2D:
	for e: String in [expr, "neutra"]:
		var p := portrait_path(char_id, e)
		if ResourceLoader.exists(p):
			return load(p)
	return null


## Põe uma fala na fila (mostra já se a caixa estiver livre). Só para o elenco da história
## (data/personagens.json); id desconhecido não abre a caixa.
func show_line(char_id: String, text: String, expr := "neutra", secs := 0.0) -> bool:
	if not DB.characters.has(char_id):
		return false
	_queue.append([char_id, text, expr if expr in EXPRESSIONS else "neutra", secs])
	if not visible:
		_next()
	return true


## Avança: termina de escrever a fala ou passa para a próxima (tecla de interagir).
func advance() -> void:
	if not visible:
		return
	if lbl_text.visible_ratio < 1.0:
		lbl_text.visible_ratio = 1.0
		_update_hint()
		return
	_next()


func _next() -> void:
	if _queue.is_empty():
		visible = false
		current_id = ""
		finished.emit()
		return
	var it: Array = _queue.pop_front()
	var cd: Dictionary = DB.characters[it[0]]
	current_id = it[0]
	current_expr = it[2]
	lbl_name.text = String(cd.get("nome", current_id))
	lbl_role.text = String(cd.get("papel", "")).to_upper()
	lbl_text.text = String(it[1])
	lbl_text.visible_ratio = 1.0 if _instant else 0.0
	_update_hint()
	_t = 0.0
	_hold = float(it[3]) if float(it[3]) > 0.0 else 2.5 + lbl_text.text.length() / 18.0
	var tex := find_portrait(current_id, current_expr)
	if current_id == "protagonista":
		if _profile_name != "":
			lbl_name.text = _profile_name
		if _profile_face:
			tex = _profile_face
	used_fallback = tex == null
	portrait.texture = tex
	portrait.visible = tex != null
	silhouette.visible = tex == null
	visible = true


func cancel() -> void:
	_queue.clear()
	current_id = ""
	cinematic = false
	hide()


func _process(delta: float) -> void:
	if not visible or (get_tree().paused and not cinematic):
		return
	if lbl_text.visible_ratio < 1.0:
		_t += delta
		var n := maxi(lbl_text.text.length(), 1)
		lbl_text.visible_ratio = minf(_t * CHARS_PER_SEC / float(n), 1.0)
		if lbl_text.visible_ratio >= 1.0:
			_update_hint()
	if lbl_text.visible_ratio >= 1.0:
		_hold -= delta
		if _hold <= 0.0:
			_next()


## Silhueta (sem retrato pronto): busto genérico em cinza sobre fundo escuro, sem rosto.
class _Silhouette:
	extends Control

	func _draw() -> void:
		var s := size
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.13, 0.16, 0.2))
		var c := Color(0.32, 0.36, 0.42)
		var cx := s.x * 0.5
		# ombros e tronco
		var pts := PackedVector2Array()
		for i in 25:
			var a := PI + PI * float(i) / 24.0
			pts.append(Vector2(cx + cos(a) * s.x * 0.42, s.y * 1.02 + sin(a) * s.y * 0.3))
		draw_colored_polygon(pts, c)
		# pescoço e cabeça
		draw_rect(Rect2(cx - s.x * 0.07, s.y * 0.55, s.x * 0.14, s.y * 0.2), c)
		draw_circle(Vector2(cx, s.y * 0.42), s.x * 0.17, c)
