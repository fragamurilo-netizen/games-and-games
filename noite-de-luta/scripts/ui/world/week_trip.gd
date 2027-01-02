class_name WeekTrip
extends Control
## A virada da semana vista de cima: enquanto a conta corre em outra thread, o mapa voa de noite em noite e mostra o cartaz de cada
## uma; quando a noite fecha de verdade no mundo, o resultado cai carimbado em cima dele. Dura o que a conta durar, nem um segundo a
## mais. Nada aqui lê o mundo depois de `make`: tudo sai dele antes, e cada resultado chega pronto por `Career.on_night`.

const PARADAS := 4
const PASSO := 0.9

## {id, lugar, cartaz, lutas: {id da luta: [a, b]}, main, res}
var stops: Array = []
var _map: WorldMap
var _host: Control
var _tape: WaitTape
var _at := -1
var _from := 0.0
var _hold := 0.0
var _back := false


## null quando não há o que mostrar ou não há tela.
static func make(w: GameWorld, expect_ms: float) -> WeekTrip:
	if w == null or DisplayServer.get_name() == "headless":
		return null
	var t := WeekTrip.new()
	t._pick(w)
	if t.stops.is_empty():
		t.free()
		return null
	t._build(w, expect_ms)
	return t


## Os rostos da próxima viagem ficam prontos enquanto o jogador cuida da semana.
static func warm(w: GameWorld) -> void:
	if w == null or DisplayServer.get_name() == "headless":
		return
	var t := WeekTrip.new()
	t._pick(w)
	var who: Array = []
	for s: Dictionary in t.stops:
		var b := w.bout(int(s.bout))
		who.append_array([w.fighter(b.a), w.fighter(b.b)])
	t.free()
	Portraits.prewarm(w, who, 128)


func _pick(w: GameWorld) -> void:
	var rows: Array = []
	for ev: FightEvent in w.events.values():
		if ev.done or ev.week != w.week or ev.city == "":
			continue
		var star := WorldCity.star(w, ev, true)
		if star == null:
			continue
		var ours := w.is_president() and ev.tier == 2
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			ours = ours or (b != null and b.status != "cancelada" and (w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))))
		var v: float = (100.0 if ours else 0.0) + [1.0, 4.0, 40.0][clampi(ev.tier, 0, 2)] + (6.0 if star.title else 0.0) + (w.fighter(star.a).popularity + w.fighter(star.b).popularity) * 0.06
		rows.append([v, ev, star])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]) if a[0] != b[0] else (a[1] as FightEvent).id < (b[1] as FightEvent).id)
	rows = rows.slice(0, PARADAS)
	# A semana corre de segunda a domingo; no mesmo dia, do leste para o oeste, como o fuso.
	rows.sort_custom(func(a: Array, b: Array) -> bool:
		var x: FightEvent = a[1]
		var y: FightEvent = b[1]
		return x.weekday() < y.weekday() if x.weekday() != y.weekday() else Atlas.graus(x.city, x.nation).x > Atlas.graus(y.city, y.nation).x)
	for r: Array in rows:
		var ev: FightEvent = r[1]
		var star: Bout = r[2]
		stops.append({"id": ev.id, "ev": ev, "bout": star.id, "res": [star.winner(), String(star.result.get("method", "")), int(star.result.get("round", 0))] if star.status == "feita" else []})


func _build(w: GameWorld, expect_ms: float) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var places: Array[WorldPlaces.Place] = []
	var by := {}
	var me := w.user_team()
	if me != null and me.city != "":
		WorldPlaces._at(by, places, me.city, me.nation).home = true
	for s: Dictionary in stops:
		var ev: FightEvent = s.ev
		var p := WorldPlaces._at(by, places, ev.city, ev.nation)
		p.nights.append(ev)
		s["place"] = p
	_map = WorldMap.new()
	_map.still = true
	_map.torn = Vector4.ZERO
	_map.quiet = true
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map.setup(w, places)
	add_child(_map)
	_host = Control.new()
	_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_host)
	for s: Dictionary in stops:
		var b := w.bout(int(s.bout))
		var poster := FightPoster.of_bout(w, b, s.ev, true)
		poster.won = -1
		poster.visible = false
		_host.add_child(poster)
		var mark := Carimbo.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		poster.add_child(mark)
		s["poster"] = poster
		s["mark"] = mark
		s["sides"] = [poster.a.id, poster.b.id]
		s.erase("ev")
	_tape = WaitTape.make(expect_ms)
	_tape.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tape.offset_top = -20.0
	add_child(_tape)
	# Uma volta inteira cabe no tempo que a conta costuma levar; a noite mais importante fica mais.
	_hold = clampf(expect_ms / 1000.0 * 0.62 / stops.size(), PASSO, 2.4)
	resized.connect(_lay)


func _enter_tree() -> void:
	Career.on_night = _closed


func _exit_tree() -> void:
	Career.on_night = Callable()


func _ready() -> void:
	_lay.call_deferred()


func _lay() -> void:
	if size.x < 8.0:
		return
	var side := size.x > size.y
	var tall := minf(size.y * (0.74 if side else 0.42), 560.0)
	var box := Vector2(tall * 0.745, tall)
	for s: Dictionary in stops:
		var p: FightPoster = s.poster
		p.size = box
		p.pivot_offset = box * 0.5
		p.position = Vector2(size.x - box.x - size.x * 0.06, (size.y - box.y) * 0.5) if side else Vector2((size.x - box.x) * 0.5, size.y - box.y - 64.0)
		s["rest"] = p.position
	# O que se olha no mapa fica na parte da tela que o cartaz não cobre.
	_map.view = Rect2(0, 0, 0.62, 1) if side else Rect2(0, 0, 1, clampf((size.y - box.y - 64.0) / size.y, 0.4, 1.0))
	if _at < 0:
		_wide(false)


## Todas as paradas na mesma vista.
func _wide(fly: bool) -> void:
	var at: Array = _map.fit(stops.map(func(s: Dictionary) -> WorldPlaces.Place: return s.place), 0.34, 1.7)
	if fly:
		_map.fly(at[0], at[1], 0.6)
	else:
		_map.jump(at[0], at[1])


func _process(delta: float) -> void:
	if size.x < 8.0:
		return
	_from += delta
	if _at < 0:
		_go(0)
	elif _from >= _hold and _at < stops.size() - 1:
		_go(_at + 1)
	elif _from >= _hold and not _back:
		# Já passou por todas: fica na que mais importa para a casa, com o mapa inteiro atrás.
		_back = true
		_from = 0.0
		_wide(true)
	elif _back and _from >= _hold and stops.size() > 1 and stops.all(func(s: Dictionary) -> bool: return s.has("done") or not (s.res as Array).is_empty()):
		# A conta ainda corre e os resultados já saíram: mais uma volta, agora com cada um carimbado.
		_back = _at != stops.size() - 2
		_go((_at + 1) % stops.size())


func _go(i: int) -> void:
	_from = 0.0
	if _at >= 0:
		_leave(stops[_at].poster, stops[_at].rest)
	_at = i
	var s: Dictionary = stops[i]
	_map.chosen = s.place
	_map.fly(s.place.at, 0.20, minf(0.75, _hold * 0.6))
	var p: FightPoster = s.poster
	var rest: Vector2 = s.rest
	p.visible = true
	p.rotation_degrees = -1.6 if i % 2 == 0 else 1.4
	if Anim.on():
		p.position = rest + Vector2(0, size.y * 0.5)
		p.create_tween().tween_property(p, "position", rest, 0.34).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		Sfx.play("paper", -14.0)
	else:
		p.position = rest
	if not (s.res as Array).is_empty():
		_stamp(s)


func _leave(p: FightPoster, rest: Vector2) -> void:
	if not Anim.on():
		p.visible = false
		return
	var t := p.create_tween()
	t.tween_property(p, "position", rest + Vector2(-size.x, 20.0), 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(p.hide)


## A conta acabou de fechar esta noite. `rows`: [[luta, vencedor, método, round], ...]
func _closed(event_id: int, rows: Array) -> void:
	for i in stops.size():
		var s: Dictionary = stops[i]
		if int(s.id) != event_id:
			continue
		for r: Array in rows:
			if int(r[0]) == int(s.bout):
				s.res = [int(r[1]), String(r[2]), int(r[3])]
		if i == _at and not (s.res as Array).is_empty():
			_stamp(s)


func _stamp(s: Dictionary) -> void:
	if s.has("done"):
		return
	s["done"] = true
	var p: FightPoster = s.poster
	var side := (s.sides as Array).find(int(s.res[0]))
	p.won = side
	p.fade_loser()
	(s.mark as Carimbo).hit(String(s.res[1]), int(s.res[2]), side)


## O resultado batido em cima do cartaz.
class Carimbo extends Control:
	const TINTA := Color("#B3160F")
	var _k := 0.0
	var _line := ""
	var _side := -1

	func hit(method: String, rnd: int, side: int) -> void:
		var how: String = {"KO": I18n.t("Nocaute"), "TKO": I18n.t("Nocaute"), "FIN": I18n.t("Finalização"), "DEC": I18n.t("Decisão"), "EMP": I18n.t("Empate"), "SR": I18n.t("Sem resultado")}.get(method, I18n.t("Decisão"))
		_line = ("%s, R%d" % [how, rnd] if method in ["KO", "TKO", "FIN"] else how).to_upper()
		_side = side
		if Anim.on() and is_inside_tree():
			create_tween().tween_method(_step, 0.01, 1.0, 0.16).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
			Sfx.play("stamp", -6.0)
		else:
			_step(1.0)

	func _step(v: float) -> void:
		_k = v
		queue_redraw()

	func _draw() -> void:
		if _k <= 0.0:
			return
		var px := roundi(size.x * 0.125)
		var font := Fonts.poster(_line, px, size.x * 0.72, 100.0)
		var wide := font.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var half := Vector2(wide * 0.5 + px * 0.34, px * 0.72)
		# Em cima do rosto de quem perdeu; no empate, no meio.
		var at := Vector2(size.x * (0.5 if _side < 0 else (0.66 if _side == 0 else 0.36)), size.y * 0.47)
		at.x = clampf(at.x, half.x + 6.0, size.x - half.x - 6.0)
		draw_set_transform(at, deg_to_rad(-9.0), Vector2.ONE * lerpf(2.6, 1.0, _k))
		var ink := Color(TINTA, clampf(_k * 1.3, 0.0, 1.0) * 0.95)
		draw_rect(Rect2(-half, half * 2.0), Color(FightPoster.PAPER, 0.84 * ink.a))
		draw_rect(Rect2(-half, half * 2.0), ink, false, maxf(3.0, px * 0.12))
		draw_string(font, Vector2(-wide * 0.5, px * PosterLabel.CAP * 0.5), _line, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		for n in 40:
			var h := absi(hash([n, _line]))
			var p := Vector2((float(h % 1000) / 500.0 - 1.0) * half.x, (float((h / 1000) % 1000) / 500.0 - 1.0) * half.y)
			draw_circle(p, 0.8 + float((h / 1000000) % 10) * 0.2, Color(FightPoster.PAPER, 0.85 * ink.a))
		draw_set_transform(Vector2.ZERO)
