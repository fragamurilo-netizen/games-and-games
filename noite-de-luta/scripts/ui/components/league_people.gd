extends RefCounted
## Quem luta numa liga: uma lista só, com o campeão e a fila na frente e a estrela de seguir na própria linha. Com a tela
## larga, o cartaz de quem está em foco fica parado ao lado.

const LeagueFile := preload("res://scripts/ui/components/league_file.gd")
const Belts := preload("res://scripts/ui/components/league_belts.gd")
const Watch := preload("res://scripts/systems/competition_watch.gd")
const Progressive := preload("res://scripts/ui/components/progressive_roster.gd")

## A busca percorre o mundo inteiro; trocar de filtro não pode pagar por ela de novo.
static var _kept: Array = ["", {}]


static func _pool(lg: LeagueFile) -> Dictionary:
	var key := "%d|%d|%d|%s" % [lg.w.get_instance_id(), lg.w.week, GameManager.rev, lg.route]
	if String(_kept[0]) != key:
		_kept = [key, Watch.pool(lg.w, lg.route, lg.ident)]
	return _kept[1]


static func build(s: BaseScreen, lg: LeagueFile, state: Dictionary, again: Callable) -> void:
	var w := lg.w
	var pool := _pool(lg)
	var divs := DataDB.divisions().map(func(d: Dictionary) -> String: return String(d.id)).filter(func(div: String) -> bool: return pool.divisions.has(div))
	if String(state.div) not in divs:
		state.div = ""
	var list := _order(lg, pool.list, String(state.div)).filter(_fits.bind(lg, String(state.div), String(state.show)))
	var page := s.beside(look(w, list[0], lg.champion(list[0].division)) if UILayout.side_by_side() and not list.is_empty() else null, 0.78)
	var host := UIKit.vbox(UITokens.S3)
	host.name = "Radar"
	page.add_child(host)
	host.add_child(_filters(lg, divs, state, again))
	if list.is_empty():
		host.add_child(HubKit.idle(I18n.t("Ninguém por aqui"), "academia"))
		return
	var rows := Progressive.new()
	host.add_child(PaperSheet.of(rows))
	var champs := {}
	for div: String in lg.divisions():
		var champ := lg.champion(div)
		if champ != null:
			champs[champ.id] = true
	var ranked := String(state.div) != "" and String(state.show) == ""
	rows.start(s.scroll(), UIKit.vbox(0), list.size(), func(into: Container, i: int):
		var f: Fighter = list[i]
		var r := Belts._person(lg, f)
		if champs.has(f.id):
			r.lead = "C"
		elif ranked:
			r.lead = str(i + 1 - int(champs.has((list[0] as Fighter).id)))
		if String(state.div) == "" and not r.loud and not r.under.begins_with(I18n.t("Luta com")):
			r.under = Matchmaker.division_short(f.division)
		r.star(Watch.marked(w, f), func() -> bool:
			var on := Watch.follow(w, f)
			GameManager.save_now()
			return on)
		into.add_child(r)
		if s.look != null:
			s.look.follow(r, str(f.id), look.bind(w, f, lg.champion(f.division))), int(s.get_meta(&"scroll_y", 0)))


static func _filters(lg: LeagueFile, divs: Array, state: Dictionary, again: Callable) -> Control:
	var v := OptionList.new()
	var items: Array = [["", I18n.t("Todas")]]
	for div: String in divs:
		items.append([div, Matchmaker.division_short(div)])
	v.add(OptionRow.pick(I18n.t("Categoria"), items, String(state.div), func(div: String):
		state.div = div
		again.call()))
	var deal := I18n.t("Livres para escalar") if lg.w.is_president() and not lg.w.plays_ufc() else I18n.t("Livres para negociar")
	v.add(OptionRow.pick(I18n.t("Mostrar"), [["", I18n.t("Todos")], ["young", I18n.t("Até 25 anos")], ["offer", deal], ["pins", I18n.t("Quem eu sigo")]], String(state.show), func(show: String):
		state.show = show
		again.call()))
	return v


static func _fits(f: Fighter, lg: LeagueFile, div: String, show: String) -> bool:
	if (div != "" and f.division != div) or (f.retired and show != "pins"):
		return false
	match show:
		"young":
			return lg.w.age_of(f) <= 25
		"offer":
			return Watch.available(lg.w, f)
		"pins":
			return Watch.marked(lg.w, f)
	return true


## O campeão, a fila e o resto por fase. Sem categoria escolhida, todos os campeões abrem a lista.
static func _order(lg: LeagueFile, list: Array, div: String) -> Array:
	var first: Array = []
	for d: String in (lg.divisions() if div == "" else [div]):
		var champ := lg.champion(d)
		if champ != null:
			first.append(champ)
		if div != "":
			first.append_array(lg.queue(div))
	if div == "":
		first.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.popularity > b.popularity)
	var out: Array = []
	var seen := {}
	for f: Fighter in first + list:
		if not seen.has(f.id):
			seen[f.id] = true
			out.append(f)
	return out


## Quem está em foco: o cartaz, a próxima luta e a comparação com o dono do cinturão.
static func look(w: GameWorld, f: Fighter, champ: Fighter) -> Control:
	var v := UIKit.vbox(10)
	var p := AthletePoster.of_athlete(w, f).open(UIManager.push.bind("fighter", {"id": f.id}), f.display_name())
	p.custom_minimum_size.y = clampf(LeagueMast.free_height() - 120.0, 220.0, 660.0)
	v.add_child(p)
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada":
		v.add_child(DuelSheet.facts([[I18n.t("Próxima luta"), "%s, %s" % [w.fighter(b.other(f.id)).short_name(), GameWorld.fight_date_text(b.week, false)]]]))
	if champ != null and champ != f:
		v.add_child(ProgrammeLine.make(I18n.t("Comparar com a campeã") if champ.is_female() else I18n.t("Comparar com o campeão"), champ.short_name(), DuelSheet.compare.bind(w, f, champ)))
	return v
