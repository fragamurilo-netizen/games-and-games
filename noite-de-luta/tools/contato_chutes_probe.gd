extends SceneTree
## A dobra e a direção do pé são medidas na malha vestida e no palco lateral.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Body := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Flat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Shell := preload("res://tools/corpos.gd")
const KICKS := ["chute_alto","chute_corpo","chute_baixo","chute_panturrilha","chute_lateral","chute_frontal","chute_frontal_rosto","chute_obliquo","chute_giratorio","chute_machado","chute_chicote","chute_baixo:check","chute_corpo:block","chute_alto:lean"]
var failures := 0

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	_series("M77",0,60)
	if not "--quick" in OS.get_cmdline_user_args():
		_series("F57",1,30)
	print("Percurso dos chutes · falhas ",failures)
	quit(int(failures>0))


func _check(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)


func _series(div: String, i: int, hz: int) -> void:
	var dt := 1./hz
	var w := GameWorld.new()
	w.rng.seed = 433+i
	var a := FighterGenerator.make(w,div,79.,27,false,"BRA")
	var b := FighterGenerator.make(w,div,80.,28,false,"USA")
	a.southpaw = false
	b.southpaw = true
	var st := FightStage2D.new()
	st.setup(w,a,b)
	st.intro = false
	st.size = Vector2(720,480)
	st.time_scale = 1.
	var arena := FightView3D.new()
	arena.setup(st)
	arena.size = st.size
	root.add_child(arena)
	st.set_process(false)
	arena.set_process(false)
	var skins := [Shell.new(arena._figs[0].body,a.height_cm),Shell.new(arena._figs[1].body,b.height_cm)]
	var r: Rig2D = st.rigs[i]
	var foe: Rig2D = st.rigs[1-i]
	for name: String in KICKS:
		var k := name.get_slice(":",0)
		var defense := name.get_slice(":",1) if ":" in name else ""
		var zone: String = FightEngine.STRIKES[k].zone
		for n in roundi(.6*hz):
			st._process(dt)
			arena._process(dt)
		st.add_beat({"r":1,"t":11.+KICKS.find(name),"side":i,"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,"dist":1,"k":k,"z":zone,"hit":defense.is_empty(),"def":defense,"quality":.83,"dmg":.35})
		var last := Vector3.ZERO
		var jerk := 0.
		var t := 0.
		var torso := INF
		var skin := INF
		var worst := 0.
		var mark := ""
		var where := ""
		var fixed := -1
		var label := div+" "+name
		var strikes := 0
		for tick in 3*hz:
			st._process(dt)
			arena._process(dt)
			var cue := st.motion_cue()
			if cue.get("type") != "golpe":
				if st.idle():
					break
				continue
			# O palco inverte os rótulos na meia-volta. Acompanhar o
			# mesmo osso do começo ao fim, inclusive ao repor a base.
			var side := r.lead() if String(cue.code).begins_with("L") else r.rear()
			var s := 0 if (side=="n") == (r.dir>0.) else 1
			if fixed < 0:
				fixed = s
			s = fixed
			var me := Body.points(arena._figs[i])
			var hip := me[J.HP+s]
			var knee := me[J.KN+s]
			var ankle := me[J.AN+s]
			var toe := me[J.TO+s]
			var thigh := hip.direction_to(knee)
			var shin := knee.direction_to(ankle)
			var axis := ankle.direction_to(toe)
			var p := float(cue.p) - float(cue.at)
			var tip := toe-hip
			_check(tip.is_finite() and not axis.is_zero_approx(), label+" · pé inválido")
			if not last.is_zero_approx() and jerk < last.distance_to(tip):
				jerk = last.distance_to(tip)
				t = p
			last = tip
			var drawing := Flat.pose(r,foe,Vector3(0,0,32),i,cue,st._time)
			var other := Flat.pose(foe,r,Vector3(0,0,32),1-i,cue,st._time)
			Flat.contact(st.rigs,[drawing,other] if i==0 else [other,drawing],cue)
			var kn: Vector2 = drawing[side+"l_kn"]
			var an: Vector2 = drawing[side+"l_an"]
			var end: Vector2 = drawing[side+"l_toe"]
			var flat_angle := absf(rad_to_deg(kn.direction_to(an).angle_to(an.direction_to(end))))
			if "--detail" in OS.get_cmdline_user_args():
				print("%s %.3f  %.1f %.1f %.1f  %s %s %s" % [name,p,rad_to_deg(thigh.angle_to(shin)),rad_to_deg(shin.angle_to(axis)),flat_angle,knee.snappedf(.01),ankle.snappedf(.01),toe.snappedf(.01)])
			if absf(p) < .036:
				for h in 2:
					skins[h].pose(arena._figs[h].root.transform)
				if k == "chute_giratorio":
					torso = minf(torso,skins[i].gap(skins[1-i],["pe"],["peito","ventre"]))
				skin = minf(skin,skins[i].gap(skins[1-i],["canela","pe"]))
				for h in 2:
					for hit: Array in skins[h].into(skins[1-h]):
						if hit[0] > worst:
							worst = hit[0]
							where = "%s>%s %.3f" % [hit[1],hit[2],p]
			if is_zero_approx(p):
				strikes += 1
				_check(cue.hit == defense.is_empty() and cue.defense == defense,label+" · resultado inesperado")
				var foot := rad_to_deg(shin.angle_to(axis))
				var sole := k in ["chute_frontal","chute_frontal_rosto","chute_obliquo","chute_lateral","chute_machado","chute_giratorio"]
				if sole:
					_check(flat_angle > 65. and flat_angle < 108. and foot > 35. and foot < 123.,label+" · sola fora do eixo")
				else:
					_check(flat_angle > 14. and flat_angle < 45. and foot > 10. and foot < 71.,label+" · peito do pé fora do eixo")
				if k == "chute_giratorio":
					_check(rad_to_deg(thigh.angle_to(shin)) < 40. and axis.y < -.5,label+" · faltou estender o calcanhar")
				_check(rad_to_deg(thigh.angle_to(shin)) > 4.,label+" · joelho travado")
				mark = "dobra %.1f° 3D %.1f° 2D %.1f°" % [rad_to_deg(thigh.angle_to(shin)),rad_to_deg(shin.angle_to(axis)),flat_angle]
		_check(strikes == 1,label+" · quadro de contato ausente ou repetido")
		if defense == "lean":
			_check(skin > 1.,label+" · o pé acertou apesar da esquiva")
		else:
			_check(skin < 4.,label+" · longe da superfície")
		_check(worst < 5.,label+" · penetração "+where)
		if k == "chute_giratorio":
			print("Pé até o tronco %.1f cm" % torso)
			_check(torso < 4.,label+" · calcanhar fora do tronco")
			_check(jerk/r.height_k < 100.*dt,label+" · salto da perna na meia-volta")
		print("%s %s · %s · pele %.1f cm · dentro %.1f cm %s · passada %.2f U no t %.2f" % [div,name,mark,skin,worst,where,jerk/r.height_k,t])
	arena.free()
