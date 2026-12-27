extends "res://scripts/reality/view/house_props.gd"


const Life := preload("res://scripts/reality/view/house_life.gd")
const R := 0.029
const LIMIT := Vector2(1.151, 0.561)
const COLORS := ["#fff5e0", "#ffc72b", "#2786ec", "#ef3317", "#7641be", "#fb6515", "#07755f", "#b91c4f", "#130f1e", "#ffac12", "#368de5"]
var points := PackedVector2Array()
var speed := PackedVector2Array()
var sides := {}
var player := -1
var _side := 1
var _prev := -1.0
var _shot := 0
var _awake := false
var balls: MultiMesh
var _xf := Transform3D.IDENTITY


func table(c: Dictionary) -> void:
	var wood := _m(c, "corpo")
	var trim := _s("latao_escovado")
	var rail := _s("couro_preto")
	var felt := _s({"p": "tecido", "a": "#147262", "b": "#185d57", "s": 0.22, "bump": 0.17})
	_rbox(c, 0, 0.575, 0, Vector3(2.5, 0.22, 1.35), 0.061, wood)
	_rbox(c, 0, 0.685, 0, Vector3(2.52, 0.027, 1.37), 0.012, trim)
	_rbox(c, 0, 0.72, 0, Vector3(2.47, 0.052, 1.32), 0.021, felt)
	for s: int in [-1, 1]:
		_rbox(c, s * 1.24, 0.758, 0, Vector3(0.12, 0.11, 1.055), 0.022, rail)
		_rbox(c, s * 1.184, 0.765, 0, Vector3(0.02, 0.052, 1.028), 0.009, felt)
		for z: float in [-0.3, 0.0, 0.3]:
			_cyl(c, s * 1.24, 0.813, z, 0.01, 0.01, 0.002, trim)
		for side: int in [-1, 1]:
			_cyl(c, s * 0.99, 0, side * 0.49, 0.087, 0.145, 0.48, wood)
			_cyl(c, s * 0.99, 0.04, side * 0.49, 0.095, 0.1, 0.034, trim)
			_rbox(c, s * 0.59, 0.758, side * 0.65, Vector3(1.04, 0.11, 0.12), 0.018, rail)
			_rbox(c, s * 0.59, 0.765, side * 0.592, Vector3(1.025, 0.052, 0.02), 0.009, felt)
			for k in 3: _cyl(c, s * (k + 1) * 0.295, 0.813, side * 0.65, 0.01, 0.01, 0.002, trim)
		for x: float in [-1.18, 0, 1.18]:
			_cyl(c, x, 0.68, s * 0.59, 0.081, 0.078, 0.096, trim)
			_cyl(c, x, 0.776, s * 0.59, 0.069, 0.069, 0.003, _s("#0a0b11"))
	var b := MeshBatch.new()
	b.sphere(Transform3D.IDENTITY, Vector3.ONE * R, Life._mat(0.15), Color.WHITE, 12, 20)
	balls = Life._batch(c.casa, "Bolas", b.commit(), COLORS.size(), c.casa._lay(c.room))
	balls.visible_instance_count = COLORS.size()
	_xf = c.xf
	for i in COLORS.size():
		balls.set_instance_color(i, _cl(COLORS[i]))
		speed.append(Vector2.ZERO)
		points.append(Vector2.ZERO)
	for s: int in [-1, 1]: sides[Life._key(_xf * Vector3(s * 1.7, 0, 0))] = s
	_reset_balls()


func _reset_balls() -> void:
	var i := 1
	for row in 4:
		for n in range(row + 1):
			points[i] = Vector2(-_side * (0.33 + 0.052 * row), (n - 0.5 * row) * 0.06)
			speed[i] = Vector2.ZERO
			i += 1
	_place()
	_draw()


func _place() -> void:
	points[0] = Vector2(_side * 0.64, 0)
	speed[0] = Vector2.ZERO
	for i in range(1, points.size()):
		if points[0].distance_squared_to(points[i]) < 4.0 * R * R: points[i].y += 0.119


func players(occupants: Dictionary) -> void:
	if occupants.has(player): return
	_prev = -1
	player = -1
	if occupants.is_empty(): return
	player = occupants.keys()[0]
	_side = occupants[player]
	_reset_balls()


func cue(clock: float) -> void:
	var phase := fposmod(clock, 4.0)
	if phase < _prev:
		_place()
		_draw()
	if _prev < 2.0 and phase >= 2.0:
		var aim := Vector2(-_side, 0)
		var dist := INF
		for i in range(1, points.size()):
			if points[i].x > 2.0: continue
			var delta := points[i] - points[0]
			var err := absf(delta.y) + (1.0 if delta.x * _side >= 0 else 0.0)
			if err < dist:
				dist = err
				aim = delta.normalized()
		if dist == INF: _reset_balls()
		speed[0] = aim.rotated(0.019 * sin(_shot * 1.7)) * (1.87 + 0.23 * (_shot % 3))
		_shot += 1
		_awake = true
	_prev = phase


func step(dt: float) -> void:
	if not _awake: return
	var remaining := minf(dt, 0.24)
	while remaining > 0.0 and _awake:
		var t := minf(remaining, 0.007)
		remaining -= t
		_awake = false
		for i in points.size():
			if speed[i] == Vector2.ZERO: continue
			_awake = true
			var p := points[i] + speed[i] * t
			var v := speed[i].move_toward(Vector2.ZERO, t * 0.59)
			if absf(p.y) > LIMIT.y - 0.012 and (absf(p.x) < 0.069 or absf(p.x) > LIMIT.x - 0.047):
				points[i] = Vector2(3, 3)
				speed[i] = Vector2.ZERO
				continue
			if absf(p.x) > LIMIT.x: v.x = -signf(p.x) * absf(v.x) * 0.78
			if absf(p.y) > LIMIT.y: v.y = -signf(p.y) * absf(v.y) * 0.78
			speed[i] = v
			points[i] = p.clamp(-LIMIT, LIMIT)
		for i in points.size():
			if points[i].x > 2.0: continue
			for j in range(i):
				var diff := points[i] - points[j]
				if diff.length_squared() >= 4 * R * R: continue
				var normal := diff.normalized()
				var push := (R - diff.length() * 0.5) * normal
				points[i] += push
				points[j] -= push
				var impulse := minf((speed[i] - speed[j]).dot(normal), 0.0) * 0.97 * normal
				speed[i] -= impulse
				speed[j] += impulse
	_draw()


func _draw() -> void:
	var n := 0
	for i in points.size():
		if points[i].x > 2.0: continue
		balls.set_instance_color(n, _cl(COLORS[i]))
		balls.set_instance_transform(n, _xf.translated_local(Vector3(points[i].x, 0.775, points[i].y)))
		n += 1
	balls.visible_instance_count = n
