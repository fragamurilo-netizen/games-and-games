class_name SaveGame
extends RefCounted
## Partida em JSON versionado (user://save/partida.json). Guarda o jogador, o relógio, o
## dinheiro, as estrelas, as armas, as missões, o celular, as habilidades dos minijogos e
## quem morreu ou ficou ferido. Morador que não mudou volta da semente da casa: a ficha
## só é gravada quando a vida dele saiu do gerado.

const PATH := "user://save/partida.json"
const VERSION := 1
const SYSTEMS := {
	"crime": "emergencias", "consequences": "consequencias", "outings": "role",
	"family": "familia", "college": "faculdade", "careers": "carreira", "grooming": "cuidados",
	"race": "corridas"
}


static func write(game: Node) -> bool:
	var data := capture(game)
	return write_data(data)


static func write_data(data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute("user://save")
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	Bus.game_saved.emit()
	return true


static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


static func capture(game: Node) -> Dictionary:
	var p: Player = game.player if "player" in game else null
	var data := {
		"versao": VERSION,
		"perfil": game.profile.duplicate(true) if "profile" in game else {},
		"relogio": Clock.minutes,
		"dinheiro": Game.money,
		"estrelas": Game.wanted,
		"jogador": {},
		"missoes": {},
		"celular": {},
		"minijogos": {},
		"mundo": {"mortos": [], "feridos": []},
	}
	if p:
		var armas := {}
		for wid: String in p.weapons:
			var w: Weapon = p.arsenal.get(wid)
			armas[wid] = w.mag if w else 0
		var feet := p.global_position
		# Na recarga o veículo volta à vaga. O personagem reaparece do lado
		# da porta, fora da colisão da carroceria.
		if p.mode == Player.DRIVE and p.vehicle and game.get("household") and p.vehicle in game.household.market.fleet:
			var step := p._car_exit(p.vehicle) if p.vehicle.def.classe == "carro" else Vector3.INF
			feet = step if step.is_finite() else p.vehicle.exit_point() + Vector3.UP * 0.3
		data["jogador"] = {
			"x": feet.x, "y": feet.y, "z": feet.z,
			"yaw": p.rotation.y, "vida": p.health, "arma": p.weapon,
			"luta": p.fighter.snapshot(),
			"armas": armas, "reserva": p.reserve.duplicate(), "bolsa": p.bag.duplicate(),
		}
	if "missions" in game and game.missions:
		data["missoes"] = game.missions.snapshot()
	if "phone" in game and game.phone:
		data["celular"] = game.phone.snapshot()
	if "minigames" in game and game.minigames:
		data["minijogos"] = game.minigames.snapshot()
	if game.get("daily"):
		data["cotidiano"] = game.daily.snapshot()
	if game.get("household"):
		data["patrimonio"] = game.household.snapshot()
	for key in SYSTEMS:
		var service = game.get(key)
		if service and service.has_method("snapshot"):
			data[SYSTEMS[key]] = service.snapshot()
	if Weather.current:
		data["clima"] = Weather.current.snapshot()
	_world(game, data["mundo"])
	return data


static func restore(game: Node) -> bool:
	var data := read()
	if data.is_empty() or int(data.get("versao", 0)) != VERSION:
		return false
	apply(game, data)
	return true


static func apply(game: Node, data: Dictionary) -> void:
	Clock.minutes = float(data.get("relogio", Clock.minutes))
	Game.money = int(data.get("dinheiro", Game.money))
	Game.wanted = clampi(int(data.get("estrelas", Game.wanted)), 0, 5)
	if game.get("crime"):
		game.crime.wanted = Game.wanted
	Bus.money_changed.emit(Game.money)
	Bus.wanted_changed.emit(Game.wanted)
	var jp: Dictionary = data.get("jogador", {})
	var p: Player = game.player if "player" in game else null
	if p and jp.has("x"):
		p.fighter.restore(jp.get("luta", {}))
		if p.mode == Player.DRIVE and p.vehicle and game.get("household") and p.vehicle in game.household.market.fleet:
			p.release_for_teleport()
		p.global_position = Vector3(float(jp["x"]), float(jp["y"]), float(jp["z"]))
		p.rotation.y = float(jp.get("yaw", p.rotation.y))
		p.health = float(jp.get("vida", p.health))
		p.bag = (jp.get("bolsa", []) as Array).duplicate()
		var armas: Dictionary = jp.get("armas", {})
		for wid: String in armas:
			p.give_weapon(wid, false)
			var w: Weapon = p.arsenal.get(wid)
			if w:
				w.mag = int(armas[wid])
		p.reserve = (jp.get("reserva", {}) as Dictionary).duplicate()
		if String(jp.get("arma", "")) in p.weapons:
			p.weapon = String(jp["arma"])
			p.refresh_weapon()
		if "profile" in game and data.has("perfil") and game.profile != data.perfil:
			game.profile = data.perfil.duplicate(true)
			if game.profile.has("aparencia") and not game.profile.aparencia.is_empty():
				p.looks = game.profile.aparencia.duplicate(true)
				p.refresh_body()
			if game.get("hud") and game.hud.dialogue:
				game.hud.dialogue.set_profile(game.profile)
	if "missions" in game and game.missions:
		game.missions.restore(data.get("missoes", {}))
	if "phone" in game and game.phone:
		game.phone.restore(data.get("celular", {}))
	if "minigames" in game and game.minigames:
		game.minigames.restore(data.get("minijogos", {}))
	_restore_world(game, data.get("mundo", {}))
	if game.get("daily"):
		game.daily.restore(data.get("cotidiano", {}))
	if game.get("household"):
		game.household.restore(data.get("patrimonio", {}))
	if Weather.current:
		Weather.current.restore(data.get("clima", {}))
	for key in SYSTEMS:
		var service = game.get(key)
		if service and service.has_method("restore"):
			service.restore(data.get(SYSTEMS[key], {}))


static func _world(game: Node, into: Dictionary) -> void:
	var lists: Array = []
	if "sim" in game and game.sim and game.sim.people:
		lists.append(game.sim.people)
	if "region" in game and game.region and game.region.by_id:
		for id in game.region.by_id:
			lists.append([game.region.by_id[id]])
	var seen := {}
	for group in lists:
		for person: Person in group:
			if person == null or seen.has(person.id):
				continue
			seen[person.id] = true
			if not person.alive():
				(into["mortos"] as Array).append(person.id)
			elif person.health < 100.0:
				(into["feridos"] as Array).append({"id": person.id, "vida": person.health})


static func _restore_world(game: Node, mundo: Dictionary) -> void:
	for id in mundo.get("mortos", []):
		var person := _person(game, int(id))
		if person:
			person.health = 0.0
			person.state = Person.DEAD
	for row in mundo.get("feridos", []):
		var person := _person(game, int(row.get("id", -1)))
		if person and person.alive():
			person.health = float(row.get("vida", person.health))


static func _person(game: Node, id: int) -> Person:
	if "sim" in game and game.sim:
		for person: Person in game.sim.people:
			if person.id == id:
				return person
	if "region" in game and game.region and game.region.by_id.has(id):
		return game.region.by_id[id]
	return null
