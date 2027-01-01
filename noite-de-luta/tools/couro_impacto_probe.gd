extends SceneTree
## godot --headless --path . --script res://tools/couro_impacto_probe.gd
## Reconstrói o punho fechado com os pesos da malha. Aplica a folga
## gravada para o vertex shader e procura triângulos que viraram do avesso.
const GloveShader := preload("res://scripts/ui/fight2d/human_glove.gdshader")
var checks := 0
var failed := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(label)


func _fist(b: Human3D, arr: Array, s: int) -> void:
	var hand := Human3D.B_HAND + s
	var base := Human3D.B_FING + s * 15
	var home := b.rests[hand]
	var skin := {hand: Transform3D.IDENTITY}
	for f in range(1,5):
		var index := base + f*3
		var finger := Transform3D(Basis(b._fist[s*15+f*3]),b.skel.get_bone_rest(index).origin)
		skin[index] = home * finger * b._inv[index]
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var joints: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var tags: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var cc: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var rest := PackedVector3Array()
	var dent := PackedVector3Array()
	var deepest := 0.
	var rim := 0.
	var fixed := 0.
	var cols := MmaGlove.ACROSS.size()
	var count := cols * MmaGlove.ALONG.size()
	var offset := v.size() - (2-s)*count
	var sides := true
	for i in range(offset,offset + count):
		var pos := Vector3.ZERO
		var normal := Vector3.ZERO
		for j in range(4*i,4*i+4):
			if weights[j] > 0.:
				var matrix: Transform3D = skin[joints[j]]
				pos += matrix * v[i] * weights[j]
				normal += matrix.basis * n[i] * weights[j]
		var delta := cc[4*i+3] * b.unit
		rest.append(pos)
		dent.append(pos + normal.normalized()*delta)
		sides = sides and tags[i].g == float(s) and tags[i].a > .5
		deepest = maxf(deepest,-delta)
		rim = maxf(rim,delta)
		if i < offset + cols:
			fixed = maxf(fixed,absf(delta))
	var cm := MmaGlove.HAND_CM / float(b.rest_len[hand])
	var inverted := 0
	var tri: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for i in range(0,tri.size(),3):
		if tri[i] < offset or tri[i] >= offset+count:
			continue
		var a := tri[i] - offset
		var m := tri[i+1] - offset
		var c := tri[i+2] - offset
		# A área projetada no plano inicial é quadrática na carga.
		# Verificar o mínimo do intervalo inteiro, inclusive entre quadros.
		var u := rest[m] - rest[a]
		var edge := rest[c] - rest[a]
		var du := dent[m] - dent[a] - u
		var dv := dent[c] - dent[a] - edge
		var ref := u.cross(edge)
		var linear := ref.dot(du.cross(edge) + u.cross(dv))
		var quadratic := ref.dot(du.cross(dv))
		var t := clampf(-linear / (2.*quadratic),0.,1.) if quadratic > 0. else 1.
		if ref.length_squared() + t * (linear + t*quadratic) <= 0.:
			inverted += 1
	_check(sides, "Lado incorreto do punho")
	_check(fixed < .00001, "Punho deslocado")
	_check(deepest*cm > .38 and deepest*cm < .50, "Afundamento")
	_check(rim*cm > .04 and rim*cm < .12, "Expansão lateral")
	_check(inverted == 0,"Triângulos invertidos")
	print("Lado %d · %d pontos · recuo máximo %.2f mm · borda %.2f mm · inversões %d" % [s,count,deepest*cm*10.,rim*cm*10.,inverted])


func _motion(r: Rig2D) -> void:
	var last := 0.
	for i in 31:
		r.hand_far = Vector3.ZERO
		r.hand_near = Vector3(0.,0.,i/30.)
		var response := MmaGlove.response(r)
		_check(response.y == 0. and response.x >= last and response.x <= 1.,"Carga progressiva")
		last = response.x
	_check(is_equal_approx(last,1.),"Saturação")
	var hit := {"hit":true,"dmg":.56}
	for hz: int in [30,60,120]:
		for i in range(-6,24):
			var p := .4 + float(i)/hz
			var force := FightStage2D._contact_load(hit,p,.4)
			r.hand_near = Vector3(0.,0.,force)
			r.hand_far = Vector3(.12,0.,force*.15)
			var normal := MmaGlove.response(r)
			var near := r.hand_near
			r.hand_near = r.hand_far
			r.hand_far = near
			r.dir = -1.
			_check(normal == MmaGlove.response(r),"Espelho de reprise")
			r.dir = 1.
			if p < .35 or p > .55:
				_check(normal.x == 0. and normal.y == 0., "Espuma fora do contato")
	r.hand_near = Vector3(.96,0.,.25)
	r.hand_far = Vector3(0.,0.,.25)
	var mat := MmaGlove.response(r)
	_check(mat.x < .45*mat.y and mat.z < mat.w,"Apoio de palma")


## Confere também o valor efetivamente entregue ao material no palco,
## com um jab bloqueado e um direto que encontra o rosto.
func _punches(w: GameWorld) -> void:
	var a := FighterGenerator.make(w,"M77",76.,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",76.,28,false,"USA")
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	stage.intro = false
	stage.time_scale = 1.
	stage.size = Vector2(960,540)
	var view := FightView3D.new()
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	view.set_process(false)
	stage.set_process(false)
	await process_frame
	for side in 2:
		var beat := {"type":"golpe","r":1,"t":float(side+1),"side":side,"pos":"solto",
			"g":"","top":-1,"cage":false,"dist":1,"k":"jab" if side==0 else "direto",
			"z":"head","hit":side==1,"def":"block" if side==0 else "","dmg":.75}
		stage.add_beat(beat)
		var peak := Vector2.ZERO
		for t in 60:
			stage._process(1./60.)
			view._process(1./60.)
			for i in 2:
				var m: ShaderMaterial = view._figs[i].body.glove_mat
				var seen: Vector4 = m.get_shader_parameter("padding")
				_check(seen == MmaGlove.response(stage.rigs[i]),"Pressão na mão errada")
				peak[i] = maxf(peak[i],maxf(seen.x,seen.y))
		_check(peak[side] > .65,"Golpe sem pressão")
		_check(peak[1-side] > .4 if side==0 else peak[1-side] == 0.,"Pressão na defesa")
		print("Contato de ",beat.k," · atacante e defensor ",peak[side]," / ",peak[1-side])
	view.queue_free()
	await process_frame


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 145
	_check(GloveShader.get_shader_uniform_list().any(func(x): return x.name == "padding"),"Uniforme das luvas")
	for division: String in ["F57","M77","M120"]:
		var f := FighterGenerator.make(w,division,76.,28,false,"BRA")
		var rig := Rig2D.from_fighter(w,f,1.)
		var group := Node3D.new()
		var body := Human3D.make(rig,group)
		var found := false
		for mesh: MeshInstance3D in body._skinned:
			if mesh.material_override == body.glove_mat:
				found = true
				for s in 2:
					_fist(body,mesh.mesh.surface_get_arrays(0),s)
		_check(found,"Malha das luvas")
		_motion(rig)
		group.free()
	await _punches(w)
	print("Couro das luvas · %d verificações · %d falhas" % [checks,failed])
	quit(int(failed > 0))
