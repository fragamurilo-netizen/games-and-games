class_name ContenderKit
extends RefCounted
## A noite do Contender Series impressa na folha do cartaz (regras em ContenderSeries): as cinco lutas frente a frente e, no fim, o
## contrato carimbado em quem fica, nome por nome, na ordem em que o presidente chama. Antes da noite, cada um aparece com o motivo do
## convite. Quem preside a liga carimba com o próprio dedo e só depois anuncia.

## A tinta do carimbo: verde de quem assinou.
const TINTA := Color("#12613F")
## Quem perde a luta perde tinta, como no card impresso. Quem venceu e ficou de fora continua inteiro: só não leva o carimbo.
const GASTO := 0.42
## Segundos de silêncio antes de cada resposta e de leitura depois dela.
const ESPERA := 0.85
const LEITURA := 1.25
## A cena do anúncio na jaula do estúdio.
const FILME := "res://scripts/ui/screens/film_screen.gd"


static func cabe(w: GameWorld, ev: FightEvent) -> bool:
	return ev != null and ev.kind == "dwcs" and Promotions.expanded(w) and not ev.bouts.is_empty()


## `glued`: a folha continua a do cartaz, sem rasgo no alto.
static func noite(w: GameWorld, ev: FightEvent, open_bout: Callable, refresh: Callable, glued := false) -> Palco:
	var out := Palco.new()
	out.build(w, ev, open_bout, refresh, glued)
	return out


## A noite inteira: a linha do alto, as lutas e, para o presidente, a tecla que anuncia.
class Palco extends PaperSheet:
	var _w: GameWorld
	var _ev: FightEvent
	var _refresh: Callable
	var _duels: Array[Duelo] = []
	var _head: Titulo
	var _go: Button
	var _skip := false
	var _live := false

	func build(w: GameWorld, ev: FightEvent, open_bout: Callable, refresh: Callable, glued: bool) -> void:
		_w = w
		_ev = ev
		_refresh = refresh
		if glued:
			torn = Vector4(0, 0, 0, 9)
		_lay()
		var deciding := ContenderSeries.pendente(w) == ev
		var closed := ContenderSeries.fechada(w, ev)
		_head = Titulo.new()
		_head.words = I18n.t("Quem fica?") if deciding else (I18n.t("Contratos da noite") if closed else I18n.t("Ninguém aqui tem contrato"))
		_rows.add_child(_head)
		# Antes, a principal no alto, como em todo card. Depois, a ordem da noite: é nela que os nomes saem.
		var night := Card.bouts(w, ev)
		if not ev.done and not closed:
			night.reverse()
		for b: Bout in night:
			if w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var row := Duelo.new()
			row.build(w, b, deciding, open_bout, _tally, refresh)
			_duels.append(row)
			_rows.add_child(row)
		if deciding:
			_go = UIKit.button("", "PrimaryButton", _announce)
			_go.name = "PCDefault"
			_rows.add_child(UIKit.margin(_go, 18, 14, 18, 4))
		_tally()
		if closed and not deciding and int(ev.report.get("cs_v", 0)) == 0 and w.week - ev.week <= 2 and Anim.on():
			_hide()
			ready.connect(func() -> void: _show_it.call_deferred(), CONNECT_ONE_SHOT)
		elif closed and not deciding:
			ev.report["cs_v"] = 1

	func _tally() -> void:
		var n := 0
		for row in _duels:
			n += row.signed()
		_head.count = str(n) if ContenderSeries.fechada(_w, _ev) else ""
		if _go != null:
			_go.text = I18n.t("Encerrar sem contratos") if n == 0 else (I18n.t("Anunciar 1 contrato") if n == 1 else I18n.t("Anunciar %d contratos") % n)

	func _announce() -> void:
		ContenderSeries.fecha(_w, _ev)
		if _refresh.is_valid():
			_refresh.call()

	func _hide() -> void:
		_live = true
		_head.count = "0"
		for row in _duels:
			row.cover()

	## O anúncio é uma cena na jaula do estúdio; na volta a folha já está completa. Com o cinema desligado, ele sai aqui mesmo.
	func _show_it() -> void:
		var night := Card.bouts(_w, _ev)
		if AppSettings.cinema and not AppSettings.reduce_motion and not night.is_empty() and bool(load(FILME).open(_w, _ev, night.back(), "contratos")):
			_ev.report["cs_v"] = 1
			_live = false
			for row in _duels:
				row.light(true)
				row.finish()
			_tally()
			return
		_play()

	## Um nome por vez, na ordem do anúncio. Tocar em qualquer lugar mostra o resto de uma vez.
	func _play() -> void:
		_ev.report["cs_v"] = 1
		var said := 0
		for fid: int in ContenderSeries.order(_w, _ev):
			var row := _row_of(fid)
			if row == null:
				continue
			if not _skip:
				for other in _duels:
					other.light(other == row)
				_follow(row)
				await _wait(ESPERA)
			if not is_inside_tree():
				return
			said += int(row.reveal(fid, _skip))
			_head.count = str(said)
			if not _skip:
				await _wait(LEITURA)
				if not is_inside_tree():
					return
		for row in _duels:
			row.light(true)
			row.finish()
		_live = false
		_tally()
		for row in _duels:
			if row.mine():
				_follow(row)

	func _wait(sec: float) -> void:
		var t := 0.0
		while t < sec and not _skip and is_inside_tree():
			await get_tree().process_frame
			t += get_process_delta_time()

	func _follow(row: Control) -> void:
		var up := get_parent()
		while up != null and not up is ScrollContainer:
			up = up.get_parent()
		if up != null:
			(up as ScrollContainer).ensure_control_visible(row)

	func _row_of(fid: int) -> Duelo:
		for row in _duels:
			if row.has_fighter(fid):
				return row
		return null

	func _input(e: InputEvent) -> void:
		if _live and ((e is InputEventMouseButton and e.pressed) or e.is_action_pressed(&"ui_accept")):
			_skip = true


## A linha do alto da folha, com a conta dos contratos na outra ponta.
class Titulo extends Control:
	var words := ""
	var count := "":
		set(v):
			if count != v:
				count = v
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 62
		resized.connect(queue_redraw)

	func _draw() -> void:
		var pad := 18.0
		var tail := 0.0
		if count != "":
			tail = PosterLabel.print_line(self, Rect2(size.x - pad - 90.0, 12, 90, 42), count, 46, TINTA, 110.0, HORIZONTAL_ALIGNMENT_RIGHT) + 18.0
		PosterLabel.print_line(self, Rect2(pad, 12, size.x - pad * 2.0 - tail, 42), words.to_upper(), 36, FightPoster.INK, 112.0)
		draw_rect(Rect2(pad, size.y - 4.0, size.x - pad * 2.0, 3.0), Color(FightPoster.INK, 0.85))


## Uma luta: os dois impressos, um de cada lado, o nome embaixo de cada um e, no meio, como acabou.
class Duelo extends VBoxContainer:
	var _w: GameWorld
	var _b: Bout
	var _on_change: Callable
	var _refresh: Callable
	var _top: Linha
	var _line: Label
	var _foot: Control

	func build(w: GameWorld, b: Bout, deciding: bool, open_bout: Callable, on_change: Callable, refresh: Callable) -> void:
		_w = w
		_b = b
		_on_change = on_change
		_refresh = refresh
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override(&"separation", 0)
		_top = Linha.new()
		_top.build(w, b, deciding, _toggle if deciding else Callable(), open_bout)
		add_child(_top)
		_line = UIKit.label("", "Body", true)
		_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line.add_theme_color_override(&"font_color", FightPoster.INK)
		var box := UIKit.margin(_line, 30, 0, 30, 12)
		box.name = "Fala"
		box.visible = false
		add_child(box)
		var thread := ColorRect.new()
		thread.color = Color(FightPoster.INK, 0.35)
		thread.custom_minimum_size.y = 1.5
		thread.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_foot = UIKit.margin(thread, 18, 0, 18, 0)
		_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_foot)
		if ContenderSeries.fechada(w, w.event(b.event_id)) and not deciding:
			finish()

	func has_fighter(fid: int) -> bool:
		return _b.has(fid)

	func mine() -> bool:
		return _w.is_user_fighter(_w.fighter(_b.a)) or _w.is_user_fighter(_w.fighter(_b.b))

	func signed() -> int:
		var n := 0
		for fid: int in [_b.a, _b.b]:
			n += int(bool(ContenderSeries.nota_de(_b, fid).get("ok", false)))
		return n

	func _toggle(fid: int) -> void:
		var on := not bool(ContenderSeries.nota_de(_b, fid).get("ok", false))
		ContenderSeries.marca(_b, fid, on)
		_top.seal(fid, on, true)
		if on:
			Sfx.play("sign", -2.0)
			Sfx.vibrate(18)
		else:
			Sfx.click()
		if _on_change.is_valid():
			_on_change.call()

	## Antes do anúncio: só se sabe quem venceu.
	func cover() -> void:
		get_node(^"Fala").visible = false
		if has_node(^"Proposta"):
			get_node(^"Proposta").free()
		for fid: int in [_b.a, _b.b]:
			_top.seal(fid, false, false)

	func light(on: bool) -> void:
		var to := Color(1, 1, 1, 1.0 if on else 0.34)
		if Anim.on() and is_inside_tree():
			create_tween().tween_property(self, "modulate", to, 0.22)
		else:
			modulate = to

	## A resposta do presidente para um nome. Devolve true quando o contrato saiu.
	func reveal(fid: int, quick: bool) -> bool:
		var ok := bool(ContenderSeries.nota_de(_b, fid).get("ok", false))
		_top.seal(fid, ok, not quick)
		if ok and not quick:
			Sfx.play("sign", -2.0)
			Sfx.vibrate(24)
		_say(fid)
		return ok

	func finish() -> void:
		var last := -1
		for fid: int in [_b.a, _b.b]:
			var ok := bool(ContenderSeries.nota_de(_b, fid).get("ok", false))
			_top.seal(fid, ok, false)
			if int(_b.result.get("winner_id", -1)) == fid or (ok and last < 0):
				last = fid
		for fid: int in [_b.a, _b.b]:
			if bool(ContenderSeries.nota_de(_b, fid).get("ok", false)) and int(_b.result.get("winner_id", -1)) != fid:
				last = fid # O perdedor contratado é a história da luta.
		if last >= 0:
			_say(last)

	func _say(fid: int) -> void:
		var boss := ContenderSeries.manda(_w)
		var text := ContenderSeries.reage(_w, _b, fid) if boss else String(ContenderSeries.nota_de(_b, fid).get("say", ""))
		if text == "":
			return
		_line.text = text if boss else "“%s”" % text
		get_node(^"Fala").visible = true
		_offer(fid)

	## O nome do atleta do jogador saiu: a proposta se responde ali mesmo, embaixo dele.
	func _offer(fid: int) -> void:
		if not _w.is_user_fighter(_w.fighter(fid)) or has_node(^"Proposta"):
			return
		var d := Decisions.find(_w, "promo", fid)
		if d.is_empty() or not bool(ContenderSeries.nota_de(_b, fid).get("ok", false)):
			return
		var box := UIKit.margin(UIKit.button("Responder à proposta", "PrimaryButton", func() -> void: DecisionSheet.open(_w, int(d.id), _refresh)), 18, 0, 18, 14)
		box.name = "Proposta"
		add_child(box)
		move_child(_foot, -1)


## O pedaço impresso da luta. Tocar abre a luta; na mão do presidente, tocar num dos dois dá ou tira o contrato.
class Linha extends Control:
	const FACE := 134.0
	var _b: Bout
	var _ids := [-1, -1]
	var _names := ["", ""]
	var _low := ["", ""]
	var _mid := "VS"
	var _how := ""
	var _div := ""
	var _mine := -1
	var _faces: Array[Portrait] = []
	var _seals: Array[Selo] = []
	var _pale := [false, false]
	var _taps: Array[Toque] = []
	var _halves := false

	func build(w: GameWorld, b: Bout, deciding: bool, toggle: Callable, open_bout: Callable) -> void:
		_b = b
		_halves = deciding
		_ids = [b.a, b.b]
		custom_minimum_size.y = 214
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_div = Matchmaker.division_short(b.division)
		if b.status == "feita":
			var m := String(b.result.get("method", ""))
			_mid = {"KO": I18n.t("Nocaute"), "TKO": I18n.t("Nocaute"), "FIN": I18n.t("Finalização"), "DEC": I18n.t("Decisão"), "EMP": I18n.t("Empate")}.get(m, I18n.t("Sem resultado"))
			_how = I18n.t("%d rounds") % b.rounds if Bout.full_time(b.result) else I18n.t("Round %d, %s") % [int(b.result.get("round", 1)), Fmt.elapsed(float(b.result.get("time", 0.0)))]
		for i in 2:
			var f := w.fighter(_ids[i])
			_names[i] = f.short_name().to_upper()
			if w.is_user_fighter(f):
				_mine = i
			var note := ContenderSeries.nota_de(b, f.id)
			_low[i] = ContenderSeries.why(w, f).trim_suffix(".") if b.status != "feita" else (ContenderSeries.pesou(note) if deciding and not note.is_empty() else f.record_text())
			var face := Portrait.new()
			face.cutout = true
			face.inked = true
			face.flip = i == 1
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			face.setup(Portraits.spec_of(w, f), 192)
			face.custom_minimum_size = Vector2.ZERO
			_faces.append(face)
			add_child(face)
			var mark := Selo.new()
			mark.tilt = -9.0 if i == 0 else 8.0
			_seals.append(mark)
			add_child(mark)
			seal(f.id, bool(note.get("ok", false)), false)
			_pale[i] = b.status == "feita" and b.winner() != f.id and b.winner() >= 0
			face.modulate.a = GASTO if _pale[i] else 1.0
		var spoken := "%s vs %s, %s" % [w.fighter(b.a).display_name(), w.fighter(b.b).display_name(), _mid]
		if deciding:
			for i in 2:
				var who := w.fighter(_ids[i])
				_taps.append(_tap(I18n.t("Dar ou tirar o contrato de %s") % who.display_name(), toggle.bind(who.id)))
		_taps.append(_tap(spoken, open_bout.bind(b) if open_bout.is_valid() else Callable()))
		resized.connect(_place)

	func _tap(words: String, go: Callable) -> Toque:
		var t := Toque.new()
		t.accessibility_name = words
		if go.is_valid():
			t.pressed.connect(go)
		add_child(t)
		move_child(t, 0)
		t.show_behind_parent = true
		return t

	func _place() -> void:
		var side := 14.0
		for i in 2:
			_faces[i].size = Vector2(FACE, FACE)
			_faces[i].position = Vector2(side if i == 0 else size.x - FACE - side, 10.0)
			_seals[i].size = Vector2(FACE, 60.0)
			_seals[i].position = Vector2(_faces[i].position.x, FACE - 46.0)
		if _halves:
			var half := size.x * 0.34
			for i in 2:
				_taps[i].position = Vector2(4.0 if i == 0 else size.x - half - 4.0, 4.0)
				_taps[i].size = Vector2(half, size.y - 12.0)
			_taps[2].position = Vector2(half + 8.0, 4.0)
			_taps[2].size = Vector2(size.x - half * 2.0 - 16.0, size.y - 12.0)
		else:
			_taps[0].position = Vector2(4, 4)
			_taps[0].size = size - Vector2(8, 12)
		queue_redraw()

	func seal(fid: int, on: bool, show: bool) -> void:
		_seals[_ids.find(fid)].set_on(on, show)

	func _draw() -> void:
		if size.x < 120.0:
			return
		var ink := FightPoster.INK
		var pad := 18.0
		var gap := 26.0
		var half := (size.x - pad * 2.0 - gap) * 0.5
		var y := FACE + 14.0
		for i in 2:
			var tone := Color(ink, GASTO) if _pale[i] else ink
			var x := pad if i == 0 else size.x - pad - half
			var side := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
			var wide := PosterLabel.print_line(self, Rect2(x, y, half, 34.0), _names[i], 37, tone, 100.0, side)
			if i == _mine:
				TapeBox.paint(get_canvas_item(), Rect2(x if i == 0 else x + half - wide, y + 33.0, wide, 5.0), UIColors.L_RED, 2.0, 0.0, 0.0, false)
			Toque.write_on(self, _low[i], Rect2(x, y + 40.0, half, 20.0), 19, 640.0, Color(tone, tone.a * 0.82), side)
		var mid := Rect2(FACE + 24.0, 30.0, size.x - (FACE + 24.0) * 2.0, 46.0)
		PosterLabel.print_line(self, mid, _mid.to_upper(), 46 if _b.status == "feita" else 54, ink, 108.0, HORIZONTAL_ALIGNMENT_CENTER)
		var low := 84.0
		for words: String in [_how, _div]:
			if words != "":
				Toque.write_on(self, words, Rect2(mid.position.x, low, mid.size.x, 24.0), 22, 660.0, Color(ink, 0.85), HORIZONTAL_ALIGNMENT_CENTER)
				low += 27.0


## A área que se aperta: a fita clara embaixo do que está impresso, só enquanto o dedo ou o foco está nela.
class Toque extends TapedButton:
	func _init() -> void:
		super()
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		if _stuck() > 0.0 or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2(2, 2), size - Vector2(4, 4)), Color("#CBC2AE"), 6.0, 0.0, 0.0, false)

	## `TapedButton.write` desenha no próprio botão; aqui a letra sai na linha, por cima da fita.
	static func write_on(ci: CanvasItem, words: String, box: Rect2, px: int, weight: float, tint: Color, side: int) -> void:
		var font: Font
		var w := 0.0
		for wide: float in [96.0, 86.0, 76.0, 66.0]:
			font = Fonts.cut(weight, wide)
			w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			if w <= box.size.x:
				break
		if w > box.size.x:
			words = clip(words, px, weight, 86.0, box.size.x)
			w = font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := box.position.x
		if side == HORIZONTAL_ALIGNMENT_CENTER:
			x += (box.size.x - w) * 0.5
		elif side == HORIZONTAL_ALIGNMENT_RIGHT:
			x += box.size.x - w
		ci.draw_string(font, Vector2(roundf(x), roundf(box.get_center().y + px * PosterLabel.CAP * 0.5)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


## O carimbo do contrato: cai grande, bate e fica torto, com a tinta falhada no papel.
class Selo extends Control:
	var tilt := -9.0
	var _k := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_on(on: bool, show: bool) -> void:
		if not on:
			_k = 0.0
			queue_redraw()
		elif show and Anim.on() and is_inside_tree():
			_k = 0.01
			create_tween().tween_method(_step, 0.01, 1.0, 0.18).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		else:
			_k = 1.0
			queue_redraw()

	func _step(v: float) -> void:
		_k = v
		queue_redraw()

	func _draw() -> void:
		if _k <= 0.0:
			return
		var text := I18n.t("CONTRATO")
		var px := 31
		var font := Fonts.poster(text, px, size.x + 6.0, 100.0)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var half := Vector2(wide * 0.5 + 10.0, 21.0)
		draw_set_transform(size * 0.5, deg_to_rad(tilt), Vector2.ONE * lerpf(2.4, 1.0, _k))
		var ink := Color(TINTA, clampf(_k * 1.3, 0.0, 1.0) * 0.94)
		# O papel aparece por trás da tinta: sem isso o carimbo some em cima do rosto impresso.
		draw_rect(Rect2(-half, half * 2.0), Color(FightPoster.PAPER, 0.80 * ink.a))
		draw_rect(Rect2(-half, half * 2.0), ink, false, 4.0)
		draw_rect(Rect2(-half + Vector2(6, 6), half * 2.0 - Vector2(12, 12)), Color(ink, ink.a * 0.7), false, 1.0)
		draw_string(font, Vector2(-wide * 0.5, px * PosterLabel.CAP * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		# A borracha não pega por igual.
		for n in 34:
			var h := absi(hash([n, int(tilt * 10.0)]))
			var at := Vector2((float(h % 1000) / 500.0 - 1.0) * half.x, (float((h / 1000) % 1000) / 500.0 - 1.0) * half.y)
			draw_circle(at, 0.7 + float((h / 1000000) % 10) * 0.16, Color(FightPoster.PAPER, 0.85 * ink.a))
		draw_set_transform(Vector2.ZERO)
