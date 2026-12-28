class_name Studio
extends Node3D
## Cenário dos menus: um estúdio escuro onde as três raias da marca vêm pelo chão, viram na parede e param em alturas
## de pódio (prata, ouro e bronze). Três atletas esperam nas raias; nas telas de prova e de país entra um só, com o
## uniforme do que está escolhido. A luz de fundo pega a cor do esporte (Brand.place).

const LANE_X := [-1.28, 0.0, 1.28]              # prata, ouro, bronze
const LANE_W := 1.14
const TOP := [4.6, 6.6, 3.5]
const BACK := -4.6
const BEND := 2.2
const POSES := ["Modalidade", "Retrato", "Braços cruzados", "Concentração", "Torcida", "Vitória", "Neutra"]
var _requested_pose := -1
var _requested_event := {}
var _active_pose := -2
var _active_event := ""

var cam: TvCam
var tint := Brand.GOLD                          # cor pedida
var _tint := Brand.GOLD
var lit := 0.0                                  # 0 só o contorno (abertura), 1 luz inteira
var _lit := 0.0
var trio: Array = []
var editing := false
var angle := 0.0
var hero: Athlete
var _want := ""                                 # atleta pedido
var _have := ""
var _ask: Array = []                            # [pessoa, uniforme]
var _wait := 0.0
var _busy := false
var _spin := 0.0
var _key: SpotLight3D
var _fill: OmniLight3D
var _rims: Array = []
var _wash: Array = []
var _env: Environment
var _contacts: Array[Decal] = []


func _ready() -> void:
	_light()
	_stage()
	cam = TvCam.new()
	cam.locked = true
	cam.mao = 0.0
	add_child(cam)
	cam.make_current()
	cam.cut(Vector3(-0.6, 1.0, 7.2), Vector3(0, 1.7, 0), 38)


func _light() -> void:
	var we := WorldEnvironment.new()
	_env = Environment.new()
	we.environment = _env
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(0.012, 0.015, 0.019)
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.60, 0.70, 0.82)
	_env.ambient_light_energy = 0.10
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.95
	_env.tonemap_white = 6.0
	_env.ssao_enabled = Stage.quality >= 1
	_env.ssao_radius = 0.6
	_env.ssao_intensity = 2.0
	_env.ssr_enabled = Stage.quality >= 2
	_env.ssr_max_steps = 56
	_env.ssr_fade_in = 0.1
	_env.glow_enabled = Stage.quality >= 1
	_env.glow_intensity = 0.4
	_env.glow_hdr_threshold = 1.1
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_DEPTH
	_env.fog_light_color = Color(0.012, 0.015, 0.019)
	_env.fog_depth_begin = 13.0
	_env.fog_depth_end = 30.0
	add_child(we)
	_key = _spot(Vector3(-4.2, 4.4, 3.9), Vector3(0, 1.1, 0), Color(1.0, 0.95, 0.88), 0.0, 30.0, true)
	_fill = OmniLight3D.new()
	_fill.position = Vector3(3.6, 1.6, 4.4)
	_fill.omni_range = 9.0
	_fill.light_color = Color(0.72, 0.84, 1.0)
	_fill.light_energy = 0.0
	add_child(_fill)
	# contraluz dos dois lados: recorta o corpo do fundo mesmo com a luz da frente apagada
	_rims = [_spot(Vector3(3.6, 3.6, -2.8), Vector3(0, 1.2, 0), Color(1, 0.97, 0.92), 9.0, 34.0, false),
		_spot(Vector3(-3.8, 3.2, -2.6), Vector3(0, 1.2, 0), Color(0.86, 0.93, 1.0), 6.0, 34.0, false)]
	# banho de cor na parede, de baixo para cima
	_wash = [_spot(Vector3(-5.2, 0.4, -0.6), Vector3(-2.0, 4.0, BACK - 1.5), tint, 7.0, 48.0, false),
		_spot(Vector3(5.2, 0.4, -0.6), Vector3(2.0, 4.0, BACK - 1.5), tint, 7.0, 48.0, false)]


func _spot(p: Vector3, at: Vector3, c: Color, e: float, ang: float, shadow: bool) -> SpotLight3D:
	var l := SpotLight3D.new()
	add_child(l)
	l.look_at_from_position(p, at, Vector3.UP)
	l.light_color = c
	l.light_energy = e
	l.spot_angle = ang
	l.spot_range = 14.0
	l.spot_attenuation = 0.8
	l.shadow_enabled = shadow
	l.shadow_blur = 1.5
	l.light_size = 0.25 if shadow and Stage.quality >= 2 else 0.0
	return l


## Perfil do chão até a parede: [z, y] com a curva no meio.
static func _path(top: float, lift: float) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(11.0, lift), Vector2(4.0, lift), Vector2(0.0, lift), Vector2(BACK + BEND, lift)])
	for i in range(1, 17):
		var a := PI * 0.5 * i / 16.0
		out.append(Vector2(BACK + BEND - sin(a) * (BEND - lift), BEND - cos(a) * (BEND - lift)))
	out.append(Vector2(BACK + lift, top))
	return out


func _strip(x0: float, x1: float, top: float, lift: float, m: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ps := _path(top, lift)
	var v := 0.0
	for i in ps.size() - 1:
		var a := ps[i]
		var b := ps[i + 1]
		var l := a.distance_to(b)
		var n0 := _nrm(ps, i)
		var n1 := _nrm(ps, i + 1)
		var q := [[x0, a, n0, v], [x1, b, n1, v + l], [x1, a, n0, v], [x0, a, n0, v], [x0, b, n1, v + l], [x1, b, n1, v + l]]
		for e: Array in q:
			st.set_normal(e[2])
			st.set_tangent(Plane(1, 0, 0, 1))
			st.set_uv(Vector2(float(e[0]), float(e[3])))
			st.add_vertex(Vector3(float(e[0]), (e[1] as Vector2).y, (e[1] as Vector2).x))
		v += l
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)


static func _nrm(ps: PackedVector2Array, i: int) -> Vector3:
	var a := ps[maxi(0, i - 1)]
	var b := ps[mini(ps.size() - 1, i + 1)]
	var d := (b - a).normalized()          # (z, y)
	return Vector3(0, -d.x, d.y).normalized()


func _stage() -> void:
	var grain := NoiseTexture2D.new()
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	nz.fractal_octaves = 4
	grain.noise = nz
	grain.width = 512
	grain.height = 512
	grain.seamless = true
	grain.as_normal_map = true
	grain.bump_strength = 2.5
	var base := StandardMaterial3D.new()
	base.albedo_color = Color(0.030, 0.036, 0.043)
	base.roughness = 0.34
	base.metallic = 0.0
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	_strip(-16.0, 16.0, 13.0, 0.0, base)
	var cols := [Color("#c9d0d6"), Color("#eaa92a"), Color("#b8693a")]
	for k in 3:
		# faixa de borracha pintada, com a mesma granulação de uma pista
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[k]
		m.metallic = 0.35
		m.roughness = 0.46
		m.normal_enabled = true
		m.normal_texture = grain
		m.normal_scale = 0.5
		m.uv1_scale = Vector3(1.7, 1.7, 1.7)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var x: float = LANE_X[k]
		_strip(x - LANE_W * 0.5, x + LANE_W * 0.5, TOP[k], 0.012, m)
		# tampa de luz no alto de cada degrau
		var g := StandardMaterial3D.new()
		g.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		g.albedo_color = (cols[k] as Color).lightened(0.35) * 1.5
		var bm := BoxMesh.new()
		bm.size = Vector3(LANE_W, 0.05, 0.10)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = g
		mi.position = Vector3(x, float(TOP[k]) + 0.025, BACK + 0.05)
		add_child(mi)


# ------------------------------------------------------------------ atletas

## Os três das raias. cod: país do jogador, que fica na raia de ouro.
func cast_trio(cod: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var set_a := [["volei", "alto", "f"], ["atletismo", "veloz", "f"], ["judogi", "luta", "m"], ["basquete", "alto", "m"], ["ciclismo", "leve", "m"], ["natacao", "nado", "f"], ["esgrima", "tecnico", "f"], ["futebol", "equipe", "m"]]
	var from := rng.randi() % set_a.size()
	var cods := [["KEN", "USA", "ITA", "NED"][rng.randi() % 4], cod, ["JPN", "FRA", "AUS", "JAM"][rng.randi() % 4]]
	var ps: Array = []
	for i in 3:
		var k: Array = set_a[(from + i) % set_a.size()]
		var p := Person.create(cods[i], k[2], k[1], rng)
		p["eu"] = false
		ps.append([p, k[0]])
	var got := await _cast(ps)
	for i in got.size():
		var a: Athlete = got[i]
		add_child(a)
		a.position = Vector3(LANE_X[i] * 0.98, 0.012, [-0.55, 0.0, -0.45][i])
		a.rotation.y = [0.30, -0.12, -0.36][i]
		a.play("parado", {"from": i * 1.3})
		if Hud.calm:
			a.showcase()
		else:
			var shot: String = ["fold", "portrait", "focus"][i]
			var style := Athlete.Presentation.sport({}, {"forte": "judo" if ps[i][1] == "judogi" else ps[i][1]})
			a.emote_seq([[shot, 3.8 + 0.39 * i], ["", 0.75], [style, 3.2], ["", 0.48], ["escudo" if i == 1 else "aplauso", 2.10]], true)
		a.visible = hero == null
		trio.append(a)


func _cast(ps: Array) -> Array:
	var sp: Array = []
	for q: Array in ps:
		sp.append(Cast.spec_of(q[0], Kits.make(q[1], q[0])[0]))
	var id := Cast.start(sp)
	while not Cast.ready(id):
		await get_tree().process_frame
	Cast.wait(id)
	var out: Array = []
	for q: Array in ps:
		out.append(Cast.make(q[0], q[1]))
	return out


## Pede um atleta só, com o uniforme kind. Espera a escolha parar um instante antes de montar o corpo.
func show_hero(key: String, p: Dictionary, kind: String) -> void:
	if key == _want:
		return
	_want = key
	_ask = [p, kind]
	_wait = 0.22


## O Almanaque renova o pedido a cada quadro. Sair dele devolve o
## comportamento de menu, sem remontar a malha a cada escolha de pose.
func portrait(index: int, event: Dictionary) -> void:
	_requested_pose = posmod(index, POSES.size())
	_requested_event = event


func _update_pose() -> void:
	var next := POSES.size() - 1 if editing else _requested_pose
	var event_id := str(_requested_event.get("id", "")) if next == 0 else ""
	if editing:
		event_id = "editor"
	if next == _active_pose and event_id == _active_event:
		return
	_active_pose = next
	_active_event = event_id
	if editing:
		hero.showcase()
	elif next >= 0:
		hero.present(next, _requested_event)
	else:
		hero.play("parado")
		hero.fidget()


func show_trio() -> void:
	_want = ""
	_have = ""
	if hero != null:
		hero.queue_free()
		hero = null
	for a: Athlete in trio:
		a.visible = true


func _swap() -> void:
	_busy = true
	var key := _want
	var got := await _cast([_ask])
	var a: Athlete = got[0]
	_busy = false
	if key != _want:
		a.free()                    # a escolha mudou enquanto o corpo era montado
		return
	if hero != null:
		hero.queue_free()
	hero = a
	_have = key
	add_child(a)
	a.position = Vector3(0, 0.012, 0)
	_active_pose = -2
	_update_pose()
	if editing:
		Gear.preview_kit(a, _ask[1])
		Cast.trim()
	_spin = 0.0 if Hud.calm else 0.7
	for q: Athlete in trio:
		q.visible = false


# ------------------------------------------------------------------ quadro a quadro

## A luz de recorte é forte no estúdio. A sombra curta sob cada
## sola dá o apoio que o reflexo do piso encobre na câmera de frente.
func _floor_contact() -> void:
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		return
	if hero == null or _active_pose in [1,2,3]:
		for mark in _contacts:
			mark.visible = false
		return
	for side in 2:
		if side == _contacts.size():
			var mark := Decal.new()
			mark.texture_albedo = Lights.blob()
			mark.upper_fade = 0.55
			mark.lower_fade = 0.55
			add_child(mark)
			_contacts.append(mark)
		var d := _contacts[side]
		var heel := hero.sole_point(side,false)
		var toe := hero.sole_point(side,true)
		var sole := toe - heel
		var lift := smoothstep(0.014,0.17,minf(heel.y,toe.y))
		d.visible = lift < 0.99
		if d.visible:
			d.global_position = Vector3((heel.x+toe.x)*0.5,0.012,(heel.z+toe.z)*0.5)
			d.rotation.y = atan2(sole.x,sole.z)
			d.size = Vector3(0.22+0.18*lift,0.066,0.32+Vector2(sole.x,sole.z).length())
			d.modulate = Color(1,1,1,0.78*(1.0-lift))


## view: [câmera, alvo, lente]. O alvo já inclui o espaço que o menu ocupa à esquerda.
func step(dt: float, view: Array) -> void:
	_wait -= dt
	if _want != "" and _want != _have and not _busy and _wait <= 0.0:
		_swap()
	if hero != null:
		_update_pose()
		_spin = lerpf(_spin, 0.0, 1.0 - exp(-4.0 * dt))
		hero.rotation.y = angle if editing else -0.22 + _spin
	_floor_contact()
	_requested_pose = -1
	_tint = _tint.lerp(tint, 1.0 - exp(-4.0 * dt))
	_lit = lerpf(_lit, lit, 1.0 - exp(-2.2 * dt))
	var close := hero != null and _active_pose in [1,2,3]
	_key.light_energy = (6.1 if editing else (7.1 if close else 9.0)) * _lit
	_fill.light_energy = (1.95 if editing else (1.16 if close else 0.35)) * _lit
	_env.ambient_light_energy = 0.35 if editing else (0.20 if close else 0.10)
	for l: SpotLight3D in _wash:
		l.light_color = _tint
		l.light_energy = 3.5 if editing else 5.0 + 5.0 * _lit
	(_rims[1] as SpotLight3D).light_color = _tint.lerp(Color.WHITE, 0.45)
	cam.to(view[0], view[1], view[2], 9.0 if editing else 2.6)
	cam.step(dt)
	# A lente é o ponto de atenção. As poses técnicas olham para o
	# espaço de ação e o editor conserva o rosto de frente ao girar.
	if hero != null:
		hero.portrait_look = cam.global_position if not editing and _active_pose in [1, 2, 4, 5] else null
