extends RefCounted
## A academia viva: cada colega tem um posto e treina nele. Um bate no saco, dois trocam leve na grade, outro pula
## corda ou descansa no banco. Quem conversa com o jogador para e depois volta para o que fazia.
const Moves := preload("res://scripts/ui/gym3d/walk_moves.gd")
const M := ArenaBowl.METER
const FLOW := ["jab", "direto", "gancho", "jab", "upper", "corpo", "chute"]

var view: Control
var gym: RefCounted
var rng := RandomNumberGenerator.new()
var _rows: Array = [] ## {"b": corpo, "post": posto, "t": relógio, "left": golpes que faltam, "hits": []}


func begin(v: Control, g: RefCounted, sown: int) -> void:
	view = v
	gym = g
	rng.seed = sown


## Onde alguém fica neste posto: [lugar em metros, rumo].
func seat(post: Dictionary) -> Array:
	if String(post.act) == "saco":
		var bag: Node3D = gym.bags[mini(int(post.bag), gym.bags.size() - 1)]
		var c: Vector3 = bag.global_position / M
		return [Vector2(c.x, c.z + 0.88), -PI * 0.5]
	if String(post.act) == "pera":
		var pear: Node3D = gym.pears[mini(int(post.pear), gym.pears.size() - 1)]
		var c: Vector3 = pear.rest_point() / M
		return [Vector2(c.x, c.z) - (pear.away as Vector2) * 0.60, (pear.away as Vector2).angle()]
	if String(post.act) == "dupla":
		return [(post.at as Vector2) - Vector2.from_angle(float(post.face)) * 0.62, float(post.face)]
	return [post.at, float(post.face)]


func put(b: RefCounted, post: Dictionary) -> void:
	_rows.append({"b": b, "post": post, "t": rng.randf_range(0.2, 1.4), "left": 0, "hits": []})
	b.act_data["mute"] = false
	resume(b)


## Volta ao que fazia.
func resume(b: RefCounted) -> void:
	for row: Dictionary in _rows:
		if row.b != b:
			continue
		var post: Dictionary = row.post
		var place := seat(post)
		b.place((place[0] as Vector2) * M, place[1])
		b.root.position.y = float(post.get("y", 0.0)) * M
		var keep: Dictionary = {"home": place[1]}
		match String(post.act):
			"saco", "dupla":
				b.perform("guarda", keep)
			"pera":
				keep["beats"] = [9.0, 9.0]
				b.perform("pera", keep)
			"sombra":
				keep["clip"] = "sombra_a"
				b.perform("sombra", keep)
			"senta":
				keep["phone"] = rng.randf() < 0.6
				b.perform("senta", keep)
			_:
				b.perform(String(post.act), keep)
		row.t = rng.randf_range(0.5, 1.5)
		row.left = 0


func busy_with(b: RefCounted) -> void:
	for row: Dictionary in _rows:
		if row.b == b:
			row.t = INF
			row.hits.clear()


func back_to_work(b: RefCounted) -> void:
	resume(b)


func tick(delta: float) -> void:
	for row: Dictionary in _rows:
		var b: RefCounted = row.b
		if is_inf(float(row.t)):
			continue
		var kind := String(row.post.act)
		if kind == "pera":
			_pear(row, delta)
			continue
		if kind != "saco" and kind != "dupla":
			continue
		for h: Array in (row.hits as Array).duplicate():
			h[0] = float(h[0]) - delta
			if float(h[0]) <= 0.0:
				row.hits.erase(h)
				_land(b, row, h)
		if b.act in ["golpe", "esquiva"] and b.act_t > (Moves.seconds_to_hit(String(b.act_data.k)) + 0.40 if b.act == "golpe" else 0.55):
			b.perform("guarda", {"home": b.act_data.get("home", b.yaw)})
		row.t = float(row.t) - delta
		if float(row.t) > 0.0:
			continue
		if int(row.left) <= 0:
			row.left = rng.randi_range(2, 4)
		_throw(b, row, kind)
		row.left = int(row.left) - 1
		row.t = rng.randf_range(0.30, 0.44) if int(row.left) > 0 else rng.randf_range(0.9, 2.6)


func _throw(b: RefCounted, row: Dictionary, kind: String) -> void:
	var pick: String = FLOW[rng.randi() % (FLOW.size() if kind == "saco" else 3)]
	var data := {"k": pick, "pick": rng.randi() % 3, "home": b.act_data.get("home", b.yaw)}
	var st: Dictionary = Moves.STRIKES[pick]
	if kind == "saco":
		var bag: Node3D = gym.bags[mini(int(row.post.bag), gym.bags.size() - 1)]
		var flip := 1.0 if b.rig.lead() == "f" else -1.0
		data["target"] = bag.skin_at(b.root.global_position, b.head.y - 0.62 + float(st.y), -float(st.z) * 1.05 * flip)
	b.perform("golpe", data)
	b._blend = maxf(b._blend, 0.4)
	row.hits.append([Moves.seconds_to_hit(pick), pick])


func _land(b: RefCounted, row: Dictionary, h: Array) -> void:
	var gap: float = b.at.distance_to(view.hero.at) / M
	var quiet := -15.0 - gap * 2.0
	if String(row.post.act) == "saco":
		var bag: Node3D = gym.bags[mini(int(row.post.bag), gym.bags.size() - 1)]
		var st: Dictionary = Moves.STRIKES[String(h[1])]
		var c: Vector3 = bag.middle()
		bag.hit(Vector2(c.x - b.at.x, c.z - b.at.y).normalized(), float(st.power) * 0.85, b.head.y - 0.62 + float(st.y))
		if gap < 9.0:
			AudioManager.play("contato_couro", quiet, 0.12)
		return
	# Na dupla, quem recebe responde: bloqueia ou sai da linha.
	for other: Dictionary in _rows:
		if other.b != b and String(other.post.act) == "dupla" and not is_inf(float(other.t)) and String(other.b.act) == "guarda":
			if rng.randf() < 0.45:
				other.b.perform("esquiva", {"side": 1.0 if rng.randf() < 0.5 else -1.0, "k": "jab", "home": other.b.act_data.get("home", other.b.yaw)})
			if gap < 8.0:
				AudioManager.play("resvala" if rng.randf() < 0.5 else "golpe_jab", quiet - 3.0, 0.12)
			return


## Colega na pera: séries de compasso firme, pausa curta para sacudir o braço.
func _pear(row: Dictionary, delta: float) -> void:
	var b: RefCounted = row.b
	var pear: Node3D = gym.pears[mini(int(row.post.pear), gym.pears.size() - 1)]
	pear.tick(delta)
	pear.gap = 0.46
	var beats: Array = b.act_data.get("beats", [9.0, 9.0])
	for s in 2:
		beats[s] = float(beats[s]) + delta / 0.46
	b.act_data["beats"] = beats
	b.act_data["ball"] = pear.rest_point()
	row.t = float(row.t) - delta
	if float(row.t) > 0.0:
		return
	if int(row.left) <= 0:
		row.left = rng.randi_range(16, 34)
		row.t = rng.randf_range(1.4, 3.2)
		return
	row.left = int(row.left) - 1
	row.t = 0.46
	var side := (int(row.left) / 2) % 2
	beats[side] = 0.0
	pear.punch(0.9, 1.0 if side == 0 else -1.0)
	var gap := Vector2(b.at).distance_to(view.hero.at) / M
	if gap < 7.0:
		AudioManager.play("contato_couro", -22.0 - gap * 1.4, 0.05)
