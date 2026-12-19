extends Control
## Retratos estáticos. Uma única textura RGBA de Portraits para as três
## distâncias da câmera. Só o corpo e a iluminação mudam entre as poses.
## Nenhuma escrita no lutador, nos títulos ou na sequência aleatória do mundo.

enum { FACE, HALF, BELT }
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const ShaderPose := preload("res://assets/portrait/poses/studio_pose.gdshader")
const Raster := preload("res://scripts/ui/components/cage_raster_backdrop.gd")
const ATLAS := ["res://assets/portrait/poses/lean.png", "res://assets/portrait/poses/athletic.png", "res://assets/portrait/poses/power.png"]
# Cada par indica o eixo cervical e a meia largura do pescoço no primeiro
# trecho de 627 px. Ordem por prancha: homem, homem com cinto, mulher, mulher com cinto.
const NECK := [
	[Vector2(314, 57), Vector2(315, 57), Vector2(316, 50), Vector2(309, 49)],
	[Vector2(317, 55), Vector2(311, 55), Vector2(316, 49), Vector2(307, 48)],
	[Vector2(316, 61), Vector2(307, 61), Vector2(317, 55), Vector2(311, 55)],
]
const BASE := [["c28e6b", "c7926b"], ["c08a67", "c48b62"], ["cb906d", "d5956a"]]

var pose := FACE
var hero := false
var key := 0
var texture: Texture2D
var _spec: Dictionary
var _values: Dictionary
var _waiting := false
var _shader: ShaderMaterial


static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)


## A foto pessoal permanece intocada na ficha. O estúdio sempre seleciona
## o avatar do jogo, inclusive para quem tem uma foto no aparelho.
static func generated_spec(w: GameWorld, f: Fighter) -> Dictionary:
	var spec := Portraits.spec_of(w, f)
	if spec.has("photo_path"):
		spec.erase("photo")
		spec.erase("photo_path")
		spec.look = spec.look.duplicate()
		spec.look["studio_pose"] = true
		if Studio.eligible(f, spec.look, RealPhotos.eligible(f, w)):
			if f.is_female() or spec.look.has("fem"):
				spec.look.fem = int(f.is_female())
			spec.procedural = true
	return spec


static func parameters(f: Fighter, spec: Dictionary) -> Dictionary:
	var fem := f.is_female()
	var who := int(spec.look.get("semente", spec.seed))
	var kg := f.natural_kg
	var mass := clampf(inverse_lerp(50, 74, kg) if fem else inverse_lerp(58, 118, kg), 0.0, 1.0)
	var build := Vector4.ZERO
	var pigment := Vector3.ZERO
	var chin := 0.751
	var neck := 0.169 if fem else 0.194
	var muscle := 0.5
	if spec.get("procedural", false):
		var recipe := Studio.recipe(spec)
		pigment = recipe.pigment
		chin = recipe.landmarks.w
		neck = recipe.neck_profile.y
		build = recipe.build
		muscle = recipe.physique.y
		if spec.look.has("body_kg") or spec.look.has("wt"):
			mass = lerpf(mass, recipe.physique.x, 0.49)
	else:
		# Aparências editadas, medidas e desenhos mantêm a cabeça da
		# ficha. O enquadramento do PortraitView centraliza o queixo.
		var face := FaceGen.features(spec.seed, spec.eth, spec.age, spec.look)
		pigment = _rgb(face.skin) * Vector3(0.93, 0.77, 0.68) + Vector3(0.068, 0.052, 0.047)
		build = Vector4(face.dna.neck, face.dna.shoulders, face.dna.slope, face.dna.asym)
		muscle = face.get("muscle", 0.5)
		neck += build.x * 0.012
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([who, "estúdio", "porte"])
	# Faixas parcialmente sobrepostas. Não transformar todo pesado em
	# fisiculturista nem todo peso-palha no mesmo manequim.
	var frame := mass + rng.randf_range(-0.152, 0.152) + (muscle - 0.53) * 0.108
	var plate := 0 if frame < 0.24 else (2 if frame > (0.725 if fem else 0.784) else 1)
	var cm := clampf(float(f.height_cm), 145.0, 220.0)
	var stature := clampf((cm - (165.0 if fem else 177.0)) / 22.0, -1, 1)
	var scale_head := (272.0 if fem else 263.0) - 8.5 * stature + rng.randf_range(-4.5, 4.5)
	var shoulder := 0.973 + 0.086 * mass - 0.037 * stature + 0.042 * build.y + 0.055 * (muscle - 0.45)
	var waist := 0.954 + 0.084 * mass + rng.randf_range(-0.033, 0.033) - 0.03 * stature
	var height := 1.0 + 0.034 * stature + rng.randf_range(-0.020, 0.020)
	var contrast := 0.12 * (muscle - 0.41) + rng.randf_range(-0.07, 0.09)
	return {"who": who, "fem": int(fem), "pigment": pigment, "chin": chin, "neck": neck, "head": scale_head,
		"sheet": plate, "build": Vector4(shoulder, waist, height, contrast), "slope": build.z, "southpaw": f.southpaw,
		"paint": rng.randf_range(0.34, 0.72), "gear": _rgb(spec.gear), "trim": _rgb(spec.trim)}


func setup(w: GameWorld, f: Fighter, mode: int = FACE, preview := false) -> Control:
	_release()
	_spec = generated_spec(w, f)
	if preview:
		_spec.temp = true
	_values = parameters(f, _spec)
	_shader = ShaderMaterial.new()
	_shader.shader = ShaderPose
	_shader.set_shader_parameter(&"bodies", load(ATLAS[_values.sheet]))
	material = _shader
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR
	set_pose(mode)
	if is_inside_tree():
		_retry()
	return self


func set_pose(value: int) -> void:
	pose = clampi(value, FACE, BELT)
	if _values.is_empty():
		return
	var m := _values
	var plate := int(m.sheet)
	var fem := int(m.fem)
	var prize := int(pose == BELT)
	var neck: Vector2 = NECK[plate][fem * 2 + prize]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([m.who, "fotografia", pose])
	var side := -1.0 if rng.randf() < (0.69 if m.southpaw else 0.33) else 1.0
	var roll := rng.randf_range(-0.027, 0.027) + (0.018 * side if prize else 0.0)
	var slope: float = rng.randf_range(-0.043, 0.043) + m.slope * 0.015
	var stance := Vector4(side, roll, slope, rng.randf_range(-12.0, 12.0))
	var light := Vector4(rng.randf_range(-0.115, 0.10), rng.randf_range(0.974, 1.027), rng.randf_range(0.04, 0.16), m.paint)
	var uniforms := {
		"quadrant": Vector2(prize, fem), "plate": plate, "collar": Vector4(m.chin, m.neck, neck.x, neck.y),
		"pigment": m.pigment, "reference": _rgb(Color(BASE[plate][fem])),
		"piping": m.trim, "garment": m.gear, "studio": light, "stance": stance, "build": m.build,
	}
	for k: String in uniforms:
		_shader.set_shader_parameter(k, uniforms[k])
	queue_redraw()


func _enter_tree() -> void:
	_retry()


func _exit_tree() -> void:
	_release()


func _release() -> void:
	if _waiting:
		Portraits.release(key, self)
	_waiting = false
	texture = null


func _retry() -> void:
	if _spec.is_empty() or not is_inside_tree():
		return
	key = Portraits.want(_spec, 220, self)
	texture = Portraits.texture(key)
	_waiting = texture == null
	queue_redraw()


func _on_texture(tex: Texture2D) -> void:
	texture = tex
	_waiting = false
	queue_redraw()


func _draw() -> void:
	if texture == null or texture.has_meta(&"photograph") or size.x < 4.0 or size.y < 4.0:
		return
	# Uma escala isotrópica. Cortes de foto verticais, quadrados e de
	# cartaz nunca alteram a proporção do rosto.
	var head := float(_values.head)
	var crown := head * (float(_values.chin) + 0.033)
	var frame := Vector2(head * 1.14, crown + 0.321 * head)
	if pose != FACE:
		var torso := float(_values.build.z) * (502.0 if pose == BELT else 609.0)
		frame = Vector2(694.0, crown + torso)
		if hero:
			# O cartaz permite estender o cotovelo sob o degradê de leitura.
			# A margem da foto não corta o braço antes do fim do cartaz.
			frame.y = crown + 357.0
	var aperture := 456.0 if hero and pose != FACE else frame.x
	var extent := frame * minf(size.x / aperture, size.y / frame.y)
	var p := (size - extent) * 0.5
	if hero:
		p.y = size.y - extent.y
	_shader.set_shader_parameter(&"crop", Vector4(frame.x, frame.y, crown, head))
	draw_texture_rect(texture, Rect2(p, extent), false)


## Atalho no cartaz e na prévia do editor. O botão recebe callback para
## resolver o rascunho no instante do toque, inclusive durante a comparação.
static func shortcut(cb: Callable) -> Button:
	var b := UIKit.button(I18n.t("3 poses"), "GhostButton", cb, "swap")
	b.name = "StudioPoses"
	b.accessibility_name = I18n.t("Abrir os três retratos de estúdio")
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override(&"font_size", 18)
	b.add_theme_constant_override(&"icon_max_width", 19)
	b.expand_icon = true
	b.clip_text = true
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(118, 52)
	for state: String in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("111319cc") if state == "normal" else Color("9e1829")
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		b.add_theme_stylebox_override(state, style)
		b.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", Color.WHITE)
		b.add_theme_color_override("icon_normal_color" if state == "normal" else "icon_" + state + "_color", Color.WHITE)
	return b


static func open(w: GameWorld, f: Fighter, mode: int = HALF, preview := false) -> void:
	if f == null or UIManager.has_modal():
		return
	var box := UIKit.vbox(10)
	box.name = "StudioSession"
	var title := UIKit.label(f.display_name(), "H2", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(title)
	var stage := Control.new()
	stage.clip_contents = true
	stage.custom_minimum_size.y = clampf(UILayout.viewport.y - 352.0, 188.0, 770.0)
	box.add_child(stage)
	var backdrops := []
	for kind: String in ["vermelho", "dourado"]:
		var image := Raster.layer("res://assets/ui/profile/ficha-%s.jpg" % kind, Color("bdb9bd"))
		if image != null:
			stage.add_child(image)
			image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			backdrops.append(image)
	var pic = new()
	pic.name = "StudioPose"
	pic.setup(w, f, mode, preview)
	stage.add_child(pic)
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var choose := func(value: String):
		var index := int(value)
		pic.set_pose(index)
		if backdrops.size() == 2:
			backdrops[0].visible = index != BELT
			backdrops[0].modulate = Color("796f80") if index == FACE else Color("bdb9bd")
			backdrops[1].visible = index == BELT
	var choices := UIKit.segment([["1", "Meio corpo"], ["0", "Rosto"], ["2", "Cinturão"]], str(mode), choose)
	choose.call(str(mode))
	choices.name = "StudioFrames"
	box.add_child(choices)
	var caption := UIKit.label(I18n.t("Ensaio de estúdio"), "Small")
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(caption)
	box.add_child(UIKit.button(I18n.t("Fechar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(box)
	for button: Button in choices.find_children("*", "Button", true, false):
		if button.button_pressed:
			button.grab_focus.call_deferred()
