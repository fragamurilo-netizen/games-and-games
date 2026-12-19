extends "res://tools/drive_test.gd"
## Regressão de cruzamentos de pontes urbanas no mesmo nível. Exercita ambas
## as direções do cruzamento da 9610 com a 9292, com a física normal do jogo.
## godot --headless --path . -- --tool=bridge_test

func _ready() -> void:
	_only = "costa"
	_verbose = true
	_run.call_deferred()


func _costa_test() -> void:
	var costa: CostaVerde = g.costa
	var graph := StreetGraph.new()
	graph.build(costa.data, Vector2i(2, -11), Vector2i(2, -11), costa.data.pa_rect)
	var center := graph.nearest(Vector3(539, 28, -2531), true, 3.0)
	if center < 0 or graph.car_neighbors(center).size() < 4:
		_fail("o grafo não uniu os quatro acessos do cruzamento")
	var levels := StreetGraph.new()
	var ground := levels._node(Vector3(20, 0, 30))
	var upper := levels._node(Vector3(20, 8, 30))
	if upper == ground or upper != levels._node(Vector3(20, 8.1, 30)):
		_fail("o grafo confundiu o chão e o viaduto")
	var v: Vehicle = g.traffic.make_vehicle("sedan")
	v.set_mode(Vehicle.PLAYER)
	v.driver_id = -2
	g.camera.set_target(v)
	for id in [9610, 9292]:
		var rd := costa.data.road(id)
		var r := await _drive_road(v, costa, rd)
		print("Ponte %d, %.1f/%.1f m, batidas %d, dano %.1f, preso %s, desvio %.2f m" % [id, r.dist, r.len, r.hits, r.dmg, r.stuck, r.off_y])
		if r.hits or r.dmg > 0 or r.stuck or r.off_y >= 1.5 or r.dist + 4.0 < r.len:
			_fail("cruzamento bloqueado na via %d" % id)
	v.queue_free()
