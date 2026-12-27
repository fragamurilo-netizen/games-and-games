extends Node
## Usa lançamento, terreno, quique, rolagem e mira da partida, sem construir a arena.
## bash tools/run.sh golfe_voo_test

class FlatCourse extends "res://scripts/sports/golf.gd":
	var surface := "fairway"

	func _h(_x: float, _z: float) -> float:
		return 0.0

	func _surface(_x: float, _z: float) -> String:
		return surface


var game := FlatCourse.new()
var bad := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		bad += 1
	print("OK     " if ok else "FALHOU ", msg)


func _shot(cl: int, kind := 0, power := 1.0, shape := 0, hz := 60.0) -> Dictionary:
	var p := Vector3.UP * game.BR
	var b := game._launch(p, 0.0, power, 0.0, cl, kind, shape, "fairway", 0.0)
	var apex := 0.0
	var air_time := 0.0
	for k in int(30.0 * hz):
		var event := game._ball_step(b, 1.0 / hz, true)
		apex = maxf(apex, (b["p"] as Vector3).y)
		if b["land"] == Vector3.ZERO:
			air_time += 1.0 / hz
		if event == "parou":
			break
	var land: Vector3 = b["land"]
	var end: Vector3 = b["p"]
	return {"carry": land.x, "side": land.z, "end": end, "roll": end.x - land.x, "apex": apex, "time": air_time, "stopped": b["v"] == Vector3.ZERO}


func _ready() -> void:
	Ar.calmo()
	game.flag = Vector3(400, 0, 0)
	var t0 := Time.get_ticks_msec()
	for item: Array in [[0, 0, "fairway", 12, 35], [1, 0, "fairway", 12, 35], [2, 0, "green", 6, 22], [3, 0, "green", 3, 16], [4, 0, "green", 1, 9], [5, 0, "green", -2, 4], [6, 0, "green", -3, 3], [3, 1, "fairway", 20, 40], [6, 2, "green", -4, 2], [5, 3, "green", 5, 20]]:
		var cl: int = item[0]
		var kind: int = item[1]
		game.surface = item[2]
		var full: float = game.CLUBS[cl][1] * [1.0, 0.85, 0.62, 1.0][kind]
		if kind == 3:
			full = 16.0
		var r := _shot(cl, kind)
		var error := absf(r.carry - full)
		for pw: float in [0.12, 0.4, 0.73, 0.95, 1.052]:
			error = maxf(error, absf(_shot(cl, kind, pw).carry - full * pw))
		var ok: bool = r.stopped and error < 1.0 and r.roll >= item[3] and r.roll <= item[4]
		_check(ok, "%-15s %-6s voo %6.2f / %6.2f m, altura %.1f m, tempo %.1f s, rolagem %+.2f m, maior erro de voo %.2f m" % [game.CLUBS[cl][0], game.TYPES[kind], r.carry, full, r.apex, r.time, r.roll, error])
	game.surface = "fairway"
	var draw := _shot(0, 0, 1.0, -2)
	var fade := _shot(0, 0, 1.0, 2)
	_check(draw.side < -2.0 and is_equal_approx(-draw.side, fade.side), "draw e fade desviam em lados opostos (%.1f / %.1f m)" % [draw.side, fade.side])
	game.wind = Vector3(0, 0, 4.0)
	var crosswind := _shot(0)
	var low := _shot(3, 1)
	var high := _shot(3, 0)
	_check(crosswind.side > 3.0 and low.side < high.side, "vento lateral leva o driver %.1f m e pesa menos no punch" % crosswind.side)
	var dt_error: float = crosswind.end.distance_to(_shot(0, 0, 1.0, 0, 144.0).end)
	_check(dt_error < 0.30, "diferença entre 60 e 144 Hz %.3f m" % dt_error)
	game.bp = Vector3.UP * game.BR
	game._predict(0.1)
	_check((game.pred.end as Vector3).distance_to(crosswind.end) < 0.01, "marca do mapa coincide com a trajetória da bola no vento")
	game.wind = Vector3.ZERO
	game.surface = "green"
	var putt := game._run(game._launch_putt(game.bp, 0.0, 8.0, 0.0), false)
	_check(absf(putt.end.x - 8.0) < 0.02, "putt de 8 m em green plano")
	game.flag = Vector3(8, 0, 0)
	putt = game._run(game._launch_putt(game.bp, 0.0, 8.0, 0.0), false)
	_check(putt.ev == "buraco", "captura da bola junto ao fim do putt")
	game.free()
	print("contas em %d ms" % (Time.get_ticks_msec() - t0))
	print("Trajetórias no golfe · %d falhas" % bad)
	get_tree().quit(1 if bad else 0)
