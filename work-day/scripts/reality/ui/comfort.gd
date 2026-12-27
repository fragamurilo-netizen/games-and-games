extends RefCounted


const Kit := preload("res://scripts/reality/ui/kit.gd")


static func append(v: VBoxContainer, s: RefCounted, p: RefCounted, compact := false) -> void:
	var state: Dictionary = s.climate.status(p)
	var sunlight: float = s.climate.sun()
	var outside := "Chuva" if s.weather().chuva >= 0.25 else "Sol forte" if sunlight > 0.63 else "Sol moderado" if sunlight > 0.35 else "Sol fraco" if sunlight > 0.05 else "Sem sol"
	var title := Kit.hbox(18)
	title.add_child(Kit.label("AGORA" if compact else "CONFORTO E RECUPERAÇÃO", 20, Kit.CYAN, Kit.HEAD))
	title.add_child(Kit.label("%d °C no jardim    ·    %s" % [roundi(s.climate.air()), outside], 18, Kit.GOLD if sunlight > 0.63 else Kit.WHITE))
	v.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 6 if compact else 9
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 5)
	v.add_child(grid)
	var values := [["Calor", state.heat], ["Esforço", state.exertion], ["Suor", state.sweat], ["Protetor", state.spf], ["Pele molhada", state.wet], ["Cabelo úmido", state.wet_hair]]
	if not compact:
		values.append_array([["Rubor", state.flush], ["Bronzeado", state.tan], ["Ardência", state.burn]])
	for metric: Array in values:
		var value: float = metric[1]
		var warm: bool = metric[0] in ["Calor", "Esforço", "Suor", "Rubor", "Ardência"]
		var bar_color := Kit.CYAN if not warm else Kit.RED if value > 0.72 else Kit.GOLD
		grid.add_child(Kit.label(metric[0], 17, Kit.SOFT))
		grid.add_child(Kit.bar(value, bar_color, 88 if compact else 109, 8))
		var label := Kit.label("%d%%" % roundi(value * 100), 16, Kit.WHITE, Kit.HEAD)
		label.custom_minimum_size.x = 46
		grid.add_child(label)
	if compact:
		var hint: String = s.climate.advice(p, true)
		if hint != "": v.add_child(Kit.label(hint, 18, Kit.GOLD, Kit.BODY, true))
	else:
		v.add_child(Kit.label(s.climate.bank.perfis[state.preference] + "    ·    %d min de sol direto equivalente hoje" % roundi(float(p.habits.hoje.get("sol", 0.0)) + state.sun_minutes), 17, Kit.WHITE, Kit.BODY, true))
