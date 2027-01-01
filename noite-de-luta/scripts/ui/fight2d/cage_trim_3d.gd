extends RefCounted
## Um módulo de serralheria por painel. Eixo Z local positivo aponta para fora.
## Painéis idênticos compartilham a malha, e o recorte da lente é o da própria grade.
const LINER := Color("#0C0D10")
const LEATHER := Color("#17191D")
const STEEL := Color("#6E7176")
const EDGE := Color("#2C2F34")
var _meshes := {}
var _batch: SurfaceTool
var _part := BoxMesh.new()
var _bolt := CylinderMesh.new()
var _material := StandardMaterial3D.new()


func _init() -> void:
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.roughness = .58
	_material.metallic = .12
	_part.size = Vector3.ONE
	_bolt.height = 1.
	_bolt.top_radius = .5
	_bolt.bottom_radius = .5
	_bolt.radial_segments = 8
	_bolt.rings = 0


func _piece(at: Vector3, dims: Vector3, ink: Color, angle := 0.) -> void:
	_append(_part, at, dims, ink, Basis(Vector3.FORWARD,angle))


func _append(shape: PrimitiveMesh, at: Vector3, dims: Vector3, ink: Color, tr := Basis.IDENTITY) -> void:
	var arrays := shape.surface_get_arrays(0)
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
				_append(_bolt,Vector3(x-.21,y,.26),Vector3(.19,.5,.19),EDGE)
				_append(_bolt,Vector3(x-.21,y+.24,.26),Vector3(.14,.073,.14),STEEL)
			# A cabeça de cada pino fica recuada atrás da espuma.
			_append(_bolt,Vector3(x+.14*sign_x,y,.20),Vector3(.11,.16,.11),STEEL,Basis(Vector3.RIGHT,PI*.5))
		_piece(Vector3(x,height-.53,-.14),Vector3(.23,.2,.05),tone)
	_piece(Vector3(2.88,3.72,.22),Vector3(.65,.68,.2),STEEL)
	_piece(Vector3(3.13,3.72,.34),Vector3(.86,.13,.12),LINER)
	_append(_bolt,Vector3(3.53,3.72,.35),Vector3(.19,.24,.19),EDGE,Basis(Vector3.RIGHT,PI*.5))
	_piece(Vector3(2.88,3.56,.36),Vector3(.25,.086,.04),tone)
	_piece(Vector3(0.,.59,-.044),Vector3(5.52,.12,.21),LEATHER)


func mesh_for(width: float, height: float, gate: bool, tone: Color) -> ArrayMesh:
	var key := [width,height,gate,tone]
	if _meshes.has(key):
		return _meshes[key]
	_batch = SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(6,roundi(width/1.15))
	for i in n:
		var x := width*((i+.5)/n-.5)
		# Presilhas sobre a tela, e a aba que envolve o cabo superior.
		_piece(Vector3(x,.58,-.043),Vector3(.083,.43,.09),LINER)
		# A tira sai por trás do rodapé e tensiona a lona na passarela.
		_piece(Vector3(x,.044,.76),Vector3(.145,.062,.85),LINER)
		_piece(Vector3(x,.081,1.08),Vector3(.206,.052,.17),EDGE)
		_piece(Vector3(x,height-.18,-.055),Vector3(.093,.5,.13),LINER)
		_piece(Vector3(x,height-.413,-.13),Vector3(.083,.033,.025),EDGE)
	for s: float in [-1.,1.]:
		var end := s*(width*.5-.73)
		# Abraçadeira de topo e sapata apoiada na plataforma.
		_piece(Vector3(end,.064,.44),Vector3(.65,.1,.82),EDGE)
		_append(_bolt,Vector3(end,.137,.69),Vector3(.14,.081,.14),STEEL)
		_piece(Vector3(end,height+.19,0.),Vector3(.36,.685,.68),LINER)
		_piece(Vector3(end-s*.14,height+.19,0.),Vector3(.034,.695,.69),tone.darkened(.30))
		# Esguio vivo de borracha na junção entre a lona e o rodapé.
		_piece(Vector3(0,.12+s*.09,-.038),Vector3(width,.044,.117),EDGE if s>0 else LINER)
	if gate:
		_door(height,tone)
	_batch.index()
	var surface := _batch.commit()
	_meshes[key] = surface
	return surface


func install(view: FightView3D, wall: Array, a: float, distance: float, width: float, gate: bool) -> void:
	var mesh := mesh_for(width,FightView3D.FENCE_H,gate,view._org.lightened(.13))
	var module := view._add(mesh,_material,Vector3(sin(a),0.,cos(a))*distance,a)
	module.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.append(module)


## Seção oval achatada para que a inscrição assente na frente do poste.
## Os dois modos usam a mesma largura útil e a mesma altura de proteção.
## A malha se repete em toda a arena, inclusive o mapa de tangentes.
static func pad(height: float, rail: bool, detailed: bool) -> ArrayMesh:
	var radial := (16 if detailed else 12) if rail else (24 if detailed else 12)
	var radius := .334 if rail else .64
	var rings: Array[Vector2] = [Vector2(0.,.81), Vector2(.037,.95), Vector2(.094,1.)]
	if detailed:
		for i in range(1,4):
			# A cinta central só existe no tubo. No poste ficaria
			# por baixo da impressão e deformaria a palavra.
			if i == 2 and not rail:
				continue
			var at := height*i*.25
			rings.append(Vector2(at-.151,1.))
			rings.append(Vector2(at-.072,.957))
			rings.append(Vector2(at+.072,.957))
			rings.append(Vector2(at+.151,1.))
	rings.append(Vector2(height-.094,1.))
	rings.append(Vector2(height-.037,.95))
	rings.append(Vector2(height,.81))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rings.size():
		var band := rings[row]
		var slope := rings[min(row+1,rings.size()-1)] - rings[max(0,row-1)]
		var dy := -radius*slope.y/slope.x
		for j in radial+1:
			var turn := TAU*(float(j)/radial-.5)
			var axis := Vector2(sin(turn),-cos(turn))
			var section := axis
			if not rail:
				section = axis.sign()*Vector2(pow(absf(axis.x),.71),pow(absf(axis.y),.71))
				axis = axis.sign()*Vector2(pow(absf(axis.x),1.29),pow(absf(axis.y),1.29))
			st.set_uv(Vector2(float(j)/radial,1.-band.x/height))
			st.set_normal(Vector3(axis.x,dy,axis.y).normalized())
			st.add_vertex(Vector3(section.x*band.y*radius,band.x-height*.5,section.y*band.y*radius))
			if j<radial and row+1<rings.size():
				var start := row*(radial+1)+j
				for offset: int in [0,1,radial+1,1,radial+2,radial+1]:
					st.add_index(start+offset)
	# O remate tem normal vertical e ilha própria para não repuxar a costura.
	for side: float in [-1.,1.]:
		var start := rings.size()*(radial+1)+(radial+1 if side>0. else 0)
		for j in radial+1:
			var t := side*TAU*j/radial
			var section := Vector2(sin(t),-cos(t)) if j<radial else Vector2.ZERO
			if not rail:
				section = section.sign()*Vector2(pow(absf(section.x),.71),pow(absf(section.y),.71))
			st.set_uv(section*.027+Vector2(.5,.5))
			st.set_normal(Vector3.UP*side)
			st.add_vertex(Vector3(section.x*.81*radius,side*height*.5,section.y*.81*radius))
			if j<radial:
				st.add_index(start+radial)
				st.add_index(start+j)
				st.add_index(start+((j+1)%radial))
	st.generate_tangents()
	return st.commit()
