extends Node
## Compara o mesmo gesto em quadros com tempos diferentes, incluindo
## toques adjacentes que não chegam a ter um quadro solto no meio.
class Probe extends Sport:
	var held_time := 0.0
	var taps := 0
	var lifts := 0
	var gestures := 0
	var target := Vector2.ZERO
	var first := Vector2.INF
	var release := Vector2.INF
	var longest := 0.0
	var ticks := 0

	func step(dt: float) -> void:
		ticks += 1
		t += dt
		longest = maxf(dt, longest)
		if Ctl.held("a"):
			held_time += dt
		taps += int(Ctl.hit("a"))
		lifts += int(Ctl.up("a"))
		gestures += int(Ctl.flick != Vector2.ZERO)
		target += Ctl.aim
		if Ctl.hit("a") and taps == 1:
			first = target
		if Ctl.up("a"):
			release = target


class BotProbe extends Probe:
	func step(dt: float) -> void:
		super.step(dt)
		Ctl.bot_btn = {"a": ticks == 1}



func _ready() -> void:
	var bad := 0
	for hz in [20, 24, 30, 50, 59, 60, 75, 120, 144, 240]:
		var p := Probe.new()
		Ctl.clear()
		Ctl.bot_on = true
		var dt := 1.0 / float(hz)
		for i in (2 * hz):
			Ctl.bot_aim = Vector2(2.2, -0.7) * dt
			Ctl.bot_btn = {"a":i < hz}
			Ctl.poll(dt)
			if i == 0:
				Ctl.flick = Vector2.LEFT
			if i == 1:
				Ctl._retaps["a"] = true
			p.advance(dt)
		var movement := Vector2(2.2,-0.7) * dt
		if p.first.distance_to(movement) > 0.0001 or p.release.distance_to(movement * (hz + 1)) > 0.0001:
			bad += 1
		if p.taps != 2 or p.lifts != 1 or p.gestures != 1 or not is_equal_approx(p.held_time,1.0):
			bad += 1
		if p.longest > 1.0 / 55.0 + 0.000001 or not is_equal_approx(p.t,2.0) or p.target.distance_to(Vector2(4.4,-1.4)) > 0.0001:
			bad += 1
		if hz >= 55 and p.ticks != 2 * hz:
			bad += 1
		print("%d Hz, %d passos, %.3f ms, %d toques, %d soltura, %d gesto, mira %s" % [hz,p.ticks,p.longest*1000,p.taps,p.lifts,p.gestures,p.target])
		p.free()
	Ctl.clear()
	var robot := BotProbe.new()
	robot.advance(0.05, true)
	if robot.taps != 1 or robot.lifts != 1 or robot.ticks != 3:
		bad += 1
	robot.free()
	Ctl.bot_on = false
	Ctl.clear()
	print("Amostragem do controle: %d falhas" % bad)
	get_tree().quit(int(bad > 0))
