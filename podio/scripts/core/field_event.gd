class_name FieldEvent
extends Sport
## Provas de tentativas: cada atleta tem algumas chances e vale a melhor marca (ou a soma).
## O esporte escreve _begin(n) e chama done(marca) (menor que 0 = queimou).

var tries := 3
var attempt := 0
var marks: Array = []              # por pessoa: lista de marcas
var acting := false
var sum_mode := false
var unit := "m"
var dec := 2
var span := [7.6, 8.6]             # marca do mais fraco e do mais forte
var foul_chance := 0.14
var wait_t := 0.0
var lowest := false
var wait_len := 3.0                # pausa entre tentativas
var quiet := false                 # sem aviso grande a cada marca (tiros)


func _play() -> void:
	for p: Dictionary in people:
		marks.append([])
	next_attempt()


func next_attempt() -> void:
	acting = true
	wait_t = 0.0
	_begin(attempt)


func _begin(_n: int) -> void:
	pass


func done(m: float, note := "") -> void:
	if not acting:
		return
	acting = false
	wait_t = 0.0
	marks[me].append(m)
	var b4 := best(me, attempt)
	if m < 0.0:
		hud.say("QUEIMOU" if note == "" else note, "Tentativa %d de %d" % [attempt + 1, tries], Hud.CORAL, 2.0)
		Sfx.aww(0.6)
	elif quiet:
		pass
	else:
		var sub := note
		if not sum_mode and m > b4 and attempt > 0:
			sub = "SUA MELHOR MARCA" + ("" if note == "" else " · " + note)
		hud.say(Sport.num(m, dec) + " " + unit, sub, Hud.GOLD, 2.4)
		cheer(clampf(inverse_lerp(float(span[0]) * 0.9, float(span[1]), m), 0.2, 1.0))
	_rivals_try()
	attempt += 1
	after(wait_len, _advance)


func _rivals_try() -> void:
	for i in people.size():
		if i != me:
			marks[i].append(rival_mark(i))


func rival_mark(i: int) -> float:
	if rng.randf() < foul_chance:
		return -1.0
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	return lerpf(float(span[0]), float(span[1]), clampf(u + rng.randfn(-0.12, 0.14), -0.2, 1.08))


func _advance() -> void:
	if attempt >= tries:
		finish(standings(), 1.0)
	else:
		next_attempt()


func best(i: int, upto := 99) -> float:
	var b := -1.0
	var s := 0.0
	for k in mini(upto, marks[i].size()):
		var m := float(marks[i][k])
		b = maxf(b, m)
		s += maxf(m, 0.0)
	return s if sum_mode else b


func standings() -> Array:
	var rows: Array = []
	for i in people.size():
		var b := best(i)
		rows.append({"p": people[i], "valor": b, "txt": Sport.num(b, dec) if b >= 0.0 else "sem marca"})
	return Sport.rank(rows)


func draw_board(h: Hud) -> void:
	if marks.is_empty():
		return
	h.board(str(ev["prova"]), standings())
	var x := h.W - 48.0
	h.slab(Rect2(x - 250, 48, 250, 44), Hud.CORAL, 12)
	h.text(Vector2(x - 125, 70), "TENTATIVA %d/%d" % [mini(attempt + 1, tries), tries], 26, Hud.WHITE, "destaque")
	for k in marks[me].size():
		var m := float(marks[me][k])
		h.slab(Rect2(x - 250, 96 + k * 40, 250, 37), Color(Hud.NAVY, 0.88), 12)
		h.text(Vector2(x - 125, 115 + k * 40), Sport.num(m, dec) + " " + unit if m >= 0.0 else "X", 25, Hud.WHITE if m >= 0.0 else Hud.CORAL, "numero")
