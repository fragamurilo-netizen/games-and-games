class_name ContenderKit
extends RefCounted
## A noite do Contender Series na tela (regras em ContenderSeries): as cinco lutas frente a frente e, no fim, o contrato carimbado em
## quem fica, nome por nome, na ordem em que o presidente chama. Antes da noite, cada um aparece com o motivo do convite. Quem preside a
## liga carimba com o próprio dedo e só depois anuncia.

const OURO := Color("#E2BF45")
const APAGADO := Color(0.42, 0.42, 0.45)
## Segundos de silêncio antes de cada resposta e de leitura depois dela.
const ESPERA := 0.85
const LEITURA := 1.25


static func cabe(w: GameWorld, ev: FightEvent) -> bool:
	return ev != null and ev.kind == "dwcs" and Promotions.expanded(w) and not ev.bouts.is_empty()


static func noite(w: GameWorld, ev: FightEvent, width: float, open_bout: Callable, refresh: Callable) -> Control:
	var out := Palco.new()
	out.setup(w, ev, width, open_bout, refresh)
	return out


static func cor(w: GameWorld, ev: FightEvent) -> Color:
	return OrgLook.of_event(w, ev).get("accent", OURO)


## A noite inteira: a linha do alto, as lutas da primeira à principal e, para o presidente, o botão que anuncia.
class Palco extends VBoxContainer:
	var _w: GameWorld
	var _ev: FightEvent
	var _refresh: Callable
	var _rows: Array[Duelo] = []
	var _count: Label
	var _go: Button
	var _skip := false
	var _live := false

	func setup(w: GameWorld, ev: FightEvent, width: float, open_bout: Callable, refresh: Callable) -> void:
		_w = w
		_ev = ev
		_refresh = refresh
		add_theme_constant_override(&"separation", 10)
		var deciding := ContenderSeries.pendente(w) == ev
		var closed := ContenderSeries.fechada(w, ev)
		var head := UIKit.hbox(10)
		var t := UIKit.label(I18n.t("Quem fica?") if deciding else (I18n.t("Contratos da noite") if closed else I18n.t("Ninguém aqui tem contrato")), "H2", true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(t)
		_count = UIKit.label("", "H2")
		_count.add_theme_color_override(&"font_color", UIColors.ink(ContenderKit.cor(w, ev)))
		head.add_child(_count)
		add_child(head)
		if deciding:
			add_child(UIKit.label("Toque em quem leva o contrato. O matchmaker já carimbou a lista dele.", "Small", true))
		var box := UIKit.list_box(width, 10)
		add_child(box)
		# Antes, a principal no alto, como em todo card. Depois, a ordem da noite: é nela que os nomes saem.
		var night := Card.bouts(w, ev)
		if not ev.done and not closed:
			night.reverse()
		for b: Bout in night:
			if w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var row := Duelo.new()
			row.setup(w, ev, b, deciding, open_bout, _tally, refresh)
			_rows.append(row)
			box.add_child(row)
		_tally()
		if deciding:
			_go = UIKit.button("", "PrimaryButton", _announce)
			add_child(_go)
			_tally()
		elif closed and int(ev.report.get("cs_v", 0)) == 0 and w.week - ev.week <= 2 and Anim.on():
			_hide()
			ready.connect(func() -> void: _play.call_deferred(), CONNECT_ONE_SHOT)
		elif closed:
			ev.report["cs_v"] = 1

	func _tally() -> void:
		var n := 0
		for row in _rows:
			n += row.signed()
		if _count != null:
			_count.text = "" if not ContenderSeries.fechada(_w, _ev) else str(n)
		if _go != null:
			_go.text = I18n.t("Encerrar sem contratos") if n == 0 else (I18n.t("Anunciar 1 contrato") if n == 1 else I18n.t("Anunciar %d contratos") % n)

	func _announce() -> void:
		ContenderSeries.fecha(_w, _ev)
		if _refresh.is_valid():
			_refresh.call()

	func _hide() -> void:
		_live = true
		_count.text = "0"
		for row in _rows:
			row.cover()

	## Um nome por vez, na ordem do anúncio. Tocar em qualquer lugar mostra o resto de uma vez.
	func _play() -> void:
		_ev.report["cs_v"] = 1
		var said := 0
		for fid: int in ContenderSeries.order(_w, _ev):
			var row := _row_of(fid)
			if row == null:
				continue
			if not _skip:
				for other in _rows:
					other.light(other == row)
				_follow(row)
				await _wait(ESPERA)
			if not is_inside_tree():
				return
			said += int(row.reveal(fid, _skip))
			_count.text = str(said)
			if not _skip:
				await _wait(LEITURA)
				if not is_inside_tree():
					return
		for row in _rows:
			row.light(true)
			row.finish()
		_live = false
		_tally()
		for row in _rows:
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
		for row in _rows:
			if row.has_fighter(fid):
				return row
		return null

	func _input(e: InputEvent) -> void:
		if _live and ((e is InputEventMouseButton and e.pressed) or e.is_action_pressed(&"ui_accept")):
			_skip = true


## Uma luta: os dois recortados, um de cada lado, e no meio como acabou.
class Duelo extends PanelContainer:
	var _w: GameWorld
	var _b: Bout
	var _deciding := false
	var _on_change: Callable
	var _faces := {}
	var _seals := {}
	var _line: Label
	var _box: VBoxContainer
	var _refresh: Callable
	var _gold := ContenderKit.OURO

	func setup(w: GameWorld, ev: FightEvent, b: Bout, deciding: bool, open_bout: Callable, on_change: Callable, refresh: Callable) -> void:
		_w = w
		_b = b
		_deciding = deciding
		_on_change = on_change
		_refresh = refresh
		_gold = ContenderKit.cor(w, ev)
		var was_light := UIColors.light
		if was_light:
			UIColors.set_dark(true)
			theme = Autoloads.dark_theme()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("#0D0D0E")
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 0
		sb.content_margin_bottom = 12
		add_theme_stylebox_override(&"panel", sb)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UIKit.backdrop(self, UIKit.ARENA, 0.0, Vector2(0.5, 0.0))
		_box = UIKit.vbox(6)
		add_child(_box)
		var row := UIKit.hbox(4)
		_box.add_child(row)
		row.add_child(_side(b.a, false, _gold))
		row.add_child(_middle(open_bout))
		row.add_child(_side(b.b, true, _gold))
		_line = UIKit.label("", "Body", true)
		_line.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_line.visible = false
		_box.add_child(_line)
		if was_light:
			UIColors.set_dark(false)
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

	func _side(fid: int, right: bool, gold: Color) -> Control:
		var f := _w.fighter(fid)
		var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_stretch_ratio = 1.25
		var stage := Control.new()
		stage.custom_minimum_size = Vector2(150, 158)
		stage.clip_contents = false
		v.add_child(stage)
		var face := FightKit.cutout(_w, f, 150, right)
		stage.add_child(face)
		face.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		face.offset_left = -75
		face.offset_right = 75
		face.offset_top = -150
		face.offset_bottom = 0
		_faces[fid] = face
		var note := ContenderSeries.nota_de(_b, fid)
		var seal := Selo.new()
		seal.setup(gold, -9.0 if not right else 8.0)
		seal.set_on(bool(note.get("ok", false)), false)
		stage.add_child(seal)
		seal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_seals[fid] = seal
		if _b.status == "feita" and int(_b.result.get("winner_id", -1)) != fid and not bool(note.get("ok", false)):
			face.modulate = ContenderKit.APAGADO
		var first := UIKit.label(f.first.get_slice(" ", 0) if not f.family_first else f.last, "Small")
		first.uppercase = true
		first.horizontal_alignment = al
		v.add_child(first)
		var last := UIKit.label(f.last if not f.family_first else f.first, "H3")
		last.uppercase = true
		last.horizontal_alignment = al
		last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if _w.is_user_fighter(f):
			last.add_theme_color_override(&"font_color", gold)
		v.add_child(last)
		var under := "" if note.is_empty() else ContenderSeries.pesou(note)
		if _b.status != "feita":
			under = ContenderSeries.why(_w, f)
		elif not _deciding:
			under = f.record_text()
		var tag := UIKit.label(under, "Small", true)
		tag.horizontal_alignment = al
		if _deciding:
			tag.add_theme_color_override(&"font_color", gold if bool(note.get("sug", false)) else UIColors.MUTED)
		v.add_child(tag)
		if _deciding:
			var tap := Button.new()
			tap.theme_type_variation = "RowOverlay"
			tap.toggle_mode = false
			tap.focus_mode = Control.FOCUS_ALL
			tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			tap.accessibility_name = I18n.t("Dar ou tirar o contrato de %s") % f.display_name()
			tap.pressed.connect(_toggle.bind(fid))
			stage.add_child(tap)
			tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			FightKit.profile_target(face, f)
		return v

	func _middle(open_bout: Callable) -> Control:
		var v := UIKit.vbox(0)
		v.custom_minimum_size.x = 132
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var big := "VS"
		var small := ""
		if _b.status == "feita":
			var m := String(_b.result.get("method", ""))
			big = {"KO": I18n.t("Nocaute"), "TKO": I18n.t("Nocaute"), "FIN": I18n.t("Finalização"), "DEC": I18n.t("Decisão"), "EMP": I18n.t("Empate")}.get(m, I18n.t("Sem resultado"))
			small = I18n.t("%d rounds") % _b.rounds if Bout.full_time(_b.result) else "R%d · %s" % [int(_b.result.get("round", 1)), Fmt.elapsed(float(_b.result.get("time", 0.0)))]
		var t := UIKit.label(big, "H3")
		t.uppercase = true
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		UIKit.fit_font(t, 17)
		for text: String in [small, Matchmaker.division_short(_b.division)]:
			if text != "":
				var s := UIKit.label(text, "Small", true)
				s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				v.add_child(s)
		if _b.status == "feita" and not _b.reel.is_empty():
			var tv := UIKit.button(I18n.t("Replay"), "TextButton", func(): UIManager.push("replay", {"bout": _b.id}), "play")
			tv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(tv)
		elif open_bout.is_valid():
			var more := UIKit.button(I18n.t("A luta"), "TextButton", func(): open_bout.call(_b))
			more.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(more)
		return v

	func _toggle(fid: int) -> void:
		var on := not bool(ContenderSeries.nota_de(_b, fid).get("ok", false))
		ContenderSeries.marca(_b, fid, on)
		(_seals[fid] as Selo).set_on(on, true)
		(_faces[fid] as Control).modulate = Color.WHITE if on or int(_b.result.get("winner_id", -1)) == fid else ContenderKit.APAGADO
		if _on_change.is_valid():
			_on_change.call()

	## Antes do anúncio: só se sabe quem venceu.
	func cover() -> void:
		_line.visible = false
		if _box.has_node("Proposta"):
			_box.get_node("Proposta").free()
		for fid: int in _seals:
			(_seals[fid] as Selo).set_on(false, false)
			(_faces[fid] as Control).modulate = Color.WHITE if int(_b.result.get("winner_id", -1)) == fid else ContenderKit.APAGADO

	func light(on: bool) -> void:
		var to := Color.WHITE if on else Color(0.5, 0.5, 0.52)
		if Anim.on() and is_inside_tree():
			create_tween().tween_property(self, "modulate", to, 0.22)
		else:
			modulate = to

	## A resposta do presidente para um nome. Devolve true quando o contrato saiu.
	func reveal(fid: int, quick: bool) -> bool:
		var note := ContenderSeries.nota_de(_b, fid)
		var ok := bool(note.get("ok", false))
		if ok:
			(_seals[fid] as Selo).set_on(true, not quick)
			(_faces[fid] as Control).modulate = Color.WHITE
			if not quick:
				Sfx.play("sign", -2.0)
				Sfx.vibrate(24)
		elif Anim.on() and not quick:
			create_tween().tween_property(_faces[fid], "modulate", ContenderKit.APAGADO, 0.4)
		else:
			(_faces[fid] as Control).modulate = ContenderKit.APAGADO
		_say(fid)
		return ok

	func finish() -> void:
		var last := -1
		for fid: int in [_b.a, _b.b]:
			var note := ContenderSeries.nota_de(_b, fid)
			var ok := bool(note.get("ok", false))
			(_seals[fid] as Selo).set_on(ok, false)
			(_faces[fid] as Control).modulate = Color.WHITE if ok else ContenderKit.APAGADO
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
		_line.visible = true
		_offer(fid)

	## O nome do atleta do jogador saiu: a proposta se responde ali mesmo, embaixo dele.
	func _offer(fid: int) -> void:
		if not _w.is_user_fighter(_w.fighter(fid)) or _box.has_node("Proposta"):
			return
		var d := Decisions.find(_w, "promo", fid)
		if d.is_empty() or not bool(ContenderSeries.nota_de(_b, fid).get("ok", false)):
			return
		var go := UIKit.button("Responder à proposta", "PrimaryButton", func() -> void: DecisionSheet.open(_w, int(d.id), _refresh))
		go.name = "Proposta"
		_box.add_child(go)


## O carimbo do contrato: cai grande, bate e fica torto, com a tinta falhada.
class Selo extends Control:
	var _color := ContenderKit.OURO
	var _tilt := -9.0
	var _k := 0.0

	func setup(color: Color, tilt: float) -> void:
		_color = color
		_tilt = tilt
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_on(on: bool, show: bool) -> void:
		if not on:
			_k = 0.0
			queue_redraw()
		elif show and Anim.on() and is_inside_tree():
			_k = 0.01
			var t := create_tween()
			t.tween_method(_step, 0.01, 1.0, 0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		else:
			_k = 1.0
			queue_redraw()

	func _step(v: float) -> void:
		_k = v
		queue_redraw()

	func _draw() -> void:
		if _k <= 0.0:
			return
		var font := Fonts.ui(800, 100, 1)
		var text := I18n.t("CONTRATO")
		var px := 25
		var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
		var half := Vector2(ts.x * 0.5 + 11.0, 20.0)
		var scale_now := lerpf(2.3, 1.0, _k)
		draw_set_transform(Vector2(size.x * 0.5, size.y - 30.0), deg_to_rad(_tilt), Vector2.ONE * scale_now)
		var ink := Color(_color, clampf(_k * 1.4, 0.0, 1.0))
		draw_rect(Rect2(-half, half * 2.0), Color(0.03, 0.03, 0.035, 0.82 * ink.a))
		draw_rect(Rect2(-half, half * 2.0), ink, false, 3.0)
		draw_rect(Rect2(-half + Vector2(5, 5), half * 2.0 - Vector2(10, 10)), Color(ink, ink.a * 0.75), false, 1.0)
		draw_string(font, Vector2(-ts.x * 0.5, ts.y * 0.5 - font.get_descent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		# A tinta não pega por igual.
		for n in 22:
			var h := absi(hash([n, int(_tilt * 10.0)]))
			var at := Vector2((float(h % 1000) / 500.0 - 1.0) * half.x, (float((h / 1000) % 1000) / 500.0 - 1.0) * half.y)
			draw_circle(at, 0.7 + float((h / 1000000) % 10) * 0.14, Color(0.03, 0.03, 0.035, 0.75 * ink.a))
		draw_set_transform(Vector2.ZERO)
