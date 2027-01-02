extends RefCounted
## Um módulo de serralheria por painel. Eixo Z local positivo aponta para fora.
## Painéis idênticos compartilham a malha, e o recorte da lente é o da própria grade.
const LINER := Color("#0C0D10")
const LEATHER := Color("#17191D")
const STEEL := Color("#6E7176")
const EDGE := Color("#2C2F34")
## Vão do portão entre os eixos dos batentes: a passagem livre fica com 3 pés (91 cm).
const GATE := 3.0 * ArenaBowl.FOOT * ArenaBowl.METER + .25
## Meia largura da espuma do poste (22 cm de face, como nos quadros de transmissão) e raio do tubo de cima.
const POST := .43
const TUBE := .334
## Quanto cada seção se aproxima de um quadrado: a face reta é o lugar do patrocínio.
const SQUARE := {true: .62, false: .34}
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


func _door(height: float, tone: Color, ajar := false) -> void:
	# Dobradiças e trinco ficam do lado de fora. O lado de dentro só tem espuma.
	for sign_x: float in [-1.,1.]:
		var x := GATE*.5*sign_x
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
	var latch := Vector3(GATE*.5+.17,height*.47,.22)
	_piece(latch,Vector3(.54,.56,.2),STEEL)
	_piece(latch+Vector3(.21,0.,.12),Vector3(.71,.12,.12),LINER)
	_append(_bolt,latch+Vector3(.54,0.,.13),Vector3(.17,.24,.17),EDGE,Basis(Vector3.RIGHT,PI*.5))
	_piece(latch+Vector3(0.,-.14,.14),Vector3(.21,.075,.04),tone)
	if not ajar:
		_piece(Vector3(0.,.20,-.02),Vector3(GATE+.13,.10,.15),LEATHER)


## Com `ajar` o miolo do painel fica livre: é a passagem de um portão aberto (`doorway`).
func mesh_for(width: float, height: float, gate: bool, tone: Color, ajar := false) -> ArrayMesh:
	var key := [width,height,gate,tone,ajar]
	if _meshes.has(key):
		return _meshes[key]
	_batch = SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := maxi(6,roundi(width/1.15))
	for i in n:
		var x := width*((i+.5)/n-.5)
		if ajar and absf(x)<GATE*.5+.1:
			continue
		# Presilhas sobre a tela, e a aba que envolve o cabo superior.
		_piece(Vector3(x,.17,-.02),Vector3(.07,.20,.11),LINER)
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
		if ajar:
			for run: Vector2 in flanks(width):
				_piece(Vector3((run.x+run.y)*.5,.06+s*.045,-.03),Vector3(run.y-run.x,.03,.10),EDGE if s>0 else LINER)
		else:
			_piece(Vector3(0,.06+s*.045,-.03),Vector3(width,.03,.10),EDGE if s>0 else LINER)
	if gate:
		_door(height,tone,ajar)
	_batch.index()
	var surface := _batch.commit()
	_meshes[key] = surface
	return surface


func install(view: FightView3D, wall: Array, a: float, distance: float, width: float, gate: bool) -> void:
	var mesh := mesh_for(width,FightView3D.FENCE_H,gate,view._org.lightened(.13))
	var module := view._add(mesh,_material,Vector3(sin(a),0.,cos(a))*distance,a)
	module.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wall.append(module)


## Os dois trechos do painel ao lado da passagem do portão, em x.
static func flanks(width: float) -> Array[Vector2]:
	return [Vector2(-width*.5,-GATE*.5),Vector2(GATE*.5,width*.5)]


## O portão aberto, do lado do corredor. No octógono a porta sai inteira de entre os batentes e leva junto a tela, a
## espuma de cima e o rodapé: por cima de quem entra não passa nada. `wall` é o painel fechado (tela e espuma), que some
## enquanto este aparece. Devolve a raiz e a folha, que gira para a passarela pela dobradiça.
func doorway(view: FightView3D, wall: Array, foot: Array, width: float, detailed: bool) -> Array:
	var height := FightView3D.FENCE_H
	var net: MeshInstance3D = wall[0]
	var root := Node3D.new()
	root.position = Vector3(net.position.x,0.,net.position.z)
	root.rotation.y = net.rotation.y
	view._venue.add_child(root)
	var leaf := Node3D.new()
	leaf.position.x = -GATE*.5
	root.add_child(leaf)
	var runs := flanks(width)
	runs.append(Vector2(-GATE*.5,GATE*.5))
	for i in runs.size():
		var run := runs[i]
		var host := leaf if i==2 else root
		var mid := (run.x+run.y)*.5+(GATE*.5 if i==2 else 0.)
		var size := run.y-run.x
		var screen := view._add(_net(run,width,height),net.material_override,Vector3(GATE*.5 if i==2 else 0.,0.,0.),0.,host)
		screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var skin: ShaderMaterial = (wall[1] as MeshInstance3D).material_override.duplicate()
		skin.set_shader_parameter("length_ratio",8.*size/width)
		skin.set_shader_parameter("bands",maxf(1.,roundf(4.*size/width)))
		var rail := view._add(pad(size,true,detailed),skin,Vector3(mid,height+.2,0.),0.,host)
		rail.rotate_object_local(Vector3.FORWARD,PI*.5)
		for part: MeshInstance3D in foot:
			var block := (part.mesh as BoxMesh).duplicate() as BoxMesh
			block.size.x = size
			view._add(block,part.material_override,Vector3(mid,part.position.y,FightView3D.SILL),0.,host)
	var tone := view._org.lightened(.13)
	var frame := view._add(mesh_for(width,height,true,tone,true),_material,Vector3.ZERO,0.,root)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view._add(_leaf(height,tone),_material,Vector3.ZERO,0.,leaf)
	return [root,leaf]


## Pedaço da tela com os losangos no mesmo lugar do painel inteiro.
func _net(run: Vector2, width: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(run.x,height),Vector2(run.y,height),Vector2(run.y,0.),Vector2(run.x,height),Vector2(run.y,0.),Vector2(run.x,0.)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(corner.x/width+.5,1.-corner.y/height))
		st.add_vertex(Vector3(corner.x,corner.y,0.))
	return st.commit()


## Quadro da folha: montantes com espuma por dentro, travessa no meio e a chapa do trinco na ponta que abre.
func _leaf(height: float, tone: Color) -> ArrayMesh:
	_batch = SurfaceTool.new()
	_batch.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [.27,GATE-.27]:
		_piece(Vector3(x,height*.5,.06),Vector3(.15,height-.3,.15),LINER)
		_piece(Vector3(x,height*.5,-.05),Vector3(.13,height-.5,.09),LEATHER)
	_piece(Vector3(GATE*.5,height*.47,.09),Vector3(GATE-.5,.13,.1),LINER)
	_piece(Vector3(GATE*.5,.20,-.01),Vector3(GATE-.3,.10,.14),LEATHER)
	_piece(Vector3(GATE-.33,height*.47,.17),Vector3(.33,.5,.07),STEEL)
	_piece(Vector3(GATE-.33,height*.47-.13,.215),Vector3(.19,.07,.03),tone)
	_batch.index()
	return _batch.commit()


## Seção de quatro faces e cantos redondos: a inscrição assenta na face de dentro, reta.
## Os dois modos usam a mesma largura útil e a mesma altura de proteção.
## A malha se repete em toda a arena, inclusive o mapa de tangentes.
static func pad(height: float, rail: bool, detailed: bool) -> ArrayMesh:
	var radial := (16 if detailed else 12) if rail else (24 if detailed else 12)
	var radius := TUBE if rail else POST
	var flat: float = SQUARE[rail]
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
			var section := axis.sign()*Vector2(pow(absf(axis.x),flat),pow(absf(axis.y),flat))
			axis = axis.sign()*Vector2(pow(absf(axis.x),2.-flat),pow(absf(axis.y),2.-flat))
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
			section = section.sign()*Vector2(pow(absf(section.x),flat),pow(absf(section.y),flat))
			st.set_uv(section*.027+Vector2(.5,.5))
			st.set_normal(Vector3.UP*side)
			st.add_vertex(Vector3(section.x*.81*radius,side*height*.5,section.y*.81*radius))
			if j<radial:
				st.add_index(start+radial)
				st.add_index(start+j)
				st.add_index(start+((j+1)%radial))
	st.generate_tangents()
	return st.commit()
