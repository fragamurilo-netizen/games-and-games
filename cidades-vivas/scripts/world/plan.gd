class_name Plan
extends RefCounted
## Lê a planta em texto de um prédio (data/buildings/*.json). Cada caractere é 1 m x 1 m:
##   #  parede        D  porta         P  porta principal (letreiro em cima, entrada dos NPCs)
##   W  janela        V  vitrine       M  muro baixo      G  portão      X  grade (cela)
##   ^  vão (escada vinda de baixo)    espaço = fora do lote
##   letra minúscula = cômodo (definido em "comodos")
##   qualquer outro (1-9, !, @, $, %, &, *, +, =, ?, <, >) = âncora de móvel (definida em "mobilia")
## As paredes são finas e passam pelo meio da célula, ligando-se às vizinhas.

enum { VOID, ROOM, WALL, DOOR, WINDOW, VITRINE, MURO, GATE, HOLE, GRADE, BASC }

const WALLISH := [WALL, DOOR, WINDOW, VITRINE, MURO, GATE, GRADE, BASC]
const FLOOR_H := 3.0
const GROUND_Y := 0.16
const WALL_H := 2.85

var w := 0
var d := 0
var floors: Array = []          # Array[Array[String]]
var kinds: Array = []           # por andar: PackedInt32Array (w*d)
var rooms: Array = []           # por andar: PackedStringArray (char do cômodo; vazio se nenhum)
var anchors: Array = []         # [{ch, floor, x, z, room}]
var main_doors: Array = []      # [{floor, x, z}]
var errors: PackedStringArray = []


static func from_def(def: Dictionary) -> Plan:
	var p := Plan.new()
	p.parse(def)
	return p


func parse(def: Dictionary) -> void:
	var room_defs: Dictionary = def.get("comodos", {})
	var furn: Dictionary = def.get("mobilia", {})
	floors = def.get("andares", [])
	if floors.is_empty():
		errors.append("sem andares")
		return
	d = (floors[0] as Array).size()
	for f in floors:
		for row in f:
			w = max(w, (row as String).length())
	for fi in floors.size():
		var rows: Array = floors[fi]
		if rows.size() != d:
			errors.append("andar %d tem %d linhas (esperado %d)" % [fi, rows.size(), d])
		var k := PackedInt32Array()
		k.resize(w * d)
		var r := PackedStringArray()
		r.resize(w * d)
		for z in d:
			var row: String = rows[z] if z < rows.size() else ""
			for x in w:
				var ch := row[x] if x < row.length() else " "
				var i := z * w + x
				match ch:
					" ":
						k[i] = VOID
					"#":
						k[i] = WALL
					"D":
						k[i] = DOOR
					"P":
						k[i] = DOOR
						main_doors.append({"floor": fi, "x": x, "z": z})
					"W":
						k[i] = WINDOW
					"B":
						k[i] = BASC
					"V":
						k[i] = VITRINE
					"M":
						k[i] = MURO
					"G":
						k[i] = GATE
					"^":
						k[i] = HOLE
					"X":
						k[i] = GRADE
					_:
						k[i] = ROOM
						if room_defs.has(ch):
							r[i] = ch
						elif furn.has(ch):
							anchors.append({"ch": ch, "floor": fi, "x": x, "z": z, "room": ""})
						else:
							errors.append("andar %d (%d,%d): caractere '%s' sem cômodo nem móvel" % [fi, x, z, ch])
		kinds.append(k)
		rooms.append(r)
	# Âncoras ficam no cômodo mais comum em volta.
	for a in anchors:
		var rr: PackedStringArray = rooms[a["floor"]]
		var votes := {}
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var x: int = a["x"] + dx
				var z: int = a["z"] + dz
				if x < 0 or z < 0 or x >= w or z >= d:
					continue
				var c := rr[z * w + x]
				if c != "":
					votes[c] = votes.get(c, 0) + 1.0 / (1.0 + abs(dx) + abs(dz))
		var best := ""
		var bv := 0.0
		for c in votes:
			if votes[c] > bv:
				bv = votes[c]
				best = c
		a["room"] = best
		rr[a["z"] * w + a["x"]] = best


func kind(fi: int, x: int, z: int) -> int:
	if fi < 0 or fi >= kinds.size() or x < 0 or z < 0 or x >= w or z >= d:
		return VOID
	return kinds[fi][z * w + x]


func room(fi: int, x: int, z: int) -> String:
	if fi < 0 or fi >= rooms.size() or x < 0 or z < 0 or x >= w or z >= d:
		return ""
	return rooms[fi][z * w + x]


func is_wallish(fi: int, x: int, z: int) -> bool:
	return kind(fi, x, z) in WALLISH


func is_inside(fi: int, x: int, z: int) -> bool:
	## Célula coberta (cômodo, parede ou vão) — o que conta como "dentro do prédio".
	var k := kind(fi, x, z)
	return k == ROOM or k in WALLISH or k == HOLE


func floor_y(fi: int) -> float:
	return GROUND_Y + FLOOR_H * fi


func cell_center(x: int, z: int) -> Vector3:
	## Centro da célula no espaço local do prédio (origem no centro da planta).
	return Vector3(x + 0.5 - w * 0.5, 0.0, z + 0.5 - d * 0.5)


func local_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x + w * 0.5)), int(floor(p.z + d * 0.5)))


func floor_at_height(y: float) -> int:
	return clampi(int(floor((y - GROUND_Y + 0.5) / FLOOR_H)), 0, floors.size() - 1)
