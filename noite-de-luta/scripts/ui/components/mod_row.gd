class_name ModRow
extends RefCounted
## Peças das telas de Mods: a linha "nome do jogo → nome do pacote" com a imagem, o campo com
## rótulo, a fileira de cores e o aviso do que não foi reconhecido.


static func make(p: Dictionary, part: String, name: String, cb: Callable, info := "", id := -1) -> PanelContainer:
	var row: Dictionary = (p[part] as Dictionary).get(name, {})
	var h := UIKit.hbox(14)
	h.add_child(picture(p, part, name, 60, id))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var title := _plain(String(row.get("nome", name)), "H3")
	v.add_child(title)
	var bits := PackedStringArray()
	if row.has("nome"):
		bits.append(name)
	for key: String in ["apelido", "sigla"]:
		if row.has(key):
			bits.append("\"%s\"" % row[key] if key == "apelido" else String(row[key]))
	if row.has("modelo"):
		bits.append(I18n.t("visual próprio"))
	for kind: String in row.get("oficina", {}):
		bits.append(Workshop.one(kind).to_lower())
	if not (row.get("ficha", {}) as Dictionary).is_empty():
		bits.append(I18n.t("ficha"))
	if info != "" and info != title.text and info not in bits:
		bits.append(info)
	if not bits.is_empty():
		v.add_child(_plain("  ·  ".join(bits), "Meta"))
	h.add_child(v)
	for key: String in ModPacks.COLORS[part]:
		if row.has(key):
			var dot := ColorRect.new()
			dot.color = Color(String(row[key]))
			dot.custom_minimum_size = Vector2(18, 18)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(dot)
	if not row.is_empty() and cb.is_valid():
		h.add_child(UIKit.icon_rect("check", 22, UIColors.GREEN))
	if not cb.is_valid():
		var still := PanelContainer.new()
		still.theme_type_variation = "RowPanel"
		still.add_child(h)
		return still
	var out := UIKit.tap_row(h, cb)
	(out.find_child("Tap", true, false) as Button).accessibility_name = title.text
	return out


## Uma criação da Oficina dentro do pacote: a miniatura, o nome e o tipo.
static func creation(kind: String, row: Dictionary, cb: Callable) -> Control:
	var h := UIKit.hbox(14)
	var tex := Workshop.thumb(kind, row.dados) if Workshop.has_thumb(kind) else null
	h.add_child(_frame(tex, 60) if tex != null else UIKit.icon_tile("palette", 60))
	var v := UIKit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(_plain(row.nome, "H3"))
	v.add_child(UIKit.label(Workshop.one(kind), "Meta"))
	h.add_child(v)
	if cb.is_valid():
		var out := UIKit.tap_row(h, cb)
		(out.find_child("Tap", true, false) as Button).accessibility_name = row.nome
		return out
	var still := PanelContainer.new()
	still.theme_type_variation = "RowPanel"
	still.add_child(h)
	return still


## "2 atletas  ·  1 liga": só o que o pacote tem.
static func counts(p: Dictionary) -> String:
	var bits := PackedStringArray()
	for item: Array in [["atletas", "atleta"], ["academias", "academia"], ["ligas", "liga"]]:
		var n: int = p[item[0]].size()
		if n > 0:
			bits.append(Fmt.plural(n, item[1], item[0]))
	var made := 0
	for rows: Dictionary in (p.get("criacoes", {}) as Dictionary).values():
		made += rows.size()
	if made > 0:
		bits.append(Fmt.plural(made, "criação", "criações"))
	return "  ·  ".join(bits) if not bits.is_empty() else I18n.t("Vazio")


## Nome de pacote não passa por tradução nem pela troca de marcas do jogo.
static func _plain(text: String, style: String) -> Label:
	var l := UIKit.label("", style)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	l.text = text
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


## A imagem do pacote, ou o que o jogo mostra hoje.
static func picture(p: Dictionary, part: String, name: String, px: int, id := -1) -> Control:
	var path := ModPacks.ROOT + String(p.id) + "/" + ModPacks._file_of(part, String((p[part].get(name, {}) as Dictionary).get(ModPacks.IMAGES[part], "")))
	var w := GameManager.world
	if (p[part].get(name, {}) as Dictionary).has(ModPacks.IMAGES[part]):
		var img := RealPhotos.image_from_buffer(FileAccess.get_file_as_bytes(path))
		if img != null:
			img.resize(maxi(1, px * 2 * img.get_width() / maxi(img.get_width(), img.get_height())), maxi(1, px * 2 * img.get_height() / maxi(img.get_width(), img.get_height())), Image.INTERPOLATE_LANCZOS)
			return _frame(ImageTexture.create_from_image(img), px)
	match part:
		"ligas":
			for key: String in MirrorBrands.BRANDS:
				if String(MirrorBrands.BRANDS[key][2]) == name:
					return _frame(MirrorMarks.texture(key), px)
		"academias":
			if w != null and w.teams.has(id):
				var badge := TeamBadge.new()
				badge.custom_minimum_size = Vector2(px, px)
				badge.team = w.team(id)
				return badge
			var t := Team.new()
			t.name = name
			t.short = WorldGenerator.short_of(name)
			var crest := TeamBadge.new()
			crest.custom_minimum_size = Vector2(px, px)
			crest.team = t
			return crest
		"atletas":
			if w != null and w.fighters.has(id):
				return FightKit.portrait(w, w.fighter(id), px)
	return UIKit.icon_tile("user", px)


static func _frame(tex: Texture2D, px: int) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	return r


static func field(box: Container, title: String, text: String, limit: int, hint := "") -> LineEdit:
	var v := UIKit.vbox(4)
	v.add_child(UIKit.label(title, "Muted"))
	var line := LineEdit.new()
	line.text = text
	line.placeholder_text = hint
	line.max_length = limit
	line.select_all_on_focus = true
	line.accessibility_name = I18n.t(title)
	line.custom_minimum_size.y = 64
	v.add_child(line)
	box.add_child(v)
	return line


## Escolha de cor em amostras. `cb` recebe "#rrggbb" ou "" para voltar à cor do jogo.
static func colors(box: Container, title: String, selected: String, cb: Callable) -> void:
	var list: Array = preload("res://scripts/ui/components/logo_studio.gd").COLORS
	box.add_child(UIKit.label(title, "Muted"))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	var group := ButtonGroup.new()
	for hex: String in [""] + list:
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(108 if hex == "" else 48, 48)
		b.button_pressed = hex == "" if selected == "" else (hex != "" and Color(hex).is_equal_approx(Color(selected)))
		if hex == "":
			b.theme_type_variation = "ChipButton"
			b.text = I18n.t("Do jogo")
		else:
			b.accessibility_name = "#" + hex
			for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
				var box_style := StyleBoxFlat.new()
				box_style.bg_color = Color(hex)
				var on := "pressed" in state
				box_style.set_border_width_all(5 if on else 1)
				box_style.border_color = UIColors.RED if on else UIColors.LINE
				b.add_theme_stylebox_override(state, box_style)
		b.pressed.connect(func(): cb.call("" if hex == "" else "#" + hex.to_lower()))
		grid.add_child(b)
	box.add_child(grid)


## O que não foi reconhecido numa planilha, lista ou zip.
static func report(lost: Array) -> void:
	var text := ", ".join(PackedStringArray(lost.slice(0, 12)))
	if lost.size() > 12:
		text += " " + I18n.t("e mais %d") % (lost.size() - 12)
	UIManager.info("Alguns nomes não foram encontrados", text)
