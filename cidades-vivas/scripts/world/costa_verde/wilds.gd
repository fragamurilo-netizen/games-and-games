class_name Wilds
extends RefCounted
## Onde fica cada coisa do campo e do mato no mapa de Costa Verde (regras em
## data/world/campo.json): lagoas, cabanas no meio da mata (algumas abandonadas), casas de campo na
## beira das estradas de terra, acampamentos, cavernas nas encostas, mirantes nos picos, cachoeiras
## nos trechos íngremes dos rios, povoados nas estradas do interior e as trilhas que ligam tudo.
##
## Tudo é sorteado uma vez, ao carregar o mapa, com semente fixa por célula de 250 m: o mesmo lugar
## sempre tem a mesma coisa. Depois de pronto é só leitura (as células são montadas em threads).
## Também guarda os "ajustes de chão": a cova de cada lagoa e o platô de cada construção, que a
## WorldData.base_height aplica no relevo.

const CELL := 250.0
const KINDS := ["lagoa", "cabana", "casa_campo", "acampamento", "caverna", "mirante", "povoado", "cachoeira"]
const RURAL_ROADS := [WorldData.ESTRADA_TERRA, WorldData.VICINAL, WorldData.RODOVIA, WorldData.RUA]

# O índice pertence ao WorldData. Uma referência forte de volta retinha o mapa inteiro
# (inclusive os .dat) depois de sair da partida.
var _world: WeakRef
var data: WorldData:
	get: return _world.get_ref()
var cache_hit := false
var cfg: Dictionary = {}
var mtn: Dictionary = {}
var sites: Array = []                 # [{id, tipo, x, z, rot, r, nome, ...}]
var trails: Array = []                # [{pts: PackedVector2Array, a, b}]
var _site_cells: Dictionary = {}      # Vector2i -> Array de índices em sites
var _trail_cells: Dictionary = {}     # Vector2i -> Array de índices em trails
var _mods: Dictionary = {}            # Vector2i -> Array de ajustes de chão [tipo, x, z, r, y, extra...]
var _biome_names: Array = []
var counts: Dictionary = {}
var river_skip: Dictionary = {}     # nome do rio -> [[i0, i1]] trechos que viraram cachoeira
var dbg: Dictionary = {}
var ms_index := 0.0


func setup(d: WorldData) -> void:
	_world = weakref(d)
	var f := FileAccess.open("res://data/world/campo.json", FileAccess.READ)
	if f:
		cfg = JSON.parse_string(f.get_as_text())
	mtn = cfg.get("montanha", {})
	_biome_names = data.meta.get("biomas", [])
	var t0 := Time.get_ticks_usec()
	var saved := d.cache.read_entry("campo", d.cache.signature)
	if saved.has_all(["sites", "trails", "site_cells", "trail_cells", "mods", "counts", "river_skip", "dbg"]):
		sites = saved["sites"]
		trails = saved["trails"]
		_site_cells = saved["site_cells"]
		_trail_cells = saved["trail_cells"]
		_mods = saved["mods"]
		counts = saved["counts"]
		river_skip = saved["river_skip"]
		dbg = saved["dbg"]
		cache_hit = true
	else:
		_index_all()
		d.cache.write_entry("campo", d.cache.signature, snapshot())
	ms_index = (Time.get_ticks_usec() - t0) / 1000.0


func snapshot() -> Dictionary:
	return {"sites": sites, "trails": trails, "site_cells": _site_cells, "trail_cells": _trail_cells,
		"mods": _mods, "counts": counts, "river_skip": river_skip, "dbg": dbg}


# ------------------------------------------------------------------ consultas

func sites_in_cell(cx: int, cz: int) -> Array:
	var out: Array = []
	for i: int in _site_cells.get(Vector2i(cx, cz), []):
		out.append(sites[i])
	return out


func trails_in_cell(cx: int, cz: int) -> Array:
	var out: Array = []
	for i: int in _trail_cells.get(Vector2i(cx, cz), []):
		out.append(trails[i])
	return out


func sites_near(p: Vector3, radius: float, tipo := "") -> Array:
	var out: Array = []
	var c0 := Vector2i(int(floor(p.x / CELL)), int(floor(p.z / CELL)))
	var rc := int(ceil(radius / CELL))
	var seen := {}
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			for i: int in _site_cells.get(c0 + Vector2i(dx, dz), []):
				if seen.has(i):
					continue
				seen[i] = true
				var s: Dictionary = sites[i]
				if tipo != "" and s["tipo"] != tipo:
					continue
				if Vector2(float(s["x"]) - p.x, float(s["z"]) - p.z).length() <= radius:
					out.append(s)
	return out


func home_cell(s: Dictionary) -> Vector2i:
	return Vector2i(int(floor(float(s["x"]) / CELL)), int(floor(float(s["z"]) / CELL)))


func biome_name(x: float, z: float) -> String:
	var b := data.biome_at(x, z)
	return String(_biome_names[b]) if b < _biome_names.size() else ""


func in_pond(x: float, z: float) -> Dictionary:
	## A lagoa que cobre o ponto (vazio se nenhuma).
	for m: Array in _mods.get(Vector2i(int(floor(x / CELL)), int(floor(z / CELL))), []):
		if m[0] != 0:
			continue
		if _pond_d(m, x, z) < 1.0:
			return sites[int(m[8])]
	return {}


# ------------------------------------------------------------------ relevo

## Ajustes de chão no ponto: cova das lagoas e platô das construções. Chamado pela
## WorldData.base_height depois do relevo e do ruído.
func carve(x: float, z: float, hh: float) -> float:
	var arr: Array = _mods.get(Vector2i(int(floor(x / CELL)), int(floor(z / CELL))), [])
	if arr.is_empty():
		return hh
	for m: Array in arr:
		if m[0] == 0:
			# lagoa: [0, x, z, r, nível, fundo, sx, rot, site]
			var d := _pond_d(m, x, z)
			if d >= 1.4:
				continue
			var lvl: float = m[4]
			if d < 1.0:
				hh = minf(hh, lvl - 0.3 - float(m[5]) * (1.0 - d * d))
			else:
				var t := smoothstep(1.0, 1.4, d)
				hh = lerpf(minf(hh, lvl + 0.18), hh, t)
		elif m[0] == 2:
			hh = _fall_carve(m, x, z, hh)
		else:
			# platô: [1, x, z, r, y]
			var dx: float = x - float(m[1])
			var dz: float = z - float(m[2])
			var d := sqrt(dx * dx + dz * dz)
			var r: float = m[3]
			if d >= r * 1.9:
				continue
			var t := smoothstep(r, r * 1.9, d)
			hh = lerpf(float(m[4]), hh, t)
	return hh


## Cachoeira: o leito do rio vira escada (poços planos e quedas de pedra) no trecho íngreme.
## [2, meio x, meio z, -, topo x, topo z, topo y, queda, degraus, dir x, dir z, comprimento, meia largura]
static func _fall_carve(m: Array, x: float, z: float, hh: float) -> float:
	var rx: float = x - float(m[4])
	var rz: float = z - float(m[5])
	var ux: float = m[9]
	var uz: float = m[10]
	var Lr: float = m[11]
	var hw: float = m[12]
	var along := rx * ux + rz * uz
	var t := along / Lr
	if t < -0.08 or t > 1.12:
		return hh
	var side := absf(rx * uz - rz * ux)
	if side > hw + 12.0:
		return hh
	var bed := fall_level(m, t) - 0.9
	var k := smoothstep(hw * 0.75, hw + 11.0, side)
	# nas pontas o efeito some aos poucos
	var e := smoothstep(-0.08, 0.0, t) * (1.0 - smoothstep(1.0, 1.12, t))
	return minf(hh, lerpf(hh, lerpf(bed, hh, k), e))


static func fall_level(m: Array, t: float) -> float:
	## Nível da água no trecho t (0 = topo, 1 = pé da cachoeira): degraus com queda no começo de cada um.
	var n: int = int(m[8])
	var tt := clampf(t, 0.0, 1.0)
	return float(m[6]) - float(m[7]) * ceilf(maxf(tt, 0.0001) * n) / n


func fall_mod(s: Dictionary) -> Array:
	for m: Array in _mods.get(home_cell(s), []):
		if m[0] == 2 and is_equal_approx(float(m[1]), float(s["x"])) and is_equal_approx(float(m[2]), float(s["z"])):
			return m
	return []


static func _pond_d(m: Array, x: float, z: float) -> float:
	var dx: float = x - float(m[1])
	var dz: float = z - float(m[2])
	var rot: float = m[7]
	var c := cos(rot)
	var s := sin(rot)
	var lx := dx * c - dz * s
	var lz := dx * s + dz * c
	var r: float = m[3]
	var sx: float = m[6]
	# borda irregular: o raio varia com o ângulo
	var ang := atan2(lz, lx)
	var wob := 1.0 + 0.12 * sin(ang * 3.0 + r) + 0.07 * sin(ang * 5.0 + r * 1.7)
	return sqrt((lx / (r * sx)) * (lx / (r * sx)) + (lz / (r / sx)) * (lz / (r / sx))) / wob


static func pond_outline(s: Dictionary, n := 40) -> PackedVector2Array:
	## Contorno da água da lagoa (mesma borda irregular da cova).
	var out := PackedVector2Array()
	var r: float = s["r"]
	var sx: float = s["sx"]
	var rot: float = s["rot"]
	var c := cos(rot)
	var sn := sin(rot)
	for i in n:
		var ang := TAU * i / n
		var wob := 1.0 + 0.12 * sin(ang * 3.0 + r) + 0.07 * sin(ang * 5.0 + r * 1.7)
		var lx := cos(ang) * r * sx * wob * 1.03
		var lz := sin(ang) * r / sx * wob * 1.03
		# volta do sistema local (inverso da rotação usada em _pond_d)
		out.append(Vector2(float(s["x"]) + lx * c + lz * sn, float(s["z"]) - lx * sn + lz * c))
	return out


## Detalhe das serras: cristas e ravinas, mais fortes no alto e nas encostas íngremes.
static func ridged(x: float, z: float) -> float:
	var a := 1.0 - absf(WorldData._vnoise(x / 170.0, z / 170.0) * 2.0 - 1.0)
	var b := 1.0 - absf(WorldData._vnoise(x / 73.0 + 3.1, z / 73.0 - 7.3) * 2.0 - 1.0)
	var c := 1.0 - absf(WorldData._vnoise(x / 31.0 - 11.7, z / 31.0 + 5.9) * 2.0 - 1.0)
	return a * a * 0.5 + b * b * 0.32 + c * 0.18 - 0.42


# ------------------------------------------------------------------ índice

func _r(cx: int, cz: int, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(cx, cz, salt)) & 0x7fffffff
	return r


func _pick_name(group: String, r: RandomNumberGenerator) -> String:
	var arr: Array = (cfg.get("nomes", {}) as Dictionary).get(group, [])
	return String(arr[r.randi() % arr.size()]) if not arr.is_empty() else ""


func _ok_ground(x: float, z: float, road_ok := false) -> bool:
	if data.pa_rect.grow(300.0).has_point(Vector2(x, z)):
		return false
	if data.flags_at(x, z) & ((0 if road_ok else WorldData.F_VIA) | WorldData.F_AGUA | WorldData.F_URB):
		return false
	var b := data.biome_at(x, z)
	if b == WorldData.OCEANO or b == WorldData.LEITO or b == WorldData.URBANO:
		return false
	return data.raster_height(x, z) > data.sea_level + 1.5


func _relief(x: float, z: float, r: float) -> float:
	var lo := 1e9
	var hi := -1e9
	for k in 9:
		var p := Vector2(x, z) if k == 8 else Vector2(x, z) + Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * r
		var h := data.raster_height(p.x, p.y)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


func _slope(x: float, z: float) -> Vector2:
	## Gradiente do relevo (m/m), em x e z.
	return Vector2(data.raster_height(x + 12.0, z) - data.raster_height(x - 12.0, z),
		data.raster_height(x, z + 12.0) - data.raster_height(x, z - 12.0)) / 24.0


func _clear_of_buildings(x: float, z: float, r: float) -> bool:
	var c := Vector2i(int(floor(x / CELL)), int(floor(z / CELL)))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in data._cell_ids(data._pred_idx, c.x + dx, c.y + dz):
				var b := data.building(id)
				if Vector2(float(b["x"]) - x, float(b["z"]) - z).length() < r + maxf(float(b["w"]), float(b["d"])):
					return false
	return true


func _clear_of_sites(x: float, z: float, r: float, mine: Array) -> bool:
	for s: Dictionary in mine:
		if Vector2(float(s["x"]) - x, float(s["z"]) - z).length() < r + float(s["r"]) + 12.0:
			return false
	return true


func _spot(r: RandomNumberGenerator, cx: int, cz: int, biomes: Array, rad: float, flat: float, mine: Array) -> Vector2:
	for tries in 10:
		var x := cx * CELL + r.randf_range(rad + 6.0, CELL - rad - 6.0)
		var z := cz * CELL + r.randf_range(rad + 6.0, CELL - rad - 6.0)
		if not biomes.is_empty() and not biome_name(x, z) in biomes:
			continue
		if not _ok_ground(x, z):
			continue
		var bad := false
		for k in 6:
			var q := Vector2(x, z) + Vector2(cos(k * TAU / 6.0), sin(k * TAU / 6.0)) * rad
			if data.flags_at(q.x, q.y) & (WorldData.F_VIA | WorldData.F_AGUA | WorldData.F_URB):
				bad = true
				break
		if bad:
			continue
		if flat > 0.0 and _relief(x, z, rad) > flat:
			continue
		if not _clear_of_sites(x, z, rad, mine):
			continue
		if not _clear_of_buildings(x, z, rad + 6.0):
			continue
		return Vector2(x, z)
	return Vector2.INF


func _add(s: Dictionary) -> void:
	s["id"] = sites.size()
	sites.append(s)
	counts[s["tipo"]] = int(counts.get(s["tipo"], 0)) + 1
	var r: float = float(s.get("r", 10.0)) * 1.5 + 4.0
	var x: float = s["x"]
	var z: float = s["z"]
	for cz in range(int(floor((z - r) / CELL)), int(floor((z + r) / CELL)) + 1):
		for cx in range(int(floor((x - r) / CELL)), int(floor((x + r) / CELL)) + 1):
			var k := Vector2i(cx, cz)
			if not _site_cells.has(k):
				_site_cells[k] = []
			(_site_cells[k] as Array).append(s["id"])


func _add_mod(m: Array, reach: float) -> void:
	var x: float = m[1]
	var z: float = m[2]
	for cz in range(int(floor((z - reach) / CELL)), int(floor((z + reach) / CELL)) + 1):
		for cx in range(int(floor((x - reach) / CELL)), int(floor((x + reach) / CELL)) + 1):
			var k := Vector2i(cx, cz)
			if not _mods.has(k):
				_mods[k] = []
			(_mods[k] as Array).append(m)


func _pad(x: float, z: float, r: float) -> float:
	## Platô de chão para uma construção; devolve a altura dele.
	var y := data.raster_height(x, z) + 0.05
	_add_mod([1, x, z, r, y], r * 1.9 + 2.0)
	return y


func _index_all() -> void:
	var L: Dictionary = cfg.get("lugares", {})
	var cx0 := int(floor(data.x0 / CELL))
	var cz0 := int(floor(data.z0 / CELL))
	var cx1 := int(floor((data.x0 + data.w * data.res) / CELL))
	var cz1 := int(floor((data.z0 + data.h * data.res) / CELL))
	for cz in range(cz0, cz1):
		for cx in range(cx0, cx1):
			var mx := (cx + 0.5) * CELL
			var mz := (cz + 0.5) * CELL
			var hc := data.raster_height(mx, mz)
			if hc < data.sea_level + 1.0 and data.raster_height(cx * CELL, cz * CELL) < data.sea_level + 1.0:
				continue
			if data.pa_rect.grow(400.0).has_point(Vector2(mx, mz)):
				continue
			var built := data._cell_ids(data._pred_idx, cx, cz).size()
			if built > 6:
				continue
			_cell_sites(cx, cz, L, hc)
	_villages(L.get("povoado", {}))
	_paddocks(L.get("piquete", {}))
	_waterfalls(L.get("cachoeira", {}))
	_trails(L.get("trilha", {}))


func _cell_sites(cx: int, cz: int, L: Dictionary, hc: float) -> void:
	var r := _r(cx, cz, 4243)
	var mine: Array = []
	# lagoa
	var ld: Dictionary = L.get("lagoa", {})
	if r.randf() < float(ld.get("chance", 0.0)):
		var rr: Array = ld.get("raio", [14.0, 36.0])
		var rad := r.randf_range(float(rr[0]), float(rr[1]))
		var p := _spot(r, cx, cz, ld.get("biomas", []), rad * 1.3, float(ld.get("desnivel_max", 5.0)), mine)
		if p != Vector2.INF:
			var rim := 1e9
			for k in 12:
				var q := p + Vector2(cos(k * TAU / 12.0), sin(k * TAU / 12.0)) * rad * 1.2
				rim = minf(rim, data.raster_height(q.x, q.y))
			var fd: Array = ld.get("fundo", [1.6, 3.4])
			var s := {"tipo": "lagoa", "x": p.x, "z": p.y, "r": rad, "rot": r.randf() * TAU, "sx": r.randf_range(0.75, 1.3),
				"nivel": rim - 0.45, "fundo": r.randf_range(float(fd[0]), float(fd[1])), "nome": _pick_name("lagoa", r)}
			_add(s)
			mine.append(s)
			_add_mod([0, p.x, p.y, rad, s["nivel"], s["fundo"], s["sx"], s["rot"], s["id"]], rad * 1.8 + 2.0)
	# cabana no mato
	var cd: Dictionary = L.get("cabana", {})
	if r.randf() < float(cd.get("chance", 0.0)):
		var p := _spot(r, cx, cz, cd.get("biomas", []), 9.0, 3.5, mine)
		if p != Vector2.INF:
			var s := {"tipo": "cabana", "x": p.x, "z": p.y, "r": 9.0, "rot": r.randf() * TAU, "w": r.randf_range(5.0, 7.0), "d": r.randf_range(4.2, 5.6),
				"abandonada": r.randf() < float(cd.get("abandonada", 0.2)), "semente": r.randi() % 10000}
			s["y"] = _pad(p.x, p.y, 7.5)
			_add(s)
			mine.append(s)
	# casa de campo na beira da estrada
	var hd: Dictionary = L.get("casa_campo", {})
	if r.randf() < float(hd.get("chance", 0.0)) and data._cell_ids(data._vias_idx, cx, cz).size() > 0:
		var s := _roadside_house(r, cx, cz, hd, mine)
		if not s.is_empty():
			_add(s)
			mine.append(s)
	# acampamento
	var ad: Dictionary = L.get("acampamento", {})
	if r.randf() < float(ad.get("chance", 0.0)):
		var p := _spot(r, cx, cz, ad.get("biomas", []), 12.0, 3.0, mine)
		if p != Vector2.INF:
			var water := _water_dir(p, 130.0)
			if water != Vector2.ZERO or r.randf() > float(ad.get("perto_agua", 0.5)):
				var nb: Array = ad.get("barracas", [2, 5])
				var s := {"tipo": "acampamento", "x": p.x, "z": p.y, "r": 12.0, "rot": (atan2(water.x, water.y) if water != Vector2.ZERO else r.randf() * TAU),
					"barracas": r.randi_range(int(nb[0]), int(nb[1])), "semente": r.randi() % 10000, "nome": _pick_name("acampamento", r)}
				s["y"] = _pad(p.x, p.y, 10.0)
				_add(s)
				mine.append(s)
	# caverna (lapa) na encosta
	var kd: Dictionary = L.get("caverna", {})
	if r.randf() < float(kd.get("chance", 0.0)) and hc > float(kd.get("altura_min", 120.0)):
		for tries in 8:
			var x := cx * CELL + r.randf_range(20.0, CELL - 20.0)
			var z := cz * CELL + r.randf_range(20.0, CELL - 20.0)
			if not biome_name(x, z) in (kd.get("biomas", []) as Array) or not _ok_ground(x, z):
				continue
			var g := _slope(x, z)
			if g.length() < float(kd.get("inclinacao_min", 0.28)) or not _clear_of_sites(x, z, 14.0, mine):
				continue
			# a boca olha morro abaixo
			var s := {"tipo": "caverna", "x": x, "z": z, "r": 11.0, "rot": atan2(-g.x, -g.y), "y": data.raster_height(x, z),
				"semente": r.randi() % 10000, "nome": _pick_name("caverna", r)}
			# o salão entra morro adentro: o chão de lá fica no nível da boca
			var inward := -Vector2(sin(float(s["rot"])), cos(float(s["rot"])))
			var ch := Vector2(x, z) + inward * 7.0
			_add_mod([1, ch.x, ch.y, 6.5, float(s["y"]) + 0.1], 6.5 * 1.9 + 2.0)
			_add_mod([1, x, z, 4.0, float(s["y"]) + 0.1], 4.0 * 1.9 + 2.0)
			_add(s)
			mine.append(s)
			break
	# mirante no pico
	var md: Dictionary = L.get("mirante", {})
	if hc > float(md.get("altura_min", 380.0)):
		var best := Vector2(mx_of(cx), mx_of(cz))
		var bh := -1e9
		for j in 4:
			for i in 4:
				var x := cx * CELL + (i + 0.5) * CELL / 4.0
				var z := cz * CELL + (j + 0.5) * CELL / 4.0
				var h := data.raster_height(x, z)
				if h > bh:
					bh = h
					best = Vector2(x, z)
		var peak := true
		for k in 8:
			var q := best + Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * 160.0
			if data.raster_height(q.x, q.y) > bh:
				peak = false
				break
		if peak and r.randf() < float(md.get("chance", 0.3)) and _ok_ground(best.x, best.y) and _clear_of_sites(best.x, best.y, 8.0, mine):
			var s := {"tipo": "mirante", "x": best.x, "z": best.y, "r": 6.0, "rot": r.randf() * TAU, "semente": r.randi() % 10000, "nome": _pick_name("mirante", r)}
			s["y"] = _pad(best.x, best.y, 5.0)
			_add(s)
			mine.append(s)


static func mx_of(c: int) -> float:
	return (c + 0.5) * CELL


func _water_dir(p: Vector2, reach: float) -> Vector2:
	## Rumo da água mais perto (rio, lago) até `reach` metros; zero se não houver.
	for ring: float in [40.0, 80.0, reach]:
		for k in 12:
			var d := Vector2(cos(k * TAU / 12.0), sin(k * TAU / 12.0))
			var q := p + d * ring
			if data.flags_at(q.x, q.y) & WorldData.F_AGUA or data.biome_at(q.x, q.y) == WorldData.LEITO:
				return d
	return Vector2.ZERO


func _roadside_house(r: RandomNumberGenerator, cx: int, cz: int, hd: Dictionary, mine: Array) -> Dictionary:
	var roads := data.roads_in_cell(cx, cz)
	# Array.shuffle() usa a semente global: casas mudavam de lugar entre duas aberturas,
	# descolando o índice dos platôs e da geometria gravada.
	for i in range(roads.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var tmp: Dictionary = roads[i]
		roads[i] = roads[j]
		roads[j] = tmp
	for rd: Dictionary in roads:
		if not int(rd["cls"]) in RURAL_ROADS:
			continue
		var pts: PackedVector3Array = rd["pts"]
		if pts.size() < 2:
			continue
		for tries in 5:
			var i := r.randi() % (pts.size() - 1)
			var a := pts[i]
			var b := pts[i + 1]
			var t := r.randf()
			var p := a.lerp(b, t)
			if int(floor(p.x / CELL)) != cx or int(floor(p.z / CELL)) != cz:
				continue
			var tg := Vector2(b.x - a.x, b.z - a.z).normalized()
			var nrm := Vector2(-tg.y, tg.x) * (1.0 if r.randf() < 0.5 else -1.0)
			var off: Array = hd.get("afastamento", [16.0, 32.0])
			var q := Vector2(p.x, p.z) + nrm * (float(rd["hw"]) + r.randf_range(float(off[0]), float(off[1])))
			if not biome_name(q.x, q.y) in (hd.get("biomas", []) as Array) or not _ok_ground(q.x, q.y):
				continue
			if _relief(q.x, q.y, 10.0) > 4.0 or not _clear_of_sites(q.x, q.y, 14.0, mine) or not _clear_of_buildings(q.x, q.y, 14.0):
				continue
			# frente (+Z) virada para a estrada
			var s := {"tipo": "casa_campo", "x": q.x, "z": q.y, "r": 15.0, "rot": atan2(-nrm.x, -nrm.y),
				"w": r.randf_range(8.0, 11.5), "d": r.randf_range(7.0, 9.0), "pal": r.randi() % 256, "semente": r.randi() % 10000,
				"estrada": [p.x, p.z]}
			s["y"] = _pad(q.x, q.y, 13.0)
			return s
	return {}


# ------------------------------------------------------------------ piquetes (cavalos)

func _paddocks(pd: Dictionary) -> void:
	## Piquete cercado com baia atrás de cada sítio, celeiro e casa de campo: é ali que ficam os
	## cavalos (e não soltos no meio do pasto).
	var chance := float(pd.get("chance", 0.7))
	var owners: Array = []
	for i in data._pred_n:
		var k := data._pred.decode_u8(8 + i * 24 + 15)
		if k == WorldCell.K_SITIO or k == WorldCell.K_CELEIRO:
			owners.append(data.building(i))
	for s: Dictionary in sites.duplicate():
		if s["tipo"] == "casa_campo":
			owners.append({"id": -1000 - int(s["id"]), "x": s["x"], "z": s["z"], "w": float(s["w"]) + 22.0, "d": float(s["d"]) + 22.0, "rot": s["rot"]})
	for b: Dictionary in owners:
		var r := _r(int(b["id"]), 3, 6151)
		if r.randf() > chance:
			continue
		var rot: float = b["rot"]
		var bas := Basis(Vector3.UP, rot)
		var pw := r.randf_range(26.0, 44.0)
		var pdp := r.randf_range(22.0, 36.0)
		var placed := false
		for side: Vector3 in [Vector3(0, 0, -1), Vector3(1, 0, 0), Vector3(-1, 0, 0)]:
			var off := float(b["d"]) * 0.5 + 6.0 + pdp * 0.5 if side.z != 0.0 else float(b["w"]) * 0.5 + 6.0 + pw * 0.5
			var c := Vector3(float(b["x"]), 0, float(b["z"])) + bas * (side * off)
			if not _ok_ground(c.x, c.z) or _relief(c.x, c.z, maxf(pw, pdp) * 0.5) > 7.0:
				continue
			var bad := false
			for k in 8:
				var q := Vector2(c.x, c.z) + Vector2(cos(k * TAU / 8.0), sin(k * TAU / 8.0)) * maxf(pw, pdp) * 0.55
				if data.flags_at(q.x, q.y) & (WorldData.F_VIA | WorldData.F_AGUA | WorldData.F_URB):
					bad = true
					break
			if bad or not _paddock_clear(c, maxf(pw, pdp) * 0.5, int(b["id"])):
				continue
			var s := {"tipo": "piquete", "x": c.x, "z": c.z, "r": maxf(pw, pdp) * 0.5, "rot": rot, "w": pw, "d": pdp,
				"cavalos": r.randi_range(int((pd.get("cavalos", [2, 5]) as Array)[0]), int((pd.get("cavalos", [2, 5]) as Array)[1])),
				"baia": r.randf() < 0.8, "semente": r.randi() % 10000, "dono": b["id"]}
			_add(s)
			placed = true
			break
		if not placed:
			continue


func _paddock_clear(c: Vector3, rad: float, own: int) -> bool:
	var cc := Vector2i(int(floor(c.x / CELL)), int(floor(c.z / CELL)))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for id in data._cell_ids(data._pred_idx, cc.x + dx, cc.y + dz):
				if id == own:
					continue
				var b := data.building(id)
				if Vector2(float(b["x"]) - c.x, float(b["z"]) - c.z).length() < rad + maxf(float(b["w"]), float(b["d"])) * 0.6:
					return false
			for i: int in _site_cells.get(cc + Vector2i(dx, dz), []):
				var s: Dictionary = sites[i]
				if s["tipo"] in ["povoado", "cachoeira"] or int(s["id"]) == -1000 - own:
					continue
				if s["tipo"] == "casa_campo" and -1000 - int(s["id"]) == own:
					continue
				if Vector2(float(s["x"]) - c.x, float(s["z"]) - c.z).length() < rad + float(s["r"]):
					return false
	return true


# ------------------------------------------------------------------ povoados

func _villages(vd: Dictionary) -> void:
	var reg := float(vd.get("regiao_km", 3.0)) * 1000.0
	var rx0 := int(floor(data.x0 / reg))
	var rz0 := int(floor(data.z0 / reg))
	var rx1 := int(floor((data.x0 + data.w * data.res) / reg))
	var rz1 := int(floor((data.z0 + data.h * data.res) / reg))
	var nm := 0
	for rz in range(rz0, rz1 + 1):
		for rx in range(rx0, rx1 + 1):
			var r := _r(rx, rz, 7717)
			if r.randf() > float(vd.get("chance", 0.5)):
				continue
			var cands: Array = []
			var n_c := int(reg / CELL)
			for j in n_c:
				for i in n_c:
					var cx := int(floor(rx * reg / CELL)) + i
					var cz := int(floor(rz * reg / CELL)) + j
					if data._cell_ids(data._vias_idx, cx, cz).size() > 0 and data._cell_ids(data._pred_idx, cx, cz).size() == 0:
						cands.append(Vector2i(cx, cz))
			for tries in mini(8, cands.size()):
				var k: Vector2i = cands[r.randi() % cands.size()]
				var v := _village_at(r, (k.x + 0.5) * CELL, (k.y + 0.5) * CELL, vd, nm)
				if not v.is_empty():
					_add(v)
					nm += 1
					break


func _village_at(r: RandomNumberGenerator, x: float, z: float, vd: Dictionary, n_idx: int) -> Dictionary:
	if data.pa_rect.grow(800.0).has_point(Vector2(x, z)):
		return {}
	var cx := int(floor(x / CELL))
	var cz := int(floor(z / CELL))
	# longe de cidade: nenhum prédio gerado num raio
	var rc := int(ceil(float(vd.get("sem_predios_raio", 900.0)) / CELL))
	var town := 0
	for dz in range(-rc, rc + 1):
		for dx in range(-rc, rc + 1):
			for id in data._cell_ids(data._pred_idx, cx + dx, cz + dz):
				if not data._pred.decode_u8(8 + id * 24 + 15) in [WorldCell.K_SITIO, WorldCell.K_CELEIRO, WorldCell.K_POSTO, WorldCell.K_USINA, WorldCell.K_GALPAO]:
					town += 1
	if town > 3:
		dbg["predios"] = int(dbg.get("predios", 0)) + 1
		return {}
	# na beira de uma estrada do interior
	var road: Dictionary = {}
	for rd: Dictionary in data.roads_in_cell(cx, cz):
		if int(rd["cls"]) in [WorldData.ESTRADA_TERRA, WorldData.VICINAL, WorldData.RODOVIA] and (rd["pts"] as PackedVector3Array).size() >= 3:
			road = rd
			break
	if road.is_empty():
		dbg["sem_via"] = int(dbg.get("sem_via", 0)) + 1
		return {}
	var pts: PackedVector3Array = road["pts"]
	# ponto da estrada mais perto do sorteio
	var bi := 0
	var bd := 1e9
	for i in pts.size():
		var d := Vector2(pts[i].x - x, pts[i].z - z).length()
		if d < bd:
			bd = d
			bi = i
	var c := pts[bi]
	if biome_name(c.x, c.z) in ["mangue", "areia", "restinga", "urbano", "oceano"] or c.y < data.sea_level + 2.0:
		return {}
	if not _ok_ground(c.x, c.z, true):
		dbg["chao"] = int(dbg.get("chao", 0)) + 1
		return {}
	if _relief(c.x, c.z, 60.0) > 22.0:
		dbg["relevo"] = int(dbg.get("relevo", 0)) + 1
		return {}
	# casas dos dois lados da estrada, andando pela linha
	var hw: float = road["hw"]
	var want: Array = vd.get("casas", [9, 18])
	var n_houses := r.randi_range(int(want[0]), int(want[1]))
	var houses: Array = []
	var dist := 0.0
	var specials := ["igreja", "venda", "bar", "escola"]
	for dir: int in [1, -1]:
		var i := bi
		var acc := 0.0
		var next_at := 8.0
		while houses.size() < n_houses and i + dir >= 0 and i + dir < pts.size() and acc < 170.0:
			var a := pts[i]
			var b := pts[i + dir]
			var seg := Vector2(b.x - a.x, b.z - a.z).length()
			while next_at <= acc + seg and houses.size() < n_houses:
				var t := (next_at - acc) / maxf(seg, 0.01)
				var p := a.lerp(b, t)
				var tg := Vector2(b.x - a.x, b.z - a.z).normalized() * dir
				for side: float in [1.0, -1.0]:
					if houses.size() >= n_houses:
						break
					if r.randf() < 0.18:
						continue
					var nrm := Vector2(-tg.y, tg.x) * side
					var kind := "casa"
					if not specials.is_empty() and r.randf() < 0.35:
						kind = specials.pop_front()
					var w := r.randf_range(7.0, 10.0)
					var d := r.randf_range(7.0, 9.5)
					if kind == "igreja":
						w = 9.0
						d = 16.0
					elif kind in ["venda", "bar"]:
						w = r.randf_range(7.0, 9.0)
						d = r.randf_range(8.0, 10.0)
					elif kind == "escola":
						w = 16.0
						d = 9.0
					var q := Vector2(p.x, p.z) + nrm * (hw + 3.5 + d * 0.5 + r.randf_range(0.0, 3.0))
					if not _ok_ground(q.x, q.y, true) or _overlaps(houses, q, maxf(w, d)):
						continue
					var h := {"x": q.x, "z": q.y, "w": w, "d": d, "rot": atan2(-nrm.x, -nrm.y), "kind": kind,
						"pal": r.randi() % 256, "floors": 1 if r.randf() < 0.85 or kind != "casa" else 2}
					h["y"] = _pad(q.x, q.y, maxf(w, d) * 0.6)
					houses.append(h)
				next_at += r.randf_range(15.0, 21.0)
			acc += seg
			i += dir
		dist = acc
	if houses.size() < int(want[0]) - 2:
		dbg["poucas"] = int(dbg.get("poucas", 0)) + 1
		# não coube: desfaz os platôs
		for h: Dictionary in houses:
			_drop_last_pad(h)
		return {}
	var names: Dictionary = cfg.get("nomes", {})
	var pre: Array = names.get("povoado_prefixo", ["Vila"])
	var base: Array = names.get("povoado_nome", ["Bom Retiro"])
	var nome := "%s %s" % [pre[r.randi() % pre.size()], base[(r.randi() + n_idx * 7) % base.size()]]
	return {"tipo": "povoado", "x": c.x, "z": c.z, "r": 120.0, "rot": 0.0, "casas": houses, "nome": nome, "via": road["id"], "semente": r.randi() % 10000}


func _overlaps(houses: Array, q: Vector2, sz: float) -> bool:
	for h: Dictionary in houses:
		if Vector2(float(h["x"]) - q.x, float(h["z"]) - q.y).length() < (maxf(float(h["w"]), float(h["d"])) + sz) * 0.62:
			return true
	return false


func _drop_last_pad(h: Dictionary) -> void:
	var x: float = h["x"]
	var z: float = h["z"]
	for k: Vector2i in _mods:
		var arr: Array = _mods[k]
		for i in range(arr.size() - 1, -1, -1):
			var m: Array = arr[i]
			if m[0] == 1 and is_equal_approx(float(m[1]), x) and is_equal_approx(float(m[2]), z):
				arr.remove_at(i)


# ------------------------------------------------------------------ cachoeiras

func _waterfalls(wd: Dictionary) -> void:
	var drop_min := float(wd.get("queda_min", 9.0))
	var slope_min := float(wd.get("inclinacao_min", 0.16))
	var gap := float(wd.get("espaco_min", 1400.0))
	var nm := 0
	for rv: Dictionary in data.meta.get("rios", []):
		var pts: Array = rv["pts"]
		var arc := 0.0
		var last_at := -1e9
		var i := 0
		while i < pts.size() - 4:
			var a: Array = pts[i]
			var b: Array = pts[i + 3]
			var run := 0.0
			for k in 3:
				var p0: Array = pts[i + k]
				var p1: Array = pts[i + k + 1]
				run += Vector2(float(p1[0]) - float(p0[0]), float(p1[1]) - float(p0[1])).length()
			var drop := float(a[2]) - float(b[2])
			var seg: Array = pts[i + 1]
			arc += Vector2(float(seg[0]) - float(a[0]), float(seg[1]) - float(a[1])).length()
			var urban := data.flags_at(float(a[0]), float(a[1])) & WorldData.F_URB or data.flags_at(float(b[0]), float(b[1])) & WorldData.F_URB \
					or data._cell_ids(data._pred_idx, int(floor(float(a[0]) / CELL)), int(floor(float(a[1]) / CELL))).size() > 3
			if not urban and drop >= drop_min and drop / maxf(run, 1.0) >= slope_min and arc - last_at > gap and float(b[2]) > data.sea_level + 2.0 \
					and not data.pa_rect.grow(500.0).has_point(Vector2(float(a[0]), float(a[1]))):
				var r := _r(i, nm, 9311)
				var dirv := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
				var s := {"tipo": "cachoeira", "x": (float(a[0]) + float(b[0])) * 0.5, "z": (float(a[1]) + float(b[1])) * 0.5, "r": maxf(run * 0.5, 12.0),
					"rot": atan2(dirv.x, dirv.y), "topo": [float(a[0]), float(a[2]), float(a[1])], "base": [float(b[0]), float(b[2]), float(b[1])],
					"largura": maxf(float(a[3]), 6.0), "rio": String(rv.get("nome", "")), "cor": String(rv.get("cor", "verde")), "nome": _pick_name("cachoeira", r), "semente": r.randi() % 10000}
				var drop_n := clampi(int(round(drop / 5.5)), 1, 4)
				s["degraus"] = drop_n
				s["rio_i"] = [i, i + 3]
				_add(s)
				var key := String(rv.get("nome", ""))
				if not river_skip.has(key):
					river_skip[key] = []
				(river_skip[key] as Array).append([i, i + 3])
				var Lr := run
				var mid := Vector2(s["x"], s["z"])
				_add_mod([2, mid.x, mid.y, 0.0, float(a[0]), float(a[1]), float(a[2]), drop, drop_n, dirv.x, dirv.y, Lr, float(s["largura"]) * 0.5], Lr * 0.5 + float(s["largura"]) + 16.0)
				nm += 1
				last_at = arc
				i += 3
			i += 1


# ------------------------------------------------------------------ trilhas

func _trails(td: Dictionary) -> void:
	var reach := float(td.get("alcance", 1300.0))
	var max_links := int(td.get("max_por_lugar", 2))
	var ends: Array = []
	for s: Dictionary in sites:
		if s["tipo"] in ["acampamento", "mirante", "cachoeira", "caverna", "lagoa", "cabana", "povoado"]:
			ends.append(s)
	var links: Dictionary = {}
	var done: Dictionary = {}
	for s: Dictionary in ends:
		var near := sites_near(Vector3(float(s["x"]), 0, float(s["z"])), reach)
		near.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return Vector2(float(a["x"]) - float(s["x"]), float(a["z"]) - float(s["z"])).length() < Vector2(float(b["x"]) - float(s["x"]), float(b["z"]) - float(s["z"])).length())
		for o: Dictionary in near:
			if int(links.get(s["id"], 0)) >= max_links:
				break
			if o["id"] == s["id"] or not o["tipo"] in ["acampamento", "mirante", "cachoeira", "caverna", "lagoa", "cabana", "povoado"]:
				continue
			if s["tipo"] == o["tipo"] and s["tipo"] in ["cabana", "lagoa"]:
				continue
			var key := Vector2i(mini(s["id"], o["id"]), maxi(s["id"], o["id"]))
			if done.has(key) or int(links.get(o["id"], 0)) >= max_links + 1:
				continue
			var path := _trail_path(Vector2(float(s["x"]), float(s["z"])), Vector2(float(o["x"]), float(o["z"])), float(s.get("r", 8.0)), float(o.get("r", 8.0)))
			if path.size() < 2:
				continue
			done[key] = true
			links[s["id"]] = int(links.get(s["id"], 0)) + 1
			links[o["id"]] = int(links.get(o["id"], 0)) + 1
			var ti := trails.size()
			trails.append({"pts": path, "a": s["id"], "b": o["id"]})
			var marked := {}
			for p in path:
				var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
				if not marked.has(k):
					marked[k] = true
					if not _trail_cells.has(k):
						_trail_cells[k] = []
					(_trail_cells[k] as Array).append(ti)
	counts["trilha"] = trails.size()


func _trail_path(a: Vector2, b: Vector2, ra: float, rb: float) -> PackedVector2Array:
	## Trilha que serpenteia de a até b (sai da borda dos dois lugares). Desvia de água e de via;
	## sobe a encosta em zigue-zague quando é íngreme.
	var dir := (b - a)
	var L := dir.length()
	if L < ra + rb + 20.0:
		return PackedVector2Array()
	dir /= L
	var side := Vector2(-dir.y, dir.x)
	var out := PackedVector2Array()
	var start := a + dir * ra * 0.8
	var stop := b - dir * rb * 0.8
	var n := int((stop - start).length() / 10.0) + 1
	var seed_v := a.x * 0.013 + b.y * 0.007
	var bad := 0
	for i in n + 1:
		var t := float(i) / n
		var p := start.lerp(stop, t)
		var env := sin(t * PI)
		var wig := (WorldData._vnoise(t * 7.0 + seed_v, seed_v * 3.0) - 0.5) * 60.0 + sin(t * 23.0 + seed_v) * 6.0
		var q := p + side * wig * env
		if data.flags_at(q.x, q.y) & WorldData.F_AGUA:
			bad += 1
			if bad > 4:
				return PackedVector2Array()
		out.append(q)
	return out
