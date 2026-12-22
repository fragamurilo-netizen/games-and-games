class_name CivicPlan
extends RefCounted
## Quais prédios do mapa grande são escola, posto de saúde, hospital, delegacia, quartel,
## hotel, mercado... O mapa é refeito a cada bake e os ids mudam, então a escolha é feita aqui,
## ao abrir o jogo, pelas cotas de `data/world/servicos.json` (moradores por unidade, mínimo por
## cidade, que prédio serve para cada uso). O resultado é sempre o mesmo para o mesmo mapa.
## Todo prédio do tipo "campus" é escola (os maiores de cidade grande podem virar faculdade).

const CFG := "res://data/world/servicos.json"

var by_id: Dictionary = {}      ## id do prédio -> {uso, nome, rede, cidade, bairro}
var count: Dictionary = {}      ## uso -> quantos no mapa
var pop_by_dist := PackedFloat32Array()  ## moradores estimados por bairro (índice = bairro, 0 = sem bairro)
var ms := 0

var _cfg: Dictionary = {}
var _kinds: Array = []          ## nomes dos tipos do mapa, na ordem do predios.dat
var _names: Dictionary = {}
var _used_names: Dictionary = {}
var _surnames: Array = []


static var _shared: CivicPlan = null
static var _shared_for: WorldData = null


static func of(data: WorldData, regions: Dictionary = {}) -> CivicPlan:
	## O plano do mapa carregado (feito uma vez; quem pedir depois recebe o mesmo).
	if _shared == null or _shared_for != data:
		_shared = build(data, regions)
		_shared_for = data
	return _shared


static func build(data: WorldData, regions: Dictionary) -> CivicPlan:
	var p := CivicPlan.new()
	var t0 := Time.get_ticks_msec()
	p._run(data, regions)
	p.ms = Time.get_ticks_msec() - t0
	return p


func info(id: int) -> Dictionary:
	return by_id.get(id, {})


# ------------------------------------------------------------------ escolha

func _run(data: WorldData, regions: Dictionary) -> void:
	if not FileAccess.file_exists(CFG) or not data.ok:
		return
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	_names = JSON.parse_string(FileAccess.get_file_as_string("res://data/names.json"))
	var avoid: Array = _cfg.get("sobrenomes_evitar", [])
	_surnames = (_names.get("sobrenomes", ["Silva"]) as Array).filter(func(x: String) -> bool: return not x in avoid)
	_kinds = data.meta.get("tipos_predio", [])
	var dists: Array = data.districts
	var city_ids := {}
	for cd: Dictionary in data.meta.get("cidades", []):
		city_ids[String(cd["nome"])] = String(cd["id"])
	# moradores por tipo
	var per_kind := PackedFloat32Array()
	per_kind.resize(_kinds.size())
	var mor: Dictionary = _cfg.get("moradores", {})
	var floors_count := {"predio": true, "bloco": true, "lamina": true}
	for k in _kinds.size():
		per_kind[k] = float(mor.get(String(_kinds[k]), 0.0))
	var k_campus := _kinds.find("campus")
	# grupos: tipo -> lista de grupos que aceitam
	var groups: Dictionary = _cfg.get("grupos", {})
	var gk: Array = groups.keys()
	var by_kind: Array = []
	for k in _kinds.size():
		var acc: Array = []
		for gi in gk.size():
			if String(_kinds[k]) in (groups[gk[gi]]["tipos"] as Array):
				acc.append(gi)
		by_kind.append(acc)
	var nd := dists.size()
	var pop := PackedFloat32Array()
	pop.resize(nd + 1)
	var cand: Array = []            # [distrito][grupo] -> Array de ids (Array, não Packed: Packed dentro de Array é cópia)
	for d in nd + 1:
		var row: Array = []
		for gi in gk.size():
			row.append([])
		cand.append(row)
	var campus: Array = []          # [id, distrito, andares]
	# uma passada no predios.dat lido como inteiros (6 por prédio): rápido o bastante em GDScript
	var n := data._pred_n
	var arr := data._pred.slice(8, 8 + n * 24).to_int32_array()
	for i in n:
		var b := i * 6
		var a3 := arr[b + 3]
		var kind := (a3 >> 24) & 0xff
		var fl := (a3 >> 16) & 0xff
		var dist := (arr[b + 4] >> 16) & 0xffff
		if dist <= 0 or dist > nd or kind >= _kinds.size():
			continue
		var pk := per_kind[kind]
		if pk > 0.0:
			pop[dist] += pk * (fl if floors_count.has(String(_kinds[kind])) else 1)
		if kind == k_campus:
			campus.append([i, dist, fl])
		var acc: Array = by_kind[kind]
		if acc.is_empty():
			continue
		var wd := arr[b + 2]
		var w := float(wd & 0xffff) / 10.0
		var dd := float((wd >> 16) & 0xffff) / 10.0
		var big := maxf(w, dd)
		var small := minf(w, dd)
		for gi: int in acc:
			var g: Dictionary = groups[gk[gi]]
			var ls: Array = g["lado"]
			var an: Array = g["andares"]
			if big >= float(ls[0]) and big <= float(ls[1]) and small >= float(g.get("menor", 0)) and fl >= int(an[0]) and fl <= int(an[1]):
				(cand[dist][gi] as Array).append(i)
	pop_by_dist = pop
	# cidades
	var city_pop := {}
	var city_dists := {}
	for d in range(1, nd + 1):
		var cn := String(dists[d - 1].get("cidade", ""))
		city_pop[cn] = float(city_pop.get(cn, 0.0)) + pop[d]
		if not city_dists.has(cn):
			city_dists[cn] = []
		(city_dists[cn] as Array).append(d)
	for cn in city_dists:
		(city_dists[cn] as Array).sort_custom(func(a: int, b2: int) -> bool: return pop[a] > pop[b2])
	var counters := {}
	# 1) escolas: todo campus
	for e: Array in campus:
		var d: int = e[1]
		var di: Dictionary = dists[d - 1]
		var rede := "particular" if _rich(String(di.get("classe", "C")), int(e[0])) else "publica"
		_assign(int(e[0]), "escola", rede, di, counters)
	# 2) cotas
	for q: Dictionary in _cfg.get("cotas", []):
		var uso := String(q["uso"])
		var gis: Array = []
		for gname in q.get("grupos", []):
			var gi := gk.find(gname)
			if gi >= 0:
				gis.append(gi)
		if uso == "faculdade":
			_faculdades(q, campus, dists, city_pop, counters)
			continue
		if String(q["escopo"]) == "bairro":
			for d in range(1, nd + 1):
				var di: Dictionary = dists[d - 1]
				if pop[d] < float(q.get("pop_min", 0)):
					continue
				if q.has("so_estilo") and not String(di.get("estilo", "")) in (q["so_estilo"] as Array):
					continue
				if q.has("so_regiao"):
					var reg: Array = regions.get(city_ids.get(String(di.get("cidade", "")), ""), ["litoral", "quente"])
					if not String(reg[0]) in (q["so_regiao"] as Array):
						continue
				if q.has("chance") and _h(d * 7919 + uso.hash()) % 1000 >= int(float(q["chance"]) * 1000.0):
					continue
				var want := maxi(1, int(round(pop[d] / float(q["por"]))))
				for k in want:
					var id := _take(cand[d], gis, uso.hash() + d * 31 + k)
					if id < 0:
						break
					_assign(id, uso, String(q.get("rede", "")), di, counters)
		else:
			for cn in city_dists:
				var cp: float = city_pop[cn]
				if cp < float(q.get("pop_cidade_min", 0)):
					continue
				var want := maxi(int(q.get("min", 0)), int(round(cp / float(q["por"]))))
				if q.has("max"):
					want = mini(want, int(q["max"]))
				var ds: Array = city_dists[cn]
				if q.has("so_classe"):
					ds = ds.filter(func(d: int) -> bool: return _cls_in(String(dists[d - 1].get("classe", "")), q["so_classe"]))
				if q.has("prefere_estilo"):
					var pref: Array = ds.filter(func(d: int) -> bool: return String(dists[d - 1].get("estilo", "")) in (q["prefere_estilo"] as Array))
					ds = pref + ds.filter(func(d: int) -> bool: return not d in pref)
				if ds.is_empty():
					continue
				# espalha: um por bairro, do mais populoso para o menos, dando a volta se precisar
				var got := 0
				var tries := 0
				while got < want and tries < want * 4 + ds.size():
					var d: int = ds[tries % ds.size()]
					tries += 1
					var id := _take(cand[d], gis, uso.hash() + d * 131 + tries)
					if id < 0:
						continue
					_assign(id, uso, String(q.get("rede", "")), dists[d - 1], counters)
					got += 1


func _faculdades(q: Dictionary, campus: Array, dists: Array, city_pop: Dictionary, counters: Dictionary) -> void:
	## Os campi mais altos das cidades grandes viram faculdade (no lugar da escola).
	var grp: Dictionary = _cfg["grupos"].get("campus_alto", {})
	var an: Array = grp.get("andares", [3, 8])
	var by_city := {}
	for e: Array in campus:
		var di: Dictionary = dists[int(e[1]) - 1]
		var cn := String(di.get("cidade", ""))
		if float(city_pop.get(cn, 0.0)) < float(q.get("pop_cidade_min", 0)):
			continue
		if int(e[2]) < int(an[0]) or int(e[2]) > int(an[1]):
			continue
		if not by_city.has(cn):
			by_city[cn] = []
		(by_city[cn] as Array).append(e)
	for cn in by_city:
		var lst: Array = by_city[cn]
		lst.sort_custom(func(a: Array, b: Array) -> bool: return _h(int(a[0])) < _h(int(b[0])))
		var want := maxi(int(q.get("min", 0)), int(round(float(city_pop[cn]) / float(q["por"]))))
		for k in mini(want, lst.size()):
			var e: Array = lst[k]
			var di: Dictionary = dists[int(e[1]) - 1]
			count["escola"] = int(count.get("escola", 1)) - 1
			_assign(int(e[0]), "faculdade", "particular" if _rich(String(di.get("classe", "C")), int(e[0])) else "publica", di, counters)


func _take(row: Array, gis: Array, salt: int) -> int:
	## Um prédio livre do primeiro grupo que tiver, escolhido pelo hash (estável entre execuções).
	for gi: int in gis:
		var ids: Array = row[gi]
		if ids.is_empty():
			continue
		var start := _h(salt) % ids.size()
		for k in ids.size():
			var id: int = ids[(start + k) % ids.size()]
			if not by_id.has(id):
				return id
	return -1


func _assign(id: int, uso: String, rede: String, di: Dictionary, counters: Dictionary) -> void:
	var cn := String(di.get("cidade", ""))
	var key := "%s|%s" % [cn, uso]
	var n := int(counters.get(key, 0)) + 1
	counters[key] = n
	if rede == "":
		rede = "particular" if uso in ["hotel", "pousada", "supermercado", "atacarejo"] else "publica"
	var e := {"uso": uso, "rede": rede, "cidade": cn, "bairro": String(di.get("nome", "")), "classe": String(di.get("classe", "C"))}
	e["nome"] = _name(id, uso, rede, e, n)
	by_id[id] = e
	count[uso] = int(count.get(uso, 0)) + 1


# ------------------------------------------------------------------ nomes

func _name(id: int, uso: String, rede: String, e: Dictionary, n: int) -> String:
	var lists: Dictionary = _cfg.get("nomes", {})
	var key := uso
	if uso in ["hospital", "escola"]:
		key = "%s_%s" % [uso, rede]
	var pats: Array = lists.get(key, lists.get(uso, [uso]))
	for attempt in 10:
		var pat := String(pats[_h(id * 13 + attempt * 101) % pats.size()])
		var s := pat.replace("{bairro}", String(e["bairro"])).replace("{cidade}", String(e["cidade"])).replace("{n}", str(n))
		if "{pessoa}" in s:
			s = s.replace("{pessoa}", _person(id + attempt * 7, uso, false))
		if "{pessoa_f}" in s:
			s = s.replace("{pessoa_f}", _person(id + attempt * 7, uso, true))
		if "{sobrenome}" in s:
			s = s.replace("{sobrenome}", String(_surnames[_h(id * 3 + attempt) % _surnames.size()]))
		for lk in ["santo", "hotel", "pousada"]:
			var tag := "{%s}" % lk
			if tag in s:
				var arr: Array = _cfg.get("listas", {}).get(lk, [""])
				s = s.replace(tag, String(arr[_h(id * 5 + attempt * 17) % arr.size()]))
		# o mesmo nome não se repete na mesma cidade (duas "UBS Centro" viram "UBS Centro II")
		var full := "%s|%s" % [e["cidade"], s]
		if not _used_names.has(full):
			_used_names[full] = 1
			return s
		if attempt == 9:
			# cidade grande com centenas de escolas: numera como as redes fazem ("Unidade 2")
			var k := int(_used_names[full]) + 1
			while _used_names.has("%s|%s · Unidade %d" % [e["cidade"], s, k]):
				k += 1
			_used_names[full] = k
			_used_names["%s|%s · Unidade %d" % [e["cidade"], s, k]] = 1
			return "%s · Unidade %d" % [s, k]
	return uso


func _person(seed_i: int, uso: String, female: bool) -> String:
	## Homenageado: gente mais velha da região (nome da época) com dois sobrenomes.
	var f := female or _h(seed_i * 7 + 3) % 2 == 0
	var gen: Dictionary = _names.get("geracoes", {}).get("f" if f else "m", {})
	var first_l: Array = gen.get("idoso", _names.get("f" if f else "m", ["Maria"]))
	var sb: Array = _surnames
	var first := String(first_l[_h(seed_i * 11) % first_l.size()])
	var s1 := String(sb[_h(seed_i * 19 + 1) % sb.size()])
	var s2 := String(sb[_h(seed_i * 23 + 5) % sb.size()])
	if s1 == s2:
		s2 = String(sb[(_h(seed_i * 23 + 5) + 1) % sb.size()])
	var title := ""
	match uso:
		"escola", "creche":
			title = "Professora " if f else "Professor "
		"hospital", "posto_saude":
			title = "Dra. " if f else "Dr. "
	return "%s%s %s %s" % [title, first, s1, s2]


# ------------------------------------------------------------------ utilidades

static func _h(x: int) -> int:
	## Hash inteiro estável (o hash() do Godot pode mudar de versão para versão em Strings).
	var v := (x * 2654435761) & 0x7fffffff
	v = ((v >> 13) ^ v) * 1274126177
	return (v ^ (v >> 16)) & 0x7fffffff


static func _rich(cls: String, id: int) -> bool:
	## Escola particular: quase todas em bairro A, metade em B, poucas em C.
	var parts := cls.split("/")
	var c := String(parts[id % parts.size()]) if parts.size() > 0 else "C"
	var r := _h(id * 977) % 100
	match c:
		"A+", "A":
			return r < 80
		"B":
			return r < 45
		"C":
			return r < 15
	return false


static func _cls_in(cls: String, allowed: Array) -> bool:
	for p in cls.replace("+", "").split("/"):
		if p in allowed:
			return true
	return false
