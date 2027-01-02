class_name WalkSet3D
extends Node3D
## Entrada no palco 3D: portal com telões, corredor de público até a grade, fumaça, refletor que
## segue o atleta e uma câmera com cortes de transmissão. Fica no mesmo mundo do octógono, então a
## jaula aparece no fim do corredor. As passadas e os gestos continuam vindo de `Walkout`.

## Meia largura do piso e do vão que ele abre na arquibancada, até a verga do túnel.
const LANE := 5.2
const GAP := 14.6
const LINTEL := 14.4
## Tamanho da plateia na régua dos corpos, a do corredor: de 1,62 a 1,85 m.
const PEOPLE := Vector2(0.90, 1.03)
const CUTS := [0.0, 2.3, 4.5, 6.6, 8.45]
## Quanto do resto do corredor já passou em cada corte: a transmissão pula de câmera, ele não corre.
const JUMP := [0.0, 0.0, 0.45, 1.0, 1.0]

const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
var view: FightView3D
var level := 0
var begin := -46.0
var portal := -42.0
## Onde ele para: a marca antes da escada, onde o cortador e o árbitro fazem a revista.
var arrive := -35.0
var ground := -5.6
var _skip := 0.0
var _side := -1
var _track := ShaderMaterial.new()
var _fire: MultiMeshInstance3D
var _flare: StandardMaterial3D
var _screen: SubViewport
var _face: Control
var _title: Label
var _under: Label
var _flag: FlagView
var _wash: ColorRect
var _led: ShaderMaterial
var _ribbon: ShaderMaterial
var _strips: StandardMaterial3D
var _door: StandardMaterial3D
var _spot: SpotLight3D
var _back: OmniLight3D
var _fill: OmniLight3D
var _fans := ShaderMaterial.new()
var _people: CrowdPeople
var _flashes: ShaderMaterial
# Instâncias por válvula. A mesma qualidade usa o mesmo orçamento
# nos dois renderizadores, sem depender de memória ou sistema operacional.
const VAPOR_PACKETS := [0, 0, 26, 42]
const SPARKS := [0, 146, 320, 448]
var _vapor: MultiMeshInstance3D
var _jets: ShaderMaterial
var _mist: ShaderMaterial
var _jet_nodes: Array[MeshInstance3D] = []
var _beams: Array[MeshInstance3D] = []
var _beam_mat: ShaderMaterial
var _edges: Array[MeshInstance3D] = []
var _edge_mat: ShaderMaterial
var _volume := false
var _stairs: ShaderMaterial
var _words: Array[Label3D] = []
var _cut := -1
var _jog := false
var _x := 0.0
## Força dos fachos na névoa: a câmera dentro deles pede menos.
var haze := 1.0
## A cor do corredor de quem entra: a do canto, ou a que ele escolheu.
var _tint := Color.WHITE


func setup(host: FightView3D, pace: float) -> void:
	view = host
	level = host._quality.level
	ground = host._bowl.ground
	position.y = ground
	arrive = -(host._bowl.apothem + host._bowl.walkway + 17.0)
	var walked := pace * Walkout.stride_time(Walkout.WALK_S)
	# O túnel sai por baixo da arquibancada. Em casa pequena ele recua para caber a caminhada.
	portal = minf(-(host._bowl.floor_a - 5.0) * ArenaBowl.HALL, arrive - walked + 3.6)
	begin = portal - 3.6
	_skip = arrive - walked - begin
	_build_screen()
	_build_lane()
	_build_portal()
	_build_people()
	_build_lights()


func _led_material(cells: Vector2, gain: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/led_3d.gdshader")
	m.set_shader_parameter("cells", cells)
	m.set_shader_parameter("gain", gain)
	return m


func _put(mesh: Mesh, mat: Material, at: Vector3, turn := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation.y = turn
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## O que passa nos telões do portal: retrato, nome, país e a cor do canto.
func _build_screen() -> void:
	_screen = SubViewport.new()
	_screen.size = Vector2i(512, 640) if level > 0 else Vector2i(256, 320)
	_screen.size_2d_override = Vector2i(512, 640)
	_screen.size_2d_override_stretch = true
	_screen.gui_disable_input = true
	_screen.disable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_screen)
	_wash = ColorRect.new()
	_wash.size = Vector2(512, 640)
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = "shader_type canvas_item;\nvoid fragment(){ float d=distance(UV,vec2(.5,.42)); float s=smoothstep(.48,.5,fract((UV.x+UV.y*.6)*5.)); COLOR=vec4(COLOR.rgb*(1.15-d*1.25)*(.86+.14*s),1.); }"
	_wash.material = paint
	_screen.add_child(_wash)
	_flag = FlagView.new()
	_flag.position = Vector2(28, 28)
	_flag.size = Vector2(108, 72)
	_screen.add_child(_flag)
	_title = _caption(96, Vector2(16, 500), Color.WHITE)
	_under = _caption(38, Vector2(16, 588), Color("#F2F2F2"))


func _caption(px: int, at: Vector2, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", UfcTv.heavy())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.position = at
	l.size = Vector2(480, px * 1.1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	_screen.add_child(l)
	return l


func _build_lane() -> void:
	var from := portal - 15.0
	# O corredor chega ao espelho do primeiro degrau, inclusive no ringue.
	var site := RingEntry.site(view._bowl.apothem, view._bowl.walkway, ground)
	var length := -float(site.foot) + .56 - from
	var mid := from + length * 0.5
	_track.shader = preload("res://scripts/ui/fight2d/entrance_deck.gdshader")
	_track.set_shader_parameter("follow_spot", level >= FightQuality.HIGH)
	_put(ArenaSet._box(length, 0.12, LANE * 2.0), _track, Vector3(mid, -0.042, 0))
	_strips = view._lit(Color.WHITE)
	var hall := arrive - 1.0 - portal
	var center := portal + hall * 0.5
	_ribbon = _led_material(Vector2(hall * 7.0, 18.0), 1.0)
	var wall := FightView3D._mat(Color("#0A0B0E"), 0.55)
	for sd: float in [-1.0, 1.0]:
		_put(ArenaSet._box(hall, 0.07, 0.10), _strips, Vector3(center, 0.05, sd * (LANE - 0.12)))
		_put(ArenaSet._box(hall, 4.3, 0.34), wall, Vector3(center, 2.15, sd * (LANE + 0.2)))
		_put(ArenaSet._box(hall, 0.2, 0.6), FightView3D._mat(Color("#3A3E47"), 0.4), Vector3(center, 4.36, sd * (LANE + 0.2)))
		var panel := QuadMesh.new()
		panel.size = Vector2(hall, 2.5)
		_put(panel, _ribbon, Vector3(center, 2.35, sd * (LANE + 0.02)), PI if sd > 0.0 else 0.0)
		var n := int(hall / 11.0)
		for k in n:
			var word := view._print("", Vector3(portal + (k + 0.5) * hall / n, 2.35, sd * (LANE - 0.01)), Color.WHITE, 7.0, 1.7, self)
			word.rotation.y = PI if sd > 0.0 else 0.0
			_words.append(word)


func _build_portal() -> void:
	var black := FightView3D._mat(Color("#060709"), 0.7)
	# Parede do fundo do corredor com a boca do túnel no meio.
	for sd: float in [-1.0, 1.0]:
		_put(ArenaSet._box(0.6, 15.0, 9.0), black, Vector3(portal - 0.4, 6.0, sd * (LANE + 3.9)))
		_put(ArenaSet._box(15.0, 9.5, 0.4), black, Vector3(portal - 7.6, 4.4, sd * (LANE - 0.3)))
		_put(ArenaSet._box(0.5, 9.4, 0.34), _strips, Vector3(portal + 0.05, 4.7, sd * (LANE - 0.35)))
	_put(ArenaSet._box(0.6, 5.0, LANE * 2.0), black, Vector3(portal - 0.4, 12.0, 0))
	_put(ArenaSet._box(15.0, 0.4, LANE * 2.0), black, Vector3(portal - 7.6, 9.2, 0))
	_put(ArenaSet._box(0.5, 0.34, LANE * 2.0 - 0.4), _strips, Vector3(portal + 0.05, 9.3, 0))
	# Luzes do túnel: molduras repetidas que o atleta atravessa.
	for k in 4:
		var x := portal - 2.6 - k * 3.1
		for sd: float in [-1.0, 1.0]:
			_put(ArenaSet._box(0.16, 8.4, 0.12), _strips, Vector3(x, 4.3, sd * (LANE - 0.56)))
		_put(ArenaSet._box(0.16, 0.12, LANE * 2.0 - 1.2), _strips, Vector3(x, 8.6, 0))
	_led = _led_material(Vector2(112, 140), 1.15)
	_led.set_shader_parameter("show", _screen.get_texture())
	_led.set_shader_parameter("has_show", 1.0)
	var screen := QuadMesh.new()
	screen.size = Vector2(7.2, 9.0)
	for sd: float in [-1.0, 1.0]:
		_put(ArenaSet._box(0.2, 9.4, 7.6), black, Vector3(portal + 0.05, 6.9, sd * (LANE + 4.1)))
		_put(screen, _led, Vector3(portal + 0.2, 6.9, sd * (LANE + 4.1)), PI * 0.5)
	var top := QuadMesh.new()
	top.size = Vector2(LANE * 2.0, 2.2)
	_put(top, _ribbon, Vector3(portal + 0.02, 10.9, 0), PI * 0.5)
	var word := view._print("", Vector3(portal + 0.12, 10.9, 0), Color.WHITE, 7.6, 1.7, self)
	word.rotation.y = PI * 0.5
	_words.push_front(word)
	# Clarão no fundo do túnel: recorta a silhueta de quem aparece.
	_door = view._lit(Color.WHITE)
	_door.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_door.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_door.albedo_texture = FightView3D._halo()
	_door.cull_mode = BaseMaterial3D.CULL_DISABLED
	var glare := QuadMesh.new()
	glare.size = Vector2(17.0, 17.0)
	_put(glare, _door, Vector3(portal - 13.0, 5.2, 0), PI * 0.5)
	if level == FightQuality.PERFORMANCE:
		return
	_mist = _smoke(0.0)
	var sheet := QuadMesh.new()
	sheet.size = Vector2(18.0, LANE * 2.2)
	for k in 2:
		var low := _put(sheet, _mist, Vector3(portal + 5.0, 0.35 + 0.5 * k, 0))
		low.rotation = Vector3(-PI * 0.5, 0, 0)
	if VAPOR_PACKETS[level] > 0:
		_build_vapor(VAPOR_PACKETS[level])
		return
	_jets = _smoke(1.0)
	var plume := QuadMesh.new()
	plume.size = Vector2(6.0, 13.0)
	for sd: float in [-1.0, 1.0]:
		for turn: float in [0.0, PI * 0.5]:
			_jet_nodes.append(_put(plume, _jets, Vector3(portal + 1.8, 6.4, sd * (LANE - 0.2)), turn))


func _build_vapor(count: int) -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/ui/fight2d/entrance_vapor.gdshader")
	material.set_shader_parameter("packets", float(count))
	var volumes := []
	for i in count*2:
		volumes.append([Vector3.ZERO, Color.WHITE, 0.0])
	_vapor = view._cluster(self, QuadMesh.new(), material, volumes)
	_vapor.position.x = portal + 1.8
	_vapor.custom_aabb = AABB(Vector3(-3,-1,-8),Vector3(11,15,16))
	_vapor.visible = false


func _smoke(jet: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/ui/fight2d/smoke_3d.gdshader")
	m.set_shader_parameter("jet", jet)
	return m


## Fileiras em pé dos dois lados, coladas na mureta. A pessoa vira com a câmera porque o corredor
## é visto de frente, de lado e por trás.
func _build_people() -> void:
	_fans.shader = preload("res://scripts/ui/fight2d/stands_3d.gdshader")
	_fans.set_shader_parameter("people", preload("res://assets/corpo3d/torcida.png"))
	_fans.set_shader_parameter("still", float(AppSettings.reduce_motion))
	_fans.set_shader_parameter("turn", 1.0)
	# O primeiro plano pertence à equipe. A plateia recebe a luz
	# rebatida pelo corredor e pela jaula, com o rosto mais escuro.
	_fans.set_shader_parameter("house", .55)
	_fans.set_shader_parameter("spill", .43)
	var crowd: int = view._quality.pick("torcida")
	_fans.set_shader_parameter("fine", float(crowd >= FightQuality.HIGH))
	var r := RandomNumberGenerator.new()
	r.seed = 902
	var rows := [2, 3, 4, 5][crowd] as int
	var spots := []
	var phones := []
	# Na grade fica gente em 3D, que estica a mão, filma e acompanha o atleta; atrás, as figuras.
	var near: int = 0 if CrowdPeople.pack(view._adv).is_empty() else [0, 1, 2, 5][crowd]
	var bodies := []
	for sd: float in [-1.0, 1.0]:
		for row in near:
			var x := portal + 2.0 + row * 1.1
			while x < arrive - 2.0:
				bodies.append([Vector3(x + r.randf_range(-0.25, 0.25), -0.1, sd * (LANE + 1.5 + row * 1.9 + r.randf_range(-0.12, 0.2))), (0.0 if sd < 0.0 else PI) + r.randf_range(-0.12, 0.12),
					r.randf_range(PEOPLE.x, PEOPLE.y), lerpf(0.62, 0.34, row / 6.0 * 1.5) * r.randf_range(0.80, 1.12), CrowdPeople.Place.RAIL, row / 2 if view._adv else row])
				if row < 2 and r.randf() < 0.22:
					phones.append([Vector3(x + 0.35, 6.6 + r.randf() * 0.6, sd * (LANE + 0.5 + row * 1.9)), Color("#CFE2FF") * r.randf_range(0.7, 1.3), 0.0 if sd < 0.0 else PI])
				x += 2.25
		for row in range(near, rows):
			var x := portal + 2.0 + row * 0.5
			while x < arrive - 2.0:
				var at := Vector3(x + r.randf_range(-0.2, 0.2), -0.1 + row * 0.16 + r.randf_range(-0.12, 0.25), sd * (LANE + 1.3 + row * 1.35 + near * 0.55))
				spots.append([at, 0.0 if sd < 0.0 else PI, r.randf_range(PEOPLE.x, PEOPLE.y), row / 6.0])
				if row < 3 and r.randf() < 0.30:
					phones.append([at + Vector3(0.35, 7.2 + r.randf() * 0.6, -sd * 0.2), Color("#CFE2FF") * r.randf_range(0.7, 1.3), 0.0 if sd < 0.0 else PI])
				x += 1.45
	_people = CrowdPeople.make(self, bodies, _fans, view._adv, Color.WHITE, r)
	spots.sort_custom(func(a: Array, b: Array) -> bool: return absf(a[0].z) > absf(b[0].z))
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
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(s[1])).scaled_local(Vector3.ONE * float(s[2])), s[0]))
		mm.set_instance_color(i, Color.WHITE * (lerpf(0.62, 0.34, float(s[3]) * 1.5) * r.randf_range(0.75, 1.15)))
		# A intensidade baixa do sorteio põe quase todos de pé, com o braço no alto.
		mm.set_instance_custom_data(i, Color(r.randf(), r.randf() * 0.45, r.randf(), float(s[3])))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _fans
	mi.extra_cull_margin = 6.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var glass := view._lit(Color.WHITE)
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	view._cluster(self, ArenaSet._box(0.20, 0.11, 0.02), glass, phones)
	if not phones.is_empty() and not AppSettings.reduce_motion:
		_flashes = ShaderMaterial.new()
		_flashes.shader = preload("res://scripts/ui/fight2d/entrance_flash.gdshader")
		var halo := QuadMesh.new()
		halo.size = Vector2(2.0, 1.55)
		view._cluster(self, halo, _flashes, phones)


## Uma chamada para as duas fontes. A malha já reserva o volume da
## parábola, inclusive quando o emissor no piso sai do campo da lente.
func _fountains() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/ui/fight2d/cold_fountain.gdshader")
	var mesh := QuadMesh.new()
	var emitters := []
	for n in SPARKS[level]:
		emitters.append([Vector3.ZERO,Color.WHITE,0.0])
	_fire = view._cluster(self,mesh,mat,emitters)
	_fire.custom_aabb = AABB(Vector3(-2,-1,-9),Vector3(4,14,18))
	_fire.position.x = portal + 4.0
	_fire.visible = false


func _lens(k: int) -> Vector3:
	return Vector3(lerpf(portal, arrive, [.10,.49,.87][k / 2]), 17.6, -9.4 if k % 2 == 0 else 9.4)


func _build_lights() -> void:
	_spot = SpotLight3D.new()
	_spot.spot_range = 34.0
	_spot.spot_angle = 17.0
	_spot.spot_angle_attenuation = 0.7
	_spot.light_color = Color("#FFF4E4")
	_spot.shadow_enabled = false
	_spot.shadow_bias = 0.04
	_spot.shadow_normal_bias = 1.4
	add_child(_spot)
	_back = OmniLight3D.new()
	_back.omni_range = 13.0
	add_child(_back)
	_fill = OmniLight3D.new()
	_fill.omni_range = 19.0
	_fill.omni_attenuation = 0.7
	_fill.light_specular = 0.12
	_fill.light_cull_mask = 2
	_fill.light_color = Color("#FFF6EC")
	add_child(_fill)
	if level == FightQuality.PERFORMANCE:
		return
	if view.brain.production >= 2:
		_fountains()
	# Lentes dos refletores no portal. Halo aditivo com profundidade
	# para que atletas e bandeiras possam passar à frente de cada luz.
	_flare = view._lit(Color.WHITE)
	_flare.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flare.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flare.albedo_texture = FightView3D._halo()
	_flare.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var bulbs := []
	var cores := []
	for sd: float in [-1.0,1.0]:
		for k in 4:
			var at := Vector3(portal+0.44, 1.8+k*3.05, sd*5.27)
			bulbs.append([at, Color("#CCE7FF"),0.0])
			cores.append([at,Color.WHITE,0.0])
		for k in 4:
			var at := Vector3(portal+0.44, 12.61, sd*(1.1+k*2.45))
			bulbs.append([at, Color("#FFE8C9"),0.0])
			cores.append([at, Color.WHITE,0.0])
	var banks := []
	for k in 6:
		var bulb := _lens(k)
		banks.append([bulb + Vector3.UP * .37, Color("#171C26"), 0.])
		bulbs.append([bulb, Color("#D3E8FF"), 0.])
		cores.append([bulb, Color.WHITE, 0.])
	view._cluster(self, ArenaSet._box(1.32,.6,.9), view._lit(Color.WHITE), banks)
	var mesh := QuadMesh.new()
	mesh.size = Vector2(6.4,6.4)
	view._cluster(self,mesh,_flare,bulbs)
	var bright := view._lit(Color.WHITE)
	bright.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var lamp := QuadMesh.new()
	lamp.size = Vector2(0.24,0.24)
	view._cluster(self,lamp,bright,cores)
	_volume = view._quality.pick("luzes") >= FightQuality.HIGH and AppSettings.cinema
	var spread := Vector2(.28, 3.65)
	_beam_mat = ArenaSet.beam_material(Color.WHITE, spread, _volume)
	var cone := ArenaSet.beam_mesh(spread, _volume)
	for k in 6:
		_beams.append(_put(cone, _beam_mat, Vector3.ZERO))
	if _volume:
		# Um par de lentes no portal, apontadas para a esquerda e
		# a direita do atleta. O centro fica livre para a silhueta.
		var rim := Vector2(.20, 2.26)
		_edge_mat = ArenaSet.beam_material(Color("#DAEEFF"), rim, true)
		var edge := ArenaSet.beam_mesh(rim, true)
		for k in 2:
			_edges.append(_put(edge, _edge_mat, Vector3.ZERO))
		# Duas lentes frias da treliça sobre o acesso, para ler a
		# escada no contraplano mesmo antes da subida do atleta.
		var fan := Vector2(.54, 5.6)
		_stairs = ArenaSet.beam_material(Color("#ABD8FF"), fan, true)
		var shafts := ArenaSet.beam_mesh(fan, true)
		for sd: float in [-1., 1.]:
			var half := view._bowl.rig_half * ArenaBowl.HALL
			var from := Vector3(-half, view._bowl.rig_y * ArenaBowl.HALL - ground - .5, sd * half * 5. / 7.)
			var mark := Vector3(arrive + 9., -.7, -sd * 3.)
			_put(shafts, _stairs, Vector3.ZERO).transform = ArenaSet.aim_beam(from, mark)


## Troca de atleta: cores do canto, telão e letreiros.
func dress(who: int, data: Dictionary) -> void:
	if _side == who:
		return
	_side = who
	_cut = -1
	var f: Fighter = data.f
	var color := NightDesign.light(f, UIColors.CORNER_RED if who == 0 else UIColors.CORNER_BLUE)
	_tint = color
	_wash.color = color.darkened(0.25)
	_track.set_shader_parameter("corner", color.lightened(0.08))
	if _face != null:
		_face.queue_free()
		_face = null
	if view.brain._wld != null and view.get_tree().root.has_node("Portraits"):
		# Carregado na hora: as ferramentas com --script (sem autoloads) também compilam o palco.
		var kit: GDScript = load("res://scripts/ui/fight_kit.gd")
		_face = kit.cutout(view.brain._wld, f, 480, false)
		_face.position = Vector2(16, 34)
		_face.size = Vector2(480, 480)
		_screen.add_child(_face)
		_screen.move_child(_face, 1)
	_flag.code = f.nation
	_flag.visible = f.nation != ""
	_title.text = data.screen_name
	var wide := UfcTv.heavy().get_string_size(_title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
	_title.add_theme_font_size_override("font_size", int(96.0 * minf(1.0, 470.0 / maxf(1.0, wide))))
	_under.text = f.record_text()
	_screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in _words.size():
		var word := _words[i]
		word.text = data.screen_name if i % 2 == 0 or view._logo == "" else view._logo.to_upper()
		var limit := 9.4 if i == 0 else 7.0
		word.pixel_size = minf(0.021 if i == 0 else 0.017, limit / maxf(1.0, word.font.get_string_size(word.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x))
	for m: ShaderMaterial in [_led, _ribbon]:
		m.set_shader_parameter("tint", color)
	_strips.albedo_color = color.lightened(0.25)
	_back.light_color = color.lightened(0.45)
	if _mist != null:
		_mist.set_shader_parameter("tint", color.lerp(Color.WHITE, 0.45))
		if _vapor != null:
			_vapor.material_override.set_shader_parameter("rim",color.lerp(Color.WHITE,.37))
		elif _jets != null:
			_jets.set_shader_parameter("tint", Color(0.92, 0.95, 1.0))
	if _beam_mat != null:
		_beam_mat.set_shader_parameter("tint", color.lerp(Color.WHITE, .39))


## Onde está o quadril de quem entra, sem o balanço do passo.
func track(lt: float, pace: float, _entry: String = "") -> float:
	if view._tv.walks():
		return view._tv.walk.track(lt, pace)
	var n := 0
	for k in CUTS.size():
		if lt >= float(CUTS[k]) and not AppSettings.reduce_motion:
			n = k
	return begin + _skip * float(JUMP[n] if not AppSettings.reduce_motion else 1.0) + pace * Walkout.stride_time(lt)


## Luzes, telão e fumaça do instante. `beat` vai de 0 a 1 na batida da música.
func frame(lt: float, pace: float, beat: float, cue: Vector2, champion: bool, entry: String = "") -> void:
	_x = track(lt, pace, entry)
	_jog = false
	var still := AppSettings.reduce_motion
	# Fogo e vapor esperam a boca do túnel aparecer.
	lt -= maxf(0.0, view.brain._wk.reveal_at() - 0.35)
	var clock := 0.0 if still else maxf(0.0, lt)
	if still:
		beat = 0.0
	if lt > 2.5 and _screen.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
		_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for m: ShaderMaterial in [_led, _ribbon]:
		m.set_shader_parameter("pulse", Vector2(clock, beat))
	var color := _tint
	_strips.albedo_color = color.lightened(0.18).lerp(Color.WHITE, 0.15 + beat * 0.45)
	_door.albedo_color = color.lerp(Color.WHITE, 0.55) * (0.75 + 0.35 * beat)
	_track.set_shader_parameter("chase", Vector4(_x, clock, beat, float(champion)))
	if _flashes != null:
		_flashes.set_shader_parameter("star",Vector2(_x, clock) if not still else Vector2(9999, 0))
	if _fire != null:
		_fire.visible = not still and lt > 0.25 and lt < 2.42
		if _fire.visible:
			_fire.material_override.set_shader_parameter("seconds",lt)
	if _flare != null:
		_flare.albedo_color = Color.WHITE * (0.70 + 0.30 * beat)
	var chest := Vector3(_x, 4.4, 0)
	var lamp := Vector3(_x + 11.0, 19.0, 5.0)
	_spot.transform = Transform3D(Basis.looking_at(chest - lamp), lamp)
	# Revelar o rosto ao sair da contraluz e manter a leitura da
	# camiseta, sem deixar o disparo da pirotecnia virar um estrobo.
	var reveal := 1.0 if still else smoothstep(.18, 1.53, lt)
	_spot.light_energy = lerpf(5.4, 9.6, reveal)
	_back.position = Vector3(_x - 4.0, 7.4, -1.6)
	_back.light_energy = lerpf(7.8, 5.1, reveal) + .64 * beat
	# A luz que vai em cima da câmera, na altura do rosto: abre a órbita e tira a sombra do queixo.
	_fill.position = Vector3(_x + 6.2, 8.4, 2.7)
	_fill.light_energy = lerpf(2.2, 5.15, reveal)
	_fans.set_shader_parameter("reaction", Vector2(cue.x, maxf(cue.y, 0.78)))
	_fans.set_shader_parameter("star", Vector4(_x, 0, 0, 9.5))
	_fans.set_shader_parameter("star_tint", color.lerp(Color.WHITE, 0.65) * (0.43 + 0.09 * beat))
	if _people != null:
		_people.follow()
		_people.mat.set_shader_parameter(&"aim", Vector3(_x, 5.0, 0.0))
	if _mist != null:
		_mist.set_shader_parameter("clock", clock)
	if _vapor != null:
		var duration := 1.76 if champion else 1.39
		_vapor.visible = not still and lt > .18 and lt < duration + 2.41
		if _vapor.visible:
			_vapor.material_override.set_shader_parameter("valve",Vector2(clock,duration))
		# Luz rebatida no piso durante a expansão, sem iluminadores por partícula.
		var glow := smoothstep(.18,.46,clock)*(1.0-smoothstep(duration,duration+.77,clock))
		_track.set_shader_parameter("spill_light",Vector2(portal+1.8,glow))
	elif _jets != null:
		var burst := smoothstep(0.33, 0.72, clock) * (1.0 - smoothstep(2.0 if champion else 1.5, 3.3, clock))
		_jets.set_shader_parameter("clock", clock)
		_jets.set_shader_parameter("force", maxf(0.01, burst * 0.66))
		for j in _jet_nodes:
			j.visible = burst > 0.02
	_sweep(clock, beat, champion)


func _sweep(clock: float, beat: float, champion: bool) -> void:
	if _beam_mat == null:
		return
	var still := AppSettings.reduce_motion
	var lift := smoothstep(.22, 1.68, clock)
	var wave := .0 if still else sin(clock * .84)
	_beam_mat.set_shader_parameter(&"power", ((.88 + .077*beat) if _volume else .31) * haze)
	if _volume:
		_beam_mat.set_shader_parameter(&"clock", clock)
		_edge_mat.set_shader_parameter(&"clock", clock)
		_stairs.set_shader_parameter(&"clock", clock)
		_stairs.set_shader_parameter(&"power", (1.22 if still else lerpf(.24, 1.46, smoothstep(4.6, 7.4, clock))) * haze)
		_edge_mat.set_shader_parameter(&"power", lerpf(.67, .38, lift) + .036 * beat)
		_edge_mat.set_shader_parameter(&"tint", Color("#FFE3AC") if champion else Color("#D4E9FF"))
		for k in 2:
			var sign_z := 1.0 if k == 0 else -1.0
			var lens := Vector3(portal + .44, 12.61, sign_z * 6.)
			var mark := Vector3(portal + 8.8 + 2.4 * wave, .05, sign_z * (2.7 + 1.6 * lift))
			_edges[k].transform = ArenaSet.aim_beam(lens, mark)
	# Três pares ao longo da extensão real do corredor. A varredura
	# cruza a pista atrás da equipe e desacelera onde inverte a direção.
	for k in _beams.size():
		var sd := -1.0 if k % 2 == 0 else 1.0
		var pair := k / 2
		var top := _lens(k)
		var swing := 0.0 if still else sin(clock * .85 - pair * 1.14 + sd * .43)
		var aim := Vector3(top.x + 5.2 * swing, .04, -sd * (2.15 + 2.2 * wave))
		_beams[k].transform = ArenaSet.aim_beam(top, aim)


## Plano do instante: [posição, alvo, lente, corte]. Planos como na transmissão: a boca do túnel com
## os telões, o operador andando de costas na frente dele (`h` é a altura do atleta), a grua por cima
## do público, a câmera no ombro com a jaula acesa ao fundo e o rosto antes de subir a escada.
func shot(lt: float, h: float, aspect: float, wide_flag: bool) -> Array:
	var plan := _plan(lt, h, aspect, wide_flag)
	plan[0] += Vector3.UP * ground
	plan[1] += Vector3.UP * ground
	return plan


func _plan(lt: float, h: float, aspect: float, wide_flag: bool) -> Array:
	var narrow := clampf(1.25 / maxf(0.5, aspect), 1.15, 1.7)
	if AppSettings.reduce_motion:
		var fixed := _cut < 0
		_cut = 0
		return [Vector3(_x + 11.5 * narrow, h * 0.62, 3.0), Vector3(_x, h * 0.56, 0), 36.0, fixed]
	var n := 0
	for k in CUTS.size():
		if lt >= float(CUTS[k]):
			n = k
	var fresh := n != _cut
	_cut = n
	var age := lt - float(CUTS[n])
	# O eixo acompanha o trilho no chão. O operador e o atleta têm
	# passadas distintas, sem somar a oscilação dos dois no ponto de mira.
	var sway := Vector3(sin(lt * 1.7) * .044, sin(lt * 5.9) * .032 + sin(lt * 2.3) * .038, sin(lt * 2.9 + 1.0) * .052)
	var end := float(CUTS[n + 1]) if n + 1 < CUTS.size() else Walkout.WALK_S
	var glide := smoothstep(0.0, end - float(CUTS[n]), age)
	match n:
		0:
			# Telão e porta no mesmo plano. A grua desce até o momento
			# em que a comitiva passa pelas válvulas de vapor.
			var eye := Vector3(portal + lerpf(35., 27.4, glide), lerpf(14.1, 8.8, glide), lerpf(5.8, .7, glide))
			return [eye, Vector3(lerpf(portal, _x, .36), lerpf(7.0, 5.94, glide), 0), 46.0, fresh]
		1:
			if _jog:
				var back_run := h * (2.22 - 0.065 * age)
				return [Vector3(_x + back_run, h * 0.67, 4.1 - age * 0.25) + sway, Vector3(_x, h * 0.446, 0.0), 50.0, fresh]
			# A lente abre espaço para as mãos altas antes de o atleta
			# saudar. O rosto e a bandeira ficam abaixo da faixa da fala.
			var wave := smoothstep(2.96, 3.69, lt)
			var back := lerpf(11.0, 10.2, glide) * narrow * (1.16 if wide_flag else 1.0)
			var target := h * lerpf(.80 if wide_flag else .727, .985 if wide_flag else .857, wave)
			return [Vector3(_x + back, h * lerpf(.57, .71, glide), lerpf(-1.14, 1.95, glide)) + sway, Vector3(_x, target, .10), 37.0, fresh]
		2:
			# Atravessa o corredor a partir do mesmo lado do gesto,
			# revelando a reação da equipe e a fila do outro lado.
			var eye := Vector3(_x + lerpf(14.8, 4.6, glide), lerpf(17.4, 12.7, glide), 16.3)
			return [eye + sway, Vector3(_x - 1.25, h * .55, 0.0), 33.0 * narrow, fresh]
		3:
			# Sobre o ombro, a escada dá lugar à jaula. Manter distância
			# lateral do técnico evita que ele cubra o rosto do lutador.
			var eye := Vector3(_x - 10.2 + 1.35*glide, h * lerpf(1.02, 1.46, glide), lerpf(1.0, 3.05, glide))
			return [eye + sway, Vector3(_x + 2.55, h * lerpf(.79, .88, glide), -.50), 49.0, fresh]
	# Tele no rosto quando a passada perde velocidade. O ângulo acompanha o
	# olhar final, mesmo com a câmera mais longe em uma tela vertical.
	var near := lerpf(10.0, 8.0, glide) * narrow
	var eye := Vector3(_x + near*.84, h*.98, near*(.18 - age*.21))
	return [eye + sway*.38, Vector3(_x, h * (.894 if wide_flag else .872), 0), 27.0, fresh]
