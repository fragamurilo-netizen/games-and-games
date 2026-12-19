extends Node3D
## Malha original por perfis transversais, articulada em espaço local (-Z à frente).
## A ficha fornece proporções e pigmentos. Animação é só apresentação.
var _pelvis := Node3D.new()
var _chest := Node3D.new()
var _head := Node3D.new()
var arms: Array[Node3D] = []
var elbows: Array[Node3D] = []
var legs: Array[Node3D] = []
var knees: Array[Node3D] = []
var _cache := {}
var _lead := 0
var _body_h := 1.0
var _stance := 0.0
var _lean := 0.0
var _lift := 0.0
var athlete_id := -1
var face_signature := ""

func _mat(col: Color) -> StandardMaterial3D:
	if not _cache.has(col):
		var m := StandardMaterial3D.new()
		m.albedo_color = col.darkened(0.16)
		m.roughness = 0.85
		m.metallic_specular = 0.16
		_cache[col] = m
	return _cache[col]

func _mesh(parent: Node3D, geometry: Mesh, col: Color, pos: Vector3) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = geometry
	n.material_override = _mat(col)
	parent.add_child(n)
	n.position = pos
	return n

func _oval(parent: Node3D, pos: Vector3, radii: Vector3, col: Color) -> MeshInstance3D:
	var g := SphereMesh.new()
	g.radial_segments = 12
	g.rings = 7
	var n := _mesh(parent,g,col,pos)
	n.scale = radii * 2.0
	return n

func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var j := Node3D.new()
	parent.add_child(j)
	j.position = at
	return j

# (y, largura, profundidade); cada anel compartilha normais com o vizinho.
func _shell(parent: Node3D, rows: Array, col: Color, offset := Vector3.ZERO) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	const N := 16
	for j in rows.size():
		var r: Vector3 = rows[j]
		var lo: Vector3 = rows[maxi(0,j-1)]
		var hi: Vector3 = rows[mini(j+1,rows.size()-1)]
		for i in N:
			var t := TAU * i / N
			verts.append(Vector3(r.y*cos(t),r.x,r.z*sin(t)))
			var tangent := Vector3(-r.y*sin(t),0,r.z*cos(t))
			var up := Vector3((hi.y-lo.y)*cos(t),hi.x-lo.x,(hi.z-lo.z)*sin(t))
			norms.append(up.cross(tangent).normalized())
			if j:
				var a := (j-1)*N+i
				var b := (j-1)*N+(i+1)%N
				idx.append_array(PackedInt32Array([a,b,a+N,b,b+N,a+N]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = idx
	var o := ArrayMesh.new()
	o.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_mesh(parent,o,col,offset)

func build(w: GameWorld, f: Fighter, corner: Color) -> void:
	athlete_id = f.id
	var face := FaceGen.features(f.face_seed, f.eth, w.age_of(f), RealPhotos.model_look(f,w))
	var skin: Color = face.skin
	var hair: Color = face.hair
	var fem := f.sex == "f"
	var shoulder := clampf(0.204 + (f.natural_kg - 72.0)*0.00085,0.18,0.26) * (0.96 if fem else 1.0)
	_body_h = clampf(f.height_cm / 178.0,0.82,1.18)
	scale = Vector3.ONE * _body_h
	var reach := clampf(float(f.reach_cm)/maxf(f.height_cm,1.0),0.91,1.13)
	var kit := corner.darkened(0.57)
	_lead = 1 if f.southpaw else 0
	add_child(_pelvis)
	_pelvis.add_child(_chest)
	_chest.position.y = 0.12
	_chest.add_child(_head)
	_head.position = Vector3(0,0.57,-0.025)
	_shell(_chest,[Vector3(-0.06,0.15,0.116),Vector3(0.05,0.144,0.115),Vector3(0.16,0.165,0.121),Vector3(0.30,shoulder,0.139),Vector3(0.39,shoulder*0.96,0.134),Vector3(0.44,0.13,0.105),Vector3(0.46,0.052,0.057)],skin)
	_shell(_pelvis,[Vector3(-0.13,0.154,0.109),Vector3(-0.045,0.184,0.134),Vector3(0.08,0.157,0.12),Vector3(0.113,0.15,0.112)],kit)
	_shell(_pelvis,[Vector3(0.077,0.16,0.123),Vector3(0.114,0.151,0.115)],corner)
	if fem:
		_shell(_chest,[Vector3(0.228,0.19,0.134),Vector3(0.305,shoulder*1.025,0.146),Vector3(0.365,shoulder,0.143)],kit)
	_oval(_chest,Vector3(0,0.474,0),Vector3(0.066,0.086,0.067),skin)
	var fw := clampf(float(face.fw)/0.219,0.88,1.13)
	_shell(_head,[Vector3(-0.076,0.052*fw,0.061),Vector3(-0.036,0.085*fw,0.081),Vector3(0.042,0.104*fw,0.099),Vector3(0.125,0.102*fw,0.097),Vector3(0.162,0.075,0.072),Vector3(0.177,0.012,0.016)],skin)
	_oval(_head,Vector3(0,0.025,-0.099),Vector3(0.023,0.029,0.02),skin.darkened(0.07))
	for s in [-1.0,1.0]:
		_oval(_head,Vector3(s*0.105,0.044,0.006),Vector3(0.018,0.031,0.019),skin.darkened(0.05))
		_oval(_head,Vector3(s*0.043,0.064,-0.09),Vector3(0.017,0.007,0.009),Color("#2d2427"))
		_oval(_head,Vector3(s*0.046,0.082,-0.089),Vector3(0.028,0.009,0.009),hair)
	_oval(_head,Vector3(0,-0.026,-0.081),Vector3(0.025,0.005,0.006),skin.darkened(0.31))
	if int(face.style) != FaceGen.H_BALD:
		_oval(_head,Vector3(0,0.128,0.009),Vector3(0.106*fw,0.063,0.102),hair)
		if fem or int(face.style) in [FaceGen.H_BUN,FaceGen.H_PONYTAIL]:
			_oval(_head,Vector3(0,0.118,0.10),Vector3(0.063,0.059,0.060),hair)
	if int(face.beard) != FaceGen.B_NONE:
		_shell(_head,[Vector3(-0.083,0.049*fw,0.058),Vector3(-0.047,0.086*fw,0.083),Vector3(-0.013,0.096*fw,0.088)],hair)
	face_signature = str([f.id,skin,hair,face.style,face.beard,fw,_body_h,reach])
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var arm := _joint(_chest,Vector3(s*shoulder,0.362,0))
		arms.append(arm)
		_oval(arm,Vector3(0,-0.074,0),Vector3(0.064,0.093,0.070),skin)
		_shell(arm,[Vector3(-0.254*reach,0.037,0.040),Vector3(-0.176*reach,0.054,0.059),Vector3(-0.122*reach,0.057,0.062),Vector3(-0.072*reach,0.054,0.055)],skin)
		var elbow := _joint(arm,Vector3(0,-0.24*reach,0))
		elbows.append(elbow)
		_shell(elbow,[Vector3(-0.210*reach,0.030,0.035),Vector3(-0.113*reach,0.041,0.041),Vector3(-0.045*reach,0.050,0.049),Vector3(0.023*reach,0.032,0.039)],skin)
		_oval(elbow,Vector3(0,-0.207*reach,0),Vector3(0.047,0.052,0.047),corner)
		_oval(elbow,Vector3(0,-0.264*reach,-0.012),Vector3(0.060,0.069,0.059),Color("#252733"))
		var thigh := _joint(_pelvis,Vector3(s*0.099,-0.038,0))
		legs.append(thigh)
		_oval(thigh,Vector3(0,-0.163,0),Vector3(0.083,0.219,0.093),skin)
		_shell(thigh,[Vector3(-0.204,0.077,0.085),Vector3(-0.180,0.087,0.091),Vector3(-0.100,0.091,0.104),Vector3(0.022,0.087,0.093)],kit)
		_oval(thigh,Vector3(s*0.081,-0.085,0),Vector3(0.011,0.079,0.026),corner)
		var knee := _joint(thigh,Vector3(0,-0.365,0))
		knees.append(knee)
		_shell(knee,[Vector3(-0.356,0.040,0.043),Vector3(-0.276,0.037,0.041),Vector3(-0.174,0.056,0.057),Vector3(-0.089,0.061,0.061),Vector3(-0.004,0.048,0.050),Vector3(0.025,0.033,0.040)],skin,Vector3(0,0,0.007))
		_oval(knee,Vector3(0,-0.351,-0.043),Vector3(0.050,0.042,0.098),skin.darkened(0.035))
	pose(0.0,{},-1,0,0,0,1,false)

func pose(t: float, beat: Dictionary, side: int, wind: float, contact: float, ground: float, ease: float, won: bool) -> void:
	var act := String(beat.get("type",""))
	var key := String(beat.get("k",""))
	var owner := int(beat.get("side",-2)) == side
	var kick := owner and (key.begins_with("chute") or key.contains("joelh"))
	var strike := owner and act in ["golpe","gnp","finta"]
	var clinch := String(beat.get("pos","")) == "clinch"
	var low := ground > 0.1
	var top := int(beat.get("top",-1)) == side
	var reaction := contact if not owner and bool(beat.get("hit",false)) else 0.0
	var rhythm := t*4.4 + (float(athlete_id % 9)*0.47)
	var active := _lead if int(beat.get("ci",0)) % 2 == 0 else 1 - _lead
	var tgt := 0.48 if clinch else 0.14
	_lean = lerpf(_lean,lerpf(tgt, 0.90 if top else -1.36,ground) - reaction*0.17,ease)
	_chest.rotation = Vector3(-_lean, 0.14*sin(rhythm)+wind*0.32*(1.0 if active == 1 else -1.0),0)
	_head.rotation.x = _lean*0.36
	_stance = lerpf(_stance,ground,ease)
	_pelvis.position.y = lerpf(0.79 + 0.016*sin(rhythm*1.7),0.42 if top else 0.19,_stance)
	for k in 2:
		var s := -1.0 if k == 0 else 1.0
		var thrust := wind if strike and not kick and k == active else 0.0
		var raised := wind if strike and kick and k == active else 0.0
		var a := arms[k]
		a.rotation = Vector3(0.48+thrust*1.0 + (0.48 if clinch or low else 0.0) + (2.35 if won else 0.0),
			-s*(0.22+0.28*thrust),s*(0.28 - 0.22*thrust))
		elbows[k].rotation.x = lerpf(1.79,0.13,thrust) - (0.80 if won else 0.0)
		var leg_lift := 0.22 + (0.20 if k == _lead else -0.14) + raised*1.14
		legs[k].rotation = Vector3(lerpf(leg_lift,0.96 if top else 1.34,_stance),s*0.08,s*0.16)
		knees[k].rotation.x = lerpf(-0.36,-1.45,_stance) + raised*0.24

