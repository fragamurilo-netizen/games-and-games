extends RefCounted
## Academias comerciais e estações de exercício gratuitas nas praças.

var nearest: Dictionary = {}


func outdoor(game: Node) -> Dictionary:
	if not game.get("costa"):
		return {}
	var pos: Vector3 = game.player.global_position
	var cell: CostaVerde.Cell = game.costa.cells.get(CostaVerde.cell_of(pos))
	if cell == null or cell.outdoor_gym.is_empty():
		return {}
	var limit := 1.6 * 1.6
	var result := {}
	for station: Dictionary in cell.outdoor_gym:
		var d := pos.distance_squared_to(station.pos)
		if d < limit:
			result = station
			limit = d
	if not result.is_empty() and game.city.index.building_at(pos).inside:
		return {}
	return result


func find_club(streamer: InteriorStreamer, pos: Vector3) -> Dictionary:
	# A entrada usada no GPS fica na calçada, nunca no centro do imóvel.
	var best := {}
	var limit := INF
	for id: int in streamer.civic.by_id:
		var item: Dictionary = streamer.civic.by_id[id]
		if item.uso != "academia":
			continue
		var bd := streamer.costa.data.building(id)
		if not streamer.supported(bd):
			continue
		var door := CivicService._door(streamer.costa.data, bd)
		var dist := Vector2(door.x - pos.x, door.z - pos.z).length()
		if dist < limit and not streamer.costa.data.is_water(door.x, door.z):
			best = {"nome": item.nome, "local": item.bairro, "porta": door, "metros": dist}
			limit = dist
	return best


func summary(game: Node, metabolism: RefCounted) -> String:
	var body: Dictionary = metabolism.body
	var cfg: Dictionary = metabolism.cfg.academia
	nearest = find_club(game.interiors, game.player.global_position) if game.get("interiors") else {}
	var place := "Nenhuma academia cadastrada por aqui."
	if not nearest.is_empty():
		var hours: Array = DB.interiors.programas.academia.horario
		var fee := "Passe ativo hoje" if int(body.passe) == Clock.day() else "Passe diário R$ %d" % cfg.diaria
		place = "%s  ·  %d m\n%02dh às %02dh  ·  %s" % [nearest.nome, roundi(nearest.metros), hours[0], hours[1], fee]
	var lines := PackedStringArray([place, "", "%.1f kg  ·  Força %d  ·  Fôlego %d" % [body.peso, roundi(body.forca * 100), roundi(body.folego * 100)],
		"Hoje  ·  %d exercícios  ·  %d g de proteína" % [body.sessoes, body.proteina]])
	if not body.historico.is_empty():
		var start: Array = body.historico[0]
		var elapsed := int(body.dia) - int(start[0])
		var span := "Último dia" if elapsed == 1 else "Últimos %d dias" % elapsed
		lines.append("%s  ·  %+.1f kg  ·  %+.1f de força" % [span, body.peso - float(start[1]), 100.0 * (body.forca - float(start[2]))])
	lines.append("")
	var row := ""
	for key in cfg.grupos:
		var entry := "%s  %d" % [cfg.grupos[key], roundi(body.grupos[key] * 100)]
		if row == "":
			row = entry
		else:
			lines.append(row + "      ·      " + entry)
			row = ""
	lines.append("")
	lines.append("Use E no aparelho. O passe vale até a meia-noite. Nas praças o treino é gratuito.")
	lines.append("Coma e durma após o treino para recuperar a musculatura. O saco treina o estilo de luta ativo.")
	return "\n".join(lines)


func route(game: Node) -> String:
	if nearest.is_empty():
		return "Não foi possível localizar a academia."
	game.hud.set_waypoint(nearest.porta)
	return "Rota até " + String(nearest.nome)
