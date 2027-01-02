extends Control
## O atleta vivendo a semana dele na academia, ao vivo, atrás dos menus do computador. O corpo conta como ele está:
## sentado com a toalha depois da derrota, parado com a perna dolorida, na sombra na semana da luta. Em volta, a casa
## treina. Escondida, a cena para sozinha.
const View := preload("res://scripts/ui/gym3d/place_view.gd")
const Gym := preload("res://scripts/ui/gym3d/place_gym.gd")
const Life := preload("res://scripts/ui/gym3d/gym_life.gd")
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Lens := preload("res://scripts/ui/gym3d/place_lens.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const M := ArenaBowl.METER
## Em cada tamanho de academia: onde ele fica, até onde a câmera recua e de que lado ela olha.
const SPOTS := [[Vector2(-1.5, -0.9), 4.4, Vector3(0.10, 0.04, 1.0)], [Vector2(-2.9, 1.9), 3.9, Vector3(0.20, 0.05, 1.0)], [Vector2(-4.2, 2.9), 4.5, Vector3(0.22, 0.05, 1.0)]]

var area := Rect2(0.36, 0.05, 0.34, 0.92) ## parte da tela que os menus deixam para ele
var _view: View
var _gym: Gym
var _life: Life
var _w: GameWorld
var _f: Fighter
var _tier := 0
var _wear := ""
var _queue: Array = []
var _wait := 0.0
var _glance := 2.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_frame)


## Monta a academia e o atleta. Os outros entram depois, um por vez, para a tela não travar ao abrir.
## `plain` monta a casa sem nome nem cor de ninguém, para as fotos que o jogo leva no pacote.
func build(w: GameWorld, f: Fighter, tier := -1, plain := false) -> void:
	_w = w
	_f = f
	_tier = Day.tier(w) if tier < 0 else tier
	var t: Team = Day.home(w) if not plain else null
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	var data := {"tier": _tier, "name": Day.gym_name(w) if not plain else "", "short": t.short if t != null else "", "c1": c1, "c2": t.color2 if t != null else Color("#F1F0EC"),
		"seed": t.id if t != null else 1, "wins": int(f.record.w), "flags": Day.wall_flags(w, f) if not plain else [], "posters": [], "clock": "16:20"}
	if t != null:
		data["logo"] = GymLogo.texture(t, 256)
	_view = View.new()
	add_child(_view)
	_gym = Gym.new()
	_view.build(func(place: Node3D) -> void: _gym.build(place, data))
	_view.busy = true
	_life = Life.new()
	_life.begin(_view, _gym, hash([w.seed, w.week, "casa"]))
	retune()
	var c := Day.coach(w)
	_queue = [{"coach": c}]
	var posts: Array = (_view.place.props.get("postos", []) as Array).filter(func(p: Dictionary) -> bool: return String(p.act) in ["saco", "dupla", "pera"])
	var mates: Array = Day.mates(w, f, 4)
	if mates.size() < 2:
		posts = posts.filter(func(p: Dictionary) -> bool: return String(p.act) != "dupla")
	for i in mini(mates.size(), posts.size()):
		_queue.append({"f": mates[i], "post": posts[i]})


## Como ele está hoje: [roupa, o que faz, dados da pose, cansaço].
static func state_of(w: GameWorld, f: Fighter, near: bool) -> Array:
	if f.retired:
		return ["casa", "calmo", {}, 0.0]
	if not f.injury.is_empty():
		return ["casa", "quieto", {}, 0.25]
	if f.last_fight_week == w.week and not f.history.is_empty():
		return ["casa", "muque" if String(f.history.back().res) == "V" else "baixa", {}, 0.4]
	if f.condition < 52.0:
		return ["treino", "toalha", {}, 0.8]
	if near:
		return ["luta", "sombra", {"clip": "sombra_b"}, 0.35]
	return ["treino", ["sombra", "aquece", "corda"][posmod(w.week, 3)], {"clip": "sombra_a"}, 0.2]


## A semana virou: outra roupa, outro jeito.
func retune() -> void:
	if _view == null:
		return
	var b := Camp.bout_of(_w, _f)
	var now := state_of(_w, _f, b != null and b.week - _w.week <= 1)
	var t := Day.home(_w)
	if _wear != String(now[0]):
		_wear = String(now[0])
		var old := _view.hero
		var body := Body.new()
		body.athlete(_view.room, _f, _wear, Color("#16181D"), t.color1 if t != null else Color("#3B4A5C"), t.short if t != null else "")
		_view.put_hero(body, SPOTS[_tier][0], PI * 0.5 - 0.32)
		body.wait = Body.CALM
		if old != null:
			old.leave()
	var hero := _view.hero
	hero.tired = float(now[3])
	hero.perform(String(now[1]), (now[2] as Dictionary).merged({"home": hero.yaw}))
	_frame()


func _enter(one: Dictionary) -> void:
	var b := Body.new()
	var t := Day.home(_w)
	var c1 := t.color1 if t != null else Color("#3B4A5C")
	Human3D.reduce = true
	if one.has("coach"):
		var c: Dictionary = one.coach
		b.person(_view.room, {"seed": int(c.face), "ethnic": int(c.eth), "age": int(c.age), "fem": int(c.get("fem", 0)), "name": String(c.name)}, "tecnico", c1, t.color2 if t != null else Color.WHITE)
		b.role = "tecnico"
		var at: Vector2 = (SPOTS[_tier][0] as Vector2) + Vector2(0.92, -0.85)
		_view.add_person(b, at, PI * 0.72)
		b.perform("cruza", {"home": b.yaw})
	else:
		var m: Fighter = one.f
		b.athlete(_view.room, m, "treino", Color("#1D1F25") if m.id % 3 != 0 else Color("#DAD8D2"), c1, t.short if t != null else "")
		b.role = "colega"
		var at := _life.seat(one.post)
		_view.add_person(b, at[0], at[1])
		_life.put(b, one.post)
	Human3D.reduce = false


func _frame() -> void:
	if _view == null or _view.hero == null or size.x < 50.0:
		return
	var spot: Array = SPOTS[_tier]
	var at: Vector2 = spot[0]
	var shot := Lens.eye(size, Vector3(at.x + 0.22, 0.98, at.y), Vector2(1.5, 2.06), spot[2], 34.0, area, float(spot[1]))
	_view.shot(shot[0], shot[1], shot[2], true)


func _process(delta: float) -> void:
	if _view == null or not is_visible_in_tree():
		return
	var step := minf(delta, 0.1)
	if not _queue.is_empty():
		_wait -= step
		if _wait <= 0.0:
			_wait = 0.22
			_enter(_queue.pop_front())
	_life.tick(step)
	# De vez em quando ele olha para quem está jogando.
	_glance -= step
	var hero := _view.hero
	if _glance <= 0.0:
		_glance = 5.5 if hero.gaze == Vector3.INF else 1.7
		hero.gaze = _view.cam.position if hero.gaze == Vector3.INF and hero.act in ["calmo", "quieto", "toalha", "muque", "baixa"] else Vector3.INF
