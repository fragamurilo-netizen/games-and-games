extends Node3D
## Frente local +Z. A cabine não tem corpo visível no seu interior.
const WIDTH := 0.552
const DEPTH := 0.49
const VIEW := Vector3(-0.955,1.33,2.745)
const LOOK := Vector3(-0.245,1.19,0.07)
var _occupant := ""
var _allowed: Array[String] = []
var _frost: ShaderMaterial
var _water: MultiMeshInstance3D
var _starts := PackedVector3Array()
var _steam: MultiMeshInstance3D
var _clothes: MeshInstance3D
var _elapsed := 0.0
var _built := false
var _brass: Material
var _frame: Material
var _teak: Material
var _cloth: Material
var _cream: Material
const JETS := 31
const SECTIONS := 4
const CLOUDS := 14
const NOZZLE := Vector3(0.044, 2.305, -0.052)

# Vidro opaco mesmo no detalhe mais baixo, sem leitura do fundo da tela.
# A sombra é só um gradiente em movimento no próprio material. Não existe
# malha de pessoa, textura de pele ou transparência para contornar no box.
const FROST := """
shader_type spatial;
render_mode cull_disabled;
uniform float seconds = 0.0;
uniform float occupied = 0.0;
varying vec3 point;

float seed(vec2 c) {
	vec3 p = fract(vec3(c.xyx) * vec3(.1031,.1030,.0973));
	p += dot(p,p.yzx+33.33);
	return fract((p.x + p.y) * p.z);
}

float soft(vec2 p,vec2 center,vec2 radius) {
	return 1.0 - smoothstep(.24,1.44,length((p-center) / radius));
}

void vertex() {
	point = VERTEX;
}

void fragment() {
	bool side = abs(point.x) > 0.535;
	vec2 p = vec2(side ? point.z : point.x, point.y);
	float grain = seed(floor(p * 455.0));
	float rib = sin(p.x * 285.6);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)),0.0,1.0),2.7);
	float reflection = 0.04 * sin(p.x * 9.6 + p.y * 0.52) + 0.018 * rib + 0.11 * fresnel;
	float fog = 0.0;
	float wet = 0.0;
	float shade = 0.0;
	if (occupied > 0.5) {
		float t = seconds;
		// Uma mancha de cabeça e ombros se move bem atrás da condensação.
		float sway = sin(t * 1.48) * .048 + sin(t * .69) * .035;
		float tilt = sin(t * 1.95) * .022;
		vec2 drift = vec2(.04 + sway,1.64 + tilt);
		p.x += .008 * rib + .007 * sin(p.y * 47.0 + t);
		float head = soft(p,drift,vec2(.143,.18));
		float shoulders = soft(p,drift - vec2(.012,.365),vec2(.289,.344));
		float steam = sin(p.y * 8.0 - t * 2.0 + 1.6 * sin(p.x * 5.0 + t));
		fog = (0.064 + steam * .017) * smoothstep(.13,1.36,p.y);
		shade = max(head * .61,shoulders * .50) * smoothstep(.74,1.35,p.y);
		shade *= side ? .34 : .92;
		shade += soft(p,drift - vec2(.016,.2),vec2(.097,.19)) * .16;
		// Gotas de condensação com velocidades e alturas de partida distintas.
		vec2 cell = p * vec2(44.,7.);
		float track = seed(vec2(floor(cell.x),3.9));
		cell.y += track * 9. + t * (.21 + .49 * track);
		float key = seed(floor(cell));
		vec2 uv = fract(cell)-.5;
		uv.x += (key-.5) * .6;
		float drop = length(uv * vec2(5.3,17.));
		float trail = (1.0-smoothstep(.02,.076,abs(uv.x))) * smoothstep(.0,.06,uv.y) * (1.-smoothstep(.14,.45,uv.y));
		wet = (1. - smoothstep(.3,1.0,drop) + .52 * trail) * smoothstep(.43,.96,key);
	}
	vec3 glass = mix(vec3(.16,.335,.346),vec3(.47,.658,.63),smoothstep(.035,1.93,p.y));
	glass += vec3(reflection + .045*(grain-.5) + fog);
	glass = mix(glass,vec3(.048,.13,.149),shade);
	glass += vec3(.16 * wet);
	ALBEDO = glass;
	ROUGHNESS = clamp(.49 + .07 * grain - .34 * wet - .065 * rib, .12, .71);
	SPECULAR = .52;
	EMISSION = glass * .095;
}
"""


func build(home: HomeSim) -> void:
	if _built:
		return
	for part: Dictionary in home.layout.furniture:
		if part.recipe == "chuveiro":
			transform = part.xf
			_built = true
			break
	if not _built:
		return
	if int(home.boss_look.get("idade",40)) >= 22:
		_allowed.append("boss")
	var partner := home.member("conjuge")
	if int(partner.get("idade", 0)) >= 22:
		_allowed.append(partner.id)
	_frame = Mats.painted(Color("29383b"), 0.31, 0.63)
	_brass = Mats.painted(Color("dfa76b"), 0.28, 0.64)
	_teak = Mats.surface("nogueira_movel")
	_cloth = Mats.surface("tecido_azul_petroleo")
	_cream = Mats.surface({"p":"tecido","a":"#fbf1d8","b":"#e4d8bf","r":0.89,"s":3.5})
	_frost = ShaderMaterial.new()
	_frost.shader = Shader.new()
	_frost.shader.code = FROST
	var batch := MeshBatch.new()
	_tile(batch)
	_cabin(batch)
	_hardware(batch)
	_linen(batch)
	_mesh(batch, "Box")
	_layers()
	_flow()
	_mist()


func camera_transform() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, VIEW).looking_at(LOOK, Vector3.UP)


func contains(world_point: Vector3, margin := 0.10) -> bool:
	var p := to_local(world_point)
	var bench := absf(p.x + 0.956) < 0.284 + margin and absf(p.z - 0.222) < 0.237 + margin
	return (bench and p.y < 0.74 + margin) or (absf(p.x) < WIDTH + margin and absf(p.z) < DEPTH + margin)


func outside(world_point: Vector3, margin := 0.10) -> Vector3:
	if not contains(world_point, margin):
		return world_point
	var p := to_local(world_point)
	# A frente é a única saída que serve também a quem estiver entre a
	# banqueta e a parede. Sair pela lateral levaria direto ao vaso.
	p.z = DEPTH + margin + 0.001
	return to_global(p)


func active() -> bool:
	return not _occupant.is_empty()


func advance(dt: float, occupant: String) -> void:
	if not _built:
		return
	var next := occupant if occupant in _allowed else ""
	if next != _occupant:
		_occupant = next
		_elapsed = 0.0
		for node in [_clothes, _steam, _water]:
			node.visible = active()
		_frost.set_shader_parameter("occupied", float(active()))
	elif not active() or dt <= 0:
		return
	if not active():
		return
	_elapsed += maxf(0.0, dt)
	_frost.set_shader_parameter("seconds", _elapsed)
	_spray(_elapsed)
	_vapor(_elapsed)


func _mesh(m: MeshBatch, id: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = id
	node.mesh = m.commit()
	add_child(node)
	return node


func _at(x: float, y: float, z: float, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(x,y,z))


func _pipe(m: MeshBatch, path: PackedVector3Array, r: float, mat: Material) -> void:
	var radii := PackedFloat32Array()
	radii.resize(path.size())
	radii.fill(r)
	m.tube(path, radii, mat, Color.WHITE, 12)


func _tile(m: MeshBatch) -> void:
	var grout := Mats.painted(Color("b1bbb2"),0.81)
	var glaze := Mats.vertex_colored(0.265)
	var tiles := [Color("457d7a"),Color("3c7374"),Color("497c79"),Color("4b807f"),Color("538782")]
	# O rejunte deixa uma junta real entre as peças chanfradas.
	m.box_at(Vector3(-0.426,1.35,-0.493), Vector3(1.96,2.695,0.020), grout)
	m.box_at(Vector3(0.586,1.35,0.332), Vector3(0.020,2.695,1.65), grout)
	for y in 12:
		for i in 20:
			var side := i >= 11
			var tile := _at(0.569, 0.1125 + y * 0.225, -0.391 + (i-11)*0.182, -PI/2) if side else _at(-1.318+i*0.178,0.1125+y*0.225,-0.478)
			m.rbox(tile, Vector3(0.178 if side else 0.174,0.221,0.013),0.0037,glaze,tiles[(y*11+i*i+2*i+y*i) % tiles.size()],1)
	m.box_at(Vector3(-1.414,1.35,-0.469), Vector3(0.012,2.698,0.023), _brass)
	m.box_at(Vector3(0.566,1.35,1.170),Vector3(0.024,2.698,0.013),_brass)
	m.rbox(_at(0,0.048,0),Vector3(1.136,0.091,1.026),0.024,Mats.surface("porcelanato_banheiro"))
	m.box_at(Vector3(0,0.094,-0.366), Vector3(0.63,0.004,0.071), _frame)
	for i in 26:
		m.box_at(Vector3(-0.301+i*0.024,0.097,-0.366),Vector3(0.016,0.002,0.055),_brass)


func _cabin(m: MeshBatch) -> void:
	var clear := Mats.glass(Color(0.65,0.83,0.84),0.14)
	for y in [0.097,1.958,2.433]:
		m.rbox(_at(0,y,0.49),Vector3(1.136,0.034,0.038),0.006,_frame)
		m.rbox(_at(-0.552,y,0),Vector3(0.038,0.034,1.0),0.006,_frame)
	for x in [-0.552,0.552]:
		m.box_at(Vector3(x,1.255,0.49),Vector3(0.033,2.36,0.038),_frame)
	m.box_at(Vector3(-0.552,1.255,-0.453),Vector3(0.034,2.36,0.038),_frame)
	m.box_at(Vector3(0,1.027,0.49),Vector3(1.092,1.856,0.012),_frost)
	m.box_at(Vector3(-0.552,1.027,0.015),Vector3(0.012,1.855,0.94),_frost)
	m.box_at(Vector3(0,2.192,0.49),Vector3(1.088,0.452,0.008),clear)
	m.box_at(Vector3(-0.552,2.192,0.015),Vector3(0.008,0.452,0.938),clear)
	m.box_at(Vector3(0.212,1.027,0.495),Vector3(0.014,1.852,0.015),_frame)
	for h in [0.349, 1.718]:
		m.rbox(_at(-0.508,h,0.508),Vector3(0.082,0.073,0.024),0.005,_brass)
	for h in [0.88,1.26]:
		_pipe(m,[Vector3(0.139,h,0.485),Vector3(0.139,h,0.568)],0.015,_brass)
	m.cyl(_at(0.139,0.848,0.568),0.014,0.014,0.445,_brass)
	for h in [0.845,1.29]:
		m.cyl(_at(0.139,h,0.568),0.015,0.015,0.006,_frame)


func _hardware(m: MeshBatch) -> void:
	var pipe := NOZZLE + Vector3.UP * 0.063
	_pipe(m,[Vector3(pipe.x,pipe.y,-0.48),pipe + Vector3.FORWARD * 0.03,pipe,NOZZLE],0.017,_brass)
	m.cyl(Transform3D(Basis.IDENTITY,NOZZLE),0.176,0.172,0.025,_brass,Color.WHITE,36)
	m.cyl(Transform3D(Basis.IDENTITY,NOZZLE-Vector3.UP*0.004),0.164,0.164,0.006,_frame,Color.WHITE,36)
	for i in JETS:
		_starts.append(_hole(i))
		m.cyl(Transform3D(Basis.IDENTITY,_starts[i]-Vector3.UP*0.009),0.004,0.005,0.006,_cream,Color.WHITE,6)
	m.cyl(_at(0.045,1.068,-0.423),0.014,0.014,1.297,_brass)
	for x in [-0.078,0.168]:
		_pipe(m,[Vector3(x,1.068,-0.47),Vector3(x,1.068,-0.414)],0.03,_brass)
	_pipe(m,[Vector3(-0.125,1.068,-0.414),Vector3(0.211,1.068,-0.414)],0.038,_frame)
	m.rbox(_at(0.39,1.46,-0.392),Vector3(0.295,0.028,0.151),0.008,_frame)
	for i in 3:
		var height := 0.12 + i * 0.027
		var xf := _at(0.301+i*0.084,1.474,-0.398)
		m.cyl(xf,0.032,0.034,height,_cream if i==1 else _brass)
		xf.origin.y += height
		m.cyl(xf,0.034,0.020,0.025,_cream if i==1 else _brass)
		xf.origin.y += 0.025
		m.cyl(xf,0.017,0.017,0.026,_frame)


func _linen(m: MeshBatch) -> void:
	# Banqueta de madeira e toalha no lado seco, fora da passagem da porta.
	for x in [-1.164,-0.745]:
		for z in [0.062,0.381]:
			m.cyl(_at(x,0,z),0.019,0.025,0.453,_teak)
	for i in 6:
		m.rbox(_at(-0.956,0.457,0.026+0.078*i), Vector3(0.566,0.044,0.068),0.009,_teak)
	m.rbox(_at(-0.956,0.527,0.227),Vector3(0.445,0.095,0.307),0.032,_cream)
	for x in [-1.10,-1.06]:
		m.box_at(Vector3(x,0.527,0.381),Vector3(0.021,0.054,0.003),_cloth)
	for x in [-1.298,-0.672]:
		_pipe(m,[Vector3(x,1.873,-0.47),Vector3(x,1.873,-0.345)],0.015,_brass)
	_pipe(m,[Vector3(-1.32,1.874,-0.345),Vector3(-0.649,1.874,-0.345)],0.017,_brass)
	# A toalha dobra sobre a haste e tem vincos de profundidades diferentes.
	var rings := []
	for row in 15:
		var arc := PackedVector3Array()
		var t := row / 14.0
		var y := 1.876 - 0.81*t
		for i in 27:
			var x := -1.228 + i*0.0187
			var z := -0.313 + t * 0.02 + sin(i*0.81 + t*0.66) * (0.011 + 0.009*t)
			arc.append(Vector3(x,y+sin(i*0.56)*0.009*t,z))
		rings.append(arc)
	m.loft(rings,_cream,false,false,Color.WHITE,[], Vector3.BACK)
	for row in [11,12]:
		var edge: PackedVector3Array = rings[row]
		_pipe(m,edge,0.006,_cloth)
	m.rbox(_at(-0.985,1.57,-0.360),Vector3(0.487,0.661,0.05),0.019,_cream)
	m.rbox(_at(-0.985,1.875,-0.339),Vector3(0.488,0.045,0.061),0.022,_cream)
	m.rbox(_at(-0.045,0.018,0.935),Vector3(1.179,0.026,0.582),0.011,_cloth)
	for z in [0.709,0.735,1.146,1.170]:
		m.box_at(Vector3(-0.045,0.032,z),Vector3(1.15,0.002,0.012),_cream)


func _layers() -> void:
	var m := MeshBatch.new()
	var copper := Mats.surface("tecido_terracota")
	var denim := Mats.surface("tecido_grafite")
	m.rbox(_at(-0.959,0.606,0.222,0.031),Vector3(0.402,0.064,0.297),0.026,denim)
	m.rbox(_at(-0.938,0.667,0.209,-0.067),Vector3(0.354,0.059,0.259),0.024,copper)
	m.rbox(_at(-1.049,0.703,0.214,0.19),Vector3(0.096,0.032,0.22),0.014,copper)
	m.rbox(_at(-0.826,0.702,0.207,-0.19),Vector3(0.098,0.028,0.22),0.01,copper)
	for i in 3:
		m.cyl(_at(-0.956,0.696,0.115+i*0.054),0.005,0.005,0.003,_cream,Color.WHITE,8)
	_clothes = _mesh(m, "FoldedClothes")
	_clothes.hide()


func _batch(shape: Mesh, id: String, count: int) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = shape
	batch.instance_count = count
	var node := MultiMeshInstance3D.new()
	node.name = id
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.multimesh = batch
	node.hide()
	add_child(node)
	return node


func _flow() -> void:
	var drop := CylinderMesh.new()
	drop.radial_segments = 5
	drop.rings = 0
	drop.height = 1.0
	drop.top_radius = 0.0033
	drop.bottom_radius = 0.00198
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = mat
	_water = _batch(drop,"Water",JETS * SECTIONS)
	for i in JETS:
		for j in SECTIONS:
			_water.multimesh.set_instance_color(i*SECTIONS+j,Color(0.84,0.967,1.0,0.69 + 0.30 * cos(i*1.7+j)))


func _hole(i: int) -> Vector3:
	var arc := i * 2.399963
	return NOZZLE + Vector3(cos(arc),0,sin(arc)) * sqrt(float(i)/JETS) * 0.151


func _jet_at(i: int, j: int, t: float) -> Transform3D:
	# A água ganha velocidade na queda e o leque se abre abaixo da ducha.
	var start := _starts[i]
	var drift := (start - NOZZLE) * 0.76
	var distance := start.y - 0.099
	var p := fposmod(t * 1.735 + i * 0.3819 + float(j) / SECTIONS, 1.0)
	var q := minf(1.0,p + 0.146 + 0.041 * sin(i + t*6.5))
	var a := start + drift * p - Vector3.UP * distance * (p*0.26 + p*p*0.74)
	var b := start + drift * q - Vector3.UP * distance * (q*0.26 + q*q*0.74)
	var axis := Basis(Quaternion(Vector3.UP,b.direction_to(a)))
	axis.y *= a.distance_to(b)
	return Transform3D(axis,(a+b)*0.5)


func _spray(t: float) -> void:
	var batch := _water.multimesh
	for i in JETS:
		for j in SECTIONS:
			var idx := i * SECTIONS + j
			batch.set_instance_transform(idx, _jet_at(i,j,t))


func _mist() -> void:
	var quad := QuadMesh.new()
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	var fade := GradientTexture2D.new()
	fade.gradient = Gradient.new()
	fade.gradient.offsets = PackedFloat32Array([0,0.49,1])
	fade.gradient.colors = PackedColorArray([Color.WHITE,Color(1,1,1,0.38),Color(1,1,1,0)])
	fade.fill = GradientTexture2D.FILL_RADIAL
	fade.fill_from = Vector2(0.5,0.5)
	fade.fill_to = Vector2(1,0.5)
	mat.albedo_texture = fade
	quad.material = mat
	_steam = _batch(quad,"Steam",CLOUDS)


func _cloud_at(i: int, t: float) -> Transform3D:
	var p := _age(i,t)
	var x := 0.35 * sin(i * 1.21 + p * 1.8)
	var at := Vector3(x,1.72 + p * 0.99,0.2+sin(i*1.84 + p)*0.15)
	var basis := Basis.IDENTITY.scaled(Vector3(1.25,0.72,1.0)*(0.41+0.56*p))
	return Transform3D(basis,at)


func _age(i: int, t: float) -> float:
	return fposmod(t * (0.24 + 0.039 * sin(i)) + i * 0.618, 1.0)


func _vapor(t: float) -> void:
	var batch := _steam.multimesh
	for i in CLOUDS:
		var p := _age(i,t)
		batch.set_instance_transform(i, _cloud_at(i,t))
		batch.set_instance_color(i,Color(0.94,0.98,1.0,0.118 * sin(p*PI)))
