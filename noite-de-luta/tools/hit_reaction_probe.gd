extends SceneTree
## godot --headless --path . --script res://tools/hit_reaction_probe.gd
## Reação física ao golpe, base que acompanha o soco e marcas no corpo.

const HitReaction := preload("res://scripts/ui/fight2d/hit_reaction.gd")
var failures := 0


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


## Crista, instante da crista e tempo até o repouso de uma parte do corpo.
func _curve(rate: int, channel: String, power: float) -> Vector3:
	var body := HitReaction.new()
	body.head_hit(power, Vector2(0.81, -0.21), "n", 41)
	var peak := 0.0
	var at := 0.0
	var rest := 3.0
	for i in rate * 3:
		body.tick(1.0 / rate, false, false)
		var value := absf(float(body._pos.get(channel, 0.0)))
		if value > peak:
			peak = value
			at = (i + 1.0) / rate
		if body.resting():
			rest = (i + 1.0) / rate
			break
	return Vector3(peak, at, rest)


func _oscillators() -> void:
	var slow := _curve(30, "head", 0.7)
	var fast := _curve(120, "head", 0.7)
	check(absf(slow.x - fast.x) < 0.10 * fast.x, "Mesma crista da cabeça a 30 e 120 Hz")
	check(fast.y < 0.10 and fast.x > 18.0, "A cabeça responde em menos de um décimo de segundo")
	check(_curve(120, "na_e", 0.7).y > fast.y + 0.03, "A guarda abre depois da cabeça")
	check(fast.z < 2.2, "O corpo volta ao repouso")
	check(_curve(120, "head", 1.4).x > 1.5 * fast.x, "Golpe forte joga mais a cabeça")
	var body := HitReaction.new()
	for n in 12:
		body.head_hit(1.79, Vector2(1.2, 1.0), "f", n)
		body.leg_hit(1.79, "f", n)
		for i in 4:
			body.tick(1.0 / 60.0, false, false)
			for k: String in body._pos:
				var spec: Array = HitReaction.CHANNELS[k]
				check(body._pos[k] >= float(spec[2]) - 0.001 and body._pos[k] <= float(spec[3]) + 0.001, "Limite de " + k)


func _stage(world: GameWorld) -> FightStage2D:
	var a := FighterGenerator.make(world, "M77", 74, 28, false, "BRA")
	var b := FighterGenerator.make(world, "M77", 74, 28, false, "USA")
	a.base = "boxe"
	b.base = "kickboxing"
	var stage := FightStage2D.new()
	stage.setup(world, a, b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	for i in 25:
		stage._process(1.0 / 60.0)
	return stage


func _strike(k: String, z: String, dmg: float) -> Dictionary:
	return {"r": 1, "t": 12.3, "type": "golpe", "side": 0, "pos": "solto", "g": "", "top": -1, "cage": false,
		"dist": 1, "k": k, "z": z, "hit": true, "dmg": dmg, "quality": 0.9}


## O quadril desce para dar o soco, mas não senta no calcanhar com os pés parados.
func _punch_base(world: GameWorld) -> void:
	for k: String in ["jab", "direto", "gancho", "uppercut", "cruzado", "overhand"]:
		var stage := _stage(world)
		var r: Rig2D = stage.rigs[0]
		var tall := -Vector2(r.joints(0, 0, 1).hip).y
		stage.add_beat(_strike(k, "head", 0.6))
		var low := tall
		for i in 50:
			stage._process(1.0 / 60.0)
			low = minf(low, -Vector2(r.joints(0, 0, 1).hip).y)
		check(tall - low < 0.92, "Base afundou no %s: %.2f U" % [k, tall - low])
		stage.free()


func _marks(world: GameWorld) -> void:
	for c: Array in [["direto_corpo", "body", [0]], ["chute_baixo", "leg", [1, 2]]]:
		var stage := _stage(world)
		stage.add_beat(_strike(c[0], c[1], 0.8))
		for i in 60:
			stage._process(1.0 / 60.0)
		var wear: Rig2D.BodyWear = (stage.rigs[1] as Rig2D).wear
		check(wear.welts.size() == 1 and int(wear.welts[0].x) in c[2], "Marca no lugar do golpe " + String(c[0]))
		check((stage.rigs[0] as Rig2D).wear.welts.is_empty(), "Quem bateu sem marca")
		var saved := wear.snapshot()
		wear.clear()
		wear.restore(saved)
		check(wear.welts.size() == 1, "Marca preservada no replay")
		stage.free()
	var wear := Rig2D.BodyWear.new()
	for i in 600:
		wear.tick(0.1, 0.6, false)
	check(wear.blood.x > 0.9 and wear.blood.y > 0.6 and wear.blood.z > 0.3, "Sangue desce do pescoço ao calção")
	var cloth := wear.blood.z
	for i in 100:
		wear.tick(0.1, 0.6, true)
	check(wear.blood.x < 0.1 and is_equal_approx(wear.blood.z, cloth), "O córner limpa a pele e não o calção")


## A queda sai do corpo como o golpe deixou, sem voltar à guarda no meio.
func _continuity(world: GameWorld) -> void:
	for c: Array in [["direto", "head", "fim", "costas"], ["gancho_figado", "body", "kd", ""], ["chute_baixo", "leg", "kd", ""]]:
		var stage := _stage(world)
		var beat := _strike(c[0], c[1], 1.6)
		stage.add_beat(beat)
		var end := {"type": c[2], "z": "legs" if c[1] == "leg" else c[1], "next_guard": ""}
		if c[2] == "fim":
			end.merge({"m": "KO", "ko": c[3]})
		stage.add_beat(beat.merged(end, true))
		var r: Rig2D = stage.rigs[1]
		var before := Vector2.ZERO
		var worst := 0.0
		var seen := false
		for i in 60:
			stage._process(1.0 / 60.0)
			var j := r.joints(0, 0, 1)
			var chest := Vector2(j.neck) - Vector2(j.hip)
			if stage._act.get("type") == c[2] and not seen:
				seen = true
				worst = rad_to_deg(absf(chest.angle_to(before)))
			before = chest
		check(seen and worst < 16.0, "Salto do tronco no início da queda, %s: %.0f graus" % [c[0], worst])
		stage.free()


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 11
	_oscillators()
	_punch_base(world)
	_marks(world)
	_continuity(world)
	print("Reação ao golpe, base e marcas, falhas ", failures)
	quit(1 if failures > 0 else 0)
