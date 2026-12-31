class_name VersusCard
extends Control
## A tela de confronto da apresentação (4.46): os dois atletas da cabeça ao peito, um de cada lado, com a luta e o
## cinturão no alto, as medidas no meio e os nomes com o VS embaixo. Vale para todas as ligas e para o boxe.
## Os bustos são a foto do atleta (quando os dois têm), o modelo 3D da luta ou o retrato da ficha: `AppSettings.versus_face`.
## Fica por cima do palco (ou do 3D). O modelo 3D é fotografado uma vez, durante a entrada, e sai da memória: a tela só mostra a imagem.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Ink := preload("res://scripts/ui/fight2d/broadcast_score.gd")
const FACES := [["0", "Automático"], ["1", "Modelo 3D"], ["2", "Foto ou retrato"]]
const PAPER := Color("#E4E7EC")
const NIGHT := Color("#07090F")

var stage: FightStage2D
var _front := Control.new()
var _busts: Array[Control] = [null, null]
var _shots: Array[SubViewport] = [null, null]
var _models: Array[Node3D] = [null, null]
var _k := 0.0
var _t := 0.0
var _wait := 0.0
var _flags: Array[FlagView] = []


static func faces() -> Array:
	return FACES.map(func(row: Array) -> Array: return [row[0], I18n.t(String(row[1]))])


static func pick(key: String) -> void:
	AppSettings.versus_face = int(key)
	AppSettings.save_settings()


func _init(to: FightStage2D) -> void:
	stage = to
	name = "Confronto"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.draw.connect(_draw_front)
	add_child(_front)


## O palco chama a cada quadro: `k` é quanto a ficha está na tela.
func tick(delta: float, k: float) -> void:
	if stage._fgt.size() < 2:
		return
	if (stage._intro_p() >= 0.0 or stage._walk_on()) and stage._intro_p() < 0.8:
		# Um atleta por vez e com folga: montar os dois no mesmo quadro trava a entrada no celular.
		_wait -= delta
		for i in 2:
			if _busts[i] == null and (_wait <= 0.0 or k > 0.0):
				_wait = 0.6
				_make(i)
				break
	_develop()
	_t = _t + delta if k > 0.0 else 0.0
	_k = k
	visible = k > 0.0
	if visible:
		position = Vector2.ZERO
		size = get_parent_control().size
		_front.size = size
		_layout()
		queue_redraw()
		_front.queue_redraw()


func uses_3d() -> bool:
	if not Engine.get_main_loop().root.has_node("Portraits"):
		return true
	if AppSettings.versus_face != 0:
		return AppSettings.versus_face == 1
	return stage.spatial_view and not (_photo(0) and _photo(1))


func _photo(i: int) -> bool:
	var path := RealPhotos.path_of(stage._fgt[i])
	return path != "" and FileAccess.file_exists(path)


func _make(i: int) -> void:
	var px := 512 if Quality.current() < Quality.HIGH else 768
	if uses_3d():
		_busts[i] = _model_shot(i, px)
	else:
		# Carregado na hora: as ferramentas com --script (sem autoloads) também compilam o palco.
		var kit: GDScript = load("res://scripts/ui/fight_kit.gd")
		var pic: Control = kit.cutout(stage._wld, stage._fgt[i], px, i == 1)
		pic.custom_minimum_size = Vector2.ZERO
		_busts[i] = pic
	_busts[i].mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_busts[i])
	move_child(_busts[i], i)


func _model_shot(i: int, px: int) -> TextureRect:
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.size = Vector2i(px, px)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var env := ArenaLight.environment(2, Color("#8FB4E8"), Color("#C8CCD2"))
	env.adjustment_contrast = 1.05
	env.ambient_light_energy = 0.2
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	var cam := Camera3D.new()
	cam.environment = env
	vp.add_child(cam)
	var turn := 0.46 if i == 0 else -0.46
	var lamps := Node3D.new()
	lamps.rotation.y = -turn
	vp.add_child(lamps)
	var corner := UfcTv.corner(i)
	# Principal do lado do adversário, preenchimento frio e o contorno na cor do canto.
	var s := -1.0 if i == 0 else 1.0
	for lamp: Array in [[Vector3(2.2, 2.3, 2.2 * -s), Color("#FFF0E2"), 1.4], [Vector3(2.8, 0.3, 2.2 * s), Color("#CFDDF5"), 0.34],
			[Vector3(-2.2, 1.2, 2.4 * s), corner.lightened(0.3), 0.8]]:
		var light := DirectionalLight3D.new()
		lamps.add_child(light)
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		light.look_at_from_position(lamp[0], Vector3.ZERO)
		if lamps.get_child_count() == 1:
			Studio.key_light(light, Quality.current(), 54.0)
	var model := Studio.build(stage._wld, stage._fgt[i], vp, -1, 0.0, stage.rigs[i])
	# Da coroa ao peito, com folga em cima para coque e trança.
	var tall := 2.42
	var top := float(model.get_meta("hair_height", 3.9)) + 0.2
	var at := Vector3(0, top - tall * 0.5, 0)
	cam.fov = 14.0
	cam.current = true
	cam.look_at_from_position(at + Vector3(cos(turn), 0, sin(turn)) * (tall * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)), at)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shots[i] = vp
	_models[i] = model
	model.set_meta("age", 0)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return pic


## A foto fica na textura do quadro; o corpo pode ir embora alguns quadros depois.
func _develop() -> void:
	for i in 2:
		var model := _models[i]
		if model == null:
			continue
		var age := int(model.get_meta("age")) + 1
		model.set_meta("age", age)
		if age > 6 and _shots[i].render_target_update_mode == SubViewport.UPDATE_DISABLED:
			model.queue_free()
			_models[i] = null


# --- Desenho -----------------------------------------------------------------------------------

func _tall() -> bool:
	return size.y > size.x * 1.08


func _u() -> float:
	return minf(size.x / 9.4, size.y / 15.0) if _tall() else minf(size.x / 16.0, size.y / 9.0)


## A faixa dos nomes. Tudo o mais se apoia nela.
func _strip() -> Rect2:
	var u := _u()
	if _tall():
		return Rect2(0, size.y * 0.52, size.x, u * 1.15)
	return Rect2(0, size.y - u * 1.72, size.x, u * 1.05)


func _layout() -> void:
	var strip := _strip()
	var side := minf(size.x * 0.62, strip.position.y * 0.82) if _tall() else minf(size.x * 0.46, strip.position.y * 0.98)
	var slide := (1.0 - _ease(_t / 0.55)) * size.x * 0.12
	for i in 2:
		if _busts[i] == null:
			continue
		var x := size.x * (0.25 if _tall() else 0.19)
		# O retrato da ficha enquadra mais perto que o modelo 3D.
		var wide := side if _busts[i] is TextureRect else side * 0.88
		if i == 1:
			x = size.x - x
		_busts[i].size = Vector2(wide, wide)
		_busts[i].position = Vector2(x - wide * 0.5 + (-slide if i == 0 else slide), strip.position.y + strip.size.y * 0.3 - wide)
		_busts[i].modulate.a = clampf(_k * 1.4, 0.0, 1.0)


func _ease(t: float) -> float:
	return 1.0 if AppSettings.reduce_motion else 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 3.0)


func _accent() -> Color:
	var c: Color = stage._look.get("accent", stage._org)
	return UfcTv.GOLD if bool(stage.bout_info.get("title", false)) else c


func _draw() -> void:
	var a := clampf(_k * 1.6, 0.0, 1.0)
	var top := Color(NIGHT.lerp(stage._org, 0.16), a)
	var low := Color(NIGHT, a)
	draw_polygon([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)], [top, top, low, low])
	var t := 0.0 if AppSettings.reduce_motion else _t
	_truss(a)
	var tints := [stage._org.lightened(0.25), UfcTv.corner(0).lightened(0.2), _accent().lightened(0.1), UfcTv.corner(1).lightened(0.2), Color("#DCE6F5")]
	for n in 14:
		# Refletores da treliça, um para cada lado, balançando devagar.
		var x := size.x * (0.04 + 0.92 * float(n) / 13.0)
		var from := Vector2(x, size.y * _arc(x / size.x))
		var way := (-1.0 if n % 2 == 0 else 1.0) * (0.42 + 0.16 * sin(t * 0.5 + n * 1.7))
		var far := from + Vector2(way * size.y * 1.1, size.y * 1.15)
		_beam(from, far, size.y * 0.055, Color(tints[n % tints.size()], 0.2 * a))
		draw_circle(from, _u() * 0.09, Color(1, 1, 1, 0.85 * a))
	for i in 2:
		# Luz do canto atrás de cada atleta.
		var at := Vector2(size.x * (0.2 if i == 0 else 0.8), _strip().position.y * 0.62)
		_glow(at, minf(size.x * 0.3, size.y * 0.5), Color(UfcTv.corner(i), 0.34 * a))


func _arc(x: float) -> float:
	return 0.035 + 0.09 * pow(absf(x - 0.5) * 2.0, 2.0)


func _truss(a: float) -> void:
	var steel := Color(0.36, 0.4, 0.48, 0.5 * a)
	var up := PackedVector2Array()
	var down := PackedVector2Array()
	for n in 29:
		var x := float(n) / 28.0
		up.append(Vector2(x * size.x, size.y * (_arc(x) - 0.03)))
		down.append(Vector2(x * size.x, size.y * _arc(x)))
	draw_polyline(up, steel, maxf(1.0, _u() * 0.05), true)
	draw_polyline(down, steel, maxf(1.0, _u() * 0.05), true)
	for n in 28:
		draw_line(up[n] if n % 2 == 0 else down[n], down[n + 1] if n % 2 == 0 else up[n + 1], steel, maxf(1.0, _u() * 0.025), true)


func _beam(from: Vector2, to: Vector2, wide: float, c: Color) -> void:
	var side := (to - from).orthogonal().normalized() * wide
	var off := Color(c, 0.0)
	draw_polygon([from, to - side, to], [c, off, Color(c, c.a * 0.25)])
	draw_polygon([from, to, to + side], [c, Color(c, c.a * 0.25), off])


func _glow(at: Vector2, r: float, c: Color) -> void:
	var pts := PackedVector2Array([at])
	var cols := PackedColorArray([c])
	for n in 33:
		pts.append(at + Vector2.from_angle(TAU * n / 32.0) * r)
		cols.append(Color(c, 0.0))
	for n in 32:
		draw_polygon([pts[0], pts[n + 1], pts[n + 2]], [cols[0], cols[1], cols[1]])


func _write(font: Font, box: Rect2, text: String, share: float, c: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	Ink.text(_front, box, text, font, share, c, align)


func _draw_front() -> void:
	var a := clampf(_k * 1.6, 0.0, 1.0)
	_draw_head(a)
	_draw_names(a)
	_draw_table(a)


func _draw_head(a: float) -> void:
	var u := _u()
	var box := Rect2(size.x * 0.5 - u * 4.4, u * (1.7 if _tall() else (0.7 if stage._tv_mark() != null else 1.1)), u * 8.8, u * 2.4)
	var info := stage.bout_info
	var mark := stage._tv_mark()
	var y := box.position.y
	if mark != null:
		var space := Rect2(box.position, Vector2(box.size.x, u * 0.9))
		if a > 0.5:
			Ink.mark(_front, space, mark)
		y = space.end.y + u * 0.1
	var gold := bool(info.get("title", false))
	var c := UfcTv.GOLD.lightened(0.28) if gold else Color.WHITE
	var div := I18n.t(String(info.get("div", ""))).to_upper()
	var kind := I18n.t("DISPUTA DE CINTURÃO") if gold else I18n.t(String(info.get("slot", ""))).to_upper()
	for n in 2:
		# Sombra curta embaixo da letra, como metal sobre a tela.
		var off := Vector2(0, u * 0.05) if n == 0 else Vector2.ZERO
		var ink := Color(0, 0, 0, 0.8 * a) if n == 0 else Color(c, a)
		_write(UfcTv.heavy(), Rect2(Vector2(box.position.x, y) + off, Vector2(box.size.x, u * 0.78)), div, 0.98, ink)
		_write(UfcTv.heavy(), Rect2(Vector2(box.position.x, y + u * 0.76) + off, Vector2(box.size.x, u * 0.5)), kind, 0.92, ink if n == 0 else Color(c.lerp(PAPER, 0.4), a))


func _draw_names(a: float) -> void:
	var u := _u()
	var r := _strip()
	var acc := _accent()
	var open := _ease(_t / 0.45)
	var half := r.size.x * 0.5 * open
	var mid := r.get_center().x
	var clear := Color(NIGHT, 0.0)
	var full := Color(NIGHT.lerp(acc, 0.2), 0.95 * a)
	for s: float in [-1.0, 1.0]:
		var end := mid + s * half
		var body := mid + s * half * 0.8
		_front.draw_polygon([Vector2(mid, r.position.y), Vector2(body, r.position.y), Vector2(body, r.end.y), Vector2(mid, r.end.y)], [full, full, full, full])
		_front.draw_polygon([Vector2(body, r.position.y), Vector2(end, r.position.y), Vector2(end, r.end.y), Vector2(body, r.end.y)], [full, clear, clear, full])
		var line := Color(acc, a)
		var gone := Color(acc, 0.0)
		for y: float in [r.position.y, r.end.y - u * 0.06]:
			_front.draw_polygon([Vector2(mid, y), Vector2(end, y), Vector2(end, y + u * 0.06), Vector2(mid, y + u * 0.06)], [line, gone, gone, line])
	var vs := Rect2(mid - u * 0.62, r.position.y - u * 0.16, u * 1.24, r.size.y + u * 0.32)
	var cut := u * 0.22
	_front.draw_colored_polygon(PackedVector2Array([vs.position + Vector2(cut, 0), Vector2(vs.end.x, vs.position.y), vs.end - Vector2(cut, 0), Vector2(vs.position.x, vs.end.y)]), Color(acc, a))
	_write(UfcTv.heavy(), vs, "VS", 0.6, Color(Color.WHITE if acc.get_luminance() < 0.42 else NIGHT, a))
	var ink := smoothstep(0.3, 1.0, open) * a
	for i in 2:
		var x := u * 0.5 if i == 0 else vs.end.x + u * 0.2
		var box := Rect2(x, r.position.y, vs.position.x - u * 0.7, r.size.y)
		_write(UfcTv.heavy(), box, String((stage._info[i] as Dictionary).name), 0.7 if not _tall() else 0.52, Color(1, 1, 1, ink), HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT)
		var rank := stage._rank_tag(i)
		if rank != "":
			var chip := Rect2(vs.position.x - u * 1.05 if i == 0 else vs.end.x + u * 0.2, r.position.y - u * 0.62, u * 0.85, u * 0.5)
			_front.draw_rect(chip, Color(UfcTv.GOLD if rank in ["C", "IC"] else PAPER, ink))
			_write(UfcTv.num(), chip, rank if rank in ["C", "IC"] else "#" + rank, 0.82, Color(NIGHT, ink))


func rows() -> Array:
	var out := [["PAÍS", "", ""]]
	var tape := stage._tape
	if tape.size() == 2:
		out.append(["CARTEL", String(tape[0][0]), String(tape[1][0])])
		out.append(["IDADE", String(tape[0][1]), String(tape[1][1])])
		out.append(["ALTURA", String(tape[0][2]), String(tape[1][2])])
	out.append(["PESO", stage._weigh_in(stage._fgt[0]), stage._weigh_in(stage._fgt[1])])
	if tape.size() == 2:
		out.append(["ENVERGADURA", String(tape[0][3]), String(tape[1][3])])
	return out.filter(func(row: Array) -> bool: return row[0] == "PAÍS" or String(row[1]) != "—" or String(row[2]) != "—")


func _draw_table(a: float) -> void:
	var u := _u()
	var list := rows()
	var strip := _strip()
	var rh := u * (0.72 if _tall() else 0.62)
	var wide := minf(size.x * 0.92, u * 8.6) if _tall() else u * 5.5
	var x := (size.x - wide) * 0.5
	var y := strip.end.y + u * 0.55 if _tall() else strip.position.y - u * 0.24 - rh * list.size()
	for n in list.size():
		var row: Array = list[n]
		var show := _ease((_t - 0.25 - 0.09 * n) / 0.35)
		if show <= 0.0:
			continue
		var line := Rect2(x, y + rh * n, wide, rh * 0.84)
		var mid := Rect2(line.position.x + wide * 0.31, line.position.y, wide * 0.38, line.size.y)
		var alpha := a * show
		for i in 2:
			# Chapa clara que sai de trás do rótulo para fora.
			var from := mid.position.x if i == 0 else mid.end.x
			var to := lerpf(from, line.position.x if i == 0 else line.end.x, show)
			var solid := Color(PAPER, 0.96 * alpha)
			var worn := Color(PAPER.darkened(0.24), 0.9 * alpha)
			_front.draw_polygon([Vector2(from, line.position.y), Vector2(to, line.position.y), Vector2(to, line.end.y), Vector2(from, line.end.y)], [worn, solid, solid, worn])
			var cell := Rect2(minf(from, to), line.position.y, absf(to - from), line.size.y)
			if n == 0:
				_flag(i, cell, alpha)
			else:
				_write(UfcTv.num(), cell.grow_individual(-u * 0.08, 0, -u * 0.08, 0), String(row[1 + i]), 0.78, Color(NIGHT, alpha))
		_front.draw_rect(mid, Color(NIGHT.lerp(stage._org, 0.22), 0.97 * alpha))
		_front.draw_rect(Rect2(mid.position, Vector2(mid.size.x, u * 0.04)), Color(_accent(), alpha))
		_write(UfcTv.mid(), mid.grow_individual(-u * 0.05, 0, -u * 0.05, 0), I18n.t(String(row[0])), 0.62, Color(1, 1, 1, alpha))


func _flag(i: int, cell: Rect2, alpha: float) -> void:
	var tall := cell.size.y * 0.8
	var r := Rect2(cell.get_center() - Vector2(tall * 0.72, tall * 0.5), Vector2(tall * 1.44, tall))
	UfcTv.flag(_front, stage._flagp, stage._nat(i), r, alpha)
