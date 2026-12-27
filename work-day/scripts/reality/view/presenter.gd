extends Node
## O apresentador: gente de verdade num estúdio próprio, com voz, boca, mãos e cara de quem sabe da fofoca.
## Entra nas cerimônias e no resumo do dia. speak() recebe a frase pronta (ver Talk.presenter).

const Avatar = preload("res://scripts/reality/view/avatar.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const NAME := "Bento Galhardo"
const VOICE_ID := 9001
const VOICE := {"id": 9001, "tom": 0.30, "regiao": "sudeste", "formal": 0.45, "ritmo": 0.62, "sexo": "m", "idade": 46}
## Paletó diferente a cada noite. Mau gosto com convicção.
const SUITS := [["#7a1fa2", "#ffd23f", "xadrez"], ["#0f6b5c", "#ff7a3d", "lisa"], ["#c2185b", "#1c1c22", "lisa"], ["#1d3f8a", "#f4f1ea", "listras"], ["#d9822b", "#1c1c22", "xadrez"], ["#2b2b33", "#c1121f", "lisa"]]

var vp: SubViewport
var audio: Node
var _av: Node3D
var _cam: Camera3D
var _bars: Array = []
var _t := 0.0
var _text := ""
var _duration := 1.0
var _talk := 0.0                 # segundos de fala que faltam
var _tone := "felicidade"
var _next := 0.0
var _glance := 0.0
var _suit := -1


func looks_of(night: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4207
	var p: Dictionary = Wardrobe.random_looks("m", 46, rng)
	p.merge({"altura": 1.79, "peso": 0.46, "musculo": 0.36, "melanina": 0.42, "cabelo": "topete", "cabelo_cor": "#3a2a20", "barba": "curta", "barba_cor": "#4a382c", "oculos": "", "cabeca": "", "tatuagens": [], "metal": "ouro"}, true)
	p["pele"] = Anatomy.skin_color(0.42, 0.1)
	var c: Array = SUITS[posmod(night, SUITS.size())]
	p["armario"] = {"festa": [{"blusa": "blazer", "cor_blusa": c[0], "estampa_blusa": c[2], "calca": "calca_social", "cor_calca": "#1c1c22", "calcado": "social", "cor_calcado": "#14100e", "acessorios": ["relogio", "anel"]}]}
	return p


func texture() -> ViewportTexture:
	_build()
	return vp.get_texture()


func enter(night: int) -> void:
	_build()
	if _suit != posmod(night, SUITS.size()):
		_suit = posmod(night, SUITS.size())
		var l := looks_of(night)
		if _av.looks.is_empty():
			_av.setup(l, 4207)
			_av.set_outfit("festa:0")
		else:
			_av.set_looks(l)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	set_process(true)


func leave() -> void:
	if vp != null:
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_talk = 0.0
	set_process(false)


func speak(txt: String, tone := "felicidade") -> void:
	## tone: felicidade (rotina), euforia (festa e vitória), tristeza (eliminação), desconfianca (piada ácida)
	_tone = tone
	_talk = 1.0 + txt.length() * 0.062
	if audio != null:
		_talk = maxf(1.5, float(audio.say_time(txt, VOICE, tone)))
		audio.say(txt, VOICE, tone, Vector3.INF, VOICE_ID)
	_duration = _talk
	_text = txt
	_next = 0.6


func _ready() -> void:
	set_process(false)


func _build() -> void:
	if vp != null:
		return
	vp = SubViewport.new()
	vp.size = Vector2i(720, 860)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.mesh_lod_threshold = 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#120a24")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.62, 0.62, 0.85)
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.glow_intensity = 0.4
	e.ssao_enabled = true
	we.environment = e
	vp.add_child(we)
	for q: Array in [[Vector3(-1.4, 2.5, 2.1), 2.6, Color(1.0, 0.93, 0.85), true], [Vector3(1.9, 1.8, 1.9), 1.0, Color(0.8, 0.86, 1.0), false], [Vector3(1.1, 2.6, -1.5), 2.6, Color(1.0, 0.45, 0.75), true], [Vector3(-1.4, 2.3, -1.4), 2.0, Color(0.4, 0.75, 1.0), true]]:
		var l := SpotLight3D.new()
		l.light_energy = q[1]
		l.light_color = q[2]
		l.shadow_enabled = q[3]
		l.shadow_bias = 0.01
		l.shadow_normal_bias = 0.4
		l.light_size = 0.12
		l.spot_range = 8.0
		l.spot_angle = 36.0
		vp.add_child(l)
		l.look_at_from_position(q[0], Vector3(0, 1.35, 0), Vector3.UP)
	# painel de LED: barras verticais que respiram nas cores do programa
	for k in 15:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.13, 4.2, 0.05)
		b.mesh = bm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		b.material_override = m
		b.position = Vector3((k - 7) * 0.33, 1.6, -2.4 - 0.10 * absf(k - 7.0))
		vp.add_child(b)
		_bars.append(m)
	_cam = Camera3D.new()
	_cam.cull_mask = 0x7FFFF                # estúdio: sem a luz da casa (reality_luz.gdshaderinc)
	_cam.fov = 24.0
	_cam.position = Vector3(0.10, 1.50, 2.75)
	vp.add_child(_cam)
	_cam.look_at(Vector3(0.0, 1.36, 0.0))
	_cam.current = true
	_av = Avatar.new()
	vp.add_child(_av)
	_av.selected = true


func _process(dt: float) -> void:
	_t += dt
	for k in _bars.size():
		var w := 0.5 + 0.5 * sin(_t * 0.9 + k * 0.55)
		(_bars[k] as StandardMaterial3D).albedo_color = Color("#ff2f8f").lerp(Color("#29c8ff"), w) * (0.16 + 0.5 * pow(w, 3.0))
	_talk = maxf(0.0, _talk - dt)
	var on := _talk > 0.0
	_next -= dt
	if _next <= 0.0 and _av.ready_body():
		_next = randf_range(1.8, 4.2)
		var l: Array = {"tristeza": ["suspira", "engole", "concorda", "desvia"], "euforia": ["riso", "sorriso", "palmas", "espanto"], "desconfianca": ["sorriso_torto", "duvida", "revira_olhos", "encolhe", "riso_preso"]}.get(_tone, ["sorriso", "concorda", "sorriso_torto", "encolhe"])
		_av.react(l[randi() % l.size()], 0.75, 0.0)
		_glance = 0.7 if randf() < 0.25 else 0.0      # olha a ficha
	_glance = maxf(0.0, _glance - dt)
	var at := _cam.position + (Vector3(-0.7, -0.55, 0.0) if _glance > 0.0 else Vector3(0.0, 0.0, 0.0))
	_av.tick({"pos": Vector3.ZERO, "yaw": 0.04 * sin(_t * 0.35), "pose": "conversar" if on else "em_pe", "talking": on, "emotion": _tone, "emo_w": 0.55, "energy": 0.9, "stress": 0.1, "look_at": at,
		"words": _text, "phrase_t": 1.0 - _talk / _duration,
		"mouth": audio.mouth_level(VOICE_ID) if audio != null and on and audio.is_speaking(VOICE_ID) else -1.0}, dt, dt)
