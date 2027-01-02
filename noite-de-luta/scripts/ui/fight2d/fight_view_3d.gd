class_name FightView3D
extends Control
## A mesma luta animada, em 3D: octógono com grade, lona, torcida e luz de arena, câmera de TV
## por fora da grade. Quem decide o movimento é o `FightStage2D` (o "cérebro", escondido aqui
## dentro): ele toca a fila de lances e calcula as poses; esta vista só monta os bonecos 3D a
## partir das juntas de cada quadro, com profundidade (ombros e quadril abertos para os lados).
## Roda no renderizador de compatibilidade (o mesmo do celular).

## Raio dos vértices da jaula, em U; o lado plano fica em `brain.bounds` + 0,5. Vem do tamanho real
## de cada local (`ArenaBowl`): 30 pés no octógono grande, 25 no Apex.
var _oct := 16.8
const LineUp := preload("res://scripts/ui/fight2d/cage_lineup.gd")
## Alto da tela da grade. Com a proteção acolchoada por cima dá a altura oficial, 1,75 m da lona.
const FENCE_H := ArenaBowl.FENCE_TOP * ArenaBowl.METER - 0.55
## Recuo do tubo que prende a lona embaixo da grade, para fora da tela.
const SILL := 0.07
const CanvasArt := preload("res://scripts/ui/fight2d/canvas_art.gd")
const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const CanvasShadows := preload("res://scripts/ui/fight2d/canvas_shadows.gd")
const ArenaEffects := preload("res://scripts/ui/fight2d/arena_effects_3d.gd")

var brain: FightStage2D
var _vp: SubViewport
var _quality: FightQuality
var _target_fps := 60.0
var _cam: Camera3D
var _scope: BodyScope
var _figs: Array = []
var _effects := ArenaEffects.new()
var _hud: Control
const CeremonyProps := preload("res://scripts/ui/fight2d/ceremony_props_3d.gd")
var _t := 0.0
var _dt := 0.0
var _org := Color("#C8102E")
var _cam_pos := Vector3(0, 6, 18)
var _cam_look := Vector3(0, 3, 0)
var _ref_fig: Dictionary = {}
var _venue := Node3D.new()
## O prédio em volta da jaula, na régua dele (`ArenaBowl.HALL`). Gira junto com `_venue`.
var _hall: Node3D
const VenueDesign := preload("res://scripts/ui/fight2d/venue_design.gd")
var _house: VenueDesign
var _bowl: ArenaBowl
var _bowl_mats: Array[ShaderMaterial] = []
var _fans := ShaderMaterial.new()
var _people: CrowdPeople # as primeiras filas em 3D
var _press: ShaderMaterial
var _lamps: Array[SpotLight3D] = []
var _wire_mat: ShaderMaterial
var _surface_mat: ShaderMaterial
var _floor_art: CanvasArt # a pintura da lona (anel, placas, patrocínio)
var _arena_load := preload("res://scripts/ui/fight2d/arena_load_3d.gd").new()
var _aisle: WalkSet3D
## A chegada ao ringue depois do corredor (escada, cordas ou portão, saudação e canto).
var _entry: RingEntry3D
## O painel da grade em que fica o portão do corredor: peças, rodapé e a serralheria que monta a porta aberta.
var _gateway := {}
## O último teste da grade tirou o painel do portão da frente da lente.
var gate_hidden := false
var _shell: Array[ShaderMaterial] = []
var _env: Environment
var _sun: DirectionalLight3D
var _rim: DirectionalLight3D
var _fill: Array[DirectionalLight3D] = []
## Luz da luta: a treliça acende a jaula de cima e o prédio fica no escuro, como na transmissão. O
## refletor principal desenha o músculo pela sombra. A luz fria recorta os ombros e as laterais
## preenchem as sombras no rosto sem apagar o relevo do corpo.
const FILL := 0.27
const KEY := 1.54
const RIM := 0.74
const AMBIENT := 0.235
## Refletores laterais da treliça, durante a luta e na entrada, quando só a jaula fica acesa.
const LAMPS := 0.62
const LAMPS_WALK := 1.2
## Quanto da luz geral chega às arquibancadas e aos camarotes durante a luta.
const HOUSE := 0.37
## Com a luta rolando a arquibancada fica no escuro e só a jaula aparece acesa, como na transmissão.
const HOUSE_SPILL := 0.55
var _dimmed := -1
## Imagem avançada do PC (Forward+): ganhos de luz e refletores com sombra. No GL os ganhos valem 1.
var _adv := ArenaRender.advanced()
var _pc: ArenaRender
var _g_key := ArenaRender.KEY if _adv else 1.0
var _g_rim := ArenaRender.RIM if _adv else 1.0
var _g_fill := ArenaRender.FILL if _adv else 1.0
var _g_amb := ArenaRender.AMBIENT if _adv else 1.0
var _g_lamps := ArenaRender.LAMPS if _adv else 1.0
var _grade: ShaderMaterial
var _color := preload("res://scripts/ui/fight2d/arena_grade.gd").new()
var _surface: TextureRect
## O filtro e a câmera da Oficina (os do jogador ou os da competição).
var _walk_light := false # a casa apagada das entradas
var _feed := FilterFeed.new()
var _kit := CameraHand.new(ROTATION)
## "j": a Oficina ensaia a câmera de quem joga, sem ninguém no controle.
var rehearse := ""
## Quanto da imagem é de transmissão (1) ou limpa de jogo (0), e a exposição da câmera neste instante.
var _air := -1.0
var _iris := 1.0
var _lens: ShaderMaterial
var _shutter := preload("res://scripts/ui/fight2d/fight_shutter.gd").new()
var _exposed := false
var _walk_last := -1
var _ref_back := 0.0
var _ref_loose := 0.0
var _ref_apart := 0.0
var _ref_aim := Vector3.ZERO
## Passos do árbitro: `_ref_on` só vale durante a montagem dele; o peso solta os pés para a corrida da parada.
var _ref_steps := RefSteps.new()
var _ref_on := false
var _ref_turned := false
var _ref_cross := Vector2.ZERO
var _mount := Vector3.ZERO
var _ref_foot := 0.0
var _ref_sink := 0.0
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
const ArenaBoard := preload("res://scripts/ui/fight2d/arena_board_3d.gd")
var _screens: Array[ArenaBoard] = []
var _jumbo: Jumbotron3D
var _board: CeremonyProps
var _last_scene := ""
var _scene := ""
var _show_lights := preload("res://scripts/ui/fight2d/show_lights.gd").new()
## Projetores da arena e as deixas de luz de quem dirige cenas próprias (`cue_lights.gd`).
var cues := CueLights.new(self)
var _snap := true
## Os ajustes de imagem desta luta, item por item (`view_tuning.gd`).
var tune := ViewTuning.new(self)
var _lens_pane: MeshInstance3D


## Relê os ajustes de imagem com a luta aberta, inclusive parada na pausa. Devolve verdadeiro quando algum deles
## só vale com a cena remontada (corpo, cabelo, torcida e refletores).
func retune() -> bool:
	tune.apply()
	return tune.stale()


func _ready() -> void:
	# Redimensionar uma janela em escala de canvas nem sempre muda
	# o tamanho lógico do controle, mas muda o número de pixels.
	resized.connect(_resize_surface, CONNECT_DEFERRED)
	get_viewport().size_changed.connect(_resize_surface, CONNECT_DEFERRED)
	get_window().focus_entered.connect(_resize_surface, CONNECT_DEFERRED)
	_resize_surface()


func _resize_surface() -> void:
	if _vp == null or not is_inside_tree() or size.x < 2.0 or size.y < 2.0:
		return
	var screen := get_window().current_screen
	_target_fps = FightQuality.sample_target(Engine.max_fps, DisplayServer.screen_get_refresh_rate(screen))
	var scale_on_screen := get_screen_transform().get_scale()
	var next := _quality.resolution(size, scale_on_screen)
	var asked := next
	if ArenaRender.full():
		# Ampliação do motor: a cena é desenhada no tamanho de sempre e o FSR entrega a imagem no tamanho da tela.
		var full := Vector2i((size * scale_on_screen.abs()).round()).maxi(2)
		var up := _quality.pick("ampliacao") if next.x < full.x else 0
		_vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][up]
		_vp.scaling_3d_scale = float(next.x) / full.x if up > 0 else 1.0
		if up > 0:
			next = full
	if _vp.size != next:
		_vp.size = next
	if _grade != null:
		# Abaixo da resolução da tela o realce de nitidez acentua os degraus
		# nos ombros e na grade. Aproveite as mesmas quatro amostras do filtro
		# para suavizar o contorno e abrir os meios-tons na sombra.
		var density := asked.y / maxf(1.0, size.y * absf(scale_on_screen.y))
		var detail := smoothstep(0.68, 1.0, density)
		_feed.touch(lerpf(-0.12, 0.30, detail))
		_grade.set_shader_parameter(&"grade", lerpf(0.76, 1.0, detail))


func setup(brain_: FightStage2D, org_color: Color = Color("#C8102E"), logo: String = "") -> void:
	brain = brain_
	_org = brain._org if not brain._look.is_empty() else org_color
	_logo = logo
	custom_minimum_size = Vector2(0, 300)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain.set_spatial_view(true)
	brain.seen_hit = _seen_hit
	brain.custom_minimum_size = Vector2.ZERO
	add_child(brain)
	brain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A pose deve chegar ao esqueleto antes do desenho deste mesmo quadro.
	process_priority = brain.process_priority + 1
	_quality = FightQuality.new(AppSettings.fight_quality, OS.has_feature("mobile"), AppSettings.graphics_profile())
	# O contêiner com stretch fixava a resolução aos pontos da interface.
	# Uma textura independente permite usar os pixels físicos da tela
	# sem redimensionar o placar, as legendas e a área de toque.
	_vp = SubViewport.new()
	_vp.mesh_lod_threshold = FightQuality.MESH_ERROR[_quality.level]
	ArenaRender.viewport(_vp, _quality.level)
	if _adv and _quality.level < FightQuality.HIGH:
		_g_key = ArenaRender.KEY_PLAIN
		_g_rim = 1.0
		_g_fill = ArenaRender.FILL_PLAIN
	_vp.own_world_3d = true
	_vp.gui_disable_input = true
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_vp)
	_surface = TextureRect.new()
	var surface := _surface
	surface.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	surface.stretch_mode = TextureRect.STRETCH_SCALE
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.texture = _vp.get_texture()
	if AppSettings.cinema:
		_finish()
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_resize_surface()
	_build_world()
	for i in 2:
		_figs.append(_build_fighter(brain.rigs[i]))
	if brain.ref != null:
		_ref_fig = _build_fighter(brain.ref)
	_effects.setup(_vp)
	tune.apply()
	_hud = Control.new()
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_hud)
	_hud.draw.connect(_draw_hud)


## O acabamento da imagem: a revelação da câmera e, por cima dela, o filtro da Oficina.
func _finish() -> void:
	_grade = ShaderMaterial.new()
	_grade.shader = preload("res://scripts/ui/fight2d/broadcast_grade.gdshader")
	_color.bind(_grade)
	_surface.material = _grade


## A ficha da competição, quando ela tem uma.
func _sheet() -> Dictionary:
	return brain._look.get("real", {})


## Com o acabamento de cinema desligado a imagem só passa pelo shader enquanto houver um filtro.
func _filter(delta: float) -> void:
	if not AppSettings.cinema and _feed.idle(_sheet()) != (_grade == null):
		if _grade == null:
			_finish()
			_grade.set_shader_parameter(&"air", 0.0)
			tune.apply()
		else:
			_grade = null
			_surface.material = null
			_feed = FilterFeed.new()
	if _grade != null:
		_feed.step(_grade, _sheet(), delta)


func _draw_hud() -> void:
	if is_instance_valid(brain) and brain.get_parent() == self:
		brain.draw_broadcast(_hud, _hud.size)


## Onde a luva, a canela, o joelho ou o cotovelo encostou no corpo que está na tela: [ponto na pele, eixo do alvo], ou
## vazio se nada chegou perto. O palco solta daqui o suor, o sangue e a marca na pele. Antes ele media no esqueleto de
## lado, que em 3D fica a um palmo do corpo desenhado: o golpe entrava e nada saía dele.
func _seen_hit(side: int, k: String, zone: String) -> Array:
	if _figs.size() < 2:
		return []
	var hit := Steady.points(_figs[side])
	var got := Steady.points(_figs[1 - side])
	if hit.size() < 17 or got.size() < 17:
		return []
	var u := float(_figs[side].joints.U)
	var v := float(_figs[1 - side].joints.U)
	var tool := String((FightStage2D.CONTACT.get(k, ["Ra"]) as Array)[0]).substr(1, 1)
	var targets: Array = [[got[LooseBody.HEAD], got[LooseBody.HEAD], 0.44 * v]]
	if zone == "body":
		targets = [[got[LooseBody.HIP], got[LooseBody.NECK], 0.58 * v]]
	elif zone != "head":
		targets = []
		for s in 2:
			targets.append([got[LooseBody.HP + s], got[LooseBody.KN + s], 0.34 * v])
			targets.append([got[LooseBody.KN + s], got[LooseBody.AN + s], 0.22 * v])
	var best := 1.5 * v
	var out := []
	for s in 2:
		var tips: Array = []
		match tool:
			"a":
				tips = [hit[LooseBody.WR + s] + hit[LooseBody.EL + s].direction_to(hit[LooseBody.WR + s]) * 0.32 * u]
			"k":
				tips = [hit[LooseBody.KN + s]]
			"e":
				tips = [hit[LooseBody.EL + s]]
			_:
				tips = [hit[LooseBody.AN + s], hit[LooseBody.KN + s].lerp(hit[LooseBody.AN + s], 0.78), hit[LooseBody.TO + s]]
		for tip: Vector3 in tips:
			for t: Array in targets:
				var core := Geometry3D.get_closest_point_to_segment(tip, t[0], t[1])
				var gap := core.distance_to(tip) - float(t[2])
				if gap < best:
					best = gap
					out = [core + core.direction_to(tip) * float(t[2]), core]
	return out


## Devolve o cérebro para quem vai mostrar a luta de outro jeito.
func release() -> FightStage2D:
	if brain != null and brain.get_parent() == self:
		remove_child(brain)
	brain.set_spatial_view(false)
	brain.seen_hit = Callable()
	brain.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	return brain


# --- Arena ---------------------------------------------------------------------------------

static func _mat(c: Color, rough: float = 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m


func _add(mesh: Mesh, mat: Material, pos: Vector3, rot_y: float = 0.0, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	(_venue if parent == null else parent).add_child(mi)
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




## A arte da liga pintada no centro da lona, debaixo da mesma luz do pano.
func _decal(art: Texture2D, tall: float, at: Vector3, tint: Color) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(art.get_width(), art.get_height()) * (tall / art.get_height())
	var ink := CanvasArt.material(self, art, tint)
	# Por cima da placa do centro: as duas são transparentes e a ordem por distância mudava com a câmera.
	ink.render_priority = 1
	var part := _add(quad, ink, at)
	part.rotation.x = -PI * 0.5
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## A cor da lona como ela aparece na tela: clara e azulada nas noites da casa e do UFC, com um leve tom da liga nas outras
## e no azul do ringue no boxe.
func _cloth() -> Color:
	var face := brain._mat_face
	if brain.ring:
		return Color.from_hsv(face.h, face.s * 0.80, clampf(face.v * 1.12, 0.46, 0.78))
	if brain._ufc() or face.is_equal_approx(Color("#B6D1E3")):
		return CanvasArt.CLOTH
	return Color.from_hsv(face.h, clampf(face.s * 0.9, 0.04, 0.28), 0.875)


func _canvas(radius: float, segments: int, half: float) -> void:
	var ap := radius * cos(half)
	var cloth := CanvasArt.paint(_cloth(), _adv)
	# O pano e, do lado de fora da grade, a passarela: as faixas e as marcas são tinta por cima (`CanvasArt`).
	var layers := [[0.0, cloth], [ap, cloth], [ap, Color("#434954")], [ap + _bowl.walkway, Color("#3B404B")]]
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
				# Distância ao rodapé e posição na lateral, em unidades da luta.
				geom.set_uv2(Vector2(ap - float(layer[0]), (1. if id%2 else -1.) * float(layer[0])*tan(half)))
				geom.add_vertex(point)
	var canvas := ArenaSet.canvas_material(_quality.level)
	_surface_mat = canvas
	_arena_load.setup(0 if brain.ring else segments,ap)
	canvas.set_shader_parameter("edge_span",ap*tan(half))
	canvas.set_shader_parameter("ap",ap)
	canvas.set_shader_parameter("marks_at", Vector2.from_angle(float(absi(hash(_logo + _branding(0))) % 628) * 0.01))
	canvas.set_shader_parameter("padded_edge",not brain.ring)
	_add(geom.commit(), canvas, Vector3.ZERO).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mark := brain._brand_mat
	var tint := brain._brand_mat_tint
	if brain._league_art != "":
		mark = OrgMarks.league_texture(brain._league_art, false, true)
	elif brain._ufc():
		mark = brain._mark
		tint = Color.WHITE
	if mark == null:
		mark = brain._package_logo()
		tint = Color("#191A1F") if _cloth().get_luminance() > 0.40 else Color.WHITE
	# Sem arte da liga o centro é da casa: uma placa escura com o selo e o nome.
	var art := CanvasArt.new()
	var plate := mark == null
	if plate:
		var size := art.plate_size(ap, brain.ring)
		art.caption((_logo if not _logo.is_empty() else "CagePulse").to_upper(), Vector2(0, -size.y * 0.27), Vector2(size.x * 0.76, size.y * 0.13), Color("#F2F4F6"))
		art.caption("MMA" if not brain.ring else I18n.t("BOXE"), Vector2(0, -size.y * 0.39), Vector2(size.x * 0.42, size.y * 0.06), Color("#C6E62E"))
	_floor_art = art
	_venue.add_child(art.build(self, ap, segments, plate, _quality.level >= FightQuality.HIGH))
	if plate:
		var size := art.plate_size(ap, brain.ring)
		_decal(preload("res://assets/brand/icone_mono_432.png"), minf(size.x * 0.92, size.y * 0.52), Vector3(0, 0.024, -size.y * 0.13), Color(0.93, 0.95, 0.97, 0.97))
	else:
		var spread := ap / 15.5
		_decal(mark, minf(6.5, 9.3 * mark.get_height() / mark.get_width()) * spread, Vector3.UP * 0.024, Color(tint, 0.94))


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
	for i in roundi(FightQuality.PHONES[_quality.pick("torcida")] * minf(_house.depth, 1.0)):
		var a := rng.randf() * TAU
		var seat := rng.randi_range(0, _bowl.lower - 1)
		var spot := _bowl.ring_point(a, seat * ArenaBowl.ROW_D + 1.0, _bowl.deck_y(0, seat) + 5.0)
		var tint := Color("#B7D5FF").lerp(Color.WHITE, rng.randf())
		spots.append([spot, tint * rng.randf_range(0.28, 0.84), atan2(spot.x, spot.z)])
	var phone := QuadMesh.new()
	phone.size = Vector2(0.21, 0.32)
	var glow := _lit(Color.WHITE)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cluster(_hall, phone, glow, spots)
	# O conjunto de refletores da galeria compartilha textura e material.
	# A luz difusa é desenhada também no renderizador móvel, sem pós-processar
	# a transmissão, os rostos ou a tipografia do placar.
	var lamp := BoxMesh.new()
	lamp.size = Vector3(0.123,0.11,0.067) * 3.4
	var shell := BoxMesh.new()
	shell.size = Vector3(1.05,0.43,0.35) * 3.4
	var panels := []
	var bulbs := []
	var lenses := []
	var banks: int = FightQuality.BANKS[_quality.pick("luzes")]
	for k in banks:
		var angle := TAU * (k+0.5) / banks
		var radial := Vector3(sin(angle),0,cos(angle))
		var tangent := Vector3(radial.z,0,-radial.x)
		var point := _bowl.ring_point(angle, _bowl.lower * ArenaBowl.ROW_D - 6.0, _bowl.deck_y(0, _bowl.lower) + (17.0 if k % 3 != 1 else 11.0))
		radial = Vector3(point.x, 0, point.z).normalized()
		tangent = Vector3(radial.z, 0, -radial.x)
		var color := _house.light if k%3!=1 else _org.lerp(Color.WHITE,0.14)
		# A planta é retangular, então o ponto real da fileira dá a
		# direção da lente. O ângulo paramétrico só serve para a posição.
		var inward := atan2(radial.x, radial.z)
		panels.append([point,Color("#0A101C"),inward])
		for n in 5:
			for row in 2:
				var lens := point + tangent*(n-2)*0.62 + Vector3.UP*(row-0.5)*0.58 - radial*0.65
				bulbs.append([lens,color.lightened(0.36),inward])
		lenses.append([point-radial*0.8,color,inward])
	if AppSettings.cinema and _quality.pick("luzes") >= FightQuality.HIGH and not _quality.mobile:
		# Pares de refletores no corredor intermediário. Reutilizam os
		# três lotes da galeria, sem criar luzes ou mapas de sombra.
		var rail := _bowl.aisle_rail()
		var groups := 32 if _house.low_roof() else 48
		for k in groups:
			var a := TAU * (k + .5) / groups
			var position_lamp := _bowl.ring_point(a, rail.x - .4, rail.y + 1.50)
			var axis := Vector3(position_lamp.x, 0., position_lamp.z).normalized()
			var side := Vector3(axis.z, 0., -axis.x)
			var face := atan2(axis.x, axis.z)
			var lens_color := Color("#BEDBFF") if k % 4 else Color("#FFE4BD")
			panels.append([position_lamp, Color("#101420"), face])
			for j: float in [-1., 1.]:
				bulbs.append([position_lamp + side*j*.33 - axis*.72, lens_color * .46, face])
			lenses.append([position_lamp - axis*.89, lens_color * .36, face])
	_cluster(_hall,shell,glow,panels)
	_cluster(_hall,lamp,glow,bulbs)
	if not AppSettings.cinema or _quality.pick("luzes") < FightQuality.HIGH:
		return
	var haze := _lit(Color.WHITE)
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.albedo_texture = _halo()
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	haze.render_priority = -2
	haze.disable_fog = true
	var reflection := QuadMesh.new()
	reflection.size = Vector2(9.67,6.26)
	_cluster(_hall,reflection,haze,lenses)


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


## O corredor nasce na primeira entrada da noite e abre o vão por baixo da arquibancada.
func _runway(data: Dictionary, who: int, lt: float) -> void:
	var pace := _pace(data)
	if _aisle == null:
		_aisle = WalkSet3D.new()
		_vp.add_child(_aisle)
		# O portal é um só: quem anda mais devagar para um passo antes da grade.
		_aisle.setup(self, maxf(_pace(brain._wk.cast[0]), _pace(brain._wk.cast[1])))
	if _walk_last != who:
		_walk_last = who
		_snap = true
	_aisle.dress(who, data)
	var beat := 0.25 if AppSettings.reduce_motion else brain._wk._pulse()
	_aisle.frame(lt, pace, beat, brain.audience_cue(), bool(data.champ), data.ent)


## Velocidade de quem entra: a da passada gravada, no tamanho da perna dele.
func _pace(data: Dictionary) -> float:
	if not data.has("pace3"):
		var r: Rig2D = data.walker.rig
		data.pace3 = Gait.pace(r, float(r.joints(0.0, 0.0, 1.0).U), String(data.ent)) if Gait.ready() else float(data.v)
	return data.pace3


## A plateia escurece na entrada e a jaula fica acesa no fim do corredor.
func _dim_house(on: bool) -> void:
	if _dimmed == int(on):
		return
	_dimmed = int(on)
	_sun.light_energy = ((0.16 if not _adv or _quality.level > FightQuality.PERFORMANCE else 0.6) if on else KEY) * _g_key
	_rim.light_energy = (0.25 if on else RIM) * _g_rim
	for fill in _fill:
		fill.light_energy = (0.10 if on else FILL) * _g_fill
	_env.ambient_light_energy = ((0.40 if _quality.level > FightQuality.PERFORMANCE else 0.75) if on else AMBIENT) * _g_amb
	for lamp in _lamps:
		lamp.light_energy = (LAMPS_WALK if on else LAMPS) * _g_lamps
	if _pc != null:
		_pc.dim(on)
	_walk_light = on
	_env.fog_enabled = not on and AppSettings.cinema and tune.fog > 0
	var gap := WalkSet3D.GAP if on else 0.0
	var span := Vector2(_bowl.ground + 0.4, _bowl.ground + WalkSet3D.LINTEL)
	_fans.set_shader_parameter("gap", gap)
	_fans.set_shader_parameter("house", 0.38 if on else HOUSE)
	_press.set_shader_parameter("gap", gap)
	_fans.set_shader_parameter("spill", 1.0 if on else HOUSE_SPILL)
	_press.set_shader_parameter("house", 0.10 if on else 0.80)
	for m in _bowl_mats:
		m.set_shader_parameter("gap", gap)
		m.set_shader_parameter("span", span)
		m.set_shader_parameter("house", 0.42 if on else HOUSE + 0.06)
	for m in _shell:
		m.set_shader_parameter("gap", gap)
		m.set_shader_parameter("span", span)


func _shell_material(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/arena_shell.gdshader")
	m.set_shader_parameter("tint", tint.srgb_to_linear())
	_shell.append(m)
	return m


func _build_world() -> void:
	_vp.add_child(_venue)
	_hall = Node3D.new()
	_hall.scale = Vector3.ONE * ArenaBowl.HALL
	_venue.add_child(_hall)
	_house = brain.building
	_bowl = ArenaBowl.new(_house, brain.ring)
	_oct = _bowl.apothem / cos(PI / 8.0)
	var env := ArenaLight.environment(_quality.level, _house.light, brain._mat_face)
	env.ambient_light_energy = AMBIENT * _g_amb
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.06
	if AppSettings.cinema:
		# A névoa se concentra na arquibancada. Na distância da lona e
		# dos lutadores não altera as cores dos uniformes.
		env.fog_enabled = true
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_depth_begin = 53.0
		env.fog_depth_end = 211.0
		env.fog_depth_curve = 1.64
		env.fog_density = 0.30
		env.fog_sky_affect = 0.12
		env.fog_light_color = Color("#101012").lerp(_house.seats.darkened(0.7), 0.16)
	ArenaRender.environment(env, _quality.level, AppSettings.cinema)
	var we := WorldEnvironment.new()
	we.environment = env
	_env = env
	_vp.add_child(we)
	_bowl.build(self)
	var rim := DirectionalLight3D.new()
	# A luz de recorte desce por trás dos ombros, abaixo do painel
	# principal. O reflexo rasante deixa a silhueta legível na grade.
	rim.rotation_degrees = Vector3(-28, -157, 0)
	rim.light_specular = 0.9 if _adv else 1.18
	rim.light_energy = RIM * _g_rim
	rim.light_color = Color("#EDF2FF")
	rim.light_cull_mask = 2
	rim.shadow_enabled = false
	_rim = rim
	_vp.add_child(rim)
	# A treliça cerca o octógono inteiro: sem esta luz o rosto de quem olha para longe do refletor
	# principal ficaria apagado, o que não acontece na transmissão.
	# Uma de cada lado, para que os dois rostos apareçam quando um encara o outro.
	for yaw: float in [-72.0, 72.0]:
		var fill := DirectionalLight3D.new()
		fill.rotation_degrees = Vector3(-23, yaw, 0)
		fill.light_energy = FILL * _g_fill
		fill.light_color = Color("#FFF7F0") if yaw < 0.0 else Color("#EFF4FF")
		fill.light_specular = 0.30 * (ArenaRender.FILL_SHINE if _adv else 1.0)
		fill.light_cull_mask = 2
		fill.shadow_enabled = false
		_fill.append(fill)
		_vp.add_child(fill)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = CanvasShadows.KEY_ANGLES
	sun.light_energy = KEY * _g_key
	sun.light_color = Color("#FFF7EE")
	sun.light_angular_distance = 2.6
	sun.directional_shadow_max_distance = 46.0
	# A mesma sombra modela o corpo: queixo no pescoço, peito na barriga, calção na coxa. Nos aparelhos mais simples ficam
	# só as sombras de contato dos pés, do corpo e do árbitro. Tamanho, penumbra e força: `ViewTuning`.
	_sun = sun
	_vp.add_child(sun)
	# A distância até a grade fica constante para todas as geometrias.
	var ropes := brain.ring
	var segments := 4 if ropes else (24 if brain._circle else brain.cage_sides)
	var half := PI / segments
	var apothem := _oct * cos(PI / 8.0)
	var radius := apothem / cos(half)
	_canvas(radius, segments, half)
	# Grade: painéis de alambrado, postes pretos e acolchoado em cima.
	var link := _chain_texture() if not ropes else null
	var trim := preload("res://scripts/ui/fight2d/cage_trim_3d.gd").new()
	# Postes e tubo com a cor de quem patrocina, e as duas cores dos cantos nos lugares de sempre.
	var posts := CanvasArt.jackets(brain._ads, segments, 3 * segments / 4, segments / 4, _adv) if not ropes and not brain._circle else []
	var rails := CanvasArt.jackets(brain._ads, segments, -1, -1, _adv) if not ropes and not brain._circle else []
	var print_ink := _mat(Color.WHITE, 0.7)
	print_ink.vertex_color_use_as_albedo = true
	print_ink.vertex_color_is_srgb = true
	var fence_ink := _wire(link, 2.0 * radius * sin(half)) if not ropes else null
	var side := 2.0 * radius * sin(half)
	var sculpt := _quality.level >= FightQuality.HIGH and not brain._circle
	var pad := trim.pad(side, true, sculpt) if not ropes else null
	var post := trim.pad(FENCE_H + 0.6, false, sculpt) if not ropes else null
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
			bolster.size = Vector3(0.9,6.0,0.9)
			var pad_color := UIColors.CORNER_RED if k == 2 else (UIColors.CORNER_BLUE if k == 0 else Color("#15151A"))
			var column := _add(bolster, _cover(pad_color, 3.0), corner + Vector3.UP * 3.0, a + half)
			_fence.append([[column],corner])
			continue
		var q := QuadMesh.new()
		q.size = Vector2(side, FENCE_H)
		if _quality.level >= FightQuality.BALANCED:
			# Permite ceder entre as amarras, sem uma segunda superfície.
			q.subdivide_width = clampi(ceili(side * 1.55), 5, 24)
			q.subdivide_depth = 13
		var p := _add(q, fence_ink, Vector3(sin(a) * apothem, FENCE_H * 0.5, cos(a) * apothem), a)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dark := Color("#17191D")
		var tube: Array = rails[k] if k < rails.size() else [_branding(k), dark, Color("#D8DADE")]
		var pm := _add(pad, _cover(tube[1], 4.0, true), Vector3(sin(a) * apothem, FENCE_H + 0.2, cos(a) * apothem), a)
		pm.rotate_object_local(Vector3.FORWARD, PI * 0.5)
		# A lona vai até a tela. Embaixo só há o tubo que a prende, e ele continua no lugar quando o painel sai da
		# frente da câmera: sem ele, quem encostava na grade parecia apoiado no ar, na beira da lona.
		var base := BoxMesh.new()
		base.size = Vector3(side, 0.15, 0.15)
		var foot := _add(base, _mat(Color("#101116"), 0.5), Vector3(sin(a) * (apothem + SILL), 0.085, cos(a) * (apothem + SILL)), a)
		foot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wall := [p, pm]
		if not brain._circle and _quality.level>FightQuality.PERFORMANCE:
			var gate := k==roundi(segments*.25) or k==roundi(segments*.75)
			trim.install(self,wall,a,apothem,side,gate)
		if not brain._circle and k == roundi(segments * 0.75):
			# O portão do corredor: a chegada troca este painel pelo aberto (`RingEntry3D`).
			_gateway = {"wall": wall, "foot": [foot], "width": side, "trim": trim, "detailed": sculpt}
		var facing := Vector3(sin(a), 0, cos(a))
		if not brain._circle or k % 2 == 0:
			var named := _add(CanvasArt.print_on(tube[0], Vector2(side * 0.58, 0.40), tube[2]), print_ink,
				facing * (apothem - trim.TUBE - 0.014) + Vector3.UP * (FENCE_H + 0.2), a + PI)
			named.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			wall.append(named)
		_fence.append([wall, facing * apothem])
		if brain._circle and k % 2 != 0:
			continue
		var va := a + half
		var coat: Array = posts[k] if k < posts.size() else [_branding(k + 1), dark, Color("#D8DADE")]
		var pst := _add(post, _cover(coat[1], 2.0), Vector3(sin(va) * radius, (FENCE_H + 0.6) * 0.5, cos(va) * radius), va)
		var axis := Vector3(sin(va), 0, cos(va))
		var ad := _add(CanvasArt.print_on(coat[0], Vector2(FENCE_H * 0.66, 0.50), coat[2]), print_ink,
			axis * (radius - trim.POST - 0.014) + Vector3.UP * (FENCE_H + 0.6) * 0.5, va + PI)
		ad.rotate_object_local(Vector3.BACK, PI * 0.5)
		ad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fence.append([[pst, ad], axis * radius])
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	_crowd(rng)
	# Telões pendurados na treliça, com o sinal que está no ar.
	_jumbo = Jumbotron3D.new()
	_hall.add_child(_jumbo)
	_jumbo.setup(self, _vp, _house.low_roof(), _bowl.rig_y, _bowl.rig_half + 4.0)
	_screens.append_array(_jumbo.boards)
	_light_rig(rng)
	for k in 2:
		var sp := SpotLight3D.new()
		sp.position = CanvasShadows.SIDE_LAMP * Vector3(1.0-2.0*k,1.0,1.0)
		sp.spot_range = 58.0
		sp.spot_angle = 35.5
		sp.spot_angle_attenuation = 0.81
		sp.light_energy = LAMPS * _g_lamps
		sp.light_color = Color("#F3F6FF") if k == 0 else Color("#FFF7EC")
		_lamps.append(sp)
		_vp.add_child(sp)
		sp.look_at_from_position(sp.position, Vector3(-4.2+8.4*k, 0.0, 0.0))
	_flat_ink.call_deferred()
	if _quality.level >= FightQuality.HIGH:
		_pc = ArenaRender.new()
		_pc.build(_vp, _quality.level, _bowl.rig_half * 0.62, _bowl.rig_y - 2.5, _house.light, _sun.basis.z)
	_cam = Camera3D.new()
	_cam.fov = 32.0
	_cam.near = 0.3
	_cam.far = 640.0
	_cam.current = true
	_vp.add_child(_cam)

## Da própria vista, e não solto: a luta que fecha no mesmo quadro leva o pedido junto.
func _flat_ink() -> void:
	ArenaRender.matte(_venue)


## Público em volta do octógono: uma única malha de placas com as pessoas fotografadas do corpo do
## jogo, viradas para o centro. A primeira fila recebe a luz que volta da lona.
func _crowd(rng: RandomNumberGenerator) -> void:
	_fans.shader = preload("res://scripts/ui/fight2d/stands_3d.gdshader")
	_fans.set_shader_parameter("people", preload("res://assets/corpo3d/torcida.png"))
	_fans.set_shader_parameter("still", float(AppSettings.reduce_motion))
	_fans.set_shader_parameter("fine", 1.0 if _quality.pick("torcida") >= FightQuality.HIGH else 0.0)
	var seat_rng := RandomNumberGenerator.new()
	seat_rng.seed = hash([_house.key, "arquibancada"])
	var spots: Array = []
	var lively: int = _quality.pick("torcida")
	var gym := CanvasArt.alone(brain._ads)
	var rows := 0 if gym else mini(FightQuality.CROWD_ROWS[lively] / 2 + 1, 5)
	# As filas mais perto são gente em 3D (CrowdPeople); as de trás continuam figuras.
	var near: int = 0 if CrowdPeople.pack(_adv).is_empty() else FightQuality.CROWD_BODIES[lively]
	var bodies: Array = []
	# A malha mais fina do celular é de quem fica na grade do corredor, a um palmo da câmera; em volta da jaula basta a seguinte.
	var step := 0 if _adv else 1
	# Tudo daqui em diante na régua do prédio.
	var floor_y := _bowl.base()
	var first := _bowl.edge() + 9.0
	for row in rows:
		var r := first + row * 4.3
		var cnt := int(TAU * r / (2.5 if row >= near else 2.7))
		for i in cnt:
			var a := TAU * float(i) / float(cnt) + rng.randf() * 0.02 + row * 0.03
			if posmod(i, 18) < 2:
				continue
			var far := 0.12 * row / rows
			if row < near:
				bodies.append([Vector3(sin(a) * r, floor_y, cos(a) * r), a + PI + rng.randf_range(-0.07, 0.07), rng.randf_range(ArenaBowl.CROWD.x, ArenaBowl.CROWD.y),
					lerpf(0.72, 0.30, pow(far, 0.7)) * seat_rng.randf_range(0.80, 1.12), CrowdPeople.Place.SEAT, row / 2 + step])
				continue
			spots.append([Vector3(sin(a) * r, floor_y + rng.randf_range(-0.5, 0.2), cos(a) * r), a + rng.randf_range(-0.2, 0.2), rng.randf_range(ArenaBowl.CROWD.x, ArenaBowl.CROWD.y), far])
	for place: Array in ([] if gym else ArenaSet.ringside(self, _bowl.edge() + 3.4, _org, _quality.level, floor_y)):
		if near > 0:
			bodies.append([place[0], float(place[1]) + PI, float(place[2]), 0.72 * seat_rng.randf_range(0.85, 1.08), CrowdPeople.Place.DESK, step])
		else:
			spots.push_front(place)
	_people = CrowdPeople.make(_hall, bodies, _fans, _adv, _house.light, seat_rng)
	# De trás para a frente, para o recorte suave não apagar quem está atrás.
	spots.reverse()
	var quad := QuadMesh.new()
	quad.size = Vector2(9.0 * 112.0 / 152.0, 9.0)
	quad.center_offset = Vector3(0, 4.25, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = spots.size()
	for i in spots.size():
		var s: Array = spots[i]
		var k := float(s[2])
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(s[1]) + PI).scaled_local(Vector3.ONE * k), s[0]))
		var far := float(s[3])
		var lum := lerpf(0.72, 0.30, pow(far, 0.7)) * seat_rng.randf_range(0.75, 1.15)
		var c := Color.WHITE.lerp(_house.light, 0.25 + 0.3 * far).lerp(Color("#8A8F9C"), 0.35 * far) * lum
		mm.set_instance_color(i, c)
		mm.set_instance_custom_data(i, Color(seat_rng.randf(), seat_rng.randf(), seat_rng.randf(), far))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _fans
	mmi.extra_cull_margin = 2.5
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hall.add_child(mmi)
	_press = ArenaSet.press(self, _bowl.edge(), floor_y, 4 if brain.ring else (24 if brain._circle else brain.cage_sides))


## Os dois padrões independem da organização e dos atletas. Trocar de
## câmera ou avançar para o duelo seguinte não exige um novo upload.
static var _chain_map: ImageTexture


func _cover(dye: Color, bands: float, rail := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/fight2d/corner_pad.gdshader")
	mat.set_shader_parameter("dye", dye)
	mat.set_shader_parameter("bands", bands)
	mat.set_shader_parameter("rail", rail)
	mat.set_shader_parameter("plain", 0.0 if brain.ring else 1.0)
	mat.set_shader_parameter("length_ratio", 8.0 if rail else 3.0)
	return mat


func _wire(link: Texture2D, side: float) -> ShaderMaterial:
	_wire_mat = ShaderMaterial.new()
	_wire_mat.shader = preload("res://scripts/ui/fight2d/cage_focus.gdshader")
	_wire_mat.set_shader_parameter("chain",link)
	# Um número inteiro de losangos por painel mantém os nós alinhados nos cantos.
	# Alambrado de duas polegadas: losango de 7 cm de largura por 8,5 de altura.
	_wire_mat.set_shader_parameter("repeats",Vector2(maxf(1.0,roundf(side/.27)),roundf(FENCE_H/.33)))
	_wire_mat.set_shader_parameter("cinema",AppSettings.cinema)
	return _wire_mat


## Elo de aço revestido. O brilho estreito interrompe-se onde o segundo
## fio passa por cima do primeiro. Filtrar a cor do próprio fio até o
## último nível de mipmap evita halos brancos nas panorâmicas.
static func _chain_texture() -> ImageTexture:
	if _chain_map != null:
		return _chain_map
	const SIZE := 96
	var img := Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
	for y in SIZE:
		for x in SIZE:
			var u := (x+.5)/SIZE
			var v := (y+.5)/SIZE
			# O gancho de cada elo passa alternadamente sobre e sob o
			# vizinho. A dobra é periódica até na borda da textura.
			var bend := .027*sin(TAU*2.*v)
			var a := wrapf(u+v+bend,-.5,.5)
			var b := wrapf(u-v-bend,-.5,.5)
			var top := cos(v*TAU) > 0.0
			var over := a if top else b
			var under := b if top else a
			var front := absf(over) < .047
			var at := over if front else under
			var alpha := 1.0 - smoothstep(.034,.049,minf(absf(a),absf(b)))
			var edge := 1.0 - smoothstep(.0,.028,absf(at+.026))
			var bounce := .77+.23*sin(v*TAU*2.0)
			var light := edge*bounce*(1.0 if front else smoothstep(.05,.11,absf(over)))
			var ink := Color("#08080A").lerp(Color("#5A5E64"),light)
			img.set_pixel(x,y,Color(ink,.92*alpha))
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
	shadow.visible = false
	_building.add_child(shadow)
	return shadow


func _contact(node: Sprite3D, pos: Vector3, scale_x: float, scale_z: float, density: float) -> void:
	node.visible = density > 0.01
	if node.visible:
		node.position = Vector3(pos.x,0.048,pos.z)
		# A oclusão do PC já reforça o contato. Aplicar a atenuação ao atualizar o alfa.
		node.modulate.a = density * (0.45 if _adv and _pc != null else 1.0)
		node.scale = Vector3(scale_x,scale_z,1.0)


## Monta o boneco: o corpo é uma malha contínua com esqueleto (Body3D: tronco, braços, pernas,
## pés, calção, luvas e cabeça). Por cima vão as peças soltas de
## orelhas, olhos, sobrancelhas, nariz, boca, cabelo, barba, corte e inchaço.
func _build_fighter(r: Rig2D) -> Dictionary:
	_building = Node3D.new()
	_vp.add_child(_building)
	var f := {"rig": r, "root": _building}
	var is_ref := r.outfit in ["ref", "polo", "suit", "ring"]
	Human3D.reduce = true
	f["body"] = Human3D.make(r, _building)
	Human3D.reduce = false
	f["walking"] = r.outfit == "walk"
	var dark := _mat(Color(0.06, 0.05, 0.05), 0.3)
	var sph := _sphere()
	var box := BoxMesh.new()
	f.shadow = _shadow()
	f.nl_contact = _shadow()
	f.fl_contact = _shadow()
	f.support = []
	if not is_ref and not f.walking:
		for point in SUPPORT_POINTS:
			f.support.append(_shadow())
	# No PC com imagem avançada cada refletor da treliça faz a sombra de verdade: das projeções desenhadas
	# na lona fica só a do contato.
	# Com as sombras da lona ligadas (Opções), o nível Desempenho também ganha a sombra do corpo e os
	# outros cruzam as sombras das lâmpadas laterais. Desligadas, vale o desenho de antes.
	var rich := AppSettings.mat_shadows
	if _quality != null and (_quality.level >= FightQuality.BALANCED or rich):
		var pool := CanvasShadows.new()
		if is_ref or _adv and _quality.level >= FightQuality.HIGH:
			# Só o contato: é ele que assenta a sola na lona, embaixo das sombras abertas das caixas de luz.
			pool.setup(false)
		else:
			pool.setup(_quality.level >= FightQuality.HIGH, _quality.level if rich else -1)
		_building.add_child(pool)
		f["pool"] = pool
	f["medic"] = MedicKit3D.make(r, f["body"], _building)
	f["locks"] = HumanLocks.make(r, _building)
	f["hat"] = WalkHat3D.make(r, f["body"], _building)
	if not is_ref:
		# O cinturão (BeltProp) nasce vazio: o desenho da casa só é lido quando o atleta vai usar.
		f["strap"] = BeltProp.make(_building, {}, BeltProp.MM * r.height_k, _quality != null and _quality.level == FightQuality.PERFORMANCE)
	elif r.duty in ["locutor","reporter"]:
		f["mic"] = _part(_taper(0.75), dark)
		f["mic_flag"] = _part(_padded(),_mat(_org,0.56))
		if r.duty == "locutor":
			f["card"] = _part(box,_mat(Color("#121B2A"),0.48))
			f["gold"] = _part(box,_mat(Color("#E6BF78"),0.4))
			f["sheet"] = _part(box,_mat(Color("#EBE5D9")))
			var print_name := _print(_logo if _logo != "" else "CAGEPULSE", Vector3.ZERO,Color.WHITE,0.52,0.16,_building)
			print_name.double_sided = true
			f["stamp"] = print_name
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


## Na guarda o cotovelo aponta para baixo e protege as costelas, com o punho na altura do
## queixo. O desenho de perfil ergue os braços para mostrar as mãos; no corpo inteiro isso
## viraria um par de braços na horizontal. O gesto que acerta, bloqueia ou agarra não muda.
static func _tucked(r: Rig2D, motion: Motion, sd: String, s0: Vector3, el: Vector3, wr: Vector3, head: Vector3, flank: float, unit: float) -> Array:
	var state := r.hand_near if sd == "na" else r.hand_far
	var weight := (1.0 - smoothstep(0.1,0.5,state.z)) * (1.0 - smoothstep(0.1,0.5,state.y))
	weight *= smoothstep(0.12,0.5,(head-s0).normalized().y)
	weight *= 1.0 - smoothstep(1.9,3.1,wr.distance_to(head)/unit)
	if motion != null:
		weight *= 1.0 - clampf(maxf(maxf(motion.shoot,motion.sprawl),motion.block),0.0,1.0)
		weight *= 1.0 - motion.hand_task(r,sd.left(1))
		if motion.strike_side == sd.left(1) and motion.part in ["a","e"]:
			weight *= 1.0 - smoothstep(0.0,0.35,maxf(maxf(motion.windup*0.7,motion.drive),motion.contact))
	if weight < 0.01:
		return [el,wr]
	var forward := Vector3.RIGHT * r.dir
	var arm := s0.distance_to(el)
	var fore := el.distance_to(wr)
	# O punho desce até a linha da boca; a mão da frente fica um palmo adiante da de trás.
	var low := minf(wr.y,head.y - unit*(0.66 if sd.left(1) == r.lead() else 0.70))
	var ahead := (wr - head).dot(forward)/unit
	var goal := Vector3(wr.x,low,wr.z) + forward*unit*(clampf(ahead,0.40,1.05) - ahead)*0.8
	goal.z = lerpf(goal.z,head.z + flank*unit*0.46,0.6)
	wr = wr.lerp(goal,weight*0.88)
	var delta := wr - s0
	var span := clampf(delta.length(),absf(arm-fore)+0.001,(arm+fore)*0.998)
	var axis := delta.normalized()
	wr = s0 + axis*span
	var h := (arm*arm - fore*fore + span*span)/(2.0*span)
	var pole := Vector3.DOWN + Vector3.BACK*flank*0.34 - forward*0.45
	pole = (pole - axis*axis.dot(pole)).normalized()
	var before := el - s0 - axis*axis.dot(el - s0)
	pole = before.normalized().slerp(pole,smoothstep(0.0,0.75,weight)) if before.length() > 0.001 else pole
	return [s0 + axis*h + pole.normalized()*sqrt(maxf(0.0,arm*arm-h*h)),wr]


## No soco a bacia fica entre os pés e na altura que as pernas permitem: quem alcança o que falta é o
## tronco inclinado. Sem isso o corpo passava do pé da frente e afundava como numa estocada.
static func _over_feet(r: Rig2D, j: Dictionary, hip: Vector3, neck: Vector3, u: float, w: float, low := false) -> Array:
	var front: Vector2 = j[r.lead() + "l_an"]
	var back: Vector2 = j[r.rear() + "l_an"]
	var legs := (r.thigh_length + r.shin_length) * u
	var limit := maxf(minf(front.x * r.dir + 0.10 * u, back.x * r.dir + 0.53 * legs), back.x * r.dir + 0.30 * legs)
	var over := maxf(0.0, hip.x * r.dir - limit)
	var to := hip - Vector3.RIGHT * r.dir * over * w
	var tall := INF
	for foot: Vector2 in [front, back]:
		var apart := foot.x - to.x
		tall = minf(tall, sqrt(maxf(0.01, legs * legs * 0.955 - apart * apart)) - foot.y)
	# Soco no corpo: quem sabe bater desce dobrando o joelho e mantém o rosto alto, em vez de deitar o tronco.
	to.y = lerpf(hip.y, maxf(hip.y, minf(tall, legs * 0.96)) if not low else minf(tall, legs * LOW_HIP), w)
	var trunk := hip.distance_to(neck)
	var side := Vector2(neck.x - to.x, neck.z - to.z).limit_length(trunk * (LOW_BOW if low else 0.54))
	return [to, Vector3(to.x + side.x, to.y + sqrt(trunk * trunk - side.length_squared()), to.z + side.y)]


## Quanto o braço gravado manda agora. Bloqueio, esquiva, entrada de queda e gesto de provocação
## continuam com a mão que o lance pediu.
static func _capture_arm(r: Rig2D, m: Motion, cap: Dictionary, sd: String) -> float:
	var hands: Vector2 = cap.hands
	var front := sd.left(1) == r.lead()
	var own := hands.x if front else hands.y
	var other := hands.y if front else hands.x
	var shot: Dictionary = cap.kick
	if not shot.is_empty():
		# No chute o braço do mesmo lado desce para o balanço e o outro guarda o queixo.
		if sd.left(1) == String(shot.leg).left(1):
			own = maxf(own, float(shot.w))
		else:
			other = maxf(other, float(shot.w))
	var free := 1.0 - clampf(maxf(maxf(m.block, m.evade_cover * 0.75), maxf(m.shoot, m.sprawl)), 0.0, 1.0)
	free *= 1.0 - 0.55 * clampf(m.reaction, 0.0, 1.0)
	var stance: Dictionary = r.stance()
	var gone := absf(float(r.pose.get(sd + "_s", 0.0)) - float(stance.get(sd + "_s", 0.0))) + 0.6 * absf(float(r.pose.get(sd + "_e", 0.0)) - float(stance.get(sd + "_e", 0.0)))
	# No chute gravado o braço do desenho abre longe; quem fecha a guarda de volta é a gravação.
	if not bool(cap.get("filmed", false)):
		free *= 1.0 - smoothstep(38.0, 95.0, gone)
	# Enquanto uma mão bate, a outra volta para o queixo: na gravação ela desce demais para o MMA.
	free = lerpf(free, minf(free, 0.18), smoothstep(0.0, 0.7, other))
	var recorded := lerpf(free, lerpf(1.0, 0.55, clampf(m.answer, 0.0, 1.0)), smoothstep(0.0, 0.35, own))
	return recorded * (1.0-0.89*m.hand_task(r,sd.left(1)))


const Contact := preload("res://scripts/ui/fight2d/close_contact_3d.gd")
const StrikeContact := preload("res://scripts/ui/fight2d/strike_contact_3d.gd")
const ShinContact := preload("res://scripts/ui/fight2d/shin_contact.gd")
const HitInertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
const Reel := preload("res://scripts/ui/fight2d/reel_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Shove := preload("res://scripts/ui/fight2d/shove_3d.gd")
const Pounce := preload("res://scripts/ui/fight2d/pounce_3d.gd")
const Slip := preload("res://scripts/ui/fight2d/slip_3d.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Apart := preload("res://scripts/ui/fight2d/apart_3d.gd")
const Rise := preload("res://scripts/ui/fight2d/rise_3d.gd")
const Mat := preload("res://scripts/ui/fight2d/mat_3d.gd")
const MatFlow := preload("res://scripts/ui/fight2d/mat_flow_3d.gd")
## O mais que o punho fecha para a palma deitar nas costas do outro, em radianos.
const WRIST_CURL := 0.95
const Clinch := preload("res://scripts/ui/fight2d/clinch_3d.gd")
const CornerWalk := preload("res://scripts/ui/fight2d/corner_walk_3d.gd")
const Kick := preload("res://scripts/ui/fight2d/kick_layer_3d.gd")
const VictoryCast := preload("res://scripts/ui/fight2d/victory_cast_3d.gd")
const TvScenes := preload("res://scripts/ui/fight2d/tv_scenes_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Biomech := preload("res://scripts/ui/fight2d/biomech_3d.gd")
var _inertia := HitInertia.new()
## Quanto do tranco do tronco (`HitInertia.trunk.z`) vira inclinação do corpo inteiro em torno do quadril.
const ROCK := 2.1
## Soco no corpo: altura da bacia (em pernas) e quanto o tronco pende (o seno do ângulo).
const LOW_HIP := 0.80
const LOW_BOW := 0.42
## Quanto a bacia desce (em unidades do corpo) por radiano de tranco, a partir de quanto tranco e o teto disso.
const BUCKLE := 2.2
const BUCKLE_FROM := 0.04
## No golpe ao corpo o tronco quase não gira, mas quem perde o ar dobra o joelho: a mesma conta pesa mais.
const BUCKLE_BODY := 1.8
const BUCKLE_MAX := 0.40
var _capture := Capture.new()


## Silhuetas que encobrem a luz difusa entre os dois corpos. Mesmos
## pontos depois da física e depois da leitura da fita na reprise.
func _blockers(t: Transform3D, points: PackedVector3Array, u: float) -> PackedVector4Array:
	var p := t * points
	var shapes := PackedVector4Array()
	shapes.append(_occluder(p[LooseBody.HEAD], 0.46*u))
	shapes.append(_occluder(p[LooseBody.NECK].lerp(p[LooseBody.HIP],0.33), 0.66*u))
	for side in 2:
		var e := p[LooseBody.EL + side]
		var w := p[LooseBody.WR + side]
		shapes.append(_occluder(e.lerp(w,0.39), 0.28*u))
		shapes.append(_occluder(w + e.direction_to(w)*0.22*u, 0.27*u))
		shapes.append(_occluder(p[LooseBody.HP + side].lerp(p[LooseBody.KN + side],0.63), 0.39*u))
	return shapes


func _occluder(p: Vector3, radius: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, radius)


## Dois painéis junto ao peito, inclusive na quina. Em vez de reconstruir
## o polígono a cada vértice, passar as normais no plano horizontal.
func _wall_normals(chest: Vector4) -> Vector4:
	if _wire_mat == null:
		return Vector4.ZERO
	var step := TAU / (24 if brain._circle else brain.cage_sides)
	var turn := _mat_was.x
	var spot := on_canvas(Vector3(chest.x, 0, chest.z))
	var a := floorf(atan2(spot.x, spot.z) / step) * step - turn
	return Vector4(sin(a),cos(a),sin(a+step),cos(a+step))


func _contact_light(paired: bool) -> void:
	if _wire_mat != null and AppSettings.cinema and paired:
		var center: Vector3 = _figs[0].frame_hip.lerp(_figs[1].frame_hip, .5)
		_wire_mat.set_shader_parameter("focus",center)
	if _quality.level < FightQuality.BALANCED:
		return
	# O KO encerra o combate antes de o atleta chegar ao chão. A lona
	# ainda recebe seu peso. A grade e a luz usam a mesma pose final,
	# depois da correção dos apoios e da separação dos corpos.
	var contact := paired or (_figs.size() == 2 and brain._falling() >= 0 and not brain._loc_on())
	var poses: Array[PackedVector3Array] = []
	var shapes := PackedVector4Array()
	if contact:
		for fig: Dictionary in _figs:
			var points := Steady.points(fig)
			if points.size() != LooseBody.COUNT:
				break
			poses.append(points)
			fig.occluders = _blockers(Transform3D.IDENTITY, points, fig.rig.height_k)
			shapes.append_array(fig.occluders)
	if _surface_mat != null:
		_arena_load.frame(self,_surface_mat,_wire_mat,poses)
	var ready := shapes.size() == 16
	if _wire_mat != null:
		_wire_mat.set_shader_parameter("loaded",ready and not AppSettings.reduce_motion)
		if ready and not AppSettings.reduce_motion:
			_wire_mat.set_shader_parameter("contact",shapes)
	for i in _figs.size():
		var fig: Dictionary = _figs[i]
		var body: Human3D = fig.body
		var walls := _wall_normals(shapes[8*i+1]) if ready else Vector4.ZERO
		for mat: ShaderMaterial in [fig.surface, body.cloth_mat, null if brain.boxing else body.glove_mat, body.shirt.mat if body.shirt != null else null]:
			if mat == null:
				continue
			mat.set_shader_parameter("contact_light", ready)
			if ready:
				mat.set_shader_parameter("wall_normals",walls)
				mat.set_shader_parameter("wall_radius",_bowl.apothem)
				mat.set_shader_parameter("blockers", shapes)
				mat.set_shader_parameter("hands_only", _quality.level == FightQuality.BALANCED)


func _pose_fighter(f: Dictionary, zoff: float = 0.0, pair: Dictionary = {}) -> void:
	f.wrap_hip = float(pair.get("shoot", 0.0)) if not pair.has("pick_knee") else 0.0
	var r: Rig2D = f["rig"]
	# A camisa e as mangas usam os ossos da própria malha na entrada.
	if bool(f.walking) != (r.outfit == "walk"):
		f.body.skel.visible = false
		f.body.skel.queue_free()
		Human3D.reduce = true
		f.body = Human3D.make(r, f.root)
		Human3D.reduce = false
		f.walking = r.outfit == "walk"
		if f.hat != null:
			f.hat.queue_free()
		f.hat = WalkHat3D.make(r, f.body, f.root)
		f.teed = false
	if r.tee != bool(f.get("teed", false)):
		f.teed = r.tee
		(f.body as Human3D).wear_tee(r, r.tee)
		if f.hat != null:
			f.hat.queue_free()
		f.hat = WalkHat3D.make(r, f.body, f.root)
	var body: Human3D = f["body"]
	var walk: Dictionary = pair.get("walk", {})
	if walk.is_empty() and _scene != "entrada":
		f.root.transform = Transform3D.IDENTITY
	var j: Dictionary = pair.joints if pair.has("joints") else r.joints(0.0, 0.0, 1.0)
	# A câmera mede exatamente o esqueleto que acabou de ser desenhado.
	f["joints"] = j
	var Uh: float = j["U"]
	f["depth"] = zoff
	var is_ref := r.outfit in ["ref", "polo", "suit", "ring"]
	f["surface"] = body.surface
	var motion: Motion = pair.get("motion")
	f.motion = pair.get("blow", motion)
	var zz := zoff + float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0))
	if motion != null:
		zz += motion.shift
	var lz := 1.0 + float(r.pose.get("lz", 0.0))
	var az := 1.0 + float(r.pose.get("az", 0.0))
	var sw := body.sw
	var hw := body.hw * lz
	var cap: Dictionary = pair.get("cap", {})
	var held := float(cap.get("w", 0.0))
	var hip := _v(j["hip"], zz + float(cap.get("hip_z", 0.0)))
	# Ombro erguido e queixo escondido só em quem está de pé e armado; cansado, a guarda cai.
	body.guard = 0.0 if is_ref or not walk.is_empty() else held * smoothstep(1.78, 3.05, hip.y) * (1.0 - 0.35 * clampf(r.winded, 0.0, 1.0))
	# O gancho por baixo nasce de um ombro que afunda. Com ele erguido, a luva fechada não cabia entre os dois.
	if pair.has("motion") and (pair.motion as Motion).rising:
		body.guard *= 1.0 - smoothstep(0.0, 0.7, (pair.motion as Motion).travel)
	var slip := float(pair.get("slip",0.0))
	var neck := _v(j["neck"],float(pair.get("neck_z",zz + 0.526*slip + float(cap.get("neck_z", 0.0)))))
	var sh := _v(j["sh"], neck.z)
	var waist_pt := _v(j.waist,zz + 0.29*slip*float(pair.get("lean",0.0)) + lerpf(float(cap.get("hip_z", 0.0)), float(cap.get("neck_z", 0.0)), 0.42))
	if motion != null and not is_ref and not r.boxing and walk.is_empty() and motion.upright > 0.0:
		# Em guarda o peito fica à frente da bacia, e andando para trás também: o tronco da gravação de boxe ficava a prumo ou caía
		# para trás em alguns atletas.
		var ahead := Motion.forward(neck - hip, r.dir) * motion.calm()
		if ahead > 0.0:
			neck.x += ahead * r.dir
			sh.x += ahead * r.dir
			waist_pt.x += ahead * r.dir * 0.34
			for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key].x += ahead * r.dir
			j.waist.x += ahead * r.dir * 0.34
	if motion != null and pair.has("aim") and (held > 0.001 or motion.part == "e"):
		var fist := 0 if (motion.strike_side == "n") == (r.dir > 0.0) else 1
		# A cotovelada entra com o tronco também fora da gravação: sem isso a ponta do cotovelo para antes do rosto.
		var step := StrikeContact.lunge(r, pair, neck + (cap.get("chest", Basis.IDENTITY) as Basis) * body.shoulder_offset(fist, Uh)) * (1.0 if motion.part == "e" else held)
		if held > 0.001 and not (cap.hit as Array).is_empty():
			pair.led = [Capture.world(cap.hit[0], r.dir, cap.south, cap.turn), Capture.world(cap.hit[1], r.dir, cap.south, cap.turn), held]
		if step != Vector3.ZERO:
			neck += step
			sh += step
			waist_pt += step * 0.72
			hip += step * 0.52
			for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key].x += step.x
			j.waist.x += step.x * 0.72
			j.hip.x += step.x * 0.52
	if held > 0.001 and motion != null and motion.part in ["", "a"]:
		var base_w := held * clampf(maxf(float(cap.strike), motion.travel), 0.0, 1.0)
		if base_w > 0.001:
			var low := _over_feet(r, j, hip, neck, Uh, base_w, bool(cap.get("low", false)))
			waist_pt += (low[0] - hip).lerp(low[1] - neck, 0.42)
			var rise: Vector3 = low[1] - neck
			sh += rise
			for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key].y -= rise.y
			hip = low[0]
			neck = low[1]
			j.hip = Vector2(hip.x, -hip.y)
			j.waist = Vector2(waist_pt.x, -waist_pt.y)
	var who := brain.rigs.find(r) if held > 0.001 and not is_ref else -1
	if who >= 0:
		# A troca de lance não salta: bacia e pescoço partem de onde estavam.
		var from := [hip, neck]
		var touch := smoothstep(0.0, 1.0, motion.contact) if motion != null and pair.has("aim") else 0.0
		hip = _capture.join(who, 0, hip, Uh, touch)
		neck = _capture.join(who, 1, neck, Uh, touch)
		var low: Vector3 = hip - from[0]
		var high: Vector3 = neck - from[1]
		sh += high
		waist_pt += low.lerp(high, 0.42)
		for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
			j[key] += Vector2(high.x, -high.y)
		j.waist += Vector2(lerpf(low.x, high.x, 0.42), -lerpf(low.y, high.y, 0.42))
		j.hip += Vector2(low.x, -low.y)
		_capture.keep(who, 0, hip)
		_capture.keep(who, 1, neck)
	if is_ref:
		f.ground = Vector3(hip.x, 0.0, hip.z)
		if _ref_on and LineUp.facing(brain, brain.ref) <= 0.0:
			_ref_watch(_ref_turned)
			var ahead := (f.root as Node3D).basis * Vector3(r.dir, 0, 0)
			_ref_steps.walk(f.ground, atan2(-ahead.z, ahead.x), Uh, _dt)
			# No passo largo a bacia desce o que a perna de trás não alcança, em vez de arrancar o pé do chão.
			var sink := 0.0
			for n in 2:
				var tread := _ref_steps.foot(n, Uh)[0] as Vector3
				var gap := Vector2(tread.x - f.ground.x, tread.z - f.ground.z).length()
				var bone := (r.thigh_length + r.shin_length) * Uh * 0.985
				sink = maxf(sink, hip.y - tread.y - sqrt(maxf(0.0, bone * bone - gap * gap)))
			# A bacia desce e sobe no ritmo de um joelho que dobra, sem degrau.
			_ref_sink = move_toward(_ref_sink, lerpf(minf(sink, 0.55 * Uh), _ref_sink, exp(-14.0 * _dt)), 4.4 * Uh * _dt) if not _snap else 0.0
			(f.root as Node3D).position.y -= _ref_sink * _ref_foot
	else:
		f.frame_hip = hip
	if not walk.is_empty():
		var trunk := hip.distance_to(neck)
		var from := neck
		hip = walk.hip
		neck = hip + (walk.spine as Vector3) * trunk
		waist_pt = hip.lerp(neck, 0.34)
		sh = neck
		for key: String in ["hip", "waist", "neck", "sh"]:
			var p: Vector3 = {"hip": hip, "waist": waist_pt, "neck": neck, "sh": neck}[key]
			j[key] = Vector2(p.x, -p.y)
		walk.shift = neck - from
	var whirl := float(pair.get("whirl", 0.0))
	var lined := LineUp.weight(brain) if r == brain.ref or r in brain.rigs else 0.0
	var fronted := LineUp.facing(brain, r) if r == brain.ref or r in brain.rigs else 0.0
	if fronted > 0.0:
		f.root.transform = LineUp.spin(brain, r, Vector3(hip.x, 0.0, hip.z))
	var swung := {} if fronted > 0.0 or is_ref or f.walking or not walk.is_empty() or not pair.has("joints") else _swing_round(f, r, hip, whirl)
	var tf := _frame(neck - waist_pt, r.dir)
	var lower := _frame(waist_pt - hip, r.dir)
	var close := 1.0 - smoothstep(0.5,3.7,hip.y)
	_contact(f.shadow, hip.lerp(neck,0.31), 4.66+1.2*close,2.54+0.29*close,0.36+0.23*close)
	(f.shadow as Node3D).rotation.y = 0.0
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
	# O tranco do golpe em volume: torção, queda lateral e fechamento do tronco.
	var jolt: Vector3 = pair.get("trunk", Vector3.ZERO)
	phi += jolt.x
	# Na passarela o quadril ainda acompanha a linha dos pés, mas na
	# parada a apresentadora oferece a placa aos dois lados da arena.
	if r.outfit == "ring":
		phi = -r.dir*deg_to_rad(42.0 + 38.0*float(r.pose.get("show_front",0.0)) + float(r.pose.get("show_rock",0.0)))
	var bc := Basis(Vector3.RIGHT, jolt.y) * Basis(Vector3.FORWARD, jolt.z * r.dir) * Basis(up, phi) * base
	var hips := (phi - 0.45 * jolt.x) * 0.58 + (stance_sign * motion.pelvis_turn if motion != null else 0.0)
	if r.outfit == "ring":
		hips = phi * lerpf(0.28,0.52,float(r.pose.get("show_front",0.0)))
	var bp := Basis(lower[1], hips) * Basis(lower[0],lower[1],lower[2])
	if held > 0.001:
		# Peito e bacia da gravação. Por cima ficam o tranco recebido e a torção da defesa.
		var rest := 1.0 - float(cap.strike)
		var chest: Basis = cap.chest
		var sway := jolt.x + (stance_sign * motion.twist * rest if motion != null else 0.0)
		chest = Basis(Vector3.RIGHT, jolt.y) * Basis(Vector3.FORWARD, jolt.z * r.dir) * Basis(chest.y, sway) * chest
		var pelvis: Basis = Basis(Vector3.UP, sway * 0.4) * (cap.pelvis as Basis)
		bc = Basis(bc.get_rotation_quaternion().slerp(chest.get_rotation_quaternion(), held))
		bp = Basis(bp.get_rotation_quaternion().slerp(pelvis.get_rotation_quaternion(), held))
	if motion != null and not pair.get("grapple",false):
		# A bacia já iniciou a volta quando o punho chega à guarda.
		bc = Basis(up,stance_sign*motion.shoulder_turn)*bc
		bp = Basis(lower[1],stance_sign*motion.hip_turn)*bp
	if is_ref and _ref_on and _ref_foot > 0.0 and fronted <= 0.0:
		# A bacia acompanha os pés e o peito vai um pouco junto: ele anda para o lado com o olho na luta.
		var ahead := (f.root as Node3D).basis * Vector3(r.dir, 0, 0)
		var veer := angle_difference(atan2(-ahead.z, ahead.x), _ref_steps.pelvis) * _ref_foot
		bp = Basis(Vector3.UP, veer * 0.85) * bp
		bc = Basis(Vector3.UP, veer * 0.28) * bc
	if not walk.is_empty():
		bc = walk.chest
		bp = walk.pelvis
	# A passada gravada pode frear a bacia do atleta mais baixo
	# no primeiro jab. Medir a distância depois da emenda e do giro
	# real do ombro, inclusive na profundidade. Conservar o comprimento
	# da coluna e levar o peso só até os dedos do pé da frente.
	if who>=0 and motion!=null and motion.landed and motion.technique in ["jab","direto","direto_corpo"] and not r.boxing and pair.has("aim"):
		var arm_id := 0 if (motion.strike_side=="n") == (r.dir>0.0) else 1
		var socket := neck+bc*body.shoulder_offset(arm_id,Uh)
		var extra := r.dir*StrikeContact.lunge(r,pair,socket).x
		var front := float(j[r.lead()+"l_an"].x)+r.dir*0.53*Uh
		if float(cap.firm)>0.001:
			front = lerpf(front,cap.feet[5].x,float(cap.firm)*smoothstep(0.0,0.5,held))
		# Mesmo com o peso já no pé da frente, uns cinco centímetros a mais de bacia ainda fecham o soco no alvo.
		var room := maxf(0.0,(front-hip.x)*r.dir)+0.26*Uh
		var press := clampf(extra,-0.30*Uh,minf(room,0.72*Uh))
		var shift := r.dir*press*smoothstep(0.24,0.95,motion.travel)
		hip.x += shift
		neck.x += shift
		sh.x += shift
		waist_pt.x += shift
		for key: String in ["hip","waist","neck","sh","head","na_sh","fa_sh","na_el","fa_el","na_wr","fa_wr"]:
			j[key].x += shift
		f.frame_hip = hip
	if motion != null and motion.part == "l" and (not (cap.get("kick", {}) as Dictionary).is_empty() or motion.technique == "chute_machado"):
		var leg_side := 1.0 if (motion.strike_side == "n") == (r.dir > 0.0) else -1.0
		var socket := hip + bp.z * leg_side * body.hw * minf(lz, 1.25)
		var advance := Kick.thrust(r, pair, socket) if motion.straight_kick else Motion.KickDynamics.low_step(r, pair, socket)
		# A perna de apoio conserva o pivô. A bacia vai à frente e o
		# peito fica atrás para contrabalançar a extensão do chute.
		if not is_zero_approx(advance):
			# Num passo longo, o peito acompanha a bacia a partir do
			# limite de inclinação, sem alongar a coluna nem a perna.
			var carry := advance - clampf(advance, -0.49 * Uh, 0.49 * Uh)
			hip.x += advance
			waist_pt.x += lerpf(advance, carry, 0.42)
			neck.x += carry
			sh.x += carry
			for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key].x += carry
			j.hip.x = hip.x
			j.waist.x = waist_pt.x
			f.frame_hip = hip
	var acting := motion.face if motion!=null else Vector4.ZERO
	var effort := motion.grip if motion!=null else 0.0
	var exhale := motion.release_air if motion!=null else 0.0
	var breath_clock := float(pair.get("breath_clock",_t))
	var breath := r.chest_breath(breath_clock, float(f["phase"]))
	breath += effort*0.021 - exhale*0.029
	body.pose_block(Body3D.B_PELVIS, hip, bp)
	body.pose_block(Body3D.B_CHEST, neck, bc, Vector3(breath, 1.0, breath))
	var arm_len := (r.upper_arm + r.forearm) * Uh * r.reach_k
	var thigh_a := Vector4.ZERO
	var resting := pair.has("joints") and not r.ko
	var head := _v(j["head"], zz + slip + float(cap.get("head_z", 0.0))) - up * Uh * (0.049 if is_ref else 0.011)
	if not walk.is_empty():
		var nod := deg_to_rad(float(r.pose.get("head", 0.0))) * 0.8
		var crown := Basis(Vector3(0, 0, -r.dir), nod * 0.6) * (walk.crown as Vector3)
		head = neck + (crown + fw * 0.10).normalized() * (j.neck as Vector2).distance_to((j.head as Vector2) + Vector2(walk.shift.x, -walk.shift.y))
		j.head = Vector2(head.x, -head.y)
		walk.nod = nod
	# O queixo se recolhe sem acompanhar toda a inclinação do tórax.
	# Não neutralizar a reação a uma pancada ou o giro no solo.
	if resting:
		var stable := smoothstep(1.78,3.05,hip.y) * smoothstep(0.51,0.9,up.y)
		stable *= (1.0 - smoothstep(0.043,0.67,maxf(r.wince,r.flash))) * (1.0 - held)
		var posture := (head-neck).normalized()
		var inclination := atan2(posture.x*r.dir,posture.y)
		var pitch := lerpf(inclination,clampf(inclination,0.014,0.174),stable*0.81)
		var guide := Vector3(r.dir*sin(pitch),cos(pitch),0)
		var line := neck + guide * neck.distance_to(head)
		head.x = line.x
		head.y = line.y
	var snap: Vector3 = pair.get("snap", Vector3.ZERO)
	if snap != Vector3.ZERO or jolt != Vector3.ZERO:
		# A cabeça viaja sobre o pescoço, sem mudar de comprimento.
		var stem := head - neck
		stem = Basis(Vector3.RIGHT, jolt.y * 0.8 + snap.y * 0.55) * Basis(Vector3.FORWARD, (jolt.z * 0.5 + snap.z * 0.40) * r.dir) * stem
		head = neck + stem
	if who >= 0:
		# O pescoço tem o comprimento dele: a esquiva e o tranco giram a cabeça, não a afastam dos ombros.
		var stalk := clampf(neck.distance_to(head), 0.56 * Uh, 0.74 * Uh)
		head = neck + (_capture.join(who, 2, head, Uh) - neck).normalized() * stalk
		_capture.keep(who, 2, head)
	# O pivô da cabeça fica à frente da coluna, no rumo do rosto e do peito.
	var nape := (head - neck).normalized()
	var brow := bc.x
	if resting and pair.has("head"):
		var foe_line: Vector3 = ((pair.head as Vector3) - head) * Vector3(1, 0, 1)
		if foe_line.length_squared() > 0.01:
			brow = bc.x * 0.41 + foe_line.normalized() * 0.59
	var seated := neck + Human3D.Cervical.seat(body.head_offset(), nape, brow)
	if pair.has("head"):
		# No clinch as cabeças já chegam coladas: cada uma só avança metade da folga que ainda existe.
		var gap: Vector3 = (pair.head as Vector3) - head
		var line := gap.normalized()
		var over := (seated - head).dot(line) - maxf(0.0, (gap.length() - 0.87 * Uh) * 0.5)
		if over > 0.0:
			seated -= line * over
			nape = Human3D.Cervical.nape(body.head_offset(), seated - neck, brow)
	head = seated
	if pair.has("receive"):
		pair.receive.head = head
		pair.receive.body = neck.lerp(hip,0.45)
		pair.receive.chest = neck.lerp(hip,0.24)
	var spots := PackedVector3Array()
	spots.resize(LooseBody.COUNT)
	spots[LooseBody.HIP] = hip
	spots[LooseBody.NECK] = neck
	spots[LooseBody.HEAD] = head
	for s in 2:
		var zl := 1.0 if s == 0 else -1.0
		var near := r.dir * zl > 0.0
		var sd := "na" if near else "fa"
		# Braço: o ombro acompanha o giro do peito; o soco esticado fecha no centro.
		var z := (sw if near else -sw) * az * cos(phi)
		var s0 := neck + bc * body.shoulder_offset(s, Uh)
		# A omoplata sobe e avança junto com a guarda.
		var socket := _v(j[sd + "_sh"],s0.z)
		s0 = s0.lerp(socket,0.39 * (1.0 - held))
		if motion != null and not pair.get("grapple",false):
			s0 = StrikeContact.shoulder_slide(r,motion,sd.left(1),s0,head)
		if not walk.is_empty():
			socket += walk.shift
			s0 = neck + bc * body.shoulder_offset(s, Uh)
		var reach := clampf(((j[sd + "_wr"] as Vector2).distance_to(j[sd + "_sh"]) / arm_len - 0.6) / 0.35, 0.0, 1.0)
		var el := _v(j[sd + "_el"], zz + z * (1.03 - 0.39 * reach)) + (s0 - socket) * 0.5
		var wr := _v(j[sd + "_wr"], zz + z * 0.70 * (1.0 - 0.9 * reach))
		var taken := 0.0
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
				if held > 0.001:
					taken = held * _capture_arm(r, motion, cap, sd)
					if taken > 0.001:
						cap.gap = absf((pair.head as Vector3).x - (chain[0] as Vector3).x)
						# A mão de trás mora no queixo, do próprio lado do rosto; a da frente vigia uns 30 cm adiante, na altura da boca.
						var ahead := sd.left(1) == r.lead()
						var post := head + Uh * Vector3((1.45 if ahead else 0.50) * r.dir, -0.80, 0.42 if near else -0.42)
						var real := Capture.arm(r, cap, ahead, chain[0], Uh, post)
						chain[2] = (chain[2] as Vector3).lerp(real[1], taken)
						var hinge := (chain[1] as Vector3).lerp(real[0], taken)
						var exact := Motion.solve(chain[0], hinge, chain[2], hinge - (chain[0] as Vector3).lerp(chain[2], 0.5), r.upper_arm*Uh*r.reach_k, r.forearm*Uh*r.reach_k, 0.1, 1.0)
						chain[1] = exact[0]
						chain[2] = exact[1]
				if who >= 0:
					var touch := smoothstep(0.0, 1.0, motion.contact) if motion != null and pair.has("aim") and sd.left(1) == motion.strike_side else 0.0
					var eased := _capture.join(who, 3 if near else 4, chain[2], Uh, touch)
					if not eased.is_equal_approx(chain[2]):
						var exact := Motion.solve(chain[0], chain[1], eased, chain[1] - (chain[0] as Vector3).lerp(chain[2], 0.5), r.upper_arm*Uh*r.reach_k, r.forearm*Uh*r.reach_k, 0.1, 1.0)
						chain[1] = exact[0]
						chain[2] = exact[1]
				Contact.arm(r,pair,near,chain,head)
				if pair.has("aim"):
					StrikeContact.punch(r,pair,sd.left(1),chain)
					StrikeContact.elbow(r,pair,sd.left(1),chain)
				elif pair.has("past"):
					StrikeContact.pass_by(r,pair,sd.left(1),chain)
				StrikeContact.path(r,pair,sd.left(1),chain,head)
				s0 = chain[0]
				el = chain[1]
				wr = chain[2]
		if not is_ref and not f.walking and not r.ko and not bool(pair.get("grapple",false)):
			var chain_el := el
			var chain_wr := wr
			var guard := _tucked(r,motion,sd,s0,el,wr,head,(1.0 if near else -1.0),Uh)
			# Acabou a luta: o braço que passa da altura do rosto é comemoração, e não guarda.
			var over := brain._ended and brain.replay.is_empty()
			var cheer := smoothstep(-0.25, 0.45, (wr.y - head.y) / Uh) if over else 0.0
			if cheer > 0.0:
				# Os braços abrem em V, com o rosto livre entre eles.
				# Mão que volta para a própria cabeça ou o peito fica fechada; só o braço estendido abre.
				var folded := smoothstep(0.62, 0.80, s0.distance_to(wr) / ((r.upper_arm + r.forearm) * Uh * r.reach_k))
				var wide := wr + Vector3.BACK * (1.0 if near else -1.0) * Uh * lerpf(0.16, 0.78, folded) * cheer
				el = _joint_ik(s0, el + (wide - wr) * 0.7, wide, r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k)
				wr = wide
			if over and brain._ann <= 0.0 and brain._winner in [0, 1] and brain.rigs[brain._winner] == r:
				cheer = maxf(cheer, smoothstep(0.1, 0.5, brain._celebration_time()))
				# Mão baixa mora do lado do corpo, e não cruzada na frente do calção.
				var low := smoothstep(1.2, 2.0, (head.y - wr.y) / Uh)
				var side_z := s0.z + (1.0 if near else -1.0) * Uh * 0.42
				if low > 0.0 and (wr.z - side_z) * (1.0 if near else -1.0) < 0.0:
					var beside := Vector3(wr.x, wr.y, lerpf(wr.z, side_z, low))
					el = _joint_ik(s0, el + (beside - wr) * 0.8, beside, r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k)
					wr = beside
			# A mão que ainda empurra o alvo não volta para a guarda antes de sair dele.
			var pushing := motion.through if motion != null and sd.left(1) == motion.strike_side else 0.0
			el = guard[0].lerp(el, maxf(taken, cheer))
			wr = guard[1].lerp(wr, maxf(taken, cheer))
			if over and brain._winner in [0, 1] and brain.rigs[brain._winner] == r and _mount.x > 0.0:
				# Por cima de quem apagou: um braço sobe e desce no rosto dele, o outro segura o corpo na lona.
				var down: Dictionary = _figs[1 - brain._winner]
				var laid: PackedVector3Array = Steady.points(down)
				if laid.size() > LooseBody.NECK:
					var mark: Vector3 = laid[LooseBody.HEAD] + Vector3.UP * 0.62 * Uh
					var brace: Vector3 = laid[LooseBody.NECK].lerp(laid[LooseBody.HIP], 0.22) + Vector3.UP * 0.62 * Uh
					var mine := (_mount.y < 0.5) == (sd == "na")
					var ph := _mount.z
					var cocked := s0 + (up * 0.62 - fw * 0.10 + side * (0.75 if near else -0.75)) * Uh
					var spot := brace
					if mine:
						spot = brace.lerp(cocked, smoothstep(0.0, 0.42, ph)).lerp(mark, smoothstep(0.45, 0.60, ph)).lerp(brace, smoothstep(0.72, 1.0, ph))
					var a := r.upper_arm * Uh * r.reach_k
					var b := r.forearm * Uh * r.reach_k
					var arm := Motion.solve(s0, el, spot, side * (0.8 if near else -0.8) + up * 0.35 - fw * 0.2, a, b, 0.1, 1.0)
					el = el.lerp(arm[0], _mount.x)
					wr = wr.lerp(arm[1], _mount.x)
			var hail := brain._greet.reach(brain, maxi(0, brain.rigs.find(r)), sd.left(1) != r.lead())
			if hail > 0.0:
				# As luvas se encontram na frente do peito, cada uma do seu lado da linha.
				var spot := _v(brain._greet.meet(brain), hip.z)
				var hold := wr.lerp(spot + Vector3(-r.dir * 0.32 * Uh, 0.0, (0.26 if near else -0.26) * Uh), hail)
				var shake := Motion.solve(s0, el, hold, Vector3.DOWN + Vector3.BACK * (0.4 if near else -0.4), r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k, 0.1, 1.0)
				el = shake[0]
				wr = shake[1]
			if pushing > 0.001 and pushing > maxf(taken, cheer):
				# A volta mistura o caminho da mão e resolve o braço de novo, para os ossos não encolherem no meio.
				var tip := wr.lerp(chain_wr, pushing)
				var bent := Motion.solve(s0, el, tip, el.lerp(chain_el, pushing) - (s0 + tip) * 0.5, r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k, 0.1, 1.0)
				el = bent[0]
				wr = bent[1]
			if motion != null and motion.upright > 0.45:
				var fitted := StrikeContact.fit_guard(r, motion, sd.left(1), s0, el, wr, head)
				var standing := smoothstep(0.45, 0.91, motion.upright)
				el = el.lerp(fitted[0], standing)
				wr = wr.lerp(fitted[1], standing)
		if not swung.is_empty():
			# A mão que rodou com o corpo também não troca de lado num quadro.
			var turned: Transform3D = swung.root
			var spot := turned.affine_inverse() * _swing_point(swung, 3 + s, turned * wr)
			if spot.distance_squared_to(wr) > 0.000001:
				var bent := Motion.solve(s0, el, spot, el - (s0 + wr) * 0.5, r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k, 0.1, 1.0)
				el = bent[0]
				wr = bent[1]
		if who >= 0:
			_capture.keep(who, 3 if near else 4, wr)
		if pair.has("receive") and sd.begins_with(motion.ribs_arm if motion != null and motion.ribs_arm != "" else r.lead()):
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
			if is_ref and _ref_apart > 0.001:
				# Acompanhando a luta, cada mão fica na frente do próprio quadril. Na linha do meio
				# as duas se encontravam e ele parecia esperar de mãos cruzadas.
				wr.z = lerpf(wr.z, zz + flank*Uh*(0.86+0.10*r.belly), _ref_apart * (1.0 - lower_arm*close_arm))
				if r.duty == "arbitro" and brain.ref_free() and brain.st.get("pos","solto") == "solto":
					var ready := lower_arm * _ref_apart
					var follow := sin(_t*2.4) * .055 * flank
					wr += (up * (.19 + follow) + fw * (.16 - follow)) * Uh * ready
					el = _joint_ik(s0,el - fw * Uh * ready * .09,wr,r.upper_arm*Uh*r.reach_k,r.forearm*Uh*r.reach_k)
			if is_ref and _ref_on and _ref_cross.x > 0.0:
				# O X: antebraços cruzados acima da testa, depois os dois braços varrem para os lados.
				var a := r.upper_arm * Uh * r.reach_k
				var b := r.forearm * Uh * r.reach_k
				var crossed := neck + (up * 1.62 + fw * (0.80 if s == 0 else 0.62) - side * flank * 0.36) * Uh
				var apart := s0 + (up * 0.34 + fw * 0.62 + side * flank * 1.85) * Uh
				var arc := crossed.lerp(apart, _ref_cross.y) + (up * 0.30 + fw * 0.35) * Uh * sin(PI * _ref_cross.y)
				var out := (side * flank * 1.0 + up * 0.15 + fw * 0.35) * a
				var held_up := Motion.solve(s0, s0 + out, arc, out, a, b, 0.1, 1.0)
				el = el.lerp(held_up[0], _ref_cross.x)
				wr = wr.lerp(held_up[1], _ref_cross.x)
				# O braço solto não tem a medida exata dos ossos: a correção entra junto com o sinal, e não de uma vez.
				var fit := Motion.solve(s0, el, wr, el - (s0 + wr) * 0.5, a, b, 0.1, 1.0)
				var sure := smoothstep(0.0, 0.5, _ref_cross.x)
				el = el.lerp(fit[0], sure)
				wr = wr.lerp(fit[1], sure)
			elif is_ref and _ref_on and brain.ref_grab() > 0.01 and brain._winner in [0, 1]:
				# As duas palmas no peito e no ombro de quem ainda quer bater.
				var won: Dictionary = _figs[brain._winner]
				var base_n: Vector3 = (won.root as Node3D).transform * ((won.body as Human3D)._world[Body3D.B_CHEST] as Transform3D).origin
				# O árbitro chega girado. O alvo dos dois braços precisa
				# passar do eixo da luta para o eixo local dos ombros.
				base_n = (f.root as Node3D).transform.affine_inverse() * base_n
				var from := (hip - base_n) * Vector3(1, 0, 1)
				if from.length() > 0.2 * Uh:
					from = from.normalized()
					var a := r.upper_arm * Uh * r.reach_k
					var b := r.forearm * Uh * r.reach_k
					var palm := base_n + (from * 0.78 - Vector3.UP * (0.30 if s == 0 else 0.62)) * Uh + side * flank * 0.34 * Uh
					var hold := brain.ref_grab() * (1.0 - smoothstep(0.98, 1.30, s0.distance_to(palm) / (a + b)))
					var push := Motion.solve(s0, el, wr.lerp(palm, hold), Vector3.DOWN + side * flank * 0.6, a, b, 0.1, 1.0)
					el = el.lerp(push[0], hold)
					wr = wr.lerp(push[1], hold)
			elif is_ref and _ref_on and _ref_steps.speed > 0.4:
				# O braço vai com a perna do outro lado.
				var pump := _ref_steps.ahead(0 if s == 0 else 1, float(_ref_steps._face), Uh) * 0.30 * _ref_foot * minf(1.0, _ref_steps.speed * 0.5)
				wr += (fw * pump + up * absf(pump) * 0.12) * Uh
				el = _joint_ik(s0, el + fw * pump * Uh * 0.35, wr, r.upper_arm*Uh*r.reach_k, r.forearm*Uh*r.reach_k)
			if f.walking:
				# Na câmera de frente o punho erguido taparia o rosto: ele para na altura do peito, ao lado do queixo.
				var over := smoothstep(-0.95,-0.35,(wr-head).dot(up)/Uh) * (1.0-smoothstep(0.75,1.25,(wr-head).dot(up)/Uh))
				over *= 1.0 - smoothstep(1.25,1.9,(wr-head).dot(fw)/Uh)
				var rest := head - up*Uh*1.02 + fw*Uh*0.80 + side*flank*Uh*0.62
				wr = wr.lerp(rest,over)
				el = _joint_ik(s0,el.lerp(s0 - up*Uh*1.35 + side*flank*Uh*0.45,over),wr,r.upper_arm*Uh*r.reach_k,r.forearm*Uh*r.reach_k)
		if not walk.is_empty():
			# O gesto da entrada vem do desenho; o resto do tempo o braço é o da passada gravada.
			var act := float(pair.acts[sd])
			var a := r.upper_arm * Uh * r.reach_k
			var b := r.forearm * Uh * r.reach_k
			var free: Array = walk[sd]
			var el0 := s0 + (free[0] as Vector3) * a
			var wr0 := el0 + (free[1] as Vector3) * b
			var flank := 1.0 if near else -1.0
			wr0.z = zz + flank * maxf(flank * (wr0.z - zz), Uh * (0.80 + 0.12 * r.belly) * (1.0 - smoothstep(0.0, 0.9, absf(wr0.x - hip.x) / Uh)))
			var goal := wr0.lerp(wr + walk.shift * Vector3(1, 1, 1), act)
			var guide := el0.lerp(el + walk.shift, act)
			# O alvo do punho acompanha a caixa torácica, mesmo durante
			# a rotação do ombro. O cotovelo fica livre para abrir.
			if r.pose.has("chest_tap"):
				var tap: Vector2 = r.pose.chest_tap
				var knuckles := Vector3(1.34 - .57 * tap.y, -.67, .68 - .81 * tap.y) if near else Vector3(1.28, -.38, -.75)
				goal = goal.lerp(neck + bc * knuckles * Uh, tap.x)
				guide = guide.lerp(s0 + (bc.z * flank * .35 - up) * a, tap.x)
			var chain := Motion.solve(s0, guide, goal, guide - (s0 + goal) * 0.5, a, b, 0.1, 1.0)
			el = chain[0]
			wr = chain[1]
		if f.has("mic"):
			if r.duty == "locutor" and brain._loc_on():
				# A papeleta abre para a arquibancada, em profundidade.
				# O microfone fica abaixo do queixo mesmo no auge da chamada.
				var lift := smoothstep(1.49,2.18,brain._loc_t)*(1.0-smoothstep(3.02,3.73,brain._loc_t))
				var cue_target := head + (fw*0.91 - up*1.02 - Vector3.BACK*0.28)*Uh
				var guide := -up - Vector3.BACK*0.65
				if near:
					cue_target = head + (fw*1.25 + up*(-1.12+1.85*lift) + Vector3.BACK*(1.13+0.79*lift))*Uh
					guide = -up + Vector3.BACK*0.86
				var arm := Motion.solve(s0,el,cue_target,guide,r.upper_arm*Uh*r.reach_k,r.forearm*Uh*r.reach_k,0.15,1.0)
				el = arm[0]
				wr = arm[1]
			elif sd == "fa":
				wr.z = zz - 0.135 * Uh
			f[sd+"_hand"] = wr + (wr-el).normalized() * 0.211*Uh
		elif r.outfit == "ring":
			# Dois apoios rígidos no verso. Não usar o punho de uma pose de
			# perfil sobre ombros que giraram para a arquibancada.
			s0 = neck + bc * body.shoulder_offset(s, Uh)
			var rise := float(r.pose.get("show_lift",0.0))
			var ripple := float(r.pose.get("show_rock",0.0))
			var board_turn := -r.dir*(0.23-0.20*float(r.pose.get("show_front",0.0)))
			var along := Basis(Vector3.UP,board_turn)*Vector3.RIGHT
			var center := neck + Vector3(0.12*r.dir,1.77 + 0.31*rise,0.43)*Uh
			var aim := center - zl*Uh*(along*0.97 + Vector3.UP*deg_to_rad(ripple))
			var guide := Vector3(-zl*0.80,0.01,0.62)
			var drop := float(r.pose.get("show_drop", 0.0))
			var out := -zl * along
			if drop > 0.0:
				# A mão da frente leva a placa para o lado da coxa; a outra sai dela e acena de palma aberta.
				var ahead := along.cross(Vector3.UP)
				if near:
					aim = aim.lerp(s0 + (out * 0.62 - Vector3.UP * 1.92 + ahead * 0.30) * Uh, drop)
					guide = guide.lerp(out * 0.6 - ahead * 0.5, drop)
				else:
					var wave := float(r.pose.get("show_wave", 0.0))
					var beat := float(r.pose.get("show_beat", 0.0))
					var rest := s0 + (out * 0.34 - Vector3.UP * 2.0 + ahead * 0.12) * Uh
					var hello := s0 + (out * (0.98 + 0.17 * beat) + Vector3.UP * (0.92 - 0.03 * absf(beat)) + ahead * 0.62) * Uh
					var from := aim if wave > 0.0 and drop < 1.0 else rest
					aim = from.lerp(rest, drop).lerp(hello, wave)
					guide = guide.lerp(out * 0.75 - Vector3.UP * 0.65, drop)
			var arm := Motion.solve(s0,el,aim,guide,r.upper_arm*Uh*r.reach_k,r.forearm*Uh*r.reach_k,0.1,1.0)
			el = arm[0]
			wr = arm[1]
			f[sd+"_hand"] = wr + (wr-el).normalized() * 0.19*Uh
		elif r.duty == "promotor":
			f[sd+"_hand"] = wr + (wr-el).normalized() * 0.19*Uh
		var held_open := -1.0
		if lined > 0.0:
			var post := LineUp.arm(brain, f, f.root.transform, s0, near, hip, Uh, arm_len)
			if not post.is_empty():
				var chain := Motion.solve(s0, el, wr.lerp(post[0], post[2]), post[1], r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k, 0.1, 1.0)
				el = chain[0]
				wr = chain[1]
				held_open = post[3]
		if sd == "fa" and bool(pair.get("flag", false)):
			# Quem leva a bandeira abre o braço para fora: à frente do peito, a haste cobria o rosto na câmera de frente.
			var out := s0 - neck
			out.y = 0.0
			out = out.normalized()
			var ahead := Vector3(r.dir, 0.0, 0.0)
			var grip := s0 + (ahead * 0.30 + Vector3.UP * 0.34 + out * 0.50) * arm_len
			var low := out * 0.7 + Vector3.DOWN
			var open_arm := Motion.solve(s0, s0 + low * arm_len * 0.4, grip, low, r.upper_arm * Uh * r.reach_k, r.forearm * Uh * r.reach_k, 0.1, 1.0)
			el = open_arm[0]
			wr = open_arm[1]
		var bend := (s0 + wr) * 0.5 - el
		var hint := bend * 4.0 + fw * 0.2 + up * 0.1
		var flex := clampf(1.0 - s0.distance_to(wr) / arm_len, 0.0, 1.0)
		var tension := clampf(float(r.pose.get("flex_"+sd,0.0)),0.0,1.0)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), s0, el, hint, 1.0 + 0.012 * flex + 0.017 * tension + effort*0.010)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), el, wr, hint, 1.0+0.014*effort)
		var gd := (wr - el).normalized()
		var hand := r.hand_near if near else r.hand_far
		var impact := clampf(hand.z, 0.0, 1.0)
		var spread := clampf(hand.x, 0.0, 1.0) if hand.x >= 0.0 else 0.09 * (1.0 - reach)
		var open := clampf(maxf(spread,0.65*hand.y) * (1.0 - impact), 0.0, 1.0)
		if is_ref or f.walking:
			open = maxf(open, 0.78 if r.duty == "arbitro" else 0.55)
			if f.has("mic") and (sd == "fa" or f.has("card")):
				open = 0.12 if sd == "fa" else 0.32
		if held_open >= 0.0:
			open = held_open
		if walk.has("fist"):
			open = lerpf(open, 0.03, float(walk.fist))
		if r.pose.has("chest_tap"):
			open = lerpf(open, 0.0, Vector2(r.pose.chest_tap).x)
		if r.outfit == "ring":
			open = 0.17 if near else lerpf(0.17, 1.0, float(r.pose.get("show_wave", 0.0)))
		if sd == "fa" and bool(pair.get("flag",false)):
			# A haste fica entre a palma e os dedos, inclusive na passada gravada.
			open = 0.07
			f.carry = wr + (gd*0.224 - side*zl*0.046)*Uh
		var fore := _frame(gd, r.dir)
		if is_ref or f.walking:
			# Braço solto: o dorso fica para fora, com o polegar à frente.
			var hang := smoothstep(0.2, -0.6, gd.y)
			var dorsal := (side * zl).lerp(Vector3(fore[0]), 1.0 - hang)
			if _ref_on and _ref_cross.x > 0.0:
				# Palmas para fora no X.
				dorsal = dorsal.lerp(-fw, _ref_cross.x)
				open = maxf(open, _ref_cross.x)
			if r.outfit == "ring" and not near:
				dorsal = dorsal.lerp(Vector3.FORWARD, float(r.pose.get("show_wave", 0.0)))
			body.pose_hand(s, dorsal, open)
			if r.outfit == "ref":
				f[sd + "_hand"] = wr + gd * .22 * Uh
		else:
			var pose := Contact.hand_pose(r, pair, sd, gd, side*zl, fore[0], open, impact)
			body.pose_hand(s, pose[0], 0.0 if r.boxing else pose[1], pose[2])
			f[sd + "_glove"] = wr + gd * 0.22 * Uh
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
		var toe_mark := toe
		var tracking := 0.0
		if held > 0.001 and float(cap.firm) > 0.001:
			# Perna gravada: o pé onde ele pisou, o joelho para onde ele apontava.
			var tread: PackedVector3Array = cap.feet
			var n := 1 if ld.begins_with(r.lead()) else 0
			var firm := float(cap.firm) * smoothstep(0.0, 0.5, held)
			an = an.lerp(tread[1 + n * 3] + Vector3.BACK * zoff, firm)
			toe_mark = tread[2 + n * 3] + Vector3.BACK * zoff
			tracking = firm
			toe = toe.lerp(toe_mark, firm)
			var bent := Motion.solve(h0, kn, an, tread[3 + n * 3], r.thigh_length * Uh, r.shin_length * Uh, 0.1, 1.0)
			kn = kn.lerp(bent[0], firm)
			toe += (bent[1] as Vector3) - an
			an = bent[1]
		if motion != null:
			var shot: Dictionary = cap.get("kick", {})
			var planted := [kn, an, toe]
			var stride := motion.leg(r, pair, ld.left(1), h0, kn, an, toe)
			if not shot.is_empty():
				stride = Kick.limb(r, shot, pair, ld, h0, stride if ld == shot.leg else planted, Uh)
				if shot.straight and ld == shot.leg:
					Kick.sole(r, shot, pair, h0, stride, motion, Uh)
			elif motion.part == "l" and motion.pivot_side == ld.left(1) and motion.technique.begins_with("chute_"):
				stride = Kick.support(r, shot, motion, ld, h0, stride, Uh)
			if motion.variant != "" and motion.part == "l" and motion.strike_side == ld.left(1):
				Motion.Variation.chamber(motion.variant, motion.leg_phase.x, motion.leg_phase.y, motion.landed or motion.blocked,
					r.dir, 1. if near else -1., h0, stride, Uh)
			if pair.has("aim"):
				ShinContact.spatial(r,pair,ld.left(1),h0,stride)
			ShinContact.flight(r,motion,ld.left(1),h0,stride)
			if pair.has("aim"):
				ShinContact.whip(r,pair,ld.left(1),h0,stride)
			if float(pair.get("closure",0.0)) > 0.001:
				Contact.guard(r,pair,near,h0,stride)
			if pair.get("penetration", false):
				Contact.kneel(r, near, Uh, stride)
			kn = stride[0]
			an = stride[1]
			toe = stride[2]
		if motion != null and motion.check_lift > 0.0 and ld.begins_with(r.lead()):
			var shield := motion.shield(r,h0,ld.left(1),false)
			var check := motion.check_lift
			# A canela sobe antes de abrir para fora. Na volta, o antepé
			# já está alinhado sobre a marca quando começa a tocar a lona.
			var spread_leg := smoothstep(0.31,0.97,check)
			var lift := an.lerp(shield[1],spread_leg)
			lift.y = lerpf(an.y,shield[1].y,check)
			var bent := Motion.solve(h0,kn,lift,kn.lerp(shield[0],check)-(h0+lift)*0.5,r.thigh_length*Uh,r.shin_length*Uh,0.1,1.0)
			kn = bent[0]
			an = bent[1]
			var height := lerpf(toe.y,shield[2].y,check)
			toe = toe.lerp(shield[2],spread_leg)
			toe.y = height
			toe += an-lift
		if pair.has("receive") and ld.begins_with(r.lead()):
			# A coxa que recebe a canela vai do joelho à própria
			# articulação, não ao centro entre os dois quadris.
			pair.receive.hip = h0
			pair.receive.knee = kn
			pair.receive.ankle = an
		if not walk.is_empty():
			var step: Array = walk[ld]
			var a := r.thigh_length * Uh
			var b := r.shin_length * Uh
			var knee: Vector3 = h0 + (step[0] as Vector3) * a
			var chain := Motion.solve(h0, knee, step[1], knee - (h0 + (step[1] as Vector3)) * 0.5 + bp.x * 0.35 * Uh, a, b, 0.1, 1.0)
			kn = chain[0]
			an = chain[1]
			toe = step[2] + (an - (step[1] as Vector3))
		if is_ref and _ref_on and _ref_foot > 0.001:
			# O pé fica onde pisou no octógono, por mais que o corpo ande ou gire em cima dele.
			var home := (f.root as Node3D).transform.affine_inverse()
			# Direita com direita: pela perna de perto, as duas trocavam de pé (e cruzavam) quando ele virava de lado.
			var tread := _ref_steps.foot(1 if s == 0 else 0, Uh)
			var spot := an.lerp(home * (tread[0] as Vector3), _ref_foot)
			var tip := toe.lerp(home * (tread[1] as Vector3), _ref_foot)
			# O joelho dobra para onde o pé aponta.
			var knee := h0 + (Vector3(bp.x.x * 0.42, -0.9, bp.x.z * 0.42) + bp.z * zl * 0.10).normalized() * r.thigh_length * Uh
			knee = kn.lerp(knee, _ref_foot)
			var bent := Motion.solve(h0, knee, spot, knee - (h0 + spot) * 0.5 + bp.x * 0.25 * Uh, r.thigh_length * Uh, r.shin_length * Uh, 0.1, 1.0)
			kn = bent[0]
			an = bent[1]
			toe = tip + an - spot
		if not swung.is_empty():
			# No meio do giro o pé parte de onde pisava, por mais que o desenho já o tenha trocado de lugar.
			var root: Transform3D = swung.root
			var spot := root.affine_inverse() * _swing_point(swung, 1 + s, root * an)
			if spot.distance_squared_to(an) > 0.000001:
				var bent := Motion.solve(h0, kn, spot, kn - (h0 + an) * 0.5, r.thigh_length * Uh, r.shin_length * Uh, 0.1, 1.0)
				toe += (bent[1] as Vector3) - an
				kn = bent[0]
				an = bent[1]
			var side_knee := root.affine_inverse() * _swing_point(swung, 5 + s, root * kn)
			if side_knee.distance_squared_to(kn) > 0.000001:
				kn = Motion.solve(h0, side_knee, an, side_knee - (h0 + an) * 0.5, r.thigh_length * Uh, r.shin_length * Uh, 0.1, 1.0)[0]
		# Resolver o pivô com o ponto do antepé antes de o IK limitar o
		# alcance. Não transferir o ajuste de um golpe à passada seguinte.
		var toe_dir := (toe-an).normalized()
		toe = an + toe_dir * 0.55 * Uh
		if (motion != null and r.plant and absf(whirl) < 0.001 and walk.is_empty()
				and not r.ko and not pair.get("guard", false) and not (motion.check_lift>0.0 and ld.begins_with(r.lead()))):
			var fixed := Contact.plant(r, ld, motion, h0, kn, an, toe, toe_mark, tracking, Uh)
			kn = fixed[0]
			an = fixed[1]
			toe = fixed[2]
			toe_dir = (toe-an).normalized()
			# Quando quem acabou de apoiar inicia um chute, a emenda das
			# poses pode levar os dois pontos alguns milímetros sob a lona.
			var depth := minf(an.y,toe.y)
			if depth < 0.0 and kn.y > 0.34*Uh:
				an.y -= depth
				toe.y -= depth
			var drop: float = motion.plant_depth(r,ld,minf(an.y,toe.y))
			an.y -= drop
			toe.y -= drop
			kn = motion.support_knee(body,r,s,ld,h0,kn,an,toe)
		# Um único decalque de custo fixo por pé. Encurta no pivô,
		# acompanha a ponta do pé e gira com a mudança de base.
		if not is_ref:
			f[ld + "_foot"] = toe.lerp(an, 0.38)
		# Os lutadores em ação recebem a sombra só depois da correção dos apoios.
		if is_ref or f.walking or f.get("staged", false) or not f.has("staged"):
			_sole_shadow(f[ld + "_contact"], an, toe, Uh)
		var lhint := (kn - (h0 + an) * 0.5) * 4.0 + fw * 0.2
		if not is_ref and not f.walking:
			var axis := Rig2D.DrapeMotion.leg_axis(r.pose,ld,h0,kn)
			if s==0:
				thigh_a = axis
			else:
				Rig2D.DrapeMotion.bind_panels(body.cloth_mat,r,Uh,thigh_a,axis,up)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), h0, kn, lhint,1.0+0.020*float(r.pose.get("quad_"+ld,0.0)))
		body.pose_limb(Body3D.side_bone(s, Body3D.P_SHIN), kn, an, lhint)
		body.pose_foot(s, an, toe)
		spots[LooseBody.SH + s] = s0
		spots[LooseBody.EL + s] = el
		spots[LooseBody.WR + s] = wr
		spots[LooseBody.HP + s] = h0
		spots[LooseBody.KN + s] = kn
		spots[LooseBody.AN + s] = an
		spots[LooseBody.TO + s] = toe
	var loose := {} if is_ref or f.walking or not walk.is_empty() else _let_go(f, r, spots, Uh, [lower[1], tf[1], bp.y, bc.y, breath])
	if not loose.is_empty():
		_lay(f, r, loose, Uh)
		var spot: PackedVector3Array = loose.points
		hip = spot[LooseBody.HIP]
		neck = spot[LooseBody.NECK]
		head = spot[LooseBody.HEAD]
		waist_pt = hip.lerp(neck, 0.34)
		up = (neck - hip).normalized()
		fw = LooseBody.chest_of(spot).x
		nape = Human3D.Cervical.nape(body.head_offset(), loose.get("stem", head - neck), (tf[0] if float(loose.get("w", 1.0)) < 0.5 else fw) if loose.has("stem") else fw)
		if loose.has("spine"):
			waist_pt = hip + ((loose.spine[0] as Vector3).normalized() * 0.65 + up * 0.35).normalized() * hip.distance_to(neck) * 0.36
		f.frame_hip = hip
	if not swung.is_empty() and loose.is_empty():
		f.root.transform = swung.root
	if not is_ref and _quality != null and _quality.level >= FightQuality.BALANCED and _lens != null:
		f.shutter_pose = loose.get("points",spots)
	if f.has("pool"):
		var pool: CanvasShadows = f.pool
		pool.visible = not f.walking and _scene != "entrada"
		if pool.visible:
			pool.project_pose(loose.get("points", spots), Uh, f.root.transform.basis, f.root.transform.origin)
			f.shadow.modulate.a *= .17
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
			var paper := note + (up*0.32 + fw*0.095) * Uh
			var away := (fw + side * 0.17).normalized()
			var edge := up.cross(away).normalized()
			_ell(f.card,paper,edge,up,away,Vector3(0.69,0.485,0.041)*Uh)
			_ell(f.gold,paper + up*0.17*Uh,edge,up,away,Vector3(0.696,0.03,0.046)*Uh)
			_ell(f.sheet,paper - away*0.023*Uh,edge,up,away,Vector3(0.636,0.432,0.006)*Uh)
			f.stamp.transform = Transform3D(Basis(edge,up,away).scaled(Vector3.ONE*Uh),paper + away*0.037*Uh)
	# O queixo acompanha o pescoço, com uma pequena correção de guarda:
	# quem está de pé mantém os olhos no oponente enquanto o peito gira.
	if not is_ref:
		f.frame_head = head
	else:
		f.official_head = head
	var hfr := _frame(nape,r.dir)
	var hu: Vector3 = hfr[1]
	var turn := clampf(phi * 0.13,-0.13,0.13) * (1.0 - held)
	if is_ref and _ref_on and fronted <= 0.0 and _ref_loose > 0.0:
		var local := (f.root as Node3D).basis.inverse() * _ref_steps.sight
		turn += clampf(atan2(-r.dir * local.z, r.dir * local.x), -0.59, 0.59) * smoothstep(0.0, 1.0, _ref_loose)
	if motion != null:
		turn += motion.turn_head
	if resting:
		var foe: Vector3 = pair.head
		var distance := maxf(0.48,Vector2(foe.x-head.x,foe.y-head.y).length())
		var look_at_foe := clampf(atan2(head.z-foe.z,distance)*r.dir,-0.38,0.38)
		turn += look_at_foe * (1.0 - 0.65 * r.wince)
	turn += snap.x
	if r.outfit == "ring":
		turn = -r.dir*deg_to_rad(19.0 + 69.0*float(r.pose.get("show_look",0.0)))
	hu = Basis(Vector3.RIGHT, snap.y * 0.6) * Basis(Vector3.FORWARD, snap.z * 0.75 * r.dir) * hu
	hfr[0] = (Vector3(hfr[0]) - hu * hu.dot(hfr[0])).normalized()
	var hf: Vector3 = Basis(hu,turn) * hfr[0]
	if held > 0.001:
		# Queixo guardado e olhos no adversário por baixo da sobrancelha.
		var sight: Vector3 = ((pair.head as Vector3) - head) * Vector3(1, 0, 1)
		if sight.length_squared() > 0.01:
			var tuck := clampf(-float((cap.pose as PackedVector3Array)[Capture.HEAD_F].y), 0.02, 0.42) * 0.34 + 0.055
			var gaze := sight.normalized()
			gaze = (Basis(Vector3.UP, snap.x) * gaze - Vector3.UP * tuck).normalized()
			var level := Capture.frame(gaze, hu.lerp(Vector3.UP, 0.35))
			var mine := Basis(hf, hu, hf.cross(hu)).orthonormalized().get_rotation_quaternion().slerp(level.get_rotation_quaternion(), held * 0.8)
			hf = Basis(mine).x
			hu = Basis(mine).y
	if not walk.is_empty():
		var gaze := (walk.look as Vector3) - Vector3.UP * (float(walk.nod) + (walk.look as Vector3).y * 0.7)
		var level := Capture.frame(gaze.normalized(), hu.lerp(Vector3.UP, 0.4))
		hf = level.x
		hu = level.y
	if loose.has("gaze"):
		# Subindo, os olhos já estão no adversário.
		var sight: Vector3 = loose.gaze
		var level := Capture.frame(sight.normalized() if sight.length() > 0.01 else hf, nape)
		var mine := Capture.frame(hf, hu).get_rotation_quaternion().slerp(level.get_rotation_quaternion(), clampf(sight.length(), 0.0, 1.0))
		hf = Basis(mine).x
		hu = Basis(mine).y
	elif not loose.is_empty():
		var chest := LooseBody.chest_of(loose.points)
		hu = nape
		hf = Basis(hu, float(loose.roll)) * (chest.x - hu * hu.dot(chest.x)).normalized()
	if loose.has("turn"):
		# O estalo da pancada gira o crânio inteiro, por cima de para onde ele olhava.
		var whip := Basis(Reel._turn(loose.turn))
		hf = whip * hf
		hu = whip * hu
	# Para onde quer que ele olhe, o pescoço não vira mais do que um pescoço.
	var skull := Biomech.nape((body._world[Body3D.B_CHEST] as Transform3D).basis.orthonormalized(), Basis(hf, hu, hf.cross(hu).normalized()).orthonormalized())
	hf = skull.x
	hu = skull.y
	var lateral := hf.cross(hu).normalized() * r.dir
	var head_scale := AthleteAnatomy.cranial_scale(r.face)
	var hr := Uh * head_scale
	f.frame_face = hf
	body.pose_block(Body3D.B_HEAD, head, Basis(hf, hu, hf.cross(hu).normalized()),Vector3.ONE * head_scale)
	f.settled = [waist_pt, pair.get("head",head+hf*30.0*hr)]
	body.settle(f.settled[0], f.settled[1])
	body.bound()
	if f.has("strap"):
		# Depois da coluna assentada, para o couro não atrasar um quadro em relação ao corpo.
		f.strap.visible = r.belt > 0.05
		for more: BeltProp in (f.get("straps", {}) as Dictionary).values():
			more.visible = false
		if f.strap.visible:
			_pose_belt(f, f.settled[0], fw, up, Uh)
	# A rigidez depende da carga deste quadro. Avaliar antes da expressão,
	# mas após a correção dos pés e da guarda, inclusive ao rebobinar.
	if not is_ref and not f.walking:
		body.damage(brain._fx, brain.rigs.find(r))
	# Expressão: esforço, dor e fôlego movem pálpebra, testa, boca e dentes.
	var strain := clampf(.64*r.effort+.59*effort+.53*acting.x,0.,1.)
	var recoil := clampf(maxf(r.wince,acting.w),0.,1.)
	var groggy := r.ko and brain.awake_ko()
	var blink := (0.52 + 0.16 * sin(brain._rt * 3.1) if groggy else 1.0) if r.ko else clampf(maxf(r.blink,recoil*.974)+strain*.136+r.winded*.071,0.,1.)
	blink = maxf(blink,acting.w*0.96)
	var opening := clampf(maxf(r.talk,r.gasp)+r.winded*0.44+r.effort*0.23,0.0,1.0)
	opening = clampf(maxf(opening,0.56*exhale+0.39*acting.z)*(1.0-0.37*acting.y),0.0,1.0)
	if r.ko:
		opening = maxf(opening, 0.35)
	var grit := clampf(0.75*strain*(1.0-opening)+0.5*recoil,0.0,1.0)
	# Guarda e recuperação respiram diferente. Os lábios quase se
	# fecham sobre o protetor até que o atleta solte ar ou perca fôlego.
	var habit := float(absi(int(r.face.get("texture_seed",0))) % 73) / 72.0
	var resolve := 0.0 if is_ref or f.walking else lerpf(.12,.32,habit)
	if not is_ref and not f.walking and not r.ko:
		var need := clampf(maxf(maxf(r.winded,exhale),maxf(r.gasp,r.talk)) + .36*strain + .74*recoil,0.,1.)
		opening *= lerpf(.37+.11*habit,1.,smoothstep(.14,.82,need))
		blink *= 1. - .42*(1. - smoothstep(.12,.68,blink))
	if not walk.is_empty():
		opening = maxf(opening * 0.35, float(walk.get("exhale", 0.0)))
		grit = 0.0
		strain *= 0.4
		resolve = 0.16
	if r.outfit == "ring":
		# Ela sorri para a plateia: nada da respiração e da tensão de quem luta.
		# Os dentes de cima aparecem, e no aceno a boca abre um pouco mais.
		opening = 0.04 + 0.14 * float(r.pose.get("show_wave", 0.0))
		grit = 0.84 + 0.05 * sin(_t * 0.9 + r.staff_phase)
		strain = 0.0
		recoil = 0.0
		resolve = 0.0
		r.smirk = 0.56
	body.mood(blink,opening,grit,clampf(resolve+0.6*strain+0.55*recoil,0.0,1.0),clampf(resolve*.23+.40*strain+.56*recoil,0.0,1.0),clampf(r.smirk,0.0,1.0))
	if absf(_t - float(f.get("worn_at", -9.0))) > 0.12:
		# Numa cena de gente gravada quem balança o cabelo é `Actor.wear`, com a cabeça no lugar final.
		body.hair_move(hf,hu,r,_film_dt)
	if not is_ref:
		body.surface.set_shader_parameter("expression",Vector4(strain,recoil,opening,r.winded))
		# O que a luva pegou do rosto do outro fica nela: seca, mas não some no round seguinte.
		var kept := maxf(maxf(r.harm.stain[1].x, r.harm.stain[1].y), 0.6 * maxf(r.harm.stain[0].x, r.harm.stain[0].y)) if r.harm != null else 0.0
		var mark := clampf(maxf(r.glove_blood, 0.9 * kept),0.0,0.82) if AppSettings.injuries == 0 else 0.0
		if body.glove_mat != null:
			body.glove_mat.set_shader_parameter("transfer",mark)
			if not r.boxing:
				body.glove_mat.set_shader_parameter("padding",MmaGlove.response(r))
	if f.locks != null:
		f.locks_pose = [head, hf, hu, hr, neck, waist_pt]
		f.locks.pose(r, head, hf, hu, hr, neck, waist_pt)
	if f.hat != null:
		WalkHat3D.pose(f.hat, body)
	if f.medic != null:
		f.medic.pose(body, _film_dt)


## O golpe girado vira o corpo inteiro em volta do próprio eixo. No quadro em que o desenho troca de
## lado, ou um lance emenda no outro, o corpo segue de onde estava e com a velocidade que tinha: a
## diferença some no resto do movimento.
func _swing_round(f: Dictionary, r: Rig2D, hip: Vector3, whirl: float) -> Dictionary:
	var i := brain.rigs.find(r)
	if i < 0 or i > 1:
		return {}
	var t: Dictionary = f.get("swing", {})
	if brain.in_replay():
		var take := PackedVector3Array()
		if brain.capture_tape.size() == 2 and (brain.capture_tape[i] as Array).size() > 5:
			take = brain.capture_tape[i][5]
		t = {"left": take, "live": false}
	else:
		if int(t.get("tick", -9)) != _tick - 1:
			t = {"at": PackedVector3Array(), "was": _nowhere(), "gap": _nowhere(), "ages": PackedFloat32Array([1, 1, 1, 1, 1, 1, 1]), "dir": r.dir, "whirl": 0.0, "live": true}
		var known := not (t.at as PackedVector3Array).is_empty()
		t.flip = known and float(t.dir) != r.dir and (whirl != 0.0 or float(t.whirl) != 0.0)
		# Na emenda de dois lances o tronco e as mãos já têm a passagem deles; faltavam as pernas.
		t.swap = known and _capture.swapped(i)
		t.dt = maxf(_dt, _capture.lapse(i))
		t.dir = r.dir
		t.whirl = whirl
		t.tick = _tick
		t.left = _nowhere()
		var fresh := (t.at as PackedVector3Array).is_empty()
		t.pace = _nowhere()
		t.kept = false
		if fresh:
			t.at = _nowhere()
		elif float(t.get("seen", 0.0)) > 1.0:
			for n in PARTS:
				t.pace[n] = (t.at[n] - t.was[n]).limit_length(1.6)
		t.was = (t.at as PackedVector3Array).duplicate()
		t.seen = 0.0 if fresh else float(t.get("seen", 0.0)) + 1.0
	f.swing = t
	var axis := Vector3(hip.x, 0.0, hip.z)
	var spin := Transform3D(Basis(Vector3.UP, whirl), axis - Basis(Vector3.UP, whirl) * axis) if whirl != 0.0 else Transform3D.IDENTITY
	spin.origin += _swing_point(t, 0, hip) - hip
	t.root = spin
	return t


## Quadril, pés, punhos e joelhos sem diferença nenhuma.
const PARTS := 7
const LEGS := [1, 2, 5, 6]


static func _nowhere() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(PARTS)
	return out


func _swing_point(t: Dictionary, part: int, to: Vector3) -> Vector3:
	var left: PackedVector3Array = t.left
	if not bool(t.live):
		return to + left[part] if part < left.size() else to
	var at: PackedVector3Array = t.at
	var gap: PackedVector3Array = t.gap
	var ages: PackedFloat32Array = t.ages
	ages[part] += float(t.dt)
	if t.flip or (t.swap and part in LEGS):
		ages[part] = float(t.dt)
		gap[part] = (at[part] + (t.pace as PackedVector3Array)[part] - to).limit_length(4.0)
	t.ages = ages
	left[part] = gap[part] * pow(clampf(1.0 - ages[part] / 0.18, 0.0, 1.0), 1.6)
	t.kept = bool(t.kept) or left[part] != Vector3.ZERO
	at[part] = to + left[part]
	t.at = at
	t.gap = gap
	t.left = left
	return at[part]


## O corpo de quem apagou, ou de quem caiu no knockdown: a queda da transmissão guia e os pontos soltos
## fazem o resto. Na reprise saem da gravação da luta. Vazio quando a pose da transmissão manda sozinha.
func _let_go(f: Dictionary, r: Rig2D, goal: PackedVector3Array, u: float, line: Array) -> Dictionary:
	var i := brain.rigs.find(r)
	if i < 0 or i > 1:
		return {}
	var out := {}
	# Quem manda no corpo neste quadro.
	var by := "desenho"
	if brain.in_replay():
		_loose[i] = null
		_rising[i] = null
		_blow.drop(i)
		_fist.drop(i)
		_reel.drop(i)
		_base.stand.drop(i)
		_base.seam.drop(i)
		if brain.capture_tape.size() == 2 and (brain.capture_tape[i] as Array).size() > 4:
			var take: PackedVector3Array = brain.capture_tape[i][4]
			if take.size() > LooseBody.COUNT:
				out = {"points": take.slice(0, LooseBody.COUNT), "roll": take[LooseBody.COUNT].x}
				if take[LooseBody.COUNT].y > 0.0:
					out.air = take[LooseBody.COUNT].y
					out.w = 1.0 - take[LooseBody.COUNT].z
				if take.size() > LooseBody.COUNT + 1:
					out.gaze = take[LooseBody.COUNT + 1]
				if take.size() > LooseBody.COUNT + 4:
					out.spine = [take[LooseBody.COUNT + 2], take[LooseBody.COUNT + 3]]
					out.palms = take[LooseBody.COUNT + 4]
				if take.size() > LooseBody.COUNT + 6:
					out.touch = take.slice(LooseBody.COUNT + 5, LooseBody.COUNT + 7)
				if take.size() > LooseBody.COUNT + 8:
					out.turn = take[LooseBody.COUNT + 7]
					out.stem = take[LooseBody.COUNT + 8]
		f.erase("spots")
		if not out.is_empty():
			# A fita já traz a pose certa: aqui só se sabe para onde cada joelho e cada cotovelo aponta.
			var same := (out.points as PackedVector3Array).duplicate()
			out.knees = _joints.legs(i, same, out.spine[0] if out.has("spine") else line[2], u, _dt, _tick)
			out.elbows = _joints.arms(i, same, _rib_cage(same, out, line), _dt)
		_free[i] = out
		f.real = float(out.get("w", 0.0))
		f.ram = Vector2(-1, 0)
		return out
	if not brain._ended or brain._method != "FIN" or _floor.live:
		_rest[i] = []
	elif i == 1 - brain._winner and not AppSettings.reduce_motion and not r.boxing:
		goal = _stay(f, i, goal, u)
	var plain := goal
	var tied := _tie.weight > 0.0 and not (_tie.shown[i] as PackedVector3Array).is_empty()
	if tied:
		goal = _tie.over(i, goal)
	goal = _floor.over(i, goal)
	var fall := clampf(float(r.pose.get("fall_mix", 0.0)), 0.0, 1.0) if not AppSettings.reduce_motion else 0.0
	if brain.aid.on and r.ko:
		# Quem volta a si deixa de ser peso morto: a pose dele assume o corpo aos poucos.
		fall *= 1.0 - smoothstep(0.0, 1.0, brain.aid.wake)
	if fall > 0.02:
		var clock := brain._end_t if brain._ended else float(brain._act.get("p", 0.0)) * float(brain._act.get("dur", 1.0))
		var body: LooseBody = _loose[i]
		if body == null:
			body = LooseBody.new()
			var seen: Array = f.get("spots", [])
			var fresh := seen.size() == 3 and int(seen[2]) == _tick - 1
			var now: PackedVector3Array = seen[0] if fresh else goal
			var before: PackedVector3Array = seen[1] if fresh else goal
			# O sentido do giro é o do tranco que a cabeça levou.
			var key := brain._act_n + int(r.face.get("texture_seed", 7)) % 977
			var luck := Vector2(brain._hash01(key, 31 + i), brain._hash01(key, 57 + i))
			var spin := clampf(_twirl[i].x, -1.0, 1.0)
			if absf(spin) < 0.12:
				spin = (luck.x - 0.5) * 0.7
			var pounce := brain._ended and brain._follow > 0
			body.start(now, before, maxf(_dt, 0.008), goal, u, spin * (0.2 if pounce else 0.62), clampf(_twirl[i].y * 1.6, -1.0, 1.0), 0.0 if r.ko else 1.0, luck, clock, brain.bounds + 0.35,
				_blown_how(i, r) if r.ko else {})
			_loose[i] = body
		body.follow(goal, clock)
		out = {"points": LooseBody.blend(goal, body.points, smoothstep(0.0, 0.92, fall)), "roll": body.roll * fall}
		by = "solto"
	else:
		_loose[i] = null
		out = _get_up(f, r, i, goal, plain, u)
		if not out.is_empty():
			by = "levanta"
		if out.is_empty() and not (_rest[i] as Array).is_empty() and not _floor.busy:
			out = {"points": goal, "roll": 0.0}
			by = "fim"
		if out.is_empty() and _floor.busy:
			by = "chao"
			var w := smoothstep(0.0, 1.0, _floor.weight)
			var held: Array = _floor.spine[i]
			var seen: Array = f.get("spots", [])
			if _floor.weight < 1.0 and seen.size() == 3 and int(seen[2]) == _tick - 1:
				goal = Mat.brake(seen[0], goal, _dt, u, _floor.quick(i))
			out = {"points": goal, "roll": 0.0, "gaze": _floor.gaze[i] * w, "spine": [(line[0] as Vector3).lerp(held[0], w), (line[1] as Vector3).lerp(held[1], w)],
				"palms": Vector3(_floor.open[i].x, _floor.open[i].y, w), "touch": _floor.touch(i)}
			if tied and _floor.weight <= 0.0:
				out = _tied(f, i, goal, u, line)
				by = "clinch"
		elif out.is_empty() and tied:
			out = _tied(f, i, goal, u, line)
			by = "clinch"
		elif out.is_empty() and not AppSettings.reduce_motion and paired_now():
			var seen: Array = f.get("spots", [])
			# A caminhada do canto manda sozinha até os pés estarem na guarda. Depois a sobra dela é a pose de onde o golpe sai.
			var walk := _corner[i].drive(self, f, i, goal, line, u)
			if _corner[i].on:
				out = walk
				by = "canto"
				_blow.drop(i)
				_fist.drop(i)
				_reel.drop(i)
			elif standing and OnFeet.loose(i, brain, r):
				by = "base"
				out = _base.drive(self, i, r, f, goal, line, u)
				_base.hand_feet(self, i, r, f, out.points, u)
				var up := _fist.lifted(i) if _fist.busy(i) else (_blow.lifted(i) if _blow.busy(i) else _base.stand.lifted(i))
				var back := 0 if (r.rear() == "n") == (r.dir > 0.0) else 1
				_capture.aloft(i, up[back], up[1 - back])
			else:
				by = "desenho"
				_fist.solo[i] = false
				_blow.solo[i] = false
				if not walk.is_empty():
					goal = walk.points
				var slip := _slipped(i, r, goal, line, u)
				if not slip.is_empty():
					goal = slip.points
					line = line.duplicate()
					line[2] = slip.spine[0]
					line[3] = slip.spine[1]
				_blow.figs = _figs
				var fresh := seen.size() == 3 and int(seen[2]) == _tick - 1
				# O soco sai da pose que está na tela; o chute, a checagem e a defesa saem do soco que ainda volta.
				var fist := _fist.over(i, brain, r, f, goal, seen[0] if fresh else PackedVector3Array(), seen[1] if fresh else PackedVector3Array(), u,
					[line[2], line[3], line[4]], f.get("ups", []) if fresh else [], _figs[1 - i], _dt)
				if _fist.began(i):
					# A pose de onde ele sai já tem o chute que voltava e o balanço da pancada que levou.
					_blow.drop(i)
					_reel.drop(i)
				brain.stand_at(i, _fist.owed(i))
				out = _blow.over(i, brain, r, f.body, fist.points if not fist.is_empty() else goal, seen[0] if fresh else PackedVector3Array(), u, [line[2], line[3], line[4]], _figs[1 - i], _dt)
				if out.is_empty():
					out = fist if not fist.is_empty() else slip
				else:
					_fist.drop(i)
				_hand_feet_back(i, r, f, u)
				var up := _fist.lifted(i) if _fist.busy(i) else _blow.lifted(i)
				var back := 0 if (r.rear() == "n") == (r.dir > 0.0) else 1
				_capture.aloft(i, up[back], up[1 - back])
				if not r.ko and String(brain.st.get("pos", "solto")) == "solto":
					_reel.brace(i, exp(-_dt * 36.0 * maxf(_fist.grip(i), _blow.grip(i))))
					out = _reel.over(i, brain, r, f, _figs[1 - i], out, goal, [line[2], line[3], line[4]], u, _blow)
				else:
					_reel.drop(i)
				if out.is_empty():
					out = walk
		else:
			_blow.drop(i)
			_fist.drop(i)
			_reel.drop(i)
	if fall > 0.02:
		_blow.drop(i)
		_fist.drop(i)
		_reel.drop(i)
	elif _shove.busy() and not r.ko and paired_now():
		out = _shove.over(i, r, out, goal, [line[2], line[3], line[4]], _shown(1 - i), u)
	if brain._ended and i == brain._winner and not AppSettings.reduce_motion:
		out = _pounced(i, r, f, out, goal, u)
	if standing and not AppSettings.reduce_motion and not r.boxing:
		out = _base.join(self, i, r, f, out, goal, line, u, by)
	if by in UPRIGHT and paired_now() and not AppSettings.reduce_motion:
		out = _bend_right(i, f, out, goal, line, u)
	f.owner = by
	_free[i] = out
	f.ups = out.spine if out.has("spine") else [line[2], line[3]]
	f.real = float(out.get("w", 0.0))
	f.ram = _blow.ram(i)
	var shown: PackedVector3Array = out.points if not out.is_empty() else goal
	var last: Array = f.get("spots", [])
	f.spots = [shown, last[0] if last.size() == 3 and int(last[2]) == _tick - 1 else shown, _tick]
	return out


## Quem está de pé, mande quem mandar no corpo: o joelho dobra para a frente e o pé acompanha o joelho.
const UPRIGHT := ["desenho", "base", "canto", "clinch"]


func _bend_right(i: int, f: Dictionary, out: Dictionary, goal: PackedVector3Array, line: Array, u: float) -> Dictionary:
	var was: PackedVector3Array = out.points if out.has("points") else goal
	var at := was.duplicate()
	var seen: Array = f.get("spots", [])
	var cut := seen.size() != 3 or int(seen[2]) != _tick - 1
	var ways := _joints.legs(i, at, out.spine[0] if out.has("spine") else line[2], u, _dt, _tick, cut)
	var ribs := _rib_cage(at, out, line)
	var wings := _joints.arms(i, at, ribs, _dt)
	if out.has("points") and String(brain.st.get("pos", "solto")) == "solto":
		# A mão não segura nada: o braço que passou para trás das costas volta inteiro.
		for s in 2:
			var had := at[LooseBody.SH + s].direction_to(at[LooseBody.WR + s])
			Biomech.socket(ribs.transposed(), at, s, 1.0)
			wings[s] = LooseBody.Limbs.swing(had, at[LooseBody.SH + s].direction_to(at[LooseBody.WR + s]), wings[s])
	if not out.has("points"):
		var same := true
		for n: int in [LooseBody.EL, LooseBody.EL + 1, LooseBody.KN, LooseBody.KN + 1, LooseBody.AN, LooseBody.AN + 1, LooseBody.TO, LooseBody.TO + 1]:
			same = same and at[n].distance_squared_to(was[n]) < 0.00002 * u * u
		if same:
			return out
		out = {"roll": 0.0, "gaze": Vector3.ZERO, "spine": [line[2], line[3]], "palms": Vector3(0.15, 0.15, 0.0), "air": float(line[4]), "w": 0.0}
	else:
		out = out.duplicate()
	out.points = at
	out.knees = ways
	out.elbows = wings
	return out


static func _rib_cage(p: PackedVector3Array, out: Dictionary, line: Array) -> Basis:
	return LooseBody._basis(out.spine[1] if out.has("spine") else line[3], p[LooseBody.SH] - p[LooseBody.SH + 1])


## O jeito de cair de quem apagou: o da transmissão, com a linha do golpe no mundo e os dados desta queda.
func _blown_how(i: int, r: Rig2D) -> Dictionary:
	var how := brain.fall_manner(i, r)
	if not how.is_empty():
		how.merge(_reel.blow(i))
		var key := brain._act_n + int(r.face.get("texture_seed", 7)) % 977
		how.dice = LooseBody.fresh(key, int(how.kind), [brain._hash01(key, 71 + i), brain._hash01(key, 89 + i), brain._hash01(key, 107 + i)])
	return how


## Quanto a cabeça, o peito e a bacia do atleta estavam fora da pose quando o outro mirou nele. Na reprise, o que a fita guardou.
func _reeled(i: int) -> PackedVector3Array:
	if not brain.in_replay():
		_aimed[i] = PackedVector3Array([_reel.moved(i, 0), _reel.moved(i, 1), _reel.moved(i, 2)])
	elif brain.capture_tape.size() == 2 and (brain.capture_tape[i] as Array).size() > 9 and (brain.capture_tape[i][9] as PackedVector3Array).size() == 3:
		return brain.capture_tape[i][9]
	else:
		return PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
	return _aimed[i]


## A cabeça fora da linha na luta de boxe jogada (`slip_3d.gd`). `slipping` desliga a camada nas folhas de comparação.
var slipping := true


func _slipped(i: int, r: Rig2D, goal: PackedVector3Array, line: Array, u: float) -> Dictionary:
	if not slipping or not brain.boxed() or not r.boxing or r.ko or String(brain.st.get("pos", "solto")) != "solto":
		return {}
	var foe: Array = _figs[1 - i].get("spots", [])
	var way: Vector3 = (foe[0][LooseBody.HIP] - goal[LooseBody.HIP]) * Vector3(1, 0, 1) if foe.size() == 3 else Vector3.ZERO
	way = way.normalized() if way.length() > 0.2 * u else Vector3(r.dir, 0, 0)
	return Slip.over(brain._ducks[i], float(brain._tipped[i]), r, goal, [line[2], line[3], line[4]], u, way)


## O empurrão que abre espaço na saída da pegada.
var _shove := Shove.new()
var _pounce := Pounce.new()
var _leaps := 0


## Os golpes por cima de quem apagou (`pounce_3d.gd`): a sequência inteira é do corpo em volume, do arranque até levantar.
func _pounced(i: int, r: Rig2D, f: Dictionary, out: Dictionary, goal: PackedVector3Array, u: float) -> Dictionary:
	var plan := brain.pounce_plan()
	if plan.is_empty():
		_pounce.clear()
		brain.laid_side = Vector3.INF
		return out
	var seen: Array = f.get("spots", [])
	var now: PackedVector3Array = seen[0] if seen.size() == 3 and int(seen[2]) == _tick - 1 else goal
	var got := _pounce.over(plan, brain._end_t, now, out.points if out.has("points") else goal, _shown(1 - i), r, f.body, u, _dt, brain.bounds)
	brain.laid_side = _pounce.seat() if _pounce.busy() else Vector3.INF
	if got.is_empty():
		return out
	var down: LooseBody = _loose[1 - i]
	if _pounce.landed(plan, brain._end_t) > 0 and down != null:
		down.knock(LooseBody.HEAD, (_pounce.line() * 7.0 + Vector3.UP * 2.2) * u)
	return got


func _shown(i: int) -> PackedVector3Array:
	var spots: Array = _figs[i].get("spots", [])
	return spots[0] if spots.size() == 3 else PackedVector3Array()


## Os dois atletas em cena, na luta.
func paired_now() -> bool:
	return _figs.size() == 2 and not brain._loc_on()


## Depois de um golpe de corpo inteiro a passada continua dos pés que estão na tela, e não de onde o desenho os tinha.
func _hand_feet_back(i: int, r: Rig2D, f: Dictionary, u: float) -> void:
	var feet := _fist.feet_back(i) if _fist.busy(i) else _blow.feet_back(i)
	if feet.is_empty():
		return
	var j: Dictionary = f.joints
	var toes := {}
	for s in 2:
		toes["nl" if r.dir * (1.0 if s == 0 else -1.0) > 0.0 else "fl"] = feet[s]
	_capture.stand_at(i, toes[r.rear() + "l"], toes[r.lead() + "l"], u)
	for ld: String in toes:
		var toe: Vector3 = toes[ld]
		if toe.y < 0.05 * u:
			var flat := (j[ld + "_toe"] as Vector2).x - (j[ld + "_an"] as Vector2).x
			r.tread[ld] = Vector2(toe.x - flat, toe.z - float(r.pose.get("zz", 0.0)) - (0.12 if ld == "nl" else -0.12) * u)


## O clinch em volume (`clinch_3d.gd`), misturado com a pose da transmissão na entrada e na saída.
func _tied(f: Dictionary, i: int, goal: PackedVector3Array, u: float, line: Array) -> Dictionary:
	var w := smoothstep(0.0, 1.0, _tie.weight)
	var held: Array = _tie.spine[i]
	var seen: Array = f.get("spots", [])
	if _tie.weight < 1.0 and seen.size() == 3 and int(seen[2]) == _tick - 1:
		goal = Mat.brake(seen[0], goal, _dt, u, _tie.quick(i))
	return {"points": goal, "roll": 0.0, "gaze": _tie.gaze[i] * w, "spine": [(line[0] as Vector3).lerp(held[0], w), (line[1] as Vector3).lerp(held[1], w)],
		"palms": Vector3(_tie.open[i].x, _tie.open[i].y, w), "touch": _tie.touch(i)}


## Quem estava de costas na lona e volta a ficar em pé sobe com o movimento gravado (`rise_3d.gd`).
## `plain` é a pose da transmissão sem a do chão: diz onde ele para.
func _get_up(f: Dictionary, r: Rig2D, i: int, goal: PackedVector3Array, plain: PackedVector3Array, u: float) -> Dictionary:
	var act: Dictionary = brain._act
	if brain._ended and brain._method == "FIN" and i == brain._winner and not AppSettings.reduce_motion and not r.boxing:
		return _rise_winner(f, r, i, goal, plain, u)
	if not act.has("rise_to") or AppSettings.reduce_motion or r.boxing or String(brain.st.get("pos", "")) != "solto" or i == clampi(int(brain._prev.get("top", 0)), 0, 1):
		_rising[i] = null
		return {}
	var known: Array = _rising[i] if _rising[i] != null else []
	if known.is_empty() or int(known[0]) != brain._act_n:
		var seen: Array = f.get("spots", [])
		var from: PackedVector3Array = seen[0] if seen.size() == 3 and int(seen[2]) == _tick - 1 else goal
		var rise: Rise = Rise.new() if Rise.fits(from, u) and float(act.p) < 0.2 else null
		if rise != null:
			rise.start(from)
		known = [brain._act_n, rise]
		_rising[i] = known
	if known[1] == null:
		return {}
	return (known[1] as Rise).pose(goal, r, f.body, clampf(float(act.p), 0.0, 1.0), Vector3(float(act.rise_to[0][i]), 0.0, goal[LooseBody.HIP].z), float(act.rise_to[1][i]), u)


## Quem foi finalizado fica onde a pegada soltou, virado para onde já estava, até se levantar.
func _stay(f: Dictionary, i: int, goal: PackedVector3Array, u: float) -> PackedVector3Array:
	var known: Array = _rest[i]
	if known.is_empty():
		var seen: Array = f.get("spots", [])
		if _floor.weight < 0.5 or seen.size() != 3 or int(seen[2]) != _tick - 1:
			return goal
		var spot: Vector3 = seen[0][LooseBody.HIP]
		var other: Array = _figs[1 - i].get("spots", [])
		if other.size() == 3 and (other[0][LooseBody.HIP] as Vector3).distance_to(spot) < 1.3 * u:
			# Quem estava nas costas dele o deita para o lado.
			spot.z -= 1.2 * u
		known = [spot, _feet_way(seen[0], u)]
		_rest[i] = known
	var hip := goal[LooseBody.HIP]
	# De pé ele já responde à transmissão.
	var w := 1.0 - smoothstep(1.4 * u, 2.6 * u, hip.y)
	if w <= 0.0:
		_rest[i] = []
		return goal
	var spin := Basis(Vector3.UP, -_feet_way(goal, u).angle_to(known[1]) * w)
	var at := hip.lerp(Vector3((known[0] as Vector3).x, hip.y, (known[0] as Vector3).z), w)
	var out := goal.duplicate()
	for n in out.size():
		out[n] = at + spin * (goal[n] - hip)
	return out


## Para onde os pés de quem está na lona apontam, no plano da lona.
static func _feet_way(p: PackedVector3Array, u: float) -> Vector2:
	var legs := (p[LooseBody.KN] + p[LooseBody.KN + 1]) * 0.5 - p[LooseBody.HIP]
	if Vector2(legs.x, legs.z).length() < 0.35 * u:
		legs = p[LooseBody.NECK] - p[LooseBody.HIP]
	return Vector2(legs.x, legs.z)


## Quem finalizou de costas na lona larga, senta e sobe com o mesmo movimento gravado, para o lado em que
## já estava. Fica ali até o corte da câmera para a reprise ou para o anúncio.
func _rise_winner(f: Dictionary, r: Rig2D, i: int, goal: PackedVector3Array, plain: PackedVector3Array, u: float) -> Dictionary:
	if _floor.live or brain._ann > 0.0:
		_rising[i] = null
		return {}
	var known: Array = _rising[i] if _rising[i] != null else []
	if known.is_empty():
		var seen: Array = f.get("spots", [])
		var from: PackedVector3Array = seen[0] if seen.size() == 3 and int(seen[2]) == _tick - 1 else goal
		var foe: Array = _figs[1 - i].get("spots", [])
		var rise: Rise = Rise.new() if _floor.weight > 0.5 and foe.size() == 3 and Rise.fits(from, u) else null
		var to := Vector3.ZERO
		if rise != null:
			rise.start(from)
			var at: Vector3 = foe[0][LooseBody.HIP]
			var away := from[LooseBody.HIP] - at
			# Para na frente dos pés dele, do lado da câmera: o árbitro vem por trás. Quem apagou fica estendido.
			to.x = at.x + (signf(away.x) if absf(away.x) > 0.2 * u else -r.dir) * (3.1 if brain._fin_how == "sleep" else 2.7) * u
			to.z = at.z + 2.0 * u
		known = [-1, rise, brain._end_t, to]
		_rising[i] = known
	if known.size() < 4 or known[1] == null:
		return {}
	var shift: Vector3 = (known[3] as Vector3) - plain[LooseBody.HIP] * Vector3(1, 0, 1)
	var there := goal.duplicate()
	for n in there.size():
		there[n] = plain[n] + shift
	var p := (brain._end_t - float(known[2])) / WINNER_RISE_S
	if p >= 1.0:
		return {"points": there, "roll": 0.0}
	return (known[1] as Rise).pose(goal if p < 0.3 else there, r, f.body, p, known[3], r.dir, u, Vector2(0.5, 0.92))


## Veste os pontos soltos com a malha: tronco, membros, mãos abertas, sombras e pano.
func _lay(f: Dictionary, r: Rig2D, loose: Dictionary, u: float) -> void:
	var body: Human3D = f.body
	var p: PackedVector3Array = loose.points
	var chest := LooseBody.chest_of(p)
	var pelvis := LooseBody.pelvis_of(p)
	if loose.has("spine"):
		# No chão a coluna dobra: a bacia e o peito têm cada um a sua inclinação.
		pelvis = LooseBody._basis(loose.spine[0], p[LooseBody.HP] - p[LooseBody.HP + 1])
		chest = LooseBody._basis(loose.spine[1], p[LooseBody.SH] - p[LooseBody.SH + 1])
	var hip := p[LooseBody.HIP]
	var neck := p[LooseBody.NECK]
	var air := float(loose.get("air", 1.0))
	body.pose_block(Body3D.B_PELVIS, hip, pelvis)
	body.pose_block(Body3D.B_CHEST, neck, chest, Vector3(air, 1.0, air))
	var close := 1.0 - smoothstep(0.5, 3.7, hip.y)
	_contact(f.shadow, hip.lerp(neck, 0.31), 4.66 + 1.2 * close, 2.54 + 0.29 * close, 0.36 + 0.23 * close)
	var along := neck - hip
	(f.shadow as Node3D).rotation.y = atan2(-along.z, along.x) if absf(along.y) < 0.7 * along.length() else 0.0
	var axes := [Vector4.ZERO, Vector4.ZERO]
	for s in 2:
		var side := chest.z * (1.0 if s == 0 else -1.0)
		var near := r.dir * (1.0 if s == 0 else -1.0) > 0.0
		var sd := "na" if near else "fa"
		var ld := "nl" if near else "fl"
		var s0 := p[LooseBody.SH + s]
		var el := p[LooseBody.EL + s]
		var wr := p[LooseBody.WR + s]
		var bend := (s0 + wr) * 0.5 - el
		var hint := bend * 4.0 + chest.x * 0.2 + chest.y * 0.1
		var fore := hint
		if loose.has("elbows") and loose.elbows[s] != Vector3.ZERO:
			# A dobra do braço olha para dentro dele, do lado contrário ao do cotovelo.
			var folds := Joints.hinge(s0, el, wr, loose.elbows[s])
			hint = -folds[0] * u
			fore = -folds[1] * u
		body.pose_limb(Body3D.side_bone(s, Body3D.P_UARM), s0, el, hint)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_FARM), el, wr, fore)
		var gd := (wr - el).normalized()
		# Mão sem força: dedos meio abertos e o dorso para fora do corpo.
		var back := side * 0.7 + chest.x * 0.35 + Vector3.UP * 0.25
		back = (back - gd * gd.dot(back)).normalized()
		if loose.has("palms"):
			var palms: Vector3 = loose.palms
			var was: Array = body._hand[s]
			var open := palms[s]
			var flex := 0.05
			if loose.has("touch") and not (loose.touch[s] as Vector3).is_zero_approx():
				# Encostada no outro, a mão vira a palma para a pele dele e o punho dobra para ela deitar por cima.
				var skin: Vector3 = loose.touch[s]
				var held := skin.length()
				back = back.lerp(skin.normalized(), held).slide(gd).normalized()
				# A mão que agarra continua fechada.
				open = maxf(open, 0.9 * held * smoothstep(0.18, 0.36, open))
				flex = lerpf(flex, clampf(asin(clampf(gd.dot(skin.normalized()), -1.0, 1.0)), -1.25, WRIST_CURL), held)
			body.pose_hand(s, (was[0] as Vector3).normalized().lerp(back, palms.z), lerpf(was[1], open, palms.z), lerpf(was[2], flex, palms.z))
		elif loose.has("gaze"):
			# Quem levanta fecha a mão de novo quando chega à guarda.
			var was: Array = body._hand[s]
			var w := (loose.gaze as Vector3).length()
			body.pose_hand(s, (was[0] as Vector3).normalized().lerp(back, w), lerpf(was[1], 0.85 if wr.y < 0.5 * u else 0.45, w), lerpf(was[2], 0.05, w))
		else:
			body.pose_hand(s, back, 0.55 if r.ko else 0.35, 0.05)
		f[sd + "_glove"] = wr + gd * 0.22 * u
		var h0 := p[LooseBody.HP + s]
		var kn := p[LooseBody.KN + s]
		var an := p[LooseBody.AN + s]
		var toe := p[LooseBody.TO + s]
		if loose.has("w"):
			kn = _mesh_knee(body, r, s, h0, kn, an, toe, u)
		var front := LooseBody._front(pelvis, (kn - h0).normalized())
		var lhint := (kn - (h0 + an) * 0.5) * 2.5 + front * 0.9
		if loose.has("w"):
			# Entrando num golpe ou saindo dele, a coxa gira da pose em pé para esta sem estalar.
			lhint = ((kn - (h0 + an) * 0.5) * 4.0 + chest.x * 0.2).lerp(lhint, float(loose.w))
		var calf := lhint
		if loose.has("knees"):
			var folds := Joints.hinge(h0, kn, an, loose.knees[s])
			lhint = folds[0] * u
			calf = folds[1] * u
		body.pose_limb(Body3D.side_bone(s, Body3D.P_THIGH), h0, kn, lhint)
		body.pose_limb(Body3D.side_bone(s, Body3D.P_SHIN), kn, an, calf)
		body.pose_foot(s, an, toe)
		axes[s] = Rig2D.DrapeMotion.leg_axis(r.pose, ld, h0, kn)
		f[ld + "_foot"] = toe.lerp(an, 0.38)
	Rig2D.DrapeMotion.bind_panels(body.cloth_mat, r, u, axes[0], axes[1], chest.y)


## O tornozelo da pose fica na sola e o da malha um palmo acima dela. De pé, o joelho vai para onde a coxa e a canela da malha
## têm a proporção dos ossos do atleta, como faz `Motion.support_knee` na guarda: sem isso ele descia três centímetros na perna
## quando um golpe de corpo inteiro começava.
static func _mesh_knee(body: Human3D, r: Rig2D, s: int, hip: Vector3, knee: Vector3, heel: Vector3, toe: Vector3, u: float) -> Vector3:
	var weight := (1.0 - smoothstep(0.058, 0.51, minf(heel.y, toe.y) / u)) * smoothstep(1.6, 2.4, hip.y / u)
	if weight < 0.001:
		return knee
	var height := float(body.joint_pos["l-ankle" if s == 0 else "r-ankle"].y) - body.sole
	var ankle := heel + Vector3.UP.slide(heel.direction_to(toe)).normalized() * height
	var length := (r.thigh_length + r.shin_length) * u
	var span := maxf(length - height, hip.distance_to(ankle) * 1.003)
	var thigh := span * r.thigh_length * u / length
	return Motion.solve(hip, knee, ankle, knee - hip.lerp(heel, 0.5), thigh, span - thigh, 0.12, weight)[0]


## Monta cada participante só na primeira aparição. Os atores usam as mesmas
## juntas da transmissão e ficam fora da árvore de desenho quando saem de cena.
func _guest(rig: Rig2D, depth: float, walking := false) -> Dictionary:
	if not _cast.has(rig):
		if rig.duty in WalkHat3D.CREW:
			rig.tee_cap_mark = brain._tv_mark()
		_cast[rig] = _build_fighter(rig)
	var fig: Dictionary = _cast[rig]
	fig.root.visible = true
	if fig.body is Human3D:
		(fig.body as Human3D).clasp = [null, null]
	if not walking:
		_pose_fighter(fig, depth)
	return fig


## Lugar de cada um da equipe atrás do atleta, em unidades do palco (atrás, lado).
## Por quantos segundos o intervalo abre com a arena inteira, antes de fechar no canto.
const ARENA_S := 1.5
const CREW := {"coach": [-5.6, -2.1], "aide": [-10.6, 1.9], "security": [7.4, -3.4]}


func _walk_pose(fig: Dictionary, gait: Dictionary, lt: float, entry: String) -> void:
	var r: Rig2D = fig.rig
	var keep := [r.pose, r.dir, r.px, r.plant]
	var ph := Walkout._phase(gait,lt)
	var team: Dictionary = brain._wk.cast[brain._wk.who()]
	# Na entrada com cortes os gestos do corredor começam quando a torcida o vê.
	var tv: bool = _tv.walks()
	var act := _tv.walk.act_t(lt) if tv else lt
	r.pose = Walkout.pose_at(ph, gait.sty, entry, act)
	# O que a entrada faz com os braços além do balanço do passo.
	var s := sin(ph)
	var arm := float(gait.sty.arm)
	var plain := {"na_s": 4.0 - arm * s, "fa_s": 4.0 + arm * s}
	if gait.has("role"):
		brain._wk._team_pose(r.pose, gait.role, act, team.pole and not (tv and _tv.walk.indoors()))
	r.dir = 1.0
	r.plant = false
	var spot: Array = _tv.walk.formation(gait.get("role", "")) if tv else CREW.get(gait.get("role", ""), [0.0, 0.0])
	var x := _aisle.track(lt, _pace(team), team.ent) + float(spot[0])
	var z := float(spot[1])
	# O corpo é montado em volta da origem e a raiz leva a figura pelo corredor.
	r.px = 0.0
	var pair := {}
	if Gait.ready():
		var u := float(r.joints(0.0, 0.0, 1.0).U)
		var still := smoothstep(Walkout.SLOW_AT, Walkout.STOP_AT, lt)
		var acts := {}
		# A equipe leva o braço no tempo de gente: com a conta curta do atleta a mão do segurança ia ao ouvido num tranco.
		var calm := 2.4 if gait.has("role") else 1.0
		for sd: String in ["na", "fa"]:
			var far := absf(float(r.pose[sd + "_s"]) - float(plain[sd + "_s"])) / (26.0 * calm)
			var bent := maxf(0.0, float(r.pose[sd + "_e"]) - float(gait.sty.elbow) - 11.0) / (34.0 * calm)
			# O gesto é um momento da caminhada, não a caminhada inteira de guarda armada: o resto do corredor o braço
			# é o de quem anda. A parada no fim é da gravação.
			var brief := 1.0 if entry == "oracao" or gait.has("role") else 0.0
			acts[sd] = smoothstep(0.15, 1.0, maxf(far, bent)) * brief * (1.0 - still)
		if entry == "bandeira":
			acts.fa = 1.0
		var glance := 0.16 * sin(lt * 0.83 + float(r.manner.phase)) if not gait.has("role") else 0.24 * sin(lt * 0.61 + float(r.manner.phase) * 2.0)
		if not gait.has("role"):
			var coach := Walkout._gesture(act, 4.76, 5.30, 5.71, 6.32)
			glance = lerpf(glance, .67, coach)
			if entry in ["escuta", "festa", "saudacao"]:
				glance = lerpf(glance, -0.48, Walkout._gesture(act, 0.58, 1.22, 2.43, 3.19))
			r.pose.head += 7.0 * Walkout._gesture(act, 5.48, 5.71, 5.78, 6.09) if not AppSettings.reduce_motion else 0.0
		if AppSettings.reduce_motion:
			glance = 0.0
		pair = {"walk": Gait.solve(r, u, String(gait.get("role", entry)), _pace(team) * Walkout.stride_time(lt), 0.0, z, still, glance, lt), "acts": acts}
		if not gait.has("role"):
			Gait.perform(pair.walk, r, entry, act, u, gait.sty)
			if entry == "oracao":
				acts.na = 1.0
				acts.fa = 1.0
	fig.root.position = _tv.walk.ground_at(x) if tv else Vector3(x, _aisle.ground, 0)
	var own := entry == "bandeira"
	var has_flag: bool = (own or (gait.get("role","") == "aide" and team.pole)) and team.f.nation != "" and not (tv and _tv.walk.indoors())
	if has_flag:
		pair["flag"] = true
	_pose_fighter(fig, z, pair)
	var who := brain._wk.who()
	if has_flag:
		if not _flags.has(who):
			var cloth := WalkoutFlag.new()
			_aisle.add_child(cloth)
			cloth.setup(team.f.nation,own)
			_flags[who] = cloth
		var pole: WalkoutFlag = _flags[who]
		pole.visible = true
		pole.carry((fig.get("carry", _v(fig.joints.fa_wr,z-0.25)) as Vector3) + Vector3.RIGHT * x, lt)
	r.pose = keep[0]
	r.dir = keep[1]
	r.px = keep[2]
	r.plant = keep[3]


## Tronco gravado e, por cima, o que o lance pede ao corpo. A emenda de dois golpes passa pelo mesmo
## caminho, para a pose de saída ser a que estava na tela.
static func _recorded(rig: Rig2D, j: Dictionary, cap: Dictionary, motion: Motion, i: int, cue: Dictionary) -> void:
	if cap.is_empty():
		motion.sample(rig, j, i, cue)
		return
	Capture.torso(rig, j, cap)
	var before := [j.hip, j.waist, j.neck, j.sh, j.head]
	motion.sample(rig, j, i, cue)
	if float(cap.strike) > 0.0:
		# O peso do golpe gravado já está no corpo: não somar a transferência desenhada.
		var own := float(cap.strike) * float(cap.w) * 0.85
		for n in 5:
			var joint: String = ["hip", "waist", "neck", "sh", "head"][n]
			j[joint] = (j[joint] as Vector2).lerp(before[n], own)


## No desenho quem gira troca de lado num quadro. Aqui o corpo chega de lado até a troca, sai dela de
## lado para o outro lado e assim completa a volta. Zero no contato.
static func _whirl(r: Rig2D, cue: Dictionary, i: int) -> float:
	if String(cue.get("type", "")) != "golpe" or int(cue.get("side", -1)) != i or String(cue.get("pos", "")) == "chao" or String(cue.get("k", "")) not in FightStage2D.SPINS:
		return 0.0
	var p := float(cue.p)
	var from := FightStage2D.SPIN_TURN
	var turn := 0.0
	if p <= from.x:
		turn = pow(clampf(p / from.x, 0.0, 1.0), 1.6)
	elif p < from.y:
		turn = -(1.0 - smoothstep(from.x - 0.10, from.x + 0.15, p)) * 2.0 if p < from.x + 0.15 else pow(clampf((p - from.y + 0.14) / 0.14, 0.0, 1.0), 1.5)
	else:
		turn = -pow(clampf(1.0 - (p - from.y) / (1.0 - from.y), 0.0, 1.0), 1.5)
	return clampf(turn, -1.0, 1.0) * PI * 0.5 * (1.0 if r.southpaw else -1.0)


## Quanto o atleta gira na lona para ficar de frente para o outro, que pode estar fora da linha.
static func _facing(r: Rig2D, foe: Rig2D) -> float:
	var ahead := maxf(1.6, absf(foe.px - r.px))
	return -r.dir * atan2(float(foe.pose.get("orbit", 0.0)) - float(r.pose.get("orbit", 0.0)), ahead)


## De pé e solto quem mostra a pancada é o corpo de `reel_3d.gd`. As molas antigas ficam com o chão e o clinch, e a passagem
## de uma para a outra leva um décimo de segundo.
var _standing: Array[float] = [1.0, 1.0]


func _share_jolt() -> void:
	for i in 2:
		var r: Rig2D = _figs[i].rig
		var own := String(brain.st.get("pos", "solto")) == "solto" and String(brain._act.get("type", "")) not in ["queda", "clinch"] and not r.ko
		_standing[i] = 1.0 if own and _snap else move_toward(_standing[i], 1.0 if own else 0.0, _dt / 0.12)
		var rest := 1.0 - _standing[i]
		_felt.head[i] = (_inertia.head[i] as Vector3) * rest
		_felt.trunk[i] = (_inertia.trunk[i] as Vector3) * rest
		_felt.drift[i] = float(_inertia.drift[i]) * rest
		_felt.slump[i] = (_inertia.slump[i] as Vector3) * rest


## Quem soca com o corpo inteiro (`punch_flow_3d.gd`) deixa a pose da transmissão na guarda. Devolve as poses do palco, para serem
## repostas depois da montagem.
var _hushed := [0.0, 0.0]

func _hush(live: bool) -> Array:
	var kept := []
	for i in 2:
		var r: Rig2D = _figs[i].rig
		_hushed[i] = 0.0
		if live:
			_hushed[i] = _fist.calm(i, brain._act_n) if r.plant and not r.ko else 0.0
		elif brain.capture_tape.size() == 2 and (brain.capture_tape[i] as Array).size() > 10:
			_hushed[i] = float(brain.capture_tape[i][10])
		kept.append(r.pose)
		if float(_hushed[i]) > 0.0:
			r.pose = PunchFlow.rested(r, _hushed[i])
	return kept


func _pair_targets() -> Array:
	var targets := []
	var heads := []
	var seen := brain.motion_cue()
	var state := seen if not seen.is_empty() else brain.st
	var clinch := String(state.get("pos","solto")) in ["chao","clinch"]
	for i in 2:
		var quiet := float(_hushed[i]) > 0.0 and PunchFlow.covers(seen, i)
		var cue := PunchFlow.rest(seen) if quiet else seen
		var rig: Rig2D = _figs[i].rig
		var j := rig.joints(0.0,0.0,1.0)
		var z := float(rig.pose.get("zz",0.0)) + float(rig.pose.get("orbit",0.0))
		var guard := String(state.get("pos","")) == "chao" and int(state.get("top",-1)) != i and String(state.get("g","")) == "guarda"
		var motion := Motion.new()
		var cap := {}
		if brain.in_replay() and brain.capture_tape.size() == 2:
			var take: Array = brain.capture_tape[i][0]
			if not take.is_empty():
				cap = _capture.played(i, rig, j, cue, take)
		else:
			# Balançado pelo golpe (o motor avisa) ou ainda sentindo a pancada que acabou de levar.
			var hurt := smoothstep(0.12, 0.6, float(brain.rock[i]))
			cap = _capture.sample(i, rig, j, cue, _dt, _facing(rig, brain.rigs[1 - i]), hurt, smoothstep(0.5, 0.97, rig.wince), brain.rigs[1 - i])
		var fade := Motion.bridge_weight(cue) if cue.has("previous") else 0.0
		var carry := j.duplicate() if fade>0.0 else {}
		if not cap.is_empty():
			cap.hw = (_figs[i].body as Human3D).hw
		var blow := motion
		if quiet:
			# A pose fica na guarda. Quem vem depois (articulações, corpo contra corpo) ainda precisa saber que ele está batendo.
			blow = Motion.new()
			var draft := j.duplicate()
			blow.sample(rig, draft, i, seen)
			blow.ready(rig, brain.rigs[1-i], i, seen, draft)
		_recorded(rig, j, cap, motion, i, cue)
		var settled := float(cap.get("firm", 0.0)) * float(cap.get("w", 0.0))
		motion.ready(rig,brain.rigs[1-i],i,cue,j,settled)
		if fade > 0.0:
			var prior := Motion.new()
			Motion.restore_exit(rig,carry,cue.previous,i,Vector3(0,0,1))
			_recorded(rig, carry, cap.duplicate(), prior, i, cue.previous)
			prior.ready(rig,brain.rigs[1-i],i,cue.previous,carry,settled)
			Motion.bridge_joints(j,carry,fade)
			motion.bridge_spatial(prior,fade)
		z += motion.shift
		var front: Vector2 = j[rig.lead() + "l_kn"]
		var lane := 1.0 if rig.lead() == "n" else -1.0
		targets.append({"cap":cap,"joints":j,"grapple":clinch,"motion":motion,"blow":blow,"guard":guard,"slip":motion.slip,"whirl":_whirl(rig, cue, i),
			"breath_clock":float(cue.rhythm[i]) if cue.has("rhythm") else _t,
			"own":_v((j.neck as Vector2).lerp(j.waist,0.51),z + motion.slip * 0.36),
			"pelvis":_v(j.hip,z),"lead_thigh":_v(front.lerp(j.hip,0.32),z + lane * 0.42 * j.U)})
		heads.append(_v(j.head,z + motion.slip + float(cap.get("head_z", 0.0))))
	for i in 2:
		var rig: Rig2D = _figs[i].rig
		# De pé o tranco vale inteiro; no chão a lona segura o tronco.
		var free := smoothstep(1.2, 2.8, -float((targets[i].joints.hip as Vector2).y) / float(targets[i].joints.U))
		targets[i].snap = (_felt.head[i] as Vector3) * lerpf(0.45, 1.0, free) * (0.0 if rig.ko else 1.0)
		targets[i].snap += (targets[i].motion as Motion).crown * free
		targets[i].trunk = (_felt.trunk[i] as Vector3) * free
		var off := float(_felt.drift[i]) * free * float(targets[i].joints.U)
		targets[i].slip += off
		heads[i] = heads[i] + Vector3.BACK * off
		# O tranco leva o corpo junto, não só gira o peito: o tronco vai para trás com o golpe na cabeça
		# e dobra sobre o golpe no corpo, em torno do quadril. No contato ainda é zero, então a luva
		# chega onde a cabeça estava.
		var slump: Vector3 = (_felt.slump[i] as Vector3) * free * (0.0 if rig.ko else 1.0)
		var lean := (float((targets[i].trunk as Vector3).z) * ROCK + slump.x) * rig.dir
		if absf(lean) > 0.0005:
			var j: Dictionary = targets[i].joints
			var was: Vector2 = j.head
			for key: String in ["neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key] = (j.hip as Vector2) + ((j[key] as Vector2) - (j.hip as Vector2)).rotated(lean)
			j.waist = (j.hip as Vector2) + ((j.waist as Vector2) - (j.hip as Vector2)).rotated(lean * 0.5)
			var moved: Vector2 = (j.head as Vector2) - was
			heads[i] = heads[i] + Vector3(moved.x, -moved.y, 0.0)
		# A pancada forte dobra o joelho: a bacia desce com o tronco e a perna cede por baixo, porque o pé
		# continua onde estava. No jab quase não aparece; no golpe que balança são uns 6 cm. O gancho e o
		# chute alto viram o tronco de lado, então a conta olha o tranco nos três eixos.
		var jolt := (targets[i].trunk as Vector3) * Vector3(0.55, 0.45, ROCK)
		var give := BUCKLE * (BUCKLE_BODY if (targets[i].motion as Motion).zone == "body" else 1.0)
		var sink := clampf((jolt.length() - BUCKLE_FROM) * give, 0.0, BUCKLE_MAX) * float(targets[i].joints.U)
		sink = minf(sink + slump.y * float(targets[i].joints.U), 0.50 * float(targets[i].joints.U))
		targets[i].trunk.z += slump.x
		if sink > 0.0 or slump.z != 0.0:
			var j: Dictionary = targets[i].joints
			# A bacia foge para trás e leva o tronco; os pés ficam.
			var away := Vector2(-rig.dir * slump.z * float(j.U), sink)
			for key: String in ["hip", "waist", "neck", "sh", "head", "na_sh", "fa_sh", "na_el", "fa_el", "na_wr", "fa_wr"]:
				j[key] = (j[key] as Vector2) + away
			for key: String in ["nl_kn", "fl_kn"]:
				j[key] = (j[key] as Vector2) + away * 0.5
			heads[i] = heads[i] + Vector3(away.x, -sink, 0.0)
	for i in 2:
		# Quem mira acerta o corpo onde a pancada anterior o deixou.
		var moved := _reeled(i)
		heads[i] = heads[i] + moved[0]
		targets[i].own = (targets[i].own as Vector3) + moved[1]
		targets[i].pelvis = (targets[i].pelvis as Vector3) + moved[2]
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


## O cinturão na cintura de quem usa, justo no corpo e preso à coluna (chamar depois de `body.settle`). Quem sai com mais
## de um (campeão unificado do boxe) leva o segundo e o terceiro nos ombros.
func _pose_belt(f: Dictionary, _waist: Vector3, _facing: Vector3, _up: Vector3, _unit: float) -> void:
	var prop := belt_of(f)
	prop.put(prop.waist(f.body))
	if brain.rigs.has(f.rig):
		for k in range(1, mini(3, brain.belts.size())):
			var more := belt_of(f, k)
			more.put(more.shoulder(f.body, 2 - k))


## O cinturão `which` da figura, com o desenho da casa e o que vai gravado (ver `FightStage2D.belts`). Nasce na primeira
## chamada; quem dirige a cena escolhe o jeito com `put`. Ver BeltProp.
func belt_of(f: Dictionary, which := 0) -> BeltProp:
	var prop: BeltProp = f.strap
	if which > 0:
		var more: Dictionary = f.get_or_add("straps", {})
		if not more.has(which):
			more[which] = BeltProp.make(f.root, {}, prop.mm, prop.small)
		prop = more[which]
	if prop.spec.is_empty():
		prop.spec = brain.belt_spec(brain.rigs.find(f.rig), which)
		prop.prepare()
	return prop


## O árbitro olha para a dupla. Na vista lateral ele encara só o eixo da luta; aqui, recuado no
## fundo, ficaria de perfil para os dois, assistindo à grade. Gira o boneco em torno dos pés e o
## traz para perto da linha do meio, fechando o triângulo que o árbitro de verdade mantém.
func _ref_watch(loose: bool) -> void:
	var f := _ref_fig
	var goal := 1.0 if loose else 0.0
	_ref_loose = goal if _snap else move_toward(_ref_loose, goal, _dt * (1.5 if loose and _ref_cross.x <= 0.0 else 5.0))
	if _ref_loose <= 0.001:
		f.root.transform = Transform3D.IDENTITY
		_ref_aim = Vector3.ZERO
		_ref_steps.sight = Vector3.ZERO
		return
	var at: Vector3 = f.ground
	# A posição vem do palco: no primeiro quadro os atletas ainda não foram montados.
	var mid := Vector3((float(brain.rigs[0].px) + float(brain.rigs[1].px)) * 0.5, 0.0, 0.0)
	var k := smoothstep(0.0, 1.0, _ref_loose)
	var slide := Vector3((mid.x - at.x) * 0.5 * k, 0.0, 0.0)
	var target := mid
	target.x = lerpf(mid.x,brain._ref_alert.y,brain._ref_alert.x*.84)
	var intro := brain._intro_p()
	if intro >= 0.54 and intro < 0.86:
		# A cabeça aponta para cada canto antes da ênfase de cada instrução.
		var switch := smoothstep(0.677, 0.711, intro)
		var look := lerpf(float(brain.rigs[1].px), float(brain.rigs[0].px), switch)
		var listen := smoothstep(0.54, 0.57, intro) * (1.0 - smoothstep(0.81, 0.86, intro))
		target.x = lerpf(mid.x, look, listen)
	if brain.is_counting() and not brain._ended:
		# O palco já o pôs ao lado: ele olha para o corpo, não para o meio dos dois.
		var laid: Dictionary = _figs[1 - clampi(int(brain._act.side), 0, 1)]
		slide = Vector3.ZERO
		if laid.has("frame_head"):
			target = ((laid.frame_head as Vector3) + (laid.frame_hip as Vector3)) * Vector3(0.5, 0.0, 0.5)
	var to := target - (at + slide)
	if brain._ended and brain.replay.is_empty():
		# Chega de frente para a dupla e vira para a mesa só depois de
		# separar. O apoio não salta para o eixo lateral no primeiro quadro.
		var approach := smoothstep(0.0, 0.55, brain._end_t - brain._ref_leaves())
		slide *= 1.0 - approach
		if brain._ref_rushes() and not brain.boxing and _ref_foot > 0.0:
			slide = _ref_steps.arrive(at + slide, FightStage2D.REF_SPRINT, _dt) - at
		var foe := mid
		if brain._winner in [0, 1]:
			foe.x = brain.rigs[brain._winner].px
			if brain.ref_mark.is_finite() and _figs.size() == 2 and _figs[0].has("frame_hip") and _figs[1].has("frame_hip"):
				# No chão em volume os dois estão onde os corpos estão, e não na linha do palco.
				foe = (_figs[brain._winner].frame_hip as Vector3) * Vector3(1, 0, 1)
				mid = (foe + (_figs[1 - brain._winner].frame_hip as Vector3) * Vector3(1, 0, 1)) * 0.5
		var lens := (_cam.global_position - at) * Vector3(1, 0, 1)
		var table := lens.normalized() if lens.length() > 0.5 else Vector3.BACK
		var near := mid.lerp(foe, approach) - (at + slide)
		var face_table := smoothstep(-0.27, 0.26, brain._cross_t)
		to = near.normalized().lerp(table + near.normalized() * 0.32, face_table)
	if to.length() < 0.01:
		to = Vector3(float(f.rig.dir), 0.0, 0.0)
	to = to.normalized()
	var first := _snap or _ref_aim == Vector3.ZERO
	_ref_steps.sight = to if first else RefSteps.follow(_ref_steps.sight, to, _dt, 15.0, 5.8)
	_ref_aim = to if first else RefSteps.follow(_ref_aim, to, _dt, 4.6, 3.8)
	var dir := float(f.rig.dir)
	var turn := atan2(-dir * _ref_aim.z, dir * _ref_aim.x) * k
	var spin := Basis(Vector3.UP, turn)
	f.root.transform = Transform3D(spin, at + slide - spin * at)
	f.ground = at + slide


## Onde o árbitro trabalha na finalização e na parada por golpes no chão: fora dos dois corpos, ao alcance do ombro de quem aperta e do lado de onde ele
## vem.
func _mark_ref(live: bool) -> void:
	if not brain._ended or not live or brain._method != "FIN" and not brain.mat_stop() and not brain.top_stop() or brain._winner not in [0, 1]:
		if not brain._ended:
			brain.ref_mark = Vector2.INF
		return
	if AppSettings.reduce_motion or not _ref_fig.has("ground") or _tv.release.arrived() or _tv.on == "festa":
		return
	if brain.top_stop():
		# Nocaute com golpes por cima: a marca só existe depois que ele monta em quem apagou.
		if brain._end_t < brain._pounce_at() + 0.3:
			return
	elif not brain.mat_spot.is_finite() or _floor.weight < 0.9 and _tv.on != "separa":
		return
	var bodies: Array[PackedVector3Array] = []
	for f: Dictionary in _figs:
		var seen: Array = f.get("spots", [])
		if seen.size() != 3:
			return
		bodies.append(seen[0])
	var u: float = _ref_fig.rig.height_k
	var won := bodies[brain._winner]
	var chest := won[LooseBody.NECK].lerp(won[LooseBody.HIP], 0.25) * Vector3(1, 0, 1)
	var here: Vector3 = (_ref_fig.ground as Vector3) * Vector3(1, 0, 1)
	var was := Vector3(brain.ref_mark.x, 0.0, brain.ref_mark.y) if brain.ref_mark.is_finite() else here
	# De frente para quem está sentado em cima, a cabeça dele e a do árbitro ocupam o mesmo lugar: ele chega de lado.
	var ahead := LooseBody.chest_of(won).x * Vector3(1, 0, 1)
	var lens := ((_cam_pos - chest) * Vector3(1, 0, 1)).normalized()
	var best := INF
	var spot := was
	for n in 24:
		for ring in 5:
			var at := chest + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 24.0) * (1.9 + 0.3 * ring) * u
			if Vector2(at.x, at.z).length() > brain.bounds - 1.2:
				continue
			var cost := at.distance_to(here) * 0.25 + at.distance_to(was) * 0.5 + absf(at.distance_to(chest) - 2.3 * u) * 1.2
			cost += 1.6 * maxf(0.0, ahead.dot((at - chest).normalized()) - 0.30)
			if brain.top_stop():
				# A câmera da luta segue no ar: na frente da lente ele taparia os dois.
				cost += 5.0 * maxf(0.0, lens.dot((at - chest).normalized()) + 0.20) + at.distance_to(here) * 0.45
			# Ajoelhado ali, os joelhos dele ficam um palmo antes do corpo.
			var knees := at + (chest - at).normalized() * 1.45 * u
			var nearest := INF
			for body: PackedVector3Array in bodies:
				for bone: Vector3 in body:
					nearest = minf(nearest, (bone * Vector3(1, 0, 1)).distance_to(at))
				for one: Array in SCREENS:
					var a := body[one[0]] * Vector3(1, 0, 1)
					var b := body[one[1]] * Vector3(1, 0, 1) + Vector3.RIGHT * 0.001
					# De pé na marca os dois pés dele cabem, e o caminho até ela não passa por cima de ninguém.
					var gap := Geometry3D.get_closest_point_to_segment(at, a, b).distance_to(at) / u - float(one[2])
					cost += 9.0 * maxf(0.0, 0.62 - gap)
					cost += 6.0 * maxf(0.0, 0.42 - (Geometry3D.get_closest_point_to_segment(knees, a, b).distance_to(knees) / u - float(one[2])))
					var near := Geometry3D.get_closest_points_between_segments(here, at, a, b)
					cost += 3.0 * maxf(0.0, 0.40 - (near[0].distance_to(near[1]) / u - float(one[2])))
			# E não fica longe a ponto de não alcançar ninguém com a mão.
			cost += 5.0 * maxf(0.0, nearest / u - 1.75)
			if cost < best:
				best = cost
				spot = at
	# Os dois ainda rolam enquanto ele corre: a marca vai com eles até ele chegar, sem trocar de lado à toa.
	if brain.ref_mark.is_finite():
		spot = was.move_toward(spot, 9.0 * _dt)
	brain.ref_mark = Vector2(spot.x, spot.z)


## Rituais que o desenho faz inteiro, de joelho ou de mãos juntas. Nos outros o atleta segue aquecendo.
const SOLEMN := ["ajoelha", "wai_kru", "reverencia", "sinal_da_cruz", "aponta_ceu"]
## Quando os dois saem do canto e quando chegam frente a frente, no andamento da apresentação.
const MEET := [FightStage2D.MEET_FROM, FightStage2D.MEET_TO]


## A apresentação com o corpo de gente: no canto ele aquece (sombra gravada), vem ao centro andando, com o pé preso onde
## pisa, e espera parado diante do outro. Vazio quando a pose é a do palco: na revista, no ritual e da luva em diante.
func _present(i: int) -> Dictionary:
	var p := brain._intro_p()
	if p < 0.0 or p > 0.70 or brain._loc_on() and not brain.tv_opens() or brain._walk_on() or AppSettings.reduce_motion or not Cena3D.ready():
		return {}
	var r: Rig2D = _figs[i].rig
	var u := float(r.joints(0.0, 0.0, 1.0).U)
	if not _figs[i].has("entry"):
		_figs[i].entry = String(Signature.night(brain._fgt[i]).entrance) if i < brain._fgt.size() else "equipe"
	var entry: String = _figs[i].entry
	var clock := brain._time
	var out := {}
	var warm := Cena3D.warm(r, u, entry, clock + 2.6 * i, true, Vector3(r.px, 0, 0))
	var ep := (p - float(FightStage2D._slot(i)) * 0.22) / 0.22
	var solemn: bool = String((brain._info[i] as Dictionary).get("ritual", "")) in SOLEMN
	# Quanto a pose é a do palco agora.
	var drawn := smoothstep(0.14, 0.24, ep) * (1.0 - (smoothstep(0.93, 1.0, ep) if solemn else smoothstep(0.50, 0.62, ep)))
	if brain.tv_opens():
		# Com os cortes de TV a revista já foi na entrada e o gesto do canto é de `tv_intro_3d.gd`.
		drawn = 0.0
	if p < MEET[0]:
		if drawn >= 1.0:
			return {}
		out = warm if drawn <= 0.0 else Cena3D.step(warm, Cena3D.from_rig(r, 0.0), drawn, u, "%dchama" % i)
		if not solemn and ep > 0.68:
			# Chamado pelo nome: ergue o braço para a casa.
			RingEntry._arms(out, r, entry, Walkout._gesture(ep, 0.70, 0.78, 0.90, 0.98), clock, r.boxing)
	else:
		var gone := FightStage2D.CORNER_X - absf(r.px)
		var k := (p - MEET[0]) / (MEET[1] - MEET[0])
		var way := RingEntry._walk(r, u, entry, gone, maxf(1.0 - smoothstep(0.0, 0.12, k), smoothstep(0.84, 1.0, k)), clock)
		way = Cena3D.rebase(way, Transform3D(Basis.IDENTITY, Vector3(r.px, 0, 0)), Transform3D.IDENTITY)
		out = Cena3D.step(warm, way, k / 0.16, u, "%dmeio" % i)
		# De olho no outro desde o primeiro passo.
		out.look = Cena3D._turn(out.look, Vector3(r.dir, -0.04, 0), 0.75 * smoothstep(0.1, 0.5, k))
		# Ao firmar a base, o último apoio da marcha cede à pose da
		# encarada, inclusive a diferença de altura entre os dois rigs.
		if p > .654:
			out = Cena3D.step(out, Cena3D.from_rig(r, 0.0), (p - .654) / .046, u, "%dguarda" % i)
	return {"walk": out, "acts": {"na": 0.0, "fa": 0.0}}


## Árbitro refeito em quadros alternados, e o tempo que ele ainda não viveu.
var _ref_skip := false
var _ref_owed := 0.0


func _stage_cast() -> void:
	brain.slipping = slipping and not AppSettings.reduce_motion
	for fig: Dictionary in _cast.values():
		fig.root.visible = false
	for seat in _seats:
		seat.visible = false
	if _board != null:
		_board.visible = false
	var walk := brain._walk_on()
	_dim_house(walk)
	if _aisle != null:
		_aisle.visible = walk
	if _entry != null and not walk and _entry._open > 0.0:
		_entry.gap(0.0)
	var live := not brain.in_replay()
	var corner := brain._between and not brain._ended and live
	var check := brain.inspecting() if live else -1
	_scene = "luta"
	_subjects = _figs
	var paired_up := _figs.size() == 2 and not brain._loc_on() and not corner
	if not _ref_fig.is_empty():
		_ref_fig.root.visible = not walk and not brain._loc_on() and not corner
		if _ref_fig.root.visible:
			# O árbitro circula a uns dois metros da dupla e fecha a distância no chão e na parada.
			var back := 1.25
			var down := bool(_figs[0].rig.ko) or bool(_figs[1].rig.ko)
			var loose := false
			# No chão a dupla não fica na linha do meio: a profundidade dele conta de onde os dois estão.
			var deep := brain.mat_spot.y if live and brain.mat_spot.is_finite() else 0.0
			_mark_ref(live)
			if not brain._ended or (brain.in_replay() and not down):
				back = {"chao": 7.0, "clinch": 8.4}.get(String(brain.st.get("pos", "solto")), 11.6)
				loose = brain.ref_free()
				if loose:
					# Círculo de observação mais aberto durante o cruzamento.
					var press := brain._ref_alert.x
					var center := .5*(float(brain.rigs[0].px)+float(brain.rigs[1].px))
					var cross := 1.-smoothstep(1.2,4.,absf(brain.ref.px-center))
					if not brain.boxing and back > 9.0:
						# A dois metros da troca ele vê a abertura e ainda
						# alcança os ombros ao interromper uma sequência.
						back = 9.3
					back -= press*(1.92 if back<8. else 3.2)*(1.-.42*cross)
			if live and not brain._ended and brain.is_counting():
				# Boxe: conta abaixado, a um passo de quem caiu e de frente para ele.
				back = 2.7
				loose = true
			var yields := live and brain._ended and brain.aid.on
			if yields:
				# O médico assume quem caiu: o árbitro dá dois passos para trás e deixa o lugar livre.
				back = 4.8
				loose = true
			elif live and brain._ended and down:
				# Atrás dos corpos, e não em pé em cima deles: quem apagou caiu onde caiu, e quem venceu pode estar por cima.
				for f: Dictionary in _figs:
					var laid: PackedVector3Array = f.get("shown", PackedVector3Array())
					if laid.size() == LooseBody.COUNT and (bool(f.rig.ko) or brain.on_top_of_out()):
						for n: int in [LooseBody.HEAD, LooseBody.NECK, LooseBody.HIP, LooseBody.KN, LooseBody.KN + 1]:
							back = clampf(-laid[n].z + 1.15, back, 4.4)
			if check >= 0:
				back = 0.15
				loose = false
			elif brain._intro_p() >= 0.44:
				# Vem andando do fundo e para um passo e meio atrás das luvas, de frente para os dois. Encostado na
				# linha deles, o corpo dele atravessava os braços de quem se encarava.
				back = 4.3
				loose = true
			if brain.ref_mark.is_finite():
				back = -brain.ref_mark.y
			elif not down and check < 0 and not yields:
				back -= deep
			if _mat_was.y < 0.0 and back > 4.0:
				back = minf(back, brain.bounds - 1.6 + _mat_was.y)
			var rush := brain._ref_rushes() and not brain.boxing and not yields
			var pace := 4.6 if loose else 9.0
			if rush:
				# A arrancada em profundidade parte no mesmo sinal que a lateral. Quem acelera e freia
				# o corpo é `RefSteps.arrive`.
				pace = FightStage2D.REF_SPRINT * 1.4 * float(brain._end_t >= brain._ref_leaves())
			_ref_back = back if _snap or _ref_back <= 0.0 and not brain.ref_mark.is_finite() else move_toward(_ref_back, back, _dt * pace)
			var apart := 1.0 if (brain.ref_hands_apart() or brain._intro_p() >= 0.44) and check < 0 and not down else 0.0
			_ref_apart = apart if _snap else move_toward(_ref_apart, apart, _dt * 4.0)
			# Na parada, no anúncio e na revista quem manda nos pés é o palco.
			_ref_cross = brain.ref_cross() if live else Vector2.ZERO
			var running := rush and brain._cross_t < FightStage2D.CROSS_END - 0.14
			var stepping := check < 0 and (not down and (not brain._ended or brain.in_replay()) or _ref_cross.x > 0.0 or yields or running)
			if LineUp.facing(brain, brain.ref) > 0.0:
				# Na fila do anúncio o palco já o pôs no meio. Os pés soltos da corrida da parada puxavam as pernas dele de longe.
				stepping = false
				_ref_foot = 0.0
			_ref_foot = (1.0 if stepping else 0.0) if _snap else move_toward(_ref_foot, 1.0 if stepping else 0.0, _dt * 5.0)
			if _snap or _ref_foot <= 0.0:
				_ref_steps.reset()
			_ref_turned = loose or _ref_cross.x > 0.0 or running
			# No celular o árbitro que só observa é refeito um quadro sim, outro não: ele anda devagar e fica atrás da dupla.
			# Quando ele age (conta, separa, para a luta, examina) volta a ser refeito em todos.
			_ref_skip = live and paired_up and not _snap and not _ref_skip and not brain._ended and not down and check < 0 and not rush \
				and not brain.is_counting() and _ref_cross.x <= 0.0 and brain._intro_p() < 0.0 and FightQuality.of("corpo") <= FightQuality.BALANCED
			if _ref_skip:
				_ref_owed += _dt
			else:
				var beat := _dt
				_dt += _ref_owed
				_ref_owed = 0.0
				_ref_on = true
				_pose_fighter(_ref_fig, -_ref_back)
				_ref_on = false
				_dt = beat
	if walk:
		var who := brain._wk.who()
		for pole: WalkoutFlag in _flags.values():
			pole.visible = false
		var data: Dictionary = brain._wk.cast[who]
		var lt := brain._wk.local_t()
		_runway(data, who, minf(lt, Walkout.WALK_S))
		if _tv.walks():
			_tv.walk.stage(data, who, lt)
			return
		if brain._wk.arrive_t() >= 0.0:
			# Fim do corredor: ele sobe a escada, entra no ringue, saúda a casa e vai para o canto.
			if _entry == null:
				_entry = RingEntry3D.new()
				_entry.setup(self)
			_scene = "chegada"
			_subjects = [_figs[who]]
			_entry.stage(data, who, brain._wk.arrive_t())
			return
		_scene = "entrada"
		_figs[1 - who].root.visible = false
		_figs[who].root.visible = true
		_walk_pose(_figs[who], data.walker, lt, data.ent)
		_subjects = [_figs[who]]
		for g: Dictionary in data.crew:
			_walk_pose(_guest(g.rig, -2.0, true), g, lt, "equipe")
		return
	# Amostra os dois esqueletos antes de aplicar qualquer correção de
	# profundidade. A transmissão e a reprise usam a mesma pose do lance.
	# O replay de um desfecho ainda tem as duas poses gravadas, embora
	# o estado ao vivo já tenha encerrado o combate.
	var paired := _figs.size() == 2 and not brain._loc_on() and not corner and (not brain._ended or not live)
	_tick += 1
	if paired:
		for i in 2:
			var jolt: Vector3 = _inertia.head[i]
			_twirl[i] = Vector2(jolt.x, jolt.y) if jolt.length() > (_twirl[i] as Vector2).length() else (_twirl[i] as Vector2) * exp(-_dt * 2.0)
	if not paired or AppSettings.reduce_motion:
		_inertia.clear()
		_felt.clear()
		_reel.clear()
		_base.clear()
		_joints.clear()
		_capture.clear()
	elif not live and brain.capture_tape.size() == 2:
		_inertia.play(brain.capture_tape)
		_felt.play(brain.capture_tape)
	else:
		_inertia.step([_figs[0].rig, _figs[1].rig], brain.motion_cue(), _dt, not live)
		_share_jolt()
	if _leaps != brain.leaps:
		# Pularam um pedaço da luta: a câmera corta e os dois já aparecem no lugar novo.
		_leaps = brain.leaps
		_capture.clear()
		_base.clear()
		_joints.clear()
		_inertia.clear()
		_floor.clear()
		_tie.clear()
		for f: Dictionary in _figs:
			f.erase("spots")
		_floor.cut = true
		_snap = true
	# Na finalização a pegada fica até o árbitro separar, com a luta já encerrada.
	if live and (paired or _floor.weight > 0.0 and _figs.size() == 2 and not brain._loc_on() and not corner):
		_floor.step(brain, _figs)
	elif live:
		_floor.clear()
	if live and _floor.weight > 0.0 and (not brain._ended or _floor.live):
		brain.mat_spot = Vector2(_floor._at.x, _floor._at.z)
	elif live and not brain._ended:
		brain.mat_spot = Vector2.INF
	if live and paired:
		_tie.step(brain, _figs)
	elif live:
		_tie.clear()
	_mount = brain.pounce_blow() if live else Vector3.ZERO
	if live:
		_blow.tick(brain._time, _dt)
		_fist.tick(brain._time, _dt)
		_reel.tick(brain._time, _dt)
		_base.tick(brain._time, _dt)
		_shove.tick(brain, _dt)
		for i in 2:
			_capture.sway[i] = _reel.base(i)
			_capture.urge[i] = _reel.hurry(i)
	var kept := _hush(live) if paired else []
	var contacts := _pair_targets() if paired else []
	var first := StrikeContact.prepare(contacts)
	# Quem está mais perto do próprio contato vem por último: a luva ou a canela dele procura o corpo do outro neste quadro.
	var striker := _fist.striker() if _fist.striker().y < _blow.striker().y else _blow.striker()
	if live and paired and striker.x >= 0.0:
		first = 1 - int(striker.x)
	var staged := false
	for slot in _figs.size():
		var i := 1-slot if first == 1 else slot
		var fig: Dictionary = _figs[i]
		fig.root.visible = not brain._loc_on() or brain.tv_opens()
		var show := _present(i) if live else {}
		fig.staged = not show.is_empty()
		staged = staged or fig.staged
		_pose_fighter(fig,0.0,show if fig.staged else (contacts[i] if paired else {}))
		if slot == 0 and live and paired and striker.x >= 0.0 and not staged:
			# Quem recebe fica com a pose que vai para a tela antes de o outro procurar o corpo dele: o assentar pode mover a cabeça
			# um palmo, e a luva ou o pé parava onde ela estaria.
			_figs[i].rig.pose = kept[i]
			_steady_one(i, _steady_scene(corner))
			_sat = i
	for i in kept.size():
		_figs[i].rig.pose = kept[i]
	# Primeiro a pose de cada um fica inteira (sem salto, sem osso esticado, sem junta ao contrário); depois os dois
	# corpos se afastam onde um entrou no outro, já com os ossos do tamanho certo.
	_steady_bodies(corner)
	# Quem monta em quem apagou se ajoelha ao redor do corpo, e não dentro dele.
	var mounted := live and _figs.size() == 2 and brain.on_top_of_out()
	if (paired or mounted) and apart and not staged:
		_part_bodies(mounted)
	if paired:
		_calm_rolls()
	VictoryCast.play(self)
	_tv.stage()
	_frame_supports()
	_contact_light(paired)
	if not live:
		return
	brain.capture_tape = [_capture.tape(0, _felt), _capture.tape(1, _felt)]
	for i in 2:
		var spot := PackedVector3Array()
		var free: Dictionary = _free[i]
		if not free.is_empty():
			spot = (free.points as PackedVector3Array).duplicate()
			spot.append(Vector3(float(free.roll), float(free.get("air", 0.0)), 1.0 - float(free.w) if free.has("w") else 0.0))
			if free.has("gaze"):
				spot.append(free.gaze)
			if free.has("spine"):
				spot.append_array(PackedVector3Array([free.spine[0], free.spine[1], free.palms]))
				spot.append_array(free.touch if free.has("touch") else PackedVector3Array([Vector3.ZERO, Vector3.ZERO]))
				if free.has("turn"):
					spot.append_array(PackedVector3Array([free.turn, free.stem]))
		brain.capture_tape[i].append(spot)
		var swing: Dictionary = _figs[i].get("swing", {})
		brain.capture_tape[i].append(swing.left if bool(swing.get("kept", false)) else PackedVector3Array())
		brain.capture_tape[i].append(_felt.slump[i])
		brain.capture_tape[i].append(Apart.tape(_figs[i]) if (paired or mounted) and apart and not staged else PackedVector3Array())
		brain.capture_tape[i].append(Steady.tape(_figs[i]))
		brain.capture_tape[i].append(_aimed[i] if paired and _aimed[i] != PackedVector3Array(STILL) else PackedVector3Array())
		brain.capture_tape[i].append(_hushed[i])
	brain.finish_capture()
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
	elif intro >= FightStage2D.MEET_FROM and not _ref_fig.is_empty():
		_scene = "instrucoes"
		_subjects = [_figs[0], _ref_fig, _figs[1]]
	if brain._ann >= 3.33 and brain._ann < 6.3 and brain._winner in [0,1] and brain._ended:
		_scene = "vitoria"
		_subjects = [_figs[brain._winner]]
	if VictoryCast.active(brain):
		_scene = "assinatura"
		_subjects = [_figs[brain._winner]]
	if live and brain._ref_rushes() and brain._method != "FIN" and not AppSettings.reduce_motion:
		# A parada cabe inteira no quadro, com o árbitro. Depois a transmissão corta para quem venceu.
		if brain._celebration_time() > 0.62 and _figs.size() == 2:
			_scene = "festa"
			_subjects = [_figs[brain._winner]]
		elif brain._end_t > brain._stop_time() - 0.35 and not _ref_fig.is_empty() and _ref_fig.has("ground"):
			_subjects = [_figs[0], _figs[1], _ref_fig]
	if brain._ann_on and brain._ann_belt and brain._winner in [0, 1]:
		# O desenho é lido fora da linha principal enquanto os cartões ainda estão na tela.
		for k in clampi(brain.belts.size(), 1, 3):
			belt_of(_figs[brain._winner], k)
	if brain.promoter != null and brain._ann >= 0.0 and brain._ann < 7.2 and _tv.on != "veredito":
		var official := _guest(brain.promoter, -1.0)
		if brain._ann_belt and brain._winner in [0,1] and brain._ann < 3.03:
			# Uma única peça viaja das mãos do dirigente para a cintura. Só os nós visuais se deslocam, sem
			# antecipar o título no estado. Ele está atrás do campeão: o cinturão corre em volta do corpo.
			var champ: Dictionary = _figs[brain._winner]
			var prop := belt_of(champ)
			var back: Transform3D = champ.root.transform.affine_inverse()
			var left: Vector3 = back * (official.na_hand as Vector3)
			var right: Vector3 = back * (official.fa_hand as Vector3)
			var chest: Basis = (champ.body as Human3D).block(Body3D.B_CHEST).basis
			var flank := -1 if ((left + right) * 0.5 - _v(champ.joints.hip, 0.0)).dot(chest.z) > 0.0 else 1
			var open := prop.hands(left, right, Vector3.UP, back.basis * Vector3.BACK)
			prop.put(prop.mix(open, prop.wrap(champ.body, smoothstep(2.28, 3.03, brain._ann), flank), smoothstep(2.20, 2.40, brain._ann)))
	if brain._iv != null and brain._iv.active():
		_scene = "entrevista"
		_subjects = [_figs[brain._iv.side], _guest(brain._iv.rep, -0.8)]
	if corner:
		_scene = "intervalo"
		if brain._bt < ARENA_S and not brain.boxing and brain._medical_side < 0 and not AppSettings.reduce_motion:
			_scene = "arena"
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
				_scene = "aceno" if float(brain.girl.pose.get("show_wave", 0.0)) > 0.3 and brain._bt < 0.8 + 5.1 else "round"
				_subjects = [presenter]
	if brain.aid.on and not brain.in_replay():
		var medic := _guest(brain.doctor, -0.30)
		if brain._after_shot() == 1 - brain._winner and _figs.size() == 2:
			# O corte do atendimento: quem caiu, o médico e o árbitro no mesmo quadro.
			_scene = "socorro"
			_subjects = [_figs[1 - brain._winner], medic]
	if brain._medical_side >= 0 and (corner or brain._method == "medical") and brain._ann <= 0.2:
		brain._pose_doctor()
		_scene = "medico"
		_subjects = [_figs[brain._medical_side], _guest(brain.doctor, -0.6)]
	_tv.cast()


## Cenas com gente gravada: comemoração, córner, cerimônia.
var _tv := TvScenes.new(self)


## Tratar o atleta no córner (`tv_corner_3d.gd`). `corner_open` põe a câmera no canto do lado pedido, mesmo fora do
## intervalo da luta; com `near`, pelos olhos do cutman, colada no rosto. Ferramentas: "ferro" (gelado), "cotonete",
## "vaselina", "gelo", "agua" (sempre na boca) e "toalha". O ponto do rosto vai de -1 (direita do atleta, queixo) a 1 (esquerda dele, testa);
## `force` encosta a ferramenta.
func corner_open(side: int, near := true) -> void:
	_tv.corner.open(side, near)


func corner_tool(what: String) -> void:
	_tv.corner.tool = what


func corner_aim(at: Vector2, force: float) -> void:
	_tv.corner.aim = at.clamp(-Vector2.ONE, Vector2.ONE)
	_tv.corner.press = clampf(force, 0.0, 1.0)


## O ponto do rosto debaixo do dedo ou do mouse, na posição `at` desta vista.
func corner_face_at(at: Vector2) -> Vector2:
	return _tv.corner.face_at(at / size.max(Vector2.ONE))


## Onde um ponto do rosto aparece nesta vista.
func corner_point(at: Vector2) -> Vector2:
	return _tv.corner.on_screen(at) * size


## De que lado do rosto cada lesão está: -1 é a direita do atleta, no sentido de `corner_aim`.
func corner_sides(side: int) -> Vector4:
	return -ArenaEffects.sides(_figs[side].rig) if side < _figs.size() else -Vector4.ONE


## O gelo que ainda há no ferro e o sangue que o algodão já puxou, de 0 a 1.
func corner_state(cold: float, soak: float) -> void:
	_tv.corner.cold = cold
	_tv.corner.soak = soak


## A mão pesou: ele se encolhe.
func corner_hurt() -> void:
	_tv.corner.sting = 1.0


func corner_close() -> void:
	_tv.corner.close()


## O médico com a tela no comando (`doctor_exam.gd`). `on_feet`: o relógio do round parou e os dois ficaram em pé.
func exam_open(side: int, on_feet: bool) -> void:
	_tv.corner.exam_open(side, on_feet)


func exam_show(clock: float, stop: bool) -> void:
	_tv.corner.exam_clock = clock
	_tv.corner.exam_stop = stop


## Pelos olhos do atleta. Devolve onde a lanterna aparece nesta vista, infinito se ela ficou para trás.
func exam_eyes(on: bool, gaze: Vector2, lamp: Vector2) -> Vector2:
	_tv.corner.inside = on
	_tv.corner.gaze = gaze
	_tv.corner.lamp_at = lamp
	return _tv.corner.lamp_on_screen() * size


func exam_close() -> void:
	_tv.corner.exam_close()
	# A luta volta de outro lugar: o pé preso na lona e as molas do corpo eram de antes do médico.
	_capture.clear()
	_inertia.clear()
	_floor.clear()
	_tie.clear()
	_snap = true


## Desligado só pelas provas que comparam o antes e o depois.
var apart := true
var _landed := 0.0


## O que ainda se cruzou depois das duas poses prontas se separa aqui. No chão a conta é de `mat_3d.gd`.
## Braço e perna não dão meia-volta em volta do próprio osso de um quadro para o outro, venha a pose de onde vier.
func _calm_rolls() -> void:
	for i in 2:
		var f: Dictionary = _figs[i]
		if bool(f.walking) or bool(f.get("staged", false)) or not (f.root as Node3D).visible or not f.has("settled"):
			continue
		var body: Human3D = f.body
		var turn := (f.root as Node3D).transform.basis.orthonormalized()
		var limbs := []
		for s in 2:
			for part: int in [Body3D.P_UARM, Body3D.P_FARM, Body3D.P_THIGH, Body3D.P_SHIN]:
				var limb: Array = body._limb[Body3D.side_bone(s, part)]
				limbs.append([turn * (limb[0] as Vector3), turn * (limb[1] as Vector3), turn * (limb[2] as Vector3), limb[3]])
		var fronts := _joints.rolls(i, limbs, _dt, _tick, bool(_steady_now.get("cut", false)))
		if fronts.is_empty():
			continue
		var back := turn.transposed()
		for s in 2:
			for n in 4:
				var bone := Body3D.side_bone(s, [Body3D.P_UARM, Body3D.P_FARM, Body3D.P_THIGH, Body3D.P_SHIN][n])
				var limb: Array = body._limb[bone]
				body.pose_limb(bone, limb[0], limb[1], back * fronts[s * 4 + n] * (limb[2] as Vector3).length(), limb[3])
			var foot: Array = body._limb[Body3D.side_bone(s, Body3D.P_FOOT)]
			body.pose_foot(s, foot[0], foot[1])
		body.settle(f.settled[0], f.settled[1])
		body.bound()


func _part_bodies(mounted := false) -> void:
	var act := String(brain._act.get("type", "")) if not brain.in_replay() else String(brain.motion_cue().get("type", ""))
	var close := String(brain.st.get("pos", "solto")) != "solto" or act in ["queda", "clinch"] or mounted
	# Na queda a conta vale até as costas encostarem na lona; depois a pose do chão assume.
	var amount := 1.0 - smoothstep(0.55, 1.0, _floor.weight)
	if act == "queda" or mounted:
		amount = 1.0
		_landed = 1.0
	else:
		# Com os dois já na lona a separação sai aos poucos: largar de uma vez jogava a coxa para dentro do peito.
		_landed = 0.0 if not brain.in_replay() and String(brain.st.get("pos", "solto")) != "chao" else move_toward(_landed, 0.0, _dt / 0.7)
		amount = maxf(amount, smoothstep(0.0, 1.0, _landed))
	var fence := Vector2.ZERO if brain.ring else Vector2(brain.bounds + 0.50, 24.0 if brain._circle else float(brain.cage_sides))
	var taped := brain.in_replay() and brain.capture_tape.size() == 2 and (brain.capture_tape[0] as Array).size() > 7
	for i in _figs.size():
		_figs[i].firm = _fist.firm(i) if i < 2 and not brain.in_replay() else 0.0
		_figs[i].lands = act != "queda" and not mounted and String(brain.st.get("pos", "solto")) == "chao"
	if (Apart.play(_figs, [brain.capture_tape[0][7], brain.capture_tape[1][7]]) if taped else Apart.solve(_figs, amount, close, _dt, _tick, fence)) == 0:
		return
	for f: Dictionary in _figs:
		var off: Vector3 = f.get("apart", Vector3.ZERO)
		f.erase("apart")
		if off != Vector3.ZERO and f.get("locks") != null:
			var k: Array = f.locks_pose
			f.locks.pose(f.rig, k[0] + off, k[1], k[2], k[3], k[4] + off, k[5] + off)


## O corpo que vai para a tela não salta, não estica e não dobra para o lado errado (`steady_3d.gd`). É o último
## passo da pose, ao vivo e na reprise. No corte de cena a pose nova vale inteira.
func _steady_bodies(corner: bool) -> void:
	var scene := _steady_now if _sat >= 0 else _steady_scene(corner)
	for i in _figs.size():
		if i != _sat:
			_steady_one(i, scene)
	_sat = -1
	if not brain.in_replay():
		brain.mat_busy = _rising[0] != null or _rising[1] != null or _loose[0] != null or _loose[1] != null
		brain.laid_head = Vector3.INF
		if brain._ended and brain._winner in [0, 1] and _loose[1 - brain._winner] != null:
			var out: PackedVector3Array = Steady.points(_figs[1 - brain._winner])
			if out.size() == LooseBody.COUNT:
				brain.laid_head = out[LooseBody.HEAD]
				brain.laid_hip = out[LooseBody.HIP]


## O que os dois corpos têm em comum no assentar deste quadro.
func _steady_scene(corner: bool) -> Dictionary:
	var stamp := [brain.in_replay(), int(brain.replay.get("take", -1)), float(brain.replay.get("hold", 0.0)) > 0.0, corner, brain._loc_on()]
	var clock := float(brain.replay.get("t", 0.0)) if brain.in_replay() else 0.0
	var cut := _snap or stamp != _steady_stamp or clock < _steady_clock
	_steady_stamp = stamp
	_steady_clock = clock
	var taped := brain.in_replay() and brain.capture_tape.size() == 2
	var cue := brain.motion_cue() if _figs.size() == 2 else {}
	var held := String(cue.get("pos", "solto")) != "solto" or String(cue.get("type", "")) in ["queda", "clinch"]
	# No chão e no clinch o próprio encaixe já deixou os braços dentro do que a junta permite, sem entrar no outro corpo.
	var locked := maxf(_floor.weight, _tie.weight) > 0.97
	_steady_now = {"cut": cut, "taped": taped, "cue": cue, "held": held, "locked": locked}
	return _steady_now


func _steady_one(i: int, scene: Dictionary) -> void:
	var cue: Dictionary = scene.cue
	var cut: bool = scene.cut
	var held: bool = scene.held
	var locked: bool = scene.locked
	var f: Dictionary = _figs[i]
	f.locked = locked
	f.tie_feet = _tie.weight > 0.97 and _tie._shot.is_empty() or i < 2 and _corner[i].on
	if bool(f.walking) or bool(f.get("staged", false)) or not (f.root as Node3D).visible:
		f.erase("steady")
		f.erase("shown")
		return
	if scene.taped:
		var take: Array = brain.capture_tape[i]
		# Quadro sem correção na fita (a pose ao vivo veio inteira, ou era outra cena): vale só o que não depende
		# dos quadros anteriores, como o comprimento dos ossos e o lado das juntas.
		if not Steady.play(f, take[8] if take.size() > 8 else PackedVector3Array()):
			Steady.settle(f, _dt, _tick, true, held)
	else:
		var turn_phase := 0.0
		var heel_target := Vector3.INF
		if cue.get("k") == "chute_giratorio" and cue.get("side") == i and cue.get("zone") == "body" and cue.get("hit"):
			if absf(float(cue.p)-float(cue.at)) < .24:
				var other: Dictionary = _figs[1-i]
				var frame := Steady.points(other)
				if frame.size() >= LooseBody.COUNT:
					var belly := frame[Steady.HIP].lerp(frame[Steady.NECK],.43)
					var near := belly.direction_to(f.frame_hip).slide(Vector3.UP).normalized()
					heel_target = belly + near*(.46*float(other.joints.U)+.12*float(f.joints.U))
			# Só a entrada. A volta à base segue o ritmo normal.
			if float(cue.p) <= float(cue.at):
				turn_phase = inverse_lerp(FightStage2D.SPIN_TURN.x, float(cue.at), float(cue.p))
		# No fim da queda, a ponta do pé pode erguer o joelho que
		# já recebeu o peso do tronco. Conservar os apoios do chão.
		var support := Vector2.INF
		if _floor.live and i == _floor._top and not _floor._lift.is_empty() and cue.get("type") == "queda":
			var landed: PackedVector3Array = _floor.shown[i]
			support = Vector2(landed[Mat.KN].y, landed[Mat.KN+1].y)
		Steady.settle(f, _dt, _tick, cut, held, turn_phase, support, heel_target)


## A sombra e o limite da lente seguem o último ajuste do punho e do pé.
## Os pontos da malha e as manchas usam o mesmo espaço local. A fita já
## devolve a pose corrigida, inclusive quando os dois corpos se separam.
const SUPPORT_POINTS := [LooseBody.HEAD, LooseBody.KN, LooseBody.KN + 1, LooseBody.WR, LooseBody.WR + 1]


func _sole_shadow(footprint: Sprite3D, an: Vector3, toe: Vector3, u: float) -> void:
	var grounded := 1.0 - smoothstep(0.042, 0.58, minf(an.y, toe.y) / u)
	var heel := 1.0 - smoothstep(0.045, 0.38, an.y / u)
	var tip := 1.0 - smoothstep(0.018, 0.28, toe.y / u)
	var width := 0.94 + 0.73 * minf(heel, tip) + 0.48 * (1.0 - grounded)
	_contact(footprint, an.lerp(toe, 0.44 + 0.45 * (tip - heel)), width * u, (0.63 + 0.32 * (1.0 - grounded)) * u, 0.795 * grounded)
	footprint.rotation = Vector3(-PI * 0.5, atan2(an.z - toe.z, toe.x - an.x), 0.0)


func _frame_supports() -> void:
	for f: Dictionary in _figs:
		var anchors: Array = f.support
		var tape: Array = f.get("spots", [])
		if f.walking or f.staged or not f.root.visible or tape.size() != 3 or int(tape[2]) != _tick:
			for node: Sprite3D in anchors:
				node.visible = false
			continue
		var p: PackedVector3Array = tape[0]
		var u := float(f.rig.height_k)
		for s in 2:
			var side := "n" if f.rig.dir * (1.0 if s == 0 else -1.0) > 0.0 else "f"
			var an := p[LooseBody.AN + s]
			var toe := p[LooseBody.TO + s]
			var wrist := p[LooseBody.WR + s]
			f[side + "l_foot"] = toe.lerp(an, 0.38)
			f[side + "a_glove"] = wrist + p[LooseBody.EL + s].direction_to(wrist) * 0.22 * u
			_sole_shadow(f[side + "l_contact"], an, toe, u)
		for k in anchors.size():
			var joint: int = SUPPORT_POINTS[k]
			var at := p[joint]
			var air := maxf(0.0, at.y / u - LooseBody.RADIUS[joint])
			var spread := (1.58 if joint == LooseBody.HEAD else 1.02) + air
			_contact(anchors[k], at, spread * u, spread * u, 0.53 * (1.0 - smoothstep(0.0, 0.46, air)))


var _steady_stamp: Array = []
## Quem já assentou neste quadro antes de o outro posar, ou -1, e a cena em que foi.
var _sat := -1
var _steady_now := {}
var _steady_clock := 0.0


func _seat(i: int) -> void:
	while _seats.size() <= i:
		var index := _seats.size()
		var seat := Node3D.new()
		_vp.add_child(seat)
		_seats.append(seat)
		seat.position.x = (-1.0 if index == 0 else 1.0) * (brain.bounds - 2.4)
		_building = seat
		var pad := _part(_taper(1.0), _mat(UIColors.CORNER_RED if index == 0 else UIColors.CORNER_BLUE))
		CeremonyProps.corner(seat, -1.0 if index == 0 else 1.0, UIColors.CORNER_RED if index == 0 else UIColors.CORNER_BLUE)
		pad.scale = Vector3(1.38, 0.18, 1.38)
		pad.position.y = 1.59
		for k in 4:
			var base := Vector3(cos(PI * k / 2.0), 0.0, sin(PI * k / 2.0))
			_seg(_part(_taper(1.0), _mat(Color.SILVER)), base * 0.59, base * 0.4 + Vector3.UP * 1.56, 0.08)
		_building = null
	_seats[i].transform = Transform3D(Basis.IDENTITY, Vector3((-1.0 if i == 0 else 1.0) * (brain.bounds - 2.4), 0, 0))
	_seats[i].visible = true


func _round_sign(fig: Dictionary, n := 0) -> void:
	if _board == null:
		_board = CeremonyProps.new()
		_vp.add_child(_board)
		_board.prepare(_org, _logo, String(brain.bout_info.get("event", "")))
	_board.visible = true
	_board.hold(fig, n if n > 0 else brain._girl_n)


# --- Direção de TV ---------------------------------------------------------------------------

## Planos: aberto (geral alto), lateral (na altura da cintura, por fora da grade), fechado (perto
## e de lado) e de cima (no chão mostra bem quem está por cima). Corta de plano a cada poucos
## segundos, corta para o fechado no knockdown e no fim, e enquadra a dupla inteira sozinho
## (cabeça e pés sempre dentro).
## `mat`: a altura com a luta no chão. A principal é a mesma do alto da grade, só que fechada nos dois.
const SHOTS := {
	"aberto": {"yaw": 0.22, "pitch": 13.0, "pad": 1.31, "mat": 21.0},
	"lateral": {"yaw": -0.15, "pitch": 6.0, "pad": 1.24, "mat": 8.0},
	"fechado": {"yaw": 0.48, "pitch": 8.0, "pad": 1.0, "mat": 10.0},
	"cima": {"yaw": 0.1, "pitch": 42.0, "pad": 1.24},
	"grua": {"yaw": 0.30, "pitch": 22.0, "pad": 1.4},
	"baixa": {"yaw": 0.40, "pitch": 1.5, "pad": 1.2},
	"rosto": {"yaw": 0.60, "pitch": 2.0, "pad": 1.2},
	"ombro": {"yaw": 0.84, "pitch": 5.0, "pad": 1.2},
	"pegada": {"yaw": 0.34, "pitch": 4.0, "pad": 1.0},
	"aperto": {"yaw": 0.38, "pitch": 15.0, "pad": 1.02},
	"replay1": {"yaw": -0.7, "pitch": 4.0, "pad": 1.25},
	"replay2": {"yaw": 1.0, "pitch": 10.0, "pad": 1.05},
}
var _live_distance := 0.0
## A contagem no ringue: a lente em quem caiu, e o quanto a imagem tomba com ele.
const CountShot := preload("res://scripts/ui/fight2d/count_shot_3d.gd")
var _counted := false
var _tilt := 0.0
var _tracking_zoom := 0.0
var _lead := Vector3.ZERO
var _prior_aim := Vector3.ZERO
## Quem apagou ou caiu, o tranco mais recente de cada um e a conta dos quadros mostrados.
var _loose: Array = [null, null]
## Quem está se levantando do chão: [lance, `Rise` ou nulo]. E os pontos que mandaram na malha neste quadro.
var _rising: Array = [null, null]
const WINNER_RISE_S := 1.9
## Onde e para que lado ficou quem foi finalizado: [quadril, rumo dos pés], ou vazio.
var _rest: Array = [[], []]
var _free: Array = [{}, {}]
## A caminhada de cada um do canto até o alcance do outro.
var _corner: Array[CornerWalk] = [CornerWalk.new(), CornerWalk.new()]
var _floor := MatFlow.new()
var _tie := Clinch.new()
## Golpe de corpo inteiro gravado, em pé.
const StrikeFlow := preload("res://scripts/ui/fight2d/strike_flow_3d.gd")
var _blow := StrikeFlow.new()
## Soco de corpo inteiro gravado, em pé, no MMA e no boxe.
const PunchFlow := preload("res://scripts/ui/fight2d/punch_flow_3d.gd")
var _fist := PunchFlow.new()
## O corpo de quem leva o golpe (`reel_3d.gd`).
var _reel := Reel.new()
## O corpo de quem está solto, em pé (`on_feet_3d.gd`). `standing` desliga a camada nas folhas de comparação.
const OnFeet := preload("res://scripts/ui/fight2d/on_feet_3d.gd")
var _base := OnFeet.new()
## O que cada junta alcança e a pressa com que um osso rola (`joints_3d.gd`).
const Joints := preload("res://scripts/ui/fight2d/joints_3d.gd")
var _joints := Joints.new()
var standing := true
## O quadro em que a reação acaba porque ele já bate ainda foi mirado com a sobra dela: é a sobra que vai para a fita.
const STILL := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _aimed: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
## O tranco das molas antigas, que ainda vale no chão e no clinch, já com o que cabe a cada uma das duas.
var _felt := HitInertia.new()
var _twirl: Array = [Vector2.ZERO, Vector2.ZERO]
var _tick := 0
var _shot := "aberto"
var _shot_left := 6.0
var _shot_n := 0
var _last_kd := false
var _shot_age := 0.0
var _stare_cut := false
var _last_ground := false
## Há quanto tempo a dupla parou na lona, e quanto a câmera de lado espera antes de dar lugar à de cima.
var _down_for := 0.0
const DOWN_HOLD := 0.9
var _struck := 1 ## quem recebeu o golpe do replay


## As câmeras da luta em pé: abertura da lente, altura, quanto a dupla ocupa do quadro, o ângulo de lado em
## relação à linha entre os dois, por quantos segundos fica no ar e quanto a mão do operador treme.
## `aberto` é a câmera principal, no tripé atrás da grade; as outras trabalham na beira da jaula, no ombro
## de um atleta ou na grua.
## `tall` é o ângulo com o celular em pé: de lado a dupla só cabe pequena, em diagonal ela enche o quadro.
## `clear` é quanto espaço, em U, sobra entre os dois quadris na imagem: a câmera nunca gira além disso.
## `crop` corta até o joelho, como a câmera da beira da jaula (some quando alguém chuta ou derruba).
const LIVE := {
	"aberto": {"fov": 25.0, "pitch": 16.5, "fill": 0.87, "side": 0.20, "tall": 0.60, "clear": 2.9, "crop": 0.0, "hold": 8.4, "hand": 0.0},
	"lateral": {"fov": 25.0, "pitch": 4.6, "fill": 0.93, "side": 0.44, "tall": 0.84, "clear": 2.5, "crop": 1.35, "hold": 5.0, "hand": 1.0},
	"fechado": {"fov": 23.0, "pitch": 3.2, "fill": 0.95, "side": 0.66, "tall": 0.94, "clear": 2.4, "crop": 1.6, "hold": 4.4, "hand": 1.0},
	"ombro": {"fov": 33.0, "pitch": 7.4, "fill": 0.93, "side": 1.06, "tall": 1.14, "clear": 1.85, "crop": 1.0, "hold": 3.8, "hand": 1.2},
	"baixa": {"fov": 40.0, "pitch": 0.8, "fill": 0.95, "side": 0.46, "tall": 0.70, "clear": 2.6, "crop": 0.0, "hold": 4.2, "hand": 0.7},
	"grua": {"fov": 29.0, "pitch": 21.0, "fill": 0.76, "side": 0.30, "tall": 0.56, "clear": 2.7, "crop": 0.0, "hold": 4.6, "hand": 0.0},
	"pegada": {"fov": 23.0, "pitch": 5.0, "fill": 0.90, "side": 0.40, "tall": 0.52, "clear": 1.2, "crop": 0.8, "hold": 4.4, "hand": 0.9},
}
## A transmissão mora na câmera principal, no alto do tripé, olhando por cima da grade: mais da metade da luta passa
## por ela, em planos longos. A beira da jaula, o ombro e a grua entram uma vez cada e devolvem.
const ROTATION := ["aberto", "lateral", "aberto", "ombro", "aberto", "fechado", "aberto", "baixa", "aberto", "lateral", "aberto", "grua"]
## Dois planos seguidos precisam de ângulos bem diferentes; com menos que isto o corte parece um tranco.
const CUT_ANGLE := 0.42
## Rumo da câmera nesta tomada, em relação à linha entre os dois, e quanto a dupla gira sem ela acompanhar.
var _live_side := 0.10
var _pair_yaw := 0.0
var _live_yaw := 9.0
## Aproxima a câmera da perpendicular durante a disputa de pegadas.
var _tight := 0.0
## Quanto a câmera pode girar agora sem um corpo tapar o outro, e quanto deste plano corta nos joelhos.
var _arc := 0.5
var _crop := 0.0
## Quanto a grua já desceu. Quando a troca começa ela termina a descida depressa: golpe não se mostra de longe.
var _crane := 0.0
## 1 na descida que abre cada assalto: a grua parte do alto da arena, com o octógono inteiro no quadro.
var _opening := 0.0
var _tied_for := 0.0
## O corte para o rosto: em quem a lente está, quem espera a vez e há quanto tempo a dupla só se estuda.
var _face_of := -1
var plan_lock := "" ## ferramenta de conferência: prende o plano (tools/fight_strip.gd --plano=)
var _face_next := -1
var _face_rest := 5.0
var _study := 0.0
var _hurt_was: Array[float] = [0.0, 0.0]
const FACE_S := 1.5


## Depois do golpe que balança, a transmissão corta para o rosto de quem sentiu; no estudo longo, para o
## rosto de um e depois do outro. Só com ninguém atacando, e volta à câmera principal no primeiro golpe.
func _face_cut(delta: float, lull: bool) -> String:
	_face_rest -= delta
	for i in 2:
		var now := float(brain.rock[i])
		if now > 0.34 and now > _hurt_was[i] + 0.12:
			_face_next = i
		_hurt_was[i] = now
	var standing := String(brain.st.get("pos", "solto")) == "solto" and _apart() > 3.4
	if _shot == "rosto":
		if not standing or not lull or brain.rigs[_face_of].ko:
			_face_next = -1
			return "aberto"
		# O relógio é o do próprio plano: a escolha do próximo corte já renovou `_shot_left` neste quadro, e por ela o
		# rosto ficava seis segundos no ar com a luta correndo.
		if _shot_age < FACE_S:
			return "rosto"
		if _face_next >= 0 and _face_next != _face_of:
			# O contraplano: o rosto do outro.
			_face_of = _face_next
			_face_next = -1
			_snap = true
			return "rosto"
		_face_next = -1
		_study = 0.0
		return "aberto"
	_study = _study + delta if standing and lull else 0.0
	if not standing or not lull or _face_rest > 0.0 or _shot == "grua" or _shot_age < 1.4:
		return ""
	if _backdrop_busy(_face_next if _face_next >= 0 else _shot_n % 2):
		return ""
	if _face_next >= 0:
		_face_of = _face_next
		_face_next = -1
	elif _study > 1.1 and _shot_left < 1.6:
		_face_of = _shot_n % 2
		_face_next = 1 - _face_of
	else:
		return ""
	_face_rest = 15.0
	return "rosto"


## O árbitro colado atrás de quem a lente mostraria: o corte espera ele andar.
func _backdrop_busy(i: int) -> bool:
	if _ref_fig.is_empty() or not _ref_fig.root.visible or not _ref_fig.has("ground"):
		return false
	var f: Dictionary = _figs[i]
	var face: Vector3 = f.frame_face
	var ahead := atan2(face.x, face.z)
	var turn := -signf(sin(ahead)) if absf(sin(ahead)) > 0.05 else 1.0
	var yaw := ahead + turn * _clear_backdrop(f.frame_head, ahead, turn)
	var man := ((_ref_fig.ground as Vector3) - (f.frame_head as Vector3)) * Vector3(1, 0, 1)
	var away := Vector3(-sin(yaw), 0, -cos(yaw))
	return man.length() < 9.0 and man.dot(away) > 0.0 and away.angle_to(man.normalized()) < 0.36


var _face_open := 0.86


## Quanto abrir em relação ao nariz dele para o árbitro não aparecer colado atrás da cabeça.
func _clear_backdrop(head: Vector3, ahead: float, turn: float) -> float:
	if _ref_fig.is_empty() or not _ref_fig.root.visible or not _ref_fig.has("ground"):
		return 0.86
	var man := ((_ref_fig.ground as Vector3) - head) * Vector3(1, 0, 1)
	var best := 0.86
	var top := -INF
	for open: float in [0.86, 0.72, 1.00, 0.58, 1.14]:
		var yaw := ahead + turn * open
		var away := Vector3(-sin(yaw), 0, -cos(yaw))
		var score := -0.9 * absf(open - 0.86)
		if man.dot(away) > 0.0:
			score -= 1.0 - smoothstep(0.10, 0.34, absf(away.angle_to(man.normalized())))
		if score > top:
			top = score
			best = open
	return best


## Cabeça e ombros, em três quartos, na altura dos olhos. A luva do outro pode entrar na beira do quadro.
func _follow_face(delta: float, cut: bool, aspect: float) -> void:
	var f: Dictionary = _figs[_face_of]
	var h := float(f.rig.height_k)
	var face: Vector3 = f.frame_face
	var ahead := atan2(face.x, face.z)
	# Do lado da câmera principal, aberto o bastante para o adversário não tapar.
	var turn := -signf(sin(ahead)) if absf(sin(ahead)) > 0.05 else 1.0
	if cut:
		_face_open = _clear_backdrop(f.frame_head, ahead, turn)
	var yaw := ahead + turn * (_face_open + 0.12 * smoothstep(0.0, FACE_S, _shot_age))
	_cam.fov = 17.0
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var axis := Vector3(sin(yaw) * 0.999, 0.03, cos(yaw) * 0.999)
	var aim: Vector3 = f.frame_head
	aim.y -= 0.62 * h
	var dist := 3.7 * h / (2.0 * tv) * maxf(1.0, 0.82 / aspect)
	_cam_look = _cam_look.lerp(aim, 1.0 if cut else 1.0 - exp(-5.2 * delta))
	if cut:
		_live_yaw = yaw
		_live_distance = dist
	else:
		_live_yaw = lerp_angle(_live_yaw, yaw, 1.0 - exp(-1.6 * delta))
		_live_distance = lerpf(_live_distance, dist, 1.0 - exp(-3.0 * delta))
	axis = Vector3(sin(_live_yaw), 0.03, cos(_live_yaw)).normalized()
	_cam_pos = _cam_look + axis * _live_distance


func _pick_shot() -> String:
	var pos := String(brain.st.get("pos", "solto"))
	_shot_n += 1
	if pos == "chao":
		# Sentados na tela a câmera fica na altura deles. De cima só se via o topo das cabeças.
		var seated := _floor._walled and _floor._leaning()
		if seated:
			return _kit.mat(["fechado", "lateral", "fechado", "aberto"][_shot_n % 4])
		return String(_kit.ground[_shot_n % _kit.ground.size()])
	if pos == "clinch" and _tied_for > 1.5 and _shot != "pegada" and _kit.allow("fechado"):
		return "pegada"
	var next := String(_kit.tour[_shot_n % _kit.tour.size()])
	if next == _shot:
		_shot_n += 1
		next = String(_kit.tour[_shot_n % _kit.tour.size()])
	# De trás do ombro, colados, um tapa o outro.
	if next == "ombro" and (pos != "solto" or _apart() < 4.4):
		next = _kit.instead(_shot)
	return next


## De 0 (deitado, tela larga) a 1 (celular em pé).
func _tallness() -> float:
	return 1.0 - smoothstep(0.62, 1.15, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))


## O maior ângulo em volta da dupla em que os dois ainda aparecem separados.
func _clear_arc(lens: Dictionary) -> float:
	var gap := maxf(0.1, _apart())
	var body := 0.5 * (float(_figs[0].rig.height_k) + float(_figs[1].rig.height_k))
	return acos(clampf(float(lens.clear) * body / gap, 0.40, 0.96))


func _apart() -> float:
	if _figs.size() != 2 or not _figs[0].has("frame_hip"):
		return 0.0
	return Vector2(_figs[0].frame_hip.x - _figs[1].frame_hip.x, _figs[0].frame_hip.z - _figs[1].frame_hip.z).length()


## O rumo de quem olha a dupla exatamente de lado.
func _across() -> float:
	var line: Vector3 = _figs[1].frame_hip - _figs[0].frame_hip
	if line.x < 0.0:
		line = -line
	return clampf(atan2(-line.z, maxf(0.6, line.x)), -0.8, 0.8)


## De que lado da dupla entra a câmera desta tomada: longe do ângulo anterior, com o árbitro fora de cima
## dos dois e, no desempate, de frente para os rostos.
func _pick_side(shot: String) -> float:
	# Um plano fechado da luta ("aperto", "parede") não tem lado próprio: o corte de volta escolhe o da câmera aberta.
	var lens: Dictionary = LIVE.get(shot, LIVE["aberto"])
	var want := minf(lerpf(float(lens.side), float(lens.tall), _tallness()), _clear_arc(lens))
	var mid: Vector3 = (_figs[0].frame_hip + _figs[1].frame_hip) * 0.5
	var best := want
	var top := -INF
	for sign_v: float in [1.0, -1.0]:
		for nudge: float in [-0.12, 0.0, 0.12]:
			var side := sign_v * (want + nudge)
			var yaw := _across() + side
			var right := Vector3(cos(yaw), 0.0, -sin(yaw))
			var axis := Vector3(sin(yaw), 0.0, cos(yaw))
			var score := -0.5 * absf(nudge)
			if absf(yaw - _live_yaw) < CUT_ANGLE:
				score -= 1.6 * (1.0 - absf(yaw - _live_yaw) / CUT_ANGLE)
			for f: Dictionary in _figs:
				if f.has("frame_face"):
					score += 0.22 * (f.frame_face as Vector3).dot(axis)
				if not _ref_fig.is_empty() and _ref_fig.root.visible and _ref_fig.has("ground"):
					var gap := absf(((_ref_fig.ground as Vector3) - (f.frame_hip as Vector3)).dot(right))
					score -= 0.8 * (1.0 - smoothstep(0.7, 2.0, gap))
			# Quem está encostado na grade é filmado pelo lado de dentro.
			score -= 0.02 * absf(mid.x + axis.x * 6.0)
			if score > top:
				top = score
				best = side
	return best


func _bbox() -> AABB:
	var box := AABB()
	var first := true
	for f: Dictionary in _subjects:
		var r: Rig2D = f["rig"]
		var j: Dictionary = f["joints"]
		var depth := float(f.depth) + float(r.pose.get("zz", 0.0)) + float(r.pose.get("orbit", 0.0))
		# O corpo solto não cai exatamente onde a queda da transmissão cairia, e o chão em volume tem o
		# próprio encaixe: a câmera enquadra o que se vê.
		var i := brain.rigs.find(r)
		var free: Dictionary = _free[i] if i in [0, 1] else {}
		var own := free.has("palms") and (free.palms as Vector3).z > 0.95
		for k: String in ["hip", "head", "neck", "na_wr", "fa_wr", "nl_an", "fl_an", "nl_kn", "fl_kn"]:
			if own:
				break
			var p := _v(j[k], depth)
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
		if not free.is_empty():
			for p: Vector3 in free.points:
				if first:
					box = AABB(p, Vector3.ZERO)
					first = false
				box = box.expand(p)
	return box.grow(0.66)


# Projeta os apoios, a cabeça e as luvas já corrigidos pela animação. Os
# cantos vazios da caixa dos dois atletas não devem afastar a câmera.
const FRAME_RADII := {"frame_head": 0.66, "frame_hip": 0.74, "na_glove": 0.43,
	"fa_glove": 0.43, "nl_foot": 0.34, "fl_foot": 0.34}


## Fora da primeira fila a câmera sobe com a arquibancada, por cima de quem está de pé.
func _above_crowd(at: Vector3) -> Vector3:
	# O piso fica 1,20 m abaixo da lona: a câmera só precisa passar por cima de quem está em pé.
	var spot := on_canvas(at)
	var beyond := Vector2(spot.x, spot.z).length() - (_bowl.apothem + _bowl.walkway + 5.0)
	if beyond > 0.0:
		at.y = maxf(at.y, lerpf(at.y, 4.4, smoothstep(0.0, 4.0, beyond)))
	return at


func _follow_pair(delta: float, cut: bool, aspect: float) -> void:
	var lens: Dictionary = LIVE.get(_shot, LIVE.aberto)
	var still := AppSettings.reduce_motion
	var travel := 0.0 if still else smoothstep(0.15, 4.6, _shot_age)
	var safe: bool = brain._rt < brain._wide_until or brain.st.pos == "chao" or _last_kd
	_cam.fov = float(lens.fov)
	# Na transmissão horizontal o operador fica na plataforma externa.
	# Com uma lente mais longa, o atleta mais próximo não encobre o outro
	# quando os dois avançam na diagonal. No controle direto o eixo é fixo.
	if _shot == "aberto" and brain.direct_side() < 0 and not still and AppSettings.cinema:
		_cam.fov = lerpf(30.0, _cam.fov, smoothstep(1.0, 1.55, aspect))
	if cut:
		_live_side = _pick_side(_shot)
		_pair_yaw = _across()
		_tight = 1.0 if _shot == "pegada" else 0.0
		_crane = 0.0
		_arc = _clear_arc(lens)
	else:
		# A dupla gira em volta dela mesma e o operador anda junto, devagar, para um não tapar o outro.
		_pair_yaw = lerpf(_pair_yaw, _across(), 1.0 - exp(-0.85 * delta))
	# A disputa de pegadas precisa deixar visíveis também as bases.
	# Abrir o ângulo desde a entrada, antes da mudança de nível.
	var holding: bool = brain.st.pos == "clinch" or brain._act.get("type", "") in ["clinch", "queda", "mat_return"]
	_tight = move_toward(_tight, 1.0 if holding else 0.0, delta * (2.8 if holding else 1.5))
	# A dupla encurta para bater e volta: o operador contorna devagar, sem chicotear a cada soco.
	_arc = lerpf(_arc, _clear_arc(lens), 1.0 - exp(-(1.5 if _clear_arc(lens) < _arc else 0.7) * delta))
	# Pé que sobe ou corpo que cai precisa aparecer inteiro: o corte nos joelhos abre antes.
	var act := String(brain._act.get("type", ""))
	var low: bool = act in ["queda", "mat_return", "kd", "puxa_guarda"] or act == "golpe" and _foot_strike(String(brain._act.get("b", {}).get("k", "")))
	var crop := 0.0 if low or safe or still or brain.direct_side() >= 0 else float(lens.crop)
	# "Perto" corta na canela e enche a tela com os dois. Quando o pé sobe ou alguém cai, abre de novo.
	var close_play := brain.direct_side() >= 0 and AppSettings.player_camera == 1 and not low and not safe and not still and not holding
	if close_play:
		crop = 0.62
	_crop = crop if cut else move_toward(_crop, crop, delta * (4.5 if crop < _crop else 0.7))
	if _shot == "grua" and not still:
		var trading: bool = String(brain._act.get("type", "")) in ["golpe", "queda", "kd"]
		_crane = move_toward(_crane, 1.0, delta * (1.5 if trading else 0.21))
		travel = smoothstep(0.0, 1.0, _crane)
	var yaw := _pair_yaw + _live_side
	var pitch := deg_to_rad(float(lens.pitch))
	if still:
		pitch = deg_to_rad(7.0)
		yaw = 0.0
	elif brain.direct_side() >= 0:
		# Conservar vermelho à esquerda. O eixo acompanha parte do
		# giro da dupla para que um passo lateral permaneça legível.
		yaw = clampf(0.60 * _pair_yaw + brain._pan_lead * 0.07, -0.43, 0.43)
		# Na curta distância a câmera desce com a dupla. A lente
		# continua cobrindo as quatro luvas e todos os apoios.
		pitch = deg_to_rad(lerpf(7.2, 11.8, smoothstep(3.2, 9.4, _apart())))
		# Ver a cabeça e a mão que disputa o braço sem inverter o eixo de comando.
		# A abertura começa durante a entrada, antes de um dos joelhos descer.
		var tie := smoothstep(0.0, 1.0, _tight)
		pitch = lerpf(pitch, deg_to_rad(16.5), tie)
		yaw = lerpf(yaw, clampf(_pair_yaw, -0.34, 0.34), tie)
		if AppSettings.player_camera == 2:
			# "Alta" mostra a distância e o octógono em volta, para quem joga no passo.
			pitch += deg_to_rad(8.5) * (1.0 - 0.5 * tie)
	else:
		yaw += signf(_live_side) * 0.09 * travel + 0.05 * sin(_t * 0.21)
		yaw += clampf(brain._pan_lead * 0.062, -0.06, 0.06)
		if _shot == "grua":
			# A grua entra do alto e desce até a altura da grade.
			pitch = lerpf(pitch + deg_to_rad(7.0) * _opening, deg_to_rad(8.0), travel)
	if not still and brain.direct_side() < 0:
		# Evitar sobreposição no eixo de ataque. Ângulos por trás da
		# guarda ficam na reprise, quando o contato já foi mostrado.
		var angle := lerpf(_arc, minf(_arc, lerpf(0.34, 0.50, _tallness())), _tight)
		yaw = _pair_yaw + clampf(yaw - _pair_yaw, -angle, angle)
		pitch = lerpf(pitch, maxf(pitch, deg_to_rad(12.0)), _tight)
	_live_yaw = yaw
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
	floor_y += _crop * 0.24 * (crown - floor_y)
	aim.y = (crown + floor_y) * 0.5
	# No PC a tarja de tempo está no centro inferior. Reservar o espaço
	# até durante a troca de dispositivo para não pulsar a cada toque.
	var lower_third := AppSettings.desktop_build and brain.direct_side() >= 0 and aspect >= 1.32 and not still
	if lower_third:
		aim.y -= (crown - floor_y) * .037
	if brain._score_visible() and brain._low_bug():
		aim.y -= (crown - floor_y) * 0.028
	if not still:
		aim.x += brain._pan_lead * 0.69
	# O operador antecipa o deslocamento dos quadris, sem perseguir
	# a mão que golpeia. Um corte zera a velocidade da tomada anterior.
	if cut or still or delta <= .0001:
		_lead = Vector3.ZERO
	else:
		var speed := (aim - _prior_aim) / delta
		speed.y = 0.0
		_lead = _lead.lerp(speed.limit_length(5.2) * .108, 1.0 - exp(-5.3 * delta))
	_prior_aim = aim
	var blend := 1.0 if cut else 1.0 - exp(-6.35 * delta)
	_cam_look = _cam_look.lerp(aim + _lead, blend)
	var fill := float(lens.fill)
	if still or safe:
		fill = minf(fill, 0.84)
	elif brain.direct_side() >= 0:
		# Reserva para a passada de entrada ou para o recuo, sem fechar a lente no jab.
		fill = 0.91 - 0.045 * smoothstep(0.12, 0.51, _lead.length()) - 0.025 * _tight
	elif _shot == "grua":
		fill = lerpf(lerpf(fill, 0.34, _opening), 0.94, travel)
	else:
		fill = minf(0.965, fill + 0.022 * travel)
	if lower_third:
		fill = minf(fill, .863)
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var distance := 0.0
	for f: Dictionary in _figs:
		for key: String in FRAME_RADII:
			var spot: Vector3 = f[key]
			if _crop > 0.0 and key.ends_with("_foot"):
				spot = spot.lerp(f.frame_hip, 0.52 * _crop)
			var p := spot - _cam_look
			var radius := float(FRAME_RADII[key]) * float(f.rig.height_k)
			var height := (absf(p.dot(up)) + radius) / fill
			var width := (absf(p.dot(right)) + radius) / (aspect * 0.91)
			distance = maxf(distance, p.dot(axis) + maxf(height, width) / tv)
	# Só abre o necessário para proteger a silhueta. A volta é bem
	# mais lenta, para que o zoom não pulse a cada jab.
	if cut or _live_distance <= 0.0:
		_live_distance = distance
		_tracking_zoom = distance
	else:
		# Distância mínima vem dos apoios e da guarda neste quadro.
		# Segurar parte da abertura por uma troca evita duas respirações
		# de zoom consecutivas durante a esquiva e o contragolpe.
		var focus := 1.0 - exp(-(7.8 if _shot == "grua" else 3.4)*delta)
		_tracking_zoom = maxf(distance,lerpf(_tracking_zoom,distance,focus))
		var ease := 1.0 - exp(-(5.6 if _shot == "grua" else 3.0)*delta)
		_live_distance = maxf(distance,lerpf(_live_distance,_tracking_zoom,ease))
	_cam_pos = _above_crowd(_cam_look + axis * _live_distance)


## A barra de cima deste painel passa na frente da dupla, vista daqui? Por cima da grade só se filma de bem alto.
static func _rail_crosses(eye: Vector3, from: Vector3, to: Vector3, panel: Vector3) -> bool:
	var out := panel.normalized()
	var way := to - from
	var facing := -way.normalized().dot(out)
	if facing <= 0.05:
		return false
	var near := (from.dot(out) - panel.length()) / facing
	if near <= 0.0 or near >= way.length():
		return false
	return eye.y - (eye.y - FENCE_H - 0.6) * way.length() / near > 0.2


static func _foot_strike(k: String) -> bool:
	return k.contains("chute") or k.contains("joelhada") or k.contains("rasteira")


## O balanço da câmera no ombro do operador, na beira da grade. Três ondas lentas que não se repetem juntas.
func _hand_sway() -> Vector3:
	if AppSettings.reduce_motion or _scene != "luta" or brain.in_replay() or brain._ended or not LIVE.has(_shot) or _on_mat():
		return Vector3.ZERO
	var k := _kit.sway(float((LIVE[_shot] as Dictionary).hand))
	return Vector3(sin(_t * 1.7) + 0.6 * sin(_t * 2.9 + 1.0), 0.8 * sin(_t * 2.1 + 0.4) + 0.5 * sin(_t * 3.7), 0.0) * 0.032 * k


## Replay do golpe: a primeira tomada é baixa, na beira da grade, com a dupla inteira; a segunda
## passa ao lado do ombro de quem bateu e fecha no rosto de quem recebeu, que a lente segue até a lona.
func _follow_replay(delta: float, cut: bool, aspect: float) -> void:
	var cue := brain.motion_cue()
	if brain._ended and brain._winner in [0, 1]:
		_struck = 1 - brain._winner
	elif String(cue.get("type", "")) in ["golpe", "kd"] and int(cue.get("side", -1)) in [0, 1]:
		_struck = 1 - int(cue.side)
	var tight := _archive_camera == 3 or _close_replay()
	var f: Dictionary = _figs[_struck]
	var h := float(f.rig.height_k)
	var drift := 0.0 if AppSettings.reduce_motion else smoothstep(0.0, 4.5, _shot_age)
	var yaw := float(f.rig.dir) * ((1.02 - 0.16 * drift) if tight else (0.46 + 0.14 * drift))
	if _archive_camera == 3:
		# No arquivo a troca de atacante não vira o eixo da câmera.
		# Acompanhar o contato pelo mesmo lado até o próximo corte.
		yaw = _across() - .65
	var pitch := deg_to_rad(4.0 if tight else 2.4)
	var head: Vector3 = f.frame_head
	var hip: Vector3 = f.frame_hip
	_cam.fov = 21.0 if tight else 27.0
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := axis.cross(right)
	var aim := head.lerp(hip, 0.30)
	if _archive_camera == 3:
		var z := String(brain._act.get("b", {}).get("z", "head"))
		if z == "body":
			aim = head.lerp(hip,.64)
		elif z == "legs":
			aim = hip * Vector3(1.,.60,1.)
	var dist := (4.7 - 0.5 * drift) * h / (2.0 * tv)
	if tight:
		# Deitado, o corpo ocupa a largura: a lente abre até caberem cabeça e quadril.
		dist = maxf(dist, (absf((head - hip).dot(right)) + 1.9 * h) / (tv * aspect * 1.7))
	else:
		aim = (_figs[0].frame_hip + _figs[1].frame_hip) * 0.5
		var top := maxf(float(_figs[0].frame_head.y), float(_figs[1].frame_head.y)) + 0.7 * h
		aim.y = top * 0.5
		dist = 0.0
		for g: Dictionary in _figs:
			for key: String in FRAME_RADII:
				var p: Vector3 = g[key] - aim
				var radius := float(FRAME_RADII[key]) * float(g.rig.height_k)
				dist = maxf(dist, p.dot(axis) + maxf((absf(p.dot(up)) + radius) / 0.93, (absf(p.dot(right)) + radius) / (aspect * 0.93)) / tv)
	# O operador chega um instante depois do corpo: a cabeça sai do centro no impacto e a lente busca.
	var ease := 1.0 if cut else 1.0 - exp(-(3.4 if tight else 5.0) * delta)
	_cam_look = _cam_look.lerp(aim, ease)
	_live_distance = dist if cut or _live_distance <= 0.0 else lerpf(_live_distance, dist, ease)
	_cam_pos = _cam_look + axis * _live_distance
	_cam_pos.y = maxf(_cam_pos.y, 0.7)
	_cam_pos = _above_crowd(_cam_pos)
	_replay_lane()


## Na reprise o ângulo manda: o árbitro que cairia entre a lente e a dupla fica fora do quadro.
func _replay_lane() -> void:
	if _ref_fig.is_empty() or not _ref_fig.root.visible or not _ref_fig.has("ground"):
		return
	var way := (_cam_look - _cam_pos) * Vector3(1, 0, 1)
	var to := ((_ref_fig.ground as Vector3) - _cam_pos) * Vector3(1, 0, 1)
	var deep := to.dot(way.normalized())
	var near := minf(way.length(), minf((_figs[0].frame_hip - _cam_pos).dot(way.normalized()), (_figs[1].frame_hip - _cam_pos).dot(way.normalized())))
	if deep < near - 1.0 and deep > -2.0 and absf(to.cross(way.normalized()).y) < 2.2 + maxf(0.0, deep) * tan(deg_to_rad(_cam.fov * 0.5)) * 1.8:
		_ref_fig.root.visible = false


func _close_replay() -> bool:
	var key := brain.replay_shot()
	return key in ["rosto", "solo"] or key.is_empty() and brain.replay_take() > 0


## Ângulos com nome da reprise. Os demais seguem no operador de sempre. Devolve se filmou.
func _named_replay(delta: float, cut: bool) -> bool:
	var key := brain.replay_shot()
	if key not in ["topo", "oposta"] or _figs.size() != 2 or not _figs[0].has("frame_head"):
		_named = ""
		return false
	cut = cut or _named != key
	_named = key
	if cut:
		_shot_age = 0.0
	var drift := 0.0 if AppSettings.reduce_motion else smoothstep(0.0, 4.5, _shot_age)
	var along: Vector3 = (_figs[0].frame_head + _figs[0].frame_hip - _figs[1].frame_head - _figs[1].frame_hip) * Vector3(1, 0, 1)
	if cut:
		# O eixo da dupla deita na largura do quadro e fica travado até o próximo corte.
		_named_yaw = atan2(-along.z, along.x) if along.length() > 0.4 else 0.0
		if absf(_named_yaw) > PI * 0.5:
			_named_yaw -= signf(_named_yaw) * PI
	var pitch := deg_to_rad(85.0) if key == "topo" else deg_to_rad(5.0)
	var yaw := _named_yaw + (0.16 * drift if key == "topo" else PI + 0.30 - 0.16 * drift)
	_cam.fov = 34.0 if key == "topo" else 27.0
	var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var up := axis.cross(right)
	var box := AABB(_figs[0].frame_head, Vector3.ZERO)
	for f: Dictionary in _figs:
		for part: String in FRAME_RADII:
			box = box.expand(f[part])
	var aim := box.get_center()
	var aspect := maxf(0.5, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))
	var tv := tan(deg_to_rad(_cam.fov * 0.5))
	var dist := 0.0
	for f: Dictionary in _figs:
		for part: String in FRAME_RADII:
			var p: Vector3 = f[part] - aim
			var radius := float(FRAME_RADII[part]) * float(f.rig.height_k)
			dist = maxf(dist, p.dot(axis) + maxf((absf(p.dot(up)) + radius) / 0.88, (absf(p.dot(right)) + radius) / (aspect * 0.88)) / tv)
	if key == "topo":
		# Os telões ficam acima disso. Mais perto que nove, a lente deforma o corpo.
		dist = clampf(dist, 9.0, 25.0)
	var ease := 1.0 if cut else 1.0 - exp(-4.0 * delta)
	_cam_look = _cam_look.lerp(aim, ease)
	_live_distance = dist if cut or _live_distance <= 0.0 else lerpf(_live_distance, dist, ease)
	_cam_pos = _cam_look + axis * _live_distance
	if key == "oposta":
		_cam_pos.y = maxf(_cam_pos.y, 0.7)
		_cam_pos = _above_crowd(_cam_pos)
	return true


var _last_take := -1
var _replay_cam := ReplayCamera.new()
var _named := ""
var _named_yaw := 0.0


## O que tapa a vista de uma cabeça no chão: [ponta, ponta, raio] de cada pedaço de corpo, em U.
const SCREENS := [[LooseBody.HIP, LooseBody.NECK, 0.62], [LooseBody.HP, LooseBody.KN, 0.40], [LooseBody.HP + 1, LooseBody.KN + 1, 0.40],
	[LooseBody.KN, LooseBody.AN, 0.28], [LooseBody.KN + 1, LooseBody.AN + 1, 0.28], [LooseBody.SH, LooseBody.EL, 0.26], [LooseBody.SH + 1, LooseBody.EL + 1, 0.26],
	[LooseBody.EL, LooseBody.WR, 0.22], [LooseBody.EL + 1, LooseBody.WR + 1, 0.22], [LooseBody.HEAD, LooseBody.HEAD, 0.50]]
## Quanto o plano gira para mostrar os rostos no chão (vale até o próximo corte) e o rumo da tomada anterior.
var _side := 0.0
var _last_yaw := 9.0


## No chão o diretor escolhe a câmera que mostra os dois rostos: nenhum corpo nem o árbitro na frente, a dupla
## de lado e o mais perto possível do plano pedido. Nunca passa para as costas do árbitro.
func _open_side(want: float, pitch: float) -> float:
	var best := want
	var top := -INF
	for n in 13:
		var yaw := -1.26 + 0.21 * n
		var axis := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
		var right := Vector3(cos(yaw), 0.0, -sin(yaw))
		var score := -0.22 * absf(yaw - want) - (0.4 if absf(yaw - _last_yaw) < 0.4 else 0.0)
		for i in 2:
			var f: Dictionary = _figs[i]
			var u: float = f.rig.height_k
			var own: PackedVector3Array = _free[i].points
			var head: Vector3 = f.frame_head
			score += 0.55 * (f.frame_face as Vector3).dot(axis) + 0.35 * absf((own[LooseBody.NECK] - own[LooseBody.HIP]).normalized().dot(right))
			var far := head + axis * 40.0
			for j in 2:
				var body: PackedVector3Array = _free[j].points
				for one: Array in SCREENS:
					if i == j and int(one[0]) == LooseBody.HEAD:
						continue
					var near := Geometry3D.get_closest_points_between_segments(head + axis * 0.5 * u, far, body[one[0]], body[one[1]] + Vector3.UP * 0.001)
					var gap := near[0].distance_to(near[1]) / u
					score -= 0.9 * (1.0 - smoothstep(float(one[2]) * 0.7, float(one[2]) + 0.45, gap)) * (1.0 if float(one[2]) > 0.3 else 0.45)
			if not _ref_fig.is_empty() and _ref_fig.root.visible and _ref_fig.has("ground"):
				var posts: Array[Vector3] = [_ref_fig.ground]
				if brain._ended and brain.ref_mark.is_finite():
					# Ele ainda vem correndo: vale onde vai trabalhar, e é melhor tê-lo atrás dos dois.
					posts = [Vector3(brain.ref_mark.x, 0.0, brain.ref_mark.y)]
					score += 0.5 * (head - posts[0]).normalized().dot(axis)
				for foot: Vector3 in posts:
					var man := Geometry3D.get_closest_points_between_segments(head, far, foot, foot + Vector3.UP * 7.0)
					score -= 2.0 * (1.0 - smoothstep(0.8, 1.7, man[0].distance_to(man[1])))
		if score > top:
			top = score
			best = yaw
	return best


## Os dois estão no chão em volume (ao vivo ou na fita do replay).
func _on_mat() -> bool:
	if _figs.size() != 2:
		return false
	for i in 2:
		var free: Dictionary = _free[i]
		if not (free.has("palms") and (free.palms as Vector3).z > 0.5 and _figs[i].has("frame_face")):
			return false
	return true


## O arquivo tem uma única linha do tempo. Uma troca de ângulo durante
## a pausa só recalcula a lente e a grade, sem avançar o rig nem os efeitos.
const REPLAY_SHOTS := ["", "lateral", "cima", "replay2"]
var _archive_camera := 0
## A câmera de quem controla o replay (`replay_deck.gd`): filma e devolve verdadeiro, ou deixa com a direção de TV.
var deck_lens := Callable()


func archive_camera(index: int) -> void:
	_archive_camera = posmod(index, REPLAY_SHOTS.size())
	_snap = true
	_shot_left = 0.
	if brain != null and brain.archive_clip and not is_processing() and _scene == "luta" and _figs.size() == 2 and _figs[0].has("frame_hip"):
		_aim(0.)


## Distância mínima até o ponto filmado, levando em conta o raio do
## rosto ou da luva, a profundidade e a reserva para as bordas da tela.
static func _safe_distance(point: Vector3, radius: float, axis: Vector3, right: Vector3, tv: float, aspect: float) -> float:
	var height := absf(point.dot(axis.cross(right))) + radius
	var width := (absf(point.dot(right)) + radius) / aspect
	return point.dot(axis) + maxf(height, width) / (tv * .89)


## A primeira câmera recebe os dois dos cantos. Quando as passadas
## terminam, uma tele baixa fica na linha dos olhares. O toque de luvas
## e a separação voltam para o plano de três. Nunca inverter o eixo.
func _instructions(delta: float, cut: bool, aspect: float) -> void:
	var p := brain._intro_p()
	var still := AppSettings.reduce_motion
	var t := 0.0 if still else smoothstep(.635, .813, p)
	var approaching := 1.0 - smoothstep(.44, .655, p)
	var a: Vector3 = _figs[0].frame_head
	var b: Vector3 = _figs[1].frame_head
	var h := maxf(float(_figs[0].rig.height_k), float(_figs[1].rig.height_k))
	var yaw := lerpf(-.11, .09, t) if _stare_cut else (.0 if still else .145 * approaching)
	var pitch := -.049 if _stare_cut else (.04 if still else lerpf(.03, .185, approaching))
	var forward := Vector3(sin(yaw)*cos(pitch), sin(pitch), cos(yaw)*cos(pitch))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var framing := 9.45 + 1.4 * approaching
	var aim := (a + b) * .5
	if _stare_cut:
		framing = lerpf(4.26, 3.58, t)
		aim.y = maxf(a.y, b.y) - framing * h * .144
	else:
		aim.y = lerpf(maxf(a.y,b.y) * .65, 4.18 * h, approaching)
	_cam.fov = 18.0 if _stare_cut else 29.0
	var tv := tan(deg_to_rad(_cam.fov * .5))
	var dist := framing * h / (2.0 * tv)
	# A margem de aproximação absorve a volta para a base no fim do gesto.
	for face: Vector3 in [a,b]:
		dist = maxf(dist, _safe_distance(face - aim, (.78 if _stare_cut else 1.26) * h, forward, right, tv, aspect))
	var k := 1.0 if cut else 1.0 - exp(-delta * 8.2)
	var target := _above_crowd(aim + forward * dist)
	_cam_pos = _cam_pos.lerp(target, k)
	_cam_look = _cam_look.lerp(aim, k)
	_live_distance = 0.0


func _direct(delta: float) -> void:
	var cut := _snap or _scene != _last_scene
	if _scene == "luta" and _last_scene != "luta" and not brain._ended and not brain.in_replay():
		# O round abre com a grua descendo sobre a jaula.
		_shot = "grua" if _kit.allow("grua") else String(_kit.tour[0])
		_shot_left = _kit.hold(float((LIVE[_shot] as Dictionary).hold))
		_opening = 0.0 if AppSettings.reduce_motion or brain.direct_side() >= 0 or _shot != "grua" else 1.0
	_last_scene = _scene
	_snap = false
	if _scene == "cena" or _tv.walks():
		_tv.lens(delta, cut)
		return
	if _scene == "assinatura":
		_shot_age = 0. if cut else _shot_age+delta
		_live_distance = 0.
		VictoryCast.lens(self,delta,cut)
		return
	if _scene == "entrada":
		var star: Dictionary = _subjects[0]
		var flag: WalkoutFlag = _flags.get(_walk_last)
		var own_flag := flag != null and flag.visible and String(brain._wk.cast[_walk_last].ent) == "bandeira"
		var plan := _aisle.shot(brain._wk.local_t(), 0.45 - float((star.joints.head as Vector2).y), _vp.size.x / maxf(1.0, _vp.size.y), own_flag)
		_shot_age = 0.0 if cut or plan[3] else _shot_age + delta
		var ease := 1.0 if cut or plan[3] else 1.0 - exp(-14.0 * delta)
		_cam_pos = _cam_pos.lerp(plan[0], ease)
		_cam_look = _cam_look.lerp(plan[1], ease)
		_cam.fov = plan[2]
		_live_distance = 0.0
		return
	if _scene == "chegada":
		var hero: Dictionary = _subjects[0]
		var view_plan := _entry.shot(brain._wk.arrive_t(), _walk_last, 0.45 - float((hero.joints.head as Vector2).y), _vp.size.x / maxf(1.0, _vp.size.y))
		_shot_age = 0.0 if cut or view_plan[3] else _shot_age + delta
		var glide := 1.0 if cut or view_plan[3] else 1.0 - exp(-9.0 * delta)
		_cam_pos = _cam_pos.lerp(view_plan[0], glide)
		_cam_look = _cam_look.lerp(view_plan[1], glide)
		_cam.fov = view_plan[2]
		_live_distance = 0.0
		return
	if _scene == "arena":
		# Câmera aérea atravessando a arena: plateia, telões e a jaula acesa no meio.
		var glide := smoothstep(0.0, ARENA_S, brain._bt)
		var turn := 0.62 - 0.16 * glide
		var reach := minf(_bowl.rig_half * 1.55, 62.0)
		_cam_pos = Vector3(sin(turn) * reach, 19.5 - 2.0 * glide, cos(turn) * reach) * ArenaBowl.HALL
		_cam_look = Vector3(0, 6.4, 0) * ArenaBowl.HALL
		_cam.fov = 44.0 + 14.0 * _tallness()
		_live_distance = 0.0
		_shot_age = 0.0 if cut else _shot_age + delta
		return
	# Boxe: durante a contagem a lente fica em quem caiu e na mão do juiz.
	var counted: bool = _scene == "luta" and _figs.size() == 2 and _figs[0].has("frame_head") and CountShot.on(brain)
	if counted != _counted:
		_counted = counted
		cut = true
	if counted:
		_shot_age = 0.0 if cut else _shot_age + delta
		CountShot.lens(self, delta, cut)
		return
	_tilt = 0.0
	if deck_lens.is_valid() and _scene == "luta" and deck_lens.call(delta, cut):
		_shot_age = 0.0 if cut else _shot_age + delta
		_replay_lane()
		return
	var rep := brain.on_tape()
	# Trocar de tomada é um corte mesmo quando o plano tem o mesmo nome.
	var take := brain.replay_take() if rep else -1
	if take != _last_take:
		cut = true
	_last_take = take
	var box := _bbox()
	# O detalhe da chave dura até a reação. Quando o árbitro entra, a
	# lente abre para a cabeça e as mãos dele. Há espaço para a legenda
	# acima do sinal. Uma câmera de arquivo escolhida pelo jogador prevalece.
	if _scene == "luta" and not rep and _archive_camera == 0 and brain._method == "FIN" \
			and brain._ref_rushes() and brain._end_t >= brain._ref_leaves() and _ref_fig.has("official_head") and _ref_fig.root.visible:
		var body: Transform3D = _ref_fig.root.transform
		box = box.expand(body * Vector3(_ref_fig.official_head) + Vector3.UP * 2.44)
		for wrist: String in ["na_hand", "fa_hand"]:
			if _ref_fig.has(wrist):
				var point: Vector3 = body * Vector3(_ref_fig[wrist])
				box = box.expand(point + Vector3.RIGHT * .47).expand(point - Vector3.RIGHT * .47)
	var want := _shot
	if _scene in ["azul","vermelho","vitoria","festa","medico","round","aceno","socorro"]:
		want = "fechado"
	elif _scene in ["locutor", "entrevista", "intervalo", "revista", "leitura", "instrucoes"]:
		want = "lateral"
	elif brain.archive_clip and _archive_camera > 0:
		want = REPLAY_SHOTS[_archive_camera]
	elif rep:
		want = "replay2" if _close_replay() else "replay1"
	elif brain._ended:
		want = "fechado"
	else:
		var kd: bool = String(brain._act.get("type", "")) == "kd"
		if kd and not _last_kd and _kit.allow("fechado"):
			want = "fechado"
			_shot_left = 3.0
		_last_kd = kd
		_shot_left -= delta
		_tied_for = _tied_for + delta if String(brain.st.get("pos", "")) == "clinch" else 0.0
		# Entre um golpe e o próximo da mesma troca não se corta.
		var lull: bool = brain._act.is_empty() or float(brain._act.get("p", 0)) > 0.94
		if String(brain.st.get("pos", "solto")) != "chao" and _shot_left > -4.0:
			lull = lull and brain._queue.is_empty()
		# A queda inteira e a chegada na lona ficam no plano de lado. A câmera de cima entra depois.
		var falling := String(brain._act.get("type", "")) in ["queda", "puxa_guarda", "mat_return"] and float(brain._act.get("p", 1.0)) < 0.98
		_down_for = 0.0 if falling or String(brain.st.get("pos", "solto")) != "chao" else _down_for + delta
		var ground := String(brain.st.get("pos", "solto")) == "chao" and (_down_for > DOWN_HOLD or _last_ground)
		if ground and not _last_ground and not kd and box.size.y < 7.0:
			want = _kit.mat("fechado" if _floor._walled else "aberto")
			_shot_left = 3.55
		elif (_shot_left <= 0.0 and lull) or (_shot == "cima" and not ground) or _shot.begins_with("replay"):
			want = _pick_shot()
			_shot_left = _kit.hold(4.5 + float(_shot_n % 3) * 1.5)
			if LIVE.has(want) and String(brain.st.get("pos", "solto")) != "chao":
				_shot_left = _kit.hold(float((LIVE[want] as Dictionary).hold) * (0.86 + 0.14 * float(_shot_n % 3)))
		_last_ground = ground and box.size.y < 7.0
		if _figs.size() == 2 and _figs[0].has("frame_face") and not brain.boxing and not kd and not ground \
				and brain.direct_side() < 0 and not AppSettings.reduce_motion and brain._rt > 4.0 and (_kit.allow("rosto") or plan_lock != ""):
			var face_shot := _face_cut(delta, lull) if plan_lock == "" else plan_lock
			if face_shot != "":
				want = face_shot
			if _snap:
				_snap = false
				cut = true
		# Finalização encaixada: a lente desce para a beira da lona e fica no aperto.
		var squeeze: bool = String(brain._act.get("type", "")) == "aperta" or String(brain._act.get("type", "")) == "fin" and bool(brain._sub.get("lock", false)) and float(brain._act.get("p", 0.0)) > 0.7
		if squeeze and _last_ground and _shot != "aperto":
			want = "aperto"
			_shot_left = 3.0
		if brain.direct_side() >= 0 or rehearse == "j":
			# Trocar a câmera apenas após a queda, mantendo pés e
			# cabeça sempre à vista enquanto a pessoa controla.
			want = _kit.mat("cima") if _last_ground else "aberto"
	if want != _shot:
		_shot = want
		cut = true
		if want != "grua":
			_opening = 0.0
	var stare := _scene == "instrucoes" and not AppSettings.reduce_motion and brain._intro_p() >= .635 and brain._intro_p() < .813
	if _stare_cut != stare:
		cut = true
		_stare_cut = stare
	_shot_age = 0.0 if cut else _shot_age + delta
	if _scene == "instrucoes":
		_instructions(delta, cut, maxf(.36, float(_vp.size.x) / maxf(1.0, _vp.size.y)))
		return
	if rep and _archive_camera == 0 and _scene == "luta":
		var shape := maxf(0.5, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))
		var official: Variant = _ref_fig.ground if not _ref_fig.is_empty() and _ref_fig.root.visible and _ref_fig.has("ground") else null
		if _replay_cam.aim(_figs, brain, cut or _shot_age <= 0.0, delta, shape, official):
			_named = ""
			_cam.fov = _replay_cam.fov
			_cam_look = _replay_cam.look
			_cam_pos = _above_crowd(_replay_cam.pos)
			_live_distance = _cam_pos.distance_to(_cam_look)
			_replay_lane()
			return
		if _named_replay(delta, cut):
			_replay_lane()
			return
	if ((rep and _archive_camera == 0) or _archive_camera == 3) and _scene == "luta" and _figs.size() == 2 and String(brain.st.get("pos", "solto")) == "solto" and _figs[0].has("frame_head"):
		_follow_replay(delta, cut, maxf(0.5, float(_vp.size.x) / maxf(1.0, float(_vp.size.y))))
		return
	var sp: Dictionary = SHOTS[_shot]
	# O detalhe do replay no chão fecha nas duas cabeças e nos quadris, de um ponto mais alto.
	var detail := _shot == "replay2" and _scene == "luta" and _on_mat()
	if detail:
		box = AABB(_figs[0].frame_head, Vector3.ZERO).expand(_figs[1].frame_head).expand(_figs[0].frame_hip).expand(_figs[1].frame_hip).grow(0.8)
	var c := box.get_center()
	var yaw := float(sp["yaw"])
	if _shot == "aberto":
		yaw += brain._azimuth
	elif _shot == "replay2":
		yaw += minf(_shot_age,3.5) * 0.055
	if _scene == "luta" and not rep and not brain._ended and _shot != "cima":
		# O operador acompanha a roda da luta em volta da grade, então os dois rostos aparecem.
		yaw += 0.26 * sin(_t * 0.19) + 0.14 * sin(_t * 0.083 + 1.3)
	var tilt := 27.0 if detail else float(sp.get("mat", sp.pitch)) if _scene == "luta" and _on_mat() else float(sp.pitch)
	if cut:
		_side = 0.0
		if _scene == "luta" and (_shot != "cima" or brain.direct_side() < 0) and _on_mat():
			_side = _open_side(yaw, deg_to_rad(tilt)) - yaw
			_last_yaw = yaw + _side
	yaw += _side
	if AppSettings.reduce_motion:
		yaw = 0.0
	var pitch := deg_to_rad(tilt)
	# O locutor, a entrada e o anúncio de cada canto têm planos separados.
	# Afastar na passagem do nome para a ficha mostra a arena antes do toque.
	var portrait := _scene in ["azul","vermelho","locutor","vitoria","festa"]
	var corner_intro := _scene in ["azul", "vermelho"]
	var narrow := maxf(0.0, 1.0 - smoothstep(.62, 1.25, float(_vp.size.x) / maxf(1.0, _vp.size.y)))
	var framed_height := 0.0
	if portrait:
		var star: Dictionary = _subjects[0]
		var r: Rig2D = star.rig
		var hp := _v(star.joints.head,float(star.depth)+float(r.pose.get("zz",0.0))+float(r.pose.get("orbit",0.0)))
		var movement := 0.0 if AppSettings.reduce_motion else smoothstep(0.2,3.4,_shot_age)
		if _scene == "locutor":
			# A câmera acompanha a subida da voz e abre para o braço
			# da papeleta. A boca fica livre da espuma no contracampo.
			var phase := brain._loc_t
			var high := smoothstep(1.45,2.18,phase)
			yaw = lerpf(1.36,1.92,smoothstep(0.0,3.78,phase))
			framed_height = (4.95 + 1.45*high) * r.height_k
		elif _scene == "vitoria":
			# Filmar do lado do campeão evita que o ombro do adversário
			# esconda a entrega do cinturão e deixa a luva no quadro.
			# Já na fila o nó pai gira o atleta de frente. Seguir a cabeça
			# local aqui deixaria o olhar do lado errado da lente.
			hp = star.root.transform * Vector3(star.frame_head)
			var release := 0.0 if AppSettings.reduce_motion else smoothstep(4.17, 5.95, brain._ann)
			yaw = r.dir * lerpf(-.27, .13, release)
			framed_height = (8.62 - .69*release if brain._ann_belt else 7.72 - 2.18*release) * r.height_k
		elif _scene == "festa":
			# Da beira da grade, na frente dele: corpo inteiro na corrida, fechando quando ele para.
			yaw = r.dir * (1.12 - 0.16 * movement)
			framed_height = (11.2 - 2.4 * movement) * r.height_k
		else:
			# Após a revista, voltar pela lente longa no momento em
			# que o locutor chama o nome. O eixo segue a cabeça da
			# malha, inclusive durante os pulos e a sombra no canto.
			var called := fposmod(brain._intro_p(), 0.22) / 0.22
			var push := 0.0 if AppSettings.reduce_motion else smoothstep(.52, .94, called)
			yaw = r.dir * (0.86 + 0.19*push)
			framed_height = (5.76 + .76*narrow - (1.81 - .56*narrow)*push) * r.height_k
			hp = star.frame_head
		pitch = 0.012
		var headroom := 0.105 if _scene == "vitoria" else 0.207
		if _scene == "locutor":
			headroom = 0.201 - 0.11*smoothstep(1.38,2.1,brain._loc_t)
		if _scene == "festa":
			headroom = 0.12
		if _scene == "vitoria" and brain._ann_belt:
			headroom = 0.152
		c = hp + Vector3(0.12*r.dir,-framed_height*headroom,0.0)
		if _scene == "vitoria":
			var inner := Vector3(cos(yaw), 0, -sin(yaw)) * r.dir
			c += inner * (1.0 - smoothstep(4.3, 5.1, brain._ann)) * .42
			pitch = -.065
		if corner_intro:
			# Espaço no sentido do olhar, reservado em coordenadas
			# da tela. A coluna do canto não corta a orelha de perfil.
			var across := Vector3(cos(yaw), 0., -sin(yaw))
			c = hp + across * r.dir * framed_height * lerpf(.104, .022, narrow)
			c.y -= framed_height * .182
			pitch = -.032
	elif _scene == "round":
		# A placa acompanha o eixo das palmas. A câmera respeita o topo
		# real do objeto e abre espaço para os pés sem afastar o elenco.
		var show := float(brain.girl.pose.get("show_front",0.0))
		yaw = 0.0 if AppSettings.reduce_motion else brain._girl_side()*lerpf(-0.33,0.048,show)
		pitch = lerpf(0.035,-0.004,show)
		box = box.expand(_board.position + Vector3.UP * 1.01)
		c = box.get_center()
	elif _scene == "aceno":
		# Da cintura para cima, na altura dos olhos dela, enquanto a mão acena.
		var star: Dictionary = _subjects[0]
		yaw = brain._girl_side() * -0.10
		pitch = 0.0
		framed_height = 4.7 * float(star.rig.height_k)
		c = _v(star.joints.head, float(star.depth)) - Vector3.UP * framed_height * 0.235
	elif _scene == "revista":
		yaw = 0.0
		pitch = .024
		framed_height = maxf(6.9, box.size.x * 1.2 / maxf(.4, _vp.size.x/float(_vp.size.y)))
		c.y = box.end.y - framed_height * .39
	elif _scene == "leitura":
		yaw = signf(brain._ann_c + 0.01) * 0.12
		pitch = 0.015
		c.y += 0.5
	elif _scene == "socorro":
		# De joelhos na lona, na altura do médico, chegando devagar.
		var near_in := 0.0 if AppSettings.reduce_motion else smoothstep(0.0, 2.6, _shot_age)
		yaw = brain.doctor.dir * lerpf(0.70, 0.52, near_in)
		pitch = 0.17
		framed_height = maxf(lerpf(6.6, 5.7, near_in), box.size.x * 0.62)
		c = box.get_center()
		c.y = framed_height * 0.36
	elif _scene in ["entrevista","medico"]:
		framed_height = maxf(6.2,box.size.x*0.8)
		c.y = box.end.y - framed_height*0.4
	elif not AppSettings.reduce_motion:
		yaw += sin(_shot_age * 0.34) * 0.053
	var pad := maxf(float(sp["pad"]), 1.16)
	var aspect := maxf(0.5, float(_vp.size.x) / maxf(1.0, float(_vp.size.y)))
	var live := _scene == "luta" and not brain.boxing and not rep and not brain._ended
	if live and _shot == "rosto" and _face_of >= 0 and not _last_ground:
		_follow_face(delta, cut, aspect)
		return
	# "aperto" é só do chão: com os dois já se levantando ele não tem ângulo de luta em pé.
	if live and _shot != "cima" and LIVE.has(_shot) and not _last_ground and box.size.y > 5.5:
		_follow_pair(delta, cut or _live_distance <= 0.0, aspect)
		return
	# A dupla caiu: a câmera segue do ângulo em que já estava, sem girar em volta dela.
	if _live_distance > 0.0 and live and _shot != "cima" and not cut:
		_side += _live_yaw - yaw
		yaw = _live_yaw
	# No retorno à lente aberta, preserve a escala aparente antes de
	# interpolar a posição. Assim o início da queda não salta de zoom.
	if _live_distance > 0.0:
		var ratio := tan(deg_to_rad(_cam.fov * 0.5)) / tan(deg_to_rad(16.0))
		_cam_pos = _cam_look.lerp(_cam_pos, ratio)
	_cam.fov = 20.0 if corner_intro else (23.0 if _scene == "vitoria" else 32.0)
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
		if _scene == "vitoria":
			var champ: Dictionary = _subjects[0]
			for key: String in ["na_glove", "fa_glove"]:
				var fist: Vector3 = champ.root.transform * Vector3(champ[key])
				# Já na subida do braço: esperar a luva passar do peito deixava a câmera atrasada e ela saía pela lateral.
				if fist.y > c.y - 1.6 * float(champ.rig.height_k):
					dist = maxf(dist, _safe_distance(fist - c, .55 * float(champ.rig.height_k), dirv, right, tv, aspect))
	elif _scene == "round":
		dist *= 1.0 + 0.11 * (1.0-smoothstep(0.2,1.58,_shot_age))
	elif brain._score_visible() and brain._low_bug():
		# A dupla fica acima do relógio, mesmo no chão.
		c.y -= minf(0.54,box.size.y * 0.041)
		dist *= 1.025
		if _shot == "cima":
			# Visto de cima quem sobe na tela é o fundo da lona, e não a altura.
			c += Vector3(sin(yaw), 0.0, cos(yaw)) * hh * 0.17
			dist *= 1.06
	dist = clampf(dist, 5.5, 52.0)
	var tgt := c + dirv * dist
	tgt.y = maxf(tgt.y, 0.8)
	tgt = _above_crowd(tgt)
	# Na queda o operador corre junto; com a mão pesada os dois saíam pelo lado do quadro.
	var rush: bool = live and String(brain._act.get("type", "")) in ["queda", "mat_return", "puxa_guarda", "kd"]
	var pace := 13.0 if rush else 6.2
	if _scene == "vitoria":
		# O vencedor ainda anda para o lugar quando o plano abre: quanto mais ele se afasta da mira, mais depressa ela vai
		# atrás, senão a luva saía pela lateral. Com o braço subindo, abrir o quadro também não pode atrasar.
		pace = lerpf(pace, 20.0, smoothstep(0.2, 0.8, c.distance_to(_cam_look)))
		if _cam_pos.distance_to(_cam_look) < dist:
			pace = maxf(pace, 20.0)
	var k := 1.0 if cut else 1.0 - exp(-pace * delta)
	_cam_pos = _cam_pos.lerp(tgt, k)
	_cam_look = _cam_look.lerp(c, k)


# --- Quadro --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if brain == null or _figs.is_empty() or not is_visible_in_tree():
		return
	if (_quality.mobile or get_window().has_focus()) and _quality.sample(delta, _target_fps):
		_resize_surface()
	tune.follow()
	_t += delta
	_dt = delta
	_film_dt = _film_step()
	_fans.set_shader_parameter(&"reaction", brain.audience_cue())
	if _people != null:
		_people.follow()
	_press.set_shader_parameter(&"reaction", brain.audience_cue())
	_fans.set_shader_parameter(&"boo", _booing(delta))
	for m in _bowl_mats:
		m.set_shader_parameter(&"boo", _boo)
	# Lente longa e plano fechado tiram a torcida de foco; no plano aberto ela volta a ficar nítida.
	var reach := _cam_pos.distance_to(_cam_look)
	_bowl.tick(_t, brain.audience_cue(), 1.0 + 3.4 * smoothstep(34.0, 14.0, reach) if AppSettings.cinema else 1.0)
	if _tv.on != "" and not brain.replay.is_empty() and not brain.on_tape():
		# A vinheta está entrando: a cena que estava no ar fica como estava até ela cobrir a tela. Antes a imagem voltava
		# um instante para o plano aberto, com o árbitro noutro lugar.
		_hud.queue_redraw()
		return
	_turn_venue()
	_stage_cast()
	_show_lights.step(self, delta)
	cues.step(delta)
	for board in _screens:
		board.update_feed(brain.bug, _scene == "luta" and not brain._ended, brain.in_replay())
	_aim(delta)
	comb_distance()
	_jumbo.frame(_cam_pos / ArenaBowl.HALL, _scene == "entrada")
	_effects.frame(brain._fx, brain.stains, _film_dt)
	if LabTuning.on:
		LabTuning.frame(self)
	if BodyScope.wanted() and _figs.size() == 2:
		if _scope == null:
			_scope = BodyScope.new()
			_vp.add_child(_scope)
			_scope.setup(self)
		_scope.visible = _scene == "luta"
		if _scope.visible:
			_scope.frame(delta)
	_hud.queue_redraw()


## Quanto tempo de luta passou neste quadro, para o que tem física própria (cabelo, barba, suor). Na reprise lenta ele
## anda devagar junto com a imagem, para no quadro congelado e é negativo no corte.
var _film_dt := 0.0
var _film_at := -1.0


func _film_step() -> float:
	if not brain.in_replay():
		var back := _film_at >= 0.0
		_film_at = -1.0
		return -1.0 if back or _snap else _dt * clampf(brain.time_scale, 0.1, 3.0)
	var at := float((brain.replay.win[int(brain.replay.get("take", 0))] as Array)[0]) + float(brain.replay.t)
	var gone := at - _film_at
	var cut := _film_at < 0.0 or absf(gone) > 0.25
	_film_at = at
	return -1.0 if cut else absf(gone)


## Cabelo e barba com fios de verdade: de longe desenha-se só uma parte deles, mais grossos.
func comb_distance() -> void:
	var zoom := float(_vp.size.y) * 0.5 / tan(deg_to_rad(_cam.fov * 0.5))
	for f: Dictionary in _figs:
		var body := f.body as Human3D
		if body != null and body.strands != null:
			var away := maxf(1.0, _cam.global_position.distance_to(body.skel.global_transform * body.head_at()))
			body.strands.reach(2.4 * body.unit * zoom / away)


## O octógono gira embaixo da dupla (`FightStage2D.mat_turn`): arena, lona e grade num nó só. O que está pisado vai junto.
var _mat_was := Vector2.ZERO
var _mat_cuts := 0
## Quanto a câmera ainda deve ao giro da dupla, em radianos.
var _mat_lag := 0.0


func _turn_venue() -> void:
	if brain._ended and brain.mat_turn != Vector2.ZERO and (brain.in_replay() or brain._end_t > 2.2 and _shot_age <= 0.0):
		# Luta encerrada: no primeiro corte a cena volta ao eixo do portão, dos cantos e dos painéis onde se comemora.
		brain.mat_home()
	var now := brain.venue_turn()
	if now == _mat_was:
		return
	var was := _mat_was
	_mat_was = now
	_venue.transform = Transform3D(Basis(Vector3.UP, -now.x), Vector3(0, 0, -now.y))
	var cut := _mat_cuts != brain.mat_cuts
	_mat_cuts = brain.mat_cuts
	if brain.in_replay() or cut or absf(angle_difference(was.x, now.x)) > 0.2:
		return
	_mat_lag += angle_difference(was.x, now.x)
	_capture.follow_mat(was, now)
	for walk in _corner:
		walk.follow_mat(was, now)
	for feet in _tie._steps:
		feet.follow_mat(was, now)
	_blow.follow_mat(was, now)
	_fist.follow_mat(was, now)
	_reel.follow_mat(was, now)
	_base.follow_mat(was, now)
	_joints.follow_mat(was, now)
	for f: Dictionary in _figs:
		for n in 2:
			# As duas últimas poses da tela também: é delas que o próximo golpe e a próxima emenda partem.
			if (f.get("spots", []) as Array).size() == 3:
				var list: PackedVector3Array = (f.spots[n] as PackedVector3Array).duplicate()
				for k in list.size():
					list[k] = FightStage2D.on_mat(list[k], was, now)
				f.spots[n] = list
		for pin: Variant in (f.get("steady", {}) as Dictionary).get("pins", []):
			pin.follow_mat(was, now)
	if _ref_steps._set:
		_ref_steps._body = FightStage2D.on_mat(_ref_steps._body, was, now)
		for n in 2:
			_ref_steps.spot[n] = FightStage2D.on_mat(_ref_steps.spot[n], was, now)
			_ref_steps._from[n] = FightStage2D.on_mat(_ref_steps._from[n], was, now)
			_ref_steps.yaw[n] = float(_ref_steps.yaw[n]) + angle_difference(now.x, was.x)
			_ref_steps._yaw_from[n] = float(_ref_steps._yaw_from[n]) + angle_difference(now.x, was.x)


## Um ponto da cena no octógono de verdade.
func on_canvas(at: Vector3) -> Vector3:
	return _venue.transform.affine_inverse() * at


## Vaia: na punição do árbitro e quando os dois passam tempo demais sem golpe nem queda. É só imagem.
var _boo := 0.0
var _idle_for := 0.0
const BOO_AFTER := 13.0


func _booing(delta: float) -> float:
	var busy := String(brain._act.get("type", "")) in ["golpe", "queda", "kd", "mat_return", "fin", "aperta"]
	var live := _scene == "luta" and not brain.in_replay() and not brain._ended
	_idle_for = 0.0 if busy or not live else _idle_for + delta
	var want := 0.0
	if live and brain._rt < brain.boo_until:
		want = 0.62
	elif live and (_idle_for > BOO_AFTER or brain.mood.boos > 0):
		want = 0.28
	_boo = 0.0 if AppSettings.reduce_motion else move_toward(_boo, want, delta * 0.8)
	return _boo


func play_motion(on: bool) -> void:
	set_process(on)
	if not on:
		_clear_exposure()


func _clear_exposure() -> void:
	_shutter.clear()
	if _exposed:
		_lens.set_shader_parameter(&"exposure",Vector3.ZERO)
		_exposed = false


func _expose(delta: float) -> void:
	var act := brain._act
	var side := int(act.get("side",-1))
	if _scene != "luta" or _shot_age <= 0. or brain.in_replay() or AppSettings.reduce_motion or side not in [0,1] or act.get("type","") != "golpe":
		_clear_exposure()
		return
	var fig: Dictionary = _figs[side]
	var strike := String(act.get("b",{}).get("k",""))
	_shutter.sample(side,float(act.p),FightStage2D._contact_time(strike),
		fig.get("shutter_pose",PackedVector3Array()),fig.root.transform,fig.rig.height_k,delta)
	var moving := _shutter.displacement.length_squared() > .00008
	if moving or _exposed:
		_lens.set_shader_parameter(&"exposure",_shutter.displacement * tune.trail if moving else Vector3.ZERO)
	if moving:
		_lens.set_shader_parameter(&"tip", _shutter.tip)
		_lens.set_shader_parameter(&"hinge", _shutter.hinge)
	_exposed = moving


## Automático: limpa enquanto a pessoa controla o lutador; de transmissão ao assistir, na reprise e no evento.
func _wants_air() -> bool:
	match AppSettings.fight_image:
		AppSettings.FightImage.CLEAN:
			return false
		AppSettings.FightImage.BROADCAST:
			return true
	return brain.direct_side() < 0 or _scene != "luta" or brain.in_replay() or brain._ended


## Lente, sensor e diafragma. A lona clara vista de cima fecha a íris; a entrada escura abre. Num corte a
## câmera nova já entra quase pronta, e dentro do plano o ajuste leva cerca de meio segundo.
func _develop(delta: float) -> void:
	_filter(delta)
	if not AppSettings.cinema:
		return
	var cut := _shot_age <= 0.0
	var goal := 1.0 if _wants_air() else 0.0
	var air := goal if _air < 0.0 or cut else move_toward(_air, goal, delta * 2.4)
	if not is_equal_approx(air, _air):
		_air = air
		if _grade != null:
			_grade.set_shader_parameter(&"air", air)
		if _lens != null:
			_lens.set_shader_parameter(&"aperture", tune.aperture(air))
		if _env.glow_enabled:
			_env.glow_intensity = tune.glow(air)
	var down := clampf((_cam_pos.y - _cam_look.y) / maxf(1.0, _cam_pos.distance_to(_cam_look)), 0.0, 1.0)
	if _grade != null:
		_color.step(_grade, _scene, brain.on_tape(), down, cut, delta)
	var want := lerpf(1.0, 0.915, smoothstep(0.22, 0.85, down))
	if _scene == "entrada":
		want = 1.0
	elif _scene == "arena":
		want = 1.16
	_iris = lerpf(_iris, want, 0.85 if cut else 1.0 - exp(-3.2 * delta))
	_env.tonemap_exposure = _iris


## Fundo da faixa nítida, em U, a partir do ponto de mira da câmera.
## A luva e a cabeça mais distantes precisam continuar em foco mesmo
## no contracampo. Uma mudança de direção não deve fazer a lente pulsar.
var _focus_room := 0.0


static func focus_room(figs: Array, look: Vector3, forward: Vector3) -> float:
	var room := 0.0
	for f: Dictionary in figs:
		for key: String in FRAME_RADII:
			if not f.has(key):
				continue
			var edge := (Vector3(f[key]) - look).dot(forward) + float(FRAME_RADII[key]) * float(f.rig.height_k)
			room = maxf(room, edge)
	return room


func _pull_focus(delta: float) -> void:
	var pair := _scene == "luta" and _shot not in ["rosto", "grua"] and not brain._ended
	var forward := -_cam.basis.z
	var room := focus_room(_figs, _cam_look, forward) if pair else 0.0
	# Abrir no mesmo instante para proteger o alvo. Fechar aos poucos
	# depois da esquiva. Cortes e saltos de reprise não herdam o plano.
	if _shot_age <= 0.0 or not pair or brain.in_replay() or AppSettings.reduce_motion:
		_focus_room = room
	else:
		_focus_room = maxf(room, lerpf(_focus_room, room, 1.0 - exp(-delta * 4.6)))
	_lens.set_shader_parameter(&"focus_point", _cam_look)
	_lens.set_shader_parameter(&"focus_room", _focus_room)


## Qual ajuste da câmera da Oficina vale agora: jogando, assistindo, no chão ou nenhum.
func _kit_part() -> String:
	if _scene != "luta" or brain._ended or brain.in_replay():
		return ""
	return "c" if _last_ground else ("j" if brain.direct_side() >= 0 or rehearse == "j" else "t")


func _aim(delta: float) -> void:
	_kit.refresh(_sheet())
	_kit.give_back(_cam)
	_direct(delta)
	_develop(delta)
	if _lens != null:
		_expose(delta)
	# A mola de impacto do palco já traz o sentido do golpe. Um operador
	# absorve o primeiro recuo e estabiliza a câmera na volta à guarda.
	var shake := Vector3.ZERO
	if not AppSettings.reduce_motion and not brain.in_replay():
		var kick := brain._kick
		shake = Vector3(kick*.43, -.091*brain._punch, .037*absf(kick))
		shake += Vector3(sin(_t*33.),cos(_t*27.),0.) * brain._shake * .072
		shake *= tune.shake * _kit.shake()
	var sway := _hand_sway()
	# O operador não gira colado na dupla: o giro aparece primeiro neles, e a câmera vai atrás.
	var most := 0.0 if AppSettings.reduce_motion or brain.in_replay() or _scene != "luta" or brain._ended else (0.16 if brain.direct_side() >= 0 else 0.30)
	_mat_lag = 0.0 if _shot_age <= 0.0 else clampf(_mat_lag * exp(-1.1 * delta), -most, most)
	var eye := _cam_look + (_cam_pos - _cam_look).rotated(Vector3.UP, -_mat_lag)
	var part := _kit_part()
	var framed := _kit.shape(_cam, eye, _cam_look, part, _shot_age <= 0.0, delta, brain._punch)
	var high := _cam_pos.y
	if framed[0] != eye:
		eye = _above_crowd(framed[0])
		high = eye.y
	_cam.look_at_from_position(eye + shake + sway, Vector3(framed[1]) + shake * 0.5 + sway * 2.0)
	_kit.tip(_cam, part)
	if _tilt != 0.0:
		_cam.rotate_object_local(Vector3.BACK, _tilt)
	if _lens != null:
		_pull_focus(delta)
	var cflat := on_canvas(Vector3(eye.x, 0, eye.z))
	var lflat := on_canvas(Vector3(_cam_look.x, 0, _cam_look.z))
	var outside := cflat.length() > _oct * 0.8 and not _tv.keeps_fence()
	# Quem está encostado na tela é filmado através dela. Sem o arame, o corpo parecia apoiado no ar.
	var pressed := not brain.ring and brain.replay.is_empty() and bool(brain.st.get("cage", false)) and String(brain.st.get("pos", "")) in ["clinch", "chao"] and not brain._ended
	# Com o celular em pé a câmera recua tanto para caber os dois que passa da altura da grade sem sair de trás dela.
	var chasing := _scene == "luta" and not brain.ring and (LIVE.has(_shot) and _shot != "grua" or deck_lens.is_valid())
	for fs: Array in _fence:
		var ctr: Vector3 = fs[1]
		# Teste no plano da própria grade evita mostrar a coluna em primeiro
		# plano quando a luta encosta numa lateral ou no canto do ringue.
		var hide := outside and (fs.size() < 3 or lflat.length() < _oct) and cflat.dot(ctr.normalized()) > _oct * 0.79 and ctr.dot(cflat-lflat) > 0.0 \
			and (high < FENCE_H + 6.0 or chasing and _rail_crosses(eye, cflat, lflat, ctr))
		# Só o arame fica. O poste e o acolchoado saem da frente da lente.
		var mesh_stays := hide and pressed and (fs[0][0] as MeshInstance3D).mesh is QuadMesh and lflat.dot(ctr.normalized()) > _oct - 6.0
		for m: Node3D in fs[0]:
			var gone: bool = hide and not (mesh_stays and m == fs[0][0])
			if m.visible == gone:
				m.visible = not gone
		if not _gateway.is_empty() and is_same(fs[0], _gateway.wall):
			gate_hidden = hide
	if _entry != null:
		_entry.after_fence()
