class_name PadGestures
extends RefCounted
## Lê um analógico: empurrão seco, quarto de volta, giro contínuo e direção segurada.
## Não conhece a luta. Recebe o eixo e o tempo, devolve o que a mão acabou de fazer.

const REST := 0.32
const EDGE := 0.72
## Um toque vai à borda e volta dentro deste tempo.
const TAP := 0.24

var axis := Vector2.ZERO
## Voltas feitas desde a última leitura.
var turned := 0.0
var engaged := false
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _since := 0.0
var _rest := 1.0
var _sum := 0.0
var _swept := false


func clear() -> void:
	axis = Vector2.ZERO
	turned = 0.0
	engaged = false
	_sum = 0.0
	_swept = false
	_rest = 1.0


static func name_of(v: Vector2) -> String:
	if absf(v.x) > absf(v.y):
		return "frente" if v.x > 0.0 else "tras"
	return "cima" if v.y < 0.0 else "baixo"


## Devolve os gestos deste quadro: "empurra:X" ao chegar à borda, "toque:X" se voltou logo,
## "quarto:menor" ou "quarto:maior" no quarto de volta que termina em cima ou embaixo.
func feed(v: Vector2, dt: float) -> Array[String]:
	var out: Array[String] = []
	axis = v
	if not engaged:
		if v.length() >= EDGE:
			engaged = true
			_from = v.normalized()
			_last = _from
			_since = 0.0
			_sum = 0.0
			_swept = false
			out.append("empurra:" + name_of(v))
		else:
			_rest += dt
		return out
	_since += dt
	if v.length() < REST:
		engaged = false
		_rest = 0.0
		if _since <= TAP and absf(_sum) < 0.12:
			out.append("toque:" + name_of(_from))
		return out
	var now := v.normalized()
	var turn := _last.angle_to(now) / TAU
	_last = now
	# Um salto de um lado ao outro não é giro, é empurrão para trás.
	if absf(turn) < 0.30:
		turned += absf(turn)
		_sum += turn
	if not _swept and absf(_sum) >= 0.19:
		_swept = true
		out.append("quarto:" + ("menor" if now.y < 0.0 else "maior"))
	return out


func spin() -> float:
	var v := turned
	turned = 0.0
	return v


func held(way: String, margin := 0.55) -> bool:
	return axis.length() >= margin and name_of(axis) == way


func pushed_from() -> Vector2:
	return _from
