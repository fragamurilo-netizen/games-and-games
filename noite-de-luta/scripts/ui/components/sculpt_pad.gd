extends Control
## Modelagem sobre a malha usada na luta. Cada ponto liga dois eixos do
## genoma. A câmera e a comparação não alteram a cópia de trabalho.
const View := preload("res://scripts/ui/components/fit_preview_3d.gd")
# Região, eixo horizontal, nome, eixo vertical, nome, lado da guia.
const HEAD := [
	["Crânio","width","Largura","length","Comprimento",-1],
	["Olhos","spacing","Distância","lid","Abertura",1],
	["Maçãs","cheek","Volume","orbit","Profundidade",-1],
	["Nariz","nose","Largura","bridge","Ponte",1],
	["Boca","mouth","Largura","lips","Lábios",-1],
	["Maxilar","jaw","Mandíbula","chin","Queixo",1]]
const BODY := [
	["Ombros","shoulders","Largura","delts","Deltoides",-1],
	["Tórax","ribs","Caixa torácica","pecs","Peitorais",1],
	["Braços","biceps","Bíceps","forearms","Antebraços",-1],
	["Cintura","waist","Largura","waist_height","Altura",1],
	["Coxas","quads","Quadríceps","hamstrings","Posteriores",-1],
	["Pernas","calves","Panturrilhas","calf_height","Inserção",1]]
var preview: View
var _actor: Fighter
var _world: GameWorld
var _apply: Callable
var _initial: Dictionary
var _edits := {}
var _face := true
var _index := 0
var _labels := []
var _sliders := []
var _region: Label
var _save: Button
var _redraw: Timer
var _guide: Guides
var _comparing := false
var _drag := -1
var _start: Vector2
var _start_axes: Vector2
var _yaw := 0.0
var _start_yaw := 0.0


class Guides extends Control:
	var pad
	func _draw() -> void:
		pad.paint(self)


static func open(w: GameWorld, actor: Fighter, close_up: bool, accept: Callable):
	if actor == null or UIManager.has_modal() or RealPhotos.needs_silhouette(actor,w):
		return null
	var screen := UIManager.get_viewport().get_visible_rect().size
	var wide := screen.x > 1050 and screen.x > screen.y
	var row := BoxContainer.new()
	row.vertical = not wide
	row.set_meta(&"pc_wide",true)
	row.add_theme_constant_override(&"separation",12)
	var pad = new()
	pad.name = "SculptPad"
	pad.custom_minimum_size.y = clampf(screen.y - (204 if wide else 544),215.0,715.0 if wide else 510.0)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.clip_contents = true
	row.add_child(pad)
	var box := UIKit.vbox(8)
	if wide:
		box.custom_minimum_size.x = 350
		box.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(box)
	pad._setup(w,actor,close_up,accept,box)
	UIManager.show_modal(row,not wide)
	pad._show.call_deferred()
	return pad


func _setup(w: GameWorld, f: Fighter, close_up: bool, accept: Callable, box: VBoxContainer) -> void:
	_actor = f
	_world = w
	_face = close_up
	_initial = VisualIdentity.resolve(f.face_seed,f.look)
	_apply = accept
	preview = View.new()
	add_child(preview)
	preview.setup(w,f,{},0.0,0.0,_face)
	preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_guide = Guides.new()
	_guide.pad = self
	_guide.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_guide)
	_guide.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_guide.queue_redraw)
	mouse_default_cursor_shape = CURSOR_DRAG
	_redraw = Timer.new()
	_redraw.wait_time = 0.085
	_redraw.one_shot = true
	_redraw.timeout.connect(_show)
	add_child(_redraw)
	box.add_child(UIKit.section_header(I18n.t("Modelar em 3D")))
	box.add_child(UIKit.segment([["body","Corpo"],["head","Rosto"]],"head" if _face else "body",_switch))
	box.add_child(UIKit.label(I18n.t("Arraste um ponto para ajustar duas medidas. Arraste a imagem para girar."),"Small",true))
	var regions := UIKit.hbox(6)
	regions.add_child(UIKit.icon_button("back",func(): select_region(_index-1),I18n.t("Região anterior")))
	_region = UIKit.label("","H3")
	_region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	regions.add_child(_region)
	regions.add_child(UIKit.icon_button("forward",func(): select_region(_index+1),I18n.t("Próxima região")))
	box.add_child(regions)
	for i in 2:
		var caption := UIKit.label("","Small")
		_labels.append(caption)
		box.add_child(caption)
		var slider := HSlider.new()
		slider.min_value = -100
		slider.max_value = 100
		slider.step = 1
		slider.custom_minimum_size.y = 36
		slider.value_changed.connect(func(v: float): _set_axis(i,v/100.0))
		_sliders.append(slider)
		box.add_child(slider)
	var opts := UIKit.hbox(6)
	var compare := UIKit.button(I18n.t("Ver antes"),"GhostButton",func(): pass)
	compare.button_down.connect(_compare.bind(true))
	compare.button_up.connect(_compare.bind(false))
	compare.focus_exited.connect(_compare.bind(false))
	opts.add_child(compare)
	opts.add_child(UIKit.button(I18n.t("Restaurar"),"GhostButton",_reset_area))
	var actions := UIKit.hbox(6)
	actions.add_child(UIKit.button(I18n.t("Cancelar"),"GhostButton",UIManager.close_modal))
	_save = UIKit.button(I18n.t("Aplicar"),"PrimaryButton",_commit)
	actions.add_child(_save)
	for row in [opts,actions]:
		for b: Button in row.get_children():
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UIKit.shrink_button(b)
		box.add_child(row)
	select_region(0)


func _switch(mode: String) -> void:
	_face = mode == "head"
	_yaw = 0.0
	select_region(0)
	_show()


func _parts() -> Array:
	return HEAD if _face else BODY


func _value(key: String) -> float:
	return float(_edits.get("an_"+key,_initial[key]))


func select_region(n: int) -> void:
	_index = posmod(n,_parts().size())
	var part: Array = _parts()[_index]
	_region.text = I18n.t(part[0])
	for i in 2:
		var val := roundi(_value(part[1+2*i])*100.0)
		_sliders[i].set_value_no_signal(val)
		_sliders[i].accessibility_name = I18n.t(part[2+2*i])
		_labels[i].text = "%s   %s    %+d" % ["↔" if i == 0 else "↕", I18n.t(part[2+2*i]),val]
	_save.disabled = _edits.is_empty()
	_guide.queue_redraw()


func _set_axis(i: int, amount: float) -> void:
	var axis: String = _parts()[_index][1+i*2]
	var v := snappedf(clampf(amount,-1.0,1.0),0.01)
	if absf(v-float(_initial[axis])) < 0.005:
		_edits.erase("an_"+axis)
	else:
		_edits["an_"+axis] = v
	select_region(_index)
	if _redraw.is_stopped():
		_redraw.start()


func _reset_area() -> void:
	for i in [1,3]:
		_edits.erase("an_"+_parts()[_index][i])
	select_region(_index)
	_show()


func _compare(held: bool) -> void:
	if held != _comparing:
		_comparing = held
		_guide.visible = not held
		_show()


func _show() -> void:
	_redraw.stop()
	preview.show_actor(_world,_actor,{} if _comparing else _edits)
	preview.orbit(_yaw-preview.azimuth,_face)
	_guide.queue_redraw()


func _commit() -> void:
	if not _edits.is_empty() and _apply.is_valid():
		_apply.call(_edits.duplicate(),_face,_yaw)
	UIManager.close_modal()


func _button_center(i: int) -> Vector2:
	var side := int(_parts()[i][5])
	var x := size.x*0.5 + side*minf(size.x*0.5-29.0,size.y*0.47)
	return Vector2(x,size.y*(0.19+0.31*floori(i/2.0)))


func paint(guide: Control) -> void:
	if not is_instance_valid(preview._model) or not is_inside_tree():
		return
	var points: Array = preview._model.get_meta("face_pins" if _face else "body_pins",[])
	var viewport := preview._cam.get_viewport().get_visible_rect().size
	if viewport.x < 5 or viewport.y < 5:
		return
	for i in points.size():
		var anchor := preview._cam.unproject_position(preview._model.to_global(points[i]))*size/viewport
		var button := _button_center(i)
		var hot := i == _index
		var color := Color("#FAC77B") if hot else Color("#E3E6EB")
		var far := absf(_yaw)>1.6 and _face
		if not far and (hot or absf(_yaw)<0.56):
			guide.draw_line(button,anchor,Color("#16191F",0.58),3,true)
			guide.draw_line(button,anchor,Color(color,0.97 if hot else 0.47),1.3,true)
			guide.draw_circle(anchor,4,Color("#121720"))
			guide.draw_circle(anchor,2.5,color)
		guide.draw_circle(button,18,Color("#121720",0.90))
		guide.draw_arc(button,17,0,TAU,40,color,2 if hot else 1,true)
		guide.draw_line(button-Vector2(8,0),button+Vector2(8,0),color,2,true)
		guide.draw_line(button-Vector2(0,8),button+Vector2(0,8),color,2,true)
		if hot:
			guide.draw_arc(button,22,0,TAU,48,Color(color,0.45),2,true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed:
			_start = event.position
			_start_yaw = _yaw
			_drag = -2
			for i in _parts().size():
				if _start.distance_to(_button_center(i)) < 31.0:
					_drag = i
					select_region(i)
					_start_axes = Vector2(_sliders[0].value,_sliders[1].value)*0.01
					break
		else:
			_drag = -1
			if not _redraw.is_stopped():
				_show()
	elif event is InputEventMouseMotion and _drag != -1 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var span: Vector2 = event.position-_start
		if _drag == -2:
			_yaw = wrapf(_start_yaw-TAU*span.x/maxf(size.x,1.0),-PI,PI)
			preview.orbit(_yaw-preview.azimuth,_face)
			_guide.queue_redraw()
		else:
			var gain := maxf(65.0,minf(size.x,size.y)*0.33)
			if absf(span.x)>2.0 or _edits.has("an_"+_parts()[_index][1]):
				_set_axis(0,_start_axes.x+span.x/gain)
			if absf(span.y)>2.0 or _edits.has("an_"+_parts()[_index][3]):
				_set_axis(1,_start_axes.y-span.y/gain)
		accept_event()
