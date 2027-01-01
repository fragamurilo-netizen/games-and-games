extends VBoxContainer
## Escolha reversível. A ficha original só é alterada ao confirmar.
const Fit := preload("res://scripts/ui/components/fit_preview_3d.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const K := preload("res://scripts/ui/components/campaign_kit.gd")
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
var _name: Label
var _notes: Label
var _index: Label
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
	_id = clampi(int(f.look.get("physique",0)),0,TYPES.size()-1)
	_previous = _id
	var solid := Figure.solid()
	add_theme_constant_override(&"separation", 10)
	custom_minimum_size.x = minf(560., UILayout.viewport.x-128.)
	# Em paisagem, manter a silhueta e a confirmação visíveis ao mesmo tempo.
	var split := UILayout.viewport.x >= 740. and UILayout.is_landscape()
	var controls: VBoxContainer = self
	var row := UIKit.hbox(8)
	var title := UIKit.label(I18n.t("Físico"),"H2")
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(title)
	_index = UIKit.label("","Meta")
	row.add_child(_index)
	_surface = ColorRect.new()
	_background.shader = Backdrop
	_surface.material = _background
	_surface.clip_contents = true
	_surface.custom_minimum_size.y = clampf(UILayout.viewport.y - (480. if solid else 416.), 206., 590.)
	_surface.resized.connect(_resize_studio)
	if split:
		var columns := UIKit.hbox(16)
		add_child(columns)
		_surface.custom_minimum_size = Vector2(222.,clampf(UILayout.viewport.y-192.,290.,580.))
		columns.add_child(_surface)
		controls = UIKit.vbox(15)
		controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		controls.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		columns.add_child(controls)
		controls.add_child(row)
	else:
		add_child(row)
		add_child(_surface)
	var change := UIKit.hbox(8)
	change.add_child(_arrow("‹",-1))
	_name = UIKit.label("", "H3")
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_name.size_flags_vertical = SIZE_SHRINK_CENTER
	change.add_child(UIKit.fit_font(_name,16))
	change.add_child(_arrow("›",1))
	controls.add_child(change)
	_notes = UIKit.label("","Muted",true)
	_notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(_notes)
	if solid:
		_model = Fit.new()
		_surface.add_child(_model)
		_surface.mouse_default_cursor_shape = Control.CURSOR_DRAG
		_surface.gui_input.connect(_drag)
		controls.add_child(UIKit.segment([["frente","Frente"],["perfil","Perfil"],["costas","Costas"],["tronco","Tronco"]],"frente",_view))
	else:
		_flat = BodyView.new()
		_flat.mouse_filter = MOUSE_FILTER_IGNORE
		_flat.live = false
		_surface.add_child(_flat)
	_timer.one_shot = true
	_timer.wait_time = .115
	_timer.timeout.connect(_show_draft)
	add_child(_timer)
	var actions := UIKit.hbox(9)
	actions.add_child(K.action(I18n.t("Cancelar"),UIManager.close_modal,false,56,true))
	var accept := K.action(I18n.t("Usar físico"),_accept,true,56,true)
	accept.name = "ConfirmPhysique"
	actions.add_child(accept)
	controls.add_child(actions)
	_describe()
	UIManager.show_modal(self)
	if solid:
		_model.setup(w,f,{},160.,_angle,false)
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


func _arrow(text: String, step: int) -> Button:
	var b := K.action(text, _switch.bind(step), false,56,true)
	b.name = "NextPhysique" if step==1 else "PreviousPhysique"
	b.accessibility_name = I18n.t("Próximo físico" if step==1 else "Físico anterior")
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 62.
	b.add_theme_font_size_override(&"font_size",28)
	return b


func _switch(step: int) -> void:
	_id = posmod(_id+step, TYPES.size())
	_describe()
	# Ao segurar uma seta no controle, montar apenas a escolha final.
	_timer.start()


func _describe() -> void:
	_index.text = "%02d / %02d" % [_id+1,TYPES.size()]
	_name.text = I18n.t(TYPES[_id])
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
