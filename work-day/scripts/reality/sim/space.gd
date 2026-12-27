extends RefCounted
## A casa para a simulação: salas, vagas por tipo e ocupação. Lê a planta real; sem ela, inventa uma simples.

const Plan = preload("res://scripts/reality/sim/plan.gd")
const WALK := 1.95               # metros de caminho por minuto de jogo: em 1x, 1,3 m/s na tela, passo de quem está em casa
const QUOTA := {"dormir": 30, "dormir_lider": 2, "dormir_secreto": 2, "sentar": 30, "comer": 16, "cozinhar": 3, "geladeira": 1, "louca": 2, "banho": 3, "pia": 3,
	"vaso": 2, "espelho": 3, "lavar_roupa": 2, "treinar": 4, "esteira": 2, "nadar": 6, "sol": 6, "piscina_borda": 4, "dancar": 24, "bar": 3, "dj": 1, "prova": 30,
	"confessar": 1, "despensa": 2, "conversar": 44, "limpar": 4, "jogo": 4}
const SEATS := ["sentar", "comer", "jogo", "confessar", "vaso"]
const ROOM_OF := {"dormir": "A", "dormir_lider": "L", "dormir_secreto": "X", "sentar": "S", "comer": "J", "cozinhar": "K", "geladeira": "K", "louca": "K", "banho": "W",
	"pia": "W", "vaso": "W", "espelho": "W", "lavar_roupa": "V", "treinar": "M", "esteira": "M", "nadar": "P", "sol": "G", "piscina_borda": "P", "dancar": "F", "bar": "F",
	"dj": "F", "prova": "R", "confessar": "C", "despensa": "D", "conversar": "SKJABGPMEV", "limpar": "SKGW", "jogo": "E"}

var layout: OfficeLayout
var slots: Array = []            # {i, tag, pos, yaw, pose, seat, approach, room}
var by_tag: Dictionary = {}
var occ := PackedInt32Array()    # vaga -> pessoa (-1 livre)
var rooms: Dictionary = {}       # letra -> nome
var center: Dictionary = {}
var entrance := Vector3(2, 0, 2)
var host: WeakRef                # a temporada, só para saber a hora


func setup() -> void:
	if FileAccess.file_exists(Plan.HOUSE):
		layout = Plan.load_layout()
	if layout != null and layout.slots.size() > 100:
		var ordered: Array = []
		var extra: Array = []
		var last := ""
		for slot: Dictionary in layout.slots:
			var owner := str(slot["owner"])
			if owner == last and owner in ["cama_a1", "cama_a2", "cama_a3", "cama_b1", "cama_b2", "cama_b3"]:
				extra.append(slot)
			else:
				ordered.append(slot)
			last = owner
		for s: Dictionary in ordered + extra:
			slots.append({"i": slots.size(), "tag": s["tag"], "recipe": layout.furniture[s.furn].recipe, "pos": s["pos"], "yaw": s["yaw"], "pose": s["pose"], "seat": s["seat"], "approach": s["approach"], "room": layout.room_at(s["approach"]) if s["room"] == "" else s["room"]})
			if s.has("gate"):
				slots[-1].merge({"gate": s["gate"], "out": s["out"]})
			if (s["pos"] as Vector3).distance_to(s["approach"]) > 0.25:
				_doors[_spot(s["pos"])] = slots.size() - 1
		for k: String in layout.rooms:
			rooms[k] = layout.room_name(k)
			center[k] = layout.room_center(k)
		entrance = layout.entrance_in
	else:
		var k := 0
		for tag: String in QUOTA:
			var rs: String = ROOM_OF[tag]
			for j in int(QUOTA[tag]):
				var r := rs[j % rs.length()]
				if tag == "dormir" and j >= 15:
					r = "B"
				var ri := "SKJABLWCDVGPMFRXHE".find(r)
				var pos := Vector3((ri % 6) * 7 + 1 + (j % 5), 0, int(ri / 6.0) * 9 + 1 + int(j / 5.0) % 6)
				slots.append({"i": k, "tag": tag, "pos": pos, "yaw": 0.0, "pose": "em_pe", "seat": 0.46, "approach": pos, "room": r})
				rooms[r] = r
				center[r] = pos
				k += 1
	if layout != null:
		var bank: Dictionary = preload("res://scripts/reality/sim/defs.gd").read("objetos.json")
		for spec: Array in bank.vagas:
			for piece: Dictionary in layout.furniture:
				if piece.recipe != spec[0]: continue
				var xf: Transform3D = piece.xf
				if spec.size() > 5 and xf.origin.distance_to(Vector3(spec[5][0], 0, spec[5][1])) > 0.02: continue
				var at: Vector3 = xf * Vector3(spec[2], 0, spec[3])
				slots.append({"i": slots.size(), "tag": spec[1], "recipe": piece.recipe, "pos": at, "approach": at,
					"yaw": piece.yaw + deg_to_rad(spec[4]), "pose": "em_pe", "seat": 0.0, "room": layout.room_at(at)})
	for s: Dictionary in slots:
		if not by_tag.has(s["tag"]):
			by_tag[s["tag"]] = []
		by_tag[s["tag"]].append(s)
	occ.resize(slots.size())
	occ.fill(-1)


func free_slot(tag: String, from: Vector3, rng: RandomNumberGenerator, room := "", spread := 1.0) -> int:
	## Vaga livre: perto, com um pouco de sorteio; room restringe a sala.
	var best := -1
	var bs := INF
	for s: Dictionary in by_tag.get(tag, []):
		if occ[s["i"]] >= 0 or (room != "" and s["room"] != room):
			continue
		var d := from.distance_to(s["pos"]) * 0.12 + rng.randf() * 2.0 * spread
		if d < bs:
			bs = d
			best = s["i"]
	return best


func take(p: RefCounted, i: int) -> void:
	leave(p)
	if i >= 0:
		occ[i] = p.id
		p.slot = i


func leave(p: RefCounted) -> void:
	if p.slot >= 0 and occ[p.slot] == p.id:
		occ[p.slot] = -1
	if p.slot >= 0 and _doors.has(_spot(slots[p.slot]["pos"])) and (p.trip.is_empty() or host != null and host.get_ref().now >= float(p.trip["t1"])) and p.loc.distance_to(slots[p.slot]["pos"]) < 0.3:
		p.loc = slots[p.slot]["approach"]    # quem larga a cama ou o sofá fica de pé ao lado, não no meio do estofado
	p.slot = -1


var _doors: Dictionary = {}     # ponto do assento -> vaga, para quem se alcança pela entrada
var _ways: Dictionary = {}      # caminhos já achados: par de células -> pontos do meio


## Caminho a pé de `a` até `b`, com as pontas exatas. A simulação e o corpo usam o mesmo, senão um sai correndo atrás do outro.
## Assento se alcança pela entrada dele, e a cama termina na beirada: dali o corpo senta e deita.
func way(a: Vector3, b: Vector3) -> PackedVector3Array:
	var pts := PackedVector3Array([a])
	if layout != null:
		var tail := PackedVector3Array()
		var da: int = _doors.get(_spot(a), -1)
		var db: int = _doors.get(_spot(b), -1)
		if da == db and da >= 0:
			return PackedVector3Array([a, b])
		if da >= 0:
			a = slots[da]["approach"]
			if slots[da].has("gate"):
				pts.clear()
			pts.append(a)
		if db >= 0:
			if not slots[db].has("gate") and not slots[db]["tag"] in SEATS:
				tail.append(b)        # no assento quem termina é o corpo: para em frente, vira e senta
			b = slots[db]["approach"]
		var ca := layout.to_cell(a)
		var cb := layout.to_cell(b)
		if ca != cb:
			var k := Vector4i(ca.x, ca.y, cb.x, cb.y)
			if not _ways.has(k):
				if _ways.size() > 60000:
					_ways.clear()
				var mid := layout.path(layout.cell_pos(ca), layout.cell_pos(cb))
				_ways[k] = mid.slice(0, maxi(0, mid.size() - 1))
			pts.append_array(_ways[k])
		pts.append(b)
		pts.append_array(tail)
		return pts
	pts.append(b)
	return pts


func _spot(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x * 25.0), roundi(p.z * 25.0))


## Minutos a pé pelo caminho de verdade (portas e móveis incluídos), senão o corpo teria de correr para chegar na hora.
func walk_min(a: Vector3, b: Vector3) -> float:
	if layout == null:
		return a.distance_to(b) * 1.25 / WALK
	var pts := way(a, b)
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	return l / WALK


## Onde está quem já andou a fração `f` do caminho: [ponto, direção].
func along(a: Vector3, b: Vector3, f: float) -> Array:
	var pts := way(a, b)
	var l := 0.0
	for i in range(1, pts.size()):
		l += pts[i].distance_to(pts[i - 1])
	var d := l * clampf(f, 0.0, 1.0)
	for i in range(1, pts.size()):
		var g := pts[i].distance_to(pts[i - 1])
		if d <= g or i == pts.size() - 1:
			return [pts[i - 1].lerp(pts[i], clampf(d / maxf(g, 0.001), 0.0, 1.0)), pts[i] - pts[i - 1]]
		d -= g
	return [b, Vector3.ZERO]


func room_name(k: String) -> String:
	return str(rooms.get(k, k))


func welcome_spots(count: int, mid: Vector3) -> PackedVector3Array:
	var spots := PackedVector3Array()
	for gap: float in [0.92, 0.72, 0.56]:
		for k in 850:
			var radius := 0.93 + 0.2 * sqrt(float(k))
			var angle := k * 2.399963 + 0.5
			var at := mid + Vector3(sin(angle), 0, cos(angle)) * radius
			var free := true
			if layout != null:
				for side: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
					var point := at + 0.26 * side
					if layout.room_at(point) != "S" or layout.nav.is_point_solid(layout.to_cell(point)):
						free = false
						break
			if not free: continue
			for other in spots:
				if other.distance_squared_to(at) < gap * gap:
					free = false
					break
			if free: spots.append(at)
			if spots.size() >= count: return spots
	while spots.size() < count:
		spots.append(stand_near(entrance, 1.0 + 0.5 * sqrt(float(spots.size())), spots.size() * 2.4))
	return spots


func stand_near(p: Vector3, r: float, ang: float) -> Vector3:
	var q := p + Vector3(sin(ang), 0, cos(ang)) * r
	if layout == null:
		return q
	var c := layout.to_cell(q)
	if not layout.nav.is_point_solid(c) and layout.room_at(q) == layout.room_at(p):
		return q
	for k in 7:
		var a2 := ang + (k + 1) * 0.8
		q = p + Vector3(sin(a2), 0, cos(a2)) * r
		if not layout.nav.is_point_solid(layout.to_cell(q)) and layout.room_at(q) == layout.room_at(p):
			return q
	return layout.cell_pos(layout.free_cell_near(layout.to_cell(p)))
