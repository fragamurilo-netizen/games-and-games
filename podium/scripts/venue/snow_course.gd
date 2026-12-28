extends RefCounted
## Montanha gerada a partir do mesmo perfil usado na simulação. Só as portas
## mudam entre baterias. Bosque, arquibancada e pista permanecem na memória.
const Line = preload("res://scripts/sports/winter_line.gd")
const RED := Color("#ee213e")
const BLUE := Color("#0247cc")
const ICE := Color("#c4daed")

var course: Line
var half_width := 0.0
var snow: ShaderMaterial
var rng := RandomNumberGenerator.new()
var flags: Node3D
var flex: Array[Node3D] = []
var flex_t := 0.0
var touched := -1


func build(w: Node3D, path: Line) -> void:
	course = path
	half_width = Line.LANE * 2.0 if course.board else course.limit + 0.5
	rng.seed = 9707 if course.board else 1597
	Stage.sky(w, "manha" if course.board else "dia", -48.0)
	_slope(w)
	_ridges(w)
	_trees(w)
	_fences(w)
	_arena(w)
	set_gates(w, path)


func _terrain(x: float, s: float) -> Vector3:
	var outside := maxf(0, absf(x) - half_width)
	var bank := smoothstep(0, 3.0, outside) * (0.56 + 0.12 * sin(s * 0.92))
	bank += outside * (0.21 + 0.099 * sin(x * 0.095 + s * 0.054) + 0.08 * cos(s * 0.15))
	bank *= smoothstep(0, 28, course.finish - s)
	return course.point(s, x, bank)


func _slope(w: Node3D) -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/snow.gdshader")
	snow = m
	m.set_shader_parameter("pista", half_width)
	m.set_shader_parameter("paralela", course.board)
	m.set_shader_parameter("chegada", course.finish)
	var b := Build.new()
	var v := half_width
	var xs := [-520.0, -170.0, -80.0, -45.0, -v-15, -v-6, -v-3, -v-1, -v, v, v+1, v+3, v+6, v+15, 45.0, 80.0, 170.0, 520.0]
	var near := -30.0
	while near < course.finish + 100.0:
		var far := near + (2.0 if near < course.finish - 20 else 1.0)
		for j in xs.size() - 1:
			var x: float = xs[j]
			var z: float = xs[j+1]
			var a := _terrain(x, near)
			var c := _terrain(z, near)
			var d := _terrain(z, far)
			var e := _terrain(x, far)
			if absf(x) <= v and absf(z) <= v:
				var n := Vector3(0, 1, -course.gradient(near)).normalized()
				var f := Vector3(0, 1, -course.gradient(far)).normalized()
				b._trin(a,n,c,n,d,f)
				b._trin(d,f,e,f,a,n)
			else:
				b.quad(a, e, d, c)
		near = far
	b.quad(Vector3(-520,0,-near), Vector3(-520,0,-near-460), Vector3(520,0,-near-460), Vector3(520,0,-near))
	w.add_child(b.node(m, false))


func _ridges(w: Node3D) -> void:
	# A serra começa atrás da arquibancada, numa malha contínua. Aumentar a
	# resolução no vale à frente mantém a linha do horizonte e as encostas suaves.
	var field := FastNoiseLite.new()
	field.seed = 6193
	field.frequency = 0.009
	field.fractal_octaves = 5
	field.fractal_gain = 0.52
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := 257
	var rows := 85
	for j in rows:
		var v := float(j)/(rows-1)
		var dist := 58.0 + v*735.0
		for i in cols:
			var u := float(i)/(cols-1)*2.0-1.0
			var x := 945.0*u*(0.52+0.48*absf(u))
			var width := x * 0.015
			var wall := 0.34 + 0.58 * smoothstep(12.0,380.0,absf(x))
			var peak := 52.0 + 173.0*wall + 48.0*sin(width*0.91) + 21.0*cos(width*1.67)
			var relief := field.get_noise_2d(x,dist*0.68)
			var cleft := absf(field.get_noise_2d(x+432.0,dist-340.0))
			var y := smoothstep(0.04,0.83,v)*(peak+relief*94.0-cleft*55.0)
			y += sin(v*PI*4.7+width*0.7)*v*18.0 + relief*23.0 * smoothstep(0,0.24,v)
			y -= 168.0*smoothstep(0.88,1.0,v)
			mesh.add_vertex(Vector3(x,y-0.62,-course.finish-dist))
			if j and i:
				var idx := j*cols+i
				for index: int in [idx-cols-1,idx-1,idx,idx,idx-cols,idx-cols-1]:
					mesh.add_index(index)
	mesh.generate_normals()
	var hills := MeshInstance3D.new()
	hills.mesh = mesh.commit()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/snow_peak.gdshader")
	hills.material_override = m
	hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	w.add_child(hills)


func _sprig(pine: Build, start: Vector3, tip: Vector3, breadth: float, green: Color, snow: float) -> void:
	# Cada ramo desce pelo próprio peso e abre dois ombros abaixo do dorso.
	var axis := tip - start
	var side := axis.cross(Vector3.UP).normalized() * breadth
	var crown := start.lerp(tip,0.47) + Vector3.UP*breadth*0.26
	var base := crown - Vector3.UP*breadth*0.91
	var up := Vector3.UP
	var normal := Vector3(axis.x,0.6,axis.z).normalized()
	for sign_x: float in [-1.0,1.0]:
		var flank := base + side * sign_x
		var n := (normal + side.normalized() * (sign_x*0.7)).normalized()
		pine.color(green)
		pine._trin(start,normal,crown,normal,flank,n)
		pine._trin(crown,normal,tip,n,flank,n)
		pine._trin(start,Vector3.DOWN,flank,Vector3.DOWN,tip,Vector3.DOWN)
		if snow > 0.01:
			var layer := up * (breadth*0.17)
			var cap := flank.lerp(crown, 1.0-snow)
			var end := tip.lerp(crown, 0.12)
			pine.color(Color("#b1c9db").lerp(ICE,snow))
			pine._trin(start+layer,up,cap+layer,n,crown+layer,normal)
			pine._trin(crown+layer,normal,cap+layer,n,end+layer,normal)
			pine._trin(cap+layer,n,cap,n,end+layer,n)


func _fir(variation: int) -> ArrayMesh:
	var pine := Build.new()
	pine.color("#574841").cyl(Vector3(0,-0.42,0),Vector3(0,4.86,0),0.081,8)
	var green := Color("#285343").lerp(Color("#2f565c"),float(variation)*0.45)
	for j in 12:
		var radius := (1.26 - j*0.094)*(0.96 + 0.10 * variation)
		var y := 0.98+j*0.359
		for k in 7:
			var t := TAU*(k/7.0 + j*0.187 + rng.randf_range(0,0.058))
			var outward := Vector3(cos(t),0,sin(t))
			var origin := Vector3(0,y + rng.randf_range(-0.09,0.11),0)
			var end := origin + outward*radius*rng.randf_range(0.79,1.09)
			end.y -= radius*rng.randf_range(0.18,0.48)
			var cover := rng.randf_range(0.47,0.94) if rng.randf() > 0.33 else 0.0
			var needles := green.lightened(rng.randf_range(0.0,0.09))
			_sprig(pine,origin,end,radius*0.31,needles,cover)
			# A ponta dos galhos se divide antes da última queda de neve.
			for sign_x: float in [-1.0,1.0]:
				var fork := origin.lerp(end,0.59)
				var tip := fork + outward.rotated(Vector3.UP,sign_x*0.59)*radius*0.47
				tip.y -= rng.randf_range(0.08,0.26) * radius
				_sprig(pine,fork,tip,0.14*radius,needles,0.0)
	return pine.mesh()


func _trees(w: Node3D) -> void:
	# Agrupar por trecho para o motor descartar árvores que ficaram para trás.
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.87
	for variation in 3:
		var mesh := _fir(variation)
		var section := -22.0
		while section < course.finish + 150.0:
			var batch := MultiMesh.new()
			batch.transform_format = MultiMesh.TRANSFORM_3D
			batch.mesh = mesh
			batch.instance_count = 37 if Gfx.at(Gfx.ALTA) else 24
			for i in batch.instance_count:
				var s := rng.randf_range(section,section+69.0)
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var off := 16.0 if s >= course.finish - 21 and s < course.finish + 46 else 2.8
				var x := (half_width + off + pow(rng.randf(),1.40)*68.0) * side
				var sc := rng.randf_range(0.78,2.08)
				var basis := Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(sc,sc*rng.randf_range(0.81,1.18),sc))
				batch.set_instance_transform(i,Transform3D(basis,_terrain(x,s)-Vector3.UP*0.34))
			var group := MultiMeshInstance3D.new()
			group.multimesh = batch
			group.material_override = material
			group.visibility_range_end = 360.0
			w.add_child(group)
			section += 69.0


func _fences(w: Node3D) -> void:
	var b := Build.new()
	for side: float in [-1.0,1.0]:
		var x := side * (half_width + 0.08)
		var prev := Vector3.ZERO
		for j in ceili((course.finish + 38.0) / 3.0):
			var s := -3.0 + j*3.0
			var p := course.point(s,x)
			b.color("#b63138").cyl(p,p+Vector3.UP*1.29,0.032,6)
			if j > 0:
				for level in 5:
					var h := Vector3.UP * (0.16 + level * 0.264)
					b.color("#dc3e39" if level < 4 else "#f06c37")
					b.beam(prev+h,p+h,0.018,0.023,Vector3.UP,0)
				for k in 6:
					var base := p.lerp(prev,k/6.0)
					b.beam(base + Vector3.UP*0.16,base+Vector3.UP*1.21,0.01,0.016,Vector3.BACK,0)
			prev = p
	w.add_child(b.node(null,false))


func _arena(w: Node3D) -> void:
	var end := course.finish
	var off := half_width + 1.5
	Venues.arch(w, Transform3D(Basis.IDENTITY,course.point(end)), "CHEGADA", off * 2.0, Hud.CORAL)
	var b := Build.new()
	b.color(RED).box(course.point(end,0,0.014),Vector3(half_width*2,0.02,0.24),Basis.IDENTITY,0.0)
	for side: float in [-1.0,1.0]:
		var a := course.point(end + 21.0 - 18*side,off*side)
		var d := course.point(end + 21.0 + 18*side,off*side)
		Stage.stand(w,a,d,8,{"base":0.45,"seed":7})
		Stage.boards(w,d,a)
		var x := (off-1.2)*side
		b.color(Hud.NAVY).cyl(Vector3(x,0,-end+1.5),Vector3(x,7.9,-end+1.5),0.073)
		b.color(Hud.TEAL).rbox(Vector3(x,6.42,-end+1.5),Vector3(1.1,3.2,0.08),0.035)
	# Células de tempo laterais nos dois lados da largada, sem travessa na câmera.
	for lane: float in ([-Line.LANE, Line.LANE] if course.board else [0.0]):
		var col := RED if lane < 0 else BLUE
		var root := course.point(0,lane)
		b.color(col).box(root,Vector3(2.8,0.044,0.08))
		for side: float in [-1.0,1.0]:
			var post := root + Vector3(1.38*side,0,0)
			b.color(Hud.NAVY).rbox(post+Vector3.UP*0.85,Vector3(0.18,1.8,0.23),0.045)
			b.color(col).rbox(post+Vector3.UP*1.18,Vector3(0.23,0.66,0.25),0.035)
			b.color(ICE).cyl(post+Vector3.UP,post+Vector3.UP-Vector3(0.36*side,0,0),0.022)
	w.add_child(b.node())


func blue(index: int, lane: float) -> bool:
	if course.board:
		return lane > 0.0
	return course.discipline != "descida" and index % 2 != 0


## Um perfil com cerca de uma amostra por metro. A tinta acompanha o
## traçado inclusive quando a segunda descida espelha as portas.
func _dye() -> void:
	if not course.panels or snow == null or not Sport.draw_anim:
		return
	var count := ceili(course.finish) + 1
	var profile := Image.create(count, 1, false, Image.FORMAT_RGF)
	var index := 0
	var a := Vector3(0, 0, course.gates[0].z)
	var b := course.gates[0]
	for pixel in count:
		var d := course.finish * pixel / (count - 1)
		if d > b.x:
			index += 1
			a = b
			b = course.gates[index] if index < course.gates.size() else Vector3(course.finish, 0, a.z)
		var center := lerpf(a.y, b.y, smoothstep(a.x, b.x, d))
		var width := lerpf(a.z, b.z, smoothstep(a.x, b.x, d))
		profile.set_pixel(pixel, 0, Color(center, width + 1.65, 0, 1))
	snow.set_shader_parameter("profile", ImageTexture.create_from_image(profile))
	snow.set_shader_parameter("dye", true)


func set_gates(w: Node3D, path: Line) -> void:
	course = path
	_dye()
	if flags != null:
		flags.queue_free()
	flags = Node3D.new()
	w.add_child(flags)
	flex.clear()
	touched = -1
	for i in course.gates.size():
		var g := course.gates[i]
		for lane: float in ([-Line.LANE, Line.LANE] if course.board else [0.0]):
			var col := BLUE if blue(i, lane) else RED
			for side: float in [-1.0,1.0]:
				var b := Build.new()
				b.color(col,0.38).cyl(Vector3.DOWN*0.1,Vector3.UP*1.79,0.023,9)
				b.color(ICE).cyl(Vector3.UP*0.98,Vector3.UP*1.07,0.024,9)
				b.color(Hud.NAVY).cyl(Vector3.ZERO,Vector3.UP*0.15,0.035,9)
				if course.panels:
					var second := Vector3(side * 0.86, 0.0, 0.0)
					b.color(col, 0.42).cyl(second, second + Vector3.UP * 1.79, 0.023, 8)
					b.color(col, 0.87).box(second * 0.5 + Vector3.UP * 1.25, Vector3(0.86, 0.61, 0.015))
					b.color(ICE).box(second * 0.5 + Vector3.UP * 1.04, Vector3(0.86, 0.035, 0.018))
				elif course.board and side == signf(g.y):
					# Painel triangular orientado para fora da passagem.
					var foot := Vector3(0,0.53,0)
					var peak := Vector3(0,1.65,0)
					var flag := Vector3(side*0.81,0.53,0)
					b.color(col,0.88).tri(foot,peak,flag)
					b.tri(foot,flag,peak)
					b.color(ICE).beam(flag,peak,0.014,0.023)
					b.color(col).cyl(Vector3(flag.x,0,0),flag,0.018,8)
				var pole := b.node()
				pole.position = course.point(g.x, lane + g.y + side * g.z)
				flags.add_child(pole)
				flex.append(pole)


func contact(index: int, lane: float, left: bool) -> void:
	if touched >= 0:
		flex[touched].rotation.x = 0.0
	touched = index * (4 if course.board else 2) + (2 if lane > 0 else 0) + (0 if left else 1)
	flex_t = 0.0


func tick(dt: float) -> void:
	if touched < 0:
		return
	flex_t += dt
	flex[touched].rotation.x = -sin(flex_t*17.0) * exp(-flex_t*6.7) * 1.68
	if flex_t > 0.9:
		flex[touched].rotation.x = 0.0
		touched = -1
