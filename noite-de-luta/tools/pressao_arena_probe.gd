extends SceneTree
## Godot 4.7.2, sem janela. Alicerces e impulso com o mesmo tempo físico.
const Load := preload("res://scripts/ui/fight2d/arena_load_3d.gd")
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steps := preload("res://scripts/ui/fight2d/clinch_steps_3d.gd")
var checks := 0
var failures := 0


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(note)


func _stance() -> PackedVector3Array:
	var p := PackedVector3Array()
	p.resize(J.COUNT)
	p[J.HIP] = Vector3(0,3.4,0)
	p[J.NECK] = Vector3(0,5.7,0)
	p[J.HEAD] = Vector3(0,6.5,0)
	for s in 2:
		var z := .76 if s==0 else -.76
		p[J.SH+s] = Vector3(0,5.6,z)
		p[J.EL+s] = Vector3(.4,4.6,z)
		p[J.WR+s] = Vector3(.8,5.4,z)
		p[J.HP+s] = Vector3(0,3.4,z*.55)
		p[J.KN+s] = Vector3(.5,1.7,z)
		p[J.AN+s] = Vector3(-.25,.12,z)
		p[J.TO+s] = Vector3(.28,0,z)
	return p


func _foam(kg: float, hz: int) -> float:
	var load := Load.new()
	load.setup(0,16.)
	var p := _stance()
	var dt := 1./hz
	for k in hz/2:
		load.load_body(0,p,1.,kg,.55,dt)
		_check(load.patches[0].w<=Load.LIMIT,"Compressão além da camada de espuma")
	var foot := load.patches[0]
	_check(foot.w > 0. and absf(foot.w-load.patches[1].w)<.000001,"Apoio bilateral em repouso")
	_check(load.patches[2].w==0. and load.patches[3].w==0.,"Pressão do tronco no ar")
	_check(load.grain[0].w>.54 and load.grain[0].x>.99,"Suor e direção da sola")
	for j in [J.AN,J.TO]:
		p[j] += Vector3(1.,1.,.3)
	for k in hz/10:
		load.load_body(0,p,1.,kg,.55,dt)
	var relief := load.patches[0]
	_check(relief.x==foot.x and relief.y==foot.y,"O vinco seguiu o pé no ar")
	_check(relief.w<foot.w*.4 and relief.w>0.,"A recuperação da pressão não é gradual")
	_check(load.patches[1].w>foot.w*1.65,"Transferência para um apoio")
	for k in hz:
		load.load_body(0,p,1.,kg,.55,dt)
	_check(load.patches[0]==Vector4.ZERO,"Espuma continua afundada depois de 1 s")
	p[J.KN].y=.22
	p[J.HIP].y=.47
	p[J.NECK].y=.6
	for k in hz/10:
		load.load_body(0,p,1.,kg,.55,dt)
	_check(load.patches[0].w>0. and load.patches[2].w>0. and load.patches[3].w>0.,"Faltou apoio no chão")
	load.clear()
	_check(load.patches[0]==Vector4.ZERO and load.grain[2]==Vector4.ZERO,"Carga residual depois do corte")
	return foot.w


func _panels(n: int, hz: int) -> float:
	var load := Load.new()
	load.setup(n,16.)
	var face := n-1
	var p := _stance()
	var out := Vector3(sin(TAU*face/n),0.,cos(TAU*face/n))
	for i in p.size():
		p[i] = p[i].rotated(Vector3.UP,TAU*face/n)+out*15.57
	var dt := 1./hz
	for k in hz/2:
		load.load_body(0,p,1.,77.,0.,dt)
		load.flex(dt)
	var peak := load.modes[face]
	_check(peak>.07 and peak<.15,"Painel não recebeu a carga")
	for i in n:
		if i!=face:
			_check(is_zero_approx(load.modes[i]),"Deformação em outro painel")
	var low := 0.
	for k in hz:
		load.flex(dt)
		low = minf(low,load.modes[face])
		_check(absf(load.modes[face])<=.19,"Oscilação divergiu")
	_check(low<-.01 and low>-.06,"Faltou retorno amortecido")
	_check(load.spring[face]==Vector2.ZERO,"Vibração persistente")
	return peak


func _broadcast() -> void:
	var w := GameWorld.new()
	w.rng.seed = 38
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	var view := FightView3D.new()
	view.setup(stage)
	root.add_child(view)
	view.size = Vector2(540,360)
	view.set_process(false)
	stage.set_process(false)
	for k in 8:
		stage._process(1./60.)
		view._dt = 1./60.
		view._stage_cast()
	var load := view._arena_load
	_check(load._active and load.patches[0].w+load.patches[1].w>0., "Sem carga da dupla na lona")
	_check(view._figs[1].get("occluders",[]).size()==8,"Sem silhueta da pose final")
	stage._ended = true
	stage._fall = {"i":1}
	view._contact_light(false)
	_check(load._active, "KO desligou a lona antes da queda")
	stage.replay = {"pend":"start","t":0.}
	view._contact_light(true)
	_check(not load._reel, "A vinheta adiantou a primeira pose")
	load.spring[0] = Vector2(.12,1.)
	stage.replay.erase("pend")
	view._contact_light(true)
	_check(load._reel and load.spring[0]==Vector2.ZERO, "A fita herdou a carga da grade ao vivo")
	var saved := load.patches.duplicate()
	view._contact_light(true)
	_check(saved==load.patches, "A carga avançou com a fita parada")
	AppSettings.reduce_motion = true
	view._contact_light(true)
	_check(not load._active and load.patches[0]==Vector4.ZERO,"Reduzir movimento manteve a carga")
	view.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AppSettings.fight_quality = 2
	AppSettings.reduce_motion = false
	_broadcast()
	var ref := _foam(77.,60)
	var wire := _panels(8,60)
	for hz in [30,60,120]:
		var light := _foam(57.,hz)
		var heavy := _foam(120.,hz)
		_check(light<ref and ref<heavy,"O peso não mudou a compressão")
		_check(absf(ref-_foam(77.,hz))<.00001,"Variação por taxa da espuma")
		for n in [6,8,10,24]:
			_check(absf(_panels(n,hz)-wire)<.00001,"Variação por taxa ou formato da grade")
		print("%d Hz · cada pé em mm · 57 kg %.2f · 77 kg %.2f · 120 kg %.2f · grade a 77 kg %.2f mm" % [hz,215.*light,215.*ref,215.*heavy,215.*wire])
	var feet := Steps.new()
	var p := _stance()
	feet.plant(p,PackedFloat32Array([1.74,1.78]),1.,1./60.,-1)
	var before := feet._anchors.duplicate()
	var spin := Vector2(.17,.06)
	feet.follow_mat(Vector2.ZERO,spin)
	feet.follow_mat(spin,Vector2.ZERO)
	_check(feet._anchors[0].is_equal_approx(before[0]) and feet._anchors[1].is_equal_approx(before[1]),"O giro arrastou o apoio")
	print("Arena · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures>0))
