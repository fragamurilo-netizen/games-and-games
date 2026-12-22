class_name MatchKit
extends RefCounted
## Peças do matchmaker do presidente (3.20.0): o cartão de uma ideia de luta (os dois frente a
## frente, as etiquetas do porquê, o hype, a balança de chances e o aceite) e a balança sozinha.


## Barra das chances: vermelho à esquerda com a chance do corner vermelho, azul à direita.
static func odds_bar(p: float, h: int = 26) -> Control:
	var bar := Control.new()
	bar.custom_minimum_size = Vector2(0, h)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pa := clampf(p, 0.0, 1.0)
	var red := roundi(pa * 100.0)
	bar.accessibility_name = "%s: %d%% · %s: %d%%" % [I18n.t("Corner vermelho"), red, I18n.t("Corner azul"), 100-red]
	bar.draw.connect(func():
		var wd := bar.size.x
		var cut := roundf(wd * pa)
		bar.draw_rect(Rect2(0, 0, cut, h), UIColors.CORNER_RED)
		bar.draw_rect(Rect2(cut, 0, wd - cut, h), UIColors.CORNER_BLUE)
		bar.draw_rect(Rect2(cut - 1, -2, 2, h + 4), UIColors.ON_INK)
		var font := DataTable.tabular_font()
		var fs := int(h * 0.72)
		var ta := "%d%%" % red
		var tb := "%d%%" % (100-red)
		var base := h * 0.5 + fs * 0.36
		bar.draw_string(font, Vector2(8, base), ta, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.ON_INK)
		var tw := font.get_string_size(tb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		bar.draw_string(font, Vector2(wd - tw - 8, base), tb, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.ON_INK))
	return bar


## Etiquetas do porquê (no máximo `n`).
static func tags(rate: Dictionary, n: int = 3) -> HFlowContainer:
	var fl := UIKit.flow(6)
	var i := 0
	for t: Array in rate.get("tags", []):
		if i >= n:
			break
		fl.add_child(UIKit.pill(String(t[0]), MatchIdeas.tag_color(String(t[1])), 17))
		i += 1
	return fl


## O rótulo da balança: "Parelha", "Leve favorito" ou "Favorito claro".
static func balance_name(bal: float) -> String:
	if bal >= 0.8:
		return "Parelha"
	if bal >= 0.5:
		return "Leve favorito"
	return "Favorito claro"


## Cartão de uma ideia de luta. `accept` é a chance de as duas equipes aceitarem (−1 = não mostra).
static func idea_card(w: GameWorld, idea: Dictionary, accept: float, cb: Callable, rank_no: int = 0) -> PanelContainer:
	var fa: Fighter = idea["a"]
	var fb: Fighter = idea["b"]
	var r: Dictionary = idea["rate"]
	var v := UIKit.vbox(6)
	var top := UIKit.hbox(8)
	if rank_no > 0:
		var no := UIKit.label("%d" % rank_no, "H3")
		no.add_theme_color_override(&"font_color", UIColors.ACCENT if rank_no <= 3 else UIColors.MUTED)
		top.add_child(no)
	var dv := UIKit.label(Matchmaker.division_name(fa.division), "Caps")
	dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(dv)
	top.add_child(EventKit.hype_tag(float(r["hype"])))
	v.add_child(top)
	v.add_child(FightKit.faceoff(w, fa, fb, 96))
	var rk := UIKit.hbox(8)
	var la := UIKit.label(w.rank_text(fa), "Caps")
	la.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w.rank_of(fa) == 0:
		la.add_theme_color_override(&"font_color", UIColors.GOLD)
	rk.add_child(la)
	var mid := UIKit.label(balance_name(float(r["bal"])), "Caps")
	mid.add_theme_color_override(&"font_color", UIColors.MUTED)
	rk.add_child(mid)
	var lb := UIKit.label(w.rank_text(fb), "Caps")
	lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if w.rank_of(fb) == 0:
		lb.add_theme_color_override(&"font_color", UIColors.GOLD)
	rk.add_child(lb)
	v.add_child(rk)
	v.add_child(odds_bar(float(r["p"])))
	v.add_child(tags(r))
	if accept >= 0.0:
		var ac := UIKit.hbox(8)
		var al := UIKit.label("Aceite das equipes", "Small")
		al.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ac.add_child(al)
		ac.add_child(UIKit.colored(Signing.chance_label(accept), UIColors.GREEN if accept >= 0.5 else UIColors.ORANGE, "Caps"))
		v.add_child(ac)
	var row := UIKit.tap_row(v, cb, "Card")
	FightKit.link_portraits(row, [fa, fb])
	var touch := row.find_child("Tap", true, false) as Button
	touch.accessibility_name = "Ver ideia: %s × %s" % [fa.short_name(), fb.short_name()]
	var reasons := (r.get("tags", []) as Array).map(func(t: Array) -> String: return String(t[0]))
	touch.accessibility_description = ", ".join(reasons.slice(0, 3))
	return row
