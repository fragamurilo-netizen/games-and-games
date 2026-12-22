class_name OfficePlan
extends RefCounted
## Prédios de escritórios do mapa (prédio e torre de vidro): cada um ganha um nome
## ("Centro Empresarial Atlântico") e cada andar acima do térreo uma empresa de verdade,
## de um setor de `data/world/escritorios.json` (advocacia, contabilidade, call center, TI,
## construtora, clínica, agência marítima perto do porto...). Empresa grande ocupa andares
## seguidos; sobra andar vago para locação. Como os ids do mapa mudam a cada bake, a escolha é
## feita ao abrir o jogo e sai sempre igual para o mesmo mapa.

const CFG := "res://data/world/escritorios.json"

var by_id: Dictionary = {}      ## id do prédio -> {nome, cidade, bairro, classe, andares, empresas}
var count: Dictionary = {}      ## setor -> quantas empresas
var floors_total := 0
var ms := 0
var cfg: Dictionary = {}

var _surnames: Array = []
var _used: Dictionary = {}
var _per_city: Dictionary = {}  ## "cidade|setor" -> empresas

static var _shared: OfficePlan = null
static var _shared_for: WorldData = null


static func of(data: WorldData, civic: CivicPlan) -> OfficePlan:
	if _shared == null or _shared_for != data:
		_shared = build(data, civic)
		_shared_for = data
	return _shared


static func build(data: WorldData, civic: CivicPlan) -> OfficePlan:
	var p := OfficePlan.new()
	var t0 := Time.get_ticks_msec()
	p._run(data, civic)
	p.ms = Time.get_ticks_msec() - t0
	return p


func info(id: int) -> Dictionary:
	return by_id.get(id, {})


## Empresa do andar (fi ≥ 1), ou {} no térreo e fora do plano.
func company(id: int, fi: int) -> Dictionary:
	for e: Dictionary in by_id.get(id, {}).get("empresas", []):
		if fi >= int(e["de"]) and fi <= int(e["ate"]):
			return e
	return {}


## Empresas de um dos setores, para as vagas do jogador: [[id do prédio, empresa], ...].
func companies_of(setores: Array) -> Array:
	var out: Array = []
	for id: int in by_id:
		for e: Dictionary in by_id[id]["empresas"]:
			if String(e["setor"]) in setores:
				out.append([id, e])
	return out


static func is_office(id: int, kind: int, flags: int, kinds: Array, estilo: String, shares: Dictionary) -> bool:
	## Prédio ou torre de vidro é sempre de escritórios. Fora isso vale a fração por estilo de
	## bairro de `vida.json` → "escritorios" (a mesma regra do RegionSim: centro alto, eixo,
	## centro velho...), com o mesmo sorteio pelo id.
	var k := String(kinds[kind]) if kind < kinds.size() else ""
	if (k == "predio" or k == "torre") and (flags & WorldCell.FL_GLASS) != 0:
		return true
	var share := float((shares.get(estilo, {}) as Dictionary).get(k, 0.0))
	return share >= 1.0 or (share > 0.0 and float(posmod(hash(id * 2654435761), 1000)) / 1000.0 < share)


# ------------------------------------------------------------------ escolha

func _run(data: WorldData, civic: CivicPlan) -> void:
	if not FileAccess.file_exists(CFG) or not data.ok:
		return
	cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/names.json"))
	var avoid: Array = civic._cfg.get("sobrenomes_evitar", []) if civic else []
	_surnames = (names.get("sobrenomes", ["Silva"]) as Array).filter(func(x: String) -> bool: return not x in avoid)
	var kinds: Array = data.meta.get("tipos_predio", [])
	var vida: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/vida.json")) if FileAccess.file_exists("res://data/world/vida.json") else {}
	var shares: Dictionary = vida.get("escritorios", {}).get("estilos", {})
	var commerce := CommercePlan.of(data, civic)    # loja no térreo do plano fica loja
	var n := data._pred_n
	var arr := data._pred.slice(8, 8 + n * 24).to_int32_array()
	for i in n:
		var b := i * 6
		var a3 := arr[b + 3]
		var a4 := arr[b + 4]
		var kind := (a3 >> 24) & 0xff
		var flags := (a4 >> 8) & 0xff
		var fl := maxi(1, (a3 >> 16) & 0xff)
		if fl < 2 or (civic and civic.by_id.has(i)) or commerce.by_id.has(i):
			continue
		var x := data._pred.decode_float(8 + i * 24)
		var z := data._pred.decode_float(8 + i * 24 + 4)
		var dist := (a4 >> 16) & 0xffff
		var di: Dictionary = data.districts[dist - 1] if dist >= 1 and dist <= data.districts.size() else data.district_info(x, z)
		if not is_office(i, kind, flags, kinds, String(di.get("estilo", "")), shares):
			continue
		_plan_building(i, fl, di)


func _plan_building(id: int, nfl: int, di: Dictionary) -> void:
	var setores: Dictionary = cfg.get("setores", {})
	var cls := CommercePlan._cls(String(di.get("classe", "C")), id)
	var estilo := String(di.get("estilo", ""))
	var e := {"cidade": String(di.get("cidade", "")), "bairro": String(di.get("nome", "")), "classe": cls, "andares": nfl}
	e["nome"] = _name(id, "predio", e, 0)
	var empresas: Array = []
	var used := {}
	var f := 1
	var k := 0
	while f < nfl:
		var s := _pick(id * 97 + k * 31, setores, used, cls, estilo, String(e["cidade"]))
		var q: Dictionary = setores[s]
		var span: Array = q.get("andares", [1, 1])
		var want := int(span[0]) + CivicPlan._h(id * 13 + k * 7) % maxi(1, int(span[1]) - int(span[0]) + 1)
		want = clampi(want, 1, nfl - f)
		var emp := {"setor": s, "de": f, "ate": f + want - 1}
		emp["nome"] = _name(id * 7 + k, s, e, k + 1)
		empresas.append(emp)
		count[s] = int(count.get(s, 0)) + 1
		if s != "vago":
			used[s] = int(used.get(s, 0)) + 1
			var ck := "%s|%s" % [e["cidade"], s]
			_per_city[ck] = int(_per_city.get(ck, 0)) + 1
		f += want
		k += 1
	e["empresas"] = empresas
	floors_total += nfl
	by_id[id] = e


func _pick(seed: int, setores: Dictionary, used: Dictionary, cls: String, estilo: String, city: String) -> String:
	## Sorteio pelo peso; o setor que já está no prédio vale menos (dois escritórios de advocacia
	## na mesma torre acontece, dez não); "max_cidade" limita sede regional e afins.
	var opts: Array = []
	var total := 0.0
	var repeat := float(cfg.get("repeticao", 0.35))
	for s: String in setores:
		var q: Dictionary = setores[s]
		if q.has("max_cidade") and int(_per_city.get("%s|%s" % [city, s], 0)) >= int(q["max_cidade"]):
			continue
		if q.get("unico_predio", false) and used.has(s):
			continue
		var w := float(q.get("peso", 1.0)) * float((q.get("classe", {}) as Dictionary).get(cls, 1.0))
		w *= pow(repeat, float(used.get(s, 0)))
		if q.has("porto") and (estilo == "porto" or estilo == "centro_historico" or estilo == "industrial"):
			w *= float(q["porto"])
		if w > 0.0:
			opts.append([s, w])
			total += w
	if opts.is_empty():
		return "vago"
	var r := float(CivicPlan._h(seed) % 100000) / 100000.0 * total
	for o: Array in opts:
		r -= float(o[1])
		if r <= 0.0:
			return String(o[0])
	return String(opts[-1][0])


func _name(id: int, kind: String, e: Dictionary, salt: int) -> String:
	## Nome único na cidade (o andar vago não precisa).
	var pats: Array = cfg.get("nomes", {}).get(kind, [kind])
	var s := ""
	for attempt in 16:
		s = _fill(String(pats[CivicPlan._h(id * 17 + attempt * 53 + salt) % pats.size()]), id * 5 + salt, attempt, e)
		var key := "%s|%s" % [e["cidade"], s]
		if kind == "vago" or not _used.has(key):
			_used[key] = true
			return s
	# rede com várias unidades na cidade: "Aliança Idiomas · Unidade Centro", depois II, III...
	var base := "%s · Unidade %s" % [s, e["bairro"]]
	var out := base
	var k := 2
	while _used.has("%s|%s" % [e["cidade"], out]):
		out = "%s %s" % [base, CommercePlan._roman(k)]
		k += 1
	_used["%s|%s" % [e["cidade"], out]] = true
	return out


func _fill(pat: String, id: int, attempt: int, e: Dictionary) -> String:
	var s := pat.replace("{bairro}", String(e["bairro"])).replace("{cidade}", String(e["cidade"]))
	var k := 0
	var taken: Array = []
	while "{sobrenome}" in s:
		var sn := String(_surnames[CivicPlan._h(id * 3 + attempt * 11 + k * 101) % _surnames.size()])
		k += 1
		if sn in taken and k < 8:
			continue
		taken.append(sn)
		s = _replace_first(s, "{sobrenome}", sn)
	while "{lista:" in s:
		var a := s.find("{lista:")
		var b := s.find("}", a)
		var lname := s.substr(a + 7, b - a - 7)
		var lst: Array = cfg.get("listas", {}).get(lname, [""])
		s = s.substr(0, a) + String(lst[CivicPlan._h(id * 31 + attempt * 7 + lname.length()) % lst.size()]) + s.substr(b + 1)
	return s


static func _replace_first(s: String, what: String, with: String) -> String:
	var i := s.find(what)
	return s if i < 0 else s.substr(0, i) + with + s.substr(i + what.length())
