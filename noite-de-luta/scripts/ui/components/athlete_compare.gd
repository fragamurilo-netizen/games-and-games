extends RefCounted
## A comparação dos dois atletas numa folha: a ficha e os atributos, frente a frente.
const STATS := [
	["Trocação", ["maos", "chutes", "potencia", "movimentacao"]],
	["Clinch", ["clinch", "forca"]],
	["Quedas", ["queda", "por_cima"]],
	["Defesa de quedas", ["def_queda"]],
	["Finalização", ["finalizacao", "por_baixo"]],
	["Defesa", ["defesa", "def_finalizacao"]],
	["Fôlego", ["cardio"]]]


static func open(pair: Array) -> void:
	var a: Fighter = pair[0]
	var b: Fighter = pair[1]
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 600
	v.add_child(DuelTable.make(a.short_name(), b.short_name(), body(a, b) + skills(a, b)))
	UIManager.show_modal(v, true)


static func body(a: Fighter, b: Fighter) -> Array:
	return [
		[I18n.t("Cartel"), a.record_text(), b.record_text()],
		[I18n.t("Altura"), Fmt.height(a.height_cm), Fmt.height(b.height_cm)],
		[I18n.t("Envergadura"), "%d cm" % a.reach_cm, "%d cm" % b.reach_cm],
		[I18n.t("Base"), a.stance_name(), b.stance_name()],
	]


static func skills(a: Fighter, b: Fighter) -> Array:
	return STATS.map(func(m: Array) -> Array:
		var x := roundi(a.avg(m[1]))
		var y := roundi(b.avg(m[1]))
		return [I18n.t(m[0]), str(x), str(y), x, y])
