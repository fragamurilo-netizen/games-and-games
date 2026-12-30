extends "res://scripts/ui/components/athlete_preview.gd"
## A câmera da ficha fica parada. O estúdio redesenha apenas ao trocar o
## enquadramento, o tamanho da janela ou os dados visuais do rascunho.

const Model := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const CHOICES := ["Frente", "Perfil", "Costas", "Rosto"]
const ANGLES := [0.22, PI * 0.5, PI, 0.0]
var _viewport: SubViewport
var _image: TextureRect
var _lens: Camera3D
var _model: Node3D
var _bar: HBoxContainer
var _selected := 0
var _stamp := 0


func show_athlete(w: GameWorld, f: Fighter, tab: String, group: int, key: String, original: Dictionary) -> void:
	if tab != "hub" or DisplayServer.get_name() == "headless":
		if is_instance_valid(_image):
			_image.hide()
			_bar.hide()
		super.show_athlete(w, f, tab, group, key, original)
		return
	_world = w
	_fighter = f
	_tab = tab
	_group = -1
	_view = 2
	_flag.code = f.nation
	_layout_key = 0
	for node: Control in [_portrait, _body, _stage]:
		if is_instance_valid(node):
			node.hide()
			node.queue_free()
	_portrait = null
	_body = null
	_stage = null
	_switch.hide()
	if not is_instance_valid(_viewport):
		_prepare()
	_image.show()
	_bar.show()
	var signature := hash([f.id, f.look, f.height_cm, f.reach_cm, f.natural_kg, f.birth_year, f.birth_month, f.division])
	if not is_instance_valid(_model) or signature != _stamp:
		_stamp = signature
		if is_instance_valid(_model):
			_viewport.remove_child(_model)
			_model.queue_free()
		_model = Model.build(w, f, _viewport)
		HumanPortrait.ensure(f, w, _portrait_read.bind(signature, w, f, tab, group, key, original))
	_arrange()


## Método, e não função solta: quem fecha a tela antes da leitura acabar não pode ser chamado depois.
func _portrait_read(signature: int, w: GameWorld, f: Fighter, tab: String, group: int, key: String, original: Dictionary) -> void:
	if is_inside_tree() and _stamp == signature and _tab == "hub":
		_stamp = 0
		show_athlete(w, f, tab, group, key, original)


func _prepare() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "Estudio"
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_2X
	add_child(_viewport)
	var ambient := WorldEnvironment.new()
	# A mesma luz da arena, com um rebote mais claro para ler o rosto na ficha.
	var env := ArenaLight.environment(2, Color("#8FB4E8"), Color("#C8CCD2"))
	env.ambient_light_energy = 0.55
	env.tonemap_exposure = 1.45
	env.glow_enabled = false
	ambient.environment = env
	_viewport.add_child(ambient)
	_light(Vector3(-42, 116, 0), Color("#FFE6CE"), 1.02)
	_light(Vector3(-18, -60, 0), Color("#BDD9FF"), 0.74)
	_light(Vector3(-6, 168, 0), Color("#FCEBE2"), 0.43)
	_lens = Camera3D.new()
	_viewport.add_child(_lens)
	_image = TextureRect.new()
	_image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.texture = _viewport.get_texture()
	add_child(_image)
	_bar = UIKit.hbox(5)
	for i in CHOICES.size():
		var b := UIKit.button(I18n.t(CHOICES[i]), "GhostButton", _choose.bind(i))
		b.accessibility_name = I18n.t(CHOICES[i]) + " 3D"
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_override(&"font", BrandLogo.font(800, 70))
		b.add_theme_font_size_override(&"font_size", 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		for kind: String in ["normal", "hover", "pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = UIColors.INK_2 if kind == "normal" else Color("#465064")
			b.add_theme_stylebox_override(kind, style)
		b.add_theme_color_override(&"font_color", Color.WHITE)
		_bar.add_child(b)
	add_child(_bar)


func _light(angles: Vector3, color: Color, strength: float) -> void:
	var source := DirectionalLight3D.new()
	source.rotation_degrees = angles
	source.light_color = color
	source.light_energy = strength
	_viewport.add_child(source)


func advance() -> void:
	if _tab == "hub" and is_instance_valid(_image):
		_choose((_selected + 1) % CHOICES.size())
	else:
		super.advance()


func _choose(i: int) -> void:
	_selected = i
	_render()


func _arrange() -> void:
	# Não cobrir os botões de câmera com o atalho para os retratos.
	var poses := get_node_or_null("StudioPoses") as Button
	if poses != null:
		poses.position = size - poses.size - Vector2(8, 8)
		if _tab == "hub":
			poses.position = Vector2(20, size.y - poses.size.y - 4) if size.y >= 430 else Vector2(size.x - poses.size.x - 8, 8)
	if _tab != "hub" or not is_instance_valid(_image):
		super._arrange()
		return
	queue_redraw()
	if minf(size.x, size.y) < 40:
		return
	var left := floorf(size.x * 0.44)
	_flag.position = Vector2(22, _hub_y(size.y)["flag"] - 19)
	_flag.size = Vector2(36, 24)
	_bar.position = Vector2(left, size.y - 51)
	_bar.size = Vector2(size.x - left - 6, 46)
	_image.position = Vector2(left, 4)
	_image.size = Vector2(size.x - left, size.y - 57)
	var scale_factor := minf(1.5, 990.0 / _image.size.y)
	_viewport.size = Vector2i((_image.size * scale_factor).round()).max(Vector2i(32, 32))
	_render()


func _render() -> void:
	if not is_instance_valid(_model) or not is_inside_tree():
		return
	Model.frame(_lens, _model, ANGLES[_selected], _selected == 3)
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in _bar.get_child_count():
		var button := _bar.get_child(i) as Button
		var style := button.get_theme_stylebox(&"normal") as StyleBoxFlat
		style.bg_color = Color("#D70D2A") if i == _selected else UIColors.INK_2
