extends "res://scripts/ui/screens/org_events_screen.gd"
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Browser := preload("res://scripts/ui/pc/browser.gd")
var _chosen := 0


func refresh() -> void:
	var w := world()
	var c := reset()
	var next := _view == "next"
	var events := Org.upcoming_events(w) if next else Org.past_events(w)
	var bar := UIKit.hbox(16)
	bar.add_child(Kit.button(I18n.t("Próximas"), _change.bind("next"), "", next))
	bar.add_child(Kit.button(I18n.t("Anteriores"), _change.bind("past"), "", not next))
	if w.plays_ufc():
		var series := "Nightfall" if MirrorWorld.is_mirror(w) else "Fight Night"
		var group := UIKit.segment([["all", I18n.t("Todos")], ["numbered", I18n.t("Numerados")], ["fn", series]], _series, func(k: String):
			_series = k
			_jump(0))
		group.size_flags_horizontal = Kit.WIDE
		bar.add_child(group)
		if _series != "all":
			events = events.filter(func(e: FightEvent): return e.ppv == (_series == "numbered"))
	bar.add_child(UIKit.spacer())
	if next:
		var fill := CheckButton.new()
		fill.text = I18n.t("Completar vagas")
		fill.button_pressed = w.delegate_cards
		fill.toggled.connect(func(on: bool):
			w.delegate_cards = on
			GameManager.save_now())
		bar.add_child(fill)
		bar.add_child(UIKit.help(I18n.t("Matchmaker completa as vagas"), I18n.t("O matchmaker fecha o que faltar %d semanas antes da noite. Cinturão e luta principal são seus.") % Org.DELEGATE_WEEKS))
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	c.add_child(bar)
	if events.is_empty():
		c.add_child(Kit.line(I18n.t("Nenhuma noite marcada") if next else I18n.t("Nenhuma noite fechada ainda"), 28))
		return
	var board := Browser.new()
	c.add_child(board)
	board.setup(events, _chosen, func(e: FightEvent):
		return [RealOrgs.title_of(w, e, false).to_upper(), "%s     /     %s" % [GameWorld.fight_date_text(e.week), e.city]],
		func(target: VBoxContainer, index: int):
			_chosen = index
			var ev: FightEvent = events[index]
			var open := UIManager.push.bind("org_event", {"id": ev.id})
			target.add_child(OrgKit.event_card(w, ev, open))
			target.add_child(Kit.button(I18n.t("Montar card") if next else I18n.t("Ver resultados"), open, "forward", true)),
		_jump)
	TutorialKit.tip(self, "events")


func _change(key: String) -> void:
	_view = key
	_jump(0)


func _jump(index: int) -> void:
	_chosen = index
	refresh()
	scroll_to_top()
