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
