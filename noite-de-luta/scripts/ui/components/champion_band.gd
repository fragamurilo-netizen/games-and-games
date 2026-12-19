class_name ChampionBand
extends RefCounted
## Rankings e Cinturões: a arte do dono ocupa só a capa. Os dados reais ficam em
## superfície de leitura, sem se sobrepor ao retrato, também no celular estreito.
const Art := preload("res://scripts/ui/components/cage_raster_backdrop.gd")
const GOLD_ART := "res://assets/ui/profile/ficha-dourado.jpg"


static func make(w: GameWorld, champ: Fighter, kicker: String, open: Callable, note: String = "") -> PanelContainer:
	var card := UIKit.vbox(0)
	body(w, champ, kicker, card, note)
	var band := UIKit.tap_row(card, open)
	band.name = "ChampionBand"
	band.tooltip_text = champ.display_name()
	band.set_meta("champion_id", champ.id)
	var box := StyleBoxFlat.new()
	box.bg_color = UIColors.SURFACE
	box.border_color = UIColors.LINE
	box.border_width_bottom = 1
	band.add_theme_stylebox_override(&"panel", box)
	return band


static func body(w: GameWorld, champ: Fighter, kicker: String, card: VBoxContainer, note: String = "") -> void:
	var stage := Control.new()
	stage.name = "ChampionHero"
	stage.clip_contents = true
	stage.custom_minimum_size = Vector2(0, 224)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var solid := ColorRect.new()
	solid.color = UIColors.INK
	solid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	solid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(solid)
	var raster := Art.layer(GOLD_ART)
	if raster != null:
		raster.name = "OwnerGoldBackground"
		raster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		stage.add_child(raster)
	var bust := FightKit.cutout(w, champ, 230, false, 1.12)
	bust.name = "ChampionPortrait"
	bust.custom_minimum_size = Vector2.ZERO
	bust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bust.anchor_left = 0.51
	bust.anchor_top = 0.10
	bust.offset_bottom = 16
	stage.add_child(bust)
	# Sombra só atrás dos nomes, não uma nova ilustração ou logo.
	var fade := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.025, 0.025, 0.025, 0.85))
	g.set_color(1, Color(0.025, 0.025, 0.025, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	gt.fill_from = Vector2.ZERO
	gt.fill_to = Vector2.RIGHT
	fade.texture = gt
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.anchor_right = 0.70
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(fade)
	var cap := UIKit.colored(kicker.to_upper(), ChampBelt.GOLD_HI, "Caps")
	cap.name = "ChampionStatus"
	cap.add_theme_font_override(&"font", Art.headline())
	cap.add_theme_font_size_override(&"font_size", 17)
	cap.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	cap.offset_left = 16
	cap.offset_right = -16
	cap.offset_top = 12
	UIKit.fit_font(cap, 13)
	stage.add_child(cap)
	var names := UIKit.vbox(0)
	names.name = "ChampionName"
	names.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	names.anchor_right = 0.60
	names.offset_left = 16
	names.offset_right = 0
	names.offset_top = 47
	names.offset_bottom = -16
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var first := champ.last if champ.family_first else champ.first
	var last := champ.first if champ.family_first else champ.last
	for pair: Array in [[first, 32, 18], [last, 66, 24]]:
		var l := UIKit.colored(String(pair[0]).to_upper(), Color.WHITE)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_override(&"font", Art.headline())
		l.add_theme_font_size_override(&"font_size", int(pair[1]))
		l.add_theme_constant_override(&"outline_size", 0)
		l.add_theme_constant_override(&"shadow_outline_size", 0)
		l.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
		names.add_child(UIKit.fit_font(l, int(pair[2])))
	stage.add_child(names)
	card.add_child(stage)
	var details := UIKit.vbox(8)
	details.name = "ChampionFacts"
	var record := UIKit.hbox(10)
	var flag := UIKit.flag(champ.nation, 28)
	flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	record.add_child(flag)
	var rec := UIKit.colored(champ.record_text(), UIColors.TEXT, "H3")
	rec.add_theme_font_override(&"font", DataTable.tabular_font())
	rec.add_theme_font_size_override(&"font_size", 22)
	rec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	record.add_child(rec)
	var defenses := UIKit.colored(Fmt.plural(champ.title_defenses, "defesa", "defesas"), UIColors.MUTED, "Small")
	defenses.name = "ActualDefenses"
	defenses.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	defenses.add_theme_font_size_override(&"font_size", 16)
	record.add_child(defenses)
	details.add_child(record)
	var team := w.team(champ.team_id)
	var team_label := UIKit.colored(team.name if team != null else I18n.t("Sem equipe"), UIColors.MUTED, "Small", true)
	team_label.add_theme_font_size_override(&"font_size", 17)
	details.add_child(team_label)
	var recent := AthleteKit.form(w, champ)
	details.add_child(recent)
	if note != "":
		var upcoming := UIKit.colored(note, UIColors.TEXT, "Small", true)
		upcoming.name = "ActualTitleSchedule"
		upcoming.add_theme_font_size_override(&"font_size", 17)
		details.add_child(upcoming)
	card.add_child(UIKit.margin(details, 16, 16, 12, 14))
