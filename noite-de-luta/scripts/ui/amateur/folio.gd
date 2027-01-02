extends Control
## Uma folha no meio da tela, com o resto escurecido atrás e a fita vermelha embaixo. Serve ao ginásio do campeonato e à
## mesa de quem joga sem bonecos.
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Bracket := preload("res://scripts/ui/amateur/bracket_sheet.gd")
const Outcome := preload("res://scripts/ui/amateur/cup_sheet.gd")
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")

var _go := Callable()


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.mouse_filter = MOUSE_FILTER_IGNORE
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)


## Põe a folha. `room` é o tamanho da tela; `go` roda na fita vermelha e em qualquer tecla de confirmar.
func lay(sheet: Control, span: Vector2, room: Vector2, go: Callable, words := "") -> void:
	_go = go
	add_child(sheet)
	var foot := 78.0 * Z.k
	sheet.size = span
	sheet.position = Vector2((room.x - span.x) * 0.5, maxf(14.0, (room.y - span.y - foot) * 0.5))
	var b := Parts.Go.new()
	b.words = words if words != "" else I18n.t("Continuar")
	b.size = Vector2(minf(320.0 * Z.k, room.x - 48.0), 58.0 * Z.k)
	b.position = Vector2((room.x - b.size.x) * 0.5, sheet.position.y + span.y + 12.0 * Z.k)
	b.focus_mode = FOCUS_NONE
	b.pressed.connect(turn)
	add_child(b)
	if Anim.on():
		sheet.pivot_offset = span * 0.5
		sheet.scale = Vector2(0.94, 0.94)
		modulate.a = 0.0
		var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet, ^"scale", Vector2.ONE, 0.20)
		tw.tween_property(self, ^"modulate:a", 1.0, 0.14)


func turn() -> void:
	if _go.is_valid():
		AudioManager.click()
		_go.call()


## A chave na tela. `kind`: "ver" só abre, "sorteio" escreve os nomes um a um, "rodada" escreve os resultados novos.
func tree(w: GameWorld, f: Fighter, c: Dictionary, room: Vector2, kind: String, done: Callable) -> void:
	var sh := Bracket.new()
	sh.deal(w, f, c)
	var tall := room.y > room.x
	var wide := room.x - 32.0 if tall else minf(room.x - 90.0, 1240.0 * Z.k)
	var first := (c.tree[0] as Array).size()
	var high := clampf(Bracket.tall_for(first, wide), 320.0 * Z.k, room.y - 126.0 * Z.k)
	if not tall and first > 1:
		high = clampf(high, 560.0 * Z.k, room.y - 126.0 * Z.k)
	lay(sh, Vector2(wide, high), room, func() -> void:
		if sh.writing():
			sh.skip()
		else:
			done.call())
	match kind:
		"sorteio":
			sh.draw_lots()
		"rodada":
			sh.write_round(maxi(0, (c.fights as Array).size() - 1), int(c.get("place", 0)) > 1)


## O que o campeonato deixou: colocação, lutas, pontos e dinheiro.
func outcome(w: GameWorld, f: Fighter, c: Dictionary, out: Dictionary, room: Vector2, done: Callable) -> void:
	var sh := Outcome.new()
	sh.fill(w, f, c, out)
	var span := Vector2(room.x - 36.0 if room.y > room.x else 760.0 * Z.k, 0)
	span.y = minf(sh.tall(span.x), room.y - 110.0 * Z.k)
	lay(sh, span, room, func() -> void:
		if sh.busy():
			sh.skip()
		else:
			done.call(), I18n.t("Ir para casa"))
	sh.start()
