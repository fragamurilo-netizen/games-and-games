class_name CommercePlan
extends RefCounted
## Que negócio funciona em cada loja, sobreloja e galpão do mapa grande: padaria, farmácia, bar,
## oficina, agência bancária, igreja de salão... Como os ids do mapa mudam a cada bake, a escolha
## é feita ao abrir o jogo, bairro por bairro, com `data/world/comercio.json`:
##  1. cotas: tipo com "por" ganha um a cada N moradores do bairro (multiplicado pelo estilo e pela
##     classe do bairro), no prédio do tamanho certo, longe de outro do mesmo tipo;
##  2. galpão que sobrou vira oficina, serralheria, distribuidora ou templo, ou fica galpão;
##  3. o resto das lojas é sorteado pelos pesos, sem repetir o tipo do vizinho de porta.
## O resultado é sempre o mesmo para o mesmo mapa. Prédios de serviço (CivicPlan) ficam de fora.

const CFG := "res://data/world/comercio.json"
const CELL := 30.0

var by_id: Dictionary = {}      ## id do prédio -> {tipo, nome, cidade, bairro, classe, em}
var count: Dictionary = {}      ## tipo -> quantos no mapa
var ms := 0
var cfg: Dictionary = {}

var _civic: CivicPlan
var _names: Dictionary = {}
var _surnames: Array = []
var _used: Dictionary = {}
var _grid: Dictionary = {}      ## Vector2i -> Array de [x, z, tipo]
var _area: Dictionary = {}      ## id -> área útil da loja (m²)
var _picked: Dictionary = {}    ## tipo -> Array de Vector2 (no bairro em andamento)

static var _shared: CommercePlan = null
static var _shared_for: WorldData = null


static func of(data: WorldData, civic: CivicPlan) -> CommercePlan:
	if _shared == null or _shared_for != data:
		_shared = build(data, civic)
		_shared_for = data
	return _shared


static func build(data: WorldData, civic: CivicPlan) -> CommercePlan:
	var p := CommercePlan.new()
	var t0 := Time.get_ticks_msec()
	p._run(data, civic)
	p.ms = Time.get_ticks_msec() - t0
	return p


func info(id: int) -> Dictionary:
	return by_id.get(id, {})


## Tipo de negócio de um prédio (vazio se não for comércio do plano).
func kind_of(id: int) -> String:
	return String(by_id.get(id, {}).get("tipo", ""))


# ------------------------------------------------------------------ escolha

func _run(data: WorldData, civic: CivicPlan) -> void:
	if not FileAccess.file_exists(CFG) or not data.ok:
		return
	_civic = civic
	cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	_names = JSON.parse_string(FileAccess.get_file_as_string("res://data/names.json"))
	var avoid: Array = civic._cfg.get("sobrenomes_evitar", []) if civic else []
	_surnames = (_names.get("sobrenomes", ["Silva"]) as Array).filter(func(x: String) -> bool: return not x in avoid)
	var kinds: Array = data.meta.get("tipos_predio", [])
	var k_com := kinds.find("comercio")
	var k_gal := kinds.find("galpao")
	var k_sob := kinds.find("sobrado")
	var k_pre := kinds.find("predio")
	var dists: Array = data.districts
	var nd := dists.size()
	var cands: Array = []           # [bairro] -> Array de [id, em, área, x, z]
	for d in nd + 1:
		cands.append([])
	var n := data._pred_n
	var arr := data._pred.slice(8, 8 + n * 24).to_int32_array()
	for i in n:
		var b := i * 6
		var a3 := arr[b + 3]
		var kind := (a3 >> 24) & 0xff
		var a4 := arr[b + 4]
		var dist := (a4 >> 16) & 0xffff
		if dist <= 0 or dist > nd:
			continue
		var em := ""
		if kind == k_com:
			em = "loja"
		elif kind == k_gal:
			em = "galpao"
		elif kind == k_sob or kind == k_pre:
			# mesma regra do streamer para a loja no térreo (paleta múltipla de 3, prédio sem vidro)
			var pal := a4 & 0xff
			var flags := (a4 >> 8) & 0xff
			if pal % 3 == 0 and not (kind == k_pre and (flags & WorldCell.FL_GLASS) != 0):
				# sobrado com loja embaixo vira o comércio inteiro, com a casa do dono em cima
				em = "terreo" if kind == k_pre else "loja"
		if em == "" or (civic and civic.by_id.has(i)):
			continue
		var wd := arr[b + 2]
		var area := float(wd & 0xffff) / 10.0 * float((wd >> 16) & 0xffff) / 10.0
		if em == "terreo":
			area *= 0.5             # a loja ocupa parte do térreo
		(cands[dist] as Array).append([i, em, area, data._pred.decode_float(8 + i * 24), data._pred.decode_float(8 + i * 24 + 4)])
	var tipos: Dictionary = cfg.get("tipos", {})
	var quota: Array = []
	var fillers: Array = []
	for t in tipos:
		if (tipos[t] as Dictionary).has("por"):
			quota.append(t)
		else:
			fillers.append(t)
	for d in range(1, nd + 1):
		var row: Array = cands[d]
		if row.is_empty():
			continue
		row.sort_custom(func(a: Array, b2: Array) -> bool: return CivicPlan._h(int(a[0]) * 7 + 3) < CivicPlan._h(int(b2[0]) * 7 + 3))
		_district(d, dists[d - 1], row, tipos, quota, fillers, civic.pop_by_dist[d] if civic and d < civic.pop_by_dist.size() else 0.0)
	_city_minimum(tipos)


func _district(d: int, di: Dictionary, row: Array, tipos: Dictionary, quota: Array, fillers: Array, pop: float) -> void:
	var estilo := String(di.get("estilo", ""))
	_picked.clear()
	var free := {}
	for k in row.size():
		free[k] = true
	# 1) cotas, espalhadas pelo bairro
	for t: String in quota:
		var q: Dictionary = tipos[t]
		var want := pop / float(q["por"]) * _mult(q, estilo, String(di.get("classe", "C")))
		var whole := int(want)
		if CivicPlan._h(d * 131 + t.hash()) % 1000 < int((want - whole) * 1000.0):
			whole += 1
		for k in whole:
			var pick := _best_spot(row, free, q, t)
			if pick < 0:
				break
			free.erase(pick)
			_assign(row[pick], t, di)
	# 2) e 3) galpões e lojas que sobraram
	var livre := float(cfg.get("galpao_livre", 0.4))
	for k in row.size():
		if not free.has(k):
			continue
		var e: Array = row[k]
		var id := int(e[0])
		if String(e[1]) == "galpao" and CivicPlan._h(id * 17 + 5) % 1000 < int(livre * 1000.0):
			continue
		var cls := _cls(String(di.get("classe", "C")), id)
		var t := _weighted(e, tipos, fillers + quota if String(e[1]) == "galpao" else fillers, estilo, cls, id)
		if t != "":
			_assign(e, t, di)


func _city_minimum(tipos: Dictionary) -> void:
	## Cidade pequena (Capim-Santo) não tem bairro com gente para as cotas, mas tem padaria,
	## farmácia e oficina: troca a loja do tipo mais repetido da cidade pelo que falta.
	var mc: Dictionary = cfg.get("minimo_cidade", {})
	var per_city := {}
	for id: int in by_id:
		var cn := String(by_id[id]["cidade"])
		if not per_city.has(cn):
			per_city[cn] = []
		(per_city[cn] as Array).append(id)
	for cn: String in per_city:
		var ids: Array = per_city[cn]
		if ids.size() < int(mc.get("lojas", 30)):
			continue
		ids.sort()
		var have := {}
		for id: int in ids:
			var t0 := String(by_id[id]["tipo"])
			have[t0] = int(have.get(t0, 0)) + 1
		for t: String in mc.get("tipos", []):
			if have.has(t) or not tipos.has(t):
				continue
			var q: Dictionary = tipos[t]
			var em: Array = q.get("em", ["loja"])
			var ar: Array = q.get("area", [0, 1e9])
			var best := -1
			var best_n := 3
			for id: int in ids:
				var e: Dictionary = by_id[id]
				var where := "loja" if String(e["em"]) == "terreo" else String(e["em"])
				var n := int(have.get(String(e["tipo"]), 0))
				if n <= best_n or not where in em:
					continue
				var a := float(_area.get(id, 0.0))
				if a < float(ar[0]) or a > float(ar[1]):
					continue
				best = id
				best_n = n
			if best < 0:
				continue
			var e2: Dictionary = by_id[best]
			var old := String(e2["tipo"])
			have[old] = int(have[old]) - 1
			count[old] = int(count[old]) - 1
			e2["tipo"] = t
			e2["nome"] = _name(best, t, e2)
			have[t] = 1
			count[t] = int(count.get(t, 0)) + 1


func _best_spot(row: Array, free: Dictionary, q: Dictionary, t: String) -> int:
	## Entre os prédios livres que servem, o mais longe de outro do mesmo tipo (olha até 24).
	var em: Array = q.get("em", ["loja", "terreo"])
	if "loja" in em and not "terreo" in em:
		em = em + ["terreo"]
	var ar: Array = q.get("area", [0, 1e9])
	var best := -1
	var best_d := -1.0
	var seen := 0
	var start := CivicPlan._h(t.hash() + row.size()) % row.size()
	for j in row.size():
		var k := (start + j) % row.size()
		if not free.has(k):
			continue
		var e: Array = row[k]
		if not String(e[1]) in em or float(e[2]) < float(ar[0]) or float(e[2]) > float(ar[1]):
			continue
		var dd := INF
		var here := Vector2(float(e[3]), float(e[4]))
		for p2: Vector2 in _picked.get(t, []):
			dd = minf(dd, here.distance_to(p2))
		if dd > best_d:
			best_d = dd
			best = k
		seen += 1
		if seen >= 24 or dd >= 400.0:
			break
	return best


func _weighted(e: Array, tipos: Dictionary, list: Array, estilo: String, cls: String, id: int) -> String:
	## Sorteio pelo peso (as cotas valem como peso 6 nos galpões), sem repetir o vizinho colado.
	var opts: Array = []
	var total := 0.0
	var near := float(cfg.get("vizinho_m", 28.0))
	for t: String in list:
		var q: Dictionary = tipos[t]
		var em: Array = q.get("em", ["loja"])
		var where := String(e[1])
		if where == "terreo":
			where = "loja"
		if not where in em:
			continue
		var ar: Array = q.get("area", [0, 1e9])
		if float(e[2]) < float(ar[0]) or float(e[2]) > float(ar[1]):
			continue
		var w := float(q.get("peso", 6.0)) * _mult(q, estilo, cls)
		if w <= 0.0:
			continue
		if _nearest_same(float(e[3]), float(e[4]), t, near) < near:
			w *= 0.08
		opts.append([t, w])
		total += w
	if total <= 0.0:
		return ""
	var r := float(CivicPlan._h(id * 29 + 11) % 100000) / 100000.0 * total
	for o: Array in opts:
		r -= float(o[1])
		if r <= 0.0:
			return String(o[0])
	return String(opts[-1][0])


func _mult(q: Dictionary, estilo: String, cls: String) -> float:
	var m := float((q.get("estilo", {}) as Dictionary).get(estilo, 1.0))
	var cm: Dictionary = q.get("classe", {})
	if not cm.is_empty():
		var acc := 0.0
		var parts := cls.replace("+", "").split("/")
		for p in parts:
			acc += float(cm.get(p, 1.0))
		m *= acc / maxf(1.0, float(parts.size()))
	return m


static func _cls(c: String, id: int) -> String:
	## Mesma classe que o streamer dá ao interior do prédio.
	if c == "" or c == "—":
		return "C"
	if c == "A+":
		return "A"
	var parts := c.split("/")
	return parts[id % parts.size()]


func _nearest_same(x: float, z: float, t: String, limit: float) -> float:
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	var r := ceili(limit / CELL)
	var best := INF
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			for e: Array in _grid.get(c + Vector2i(dx, dz), []):
				if String(e[2]) == t:
					best = minf(best, Vector2(float(e[0]) - x, float(e[1]) - z).length())
	return best


func _assign(e: Array, t: String, di: Dictionary) -> void:
	var id := int(e[0])
	var x := float(e[3])
	var z := float(e[4])
	var c := Vector2i(floori(x / CELL), floori(z / CELL))
	if not _grid.has(c):
		_grid[c] = []
	(_grid[c] as Array).append([x, z, t])
	if not _picked.has(t):
		_picked[t] = []
	(_picked[t] as Array).append(Vector2(x, z))
	var entry := {"tipo": t, "cidade": String(di.get("cidade", "")), "bairro": String(di.get("nome", "")),
		"classe": _cls(String(di.get("classe", "C")), id), "em": String(e[1])}
	entry["nome"] = _name(id, t, entry)
	by_id[id] = entry
	_area[id] = float(e[2])
	count[t] = int(count.get(t, 0)) + 1


# ------------------------------------------------------------------ nomes

func _name(id: int, t: String, e: Dictionary) -> String:
	## Nome único na cidade; se a cidade já tem muitos ("Bar do Zé"), único no bairro.
	var pats: Array = cfg.get("nomes", {}).get(t, [t])
	for attempt in 24:
		var s := _fill(String(pats[CivicPlan._h(id * 13 + attempt * 101) % pats.size()]), id, attempt, e)
		if s == "":
			continue
		var city_key := "%s|%s" % [e["cidade"], s]
		var hood_key := "%s|%s|%s" % [e["cidade"], e["bairro"], s]
		if _used.has(hood_key) or attempt < 12 and _used.has(city_key):
			continue
		_used[city_key] = true
		_used[hood_key] = true
		return s
	var base := _fill(String(pats[CivicPlan._h(id) % pats.size()]), id, 99, e)
	var k := 2
	while _used.has("%s|%s|%s %s" % [e["cidade"], e["bairro"], base, _roman(k)]):
		k += 1
	_used["%s|%s|%s %s" % [e["cidade"], e["bairro"], base, _roman(k)]] = true
	return "%s %s" % [base, _roman(k)]


func _fill(pat: String, id: int, attempt: int, e: Dictionary) -> String:
	var s := pat.replace("{bairro}", String(e["bairro"])).replace("{cidade}", String(e["cidade"]))
	var gen: Dictionary = _names.get("geracoes", {})
	if "{sobrenome}" in s:
		s = s.replace("{sobrenome}", String(_surnames[CivicPlan._h(id * 3 + attempt) % _surnames.size()]))
	if "{santo}" in s:
		var santos: Array = _civic._cfg.get("listas", {}).get("santo", ["São José"]) if _civic else ["São José"]
		s = s.replace("{santo}", String(santos[CivicPlan._h(id * 5 + attempt * 17) % santos.size()]))
	if "{nome_m}" in s:
		var lm: Array = gen.get("m", {}).get("adulto", _names.get("m", ["José"]))
		s = s.replace("{nome_m}", String(lm[CivicPlan._h(id * 7 + attempt) % lm.size()]))
	if "{nome_f}" in s:
		var lf: Array = gen.get("f", {}).get("adulto", _names.get("f", ["Maria"]))
		s = s.replace("{nome_f}", String(lf[CivicPlan._h(id * 11 + attempt) % lf.size()]))
	while "{lista:" in s:
		var a := s.find("{lista:")
		var b := s.find("}", a)
		var lname := s.substr(a + 7, b - a - 7)
		var lst: Array = cfg.get("listas", {}).get(lname, [""])
		s = s.substr(0, a) + String(lst[CivicPlan._h(id * 31 + attempt * 7 + lname.length()) % lst.size()]) + s.substr(b + 1)
	if "{apelido}" in s:
		var nicks := _male_nicks()
		if nicks.is_empty():
			return ""
		s = s.replace("{apelido}", String(nicks[CivicPlan._h(id * 19 + attempt) % nicks.size()]))
	return s


var _nicks: Array = []


func _male_nicks() -> Array:
	## Apelidos de homem dos mais velhos ("Bar do Tião"): só os de nome masculino e com mais de duas letras.
	if _nicks.is_empty():
		var male := {}
		for nm in _names.get("m", []):
			male[String(nm)] = true
		for g in (_names.get("geracoes", {}).get("m", {}) as Dictionary).values():
			for nm in g:
				male[String(nm)] = true
		var ap: Dictionary = _names.get("apelidos", {})
		for nm in ap:
			if not male.has(String(nm)):
				continue
			for a in ap[nm]:
				if String(a).length() >= 3 and String(a).to_upper() != String(a):
					_nicks.append(String(a))
	return _nicks


static func _roman(k: int) -> String:
	return ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][k] if k <= 10 else str(k)
