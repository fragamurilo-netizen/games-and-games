class_name Speedometer
extends Control
## Velocímetro do carro (canto de baixo à direita, só ao dirigir). Visual próprio: mostrador
## de 240° com marcas a cada 10 km/h e números a cada 20, arco preenchido que esquenta do
## branco ao coral conforme a velocidade, faixa vermelha perto do máximo do veículo, conta-giros
## fino por dentro, marcha no centro e luzes de aviso embaixo (farol, freio de mão, sirene,
## lataria). Câmbio e giro do motor são simulados a partir da velocidade.

const ACCENT := Color("ff6b4a")
const HOT := Color("ff3b5c")
const TXT := Color(0.96, 0.96, 0.94)
const DIM := Color(0.70, 0.72, 0.75)
const START := deg_to_rad(150.0)       # 0 km/h (embaixo à esquerda)
const SWEEP := deg_to_rad(240.0)

var f_big: Font
var f_med: Font
var f_small: Font
var kmh := 0.0             # mostrado (suavizado)
var max_kmh := 160.0       # fim da escala
var top_kmh := 150.0       # máxima do veículo
var rpm := 0.0             # 0..1
var gear := "N"
var lights := false
var handbrake := false
var siren := false
var damage := 0.0          # 0 = inteiro, 1 = destruído
var vname := ""
var boat := false
var _shift_t := 0.0        # tranco de troca de marcha (o giro cai)
var _last_gear := "N"


func setup(big: Font, med: Font, small: Font) -> void:
	f_big = big
	f_med = med
	f_small = small
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Chamado a cada quadro pelo HUD com o veículo do jogador.
func feed(v: Vehicle, delta: float) -> void:
	var real := absf(v.speed) * 3.6
	kmh = lerpf(kmh, real, clampf(delta * 10.0, 0.0, 1.0))
	top_kmh = v.max_speed() * 3.6
	max_kmh = maxf(ceilf(top_kmh * 1.1 / 20.0) * 20.0, 60.0)
	boat = v.is_boat()
	vname = String(v.def.get("nome", ""))
	lights = v.lights_on
	siren = v.siren_on
	handbrake = Input.is_action_pressed("freio_mao")
	damage = clampf(1.0 - v.health / 100.0, 0.0, 1.0)
	# câmbio simulado: 5 marchas (6 nos rápidos), cada uma cobre uma fatia da máxima
	var n := 6 if top_kmh > 170.0 else 5
	var g := "N"
	var r := 0.12
	if v.speed < -0.4:
		g = "R"
		r = 0.25 + clampf(real / 30.0, 0.0, 0.6)
	elif real > 1.0:
		var frac := clampf(real / maxf(top_kmh, 1.0), 0.0, 1.0)
		# marchas curtas embaixo, longas em cima
		var edges: Array[float] = []
		for i in n:
			edges.append(pow(float(i + 1) / n, 1.35))
		var gi := 0
		while gi < n - 1 and frac > edges[gi]:
			gi += 1
		var lo := 0.0 if gi == 0 else edges[gi - 1]
		var t := (frac - lo) / maxf(edges[gi] - lo, 0.001)
		g = str(gi + 1)
		r = lerpf(0.30, 0.92, clampf(t, 0.0, 1.0))
	if (Input.is_action_pressed("mover_frente") or Input.is_action_pressed("acelerar")) and real < 2.0:
		r = maxf(r, 0.45)
	if g != _last_gear and g != "N" and _last_gear != "N":
		_shift_t = 0.18
	_last_gear = g
	gear = g
	_shift_t = maxf(_shift_t - delta, 0.0)
	var target := r * (0.75 if _shift_t > 0.0 else 1.0)
	rpm = lerpf(rpm, target, clampf(delta * 9.0, 0.0, 1.0))
	queue_redraw()


func _ang(v: float) -> float:
	return START + SWEEP * clampf(v / max_kmh, 0.0, 1.0)


func _draw() -> void:
	if f_big == null:
		return
	var c := size * 0.5
	var R := minf(size.x, size.y) * 0.5 - 6.0
	# fundo: disco escuro com borda fina
	draw_circle(c, R + 4.0, Color(0.03, 0.04, 0.06, 0.62))
	draw_arc(c, R + 4.0, 0.0, TAU, 96, Color(1, 1, 1, 0.08), 1.5, true)
	# trilho do mostrador
	draw_arc(c, R - 10.0, START, START + SWEEP, 96, Color(1, 1, 1, 0.10), 8.0, true)
	# faixa vermelha a partir da máxima do veículo
	var red0 := _ang(top_kmh * 0.92)
	draw_arc(c, R - 10.0, red0, START + SWEEP, 32, Color(HOT, 0.45), 8.0, true)
	# arco cheio até a velocidade (gradiente em pedaços)
	var a_now := _ang(kmh)
	var steps := maxi(int((a_now - START) / deg_to_rad(3.0)), 1)
	for i in steps:
		var a0 := START + (a_now - START) * float(i) / steps
		var a1 := START + (a_now - START) * float(i + 1) / steps
		var t := (a1 - START) / SWEEP
		var col := Color(0.95, 0.95, 0.95).lerp(ACCENT, smoothstep(0.15, 0.6, t)).lerp(HOT, smoothstep(0.75, 1.0, t))
		draw_arc(c, R - 10.0, a0, a1 + 0.004, 4, col, 8.0, true)
	# marcas e números
	var k := 0.0
	while k <= max_kmh + 0.1:
		var a := _ang(k)
		var dir := Vector2(cos(a), sin(a))
		var major := int(k) % 20 == 0
		var p0 := c + dir * (R - 20.0 - (8.0 if major else 4.0))
		var p1 := c + dir * (R - 20.0)
		var tick_col := Color(1, 1, 1, 0.85 if major else 0.4)
		if k >= top_kmh * 0.92:
			tick_col = Color(HOT, 0.9 if major else 0.5)
		draw_line(p0, p1, tick_col, 2.0 if major else 1.2, true)
		if major and (max_kmh <= 200.0 or int(k) % 40 == 0):
			var s := str(int(k))
			var fs := 17
			var tw := f_med.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var lp := c + dir * (R - 44.0) + Vector2(-tw * 0.5, fs * 0.36)
			draw_string(f_med, lp, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.75))
		k += 10.0
	# conta-giros: arco fino por dentro, só na metade de baixo
	var rr := R - 66.0
	var r0 := deg_to_rad(205.0)
	var rs := deg_to_rad(130.0)
	draw_arc(c, rr, r0, r0 + rs, 48, Color(1, 1, 1, 0.08), 4.0, true)
	var rcol := Color("3cc8c0") if rpm < 0.82 else HOT
	draw_arc(c, rr, r0, r0 + rs * rpm, 48, rcol, 4.0, true)
	# ponteiro
	var nd := Vector2(cos(a_now), sin(a_now))
	var tip := c + nd * (R - 14.0)
	var base := c + nd * (R - 60.0)
	var side := Vector2(-nd.y, nd.x) * 3.0
	draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), ACCENT.lerp(Color.WHITE, 0.15))
	# número grande no centro
	var sp := str(int(round(kmh)))
	var fsb := 66
	var w := f_big.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fsb).x
	draw_string(f_big, c + Vector2(-w * 0.5, 18.0), sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fsb, TXT)
	var unit := "KM/H"
	var uw := f_small.get_string_size(unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(f_small, c + Vector2(-uw * 0.5, 40.0), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, DIM)
	# marcha numa caixinha
	var gb := Rect2(c + Vector2(-17, 52), Vector2(34, 32))
	draw_rect(gb, Color(1, 1, 1, 0.10) if gear != "R" else Color(HOT, 0.35))
	draw_rect(gb, Color(1, 1, 1, 0.35), false, 1.0)
	var gw := f_big.get_string_size(gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	draw_string(f_big, gb.position + Vector2(17 - gw * 0.5, 26), gear, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, TXT)
	# luzes de aviso embaixo
	var y := c.y + R - 18.0
	_lamp(Vector2(c.x - 54, y), "FAROL", lights, Color("5dade2"))
	_lamp(Vector2(c.x - 18, y), "P", handbrake, HOT)
	_lamp(Vector2(c.x + 18, y), "SIR", siren, Color("4d8dff"))
	var dcol := Color("58d68d") if damage < 0.35 else (Color("f5b041") if damage < 0.7 else HOT)
	_lamp(Vector2(c.x + 54, y), "MOTOR", damage > 0.35, dcol)


func _lamp(p: Vector2, txt: String, on: bool, col: Color) -> void:
	var fs := 11 if txt.length() > 2 else 14
	var w := f_small.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var cc := col if on else Color(1, 1, 1, 0.22)
	draw_string(f_small, p + Vector2(-w * 0.5, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, cc)
