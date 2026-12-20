extends RefCounted
## Malhas pequenas em coordenadas locais. Cada expressão usa dois estados
## da mesma topologia, interpolados no rosto ou no punho durante o replay.
var points := PackedVector3Array()
var colors := PackedColorArray()
var tris := PackedInt32Array()
var studio := false


func _grid_vertex(p: Vector3, color: Color, stride: int, i: int, k: int) -> void:
	var a := points.size()
	points.append(p)
	colors.append(color)
	if i > 0 and k > 0:
		tris.append_array([a - stride - 1, a - stride, a, a - stride - 1, a, a - 1])


func _surface(norm: Vector3 = Vector3.ZERO) -> Array:
	var normals := PackedVector3Array()
	normals.resize(points.size())
	if norm != Vector3.ZERO:
		normals.fill(norm)
	else:
		for i in range(0, tris.size(), 3):
			var a := tris[i]
			var b := tris[i+1]
			var c := tris[i+2]
			var face := (points[a] - points[c]).cross(points[a] - points[b])
			normals[a] += face
			normals[b] += face
			normals[c] += face
		for i in normals.size():
			normals[i] = normals[i].normalized() if normals[i].length_squared() > 1e-15 else Vector3.RIGHT
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = tris
	points = PackedVector3Array()
	colors = PackedColorArray()
	tris = PackedInt32Array()
	return arrays


func _morph(base: Array, other: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = other[Mesh.ARRAY_VERTEX]
	shape[Mesh.ARRAY_NORMAL] = other[Mesh.ARRAY_NORMAL]
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("flex")
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base, [shape])
	return mesh


## Canto interno mais baixo, curva da pálpebra superior e íris recortada
## pela abertura. Ao piscar, as duas bordas se encontram no mesmo arco.
func eye(r: Rig2D, side: float) -> ArrayMesh:
	var width := clampf(float(r.face.get("eye_w",0.23)) * 0.322,0.061,0.087)
	var opening := clampf(float(r.face.get("eye_h",0.108)) * 0.263,0.019,0.033)
	var tilt := clampf(float(r.face.get("eye_tilt",0.0)) * 0.152,-0.008,0.012)
	var skin := Body3D.skin_tone(r.skin)
	var wet := Color("#F4EADD").lerp(skin,0.052)
	if studio:
		wet = wet.lerp(skin,.371)
		opening *= .853
		width *= .949
	var cover := float(r.face.get("hooded",false))
	var edge := clampf(float(r.face.get("limbal",0.56)),0.12,1.0)
	var lash := float(r.face.get("lash_heavy",0.0))
	var opposite := int(r.face.get("hetero",0)) == 1 and side == float(r.face.get("hetero_side",-1.0))
	var iris_col: Color = r.face.get("eye_b",r.eye_col) if opposite else r.eye_col
	var inner: Color = r.face.get("eye_in",iris_col)
	var ring := float(r.face.get("eye_ring",0.0))
	var droop := float(r.face.get("aging",0.0))*0.003
	var crease := 0.041-0.008*cover-0.006*float(r.face.get("monolid",false))
	var lashes := r.hair.darkened(0.56).lerp(Color("#291914"),0.44)
	var states := []
	for shut in 2:
		for i in 9:
			var t := float(i) / 8.0
			for j in 17:
				var u := (j - 8.0) / 8.0
				var arc := pow(maxf(0.0, 1.0 - u*u), 0.83)
				var upper := opening * arc * (0.896 - 0.086*cover - 0.148 * u)
				var lower := -opening * arc * (0.71 + 0.12 * u)
				var y := lerpf(lower, upper, t) if shut == 0 else lower + t * 0.002
				var light := wet.darkened(0.273 * t*t + 0.215 * absf(u))
				var distance := Vector2(u * width + (0.006 if studio else .002), y - 0.005).length()
				# Luz difusa da lona na metade inferior e reflexo da
				# luminária no quadrante superior, sob a pálpebra.
				var iris := iris_col.lightened(0.17*(1.0-t)).darkened(0.38*t*t)
				iris = iris.lerp(inner,ring*(1.0-smoothstep(0.012,0.022,distance)))
				iris = iris.lerp(Color("#100A08"),(0.59+0.407*edge)*smoothstep(0.019,0.027,distance))
				light = light.lerp(iris, 1.0 - smoothstep(0.028,0.034,distance))
				if distance < 0.014:
					light = Color("#090B14")
				if i == 5 and j in [6,7]:
					light = light.lerp(Color("#F4FEFF"),(.67 if studio else 1.) if j == 7 else 0.29)
				elif i == 2 and j == 9:
					light = light.lightened(0.29)
				if i >= 7:
					light = lashes.lerp(skin,.269 if studio else .0)
					y += ((0.0062+0.0026*lash)*arc+0.002) if i == 8 else 0.0
				elif i == 0:
					light = skin.darkened(.316 if studio else .472)
					y -= 0.004 * arc
				_grid_vertex(Vector3(0.008*arc-0.016*u*u-0.006*u,y+tilt*u,width*side*u),light,17,i,j)
		# A sombra da prega fica na pele. Os dois arcos seguem o
		# piscar da íris até o contato com a pálpebra inferior.
		for lid in 2:
			for row in 5:
				var v := float(row)/4.0
				for j in 17:
					var u := (float(j)-8.0)/8.0
					var arc := pow(maxf(0.0,1.0-u*u),0.83)
					var lower := -opening*arc*(0.71+0.12*u)
					var upper := opening*arc*(0.896-0.086*cover-0.148*u)
					var x := 0.009*arc-0.016*u*u-0.006*u
					var y := lower-0.003*arc
					var pigment := skin
					if lid == 0:
						y = (lower+0.002 if shut == 1 else upper)+0.004*arc
						y = lerpf(y,(crease-0.011*u)*arc,v)
						x += v*(0.018*arc-0.011*u)-0.037*v*v*v
						pigment = skin.darkened([0.53,0.204,0.134,0.319,0.074][row])
					else:
						y -= v*(0.019+droop)*arc
						x -= v*(0.013+0.012*u)
						pigment = skin.darkened([0.347,0.141,0.069,0.157,0.045][row])
					_grid_vertex(Vector3(x,y+tilt*u,width*side*u),pigment,17,row,j)
		states.append(_surface(Vector3.RIGHT))
	return _morph(states[0], states[1])


## Sobrancelha curva e afilada, com movimento independente ao receber o golpe.
func brow(r: Rig2D, side: float) -> ArrayMesh:
	var thickness := clampf(float(r.face.get("brow_t",0.062)) * 0.251,0.012,0.024)*(0.784 if r.fem else 1.0)
	var pigment: Color = r.face.get("brow_col",r.hair)
	var color := pigment.darkened(0.21).lerp(Color("#1F1420"),0.424)
	var slope := clampf(float(r.face.get("brow_tilt",0.014))*0.336,-0.011,0.017)
	var rise := clampf(float(r.face.get("brow_arch",0.028))*0.48,0.008,0.029)
	var span := clampf(float(r.face.get("brow_len",0.46))*0.241,0.081,0.118)
	var slit := int(r.face.get("brow_slit",0))
	var cut := (side > 0.0 and slit % 10 > 0) or (side < 0.0 and slit >= 10)
	var rough := Body3D.skin_tone(r.skin).darkened(0.155)
	if studio:
		thickness = .005+.397*thickness
		color = color.lerp(rough,.17)
		span *= 1.07
	var gap := clampf((float(r.face.get("brow_gap",0.192))-0.192)*0.231,-0.009,0.011)
	for i in 4:
		var t := i / 3.0
		for j in 13:
			var u := (j-6.0) / 6.0
			var arch := 1.0-0.67*u*u-0.251*absf(u-0.319)
			var curve := rise*arch+u*(0.009+0.007*float(r.fem)+slope)+gap-0.009*smoothstep(0.38,1.0,u)
			var w := thickness*(0.971-0.392*u)*(1.0-pow(absf(u),4)*0.93)
			if studio:
				w *= .926+.073*sin(16.*u+side)+.042*cos(29.*u)
			var p := Vector3(-0.052*u*u+0.003*sin(t*PI)-0.024*u,curve+(t*2.0-1.0)*w,side*span*u)
			if cut and j == 9:
				_grid_vertex(p,rough,13,i,j)
				continue
			var fringe := 0.27*t*t + 0.164*pow(absf(u),3.0)
			var strand := color.lightened(0.054 * (t + sin(j * 4.1)))
			_grid_vertex(p, strand.lerp(rough,fringe), 13, i, j)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _surface(Vector3.RIGHT))
	return mesh


## O arco do lábio desce com o maxilar e os cantos ficam apoiados na face.
func mouth(r: Rig2D) -> ArrayMesh:
	var skin := Body3D.skin_tone(r.skin)
	var lip := skin.lerp(Color("#7C2B26"),0.418 if r.fem else 0.279)
	var tint: Color = r.face.get("lip_tint",lip)
	lip = lip.lerp(tint,float(r.face.get("lip_tint_k",0.0))*0.86)
	var gloss := float(r.face.get("lip_gloss",0.0))
	var asym := clampf(float(r.face.get("lip_asym",0.0)),-0.068,0.068)
	var cupid_k := float(r.face.get("bow",0.57))
	var corners := clampf(float(r.face.get("corner",0.0))*0.029,-0.014,0.014)
	var half := clampf(float(r.face.get("mouth_w",0.314)) * 0.414,0.102,0.161)
	var lower := clampf(float(r.face.get("lip_l",0.06)) * 0.45,0.016,0.04)
	var upper := clampf(float(r.face.get("lip_u",0.05)) * 0.422,0.011,0.033)
	if studio:
		lower *= 1.22
		upper *= 1.235
		lip = lip.lerp(Color("#994C49"),.28)
	var states := []
	for open in 2:
		for i in 10:
			for j in 17:
				var u := (j-8.0)/8.0
				var k := 1.0-u*u
				var cupid := (0.001+0.006*cupid_k)*cos(8.5*u)*k
				var y := (corners-0.004)*u*u + (0.002+0.047*asym)*sin(3*u)
				var x := (-0.044 if studio else -0.047)*u*u-0.003
				var ink := lip
				var gap := (0.0044 + open * 0.029) * k
				if studio:
					gap *= .65
				match i:
					0:
						y -= lower * k + gap
						x -= 0.012
						ink = skin.darkened(0.25)
					1:
						y -= lower * k * 0.48 + gap
						x += 0.017 * k
						ink = lip.lightened((.096 if studio else .138)+.129*gloss)
					2:
						y -= gap + 0.005 * k
						x += 0.011 * k
					3,4:
						y += (-gap if i == 3 else gap * 0.29)
						x += 0.008 * k
						ink = Color("#230F18").lerp(lip,.293 if studio else 0.)
					5,6:
						y += gap * (0.34 if i == 5 else 0.47)
						x += 0.009 * k
						ink = Color("#917665") if absf(u) < 0.63 and open else Color("#411F1D")
					7:
						y += gap * 0.51 + 0.003 * k
						x += 0.011 * k
						ink = lip.darkened(0.37)
					8:
						y += upper * k * 0.64 + gap * 0.5 - cupid
						x += 0.016 * k
						ink = lip.darkened(0.214)
					9:
						y += upper * k + gap * 0.52 - cupid
						x -= 0.011
						ink = skin.darkened(0.09)
				_grid_vertex(Vector3(x,y,half*u),ink,17,i,j)
		states.append(_surface(Vector3.RIGHT))
	return _morph(states[0],states[1])


## Tubo longitudinal. A seção acompanha a curva do tendão ou da espuma.
func _tube(path: PackedVector3Array, radii: Array, shades: Array, sides: int = 8, square: float = 1.0) -> void:
	for i in path.size():
		var tangent := (path[mini(path.size()-1, i+1)] - path[maxi(0,i-1)]).normalized()
		var x := tangent.cross(Vector3.BACK).normalized()
		var z := x.cross(tangent).normalized()
		var c: Color = shades[mini(i,shades.size()-1)]
		var w: Vector2 = radii[i]
		for k in sides + 1:
			var angle := TAU * (k % sides) / sides
			var a := cos(angle)
			var b := sin(angle)
			var u := signf(a) * pow(absf(a),square) * w.x
			var v := signf(b) * pow(absf(b),square) * w.y
			var spot := path[i] + x * u + z * v
			_grid_vertex(spot, c.darkened(0.19 * maxf(0.0,-a)), sides+1, i, k)


## Almofada com as quatro divisões do dorso e falanges parcialmente
## expostas. A segunda forma abre os dedos para a pegada no clinch.
func mitt(r: Rig2D, side: float) -> ArrayMesh:
	var leather := r.glove
	var skin := Body3D.skin_tone(r.skin)
	var states := []
	for opened in 2:
		var flex := float(opened)
		var shell := PackedVector3Array([
			Vector3(0,-0.06,0), Vector3(0,0.013,0), Vector3(0.028,0.128,0),
			Vector3(0.056,0.23,0), Vector3(0.078,0.347,0), Vector3(0.067,0.416,0),
			Vector3(0.052,0.449,0),Vector3(0.034,0.463,0)])
		for i in range(3,8):
			shell[i].x += 0.034 * flex
			shell[i].y -= 0.006 * (i - 3) * flex
		var edge := leather.lightened(0.045)
		_tube(shell, [Vector2(0.129,0.136),Vector2(0.137,0.157),Vector2(0.129,0.182),
			Vector2(0.132,0.211),Vector2(0.114,0.202),Vector2(0.102,0.182),Vector2(0.059,0.149),Vector2(0.003,0.039)],
			[leather,leather,edge,edge,leather.lightened(0.071),edge,leather,leather.darkened(0.3)],16,0.674)
		for finger in 4:
			var lane := (float(finger)-1.5)*side
			var offset := Vector3(0,0,lane*0.091)
			var y := 0.331 - 0.009 * pow(float(finger)-1.0,2.0)
			var root := offset + Vector3(0.041 + 0.035 * flex, y, 0)
			var span := 0.136 - 0.011 * absf(finger-1.0)
			var knuckle := root + Vector3(-0.147 + 0.101 * flex,0.023 + span * flex,0.013 * lane * flex)
			var middle := knuckle + Vector3(-0.034 - 0.032 * flex,-0.078 + 0.167 * flex,0.015 * lane * flex)
			var tip := middle + Vector3(0.05 - 0.113 * flex,-0.075 + 0.117 * flex,0.011 * lane * flex)
			var pad := offset + Vector3(0.119 + 0.018 * flex,0.181,0)
			var strip := Vector2.ONE * (0.05 - 0.002 * finger)
			var dark := skin.darkened(0.31)
			_tube([pad, root.lerp(pad,0.48) + Vector3.RIGHT*0.065, root, root.lerp(knuckle,0.3), root.lerp(knuckle,0.45),
				knuckle, knuckle.lerp(middle,0.24), middle, middle.lerp(tip,0.72), tip],
				[strip*0.76,strip*1.17,strip*1.28,strip*1.15,strip,strip*0.99,strip*0.86,strip*0.93,strip*0.79,strip*0.09],
				[leather,edge,edge,leather.darkened(0.45),dark,skin,dark,skin,skin,dark])
			# Costuras paralelas que se separam no alto da luva.
			if finger < 3:
				var seam := offset + Vector3(0,0,side*0.046)
				var w := Vector2.ONE * 0.006
				_tube([seam + Vector3(0.17,0.176,0),seam + Vector3(0.196 + 0.032 * flex,0.316,0),
					seam + Vector3(0.164 + 0.035 * flex,0.392,0)], [w*0.5,w,w*0.3], [leather.darkened(0.83)],5)
		var thumb := Vector3(-0.129 - flex*0.081,0.19,side*(0.129+0.084*flex))
		var nail := thumb + Vector3(-0.038,0.073,-side*0.104)
		var cap := Vector2.ONE * 0.059
		_tube([Vector3(-0.04,0.022,side*0.097),Vector3(-0.065,0.13,side*0.148),thumb,thumb.lerp(nail,0.34),thumb.lerp(nail,0.77),nail],
			[cap,cap*1.13,cap,cap*0.81,cap*0.71,cap*0.13],[leather,edge,leather,skin.darkened(0.26),skin,skin])
		states.append(_surface())
	return _morph(states[0],states[1])


## O elástico fica junto da nuca. A ponta é progressivamente mais leve.
## A inclinação e a oscilação vêm da mesma pose da animação lateral.
func tail(r: Rig2D) -> ArrayMesh:
	var width := clampf(0.077 + float(r.hair_shape.get("side",0.0))*0.149,0.072,0.129)
	var hair := r.hair
	var root := Color("#1B1D28")
	var path := PackedVector3Array([
		Vector3(0,0,0), Vector3(-0.067,0.018,0), Vector3(-0.116,0.007,0),
		Vector3(-0.149,-0.017,0), Vector3(-0.204,-0.076,0), Vector3(-0.242,-0.198,0),
		Vector3(-0.246,-0.376,0), Vector3(-0.215,-0.54,0), Vector3(-0.228,-0.681,0)])
	var w := Vector2.ONE*width
	_tube(path,[w*1.36,w*0.96,w*0.73,w*0.74,w*1.09,w*1.12,w*0.98,w*0.63,w*0.06],
		[hair,hair,root,root,hair.darkened(0.18),hair,hair.lightened(0.027),hair,hair.darkened(0.25)],12)
	for i in 7:
		var a := TAU*float(i)/7.0
		var lane := Vector3(cos(a),0,sin(a))
		var curl := Vector3(sin(a),0,-cos(a))*0.029
		var k := Vector2.ONE*width*0.234
		_tube([path[4] + lane * width * 0.77,path[5] + lane * width,
			path[6]+lane*width*0.92+curl,path[7]+lane*width*0.57+curl*0.5,
			path[8]+lane*width*0.41+Vector3.DOWN*0.056*sin(a*2.0)],
			[k*0.27,k*0.96,k,k*0.71,k*0.072],[hair.lightened(0.022*(1+sin(a)))],5)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_surface())
	return mesh


## A nuca segue a curvatura do crânio. O cabelo solto afina em mechas,
## com variação de comprimento e de brilho determinada pelo próprio corte.
func nape(r: Rig2D) -> ArrayMesh:
	var hs := r.hair_shape
	var length := clampf(float(hs.get("back",0.2)),0.2,1.0)
	var width := clampf(float(hs.get("side",0.08)),0.02,0.21)
	var curls := bool(hs.get("curly",false))
	var braid := bool(hs.get("strands",false))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.face.get("hair_seed",0))
	var count := 13 if braid else 17
	for i in count:
		var u := 2.0 * i / (count-1) - 1.0
		var a := u * (0.99 + width * 1.77)
		var depth := Vector3(-cos(a),0.0,sin(a))
		var across := Vector3(sin(a),0.0,cos(a))
		var fringe := rng.randf_range(0.87,1.07) * (1.0 - 0.22 * u*u)
		var bottom := (0.195 + length * 0.79) * fringe
		var wave := rng.randf_range(-PI, PI)
		var path := PackedVector3Array()
		var sizes := []
		var tints := []
		var tint := r.hair.darkened(rng.randf_range(0.0,0.19))
		var radius := 0.042 if braid else 0.055
		for j in 9:
			var v := j / 8.0
			var y := lerpf(0.185, -bottom,v)
			var d := 0.39 + width*0.56 + 0.033*sin(v*PI)
			d -= 0.081 * u*u + 0.108 * (1.0-smoothstep(0.0,0.32,v))
			d -= 0.056 * smoothstep(0.54,1.0,v)
			var ripple := sin(wave + v * (14.6 if curls else 4.6))
			var p := Vector3(-0.051, y, 0) + depth * (d + ripple * (0.026 if curls else 0.007))
			p += across * (0.022 * v * cos(wave+v*6.7) + 0.018 * v * u)
			path.append(p)
			var tip := 1.0 - smoothstep(0.78 if braid else 0.55,1.0,v) * 0.92
			sizes.append(Vector2(radius, radius*1.16) * (tip*(1.0 + ripple*0.1)))
			tints.append(tint.lightened(0.021*(ripple+1.0)).darkened(v*0.16))
		_tube(path,sizes,tints,5)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_surface())
	return mesh


## Coque preso pelo lado inferior. As faixas dão a volta na massa
## e voltam para o centro do elástico sem um polo visível no topo.
func knot(r: Rig2D) -> ArrayMesh:
	var curly := bool(r.hair_shape.get("curly",false))
	var woven := String(r._hair_style.get("knot",""))=="woven"
	var n := 48
	var groups := 13 if curly else (9 if woven else 7)
	var seed_ := float(int(r.face.get("hair_seed",5))%31)*0.611
	for j in 15:
		var v := float(j)/14.0
		var arc := v*PI
		for i in n+1:
			var a := TAU*float(i%n)/n
			var spiral := (a+v*1.34+0.094*sin(a*3.0+seed_))*groups
			var pinch := 0.5+0.5*sin(spiral)
			var fold := sin(arc)*(0.94+(0.093 if curly else 0.061)*sin(spiral))
			var wool := 0.049*sin(2.77*arc+11.0*a+seed_) if curly else 0.016*sin(spiral*2.0)
			var radius := maxf(0.001,fold+sin(arc)*wool)
			var level := -0.84*cos(arc)-smoothstep(0.81,1.0,v)*0.26+0.054*fold*cos(spiral)
			var point := Vector3(cos(a)*radius,level,sin(a)*radius*0.94)
			var tone := r.hair.darkened(0.28*(1.0-pinch)).lightened(0.042*pinch*v)
			_grid_vertex(point,tone,n+1,j,i)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,_surface())
	return mesh
