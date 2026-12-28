extends RefCounted
## Peças do Fighter Stats: a medida com a régua da categoria e a linha do frente a frente.

const Stats := preload("res://scripts/systems/fighter_stats.gd")


## A régua: do pior ao melhor da categoria. O preenchimento é a posição dele e o risco é a média.
class Ruler:
	extends Control
	var share := 0.0:
		set(v):
			share = v
			queue_redraw()
	var mean := 0.5
	var tint := Color.WHITE

	func _draw() -> void:
		var y := size.y * 0.5
		draw_rect(Rect2(0, y - 4, size.x, 8), UIColors.SURFACE_3)
		draw_rect(Rect2(0, y - 4, maxf(6.0, size.x * share), 8), tint)
		draw_rect(Rect2(clampf(size.x * mean, 0, size.x) - 1.5, y - 9, 3, 18), UIColors.TEXT)


## Nome, número grande, régua e a posição na categoria.
static func metric(key: String, f: Fighter, rows: Dictionary) -> VBoxContainer:
	var v := UIKit.vbox(2)
	var info: Array = Stats.METRICS[key]
	var at := Stats.standing(rows, f.id, key)
	var top := UIKit.hbox(UITokens.S2)
	var name := UIKit.label(String(info[0]), "H3", true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(name)
	var value := UIKit.label(Stats.text(key, float(rows[f.id][key])), "Stat")
	value.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(value)
	v.add_child(top)
	if int(info[2]) == 0:
		return v
	var share := float(at.share)
	var ruler := Ruler.new()
	ruler.mean = float(at.mean)
	ruler.tint = tone(share)
	ruler.custom_minimum_size.y = 20
	ruler.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ruler)
	if Anim.on():
		Anim.grow(ruler, "share", share, 0.45, 0.06, 0.0)
	else:
		ruler.share = share
	v.add_child(UIKit.colored(I18n.t("%s de %d") % [Fmt.ordinal(int(at.pos)), int(at.of)], tone(share) if share >= 0.67 or share < 0.34 else UIColors.MUTED, "Small"))
	return v


## Terço de cima em verde, terço de baixo em vermelho, o meio em cinza.
static func tone(share: float) -> Color:
	return UIColors.GREEN if share >= 0.67 else (UIColors.RED if share < 0.34 else UIColors.DIM)


## Frente a frente: os dois valores, o nome da medida no meio e a barra dividida. A cor do canto
## só acende em quem leva a melhor.
static func duel(key: String, a: float, b: float) -> VBoxContainer:
	var v := UIKit.vbox(4)
	var best := Stats.winner(key, a, b)
	var row := UIKit.hbox(8)
	var tints := [UIColors.CORNER_RED, UIColors.CORNER_BLUE]
	for i in 2:
		var l := UIKit.label(Stats.text(key, a if i == 0 else b), "Stat")
		l.custom_minimum_size.x = 104
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.add_theme_color_override(&"font_color", UIColors.TEXT if best == i else UIColors.MUTED)
		row.add_child(l)
		if i == 0:
			var name := UIKit.label(String((Stats.METRICS[key] as Array)[3]), "Caps", true)
			name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			row.add_child(name)
	v.add_child(row)
	var bars := UIKit.hbox(4)
	var total := a + b
	for i in 2:
		var bar := ColorRect.new()
		bar.color = tints[i] if best == i else UIColors.SURFACE_3
		bar.custom_minimum_size.y = 7
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_stretch_ratio = maxf(0.04, (a if i == 0 else b) / total) if total > 0.0 else 1.0
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)
	v.add_child(bars)
	return v


## Uma medida de antes para agora: a carreira, a seta e as últimas lutas. A cor diz se melhorou.
static func shift(key: String, career: float, now: float) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var info: Array = Stats.METRICS[key]
	var name := UIKit.label(String(info[3]), "Body")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name)
	var old := UIKit.label(Stats.text(key, career), "Small")
	old.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(old)
	var step := 0
	if Stats.text(key, career) != Stats.text(key, now) and absf(now - career) > maxf(0.02, absf(career) * 0.06):
		step = 1 if (now - career) * int(info[2]) > 0.0 else -1
	var tint: Color = [UIColors.RED, UIColors.TEXT, UIColors.GREEN][step + 1]
	h.add_child(UIKit.colored("→", UIColors.MUTED, "Small"))
	var fresh := UIKit.colored(Stats.text(key, now), tint, "Stat")
	fresh.custom_minimum_size.x = 92
	fresh.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(fresh)
	return h


## Vitórias para um lado e derrotas para o outro, com o rótulo no meio.
static func mirror(label: String, won: int, lost: int, most: int) -> HBoxContainer:
	var h := UIKit.hbox(8)
	for i in 2:
		var n := won if i == 0 else lost
		var num := UIKit.colored(str(n), UIColors.TEXT if n > 0 else UIColors.MUTED, "H3")
		num.custom_minimum_size.x = 34
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var rail := UIKit.hbox(0)
		rail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var bar := ColorRect.new()
		bar.color = (UIColors.GREEN if i == 0 else UIColors.RED) if n > 0 else UIColors.SURFACE_3
		bar.custom_minimum_size = Vector2(3, 14)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.size_flags_stretch_ratio = maxf(0.03, float(n) / most)
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gap.size_flags_stretch_ratio = maxf(0.001, 1.0 - float(n) / most)
		for it: Control in ([gap, bar] if i == 0 else [bar, gap]):
			rail.add_child(it)
		if i == 0:
			h.add_child(num)
			h.add_child(rail)
			var mid := UIKit.label(label, "Small")
			mid.custom_minimum_size.x = 104
			mid.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(mid)
		else:
			h.add_child(rail)
			h.add_child(num)
	return h


## Um recorte do cartel: rótulo, vitórias-derrotas e o aproveitamento.
static func record(label: String, r: Array) -> HBoxContainer:
	var h := UIKit.hbox(UITokens.S2)
	var name := UIKit.label(label, "Body")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	h.add_child(name)
	var share := float(r[0]) / maxf(1.0, float(r[0]) + float(r[1]))
	h.add_child(UIKit.colored("%d-%d" % [r[0], r[1]] + ("-%d" % r[2] if int(r[2]) > 0 else ""), UIColors.TEXT, "Stat"))
	var pct := UIKit.colored(Fmt.percent(share), tone(share) if int(r[0]) + int(r[1]) >= 3 else UIColors.MUTED, "Small")
	pct.custom_minimum_size.x = 62
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pct)
	return h
