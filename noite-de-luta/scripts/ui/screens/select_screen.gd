extends BaseScreen
## Seleção de lutador. O cartaz da luta se monta ao vivo: a tinta da competição, os dois corpos impressos em guarda e os
## nomes em tipo de madeira. Com largura, cada elenco é uma lista ao lado do seu atleta; em pé, no celular, o elenco do
## lado da vez é uma parede de rostos embaixo do cartaz. A Luta rápida abre esta tela direto; o Modo Competição, o Modo
## Noite e o Fliperama usam a mesma tela por `params`:
##   "night" + "bout"      edita uma luta da noite
##   "solo" + "done"       escolhe um atleta só; `done` recebe o atleta
##   "pair" + "done"       escolhe uma dupla; `done` recebe a dupla, os rounds e o cinturão
## "title" e "action" trocam o nome da tela e o do botão principal.

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")
const Night := preload("res://scripts/systems/fight_night.gd")
const Model := preload("res://scripts/systems/athlete_preset.gd")
const Edit := preload("res://scripts/systems/career_edit.gd")
const Presets := preload("res://scripts/ui/components/athlete_preset_sheet.gd")
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const Sparring := preload("res://scripts/ui/screens/sparring_screen.gd")
const PREFS := "user://luta_rapida.cfg"
## Quanto da apresentação passa antes do sino: a noite inteira, só a parte dentro do octógono ou nada.
const SHOWS := ["Direto ao sino", "Só no octógono", "Completa"]
const CONTROLS := [["0", "Vermelho"], ["1", "Azul"], ["-1", "Só assistir"], ["corner", "No córner"]]
const ROUNDS := [1, 3, 5]

var _pool := GameWorld.new()
var _division := "M70"
var _org := ["ufc", "ufc"]
var _pick: Array[Fighter] = [null, null]
## Atleta que não veio do elenco da vez: criado, editado, de um modelo ou achado na busca.
var _guest: Array[Fighter] = [null, null]
var _ready_side := [false, false]
var _show := Show.plan()
## A organização dos dois define a competição até o jogador escolher uma.
var _comp_chosen := false
var _control := "0"
var _view := "2d"
var _portal := 2
var _elbows := ""
var _solo := false
var _night := false
var _loaded := false
## O lado que está sendo escolhido. Em pé só o elenco dele aparece.
var _turn := 0

var _root: Control
var _poster: MatchPoster
var _rest := Timer.new()
var _wheels: Array[RosterPick] = []
var _orgs: Array[Button] = []
var _badges: Array[Control] = []
var _arrows := {}
var _weight: Button
var _weight_arrows: Array[Button] = []
var _start_button: Button
var _action := ""
## As linhas embaixo do cartaz: a noite, quem o jogador comanda, rounds e cinturão (o que couber em cada modo).
var _rows := {}
var _tools: HFlowContainer
## A folha "A noite" aberta, para as linhas dela acompanharem o que muda.
var _sheet_rows := {}
var _tall := true


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	fit_content = false
	intro_enabled = false
	_solo = p.get("solo", false)
	_night = p.has("night")
	screen_title = String(p.get("title", I18n.t("Editar confronto") if _night else I18n.t("Luta rápida")))
	_view = "octagon3d" if not AppSettings.no_rigs and AppSettings.fight_view == "octagon3d" else "2d"
	_pool.rng.randomize()
	scroll().hide()
	_recall()
	_build()
	Portraits.hurry = _root


func on_show() -> void:
	_ready_side = [false, false]
	_turn = 0
	UIManager.nav_frame = Engine.get_process_frames()
	Portraits.hurry = _root
	if not _loaded:
		_load.call_deferred()
		return
	# O editor pode ter mexido no atleta que está na mesa.
	RealWorld.sync(Roster.world())
	for i in _sides():
		_guest_changed(i)
	refresh()


func _load() -> void:
	await Roster.ensure(get_tree())
	if not is_inside_tree():
		return
	_loaded = true
	_pool.event_counters.merge(Roster.world().event_counters, true)
	if _night:
		_adopt_night()
	elif params.has("preset"):
		_adopt(params.preset)
	if Roster.orgs(_division).is_empty():
		_division = "M70"
	for i in 2:
		_find_org(i)
	refresh()
	for i in _sides():
		_fill(i, _wanted[i])
	_next_weights()
	if params.get("duelo77", false):
		_boxing_wrestling()
	if not _tall:
		_wheels[0].grab_focus.call_deferred()


func _sides() -> Array:
	return [0] if _solo else [0, 1]


# --- Memória ------------------------------------------------------------------------------------

var _wanted := ["", ""]


func _recall() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PREFS) == OK:
		_division = String(cfg.get_value("mesa", "peso", _division))
		_org = [String(cfg.get_value("mesa", "org0", "ufc")), String(cfg.get_value("mesa", "org1", "ufc"))]
		_wanted = [String(cfg.get_value("mesa", "nome0", "")), String(cfg.get_value("mesa", "nome1", ""))]
		_control = String(cfg.get_value("mesa", "controle", "0"))
		_portal = clampi(int(cfg.get_value("mesa", "apresentacao", 2)), 0, 2)
		_comp_chosen = bool(cfg.get_value("mesa", "comp_fixa", false))
		var saved: Variant = cfg.get_value("mesa", "noite", null)
		if Show.valid(saved):
			_show = saved
	if not DataDB.divisions().any(func(d: Dictionary) -> bool: return d.id == _division):
		_division = "M70"
	if params.has("division"):
		_division = params.division
	if params.has("show"):
		_show = params.show.duplicate()


## Com o menu na frente, monta sem pressa os rostos da mesa que a Luta rápida vai abrir.
static func foresee(tree: SceneTree) -> void:
	if not Roster.ready() or DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	cfg.load(PREFS)
	var div := String(cfg.get_value("mesa", "peso", "M70"))
	var seen := []
	for i in 2:
		var code := String(cfg.get_value("mesa", "org%d" % i, "ufc"))
		if code in seen:
			continue
		seen.append(code)
		for f: Fighter in Roster.fighters(code, div).slice(0, 20):
			await tree.process_frame
			if not Roster.ready():
				return
			Portraits.want(Portraits.spec_of(Roster.world(), f), 62 if AppSettings.only_3d() else 110)


func _remember() -> void:
	if _night or _solo or params.has("done"):
		return
	var cfg := ConfigFile.new()
	cfg.set_value("mesa", "peso", _division)
	for i in 2:
		cfg.set_value("mesa", "org%d" % i, _org[i])
		cfg.set_value("mesa", "nome%d" % i, _pick[i].display_name() if _pick[i] != null else "")
	cfg.set_value("mesa", "controle", _control)
	cfg.set_value("mesa", "apresentacao", _portal)
	cfg.set_value("mesa", "noite", _show)
	cfg.set_value("mesa", "comp_fixa", _comp_chosen)
	cfg.save(PREFS)


func _adopt_night() -> void:
	var w: GameWorld = params.night
	var b := w.bout(params.bout)
	_division = b.division
	_show.rounds = b.rounds
	_show.belt = b.title or b.belt != "" or b.lg != ""
	_adopt([w.fighter(b.a), w.fighter(b.b)])


## A dupla que já estava marcada. Quem é do elenco volta para o lugar dele na coluna; quem foi
## criado ou editado entra como atleta de fora.
func _adopt(pair: Array) -> void:
	_division = (pair[0] as Fighter).division
	for i in 2:
		var f: Fighter = pair[i]
		_wanted[i] = f.display_name()
		var home := false
		for code: String in Roster.orgs(_division):
			for one: Fighter in Roster.fighters(code, _division):
				if one.display_name() == f.display_name() and one.attrs == f.attrs and one.look == f.look:
					_org[i] = code
					home = true
					break
			if home:
				break
		if not home:
			_seat(i, Fighter.from_dict(f.to_dict().duplicate(true)))


# --- Escolha ------------------------------------------------------------------------------------

func _find_org(i: int) -> void:
	var have := Roster.orgs(_division)
	if _org[i] not in have and not have.is_empty():
		_org[i] = have[0]


func _list(i: int) -> Array:
	var out := Roster.fighters(_org[i], _division).duplicate()
	if _guest[i] != null:
		out.push_front(_guest[i])
	return out


func _world_of(f: Fighter) -> GameWorld:
	return _pool if f != null and _pool.fighters.get(f.id) == f else Roster.world()


func _fill(i: int, wanted := "") -> void:
	var list := _list(i)
	var at := 0
	if wanted != "":
		for k in list.size():
			if (list[k] as Fighter).display_name() == wanted:
				at = k
				break
	elif i == 1 and _org[0] == _org[1] and _guest[1] == null and list.size() > 1:
		at = 1
	_wheels[i].fill(list, at, _world_of)
	_take(i, _wheels[i].index)


func _take(i: int, at: int) -> void:
	var list := _wheels[i]._list
	_pick[i] = list[at] if at < list.size() else null
	_paint(i)
	_tell_rows()


## Passa a vez para um lado: o elenco dele aparece (em pé) ou ganha a fita vermelha (deitado).
func _turn_to(i: int) -> void:
	if _solo or i == _turn:
		return
	_turn = i
	_show_turn()


func _show_turn() -> void:
	for i in _sides():
		var mine: bool = _solo or i == _turn
		_wheels[i].active = mine
		_wheels[i].visible = mine or not _tall
		_orgs[i].visible = mine or not _tall
	_poster.turn = _turn if _tall and not _solo else -1


## Toque num corpo do cartaz. Quem já é o da vez abre as opções dele.
func _touch(i: int) -> void:
	if not _loaded:
		return
	if _solo or i == _turn:
		_sheet(i)
	else:
		_turn_to(i)


## Um atleta de fora entra no topo da coluna, já escolhido.
func _seat(i: int, f: Fighter) -> void:
	while _pool.fighters.has(f.id) or (Roster.world() != null and Roster.world().fighters.has(f.id)):
		f.id += 1000003
	if _guest[i] != null:
		_pool.fighters.erase(_guest[i].id)
	_pool.fighters[f.id] = f
	_guest[i] = f


func _guest_changed(i: int) -> void:
	if _guest[i] == null:
		return
	if _guest[i].division != _division:
		_guest[i] = null
	_wheels[i].fill(_list(i), _wheels[i].index, _world_of)
	_take(i, _wheels[i].index)


func _change_weight(div: String) -> void:
	if div == _division or not _loaded:
		return
	_division = div
	_guest = [null, null]
	_ready_side = [false, false]
	for i in _sides():
		_find_org(i)
		_fill(i)
	_next_weights()
	_follow()
	refresh()


## Os rostos do peso de cima e do de baixo ficam prontos enquanto o jogador olha este.
func _next_weights() -> void:
	var all := _weights()
	for d: int in [1, -1]:
		var div: String = all[posmod(all.find(_division) + d, all.size())]
		var have := Roster.orgs(div)
		var seen := []
		for i in _sides():
			var code: String = _org[i] if _org[i] in have else (have[0] if not have.is_empty() else "")
			if code == "" or code in seen:
				continue
			seen.append(code)
			_wheels[i].prepare(Roster.fighters(code, div).slice(0, _wheels[i]._faces.size()).map(func(f: Fighter) -> Array: return [Roster.world(), f]))


func _weights() -> Array:
	var out := []
	for d: Dictionary in DataDB.divisions():
		if not Roster.orgs(d.id).is_empty():
			out.append(String(d.id))
	return out


func _turn_weight(d: int) -> void:
	if not _loaded or _any_ready():
		return
	var all := _weights()
	Sfx.play("tab", -6.0)
	_change_weight(all[posmod(all.find(_division) + d, all.size())])


func _open_weights() -> void:
	if not _loaded:
		return
	var items := []
	for id: String in _weights():
		items.append([id, Matchmaker.division_short(id), Fmt.kg(float(DataDB.division(id).limit_kg))])
	PickSheet.open("Categoria", items, _division, _change_weight)


func _change_org(i: int, code: String) -> void:
	if code == _org[i] and _guest[i] == null:
		return
	_org[i] = code
	_guest[i] = null
	_ready_side[i] = false
	_fill(i)
	_follow()
	refresh()


func _turn_org(d: int, i: int) -> void:
	if not _loaded or _ready_side[i]:
		return
	var all := Roster.orgs(_division)
	if all.size() < 2:
		return
	Sfx.play("tab", -6.0)
	_change_org(i, all[posmod(all.find(_org[i]) + d, all.size())])


func _open_orgs(i: int) -> void:
	if not _loaded:
		return
	var items := []
	for code: String in Roster.orgs(_division):
		items.append([code, Roster.org_name(code), str(Roster.fighters(code, _division).size())])
	PickSheet.open("Organização", items, _org[i], func(code: String): _change_org(i, code))


## Competição e arena acompanham a organização dos dois enquanto ninguém escolheu outra.
func _follow() -> void:
	if _comp_chosen or _night or params.has("show") or _solo:
		return
	var code: String = _org[0] if _org[0] == _org[1] else "ufc"
	if Show.org_of(_show.comp) != code:
		var fresh := Show.plan(code)
		_show.comp = fresh.comp
		_show.arena = fresh.arena


func _any_ready() -> bool:
	return _ready_side[0] or _ready_side[1]


func _confirm(i: int) -> void:
	if _pick[i] == null:
		return
	_ready_side[i] = not _ready_side[i]
	Sfx.play("sign" if _ready_side[i] else "back", -8.0)
	refresh()
	if not _ready_side[i]:
		return
	if not _solo and not _ready_side[1 - i]:
		_turn_to(1 - i)
		_wheels[1 - i].grab_focus()
	else:
		_start_button.grab_focus()


## Voltar desfaz o último PRONTO antes de sair da tela.
func editor_back() -> bool:
	for i in [1, 0]:
		if _ready_side[i]:
			_ready_side[i] = false
			Sfx.play("back", -6.0)
			_turn_to(i)
			_wheels[i].grab_focus()
			refresh()
			return true
	return false


# --- Menus --------------------------------------------------------------------------------------

## O que se faz com o atleta de um lado além de trocar por outro do elenco.
func _sheet(i: int) -> void:
	if not _loaded or _pick[i] == null:
		return
	var f := _pick[i]
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(f.display_name(), "Title", true))
	var leave := func(go: Callable) -> Callable:
		return func():
			UIManager.close_modal()
			go.call()
	v.add_child(ProgrammeLine.make(I18n.t("Editar"), I18n.t("só para esta luta"), leave.call(_edit.bind(i))))
	if not _solo and _pick[1 - i] != null:
		v.add_child(ProgrammeLine.make(I18n.t("Comparar"), _pick[1 - i].short_name(), leave.call(_compare)))
	v.add_child(ProgrammeLine.make(I18n.t("Criar pelo estilo"), I18n.t(Styles.describe(f)), leave.call(_open_styles.bind(i))))
	var mine := _own_models(f.sex)
	if not mine.is_empty():
		v.add_child(ProgrammeLine.make(I18n.t("Meus modelos"), str(mine.size()), leave.call(_open_models.bind(i, mine))))
	Presets.add_collections(v, func(p: Dictionary): _use_model(i, p), f.sex)
	UIManager.show_modal(v, true)


func _open_styles(i: int) -> void:
	var items := []
	for key: String in Styles.bases():
		items.append([key, Styles.name(key)])
	PickSheet.open("Criar pelo estilo", items, "", _generate.bind(i))


func _own_models(sex: String) -> Array:
	var out := []
	for file: String in Model.files():
		var p := Model.load_file(Model.DIRECTORY.path_join(file))
		if not p.is_empty() and p.sexo == sex:
			out.append(p)
	return out


func _open_models(i: int, mine: Array) -> void:
	var v := UIKit.vbox(0)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Meus modelos"), "Title", true))
	for p: Dictionary in mine:
		v.add_child(ProgrammeLine.say(p.nome, I18n.t(Styles.short(String(p.ficha.base))), _use_model.bind(i, p)))
	UIManager.show_modal(v, true)


func _search(i: int) -> void:
	if not _loaded:
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label(I18n.t("Procurar atleta"), "Title"))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Nome ou apelido")
	field.accessibility_name = field.placeholder_text
	field.custom_minimum_size.y = UITokens.H_BUTTON_SM
	field.clear_button_enabled = true
	v.add_child(field)
	var rows := UIKit.vbox(0)
	v.add_child(rows)
	var show := func(text: String):
		UIKit.clear(rows)
		var found := Roster.search(text, 24)
		if found.is_empty() and text.strip_edges().length() >= 2:
			rows.add_child(UIKit.label(I18n.t("Ninguém com esse nome."), "Small", true))
		for f: Fighter in found:
			rows.add_child(ProgrammeLine.say(f.display_name(), "%s, %s" % [Matchmaker.division_short(f.division), Roster.org_name(Roster.org_of(f))], func():
				UIManager.close_modal()
				_go_to(i, f)))
	field.text_changed.connect(show)
	# Enter leva o primeiro da lista.
	field.text_submitted.connect(func(text: String):
		var found := Roster.search(text, 1)
		if not found.is_empty():
			UIManager.close_modal()
			_go_to(i, found[0]))
	UIManager.show_modal(v, true)
	field.grab_focus.call_deferred()


## Leva a coluna até o atleta. Outro peso muda a categoria dos dois lados.
func _go_to(i: int, f: Fighter) -> void:
	_change_weight(f.division)
	_guest[i] = null
	_org[i] = Roster.org_of(f)
	_ready_side[i] = false
	_turn_to(i)
	_fill(i, f.display_name())
	_follow()
	refresh()


func _random(i: int) -> void:
	if not _loaded or _ready_side[i]:
		return
	var n := _wheels[i]._list.size()
	if n > 1:
		_wheels[i].go(posmod(_wheels[i].index + _pool.rng.randi_range(1, n - 1), n))


func _shuffle() -> void:
	for i in _sides():
		_random(i)


func _generate(i: int, school: String) -> void:
	var f := FighterGenerator.make(_pool, _division, 78.0, _pool.rng.randi_range(23, 32), false, "", school)
	_seat(i, f)
	_ready_side[i] = false
	_fill(i)
	_wheels[i].go(0)
	_take(i, 0)
	refresh()


## A cópia protege o elenco: a edição vale só nesta mesa.
func _copy(i: int) -> Fighter:
	if _guest[i] == null or _pick[i] != _guest[i]:
		var f := Fighter.from_dict(_pick[i].to_dict().duplicate(true))
		_seat(i, f)
		_ready_side[i] = false
		_fill(i)
		_wheels[i].go(0)
		_take(i, 0)
	return _guest[i]


func _edit(i: int) -> void:
	UIManager.push("career_editor", {"fighter": _copy(i).id, "exhibition": _pool})


func _use_model(i: int, p: Dictionary) -> bool:
	var f := _copy(i)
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
	_guest_changed(i)
	refresh()
	return true


## Atalho da exibição. Um mundo privado mantém a dupla reproduzível e
## deixa intactos o elenco, a carreira e o sorteio do próximo confronto.
func _boxing_wrestling() -> void:
	if not _loaded or not _is_quick() or _solo:
		return
	var seed_world := GameWorld.new()
	seed_world.rng.seed = 18
	var pair := [
		FighterGenerator.make(seed_world, "M77", 74.0, 25, false, "BRA", "boxe"),
		FighterGenerator.make(seed_world, "M77", 74.0, 25, false, "USA", "wrestling")
	]
	_change_weight("M77")
	for i in 2:
		var f: Fighter = pair[i]
		Edit._apply_athlete(seed_world, f, {"height_cm": 187 if i == 0 else 174, "reach_cm": 195 if i == 0 else 178})
		f.look.body_h = f.height_cm
		_seat(i, f)
		_ready_side[i] = false
		_fill(i)
		_wheels[i].go(0)
		_take(i, 0)
	if _control not in ["0", "1"]:
		_control = "0"
	if not AppSettings.no_rigs:
		_view = "octagon3d"
	_wheels[0].grab_focus.call_deferred()
	refresh()


## A noite inteira numa folha: competição, arena, regras, quem o jogador comanda e como a luta é mostrada.
func _open_night() -> void:
	if not _loaded:
		return
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 620
	v.add_child(UIKit.label(I18n.t("A noite"), "Title"))
	var list := OptionList.new()
	_sheet_rows = {
		"comp": list.add(OptionRow.go(I18n.t("Competição"), _open_comps, "", Show.comp_name(_show.comp))),
		"arena": list.add(OptionRow.go(I18n.t("Arena"), _open_arenas, "", Show.arena_name(int(_show.arena)))),
		"rounds": list.add(OptionRow.pick(I18n.t("Rounds"), ROUNDS.map(func(n: int) -> Array: return [n, str(n)]), int(_show.rounds), func(n: int):
			_show.rounds = n
			refresh())),
		"belt": list.add(OptionRow.pick(I18n.t("Cinturão"), [[false, I18n.t("Não")], [true, I18n.t("Em jogo")]], bool(_show.belt), func(_on: bool): _cycle("belt", 1))),
	}
	var elbows := [["", I18n.t("Regra da competição")]]
	for key: String in Promotions.ELBOW_PROFILES:
		elbows.append([key, I18n.t(String(Promotions.ELBOW_PROFILES[key].name))])
	list.add(OptionRow.pick(I18n.t("Cotoveladas"), elbows, _elbows, func(key: String): _elbows = key))
	_sheet_rows["control"] = list.add(OptionRow.pick(I18n.t("Você"), _sides_named(), _control, _take_control))
	if AppSettings.only_3d():
		var shots := []
		for k in AppSettings.PLAYER_CAMERAS.size():
			shots.append([k, I18n.t(AppSettings.PLAYER_CAMERAS[k])])
		list.add(OptionRow.pick(I18n.t("Câmera"), shots, AppSettings.player_camera, AppSettings.set_player_camera))
	else:
		list.add(OptionRow.pick(I18n.t("Câmera"), [["octagon3d", "3D"], ["2d", "2D"]], _view, func(key: String): _view = key))
	_sheet_rows["portal"] = list.add(OptionRow.pick(I18n.t("Entrada"), [[2, I18n.t(SHOWS[2])], [1, I18n.t(SHOWS[1])], [0, I18n.t(SHOWS[0])]], _portal, func(k: int): _portal = k))
	list.add(GameOptions.rival_level())
	if _is_quick() and not _solo and _pick[0] != null and _pick[1] != null:
		list.add(OptionRow.go(I18n.t("Sparring"), func():
			UIManager.close_modal()
			var me := 1 if _control == "1" else 0
			Sparring.choose(_pick[me], _pick[1 - me])))
	list.add(OptionRow.go(I18n.t("Duelo de estilos"), func():
		UIManager.close_modal()
		UIManager.push("free_fight")))
	v.add_child(list)
	UIManager.show_modal(v, true)
	list.first().grab_focus.call_deferred()


## Quem o jogador comanda, pelo nome do atleta.
func _sides_named() -> Array:
	var out := CONTROLS.map(func(c: Array) -> Array: return [c[0], I18n.t(c[1])])
	for i in 2:
		if _pick[i] != null:
			out[i][1] = _pick[i].short_name()
	return out


func _take_control(key: String) -> void:
	_control = key
	_tell_rows()


func _compare() -> void:
	if _pick[0] != null and _pick[1] != null and not _solo:
		Compare.open([_pick[0], _pick[1]])


func _is_quick() -> bool:
	return not _night and not params.has("done")


# --- Regras -------------------------------------------------------------------------------------

func _open_comps() -> void:
	PickSheet.open("Competição", Show.competitions(), _show.comp, func(key: String):
		_comp_chosen = true
		_show.comp = key
		_show.arena = int(Show.HOME.get(key, Show.HOME.get(Show.org_of(key), 28)))
		refresh())


func _open_arenas() -> void:
	var items := []
	for i in Show.ARENAS.size():
		items.append([str(i), Show.arena_line(i)])
	PickSheet.open("Arena", items, str(_show.arena), func(key: String):
		_show.arena = int(key)
		refresh())


func _cycle(key: String, d: int) -> void:
	match key:
		"rounds":
			_show.rounds = ROUNDS[posmod(ROUNDS.find(int(_show.rounds)) + d, 3)]
		"belt":
			_show.belt = not _show.belt
			if _show.belt and int(_show.rounds) == 3:
				_show.rounds = 5
		"control":
			var at := 0
			for i in CONTROLS.size():
				if CONTROLS[i][0] == _control:
					at = i
			_control = CONTROLS[posmod(at + d, CONTROLS.size())][0]
		"view":
			if AppSettings.only_3d():
				AppSettings.set_player_camera(AppSettings.player_camera + d)
			else:
				_view = "octagon3d" if _view == "2d" else "2d"
		"portal":
			_portal = posmod(_portal + d, SHOWS.size())
	refresh()


func _pair() -> Array[Fighter]:
	return [_pick[0], _pick[1]]


func _match() -> GameWorld:
	var w := Show.create(_show, 1, _pool.rng.randi())
	w.events.values()[0].elbow_profile = _elbows
	Show.book(w, w.bouts.values()[0], _pair(), _show)
	return w


func _start() -> void:
	if not _loaded or _pick[0] == null or (not _solo and _pick[1] == null):
		return
	_remember()
	if _solo:
		params.done.call(_solo_copy())
		return
	if params.has("done"):
		params.done.call(_pair(), int(_show.rounds), bool(_show.belt))
		return
	if _night:
		_apply_night()
		return
	Sfx.play("gongo", -8.0)
	if _control == "corner":
		Board.new().open(_pair(), int(_show.rounds), func(side: int, draft: Dictionary):
			var w := _match()
			UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "control": -1, "view": _view, "portal": _portal,
				"coach": side, "book": draft, "series": Vector2i.ZERO, "city": 0, "again": _match}))
		return
	var w := _match()
	UIManager.push("fight", {"exhibition": w, "bout": w.bouts.keys()[0], "control": int(_control), "view": _view, "portal": _portal, "spectator": true,
		"series": Vector2i.ZERO, "city": 0, "again": _match})


func _solo_copy() -> Fighter:
	return Fighter.from_dict(_pick[0].to_dict().duplicate(true))


func _apply_night() -> void:
	var w: GameWorld = params.night
	if not Show.book(w, w.bout(params.bout), _pair(), _night_show(w)):
		UIManager.toast(I18n.t("Confira a categoria dos dois atletas."))
		return
	if not Night.save(w):
		UIManager.toast(I18n.t("Não foi possível salvar a noite de lutas."))
	UIManager.back()


## O cinturão é o da competição da noite. As noites antigas, sem competição gravada, usam a do UFC.
func _night_show(w: GameWorld) -> Dictionary:
	var out: Dictionary = (w.get_meta(&"show", {"comp": "ufc", "arena": 0}) as Dictionary).duplicate()
	out["rounds"] = _show.rounds
	out["belt"] = _show.belt
	return out


# --- Montagem -----------------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "Selecao"
	_root.clip_contents = true
	_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var body := scroll().get_parent()
	body.add_child(_root)
	body.move_child(_root, 0)
	_poster = MatchPoster.table(_solo, true)
	_poster.touched.connect(_touch)
	_root.add_child(_poster)
	_rest.one_shot = true
	_rest.wait_time = 0.3
	_rest.timeout.connect(_settle)
	_root.add_child(_rest)
	_weight = TapedButton.new()
	_weight.pressed.connect(func():
		Sfx.click()
		_open_weights())
	_weight.draw.connect(_draw_weight)
	_weight.mouse_entered.connect(_weight.queue_redraw)
	_weight.mouse_exited.connect(_weight.queue_redraw)
	_root.add_child(_weight)
	for d: int in [-1, 1]:
		_weight_arrows.append(_arrow(d, _turn_weight.bind(d), I18n.t("Peso anterior" if d < 0 else "Próximo peso")))
	for i in _sides():
		_build_side(i)
	_build_rows()
	_tools = HFlowContainer.new()
	_tools.add_theme_constant_override(&"h_separation", 6)
	_tools.alignment = FlowContainer.ALIGNMENT_CENTER
	_root.add_child(_tools)
	_fill_tools()
	_action = String(params.get("action", I18n.t("Aplicar ao card") if _night else (I18n.t("Continuar") if params.has("done") else I18n.t("Lutar"))))
	_start_button = UIKit.button(_action, "PrimaryButton", _start)
	_start_button.name = "PCDefault"
	_root.add_child(_start_button)
	_root.resized.connect(_layout)


func _build_side(i: int) -> void:
	var wheel := RosterPick.new()
	wheel.name = "Elenco%d" % i
	wheel.picked.connect(func(at: int):
		_turn_to(i)
		_take(i, at))
	wheel.confirmed.connect(_confirm.bind(i))
	wheel.stepped.connect(_turn_org.bind(i))
	wheel.focus_entered.connect(_turn_to.bind(i))
	_wheels.append(wheel)
	_root.add_child(wheel)
	var org := TapedButton.new()
	org.pressed.connect(func():
		Sfx.click()
		_turn_to(i)
		_open_orgs(i))
	org.draw.connect(_draw_league.bind(org))
	org.mouse_entered.connect(org.queue_redraw)
	org.mouse_exited.connect(org.queue_redraw)
	_orgs.append(org)
	_badges.append(null)
	_root.add_child(org)
	for d: int in [-1, 1]:
		_arrows[Vector2i(i, d)] = _arrow(d, func(): _turn_org(d, i), I18n.t("Organização anterior" if d < 0 else "Próxima organização"))


## O que dá para mudar sem sair daqui. A Luta rápida guarda o resto na folha da noite.
func _build_rows() -> void:
	if _solo:
		return
	if _is_quick():
		_rows["control"] = OptionRow.pick(I18n.t("Você"), _sides_named(), _control, _take_control)
		_rows["night"] = ProgrammeLine.make(I18n.t("A noite"), "", _open_night)
	else:
		_rows["rounds"] = OptionRow.pick(I18n.t("Rounds"), ROUNDS.map(func(n: int) -> Array: return [n, str(n)]), int(_show.rounds), func(n: int):
			_show.rounds = n
			refresh())
		_rows["belt"] = OptionRow.pick(I18n.t("Cinturão"), [[false, I18n.t("Não")], [true, I18n.t("Em jogo")]], bool(_show.belt), func(_on: bool): _cycle("belt", 1))
	for row: Control in _rows.values():
		_root.add_child(row)


func _fill_tools() -> void:
	UIKit.clear(_tools)
	if AppSettings.only_3d():
		_tools.add_child(KeyHint.make(I18n.t("Peso"), Callable(), ["PgUp", "PgDn"], ["l1", "r1"]))
		_tools.add_child(KeyHint.make(I18n.t("Liga"), Callable(), ["←", "→"], ["dpad"]))
	_tools.add_child(KeyHint.make(I18n.t("Procurar"), func(): _search(_turn), ["F"]))
	_tools.add_child(KeyHint.make(I18n.t("Sortear"), _random_focus, ["R"], ["norte"]))
	if AppSettings.only_3d() and not _solo:
		_tools.add_child(KeyHint.make(I18n.t("Comparar"), _compare, ["C"], ["oeste"]))
	_tools.add_child(KeyHint.make(I18n.t("Mais"), func(): _sheet(_turn), ["E"]))


func _arrow(d: int, cb: Callable, tip: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.accessibility_name = tip
	for mode: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	for change: Signal in [b.mouse_entered, b.mouse_exited, b.button_down, b.button_up]:
		change.connect(b.queue_redraw)
	# A mesma seta cheia das linhas de ajuste.
	b.draw.connect(func():
		var c := b.size * 0.5
		var h := 9.0
		var tint := Color(UIColors.TEXT, 0.22 if b.disabled else (1.0 if b.is_hovered() or b.is_pressed() else 0.72))
		b.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.5 * d, -h), c + Vector2(-h * 0.5 * d, h), c + Vector2(h * 0.62 * d, 0)]), tint))
	b.pressed.connect(func():
		Sfx.click()
		cb.call())
	_root.add_child(b)
	return b


# --- Conteúdo -----------------------------------------------------------------------------------

func refresh() -> void:
	if _root == null:
		return
	_layout()
	_print_night()
	for i in _sides():
		_paint(i)
	_tell_rows()
	_weight.accessibility_name = Matchmaker.division_name(_division)
	_weight.queue_redraw()
	for b: Button in _weight_arrows:
		b.disabled = _any_ready()


func _paint(i: int) -> void:
	var f := _pick[i]
	_wheels[i].locked = _ready_side[i]
	for d: int in [-1, 1]:
		(_arrows[Vector2i(i, d)] as Button).disabled = _ready_side[i]
	_set_badge(i)
	if f == null:
		return
	if _solo:
		_poster.marks = Compare.STATS.map(func(row: Array) -> Array: return [row[0], f.avg(row[1])])
	_poster.seat(i, _world_of(f), f, _ready_side[i])
	if _rest.is_inside_tree():
		_rest.start()


## A escolha parou: prepara as fotos dos vizinhos e a leitura do rosto que a luta em 3D vai usar.
func _settle() -> void:
	for i in _sides():
		var f := _pick[i]
		if f == null:
			continue
		if Figure.solid():
			HumanPortrait.ensure(f, _world_of(f))
		if _ready_side[i]:
			continue
		var list := _wheels[i]._list
		var near := []
		for d: int in [1, -1, 2, -2]:
			if list.size() > absi(d) * 2:
				var other: Fighter = list[posmod(_wheels[i].index + d, list.size())]
				near.append([_world_of(other), other])
		_poster.warm(i, near)


var _night_key := ""


## A tinta, a marca e o pé do cartaz. Só muda quando muda a competição, a arena, o peso ou a regra.
func _print_night() -> void:
	if not _loaded:
		return
	var key := "%s|%s|%s|%s" % [_show, _division, _org[0], _night]
	if key == _night_key:
		return
	_night_key = key
	var weight := Matchmaker.division_short(_division)
	if _solo:
		var ident := {} if _org[0] == Roster.FREE else Promotions.ident_of_name(Roster.world(), Roster.org_name(_org[0]) + " 1")
		_poster.set_night(OrgLook.of(ident) if not ident.is_empty() else {}, Roster.org_name(_org[0]), "", "", weight)
		return
	var w: GameWorld = params.night if _night else Show.create(_show, 1, 1)
	var ev: FightEvent = w.events.values()[0]
	var low := weight if int(_show.rounds) == 3 else "%s · %s" % [weight, I18n.t("%d rounds") % int(_show.rounds) if int(_show.rounds) > 1 else I18n.t("1 round")]
	if _show.belt:
		low = "%s · %s" % [I18n.t("Cinturão"), weight]
	_poster.set_night(OrgLook.of_event(w, ev), RealOrgs.title_of(w, ev, false).get_slice(" · ", 0), String(w.event_counters.get("_arena", "")), I18n.t(ev.city), low)


## As linhas de baixo e as da folha aberta dizem sempre o que vale agora.
func _tell_rows() -> void:
	if _rows.has("night"):
		var line: ProgrammeLine = _rows.night
		line.value = ", ".join(PackedStringArray([Show.comp_name(_show.comp) if _loaded else "UFC", Show.arena_name(int(_show.arena))] if _wide_bar() else [Show.comp_name(_show.comp) if _loaded else "UFC"]))
		line.accessibility_name = line.title + ": " + line.value
		line.queue_redraw()
	for all: Dictionary in [_rows, _sheet_rows]:
		if all.has("control") and is_instance_valid(all.control):
			all.control.values = _sides_named()
			all.control.set_value(_control)
		if all.has("rounds") and is_instance_valid(all.rounds):
			all.rounds.set_value(int(_show.rounds))
		if all.has("belt") and is_instance_valid(all.belt):
			all.belt.set_value(bool(_show.belt))
	for pair: Array in [["comp", Show.comp_name(_show.comp) if _loaded else ""], ["arena", Show.arena_name(int(_show.arena))]]:
		if _sheet_rows.has(pair[0]) and is_instance_valid(_sheet_rows[pair[0]]):
			_sheet_rows[pair[0]].values = [[0, pair[1]]]
			_sheet_rows[pair[0]]._tell()
	_poster.mine = int(_control) if _is_quick() and _control in ["0", "1"] else -1


func _wide_bar() -> bool:
	return not _tall and _root.size.x > 1500.0


func _set_badge(i: int) -> void:
	var org := _orgs[i]
	if String(org.get_meta(&"code", "")) == _org[i] or not _loaded:
		return
	org.set_meta(&"code", _org[i])
	org.accessibility_name = Roster.org_name(_org[i])
	if is_instance_valid(_badges[i]):
		_badges[i].queue_free()
	_badges[i] = null
	if _org[i] != Roster.FREE:
		var badge := OrgBadge.make(Promotions.ident_of_name(Roster.world(), Roster.org_name(_org[i]) + " 1"), 40)
		badge.custom_minimum_size = Vector2.ZERO
		_badges[i] = badge
		org.add_child(badge)
		_place_badge(i)
	org.queue_redraw()


func _place_badge(i: int) -> void:
	if not is_instance_valid(_badges[i]):
		return
	var room := _orgs[i].size
	var w := minf(room.x - (34.0 if _tall else 20.0), 150.0)
	_badges[i].size = Vector2(w, room.y - 14.0)
	_badges[i].position = Vector2(8.0 if _tall else (room.x - w) * 0.5, 7.0)


# --- Disposição ---------------------------------------------------------------------------------

func _put(c: Control, r: Rect2) -> void:
	c.position = r.position.round()
	c.size = r.size.round()


func _layout() -> void:
	var s := _root.size
	if s.x < 50 or s.y < 50:
		return
	_tall = s.x < s.y * 1.05
	for wheel in _wheels:
		wheel.cols = clampi(int(s.x / 112.0), 5, 9) if _tall else 1
	if _tall:
		_lay_tall(s)
	else:
		_lay_wide(s)
	for i in _sides():
		_place_badge(i)
	_show_turn()


func _lay_weight(x: float, y: float, w: float, h: float) -> void:
	var dial := minf(w - 132.0, 340.0)
	var left := x + (w - dial) * 0.5
	_put(_weight, Rect2(left, y, dial, h))
	_put(_weight_arrows[0], Rect2(left - 64, y, 64, h))
	_put(_weight_arrows[1], Rect2(left + dial, y, 64, h))


## A largura da fileira de ações, numa linha só.
func _acts() -> float:
	var w := 0.0
	for c: Control in _tools.get_children():
		w += c.get_combined_minimum_size().x + 6.0
	return w


func _lay_tall(s: Vector2) -> void:
	var pad := float(UITokens.GUTTER)
	var wide := s.x - pad * 2.0
	_lay_weight(0, 0, s.x, 58)
	# De baixo para cima: a tecla, as linhas, duas fileiras e meia de rostos; o cartaz fica com o resto.
	var y := s.y - 12.0 - 84.0
	_put(_start_button, Rect2(pad - 8, y, wide + 16, 84))
	y -= 6.0
	var rows := _rows.values()
	# Em pé cabe uma linha só: quem o jogador comanda já está escrito no cartaz e muda na folha.
	if _rows.has("night"):
		(_rows.control as Control).hide()
		rows = [_rows.night]
	for k in range(rows.size() - 1, -1, -1):
		y -= 60.0
		_put(rows[k], Rect2(pad, y, wide, 60))
	y -= 6.0
	var cols := _wheels[0].cols
	var cell := wide / cols * 0.94 + RosterPick.FACE_TEXT
	var top := 60.0
	var poster := clampf(y - top - 60.0 - cell * 2.46, 340.0, (s.x - 24.0) * (1.0 if _solo else 1.10))
	_put(_poster, Rect2(12, top, s.x - 24, poster))
	top += poster + 2.0
	var acts := _acts()
	_put(_tools, Rect2(s.x - pad + 8 - acts, top + 2, acts + 2, 56))
	for i in _sides():
		_put(_orgs[i], Rect2(pad - 8, top + 2, minf(s.x - pad * 2 - acts + 8, 200), 56))
		_put(_wheels[i], Rect2(pad, top + 60, wide, y - top - 60))
		for d: int in [-1, 1]:
			(_arrows[Vector2i(i, d)] as Button).hide()


func _lay_wide(s: Vector2) -> void:
	var pc := AppSettings.only_3d()
	var pad := 40.0 if s.x > 1500.0 else 22.0
	var gap := 26.0 if s.x > 1500.0 else 16.0
	var bar := 84.0 if s.y > 620.0 else 68.0
	var bottom := s.y - (8.0 if pc else 10.0)
	var acts := _acts()
	# No computador, as ações e as teclas delas são a última linha da tela. No celular deitado entram na barra.
	if pc:
		_put(_tools, Rect2((s.x - acts) * 0.5, bottom - 38, acts + 4, 38))
		bottom -= 42.0
	var key := maxf(clampf(s.x * 0.185, 208.0, 350.0), _start_button.get_combined_minimum_size().x)
	_put(_start_button, Rect2(s.x - pad - key, bottom - bar, key, bar))
	var x := pad
	var end := s.x - pad - key - gap
	if not pc:
		_put(_tools, Rect2(end - acts, bottom - bar + (bar - 54.0) * 0.5, acts + 4, 54))
		end -= acts + gap
	var rows := _rows.values()
	for k in rows.size():
		rows[k].show()
		var w := (end - x - gap * (rows.size() - 1)) / rows.size()
		if rows.size() == 2 and _rows.has("night"):
			w = minf(430.0, (end - x - gap) * 0.46) if k == 0 else end - x
		_put(rows[k], Rect2(x, bottom - bar + (bar - 60.0) * 0.5, w, 60))
		x += w + gap
	bottom -= bar + 12.0
	var list := clampf(s.x * 0.20, 236.0, 384.0)
	var head := 56.0 if s.y > 620.0 else 52.0
	for i in _sides():
		var at := pad if i == 0 else s.x - pad - list
		_put(_orgs[i], Rect2(at + 50, 0, list - 100, head))
		for d: int in [-1, 1]:
			var b: Button = _arrows[Vector2i(i, d)]
			b.show()
			_put(b, Rect2(at if d < 0 else at + list - 50, 0, 50, head))
		_put(_wheels[i], Rect2(at, head + 6, list, bottom - head - 6))
	var left := pad + list + gap
	var right := s.x - pad if _solo else s.x - left
	_lay_weight(left, 0, right - left, head)
	_put(_poster, Rect2(left, head + 2, right - left, bottom - head - 2))


# --- Desenho ------------------------------------------------------------------------------------

func _draw_weight() -> void:
	var s := _weight.size
	var on: bool = _weight._stuck() > 0.0
	if on or _weight.is_hovered():
		TapeBox.paint(_weight.get_canvas_item(), Rect2(Vector2(0, 5), s - Vector2(0, 10)), UIColors.L_RED if on else TapedButton.HOVER, 7.0)
	var id := Matchmaker.division_short(_division).to_upper()
	var kg := Fmt.kg(float(DataDB.division(_division).limit_kg))
	var small := Fonts.cut(620.0, 88.0)
	var px := 20
	var kw := small.get_string_size(kg, 0, -1, px).x
	var big := 34 if s.y > 52.0 else 29
	var wide := PosterLabel.span(id, big, s.x - kw - 30.0, 108.0)
	var x := (s.x - wide - 12.0 - kw) * 0.5
	PosterLabel.print_line(_weight, Rect2(x, 0, wide + 2.0, s.y), id, big, Color.WHITE, 108.0)
	_weight.draw_string(small, Vector2(x + wide + 12.0, s.y * 0.5 + big * PosterLabel.CAP * 0.5), kg, 0, -1, px, Color.WHITE if on else UIColors.MUTED)


func _draw_league(org: TapedButton) -> void:
	var s := org.size
	var on: bool = org._stuck() > 0.0
	if on or org.is_hovered():
		TapeBox.paint(org.get_canvas_item(), Rect2(Vector2(0, 4), s - Vector2(0, 8)), UIColors.L_RED if on else TapedButton.HOVER, 7.0)
	var i := _orgs.find(org)
	if i >= 0 and _org[i] == Roster.FREE:
		PosterLabel.print_line(org, Rect2(8, 0, s.x - (34.0 if _tall else 16.0), s.y), I18n.t("Livres").to_upper(), 30, Color.WHITE, 100.0, HORIZONTAL_ALIGNMENT_LEFT if _tall else HORIZONTAL_ALIGNMENT_CENTER)
	if _tall:
		var at := Vector2(minf(s.x - 14.0, (_badges[i].size.x + 24.0) if i >= 0 and is_instance_valid(_badges[i]) else 124.0), s.y * 0.5)
		org.draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -4), at + Vector2(8, -4), at + Vector2(0, 6)]), Color(1, 1, 1, 0.72))


# --- Controle e teclado -------------------------------------------------------------------------

var _trigger := 0


func _input(event: InputEvent) -> void:
	if UIManager.current() != self or UIManager.has_modal() or GameManager.turning or not _loaded:
		return
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER: _turn_weight(-1)
			JOY_BUTTON_RIGHT_SHOULDER: _turn_weight(1)
			JOY_BUTTON_X: _compare()
			JOY_BUTTON_Y: _random_focus()
			JOY_BUTTON_START: _start()
			JOY_BUTTON_BACK: _other_side()
			_: return
	elif event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		# Os gatilhos trocam a liga do lado da vez, também na parede de rostos, em que o direcional já anda para os lados.
		var d := -1 if event.axis == JOY_AXIS_TRIGGER_LEFT else 1
		if event.axis_value > 0.6 and _trigger != d:
			_trigger = d
			_turn_org(d, _turn)
		elif event.axis_value < 0.3 and _trigger == d:
			_trigger = 0
	elif event is InputEventKey and event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed:
		match event.keycode:
			KEY_PAGEUP: _turn_weight(-1)
			KEY_PAGEDOWN: _turn_weight(1)
			KEY_C: _compare()
			KEY_R: _random_focus()
			KEY_F: _search(_turn)
			KEY_E: _sheet(_turn)
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


func _other_side() -> void:
	if _solo:
		return
	_turn_to(1 - _turn)
	_wheels[_turn].grab_focus()


## Sorteia o lado da vez.
func _random_focus() -> void:
	_random(_turn)
