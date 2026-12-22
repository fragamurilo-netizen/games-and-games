class_name OfficeLayout
extends RefCounted
## A planta do escritório lida de data/escritorios/*.json, sem nada de tela: salas, paredes, portas,
## móveis no lugar, vagas de uso (onde alguém senta ou fica em pé) e a grade de caminhada
## (AStarGrid2D de 0,25 m). O OfficeBuilder desenha a partir daqui e o OfficeSim anda as pessoas
## por aqui, então o mesmo escritório funciona com e sem tela (testes headless).

const CELL := 0.25

var data: Dictionary = {}
var rows: PackedStringArray = []
var W := 0                     # largura em metros (x)
var D := 0                     # profundidade em metros (z)
var height := 3.0
var rooms: Dictionary = {}     # letra -> {nome, piso, parede, luz}
var walls: Array = []          # {a: Vector2, b: Vector2, kind: "parede"|"vidro"|"fachada"|"fachada_cega", left, right}
var doors: Array = []          # {a: Vector2, b: Vector2, kind, entrada: bool, left, right}
var furniture: Array = []      # {recipe, id, def, xf: Transform3D, yaw, mat: Dictionary, tam, larg}
var slots: Array = []          # {i, tag, pos: Vector3, yaw, pose, seat, approach: Vector3, owner, room, furn}
var nav := AStarGrid2D.new()
var entrance := Vector3.ZERO   # lado de fora da porta de entrada (onde as pessoas aparecem)
var entrance_in := Vector3.ZERO

var _glass: Dictionary = {}
var _open: Dictionary = {}


static func load_file(path: String) -> OfficeLayout:
	var l := OfficeLayout.new()
	var txt := FileAccess.get_file_as_string(path)
	var d: Variant = JSON.parse_string(txt)
	if d is Dictionary:
		l.build(d)
	else:
		push_error("planta inválida: " + path)
	return l


func build(d: Dictionary) -> void:
	data = d
	rows = PackedStringArray(d.get("planta", []))
	D = rows.size()
	W = rows[0].length() if D > 0 else 0
	height = float(d.get("pe_direito", 3.0))
	rooms = d.get("salas", {})
	for p: Array in d.get("vidro", []):
		_glass[_pair(p[0], p[1])] = true
	for p: Array in d.get("aberto", []):
		_open[_pair(p[0], p[1])] = true
	_build_walls()
	_build_furniture()
	_build_nav()


# ------------------------------------------------------------------ salas e paredes

func room_at_cell(x: int, z: int) -> String:
	if z < 0 or z >= D or x < 0 or x >= W:
		return ""
	return rows[z][x]


func room_at(p: Vector3) -> String:
	return room_at_cell(floori(p.x), floori(p.z))


func room_name(letter: String) -> String:
	return str((rooms.get(letter, {}) as Dictionary).get("nome", letter))


func room_center(letter: String) -> Vector3:
	var s := Vector3.ZERO
	var n := 0
	for z in D:
		for x in W:
			if rows[z][x] == letter:
				s += Vector3(x + 0.5, 0, z + 0.5)
				n += 1
	return s / maxf(n, 1)


static func _pair(a: String, b: String) -> String:
	return a + b if a < b else b + a


func _edge_kind(a: String, b: String) -> String:
	if a == b:
		return ""
	if a == "" or b == "":
		var inside := a if b == "" else b
		return "fachada_cega" if inside in data.get("sem_janela", []) else "fachada"
	var k := _pair(a, b)
	if _open.has(k):
		return ""
	if _glass.has(k):
		return "vidro"
	return "parede"


func _build_walls() -> void:
	# portas: arestas unitárias marcadas
	var door_edges := {}
	for dd: Dictionary in data.get("portas", []):
		var c: Array = dd["c"]
		var cx := int(c[0])
		var cz := int(c[1])
		var n := maxi(1, int(round(float(dd.get("larg", 1.0)))))
		for k in n:
			var key := ""
			match str(dd.get("lado", "s")):
				"n": key = "h|%d|%d" % [cx + k, cz]
				"s": key = "h|%d|%d" % [cx + k, cz + 1]
				"o": key = "v|%d|%d" % [cx, cz + k]
				"l": key = "v|%d|%d" % [cx + 1, cz + k]
			door_edges[key] = dd
	# arestas unitárias -> segmentos
	var units: Array = []
	for z in D + 1:          # horizontais: linha z, entre (x, z-1) e (x, z)
		for x in W:
			var a := room_at_cell(x, z - 1)
			var b := room_at_cell(x, z)
			var kind := _edge_kind(a, b)
			if kind == "":
				continue
			var key := "h|%d|%d" % [x, z]
			units.append({"a": Vector2(x, z), "b": Vector2(x + 1, z), "kind": kind, "left": a, "right": b, "door": door_edges.get(key, null)})
	for x in W + 1:          # verticais: coluna x, entre (x-1, z) e (x, z)
		for z in D:
			var a := room_at_cell(x - 1, z)
			var b := room_at_cell(x, z)
			var kind := _edge_kind(a, b)
			if kind == "":
				continue
			var key := "v|%d|%d" % [x, z]
			units.append({"a": Vector2(x, z), "b": Vector2(x, z + 1), "kind": kind, "left": a, "right": b, "door": door_edges.get(key, null)})
	# junta trechos retos do mesmo tipo
	for u: Dictionary in units:
		if u["door"] != null:
			var dd: Dictionary = u["door"]
			doors.append({"a": u["a"], "b": u["b"], "kind": u["kind"], "entrada": bool(dd.get("entrada", false)), "left": u["left"], "right": u["right"]})
			continue
		if not walls.is_empty():
			var last: Dictionary = walls[-1]
			if last["kind"] == u["kind"] and last["b"] == u["a"] and last["left"] == u["left"] and last["right"] == u["right"]:
				last["b"] = u["b"]
				continue
		walls.append({"a": u["a"], "b": u["b"], "kind": u["kind"], "left": u["left"], "right": u["right"]})
	# portas vizinhas viram um vão só
	var merged: Array = []
	for dd: Dictionary in doors:
		if not merged.is_empty():
			var last: Dictionary = merged[-1]
			if last["b"] == dd["a"] and last["kind"] == dd["kind"]:
				last["b"] = dd["b"]
				continue
		merged.append(dd)
	doors = merged
	for dd: Dictionary in doors:
		if dd["entrada"]:
			var mid: Vector2 = (dd["a"] + dd["b"]) * 0.5
			var horiz: bool = absf(dd["a"].y - dd["b"].y) < 0.01
			var out_dir := Vector2.ZERO
			if horiz:
				out_dir = Vector2(0, 1) if dd["right"] == "" else Vector2(0, -1)
			else:
				out_dir = Vector2(1, 0) if dd["right"] == "" else Vector2(-1, 0)
			entrance = Vector3(mid.x + out_dir.x * 1.2, 0, mid.y + out_dir.y * 1.2)
			entrance_in = Vector3(mid.x - out_dir.x * 1.0, 0, mid.y - out_dir.y * 1.0)


# ------------------------------------------------------------------ móveis e vagas

func _build_furniture() -> void:
	var recipes: Dictionary = DB.furniture
	for m: Dictionary in data.get("moveis", []):
		var rid: String = m.get("m", "")
		if not recipes.has(rid):
			push_warning("receita de móvel desconhecida: " + rid)
			continue
		var def: Dictionary = recipes[rid]
		var p: Array = m.get("p", [0, 0])
		var yaw := deg_to_rad(float(m.get("r", 0)))
		var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(float(p[0]), 0.0, float(p[1])))
		var mats: Dictionary = (def.get("mat", {}) as Dictionary).duplicate()
		mats.merge(m.get("mat", {}), true)
		var fi := furniture.size()
		furniture.append({"recipe": rid, "forma": def.get("forma", rid), "id": str(m.get("id", "")), "def": def, "xf": xf,
			"yaw": yaw, "mat": mats, "tam": m.get("tam", []), "larg": float(m.get("larg", 0.0))})
		for v: Dictionary in def.get("vagas", []):
			var vp: Array = v.get("p", [0, 0])
			var ve: Array = v.get("entrada", vp)
			var pos := xf * Vector3(float(vp[0]), 0.0, float(vp[1]))
			slots.append({"i": slots.size(), "tag": str(v.get("tag", "")), "pos": pos,
				"yaw": yaw + deg_to_rad(float(v.get("giro", 0))), "pose": str(v.get("pose", "em_pe_usando")),
				"seat": float(v.get("assento", 0.46)), "approach": xf * Vector3(float(ve[0]), 0.0, float(ve[1])),
				"owner": str(m.get("id", "")), "room": room_at(pos), "furn": fi})


func slots_by_tag(tag: String) -> Array:
	var out: Array = []
	for s: Dictionary in slots:
		if s["tag"] == tag:
			out.append(s)
	return out


func slot_of_owner(owner: String, tag := "") -> Dictionary:
	for s: Dictionary in slots:
		if s["owner"] == owner and (tag == "" or s["tag"] == tag):
			return s
	return {}


func desk_ids() -> Array:
	## Postos de trabalho (mesa_*, baia_*, mesa_ti, recepcao...), na ordem da planta.
	var out: Array = []
	for s: Dictionary in slots:
		if s["tag"] == "trabalhar" and s["owner"] != "" and not s["owner"] in out:
			out.append(s["owner"])
	return out


# ------------------------------------------------------------------ caminhada

func _build_nav() -> void:
	nav.region = Rect2i(0, 0, int(W / CELL), int(D / CELL))
	nav.cell_size = Vector2(CELL, CELL)
	nav.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	nav.update()
	var inv := 1.0 / CELL
	for w: Dictionary in walls:
		_block_segment(w["a"], w["b"])
	# jambas das portas: deixa 0,1 m de cada ponta como parede
	for f: Dictionary in furniture:
		for r: Array in (f["def"] as Dictionary).get("bloqueia", []):
			_block_rect(f["xf"], Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1])))
	# vagas sempre alcançáveis pela entrada
	for s: Dictionary in slots:
		var c := to_cell(s["approach"])
		if nav.is_in_boundsv(c):
			nav.set_point_solid(c, false)
	var _unused := inv


func _block_segment(a: Vector2, b: Vector2) -> void:
	var horiz := absf(a.y - b.y) < 0.01
	if horiz:
		var row := int(round(a.y / CELL))
		for cx in range(int(round(minf(a.x, b.x) / CELL)), int(round(maxf(a.x, b.x) / CELL))):
			for rz in [row - 1, row]:
				if nav.is_in_bounds(cx, rz):
					nav.set_point_solid(Vector2i(cx, rz), true)
	else:
		var col := int(round(a.x / CELL))
		for cz in range(int(round(minf(a.y, b.y) / CELL)), int(round(maxf(a.y, b.y) / CELL))):
			for rx in [col - 1, col]:
				if nav.is_in_bounds(rx, cz):
					nav.set_point_solid(Vector2i(rx, cz), true)


func _block_rect(xf: Transform3D, r: Rect2) -> void:
	var pad := 0.08
	var corners := [Vector3(r.position.x - pad, 0, r.position.y - pad), Vector3(r.end.x + pad, 0, r.position.y - pad),
		Vector3(r.end.x + pad, 0, r.end.y + pad), Vector3(r.position.x - pad, 0, r.end.y + pad)]
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for c: Vector3 in corners:
		var w := xf * c
		mn = mn.min(Vector2(w.x, w.z))
		mx = mx.max(Vector2(w.x, w.z))
	var inv := xf.affine_inverse()
	for cz in range(floori(mn.y / CELL), ceili(mx.y / CELL)):
		for cx in range(floori(mn.x / CELL), ceili(mx.x / CELL)):
			if not nav.is_in_bounds(cx, cz):
				continue
			var l := inv * Vector3((cx + 0.5) * CELL, 0, (cz + 0.5) * CELL)
			if l.x >= r.position.x - pad and l.x <= r.end.x + pad and l.z >= r.position.y - pad and l.z <= r.end.y + pad:
				nav.set_point_solid(Vector2i(cx, cz), true)


func to_cell(p: Vector3) -> Vector2i:
	return Vector2i(clampi(floori(p.x / CELL), 0, nav.region.size.x - 1), clampi(floori(p.z / CELL), 0, nav.region.size.y - 1))


func cell_pos(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, 0.0, (c.y + 0.5) * CELL)


func free_cell_near(c: Vector2i) -> Vector2i:
	if nav.is_in_boundsv(c) and not nav.is_point_solid(c):
		return c
	for r in range(1, 12):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var n := c + Vector2i(dx, dz)
				if nav.is_in_boundsv(n) and not nav.is_point_solid(n):
					return n
	return c


func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	## Caminho a pé (pontos no chão), já simplificado. O último ponto é exatamente `to`.
	var a := free_cell_near(to_cell(from))
	var b := free_cell_near(to_cell(to))
	var ids := nav.get_id_path(a, b, true)
	var pts := PackedVector3Array()
	if ids.is_empty():
		pts.append(to)
		return pts
	var raw: Array = []
	for c: Vector2i in ids:
		raw.append(cell_pos(c))
	# corta cantos: pula pontos enquanto a linha reta estiver livre
	var out := PackedVector3Array()
	var cur: Vector3 = from
	var i := 0
	while i < raw.size():
		var j := raw.size() - 1
		while j > i and not _clear(cur, raw[j]):
			j -= 1
		out.append(raw[j])
		cur = raw[j]
		i = j + 1
	out.append(to)
	return out


func _clear(a: Vector3, b: Vector3) -> bool:
	var d := a.distance_to(b)
	var steps := int(ceil(d / (CELL * 0.5)))
	for k in range(1, steps):
		var p := a.lerp(b, float(k) / steps)
		var c := to_cell(p)
		if nav.is_point_solid(c):
			return false
	return true


func walk_distance(from: Vector3, to: Vector3) -> float:
	var pts := path(from, to)
	var d := 0.0
	var cur := from
	for p in pts:
		d += cur.distance_to(p)
		cur = p
	return d
