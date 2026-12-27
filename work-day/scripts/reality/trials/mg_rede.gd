extends "res://scripts/reality/trials/mg_base.gd"

const DIRS := [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const PATHS := [[0, 1, 4, 5, 8], [0, 3, 4, 7, 8], [0, 1, 2, 5, 4, 3, 6, 7, 8], [0, 3, 6, 7, 4, 1, 2, 5, 8], [0, 3, 4, 1, 2, 5, 8], [0, 1, 4, 3, 6, 7, 8], [0, 1, 2, 5, 8], [0, 3, 6, 7, 8]]
var target: Array = []
var tile: Array = []
var live: Array = []
var path: Array = []
var solved := 0
var rounds := 4
var wait := 0.0
var think := 0.0
var quality := 0.0


func setup() -> void:
	title = "Sinal no ar"
	hint = "Clique ou use 1 a 9 para girar as peças. Ligue a câmera à antena no canto inferior direito."
	rounds = int(h.def.get("quadros", 4))
	time_total = rounds * lerpf(12.0, 7.0, d)
	_board()


func _board() -> void:
	path = PATHS[rng.randi_range(0, PATHS.size() - 1)]
	tile.clear()
	target.clear()
	for i in 9:
		var j := path.find(i)
		var mask := 3
		if j >= 0:
			var enter := 2 if j == 0 else [1, 3, -1, -3].find(path[j - 1] - i)
			var exit := 0 if j == path.size() - 1 else [1, 3, -1, -3].find(path[j + 1] - i)
			mask = (1 << enter) | (1 << exit)
		target.append(mask)
		var turns := rng.randi_range(1, 3) if i == 0 else rng.randi_range(0, 3)
		for _k in turns: mask = _rot(mask)
		tile.append(mask)
	if tile[0] == target[0]: tile[0] = _rot(tile[0])
	_flow()


func _rot(v: int) -> int: return ((v << 1) & 15) | (v >> 3)
func _pos(i: int) -> Vector2: return Vector2(476 + 164 * (i % 3), 210 + 164 * (i / 3))


func _flow() -> void:
	live.clear()
	var port := 2
	var xy := Vector2i.ZERO
	while xy.x >= 0 and xy.y >= 0 and xy.x < 3 and xy.y < 3:
		var i := xy.y * 3 + xy.x
		if i in live or not (tile[i] & (1 << port)): break
		live.append(i)
		var out := [1, 2, 4, 8].find(tile[i] ^ (1 << port))
		if i == 8 and out == 0:
			solved += 1
			quality = 0.0
			h.burst(_pos(8), 20, C_GREEN)
			h.snd("ponto")
			wait = 0.58
			return
		xy += DIRS[out]
		port = (out + 2) % 4
	quality = maxf(quality, minf(0.75, live.size() / float(path.size() + 1)))


func tick(dt: float) -> void:
	if wait <= 0: return
	wait -= dt
	if wait <= 0:
		if solved >= rounds: done = true
		else: _board()


func key(k: String, down: bool) -> void:
	if not down or wait > 0 or not k.is_valid_int() or int(k) not in range(1, 10): return
	var i := int(k) - 1
	tile[i] = _rot(tile[i])
	_flow()


func click(p: Vector2, down: bool) -> void:
	if down:
		for i in 9:
			if Rect2(_pos(i) - Vector2(79, 79), Vector2(158, 158)).has_point(p): key(str(i + 1), true)


func bot(p: float, dt: float) -> void:
	think -= dt
	if think > 0 or wait > 0: return
	think = lerpf(3.13, 0.2, p)
	if rng.randf() < 0.18 * (1.0 - p):
		h.tap(str(rng.randi_range(1, 9)))
		return
	for i: int in path:
		if tile[i] != target[i]:
			h.tap(str(i + 1))
			return


func raw() -> float: return (solved + quality) / rounds
func hud() -> String: return "%d / %d" % [solved, rounds]
func summary() -> String: return "%d sinais completos em %d" % [solved, rounds]


func draw() -> void:
	h.txt("CÂMERA", Vector2(275, 193), 29, C_CYAN, 0, "t")
	h.txt("ANTENA", Vector2(1000, 521), 29, C_GREEN, 0, "t")
	h.limb(Vector2(250, 210), _pos(0) - Vector2(77, 0), 10, C_CYAN)
	h.limb(_pos(8) + Vector2(77, 0), Vector2(1045, 538), 10, C_GREEN if wait > 0 else C_LINE)
	for i in 9:
		var center := _pos(i)
		var color := (C_GREEN if wait > 0 else C_CYAN) if i in live else C_DIM
		var rect := Rect2(center - Vector2(78, 78), Vector2(156, 156))
		h.rbox(rect, C_PANEL, 15, 3, C_YEL if rect.has_point(h.mouse) else C_LINE)
		for j in 4:
			if tile[i] & (1 << j):
				var v := Vector2(DIRS[j])
				h.limb(center, center + v * 75.0, 23, C_DARK)
				h.limb(center, center + v * 76.0, 10, color)
				if i in live: h.disc(center + v * (22.0 + fposmod(t * 92.0, 49.0)), 5, C_WHITE)
		h.disc(center, 25, C_DARK)
		h.ring(center, 24, color, 3.5)
		h.txt(str(i + 1), center + Vector2(0, 9), 27, color)
