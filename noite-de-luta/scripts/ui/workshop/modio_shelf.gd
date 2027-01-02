class_name ModioShelf
extends VBoxContainer
## A lista do mod.io na tela: busca, ordem, assunto e as capas. Ela só mostra e avisa qual foi tocada; quem
## baixa é a tela que a abriu. Os dados são de `ModioHub`, que continua carregando se o jogador sair daqui.

signal chosen(row: Dictionary)
## O navegador terminou de baixar um pacote (só no computador).
signal landed(path: String)

const ORDERS := [["populares", "Mais baixados"], ["novos", "Mais novos"], ["notas", "Mais bem votados"]]
## Largura em que mais uma capa cabe na fila.
const COVER_W := 250.0
const TYPING_S := 0.5

var width := 560.0
var _filters: HBoxContainer
var _grid: GridContainer
var _foot: VBoxContainer
var _drawn := ""
var _cards := 0
var _typing := -1.0
var _look := 0.0


func _init() -> void:
	add_theme_constant_override(&"separation", UITokens.S2)


func _ready() -> void:
	var line := LineEdit.new()
	line.text = ModioHub.word
	line.placeholder_text = I18n.t("Buscar mod")
	line.accessibility_name = I18n.t("Buscar mod")
	line.max_length = 60
	line.clear_button_enabled = true
	line.custom_minimum_size.y = UITokens.H_BUTTON_SM
	line.text_changed.connect(func(text: String):
		ModioHub.word = text
		_typing = TYPING_S)
	line.text_submitted.connect(func(_t: String): _typing = 0.0)
	add_child(line)
	_filters = UIKit.hbox(UITokens.S1)
	add_child(_filters)
	_grid = GridContainer.new()
	_grid.columns = maxi(2, floori(width / COVER_W))
	_grid.add_theme_constant_override(&"h_separation", UITokens.S2)
	_grid.add_theme_constant_override(&"v_separation", UITokens.S3)
	add_child(_grid)
	_foot = UIKit.vbox(UITokens.S2)
	add_child(_foot)
	if not ModioHub.loaded and not ModioHub.loading:
		ModioHub.load_list(get_tree())
	_fill()


func _process(delta: float) -> void:
	if _typing >= 0.0:
		_typing -= delta
		if _typing < 0.0:
			_again()
	if _stamp() != _drawn:
		_fill()
	if ModioHub.watching():
		_look += delta
		if _look >= 1.0:
			_look = 0.0
			var path := ModioHub.landed()
			if path != "":
				landed.emit(path)


func _stamp() -> String:
	return "%d|%s|%s|%d|%s|%s|%s" % [ModioHub.rows.size(), ModioHub.loading, ModioHub.problem, ModioHub.kinds.size(), ModPacks.signature(), ModioHub.order, ModioHub.kind]


func _again() -> void:
	ModioHub.load_list(get_tree())
	_fill()


func _fill() -> void:
	_drawn = _stamp()
	UIKit.clear(_filters)
	_filters.add_child(PickSheet.button(_name_of(ORDERS, ModioHub.order), func():
		PickSheet.open("Ordem", ORDERS, ModioHub.order, func(key: String):
			ModioHub.order = key
			_again()), false, "Ordem"))
	if not ModioHub.kinds.is_empty():
		var all: Array = [["", "Tudo"]] + ModioHub.kinds
		_filters.add_child(PickSheet.button(_name_of(all, ModioHub.kind), func():
			PickSheet.open("Assunto", all, ModioHub.kind, func(key: String):
				ModioHub.kind = key
				_again()), ModioHub.kind != "", "Assunto"))
	UIKit.clear(_grid)
	for row: Dictionary in ModioHub.rows:
		_grid.add_child(_card(row))
	UIKit.clear(_foot)
	if ModioHub.loading:
		_foot.add_child(UIKit.state_block("loading", "Buscando no mod.io"))
	elif not ModioHub.on():
		_foot.add_child(UIKit.state_block("empty", "Os mods ficam na página do CagePulse no mod.io", "", "Abrir o mod.io", _page))
	elif ModioHub.problem != "":
		_foot.add_child(UIKit.state_block("error", ModioHub.problem, "", "Tentar de novo", _again))
	elif ModioHub.rows.is_empty():
		var any := ModioHub.word.strip_edges() != "" or ModioHub.kind != ""
		_foot.add_child(UIKit.state_block("empty", "Nenhum mod com esse nome ou assunto" if any else "Ainda não há mods publicados"))
	elif ModioHub.has_more():
		_foot.add_child(UIKit.button("Ver mais", "GhostButton", func(): ModioHub.more(get_tree())))


static func _name_of(items: Array, key: String) -> String:
	for it: Array in items:
		if String(it[0]) == key:
			return it[1]
	return items[0][1]


func _page() -> void:
	ModioHub.open_page(ModioHub.page())


func _card(row: Dictionary) -> Control:
	var v := UIKit.vbox(4)
	v.add_child(cover(row, (width - UITokens.S2 * (_grid.columns - 1)) / _grid.columns))
	v.add_child(UIKit.gap(2))
	var title := ModRow._plain(row.nome, "H3")
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.max_lines_visible = 2
	v.add_child(title)
	v.add_child(ModRow._plain(row.autor, "Meta"))
	var card := UIKit.tap_row(v, func(): chosen.emit(row), "CardFlat")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bare := StyleBoxEmpty.new()
	card.add_theme_stylebox_override(&"panel", bare)
	(card.find_child("Tap", true, false) as Button).accessibility_name = "%s, %s" % [row.nome, row.autor]
	return card


## A capa em 16:9, com o nome do mod no lugar enquanto ela não chega, e o aviso de instalado ou de versão nova.
static func cover(row: Dictionary, w: float) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(0, roundf(w * 9.0 / 16.0))
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back := ColorRect.new()
	back.color = Color("#1B1B1D")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var words := PosterLabel.make(row.nome, clampi(roundi(w * 0.13), 20, 64), Color("#6A6A6E"), 110.0, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(words)
	words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 12)
	var shot := TextureRect.new()
	shot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	shot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(shot)
	shot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dress(shot, words, row.capa)
	var state := ModioHub.state_of(row)
	if state != "":
		var tag := UIKit.colored("Atualizar" if state == "novo" else "Instalado", Color.WHITE, "Small")
		var fill := StyleBoxFlat.new()
		fill.bg_color = UIColors.L_RED if state == "novo" else Color("#0A0A0B")
		fill.content_margin_left = 10
		fill.content_margin_right = 10
		fill.content_margin_top = 2
		fill.content_margin_bottom = 2
		tag.add_theme_stylebox_override(&"normal", fill)
		box.add_child(tag)
		tag.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		tag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	return box


## Fora da instância: quem sai da tela com a capa a caminho não deixa uma espera órfã.
static func _dress(shot: TextureRect, words: Control, url: String) -> void:
	var tex: Texture2D = await ModioHub.cover(Engine.get_main_loop() as SceneTree, url)
	if tex != null and is_instance_valid(shot):
		shot.texture = tex
		words.visible = false
