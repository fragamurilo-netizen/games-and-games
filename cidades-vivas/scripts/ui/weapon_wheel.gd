class_name WeaponWheel
extends Control
## Roda de armas: segure Tab, o tempo desacelera, o fundo escurece e oito fatias em volta do
## centro mostram as categorias. O mouse aponta a fatia, a rodinha troca entre as armas da
## mesma fatia e soltar o Tab equipa. Tocar Tab rápido continua sendo "próxima arma" (quem
## cuida disso é o Player). Funciona com o inventário novo (p.weapon_slots / p.select_weapon)
## e, sem ele, com a lista antiga (p.weapons + DB.items).

signal weapon_chosen(id: String)

const HOLD := 0.18          # segundos segurando Tab até abrir
const SLOW := 0.25          # escala de tempo com a roda aberta
const ACCENT := Color("ff6b4a")
const TXT := Color(0.96, 0.96, 0.94)
const DIM := Color(0.70, 0.72, 0.75)
## As oito fatias, no sentido do relógio a partir de cima. Cada uma junta categorias de
## data/weapons.json.
const SLICES := [
	{"nome": "Mãos", "cats": ["maos"]},
	{"nome": "Corpo a corpo", "cats": ["branca", "contundente"]},
	{"nome": "Pistolas", "cats": ["pistola", "revolver", "artesanal"]},
	{"nome": "Submetralhadoras", "cats": ["submetralhadora"]},
	{"nome": "Espingardas", "cats": ["espingarda"]},
	{"nome": "Fuzis", "cats": ["fuzil"]},
	{"nome": "Pesadas e arremesso", "cats": ["pesada", "arremesso"]},
	{"nome": "Não letais", "cats": ["nao_letal"]},
]
## Categoria das armas antigas (antes do inventário novo).
const LEGACY_CAT := {"punhos": "maos", "pe_de_cabra": "contundente", "pistola": "pistola"}

var game: Node
var f_big: Font
var f_med: Font
var f_body: Font
var is_open := false
var _hold_t := -1.0
var _buckets: Array = []      # por fatia: Array de slots
var _pick := [] as Array      # índice escolhido dentro de cada fatia
var _hover := -1
var _current := ""
var _time_before := 1.0
var _forced := -1


func setup(g: Node, big: Font, med: Font, body: Font) -> void:
	game = g
	f_big = big
	f_med = med
	f_body = body
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	for i in SLICES.size():
		_pick.append(0)


## Lista de armas do jogador, no formato {id, nome, categoria, municao, reserva}.
func slots() -> Array:
	var p: Node = game.player
	if p.has_method("weapon_slots"):
		return p.call("weapon_slots")
	var out: Array = []
	for w: String in p.get("weapons"):
		var it: Dictionary = DB.items.get(w, {})
		out.append({"id": w, "nome": String(it.get("nome", w)), "categoria": LEGACY_CAT.get(w, String(it.get("categoria", "branca"))),
			"municao": int(p.get("ammo")) if w == "pistola" else -1, "reserva": -1})
	return out


func current_id() -> String:
	return String(game.player.get("weapon"))


func _slice_of(cat: String) -> int:
	for i in SLICES.size():
		if cat in SLICES[i]["cats"]:
			return i
	return 1


func _refresh() -> void:
	_buckets.clear()
	for i in SLICES.size():
		_buckets.append([])
	for s: Dictionary in slots():
		_buckets[_slice_of(String(s.get("categoria", "")))].append(s)
	_current = current_id()
	for i in SLICES.size():
		var b: Array = _buckets[i]
		_pick[i] = clampi(_pick[i], 0, maxi(b.size() - 1, 0))
		for j in b.size():
			if String(b[j]["id"]) == _current:
				_pick[i] = j


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh()
	_hover = -1
	_time_before = Engine.time_scale
	Engine.time_scale = SLOW
	queue_redraw()


func close(equip: bool) -> void:
	if not is_open:
		return
	is_open = false
	_forced = -1
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Engine.time_scale = _time_before if _time_before > 0.0 else 1.0
	if equip and _hover >= 0:
		var b: Array = _buckets[_hover]
		if not b.is_empty():
			var id := String(b[_pick[_hover]]["id"])
			if id != current_id():
				_equip(id)


func _equip(id: String) -> void:
	var p: Node = game.player
	if p.has_method("select_weapon"):
		p.call("select_weapon", id)
	elif p.has_method("_set_weapon"):
		p.call("_set_weapon", id)
	weapon_chosen.emit(id)


## Aponta uma fatia sem mouse (fotos e testes).
func warp_hover(i: int) -> void:
	_forced = i
	_hover = i
	queue_redraw()


func _process(delta: float) -> void:
	if game == null or game.player == null:
		return
	var can := int(game.player.get("mode")) == Player.FOOT and not get_tree().paused
	if Input.is_action_pressed("roda_armas") and can:
		if _hold_t < 0.0:
			_hold_t = 0.0
		# o delta já vem desacelerado: mede em tempo real
		_hold_t += delta / maxf(Engine.time_scale, 0.01)
		if _hold_t >= HOLD and not is_open:
			open()
	else:
		if is_open:
			close(can)
		_hold_t = -1.0
	if is_open:
		var c := size * 0.5
		var m := get_local_mouse_position() - c
		if Pad.active:
			# controle: o analógico direito aponta a fatia (solto, fica na última)
			var rs := Pad.stick(true)
			m = rs * 200.0 if rs.length() > 0.45 else Vector2.ZERO
		if _forced >= 0:
			_hover = _forced
		elif m.length() > 60.0:
			var a := fposmod(atan2(m.y, m.x) + PI * 0.5 + PI / SLICES.size(), TAU)
			_hover = int(a / (TAU / SLICES.size())) % SLICES.size()
		queue_redraw()


## Controle: direcional ← → troca a arma dentro da fatia; soltar L1 confirma.
func _input(ev: InputEvent) -> void:
	if not is_open or not (ev is InputEventJoypadButton) or not ev.pressed:
		return
	var jb := (ev as InputEventJoypadButton).button_index
	if _hover >= 0 and jb in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
		var n: int = (_buckets[_hover] as Array).size()
		if n > 1:
			_pick[_hover] = posmod(_pick[_hover] + (1 if jb == JOY_BUTTON_DPAD_RIGHT else -1), n)
			queue_redraw()
	get_viewport().set_input_as_handled()


func _gui_input(ev: InputEvent) -> void:
	if not is_open:
		return
	if ev is InputEventMouseButton and ev.pressed and _hover >= 0:
		var mb := ev as InputEventMouseButton
		var n: int = (_buckets[_hover] as Array).size()
		if n > 1 and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_pick[_hover] = posmod(_pick[_hover] + (1 if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), n)
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			close(true)
	accept_event()


func _draw() -> void:
	if not is_open:
		return
	var c := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.03, 0.05, 0.55))
	var R := minf(size.y * 0.36, 330.0)
	var r_in := R * 0.42
	var n := SLICES.size()
	var step := TAU / n
	for i in n:
		var mid := -PI * 0.5 + i * step
		var a0 := mid - step * 0.5 + 0.025
		var a1 := mid + step * 0.5 - 0.025
		var hov := i == _hover
		var b: Array = _buckets[i]
		var has := not b.is_empty()
		var has_cur := false
		for s: Dictionary in b:
			if String(s["id"]) == _current:
				has_cur = true
		var pts := PackedVector2Array()
		var seg := 18
		for k in seg + 1:
			var a := lerpf(a0, a1, float(k) / seg)
			pts.append(c + Vector2(cos(a), sin(a)) * (R + (10.0 if hov else 0.0)))
		for k in range(seg, -1, -1):
			var a := lerpf(a0, a1, float(k) / seg)
			pts.append(c + Vector2(cos(a), sin(a)) * r_in)
		var fill := Color(0.08, 0.09, 0.11, 0.80)
		if hov and has:
			fill = Color(0.95, 0.95, 0.93, 0.92)
		elif hov:
			fill = Color(0.25, 0.26, 0.28, 0.85)
		draw_colored_polygon(pts, fill)
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color(ACCENT, 0.9) if has_cur else Color(1, 1, 1, 0.12), 2.0 if has_cur else 1.0, true)
		# texto da fatia
		var lp := c + Vector2(cos(mid), sin(mid)) * (r_in + R) * 0.5
		var ink := Color(0.08, 0.09, 0.11) if hov and has else (TXT if has else Color(1, 1, 1, 0.25))
		if has:
			var s: Dictionary = b[_pick[i]]
			_center_text(lp + Vector2(0, -6), String(s["nome"]).to_upper(), f_med, 19, ink, R * 0.55)
			var ammo := _ammo_text(s)
			if ammo != "":
				_center_text(lp + Vector2(0, 16), ammo, f_body, 15, Color(ink, 0.75), R * 0.55)
			if b.size() > 1:
				_center_text(lp + Vector2(0, 34), "%d/%d" % [_pick[i] + 1, b.size()], f_body, 13, Color(ink, 0.6), R * 0.5)
		else:
			_center_text(lp, "—", f_med, 22, ink, 60)
	# miolo: categoria e arma escolhida
	draw_circle(c, r_in - 8.0, Color(0.04, 0.05, 0.07, 0.9))
	draw_arc(c, r_in - 8.0, 0, TAU, 64, Color(1, 1, 1, 0.10), 1.0, true)
	var title := "ARMAS"
	var sub := "Mouse escolhe · rodinha troca · solte o Tab"
	if _hover >= 0:
		title = String(SLICES[_hover]["nome"]).to_upper()
		var b: Array = _buckets[_hover]
		sub = String(b[_pick[_hover]]["nome"]) if not b.is_empty() else "Nada aqui"
	_center_text(c + Vector2(0, -6), title, f_big, 28, TXT, r_in * 1.7)
	_center_text(c + Vector2(0, 22), sub, f_body, 15, DIM, r_in * 1.7)
	var bar := Rect2(c + Vector2(-22, -40), Vector2(44, 3))
	draw_rect(bar, ACCENT)


func _ammo_text(s: Dictionary) -> String:
	var m := int(s.get("municao", -1))
	if m < 0:
		return ""
	var r := int(s.get("reserva", -1))
	return "%d / %d" % [m, r] if r >= 0 else "%d balas" % m


func _center_text(p: Vector2, t: String, f: Font, fs: int, col: Color, max_w: float) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	while w > max_w and fs > 10:
		fs -= 1
		w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, p + Vector2(-w * 0.5, fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
