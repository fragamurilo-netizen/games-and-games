extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A entrada como a TV mostra (4.63): o rosto nos bastidores, o corredor de serviço com o técnico no ombro, a boca do
## túnel, a passagem no meio da torcida, as costas dele com a jaula acesa na frente, o abraço, o cutman com a vaselina, a
## revista das luvas, a escada vista de cima, a volta lá dentro e o canto. Ninguém da equipe fica entre ele e a lente.
##
## O relógio, a música e a roupa continuam com o `Walkout`; a passada do corredor é a de `FightView3D._walk_pose` e a
## subida é a de `RingEntry`. Aqui moram o lugar de cada um, a luz e a câmera.

const Room := preload("res://scripts/ui/fight2d/tv_backstage_3d.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")

## Cada plano e quando começa, em segundos de quem está na vez. Da volta em diante o ringue soma o que as cordas demoram a
## mais que o portão.
const PLANS := [["rosto", 0.0], ["bastidor", 1.6], ["boca", Walkout.REVEAL], ["frente", 5.9], ["costas", 8.2], ["abraco", 10.4],
	["cutman", Walkout.STRIP_AT], ["luvas", 15.0], ["fora", 17.0], ["escada", 18.3], ["volta", 22.75], ["gesto", 24.7], ["canto", 27.8]]
const ROOM := ["rosto", "bastidor"]
const STREET := ["bastidor", "boca", "frente", "costas"]
## Onde cada um da equipe anda em volta dele, em unidades do palco: [à frente, para o lado da câmera].
const TEAM := {
	"bastidor": {"coach": [-2.5, -1.7], "aide": [-6.2, 1.9], "security": [-10.0, -1.3]},
	"boca": {"coach": [-3.4, -2.3], "aide": [-6.6, 2.5], "security": [-10.5, -0.4]},
	"frente": {"coach": [-2.9, -2.4], "aide": [-6.8, 2.7], "security": [-10.5, -0.8]},
	"costas": {"coach": [1.0, -3.3], "aide": [4.6, 3.5], "security": [11.5, -0.6]},
}
## Lá dentro, conforme o jeito de entrar: a corrida (tomada, de onde) e o gesto para a casa (tomada, de onde).
const LAPS := {
	"agitado": ["chega_correndo", 0.2, "sombra_a", 0.5], "festa": ["festa_asas", 0.0, "festa_danca", 0.9],
	"esquiva": ["chega_trote", 0.1, "sombra_b", 0.3], "punhos": ["chega_correndo", 0.4, "sombra_b", 1.2],
	"ombros": ["festa_marra", 0.2, "aquece_giro", 0.0], "intimidador": ["festa_marra", 1.0, "festa_bracos", 1.6],
	"concentrado": ["chega_trote", 0.1, "sombra_c", 0.2], "capuz": ["festa_marra", 3.0, "aquece_ombros", 0.0],
	"respira": ["chega_trote", 0.1, "festa_bracos", 0.25], "oracao": ["chega_trote", 0.1, "reza", 0.0],
	"escuta": ["chega_correndo", 0.3, "festa_plateia", 0.0], "saudacao": ["chega_trote", 0.1, "aceno", 0.3],
	"bandeira": ["chega_correndo", 0.3, "festa_bracos", 4.6], "equipe": ["chega_trote", 0.1, "aceno", 0.3],
}
## Rostos: [olho fechado, boca aberta, dente, testa, olho apertado, sorriso].
const FOCUS := [0.06, 0.04, 0.10, 0.42, 0.28, 0.0]
const GLAD := [0.10, 0.30, 0.0, 0.05, 0.25, 0.75]
const URGE := [0.0, 0.30, 0.10, 0.45, 0.10, 0.0]
const WORK := [0.05, 0.05, 0.0, 0.40, 0.30, 0.0]

var _who := -1
var _data := {}
var _now := ""
var _t := 0.0
var _last := ""
## De que lado da passarela a câmera fica: muda de uma entrada para outra.
var _side := 1.0
var _room: Room
var _lap: Array[Take] = []
var _judge: Rig2D


func _init(view: FightView3D) -> void:
	super(view)
	roams = true


# --- Tempo e lugar --------------------------------------------------------------------------

func starts(name: String) -> float:
	for e: Array in PLANS:
		if e[0] == name:
			var late := RingEntry.PASS_ROPES - RingEntry.PASS_GATE if v.brain.ring and name in ["volta", "gesto", "canto"] else 0.0
			return float(e[1]) + late
	return 0.0


func shot_at(lt: float) -> String:
	var out := "rosto"
	for e: Array in PLANS:
		if lt >= starts(e[0]):
			out = e[0]
	return out


## Ainda nos bastidores: sem bandeira, sem torcida.
func indoors() -> bool:
	return _now in ROOM


## Onde o quadril de quem entra está em cada plano. O corte pula o trecho do meio; dentro do plano ele só anda.
func track(lt: float, pace: float) -> float:
	var aisle := v._aisle
	var name := shot_at(lt)
	var gone := Walkout.stride_time(lt)
	var since := pace * (gone - Walkout.stride_time(starts(name)))
	match name:
		"rosto", "bastidor":
			return Room.PLACE.x - 18.0 + (since if name == "bastidor" else 0.0)
		"boca":
			return aisle.portal - 6.5 + since
		"frente":
			return lerpf(aisle.portal, aisle.arrive, 0.42) + since
	return aisle.arrive - pace * (Walkout.stride_time(Walkout.WALK_S) - minf(gone, Walkout.stride_time(Walkout.WALK_S)))


func ground_at(x: float) -> Vector3:
	return Vector3(x, Room.PLACE.y if indoors() else v._aisle.ground, Room.PLACE.z if indoors() else 0.0)


func formation(role: String) -> Array:
	if role == "":
		return [0.0, 0.0]
	var spot: Array = (TEAM.get(_now, TEAM.frente) as Dictionary).get(role, [-8.0, 0.0])
	return [spot[0], float(spot[1]) * _side]


## Os gestos do corredor começam quando a torcida o vê, e a guarda erguida do fim fica para o palco antigo.
func act_t(lt: float) -> float:
	return clampf(lt - starts("boca") + 0.5, 0.0, 8.3)


## Nos bastidores ninguém cumprimenta plateia nem carrega mastro.
func entry_now(entry: String) -> String:
	return "concentrado" if indoors() and entry in ["bandeira", "festa", "saudacao", "escuta"] else entry


## O ponto em que a equipe o espera, entre o fim da mureta e a escada.
func _mark() -> Vector3:
	return Vector3(v._aisle.arrive + 3.9, 0, 0)


func _mate(role: String) -> Dictionary:
	for g: Dictionary in _data.get("crew", []):
		if g.get("role", "") == role:
			return v._guest(g.rig, -2.0)
	return {}


## O fiscal da comissão, que confere as luvas de todo mundo na mesma noite.
func _official() -> Rig2D:
	if _judge == null:
		var casting := RandomNumberGenerator.new()
		casting.seed = hash([v.brain.logo, "fiscal"])
		var r := Rig2D.referee(casting, true)
		r.dress_staff("auxiliar")
		r.shirt = Color("#1B1E24")
		r.trim = v._org
		r.shorts = Color("#1E2027")
		r.hand = r.skin
		_judge = r
	return _judge


# --- Som ------------------------------------------------------------------------------------

## Nos bastidores a música e a casa chegam abafadas pela parede. Na boca do túnel o som abre junto com a luz.
const MUFFLED := [&"Musica", &"Torcida"]
var _wall := {}


func _hear(open: float) -> void:
	if open >= 1.0:
		_open_wall()
		return
	if _wall.is_empty() and not v.tree_exiting.is_connected(_open_wall):
		# Quem sai da luta no meio do corredor não leva o som abafado para o menu.
		v.tree_exiting.connect(_open_wall)
	for bus_name: StringName in MUFFLED:
		var bus := AudioServer.get_bus_index(bus_name)
		if bus < 0:
			continue
		if not _wall.has(bus_name):
			var filter := AudioEffectLowPassFilter.new()
			filter.resonance = 0.35
			filter.db = AudioEffectFilter.FILTER_12DB
			AudioServer.add_bus_effect(bus, filter)
			_wall[bus_name] = filter
		# De 380 Hz a 20 kHz em oitavas iguais, como uma porta que se abre.
		(_wall[bus_name] as AudioEffectLowPassFilter).cutoff_hz = 380.0 * pow(54.0, open)


func _open_wall() -> void:
	for bus_name: StringName in _wall:
		var bus := AudioServer.get_bus_index(bus_name)
		for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, i) == _wall[bus_name]:
				AudioServer.remove_bus_effect(bus, i)
	_wall.clear()


# --- Quadro ---------------------------------------------------------------------------------

func _begin(data: Dictionary, who: int) -> void:
	_who = who
	_data = data
	_last = ""
	_lap = []
	var st := v.brain
	_side = 1.0 if posmod(hash([st._fgt[who].id, st._fgt[1 - who].id, "lado"]), 2) == 0 else -1.0
	if _room == null:
		_room = Room.new()
		v._vp.add_child(_room)
		_room.setup(v)
	_room.dress(who)
	# Todo mundo da entrada é montado de uma vez, embaixo da vinheta: depois a imagem não engasga no corte.
	var people: Array = [v._tv.cutman(who), _official()]
	for g: Dictionary in data.get("crew", []):
		people.append(g.rig)
	for r: Rig2D in people:
		if r != null:
			v._guest(r, -2.0).root.visible = false


## Acabou a entrada: os bastidores saem da memória.
func leave() -> void:
	if _who < 0:
		return
	_who = -1
	_open_wall()
	put_away()
	_lap = []
	if _room != null:
		_room.queue_free()
		_room = null


func stage(data: Dictionary, who: int, lt: float) -> void:
	if who != _who or lt < clock - 0.5:
		_begin(data, who)
	_data = data
	clock = lt
	_now = shot_at(lt)
	_t = lt - starts(_now)
	v._scene = "entrada" if lt < Walkout.WALK_S else "chegada"
	for fig: Dictionary in v._figs:
		fig.root.visible = false
	if not v._ref_fig.is_empty():
		v._ref_fig.root.visible = false
	if v._entry == null:
		v._entry = RingEntry3D.new()
		v._entry.setup(v)
	put_away()
	floor_y = 0.0
	_hear(smoothstep(starts("boca") - 0.30, starts("boca") + 0.12, lt))
	_room.visible = indoors()
	var hero: Dictionary = v._figs[who]
	hero.root.visible = true
	v._subjects = [hero]
	match _now:
		"rosto":
			_play_face(hero)
		"abraco":
			_play_hug(hero)
		"cutman":
			_play_cutman(hero)
		"luvas":
			_play_gloves(hero)
		"fora":
			_play_away(hero)
		"escada":
			_play_stairs(hero)
		"volta", "gesto":
			_play_lap(hero)
		"canto":
			_play_post(hero)
		_:
			_play_street(hero)
	# Com a câmera dentro do facho a névoa lavava a camisa preta: ela rareia nos planos fechados da passarela.
	v._aisle.haze = 0.34 if _now in ["frente", "abraco", "cutman", "luvas"] else 1.0
	# Os projetores da casa: contraluz na boca do túnel e canhão nele, com o nome na lona, lá dentro.
	if _now == "boca":
		v.cues.tunnel(1.0, 1.0 - smoothstep(0.5, 1.6, _t))
	elif _now in ["volta", "gesto", "canto"]:
		v.cues.follow(1.0, _who)


## O corpo com a roupa do momento, antes de a cena pôr a pose.
func _ready(fig: Dictionary) -> Dictionary:
	v._pose_fighter(fig, 0.0)
	fig.root.visible = true
	return fig


## A pose que o corpo acabou de receber, no mundo.
func _seen(fig: Dictionary) -> Look:
	var p := Steady.points(fig)
	var c := P.chest_of(p)
	var face: Vector3 = fig.get("frame_face", c.x)
	return Look.new(p, face, c.y, Vector2(0.4, 0.4))


func _put_on(fig: Dictionary, look: Look) -> void:
	var was := floor_y
	floor_y = 0.0
	wear(fig, look)
	floor_y = was
	if fig.has("pool"):
		fig.pool.visible = false


func _mood(base: Array, open := -1.0, blink := 0.0) -> PackedFloat32Array:
	var m := PackedFloat32Array(base)
	if open >= 0.0:
		m[1] = open
	m[0] = maxf(m[0], blink)
	return m


func _blink(seed_t: float) -> float:
	return 1.0 if fmod(clock + seed_t, 3.1) < 0.13 else 0.0


func _talk(seed_t := 0.0) -> float:
	return 0.10 + 0.50 * absf(sin(clock * 8.1 + seed_t)) * (0.55 + 0.45 * sin(clock * 2.3 + seed_t))


# --- Cenas ----------------------------------------------------------------------------------

func _bouncy() -> bool:
	return String(_data.ent) in ["agitado", "festa", "punhos", "esquiva"]


## O rosto antes de sair: cabeça baixa, olhos fechados, o técnico com as mãos nos ombros dele. Quando a música entra, abre
## os olhos.
func _play_face(hero: Dictionary) -> void:
	floor_y = Room.PLACE.y
	_ready(hero)
	var r: Rig2D = hero.rig
	var u := r.height_k
	var at := Vector3(Room.PLACE.x - 18.0, 0, Room.PLACE.z)
	var look := idle(hero, at, 0.0, "fala_calma", _t + 2.0, 0.8, 0.0, false)
	var bob := absf(sin(_t * 7.4)) * 0.16 if _bouncy() else 0.025 * sin(_t * 3.0)
	for n: int in [P.HIP, P.NECK, P.HEAD, P.SH, P.SH + 1, P.EL, P.EL + 1, P.WR, P.WR + 1, P.HP, P.HP + 1]:
		look.p[n] += Vector3.UP * bob * u
	var awake := smoothstep(0.55, 0.85, _t)
	var low := 1.0 - smoothstep(0.45, 1.0, _t)
	look.eyes = Vector3(1.0, -0.42 * low + 0.02, 0.10 * _side * low).normalized()
	look.crown = (Vector3.UP + Vector3.RIGHT * 0.42 * low).normalized()
	look.p[P.HEAD] = look.p[P.NECK] + (look.p[P.HEAD] - look.p[P.NECK]).length() * (Vector3.UP + Vector3.RIGHT * (0.12 + 0.22 * low)).normalized()
	look.mood = _mood(FOCUS, 0.04, 1.0 - awake)
	wear(hero, look)
	var coach := _mate("coach")
	if not coach.is_empty():
		_hands_on(coach, look, r, at + Vector3(-2.35, 0, -0.62 * _side) * u, 1.9)
	var aide := _mate("aide")
	if not aide.is_empty():
		wear(aide, _stand(aide, at + Vector3(-5.6, 0, 2.3 * _side) * u, at, "fala_outro", 1.0))
	_rig(_head(hero), 0.55 * _side, 5.2, 6.4, 2.2)
	_house(0.0)


## Alguém de pé olhando para `to`.
func _stand(fig: Dictionary, at: Vector3, to: Vector3, clip: String, phase: float, hands := 0.2) -> Look:
	var look := idle(fig, at, rad_to_deg(Actor.yaw_of((to - at) * FLAT)), clip, clock + phase * 3.0, 0.7, hands, false)
	look.mood = _mood([0.0, 0.05, 0.0, 0.15, 0.1, 0.0], -1.0, _blink(phase))
	return look


## Atrás do atleta, com as duas mãos no trapézio dele, falando no ouvido.
func _hands_on(fig: Dictionary, star: Look, sr: Rig2D, at: Vector3, near: float) -> void:
	var r: Rig2D = fig.rig
	var look := idle(fig, at, 0.0, "fala_outro", clock, 0.8, 0.1, false)
	lean(look.p, P.chest_of(look.p).z, -0.10 * near)
	var c := P.chest_of(star.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# A mão agarra o ombro por trás e aperta; o cotovelo fica baixo, escondido pelas costas dele.
		var hold := star.p[P.SH + s] + (c.z * z * 0.16 + Vector3.UP * (-0.02 + 0.03 * sin(clock * 5.0 + s)) - c.x * 0.62) * sr.height_k
		Actor.reach(look.p, r, s, hold, c.z * z * 0.7 - Vector3.UP)
	look.palms = Vector2(0.55, 0.55)
	watch(look, star.p[P.HEAD], 0.8)
	look.mood = _mood(URGE, _talk())
	wear(fig, look)


## Andando: a passada gravada de cada um, com a equipe atrás (ou ao lado, quando a câmera vem por trás).
func _play_street(hero: Dictionary) -> void:
	v._walk_pose(hero, _data.walker, clock, entry_now(String(_data.ent)))
	var coach := {}
	for g: Dictionary in _data.get("crew", []):
		var fig := v._guest(g.rig, -2.0, true)
		v._walk_pose(fig, g, clock, "equipe")
		if g.get("role", "") == "coach":
			coach = fig
	var star := _seen(hero)
	var head := star.p[P.HEAD]
	if not coach.is_empty() and _now in ["bastidor", "frente"]:
		# A mão do técnico nas costas dele, e a boca perto do ouvido.
		var look := _seen(coach)
		var s := 1 if _side < 0.0 else 0
		var w := 1.0 if _now == "bastidor" else 0.0
		if w > 0.0:
			var c := P.chest_of(star.p)
			var hold := star.p[P.NECK] + (c.z * (0.42 if s == 1 else -0.42) - c.x * 0.86 - c.y * 0.42) * (hero.rig as Rig2D).height_k
			Actor.reach(look.p, coach.rig, s, look.p[P.WR + s].lerp(hold, w), Vector3(0, -0.8, 0.5 * (1.0 if s == 0 else -1.0)))
			watch(look, head, 0.6)
			look.palms = Vector2(0.8, 0.35) if s == 0 else Vector2(0.35, 0.8)
			look.mood = _mood(URGE, _talk())
			_put_on(coach, look)
	if _now == "frente":
		_slap(hero, star)
	if String(_data.ent) == "oracao":
		_devout(hero, star)
	match _now:
		"bastidor":
			_rig(head, 0.60 * _side, 5.0, 5.4, 2.4)
			_house(0.0)
		"boca":
			_rig(head, 0.35 * _side, 7.5 * smoothstep(0.0, 1.5, _t), 9.0, 3.2 * smoothstep(0.2, 1.6, _t))
			_house(0.0)
		"frente":
			_rig(head, 0.45 * _side, 8.6, 6.0, 4.2)
			_house(0.0)
		"costas":
			# Por trás o recorte vem da jaula: a luz principal fica do lado dela e as costas dele recebem só um sopro.
			_rig(head, PI - 0.55 * _side, 6.0, 5.0, 3.0)
			_house(lerpf(0.45, 0.90, smoothstep(0.0, 1.4, _t)))


## Vem rezando: as mãos juntas na frente do peito, a cabeça baixa. Perto da jaula, uma mão aponta para o alto.
func _devout(hero: Dictionary, star: Look) -> void:
	var r: Rig2D = hero.rig
	var u := r.height_k
	var c := P.chest_of(star.p)
	var up := smoothstep(0.5, 1.0, _t) * (1.0 - smoothstep(1.7, 2.1, _t)) if _now == "frente" else 0.0
	var joined := star.p[P.NECK] + (c.x * 0.80 - c.y * 0.62) * u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal := joined + c.z * z * 0.38 * u
		if s == 0:
			goal = goal.lerp(star.p[P.SH] + (Vector3.UP * 2.5 + c.x * 0.7) * u, up)
		Actor.reach(star.p, r, s, goal, c.z * z * 0.75 - Vector3.UP)
	star.palms = Vector2(0.85 - 0.5 * up, 0.85)
	var low := (c.x - Vector3.UP * lerpf(0.42, -0.55, up)).normalized()
	star.eyes = turn(star.eyes, low, 0.9)
	star.crown = turn(star.crown, (Vector3.UP + c.x * lerpf(0.4, -0.5, up)).normalized(), 0.9)
	star.mood = _mood(FOCUS, 0.05 + 0.10 * absf(sin(clock * 6.0)), 0.75 * (1.0 - up))
	_put_on(hero, star)


## Quem gosta de torcida passa a mão nas mãos da primeira fila.
func _slap(hero: Dictionary, star: Look) -> void:
	if not String(_data.ent) in ["festa", "saudacao", "escuta", "equipe", "agitado"]:
		return
	var w := smoothstep(0.35, 0.8, _t) * (1.0 - smoothstep(1.75, 2.15, _t))
	if w <= 0.0:
		return
	var r: Rig2D = hero.rig
	var s := 0 if _side > 0.0 else 1
	var z := 1.0 if s == 0 else -1.0
	var beat := sin(_t * 11.0)
	var goal := star.p[P.SH + s] + Vector3(0.55 + 0.30 * beat, 0.10 + 0.12 * absf(beat), z * 2.5) * r.height_k
	Actor.reach(star.p, r, s, star.p[P.WR + s].lerp(goal, w), Vector3(-0.3, -1.0, z * 0.3))
	star.palms = Vector2(0.95, 0.35) if s == 0 else Vector2(0.35, 0.95)
	watch(star, goal + Vector3.RIGHT * 3.0, 0.55 * w)
	star.mood = _mood(GLAD)
	_put_on(hero, star)


## Peito com peito no pé da escada; depois o técnico segura o rosto dele perto e diz a última coisa.
func _play_hug(hero: Dictionary) -> void:
	floor_y = v._aisle.ground
	_ready(hero)
	var mate := _mate("coach")
	if mate.is_empty():
		mate = _mate("aide")
	var mid := _mark()
	var ahead := Vector3(0, 0, _side)
	var r: Rig2D = hero.rig
	if mate.is_empty():
		wear(hero, _stand(hero, mid, mid + Vector3.RIGHT, "fala_calma", 0.0))
	else:
		var looks := _hug(hero, mate, mid, ahead, _t)
		var w := smoothstep(1.25, 1.75, _t)
		if w > 0.0:
			var near := _face_to_face(hero, mate, mid, ahead)
			for i in 2:
				looks[i] = mix(looks[i], near[i], w)
		(looks[0] as Look).mood = _mood(FOCUS, 0.05, maxf(_blink(0.4), 1.0 - smoothstep(1.05, 1.35, _t)))
		(looks[1] as Look).mood = _mood(URGE, _talk())
		wear(hero, looks[0])
		wear(mate, looks[1])
	var aide := _mate("aide")
	if not aide.is_empty() and aide != mate:
		wear(aide, _stand(aide, mid + Vector3(-4.4, 0, 2.6 * _side), mid, "fala_solta", 1.0, 0.5))
	var guard := _mate("security")
	if not guard.is_empty():
		wear(guard, _stand(guard, mid + Vector3(-5.6, 0, -4.0 * _side), mid + Vector3(-9.0, 0, -14.0 * _side), "fala_calma", 2.0))
	_rig(mid + Vector3.UP * (floor_y + 6.6 * r.height_k), 0.5 * _side, 7.0, 6.4, 3.4)
	_house(0.16)


## Os dois abraçados em volta de `mid`: `ahead` é para onde o primeiro olha.
func _hug(a: Dictionary, b: Dictionary, mid: Vector3, ahead: Vector3, t: float) -> Array:
	var ra: Rig2D = a.rig
	var rb: Rig2D = b.rig
	var u := (ra.height_k + rb.height_k) * 0.5
	var gap := 0.60 * u * (0.5 * (ra.chest_k + rb.chest_k))
	var out := []
	for i in 2:
		var fig := a if i == 0 else b
		var r: Rig2D = fig.rig
		var face := ahead if i == 0 else -ahead
		var right := face.cross(Vector3.UP)
		var sway := 0.035 * sin(t * 1.9 + i * 0.6)
		var chest := Basis(right, -(0.07 + sway)) * Basis(face, Vector3.UP, right)
		var hip := mid - face * (gap + 0.14 * u) + right * (0.27 + sway) * u + Vector3.UP * (Gait.legs(r, r.height_k) * 0.985 + 0.12 * r.height_k)
		out.append(Look.new(upright(r, fig.body, hip, chest), (face - right * 0.45 - Vector3.UP * 0.22).normalized(), Vector3.UP, Vector2(0.55, 0.55)))
	var pat := maxf(0.0, sin(t * 11.5)) * smoothstep(0.1, 0.3, t)
	embrace((out[0] as Look).p, ra, (out[1] as Look).p, rb, 1.0, 0, 0.0)
	embrace((out[1] as Look).p, rb, (out[0] as Look).p, ra, 1.0, 0, pat)
	for i in 2:
		var look: Look = out[i]
		var face := ahead if i == 0 else -ahead
		var right := face.cross(Vector3.UP)
		look.p[P.HEAD] = look.p[P.NECK] + (Vector3.UP * 0.90 + right * 0.40 + face * 0.34).normalized() * look.p[P.HEAD].distance_to(look.p[P.NECK])
	return out


## Testa quase com testa: o técnico segura o pescoço dele com as duas mãos, ele confirma com a cabeça.
func _face_to_face(a: Dictionary, b: Dictionary, mid: Vector3, ahead: Vector3) -> Array:
	var out := []
	for i in 2:
		var fig := a if i == 0 else b
		var r: Rig2D = fig.rig
		var face := ahead if i == 0 else -ahead
		var right := face.cross(Vector3.UP)
		var chest := Basis(right, -0.07) * Basis(face, Vector3.UP, right)
		var hip := mid - face * 1.18 * r.height_k + right * 0.12 * r.height_k + Vector3.UP * (Gait.legs(r, r.height_k) * 0.985 + 0.12 * r.height_k)
		out.append(Look.new(upright(r, fig.body, hip, chest), face, Vector3.UP, Vector2(0.7, 0.7)))
	var la: Look = out[0]
	var lb: Look = out[1]
	var ra: Rig2D = a.rig
	var rb: Rig2D = b.rig
	var c := P.chest_of(la.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# A mão direita dele cai no lado esquerdo do pescoço do atleta.
		var neck := la.p[P.NECK] + (c.z * -z * 0.48 + Vector3.UP * 0.34 + c.x * 0.12) * ra.height_k
		Actor.reach(lb.p, rb, s, neck, -c.z * z - Vector3.UP * 0.9)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		Actor.reach(la.p, ra, s, lb.p[P.EL + 1 - s] - Vector3.UP * 0.16 * rb.height_k, c.z * z * 0.6 - Vector3.UP)
	watch(la, lb.p[P.HEAD], 1.0)
	watch(lb, la.p[P.HEAD], 1.0)
	var nod := sin(clampf((_t - 1.75) * 7.0, 0.0, PI * 3.0)) * 0.16
	la.eyes = (la.eyes - Vector3.UP * nod).normalized()
	return out


## Sem camisa e de frente para a jaula: o cutman passa a vaselina na testa, no nariz e nos ossos do rosto.
func _play_cutman(hero: Dictionary) -> void:
	floor_y = v._aisle.ground
	_ready(hero)
	var mid := _mark()
	var r: Rig2D = hero.rig
	var u := r.height_k
	var look := idle(hero, mid, 0.0, "fala_calma", _t + 1.0, 0.5, 0.0, false)
	look.eyes = Vector3(1.0, 0.10, 0.0).normalized()
	look.crown = (Vector3.UP - Vector3.RIGHT * 0.10).normalized()
	look.palms = Vector2(0.3, 0.3)
	look.mood = _mood(FOCUS, 0.03, maxf(_blink(0.0), 0.35))
	wear(hero, look)
	var cuts: Rig2D = v._tv.cutman(_who)
	if cuts != null:
		var fig := _ready(v._guest(cuts, -1.0))
		var cu := cuts.height_k
		var at := mid + Vector3(1.05, 0, 1.95 * _side) * u
		var who := idle(fig, at, rad_to_deg(Actor.yaw_of((look.p[P.HEAD] - at) * FLAT)), "fala_calma", clock, 0.5, 0.1, false)
		lean(who.p, P.chest_of(who.p).z, -0.10)
		var path: Array[Vector2] = [Vector2(-0.52, 0.48), Vector2(0.52, 0.48), Vector2(0.0, 0.06), Vector2(-0.66, -0.10), Vector2(0.66, -0.10)]
		var step_at := _t / 0.44
		var n := int(step_at)
		var spot := path[n % path.size()].lerp(path[(n + 1) % path.size()], smoothstep(0.62, 1.0, step_at - n))
		spot += Vector2(cos(_t * 17.0), sin(_t * 17.0)) * 0.06
		var c := P.chest_of(who.p)
		# O dedo que trabalha é o da mão mais longe da câmera; a outra firma a nuca.
		var s := 0 if _side < 0.0 else 1
		var z := 1.0 if s == 0 else -1.0
		var point := on_face(look, r, spot)
		var off := (Vector3.RIGHT * 0.62 + Vector3(0, -0.45, _side * 0.85)).normalized()
		Actor.reach(who.p, cuts, s, point + off * 0.42 * cu, c.z * z * 0.6 - Vector3.UP)
		var o := 1 - s
		var nape := look.p[P.HEAD] + (Vector3.RIGHT * -0.15 + Vector3(0, -0.10, _side * 0.62)) * u
		Actor.reach(who.p, cuts, o, nape, -c.z * z * 0.8 - Vector3.UP * 0.6)
		who.palms = Vector2(0.55, 0.7) if s == 0 else Vector2(0.7, 0.55)
		watch(who, point, 1.0)
		who.mood = _mood(WORK, -1.0, _blink(1.3))
		wear(fig, who)
		v._subjects.append(fig)
	_crowd_around(mid)
	_rig(_head(hero), -0.50 * _side, 7.4, 6.2, 3.2)
	_house(0.16)


## Técnico e auxiliar atrás, de olho nele, enquanto os outros trabalham.
func _crowd_around(mid: Vector3) -> void:
	var coach := _mate("coach")
	if not coach.is_empty():
		var look := _stand(coach, mid + Vector3(-3.0, 0, -2.3 * _side), mid, "fala_outro", 0.4, 0.55)
		look.mood = _mood(URGE, _talk(1.0))
		wear(coach, look)
	var aide := _mate("aide")
	if not aide.is_empty():
		wear(aide, _stand(aide, mid + Vector3(-4.6, 0, 1.5 * _side), mid, "fala_solta", 1.0, 0.3))


## Braços à frente: o fiscal aperta as luvas, vira os punhos e libera com um tapa no ombro.
func _play_gloves(hero: Dictionary) -> void:
	floor_y = v._aisle.ground
	_ready(hero)
	var mid := _mark()
	var r: Rig2D = hero.rig
	var u := r.height_k
	var look := idle(hero, mid, 0.0, "fala_calma", _t + 3.0, 0.5, 0.0, false)
	var c := P.chest_of(look.p)
	var done := smoothstep(1.25, 1.6, _t)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var out := look.p[P.NECK] + (Vector3.RIGHT * 1.95 + Vector3(0, -0.95, z * 0.42)) * u
		Actor.reach(look.p, r, s, out.lerp(look.p[P.WR + s], done), c.z * z * 0.8 - Vector3.UP)
	look.palms = Vector2(0.10, 0.10)
	var judge := _official()
	var fig := _ready(v._guest(judge, -1.0))
	var ju := judge.height_k
	var at := mid + Vector3(3.35, 0, 0.55 * _side) * u
	var who := idle(fig, at, rad_to_deg(Actor.yaw_of((mid - at) * FLAT)), "fala_calma", clock, 0.6, 0.1, false)
	var jc := P.chest_of(who.p)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# A mão direita dele segura a luva esquerda do atleta, com o polegar por cima, apertando.
		var fist := look.p[P.WR + 1 - s] + Vector3.RIGHT * 0.34 * u
		var squeeze := 0.07 * sin(_t * 9.0 + s * 1.6)
		var hold := fist + (Vector3.RIGHT * 0.26 + Vector3(0, -0.14 + squeeze, -z * 0.02)) * ju
		if s == 0:
			var pat := look.p[P.SH + 1] + Vector3.UP * (0.28 + 0.16 * absf(sin(_t * 8.0))) * u
			hold = hold.lerp(pat, done)
		else:
			hold = hold.lerp(who.p[P.WR + s], done)
		Actor.reach(who.p, judge, s, hold, jc.z * z * 0.7 - Vector3.UP)
	who.palms = Vector2(0.45, 0.45)
	var hands := (look.p[P.WR] + look.p[P.WR + 1]) * 0.5
	watch(who, hands.lerp(look.p[P.HEAD], done), 1.0)
	who.mood = _mood(WORK, 0.35 * done * absf(sin(_t * 9.0)), _blink(0.7))
	watch(look, who.p[P.HEAD].lerp(mid + Vector3(30.0, 9.0, 0), done), 0.7)
	look.mood = _mood(FOCUS, 0.04, _blink(2.0))
	wear(hero, look)
	wear(fig, who)
	v._subjects.append(fig)
	_crowd_around(mid)
	_rig(_head(hero), 0.75 * _side, 7.2, 6.0, 3.6)
	_house(0.18)


## Um respiro antes da subida: a casa inteira vista do alto, ou o rival que já espera lá dentro.
func _rival_waits() -> bool:
	return _who == int(v.brain._wk.order[1])


func _play_away(hero: Dictionary) -> void:
	if not _rival_waits():
		_climb()
		_rig(_head(hero), 0.5 * _side, 9.0, 5.0, 4.0)
		_house(0.62)
		return
	hero.root.visible = false
	var other: Dictionary = v._figs[1 - _who]
	_corner_warm(other, 1 - _who, _t + 1.3, 0.35 * _side)
	v._subjects = [other]
	_rig(_head(other), Actor.yaw_of(v._tv.corner.corner(1 - _who).ahead) + 0.5 * _side, 5.5, 5.5, 3.2)
	_house(0.72)


## Aquecendo perto do canto dele, de frente para o meio.
func _corner_warm(fig: Dictionary, i: int, t: float, turn_by := 0.0) -> Look:
	_ready(fig)
	var r: Rig2D = fig.rig
	var c: Dictionary = v._tv.corner.corner(i)
	var cast: Dictionary = v.brain._wk.cast[i]
	var pair: Array = Cena3D.WARM.get(String(cast.get("ent", "equipe")), Cena3D.WARM.equipe)
	var k := Take.new(pair[1], 0.0, 0.0, Tape.length(pair[1]))
	lay(k, r, c.seat + c.ahead * 1.7 * r.height_k, float(c.yaw) + turn_by, true)
	var list: Array[Take] = [k]
	var look := pose(r, fig.body, list, fmod(t, maxf(0.5, k.span)))
	look.palms = Vector2(0.12, 0.12)
	look.mood = _mood(FOCUS, 0.16 + 0.12 * sin(t * 5.0), _blink(i * 1.1))
	wear(fig, look)
	return look


## A subida e o portão são os gravados de `RingEntry`, com a equipe nos postos dela ao pé da escada.
func _climb() -> void:
	v._entry.stage(_data, _who, clock - Walkout.WALK_S)
	v._figs[1 - _who].root.visible = false


func _play_stairs(hero: Dictionary) -> void:
	_climb()
	if not v.brain.ring:
		v._entry.gap(1.0)
	_rig(_head(hero), 0.55 * _side, 7.5, 7.0, 3.6)
	_house(lerpf(0.42, 0.78, smoothstep(0.0, 3.4, _t)))


# --- Lá dentro ------------------------------------------------------------------------------

func _plan_lap(hero: Dictionary) -> void:
	var r: Rig2D = hero.rig
	var ent := String(_data.ent)
	var pick: Array = LAPS.get(ent, LAPS.equipe)
	var span := starts("gesto") - starts("volta")
	var at := Vector3(-(v._bowl.apothem - (3.1 if v.brain.ring else 2.9)), 0, 0)
	var around := PackedVector4Array([Vector4(_ref_spot().x, 0, _ref_spot().z, 2.2)])
	if _rival_waits():
		var seat: Vector3 = v._tv.corner.corner(1 - _who).seat
		around.append(Vector4(seat.x, 0, seat.z, 3.6))
	var run := Take.new(pick[0], 0.0, float(pick[1]), float(pick[1]) + span)
	var path := steps(r, run)
	var best := INF
	var yaw := 0.0
	for i in 13:
		var a := (i - 6) * 0.11
		var cost := trouble(path, Basis(Vector3.UP, -a), at, around) + absf(a - 0.2 * _side) * 0.4
		if cost < best:
			best = cost
			yaw = a
	var deed := String(pick[2])
	var list := [[pick[0], float(pick[1]), float(pick[1]) + span]]
	if deed != "reza":
		list.append([deed, float(pick[3]), float(pick[3]) + 3.4, "corte", 0.0])
	_lap = v._tv.finish._chain(r, list, at, yaw, _side < 0.0 and deed.begins_with("festa"), around)


func _ref_spot() -> Vector3:
	return Vector3(2.0, 0, -(v._bowl.apothem - 3.4))


func _play_lap(hero: Dictionary) -> void:
	_ready(hero)
	if _lap.is_empty():
		_plan_lap(hero)
	_inside()
	var r: Rig2D = hero.rig
	var t := clock - starts("volta")
	var look: Look
	if _now == "gesto" and String((LAPS.get(String(_data.ent), LAPS.equipe) as Array)[2]) == "reza":
		look = _pray(hero)
	elif _lap.is_empty():
		look = _stand(hero, Vector3(-4, 0, 0), Vector3.ZERO, "fala_calma", 0.0)
	else:
		look = pose(r, hero.body, _lap, t)
		var glad := String(_data.ent) in ["festa", "saudacao", "escuta", "bandeira", "equipe"]
		var clip := _lap[index(_lap, t)].clip
		look.palms = Vector2(0.7, 0.7) if clip in ["aceno", "festa_plateia", "festa_danca"] else Vector2(0.15, 0.15)
		look.mood = _mood(GLAD if glad else FOCUS, 0.25 + 0.2 * sin(t * 4.0) if _now == "gesto" else 0.12, _blink(0.5))
	wear(hero, look)
	var front := Actor.yaw_of(P.chest_of(look.p).x * FLAT)
	_rig(_head(hero), front + 0.55 * _side, 5.0, 6.0, 3.2)
	_house(0.80)


## Um joelho na lona, a testa nas mãos juntas; depois os olhos e o dedo para cima.
func _pray(hero: Dictionary) -> Look:
	var r: Rig2D = hero.rig
	var u := r.height_k
	var look := knelt(r, hero.body, Vector3(-3.2, 0, 2.4 * _side), 0.25 * _side, _t, 0.26 * (1.0 - smoothstep(1.7, 2.2, _t)))
	var c := P.chest_of(look.p)
	var up := smoothstep(1.75, 2.25, _t)
	var joined := look.p[P.NECK] + (c.x * 0.92 + c.y * 0.18) * u
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal := joined + c.z * z * 0.10 * u
		if s == 0:
			goal = goal.lerp(look.p[P.SH] + (Vector3.UP * 2.6 + c.x * 0.5) * u, up)
		else:
			goal = goal.lerp(look.p[P.NECK] + (c.x * 0.55 - c.y * 0.75) * u, up)
		Actor.reach(look.p, r, s, goal, c.z * z * 0.9 - Vector3.UP * 0.6)
	look.eyes = turn((c.x - Vector3.UP * 0.55).normalized(), (c.x + Vector3.UP * 0.95).normalized(), up)
	look.crown = (Vector3.UP + c.x * lerpf(0.5, -0.8, up)).normalized()
	look.palms = Vector2(0.35, 0.5)
	look.mood = _mood(FOCUS, 0.05, 1.0 - up)
	return look


## Quem já está lá dentro: o árbitro de mãos à frente perto da grade e o rival no canto dele.
func _inside() -> void:
	if not v._ref_fig.is_empty():
		_ready(v._ref_fig)
		var at := _ref_spot()
		wear(v._ref_fig, _stand(v._ref_fig, at, v._figs[_who].frame_hip if (v._figs[_who] as Dictionary).has("frame_hip") else Vector3.ZERO, "fala_calma", 1.5))
	if _rival_waits():
		_corner_warm(v._figs[1 - _who], 1 - _who, clock * 0.9)


## No canto: ele solta o corpo de frente para o meio, com o técnico e o auxiliar do lado de fora.
func _play_post(hero: Dictionary) -> void:
	_corner_warm(hero, _who, _t, 0.25 * _side)
	_inside()
	hero.root.visible = true
	var c: Dictionary = v._tv.corner.corner(_who)
	var ahead: Vector3 = c.ahead
	var right: Vector3 = c.right
	var rim: Vector3 = -ahead * ((c.seat as Vector3).length() + 2.0)
	for i in 2:
		var fig := _mate("coach" if i == 0 else "aide")
		if fig.is_empty():
			continue
		var r: Rig2D = fig.rig
		var flank := (1.0 if i == 0 else -1.0) * _side
		var at := rim - ahead * 1.25 * r.height_k + right * flank * (1.75 if i == 0 else 2.5) * r.height_k
		var look := _stand(fig, at, c.seat, "fala_solta" if i == 0 else "fala_outro", i * 1.7, 0.5)
		# Uma mão na grade (ou na corda), a outra falando.
		var s := 0 if flank < 0.0 else 1
		var z := 1.0 if s == 0 else -1.0
		Actor.reach(look.p, r, s, at + ahead * 0.98 * r.height_k + right * flank * -0.2 + Vector3.UP * 5.9 * r.height_k, P.chest_of(look.p).z * z - Vector3.UP * 0.6)
		watch(look, _head(hero), 0.9)
		look.mood = _mood(URGE, _talk(i * 2.0))
		wear(fig, look)
	_rig(_head(hero), float(c.yaw) + 0.5 * _side, 5.0, 6.2, 3.2)
	_house(0.80)


# --- Luz ------------------------------------------------------------------------------------

func _head(fig: Dictionary) -> Vector3:
	var p := Steady.points(fig)
	return p[P.HEAD] if p.size() == P.COUNT else Vector3.ZERO


## Três luzes em volta de quem está em cena: a principal de `yaw` (de onde a câmera olha, um pouco para o lado), o recorte
## por trás e o preenchimento fraco do lado oposto. São as luzes do corredor, levadas para onde a cena está.
func _rig(star: Vector3, yaw: float, key: float, rim: float, fill: float) -> void:
	var a := v._aisle
	var base := a.position
	var front := eye(yaw, 0.0)
	var lamp := star + front * (7.0 if indoors() else 10.5) + Vector3.UP * (3.2 if indoors() else 9.0)
	a._spot.transform = Transform3D(Basis.looking_at(star - Vector3.UP * 1.2 - lamp), lamp - base)
	a._spot.light_energy = key
	# Recorte e preenchimento ficam longe: colados, estouravam a camisa preta de quem anda ao lado.
	a._back.position = star - front * 6.2 + Vector3.UP * (2.6 if indoors() else 5.2) - base
	a._back.light_energy = rim * 1.5
	a._fill.position = star + eye(yaw - 1.1 * _side, 0.0) * (6.0 if indoors() else 9.5) + Vector3.UP * 0.6 - base
	a._fill.light_energy = fill


## O quanto a jaula está acesa, de 0 (só o corredor) a 1 (luz de luta).
func _house(k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	var low := 0.16 if v._quality.level > FightView3D.FightQuality.PERFORMANCE else 0.6
	v._sun.light_energy = lerpf(low, FightView3D.KEY, k) * v._g_key
	v._rim.light_energy = lerpf(0.25, FightView3D.RIM, k) * v._g_rim
	for lamp in v._fill:
		lamp.light_energy = lerpf(0.10, FightView3D.FILL, k) * v._g_fill
	if v._pc != null:
		v._pc.gain(lerpf(0.12, 1.0, k))


# --- Câmera ---------------------------------------------------------------------------------

func lens(dt: float, cut: bool) -> void:
	if _now != _last:
		_last = _now
		cut = true
	var hero: Dictionary = v._subjects[0]
	var p := Steady.points(hero)
	if p.size() != P.COUNT:
		return
	var u: float = hero.rig.height_k
	var narrow := aspect() < 0.8
	var base := Room.PLACE.y if indoors() else (v._aisle.ground if _now in STREET or _now in ["abraco", "cutman", "luvas"] else 0.0)
	floor_y = base
	var mid := Vector3(p[P.HIP].x, base, p[P.HIP].z)
	var head := p[P.HEAD]
	match _now:
		"rosto":
			v._cam.fov = 17.0
			_yaw = (0.34 - 0.05 * _t) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.66 * u, p[P.NECK] - Vector3.UP * 0.55 * u, head + Vector3(0, 0, 0.95 * u), head - Vector3(0, 0, 0.95 * u)])
			shoot(list, head - Vector3.UP * 0.24 * u, eye(_yaw, -0.07), 0.12 * u, 7.0, dt, cut, 6.0, 0.7)
		"bastidor":
			# O operador anda de costas na frente dele, na altura do peito.
			v._cam.fov = 29.0
			_yaw = lerpf(0.24, 0.12, _t / 2.2) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.75 * u, mid + Vector3.UP * 3.1 * u, p[P.EL], p[P.EL + 1]])
			shoot(list, mid + Vector3.UP * (5.35 if not narrow else 5.0) * u, eye(_yaw, -0.02), 0.5 * u, 16.0, dt, cut, 9.0, 1.3)
		"boca":
			# Parada no meio da pista, baixa: os telões, a fumaça e ele saindo da luz.
			v._cam.fov = 41.0 if not narrow else 52.0
			var near := smoothstep(0.0, 2.1, _t)
			var spot := Vector3(v._aisle.portal + lerpf(26.0, 19.0, near), base + lerpf(2.4, 3.3, near), lerpf(4.2, 2.3, near) * _side)
			place(spot + sway(v._t), Vector3(lerpf(v._aisle.portal, mid.x, 0.5), base + lerpf(6.6, 6.0, near), 0), 12.0, dt, cut)
		"frente":
			v._cam.fov = 31.0
			_yaw = lerpf(-0.24, -0.08, _t / 2.3) * _side
			var list := PackedVector3Array([head + Vector3.UP * 0.9 * u, mid + Vector3.UP * 2.6 * u, p[P.EL], p[P.EL + 1]])
			if not narrow:
				list.append_array(PackedVector3Array([p[P.WR], p[P.WR + 1]]))
			shoot(list, mid + Vector3.UP * 5.3 * u, eye(_yaw, 0.03), 0.4 * u, 15.0, dt, cut, 9.0, 1.4)
		"costas":
			# Por cima do ombro: o nome nas costas embaixo, a escada e a jaula acesa no alto do quadro.
			v._cam.fov = 41.0 if not narrow else 50.0
			var near := smoothstep(0.0, 2.2, _t)
			var spot := mid + Vector3(-lerpf(11.4, 10.2, near), lerpf(7.4, 8.9, near) * u, (lerpf(3.2, 2.0, near) if not narrow else 1.1) * _side)
			place(spot + sway(v._t) * 1.3, Vector3(mid.x * 0.34, lerpf(0.8, 0.2, near), 0), 15.0, dt, cut)
		"abraco":
			_yaw = (0.30 - 0.05 * _t) * -_side
			var q := _mark() + Vector3.UP * base
			var half := 1.9 if not narrow else 1.45
			var list := PackedVector3Array([head + Vector3.UP * 0.7 * u, q + Vector3.UP * 4.3 * u, q + Vector3(0, 5.6, half) * u, q + Vector3(0, 5.6, -half) * u])
			var aim := q + Vector3.UP * 5.85 * u
			_frame(list, aim, eye(_yaw, 0.02), 0.15 * u, 23.0, 11.6)
			shoot(list, aim, eye(_yaw, 0.02), 0.15 * u, 4.0, dt, cut, 7.5)
		"cutman":
			_yaw = (-0.26 + 0.05 * _t) * _side
			var far := 2.35 if not narrow else 1.5
			var list := PackedVector3Array([head + Vector3.UP * 0.70 * u, _top(1, head) + Vector3.UP * 0.5 * u, p[P.NECK] - Vector3.UP * 0.55 * u, head + Vector3(0.6, 0, far * _side) * u, head - Vector3(0, 0, 0.9 * _side) * u])
			var aim := head + Vector3(0, -0.10, (far - 0.9) * 0.5 * _side) * u
			_frame(list, aim, eye(_yaw, -0.02), 0.1 * u, 21.0, 11.4)
			shoot(list, aim, eye(_yaw, -0.02), 0.1 * u, 5.0, dt, cut, 7.0)
		"luvas":
			# De lado, com os dois de perfil e as luvas no meio do quadro. Perto, porque logo atrás começa a fila do público.
			_yaw = (1.34 - 0.07 * _t) * _side
			var top := maxf(head.y, _top(1, head).y) + 0.72 * u
			var left := 2.4 if not narrow else 2.0
			var list := PackedVector3Array([Vector3(head.x, top, head.z), mid + Vector3.UP * 3.9 * u, mid + Vector3(1.7 + left * 0.85, 5.4, 0) * u, mid + Vector3(1.7 - left, 5.4, 0) * u])
			var aim := Vector3(mid.x + 1.7 * u, (top + base + 3.9 * u) * 0.5, mid.z)
			_frame(list, aim, eye(_yaw, 0.01), 0.1 * u, 37.0, 8.6)
			shoot(list, aim, eye(_yaw, 0.01), 0.1 * u, 4.0, dt, cut, 6.4)
		"fora":
			if _rival_waits():
				var c: Dictionary = v._tv.corner.corner(1 - _who)
				v._cam.fov = 27.0
				_yaw = float(c.yaw) + 0.32 * _side
				var list := PackedVector3Array([head + Vector3.UP * 0.8 * u, mid + Vector3.UP * 2.9 * u, p[P.EL], p[P.EL + 1]])
				shoot(list, mid + Vector3.UP * 5.3 * u, eye(_yaw, 0.0), 0.5 * u, 4.5, dt, cut, 9.0)
			else:
				# A grua sobe por trás dele: a escada, a jaula acesa e a casa em volta.
				v._cam.fov = 44.0 if not narrow else 56.0
				var glide := smoothstep(-0.3, 1.5, _t)
				var spot := Vector3(-float(v._entry.site.foot) - lerpf(13.5, 16.5, glide), v._aisle.ground + lerpf(8.5, 15.0, glide), (lerpf(5.0, 6.4, glide) if not narrow else 2.2) * _side)
				place(spot, Vector3(-10.0, 0.6 if not narrow else -1.2, 0), 9.0, dt, cut)
		"escada":
			_lens_stairs(p, u, dt, cut, narrow)
		"volta":
			if cut:
				_yaw = (Actor.yaw_of(_lap[0].where.basis * way(_lap[0])) if not _lap.is_empty() else 0.0) + 0.42 * _side
			v._cam.fov = 31.0
			var list := p.duplicate()
			list.append(head + Vector3.UP * 0.9 * u)
			shoot(list, mid + Vector3.UP * 4.2 * u, eye(_yaw, 0.0), 0.5 * u, 11.0, dt, cut, 10.0, 1.4)
		"gesto":
			if cut:
				_yaw = Actor.yaw_of(P.chest_of(p).x * FLAT) + 0.22 * _side
				if _lap.size() > 1:
					_yaw = Actor.yaw_of(_lap[-1].where.basis * mean_chest(_lap[-1])) + 0.22 * _side
			_yaw -= dt * 0.05 * _side
			v._cam.fov = 27.0
			var low := head.y < 6.0 * u
			var list := PackedVector3Array([head + Vector3.UP * 0.8 * u, p[P.EL], p[P.EL + 1], mid + Vector3.UP * (0.2 if low else 2.5) * u])
			if not narrow:
				list.append_array(PackedVector3Array([p[P.WR], p[P.WR + 1]]))
			shoot(list, mid + Vector3.UP * (3.4 if low else 5.3) * u, eye(_yaw, 0.01), 0.45 * u, 4.6, dt, cut, 9.0)
		"canto":
			var c: Dictionary = v._tv.corner.corner(_who)
			if cut:
				_yaw = float(c.yaw) + 0.46 * _side
			_yaw -= dt * 0.045 * _side
			v._cam.fov = 26.0
			var list := PackedVector3Array([head + Vector3.UP * 0.9 * u, mid + Vector3.UP * 3.0 * u, p[P.EL], p[P.EL + 1]])
			shoot(list, mid + Vector3.UP * 5.4 * u, eye(_yaw, 0.02), 0.7 * u, 4.6, dt, cut, 10.0)


## Lente `fov`, mas a câmera não passa de `most` de distância: na tela em pé quem abre é a lente, e não o recuo para dentro
## da escada ou da plateia.
func _frame(list: PackedVector3Array, look: Vector3, from: Vector3, margin: float, fov: float, most: float) -> void:
	v._cam.fov = fov
	for i in 20:
		if fit(list, look, from, margin) <= most or v._cam.fov > 84.0:
			return
		v._cam.fov *= 1.06


## A cabeça de outra pessoa do plano, para a lente não cortar quem é mais alto.
func _top(i: int, other: Vector3) -> Vector3:
	return _head(v._subjects[i]) if v._subjects.size() > i else other


## De dentro da jaula, pelo portão aberto: ele aparece embaixo, sobe de frente para a lente e a câmera recua até ele pisar
## na lona.
func _lens_stairs(p: PackedVector3Array, u: float, dt: float, cut: bool, narrow: bool) -> void:
	var gate := -v._bowl.apothem
	var head := p[P.HEAD]
	var into := smoothstep(gate - 5.0, gate + 1.4, p[P.HIP].x)
	v._cam.fov = lerpf(33.0, 30.0, into) * (1.18 if narrow else 1.0)
	var spot := Vector3(lerpf(gate + 2.2, gate + 11.5, into), lerpf(7.4, 5.6, into), lerpf(0.9, 2.9, into) * _side)
	var look := Vector3(p[P.HIP].x, head.y - lerpf(1.5, 1.35, into) * u, p[P.HIP].z)
	place(spot + sway(v._t), look, 7.0, dt, cut)
