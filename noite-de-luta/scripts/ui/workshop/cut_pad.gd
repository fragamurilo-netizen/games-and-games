class_name CutPad
extends PortraitPad
## Escolher o cabelo ou a barba com a foto do próprio atleta em cada opção: por comprimento, fio, família, nome ou só o que
## se usa em 2026/27. A grade cresce conforme a tela desce.

const PAGE := 18
const HAIR_SIZES := [["", "Todos"], ["raspado", "Raspado"], ["curto", "Curto"], ["medio", "Médio"], ["longo", "Longo"]]
const BEARD_SIZES := [["", "Todas"], ["nenhuma", "Sem barba"], ["sombra", "Sombra"], ["curta", "Curta"], ["media", "Média"], ["longa", "Longa"]]
const STRANDS := {"liso": "Liso", "ondulado": "Ondulado", "cacheado": "Cacheado", "crespo": "Crespo"}

var _hair := true
## Uma opção -> o retrato do atleta com ela.
var _wearing := Callable()
var _all: Array = []
var _shown: Array = []
var _wide := 120.0
var _size := ""
var _strand := ""
var _kind := ""
var _today := false
var _lip := false
var _tabs: VBoxContainer
var _tools: HBoxContainer
var _line: LineEdit
var _none: Label


## `wearing` recebe o número do corte e devolve o pedido de retrato do atleta com ele.
static func cuts(f: Dictionary, now: int, fem: bool, column: float, wearing: Callable, act: Callable) -> CutPad:
	var v := CutPad.new()
	v._hair = f.corte == "cabelo"
	v._key = f.k
	v._now = now
	v._act = act
	v._wearing = wearing
	v._spec = wearing.call(now)
	v._frame = PortraitPad.aim(f.k, v._spec)
	for i in (GroomCatalog.hair_count() if v._hair else GroomCatalog.beard_count()):
		var c := GroomCatalog.hair(i) if v._hair else GroomCatalog.beard(i)
		if not v._hair or c.sexo in ["", "f" if fem else "m"]:
			c["ordem"] = (0 if i == now else (1 if c.atual else 2)) * 10000 + i
			c["busca"] = (I18n.tc("visual", String(c.nome)) + " " + String(c.nome) + " " + I18n.t(String(c.familia))).to_lower()
			v._all.append(c)
	v._all.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ordem < b.ordem)
	v._lay_out(column)
	return v


func _lay_out(column: float) -> void:
	add_theme_constant_override(&"separation", 10)
	_tabs = UIKit.vbox(0)
	add_child(_tabs)
	_tools = UIKit.hbox(8)
	_line = LineEdit.new()
	_line.name = "Busca"
	_line.placeholder_text = I18n.t("Buscar")
	_line.accessibility_name = _line.placeholder_text
	_line.custom_minimum_size = Vector2(110, 46)
	_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_line.clear_button_enabled = true
	_line.text_changed.connect(func(words: String):
		_want = words.strip_edges().to_lower()
		_sift())
	_tools.add_child(_line)
	add_child(_tools)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 8)
	_grid.columns = maxi(2, floori((column + 8.0) / (_least(true, true) + 8.0)))
	_wide = (column - 8.0 * (_grid.columns - 1)) / _grid.columns
	add_child(_grid)
	_none = UIKit.label(I18n.t("Nenhum assim. Tire um dos filtros."), "Body", true)
	add_child(_none)
	_sync_bar()
	_sift()
	set_process(true)


func _sync_bar() -> void:
	UIKit.clear(_tabs)
	_tabs.add_child(UIKit.scroll_tabs((HAIR_SIZES if _hair else BEARD_SIZES).map(func(it: Array) -> Array: return [it[0], I18n.tc("visual", it[1])]), _size, func(key: String):
		_size = key
		_sync_bar()
		_sift()))
	for old in _tools.get_children():
		if old != _line:
			_tools.remove_child(old)
			old.queue_free()
	_chip("2026/27", _today, func(): _today = not _today)
	if _hair:
		_chip(I18n.tc("visual", STRANDS.get(_strand, "Fio")), _strand != "", func(): _ask("Fio", STRANDS.keys().map(func(k: String) -> Array: return [k, I18n.tc("visual", STRANDS[k])]), _strand, func(k: String): _strand = k))
	else:
		_chip(I18n.t("Bigode"), _lip, func(): _lip = not _lip)
	var kinds: Array = GroomCatalog.HAIR_KINDS if _hair else GroomCatalog.BEARD_KINDS
	_chip(_named(_kind) if _kind != "" else I18n.t("Tipo"), _kind != "", func():
		_ask("Tipo", kinds.filter(func(k: String) -> bool: return _all.any(func(c: Dictionary) -> bool: return c.familia == k)).map(func(k: String) -> Array: return [k, _named(k)]), _kind, func(k: String): _kind = k))


const NAMES := {"bob": "Chanel", "cacho": "Cachos", "crop": "Crop", "flow": "Flow", "locs": "Dreads", "medio": "Médio", "para tras": "Para trás", "tranca": "Tranças", "twist": "Twists"}


static func _named(kind: String) -> String:
	return I18n.tc("visual", NAMES.get(kind, kind.left(1).to_upper() + kind.substr(1)))


## Com o filtro ligado, o mesmo botão desliga.
func _ask(title: String, items: Array, now: String, put: Callable) -> void:
	if now != "":
		put.call("")
		return
	PickSheet.open(title, items, "", func(key: String):
		put.call(key)
		_sync_bar()
		_sift())


func _chip(words: String, on: bool, go: Callable) -> void:
	var b := UIKit.button(words, "ChipButton")
	b.toggle_mode = true
	b.button_pressed = on
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	b.custom_minimum_size.y = 46
	b.pressed.connect(func():
		go.call()
		_sync_bar.call_deferred()
		_sift())
	_tools.add_child(b)


func _fits(c: Dictionary) -> bool:
	return (_want == "" or String(c.busca).contains(_want)) and (not _today or c.atual) and (_kind == "" or c.familia == _kind) \
		and (_size == "" or c[("comprimento" if _hair else "tamanho")] == _size) and (_strand == "" or c.get("fio", "") == _strand) and (not _lip or c.get("bigode", false))


func _sift() -> void:
	UIKit.clear(_grid)
	_tiles = []
	_holders = {}
	_shown = _all.filter(_fits)
	_none.visible = _shown.is_empty()
	_more(PAGE)
	_stale = true


func _more(n: int) -> void:
	for c: Dictionary in _shown.slice(_tiles.size(), _tiles.size() + n):
		_tile([c.id, c.nome], true, true, _wide)


## O rosto mudou por fora: os retratos saem de novo.
func refresh_face() -> void:
	show_face(_wearing.call(_now))


func _process(delta: float) -> void:
	super(delta)
	if _scroll == null or _tiles.size() >= _shown.size() or not is_visible_in_tree():
		return
	var last: Button = _tiles.back()[0]
	if last.get_global_rect().position.y < _scroll.get_global_rect().end.y + _scroll.size.y:
		_more(_grid.columns * 3)
		_stale = true


func _face(v: Variant, room: Vector2) -> Portrait:
	_spec = _wearing.call(int(v))
	_spec["press_side"] = 0
	_spec.look = (_spec.look as Dictionary).duplicate()
	return super(v, room)
