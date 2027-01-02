extends BaseScreen
## Assistir: três lutas prontas, sem carreira e sem escolher atleta. O cartaz da luta, quem o jogador comanda e o gongo.
## Daqui também se abrem as técnicas, golpe por golpe.
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const TV := preload("res://scripts/ui/components/menu_tv.gd")

var _show := 0
var _side := "-1"
var _view := "2d"
## Os mundos das três lutas, montados quando o cartaz delas aparece.
var _worlds := {}


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Assistir")
	show_nav = false
	max_content_width = 1700.0
	_show = clampi(int(p.get("show", 0)), 0, TV.SHOWS.size() - 1)
	_view = ModeKit.view_now()


func _world(i: int) -> GameWorld:
	if not _worlds.has(i):
		_worlds[i] = TV.fighters(i)
	return _worlds[i]


func _pair(i: int) -> Array:
	var b: Bout = _world(i).bouts.values()[0]
	return [_world(i).fighter(b.a), _world(i).fighter(b.b)]


func refresh() -> void:
	var c := reset()
	var w := _world(_show)
	var b: Bout = w.bouts.values()[0]
	var two := _pair(_show)
	var poster := ModeKit.poster(w, b, w.event(b.event_id), HubKit.wide())
	poster.open(Compare.open.bind(two))
	var rows := OptionList.new()
	rows.add(OptionRow.pick(I18n.t("Luta"), range(TV.SHOWS.size()).map(func(i: int) -> Array:
		return [i, "%s vs %s" % [_pair(i)[0].short_name(), _pair(i)[1].short_name()]]), _show, func(i: int):
			_show = i
			refresh()))
	rows.add(ModeKit.who(two[0], two[1], _side, func(key: String):
		_side = key
		_foot()))
	rows.add(ModeKit.camera(_view, func(key: String): _view = key))
	HubKit.arrange(c, [[HubKit.LOOK, poster], [HubKit.ACT, rows], [HubKit.ACT, ModeKit.compare(two[0], two[1])],
		[HubKit.ACT, HubKit.index([ProgrammeLine.make(I18n.t("Técnicas"), I18n.t("Golpe por golpe"), func(): UIManager.push("tecnicas", {"show": _show}))])]])
	_foot()


func _foot() -> void:
	UIKit.clear(footer())
	DuelSheet.answers(footer(), [[I18n.t("Assistir") if _side == "-1" else I18n.t("Lutar"), "PrimaryButton", _open]])
	(footer().find_children("*", "Button", true, false)[-1] as Button).name = "PCDefault"


func _open() -> void:
	if _side != "corner":
		TV.play(_show, int(_side), _view)
		return
	var w := TV.fighters(_show)
	var b: Bout = w.bouts.values()[0]
	Board.new().open([w.fighter(b.a), w.fighter(b.b)], b.rounds, func(side: int, draft: Dictionary):
		UIManager.push("fight", {"exhibition": w, "bout": b.id, "coach": side, "book": draft,
			"control": -1, "view": _view, "distance_duel": _show == 0, "city": TV.SHOWS[_show][1]}))
