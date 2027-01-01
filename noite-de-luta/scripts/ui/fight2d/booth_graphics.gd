extends RefCounted
## Placas da cabine (4.46), por cima do desenho do palco nas duas vistas e em qualquer tela:
## o knockdown e a queda na hora em que acontecem, as últimas lutas de quem chega à jaula, a papeleta da
## cabine no intervalo e os créditos da dupla. Só leem o palco e a cabine.
const Ink := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const PANEL := Color(0.03, 0.036, 0.05, 0.95)
const PAPER := Color(0.93, 0.94, 0.96, 0.97)
const FLASH_S := 3.4
const CARD_S := 5.0


static func _side(i: int) -> Color:
	return UIColors.CORNER_RED if i == 0 else UIColors.CORNER_BLUE


static func _accent(stage: FightStage2D) -> Color:
	return UIColors.L_RED if stage._ufc() else stage._broadcast.stripe


## Entra abrindo da esquerda e some no lugar.
static func _in(t: float, total: float) -> float:
	return 1.0 if AppSettings.reduce_motion and t < total else smoothstep(0.0, 0.28, t) * (1.0 - smoothstep(total - 0.3, total, t))


static func draw(stage: FightStage2D, ci: CanvasItem, w: float, h: float) -> void:
	var booth: BroadcastBooth = stage.ring_voice.booth if is_instance_valid(stage.ring_voice.booth) else null
	if booth == null or not stage.replay.is_empty() or stage._wipe > 0.0:
		return
	var k := clampf(minf(w / 560.0, h / 400.0), 0.62, 2.2)
	if stage._walk_on():
		if stage._wk.arrive_t() >= 0.0:
			_form(stage, ci, w, h, k, stage._wk.arrive_t())
		return
	if stage._intro_p() >= 0.0:
		return
	if stage._corner_on() and stage._medical_side < 0:
		card(stage, ci, booth, w, h, k, card_time(stage))
	elif stage._score_visible():
		_flash(stage, ci, booth, w, h, k)


## Segundos desde que a papeleta entrou no intervalo (negativo antes dela). As placas dos cantos vêm depois.
static func card_time(stage: FightStage2D) -> float:
	return stage._bt - 0.8 - stage._girl_span() - (0.0 if stage.boxing else FightStage2D.STATS_S)


static func holds_corner(stage: FightStage2D) -> bool:
	var booth: BroadcastBooth = stage.ring_voice.booth if is_instance_valid(stage.ring_voice.booth) else null
	var t := card_time(stage)
	return booth != null and not booth.card.is_empty() and t > -0.2 and t < CARD_S


static func _text(ci: CanvasItem, font: Font, box: Rect2, value: String, px: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var fit := Ink.fit_text(font, value, roundi(px), box.size.x)
	ci.draw_string(font, (box.position + Vector2(0, box.size.y * 0.5 + fit.size * 0.35)).round(), fit.text, align, box.size.x, fit.size, col)


static func _flash(stage: FightStage2D, ci: CanvasItem, booth: BroadcastBooth, w: float, h: float, k: float) -> void:
	if booth.flash.is_empty():
		return
	var side := int(booth.flash.side)
	var t := booth.since(float(booth.flash.at)) - 0.5
	var show := _in(t, FLASH_S)
	if show <= 0.0 or side not in [0, 1]:
		return
	var kd := String(booth.flash.key) == "kd"
	var n := maxi(1, int(booth.flash.n))
	var row := 25.0 * k
	var wide := minf(w * 0.62, 232.0 * k)
	# Acima do placar do rodapé; na tela cheia não há rodapé e a placa desce.
	var y := h - row * 2.0 - (24.0 * k if stage.theater else maxf(70.0 * k, w * 0.15))
	var at := Vector2(w * 0.03, y)
	var tint := _side(side)
	ci.draw_rect(Rect2(at, Vector2(wide * show, row)), tint if kd else PANEL)
	ci.draw_rect(Rect2(at + Vector2(0, row), Vector2(wide * show, row)), PANEL if kd else PAPER)
	ci.draw_rect(Rect2(at, Vector2(4.0 * k, row * 2.0)), tint.lightened(0.2))
	var ink := smoothstep(0.6, 1.0, show)
	var pad := 12.0 * k
	var inner := wide - pad * 1.6
	_text(ci, UfcTv.heavy(), Rect2(at + Vector2(pad, 0), Vector2(inner, row)), I18n.t("KNOCKDOWN") if kd else I18n.t("QUEDA"), row * 0.86, Color(1, 1, 1, ink))
	_text(ci, UfcTv.heavy(), Rect2(at + Vector2(pad, 0), Vector2(inner, row)), I18n.t("NO ROUND: %d") % n, row * 0.56, Color(1, 1, 1, 0.86 * ink), HORIZONTAL_ALIGNMENT_RIGHT)
	_text(ci, UfcTv.mid(), Rect2(at + Vector2(pad, row), Vector2(inner, row)), String(stage._short_names()[side]).to_upper(), row * 0.72,
		Color(1, 1, 1, ink) if kd else Color(0.04, 0.05, 0.07, ink))


## A apresentação oficial de cada atleta, com a câmera nele: nome, cartel, altura, peso e de onde vem.
static func athlete(stage: FightStage2D, ci: CanvasItem, w: float, h: float, i: int, show: float) -> void:
	if show <= 0.0:
		return
	var k := clampf(minf(w / 560.0, h / 400.0), 0.62, 2.2)
	var f: Fighter = stage._fgt[i] if stage._fgt.size() == 2 else null
	var info: Dictionary = stage._info[i]
	var tall := 27.0 * k
	var row := 18.0 * k
	var wide := minf(w * 0.92, 420.0 * k)
	var at := Vector2((w - wide) * 0.5, h - tall - row * 2.0 - 14.0 * k)
	# A barra inteira acompanha o nome. Com duas curvas de saída, a
	# faixa ficava alguns quadros vazia bem na hora do gesto do atleta.
	var ink := smoothstep(0.13, 0.86, show)
	if ink < .005:
		return
	var corner := _side(i)
	var acc := _accent(stage)
	var logo := stage._tv_mark()
	var side := tall * 1.5 if logo != null else 0.0
	var full := tall + row * 2.0
	if not AppSettings.reduce_motion:
		at.x -= (1.0 - ink) * 16.0 * k
	# O nome recebe a cor da fita da luva. A parte inferior é
	# neutra para preservar o contraste sobre uma lona clara.
	var bevel := 0.27 * tall
	var title_l := Color(PANEL.lerp(corner, .49), ink * .98)
	var title_r := Color(PANEL.lerp(corner, .16), ink * .98)
	var base := Color(PANEL, ink * .95)
	var end_top := at + Vector2(wide, 0)
	var end_row := at + Vector2(wide - bevel, tall)
	ci.draw_polygon([at, end_top, end_row, at + Vector2(0, tall)],
		[title_l, title_r, title_r, title_l])
	ci.draw_colored_polygon([at + Vector2(0, tall), end_row,
		at + Vector2(wide - bevel, full), at + Vector2(0, full)], base)
	ci.draw_rect(Rect2(at, Vector2(wide - bevel, k)), Color(corner.lightened(.36), ink))
	ci.draw_rect(Rect2(at, Vector2(4.0 * k, full)), Color(corner, ink))
	if logo != null and ink > 0.5:
		Ink.mark(ci, Rect2(at + Vector2(10.0 * k, tall * 0.16), Vector2(side, tall * 0.68)), logo)
	var x := at.x + side + 18.0 * k
	var room := at.x + wide * 0.96 - x
	var title := String(info.name)
	if String(info.nick) != "":
		title += "  “%s”" % String(info.nick).to_upper()
	_text(ci, UfcTv.heavy(), Rect2(x, at.y, room, tall), title, tall * 0.78, Color(1, 1, 1, ink))
	if f == null:
		return
	var facts := [["CARTEL", String((stage._tape[i] as Array)[0])], ["ALTURA", Fmt.height(f.height_cm)], ["PESO", stage._weigh_in(f)]]
	var from := [["PAÍS", DataDB.nation_name(f.nation)]] if f.city == "" else [["DE", Bio.hometown(f)]]
	var team := stage._team_of(f)
	if team != "—":
		from.append(["EQUIPE", team])
	for n in 2:
		var pen := x
		if n == 1 and stage._nat(i) != "":
			UfcTv.flag(ci, stage._flagp, stage._nat(i), Rect2(at.x + 10.0 * k + maxf(0.0, side - row * 1.2) * 0.5, at.y + tall + row * 1.12, row * 1.05, row * 0.7), ink)
			if logo == null:
				pen += row * 1.0
		var end := x + room
		for pair: Array in (facts if n == 0 else from):
			if String(pair[1]) in ["", "—"]:
				continue
			for part in 2:
				var word := I18n.t(String(pair[0])) + ":" if part == 0 else String(pair[1])
				var font := UfcTv.mid() if part == 0 else UfcTv.heavy()
				var fit := Ink.fit_text(font, word, roundi(row * (0.6 if part == 0 else 0.74)), maxf(8.0, end - pen))
				ci.draw_string(font, Vector2(pen, at.y + tall + row * (n + 0.5) + row * 0.27).round(), fit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit.size, Color(acc.lightened(0.35) if part == 0 else Color.WHITE, ink))
				pen += font.get_string_size(fit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fit.size).x + row * (0.3 if part == 0 else 0.8)
			if pen > end - row * 2.0:
				break


## Até cinco resultados, do mais novo para o mais velho, enquanto o atleta sobe à jaula.
static func _form(stage: FightStage2D, ci: CanvasItem, w: float, h: float, k: float, t: float) -> void:
	var show := _in(t - 0.5, 6.4)
	if show <= 0.0:
		return
	var i := stage._wk.who()
	var rows := last_fights(stage._wld, stage._fgt[i], 5 if h > 300.0 else 4)
	if rows.is_empty():
		return
	var row := 21.0 * k
	var wide := minf(w * 0.86, 312.0 * k)
	var tall := row * (1.25 + rows.size())
	var at := Vector2(w * 0.04, h - tall - 18.0 * k)
	var tint := _side(i)
	var ink := smoothstep(0.6, 1.0, show)
	ci.draw_rect(Rect2(at, Vector2(wide * show, tall)), PANEL)
	ci.draw_rect(Rect2(at, Vector2(wide * show, row * 1.25)), tint.darkened(0.2))
	var pad := 10.0 * k
	_text(ci, UfcTv.heavy(), Rect2(at + Vector2(pad, 0), Vector2(wide * 0.5, row * 1.25)), String(stage._short_names()[i]).to_upper(), row * 0.95, Color(1, 1, 1, ink))
	_text(ci, UfcTv.mid(), Rect2(at + Vector2(wide * 0.5, 0), Vector2(wide * 0.5 - pad, row * 1.25)), I18n.t("ÚLTIMAS LUTAS"), row * 0.68, Color(1, 1, 1, 0.9 * ink), HORIZONTAL_ALIGNMENT_RIGHT)
	for n in rows.size():
		# As linhas chegam uma depois da outra.
		var a := ink * (1.0 if AppSettings.reduce_motion else smoothstep(0.35 + 0.12 * n, 0.6 + 0.12 * n, t - 0.5))
		var line: Dictionary = rows[n]
		var y := at.y + row * (1.25 + n)
		var res := String(line.res)
		var tone := Color("#1F9D57") if res == "V" else (Color("#C2293A") if res == "D" else Color("#6B7280"))
		if n % 2 == 1:
			ci.draw_rect(Rect2(at.x, y, wide, row), Color(1, 1, 1, 0.045 * a))
		ci.draw_rect(Rect2(at.x + pad, y + row * 0.14, row * 0.9, row * 0.72), Color(tone, a))
		_text(ci, UfcTv.heavy(), Rect2(at.x + pad, y, row * 0.9, row), I18n.ctx("resultado", res), row * 0.62, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER)
		_text(ci, UfcTv.mid(), Rect2(at.x + pad + row * 1.25, y, wide * 0.5, row), String(line.rival), row * 0.7, Color(1, 1, 1, a))
		_text(ci, UfcTv.mid(), Rect2(at.x + wide * 0.62, y, wide * 0.38 - pad, row), String(line.how), row * 0.62, Color(0.78, 0.8, 0.85, a), HORIZONTAL_ALIGNMENT_RIGHT)


static func last_fights(w: GameWorld, f: Fighter, most: int) -> Array:
	var src: Array = f.history
	if w != null and src.size() < most:
		src = PastFights.of(w, f) + f.history
	var out: Array = []
	for i in range(src.size() - 1, -1, -1):
		var row: Dictionary = src[i]
		if String(row.get("opp_name", "")).is_empty() or not String(row.get("res", "")) in ["V", "D", "E"]:
			continue
		var how := String({"DEC": "DECISÃO", "FIN": "FINALIZAÇÃO", "EMP": "EMPATE"}.get(String(row.get("method", "")), String(row.get("method", ""))))
		how = I18n.t(how)
		if String(row.get("method", "")) in ["KO", "TKO", "FIN"] and int(row.get("round", 0)) > 0:
			how += "  R%d" % int(row.round)
		out.append({"res": String(row.res), "rival": String(row.opp_name), "how": how})
		if out.size() >= most:
			break
	return out


## A papeleta da cabine, round a round. É a conta de quem comenta: a dos juízes só sai no fim.
static func card(stage: FightStage2D, ci: CanvasItem, booth: BroadcastBooth, w: float, h: float, k: float, t: float) -> void:
	if booth.card.is_empty() or t < 0.0:
		return
	var show := _in(t, CARD_S)
	if show <= 0.0:
		return
	var total := stage.round_total()
	var row := 27.0 * k
	var name_w := 112.0 * k
	var cell := minf(34.0 * k, (w * 0.92 - name_w - 46.0 * k) / maxf(1.0, total))
	var sum_w := 46.0 * k
	var wide := name_w + cell * total + sum_w
	var at := Vector2((w - wide) * 0.5, h - row * 3.4 - 20.0 * k + (1.0 - show) * row)
	var a := show
	ci.draw_rect(Rect2(at, Vector2(wide, row * 3.0)), Color(PANEL, 0.96 * a))
	ci.draw_rect(Rect2(at, Vector2(wide, 2.5 * k)), Color(_accent(stage), a))
	_text(ci, UfcTv.heavy(), Rect2(at + Vector2(10.0 * k, 0), Vector2(name_w - 10.0 * k, row)), I18n.t("PLACAR DA CABINE"), row * 0.5, Color(1, 1, 1, a))
	var sum := booth.total()
	for r in total:
		_text(ci, UfcTv.mid(), Rect2(at + Vector2(name_w + cell * r, 0), Vector2(cell, row)), "R%d" % (r + 1), row * 0.5, Color(0.7, 0.73, 0.79, a), HORIZONTAL_ALIGNMENT_CENTER)
	_text(ci, UfcTv.mid(), Rect2(at + Vector2(wide - sum_w, 0), Vector2(sum_w, row)), I18n.t("TOTAL"), row * 0.46, Color(0.7, 0.73, 0.79, a), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 2:
		var y := at.y + row * (1 + i)
		ci.draw_rect(Rect2(at.x, y, 4.0 * k, row - 1.0), Color(_side(i), a))
		_text(ci, UfcTv.heavy(), Rect2(at.x + 12.0 * k, y, name_w - 16.0 * k, row), String(stage._short_names()[i]).to_upper(), row * 0.62, Color(1, 1, 1, a))
		for r in booth.card.size():
			var points := int(booth.card[r][i])
			var won := points > int(booth.card[r][1 - i])
			var box := Rect2(at.x + name_w + cell * r, y, cell, row)
			if won:
				ci.draw_rect(box.grow(-2.0 * k), Color(_side(i), 0.88 * a))
			_text(ci, UfcTv.num(), box, str(points), row * 0.6, Color(1, 1, 1, a if won else 0.72 * a), HORIZONTAL_ALIGNMENT_CENTER)
		var end := Rect2(at.x + wide - sum_w, y, sum_w, row)
		ci.draw_rect(end, Color(PAPER, 0.97 * a))
		_text(ci, UfcTv.num(), end, str(int(sum[i])), row * 0.68, Color(0.04, 0.05, 0.07, a), HORIZONTAL_ALIGNMENT_CENTER)
