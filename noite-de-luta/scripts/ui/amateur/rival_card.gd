extends RefCounted
## A ficha de um rival do circuito, na folha que abre por cima do mural: rosto, cartel, o que ele faz bem, medalhas e
## cada luta contra o atleta. Ele ainda não existe no mundo profissional, então não tem perfil.
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")


static func open(w: GameWorld, f: Fighter, id: int) -> void:
	var c := Am.who(w, f, id)
	if c == null:
		return
	var row := Am.find(w, id)
	var v := UIKit.vbox(10)
	v.custom_minimum_size.x = 560
	var top := UIKit.hbox(18)
	v.add_child(top)
	top.add_child(FightKit.cutout(w, c, 190, false, 1.06))
	var info := UIKit.vbox(4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_END
	top.add_child(info)
	var who := UIKit.hbox(10)
	who.add_child(Flag.make(c.nation, 36))
	var city := UIKit.label(I18n.t(c.city), "Meta")
	city.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(city)
	info.add_child(who)
	info.add_child(PosterLabel.make(c.first, 34))
	info.add_child(PosterLabel.make(c.last, 54))
	info.add_child(UIKit.label("%s · %s · %s" % [Am.record_text(c), I18n.t("%d anos") % w.age_of(c), I18n.t(Styles.short(c.base))], "Small"))
	# Só quem já dividiu o cage com ele, ou estudou a fita, sabe onde ele é bom.
	if int((row.get("met", [0, 0]) as Array)[0]) + int((row.get("met", [0, 0]) as Array)[1]) > 0:
		var keys := ["maos", "chutes", "potencia", "queda", "def_queda", "por_cima", "por_baixo", "finalizacao", "cardio", "velocidade", "movimentacao"]
		keys.sort_custom(func(a: String, b: String) -> bool: return c.a(a) > c.a(b))
		v.add_child(_row(I18n.t("Forte"), _names(keys.slice(0, 2))))
		v.add_child(_row(I18n.t("Fraco"), _names(keys.slice(keys.size() - 2))))
	var m: Array = row.get("m", [0, 0, 0])
	if int(m[0]) + int(m[1]) + int(m[2]) > 0:
		v.add_child(UIKit.kv(I18n.t("Medalhas"), " · ".join(range(3).filter(func(i: int) -> bool: return int(m[i]) > 0).map(func(i: int) -> String: return "%d %s" % [int(m[i]), I18n.t(String(Book.MEDALS[i])).to_lower()]))))
	var past := bouts(w, id)
	if not past.is_empty():
		v.add_child(UIKit.section_header(I18n.t("Contra você")))
		for it: Array in past.slice(0, 5):
			v.add_child(_row(String(it[0]), String(it[1])))
	v.add_child(UIKit.button(I18n.t("Voltar"), "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v, true)


## Nome, pontinhos e valor, sempre na mesma letra.
static func _row(key: String, value: String) -> Control:
	var h := UIKit.kv(key, "-")
	(h.get_child(h.get_child_count() - 1) as Label).text = value
	return h


static func _names(keys: Array) -> String:
	return I18n.t("%s e %s") % [I18n.t(String(Fighter.ATTR_NAMES[keys[0]])).to_lower(), I18n.t(String(Fighter.ATTR_NAMES[keys[1]])).to_lower()]


## As lutas contra ele: [[campeonato e rodada, como acabou], ...], da mais nova para a mais antiga.
static func bouts(w: GameWorld, id: int) -> Array:
	var out: Array = []
	for row: Dictionary in Am.state(w).get("log", []):
		for x: Array in row.f:
			if int(x[0]) == id:
				out.push_front(["%s, %s" % [String(row.name), Am.round_name(int(x[7]), String(row.k)).to_lower()], how(bool(x[3]), String(x[4]), int(x[5]))])
	return out


static func how(won: bool, method: String, rnd: int) -> String:
	var by := ""
	match method:
		"DEC":
			by = I18n.t("nos pontos")
		"FIN":
			by = I18n.t("por finalização")
		"WO":
			by = I18n.t("sem lutar")
		_:
			by = I18n.t("por nocaute")
	var out := "%s %s" % [I18n.t("Vitória") if won else I18n.t("Derrota"), by]
	return out if method in ["DEC", "WO"] else out + ", " + I18n.t("round %d") % rnd
