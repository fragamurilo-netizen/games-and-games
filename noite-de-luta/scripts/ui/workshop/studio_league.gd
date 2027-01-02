class_name StudioLeague
extends StudioStage
## A competição que está sendo montada: o cartaz com a marca e a letra dela, o cinturão em 3D, a arena de verdade com a
## lona e a gaiola da casa e a luta no ar com o placar dela. A arena só sobe quando a cena dela está aberta.

const SCENES := [["marca", "Marca"], ["cinturao", "Cinturão"], ["arena", "Arena"], ["ar", "No ar"]]
## Com um grupo aberto, só as cenas em que ele aparece.
const SHOWS := {"Marca": [["marca", "Marca"], ["arena", "Arena"], ["ar", "No ar"]], "Regras": [["arena", "Arena"], ["regras", "Regulamento"]],
	"Cinturão": [], "Noites": [], "Transmissão": []}
const TO := {"modelo": "cinturao", "couro": "cinturao", "metal": "cinturao", "pedra": "cinturao", "dois": "cinturao", "metal2": "cinturao", "pintado": "cinturao", "esmalte": "cinturao",
	"palco": "arena", "canal": "ar", "tv": "ar", "transmissao": "ar", "filtro": "ar", "camera": "ar", "evento": "noites", "cidades": "noites", "patrocinio": "arena"}
## Depois de uma mudança, a arena espera o dedo parar para subir de novo.
const REST := 0.45


class Board extends Control:
	var paint := Callable()

	func _draw() -> void:
		paint.call(self)


## A casa que o editor está vestindo, e se é a do mundo fictício.
var house := ""
var fict := true
var _group := ""
var _ident := {}
var _look := {}
var _board := Board.new()
var _belt: BeltStage
var _bench := FightBench.new()
var _up := ""
var _wait := 0.0
var _drawn := {}


func _init() -> void:
	super()
	scene = "marca"


func _ready() -> void:
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.house = _dress
	add_child(_bench)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.paint = _paint
	add_child(_board)
	for c: Control in [_bench, _board]:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame_it()
	if _ident.is_empty():
		wear("competicao", {})


func scenes() -> Array:
	return SHOWS.get(_group, SCENES)


func show_scene(key: String) -> void:
	super(key)
	_wait = 0.0
	_sync()


func turn_to(group: String) -> void:
	_group = group
	show_scene({"Cinturão": "cinturao", "Regras": "arena", "Noites": "noites", "Transmissão": "ar"}.get(group, "marca"))


func point(k: String, _item: int) -> void:
	var to := String(TO.get(k, ""))
	if to == "":
		to = "regras" if k in LeagueSheet.RULES or k in ["rounds", "rounds_principal", "rounds_titulo", "empate"] else "marca"
	if to != scene:
		show_scene(to)


func wear(_kind: String, data: Dictionary) -> void:
	_ident = LeagueSheet.rehearse(data, house, fict)
	_look = OrgLook.of(_ident)
	_wait = REST if _up != "" else 0.0
	_sync()


func _sync() -> void:
	if not is_inside_tree() or _look.is_empty():
		return
	var live := scene in ["arena", "ar"]
	if not live and _up != "":
		_bench.clear()
		_up = ""
	if scene == "cinturao":
		if _belt == null:
			_belt = BeltStage.make(_look, 0.0)
			add_child(_belt)
			move_child(_belt, _edge.get_index())
			_belt.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			_belt.change(_look)
	elif _belt != null:
		_belt.queue_free()
		_belt = null
	_board.queue_redraw()


func _process(delta: float) -> void:
	if not scene in ["arena", "ar"] or size.x < 8.0 or not is_visible_in_tree():
		return
	_wait -= delta
	if _wait <= 0.0 and (_up != scene or not _drawn.is_empty() and _drawn != _ident.sheet):
		_up = scene
		_drawn = _ident.sheet
		_bench.mount("arena" if scene == "arena" else "trocacao")
		_bench.view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_bench.view._quality.adaptive = true
		_bench.view._hud.visible = false
	if _up == "":
		return
	hush(_bench.advance.bind(minf(delta, 0.05)))
	if scene == "ar":
		_board.queue_redraw()


func _exit_tree() -> void:
	_bench.clear()
	_up = ""


func _dress(st: FightStage2D) -> void:
	var shape := String(_rules().get("palco", "octogono"))
	st.production = 2
	st.ring = shape == "ringue"
	st.bout_info = {"event": _night(0), "div": Matchmaker.division_name("M77"), "rounds": 3}
	st.apply_identity(_ident)
	st.cage_sides = {"hexagono": 6, "decagono": 10}.get(shape, 8)
	st._circle = shape == "circular"


func _rules() -> Dictionary:
	return (_ident.sheet as Dictionary).get("regras", {})


## O nome da noite `i` como a casa escreve, na cidade da vez.
func _night(i: int) -> String:
	var e: Dictionary = _ident.sheet
	var towns: Array = e.get("cidades", [])
	var city := String(towns[i % towns.size()][0]) if not towns.is_empty() else String(e.get("cidade", "São Paulo"))
	return RealOrgs.event_title(e, "%s %d" % [_ident.name, int(e.get("numero", 1)) + i], city)


# --- O que se desenha --------------------------------------------------------------------------

func _paint(ci: Control) -> void:
	if _look.is_empty() or ci.size.x < 8.0:
		return
	match scene:
		"ar":
			_on_air(ci)
		"arena":
			pass
		_:
			_sheet(ci)


## Deitado e no PC os botões da Oficina ficam por cima do palco: nada que se leia vai debaixo deles.
func _room(ci: Control) -> Rect2:
	var side := torn.x > 0.0
	var top := 78.0 if side else 0.0
	return Rect2(torn.x, top, ci.size.x - torn.x, ci.size.y - top - (92.0 if side and scenes().size() > 1 else torn.w))


func _on_air(ci: Control) -> void:
	if _up != "ar" or _bench.stage == null:
		return
	var room := _room(ci)
	var s := room.size
	ci.draw_set_transform(room.position)
	var st := _bench.stage
	var tv := FightStage2D.CompetitionTV.new()
	tv.configure(_look)
	var mark := OrgLook.mark(_look, 160)
	tv.station(ci, s.x, minf(s.x, s.y) / 9.6, mark, false)
	tv.score(ci, s.x, s.y, mark, {"a": st._fgt[0].short_name(), "b": st._fgt[1].short_name(), "r": 2, "rounds": 5, "clock": "3:42", "duration": 300, "tags": ["C", "3"], "title": ""}, {})
	ci.draw_set_transform(Vector2.ZERO)


func _sheet(ci: Control) -> void:
	var s := ci.size
	var panel: Color = _look.panel
	var accent: Color = _look.accent
	var ink := OrgLook.ink_on(panel)
	var font := OrgLook.title_font(_look)
	ci.draw_rect(Rect2(Vector2.ZERO, s), panel)
	OrgLook.draw_pattern(ci, Rect2(Vector2.ZERO, s), String(_look.pattern), Color(_look.stripe, 0.16), clampf(s.y / 260.0, 1.0, 3.0))
	if scene == "cinturao":
		return
	var room := _room(ci)
	s = room.size
	ci.draw_set_transform(room.position)
	var pad := s.x * 0.07
	var wide := s.x - pad * 2.0
	if scene == "regras":
		_list(ci, _rule_lines(), pad, wide, font, ink, accent)
		return
	if scene == "noites":
		_list(ci, range(6).map(_night), pad, wide, font, ink, accent)
		return
	var mark := OrgLook.mark(_look, 512)
	var motto := String(_look.motto)
	var title := String(_ident.name).to_upper()
	var line := minf(s.y * 0.15, wide * 0.16)
	var low := s.y * 0.94 - line * 1.2
	if mark != null:
		var field := Vector2(wide * 0.84, low - s.y * 0.14)
		var full := mark.get_size()
		var size_ := full * minf(field.x / full.x, field.y / full.y)
		ci.draw_texture_rect(mark, Rect2(Vector2((s.x - size_.x) * 0.5, s.y * 0.08 + (field.y - size_.y) * 0.5), size_), false)
	var band := Rect2(pad, low, wide, line * 1.2)
	ci.draw_colored_polygon(OrgLook.plate_points(band, String(_look.cut)), accent)
	FightStage2D.CompetitionTV._text(ci, font, Rect2(band.position + band.size * Vector2(0.07, 0.1), band.size * Vector2(0.86, 0.8)), title, 0.8, OrgLook.ink_on(accent))
	if motto != "":
		FightStage2D.CompetitionTV._text(ci, font, Rect2(pad, low - line * 0.62, wide, line * 0.42), motto, 0.8, ink)


func _rule_lines() -> Array:
	var r := RealOrgs.apply_rules({"cage": true}, _ident.sheet)
	return Promotions.rules_lines(r).map(func(x: String) -> String: return I18n.t(x)).filter(func(x: String) -> bool: return x != "")


func _list(ci: Control, lines: Array, pad: float, wide: float, font: Font, ink: Color, accent: Color) -> void:
	var s := _room(ci).size
	var step := minf(s.y * 0.84 / lines.size(), wide * 0.15)
	var y := (s.y - step * lines.size()) * 0.5
	for i in lines.size():
		FightStage2D.CompetitionTV._text(ci, font, Rect2(pad, y + step * (i + 0.12), wide, step * 0.76), String(lines[i]), 0.72, accent if i == 0 else ink, HORIZONTAL_ALIGNMENT_LEFT)
