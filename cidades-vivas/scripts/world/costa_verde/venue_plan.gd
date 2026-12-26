class_name VenuePlan
extends RefCounted
## Lugares grandes do mapa com prédios de função própria: autódromo (boxes, torre de controle,
## arquibancada, centro médico, bilheteria), zoológico (bilheteria, hospital veterinário),
## aeroporto (terminal, torre, hangar) e camping (recepção, banheiros). O nome da área, quando
## o mapa dá um, vale sobre o padrão de `lugares.json`. O fio do mapa marca cada lugar como área do mundo.json com a
## lista "predios": [{"uso": ..., "c": [x, z]}]; como os ids do predios.dat mudam a cada bake,
## o prédio é o de centro mais perto do ponto, achado ao abrir o jogo.
## Nomes e textos em `data/world/lugares.json`.

const CFG := "res://data/world/lugares.json"
const TIPOS := ["autodromo", "zoologico", "aeroporto", "camping"]
## uso genérico da lista que muda de sentido pelo lugar
const USO_LUGAR := {"camping": {"recepcao": "recepcao_camping", "banheiro": "banheiros_camping"}}
const REACH := 60.0     ## distância máxima entre o ponto da lista e o centro do prédio

var by_id: Dictionary = {}     ## id do prédio -> {uso, lugar, nome, lugar_nome, cidade, area}
var venues: Array = []         ## [{tipo, nome, cidade, c: Vector2, ids: [..]}]
var missing: Array = []        ## pontos da lista sem prédio perto (para o teste)
var cfg: Dictionary = {}
var ms := 0

static var _shared: VenuePlan = null
static var _shared_for: WorldData = null


static func of(data: WorldData) -> VenuePlan:
	if _shared == null or _shared_for != data:
		_shared = build(data)
		_shared_for = data
	return _shared


static func build(data: WorldData) -> VenuePlan:
	var p := VenuePlan.new()
	var t0 := Time.get_ticks_msec()
	if FileAccess.file_exists(CFG):
		p.cfg = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	p._run(data)
	p.ms = Time.get_ticks_msec() - t0
	return p


func info(id: int) -> Dictionary:
	return by_id.get(id, {})


func venue_of(id: int) -> Dictionary:
	var e: Dictionary = by_id.get(id, {})
	return venues[int(e["area"])] if not e.is_empty() else {}


func _run(data: WorldData) -> void:
	var names: Dictionary = cfg.get("nomes", {})
	var bnames: Dictionary = cfg.get("predios", {})
	for a: Dictionary in data.meta.get("areas", []):
		var tipo := String(a.get("tipo", ""))
		if not tipo in TIPOS:
			continue
		var c: Array = a.get("c", [0, 0])
		var cx := float(c[0])
		var cz := float(c[1])
		var di: Dictionary = data.district_info(cx, cz)
		var city := String(di.get("cidade", ""))
		if city == "":
			city = String(di.get("nome", "Costa Verde"))
		var vname := String(a.get("nome", "")) if String(a.get("nome", "")) != "" else String(names.get(tipo, "%s")) % city
		var v := {"tipo": tipo, "nome": vname, "cidade": city, "c": Vector2(cx, cz), "ids": []}
		var vi := venues.size()
		venues.append(v)
		for pd: Dictionary in a.get("predios", []):
			var uso := String(pd.get("uso", ""))
			uso = String(USO_LUGAR.get(tipo, {}).get(uso, uso))
			var pc: Array = pd.get("c", c)
			var id := _nearest(data, Vector2(float(pc[0]), float(pc[1])))
			if id < 0:
				missing.append({"lugar": vname, "uso": uso, "c": pc})
				continue
			var nm := String(bnames.get(uso, "%s")) % vname
			if uso == "terminal":
				nm = vname
			by_id[id] = {"uso": uso, "lugar": tipo, "nome": nm, "lugar_nome": vname, "cidade": city, "area": vi}
			(v["ids"] as Array).append(id)


func _nearest(data: WorldData, p: Vector2) -> int:
	var c0 := CostaVerde.cell_of(Vector3(p.x, 0, p.y))
	var best := -1
	var bd := REACH
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for b: Dictionary in data.buildings_in_cell(c0.x + dx, c0.y + dz):
				var id := int(b["id"])
				if by_id.has(id):
					continue
				var d := Vector2(float(b["x"]), float(b["z"])).distance_to(p)
				if d < bd:
					bd = d
					best = id
	return best
