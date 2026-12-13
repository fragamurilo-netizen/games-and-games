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


## A faixa de uma luta do histórico (a de decisão vai até o fim do último round).
static func rtm_hist(hst: Dictionary, rounds_default: int = 3) -> HBoxContainer:
	var m := String(hst.get("method", ""))
	var rnd := int(hst.get("round", rounds_default))
	var t := float(hst.get("time", 300.0))
	if m in ["DEC", "EMP"]:
		t = 300.0
	return rtm(rnd, t, method_text(String(hst.get("detail", "")), m))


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
	card.add_child(UIKit.label("Estatísticas", "Section"))
	if RealWorld.is_real_fighter(f):
		card.add_child(UIKit.label(I18n.t("Totais do jogo, com estimativas para as lutas anteriores sem dados."), "Small", true))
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


## Resultados em ordem de data. O arquivo do UFC só preenche o período anterior
## à carreira. No mundo fictício, usamos a mesma lista de lutas da ficha.
static func form(w: GameWorld, f: Fighter) -> HBoxContainer:
	var row := UIKit.hbox(4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sample := UfcSample.of(f)
	var recent := String(sample.get("form", ""))
	if sample.is_empty() and f.history.size() < 5:
		for h: Dictionary in PastFights.of(w, f).slice(-5):
			recent += String(h.get("res", "N")).left(1)
	for h: Dictionary in f.history.slice(-5):
		recent += String(h.get("res", "N")).left(1)
	for result in recent.right(5):
		var block := ColorRect.new()
		block.custom_minimum_size = Vector2(26, 25)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.color = UIColors.L_GREEN if result == "V" else (UIColors.L_LOSS if result == "D" else UIColors.L_DIM)
		var letter := UIKit.colored(result, UIColors.ON_INK, "Caps")
		letter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.add_theme_font_size_override(&"font_size", 17)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.add_child(letter)
		row.add_child(block)
	var style := UIKit.colored(Styles.describe(f), UIColors.MUTED, "Caps")
	style.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	style.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	style.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(style)
	return row


## O recorte observado é independente dos números acumulados pelo jogo.
static func archive(d: Dictionary) -> Control:
	var card := UIKit.card("Card", UITokens.S2)
	card.add_child(UIKit.kicker(I18n.t("UFCStats  /  até 05.12.2026"), UIColors.ACCENT))
	card.add_child(UIKit.label(I18n.t("Desempenho no UFC"), "Section"))
	var minutes := float(d.s) / 60.0
	card.add_child(UIKit.label(I18n.t("%d lutas com estatísticas completas  ·  %d min") % [int(d.n), roundi(minutes)], "Small", true))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", UITokens.S1)
	grid.add_theme_constant_override(&"v_separation", UITokens.S1)
	var defense := "—" if int(d.opp_td_att) == 0 else "%d%%" % roundi(100.0 * (1.0 - float(d.opp_td) / float(d.opp_td_att)))
	grid.add_child(num_tile(("%.2f" % (float(d.sig) / minutes)).replace(".", ","), I18n.t("Golpes certos / min")))
	grid.add_child(num_tile(("%.2f" % (float(d.opp_sig) / minutes)).replace(".", ","), I18n.t("Golpes sofridos / min")))
	grid.add_child(num_tile(("%.2f" % (15.0 * float(d.td) / minutes)).replace(".", ","), I18n.t("Quedas / 15 min")))
	grid.add_child(num_tile(defense, I18n.t("Defesa de quedas")))
	card.add_child(grid)
	card.add_child(UIKit.label(I18n.t("Só golpes significativos. A amostra não inclui as lutas simuladas na carreira."), "Small", true))
	card.add_child(UIKit.kicker(I18n.t("Últimos resultados da amostra")))
	var recent: Array = d.recent
	for i in range(recent.size() - 1, -1, -1):
		var item: Array = recent[i]
		var date := String(item[0]).split("-")
		var row := UIKit.hbox(10)
		var tag := result_tag("NC" if item[1] == "N" else item[1])
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tag)
		var col := UIKit.vbox(0)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name_label := UIKit.label(String(item[2]), "H3", true)
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		col.add_child(name_label)
		col.add_child(UIKit.label("%s/%s/%s  ·  %s  ·  R%d  %s" % [date[2], date[1], date[0], I18n.t(item[3]), int(item[4]), item[5]], "Small", true))
		row.add_child(col)
		card.add_child(row)
	return UIKit.card_panel(card)
