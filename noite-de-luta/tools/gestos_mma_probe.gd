extends SceneTree
## Cada técnica tem de chegar ao palco, sair da guarda com um desenho
## próprio, encontrar o alvo no instante do golpe e sobreviver à reprise.
const Forms := preload("res://scripts/ui/fight2d/strike_variation.gd")
const Body := preload("res://scripts/ui/fight2d/steady_3d.gd")
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Corpos := preload("res://tools/corpos.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, info: String) -> void:
	if not ok:
		failures += 1
		push_error(info)


func _run() -> void:
	AppSettings.fight_quality = 1
	AppSettings.reduce_motion = false
	_series("M77",0,60)
	_series("F57",1,30)
	print("Gestos de MMA · falhas %d" % failures)
	quit(int(failures>0))


func _series(div: String, side: int, hz: int) -> void:
	var dt := 1./hz
	var w := GameWorld.new()
	w.rng.seed = 41+side
	var a := FighterGenerator.make(w,div,74.,27,false,"BRA")
	var b := FighterGenerator.make(w,div,74.,28,false,"USA")
	a.southpaw = false
	b.southpaw = true
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	stage.intro = false
	stage.size = Vector2(720,480)
	stage.time_scale = 1.
	var flat := FightStage2D.new()
	flat.setup(w,a,b)
	flat.intro = false
	flat.size = stage.size
	flat.time_scale = 1.
	root.add_child(flat)
	flat.set_process(false)
	var arena := FightView3D.new()
	arena.setup(stage)
	arena.size = stage.size
	root.add_child(arena)
	stage.set_process(false)
	arena.set_process(false)
	var skins := [Corpos.new(arena._figs[0].body,a.height_cm),Corpos.new(arena._figs[1].body,b.height_cm)]
	var clips := []
	var windups := []
	var rival := 1-side
	var r: Rig2D = stage.rigs[side]
	var other: Rig2D = stage.rigs[rival]
	for name: String in Forms.LOAD:
		var k: String = FightEngine.Pilot.Striking.family(name)
		var leg := name.begins_with("chute")
		var low := name == "chute_travao"
		var zone := "legs" if low else "head"
		var reach := 1.84 if k == "uppercut" else (1.1 if leg else 1.38)
		var state := {"side":side,"range":reach,"dist":roundi(reach),"pos":"solto","guard":"","space":0.,"lane":0.,"angle":0.,"move":"","mover":side,"cage":false,"stance":side,"stances":[0,1]}
		stage.set_direct_state(state)
		flat.set_direct_state(state)
		for tick in hz:
			flat._process(dt)
			stage._process(dt)
			arena._process(dt)
		var original := stage._strike_keys(k,r,zone,r.dir)
		var custom := stage._strike_keys(k,r,zone,r.dir,name)
		_check(original != custom and original == stage._strike_keys(k,r,zone,r.dir),name+" misturou a cache das poses")
		var event := {"r":1,"t":11.+clips.size(),"side":side,"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,"space":0.,"lane":0.,"angle":0.,"mover":side,
			"dist":roundi(reach),"k":k,"z":zone,"tecnica":name,"direct":true,"hit":true,"cadence":roundi(FightEngine.Pilot.Striking.SPECIAL[name].tempo*100),"def":"","quality":.83,"dmg":.35}
		flat.add_beat(event.duplicate())
		stage.add_beat(event)
		var label := "%s %s %d Hz" % [div,name,hz]
		var gap := INF
		var planar := INF
		var skin := INF
		var worst := 0.
		var marks := 0
		var lifted := false
		for tick in hz*2:
			flat._process(dt)
			stage._process(dt)
			arena._process(dt)
			var drawing := flat.motion_cue()
			if drawing.get("type") == "golpe" and is_equal_approx(drawing.p,drawing.at):
				planar = _flat_gap(flat,drawing,leg,low)
			var cue := stage.motion_cue()
			if cue.get("type") != "golpe":
				if stage.idle():
					break
				continue
			_check(cue.get("tecnica")==name,label+" sem gesto")
			var active := r.lead() if String(cue.code).begins_with("L") else r.rear()
			var n := 0 if (active=="n") == (r.dir>0.) else 1
			var f := 0 if (other.lead()=="n") == (other.dir>0.) else 1
			var mine := Body.points(arena._figs[side])
			var foe := Body.points(arena._figs[rival])
			var tip := mine[J.AN+n] if leg else mine[J.WR+n]
			_check(tip.is_finite(),label+" junta não finita")
			if not lifted and cue.p >= cue.at*.45 and cue.p < cue.at*.72:
				lifted = true
				windups.append([stage._frame(dt),name,tip,(J.AN if leg else J.WR)+n])
			var target := foe[J.KN+f].lerp(foe[J.HP+f],.34) if low else foe[J.HEAD]
			var hit := tip + mine[J.EL+n].direction_to(tip)*.44*r.height_k
			if leg:
				hit = tip if low else Geometry3D.get_closest_point_to_segment(target,mine[J.KN+n],mine[J.TO+n])
			var dist := target.distance_to(hit)/other.height_k
			if "--detail" in OS.get_cmdline_user_args():
				print(name," ",cue.p," ",dist," ",tip," ",target," hip ",mine[J.HP+n]," stance ",r.px," ",other.px," gap ",stage._eng_gap," hipfoe ",foe[J.HP+f])
			if absf(float(cue.p)-float(cue.at)) < .04:
				gap = minf(gap,dist)
				for i in 2:
					skins[i].pose(arena._figs[i].root.transform)
				skin = minf(skin,skins[side].gap(skins[rival],["canela","pe"] if leg else ["mao"]))
				for j in 2:
					for h: Array in skins[j].into(skins[1-j]):
						worst = maxf(worst,h[0])
			if not is_equal_approx(cue.p,cue.at):
				continue
			marks += 1
			clips.append([stage._frame(dt),name,tip,(J.AN if leg else J.WR)+n])
		print("%s · alvo 3D %.3f U · 2D %.3f U · pele %.2f cm · sobreposição %.2f cm" % [label,gap,planar,skin,worst])
		_check(lifted,label+" sem preparação")
		_check(marks==1,label+" quadro de contato")
		_check(gap<.85 and planar<.85,label+" distante do alvo")
		_check(skin < 5.,label+" sem toque")
		_check(worst<5.,label+" atravessou o oponente")
	stage.replay = {"test":true}
	stage._ended = true
	for clip: Array in windups + clips:
		stage._apply_frame(clip[0])
		arena._stage_cast()
		var tip: Vector3 = Body.points(arena._figs[side])[clip[3]]
		_check(stage.motion_cue().get("tecnica")==clip[1] and tip.distance_to(clip[2])<.001,clip[1]+" mudou na reprise")
	# O preparatório precisa aparecer na malha mesmo sob a captura
	# do golpe-base. Reprojetar a MESMA fita sem o gesto e medir a ponta.
	for clip: Array in windups:
		clip[0].motion.erase("tecnica")
		stage._apply_frame(clip[0])
		arena._stage_cast()
		var tip: Vector3 = Body.points(arena._figs[side])[clip[3]]
		var change := tip.distance_to(clip[2])/r.height_k
		print("%s %s · percurso próprio %.2f U" % [div,clip[1],change])
		_check(change>.20,clip[1]+" perdeu o gesto sob a captura")
	flat.free()
	arena.free()


func _flat_gap(stage: FightStage2D, cue: Dictionary, leg: bool, low: bool) -> float:
	var drawings := []
	for i in 2:
		drawings.append(Mat.pose(stage.rigs[i],stage.rigs[1-i],Vector3(0.,0.,32.),i,cue,stage._time))
	Mat.contact(stage.rigs,drawings,cue)
	var side := int(cue.side)
	var r: Rig2D = stage.rigs[side]
	var other: Rig2D = stage.rigs[1-side]
	var active := r.lead() if String(cue.code).begins_with("L") else r.rear()
	var own: Dictionary = drawings[side]
	var opp: Dictionary = drawings[1-side]
	var center: Vector2 = Vector2(opp[other.lead()+"l_kn"]).lerp(opp.hip,.34) if low else opp.head
	var end := FightStage2D._knuckles(r,own,active+"a")
	if leg:
		end = own[active+"l_an"] if low else Geometry2D.get_closest_point_to_segment(center,own[active+"l_kn"],own[active+"l_toe"])
	return end.distance_to(center)/float(opp.U)
