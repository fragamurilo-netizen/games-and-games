extends BaseScreen
## Eventos da organização: as próximas noites (para montar o card) e as que já aconteceram (com
## as contas). Aqui fica a escolha de deixar o matchmaker completar as vagas sozinho.

var _view := "next"
var _series := "all"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Eventos"


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_child(UIKit.tabs([["next", "Próximas"], ["past", "Anteriores"]], _view, func(k: String):
		_view = k
		refresh()))
	var events := Org.upcoming_events(w) if _view == "next" else Org.past_events(w)
	if w.plays_ufc():
		c.add_child(UIKit.segment([["all", "Todos"], ["numbered", "Numerados"], ["fn", "Nightfall" if MirrorWorld.is_mirror(w) else "Fight Night"]], _series, func(k: String):
			_series = k
			refresh()))
		if _series != "all":
			events = events.filter(func(e: FightEvent) -> bool: return e.ppv == (_series == "numbered"))
	if _view == "next":
		var del := CheckButton.new()
		del.text = "Matchmaker completa as vagas"
		del.button_pressed = w.delegate_cards
		del.custom_minimum_size.y = UITokens.H_BUTTON
		del.toggled.connect(func(on: bool):
			w.delegate_cards = on
			GameManager.save_now())
		del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		# 3.42: a regra sai do meio da tela e fica no "?" ao lado da chave.
		var row := UIKit.hbox(UITokens.S1)
		row.add_child(del)
		row.add_child(UIKit.help("Matchmaker completa as vagas", "O matchmaker fecha o que faltar %d semanas antes da noite. Cinturão e luta principal são seus." % Org.DELEGATE_WEEKS))
		c.add_child(row)
	if events.is_empty():
		c.add_child(UIKit.state_block("empty", "Nenhuma noite marcada" if _view == "next" else "Nenhuma noite fechada ainda"))
	var start := c.get_child_count()
	for ev: FightEvent in events:
		var id := ev.id
		c.add_child(OrgKit.event_card(w, ev, func(): UIManager.push("org_event", {"id": id})))
	columnize(c, start, 2)
	TutorialKit.tip(self, "events")
