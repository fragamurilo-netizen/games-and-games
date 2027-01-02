extends Control
## O que o sparring mostra por cima da imagem: a voz do técnico no alto, as metas do dia e os pontos. Um pedido por vez, com o
## tempo correndo embaixo dele; cumprido, acende e some. Lê `fight_training.gd` e `spar_coach.gd` e só desenha.

const INK := Color("#0b0e14")
const PAPER := Color("#f4f5f7")
const SOFT := Color("#b9c0cc")
const GOOD := Color("#65e2bf")
const GOLD := Color("#ffd274")
const BAD := Color("#ff8a7a")

var spar: RefCounted
## Distância do alto reservada ao placar da luta.
var top := 60.0
var quiet := false:
	set(on):
		quiet = on
		queue_redraw()
var clock := ""
var late := false
var _shown := 0.0
var _state := ""
var _pop := 0.0
var _flash := ""
var _flash_t := 0.0
var _flash_ink := PAPER
var _heavy: Font = UfcTv.heavy()
var _goal_t := {}
var _count := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func flash(text: String, ink := PAPER, secs := 1.1) -> void:
	_flash = text
	_flash_t = secs
	_flash_ink = ink


func sync(dt: float) -> void:
	if spar == null:
		return
	var coach: RefCounted = spar.coach
	if coach.state != _state:
		_state = coach.state
		_pop = 1.0
		if _state == "feito":
			Sfx.play("score", -7.0, 0.04)
		elif _state == "pede":
			Sfx.play("tab", -14.0)
	_pop = maxf(0.0, _pop - dt * 4.5)
	_flash_t = maxf(0.0, _flash_t - dt)
	var want := 1.0 if _state == "pede" or _state in ["feito", "passou"] and coach.since < (0.9 if _state == "feito" else 0.45) else 0.0
	_shown = move_toward(_shown, want, dt * 7.0)
	_count = lerpf(_count, float(spar.round_points), 1.0 - exp(-dt * 9.0))
	for g: Dictionary in spar.goals:
		if spar.goal_met(g) and g.k != "max_taken" and not _goal_t.has(g.t):
			_goal_t[g.t] = 1.0
			Sfx.play("notify_good", -8.0)
		if _goal_t.has(g.t):
			_goal_t[g.t] = maxf(0.0, float(_goal_t[g.t]) - dt)
	queue_redraw()


func _words(font: Font, at: Vector2, text: String, px: int, ink: Color, side := 0) -> void:
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	at.x -= wide * 0.5 * (side + 1)
	draw_string_outline(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(3, px / 7), Color(INK, 0.72 * ink.a))
	draw_string(font, at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


func _draw() -> void:
	if spar == null or quiet:
		return
	var wide := size.x > size.y
	var u := (size.y if wide else size.x) / 720.0
	var mid := size.x * 0.5
	if _flash_t > 0.0:
		_words(_heavy, Vector2(mid, size.y * (0.30 if wide else 0.34)), _flash.to_upper(), roundi(58 * u), Color(_flash_ink, minf(1.0, _flash_t * 4.0)))
	var coach: RefCounted = spar.coach
	var y := top + 46.0 * u
	if _shown > 0.0 and coach.text != "":
		var ink := PAPER
		if _state == "feito":
			ink = GOOD
		elif _state == "passou":
			ink = Color(SOFT, 0.7)
		ink.a *= _shown
		var px := roundi(44.0 * u * (1.0 + 0.16 * _pop))
		var text: String = coach.text.to_upper()
		if _state == "feito" and coach.streak > 1:
			text += "  ×%d" % coach.streak
		_words(_heavy, Vector2(mid, y), text, px, ink)
		if _state == "pede":
			var span := 190.0 * u
			var bar := Rect2(mid - span * 0.5, y + 12.0 * u, span, 5.0 * u)
			draw_rect(bar.grow(1.5 * u), Color(INK, 0.6 * _shown))
			draw_rect(Rect2(bar.position, Vector2(span * coach.left, bar.size.y)), Color(GOLD if coach.left > 0.3 else BAD, _shown))
			if coach.steps.size() > 1:
				for n: int in coach.steps.size():
					var at := Vector2(mid + (n - (coach.steps.size() - 1) * 0.5) * 22.0 * u, y + 32.0 * u)
					draw_circle(at, 6.5 * u, Color(INK, 0.6 * _shown))
					draw_circle(at, 4.6 * u, Color(GOOD if n < coach.at else SOFT, _shown * (1.0 if n < coach.at else 0.45)))
	# À direita, embaixo dos botões de câmera e pausa: pontos, relógio e a sequência de pedidos cumpridos.
	var edge := 28.0 * u
	var line := top + (92.0 if wide else 30.0) * u
	_words(_heavy, Vector2(size.x - edge, line), Fmt.thousands(roundi(_count)), roundi(38 * u), PAPER, 1)
	_words(_heavy, Vector2(size.x - edge, line + 28.0 * u), clock, roundi(24 * u), BAD if late else SOFT, 1)
	if coach.streak > 1:
		_words(_heavy, Vector2(size.x - edge, line + 54.0 * u), I18n.t("%d seguidos") % coach.streak, roundi(22 * u), GOOD, 1)
	# Em pé a linha do técnico ocupa a largura: as metas vão para baixo dela.
	line = top + (38.0 if wide else 112.0) * u
	for g: Dictionary in spar.goals:
		var met: bool = spar.goal_met(g)
		var least: bool = g.k != "max_taken"
		var hot := float(_goal_t.get(g.t, 0.0))
		var ink := GOOD if met and least else (BAD if not met and not least else PAPER)
		var at: int = mini(spar.goal_at(g), int(g.n)) if least else spar.goal_at(g)
		_words(_heavy, Vector2(edge, line), String(g.t).replace(str(g.n), "%d/%d" % [at, g.n]), roundi((24 + 5.0 * hot) * u), ink.lerp(PAPER, hot), -1)
		line += 30.0 * u
