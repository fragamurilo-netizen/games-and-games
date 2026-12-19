class_name OfficePerception
extends RefCounted
## Consulta só no instante de um acontecimento público. Nenhuma varredura a cada frame
## e nenhuma leitura de estados ocultos. Guarda apenas o indício visual de curta duração.

const SIGHT_METERS := 10.0
const HEARING_METERS := 5.5
const CUE_MINUTES := 2.5

var _cues: Dictionary = {}


func gather(layout: OfficeLayout, staff: Array[Employee], center: Vector3, except: String) -> Dictionary:
	var out := {}
	var room := layout.room_at(center)
	if room == "" or _private_room(layout, room):
		return out
	for e: Employee in staff:
		if e.id == except or e.status != "presente":
			continue
		var relative := center - e.pos
		var dsq := relative.length_squared()
		if dsq > SIGHT_METERS * SIGHT_METERS:
			continue
		var listener_room := layout.room_at(e.pos)
		if listener_room == "" or _private_room(layout, listener_room):
			continue
		var barriers := _barriers(layout, e.pos, center)
		var fwd := Vector3(sin(e.yaw), 0, cos(e.yaw))
		var looking := dsq <= 1.0 or fwd.dot(relative.normalized()) >= -0.08
		if int(barriers.x) == 0 and looking:
			out[e.id] = "seen"
		else:
			var max_sound := HEARING_METERS * pow(0.62, int(barriers.x)) * pow(0.75, int(barriers.y))
			if dsq <= max_sound * max_sound:
				out[e.id] = "heard"
	return out


func record(senses: Dictionary, origin: Vector3, now: float, tense: bool) -> void:
	for who: String in senses:
		var sense := str(senses[who])
		_cues[who] = {"origin": origin, "cue": "apreensivo" if tense else "atento",
			"sense": sense, "expires": now + CUE_MINUTES}


func reaction(id: String, now: float) -> Dictionary:
	var last: Dictionary = _cues.get(id, {})
	if last.is_empty():
		return {}
	if now >= float(last["expires"]):
		return {}
	return last.duplicate()


func reset() -> void:
	_cues.clear()


static func _private_room(layout: OfficeLayout, key: String) -> bool:
	var room: Dictionary = layout.rooms.get(key, {})
	return room.get("navegacao", "") in ["banheiro", "rh"]


static func _barriers(layout: OfficeLayout, a: Vector3, b: Vector3) -> Vector2i:
	var p := Vector2(a.x, a.z)
	var q := Vector2(b.x, b.z)
	var count := Vector2i.ZERO
	for w: Dictionary in layout.walls:
		# Batentes/portas são lacunas da malha de paredes. Vidro deixa ver, mas abafa som.
		if Geometry2D.segment_intersects_segment(p, q, w["a"], w["b"]) is Vector2:
			if w["kind"] in ["vidro", "fachada"]:
				count.y += 1
			else:
				count.x += 1
	return count
