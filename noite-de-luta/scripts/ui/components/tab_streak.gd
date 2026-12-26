class_name TabStreak
extends RefCounted
## A marca da opção escolhida (o filete das abas, a chapa dos filtros) desliza da opção antiga
## para a nova. Quase toda tela remonta o conteúdo quando a aba muda; por isso o ponto de partida
## fica guardado aqui, pela lista de opções, e quem nasce em seguida com a mesma lista parte dele.
## Só anima logo depois de um toque: voltar a uma tela não repete o movimento.

const DUR := 0.17
const FRESH_MS := 1500

static var _last: Dictionary = {}


## `host` desenha a marca por baixo dos botões; `row` guarda os botões (pode ser o próprio host).
static func wire(host: Control, row: Control, buttons: Dictionary, selected: String) -> void:
	var keys := buttons.keys()
	# Chaves e textos: duas faixas da mesma tela podem ter as mesmas chaves ("0", "1").
	var sig := "|".join(PackedStringArray(keys)) + "|" + "|".join(PackedStringArray(buttons.values().map(func(b: Button) -> String: return b.text)))
	for key: String in keys:
		var b: Button = buttons[key]
		b.button_down.connect(func():
			for other: Button in buttons.values():
				if is_instance_valid(other) and other.button_pressed and other != b:
					_last = {"sig": sig, "to": key, "x": other.position.x, "w": other.size.x, "at": Time.get_ticks_msec()}
					return)
		# O filtro que não remonta a tela troca de botão no lugar.
		b.toggled.connect(func(on: bool):
			if on and b.is_inside_tree():
				_slide.call_deferred(host, row, b, sig, key))
	if buttons.has(selected):
		var chosen: Button = buttons[selected]
		if _is_fresh(sig, selected):
			chosen.ready.connect(func(): _slide(host, row, chosen, sig, selected), CONNECT_ONE_SHOT)


static func _is_fresh(sig: String, key: String) -> bool:
	return Anim.on() and _last.get("sig", "") == sig and _last.get("to", "") == key \
			and Time.get_ticks_msec() - int(_last.get("at", 0)) < FRESH_MS


## Sem tipo nos três primeiros: a chamada adiada pode chegar depois de a tela ter sido remontada.
static func _slide(host: Variant, row: Variant, b: Variant, sig: String, key: String) -> void:
	if not is_instance_valid(host) or not is_instance_valid(row) or not is_instance_valid(b) or b.is_queued_for_deletion() or not b.is_inside_tree() or not _is_fresh(sig, key):
		return
	var plate: StyleBox = b.get_theme_stylebox(&"pressed")
	if plate == null or b.has_meta(&"streak"):
		return
	var from_x := float(_last["x"])
	var from_w := float(_last["w"])
	_last = {}
	b.set_meta(&"streak", true)
	# Durante o deslize o botão fica sem a marca: quem a desenha é a caixa, no caminho.
	var bare := StyleBoxEmpty.new()
	for side in 4:
		bare.set_content_margin(side, plate.get_margin(side))
	var had: bool = b.has_theme_stylebox_override(&"pressed")
	b.add_theme_stylebox_override(&"pressed", bare)
	b.add_theme_stylebox_override(&"hover_pressed", bare)
	var k := [0.0]
	var paint := func():
		if not is_instance_valid(b) or k[0] >= 1.0:
			return
		var off: Vector2 = row.position if row != host else Vector2.ZERO
		var x := lerpf(from_x, b.position.x, k[0])
		var w := lerpf(from_w, b.size.x, k[0])
		host.draw_style_box(plate, Rect2(off + Vector2(x, b.position.y), Vector2(w, b.size.y)))
	host.draw.connect(paint)
	var tw: Tween = b.create_tween()
	tw.tween_method(func(v: float):
		k[0] = v
		host.queue_redraw(), 0.0, 1.0, DUR).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		k[0] = 1.0
		if host.draw.is_connected(paint):
			host.draw.disconnect(paint)
		b.remove_theme_stylebox_override(&"hover_pressed")
		if had:
			b.add_theme_stylebox_override(&"pressed", plate)
		else:
			b.remove_theme_stylebox_override(&"pressed")
		b.remove_meta(&"streak")
		host.queue_redraw())
