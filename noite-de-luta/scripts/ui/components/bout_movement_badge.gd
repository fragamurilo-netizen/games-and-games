extends RefCounted
## Leitura exclusivamente do resultado persistido. Não usa o ranking atual,
## que pode ter mudado depois desta luta; não altera nenhum snapshot ou save.
const Report := preload("res://scripts/systems/post_fight_report.gd")
static var _mask: Shader


static func ranks(b: Bout, side: int) -> Array:
	if b == null or b.status != "feita" or side not in [0, 1]:
		return []
	# ra/ra2 e rb/rb2 são carimbos semanais; não provam o efeito imediato
	# desta luta. Somente post_fight/career_impact guardam essa comparação.
	return Report.ranks(b, side)


static func state(b: Bout, side: int) -> Dictionary:
	var row := ranks(b, side)
	var m := Report.movement(row, Report.voided(b) if b != null else false)
	var amount := 0
	if m.key in ["up", "down"]:
		amount = absi(int(row[0][0]) - int(row[1][0]))
	var text := String(m.text)
	if m.key == "up": text = "Subiu %d" % amount
	elif m.key == "down": text = "Caiu %d" % amount
	return {"kind":m.key, "amount":amount, "text":text, "ranks":row}


static func make(b: Bout, side: int, px: int = 20, compact: bool = false, on_ink: bool = false) -> HBoxContainer:
	var data := state(b, side)
	var h := UIKit.hbox(5)
	h.name = "BoutMovement"
	h.set_meta(&"movement_kind", data.kind)
	h.set_meta(&"movement_amount", data.amount)
	h.set_meta(&"movement_source", "persisted_bout")
	h.tooltip_text = I18n.t(String(data.text))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not compact else Control.SIZE_SHRINK_CENTER
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var col := (Color("#B4E2BD") if data.kind == "up" else (Color("#F3BDB6") if data.kind == "down" else Color("#F0F0EE"))) if on_ink else UIColors.ink(UIColors.GREEN if data.kind == "up" else (UIColors.RED if data.kind == "down" else UIColors.MUTED))
	var art: String = {"up":"subida", "down":"queda", "same":"igual"}.get(data.kind, "")
	# Sem comparação/ranking não é estabilidade conhecida: não desenha sinal =.
	if data.kind == "same" and not data.ranks.is_empty() and int(data.ranks[0][0]) < 0 and int(data.ranks[1][0]) < 0:
		art = ""
	if art != "":
		var uri := "res://assets/ui/ranking/%s.png" % art
		if ResourceLoader.exists(uri):
			var image := TextureRect.new()
			image.name = "OwnerBoutMovementIcon"
			image.texture = load(uri)
			image.custom_minimum_size = Vector2(px,px)
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			image.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if _mask == null:
				_mask = Shader.new()
				_mask.code = "shader_type canvas_item; uniform vec4 ink : source_color = vec4(1.0); void fragment(){ COLOR = vec4(ink.rgb, texture(TEXTURE, UV).a * ink.a); }"
			var material := ShaderMaterial.new()
			material.shader = _mask
			material.set_shader_parameter("ink", col)
			image.material = material
			h.add_child(image)
		else:
			h.add_child(UIKit.colored({"up":"▲","down":"▼","same":"="}[data.kind], col, "Caps"))
	var caption := String(data.text)
	if compact:
		caption = str(data.amount) if data.kind in ["up","down"] else {"same":"", "entry":"NOVO", "exit":"SAIU", "belt":"TÍTULO", "unknown":"", "void":""}.get(data.kind, "")
		if art == "" and data.kind == "same": caption = ""
	if caption != "":
		var l := UIKit.colored(I18n.t(caption), col, "Small", not compact)
		l.name = "MovementCaption"
		l.add_theme_font_size_override(&"font_size", px)
		if compact: l.add_theme_font_override(&"font", DataTable.tabular_font())
		else: l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
	return h
