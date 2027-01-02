extends BaseScreen
## Resultados: o que cada noite da semana deixou. Primeiro as lutas da casa; depois a maior noite inteira, com o card
## impresso no pé do cartaz; as outras viram cartazes de parede com quem venceu a luta principal.

const Circuit := preload("res://scripts/systems/circuit.gd")
const WEEKS := 8
const GAP := 12

var _wk := -1


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Resultados"
	max_content_width = 1500


func refresh() -> void:
	var w := world()
	if w == null:
		return
	if _wk < 0:
		# No sábado, depois da noite, já é a semana atual.
		_wk = w.week - (0 if not _nights(w, w.week).is_empty() else 1)
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S4)
	var items: Array = []
	for i in WEEKS:
		items.append([str(w.week - i), I18n.t("Esta semana") if i == 0 else DashKit.short_date(w.week - i)])
	sections(items, str(_wk), func(k: String):
		_wk = int(k)
		set_meta(&"scroll_y", 0)
		refresh())
	var nights := _nights(w, _wk)
	if nights.is_empty():
		c.add_child(HubKit.idle(I18n.t("As lutas são no sábado") if _wk == w.week else I18n.t("Sem lutas nessa semana"), "noite"))
		return
	var ev: FightEvent = nights[0][0]
	var main: Bout = nights[0][1]
	var wide := HubKit.wide()
	var poster := HubKit.sized(FightPoster.of_bout(w, main, ev), wide).open(BoutSheet.open.bind(w, ev, main))
	var bill := CardBill.of_event(w, ev, main, func(b: Bout): BoutSheet.open(w, ev, b), wide)
	var parts: Array = [[HubKit.ACT, _house(w, nights)]]
	if wide or bill == null:
		parts.append([HubKit.LOOK, poster])
		parts.append([HubKit.ACT, bill])
	else:
		poster.cut_low()
		var sheet := UIKit.vbox(0)
		sheet.add_child(poster)
		sheet.add_child(bill)
		parts.append([HubKit.LOOK, sheet])
	parts.append([HubKit.LOOK, HubKit.index([
		ProgrammeLine.make("CagePulse TV", I18n.t("Melhores momentos"), UIManager.push.bind("highlights")),
		ProgrammeLine.make(RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), I18n.t("Ver a noite"), UIManager.push.bind("event", {"id": ev.id}))])])
	HubKit.arrange(c, parts)
	_others(w, nights.slice(1), c)


## As noites da semana que já têm resultado, da maior para a menor, cada uma com a luta que assina o cartaz.
static func _nights(w: GameWorld, wk: int) -> Array:
	var out: Array = []
	for ev: FightEvent in Calendar.events_in_week(w, wk):
		var main: Bout = null
		for b: Bout in Card.bouts(w, ev):
			if b.status == "feita" and w.fighter(b.a) != null and w.fighter(b.b) != null and (main == null or not main.main_event):
				main = b
		if main != null:
			out.append([ev, main])
	return out


## Quem é da casa e lutou na semana.
func _house(w: GameWorld, nights: Array) -> Control:
	var v := UIKit.vbox(UITokens.S2)
	for night: Array in nights:
		var ev: FightEvent = night[0]
		for b: Bout in Org.event_bouts(w, ev):
			if b.status != "feita" or not (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))):
				continue
			var ticket := FightTicket.of_bout(w, b, Circuit.result_line(w, b).replace("  ·  ", ": "))
			if ticket != null:
				v.add_child(ticket.open(BoutSheet.open.bind(w, ev, b)))
	if v.get_child_count() == 0:
		v.free()
		return null
	return v


func _others(w: GameWorld, nights: Array, c: VBoxContainer) -> void:
	if nights.is_empty():
		return
	c.add_child(UIKit.section_header("Outras noites"))
	var grid := GridContainer.new()
	grid.columns = clampi(roundi(content_width() / 250.0), 2, 6)
	grid.add_theme_constant_override(&"h_separation", GAP)
	grid.add_theme_constant_override(&"v_separation", GAP)
	c.add_child(grid)
	var each := floorf((content_width() - GAP * (grid.columns - 1)) / grid.columns)
	var first := nights.size() if int(get_meta(&"scroll_y", 0)) > 200 else grid.columns
	UIKit.fill_rows(grid, nights.size(), func(i: int) -> Control:
		var ev: FightEvent = nights[i][0]
		var p := FightPoster.of_bout(w, nights[i][1], ev, true).open(UIManager.push.bind("event", {"id": ev.id}))
		p.custom_minimum_size = Vector2(each, roundf(each * 1.3))
		p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return p, first, grid.columns)
