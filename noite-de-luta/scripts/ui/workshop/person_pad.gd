class_name PersonPad
extends VBoxContainer
## A grade de pessoas de um banco de rostos: fotos em páginas, com filtro de cabelo, barba e pele. Tocar já troca.

const People := preload("res://scripts/generation/person_bank.gd")
const Heads := preload("res://scripts/generation/face_bank.gd")
const PAGE := 24
const HAIR := [["", "Todos"], ["raspado", "Raspado"], ["curto", "Curto"], ["longo", "Médio e longo"], ["crespo", "Crespo e cacheado"], ["preso", "Preso"], ["tranca", "Tranças"]]
const HAIR_OF := {"careca": "raspado", "raspado": "raspado", "ralo": "raspado", "curto": "curto", "social": "curto", "topete": "curto", "franja": "curto", "moicano": "curto",
	"medio": "longo", "longo": "longo", "mullet": "longo", "crespo": "crespo", "afro": "crespo", "cacho": "crespo", "cacho_medio": "crespo", "cacho_longo": "crespo",
	"preso": "preso", "tranca": "tranca", "twists": "tranca", "locs": "tranca"}
const BEARD := [["", "Todas"], ["limpo", "Sem barba"], ["sombra", "Por fazer"], ["curta", "Curta"], ["cheia", "Cheia"], ["bigode", "Bigode e cavanhaque"]]
const BEARD_OF := {"limpo": "limpo", "sombra": "sombra", "curta": "curta", "cheia": "cheia", "longa": "cheia", "cavanhaque": "bigode", "bigode": "bigode", "sem_bigode": "bigode"}
const SKIN := [["", "Todas"], ["clara", "Clara"], ["media", "Média"], ["escura", "Escura"]]

## Os filtros ficam de uma visita para a outra.
static var _want := {"cabelo": "", "barba": "", "pele": ""}

var _act := Callable()
var _bank := ""
var _part := ""
var _fem := false
var _now := -1
var _empty := ""
var _column := 400.0
var _chips: HBoxContainer
var _grid: GridContainer
var _more: Button
var _rows: Array = []
var _shown := 0
var _tiles := {}


## `fem`: só gente deste sexo. `act` recebe o número da pessoa.
static func make(f: Dictionary, now: int, fem: bool, column: float, act: Callable) -> PersonPad:
	var v := PersonPad.new()
	v.add_theme_constant_override(&"separation", 10)
	v._act = act
	v._bank = f.banco
	v._part = f.k
	v._fem = fem
	v._now = now
	v._empty = String(f.get("vazio", ""))
	v._column = column
	v._chips = UIKit.hbox(8)
	v.add_child(v._chips)
	v._grid = GridContainer.new()
	v._grid.add_theme_constant_override(&"h_separation", 8)
	v._grid.add_theme_constant_override(&"v_separation", 8)
	v._grid.columns = clampi(floori((column + 8.0) / 124.0), 3, 6)
	v.add_child(v._grid)
	v._more = UIKit.button("", "GhostButton", v._next_page)
	v.add_child(v._more)
	v._sift()
	return v


func _filters() -> Array:
	if _bank == "rostos":
		return [["pele", "Pele", SKIN]]
	return [["cabelo", "Cabelo", HAIR]] + ([] if _fem else [["barba", "Barba", BEARD]]) + [["pele", "Pele", SKIN]]


func _sync_chips() -> void:
	UIKit.clear(_chips)
	for it: Array in _filters():
		var now := String(_want[it[0]])
		var words := String(it[1])
		for op: Array in it[2]:
			if op[0] == now and now != "":
				words = op[1]
		var b := PickSheet.button(words, _ask.bind(it[0], it[1], it[2]), now != "", it[1])
		b.name = "Filtro" + String(it[0]).capitalize()
		_chips.add_child(b)
	UIKit.fit_row(_chips, 15)


func _ask(key: String, title: String, options: Array) -> void:
	PickSheet.open(title, options, _want[key], func(v: String):
		_want[key] = v
		_sift())


func _sift() -> void:
	_sync_chips()
	_rows = []
	for id: int in _crowd():
		if id != _now and _fits(id):
			_rows.append(id)
	# Quem já está escolhido abre a grade; em "olhos, nariz e boca de", antes dele vem a opção de não trocar.
	if _now >= 0:
		_rows.push_front(_now)
	if _empty != "":
		_rows.push_front(-1)
	_shown = 0
	_tiles.clear()
	UIKit.clear(_grid)
	_next_page()


## Quem pode aparecer: no cabelo entram também as fotos do outro sexo, depois das do mesmo.
func _crowd() -> Array:
	if _bank == "gente":
		return Array(People.ids(_fem))
	if _part == "corte_de":
		var out := Array(Heads.haired())
		out.sort_custom(func(a: int, b: int) -> bool: return [int(bool(Heads.people[a].fem) != _fem), a] < [int(bool(Heads.people[b].fem) != _fem), b])
		return out
	return Array(Heads.bearded() if _part == "barba_de" else Heads.ids(_fem))


func _fits(id: int) -> bool:
	if _bank == "rostos":
		return _want.pele == "" or _want.pele == _skin(Heads.tone_of(id).dot(Vector3(0.299, 0.587, 0.114)))
	var who: Dictionary = People.people[id]
	if _want.cabelo != "" and HAIR_OF.get(who.corte, "") != _want.cabelo:
		return false
	if not _fem and _want.barba != "" and BEARD_OF.get(who.barba, "") != _want.barba:
		return false
	return _want.pele == "" or _skin(float(who.luz)) == _want.pele


static func _skin(light: float) -> String:
	return "clara" if light > 0.54 else ("media" if light > 0.38 else "escura")


func _next_page() -> void:
	var end := mini(_rows.size(), _shown + PAGE)
	for i in range(_shown, end):
		_tile(_rows[i])
	_shown = end
	_more.visible = end < _rows.size()
	_more.text = I18n.t("Mostrar mais") + "   %d / %d" % [end, _rows.size()]


func _tile(id: int) -> void:
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.toggle_mode = true
	b.button_pressed = id == _now
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, roundf((_column - 8.0 * (_grid.columns - 1)) / _grid.columns))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_contents = true
	if id < 0:
		b.text = I18n.t(_empty)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		b.accessibility_name = I18n.t("Pessoa %d") % id
		var pic := TextureRect.new()
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pic)
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		pic.texture = FacePhotos.of(_bank, id, _part, _land.bind(pic))
	b.pressed.connect(_choose.bind(id))
	_grid.add_child(b)
	_tiles[id] = b


## Método da grade, e não função solta: quem sai da página antes da foto chegar não é chamado depois.
func _land(tex: Texture2D, pic: Variant) -> void:
	if is_instance_valid(pic):
		(pic as TextureRect).texture = tex


func _choose(id: int) -> void:
	_now = id
	for k: int in _tiles:
		(_tiles[k] as Button).set_pressed_no_signal(k == id)
	Sfx.play("tab", -6.0)
	_act.call(id)


func first() -> Control:
	return _tiles.get(_now, _grid.get_child(0) if _grid.get_child_count() > 0 else null)
