extends BaseScreen
## Eventos da liga (presidente). O cartaz da próxima noite manda na tela e as outras viram uma parede de cartazes, cada
## um com as vagas e a previsão no pé. Com a tela deitada e no computador o cartaz grande fica parado à esquerda e mostra
## a noite em foco.

const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")
const GAP := 12
var _view := "next"
var _series := "all"


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Eventos"
	max_content_width = 1700.0


func refresh() -> void:
	var w := world()
	if w == null:
		return
	screen_subtitle = w.league_name()
	UIManager.refresh_chrome()
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	sections([["next", "Próximas"], ["past", "Anteriores"]], _view, func(key: String): _show(key, _series))
	var nights := _nights(w)
	var page := beside(_bill(w, nights[0]) if not nights.is_empty() else null, 0.92)
	if nights.is_empty():
		page.add_child(HubKit.idle(I18n.t("Nenhuma noite marcada") if _view == "next" else I18n.t("Nenhuma noite fechada"), "noite"))
	var rules := _rules(w)
	if rules != null:
		page.add_child(rules)
	# Em pé, a primeira noite já está no cartaz grande.
	_wall(w, page, nights if look != null else nights.slice(1))
	TutorialKit.tip(self, "events")


func _show(view: String, series: String) -> void:
	_view = view
	_series = series
	set_meta(&"scroll_y", 0)
	scroll_to_top()
	refresh()


func _nights(w: GameWorld) -> Array:
	var list := Org.upcoming_events(w) if _view == "next" else Org.past_events(w)
	if w.plays_ufc() and _series != "all":
		list = list.filter(func(e: FightEvent) -> bool: return e.ppv == (_series == "numbered"))
	return list


## O que se escolhe na agenda inteira: a série e quem completa os cards.
func _rules(w: GameWorld) -> Control:
	var v := OptionList.new()
	if w.plays_ufc():
		v.add(OptionRow.pick(I18n.t("Mostrar"), [["all", I18n.t("Todos")], ["numbered", I18n.t("Numerados")], ["fn", "Nightfall" if MirrorWorld.is_mirror(w) else "Fight Night"]], _series,
			func(key: String): _show(_view, key)))
	if _view == "next":
		v.add(OptionRow.pick(I18n.t("Quem completa o card"), [[false, I18n.t("Eu")], [true, I18n.t("Matchmaker")]], w.delegate_cards, func(on: bool):
			w.delegate_cards = on
			GameManager.save_now()))
	if v.get_child_count() == 0:
		v.free()
		return null
	return v


static func headliner(w: GameWorld, ev: FightEvent) -> Bout:
	for b: Bout in Org.event_bouts(w, ev):
		if b.main_event and w.fighter(b.a) != null and w.fighter(b.b) != null:
			return b
	return null


static func _money(w: GameWorld, ev: FightEvent) -> float:
	return float(ev.report.get("profit", 0.0)) if ev.closed else float(Org.projection(w, ev).profit)


## A noite em foco: o cartaz, quantas lutas faltam, o interesse e a conta.
func _bill(w: GameWorld, ev: FightEvent) -> Control:
	var v := UIKit.vbox(10)
	var go := UIManager.push.bind("org_event", {"id": ev.id})
	var poster := HubKit.poster(w, headliner(w, ev), ev, go)
	v.add_child(poster)
	var n := Org.event_bouts(w, ev).size()
	var heat := float(ev.report.get("draw", 0.0)) if ev.closed else Hype.event_value(w, ev)
	var money := _money(w, ev)
	v.add_child(DuelSheet.facts([
		[SeasonKit.cap(I18n.t(w.weeks_from_now(ev.week))), Fmt.plural(n, "luta", "lutas") if ev.closed or n >= ev.slots else I18n.t("%d de %d lutas") % [n, ev.slots], UIColors.TEXT if ev.closed or n >= ev.slots else UIColors.ORANGE],
		[I18n.t("Interesse do público"), "%d · %s" % [roundi(heat), I18n.t(Hype.label(heat))] if n > 0 and heat > 0.0 else ""],
		[I18n.t("Lucro") if ev.closed else I18n.t("Previsão"), Fmt.money(money), UIColors.GREEN if money >= 0.0 else UIColors.RED]]))
	if UILayout.side_by_side():
		# Sem rodapé, a coluna vai até o pé da janela.
		poster.custom_minimum_size.y = clampf(HubKit.free_height(true) - (70.0 if AppSettings.only_3d() else 120.0), 220.0, 720.0)
	elif ev.closed:
		v.add_child(HubKit.tapes([[I18n.t("Ver resultados"), "InkButton", go]]))
	else:
		v.add_child(HubKit.tapes([[I18n.t("Abrir card"), "InkButton", go], [I18n.t("Sede e ingressos"), "GhostButton", UIManager.push.bind("venue", {"id": ev.id})]]))
	return v


## Os cartazes chegam conforme a rolagem: a conta de cada noite e os retratos de temporadas antigas têm custo.
func _wall(w: GameWorld, page: VBoxContainer, nights: Array) -> void:
	if nights.is_empty():
		return
	var room := content_width()
	var grid := GridContainer.new()
	grid.columns = clampi(roundi(room / (290.0 if AppSettings.only_3d() else 225.0)), 2, 5)
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	var each := floorf((room - GAP * (grid.columns - 1)) / grid.columns)
	var list := Progressive.new()
	page.add_child(list)
	list.start(scroll(), grid, nights.size(), func(rows: Container, i: int): rows.add_child(_small(w, nights[i], each)), int(get_meta(&"scroll_y", 0)))


func _small(w: GameWorld, ev: FightEvent, each: float) -> Control:
	var v := UIKit.vbox(0)
	v.set_meta(&"event_id", ev.id)
	var p := FightPoster.of_bout(w, headliner(w, ev), ev, true).open(UIManager.push.bind("org_event", {"id": ev.id}))
	p.custom_minimum_size = Vector2(each, roundf(each * 1.28))
	v.add_child(p)
	var n := Org.event_bouts(w, ev).size()
	var money := _money(w, ev)
	var low := UIKit.hbox(6)
	var slots := UIKit.colored("%d/%d" % [n, ev.slots] if not ev.closed else Fmt.plural(n, "luta", "lutas"), UIColors.MUTED if ev.closed or n >= ev.slots else UIColors.ORANGE, "Small")
	slots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots.clip_text = true
	low.add_child(slots)
	low.add_child(UIKit.colored(Fmt.money(money), UIColors.GREEN if money >= 0.0 else UIColors.RED, "Small"))
	v.add_child(low)
	if look != null:
		look.follow(p.find_child("Tap", true, false) as BaseButton, str(ev.id), _bill.bind(w, ev))
	return v
