extends RefCounted
## A comparação dos dois atletas numa folha: atributos frente a frente e envergadura.
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const STATS := [
	["Trocação", ["maos", "chutes", "potencia", "movimentacao"]],
	["Clinch", ["clinch", "forca"]],
	["Quedas", ["queda", "por_cima"]],
	["Defesa de quedas", ["def_queda"]],
	["Finalização", ["finalizacao", "por_baixo"]],
	["Defesa", ["defesa", "def_finalizacao"]],
	["Fôlego", ["cardio"]]]
const CORNERS := [Color("#FF4157"), Color("#58ABFF")]


static func open(pair: Array) -> void:
	var narrow := UILayout.viewport.x < 820
	var v := UIKit.vbox(13)
	v.set_meta(&"pc_wide", true)
	v.custom_minimum_size.x = minf(840.0, UILayout.viewport.x - 128.0)
	v.add_child(UIKit.section_header(I18n.t("Comparar atletas")))
	var names := UIKit.hbox(24)
	for i in 2:
		var l := Kit.fitted((pair[i] as Fighter).short_name().to_upper(), 36, CORNERS[i])
		if i == 1:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		names.add_child(l)
	v.add_child(names)
	for metric: Array in STATS:
		var row := UIKit.hbox(6)
		var title := Kit.line(I18n.t(metric[0]), 18 if narrow else 22, UIColors.TEXT, false)
		title.custom_minimum_size.x = 174 if narrow else 218
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		for i in 2:
			var value := roundi((pair[i] as Fighter).avg(metric[1]))
			var label := Kit.line(str(value), 26, UIColors.TEXT)
			label.custom_minimum_size.x = 40
			var bar := Control.new()
			bar.size_flags_horizontal = Kit.WIDE
			bar.draw.connect(func():
				var w := bar.size.x * clampf(value * 0.01, 0.0, 1.0)
				var y := (bar.size.y - 10.0) * 0.5
				bar.draw_rect(Rect2(0, y, bar.size.x, 10), Color(UIColors.MUTED, 0.24))
				bar.draw_rect(Rect2(bar.size.x - w if i == 0 else 0.0, y, w, 10), CORNERS[i]))
			if i == 0:
				row.add_child(label)
				row.add_child(bar)
				row.add_child(title)
			else:
				row.add_child(bar)
				row.add_child(label)
		v.add_child(row)
	var diff: int = pair[0].reach_cm - pair[1].reach_cm
	var reach := I18n.t("Mesma envergadura.") if diff == 0 else I18n.t("%s tem %s a mais de alcance.") % [pair[0 if diff > 0 else 1].short_name(), Fmt.height(absi(diff))]
	v.add_child(UIKit.label(reach, "Small", true))
	v.add_child(Kit.button(I18n.t("Voltar"), UIManager.close_modal, "back", true))
	UIManager.show_modal(v)
