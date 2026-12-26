class_name AthleteKit
extends RefCounted
## Peças da página de atleta no padrão dos sites das ligas grandes: os três números grandes do
## topo (nocaute, finalização, 1º round), o bloco de estatísticas (precisão com barra, médias por
## minuto em quadros, vitórias por método), a etiqueta do resultado e a faixa round · tempo ·
## método das lutas.


## Fundo dos quadros de número: a superfície da tela com um fio em volta.
static func _tile_box() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.SURFACE_2
	sb.border_color = UIColors.LINE
	sb.set_border_width_all(1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	return sb


## Vitórias no 1º round (nocaute ou finalização), das lutas do jogo e das de antes.
static func first_round_wins(w: GameWorld, f: Fighter) -> int:
	var n := 0
	for src: Array in [f.history, PastFights.of(w, f)]:
		for h: Dictionary in src:
			if String(h.get("res", "")) == "V" and not String(h.get("method", "")) in ["DEC", "EMP", "SR"] and int(h.get("round", 9)) == 1:
				n += 1
	return n


## Os três números grandes do topo da página, separados por fios.
static func counters(_w: GameWorld, f: Fighter) -> HBoxContainer:
	var r := f.record
	var items := [
		[int(r["ko_w"]), "Vitórias por nocaute"],
		[int(r["sub_w"]), "Vitórias por finalização"],
		[int(r["dec_w"]), I18n.t("Vitórias por decisão")],
	]
	var h := UIKit.hbox(0)
	for i in items.size():
		if i > 0:
			var sep := ColorRect.new()
			sep.color = UIColors.LINE
			sep.custom_minimum_size = Vector2(1, 0)
			sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(sep)
		var v := UIKit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var n := UIKit.label(str(int(items[i][0])), "Big")
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(n)
		var c := UIKit.label(String(items[i][1]), "Caps", true)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(c)
		h.add_child(v)
	return h


## Etiqueta cheia do resultado: VITÓRIA verde, DERROTA vermelha, EMPATE cinza.
static func result_tag(res: String) -> PanelContainer:
	var txt := "Vitória"
	var col := UIColors.L_GREEN
	match res:
		"D":
			txt = "Derrota"
			col = UIColors.L_LOSS
		"E":
			txt = "Empate"
			col = UIColors.L_DIM
		"NC", "SR":
			txt = "Sem resultado"
			col = UIColors.L_DIM
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 1
	p.add_theme_stylebox_override(&"panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := UIKit.label(txt, "Chip")
	l.uppercase = true
	l.add_theme_color_override(&"font_color", Color.WHITE)
	l.add_theme_font_size_override(&"font_size", 17)
	p.add_child(l)
	return p


## Faixa de três colunas: ROUND · TEMPO · MÉTODO (como acabou a luta).
static func rtm(rnd: int, time_s: float, method_text: String) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S3)
	var cols := [["Round", str(maxi(1, rnd)), false], ["Tempo", Fmt.elapsed(time_s), false], ["Método", method_text, true]]
	for c: Array in cols:
		var v := UIKit.vbox(0)
		if bool(c[2]):
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		else:
			v.custom_minimum_size.x = 76
		v.add_child(UIKit.label(String(c[0]), "Caps"))
		var val := UIKit.label(String(c[1]), "Small", bool(c[2]))
		val.add_theme_color_override(&"font_color", UIColors.TEXT)
		v.add_child(val)
		h.add_child(v)
	return h


## Como acabou, com a primeira letra maiúscula ("Nocaute (cruzado)", "Decisão unânime").
static func method_text(detail: String, method: String) -> String:
	var how := detail if detail != "" else method
	if how == "":
		return ""
	return how.substr(0, 1).to_upper() + how.substr(1)


## A mesma luta numa linha só, para listas longas: "R2  ·  2:00  ·  Finalização (triângulo)".
static func rtm_line(hst: Dictionary, rounds_default: int = 3) -> String:
	var m := String(hst.get("method", ""))
	if hst.has("event_clock"):
		# As primeiras edições tinham rounds longos e algumas súmulas não
		# registram o tempo. Nesses casos 5:00 seria um valor inventado.
		var parts := PackedStringArray()
		if int(hst.get("round", 0)) > 0:
			parts.append("R%d" % hst.round)
		if String(hst.event_clock).contains(":"):
			parts.append(hst.event_clock)
		parts.append(method_text(String(hst.get("detail", "")), m))
		return "  ·  ".join(parts)
	var t := float(hst.get("time", 300.0))
	if Bout.full_time(hst):
		t = 300.0
	return "R%d  ·  %s  ·  %s" % [maxi(1, int(hst.get("round", rounds_default))), Fmt.elapsed(t), method_text(String(hst.get("detail", "")), m)]


## Um quadro de número: o valor grande, o que ele mede e, embaixo, a média da categoria.
static func num_tile(value: String, caption: String, foot: String = "", value_color: Color = Color(0, 0, 0, 0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", _tile_box())
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UIKit.vbox(0)
	var n := UIKit.label(value, "Big")
	if value_color.a > 0.0:
		n.add_theme_color_override(&"font_color", UIColors.ink(value_color))
	v.add_child(n)
	var c := UIKit.label(caption, "Caps", true)
	v.add_child(c)
	if foot != "":
		v.add_child(UIKit.label(foot, "Small", true))
	p.add_child(v)
	return p


## Precisão: o percentual grande, a barra e as duas contas embaixo ("Conectados 482 · Desferidos 1.022").
static func accuracy_block(title: String, pct: float, a_cap: String, a_val: int, b_cap: String, b_val: int) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", _tile_box())
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := UIKit.vbox(6)
	v.add_child(UIKit.kicker(title, UIColors.ACCENT))
	var n := UIKit.label(Fmt.percent(pct), "Big")
	v.add_child(n)
	v.add_child(UIKit.bar(clampf(pct, 0.0, 1.0) * 100.0, 100.0, UIColors.ACCENT, 8))
	var h := UIKit.hbox(UITokens.S3)
	for it: Array in [[a_cap, a_val], [b_cap, b_val]]:
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UIKit.label(String(it[0]), "Caps"))
		col.add_child(UIKit.label(Fmt.thousands(int(it[1])), "H3"))
		h.add_child(col)
	v.add_child(h)
	p.add_child(v)
	return p


## Uma linha de método: nome, barra e "6 (40%)".
static func method_row(caption: String, n: int, total: int, color: Color) -> VBoxContainer:
	var v := UIKit.vbox(4)
	var h := UIKit.hbox(8)
	var c := UIKit.label(caption, "H3")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	var pct := float(n) / float(maxi(1, total))
	h.add_child(UIKit.label("%d (%s)" % [n, Fmt.percent(pct)], "H3"))
	v.add_child(h)
	v.add_child(UIKit.bar(pct * 100.0, 100.0, color, 8))
	return v


## O bloco "Estatísticas" da página do atleta.
static func stats_card(w: GameWorld, f: Fighter) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	if f.is_pro():
		card.add_child(UIKit.section_header("Estatísticas", "Fighter Stats", UIManager.push.bind("fighter_stats", {"id": f.id})))
	else:
		card.add_child(UIKit.label("Estatísticas", "Section"))
	var r := CareerStats.rates(f)
	if int(r["n"]) <= 0:
		card.add_child(UIKit.label("Sem lutas contadas ainda.", "Muted", true))
		return UIKit.card_panel(card)
	var st := CareerStats.ensure(f)
	var d := CareerStats.division_rates(w, f.division)
	var acc := UIKit.vbox(UITokens.S2)
	acc.add_child(accuracy_block("Precisão de golpes", float(r["acc"]), "Conectados", int(st["sl"]), "Desferidos", int(st["sa"])))
	acc.add_child(accuracy_block("Precisão de quedas", float(r["tdacc"]), "Aplicadas", int(st["td"]), "Tentadas", int(st["ta"])))
	card.add_child(acc)
	# [chave, rótulo, formato, sentido] (1 = mais é melhor, -1 = menos é melhor, 0 = neutro)
	var tiles := [
		["slpm", "Golpes certos por minuto", "dec", 1], ["sapm", "Golpes sofridos por minuto", "dec", -1],
		["td15", "Quedas a cada 15 min", "dec", 1], ["sub15", "Finalizações tentadas a cada 15 min", "dec", 1],
		["def", "Defesa de golpes", "pct", 1], ["tddef", "Defesa de quedas", "pct", 1],
		["kd", "Knockdowns por luta", "dec", 1], ["ctrl15", "Controle a cada 15 min", "time", 1],
		["avg_t", "Tempo médio de luta", "time", 0], ["n", "Lutas contadas", "int", 0],
	]
	var fmt := func(v: float, kind: String) -> String:
		match kind:
			"pct":
				return Fmt.percent(v)
			"time":
				return Fmt.elapsed(v)
			"int":
				return str(int(v))
		return Fmt.dec(v, 2)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", UITokens.S2)
	grid.add_theme_constant_override(&"v_separation", UITokens.S2)
	for it: Array in tiles:
		var k := String(it[0])
		var mine := float(r[k])
		var foot := ""
		var col := Color(0, 0, 0, 0)
		if d.has(k) and String(it[2]) != "int":
			var avg := float(d[k])
			foot = "Média %s" % fmt.call(avg, String(it[2]))
			var rel := (mine - avg) / maxf(0.05, absf(avg))
			if int(it[3]) != 0 and absf(rel) >= 0.1:
				col = UIColors.GREEN if rel * int(it[3]) > 0.0 else UIColors.RED
		grid.add_child(num_tile(fmt.call(mine, String(it[2])), String(it[1]), foot, col))
	card.add_child(grid)
	# 1.62.0: golpes certos por alvo, com o boneco pintado por região.
	var tg := CareerStats.targets(f)
	if int(tg[0]) + int(tg[1]) + int(tg[2]) > 0:
		card.add_child(UIKit.gap(UITokens.S1))
		card.add_child(UIKit.kicker("Golpes certos por alvo", UIColors.ACCENT))
		card.add_child(TargetFigure.make(tg))
	# Vitórias por método.
	var rec := f.record
	var wins := int(rec["w"])
	if wins > 0:
		card.add_child(UIKit.gap(UITokens.S1))
		card.add_child(UIKit.kicker("Vitórias por método", UIColors.ACCENT))
		card.add_child(method_row("Nocaute", int(rec["ko_w"]), wins, UIColors.ACCENT))
		card.add_child(method_row("Finalização", int(rec["sub_w"]), wins, UIColors.TEXT))
		card.add_child(method_row("Decisão", int(rec["dec_w"]), wins, UIColors.DIM))
	return UIKit.card_panel(card)


## O boneco de frente com cabeça, tronco e pernas pintados pela parte dos golpes certos que foi em
## cada alvo, e ao lado as três linhas com o número e a porcentagem (como a página de atleta das
## ligas grandes).
class TargetFigure:
	extends HBoxContainer
	var tg: Array = [0, 0, 0]
	var fig: Control

	static func make(t: Array) -> TargetFigure:
		var n := TargetFigure.new()
		n.tg = t
		n.add_theme_constant_override(&"separation", UITokens.S3)
		n.fig = Control.new()
		n.fig.custom_minimum_size = Vector2(84, 150)
		n.fig.draw.connect(n._draw_fig)
		n.add_child(n.fig)
		var v := UIKit.vbox(UITokens.S1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var tot := maxi(1, int(t[0]) + int(t[1]) + int(t[2]))
		var names := ["Cabeça", "Corpo", "Pernas"]
		for i in 3:
			var row := UIKit.hbox(8)
			var nm := UIKit.label(names[i], "Body")
			nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(nm)
			var val := UIKit.label("%d  (%d%%)" % [int(t[i]), int(round(100.0 * float(t[i]) / float(tot)))], "H3")
			row.add_child(val)
			v.add_child(row)
		n.add_child(v)
		return n

	func _draw_fig() -> void:
		var tot := maxf(1.0, float(int(tg[0]) + int(tg[1]) + int(tg[2])))
		var base := UIColors.SURFACE_3
		var hot := UIColors.ACCENT
		var cols: Array = []
		for i in 3:
			cols.append(base.lerp(hot, clampf(0.25 + 1.1 * float(tg[i]) / tot, 0.0, 1.0)))
		var w := fig.size.x
		var cx := w * 0.5
		# Cabeça
		fig.draw_circle(Vector2(cx, 16), 13, cols[0])
		# Tronco e braços
		fig.draw_colored_polygon(PackedVector2Array([Vector2(cx - 22, 34), Vector2(cx + 22, 34), Vector2(cx + 17, 82), Vector2(cx - 17, 82)]), cols[1])
		fig.draw_colored_polygon(PackedVector2Array([Vector2(cx - 24, 35), Vector2(cx - 31, 76), Vector2(cx - 25, 78), Vector2(cx - 19, 44)]), cols[1].lerp(base, 0.5))
		fig.draw_colored_polygon(PackedVector2Array([Vector2(cx + 24, 35), Vector2(cx + 31, 76), Vector2(cx + 25, 78), Vector2(cx + 19, 44)]), cols[1].lerp(base, 0.5))
		# Pernas
		fig.draw_colored_polygon(PackedVector2Array([Vector2(cx - 17, 85), Vector2(cx - 2, 85), Vector2(cx - 5, 148), Vector2(cx - 16, 148)]), cols[2])
		fig.draw_colored_polygon(PackedVector2Array([Vector2(cx + 2, 85), Vector2(cx + 17, 85), Vector2(cx + 16, 148), Vector2(cx + 5, 148)]), cols[2])


## Os últimos cinco resultados em ordem de data ("VDVVE", o mais novo à direita). O arquivo do UFC
## só preenche o período anterior à carreira; no mundo fictício, a mesma lista de lutas da ficha.
static func recent_results(w: GameWorld, f: Fighter) -> String:
	var sample := UfcSample.of(f)
	var recent := String(sample.get("form", ""))
	if f.history.size() < 5 and RealBouts.full(RealBouts.key_of(f)):
		# Quem veio de outra liga tem poucas lutas na ficha do UFC: valem as últimas da carreira inteira.
		recent = ""
		for bout: Array in RealBouts.before_game(w, f).slice(-5):
			recent += String(bout[1]).left(1)
	elif sample.is_empty() and f.history.size() < 5:
		for h: Dictionary in PastFights.of(w, f).slice(-5):
			recent += String(h.get("res", "N")).left(1)
	for h: Dictionary in f.history.slice(-5):
		recent += String(h.get("res", "N")).left(1)
	return recent.right(5)


## A forma em quadros coloridos, seguida do estilo (linha do ranking).
static func form(w: GameWorld, f: Fighter) -> HBoxContainer:
	var row := UIKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for result in recent_results(w, f):
		row.add_child(result_square(result, 25))
	var style := UIKit.colored(Styles.describe(f), UIColors.MUTED, "Caps")
	style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	style.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(style)
	return row


## Quadradinho chapado com a letra do resultado (V verde, D vermelho, E e sem resultado em cinza),
## o mesmo na forma, no histórico e nos resultados (3.35).
static func result_square(res: String, px: int = 30) -> PanelContainer:
	var code := res.left(1)
	if res in ["NC", "SR"]:
		code = "–"
	elif not code in ["V", "D", "E"]:
		code = "–"
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = UIColors.L_GREEN if code == "V" else (UIColors.L_LOSS if code == "D" else UIColors.L_DIM)
	p.add_theme_stylebox_override(&"panel", sb)
	p.custom_minimum_size = Vector2(px, px)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.tooltip_text = {"V": I18n.t("Vitória"), "D": I18n.t("Derrota"), "E": I18n.t("Empate")}.get(code, I18n.t("Sem resultado"))
	var l := UIKit.colored(code, Color.WHITE, "Caps")
	l.add_theme_font_size_override(&"font_size", maxi(14, int(px * 0.6)))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


## Quanto a luta mexeu na posição dele, na lista inteira da categoria (a mesma do "#18" das
## telas): {before, after, move, kind}. before vem de "ra"/"rb", gravados na hora da luta; after de
## "ra2"/"rb2" quando o ranking da semana já saiu, senão o ranking ao vivo (a luta já mexe nele).
## kind: "sobe", "cai", "igual", "campeao", "defendeu", "perdeu" ou "" (sem dado).
static func bout_shift(w: GameWorld, b: Bout, fid: int) -> Dictionary:
	var out := {"before": -1, "after": -1, "move": 0, "kind": ""}
	if b == null or b.status != "feita" or not b.result.has("ra") or (fid != b.a and fid != b.b):
		return out
	if b.result.get("method", "") in ["SR", "NC"] or bool(b.result.get("overturned", false)):
		return out
	var side_a := fid == b.a
	var before := int(b.result.get("ra" if side_a else "rb", -1))
	var after := -1
	var key := "ra2" if side_a else "rb2"
	if b.result.has(key):
		after = int(b.result[key])
	else:
		var f := w.fighter(fid)
		if f == null or f.division != b.division:
			return out
		after = w.rank_of(f)
	out["before"] = before
	out["after"] = after
	if before == 0 and after == 0:
		out["kind"] = "defendeu"
	elif after == 0:
		out["kind"] = "campeao"
		out["move"] = maxi(before, 0)
	elif before == 0:
		out["kind"] = "perdeu"
		out["move"] = -after if after > 0 else 0
	elif before > 0 and after > 0:
		out["move"] = before - after
		out["kind"] = "sobe" if before > after else ("cai" if before < after else "igual")
	return out


## A setinha do resultado: triângulo verde com quantas posições subiu, vermelho com quantas caiu,
## "=" quando ficou no lugar, dourado para o cinturão. null sem dado (luta sem ranking gravado).
static func bout_move_tag(w: GameWorld, b: Bout, fid: int, px: int = 17) -> HBoxContainer:
	var m := bout_shift(w, b, fid)
	var kind := String(m["kind"])
	if kind == "":
		return null
	var mv := int(m["move"])
	var h := UIKit.hbox(4)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := UIColors.MUTED
	var txt := ""
	var dir := 0
	match kind:
		"sobe":
			col = UIColors.GREEN
			dir = 1
			txt = str(mv)
		"cai":
			col = UIColors.RED
			dir = -1
			txt = str(-mv)
		"igual":
			txt = "="
		"campeao":
			col = UIColors.GOLD
			dir = 1
			txt = I18n.t("Campeão")
		"defendeu":
			col = UIColors.GOLD
			txt = I18n.t("Defendeu o cinturão")
		"perdeu":
			col = UIColors.RED
			dir = -1
			txt = str(-mv) if mv < 0 else I18n.t("Perdeu o cinturão")
	if dir != 0:
		var tri := Control.new()
		tri.custom_minimum_size = Vector2(px * 0.8, px)
		tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tri.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var up := dir > 0
		tri.draw.connect(func():
			var s := tri.size
			var y0 := s.y * 0.2
			var y1 := s.y * 0.8
			var pts := PackedVector2Array([Vector2(s.x * 0.5, y0), Vector2(s.x, y1), Vector2(0, y1)]) if up else PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x * 0.5, y1)])
			tri.draw_colored_polygon(pts, col))
		h.add_child(tri)
	var l := UIKit.colored(txt, col, "Caps")
	l.uppercase = true
	l.add_theme_font_size_override(&"font_size", px)
	if txt.is_valid_int() or txt == "=":
		l.add_theme_font_override(&"font", DataTable.tabular_font())
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(l)
	var fr := func(r: int) -> String: return I18n.t("campeão") if r == 0 else ("#%d" % r if r > 0 else I18n.t("sem ranking"))
	h.tooltip_text = "%s → %s" % [fr.call(int(m["before"])), fr.call(int(m["after"]))]
	return h


## Setinha do ranking desde a semana anterior (Rankings.move): triângulo verde para cima com
## quantas posições subiu, vermelho para baixo com quantas caiu, NOVO para quem entrou. null parado.
static func rank_move(w: GameWorld, f: Fighter, px: int = 18) -> Control:
	var m := Rankings.move(w, f)
	if m == 0:
		return null
	var h := UIKit.hbox(3)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if m == Rankings.MOVE_NEW:
		var n := UIKit.colored(I18n.t("Novo"), UIColors.ACCENT, "Caps")
		n.uppercase = true
		n.add_theme_font_size_override(&"font_size", px)
		h.add_child(n)
		h.tooltip_text = I18n.t("Entrou no ranking")
		return h
	var up := m > 0
	var col := UIColors.ink(UIColors.GREEN if up else UIColors.RED)
	var tri := Control.new()
	tri.custom_minimum_size = Vector2(px * 0.8, px)
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tri.draw.connect(func():
		var s := tri.size
		var y0 := s.y * 0.22
		var y1 := s.y * 0.78
		var pts := PackedVector2Array([Vector2(s.x * 0.5, y0), Vector2(s.x, y1), Vector2(0, y1)]) if up else PackedVector2Array([Vector2(0, y0), Vector2(s.x, y0), Vector2(s.x * 0.5, y1)])
		tri.draw_colored_polygon(pts, col))
	h.add_child(tri)
	var l := UIKit.colored(str(absi(m)), col, "Caps")
	l.add_theme_font_size_override(&"font_size", px)
	l.add_theme_font_override(&"font", DataTable.tabular_font())
	h.add_child(l)
	h.tooltip_text = (I18n.t("Subiu %d no ranking") if up else I18n.t("Caiu %d no ranking")) % absi(m)
	return h
