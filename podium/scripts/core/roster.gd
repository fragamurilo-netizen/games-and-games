class_name Roster
extends RefCounted
## Escolhe os países e atletas de cada prova.


static func event(id: String) -> Dictionary:
	for e: Dictionary in DB.sports:
		if e["id"] == id:
			return e
	return {}


## Lista de competidores: o do jogador primeiro. sd fixa os nomes (mesma edição dos jogos, mesmos atletas).
static func make(ev: Dictionary, mine: String, sd: int, custom := {}) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(ev["id"]) + str(sd))
	var n := int(ev.get("n", 8))
	var forte := str(ev.get("forte", ""))
	var pool: Array = []
	for c: Dictionary in DB.countries:
		if c["cod"] == mine:
			continue
		var w := float(c["nivel"]) + (6.0 if forte in c["fortes"] else 0.0) + rng.randf() * 3.0
		pool.append([w * rng.randf_range(0.55, 1.0), c["cod"]])
	pool.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out: Array = [person(ev, mine, sd)]
	out[0]["eu"] = true
	if not custom.is_empty():
		out[0].merge(custom, true)
	for i in mini(n - 1, pool.size()):
		out.append(person(ev, pool[i][1], sd))
	if ev.get("time", false):
		for p: Dictionary in out:
			p["time"] = Person.country(p["pais"])["nome"]
	return out


static func person(ev: Dictionary, cod: String, sd: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s|%s|%d" % [ev["id"], cod, sd])
	var sx := str(ev.get("sexo", "m"))
	if sx == "x":
		sx = "m" if rng.randf() < 0.5 else "f"
	return Person.create(cod, sx, str(ev.get("corpo", "leve")), rng, str(ev.get("forte", "")), str(ev.get("id", "")))


## Companheiros de equipe de p (mesmo país). sexos: lista opcional.
static func mates(p: Dictionary, n: int, tipo: String, sexos: Array = []) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(p["semente"])
	var out: Array = []
	for i in n:
		var q := Person.create(p["pais"], sexos[i] if i < sexos.size() else p["sexo"], tipo, rng,
			str(p.get("modalidade", "")), str(p.get("prova_id", "")))
		q["eu"] = p["eu"]
		q["forca"] = p["forca"]
		q["num"] = 2 + i * 3 + rng.randi() % 3
		out.append(q)
	return out


## Resultado simulado de uma prova que o jogador não disputou: países em ordem.
static func simulate(ev: Dictionary, sd: int, mine := "") -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("sim%s%d" % [ev["id"], sd])
	var ps := make(ev, mine if mine != "" else "BRA", sd)
	if mine == "":
		ps[0]["eu"] = false
	var rows: Array = []
	for p: Dictionary in ps:
		rows.append({"p": p, "valor": float(p["forca"]) + rng.randfn(0.0, 0.09), "txt": ""})
	return Sport.rank(rows)
