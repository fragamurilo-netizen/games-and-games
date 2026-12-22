class_name MapPlaces
extends RefCounted
## Os lugares do mapa que viram ícone no minimapa e no mapa (M). Cada ícone é um prédio ou
## ponto que existe no jogo: serviços escolhidos pelo CivicPlan (hospital, delegacia, escola,
## mercado, hotel...), prédios do mapa grande por tipo (posto de combustível, igreja,
## rodoviária, estádio), prédios montados da cidade (padaria, bar, loja...) e pontos de ônibus.
## As categorias, ícones, cores e horários padrão ficam em data/world/mapa_icones.json.
## Serve para: desenhar (draw_icon), achar o mais próximo de uma categoria (nearest), achar o
## ícone embaixo do mouse e dizer se está aberto agora (status).

const CFG := "res://data/world/mapa_icones.json"
const GRID := 256.0

var cats: Array = []            ## categorias, na ordem de prioridade
var cat_by_id: Dictionary = {}  ## id -> categoria
var places: Array = []          ## {cat, nome, pos: Vector2, y, horario, dias, building}
var hidden: Dictionary = {}     ## categorias desligadas na legenda
var _grid: Dictionary = {}      ## Vector2i -> Array de índices
var _built := false
var _next_try := 0

static var shared: MapPlaces = null


static func of(game: Node) -> MapPlaces:
	if shared == null:
		shared = MapPlaces.new()
	if not shared._built and Time.get_ticks_msec() >= shared._next_try:
		shared._next_try = Time.get_ticks_msec() + 2000
		shared.build(game)
	return shared


func _init() -> void:
	if not FileAccess.file_exists(CFG):
		return
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CFG))
	cats = d.get("categorias", [])
	for i in cats.size():
		var c: Dictionary = cats[i]
		c["prio"] = i
		c["col"] = Color(String(c.get("cor", "#888888")))
		cat_by_id[String(c["id"])] = c


## Junta os lugares. Pode ser chamado de novo quando o mapa grande ficar pronto.
func build(game: Node) -> void:
	places.clear()
	_grid.clear()
	var by_uso := {}
	var by_tipo := {}
	var by_predio := {}
	var by_comercio := {}
	for c: Dictionary in cats:
		for t in c.get("comercio", []):
			by_comercio[String(t)] = c
		for u in c.get("usos", []):
			by_uso[String(u)] = c
		for t in c.get("tipos", []):
			by_tipo[String(t)] = c
		for p in c.get("predios", []):
			by_predio[String(p)] = c
	# prédios montados da cidade (têm horário de verdade)
	var city = game.get("city")
	var local_rect := Rect2()
	if city and city.get("buildings"):
		for b: Building in city.buildings:
			var pid := String(b.lot.get("predio", b.def.get("id", b.kind)))
			var c: Dictionary = by_predio.get(pid, {})
			if c.is_empty():
				continue
			var e := b.entrance_world
			_add(c, b.display_name if b.display_name != "" else String(c["nome"]), Vector2(e.x, e.z), e.y, b.hours, b.days, b)
			local_rect = Rect2(Vector2(e.x, e.z), Vector2.ZERO) if local_rect.size == Vector2.ZERO else local_rect.expand(Vector2(e.x, e.z))
		var cat_bus: Dictionary = {}
		for c: Dictionary in cats:
			if c.get("pontos_onibus", false):
				cat_bus = c
		if not cat_bus.is_empty():
			for st: Dictionary in city.get("bus_stops"):
				var sp: Vector3 = st["pos"]
				_add(cat_bus, String(st.get("name", st.get("nome", "Ponto de ônibus"))), Vector2(sp.x, sp.z), sp.y, [], [], null)
	# mapa grande: serviços (CivicPlan) e tipos de prédio
	var costa = game.get("costa")
	if costa and costa.get("ready_ok") and costa.data.ok:
		var data: WorldData = costa.data
		var civic: CivicPlan = CivicPlan._shared if CivicPlan._shared_for == data else null
		_built = civic != null
		if civic:
			for id: int in civic.by_id:
				var inf: Dictionary = civic.by_id[id]
				var uso := String(inf.get("uso", ""))
				var c: Dictionary = by_uso.get(uso, {})
				if c.is_empty():
					continue
				var bd := data.building(id)
				var nome := String(inf.get("nome", ""))
				if nome == "":
					nome = "%s · %s" % [String(c["nome"]), String(inf.get("bairro", ""))]
				var hr: Array = (c.get("horario_uso", {}) as Dictionary).get(uso, c.get("horario", []))
				var dy: Array = (c.get("dias_uso", {}) as Dictionary).get(uso, c.get("dias", []))
				_add(c, nome, Vector2(float(bd["x"]), float(bd["z"])), float(bd["base"]), hr, dy, null)
		if not by_tipo.is_empty():
			var kinds: Array = data.meta.get("tipos_predio", [])
			var want := {}
			for i in kinds.size():
				if by_tipo.has(String(kinds[i])):
					want[i] = by_tipo[String(kinds[i])]
			var n := (data._pred.size() - 8) / 24
			for id in n:
				var k := data._pred.decode_u8(8 + id * 24 + 15)
				if not want.has(k):
					continue
				var c: Dictionary = want[k]
				var bd := data.building(id)
				var at := Vector2(float(bd["x"]), float(bd["z"]))
				var bairro := String(costa.place_name(Vector3(at.x, 0.0, at.y))) if costa.has_method("place_name") else ""
				var nome := String(c["nome"]) if bairro == "" else "%s · %s" % [_singular(c), bairro]
				_add(c, nome, at, float(bd["base"]), c.get("horario", []), c.get("dias", []), null)
		for c: Dictionary in cats:
			if c.get("concessionarias", false):
				for l: Dictionary in DealershipPlan.of(data).lots:
					_add(c, String(l["nome"]), Vector2(l["x"], l["z"]), float(l["y"]), c.get("horario", []), c.get("dias", []), null)
		# comércio do mapa grande (CommercePlan, da frente dos prédios com função): padarias,
		# farmácias, bares, oficinas, bancos e lojas com nome próprio
		var com: Object = _commerce(game)
		if com == null and _commerce_class() != "":
			_built = false
		elif com and not by_comercio.is_empty():
			var all: Dictionary = com.get("by_id")
			for id: int in all:
				var inf: Dictionary = all[id]
				var tipo := String(inf.get("tipo", ""))
				var c: Dictionary = by_comercio.get(tipo, {})
				if c.is_empty():
					continue
				var bd := data.building(id)
				var nome := String(inf.get("nome", ""))
				if nome == "":
					nome = "%s · %s" % [_singular(c), String(inf.get("bairro", ""))]
				var hr: Array = (c.get("horario_comercio", {}) as Dictionary).get(tipo, c.get("horario", []))
				var dy: Array = (c.get("dias_comercio", {}) as Dictionary).get(tipo, c.get("dias", []))
				_add(c, nome, Vector2(float(bd["x"]), float(bd["z"])), float(bd["base"]), hr, dy, null)
	elif city and costa == null:
		_built = true


## Caminho do script CommercePlan, se o projeto tiver (vem com a frente dos prédios com função).
static func _commerce_class() -> String:
	for g: Dictionary in ProjectSettings.get_global_class_list():
		if String(g["class"]) == "CommercePlan":
			return String(g["path"])
	return ""


static func _commerce(game: Node) -> Object:
	var it = game.get("interiors")
	if it and is_instance_valid(it) and "commerce" in it and it.get("commerce") != null:
		return it.get("commerce")
	return null


func _singular(c: Dictionary) -> String:
	return String(c.get("singular", {"posto": "Posto de combustível", "igreja": "Igreja", "onibus": "Rodoviária", "estadio": "Estádio"}.get(String(c["id"]), c["nome"])))


func _add(c: Dictionary, nome: String, pos: Vector2, y: float, horario: Array, dias: Array, b: Building) -> void:
	var i := places.size()
	places.append({"cat": String(c["id"]), "nome": nome, "pos": pos, "y": y, "horario": horario if not horario.is_empty() else c.get("horario", []),
		"dias": dias if not dias.is_empty() else c.get("dias", []), "building": b})
	var k := Vector2i(floori(pos.x / GRID), floori(pos.y / GRID))
	if not _grid.has(k):
		_grid[k] = []
	(_grid[k] as Array).append(i)


## Lugares dentro do retângulo (em metros x, z), na ordem de prioridade da categoria.
func in_rect(r: Rect2, include_hidden := false) -> Array:
	var out: Array = []
	var a := Vector2i(floori(r.position.x / GRID), floori(r.position.y / GRID))
	var b := Vector2i(floori(r.end.x / GRID), floori(r.end.y / GRID))
	if (b.x - a.x + 1) * (b.y - a.y + 1) > 4000:
		for p: Dictionary in places:
			if r.has_point(p["pos"]) and (include_hidden or not hidden.has(p["cat"])):
				out.append(p)
	else:
		for gz in range(a.y, b.y + 1):
			for gx in range(a.x, b.x + 1):
				for i: int in _grid.get(Vector2i(gx, gz), []):
					var p: Dictionary = places[i]
					if r.has_point(p["pos"]) and (include_hidden or not hidden.has(p["cat"])):
						out.append(p)
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return int(cat_by_id[x["cat"]]["prio"]) < int(cat_by_id[y["cat"]]["prio"]))
	return out


## O lugar mais perto de uma categoria (de preferência um aberto agora).
func nearest(cat: String, from: Vector3, open_first := true) -> Dictionary:
	var best: Dictionary = {}
	var bd := INF
	var f := Vector2(from.x, from.z)
	for p: Dictionary in places:
		if p["cat"] != cat:
			continue
		var d: float = (p["pos"] as Vector2).distance_to(f)
		if open_first and is_open(p) == 0:
			d += 100000.0
		if d < bd:
			bd = d
			best = p
	return best


func count(cat: String) -> int:
	var n := 0
	for p: Dictionary in places:
		if p["cat"] == cat:
			n += 1
	return n


## 1 aberto, 0 fechado, -1 sem horário (abre sempre).
func is_open(p: Dictionary) -> int:
	var b: Building = p["building"]
	var h := Clock.hour_f()
	var wd := Clock.weekday()
	if b and not b.hours.is_empty():
		return 1 if b.is_open_at(h, wd) else 0
	var hr: Array = p["horario"]
	if hr.size() < 2:
		return -1
	var dias: Array = p["dias"]
	if not dias.is_empty():
		var ok := false
		for d in dias:
			if int(d) == wd:
				ok = true
		if not ok:
			return 0
	return 1 if Clock.in_window(h, float(hr[0]), float(hr[1])) else 0


func status(p: Dictionary) -> String:
	var o := is_open(p)
	if o < 0:
		return "Aberto 24 horas"
	var hr: Array = p["horario"]
	var b: Building = p["building"]
	if b and not b.hours.is_empty():
		hr = b.hours
	if hr.size() < 2:
		return "Aberto agora" if o == 1 else "Fechado agora"
	return ("Aberto até %s" % _hh(float(hr[1]))) if o == 1 else ("Fechado · abre às %s" % _hh(float(hr[0])))


static func _hh(h: float) -> String:
	h = fposmod(h, 24.0)
	var m := int(round((h - floorf(h)) * 60.0))
	return "%dh" % int(h) if m == 0 else "%dh%02d" % [int(h), m]


static func distance_text(m: float) -> String:
	return ("%d m" % (int(m / 10.0) * 10)) if m < 950.0 else ("%.1f km" % (m / 1000.0)).replace(".", ",")


# ------------------------------------------------------------------ desenho

## Ícone redondo com o desenho da categoria. r = raio em pixels.
static func draw_icon(ci: CanvasItem, p: Vector2, c: Dictionary, r := 7.5, dim := false) -> void:
	var col: Color = c["col"]
	if dim:
		col = col.lerp(Color(0.35, 0.37, 0.4), 0.55)
	var k := r / 7.5
	ci.draw_circle(p + Vector2(0.8, 1.2) * k, r + 0.5 * k, Color(0, 0, 0, 0.4))
	ci.draw_circle(p, r, col)
	ci.draw_arc(p, r, 0, TAU, 24, Color(1, 1, 1, 0.85), 1.3 * k, true)
	var w := Color(1, 1, 1, 0.96)
	var s := func(v: Vector2) -> Vector2: return p + v * k
	match String(c.get("icone", "")):
		"cruz":
			ci.draw_rect(Rect2(s.call(Vector2(-1.3, -4.2)), Vector2(2.6, 8.4) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-4.2, -1.3)), Vector2(8.4, 2.6) * k), w)
		"estrela":
			var star := PackedVector2Array()
			for i in 10:
				var rr := 4.6 if i % 2 == 0 else 1.9
				star.append(s.call(Vector2(0, -rr).rotated(i * PI / 5.0)))
			ci.draw_colored_polygon(star, w)
		"chama":
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(0, -4.8)), s.call(Vector2(3.4, 0.2)), s.call(Vector2(2.4, 3.6)),
				s.call(Vector2(-2.4, 3.6)), s.call(Vector2(-3.4, 0.2)), s.call(Vector2(-1.2, -1.6))]), w)
		"livro":
			ci.draw_rect(Rect2(s.call(Vector2(-4.4, -3.0)), Vector2(4.0, 6.0) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(0.4, -3.0)), Vector2(4.0, 6.0) * k), w)
		"cama":
			ci.draw_rect(Rect2(s.call(Vector2(-4.6, -0.4)), Vector2(9.2, 2.6) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-4.6, -2.8)), Vector2(3.0, 2.2) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-4.6, 2.2)), Vector2(1.2, 1.6) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(3.4, 2.2)), Vector2(1.2, 1.6) * k), w)
		"carrinho":
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(-4.4, -3.2)), s.call(Vector2(4.4, -3.2)), s.call(Vector2(3.2, 1.2)), s.call(Vector2(-3.0, 1.2))]), w)
			ci.draw_circle(s.call(Vector2(-2.2, 3.0)), 1.1 * k, w)
			ci.draw_circle(s.call(Vector2(2.2, 3.0)), 1.1 * k, w)
		"bomba":
			ci.draw_rect(Rect2(s.call(Vector2(-3.6, -4.2)), Vector2(5.0, 8.4) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-2.6, -3.2)), Vector2(3.0, 2.4) * k), col)
			ci.draw_line(s.call(Vector2(1.4, -2.0)), s.call(Vector2(3.8, -0.6)), w, 1.2 * k)
			ci.draw_line(s.call(Vector2(3.8, -0.6)), s.call(Vector2(3.8, 3.0)), w, 1.2 * k)
		"pao":
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(-4.6, 1.8)), s.call(Vector2(-3.6, -1.6)), s.call(Vector2(0, -3.0)),
				s.call(Vector2(3.6, -1.6)), s.call(Vector2(4.6, 1.8)), s.call(Vector2(0, 2.6))]), w)
			for x in [-1.8, 0.4, 2.4]:
				ci.draw_line(s.call(Vector2(x, -1.6)), s.call(Vector2(x - 0.8, 1.0)), col, 0.9 * k)
		"copo":
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(-3.6, -4.0)), s.call(Vector2(3.6, -4.0)), s.call(Vector2(0.6, 0.2)), s.call(Vector2(-0.6, 0.2))]), w)
			ci.draw_rect(Rect2(s.call(Vector2(-0.6, 0.0)), Vector2(1.2, 3.2) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-2.6, 3.0)), Vector2(5.2, 1.2) * k), w)
		"sacola":
			ci.draw_rect(Rect2(s.call(Vector2(-3.8, -1.6)), Vector2(7.6, 6.0) * k), w)
			ci.draw_arc(s.call(Vector2(0, -1.6)), 2.2 * k, PI, TAU, 10, w, 1.2 * k)
		"haltere":
			ci.draw_rect(Rect2(s.call(Vector2(-3.0, -0.6)), Vector2(6.0, 1.2) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-4.8, -3.0)), Vector2(2.0, 6.0) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(2.8, -3.0)), Vector2(2.0, 6.0) * k), w)
		"carro":
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(-5.0, 2.2)), s.call(Vector2(-5.0, -0.4)), s.call(Vector2(-3.2, -0.9)), s.call(Vector2(-1.8, -3.2)),
				s.call(Vector2(2.0, -3.2)), s.call(Vector2(3.6, -0.9)), s.call(Vector2(5.0, -0.4)), s.call(Vector2(5.0, 2.2))]), w)
			for x: float in [-2.8, 2.8]:
				ci.draw_circle(s.call(Vector2(x, 2.4)), 1.5 * k, w)
				ci.draw_circle(s.call(Vector2(x, 2.4)), 0.7 * k, col)
		"igreja":
			ci.draw_rect(Rect2(s.call(Vector2(-0.7, -4.8)), Vector2(1.4, 9.4) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-3.2, -2.4)), Vector2(6.4, 1.4) * k), w)
		"onibus":
			ci.draw_rect(Rect2(s.call(Vector2(-3.6, -4.2)), Vector2(7.2, 7.4) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-2.6, -3.2)), Vector2(5.2, 2.6) * k), col)
			ci.draw_circle(s.call(Vector2(-2.0, 1.6)), 0.8 * k, col)
			ci.draw_circle(s.call(Vector2(2.0, 1.6)), 0.8 * k, col)
			ci.draw_rect(Rect2(s.call(Vector2(-3.4, 3.2)), Vector2(1.4, 1.4) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(2.0, 3.2)), Vector2(1.4, 1.4) * k), w)
		"bola":
			ci.draw_arc(p, 4.4 * k, 0, TAU, 20, w, 1.3 * k, true)
			var pent := PackedVector2Array()
			for i in 5:
				pent.append(p + Vector2(0, -2.0 * k).rotated(i * TAU / 5.0))
			ci.draw_colored_polygon(pent, w)
		"talher":
			# garfo e faca
			ci.draw_rect(Rect2(s.call(Vector2(-2.9, -0.8)), Vector2(1.2, 5.4) * k), w)
			for x in [-3.9, -2.9, -1.9]:
				ci.draw_rect(Rect2(s.call(Vector2(x - 0.15, -4.6)), Vector2(0.5, 3.0) * k), w)
			ci.draw_rect(Rect2(s.call(Vector2(-3.9, -1.9)), Vector2(2.5, 1.2) * k), w)
			ci.draw_colored_polygon(PackedVector2Array([s.call(Vector2(1.6, -4.6)), s.call(Vector2(3.6, -2.0)), s.call(Vector2(3.0, 0.2)),
				s.call(Vector2(2.9, 4.6)), s.call(Vector2(1.7, 4.6)), s.call(Vector2(1.7, 0.2))]), w)
		"chave":
			# chave de boca
			ci.draw_line(s.call(Vector2(-3.4, 3.4)), s.call(Vector2(1.6, -1.6)), w, 1.8 * k)
			ci.draw_arc(s.call(Vector2(2.4, -2.4)), 2.1 * k, PI * 0.95, PI * 2.55, 10, w, 1.5 * k)
		"cifrao":
			ci.draw_arc(s.call(Vector2(0, -1.5)), 2.0 * k, PI * 0.1, PI * 1.5, 10, w, 1.3 * k)
			ci.draw_arc(s.call(Vector2(0, 1.5)), 2.0 * k, -PI * 0.5, PI * 0.9, 10, w, 1.3 * k)
			ci.draw_line(s.call(Vector2(0, -4.8)), s.call(Vector2(0, 4.8)), w, 1.1 * k)
		_:
			ci.draw_circle(p, 2.4 * k, w)
