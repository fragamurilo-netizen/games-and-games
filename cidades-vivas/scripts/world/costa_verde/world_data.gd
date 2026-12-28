class_name WorldData
extends RefCounted
## Dados do mapa inteiro de Costa Verde, gerados por tools/world/bake_world.py:
##   relevo.dat  (PNG RGBA, 20 m por pixel: altura 16 bits, bioma e bandeiras, bairro)
##   vias.dat    (ruas, rodovias, estradas de terra, ferrovia; em pedaços, com índice por célula)
##   predios.dat (prédios gerados; índice por célula)
##   mundo.json  (bairros, cidades, rios, lagos, nomes, marcos)
## Tudo aqui é só leitura depois de carregado, então as células podem ser montadas em threads.

const DIR := "res://data/world/"
const CELL := 250.0
const PAD_EDGE := 7.0      # metros em que o lote aplainado volta ao terreno

enum { OCEANO, AREIA, PASTO, MATA, CERRADO, CANA, LAVOURA, ROCHA, MANGUE, URBANO, LEITO, AMAZONIA,
	RESTINGA, PARQUE, CAMPO_ALTO, TERRA, EUCALIPTO, BANANAL }
const F_VIA := 32
const F_AGUA := 64
const F_URB := 128
## bandeiras por ponto de via
const V_JUNCTION := 1
const V_BRIDGE := 2
const V_TUNNEL := 4
const V_LEVEL := 32        # cota comum em cruzamento de pontes urbanas
const V_SEAM := 16         # mesma via em dois trechos do arquivo
const V_LINK := 8          # ponta emendada em outra via por ligacoes.json (não é fim de rua)
const BRIDGE_GRADE := 0.10

## classes de via (mesmos ids do assador)
enum { RUA, AVENIDA, VIELA, RODOVIA, RODOVIA_DUPLA, ESTRADA_TERRA, FERROVIA, PISTA_AVIAO, VICINAL, PASSARELA }
## Meia largura do leito por classe. Rua: duas faixas de 3 m e vaga de 2,2 m dos dois lados
## (mudar junto com ROAD_CLASSES em tools/world/bake_world.py e assar o mapa de novo).
const HALF_WIDTH := [5.2, 8.5, 1.6, 6.0, 11.0, 3.6, 3.0, 30.0, 2.8, 1.2]
## Largura da calçada de cada lado (só rua e avenida têm calçada; CORRIDOR em cityplan.py).
const SIDEWALK := [3.0, 3.5, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
const PROFILED := [RODOVIA, RODOVIA_DUPLA, ESTRADA_TERRA, FERROVIA, PISTA_AVIAO, VICINAL]
## ruído fino do chão por bioma (m)
const MICRO := [0.3, 0.2, 0.8, 1.1, 0.9, 0.35, 0.3, 1.6, 0.12, 0.0, 0.25, 1.1, 0.5, 0.15, 0.9, 0.6, 0.6, 0.6]

var ok := false
var meta: Dictionary = {}
var x0 := 0.0
var z0 := 0.0
var res := 20.0
var w := 0
var h := 0
var h_min := -100.0
var h_max := 1900.0
var sea_level := -0.6
var relevo: PackedByteArray      # RGBA
var relevo_img: Image
var pa_rect := Rect2(-260, -260, 520, 460)
var pa_terrain: Terrain           # a fatia feita à mão (pode ser null)
var map_img: Image

var _seams := PackedFloat32Array()
var _rings := {}  # id -> tangente de fechamento e cadência da pintura
var _profiles := {}  # somente leitura nas threads que montam o terreno
var _vias: PackedByteArray
var _vias_offs := PackedInt32Array()
var _vias_body := 0
var _vias_idx: Dictionary = {}
var _pred: PackedByteArray
var _pred_n := 0
var _pred_idx: Dictionary = {}
var _links: Dictionary = {}       # id da via -> [[ponta (0/1), PackedVector3Array a partir dela]]
var _link_ends: Dictionary = {}   # id da via -> [pontas que recebem uma ligação]
var _link_cells: Dictionary = {}  # Vector2i -> PackedInt32Array de vias que passam pela célula só pela ligação
var _pred_cells: Dictionary = {}  # Vector2i -> ids da célula sem os prédios tirados do caminho
var _no_road: Dictionary = {}     # id da via -> true: pedaço solto que sai do mapa
var districts: Array = []
var road_names: Array = []
const DUNE_SIDE := 51  # 250 m em passos de 5 m, com a borda do vizinho
var _sand := PackedByteArray()
var dune_tiles: Dictionary = {}
var _beach_idx: Dictionary = {}      # Vector2i da célula -> Array de pontos de praia (beira d'água)
var beaches: Array = []               # [{nome, urbana}] na ordem do mundo.json
var wilds: Wilds                     # lagoas, cabanas, acampamentos, cavernas, povoados, trilhas (campo.json)
var _mtn_cfg: Dictionary = {}
var _pads: Dictionary = {}           # Vector2i da célula -> terrenos aplainados (concessionárias)
var _areas_idx: Dictionary = {}      # Vector2i da célula -> Array de áreas (praça, campo, cemitério...)


func load_all() -> bool:
	if not FileAccess.file_exists(DIR + "mundo.json"):
		push_warning("mapa de Costa Verde não encontrado (rode tools/world/bake_world.py)")
		return false
	meta = JSON.parse_string(FileAccess.get_file_as_string(DIR + "mundo.json"))
	x0 = float(meta["x0"])
	z0 = float(meta["z0"])
	res = float(meta["res"])
	w = int(meta["w"])
	h = int(meta["h"])
	h_min = float(meta["h_min"])
	h_max = float(meta["h_max"])
	sea_level = float(meta["nivel_mar"])
	var pr: Array = meta.get("fatia_porto_aurora", [-260, -260, 260, 200])
	pa_rect = Rect2(pr[0], pr[1], pr[2] - pr[0], pr[3] - pr[1])
	districts = meta.get("bairros", [])
	# Índice pelo distrito real do prédio. Na divisa, o pixel de 20 m pode cair no vizinho.
	var profiles := {}
	for city: Dictionary in meta["cidades"]:
		profiles[city.nome] = "vilas" if city.vila else city.id
	for district: Dictionary in districts:
		district["perfil"] = profiles.get(district.cidade, "")
	road_names = meta.get("nomes_vias", [])
	relevo_img = Image.new()
	if relevo_img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + "relevo.dat")) != OK:
		return false
	relevo = relevo_img.get_data()
	map_img = Image.new()
	map_img.load_png_from_buffer(FileAccess.get_file_as_bytes(DIR + "mapa.dat"))
	_load_vias()
	_load_predios()
	_load_links()
	_index_profiles()
	_index_areas()
	_index_beaches()
	_load_dunes()
	wilds = Wilds.new()
	wilds.setup(self)
	_mtn_cfg = wilds.mtn
	DealershipPlan.of(self)
	print("[costa_verde] campo: %s em %.0f ms" % [str(wilds.counts) + str(wilds.dbg), wilds.ms_index])
	ok = true
	return true


func _read_index(buf: PackedByteArray, at: int) -> Dictionary:
	var cx0 := buf.decode_s32(at)
	var cz0 := buf.decode_s32(at + 4)
	var cols := buf.decode_s32(at + 8)
	var rows := buf.decode_s32(at + 12)
	var nids := buf.decode_u32(at + 16)
	var p := at + 20
	var offs := buf.slice(p, p + cols * rows * 4).to_int32_array()
	p += cols * rows * 4
	var cnts := PackedInt32Array()
	cnts.resize(cols * rows)
	for i in cols * rows:
		cnts[i] = buf.decode_u16(p + i * 2)
	p += cols * rows * 2
	var ids := buf.slice(p, p + nids * 4).to_int32_array()
	return {"cx0": cx0, "cz0": cz0, "cols": cols, "rows": rows, "offs": offs, "cnts": cnts, "ids": ids}


func _load_vias() -> void:
	_vias = FileAccess.get_file_as_bytes(DIR + "vias.dat")
	var n := _vias.decode_u32(4)
	_vias_offs = _vias.slice(8, 8 + n * 4).to_int32_array()
	var body_len := _vias.decode_u32(8 + n * 4)
	_vias_body = 12 + n * 4
	_vias_idx = _read_index(_vias, _vias_body + body_len)
	_seams.clear()
	if FileAccess.file_exists(DIR + "trechos.dat"):
		var buf := FileAccess.get_file_as_bytes(DIR + "trechos.dat")
		if buf.size() == 8 + n * 20 and buf.slice(0, 4).get_string_from_ascii() == "CVT1" and buf.decode_u32(4) == n:
			_seams = buf.slice(8).to_float32_array()


func _load_predios() -> void:
	_pred = FileAccess.get_file_as_bytes(DIR + "predios.dat")
	_pred_n = _pred.decode_u32(4)
	_pred_idx = _read_index(_pred, 8 + _pred_n * 24)


func _load_links() -> void:
	## Fins de rua que o gerador deixou soltos e que dá para emendar (tools/world/ligar_pontas.py):
	## a via a ganha os pontos da ligação até a ponta da via b, e os prédios que ficavam no meio saem.
	_rings.clear()
	_links.clear()
	_link_ends.clear()
	_link_cells.clear()
	_pred_cells.clear()
	_no_road.clear()
	if not FileAccess.file_exists(DIR + "ligacoes.json"):
		return
	var j = JSON.parse_string(FileAccess.get_file_as_string(DIR + "ligacoes.json"))
	if not (j is Dictionary):
		return
	# Unifica as cotas no próprio buffer. Malha, colisão e grafo leem o mesmo valor.
	for entry: Array in j.get("aneis", []):
		var first := int(entry[0])
		var last := int(entry[1])
		if first < 0 or last >= _vias_offs.size():
			continue
		var tangent := Vector3(float(entry[2]), 0.0, float(entry[3]))
		for id in range(first, last + 1):
			_rings[id] = {"start": tangent if id == first else Vector3.ZERO,
				"end": tangent if id == last else Vector3.ZERO, "scale": float(entry[4])}
	for fix: Array in j.get("tabuleiros", []) + j.get("cotas", []):
		var rid := int(fix[0])
		var point := int(fix[1])
		if rid < 0 or rid >= _vias_offs.size():
			continue
		var start := _vias_body + _vias_offs[rid]
		if point < 0 or point >= _vias.decode_u16(start + 4):
			continue
		var off := start + 6 + point * 13
		var flags := _vias.decode_u8(off + 12)
		if _vias.decode_u8(start) in PROFILED:
			_vias.encode_float(off + 8, float(fix[2]))
			if fix.size() > 3:
				_vias.encode_u8(off + 12, int(fix[3]))
		elif flags & V_BRIDGE:
			_vias.encode_float(off + 8, float(fix[2]))
			_vias.encode_u8(off + 12, flags | V_LEVEL)
	for l: Array in j.get("ligacoes", []):
		var flat: Array = l[4]
		var pts := PackedVector3Array()
		for k in range(0, flat.size() - 2, 3):
			pts.append(Vector3(float(flat[k]), float(flat[k + 1]), float(flat[k + 2])))
		if pts.is_empty():
			continue
		var a := int(l[0])
		var b := int(l[2])
		if not _links.has(a):
			_links[a] = []
		_links[a].append([int(l[1]), pts, b < 0])
		if b < 0:
			continue  # pedaço solto emendado no meio de outra via (em T)
		if not _link_ends.has(b):
			_link_ends[b] = []
		_link_ends[b].append(int(l[3]))
	for id in j.get("sem_via", []):
		_no_road[int(id)] = true
	var cells: Dictionary = j.get("celulas", {})
	for key: String in cells:
		var xz := key.split(",")
		_link_cells[Vector2i(int(xz[0]), int(xz[1]))] = PackedInt32Array(cells[key])
	var hide := {}
	for id in j.get("sem_predio", []):
		var i := int(id)
		if i < 0 or i >= _pred_n:
			continue
		hide[i] = true
		# distrito 0: o plano cívico e quem mais varre o predios.dat passa reto
		_pred.encode_u16(8 + i * 24 + 18, 0)
		var c := Vector2i(int(floor(_pred.decode_float(8 + i * 24) / CELL)), int(floor(_pred.decode_float(8 + i * 24 + 4) / CELL)))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				_pred_cells[c + Vector2i(dx, dz)] = true
	for c: Vector2i in _pred_cells.keys():
		var keep := PackedInt32Array()
		for i in _cell_ids(_pred_idx, c.x, c.y):
			if not hide.has(i):
				keep.append(i)
		_pred_cells[c] = keep


func _cell_ids(idx: Dictionary, cx: int, cz: int) -> PackedInt32Array:
	if not _pred_cells.is_empty() and is_same(idx, _pred_idx):
		var k := Vector2i(cx, cz)
		if _pred_cells.has(k) and _pred_cells[k] is PackedInt32Array:
			return _pred_cells[k]
	var c := cx - int(idx["cx0"])
	var r := cz - int(idx["cz0"])
	if c < 0 or r < 0 or c >= int(idx["cols"]) or r >= int(idx["rows"]):
		return PackedInt32Array()
	var k := r * int(idx["cols"]) + c
	var o: int = idx["offs"][k]
	var n: int = idx["cnts"][k]
	return (idx["ids"] as PackedInt32Array).slice(o, o + n)


# ------------------------------------------------------------------ relevo

func _px(i: int, j: int) -> int:
	return (clampi(j, 0, h - 1) * w + clampi(i, 0, w - 1)) * 4


func raster_height(x: float, z: float) -> float:
	var fx := (x - x0) / res
	var fz := (z - z0) / res
	var i := floori(fx)
	var j := floori(fz)
	var tx := fx - i
	var tz := fz - j
	var a := _hpx(i, j)
	var b := _hpx(i + 1, j)
	var c := _hpx(i, j + 1)
	var d := _hpx(i + 1, j + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _hpx(i: int, j: int) -> float:
	var p := _px(i, j)
	return float((relevo[p] << 8) | relevo[p + 1]) / 65535.0 * (h_max - h_min) + h_min


func biome_flags_at(x: float, z: float) -> int:
	var p := _px(roundi((x - x0) / res), roundi((z - z0) / res))
	return relevo[p + 2]


func biome_at(x: float, z: float) -> int:
	return biome_flags_at(x, z) & 31


func flags_at(x: float, z: float) -> int:
	return biome_flags_at(x, z) & 0xE0


func district_at(x: float, z: float) -> int:
	var p := _px(int(round((x - x0) / res)), int(round((z - z0) / res)))
	return relevo[p + 3]


func micro_amp(x: float, z: float) -> float:
	## Amplitude do ruído fino, interpolada entre os 4 pixels (sem degrau na troca de bioma).
	var fx := (x - x0) / res
	var fz := (z - z0) / res
	var i := floori(fx)
	var j := floori(fz)
	var tx := fx - i
	var tz := fz - j
	var a := _amp_px(i, j)
	var b := _amp_px(i + 1, j)
	var c := _amp_px(i, j + 1)
	var d := _amp_px(i + 1, j + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


func _amp_px(i: int, j: int) -> float:
	var v := relevo[_px(i, j) + 2]
	if v & (F_VIA | F_URB):
		return 0.0
	return MICRO[v & 31]


## Serra mais real: cristas e ravinas (ruído em crista) que crescem com a altura e com a
## inclinação. Some perto de via, cidade e água (a máscara é interpolada entre os pixels).
func mountain_detail(x: float, z: float, rh: float) -> float:
	if _mtn_cfg.is_empty():
		return 0.0
	var a0 := float(_mtn_cfg.get("altura_min", 140.0))
	if rh < a0:
		return 0.0
	var fx := (x - x0) / res
	var fz := (z - z0) / res
	var i := floori(fx)
	var j := floori(fz)
	var tx := fx - i
	var tz := fz - j
	var m := lerpf(lerpf(_mtn_px(i, j), _mtn_px(i + 1, j), tx), lerpf(_mtn_px(i, j + 1), _mtn_px(i + 1, j + 1), tx), tz)
	if m <= 0.001:
		return 0.0
	var ha := _hpx(i, j)
	var slope := maxf(absf(_hpx(i + 1, j) - ha), absf(_hpx(i, j + 1) - ha)) / res
	var alt := smoothstep(a0, float(_mtn_cfg.get("altura_cheia", 650.0)), rh)
	var flat := float(_mtn_cfg.get("base_plana", 0.3))
	var amp := float(_mtn_cfg.get("amplitude", 15.0)) * alt * (flat + (1.0 - flat) * clampf(slope / 0.35, 0.0, 1.0)) * m
	return Wilds.ridged(x, z) * amp


func _mtn_px(i: int, j: int) -> float:
	var v := relevo[_px(i, j) + 2]
	if v & (F_VIA | F_URB | F_AGUA):
		return 0.0
	match v & 31:
		MATA, ROCHA, CAMPO_ALTO, AMAZONIA, CERRADO, PASTO, TERRA, EUCALIPTO:
			return 1.0
	return 0.0


static func micro_noise(x: float, z: float) -> float:
	return (_vnoise(x / 7.0, z / 7.0) - 0.5) * 0.45 + (_vnoise(x / 23.0 + 11.0, z / 23.0 - 5.0) - 0.5) * 1.2 + (_vnoise(x / 61.0 - 3.0, z / 61.0 + 7.0) - 0.5) * 1.4


static func _vnoise(x: float, z: float) -> float:
	var ix := floorf(x)
	var iz := floorf(z)
	var fx := x - ix
	var fz := z - iz
	var ux := fx * fx * (3.0 - 2.0 * fx)
	var uz := fz * fz * (3.0 - 2.0 * fz)
	return lerpf(lerpf(_h2(ix, iz), _h2(ix + 1, iz), ux), lerpf(_h2(ix, iz + 1), _h2(ix + 1, iz + 1), ux), uz)


static func _h2(x: float, z: float) -> float:
	var s := sin(x * 127.1 + z * 311.7) * 43758.5453
	return s - floorf(s)


func _load_dunes() -> void:
	dune_tiles.clear()
	# Mapas de desenvolvimento anteriores à geração das dunas continuam válidos.
	if not FileAccess.file_exists(DIR + "dunas.dat"):
		return
	_sand = FileAccess.get_file_as_bytes(DIR + "dunas.dat")
	var stride := 4 + DUNE_SIDE * DUNE_SIDE * 2
	if _sand.size() < 12 or _sand.slice(0, 4).get_string_from_ascii() != "DUN1" or _sand.decode_u32(4) != DUNE_SIDE or _sand.size() != 12 + stride * _sand.decode_u32(8):
		push_error("Grade de dunas inválida. Rode tools/world/dunas.py.")
		return
	for offset in range(12, _sand.size(), stride):
		var key := Vector2i(_sand.decode_s16(offset), _sand.decode_s16(offset + 2))
		dune_tiles[key] = offset + 4


func sand_height(x: float, z: float) -> float:
	var cell := Vector2i(floori(x / CELL), floori(z / CELL))
	var base: int = dune_tiles.get(cell, -1)
	if base < 0:
		return 0.0
	var fx := (x - cell.x * CELL) / 5.0
	var fz := (z - cell.y * CELL) / 5.0
	var i := mini(floori(fx), DUNE_SIDE - 2)
	var j := mini(floori(fz), DUNE_SIDE - 2)
	var at := base + 2 * (j * DUNE_SIDE + i)
	var a := _sand.decode_u16(at)
	if fx == i and fz == j:
		return a * 0.01
	# Mesma diagonal dos triângulos enviados à física em WorldCell._terrain.
	var b := _sand.decode_u16(at + 2)
	var c := _sand.decode_u16(at + 2 * DUNE_SIDE)
	var u := fx - i
	var v := fz - j
	if u + v <= 1.0:
		return (a + (b - a) * u + (c - a) * v) * 0.01
	var d := _sand.decode_u16(at + 2 * DUNE_SIDE + 2)
	return (d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)) * 0.01


func base_height(x: float, z: float) -> float:
	## Relevo + ruído fino + emenda com a fatia de Porto Aurora (sem o ajuste fino das vias).
	# Dentro de Porto Aurora a grade local substitui integralmente a do mundo.
	var d := 70.0
	if pa_terrain:
		var dx := maxf(maxf(pa_rect.position.x - x, x - pa_rect.end.x), 0.0)
		var dz := maxf(maxf(pa_rect.position.y - z, z - pa_rect.end.y), 0.0)
		d = sqrt(dx * dx + dz * dz)
		if d <= 0.0:
			return pa_terrain.height(x, z)
	var rh := raster_height(x, z)
	# Sob a malha viária e nos bairros urbanos a amplitude é zero.
	var amp := micro_amp(x, z)
	var detail := micro_noise(x, z) * amp if amp != 0.0 else 0.0
	var hh := rh + detail + mountain_detail(x, z, rh)
	if rh > sea_level and rh < sea_level + 9.0:
		hh += sand_height(x, z)
	if wilds:
		hh = wilds.carve(x, z, hh)
	if d < 70.0:
		var px := clampf(x, pa_rect.position.x, pa_rect.end.x)
		var pz := clampf(z, pa_rect.position.y, pa_rect.end.y)
		var ph := pa_terrain.height(px, pz)
		hh = lerpf(ph, hh, smoothstep(0.0, 70.0, d))
	return hh if _pads.is_empty() else _padded(x, z, hh)


func _padded(x: float, z: float, hh: float) -> float:
	for p: Dictionary in _pads.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):
		var off := Vector2(x, z) - (p["c"] as Vector2)
		var dx := absf(off.dot(p["side"])) - float(p["hw"])
		var dz := absf(off.dot(p["front"])) - float(p["hd"])
		var out := Vector2(maxf(dx, 0.0), maxf(dz, 0.0)).length()
		if out < PAD_EDGE:
			hh = lerpf(float(p["y"]), hh, smoothstep(0.0, PAD_EDGE, out))
	return hh


## Aplaina o chão de um lote: plano no retângulo e emenda suave em volta. Vale para a malha, a
## colisão e toda consulta de altura. Só antes de montar as células.
func level_ground(x: float, z: float, width: float, depth: float, rot: float, y: float) -> void:
	var pad := {"c": Vector2(x, z), "side": Vector2(cos(rot), -sin(rot)), "front": Vector2(sin(rot), cos(rot)), "hw": width * 0.5, "hd": depth * 0.5, "y": y}
	var r := Vector2(width, depth).length() * 0.5 + PAD_EDGE
	for cz in range(floori((z - r) / CELL), floori((z + r) / CELL) + 1):
		for cx in range(floori((x - r) / CELL), floori((x + r) / CELL) + 1):
			var k := Vector2i(cx, cz)
			if not _pads.has(k):
				_pads[k] = []
			(_pads[k] as Array).append(pad)


## Decodifica uma vez as vias que alteram o relevo. Cada casa, carro e morador
## pergunta pela altura, mas uma célula urbana costuma ter só ruas sem perfil.
func _index_profiles() -> void:
	_profiles.clear()
	for id in _vias_offs.size():
		if _vias.decode_u8(_vias_body + _vias_offs[id]) not in PROFILED or _no_road.has(id):
			continue
		var rd := road(id)
		var pts: PackedVector3Array = rd["pts"]
		var bounds := Rect2(pts[0].x, pts[0].z, 0.0, 0.0)
		for point: Vector3 in pts:
			bounds = bounds.expand(Vector2(point.x, point.z))
		# O índice de vias guarda 20 m em volta da malha. O talude pode se
		# estender mais 67 m e também precisa ser igual nas células vizinhas.
		bounds = bounds.grow(float(rd.hw) + 68.0)
		rd["bb"] = bounds
		if rd.cls in [RODOVIA, RODOVIA_DUPLA]:
			var axes := PackedVector2Array()
			for i in pts.size():
				var t := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
				if rd.flags[i] & V_SEAM:
					t = rd.start_dir if i == 0 else rd.end_dir
				axes.append(Vector2(t.x, t.z).normalized())
			rd["axes"] = axes
		for z in range(floori(bounds.position.y / CELL), floori(bounds.end.y / CELL) + 1):
			for x in range(floori(bounds.position.x / CELL), floori(bounds.end.x / CELL) + 1):
				var cell := Vector2i(x, z)
				if not _profiles.has(cell):
					_profiles[cell] = []
				_profiles[cell].append(rd)


func height(x: float, z: float) -> float:
	## Altura final no ponto (com as vias que têm perfil próprio). Para consultas avulsas.
	var hh := base_height(x, z)
	var cx := int(floor(x / CELL))
	var cz := int(floor(z / CELL))
	var profiles: Array = _profiles.get(Vector2i(cx, cz), [])
	return hh if profiles.is_empty() else road_blend(profiles, x, z, hh)


## Pontes de vias sem perfil próprio (rua, avenida, vicinal): o tabuleiro vem do assado, mas o
## chão do jogo nas cabeceiras pode ficar mais alto ou mais baixo. Corrige a altura de cada trecho
## de ponte para casar com o chão nas duas pontas, repartindo a diferença ao longo do vão. Usa só
## os dados (igual em todas as células e no teste de direção).
func anchor_bridges(pts: PackedVector3Array, fl: PackedByteArray) -> PackedVector3Array:
	var out := pts.duplicate()
	var n_p := pts.size()
	var i := 0
	while i < n_p:
		if (fl[i] & V_BRIDGE) == 0:
			i += 1
			continue
		var j := i
		while j + 1 < n_p and (fl[j + 1] & V_BRIDGE) != 0:
			j += 1
		var a := i - 1
		var b := j + 1
		var a0 := maxi(a, 0)
		var b0 := mini(b, n_p - 1)
		var ca := height(pts[a].x, pts[a].z) - pts[a].y if a >= 0 else 0.0
		var cb := height(pts[b].x, pts[b].z) - pts[b].y if b < n_p else 0.0
		var arc := PackedFloat32Array()
		arc.resize(b0 - a0 + 1)
		for k in range(a0 + 1, b0 + 1):
			arc[k - a0] = arc[k - a0 - 1] + Vector2(pts[k].x - pts[k - 1].x, pts[k].z - pts[k - 1].z).length()
		var total := maxf(arc[b0 - a0], 0.01)
		var ya := pts[a].y + ca if a >= 0 else INF
		var yb := pts[b].y + cb if b < n_p else INF
		for k in range(i, j + 1):
			var y := pts[k].y + lerpf(ca, cb, arc[k - a0] / total)
			# rampa de no máximo 10% a partir de cada cabeceira: o assado punha o tabuleiro todo
			# na altura do vão (até 7 m acima do chão logo no primeiro ponto) e o carro batia na
			# ponta da ponte; nunca abaixo do chão
			y = minf(y, minf(ya + BRIDGE_GRADE * arc[k - a0], yb + BRIDGE_GRADE * (total - arc[k - a0])))
			if fl[k] & V_LEVEL:
				y = pts[k].y  # as duas pontes não podem ter correções independentes
			out[k].y = maxf(y, height(pts[k].x, pts[k].z) + 0.4)
		i = j + 1
	return out


static func road_blend(profiles: Array, x: float, z: float, hh: float) -> float:
	## Uma via longa é dividida em trechos de 160 m. A projeção mais próxima
	## determina a cota uma só vez. Aplicar cada trecho em sequência estendia
	## a altura da ponta do próximo como um platô sobre a rampa anterior.
	var best := INF
	var target := hh
	var primary := INF
	var grade := hh
	var ceiling := INF
	var point := Vector2(x, z)
	for rd: Dictionary in profiles:
		if not (rd["bb"] as Rect2).has_point(point):
			continue
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		var hw: float = rd["hw"]
		var highway := int(rd.cls) == RODOVIA or int(rd.cls) == RODOVIA_DUPLA
		var distance2 := INF
		var by := 0.0
		var blocked := false
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var abx := b.x - a.x
			var abz := b.z - a.z
			var l2 := abx * abx + abz * abz
			if l2 < 1e-6:
				continue
			var raw := ((x - a.x) * abx + (z - a.z) * abz) / l2
			var t := clampf(raw, 0.0, 1.0)
			var dx := x - a.x - abx * t
			var dz := z - a.z - abz * t
			var d := dx * dx + dz * dz
			var common := fl[i] & fl[i + 1]
			if highway and (common & (V_BRIDGE | V_TUNNEL)) != 0:
				# No vão, manter o relevo ou a via de baixo. Nunca deixar
				# o talude passar para cima do tabuleiro.
				if common & V_BRIDGE and d < (hw + 7.1) * (hw + 7.1) and absf(raw - t) * sqrt(l2) <= 7.1:
					ceiling = minf(ceiling, lerpf(a.y, b.y, raw) - 0.10)
				continue
			# A fileira nas curvas é perpendicular à tangente compartilhada
			# pelas duas faixas de malha. Projetar só na reta que une os
			# centros dos trechos deslocaria a cota nas bordas da curva.
			if highway and d < (hw + 8.0) * (hw + 8.0):
				var u: Vector2 = rd.axes[i]
				var v: Vector2 = rd.axes[i + 1]
				var da := (x - a.x) * u.x + (z - a.z) * u.y
				var db := (x - b.x) * v.x + (z - b.z) * v.y
				if da >= 0.0 and db <= 0.0 and da - db > 0.01:
					var tangent := u.lerp(v, da / (da - db))
					var along := abx * tangent.x + abz * tangent.y
					if absf(along) > 0.01:
						t = clampf(((x - a.x) * tangent.x + (z - a.z) * tangent.y) / along, 0.0, 1.0)
					dx = x - a.x - abx * t
					dz = z - a.z - abz * t
					d = dx * dx + dz * dz
				elif da < 0.0:
					if (i > 0 or (fl[i] & V_SEAM)) and not fl[i] & 6:
						continue
					t = 0.0
					d = (x - a.x) * (x - a.x) + (z - a.z) * (z - a.z)
				else:
					if (i + 2 < pts.size() or (fl[i + 1] & V_SEAM)) and not fl[i + 1] & 6:
						continue
					t = 1.0
					d = (x - b.x) * (x - b.x) + (z - b.z) * (z - b.z)
			if d >= distance2:
				continue
			distance2 = d
			# Na boca de um túnel ou no início de uma ponte a rampa
			# continua até a última fileira de terreno que a toca.
			if highway and ((raw < 0.0 and fl[i] & 6) or (raw > 1.0 and fl[i + 1] & 6)):
				t = raw
			by = lerpf(a.y, b.y, t)
			blocked = (common & (V_BRIDGE | V_TUNNEL)) != 0
		if blocked or distance2 == INF:
			continue
		var distance := sqrt(distance2)
		var edge := distance - hw
		# A diagonal de uma quadrícula de 5 m pode chegar a 7,07 m.
		# Proteger a largura toda, inclusive os 6 cm de abaulamento.
		by -= 0.02 + minf(distance / hw, 1.0) * (0.085 if highway else 0.06)
		if highway:
			if edge < primary:
				primary = edge
				grade = by
		elif edge < best:
			var blend := clampf(absf(hh - by) * 2.0, 14.0, 60.0)
			var k := smoothstep(7.1, 7.1 + blend, edge)
			if k < 1.0:
				best = edge
				target = lerpf(by, hh, k)
	# Uma vicinal que desemboca no acostamento não sobe sobre a pista.
	if primary < 67.1:
		var blend := clampf(absf(target - grade) * 2.0, 14.0, 60.0)
		target = lerpf(grade, target, smoothstep(7.1, 7.1 + blend, primary))
	return minf(target, ceiling)


# ------------------------------------------------------------------ vias e prédios

func roads_in_cell(cx: int, cz: int) -> Array:
	var out: Array = []
	var ids := _cell_ids(_vias_idx, cx, cz)
	for id in ids:
		if not _no_road.has(id):
			out.append(road(id))
	for id in _link_cells.get(Vector2i(cx, cz), PackedInt32Array()):
		if not ids.has(id) and not _no_road.has(id):
			out.append(road(id))
	return out


## Ids de todas as vias com este nome.
func roads_named(nm: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	var at := road_names.find(nm)
	if at < 0:
		return out
	for id in _vias_offs.size():
		if _vias.decode_u16(_vias_body + _vias_offs[id] + 2) == at:
			out.append(id)
	return out


func road(id: int) -> Dictionary:
	var p := _vias_body + _vias_offs[id]
	var cls := _vias.decode_u8(p)
	var wd := _vias.decode_u8(p + 1) * 2
	var name_i := _vias.decode_u16(p + 2)
	var n := _vias.decode_u16(p + 4)
	var pts := PackedVector3Array()
	pts.resize(n)
	var fl := PackedByteArray()
	fl.resize(n)
	var q := p + 6
	for i in n:
		pts[i] = Vector3(_vias.decode_float(q), _vias.decode_float(q + 8), _vias.decode_float(q + 4))
		fl[i] = _vias.decode_u8(q + 12)
		q += 13
	var arc := 0.0
	var start_dir := Vector3.ZERO
	var end_dir := Vector3.ZERO
	if not _seams.is_empty() and n > 0:
		var off := id * 5
		arc = _seams[off]
		start_dir = Vector3(_seams[off + 1], 0, _seams[off + 2])
		end_dir = Vector3(_seams[off + 3], 0, _seams[off + 4])
		if start_dir != Vector3.ZERO:
			fl[0] |= V_SEAM
		if end_dir != Vector3.ZERO:
			fl[n - 1] |= V_SEAM
	if _link_ends.has(id) and n > 0:
		for e: int in _link_ends[id]:
			fl[0 if e == 0 else n - 1] |= V_LINK
	if _links.has(id) and n > 0:
		for lk: Array in _links[id]:
			var lp: PackedVector3Array = lk[1]
			var mark := V_LINK | (V_JUNCTION if bool(lk[2]) else 0)
			if int(lk[0]) == 0:
				var head := PackedVector3Array()
				var hf := PackedByteArray()
				for k in range(lp.size() - 1, -1, -1):
					head.append(lp[k])
					hf.append(mark if k == lp.size() - 1 else 0)
					var v := lp[k] - (lp[k - 1] if k > 0 else pts[0])
					arc -= Vector2(v.x, v.z).length()
				head.append_array(pts)
				hf.append_array(fl)
				pts = head
				fl = hf
			else:
				for k in lp.size():
					pts.append(lp[k])
					fl.append(mark if k == lp.size() - 1 else 0)
	var hw: float = HALF_WIDTH[cls]
	if cls == PISTA_AVIAO and wd > 0:
		hw = wd * 0.5
	return {"id": id, "cls": cls, "name": road_names[name_i] if name_i < road_names.size() else "", "pts": pts, "flags": fl, "hw": hw,
		"arc": arc, "start_dir": start_dir, "end_dir": end_dir, "ring": _rings.get(id)}


func buildings_in_cell(cx: int, cz: int) -> Array:
	var out: Array = []
	for id in _cell_ids(_pred_idx, cx, cz):
		out.append(building(id))
	return out


func nearby_buildings(p: Vector3, radius: float, max_side: float) -> Array:
	## A caixa do índice acompanha o centro, não o contorno do prédio. A meia diagonal
	## inclui o canto próximo até quando o centro fica na célula vizinha.
	var reach := radius + max_side * 0.707107
	var seen := {}
	var result := []
	for cz in range(floori((p.z - reach) / CELL), floori((p.z + reach) / CELL) + 1):
		for cx in range(floori((p.x - reach) / CELL), floori((p.x + reach) / CELL) + 1):
			for id in _cell_ids(_pred_idx, cx, cz):
				var offset := 8 + 24 * id
				var dx := _pred.decode_float(offset) - p.x
				var dz := _pred.decode_float(offset + 4) - p.z
				var dist2 := dx * dx + dz * dz
				if dist2 > reach * reach or seen.has(id):
					continue
				var w := _pred.decode_u16(offset + 8) * 0.1
				var d := _pred.decode_u16(offset + 10) * 0.1
				var limit := radius + sqrt(w * w + d * d) * 0.5
				if dist2 <= limit * limit:
					result.append(building(id))
					seen[id] = true
	return result


func building(id: int) -> Dictionary:
	var p := 8 + id * 24
	return {
		"id": id,
		"x": _pred.decode_float(p), "z": _pred.decode_float(p + 4),
		"w": _pred.decode_u16(p + 8) / 10.0, "d": _pred.decode_u16(p + 10) / 10.0,
		"rot": _pred.decode_u16(p + 12) / 65535.0 * TAU,
		"floors": _pred.decode_u8(p + 14), "kind": _pred.decode_u8(p + 15), "pal": _pred.decode_u8(p + 16),
		"flags": _pred.decode_u8(p + 17), "dist": _pred.decode_u16(p + 18), "base": _pred.decode_float(p + 20),
	}


# ------------------------------------------------------------------ áreas (praças, campos...)

func _index_areas() -> void:
	## Cada área entra em todas as células que ela toca (a célula do centro é a que desenha).
	_areas_idx.clear()
	var id := 0
	for a: Dictionary in meta.get("areas", []):
		var c: Array = a["c"]
		_put_area({"id": id, "tipo": String(a["tipo"]), "x": float(c[0]), "z": float(c[1]), "w": float(a["w"]), "d": float(a["d"]),
			"rot": float(a["rot"]), "dist": int(a.get("bairro", 0))})
		id += 1


func _put_area(area: Dictionary) -> void:
	var r := 0.5 * sqrt(float(area["w"]) * float(area["w"]) + float(area["d"]) * float(area["d"]))
	var c0 := Vector2i(int(floor((float(area["x"]) - r) / CELL)), int(floor((float(area["z"]) - r) / CELL)))
	var c1 := Vector2i(int(floor((float(area["x"]) + r) / CELL)), int(floor((float(area["z"]) + r) / CELL)))
	for j in range(c0.y, c1.y + 1):
		for i in range(c0.x, c1.x + 1):
			var k := Vector2i(i, j)
			if not _areas_idx.has(k):
				_areas_idx[k] = []
			(_areas_idx[k] as Array).append(area)


## Lote escolhido ao abrir o jogo (concessionárias). Só antes de montar as células.
func add_area(tipo: String, x: float, z: float, width: float, depth: float, rot: float, district: int) -> void:
	_put_area({"id": 1000000 + hash(Vector2i(roundi(x), roundi(z))) % 1000000, "tipo": tipo, "x": x, "z": z, "w": width, "d": depth, "rot": rot, "dist": district})


func _index_beaches() -> void:
	## Cada ponto de praia (beira d'água a cada 24 m, com a direção da terra e a largura da areia)
	## entra na célula onde está.
	_beach_idx.clear()
	beaches.clear()
	var bi := 0
	for b: Dictionary in meta.get("praias", []):
		beaches.append({"nome": String(b["nome"]), "urbana": bool(b["urbana"])})
		var pts: Array = b["pts"]
		# largura e direção suavizadas (o calçadão e a linha de quiosques não fazem degrau)
		var sw := PackedFloat32Array()
		var snx := PackedFloat32Array()
		var snz := PackedFloat32Array()
		for i in pts.size():
			var aw := 0.0
			var ax := 0.0
			var az := 0.0
			var cnt := 0.0
			for k in range(maxi(i - 3, 0), mini(i + 4, pts.size())):
				var q2: Array = pts[k]
				aw += float(q2[4])
				ax += float(q2[2])
				az += float(q2[3])
				cnt += 1.0
			var ln := maxf(Vector2(ax, az).length(), 0.001)
			sw.append(aw / cnt)
			snx.append(ax / ln)
			snz.append(az / ln)
		var list: Array = []
		for i in pts.size():
			var q: Array = pts[i]
			var pt := {"x": float(q[0]), "z": float(q[1]), "nx": snx[i], "nz": snz[i], "w": sw[i],
				"urb": int(q[5]) == 1, "i": i, "praia": bi}
			list.append(pt)
		# a fatia de Porto Aurora tem a praia dela, feita à mão: nada de móvel de praia por cima
		var keep: Array = []
		for pt: Dictionary in list:
			keep.append(not pa_rect.grow(float(pt["w"]) + 60.0).has_point(Vector2(pt["x"], pt["z"])))
		for i in list.size():
			var pt: Dictionary = list[i]
			if not keep[i]:
				continue
			if i + 1 < list.size() and keep[i + 1]:
				pt["next"] = list[i + 1]
			var k := Vector2i(int(floor(pt["x"] / CELL)), int(floor(pt["z"] / CELL)))
			if not _beach_idx.has(k):
				_beach_idx[k] = []
			(_beach_idx[k] as Array).append(pt)
		bi += 1


func beach_points_in_cell(cx: int, cz: int) -> Array:
	return _beach_idx.get(Vector2i(cx, cz), [])


func areas_in_cell(cx: int, cz: int) -> Array:
	return _areas_idx.get(Vector2i(cx, cz), [])


# ------------------------------------------------------------------ nomes

func building_district(b: Dictionary) -> Dictionary:
	var index := int(b.get("dist", 0)) - 1
	if index >= 0 and index < districts.size():
		return districts[index]
	return district_info(b.x, b.z)


func district_info(x: float, z: float) -> Dictionary:
	var d := district_at(x, z)
	if d <= 0 or d > districts.size():
		return {}
	return districts[d - 1]


func place_name(p: Vector3) -> String:
	var di := district_info(p.x, p.z)
	var cx := int(floor(p.x / CELL))
	var cz := int(floor(p.z / CELL))
	var best := ""
	var bd := 1e9
	for rd: Dictionary in roads_in_cell(cx, cz):
		if String(rd["name"]) == "":
			continue
		for q: Vector3 in rd["pts"]:
			var d := Vector2(q.x - p.x, q.z - p.z).length()
			if d < bd:
				bd = d
				best = rd["name"]
	if bd < float(14.0):
		return best if di.is_empty() else "%s · %s" % [best, di["nome"]]
	if not di.is_empty():
		if String(di["cidade"]) == String(di["nome"]):
			return String(di["nome"])
		return "%s · %s" % [di["nome"], di["cidade"]]
	var b := biome_at(p.x, p.z)
	match b:
		OCEANO:
			return "Mar de Costa Verde"
		AREIA, RESTINGA:
			return "Praia"
		MATA, AMAZONIA:
			return "Mata"
		CERRADO:
			return "Cerrado"
		CANA:
			return "Canavial"
		MANGUE:
			return "Mangue"
	if best != "":
		return best
	return "Costa Verde"


func is_water(x: float, z: float) -> bool:
	return (flags_at(x, z) & F_AGUA) != 0 or biome_at(x, z) == OCEANO


## Onde o jogador pode ficar em pé em (x, z): fora de prédio, acima da água e do relevo.
## Se o clique cai dentro de um prédio, no mar ou num barranco, anda até a calçada, a ponte
## ou o chão seco mais perto. A altura já vem com folga para não nascer dentro da malha.
func safe_stand(x: float, z: float) -> Vector3:
	var margin := 25.0
	var x1 := x0 + float(w) * res - margin
	var z1 := z0 + float(h) * res - margin
	x = clampf(x, x0 + margin, x1)
	z = clampf(z, z0 + margin, z1)
	var bcache := {}
	var dcache := {}
	var deck := _deck_point(x, z, dcache)
	if deck != Vector3.INF:
		return deck
	var direct := _try_stand(x, z, bcache)
	if direct != Vector3.INF:
		return direct
	var wet := is_water(x, z) or height(x, z) < sea_level + 0.35
	var max_r := 640.0 if wet else 72.0
	var step := 18.0 if wet else 6.0
	var best := Vector3.INF
	var best_d := 1.0e9
	var soft := Vector3.INF
	var soft_s := 99.0
	var r := step
	while r <= max_r:
		var n := maxi(int(ceil(TAU * r / step)), 8)
		var hit := false
		for i in n:
			var ang := TAU * float(i) / float(n)
			var px := clampf(x + cos(ang) * r, x0 + margin, x1)
			var pz := clampf(z + sin(ang) * r, z0 + margin, z1)
			var on_deck := _deck_point(px, pz, dcache)
			if on_deck != Vector3.INF:
				var dd := Vector2(on_deck.x - x, on_deck.z - z).length()
				if dd < best_d:
					best_d = dd
					best = on_deck
					hit = true
				continue
			var pushed := _push_buildings(px, pz, bcache)
			if pushed == Vector2.INF:
				continue
			if is_water(pushed.x, pushed.y) or height(pushed.x, pushed.y) < sea_level + 0.3:
				continue
			var sl := _slope(pushed.x, pushed.y)
			var cand := _stand_y(pushed.x, pushed.y)
			var dist := Vector2(cand.x - x, cand.z - z).length()
			if sl <= 1.05 and dist < best_d:
				best_d = dist
				best = cand
				hit = true
			elif sl < soft_s:
				soft_s = sl
				soft = cand
		if hit:
			return best
		r += step
	if soft != Vector3.INF:
		return soft
	var out := _push_buildings(x, z, bcache)
	if out != Vector2.INF and not is_water(out.x, out.y):
		return _stand_y(out.x, out.y)
	return _stand_y(x, z)


func _try_stand(x: float, z: float, bcache: Dictionary) -> Vector3:
	if is_water(x, z) or height(x, z) < sea_level + 0.3:
		return Vector3.INF
	var p := _push_buildings(x, z, bcache)
	if p == Vector2.INF:
		return Vector3.INF
	if is_water(p.x, p.y) or height(p.x, p.y) < sea_level + 0.3:
		return Vector3.INF
	if _slope(p.x, p.y) > 1.05:
		return Vector3.INF
	return _stand_y(p.x, p.y)


func _stand_y(x: float, z: float) -> Vector3:
	## Folga sobre o relevo. A malha da célula é linear entre amostras de 5 m: o ponto mais alto
	## ali por perto cobre o triângulo, sem içar o jogador morro acima.
	var base := height(x, z)
	var top := base
	for o: Vector2 in [Vector2(3, 0), Vector2(-3, 0), Vector2(0, 3), Vector2(0, -3), Vector2(3, 3), Vector2(-3, 3)]:
		top = maxf(top, height(x + o.x, z + o.y))
	top = minf(top, base + 3.0)
	return Vector3(x, top + 0.55, z)


func _slope(x: float, z: float) -> float:
	var e := 3.0
	var dx := height(x + e, z) - height(x - e, z)
	var dz := height(x, z + e) - height(x, z - e)
	return Vector2(dx, dz).length() / (e * 2.0)


func _push_buildings(x: float, z: float, cache: Dictionary) -> Vector2:
	## Empurra para fora da planta do prédio (a caixa de colisão é o retângulo w × d).
	var p := Vector2(x, z)
	for _attempt in 5:
		var bd := _hit_building(p.x, p.y, 1.25, cache)
		if bd.is_empty():
			return p
		var rot: float = bd["rot"]
		var ax := Vector2(cos(rot), -sin(rot))
		var az := Vector2(sin(rot), cos(rot))
		var off := p - Vector2(float(bd["x"]), float(bd["z"]))
		var lx := off.dot(ax)
		var lz := off.dot(az)
		var hw := float(bd["w"]) * 0.5 + 1.45
		var hd := float(bd["d"]) * 0.5 + 1.45
		if hw - absf(lx) <= hd - absf(lz):
			lx = hw if lx >= 0.0 else -hw
		else:
			lz = hd if lz >= 0.0 else -hd
		p = Vector2(float(bd["x"]), float(bd["z"])) + ax * lx + az * lz
	if _hit_building(p.x, p.y, 0.9, cache).is_empty():
		return p
	return Vector2.INF


func _hit_building(x: float, z: float, margin: float, cache: Dictionary) -> Dictionary:
	var cx := int(floor(x / CELL))
	var cz := int(floor(z / CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for bd: Dictionary in _cached_buildings(cx + dx, cz + dz, cache):
				if _in_footprint(bd, x, z, margin):
					return bd
	return {}


func _cached_buildings(cx: int, cz: int, cache: Dictionary) -> Array:
	var key := Vector2i(cx, cz)
	if cache.has(key):
		return cache[key]
	var got: Array = buildings_in_cell(cx, cz)
	cache[key] = got
	return got


func _in_footprint(bd: Dictionary, x: float, z: float, margin: float) -> bool:
	var rot: float = bd["rot"]
	var ax := Vector2(cos(rot), -sin(rot))
	var az := Vector2(sin(rot), cos(rot))
	var off := Vector2(x - float(bd["x"]), z - float(bd["z"]))
	return absf(off.dot(ax)) < float(bd["w"]) * 0.5 + margin and absf(off.dot(az)) < float(bd["d"]) * 0.5 + margin


func _deck_point(x: float, z: float, cache: Dictionary) -> Vector3:
	## Em cima do tabuleiro, se (x, z) cai numa ponte. O relevo aí embaixo é rio ou vão.
	var cx := int(floor(x / CELL))
	var cz := int(floor(z / CELL))
	var best_d := 1.0e9
	var by := 0.0
	var found := false
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			for seg: Array in _bridge_segs(cx + dx, cz + dz, cache):
				var a: Vector3 = seg[0]
				var b: Vector3 = seg[1]
				var hw: float = seg[2]
				var abx := b.x - a.x
				var abz := b.z - a.z
				var l2 := abx * abx + abz * abz
				if l2 < 1.0e-4:
					continue
				var t := clampf(((x - a.x) * abx + (z - a.z) * abz) / l2, 0.0, 1.0)
				var d2 := (x - (a.x + abx * t)) * (x - (a.x + abx * t)) + (z - (a.z + abz * t)) * (z - (a.z + abz * t))
				var lim := hw + 0.8
				if d2 < lim * lim and d2 < best_d:
					best_d = d2
					by = lerpf(a.y, b.y, t)
					found = true
	if not found:
		return Vector3.INF
	return Vector3(x, by + 0.55, z)


func _bridge_segs(cx: int, cz: int, cache: Dictionary) -> Array:
	var key := Vector2i(cx, cz)
	if cache.has(key):
		return cache[key]
	var out: Array = []
	for rd: Dictionary in roads_in_cell(cx, cz):
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		var bridge := false
		for i in pts.size() - 1:
			if (fl[i] & V_BRIDGE) != 0 and (fl[i + 1] & V_BRIDGE) != 0:
				bridge = true
				break
		if not bridge:
			continue
		var use := pts
		if not PROFILED.has(int(rd["cls"])):
			use = anchor_bridges(pts, fl)
		var hw: float = rd["hw"]
		for i in use.size() - 1:
			if (fl[i] & V_BRIDGE) != 0 and (fl[i + 1] & V_BRIDGE) != 0:
				out.append([use[i], use[i + 1], hw])
	cache[key] = out
	return out
