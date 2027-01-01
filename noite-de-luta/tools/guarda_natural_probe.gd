extends SceneTree
## godot --headless --path . --script res://tools/guarda_natural_probe.gd
## Oito segundos sem lances. Descartar o primeiro segundo, medir o resto na
## lona e em relação à bacia. Assim uma passada não vira um tranco no pescoço.
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const SECONDS := 8
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	for hz in [30, 60]:
		await _guard(hz)
	print("Guarda natural · falhas ", failures)
	quit(int(failures > 0))


class Posture:
	var neck := PackedFloat32Array()
	var hands := PackedFloat32Array()
	var lungs := Vector3.ZERO
	var scale := Vector2.ZERO
	var frames := 0
	var front := -INF
	var back := INF
	var was := PackedVector3Array()
	var before := PackedVector3Array()
	var stretch := 0.0

	func sample(view: FightView3D, fig: Dictionary, hz: int) -> void:
		var rig: Rig2D = fig.rig
		var u := float(fig.joints.U)
		var points := Steady.points(fig)
		var raw: PackedVector3Array = fig.steady.raw
		var base := view.on_canvas(points[Steady.HIP])
		var now := PackedVector3Array()
		for joint: int in [Steady.HEAD, Steady.WR, Steady.WR + 1]:
			now.append((view.on_canvas(points[joint]) - base) / u)
		front = maxf(front, now[0].x)
		back = minf(back, now[0].x)
		for joint: int in [Steady.HIP, Steady.HEAD]:
			var diff := points[joint].distance_to(points[Steady.NECK]) - raw[joint].distance_to(raw[Steady.NECK])
			stretch = maxf(stretch, absf(diff) / u)
		if not before.is_empty():
			for j in now.size():
				var accel := (now[j] - 2.0 * was[j] + before[j]).length() * hz * hz * 0.215 / 9.81
				if j == 0:
					neck.append(accel)
				else:
					hands.append(accel)
		before = was
		was = now
		var inhale := float(rig.pose.rib)
		var chest: Transform3D = fig.body._world[Body3D.B_CHEST]
		var swell := (chest.basis.get_scale().x - 1.0) * 100.0
		lungs += Vector3(inhale * inhale, swell * swell, inhale * swell)
		scale += Vector2(inhale, swell)
		frames += 1

	func check(hz: int, side: int) -> bool:
		if frames != hz * (SECONDS - 1) or hands.is_empty() or neck.is_empty():
			return false
		var xx := lungs.x - scale.x * scale.x / frames
		var yy := lungs.y - scale.y * scale.y / frames
		var corr := (lungs.z - scale.x * scale.y / frames) / sqrt(maxf(xx * yy, 0.000001))
		neck.sort()
		hands.sort()
		var n95 := neck[int(0.95 * neck.size())]
		var w95 := hands[int(0.95 * hands.size())]
		print("%d Hz · canto %d · %d quadros · correlação tórax %.3f · desvio do comprimento %.5f U · excursão da cabeça %.2f cm · cabeça P95 %.2f pico %.2f g · luvas P95 %.2f pico %.2f g" % [hz, side, frames, corr, stretch, (front - back) * 21.5, n95, neck[-1], w95, hands[-1]])
		# Impedir que uma pose congelada passe pela média.
		return corr > 0.94 and stretch < 0.001 and front - back > 0.28 and n95 < 1.5 and w95 < 2.1 and neck[-1] < 9.0 and hands[-1] < 18.0


func _guard(hz: int) -> void:
	var world := GameWorld.new()
	world.rng.seed = 18
	var a := FighterGenerator.make(world, "M77", 74.0, 27, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 74.0, 28, false, "USA")
	a.base = "boxe"
	b.base = "muay_thai"
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.size = Vector2(480, 320)
	stage.intro = false
	var view := FightView3D.new()
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	await process_frame
	var reports: Array[Posture] = [Posture.new(), Posture.new()]
	for tick in SECONDS * hz:
		stage._process(1.0 / hz)
		view._process(1.0 / hz)
		if tick >= hz:
			for i in 2:
				reports[i].sample(view, view._figs[i], hz)
	for i in 2:
		if not reports[i].check(hz, i):
			failures += 1
	view.queue_free()
	stage.free()
	await process_frame
