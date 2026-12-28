extends Node
## Quanto custa o trânsito cheio: põe N carros nas ruas do centro na hora do pico e mede o tempo da
## simulação do trânsito, da tripulação e da física por quadro.
##   godot --headless --path . -- --tool=bench_fluxo --alvos=50,100

var _targets := PackedInt32Array([50, 100])


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--alvos="):
			_targets.clear()
			for s in a.substr(8).split(","):
				_targets.append(int(s))
	_run.call_deferred()


func _run() -> void:
	var g: Node = load("res://scripts/game_root.gd").new()
	add_child(g)
	if not g.built:
		await g.ready_to_play
	var tr: RegionTraffic = g.region_traffic
	Clock.advance(maxf(8.0 * 60.0 - Clock.minute_of_day(), 0.0))
	for target in _targets:
		tr.force_target = target
		var t := 0.0
		while t < 14.0 and tr.cars.size() < target:
			await get_tree().physics_frame
			t += 1.0 / 60.0
		var sum_p := 0.0
		var sum_f := 0.0
		var worst := 0.0
		var n := 0
		for i in 240:
			await get_tree().physics_frame
			sum_p += Performance.get_monitor(Performance.TIME_PROCESS)
			sum_f += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
			worst = maxf(worst, tr.cost_ms)
			n += 1
		print("%d carros (pedidos %d, %d estacionados, encheu em %.1f s): trânsito %.2f ms (pior média %.2f), processo %.1f ms, física %.1f ms, %d corpos de gente" % [
			tr.cars.size(), target, tr.parking.spots.size(), t, tr.cost_ms, worst, sum_p / n * 1000.0, sum_f / n * 1000.0, g.npcs.bodies.size()])
	if "--partes" in OS.get_cmdline_user_args():
		await _parts(g, tr)
	get_tree().quit()


func _avg() -> float:
	for i in 10:
		await get_tree().process_frame
	var sum := 0.0
	for i in 60:
		await get_tree().process_frame
		sum += Performance.get_monitor(Performance.TIME_PROCESS)
	return sum / 60.0 * 1000.0


## Desliga uma parte por vez e mostra quanto o quadro alivia.
func _parts(g: Node, tr: RegionTraffic) -> void:
	print("processo com tudo: %.1f ms" % await _avg())
	var vs: Array = tr.cars.map(func(c: RegionTraffic.RCar) -> Node: return c.v)
	var riders: Array = g.npcs.bodies.values().filter(func(b: NpcBody) -> bool: return not b.person.ride.is_empty())
	for part: Array in [["veículos", vs], ["%d corpos em veículos" % riders.size(), riders], ["gente", [g.npcs]], ["tripulação", [g.crew]], ["região", [g.region]], ["vida", [g.life]], ["hud", [g.hud]]]:
		for n: Node in part[1]:
			if is_instance_valid(n):
				n.process_mode = Node.PROCESS_MODE_DISABLED
		print("sem %s: %.1f ms" % [part[0], await _avg()])
		for n: Variant in part[1]:
			if is_instance_valid(n):
				(n as Node).process_mode = Node.PROCESS_MODE_INHERIT
