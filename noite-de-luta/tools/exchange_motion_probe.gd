extends SceneTree
## godot --headless --path . --script res://tools/exchange_motion_probe.gd
## Com vídeo e --resolution 448x300, acrescente -- --gallery=/tmp/amostra para duas tiras.
## Distâncias na unidade da cabeça dos atletas fictícios. Os pares de
## golpes exercitam ataque, resposta e pivô nas duas bases e nos dois lados.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const Corpos := preload("res://tools/corpos.gd")
const TESTS := [
	["jab","head","parry"], ["direto_cruzado","head",""], ["gancho","head","roll"],
	["cruzado_corpo","body","cover"], ["jab_encontro","head",""], ["direto","head","slip"],
	["jab","head","block"], ["direto_corpo","body",""], ["gancho_figado","body","cover"],
	["chute_baixo","leg","check"], ["jab_passo","head",""], ["direto","head","parry"],
	["gancho","head",""], ["chute_corpo","body","cover"], ["direto","head","block"],
	["jab_plexo","body",""], ["chute_alto","head","lean"], ["uppercut","head",""],
	["direto","head",""], ["jab","head","slip"], ["jab","head",""],
	["chute_alto","head","block"], ["chute_corpo","body",""], ["joelhada_frente","body",""],
	["chute_baixo","leg",""], ["joelhada","body",""], ["chute_alto","head",""],
	["chute_medio_saida","body","cover"], ["chute_baixo_frente","leg","check"],
]
var stage: FightStage2D
var arena: FightView3D
var samples := {}
var old_feet := {}
var skins := {}
var replay := []
## Medindo o desenho de lado (sem o 3D) ou o corpo em volume.
var flat := false
var split := false
var errors := 0
var gallery := ""
const CAPTURE := [0,1,2,3,5,6,8,9,11,13,16,17]
var stills: Array[Image] = []


func _capture(id: int) -> void:
	var index := CAPTURE.find(id)
	if index < 0:
		return
	for pass_index in 2:
		if pass_index == 1:
			for child in arena.get_children():
				if child is TextureRect:
					child.visible = false
			arena._hud.visible = false
			stage.set_spatial_view(false)
		await RenderingServer.frame_post_draw
		var frame := arena._vp.get_texture().get_image() if pass_index == 0 else root.get_texture().get_image()
		var size := root.size
		if frame.get_size() != size:
			frame.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
		if index == 0:
			stills.append(Image.create(size.x*4,size.y*3,false,frame.get_format()))
		var origin := Vector2i(index%4,index/4)*size
		stills[pass_index].blit_rect(frame,Rect2i(Vector2i.ZERO,size),origin)
	stage.set_spatial_view(true)
	print("Contato capturado %d/%d" % [index+1,CAPTURE.size()])
	arena._hud.visible = true
	for child in arena.get_children():
		if child is TextureRect:
			child.visible = true
	if index == CAPTURE.size()-1:
		for i in 2:
			if stills[i].save_png(gallery+("-3d.png" if i==0 else "-2d.png")) != OK:
				errors += 1


func _initialize() -> void:
	_run.call_deferred()


func _mean(tag: String, value: float) -> void:
	# Cada vista mede a si mesma: no 3D o desenho para mais longe e quem fecha a distância é o corpo gravado.
	if split and tag.begins_with("2D") != flat:
		return
	if not is_finite(value):
		errors += 1
		return
	if not samples.has(tag):
		samples[tag] = Vector3.ZERO
	var v: Vector3 = samples[tag]
	samples[tag] = Vector3(v.x+value, v.y+1, maxf(v.z,value))


func _body(i: int) -> Skeleton3D:
	return (arena._figs[i].body as Human3D).skel


func _limb(i: int, side: String, part: int) -> Vector3:
	var near: bool = (side == "n") == (stage.rigs[i].dir > 0.0)
	return _body(i).get_bone_pose_position(Body3D.side_bone(0 if near else 1,part))


func _wrist(i: int, side: String) -> Vector3:
	# A mão do corpo novo é um osso; a luva veste essa mesma malha.
	var near: bool = (side == "n") == (stage.rigs[i].dir > 0.0)
	return _body(i).get_bone_pose_position(Human3D.B_HAND + (0 if near else 1))


func _posture(i: int) -> Array:
	var model := _body(i)
	return [model.get_bone_pose_position(0),model.get_bone_pose_position(2),_wrist(i,"n"),_wrist(i,"f"),
		_limb(i,"n",Body3D.P_SHIN),_limb(i,"f",Body3D.P_SHIN)]


func _feet(i: int, j: Dictionary) -> void:
	var r: Rig2D = stage.rigs[i]
	for side: String in ["n","f"]:
		var ld := side+"l"
		var key := str(i)+ld
		# Quem gira ou transfere o peso levanta o calcanhar: a sola que recebeu carga é a bola do pé.
		var a := _body(i).get_bone_pose_position(Human3D.B_BALL + (0 if (side == "n") == (r.dir > 0.0) else 1))
		var b: Vector2 = j[ld+"_an"]
		var grounded: bool = r.plant and r._free_w[ld] < 0.01 and r.feet_up[ld] + r.feet_tap[ld] < 0.002
		# O pé gravado que está no ar também não carrega ninguém.
		grounded = grounded and arena._capture.resting(i, 1 if side == r.lead() else 0)
		var stamp := Vector2(r.feet[ld],r.feet_depth[ld])
		if grounded and old_feet.has(key):
			var prev: Array = old_feet[key]
			if stamp.distance_to(prev[0]) < 0.001 and a.y < 0.15 and prev[1].y < 0.15:
				var delta: Vector3 = a - prev[1]
				if "--detail" in OS.get_cmdline_user_args() and delta.length() > 0.05:
					print("PIS ",stage.motion_cue().k," ",stage.motion_cue().p," ",side," ",r.lead()==side," ",delta.snappedf(0.01)," 2d=",(b-Vector2(prev[2])).snappedf(0.01)," 3d=",(a-Vector3(stamp.x,0,stamp.y)).snappedf(0.01)," hold=",r.hold[ld])
				_mean("3D_apoio",Vector2(delta.x,delta.z).length()/r.height_k)
				_mean("2D_apoio",absf(b.x-float(prev[2].x))/r.height_k)
		if grounded:
			old_feet[key] = [stamp,a,b]
		else:
			old_feet.erase(key)


func _leg(i: int, side: String, cue: Dictionary, j: Dictionary, o: Dictionary) -> void:
	var d: Rig2D = stage.rigs[1-i]
	var lead := d.lead()
	var leg := lead+"l"
	var joint: bool = String(cue.code).ends_with("k")
	var knee := _limb(i,side,Body3D.P_SHIN)
	var ankle := _limb(i,side,Body3D.P_FOOT)
	var path := 0.0 if joint else 0.84
	var tip := knee.lerp(ankle,path)
	var pt := Vector2(j[side+"l_kn"]).lerp(j[side+"l_an"],path)
	var head := _body(1-i).get_bone_pose_position(2)
	var hip := _body(1-i).get_bone_pose_position(0)
	var target := head
	var screen: Vector2 = o.head
	var radius := 0.422
	if cue.defense == "check":
		target = Geometry3D.get_closest_point_to_segment(tip,_limb(1-i,lead,Body3D.P_SHIN),_limb(1-i,lead,Body3D.P_FOOT))
		screen = Geometry2D.get_closest_point_to_segment(pt,o[leg+"_kn"],o[leg+"_an"])
		radius = 0.173
	elif not cue.hit:
		target = Geometry3D.get_closest_point_to_segment(tip,_limb(1-i,lead,Body3D.P_FARM),_wrist(1-i,lead))
		screen = Geometry2D.get_closest_point_to_segment(pt,o[lead+"a_el"],o[lead+"a_wr"])
		radius = 0.226
	elif cue.zone=="leg":
		target = Geometry3D.get_closest_point_to_segment(tip,_limb(1-i,lead,Body3D.P_SHIN),hip)
		screen = Geometry2D.get_closest_point_to_segment(pt,o[leg+"_kn"],o.hip)
		radius = 0.282
	elif cue.zone=="body":
		target = _body(1-i).get_bone_pose_position(1).lerp(hip,0.45)
		screen = Vector2(o.neck).lerp(o.hip,0.45)
		radius = 0.536
	radius += 0.216 if joint else 0.157
	var diff := pt.distance_to(screen)/d.height_k-radius
	var gap := tip.distance_to(target)/d.height_k-radius
	# A perna que bate encosta na pele do outro: medido na malha dos dois. A conta antiga, da canela até uma
	# esfera no lugar do tronco, continua impressa sem limite, porque aceitava a perna por dentro do corpo.
	_mean("3D_canela_esfera",absf(gap))
	if not flat:
		_mean("3D_perna",_skin_gap(i,["coxa","canela"] if joint else ["canela","pe"]))
	_mean("2D_perna",absf(diff))
	if "--detail" in OS.get_cmdline_user_args():
		print("CHU %-24s 3D=%+.3f  2D=%+.3f  bacia=%s ponta=%s alvo=%s" % [cue.k+" "+cue.defense,gap,diff,_limb(i,side,Body3D.P_THIGH).snappedf(0.01),tip.snappedf(0.01),target.snappedf(0.01)])


## Distância entre a pele da perna de quem bate e o corpo do outro, na unidade da cabeça.
func _skin_gap(i: int, kinds: Array) -> float:
	for k in 2:
		if not skins.has(k):
			skins[k] = Corpos.new(arena._figs[k].body, 180.0)
		skins[k].pose((arena._figs[k].root as Node3D).transform)
	return skins[i].gap(skins[1-i],kinds) / skins[i].cm / stage.rigs[1-i].height_k


func _sample(cue: Dictionary, drawings: Array) -> void:
	var i := int(cue.side)
	var r: Rig2D = stage.rigs[i]
	var d: Rig2D = stage.rigs[1-i]
	var j: Dictionary = drawings[i]
	var o: Dictionary = drawings[1-i]
	var def := String(cue.defense)
	var side := r.lead() if String(cue.code).begins_with("L") else r.rear()
	var other := "n" if side == "f" else "f"
	var enemy := d.lead()
	var high: bool = cue.zone == "head"
	var label := String(cue.k)+" "+def
	var shoulder := _limb(i,side,Body3D.P_UARM)
	var elbow := _limb(i,side,Body3D.P_FARM)
	var wrist := _wrist(i,side)
	var mask := _body(1-i).get_bone_pose_position(2)
	var hand := r.hand_near if side=="n" else r.hand_far
	var glove := 0.463*(1.0-0.093*hand.z)*clampf(r.hand_size,0.93,1.12)*r.height_k
	var tip := wrist + elbow.direction_to(wrist)*glove
	var pt := FightStage2D._knuckles(r,j,side+"a")
	var guard := other+"a"
	var self3 := _body(i).get_bone_pose_position(2)
	var nose := _wrist(i,other)
	var target := Vector3.ZERO
	var screen := Vector2.ZERO
	var radius := 0.0
	if not String(cue.code).ends_with("a"):
		if cue.hit or def in ["block","cover","check"]:
			_leg(i,side,cue,j,o)
		return
	_mean("3D_mao_livre",maxf(0.0,self3.y - nose.y - 0.42*r.height_k))
	_mean("2D_mao_livre",maxf(0.0,float(j[guard+"_wr"].y-j.head.y)-0.42*r.height_k))
	_mean("3D_osso",absf(elbow.distance_to(wrist)-r.forearm*r.reach_k*r.height_k)+absf(shoulder.distance_to(elbow)-r.upper_arm*r.reach_k*r.height_k))
	if cue.hit:
		target = mask if high else _body(1-i).get_bone_pose_position(1).lerp(_body(1-i).get_bone_pose_position(0),0.45)
		screen = FightStage2D._impact_center(d,o,cue.zone)
		radius = 0.422 if high else 0.536
	elif def in ["block","parry","cover"]:
		var el := _limb(1-i,enemy,Body3D.P_FARM)
		var wr := _wrist(1-i,enemy)
		target = Geometry3D.get_closest_point_to_segment(tip,el,wr+el.direction_to(wr)*0.33*d.height_k)
		screen = Geometry2D.get_closest_point_to_segment(pt,o[enemy+"a_el"],FightStage2D._knuckles(d,o,enemy+"a"))
		radius = 0.262 if high else 0.222
	else:
		if "--detail" in OS.get_cmdline_user_args():
			print("SAI ",label," centro→mão=", (tip-self3).snappedf(0.02)," lateral=",(pt-Vector2(j.head)).snappedf(0.02)," defensor=",(Vector2(o.head)-Vector2(j.head)).snappedf(0.02))
		_mean("3D_esquiva",maxf(0.0,0.51-tip.distance_to(mask)/d.height_k))
		_mean("2D_esquiva",maxf(0.0,0.51-pt.distance_to(o.head)/d.height_k))
		return
	var gap := tip.distance_to(target)/d.height_k-radius
	var diff := pt.distance_to(screen)/d.height_k-radius
	_mean("3D_acerto" if cue.hit else "3D_defesa",absf(gap))
	_mean("2D_acerto" if cue.hit else "2D_defesa",absf(diff))
	if "--detail" in OS.get_cmdline_user_args():
		print("%d %-23s 3D=%+.3f  2D=%+.3f  luva=%s alvo=%s" % [i,label,gap,diff,tip.snappedf(0.01),target.snappedf(0.01)])


func _test(seed_: int, hz: int, div: String, lateral := false) -> void:
	split = true
	flat = lateral
	var w := GameWorld.new()
	w.rng.seed = seed_
	var a := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
	var b := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
	a.base = "boxe" if div=="M77" else "karate"
	b.base = "muay_thai" if div=="M77" else "wrestling"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	arena = FightView3D.new()
	skins.clear()
	arena.setup(stage)
	root.add_child(arena)
	arena.size = Vector2(root.size) if gallery!="" else Vector2(540,360)
	if flat:
		stage.set_spatial_view(false)
	stage.set_process(false)
	arena.set_process(false)
	if gallery != "":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	var dt := 1.0/hz
	var lens := Vector3(0,0,1)
	for t in hz:
		stage._process(dt)
	var rng := w.rng.state
	for id in TESTS.size():
		var event: Array = TESTS[id]
		var k: String = event[0]
		var side := (id + seed_)%2
		var def: String = event[2]
		var beat := {"r":1,"t":11.5+id,"side":side,"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,
			"dist":1,"k":k,"z":event[1],"hit":def=="","def":def,"quality":0.76,"dmg":0.36 if def=="" else 0.0}
		stage.add_beat(beat)
		var contact := false
		old_feet.clear()
		for t in 2*hz:
			stage._process(dt)
			var cue := stage.motion_cue()
			if cue.get("type") == "golpe":
				if flat:
					pass
				else:
					# Com o relógio da arena andando, como no jogo: a sequência de golpes carrega velocidade de um quadro para o outro.
					arena._process(dt)
				var drawings := []
				for i in 2:
					var j := Mat.pose(stage.rigs[i],stage.rigs[1-i],lens,i,cue,stage._time)
					drawings.append(j)
					_feet(i,j)
				if cue.p >= cue.at and not contact:
					contact = true
					Mat.contact(stage.rigs,drawings,cue)
					_sample(cue,drawings)
					replay.append([stage._frame(dt),_posture(0),_posture(1)])
					if gallery != "" and not flat:
						await _capture(id)
			if stage.idle():
				break
		for t in hz/4:
			stage._process(dt)
	if w.rng.state != rng:
		errors += 1
	stage.replay = {"test":true}
	stage._ended = true
	if flat:
		replay.clear()
	for frame: Array in replay:
		stage._apply_frame(frame[0])
		arena._stage_cast()
		for i in 2:
			var poses := _posture(i)
			for k in poses.size():
				var gap := Vector3(poses[k]).distance_to(frame[1+i][k])
				_mean("3D_replay",gap)
				if gap > 0.0005 and "--detail" in OS.get_cmdline_user_args():
					print("REP lutador=%d junta=%d diferença=%s lance=%s" % [i,k,(Vector3(poses[k])-Vector3(frame[1+i][k])).snappedf(0.001),stage.motion_cue().get("k","")])
	replay.clear()
	arena.free()


## As tolerâncias usam altura de cabeça (distâncias) ou deslocamento
## por quadro da sola que já recebeu carga. Replays sem interpolação
## precisam devolver exatamente o mesmo conjunto de articulações.
func _check() -> void:
	var limits := {"2D_apoio":0.009, "3D_apoio":0.011, "2D_defesa":0.10, "3D_defesa":0.14,
		"2D_acerto":0.08, "3D_acerto":0.08, "2D_esquiva":0.042, "3D_esquiva":0.042,
		"2D_perna":0.09, "3D_perna":0.085, "3D_osso":0.025}
	for name: String in limits:
		var v: Vector3 = samples.get(name,Vector3.ZERO)
		if v.y < 2.0 or v.x/v.y > float(limits[name]):
			push_error("Fora da tolerância de pose em " + name)
			errors += 1
	var frames: Vector3 = samples.get("3D_replay",Vector3.ZERO)
	var sets := 1 if gallery != "" or "--quick" in OS.get_cmdline_user_args() else 3
	if int(frames.y) != TESTS.size()*12*sets or frames.z > 0.0005:
		push_error("Faltou um contato ou a posição da reprise mudou")
		errors += 1


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--gallery="):
			gallery = arg.trim_prefix("--gallery=")
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _test(5,60,"M77")
	await _test(5,60,"M77",true)
	if gallery == "" and "--quick" not in OS.get_cmdline_user_args():
		await _test(786,30,"F57")
		await _test(841,90,"M77")
		await _test(786,30,"F57",true)
		await _test(841,90,"M77",true)
	for name: String in samples:
		var v: Vector3 = samples[name]
		print("%-15s n=%5d média=%.5f máx=%.5f" % [name,v.y,v.x/v.y,v.z])
	_check()
	print("Erros de pose = ",errors)
	quit(1 if errors else 0)
