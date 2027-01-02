extends BaseScreen
const Sculpt := preload("res://scripts/ui/components/sculpt_pad.gd")
const Fit3D := preload("res://scripts/ui/components/fit_preview_3d.gd")
const StudioPose := preload("res://scripts/ui/components/studio_pose.gd")
## Visual. No perfil, grava direto no atleta. Dentro do editor de carreira
## trabalha numa cópia e só devolve as escolhas ao tocar em Aplicar.

const Studio := preload("res://scripts/generation/look_studio.gd")
const Sections := preload("res://scripts/ui/screens/sections_screen.gd")
const HAIR_CATS := [["sug", "Sugeridos"], ["novos", "Novos"], ["longo", "Longos"], ["preso", "Presos"], ["tranca", "Tranças"],
	["cacho", "Cachos"], ["medio", "Médios"], ["curto", "Curtos"], ["raspado", "Raspados"], ["fade", "Degradê"],
	["luzes", "Luzes"], ["risco", "Riscos"]]
const BEARD_CATS := [["novos", "Novas"], ["0", "Sem barba"], ["1", "Por fazer"], ["2", "Bigode"], ["3", "Cavanhaque"], ["4", "Curta"],
	["5", "Média"], ["6", "Longa"], ["prata", "Grisalhas"], ["sem_mu", "Sem bigode"]]
## Cortes que mais se vê em lutador, para a aba Sugeridos deles.
const MALE_HAIR := [1, 259, 261, 268, 263, 271, 281, 236, 4, 237, 238, 239, 17, 0, 3, 26, 16, 2, 12, 113, 115, 130, 131, 14, 46, 10, 54, 5, 30, 47, 6, 25, 13, 7, 8, 22, 9, 27, 21, 11]
const TATTOO_OPTS := [["0", "Sem"], ["1", "Discreto"], ["2", "Médio"], ["3", "Manga"]]
const MAKEUP_OPTS := [["0", "Sem"], ["1", "Natural"], ["2", "Marcada"], ["3", "Gala"]]
const TILE_SEP := 8
const TILE_LABEL_H := 46


## Amostra de cor redonda (cabelo, olhos, batom, sombra).
class Swatch extends Button:
	var col := Color.WHITE
	var on := false

	func _init(c: Color, selected: bool) -> void:
		col = c
		on = selected
		flat = true
		custom_minimum_size = Vector2(60, 60)
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 8.0
		if on:
			draw_circle(c, r + 7.0, UIColors.ACCENT)
			draw_circle(c, r + 3.5, UIColors.BG)
		draw_circle(c, r, col)
		# Brilho de esmalte em cima e borda fina: a cor lê como amostra, não como botão chapado.
		draw_arc(c, r - 3.0, PI * 1.12, PI * 1.6, 12, Color(1, 1, 1, 0.3), 3.0, true)
		draw_arc(c, r, 0.0, TAU, 40, Color(1, 1, 1, 0.16), 1.5, true)


## O boneco da luta 2D, parado na guarda.
class RigPreview extends Control:
	var rig: Rig2D = null
	var close_up := false
	var beside_portrait := false
	var kit_detail := false

	func _lighting(ground: float, unit: float) -> void:
		rig.sculpt = AppSettings.cinema
		if not AppSettings.cinema:
			material = null
			return
		if material == null:
			material = StageFX.actors()
		var fx := material as ShaderMaterial
		fx.set_shader_parameter("ground_y", ground)
		fx.set_shader_parameter("unit", unit)
		fx.set_shader_parameter("falloff", 0.4)
		fx.set_shader_parameter("sweat", 0.0)

	func _draw() -> void:
		if rig == null:
			return
		if kit_detail:
			# O mesmo rig da luta, centrado no quadril em vez da cabeça.
			draw_rect(Rect2(Vector2.ZERO,size),Color("#434953"))
			var unit := minf(size.y*0.385,size.x*0.318)/rig.height_k
			var pivot: Vector2 = rig.joints(0,0,unit).hip
			var pos := Vector2(size.x*0.456,size.y*0.348)-pivot
			_lighting(pos.y,unit)
			rig.draw(self,pos.x,pos.y,unit)
			return
		if close_up:
			# Ao lado da frente, alinhar os olhos e incluir os ombros.
			var unit := size.y * (0.578 if beside_portrait else 0.705) / rig.height_k
			var at: Vector2 = rig.joints(0, 0, unit).head
			var ground := size.y * (0.39 if beside_portrait else 0.47) - at.y
			_lighting(ground, unit)
			rig.draw(self, size.x * 0.49 - at.x, ground, unit)
			return
		draw_rect(Rect2(0, size.y - 14.0, size.x, 14.0), Color(1, 1, 1, 0.05))
		# Enquadra a guarda inteira: a do wrestler é larga (tronco para a frente, braços estendidos).
		var U := size.y / 8.6
		var j := rig.joints(0.0, 0.0, U)
		var lo := INF
		var hi := -INF
		for k: String in j:
			if j[k] is Vector2:
				lo = minf(lo, (j[k] as Vector2).x)
				hi = maxf(hi, (j[k] as Vector2).x)
		var k_fit := minf(1.0, size.x / (hi - lo + U * 1.5))
		_lighting(size.y - 8.0, U * k_fit)
		rig.draw(self, size.x * 0.5 - (lo + hi) * 0.5 * k_fit, size.y - 8.0, U * k_fit)


var _f: Fighter
var _tab := "rosto"
var _view := "todos"
var _preview_walk := false
var _finish := false
var _motion: FighterStage
var _modes: Control
var _turntable: VBoxContainer
var _model: Fit3D
var _before: Fighter
var _studio_ticket := 0
var _studio_area := ""
var _studio_power := 70
var _studio_keep := {}
var _studio_selected := -1
var _studio_actor: Fighter
var _studio_rows := []
var _studio_cards := []
var _studio_apply_btn: Button
var _studio_caption: Label
var _comparing := false
var _face_area := "forma"
var _body_area := "porte"
var _build_tab := "todos"
var _build_page := 0
var _build_power := 100
var _undo: Array[Dictionary] = []
var _undo_button: Button
var _original_button: Button
var _grouped := false
var _dragging := false
var _remembered_drag := false
var _columns: BoxContainer
var _panel: PanelContainer
var _reach: HSlider
var _reach_value: Label
# Cada combinação é só um ponto de partida. Nenhuma altera peso, envergadura ou atributos.
const FRAMES := {
	"Leve": {"torso": -0.46, "neck": 0.45, "shoulders": -0.34, "ribs": -0.54, "abdomen": -0.55, "upper": -0.52, "lower": -0.36, "neck_width": -0.6, "delts": -0.22, "forearms": -0.15, "calves": -0.42},
	"Atlético": {"torso": -0.16, "neck": 0.12, "shoulders": 0.47, "ribs": 0.17, "abdomen": -0.46, "upper": 0.27, "lower": 0.14, "neck_width": 0.1, "delts": 0.39, "forearms": 0.15, "calves": 0.09},
	"Compacto": {"torso": 0.64, "neck": -0.7, "shoulders": 0.15, "ribs": 0.31, "abdomen": 0.3, "upper": 0.09, "lower": 0.59, "neck_width": 0.7, "delts": 0.0, "forearms": 0.5, "calves": 0.52},
	"Forte": {"torso": 0.12, "neck": -0.38, "shoulders": 0.77, "ribs": 0.78, "abdomen": 0.12, "upper": 0.8, "lower": 0.62, "neck_width": 0.84, "delts": 0.43, "forearms": 0.48, "calves": 0.32},
	"Longilíneo": {"torso":-0.91, "shoulders":-0.56, "neck":0.73, "ribs":-0.55, "abdomen":-0.52, "upper":-0.58, "lower":-0.48, "calf_height":0.85, "neck_width":-0.62, "calves":-0.36, "cuts":0.37, "slope":0.54},
	"Tronco em V": {"shoulders":0.89, "neck":0.1, "ribs":0.46, "upper":0.42, "lower":-0.17, "delts":0.82, "pecs":0.54, "lats":0.89, "waist":-0.76, "abdomen":-0.5, "cuts":0.57},
	"Robusto": {"shoulders":0.54, "torso":0.36, "upper":0.53, "lower":0.32, "forearms":0.63, "waist":0.67, "abdomen":0.65, "neck_width":0.67, "cuts":-0.82, "veins":-0.85, "hips":0.32},
	"Definido": {"shoulders":0.43, "delts":0.52, "ribs":0.07, "upper":0.21, "biceps":0.39, "quads":0.54, "lower":0.14, "waist":-0.46, "cuts":1.0, "veins":0.83, "calf_height":0.35},
	"Pernas fortes": {"upper":-0.18, "lower":0.82, "hips":0.51, "quads":0.82, "hamstrings":0.77, "calf_height":-0.59, "calves":0.56, "torso":-0.42, "abdomen":-0.15},
	"Braços fortes": {"shoulders":0.59, "upper":0.64, "biceps":0.8, "triceps":0.86, "forearms":0.76, "delts":0.56, "lower":-0.11, "veins":0.6, "pecs":0.2},
	"Tronco largo": {"shoulders":0.74, "ribs":0.85, "pecs":0.72, "lats":0.66, "waist":0.31, "neck_width":0.41, "upper":0.23, "torso":0.46, "slope":-0.47},
	"Peso-pesado": {"shoulders":0.78, "ribs":0.69, "torso":0.55, "hips":0.65, "upper":0.72, "lower":0.78, "waist":0.97, "abdomen":0.9, "forearms":0.49, "neck_width":0.89, "cuts":-1.0, "veins":-1.0, "calves":0.43},
	"Cintura fina": VisualIdentity.BUILDS["Cintura fina"],
	"Base larga": VisualIdentity.BUILDS["Base larga"],
	"Peito alto": VisualIdentity.BUILDS["Peito alto"],
	"Tronco longo": VisualIdentity.BUILDS["Tronco longo"],
	"Pernas longas": VisualIdentity.BUILDS["Pernas longas"],
	"Encorpado": VisualIdentity.BUILDS["Encorpado"],
	"Dorsais": VisualIdentity.BUILDS["Dorsais"],
	"Fibroso": VisualIdentity.BUILDS["Fibroso"],
	"Explosivo": VisualIdentity.BUILDS["Explosivo"],
	"Pescoço forte": VisualIdentity.BUILDS["Pescoço forte"],
	"Tronco seco": VisualIdentity.BUILDS["Tronco seco"],
	"Quadril forte": VisualIdentity.BUILDS["Quadril forte"],
	"Antebraços": VisualIdentity.BUILDS["Antebraços"],
	"Ombros altos": VisualIdentity.BUILDS["Ombros altos"],
	"Compacto em V": VisualIdentity.BUILDS["Compacto em V"],
	"Base leve": VisualIdentity.BUILDS["Base leve"],
	"Panturrilhas": VisualIdentity.BUILDS["Panturrilhas"],
	"Tórax fundo": VisualIdentity.BUILDS["Tórax fundo"],
	"Atlético leve": VisualIdentity.BUILDS["Atlético leve"],
	"Potência": VisualIdentity.BUILDS["Potência"],
	"Braços finos": VisualIdentity.BUILDS["Braços finos"],
	"Punhos largos": VisualIdentity.BUILDS["Punhos largos"],
	"Punhos finos": VisualIdentity.BUILDS["Punhos finos"],
	"Bíceps alto": VisualIdentity.BUILDS["Bíceps alto"],
	"Bíceps longo": VisualIdentity.BUILDS["Bíceps longo"],
	"Centro alto": VisualIdentity.BUILDS["Centro alto"],
	"Centro baixo": VisualIdentity.BUILDS["Centro baixo"],
	"Canela fina": VisualIdentity.BUILDS["Canela fina"],
	"Base maciça": VisualIdentity.BUILDS["Base maciça"],
	"Tronco reto": VisualIdentity.BUILDS["Tronco reto"],
	"Ossatura fina": VisualIdentity.BUILDS["Ossatura fina"],
	"Ossatura larga": VisualIdentity.BUILDS["Ossatura larga"],
	"Costas largas": VisualIdentity.BUILDS["Costas largas"],
	"Perfil esguio": VisualIdentity.BUILDS["Perfil esguio"],
	"Trapézio alto": VisualIdentity.BUILDS["Trapézio alto"],
	"Posteriores": VisualIdentity.BUILDS["Posteriores"],
}
var _groom_query := {"bd": "", "hs": ""}
var _hair_cat := "sug"
var _beard_cat := ""
var _feat: Dictionary = {}
var _portrait: PortraitView
var _face_frame: Control
var _media_face: Portrait
var _body: BodyView
var _rig: RigPreview
var _tabs_host: Control
var _timer: Timer
var _dirty := false
var _pending: Array = []
var _tiles: Dictionary = {}
var _tile_key := ""
var _sel_label: Label
static var _grabber: Texture2D = null



## 3.48: aberta pelo Editor do Mundo Real, a tela lê o mundo do editor, não a carreira.
func world() -> GameWorld:
	var d: Variant = params.get("desk") if params != null else null
	return d if d is GameWorld else super.world()

func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Visual")
	show_nav = false
	_tab = String(p.get("tab", "rosto"))
	_view = String(p.get("view","todos"))
	# O menu do lutador abre direto numa parte do corpo (tatuagens: "tinta").
	if p.has("area") and _tab == "corpo":
		_body_area = String(p["area"])
	if p.get("reference", false):
		_photo_ref.call_deferred(_tab == "corpo")
	_build_preview()
	set_process(false)


## Quadro fixo no alto (retrato, corpo inteiro e boneco da luta) e as abas; só os controles rolam.
func _build_preview() -> void:
	var body := get_node("Body") as VBoxContainer
	fit_content = false
	_columns = BoxContainer.new()
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_theme_constant_override(&"separation", 0)
	body.add_child(_columns)
	body.move_child(_columns, 0)
	var top := PanelContainer.new()
	_panel = top
	top.name = "Preview"
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.INK_2
	sb.border_color = UIColors.LINE
	sb.border_width_bottom = 1
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 0
	top.add_theme_stylebox_override(&"panel", sb)
	var v := UIKit.vbox(4)
	var row := UIKit.hbox(8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_face_frame = Control.new()
	_face_frame.custom_minimum_size = Vector2(232, 232)
	_face_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_face_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_face_frame)
	_portrait = PortraitView.new()
	_portrait.blank = true
	_portrait.cutout = true
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face_frame.add_child(_portrait)
	_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_media_face = Portrait.new()
	_media_face.cutout = true
	_face_frame.add_child(_media_face)
	_media_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	StudioPose.mount(_face_frame, _studio_poses, 0)
	_body = BodyView.new()
	_body.custom_minimum_size = Vector2(132, 268)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_body)
	_rig = RigPreview.new()
	_rig.custom_minimum_size = Vector2(150, 268)
	_rig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rig.clip_contents = true
	row.add_child(_rig)
	v.add_child(row)
	_turntable = UIKit.vbox(4)
	_turntable.hide()
	v.add_child(_turntable)
	var modes := [["todos", I18n.t("Geral")], ["frente", I18n.t("Retrato")], ["perfil", I18n.t("Perfil")], ["corpo", I18n.t("Corpo")], ["guarda", I18n.t("Guarda")], ["3d", "3D"]]
	_modes = UIKit.segment(modes, _view, _set_view)
	UIKit.fit_row(_modes.get_child(0), 15)
	v.add_child(_modes)
	top.add_child(v)
	_columns.add_child(top)
	var controls := UIKit.vbox(0)
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns.add_child(controls)
	_tabs_host = UIKit.vbox(0)
	controls.add_child(_tabs_host)
	scroll().reparent(controls, false)
	scroll().follow_focus = true
	content().add_theme_constant_override(&"separation", 12)
	resized.connect(_size_preview)
	_size_preview()
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = 0.05
	_timer.timeout.connect(_update_preview)
	add_child(_timer)


## O mesmo corpo da luta, carregado só ao abrir 3D. Arrastar ou girar pelos
## botões muda a câmera sem refazer a malha. O cronômetro agrupa os sliders.
func _show_3d(w: GameWorld, actor: Fighter) -> void:
	if _model != null:
		_model.show_actor(w, actor)
		return
	_model = Fit3D.new()
	_turntable.add_child(_model)
	_model.setup(w, actor, {}, 240.0, 0.22, _tab in ["rosto", "cabelo", "maquiagem", "barba"])
	_model.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model.mouse_filter = Control.MOUSE_FILTER_STOP
	_model.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_model.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_model.orbit(-TAU * ev.relative.x / maxf(1.0, _model.size.x), _model.close_up))
	var row := UIKit.hbox(6)
	var zoom := UIKit.segment([["corpo", "Corpo"], ["rosto", "Rosto"]], "rosto" if _model.close_up else "corpo",
		func(mode: String): _model.orbit(0.0, mode == "rosto"))
	zoom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for direction: float in [-1.0, 1.0]:
		var b := UIKit.button(I18n.t("← Girar" if direction < 0.0 else "Girar →"), "GhostButton",
			func(): _model.orbit(direction * PI / 4.0, _model.close_up))
		b.custom_minimum_size = Vector2(90, UIKit.segment_height())
		b.add_theme_color_override(&"font_color", UIColors.ON_INK)
		b.add_theme_font_size_override(&"font_size", 20)
		if direction > 0:
			row.add_child(zoom)
		row.add_child(b)
	if not RealPhotos.needs_silhouette(actor, w):
		var photo := UIKit.button(I18n.t("Estúdio"), "GhostButton", func():
			preload("res://scripts/ui/components/photo_studio_3d.gd").open(world(), _preview_actor()))
		photo.name = "PhotoStudio"
		photo.custom_minimum_size.y = UIKit.segment_height()
		photo.add_theme_font_size_override(&"font_size", 20)
		photo.add_theme_color_override(&"font_color", UIColors.ON_INK)
		row.add_child(photo)
	_turntable.add_child(row)


func _sculpt() -> void:
	Sculpt.open(world(),_f,_tab not in ["corpo","calcao","roupa"],_apply_sculpt)


func _apply_sculpt(changes: Dictionary, face: bool, yaw: float) -> void:
	if changes.is_empty():
		return
	_remember()
	_grouped = true
	for key: String in changes:
		_put(key,changes[key],false)
	_grouped = false
	_timer.stop()
	_view = "3d"
	_choose_mode()
	refresh()
	if _model != null:
		_model.orbit(yaw-_model.azimuth,face)


func _choose_mode() -> void:
	var group := _modes.get_child(0)
	var keys := ["todos","frente","perfil","corpo","guarda","3d"]
	for i in mini(group.get_child_count(),keys.size()):
		if group.get_child(i) is Button:
			group.get_child(i).set_pressed_no_signal(keys[i] == _view)


func _modeling(c: VBoxContainer, body: bool) -> void:
	var row := UIKit.hbox(6)
	if not RealPhotos.needs_silhouette(_f,world()):
		var edit := UIKit.button(I18n.t("Modelar em 3D"),"PrimaryButton",_sculpt)
		edit.name = "Modelar"
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(edit)
	var caption := "Ajustar corpo por foto" if body else "Ajustar rosto por foto"
	if RealPhotos.real_identity(_f, world()):
		caption = "Ver retrato salvo"
	var photo := UIKit.button(I18n.t(caption),"GhostButton",_photo_ref.bind(body),"user")
	photo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(photo)
	c.add_child(row)


func _set_view(key: String) -> void:
	_view = key
	_size_preview()
	_update_preview()


func _wide() -> bool:
	return size.x > size.y and size.x >= 1050.0


func _size_preview() -> void:
	var wide := _wide()
	_columns.vertical = not wide
	var width := size.x if size.x >= 1 else UILayout.viewport.x
	var panel_w := floorf(width * 0.45) if wide else width
	_panel.custom_minimum_size.x = panel_w if wide else 0.0
	var all_views := _view == "todos"
	var faces := all_views and (_tab in ["rosto", "cabelo", "barba", "maquiagem"] or (_tab == "estudio" and not _studio_body()))
	var detail := all_views and _tab in ["calcao", "roupa"] and not _preview_walk
	var target := 2.0 if faces or detail else (1.56 if all_views else 1.19)
	var max_h := (panel_w - 38) / (0.84 if wide and _view == "3d" else target)
	var h := minf(max_h, maxf(112, size.y - 164)) if wide else minf(max_h, clampf(size.y * (0.30 if all_views else 0.36), 118, 417))
	if not wide and size.y > 0:
		h = minf(h, maxf(100.0, size.y - 430.0))
	h = floorf(h)
	_turntable.visible = _view == "3d"
	if _model != null:
		_model.custom_minimum_size = Vector2(0, maxf(96.0, h - UIKit.segment_height() - 4))
	_rig.kit_detail = detail
	_face_frame.visible = faces or _view == "frente"
	_body.visible = (all_views and not faces) or _view == "corpo"
	_rig.visible = (all_views or _view in ["perfil", "guarda"]) and _motion == null
	_rig.close_up = _view == "perfil" or faces
	_rig.beside_portrait = faces
	_face_frame.custom_minimum_size = Vector2(h, h)
	_body.custom_minimum_size = Vector2(h * 0.50, h)
	var scale_x := 1.42 if detail else (1.0 if faces else (1.04 if all_views else 1.19))
	_rig.custom_minimum_size = Vector2(h * scale_x, h)
	if _motion != null:
		_motion.custom_minimum_size = _rig.custom_minimum_size


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventJoypadButton or not event.pressed or UIManager.current() != self or UIManager.has_modal():
		return
	match event.button_index:
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER:
			var tabs := _tabs_host.get_child(0)
			var step := 1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1
			for b: Button in tabs.get_children():
				if b.button_pressed:
					var i := posmod(b.get_index() + step, tabs.get_child_count())
					tabs.get_child(i).pressed.emit()
					_tabs_host.get_child(0).get_child(i).grab_focus.call_deferred()
					break
		JOY_BUTTON_Y:
			var views := _modes.get_child(0)
			for b: Button in views.get_children():
				if b.button_pressed:
					var next := views.get_child((b.get_index() + 1) % views.get_child_count()) as Button
					next.button_pressed = true
					next.pressed.emit()
					break
		_:
			return
	get_viewport().set_input_as_handled()


func refresh() -> void:
	_comparing = false
	var w := world()
	_f = params.get("sample", w.fighter(int(params["id"])))
	if _f == null:
		return
	if _before == null:
		_before = Fighter.from_dict(_f.to_dict().duplicate(true))
		_before.look = _f.look.duplicate(true)
		_before.look0 = _f.look0.duplicate(true)
		_studio_ticket = Time.get_ticks_usec()
		if not _f.look0.is_empty():
			for key: String in _f.look:
				if _f.look[key] != _f.look0.get(key):
					_protect(key)
	var fem := _f.is_female()
	screen_subtitle = _f.display_name()
	UIManager.refresh_chrome()
	if _tab == "maquiagem" and not fem or _tab == "barba" and fem:
		_tab = "cabelo"
	_feat = FaceGen.features(_f.face_seed, _f.eth, w.age_of(_f), RealPhotos.portrait_look(_f, w))
	var tabs := [["estudio", "Estúdio"], ["cabelo", "Cabelo"], ["rosto", "Rosto"]]
	tabs.append(["maquiagem", "Maquiagem"] if fem else ["barba", "Barba"])
	tabs.append(["corpo", "Corpo"])
	tabs.append(["calcao", "Roupa"])
	if params.has("only"):
		tabs = tabs.filter(func(it: Array) -> bool: return it[0] in params.only)
	UIKit.clear(_tabs_host)
	_tabs_host.visible = tabs.size() > 1
	var sections := UIKit.tabs(tabs, _tab, func(k: String):
		_tab = k
		_studio_selected = -1
		_studio_actor = null
		_finish = false
		scroll().scroll_vertical = 0
		refresh())
	for tab: Button in sections.get_children():
		tab.add_theme_font_override(&"font", BrandLogo.font(800, 69))
		tab.add_theme_font_size_override(&"font_size", 22)
	_tabs_host.add_child(sections)
	var c := reset()
	_reach = null
	_reach_value = null
	_pending.clear()
	_tiles.clear()
	_sel_label = null
	match _tab:
		"estudio":
			_studio(c)
			_update_preview()
			set_process(false)
			return
		"rosto":
			_tab_face(c)
		"maquiagem":
			_tab_makeup(c)
		"barba":
			_tab_beard(c)
		"calcao", "roupa":
			_tab_shorts(c)
		"corpo":
			_tab_body(c, fem)
		_:
			_tab_hair(c, fem)
	var foot := footer()
	var h := UIKit.hbox(UITokens.S2)
	var solo := not (_tab in ["calcao","roupa"] or (_tab == "corpo" and _body_area == "tinta"))
	var rnd := UIKit.button(I18n.t("Variar" if solo else "Sortear"), "GhostButton", _randomize)
	rnd.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(rnd)
	_undo_button = UIKit.button(I18n.t("Desfazer"), "GhostButton", _undo_last)
	_undo_button.disabled = _undo.is_empty()
	_undo_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_undo_button)
	var orig := UIKit.button("Original", "GhostButton", _restore)
	orig.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_original_button = orig
	orig.disabled = _f.look0.is_empty()
	h.add_child(orig)
	var done := UIKit.button(I18n.t("Aplicar" if params.has("sample") else "Pronto"), "PrimaryButton", _done)
	done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done.size_flags_stretch_ratio = 1.3
	h.add_child(done)
	foot.add_child(h)
	_update_preview()
	set_process(not _pending.is_empty())


func _done() -> void:
	if _tab == "estudio" and _studio_selected >= 0:
		_studio_apply(false)
	if params.has("sample"):
		if _dirty:
			params.accept.call(_f)
	else:
		_save()
	UIManager.back()


func _exit_tree() -> void:
	_save()


func _save() -> void:
	if _dirty and not params.has("sample") and is_instance_valid(GameManager):
		GameManager.save_now()
		_dirty = false


## Uma entrada por gesto, inclusive quando o controle dispara dezenas de valores.
func _remember() -> void:
	_undo.append({"look": _f.look.duplicate(true), "original": _f.look0.duplicate(true), "card": Workshop.card_of(_f),
		"keep": _studio_keep.duplicate(), "h": _f.height_cm, "r": _f.reach_cm, "kg": _f.natural_kg})
	if _undo.size() > 32:
		_undo.pop_front()
	_undo_button.disabled = false


func _undo_last() -> void:
	if _undo.is_empty():
		return
	var old: Dictionary = _undo.pop_back()
	_studio_keep = old.keep
	_studio_actor = null
	_studio_selected = -1
	_f.look = old.look
	_f.look0 = old.original
	Workshop.set_card(_f, old.card)
	_f.height_cm = old.h
	_f.reach_cm = old.r
	_f.natural_kg = old.kg
	_changed()
	refresh()


func _changed() -> void:
	if not params.has("sample") and world().has_meta(&"visual_index"):
		world().remove_meta(&"visual_index")
	_dirty = true


static func frame_values(label: String, power: int = 100) -> Dictionary:
	# Reaplicar um modelo depois de outro sempre dá a mesma silhueta.
	var defaults := {}
	for frame: Dictionary in FRAMES.values():
		for axis: String in frame:
			defaults[axis] = 0.0
	for axis: String in FRAMES[label]:
		defaults[axis] = float(FRAMES[label][axis]) * clampf(power / 100.0, 0.0, 1.0)
	return defaults


func _current_frame() -> String:
	# O save guarda os eixos. Reconhece a intensidade também ao reabrir e ao desfazer.
	var axes := frame_values(FRAMES.keys()[0])
	for axis: String in axes:
		if not _f.look.has("an_" + axis) and axis not in VisualIdentity.JOINT_AXES:
			return ""
	for label: String in FRAMES:
		var model: Dictionary = FRAMES[label]
		for power: int in [100, 75, 50]:
			var ok := true
			for axis: String in axes:
				var value := float(model.get(axis, 0.0)) * (power / 100.0)
				# Fighter.to_dict arredonda o visual a 0,001. Aceita até meio passo
				# (e a margem de ponto flutuante), sem engolir uma edição manual.
				if absf(float(_f.look.get("an_" + axis, 0.0)) - value) > 0.000501:
					ok = false
					break
			if ok:
				_build_power = power
				return label
	return ""


func _apply_frame(label: String) -> void:
	_remember()
	_grouped = true
	var defaults := frame_values(label, _build_power)
	for axis: String in defaults:
		_put("an_" + axis, defaults[axis], false)
	_grouped = false
	refresh()


func _track_drag(control: HSlider) -> void:
	control.drag_started.connect(func():
		_dragging = true
		_remembered_drag = false)
	control.drag_ended.connect(func(_moved: bool): _dragging = false)


## Grava um ajuste. Na primeira edição guarda o visual de antes (`look0`); a marca `ed` avisa a
## virada do ano (Development.yearly_look) para não trocar cabelo e barba de quem foi editado.
func _put(key: String, value: Variant, rebuild: bool = true) -> void:
	if params.get("measured",false) and key in ["height_cm","reach_cm","natural_kg"]:
		return
	if key == "bd" and _f.is_female():
		return
	if not _grouped and not (_dragging and _remembered_drag):
		_remember()
		_remembered_drag = _dragging
	if _tab != "estudio":
		_protect(key)
	if _f.look0.is_empty():
		if is_instance_valid(_original_button):
			_original_button.disabled = false
		_f.look0 = _f.look.duplicate(true)
		_f.look0["o"] = 1
		_f.look0["measurements"] = [_f.height_cm, _f.reach_cm, _f.natural_kg]
	if RealPhotos.eligible(_f, world()):
		var selected: Array = _f.look0.get("portrait_keys", [])
		if key not in selected:
			selected.append(key)
			_f.look0["portrait_keys"] = selected
	_preview_walk = key in ["sh_walk", "kit_color", "outfit"]
	if key in ["sh_d", "sh_c", "sh_t", "sh_ink", "sh_print"] and Wardrobe.fight_kit(world(), _f).title:
		_f.look["sh_title"] = 2
		rebuild = not _grouped
	if key == "er":
		_f.look.erase("cauliflower")
	if key == "height_cm":
		_f.height_cm = int(value)
		_f.reach_cm = clampi(_f.reach_cm, _f.height_cm - 15, _f.height_cm + 25)
		if is_instance_valid(_reach):
			_reach.set_block_signals(true)
			_reach.max_value = _f.height_cm + 25
			_reach.min_value = _f.height_cm - 15
			_reach.value = _f.reach_cm
			_reach.set_block_signals(false)
			_reach_value.text = "%d cm" % _f.reach_cm
	elif key == "reach_cm":
		_f.reach_cm = int(value)
	elif key == "natural_kg":
		_f.natural_kg = float(value)
	elif key == "calcao":
		ShortsDesign.put_on(_f, value)
	else:
		_f.look[key] = value
		# O corte e a barba escolhidos aqui valem mais que os da foto de outra pessoa.
		if key in ["hs", "bd"]:
			_f.look.erase("rosto_corte" if key == "hs" else "rosto_pelos")
		# O gesto e a roupa escolhidos aqui passam por cima dos que vieram da Oficina.
		if key in ["victory", "sh_walk"]:
			NightDesign.forget(_f, "festa" if key == "victory" else "roupa")
	# A cor da roupa de apresentação deixou de pintar o calção (1.25): quem tinha as duas juntas
	# fica com o calção da equipe até escolher um na aba Calção.
	if key == "kit_color" and not _f.look.has("sh_c"):
		_f.look["sh_c"] = -1
	VisualIdentity.sync(_f)
	_f.look["ed"] = 1
	_changed()
	if rebuild:
		refresh()
	else:
		_timer.start()


func _restore() -> void:
	if _f.look0.is_empty():
		return
	_remember()
	_f.look = _f.look0.duplicate(true)
	_f.look.erase("o")
	_f.look.erase("portrait_keys")
	if _f.look.has("measurements") and not params.get("measured",false):
		var measures: Array = _f.look["measurements"]
		_f.height_cm = int(measures[0])
		_f.reach_cm = int(measures[1])
		_f.natural_kg = float(measures[2])
	_f.look.erase("measurements")
	VisualIdentity.sync(_f)
	_f.look0 = {}
	_studio_keep.clear()
	_changed()
	if not params.has("sample"):
		UIManager.toast("%s voltou ao visual original." % _f.short_name())
	refresh()


## O sorteio da região abre uma prévia. Tinta e uniforme mantêm o sorteio direto.
func _randomize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	if _tab == "corpo" and _body_area == "tinta":
		var options := InkStudio.available(_ink_zone)
		var chosen: String = options[rng.randi_range(0, options.size() - 1)]
		_ink_page = options.find(chosen) / 12
		_ink_edit("m", chosen)
		return
	if _tab in ["calcao", "roupa"] and not ShortsDesign.of(_f.look).is_empty():
		var drawn := ShortsDesign.full(ShortsDesign.of(_f.look))
		for group: String in ["Cores", "Estampa", "Desenho"]:
			drawn = ShortsDesign.shuffle(group, rng, drawn)
		_put("calcao", drawn)
		return
	if _tab in ["calcao", "roupa"]:
		_remember()
		_grouped = true
		var primary := rng.randi_range(0, Wardrobe.SHORTS_COLORS.size() - 1)
		var accent := rng.randi_range(0, Wardrobe.SHORTS_COLORS.size() - 2)
		_put("sh_c", primary, false)
		_put("sh_t", accent if accent < primary else accent + 1, false)
		_put("sh_d", rng.randi_range(0, Wardrobe.DESIGNS.size() - 1), false)
		_put("sh_print", rng.randi_range(0, Wardrobe.PRINTS.size() - 1), false)
		_put("sh_fabric", rng.randi_range(0, Wardrobe.FABRICS.size() - 1), false)
		_put("kit_cut", rng.randi_range(0, Wardrobe.CUTS.size() - 1), false)
		_grouped = false
		refresh()
		return
	if _photo_face() and _tab != "corpo":
		_wear_face(Workshop.shuffle("rosto", "Pessoa", rng, FaceDesign.full(FaceDesign.taken_from(_f, world()))))
		return
	var target := {"cabelo":"hair", "corpo":"body", "barba":"beard", "maquiagem":"makeup"}
	_studio_area = target.get(_tab, {"olhos":"eyes","centro":"nose"}.get(_face_area, "face"))
	_tab = "estudio"
	scroll().scroll_vertical = 0
	_studio_more()


func _preview_actor() -> Fighter:
	if _tab == "estudio":
		return _f if _comparing or _studio_actor == null else _studio_actor
	return _before if _comparing else _f


func _studio_poses() -> void:
	StudioPose.open(world(), _preview_actor(), StudioPose.FACE, true)


func _update_preview() -> void:
	var actor := _preview_actor()
	if actor == null or _portrait == null:
		return
	var w := world()
	var t := w.team(actor.team_id)
	if t != null:
		_portrait.gear_trim = t.color1
	# O retrato e a cabeça da figura são montados fora da thread principal: o ajuste responde na
	# hora e a imagem troca quando fica pronta.
	if _motion != null:
		_motion.get_parent().remove_child(_motion)
		_motion.queue_free()
		_motion = null
	if _view == "3d":
		_show_3d(w, actor)
		_size_preview()
		return
	if _view == "guarda":
		_motion = FighterStage.of(w, [actor])
		_motion.entry = false
		_motion.need_w = 4.2
		_rig.get_parent().add_child(_motion)
	_size_preview()
	var preview := actor.look.duplicate()
	if _tab in ["corpo", "estudio"] or (_tab in ["calcao", "roupa"] and not _preview_walk):
		preview["outfit"] = 0
	if _face_frame.visible:
		# A comparação com o original usa o mesmo recorte da ficha. Uma
		# prévia intermediária do controle deslizante não vai para o disco.
		var spec := Portraits.spec_of(w, actor)
		_face_frame.get_node("StudioPoses").visible = not RealPhotos.needs_silhouette(actor, w)
		_media_face.visible = spec.get("procedural", false) or spec.get("photo_only", false)
		_portrait.visible = not _media_face.visible
		if _media_face.visible:
			spec["temp"] = true
			_media_face.setup(spec, 232)
			_media_face.custom_minimum_size = Vector2.ZERO
		else:
			var portrait: Dictionary = spec.look.duplicate()
			portrait.erase("studio_pose")
			if _tab == "corpo":
				portrait["outfit"] = 0
			_portrait.set_face_async(actor.face_seed, actor.eth, w.age_of(actor), portrait)
	if _body.visible:
		_body.live = false
		_body.set_fighter(w, actor)
		_body.look = preview
		_body.ref_cm = actor.height_cm + 4
		_body.queue_redraw()
	if not _rig.visible and _motion == null:
		return
	_rig.rig = _motion.rigs[0] if _motion != null else Rig2D.from_fighter(w, actor, 1.0)
	if _tab in ["calcao", "roupa"] and _preview_walk and int(actor.look.get("sh_walk", 0)) > 0:
		var colors := Wardrobe.walk_colors(w, actor, _rig.rig)
		_rig.rig.outfit = "walk"
		_rig.rig.walk_top = int(actor.look.sh_walk)
		_rig.rig.tee_look = preload("res://scripts/ui/fight2d/team_kit.gd").walk(w, actor, actor.nation)
		_rig.rig.shirt = colors[0]
		_rig.rig.trim = colors[1]
	if _rig.kit_detail:
		_rig.rig.pose.merge({"nl_h":25.0,"nl_k":32.0,"fl_h":-15.0,"fl_k":21.0,"tw":12.0,"torso":6.0},true)
	if _tab == "corpo" and _body_area == "tinta":
		_rig.rig.dir = _ink_side
		var side := 1.0 if _rig.rig.lead() == "n" else -1.0
		if _ink_zone == "back":
			_rig.rig.pose.tw = 32.0 - 66.0 * side
		elif _ink_zone in ["pec", "chest", "clav", "sternum", "belly"]:
			_rig.rig.pose.tw = 32.0 + 59.0 * side
	if _rig.close_up:
		for key in ["head", "torso", "na_s", "fa_s", "na_e", "fa_e"]:
			_rig.rig.pose[key] = 0.0
		if _tab != "corpo" or _body_area != "tinta":
			_rig.rig.dir = -1.0 if float(_rig.rig.face.get("scar_brow", 1.0)) < 0.0 else 1.0
	_rig.queue_redraw()


# --- Abas ------------------------------------------------------------------------------------

func _catalog_mode(c: VBoxContainer, hair: bool) -> bool:
	var top := UIKit.hbox(8)
	var selector := UIKit.segment([["cuts", I18n.t("Cortes" if hair else "Barbas")], ["color", I18n.t("Acabamento")]], "color" if _finish else "cuts", func(k: String):
		_finish = k == "color"
		scroll().scroll_vertical = 0
		refresh())
	selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(selector)
	var before := UIKit.button(I18n.t("Antes"), "GhostButton")
	before.custom_minimum_size.y = 56
	before.button_down.connect(func():
		_comparing = true
		_update_preview())
	before.button_up.connect(func():
		_comparing = false
		_update_preview())
	top.add_child(before)
	c.add_child(top)
	return _finish


func _tab_hair(c: VBoxContainer, fem: bool) -> void:
	if _photo_face():
		_face_desk(c)
		return
	if _catalog_mode(c, true):
		_axis(c, "Densidade", "density")
		_axis(c, "Volume", "volume")
		_stepper(c, "Degradê", "hair_taper", FaceGen.HAIR_TAPER, int(_f.look.get("hair_taper", 0)))
		_stepper(c, "Luzes", "hair_tint", FaceGen.HAIR_TINT, int(_f.look.get("hair_tint", 0)))
		var hc := int(_feat.get("hair_i", 0))
		_swatches(c, "Cor do cabelo", FaceGen.HAIR_COLOR_NAMES, FaceGen.HAIR_COLORS, hc, "hc")
		return
	var cur := int(_feat.get("style", 1))
	c.add_child(_title("Penteado", _cut_name(cur, FaceGen.HAIR_STYLES[cur]), true))
	c.add_child(UIKit.scroll_tabs(HAIR_CATS, _hair_cat, func(k: String):
		_groom_query.hs = ""
		_hair_cat = k
		refresh()))
	var ids: Array = []
	if _hair_cat == "novos":
		ids = range(FaceGen.NEW_HAIR, FaceGen.HAIR_STYLES.size())
	elif _hair_cat == "sug":
		ids = _suggested(fem)
		if not ids.has(cur):
			ids.push_front(cur)
	else:
		for i in FaceGen.HAIR_STYLES.size():
			var p: Dictionary = PortraitView.STYLE_P[i]
			if _hair_cat_of(i) == _hair_cat \
					or (_hair_cat == "fade" and int(p.get("fd", 0)) > 0) \
					or (_hair_cat == "risco" and (p.has("razor") or p.has("slashes") or p.get("fr") == "shaved_part")) \
					or (_hair_cat == "luzes" and (p.has("streak") or p.has("twine") or p.has("dz"))) \
					or (_hair_cat == "preso" and int(HairShape.of(i).bun) != HairShape.BUN_NONE) \
					or (_hair_cat == "tranca" and int(HairShape.of(i).rows) > 0):
				ids.append(i)
	_catalog_grid(c, "hs", ids, FaceGen.HAIR_STYLES, cur)


func _tab_beard(c: VBoxContainer) -> void:
	if _photo_face():
		_face_desk(c)
		return
	if _catalog_mode(c, false):
		_axis(c, "Crescimento da barba", "growth")
		_stepper(c, "Contorno", "beard_edge", FaceGen.BEARD_EDGE, int(_f.look.get("beard_edge", 0)))
		_stepper(c, "Grisalho", "beard_silver", FaceGen.BEARD_SILVER, int(_f.look.get("beard_silver", 0)))
		_swatches(c, I18n.t("Cor da barba"), FaceGen.HAIR_COLOR_NAMES, FaceGen.HAIR_COLORS, int(_f.look.get("stubble_tone", _feat.hair_i)), "stubble_tone")
		return
	var cur := int(_feat.get("beard", 0))
	if _beard_cat == "":
		_beard_cat = str(HairShape.beard(cur))
	c.add_child(_title("Barba", _cut_name(cur, FaceGen.BEARDS[cur]), true))
	c.add_child(UIKit.scroll_tabs(BEARD_CATS, _beard_cat, func(k: String):
		_groom_query.bd = ""
		_beard_cat = k
		refresh()))
	var ids: Array = []
	for i in FaceGen.BEARDS.size():
		var p: Dictionary = FaceGen.BEARD_PARTS[i]
		if (_beard_cat == "novos" and i >= FaceGen.NEW_BEARD) or str(HairShape.beard(i)) == _beard_cat \
				or (_beard_cat == "sem_mu" and i != 0 and int(p.get("mu", 0)) == 0) \
				or (_beard_cat == "prata" and (p.has("wing") or p.has("salt") or p.has("chin_salt"))):
			ids.append(i)
	_catalog_grid(c, "bd", ids, FaceGen.BEARDS, cur)


func _photo_ref(full: bool) -> void:
	if _f != null and UIManager.current() == self:
		UIManager.push("photo_ref", {"actor": _f, "body": full, "accept": _photo_apply, "desk": world(), "draft": params.has("sample")})


func _photo_apply(changes: Dictionary, full: bool) -> void:
	if changes.is_empty():
		return
	_remember()
	_grouped = true
	for key: String in changes:
		_put(key, changes[key], false)
	_grouped = false
	_timer.stop()
	_tab = "corpo" if full else "rosto"
	_view = "corpo" if full else "frente"
	_body_area = "porte"
	_face_area = "forma"
	scroll().scroll_vertical = 0
	refresh()


## Com a foto de uma pessoa não há traço, corte nem barba para regular aqui: o rosto muda na Oficina.
func _photo_face() -> bool:
	return int(_f.look.get("rosto", 0)) == FaceDesign.PHOTO


func _face_desk(c: VBoxContainer) -> void:
	var mine := FaceDesign.touched(_f)
	c.add_child(_to_workshop("rosto", "Editar o rosto" if mine else "Montar o rosto", "PrimaryButton" if mine else "GhostButton"))
	if mine:
		c.add_child(UIKit.button(I18n.t("Voltar ao rosto de antes"), "GhostButton", _wear_face.bind({})))


func _wear_face(data: Dictionary) -> void:
	_remember()
	Workshop.put_on("rosto", _f, data)
	if not params.has("sample"):
		FaceDesign.reserve(world(), _f)
	_changed()
	refresh()


func _tab_face(c: VBoxContainer) -> void:
	_face_desk(c)
	if _photo_face():
		return
	if _face_area == "forma":
		_modeling(c,false)
		if Portraits.Studio.eligible(_f, _f.look, RealPhotos.eligible(_f, world())) and not RealPhotos.has_photo(_f, world()):
			c.add_child(UIKit.label(I18n.t("As medidas ajustam o retrato de estúdio. Estilos do catálogo usam o desenho do editor."), "Small", true))
	var groups := [["forma", I18n.tc("rosto", "Forma")], ["olhos", I18n.t("Olhos")], ["centro", I18n.t("Nariz e boca")], ["marcas", I18n.t("Marcas")]]
	c.add_child(UIKit.segment(groups, _face_area, func(k: String):
		_face_area = k
		scroll().scroll_vertical = 0
		refresh()))
	var card := UIKit.card("Card", 0)
	c.add_child(UIKit.card_panel(card))
	match _face_area:
		"olhos":
			_stepper(card, "Olhos", "es", FaceGen.EYE_SHAPES, int(_feat.eye_shape))
			_stepper(card, "Sobrancelha", "bw", FaceGen.BROW_TYPES, int(_feat.brow_type))
			_swatches(c, "Cor dos olhos", FaceGen.EYE_NAMES, FaceGen.EYE_COLORS, int(_feat.get("eye_i", 0)), "ey")
			_axes(c, [["Tamanho dos olhos", "eyes"], ["Distância dos olhos", "spacing"], ["Pálpebras", "lid"], ["Inclinação dos olhos", "slant"], ["Profundidade do olhar", "orbit"], ["Espessura das sobrancelhas", "brow"], ["Altura das sobrancelhas", "brow_gap"]])
		"centro":
			_stepper(card, "Nariz", "ns", FaceGen.NOSE_TYPES, int(_feat.nose_type))
			_stepper(card, "Boca", "mt", FaceGen.MOUTH_TYPES, int(_feat.mouth_type))
			var dev := float(_feat.get("nose_dx", 0.0)) + float(_feat.get("nose_dx_t", 0.0))
			_slider(c, I18n.t("Desvio do nariz"), "deviation", dev / 0.096, -1.0, 1.0, ["esquerda", "leve", "centro", "leve", "direita"])
			_axes(c, [["Largura do nariz", "nose"], ["Ponte nasal", "bridge"], ["Ponta do nariz", "tip"], ["Largura da boca", "mouth"], ["Volume dos lábios", "lips"]])
		"marcas":
			_stepper(card, I18n.t("Orelhas"), "er", FaceGen.EAR_TYPES, int(_feat.ear_type))
			var mark := 1 if float(_feat.get("scar_brow", 0.0)) < 0 else (2 if _feat.has("scar_brow") else (3 if _feat.scar else 0))
			_stepper(card, I18n.t("Cicatriz"), "marks", ["Sem", "Sobrancelha esq.", "Sobrancelha dir.", "Maçã do rosto"], mark)
			_stepper(card, I18n.t("Sardas"), "freckle", ["Sem", "Com"], int(_feat.freckles))
			_slider(c, I18n.t("Orelha de lutador"), "cauliflower", float(_feat.get("cauli", 0)), 0.0, 1.0, ["natural", "leve", "marcada", "couve-flor"])
			_axis(c, "Tamanho das orelhas", "ears")
		_:
			if RealPhotos.has_photo(_f, world()):
				_stepper(card, "Na ficha", "drawn_portrait", ["Foto salva", "Retrato desenhado"], int(_f.look.get("drawn_portrait", 0)))
			_stepper(card, "Formato", "fs", FaceGen.FACE_SHAPES, int(_feat.face_shape))
			_stepper(card, "Queixo", "cn", FaceGen.CHIN_TYPES, int(_feat.chin_type))
			_stepper(card, "Expressão", "ex", FaceGen.EXPRESSIONS, int(_feat.expr))
			_slider(c, "Direção do rosto", "portrait_turn", float(_feat.portrait_turn), -1.0, 1.0, ["esquerda", "à esquerda", "de frente", "à direita", "direita"])
			_slider(c, "Inclinação da cabeça", "portrait_roll", float(_feat.portrait_roll), -1.0, 1.0, ["esquerda", "leve", "reta", "leve", "direita"])
			_slider(c, "Posição do queixo", "portrait_pitch", float(_feat.portrait_pitch), -1.0, 1.0, ["erguido", "alto", "neutro", "baixo", "recolhido"])
			_slider(c, "Tom de pele", "sk", float(_feat.skin_i), FaceGen.SKIN_MIN, FaceGen.SKIN_MAX, ["bem claro", "claro", "moreno", "escuro", "retinto"])
			_axes(c, [["Largura facial", "width"], ["Comprimento facial", "length"], ["Mandíbula", "jaw"], ["Queixo", "chin"], ["Maçãs do rosto", "cheek"], ["Assimetria", "asym"]])
			_slider(c, "Massa do rosto", "fm", float(_f.look.get("fm", 0.0)), -1.0, 1.0, ["magro", "normal", "cheio"])
			_slider(c, "Beleza", "bt", float(_feat.get("beauty", 0.6)), 0.0, 1.0, ["comum", "boa aparência", "marcante", "de capa de revista"])


func _axes(c: VBoxContainer, items: Array) -> void:
	for row: Array in items:
		_axis(c, row[0], row[1])


func _tab_makeup(c: VBoxContainer) -> void:
	if _photo_face():
		_face_desk(c)
		return
	var mk := int(_feat.get("makeup", 1))
	c.add_child(_title("Maquiagem", FaceGen.MAKEUP_NAMES[mk]))
	c.add_child(UIKit.segment(MAKEUP_OPTS, str(mk), func(k: String): _put("mk", int(k))))
	_swatches(c, "Batom", FaceGen.LIP_NAMES, FaceGen.LIP_COLORS, int(_feat.get("lip_i", 0)), "lp")
	_swatches(c, "Sombra", FaceGen.SHADOW_NAMES, FaceGen.SHADOW_COLORS, int(_feat.get("shadow_i", 0)), "sd")
	if mk == 0:
		c.add_child(UIKit.label("Sem maquiagem a sombra não aparece e o batom fica só como um tom nos lábios.", "Small", true))


func _body_studio() -> void:
	preload("res://scripts/ui/components/physique_studio.gd").new().open(world(),_f,_set_body)


func _set_body(index: int) -> void:
	_put("physique",index)


func _tab_body(c: VBoxContainer, fem: bool) -> void:
	if _body_area == "porte":
		_modeling(c,true)
	var groups := [["porte", I18n.t("Porte")], ["medidas", I18n.t("Medidas")], ["tronco", I18n.t("Tronco")], ["membros", I18n.t("Membros")], ["tinta", I18n.t("Tatuagens")]]
	var parts := UIKit.segment(groups, _body_area, func(k: String):
		_body_area = k
		scroll().scroll_vertical = 0
		refresh())
	if not _wide():
		for b: Button in parts.get_child(0).get_children():
			b.add_theme_font_size_override(&"font_size",20)
	c.add_child(parts)
	if _body_area == "tinta":
		_ink_tab(c, fem)
		return
	if _body_area == "medidas":
		if params.get("measured",false):
			c.add_child(_title("Altura",Fmt.height(_f.height_cm)))
			c.add_child(_title("Envergadura","%d cm" % _f.reach_cm))
			c.add_child(_title("Peso habitual",Fmt.kg(_f.natural_kg)))
			c.add_child(UIKit.label(I18n.t("As medidas de competição foram registradas na estreia. Use Tronco e Membros para ajustar o físico."),"Small",true))
			return
		_measure(c, "Altura", "height_cm", _f.height_cm, 145, 215, "cm")
		_measure(c, "Envergadura", "reach_cm", _f.reach_cm, _f.height_cm - 15, _f.height_cm + 25, "cm")
		if params.has("weight_limit"):
			var ceiling := float(params.weight_limit)
			_measure(c,"Peso habitual","natural_kg",_f.natural_kg,ceiling if ceiling else 90.8,ceiling * 1.1 if ceiling else 160.0,"kg")
			return
		var limit := float(DataDB.division(_f.division).get("limit_kg", 77.0))
		_measure(c, "Peso habitual", "natural_kg", _f.natural_kg, limit * (0.78 if _f.division == "M120" else 0.87), limit * 1.2, "kg")
		return
	if _body_area == "membros":
		_axes(c, [["Ombros", "shoulders"], ["Inclinação dos ombros", "slope"], ["Deltoides", "delts"], ["Bíceps", "biceps"], ["Altura do bíceps", "bicep_peak"], ["Tríceps", "triceps"], ["Quadríceps", "quads"], ["Posterior da coxa", "hamstrings"], ["Altura da panturrilha", "calf_height"], ["Antebraços", "forearms"], ["Punhos", "wrists"], ["Panturrilhas", "calves"], ["Tornozelos", "ankles"], ["Proporção dos braços", "arms"], ["Proporção das pernas", "legs"], ["Mãos", "hands"], ["Pés", "feet"]])
		return
	if _body_area == "tronco":
		_axes(c, [["Largura do pescoço", "neck_width"], ["Comprimento do pescoço", "neck"], ["Peitorais", "pecs"], ["Dorsais", "lats"], ["Largura da cintura", "waist"], ["Altura da cintura", "waist_height"], ["Caixa torácica", "ribs"], ["Comprimento do tronco", "torso"], ["Estrutura do quadril", "hips"], ["Distribuição abdominal", "abdomen"]])
		return
	# Um corpo medido ou uma base completa já tem seus eixos escolhidos.
	if not AthleteAnatomy.custom_build(_f.look) and RealPhotos.likeness_key(_f,world()).is_empty() and not _f.vida.get("real",false):
		var builds := AthleteAnatomy.PHYSIQUES
		var idx := clampi(int(_f.look.get("physique",0)),0,builds.size()-1)
		var pick := UIKit.button(I18n.t("Físico") + "   ·   " + I18n.t(builds[idx]),"InkButton",_body_studio)
		pick.name = "Physique"
		c.add_child(pick)
	var current := _current_frame()
	c.add_child(UIKit.segment([["novos", I18n.t("Novos")], ["anteriores", I18n.t("Clássicos")], ["todos", I18n.t("Todos")]], _build_tab, func(k: String):
		_build_tab = k
		_build_page = 0
		refresh()))
	c.add_child(UIKit.segment([["50", I18n.t("Suave")], ["75", I18n.t("Média")], ["100", I18n.t("Completa")]], str(_build_power), func(k: String):
		_build_power = int(k)
		if not current.is_empty():
			_apply_frame(current)
		else:
			refresh()))
	_frame_picker(c, current)
	if fem:
		_slider(c, "Busto", "bu", float(_feat.get("bust", 0.5)), 0.0, 1.0, ["pequeno", "médio", "cheio", "farto"])
		_slider(c, "Cintura", "ws", float(_feat.get("waist", 0.4)), 0.0, 1.0, ["bem fina", "fina", "média", "reta"])
		_slider(c, "Quadril", "hp", float(_feat.get("hips", 0.5)), 0.0, 1.0, ["estreito", "médio", "largo", "bem largo"])
	_slider(c, "Músculos", "ms", float(_f.look.get("ms", 0.5)), 0.1, 1.0, ["leves", "definidos", "fortes", "muito fortes"])
	_slider(c, "Gordura", "bf", float(_f.look.get("bf", 0.15)), 0.04, 0.5, ["mínima", "baixa", "média", "alta"])
	if not fem:
		_slider(c, "Pelos do peito", "chest_hair", AthleteAnatomy.chest_hair(_feat), 0.0, 1.0, ["sem pelos", "leves", "médios", "densos"])
		_slider(c, "Trapézio e pescoço", "tr", float(_f.look.get("tr", 0.0)), 0.0, 1.0, ["normal", "forte", "de wrestler", "de touro"])
	_axes(c, [["Definição", "cuts"], ["Veias", "veins"], ["Musculatura superior", "upper"], ["Musculatura inferior", "lower"]])


## Uma fileira por vez. A amostra veste o uniforme do atleta e usa os mesmos
## eixos e escala da pesagem, sem gerar um elenco inteiro a cada ajuste.
func _frame_picker(c: VBoxContainer, current: String) -> void:
	var models := []
	for label: String in FRAMES:
		var recent := label in VisualIdentity.NEW_BUILDS
		if (_build_tab == "novos" and not recent) or (_build_tab == "anteriores" and recent):
			continue
		models.append(label)
	var per_page := clampi(int(_grid_width() / 134.0), 3, 6)
	var pages := ceili(float(models.size()) / per_page)
	_build_page = clampi(_build_page, 0, pages - 1)
	var offset := _build_page * per_page
	var row := UIKit.hbox(8)
	for label: String in models.slice(offset, offset + per_page):
		var b := UIKit.button("", "GhostButton", _apply_frame.bind(label))
		b.custom_minimum_size.y = 192
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_contents = true
		b.tooltip_text = I18n.t(label)
		_tile_style(b, current == label)
		var model := FightKit.body(world(), _f, 146)
		# As miniaturas já estão limitadas a uma fileira. Preparar aqui
		# evita enfileirar várias cabeças do mesmo rosto em paralelo.
		model.live = true
		model.look = _f.look.duplicate()
		model.look.outfit = 0
		var values := frame_values(label, _build_power)
		for axis: String in values:
			model.look["an_" + axis] = values[axis]
		model.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var v := UIKit.vbox(0)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 6
		v.offset_left = 4
		v.offset_right = -4
		v.add_child(model)
		var caption := UIKit.fit_font(UIKit.label(I18n.t(label), "Caps"), 16)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(caption)
		row.add_child(b)
	c.add_child(row)
	var nav := UIKit.hbox(8)
	nav.add_child(UIKit.icon_button("back", func():
		_build_page = posmod(_build_page - 1, pages)
		refresh(), I18n.t("Anterior")))
	var tag := I18n.t(current if current != "" else "Personalizado")
	var status := UIKit.fit_font(UIKit.label("%s   /   %d · %d" % [tag, _build_page + 1, pages], "Muted"), 18)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(status)
	nav.add_child(UIKit.icon_button("forward", func():
		_build_page = (_build_page + 1) % pages
		refresh(), I18n.t("Próximo")))
	c.add_child(nav)


## A miniatura usa a mesma malha que entra na luta. A área é pequena e o botão
## guarda o traçado até trocar de página ou até o jogador editar a peça.
class InkTile extends Button:
	var art: Dictionary
	var half_width: float
	var selected: bool

	func _init(pc: Dictionary, active: bool) -> void:
		selected = active
		var prep := RigInk.prepare(RigInk.motif(pc), 0.0, 0.1)
		art = RigInk.bake(prep, 37.0)
		half_width = float(prep.get("hw", 1.0))
		flat = true
		custom_minimum_size = Vector2(0, 112)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = I18n.t(InkStudio.NAMES[pc.m])

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#F1E5D7"))
		if not art.is_empty():
			var scale_factor := minf(37.0, (size.x - 12.0) * 0.5 / maxf(half_width, 0.1))
			var transform := Transform2D(Vector2.RIGHT * scale_factor, Vector2.DOWN * scale_factor, Vector2(size.x * 0.5, 42))
			var points: PackedVector2Array = transform * (art.p as PackedVector2Array)
			var indices := PackedInt32Array()
			for i in range(2, points.size()):
				indices.append_array([i - 2, i - 1, i])
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), indices, points, art.m)
		var lettering := BrandLogo.font(720, 75)
		var font_size := 21
		while font_size > 14 and lettering.get_string_size(tooltip_text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > size.x-10:
			font_size -= 1
		draw_string(lettering, Vector2(4, 101), tooltip_text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 8, font_size, Color("#151515"))
		if selected or has_focus():
			draw_rect(Rect2(Vector2(2, 2), size - Vector2(4, 4)), UIColors.ACCENT if selected else Color("#151515"), false, 4.0)


var _ink_zone := "delt"
var _ink_side := 1.0
var _ink_page := 0
var _ink_custom := false
var _ink_family := "all"

const INK_FAUNA := ["fox","scarab","orca","tiger","raven","kraken","nautilus","owl","panther","crane","koi","wolf","moth","lion","swallow","snake","eagle"]
const INK_NATURE := ["sunflower","ginkgo","crescent","botan","sierra","sakura","eclipse","moons","plume","tide","honeycomb","bamboo","pine","sunburst","lotus","palm","mountain","peony","fern","rose","waves","sun","leaves"]


func _set_ink_zone(zone: String) -> void:
	_ink_zone = zone
	_ink_family = "all"
	_ink_custom = false
	var spec: Dictionary = _f.look.get("ink", {}).get(InkStudio.slot(zone, _ink_side), {})
	_ink_page = maxi(0, InkStudio.available(zone).find(spec.get("m", ""))) / 12
	refresh()


func _ink_edit(field: String, value: Variant) -> void:
	var opts: Dictionary = _f.look.get("ink", {}).duplicate(true)
	var key := InkStudio.slot(_ink_zone, _ink_side)
	if field == "m":
		_ink_custom = false
	if field == "m" and value == "auto":
		opts.erase(key)
	else:
		if field == "m" and value != "none":
			if _ink_zone == "chest":
				for other: String in ["pec_l", "pec_r", "sternum"]:
					if opts.get(other, {}).get("m", "none") != "none":
						opts.erase(other)
			elif _ink_zone in ["pec", "sternum"] and opts.get("chest", {}).get("m", "none") != "none":
				opts.erase("chest")
		var spec: Dictionary = opts.get(key, {"size":2, "tone":0})
		spec[field] = value
		opts[key] = spec
	_put("ink", InkStudio.clean(opts))


func _ink_set(amount: int) -> void:
	_remember()
	_grouped = true
	_put("tt", amount, false)
	_f.look.erase("ink")
	_grouped = false
	_set_ink_zone(_ink_zone)


func _ink_apply(ink: Dictionary, zone: String, side: float) -> void:
	_ink_zone = zone
	_ink_side = side
	_ink_custom = true
	_put("ink", ink)


func _ink_tab(c: VBoxContainer, fem: bool) -> void:
	c.add_child(UIKit.button("Tatuagem por foto", "GhostButton", func():
		UIManager.push("ink_reference", {"actor": _f, "zone": _ink_zone, "side": _ink_side, "accept": _ink_apply}), "palette"))
	var regions := UIKit.flow(5)
	var group := ButtonGroup.new()
	for zone: String in InkStudio.ZONES:
		if fem and zone in InkStudio.COVERED:
			continue
		regions.add_child(UIKit.chip(I18n.t(InkStudio.ZONES[zone]), zone == _ink_zone, group, _set_ink_zone.bind(zone)))
	c.add_child(regions)
	if _ink_zone not in InkStudio.CENTRAL:
		c.add_child(UIKit.segment([["1", I18n.t("Lado esquerdo")], ["-1", I18n.t("Lado direito")]], str(int(_ink_side)), func(k: String):
			_ink_side = float(k)
			_set_ink_zone(_ink_zone)))
	var key := InkStudio.slot(_ink_zone, _ink_side)
	var spec: Dictionary = _f.look.get("ink", {}).get(key, {})
	var choice := String(spec.get("m", "auto"))
	var editing := choice in InkStudio.NAMES and _ink_custom
	var items := InkStudio.available(_ink_zone)
	var wide := _ink_zone in ["chest", "clav"]
	if not wide:
		match _ink_family:
			"fresh": items = items.filter(func(id: String): return id in InkStudio.FLASH)
			"fauna": items = items.filter(func(id: String): return id in INK_FAUNA)
			"flora": items = items.filter(func(id: String): return id in INK_NATURE)
			"symbols": items = items.filter(func(id: String): return not id in INK_FAUNA and not id in INK_NATURE)
	var pages := ceili(items.size() / 12.0)
	_ink_page = clampi(_ink_page, 0, pages - 1)
	var selected := "Automático" if choice == "auto" else String(InkStudio.NAMES.get(choice, "Sem tatuagem"))
	c.add_child(_title("Desenho", I18n.t(selected)))
	var bar := UIKit.hbox(6)
	for pair: Array in [["auto", "Automático"], ["none", "Remover"]]:
		var btn := UIKit.button(I18n.t(pair[1]), "ChipButton", _ink_edit.bind("m", pair[0]))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(btn)
	if pages > 1 and not editing:
		for dir: int in [-1, 1]:
			if dir == 1:
				bar.add_child(UIKit.label("%d / %d" % [_ink_page + 1, pages], "Small"))
			var btn := UIKit.icon_button("back" if dir < 0 else "forward", func():
				_ink_page = posmod(_ink_page + dir, pages)
				refresh(), I18n.t("Anterior") if dir < 0 else I18n.t("Próximo"))
			btn.custom_minimum_size = Vector2(56, 56)
			bar.add_child(btn)
	c.add_child(bar)
	if choice in InkStudio.NAMES:
		c.add_child(UIKit.segment([["art",I18n.t("Desenhos")],["edit",I18n.t("Ajustes")]], "edit" if editing else "art", func(k: String):
			_ink_custom = k == "edit"
			refresh()))
	if editing:
		c.add_child(UIKit.segment([["0", I18n.t("Pequena")], ["1", I18n.t("Média")], ["2", I18n.t("Grande")]], str(int(spec.size)), func(k: String): _ink_edit("size", int(k))))
		var palette := UIKit.flow(4)
		var inks := ButtonGroup.new()
		for i in InkStudio.TONES.size():
			palette.add_child(UIKit.chip(I18n.t(InkStudio.TONES[i]), int(spec.tone) == i, inks, _ink_edit.bind("tone", i)))
		c.add_child(palette)
		c.add_child(_title("Acabamento"))
		var finishes := UIKit.flow(5)
		var methods := ButtonGroup.new()
		var labels := ["Original", "Gravura", "Pontilhado", "Marcado"]
		for i in labels.size():
			finishes.add_child(UIKit.chip(labels[i], int(spec.get("finish", 0)) == i, methods, _ink_edit.bind("finish", i)))
		c.add_child(finishes)
		c.add_child(_title("Orientação"))
		c.add_child(UIKit.segment([["0", I18n.t("Original")], ["1", I18n.t("Espelhada")]], "1" if spec.get("flip", false) else "0", func(k: String): _ink_edit("flip", k == "1")))
		c.add_child(_title("Inclinação"))
		c.add_child(UIKit.segment([["0", "−15°"], ["1", "0°"], ["2", "+15°"]], str(int(spec.get("turn", 1))), func(k: String): _ink_edit("turn", int(k))))
		c.add_child(_title("Tinta"))
		c.add_child(UIKit.segment([["0", I18n.t("Natural")], ["1", I18n.t("Recente")], ["2", I18n.t("Desbotada")]], str(int(spec.get("wear", 0))), func(k: String): _ink_edit("wear", int(k))))
		return
	if not wide:
		c.add_child(UIKit.segment([["all","Todos"], ["fresh","Novos"], ["fauna","Fauna"], ["flora","Natureza"], ["symbols","Símbolos"]], _ink_family, func(k: String):
			_ink_family = k
			_ink_page = 0
			refresh()))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 5)
	grid.add_theme_constant_override(&"v_separation", 5)
	for motif: String in items.slice(_ink_page * 12, (_ink_page + 1) * 12):
		var drawing := spec.duplicate()
		drawing.m = motif
		var tile := InkTile.new(InkStudio.piece(_ink_zone, _ink_side, drawing, _feat.ink_seed, _feat.age), motif == choice)
		tile.pressed.connect(_ink_edit.bind("m", motif))
		grid.add_child(tile)
	c.add_child(grid)
	c.add_child(_title("Substituir todas", I18n.t("Conjuntos")))
	c.add_child(UIKit.segment(TATTOO_OPTS, str(int(_feat.body_tat)) if _f.look.get("ink", {}).is_empty() else "", func(k: String): _ink_set(int(k))))


# --- Peças ------------------------------------------------------------------------------------

## Título de um grupo com o valor atual ao lado ("Batom · Vermelho").
func _title(text: String, value: String = "", keep: bool = false) -> Control:
	var h := UIKit.hbox(10)
	h.add_child(UIKit.label(I18n.t(text), "H3"))
	var v := UIKit.label(value, "Small")
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.clip_text = true
	v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(v)
	if keep:
		_sel_label = v
	return h


func _swatches(c: VBoxContainer, title: String, names: Array, colors: Array, cur: int, key: String) -> void:
	c.add_child(_title(title, I18n.tc("visual", String(names[clampi(cur, 0, names.size() - 1)]))))
	var fl := UIKit.flow(4)
	for i in colors.size():
		var s := Swatch.new(colors[i], i == cur)
		s.tooltip_text = String(names[i])
		s.pressed.connect(func():
			Sfx.play("tab", -6.0)
			_put(key, i))
		fl.add_child(s)
	c.add_child(fl)


## Linha "nome ‹ valor ›": passa pelos tipos (formato do rosto, nariz, boca...).
func _stepper(card: VBoxContainer, title: String, key: String, names: Array, cur: int) -> void:
	var n := names.size()
	cur = clampi(cur, 0, n - 1)
	var h := UIKit.hbox(6)
	h.custom_minimum_size.y = 64
	var t := UIKit.label(title, "Muted")
	t.custom_minimum_size.x = 150
	t.clip_text = true
	h.add_child(t)
	var prev := UIKit.icon_button("back", func(): _put(key, (cur - 1 + n) % n), "Anterior")
	prev.custom_minimum_size = Vector2(56, 56)
	h.add_child(prev)
	var v := UIKit.label(I18n.tc("visual", String(names[cur])), "H3")
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.clip_text = true
	v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(v)
	var next := UIKit.icon_button("forward", func(): _put(key, (cur + 1) % n), "Próximo")
	next.custom_minimum_size = Vector2(56, 56)
	h.add_child(next)
	card.add_child(h)


## Barra de ajuste contínuo (beleza, busto, cintura...). O retrato acompanha enquanto arrasta.
func _slider(c: VBoxContainer, title: String, key: String, cur: float, lo: float, hi: float, words: Array) -> void:
	var v := UIKit.vbox(0)
	var word := func(x: float) -> String:
		var t := clampf((x - lo) / (hi - lo), 0.0, 0.999)
		if key in Wardrobe.SIZE_LIMITS:
			return "%d%%" % roundi(x * 100.0)
		if key.begins_with("an_"):
			return "%+d" % roundi(x * 100) if absf(x) > 0.004 else I18n.t("Neutro")
		return I18n.t(String(words[int(t * words.size())]))
	var head := _title(title, word.call(cur))
	var val := head.get_child(1) as Label
	v.add_child(head)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.01 if key in Wardrobe.SIZE_LIMITS else (hi - lo) / 40.0
	s.value = clampf(cur, lo, hi)
	s.custom_minimum_size.y = 52
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.focus_mode = Control.FOCUS_ALL
	s.add_theme_icon_override(&"grabber", _grab())
	s.add_theme_icon_override(&"grabber_highlight", _grab())
	_track_drag(s)
	s.value_changed.connect(func(x: float):
		val.text = word.call(x)
		_put(key, snappedf(x, 0.01), false))
	v.add_child(s)
	c.add_child(v)


## Botão redondo da barra (o do tema padrão é pequeno demais para o dedo).
static func _grab() -> Texture2D:
	if _grabber == null:
		var n := 36
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var ctr := Vector2(n, n) * 0.5 - Vector2(0.5, 0.5)
		for y in n:
			for x in n:
				var d := Vector2(x, y).distance_to(ctr)
				var a := clampf(n * 0.5 - 1.0 - d, 0.0, 1.0)
				var col := UIColors.TEXT.lerp(UIColors.ACCENT, smoothstep(n * 0.5 - 6.0, n * 0.5 - 4.0, d))
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
		_grabber = ImageTexture.create_from_image(img)
	return _grabber


static func _cut_name(id: int, option: String) -> String:
	return "%d · %s" % [id, I18n.tc("visual", option)]


## A busca cobre o catálogo inteiro. Aceita o código do elenco ou
## palavras em qualquer ordem, com ou sem acentos, no idioma do jogador.
static func _find_cuts(names: Array, query: String) -> Array:
	var clean := query.strip_edges()
	if clean.is_valid_int() and int(clean) >= 0 and int(clean) < names.size():
		return [int(clean)]
	var words := Sections.search_key(clean).split(" ", false)
	var ids: Array = []
	for i in names.size():
		var name := String(names[i])
		var shown := I18n.tc("visual", name)
		var haystack := Sections.search_key(name if name == shown else name + " " + shown)
		var match_all := true
		for word: String in words:
			if not haystack.contains(word):
				match_all = false
				break
		if match_all:
			ids.append(i)
	return ids


func _catalog_grid(c: VBoxContainer, key: String, ids: Array, names: Array, cur: int) -> void:
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Buscar em todos os cortes" if key == "hs" else "Buscar em todas as barbas")
	field.clear_button_enabled = true
	field.custom_minimum_size.y = 56
	field.text = _groom_query[key]
	c.add_child(field)
	var host := UIKit.vbox(UITokens.S2)
	c.add_child(host)
	var update := func(query: String):
		_groom_query[key] = query
		_pending.clear()
		_tiles.clear()
		UIKit.clear(host)
		var matches := ids if query.strip_edges().is_empty() else _find_cuts(names, query)
		if matches.is_empty():
			host.add_child(UIKit.label(I18n.t("Nenhum resultado"), "Muted"))
		else:
			_catalog_page(host, key, matches, names, cur, 0)
		set_process(not _pending.is_empty())
	field.text_changed.connect(update)
	update.call(field.text)


## Cada página cria no máximo 4 linhas de retratos. Uma busca de uma
## letra não deve mandar renderizar centenas de retratos fora da tela.
func _catalog_page(host: VBoxContainer, key: String, ids: Array, names: Array, cur: int, start: int) -> void:
	var end := mini(ids.size(), start + 4 * _cols())
	_thumbs(host, key, ids.slice(start, end), names, int(_f.look.get(key, cur)))
	if end < ids.size():
		var more := UIKit.button(I18n.t("Mostrar mais") + "   %d / %d" % [end, ids.size()], "GhostButton")
		more.pressed.connect(func():
			more.queue_free()
			_catalog_page(host, key, ids, names, cur, end)
			set_process(true))
		host.add_child(more)


## A grade divide a tela com o palco em paisagem.
func _grid_width() -> float:
	var width := size.x if size.x > 1.0 else UILayout.viewport.x
	return width * (0.55 if _wide() else 1.0) - UITokens.GUTTER * 2 - 12


func _cols() -> int:
	return clampi(int(_grid_width() / 122.0), 3, 7)


## Grade de miniaturas: o próprio rosto com cada opção de `key` (penteado ou barba). Os retratos
## entram aos poucos (uns por quadro) para a aba abrir na hora mesmo com dezenas deles.
func _thumbs(c: VBoxContainer, key: String, ids: Array, names: Array, cur: int) -> void:
	var cw := _grid_width()
	var cols := _cols()
	var tw := floorf((cw - TILE_SEP * (cols - 1)) / cols)
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", TILE_SEP)
	grid.add_theme_constant_override(&"v_separation", TILE_SEP)
	_tile_key = key
	for id: int in ids:
		var b := Button.new()
		b.tooltip_text = _cut_name(id, names[id])
		b.custom_minimum_size = Vector2(0, tw + TILE_LABEL_H)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.clip_contents = true
		_tile_style(b, id == cur)
		var holder := Control.new()
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.position = Vector2(4, 4)
		holder.size = Vector2(tw - 8, tw - 8)
		holder.clip_contents = true
		b.add_child(holder)
		var l := UIKit.label(I18n.tc("visual", String(names[id])), "Caps")
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_constant_override(&"line_spacing", -2)
		l.add_theme_color_override(&"font_color", UIColors.TEXT if id == cur else UIColors.MUTED)
		l.position = Vector2(4, tw - 2)
		l.size = Vector2(tw - 8, TILE_LABEL_H)
		b.add_child(l)
		b.pressed.connect(func():
			Sfx.play("tab", -6.0)
			_pick(key, id, String(names[id])))
		grid.add_child(b)
		_tiles[id] = b
		var lk := _f.look.duplicate()
		lk[key] = id
		_pending.append([holder, lk])
	c.add_child(grid)


func _tile_style(b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.SURFACE_2 if on else UIColors.SURFACE
	sb.set_border_width_all(3 if on else 1)
	sb.border_color = UIColors.ACCENT if on else UIColors.LINE
	for st: StringName in [&"normal", &"hover", &"pressed"]:
		b.add_theme_stylebox_override(st, sb)
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.set_border_width_all(3)
	focus.border_color = UIColors.TEXT
	b.add_theme_stylebox_override(&"focus", focus)


## Escolha numa grade de miniaturas: troca o destaque sem refazer a grade (as miniaturas são as
## mesmas, só o retrato grande muda).
func _pick(key: String, id: int, name: String) -> void:
	for k: int in _tiles:
		var b := _tiles[k] as Button
		if is_instance_valid(b):
			_tile_style(b, k == id)
			(b.get_child(1) as Label).add_theme_color_override(&"font_color", UIColors.TEXT if k == id else UIColors.MUTED)
	if _sel_label != null and is_instance_valid(_sel_label):
		_sel_label.text = _cut_name(id, name)
	_put(key, id, false)


func _process(_dt: float) -> void:
	var n := 0
	var w := world()
	var t := w.team(_f.team_id)
	while not _pending.is_empty() and n < 8:
		var it: Array = _pending.pop_front()
		var holder := it[0] as Control
		if not is_instance_valid(holder):
			continue
		# Miniatura em imagem (feita fora da tela e guardada na memória): trinta retratos vivos,
		# redesenhados a cada quadro, deixavam o editor pesado.
		var p := Portrait.new()
		p.cutout = true
		# Retrato maior que o quadro, cortado em volta do que importa: cabelo e ombros no penteado,
		# do nariz ao queixo na barba.
		var beard := _tile_key == "bd"
		var z := 1.9 if beard else 1.45
		p.setup({"seed": _f.face_seed, "eth": _f.eth, "age": w.age_of(_f), "look": it[1],
			"trim": t.color1 if t != null else Color("#C8102E"), "temp": true}, 220 if beard else 150)
		p.custom_minimum_size = Vector2.ZERO
		p.size = holder.size * z
		p.position = Vector2(-(z - 1.0) * 0.5 * holder.size.x, -holder.size.y * z * (0.15 if beard else 0.03))
		holder.add_child(p)
		n += 1
	if _pending.is_empty():
		set_process(false)


func _suggested(fem: bool) -> Array:
	if not fem:
		return [368, 371, 373, 375, 377, 379, 381, 384, 385, 387, 388, 389, 391, 396] + MALE_HAIR.duplicate() + [284, 285, 286, 287, 288, 290, 292, 294, 295, 299, 300, 302, 304]
	# Elas: os penteados que o gerador usa, primeiro os do tipo de fio dela, depois os outros.
	var tex := clampi(int(_feat.get("texture", 0)), 0, FaceGen.FEM_STYLE_W.size() - 1)
	var out: Array = []
	var order := [tex]
	for t in FaceGen.FEM_STYLE_W.size():
		if t != tex:
			order.append(t)
	for t: int in order:
		var tab: Dictionary = FaceGen.FEM_STYLE_W[t]
		var ks := tab.keys()
		ks.sort_custom(func(a: int, b: int) -> bool: return float(tab[a]) > float(tab[b]))
		for k: int in ks:
			if not out.has(k):
				out.append(k)
	return out


static func _hair_cat_of(i: int) -> String:
	var n := FaceGen.HAIR_STYLES[i].to_lower()
	var has := func(words: Array) -> bool:
		for wd: String in words:
			if n.contains(wd):
				return true
		return false
	if has.call(["raspado", "careca", "máquina", "buzz", "militar"]):
		return "raspado"
	if has.call(["trança", "nagô", "boxeadoras", "dread", "locs", "twist", "box braids", "freeform", "tufinhos"]):
		return "tranca"
	if has.call(["coque", "rabo", "preso", "puff", "samurai", "rabinho"]):
		return "preso"
	if has.call(["longo", "longa", "ombro", "chanel", "surfista", "wolf", "mullet", "flow", "até a nuca"]):
		return "longo"
	if has.call(["cach", "afro", "black power", "cresp", "esponja", "high top", "waves", "blowout", "frohawk", "permanente", "flat top"]):
		return "cacho"
	if has.call(["médio", "ondulado", "franja", "cortina", "tigela", "repartido", "desarrumado"]):
		return "medio"
	return "curto"


func _axis(c: VBoxContainer, title: String, axis: String) -> void:
	var dna := VisualIdentity.resolve(_f.face_seed, _f.look)
	_slider(c, title, "an_" + axis, float(dna[axis]), -1.0, 1.0, ["−", "·", "+"])


func _measure(c: VBoxContainer, title: String, key: String, current: float, lo: float, hi: float, unit: String) -> void:
	var head := _title(title, Fmt.kg(current) if unit == "kg" else "%d %s" % [roundi(current), unit])
	c.add_child(head)
	var value := head.get_child(1) as Label
	var control := HSlider.new()
	control.step = 0.1 if unit == "kg" else 1.0
	control.min_value = ceilf(lo * 10.0) / 10.0
	control.max_value = floorf(hi * 10.0) / 10.0
	control.value = current
	control.custom_minimum_size.y = 52
	_track_drag(control)
	if key == "reach_cm":
		_reach = control
		_reach_value = value
	control.value_changed.connect(func(x: float):
		value.text = Fmt.kg(x) if unit == "kg" else "%d %s" % [roundi(x), unit]
		_put(key, x, false))
	c.add_child(control)


func _tab_clothes(c: VBoxContainer) -> void:
	c.add_child(UIKit.gap(UITokens.S3))
	c.add_child(UIKit.label("Apresentação", "Section"))
	var card := UIKit.card("Card", 0)
	_stepper(card, "Roupa", "outfit", Wardrobe.NAMES, Wardrobe.outfit(_f.look))
	if not Workshop.has_own("noite", _f):
		_stepper(card, I18n.t("Entrada"), "sh_walk", Wardrobe.WALK, int(_f.look.get("sh_walk", 0)))
		_stepper(card, I18n.t("Vitória"), "victory", RosterLook.VICTORIES, int(_f.look.get("victory", 0)))
	c.add_child(UIKit.card_panel(card))
	c.add_child(_to_workshop("noite", "Entrada e comemoração"))
	_swatches(c, "Cor da roupa", Wardrobe.COLOR_NAMES, Wardrobe.COLORS, int(_f.look.get("kit_color", 0)), "kit_color")


var _kit_slot := "1"
var _kit_section := "sets"


func _save_kit() -> void:
	var bank: Dictionary = _f.look.get("sh_saved", {}).duplicate(true)
	bank[_kit_slot] = Wardrobe.snapshot(_f.look, Wardrobe.fight_kit(world(), _f, true))
	_put("sh_saved", bank)


func _apply_kit(data: Dictionary) -> void:
	if data.is_empty():
		return
	_remember()
	_grouped = true
	for key: String in Wardrobe.STORED:
		if data.has(key) and key != "sh_title":
			_put(key, data[key], false)
		elif Wardrobe.DETAILS.has(key):
			_put(key,Wardrobe.DETAILS[key],false)
	if data.get("sh_c", -1) == -2:
		_f.look.erase("sh_c")
	if data.get("kit_color", 0) == -1:
		_f.look.erase("kit_color")
	_put("sh_title", data.get("sh_title", 2), false)
	_grouped = false
	refresh()


## Miniatura vetorial. As duas pernas usam as medidas e a estampa do
## conjunto em vez de carregar outro atleta por botão.
class ShortsTile extends Button:
	var kit: Dictionary
	var caption: String
	var active: bool
	var unit: float
	var form: Vector4
	var height: float

	func _init(value: Dictionary, label: String, chosen: bool, fem: bool) -> void:
		kit = value
		caption = I18n.tc("visual",label)
		active = chosen
		form = Wardrobe.block(kit.cut,fem)
		custom_minimum_size = Vector2(0,112)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flat = true
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = caption

	func _at(sx: float,u: float,v: float) -> Vector2:
		var inner := smoothstep(0.43,0.77,v)*0.062
		var outer := 0.834+(0.159+form.z*0.46)*sin(v*PI*0.62)
		var y := height*v-form.w*smoothstep(0.66,1.0,u)*v*v
		return Vector2(size.x*0.5,10)+Vector2(sx*lerpf(inner,outer,u),y)*unit

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#E1E4E8") if not active else Color("#FDFBF7"))
		unit = minf((size.x-10.0)*0.42,47.0)
		height = 0.82 + form.y*0.96
		for sx: float in [-1.0,1.0]:
			if kit.cut == 5:
				var p := _at(sx,0.05,0.73)
				draw_rect(Rect2(Vector2(p.x if sx>0.0 else p.x-unit*0.88,p.y), Vector2(unit*0.88,unit*0.51)),Wardrobe.lining(kit.color))
			var cloth := PackedVector2Array()
			for v: float in [0.0,0.23,0.58,1.0]:
				cloth.append(_at(sx,1.0,v))
			cloth.append(_at(sx,0.58,1.0))
			cloth.append(_at(sx,0.0,1.0))
			cloth.append(_at(sx,0.0,0.44))
			cloth.append(_at(sx,0.0,0.0))
			draw_colored_polygon(cloth,kit.color)
			if kit.pattern in Wardrobe.INLAYS:
				for island: Array in Wardrobe.inlays(kit.pattern, kit.width):
					var poly := PackedVector2Array()
					for j in range(1,island.size()):
						poly.append(_at(sx,island[j].x,island[j].y))
					for j in range(island.size()-1,0,-1):
						poly.append(_at(sx,island[j].z,island[j].w))
					var index := PackedInt32Array()
					for i in range(1,island.size()-1):
						var a := i-1
						var b := poly.size()-i
						index.append_array([a,b,a+1,b,b-1,a+1])
					RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),index,poly,PackedColorArray([Color(kit.thread,island[0])]))
			for line: Vector4 in Wardrobe.PANELS[kit.pattern]:
				draw_line(_at(sx,line.x,line.y),_at(sx,line.z,line.w),Color(kit.thread,0.85),maxf(0.68,unit*0.039*kit.width),true)
			var plus := PackedVector2Array([_at(sx,0.91,0),_at(sx,0.88,0.43),_at(sx,0.92,0.95)])
			draw_polyline(plus,Color(kit.trim,0.9) if kit.stripe else Color("#090D18",0.33),unit*0.066,true)
			draw_polyline(cloth,Color("#10131A",0.59),1.45,true)
			draw_line(_at(sx,0.0,1.0),_at(sx,0.58,1.0),kit.trim if kit.band else Color("#090D18",0.54),1.67,true)
		var band := Rect2(_at(-1.0,1.0,0.0),Vector2(unit*1.668,unit*(0.22 if kit.cut==4 else 0.127)))
		draw_rect(band,kit.trim if kit.band else (kit.color as Color).darkened(0.36))
		draw_rect(band,Color("#080C12",0.61),false,1.1)
		var lettering := BrandLogo.font(730,75)
		var fs := 21
		while fs>14 and lettering.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>size.x-10:
			fs -= 1
		draw_string(lettering,Vector2(4,size.y-10),caption,HORIZONTAL_ALIGNMENT_CENTER,size.x-8,fs,Color("#16171B"))
		if active or has_focus():
			draw_rect(Rect2(Vector2.ONE*2,size-Vector2.ONE*4),UIColors.ACCENT if active else Color("#151515"),false,4.0)


func _kit_gallery(c: VBoxContainer, kit: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation",5)
	grid.add_theme_constant_override(&"v_separation",5)
	var names := Wardrobe.COLLECTION.keys()
	if _kit_section == "cut":
		names = Wardrobe.CUTS
	elif _kit_section == "pattern":
		names = Wardrobe.PRINTS
	for i in names.size():
		var model := kit.duplicate()
		var caption := String(names[i])
		var selected := false
		var action: Callable
		match _kit_section:
			"cut":
				model.cut = i
				selected = i == kit.cut
				action = _put.bind("kit_cut",i)
			"pattern":
				model.pattern = i
				selected = i == kit.pattern
				action = _put.bind("sh_print",i)
			_:
				var spec := Wardrobe.collection_kit(caption)
				model.color = Wardrobe.SHORTS_COLORS[spec.sh_c]
				model.trim = Wardrobe.SHORTS_COLORS[spec.sh_t]
				model.thread = model.trim
				model.width = 1.0
				model.cut = 3 if _f.look.has("bx_div") else spec.kit_cut
				model.stripe = spec.sh_d in [1,3]
				model.band = spec.sh_d in [2,3]
				model.pattern = spec.sh_print
				selected = true
				for key: String in spec:
					if spec[key] != _f.look.get(key,-1):
						selected = false
						break
				action = _apply_kit.bind(spec)
		var tile := ShortsTile.new(model,caption,selected,_f.is_female())
		tile.pressed.connect(action)
		grid.add_child(tile)
	c.add_child(grid)


func _locker(c: VBoxContainer) -> void:
	var bank: Dictionary = _f.look.get("sh_saved", {})
	c.add_child(UIKit.segment([["1","Kit 1"],["2","Kit 2"],["3","Kit 3"]], _kit_slot, func(k: String):
		_kit_slot = k
		refresh()))
	var saved: Dictionary = bank.get(_kit_slot, {})
	var row := HBoxContainer.new()
	var save := UIKit.button("Guardar" if saved.is_empty() else "Substituir", "SecondaryButton", _save_kit)
	var wear := UIKit.button("Vestir", "SecondaryButton", _apply_kit.bind(saved))
	wear.disabled = saved.is_empty()
	for btn: Button in [save,wear]:
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(btn)
	c.add_child(row)
	if not saved.is_empty():
		c.add_child(UIKit.label("%s · %s · %s" % [Wardrobe.CUTS[saved.kit_cut], Wardrobe.PRINTS[saved.sh_print], Wardrobe.FABRICS[saved.sh_fabric]], "Muted"))


func _to_workshop(kind: String, words: String, look := "GhostButton") -> Button:
	var b := UIKit.button(I18n.t(words), look, _design.bind(kind), "palette")
	b.name = "Oficina_" + kind
	return b


## A Oficina aberta neste atleta, com o que ele já usa. Aplicar volta para cá e entra no Desfazer.
func _design(kind: String) -> void:
	UIManager.push("workshop", {"kind": kind, "fighter": _f, "world": world(), "accept": func(data: Dictionary):
		_built_stamp = ""
		if kind == "calcao":
			_preview_walk = false
			_put("calcao", data, false)
			return
		if kind == "rosto":
			_wear_face(data)
			return
		_remember()
		Workshop.put_on(kind, _f, data)
		_changed()})


## Calção desenhado na Oficina: ele manda no conjunto inteiro, luvas incluídas, até ser tirado.
func _drawn_shorts(c: VBoxContainer) -> void:
	var own := ShortsDesign.of(_f.look)
	var sheet := TextureRect.new()
	sheet.texture = ShortsDesign.thumb(own, Vector2i(528, 384), Wardrobe.fight_kit(world(), _f).get("own", {}))
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sheet.custom_minimum_size.y = 300
	c.add_child(sheet)
	c.add_child(_to_workshop("calcao", "Editar o calção", "PrimaryButton"))
	c.add_child(UIKit.button(I18n.t("Voltar ao conjunto do jogo"), "GhostButton", _put.bind("calcao", {})))
	_tab_clothes(c)


## O calção de luta e a roupa de apresentação conservam ajustes independentes.
func _tab_shorts(c: VBoxContainer) -> void:
	if not ShortsDesign.of(_f.look).is_empty():
		_drawn_shorts(c)
		return
	var w := world()
	var design := Wardrobe.design_of(w, _f)
	var kit := Wardrobe.fight_kit(w, _f)
	var ring := _f.look.has("bx_div")
	var sections := [["sets","Conjuntos" if _wide() else "Séries"],["cut","Tecido" if ring else "Corte"],["pattern","Estampa" if _wide() else "Arte"],["colors","Cores"],["gear","Detalhes"],["mine","Kits"]]
	var strip := UIKit.segment(sections, _kit_section, func(k: String):
		_kit_section = k
		_preview_walk = false
		scroll().scroll_vertical = 0
		refresh())
	UIKit.fit_row(strip.get_child(0), 15)
	c.add_child(strip)
	c.add_child(_to_workshop("calcao", "Desenhar o calção"))
	if _kit_section == "gear":
		_equipment(c,ring)
		return
	if _kit_section == "mine":
		if ring:
			_locker(c)
			return
		c.add_child(UIKit.segment([["ring","Luta"], ["walk","Apresentação"]], "walk" if _preview_walk else "ring", func(k: String):
			_preview_walk = k == "walk"
			refresh()))
		_locker(c)
		_tab_clothes(c)
		return
	if _kit_section == "sets":
		c.add_child(_title(Wardrobe.CUTS[kit.cut],I18n.tc("visual",Wardrobe.FABRICS[kit.fabric])))
		_kit_gallery(c,kit)
		return
	if _kit_section == "cut":
		if not ring:
			_kit_gallery(c,kit)
			c.add_child(UIKit.label(I18n.t(Wardrobe.CUT_INFO[kit.cut]),"Small",true))
		else:
			c.add_child(_title(I18n.t("Bermuda de boxe"),I18n.t("Cós alto")))
		var tailor := UIKit.card("Card",0)
		for key: String in ["sh_length","sh_fit"]:
			var limits: Vector2 = Wardrobe.SIZE_LIMITS[key]
			var label := I18n.t("Comprimento do calção") if key == "sh_length" else I18n.t("Folga do tecido")
			_slider(tailor, label, key, float(_f.look.get(key, 1.0)), limits.x, limits.y, [])
		tailor.add_child(UIKit.label(I18n.t("Confira o caimento na vista 3D. O valor de 100% mantém o corte original."), "Small", true))
		_stepper(tailor,I18n.t("Tecido"),"sh_fabric",Wardrobe.FABRICS,kit.fabric)
		_stepper(tailor,"Desenho","sh_d",Wardrobe.DESIGNS,design)
		c.add_child(UIKit.card_panel(tailor))
		return
	if _kit_section == "pattern":
		_kit_gallery(c,kit)
		if kit.pattern > 0:
			_stepper(c,"Traço","sh_thread",Wardrobe.WEIGHTS,int(_f.look.get("sh_thread",1)))
		return
	var card := UIKit.card("Card", 0)
	_stepper(card, I18n.t("Com o título"), "sh_title", Wardrobe.TITLE_KITS, int(_f.look.get("sh_title", 0)))
	_stepper(card, "Desenho", "sh_d", Wardrobe.DESIGNS, design)
	c.add_child(UIKit.card_panel(card))
	if kit.title and int(_f.look.get("sh_title", 0)) != 2:
		c.add_child(UIKit.label(I18n.t("Mudar a cor ou o desenho ativa seu conjunto."), "Muted"))
	if kit.pattern > 0:
		_kit_swatches(c, "Estampa", "sh_ink", "Do detalhe", kit.trim)
	if design == 4:
		c.add_child(_title("Cor", DataDB.nation_name(_f.nation)))
		return
	# A amostra "da equipe" mostra a cor que o calção teria sem escolha.
	var free := _f.look.duplicate()
	free.erase("sh_c")
	free.erase("sh_t")
	free.erase("kit_color")
	var real := _f.look
	_f.look = free
	var auto: Dictionary = Wardrobe.fight_kit(w, _f, true)
	_f.look = real
	var own := "Da equipe" if w.team(_f.team_id) != null else "Padrão"
	_kit_swatches(c, "Cor", "sh_c", own, auto.color)
	_kit_swatches(c, "Detalhe", "sh_t", own, auto.trim)


func _equipment(c: VBoxContainer, ring: bool) -> void:
	var parts := [["Recorte","sh_panel",Wardrobe.PANELLING],["Vivo da barra","sh_edge",Wardrobe.PIPING],["Identificação","sh_patch",Wardrobe.PATCH]]
	for part: Array in parts:
		var key: String = part[1]
		var entries := []
		for i in part[2].size():
			entries.append([str(i),I18n.t(part[2][i])])
		c.add_child(_title(I18n.t(part[0])))
		c.add_child(UIKit.segment(entries,str(_f.look.get(key,0)),func(v: String): _put(key,int(v))))
	_kit_swatches(c,"Luvas","sh_glove","Do canto" if ring else "Padrão",Color("#E6293B") if ring else Color("#232327"))
	if ring:
		var tint := Color("#161D29") if (_f.face_seed & 1) == 0 else Color("#E5E2D7")
		_kit_swatches(c,"Botas","sh_boot","Padrão",tint)


func _kit_swatches(c: VBoxContainer, title: String, key: String, auto_name: String, auto_col: Color) -> void:
	var cur := int(_f.look.get(key, -1))
	var names: Array = [auto_name] + Wardrobe.SHORTS_COLOR_NAMES
	var colors: Array = [auto_col] + Wardrobe.SHORTS_COLORS
	c.add_child(_title(title, String(names[clampi(cur + 1, 0, names.size() - 1)])))
	var fl := UIKit.flow(4)
	for i in colors.size():
		var s := Swatch.new(colors[i], i == cur + 1)
		s.tooltip_text = String(names[i])
		s.pressed.connect(func():
			Sfx.play("tab", -6.0)
			_put(key, i - 1))
		fl.add_child(s)
	c.add_child(fl)


# --- Estúdio de variações -----------------------------------------------------

func _protect(key: String) -> void:
	var group := Studio.area_of(key)
	if group != "":
		_studio_keep[group] = true


## Numa foto só o corpo tem o que variar.
func _studio_groups() -> Array:
	return ["body"] if _photo_face() else Studio.areas(_f.is_female())


func _studio_active() -> Array:
	if _studio_area != "":
		return [_studio_area]
	var groups := _studio_groups()
	for key: String in _studio_keep:
		groups.erase(key)
	return groups


func _studio_body() -> bool:
	return _f != null and _studio_active() == ["body"]


func _studio_more() -> void:
	_studio_ticket += 1
	_studio_selected = -1
	refresh()


func _studio_isolate(key: String) -> void:
	_studio_area = key
	_studio_selected = -1
	scroll().scroll_vertical = 0
	refresh()


func _studio_pin(key: String) -> void:
	if not _studio_keep.erase(key):
		_studio_keep[key] = true
	refresh()


func _studio_intensity(key: String) -> void:
	_studio_power = int(key)
	refresh()


func _studio_pick(index: int) -> void:
	_studio_selected = -1 if _studio_selected == index else index
	_studio_highlight()
	_update_preview()


func _studio_highlight() -> void:
	_studio_actor = null
	for i in _studio_cards.size():
		_tile_style(_studio_cards[i], i == _studio_selected)
		_studio_cards[i].set_pressed_no_signal(i == _studio_selected)
	_studio_apply_btn.disabled = _studio_selected < 0
	if _studio_selected < 0:
		_studio_apply_btn.text = I18n.t("Usar opção").to_upper()
		_studio_caption.text = I18n.t("Visual atual")
		_studio_caption.tooltip_text = ""
		return
	var row: Dictionary = _studio_rows[_studio_selected]
	var labels := PackedStringArray()
	for part: Dictionary in row.values():
		labels.append(I18n.tc("visual", part.label))
	var info := "  ·  ".join(labels)
	_studio_caption.text = info if labels.size() < 3 else "  ·  ".join(labels.slice(0, 3))
	_studio_caption.tooltip_text = info
	_studio_apply_btn.text = (I18n.t("Usar %02d") % [_studio_selected + 1]).to_upper()
	var draft := Fighter.from_dict(_f.to_dict().duplicate(true))
	draft.look0 = _f.look0.duplicate(true)
	draft.look = _f.look.duplicate(true)
	if draft.look0.is_empty():
		draft.look0 = draft.look.duplicate(true)
		draft.look0.o = 1
	var delta := Studio.values(row)
	if RealPhotos.eligible(_f, world()):
		var keys: Array = draft.look0.get("portrait_keys", [])
		keys.append_array(delta.keys())
		draft.look0.portrait_keys = keys
	draft.look.merge(delta, true)
	VisualIdentity.sync(draft)
	draft.look.ed = 1
	_studio_actor = draft


func _studio_apply(continue_editing := true) -> void:
	if _studio_selected < 0 or _studio_actor == null:
		return
	var delta := Studio.values(_studio_rows[_studio_selected])
	if delta.is_empty():
		return
	_remember()
	_grouped = true
	for key: String in delta:
		_put(key, delta[key], false)
	_grouped = false
	_timer.stop()
	if continue_editing:
		_studio_more()


func _studio(c: VBoxContainer) -> void:
	var groups := _studio_groups()
	if groups.size() == 1:
		_studio_area = groups[0]
	var active := _studio_active()
	var selectors := [["", "Conjunto"]]
	for key: String in groups:
		selectors.append([key, Studio.AREAS[key]])
	var bank := UIKit.vbox(3)
	c.add_child(bank)
	if groups.size() > 1:
		for i in [0,4]:
			bank.add_child(UIKit.segment(selectors.slice(i, i + 4), _studio_area, _studio_isolate))
	var bar := UIKit.hbox(8)
	var intensity := UIKit.segment([["35","Sutil"],["70","Média"],["100","Forte"]], str(_studio_power), _studio_intensity)
	intensity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(intensity)
	var more := UIKit.button(I18n.t("Outras"), "GhostButton", _studio_more, "swap")
	more.custom_minimum_size.y = 56
	more.disabled = active.is_empty()
	bar.add_child(more)
	var shallow := _wide() and size.y < 750
	if not shallow:
		c.add_child(bar)
	_studio_rows = Studio.proposals(_f, _feat, FRAMES, active, _studio_power, _studio_ticket)
	_studio_cards.clear()
	if active.is_empty():
		_studio_selected = -1
		c.add_child(UIKit.label(I18n.t("Todos os grupos estão fixos."), "Muted"))
	else:
		var cards := UIKit.hbox(8)
		c.add_child(cards)
		for i in _studio_rows.size():
			var b := _studio_card(i, active)
			_studio_cards.append(b)
			cards.add_child(b)
	if shallow:
		c.add_child(bar)
	var compare := UIKit.hbox(8)
	_studio_caption = UIKit.label("", "Small")
	_studio_caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_studio_caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_studio_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_studio_caption.max_lines_visible = 2
	_studio_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	compare.add_child(_studio_caption)
	var before := UIKit.button(I18n.t("Antes"), "GhostButton")
	before.custom_minimum_size.y = 56
	before.button_down.connect(func():
		_comparing = true
		_update_preview())
	before.button_up.connect(func():
		_comparing = false
		_update_preview())
	compare.add_child(before)
	c.add_child(compare)
	if groups.size() > 1:
		c.add_child(_title("Fixar no conjunto", "%d / %d" % [_studio_keep.size(), groups.size()]))
		c.add_child(_studio_pins(groups))
	var row := UIKit.hbox(8)
	_undo_button = UIKit.button(I18n.t("Desfazer"), "GhostButton", _undo_last)
	_undo_button.disabled = _undo.is_empty()
	_studio_apply_btn = UIKit.button("", "PrimaryButton", _studio_apply)
	var done := UIKit.button(I18n.t("Aplicar" if params.has("sample") else "Pronto"), "GhostButton", _done)
	for b: Button in [_undo_button, _studio_apply_btn, done]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	footer().add_child(row)
	_studio_highlight()


func _studio_pins(groups: Array) -> Control:
	var pins := GridContainer.new()
	pins.columns = 4
	pins.add_theme_constant_override(&"h_separation", 5)
	pins.add_theme_constant_override(&"v_separation", 5)
	for key: String in groups:
		var locked := _studio_keep.has(key)
		var b := UIKit.chip(I18n.t(Studio.AREAS[key]), locked, null, _studio_pin.bind(key))
		b.add_theme_font_override(&"font", BrandLogo.font(750,69))
		b.add_theme_font_size_override(&"font_size", 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		if locked:
			b.icon = UIKit.icon("shield")
			b.add_theme_constant_override(&"icon_max_width", 22)
		pins.add_child(b)
	return pins


func _studio_card(index: int, active: Array) -> Button:
	var row: Dictionary = _studio_rows[index]
	var primary: String = "hair" if row.has("hair") else active[0]
	var label := I18n.tc("visual", row[primary].label)
	var b := Button.new()
	b.toggle_mode = true
	b.pressed.connect(_studio_pick.bind(index))
	b.tooltip_text = label
	b.accessibility_name = "%02d · %s" % [index + 1, label]
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var side := floorf(clampf((_grid_width() - 16) / 3.0, 110, 232))
	var is_body := _studio_body()
	if _wide() and size.y < 750:
		side = minf(side, floorf(maxf(118, size.y - 495)))
	var card_h := floorf(side * 1.26) if is_body else side
	b.custom_minimum_size.y = card_h + 50
	var content := Control.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.clip_contents = true
	b.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_top = 5
	content.offset_left = 5
	content.offset_right = -5
	content.offset_bottom = -51
	var look := RealPhotos.portrait_look(_f, world()).duplicate()
	look.merge(Studio.values(row), true)
	if is_body:
		var model := FightKit.body(world(), _f, int(card_h - 6))
		model.live = true
		model.look = _f.look.duplicate()
		model.look.merge(Studio.values(row), true)
		model.look.outfit = 0
		content.add_child(model)
		model.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var team := world().team(_f.team_id)
		var p := Portrait.new()
		p.cutout = true
		var crop: Array = {"eyes":[2.95,0.382], "nose":[3.0,0.467], "mouth":[3.1,0.555], "beard":[2.1,0.522]}.get(_studio_area, [1.3,0.37])
		var zoom := float(crop[0])
		p.setup({"seed":_f.face_seed, "eth":_f.eth, "age":world().age_of(_f), "look":look, "trim":team.color1 if team != null else Color("#C8102E"), "temp":true}, mini(480, int(side * zoom)))
		p.custom_minimum_size = Vector2.ZERO
		p.size = Vector2.ONE * (side - 8) * zoom
		p.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
		p.position.y += p.size.y * (0.5 - float(crop[1]))
		content.add_child(p)
	var caption := UIKit.fit_font(UIKit.label("%02d   %s" % [index + 1, label], "Caps"), 15)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -49
	caption.offset_bottom = -3
	caption.offset_left = 6
	caption.offset_right = -6
	return b
