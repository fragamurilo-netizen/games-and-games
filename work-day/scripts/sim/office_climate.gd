extends RefCounted
## Os aparelhos de cada sala compartilham o termostato. A umidade na pele
## acompanha a pessoa quando ela muda de sala ou sai para beber água.
const COMFORT := 23.0
var data: Dictionary = DB._read("climate.json", {})
var _temperatures := {}
var _off := {}
var _sweat := {}
var _hydrated_until := {}
var _next_line := {}
var _last_voice := {}
var _line := 0


func new_day() -> void:
	_temperatures.clear()
	_off.clear()
	_sweat.clear()
	_hydrated_until.clear()
	_next_line.clear()
	_last_voice.clear()


func is_on(room: String) -> bool:
	return not _off.has(room)


func temperature(room: String) -> float:
	return _temperatures.get(room, COMFORT)


func sweat(id: String) -> float:
	return _sweat.get(id, 0.0)


func toggle(sim: OfficeSim, room: String) -> String:
	if is_on(room):
		_off[room] = true
		_temperatures[room] = temperature(room)
	else:
		_off.erase(room)
		_next_line.erase(room)
	return str(data.state).format({"mode":"ligado" if is_on(room) else "desligado",
		"room":sim.layout.room_name(room), "temperature":roundi(temperature(room))})


## O controle portátil também alcança as zonas de dutos sem split aparente.
func remote(sim: OfficeSim) -> String:
	if sim.day_over or sim.boss.get("offsite", false) or not sim.pending_event.is_empty():
		return ""
	if not sim.boss.task.is_empty() or sim.boss.talking or sim.response.serving() or not sim.visit.guest.is_empty() or not sim.improv.active.is_empty():
		return "Termine a ação para usar o controle do ar."
	var room := sim.layout.room_at(sim.boss.pos)
	var name := sim.layout.room_name(room)
	if room == "" or name.begins_with("Banheiro") or name == "Servidor":
		return "Não há controle de ar nesta área."
	return toggle(sim, room)


func drink_bonus(id: String, now: float) -> float:
	if now < float(_hydrated_until.get(id, 0.0)):
		return 0.0
	return smoothstep(0.18, 0.82, sweat(id)) * 2.3


func _adjust(id: String, heat: float, dm: float) -> void:
	var value := move_toward(sweat(id), heat, dm * (0.14 if heat > sweat(id) else 0.20))
	if value > 0.0:
		_sweat[id] = value
	else:
		_sweat.erase(id)


func tick(sim: OfficeSim, dm: float) -> void:
	if _temperatures.is_empty() and _sweat.is_empty():
		return
	var outside := 30.0 + 3.0 * clampf(1.0 - absf(sim.hour - 14.0) / 6.0, 0.0, 1.0)
	for room: String in _temperatures.keys():
		var on := is_on(room)
		var t := move_toward(temperature(room), COMFORT if on else outside, dm * (0.72 if on else 0.47))
		if on and t <= COMFORT:
			_temperatures.erase(room)
		else:
			_temperatures[room] = t
	var chief_room := "" if sim.boss.get("offsite", false) else sim.layout.room_at(sim.boss.pos)
	_adjust("boss", smoothstep(25.0, 30.0, temperature(chief_room)), dm)
	for e: Employee in sim.staff:
		if e.status != "presente":
			_adjust(e.id, 0.0, dm)
			continue
		var room := sim.layout.room_at(e.pos)
		var t := temperature(room)
		var heat := smoothstep(24.5 + e.t("disciplina"), 30.0, t)
		if e.doing("agua") and e.phase == "fazendo":
			_hydrated_until[e.id] = sim.abs_min + 35.0
		if sim.abs_min < float(_hydrated_until.get(e.id, 0.0)):
			heat *= 0.64
		var previous := sweat(e.id)
		_adjust(e.id, heat, dm)
		if heat > 0.0:
			e.add("energia", -heat * dm * 0.045)
			e.add("estresse", heat * dm * 0.09)
		if not _temperatures.has(room) or sim.abs_min < float(_next_line.get(room, -1.0)):
			continue
		if e.moving or e.talking or e.ocupado_chefe or e.fala != "" or e.phase != "fazendo" or e.mente.has("casualty"):
			continue
		var cooling := is_on(room)
		if cooling and (previous < 0.18 or t > 26.5 or not _last_voice.has(room)):
			continue
		if not cooling and (heat < 0.55 or (_last_voice.get(room) == e.id and previous > 0.0)):
			continue
		var pool: Array = data.cool if cooling else data.hot
		sim._say(e, pool[_line % pool.size()])
		_line += 1
		_next_line[room] = sim.abs_min + (60.0 if cooling else 28.0)
		if cooling:
			_last_voice.erase(room)
		else:
			_last_voice[room] = e.id
