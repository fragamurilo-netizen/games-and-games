extends RefCounted
## A distância s é a projeção horizontal em metros, no sentido de -Z.
## Traçado, neve, câmera, arbitragem e gravidade usam o mesmo perfil.

const LANE := 6.7
const PENALTY := 2.5
var gates: Array[Vector3] = []  # distância, centro na raia, meia largura
var board := false
var finish := 0.0
var incline := 0.0
var limit := 0.0
var gap := 0.0


func _init(parallel: bool, duration: int, course_seed: int) -> void:
	board = parallel
	var rg := RandomNumberGenerator.new()
	rg.seed = course_seed
	incline = 0.338 if board else 0.30
	limit = LANE - 0.62 if board else 9.5
	var count := int(([11, 15, 19, 23] if board else [15, 24, 37, 56])[clampi(duration, 0, 3)])
	gap = 22.5 if board else 11.8
	var s := gap * 0.37
	var side := 1.0 if rg.randf() < 0.5 else -1.0
	var bend := rg.randf() * TAU
	for i in count:
		# A combinação vertical no slalom exige manter a borda em vez de trocar de lado.
		var double_gate := not board and i % 11 == 7
		if not double_gate:
			side = -side
		s += gap * (0.72 if double_gate else rg.randf_range(0.94, 1.09))
		var radius := rg.randf_range(2.42, 2.63) if board else rg.randf_range(2.08, 2.32)
		var line := sin(i * 0.57 + bend) * (0.35 if board else 1.45)
		var offset := rg.randf_range(2.93, 3.31) if board else rg.randf_range(2.61, 3.25)
		if i == 0:
			offset *= 0.85
		# Reservar também a largura do painel triangular junto à divisa das raias.
		var boundary := (LANE - 1.01 if board else limit) - radius
		gates.append(Vector3(s, clampf(line + side * offset,-boundary,boundary), radius))
	finish = s + gap * 1.35


func height(s: float) -> float:
	var d := maxf(0, finish - s)
	# Desaceleração progressiva da rampa nos últimos metros, com derivada contínua.
	var ramp := d - 9.0 if d >= 18.0 else d * d / 36.0
	return incline * ramp + 0.75 * sin(ramp * 0.062) + 0.24 * sin(ramp * 0.157)


func gradient(s: float) -> float:
	var d := maxf(0, finish - s)
	var ramp := d - 9.0 if d >= 18.0 else d * d / 36.0
	return (incline + 0.0465 * cos(ramp * 0.062) + 0.03768 * cos(ramp * 0.157)) * minf(1.0, d / 18.0)


func point(s: float, x := 0.0, above := 0.0) -> Vector3:
	return Vector3(x, height(s) + above, -s)
