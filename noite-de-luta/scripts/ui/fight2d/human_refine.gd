extends RefCounted
## Subdivisão local para os dois lutadores. Uma única tabela de arestas do
## molde serve para todas as massas e alturas. Os pontos novos acompanham
## a pele pelo mesmo esqueleto e pelo mesmo mapa de contração muscular.

## A tabela de cada parte da malha, montada uma vez com o molde neutro.
class Plan:
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var pairs := PackedInt32Array()
	var triangles := PackedInt32Array()
	var first := 0 # vértices antes da subdivisão
	var rim := {} # beira aberta da malha, onde ela encosta em outra parte


static var _guard := Mutex.new()
static var _plans := {}

## Aresta mais curta que vale partir, em dm ao quadrado.
const SHORT := .009
const DOME := .0144
const FINE := .0025


## A aresta do molde pede um ponto no meio?
static func _wanted(part: String, a: Vector3, b: Vector3) -> bool:
	var y := (a.y + b.y) * .5
	var z := absf(a.z + b.z) * .5
	var size := a.distance_squared_to(b)
	if part == "head":
		# No alto do crânio as faces têm até 4 cm: a cabeça raspada saía com o contorno em retas.
		return size > DOME and (y > 7.55 or (a.x + b.x) * .5 < .95)
	# Manter a costura com a cabeça, barra do calção e punho da luva.
	var arm := z > 1.88 and z < 3.95 and y > 1.5 and y < 5.64
	var leg := y < -2.86 and y > -7.3
	var collar := z < 1.24 and y > 5.15 and y < 6.09 and maxf(a.y, b.y) < 6.14
	# Ombro, trapézio e peito fazem o contorno no plano fechado.
	var yoke := y > 4.05 and y < 6.09 and z <= 1.88 and maxf(a.y, b.y) < 6.14 and size > .0196
	# Dedo fora da luva: faces de meio centímetro já fazem quina no plano fechado.
	var finger := a.x + b.x > 3.9 and y < 2.75 and z > 3.7 and size > FINE
	return (arm or leg or collar) and size > SHORT or yoke or finger


static func _middle(plan: Plan, part: String, a: int, b: int, edges: Dictionary, rest: PackedFloat32Array) -> int:
	var key := mini(a,b) * 65536 + maxi(a,b)
	if edges.has(key):
		return edges[key]
	var pa := Vector3(rest[4*a],rest[4*a+1],rest[4*a+2])
	var pb := Vector3(rest[4*b],rest[4*b+1],rest[4*b+2])
	var index := -1
	if _wanted(part, pa, pb) and not plan.rim.has(_weld(pa, pb)):
		index = plan.first + (plan.pairs.size() >> 1)
		plan.pairs.append(a)
		plan.pairs.append(b)
	edges[key] = index
	return index


## A mesma aresta dos dois lados de uma costura de UV.
static func _weld(a: Vector3, b: Vector3) -> Array:
	var u := Vector3i((a * 4000.).round())
	var v := Vector3i((b * 4000.).round())
	return [u, v] if u < v else [v, u]


## As arestas de uma face só: partir uma delas abriria fresta na emenda com a outra malha.
static func _rim(plan: Plan, src: PackedInt32Array, rest: PackedFloat32Array) -> void:
	var seen := {}
	for i in range(0,src.size(),3):
		for k in 3:
			var a := src[i+k]
			var b := src[i+(k+1)%3]
			var w := _weld(Vector3(rest[4*a],rest[4*a+1],rest[4*a+2]), Vector3(rest[4*b],rest[4*b+1],rest[4*b+2]))
			seen[w] = int(seen.get(w, 0)) + 1
	for w: Array in seen:
		if seen[w] == 1:
			plan.rim[w] = true


static func _split(plan: Plan, part: String, src: PackedInt32Array, rest: PackedFloat32Array) -> PackedInt32Array:
	var edges := {}
	var out := PackedInt32Array()
	for i in range(0,src.size(),3):
		var a := src[i]
		var b := src[i+1]
		var c := src[i+2]
		var x := _middle(plan,part,a,b,edges,rest)
		var y := _middle(plan,part,b,c,edges,rest)
		var z := _middle(plan,part,c,a,edges,rest)
		if maxi(maxi(x,y),z) < 0:
			out.append_array([a,b,c])
		elif mini(mini(x,y),z) >= 0:
			out.append_array([a,x,z, x,b,y, z,y,c, x,y,z])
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
			out.append_array([a,x,c, x,b,c] if y < 0 else [a,x,c, x,b,y, x,y,c])
	return out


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


## `shapes`: as expressões da mesma parte, no formato de `add_surface_from_arrays`.
static func refine(arr: Array, unit: float, part := "body", shapes: Array = []) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var color: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var rest: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	# A topologia e os pesos das articulações vêm do modelo neutro.
	# Apenas posição, normal e atributos da pele variam por atleta.
	# O boxe perde as faces sob as luvas e as botas: cada topologia tem a sua tabela.
	var key := hash([part, v.size(), arr[Mesh.ARRAY_INDEX]])
	_guard.lock()
	var plan: Plan = _plans.get(key)
	if plan == null:
		plan = Plan.new()
		plan.first = v.size()
		plan.bones = (arr[Mesh.ARRAY_BONES] as PackedInt32Array).duplicate()
		plan.weights = (arr[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).duplicate()
		var tri: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var at := rest.duplicate()
		if part == "head":
			_rim(plan, tri, rest)
		for turn in (2 if part == "head" else 1):
			var was := plan.pairs.size()
			tri = _split(plan, part, tri, at)
			for i in range(was,plan.pairs.size(),2):
				_skin(plan.pairs[i],plan.pairs[i+1],plan.bones,plan.weights)
				for k in 4:
					at.append(.5*(at[4*plan.pairs[i]+k]+at[4*plan.pairs[i+1]+k]))
		plan.triangles = tri
		_plans[key] = plan
	_guard.unlock()
	arr[Mesh.ARRAY_BONES] = plan.bones
	arr[Mesh.ARRAY_WEIGHTS] = plan.weights
	var pairs := plan.pairs
	for i in range(0,pairs.size(),2):
		var a := pairs[i]
		var b := pairs[i+1]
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
	arr[Mesh.ARRAY_INDEX] = plan.triangles
	for shape: Array in shapes:
		var move: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		for i in range(0,pairs.size(),2):
			move.append(.5*(move[pairs[i]]+move[pairs[i+1]]))
		shape[Mesh.ARRAY_VERTEX] = move
		shape[Mesh.ARRAY_NORMAL] = n
