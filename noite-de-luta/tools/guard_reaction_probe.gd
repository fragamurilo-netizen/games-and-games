extends SceneTree
## godot --headless --script res://tools/guard_reaction_probe.gd
## Cobertura entre golpes, retorno do soco e impulso nas duas vistas.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const Gesture := preload("res://scripts/ui/fight2d/stance_actions_2d.gd")
const Inertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
const Reaction := preload("res://scripts/ui/fight2d/hit_reaction.gd")
var errors := 0
var checks := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		if errors < 10:
			push_error(label)


func _cue(zone: String = "head") -> Dictionary:
	return {"type":"golpe", "side":0, "pos":"solto", "k":"direto", "code":"Ra", "zone":zone,
		"at":0.4, "seconds":0.5, "p":0.0, "hit":true, "defense":"", "quality":0.87, "impulse":0.74}


func _forces(hz: int, rigs: Array) -> Vector4:
	var live := Inertia.new()
	var cue := _cue()
	var dt := 1.0/hz
	var planar := Reaction.new()
	planar.head_hit(0.77, Vector2(0.81, 0.21), "n", 10)
	var pose := {}
	for tick in hz/10:
		planar.tick(dt, false, false)
	planar.apply(pose)
	for tick in range(1, hz*3/10 + 1):
		cue.p = tick*dt/cue.seconds
		live.step(rigs, cue, dt, false)
		if tick <= hz/5:
			_check(live.head[1].is_zero_approx(), "Nuca deslocada antes do contato")
	_check(live.head[1].length() > 0.1 and live.trunk[1].length() > 0.025, "Sem impulso")
	return Vector4(live.head[1].length(), live.trunk[1].length(), live.drift[1], pose.na_e)


func _wave(rigs: Array) -> void:
	for zone in ["head", "body", "leg"]:
		var cue := _cue(zone)
		var inertia := Inertia.new()
		inertia.strike(rigs, cue)
		inertia.step(rigs, {}, 0.012, false)
		_check((inertia.head[1].length() > 0.001) == (zone == "head"), "Ordem da cabeça")
		_check((inertia.trunk[1].length() > 0.001) == (zone == "body"), "Ordem das costelas")
		_check((absf(inertia.drift[1]) > 0.001) == (zone == "leg"), "Ordem do apoio")
		inertia.clear()
		inertia.step(rigs, {}, 0.2, false)
		_check(inertia.head[1].is_zero_approx() and inertia.trunk[1].is_zero_approx() and
			is_zero_approx(inertia.drift[1]), "Corte de cena conserva impulso atrasado")
	var ref := _forces(120, rigs)
	for hz in [30, 60, 90]:
		var result := _forces(hz, rigs)
		_check(result.distance_to(ref) < 0.00012, "Fase varia com os quadros")
		print(hz, " Hz · cabeça, tronco, desvio e cotovelo em 100 ms ", result)


func _protect(r: Rig2D) -> void:
	var fresh := Motion.read_start(Vector4(0.69,0,0,0.88), 0.21, 0.4, 0.5)
	var tired := Motion.read_start(Vector4(0.69,0,0,0.18), 0.21, 0.4, 0.5)
	_check(fresh.x > tired.x + 0.18, "O desgaste precisa atrasar a cobertura")
	var cue := _cue()
	cue.p = 0.25
	cue.watch = Vector4(0.65, 0.03, 0, 0.87)
	var first := Motion.new()
	first.sample(r, r.joints(0,0,1), 1, cue)
	cue.zone = "body"
	cue.hit = false
	cue.defense = "slip"
	var second := Motion.new()
	second.sample(r, r.joints(0,0,1), 1, cue)
	_check(first.anticipate == second.anticipate and first.anticipate.x > 0.2, "Leitura adivinha o resultado")
	cue.p = cue.at
	var contact := Motion.new()
	contact.sample(r, r.joints(0,0,1), 1, cue)
	_check(contact.anticipate.is_zero_approx(), "Antecipação invadiu o instante de contato")
	var cover := Gesture.new()
	r.swelling = 0.74
	cover._spare(r, 0.0, 1.0, 0.0, 1.0)
	_check(cover.rear.y < -0.2 and cover.shell > 0.15, "Sem guarda do olho inchado")
	r.swelling = 0.0
	r.sting = 0.79
	var leg := Gesture.new()
	leg._spare(r, 0.0, 1.0, 0.0, 1.0)
	_check(leg.transfer < -0.25 and leg.shift.x < -0.08, "Sem alívio da perna tocada")
	r.sting = 0.0
	r.winded = 0.85
	var ribs := Gesture.new()
	ribs._spare(r, 1.0, 1.0, 0.0, 1.0)
	_check(ribs.front.y > 0.2 and ribs.tilt > 0.04, "Sem proteção das costelas")
	r.winded = 0.0
	var hit := _return_at(r, true)
	var miss := _return_at(r, false)
	_check(hit > 0.0 and miss > hit + 0.019, "Soco no vazio volta tão cedo quanto o contido")
	print("Recomposição após contato em %.1f ms · após erro em %.1f ms" % [hit*1000, miss*1000])


## Instante em que o corpo já percorreu metade da volta para a base.
func _return_at(r: Rig2D, landed: bool) -> float:
	var cue := _cue()
	cue.hit = landed
	for k in 101:
		cue.p = k/100.0
		var pose := Motion.new()
		pose.sample(r, r.joints(0,0,1), 0, cue)
		if pose.gather >= 0.5:
			return (cue.p - cue.at)*cue.seconds
	return -1.0


func _chain(w: GameWorld, spatial: bool, speed: int) -> void:
	var stage := FightStage2D.new()
	stage.setup(w, FighterGenerator.make(w,"M77",73,0,false,"BRA"), FighterGenerator.make(w,"M77",71,0,false,"USA"))
	stage.intro = false
	stage.spatial_view = spatial
	stage.time_scale = 1.0
	var state := w.rng.state
	for n in 3:
		stage.add_beat({"type":"golpe", "side":0, "pos":"solto", "r":1, "t":10.0+n*0.4, "g":"", "top":-1,
			"cage":false, "dist":1, "k":["jab","direto","cruzado"][n], "z":"head", "hit":true,
			"quality":0.88, "dmg":0.3, "ci":n})
	var frame := {}
	var peak := 0.0
	var dt := 1.0/speed
	for tick in speed*4:
		stage._process(dt)
		var cue := stage.motion_cue()
		if cue.get("k") == "cruzado" and cue.p < cue.at:
			peak = maxf(peak, stage._response._pattern[1].x)
			frame = stage._frame(dt)
		if stage.idle():
			break
	_check(peak > 0.3 and not frame.is_empty(), "O segundo acerto da série não ensinou a proteger a cabeça")
	_check(stage._stat[0].g == 3 and state == w.rng.state, "Leitura mudou a luta")
	if not frame.is_empty():
		var memory: Vector4 = frame.motion.watch
		_check(memory.x > 0.35 and memory.y == 0.0 and memory.z == 0.0, "Alvo errado")
		stage._apply_frame(frame, {}, 0.0, true)
		_check(stage._motion_replay.watch == memory, "Reprise espelhada mudou a previsão")
	stage.free()


func _initialize() -> void:
	var rigs := [Rig2D.new(), Rig2D.new()]
	for r: Rig2D in rigs:
		r.pose = r.stance()
	_wave(rigs)
	_protect(rigs[1])
	var w := GameWorld.new()
	w.rng.seed = 11
	for spatial in [false, true]:
		for hz in [30,60,120]:
			_chain(w, spatial, hz)
	print("Preparação, guarda e propagação do contato · %d verificações · %d falhas" % [checks, errors])
	quit(1 if errors else 0)
