extends BaseScreen
## Nova carreira em dois passos: a parede com os papéis (empresário de uma academia, presidente de uma liga ou atleta) e,
## para os dois primeiros, a casa: nome, cidade, logo e caixa. O mundo é o mesmo e anda sozinho; o papel é o jeito de
## participar dele.

const NATIONS := ["BRA", "USA", "POR", "ENG", "IRL", "MEX", "ARG", "POL", "RUS", "JPN", "AUS", "CAN", "FRA", "ESP"]

const LogoStudio := preload("res://scripts/ui/components/logo_studio.gd")

const ROLES := [
	["empresario", "Empresário", "academia", "Uma academia, os atletas e o corner"],
	["presidente", "Presidente", "arena", "Os cards, os contratos e a liga"],
	["atleta", "Atleta", "passarela", "Uma carreira inteira dentro do octógono"]]

## O segundo passo: a casa do papel escolhido.
var _setup_team := false
var _page := "sede"
var _short := ""
var _roles := {}
var _role := "empresario"
var _name := "Equipe Nova Era"
var _nation := "BRA"
var _city := ""
## Arena da casa (presidente). "default": "Arena <cidade>"; "random": sorteada; "typed": digitada.
var _arena := ""
var _arena_kind := "default"
var _c1 := Color(String(WorldGenerator.TEAM_COLORS[0][0]))
var _c2 := Color(String(WorldGenerator.TEAM_COLORS[0][1]))
var _shape := 0
var _pattern := 0
## Logo (1.50): moldura e símbolo (-1 = o símbolo que o nome pede).
var _style := 1
var _icon := -1
var _art := {}
var _funds := 1
var _tutorial := true
## Presidente: assumir o próprio UFC (licenciado) em vez de uma liga inventada (1.50).
var _ufc := true
var _dana := true
## "livre" (montar a academia ou a liga do zero) ou "cenario" (um início pronto com objetivo).
var _mode := "livre"
## Mundo real (1.77): os lutadores, as academias e as organizações de verdade (RealWorld).
var _real := AppSettings.world_real
var _download_photos := false
var _name_edit: LineEdit
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_nav = false
	max_content_width = 1510
	_rng.randomize()
	# O nome vai para um campo de texto, que não é traduzido sozinho: já nasce no idioma do jogo.
	_name = I18n.t(_name)
	_art = LogoDesign.suggest(LogoArt.who(_preview_team()), 1, 0)[0]


func _pick_world(k: String) -> void:
	_real = k == "real"
	AppSettings.world_real = _real
	AppSettings.save_settings()
	WorldEditorBase.invalidate()
	GameManager.rev += 1
	refresh()


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S3)
	if _setup_team:
		screen_title = I18n.t("Atleta") if _role == "atleta" else I18n.t("Sua liga") if _role == "presidente" else I18n.t("Sua academia")
		if _page == "marca":
			screen_title = I18n.t("Logo")
		UIManager.refresh_chrome()
		_house(c)
		return
	screen_title = I18n.t("Nova carreira")
	UIManager.refresh_chrome()
	sections([["livre", "Carreira livre"], ["cenario", "Cenários"]], _mode, func(k: String):
		_mode = k
		refresh())
	if _mode == "cenario":
		_scenarios(c)
		return
	var wall := _wall(ROLES.map(func(r: Array) -> CoverPoster:
		return _tile(I18n.t(r[1]), r[2], I18n.t(r[3]), _take_role.bind(String(r[0])))), 0 if Edition.store else 2 if _real else 1)
	wall.get_child(0).find_child("Tap", true, false).name = "PCDefault"
	c.add_child(wall)
	var world_rows := OptionList.new()
	if not Edition.store:
		world_rows.add(OptionRow.pick(I18n.t("Mundo"), [["ficticio", I18n.t("Fictício")], ["real", I18n.t("Real")]], "real" if _real else "ficticio", _pick_world, I18n.t("UFC, PFL, ONE e as outras ligas") if _real else I18n.t("VANTA, SCL, KAI e as outras ligas")))
	if _real:
		world_rows.add(OptionRow.pick(I18n.t("Rosto dos atletas"), [[false, I18n.t("Do jogo")], [true, I18n.t("Baixar fotos")]], _download_photos, func(web: bool):
			_download_photos = web))
	c.add_child(world_rows)


## Os cartazes de uma escolha: em pé, um embaixo do outro; deitado e no computador, lado a lado.
func _wall(tiles: Array, rows := 0) -> Control:
	var side := UILayout.side_by_side()
	var box: BoxContainer = UIKit.hbox(UITokens.S3) if side else UIKit.vbox(UITokens.S2)
	for p: Control in tiles:
		p.custom_minimum_size.y = clampf(HubKit.free_height(true) - 20.0 - rows * 62.0, 210.0, 700.0) if side else clampf((UILayout.viewport.y - 330.0 - rows * 70.0) / tiles.size(), 190.0, 330.0)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(p)
	return box


func _tile(title: String, shot: String, low: String, go: Callable) -> CoverPoster:
	var p := CoverPoster.make(title, shot, low)
	p.open(go)
	p.find_child("Tap", true, false).accessibility_name = title
	return p


## O atleta escolhe quem ele é na tela seguinte; os outros papéis montam a casa.
func _take_role(k: String) -> void:
	if k != _role:
		_change_role(k)
	_setup_team = true
	scroll_to_top()
	refresh()


func _select_role() -> void:
	_setup_team = false
	_mode = "livre"
	scroll_to_top()
	refresh()


## Voltar desfaz um passo antes de sair da criação.
func editor_back() -> bool:
	if _setup_team and _page == "marca":
		_page = "sede"
		refresh()
		return true
	if _setup_team:
		_select_role()
		return true
	return false


# --- A casa ------------------------------------------------------------------------------

func _house(c: VBoxContainer) -> void:
	if _role == "atleta":
		_debut(c)
		return
	var pres := _role == "presidente"
	var licensed := not _real or Promotions.licensed()
	if pres and _ufc and licensed:
		_top_league()
		return
	var cities: Array = DataDB.cities(_nation)
	if _city == "" or not cities.any(func(x: Array) -> bool: return String(x[0]) == _city):
		_city = String((cities[0] as Array)[0]) if not cities.is_empty() else ""
		_arena_follow()
	if _arena == "":
		_arena_follow()
	if _page == "marca":
		var studio := LogoStudio.new()
		studio.configure(_preview_team(), _use_design)
		c.add_child(studio)
		DuelSheet.answers(footer(), [[I18n.t("Usar este logo"), "PrimaryButton", func(): editor_back()]])
		return
	_headquarters(pres, licensed, cities)
	_go_button(I18n.t("Assumir a liga") if pres else I18n.t("Fundar a academia"))


## O atleta começa como um amador criado agora ou entra na pele de alguém que já luta.
func _debut(c: VBoxContainer) -> void:
	hide_footer()
	var wall := _wall([
		_tile(I18n.t("Começar do zero"), "academia", I18n.t("Um amador com o nome e o corpo que você der"), func():
			UIManager.push("athlete_create", {"slot": int(params.get("slot", GameManager.slot)), "real": _real, "photos": _real and _download_photos})),
		_tile(I18n.t("Assumir um atleta"), "octogono", I18n.t("Um lutador que já está no mundo"), _start)])
	wall.get_child(0).find_child("Tap", true, false).name = "PCDefault"
	c.add_child(wall)


func _go_button(words: String) -> void:
	DuelSheet.answers(footer(), [[words, "PrimaryButton", _start]])
	footer().find_children("*", "Button", true, false)[-1].name = "PCDefault"


## A capa da casa: a academia ou a arena na foto, o nome e a cidade na folha e o logo num canto. Muda enquanto se digita.
class House extends CoverPoster:
	var _badge := TeamBadge.new()

	static func of_team(t: Team, key: String) -> House:
		var p := House.new()
		p.foot = "-"
		p._shot = key
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p._make()
		p._badge.position = Vector2(18, 22)
		p._badge.size = Vector2(118, 130)
		p._badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(p._badge)
		p.show_team(t)
		return p

	func show_team(t: Team) -> void:
		_badge.team = t
		title = t.name
		foot = "%s, %s" % [t.city, I18n.t(DataDB.nation_name(t.nation))]
		if _type != null:
			_type.queue_redraw()


func _headquarters(pres: bool, licensed: bool, cities: Array) -> void:
	var plate := House.of_team(_preview_team(), "arena" if pres else "academia")
	plate.custom_minimum_size.y = clampf(HubKit.free_height() - 110.0, 240.0, 620.0) if UILayout.side_by_side() else clampf(UILayout.viewport.y * 0.3, 260.0, 420.0)
	var head := UIKit.vbox(UITokens.S2)
	head.add_child(plate)
	head.add_child(HubKit.tapes([[I18n.t("Sortear tudo"), "GhostButton", _roll_all], [I18n.t("Mudar o logo"), "InkButton", func():
		_page = "marca"
		scroll_to_top()
		refresh()]]))
	var c := beside(head, 0.9)
	_name_edit = _field(_name, IdentityGen.MAX_NAME, I18n.t("Nome da liga") if pres else I18n.t("Nome da academia"))
	var initials := _field(_short, 4, _preview_team().short)
	initials.accessibility_name = I18n.t("Sigla")
	initials.size_flags_horizontal = Control.SIZE_FILL
	initials.custom_minimum_size.x = 124
	initials.text_changed.connect(func(value: String):
		_short = value.strip_edges().to_upper().substr(0, 4)
		plate.show_team(_preview_team()))
	_name_edit.text_changed.connect(func(t: String):
		_name = t.strip_edges()
		initials.placeholder_text = WorldGenerator.short_of(_name)
		plate.show_team(_preview_team()))
	var names := UIKit.hbox(UITokens.S1)
	names.add_child(_name_edit)
	names.add_child(initials)
	c.add_child(names)
	if pres:
		var ae := _field(_arena, 32, I18n.t("Arena da casa"))
		ae.text_changed.connect(func(t: String):
			_arena = t.strip_edges()
			_arena_kind = "typed")
		c.add_child(ae)
	var list := OptionList.new()
	if pres and licensed:
		list.add(_league_row())
	var nations: Array = NATIONS.duplicate()
	for code: String in DataDB.fight_nations():
		if not nations.has(code) and not DataDB.cities(code).is_empty():
			nations.append(code)
	nations.sort_custom(func(a: String, b: String) -> bool: return I18n.t(DataDB.nation_name(a)).naturalnocasecmp_to(I18n.t(DataDB.nation_name(b))) < 0)
	list.add(OptionRow.go(I18n.t("País"), func():
		PickSheet.open("País", nations.map(func(code: String) -> Array: return [code, I18n.t(DataDB.nation_name(code))]), _nation, func(code: String):
			_nation = code
			_city = ""
			refresh()), "", I18n.t(DataDB.nation_name(_nation))))
	list.add(OptionRow.go(I18n.t("Cidade"), func():
		PickSheet.open("Cidade", cities.map(func(item: Array) -> Array: return [String(item[0]), String(item[0])]), _city, func(city: String):
			_city = city
			_arena_follow()
			refresh()), "", _city))
	_money(list, ["US$ 6 mi", "US$ 12 mi", "US$ 25 mi"] if pres else ["US$ 100 mil", "US$ 250 mil", "US$ 500 mil"], not pres)
	c.add_child(list)


func _field(text: String, most: int, prompt: String) -> LineEdit:
	var e := LineEdit.new()
	e.text = text
	e.max_length = most
	e.placeholder_text = prompt
	e.accessibility_name = prompt
	e.custom_minimum_size.y = UITokens.H_BUTTON
	e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return e


## Com quanto se começa e o que já se deve; o guia dos primeiros passos.
func _money(list: OptionList, amounts: Array, loan: bool) -> void:
	var at := func(i: int) -> String: return I18n.t("Dívida de %s") % _owed(i) if loan else ""
	list.add(OptionRow.pick(I18n.t("Caixa"), range(3).map(func(i: int) -> Array: return [i, amounts[i]]), _funds, func(i: int):
		_funds = i
		if loan:
			refresh(), at.call(_funds)))
	list.add(OptionRow.toggle(I18n.t("Guia dos primeiros passos"), _tutorial, func(on: bool): _tutorial = on))


## O que a casa deve no nível de caixa escolhido.
func _owed(level: int) -> String:
	var deal: Dictionary = Career.House.LOANS[level]
	return I18n.t("%s em %d parcelas") % [Fmt.money(float(deal.left)), int(deal.n)]


func _league_row() -> OptionRow:
	return OptionRow.pick(I18n.t("Liga"), [[true, "UFC" if _real else "VANTA"], [false, I18n.t("Criar a minha")]], _ufc, func(top: bool):
		_ufc = top
		_funds = 1
		refresh())


## Presidente da maior liga: a capa dela, quem assina como presidente e o caixa.
func _top_league() -> void:
	var p := CoverPoster.make("UFC" if _real else "VANTA", "arena", "Las Vegas, %s" % ("UFC APEX" if _real else "VANTA Forum"))
	p.custom_minimum_size.y = clampf(HubKit.free_height() - 20.0, 260.0, 680.0) if UILayout.side_by_side() else 470.0
	var c := beside(p, 1.0)
	var list := OptionList.new()
	list.add(_league_row())
	if _real:
		list.add(OptionRow.pick(I18n.t("Presidente"), [[true, "Dana White"], [false, I18n.t("Eu mesmo")]], _dana, func(on: bool): _dana = on))
	_money(list, ["US$ 25 mi", "US$ 50 mi", "US$ 100 mi"], false)
	c.add_child(list)
	_go_button(I18n.t("Assumir o UFC") if _real else I18n.t("Assumir a VANTA"))


## A troca de papel não descarta uma sede, sigla ou paleta já montada.
func _change_role(k: String) -> void:
	_roles[_role] = {"team":_preview_team(), "funds":_funds, "short":_short,
		"arena":_arena, "arena_kind":_arena_kind}
	_role = k
	_page = "sede"
	if _roles.has(k):
		var saved: Dictionary = _roles[k]
		var team: Team = saved.team
		_name = team.name
		_nation = team.nation
		_city = team.city
		_shape = team.crest_shape
		_pattern = team.crest_pattern
		_arena = String(saved.arena)
		_arena_kind = String(saved.arena_kind)
		_short = String(saved.short)
		_funds = int(saved.funds)
		_use_design(team)
	else:
		_arena = ""
		_arena_kind = "default"
		_name = I18n.t("Liga Global de Combate" if k == "presidente" else "Equipe Nova Era")
		_short = ""
		_funds = 1
		_style = 1
		_icon = -1
		_art = LogoDesign.suggest(LogoArt.who(_preview_team()), 1, 0)[0]


func _use_design(t: Team) -> void:
	_style = t.logo_style
	_icon = t.logo_icon
	_art = t.logo_art
	_c1 = t.color1
	_c2 = t.color2


## Inícios prontos com uma meta e um prazo. O cartaz traz a meta; tocar conta a história e começa.
func _scenarios(c: VBoxContainer) -> void:
	var got := Scenarios.medals()
	var shots := {"vermelho": "academia", "promessa": "octogono", "liga": "arena"}
	var lows := {"liga": I18n.t("60 de prestígio em 4 anos, sem ficar no vermelho")}
	c.add_child(_wall(Scenarios.ORDER.map(func(id: String) -> CoverPoster:
		var p := _tile(I18n.t(String(Scenarios.info(id)["name"])), shots[id], lows.get(id, I18n.t(Scenarios.goal(id)).trim_suffix(".")), _brief.bind(id))
		if got.has(id):
			var won := PosterLabel.make(I18n.t("Medalha em %s") % Fmt.plural(int(got[id]), "semana", "semanas"), 30, UIColors.GOLD, 92.0)
			won.position = Vector2(20, 18)
			p.add_child(won)
		return p)))
	hide_footer()


func _brief(id: String) -> void:
	var d := Scenarios.info(id)
	var v := UIKit.vbox(UITokens.S3)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.label(String(d["name"]), "Title", true))
	v.add_child(UIKit.label(String(d["blurb"]), "", true))
	v.add_child(DuelSheet.facts([
		[I18n.t("Papel"), I18n.t("Presidente") if String(d["role"]) == "presidente" else I18n.t("Empresário")],
		[I18n.t("Meta"), I18n.t(Scenarios.goal(id)).trim_suffix(".")]]))
	v.add_child(UIKit.button("Começar", "PrimaryButton", func():
		UIManager.close_modal()
		_start_scenario(id)))
	UIManager.show_modal(v, true)


func _start_scenario(id: String) -> void:
	if _creating:
		return
	_creating = true
	await UIManager.busy(I18n.t("Criando o mundo do MMA…"), I18n.t("São milhares de atletas, com história, equipe e rosto. Só acontece uma vez por carreira."), "criar")
	UIManager.hold_screens(true)
	var seed_v := int(Time.get_unix_time_from_system()) % 100000
	var w: GameWorld
	var thread := Thread.new()
	if DisplayServer.get_name() != "headless" and thread.start(Scenarios.new_world.bind(id, seed_v)) == OK:
		await _follow(thread)
		w = thread.wait_to_finish()
	else:
		w = Scenarios.new_world(id, seed_v)
	UIManager.hold_screens(false)
	if w == null:
		_creating = false
		UIManager.busy_done()
		UIManager.toast(I18n.t("Não foi possível montar a carreira."), UIColors.RED)
		return
	# O save antigo do espaço só sai quando o mundo novo já existe.
	GameManager.use_slot(int(params.get("slot", GameManager.slot)))
	GameManager.delete_save()
	Tutorial.start(w, false)
	GameManager.start_career(w)
	await UIManager.screens_ready()
	UIManager.busy_done()
	UIManager.goto("hub")


## Enquanto a thread cria o mundo, o aviso diz em que parte a criação está.
func _follow(thread: Thread) -> void:
	var shown := -1
	while thread.is_alive():
		if WorldGenerator.stage != shown:
			shown = WorldGenerator.stage
			UIManager.busy_text(I18n.t(WorldGenerator.STAGES[clampi(shown, 0, WorldGenerator.STAGES.size() - 1)]))
		await get_tree().process_frame


func _preview_team() -> Team:
	var t := Team.new()
	t.color1 = _c1
	t.color2 = _c2
	t.crest_shape = _shape
	t.crest_pattern = _pattern
	t.logo_style = _style
	t.logo_icon = _icon
	t.logo_art = _art
	if _role == "presidente":
		t.kind = "organizacao"
	t.name = _name
	t.nation = _nation
	t.city = _city
	t.short = _short if _short != "" else WorldGenerator.short_of(_name if _name != "" else "Equipe")
	return t


# --- Sorteios ----------------------------------------------------------------------------------

func _roll_all() -> void:
	Sfx.click()
	_roll_place()
	_roll_name()
	_roll_crest()
	if _role == "presidente":
		_arena = IdentityGen.arena_name(_rng, _city, _name, _arena)
		_arena_kind = "random"
	refresh()


func _roll_name() -> void:
	_short = ""
	if _role == "presidente":
		_name = IdentityGen.org_name(_rng, _name)
	else:
		_name = IdentityGen.academy_name(_rng, "", _name)


func _roll_place() -> void:
	var others: Array = NATIONS.filter(func(x: String) -> bool: return x != _nation)
	_nation = String(others[_rng.randi_range(0, others.size() - 1)])
	_city = ""
	_roll_city()


func _roll_city() -> void:
	var cities: Array = DataDB.cities(_nation)
	if cities.is_empty():
		return
	var pick := _city
	for _i in 8:
		pick = String((cities[_rng.randi_range(0, cities.size() - 1)] as Array)[0])
		if pick != _city or cities.size() == 1:
			break
	_city = pick
	_arena_follow()


func _roll_crest() -> void:
	var cr := IdentityGen.crest(_rng)
	_shape = int(cr[0])
	_pattern = int(cr[1])
	_style = _rng.randi_range(0, GymLogo.styles_for(_preview_team()).size() - 1)
	_icon = _rng.randi_range(-1, GymLogo.ICONS.size() - 1)
	var cc := IdentityGen.colors(_rng)
	_c1 = cc[0]
	_c2 = cc[1]
	_art = LogoDesign.suggest(LogoArt.who(_preview_team()), 1, _rng.randi())[0]


## A arena acompanha a cidade enquanto o jogador não digitou outro nome.
func _arena_follow() -> void:
	match _arena_kind:
		"typed":
			return
		"random":
			_arena = IdentityGen.arena_name(_rng, _city, _name)
		_:
			_arena = IdentityGen.default_arena(_city)


func _start_photos() -> void:
	if _real and _download_photos and not RealPhotoFetcher.running():
		RealPhotoFetcher.start(get_tree())


## A simulação monta o universo fora da thread da interface. A tarefa
## recebe apenas dados, sem ler a árvore de controles durante a geração.
static func _make_world(config: Dictionary) -> GameWorld:
	MirrorWorld.pending = not config.real
	RealWorld.pending = true
	if config.role == "atleta":
		return WorldGenerator.generate(config.seed)
	if config.top:
		var org_name := "UFC" if config.real else "VANTA"
		return Org.new_career(org_name, org_name, "USA", Color("#D20A0A" if config.real else "#18D9D0"),
			Color("#0B0B0D" if config.real else "#07172F"), Org.UFC_FUNDS[config.funds], config.seed,
			"Las Vegas", "UFC APEX" if config.real else "VANTA Forum", true, bool(config.get("dana", true)))
	if config.role == "presidente":
		return Org.new_career(config.name, config.short, config.nation, config.c1, config.c2,
			Org.START_FUNDS[config.funds], config.seed, config.city, config.arena)
	var w := Career.new_career(config.name, config.short, config.nation, config.city, config.c1, config.c2,
		Career.START_FUNDS[config.funds], config.seed)
	Career.House.begin(w, config.funds)
	return w


var _creating := false


func _start() -> void:
	if _creating:
		return
	var top := _role == "presidente" and _ufc and (not _real or Promotions.licensed())
	if not top and _role != "atleta" and _name.length() < 3:
		UIManager.toast("Dê um nome à %s." % ("organização" if _role == "presidente" else "academia"), UIColors.RED)
		return
	if _arena.length() < 3:
		_arena = IdentityGen.default_arena(_city)
	var config := {"dana": _dana, "role": _role, "real": _real, "top": top, "name": _name, "short": _short, "nation": _nation,
		"city": _city, "arena": _arena, "c1": _c1, "c2": _c2, "funds": _funds, "seed": int(Time.get_unix_time_from_system()) % 100000}
	_creating = true
	await UIManager.busy(I18n.t("Criando o mundo do MMA…"), I18n.t("São milhares de atletas, com história, equipe e rosto. Só acontece uma vez por carreira."), "criar")
	UIManager.hold_screens(true)
	var w: GameWorld
	var thread := Thread.new()
	if DisplayServer.get_name() != "headless" and thread.start(_make_world.bind(config)) == OK:
		await _follow(thread)
		w = thread.wait_to_finish()
		UIManager.busy_text(I18n.t(WorldGenerator.STAGES[WorldGenerator.STAGES.size() - 1]))
		await get_tree().process_frame
	else:
		w = _make_world(config)
	UIManager.hold_screens(false)
	if w == null:
		RealWorld.pending = false
		MirrorWorld.pending = false
		RealWorld.sync(GameManager.world)
		_creating = false
		UIManager.busy_done()
		UIManager.toast("Não foi possível montar a carreira.", UIColors.RED)
		return
	if _role == "atleta":
		_creating = false
		UIManager.busy_done()
		UIManager.push("athlete_select", {"draft":w, "slot":int(params.get("slot", GameManager.slot)), "photos":_real and _download_photos})
		return
	if not top:
		var t := w.user_team()
		t.crest_shape = _shape
		t.crest_pattern = _pattern
		t.logo_style = _style
		t.logo_icon = _icon
		t.logo_art = _art
	Tutorial.start(w, _tutorial)
	GameManager.use_slot(int(params.get("slot", GameManager.slot)))
	GameManager.start_career(w)
	_start_photos()
	await UIManager.screens_ready()
	UIManager.busy_done()
	UIManager.goto("hub")
