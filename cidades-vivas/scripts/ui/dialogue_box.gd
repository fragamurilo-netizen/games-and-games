class_name DialogueBox
extends Control
## Caixa de fala dos personagens da história (cap. 20.2, "Retrato e caixa de fala"): retrato
## em moldura à esquerda, nome e papel, e a fala escrita aos poucos. O retrato vem de
## res://assets/retratos/<id_personagem>_<expressao>.png (512×512); sem a expressão pedida usa
## a neutra; sem nenhum arquivo desenha a silhueta. Moradores comuns não usam esta caixa (ficam
## com o balão sobre a cabeça).
##   hud.dialogue.show_line("rosangela_bastos", "Eu sei. Por isso que eu joguei.", "brava")

const StoryPortrait = preload("res://scripts/story/portrait.gd")
const PORTRAIT_DIR := "res://assets/retratos"
const EXPRESSIONS := ["neutra", "feliz", "brava", "triste"]
const CHARS_PER_SEC := 45.0
const ACCENT := Color("ff6b4a")
const TEAL := Color("3cc8c0")

signal finished

var portrait: TextureRect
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
var manual := false
var appearance_provider: Callable
var story_portrait: StoryPortrait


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
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.05, 0.06, 0.08, 0.86)
	ps.set_corner_radius_all(14)
	ps.shadow_color = Color(0, 0, 0, 0.4)
	ps.shadow_size = 12
	ps.content_margin_left = 20
	ps.content_margin_right = 26
	ps.content_margin_top = 18
	ps.content_margin_bottom = 18
	ps.border_width_top = 3
	ps.border_color = ACCENT
	panel.add_theme_stylebox_override("panel", ps)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	panel.add_child(hb)
	# moldura do retrato: borda verde-água, cantos arredondados
	frame = PanelContainer.new()
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color(0.11, 0.13, 0.16)
	fs.set_corner_radius_all(12)
	fs.set_border_width_all(3)
	fs.border_color = TEAL
	fs.content_margin_left = 3
	fs.content_margin_right = 3
	fs.content_margin_top = 3
	fs.content_margin_bottom = 3
	frame.add_theme_stylebox_override("panel", fs)
	frame.custom_minimum_size = Vector2(216, 216)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	hb.add_child(frame)
	portrait = TextureRect.new()
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	portrait.custom_minimum_size = Vector2(210, 210)
	frame.add_child(portrait)
	silhouette = _Silhouette.new()
	silhouette.custom_minimum_size = Vector2(210, 210)
	frame.add_child(silhouette)
	story_portrait = StoryPortrait.new()
	story_portrait.custom_minimum_size = Vector2(210, 210)
	story_portrait.hide()
	frame.add_child(story_portrait)
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_theme_constant_override("separation", 4)
	hb.add_child(vb)
	lbl_name = _label(f_title, 40, Color(0.97, 0.97, 0.95))
	vb.add_child(lbl_name)
	lbl_role = _label(f_small, 22, TEAL)
	vb.add_child(lbl_role)
	var sep := Control.new()
	sep.custom_minimum_size = Vector2(0, 8)
	vb.add_child(sep)
	lbl_text = _label(f_body, 28, Color(0.95, 0.95, 0.93))
	lbl_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl_text.visible_ratio = 0.0
	vb.add_child(lbl_text)


func _label(f: Font, sz: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Caminho do arquivo de retrato de um personagem numa expressão.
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
		_t = float(lbl_text.text.length()) / CHARS_PER_SEC
		return
	_next()


func cancel() -> void:
	_queue.clear()
	hide()
	current_id = ""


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
	lbl_text.visible_ratio = 0.0
	_t = 0.0
	_hold = float(it[3]) if float(it[3]) > 0.0 else 2.5 + lbl_text.text.length() / 18.0
	var tex := find_portrait(current_id, current_expr)
	var look: Dictionary = appearance_provider.call(current_id) if appearance_provider.is_valid() else {}
	used_fallback = tex == null and look.is_empty()
	portrait.texture = tex
	portrait.visible = tex != null
	silhouette.visible = used_fallback
	story_portrait.visible = tex == null and not look.is_empty()
	if story_portrait.visible:
		story_portrait.show_person(current_id, look, current_expr)
	visible = true


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var n := maxi(lbl_text.text.length(), 1)
	lbl_text.visible_ratio = minf(_t * CHARS_PER_SEC / float(n), 1.0)
	if lbl_text.visible_ratio >= 1.0 and not manual:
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
