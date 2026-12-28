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
var discipline := "slalom"
var panels := false
var drag := 0.011
var entry_speed := 10.7
var lateral := 8.8
var runs := 1

## Parâmetros de jogo em metros e segundos. As provas rápidas precisam
## de mais espaço para frear e não têm segunda descida.
const ALPINE := {
	"gigante": {"count": [12, 18, 27, 42], "gap": 26.0, "slope": 0.35, "limit": 13.0, "half": 3.0,
		"bend": 4.7, "drag": 0.0066, "entry": 16.8, "lateral": 10.2},
	"super_g": {"count": [11, 16, 24, 36], "gap": 44.0, "slope": 0.39, "limit": 17.0, "half": 4.1,
		"bend": 6.7, "drag": 0.0041, "entry": 22.6, "lateral": 12.3},
	"descida": {"count": [9, 14, 21, 32], "gap": 78.0, "slope": 0.37, "limit": 21.0, "half": 5.0,
		"bend": 8.2, "drag": 0.0029, "entry": 29.0, "lateral": 13.5}
}


func _init(parallel: bool, duration: int, course_seed: int, event := "slalom") -> void:
	board = parallel
	var rg := RandomNumberGenerator.new()
	rg.seed = course_seed
	discipline = "paralelo" if board else event
	runs = 2 if duration == 3 and discipline in ["slalom", "gigante", "paralelo"] else 1
	if ALPINE.has(discipline):
		_alpine(rg, clampi(duration, 0, 3))
		return
	if board:
		entry_speed = 12.7
		drag = 0.0098
		lateral = 9.4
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


func _alpine(rg: RandomNumberGenerator, duration: int) -> void:
	var spec: Dictionary = ALPINE[discipline]
	panels = true
	incline = spec.slope
	gap = spec.gap
	limit = spec.limit
	lateral = spec.lateral
	entry_speed = spec.entry
	drag = spec.drag
	var distance := gap * 0.21
	var side := -1.0 if rg.randf() < 0.5 else 1.0
	var phase := rg.randf() * TAU
	for i in int(spec.count[duration]):
		# O gigante alterna raios curtos. O super-G encadeia pares de curvas.
		# Na descida, duas portas no mesmo arco deixam uma reta de aceleração.
		var speedway := discipline == "descida" and (i % 5 == 2 or i % 5 == 4)
		var tight := discipline == "super_g" and i % 6 in [3, 4]
		if not speedway:
			side = -side
		distance += gap * rg.randf_range(0.93, 1.08) * (0.83 if tight else 1.0)
		var offset := side * float(spec.bend) * rg.randf_range(0.85, 1.06)
		var center := sin(phase + i * 0.61) * (limit * 0.17)
		gates.append(Vector3(distance, center + offset, float(spec.half)))
	finish = distance + gap * 0.90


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


## Corredor mais compactado pelas passagens anteriores. X é sempre
## local à raia. O material da pista amostra a mesma curva a cada metro.
func corridor(s: float, next: int) -> Vector2:
	var a := gates[next - 1] if next > 0 else Vector3(0,0,gates[0].z)
	var b := gates[next] if next < gates.size() else Vector3(finish,0,a.z)
	var u := smoothstep(a.x,b.x,s)
	return Vector2(lerpf(a.y,b.y,u), lerpf(a.z,b.z,u) + (1.65 if panels else 0.62))


func powder(s: float, x: float, next: int) -> float:
	var path := corridor(s, next)
	return smoothstep(-1.3,1.4,absf(x - path.x) - path.y)


## Curvatura da linha central, em 1/m. Na crista a pressão diminui e
## na transição para o plano o atleta absorve a carga com os joelhos.
func curvature(s: float) -> float:
	var slope := gradient(s)
	return (gradient(s - 0.35) - gradient(s + 0.35)) / (0.70 * pow(1.0 + slope * slope, 1.5))
