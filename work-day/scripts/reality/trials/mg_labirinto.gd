extends "res://scripts/reality/trials/mg_base.gd"
## Labirinto no escuro: a lanterna mostra perto; cinco chaves e depois a saída.

const CW := 21
const CH := 11
const S := 48.0
const O := Vector2(150, 116)
const KC := [Color("ff2e7e"), Color("ffc93c"), Color("3df08f"), Color("19e3ff"), Color("a678ff")]
var wall := PackedByteArray()
var pos := Vector2(1, 1)
var cell := Vector2i(1, 1)
var to := Vector2i(1, 1)
var keys: Array[Vector2i] = []
var got: Array[bool] = [false, false, false, false, false]
var exit := Vector2i(CW - 2, CH - 2)
var n := 0
var seen := {}
var end_t := -1.0
var face := Vector2(1, 0)
var radius := 3.0
var _path: Array[Vector2i] = []
var _pause := 0.4
var _dir := ""


func setup() -> void:
	title = "Chaves no escuro"
	hint = "Ande com as setas ou WASD, pegue as 5 chaves e corra para a porta"
	time_total = lerpf(56.0, 44.0, d)
	radius = lerpf(3.3, 2.5, d)
	curve = [[0.0, 0.0], [0.5, 0.3], [0.84, 0.45], [1.0, 0.5], [1.33, 0.6], [1.52, 0.86], [1.62, 1.0]]
	wall.resize(CW * CH)
	wall.fill(1)
	var st: Array[Vector2i] = [Vector2i(1, 1)]
	wall[_i(st[0])] = 0
	while st.size():
		var c := st[-1]
		var opt: Array[Vector2i] = []
		for v: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			var q := c + v
			if q.x > 0 and q.y > 0 and q.x < CW - 1 and q.y < CH - 1 and wall[_i(q)]:
				opt.append(v)
		if opt.is_empty():
			st.pop_back()
			continue
		var w := opt[rng.randi() % opt.size()]
		wall[_i(c + w / 2)] = 0
		wall[_i(c + w)] = 0
		st.append(c + w)
	# voltas extras: menos becos sem saída
	var open := 0
	while open < 16:
		var q := Vector2i(rng.randi_range(1, CW - 2), rng.randi_range(1, CH - 2))
		if wall[_i(q)] and ((not wall[_i(q + Vector2i.LEFT)] and not wall[_i(q + Vector2i.RIGHT)] and wall[_i(q + Vector2i.UP)] and wall[_i(q + Vector2i.DOWN)]) or (not wall[_i(q + Vector2i.UP)] and not wall[_i(q + Vector2i.DOWN)] and wall[_i(q + Vector2i.LEFT)] and wall[_i(q + Vector2i.RIGHT)])):
			wall[_i(q)] = 0
		open += 1
	for i in 5:
		for tent in 200:
			var q := Vector2i(rng.randi_range(0, (CW - 3) / 2) * 2 + 1, rng.randi_range(0, (CH - 3) / 2) * 2 + 1)
			var ok := q != exit and Vector2(q - Vector2i(1, 1)).length() > 4.0
			for k in keys:
				if Vector2(k - q).length() < 4.0:
					ok = false
			if ok or tent == 199:
				keys.append(q)
				break
	_look()


func _i(c: Vector2i) -> int:
	return c.y * CW + c.x


func _look() -> void:
	for y in range(-4, 5):
		for x in range(-4, 5):
			if Vector2(x, y).length() <= radius:
				seen[cell + Vector2i(x, y)] = true


func tick(dt: float) -> void:
	if end_t >= 0.0:
		if t > end_t + 0.8:
			done = true
		return
	if cell == to:
		var v := Vector2i.ZERO
		if held("esq"): v = Vector2i.LEFT
		elif held("dir"): v = Vector2i.RIGHT
		elif held("cima"): v = Vector2i.UP
		elif held("baixo"): v = Vector2i.DOWN
		if v != Vector2i.ZERO:
			face = Vector2(v)
			if not wall[_i(cell + v)]:
				to = cell + v
	if cell != to:
		pos = pos.move_toward(Vector2(to), dt * 5.6)
		if pos.is_equal_approx(Vector2(to)):
			cell = to
			_look()
			if (cell.x + cell.y) % 2 == 0:
				h.snd("passo")
			for i in 5:
				if not got[i] and keys[i] == cell:
					got[i] = true
					n += 1
					h.snd("chave")
					h.burst(O + pos * S, 26, KC[i], 320)
					h.pop(O + pos * S, "%d DE 5" % n, KC[i], 40)
			if cell == exit:
				if n == 5:
					end_t = t
					h.snd("vitoria_curta")
					h.burst(O + pos * S, 60, C_YEL, 420, 1.0)
				else:
					h.pop(O + pos * S, "FALTAM %d CHAVES" % (5 - n), C_MAG, 30)


func raw() -> float:
	return n / 6.0 if end_t < 0.0 else 1.0 + (time_total - end_t) / time_total


func hud() -> String:
	return "%d/5 CHAVES" % n


func summary() -> String:
	return "Achou %d chaves%s" % [n, " e abriu a porta" if end_t >= 0 else ""]


func _bfs(from: Vector2i, goal: Callable) -> Array[Vector2i]:
	var prev := {from: from}
	var q: Array[Vector2i] = [from]
	var at := 0
	while at < q.size():
		var c := q[at]
		at += 1
		if c != from and goal.call(c):
			var out: Array[Vector2i] = []
			while c != from:
				out.push_front(c)
				c = prev[c]
			return out
		for v: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var w := c + v
			if not wall[_i(w)] and not prev.has(w):
				prev[w] = c
				q.append(w)
	return []


func bot(p: float, dt: float) -> void:
	_pause -= dt
	if cell != to:
		return
	if _dir != "":
		h.release(_dir)
		_dir = ""
	if _pause > 0.0:
		return
	if _path.is_empty():
		# conhece só o que viu; explora a borda do visto; o menos hábil se perde mais
		var known := func(c: Vector2i) -> bool: return seen.has(c)
		var goal := func(c: Vector2i) -> bool:
			for i in 5:
				if not got[i] and keys[i] == c and known.call(c):
					return true
			return n == 5 and c == exit
		_path = _bfs(cell, goal)
		if _path.is_empty() or rng.randf() < lerpf(0.30, 0.02, p):
			var fr := func(c: Vector2i) -> bool:
				for v: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					if not seen.has(c + v):
						return true
				return false
			var q := _bfs(cell, fr)
			if q.is_empty() or rng.randf() < lerpf(0.45, 0.05, p):
				var tgt := Vector2i(rng.randi_range(1, CW - 2), rng.randi_range(1, CH - 2))
				q = _bfs(cell, func(c: Vector2i) -> bool: return Vector2(c - tgt).length() < 2.0)
			if q.size():
				_path = q
		_pause = lerpf(1.2, 0.12, p) * rng.randf_range(0.6, 1.4)
		return
	var nx: Vector2i = _path.pop_front()
	var v := nx - cell
	if absi(v.x) + absi(v.y) != 1:
		_path.clear()
		return
	_dir = {Vector2i.LEFT: "esq", Vector2i.RIGHT: "dir", Vector2i.UP: "cima", Vector2i.DOWN: "baixo"}[v]
	h.press(_dir)
	if rng.randf() < lerpf(0.34, 0.01, p):
		_pause = 0.35


func draw() -> void:
	h.rbox(Rect2(O.x - 38, O.y - 38, CW * S + 26, CH * S + 26), Color("060818"), 20, 3)
	var me := O + pos * S
	var fl := 1.0 + 0.03 * sin(h.life * 9.0)
	for y in CH:
		for x in CW:
			var c := Vector2i(x, y)
			var l := clampf(1.25 - Vector2(c).distance_to(pos) / (radius * fl + 0.6), 0.0, 1.0)
			if seen.has(c):
				l = maxf(l, 0.16)
			if l <= 0.0:
				continue
			var p := O + Vector2(c) * S
			if wall[_i(c)]:
				h.rbox(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Color("060818").lerp(Color("3a4694"), snappedf(l, 0.06)), 6)
				h.draw_rect(Rect2(p - Vector2(22, 24), Vector2(44, 6)), Color(Color("8fa0ff"), 0.45 * l))
			else:
				h.draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), Color("060818").lerp(Color("1a2152"), l))
	h.light(me, radius * S * 1.25 * fl, Color(1.0, 0.85, 0.5, 0.30))
	h.light(me + face * 55, 90, Color(1.0, 0.9, 0.6, 0.25))
	for i in 5:
		if got[i]:
			continue
		var near := Vector2(keys[i]).distance_to(pos)
		if near <= radius + 0.3 or seen.has(keys[i]):
			var p := O + Vector2(keys[i]) * S + Vector2(0, sin(h.life * 3.0 + i) * 3.0)
			h.light(p, 44, Color(KC[i], 0.55))
			icon(2, p, 17, KC[i])
	if seen.has(exit):
		var p := O + Vector2(exit) * S
		h.rbox(Rect2(p - Vector2(17, 23), Vector2(34, 46)), C_YEL if n == 5 else Color("6b5a3a"), 6, 3, C_YEL)
		h.disc(p + Vector2(9, 2), 3.5, C_DARK)
	if n == 5 and end_t < 0:
		var dir := (Vector2(exit) - pos).normalized()
		var q := me + dir * 48
		h.draw_colored_polygon(PackedVector2Array([q + dir * 14, q + Vector2(dir.y, -dir.x) * 9, q - Vector2(dir.y, -dir.x) * 9]), C_YEL)
	person(me + Vector2(0, 20), 0.36, C_CYAN, 0.0, [0.5 + sin(h.life * 14) * 0.5 * float(cell != to), -0.5], [0.4 * sin(h.life * 14) * float(cell != to), -0.4 * sin(h.life * 14) * float(cell != to)])
	for i in 5:
		icon(2, Vector2(1205, 160 + i * 62), 24, KC[i] if got[i] else C_LINE)
