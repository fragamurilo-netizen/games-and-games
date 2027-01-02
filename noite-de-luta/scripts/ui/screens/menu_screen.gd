extends BaseScreen
## Tela inicial: um cartaz de luta. A foto é do 3D do próprio jogo; embaixo, as linhas do programa, da luta
## principal (continuar ou lutar) às preliminares (os outros modos) e à letra miúda. Uma fita só: a da vez.
## Na primeira vez que aparece depois de o app abrir, a abertura passa por cima.

## A abertura só toca uma vez por vez que o app abre.
static var opened := false
## Sem carreira salva, cada volta ao menu mostra outra foto.
static var _turn := -1

const Kit := preload("res://scripts/ui/pc/pc_kit.gd")
const TV := preload("res://scripts/ui/components/menu_tv.gd")
const ModesPath := "res://scripts/ui/modes/mode_cards.gd"

## Tamanho de cada linha do cartaz: a principal, as preliminares e a letra miúda.
enum Rank { MAIN, CARD, PRINT }

## Rodapé da versão deitada: a letra miúda e, no computador, a frase da linha e os botões.
const FOOT := 76

var _selected := 0
var _entries: Array[Button] = []
var _desktop := false
var _photo: InkPhoto


func setup(p: Dictionary) -> void:
	super.setup(p)
	show_top = false
	show_nav = false
	fit_content = false
	intro_enabled = false
	_desktop = UIManager.main != null and UIManager.main.desktop != null
	for edge in ["top", "bottom", "left", "right"]:
		_margin_node.add_theme_constant_override("margin_" + edge, 0)
	scroll().resized.connect(_fit_height)


func _new() -> void:
	var slot := GameManager.free_slot()
	if slot > 0:
		UIManager.push("new_career", {"slot": slot})
	else:
		_slots_sheet(true)


func _slot() -> Dictionary:
	if not GameManager.has_career():
		var last := AppSettings.last_slot
		if not GameManager.slot_used(last):
			for n in range(1, GameManager.SLOTS + 1):
				if GameManager.slot_used(n):
					last = n
					break
		GameManager.use_slot(last, false)
	return GameManager.save_summary() if GameManager.has_save() else {}


## O programa da noite. Cada linha: chave, nome, foto, tamanho, ação e uma frase (só no computador).
func lines(save: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var add := func(key: String, title: String, art: String, rank: Rank, go: Callable, note := ""):
		out.append({"key": key, "title": I18n.t(title), "art": art, "rank": rank, "go": go, "note": note})
	if not save.is_empty():
		var role := String(save.get("role", ""))
		add.call("continuar", "Continuar", {"atleta": "carreira", "presidente": "noite"}.get(role, "torneio"), Rank.MAIN, _open_slot.bind(GameManager.slot), _save_line(save))
	add.call("luta", "Luta rápida", "luta", Rank.MAIN, UIManager.push.bind("quick_fight"), I18n.t("Escolha os atletas, as regras e o seu córner."))
	add.call("carreira", "Carreira", "carreira", Rank.MAIN if save.is_empty() else Rank.CARD, _new if save.is_empty() else _slots_sheet,
		I18n.t("Atleta") + ", " + I18n.t("Empresário").to_lower() + ", " + I18n.t("Presidente").to_lower())
	add.call("campanha", "Campanha", "campanha", Rank.CARD, UIManager.push.bind("campaign"), I18n.t("Do circuito regional à defesa do cinturão."))
	add.call("torneio", "Torneio", "torneio", Rank.CARD, UIManager.push.bind("cup"), I18n.t("Uma chave, um cinturão."))
	add.call("arcade", "Arcade", "arcade", Rank.CARD, UIManager.push.bind("arcade"), I18n.t("Suba a torre, um rival por andar, até o campeão."))
	add.call("noite", "Noite de lutas", "noite", Rank.CARD, UIManager.push.bind("fight_night"), I18n.t("Monte o card e lute a noite inteira."))
	add.call("boxe", "Boxe", "boxe", Rank.CARD, UIManager.push.bind("boxing"), I18n.t("Entre no ringue e dispute o cinturão."))
	# Modos que outras partes do jogo oferecem (lutas históricas, defesas de cinturão).
	if ResourceLoader.exists(ModesPath):
		for m: Dictionary in load(ModesPath).call("cards"):
			var going := String(m.get("resume", ""))
			add.call(String(m.key), String(m.title), String(m.key), Rank.CARD, m.open, going if going != "" else String(m.get("sub", "")))
	var print_ := func(key: String, title: String, go: Callable):
		out.append({"key": key, "title": I18n.t(title), "art": "", "rank": Rank.PRINT, "go": go, "note": ""})
	print_.call("opcoes", "Opções", UIManager.push.bind("settings"))
	print_.call("assistir", "Assistir", UIManager.push.bind("menu", {"tv": true}))
	if not save.is_empty() or Promotions.licensed():
		print_.call("atletas", "Atletas", _search_athletes)
	if "workshop" in UIManager.SCREENS:
		print_.call("oficina", "Oficina", UIManager.push.bind("workshop"))
	else:
		if Promotions.licensed():
			print_.call("editor", "Editor", UIManager.push.bind("world_editor"))
		print_.call("mods", "Mods", UIManager.push.bind("mods"))
	print_.call("creditos", "Créditos", UIManager.push.bind("credits"))
	return out


func refresh() -> void:
	if params.get("tv", false):
		_program()
		return
	var root := reset()
	root.add_theme_constant_override(&"separation", 0)
	_entries.clear()
	var all := lines(_slot())
	var view := UILayout.viewport
	if view.x >= 1000 and view.x > view.y * 1.2 or UILayout.is_short() and view.x > view.y:
		_landscape(root, all)
	else:
		_portrait(root, all)
	_fit_height.call_deferred()


## Celular em pé e tablet em pé: a foto em cima, rasgada, e o programa embaixo, com a fita por cima do rasgo.
func _portrait(root: Control, all: Array[Dictionary]) -> void:
	var view := UILayout.viewport
	var gutter := 24 if view.x < 760 else roundi(view.x * 0.06)
	var tight := view.y < 1150
	var main_px := clampi(roundi(view.x * (0.145 if tight else 0.158)), 78, 138)
	var poster := Control.new()
	poster.size_flags_vertical = Control.SIZE_EXPAND_FILL
	poster.custom_minimum_size.y = 250
	root.add_child(poster)
	_photo = InkPhoto.new()
	_photo.torn = Vector4(0, 0, 0, 34)
	_photo.roof = 190.0
	poster.add_child(_photo)
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# A foto passa por baixo da primeira linha.
	_photo.offset_bottom = roundf(main_px * 0.42)
	_first_art(all[0])
	_masthead(poster, gutter)
	var board := UIKit.vbox(0)
	_rows(board, all, main_px, roundi(main_px * 0.54))
	var small := UIKit.flow(0)
	small.add_theme_constant_override(&"h_separation", 30)
	for it in all:
		if it.rank == Rank.PRINT and it.key != "opcoes":
			small.add_child(_fine(it))
	board.add_child(UIKit.gap(10))
	board.add_child(small)
	root.add_child(UIKit.margin(board, gutter, 0, gutter, 10 if tight else 20))


## Celular deitado, tablet deitado e a janela do computador: o programa na coluna da esquerda e a foto, rasgada
## do lado, ocupando o resto.
func _landscape(root: Control, all: Array[Dictionary]) -> void:
	var view := UILayout.viewport
	var short := view.y < 620
	var gutter := roundi(view.x * 0.042)
	var column := roundi(clampf(view.x * 0.37, 380, 720))
	var page := Control.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.custom_minimum_size.y = 360
	root.add_child(page)
	_photo = InkPhoto.new()
	_photo.torn = Vector4(46, 0, 0, 30)
	_photo.drift = _desktop
	page.add_child(_photo)
	_photo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_photo.offset_left = gutter + column + 6
	_photo.offset_bottom = -54 if short else -FOOT
	_first_art(all[0])
	var side := UIKit.vbox(0)
	page.add_child(side)
	side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	side.offset_left = gutter
	side.offset_right = gutter + column
	side.offset_top = 14 if short else 30
	side.offset_bottom = -12 if short else -16
	side.add_child(Kit.wordmark(30 if short else 40))
	side.add_child(UIKit.spacer())
	var cards := 0
	for it in all:
		cards += 1 if it.rank == Rank.CARD else 0
	# A altura livre manda no tamanho: duas linhas grandes, as preliminares de duas em duas e a letra miúda.
	var free := view.y - (118 if short else 196)
	var main_px := clampi(roundi(free / (2.0 * 1.06 + ceili(cards * 0.5) * 0.66 + 0.5)), 44, 132)
	_rows(side, all, main_px, roundi(main_px * 0.56))
	side.add_child(UIKit.spacer())
	# A letra miúda corre por baixo da foto: não pode alargar a coluna.
	var small := UIKit.hbox(24 if short else 30)
	page.add_child(small)
	small.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	small.offset_left = gutter
	small.offset_top = -52 if short else -FOOT + 2
	small.offset_bottom = -6
	for it in all:
		if it.rank == Rank.PRINT:
			small.add_child(_fine(it))
	if _desktop:
		small.add_child(_fine({"key": "sair", "title": I18n.t("Sair"), "go": _exit_game}))
	side.add_child(UIKit.gap(46 if short else FOOT - 20))


## As linhas grandes uma por linha; as preliminares de duas em duas, cada uma com a largura que o nome pede.
## Em número ímpar, o nome mais comprido fica com uma linha só para ele.
func _rows(into: Container, all: Array[Dictionary], main_px: int, card_px: int) -> void:
	var grid: Array = []
	var cards: Array[PosterButton] = []
	for it in all:
		if it.rank == Rank.PRINT:
			continue
		var b := PosterButton.make(it.title, main_px if it.rank == Rank.MAIN else card_px, it.go, _entries.is_empty())
		b.name = String(it.key).capitalize().replace(" ", "")
		b.set_meta(&"art", it.art)
		b.set_meta(&"note", it.note)
		_track(b)
		if it.rank == Rank.CARD:
			cards.append(b)
			continue
		into.add_child(b)
		grid.append([b])
		if it.key == "continuar" and not _desktop:
			var who := UIKit.colored(it.note, UIColors.MUTED, "Meta")
			who.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			into.add_child(who)
	if not cards.is_empty():
		into.add_child(UIKit.gap(roundi(card_px * 0.18)))
	var alone: PosterButton = null
	if cards.size() % 2 == 1:
		alone = cards[0]
		for b in cards:
			if b.natural_width() > alone.natural_width():
				alone = b
		cards.erase(alone)
		cards.append(alone)
	var line: HBoxContainer = null
	for b in cards:
		if line == null or b == alone or line.get_child_count() >= 2 or line.get_child(0) == alone:
			line = UIKit.hbox(roundi(card_px * 0.62))
			into.add_child(line)
			grid.append([])
		b.size_flags_stretch_ratio = b.natural_width() + card_px * 0.4
		line.add_child(b)
		grid[-1].append(b)
	_wire(grid)


## Teclado e controle: cima e baixo andam de linha em linha; os lados, dentro da linha.
func _wire(grid: Array) -> void:
	for r in grid.size():
		var row: Array = grid[r]
		for c in row.size():
			var b: Button = row[c]
			if r > 0:
				b.focus_neighbor_top = b.get_path_to(grid[r - 1][mini(c, grid[r - 1].size() - 1)])
			if r + 1 < grid.size():
				b.focus_neighbor_bottom = b.get_path_to(grid[r + 1][mini(c, grid[r + 1].size() - 1)])
			if c > 0:
				b.focus_neighbor_left = b.get_path_to(row[c - 1])
			if c + 1 < row.size():
				b.focus_neighbor_right = b.get_path_to(row[c + 1])


func _fine(it: Dictionary) -> Button:
	var b := UIKit.button(it.title, "TextButton", it.go)
	b.name = String(it.key).capitalize()
	b.custom_minimum_size.y = 60 if UILayout.viewport.y >= 620 else 46
	return b


## No toque não há linha escolhida: a foto muda a cada visita. Com teclado, controle ou ponteiro, é a da linha.
func _first_art(it: Dictionary) -> void:
	if MenuShots.own():
		_show_art(MenuShots.OWN)
		return
	if _desktop:
		_show_art(String(it.art))
		return
	if _turn < 0:
		_turn = MenuShots.KEYS.find(String(it.art))
	_show_art(MenuShots.KEYS[posmod(_turn, MenuShots.KEYS.size())])


func _show_art(key: String) -> void:
	if _photo != null and key != "":
		_photo.paste(MenuShots.photo(key), MenuShots.focus(key), true, MenuShots.zoom(key))


func _track(b: Button) -> void:
	var idx := _entries.size()
	_entries.append(b)
	b.focus_entered.connect(func(): _selected = idx)


func _focus_item() -> void:
	if is_visible_in_tree() and not UIManager.has_modal() and _selected < _entries.size():
		_entries[_selected].grab_focus()


## A marca e as Opções, por cima da foto.
func _masthead(over: Control, gutter: int) -> void:
	var row := UIKit.hbox(12)
	over.add_child(row)
	row.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	row.offset_left = gutter
	row.offset_right = -gutter + 12
	row.offset_top = 8
	row.offset_bottom = 74
	row.add_child(Kit.wordmark(38))
	row.add_child(UIKit.spacer())
	var gear := UIKit.icon_button("gear", UIManager.push.bind("settings"), I18n.t("Opções"))
	gear.name = "Opcoes"
	row.add_child(gear)


## Três lutas prontas para assistir, controlar ou comandar do córner.
func _program() -> void:
	var root := reset()
	_entries.clear()
	root.add_theme_constant_override("separation", 0)
	var vertical := UILayout.viewport.x < 1000 or UILayout.viewport.x < UILayout.viewport.y
	var gutter := 24 if vertical else roundi(UILayout.viewport.x * 0.042)
	var head := UIKit.hbox(8)
	head.custom_minimum_size.y = 76
	head.add_child(UIKit.icon_button("back", UIManager.back, I18n.t("Voltar")))
	var title := PosterLabel.make(I18n.t("Assistir"), 46, UIColors.TEXT, 90.0)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	root.add_child(UIKit.margin(head, gutter - 12, 0, gutter, 0))
	var station := TV.new().setup(vertical, int(params.get("program", 0)), func(i: int): params["program"] = i)
	var margin := UIKit.margin(station, gutter, 6, gutter, 18)
	margin.size_flags_vertical = Kit.WIDE
	root.add_child(margin)
	if _desktop:
		var play := station.find_child("PCDefault", true, false) as Button
		play.grab_focus.call_deferred()
	_fit_height.call_deferred()


func _exit_game() -> void:
	GameManager.flush()
	get_tree().quit()


func on_show() -> void:
	# As lutas fora da carreira trocam os nomes das ligas pelos do mundo escolhido em Opções.
	if GameManager.world != null:
		RealWorld.sync(GameManager.world)
	UIManager.read_rosters()
	if _desktop:
		refresh()
		return
	_turn += 1 if opened and _turn >= 0 else 0
	super.on_show()
	if opened:
		return
	opened = true
	if not AppSettings.intro or not Anim.on() or UIManager.main == null:
		return
	UIManager.main.modal_host.add_child(IntroOverlay.new())


## O conteúdo ocupa pelo menos a altura da tela, para o cartaz encher a página.
func _fit_height() -> void:
	var sc := scroll()
	var c := content()
	if sc == null or c == null or _margin_node == null:
		return
	var pad := _margin_node.get_theme_constant(&"margin_top") + _margin_node.get_theme_constant(&"margin_bottom")
	c.custom_minimum_size.y = maxf(0.0, sc.size.y - pad)


func _search_athletes() -> void:
	if GameManager.has_save():
		_open_slot(GameManager.slot, true)
	else:
		UIManager.push("world_editor", {"search": true})


func _open_slot(n: int, search := false) -> void:
	var before := GameManager.slot
	# O espaço só vira o "Continuar" depois de a carreira abrir de verdade.
	GameManager.use_slot(n, false)
	# Carreira longa leva um instante para abrir em celular fraco: o aviso aparece antes.
	await UIManager.busy(I18n.t("Abrindo a carreira…"), "", "abrir")
	if await GameManager.load_save_async():
		GameManager.use_slot(n)
		await UIManager.screens_ready()
		UIManager.goto("hub")
		UIManager.busy_done()
		if search:
			UIManager.push("secoes", {"athletes": true})
	else:
		GameManager.use_slot(before, false)
		UIManager.busy_done()
		UIManager.toast(I18n.t("Não foi possível abrir esta carreira. O arquivo dela continua guardado."), UIColors.RED)


static func _save_role(meta: Dictionary) -> String:
	match String(meta.get("role", "")):
		"atleta": return I18n.t("Atleta")
		"presidente": return I18n.t("Presidente")
	return I18n.t("Empresário")


static func _save_line(meta: Dictionary) -> String:
	return "%s, %s" % [String(meta.get("team", "")), GameWorld.week_short(int(meta.get("week", 0)))]


## Os três espaços de carreira: tocar num ocupado abre a carreira; num vazio, começa uma nova ali.
## Com `replace` (os três ocupados e o jogador quer outra), tocar num ocupado começa a nova no lugar
## dele, depois de confirmar.
func _slots_sheet(replace: bool = false) -> void:
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 560
	v.add_child(UIKit.label("No lugar de qual?" if replace else "Carreira", "Screen"))
	var rows: Array = []
	for n in range(1, GameManager.SLOTS + 1):
		var meta := GameManager.slot_summary(n)
		var k := n
		if meta.is_empty():
			rows.append(UIKit.menu_row("", "Nova carreira", "", func():
				UIManager.close_modal()
				UIManager.push("new_career", {"slot": k})))
			continue
		var sub := "%s, %s" % [_save_role(meta), GameWorld.week_short(int(meta.get("week", 0)))]
		var team := String(meta.get("team", ""))
		if replace:
			rows.append(UIKit.menu_row("", team, sub, func():
				UIManager.close_modal()
				UIManager.confirm("Começar no lugar de %s?" % team, "%s será apagada quando a nova carreira começar. Não dá para desfazer." % team, "Começar nova", func(): UIManager.push("new_career", {"slot": k}))))
		else:
			rows.append(UIKit.menu_row("", team, sub, func():
				UIManager.close_modal()
				_open_slot(k)))
	v.add_child(UIKit.menu_group(rows))
	if not replace and GameManager.free_slot() < 0:
		v.add_child(UIKit.button("Nova carreira", "InkButton", func():
			UIManager.close_modal()
			_slots_sheet(true)))
	UIManager.show_modal(v, true)
