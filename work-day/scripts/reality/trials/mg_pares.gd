extends "res://scripts/reality/trials/mg_base.gd"
## Pares da memória: 20 cartas, 10 símbolos.

const N := 20
const COLS := [Color("ffc93c"), Color("ff8a3c"), Color("19e3ff"), Color("ffd977"), Color("ff2e7e"), Color("b9a5ff"), Color("ffe14d"), Color("4db8ff"), Color("3df08f"), Color("ff7ac0")]
var cards: Array[int] = []
var up: Array[float] = []      # 0 virada para baixo, 1 mostrando
var open: Array[int] = []
var got := {}
var pairs := 0
var tries := 0
var lock := 0.0
var cur := 0
var end_t := -1.0
var _mem := {}
var _wait := 0.6
var peek := 0.0
var shake_c := {}


func setup() -> void:
	title = "Pares"
	hint = "Clique em duas cartas (ou setas e ESPAÇO) e ache os 10 pares antes do tempo acabar"
	time_total = lerpf(66.0, 54.0, d)
	curve = [[0.0, 0.0], [0.5, 0.15], [1.0, 0.35], [1.2, 0.45], [1.35, 0.6], [1.53, 0.87], [1.65, 1.0]]
	for i in N:
		cards.append(i / 2)
		up.append(0.0)
	for i in range(N - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var a := cards[i]
		cards[i] = cards[j]
		cards[j] = a
	peek = lerpf(2.2, 1.0, d)


func rect(i: int) -> Rect2:
	return Rect2(268 + 150 * (i % 5), 104 + 138 * (i / 5), 138, 126)


func tick(dt: float) -> void:
	peek -= dt
	if lock > 0.0:
		lock -= dt
		if lock <= 0.0:
			open.clear()
	for i in N:
		var want := 1.0 if (got.has(i) or i in open or peek > 0.0) else 0.0
		up[i] = move_toward(up[i], want, dt * 6.0)
	if pairs == 10:
		if end_t < 0.0:
			end_t = t
		if t > end_t + 0.7:
			done = true


func _flip(i: int) -> void:
	if peek > 0.0 or lock > 0.0 or i in open or got.has(i) or open.size() >= 2:
		return
	open.append(i)
	h.snd("carta")
	if open.size() == 2:
		tries += 1
		if cards[open[0]] == cards[open[1]]:
			for k in open:
				got[k] = true
				h.burst(rect(k).get_center(), 16, COLS[cards[k]], 280)
			pairs += 1
			h.snd("ponto")
			h.pop(rect(open[1]).get_center(), "PAR!", C_GREEN, 40)
			open.clear()
		else:
			lock = lerpf(0.65, 0.95, d)
			h.snd("erro_leve")


func click(p: Vector2, down: bool) -> void:
	if down:
		for i in N:
			if rect(i).has_point(p):
				cur = i
				_flip(i)


func key(k: String, down: bool) -> void:
	if not down:
		return
	match k:
		"esq": cur = cur - 1 if cur % 5 > 0 else cur + 4
		"dir": cur = cur + 1 if cur % 5 < 4 else cur - 4
		"cima": cur = posmod(cur - 5, N)
		"baixo": cur = posmod(cur + 5, N)
		"acao", "ok": _flip(cur)


func raw() -> float:
	if pairs < 10:
		return pairs / 10.0
	return 1.0 + (time_total - end_t) / time_total


func hud() -> String:
	return "%d/10 PARES" % pairs


func summary() -> String:
	return "%d pares em %d tentativas" % [pairs, tries]


func bot(p: float, dt: float) -> void:
	for k in open:
		if not _mem.has(k) and rng.randf() < lerpf(0.35, 0.97, p):
			_mem[k] = cards[k]
	if peek > 0.0 or lock > 0.0 or pairs == 10:
		return
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = lerpf(1.35, 0.5, p) * rng.randf_range(0.75, 1.35)
	for k: int in _mem.keys():      # esquecimento
		if rng.randf() < lerpf(0.05, 0.004, p):
			_mem.erase(k)
	var pick := -1
	if open.size() == 1:
		for k: int in _mem:
			if k != open[0] and not got.has(k) and _mem[k] == cards[open[0]]:
				pick = k
	else:
		for a: int in _mem:
			for b: int in _mem:
				if a < b and _mem[a] == _mem[b] and not got.has(a):
					pick = a
	if pick < 0:
		var free := []
		for k in N:
			if not got.has(k) and not k in open and not _mem.has(k):
				free.append(k)
		if free.is_empty():
			for k in N:
				if not got.has(k) and not k in open:
					free.append(k)
		pick = free[rng.randi() % free.size()]
	click(rect(pick).get_center(), true)


func draw() -> void:
	h.light(Vector2(640, 380), 560, Color(C_MAG, 0.08))
	for i in N:
		var r := rect(i)
		var c := r.get_center()
		var f := up[i]
		var sx := maxf(0.04, absf(cos(f * PI)))
		var hov: bool = i == cur or r.has_point(h.mouse)
		var wob := sin(h.life * 40.0) * 3.0 if lock > 0.0 and i in open and lock < 0.6 else 0.0
		h.push_xf(c + Vector2(wob, -4 if hov and f < 0.5 else 0), 0.0, Vector2(sx, 1))
		var q := Rect2(-r.size * 0.5, r.size)
		h.rbox(Rect2(q.position + Vector2(0, 6), q.size), Color(0, 0, 0, 0.35), 16)
		if f > 0.5:
			var ic := cards[i]
			var col: Color = COLS[ic]
			h.rbox(q, Color("f1f3ff") if not got.has(i) else Color("20305c"), 16, 4, col)
			icon(ic, Vector2.ZERO, 38, col.darkened(0.12) if not got.has(i) else Color(col, 0.75))
		else:
			h.rbox(q, Color("27307a"), 16, 3, C_CYAN if hov else Color("4350ae"))
			h.rbox(q.grow(-12), Color("1d2560"), 10, 2, Color("3a479c"))
			icon(9, Vector2.ZERO, 26, Color(C_MAG, 0.95))
		h.reset_xf()
	h.txt("TENTATIVAS", Vector2(140, 300), 24, C_DIM)
	h.txt(str(tries), Vector2(140, 366), 70, C_WHITE)
	h.txt("PARES", Vector2(1140, 300), 24, C_DIM)
	h.txt(str(pairs), Vector2(1140, 366), 70, C_YEL)
	if peek > 0.0:
		h.rbox(Rect2(1040, 420, 200, 48), C_MAG, 24)
		h.txt("DECORE!", Vector2(1140, 455), 32, C_WHITE, 0, "t")
