extends SceneTree
## godot --headless -s res://tools/mat_shadows_2d_probe.gd
## Verifica a geometria enviada ao palco. A aparência exige inspeção gráfica.

const Shadow := preload("res://scripts/ui/fight2d/mat_shadows_2d.gd")
var failures := 0
var poses := 0
var supports := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			push_error(label)


func _projection(yaw: float, pitch: float, lane: float, lift: float) -> void:
	var rig := Rig2D.new()
	rig.pose = rig.stance()
	var j := rig.joints(244., 332., 44.)
	# Diferenciar a profundidade do pé próximo da linha do quadril.
	var plane := 346.
	j.nl_gy = plane
	j.nl_an = Vector2(219., plane - lift)
	j.nl_toe = Vector2(242., plane)
	var copy := j.duplicate(true)
	var mesh := Shadow.new()
	mesh.cast(j, lane, yaw, pitch, true)
	_check(j == copy, "A projeção alterou as articulações")
	var n := mesh._points.size()
	_check(n == 24 * 8 and mesh._indices.size() == 24 * 18, "Doze segmentos por banco")
	_check(mesh._uv.size() == n and mesh._colors.size() == n, "Malha incompleta")
	for i in n:
		_check(mesh._points[i].is_finite() and mesh._colors[i].a >= 0. and mesh._colors[i].a < 1., "Valor inválido")
	for bank in 2:
		# A bola do pé deve tocar exatamente o centro das duas faixas,
		# mesmo no pivô, sem deslocamento de uma junta para a outra.
		var index := (bank * 12 + 8) * 8
		var toe := (mesh._points[index+4] + mesh._points[index+5]) * .5
		var ankle := (mesh._points[index+2] + mesh._points[index+3]) * .5
		_check(toe.is_equal_approx(j.nl_toe), "Antepé descolou")
		if lift > 0.:
			_check(ankle.y < plane, "O calcanhar alto não projetou sombra para trás")
			_check(mesh._colors[index+2].a < mesh._colors[index+4].a, "Densidade não acompanhou a altura")
		else:
			_check(ankle.is_equal_approx(j.nl_an), "Calcanhar apoiado descolou")
		supports += 1
	var single := Shadow.new()
	single.cast(j, lane, yaw, pitch, false)
	_check(single._points.size() * 2 == n, "Qualidade de desempenho")
	_check(single._points == mesh._points.slice(0, n >> 1), "O refletor adicional mudou o apoio")
	poses += 1


func _initialize() -> void:
	for yaw: float in [-.21, 0., .21]:
		for pitch: float in [.21, .305, .62]:
			for lane: float in [-1., 0., 1.]:
				for lift: float in [0., 2., 8., 16., 21.]:
					_projection(yaw, pitch, lane, lift)
	var stage := FightStage2D.new()
	var rig := Rig2D.new()
	rig.pose = rig.stance()
	var old := AppSettings.cinema
	AppSettings.cinema = false
	stage._floor_contact(rig, Vector3(220.,330.,44.), true)
	_check(stage._mat_shadows._points.is_empty(), "O modo simples carregou sombras de cinema")
	AppSettings.cinema = old
	stage.free()
	print("Sombra lateral · %d poses · %d apoios · %d falhas" % [poses,supports,failures])
	quit(int(failures > 0))
