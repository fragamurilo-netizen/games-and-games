extends RefCounted
## Aloca as peças de estúdio uma vez por pessoa. A reserva é da carreira,
## não do processo nem da fila de fotos. Roupas, penteado, idade, pose e
## resolução não entram na comparação. Os traços finos vêm do genoma.
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const KEY := &"portrait_cast"
const FIELD := "studio_cast"


static func _eligible(f: Fighter) -> bool:
	return (not f.vida.has("real") or f.vida.has("espelho")) and not f.look.has("scan") and not f.look.has("geo") and not f.look.has("ed")


static func _pool() -> Dictionary:
	return {"used": {}, "people": {}, "pairs": {}, "div": {}, "local": {}}


static func _mark(index: Dictionary, f: Fighter, p: Vector4i) -> void:
	index.used[p] = true
	index.people[int(f.look.get("semente",f.face_seed))] = true
	var pair := Vector3i(p.x,p.y,p.z)
	index.pairs[pair] = true
	var div: Dictionary = index.div.get_or_add(f.division,{})
	var area: Dictionary = index.local.get_or_add(f.division + "/" + f.nation,{})
	div[p.x] = int(div.get(p.x,0)) + 1
	area[p.x] = int(area.get(p.x,0)) + 1


static func _base(f: Fighter) -> Dictionary:
	return FaceGen.features(f.face_seed, f.eth, 28, f.look)


## Saves anteriores preservam o retrato visto pelo jogador. Ele continua
## ocupando seu lugar no índice, inclusive depois da aposentadoria.
static func index_of(w: GameWorld) -> Dictionary:
	if w.has_meta(KEY):
		return w.get_meta(KEY)
	var index := _pool()
	for f: Fighter in w.fighters.values():
		if not _eligible(f) and not f.look.has(FIELD):
			continue
		var p := Studio.stored_parts(f.look, f.is_female())
		if p.x < 0:
			p = Studio._parts(int(f.look.get("semente", f.face_seed)), _base(f))
		_mark(index,f,p)
	w.set_meta(KEY,index)
	return index


static func opening(w: GameWorld) -> void:
	var index := _pool()
	w.set_meta(KEY,index)
	# O espelho só tem o rosto definitivo depois de trocar o elenco.
	for f: Fighter in w.fighters.values():
		if _eligible(f):
			assign(w,f)


## O Editor usa um índice descartável. Cancelar a prévia não ocupa nenhuma
## combinação nem altera as opções do próximo estreante na carreira.
static func preview(w: GameWorld, box: GameWorld) -> void:
	box.set_meta(KEY,index_of(w).duplicate(true))


static func assign(w: GameWorld, f: Fighter) -> void:
	var index := index_of(w)
	var person := int(f.look.get("semente", f.face_seed))
	# Dois sorteios de 32 bits podem coincidir. Reservar também a
	# semente que dá forma ao maxilar, órbitas, nariz e tecidos no
	# estúdio e no desenho. Não trocar face_seed (usada na simulação).
	if index.people.has(person):
		var candidate := hash([person,f.id,"fisionomia"])
		while index.people.has(candidate):
			candidate = (candidate + 1) & 0xffffffff
		person = candidate
		f.look["semente"] = person
	var face := FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look)
	var first := Studio._parts(person,face)
	var div: Dictionary = index.div.get(f.division,{})
	var area: Dictionary = index.local.get(f.division + "/" + f.nation,{})
	var result := first
	var best := INF
	var beard := HairShape.beard_profile(int(face.beard)) if not face.fem else HairShape.BD_NONE
	# Reduzir repetições do mesmo contorno entre rivais, sobretudo
	# dentro de um mesmo país. Conservar a compatibilidade de barba e
	# luminosidade de cada alternativa. Nenhuma chamada usa w.rng.
	for i in 18:
		var p := first if i == 0 else Studio._parts(hash([person,"foto",i]),face)
		if not face.fem and Studio._beard_cost(beard,Studio.GROOM[p.x]) >= 12.0:
			continue
		if index.used.has(p):
			continue
		var score := float(div.get(p.x,0))*.25 + float(area.get(p.x,0))*.82
		if index.pairs.has(Vector3i(p.x,p.y,p.z)):
			score += 4.0
		if score < best:
			best = score
			result = p
		if score == 0.0 or (i >= 5 and best < 4.0) or i >= 11:
			break
	if best == INF:
		# Em grupos muito homogêneos, percorrer pares de regiões
		# em vez de repetir o último sorteio. Priorizar tons próximos.
		result = _available(index.used,first,face)
		# Caso todos os pares deste contorno estejam ocupados, outro
		# molde compatível pode ceder o maxilar e, se preciso, o bigode.
		for x in range(Studio.COUNT if face.fem else 0, Studio.COUNT*2 if face.fem else Studio.COUNT):
			if not index.used.has(result):
				break
			if not face.fem and Studio._beard_cost(beard,Studio.GROOM[x]) >= 12.0:
				continue
			var lips := first.w if face.fem else (x if Studio.LANDMARKS[x][Studio.BEARD] > 0 else 0)
			result = _available(index.used,Vector4i(x,first.y,first.z,lips),face)
	f.look[FIELD] = result.x | (result.y << 6) | (result.z << 12) | (result.w << 18)
	_mark(index,f,result)


static func _available(used: Dictionary, first: Vector4i, face: Dictionary) -> Vector4i:
	var start := Studio.COUNT if face.fem else 0
	var result := first
	var best := INF
	for i in Studio.COUNT:
		var eye := start + (first.y+i)%Studio.COUNT
		for j in Studio.COUNT:
			var nose := start + (first.z+j)%Studio.COUNT
			var p := Vector4i(first.x,eye,nose,first.w)
			if used.has(p):
				continue
			var diff := absf(float(Studio.LANDMARKS[eye][Studio.SKIN])-face.skin_i) + absf(float(Studio.LANDMARKS[nose][Studio.SKIN])-face.skin_i)
			if diff < best:
				best = diff
				result = p
	return result
