extends "res://tools/athlete_action_sheet.gd"
## godot --headless -s res://tools/body_reception_probe.gd -- [2d]
## Mede o primeiro 0,3 s após cada contato em U, unidade de cabeça do
## defensor. O deslocamento relativo à bacia exclui a passada na lona.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const STRIKES := ["direto_corpo","chute_corpo","gancho_figado"]
var _flat := false


func _advance_pair() -> void:
	_stage._process(DT)
	if not _flat:
		_view._process(DT)


func _measure(side: int, strike: String) -> void:
	for tick in 54:
		_advance_pair()
	var event := {"type":"golpe","r":1,"t":_stage._time,"side":side,"pos":"solto","dist":1,
		"top":-1,"g":"","cage":false,"z":"body","hit":true,"k":strike,"dmg":0.6,"quality":0.88,
		"impulse":0.86,"recoil":0.45,"imbalance":0.68,"winded":[0.21,0.39],"sting":[0.16,0.27]}
	_stage.add_beat(event)
	var peak := 0.0
	var gap := INF
	var d := 1 - side
	var origin := Vector3.ZERO
	var at := -1
	var count := 0
	for tick in 150:
		_advance_pair()
		var cue := _stage.motion_cue()
		if at < 0:
			if cue.get("type","") != "golpe" or not is_equal_approx(float(cue.p),float(cue.at)):
				continue
			at = tick
		var head: Vector3
		var hip: Vector3
		var rival: Vector3
		var u: float
		if _flat:
			var aim := Mat.pose(_stage.rigs[d],_stage.rigs[side],Vector3.BACK,d,cue,_stage._time)
			var other := Mat.pose(_stage.rigs[side],_stage.rigs[d],Vector3.BACK,side,cue,_stage._time)
			Mat.contact(_stage.rigs,[other,aim] if d==1 else [aim,other],cue)
			head = Vector3(aim.head.x,-aim.head.y,0)
			hip = Vector3(aim.hip.x,-aim.hip.y,0)
			rival = Vector3(other.head.x,-other.head.y,0)
			u = aim.U
		else:
			head = _view._figs[d].frame_head
			hip = _view._figs[d].frame_hip
			rival = _view._figs[side].frame_head
			u = _view._figs[d].joints.U
		var rel := (head-hip)/u
		if tick == at:
			origin = rel
		peak = maxf(peak,rel.distance_to(origin))
		gap = minf(gap,head.distance_to(rival)/u)
		count += 1
		if tick-at >= 18:
			break
	print(strike," · lado ",side," · excursão ",snappedf(peak,0.001)," U · distância entre cabeças ",snappedf(gap,0.001)," U")
	# Sinalizar tanto uma cabeça imóvel quanto uma flexão que passa de
	# duas cabeças e as aproxima além dos raios nominais desta dupla.
	if count != 19 or not is_finite(peak) or not is_finite(gap) or peak < 0.25 or peak > 2.0 or gap < 0.84:
		_errors += 1


func _run() -> void:
	_flat = "2d" in OS.get_cmdline_user_args()
	var w := GameWorld.new()
	w.rng.seed = 5
	seed(w.rng.seed)
	AppSettings.fight_quality = 1
	AppSettings.sound = false
	var a := FighterGenerator.make(w,"M77",74.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",74.0,29,false,"USA")
	a.base = "muay_thai"
	b.base = "boxe"
	_stage.setup(w,a,b)
	_stage.archive_clip = true
	_stage.intro = false
	_stage.time_scale = 1.0
	_stage.size = Vector2(720,480)
	if _flat:
		root.add_child(_stage)
		_view._venue.free()
		_view.free()
	else:
		_view.setup(_stage)
		_view.size = _stage.size
		root.add_child(_view)
		_view.set_process(false)
	_stage.set_process(false)
	await process_frame
	var rng := w.rng.state
	for side in 2:
		for strike: String in STRIKES:
			_measure(side,strike)
	if w.rng.state != rng:
		_errors += 1
	print("Recepção de golpes no tronco · ", "2D" if _flat else "3D", " · falhas ",_errors)
	quit(int(_errors!=0))
