extends BaseScreen
## Duelo de estilos: duas escolas no mesmo cartaz, com dois atletas feitos na hora. Trocar a escola troca o corpo. A luta
## recebe uma cópia dos dois a cada vez.
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Exhibition := preload("res://scripts/systems/fight_night.gd")
const Model := preload("res://scripts/systems/athlete_preset.gd")
const Presets := preload("res://scripts/ui/components/athlete_preset_sheet.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const Sparring := preload("res://scripts/ui/screens/sparring_screen.gd")
const CLASSICS := [["boxe", "wrestling"], ["muay_thai", "bjj"], ["karate", "kickboxing"], ["wrestling", "bjj"], ["judo", "sambo"], ["boxe", "muay_thai"]]

var _pool := GameWorld.new()
var _pair: Array[Fighter] = []
var _division := "M70"
var _rounds := 3
## "0" vermelho, "1" azul, "-1" só assiste, "corner" manda do córner.
var _side := "0"
var _ring := false
var _view := "2d"
var _elbow_profile := ""
var _poster: MatchPoster


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = I18n.t("Duelo de estilos")
	show_nav = false
	max_content_width = 1700.0
	_view = ModeKit.view_now()
	_pool.rng.randomize()
	_pair = [_make("muay_thai"), _make("wrestling")]


func on_show() -> void:
	# O regulamento é o da arena do cartaz, sem o das casas reais que a seleção de lutador carrega.
	RealWorld.sync(_pool)
	refresh()


func _make(school: String) -> Fighter:
	var f := FighterGenerator.make(_pool, _division, 76.0, _pool.rng.randi_range(23, 32), false, "", school)
	_pool.fighters[f.id] = f
	return f


func _change_division(key: String) -> void:
	if key == _division:
		return
	_division = key
	_pool.fighters.clear()
	for i in 2:
		_pair[i] = _make(_pair[i].base)
	refresh()


func _choose(i: int, key: String) -> void:
	_pool.fighters.erase(_pair[i].id)
	_pair[i] = _make(key)
	_print()


func _duel(a: String, b: String) -> void:
	_pool.fighters.clear()
	_pair = [_make(a), _make(b)]
	refresh()


func _shuffle() -> void:
	var keys := Styles.bases().keys()
	var a: String = keys[_pool.rng.randi_range(0, keys.size() - 1)]
	keys.erase(a)
	_duel(a, keys[_pool.rng.randi_range(0, keys.size() - 1)])


# --- A tela -------------------------------------------------------------------------------------

func refresh() -> void:
	var c := reset()
	var wide := HubKit.wide()
	_poster = MatchPoster.table()
	_poster.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_poster.custom_minimum_size.y = clampf(UILayout.viewport.y * (0.72 if wide else 0.50), 320.0, 860.0)
	_poster.touched.connect(_select)
	var schools := Styles.bases().keys().map(func(key: String) -> Array: return [key, Styles.name(key)])
	var rows := OptionList.new()
	for i in 2:
		rows.add(OptionRow.pick(I18n.t("Vermelho" if i == 0 else "Azul"), schools, _pair[i].base, _choose.bind(i)))
	rows.add(OptionRow.go(I18n.t("Peso"), func(): PickSheet.divisions("", _division, _change_division), "", Matchmaker.division_short(_division)))
	rows.add(ModeKit.rounds(_rounds, func(n: int):
		_rounds = n
		_print()))
	rows.add(OptionRow.pick(I18n.t("Arena"), [[false, I18n.t("Grade")], [true, I18n.t("Ringue")]], _ring, func(on: bool):
		_ring = on
		_print(), I18n.t("Na grade os juízes dão pontos por round. No ringue, pela luta inteira.")))
	var elbows := [["", I18n.t("Regra da arena")]]
	for key: String in Promotions.ELBOW_PROFILES:
		elbows.append([key, I18n.t(String(Promotions.ELBOW_PROFILES[key].name))])
	rows.add(OptionRow.pick(I18n.t("Cotoveladas"), elbows, _elbow_profile, func(key: String): _elbow_profile = key))
	rows.add(OptionRow.pick(I18n.t("Você"), [["0", I18n.t("Vermelho")], ["1", I18n.t("Azul")], ["-1", I18n.t("Só assistir")], ["corner", I18n.t("No córner")]], _side, func(key: String):
		_side = key
		_print()))
	rows.add(ModeKit.camera(_view, func(key: String): _view = key))
	rows.add(GameOptions.rival_level())
	HubKit.arrange(c, [[HubKit.LOOK, _poster], [HubKit.ACT, rows], [HubKit.ACT, HubKit.index([
		ProgrammeLine.make(I18n.t("Sparring"), I18n.t("Treinar com o outro"), _spar),
		ProgrammeLine.make(I18n.t("Duelos clássicos"), str(CLASSICS.size()), _styles),
		ProgrammeLine.make(I18n.t("Comparar"), I18n.t("Atributos"), comparison),
		ProgrammeLine.make(I18n.t("Lutador vermelho"), I18n.t("Editar"), _select.bind(0)),
		ProgrammeLine.make(I18n.t("Lutador azul"), I18n.t("Editar"), _select.bind(1))])]])
	_print()


## Reimprime o cartaz e a tecla de começar, sem refazer a tela.
func _print() -> void:
	if not is_instance_valid(_poster):
		return
	var w := Exhibition.create(1 if _ring else 0, 1, 1)
	var ev: FightEvent = w.events.values()[0]
	_poster.titles = _pair.map(func(f: Fighter) -> String: return Styles.short(f.base))
	_poster.mine = _side.to_int() if _side in ["0", "1"] else -1
	for i in 2:
		_poster.seat(i, _pool, _pair[i])
	_poster.set_night(OrgLook.of_event(w, ev), I18n.t("Duelo de estilos"), I18n.t(ev.city), "", "%s · %s" % [Matchmaker.division_short(_division), I18n.t("%d rounds") % _rounds if _rounds > 1 else I18n.t("1 round")])
	UIKit.clear(footer())
	DuelSheet.answers(footer(), [[I18n.t({"corner": "Ir para o córner", "-1": "Assistir"}.get(_side, "Lutar")), "PrimaryButton", _start]])
	(footer().find_children("*", "Button", true, false)[0] as Button).name = "PCDefault"


func _styles() -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Duelos clássicos"), "Title", true))
	for two: Array in CLASSICS:
		v.add_child(ProgrammeLine.make("%s vs %s" % [Styles.short(two[0]), Styles.short(two[1])], "", func():
			UIManager.close_modal()
			_duel(two[0], two[1])))
	UIManager.show_modal(v, true)


func _select(i: int) -> void:
	var f := _pair[i]
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(f.display_name(), "Title", true))
	v.add_child(ProgrammeLine.make(I18n.t("Editar"), I18n.t("Corpo, rosto e estilo"), func():
		UIManager.close_modal()
		UIManager.push("career_editor", {"fighter": f.id, "exhibition": _pool})))
	v.add_child(ProgrammeLine.make(I18n.t("Trocar de atleta"), Styles.short(f.base), func():
		UIManager.close_modal()
		_choose(i, f.base)))
	for file: String in Model.files():
		var p := Model.load_file(Model.DIRECTORY.path_join(file))
		if not p.is_empty() and p.sexo == f.sex:
			v.add_child(ProgrammeLine.say(p.nome, I18n.t("Meu modelo"), _use_model.bind(i, p)))
	Presets.add_collections(v, func(p: Dictionary): _use_model(i, p), f.sex)
	UIManager.show_modal(v, true)


func _use_model(i: int, p: Dictionary) -> bool:
	var f := _pair[i]
	var edit := Edit.begin(_pool, "fighter", f.id)
	var changes := Model.prepare(_pool, edit, f, p, Model.GROUPS.keys())
	if not changes.error.is_empty():
		UIManager.toast(changes.error)
		return false
	# O modelo já passou pelas regras do editor, incluindo o peso da divisão.
	Edit._apply_athlete(_pool, f, p.ficha)
	f.look = changes.visual.look
	f.family_first = p.nome == f.last + " " + f.first
	UIManager.close_modal()
	refresh()
	return true


func comparison() -> void:
	Compare.open(_pair)


# --- O treino ------------------------------------------------------------------------------------

## Os dois do cartaz na academia.
func _spar() -> void:
	var me := 1 if _side == "1" else 0
	Sparring.choose(_pair[me], _pair[1 - me])


# --- A luta -------------------------------------------------------------------------------------

func _match() -> GameWorld:
	var w := Exhibition.create(1 if _ring else 0, 1, _pool.rng.randi())
	var event: FightEvent = w.events.values()[0]
	event.elbow_profile = _elbow_profile
	Exhibition.replace_pair(w, w.bouts.values()[0], _pair, _rounds)
	return w


func _start() -> void:
	if _side == "corner":
		Board.new().open(_pair, _rounds, func(side: int, draft: Dictionary): _enter({"control": -1, "coach": side, "book": draft}))
	else:
		_enter({"control": _side.to_int(), "spectator": true})


func _enter(how: Dictionary) -> void:
	var w := _match()
	how.merge({"exhibition": w, "bout": w.bouts.keys()[0], "view": _view, "series": Vector2i.ZERO, "city": 1 if _ring else 0})
	UIManager.push("fight", how)


func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or GameManager.turning:
		return
	if not event is InputEventJoypadButton or not event.pressed:
		return
	match event.button_index:
		JOY_BUTTON_X: comparison()
		JOY_BUTTON_Y: _shuffle()
		JOY_BUTTON_LEFT_SHOULDER: _select(0)
		JOY_BUTTON_RIGHT_SHOULDER: _select(1)
		JOY_BUTTON_START: _start()
		_: return
	get_viewport().set_input_as_handled()
