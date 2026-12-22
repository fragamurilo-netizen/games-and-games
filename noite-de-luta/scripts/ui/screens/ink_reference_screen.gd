extends BaseScreen
## Referência descartável. O jogador confirma uma região por vez e pode
## desfazer a aplicação inteira no histórico do editor Visual.
const Study := preload("res://scripts/generation/ink_reference.gd")
const Visual := preload("res://scripts/ui/screens/look_screen.gd")
const DEFAULT_CROP := Rect2(0.095,0.095,0.81,0.81)
const FINISH := ["Original","Gravura","Pontilhado","Marcado"]
const FOCUS := {
	"delt":Vector2(0.267,0.277), "forearm":Vector2(0.319,0.449),
	"neck":Vector2(0.057,0.179), "clav":Vector2(0.101,0.211),
	"pec":Vector2(0.087,0.259), "chest":Vector2(0,0.26), "sternum":Vector2(0,0.295),
	"belly":Vector2(0,0.378), "flank":Vector2(0.127,0.361), "thigh":Vector2(0.138,0.655), "calf":Vector2(0.169,0.831)}
var _actor: Fighter
var _zone := "delt"
var _side := 1.0
var _seed := 0
var _age := 27
var _engine := Study.new()
var _photo: Image
var _texture: ImageTexture
var _region := DEFAULT_CROP
var _sensitivity := 1
var _study := {}
var _spec := {}
var _matches := []
var _overlay := true
var _comparing := false
var _custom := false
var _detail := true
var _page := 0


class Crop extends Control:
	signal edited(rect: Rect2)
	var source: Texture2D
	var mask: Texture2D
	var region: Rect2
	var _index := -1
	var _finger := -1
	var _offset := Vector2.ZERO

	func _frame() -> Rect2:
		var wh := source.get_size()
		var shown := wh * minf((size.x - 24) / wh.x, (size.y - 24) / wh.y)
		return Rect2((size - shown)*0.5,shown)

	func _window() -> Rect2:
		var pic := _frame()
		return Rect2(pic.position + pic.size * region.position,pic.size * region.size)

	func _corners(r: Rect2) -> Array:
		return [r.position,Vector2(r.end.x,r.position.y),Vector2(r.position.x,r.end.y),r.end]

	func _draw() -> void:
		var pic := _frame()
		var box := _window()
		draw_rect(Rect2(Vector2.ZERO,size),UIColors.D_SURFACE)
		draw_texture_rect(source,pic,false)
		for band: Rect2 in [Rect2(pic.position,Vector2(pic.size.x,box.position.y-pic.position.y)),
				Rect2(pic.position.x,box.end.y,pic.size.x,pic.end.y-box.end.y),
				Rect2(pic.position.x,box.position.y,box.position.x-pic.position.x,box.size.y),
				Rect2(box.end.x,box.position.y,pic.end.x-box.end.x,box.size.y)]:
			draw_rect(band,Color(0,0,0,0.55))
		if _index < 0 and mask != null:
			draw_texture_rect(mask,box,false)
		draw_rect(box,UIColors.D_GOLD,false,2.0)
		for point: Vector2 in _corners(box):
			draw_circle(point,11.0,UIColors.D_BG,true,-1,true)
			draw_circle(point,8.0,UIColors.D_GOLD,true,-1,true)

	func _press(pos: Vector2) -> void:
		var box := _window()
		var dist := 36.0
		var corners := _corners(box)
		_index = -1
		for i in 4:
			if pos.distance_to(corners[i]) < dist:
				dist = pos.distance_to(corners[i])
				_index = i
				_offset = corners[i] - pos
		if _index < 0 and _frame().has_point(pos):
			_index = 4
			_offset = box.position-pos if box.has_point(pos) else -box.size*0.5
			_drag(pos)
		queue_redraw()

	func _drag(pos: Vector2) -> void:
		if _index < 0:
			return
		var pic := _frame()
		var p := (pos + _offset - pic.position) / pic.size
		if _index == 4:
			region.position = p.clamp(Vector2.ZERO,Vector2.ONE-region.size)
		else:
			var other: Vector2 = _corners(region)[3 - _index]
			var min_size := (Vector2(28,28)/pic.size).max(Vector2(8,8)/source.get_size()).min(region.size)
			p.x = clampf(p.x,0,other.x-min_size.x) if _index % 2 == 0 else clampf(p.x,other.x+min_size.x,1)
			p.y = clampf(p.y,0,other.y-min_size.y) if _index < 2 else clampf(p.y,other.y+min_size.y,1)
			region = Rect2(p,other-p).abs()
		queue_redraw()

	func _release() -> void:
		if _index >= 0:
			_index = -1
			edited.emit(region)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			if event.pressed and _finger < 0:
				_finger = event.index
				_press(event.position)
			elif event.index == _finger and not event.pressed:
				_finger = -1
				_release()
		elif event is InputEventScreenDrag and event.index == _finger:
			_drag(event.position)
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _finger < 0:
			if event.pressed:
				_press(event.position)
			else:
				_release()
		elif event is InputEventMouseMotion and _finger < 0:
			_drag(event.position)
		else:
			return
		accept_event()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Tatuagem por foto")
	show_nav = false
	fit_content = false
	intro_enabled = false
	_actor = p.actor
	screen_subtitle = _actor.display_name()
	_zone = p.get("zone","delt")
	if _zone not in InkStudio.ZONES or (_actor.is_female() and _zone in InkStudio.COVERED):
		_zone = "delt"
	_side = 1.0 if float(p.get("side",1)) > 0.0 else -1.0
	_age = world().age_of(_actor)
	_seed = FaceGen.features(_actor.face_seed, _actor.eth, _age, _actor.look).ink_seed
	# 3.16: a foto pode vir da busca online (tela de fotos), já aberta.
	if p.get("image") is Image and _photo == null:
		var given: Image = p.image
		if not given.is_empty() and mini(given.get_width(), given.get_height()) >= 64:
			_photo = given.duplicate()
			_texture = ImageTexture.create_from_image(_photo)
			_overlay = true
			_measure.call_deferred(DEFAULT_CROP)


func refresh() -> void:
	var c := reset()
	if _photo == null:
		c.add_child(_view({},minf(UILayout.viewport.y*0.43,content_width()*0.92),false))
		c.add_child(UIKit.section_header(I18n.t("Use uma foto de perto")))
		c.add_child(UIKit.label(I18n.t("Deixe um pouco de pele em volta do desenho. Evite sombras fortes, pelos e roupas no recorte."),"Body",true))
		c.add_child(UIKit.label(I18n.t("O jogo sugere desenhos do catálogo pela forma e pela cor da tinta. A imagem fica no aparelho. Só os ajustes aceitos são salvos."),"Meta",true))
		c.add_child(UIKit.label(I18n.t("JPG, PNG ou WebP · até 24 MB e 25 MP"),"Meta",true))
		footer().add_child(UIKit.button(I18n.t("Escolher foto"),"PrimaryButton",_pick))
	elif _comparing:
		_preview(c)
	else:
		_workspace(c)


func _pick() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		var err := DisplayServer.file_dialog_show(I18n.t("Escolher foto"),"","",false,DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
			PackedStringArray(),func(ok: bool,paths: PackedStringArray,_filter: int):
				if ok and not paths.is_empty() and is_inside_tree():
					_open.call_deferred(paths[0]))
		if err == OK:
			return
	var picker := FileDialog.new()
	picker.title = I18n.t("Escolher foto")
	picker.access = FileDialog.ACCESS_FILESYSTEM
	picker.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	picker.filters = PackedStringArray(["*.png,*.jpg,*.jpeg,*.webp ; Fotos"])
	picker.file_selected.connect(_open)
	picker.visibility_changed.connect(func():
		if not picker.visible:
			picker.queue_free())
	add_child(picker)
	picker.popup_centered_ratio(0.9)


func _open(path: String) -> void:
	if not is_inside_tree() or UIManager.current() != self:
		return
	var photo := Study.read_photo(path)
	if photo == null:
		UIManager.toast(I18n.t("Escolha um JPG, PNG ou WebP de 64 a 10.000 px por lado, até 24 MB e 25 MP."),UIColors.RED)
		return
	_photo = photo
	_texture = ImageTexture.create_from_image(_photo)
	_comparing = false
	_sensitivity = 1
	_overlay = true
	_measure(DEFAULT_CROP)
	scroll().scroll_vertical = 0


func _rotate() -> void:
	_photo.rotate_90(CLOCKWISE)
	_texture = ImageTexture.create_from_image(_photo)
	_measure(Rect2(1.0-_region.end.y,_region.position.x,_region.size.y,_region.size.x))


func _measure(rect: Rect2) -> void:
	_region = rect
	_study = Study.measure(_photo,_region,_sensitivity)
	_suggest()


func _suggest() -> void:
	_matches = _engine.ranked(_study,_zone,_side,_seed,_age)
	if _matches.is_empty():
		_spec.clear()
	else:
		_spec = _study.spec.duplicate()
		_spec.m = _matches[0].m
		_spec.flip = _matches[0].flip
	_page = 0
	_custom = false
	refresh()


func _workspace(c: VBoxContainer) -> void:
	c.add_theme_constant_override("separation",9)
	c.add_child(UIKit.section_header(I18n.t("Enquadre a tatuagem"),I18n.t("Trocar foto"),_pick))
	var image := Crop.new()
	image.source = _texture
	image.region = _region
	image.clip_contents = true
	image.custom_minimum_size.y = clampf(UILayout.viewport.y*0.332,246.0,510.0)
	image.mouse_default_cursor_shape = Control.CURSOR_CROSS
	if _overlay and not _study.is_empty():
		image.mask = ImageTexture.create_from_image(_study.mask)
	image.edited.connect(_measure)
	c.add_child(image)
	var bar := UIKit.hbox(6)
	for pair: Array in [[I18n.t("Girar"),_rotate],[I18n.t("Redefinir"),_measure.bind(DEFAULT_CROP)],
			[I18n.t("Ver foto" if _overlay else "Ver tinta"),func():
				_overlay = not _overlay
				refresh()]]:
		var action := UIKit.button(pair[0],"ChipButton",pair[1])
		action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(action)
	c.add_child(bar)
	var hint := "Arraste os cantos. O verde mostra a tinta detectada." if _overlay else "Arraste o quadro ou ajuste os cantos sobre o desenho."
	if _study.is_empty():
		hint = "Tinta pouco visível. Ajuste o quadro ou aumente a sensibilidade."
	c.add_child(UIKit.label(I18n.t(hint),"Meta",true))
	c.add_child(UIKit.segment([["0",I18n.t("Seletiva")],["1",I18n.t("Normal")],["2",I18n.t("Sensível")]],str(_sensitivity),func(k: String):
		_sensitivity = int(k)
		_measure(_region)))
	var where := UIKit.hbox(8)
	var title := UIKit.section_header(I18n.t("Onde aplicar"))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.add_child(title)
	if _zone not in InkStudio.CENTRAL:
		var sides := UIKit.segment([["1",I18n.t("Esquerda")],["-1",I18n.t("Direita")]],str(int(_side)),func(k: String):
			_side = float(k)
			_suggest())
		sides.custom_minimum_size.x = minf(310.0,content_width()*0.54)
		where.add_child(sides)
	c.add_child(where)
	var regions := UIKit.flow(5)
	var group := ButtonGroup.new()
	for zone: String in InkStudio.ZONES:
		if _actor.is_female() and zone in InkStudio.COVERED:
			continue
		regions.add_child(UIKit.chip(I18n.t(InkStudio.ZONES[zone]),zone == _zone,group,func():
			_zone = zone
			_suggest()))
	c.add_child(regions)
	var next := UIKit.button(I18n.t("Ver sugestões"),"PrimaryButton",_compare)
	next.disabled = _matches.is_empty()
	footer().add_child(next)


func _compare() -> void:
	if _matches.is_empty():
		return
	_comparing = true
	refresh()
	scroll().scroll_vertical = 0


func _result() -> Dictionary:
	return Study.propose(params.get("base_ink", _actor.look.get("ink",{})),_zone,_side,_spec,_actor.is_female())


func _view(changes: Dictionary, height: float, detail: bool) -> Control:
	if _zone == "back":
		var preview := Visual.RigPreview.new()
		var draft := Fighter.from_dict(_actor.to_dict().duplicate(true))
		draft.look.merge(changes,true)
		preview.rig = Rig2D.from_fighter(world(),draft,1.0)
		preview.rig.pose.tw = 32.0 - 66.0 * (1.0 if preview.rig.lead() == "n" else -1.0)
		preview.custom_minimum_size.y = height
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return preview
	var frame := ColorRect.new()
	frame.color = UIColors.D_SURFACE
	frame.custom_minimum_size.y = height
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := BodyView.new()
	# Em enquadramentos que exibem o rosto, aguardar o desenho no mesmo quadro.
	body.live = not detail or _zone in ["neck","clav","chest"]
	body.set_fighter(world(),_actor)
	body.look = _actor.look.merged(changes,true)
	body.look.outfit = 0
	body.ref_cm = _actor.height_cm + 4
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(body)
	var pivot: Vector2 = FOCUS[_zone] if detail else Vector2(0,0.5)
	pivot.x = 0.5 + pivot.x * _side
	frame.resized.connect(func():
		var mag := 4.45 if _zone == "chest" else (6.2 if _zone in ["delt","thigh","calf","forearm"] else 7.55)
		var h := minf(frame.size.y*mag*0.65,frame.size.x*mag) if detail else minf(height,frame.size.x*1.94)
		body.size = Vector2(h*0.48,h)
		body.position = frame.size*0.5 - body.size*pivot)
	return frame


func _preview(c: VBoxContainer) -> void:
	c.add_theme_constant_override("separation",9)
	var title := I18n.t(InkStudio.ZONES[_zone])
	if _zone not in InkStudio.CENTRAL:
		title += " · " + I18n.t("Esquerda" if _side > 0 else "Direita")
	var action := I18n.t("Corpo inteiro" if _detail else "Ampliar") if _zone != "back" else ""
	c.add_child(UIKit.section_header(title,action,func():
		_detail = not _detail
		refresh()))
	var pair := UIKit.hbox(8)
	c.add_child(pair)
	var h := clampf(UILayout.viewport.y*0.267,208,458) if _detail and _zone != "back" else minf(content_width()*0.88,UILayout.viewport.y*0.48)
	for changed in [false,true]:
		var col := UIKit.vbox(6)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(col)
		var label := UIKit.colored(I18n.t("Proposta" if changed else "Atual"),UIColors.D_GOLD if changed else UIColors.D_MUTED,"Caps")
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(label)
		col.add_child(_view({"ink":_result()} if changed else {},h,_detail))
	var recap := UIKit.hbox()
	var sample := TextureRect.new()
	var patch := AtlasTexture.new()
	patch.atlas = _texture
	patch.region = Rect2(_texture.get_size()*_region.position,_texture.get_size()*_region.size)
	sample.texture = patch
	sample.custom_minimum_size = Vector2(82,72)
	sample.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sample.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	recap.add_child(sample)
	var details := UIKit.vbox(2)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_child(UIKit.label(I18n.t(InkStudio.NAMES[_spec.m]),"H3",true))
	var size_label: String = ["Pequena","Média","Grande"][_spec.size]
	var info := "%s  ·  %s  ·  %s" % [I18n.t(InkStudio.TONES[_spec.tone]),I18n.t(FINISH[_spec.finish]),I18n.t(size_label)]
	details.add_child(UIKit.label(info,"Meta",true))
	recap.add_child(details)
	c.add_child(recap)
	c.add_child(UIKit.segment([["art",I18n.t("Desenhos")],["adjust",I18n.t("Ajustes")]],"adjust" if _custom else "art",func(k: String):
		_custom = k == "adjust"
		refresh()))
	if _custom:
		_adjustments(c)
	else:
		_gallery(c)
	var actions := UIKit.hbox()
	footer().add_child(actions)
	actions.add_child(UIKit.button(I18n.t("Rever foto"),"GhostButton",func():
		_comparing = false
		refresh()
		scroll().scroll_vertical = 0))
	var apply := UIKit.button(I18n.t("Aplicar"),"PrimaryButton",_accept)
	apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(apply)


func _gallery(c: VBoxContainer) -> void:
	var nav := UIKit.hbox(4)
	var pages := ceili(_matches.size()/8.0)
	nav.add_child(UIKit.icon_button("back",_browse.bind(-1),I18n.t("Anterior")))
	var line := UIKit.label(I18n.t("Mais próximos") + "  ·  %d/%d" % [_page+1,pages],"Small")
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(line)
	nav.add_child(UIKit.icon_button("forward",_browse.bind(1),I18n.t("Próximo")))
	c.add_child(nav)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	for choice: Dictionary in _matches.slice(_page*8,(_page+1)*8):
		var drawing := _spec.duplicate()
		drawing.m = choice.m
		if choice.m != _spec.m:
			drawing.flip = choice.flip
		var tile := Visual.InkTile.new(InkStudio.piece(_zone,_side,drawing,_seed,_age),choice.m == _spec.m)
		tile.pressed.connect(func():
			_spec = drawing
			refresh())
		grid.add_child(tile)
	c.add_child(grid)


func _browse(direction: int) -> void:
	_page = posmod(_page+direction,ceili(_matches.size()/8.0))
	refresh()


func _adjustments(c: VBoxContainer) -> void:
	c.add_child(UIKit.section_header(I18n.t("Tinta"),I18n.t("Redefinir"),_suggest))
	for field: String in ["tone","finish"]:
		var row := UIKit.flow(5)
		var group := ButtonGroup.new()
		var labels := InkStudio.TONES if field == "tone" else FINISH
		for i in labels.size():
			row.add_child(UIKit.chip(I18n.t(labels[i]),i == _spec[field],group,_edit.bind(field,i)))
		c.add_child(row)
	for field: String in ["size","turn","flip","wear"]:
		var values: Array = {"size":["Pequena","Média","Grande"],"turn":["−15°","0°","+15°"],
			"flip":["Original","Espelhada"],"wear":["Natural","Recente","Desbotada"]}[field]
		var items := []
		for i in values.size():
			items.append([str(i),I18n.t(values[i])])
		c.add_child(UIKit.segment(items,str(int(_spec[field])),func(k: String):
			_edit(field,k == "1" if field == "flip" else int(k))))


func _edit(field: String, value: Variant) -> void:
	_spec[field] = value
	refresh()


func _accept() -> void:
	if not _comparing or _spec.is_empty() or UIManager.current() != self:
		return
	var cb: Callable = params.accept
	var ink := _result()
	UIManager.back()
	cb.call(ink,_zone,_side)
