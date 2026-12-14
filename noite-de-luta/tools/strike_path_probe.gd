extends SceneTree
## A ponta da luva também precisa passar fora do rosto ENTRE quadros.
## Mede o segmento em relação à cabeça em movimento, na escala de quem esquiva.

const PUNCHES := ["direto", "jab", "gancho", "uppercut", "overhand",
	"jab_angulo", "cruzado_saida", "direto_alto", "gancho_tras", "jab_passo"]

var failures := 0
var samples := 0
var closest := INF


func _trial(world: GameWorld, a: Fighter, b: Fighter, side: int, hz: int, k: String, defense: String) -> void:
	var stage := FightStage2D.new()
	world.rng.seed = 812
	stage.setup(world, a, b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	var dt := 1.0 / hz
	for i in roundi(hz * 0.42):
		stage._process(dt)
	stage.add_beat({"r": 1, "t": 12.3, "type": "golpe", "side": side, "pos": "solto",
		"g": "", "top": -1, "cage": false, "dist": 1, "k": k, "z": "head",
		"hit": false, "def": defense, "dmg": 0.0})
	var prev := Vector2.INF
	var min_gap := INF
	var at := FightStage2D._contact_time(k)
	var crossed := false
	for i in hz * 2:
		stage._process(dt)
		if stage._act.is_empty():
			break
		var phase := float(stage._act.p) - at
		if phase > 0.45:
			break
		if phase < -0.20:
			continue
		if is_zero_approx(phase):
			crossed = true
		var jd := SubScenes.joints_of(stage.rigs[1 - side])
		var off := (stage._strike_tip(side, k) - Vector2(jd.head)) / float(jd.U)
		var tip := off / Vector2(0.46, 0.50)
		if prev.is_finite():
			var near := Geometry2D.get_closest_point_to_segment(Vector2.ZERO, prev, tip)
			min_gap = minf(min_gap, near.length())
			samples += 1
		prev = tip
	closest = minf(closest, min_gap)
	if not crossed or not is_finite(min_gap) or min_gap < 1.0 or stage._impact_momentum[1 - side] > 0.001:
		failures += 1
		printerr("%s %s · lado %d · %d Hz · distância %.4f · passou pelo marco %s" % [
			k, defense, side, hz, min_gap, crossed])
	stage.free()


func _initialize() -> void:
	for category in ["M77", "F57"]:
		var world := GameWorld.new()
		world.rng.seed = 11
		var a := FighterGenerator.make(world, category, 74, 28, false, "BRA")
		var b := FighterGenerator.make(world, category, 74, 28, false, "USA")
		a.base = "boxe"
		b.base = "kickboxing"
		for hz in [30, 60]:
			for side in 2:
				for k in PUNCHES:
					for defense in ["slip", "back"]:
						_trial(world, a, b, side, hz, k, defense)
	print("Esquiva · segmentos %d · menor distância %.4f raios · falhas %d" % [samples, closest, failures])
	quit(int(failures > 0))
