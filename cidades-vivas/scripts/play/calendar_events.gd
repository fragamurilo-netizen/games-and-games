extends RefCounted
## Mostras municipais anuais, feriados fixos ou móveis e bilheteria do setor
## gastronômico. A mesma praça serve ao GPS, à bilheteria e à agenda dos moradores.

var game: Node
var cfg: Dictionary
var season := preload("res://scripts/play/season.gd").new()
var tickets: Dictionary
var venues: Dictionary
var _week: Dictionary
var _cache: Dictionary
var _base := 0


func setup(g: Node) -> void:
	game = g
	cfg = DB._read("events.json", {})
	season.rules = cfg.estadual
	_base = Time.get_unix_time_from_datetime_dict(Clock.date()) - Clock.day() * 86400
	if not game.costa:
		return
	var data: WorldData = game.costa.data
	for city: Dictionary in data.meta.cidades:
		if not cfg.cidades.has(city.id):
			continue
		var center := DB.v3(city.c)
		var dist := INF
		for a: Dictionary in data.meta.areas:
			# "bairro" conta de 1 (0 = fora de bairro), como em WorldData.building_district
			if a.tipo != "praca" or int(a.bairro) <= 0 or int(a.bairro) > data.districts.size():
				continue
			var district: Dictionary = data.districts[int(a.bairro) - 1]
			var point := DB.v3(a.c)
			if district.cidade != city.nome or point.distance_to(center) >= dist:
				continue
			dist = point.distance_to(center)
			point.y = data.height(point.x, point.z)
			venues[city.id] = {"nome": city.nome, "bairro": district.nome, "pos": point,
				"raio": minf(float(a.w), float(a.d)) * 0.34}


func now() -> int:
	return _base + floori(Clock.minutes * 60.0)


static func _easter(year: int) -> int:
	# Cômputo gregoriano de Meeus, Jones e Butcher.
	var a := year % 19
	var b := floori(year / 100.0)
	var c := year % 100
	var f := floori((b + 8) / 25.0)
	var g := floori((b - f + 1) / 3.0)
	var h := (19 * a + b - floori(b / 4.0) - g + 15) % 30
	var l := (32 + 2 * (b % 4) + 2 * floori(c / 4.0) - h - c % 4) % 7
	var m := floori((a + 11 * h + 22 * l) / 451.0)
	var t := h + l - 7 * m + 114
	return Time.get_unix_time_from_datetime_dict({"year": year, "month": floori(t / 31.0), "day": t % 31 + 1})


func holiday(day: int) -> String:
	var stamp := _base + day * 86400
	var d := Time.get_date_dict_from_unix_time(stamp)
	var key := "%02d-%02d" % [d.month, d.day]
	if d.year % 2 == 0 and d.month == 10 and d.weekday == 0 and d.day <= 7:
		return String(cfg.eleicoes)
	var delta := roundi((stamp - _easter(int(d.year))) / 86400.0)
	return String(cfg.moveis.get(str(delta), cfg.feriados.get(key, "")))


func month(year: int, number: int) -> Array:
	var key := year * 100 + number
	if _cache.has(key):
		return _cache[key]
	var entries: Array = []
	var first := Time.get_unix_time_from_datetime_dict({"year": year, "month": number, "day": 1})
	var sat := 8 + posmod(6 - int(Time.get_date_dict_from_unix_time(first).weekday), 7)
	var i := 0
	for id: String in venues:
		var place: Dictionary = venues[id]
		var dates: Dictionary = cfg.datas.get(id, {})
		var date := int(dates.get(str(number), sat + (i % 2) * 7))
		i += 1
		var day := roundi((first - _base) / 86400.0) + date - 1
		entries.append({"id": "%s_%d" % [id, key], "dia": day, "nome": cfg.cidades[id][number - 1],
			"local": place, "preco": int(cfg.precos[number - 1]), "data": "%02d/%02d" % [date, number]})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dia < b.dia)
	if _cache.size() >= 6:
		_cache.clear()
	_cache[key] = entries
	return entries


func agenda() -> Array:
	var d := Clock.date()
	var next := month(int(d.year) + (1 if d.month == 12 else 0), d.month % 12 + 1)
	var nearby: Array = []
	for evt: Dictionary in month(d.year, d.month) + next:
		if evt.dia > Clock.day() or (evt.dia == Clock.day() and Clock.hour() < int(cfg.fim)):
			nearby.append(evt)
	return nearby


func program(day: int) -> Array:
	if _week.has(day):
		return _week[day]
	var d := Time.get_date_dict_from_unix_time(_base + day * 86400)
	if _week.size() >= 7:
		_week.clear()
	_week[day] = month(d.year, d.month).filter(func(e: Dictionary) -> bool: return e.dia == day)
	return _week[day]


func outing(p: Person, day: int, home: Vector3) -> Dictionary:
	var events := program(day)
	if events.is_empty() or not p.is_adult():
		return {}
	var seed_ := posmod(hash(day * 73 + p.id * 1823), 100000)
	if seed_ % 100 >= int(float(cfg.adesao) * 100):
		return {}
	for evt: Dictionary in events:
		var center: Vector3 = evt.local.pos
		if home.distance_squared_to(center) > float(cfg.raio_publico) ** 2:
			continue
		var angle := float(seed_) * 2.39996
		var at := center + Vector3(cos(angle), 0, sin(angle)) * float(evt.local.raio) * (0.2 + (seed_ % 19) * 0.04)
		at.y = game.costa.data.height(at.x, at.z)
		return {"pos": at, "centro": center, "nome": evt.nome, "rotulo": evt.nome, "dentro": false,
			"faz": "praca", "inicio": int(cfg.inicio) * 60 + (seed_ % 83), "duracao": 75 + (seed_ % 60)}
	return {}


func news() -> String:
	var lines := PackedStringArray([Clock.long_label(), ""])
	if Weather.current:
		lines.append(Weather.current.label())
	if Game.wanted > 0:
		lines.append("Polícia procura suspeito na região.")
	for i in 45:
		var label := holiday(Clock.day() + i)
		if not label.is_empty():
			var d := Time.get_date_dict_from_unix_time(_base + (Clock.day() + i) * 86400)
			lines.append("%02d/%02d  ·  %s" % [d.day, d.month, label])
			break
	lines.append("\nNa praça  ·  %02dh às %02dh" % [cfg.inicio, cfg.fim])
	for evt: Dictionary in agenda().slice(0, 5):
		lines.append("\n%s   ·   %s\n%s" % [evt.data, evt.nome, evt.local.nome])
	return "\n".join(lines)


func enter(evt: Dictionary) -> String:
	if evt.dia != Clock.day() or Clock.hour() < int(cfg.inicio) or Clock.hour() >= int(cfg.fim):
		return "Volte em %s das %02dh às %02dh." % [evt.data, cfg.inicio, cfg.fim]
	if game.player.global_position.distance_to(evt.local.pos) > float(evt.local.raio) + 8:
		return "Aproxime-se do centro da praça para validar."
	if tickets.get(evt.id) != "pago":
		return "Ingresso indisponível."
	if game.player.mode != Player.FOOT or game.city.index.building_at(game.player.global_position).inside:
		return "Valide seu ingresso a pé, ao ar livre."
	tickets[evt.id] = "usado"
	for key in [cfg.comida, cfg.bebida]:
		game.player.bag.append(key)
	return "Entrada validada. Lanche e bebida estão na bolsa."
