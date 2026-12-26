extends Node
## Confere a planta da casa sem tela: vagas mínimas por tag, sala certa, tudo alcançável a pé a
## partir da entrada, rodas de conversa em chão livre e câmeras dentro da sala.
## godot --headless --path . -- --tool=reality/house_test

const Plan := preload("res://scripts/reality/sim/plan.gd")
## tag -> [mínimo, salas aceitas ("" = qualquer)]
const NEED := [["dormir", 20, "AB"], ["dormir_lider", 2, "L"], ["dormir_secreto", 2, "X"], ["sentar", 22, "S"], ["sentar", 2, "E"],
	["sentar", 4, "G"], ["sentar", 4, "F"], ["comer", 16, ""], ["cozinhar", 3, "K"], ["geladeira", 1, "K"], ["louca", 2, "K"], ["banho", 3, "W"],
	["pia", 3, "W"], ["vaso", 2, "W"], ["espelho", 3, ""], ["lavar_roupa", 2, "V"], ["treinar", 4, "M"], ["esteira", 2, "M"], ["nadar", 6, "P"],
	["sol", 6, ""], ["piscina_borda", 4, "P"], ["dancar", 24, "F"], ["bar", 3, "F"], ["dj", 1, "F"], ["prova", 30, "R"], ["confessar", 1, "C"],
	["despensa", 2, "D"], ["conversar", 40, ""], ["limpar", 4, ""], ["jogo", 4, ""]]
var bad := 0


func _fail(t: String) -> void:
	bad += 1
	print("FALHA: ", t)


func _ready() -> void:
	var l: OfficeLayout = Plan.load_layout()
	print("planta %dx%d, %d móveis, %d vagas, %d portas" % [l.W, l.D, l.furniture.size(), l.slots.size(), l.doors.size()])
	if l.furniture.size() != (l.data.get("moveis", []) as Array).size():
		_fail("há móvel sem receita")
	for letter: String in "SKJABLWCDVGPMFRXHE":
		if l.room_center(letter) == Vector3.ZERO or not l.rooms.has(letter):
			_fail("falta a sala " + letter)
		if bool((l.rooms.get(letter, {}) as Dictionary).get("ext", false)) != (letter in "GPFRE"):
			_fail("chave ext errada em " + letter)
	var count := {}
	for s: Dictionary in l.slots:
		count[s.tag] = int(count.get(s.tag, 0)) + 1
	for need: Array in NEED:
		var n := 0
		for s: Dictionary in l.slots_by_tag(need[0]):
			if need[2] == "" or s.room in str(need[2]):
				n += 1
		if n < int(need[1]):
			_fail("%s: %d de %d em '%s'" % [need[0], n, need[1], need[2]])
	print("vagas: ", count)
	var ent := 0
	for d: Dictionary in l.doors:
		ent += 1 if d.entrada else 0
	if ent != 1 or l.entrance == Vector3.ZERO:
		_fail("entrada: %d" % ent)
	# inunda a grade a partir da entrada (mesma regra do AStar: 4 vizinhos bastam)
	var start := l.free_cell_near(l.to_cell(l.entrance_in))
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var k := 0
	while k < queue.size():
		var c := queue[k]
		k += 1
		for dd: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + dd
			if l.nav.is_in_boundsv(n) and not seen.has(n) and not l.nav.is_point_solid(n):
				seen[n] = true
				queue.append(n)
	print("células andáveis alcançadas: %d" % seen.size())
	var solid := OfficeLayout.new()     # planta sem a liberação das vagas, para achar chegada dentro de móvel
	solid.data = l.data
	for s: Dictionary in l.slots:
		var name_ := "%s %s (%s, %.2f %.2f)" % [s.tag, s.owner, s.room, s.pos.x, s.pos.z]
		if not seen.has(l.to_cell(s.approach)):
			_fail("sem caminho até " + name_)
		elif l.path(l.entrance_in, s.approach).size() == 0:
			_fail("AStar sem caminho até " + name_)
		if s.room == "" or l.room_at(s.approach) == "":
			_fail("vaga fora da planta: " + name_)
		if s.tag in ["conversar", "prova", "dancar"] and l.nav.is_point_solid(l.to_cell(s.pos)):
			_fail("em cima de móvel: " + name_)
		for f: Dictionary in l.furniture:
			for r: Array in f.def.get("bloqueia", []):
				var p: Vector3 = (f.xf as Transform3D).affine_inverse() * (s.approach as Vector3)
				if p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]:
					_fail("chegada dentro de %s: %s" % [f.recipe, name_])
		if s.tag == "conversar" and l.room_at(s.pos) != l.room_at(_center(l, s)):
			_fail("roda atravessa parede: " + name_)
	for letter: String in l.rooms:
		var n := 0
		for c: Dictionary in l.data.get("cameras", []):
			if c.sala == letter:
				n += 1
				if l.room_at(Vector3(c.pos[0], 0, c.pos[2])) != letter:
					_fail("câmera %s fora da sala %s" % [c.id, letter])
		if n < 2:
			_fail("menos de 2 câmeras em " + letter)
	_overlaps(l)
	print("OK" if bad == 0 else "%d falhas" % bad)
	get_tree().quit(0 if bad == 0 else 1)


func _center(l: OfficeLayout, s: Dictionary) -> Vector3:
	return (l.furniture[s.furn].xf as Transform3D).origin


## Móveis que se atravessam ou entram na parede (retângulos que bloqueiam).
func _overlaps(l: OfficeLayout) -> void:
	var boxes: Array = []
	for i in l.furniture.size():
		var f: Dictionary = l.furniture[i]
		for r: Array in f.def.get("bloqueia", []):
			var b: AABB = (f.xf as Transform3D) * AABB(Vector3(r[0], 0, r[1]), Vector3(r[2] - r[0], 1, r[3] - r[1]))
			boxes.append([i, f.recipe, Rect2(b.position.x, b.position.z, b.size.x, b.size.z)])
	for a in boxes.size():
		var ra: Rect2 = boxes[a][2]
		for b in range(a + 1, boxes.size()):
			if boxes[a][0] != boxes[b][0] and ra.grow(-0.02).intersects((boxes[b][2] as Rect2).grow(-0.02)):
				_fail("móveis se atravessam: %s e %s em %s" % [boxes[a][1], boxes[b][1], ra.get_center()])
		for w: Dictionary in l.walls:
			var wr := Rect2(w.a, w.b - w.a).grow(0.04)
			if ra.intersects(wr):
				_fail("móvel na parede: %s em %s" % [boxes[a][1], ra.get_center()])
		for d: Dictionary in l.doors:
			var dr := Rect2(d.a, d.b - d.a).grow(0.02)
			var across := Vector2(0, 0.6) if dr.size.x > dr.size.y else Vector2(0.6, 0)
			if ra.intersects(Rect2(dr.position - across, dr.size + across * 2.0)):
				_fail("móvel na porta: %s em %s" % [boxes[a][1], ra.get_center()])
