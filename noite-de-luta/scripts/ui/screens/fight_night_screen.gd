extends BaseScreen
## A noite de lutas em andamento: o cartaz da luta da vez, o card inteiro impresso ao lado, com os resultados, e o que
## falta decidir antes do gongo. Tocar numa luta do card põe ela no cartaz. Abre também as noites guardadas.
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const Duel := preload("res://scripts/systems/distance_duel.gd")
const Night := preload("res://scripts/systems/fight_night.gd")

var _world: GameWorld
var _event: FightEvent
var _pick: Bout
## "0" vermelho, "1" azul, "-1" só assistir, "corner" no córner.
var _side := "0"
var _view := "2d"
var _was_live := false
var _in_archive := false
var _library: Array = []


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Noite de lutas")
	show_nav = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()
	_library = Night.archived()
	_world = Night.restore()
	if _world == null:
		if FileAccess.file_exists(Night.FILE):
			# Preservar o original ilegível para recuperação fora do jogo.
			var original := Night.FILE + ".%d.bak" % int(Time.get_unix_time_from_system())
			DirAccess.rename_absolute(Night.FILE, original)
	else:
		_resume()


## Sem noite guardada, a porta de entrada é a mesa do card.
func _to_builder() -> void:
	if is_inside_tree() and UIManager.current() == self:
		UIManager.replace("card_builder")


func _save() -> void:
	if not Night.save(_world):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))


func _resume() -> void:
	_event = _world.events.values()[0]
	_next()


func _next() -> void:
	for id: int in _event.bouts:
		_pick = _world.bout(id)
		if _pick.status != "feita":
			break


func on_show() -> void:
	if _world == null:
		_to_builder.call_deferred()
		return
	RealWorld.sync(_world)
	if _was_live and _pick.status == "feita":
		_next()
	_was_live = false
	refresh()


func _past() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Noites anteriores"), "Title"))
	for entry: Dictionary in _library:
		v.add_child(ProgrammeLine.say(entry.name, "", func():
			UIManager.close_modal()
			_switch(entry.path)))
	UIManager.show_modal(v, true)


func _switch(path: String) -> void:
	var card := Night.restore(path)
	if card == null:
		UIManager.toast(I18n.t("Não foi possível abrir esta noite."))
		return
	_in_archive = path != Night.FILE
	_world = card
	_resume()
	refresh()
	scroll().scroll_vertical = 0


func _new_card() -> void:
	if not _event.done:
		UIManager.confirm(I18n.t("Montar outra noite?"), I18n.t("Esta noite fica guardada até o novo card começar."), I18n.t("Montar card"), _to_builder)
		return
	if not Night.archive(_world):
		UIManager.toast(I18n.t("Não foi possível arquivar esta noite."))
		return
	# Já está no arquivo: a próxima entrada abre direto na mesa do card.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Night.FILE))
	_to_builder()


func _coach() -> void:
	Board.new().open([_world.fighter(_pick.a), _world.fighter(_pick.b)], _pick.rounds, func(side: int, draft: Dictionary):
		_was_live = true
		UIManager.push("fight", {"exhibition": _world, "night": true, "bout": _pick.id,
			"book": draft, "coach": side, "control": -1, "view": _view}))


func _open() -> void:
	_was_live = _pick.status != "feita"
	if _was_live and _side == "corner" and not _in_archive:
		_coach()
		return
	UIManager.push("fight", {"exhibition": _world, "night": true, "bout": _pick.id,
		"spectator": true, "return_to_card": true, "control": int(_side) if _was_live and _side != "corner" else -1, "view": _view})


## Um mundo temporário. Voltar deixa intacta a noite em andamento.
func _demo() -> void:
	var w := Duel.create()
	var bout: Bout = w.bouts.values()[0]
	UIManager.push("fight", {"exhibition": w, "bout": bout.id, "spectator": true,
		"control": -1, "view": _view, "distance_duel": true})


func _simulate() -> void:
	if _pick.status == "feita":
		return
	var e := Night.engine(_world, _pick)
	Night.settle(_world, _pick, e, e.run_all())
	FightScreen.keep_log(_pick, e)
	_save()
	_next()
	refresh()


## O resto da noite sem assistir, da luta da vez até a principal.
func _simulate_all() -> void:
	while not _event.done:
		var b := _pick
		var e := Night.engine(_world, b)
		Night.settle(_world, b, e, e.run_all())
		FightScreen.keep_log(b, e)
		_next()
		if _pick == b:
			break
	_save()
	refresh()


func _take(b: Bout) -> void:
	_pick = b
	refresh()
	scroll().scroll_vertical = 0


## Antes do gongo, os atributos. Depois, o que cada um fez na luta.
func _compare() -> void:
	var two := [_world.fighter(_pick.a), _world.fighter(_pick.b)]
	if _pick.status != "feita" or not _pick.result.has("stats"):
		Compare.open(two)
		return
	var stats: Array = _pick.result.stats
	var rows := []
	for item: Array in [["sig_land", "Golpes significativos"], ["kd", "Knockdowns"], ["td", "Quedas"], ["sub_att", "Tentativas de finalização"], ["ctrl", "Controle"]]:
		var x := roundi(stats[0].get(item[0], 0))
		var y := roundi(stats[1].get(item[0], 0))
		rows.append([I18n.t(item[1]), Fmt.clock(x) if item[0] == "ctrl" else str(x), Fmt.clock(y) if item[0] == "ctrl" else str(y), x, y])
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 600
	v.add_child(DuelTable.make(two[0].short_name(), two[1].short_name(), rows))
	UIManager.show_modal(v, true)


func refresh() -> void:
	var c := reset()
	if _world == null:
		return
	var tally := Night.totals(_world)
	var done := _pick.status == "feita"
	var a := _world.fighter(_pick.a)
	var b := _world.fighter(_pick.b)
	var poster := ModeKit.poster(_world, _pick, _event, _event.done and HubKit.wide())
	poster.open(_compare)
	var parts: Array = [[HubKit.LOOK, poster]]
	if not done:
		var rows := OptionList.new()
		rows.add(ModeKit.who(a, b, _side, func(key: String):
			_side = key
			_foot(false)))
		rows.add(ModeKit.camera(_view, func(key: String): _view = key))
		parts.append([HubKit.LOOK, rows])
	var bill := CardBill.of_event(_world, _event, null, _take, true)
	if bill != null:
		bill.mark(_pick)
		parts.append([HubKit.ACT, bill])
	if tally.done > 0:
		parts.append([HubKit.ACT, DuelSheet.facts([[I18n.t("Golpes significativos"), Fmt.thousands(tally.sig_land)], [I18n.t("Knockdowns"), str(tally.kd)],
			[I18n.t("Quedas"), str(tally.td)], [I18n.t("Antes do fim"), "%d / %d" % [tally.stops, tally.done]]])])
	parts.append([HubKit.ACT, HubKit.index(_lines(done, tally))])
	HubKit.arrange(c, parts)
	_foot(done)


func _lines(done: bool, tally: Dictionary) -> Array:
	var out: Array = [ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Números da luta") if done else I18n.t("Atributos"), _compare)]
	if not done and not _in_archive:
		out.append(ProgrammeLine.make(I18n.t("Editar confronto"), I18n.t("Atletas e regras"), UIManager.push.bind("fighter_pick", {"night": _world, "bout": _pick.id})))
	if not _event.done and not _in_archive:
		out.append(ProgrammeLine.make(I18n.t("Simular a noite"), I18n.t("Faltam %d") % (_event.slots - int(tally.done)) if _event.slots - int(tally.done) > 1 else I18n.t("Falta 1"), _simulate_all))
	if _in_archive:
		out.append(ProgrammeLine.make(I18n.t("Voltar à noite atual"), "", _switch.bind(Night.FILE)))
	elif not _event.done:
		out.append(ProgrammeLine.make(I18n.t("Nova noite"), I18n.t("Montar outro card"), _new_card))
	if not _library.is_empty():
		out.append(ProgrammeLine.make(I18n.t("Noites anteriores"), str(_library.size()), _past))
	out.append(ProgrammeLine.make(I18n.t("Demonstração"), "Lessa vs Brook", _demo))
	return out


func _foot(done: bool) -> void:
	UIKit.clear(footer())
	if done:
		var next := [[I18n.t("Ver resultado"), "PrimaryButton", _open]]
		if _event.done and not _in_archive:
			next = [[I18n.t("Ver resultado"), "GhostButton", _open], [I18n.t("Nova noite"), "PrimaryButton", _new_card]]
		DuelSheet.answers(footer(), next)
	else:
		DuelSheet.answers(footer(), [[I18n.t("Simular"), "GhostButton", _simulate], [I18n.t("Assistir" if _side == "-1" else "Lutar"), "PrimaryButton", _open]])
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"
