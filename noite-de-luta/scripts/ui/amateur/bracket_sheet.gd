extends "res://scripts/ui/amateur/wall_parts.gd".Sheet
## A chave do campeonato, na folha que a organização prega na parede: os nomes da primeira rodada vêm impressos e o
## resto é preenchido à caneta conforme as lutas acabam. Serve à folha que abre na tela e ao quadro do ginásio em 3D.
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const INK := Color("#121110")
const PEN := Color("#1F3C8A")
const RED := Color("#D20A0A")
const DAYS := [["sáb"], ["sáb", "dom"], ["sex", "sáb", "dom"], ["qui", "sex", "sáb", "dom"]]

var head := ""
var sub := ""
var rounds := 1
## Uma coluna por rodada e a do campeão: cada vaga é {"id","name","short","nat","me"} ou vazia.
var cols: Array = []
## Luta de cada rodada: [vencedor 0/1 ou -1, como acabou].
var outs: Array = []
var heads: Array = []
var flags := false
## Contagem da caneta em segundos. Negativo: tudo já escrito.
var ink_t := -1.0
var ink_end := 0.0
var still := false ## quadro do ginásio: sem tachinha nem animação
var _when := {} ## "rodada:vaga" -> segundo em que o nome aparece
var _told := 0


func _init() -> void:
	super()
	tint = Color("#F1EEE6")
	pins = 2
	pin = Color("#D20A0A")
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_ARROW


func deal(w: GameWorld, f: Fighter, c: Dictionary) -> void:
	var ev: Dictionary = c.ev
	var kind: Dictionary = Am.KINDS[String(ev.k)]
	rounds = (kind.plan as Array).size()
	flags = String(ev.k) in ["cont", "mun"]
	head = Am.title(ev)
	sub = "%s · %s" % [Matchmaker.division_name(f.division), String(ev.city)]
	cols = []
	outs = []
	heads = []
	var span: Array = DAYS[int((kind.plan as Array).back())]
	var start := (c.tree[0] as Array).size()
	for r in rounds + 1:
		var slots: Array = []
		var left := start * 2 >> r
		slots.resize(left)
		slots.fill({})
		cols.append(slots)
		outs.append([])
		if r < rounds:
			heads.append([Am.round_name(left, String(ev.k)), I18n.t(String(span[int(kind.plan[r])]))])
		else:
			heads.append([I18n.t("Campeão") if not f.is_female() else I18n.t("Campeã"), ""])
	for r in mini((c.tree as Array).size(), rounds):
		var rows: Array = c.tree[r]
		for i in rows.size():
			var m: Array = rows[i]
			for s in 2:
				cols[r][i * 2 + s] = _slot(w, f, int(m[s]))
			outs[r].append([int(m[2]), _how(m)])
			if int(m[2]) >= 0:
				cols[r + 1][i] = _slot(w, f, int(m[int(m[2])]))
	queue_redraw()


## Antes do sorteio: a folha está na parede com as linhas vazias.
func blank(note: String) -> void:
	sub = note
	for r in cols.size():
		(cols[r] as Array).fill({})
		outs[r] = []
	queue_redraw()


static func _how(m: Array) -> String:
	match String(m[3]):
		"KO", "TKO":
			return "%s %dR" % [String(m[3]), int(m[4])]
		"FIN":
			return I18n.t("finalização") + " %dR" % int(m[4])
		"WO":
			return "WO"
		"DEC":
			return I18n.t("pontos")
	return ""


static func _slot(w: GameWorld, f: Fighter, id: int) -> Dictionary:
	var c := Am.who(w, f, id)
	if c == null:
		return {}
	return {"id": id, "name": c.display_name(), "short": c.last, "nat": c.nation, "me": id == f.id}


## Sorteio: os nomes caem um a um na folha e o do atleta é o último.
func draw_lots() -> void:
	var order: Array = []
	var mine := -1
	for i in (cols[0] as Array).size():
		if bool((cols[0][i] as Dictionary).get("me", false)):
			mine = i
		else:
			order.append(i)
	var r := RandomNumberGenerator.new()
	r.seed = hash([head, mine])
	for i in range(order.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	_when = {}
	var step := clampf(1.5 / maxf(1.0, order.size()), 0.10, 0.3)
	for i in order.size():
		_when["0:%d" % order[i]] = 0.25 + step * i
	ink_end = 0.25 + step * order.size() + 0.35
	_when["0:%d" % mine] = ink_end
	ink_end += 0.5
	_start()


## Resultado: a caneta preenche a coluna da rodada que acabou de acontecer. A do atleta sai primeiro.
func write_round(r: int, all := false) -> void:
	_when = {}
	var t := 0.3
	for x in range(r, rounds if all else r + 1):
		var next: Array = cols[x + 1]
		var order := range(next.size())
		order.sort_custom(func(a: int, b: int) -> bool:
			return int(bool((next[a] as Dictionary).get("me", false))) > int(bool((next[b] as Dictionary).get("me", false))) if bool((next[a] as Dictionary).get("me", false)) != bool((next[b] as Dictionary).get("me", false)) else a < b)
		for i: int in order:
			_when["%d:%d" % [x + 1, i]] = t
			t += 0.26
	ink_end = t + 0.3
	_start()


func _start() -> void:
	_told = 0
	ink_t = 0.0
	if not Anim.on():
		ink_t = ink_end
	set_process(true)
	queue_redraw()


func writing() -> bool:
	return ink_t >= 0.0 and ink_t < ink_end


func skip() -> void:
	ink_t = ink_end
	queue_redraw()


func _process(delta: float) -> void:
	if ink_t < 0.0:
		set_process(false)
		return
	ink_t += delta
	var n := 0
	for key: String in _when:
		if float(_when[key]) <= ink_t:
			n += 1
	if n > _told:
		_told = n
		AudioManager.play("tab" if n < _when.size() else "bate", -12.0 if n < _when.size() else -6.0, 0.08)
	if ink_t >= ink_end:
		ink_t = -1.0
		set_process(false)
	queue_redraw()


## Quanto do nome desta vaga já está no papel (0 a 1).
func _seen(r: int, i: int) -> float:
	if ink_t < 0.0:
		return 1.0
	var key := "%d:%d" % [r, i]
	if not _when.has(key):
		return 1.0
	return clampf((ink_t - float(_when[key])) / 0.24, 0.0, 1.0)


## Altura que a folha pede para esta chave.
static func tall_for(first: int, wide: float) -> float:
	var portrait := wide < 700.0 * Z.k
	return (126.0 + (52.0 if portrait else 40.0) * first * 2.0 + 24.0) * Z.k if first > 1 else 300.0 * Z.k


func _draw() -> void:
	var k := size.x / 1180.0 if still else Z.k
	var m := 24.0 * k
	PosterLabel.print_line(self, Rect2(m, 22 * k, size.x - m * 2, 42 * k), head.to_upper(), roundi(40 * k), INK, 106.0)
	text(sub, Vector2(m, 88 * k), roundi(19 * k), Color("#5F584B"), 650.0, 92.0, size.x - m * 2)
	if cols.is_empty():
		return
	draw_rect(Rect2(m, 98 * k, size.x - m * 2, 3), INK)
	var n := (cols[0] as Array).size()
	var area := Rect2(m, 134 * k, size.x - m * 2, size.y - 158 * k)
	var tight := size.x < 760.0 * k
	# A primeira coluna leva o nome inteiro; as outras, o sobrenome.
	var count := rounds + 1
	var share := 0.40 if tight else 0.32
	if rounds == 1:
		share = 0.56
	var first := area.size.x * share
	var rest := (area.size.x - first) / rounds
	var xs: Array = []
	for r in count:
		xs.append(area.position.x + (0.0 if r == 0 else first + rest * (r - 1)))
	var ys: Array = []
	for r in count:
		var row: Array = []
		for i in n >> r:
			row.append(area.position.y + area.size.y * (i + 0.72) / n if r == 0 else (float(ys[r - 1][i * 2]) + float(ys[r - 1][i * 2 + 1])) * 0.5)
		ys.append(row)
	var px := roundi(clampf(area.size.y / n * 0.52, 15.0 * k, 24.0 * k))
	for r in count:
		var wide: float = (first if r == 0 else rest) - 14.0 * k
		var h: Array = heads[r]
		text(String(h[0]) + (("  " + String(h[1])) if String(h[1]) != "" and not tight else ""), Vector2(float(xs[r]), 124 * k), roundi((15 if tight else 17) * k), RED if r == rounds else Color("#5F584B"), 750.0, 84.0, wide)
		for i in (cols[r] as Array).size():
			var who: Dictionary = cols[r][i]
			var y: float = ys[r][i]
			var x: float = xs[r]
			var seen := _seen(r, i)
			var me := bool(who.get("me", false))
			if me and seen > 0.0:
				draw_rect(Rect2(x - 4 * k, y - px * 1.04, (wide + 6 * k) * seen, px * 1.28), Color("#FFE14A"))
			draw_line(Vector2(x, y + px * 0.30), Vector2(x + wide + 7 * k, y + px * 0.30), Color(INK, 0.75), maxf(1.0, 2.0 * k))
			if r < rounds and i % 2 == 0:
				var bottom: float = ys[r][i + 1]
				draw_line(Vector2(x + wide + 7 * k, y + px * 0.30), Vector2(x + wide + 7 * k, bottom + px * 0.30), Color(INK, 0.75), maxf(1.0, 2.0 * k))
			if who.is_empty() or seen <= 0.0:
				continue
			var at := Vector2(x + 2 * k, y)
			if flags and r == 0:
				_flag(Rect2(at + Vector2(0, -px * 0.82), Vector2(px * 1.35, px * 0.90)), String(who.nat))
				at.x += px * 1.62
			var words := String(who.name) if r == 0 and not (tight and flags) else String(who.short)
			if r > 0 and Fonts.cut(750.0, 84.0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
				# Coluna estreita: à mão ninguém escreve o sobrenome composto inteiro.
				words = words.get_slice(" ", words.get_slice_count(" ") - 1)
			if r > 0:
				words = words.substr(0, ceili(words.length() * seen))
			# Impresso na primeira coluna, escrito à mão nas outras.
			var w := text(words, at, px if r == 0 else roundi(px * 1.06), INK if r == 0 else PEN, 850.0 if me else (650.0 if r == 0 else 750.0), 90.0 if r == 0 else 84.0, x + wide - at.x)
			if r == 0 and seen < 1.0:
				draw_rect(Rect2(at + Vector2(w * seen, -px), Vector2(w * (1.0 - seen) + 2, px * 1.25)), tint)
			if r < rounds and i >> 1 < (outs[r] as Array).size():
				var out: Array = outs[r][i >> 1]
				var told := _seen(r + 1, i >> 1)
				if int(out[0]) >= 0 and int(out[0]) != i % 2 and told > 0.0:
					# Quem perdeu leva o risco.
					draw_line(at + Vector2(-3 * k, -px * 0.28), at + Vector2((w + 6 * k) * told - 3 * k, -px * 0.42), Color(RED, 0.85), 2.6 * k, true)
			if r > 0 and seen >= 1.0:
				var how := String(outs[r - 1][i][1]) if i < (outs[r - 1] as Array).size() else ""
				if how != "":
					text(how, Vector2(x + 2 * k, y + px * 1.16), roundi(px * 0.70), Color(RED, 0.9), 700.0, 84.0, wide)
	if not still:
		pin_it()


func _flag(r: Rect2, code: String) -> void:
	var at := Flag._codes.find(code)
	if at < 0:
		return
	draw_texture_rect_region(Flag.FLAGS, r, Rect2(104 * (at % 16) + 4, 72 * (at >> 4) + 4, 96, 64))
