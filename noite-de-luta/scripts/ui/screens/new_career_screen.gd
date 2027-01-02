extends BaseScreen
## Nova carreira: o papel (empresário de uma academia, como no LEATHER, ou presidente da
## organização de elite), o nome, o país, as cores e o caixa inicial. Nos dois papéis o mundo é o
## mesmo e anda sozinho; o papel é o jeito de participar dele.

const NATIONS := ["BRA", "USA", "POR", "ENG", "IRL", "MEX", "ARG", "POL", "RUS", "JPN", "AUS", "CAN", "FRA", "ESP"]

const MenuArt := preload("res://scripts/ui/components/menu_art.gd")
const LogoStudio := preload("res://scripts/ui/components/logo_studio.gd")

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
var _athlete_filter := "all"
## Modo Atleta: "zero" preenche a ficha de matrícula de um amador; "assumir" escolhe alguém do mundo.
var _athlete_path := "zero"
var _name_edit: LineEdit
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Nova carreira"
	show_nav = false
	_rng.randomize()
	# O nome vai para um campo de texto, que não é traduzido sozinho: já nasce no idioma do jogo.
	_name = I18n.t(_name)


func _pick_world(k: String) -> void:
	_real = k == "real"
	AppSettings.world_real = _real
	AppSettings.save_settings()
	WorldEditorBase.invalidate()
	GameManager.rev += 1
	refresh()


func refresh() -> void:
	var c := reset()
	c.add_theme_constant_override(&"separation", UITokens.S2)
	# A escolha fica à esquerda da ficha em janelas largas. O estúdio usa toda a largura.
	var details := c
	if _mode == "livre" and _page != "marca" and UILayout.viewport.x >= 1120:
		var split := UIKit.hbox(UITokens.S4)
		c.add_child(split)
		c = UIKit.vbox(UITokens.S2)
		details = UIKit.vbox(UITokens.S2)
		for column: Control in [c, details]:
			column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			split.add_child(column)
	sections([["livre", "Carreira livre"], ["cenario", "Cenário"]], _mode, func(k: String):
		_mode = k
		refresh(), c)
	if _mode == "cenario":
		_scenarios(c)
		return
	var pres := _role == "presidente"
	c.add_child(MenuArt.roles(_role, func(k: String):
		if k == _role:
			return
		_change_role(k)
		refresh()))
	var description := I18n.t("Contrate atletas, treine a equipe e dispute o cinturão.")
	if _role == "atleta":
		description = I18n.t("Viva a carreira de um lutador: academia, família, camp, pesagem e luta.")
	if pres:
		description = I18n.t("Monte os cards, escolha os desafiantes e cuide das contas.")
	c.add_child(UIKit.label(description, "Small", true))
	if not Edition.store:
		c.add_child(UIKit.segment([["ficticio", "Mundo fictício"], ["real", "Mundo real"]], "real" if _real else "ficticio", _pick_world))
	if _real:
		c.add_child(UIKit.setting("Retratos", UIKit.segment([["local", I18n.t("Do jogo")], ["web", I18n.t("Baixar fotos")]], "web" if _download_photos else "local", func(k: String):
			_download_photos = k == "web"
			refresh())))
		if _download_photos:
			c.add_child(UIKit.label(I18n.t("Usa internet e preserva suas fotos."), "Small", true))
		if Promotions.licensed():
			c.add_child(UIKit.button("Consultar elenco do UFC", "GhostButton", UIManager.push.bind("ufc_roster"), "users"))
	if _role == "atleta":
		var route := UIKit.card("Card")
		route.add_child(UIKit.label("Ponto de partida", "Section"))
		route.add_child(UIKit.option_grid([["zero", "Começar do zero"], ["assumir", "Assumir um atleta"]], _athlete_path, func(key: String):
			_athlete_path = key
			refresh()))
		if _athlete_path == "zero":
			route.add_child(UIKit.label(I18n.t("Um amador de 18 a 24 anos, com o nome, o corpo e a história que você escrever. Do primeiro Interclubes ao cinturão."), "Small", true))
			details.add_child(UIKit.card_panel(route))
			footer().add_child(UIKit.button("Preencher a ficha", "PrimaryButton", func():
				UIManager.push("athlete_create", {"slot": int(params.get("slot", GameManager.slot)), "real": _real, "photos": _real and _download_photos}), "glove"))
			return
		var paths := [["all","Elenco completo"],["young","Até 23 anos"],["champ","Campeões"],["free","Sem luta marcada"]]
		route.add_child(UIKit.option_grid(paths,_athlete_filter,func(key: String):
			_athlete_filter = key
			refresh()))
		var guide := {"all":"Assuma a carreira de um atleta. As lutas já agendadas continuam valendo.",
			"young":"Construa o cartel de um jovem e busque um contrato nas grandes ligas.",
			"champ":"Comece no topo e prepare sua próxima defesa de cinturão.",
			"free":"Escolha alguém disponível para negociar a próxima luta."}
		route.add_child(UIKit.label(guide[_athlete_filter],"Small",true))
		details.add_child(UIKit.card_panel(route))
		footer().add_child(UIKit.button("Escolher atleta", "PrimaryButton", _start, "glove"))
		return
	c = details
	var ufc := pres and _ufc and (not _real or Promotions.licensed())
	if pres and (not _real or Promotions.licensed()):
		c.add_child(UIKit.segment([["ufc", "Comandar o UFC" if _real else "Comandar a VANTA"], ["nova", "Criar uma organização"]], "ufc" if _ufc else "nova", func(k: String):
			_ufc = k == "ufc"
			_funds = 1
			refresh()))
	if ufc:
		_ufc_block(c)
		return
	var cities: Array = DataDB.cities(_nation)
	if _city == "" or not cities.any(func(x: Array) -> bool: return String(x[0]) == _city):
		_city = String((cities[0] as Array)[0]) if not cities.is_empty() else ""
		_arena_follow()
	if _arena == "":
		_arena_follow()
	c.add_child(UIKit.segment([["sede", "Sede"], ["marca", "Logo"], ["caixa", "Início"]], _page, func(k: String):
		_page = k
		refresh()))
	if _page == "marca":
		var studio := LogoStudio.new()
		studio.configure(_preview_team(), _use_design)
		c.add_child(studio)
	else:
		_headquarters(c, pres, cities)
	if _page == "caixa":
		_initial(c, pres)
	var f := footer()
	f.add_child(UIKit.button("Fundar a academia" if not pres else "Assumir a organização", "PrimaryButton", _start))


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


func _use_design(t: Team) -> void:
	_style = t.logo_style
	_icon = t.logo_icon
	_c1 = t.color1
	_c2 = t.color2


func _place_option(values: Array, current: String, nations: bool, cb: Callable) -> OptionButton:
	var field := OptionButton.new()
	field.custom_minimum_size.y = UITokens.H_BUTTON
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.fit_to_longest_item = false
	field.clip_text = true
	for i in values.size():
		var code := String(values[i])
		field.add_item(I18n.t(DataDB.nation_name(code)) if nations else code)
		if code == current:
			field.select(i)
	field.item_selected.connect(func(index: int): cb.call(values[index]))
	return field


func _headquarters(c: VBoxContainer, pres: bool, cities: Array) -> void:
	# Prévia com a mesma sigla e cidade gravadas na carreira.
	var prev := UIKit.card("CardHighlight", UITokens.S2)
	var ph := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.custom_minimum_size = Vector2(108, 108)
	badge.team = _preview_team()
	ph.add_child(badge)
	var pv := UIKit.vbox(2)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := UIKit.label(_name, "Section")
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pv.add_child(nm)
	var place := UIKit.label("%s · %s" % [_city, DataDB.nation_name(_nation)], "Small")
	place.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pv.add_child(place)
	var al: Label = null
	if pres:
		al = UIKit.label(_arena, "Small")
		al.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pv.add_child(al)
	ph.add_child(pv)
	prev.add_child(ph)
	if _page == "sede":
		var dice := UIKit.button("Sortear tudo", "GhostButton", _roll_all, "swap")
		var actions := UIKit.hbox(8)
		dice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(dice)
		var edit := UIKit.button("Editar logo", "GhostButton", func():
			_page = "marca"
			refresh())
		edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(edit)
		prev.add_child(actions)
	c.add_child(UIKit.card_panel(prev))
	if _page != "sede":
		return
	# Nome
	c.add_child(UIKit.section_header("Nome da academia" if not pres else "Nome da organização", "Sortear", func():
		_roll_name()
		refresh()))
	_name_edit = LineEdit.new()
	_name_edit.text = _name
	_name_edit.max_length = IdentityGen.MAX_NAME
	_name_edit.custom_minimum_size.y = UITokens.H_BUTTON
	var initials := LineEdit.new()
	initials.max_length = 4
	initials.text = _short
	initials.placeholder_text = _preview_team().short
	initials.custom_minimum_size.x = 124
	initials.text_changed.connect(func(value: String):
		_short = value.strip_edges().to_upper().substr(0,4)
		badge.team = _preview_team())
	_name_edit.text_changed.connect(func(t: String):
		_name = t.strip_edges()
		nm.text = _name
		initials.placeholder_text = WorldGenerator.short_of(_name)
		badge.team = _preview_team())
	var names := UIKit.hbox(8)
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.add_child(_name_edit)
	names.add_child(initials)
	c.add_child(names)
	c.add_child(UIKit.label("A sigla usa até quatro letras. Deixe em branco para gerar pelo nome.", "Small", true))
	c.add_child(UIKit.section_header("País e cidade", "Sortear", func():
		_roll_place()
		refresh()))
	var places := UIKit.hbox(8)
	var nations: Array = NATIONS.duplicate()
	for code: String in DataDB.fight_nations():
		if not nations.has(code) and not DataDB.cities(code).is_empty():
			nations.append(code)
	nations.sort_custom(func(a: String, b: String): return I18n.t(DataDB.nation_name(a)).naturalnocasecmp_to(I18n.t(DataDB.nation_name(b))) < 0)
	places.add_child(_place_option(nations, _nation, true, func(code: String):
		_nation = code
		_city = ""
		refresh()))
	var choices := cities.map(func(item: Array): return String(item[0]))
	places.add_child(_place_option(choices, _city, false, func(city: String):
		_city = city
		_arena_follow()
		refresh()))
	c.add_child(places)
	if pres:
		c.add_child(UIKit.section_header("Arena da casa", "Sortear", func():
			_arena = IdentityGen.arena_name(_rng, _city, _name, _arena)
			_arena_kind = "random"
			refresh()))
		var ae := LineEdit.new()
		ae.text = _arena
		ae.max_length = 32
		ae.custom_minimum_size.y = UITokens.H_BUTTON
		ae.text_changed.connect(func(t: String):
			_arena = t.strip_edges()
			_arena_kind = "typed"
			al.text = _arena)
		c.add_child(ae)


## O que a casa deve no nível de caixa escolhido.
func _owed() -> String:
	var deal: Dictionary = Career.House.LOANS[_funds]
	return I18n.t("%s em %d parcelas") % [Fmt.money(float(deal.left)), int(deal.n)]


func _initial(c: VBoxContainer, pres: bool) -> void:

	var amounts := [["0", "US$ 6 mi"], ["1", "US$ 12 mi"], ["2", "US$ 25 mi"]] if pres else [["0", "US$ 100 mil"], ["1", "US$ 250 mil"], ["2", "US$ 500 mil"]]
	var owed := UIKit.kv("Dívida herdada", _owed(), UIColors.RED)
	c.add_child(UIKit.setting("Caixa", UIKit.segment(amounts, str(_funds), func(k: String):
		_funds = int(k)
		(owed.get_child(owed.get_child_count() - 1) as Label).text = _owed())))
	if not pres:
		c.add_child(owed)
	else:
		owed.free()
	c.add_child(_first_steps())


func _first_steps() -> Control:
	return UIKit.setting("Guia inicial", UIKit.segment([["1", "Ligado"], ["0", "Desligado"]], "1" if _tutorial else "0", func(k: String):
		_tutorial = k == "1"))


## Presidente do UFC: o cartão da organização (logo oficial, Las Vegas), caixa e primeiros passos.
func _ufc_block(c: VBoxContainer) -> void:
	var prev := UIKit.card("CardHighlight", UITokens.S2)
	var ph := UIKit.hbox(UITokens.S3)
	if _real:
		var badge := TeamBadge.new()
		badge.custom_minimum_size = Vector2(96, 96)
		badge.team = _ufc_team()
		ph.add_child(badge)
	else:
		var badge := TextureRect.new()
		badge.texture = MirrorMarks.texture("ufc", "escuro")
		badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		badge.custom_minimum_size = Vector2(132, 96)
		ph.add_child(badge)
	var pv := UIKit.vbox(2)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(UIKit.label("UFC" if _real else "Vanta World Combat", "Section", true))
	pv.add_child(UIKit.label("Las Vegas · %s" % DataDB.nation_name("USA"), "Small"))
	pv.add_child(UIKit.label("UFC APEX" if _real else "VANTA Forum", "Small"))
	ph.add_child(pv)
	prev.add_child(ph)
	c.add_child(UIKit.card_panel(prev))
	if _real:
		c.add_child(UIKit.setting("Presidente", UIKit.segment([["dana","Dana White"], ["player",I18n.t("Eu mesmo")]], "dana" if _dana else "player", func(k: String):
			_dana = k == "dana")))
	c.add_child(UIKit.setting("Caixa", UIKit.segment([["0", "US$ 25 mi"], ["1", "US$ 50 mi"], ["2", "US$ 100 mi"]], str(_funds), func(k: String):
		_funds = int(k))))
	c.add_child(_first_steps())
	var f := footer()
	UIKit.clear(f)
	f.add_child(UIKit.button("Assumir o UFC" if _real else "Assumir a VANTA", "PrimaryButton", _start))


func _ufc_team() -> Team:
	var t := Team.new()
	t.name = "UFC"
	t.short = "UFC"
	t.is_ufc = true
	t.color1 = Color("#D20A0A")
	t.color2 = Color("#0B0B0D")
	t.city = "Las Vegas"
	t.nation = "USA"
	return t


## Cenários com objetivo (Scenarios): um cartão por cenário, com a meta, o prazo e a medalha
## (se já foi conquistada neste aparelho). "Começar" cria o mundo do cenário no espaço escolhido.
func _scenarios(c: VBoxContainer) -> void:
	var got := Scenarios.medals()
	for id: String in Scenarios.ORDER:
		var d := Scenarios.info(id)
		var card := UIKit.card("Card", UITokens.S1)
		var head := UIKit.hbox(8)
		var k := UIKit.kicker("Presidente" if String(d["role"]) == "presidente" else "Empresário")
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(k)
		if got.has(id):
			head.add_child(UIKit.icon_rect("trophy", 20, UIColors.GOLD))
			head.add_child(UIKit.colored("Medalha em %s" % Fmt.plural(int(got[id]), "semana", "semanas"), UIColors.GOLD, "Caps"))
		card.add_child(head)
		card.add_child(UIKit.label(String(d["name"]), "Section"))
		card.add_child(UIKit.label(String(d["blurb"]), "Small", true))
		card.add_child(UIKit.colored(Scenarios.goal(id), UIColors.ACCENT, "", true))
		var sid := id
		var go := UIKit.button("Começar", "GhostButton", func(): _start_scenario(sid))
		card.add_child(go)
		c.add_child(UIKit.card_panel(card))
	columnize(c, 1, 3)
	UIKit.clear(footer())
	hide_footer()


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
		UIManager.push("athlete_select", {"draft":w, "slot":int(params.get("slot", GameManager.slot)), "photos":_real and _download_photos, "filter":_athlete_filter})
		return
	if not top:
		var t := w.user_team()
		t.crest_shape = _shape
		t.crest_pattern = _pattern
		t.logo_style = _style
		t.logo_icon = _icon
	Tutorial.start(w, _tutorial)
	GameManager.use_slot(int(params.get("slot", GameManager.slot)))
	GameManager.start_career(w)
	_start_photos()
	await UIManager.screens_ready()
	UIManager.busy_done()
	UIManager.goto("hub")
