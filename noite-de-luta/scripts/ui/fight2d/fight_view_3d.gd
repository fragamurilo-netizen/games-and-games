class_name FightView3D
extends Control
## A mesma luta animada, em 3D: octógono com grade, lona, torcida e luz de arena, câmera de TV
## por fora da grade. Quem decide o movimento é o `FightStage2D` (o "cérebro", escondido aqui
## dentro): ele toca a fila de lances e calcula as poses; esta vista só monta os bonecos 3D a
## partir das juntas de cada quadro, com profundidade (ombros e quadril abertos para os lados).
## Roda no renderizador de compatibilidade (o mesmo do celular).

const R_OCT := 16.8 ## raio do octógono (vértices), em U; o lado plano fica em ARENA + 0.5
const FENCE_H := 7.0
const AthleteDetail := preload("res://scripts/ui/fight2d/arena_face_3d.gd")
const Fibers := preload("res://scripts/ui/fight2d/fibers_3d.gd")
const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const ArenaEffects := preload("res://scripts/ui/fight2d/arena_effects_3d.gd")
const KnuckleShader := preload("res://scripts/ui/fight2d/knuckles.gdshader")

var brain: FightStage2D
var _vp: SubViewport
var _quality: FightQuality
var _target_fps := 60.0
var _cam: Camera3D
var _figs: Array = []
var _effects := ArenaEffects.new()
var _hud: Control
const CeremonyProps := preload("res://scripts/ui/fight2d/ceremony_props_3d.gd")
var _t := 0.0
var _org := Color("#C8102E")
var _cam_pos := Vector3(0, 6, 18)
var _cam_look := Vector3(0, 3, 0)
var _ref_fig: Dictionary = {}
var _venue := Node3D.new()
const VenueDesign := preload("res://scripts/ui/fight2d/venue_design.gd")
var _house: VenueDesign
var _fans := ShaderMaterial.new()
var _aisle: Node3D
var _walk_lights: StandardMaterial3D
var _walk_name: Label3D
var _walk_rim: OmniLight3D
var _walk_last := -1
const WalkoutFlag := preload("res://scripts/ui/fight2d/walkout_flag_3d.gd")
var _flags := {}
var _ground_shadow: Texture2D
## Lados da grade ([peças], centro no chão): os que ficam entre a câmera e a luta somem.
var _fence: Array = []
var _logo := ""
var _cast := {}
var _building: Node3D
var _subjects: Array = []
var _seats: Array[Node3D] = []
var _board: CeremonyProps
var _last_scene := ""
var _scene := ""
var _snap := true


func _ready() -> void:
	# Redimensionar uma janela em escala de canvas nem sempre muda
	# o tamanho lógico do controle, mas muda o número de pixels.
	resized.connect(_resize_surface, CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_resize_surface, CONNECT_DEFERRED)
	_resize_surface()


func _resize_surface() -> void:
	if _vp == null or not is_inside_tree() or size.x < 2.0 or size.y < 2.0:
		return
	var scale_on_screen := get_screen_transform().get_scale()
	var next := _quality.resolution(size, scale_on_screen)
	if _vp.size != next:
		_vp.size = next


func setup(brain_: FightStage2D, org_color: Color = Color("#C8102E"), logo: String = "") -> void:
	brain = brain_
	_org = brain._org if not brain._look.is_empty() else org_color
	_logo = logo
	custom_minimum_size = Vector2(0, 300)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain.set_spatial_view(true)
	brain.custom_minimum_size = Vector2.ZERO
	add_child(brain)
	brain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A pose deve chegar ao esqueleto antes do desenho deste mesmo quadro.
	process_priority = brain.process_priority + 1
	_quality = FightQuality.new(AppSettings.fight_quality)
	if Engine.max_fps > 0:
		_target_fps = minf(_target_fps, Engine.max_fps)
	# O contêiner com stretch fixava a resolução aos pontos da interface.
	# Uma textura independente permite usar os pixels físicos da tela
	# sem redimensionar o placar, as legendas e a área de toque.
	_vp = SubViewport.new()
	_vp.msaa_3d = FightQuality.MSAA[_quality.level]
	_vp.own_world_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	var surface := TextureRect.new()
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.stretch_mode = TextureRect.STRETCH_SCALE
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.texture = _vp.get_texture()
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resize_surface()
	_build_world()
	for i in 2:
		_figs.append(_build_fighter(brain.rigs[i]))
	if brain.ref != null:
		_ref_fig = _build_fighter(brain.ref)
	_effects.setup(_vp)
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_hud.draw.connect(_draw_hud)


func _draw_hud() -> void:
	if is_instance_valid(brain) and brain.get_parent() == self:
		brain.draw_broadcast(_hud, _hud.size)


## Devolve o cérebro para quem vai mostrar a luta de outro jeito.
func release() -> FightStage2D:
	if brain != null and brain.get_parent() == self:
		remove_child(brain)
	brain.set_spatial_view(false)
	brain.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	return brain


# --- Arena ---------------------------------------------------------------------------------

static func _mat(c: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot_y: float = 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	_venue.add_child(mi)
	return mi


## O nome nos acolchoados acompanha o patrocínio da promoção.
func _branding(index: int) -> String:
	var ad := String(brain._ads[index % brain._ads.size()]).strip_edges()
	return ad if not ad.is_empty() else _logo.to_upper()


func _print(word: String, point: Vector3, color: Color, width: float, height: float, parent: Node3D = null) -> Label3D:
	var line := Label3D.new()
	line.font = UfcTv.heavy()
	line.font_size = 100
	line.text = word
	line.modulate = color
	line.outline_size = 0
	line.pixel_size = minf(height / 100.0, width / maxf(1.0, line.font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 100).x))
	line.double_sided = false
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	line.position = point
	(_venue if parent == null else parent).add_child(line)
	return line


## Uma superfície só, com linhas de delimitação na própria trama. As faces seguem
## as mesmas normais da grade, inclusive na jaula de seis lados e no ringue.
func _canvas(radius: float, segments: int, half: float) -> void:
	var edge := brain._mat_edge.darkened(0.65)
	var base := brain._mat_face.darkened(0.35)
	if brain._ufc():
		base = Color("#617C91")
	var accent := _org.lerp(edge, 0.48)
	var ap := radius * cos(half)
	# Queda da luz na lona calculada uma só vez. O centro recebe a
	# reflexão quente do alto e o perímetro entra na luz fria da grade.
	var pool := base * Color(1.025,1.036,1.054)
	var shade := base * Color(0.802,0.867,0.951)
	var rail := base * Color(0.57,0.635,0.741)
	var layers := [
		[0.0, pool], [ap * 0.27, pool], [ap * 0.27, pool],
		[ap * 0.498, base], [ap * 0.498, base], [ap - 5.08, shade], [ap - 5.08, edge],
		[ap - 5.0, edge], [ap - 5.0, shade], [ap - 1.43, rail],
		[ap - 1.43, edge], [ap - 1.24, edge], [ap - 1.24, accent],
		[ap - 1.11, accent], [ap - 1.11, edge], [ap, edge.darkened(0.4)],
		[ap, Color("#111319")], [ap + 3.0, Color("#111319")]]
	var geom := SurfaceTool.new()
	geom.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in segments:
		var a := half * (2 * k - 1)
		var b := a + half * 2.0
		var ends := [Vector3(sin(a), 0, cos(a)), Vector3(sin(b), 0, cos(b))]
		for i in range(0, layers.size(), 2):
			for id: int in [0, 1, 2, 1, 3, 2]:
				var layer: Array = layers[i + (id >> 1)]
				var point: Vector3 = ends[id % 2] * float(layer[0]) / cos(half)
				geom.set_color(layer[1])
				geom.set_normal(Vector3.UP)
				geom.set_uv(Vector2(point.x, point.z) * 0.4)
				geom.add_vertex(point)
	var canvas := _mat(Color.WHITE, 0.93)
	canvas.vertex_color_use_as_albedo = true
	canvas.vertex_color_is_srgb = true
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	canvas.albedo_texture = _canvas_texture()
	if _quality.level >= FightQuality.HIGH:
		canvas.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_add(geom.commit(), canvas, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mark := brain._brand_mat
	var tint := brain._brand_mat_tint
	if brain._league_art != "":
		mark = OrgMarks.league_texture(brain._league_art, false, true)
	elif brain._ufc():
		mark = brain._mark
		tint = Color("#1A1E24") if mark == null else Color.WHITE
	if mark == null:
		mark = brain._package_logo()
		tint = Color("#191A1F") if base.get_luminance() > 0.23 else Color.WHITE
	if mark != null:
		var logo := Sprite3D.new()
		logo.texture = mark
		logo.pixel_size = minf(9.3 / mark.get_width(), 6.5 / mark.get_height())
		logo.modulate = Color(tint, 0.86)
		logo.rotation.x = -PI * 0.5
		logo.position.y = 0.023
		logo.shaded = true
		logo.double_sided = false
		logo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_venue.add_child(logo)
	else:
		var league := _logo if not _logo.is_empty() else "CagePulse MMA"
		var word := _print(league.to_upper(), Vector3.UP * 0.023, Color("#21282C"), 10.5, 3.4)
		word.rotation.x = -PI * 0.5
		word.shaded = true
	var ink := Color("#242B38") if base.get_luminance() > 0.19 else Color("#EFEFE6")
	for k in 8:
		var yaw := PI * 0.25 * k
		var outward := Vector3(sin(yaw), 0, cos(yaw))
		var dist := 7.7 if k % 2 == 0 else 12.3
		var ad := _print(_branding(k), outward * dist + Vector3.UP * 0.021, ink if k % 2 == 0 else edge, 5.6, 1.75)
		ad.rotation = Vector3(-PI * 0.5, yaw if k < 3 or k > 5 else yaw + PI, 0)
		ad.shaded = true


## Luzes nas arquibancadas. Uma única chamada para os celulares e uma para
## cada cor da faixa de LEDs. Nenhuma chamada ao gerador da luta.
func _cluster(node: Node3D, shape: Mesh, material: Material, spots: Array) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = spots.size()
	for i in spots.size():
		var item: Array = spots[i]
		batch.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(item[2])), item[0]))
		batch.set_instance_color(i, item[1])
	var part := MultiMeshInstance3D.new()
	part.multimesh = batch
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(part)
	return part


func _lit(tint: Color) -> StandardMaterial3D:
	var mat := _mat(tint)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	return mat


func _light_rig(rng: RandomNumberGenerator) -> void:
	var spots := []
	for i in roundi(FightQuality.PHONES[_quality.level] * minf(_house.depth, 1.0)):
		var a := rng.randf() * TAU
		var r := R_OCT + 6.0 + rng.randf_range(0.8, 10.7)*_house.depth
		var y := (r - R_OCT - 6) * 0.63 * _house.rise / _house.depth + rng.randf_range(0.9, 2.2)
		var tint := Color("#B7D5FF").lerp(Color.WHITE, rng.randf())
		spots.append([Vector3(sin(a) * r, y, cos(a) * r), tint * rng.randf_range(0.25, 0.95), a])
	var phone := QuadMesh.new()
	phone.size = Vector2(0.105, 0.16)
	var glow := _lit(Color.WHITE)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Em alta qualidade, as telas se movem com as mãos do público.
	if _quality.level < FightQuality.HIGH:
		_cluster(_venue, phone, glow, spots)
	# O conjunto de refletores da galeria compartilha textura e material.
	# A luz difusa é desenhada também no renderizador móvel, sem pós-processar
	# a transmissão, os rostos ou a tipografia do placar.
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.123,0.11,0.067)
	var shell := BoxMesh.new()
	shell.size = Vector3(1.05,0.43,0.35)
	var panels := []
	var bulbs := []
	var lenses := []
	var banks: int = FightQuality.BANKS[_quality.level]
	for k in banks:
		var angle := TAU * (k+0.5) / banks
		var radial := Vector3(sin(angle),0,cos(angle))
		var tangent := Vector3(radial.z,0,-radial.x)
		var point := radial*(22.0 + 9.6 * _house.depth) + Vector3.UP * ((7.67 if k%3!=1 else 5.95) * _house.rise + (1.2 if _house.low_roof() else 0.0))
		var color := _house.light if k%3!=1 else _org.lerp(Color.WHITE,0.14)
		panels.append([point,Color("#0A101C"),angle])
		for n in 5:
			for row in 2:
				var lens := point + tangent*(n-2)*0.18 + Vector3.UP*(row-0.5)*0.17 - radial*0.19
				bulbs.append([lens,color.lightened(0.36),angle])
		lenses.append([point-radial*0.23,color,angle])
	_cluster(_venue,shell,glow,panels)
	_cluster(_venue,lamp,glow,bulbs)
	if not AppSettings.cinema or _quality.level < FightQuality.HIGH:
		return
	var haze := _lit(Color.WHITE)
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.albedo_texture = _halo()
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.render_priority = -2
	var reflection := QuadMesh.new()
	reflection.size = Vector2(9.67,6.26)
	_cluster(_venue,reflection,haze,lenses)


static var _halo_map: ImageTexture


static func _halo() -> ImageTexture:
	if _halo_map:
		return _halo_map
	var img := Image.create(128,128,true,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var p := Vector2(x-63.5,y-63.5)/64.0
			var d := p.length()
			var glow := 0.39*exp(-d*3.2) + 0.94*exp(-d*12.1)
			glow += 0.49*exp(-absf(p.y)*88.0)*exp(-absf(p.x)*2.6)
			glow += 0.14*exp(-absf(p.x+p.y)*50.0)*exp(-d*4.0)
			glow += 0.14*exp(-absf(p.x-p.y)*50.0)*exp(-d*4.0)
			img.set_pixel(x,y,Color(0.81,0.91,1,minf(1.0,glow*(1.0-smoothstep(0.62,1.0,d)))))
	img.generate_mipmaps()
	_halo_map = ImageTexture.create_from_image(img)
	return _halo_map


## O corredor de acesso é separado da arena. A luz de recorte segue o atleta
## e as barras da entrada pulsam na batida da música escolhida para ele.
func _runway(data: Dictionary, who: int) -> void:
	if _aisle == null:
		_aisle = Node3D.new()
		_vp.add_child(_aisle)
		_walk_lights = _lit(Color.WHITE)
		_walk_rim = OmniLight3D.new()
		_walk_rim.omni_range = 10.5
		_aisle.add_child(_walk_rim)
		var floor_mesh := BoxMesh.new()
		floor_mesh.size = Vector3(65, 0.35, 15)
		_building = _aisle
		_part(floor_mesh, _mat(Color("#12141A"), 0.44)).position = Vector3(10, -0.18, 0)
		var panel := BoxMesh.new()
		panel.size = Vector3(65, 3.6, 0.5)
		_part(panel, _mat(Color("#10131D"))).position = Vector3(10, 1.8, -4.9)
		var strip := BoxMesh.new()
		strip.size = Vector3(65, 0.15, 0.28)
		for z: float in [-4.9, 4.9]:
			_part(strip, _walk_lights).position = Vector3(10, 0.08, z)
		_part(strip, _walk_lights).position = Vector3(10, 3.61, -4.72)
		var bar := BoxMesh.new()
		bar.size = Vector3(0.18, 10.0, 0.2)
		var leds := []
		for k in 21:
			var x := float(k) * 2.8 - 20.0
			leds.append([Vector3(x, 5.0, -6.4), Color.WHITE, 0.0])
			leds.append([Vector3(x + 0.36, 5.0, -6.4), Color("#6D7282"), 0.0])
		_cluster(_aisle, bar, _walk_lights, leds)
		var deck := BoxMesh.new()
		deck.size = Vector3(62.0,0.045,1.3)
		_part(deck, _mat(Color("#282A32"),0.53)).position = Vector3(8,0,3.2)
		var lamps := BoxMesh.new()
		lamps.size = Vector3(0.13,0.06,0.7)
		var runway := []
		for i in 58:
			runway.append([Vector3(i - 18,0.053,3.21),Color("#D5DDE9"),0.0])
		_cluster(_aisle, lamps, _walk_lights,runway)
		var rail := BoxMesh.new()
		rail.size = Vector3(65,0.12,0.24)
		_part(rail,_mat(Color("#343D4F"),0.3)).position = Vector3(10,3.72,-4.89)
		_walk_name = _print("", Vector3(-18, 7.0, 0), Color.WHITE, 9.5, 2.1, _aisle)
		_walk_name.rotation.y = PI * 0.5
		var tunnel := BoxMesh.new()
		tunnel.size = Vector3(0.52, 13, 15)
		_part(tunnel, _mat(Color("#070B14"))).position = Vector3(-18.5, 6, 0)
		for k in 7:
			_print(_logo.to_upper(), Vector3(k * 7.5 - 13, 1.84, -4.62), Color.WHITE, 5.2, 1.68, _aisle)
		_building = null
	var color := UIColors.CORNER_RED if who == 0 else UIColors.CORNER_BLUE
	var beat := 0.25 if AppSettings.reduce_motion else brain._wk._pulse()
	_walk_lights.albedo_color = color.lightened(0.075).lerp(Color.WHITE, beat * 0.28)
	_walk_rim.light_color = color.lightened(0.35)
	_walk_rim.light_energy = 2.5 + beat * 1.8
	if _walk_last != who:
		_walk_last = who
		_snap = true
	if _walk_name.text != data.screen_name:
		_walk_name.text = data.screen_name
		_walk_name.pixel_size = minf(0.021, 10.7 / maxf(1.0, _walk_name.font.get_string_size(_walk_name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x))


func _build_world() -> void:
	_vp.add_child(_venue)
	_house = brain.building
	_house.build(_venue, _quality.level)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#040812")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#C0CBDF")
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.87
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.112
	env.adjustment_saturation = 0.947
	if AppSettings.cinema and _quality.level >= FightQuality.BALANCED:
		# A névoa se concentra na arquibancada. Na distância da lona e
		# dos lutadores não altera as cores dos uniformes.
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 25.5
		env.fog_depth_end = 57.0
		env.fog_depth_curve = 1.64
		env.fog_density = 0.35
		env.fog_light_color = Color("#203B67").lerp(_house.seats, 0.54)
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	# O recorte frio separa os ombros da grade. A fonte principal,
	# mais quente e oblíqua, é a única que projeta sombra em tempo real.
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-13, 197, 0)
	rim.light_energy = 0.87
	rim.light_color = Color("#C2DEFF")
	rim.shadow_enabled = false
	_vp.add_child(rim)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-63, 29, 0)
	sun.light_energy = 0.705
	sun.light_color = Color("#FFF1E4")
	sun.shadow_enabled = _quality.level >= FightQuality.BALANCED
	# Nos aparelhos mais simples ficam as sombras de contato dos pés,
	# do corpo e do árbitro. O sol mantém a iluminação sobre a lona.
	if _quality.level == FightQuality.BALANCED:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	elif _quality.level == FightQuality.HIGH:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	else:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		sun.directional_shadow_blend_splits = _quality.level == FightQuality.ULTRA
	sun.directional_shadow_max_distance = 46.0
	sun.shadow_opacity = 0.55
	sun.shadow_bias = 0.046
	sun.shadow_normal_bias = 0.52
	_vp.add_child(sun)
	# Luz baixa de preenchimento para a expressão e o interior da guarda.
	# Só os atletas recebem esta luz, sem clarear a lona ou a torcida.
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-8,-49,0)
	fill.light_energy = 0.22
	fill.light_color = Color("#FFF3EC")
	fill.light_specular = 0.42
	fill.light_cull_mask = 2
	_vp.add_child(fill)
	# A distância até a grade fica constante para todas as geometrias.
	var ropes := brain.ring
	var segments := 4 if ropes else (24 if brain._circle else brain.cage_sides)
	var half := PI / segments
	var apothem := R_OCT * cos(PI / 8.0)
	var radius := apothem / cos(half)
	_canvas(radius, segments, half)
	# Grade: painéis de alambrado, postes pretos e acolchoado em cima.
	var link := _chain_texture()
	var side := 2.0 * radius * sin(half)
	for k in segments:
		var a := 2.0 * half * k
		if ropes:
			var rope_line: Array = []
			var edge := Vector3(sin(a) * apothem, 0, cos(a) * apothem)
			for j in 4:
				var cable := CylinderMesh.new()
				cable.top_radius = 0.084
				cable.bottom_radius = cable.top_radius
				cable.height = side
				cable.radial_segments = 8
				var part := _add(cable, _mat(brain._rope_ink[j]), edge + Vector3.UP * brain._rope_y(j), a)
				part.rotate_object_local(Vector3.FORWARD, PI*0.5)
				rope_line.append(part)
			_fence.append([rope_line,edge])
			var corner := Vector3(sin(a+half),0,cos(a+half)) * radius
			var bolster := BoxMesh.new()
			bolster.size = Vector3(0.9,7.0,0.9)
			var pad_color := UIColors.CORNER_RED if k == 2 else (UIColors.CORNER_BLUE if k == 0 else Color("#15151A"))
			var column := _add(bolster, _mat(pad_color), corner + Vector3.UP * 3.5, a + half)
			_fence.append([[column],corner])
			continue
		var q := QuadMesh.new()
		q.size = Vector2(side, FENCE_H)
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = link
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		fm.uv1_scale = Vector3(side / 0.63, FENCE_H / 0.64, 1)
		fm.albedo_color = Color(0.106, 0.134, 0.168, 0.68)
		fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if _quality.level >= FightQuality.HIGH:
			fm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		var p := _add(q, fm, Vector3(sin(a) * apothem, FENCE_H * 0.5, cos(a) * apothem), a)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pad := _taper(1.0)
		var pm := _add(pad, _mat(Color("#121317"), 0.6), Vector3(sin(a) * apothem, FENCE_H + 0.2, cos(a) * apothem), a)
		pm.rotate_object_local(Vector3.FORWARD, PI * 0.5)
		pm.scale = Vector3(0.59, side, 0.59)
		# Rodapé acolchoado com a faixa da liga.
		var base := BoxMesh.new()
		base.size = Vector3(side, 0.55, 0.4)
		var bm0 := _add(base, _mat(Color("#101116")), Vector3(sin(a) * (apothem + 0.05), 0.27, cos(a) * (apothem + 0.05)), a)
		var stripe := BoxMesh.new()
		stripe.size = Vector3(side, 0.09, 0.42)
		var sm0 := _add(stripe, _mat(_org.darkened(0.1)), Vector3(sin(a) * (apothem + 0.05), 0.5, cos(a) * (apothem + 0.05)), a)
		var wall := [p, pm, bm0, sm0]
		var facing := Vector3(sin(a), 0, cos(a))
		if not brain._circle or k % 2 == 0:
			var rail := _print(_branding(k), facing * (apothem - 0.32) + Vector3.UP * (FENCE_H + 0.2),
				Color("#E8E7E2"), side * 0.63, 0.44)
			rail.rotation.y = a + PI
			wall.append(rail)
		_fence.append([wall, facing * apothem])
		if brain._circle and k % 2 != 0:
			continue
		var va := a + half
		var post := CylinderMesh.new()
		post.top_radius = 0.48
		post.bottom_radius = 0.49
		post.height = FENCE_H + 0.6
		var pc := Color("#101114")
		if k == 3 * segments / 4:
			pc = UIColors.CORNER_RED
		elif k == segments / 4:
			pc = UIColors.CORNER_BLUE
		var pst := _add(post, _mat(pc), Vector3(sin(va) * radius, (FENCE_H + 0.6) * 0.5, cos(va) * radius))
		var axis := Vector3(sin(va), 0, cos(va))
		var ad := _print(_branding(k+1), axis * (radius - 0.5) + Vector3.UP * FENCE_H * 0.53, Color.WHITE, FENCE_H * 0.75, 0.78)
		ad.rotation.y = va + PI
		ad.rotate_object_local(Vector3.BACK, PI * 0.5)
		_fence.append([[pst, ad], axis * radius])
	# Arquibancada: um anel inclinado em volta do octógono, com a torcida sentada (corpo e cabeça).
	var bowl := CylinderMesh.new()
	bowl.top_radius = R_OCT + 5.2 + 12.8 * _house.depth
	bowl.bottom_radius = R_OCT + 5.2
	bowl.height = 6.6 * _house.rise
	bowl.radial_segments = 32
	bowl.cap_top = false
	bowl.cap_bottom = false
	var bowl_m := _mat(Color("#0C0D11"), 1.0)
	bowl_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add(bowl, bowl_m, Vector3(0, bowl.height * 0.5 - 0.6, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var spots: Array = []
	var rows := _house.rows(FightQuality.CROWD_ROWS[_quality.level])
	for row in rows:
		var depth := 6.0 * row / (rows - 1)
		var r := R_OCT + 6.0 + depth * 1.6 * _house.depth
		var cnt := int(TAU * r / 1.15)
		for i in cnt:
			var a := TAU * float(i) / float(cnt) + rng.randf() * 0.02
			if row > 0 and posmod(i, 14) == 0:
				continue
			spots.append([Vector3(sin(a) * r, 0.2 + depth * 0.9 * _house.rise + rng.randf() * 0.46, cos(a) * r), a + rng.randf_range(-0.47,0.47), rng.randf_range(0.83,1.11), rng.randf_range(-0.14,0.14)])
	var n := spots.size()
	_fans.shader = preload("res://scripts/ui/fight2d/stands_3d.gdshader")
	var reactions := PackedColorArray()
	var fans_rng := RandomNumberGenerator.new()
	fans_rng.seed = hash([_house.key, "arquibancada"])
	for spot: Array in spots:
		var row_depth := (Vector3(spot[0]).length() - R_OCT - 6.0) / (10.0 * _house.depth)
		reactions.append(Color(fans_rng.randf(), fans_rng.randf(), fans_rng.randf(), clampf(row_depth, 0.0, 1.0)))
	var person := _house.spectator(false, _quality.level >= FightQuality.HIGH)
	var head_m := _house.spectator(true, _quality.level >= FightQuality.HIGH)
	var skins := [Color("#C99E7C"), Color("#8E6243"), Color("#E0B896"), Color("#5E3D28"), Color("#B5825C")]
	var shirts := [Color("#3A3F4C"), Color("#2B2E38"), Color("#6A2A32"), Color("#27384F"), Color("#8A8D96"), Color("#3E4A3A"), Color("#B5B2AA"), Color("#4A3A52")]
	for part in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = person if part == 0 else head_m
		mm.instance_count = n
		for i in n:
			var s: Array = spots[i]
			var pos: Vector3 = s[0]
			var rot := Basis(Vector3.UP, float(s[1])) * Basis(Vector3.FORWARD, float(s[3]))
			var dim := float(s[2])
			if part == 1:
				pos += rot.y * (0.93 * dim)
			mm.set_instance_transform(i, Transform3D(rot.scaled_local(Vector3.ONE * dim), pos))
			var lum := rng.randf_range(0.13, 0.39) if part == 0 else rng.randf_range(0.18, 0.45)
			lum *= 0.82 + smoothstep(0.68,1.0,sin(float(s[1])*18.0))*0.63
			var c: Color = (shirts[rng.randi() % shirts.size()] if part == 0 else skins[rng.randi() % skins.size()])
			mm.set_instance_custom_data(i, reactions[i])
			# A primeira fila recebe luz refletida da lona. Assentos ao
			# fundo permanecem na tonalidade fria do ginásio.
			var apron := (1.0-reactions[i].a) * (1.0 if part == 1 else 0.5)
			mm.set_instance_color(i, Color(c.r * lum * (0.71+0.32*apron), c.g * lum * (0.88+0.17*apron), c.b * lum * 1.23))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _fans
		mmi.extra_cull_margin = 2.5
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_venue.add_child(mmi)
	# Telões em cima da arquibancada, com o nome do evento e as cores dos dois corners.
	var screen_m := StandardMaterial3D.new()
	screen_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_m.albedo_color = Color(0.05, 0.07, 0.12).lerp(_org, 0.12)
	var screens := [PI] if _quality.level == FightQuality.PERFORMANCE or _house.low_roof() else [PI, PI - 1.05, PI + 1.05]
	for sa: float in screens:
		var sr := 22.0 + 10.4 * _house.depth
		var sq := QuadMesh.new()
		var scale_k := 0.69 if _house.low_roof() else 1.0
		sq.size = Vector2(11.0, 4.6) * scale_k
		var sp0 := Vector3(sin(sa) * sr, 6.0 * _house.rise + 4.0, cos(sa) * sr)
		var smi := _add(sq, screen_m, sp0, sa + PI)
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var frame := BoxMesh.new()
		frame.size = Vector3(11.5, 5.1, 0.3) * scale_k
		_add(frame, _mat(Color("#0A0B0E")), sp0 * 1.01, sa + PI).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var inward := -Vector3(sin(sa), 0, cos(sa))
		for cs in 2:
			var bar := QuadMesh.new()
			bar.size = Vector2(5.2, 0.35) * scale_k
			var bmat := StandardMaterial3D.new()
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.albedo_color = (UIColors.CORNER_RED if cs == 0 else UIColors.CORNER_BLUE)
			var right := Vector3.UP.cross(inward).normalized()
			_add(bar, bmat, sp0 + inward * 0.05 + (Vector3(0, -1.75, 0) + right * (-2.7 if cs == 0 else 2.7)) * scale_k, sa + PI).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mark := brain._package_logo()
		if mark != null:
			var screen := Sprite3D.new()
			screen.texture = mark
			screen.pixel_size = scale_k * minf(7.6 / mark.get_width(), 3.8 / mark.get_height())
			screen.position = sp0 + inward * 0.08 + Vector3(0,0.25,0)
			screen.rotation.y = sa + PI
			_venue.add_child(screen)
			continue
		var sl := Label3D.new()
		sl.text = (_logo if _logo != "" else "CagePulse MMA").to_upper()
		sl.font = UfcTv.heavy()
		sl.font_size = 110
		sl.pixel_size = 0.016 * scale_k
		sl.outline_size = 0
		sl.modulate = Color(0.96, 0.95, 0.92)
		sl.width = 620.0
		sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sl.position = sp0 + inward * 0.08 + Vector3(0, 0.35, 0)
		sl.rotation.y = sa + PI
		_venue.add_child(sl)
	_light_rig(rng)
	# Grid de luz em cima: treliça, refletores acesos, fachos no ar e dois spots no octógono.
	var truss := _mat(Color("#1B1C20"), 0.6)
	for k in 4:
		var bx := BoxMesh.new()
		bx.size = Vector3(26.0, 0.6, 0.6)
		var tb := _add(bx, truss, Vector3(0, 17.0, 0), deg_to_rad(90.0 * float(k)))
		tb.position = Vector3(sin(deg_to_rad(90.0 * float(k))) * 13.0, 17.0, cos(deg_to_rad(90.0 * float(k))) * 13.0)
		tb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lamp := StandardMaterial3D.new()
	lamp.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp.albedo_color = Color(1.0, 0.97, 0.88)
	var beam := StandardMaterial3D.new()
	beam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam.albedo_color = Color(1.0, 0.95, 0.85, 0.016)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.35
	cone.bottom_radius = 4.0
	cone.height = 16.5
	cone.radial_segments = 16
	cone.cap_top = false
	cone.cap_bottom = false
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.4
		var lp := Vector3(sin(a) * 12.5, 16.6, cos(a) * 12.5)
		var lb := BoxMesh.new()
		lb.size = Vector3(0.7, 0.35, 0.7)
		_add(lb, lamp, lp).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k % 2 == 0 and _quality.level >= FightQuality.BALANCED:
			var tgt := Vector3(sin(a) * 4.0, 0, cos(a) * 4.0)
			var cmi := MeshInstance3D.new()
			cmi.mesh = cone
			cmi.material_override = beam
			cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var d := (lp - tgt).normalized()
			var x := d.cross(Vector3.FORWARD).normalized()
			var z := x.cross(d).normalized()
			cmi.transform = Transform3D(Basis(x, d, z), (lp + tgt) * 0.5)
			_venue.add_child(cmi)
	for k in 2:
		var sp := SpotLight3D.new()
		sp.position = Vector3(-9.0 + 18.0 * float(k), 15.0, 2.6)
		sp.spot_range = 32.0
		sp.spot_angle = 35.5
		sp.spot_angle_attenuation = 0.81
		sp.light_energy = 0.57
		sp.light_color = Color("#E2ECFF") if k == 0 else Color("#FFF2E2")
		_vp.add_child(sp)
		sp.look_at_from_position(sp.position, Vector3(-2.8+5.6*k, 0.0, 0.0))
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_cam.near = 0.3
	_cam.far = 400.0
	_cam.current = true
	_vp.add_child(_cam)


## Os dois padrões independem da organização e dos atletas. Trocar de
## câmera ou avançar para o duelo seguinte não exige um novo upload.
static var _canvas_map: ImageTexture
static var _chain_map: ImageTexture
static var _staff_patch: ImageTexture


static func _canvas_texture() -> ImageTexture:
	if _canvas_map != null:
		return _canvas_map
	var weave := Image.new()
	var grain := RandomNumberGenerator.new()
	grain.seed = 2108
	var pixels := PackedByteArray()
	pixels.resize(128 * 128)
	for i in pixels.size():
		var x := i%128
		var y := i/128
		# Sarja cruzada: os fios se alternam e as marcas largas de uso
		# continuam à distância quando a filtragem remove a trama fina.
		var warp := ((x+2*y)%4)/2
		var nap := sin(TAU*((x+y)/128.0))*cos(TAU*((2*x-y)/128.0))
		pixels[i] = clampi(226 + warp*8 + int(nap*5.0) + grain.randi()%24,0,255)
	weave.set_data(128, 128, false, Image.FORMAT_L8, pixels)
	weave.generate_mipmaps()
	_canvas_map = ImageTexture.create_from_image(weave)
	return _canvas_map


## Distintivo de arbitragem. O mesmo desenho segue visível em espelho.
static func _staff_insignia() -> ImageTexture:
	if _staff_patch != null:
		return _staff_patch
	var tile := Image.create(48,48,false,Image.FORMAT_RGB8)
	var thread := Color("#F5E1B1")
	var base := Color("#161A27")
	for y in 48:
		for x in 48:
			var q := Vector2(absf(x-23.5),absf(y-23.5))
			var edge := maxf(maxf(q.x,q.y),.707107*(q.x+q.y))
			var stripe := (q.y<3.5 and q.x<13.5) or (q.y<11.5 and q.x<3.5)
			var c := base
			if absf(edge-19.0)<1.61:
				c = thread
			elif stripe:
				c = Color("#EEECE1") if q.y<3.5 else Color("#D13037")
			tile.set_pixel(x,y,c)
	tile.generate_mipmaps()
	_staff_patch = ImageTexture.create_from_image(tile)
	return _staff_patch


## Alambrado de aço revestido. A filtragem das diagonais reduz o moiré durante panorâmicas.
static func _chain_texture() -> ImageTexture:
	if _chain_map != null:
		return _chain_map
	var s := 32
	var img := Image.create(s, s, true, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for i in s:
		for w in 3:
			img.set_pixel((i + w) % s, i, Color(1, 1, 1, 1))
			img.set_pixel((s - 1 - i + w) % s, i, Color(1, 1, 1, 1))
	img.generate_mipmaps()
	_chain_map = ImageTexture.create_from_image(img)
	return _chain_map


# --- Lutadores ---------------------------------------------------------------------------

## Malhas compartilhadas: cilindros afinando (membros), esfera (músculos, juntas, cabeça), caixa.
var _meshes := {}


func _taper(k: float) -> CylinderMesh:
	var key := "c%.2f" % k
	if not _meshes.has(key):
		var c := CylinderMesh.new()
		c.bottom_radius = 0.5
		c.top_radius = 0.5 * k
		c.height = 1.0
		c.radial_segments = 14
		c.rings = 1
		_meshes[key] = c
	return _meshes[key]


func _sphere() -> SphereMesh:
	if not _meshes.has("s"):
		var m := SphereMesh.new()
		m.radius = 0.5
		m.height = 1.0
		m.radial_segments = 18
		m.rings = 10
		_meshes["s"] = m
	return _meshes["s"]


## Uma forma de couro arredondada com face mais plana nos nós da mão.
## As duas luvas e os dedos compartilham a mesma malha.
func _padded() -> ArrayMesh:
	if not _meshes.has("pad"):
		var cube := BoxMesh.new()
		cube.subdivide_depth = 5
		cube.subdivide_height = 5
		cube.subdivide_width = 5
		var arr := cube.get_mesh_arrays()
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i in pos.size():
			var center := pos[i].clamp(Vector3.ONE * -0.21, Vector3.ONE * 0.21)
			normals[i] = (pos[i] - center).normalized()
			pos[i] = center + normals[i] * 0.29
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_NORMAL] = normals
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
		_meshes.pad = shape
	return _meshes.pad


## Sombra difusa de contato. A sola perde peso conforme o pé deixa o chão.
func _shadow() -> Sprite3D:
	if _ground_shadow == null:
		var texture := GradientTexture2D.new()
		texture.width = 64
		texture.height = 64
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5,0.5)
		texture.fill_to = Vector2(0.5,1.0)
		texture.gradient = Gradient.new()
		var ink := Color("#151321")
		texture.gradient.offsets = PackedFloat32Array([0.0,0.22,0.51,0.81,1.0])
		texture.gradient.colors = PackedColorArray([ink,Color(ink,0.88),Color(ink,0.43),Color(ink,0.075),Color(ink,0)])
		_ground_shadow = texture
	var shadow := Sprite3D.new()
	shadow.texture = _ground_shadow
	shadow.pixel_size = 1.0 / 64.0
	shadow.rotation.x = -PI * 0.5
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.render_priority = 2
	_building.add_child(shadow)
	return shadow


func _contact(node: Sprite3D, pos: Vector3, scale_x: float, scale_z: float, density: float) -> void:
	node.visible = density > 0.01
	if node.visible:
		node.position = Vector3(pos.x,0.048,pos.z)
		node.modulate.a = density
		node.scale = Vector3(scale_x,scale_z,1.0)


## Monta o boneco: o corpo é uma malha contínua com esqueleto (Body3D: tronco, braços, pernas,
## pés, calção e cabeça); por cima vão as peças soltas: luvas com polegar e punho do corner,
## orelhas, olhos, sobrancelhas, nariz, boca, cabelo, barba, corte e inchaço.
func _build_fighter(r: Rig2D) -> Dictionary:
	_building = Node3D.new()
	_vp.add_child(_building)
	var f := {"rig": r, "root": _building}
	var is_ref := r.outfit in ["ref", "polo", "suit", "ring"]
	f["body"] = Body3D.build(r, _building)
	f["walking"] = r.outfit == "walk"
	var skin := _mat(Body3D.skin_tone(r.skin), 0.55)
	var glove := _mat(r.glove, 0.4)
	var band := _mat(r.corner, 0.6)
	var hair := _mat(Color.WHITE, 0.78)
	hair.vertex_color_use_as_albedo = true
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var detail := AthleteDetail.new()
	var face_mat := _mat(Color.WHITE, 0.74)
	face_mat.vertex_color_use_as_albedo = true
	face_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# O traço fino da íris conserva a cor também contra a grade.
	face_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dark := _mat(Color(0.06, 0.05, 0.05), 0.3)
	skin.rim_enabled = true
	skin.rim = 0.3
	skin.rim_tint = 0.5
	f["skin"] = skin
	var sph := _sphere()
	var box := BoxMesh.new()
	var tape := _mat(Color("#DDD9CD"),0.83)
	f.shadow = _shadow()
	f.nl_contact = _shadow()
	f.fl_contact = _shadow()
	if not is_ref:
		var mitt_mat := ShaderMaterial.new()
		mitt_mat.shader = KnuckleShader
		mitt_mat.set_shader_parameter("boxing", r.boxing)
		mitt_mat.set_shader_parameter("base", r.glove)
		f["mitt_m"] = mitt_mat
		for sd: String in ["na", "fa"]:
			if r.boxing:
				f[sd + "_g"] = _part(_padded(), mitt_mat)
				f[sd + "_th"] = _part(sph, glove)
			else:
				f[sd + "_g"] = _part(detail.mitt(r,(-1.0 if sd == "na" else 1.0) * r.dir), mitt_mat)
			f[sd + "_tape"] = _part(_taper(0.97), tape)
			f[sd + "_cuff"] = _part(_taper(1.09), glove)
			f[sd + "_logo"] = _part(box, tape)
			f[sd + "_band"] = _part(_taper(1.0), band)
	else:
		var patch := _mat(Color.WHITE,0.72)
		patch.albedo_texture = _staff_insignia()
		f["badge"] = _part(box, patch)
		f.badge.visible = r.duty in ["arbitro","medico"]
	f["lips"] = _part(detail.mouth(r), face_mat.duplicate())
	for key: String in ["n","f"]:
		var mirror := r.dir * (1.0 if key == "n" else -1.0)
		f["eye_"+key] = _part(detail.eye(r,mirror),AthleteDetail.cornea(r,mirror))
		f["nostril_"+key] = _part(sph,_mat(Body3D.skin_tone(r.skin).darkened(0.54),0.8))
	# Cabelo pelo volume do penteado (HairShape): calota, parte que cai na nuca, coque/rabo.
	var hs: Dictionary = r.hair_shape
	var bun := int(hs.get("bun", 0))
	var loose := bun == HairShape.BUN_TAIL or float(hs.get("back", 0.0)) >= 0.2
	if loose and not r.bald:
		var fibers := ShaderMaterial.new()
		fibers.shader = Fibers.SHADER
		f["hair_back"] = _part(detail.tail(r) if bun == HairShape.BUN_TAIL else detail.nape(r), fibers)
		f.hair_back.extra_cull_margin = 1.45
	var knot: Mesh = detail.knot(r) if bun in [HairShape.BUN_TOP, HairShape.BUN_LOW, HairShape.BUN_PUFFS] else sph
	f["bun"] = _part(knot, hair)
	(f["bun"] as MeshInstance3D).visible = not r.bald and bun in [HairShape.BUN_TOP, HairShape.BUN_LOW, HairShape.BUN_PUFFS]
	f["bun2"] = _part(knot, hair)
	(f["bun2"] as MeshInstance3D).visible = not r.bald and bun == HairShape.BUN_PUFFS
	if not is_ref:
		f["strap"] = _part(sph, _mat(Color("#1A1816")))
		var gold := _mat(Color("#F7BD4B"), 0.25)
		gold.metallic = 0.45
		var belt_plate := CylinderMesh.new()
		belt_plate.top_radius = 0.49
		belt_plate.bottom_radius = 0.54
		belt_plate.radial_segments = 8
		belt_plate.height = 0.13
		f["plate"] = _part(belt_plate,gold)
		f["inlay"] = _part(belt_plate,_mat(Color("#14151D"),0.4))
		f["center"] = _part(belt_plate,gold)
	elif r.duty in ["locutor","reporter"]:
		f["mic"] = _part(_taper(0.75), dark)
		f["mic_flag"] = _part(_padded(),_mat(_org,0.56))
		if r.duty == "locutor":
			f["card"] = _part(box,_mat(Color("#EFEEE5")))
		f["foam"] = _part(sph, dark)
	for element in _building.get_children():
		if element is MeshInstance3D:
			element.layers = 2
	f["phase"] = r.staff_phase + r.height_k * 2.3
	_building = null
	return f


func _part(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	(_building if _building != null else _vp).add_child(mi)
	return mi


static func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, -p.y, z)


## Peça de altura 1 entre dois pontos (o topo da malha fica em `b`), com grossura `w`.
static func _seg(mi: MeshInstance3D, a: Vector3, b: Vector3, w: float, extra: float = 0.0) -> void:
	var d := b - a
	var l := d.length()
	if l < 0.001:
		return
	var y := d / l
	var x := y.cross(Vector3.BACK)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z := x.cross(y).normalized()
	mi.transform = Transform3D(Basis(x * w, y * (l + extra), z * w), (a + b) * 0.5)


## Elipsoide em `c` com eixos (frente, cima, lado) e tamanhos.
static func _ell(mi: MeshInstance3D, c: Vector3, fw: Vector3, up: Vector3, _sd: Vector3, size: Vector3) -> void:
	# Base sempre destra (o lado sai de frente × cima), senão a malha vira do avesso.
	var sd := fw.cross(up).normalized()
	mi.transform = Transform3D(Basis(fw * size.x, up * size.y, sd * size.z), c)


static func _frame(up: Vector3, dir: float) -> Array:
	var u := up.normalized()
	var fw := u.cross(Vector3.BACK) * dir
	if fw.length() < 0.01:
		fw = Vector3.RIGHT * dir
	fw = fw.normalized()
	var sd := fw.cross(u).normalized()
	return [fw, u, sd]


## A articulação mais próxima do cotovelo desenhado que respeita os
## dois comprimentos. A influência diminui no fim da extensão porque
## aí a linha da pancada determina a posição exata do punho.
static func _joint_ik(start: Vector3, hinge: Vector3, end: Vector3, arm: float, fore: float) -> Vector3:
	var delta := end - start
	var distance := delta.length()
	if distance < 0.07:
		return hinge
	var axis := delta/distance
	var h := clampf((arm*arm - fore*fore + distance*distance)/(2.0*distance),0.0,arm)
	var offset := hinge - start
	var pole := offset - axis*axis.dot(offset)
	var radius := sqrt(maxf(0.0,arm*arm-h*h))
	var weight := smoothstep(0.028,0.24,pole.length()) * (1.0 - smoothstep(0.948,1.07,distance/(arm+fore)))
	return hinge.lerp(start + axis*h + pole.normalized()*radius,0.73*weight)


const Contact := preload("res://scripts/ui/fight2d/close_contact_3d.gd")
const StrikeContact := preload("res://scripts/ui/fight2d/strike_contact_3d.gd")
const ShinContact := preload("res://scripts/ui/fight2d/shin_contact.gd")


func _pose_fighter(f: Dictionary, zoff: float = 0.0, pair: Dictionary = {}) -> void:
	var r: Rig2D = f["rig"]
	# A camisa e as mangas usam os ossos da própria malha na entrada.
	if bool(f.walking) != (r.outfit == "walk"):
		f.body.skel.visible = false
		f.body.skel.queue_free()
		f.body = Body3D.build(r, f.root)
		f.walking = r.outfit == "walk"
	var body: Body3D = f["body"]
	var j: Dictionary = r.joints(0.0, 0.0, 1.0) if pair.is_empty() else pair.joints
	# A câmera mede exatamente o esqueleto que acabou de ser desenhado.
	f["joints"] = j
	var Uh: float = j["U"]
	f["depth"] = zoff
	var is_ref := r.outfit in ["ref", "polo", "suit", "ring"]
	if body.mesh_i.material_override == body.mat:
		f["surface"] = ArenaEffects.dress(body,r)
	if not is_ref and not f.walking:
		ArenaEffects.skin(f.surface,r,brain._fx,brain.rigs.find(r))
	var tint := Color.WHITE.lerp(Color(1.0, 0.5, 0.45), r.flash * 0.45 * AppSettings.damage_scale())
	body.mat.albedo_color = tint
	body.mat.roughness = 0.58 - 0.16 * clampf(r.sheen,0.0,1.0)
	var skin: StandardMaterial3D = f["skin"]
	skin.albedo_color = Body3D.skin_tone(r.skin) * tint
	var motion: Motion = pair.get("motion")
	var zz := zoff + float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0))
	if motion != null:
		zz += motion.shift
	var lz := 1.0 + float(r.pose.get("lz", 0.0))
	var az := 1.0 + float(r.pose.get("az", 0.0))
	var sw := body.sw
	var hw := body.hw * lz
	var hip := _v(j["hip"], zz)
	var slip := float(pair.get("slip",0.0))
	var neck := _v(j["neck"],float(pair.get("neck_z",zz + 0.526*slip)))
	var sh := _v(j["sh"], neck.z)
	var waist_pt := _v(j.waist,zz + 0.29*slip*float(pair.get("lean",0.0)))
	if not is_ref:
		f.frame_hip = hip
	var tf := _frame(neck - waist_pt, r.dir)
	var lower := _frame(waist_pt - hip, r.dir)
	var close := 1.0 - smoothstep(0.5,3.7,hip.y)
	_contact(f.shadow, hip.lerp(neck,0.31), 4.66+1.2*close,2.54+0.29*close,0.36+0.23*close)
	var fw: Vector3 = tf[0]
	var up: Vector3 = tf[1]
	var side: Vector3 = Vector3.BACK
	# Tronco: o peito gira mais que o quadril (direto, gancho, chute), a cintura torce no meio.
	var tw := deg_to_rad(float(r.pose.get("tw", 0.0)))
	var rear := r.rear()
	var base := Basis(fw, up, fw.cross(up).normalized())
	var stance := 0.0 if is_ref or not r.plant else 0.33 * smoothstep(1.3,3.0,hip.y)
	var stance_sign := r.dir * (1.0 if rear == "n" else -1.0)
	var phi := stance_sign * (tw - stance + (motion.twist if motion != null else 0.0))
	var bc := Basis(up, phi) * base
	var hips := phi * 0.58 + (stance_sign * motion.pelvis_turn if motion != null else 0.0)
	var bp := Basis(lower[1], hips) * Basis(lower[0],lower[1],lower[2])
	var acting := motion.face if motion!=null else Vector4.ZERO
	var effort := motion.grip if motion!=null else 0.0
	var exhale := motion.release_air if motion!=null else 0.0
	var breath_clock := float(pair.get("breath_clock",_t))
	var breath := 1.0 + (0.012 + r.winded * 0.02) * sin(breath_clock * (2.6 + r.winded * 1.3) + float(f["phase"]))
	breath += effort*0.021 - exhale*0.029
	body.pose_block(Body3D.B_PELVIS, hip, bp)
	body.pose_block(Body3D.B_CHEST, neck, bc, Vector3(breath, 1.0, breath))
	var arm_len := (r.upper_arm + r.forearm) * Uh * r.reach_k
	var thigh_a := Vector4.ZERO
	var resting := not pair.is_empty() and not r.ko
	var head := _v(j["head"], zz + slip) - up * Uh * (0.049 if is_ref else 0.011)
	# O queixo se recolhe sem acompanhar toda a inclinação do tórax.
	# Não neutralizar a reação a uma pancada ou o giro no solo.
	if resting:
		var stable := smoothstep(1.78,3.05,hip.y) * smoothstep(0.51,0.9,up.y)
		stable *= 1.0 - smoothstep(0.043,0.67,maxf(r.wince,r.flash))
		var posture := (head-neck).normalized()
		var inclination := atan2(posture.x*r.dir,posture.y)
		var pitch := lerpf(inclination,clampf(inclination,0.014,0.174),stable*0.81)
		var guide := Vector3(r.dir*sin(pitch),cos(pitch),0)
		var line := neck + guide * neck.distance_to(head)
		head.x = line.x
		head.y = line.y
	if pair.has("receive"):
		pair.receive.head = head
		pair.receive.body = neck.lerp(hip,0.45)
		pair.receive.chest = neck.lerp(hip,0.24)
	for s in 2:
		var zl := 1.0 if s == 0 else -1.0
		var near := r.dir * zl > 0.0
		var sd := "na" if near else "fa"
		# Braço: o ombro acompanha o giro do peito; o soco esticado fecha no centro.
		var z := (sw if near else -sw) * az * cos(phi)
		var s0 := sh + bc * Vector3(0,-0.144 * Uh,zl * sw)
		# A omoplata sobe e avança junto com a guarda.
		var socket := _v(j[sd + "_sh"],s0.z)
		s0 = s0.lerp(socket,0.39)
		var reach := clampf(((j[sd + "_wr"] as Vector2).distance_to(j[sd + "_sh"]) / arm_len - 0.6) / 0.35, 0.0, 1.0)
		var el := _v(j[sd + "_el"], zz + z * (1.03 - 0.39 * reach)) + (s0 - socket) * 0.5
		var wr := _v(j[sd + "_wr"], zz + z * 0.70 * (1.0 - 0.9 * reach))
		if resting:
			var state := r.hand_near if near else r.hand_far
			var face: Vector3 = pair.head
			var opponent: Vector3 = pair.chest
			var flank := 1.0 if near else -1.0
			var projected := wr + (wr-el).normalized() * Uh * 0.289
			var face_gap := Vector2(projected.x-face.x,projected.y-face.y).length()/Uh
			var body_gap := Vector2(projected.x-opponent.x,projected.y-opponent.y).length()/Uh
			# Gancho e direto atingem o plano do alvo. Na pegada o
			# punho contorna o pescoço ou a caixa torácica.
			var force := clampf(state.z,0,1)
			var contact := smoothstep(0.31,0.96,reach) * (1.0-smoothstep(0.5,1.27,minf(face_gap,body_gap)))
			# A luva que errou atravessa o corredor original, sem perseguir a esquiva.
			if motion != null and motion.strike_side == sd.left(1) and not motion.landed and not motion.blocked:
				contact = 0.0
				force = 0.0
			var zone := smoothstep(-0.24,0.24,body_gap-face_gap)
			var aim := lerpf(opponent.z,face.z,zone)
			wr.z = lerpf(wr.z,aim,clampf(force+contact,0.0,1.0))
			var own := Vector2(projected.x-head.x,projected.y-head.y).length()/Uh
			var protect := (1.0 - smoothstep(0.21,0.69,own)) * (1.0-force)
			wr.z = lerpf(wr.z,head.z + flank * Uh*0.602,protect)
			if bool(pair.grapple):
				var grip := clampf(maxf(state.y,1.0-smoothstep(0.2,0.97,minf(face_gap,body_gap))),0.0,1.0)
				wr.z = lerpf(wr.z,aim + flank * Uh * lerpf(0.82,0.505,zone),grip*(1.0-force))
				var wrap := 1.0 - smoothstep(0.49,1.28,Vector2(el.x-opponent.x,el.y-opponent.y).length()/Uh)
				el.z = lerpf(el.z,opponent.z + flank * Uh * 0.917,wrap)
			el = _joint_ik(s0,el,wr,r.upper_arm*Uh*r.reach_k,r.forearm*Uh*r.reach_k)
			if motion != null:
				var chain := motion.arm(r, pair, sd.left(1), s0, el, wr, head)
				if motion._blend > 0.001:
					chain = motion.bridge_arm(r,pair,sd.left(1),s0,el,wr,head,chain)
				Contact.arm(r,pair,near,chain,head)
				if pair.has("aim"):
					StrikeContact.punch(r,pair,sd.left(1),chain)
				s0 = chain[0]
				el = chain[1]
				wr = chain[2]
		if pair.has("receive") and sd.begins_with(r.lead()):
			pair.receive.shoulder = s0
			pair.receive.elbow = el
			pair.receive.wrist = wr
		if is_ref or f.walking:
			# A passada do desenho é lateral. Na câmera frontal o antebraço
			# precisa contornar as costelas em vez de atravessar a camisa.
			var flank := 1.0 if near else -1.0
			var lower_arm := 1.0 - smoothstep(1.35,2.28,(wr-hip).dot(up)/Uh)
			var close_arm := 1.0 - smoothstep(0.43,1.12,absf((wr-hip).dot(fw))/Uh)
			wr.z = lerpf(wr.z,zz + flank*Uh*(0.93+0.12*r.belly),lower_arm*close_arm)
			var lower_elbow := 1.0 - smoothstep(1.63,2.45,(el-hip).dot(up)/Uh)
			el.z = lerpf(el.z,zz + flank*Uh*(1.04+0.09*r.belly),lower_elbow)
		if f.has("mic"):
			if sd == "fa":
				wr.z = zz - 0.135 * Uh
			f[sd+"_hand"] = wr + (wr-el).normalized() * 0.211*Uh
		elif r.outfit == "ring" or r.duty == "promotor":
			f[sd+"_hand"] = wr + (wr-el).normalized() * 0.19*Uh
		var bend := (s0 + wr) * 0.5 - el
		var hint := bend * 4.0 + fw * 0.2 + up * 0.1
		var flex := clampf(1.0 - s0.distance_to(wr) / arm_len, 0.0, 1.0)
		var tension := clampf(float(r.pose.get("flex_"+sd,0.0)),0.0,1.0)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), s0, el, hint, 1.0 + 0.075 * flex + 0.063 * tension + effort*0.046)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), el, wr, hint, 1.0+0.051*effort)
		if not is_ref:
			# Luva de MMA: almofada nos nós dos dedos, dedos dobrados por baixo, polegar e punho.
			var gd := (wr - el).normalized()
			f[sd + "_glove"] = wr + gd * 0.22 * Uh
			var gf := _frame(gd, r.dir)
			var knuckle: Vector3 = gf[0]
			var kit := Uh * clampf(r.hand_size,0.93,1.12) * (1.34 if r.boxing else 1.0)
			var crown := wr + gd * kit * 0.214 + knuckle * kit * 0.034
			f.surface.set_shader_parameter(&"fist_a" if near else &"fist_b",crown)
			if r.boxing:
				_ell(f[sd + "_g"], crown, knuckle, gd, side, Vector3(0.423,0.52,0.455) * kit)
				_ell(f[sd + "_th"], wr + gd * kit * 0.131 - knuckle * kit * 0.145 + side * kit * (0.155 if near else -0.155),knuckle,gd,side, Vector3(0.182,0.285,0.202) * kit)
			else:
				var hand := r.hand_near if near else r.hand_far
				var impact := clampf(hand.z, 0.0, 1.0)
				var spread := clampf(hand.x, 0.0, 1.0) if hand.x >= 0.0 else 0.09 * (1.0 - reach)
				var open := clampf(maxf(spread,0.65*hand.y) * (1.0 - impact), 0.0, 1.0)
				# A palma gira para baixo no direto e volta para o rosto na guarda.
				var twist := (0.649 + 0.248 * open) * (1.0 - reach) * (-r.dir if near else r.dir)
				knuckle = knuckle.rotated(gd, twist)
				var mitt: MeshInstance3D = f[sd + "_g"]
				mitt.set_blend_shape_value(0,open)
				_ell(mitt,wr,knuckle,gd,side,Vector3(1.0 + 0.061 * impact,1.0 - 0.093 * impact,1.0)*kit)
				crown = wr + (gd * 0.146 - knuckle * 0.065) * kit
			_ell(f[sd + "_logo"], crown + knuckle * kit * 0.212,knuckle,gd,side,Vector3(0.012,0.042,0.112)*kit)
			_seg(f[sd + "_cuff"], wr - gd * kit * 0.26, wr + gd * kit * 0.047, kit * 0.347)
			_seg(f[sd + "_band"], wr - gd * kit * 0.227, wr - gd * kit * 0.068, kit * 0.39)
			_seg(f[sd + "_tape"], wr - gd * kit * 0.314, wr - gd * kit * 0.236, kit * 0.347)
		# Perna: o quadril gira menos; a perna que sobe (chute, joelhada) fecha para o centro.
		var ld := "nl" if near else "fl"
		var lsg := 1.0 if ld.begins_with(rear) else -1.0
		var lfo := fw * sin(tw * 0.6) * hw * lsg
		var lzv := (hw if near else -hw) * cos(tw * 0.6)
		var h0 := hip + bp * Vector3(0, 0, zl * body.hw * minf(lz, 1.25))
		var rise := clampf(((j[ld + "_an"] as Vector2).y * -1.0 - (-(j["hip"] as Vector2).y - 3.2 * Uh)) / (2.6 * Uh), 0.0, 1.0)
		var kn := _v(j[ld + "_kn"], zz + lzv * 1.05 * (1.0 - 0.5 * rise)) + lfo
		var an := _v(j[ld + "_an"], zz + lzv * (1.0 - 0.8 * rise)) + lfo
		var toe := _v(j[ld + "_toe"], zz + lzv * (1.0 - 0.8 * rise) + signf(lzv) * 0.12 * Uh * (1.0 - rise)) + lfo
		if r.plant and r._fbase_ok:
			# A perna de apoio mantém a profundidade do passo do próprio rig.
			var lift_off := smoothstep(0.13,0.89,minf(an.y,toe.y)/Uh)
			var lock := (1.0 - clampf(float(r._free_w[ld]),0.0,1.0)) * (1.0 - lift_off)
			var planted := zoff + float(r.feet_depth[ld]) + float(r.pose.get("zz",0.0))
			var dz := clampf(planted-an.z,-1.46*Uh,1.46*Uh)*lock
			kn.z += dz*0.48
			an.z += dz
			toe.z += dz
			an.x -= lfo.x * lock
			toe.x -= lfo.x * lock
		# Na guarda fechada as duas coxas do atleta por baixo ficam
		# por fora da cintura do adversário. Os pés podem cruzar atrás.
		if pair.get("guard",false):
			var closed := 1.0-smoothstep(0.58,2.05,hip.y/Uh)
			var outward := (1.0 if near else -1.0)*Uh
			kn.z = lerpf(kn.z,zz+outward*0.951,closed)
			an.z = lerpf(an.z,zz+outward*0.687,closed)
			toe.z = lerpf(toe.z,zz+outward*0.403,closed)
		if motion != null:
			var stride := motion.leg(r, pair, ld.left(1), h0, kn, an, toe)
			if pair.has("aim"):
				ShinContact.spatial(r,pair,ld.left(1),h0,stride)
			if float(pair.get("closure",0.0)) > 0.001:
				Contact.guard(r,pair,near,h0,stride)
			kn = stride[0]
			an = stride[1]
			toe = stride[2]
		if pair.has("receive") and ld.begins_with(r.lead()):
			pair.receive.hip = hip
			pair.receive.knee = kn
			pair.receive.ankle = an
		# Conservar o comprimento do pé mesmo durante um pivô.
		var toe_dir := (toe-an).normalized()
		toe = an + toe_dir * 0.55 * Uh
		if an.y < 0.175 * Uh and kn.y > 0.76*Uh:
			# Na transferência de peso o antepé encosta antes do calcanhar.
			var load := 1.0 - smoothstep(0.0,0.175*Uh,an.y)
			toe.y = lerpf(toe.y,0.0,load)
		# Um único decalque de custo fixo por pé. Encurta no pivô,
		# acompanha a ponta do pé e gira com a mudança de base.
		if not is_ref:
			f[ld + "_foot"] = toe.lerp(an, 0.38)
		var heel_load := 1.0-smoothstep(0.045,0.38,an.y/Uh)
		var toe_load := 1.0-smoothstep(0.018,0.28,toe.y/Uh)
		var pad := an.lerp(toe,0.44+0.45*(toe_load-heel_load))
		var grounded := 1.0-smoothstep(0.042,0.58,minf(an.y,toe.y)/Uh)
		var footprint: Sprite3D = f[ld+"_contact"]
		var width := 0.94 + 0.73*minf(heel_load,toe_load)+0.48*(1.0-grounded)
		_contact(footprint,pad,width*Uh,(0.63+0.32*(1.0-grounded))*Uh,0.795*grounded)
		footprint.rotation = Vector3(-PI*0.5,atan2(-toe_dir.z,toe_dir.x),0.0)
		var lhint := (kn - (h0 + an) * 0.5) * 4.0 + fw * 0.2
		if not is_ref and not f.walking:
			var axis := Rig2D.DrapeMotion.leg_axis(r.pose,ld,h0,kn)
			if s==0:
				thigh_a = axis
			else:
				Rig2D.DrapeMotion.bind_panels(f.surface,r,Uh,thigh_a,axis,up)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), h0, kn, lhint,1.0+0.048*float(r.pose.get("quad_"+ld,0.0)))
		body.pose_limb(Body3D.side_bone(s, Body3D.P_SHIN), kn, an, lhint)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FOOT), an, toe, kn - an)
	var depth := 0.92 * Uh * (0.88 + 0.12 * r.chest_k)
	var chest_c := neck - up * Uh * 0.6
	if is_ref:
		_ell(f["badge"], chest_c + up * Uh * 0.1 + fw * depth * 0.5 + side * sw * 0.5, fw, up, side, Vector3(0.05, Uh * 0.28, Uh * 0.36))
	if f.has("strap"):
		var belt := r.belt > 0.05
		f.strap.visible = belt
		f.plate.visible = belt
		f.inlay.visible = belt
		f.center.visible = belt
		if belt:
			var waist := hip + up * Uh * 0.52
			var facing := (fw*0.62+side).normalized()
			_pose_belt(f, waist, facing, up, Uh)
		elif f.has("relief"):
			f.relief.visible = false
	if f.has("mic"):
		var hand: Vector3 = f.fa_hand
		var mouth := head + fw * 0.46 * Uh - up * 0.26 * Uh
		var mic_dir := (mouth - hand).normalized()
		var tip := hand + mic_dir * clampf(hand.distance_to(mouth)-0.12*Uh,0.23*Uh,0.56*Uh)
		_seg(f.mic,hand-mic_dir*0.33*Uh,tip,0.133*Uh)
		f.mic_flag.position = tip - mic_dir * 0.16 * Uh
		f.mic_flag.scale = Vector3(0.25,0.18,0.25)*Uh
		f.foam.position = tip
		f.foam.scale = Vector3.ONE * 0.27 * Uh
		if f.has("card"):
			var note: Vector3 = f.na_hand
			_ell(f.card,note + up * 0.17*Uh,fw,up,side,Vector3(0.42,0.46,0.043)*Uh)
	# O queixo acompanha o pescoço, com uma pequena correção de guarda:
	# quem está de pé mantém os olhos no oponente enquanto o peito gira.
	if not is_ref:
		f.frame_head = head
	var hfr := _frame(head-neck,r.dir)
	var hu: Vector3 = hfr[1]
	var turn := clampf(phi * 0.13,-0.13,0.13)
	if motion != null:
		turn += motion.turn_head
	if resting:
		var foe: Vector3 = pair.head
		var distance := maxf(0.48,Vector2(foe.x-head.x,foe.y-head.y).length())
		var look_at_foe := clampf(atan2(head.z-foe.z,distance)*r.dir,-0.38,0.38)
		turn += look_at_foe * (1.0 - 0.65 * r.wince)
	if _scene == "entrada":
		turn -= 0.14
	var hf: Vector3 = Basis(hu,turn) * hfr[0]
	var lateral := hf.cross(hu).normalized() * r.dir
	var head_scale := AthleteAnatomy.cranial_scale(r.face)
	var hr := Uh * head_scale
	body.pose_block(Body3D.B_HEAD, head, Basis(hf, hu, hf.cross(hu).normalized()),Vector3.ONE * head_scale)
	if not is_ref and not f.walking:
		Rig2D.DrapeMotion.crown(f.surface,r,hr,body.rest_pos[Body3D.B_HEAD].y,hf,hu)
	# A direção da pupila vem do eixo local da cabeça e da posição
	# amostrada do adversário, inclusive quando se volta no replay.
	var aim: Vector3 = pair.get("head",head+hf*3.0*hr)
	var eye_side := lateral*r.dir
	var strain := clampf(.64*r.effort+.59*effort+.53*acting.x,0.,1.)
	var recoil := clampf(maxf(r.wince,acting.w),0.,1.)
	var blink := 1.0 if r.ko else clampf(maxf(r.blink,recoil*.974)+strain*.136+r.winded*.071,0.,1.)
	blink = maxf(blink,acting.w*0.96)
	var edema := 0.0 if is_ref else ArenaEffects.edema(r)
	for ek: String in ["n","f"]:
		var facing := 1.0 if ek == "n" else -1.0
		var out := lateral * facing
		var separation := clampf(float(r.face.get("eye_dx",0.434)) * 0.355,0.137,0.176) * body.skull
		var ep := head + (hf * 0.359 + hu * (body.eyes-0.003) + out * separation) * hr
		var look := (hf+out*.393).normalized()
		var eye: MeshInstance3D = f["eye_"+ek]
		var swell := edema * (0.611 if ek == "n" else 0.048)
		ep += (look*0.019 + hu*0.004)*swell*hr
		var close_lid := lerpf(blink,1.0,swell)
		var target := (aim-ep).normalized()
		var focus := clampf(target.dot(eye_side)*.048,-.018,.018)
		var elevation := clampf(target.dot(hu)*.038,-.007,.011)
		var pupil := Vector4(focus-r.dir*facing*.003,elevation+.0027,close_lid,swell)
		(eye.material_override as ShaderMaterial).set_shader_parameter("focus",pupil)
		eye.set_blend_shape_value(0,close_lid)
		_ell(eye,ep,look,hu,lateral, Vector3.ONE*hr)
		var nostril := head + (hf * (0.45) + hu * (body.nose.y-0.026) + out * body.nose.z*0.578)*hr
		_ell(f["nostril_"+ek],nostril,hf,hu,lateral,Vector3(0.023,0.014,0.028)*hr)
	var opening := clampf(maxf(r.talk,r.gasp)+r.winded*0.26+r.effort*0.23,0.0,1.0)
	opening = clampf(maxf(opening,0.56*exhale+0.39*acting.z)*(1.0-0.37*acting.y),0.0,1.0)
	var mouth_y := clampf(float(r.face.get("mouth_y",0.575)) * 0.494,0.266,0.314)
	var lip := head+(hf*.438-hu*(mouth_y+exhale*.005))*hr
	if not is_ref:
		(f.surface as ShaderMaterial).set_shader_parameter("expression",Vector4(strain,recoil,opening,r.winded))
	var snarl := clampf(.141*r.smirk+.049*recoil+.02*strain,-.11,.11)
	var labial_axis := hu.rotated(hf,r.dir*snarl*.62)
	var lips: MeshInstance3D = f.lips
	lips.set_blend_shape_value(0,opening)
	var lip_load := 0.0 if is_ref else maxf(r.face_marks.w,0.0)*AppSettings.damage_scale()
	_ell(lips,lip+hf*lip_load*0.009*hr,hf,labial_axis,lateral,Vector3(1.+lip_load*.18,1.+lip_load*.46-strain*.079,1.+strain*.051-opening*.06)*hr)
	if not is_ref:
		var mark := clampf(r.glove_blood,0.0,0.82) if AppSettings.injuries == 0 else 0.0
		(f.mitt_m as ShaderMaterial).set_shader_parameter("transfer",mark)
		var wet := r.local_flow(3) if AppSettings.injuries == 0 and r.sites.size() == 4 else 0.0
		(lips.material_override as StandardMaterial3D).albedo_color = Color.WHITE.lerp(Color("#923453"),lip_load).lerp(Color("#A30919"),wet)
	# A base do penteado é presa ao crânio. O comprimento solto responde à inércia.
	var hs: Dictionary = r.hair_shape
	if not r.bald and not hs.is_empty():
		var bun := int(hs["bun"])
		if f.has("hair_back"):
			Fibers.update(f.hair_back,r,hr,head,hf,hu,neck,waist_pt)
		if bun == HairShape.BUN_TOP:
			var puff := bool(hs["curly"])
			Fibers.knot(f.bun,r,head,hf,hu,hr,hu*(0.62 if puff else 0.562)-hf*0.18,0.301 if puff else 0.19)
		elif bun == HairShape.BUN_LOW:
			Fibers.knot(f.bun,r,head,hf,hu,hr,-hf*0.489-hu*0.105,0.192)
		elif bun == HairShape.BUN_PUFFS:
			var sv := hf.cross(hu).normalized()
			var knot := hu*0.467-hf*0.061
			Fibers.knot(f.bun,r,head,hf,hu,hr,knot+sv*0.31,0.254)
			Fibers.knot(f.bun2,r,head,hf,hu,hr,knot-sv*0.31,0.254,-1.0)


## Monta cada participante só na primeira aparição. Os atores usam as mesmas
## juntas da transmissão e ficam fora da árvore de desenho quando saem de cena.
func _guest(rig: Rig2D, depth: float, walking := false) -> Dictionary:
	if not _cast.has(rig):
		_cast[rig] = _build_fighter(rig)
	var fig: Dictionary = _cast[rig]
	fig.root.visible = true
	if not walking:
		_pose_fighter(fig, depth)
	return fig


func _walk_pose(fig: Dictionary, gait: Dictionary, lt: float, entry: String, z: float) -> void:
	var r: Rig2D = fig.rig
	var keep := [r.pose, r.dir, r.px, r.plant]
	var ph := Walkout._phase(gait,lt)
	r.pose = Walkout.pose_at(ph, gait.sty, entry, lt)
	if gait.has("role"):
		brain._wk._team_pose(r.pose, gait.role, lt, brain._wk.cast[brain._wk.who()].pole)
	r.dir = 1.0
	r.plant = false
	r.px = -10.8 + float(gait.k) * (brain._wk._gx(gait, ph) - float(gait.x0)) + float(gait.off)
	_pose_fighter(fig, z)
	var who := brain._wk.who()
	var team: Dictionary = brain._wk.cast[who]
	var own := entry == "bandeira"
	if (own or (gait.get("role","") == "aide" and team.pole)) and team.f.nation != "":
		if not _flags.has(who):
			var cloth := WalkoutFlag.new()
			_aisle.add_child(cloth)
			cloth.setup(team.f.nation,own)
			_flags[who] = cloth
		var pole: WalkoutFlag = _flags[who]
		pole.visible = true
		pole.carry(_v(fig.joints.fa_wr,z-0.25),lt)
	r.pose = keep[0]
	r.dir = keep[1]
	r.px = keep[2]
	r.plant = keep[3]


func _pair_targets() -> Array:
	var targets := []
	var heads := []
	var cue := brain.motion_cue()
	var state := cue if not cue.is_empty() else brain.st
	var clinch := String(state.get("pos","solto")) in ["chao","clinch"]
	for i in 2:
		var rig: Rig2D = _figs[i].rig
		var j := rig.joints(0.0,0.0,1.0)
		var z := float(rig.pose.get("zz",0.0)) + float(rig.pose.get("orbit",0.0))
		var guard := String(state.get("pos","")) == "chao" and int(state.get("top",-1)) != i and String(state.get("g","")) == "guarda"
		var motion := Motion.new()
		var fade := Motion.bridge_weight(cue) if cue.has("previous") else 0.0
		var carry := j.duplicate() if fade>0.0 else {}
		motion.sample(rig, j, i, cue)
		motion.ready(rig,brain.rigs[1-i],i,cue,j)
		if fade > 0.0:
			var prior := Motion.new()
			Motion.restore_exit(rig,carry,cue.previous,i,Vector3(0,0,1))
			prior.sample(rig,carry,i,cue.previous)
			prior.ready(rig,brain.rigs[1-i],i,cue.previous,carry)
			Motion.bridge_joints(j,carry,fade)
			motion.bridge_spatial(prior,fade)
		z += motion.shift
		var front: Vector2 = j[rig.lead() + "l_kn"]
		var lane := 1.0 if rig.lead() == "n" else -1.0
		targets.append({"joints":j,"grapple":clinch,"motion":motion,"guard":guard,"slip":motion.slip,
			"breath_clock":float(cue.rhythm[i]) if cue.has("rhythm") else _t,
			"own":_v((j.neck as Vector2).lerp(j.waist,0.51),z + motion.slip * 0.36),
			"pelvis":_v(j.hip,z),"lead_thigh":_v(front.lerp(j.hip,0.32),z + lane * 0.42 * j.U)})
		heads.append(_v(j.head,z + motion.slip))
	var gap: Vector3 = heads[0]-heads[1]
	var radius := 0.419*(float(targets[0].joints.U)+float(targets[1].joints.U))
	var delta := sqrt(maxf(0.0,radius*radius-gap.x*gap.x-gap.y*gap.y))
	var slide := clampf(delta-absf(gap.z),0.0,0.81)*0.5
	# Em uma troca de eixo o deslocamento cruza o centro gradualmente.
	slide *= 2.0*smoothstep(-0.304,-0.018,gap.z)-1.0
	for i in 2:
		var offset := slide if i == 0 else -slide
		targets[i].slip += offset
		targets[i].head = heads[1-i] - Vector3.BACK * offset
		targets[i].chest = targets[1-i].own
		targets[i].thigh = targets[1-i].lead_thigh
		targets[i].hips = targets[1-i].pelvis
		targets[i].foe_u = targets[1-i].joints.U
	Contact.prepare(targets,brain.rigs,state)
	return targets


func _pose_belt(f: Dictionary, waist: Vector3, facing: Vector3, up: Vector3, unit: float) -> void:
	if not f.has("relief"):
		f.relief = CeremonyProps.relief(f.root, _logo.to_upper())
	var right := up.cross(facing)
	f.relief.visible = true
	f.relief.transform = Transform3D(Basis(right,up,facing).scaled(Vector3.ONE*unit),waist)
	f.strap.visible = true
	_ell(f.strap, waist, facing, up, right, Vector3(1.35,0.68,1.71)*unit)
	for i in 3:
		var piece: MeshInstance3D = [f.plate,f.inlay,f.center][i]
		piece.visible = true
		var width := 1.0 - 0.205 * i
		_ell(piece,waist + facing * (0.65+i*0.061)*unit,up,facing,right,Vector3(width,1.0,width*1.26)*unit)


func _stage_cast() -> void:
	for fig: Dictionary in _cast.values():
		fig.root.visible = false
	for seat in _seats:
		seat.visible = false
	if _board != null:
		_board.visible = false
	var walk := brain._walk_on()
	_venue.visible = not walk
	if _aisle != null:
		_aisle.visible = walk
	var live := not brain.in_replay()
	var corner := brain._between and not brain._ended and live
	var check := brain.inspecting() if live else -1
	_scene = "luta"
	_subjects = _figs
	if not _ref_fig.is_empty():
		_ref_fig.root.visible = not walk and not brain._loc_on() and not corner
		if _ref_fig.root.visible:
			var back := 1.25 if brain._ended else 4.21
			if check >= 0:
				back = 0.15
			elif brain._intro_p() >= 0.54:
				back = 1.64
			_pose_fighter(_ref_fig, -back)
	if walk:
		var who := brain._wk.who()
		for pole: WalkoutFlag in _flags.values():
			pole.visible = false
		var data: Dictionary = brain._wk.cast[who]
		_runway(data, who)
		_scene = "entrada"
		_figs[1 - who].root.visible = false
		_figs[who].root.visible = true
		var lt := brain._wk.local_t()
		_walk_pose(_figs[who], data.walker, lt, data.ent, 0.0)
		_subjects = [_figs[who]]
		_walk_rim.position = Vector3(float(_figs[who].joints.hip.x) - 2.3, 7.3, -3.0)
		for g: Dictionary in data.crew:
			var fig := _guest(g.rig, -2.0, true)
			var lane := -2.0-float(g.lift)*3.0
			if g.role == "aide":
				lane = 1.27
			elif g.role == "security":
				lane -= smoothstep(3.5,5.0,lt)*1.32
			elif g.role == "coach":
				lane += 1.58 * smoothstep(3.21,4.68,lt)
			_walk_pose(fig, g, lt, "equipe", lane)
		return
	# Amostra os dois esqueletos antes de aplicar qualquer correção de
	# profundidade. A transmissão e a reprise usam a mesma pose do lance.
	# O replay de um desfecho ainda tem as duas poses gravadas, embora
	# o estado ao vivo já tenha encerrado o combate.
	var paired := _figs.size() == 2 and not brain._loc_on() and not corner and (not brain._ended or not live)
	var contacts := _pair_targets() if paired else []
	var first := StrikeContact.prepare(contacts)
	for slot in _figs.size():
		var i := 1-slot if first == 1 else slot
		var fig: Dictionary = _figs[i]
		fig.root.visible = not brain._loc_on()
		_pose_fighter(fig,0.0,contacts[i] if paired else {})
	if not live:
		return
	var intro := brain._intro_p()
	if brain.announcer != null and (brain._loc_on() or (intro >= 0.135 and intro < 0.55) or brain.reading_verdict()):
		var host := _guest(brain.announcer, 0.0 if brain._loc_on() else -4.0)
		if brain._loc_on():
			_scene = "locutor"
			_subjects = [host]
		elif brain.reading_verdict() and brain._ann < 2.42:
			_scene = "leitura"
			_subjects = [_figs[0], _figs[1], host]
	if intro >= 0.0 and intro < 0.44 and not brain._loc_on():
		var active := FightStage2D._intro_who(intro)
		_scene = "azul" if active == 1 else "vermelho"
		_subjects = [_figs[active]]
		if check == active and not _ref_fig.is_empty():
			_scene = "revista"
			_subjects.append(_ref_fig)
	elif intro >= 0.54 and not _ref_fig.is_empty():
		_scene = "instrucoes"
		_subjects = [_figs[0], _ref_fig, _figs[1]]
	if brain._ann >= 3.33 and brain._ann < 6.3 and brain._winner in [0,1] and brain._ended:
		_scene = "vitoria"
		_subjects = [_figs[brain._winner]]
	if brain.promoter != null and brain._ann >= 0.0 and brain._ann < 7.2:
		var official := _guest(brain.promoter, -1.0)
		if brain._ann_belt and brain._winner in [0,1] and brain._ann < 3.03:
			# Uma única peça viaja das palmas para a cintura. Só os
			# nós visuais se deslocam, sem antecipar o título no estado.
			var carrier: Vector3 = (official.na_hand+official.fa_hand)*0.5
			var champ: Dictionary = _figs[brain._winner]
			var unit := float(champ.joints.U)
			var fit := smoothstep(2.36,3.03,brain._ann)
			var direction := Vector3(float(champ.rig.dir)*0.62,0,1).normalized()
			var dest := _v(champ.joints.hip,0.0) + Vector3.UP * unit*0.52
			_pose_belt(champ, carrier.lerp(dest,fit), Vector3.BACK.lerp(direction,fit).normalized(),Vector3.UP,unit)
	if brain._iv != null and brain._iv.active():
		_scene = "entrevista"
		_subjects = [_figs[brain._iv.side], _guest(brain._iv.rep, -0.8)]
	if corner:
		_scene = "intervalo"
		var focus := brain._focus if brain._focus in [0,1] else (0 if brain._bt < 4.8 else 1)
		if brain._medical_side >= 0:
			focus = brain._medical_side
		var pair := [_figs[focus]]
		for i in brain.coaches.size():
			var trainer: Rig2D = brain.coaches[i]
			if i != brain._medical_side and absf(trainer.px) < 15.5:
				var coach := _guest(trainer, -1.35)
				if focus == i:
					pair.append(coach)
			if float(brain._seated[i]) > 0.02:
				_seat(i)
		if pair.size() > 1:
			_subjects = pair
		if brain._girl_live and brain.girl != null:
			var presenter := _guest(brain.girl, 2.1)
			_round_sign(presenter)
			if brain._girl_cam:
				_scene = "round"
				_subjects = [presenter]
	if brain._medical_side >= 0 and (corner or brain._method == "medical") and brain._ann <= 0.2:
		brain._pose_doctor()
		_scene = "medico"
		_subjects = [_figs[brain._medical_side], _guest(brain.doctor, -0.6)]


func _seat(i: int) -> void:
	while _seats.size() <= i:
		var index := _seats.size()
		var seat := Node3D.new()
		_vp.add_child(seat)
		_seats.append(seat)
		seat.position.x = (-1.0 if index == 0 else 1.0) * (FightStage2D.ARENA - 2.4)
		_building = seat
		var pad := _part(_taper(1.0), _mat(UIColors.CORNER_RED if index == 0 else UIColors.CORNER_BLUE))
		CeremonyProps.corner(seat, -1.0 if index == 0 else 1.0, UIColors.CORNER_RED if index == 0 else UIColors.CORNER_BLUE)
		pad.scale = Vector3(1.38, 0.18, 1.38)
		pad.position.y = 1.59
		for k in 4:
			var base := Vector3(cos(PI * k / 2.0), 0.0, sin(PI * k / 2.0))
			_seg(_part(_taper(1.0), _mat(Color.SILVER)), base * 0.59, base * 0.4 + Vector3.UP * 1.56, 0.08)
		_building = null
	_seats[i].visible = true


func _round_sign(fig: Dictionary) -> void:
	if _board == null:
		_board = CeremonyProps.new()
		_vp.add_child(_board)
		_board.prepare(_org)
	_board.visible = true
	_board.hold(fig, brain._girl_n, brain.round_total())


# --- Direção de TV ---------------------------------------------------------------------------

## Planos: aberto (geral alto), lateral (na altura da cintura, por fora da grade), fechado (perto
## e de lado) e de cima (no chão mostra bem quem está por cima). Corta de plano a cada poucos
## segundos, corta para o fechado no knockdown e no fim, e enquadra a dupla inteira sozinho
## (cabeça e pés sempre dentro).
const SHOTS := {
	"aberto": {"yaw": 0.22, "pitch": 13.0, "pad": 1.31},
	"lateral": {"yaw": -0.15, "pitch": 6.0, "pad": 1.24},
	"fechado": {"yaw": 0.48, "pitch": 8.0, "pad": 1.0},
	"cima": {"yaw": 0.1, "pitch": 64.0, "pad": 1.3},
	"replay1": {"yaw": -0.7, "pitch": 4.0, "pad": 1.25},
	"replay2": {"yaw": 1.0, "pitch": 10.0, "pad": 1.05},
}
var _live_distance := 0.0
var _shot := "aberto"
var _shot_left := 6.0
var _shot_n := 0
var _last_kd := false
var _shot_age := 0.0
var _last_ground := false


func _pick_shot() -> String:
	var ground := String(brain.st.get("pos", "solto")) == "chao"
	_shot_n += 1
	var seq: Array = ["cima", "fechado", "aberto", "cima", "lateral"] if ground else ["aberto", "lateral", "fechado", "aberto", "fechado", "lateral"]
	return String(seq[_shot_n % seq.size()])


func _bbox() -> AABB:
	var box := AABB()
	var first := true
	for f: Dictionary in _subjects:
		var r: Rig2D = f["rig"]
		var j: Dictionary = f["joints"]
		var depth := float(f.depth) + float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0))
		for k: String in ["hip", "head", "neck", "na_wr", "fa_wr", "nl_an", "fl_an", "nl_kn", "fl_kn"]:
			var p := _v(j[k], depth)
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
	return box.grow(0.66)


# Projeta os apoios, a cabeça e as luvas já corrigidos pela animação. Os
# cantos vazios da caixa dos dois atletas não devem afastar a câmera.
const FRAME_RADII := {"frame_head": 0.66, "frame_hip": 0.74, "na_glove": 0.43,
	"fa_glove": 0.43, "nl_foot": 0.34, "fl_foot": 0.34}


func _follow_pair(delta: float, cut: bool, yaw: float, aspect: float) -> void:
	var wide := _shot == "aberto"
	var close := _shot == "fechado"
	var still := AppSettings.reduce_motion
	var travel := 0.0 if still else smoothstep(0.15, 3.7, _shot_age)
	var safe: bool = brain._rt < brain._wide_until or brain.st.pos == "chao" or _last_kd
	# Tripé alto no plano geral. A lateral acompanha a entrada na curta
	# distância com uma panorâmica e uma aproximação lenta.
	var pitch := deg_to_rad(10.0 if wide else (4.7 if close else 6.8))
	if still:
		pitch = deg_to_rad(7.0)
		yaw = 0.0
	else:
		yaw += (0.102 if wide else -0.078) * travel
		yaw += clampf(brain._pan_lead * 0.062, -0.06, 0.06)
	var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var up := axis.cross(right)
	var aim: Vector3 = (_figs[0].frame_hip + _figs[1].frame_hip) * 0.5
	var crown := 0.0
	var floor_y := INF
	for f: Dictionary in _figs:
		var h := float(f.rig.height_k)
		crown = maxf(crown, float(f.frame_head.y) + 0.64*h)
		floor_y = minf(floor_y, minf(f.nl_foot.y, f.fl_foot.y))
	aim.y = (crown + floor_y) * 0.5
	if brain._score_visible():
		aim.y -= (crown - floor_y) * 0.028
	if not still:
		aim.x += brain._pan_lead * 0.69
	var blend := 1.0 if cut else 1.0 - exp(-7.4 * delta)
	_cam_look = _cam_look.lerp(aim, blend)
	var fill := 0.82 if wide else (0.945 if close else 0.903)
	if still or safe:
		fill = 0.84
	elif not wide:
		fill += 0.022 * travel
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var distance := 0.0
	for f: Dictionary in _figs:
		for key: String in FRAME_RADII:
			var p: Vector3 = f[key] - _cam_look
			var radius := float(FRAME_RADII[key]) * float(f.rig.height_k)
			var height := (absf(p.dot(up)) + radius) / fill
			var width := (absf(p.dot(right)) + radius) / (aspect * 0.91)
			distance = maxf(distance, p.dot(axis) + maxf(height, width) / tv)
	# Só abre o necessário para proteger a silhueta. A volta é bem
	# mais lenta, para que o zoom não pulse a cada jab.
	if cut or _live_distance <= 0.0:
		_live_distance = distance
	else:
		_live_distance = maxf(distance, lerpf(_live_distance, distance, 1.0 - exp(-2.45 * delta)))
	_cam_pos = _cam_look + axis * _live_distance


func _direct(delta: float) -> void:
	var cut := _snap or _scene != _last_scene
	_last_scene = _scene
	_snap = false
	var rep := brain.in_replay()
	var box := _bbox()
	var want := _shot
	if _scene in ["entrada","azul","vermelho","vitoria","medico","round"]:
		want = "fechado"
	elif _scene in ["locutor", "entrevista", "intervalo", "revista", "leitura", "instrucoes"]:
		want = "lateral"
	elif rep:
		want = "replay1" if brain.replay_take() == 0 else "replay2"
	elif brain._ended:
		want = "fechado"
	else:
		var kd: bool = String(brain._act.get("type", "")) == "kd"
		if kd and not _last_kd:
			want = "fechado"
			_shot_left = 3.0
		_last_kd = kd
		_shot_left -= delta
		var ground := String(brain.st.get("pos", "solto")) == "chao"
		if ground and not _last_ground and not kd and box.size.y < 7.0:
			want = "cima"
			_shot_left = 3.55
		elif (_shot_left <= 0.0 and (brain._act.is_empty() or float(brain._act.get("p", 0)) > 0.94)) or (_shot == "cima" and not ground) or _shot.begins_with("replay"):
			want = _pick_shot()
			_shot_left = 4.5 + float(_shot_n % 3) * 1.5
		_last_ground = ground and box.size.y < 7.0
	if want != _shot:
		_shot = want
		cut = true
	_shot_age = 0.0 if cut else _shot_age + delta
	var sp: Dictionary = SHOTS[_shot]
	var c := box.get_center()
	var yaw := float(sp["yaw"])
	if _shot == "aberto":
		yaw += brain._azimuth
	elif _shot == "replay2":
		yaw += minf(_shot_age,3.5) * 0.055
	if AppSettings.reduce_motion:
		yaw = 0.0
	var pitch := deg_to_rad(float(sp["pitch"]))
	# O locutor, a entrada e o anúncio de cada canto têm planos separados.
	# Afastar na passagem do nome para a ficha mostra a arena antes do toque.
	var portrait := _scene in ["entrada","azul","vermelho","locutor","vitoria"]
	var framed_height := 0.0
	if portrait:
		var star: Dictionary = _subjects[0]
		var r: Rig2D = star.rig
		var hp := _v(star.joints.head,float(star.depth)+float(r.pose.get("zz",0.0))+float(r.pose.get("orbit",0.0)))
		var movement := 0.0 if AppSettings.reduce_motion else smoothstep(0.2,3.4,_shot_age)
		if _scene == "entrada":
			yaw = 1.15 - 0.27 * movement
			framed_height = (8.9 - 3.9*movement) * r.height_k
		elif _scene == "locutor":
			yaw = 1.94 + 0.27*movement
			framed_height = (7.46-0.33*movement) * r.height_k
		elif _scene == "vitoria":
			# Filmar do lado do campeão evita que o ombro do adversário
			# esconda a entrega do cinturão e deixa a luva no quadro.
			yaw = -r.dir * (0.34 - 0.19*movement)
			# Guardar tanto a luva quanto a placa do cinturão acima do resultado.
			framed_height = (8.86-0.31*movement if brain._ann_belt else 8.16-0.94*movement) * r.height_k
		else:
			yaw = r.dir * (0.83+0.16*movement)
			framed_height = (6.8-1.6*movement) * r.height_k
		pitch = 0.012
		var headroom := 0.105 if _scene in ["locutor","vitoria"] else 0.207
		if _scene == "vitoria" and brain._ann_belt:
			headroom = 0.152
		if _scene == "entrada" and _walk_last in _flags:
			var carrier: WalkoutFlag = _flags[_walk_last]
			if carrier.visible:
				headroom = 0.035
				framed_height = maxf(framed_height,9.8*r.height_k)
		c = hp + Vector3(0.12*r.dir,-framed_height*headroom,0.0)
	elif _scene == "round":
		# A placa acompanha o eixo das palmas. A câmera respeita o topo
		# real do objeto e abre espaço para os pés sem afastar o elenco.
		yaw = 0.0 if AppSettings.reduce_motion else 0.08 * brain._girl_side()
		pitch = 0.04
		box = box.expand(_board.position + Vector3.UP * 1.01)
		c = box.get_center()
	elif _scene in ["revista", "instrucoes"]:
		yaw = -0.24 * brain.ref.dir if _scene == "instrucoes" and not AppSettings.reduce_motion else 0.0
		pitch = 0.024
		framed_height = maxf(8.84 if _scene == "instrucoes" else 6.9, box.size.x * 1.2 / maxf(0.6,_vp.size.x/float(_vp.size.y)))
		c.y = box.end.y - framed_height * (0.47 if _scene == "instrucoes" else 0.39)
	elif _scene == "leitura":
		yaw = signf(brain._ann_c + 0.01) * 0.12
		pitch = 0.015
		c.y += 0.5
	elif _scene in ["entrevista","medico"]:
		framed_height = maxf(6.2,box.size.x*0.8)
		c.y = box.end.y - framed_height*0.4
	elif not AppSettings.reduce_motion:
		yaw += sin(_shot_age * 0.34) * 0.053
	var pad := maxf(float(sp["pad"]), 1.16)
	var aspect := maxf(0.5, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))
	var live := _scene == "luta" and not brain.boxing and not rep and not brain._ended
	if live and _shot != "cima" and not _last_ground and box.size.y > 5.5:
		_cam.fov = 25.0
		_follow_pair(delta, cut or _live_distance <= 0.0, yaw, aspect)
		return
	# No retorno à lente aberta, preserve a escala aparente antes de
	# interpolar a posição. Assim o início da queda não salta de zoom.
	if _live_distance > 0.0:
		var ratio := tan(deg_to_rad(_cam.fov * 0.5)) / tan(deg_to_rad(16.0))
		_cam_pos = _cam_look.lerp(_cam_pos, ratio)
	_cam.fov = 32.0
	_live_distance = 0.0
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var dirv := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	# Tamanho da dupla visto deste ângulo.
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var upv := dirv.cross(right).normalized() * -1.0
	var hw := 0.0
	var hh := 0.0
	for i in 8:
		var corner := box.get_endpoint(i) - c
		hw = maxf(hw, absf(corner.dot(right)))
		hh = maxf(hh, absf(corner.dot(upv)))
	var dist := maxf(hh * pad / tv, hw * pad / (tv * aspect))
	# Leva em conta a profundidade de cada extremo no frustum, também nos chutes.
	for i in 8:
		var edge := box.get_endpoint(i) - c
		var span := maxf(absf(edge.dot(upv)), absf(edge.dot(right)) / aspect)
		dist = maxf(dist, edge.dot(dirv) + span * 1.06 / tv)
	if framed_height > 0.0:
		dist = framed_height / (2.0*tv)
	elif _scene == "round":
		dist *= 1.0 + 0.11 * (1.0-smoothstep(0.2,1.58,_shot_age))
	elif brain._score_visible():
		# A dupla fica acima do relógio, mesmo no chão.
		c.y -= minf(0.54,box.size.y * 0.041)
		dist *= 1.025
	dist = clampf(dist, 5.5, 52.0)
	var tgt := c + dirv * dist
	tgt.y = maxf(tgt.y, 0.8)
	var speed := 12.0 if _scene == "entrada" else 6.2
	var k := 1.0 if cut else 1.0 - exp(-speed * delta)
	_cam_pos = _cam_pos.lerp(tgt, k)
	_cam_look = _cam_look.lerp(c, k)


# --- Quadro --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if brain == null or _figs.is_empty() or not is_visible_in_tree():
		return
	if _quality.sample(delta, _target_fps):
		_resize_surface()
	_t += delta
	_fans.set_shader_parameter(&"reaction", brain.audience_cue())
	_stage_cast()
	_direct(delta)
	var shake := Vector3.ZERO if AppSettings.reduce_motion else Vector3(sin(_t * 70.0), cos(_t * 53.0), 0) * brain._shake * 0.25
	_cam.look_at_from_position(_cam_pos + shake, _cam_look + shake * 0.5)
	var cflat := Vector3(_cam_pos.x, 0, _cam_pos.z)
	var lflat := Vector3(_cam_look.x, 0, _cam_look.z)
	var outside := cflat.length() > R_OCT * 0.8
	for fs: Array in _fence:
		var ctr: Vector3 = fs[1]
		# Teste no plano da própria grade evita mostrar a coluna em primeiro
		# plano quando a luta encosta numa lateral ou no canto do ringue.
		var hide := outside and cflat.dot(ctr.normalized()) > R_OCT * 0.79 and ctr.dot(cflat-lflat) > 0.0 and _cam_pos.y < FENCE_H + 6.0
		for m: Node3D in fs[0]:
			if m.visible == hide:
				m.visible = not hide

	_effects.frame(brain._fx,brain.stains)
	_hud.queue_redraw()
