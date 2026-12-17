extends RefCounted
## Cartão de transmissão: a evidência da noite antes das fichas da equipe.
const Report := preload("res://scripts/systems/post_fight_report.gd")
const ReignArt := preload("res://scripts/ui/title_art_kit.gd")
const INK := Color("#141D2A")
const BORDER := Color("#355171")
const SILVER := Color("#DAE9FA")
const LIFT := Color("#76E4AF")
const FALL := Color("#FFA8A3")
const GOLD := Color("#FFDD94")


static func _hero_label(w: GameWorld, fid: int) -> String:
	if fid < 0:
		return "Vago"
	var f := w.fighter(fid)
	return f.display_name() if f != null else "Não identificado"


static func _title(w: GameWorld, b: Bout, c: VBoxContainer) -> void:
	var t := Report.title(w, b)
	if t.is_empty():
		return
	var title := UIKit.hbox(8)
	title.add_child(UIKit.icon_rect("belt", 22, GOLD))
	var name := UIKit.colored(String(t.label), GOLD, "Small", true)
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(name)
	c.add_child(title)
	if bool(t.void):
		c.add_child(UIKit.colored("Resultado revisto · sem conquista ou defesa confirmada", SILVER, "Small", true))
	elif not bool(t.known):
		c.add_child(UIKit.colored("Movimento do cinturão não registrado nesta luta", SILVER, "Small", true))
	else:
		for e: Array in t.events:
			var a := _hero_label(w, int(e[1]))
			var kind := String(e[0])
			if kind in ["won", "defended", "retained", "lost"]:
				c.add_child(ReignArt.band(kind, ReignArt.result_headline(kind, a), "", kind == "lost", kind == "lost"))
		var after := _hero_label(w, int(t.after))
		var history := "Ao fim da luta: " + after
		if int(t.defenses) >= 0:
			history += " · " + Fmt.plural(int(t.defenses), "defesa", "defesas")
		c.add_child(UIKit.colored(history, SILVER, "Small", true))
	if not bool(t.known) or bool(t.void) or int(t.current) != int(t.after) or int(t.current_defenses) != int(t.defenses):
		var now := "Cinturão atual: " + _hero_label(w, int(t.current))
		if int(t.current_defenses) >= 0:
			now += " · " + Fmt.plural(int(t.current_defenses), "defesa", "defesas")
		c.add_child(UIKit.colored(now, SILVER, "Small", true))
	c.add_child(UIKit.separator())


static func build(w: GameWorld, b: Bout) -> PanelContainer:
	var c := UIKit.card("Card", UITokens.S1)
	var box := UIKit.card_panel(c)
	box.name = "PostFightSport"
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = BORDER
	sb.set_border_width_all(1)
	sb.border_width_top = 3
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	box.add_theme_stylebox_override(&"panel", sb)
	_title(w, b, c)
	c.add_child(UIKit.colored("Ranking na luta · antes → depois", SILVER, "H3", true))
	c.add_child(UIKit.colored(Matchmaker.division_name(b.division), SILVER, "Small", true))
	var sides := UIKit.hbox(10)
	for side in 2:
		var f := w.fighter(b.a if side == 0 else b.b)
		if f == null:
			continue
		var row := UIKit.hbox(8)
		row.name = "Atleta%d" % (side + 1)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pip := ColorRect.new()
		pip.color = FightHud.corner_color(side)
		pip.custom_minimum_size.x = 3
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pip)
		var text := UIKit.vbox(3)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nome := UIKit.colored(f.display_name(), SILVER, "H3", true)
		nome.add_theme_font_size_override(&"font_size", 26)
		nome.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		text.add_child(nome)
		var ranks := Report.ranks(b, side)
		if not ranks.is_empty():
			text.add_child(UIKit.colored("%s  →  %s" % [Report.rank_label(ranks[0], f), Report.rank_label(ranks[1], f)], SILVER, "Body", true))
		var move := Report.movement(ranks, Report.voided(b))
		var color := LIFT if move.key in ["up", "entry"] else (FALL if move.key in ["down", "exit"] else (GOLD if move.key == "belt" else SILVER))
		var text_move := String(move.text)
		if move.key == "up":
			text_move = "Subiu " + text_move
		elif move.key == "down":
			text_move = "Caiu " + text_move
		var direction := UIKit.colored(text_move, color, "Small", true)
		direction.add_theme_font_size_override(&"font_size", 25)
		text.add_child(direction)
		row.add_child(text)
		sides.add_child(row)
	c.add_child(sides)
	return box
