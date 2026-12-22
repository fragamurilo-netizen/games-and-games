class_name PcGames
extends RefCounted
## Os joguinhos dos computadores são jogados de verdade: a partida anda pelo relógio do escritório,
## erra, perde, marca pontos e deixa recorde. Só gasta conta quando alguém olha a tela ou quando a
## pessoa fecha o jogo. `skill` vai de 0 a 1.

const RATE := {"cobra": 9.0, "blocos": 10.0, "minas": 1.7, "cartas": 1.6, "caca": 1.1}      # jogadas por minuto de jogo
const FIELD := Vector2i(26, 12)
const MINES := Vector2i(16, 9)
const WELL := Vector2i(10, 17)
const BOMBS := 23
const SHAPES := [
	[[0, 1], [1, 1], [2, 1], [3, 1]], [[0, 0], [1, 0], [0, 1], [1, 1]], [[1, 0], [0, 1], [1, 1], [2, 1]],
	[[0, 0], [0, 1], [1, 1], [2, 1]], [[2, 0], [0, 1], [1, 1], [2, 1]], [[1, 0], [2, 0], [0, 1], [1, 1]], [[0, 0], [1, 0], [1, 1], [2, 1]]]
const SIDES := [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]
const REELS := ["capivara", "laranja", "sino", "trevo", "moeda", "sete"]
const PAYS := {"capivara": 60, "sete": 40, "moeda": 25, "sino": 15, "trevo": 12, "laranja": 8}


static func start(kind: String, seed_value: int, skill: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var p := {"kind": kind, "rng": rng, "skill": skill, "step": 0, "score": 0, "best": 0, "over": 0, "wins": 0, "losses": 0}
	if kind == "caca":
		p.merge({"cash": 60 + rng.randi() % 9 * 20, "bet": 5, "reels": [0, 1, 2], "spin": 0, "won": 0, "net": 0})
	else:
		_reset(p)
	return p


static func advance(p: Dictionary, minutes: float, limit := 90) -> void:
	var goal := floori(minutes * float(RATE.get(p.kind, 0.0)))
	p.step = maxi(int(p.step), goal - limit)
	while int(p.step) < goal:
		p.step += 1
		match p.kind:
			"cobra": _snake(p)
			"blocos": _blocks(p)
			"minas": _mines(p)
			"cartas": _cards(p)
			"caca": _slot(p)


static func _reset(p: Dictionary) -> void:
	p.over = 0
	p.score = 0
	match p.kind:
		"cobra":
			p.body = [Vector2i(5, 6), Vector2i(4, 6), Vector2i(3, 6)]
			_feed(p)
		"blocos":
			p.well = []
			for y in WELL.y:
				p.well.append(_row())
			p.lines = 0
			p.next = p.rng.randi() % SHAPES.size()
			_piece(p)
		"minas":
			p.mine = {}
			p.open = {}
			p.flag = {}
			p.boom = Vector2i(-1, -1)
			var first := Vector2i(p.rng.randi() % MINES.x, p.rng.randi() % MINES.y)
			while p.mine.size() < BOMBS:
				var c := Vector2i(p.rng.randi() % MINES.x, p.rng.randi() % MINES.y)
				if maxi(absi(c.x - first.x), absi(c.y - first.y)) > 1:
					p.mine[c] = true
			_dig(p, first)
		"cartas":
			_deal(p)


static func _lose(p: Dictionary, wait: int) -> void:
	p.best = maxi(int(p.best), int(p.score))
	p.losses += 1
	p.over = wait


## Verdadeiro enquanto mostra "fim de jogo"; depois recomeça.
static func _paused(p: Dictionary) -> bool:
	if int(p.over) <= 0:
		return false
	p.over -= 1
	if int(p.over) == 0:
		_reset(p)
	return true


# ------------------------------------------------------------------ cobrinha

static func _feed(p: Dictionary) -> void:
	for i in 60:
		var c := Vector2i(p.rng.randi() % FIELD.x, p.rng.randi() % FIELD.y)
		if not c in p.body:
			p.food = c
			return


static func _snake(p: Dictionary) -> void:
	if _paused(p):
		return
	var head: Vector2i = p.body[0]
	var dir := _hunt(p)
	if p.rng.randf() < 0.012 * (1.25 - float(p.skill)):
		dir = SIDES[p.rng.randi() % 4]          # escorregou na tecla
	var to := head + dir
	if dir == Vector2i.ZERO or not Rect2i(Vector2i.ZERO, FIELD).has_point(to) or to in p.body.slice(0, -1):
		_lose(p, 16)
		return
	p.body.push_front(to)
	if to == p.food:
		p.score += 10
		p.best = maxi(int(p.best), int(p.score))
		_feed(p)
	else:
		p.body.pop_back()


## Menor caminho até a comida. Sem caminho, vai para o lado com mais espaço.
static func _hunt(p: Dictionary) -> Vector2i:
	var wall := {}
	for c: Vector2i in p.body.slice(0, -1):
		wall[c] = true
	var from := {p.body[0]: Vector2i.ZERO}
	var line: Array = [p.body[0]]
	var i := 0
	while i < line.size():
		var c: Vector2i = line[i]
		i += 1
		if c == p.food:
			return from[c]
		for s: Vector2i in SIDES:
			var n := c + s
			if n.x < 0 or n.y < 0 or n.x >= FIELD.x or n.y >= FIELD.y or wall.has(n) or from.has(n):
				continue
			from[n] = s if from[c] == Vector2i.ZERO else from[c]
			line.append(n)
	if line.size() < 2:
		return Vector2i.ZERO
	return from[line[-1]]


# ------------------------------------------------------------------ blocos

static func _row() -> PackedInt32Array:
	var r := PackedInt32Array()
	r.resize(WELL.x)
	return r


static func turned(kind: int, turns: int) -> Array:
	var cells: Array = SHAPES[kind]
	for i in turns % 4:
		var low := Vector2i(9, 9)
		var out: Array = []
		for c: Array in cells:
			out.append([-int(c[1]), int(c[0])])
			low = low.min(Vector2i(-int(c[1]), int(c[0])))
		cells = out.map(func(c: Array) -> Array: return [c[0] - low.x, c[1] - low.y])
	return cells


static func _fits(well: Array, cells: Array, x: int, y: int) -> bool:
	for c: Array in cells:
		var cx: int = x + c[0]
		var cy: int = y + c[1]
		if cx < 0 or cx >= WELL.x or cy >= WELL.y or cy >= 0 and well[cy][cx] != 0:
			return false
	return true


static func _piece(p: Dictionary) -> void:
	p.shape = p.next
	p.next = p.rng.randi() % SHAPES.size()
	p.turn = 0
	p.x = 3
	p.y = -1
	var best := -INF
	p.to_x = 3
	p.to_turn = 0
	for turn in (1 if p.shape == 1 else 4):
		var cells := turned(p.shape, turn)
		for x in WELL.x:
			if not _fits(p.well, cells, x, -2):
				continue
			var y := -2
			while _fits(p.well, cells, x, y + 1):
				y += 1
			var worth: float = _judge(p.well, cells, x, y) + p.rng.randf() * (1.0 - float(p.skill)) * 3.4
			if worth > best:
				best = worth
				p.to_x = x
				p.to_turn = turn


static func _judge(well: Array, cells: Array, x: int, y: int) -> float:
	var put := {}
	for c: Array in cells:
		put[Vector2i(x + c[0], y + c[1])] = true
	var lines := 0
	for r in WELL.y:
		var full := true
		for col in WELL.x:
			if well[r][col] == 0 and not put.has(Vector2i(col, r)):
				full = false
				break
		lines += int(full)
	var high := 0
	var holes := 0
	var bumps := 0
	var last := -1
	for col in WELL.x:
		var h := 0
		for r in WELL.y:
			if well[r][col] != 0 or put.has(Vector2i(col, r)):
				if h == 0:
					h = WELL.y - r
			elif h > 0:
				holes += 1
		high += h
		if last >= 0:
			bumps += absi(h - last)
		last = h
	return -0.51 * high + 0.76 * lines - 0.6 * holes - 0.18 * bumps - (6.0 if y < 0 else 0.0)


static func _blocks(p: Dictionary) -> void:
	if _paused(p):
		return
	if p.turn != p.to_turn:
		var cells := turned(p.shape, int(p.turn) + 1)
		if _fits(p.well, cells, p.x, p.y):
			p.turn = int(p.turn) + 1
	elif p.x != p.to_x:
		var nx: int = p.x + signi(int(p.to_x) - int(p.x))
		if _fits(p.well, turned(p.shape, p.turn), nx, p.y):
			p.x = nx
	var cells := turned(p.shape, p.turn)
	var fall := 2 if p.turn == p.to_turn and p.x == p.to_x and int(p.y) > 1 else 1
	for i in fall:
		if _fits(p.well, cells, p.x, int(p.y) + 1):
			p.y += 1
			continue
		for c: Array in cells:
			if int(p.y) + int(c[1]) < 0:
				_lose(p, 18)
				return
			p.well[int(p.y) + int(c[1])][int(p.x) + int(c[0])] = int(p.shape) + 1
		var kept: Array = p.well.filter(func(r: PackedInt32Array) -> bool: return 0 in r)
		var gone: int = WELL.y - kept.size()
		for k in gone:
			kept.push_front(_row())
		p.well = kept
		p.lines += gone
		p.score += [4, 100, 300, 500, 800][gone]
		p.best = maxi(int(p.best), int(p.score))
		_piece(p)
		return


# ------------------------------------------------------------------ campo minado

static func around(c: Vector2i) -> Array:
	var out: Array = []
	for y in range(maxi(0, c.y - 1), mini(MINES.y, c.y + 2)):
		for x in range(maxi(0, c.x - 1), mini(MINES.x, c.x + 2)):
			if Vector2i(x, y) != c:
				out.append(Vector2i(x, y))
	return out


static func count(p: Dictionary, c: Vector2i) -> int:
	return around(c).filter(func(n: Vector2i) -> bool: return p.mine.has(n)).size()


static func _dig(p: Dictionary, c: Vector2i) -> void:
	var line: Array = [c]
	while not line.is_empty():
		var at: Vector2i = line.pop_back()
		if p.open.has(at):
			continue
		var n := count(p, at)
		p.open[at] = n
		p.flag.erase(at)
		p.score += 1
		if n == 0:
			line.append_array(around(at))


static func _mines(p: Dictionary) -> void:
	if _paused(p):
		return
	var edge: Array = []
	for c: Vector2i in p.open:
		for n: Vector2i in around(c):
			if not p.open.has(n) and not p.flag.has(n) and not n in edge:
				edge.append(n)
	if edge.is_empty():
		_lose(p, 8)
		return
	var pick: Vector2i = edge[p.rng.randi() % edge.size()]
	p.cursor = pick
	if p.mine.has(pick):
		if p.rng.randf() < 0.1 * (1.15 - float(p.skill)):
			p.boom = pick
			_lose(p, 7)
		else:
			p.flag[pick] = true
		return
	_dig(p, pick)
	if p.open.size() == MINES.x * MINES.y - BOMBS:
		p.wins += 1
		p.score += 200
		p.best = maxi(int(p.best), int(p.score))
		p.over = 7


# ------------------------------------------------------------------ paciência

static func _deal(p: Dictionary) -> void:
	var deck := range(52)
	for i in range(51, 0, -1):
		var j: int = p.rng.randi() % (i + 1)
		var keep: int = deck[i]
		deck[i] = deck[j]
		deck[j] = keep
	p.piles = []
	for i in 7:
		var pile: Array = []
		for k in i + 1:
			pile.append([deck.pop_back(), k == i])
		p.piles.append(pile)
	p.stock = deck
	p.waste = []
	p.home = [0, 0, 0, 0]
	p.idle = 0


static func _red(card: int) -> bool:
	return card / 13 in [1, 2]


static func _onto(card: int, pile: Array) -> bool:
	if pile.is_empty():
		return card % 13 == 12
	var top: Array = pile[-1]
	return top[1] and top[0] % 13 == card % 13 + 1 and _red(top[0]) != _red(card)


static func _cards(p: Dictionary) -> void:
	if _paused(p):
		return
	p.idle += 1
	# Para a casa do naipe.
	for pile: Array in p.piles:
		if not pile.is_empty() and int(p.home[pile[-1][0] / 13]) == pile[-1][0] % 13:
			p.home[pile[-1][0] / 13] += 1
			pile.pop_back()
			_turn_up(p, pile)
			return _scored(p, 10)
	if not p.waste.is_empty() and int(p.home[p.waste[-1] / 13]) == p.waste[-1] % 13:
		p.home[p.waste.pop_back() / 13] += 1
		return _scored(p, 10)
	# Vira carta escondida movendo a sequência inteira.
	for pile: Array in p.piles:
		var at := 0
		while at < pile.size() and not pile[at][1]:
			at += 1
		if at >= pile.size() or at == 0 and pile[0][0] % 13 == 12:
			continue
		for other: Array in p.piles:
			if other != pile and _onto(pile[at][0], other):
				other.append_array(pile.slice(at))
				pile.resize(at)
				_turn_up(p, pile)
				return _scored(p, 5)
	if not p.waste.is_empty():
		for pile: Array in p.piles:
			if _onto(p.waste[-1], pile):
				pile.append([p.waste.pop_back(), true])
				return _scored(p, 5)
	if p.stock.is_empty():
		if p.waste.is_empty() or int(p.idle) > 30:
			_lose(p, 6)
			return
		p.stock = p.waste.duplicate()
		p.stock.reverse()
		p.waste = []
	else:
		p.waste.append(p.stock.pop_back())


static func _turn_up(p: Dictionary, pile: Array) -> void:
	if not pile.is_empty():
		pile[-1][1] = true
	if int(p.home[0]) + int(p.home[1]) + int(p.home[2]) + int(p.home[3]) == 52:
		p.wins += 1
		p.over = 9


static func _scored(p: Dictionary, points: int) -> void:
	p.idle = 0
	p.score += points
	p.best = maxi(int(p.best), int(p.score))


# ------------------------------------------------------------------ caça-níquel

static func _slot(p: Dictionary) -> void:
	p.won = 0
	if int(p.cash) < int(p.bet):
		p.cash += 50          # "só mais cinquenta"
		p.net -= 0
	p.cash -= p.bet
	p.net -= p.bet
	p.spin += 1
	var r: Array = [p.rng.randi() % 6, p.rng.randi() % 6, p.rng.randi() % 6]
	if p.rng.randf() < 0.34:
		r[1] = r[0]          # quase sempre "quase"
	p.reels = r
	if r[0] == r[1] and r[1] == r[2]:
		p.won = int(p.bet) * int(PAYS[REELS[r[0]]]) / 5
	elif r[0] == r[1]:
		p.won = 3
	p.cash += p.won
	p.net += p.won
	p.score = maxi(int(p.score), int(p.won))
	if p.rng.randf() < 0.12:
		p.bet = [5, 10, 20][p.rng.randi() % 3]
