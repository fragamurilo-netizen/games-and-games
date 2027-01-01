extends SceneTree
## Entrada com gente de verdade (4.47): o pé apoiado não desliza em nenhum jeito de andar, na escada cada pé pisa no
## degrau, na apresentação os dois vão ao centro sem patinar, o aquecimento mexe o corpo inteiro e ninguém da equipe
## fica com a mesma pose do outro nem congelado.
## godot --headless --path . --script res://tools/entrada_passos_probe.gd

const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
var checks := 0
var failures := 0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


## Quanto o pé de apoio (o mais baixo, no chão nos dois quadros) andou no plano, por segundo, em U.
class Slip:
	var last := {}
	var total := 0.0
	var worst := 0.0
	var span := 0.0
	func add(walk: Dictionary, root: Vector3, u: float, floor_y: float, dt: float) -> void:
		for key: String in ["nl", "fl"]:
			var at: Vector3 = root + (walk[key][1] as Vector3)
			var low := at.y - floor_y < 0.15 * u
			if last.has(key) and low and bool(last[key][1]):
				var v: Vector3 = at - (last[key][0] as Vector3)
				var d := Vector2(v.x, v.z).length() / u
				total += d
				worst = maxf(worst, d / dt)
				span += dt
			last[key] = [at, low]
	func rate() -> float:
		return total / maxf(span, 0.001)


func _init() -> void:
	var show := OS.get_cmdline_user_args().has("--mostra")
	var w := GameWorld.new()
	w.rng.seed = 5
	_check(Cena3D.ready() and Gait.ready(), "sem as gravações")
	var site := RingEntry.site(15.5, 5.0, -5.6)
	var dt := 1.0 / 60.0
	for div: String in ["M57", "M77", "M120", "F52"]:
		var f := FighterGenerator.make(w, div, 74.0, 0, false, "BRA")
		var r := Rig2D.from_fighter(w, f, 1.0)
		r.pose = {"crouch": 0.0, "torso": 4.0, "head": -4.0, "na_s": 12.0, "na_e": 20.0, "fa_s": -6.0, "fa_e": 18.0, "nl_h": 8.0,
			"nl_k": 4.0, "fl_h": -8.0, "fl_k": 6.0, "x": 0.0, "y": 0.0, "rot": 0.0, "sit": 0.0}
		var u := float(r.joints(0.0, 0.0, 1.0).U)
		# Corredor.
		for entry: String in Gait.STYLES:
			var pace := Gait.pace(r, u, entry)
			var slip := Slip.new()
			for k in 420:
				var moved := pace * k * dt
				slip.add(Gait.solve(r, u, entry, moved, 0.0, 0.0, 0.0, 0.0, k * dt), Vector3(moved, 0, 0), u, 0.0, dt)
			if show:
				print("%s %s: passo %.2f U/s, apoio desliza %.2f U/s" % [div, entry, pace / u, slip.rate()])
			_check(slip.rate() < 0.40, "%s %s: pé de apoio desliza %.2f U/s" % [div, entry, slip.rate()])
			_check(pace / u > 3.0 and pace / u < 8.5, "%s %s: anda a %.1f U/s" % [div, entry, pace / u])
		# Escada.
		var spots: Array[Vector3] = []
		for i in RingEntry.TREADS + 2:
			spots.append(RingEntry.tread(site, i) - RingEntry.tread(site, 0))
		var stepped := {}
		var low := 9.0
		for k in 401:
			var walk := Cena3D.climb(r, u, k / 400.0, spots)
			for key: String in ["nl", "fl"]:
				var at: Vector3 = walk[key][1]
				for i in spots.size():
					if absf(at.x - spots[i].x) < 0.05 and absf(at.y - 0.12 * u - spots[i].y) < 0.10 * u:
						stepped[i] = true
				# Altura do degrau embaixo do pé.
				var under := spots[0].y
				for i in spots.size():
					if at.x >= spots[i].x - 0.02:
						under = spots[i].y
				low = minf(low, (at.y - under) / u)
		_check(stepped.size() == spots.size(), "%s: pisou em %d dos %d apoios da escada" % [div, stepped.size(), spots.size()])
		_check(low > 0.0, "%s: o pé entra %.2f no degrau" % [div, low])
		# Ida ao centro, do canto até a frente do outro.
		var slip := Slip.new()
		var fast := 0.0
		var was := 0.0
		var n := int((FightStage2D.MEET_TO - FightStage2D.MEET_FROM) * FightStage2D.INTRO_S * 60.0)
		for k in n + 1:
			var x := lerpf(FightStage2D.CORNER_X, FightStage2D.STARE_X, RingEntry._ease(float(k) / n, 0.18))
			if k > 0:
				fast = maxf(fast, absf(x - was) / dt)
			was = x
			slip.add(RingEntry._walk(r, u, "ombros", FightStage2D.CORNER_X - x, 0.0, k * dt), Vector3(FightStage2D.CORNER_X - x, 0, 0), u, 0.0, dt)
		if show:
			print("%s: ao centro a %.1f U/s, apoio desliza %.2f U/s, escada %.2f" % [div, fast, slip.rate(), low])
		_check(fast < 6.5, "%s: vai ao centro correndo, %.1f U/s" % [div, fast])
		_check(slip.rate() < 0.40, "%s: patina na ida ao centro, %.2f U/s" % [div, slip.rate()])
		# Aquecimento e espera: corpo inteiro em movimento.
		for entry: String in Cena3D.WARM:
			for inside: bool in [true, false]:
				_check(_life(func(t: float) -> Dictionary: return Cena3D.warm(r, u, entry, t, inside), u, 4.0) > 0.5, "%s %s: aquecimento parado" % [div, entry])
		var stands: Array = []
		for pick in Cena3D.WAITS.size():
			var life := _life(func(t: float) -> Dictionary: return Cena3D.stand(r, u, t, pick), u, 8.0)
			_check(life > 0.10, "%s: espera %d congelada (%.2f)" % [div, pick, life])
			stands.append(Cena3D.stand(r, u, 3.0, pick))
		for a in stands.size():
			for b in range(a + 1, stands.size()):
				var apart := 0.0
				for key: String in ["na", "fa"]:
					apart = maxf(apart, maxf((stands[a][key][0] as Vector3).angle_to(stands[b][key][0]), (stands[a][key][1] as Vector3).angle_to(stands[b][key][1])))
				_check(apart > 0.25, "%s: esperas %d e %d com a mesma pose" % [div, a, b])
	print("Passos da entrada • %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures else 0)


## Maior abertura entre poses do trecho: mãos, em U, contadas a partir da bacia.
func _life(at: Callable, _u: float, span: float) -> float:
	var lo := Vector3.ONE * 99.0
	var hi := -lo
	for k in 60:
		var walk: Dictionary = at.call(span * k / 60.0)
		var hand := (walk.na[0] as Vector3) + (walk.na[1] as Vector3)
		var other := (walk.fa[0] as Vector3) + (walk.fa[1] as Vector3)
		hand += other
		lo = lo.min(hand)
		hi = hi.max(hand)
	return (hi - lo).length()
