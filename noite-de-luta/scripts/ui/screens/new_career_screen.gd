extends BaseScreen
## Nova carreira: o papel (empresário de uma academia, como no LEATHER, ou presidente da
## organização de elite), o nome, o país, as cores e o caixa inicial. Nos dois papéis o mundo é o
## mesmo e anda sozinho; o papel é o jeito de participar dele.

const NATIONS := ["BRA", "USA", "POR", "ENG", "IRL", "MEX", "ARG", "POL", "RUS", "JPN", "AUS", "CAN", "FRA", "ESP"]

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
## "livre" (montar a academia ou a liga do zero) ou "cenario" (um início pronto com objetivo).
var _mode := "livre"
## Mundo real (1.77): os lutadores, as academias e as organizações de verdade (RealWorld).
var _real := false
var _download_photos := false
var _name_edit: LineEdit
var _rng := RandomNumberGenerator.new()


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Nova carreira"
	show_nav = false
	_rng.randomize()
	# O nome vai para um campo de texto, que não é traduzido sozinho: já nasce no idioma do jogo.
	_name = I18n.t(_name)


func refresh() -> void:
	var c := reset()
	c.add_child(UIKit.segment([["livre", "Carreira livre"], ["cenario", "Cenário"]], _mode, func(k: String):
		_mode = k
		refresh()))
	if _mode == "cenario":
		_scenarios(c)
		return
	var pres := _role == "presidente"
	c.add_child(UIKit.segment([["empresario", "Empresário"], ["presidente", "Presidente"]], _role, func(k: String):
		if k == _role:
			return
		_role = k
		_name = I18n.t("Liga Global de Combate" if k == "presidente" else "Equipe Nova Era")
		_funds = 1
		refresh()))
	c.add_child(UIKit.segment([["ficticio", "Mundo fictício"], ["real", "Mundo real"]], "real" if _real else "ficticio", func(k: String):
		_real = k == "real"
		refresh()))
	if _real:
		c.add_child(UIKit.label(I18n.t("%d lutadores de verdade no topo das categorias, com academias e organizações reais.") % RealWorld.count(), "Small", true))
		c.add_child(UIKit.segment([["local", I18n.t("Retratos locais")], ["web", I18n.t("Baixar fotos")]], "web" if _download_photos else "local", func(k: String):
			_download_photos = k == "web"
			refresh()))
		if _download_photos:
			c.add_child(UIKit.label(I18n.t("Busca no UFC e na Wikipédia ao começar. Usa internet e mantém as fotos da galeria."), "Small", true))
	c.add_child(UIKit.label("Dono de uma academia: contrata, treina, aceita lutas e leva alguém até o cinturão." if not pres else "Presidente da liga de elite: marca as noites, monta os cards, decide quem disputa o cinturão e cuida das contas.", "Small", true))
	var ufc := pres and _ufc and Promotions.licensed()
	if pres and Promotions.licensed():
		c.add_child(UIKit.segment([["ufc", "Comandar o UFC"], ["nova", "Criar uma organização"]], "ufc" if _ufc else "nova", func(k: String):
			_ufc = k == "ufc"
			_funds = 1
			refresh()))
	if ufc:
		_ufc_block(c)
		return
	var cities: Array = DataDB.cities(_nation)
	if _city == "" or not cities.slice(0, 10).any(func(x: Array) -> bool: return String(x[0]) == _city):
		_city = String((cities[0] as Array)[0]) if not cities.is_empty() else ""
		_arena_follow()
	if _arena == "":
		_arena_follow()
	# Prévia: o selo e o nome como vão aparecer na barra.
	var prev := UIKit.card("CardHighlight", UITokens.S2)
	var ph := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.custom_minimum_size = Vector2(96, 96)
	badge.team = _preview_team()
	ph.add_child(badge)
	var pv := UIKit.vbox(2)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var nm := UIKit.label(_name, "Section")
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	pv.add_child(nm)
	pv.add_child(UIKit.label("%s · %s" % [_city, DataDB.nation_name(_nation)], "Small"))
	var al: Label = null
	if pres:
		al = UIKit.label(_arena, "Small")
		al.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		pv.add_child(al)
	ph.add_child(pv)
	prev.add_child(ph)
	var dice := UIKit.button("Sortear tudo", "GhostButton", _roll_all, "swap")
	prev.add_child(dice)
	c.add_child(UIKit.card_panel(prev))
	# Nome
	c.add_child(UIKit.section_header("Nome da academia" if not pres else "Nome da organização", "Sortear", func():
		_roll_name()
		refresh()))
	_name_edit = LineEdit.new()
	_name_edit.text = _name
	_name_edit.max_length = IdentityGen.MAX_NAME
	_name_edit.custom_minimum_size.y = UITokens.H_BUTTON
	_name_edit.text_changed.connect(func(t: String):
		_name = t.strip_edges()
		nm.text = _name
		badge.team = _preview_team())
	c.add_child(_name_edit)
	# País
	c.add_child(UIKit.section_header("País da academia" if not pres else "País da sede", "Sortear", func():
		_roll_place()
		refresh()))
	var fl := UIKit.flow(8)
	var g := ButtonGroup.new()
	for code: String in NATIONS:
		fl.add_child(UIKit.chip(DataDB.nation_name(code), code == _nation, g, func():
			_nation = code
			_city = ""
			refresh()))
	c.add_child(fl)
	# Cidade (a sede, para o presidente)
	c.add_child(UIKit.section_header("Cidade" if not pres else "Cidade da sede", "Sortear", func():
		_roll_city()
		refresh()))
	var cf := UIKit.flow(8)
	var g2 := ButtonGroup.new()
	for i in mini(cities.size(), 10):
		var cn := String((cities[i] as Array)[0])
		cf.add_child(UIKit.chip(cn, cn == _city, g2, func():
			_city = cn
			_arena_follow()
			refresh()))
	c.add_child(cf)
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
	# Escudo: formato, desenho e cores
	c.add_child(UIKit.section_header("Logo", "Sortear", func():
		_roll_crest()
		refresh()))
	c.add_child(UIKit.label("Moldura", "Caps"))
	var sg := _swatch_grid(6)
	var cur_style := GymLogo.styles_for(_preview_team()).find(GymLogo.style_of(_preview_team()))
	for i in GymLogo.styles_for(_preview_team()).size():
		var t := _preview_team()
		t.logo_style = i
		var idx := i
		sg.add_child(_swatch(t, i == cur_style, 64, func():
			_style = idx
			refresh()))
	c.add_child(sg)
	# A organização do presidente usa a marca de liga (a sigla), sem símbolo de academia.
	if not pres:
		c.add_child(UIKit.label("Símbolo", "Caps"))
		var pg := _swatch_grid(8)
		var cur_icon := GymLogo.ICONS.find(GymLogo.icon_of(_preview_team()))
		for i in GymLogo.ICONS.size():
			var t2 := _preview_team()
			t2.logo_icon = i
			t2.logo_style = GymLogo.STYLES.find("mascote")
			var idx2 := i
			var sw := _swatch(t2, i == cur_icon, 56, func():
				_icon = idx2
				refresh())
			sw.tooltip_text = I18n.t(String(GymLogo.ICON_NAMES[GymLogo.ICONS[i]]))
			pg.add_child(sw)
		c.add_child(pg)
	var ch := UIKit.hbox(8)
	var cl := UIKit.label("Cores", "Caps")
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ch.add_child(cl)
	ch.add_child(UIKit.button("Inverter", "TextButton", func():
		var tmp := _c1
		_c1 = _c2
		_c2 = tmp
		refresh()))
	c.add_child(ch)
	var grid := _swatch_grid(8)
	for i in WorldGenerator.TEAM_COLORS.size():
		var pair: Array = WorldGenerator.TEAM_COLORS[i]
		var t3 := Team.new()
		t3.color1 = Color(String(pair[0]))
		t3.color2 = Color(String(pair[1]))
		t3.crest_shape = _shape
		t3.crest_pattern = _pattern
		t3.logo_style = _style
		t3.kind = _preview_team().kind
		t3.short = _preview_team().short
		t3.logo_icon = GymLogo.ICONS.find(GymLogo.icon_of(_preview_team()))
		var on := t3.color1 == _c1 and t3.color2 == _c2
		grid.add_child(_swatch(t3, on, 56, func():
			_c1 = t3.color1
			_c2 = t3.color2
			refresh()))
	c.add_child(grid)
	# Caixa inicial
	c.add_child(UIKit.section_header("Caixa inicial"))
	if pres:
		c.add_child(UIKit.segment([["0", "US$ 6 mi"], ["1", "US$ 12 mi"], ["2", "US$ 25 mi"]], str(_funds), func(k: String):
			_funds = int(k)))
		c.add_child(UIKit.label("Padrão: US$ 12 mi.", "Small", true))
	else:
		c.add_child(UIKit.segment([["0", "US$ 100 mil"], ["1", "US$ 250 mil"], ["2", "US$ 500 mil"]], str(_funds), func(k: String):
			_funds = int(k)))
		c.add_child(UIKit.label("Padrão: US$ 250 mil.", "Small", true))
	c.add_child(UIKit.section_header("Primeiros passos"))
	c.add_child(UIKit.segment([["1", "Ligado"], ["0", "Desligado"]], "1" if _tutorial else "0", func(k: String):
		_tutorial = k == "1"))
	c.add_child(UIKit.label("Seis passos no Início. Dá para pular.", "Small", true))
	var f := footer()
	UIKit.clear(f)
	f.add_child(UIKit.button("Fundar a academia" if not pres else "Assumir a organização", "PrimaryButton", _start))


## Presidente do UFC: o cartão da organização (logo oficial, Las Vegas), caixa e primeiros passos.
func _ufc_block(c: VBoxContainer) -> void:
	var prev := UIKit.card("CardHighlight", UITokens.S2)
	var ph := UIKit.hbox(UITokens.S3)
	var badge := TeamBadge.new()
	badge.custom_minimum_size = Vector2(96, 96)
	badge.team = _ufc_team()
	ph.add_child(badge)
	var pv := UIKit.vbox(2)
	pv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pv.add_child(UIKit.label("UFC", "Section"))
	pv.add_child(UIKit.label("Las Vegas · %s" % DataDB.nation_name("USA"), "Small"))
	pv.add_child(UIKit.label("UFC APEX", "Small"))
	ph.add_child(pv)
	prev.add_child(ph)
	prev.add_child(UIKit.label("A maior organização do mundo, com a numeração de verdade dos eventos. Você é o novo presidente.", "Small", true))
	c.add_child(UIKit.card_panel(prev))
	c.add_child(UIKit.section_header("Caixa inicial"))
	c.add_child(UIKit.segment([["0", "US$ 25 mi"], ["1", "US$ 50 mi"], ["2", "US$ 100 mi"]], str(_funds), func(k: String):
		_funds = int(k)))
	c.add_child(UIKit.section_header("Primeiros passos"))
	c.add_child(UIKit.segment([["1", "Ligado"], ["0", "Desligado"]], "1" if _tutorial else "0", func(k: String):
		_tutorial = k == "1"))
	var f := footer()
	UIKit.clear(f)
	f.add_child(UIKit.button("Assumir o UFC", "PrimaryButton", _start))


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
	UIManager.toast("Criando o mundo do MMA…")
	await get_tree().process_frame
	await get_tree().process_frame
	GameManager.use_slot(int(params.get("slot", GameManager.slot)))
	GameManager.delete_save()
	var w := Scenarios.new_world(id, int(Time.get_unix_time_from_system()) % 100000)
	Tutorial.start(w, false)
	GameManager.start_career(w)
	await UIManager.screens_ready()
	UIManager.goto("hub")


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
	t.short = WorldGenerator.short_of(_name if _name != "" else "Equipe")
	return t


func _swatch_grid(cols: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = cols
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	return grid


## Botão com um selo dentro (formato, desenho ou par de cores).
func _swatch(t: Team, on: bool, px: int, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.toggle_mode = true
	b.button_pressed = on
	b.theme_type_variation = "ChipButton"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sw := TeamBadge.new()
	sw.team = t
	sw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sw.offset_left = 6
	sw.offset_top = 6
	sw.offset_right = -6
	sw.offset_bottom = -6
	b.add_child(sw)
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		cb.call())
	return b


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
	var cities: Array = DataDB.cities(_nation).slice(0, 10)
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
	_style = _rng.randi_range(0, GymLogo.STYLES.size() - 1)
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


func _start() -> void:
	if _role == "presidente" and _ufc and Promotions.licensed():
		UIManager.toast("Criando o mundo do MMA…")
		await get_tree().process_frame
		await get_tree().process_frame
		GameManager.use_slot(int(params.get("slot", GameManager.slot)))
		GameManager.delete_save()
		var sv := int(Time.get_unix_time_from_system()) % 100000
		RealWorld.pending = _real
		var wu := Org.new_career("UFC", "UFC", "USA", Color("#D20A0A"), Color("#0B0B0D"), Org.UFC_FUNDS[_funds], sv, "Las Vegas", "UFC APEX", true)
		Tutorial.start(wu, _tutorial)
		GameManager.start_career(wu)
		_start_photos()
		await UIManager.screens_ready()
		UIManager.goto("hub")
		return
	if _name.length() < 3:
		UIManager.toast("Dê um nome à %s." % ("organização" if _role == "presidente" else "academia"), UIColors.RED)
		return
	if _arena.length() < 3:
		_arena = IdentityGen.default_arena(_city)
	UIManager.toast("Criando o mundo do MMA…")
	await get_tree().process_frame
	await get_tree().process_frame
	# O espaço que o menu escolheu (um vazio, ou o que o jogador mandou trocar).
	GameManager.use_slot(int(params.get("slot", GameManager.slot)))
	GameManager.delete_save()
	var seed_v := int(Time.get_unix_time_from_system()) % 100000
	var w: GameWorld
	RealWorld.pending = _real
	if _role == "presidente":
		w = Org.new_career(_name, "", _nation, _c1, _c2, Org.START_FUNDS[_funds], seed_v, _city, _arena)
	else:
		w = Career.new_career(_name, "", _nation, _city, _c1, _c2, Career.START_FUNDS[_funds], seed_v)
	var t := w.user_team()
	t.crest_shape = _shape
	t.crest_pattern = _pattern
	t.logo_style = _style
	t.logo_icon = _icon
	Tutorial.start(w, _tutorial)
	GameManager.start_career(w)
	_start_photos()
	await UIManager.screens_ready()
	UIManager.goto("hub")
