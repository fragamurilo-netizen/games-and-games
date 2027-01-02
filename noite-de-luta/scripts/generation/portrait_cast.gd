extends RefCounted
## Aloca as peças de estúdio uma vez por pessoa. A reserva é da carreira,
## não do processo nem da fila de fotos. Roupas, penteado, idade, pose e
## resolução não entram na comparação. Os traços finos vêm do genoma.
## Desde a 4.22 cada atleta gerado recebe também uma pessoa inteira do banco
## (PersonCast), da mesma origem e só dele. As peças antigas continuam no save
## para o rosto conhecido não se perder se a foto faltar.
const Studio := preload("res://scripts/generation/studio_portrait.gd")
const Person := preload("res://scripts/generation/person_cast.gd")
const KEY := &"portrait_cast"
const FIELD := "studio_cast"


static func _eligible(f: Fighter) -> bool:
	if RealPhotos.worn(f) and not PortraitLikeness.key_for(f).is_empty():
		return false
	return (not f.vida.has("real") or f.vida.has("espelho")) and not f.look.has("scan") and not f.look.has("geo") and not f.look.has("ed")


static func _pool() -> Dictionary:
	return {"used": {}, "people": {}, "pairs": {}, "div": {}, "local": {}, "faces": {}, "blends": {}}


static func _mark(index: Dictionary, f: Fighter, p: Vector4i) -> void:
	Person.mark(index.faces, index.blends, int(f.look.get(Person.FIELD, -1)))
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
	_adopt(w, index)
	return index


## Carreira de antes da 4.22: quem já está no mundo também ganha a sua pessoa.
## Primeiro quem está em atividade, depois os aposentados, sempre na mesma ordem.
static func _adopt(w: GameWorld, index: Dictionary) -> void:
	if not Studio.People.ready():
		return
	var late := []
	for id: int in w.fighters:
		var f: Fighter = w.fighters[id]
		if not f.look.has(Person.FIELD) and _eligible(f):
			late.append(f)
	late.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id if a.retired == b.retired else b.retired)
	for f: Fighter in late:
		_give(w, f, index, FaceGen.features(f.face_seed, f.eth, w.age_of(f), f.look))


## Reserva a pessoa e ajusta o desenho ao que se vê na foto.
static func _give(w: GameWorld, f: Fighter, index: Dictionary, face: Dictionary) -> void:
	var person := int(f.look.get("semente", f.face_seed))
	face["eth"] = face.get("eth", f.eth)
	var want := Person.wish(face, w.age_of(f), float(f.look.get("body_kg", 60.0 if f.is_female() else 79.0)))
	want["nat"] = f.nation
	want["tone"] = Studio._luma(Studio.photo_skin(face.skin))
	if f.look.has(VisualIdentity.BORN):
		# Cabelo e barba do atleta que inspirou o personagem pesam mais que o resto.
		want["firm"] = 5.0
	var code := Person.choose(want, person, index.faces, index.blends)
	if code < 0:
		return
	f.look[Person.FIELD] = code
	Person.mark(index.faces, index.blends, code)
	Person.dress(f, face, person)


static func opening(w: GameWorld) -> void:
	var index := _pool()
	w.set_meta(KEY,index)
	# O espelho só tem o rosto definitivo depois de trocar o elenco. Quem está em
	# atividade escolhe a pessoa antes dos aposentados.
	var order := w.fighters.values()
	if MirrorWorld.is_mirror(w):
		# Os mais conhecidos escolhem primeiro entre as pessoas do banco.
		order.sort_custom(func(a: Fighter, b: Fighter) -> bool: return a.id < b.id if a.popularity == b.popularity else a.popularity > b.popularity)
	for idle in [false, true]:
		for f: Fighter in order:
			if f.retired == idle and _eligible(f):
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
	var casting := Studio.casting(face)
	var first := casting.draw(person)
	var div: Dictionary = index.div.get(f.division,{})
	var area: Dictionary = index.local.get(f.division + "/" + f.nation,{})
	var result := first
	var best := INF
	var goal := casting.goal
	# Reduzir repetições do mesmo contorno entre rivais, sobretudo dentro de
	# um mesmo país. Cabelo e barba são camadas e não pesam mais na escolha.
	# Nenhuma chamada usa w.rng.
	for i in 14:
		var p := first if i == 0 else casting.draw(hash([person,"foto",i]))
		if index.used.has(p):
			continue
		var score := float(div.get(p.x,0))*.45 + float(area.get(p.x,0))*1.1
		score += maxf(0.0, absf(Studio._luma(Studio.tone_of(p.x)) - goal) - 0.07) * 9.0
		if index.pairs.has(Vector3i(p.x,p.y,p.z)):
			score += 4.0
		if score < best:
			best = score
			result = p
		if score == 0.0 or (i >= 5 and best < 2.0):
			break
	if best == INF:
		# Em grupos muito homogêneos, percorrer pares de regiões
		# em vez de repetir o último sorteio. Priorizar tons próximos.
		result = _available(index.used,first,goal,bool(face.fem))
		# Caso todos os pares deste contorno estejam ocupados, outro cede o maxilar.
		for x: int in Studio.sources(bool(face.fem)):
			if not index.used.has(result):
				break
			result = _available(index.used,Vector4i(x,first.y,first.z,first.w),goal,bool(face.fem))
	f.look[FIELD] = Studio.pack_parts(result)
	_mark(index,f,result)
	if not f.look.has(Person.FIELD):
		_give(w, f, index, face)


static func _available(used: Dictionary, first: Vector4i, goal: float, fem: bool) -> Vector4i:
	var ids := Studio.sources(fem)
	var result := first
	var best := INF
	for eye: int in ids:
		for nose: int in ids:
			var p := Vector4i(first.x,eye,nose,first.w)
			if used.has(p):
				continue
			var diff := absf(Studio._luma(Studio.tone_of(eye))-goal) + absf(Studio._luma(Studio.tone_of(nose))-goal)
			if diff < best:
				best = diff
				result = p
	return result
