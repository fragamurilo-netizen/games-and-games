extends SceneTree
## godot --headless -s res://tools/kinetic_muscle_probe.gd
## A ativação registrada deve seguir o lado anatômico e não mudar o
## esqueleto. A resposta profunda é função do instante, sem integração.
const Tissue := preload("res://scripts/ui/fight2d/tissue_response.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		failures += 1


func _run(w: GameWorld, division: String, facing: float) -> void:
	var fighter := FighterGenerator.make(w,division,74.,28,false,"BRA")
	var rig := Rig2D.from_fighter(w,fighter,facing)
	var holder := Node3D.new()
	var body := Human3D.make(rig,holder)
	Studio._stand(body,rig)
	var near := "muscle_l" if facing > 0. else "muscle_r"
	var far := "muscle_r" if facing > 0. else "muscle_l"
	var opposite: Vector4 = body.surface.get_shader_parameter(far)
	var side := 0 if facing > 0. else 1
	var shoulder := Body3D.side_bone(side,Body3D.P_UARM)
	var wrist: Vector3 = body._world[shoulder+1].origin
	for group in 4:
		var key: String = Rig2D.MUSCLES[2 * group]
		rig.pose[key] = 1.
		body.settle(Vector3.INF,Vector3(10,6,0))
		var changed: Vector4 = body.surface.get_shader_parameter(near)
		_check(is_equal_approx(changed[group],1.),"Esforço perdido " + key)
		_check(opposite.is_equal_approx(body.surface.get_shader_parameter(far)),"Vazou ao outro membro " + key)
		_check(wrist.is_equal_approx(body._world[shoulder+1].origin),"Carga mudou o contato")
		rig.pose.erase(key)
	var bent := Tissue.recruitment(rig,side,1.,.4,.15,1.,.1)
	var extended := Tissue.recruitment(rig,side,.05,.4,.99,0.,.1)
	_check(bent.x > extended.x and bent.y < extended.y,"Flexor/antagonista")
	_check(bent.z > extended.z,"O quadríceps não distingue a perna de apoio")
	rig.winded = 1.
	_check(Tissue.recruitment(rig,side,1.,.4,.15,1.,.1).x < bent.x,"Esforço ignorou fadiga")
	rig.ko = true
	_check(Tissue.recruitment(rig,side,1.,.4,.15,1.,.1) == Vector4.ZERO,"Nocaute manteve a contração")
	rig.ko = false
	var hit := {"kind":"hit","side":0,"z":"body","pw":1.2,"t":.031,"local":Vector2(.22,-.26)}
	body.damage([hit],0)
	var expected: Vector4 = body.surface.get_shader_parameter("deep_wave")
	_check(expected.x > 0. and expected.y > 0. and expected.z > 0.,"Sem pressão profunda na malha")
	hit.t = .116
	body.damage([hit],0)
	hit.t = .031
	body.damage([hit],0)
	_check(expected.is_equal_approx(body.surface.get_shader_parameter("deep_wave")),"Divergência ao retroceder")
	AppSettings.reduce_motion = true
	body.damage([hit],0)
	_check(body.surface.get_shader_parameter("deep_wave") == Vector4.ZERO,"Redução de movimento")
	AppSettings.reduce_motion = false
	body.damage([hit],1)
	_check(body.surface.get_shader_parameter("deep_wave") == Vector4.ZERO,"Resposta atingiu o atacante")
	holder.free()
	# Isolar o relevo da pele numa faixa sem roupa nem oclusão.
	rig._begin()
	for i in 41:
		rig._row(Vector2.DOWN*i*4., Vector2.RIGHT, 22.,22.,rig.skin,i*.05)
	rig.register_pressure("leg",Vector2(.16,-.14),1.)
	rig.age_pressure(.028)
	var predicted := _pressure_size(rig)
	AppSettings.reduce_motion = true
	var fixed := _pressure_size(rig)
	_check(predicted > fixed and fixed > 0,"Sombra de contato na coxa em 2D")
	AppSettings.reduce_motion = false
	_check(_pressure_size(rig) == predicted,"Reprise da pressão em 2D")
	rig.age_pressure(.20)
	var settled := _pressure_size(rig)
	AppSettings.reduce_motion = true
	_check(settled == _pressure_size(rig),"A sombra não cessou com a pressão em 2D")
	AppSettings.reduce_motion = false


func _pressure_size(rig: Rig2D) -> int:
	rig._mp.clear()
	rig._mc.clear()
	rig._mu.clear()
	rig._pressure_mark(Rig2D.THIGH,1.)
	return rig._mp.size()


func _initialize() -> void:
	var reduced := AppSettings.reduce_motion
	AppSettings.reduce_motion = false
	var w := GameWorld.new()
	w.rng.seed = 2602
	for division: String in ["M77","F57"]:
		for facing: float in [1.,-1.]:
			_run(w,division,facing)
	for zone: String in ["body","leg","calf"]:
		var relaxed := Tissue.deep_pulse(zone,.028,1.,.7,.8,.1)
		var stiff := Tissue.deep_pulse(zone,.028,1.,.7,.8,.9)
		_check(stiff.x < relaxed.x and stiff.w > relaxed.w,"Resposta ignorou tensão do " + zone)
		_check(Tissue.deep_pulse(zone,.11,1.,.3,.5,.5).x < 0.,"Sem retorno " + zone)
		_check(Tissue.deep_pulse(zone,.18,1.,.7,.8,.1) == Vector4.ZERO,"Sem repouso " + zone)
		_check(Tissue.deep_pulse(zone,0.,1.,.7,.8,.1) == Vector4.ZERO,"Sem atraso " + zone)
	_check(Tissue.deep_pulse("head",.028,1.,.7,.8,.1) == Vector4.ZERO,"Camada profunda no rosto")
	AppSettings.reduce_motion = reduced
	print("Esforço e pressão profunda · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures > 0))
