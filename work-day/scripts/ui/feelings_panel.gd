extends RefCounted
## Mostra as duas direções sem misturar amizade e intenção de se aproximar.
const UI := preload("res://scripts/ui/office_theme.gd")


static func build(hud: Hud, parent: Control, e: Employee) -> void:
	var feelings := hud.sim.social.feelings
	var row := HBoxContainer.new()
	parent.add_child(row)
	var pick := OptionButton.new()
	pick.name = "RelationshipTarget"
	pick.fit_to_longest_item = false
	pick.clip_text = true
	pick.accessibility_name = "Comparar relação com"
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.add_theme_stylebox_override("normal", UI.box(UI.WELL, 4, UI.LINE))
	row.add_child(pick)
	pick.add_item("Com você")
	pick.set_item_metadata(0, "")
	var available := []
	for o: Employee in hud.sim.active_staff():
		if o == e:
			continue
		var a := feelings.read(e, o)
		var b := feelings.read(o, e)
		var priority := maxf(absf(a.sympathy), absf(b.sympathy)) + maxf(a.interest, b.interest)
		if e.mente.get("peer_partner") == o.id or e.mente.get("peer_conflict", {}).get("other") == o.id or a.blocked:
			priority += 2.0
		available.append([priority, o])
	available.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for pair: Array in available:
		var o: Employee = pair[1]
		pick.add_item(o.nome)
		pick.set_item_metadata(pick.item_count - 1, o.id)
		if o.id == hud.get_meta("relationship_target", ""):
			pick.select(pick.item_count - 1)
	var jump := hud._button(row, "Ver ficha", func() -> void:
		hud.select_request.emit(str(pick.get_item_metadata(pick.selected))))
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.box(UI.WELL, 5, UI.LINE, 12, 10))
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.name = "Sentiments"
	card.add_child(box)
	var update := func(i: int) -> void:
		var id := str(pick.get_item_metadata(i))
		hud.set_meta("relationship_target", id)
		var o: Employee = hud.sim.by_id.get(id)
		jump.visible = o != null and not o.gone()
		hud._clear(box)
		var feeling := feelings.read(e, o)
		var other := o.apelido if o != null else "você"
		_direction(hud, box, e.apelido, other, feeling)
		var history: Array
		if o != null:
			_direction(hud, box, other, e.apelido, feelings.read(o, e))
			history = e.relacoes.get(id, {}).get("impressions", [])
		else:
			var you := feelings.player(e)
			var tone := "Apoio" if you.sympathy >= 0.04 else ("Hostilidade" if you.sympathy <= -0.1 else "Neutra")
			box.add_child(hud._label("Sua atitude   /   %s" % tone, 16, UI.SOFT))
			if you.interest > 0.0:
				box.add_child(hud._label("Você demonstrou interesse.", 16, UI.SOFT))
			history = e.mente.get("player_attitude", {}).get("impressions", [])
		if feeling.boundary:
			box.add_child(hud._label("Contato bloqueado" if feeling.blocked else "Limite expresso   /   Só trabalho", 16, UI.RED))
		for memo: Dictionary in history:
			box.add_child(hud._label("Dia %d   /   %s" % [int(memo.day), memo.note], 16, UI.SOFT))
	pick.item_selected.connect(update)
	update.call(pick.selected)


static func _direction(hud: Hud, box: VBoxContainer, source: String, target: String, feel: Dictionary) -> void:
	var feelings := hud.sim.social.feelings
	var label := feelings.label(feel.sympathy)
	var tint := UI.RED if feel.sympathy <= feelings.rules.dislike else (UI.MINT if feel.sympathy >= feelings.rules.like else UI.PAPER)
	var detail := "Atração %d    ·    Interesse %d" % [roundi(feel.attraction * 100), roundi(feel.interest * 100)]
	var line := "%s → %s    /    %s" % [source, target, label]
	if label != "Neutro":
		line += " %d" % roundi(absf(feel.sympathy) * 100)
	box.add_child(hud._label(line, 17, tint))
	box.add_child(hud._label(detail, 16, UI.SOFT))
