extends SceneTree
## godot --headless --script res://tools/portrait_cast_probe.gd [-- --mundos]
const Cast := preload("res://scripts/generation/portrait_cast.gd")
const Scout := preload("res://scripts/generation/scout_catalog.gd")
const Studio := Cast.Studio
var failed := 0
var checked := 0


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		failed += 1
		if failed <= 10:
			printerr(label)


## Referência sem os filtros vetoriais. Compara o mínimo e a decisão
## de descartar uma tentativa nos dois lados do limiar, inclusive no empate.
static func _distance(index: Dictionary, query: PackedFloat32Array) -> float:
	var key := VisualIdentity._bucket(query)
	var best := INF
	for x in range(-1, 2):
		for y in range(-1, 2):
			for old: PackedFloat32Array in index.get(key + Vector2i(x, y), []):
				var d := 0.0
				for j in query.size():
					var diff := query[j] - old[j]
					d += diff * diff
					if d >= best:
						break
				best = minf(best, d)
	return best


func _compare_index() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4001
	var old := {}
	var index := {}
	var queries := []
	for i in 4500:
		var q := PackedFloat32Array()
		for j in 11:
			q.append(rng.randfn(0.5, 0.135) if j != 10 else 0.1 * (i % 11))
		if i < 3000:
			VisualIdentity._add(index, q)
			old.get_or_add(VisualIdentity._bucket(q), []).append(q)
			if i % 60 == 0:
				queries.append(q)
				var tie := q.duplicate()
				tie[5] += 0.075 * sqrt(11.0)
				queries.append(tie)
				var epsilon := q.duplicate()
				epsilon[8] += 0.00001
				queries.append(epsilon)
		else:
			queries.append(q)
	for query: PackedFloat32Array in queries:
		var expected := _distance(old, query)
		check(VisualIdentity._nearest_sq(index, query) == expected, "Medida de semelhança")
		for delta: float in [-1e-9, 0.0, 1e-9]:
			var reject := expected + delta
			var d := VisualIdentity._nearest_sq(index, query, reject)
			check((d <= reject) == (expected <= reject), "Corte no empate")


static func _kinship(i: int, kin: Dictionary) -> float:
	var near := 0.0
	for g: String in kin:
		near = maxf(near, float(kin[g]) * float(Studio.Bank.people[i].origem.get(g, 0.0)))
	return near


## Referência do sorteio anterior ao reaproveitamento dos custos fixos.
static func _previous_pick(ids: Array, goal: float, kin: Dictionary, rng: RandomNumberGenerator, luck: float, avoid := -1) -> int:
	var first := int(ids[0])
	var best := INF
	var closest := 0.05
	for i: int in ids:
		closest = maxf(closest, _kinship(i, kin))
	for i: int in ids:
		var who: Dictionary = Studio.Bank.people[i]
		var score := rng.randf() * luck
		score += absf(Studio._luma(Studio.tone_of(i)) - goal) * 7.0
		# 4.20: a origem conta mais e é medida contra o rosto mais parecido do banco.
		var near := _kinship(i, kin) / closest
		score += 7.0 * (1.0 - near) + 5.0 * (1.0 - smoothstep(0.20, 0.45, near))
		score += maxf(0.0, float(who.idade) - 41.0) * 0.16
		if i == avoid:
			score += 2.0
		if score < best:
			best = score
			first = i
	return first


func _compare_casting() -> void:
	var previous := RandomNumberGenerator.new()
	var current := RandomNumberGenerator.new()
	for group in FaceGen.ETH_COUNT:
		for fem in [false, true]:
			var person := hash([group, fem, "retrato"])
			var face := FaceGen.features(person, group, 28, {"fem":int(fem)})
			var goal := Studio._luma(Studio.photo_skin(face.skin))
			var kin: Dictionary = Studio.KIN[clampi(int(face.get("eth", 1)), 0, Studio.KIN.size() - 1)]
			for expanded in [false, true]:
				var ids := Studio.sources(fem, expanded)
				var candidates := Studio.casting(face, expanded)
				for i in 14:
					var seed_id := person if i == 0 else hash([person, "foto", i])
					previous.seed = hash([seed_id, "estudio"])
					current.seed = previous.seed
					var parts := Vector4i.ZERO
					for k in 4:
						var luck := 5.0 if k == 0 else 5.5
						var avoid := -1 if k == 0 else parts.x
						parts[k] = _previous_pick(ids, goal, kin, previous, luck, avoid)
						var chosen := candidates._pick(current, luck, avoid)
						check(chosen == parts[k] and current.state == previous.state, "Peça ou sequência aleatória mudou")
					check(parts == candidates.draw(seed_id), "Sorteio mudou a combinação")


func _read(f: Fighter, keys: Dictionary) -> void:
	var p := Studio.stored_parts(f.look,f.is_female())
	check(p.x >= 0,"Sem rosto em " + f.display_name())
	check(not keys.has(p),"Peças repetidas em %s %s" % [f.display_name(),p])
	keys[p] = true
	var copy := Fighter.from_dict(JSON.parse_string(JSON.stringify(f.to_dict())))
	check(Studio.stored_parts(copy.look,copy.is_female()) == p, "Reserva perdida ao reabrir")
	var spec := {"seed":copy.face_seed,"age":28,"eth":copy.eth,"look":copy.look}
	var v := Studio.recipe(spec)
	check(v.parts == p, "Peças não aplicadas")
	spec.age = 43
	var aged := Studio.recipe(spec)
	check(v.parts == aged.parts and v.body.is_empty() == aged.body.is_empty(), "Aniversário trocou identidade")


func _batch() -> void:
	var w := GameWorld.new()
	w.rng.seed = 1151544
	w.week = 52
	var keys := {}
	var original := {}
	var changed := 0
	for group in FaceGen.ETH_COUNT:
		for sex: String in ["m","f"]:
			var div := "M77" if sex=="m" else "F57"
			var faces := {}
			for j in 36:
				var f := Fighter.new()
				f.id = w.new_id()
				f.division = div
				f.nation = "BRA"
				f.sex = sex
				f.eth = group
				f.birth_year = w.year()-27
				f.face_seed = w.rng.randi()
				f.look = {"wt":.38,"fem":int(sex=="f")}
				var before := w.rng.state
				var face := FaceGen.features(f.face_seed,group,w.age_of(f),f.look)
				var parts := Studio._parts(f.face_seed,face)
				original[parts] = true
				Cast.assign(w,f)
				var p := Studio.stored_parts(f.look,f.is_female())
				changed += int(parts != p)
				faces[p.x] = true
				check(before == w.rng.state, "Sorteio alterou carreira")
				_read(f,keys)
				w.fighters[f.id] = f
			# O banco só tem quatro mulheres do sul da Ásia. Aqui as vizinhas mediterrâneas já estão gastas pelos
			# grupos anteriores, na mesma categoria e país. Sozinho, o grupo usa onze contornos.
			check(faces.size() >= (4 if sex=="f" and group == 9 else 5),"Poucos contornos %s %d" % [sex,group])
	print("Controle por país e divisão · %d grupos × 2 × 36 · %d combinações antes, %d depois · %d trocas" % [FaceGen.ETH_COUNT,original.size(),keys.size(),changed])
	# Tirar o índice é o que ocorre na reabertura. A primeira reserva
	# importada representa uma carreira antiga sem a nova chave.
	var root: Fighter = w.fighters.values()[0]
	root.look.erase(Cast.FIELD)
	w.remove_meta(Cast.KEY)
	var pool := Cast.index_of(w)
	check(pool.used.size()==keys.size(),"Índice incompleto")
	var r := w.rng.state
	var preview := Scout.prepare(w,"M77",72,26,false,25014,"BRA")
	var again := Scout.prepare(w,"M77",72,26,false,25014,"BRA")
	var draft: Fighter = preview.fighters.values()[0]
	_read(draft,keys)
	check(w.rng.state == r and pool.used.size() == w.fighters.size(), "Rascunho afetou o mundo")
	check(draft.look[Cast.FIELD] == again.fighters.values()[0].look[Cast.FIELD],"Rascunho mudou")
	check(Scout.insert(w,preview,draft.id).is_empty(), "Inserção")
	check(Cast.index_of(w).used.size()==keys.size(), "Inserção não recompôs o índice")
	# A mesma semente e a mesma pele forçam o caminho de colisão.
	var clones := GameWorld.new()
	var forced := {}
	var people := {}
	for j in 400:
		var f := Fighter.from_dict(root.to_dict())
		f.look = root.look.duplicate(true)
		f.id = clones.new_id()
		f.face_seed = 60123
		Cast.assign(clones,f)
		clones.fighters[f.id] = f
		var p := Studio.stored_parts(f.look,false)
		check(not forced.has(p), "Repetição forçada em %d" % j)
		forced[p] = true
		people[int(f.look.get("semente",f.face_seed))] = true
	check(people.size()==400,"Sementes de fisionomia repetidas")
	var feat := Cast._base(root)
	var occupied := Studio._parts(root.face_seed,feat)
	var free := Cast._available({occupied:true},occupied,Studio._luma(Studio.photo_skin(feat.skin)),false)
	check(free != occupied and free.x == occupied.x and free.w == occupied.w, "Colisão de uma só base")
	print("Mesma semente de entrada · %d combinações, %d fisionomias em 400 tentativas" % [forced.size(),people.size()])


func _roster() -> void:
	AppSettings.real_ufc = true
	MirrorWorld.pending = true
	var w := WorldGenerator.generate(2027)
	var keys := {}
	var countries := {}
	var groups := {}
	var before := w.rng.state
	for f: Fighter in w.fighters.values():
		if not Cast._eligible(f):
			continue
		_read(f,keys)
		countries[f.nation] = true
		groups[f.eth] = true
	var total := keys.size()
	w.remove_meta(Cast.KEY)
	check(Cast.index_of(w).used.size()==total and total>2000,"Reabertura do elenco")
	check(before == w.rng.state,"Mundo alterado")
	print("Espelho completo · %d faces reservadas, %d países, %d origens de aparência" % [total,countries.size(),groups.size()])


func _sheets() -> void:
	const Bank := Studio.Bank
	var total := Bank.people.size() if Bank.ready() else 0
	check(total >= Studio.LEGACY, "Catálogo incompleto")
	check(Bank.points > 600 and Bank.canon.size() == Bank.points and Bank.depth.size() == Bank.points and Bank.triangles.size() % 3 == 0, "Molde do rosto")
	check(Bank._shapes.size() == total * Bank.points * 4, "Formas de todas as pessoas")
	for fem in [false,true]:
		var ids := Studio.sources(fem)
		check(ids.size() >= 63, "Poucas pessoas de referência")
		var size := ids.size()
		for i in size:
			var id := int(ids[i])
			var p := Vector4i(id, ids[(i+9)%size], ids[(i+27)%size], ids[(i+54)%size])
			var code := Studio.pack_parts(p)
			var look: Dictionary = JSON.parse_string(JSON.stringify({Cast.FIELD: code}))
			check(Studio.stored_parts(look,fem) == p, "Reserva perdida no JSON %d" % id)
			check(Studio.stored_parts(look,not fem).x < 0,"Mistura de catálogos")
			var skin := Bank.image(Bank.people[id].pele)
			check(skin != null and skin.get_width() == Bank.tile, "Pele da pessoa %d" % id)
			# As reservas de seis e de sete bits das versões anteriores.
			if id < 54:
				check(Studio.stored_parts({Cast.FIELD:id | (id << 6) | (id << 12) | (id << 18)},fem) == Vector4i(id,id,id,id), "Reserva antiga %d" % id)
			if id < Studio.LEGACY:
				check(Studio.stored_parts({Cast.FIELD:Studio.EXTENDED | id | (id << 7) | (id << 14) | (id << 21)},fem) == Vector4i(id,id,id,id), "Reserva da 3.60 %d" % id)
		for code in [-1, 1 << 24, (1 << 29) - 1, 1 << 29, 0xffffffff, 1 << 41]:
			check(Studio.stored_parts({Cast.FIELD:code},fem).x < 0,"Código inválido")
	print("Banco de rostos · %d pessoas, %d pontos" % [total, Bank.points])


func _initialize() -> void:
	_compare_index()
	_compare_casting()
	_sheets()
	_batch()
	if "--mundos" in OS.get_cmdline_user_args():
		_roster()
	print("Retratos · %d verificações, %d falhas" % [checked,failed])
	quit(int(failed>0))
