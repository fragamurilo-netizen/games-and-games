extends RefCounted
## Um módulo de serralheria por painel. Eixo Z local positivo aponta para fora.
## Painéis idênticos compartilham a malha, e o recorte da lente é o da própria grade.
const LINER := Color("#111722")
const LEATHER := Color("#222B36")
const STEEL := Color("#76808C")
const EDGE := Color("#414E5E")
var _meshes := {}
var _batch: SurfaceTool
var _part := BoxMesh.new()
var _material := StandardMaterial3D.new()


func _init() -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = .58
	_material.metallic = .12
	_part.size = Vector3.ONE


func _piece(at: Vector3, dims: Vector3, ink: Color, angle := 0.) -> void:
	var tr := Basis(Vector3.FORWARD,angle)
	var arrays := _part.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for id: int in arrays[Mesh.ARRAY_INDEX]:
		_batch.set_normal(tr * norms[id])
		_batch.set_color(ink)
		_batch.add_vertex(at+tr*(verts[id]*dims))


func _door(height: float, tone: Color) -> void:
	# Dobradiças e trinco ficam do lado de fora. O lado de dentro só tem espuma.
	for sign_x: float in [-1.,1.]:
		var x := 2.68*sign_x
		_piece(Vector3(x,height*.5,.12),Vector3(.24,height-.42,.24),LINER)
		_piece(Vector3(x,height*.5,-.051),Vector3(.19,height-.55,.13),LEATHER)
		_piece(Vector3(x-sign_x*.076,height*.5,-.123),Vector3(.023,height-.64,.016),EDGE)
		for h: float in [.17,.49,.83]:
			var y := height*h
			_piece(Vector3(x,y,-.05),Vector3(.25,.18,.19),LINER)
			_piece(Vector3(x,y+.085,-.147),Vector3(.24,.022,.012),EDGE)
			if sign_x<0.:
				_piece(Vector3(x-.14,y,.2),Vector3(.36,.37,.18),STEEL)
				_piece(Vector3(x-.21,y,.2),Vector3(.14,.5,.21),EDGE)
		_piece(Vector3(x,height-.53,-.14),Vector3(.23,.2,.05),tone)
	_piece(Vector3(2.88,3.72,.22),Vector3(.65,.68,.2),STEEL)
	_piece(Vector3(3.13,3.72,.34),Vector3(.86,.13,.12),LINER)
	_piece(Vector3(0.,.59,-.044),Vector3(5.52,.12,.21),LEATHER)


func mesh_for(width: float, height: float, gate: bool, tone: Color) -> ArrayMesh:
	if _meshes.has(gate):
		return _meshes[gate]
	_batch = SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(6,roundi(width/1.15))
	for i in n:
		var x := width*((i+.5)/n-.5)
		# Presilhas sobre a tela, e a aba que envolve o cabo superior.
		_piece(Vector3(x,.58,-.043),Vector3(.083,.43,.09),LINER)
		_piece(Vector3(x,height-.18,-.055),Vector3(.093,.5,.13),LINER)
		_piece(Vector3(x,height-.413,-.13),Vector3(.083,.033,.025),EDGE)
	for s: float in [-1.,1.]:
		var end := s*(width*.5-.73)
		_piece(Vector3(end,height+.19,0.),Vector3(.36,.642,.64),LINER)
		_piece(Vector3(end-s*.14,height+.19,0.),Vector3(.061,.655,.65),tone)
		# Esguio vivo de borracha na junção entre a lona e o rodapé.
		_piece(Vector3(0,.12+s*.09,-.038),Vector3(width,.044,.117),EDGE if s>0 else LINER)
		for j in 3:
			_piece(Vector3(end-s*(j*.32+.31),.32,-.073),Vector3(.18,.26,.024),tone if j!=1 else STEEL,.47*s)
	if gate:
		_door(height,tone)
	_batch.index()
	var surface := _batch.commit()
	_meshes[gate] = surface
	return surface


func install(view: FightView3D, wall: Array, a: float, distance: float, width: float, gate: bool) -> void:
	var mesh := mesh_for(width,FightView3D.FENCE_H,gate,view._org.lightened(.13))
	var module := view._add(mesh,_material,Vector3(sin(a),0.,cos(a))*distance,a)
	module.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.append(module)
