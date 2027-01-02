class_name CueLights
extends RefCounted
## Projetores da arena: cabeças móveis na treliça com facho na névoa, banho de luz na plateia, canhão em quem está em
## cena e o nome do anunciado desenhado na lona.
##
## A cena do momento escolhe o desenho sozinha. Quem dirige uma cena própria chama uma deixa por quadro, com `x` indo de
## 0 a 1: `tunnel`, `backstage`, `follow`, `focus`, `celebrate` ou `belt`. Sem chamada, a luz da luta volta em meio
## segundo. No celular são menos fachos, e nunca há sombra a mais. Com a luta rolando os fachos ficam apagados: a
## transmissão é clara e parada, e quem aparece são os dois.

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
## Cabeças por lado da treliça, por nível de imagem.
const PER_SIDE := [0, 2, 3, 5]
const FADE := 0.5
const RADII := Vector2(0.34, 3.4)
const WARM := Color("#FFE2B0")
const GOLD := Color("#FFC869")
const COOL := Color("#DCEBFF")
## Quanto fica da luz da luta em cada deixa: gente, contraluz, treliça, plateia e a força do canhão.
const SHADE := {
	"follow": [0.50, 1.25, 0.42, 0.50, 1.55], "focus": [0.46, 1.2, 0.40, 0.46, 1.6],
	"celebrate": [0.80, 1.15, 0.72, 0.92, 1.25], "belt": [0.58, 1.2, 0.50, 0.56, 1.5]}

var view: FightView3D
## Força do desenho agora, de 0 a 1, e o nome dele. Só leitura para as provas.
var level := 0.0
var plan := ""

var _ask := {}
var _last := {}
var _spot: SpotLight3D
var _glow: OmniLight3D
var _cans: MultiMeshInstance3D
var _lens: MultiMeshInstance3D
var _rays: MultiMeshInstance3D
var _ray_mat: ShaderMaterial
var _throw: MeshInstance3D
var _throw_mat: ShaderMaterial
var _word := ""
var _word_at := 0.0
var _home := PackedVector3Array()
var _aim := PackedVector3Array()
var _on := PackedFloat32Array()
var _ink := PackedColorArray()
var _clock := 0.0
var _shaded := false
var _hits := PackedVector4Array()
var _hit_ink := PackedVector4Array()


func _init(host: FightView3D) -> void:
	view = host


# --- Deixas ---------------------------------------------------------------------------------

## Atleta na boca do túnel: fachos do chão atrás dele, em contraluz. `burst` acende o clarão da fumaça ou do fogo.
func tunnel(x: float, burst := 0.0) -> void:
	_ask = {"kind": "tunnel", "x": x, "at": _subject(), "power": 1.0 + clampf(burst, 0.0, 1.5)}


## Corredor dos vestiários: luz fria do teto em volta do lugar e uma quente atrás.
func backstage(x: float, place: Transform3D) -> void:
	_ask = {"kind": "backstage", "x": x, "at": place.origin, "power": 1.0, "back": -place.basis.x}


## Canhão que acompanha um dos atletas (0 vermelho, 1 azul).
func follow(x: float, who: int) -> void:
	_ask = {"kind": "follow", "x": x, "at": _of(who), "power": 1.0, "who": who}


func focus(x: float, at: Vector3) -> void:
	_ask = {"kind": "focus", "x": x, "at": at, "power": 1.0}


## Festa de quem venceu: os fachos abrem em leque e varrem a plateia.
func celebrate(x: float, at: Vector3, power := 1.0) -> void:
	_ask = {"kind": "celebrate", "x": x, "at": at, "power": power}


## Todos os fachos, estreitos, no cinturão.
func belt(x: float, at: Vector3) -> void:
	_ask = {"kind": "belt", "x": x, "at": at, "power": 1.0}


## Alguém pediu uma deixa neste quadro ou ela ainda está apagando.
func busy() -> bool:
	return not _ask.is_empty() or (not _last.is_empty() and level > 0.0)


## Da régua do prédio, que gira com a jaula, para o mundo.
func _hall() -> Transform3D:
	return view._venue.transform * view._hall.transform


func _of(who: int) -> Vector3:
	var fig: Dictionary = view._figs[clampi(who, 0, view._figs.size() - 1)]
	return fig.root.transform * Vector3(fig.get("frame_hip", Vector3.UP * 4.0))


func _subject() -> Vector3:
	for fig: Dictionary in view._subjects:
		if fig.has("frame_hip"):
			return fig.root.transform * Vector3(fig.frame_hip)
	return _of(0)


# --- Montagem -------------------------------------------------------------------------------

func _build() -> void:
	var bowl := view._bowl
	var n: int = PER_SIDE[view._quality.pick("luzes")]
	for side in 4:
		var a := PI * 0.5 * side
		for k in n:
			var along := bowl.rig_half * (2.0 * (k + 0.5) / n - 1.0) * 0.94
			_home.append(Vector3(sin(a) * bowl.rig_half, bowl.rig_y - 1.7, cos(a) * bowl.rig_half) + Vector3(cos(a), 0, -sin(a)) * along)
	for at in _home:
		_aim.append((Vector3(at.x * 0.3, 0, at.z * 0.3) - at).normalized())
		_on.append(0.0)
		_ink.append(COOL)
	var can := CylinderMesh.new()
	can.top_radius = 0.34
	can.bottom_radius = 0.56
	can.height = 1.5
	can.radial_segments = 10
	can.rings = 0
	_cans = _field(can, FightView3D._mat(Color("#101216"), 0.5), false)
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scripts/ui/fight2d/rig_lens.gdshader")
	_lens = _field(card, glass, true)
	var volume := view._quality.pick("luzes") >= Quality.HIGH
	_ray_mat = ShaderMaterial.new()
	if volume:
		_ray_mat.shader = preload("res://scripts/ui/fight2d/rig_beam.gdshader")
		_ray_mat.set_shader_parameter(&"radii", RADII)
		_ray_mat.set_shader_parameter(&"mist", _mist())
		# Depois do foco da lente e antes do alambrado, como os outros fachos.
		_ray_mat.render_priority = -117
	else:
		_ray_mat.shader = preload("res://scripts/ui/fight2d/rig_beam_low.gdshader")
	_rays = _field(ArenaSet.beam_mesh(RADII, volume), _ray_mat, true)
	_spot = SpotLight3D.new()
	_spot.spot_angle_attenuation = 0.72
	_spot.spot_attenuation = 0.48
	_spot.spot_range = 90.0
	_spot.light_specular = 0.30
	_spot.light_cull_mask = 3
	_spot.visible = false
	view._vp.add_child(_spot)
	_glow = OmniLight3D.new()
	_glow.omni_range = 26.0
	_glow.omni_attenuation = 0.7
	_glow.light_specular = 0.25
	_glow.visible = false
	view._vp.add_child(_glow)
	_throw = MeshInstance3D.new()
	var sheet := PlaneMesh.new()
	sheet.size = Vector2.ONE * bowl.apothem * 2.0
	_throw.mesh = sheet
	_throw.position.y = 0.035
	_throw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_throw_mat = ShaderMaterial.new()
	_throw_mat.shader = preload("res://scripts/ui/fight2d/canvas_throw.gdshader")
	_throw_mat.set_shader_parameter(&"sides", 4.0 if view.brain.ring else (48.0 if view.brain._circle else float(view.brain.cage_sides)))
	_throw_mat.render_priority = -120
	_throw.material_override = _throw_mat
	_throw.visible = false
	view._vp.add_child(_throw)
	for k in 4:
		_hits.append(Vector4.ZERO)
		_hit_ink.append(Vector4.ZERO)


func _field(mesh: Mesh, mat: Material, custom: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = custom
	mm.mesh = mesh
	mm.instance_count = _home.size()
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -260.0, Vector3.ONE * 520.0)
	node.visible = false
	view._hall.add_child(node)
	return node


static var _fog: ImageTexture


## Nuvens que se repetem sem emenda, para a névoa dentro do facho.
static func _mist() -> ImageTexture:
	if _fog == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.022
		noise.fractal_octaves = 4
		var img := noise.get_seamless_image(128, 128)
		img.convert(Image.FORMAT_L8)
		img.generate_mipmaps()
		_fog = ImageTexture.create_from_image(img)
	return _fog


# --- Quadro ---------------------------------------------------------------------------------

func _off() -> void:
	if plan == "" and not _shaded:
		return
	plan = ""
	level = 0.0
	_last = {}
	if not _home.is_empty():
		for node: Node3D in [_cans, _lens, _rays, _spot, _glow, _throw]:
			node.visible = false
		_crowd(0.0)
	_light(1.0, 1.0, 1.0, 1.0)


func step(dt: float) -> void:
	var asked := _ask
	_ask = {}
	if view._quality.pick("luzes") < Quality.BALANCED or not AppSettings.cinema or AppSettings.reduce_motion or view.brain.in_replay() \
			or (view.brain.production < 1 and asked.is_empty()):
		_off()
		return
	var scene := _scene_plan()
	if not asked.is_empty():
		_last = asked
		level = move_toward(level, 1.0, dt / FADE)
	elif not _last.is_empty():
		level = move_toward(level, 0.0, dt / FADE)
		if level <= 0.0:
			_last = {}
	if _last.is_empty():
		if scene == "":
			_off()
			return
		level = 1.0
	if _home.is_empty():
		_build()
	_clock += dt
	plan = scene if _last.is_empty() else String(_last.kind)
	_shine(dt)
	_heads(dt)
	_project(dt)


## Desenho de cada cena da transmissão quando ninguém pede uma deixa.
func _scene_plan() -> String:
	match view._scene:
		"entrada", "chegada":
			return "walk"
		"locutor", "leitura", "instrucoes":
			return "pillars"
		"vermelho", "azul":
			return "name"
		"vitoria", "festa", "assinatura":
			return "party"
		"arena", "round", "aceno":
			return "break"
	# A casa vem abaixo no nocaute: os fachos entram com a torcida e saem com ela.
	if view.brain._ended and view._scene == "luta" and view.brain.audience_cue().y > 0.5:
		return "party"
	return ""


## Canhão, luz de perto e o quanto a casa baixa.
func _shine(dt: float) -> void:
	var kind := String(_last.get("kind", ""))
	var at: Vector3 = _last.get("at", Vector3.ZERO)
	var push := float(_last.get("power", 1.0)) * level
	_spot.visible = SHADE.has(kind) and level > 0.0
	if _spot.visible:
		var mix_k: Array = SHADE[kind]
		_light(lerpf(1.0, mix_k[0], level), lerpf(1.0, mix_k[1], level), lerpf(1.0, mix_k[2], level), lerpf(1.0, mix_k[3], level))
		var from := _hall() * Vector3(-view._bowl.rig_half / 7.0, view._bowl.rig_y - 0.6, view._bowl.rig_half)
		var mark := Vector3(at.x, 0.0, at.z)
		var radius := {"belt": 4.2, "celebrate": 9.0}.get(kind, 6.4) as float
		if not _spot.has_meta(&"mark"):
			_spot.set_meta(&"mark", mark)
		mark = (_spot.get_meta(&"mark") as Vector3).lerp(mark, 1.0 - exp(-9.0 * dt))
		_spot.set_meta(&"mark", mark)
		_spot.spot_angle = rad_to_deg(atan(radius / from.distance_to(mark)))
		_spot.transform = Transform3D(Basis.looking_at(mark - from), from)
		_spot.light_color = Color("#FFF7EA").lerp(GOLD, 0.35 if kind in ["belt", "celebrate"] else 0.0)
		_spot.light_energy = (2.2 if view._adv else 1.35) * float(mix_k[4]) * push
	elif _spot.has_meta(&"mark"):
		_spot.remove_meta(&"mark")
	if not SHADE.has(kind):
		_light(1.0, 1.0, 1.0, 1.0)
	_glow.visible = kind in ["tunnel", "backstage"] and level > 0.0
	if _glow.visible:
		var back: Vector3 = _last.get("back", Vector3.LEFT)
		if kind == "tunnel":
			_glow.position = at + back * 6.5 + Vector3.UP * 4.5
			_glow.light_color = COOL.lerp(_corner(), 0.35).lerp(WARM, clampf(push - 1.0, 0.0, 1.0))
			_glow.light_energy = (7.0 if view._adv else 3.2) * push * push
		else:
			# Na frente e acima de quem vai sair, como o refletor da câmera do corredor: o rosto aparece e o fundo fica no escuro.
			_glow.position = at + Vector3.UP * 9.0 - back * 7.0
			_glow.light_color = Color("#F1F6FF")
			_glow.light_energy = (7.0 if view._adv else 5.0) * push


## Multiplica a luz da casa. Um em tudo devolve a luz da luta, do jeito que ela estava.
func _light(key: float, rim: float, lamps: float, crowd: float) -> void:
	var whole := key == 1.0 and rim == 1.0 and lamps == 1.0 and crowd == 1.0
	if whole:
		if _shaded:
			_shaded = false
			view._dimmed = -1
			view._dim_house(view.brain._walk_on())
		return
	if view.brain._walk_on():
		return
	_shaded = true
	view._sun.light_energy = view.KEY * view._g_key * key
	view._rim.light_energy = view.RIM * view._g_rim * rim
	for lamp in view._lamps:
		lamp.light_energy = view.LAMPS * view._g_lamps * lamps
	view._fans.set_shader_parameter(&"house", view.HOUSE * crowd)
	if view._pc != null:
		view._pc.gain(lerpf(key, lamps, 0.5))


func _corner() -> Color:
	match view._scene:
		"azul":
			return UIColors.CORNER_BLUE
		"vermelho":
			return UIColors.CORNER_RED
	if view.brain._walk_on():
		return UIColors.CORNER_BLUE if view.brain._wk.who() == 1 else UIColors.CORNER_RED
	if view.brain._ended and view.brain._winner in [0, 1]:
		return GOLD
	return view._org.lightened(0.25)


## Para onde cada cabeça olha, com que cor e com que força. O motor leva um tempo para virar, como o de verdade.
func _heads(dt: float) -> void:
	var hall := _hall()
	var inv := hall.affine_inverse()
	var at: Vector3 = inv * (_last.get("at", _subject()) as Vector3)
	var tint := _corner()
	var beat := view.brain._wk._pulse() if view.brain._walk_on() else 0.0
	var cheer := view.brain.audience_cue().y
	var t := _clock
	var n := _home.size()
	var hits := 0
	for k in 4:
		_hit_ink[k] = Vector4.ZERO
	var floor_y := view._bowl.base()
	for i in n:
		var home := _home[i]
		var around := atan2(home.z, home.x)
		var even := i % 2 == 0
		var goal := Vector3.ZERO
		var power := 0.0
		var ink := COOL
		var wide := 1.0
		var crowd := false
		match plan:
			"walk":
				# Metade varre a plateia em oito, na cor do canto; a outra marca a batida na beira da jaula.
				crowd = even
				goal = _stand(around + 0.55 * sin(t * 0.52 + i * 1.3), 0.40 + 0.34 * sin(t * 0.39 + i * 2.1)) if even else Vector3(home.x * 0.52, 0.0, home.z * 0.52)
				ink = tint.lightened(0.18) if even else COOL
				power = (0.55 + 0.35 * beat) if even else 0.26 + 0.30 * beat
			"pillars":
				# Colunas de luz em volta da jaula, quase paradas.
				goal = Vector3(home.x * 0.80, floor_y, home.z * 0.80) + Vector3(sin(t * 0.3 + i), 0, cos(t * 0.27 + i)) * 1.6
				ink = COOL if even else tint
				power = 0.42
				wide = 0.72
			"name":
				goal = at + Vector3(sin(i * 2.4), 0, cos(i * 2.4)) * 2.2 if even else _stand(around + 0.25 * sin(t * 0.4 + i), 0.55)
				crowd = not even
				ink = COOL if even else tint.lightened(0.1)
				power = 0.34 if even else 0.50
				wide = 0.8 if even else 1.0
			"party", "celebrate":
				# Leque que abre e fecha, cada lado da treliça no seu tempo.
				var swing := sin(t * 1.25 + i * 0.55)
				crowd = i % 3 != 0
				goal = _stand(around + 0.8 * swing, 0.30 + 0.5 * absf(sin(t * 0.8 + i * 0.9))) if crowd else at + Vector3(cos(t * 0.9 + i), 0, sin(t * 0.9 + i)) * 3.0
				ink = [GOLD, COOL, tint.lightened(0.2)][i % 3]
				power = (0.40 + 0.26 * maxf(cheer, 0.3)) * (float(_last.get("power", 1.0)) if plan == "celebrate" else 1.0)
			"break":
				crowd = true
				goal = _stand(around + 0.40 * sin(t * 0.24 + i * 1.9), 0.35 + 0.3 * sin(t * 0.19 + i))
				ink = COOL if even else tint
				power = 0.24
			"follow", "focus":
				goal = at if even else Vector3(home.x * 0.80, floor_y, home.z * 0.80)
				ink = COOL if even else tint
				power = 0.30 if even else 0.34
				wide = 0.62
			"belt":
				goal = at
				ink = GOLD if even else WARM
				power = 0.26
				wide = 0.42
			"tunnel":
				# A treliça aponta para a entrada; quem recorta o atleta é a luz de trás dele.
				goal = at + Vector3(-4.0, 0.0, 3.0 * sin(i * 1.7))
				ink = tint.lightened(0.15) if even else COOL
				power = 0.34 * float(_last.get("power", 1.0))
				wide = 0.8
		if not _last.is_empty():
			power *= level
		var want := (goal - home).normalized()
		_aim[i] = _turn(_aim[i], want, 1.9 * dt, 1.0 - exp(-4.2 * dt))
		_on[i] = lerpf(_on[i], power, 1.0 - exp(-6.0 * dt))
		_ink[i] = _ink[i].lerp(ink, 1.0 - exp(-4.0 * dt))
		# O facho acaba onde a luz encontra o chão ou a arquibancada.
		var reach := home.distance_to(goal) if crowd else (home.y - minf(goal.y, 0.0)) / maxf(0.12, -_aim[i].y)
		reach = clampf(reach, 20.0, 190.0)
		var end := home + _aim[i] * reach
		var body := ArenaSet.aim_beam(home, end)
		var open := wide * reach / 46.0
		_rays.multimesh.set_instance_transform(i, body.scaled_local(Vector3(open, 1.0, open)))
		_rays.multimesh.set_instance_custom_data(i, Color(_ink[i].r, _ink[i].g, _ink[i].b, _on[i]))
		var can := Transform3D(body.basis.orthonormalized(), home - _aim[i] * 0.35)
		_cans.multimesh.set_instance_transform(i, can)
		_lens.multimesh.set_instance_transform(i, Transform3D(can.basis, home + _aim[i] * 0.42))
		_lens.multimesh.set_instance_custom_data(i, Color(_ink[i].r, _ink[i].g, _ink[i].b, clampf(_on[i] * 2.0, 0.0, 1.0)))
		if crowd and hits < 4 and (i + int(t * 0.5)) % maxi(1, n / 8) == 0:
			var spot := hall * end
			_hits[hits] = Vector4(spot.x, spot.y, spot.z, 15.0 * open * ArenaBowl.HALL)
			_hit_ink[hits] = Vector4(_ink[i].r, _ink[i].g, _ink[i].b, 0.0) * _on[i] * 1.5
			hits += 1
	_ray_mat.set_shader_parameter(&"clock", t)
	_cans.visible = true
	_lens.visible = true
	_rays.visible = true
	_crowd(1.0)


## Gira sem passar da velocidade do motor.
static func _turn(from: Vector3, to: Vector3, most: float, ease_k: float) -> Vector3:
	var gap := from.angle_to(to)
	if gap < 0.0005:
		return to
	var axis := from.cross(to)
	if axis.length_squared() < 1e-8:
		axis = from.cross(Vector3.UP)
	return from.rotated(axis.normalized(), minf(gap * ease_k, most)).normalized()


## Ponto da arquibancada neste ângulo: 0 é a primeira fila, 1 a última de cima.
func _stand(angle: float, rise: float) -> Vector3:
	var bowl := view._bowl
	rise = clampf(rise, 0.0, 1.0)
	var rows := float(bowl.lower) * rise
	return bowl.ring_point(angle, rows * bowl.ROW_D, bowl.deck_y(0, 0) + rows * bowl.LOWER_H + 2.0)


func _crowd(on: float) -> void:
	for m: ShaderMaterial in [view._fans] + view._bowl_mats:
		m.set_shader_parameter(&"sweep_on", on)
		if on > 0.0:
			m.set_shader_parameter(&"sweep", _hits)
			m.set_shader_parameter(&"sweep_ink", _hit_ink)


## O nome projetado na lona. Só em evento de produção grande, e só enquanto a casa está baixa.
func _project(dt: float) -> void:
	var brain := view.brain
	var who := -1
	match plan:
		"name":
			who = 1 if view._scene == "azul" else 0
		"party", "celebrate":
			who = brain._winner if brain._ended and brain._winner in [0, 1] else -1
		"follow":
			who = int(_last.get("who", -1))
	var text := ""
	if brain.production >= 2 and who >= 0:
		text = _name(who)
	elif brain.production >= 2 and plan == "pillars" and view._scene == "locutor":
		text = String(view._logo).to_upper()
	if text != _word:
		_word = text
		_word_at = 0.0
		if text != "":
			_write(text)
	_word_at += dt
	_throw.visible = text != ""
	if text == "":
		return
	var tint := [UIColors.CORNER_RED, UIColors.CORNER_BLUE][who] as Color if who >= 0 and not brain._ended else (GOLD if who >= 0 else view._org.lightened(0.3))
	_throw_mat.set_shader_parameter(&"ink", tint.lightened(0.08))
	_throw_mat.set_shader_parameter(&"clock", _clock)
	_throw_mat.set_shader_parameter(&"open", smoothstep(0.0, 0.9, _word_at) * 1.02)
	_throw_mat.set_shader_parameter(&"power", (0.52 if view._adv else 0.32) * (level if not _last.is_empty() else 1.0))


func _name(who: int) -> String:
	return String(view.brain._fgt[who].short_name()).to_upper() if view.brain._fgt.size() == 2 else ""


func _write(text: String) -> void:
	var img := KitBrands.letters(text, KitBrands.FACES[0], 160)
	if img.get_width() < 4:
		return
	img.generate_mipmaps()
	_throw_mat.set_shader_parameter(&"word", ImageTexture.create_from_image(img))
	var ratio := float(img.get_height()) / img.get_width()
	var half := minf(0.40, 0.074 / ratio)
	_throw_mat.set_shader_parameter(&"word_size", Vector2(half, half * ratio))
