extends Node
## godot --headless --script res://tools/design_shots.gd -- --runner=mat_motion_2d_runner
## Compara a silhueta em pixels antes e depois da passagem final do MMA.
const Motion := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Previous := preload("res://scripts/ui/fight2d/combat_motion.gd")
var out_dir := "user://mat_test"
var contacts := 0
var old_sum := 0.0
var new_sum := 0.0
var old_far := 0
var new_far := 0
var feet := 0
var old_floor := 0.0
var new_floor := 0.0
var fails := 0
var checks := 0


func check(valid: bool, reason: String) -> void:
	checks += 1
	if not valid:
		fails += 1
		if fails <= 5:
			push_error(reason)


func _ready() -> void:
	AppSettings.reduce_motion = false
	for hz: int in [30,60,120]:
		_exchange(hz, false)
		_exchange(hz, true)
	_posture()
	_landing()
	check(contacts >= 48 and new_sum < old_sum and new_far <= old_far, "Precisão de impacto")
	check(feet >= 80 and new_floor <= old_floor + 0.00001, "Precisão do apoio")
	print("mat_motion_2d contacts=%d mean_error=%.5f -> %.5f over_0.15=%d -> %d feet=%d floor_error=%.6f -> %.6f checks=%d failures=%d" % [
		contacts, old_sum / maxi(1,contacts), new_sum / maxi(1,contacts), old_far, new_far,
		feet, old_floor / maxi(1,feet), new_floor / maxi(1,feet), checks, fails])
	get_tree().quit(1 if fails else 0)


func _posture() -> void:
	var rig := Rig2D.new()
	var other := Rig2D.new()
	other.px = 6.5
	var cue := {"type":"", "side":-1, "p":0.0, "at":0.0, "pos":"solto", "zone":"head"}
	var high := Vector2.ZERO
	for style: String in ["thai","wrestler","tkd","dutch"]:
		rig.guard = style
		rig.pose = rig.stance()
		rig.winded = 0.0
		var lens := Vector3(0,0,1)
		var a := Motion.pose(rig, other, lens, 0, cue, 0.12)
		var b := Motion.pose(rig, other, lens, 0, cue, 0.12)
		check(a == b, "Pausa avança o relógio do gesto")
		rig.winded = 1.0
		var tired := Motion.pose(rig, other, lens, 0, cue, 0.12)
		check(tired.na_wr.y > a.na_wr.y, "Cansaço não abaixou a mão: " + style)
		var hand: Vector2 = a.na_wr - a.head
		if style == "thai":
			high = hand
		elif style == "wrestler":
			check(hand.y > high.y + 0.15, "Guarda tailandesa versus agarrada")


func _landing() -> void:
	var rig := Rig2D.new()
	rig.pose = rig.stance()
	for k: String in Motion.FLIGHT:
		var phase: Vector3 = Motion.FLIGHT[k]
		for n in 61:
			var cue := {"k":k, "p":n/60.0, "at":FightStage2D._contact_time(k)}
			var j := rig.joints(0,0,1)
			var before := Vector2(j.hip).distance_to(j.head)
			var compression := Motion._flight(rig,j,cue)
			check(compression >= 0.0 and compression <= 0.21, "Compressão na aterrissagem")
			check(is_equal_approx(before,Vector2(j.hip).distance_to(j.head)), "O salto deformou o tronco")
			if float(cue.p) < phase.y:
				check(is_zero_approx(compression), "Compressão antes de tocar o solo")
			if absf(float(cue.p)-float(cue.at)) < 0.025:
				check(Vector2(j.hip).is_equal_approx(rig.joints(0,0,1).hip), "Ponto de impacto do salto")


func _exchange(hz: int, female: bool) -> void:
	var w := GameWorld.new()
	w.rng.seed = 786
	var div := "F57" if female else "M77"
	var f := FighterGenerator.make(w, div, 72, 0, false, "BRA")
	var g := FighterGenerator.make(w, div, 68, 0, false, "USA")
	f.base = "muay_thai" if female else "karate"
	g.base = "wrestling" if female else "kickboxing"
	var stage := FightStage2D.new()
	stage.setup(w,f,g)
	stage.size = Vector2(840,540)
	add_child(stage)
	stage.set_process(false)
	var dt := 1.0 / hz
	for i in hz:
		stage._process(dt)
	var rng := w.rng.state
	var keys := ["jab", "direto", "jab_encontro", "gancho", "uppercut", "cruzado_corpo", "overhand", "jab_plexo", "gancho_pa", "direto_passo"]
	for i in keys.size():
		var k: String = keys[i]
		var zone := "body" if k in ["cruzado_corpo","jab_plexo","gancho_pa"] else "head"
		stage.add_beat({"r":1,"t":12.3,"type":"golpe","side":i%2,"pos":"solto","g":"","top":-1,
			"cage":false,"dist":1,"k":k,"z":zone,"hit":true,"dmg":0.41,"quality":0.73})
		var sampled := false
		for frame in hz*2:
			stage._process(dt)
			var cue := stage.motion_cue()
			if cue.get("type") == "golpe" and not sampled and cue.p >= cue.at:
				_measure(stage, cue)
				sampled = true
			if stage.idle():
				break
		for frame in hz/5:
			stage._process(dt)
	check(w.rng.state == rng, "O desenho consumiu aleatoriedade do mundo")
	if not female and hz == 60:
		var a := stage._frame(dt)
		var b := stage._frame(dt)
		b.pose_clock_2d += 0.08
		stage._apply_frame(a,b,0.5,true)
		check(is_equal_approx(stage._pose_clock_2d,a.pose_clock_2d + 0.04), "Compasso da reprise")
		stage.spatial_view = true
		check(not stage._frame(dt).has("pose_clock_2d"), "O relógio lateral vazou para 3D")
	stage.free()


func _measure(s: FightStage2D, cue: Dictionary) -> void:
	s._frame_setup()
	var drawings := []
	var previous := []
	var camera := Vector3(s._cam, s._lens_height, s._lens_distance)
	for i in 2:
		var r: Rig2D = s.rigs[i]
		var lens := s._project_athlete(r, s._origin_x())
		var snapshot := [r.pose.duplicate(), r.feet.duplicate(), r.hand_near, r.hand_far]
		var before := Previous.new().planar(r,lens,i,cue)
		var after := Motion.pose(r,s.rigs[1-i],lens,i,cue,s._time)
		r.project_lateral(before,lens,camera)
		r.project_lateral(after,lens,camera)
		check(snapshot == [r.pose,r.feet,r.hand_near,r.hand_far],"O render alterou as poses")
		var u := float(after.U)
		for ld: String in ["nl","fl"]:
			if r._free_w[ld] > 0.02 or r.feet_up[ld] + r.feet_tap[ld] > 0.01:
				continue
			var floor_y := float(before.get(ld + "_gy", lens.y))
			var h := absf(floor_y - maxf(before[ld + "_an"].y,before[ld + "_toe"].y)) / u
			if h < 0.21:
				feet += 1
				old_floor += h
				new_floor += absf(floor_y - maxf(after[ld + "_an"].y,after[ld + "_toe"].y)) / u
		previous.append(before)
		drawings.append(after)
	var failed := cue.duplicate()
	failed.hit = false
	var snapshot := drawings.duplicate(true)
	Motion.contact(s.rigs,drawings,failed)
	check(drawings == snapshot,"Um golpe perdido foi guiado ao alvo")
	Motion.contact(s.rigs,drawings,cue)
	var a := _error(s, previous, cue)
	var b := _error(s, drawings, cue)
	contacts += 1
	old_sum += a
	new_sum += b
	old_far += int(a > 0.15)
	new_far += int(b > 0.15)
	check(is_finite(b),"Impacto indefinido")


func _error(s: FightStage2D, pair: Array, cue: Dictionary) -> float:
	var i := int(cue.side)
	var r: Rig2D = s.rigs[i]
	var arm := (r.lead() if String(cue.code).begins_with("L") else r.rear()) + "a"
	var tip := FightStage2D._knuckles(r, pair[i], arm)
	var other: Dictionary = pair[1-i]
	var target := FightStage2D._impact_center(s.rigs[1-i], other, cue.zone)
	var radius := 0.422 if cue.zone == "head" else 0.536
	return absf(tip.distance_to(target)/float(other.U)-radius)
