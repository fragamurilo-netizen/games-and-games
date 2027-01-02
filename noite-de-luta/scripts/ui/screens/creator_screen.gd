extends "res://scripts/ui/screens/workshop_screen.gd"
## O criador de personagem: rosto, cabelo, barba, corpo, tatuagens, pele e calção de um atleta na mesma tela, com o corpo 3D
## acompanhando a régua. Cada aba junta pedaços das fichas da Oficina; por baixo, as mesmas linhas e as mesmas páginas.
##
## Nada vai ao atleta antes de Pronto. `_base` é ele sem o que esta tela mudou, `_drafts` são as fichas abertas e `_actor`,
## o que o palco mostra: o `_base` com as fichas que mudaram por cima. Desfazer volta as fichas e refaz o `_actor`.
##
## Parâmetros: `id` (o atleta de `desk` ou da carreira) ou `sample`, uma cópia que volta inteira por `accept`. `tab` abre numa
## aba e `area`, numa parte dela. `measured` trava altura, envergadura e peso; `weight_limit` é o teto da categoria de
## boxe. `reference` abre direto na foto de referência.

const PAGES := {
	"rosto": ["Rosto", [["rosto", "Pessoa"], ["rosto", "Formato"], ["rosto", "Olhos"], ["rosto", "Nariz"], ["rosto", "Boca"], ["rosto", "Queixo"], ["rosto", "Orelhas"]]],
	"cabelo": ["Cabelo", [["rosto", "Cabelo"]]],
	"barba": ["Barba", [["rosto", "Barba"]]],
	"maquiagem": ["Maquiagem", [["rosto", "Maquiagem"]]],
	"corpo": ["Corpo", [["corpo", "Porte"], ["corpo", "Proporções"], ["corpo", "Ombros e peito"], ["corpo", "Cintura e quadril"], ["corpo", "Braços"], ["corpo", "Pernas"], ["corpo", "Mãos e pés"]]],
	"tinta": ["Tatuagens", [["tinta", "Tatuagens"]]],
	"pele": ["Pele", [["rosto", "Pele"], ["corpo", "Pele"]]],
	"calcao": ["Calção", []],
}
const CHILD := {"rosto/Pele": "Rosto", "corpo/Pele": "Corpo"}
## Como as abas se chamavam na tela antiga de Visual.
const Pad := preload("res://scripts/ui/components/sculpt_pad.gd")
## As partes em que modelar arrastando o corpo na tela fica à mão.
const BY_HAND := [["rosto", "Formato"], ["corpo", "Proporções"]]
const OLD := {"roupa": "calcao", "estudio": "rosto"}
const STEPS := 60

var _f: Fighter
var _base: Fighter
var _before: Fighter
var _actor: Fighter
var _drafts := {}
var _starts := {}
var _tab := "rosto"
## A parte em que cada aba ficou.
var _left := {}
var _moving := ""
## A régua desta ficha já foi ao atleta com o resto igual: dá para mexer só nela.
var _laid := {}
var _outside := false
var _parts_shown := ""
var _tab_box: VBoxContainer
var _roster_fields := {}


func _begin(p: Dictionary) -> void:
	screen_title = I18n.t("Visual")
	_f = p.sample if p.get("sample") is Fighter else world().fighter(int(p.get("id", -1)))
	if _f == null:
		return
	p["fighter"] = _f
	p["world"] = world()
	_before = Workshop.double_of(_f)
	_take(Workshop.double_of(_f))
	_title = _f.last if _f.last != "" else _f.first
	_editing = true
	_tab = String(OLD.get(p.get("tab", "rosto"), p.get("tab", "rosto")))
	if _tab not in _tabs().map(func(it: Array) -> String: return it[0]):
		_tab = "rosto"
	if p.get("area", "") == "tinta":
		_tab = "tinta"
	_open_part(_parts(_tab)[0])
	if bool(p.get("reference", false)):
		_photo_ref.call_deferred(_tab == "corpo")


func world() -> GameWorld:
	return params.desk if params.get("desk") is GameWorld else super()


func _lent() -> bool:
	return true


func _home() -> bool:
	return false


func _here() -> String:
	return _kind if _borrowing else _tab


## O atleta como ele veio, ou como voltou de outra tela: as fichas abrem de novo com ele.
func _take(f: Fighter) -> void:
	_base = f
	_actor = Workshop.double_of(f)
	_drafts = {}
	_starts = {}
	_laid = {}


func _sheet(kind: String) -> Dictionary:
	if not _drafts.has(kind):
		_drafts[kind] = DesignSpec.full(Workshop.fields(kind), Workshop.sheet_of(kind, _actor, world()))
		_starts[kind] = (_drafts[kind] as Dictionary).duplicate(true)
	return _drafts[kind]


# --- Abas ------------------------------------------------------------------------------------------

func _tabs() -> Array:
	return PAGES.keys().filter(func(k: String) -> bool: return k != ("maquiagem" if not _f.is_female() else "barba")).map(func(k: String) -> Array: return [k, PAGES[k][0]])


## As partes da aba que esta ficha tem agora: [[tipo, grupo]].
func _parts(tab: String) -> Array:
	var rows: Array = PAGES[tab][1]
	if tab == "calcao":
		rows = DesignSpec.groups(Workshop.fields("calcao"), _sheet("calcao")).map(func(g: String) -> Array: return ["calcao", g])
	var out := rows.filter(func(it: Array) -> bool: return it[1] in DesignSpec.groups(Workshop.fields(it[0]), _sheet(it[0])))
	return out if not out.is_empty() else [rows[0]]


func _open_part(part: Array) -> void:
	_kind = part[0]
	_group = part[1]
	_draft = _sheet(_kind)
	_start = _starts[_kind]
	_left[_tab] = _part_key(part)


static func _part_key(part: Array) -> String:
	return "%s/%s" % part


func _parts_key() -> String:
	return ",".join(_parts(_tab).map(_part_key))


func _tab_of(kind: String, group: String) -> String:
	for tab: String in PAGES:
		if [kind, group] in PAGES[tab][1]:
			return tab
	return "calcao" if kind == "calcao" else _tab


func _open_tab(tab: String) -> void:
	if tab == _tab and not _borrowing and _open_field.is_empty() and _item.is_empty():
		return
	_tab = tab
	var parts := _parts(tab)
	var i := parts.map(_part_key).find(_left.get(tab, ""))
	_go(parts[maxi(0, i)])


func _turn_to(key: String) -> void:
	if key == _tab or PAGES.has(key):
		_open_tab(key)
		return
	if key == _part_key([_kind, _group]) and _open_field.is_empty() and _item.is_empty():
		return
	_go([key.get_slice("/", 0), key.get_slice("/", 1)])


func _go(part: Array) -> void:
	_open_part(part)
	_open_field = {}
	_item = []
	scroll().scroll_vertical = 0
	refresh()
	_look_here()


func _look_here() -> void:
	if is_instance_valid(_stage):
		(_stage as StudioAthlete).visit(_kind, _group)
		_hold_layer()


# --- Quadro ----------------------------------------------------------------------------------------

func _shape_now() -> String:
	if not _borrowing:
		var parts := _parts(_tab)
		if [_kind, _group] not in parts:
			_open_part(parts[0])
	return "%s|%s" % [UILayout.viewport, _borrowing]


func _regrouped() -> bool:
	return _parts_key() != _parts_shown


func refresh() -> void:
	if _f == null:
		UIManager.back.call_deferred()
		return
	super()


func _portrait(sc: ScrollContainer) -> Control:
	var view := UILayout.viewport
	var gutter := 24 if view.x < 760 else roundi(view.x * 0.06)
	var v := UIKit.vbox(0)
	_photo.torn = Vector4(0, 0, 0, 30)
	_holder.custom_minimum_size.y = roundf(view.y * 0.42)
	v.add_child(_holder)
	var head := UIKit.margin(_heading(40), gutter - 14, 8, 14, 0)
	_holder.add_child(head)
	head.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_tab_box = UIKit.vbox(0)
	_strip_box = UIKit.vbox(0)
	if not _borrowing:
		# As abas passam 13 px dos lados da palavra: assim ela encosta na margem das linhas.
		v.add_child(UIKit.margin(_tab_box, gutter - 13, 0, gutter - 13, 0))
		v.add_child(UIKit.margin(_strip_box, gutter - 13, 2, gutter - 13, 4))
	_margins(gutter)
	_column = view.x - gutter * 2.0
	v.add_child(sc)
	_hint.visible = false
	v.add_child(_hint)
	v.add_child(UIKit.margin(_bar, gutter, 6, gutter, 14))
	return v


func _landscape(sc: ScrollContainer) -> Control:
	var h := super(sc)
	_tab_box = null
	_strip_box = null
	_hint.visible = false
	# Os nomes das réguas são compridos: a coluna delas ganha um pouco do palco.
	var mid := sc.get_parent() as Control
	var wide := clampf(UILayout.viewport.x * 0.4, mid.custom_minimum_size.x, 700.0)
	_column += wide - mid.custom_minimum_size.x
	mid.custom_minimum_size.x = wide
	if not _borrowing:
		_strip_box = UIKit.vbox(0)
		var inset := roundi(_margin_node.get_theme_constant(&"margin_left"))
		var line := UIKit.margin(_strip_box, inset, 0, inset, 6)
		mid.add_child(line)
		mid.move_child(line, sc.get_index())
	return h


func _rail_items() -> Array:
	if _borrowing:
		return [[_kind, Workshop.KINDS[_kind][1]]]
	return _tabs()


func _sync_rail() -> void:
	_parts_shown = _parts_key()
	for i in _rail.size():
		_rail[i].chosen = _rail_keys[i] == _here()
		_rail[i].tape = UIColors.L_RED
		_rail[i].queue_redraw()
	if _borrowing:
		return
	if _tab_box != null:
		UIKit.clear(_tab_box)
		_tab_box.add_child(UIKit.scroll_tabs(_tabs(), _tab, _open_tab))
	if _strip_box != null:
		UIKit.clear(_strip_box)
		var items := _parts(_tab).map(func(it: Array) -> Array: return [_part_key(it), DesignSpec.word(CHILD.get(_part_key(it), it[1]))])
		if items.size() > 1:
			_strip_box.add_child(UIKit.scroll_tabs(items, _part_key([_kind, _group]), _turn_to))


func _sync_scenes() -> void:
	UIKit.clear(_scene_box)
	if is_instance_valid(_full_b):
		_full_b.visible = false


# --- Palco -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_wait += delta
	if _wait < 0.05 or UIManager.current() != self or _f == null:
		return
	if not is_instance_valid(_stage):
		_set_stage()
	elif _borrowing and not _minis.is_empty():
		_fill_minis()
	else:
		set_process(false)


func _set_stage() -> void:
	var s := StudioAthlete.new()
	_stage = s
	_stage_kind = _kind
	s.cast(world(), _actor)
	s.moved.connect(_drag_layer)
	s.skin_touched.connect(_touch_skin)
	s.pinched.connect(_pinch_ink)
	_seat()
	s.visit(_kind, _group)
	s.show_athlete(_actor)
	_hold_layer()


## Toda mudança numa ficha passa por aqui.
func _try(data: Dictionary) -> void:
	if _f == null:
		return
	if _borrowing:
		var with := Workshop.double_of(_actor)
		if not data.is_empty():
			var whole := DesignSpec.full(Workshop.fields(_kind), data)
			whole.merge(_his(), true)
			Workshop.put_on(_kind, with, whole)
		_show(with, "tinta" if _kind == "tinta" else "")
		return
	_drafts[_kind] = _draft
	_lay(_kind, _moving)
	_show(_actor, _kind, _moving)


func _show(f: Fighter, what := "", k := "") -> void:
	if is_instance_valid(_stage):
		(_stage as StudioAthlete).show_athlete(f, what, k)


## Leva a ficha ao atleta do palco. `k` é o campo que andou, quando foi um só.
func _lay(kind: String, k := "") -> void:
	var d: Dictionary = _drafts[kind]
	var rule := kind == "corpo" and k.begins_with(BodyDesign.RULE) or kind == "rosto" and k.begins_with(FaceDesign.RULE)
	if rule and _laid.get(kind, false):
		Workshop.book(kind).call(&"nudge", _actor, d)
		return
	_laid[kind] = true
	if kind == "rosto":
		FaceDesign.retouch(_actor, _base, _starts[kind], d, world())
	elif _moved(kind):
		Workshop.put_on(kind, _actor, d)
	else:
		_rebuild()


func _moved(kind: String) -> bool:
	return _drafts.has(kind) and DesignSpec.trim(Workshop.fields(kind), _drafts[kind]) != DesignSpec.trim(Workshop.fields(kind), _starts[kind])


## O atleta do zero, com as fichas que mudaram.
func _rebuild() -> void:
	_actor = Workshop.double_of(_base)
	_laid = {}
	for kind: String in _drafts:
		if _moved(kind):
			_lay(kind)


func _shown_data() -> Dictionary:
	return _picked().get("dados", {}) if _borrowing else _draft


func _compare(on: bool) -> void:
	_comparing = on
	_show(_before if on else _actor)


# --- Fichas ----------------------------------------------------------------------------------------

func _fields_page() -> OptionList:
	var list := _wire(SpecList.make(_his_fields(_kind).filter(func(f: Dictionary) -> bool: return not f.has("solto")), _group, _draft))
	for it: Array in _more_rows():
		list.add(OptionRow.go(I18n.t(it[0]), it[1])).name = String(it[0]).validate_node_name().replace(" ", "")
	return list


## As pontas da altura, da envergadura e do peso são deste atleta.
func _his_fields(kind: String) -> Array:
	if kind != "corpo":
		return Workshop.fields(kind)
	if _roster_fields.is_empty():
		var reach := BodyDesign.limits(_f, 0, float(params.get("weight_limit", -1.0)))
		reach.erase("envergadura")
		_roster_fields["corpo"] = Workshop.fields(kind).filter(func(f: Dictionary) -> bool: return not (f.k in BodyDesign.HIS and bool(params.get("measured", false)))).map(func(f: Dictionary) -> Dictionary:
			if not reach.has(f.k):
				return f
			var own := f.duplicate()
			own["min"] = reach[f.k].x
			own["max"] = reach[f.k].y
			return own)
	return _roster_fields["corpo"]


## O que mora em outras telas: roupa de entrada, conjuntos e luvas.
func _more_rows() -> Array:
	if _kind == "calcao" and _group == _parts("calcao")[0][1]:
		return [["Conjuntos, luvas e roupa de apresentação", _away.bind("calcao")]]
	if [_kind, _group] in BY_HAND and not RealPhotos.needs_silhouette(_actor, world()):
		return [["Modelar em 3D", _sculpt]]
	return []


func _his() -> Dictionary:
	if _kind == "tinta":
		return {"tinha": _sheet("tinta").tinha, "velhas": false}
	if _kind != "corpo":
		return {}
	var d := {}
	for k: String in BodyDesign.HIS:
		d[k] = _sheet("corpo")[k]
	return d


func _change(k: String, v: Variant) -> void:
	_moving = k if _item.is_empty() else ""
	super(k, v)
	_moving = ""
	if _ink_open():
		if k == "z":
			var t := _target()
			t.merge({"x": 0.0, "y": 0.0, "s": 1 if v in InkCatalog.CENTRAL else t.s, "cm": InkDesign.fit(InkCatalog.find(t.m), v)}, true)
		_ink_moved()


func _wearing(d: Dictionary) -> Fighter:
	var out := Workshop.double_of(_actor)
	FaceDesign.retouch(out, _base, _starts["rosto"], d, world())
	return out


# --- Tatuagens ---------------------------------------------------------------------------------------

func _ink_open() -> bool:
	return _kind == "tinta" and not _item.is_empty()


func _target_fields() -> Array:
	var out := super()
	if _ink_open() and _f.is_female():
		out = out.map(func(f: Dictionary) -> Dictionary:
			return f if f.k != "z" else f.merged({"ops": (f.ops as Array).filter(func(op: Array) -> bool: return op[0] not in InkDesign.COVERED)}, true))
	return out


func _hold_layer() -> void:
	super()
	if is_instance_valid(_stage) and _kind == "tinta":
		(_stage as StudioAthlete).face_piece(_target() if _ink_open() else {})


## O ponto em que o dedo bateu antes de escolher o desenho.
var _touched := {}


func _ink_pad(f: Dictionary) -> Control:
	var fresh: bool = f.tipo == "itens"
	var closed := InkDesign.COVERED if _f.is_female() else []
	var zone := String(_touched.get("z", "")) if fresh else String(_target().z)
	return InkPad.pick("" if fresh else String(_target().m), zone, closed, _column, func(id: String, z: String):
		if fresh:
			var it := InkDesign.fresh(id, z if z != "" else _first_zone(id))
			if _touched.get("z", "") == it.z:
				it.merge(_touched, true)
			_touched = {}
			_add_item(f, it)
			return
		var t := _target()
		var card := InkCatalog.find(id)
		_remember("")
		if z != "" and z != t.z:
			t.merge({"z": z, "x": 0.0, "y": 0.0, "s": 1 if z in InkCatalog.CENTRAL else t.s}, true)
		t.m = id
		t.cm = InkDesign.fit(card, t.z)
		_ink_moved())


func _first_zone(id: String) -> String:
	for z: String in InkCatalog.find(id).partes:
		if not (_f.is_female() and z in InkDesign.COVERED):
			return z
	return "forearm"


## A peça aberta mudou por fora das linhas: o palco, as linhas e as pontas das réguas acompanham.
func _ink_moved(rows := false) -> void:
	var list: Array = _draft.pecas
	list[_item[1]] = DesignSpec.piece(_item[0], _target())
	_try(_draft)
	if rows:
		refresh()
	elif _list is SpecList:
		(_list as SpecList).show_data(_target())
	_hold_layer()
	_sync_undo()


func _touch_skin(place: Dictionary) -> void:
	if _kind != "tinta" or _borrowing or _f.is_female() and place.z in InkDesign.COVERED:
		return
	if _ink_open():
		_remember("")
		var t := _target()
		var away: bool = t.z != place.z
		t.merge(place, true)
		if away:
			t.cm = InkDesign.fit(InkCatalog.find(t.m), t.z)
		if _open_field.is_empty():
			_ink_moved(away)
		else:
			_ink_moved()
		return
	var field := DesignSpec.field(Workshop.fields("tinta"), "pecas")
	# Em cima de uma que já existe, abre essa.
	for i in range((_draft.pecas as Array).size() - 1, -1, -1):
		var it: Dictionary = _draft.pecas[i]
		if it.z == place.z and int(it.s) == int(place.s) and Vector2(it.x - place.x, it.y - place.y).length() < maxf(1.5, float(it.cm) * 0.42):
			_open_field = {}
			_enter_item(field, i)
			return
	if (_draft.pecas as Array).size() >= InkCatalog.LIMIT:
		return
	_touched = place
	_go_to(field)


func _drag_layer(by: Vector2) -> void:
	if _kind != "tinta":
		super(by)
		return
	if not _ink_open():
		return
	_remember("%d/arrastar" % _item[1])
	var t := _target()
	t.x = float(t.x) + by.x * 10.0
	t.y = float(t.y) + by.y * 10.0
	_ink_moved()


func _pinch_ink(grow: float, turn: float) -> void:
	if not _ink_open():
		return
	_remember("%d/beliscar" % _item[1])
	var t := _target()
	t.cm = float(t.cm) * grow
	t.g = wrapf(float(t.g) + turn, -180.0, 180.0)
	_ink_moved()


func _shuffle() -> void:
	if not _ink_open():
		super()
		return
	_remember("")
	var t := _target()
	var some := InkCatalog.for_zone(t.z)
	var card: Dictionary = some[randi() % some.size()]
	t.m = card.id
	t.cm = InkDesign.fit(card, t.z)
	_ink_moved(true)


func _remember(key: String) -> void:
	var now := Time.get_ticks_msec()
	if key == "" or key != _last_key or now - _last_ms > 700 or _past.is_empty():
		_past.append(_shot())
		if _past.size() > STEPS:
			_past.pop_front()
	_last_key = key
	_last_ms = now


func _shot() -> Dictionary:
	return {"base": _base, "fichas": _drafts.duplicate(true), "saidas": _starts.duplicate(true), "aba": _tab, "parte": [_kind, _group], "fora": _outside}


func _undo() -> void:
	if _past.is_empty():
		return
	var was: Dictionary = _past.pop_back()
	_last_key = ""
	_base = was.base
	_drafts = was.fichas
	_starts = was.saidas
	_outside = was.fora
	_rebuild()
	var moved: bool = _tab != was.aba or [_kind, _group] != was.parte
	_tab = was.aba
	_open_part(was.parte)
	if not moved:
		_show_draft()
		return
	_item = []
	_open_field = {}
	refresh()
	_look_here()
	_show(_actor)


func _resume() -> void:
	_tab = _tab_of(_kind, _group)
	_drafts[_kind] = _draft
	super()
	_look_here()


func _borrow() -> void:
	super()
	_look_here()


func _plain() -> Dictionary:
	var bare := Workshop.double_of(_actor)
	Workshop.put_on(_kind, bare, {})
	return Workshop.sheet_of(_kind, bare, world())


func _editor_bar() -> void:
	super()
	(_bar.get_child(0) as Button).text = I18n.t("Pronto")


func _lent_more() -> void:
	var kept := BodyDesign.taken_from(_actor, world()) if _kind == "corpo" else DesignSpec.trim(Workshop.fields(_kind), _draft)
	var extra := []
	if _kind in ["rosto", "corpo"] and _tab != "pele":
		extra.append(["Ajustar por uma foto", _photo_ref.bind(_kind == "corpo")])
		if not RealPhotos.needs_silhouette(_actor, world()):
			extra.append(["Modelar em 3D", _sculpt])
	if _kind == "rosto":
		extra.append(["Variações do estúdio", _away.bind("estudio")])
	Sheets.lent(_kind, _title, kept, true, _borrow, _as_born, extra)


## Esta parte volta a ser a que o jogo deu a ele; o que é das outras abas fica.
func _as_born() -> void:
	_remember("")
	var bare := Workshop.double_of(_base)
	Workshop.put_on(_kind, bare, {})
	_base = bare
	_outside = true
	_drafts.erase(_kind)
	_starts.erase(_kind)
	_rebuild()
	_open_part([_kind, _group])
	refresh()
	_show(_actor)
	_sync_undo()


# --- Outras telas ------------------------------------------------------------------------------------

func _away(tab: String) -> void:
	UIManager.push("wardrobe", {"id": _f.id, "tab": tab, "only": [tab], "sample": Workshop.double_of(_actor), "desk": world(), "measured": true, "accept": _from_outside})


## O atleta voltou de outra tela com mudanças que não cabem nas fichas daqui.
func _from_outside(f: Fighter) -> void:
	_remember("")
	_take(Workshop.double_of(f))
	_outside = true
	_open_part([_kind, _group])
	_built_stamp = ""


## Arrastar o corpo ou o rosto na própria imagem, duas medidas por gesto.
func _sculpt() -> void:
	Pad.open(world(), _actor, _kind == "rosto", _apply_sculpt)


func _apply_sculpt(changes: Dictionary, face: bool, _yaw: float) -> void:
	var back := [_kind, _group]
	_photo_apply(changes, not face)
	if back in _parts(_tab):
		_open_part(back)


func _photo_ref(full: bool) -> void:
	if UIManager.current() == self:
		UIManager.push("photo_ref", {"actor": Workshop.double_of(_actor), "body": full, "accept": _photo_apply, "desk": world(), "draft": true})


## O que a foto mediu: o que a ficha conhece entra nela; o resto (os eixos do corpo) vai direto ao atleta.
func _photo_apply(changes: Dictionary, full: bool) -> void:
	if changes.is_empty():
		return
	_remember("")
	var f := Workshop.double_of(_actor)
	BodyDesign.keep_birth(f)
	for k: String in changes:
		match k:
			"height_cm":
				f.height_cm = int(changes[k])
				f.reach_cm = clampi(f.reach_cm, f.height_cm - 15, f.height_cm + 25)
			"reach_cm":
				f.reach_cm = int(changes[k])
			"natural_kg":
				f.natural_kg = float(changes[k])
			_:
				f.look[k] = changes[k]
		if RealPhotos.eligible(f, world()):
			var chosen: Array = f.look0.get("portrait_keys", [])
			if k not in chosen:
				f.look0["portrait_keys"] = chosen + [k]
	f.look["ed"] = 1
	VisualIdentity.sync(f)
	_take(f)
	_outside = true
	_tab = "corpo" if full else "rosto"
	_open_part(_parts(_tab)[0 if full else mini(1, _parts(_tab).size() - 1)])
	_built_stamp = ""


# --- Gravar ------------------------------------------------------------------------------------------

func _dirty() -> bool:
	return _outside or _drafts.keys().any(_moved)


func _save() -> void:
	if _dirty():
		_rebuild()
		if params.has("sample"):
			var made := Workshop.double_of(_actor)
			made.id = _f.id
			params.accept.call(made)
		else:
			_hand_over()
	Sfx.play("select", -6.0)
	_leave()


func _hand_over() -> void:
	var w := world()
	_f.look = _actor.look.duplicate(true)
	_f.look0 = _actor.look0.duplicate(true)
	Workshop.set_card(_f, Workshop.card_of(_actor))
	_f.height_cm = _actor.height_cm
	_f.reach_cm = _actor.reach_cm
	_f.natural_kg = _actor.natural_kg
	FaceDesign.reserve(w, _f)
	if w.has_meta(&"visual_index"):
		w.remove_meta(&"visual_index")
	GameManager.rev += 1
	GameManager.save_now()


func _leave() -> void:
	_editing = false
	UIManager.back()
