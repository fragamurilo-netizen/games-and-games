extends SceneTree
## godot --headless --script res://tools/impact_direction_probe.gd
## Mesma geometria de contato com a outra mão, em câmera lenta e em replay.
const Inertia := preload("res://scripts/ui/fight2d/hit_inertia.gd")
const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
var failures := 0
var checks := 0


func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)


func displacement(rigs: Array, hit: Dictionary, hz := 120) -> Vector3:
	var m := Inertia.new()
	m.strike(rigs,hit)
	for i in roundi(hz*.1):
		m.step(rigs,{},1./hz,false)
	return Vector3(m.head[1].length(),m.trunk[1].length(),absf(m.drift[1]))


func spring(rigs: Array) -> void:
	for zone: String in ["head","body","leg"]:
		var cue := {"k":"direto","zone":zone,"code":"Ra","side":0,"hit":true,
			"quality":.89, "impulse":.78,"arrival":Vector3(.3,-.14,1.)}
		var strong := displacement(rigs,cue)
		var loose := displacement(rigs,cue.merged({"arrival":Vector3(.3,-.14,0.)},true))
		var light := displacement(rigs,cue.merged({"impulse":.045},true))
		var glance := displacement(rigs,cue.merged({"impact_kind":"glance"},true))
		check(loose.z > strong.z,"A perda de apoio aumenta o desvio")
		check(glance.length()<strong.length(),"Raspão dissipa impulso")
		check(light.length()<strong.length()*.5,"Toque de medida")
		check(displacement(rigs,cue.merged({"hit":false},true)).is_zero_approx(),"Sem golpe no vazio")
		check(displacement(rigs,cue.merged({"impulse":0.},true)).is_zero_approx(),"Sem energia")
		for hz in [30,60,90]:
			check(displacement(rigs,cue,hz).distance_to(strong)<.00005,"Fase estável a %d Hz" % hz)
		print(zone," · em 100 ms, cabeça e tronco em radianos e desvio em U · limpo ",strong," · raspão ",glance)
	# O primeiro quadro mostrado coincide com o contato.
	var onset := Inertia.new()
	var strike := {"type":"golpe","side":0,"k":"direto","zone":"head","hit":true,"p":.5,"at":.5}
	onset.step(rigs,strike,.016,false)
	check(onset.head[1].is_zero_approx(),"Cabeça preservada no instante de contato")
	onset.step(rigs,{},.016,false)
	check(not onset.head[1].is_zero_approx(),"Primeiro quadro no contato recebe impulso")


func skin(stage: FightStage2D) -> void:
	var root3 := Node3D.new()
	var body := Human3D.make(stage.rigs[1],root3)
	var hit := {"kind":"hit","side":1,"z":"head","local":Vector2(.48,-.11),"arc":1.,
		"flank":1.,"rise":.65,"t":.012,"pw":.85,"tool":"gancho"}
	var hook := body._press_point([hit],1)
	var opposite := body._press_point([hit.merged({"flank":-1.},true)],1)
	check(hook.z>.5 and is_equal_approx(opposite.z,-hook.z),"Gancho no lado atingido")
	check(hook.x>1. and hook.x<1.38,"Contato na bochecha")
	var glance := hit.merged({"impact_kind":"glance"},true)
	var slide := body._press_point([glance],1)
	check(slide.w>0. and slide.w<hook.w*.5,"Raspão cede menos")
	var late := body._press_point([glance.merged({"t":.046},true)],1)
	check(late.y>slide.y and late.z<slide.z,"Arrasto na direção tangente")
	check(body._press_point([hit],1)==hook,"Volta no replay")
	check(body._press_point([hit],0)==Vector4.ZERO and body._stroke==Vector4.ZERO,"Sem contágio")
	AppSettings.reduce_motion=true
	check(body._press_point([hit],1)==Vector4.ZERO and body._stroke==Vector4.ZERO,"Movimento reduzido")
	AppSettings.reduce_motion=false
	var glove := Tissue.contact(.01,.8,"","direto",false)
	var mitt := Tissue.contact(.01,.8,"","direto",true)
	var shin := Tissue.contact(.01,.8,"","chute_alto",false)
	check(glove.x>mitt.x and glove.w<mitt.w,"Distribuição da luva de boxe")
	check(shin.z>glove.z,"Faixa da canela")
	print("Gancho em 12 ms · compressão central ",snappedf(hook.w*100.,.01)," mm · raspão ",snappedf(slide.w*100.,.01)," mm")
	root3.free()


func _initialize() -> void:
	var reduced := AppSettings.reduce_motion
	AppSettings.reduce_motion=false
	var w := GameWorld.new()
	w.rng.seed=21
	var stage := FightStage2D.new()
	stage.setup(w,FighterGenerator.make(w,"M77",76.,28,false,"BRA"),FighterGenerator.make(w,"M77",79.,30,false,"USA"))
	stage.intro=false
	stage.spatial_view=true
	spring(stage.rigs)
	skin(stage)
	for i in 40:
		stage._process(1./60.)
	stage.add_beat({"type":"golpe","side":0,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,
		"r":1,"t":12.3,"k":"direto","z":"head","hit":true,"dmg":.46,"quality":.86})
	var seen := false
	for i in 120:
		stage._process(1./60.)
		for e: Dictionary in stage._fx:
			if e.kind != "hit":
				continue
			var cue := stage.motion_cue()
			check(cue.has("arrival") and is_equal_approx(float(cue.arrival.x),float(e.rise)),"Direção na animação")
			check(e.tool=="direto" and absf(e.flank)==1.,"Técnica e lado do contato")
			var hit_index := stage._fx.find(e)
			var record := stage._frame(1./60.)
			stage._apply_frame(record,{},0.,true)
			check(stage._fx[hit_index].flank == e.flank,"Contracampo preserva o contato")
			seen=true
			break
		if seen:
			break
	check(seen,"Golpe visível")
	stage.free()
	AppSettings.reduce_motion=reduced
	print("Impacto direcional · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures>0))
