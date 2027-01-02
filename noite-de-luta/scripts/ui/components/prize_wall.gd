extends RefCounted
## A parede dos prêmios: um cartaz grande e os outros em volta. É da noite de gala e do Legado.


## Um cartaz grande e os pequenos em volta: dois por fila com a tela em pé, todos na mesma parede deitada.
static func hang(c: VBoxContainer, room: float, tiles: Array) -> void:
	if tiles.is_empty():
		return
	var wide := UILayout.side_by_side()
	var posters := tiles.filter(func(t: Control) -> bool: return not t is PaperStrip)
	var strips := tiles.filter(func(t: Control) -> bool: return t is PaperStrip)
	if not posters.is_empty():
		var first: Control = posters[0]
		var rest := posters.slice(1)
		var grid := GridContainer.new()
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override(&"h_separation", UITokens.S2)
		grid.add_theme_constant_override(&"v_separation", UITokens.S2)
		if wide:
			var tall := clampf(UILayout.viewport.y * 0.66, 330.0, 700.0)
			var row := UIKit.hbox(UITokens.S3)
			first.custom_minimum_size = Vector2(minf(room * 0.40, tall * 0.86), tall)
			first.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			row.add_child(first)
			grid.columns = clampi(ceili(rest.size() / 2.0), mini(rest.size(), 3), 4)
			var each := (room - first.custom_minimum_size.x - UITokens.S3 - UITokens.S2 * (grid.columns - 1)) / maxf(1.0, grid.columns)
			for p: Control in rest:
				p.custom_minimum_size = Vector2(minf(each, (tall - UITokens.S2) * 0.44), (tall - UITokens.S2) * 0.5)
				p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				grid.add_child(p)
			row.add_child(grid)
			c.add_child(row)
		else:
			first.custom_minimum_size.y = room * 1.02
			c.add_child(first)
			grid.columns = 2
			for p: Control in rest:
				p.custom_minimum_size.y = room * 0.62
				p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				grid.add_child(p)
			c.add_child(grid)
	for s: Control in strips:
		c.add_child(s)


## Um prêmio. A luta e a rivalidade do ano saem com os dois; os outros, com quem ganhou.
static func prize(w: GameWorld, it: Dictionary, year: int, big: bool) -> Control:
	var title := I18n.t(String(it["title"]))
	var f := w.fighter(int(it.get("id", -1)))
	if it.has("a") and (f == null or String(it.get("key", "")) in ["", "luta", "rivalidade"]):
		var fa := w.fighter(int(it["a"]))
		var fb := w.fighter(int(it["b"]))
		if fa != null and fb != null:
			return FightPoster.of_pair(w, fa, fb, title, String(it.get("event", "")), OrgLook.of(AthletePoster.Art.ident_of(w, fa)), not big)
	if f != null:
		return AthletePoster.of_prize(w, f, title, String(it.get("text", "")) if not it.has("a") else String(it.get("event", "")), not big).open(UIManager.push.bind("fighter", {"id": f.id}), "%s: %s" % [title, f.display_name()])
	return PaperStrip.make(String(it.get("name", "")), [title, str(year)], [String(it.get("text", "")), "", ""])
