class_name Wildlife
extends Node3D
## Bichos do mapa de Costa Verde (data/animais.json): sorteados por célula de 250 m em volta da
## câmera, pelo bioma (densidade por km²), perto da água (capivara, jacaré, garça) e em volta dos
## lugares do campo (galinhas e cachorros nas casas de campo e povoados). Corpo só perto do
## jogador; longe, some. Tiro e barulho espantam (Bus.noise). Matar bicho silvestre protegido é
## crime ambiental; matar bicho de criação, maus-tratos. Bicho morto pode ser carneado.

var game: Node
var costa: CostaVerde
var rules: Dictionary = {}
var animals: Array = []                # [Animal]
var _by_cell: Dictionary = {}          # Vector2i -> [Animal]
var _t := 0.0
var _biome_names: Array = []


func setup(g: Node, cv: CostaVerde) -> void:
	game = g
	costa = cv
	name = "Bichos"
	rules = DB.animals.get("regras", {})
	if costa:
		_biome_names = costa.data.meta.get("biomas", [])
	Bus.noise.connect(_on_noise)


func player_node() -> Node3D:
	return game.player if game and game.get("player") else null


func _process(delta: float) -> void:
	if costa == null or game == null or game.camera == null:
		return
	var pl: Node3D = player_node()
	var pp: Vector3 = pl.global_position if pl else game.camera.focus
	var fast := false
	if pl and pl.get("mode") != null and int(pl.get("mode")) == Player.DRIVE:
		fast = true
	for a: Animal in animals:
		if is_instance_valid(a):
			a.tick(delta, pp, fast)
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	var c0 := CostaVerde.cell_of(game.camera.focus)
	var rc := int(rules.get("raio_celulas", 1))
	var want := {}
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			want[c0 + Vector2i(dx, dz)] = true
	for k: Vector2i in want:
		if not _by_cell.has(k) and costa.cells.has(k) and animals.size() < int(rules.get("max_bichos", 70)):
			_by_cell[k] = _spawn_cell(k)
	for k: Vector2i in _by_cell.keys():
		if absi(k.x - c0.x) > rc + 1 or absi(k.y - c0.y) > rc + 1:
			for a: Animal in _by_cell[k]:
				if is_instance_valid(a):
					animals.erase(a)
					a.queue_free()
			_by_cell.erase(k)


# ------------------------------------------------------------------ sorteio

func spawn_cell_now(k: Vector2i) -> Array:
	## Para testes: sorteia a célula já.
	if not _by_cell.has(k):
		_by_cell[k] = _spawn_cell(k)
	return _by_cell[k]


func _spawn_cell(k: Vector2i) -> Array:
	var out: Array = []
	var data := costa.data
	if data.pa_rect.grow(300.0).intersects(Rect2(k.x * WorldData.CELL, k.y * WorldData.CELL, WorldData.CELL, WorldData.CELL)):
		return out
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(k.x, k.y, 5521))
	var x0 := k.x * WorldData.CELL
	var z0 := k.y * WorldData.CELL
	# quanto da célula é de cada bioma (16 amostras), e se tem água perto
	var hist := {}
	var water := 0
	for i in 16:
		var px := x0 + (float(i % 4) + 0.5) * WorldData.CELL / 4.0
		var pz := z0 + (float(i / 4) + 0.5) * WorldData.CELL / 4.0
		var fl := data.flags_at(px, pz)
		if fl & WorldData.F_URB:
			continue
		if fl & WorldData.F_AGUA or data.biome_at(px, pz) == WorldData.LEITO:
			water += 1
			continue
		var bn := String(_biome_names[data.biome_at(px, pz)]) if data.biome_at(px, pz) < _biome_names.size() else ""
		hist[bn] = int(hist.get(bn, 0)) + 1
	var ponds: Array = []
	if data.wilds:
		for s: Dictionary in data.wilds.sites_in_cell(k.x, k.y):
			if s["tipo"] == "lagoa":
				ponds.append(s)
	if not ponds.is_empty():
		water += 3
	var km2 := WorldData.CELL * WorldData.CELL / 1e6
	var specs: Dictionary = DB.animals.get("especies", {})
	for id: String in specs:
		var sd: Dictionary = specs[id]
		var dens: Dictionary = sd.get("por_km2", {})
		var expect := 0.0
		for bn: String in dens:
			if bn == "agua":
				expect += float(dens[bn]) * km2 * minf(float(water) / 4.0, 1.0)
			else:
				expect += float(dens[bn]) * km2 * float(hist.get(bn, 0)) / 16.0
		var groups := int(expect) + (1 if r.randf() < fposmod(expect, 1.0) else 0)
		for gi in groups:
			var c := _find_spot(r, x0, z0, sd, ponds)
			if c == Vector3.INF:
				continue
			out.append_array(_group(r, id, sd, c, 24.0 if String(sd.get("jeito", "")) != "pastador" else 40.0))
	# zoológico: cada recinto com a espécie dele, presa no cercado
	if data.wilds:
		for s: Dictionary in data.wilds.sites_in_cell(k.x, k.y):
			if String(s.get("modelo", "")) != "zoologico" or not s.has("eixo"):
				continue
			for pen: Array in BigPlaces.zoo_pens(s):
				var cw := BigPlaces.to_world(s, float(pen[0]), float(pen[1]))
				if CostaVerde.cell_of(Vector3(cw.x, 0, cw.y)) != k or not specs.has(String(pen[4])):
					continue
				var keep := minf(float(pen[2]), float(pen[3])) * 0.5 - 4.0
				var got := _group(r, String(pen[4]), specs[String(pen[4])], Vector3(cw.x, 0, cw.y), keep * 0.5)
				for a: Animal in got:
					a.captive = true
					a.home_r = keep
				out.append_array(got)
	# em volta dos lugares do campo: criação
	if data.wilds:
		for s: Dictionary in data.wilds.sites_in_cell(k.x, k.y):
			if data.wilds.home_cell(s) != k or s.get("grande", false):
				continue
			for id: String in specs:
				var lug: Dictionary = (specs[id] as Dictionary).get("lugares", {})
				if not lug.has(String(s["tipo"])) or r.randf() > float(lug[String(s["tipo"])]):
					continue
				var c := Vector3(float(s["x"]), 0, float(s["z"]))
				if s["tipo"] == "povoado" and not (s["casas"] as Array).is_empty():
					var h: Dictionary = s["casas"][r.randi() % (s["casas"] as Array).size()]
					c = Vector3(float(h["x"]), 0, float(h["z"])) + Vector3(r.randf_range(-8, 8), 0, r.randf_range(-8, 8))
				else:
					c += Vector3(r.randf_range(-10, 10), 0, r.randf_range(-10, 10))
				out.append_array(_group(r, id, specs[id], c, 12.0))
	return out


func _find_spot(r: RandomNumberGenerator, x0: float, z0: float, sd: Dictionary, ponds: Array) -> Vector3:
	var dens: Dictionary = sd.get("por_km2", {})
	var near_water := dens.has("agua") and dens.size() == 1
	if near_water and not ponds.is_empty():
		var s: Dictionary = ponds[r.randi() % ponds.size()]
		var a := r.randf() * TAU
		return Vector3(float(s["x"]), 0, float(s["z"])) + Vector3(cos(a), 0, sin(a)) * float(s["r"]) * r.randf_range(1.1, 1.6)
	for tries in 12:
		var p := Vector3(x0 + r.randf_range(15, WorldData.CELL - 15), 0, z0 + r.randf_range(15, WorldData.CELL - 15))
		var fl := costa.data.flags_at(p.x, p.z)
		if fl & (WorldData.F_URB | WorldData.F_VIA):
			continue
		if costa.data.height(p.x, p.z) <= costa.data.sea_level + 0.4:
			continue
		if near_water:
			var wet := false
			for o: Vector2 in [Vector2(30, 0), Vector2(-30, 0), Vector2(0, 30), Vector2(0, -30)]:
				if costa.data.flags_at(p.x + o.x, p.z + o.y) & WorldData.F_AGUA or costa.data.biome_at(p.x + o.x, p.z + o.y) in [WorldData.LEITO, WorldData.MANGUE]:
					wet = true
			if not wet:
				continue
		elif fl & WorldData.F_AGUA:
			continue
		return p
	return Vector3.INF


func _group(r: RandomNumberGenerator, id: String, sd: Dictionary, c: Vector3, spread: float) -> Array:
	var out: Array = []
	var g: Array = sd.get("grupo", [1, 1])
	var n := r.randi_range(int(g[0]), int(g[1]))
	var variant := r.randi()
	var gid := r.randi()
	for i in n:
		if animals.size() >= int(rules.get("max_bichos", 70)):
			break
		var p := c + Vector3(r.randf_range(-spread, spread), 0, r.randf_range(-spread, spread)) * (0.3 if n > 1 else 0.0)
		if not walkable(p, sd.get("nada", false)):
			p = c
		p.y = ground_y(p, sd.get("nada", false))
		var a := Animal.new()
		add_child(a)
		a.setup(self, id, variant + (i if r.randf() < 0.4 else 0), p, r.randi())
		a.home = Vector3(c.x, 0, c.z)
		a.home_r = spread
		a.group_id = gid
		animals.append(a)
		out.append(a)
	return out


# ------------------------------------------------------------------ chão e água

func ground_y(p: Vector3, swims: bool) -> float:
	var y := costa.data.height(p.x, p.z)
	if swims:
		var w := FishWater.sample(p.x, p.z) if costa else {}
		if not w.is_empty():
			return maxf(y, float(w["nivel"]) - 0.35)
	return y


func walkable(p: Vector3, swims: bool) -> bool:
	var fl := costa.data.flags_at(p.x, p.z)
	if fl & WorldData.F_URB:
		return false
	if swims:
		return true
	if fl & WorldData.F_AGUA:
		return false
	if costa.data.wilds and not costa.data.wilds.in_pond(p.x, p.z).is_empty():
		return false
	return costa.data.height(p.x, p.z) > costa.data.sea_level + 0.2


# ------------------------------------------------------------------ consultas

func near(p: Vector3, radius: float, alive_only := true) -> Array:
	var out: Array = []
	for a: Animal in animals:
		if is_instance_valid(a) and (not alive_only or not a.is_dead()) and a.global_position.distance_to(p) <= radius:
			out.append(a)
	return out


func prey_near(hunter: Animal, radius: float) -> Animal:
	var list: Array = hunter.def.get("presas", [])
	var best: Animal = null
	var bd := radius
	for a: Animal in animals:
		if not is_instance_valid(a) or a == hunter or a.is_dead() or not a.sp_id in list:
			continue
		var d := a.position.distance_to(hunter.position)
		if d < bd:
			bd = d
			best = a
	return best


func dead_near(p: Vector3, radius: float) -> Animal:
	for a: Animal in animals:
		if is_instance_valid(a) and a.is_dead() and not a.carved and a.position.distance_to(p) <= radius:
			return a
	return null


func bite_player(a: Animal, dmg: float) -> void:
	var pl := player_node()
	if pl == null or not pl.has_method("hurt"):
		return
	if pl.get("mode") != null and int(pl.get("mode")) in [Player.DRIVE, Player.TAXI]:
		return
	pl.call("hurt", dmg, a.global_position)
	if game.hud:
		game.hud.toast("%s atacou você!" % a.display_name, "crime")


func on_death(a: Animal, by_player: bool) -> void:
	if not by_player or game == null or game.get("crime") == null or game.crime == null:
		return
	if a.def.get("domestico", false):
		game.crime.commit("maus_tratos_animal", a.global_position)
	elif a.def.get("protegido", false):
		game.crime.commit(String(rules.get("crime_protegido", "caca_ilegal")), a.global_position)


func carve(a: Animal, into: Array) -> String:
	## Carneia o bicho morto: a carne vai para a caixa de isopor (vende com o peixe).
	if a.carved:
		return ""
	a.carved = true
	var kg := float(a.def.get("carne", 0)) * randf_range(0.8, 1.15)
	if kg <= 0.0:
		return "Não dá para aproveitar a carne de %s." % a.display_name.to_lower()
	var valor := int(round(kg * float(a.def.get("preco_kg", 10))))
	into.append({"id": "carne_" + a.sp_id, "nome": "Carne de %s" % a.display_name.to_lower(), "kg": kg, "valor": valor})
	return "Carneou: %s kg de carne de %s (vale uns R$ %d)." % [String.num(kg, 1).replace(".", ","), a.display_name.to_lower(), valor]


func melee(attacker: Node3D, reach: float, dmg: float) -> Animal:
	## Golpe do jogador: acerta o bicho à frente.
	var fwd := attacker.global_transform.basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	for a: Animal in animals:
		if not is_instance_valid(a) or a.is_dead():
			continue
		var d := a.global_position - attacker.global_position
		d.y = 0
		if d.length() < reach + float(a.body.get_meta("raio", 0.5)) and d.normalized().dot(fwd) > 0.4:
			a.hit(dmg, attacker.global_position, attacker)
			return a
	return null


func _on_noise(pos: Vector3, radius: float, kind: String, source: Node) -> void:
	if source is Animal:
		return
	var r := maxf(radius, float(rules.get("susto_tiro", 70.0))) if kind in ["disparo", "explosao"] else radius
	for a: Animal in animals:
		if not is_instance_valid(a):
			continue
		var d := a.global_position.distance_to(pos)
		if d < r:
			a.scare(pos, 1.6 - d / r)
