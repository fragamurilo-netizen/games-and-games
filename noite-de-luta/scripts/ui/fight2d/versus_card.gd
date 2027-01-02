class_name VersusCard
extends Control
## A ficha dos dois antes do locutor (4.63, sobre a tela de confronto da 4.46): cada um de um lado, do alto da cabeça ao
## peito, com a bandeira apagada atrás e a luz do próprio canto; no meio, só as medidas que se comparam. Vale para todas as
## ligas e para o boxe.
## Os bustos são a foto do atleta (quando os dois têm), o modelo 3D da luta ou o retrato da ficha: `AppSettings.versus_face`.
## As cores, a letra, o fundo e o que se compara são os da transmissão no ar (TvSkin): a do jogo ou a de um pacote da Oficina.
## Fica por cima do palco (ou do 3D). No celular o modelo 3D é fotografado uma vez, durante a entrada, e sai da memória. Da
## imagem Alta em diante ele fica vivo enquanto a ficha está no ar, e a câmera anda devagar em volta dele.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Ink := preload("res://scripts/ui/fight2d/tv_ink.gd")
const TV := preload("res://scripts/ui/fight2d/essential_tv.gd")
const FACES := [["0", "Automático"], ["1", "Modelo 3D"], ["2", "Foto ou retrato"]]
const DIM := Color(0.70, 0.735, 0.79)

var stage: FightStage2D
var _front := Control.new()
var _busts: Array[Control] = [null, null]
var _shots: Array[SubViewport] = [null, null]
var _models: Array[Node3D] = [null, null]
var _eyes: Array[Camera3D] = [null, null]
var _k := 0.0
var _t := 0.0
var _wait := 0.0
## A ficha já foi ao ar nesta luta: o modelo não precisa esperar mais.
var _seen := false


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
	if k <= 0.0 and _k > 0.0:
		_seen = true
	_t = _t + delta if k > 0.0 else 0.0
	_k = k
	_develop()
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
	env.adjustment_contrast = 1.08
	env.tonemap_exposure = 1.0
	env.glow_enabled = false
	var cam := Camera3D.new()
	cam.environment = env
	vp.add_child(cam)
	var turn := TURN if i == 0 else -TURN
	var lamps := Node3D.new()
	lamps.rotation.y = -turn
	vp.add_child(lamps)
	var corner := TvSkin.now().corner(i)
	var glow := 2.5 * float(TvSkin.now().pick("ficha_luz", 1.0))
	# Luz de retrato de pesagem: a principal alta e quente, do lado do adversário, quase sem preenchimento, e dois recortes por
	# trás, o de fora na cor do canto e o de dentro branco, que desenha o ombro e o pescoço.
	var s := -1.0 if i == 0 else 1.0
	env.ambient_light_energy = 0.06
	for lamp: Array in [[Vector3(2.1, 2.5, 2.3 * -s), Color("#FFEAD6"), 2.35], [Vector3(2.8, 0.2, 2.0 * s), Color("#D6DEEE"), 0.13],
			[Vector3(-1.9, 1.3, 2.9 * s), corner, glow], [Vector3(-2.6, 1.9, 1.7 * -s), Color("#E6ECFA"), 1.4]]:
		var light := DirectionalLight3D.new()
		lamps.add_child(light)
		light.light_color = lamp[1]
		light.light_energy = lamp[2]
		light.look_at_from_position(lamp[0], Vector3.ZERO)
		if lamps.get_child_count() == 1:
			Studio.key_light(light, Quality.current(), 54.0)
	var model := Studio.build(stage._wld, stage._fgt[i], vp, -1, 0.0, stage.rigs[i])
	cam.current = true
	_eyes[i] = cam
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_shots[i] = vp
	_models[i] = model
	model.set_meta("age", 0)
	_look(i, 0.0)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return pic


## Da coroa ao peito, com folga em cima para coque e trança. Com `t` a câmera chega um pouco e dá a volta devagar.
const TURN := 0.50
func _look(i: int, t: float) -> void:
	var cam := _eyes[i]
	var model := _models[i]
	if cam == null or model == null:
		return
	var tall := 2.50 - 0.05 * minf(t, 6.0) * 0.5
	var top := float(model.get_meta("hair_height", 3.9)) + 0.2
	var at := Vector3(0, top - tall * 0.5, 0)
	var turn := (TURN - 0.030 * minf(t, 6.0)) * (1.0 if i == 0 else -1.0)
	cam.fov = 14.0
	cam.look_at_from_position(at + Vector3(cos(turn), 0, sin(turn)) * (tall * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)), at)


## Da imagem Alta em diante o busto continua sendo filmado enquanto a ficha está no ar.
func _alive() -> bool:
	return Quality.current() >= Quality.HIGH and not AppSettings.reduce_motion


## A foto fica na textura do quadro; o corpo pode ir embora alguns quadros depois.
func _develop() -> void:
	for i in 2:
		var model := _models[i]
		if model == null:
			continue
		var age := int(model.get_meta("age")) + 1
		model.set_meta("age", age)
		if _alive() and not _seen:
			if _k > 0.0:
				_look(i, _t)
				_shots[i].render_target_update_mode = SubViewport.UPDATE_ONCE
			continue
		if age > 6 and _shots[i].render_target_update_mode == SubViewport.UPDATE_DISABLED:
			model.queue_free()
			_models[i] = null


# --- Desenho -----------------------------------------------------------------------------------

func _tall() -> bool:
	return size.y > size.x * 1.08


func _u() -> float:
	return minf(size.x / 430.0, size.y / 930.0) if _tall() else minf(size.x / 1280.0, size.y / 720.0)


func _ease(t: float) -> float:
	return 1.0 if AppSettings.reduce_motion else 1.0 - pow(1.0 - clampf(t, 0.0, 1.0), 4.0)


## Quanto cada parte já abriu, com a sua espera.
func _open(from: float, span: float) -> float:
	return 1.0 if AppSettings.reduce_motion else clampf((_t - from) / span, 0.0, 1.0)


func _accent() -> Color:
	return TvSkin.now().gold if _gold() else TV._accent(stage)


func _gold() -> bool:
	return bool(stage.bout_info.get("title", false))


func _layout() -> void:
	var tall := _tall()
	var side := minf(size.x * 0.90, size.y * 0.42) if tall else minf(size.y * 0.97, size.x * 0.52)
	var foot := size.y * 0.585 if tall else size.y * 1.03
	var away := (1.0 - _ease(_t / 0.75)) * size.x * 0.16
	for i in 2:
		if _busts[i] == null:
			continue
		var x := size.x * (0.245 if tall else 0.205)
		if i == 1:
			x = size.x - x
		# O retrato da ficha enquadra mais perto que o modelo 3D.
		var wide := side if _busts[i] is TextureRect else side * 0.84
		_busts[i].size = Vector2(wide, wide)
		_busts[i].position = Vector2(x - wide * 0.5 + (-away if i == 0 else away), foot - wide)
		_busts[i].modulate.a = clampf(_k * 1.3, 0.0, 1.0) * smoothstep(0.0, 0.30, _t if not AppSettings.reduce_motion else 1.0)


## O fundo escuro? Num pacote claro a letra é escura, e a sombra e a marca branca não servem.
func _dark() -> bool:
	return TvSkin._light(TvSkin.now().night) < 0.45


## Etiqueta cheia, com a letra que se lê em cima dela. `align`: -1 a partir de `at`, 0 centrada, 1 até `at`.
func _chip(at: Vector2, words: String, px: int, back: Color, k: float, align: int) -> void:
	var s := TvSkin.now()
	if s.own:
		TV.Boards._chip(_front, s, at, words, px, back, k, align, _u())
		return
	if align == 0:
		at.x -= (Ink.wide(Ink.BOLD, words, px, px * 0.045) + px * 0.72) * 0.5
	Ink.chip(_front, at, words, px, back, Color(TV.NIGHT if back.get_luminance() > 0.36 else TV.SNOW, back.a), k, align > 0)


## O fundo: a arena fica lá atrás, quase apagada. De cada lado, a bandeira do atleta na penumbra e a luz do canto dele.
func _draw() -> void:
	var a := clampf(_k * 1.6, 0.0, 1.0)
	var s := TvSkin.now()
	var night := s.night
	var ground := String(s.pick("ficha_fundo", "bandeira"))
	Ink.four(self, Rect2(Vector2.ZERO, size), Color(night, 0.90 * a), Color(night, 0.90 * a), Color(night, 0.985 * a), Color(night, 0.985 * a))
	var tall := _tall()
	var low := size.y * (0.60 if tall else 1.0)
	for i in 2:
		var ink := s.corner(i)
		var half := Rect2(0.0 if i == 0 else size.x * 0.5, 0.0, size.x * 0.5, low)
		if ground == "bandeira":
			_banner(i, half, a * _ease(_t / 1.2))
		elif ground == "corner":
			Ink.tint(self, half, Color(ink, 0.78 * a * _ease(_t / 1.2)), i == 1)
		if _dark():
			Ink.veil(self, Rect2(0.0 if i == 0 else size.x * 0.42, low * 0.10, size.x * 0.58, low * 0.90), i == 1, 0.50 * a)
		var band := Rect2(0.0 if i == 0 else size.x * 0.70, 0.0, size.x * 0.30, low)
		Ink.tint(self, band, Color(ink, 0.10 * a * float(s.pick("ficha_luz", 1.0))), i == 1)


## A bandeira em tamanho de parede: acesa na borda de fora, apagada antes do meio.
func _banner(i: int, r: Rect2, a: float) -> void:
	var at := Ink.flag_cell(stage._nat(i))
	if at.size.x <= 0.0 or a <= 0.01:
		return
	var tex: Texture2D = Ink.Flags.FLAGS
	var full := tex.get_size()
	var want := r.size.x / r.size.y
	if want < 1.5:
		at = at.grow_individual(-(at.size.x - at.size.y * want) * 0.5, 0, -(at.size.x - at.size.y * want) * 0.5, 0)
	else:
		at = at.grow_individual(0, -(at.size.y - at.size.x / want) * 0.5, 0, -(at.size.y - at.size.x / want) * 0.5)
	var steps := 6
	for n in steps:
		for m in 2:
			var x0 := float(n) / steps
			var x1 := float(n + 1) / steps
			var y0 := 0.5 * m
			var y1 := 0.5 * (m + 1)
			var pts := PackedVector2Array()
			var uvs := PackedVector2Array()
			var inks := PackedColorArray()
			for c: Vector2 in [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]:
				var inward := c.x if i == 0 else 1.0 - c.x
				# Pano com ondas: a luz sobe e desce ao longo dele.
				var fold := 0.80 + 0.20 * sin(c.x * 9.0 + c.y * 2.4 + (_t * 0.5 if not AppSettings.reduce_motion else 0.0))
				pts.append(r.position + r.size * c)
				uvs.append((at.position + at.size * c) / full)
				inks.append(Color(fold, fold, fold, 0.42 * a * pow(1.0 - inward, 1.25) * (1.0 - 0.45 * c.y)))
			draw_polygon(pts, inks, uvs, tex)


func _draw_front() -> void:
	var a := clampf(_k * 1.6, 0.0, 1.0)
	var tall := _tall()
	# O pé do quadro escurece para o nome: o busto some nele, sem corte.
	var top := size.y * (0.42 if tall else 0.56)
	var low := size.y * (0.60 if tall else 1.0)
	var night := TvSkin.now().night
	var none := Color(night, 0.0)
	var mid := Color(night, 0.62 * a)
	var deep := Color(night, (1.0 if tall else 0.94) * a)
	Ink.four(_front, Rect2(0, top, size.x, (low - top) * 0.55), none, none, mid, mid)
	Ink.four(_front, Rect2(0, top + (low - top) * 0.55, size.x, (low - top) * 0.45), mid, mid, deep, deep)
	if tall:
		_front.draw_rect(Rect2(0, low, size.x, size.y - low), deep)
	_draw_head(a)
	for i in 2:
		_draw_name(i, a)
	_draw_table(a)


func _draw_head(a: float) -> void:
	var u := _u()
	var s := TvSkin.now()
	var back_ink := s.ink(s.night)
	var info := stage.bout_info
	var mid := size.x * 0.5
	var y := size.y * (0.060 if _tall() else 0.075)
	var mark := stage._tv_mark() if _dark() else null
	var high := 46.0 * u
	var on := a * smoothstep(0.0, 0.5, _open(0.05, 0.6))
	if mark != null:
		high = minf(high, size.x * 0.34 / OrgMarks.aspect(mark))
		OrgMarks.draw_centered(_front, mark, Vector2(mid, y + high * 0.5), high, Color(1, 1, 1, on))
		y += high + 16.0 * u
	else:
		var event := String(info.get("event", "")).to_upper()
		if event != "":
			var px := s.fit(TvSkin.HEAVY, event, roundi(21.0 * u), size.x * 0.5, 2.2 * u)
			s.centre(_front, TvSkin.HEAVY, Rect2(0, y, size.x, px * 1.3), event, px, Color(s.faint(s.night, DIM), a), _open(0.05, 0.5), 2.2 * u)
			y += px * 1.3 + 12.0 * u
	var words := TV.headline(stage)
	if words[0] != "":
		var px := roundi(20.0 * u)
		var back := _accent()
		if back.get_luminance() < 0.05 and _dark():
			back = TV.SNOW
		_chip(Vector2(mid, y), words[0], px, Color(back, a), _open(0.18, 0.55), 0)
		y += px * (1.24 if not s.own else 1.34) + 10.0 * u
	if words[1] != "":
		var px := s.fit(TvSkin.HEAVY, words[1], roundi(24.0 * u), size.x * (0.9 if _tall() else 0.34), 1.0 * u)
		s.centre(_front, TvSkin.HEAVY, Rect2(0, y, size.x, px * 1.2), words[1], px, Color(back_ink, a), _open(0.30, 0.55), 1.0 * u)


## Apelido e primeiro nome em cima, o sobrenome grande embaixo, a bandeira e o país na linha de fora.
func _draw_name(i: int, a: float) -> void:
	var u := _u()
	var tall := _tall()
	var s := TvSkin.now()
	var tone := s.ink(s.night)
	var soft := s.faint(s.night, DIM.lightened(0.2))
	var right := i == 1
	var f: Fighter = stage._fgt[i]
	var room := size.x * (0.455 if tall else 0.385)
	var x := size.x * (0.04 if tall else 0.045)
	if right:
		x = size.x - x
	var last := s.say(f.last if f.last != "" else f.display_name())
	var first := s.say(f.first) if f.last != "" else ""
	if f.nickname != "":
		first = ("%s  “%s”" % [first, s.say(f.nickname)]).strip_edges()
	# Um sobrenome comprido não deixa o outro gritar: os dois ficam em corpo parecido.
	var rival: Fighter = stage._fgt[1 - i]
	var other: String = rival.last if rival.last != "" else rival.display_name()
	var most := roundi((46.0 if tall else 78.0) * u)
	var px := mini(s.fit(TvSkin.BIG, last, most, room), roundi(s.fit(TvSkin.BIG, s.say(other), most, room) * 1.28))
	var small := s.fit(TvSkin.HEAVY, first, roundi((17.0 if tall else 25.0) * u), room, 0.8 * u)
	var line := size.y * (0.640 if tall else 0.895)
	var lit := _open(0.28 + 0.10 * i, 0.62)
	var wide := s.wide(TvSkin.BIG, last, px)
	if _dark():
		s.write(_front, TvSkin.BIG, Vector2(x - wide if right else x, line + 2.0 * u), last, px, Color(0, 0, 0, 0.45 * a), lit, 0.0, right)
	s.write(_front, TvSkin.BIG, Vector2(x - wide if right else x, line), last, px, Color(tone, a), lit, 0.0, right)
	var up := line - px * 0.74 - 9.0 * u
	if first != "":
		var fw := s.wide(TvSkin.HEAVY, first, small, 0.8 * u)
		s.write(_front, TvSkin.HEAVY, Vector2(x - fw if right else x, up), first, small, Color(soft, a), _open(0.40 + 0.10 * i, 0.5), 0.8 * u, right)
		up -= small * 0.74 + 11.0 * u
	var rank := TV._rank(stage, i)
	if rank != "":
		var chip := roundi((14.0 if tall else 18.0) * u)
		_chip(Vector2(x, up - chip * 1.24), rank, chip, Color(tone if rank[0] == "#" else s.gold, a), _open(0.50 + 0.10 * i, 0.5), 1 if right else -1)
	# Um fio na cor do canto corre embaixo do nome e a bandeira fecha a linha.
	var run := _ease(_open(0.34 + 0.10 * i, 0.7)) * room
	var bar := Rect2(x - run if right else x, line + 11.0 * u, run, 4.0 * u)
	if s.own:
		s.pane(_front, bar, u, Color(s.corner(i), a), 0)
	else:
		Ink.block(_front, bar, Color(s.corner(i), a))
	var nation := stage._nat(i)
	var country := DataDB.nation_name(nation)
	var tiny := roundi((15.0 if tall else 21.0) * u)
	var flag := Vector2(tiny * 1.32, tiny * 0.88) if Ink.has_flag(nation) else Vector2.ZERO
	var gap := 8.0 * u if flag.x > 0.0 else 0.0
	country = TV.Runs.fit_text(s.font(TvSkin.MID, tiny), country, s._true(TvSkin.MID, tiny), room - flag.x - gap).text
	var cw := s.wide(TvSkin.MID, country, tiny)
	var base := bar.end.y + tiny * 1.18
	var show := _open(0.55 + 0.10 * i, 0.5)
	Ink.flag(_front, nation, Rect2(x - flag.x if right else x, base - tiny * 0.80, flag.x, flag.y), a * show)
	s.write(_front, TvSkin.MID, Vector2(x - flag.x - gap - cw if right else x + flag.x + gap, base), country, tiny, Color(s.faint(s.night, DIM.lightened(0.25)), a), show, 0.0, right)


## Os rótulos do que se pode comparar, e em que coluna da ficha do palco cada medida está.
const LABELS := {"cartel": "CARTEL", "idade": "IDADE", "altura": "ALTURA", "peso": "PESO", "alcance": "ENVERGADURA", "cidade": "CIDADE", "equipe": "EQUIPE", "base": "BASE DE LUTA",
	"nocautes": "NOCAUTES", "finalizacoes": "FINALIZAÇÕES", "sequencia": "SEQUÊNCIA"}
const COLUMNS := {"cartel": 0, "idade": 1, "altura": 2, "alcance": 3}


## O que a ficha compara, na ordem do pacote no ar. A quarta posição diz que o valor é texto, e pode encolher.
func rows() -> Array:
	var out := [["PAÍS", "", ""]]
	for what: String in TvSkin.now().pick("ficha", ["cartel", "idade", "altura", "peso", "alcance"]):
		if COLUMNS.has(what) and stage._tape.size() != 2:
			continue
		var row := [LABELS[what], _value(0, what), _value(1, what)]
		if what in ["cidade", "equipe", "base", "sequencia"]:
			row.append(true)
		if String(row[1]) not in ["", "—"] or String(row[2]) not in ["", "—"]:
			out.append(row)
	return out


func _value(i: int, what: String) -> String:
	var f: Fighter = stage._fgt[i]
	if COLUMNS.has(what):
		return String(stage._tape[i][COLUMNS[what]])
	match what:
		"peso":
			return stage._weigh_in(f)
		"nocautes":
			return str(int(f.record.get("ko_w", 0)))
		"finalizacoes":
			return str(int(f.record.get("sub_w", 0)))
		"sequencia":
			return Fmt.plural(absi(f.streak), "vitória", "vitórias") if f.streak > 0 else (Fmt.plural(absi(f.streak), "derrota", "derrotas") if f.streak < 0 else "—")
	return TV.about(stage, i, what)


## As medidas, sem caixa: o rótulo no meio, o número de cada um do seu lado. Na altura e no alcance, quem leva vantagem fica
## aceso e o outro baixa. O país já está embaixo do nome.
func _draw_table(a: float) -> void:
	var u := _u()
	var tall := _tall()
	var s := TvSkin.now()
	var tone := s.ink(s.night)
	var list := rows().slice(1)
	if list.is_empty():
		return
	# Com muita coisa para comparar as linhas apertam, e a letra junto.
	var rh := minf((41.0 if tall else 50.0) * u, size.y * (0.25 if tall else 0.62) / list.size())
	var wide := minf(size.x * 0.92, 396.0 * u) if tall else 372.0 * u
	var mid := size.x * 0.5
	var y := size.y * 0.725 if tall else maxf(size.y * 0.285, size.y * 0.545 - rh * list.size() * 0.5)
	var big := roundi(minf((27.0 if tall else 33.0) * u, rh * 0.72))
	var small := roundi(minf((15.0 if tall else 17.0) * u, rh * 0.44))
	for n in list.size():
		var row: Array = list[n]
		var k := _open(0.55 + 0.085 * n, 0.5)
		if k <= 0.0:
			continue
		var box := Rect2(mid - wide * 0.5, y + rh * n, wide, rh)
		var run := Ink.part(k, 0.0, 0.8)
		if n > 0:
			_front.draw_rect(Rect2(mid - wide * 0.5 * run, box.position.y, wide * run, maxf(1.0, u)), Color(1, 1, 1, 0.13 * a) if _dark() else Color(tone, 0.16 * a))
		var label := I18n.t(String(row[0]))
		if not s.capital:
			label = label.left(1) + label.substr(1).to_lower()
		s.centre(_front, TvSkin.MID, box, label, small, Color(s.faint(s.night, DIM), a), k, 0.8 * u)
		var room := (wide - s.wide(TvSkin.MID, label, small, 0.8 * u)) * 0.5 - 20.0 * u
		var va := String(row[1]).to_float()
		var vb := String(row[2]).to_float()
		var ranks := String(row[0]) in ["ALTURA", "ENVERGADURA"] and va > 0.0 and vb > 0.0 and va != vb
		# Um cartel com "sem resultado" e um nome de cidade são compridos: os dois lados encolhem juntos e não tocam o rótulo.
		var role := TvSkin.MID if row.size() > 3 else TvSkin.NUM
		var px := big if row.size() <= 3 else roundi(big * 0.74)
		for i in 2:
			if row.size() > 3:
				row[1 + i] = s.say(String(row[1 + i]))
			px = mini(px, s.fit(role, String(row[1 + i]), px, room))
		for i in 2:
			var words := String(row[1 + i])
			var less := ranks and (va < vb if i == 0 else vb < va)
			var w := s.wide(role, words, px)
			var x := box.position.x + 10.0 * u if i == 0 else box.end.x - 10.0 * u - w
			s.write(_front, role, Vector2(x, box.get_center().y + px * 0.35), words, px, Color(tone, a * (0.55 if less else 1.0)), clampf((k - 0.15) / 0.85, 0.0, 1.0), 0.0, i == 0)
