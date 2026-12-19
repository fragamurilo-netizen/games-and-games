extends RefCounted
## Apresentação do ranking semanal. Não reclassifica atletas nem grava o mundo.
## Um zero do motor também pode significar ausência de histórico: distinguimos
## estes casos antes de mostrar a barra de "sem mudança".
static var _mask: Shader


static func state(w: GameWorld, f: Fighter) -> Dictionary:
	var missing := {"kind": "unknown", "amount": 0, "text": "", "hint": "Sem comparação anterior disponível"}
	if f == null or not w.rank_prev.has(f.division):
		return missing
	var now := w.rank_of(f)
	var prev: Array = w.rank_prev[f.division]
	if now < 1 or now > 15 or prev.is_empty():
		return missing
	var previous := prev.find(f.id)
	if previous < 0:
		if Rankings.move(w, f) == Rankings.MOVE_NEW:
			return {"kind": "new", "amount": 0, "text": "NOVO", "hint": "Entrou no ranking"}
		return missing
	var delta := previous + 1 - now
	return {"kind": "up" if delta > 0 else ("down" if delta < 0 else "same"),
		"amount": absi(delta), "text": str(absi(delta)) if delta != 0 else "",
		"hint": ("Subiu %d posições" % delta) if delta > 0 else (("Caiu %d posições" % absi(delta)) if delta < 0 else "Sem mudança desde o ranking anterior")}


static func make(w: GameWorld, f: Fighter, px: int = 20) -> HBoxContainer:
	var data := state(w, f)
	var h := UIKit.hbox(4)
	h.name = "RankingMovement"
	h.set_meta("movement_kind", data.kind)
	h.set_meta("movement_amount", data.amount)
	h.tooltip_text = I18n.t(String(data.hint))
	h.alignment = BoxContainer.ALIGNMENT_END
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if data.kind == "unknown":
		return h
	var col: Color = UIColors.ink(UIColors.GREEN if data.kind == "up" else (UIColors.RED if data.kind == "down" else UIColors.MUTED))
	var path: String = {"up": "subida", "down": "queda", "same": "igual"}.get(data.kind, "")
	if path != "":
		var uri := "res://assets/ui/ranking/%s.png" % path
		if ResourceLoader.exists(uri):
			var icon := TextureRect.new()
			icon.name = "OwnerRankingIcon"
			icon.texture = load(uri)
			icon.custom_minimum_size = Vector2(px, px)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
			# Mantém a silhueta/alpha originais; tinta legível em ambos os temas.
			if _mask == null:
				_mask = Shader.new()
				_mask.code = "shader_type canvas_item; uniform vec4 ink : source_color = vec4(1.0); void fragment(){ COLOR = vec4(ink.rgb, texture(TEXTURE, UV).a * ink.a); }"
			var material := ShaderMaterial.new()
			material.shader = _mask
			material.set_shader_parameter("ink", col)
			icon.material = material
			h.add_child(icon)
		else:
			var fallback := {"up": "▲", "down": "▼", "same": "="}
			h.add_child(UIKit.colored(fallback[data.kind], col, "Small"))
	if String(data.text) != "":
		var l := UIKit.colored(I18n.t(String(data.text)), col, "Caps")
		l.add_theme_font_size_override(&"font_size", px)
		l.add_theme_font_override(&"font", DataTable.tabular_font())
		h.add_child(l)
	return h
