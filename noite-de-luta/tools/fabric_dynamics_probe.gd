extends SceneTree
## Movimento relativo de cada painel. A malha completa das peças é
## verificada também em shorts_probe.gd.
## godot --headless --path . --script res://tools/fabric_dynamics_probe.gd

const Cloth := Rig2D.FabricDynamics
var failures := 0
var frames := 0
var seams := 0


func _check(ok: bool, label: String) -> void:
	if ok:
		return
	if failures < 9:
		push_error(label)
	failures += 1


func _actor(cut: String, material: int, fem: bool = false) -> Rig2D:
	var r := Rig2D.new()
	r.kit_cut = cut
	r.kit_fabric = material
	r.fem = fem
	r.dir = -1.0 if fem else 1.0
	return r


func _replay(prev: Dictionary, cur: Dictionary) -> void:
	var midway := Rig2D.blend(prev, cur, 0.5)
	var mirror := Rig2D.swap_sides(cur)
	var restored := Rig2D.swap_sides(mirror)
	for key in Cloth.KEYS:
		var avg := 0.5 * (float(prev.get(key, 0.0)) + float(cur.get(key, 0.0)))
		_check(is_equal_approx(midway[key], avg), "Interpolação de " + key)
		_check(restored.get(key, 0.0) == cur.get(key, 0.0), "Câmera dupla em " + key)
		if key.ends_with("_nl"):
			_check(mirror[key] == cur[key.replace("_nl", "_fl")], "Espelho em " + key)


func _mesh(r: Rig2D, side: String) -> void:
	var j := r.joints(0.0, 0.0, 52.0)
	var axis := ((j[side + "_kn"] as Vector2) - (j.hip as Vector2)) / Rig2D.L_THIGH
	var dim := 1.0 if side == "nl" else Rig2D.FAR
	r._ol = 0.84
	r._parts.clear()
	r._mp.clear()
	r._mc.clear()
	r._mu.clear()
	r._leg(j, side, Vector2.ZERO, r.skin, dim, j.U)
	r._shorts_leg(j, side, Vector2.ZERO, dim, j.U)
	var profile: Array = r._parts[side + "c"]
	var cs: PackedVector2Array = profile[0]
	var ns: PackedVector2Array = profile[1]
	var radius: PackedFloat32Array = profile[2]
	for i in 23:
		var u := float(i) / 11.0 - 1.0
		var hinge := cs[-4] + ns[-4] * radius[-4] * u
		var tape := cs[-3] + ns[-3] * radius[-3] * u
		var end := cs[-1] + ns[-1] * radius[-1] * u
		var shift := axis * r._hem_drop(u)
		_check((tape + shift - hinge).dot(axis) >= -0.02, "A fenda ultrapassou o painel em " + r.kit_cut)
		_check((end - tape).dot(axis) > 0.0, "Barra invertida em " + r.kit_cut)
		_check(end.y + shift.y <= maxf(j.gy, end.y) + 0.02, "A bainha afundou na lona em " + r.kit_cut)
		seams += 1


func _sweep(hz: int, cut: String, fabric: int, female: bool) -> Vector3:
	var dt := 1.0 / hz
	var r := _actor(cut, fabric, female)
	if hz == 60:
		r.face = FaceGen.features(3218, 1, 28, {"fem": int(female)})
		r._read_face()
		r._prep()
	var peak := Vector3.ZERO
	var previous := {}
	for tick in range(1 + hz * 3 / 2):
		var t := tick * dt
		var kick := smoothstep(0.08, 0.41, t) * (1.0 - smoothstep(0.46, 0.74, t))
		var fall := smoothstep(0.75, 1.19, t)
		r.px = (kick * 0.94 - 0.54 * fall) * r.dir
		r.pose = {"nl_h": 103.0 * kick + 67.0 * fall, "fl_h": 21.0 * fall, "rot": 91.0 * fall,
			"torso": -31.0 * kick, "tw": 38.0 * kick, "nl_k": 39.0 + 47.0 * fall, "sit": fall,
			"na_s": 71.0 * kick, "fa_s": -12.0 * kick, "y": 0.38 * sin(PI * fall)}
		if tick == roundi(hz * 1.19):
			r.secondary_impact(1.32, "mat")
		r.secondary(dt)
		if t < 0.75:
			var flare := maxf(absf(r.pose.front_gap_nl), absf(r.pose.back_gap_nl))
			peak = peak.max(Vector3(flare, absf(r.pose.dart_nl), absf(r.pose.back_slip_nl)))
		for key in Cloth.KEYS:
			var val := float(r.pose.get(key, 0.0))
			_check(is_finite(val) and absf(val) < 0.235, "Deslocamento inválido em " + key)
		if hz == 60 and tick in [11, 23, 29, 37, 67, 72, 77]:
			_mesh(r, "nl")
			_mesh(r, "fl")
			_replay(previous, r.pose)
		previous = r.pose
		frames += 1
	r.px += 8.0
	r.pose = {}
	r.secondary(dt)
	for key in Cloth.KEYS:
		_check(is_zero_approx(r.pose.get(key, 0.0)), "Impulso residual após corte em " + key)
	return peak


func _impact(hz: int, zone: String) -> float:
	var r := _actor("fenda", 1, true)
	var dt := 1.0 / hz
	r.secondary(dt)
	r.secondary_impact(1.0, zone)
	var peak := 0.0
	for i in 2 * hz:
		r.secondary(dt)
		peak = maxf(peak, absf(r.pose.back_slip_nl))
	for key in Cloth.KEYS:
		_check(absf(r.pose.get(key, 0.0)) < 0.001, "Não assentou após contato em " + key)
	return peak


func _wind(direction: float, material: int) -> Vector2:
	var r := _actor("board", material)
	for i in 60:
		r.px = 8.0 * i * direction / 60.0
		r.secondary(1.0 / 60.0)
	return Vector2(r.pose.front_gap_nl, r.pose.back_gap_nl)


## Reconstruir o tecido pelo quadro salvo, mesmo que o movimento ao
## vivo já tenha avançado. Os vértices incluem estampa, costura e fenda.
func _surface(r: Rig2D) -> PackedVector2Array:
	var j := r.joints(0.0, 0.0, 58.0)
	r._parts.clear()
	r._ol = 0.75
	r._leg(j, "nl", Vector2.ZERO, r.skin, 1.0, j.U)
	r._shorts_leg(j, "nl", Vector2.ZERO, 1.0, j.U)
	r._ol = 0.0
	r._mp.clear()
	r._mc.clear()
	r._mu.clear()
	r._shorts_leg(j, "nl", Vector2.ZERO, 1.0, j.U)
	_check(r._mp.size() == r._mc.size() and r._mp.size() == r._mu.size(), "Vértices e cor da peça")
	for vertex in r._mp:
		_check(vertex.is_finite(), "Vértice da fenda inválido")
	return r._mp.duplicate()


func _seek() -> void:
	var r := _actor("fenda", 1)
	r.face = FaceGen.features(781, 1, 28, {})
	r.kit_pattern = 2
	r._read_face()
	r._prep()
	for i in 17:
		r.pose = {"nl_h": 6.3 * i, "nl_k": 35.0, "torso": -20.0}
		r.secondary(1.0 / 60.0)
	var snap := r.pose.duplicate()
	var live := _surface(r)
	for i in 14:
		r.pose = {}
		r.secondary(1.0 / 60.0)
	r.pose = snap.duplicate()
	_check(_surface(r) == live and r.pose == snap, "Replay recalculou a roupa")
	for k in Cloth.KEYS:
		r.pose.erase(k)
	_check(_surface(r) != live, "Os pontos móveis não alteraram a malha")
	_check(not _surface(r).is_empty(), "Gravação antiga perdeu o calção")


## O calção do boxe e a bermuda de MMA compartilham o identificador
## board nos elencos antigos. A troca não pode herdar o molde do outro.
func _boxing_trunks() -> void:
	for female in [false,true]:
		var r := _actor("board",1,female)
		r.face = FaceGen.features(324,2,29,{"fem":int(female)})
		r._read_face()
		r._prep()
		for frame in 22:
			r.pose = {"nl_h": 1.85 * frame, "nl_k": 22.0, "fl_h": -17.0, "torso": 12.0}
			r.secondary(1.0/60.0)
		var held := r.pose.duplicate()
		var mma := _surface(r)
		var end_mma := r._tt[-1]
		r.boxing = true
		var box := _surface(r)
		var colors := r._mc.duplicate()
		_check(r._tt[-1] > end_mma and box != mma, "Boxe herdou a bermuda do MMA")
		_check(r._tt[-1] < Rig2D.L_THIGH, "A barra encobriu o joelho")
		_mesh(r,"nl")
		_mesh(r,"fl")
		for frame in 17:
			r.pose = {"nl_h": -2.3 * frame,"nl_k":33.0}
			r.secondary(1.0/60.0)
		r.pose = held.duplicate()
		_check(_surface(r) == box and colors == r._mc, "A reprise do boxe alterou a prega ou a iluminação")
		r.boxing = false
		_check(_surface(r) == mma, "O molde do boxe ficou preso no calção de MMA")


## Mantém as coxas paralelas e gira apenas o joelho. A extremidade
## recolhida deve puxar mais tecido, mesmo depois de cessar a rotação.
func _stretch(rate: int) -> void:
	var r := _actor("board", 1, true)
	var dt := 1.0 / rate
	r.pose = {"nl_h": 55.0, "fl_h": 55.0, "nl_k": 109.0, "fl_k": 0.0, "na_s": 171.0}
	for i in rate:
		r.secondary(dt)
	var folded := float(r.pose.front_slip_nl)
	_check(folded < r.pose.front_slip_fl - 0.024, "Tecido rígido ao flexionar o joelho")
	_check(r.pose.band_pull > 0.01, "O elástico soltou com o braço erguido")
	r.pose.nl_k = 0.0
	r.pose.na_s = 0.0
	r.secondary(dt)
	_check(r.pose.front_slip_nl < r.pose.front_slip_fl - 0.008, "Faltou atrito na extensão")
	for i in rate * 2:
		r.secondary(dt)
	_check(absf(r.pose.front_slip_fl - r.pose.front_slip_nl) < 0.001, "Barra presa depois de esticar")
	_check(absf(r.pose.band_pull) < 0.001, "Elástico sob tensão em repouso")


func _initialize() -> void:
	_seek()
	_boxing_trunks()
	for rate in [30, 60, 120]:
		_stretch(rate)
	var peak := Vector3.ZERO
	for female in [false, true]:
		for cut: String in Wardrobe.CUT_IDS:
			for fabric in [1, 3, 5, 6]:
				var a := _sweep(30, cut, fabric, female)
				var b := _sweep(60, cut, fabric, female)
				var c := _sweep(120, cut, fabric, female)
				_check((a - c).length() < 0.044 and (b - c).length() < 0.025, "Variação entre quadros em " + cut)
				if cut == "thai" and fabric == 1:
					peak = b
				if cut == "vale":
					_check(b.x < 0.019, "Compressão se afastou da perna")
	_check(peak.x > 0.05 and peak.y > 0.018 and peak.z > 0.014, "Painel de cetim rígido")
	for rate in [30, 60, 120]:
		var mat := _impact(rate, "mat")
		_check(mat > 0.027 and mat > _impact(rate, "leg") * 1.7, "Impulso de aterrissagem a %d Hz" % rate)
	var advance := _wind(1.0, 1)
	var retreat := _wind(-1.0, 1)
	_check(advance.x < 0.0 and advance.y > 0.0 and advance.is_equal_approx(Vector2(retreat.y, retreat.x)), "Sentido do vento relativo")
	_check(advance.y > 2.0 * _wind(1.0, 6).y, "Ventilação da microperfuração")
	var r := _actor("duplo", 4, true)
	for i in 16:
		r.pose = {"fa_s": i * 6.0}
		r.secondary(1.0 / 60.0)
	_check(r.pose.strap_rear > 0.01 and absf(r.pose.strap) < 0.001 and r.pose.band_pull > 0.003, "Alças ou elástico sem resposta")
	print("Tecido · %d quadros · %d pontos da barra · %d falhas" % [frames, seams, failures])
	quit(1 if failures else 0)
