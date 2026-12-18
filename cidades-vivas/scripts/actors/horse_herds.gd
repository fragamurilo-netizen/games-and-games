class_name HorseHerds
extends Node3D
## Cavalos do mapa (cap. 12.2): ficam nos piquetes cercados (com baia, cocho e feno) atrás dos
## sítios, celeiros e casas de campo, sorteados de forma fixa (os mesmos cavalos estão sempre no
## mesmo piquete), com corpo só
## perto da câmera. Também cuida do cavalo do jogador (fica no pasto mais perto do começo e vem
## no assobio) e espanta os cavalos com tiro e barulho (Bus.noise).

const R_CELLS := 1             ## células em volta da câmera com cavalos (3 × 3 = 750 m)
const MAX_HORSES := 48

var game: Node
var costa: CostaVerde
var horses: Array = []           # [Horse]
var mine: Horse                  # o cavalo do jogador
var _by_cell: Dictionary = {}    # Vector2i -> [Horse]
var _t := 0.0
var _biome_ids: Dictionary = {}  # id do bioma -> nome
var _player_home := Vector3.INF
var _player_paddock: Dictionary = {}  # piquete onde o cavalo do jogador mora (vazio = pasto aberto)
static var _cv: CostaVerde


func setup(g: Node, cv: CostaVerde) -> void:
	game = g
	costa = cv
	_cv = cv
	name = "Cavalos"
	if costa:
		var names: Array = costa.data.meta.get("biomas", [])
		for i in names.size():
			if (DB.horses.get("biomas", {}) as Dictionary).has(String(names[i])):
				_biome_ids[i] = String(names[i])
	Bus.noise.connect(_on_noise)


func all_horses() -> Array:
	var out: Array = []
	for h: Horse in horses:
		if is_instance_valid(h):
			out.append(h)
	return out


func nearest(p: Vector3, r: float, mountable_only := false) -> Horse:
	var best: Horse = null
	var bd := r
	for h: Horse in horses:
		if not is_instance_valid(h) or h.mode == Horse.DEAD:
			continue
		if mountable_only and not h.can_mount():
			continue
		var d := h.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = h
	return best


# ------------------------------------------------------------------ o cavalo do jogador

func place_player_horse(start: Vector3) -> void:
	## O cavalo do jogador fica no pasto mais perto do começo da partida (ou ao lado do jogador,
	## quando o mapa grande não está carregado).
	var d: Dictionary = DB.horses.get("jogador", {})
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lk := HorseBuilder.roll(rng, String(d.get("raca", "mangalarga_marchador")), {
		"nome": d.get("nome", "Sereno"), "pelagem": d.get("pelagem", "castanho"), "marca": d.get("marca", "estrela"),
		"cernelha": float(d.get("cernelha", 1.54)), "sela": true, "calcado": 1, "vinculo": float(d.get("vinculo", 0.35))})
	_player_paddock = _nearest_paddock_site(start, 6000.0)
	var home := Vector3.INF
	if not _player_paddock.is_empty():
		home = Vector3(float(_player_paddock["x"]), 0, float(_player_paddock["z"]))
	else:
		home = _nearest_pasture(start, 6000.0)
	_player_home = home
	var at := start + Vector3(4.0, 0, -3.0)
	if home != Vector3.INF and costa:
		costa.preload_around(home, 0)
		at = home
	at.y = _ground_y(at)
	if _player_home != Vector3.INF:
		_player_home.y = at.y
	mine = Horse.new()
	add_child(mine)
	mine.setup(lk, at, rng.randf() * TAU, "jogador")
	mine.home_r = 10.0
	_track(mine)


func player_horse_home() -> Vector3:
	return _player_home


func whistle(who: Node3D) -> String:
	## Assobio (H): o cavalo do jogador vem. Longe demais, chega de fora da tela a galope.
	if mine == null or not is_instance_valid(mine) or mine.mode == Horse.DEAD:
		return "Nenhum cavalo atende."
	if mine.mode == Horse.RIDDEN:
		return ""
	var r := float(DB.horses.get("montaria", {}).get("assobio_raio", 450.0))
	var d := mine.global_position.distance_to(who.global_position)
	if d > r:
		var spot := _arrival_spot(who)
		mine.global_position = spot + Vector3(0, 0.3, 0)
		mine.velocity = Vector3.ZERO
	elif in_paddock(mine.global_position, _player_paddock) and not in_paddock(who.global_position, _player_paddock):
		# está fechado no piquete e quem chamou está fora: sai pela porteira
		var spot := paddock_gate(_player_paddock, 3.0)
		spot.y = _ground_y(spot)
		mine.global_position = spot + Vector3(0, 0.3, 0)
		mine.velocity = Vector3.ZERO
	mine.call_to(who)
	return "%s vem vindo." % mine.display_name


func _arrival_spot(who: Node3D) -> Vector3:
	## De onde o cavalo chega quando estava longe: um ponto a 30–50 m com chão e caminho livre
	## até quem assobiou (sem prédio nem muro no meio); sem nenhum, ao lado de quem chamou.
	var space := get_world_3d().direct_space_state
	var to := who.global_position + Vector3(0, 1.2, 0)
	var back := -who.global_transform.basis.z
	var a0 := atan2(back.x, back.z)
	for dist: float in [48.0, 32.0, 18.0]:
		for i in 12:
			var a := a0 + (float((i + 1) / 2) * (1.0 if i % 2 == 0 else -1.0)) * TAU / 12.0
			var p := who.global_position + Vector3(sin(a), 0, cos(a)) * dist
			var gy := _ground_hit(p)
			if gy == INF or absf(gy - who.global_position.y) > 8.0:
				continue
			p.y = gy
			if Water.depth_at(p.x, p.z) > 0.3:
				continue
			var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), to, 1)
			if space.intersect_ray(q).is_empty():
				return p
	var side := who.global_position + who.global_transform.basis.x * 5.0
	side.y = _ground_y(side)
	return side


# ------------------------------------------------------------------ manadas

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or costa == null or game.camera == null:
		return
	_t = 1.0
	var focus: Vector3 = game.camera.focus
	var c0 := CostaVerde.cell_of(focus)
	var want: Dictionary = {}
	for dz in range(-R_CELLS, R_CELLS + 1):
		for dx in range(-R_CELLS, R_CELLS + 1):
			want[c0 + Vector2i(dx, dz)] = true
	for k: Vector2i in want:
		if not _by_cell.has(k) and costa.cells.has(k) and horses.size() < MAX_HORSES:
			_by_cell[k] = _spawn_cell(k)
	for k: Vector2i in _by_cell.keys():
		if want.has(k):
			continue
		if absi(k.x - c0.x) > R_CELLS + 1 or absi(k.y - c0.y) > R_CELLS + 1:
			for h: Horse in _by_cell[k]:
				if is_instance_valid(h) and h.mode != Horse.RIDDEN and h != mine:
					horses.erase(h)
					h.queue_free()
			_by_cell.erase(k)


func _cell_rng(k: Vector2i) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(k.x, k.y, 9113))
	return r


func _spawn_cell(k: Vector2i) -> Array:
	## Cavalos ficam nos piquetes cercados das fazendas, sítios e casas de campo (Wilds), cada
	## um com a sua baia, e não soltos no meio do pasto.
	var out: Array = []
	if costa.data.wilds == null:
		return out
	for s: Dictionary in costa.data.wilds.sites_in_cell(k.x, k.y):
		if s["tipo"] != "piquete" or costa.data.wilds.home_cell(s) != k:
			continue
		var r := RandomNumberGenerator.new()
		r.seed = int(s["semente"]) * 13 + 5
		var bas := Basis(Vector3.UP, float(s["rot"]))
		var c := Vector3(float(s["x"]), 0, float(s["z"]))
		var hw := float(s["w"]) * 0.5 - 3.0
		var hd := float(s["d"]) * 0.5 - 3.0
		var bname: String = _biome_ids.get(costa.data.biome_at(c.x, c.z), "pasto")
		var bd: Dictionary = (DB.horses.get("biomas", {}) as Dictionary).get(bname, (DB.horses.get("biomas", {}) as Dictionary).get("pasto", {}))
		var breed := _pick_breed(r, bd.get("racas", {"srd": 1}))
		for i in int(s["cavalos"]):
			if horses.size() >= MAX_HORSES:
				break
			var p := c + bas * Vector3(r.randf_range(-hw, hw), 0, r.randf_range(-hd + 4.0, hd))
			p.y = _ground_y(p)
			var b2 := breed if r.randf() < 0.7 else _pick_breed(r, bd.get("racas", {"srd": 1}))
			var lk := HorseBuilder.roll(r, b2, {"sela": i == 0 and r.randf() < float(DB.horses.get("selados_chance", 0.25))})
			var h := Horse.new()
			add_child(h)
			h.setup(lk, p, r.randf() * TAU)
			h.home = c
			h.home_r = maxf(minf(hw, hd) * 0.8, 4.0)
			_track(h)
			out.append(h)
	return out


func _find_spot(r: RandomNumberGenerator, x0: float, z0: float, bi: int) -> Vector3:
	for tries in 12:
		var p := Vector3(x0 + r.randf_range(20, WorldData.CELL - 20), 0, z0 + r.randf_range(20, WorldData.CELL - 20))
		if costa.data.biome_at(p.x, p.z) != bi:
			continue
		if costa.data.flags_at(p.x, p.z) & (WorldData.F_VIA | WorldData.F_AGUA | WorldData.F_URB) != 0:
			continue
		if costa.data.height(p.x, p.z) <= costa.data.sea_level + 0.5:
			continue
		return p
	return Vector3.INF


func _pick_breed(r: RandomNumberGenerator, weights: Dictionary) -> String:
	var tot := 0.0
	for k: String in weights:
		tot += float(weights[k])
	var x := r.randf() * tot
	for k: String in weights:
		x -= float(weights[k])
		if x <= 0.0:
			return k
	return weights.keys()[0]


func _nearest_pasture(from: Vector3, max_r: float) -> Vector3:
	if costa == null:
		return Vector3.INF
	var pasto := WorldData.PASTO
	var step := 40.0
	var ring := 1
	while ring * step < max_r:
		var n := ring * 8
		for i in n:
			var a := TAU * float(i) / float(n)
			var p := from + Vector3(cos(a), 0, sin(a)) * ring * step
			if _open_pasture(p, pasto):
				return p
		ring += 1
	return Vector3.INF


func _nearest_paddock_site(from: Vector3, max_r: float) -> Dictionary:
	if costa == null or costa.data.wilds == null:
		return {}
	var best: Dictionary = {}
	var bd := max_r
	for s: Dictionary in costa.data.wilds.sites_near(from, max_r, "piquete"):
		var p := Vector3(float(s["x"]), 0, float(s["z"]))
		var d := p.distance_to(Vector3(from.x, 0, from.z))
		if d < bd:
			bd = d
			best = s
	return best


func nearest_paddock_with_horses(from: Vector3, max_r: float) -> Dictionary:
	## O piquete com cavalos mais perto (fora o do cavalo do jogador).
	if costa == null or costa.data.wilds == null:
		return {}
	var best: Dictionary = {}
	var bd := max_r
	for s: Dictionary in costa.data.wilds.sites_near(from, max_r, "piquete"):
		if int(s.get("cavalos", 0)) <= 0 or s == _player_paddock:
			continue
		var d := Vector3(float(s["x"]), 0, float(s["z"])).distance_to(Vector3(from.x, 0, from.z))
		if d < bd:
			bd = d
			best = s
	return best


static func in_paddock(p: Vector3, s: Dictionary) -> bool:
	if s.is_empty():
		return false
	var l := Basis(Vector3.UP, float(s["rot"])).inverse() * (Vector3(p.x, 0, p.z) - Vector3(float(s["x"]), 0, float(s["z"])))
	return absf(l.x) < float(s["w"]) * 0.5 and absf(l.z) < float(s["d"]) * 0.5


static func paddock_gate(s: Dictionary, out := 0.0) -> Vector3:
	## Meio da porteira (lado +Z local do piquete), `out` metros para fora.
	return Vector3(float(s["x"]), 0, float(s["z"])) + Basis(Vector3.UP, float(s["rot"])) * Vector3(0, 0, float(s["d"]) * 0.5 + out)


func open_pasture_near(from: Vector3, max_r: float) -> Vector3:
	## Pasto aberto (sem cerca, via nem água em volta) para soltar o cavalo a galope.
	return _nearest_pasture(from, max_r)


func _open_pasture(p: Vector3, pasto: int) -> bool:
	## Pasto de verdade: o ponto e quase toda a volta (9 pontos a cada 40 m) são pasto aberto e
	## quase plano (dá para galopar sem dar de cara com o morro).
	if costa.in_handmade_slice(p) or costa.data.height(p.x, p.z) <= costa.data.sea_level + 1.0:
		return false
	var ok := 0
	var hmin := INF
	var hmax := -INF
	for dz in [-40.0, 0.0, 40.0]:
		for dx in [-40.0, 0.0, 40.0]:
			var q := p + Vector3(dx, 0, dz)
			var h := costa.data.height(q.x, q.z)
			hmin = minf(hmin, h)
			hmax = maxf(hmax, h)
			if costa.data.biome_at(q.x, q.z) == pasto and costa.data.flags_at(q.x, q.z) & (WorldData.F_VIA | WorldData.F_AGUA | WorldData.F_URB) == 0:
				ok += 1
	return ok >= 8 and hmax - hmin < 8.0 and costa.data.biome_at(p.x, p.z) == pasto


static func ground_at(world: World3D, p: Vector3) -> float:
	## Chão de terra (não telhado nem copa de árvore) com colisão no ponto, ou INF se ali ainda
	## não tem chão montado. Sem o mapa grande, o primeiro chão embaixo.
	var space := world.direct_space_state
	var gh := _cv.ground_height(p.x, p.z) if _cv and not _cv.in_handmade_slice(p) else NAN
	var top := (gh if not is_nan(gh) else p.y) + 60.0
	for i in 6:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top, p.z), Vector3(p.x, top - 140.0, p.z), 1)
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			return INF
		var y := (hit["position"] as Vector3).y
		if is_nan(gh) or absf(y - gh) < 1.6:
			return y + 0.05
		top = y - 0.05
	return INF


func _ground_hit(p: Vector3) -> float:
	return ground_at(get_world_3d(), p)


func _ground_y(p: Vector3) -> float:
	var y := _ground_hit(p)
	if y != INF:
		return y
	return (costa.ground_height(p.x, p.z) if costa else p.y) + 0.1


func _track(h: Horse) -> void:
	horses.append(h)
	h.hurt_by_player.connect(func(_h: Horse, at: Vector3) -> void:
		if game and game.crime:
			game.crime.commit("maus_tratos_animal", at))


# ------------------------------------------------------------------ susto

func _on_noise(pos: Vector3, radius: float, kind: String, _source: Node) -> void:
	var cfg_r := float(DB.horses.get("montaria", {}).get("susto_raio_tiro", 45.0))
	var r := maxf(radius, cfg_r) if kind == "disparo" or kind == "explosao" else radius
	for h: Horse in horses:
		if not is_instance_valid(h):
			continue
		var d := h.global_position.distance_to(pos)
		if d < r:
			h.spook(pos, 1.6 - d / r)
