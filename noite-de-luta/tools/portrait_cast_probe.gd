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
			check(faces.size() >= 5,"Poucos contornos %s %d" % [sex,group])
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
	_sheets()
	_batch()
	if "--mundos" in OS.get_cmdline_user_args():
		_roster()
	print("Retratos · %d verificações, %d falhas" % [checked,failed])
	quit(int(failed>0))
