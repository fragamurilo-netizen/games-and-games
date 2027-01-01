extends SceneTree
## godot --headless --path . --script res://tools/presenca_entrada_probe.gd
## A passada, os gestos e a troca de base saem do mesmo instante do corredor.
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
var checks := 0
var errors := 0
var extension := 1.0
var dip := 1.0
var step := 0.0
var spread := 1.0
var lead_stops := 0
var strikes := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors <= 6:
			push_error(label)


func _sample(r: Rig2D, style: String, t: float) -> Dictionary:
	var moved := Gait.pace(r, 1.0, style) * Walkout.stride_time(t)
	var still := smoothstep(Walkout.SLOW_AT, Walkout.STOP_AT, t)
	var p := Gait.solve(r, 1.0, style, moved, 0.0, 0.0, still, 0.0, t)
	return p


func _pose(r: Rig2D, style: String, t: float) -> Dictionary:
	var p := _sample(r, style, t)
	Gait.perform(p, r, style, t, 1.0, Walkout.STYLES[style])
	return p


func _reach(p: Dictionary, r: Rig2D, arm: String) -> float:
	var bones: Array = p[arm]
	return ((bones[0] as Vector3).x * r.upper_arm + (bones[1] as Vector3).x * r.forearm) / (r.upper_arm + r.forearm)


func _features(r: Rig2D) -> void:
	for lead: bool in [true, false]:
		var point := _pose(r, "agitado", 1.45 if lead else 1.95)
		var arm := (r.lead() if lead else r.rear()) + "a"
		var other := (r.rear() if lead else r.lead()) + "a"
		var hit := _reach(point, r, arm)
		extension = minf(extension, hit)
		strikes += int(hit > 0.90)
		_check(hit > 0.90 and _reach(point, r, other) < 0.65, "Sombra sem alternância")
		_check(point[other][1].y > 0.80, "Soltou a guarda durante a série")
	var duck := _pose(r, "esquiva", 1.54)
	dip = minf(dip, float(_sample(r, "esquiva", 1.54).hip.y) - float(duck.hip.y))
	_check(dip > 0.17, "A esquiva não dobrou os joelhos")
	var cheer := _pose(r, "festa", 2.4)
	_check(cheer.na[0].y > 0.55 and cheer.fa[0].y > 0.55, "Faltou saudar a torcida")
	var ear := _pose(r, "escuta", 1.93)
	_check(ear.na[0].z > 0.50 and ear.na[1].y > 0.55 and ear.fa[0].y < 0.1, "A mão não buscou a orelha")
	var high := _sample(r, "saudacao", 9.88)
	Gait.perform(high, r, "saudacao", 9.88, 1.0, {"ritual":"aponta_ceu"})
	_check(high.na[0].y > 0.80 and high.fa[0].y < 0.0, "Perdeu o ritual do atleta")


func _profile(r: Rig2D, entry: String) -> void:
	var stop := _pose(r, entry, 9.97)
	var front: Vector3 = stop[r.lead() + "l"][1]
	var rear: Vector3 = stop[r.rear() + "l"][1]
	spread = minf(spread, front.x - rear.x)
	lead_stops += int(front.x > rear.x)
	_check(front.x > rear.x and minf(front.y, rear.y) >= 0.119, "Parada na base invertida")
	if entry not in ["bandeira", "oracao"]:
		_check(stop.na[1].y > 0.85 and stop.fa[1].y > 0.85, "A guarda não subiu")
	var prev := {}
	for i in 313:
		var t := i / 30.0
		var p := _pose(r, entry, t)
		if not prev.is_empty():
			for arm: String in ["na", "fa"]:
				for j in 2:
					var now: Vector3 = p[arm][j]
					var before: Vector3 = prev[arm][j]
					step = maxf(step, rad_to_deg(before.angle_to(now)))
					_check(now.is_finite() and now.is_normalized(), "Osso do braço esticado")
		if i % 30 == 0:
			var base := _sample(r, entry, t)
			_check(p.nl == base.nl and p.fl == base.fl, "Gesto puxou um pé")
			_check(absf((p.chest as Basis).determinant() - 1.0) < 0.0001, "Tronco deformado")
		prev = p
	_check(stop == _pose(r, entry, 9.97), "Avançar ou voltar alterou a pose")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 454
	AppSettings.reduce_motion = false
	var stops := 0
	for div: String in ["F52", "M77", "M120"]:
		var f := FighterGenerator.make(w, div, 74, 26, false, "BRA")
		var rig := Rig2D.from_fighter(w, f, 1.0)
		for left in [false, true]:
			rig.southpaw = left
			_features(rig)
			for entry: String in Walkout.STYLES:
				if entry != "equipe":
					_profile(rig, entry)
					stops += 1
		AppSettings.reduce_motion = true
		_check(_sample(rig, "agitado", 1.45) == _pose(rig, "agitado", 1.45), "Gesto extra em movimento reduzido")
		AppSettings.reduce_motion = false
	_check(step < 35.0, "Salto na trajetória do braço")
	print("Sombra · %d/12 retas estendidas · menor projeção %.1f%% · esquiva %.3f U" % [strikes, extension * 100.0, dip])
	print("Parada na base correta · %d/%d · menor separação %.3f U · maior giro do braço a 30 Hz %.2f°" % [lead_stops, stops, spread, step])
	print("Presença na entrada · %d verificações · %d falhas" % [checks, errors])
	quit(int(errors > 0))
