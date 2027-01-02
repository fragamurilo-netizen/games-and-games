class_name AthleteKit
extends RefCounted
## Peças da página de atleta: o bloco de estatísticas (precisão com barra e a tabela ao lado da média da
## categoria), a etiqueta do resultado e a faixa round · tempo · método das lutas.


## Vitórias no 1º round (nocaute ou finalização), das lutas do jogo e das de antes.
static func first_round_wins(w: GameWorld, f: Fighter) -> int:
	var n := 0
	for src: Array in [f.history, PastFights.of(w, f)]:
		for h: Dictionary in src:
			if String(h.get("res", "")) == "V" and not String(h.get("method", "")) in ["DEC", "EMP", "SR"] and int(h.get("round", 9)) == 1:
				n += 1
	return n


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


## Precisão: o que mede, o percentual e a barra; embaixo, a conta ("482 de 1.022").
static func accuracy_block(title: String, pct: float, a_cap: String, a_val: int, b_cap: String, b_val: int) -> VBoxContainer:
	var v := UIKit.vbox(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UIKit.hbox(8)
	var t := UIKit.label(title, "H3", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(UIKit.label(Fmt.percent(pct), "Stat"))
	v.add_child(h)
	v.add_child(UIKit.meter(clampf(pct, 0.0, 1.0) * 100.0))
	v.add_child(UIKit.label("%s %s · %s %s" % [I18n.t(a_cap), Fmt.thousands(a_val), I18n.t(b_cap), Fmt.thousands(b_val)], "Small"))
	return v


## Uma linha de método: nome, barra e "6 (40%)".
static func method_row(caption: String, n: int, total: int, _color := Color(0, 0, 0, 0)) -> VBoxContainer:
	var v := UIKit.vbox(4)
	var h := UIKit.hbox(8)
	var c := UIKit.label(caption, "H3")
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(c)
	var pct := float(n) / float(maxi(1, total))
	h.add_child(UIKit.label("%d (%s)" % [n, Fmt.percent(pct)], "H3"))
	v.add_child(h)
	v.add_child(UIKit.meter(pct * 100.0, 8))
	return v


## As estatísticas dele impressas ao lado das da categoria: a precisão, o ritmo, as defesas e onde os golpes entram.
static func stats_sheet(w: GameWorld, f: Fighter) -> Control:
	var r := CareerStats.rates(f)
	if int(r["n"]) <= 0:
		return null
	var d := CareerStats.division_rates(w, f.division)
	# [chave, rótulo, formato]
	var lines := [
		["acc", "Precisão", "pct"], ["slpm", "Golpes por minuto", "dec"],
		["sapm", "Sofridos por minuto", "dec"], ["def", "Defesa de golpes", "pct"],
		["tdacc", "Quedas certas", "pct"], ["td15", "Quedas em 15 min", "dec"],
		["tddef", "Defesa de quedas", "pct"], ["ctrl15", "Controle em 15 min", "time"],
		["sub15", "Finaliz. em 15 min", "dec"], ["kd", "Knockdowns", "dec"],
		["avg_t", "Tempo de luta", "time"],
	]
	var fmt := func(v: float, kind: String) -> String:
		match kind:
			"pct":
				return Fmt.percent(v)
			"time":
				return Fmt.elapsed(v)
		return Fmt.dec(v, 2)
	var rows: Array = []
	for it: Array in lines:
		var k := String(it[0])
		rows.append([I18n.t(String(it[1])), fmt.call(float(r[k]), String(it[2])), fmt.call(float(d[k]), String(it[2])) if d.has(k) else "–"])
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(PaperSheet.of(PaperTable.make(I18n.t("Por luta"), [f.last, I18n.t("Categoria")], rows).versus()))
	var spots := target_rows(f)
	if spots != null:
		v.add_child(spots)
	return v


## Em que parte do corpo os golpes dele entram; nulo para quem ainda não tem conta.
static func target_rows(f: Fighter) -> Control:
	var tg := CareerStats.targets(f)
	var total := int(tg[0]) + int(tg[1]) + int(tg[2])
	if total <= 0:
		return null
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.label(I18n.t("Onde os golpes entram"), "Section"))
	for i in 3:
		v.add_child(method_row(I18n.t(["Cabeça", "Corpo", "Pernas"][i]), int(tg[i]), total))
	return v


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


## A forma em letras, seguida do estilo (linha do ranking).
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


## V, D ou E; o que não teve vencedor nem empate leva um traço.
static func result_letter(res: String) -> String:
	return res.left(1) if res.left(1) in ["V", "D", "E"] else "–"


## A letra do resultado em letra de cartaz: vitória em branco cheio, derrota em vermelho, o resto apagado.
static func result_square(res: String, px: int = 30) -> Control:
	var code := result_letter(res)
	var l := PosterLabel.make(code, roundi(px * 1.05), UIColors.TEXT if code == "V" else (UIColors.ink(UIColors.RED) if code == "D" else UIColors.DIM), 96.0, HORIZONTAL_ALIGNMENT_CENTER)
	l.custom_minimum_size.x = roundi(px * 0.8)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.tooltip_text = {"V": I18n.t("Vitória"), "D": I18n.t("Derrota"), "E": I18n.t("Empate")}.get(code, I18n.t("Sem resultado"))
	return l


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
