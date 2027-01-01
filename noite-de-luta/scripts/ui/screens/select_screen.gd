extends BaseScreen
## Seleção de lutador. Os dois corpos ficam nas pontas, os elencos rodam em duas colunas de rostos
## no meio e a nota geral aparece sobre a placa de cada um. A Luta rápida abre esta tela direto; o
## Modo Competição, o Modo Noite e o Arcade usam a mesma tela por `params`:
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
const Figure := preload("res://scripts/ui/components/athlete_figure.gd")
const Wheel := preload("res://scripts/ui/components/face_wheel.gd")
const Tile := preload("res://scripts/ui/components/option_tile.gd")
const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const Board := preload("res://scripts/ui/components/corner_board.gd")
const Compare := preload("res://scripts/ui/components/athlete_compare.gd")
const PREFS := "user://luta_rapida.cfg"
const GOLD := Color("#FFCF4A")
const RED := Color("#EF1934")
const TINTS := [Color("#EF1934"), Color("#2F7BE8")]
const BACK := preload("res://assets/ui/menu/arena.png")
## Quanto da apresentação passa antes do sino: a noite inteira, só a parte dentro do octógono ou nada.
const SHOWS := ["Direto ao sino", "Só no octógono", "Completa"]
const CONTROLS := [["0", "Vermelho"], ["1", "Azul"], ["-1", "Assistir"], ["corner", "Córner"]]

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

var _root: Control
var _floor: Control
var _wheels: Array[Wheel] = []
var _figures: Array[Figure] = []
var _plates: Array[Button] = []
var _names: Array[Label] = []
var _lines: Array[Label] = []
var _flags: Array[FlagView] = []
var _notes: Array[Label] = []
var _orgs: Array[Button] = []
var _badges: Array[Control] = []
var _arrows := {}
var _weight: Button
var _weight_arrows: Array[Button] = []
var _vs: Label
var _start_button: Button
var _action := ""
var _tiles := {}
var _hint: HBoxContainer
var _stats: Control
var _title: Label
var _back: Button
var _more: Button


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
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


func on_show() -> void:
	_ready_side = [false, false]
	UIManager.nav_frame = Engine.get_process_frames()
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
	if params.get("duelo77", false):
		_boxing_wrestling()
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
	_follow()
	refresh()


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
		_wheels[1 - i].grab_focus()
	else:
		_start_button.grab_focus()


## Voltar desfaz o último PRONTO antes de sair da tela.
func editor_back() -> bool:
	for i in [1, 0]:
		if _ready_side[i]:
			_ready_side[i] = false
			Sfx.play("back", -6.0)
			_wheels[i].grab_focus()
			refresh()
			return true
	return false


# --- Menus --------------------------------------------------------------------------------------

func _sheet(i: int) -> void:
	if not _loaded or _pick[i] == null:
		return
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Lutador") if _solo else I18n.t("Canto vermelho" if i == 0 else "Canto azul")))
	v.add_child(UIKit.button(I18n.t("Buscar em todos os elencos"), "PrimaryButton", func():
		UIManager.close_modal()
		_search(i), "search"))
	v.add_child(UIKit.button(I18n.t("Editar atleta"), "GhostButton", func():
		UIManager.close_modal()
		_edit(i)))
	v.add_child(UIKit.button(I18n.t("Sortear atleta"), "GhostButton", func():
		UIManager.close_modal()
		_random(i)))
	Presets.add_collections(v, func(p: Dictionary): _use_model(i, p), _pick[i].sex)
	var files := Model.files()
	if not files.is_empty():
		v.add_child(UIKit.section_header(I18n.t("Meus modelos")))
		var any := false
		for file: String in files:
			var p := Model.load_file(Model.DIRECTORY.path_join(file))
			if p.is_empty() or p.sexo != _pick[i].sex:
				continue
			any = true
			var select := UIKit.button(p.nome, "GhostButton", _use_model.bind(i, p))
			select.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			select.clip_text = true
			select.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(select)
		if not any:
			v.add_child(UIKit.label(I18n.t("Nenhum modelo compatível com esta divisão."), "Meta", true))
	v.add_child(UIKit.section_header(I18n.t("Gerar atleta por estilo")))
	var items := []
	for key: String in Styles.bases():
		items.append([key, Styles.name(key)])
	v.add_child(PickSheet.grid(items, "", func(key: String):
		UIManager.close_modal()
		_generate(i, key), 3 if UILayout.is_landscape() else 2))
	UIManager.show_modal(v, true)


func _search(i: int) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Buscar em todos os elencos")))
	var field := LineEdit.new()
	field.placeholder_text = I18n.t("Nome ou apelido")
	field.custom_minimum_size.y = UITokens.H_BUTTON_SM
	field.clear_button_enabled = true
	v.add_child(field)
	var rows := UIKit.vbox(UITokens.S1)
	v.add_child(rows)
	var show := func(text: String):
		UIKit.clear(rows)
		var found := Roster.search(text, 24)
		if found.is_empty():
			var hint := "Digite pelo menos duas letras." if text.strip_edges().length() < 2 else "Ninguém com esse nome."
			rows.add_child(UIKit.label(I18n.t(hint), "Small", true))
		for f: Fighter in found:
			var line := "%s   ·   %s   ·   %d" % [Matchmaker.division_short(f.division), Roster.org_name(Roster.org_of(f)), Show.rating(f)]
			rows.add_child(UIKit.menu_row("", f.display_name(), line, func():
				UIManager.close_modal()
				_go_to(i, f)))
	field.text_changed.connect(show)
	show.call("")
	UIManager.show_modal(v, true)
	field.grab_focus.call_deferred()


## Leva a coluna até o atleta. Outro peso muda a categoria dos dois lados.
func _go_to(i: int, f: Fighter) -> void:
	_change_weight(f.division)
	_guest[i] = null
	_org[i] = Roster.org_of(f)
	_ready_side[i] = false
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


func _open_more() -> void:
	if not _loaded:
		return
	var v := UIKit.vbox(UITokens.S2)
	v.add_child(UIKit.section_header(I18n.t("Mais")))
	var act := func(text: String, icon: String, cb: Callable):
		v.add_child(UIKit.button(I18n.t(text), "GhostButton", func():
			UIManager.close_modal()
			cb.call(), icon))
	if _solo:
		act.call("Lutador", "user", _sheet.bind(0))
		act.call("Sortear atleta", "swap", _random.bind(0))
	else:
		act.call("Comparar atletas", "tactics", _compare)
		act.call("Sortear os dois", "swap", _shuffle)
		act.call("Canto vermelho", "user", _sheet.bind(0))
		act.call("Canto azul", "user", _sheet.bind(1))
	if _is_quick():
		if not _solo:
			var match_name := "%s × %s · 77 kg" % [I18n.t("Boxe"), I18n.t("Wrestling")]
			act.call(match_name, "glove", _boxing_wrestling)
		var profile: Dictionary = Promotions.ELBOW_PROFILES.get(_elbows, {})
		v.add_child(UIKit.setting(I18n.t("Cotoveladas"), PickSheet.button(String(profile.get("name", "Regra da competição")), _open_elbows, _elbows != "", "Cotoveladas")))
		act.call("Duelo de estilos", "glove", UIManager.push.bind("free_fight"))
	UIManager.show_modal(v, true)


func _open_elbows() -> void:
	var items := [["", "Regra da competição"]]
	for key: String in Promotions.ELBOW_PROFILES:
		var profile: Dictionary = Promotions.ELBOW_PROFILES[key]
		items.append([key, profile.name, I18n.t("Sim" if profile.elbows else "Não")])
	UIManager.close_modal()
	PickSheet.open("Cotoveladas por edição", items, _elbows, func(key: String): _elbows = key)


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
			var all := [1, 3, 5]
			_show.rounds = all[posmod(all.find(int(_show.rounds)) + d, 3)]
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
	_root.draw.connect(_draw_scene)
	var body := scroll().get_parent()
	body.add_child(_root)
	body.move_child(_root, 0)
	# O corpo é mais alto que a cena: o que passa das placas para baixo fica cortado.
	_floor = Control.new()
	_floor.clip_contents = true
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_floor)
	for i in _sides():
		var figure := Figure.new(i)
		figure.faceoff = UIManager.main.desktop != null and not _solo
		_figures.append(figure)
		_floor.add_child(figure)
	var veil := Control.new()
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.draw.connect(_draw_veil.bind(veil))
	_root.add_child(veil)
	_vs = Kit.line("VS", 60)
	_vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_vs.add_theme_font_override(&"font", Kit.headline() if UIManager.main.desktop != null else Fonts.display())
	_vs.add_theme_color_override(&"font_color", Color("#D6DAE2"))
	_vs.add_theme_color_override(&"font_outline_color", Color("#3C414C"))
	_vs.add_theme_constant_override(&"outline_size", 10)
	_vs.visible = not _solo
	_root.add_child(_vs)
	for i in _sides():
		_build_side(i)
	if _solo:
		_stats = Control.new()
		_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stats.draw.connect(_draw_stats)
		_root.add_child(_stats)
	_title = Kit.line(screen_title.to_upper(), 34)
	_title.add_theme_font_override(&"font", Fonts.display())
	_root.add_child(_title)
	_back = _icon("back", UIManager.handle_back, I18n.t("Voltar"))
	_more = _icon("menu", _open_more, I18n.t("Mais"))
	_weight = _bare(_open_weights)
	_weight.draw.connect(_draw_weight)
	_root.add_child(_weight)
	for d: int in [-1, 1]:
		_weight_arrows.append(_icon("back" if d < 0 else "forward", _turn_weight.bind(d), I18n.t("Peso anterior" if d < 0 else "Próximo peso")))
	if not _solo:
		if _is_quick():
			_tile("comp", "Competição", _open_comps)
			_tile("arena", "Arena", _open_arenas)
		_tile("rounds", "Rounds")
		_tile("belt", "Cinturão")
		if _is_quick():
			_tile("control", "Controle")
			_tile("view", "Câmera")
			_tile("portal", "Apresentação")
	_action = String(params.get("action", I18n.t("Aplicar ao card") if _night else (I18n.t("Continuar") if params.has("done") else I18n.t("Lutar"))))
	_start_button = Kit.button(_action, _start, "", true, 34)
	_start_button.name = "PCDefault"
	_root.add_child(_start_button)
	_hint = UIKit.hbox(22)
	_hint.alignment = BoxContainer.ALIGNMENT_CENTER
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint)
	_fill_hint()
	Input.joy_connection_changed.connect(_fill_hint)
	_root.resized.connect(_layout)


func _build_side(i: int) -> void:
	var wheel := Wheel.new(TINTS[i])
	wheel.name = "Elenco%d" % i
	wheel.picked.connect(func(at: int): _take(i, at))
	wheel.confirmed.connect(_confirm.bind(i))
	wheel.stepped.connect(_turn_org.bind(i))
	_wheels.append(wheel)
	_root.add_child(wheel)
	for d: int in [-1, 1]:
		_arrows[Vector2i(i, d)] = _icon("back" if d < 0 else "forward", _turn_org.bind(d, i), I18n.t("Organização anterior" if d < 0 else "Próxima organização"))
	var org := _bare(_open_orgs.bind(i))
	org.draw.connect(func():
		org.draw_rect(Rect2(Vector2.ZERO, org.size), Color("#2B2F38") if org.is_hovered() or org.has_focus() else Color("#14171DE8"))
		org.draw_rect(Rect2(0, org.size.y - 3, org.size.x, 3), TINTS[i]))
	_orgs.append(org)
	_badges.append(null)
	_root.add_child(org)
	var plate := _bare(_sheet.bind(i))
	plate.draw.connect(_draw_plate.bind(plate, i))
	_plates.append(plate)
	_root.add_child(plate)
	var name_tag := Kit.line("", 34)
	name_tag.add_theme_font_override(&"font", Kit.headline() if UIManager.main.desktop != null else Fonts.condensed(760))
	var line := Kit.line("", 19, Color("#F1F2F6"), false)
	var flag := UIKit.flag("BRA", 36)
	for c: Control in [name_tag, line, flag]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(c)
	for l: Label in [name_tag, line]:
		l.clip_text = true
		if i == 1:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_names.append(name_tag)
	_lines.append(line)
	_flags.append(flag)
	var note := Kit.line("", 32, GOLD)
	note.add_theme_font_override(&"font", Fonts.condensed(760))
	note.add_theme_color_override(&"font_outline_color", Color("#000000C8"))
	note.add_theme_constant_override(&"outline_size", 8)
	note.add_theme_constant_override(&"line_spacing", -8)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	_notes.append(note)
	_root.add_child(note)


## Os comandos no rodapé: o desenho do controle ligado ou, sem controle, as teclas.
func _fill_hint(_id := 0, _on := false) -> void:
	UIKit.clear(_hint)
	var pad := not Input.get_connected_joypads().is_empty()
	var items := [["Peso", ["page_left", "page_right"], ["PgUp", "PgDn"]], ["Organização", ["dpad"], ["←", "→"]]]
	if not _solo:
		items.append(["Comparar", ["oeste"], ["C"]])
	items.append(["Sortear", ["norte"], ["R"]])
	if pad:
		items.append([_action, ["options"], []])
	for item: Array in items:
		var row := UIKit.hbox(6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for key: String in (item[1] if pad else item[2]):
			if pad:
				row.add_child(PadIcons.make(key, 28))
				continue
			var cap := PanelContainer.new()
			var box := Kit.surface(Color("#191C23"), 0)
			box.border_color = Color("#8B93A2")
			box.set_border_width_all(1)
			box.content_margin_left = 7
			box.content_margin_right = 7
			cap.add_theme_stylebox_override(&"panel", box)
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.add_child(Kit.line(key, 17))
			row.add_child(cap)
		row.add_child(Kit.line(I18n.t(item[0]), 19, Color("#C9CDD6"), false))
		_hint.add_child(row)
	if _root.size.x > 50:
		_layout.call_deferred()


func _bare(cb: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for mode: String in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	for change: Signal in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		change.connect(b.queue_redraw)
	b.pressed.connect(func():
		Sfx.click()
		cb.call())
	return b


func _icon(icon: String, cb: Callable, tip: String) -> Button:
	var b := Kit.text_button("", cb, icon)
	b.accessibility_name = tip
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override(&"icon_max_width", 26)
	b.custom_minimum_size = Vector2.ZERO
	b.add_theme_stylebox_override(&"normal", Kit.surface(Color.TRANSPARENT, 2))
	b.add_theme_stylebox_override(&"hover", Kit.surface(Color("#FFFFFF24"), 2))
	b.add_theme_stylebox_override(&"pressed", Kit.surface(Color("#FFFFFF3C"), 2))
	b.add_theme_stylebox_override(&"disabled", Kit.surface(Color.TRANSPARENT, 2))
	b.add_theme_color_override(&"icon_disabled_color", Color(1, 1, 1, 0.25))
	_root.add_child(b)
	return b


func _tile(key: String, caption: String, action := Callable()) -> void:
	var t := Tile.new(I18n.t(caption), "", action)
	t.turned.connect(func(d: int): _cycle(key, d))
	_tiles[key] = t
	_root.add_child(t)


# --- Conteúdo -----------------------------------------------------------------------------------

func refresh() -> void:
	if _root == null:
		return
	# As regras vêm antes: a largura de cada uma depende do que está escrito nela.
	if _tiles.has("comp"):
		_tiles.comp.value = Show.comp_name(_show.comp) if _loaded else "UFC"
		_tiles.arena.value = Show.arena_name(int(_show.arena))
	if _tiles.has("rounds"):
		_tiles.rounds.value = str(int(_show.rounds))
		_tiles.belt.value = I18n.t("Em jogo" if _show.belt else "Não")
		_tiles.belt.hot = _show.belt
	if _tiles.has("control"):
		for c: Array in CONTROLS:
			if c[0] == _control:
				_tiles.control.value = I18n.t(c[1])
		_tiles.view.value = I18n.t(AppSettings.PLAYER_CAMERAS[AppSettings.player_camera]) if AppSettings.only_3d() else ("3D" if _view == "octagon3d" else "2D")
		_tiles.portal.value = I18n.t(SHOWS[_portal])
	_layout()
	for i in _sides():
		_paint(i)
	_weight.accessibility_name = Matchmaker.division_name(_division)
	_weight.queue_redraw()
	for b: Button in _weight_arrows:
		b.disabled = _any_ready()


func _paint(i: int) -> void:
	var f := _pick[i]
	var w := _world_of(f)
	_wheels[i].locked = _ready_side[i]
	for d: int in [-1, 1]:
		(_arrows[Vector2i(i, d)] as Button).disabled = _ready_side[i]
	_set_badge(i)
	if f == null:
		_names[i].text = ""
		_lines[i].text = ""
		_notes[i].text = ""
		return
	if not _solo:
		var tallest := maxi(_pick[0].height_cm if _pick[0] != null else 0, _pick[1].height_cm if _pick[1] != null else 0)
		for figure: Figure in _figures:
			figure.rival_cm = tallest
	_figures[i].show_athlete(w, f, _ready_side[i])
	if AppSettings.only_3d() and not _ready_side[i]:
		var list := _wheels[i]._list
		var near := []
		for d: int in [1, -1, 2, -2, 3]:
			if list.size() > absi(d) * 2:
				var other: Fighter = list[posmod(_wheels[i].index + d, list.size())]
				near.append([_world_of(other), other])
		_figures[i].warm(near)
	_names[i].text = f.display_name().to_upper()
	_fit_name(i)
	var tag := Roster.tag(f) if f != _guest[i] else ""
	var title := I18n.t("Campeão" if f.sex == "m" else "Campeã") if tag == "C" else tag
	_lines[i].text = "   ".join(PackedStringArray([title, f.record_text(), I18n.t(Styles.short(f.base))]).slice(0 if title != "" else 1))
	_flags[i].code = f.nation
	_flags[i].queue_redraw()
	var note := I18n.t("Nota %d") % Show.rating(f)
	_notes[i].text = (note + "\n" + I18n.t("Pronto!") if _ready_side[i] else note).to_upper()
	_plates[i].accessibility_name = f.display_name()
	_plates[i].queue_redraw()
	if _stats != null:
		_stats.queue_redraw()


func _fit_name(i: int) -> void:
	var l := _names[i]
	# A altura vem da placa: a do próprio nome cresce com a letra anterior.
	var room := _plates[i].size.y * 0.52
	var px := clampi(int(room * 0.80), 24, 42)
	var font := l.get_theme_font(&"font")
	while px > 18 and font.get_string_size(l.text, 0, -1, px).x > l.size.x - 2:
		px -= 1
	l.add_theme_font_size_override(&"font_size", px)
	l.size.y = room
	l.position.y = roundf(4.0 + (room - l.size.y) * 0.5)


func _set_badge(i: int) -> void:
	var org := _orgs[i]
	if String(org.get_meta(&"code", "")) == _org[i] or not _loaded:
		return
	org.set_meta(&"code", _org[i])
	org.accessibility_name = Roster.org_name(_org[i])
	if is_instance_valid(_badges[i]):
		_badges[i].queue_free()
	var badge: Control
	if _org[i] == Roster.FREE:
		badge = Kit.fitted(I18n.t("Livres").to_upper(), 22)
		(badge as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		badge = OrgBadge.make(Promotions.ident_of_name(Roster.world(), Roster.org_name(_org[i]) + " 1"), 40)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.custom_minimum_size = Vector2.ZERO
	_badges[i] = badge
	org.add_child(badge)
	_place_badge(i)


func _place_badge(i: int) -> void:
	if is_instance_valid(_badges[i]):
		_badges[i].size = _orgs[i].size - Vector2(12, 13)
		_badges[i].position = Vector2(6, 5)


# --- Disposição ---------------------------------------------------------------------------------

var _stage := Rect2()
var _head := 66.0


func _put(c: Control, r: Rect2) -> void:
	c.position = r.position.round()
	c.size = r.size.round()


func _layout() -> void:
	var s := _root.size
	if s.x < 50 or s.y < 50:
		return
	var tall := s.x < s.y * 1.05
	var gap := 8.0
	var pad := 12.0 if tall else 18.0
	_head = 66.0 if tall else (58.0 if s.y < 700 else 70.0)
	_put(_back, Rect2(pad - 6, 0, 58, _head))
	_put(_more, Rect2(s.x - pad - 52, 0, 58, _head))
	_title.add_theme_font_size_override(&"font_size", 30 if tall else 34)
	_title.reset_size()
	_put(_title, Rect2(pad + 58, 0, _title.size.x, _head))
	# O peso fica no centro: embaixo do título em pé, na mesma faixa deitado.
	var ww := minf(s.x - 2 * pad - 132, 380.0)
	var wy := _head + 4 if tall else 0.0
	var wh := 60.0 if tall else _head
	var middle := s.x * 0.5
	_put(_weight, Rect2(middle - ww * 0.5, wy, ww, wh))
	_put(_weight_arrows[0], Rect2(middle - ww * 0.5 - 62, wy, 62, wh))
	_put(_weight_arrows[1], Rect2(middle + ww * 0.5, wy, 62, wh))
	var top := wy + wh + 6 if tall else _head + 6
	# Regras e botão principal.
	var bottom := s.y - 10.0
	var hint := not tall and s.y >= 690.0 and (not OS.has_feature("mobile") or not Input.get_connected_joypads().is_empty())
	_hint.visible = hint
	if hint:
		_put(_hint, Rect2(0, s.y - 34, s.x, 28))
		bottom = s.y - 44.0
	var tiles := _tiles.values()
	if tall:
		_put(_start_button, Rect2(pad, bottom - 76, s.x - 2 * pad, 76))
		bottom -= 76 + gap
		var cols := 2 if tiles.size() > 2 else maxi(1, tiles.size())
		var cw := (s.x - 2 * pad - gap * (cols - 1)) / cols
		var rows := ceili(tiles.size() / float(cols))
		var y := bottom - rows * 66.0 - maxi(0, rows - 1) * 6.0
		for k in tiles.size():
			# A última, sozinha na linha, ocupa a largura toda.
			var wide := s.x - 2 * pad if k == tiles.size() - 1 and k % cols == 0 else cw
			_put(tiles[k], Rect2(pad + (k % cols) * (cw + gap), y + int(k / float(cols)) * 72.0, wide, 66))
		if rows > 0:
			bottom = y - gap
	else:
		var h := 68.0 if s.y < 700 else 76.0
		var bw := clampf(s.x * 0.18, 186.0, 300.0)
		_put(_start_button, Rect2(s.x - pad - bw, bottom - h, bw, h))
		var cw := (s.x - 2 * pad - bw - gap * tiles.size()) / maxi(1, tiles.size())
		if tiles.size() < 4:
			cw = minf(cw, 260.0)
		# Cada regra pede a largura do próprio texto: "Apresentação" e "T-Mobile Arena" não cabem
		# no mesmo espaço que "Rounds".
		var asked := 0.0
		for t: Tile in tiles:
			asked += t.need()
		var x := pad
		for t: Tile in tiles:
			var tw := t.need() * cw * tiles.size() / maxf(asked, 1.0)
			_put(t, Rect2(x, bottom - h, tw, h))
			x += tw + gap
		bottom -= h + gap
	_stage = Rect2(0, top, s.x, bottom - top)
	_layout_stage(tall, pad)
	_root.queue_redraw()


func _layout_stage(tall: bool, pad: float) -> void:
	var st := _stage
	var mid := st.size.x * 0.5
	var tile := clampf(st.size.y * 0.17, 96.0, 108.0) if tall else clampf(st.size.y * 0.235, 100.0, 158.0)
	var arrow := 0.0 if tall else 50.0
	var hole := 62.0 if tall else tile * 0.62 + arrow * 2
	var org_h := 60.0
	var plate_h := 92.0 if tall else clampf(st.size.y * 0.16, 78.0, 104.0)
	var columns := []
	if _solo:
		var x := st.size.x * (0.50 if tall else 0.40)
		columns = [x]
	else:
		columns = [mid - hole * 0.5 - tile, mid + hole * 0.5]
	var wheel_top := st.position.y + org_h + 6
	var wheel_h := st.size.y - org_h - 6 - (plate_h + 8 if tall else 0.0)
	var center := wheel_top + wheel_h * 0.5
	for i in _sides():
		var x: float = columns[i]
		_put(_orgs[i], Rect2(x, st.position.y, tile, org_h))
		_place_badge(i)
		_put(_wheels[i], Rect2(x, wheel_top, tile, wheel_h))
		for d: int in [-1, 1]:
			var b: Button = _arrows[Vector2i(i, d)]
			b.visible = not tall
			_put(b, Rect2(x - arrow - 1 if d < 0 else x + tile + 1, center - 38, arrow, 76))
	_vs.add_theme_font_size_override(&"font_size", 44 if tall else int(tile * 0.46))
	_put(_vs, Rect2(mid - hole * 0.5, center - 40, hole, 80))
	_put(_floor, st)
	# Corpos: da margem até a coluna, com a perna saindo por trás da placa.
	for i in _sides():
		var left := 0.0 if i == 0 else float(columns[1]) + tile + arrow
		var right := float(columns[0]) - arrow if i == 0 else st.size.x
		var plate: Rect2
		if tall:
			var half := (st.size.x - 2 * pad - 8) * (1.0 if _solo else 0.5)
			plate = Rect2(pad + i * (half + 8), st.end.y - plate_h, half, plate_h)
		else:
			plate = Rect2(left + pad if i == 0 else left + 4, st.end.y - plate_h, right - left - pad - 4, plate_h)
		_put(_plates[i], plate)
		var fw := maxf(right - left, 60.0)
		var fh := (st.size.y - plate_h * 0.35) * (1.0 if tall else 1.12)
		var fy := 2.0
		if not tall and _figures[i].faceoff:
			fh = clampf(fw * 2.05, fh, st.size.y * 1.54)
			fy -= fh * .05
		_put(_figures[i], Rect2(left, fy, fw, fh))
		var flag_w := 40.0
		var lean := plate_h * 0.17
		var inner := plate.size.x - 2.0 * lean - 26.0
		var name_h := plate_h * 0.52
		_put(_flags[i], Rect2(lean + 8 if i == 0 else plate.size.x - lean - 18 - flag_w, plate_h * 0.66 - 6, flag_w, 27))
		_put(_names[i], Rect2(lean + 13 if i == 0 else lean + 8, 4, inner, name_h))
		_put(_lines[i], Rect2(lean + 9 + (flag_w + 8 if i == 0 else 0.0), plate_h * 0.55, inner - flag_w - 8, plate_h * 0.40))
		_fit_name(i)
		_notes[i].add_theme_font_size_override(&"font_size", 30 if tall else 36)
		_notes[i].vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		_put(_notes[i], Rect2(plate.position.x + 10, plate.position.y - 106, plate.size.x - 20, 98))
	if _solo:
		var x := float(columns[0]) + tile + (14.0 if tall else arrow + 26.0)
		_put(_stats, Rect2(x, st.position.y, st.size.x - x - pad, st.size.y - (plate_h + 10 if tall else 0.0)))


# --- Desenho ------------------------------------------------------------------------------------

func _draw_scene() -> void:
	var s := _root.size
	var tex: Texture2D = BACK
	var k := maxf(s.x / tex.get_width(), s.y / tex.get_height())
	var crop := s / k
	_root.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, s), Rect2((tex.get_size() - crop) * Vector2(0.5, 0.4), crop), Color(0.34, 0.35, 0.40))
	# Luz do canto de cada um, some na direção do centro.
	for i in _sides():
		var edge := 0.0 if i == 0 else s.x
		var glow: Color = TINTS[i]
		var far := s.x * (0.42 if i == 0 else 0.58)
		_root.draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(far, 0), Vector2(far, s.y), Vector2(edge, s.y)]),
			PackedColorArray([Color(glow, 0.34), Color(glow, 0.0), Color(glow, 0.0), Color(glow, 0.20)]))
	_root.draw_rect(Rect2(0, _stage.end.y, s.x, s.y - _stage.end.y), Color("#0A0B0FEE"))


func _draw_veil(veil: Control) -> void:
	var s := veil.size
	# Faixa do título, inclinada como a abertura da transmissão.
	var end := minf(_title.position.x + _title.size.x + 46.0, s.x)
	veil.draw_rect(Rect2(0, 0, s.x, _head), Color("#0A0B0FF0"))
	veil.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(end, 0), Vector2(end - _head * 0.42, _head), Vector2(0, _head)]), Color("#B90D22"))
	veil.draw_colored_polygon(PackedVector2Array([Vector2(end + 8, 0), Vector2(end + 18, 0), Vector2(end + 18 - _head * 0.42, _head), Vector2(end + 8 - _head * 0.42, _head)]), RED)
	# O pé da cena escurece para a placa e a nota lerem por cima do corpo.
	var y := _stage.end.y - _stage.size.y * 0.34
	var dark := Color("#06070AD8")
	var clear := Color("#06070A00")
	veil.draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(s.x, y), Vector2(s.x, _stage.end.y), Vector2(0, _stage.end.y)]),
		PackedColorArray([clear, clear, dark, dark]))


func _draw_weight() -> void:
	var s := _weight.size
	var id := Matchmaker.division_short(_division).to_upper()
	var kg := Fmt.kg(float(DataDB.division(_division).limit_kg))
	if _weight.has_focus() or _weight.is_hovered():
		_weight.draw_rect(Rect2(Vector2(0, 5), s - Vector2(0, 10)), Color("#FFFFFF1C"))
	var big := Fonts.condensed(760)
	var small := Fonts.ui(620, 90)
	var px := 33
	var gap := 12.0
	var kw := small.get_string_size(kg, 0, -1, 21).x
	while px > 20 and big.get_string_size(id, 0, -1, px).x + kw + gap > s.x - 8:
		px -= 1
	var wide := big.get_string_size(id, 0, -1, px).x
	var x := (s.x - wide - gap - kw) * 0.5
	var y := s.y * 0.5 + px * 0.36
	_weight.draw_string(big, Vector2(x, y), id, 0, -1, px, Color.WHITE)
	_weight.draw_string(small, Vector2(x + wide + gap, y), kg, 0, -1, 21, Color("#C9CDD6"))


func _draw_plate(plate: Button, i: int) -> void:
	var s := plate.size
	var k := s.y * 0.17
	var base := Color("#A90C1E") if i == 0 else Color("#1B4EA3")
	if plate.is_hovered() or plate.has_focus():
		base = base.lightened(0.10)
	var shape := PackedVector2Array([Vector2(k, 0), Vector2(s.x, 0), Vector2(s.x - k, s.y), Vector2(0, s.y)])
	plate.draw_polygon(shape, PackedColorArray([base, base, base.darkened(0.45), base.darkened(0.45)]))
	var edge := GOLD if _ready_side[i] else Color(1, 1, 1, 0.55)
	plate.draw_line(Vector2(k, 1), Vector2(s.x, 1), edge, 3.0)
	if plate.has_focus():
		shape.append(shape[0])
		plate.draw_polyline(shape, Color.WHITE, 2.0, true)


func _draw_stats() -> void:
	var f := _pick[0]
	if f == null:
		return
	var s := _stats.size
	var big := Fonts.condensed(760)
	var small := Fonts.ui(620, 90)
	var rows: Array = Compare.STATS
	var step := minf((s.y - 60.0) / rows.size(), 84.0)
	var px := 21 if s.x < 260 else 25
	var y := (s.y - step * rows.size() - 40.0) * 0.5
	var facts := "%s   %s" % [Fmt.height(f.height_cm), I18n.t(Styles.short(f.base))]
	_stats.draw_string(small, Vector2(0, y + 20), facts, 0, s.x, 21, Color("#C9CDD6"))
	y += 40.0
	for row: Array in rows:
		var value := f.avg(row[1])
		_stats.draw_string(small, Vector2(0, y + 22), I18n.t(row[0]), 0, s.x - 50, px - 2, Color.WHITE)
		_stats.draw_string(big, Vector2(0, y + 23), str(roundi(value)), HORIZONTAL_ALIGNMENT_RIGHT, s.x, px + 4, GOLD)
		_stats.draw_rect(Rect2(0, y + 32, s.x, 9), Color(1, 1, 1, 0.16))
		_stats.draw_rect(Rect2(0, y + 32, s.x * clampf(value * 0.01, 0.0, 1.0), 9), RED)
		y += step


# --- Controle e teclado -------------------------------------------------------------------------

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
			_: return
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_PAGEUP: _turn_weight(-1)
			KEY_PAGEDOWN: _turn_weight(1)
			KEY_C: _compare()
			KEY_R: _random_focus()
			_: return
	else:
		return
	get_viewport().set_input_as_handled()


## Sorteia o lado que está sendo escolhido. Fora das colunas, os dois.
func _random_focus() -> void:
	for i in _sides():
		if _wheels[i].has_focus():
			_random(i)
			return
	_shuffle()
