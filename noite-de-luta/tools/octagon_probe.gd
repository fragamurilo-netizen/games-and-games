extends SceneTree
## Projeção, malha e limites do atlas da transmissão 2D.
var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var stage := FightStage2D.new()
	stage.size = Vector2(720, 480)
	stage._U = 50.0
	stage._ground = 420.0
	# Mesma carga na grade a 30, 60 e 120 Hz. O ressalto se dissipa
	# após soltar a malha, os lados trocam na câmera reversa.
	var loaded := Vector2.ZERO
	for rate: int in [30, 60, 120]:
		var pair := Vector2.ZERO
		for step in rate / 5:
			pair = FightStage2D._net_spring(pair, 0.33, 1.0 / rate)
		if rate > 30:
			_check(loaded.distance_to(pair) < 0.0001, "Pressão depende da frequência")
		loaded = pair
		for step in rate:
			pair = FightStage2D._net_spring(pair, 0.0, 1.0 / rate)
		_check(absf(pair.x) < 0.0001 and absf(pair.y) < 0.001, "Grade sem repouso")
	stage._net_replay({"net": [loaded, Vector2.ZERO, Vector2(2, 4)]}, {}, 0.0, true)
	_check(stage._fence_bulge(-1).is_zero_approx() and stage._fence_bulge(1).x > 0, "Câmera espelhada")
	stage._net_replay({}, {}, 0, false)
	_check(stage._fence_bulge(1).is_zero_approx(), "Replay legado")
	var left_rig := Rig2D.new()
	var right_rig := Rig2D.new()
	left_rig.px = -3.0
	right_rig.px = 3.0
	stage.rigs = [left_rig, right_rig]
	var original := {"side": 0, "dmg": 0.68}
	stage._act = {"b": original}
	var wide := stage._audio_beat()
	stage._vz = 1.5
	var close := stage._audio_beat()
	_check(original.size() == 2 and wide.audio_x0 < 0 and wide.audio_x1 > 0, "Posições estéreo")
	_check(close.audio_depth < wide.audio_depth and close.audio_x0 < wide.audio_x0, "Som segue a câmera")
	stage._vz = 1.0
	var wire := FightStage2D._chain_link()
	_check(wire == FightStage2D._chain_link() and wire.get_width() == 96, "Grade não compartilhada")
	for i in 8:
		var a := FightStage2D._oct_v(i)
		var b := FightStage2D._oct_v(i + 1)
		var spec := FightStage2D._bake_panel(a, b)
		_check(spec.rails[0] == a and spec.rails[-1].is_equal_approx(b), "Painel solto do poste")
		_check(spec.idx.size() == 48 and spec.uv.size() == 18, "Tesselagem da grade")
		_check(is_equal_approx(a.lerp(b, 0.5).length(), FightStage2D.OCT_R), "Apótema irregular")
		for vertex: int in spec.idx:
			_check(vertex >= 0 and vertex < spec.uv.size(), "Índice do arame")
		for angle: float in [-0.349, 0.0, 0.349]:
			stage._yaw_s = sin(angle)
			stage._yaw_c = cos(angle)
			for rail: Vector2 in spec.rails:
				var top := stage._proj(rail.x, FightStage2D.FENCE_H, rail.y)
				var base := stage._proj(rail.x, 0.0, rail.y)
				_check(top.is_finite() and base.is_finite() and top.y < base.y, "Painel invertido")
				_check(is_equal_approx(top.x, base.x), "Poste inclinado")
	for idx: int in FightStage2D.RING_IDX:
		_check(idx >= 0 and idx < 16, "Índice da lona")
	for idx: int in FightStage2D.PAD_IDX:
		_check(idx >= 0 and idx < 2 * FightStage2D.PAD_SHADES.size(), "Índice do protetor")
	var rig := Rig2D.new()
	rig._glow(Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Color.WHITE)
	_check(rig._mp.size() == 4 and rig._mu.size() == 4 and rig._mc.size() == 4, "Reflexo fora do lote")
	for uv: Vector2 in rig._mu:
		var offset := uv * Vector2(Rig2D.ATLAS_W, Rig2D.SHADE_H) - Vector2(Rig2D.SPOT_X, Rig2D.SPOT_Y)
		_check(Rect2(0, 0, Rig2D.SPOT_SIZE, Rig2D.SPOT_SIZE).has_point(offset), "Reflexo fora da textura")
	stage.free()
	print("Octógono · 8 lados × 3 ângulos × 9 montantes, índices e reflexo · falhas ", failures)
	quit(1 if failures > 0 else 0)
