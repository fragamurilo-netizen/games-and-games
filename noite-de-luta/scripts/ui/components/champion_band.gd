class_name ChampionBand
extends RefCounted
## 3.36: a faixa preta do campeão, a mesma nos Rankings e na página de Cinturões. O rosto recortado
## à direita, do peito para cima, com o cinturão no ombro e cortado pela beira de baixo; à esquerda a
## categoria em dourado, o nome em letra de cartaz, a bandeira com o cartel e as defesas, a equipe e
## a forma. `note`: uma linha a mais em dourado embaixo (a próxima defesa, por exemplo).


static func make(w: GameWorld, champ: Fighter, kicker: String, open: Callable, note: String = "") -> PanelContainer:
	var band := UIKit.ink_link(func(card: VBoxContainer): body(w, champ, kicker, card, note), open, UITokens.S1)
	# O busto encosta na beira de baixo da faixa, como a foto recortada do site.
	var bsb := band.get_theme_stylebox(&"panel") as StyleBoxFlat
	if bsb != null:
		bsb.content_margin_bottom = 0
	return band


static func body(w: GameWorld, champ: Fighter, kicker: String, card: VBoxContainer, note: String = "") -> void:
	var px := 236
	var stage := MarginContainer.new()
	stage.custom_minimum_size = Vector2(0, 212)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var art := Control.new()
	art.clip_contents = true
	Ringside.backdrop(art, ChampBelt.GOLD, px)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bust := FightKit.cutout(w, champ, px, false, 1.12)
	bust.anchor_left = 1.0
	bust.anchor_right = 1.0
	bust.anchor_top = 1.0
	bust.anchor_bottom = 1.0
	bust.offset_left = -px + 18
	bust.offset_right = 18
	bust.offset_top = -px + 12
	bust.offset_bottom = 12
	art.add_child(bust)
	# Um degradê do preto da faixa sobre a beira esquerda do busto: o texto nunca briga com o rosto.
	var fade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(UIKit.ink_bg, 1.0))
	g.set_color(1, Color(UIKit.ink_bg, 0.0))
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 64
	gt.height = 8
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.anchor_left = 1.0
	fade.anchor_right = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_left = -px + 6
	fade.offset_right = -px + 70
	art.add_child(fade)
	stage.add_child(art)
	var pad := MarginContainer.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override(&"margin_right", px - 34)
	pad.add_theme_constant_override(&"margin_top", 2)
	pad.add_theme_constant_override(&"margin_bottom", UITokens.S3)
	var v := UIKit.vbox(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UIKit.fit_font(UIKit.kicker(kicker, ChampBelt.GOLD), 15))
	var first := champ.first.get_slice(" ", 0) if not champ.family_first else champ.last
	var fn := UIKit.label(first, "H2")
	fn.uppercase = true
	fn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(UIKit.fit_font(fn, 18))
	var cn := UIKit.label(champ.short_name() if not champ.family_first else champ.first, "Big")
	cn.uppercase = true
	cn.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	v.add_child(UIKit.fit_font(cn, 22))
	var fl := UIKit.hbox(8)
	var fg := UIKit.flag(champ.nation, 30)
	fg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fl.add_child(fg)
	var rec := UIKit.label("%s  ·  %s" % [champ.record_text(), Fmt.plural(champ.title_defenses, "defesa", "defesas")], "Small")
	rec.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl.add_child(rec)
	v.add_child(fl)
	var team := w.team(champ.team_id)
	var tl := UIKit.label(team.name if team != null else I18n.t("Sem equipe"), "Small", true)
	tl.add_theme_color_override(&"font_color", UIColors.MUTED)
	v.add_child(tl)
	v.add_child(AthleteKit.form(w, champ))
	if note != "":
		var nl := UIKit.label(note, "Small", true)
		nl.add_theme_color_override(&"font_color", ChampBelt.GOLD_HI)
		v.add_child(nl)
	pad.add_child(v)
	stage.add_child(pad)
	card.add_child(stage)
