extends BaseScreen
## Painel da equipe. Só o retrato selecionado é montado. A lista usa dados
## dos contratos atuais e preserva a ordenação entre idas à ficha do atleta.

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Art := preload("res://scripts/ui/components/menu_art.gd")
var _order := "nome"
var _choice := -1
var _detail: VBoxContainer
var _rows := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Equipe"
	max_content_width = 1580


func refresh() -> void:
	var c := reset()
	var w := world()
	var athletes := w.user_fighters()
	_rows.clear()
	screen_subtitle = Fmt.plural(athletes.size(), "lutador", "lutadores")
	UIManager.refresh_chrome()
	var top := UIKit.hbox(16)
	top.add_child(Kit.fitted(w.user_team().name.to_upper(), 42))
	top.add_child(Kit.text_button(I18n.t("Vestiário"), UIManager.push.bind("team", {"painel_completo": true}), "users"))
	top.add_child(Kit.button(I18n.t("Buscar reforços"), UIManager.switch_area.bind("market"), "plus", true))
	c.add_child(top)
	if athletes.is_empty():
		var cover := Kit.tile(I18n.t("Contrate seu primeiro lutador"), I18n.t("Abrir o mercado de atletas"), Art.GYM, UIManager.switch_area.bind("market"))
		cover.custom_minimum_size.y = 420
		cover.name = "PCDefault"
		c.add_child(cover)
		return
	athletes.sort_custom(_before)
	var layout := UIKit.hbox(26)
	var roster := UIKit.vbox(5)
	roster.size_flags_horizontal = Kit.WIDE
	roster.size_flags_stretch_ratio = 1.8
	var head := UIKit.hbox(6)
	for col: Array in [["nome", I18n.t("Atleta"), 2.1], ["categoria", I18n.t("Categoria"), 1.4],
			["cartel", I18n.t("Vitórias"), 1.0], ["condicao", I18n.t("Condição"), 1.0], ["moral", I18n.t("Moral"), 0.85]]:
		var key := String(col[0])
		var b := Kit.button(col[1], func():
			_order = key
			refresh(), "", _order == key, 19)
		b.size_flags_horizontal = Kit.WIDE
		b.size_flags_stretch_ratio = float(col[2])
		b.custom_minimum_size.y = 42
		b.clip_text = true
		head.add_child(b)
	roster.add_child(head)
	for f: Fighter in athletes:
		var body := UIKit.hbox(6)
		for stat: Array in [[f.display_name(), 2.1], [Matchmaker.division_short(f.division), 1.4],
				[str(f.record.get("w", 0) if f.is_pro() else f.amateur.get("w", 0)), 1.0],
				["%d%%" % roundi(f.condition), 1.0], [str(roundi(f.morale)), 0.85]]:
			var l := Kit.fitted(String(stat[0]), 23, Kit.WHITE, false)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size_flags_stretch_ratio = float(stat[1])
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			body.add_child(l)
		var b := Kit.button("", _show.bind(w, f))
		b.accessibility_name = f.display_name()
		b.custom_minimum_size.y = 57
		b.focus_entered.connect(_show.bind(w, f))
		body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(body)
		_rows[f.id] = b
		roster.add_child(b)
	layout.add_child(roster)
	_detail = UIKit.vbox(13)
	_detail.size_flags_horizontal = Kit.WIDE
	layout.add_child(_detail)
	c.add_child(layout)
	var chosen: Fighter = w.fighter(_choice) if _rows.has(_choice) else athletes[0]
	_rows[chosen.id].name = "PCDefault"
	_show(w, chosen)
	TutorialKit.tip(self, "team")


func _before(a: Fighter, b: Fighter) -> bool:
	match _order:
		"condicao":
			if a.condition != b.condition:
				return a.condition < b.condition
		"moral":
			if a.morale != b.morale:
				return a.morale < b.morale
		"cartel":
			var aw := int((a.record if a.is_pro() else a.amateur).get("w", 0))
			var bw := int((b.record if b.is_pro() else b.amateur).get("w", 0))
			if aw != bw:
				return aw > bw
		"categoria":
			if a.division != b.division:
				return a.division < b.division
	return a.display_name().naturalnocasecmp_to(b.display_name()) < 0


func _show(w: GameWorld, f: Fighter) -> void:
	if _choice == f.id and _detail.get_child_count() > 0:
		return
	if _rows.has(_choice):
		_rows[_choice].add_theme_stylebox_override(&"normal", Kit.surface(Kit.PANEL))
	_choice = f.id
	var mark := Kit.surface(Color("#36202A"))
	mark.border_width_left = 5
	mark.border_color = Kit.RED
	_rows[_choice].add_theme_stylebox_override(&"normal", mark)
	UIKit.clear(_detail)
	var profile := UIKit.hbox(23)
	profile.add_child(FightKit.portrait(w, f, 225, w.user_team().color1.darkened(0.50)))
	var sheet := UIKit.vbox(0)
	sheet.size_flags_horizontal = Kit.WIDE
	sheet.alignment = BoxContainer.ALIGNMENT_CENTER
	var level := f.level()
	sheet.add_child(Kit.line(I18n.t("NÍVEL GERAL"), 18, Kit.MUTED, false, 1))
	sheet.add_child(Kit.line(str(level), 53, FightKit.level_color(level)))
	sheet.add_child(Kit.strip(Kit.RULE))
	sheet.add_child(UIKit.gap(9))
	sheet.add_child(Kit.fitted(I18n.t("Altura") + "   %d cm" % f.height_cm, 22, Kit.WHITE, false))
	sheet.add_child(Kit.fitted(I18n.t("Alcance") + "   %d cm" % f.reach_cm, 22, Kit.WHITE, false))
	sheet.add_child(Kit.fitted(f.stance_name(), 22, Kit.WHITE, false))
	profile.add_child(sheet)
	_detail.add_child(Kit.panel(profile, Kit.PANEL, 13))
	_detail.add_child(Kit.fitted(f.display_name().to_upper(), 38))
	_detail.add_child(Kit.fitted("%s   /   %s   /   %s" % [DataDB.nation_name(f.nation), Fmt.plural(w.age_of(f), "ano", "anos"), f.record_text() if f.is_pro() else I18n.t("Amador")], 21, Kit.MUTED, false))
	var status := FightKit.status_text(w, f)
	_detail.add_child(Kit.fitted(I18n.t(String(status[0])), 21, status[1], false))
	var actions := UIKit.hbox(8)
	var bio := Kit.button(I18n.t("Ver ficha"), UIManager.push.bind("fighter", {"id": f.id}), "users")
	var train := Kit.button(I18n.t("Treinar"), UIManager.push.bind("fighter", {"id": f.id, "tab": "treino"}), "bolt", true)
	for btn: Button in [bio, train]:
		btn.size_flags_horizontal = Kit.WIDE
		actions.add_child(btn)
	_detail.add_child(actions)
