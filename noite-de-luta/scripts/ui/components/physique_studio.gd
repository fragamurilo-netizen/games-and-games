extends VBoxContainer
## Escolha reversível do físico: o corpo gira no estúdio e a linha embaixo troca o tipo. A ficha original só é alterada
## ao confirmar.
const Fit := preload("res://scripts/ui/components/fit_preview_3d.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const Backdrop := preload("res://scripts/ui/components/physique_backdrop.gdshader")
const TYPES := AthleteAnatomy.PHYSIQUES
const NOTES := [
	"As proporções variam conforme a ficha do atleta.",
	"Tronco curto, pernas longas e braços finos.",
	"Pescoço curto, braços e panturrilhas fortes.",
	"Costas largas, deltoides cheios e cintura estreita.",
	"Quadril largo, coxas e panturrilhas fortes.",
	"Cintura cheia e musculatura menos marcada.",
	"Cintura fina e músculos bem definidos.",
]

var _world: GameWorld
var _actor: Fighter
var _save: Callable
var _id: int
var _previous: int
var _notes: Label
var _model: Fit
var _flat: BodyView
var _surface: ColorRect
var _background := ShaderMaterial.new()
var _timer := Timer.new()
var _angle := .16


func open(w: GameWorld, f: Fighter, save: Callable) -> void:
	name = "PhysiqueStudio"
	_world = w
	_actor = f
	_save = save
	_id = clampi(int(f.look.get("physique", 0)), 0, TYPES.size() - 1)
	_previous = _id
	var solid := Figure.solid()
	add_theme_constant_override(&"separation", 12)
	# Com a tela deitada, a silhueta fica de um lado e as escolhas do outro.
	var split := UILayout.viewport.x >= 740.0 and UILayout.is_landscape()
	custom_minimum_size.x = 860.0 if split else minf(560.0, UILayout.viewport.x - 60.0)
	_surface = ColorRect.new()
	_background.shader = Backdrop
	_surface.material = _background
	_surface.clip_contents = true
	_surface.resized.connect(_resize_studio)
	var title := UIKit.label(I18n.t("Físico"), "Title")
	var controls: VBoxContainer = self
	if split:
		var columns := UIKit.hbox(28)
		add_child(columns)
		_surface.custom_minimum_size = Vector2(300.0, clampf(UILayout.viewport.y - 210.0, 290.0, 640.0))
		columns.add_child(_surface)
		controls = UIKit.vbox(14)
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		columns.add_child(controls)
		controls.add_child(title)
	else:
		add_child(title)
		_surface.custom_minimum_size.y = clampf(UILayout.viewport.y - 560.0, 206.0, 640.0)
		add_child(_surface)
	var kinds := []
	for i in TYPES.size():
		kinds.append([i, I18n.t(TYPES[i])])
	var row := OptionRow.pick(I18n.t("Tipo"), kinds, _id, _choose)
	row.name = "PhysiqueKind"
	controls.add_child(row)
	_notes = UIKit.label("", "Muted", true)
	controls.add_child(_notes)
	if solid:
		_model = Fit.new()
		_surface.add_child(_model)
		_surface.mouse_default_cursor_shape = Control.CURSOR_DRAG
		_surface.gui_input.connect(_drag)
		controls.add_child(UIKit.segment([["frente", "Frente"], ["perfil", "Perfil"], ["costas", "Costas"], ["tronco", "Tronco"]], "frente", _view))
	else:
		_flat = BodyView.new()
		_flat.mouse_filter = MOUSE_FILTER_IGNORE
		_flat.live = false
		_surface.add_child(_flat)
	_timer.one_shot = true
	_timer.wait_time = .115
	_timer.timeout.connect(_show_draft)
	add_child(_timer)
	DuelSheet.answers(controls, [[I18n.t("Cancelar"), "GhostButton", UIManager.close_modal], [I18n.t("Usar este físico"), "PrimaryButton", _accept]])
	(controls.get_child(-1).get_child(-1) as Button).name = "ConfirmPhysique"
	_describe()
	UIManager.show_modal(self)
	if solid:
		_model.setup(w, f, {}, 160.0, _angle, false)
		_model._viewport.transparent_bg = true
		_model.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		_show_draft()
	_resize_studio()


func _resize_studio() -> void:
	var fit := _surface.size
	_background.set_shader_parameter("aspect",fit.x/maxf(1.,fit.y))
	if _flat != null:
		_flat.size = Vector2(minf(fit.x,fit.y*.58),fit.y)
		_flat.position.x = (fit.x-_flat.size.x)*.5


func _choose(kind: int) -> void:
	_id = kind
	_describe()
	# Ao segurar uma seta no controle, montar apenas a escolha final.
	_timer.start()


func _describe() -> void:
	_notes.text = I18n.t(NOTES[_id])


func _show_draft() -> void:
	if _model != null:
		_model.show_actor(_world,_actor,{"physique":_id})
	else:
		var draft := Fighter.from_dict(_actor.to_dict())
		draft.look["physique"] = _id
		_flat.set_fighter(_world,draft)
		_flat.ref_cm = draft.height_cm+4
		_flat.queue_redraw()


func _view(mode: String) -> void:
	_angle = float({"frente":.16,"perfil":PI*.5,"costas":PI,"tronco":.28}[mode])
	_background.set_shader_parameter("full_length",mode!="tronco")
	_model.upper_body = mode == "tronco"
	_model.orbit(_angle-_model.azimuth,false)


func _drag(event: InputEvent) -> void:
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_model.orbit(-TAU*event.relative.x/maxf(1.,_surface.size.x),false)


func _accept() -> void:
	UIManager.close_modal()
	if _previous != _id and _save.is_valid():
		_save.call(_id)
