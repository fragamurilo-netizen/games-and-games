extends RefCounted
## A seleção de prova é comum ao almanaque e à sala de amigos.
var sports: Array[String] = []
var events := {}
var discipline := 0
var event_index := 0
var nation := 0
var repeat := 0.0
var held := 0.0


func setup(cod: String, id: String) -> void:
	if sports.is_empty():
		for e: Dictionary in DB.sports:
			var key := str(e.esporte)
			if not events.has(key):
				sports.append(key)
				events[key] = []
			events[key].append(e)
		sports.sort()
	for i in DB.ordem.size():
		if DB.ordem[i].cod == cod:
			nation = i
	var e := Roster.event(id)
	if not e.is_empty():
		discipline = sports.find(e.esporte)
		event_index = options().find(e)


func country() -> Dictionary:
	return DB.ordem[nation]


func options() -> Array:
	return events[sports[discipline]]


func event() -> Dictionary:
	return options()[event_index]


func shift(field: int, delta: int) -> void:
	match field:
		0:
			nation = posmod(nation + delta, DB.ordem.size())
		1:
			discipline = posmod(discipline + delta, sports.size())
			event_index = 0
		2:
			event_index = posmod(event_index + delta, options().size())


func direction(g: Node, dt: float) -> int:
	var step := int(Ctl.hit("right")) - int(Ctl.hit("left"))
	var down := int(Ctl.held("right")) - int(Ctl.held("left"))
	if down == 0:
		held = 0.0
	if step != 0:
		repeat = 0.35
	elif down != 0:
		held += dt
		repeat -= dt
		if repeat <= 0.0:
			step = down
			repeat = 0.055 if held > 1.3 else 0.115
	if g._clicked and g._hover in ["menos", "mais"]:
		step = -1 if g._hover == "menos" else 1
	if step != 0:
		Sfx.play("ui_move")
	return step


func rows() -> Array:
	return [["Delegação", country().nome], ["Esporte", sports[discipline]], ["Prova", event().prova]]


static func draw_row(g: Node, h: Hud, i: int, r: Rect2, key: String, value: String, arrows := true) -> void:
	var active: bool = i == g.sel
	var fg := Brand.INK if active else Hud.WHITE
	if active:
		h.slab(r, Brand.CHALK, 9)
	else:
		h.slab(r, Color(Hud.WHITE, 0.075), 9)
	h.clickables.append([r,str(i)])
	var title := value.is_empty()
	var y := r.get_center().y
	if title:
		h.text(Vector2(r.position.x + 20, y), key, 28, fg, "destaque", -1, 0, r.size.x - 44)
	else:
		h.text(Vector2(r.position.x + 20, y-14), key.to_upper(), 16, Brand.INK if active else Hud.TEAL, "titulo",-1,0,r.size.x-112)
		h.text(Vector2(r.position.x + 20, y+11), value, 25, fg, "destaque",-1,0,r.size.x-118)
	if arrows and active:
		for j in 2:
			var x := r.end.x - 70.0 + 44.0 * j
			h.text(Vector2(x,y), "<" if j == 0 else ">", 27, fg, "titulo")
			h.clickables.append([Rect2(x-22, r.position.y, 44, r.size.y), "menos" if j == 0 else "mais"])


static func list_rows(g: Node, h: Hud, items: Array, changes: int, top: float, width: float) -> void:
	var stride := minf(92.0,(h.H - top - 96.0) / maxf(1.0,items.size()))
	for i in items.size():
		var r := Rect2(Ui.M, top + i * stride, width, stride - 7.0)
		draw_row(g, h, i, r, items[i][0], items[i][1], i < changes)
