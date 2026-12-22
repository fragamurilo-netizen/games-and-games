extends SubViewport
## Estúdio compartilhado pelo criador e pelo guarda-roupa. O mundo de prévia é
## independente da partida e só desenha quando a peça ou o ângulo muda.

const UI := preload("res://scripts/ui/aurora.gd")
var figure: Node3D
var _lens: Camera3D


func mount(parent: Control, dimensions := Vector2i(488, 634)) -> TextureRect:
	var border := PanelContainer.new()
	border.add_theme_stylebox_override("panel", UI.tile(UI.TILE, UI.EDGE, 0, 0))
	parent.add_child(border)
	var image := TextureRect.new()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2(dimensions)
	border.add_child(image)
	own_world_3d = true
	size = dimensions
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	msaa_3d = Viewport.MSAA_2X
	parent.add_child(self)
	image.texture = get_texture()
	_lens = Camera3D.new()
	_lens.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(_lens)
	_lens.current = true
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = UI.TILE
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("f5f8ff")
	env.ambient_light_energy = 0.65
	_lens.environment = env
	for i in 2:
		var light := DirectionalLight3D.new()
		light.light_color = Color("ffefd9") if i == 0 else Color("92ccff")
		light.light_energy = 1.35 if i == 0 else 0.85
		light.rotation_degrees = Vector3(-28, 32 if i == 0 else -128, 0)
		add_child(light)
	return image


func dress(job: HumanBuilder.BuildJob) -> Node3D:
	if figure:
		figure.free()
	figure = HumanBuilder.assemble(job.take())
	add_child(figure)
	var idle := HumanAnimator.new()
	idle.setup(figure.get_node("esqueleto"), figure.get_meta("j"), 1)
	idle.set_pose("em_pe", 0.0)
	idle.update(0.16)
	return figure


func frame(looks: Dictionary, angle: float, head: bool) -> void:
	if not figure:
		return
	var h := float(looks.get("altura", 1.75))
	figure.rotation.y = angle
	var tall_hair := String(looks.get("cabelo", "")) in ["black", "coque", "cacheado"]
	_lens.size = h * (0.33 if tall_hair else 0.282) if head else h * (1.16 if tall_hair else 1.145)
	_lens.position = Vector3(0, h * (0.94 if tall_hair else 0.923) if head else h * 0.50, 3.0)
	render_target_update_mode = SubViewport.UPDATE_ONCE
