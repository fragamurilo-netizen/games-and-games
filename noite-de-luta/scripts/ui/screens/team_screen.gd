extends BaseScreen
## Equipe: o cartaz da casa e uma linha por atleta, com o que muda a semana dele. Quem luta antes vem primeiro. Com a
## tela deitada e no computador, o cartaz da esquerda é de quem está em foco na lista.

const LOOK := 0.62


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Equipe"
	max_content_width = 1500.0


func refresh() -> void:
	var w := world()
	var c := reset()
	var mine := w.user_fighters()
	screen_subtitle = Fmt.plural(mine.size(), "lutador", "lutadores")
	UIManager.refresh_chrome()
	var hire := UIManager.switch_area.bind("market")
	if mine.is_empty():
		c.add_child(HubKit.idle(I18n.t("Ninguém na equipe")))
		c.add_child(HubKit.tapes([[I18n.t("Ir ao Mercado"), "InkButton", hire]]))
		return
	var best := mine.duplicate()
	best.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.level() > b.level())
	var poster := AthletePoster.of_team(w, w.user_team(), best)
	var tall := UILayout.viewport.y
	poster.custom_minimum_size.y = clampf(tall - 190.0, 300.0, 900.0) if UILayout.side_by_side() else clampf(tall * 0.27, 320.0, 440.0)
	var page := beside(poster, LOOK)
	mine.sort_custom(func(a: Fighter, b: Fighter) -> bool:
		var x := _turn(w, a)
		var y := _turn(w, b)
		return x < y if x != y else a.level() > b.level())
	var list := UIKit.vbox(0)
	page.add_child(list)
	for f: Fighter in mine:
		var state := _week(w, f)
		var row := FightKit.fighter_row(w, f, UIManager.push.bind("fighter", {"id": f.id}), String(state[0]), state[1])
		list.add_child(row)
		var tap: Button = row.find_child("Tap", true, false)
		if look != null:
			look.follow(tap, str(f.id), _spotlight.bind(w, f))
		# Com teclado e controle a tela abre no primeiro da lista.
		if f == mine[0]:
			tap.name = "PCDefault"
	var lines: Array = [ProgrammeLine.make(I18n.t("Mercado"), I18n.t("Buscar reforço"), hire)]
	var gone := Alumni.of_team(w, w.user_team_id).size()
	if gone > 0:
		lines.append(ProgrammeLine.make(I18n.t("Ex-atletas"), str(gone), UIManager.open_sheet.bind(CareerKit.alumni_block.bind(w))))
	page.add_child(HubKit.index(lines))
	TutorialKit.tip(self, "team")


## Quem entra na jaula antes vem antes; depois os livres; no fim quem está fora.
static func _turn(w: GameWorld, f: Fighter) -> int:
	var b := Camp.bout_of(w, f)
	if b != null:
		return maxi(0, b.week - w.week)
	return 2000 if not f.injury.is_empty() or f.suspension > 0 or int(f.dope.get("left", 0)) > 0 else 1000


## A semana dele numa linha, e a cor só quando pede atenção.
static func _week(w: GameWorld, f: Fighter) -> Array:
	var state := HubKit.situation(w, f)
	var words := String(state[0])
	var tint: Color = state[1]
	var b := Camp.bout_of(w, f)
	if b != null and tint != UIColors.RED:
		var left := b.week - w.week
		words = I18n.t("contra %s · %s") % [w.fighter(b.other(f.id)).short_name(), I18n.t("hoje") if left <= 0 else I18n.t("em %d sem.") % left]
		tint = Color(0, 0, 0, 0)
	elif w.offers.any(func(o: Dictionary) -> bool: return int(o["fighter"]) == f.id):
		words = I18n.t("Proposta na mesa")
	elif f.bout_id < 0 and f.injury.is_empty() and f.suspension <= 0 and f.last_fight_week >= 0 and w.week - f.last_fight_week >= Inbox.IDLE_WEEKS:
		words = I18n.t("Sem luta há %d semanas") % (w.week - f.last_fight_week)
	if Morale.tone(f) < 0:
		words += " · " + Morale.label(f).to_lower()
		tint = UIColors.RED if Morale.tone(f) <= -2 or tint == UIColors.RED else UIColors.ORANGE
	elif f.contract.has("fights") and int(f.contract["fights"]) <= 0:
		words += " · " + I18n.t("sem contrato")
		tint = UIColors.ORANGE if tint != UIColors.RED else tint
	return [words, tint]


## O cartaz de quem está em foco e o estado dele.
func _spotlight(w: GameWorld, f: Fighter) -> Control:
	var v := UIKit.vbox(UITokens.S3)
	var p := AthletePoster.of_athlete(w, f)
	p.custom_minimum_size.y = clampf(UILayout.viewport.y - 190.0 - 4.0 * (40 if AppSettings.only_3d() else 46), 260.0, 720.0)
	v.add_child(p.open(UIManager.push.bind("fighter", {"id": f.id}), I18n.t("Ficha")))
	var b := Camp.bout_of(w, f)
	var mood := Morale.tone(f)
	v.add_child(DuelSheet.facts([
		[I18n.t("Próxima luta"), w.fighter(b.other(f.id)).short_name() if b != null else I18n.t("Nenhuma marcada")],
		[I18n.t("Condição"), "%d%%" % roundi(f.condition), UIColors.ORANGE if f.condition < 75.0 else UIColors.TEXT],
		[I18n.t("Moral"), Morale.label(f), UIColors.RED if mood <= -2 else (UIColors.ORANGE if mood < 0 else UIColors.TEXT)],
		[I18n.t("Contrato"), CareerKit.deal_word(w, f)]]))
	return v
