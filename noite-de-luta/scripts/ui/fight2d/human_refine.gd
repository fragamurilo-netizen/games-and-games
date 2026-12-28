extends RefCounted
## Subdivisão local para os dois lutadores. Uma única tabela de arestas do
## molde serve para todas as massas e alturas. Os pontos novos acompanham
## a pele pelo mesmo esqueleto e pelo mesmo mapa de contração muscular.

static var _guard := Mutex.new()
static var _bones := PackedInt32Array()
static var _weights := PackedFloat32Array()
static var _pairs := PackedInt32Array()
static var _triangles := PackedInt32Array()


static func _middle(a: int, b: int, edges: Dictionary, rest: PackedFloat32Array) -> int:
	var key := mini(a,b) * 65536 + maxi(a,b)
	if edges.has(key):
		return edges[key]
	var y := (rest[4*a+1] + rest[4*b+1]) * .5
	var z := absf(rest[4*a+2] + rest[4*b+2]) * .5
	# Manter a costura com a cabeça, barra do calção e punho da luva.
	var arm := z > 1.88 and z < 3.95 and y > 1.5 and y < 5.64
	var leg := y < -2.86 and y > -7.3
	var index := -1
	var collar := z < 1.24 and y > 5.15 and y < 6.09 and maxf(rest[4*a+1], rest[4*b+1]) < 6.14
	if arm or leg or collar:
		var d := Vector3(rest[4*a]-rest[4*b],rest[4*a+1]-rest[4*b+1],rest[4*a+2]-rest[4*b+2])
		if d.length_squared() > .009:
			index = (rest.size() >> 2) + (_pairs.size() >> 1)
			_pairs.append(a)
			_pairs.append(b)
	edges[key] = index
	return index


static func _plan(src: PackedInt32Array, rest: PackedFloat32Array) -> void:
	var edges := {}
	for i in range(0,src.size(),3):
		var a := src[i]
		var b := src[i+1]
		var c := src[i+2]
		var x := _middle(a,b,edges,rest)
		var y := _middle(b,c,edges,rest)
		var z := _middle(c,a,edges,rest)
		if maxi(maxi(x,y),z) < 0:
			_triangles.append_array([a,b,c])
		elif mini(mini(x,y),z) >= 0:
			_triangles.append_array([a,x,z, x,b,y, z,y,c, x,y,z])
		else:
			# Girar até a primeira aresta partida. As faces dos
			# dois lados usam exatamente o mesmo vértice intermediário.
			while x < 0 or z >= 0:
				var old := a
				a = b
				b = c
				c = old
				old = x
				x = y
				y = z
				z = old
			_triangles.append_array([a,x,c, x,b,c] if y < 0 else [a,x,c, x,b,y, x,y,c])


static func _skin(a: int, b: int, bones: PackedInt32Array, weights: PackedFloat32Array) -> void:
	# Interpolar por identificador de osso, nunca pelo slot no vértice.
	var merged := {}
	for k in 4:
		for offset: int in [a*4+k,b*4+k]:
			var w := weights[offset]
			if w > 0.:
				var bone := bones[offset]
				merged[bone] = float(merged.get(bone,0.)) + w
	var total := 0.
	for k in 4:
		var best := 0
		var high := 0.
		for bone: int in merged:
			var w: float = merged[bone]
			if w > high or w == high and bone < best:
				best = bone
				high = w
		total += high
		bones.append(best)
		weights.append(high)
		merged.erase(best)
	for k in range(weights.size()-4,weights.size()):
		weights[k] /= maxf(total,.0001)


static func refine(arr: Array, unit: float) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var color: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var rest: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	# A topologia e os pesos das articulações vêm do modelo neutro.
	# Apenas posição, normal e atributos da pele variam por atleta.
	_guard.lock()
	if _triangles.is_empty():
		_plan(arr[Mesh.ARRAY_INDEX],rest)
		_bones = arr[Mesh.ARRAY_BONES]
		_weights = arr[Mesh.ARRAY_WEIGHTS]
		for i in range(0,_pairs.size(),2):
			_skin(_pairs[i],_pairs[i+1],_bones,_weights)
	_guard.unlock()
	arr[Mesh.ARRAY_BONES] = _bones
	arr[Mesh.ARRAY_WEIGHTS] = _weights
	for i in range(0,_pairs.size(),2):
		var a := _pairs[i]
		var b := _pairs[i+1]
		var d := v[b] - v[a]
		# Hermite no meio da aresta, tangentes nos planos das extremidades.
		# Limitar o avanço em regiões de dobra, como a fossa do cotovelo.
		var bulge := .125*(n[b]*n[b].dot(d) - n[a]*n[a].dot(d))
		v.append(.5*(v[a]+v[b]) + bulge.limit_length(.024*unit))
		n.append((n[a]+n[b]).normalized())
		uv.append(.5*(uv[a]+uv[b]))
		color.append(color[a].lerp(color[b],.5))
		for k in 4:
			rest.append(.5*(rest[4*a+k]+rest[4*b+k]))
	arr[Mesh.ARRAY_INDEX] = _triangles
