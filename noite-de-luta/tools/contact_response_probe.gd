extends SceneTree
## godot --headless --script res://tools/contact_response_probe.gd
## Mesmo ataque e mesma energia em todas as amostras. Cada leitura compara
## a pose de saída à guarda do próprio atleta, em alturas de cabeça.
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
var failures := 0
var frames := 0


func _test(ok: bool, why: String) -> void:
	if not ok:
		failures += 1
		if failures < 12:
			printerr(why)


func _sample(r: Rig2D, hz: int, kind: String, zone: String = "head") -> Dictionary:
	var k := "direto" if zone=="head" else ("direto_corpo" if zone=="body" else "chute_baixo")
	var cue := {"type":"golpe","side":0,"k":k,"code":FightStage2D.CONTACT[k][0],"pos":"solto",
		"at":0.4,"p":0.4,"seconds":0.5,"zone":zone,"quality":0.84,"impulse":0.78,"imbalance":0.66,
		"impact_kind":kind,"defense":kind,"hit":kind in ["clean","damped","glance"]}
	var rest := r.joints(0,0,1)
	var peak := Vector3.ZERO
	var times := Vector3.ZERO
	var curve := []
	var side := 0.0
	var reaction := 0.0
	var wr := Vector2.ZERO
	var hand := Vector3.ZERO
	for n in range(-1, hz*3/10+1):
		var t := float(n)/hz
		cue.p = cue.at+t/cue.seconds
		var m := Motion.new()
		var j := rest.duplicate()
		m.sample(r,j,1,cue)
		var flat := Motion.new().planar(r, Vector3(0,0,1),1,cue)
		frames += 1
		_test(j.head.is_equal_approx(flat.head) and j.hip.is_equal_approx(flat.hip), "Divergência 2D/3D")
		# No chute baixo a perna atingida rola sobre a bola do pé (`yield_leg`): quem fica presa é a ponta.
		var pivot := "_toe" if zone=="leg" and cue.hit else "_an"
		var hurt := r.lead()+"l"
		var other := r.rear()+"l"
		_test(Vector2(rest[hurt+pivot]).distance_to(flat[hurt+pivot]) < 0.002 and rest[other+"_an"] == flat[other+"_an"], "A sola deslizou na absorção")
		var v := Vector3((j.head-j.neck).distance_to(rest.head-rest.neck),j.neck.distance_to(rest.neck),j.hip.distance_to(rest.hip))/float(rest.U)
		if n <= 0 and cue.hit:
			_test(v.is_zero_approx(), "Reação antes da colisão")
		if is_equal_approx(cue.p,1.0):
			_test(v.is_zero_approx(), "Corpo não retornou à guarda")
		if n == hz/30:
			var arm := r.lead()+"a"
			wr = (flat[arm+"_wr"]-flat.head)/float(rest.U)
			var sh := Vector3(0,5.5,0.52)
			var el := Vector3(0.25*r.dir,4.6,0.63)
			var fist := Vector3(0.71*r.dir,6,0.33)
			var chain := m.arm(r,{},r.lead(),sh,el,fist,Vector3(0,6,0))
			_test(absf(chain[1].distance_to(chain[2])-r.forearm*r.reach_k*float(rest.U))<0.001, "Antebraço deformado")
			hand = chain[2]
		for axis in 3:
			peak[axis] = maxf(peak[axis],v[axis])
		curve.append([1000*t,v])
		side = maxf(side,absf(m.slip)/float(rest.U))
		reaction = maxf(reaction,m.reaction)
	# A crista é quando o movimento chega ao topo. Um segundo topo até 2% maior, já na volta, não conta.
	for axis in 3:
		for point: Array in curve:
			if point[1][axis] >= peak[axis]*0.98:
				times[axis] = point[0]
				break
	return {"value":peak,"ms":times,"side":side,"hand":hand,"wrist":wr,"reaction":reaction}


func _sequence(stage: FightStage2D, hz: int, kind: String) -> float:
	var dt := 1.0/hz
	for n in hz/2:
		stage._process(dt)
	stage.add_beat({"r":1,"t":3.0,"side":0,"type":"golpe","dist":1,"pos":"solto","top":-1,"g":"","cage":false,
		"k":"direto","z":"head","hit":true,"impact_kind":kind,"quality":0.86,"impulse":0.78,"dmg":0.82})
	var contacts := 0
	var lost := 0.0
	for n in hz*2:
		var time := stage._time
		stage._process(dt)
		lost += dt-(stage._time-time)
		var cue := stage.motion_cue()
		if cue.get("type")=="golpe" and is_equal_approx(cue.p,cue.at):
			contacts += 1
		if stage.idle():
			break
	_test(contacts==1, "Quantidade de contatos "+str(contacts))
	return lost*1000.0


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 87
	var a := FighterGenerator.make(w,"M77",74,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",74,28,false,"USA")
	for boxing: bool in [false,true]:
		var ref := -1.0
		for hz: int in [30,60,120]:
			var stage := FightStage2D.new()
			if boxing:
				stage.setup_boxing(w,a,b)
			else:
				stage.setup(w,a,b)
			stage.intro = false
			stage.time_scale = 1.0
			var r: Rig2D = stage.rigs[1]
			r.pose = r.stance()
			var clean := _sample(r,hz,"clean")
			var partial := _sample(r,hz,"damped")
			var glance := _sample(r,hz,"glance")
			var evade := _sample(r,hz,"slip")
			var block := _sample(r,hz,"block")
			var parry := _sample(r,hz,"parry")
			var body := _sample(r,hz,"clean","body")
			if not boxing:
				var leg := _sample(r,hz,"clean","leg")
				_test(leg.ms.z < leg.ms.y, "Chute baixo sem transferência da perna ao tórax")
			var guard2: float = block.wrist.distance_to(parry.wrist)
			var guard3: float = block.hand.distance_to(parry.hand)
			var rng := w.rng.state
			var lost := _sequence(stage,hz,"clean")
			var soft := _sequence(stage,hz,"damped")
			var brush := _sequence(stage,hz,"glance")
			print("%s %d Hz | cristas rosto/tórax/base ms %s | queixo pleno/parcial/raspão %.3f %.3f %.3f | aparada 2D/3D %.3f %.3f | pausa efetiva ms %.3f %.3f" % [
				"Boxe" if boxing else "MMA",hz,clean.ms.snappedf(0.1),clean.value.x,partial.value.x,glance.value.x,guard2,guard3,lost,brush])
			_test(w.rng.state == rng, "Sorteio consumido pela apresentação")
			_test(clean.ms.x < clean.ms.y and clean.ms.y < clean.ms.z, "Ondas de choque simultâneas")
			_test(body.ms.y < body.ms.z, "Base cedeu antes da costela")
			_test(clean.value.x>1.12*partial.value.x and partial.value.x>1.35*glance.value.x, "Raspão ou parcial com tranco de direto")
			_test(glance.side>glance.value.x and glance.value.z<0.5*clean.value.z,"Raspão sem saída tangencial")
			_test(evade.reaction==0.0 and evade.side>0.18,"Esquiva recebeu impacto")
			_test(guard2>0.12 and guard3>0.15,"Aparada idêntica à guarda")
			_test(lost>0.0 and lost<28.0 and absf(brush)<0.001, "Pausa excessiva")
			_test(soft>0.0 and soft<lost*0.75, "Contato parcial sem amortecimento")
			if ref >= 0.0:
				_test(absf(ref-lost)<0.001, "Pausa depende da taxa de quadros")
			ref = lost
			stage.free()
	print("Quadros medidos nas duas vistas %d | falhas %d" % [frames,failures])
	quit(int(failures>0))
