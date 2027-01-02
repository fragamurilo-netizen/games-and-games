extends "res://scripts/ui/fightweek/week_act.gd"
## Ensaio do cartaz: o rival sai, ele entra, seis cliques. O fotógrafo pede, a moldura fecha e a pose precisa estar no ponto quando
## o flash dispara. No fim vem a folha de contato: uma foto vai para a rua, e o cartaz fica guardado para sempre.
const Promo := preload("res://scripts/systems/athlete_promo.gd")
const Booth := preload("res://scripts/ui/fightweek/photo_cam.gd")
const Poster := preload("res://scripts/ui/fightweek/shoot_poster.gd")
const SHOTS := 6
const MULT := [1.0, 1.5, 2.0, 2.5, 3.0]
## Pose -> botão, pedido do fotógrafo, atuação, segundos até chegar no ponto e quanto tempo ela segura firme.
const POSES := {
	"guarda": ["Guarda", "Guarda alta!", "guarda", {}, 0.32, 0.24],
	"cruza": ["Braços cruzados", "Cruza os braços.", "cruza", {}, 0.34, 0.26],
	"muque": ["Muque", "Mostra o muque!", "muque", {"kind": 0}, 0.34, 0.22],
	"alto": ["Punho no alto", "Punho lá em cima!", "muque", {"kind": 2}, 0.34, 0.22],
	"soco": ["Soco na lente", "Bate na minha lente!", "golpe", {"k": "direto"}, 0.18, 0.13],
	"aponta": ["Apontar", "Aponta pra mim!", "aponta", {}, 0.28, 0.22],
	"quieto": ["Dedo na boca", "Manda calar a boca!", "quieto", {}, 0.34, 0.24],
	"orelha": ["Mão no ouvido", "Cadê o barulho?", "orelha", {}, 0.34, 0.24],
	"peito": ["Mão no peito", "Mão no peito.", "peito", {}, 0.36, 0.26],
	"sorri": ["Sorriso", "Agora um sorriso.", "encara", {"lean": 0.0}, 0.30, 0.26],
	"encara": ["Encarar a lente", "Me encara.", "encara", {"lean": 0.16, "fists": 0.9}, 0.34, 0.26],
	"baixa": ["Cabeça baixa", "Cabeça baixa. Respira.", "baixa", {}, 0.38, 0.28],
}
const BOOK := {
	"agradecer": ["peito", "sorri", "alto", "cruza"],
	"cartaz": ["guarda", "cruza", "muque", "soco"],
	"provocar": ["aponta", "quieto", "orelha", "soco"],
	"silencio": ["encara", "cruza", "baixa", "guarda"],
}
## Quanto a moldura fecha por segundo.
const SHUT := 1.15

var _booth: Booth
var _phase := "entra"
var _vibe := "cartaz"
var _poses: Array = []
var _ask := ""
var _turn := -1
var _left := 9.0
var _pose := ""
var _since := -1.0
var _photos: Array = []
var _streak := 0
var _best_run := 0
var _points := 0.0
var _white := 0.0
var _word := ""
var _word_t := 9.0
var _word_ok := true
var _seen := 9.0 ## segundos desde a última foto
var _his := {}
var _pick := -1
var _sheet: Control
var _sheet_t := -1.0
var _hits := 0
var _big := Rect2()
var _small := Rect2()
var _shot_name := ""


func _enter() -> void:
	meter = false
	noise = 0.0
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	var ph: RefCounted = cast.foto
	var mark: Vector2 = stage.spots.modelo
	_booth = Booth.new()
	add_child(_booth)
	_booth.open(view, art.left, art.right)
	_shot_name = I18n.t("Fotógrafa") if int(ph.rig.face.get("fem", 0)) == 1 else I18n.t("Fotógrafo")
	stand(op, mark, PI * 0.5)
	stand(me, Vector2(3.5, 0.35), PI)
	stand(ph, stage.spots.fotografo, (mark - (stage.spots.fotografo as Vector2)).angle())
	ph.perform("foto")
	_rival_photo()
	frame(Vector3(0.75 if not tall() else 1.25, 0.98, -0.5), Vector2(4.4 if not tall() else 2.5, 2.1), Vector3(0.14, 0.07, 1.0), 34.0, free_area(false), true, 0.14, 4.5)
	after(0.7, func() -> void:
		walk(op, Vector2(3.9, 1.35), 0.0, 1.25)
		walk(me, mark, PI * 0.5, 1.35, _greet))
	after(1.0, func() -> void: say(ph, _shot_name, I18n.t("Valeu, %s. Próximo!") % o.short_name(), 2))


## O rival é fotografado no mesmo estúdio, com a cartela ainda na tela.
func _rival_photo() -> void:
	var op: RefCounted = cast.op
	var key := ""
	for e: Dictionary in SemanaLuta.estado(w, b).feitos:
		if String(e.passo) == "anuncio" and int(e.fid) == o.id:
			key = String(e.k)
	if key == "":
		key = SemanaLuta.jeito(w, b, o, "anuncio")
	var set_: Array = BOOK.get(key, BOOK.cartaz)
	var pose := String(set_[rng.randi() % 3])
	_strike_pose(op, pose, 0.6)
	drawing += 1
	var got: Dictionary = await _booth.take(op)
	drawing -= 1
	if got.is_empty() or not is_inside_tree():
		return
	_his = {"tex": _texture(got.img), "span": got.span, "cx": got.cx}
	op.perform("")
	op.smile = 0.0


func _texture(img: Image) -> Texture2D:
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A pose já pronta, sem emenda.
func _strike_pose(who: RefCounted, key: String, t: float) -> void:
	var p: Array = POSES[key]
	who.perform(String(p[2]), (p[3] as Dictionary).duplicate())
	who._from = {}
	who._blend = 1.0
	who.act_t = t
	who.smile = 1.0 if key == "sorri" else 0.0
	who.tick(0.0)


func _greet() -> void:
	if _phase != "entra":
		return
	_phase = "escolha"
	hush()
	var me: RefCounted = cast.me
	me.gaze = Vector3.INF
	me.perform("encara", {"lean": 0.0})
	frame(Vector3(0, 1.12, stage.spots.modelo.y), Vector2(1.25, 1.75), Vector3(0.10, 0.02, 1.0), 28.0, free_area(true), true, 0.08, 9.0)
	say(cast.foto, _shot_name, I18n.t("Cinco minutos. Como você quer aparecer?"), 2)
	var rows: Array = []
	for it: Dictionary in SemanaLuta.opcoes(w, b, f, "anuncio"):
		rows.append({"k": it.k, "t": it.n})
	after(0.5, offer.bind(rows))


func _chosen(key: String, i: int) -> void:
	match _phase:
		"escolha":
			_vibe = key
			_poses = BOOK.get(key, BOOK.cartaz)
			_phase = "pronto"
			after(0.35, func() -> void:
				options = []
				# Daqui em diante a tela é a lente dela.
				cast.foto.root.visible = false
				_frame_shoot(true)
				say(cast.foto, _shot_name, I18n.t("Seis cliques. Segura a pose no flash."), 2, 60.0))
			after(2.3, _next)
		"clique":
			_pose = key
			_since = 0.0
			var p: Array = POSES[key]
			var me: RefCounted = cast.me
			var how := (p[3] as Dictionary).duplicate()
			if key == "soco":
				# O punho vem para a lente, na altura do queixo.
				var mark: Vector2 = stage.spots.modelo
				how["target"] = Vector3(mark.x - 0.10, 1.40 * me.root.scale.y, mark.y + 0.86) * M
			me.perform(String(p[2]), how)
			me.smile = 1.0 if key == "sorri" else 0.0
			AudioManager.play("vento" if key == "soco" else "resvala", -20.0, 0.1)
		"folha":
			_pick = i
			_phase = "sai"
			after(0.45, _reveal)


func _frame_shoot(cut: bool) -> void:
	frame(Vector3(0, 1.27, stage.spots.modelo.y), Vector2(1.22 if tall() else 1.45, 1.52), Vector3(0.0, 0.01, 1.0), 26.0, Rect2(0.04, 0.155, 0.92, 0.56) if tall() else Rect2(0.22, 0.07, 0.56, 0.78), cut, 0.0, 1.0)


# --- Os cliques ------------------------------------------------------------------------------

func _next() -> void:
	_turn += 1
	if _turn >= SHOTS:
		_contact()
		return
	_phase = "clique"
	var pool := _poses.filter(func(x: String) -> bool: return x != _ask)
	_ask = String(pool[rng.randi() % pool.size()])
	_left = lerpf(2.35, 1.45, float(_turn) / (SHOTS - 1)) + rng.randf_range(-0.10, 0.14)
	_pose = ""
	_since = -1.0
	var rows: Array = []
	for key: String in _poses:
		rows.append({"k": key, "t": I18n.t(String((POSES[key] as Array)[0]))})
	var shown := options_t if not options.is_empty() else 0.0
	offer(rows)
	options_t = maxf(0.26, shown)
	(cast.me as RefCounted).perform("encara", {"lean": 0.0}, true)
	cast.me.smile = 0.0
	say(cast.foto, _shot_name, I18n.t(String((POSES[_ask] as Array)[1])), 2, 90.0)


## Nota da foto: a pose no ponto quando o flash dispara, e a pose que foi pedida.
func _grade() -> float:
	if _since < 0.0:
		return 0.08
	var p: Array = POSES[_pose]
	var rise := float(p[4])
	var hold := float(p[5])
	var q := 1.0
	if _since < rise:
		q = 0.85 * clampf(1.0 - (rise - _since) / rise, 0.0, 1.0)
	elif _since > rise + hold:
		q = 0.85 * clampf(1.0 - (_since - rise - hold) / 0.45, 0.0, 1.0)
	return maxf(0.08, q * (1.0 if _pose == _ask else 0.72))


func _click() -> void:
	_phase = "foto"
	var q := _grade()
	view.pop(0.75)
	AudioManager.play("flash", -5.0, 0.06)
	AudioManager.vibrate(24 if q > 0.85 else 10)
	_white = 1.0
	_streak = _streak + 1 if q >= 0.85 else 0
	_best_run = maxi(_best_run, _streak)
	_points += roundf(q * (130.0 if _pose == "soco" and q >= 0.85 else 100.0)) * float(MULT[mini(_streak, MULT.size() - 1)])
	_word_ok = q >= 0.85
	_word_t = 0.0
	if _since < 0.0:
		_word = I18n.t("Sem pose")
	elif q >= 0.85:
		_word = I18n.t(["No ponto", "Essa é capa", "Isso", "De novo", "Essa também"][mini(_streak - 1, 4)])
	elif _pose != _ask and q >= 0.6:
		_word = I18n.t("Não foi o que eu pedi")
	elif _since < float((POSES[_pose] as Array)[4]):
		_word = I18n.t("Tremida")
	else:
		_word = I18n.t("Relaxou antes")
	hush()
	_snap(q)


func _snap(q: float) -> void:
	var row := {"q": q, "pose": _pose, "tex": null, "span": 1.3, "cx": 0.0}
	drawing += 1
	var got: Dictionary = await _booth.take(cast.me, 44.0 if _pose == "soco" else 24.0)
	drawing -= 1
	if not is_inside_tree():
		return
	if not got.is_empty():
		row["tex"] = _texture(got.img)
		row["span"] = got.span
		row["cx"] = got.cx
	_photos.append(row)
	_seen = 0.0
	after(0.72, _next)


func _contact() -> void:
	_phase = "folha"
	hush()
	_pick = -1
	var rows: Array = []
	for i in _photos.size():
		rows.append({"k": str(i), "t": ""})
	offer(rows)
	_hover = -1
	cast.me.perform("")
	cast.me.smile = 0.0


func _top() -> int:
	var best := 0
	for i in _photos.size():
		if float(_photos[i].q) > float(_photos[best].q):
			best = i
	return best


# --- O cartaz --------------------------------------------------------------------------------

func _reveal() -> void:
	_phase = "cartaz"
	options = []
	var mine: Dictionary = _photos[_pick]
	_sheet = Poster.new()
	add_child(_sheet)
	var s := k()
	var room := size - Vector2(24.0, 64.0) * s
	var high := minf(room.y, room.x / Poster.SHAPE)
	_big = Rect2((size - Vector2(high * Poster.SHAPE, high)) * 0.5 + Vector2(0, 12.0 * s), Vector2(high * Poster.SHAPE, high))
	if tall():
		var h := minf(size.y * 0.50, (size.x - 40.0 * s) / Poster.SHAPE)
		_small = Rect2((size.x - h * Poster.SHAPE) * 0.5, 54.0 * s, h * Poster.SHAPE, h)
	else:
		var h := size.y - 48.0 * s
		_small = Rect2(size.x * 0.29 - h * Poster.SHAPE * 0.5, 24.0 * s, h * Poster.SHAPE, h)
	_sheet.position = _big.position
	_sheet.size = _big.size
	_sheet.t = 0.0
	_sheet.make(w, b, f, mine, _his)
	_sheet_t = 0.0
	_keep(mine)
	AudioManager.play("vento", -14.0, 0.0)


func _keep(mine: Dictionary) -> void:
	drawing += 1
	var path: String = await Poster.bake(self, w, b, f, mine, _his, "%d_%d" % [GameManager.slot, b.id], view.quality.level >= 2)
	drawing -= 1
	if path != "":
		Promo.keep_poster(w, {"b": b.id, "p": path, "w": ev.week, "o": o.id, "n": o.short_name(), "t": RealOrgs.title_of(w, ev, false)})


func _tick(delta: float) -> void:
	_white = maxf(0.0, _white - delta * 4.2)
	_word_t += delta
	_seen += delta
	var me: RefCounted = cast.me
	var op: RefCounted = cast.op
	for face: MeshInstance3D in stage.lamps:
		(face.material_override as StandardMaterial3D).albedo_color = Color(0.72, 0.74, 0.78).lerp(Color(2.4, 2.4, 2.4), _white)
	if _phase == "entra":
		# Os dois se cruzam na porta do estúdio, e ninguém desvia o olho.
		var near := (me.at as Vector2).distance_to(op.at) < 2.6 * M
		me.gaze = op.head if near else Vector3.INF
		op.gaze = me.head if near else Vector3.INF
		return
	if _phase == "clique":
		_left -= delta
		if _since >= 0.0:
			_since += delta
			var p: Array = POSES[_pose]
			if _pose == "soco" and me.act == "golpe" and _since < 0.42:
				# O braço fica esticado um instante: é a foto.
				me.act_t = minf(me.act_t, 0.20)
			if _since > float(p[4]) + float(p[5]) + 0.18 and me.act != "encara":
				me.perform("encara", {"lean": 0.0})
				me.smile = 0.0
		if _left <= 0.0:
			_click()
	elif _phase == "foto" and _pose == "soco" and me.act == "golpe" and _word_t < 0.25:
		me.act_t = minf(me.act_t, 0.20)
	elif _phase == "cartaz":
		_sheet_t += delta
		_sheet.t = clampf(_sheet_t / 1.7, 0.0, 1.0)
		for i in 4:
			var at: float = [0.20, 0.42, 0.92, 1.16][i]
			if _hits == i and _sheet_t >= at:
				_hits += 1
				AudioManager.play("impacto_grave" if i >= 2 else "vento", -7.0 if i >= 2 else -11.0, 0.05)
				AudioManager.vibrate(18)
		var q := smoothstep(2.9, 3.4, _sheet_t)
		_sheet.position = _big.position.lerp(_small.position, q)
		_sheet.size = _big.size.lerp(_small.size, q)
		_sheet.place()
		if _sheet_t > 3.5:
			_finish()


func _finish() -> void:
	_phase = "fim"
	var sum := 0.0
	var good := 0
	for r: Dictionary in _photos:
		sum += float(r.q)
		good += int(float(r.q) >= 0.85)
	var q := float(_photos[_pick].q)
	var score := 0.6 * q + 0.4 * sum / maxf(1.0, _photos.size())
	var head_ := I18n.t("Cartaz de noite grande") if score > 0.82 else (I18n.t("Cartaz na rua") if score > 0.5 else I18n.t("Saiu tremida"))
	var rows: Array = [[I18n.t("Fotos no ponto"), I18n.t("%d de %d") % [good, _photos.size()], good * 2 >= _photos.size()]]
	if _best_run >= 2:
		rows.append([I18n.t("Seguidas"), str(_best_run), true])
	var got: int = (Promo.state(w).posters as Array).size()
	close({"k": _vibe, "s": score, "mark": _points, "unit": " " + I18n.t("pts"), "head": head_, "rows": rows,
		"said": I18n.t("%s cartaz da carreira") % Fmt.ordinal(got) if got > 0 else ""})


# --- Entrada ---------------------------------------------------------------------------------

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or UIManager.has_modal():
		return
	if _phase == "clique" and e is InputEventKey and e.pressed and not e.echo:
		var i := [KEY_U, KEY_I, KEY_J, KEY_K].find(e.physical_keycode if e.physical_keycode != 0 else e.keycode)
		if i >= 0:
			touch = false
			pad = false
			_take(i)
			get_viewport().set_input_as_handled()
			return
	if _phase == "folha" and chosen < 0:
		var by := 0
		var ok := false
		var cols := 2 if tall() else 3
		if e is InputEventKey and e.pressed:
			match e.keycode:
				KEY_LEFT, KEY_A: by = -1
				KEY_RIGHT, KEY_D: by = 1
				KEY_UP, KEY_W: by = -cols
				KEY_DOWN, KEY_S: by = cols
				KEY_ENTER, KEY_SPACE, KEY_E, KEY_KP_ENTER: ok = true
			if by != 0 or ok:
				pad = false
		elif e is InputEventJoypadButton and e.pressed:
			match e.button_index:
				JOY_BUTTON_DPAD_LEFT: by = -1
				JOY_BUTTON_DPAD_RIGHT: by = 1
				JOY_BUTTON_DPAD_UP: by = -cols
				JOY_BUTTON_DPAD_DOWN: by = cols
				JOY_BUTTON_A: ok = true
			if by != 0 or ok:
				pad = true
		if by != 0 or ok:
			touch = false
			if _hover < 0:
				_hover = _top()
			elif by != 0:
				_hover = posmod(_hover + by, options.size())
				AudioManager.play("resvala", -26.0, 0.1)
			else:
				_take(_hover)
			get_viewport().set_input_as_handled()
			return
	super._input(e)


# --- Desenho ---------------------------------------------------------------------------------

func _draw() -> void:
	if _phase in ["folha", "sai", "cartaz", "fim"]:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0B0B0C"))
	super._draw()


func _paint(s: float) -> void:
	if _phase in ["clique", "foto"]:
		_finder(s)
		_strip_of(s)
		if _word_t < 1.0:
			shout(s, _word, _word_t + 0.35, Color.WHITE if _word_ok else Color("#FF8A7A"), 0.74 if not tall() else 0.72, 62.0 if _word_ok else 42.0)
	if _white > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _white * _white * (0.25 if AppSettings.reduce_motion else 0.9)))


## Visor: a moldura fecha no atleta, e a marca fixa diz a hora de armar a pose.
func _finder(s: float) -> void:
	var me: RefCounted = cast.me
	var at := Vector3((me.at as Vector2).x, 1.36 * M, (me.at as Vector2).y)
	var mid: Vector2 = view.on_screen(at)
	var unit := absf((view.on_screen(at + Vector3(0, 0.5 * M, 0)) as Vector2).y - mid.y)
	var half := Vector2(0.74, 0.86) * unit
	if _phase == "clique":
		var p: Array = POSES[_ask]
		var aim := 1.0 + SHUT * (float(p[4]) + float(p[5]) * 0.5)
		var width := SHUT * float(p[5]) * 0.5
		var tint := Color(1, 1, 1, 0.55)
		if _since >= 0.0:
			var at_press := _left + _since
			tint = GREEN if at_press >= float((POSES[_pose] as Array)[4]) and at_press <= float((POSES[_pose] as Array)[4]) + float((POSES[_pose] as Array)[5]) else Color("#FF8A7A")
		_corners(mid, half * aim, 2.0 * s + unit * width * 0.40, tint, 0.16)
		var now := 1.0 + SHUT * maxf(0.0, _left)
		_corners(mid, half * minf(now, 3.2), 4.0 * s, Color(1, 1, 1, clampf((3.4 - now) * 1.6, 0.0, 1.0)), 0.34)
	else:
		_corners(mid, half, 5.0 * s, Color(1, 1, 1, 0.9 - 0.9 * smoothstep(0.1, 0.6, _word_t)), 0.34)


func _corners(mid: Vector2, half: Vector2, thick: float, tint: Color, long: float) -> void:
	if tint.a <= 0.0:
		return
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			var c := mid + half * Vector2(x, y)
			draw_rect(Rect2(c, Vector2(-x * half.x * long, -y * thick)).abs(), tint)
			draw_rect(Rect2(c, Vector2(-x * thick, -y * half.y * long)).abs(), tint)


## Filme: as seis fotos, com a última chegando do meio da tela.
func _strip_of(s: float) -> void:
	var cell := Vector2(54.0, 61.0) * s if tall() else Vector2(47.0, 53.0) * s
	var gap := 6.0 * s
	var from := Vector2((size.x - (cell.x + gap) * SHOTS + gap) * 0.5, 56.0 * s) if tall() else Vector2(26.0 * s, 24.0 * s)
	var along := Vector2(cell.x + gap, 0)
	for i in SHOTS:
		var r := Rect2(from + along * i, cell)
		draw_rect(r, Color(0.04, 0.04, 0.05, 0.72))
		if i < _photos.size():
			var q := 1.0
			if i == _photos.size() - 1 and not AppSettings.reduce_motion:
				q = smoothstep(0.0, 1.0, clampf((_seen - 0.10) / 0.34, 0.0, 1.0))
			var big := Rect2(size * 0.5 - Vector2(0.889, 1.0) * size.y * 0.2, Vector2(0.889, 1.0) * size.y * 0.4)
			var box := Rect2(big.position.lerp(r.position, q), big.size.lerp(r.size, q))
			if q > 0.0:
				_photo(box, _photos[i], s)
		draw_rect(r, Color(1, 1, 1, 0.9 if i == _photos.size() and _phase == "clique" else 0.28), false, maxf(1.0, 1.5 * s))
	# Pontos e embalo.
	var px := roundi((34.0 if tall() else 42.0) * s)
	var text := Fmt.thousands(roundi(_points))
	var at := Vector2(18.0 * s, from.y + cell.y + 40.0 * s) if tall() else Vector2(from.x, from.y + cell.y + 46.0 * s)
	draw_string_outline(_bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, roundi(6.0 * s), Color(0, 0, 0, 0.55))
	draw_string(_bold, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
	if _streak > 0:
		var x := at.x + _bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 12.0 * s
		var tag := "x" + Fmt.dec(float(MULT[mini(_streak, MULT.size() - 1)]), 1).trim_suffix(",0").trim_suffix(".0")
		var box := Rect2(x, at.y - 26.0 * s, 58.0 * s, 31.0 * s)
		draw_rect(box, RED)
		PosterLabel.print_line(self, box, tag, roundi(24.0 * s), Color.WHITE, 100.0, HORIZONTAL_ALIGNMENT_CENTER)


func _photo(box: Rect2, row: Dictionary, s: float) -> void:
	var paper := (art.left as Color).lerp(Color("#9A9CA2"), 0.72)
	draw_rect(box, paper.darkened(0.10))
	if row.tex != null:
		draw_texture_rect(row.tex, box, false)
	if float(row.q) < 0.5:
		draw_rect(box, Color(0.05, 0.05, 0.06, 0.38))
	draw_rect(box, Color("#0B0B0C"), false, maxf(1.0, 2.0 * s))


func _strips(s: float, foot: float) -> float:
	match _phase:
		"clique", "foto":
			return _pads(s, foot)
		"folha", "sai":
			return _sheet_of(s)
	return super._strips(s, foot)


## As quatro poses: duas por linha no celular em pé, uma fileira no computador.
func _pads(s: float, foot: float) -> float:
	var cols := 2 if tall() else 4
	var gap := 8.0 * s
	var wide := size.x - 32.0 * s if tall() else minf(size.x - 60.0 * s, 860.0 * s)
	var cell := Vector2((wide - gap * (cols - 1)) / cols, (64.0 if touch else 48.0) * s)
	var x0 := (size.x - wide) * 0.5
	var rows := ceili(float(options.size()) / cols)
	var top := foot - cell.y * rows - gap * (rows - 1)
	for i in options.size():
		var r := Rect2(Vector2(x0 + (cell.x + gap) * (i % cols), top + (cell.y + gap) * (i / cols)), cell)
		_cells.append(r)
		var hot := chosen == i
		var faded := chosen >= 0 and not hot
		var tape := RED if hot else PAPER
		tape.a = 0.34 if faded else 0.97
		TapeBox.paint(get_canvas_item(), r, tape, 6.0 * s, 0.0, 0.0, not faded)
		var ink := Color.WHITE if hot else INK
		ink.a = 0.5 if faded else 1.0
		var left := 12.0 * s
		if not touch:
			if pad:
				PadIcons.paint(self, GLYPHS[i], r.position + Vector2(24.0 * s, cell.y * 0.5), 27.0 * s)
			else:
				draw_string(_bold, r.position + Vector2(14.0 * s, cell.y * 0.5 + 8.0 * s), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 20.0 * s, roundi(23.0 * s), ink)
			left = 42.0 * s
		PosterLabel.print_line(self, Rect2(r.position + Vector2(left, 0), Vector2(cell.x - left - 12.0 * s, cell.y)), String(options[i].t).to_upper(), roundi(23.0 * s), ink, 92.0,
			HORIZONTAL_ALIGNMENT_CENTER if touch else HORIZONTAL_ALIGNMENT_LEFT)
	return top


## Folha de contato: as seis, com o círculo de lápis do fotógrafo na preferida.
func _sheet_of(s: float) -> float:
	var cols := 2 if tall() else 3
	var rows := ceili(float(_photos.size()) / cols)
	var gap := 12.0 * s
	var head_h := 112.0 * s if tall() else 74.0 * s
	var room := Vector2(size.x - 40.0 * s, size.y - head_h - 30.0 * s)
	var high := minf((room.y - gap * (rows - 1)) / rows, (room.x - gap * (cols - 1)) / cols / 0.889)
	var cell := Vector2(high * 0.889, high)
	var from := Vector2((size.x - cell.x * cols - gap * (cols - 1)) * 0.5, head_h + (room.y - cell.y * rows - gap * (rows - 1)) * 0.5)
	PosterLabel.print_line(self, Rect2(20.0 * s, (52.0 if tall() else 14.0) * s, size.x - (40.0 if tall() else 240.0) * s, 52.0 * s), I18n.t("Qual vai para a rua?").to_upper(), roundi((40.0 if tall() else 44.0) * s), Color.WHITE, 105.0)
	var top := _top()
	for i in _photos.size():
		var slide := 1.0 - pow(1.0 - clampf((options_t - 0.07 * i) / 0.24, 0.0, 1.0), 3.0)
		var r := Rect2(from + Vector2((cell.x + gap) * (i % cols), (cell.y + gap) * (i / cols) + 30.0 * s * (1.0 - slide)), cell)
		_cells.append(r)
		if slide <= 0.0:
			continue
		_photo(r, _photos[i], s)
		var on := chosen == i or _hover == i or _down == i
		if chosen >= 0 and chosen != i:
			draw_rect(r, Color(0.04, 0.04, 0.05, 0.66))
		if on:
			draw_rect(r, RED if chosen == i else Color.WHITE, false, 5.0 * s)
		if i == top and options_t > 0.75 and chosen < 0:
			_pencil(r, clampf((options_t - 0.75) / 0.4, 0.0, 1.0), s)
	return size.y


## Volta de lápis vermelho, feita à mão.
func _pencil(r: Rect2, grow: float, s: float) -> void:
	var line := PackedVector2Array()
	var c := r.get_center()
	for i in int(52.0 * grow):
		var a := -2.1 + TAU * 1.12 * i / 51.0
		var wob := 1.0 + 0.025 * sin(a * 3.0 + 1.0) + 0.05 * i / 51.0
		line.append(c + Vector2(cos(a) * r.size.x * 0.45, sin(a) * r.size.y * 0.44) * wob)
	if line.size() > 2:
		draw_polyline(line, Color("#E0251F"), 4.5 * s, true)


func bot(_t: float, bad := false) -> void:
	match _phase:
		"escolha":
			if options_t > 0.9 and chosen < 0 and not options.is_empty():
				_take(ROBOT)
		"clique":
			if chosen < 0:
				var p: Array = POSES[_ask]
				var lead := float(p[4]) + float(p[5]) * 0.5
				if _left <= (lead if not bad else (1.15 if _turn % 2 == 0 else 0.10)):
					_take(_poses.find(_ask) if not bad or _turn != 2 else (_poses.find(_ask) + 1) % 4)
		"folha":
			if options_t > 1.6 and chosen < 0:
				_take(_top())


static var ROBOT := 1
