extends MeshInstance3D
## Um molde por tamanho de rede. Vértices guardam coordenadas no pano e
## ângulo da seção transversal. Só as posições dos nós mudam no impacto.
static var _forms := {}
var _v := PackedVector3Array()
var _dir := PackedVector2Array()
var _gauge := PackedVector2Array()
var _index := PackedInt32Array()
var _texture: ImageTexture
var _pixels := Image.new()
var _cols: int
var _rows: int
const SIDES := 6


func setup(panel: MeshInstance3D, w: float, h: float, o: Dictionary) -> void:
	_cols = panel.NU
	_rows = panel.NV
	var hoop: bool = o.get("aro",false)
	var cell := maxf(0.025,float(o.get("cell",0.12)))
	var nx := clampi(roundi(w/cell),1,248)
	var ny := clampi(roundi(h/cell),2,64)
	var edge := clampf(float(o.get("faixa",0.0))/maxf(0.01,h),0.0,0.35)
	var key := Vector4i(nx,ny,roundi(edge*10000.0),int(hoop))
	if not _forms.has(key):
		_weave(nx,ny,edge,hoop)
		var data: Array = []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = _v
		data[Mesh.ARRAY_TEX_UV] = _dir
		data[Mesh.ARRAY_TEX_UV2] = _gauge
		data[Mesh.ARRAY_INDEX] = _index
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		_forms[key] = m
		_v.clear()
		_dir.clear()
		_gauge.clear()
		_index.clear()
	mesh = _forms[key]
	custom_aabb = panel.custom_aabb
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/net_rope.gdshader")
	_texture = ImageTexture.create_from_image(_image(panel.P))
	mat.set_shader_parameter("knots",_texture)
	mat.set_shader_parameter("grid",Vector2(_cols,_rows))
	mat.set_shader_parameter("gauge",0.0036 if hoop else (0.00225 if edge > 0.0 else 0.00295))
	mat.set_shader_parameter("yarn",o.get("cor",Color(0.94,0.96,0.98)))
	material_override = mat
	# dos níveis altos para cima os fios são tubos de verdade também na câmera do jogo
	var distance: float = Gfx.pick([12.0, 18.0, 26.0, 46.0, 70.0]) * (0.85 if hoop else 1.0)
	visibility_range_end = distance
	panel.visibility_range_begin = distance
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED if Gfx.at(Gfx.ULTRA) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _image(p: PackedVector3Array) -> Image:
	# Os nós são vetores XYZ. Na GPU de quatro canais, entregar o formato
	# final evita a cópia de compatibilidade e o aviso a cada atualização.
	_pixels.set_data(_cols,_rows,false,Image.FORMAT_RGBF,p.to_byte_array())
	_pixels.convert(Image.FORMAT_RGBAF)
	return _pixels


func sync(p: PackedVector3Array) -> void:
	_texture.update(_image(p))


func _weave(nx: int, ny: int, edge: float, hoop: bool) -> void:
	if hoop:
		# Cada gomo liga dois ganchos a uma coluna de nós em losango.
		for row in 6:
			var y := row/6.0
			var z := (row+1.0)/6.0
			for side: float in [0.0,1.0]:
				_cord(Vector2(side if row%2==0 else 0.5,y),Vector2(0.5 if row%2==0 else side,z),3,1.26 if row<2 else 0.91,side*2.0-1.0)
		_cord(Vector2.ZERO,Vector2.RIGHT,5,1.5,0)
		return
	for i in nx+1:
		var x := float(i)/nx
		_cord(Vector2(x,edge),Vector2(x,1),ny,1.47 if i==0 or i==nx else 1.0,1)
	for j in ny+1:
		var y := lerpf(edge,1.0,float(j)/ny)
		_cord(Vector2(0,y),Vector2(1,y),nx,1.65 if j==0 or j==ny else 1.0,-1)
	if edge > 0:
		_cord(Vector2.ZERO,Vector2.RIGHT,nx,1.35,0)
		for face: int in 2:
			var start := _v.size()
			for i in nx+1:
				for top: float in [0.0,edge]:
					_v.append(Vector3(float(i)/nx,top,PI*face))
					_dir.append(Vector2.RIGHT)
					_gauge.append(Vector2(-1.0,0))
				if i < nx:
					var a := start+2*i
					_index.append_array([a,a+1,a+2,a+1,a+3,a+2])


func _cord(a: Vector2, b: Vector2, n: int, radius: float, depth: float) -> void:
	var direction := (b-a).normalized()
	for i in n+1:
		var u := a.lerp(b,float(i)/n)
		var base := _v.size()
		for j in SIDES:
			_v.append(Vector3(u.x,u.y,TAU*j/SIDES))
			_dir.append(direction)
			_gauge.append(Vector2(radius,depth))
			if i < n:
				var k := base+j
				var next := base+(j+1)%SIDES
				_index.append_array([k,next,k+SIDES,next,next+SIDES,k+SIDES])
