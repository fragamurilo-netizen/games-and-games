class_name WorldCell
extends RefCounted
## Monta uma célula de 250 × 250 m do mapa: relevo (malha e colisão), ruas e rodovias (com
## calçada, meio-fio, pontes e trilhos), prédios gerados (por tipo: casa, sobrado, prédio, torre,
## barraco, palafita, galpão, chalé...), plantas por bioma, postes e árvores de rua.
## Roda numa thread: só lê WorldData/Vegetation e devolve arrays; a cena é montada depois.

const ARCHITECTURE := preload("res://scripts/world/costa_verde/cities/architecture.gd")
const LUGARES := preload("res://scripts/world/costa_verde/lugares_render.gd")
const CELL := 250.0
const FH := 3.0

# estilos de fachada (UV2.x no shader facade.gdshader); +32 = fachada da frente (com porta)
enum { S_PLASTER, S_BRICK, S_GLASS, S_SHOP, S_METAL, S_WOOD, S_TIMBER, S_LAJE, S_TELHA, S_ZINCO,
	S_CONTAINER, S_STONE, S_GRID, S_PLAIN, S_MURO, S_POOL, S_FIELD, S_SEATS, S_GLOW, S_PALHA }
const FRONT := 32

# tipos de prédio (mesma ordem de cityplan.KIND_NAMES)
enum { K_CASA, K_SOBRADO, K_PREDIO, K_TORRE, K_COMERCIO, K_BARRACO, K_BLOCO, K_GALPAO, K_CONTEINERES,
	K_MANSAO, K_CHALE, K_ENXAIMEL, K_IGREJA, K_CAMPUS, K_LAMINA, K_MINISTERIO, K_PALACIO, K_TERMINAL,
	K_HANGAR, K_ESTADIO, K_SITIO, K_CELEIRO, K_POSTO, K_PALAFITA, K_USINA }
const FL_POOL := 1
const FL_STILTS := 2
const FL_GLASS := 4
const FL_WALL := 8

const PASTEL := ["#f1ece0", "#efe2c2", "#f3d9a4", "#e9c39b", "#f0b9a3", "#cfe0e8", "#bcd3c3", "#d9d2e6", "#e6e6e6", "#f5e8b8", "#e8a87c", "#c7ccd1", "#ffffff", "#d8c3a5", "#a9c4d8", "#e2b8b8"]
const VIVID := ["#e2b33c", "#4f8fc0", "#d96b4a", "#6aa67a", "#e98fb0", "#f2d16b", "#5fb3b3", "#c0574a", "#9e7bc4", "#f0f0f0", "#3d7f6a", "#e07b39"]
const ROOF := ["#a65233", "#8f4a2f", "#b86a42", "#6f4a3a", "#5e5e5e", "#8a3d2b"]
# vidro azulado, verde e bronze, concreto claro e escuro: a avenida não fica toda azul
const TOWER := ["#7d93a6", "#5d7487", "#8fa3a0", "#a3a8ad", "#6b7f99", "#4f6070", "#8c7f6e", "#6f8577", "#b4ada2", "#3f4a55", "#9a8f84", "#7a8a8f"]

var city_triangles := 0
var data: WorldData
var veg: Vegetation
var cx := 0
var cz := 0
var ox := 0.0
var oz := 0.0
var step := 5.0
var n := 51
var grid := PackedFloat32Array()      # (n + 2)² com borda
var rng := RandomNumberGenerator.new()
var occ := PackedByteArray()          # 2 m, 125 × 125
const OCC_RES := 2.0
const OCC_N := 125

var terrain := {}
var roads := GeoBuf.new()
var structs := GeoBuf.new()
var facades := GeoBuf.new()
var boxes: Array = []                 # [Transform3D, Vector3 size]
var trunks: Array = []                # [Vector3 pos, raio, altura]
var plants: Dictionary = {}           # espécie -> Array[Transform3D]
var lamps: Array = []                 # Transform3D
var lights: Array = []                # Vector3 (luz de rua)
var fixtures := PackedVector3Array()  # posição da lâmpada na ponta do braço
var storefronts := PackedVector4Array()  # posição da luz sob a marquise e semente da vitrine
var poles: Dictionary = {}            # poste de rua (id do objeto) -> [Transform3D]
var glows: Array = []                 # Vector3: chão iluminado embaixo de cada luz (poça de luz à noite)
var _doors: PackedVector2Array = []   # porta (meio da fachada) de cada prédio perto da célula
var _bld_rects: Array = []            # [x, z, meias dimensões, rotação, inversa] dos prédios vizinhos
var _building_grid := {}              # candidatos a obstruir uma marquise ou peça da rua
var _cell_roads: Array = []           # vias que passam pela célula e pelas vizinhas (para a calçada e a mobília não cair no leito)
var _road_grid: Dictionary = {}       # Vector2i (balde de ROAD_BUCKET m) -> trechos de via que passam por ele
const ROAD_BUCKET := 16.0
const SUB_LEITO := 2.5                # pedaço máximo do leito que segue o relevo (o chão é de 2,5 a 5 m)
const SUB_PERFIL := 10.0              # pedaço de via com perfil próprio (rodovia, ponte)
const ALLEY_WALK := 0.85
# Os perfis e recortes só vivem durante a montagem das calçadas.
var _walk_profiles := {}
var _walk_clips := {}
var _pole_i := 0
var trails_buf := GeoBuf.new()        # trilhas e caminhos de terra (WildBuilder)
var falls_buf := GeoBuf.new()         # lâminas e espuma das cachoeiras
var waters: Array = []                # [{poly: PackedVector2Array, y, kind, flow?}] lagoas e poços
var fires: Array = []                 # Vector3 de fogueiras (chama e fumaça)
var mists: Array = []                 # Vector3 de névoa no pé das quedas
var signs: Array = []                 # [Transform3D, texto, cor do texto, tamanho do pixel, id do prédio ou -1] letreiro dos prédios de serviço
var _svc_col := ""                    # parede do prédio de serviço em montagem ("" = a cor do tipo)
var _svc_front := -1                  # fachada da frente do prédio de serviço em montagem (-1 = a do tipo)

## Prédios de serviço (CivicPlan: id do prédio -> {uso, nome...}) e a cara de fora de cada uso
## (data/world/fachadas_servico.json). Preenchidos uma vez na thread principal por
## prepare_services, antes de montar células; as threads só leem.
static var civic: Dictionary = {}
static var svc: Dictionary = {}
const SVC_CFG := "res://data/world/fachadas_servico.json"
const SVC_FRONT := {"reboco": S_PLASTER, "loja": S_SHOP, "vidro": S_GLASS, "metal": S_METAL, "grade": S_GRID}
## +64 no estilo: a peça fica quando o prédio montado de perto esconde a caixa de longe
const KEEP := 64
## tipos com telhado de casa: letreiro em placa no recuo ou pequena na parede
const HOUSE_KINDS := [K_CASA, K_SOBRADO, K_CHALE, K_ENXAIMEL, K_MANSAO, K_SITIO]


static func prepare_services(d: WorldData) -> void:
	service_cfg()
	civic = CivicPlan.of(d, InteriorStreamer.REGIONS).by_id


static func service_cfg() -> Dictionary:
	if svc.is_empty() and FileAccess.file_exists(SVC_CFG):
		svc = (JSON.parse_string(FileAccess.get_file_as_string(SVC_CFG)) as Dictionary).get("usos", {})
	return svc


static func service_wall(uso: String, b: Dictionary) -> String:
	## Cor da parede do prédio de serviço, a mesma de longe e no prédio montado; "" = a do tipo.
	var cols: Array = (service_cfg().get(uso, {}) as Dictionary).get("parede", [])
	if cols.is_empty() or (int(b["flags"]) & FL_GLASS) != 0:
		return ""
	return String(cols[int(b["pal"]) % cols.size()])


static func build(d: WorldData, v: Vegetation, ccx: int, ccz: int) -> WorldCell:
	var c := WorldCell.new()
	c.data = d
	c.veg = v
	c.cx = ccx
	c.cz = ccz
	c.ox = ccx * CELL
	c.oz = ccz * CELL
	c.rng.seed = hash(Vector2i(ccx, ccz)) & 0x7fffffff
	c._run()
	return c


## Parede invisível na divisa jogável (recorte do mapa): trechos da linha que cruzam esta célula
## viram caixas altas. Do lado de fora o chão sobe em serra; a parede só garante que ninguém
## passe por cima dela, a pé, de carro ou pelo túnel da rodovia.
func _border_wall() -> void:
	var bl := data.border
	if bl.size() < 2:
		return
	var rect := Rect2(ox - 2.0, oz - 2.0, CELL + 4.0, CELL + 4.0)
	for i in bl.size() - 1:
		var a := bl[i]
		var b := bl[i + 1]
		var mid := (a + b) * 0.5
		if not rect.has_point(mid):
			continue
		var d := b - a
		var gy := data.height(mid.x, mid.y)
		var xf := Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), Vector3(mid.x, gy, mid.y))
		boxes.append([xf, Vector3(1.5, 900.0, d.length() + 1.0)])


func _run() -> void:
	occ.resize(OCC_N * OCC_N)
	var all_roads := data.roads_in_cell(cx, cz)
	_terrain(all_roads)
	_border_wall()
	# a frente dos prédios de serviço (marquise, mastros) olha onde começa a calçada
	_cell_roads = all_roads
	# Muros, postes e mobiliário consultam a mesma grade de eixos do tráfego,
	# incluindo as emendas e as vias que passam na margem da célula.
	_build_road_grid(all_roads)
	var blds := data.buildings_in_cell(cx, cz)
	# caixas de todos antes de montar: a frente de um prédio de serviço não entra no vizinho
	for b: Dictionary in blds:
		_index_building(b["x"], b["z"], Vector2(b["w"], b["d"]) * 0.5, Basis(Vector3.UP, b["rot"]))
	for b: Dictionary in blds:
		if int(floor(float(b["x"]) / CELL)) == cx and int(floor(float(b["z"]) / CELL)) == cz:
			_building(b)
		_occ_rect(b["x"], b["z"], b["w"] + 2.0, b["d"] + 2.0, b["rot"])
		# frente = +Z local, virada para a rua: poste não fica na porta
		var fr := Basis(Vector3.UP, float(b["rot"])) * Vector3(0, 0, float(b["d"]) * 0.5)
		_doors.append(Vector2(float(b["x"]) + fr.x, float(b["z"]) + fr.z))
	for a: Dictionary in data.areas_in_cell(cx, cz):
		var tipo := String(a["tipo"])
		if tipo == "campo_terra" or tipo == "campo_grama" or tipo == "cemiterio" or LUGARES.OCUPA.has(tipo):
			_occ_rect(a["x"], a["z"], float(a["w"]) + 1.0, float(a["d"]) + 1.0, a["rot"])
		if int(floor(float(a["x"]) / CELL)) == cx and int(floor(float(a["z"]) / CELL)) == cz:
			_area(a)
	for bp: Dictionary in data.beach_points_in_cell(cx, cz):
		_beach(bp)
	for rd: Dictionary in all_roads:
		var home: Vector3 = rd["pts"][0]
		var mine := int(floor(home.x / CELL)) == cx and int(floor(home.z / CELL)) == cz
		_road(rd, mine)
	for rd: Dictionary in all_roads:
		if int(rd.cls) <= WorldData.VIELA and _walk_profiles.has(rd.id):
			_sidewalks(rd)
	_walk_profiles.clear()
	_walk_clips.clear()
	preload("res://scripts/world/costa_verde/street_details.gd").build(self, blds)
	WildBuilder.build(self)
	WildBuilder.scree(self)
	_vegetation()
	WildBuilder.finish_plants(self)
	preload("res://scripts/world/costa_verde/country_details.gd").build(self)


# ------------------------------------------------------------------ relevo

func _terrain(all_roads: Array) -> void:
	var cell_rect := Rect2(ox, oz, CELL, CELL)
	var near_pa := cell_rect.grow(80.0).intersects(data.pa_rect)
	step = 2.5 if near_pa else 5.0
	n = int(CELL / step) + 1
	# A malha, a colisão e as consultas avulsas usam os mesmos perfis.
	var prof: Array = data._profiles.get(Vector2i(cx, cz), [])
	var m := n + 2
	grid.resize(m * m)
	for j in m:
		var z := oz + (j - 1) * step
		for i in m:
			var x := ox + (i - 1) * step
			var hh := data.base_height(x, z)
			if not prof.is_empty():
				hh = WorldData.road_blend(prof, x, z, hh)
			grid[j * m + i] = hh
	# malha
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	var heights := PackedFloat32Array()
	heights.resize(n * n)
	for j in n:
		for i in n:
			var g := (j + 1) * m + (i + 1)
			var hh := grid[g]
			heights[j * n + i] = hh
			verts[j * n + i] = Vector3(ox + i * step, hh, oz + j * step)
			norms[j * n + i] = Vector3(grid[g - 1] - grid[g + 1], 2.0 * step, grid[g - m] - grid[g + m]).normalized()
	var pa := data.pa_rect
	for j in n - 1:
		for i in n - 1:
			var x0 := ox + i * step
			var z0 := oz + j * step
			if near_pa and x0 >= pa.position.x and x0 + step <= pa.end.x and z0 >= pa.position.y and z0 + step <= pa.end.y:
				continue
			var a := j * n + i
			idx.append_array([a, a + 1, a + n, a + 1, a + n + 1, a + n])
	# colisão: os mesmos triângulos (sem as saias), já em ordem de faces; o morro em cima de um
	# túnel fica sem colisão no corredor da via (o túnel tem chão, paredes e teto próprios)
	var tun := _tunnel_segments(all_roads)
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	var nfc := 0
	for q in range(0, idx.size(), 3):
		var a := verts[idx[q]]
		var b := verts[idx[q + 1]]
		var c := verts[idx[q + 2]]
		if not tun.is_empty() and _in_tunnel(tun, (a + b + c) / 3.0):
			continue
		faces[nfc] = a
		faces[nfc + 1] = b
		faces[nfc + 2] = c
		nfc += 3
	faces.resize(nfc)
	# saias nas bordas (escondem frestas entre células de passo diferente)
	var edges := [[0, 1, 0], [n * (n - 1), 1, 0], [0, n, 1], [n - 1, n, 1]]
	for e in edges:
		var start: int = e[0]
		var stride: int = e[1]
		var base := verts.size()
		for k in n:
			var vi := start + k * stride
			verts.append(verts[vi] - Vector3(0, 1.8, 0))
			norms.append(norms[vi])
		for k in n - 1:
			var a := start + k * stride
			var b := a + stride
			idx.append_array([a, base + k, b, b, base + k, base + k + 1])
			idx.append_array([a, b, base + k, b, base + k + 1, base + k])
	terrain = {"v": verts, "n": norms, "i": idx, "faces": faces, "heights": heights, "n_side": n, "step": step}


## Trechos de túnel (os dois pontos dentro do morro) das vias que passam pela célula.
## Ferrovia fica de fora: carro não anda nos trilhos dentro do morro.
func _tunnel_segments(all_roads: Array) -> Array:
	var out: Array = []
	for rd: Dictionary in all_roads:
		if int(rd["cls"]) == WorldData.FERROVIA:
			continue
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		for i in pts.size() - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
				out.append([pts[i], pts[i + 1], float(rd["hw"])])
	return out


## O ponto está no corredor de um túnel, na altura da via ou acima (é morro por cima dela)?
static func _in_tunnel(tun: Array, p: Vector3) -> bool:
	for t: Array in tun:
		var a: Vector3 = t[0]
		var b: Vector3 = t[1]
		var abx := b.x - a.x
		var abz := b.z - a.z
		var l2 := abx * abx + abz * abz
		if l2 < 1e-6:
			continue
		# só ao lado do trecho (com 2 m de folga nas emendas): o círculo em volta da ponta abria
		# um buraco no chão do corte aberto logo depois da boca, e o carro caía nele
		var raw := ((p.x - a.x) * abx + (p.z - a.z) * abz) / l2
		var slack := 2.0 / sqrt(l2)
		if raw < -slack or raw > 1.0 + slack:
			continue
		var k := clampf(raw, 0.0, 1.0)
		var dx := p.x - a.x - abx * k
		var dz := p.z - a.z - abz * k
		var hw: float = t[2]
		if dx * dx + dz * dz < (hw + 2.5) * (hw + 2.5) and p.y > lerpf(a.y, b.y, k) - 0.3:
			return true
	return false


## Caixa inclinada ao longo de um trecho de via (de p0 a p1), com o topo `top` acima da linha
## da via e `h` de altura, deslocada `side` metros para o lado. Para tabuleiro de ponte, chão e
## parede de túnel e guarda-corpo: emendam sem degrau mesmo na rampa.
func _seg_box(p0: Vector3, p1: Vector3, width: float, top: float, h: float, side := 0.0, extra := 0.5) -> void:
	var d := p1 - p0
	var flat := Vector2(d.x, d.z).length()
	if flat < 0.05:
		return
	var pitch := atan2(d.y, flat)
	var basis := Basis(Vector3.UP, atan2(d.x, d.z)) * Basis(Vector3.RIGHT, -pitch)
	var mid := (p0 + p1) * 0.5 + basis * Vector3(side, top - h * 0.5, 0.0)
	boxes.append([Transform3D(basis, mid), Vector3(width, h, d.length() + extra)])


func grid_h(x: float, z: float) -> float:
	return sample_grid(grid, n + 2, (x - ox) / step + 1.0, (z - oz) / step + 1.0)


## Interpolação pela mesma diagonal da malha. Também usada após a montagem,
## quando a célula conserva só as amostras compactas, sem a borda auxiliar.
static func sample_grid(samples: PackedFloat32Array, m: int, fx: float, fz: float) -> float:
	var i := clampi(floori(fx), 0, m - 2)
	var j := clampi(floori(fz), 0, m - 2)
	var tx := clampf(fx - i, 0.0, 1.0)
	var tz := clampf(fz - j, 0.0, 1.0)
	var a := samples[j * m + i]
	var b := samples[j * m + i + 1]
	var c := samples[(j + 1) * m + i]
	var d := samples[(j + 1) * m + i + 1]
	if tx + tz <= 1.0:
		return a + (b - a) * tx + (c - a) * tz
	return d + (c - d) * (1.0 - tx) + (b - d) * (1.0 - tz)


func _ground(x: float, z: float) -> float:
	if x >= ox - step and x <= ox + CELL + step and z >= oz - step and z <= oz + CELL + step:
		return grid_h(x, z)
	return data.height(x, z)


# ------------------------------------------------------------------ ocupação (para as plantas)

func _occ_mark(x: float, z: float) -> void:
	var i := int((x - ox) / OCC_RES)
	var j := int((z - oz) / OCC_RES)
	if i >= 0 and j >= 0 and i < OCC_N and j < OCC_N:
		occ[j * OCC_N + i] = 1


func _occ_free(x: float, z: float) -> bool:
	var i := int((x - ox) / OCC_RES)
	var j := int((z - oz) / OCC_RES)
	if i < 0 or j < 0 or i >= OCC_N or j >= OCC_N:
		return true
	return occ[j * OCC_N + i] == 0


## A consulta acontece a cada 25 cm de avanço da marquise e em cada
## tentativa de colocar mobília. O raio cobre a diagonal e a folga de 40 cm
## em cada eixo. O teste final continua usando a caixa rotacionada exata.
func _index_building(x: float, z: float, half: Vector2, basis: Basis) -> void:
	var item := [x, z, half, basis, basis.inverse()]
	_bld_rects.append(item)
	var radius := half.length() + 0.6
	for j in range(floori((z - radius) / ROAD_BUCKET), floori((z + radius) / ROAD_BUCKET) + 1):
		for i in range(floori((x - radius) / ROAD_BUCKET), floori((x + radius) / ROAD_BUCKET) + 1):
			var key := Vector2i(i, j)
			if not _building_grid.has(key):
				_building_grid[key] = []
			(_building_grid[key] as Array).append(item)


func _inside_building(point: Vector3, gap: float, except_center := Vector2.INF) -> bool:
	var key := Vector2i(floori(point.x / ROAD_BUCKET), floori(point.z / ROAD_BUCKET))
	for r: Array in _building_grid.get(key, []):
		if except_center != Vector2.INF and Vector2(r[0], r[1]).distance_squared_to(except_center) < 0.01:
			continue
		var lp := (r[4] as Basis) * Vector3(point.x - float(r[0]), 0, point.z - float(r[1]))
		var half: Vector2 = r[2]
		if absf(lp.x) < half.x + gap and absf(lp.z) < half.y + gap:
			return true
	return false


func _occ_rect(x: float, z: float, w: float, d: float, rot: float) -> void:
	var b := Basis(Vector3.UP, rot)
	# meio passo da grade: virado em ângulo, o passo cheio deixava buracos (árvore no meio da obra)
	var steps_w := maxi(1, ceili(w / (OCC_RES * 0.5)))
	var steps_d := maxi(1, ceili(d / (OCC_RES * 0.5)))
	var cols := PackedFloat32Array()
	cols.resize(steps_d + 1)
	for c in steps_d + 1:
		cols[c] = -d * 0.5 + c * d / steps_d
	for a in steps_w + 1:
		var lx := -w * 0.5 + a * w / steps_w
		for lz in cols:
			var wp := b * Vector3(lx, 0, lz)
			_occ_mark(x + wp.x, z + wp.z)


# ------------------------------------------------------------------ vias

func _occ_row(center: Vector3, normal: Vector3, reach: float) -> void:
	var k := -reach
	while k <= reach:
		_occ_mark(center.x + normal.x * k, center.z + normal.z * k)
		k += 1.6


func _road(rd: Dictionary, mine: bool) -> void:
	var cls: int = rd["cls"]
	var pts: PackedVector3Array = rd["pts"]
	var fl: PackedByteArray = rd["flags"]
	var hw: float = rd["hw"]
	var np := pts.size()
	if np < 2:
		return
	var profiled := cls in WorldData.PROFILED
	var city := cls == WorldData.RUA or cls == WorldData.AVENIDA
	var sw: float = WorldData.SIDEWALK[cls]
	if cls == WorldData.PISTA_AVIAO:
		LUGARES.pista(self, rd, pts, fl)
	# ocupação (plantas não nascem no leito)
	# As pontas de algumas vias ficam muito longe da célula. Manter também
	# uma casa extra da grade, pois int() trunca valores negativos para zero.
	var reach := hw + sw + 1.0
	var bounds := Rect2(ox, oz, CELL, CELL).grow(reach + OCC_RES + 0.1)
	for i in np:
		if fl[i] & WorldData.V_TUNNEL:
			continue
		var p := pts[i]
		var t := _tangent(pts, i)
		var nn := Vector3(-t.z, 0, t.x)
		if bounds.has_point(Vector2(p.x, p.z)):
			_occ_row(p, nn, reach)
		if i < np - 1:
			# ao longo do trecho inteiro (a cada 1,5 m), não só nas pontas: sem isso nasciam
			# árvores (com tronco de colisão) no meio das vias de trechos longos
			var q := pts[i + 1]
			if maxf(p.x, q.x) < bounds.position.x or minf(p.x, q.x) > bounds.end.x or maxf(p.z, q.z) < bounds.position.y or minf(p.z, q.z) > bounds.end.y:
				continue
			var seg_l := Vector2(q.x - p.x, q.z - p.z).length()
			var steps := maxi(int(ceil(seg_l / 1.5)), 1)
			var tq := _tangent(pts, i + 1)
			var nq := Vector3(-tq.z, 0, tq.x)
			for st in range(1, steps):
				var f := float(st) / steps
				var mid := p.lerp(q, f)
				if bounds.has_point(Vector2(mid.x, mid.z)):
					_occ_row(mid, nn.lerp(nq, f).normalized(), reach)
	var cols: PackedFloat32Array
	if hw >= 5.0:
		cols = PackedFloat32Array([-1.0, -0.5, 0.0, 0.5, 1.0])
	else:
		cols = PackedFloat32Array([-1.0, 0.0, 1.0])
	var nc := cols.size()
	var lift := 0.05 if cls != WorldData.FERROVIA else 0.12
	var normals := []
	var ring = rd.get("ring")
	var uv_scale := 1.0 if ring == null else float(ring.scale)
	var arcs := PackedFloat32Array()
	arcs.resize(np)
	for i in np:
		if i > 0:
			arcs[i] = arcs[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
		var t := _tangent(pts, i)
		if (fl[i] & WorldData.V_SEAM) != 0:
			t = rd["start_dir"] if i == 0 else rd["end_dir"]
		elif ring != null and (i == 0 or i == np - 1):
			t = ring.start if i == 0 else ring.end
		normals.append(Vector3(-t.z, 0, t.x))
	# A faixa e o meio-fio continuam na mesma distância e tangente nos dois trechos.
	var uv0 := float(rd.get("arc", 0.0))
	_walk_profiles[int(rd.id)] = [pts, normals, arcs, fl, uv0, uv_scale]
	# Leito. Cada trecho é cortado em pedaços de até SUB_LEITO metros e cada pedaço é montado
	# pela célula onde fica o meio dele: a via aparece inteira em qualquer célula carregada (antes
	# só a célula do primeiro ponto montava a via toda, e o pedaço nas vizinhas sumia quando ela
	# não estava carregada) e o asfalto segue o relevo da própria célula (num trecho longo o
	# asfalto cortava os morrinhos e o chão aparecia por cima dele).
	for i in np - 1:
		if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
			continue
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seglen := arcs[i + 1] - arcs[i]
		var n0: Vector3 = normals[i]
		var n1: Vector3 = normals[i + 1]
		var b0 := (fl[i] & WorldData.V_BRIDGE) != 0
		var b1 := (fl[i + 1] & WorldData.V_BRIDGE) != 0
		var raised := profiled or b0 or b1
		var piece := SUB_PERFIL if raised else SUB_LEITO
		var sub := maxi(int(ceil(seglen / piece)), 1)
		# fileiras nas divisas dos pedaços; os pedaços desta célula que seguem o relevo em linha
		# reta (terreno plano ou rampa) viram um só, para não gastar triângulo à toa
		var first := -1
		var last := -1
		for s in sub:
			if _owns(p0.lerp(p1, (s + 0.5) / sub)):
				if first < 0:
					first = s
				last = s
		if first < 0:
			continue
		var rows: Array = []
		rows.resize(sub + 1)
		# pintura some onde outra via cruza este leito (antes vinha da marca do vértice, que
		# vale por uns 10 m em volta da esquina: a faixa da rua atravessava o cruzamento)
		var jr := PackedFloat32Array()
		jr.resize(sub + 1)
		# Só a superfície da viela termina na sarjeta. O eixo continua no grafo.
		var alley := cls == WorldData.VIELA and not raised
		var gaps := PackedFloat32Array()
		if alley:
			gaps.resize((sub + 1) * nc)
		var dir2 := Vector2(p1.x - p0.x, p1.z - p0.z).normalized()
		for s in range(first, last + 2):
			rows[s] = _leito_row(p0, p1, n0, n1, float(s) / sub, cols, hw, lift, raised, profiled, b0, b1)
			var rw: PackedVector3Array = rows[s]
			var hit := 0.0
			if alley:
				for c in nc:
					var gap := _alley_gap(rw[c])
					gaps[s * nc + c] = gap
					if gap < 0.3:
						hit = 1.0
			else:
				for rp in [rw[0], rw[nc >> 1], rw[nc - 1]]:
					if _crossing_at(Vector2(rp.x, rp.z), int(rd["id"]), dir2, rp.y):
						hit = 1.0
						break
			jr[s] = hit
		var s0 := first
		while s0 <= last:
			if not _owns(p0.lerp(p1, (s0 + 0.5) / sub)):
				s0 += 1
				continue
			var s1 := s0 + 1
			while s1 <= last and not (alley and jr[s0] > 0.0) and _owns(p0.lerp(p1, (s1 + 0.5) / sub)) and _rows_straight(rows, s0, s1 + 1) and jr[s1] == jr[s0] and jr[s1 + 1] == jr[s0]:
				s1 += 1
			var fa := float(s0) / sub
			var fb := float(s1) / sub
			var row_a: PackedVector3Array = rows[s0]
			var row_b: PackedVector3Array = rows[s1]
			var arc_a := (uv0 + arcs[i] + seglen * fa) * uv_scale
			var arc_b := (uv0 + arcs[i] + seglen * fb) * uv_scale
			var ja := jr[s0]
			var jb := jr[s1]
			if alley and ja > 0.0 and jb > 0.0:
				var covered := true
				for c in nc:
					if gaps[s0 * nc + c] >= 0.0 or gaps[s1 * nc + c] >= 0.0:
						covered = false
						break
				if covered:
					s0 = s1
					continue
			var base := roads.size()
			# verde = beirada irregular (road.gdshader); na ponte não há terra embaixo para aparecer
			var edge := Color(1.0, 0.0 if b0 or b1 else 1.0, 1.0)
			for c in nc:
				roads.vert(row_a[c], Vector3.UP, edge, Vector2(cols[c] * hw, arc_a), Vector2(cls, ja))
			for c in nc:
				roads.vert(row_b[c], Vector3.UP, edge, Vector2(cols[c] * hw, arc_b), Vector2(cls, jb))
			for c in nc - 1:
				var a := base + c
				var b := base + nc + c
				# sentido horário visto de cima (a frente no Godot)
				if alley and ja + jb > 0.0:
					var ga := s0 * nc + c
					var gb := s1 * nc + c
					_clip_face(a, b, b + 1, a + 1, Vector4(gaps[ga], gaps[gb], gaps[gb + 1], gaps[ga + 1]))
				else:
					roads.idx.append_array([a, b, a + 1, a + 1, b, b + 1])
			s0 = s1
	if city and sw > 0.0:
		var own_id := int(rd["id"])
		_street_ends(own_id, pts, fl, normals, hw, sw, cls)
		_street_furniture(rd, pts, fl, normals, hw, sw, mine)
	# ponte: tabuleiro, guarda-corpo e pilares (cada trecho na célula onde fica o meio dele)
	for i in np - 1:
		if not _owns(pts[i].lerp(pts[i + 1], 0.5)):
			continue
		if ((fl[i] ^ fl[i + 1]) & 2) != 0 and not profiled:
			# trecho de chão para ponte: rampa com colisão do chão até o tabuleiro (sem isso a
			# ponta do tabuleiro virava parede quando o barranco ficava abaixo dele)
			# a ponta no chão fica 0,4 m abaixo dele: a rampa sai de dentro do relevo (com a rua
			# inclinada de lado, a borda nivelada da caixa virava um degrau na faixa)
			var g0 := pts[i] if (fl[i] & 2) != 0 else Vector3(pts[i].x, _ground(pts[i].x, pts[i].z) - 0.4, pts[i].z)
			var g1 := pts[i + 1] if (fl[i + 1] & 2) != 0 else Vector3(pts[i + 1].x, _ground(pts[i + 1].x, pts[i + 1].z) - 0.4, pts[i + 1].z)
			_seg_box(g0, g1, hw * 2.0 + 1.2, 0.05, 1.3, 0.0, 0.0)
		if (fl[i] & 2) == 0 or (fl[i + 1] & 2) == 0:
			continue
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var n0: Vector3 = normals[i]
		var n1: Vector3 = normals[i + 1]
		var grey := Color("#b9b6ae")
		for side: float in [-1.0, 1.0]:
			var level := city and ((fl[i] | fl[i + 1]) & (WorldData.V_LEVEL | WorldData.V_JUNCTION)) != 0
			_bridge_rail(int(rd["id"]), p0, p1, n0, n1, side, hw, level)
		var l0 := p0 - n0 * (hw + 0.6)
		var r0 := p0 + n0 * (hw + 0.6)
		var l1 := p1 - n1 * (hw + 0.6)
		var r1 := p1 + n1 * (hw + 0.6)
		structs.quad(Vector3(l0.x, p0.y - 1.4, l0.z), Vector3(r0.x, p0.y - 1.4, r0.z), Vector3(r1.x, p1.y - 1.4, r1.z), Vector3(l1.x, p1.y - 1.4, l1.z), Vector3.DOWN, grey,
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
		if i % 2 == 0:
			var gy := _ground(p0.x, p0.z) - 1.0
			if p0.y - 1.4 - gy > 1.0:
				for side: float in [-1.0, 1.0]:
					var pp := p0 + n0 * side * hw * 0.55
					structs.cyl(Vector3(pp.x, gy, pp.z), 0.8, p0.y - 1.4 - gy, 10, grey, Vector2(S_PLAIN, 30.0), false)
		# tabuleiro inclinado com a via (caixas niveladas faziam degraus de até 2 m na rampa da
		# ponte) e guarda-corpo dos dois lados (o carro não cai da ponte)
		_seg_box(p0, p1, (hw + 0.6) * 2.0, 0.05, 1.3)
	# túnel: chão, paredes e teto, e o morro por cima preenchido em caixas (o relevo ficou sem
	# colisão no corredor, ver _in_tunnel)
	if cls != WorldData.FERROVIA:
		for i in np - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) == 0 or not _owns(pts[i].lerp(pts[i + 1], 0.5)):
				continue
			var p0 := pts[i]
			var p1 := pts[i + 1]
			_seg_box(p0, p1, (hw + 2.6) * 2.0, 0.05, 1.3)
			for side: float in [-1.0, 1.0]:
				_seg_box(p0, p1, 1.0, 7.5, 8.0, side * (hw + 1.7), 0.3)
			var d := p1 - p0
			var flat := Vector2(d.x, d.z).length()
			var yaw := atan2(d.x, d.z)
			var nseg := maxi(int(ceil(flat / 5.0)), 1)
			for k in nseg:
				var f := (k + 0.5) / nseg
				var c := p0.lerp(p1, f)
				var roof := c.y + 7.0
				var surf := _ground(c.x, c.z) - 0.1
				if surf - roof < 0.4:
					surf = roof + 0.4
				boxes.append([Transform3D(Basis(Vector3.UP, yaw), Vector3(c.x, (roof + surf) * 0.5, c.z)), Vector3((hw + 6.0) * 2.0, surf - roof, flat / nseg + 0.4)])
	# boca de túnel onde a via entra no morro
	for i in np - 1:
		var t0 := (fl[i] & WorldData.V_TUNNEL) != 0
		var t1 := (fl[i + 1] & WorldData.V_TUNNEL) != 0
		if t0 != t1:
			var outside := i if t1 else i + 1
			var inside := i + 1 if t1 else i
			# rampa de colisão do asfalto de fora até o piso do túnel: a ponta de fora sai 0,4 m
			# de dentro do chão; sem ela, a beirada do piso (5 cm acima da via, e o chão de fora
			# uns 10 cm abaixo dela) era um degrau que o carro pegava como batida
			if cls != WorldData.FERROVIA and _owns(pts[i].lerp(pts[i + 1], 0.5)):
				var po := pts[outside]
				var g_out := Vector3(po.x, minf(_ground(po.x, po.z), po.y) - 0.4, po.z)
				if t1:
					_seg_box(g_out, pts[inside], (hw + 2.6) * 2.0, 0.05, 1.3, 0.0, 0.0)
				else:
					_seg_box(pts[inside], g_out, (hw + 2.6) * 2.0, 0.05, 1.3, 0.0, 0.0)
			if _owns(pts[outside]):
				_portal(pts[outside], pts[inside], hw)
	# cerca de arame na beira das estradas do campo (pasto, lavoura, cerrado)
	if mine and (cls == WorldData.VICINAL or cls == WorldData.ESTRADA_TERRA or cls == WorldData.RODOVIA or cls == WorldData.RODOVIA_DUPLA):
		_rural_fence(pts, fl, normals, hw + (5.0 if cls == WorldData.VICINAL else 9.0))
	# trilhos
	if cls == WorldData.FERROVIA:
		var steel := Color("#6d6a66")
		for i in np - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0 or not _owns(pts[i].lerp(pts[i + 1], 0.5)):
				continue
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var n0: Vector3 = normals[i]
			var n1: Vector3 = normals[i + 1]
			for side: float in [-0.72, 0.72]:
				var a := p0 + n0 * side
				var b := p1 + n1 * side
				var y0 := p0.y + 0.14
				var y1 := p1.y + 0.14
				for dd: float in [-0.04, 0.04]:
					var na := n0 * signf(dd)
					structs.quad(Vector3(a.x + n0.x * dd, y0, a.z + n0.z * dd), Vector3(b.x + n1.x * dd, y1, b.z + n1.z * dd), Vector3(b.x + n1.x * dd, y1 + 0.15, b.z + n1.z * dd), Vector3(a.x + n0.x * dd, y0 + 0.15, a.z + n0.z * dd), na, steel,
						Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
				structs.quad(Vector3(a.x - n0.x * 0.04, y0 + 0.15, a.z - n0.z * 0.04), Vector3(b.x - n1.x * 0.04, y1 + 0.15, b.z - n1.z * 0.04), Vector3(b.x + n1.x * 0.04, y1 + 0.15, b.z + n1.z * 0.04), Vector3(a.x + n0.x * 0.04, y0 + 0.15, a.z + n0.z * 0.04), Vector3.UP, Color("#a9a7a3"),
					Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
	if city:
		_crosswalks(int(rd["id"]), pts, fl, arcs, hw, profiled)
	elif cls == WorldData.VIELA:
		_alley(int(rd["id"]), pts, fl, normals, hw, mine)


func _bridge_rail(own: int, p0: Vector3, p1: Vector3, n0: Vector3, n1: Vector3, side: float, hw: float, level: bool) -> void:
	# Abrir a mesma passagem na malha e na colisão. Preservar o guarda-corpo
	# no lado oposto de um T e nos viadutos que passam em outra altura.
	if not level:
		_rail_piece(p0, p1, n0, n1, side, hw)
		return
	var d := Vector2(p1.x - p0.x, p1.z - p0.z)
	var steps := maxi(1, ceili(d.length() / 1.0))
	var dir := d.normalized()
	var start := -1
	for k in steps + 1:
		if k < steps:
			var f := (k + 0.5) / steps
			var pos := p0.lerp(p1, f) + n0.lerp(n1, f) * side * (hw + 0.45)
			if not _crossing_at(Vector2(pos.x, pos.z), own, dir, pos.y, true):
				if start < 0:
					start = k
				continue
		if start >= 0:
			var fa := float(start) / steps
			var fb := float(k) / steps
			_rail_piece(p0.lerp(p1, fa), p0.lerp(p1, fb), n0.lerp(n1, fa), n0.lerp(n1, fb), side, hw)
			start = -1


func _rail_piece(p0: Vector3, p1: Vector3, n0: Vector3, n1: Vector3, side: float, hw: float) -> void:
	var grey := Color("#b9b6ae")
	var a := p0 + n0 * side * (hw + 0.6)
	var b := p1 + n1 * side * (hw + 0.6)
	var on := n0 * side
	structs.quad(Vector3(a.x, p0.y - 1.4, a.z), Vector3(b.x, p1.y - 1.4, b.z), Vector3(b.x, p1.y + 1.0, b.z), Vector3(a.x, p0.y + 1.0, a.z), on, grey,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 2.4), Vector2(0, 2.4), Vector2(S_PLAIN, 30.0))
	var ai := p0 + n0 * side * (hw + 0.3)
	var bi := p1 + n1 * side * (hw + 0.3)
	structs.quad(Vector3(ai.x, p0.y + 0.05, ai.z), Vector3(bi.x, p1.y + 0.05, bi.z), Vector3(bi.x, p1.y + 1.0, bi.z), Vector3(ai.x, p0.y + 1.0, ai.z), -on, grey,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
	structs.quad(Vector3(ai.x, p0.y + 1.0, ai.z), Vector3(bi.x, p1.y + 1.0, bi.z), Vector3(b.x, p1.y + 1.0, b.z), Vector3(a.x, p0.y + 1.0, a.z), Vector3.UP, grey,
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
	_seg_box(a.lerp(ai, 0.5), b.lerp(bi, 0.5), 0.35, 1.0, 1.1, 0.0, 0.1)


func _owns(p: Vector3) -> bool:
	## Esta célula monta o pedaço de via cujo meio fica nela (cada pedaço sai uma vez só).
	return int(floor(p.x / CELL)) == cx and int(floor(p.z / CELL)) == cz


func _leito_row(p0: Vector3, p1: Vector3, n0: Vector3, n1: Vector3, f: float, cols: PackedFloat32Array, hw: float, lift: float, raised: bool, profiled: bool, b0: bool, b1: bool) -> PackedVector3Array:
	## Uma fileira de vértices atravessando o leito na fração f do trecho p0-p1.
	var row := PackedVector3Array()
	var p := p0.lerp(p1, f)
	var nn := n0.lerp(n1, f).normalized()
	for c in cols:
		var o := c * hw
		var x := p.x + nn.x * o
		var z := p.z + nn.z * o
		var y: float
		if not raised:
			y = _ground(x, z) + lift
		else:
			# via com perfil próprio, ou rampa de ponte: altura da via nas pontas do trecho
			var ya := p0.y + lift - absf(c) * 0.06 if (profiled or b0) else _ground(p0.x + n0.x * o, p0.z + n0.z * o) + lift
			var yb := p1.y + lift - absf(c) * 0.06 if (profiled or b1) else _ground(p1.x + n1.x * o, p1.z + n1.z * o) + lift
			y = lerpf(ya, yb, f)
		row.append(Vector3(x, y, z))
	return row


static func _rows_straight(rows: Array, a: int, b: int) -> bool:
	## As fileiras entre a e b ficam (até 3 cm) na reta entre a fileira a e a b?
	var ra: PackedVector3Array = rows[a]
	var rb: PackedVector3Array = rows[b]
	for k in range(a + 1, b):
		var f := float(k - a) / (b - a)
		var rk: PackedVector3Array = rows[k]
		for c in rk.size():
			if rk[c].distance_squared_to(ra[c].lerp(rb[c], f)) > 0.0009:
				return false
	return true


func _sidewalks(rd: Dictionary) -> void:
	## O passeio acompanha as mesmas fileiras da pista. A esquina é recortada
	## depois de montar as vias, inclusive as que chegam de uma célula vizinha.
	var own := int(rd.id)
	var profile: Array = _walk_profiles[own]
	var pts: PackedVector3Array = profile[0]
	var normals: Array = profile[1]
	var arcs: PackedFloat32Array = profile[2]
	var fl: PackedByteArray = profile[3]
	var hw := float(rd.hw)
	var alley := int(rd.cls) == WorldData.VIELA
	var sw := ALLEY_WALK if alley else float(WorldData.SIDEWALK[int(rd.cls)])
	var uv0 := float(profile[4])
	var scale_uv := float(profile[5])
	for i in pts.size() - 1:
		if ((fl[i] | fl[i + 1]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
			continue
		var length := arcs[i + 1] - arcs[i]
		if length < 0.05:
			continue
		var a := pts[i]
		var b := pts[i + 1]
		var n0: Vector3 = normals[i]
		var n1: Vector3 = normals[i + 1]
		var sub := _walk_steps(length, n0, n1)
		for j in sub:
			var fa := float(j) / sub
			var fb := float(j + 1) / sub
			if not _owns(a.lerp(b, (fa + fb) * 0.5)):
				continue
			var p := a.lerp(b, fa)
			var q := a.lerp(b, fb)
			var na := n0.lerp(n1, fa).normalized()
			var nb := n0.lerp(n1, fb).normalized()
			for side: float in [-1.0, 1.0]:
				_walk_piece(own, i, p, q, na * side, nb * side, hw, sw, (uv0 + arcs[i] + length * fa) * scale_uv, (length / sub) * scale_uv, alley)


func _walk_steps(length: float, n0: Vector3, n1: Vector3) -> int:
	# Nas curvas pronunciadas, seguir também a borda do asfalto entre os nós.
	return maxi(1, ceili(length / (SUB_LEITO if n0.dot(n1) < 0.9975 else step)))


func _walk_piece(own: int, segment: int, a: Vector3, b: Vector3, na: Vector3, nb: Vector3, hw: float, sw: float, arc_a: float, span: float, alley: bool) -> void:
	var ia := a + na * hw
	var ib := b + nb * hw
	var oa := a + na * (hw + sw)
	var ob := b + nb * (hw + sw)
	var mid := Vector2(ia.x + ib.x + oa.x + ob.x, ia.z + ib.z + oa.z + ob.z) * 0.25
	var key := Vector2i(floori(mid.x / ROAD_BUCKET), floori(mid.y / ROAD_BUCKET))
	var radius := sqrt(maxf(maxf(mid.distance_squared_to(Vector2(ia.x, ia.z)), mid.distance_squared_to(Vector2(ib.x, ib.z))),
		maxf(mid.distance_squared_to(Vector2(oa.x, oa.z)), mid.distance_squared_to(Vector2(ob.x, ob.z)))))
	var fragments: Array[PackedVector2Array] = []
	var origin := Vector2(ox, oz)
	var clipped := false
	for it: Array in _road_grid.get(key, []):
		var id := int(it[0])
		var k := int(it[8])
		if id == own:
			# Em uma volta em U o outro ramo pode passar por baixo deste passeio.
			var arcs: PackedFloat32Array = _walk_profiles[own][2]
			if arcs[k + 1] > arcs[segment] - hw * 4.0 and arcs[k] < arcs[segment + 1] + hw * 4.0:
				continue
		var cls := int(it[7])
		var half := float(it[3])
		# Uma só via fica com o piso comum. A ordem por id vale nos dois lados
		# da borda da célula, qualquer que tenha sido a ordem de carregamento.
		var priority := id < own or (id == own and k < segment)
		var wide := not bool(it[6]) and ((cls <= WorldData.AVENIDA and (alley or priority)) or (cls == WorldData.VIELA and alley and priority))
		var margin := half
		if wide:
			margin += ALLEY_WALK if cls == WorldData.VIELA else float(WorldData.SIDEWALK[cls])
		var nearest := Geometry2D.get_closest_point_to_segment(mid, it[1], it[2])
		if nearest.distance_squared_to(mid) >= (margin + radius) * (margin + radius):
			continue
		if bool(it[6]) or cls in WorldData.PROFILED:
			var axis: Vector2 = it[2] - it[1]
			var t := (nearest - Vector2(it[1])).dot(axis) / maxf(axis.length_squared(), 0.0001)
			if absf(lerpf(float(it[4]), float(it[5]), t) - (a.y + b.y) * 0.5) > 2.5:
				continue
		var cutter := _walk_cut(id, k, margin, wide)
		if not clipped:
			fragments.append(PackedVector2Array([Vector2(ia.x, ia.z) - origin, Vector2(ib.x, ib.z) - origin, Vector2(ob.x, ob.z) - origin, Vector2(oa.x, oa.z) - origin]))
			clipped = true
		var pieces: Array[PackedVector2Array] = []
		for piece: PackedVector2Array in fragments:
			pieces.append_array(Geometry2D.clip_polygons(piece, cutter))
		if pieces.is_empty():
			return
		fragments = pieces
	if clipped:
		for piece: PackedVector2Array in fragments:
			_walk_polygon(piece, ia, ib, oa, ob, alley)
		return
	ia.y = _ground(ia.x, ia.z) + (0.05 if alley else 0.22)
	ib.y = _ground(ib.x, ib.z) + (0.05 if alley else 0.22)
	oa.y = _ground(oa.x, oa.z) + (0.10 if alley else 0.22)
	ob.y = _ground(ob.x, ob.z) + (0.10 if alley else 0.22)
	roads.quad(ia, ib, ob, oa, Vector3.UP, Color.WHITE, Vector2(hw, arc_a), Vector2(hw, arc_a + span),
		Vector2(hw + sw, arc_a + span), Vector2(hw + sw, arc_a), Vector2(20, 0))
	if not alley:
		_walk_curb(ia, ib, -na, arc_a)
		_walk_curb(oa, ob, na, arc_a)


func _walk_cut(id: int, k: int, margin: float, wide: bool) -> PackedVector2Array:
	## Faixa real entre as duas bordas da pista. Ao contrário da distância
	## ao eixo, respeita a tangente na curva e a ponta reta de cada ligação.
	var key := Vector3i(id, k, int(wide))
	if _walk_clips.has(key):
		return _walk_clips[key]
	var profile: Array = _walk_profiles[id]
	var pts: PackedVector3Array = profile[0]
	var normals: Array = profile[1]
	var arcs: PackedFloat32Array = profile[2]
	var a := pts[k]
	var b := pts[k + 1]
	var n0: Vector3 = normals[k]
	var n1: Vector3 = normals[k + 1]
	var sub := 1 if n0.dot(n1) >= 0.9975 else _walk_steps(arcs[k + 1] - arcs[k], n0, n1)
	var cut := PackedVector2Array()
	cut.resize((sub + 1) * 2)
	for j in sub + 1:
		var f := float(j) / sub
		var p := a.lerp(b, f)
		var side := n0.lerp(n1, f).normalized() * margin
		cut[j] = Vector2(p.x - side.x - ox, p.z - side.z - oz)
		cut[cut.size() - 1 - j] = Vector2(p.x + side.x - ox, p.z + side.z - oz)
	_walk_clips[key] = cut
	return cut


func _walk_polygon(poly: PackedVector2Array, ia: Vector3, ib: Vector3, oa: Vector3, ob: Vector3, alley: bool) -> void:
	## Fecha cada aresta criada pelo corte. Inclusive as duas diagonais
	## de um canteiro triangular tocado por três pistas diferentes.
	# A operação em coordenadas da célula reduz o erro de arredondamento
	# longe da origem. Pontos colineares gerariam fiapos sobre a sarjeta.
	var k := 0
	while k < poly.size() and poly.size() >= 3:
		var prev := poly[k - 1]
		var next := poly[(k + 1) % poly.size()]
		if poly[k].distance_squared_to(Geometry2D.get_closest_point_to_segment(poly[k], prev, next)) < 0.000225:
			poly.remove_at(k)
			k = maxi(k - 1, 0)
		else:
			k += 1
	if poly.size() < 3:
		return
	var indices := Geometry2D.triangulate_polygon(poly)
	if indices.is_empty():
		return
	var inner_a := Vector2(ia.x - ox, ia.z - oz)
	var inner_b := Vector2(ib.x - ox, ib.z - oz)
	var edge_a := Vector2(oa.x - ia.x, oa.z - ia.z).normalized()
	var edge_b := Vector2(ob.x - ib.x, ob.z - ib.z).normalized()
	var base := roads.size()
	for local: Vector2 in poly:
		var p := local + Vector2(ox, oz)
		var top := 0.22
		if alley:
			var dist := local.distance_to(Geometry2D.get_closest_point_to_segment(local, inner_a, inner_b))
			top = 0.05 + 0.05 * clampf(dist / ALLEY_WALK, 0.0, 1.0)
		roads.vert(Vector3(p.x, _ground(p.x, p.y) + top, p.y), Vector3.UP, Color.WHITE, p, Vector2(20, 0))
	var emitted := false
	for j in range(0, indices.size(), 3):
		var u := indices[j]
		var v := indices[j + 1]
		var w := indices[j + 2]
		var ab := poly[v] - poly[u]
		var ac := poly[w] - poly[u]
		var altitude := ab.cross(ac) / maxf(0.001, maxf(ab.length(), maxf(ac.length(), poly[w].distance_to(poly[v]))))
		if altitude > 0.016:
			roads.tri(base + u, base + v, base + w)
			emitted = true
	if alley or not emitted:
		return
	var sign_side := -1.0 if Geometry2D.is_polygon_clockwise(poly) else 1.0
	for j in poly.size():
		var next := (j + 1) % poly.size()
		var mid := (poly[j] + poly[next]) * 0.5
		# As arestas transversais compartilhadas com o pedaço seguinte
		# continuam no mesmo plano. Só as bordas expostas precisam de guia.
		if absf(edge_a.cross(mid - inner_a)) < 0.005 or absf(edge_b.cross(mid - inner_b)) < 0.005:
			continue
		var a := roads.v[base + j]
		var b := roads.v[base + next]
		var nout := Vector3(b.z - a.z, 0, a.x - b.x).normalized() * sign_side
		_walk_curb(a, b, nout, 0.0)


func _walk_curb(a: Vector3, b: Vector3, normal: Vector3, arc: float) -> void:
	var length := a.distance_to(b)
	if length < 0.005:
		return
	roads.quad(a + Vector3.DOWN * 0.4, b + Vector3.DOWN * 0.4, b, a, normal, Color.WHITE,
		Vector2(arc, 0), Vector2(arc + length, 0), Vector2(arc + length, 0.4), Vector2(arc, 0.4), Vector2(21, 0))


func _clip_face(a: int, b: int, c: int, d: int, margins: Vector4) -> void:
	## Recorta o polígono no zero da distância assinada. Os vértices novos recebem
	## a altura e as coordenadas de textura da própria aresta, inclusive nas rampas.
	var corners := [a, b, c, d]
	# Se a linha já passa por um canto, reutilize o canto. Evita triângulos
	# de poucos milímetros que cintilam sobre a aresta do meio-fio.
	for i in 4:
		if absf(margins[i]) < 0.025:
			margins[i] = 0.0
	var clipped := PackedInt32Array()
	for i in 4:
		var j := (i + 1) % 4
		var u: int = corners[i]
		var v: int = corners[j]
		if margins[i] >= 0.0:
			clipped.append(u)
		if margins[i] * margins[j] < 0.0:
			var t := margins[i] / (margins[i] - margins[j])
			clipped.append(roads.vert(roads.v[u].lerp(roads.v[v], t), roads.n[u], Color.WHITE,
				roads.uv[u].lerp(roads.uv[v], t), roads.uv2[u].lerp(roads.uv2[v], t)))
	for i in range(2, clipped.size()):
		var u := clipped[0]
		var v := clipped[i - 1]
		var w := clipped[i]
		var facing := (roads.v[v] - roads.v[u]).cross(roads.v[w] - roads.v[u]).dot(roads.n[u])
		if facing > 1e-6:
			roads.tri(u, w, v)
		elif facing < -1e-6:
			roads.tri(u, v, w)


func _alley_gap(p: Vector3) -> float:
	## Folga até o asfalto. A margem de 4 cm cobre arredondamentos nas curvas.
	var point := Vector2(p.x, p.z)
	var key := Vector2i(floori(p.x / ROAD_BUCKET), floori(p.z / ROAD_BUCKET))
	var gap := 4.0
	for it: Array in _road_grid.get(key, []):
		var cls := int(it[7])
		if cls == WorldData.VIELA or cls == WorldData.PASSARELA or cls == WorldData.FERROVIA:
			continue
		var a: Vector2 = it[1]
		var ab: Vector2 = it[2] - a
		var length := ab.length_squared()
		if length < 0.0001:
			continue
		var t := (point - a).dot(ab) / length
		if t < -0.001 or t > 1.001:
			continue
		if (bool(it[6]) or cls in WorldData.PROFILED) and absf(lerpf(float(it[4]), float(it[5]), t) - p.y) > 0.6:
			continue
		gap = minf(gap, point.distance_to(a + ab * t) - float(it[3]) + 0.04)
	return gap


func _build_road_grid(list: Array) -> void:
	## Grade de baldes com os trechos das vias em volta, para saber rápido se um ponto cai no
	## leito de outra via (a calçada e a mobília perguntam isso milhares de vezes por célula).
	_road_grid.clear()
	for rd: Dictionary in list:
		var rp: PackedVector3Array = rd["pts"]
		var rf: PackedByteArray = rd["flags"]
		var hw := float(rd["hw"])
		var id := int(rd["id"])
		var cls := int(rd["cls"])
		# Uma única ancoragem por via e célula. A grade tem que consultar o mesmo
		# tabuleiro da malha e da colisão, inclusive na cabeceira da ponte.
		if cls not in WorldData.PROFILED:
			for flag in rf:
				if flag & WorldData.V_BRIDGE:
					rp = data.anchor_bridges(rp, rf)
					rd["pts"] = rp
					break
		var r := hw + (7.5 if cls <= WorldData.AVENIDA else 3.0)
		for k in rp.size() - 1:
			if rf[k] & rf[k + 1] & WorldData.V_TUNNEL:
				continue
			var a := rp[k]
			var b := rp[k + 1]
			var deck := ((rf[k] | rf[k + 1]) & WorldData.V_BRIDGE) != 0
			var item := [id, Vector2(a.x, a.z), Vector2(b.x, b.z), hw, a.y, b.y, deck, cls, k]
			var gx0 := int(floor((minf(a.x, b.x) - r) / ROAD_BUCKET))
			var gx1 := int(floor((maxf(a.x, b.x) + r) / ROAD_BUCKET))
			var gz0 := int(floor((minf(a.z, b.z) - r) / ROAD_BUCKET))
			var gz1 := int(floor((maxf(a.z, b.z) + r) / ROAD_BUCKET))
			if (gx1 - gx0 + 1) * (gz1 - gz0 + 1) > 4000:
				continue
			for gz in range(gz0, gz1 + 1):
				for gx in range(gx0, gx1 + 1):
					var key := Vector2i(gx, gz)
					if not _road_grid.has(key):
						_road_grid[key] = []
					(_road_grid[key] as Array).append(item)


func _other_road_near(a: Vector3, b: Vector3, own: int, r: float, sidewalk := false) -> bool:
	## Alguma outra via (que não `own`) passa a menos de `r` (mais a meia largura dela) do trecho a-b?
	var clearance := r
	if sidewalk:
		r += 3.5
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var gx0 := int(floor((minf(a.x, b.x) - r) / ROAD_BUCKET))
	var gx1 := int(floor((maxf(a.x, b.x) + r) / ROAD_BUCKET))
	var gz0 := int(floor((minf(a.z, b.z) - r) / ROAD_BUCKET))
	var gz1 := int(floor((maxf(a.z, b.z) + r) / ROAD_BUCKET))
	for gz in range(gz0, gz1 + 1):
		for gx in range(gx0, gx1 + 1):
			var key := Vector2i(gx, gz)
			if not _road_grid.has(key):
				continue
			for it: Array in _road_grid[key]:
				if int(it[0]) == own:
					continue
				var lim := float(it[3]) + clearance
				if sidewalk:
					lim += float(WorldData.SIDEWALK[int(it[7])])
				var c2: Vector2 = it[1]
				var d2: Vector2 = it[2]
				if minf(c2.x, d2.x) > maxf(a2.x, b2.x) + lim + 0.01 or maxf(c2.x, d2.x) < minf(a2.x, b2.x) - lim - 0.01:
					continue
				if minf(c2.y, d2.y) > maxf(a2.y, b2.y) + lim + 0.01 or maxf(c2.y, d2.y) < minf(a2.y, b2.y) - lim - 0.01:
					continue
				# distância entre os dois segmentos (pelas pontas de um no outro)
				var dd := minf(minf(a2.distance_to(Geometry2D.get_closest_point_to_segment(a2, c2, d2)),
						b2.distance_to(Geometry2D.get_closest_point_to_segment(b2, c2, d2))),
						minf(c2.distance_to(Geometry2D.get_closest_point_to_segment(c2, a2, b2)),
						d2.distance_to(Geometry2D.get_closest_point_to_segment(d2, a2, b2))))
				if dd <= lim or Geometry2D.segment_intersects_segment(a2, b2, c2, d2) != null:
					return true
	return false


func _crossing_at(p2: Vector2, own: int, dir2: Vector2, y: float, bridge := false) -> bool:
	## Outra via cruza ou entra neste ponto do leito? A continuação da mesma rua (outro trecho,
	## quase paralelo) não conta, senão a pintura sumiria em toda emenda de trecho.
	var key := Vector2i(int(floor(p2.x / ROAD_BUCKET)), int(floor(p2.y / ROAD_BUCKET)))
	for it: Array in _road_grid.get(key, []):
		if int(it[0]) == own or (bridge and int(it[7]) > WorldData.AVENIDA):
			continue
		var a: Vector2 = it[1]
		var b: Vector2 = it[2]
		var ab := b - a
		var l2 := ab.length_squared()
		if l2 < 1e-4:
			continue
		if absf(ab.dot(dir2)) > 0.94 * sqrt(l2):
			continue
		var lim := float(it[3]) + (0.85 if bridge else 0.3)
		var q := Geometry2D.get_closest_point_to_segment(p2, a, b)
		if q.distance_squared_to(p2) >= lim * lim:
			continue
		var t := clampf((q - a).dot(ab) / l2, 0.0, 1.0)
		if absf(lerpf(float(it[4]), float(it[5]), t) - y) > (0.8 if bridge else 2.5):
			continue
		return true
	return false


func _road_hw_at(p2: Vector2, own: int, margin: float, y := NAN) -> float:
	## Meia largura da via (que não seja `own`) em cujo leito (+ margin) o ponto cai, ou -1.
	## Com `y`, tabuleiro de ponte e viaduto que passam bem acima ou abaixo não contam.
	var best := -1.0
	var key := Vector2i(int(floor(p2.x / ROAD_BUCKET)), int(floor(p2.y / ROAD_BUCKET)))
	for it: Array in _road_grid.get(key, []):
		if int(it[0]) == own:
			continue
		var lim := float(it[3]) + margin
		var a: Vector2 = it[1]
		var b: Vector2 = it[2]
		var q := Geometry2D.get_closest_point_to_segment(p2, a, b)
		if q.distance_squared_to(p2) >= lim * lim:
			continue
		if not is_nan(y) and bool(it[6]):
			var ab := (b - a).length_squared()
			var t := clampf((q - a).dot(b - a) / ab, 0.0, 1.0) if ab > 1e-4 else 0.0
			if absf(lerpf(float(it[4]), float(it[5]), t) - y) > 2.5:
				continue
		best = maxf(best, float(it[3]))
	return best


func _street_ends(own: int, pts: PackedVector3Array, fl: PackedByteArray, normals: Array, hw: float, sw: float, cls := WorldData.RUA) -> void:
	## Ponta que não encontrou outra rua vira balão de retorno (asfalto mais largo que a rua, com
	## meio-fio e calçada em volta; na avenida, ilha no meio). Se o balão bater em prédio, fecha
	## em meia-lua do tamanho da rua, como antes.
	for end_i in [0, pts.size() - 1]:
		if (fl[end_i] & (WorldData.V_JUNCTION | WorldData.V_BRIDGE | WorldData.V_TUNNEL | WorldData.V_LINK | WorldData.V_SEAM)) != 0:
			continue
		if not _owns(pts[end_i]):
			continue
		var out_n: Vector3 = normals[end_i]
		var tangent := Vector3(out_n.z, 0, -out_n.x)
		if end_i == 0:
			tangent = -tangent
		var point := pts[end_i]
		if _road_hw_at(Vector2(point.x, point.z), own, 0.15, point.y) >= 0.0:
			continue
		if not _turnaround(own, point, tangent, hw, sw, cls):
			_bulb(own, point, tangent, hw, sw, cls)


func _turnaround(own: int, end: Vector3, out_dir: Vector3, hw: float, sw: float, cls: int) -> bool:
	var big := cls == WorldData.AVENIDA
	var R := hw + (2.5 if big else 2.0)
	var d0 := sqrt(R * R - hw * hw)
	var c := end + out_dir * d0
	var c2 := Vector2(c.x, c.z)
	if _other_road_near(c, c, own, R + sw):
		return false
	# não entra em prédio (nem a calçada em volta)
	for br: Array in _bld_rects:
		var bc := Vector2(float(br[0]), float(br[1]))
		var half: Vector2 = br[2]
		if bc.distance_to(c2) > R + sw + half.length():
			continue
		var bb: Basis = br[3]
		var lx := bb.x
		var lz := bb.z
		var dlt := Vector3(c.x - bc.x, 0.0, c.z - bc.y)
		var px := clampf(dlt.dot(lx), -half.x, half.x)
		var pz := clampf(dlt.dot(lz), -half.y, half.y)
		if Vector2(dlt.dot(lx) - px, dlt.dot(lz) - pz).length() < R + sw * 0.5:
			return false
	var side := Vector3(-out_dir.z, 0, out_dir.x)
	# arco maior: do ponto onde a borda da rua encosta no círculo, pela frente, até o outro lado
	# ângulo medido de `side` para `out_dir`: sobe de a_l, passa pela frente (PI/2) e chega em a_r
	var a_l := atan2(-d0, hw)
	var a_r := atan2(-d0, -hw) + TAU
	var steps := 14 if big else 11
	var yc := _ground(c.x, c.z)
	var ci := roads.vert(Vector3(c.x, yc + 0.06, c.z), Vector3.UP, Color.WHITE, Vector2(0, 0), Vector2(cls, 1.0))
	var ring_in: Array[Vector3] = []
	var ring_out: Array[Vector3] = []
	for k in steps + 1:
		var ang := lerpf(a_l, a_r, float(k) / steps)
		var dir := side * cos(ang) + out_dir * sin(ang)
		var pi_ := c + dir * R
		var po := c + dir * (R + sw)
		# A ponta da borda externa deve bater na calçada reta sem dobrar para trás.
		if k == 0 or k == steps:
			po = end + side * (hw + sw) * (1.0 if k == 0 else -1.0)
		pi_.y = _ground(pi_.x, pi_.z)
		po.y = _ground(po.x, po.z)
		ring_in.append(pi_)
		ring_out.append(po)
	# asfalto: leque do centro até o arco, e o triângulo que fecha na boca da rua
	var first := roads.size()
	for k in steps + 1:
		var q: Vector3 = ring_in[k]
		roads.vert(Vector3(q.x, q.y + 0.06, q.z), Vector3.UP, Color.WHITE, Vector2((q - end).dot(side), (q - end).dot(out_dir)), Vector2(cls, 1.0))
	for k in steps:
		var e0: Vector3 = ring_in[k] - c
		var e1: Vector3 = ring_in[k + 1] - c
		# de frente para cima (mesma regra do quad do GeoBuf)
		if e0.cross(e1).y > 0.0:
			roads.tri(ci, first + k + 1, first + k)
		else:
			roads.tri(ci, first + k, first + k + 1)
	# Sem fechar o leque, sobra um buraco triangular na entrada do retorno.
	roads.tri(ci, first, first + steps)
	# meio-fio (face de pé) e calçada em anel
	for k in steps:
		var a: Vector3 = ring_in[k]
		var b: Vector3 = ring_in[k + 1]
		var oa: Vector3 = ring_out[k]
		var ob: Vector3 = ring_out[k + 1]
		var nrm := ((a + b) * 0.5 - c)
		nrm.y = 0.0
		nrm = -nrm.normalized()
		roads.quad(Vector3(a.x, a.y + 0.06, a.z), Vector3(b.x, b.y + 0.06, b.z), Vector3(b.x, b.y + 0.17, b.z), Vector3(a.x, a.y + 0.17, a.z), nrm, Color.WHITE,
			Vector2(0, 0), Vector2(0, 1), Vector2(0.11, 1), Vector2(0.11, 0), Vector2(21, 0))
		var arc := R * absf(a_r - a_l) / steps
		roads.quad(Vector3(a.x, a.y + 0.17, a.z), Vector3(b.x, b.y + 0.17, b.z), Vector3(ob.x, ob.y + 0.17, ob.z), Vector3(oa.x, oa.y + 0.17, oa.z), Vector3.UP, Color.WHITE,
			Vector2(hw, arc * k), Vector2(hw, arc * (k + 1)), Vector2(hw + sw, arc * (k + 1)), Vector2(hw + sw, arc * k), Vector2(20, 0))
	# ilha no meio do balão da avenida: canteiro de calçada com meio-fio
	if big:
		var ri := R - 6.5
		var isteps := 10
		var prev := c + side * ri
		for k in isteps:
			var ang := TAU * float(k + 1) / isteps
			var nx := c + (side * cos(ang) + out_dir * sin(ang)) * ri
			var ya := _ground(prev.x, prev.z)
			var yb := _ground(nx.x, nx.z)
			roads.quad(Vector3(c.x, yc + 0.18, c.z), Vector3(prev.x, ya + 0.18, prev.z), Vector3(nx.x, yb + 0.18, nx.z), Vector3(c.x, yc + 0.18, c.z), Vector3.UP, Color.WHITE,
				Vector2(0, 0), Vector2(ri, 0), Vector2(ri, 1), Vector2(0, 0), Vector2(21, 0))
			var on := ((prev + nx) * 0.5 - c)
			on.y = 0.0
			roads.quad(Vector3(prev.x, ya + 0.06, prev.z), Vector3(nx.x, yb + 0.06, nx.z), Vector3(nx.x, yb + 0.18, nx.z), Vector3(prev.x, ya + 0.18, prev.z), on.normalized(), Color.WHITE,
				Vector2(0, 0), Vector2(0, 1), Vector2(0.12, 1), Vector2(0.12, 0), Vector2(21, 0))
			prev = nx
	return true


func _bulb(own: int, end: Vector3, out_dir: Vector3, hw: float, sw: float, cls: int) -> void:
	var side := Vector3(-out_dir.z, 0, out_dir.x)
	var steps := 10
	var center_y := _ground(end.x, end.z) + 0.05
	var prev_i := end + side * hw
	var prev_o := end + side * (hw + sw)
	for k in steps:
		var ang := PI * float(k + 1) / steps
		var dir := side * cos(ang) + out_dir * sin(ang)
		var inn := end + dir * hw
		var outp := end + dir * (hw + sw)
		var yi := _ground(prev_i.x, prev_i.z)
		var yj := _ground(inn.x, inn.z)
		var center := roads.vert(Vector3(end.x, center_y, end.z), Vector3.UP, Color.WHITE, Vector2.ZERO, Vector2(cls, 1))
		for pt: Vector3 in [inn, prev_i]:
			var rel := pt - end
			roads.vert(Vector3(pt.x, _ground(pt.x, pt.z) + 0.05, pt.z), Vector3.UP, Color.WHITE,
				Vector2(rel.dot(side), rel.dot(out_dir)), Vector2(cls, 1))
		roads.tri(center, center + 1, center + 2)
		var mid := (prev_i + prev_o + inn + outp) * 0.25
		if _road_hw_at(Vector2(mid.x, mid.z), own, sw * 0.55, mid.y) >= 0.0:
			prev_i = inn
			prev_o = outp
			continue
		var yo0 := _ground(prev_o.x, prev_o.z)
		var yo1 := _ground(outp.x, outp.z)
		var curb := (end - mid).normalized()
		roads.quad(Vector3(prev_i.x, yi + 0.05, prev_i.z), Vector3(inn.x, yj + 0.05, inn.z), Vector3(inn.x, yj + 0.22, inn.z), Vector3(prev_i.x, yi + 0.22, prev_i.z), curb, Color.WHITE,
			Vector2(0, 0), Vector2(0, 1), Vector2(0.17, 1), Vector2(0.17, 0), Vector2(21, 0))
		roads.quad(Vector3(prev_i.x, yi + 0.22, prev_i.z), Vector3(inn.x, yj + 0.22, inn.z), Vector3(outp.x, yo1 + 0.22, outp.z), Vector3(prev_o.x, yo0 + 0.22, prev_o.z), Vector3.UP, Color.WHITE,
			Vector2(hw, 0), Vector2(hw, 1), Vector2(hw + sw, 1), Vector2(hw + sw, 0), Vector2(20, 0))
		prev_i = inn
		prev_o = outp


func _crosswalks(own: int, pts: PackedVector3Array, fl: PackedByteArray, arcs: PackedFloat32Array, hw: float, profiled: bool) -> void:
	## Faixa de pedestre de cada lado do cruzamento, logo depois do asfalto da via de cruzamento
	## (antes ela ficava a 0,7 m do eixo da outra via, no meio do cruzamento). A pintura
	## (listras) fica no shader, classe 22.
	var total := arcs[arcs.size() - 1]
	for jc in _junction_centers(fl, arcs):
		var jp := _at_arc(pts, arcs, jc)
		var other := _road_hw_at(Vector2(jp.x, jp.z), own, 1.5, jp.y)
		if other < 0.0:
			continue
		for dir: float in [-1.0, 1.0]:
			var s0 := jc + dir * (other + 0.9)
			var s1 := jc + dir * (other + 4.1)
			if minf(s0, s1) < 0.5 or maxf(s0, s1) > total - 0.5:
				continue
			var a := _at_arc(pts, arcs, minf(s0, s1))
			var b := _at_arc(pts, arcs, maxf(s0, s1))
			var mid := (a + b) * 0.5
			if not _owns(mid):
				continue
			if _road_hw_at(Vector2(mid.x, mid.z), own, 0.0, mid.y) >= 0.0:
				continue
			if _arc_flags(pts, fl, arcs, (s0 + s1) * 0.5) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL):
				continue
			var d := Vector2(b.x - a.x, b.z - a.z)
			if d.length_squared() < 0.01:
				continue
			d = d.normalized()
			var nn := Vector3(-d.y, 0, d.x)
			# Mesmas colunas do asfalto, inclusive no meio da faixa. Uma altura
			# única nas duas bordas fazia a pintura desaparecer em ruas inclinadas.
			var w := hw - 0.15
			var base := roads.size()
			for x: float in [-w, -hw * 0.5, 0.0, hw * 0.5, w]:
				for endpoint: Vector3 in [a, b]:
					var p := endpoint + nn * x
					p.y = (endpoint.y - absf(x / hw) * 0.06 if profiled else _ground(p.x, p.z)) + 0.075
					roads.vert(p, Vector3.UP, Color.WHITE, Vector2(x, 0.0 if endpoint == a else 3.2), Vector2(22, 0))
			for j in 4:
				var ix := base + 2 * j
				roads.idx.append_array([ix, ix + 1, ix + 2, ix + 2, ix + 1, ix + 3])


static func _at_arc(pts: PackedVector3Array, arcs: PackedFloat32Array, s: float) -> Vector3:
	for i in pts.size() - 1:
		if s <= arcs[i + 1] or i == pts.size() - 2:
			var L := arcs[i + 1] - arcs[i]
			return pts[i].lerp(pts[i + 1], clampf((s - arcs[i]) / L, 0.0, 1.0) if L > 1e-4 else 0.0)
	return pts[0]


static func _arc_flags(pts: PackedVector3Array, fl: PackedByteArray, arcs: PackedFloat32Array, s: float) -> int:
	for i in pts.size() - 1:
		if s <= arcs[i + 1] or i == pts.size() - 2:
			return fl[i] | fl[i + 1]
	return 0


func _alley(own: int, pts: PackedVector3Array, fl: PackedByteArray, normals: Array, hw: float, mine := true) -> void:
	## Viela de favela: uma faixa de cimento estreita, poste torto e fio de gambiarra.
	var wood := Color("#6a5344")
	var wire := Color("#2a2c30")
	var arc := 0.0
	var next := rng.randf_range(6.0, 14.0)
	var prev := Vector3.ZERO
	var has_prev := false
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seg := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var blocked := ((fl[i] | fl[i + 1]) & (WorldData.V_JUNCTION | WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0
		while next < arc + seg:
			var t := (next - arc) / maxf(seg, 0.01)
			if not blocked and mine:
				var nn: Vector3 = normals[i]
				var side := 1.0 if int(next) % 2 == 0 else -1.0
				var lp := p0.lerp(p1, t) + nn * side * (hw + 0.35)
				if not _owns(lp) or _road_hw_at(Vector2(lp.x, lp.z), own, 0.5, lp.y) >= 0.0:
					next += rng.randf_range(14.0, 20.0)
					continue
				lp.y = _ground(lp.x, lp.z)
				var lean := nn * side * 0.12
				structs.cyl(lp + Vector3(0, -0.15, 0), 0.07, 5.2, 6, wood, Vector2(S_PLAIN, 30.0), false)
				structs.cyl(lp + lean + Vector3(0, 4.6, 0), 0.04, 0.7, 5, wood, Vector2(S_PLAIN, 30.0), false)
				var top := lp + Vector3(0, 5.0, 0)
				if has_prev and prev.distance_to(top) < 22.0:
					# o emaranhado: rede, telefone e os fios puxados por cada um, cada qual com a sua barriga
					var along := (top - prev).normalized()
					var acr := Vector3(-along.z, 0, along.x)
					for k in rng.randi_range(3, 5):
						var o := acr * rng.randf_range(-0.25, 0.25) + Vector3(0, rng.randf_range(-0.45, 0.1), 0)
						_wire_seg(prev + o, top + o, wire, rng.randf_range(0.25, 0.9), 0.018)
				# gatos: fios do poste até as casas em volta
				var tp2 := Vector2(top.x, top.z)
				var tied := 0
				for dp in _doors:
					if tied >= 3:
						break
					var dd2 := dp.distance_squared_to(tp2)
					if dd2 < 2.0 or dd2 > 110.0:
						continue
					var hook := Vector3(dp.x, _ground(dp.x, dp.y) + rng.randf_range(2.4, 2.9), dp.y)
					_wire_seg(top + Vector3(0, -0.3, 0), hook, wire, rng.randf_range(0.2, 0.6), 0.014)
					tied += 1
				if int(next) % 3 == 0:
					lights.append(top)
					glows.append(Vector3(lp.x, lp.y, lp.z))
				trunks.append([lp, 0.12, 4.2])
				prev = top
				has_prev = true
			next += rng.randf_range(14.0, 20.0)
		arc += seg


func _sidewalk_life(pts: PackedVector3Array, fl: PackedByteArray, normals: Array, hw: float, sw: float) -> void:
	## Banco, lixeira e placa na calçada, alternando o lado, fora do leito e da esquina.
	var arc := 0.0
	var next := rng.randf_range(10.0, 28.0)
	var side := -1.0
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seg := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var junction := ((fl[i] | fl[i + 1]) & (WorldData.V_JUNCTION | WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0
		while next < arc + seg:
			if not junction:
				var t := (next - arc) / maxf(seg, 0.01)
				var nn: Vector3 = normals[i]
				var p := p0.lerp(p1, t) + nn * side * (hw + sw * 0.58)
				if not _occ_free(p.x, p.z) or _on_other_road(Vector2(p.x, p.z), -1, 1.45) or _near_entrance(Vector2(p.x, p.z)):
					next += rng.randf_range(8.0, 14.0)
					continue
				var y := _ground(p.x, p.z)
				var along := Vector3(-nn.z, 0, nn.x)
				var basis := Basis(Vector3.UP, atan2(along.x, along.z))
				var pick := int(next) % 3
				if pick == 0:
					_bench(Vector3(p.x, y, p.z), basis)
				elif pick == 1:
					_bin(Vector3(p.x, y, p.z))
				else:
					_sign(Vector3(p.x, y, p.z), basis, side)
				side = -side
			next += rng.randf_range(32.0, 48.0)
		arc += seg


func _bench(p: Vector3, basis: Basis) -> void:
	# comprimento ao longo da rua (Z local), encosto para a calçada (-X local)
	_prop("banco_praca", Transform3D(basis * Basis(Vector3.UP, PI * 0.5), p + basis.z * 0.67))


func _bin(p: Vector3) -> void:
	_prop("lixeira", Transform3D(Basis(Vector3.UP, fposmod(p.x + p.z, TAU)), p))


func _sign(p: Vector3, basis: Basis, side: float) -> void:
	const PLATES := ["placa_proibido_estacionar", "placa_velocidade_40", "placa_proibido_estacionar", "placa_lombada"]
	var turn := Basis(Vector3.UP, 0.0 if side > 0.0 else PI)
	_prop(PLATES[posmod(int(p.x + p.z), PLATES.size())], Transform3D(basis * turn, p))


func _portal(out_p: Vector3, in_p: Vector3, hw: float) -> void:
	## Boca de túnel: pórtico de concreto virado para fora e o fundo escuro.
	var dir := Vector3(in_p.x - out_p.x, 0, in_p.z - out_p.z).normalized()
	var at := out_p + dir * 2.0
	var basis := Basis(Vector3.UP, atan2(dir.x, dir.z))
	var w := hw * 2.0 + 3.0
	var hh := 7.5 if hw > 4.0 else 6.0
	var conc := Color("#a8a49b")
	var xf := Transform3D(basis, Vector3(at.x, at.y, at.z))
	# paredes laterais, verga e muro de testa até o morro
	facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5, hh * 0.5, 0)), Vector3(1.5, hh, 3.0), conc, S_PLAIN, S_LAJE, 30.0, at.y)
	facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(w * 0.5, hh * 0.5, 0)), Vector3(1.5, hh, 3.0), conc, S_PLAIN, S_LAJE, 30.0, at.y)
	facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, hh + 1.5, 0)), Vector3(w + 6.0, 3.0, 3.0), conc, S_PLAIN, S_LAJE, 30.0, at.y)
	facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, hh + 6.0, 1.5)), Vector3(w + 14.0, 9.0, 1.0), conc.darkened(0.08), S_STONE, S_LAJE, 30.0, at.y)
	# fundo escuro (a boca)
	structs.quad(xf * Vector3(-w * 0.5, 0, 6.0), xf * Vector3(w * 0.5, 0, 6.0), xf * Vector3(w * 0.5, hh, 6.0), xf * Vector3(-w * 0.5, hh, 6.0),
		-(basis * Vector3.BACK), Color("#0b0b0c"), Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
	# sem caixa de colisão no fundo: o túnel é de passar (chão, paredes e teto em _road)


func _street_furniture(rd: Dictionary, pts: PackedVector3Array, fl: PackedByteArray, normals: Array, hw: float, sw: float, mine: bool) -> void:
	_street_poles(pts, fl, normals, hw, int(rd["id"]))
	var every_tree: float = veg.street.get("arvore_cada", 17.0)
	var arc := 0.0
	var spacing := RandomNumberGenerator.new()
	spacing.seed = hash(Vector2i(int(rd["id"]), 103))
	var next_tree := spacing.randf_range(2.0, every_tree)
	var di := data.district_info(pts[0].x, pts[0].z)
	var orla := String(di.get("estilo", "")) == "orla_alta"
	for i in pts.size() - 1:
		var p0 := pts[i]
		var p1 := pts[i + 1]
		var seg := Vector2(p1.x - p0.x, p1.z - p0.z).length()
		var junction := ((fl[i] | fl[i + 1]) & 3) != 0
		while next_tree < arc + seg:
			var t := (next_tree - arc) / maxf(seg, 0.01)
			var p := p0.lerp(p1, t)
			var seg_d := Vector2(p1.x - p0.x, p1.z - p0.z)
			var nn := Vector3(-seg_d.y, 0, seg_d.x).normalized() if seg_d.length_squared() > 1.0 else (normals[i] as Vector3)
			for s: float in [-1.0, 1.0]:
				var tp := p + nn * s * (hw + sw - 0.8)
				if not _owns(tp) or Vector2(tp.x - p.x, tp.z - p.z).length() < hw + 0.9:
					continue
				if junction or rng.randf() < 0.25:
					continue
				# nem no leito de outra via (ou da outra mão desta, na ligação em curva)
				if _road_hw_at(Vector2(tp.x, tp.z), -1, 0.8, tp.y) >= 0.0 or _near_entrance(Vector2(tp.x, tp.z)):
					continue
				var b := data.biome_at(tp.x, tp.z)
				if b != WorldData.URBANO and b != WorldData.PARQUE:
					continue
				var sp := "coqueiro" if orla and rng.randf() < 0.7 else "arvore_rua"
				_plant(sp, Vector3(tp.x, _ground(tp.x, tp.z) + 0.15, tp.z), rng.randf_range(0.8, 1.15))
			next_tree += every_tree * spacing.randf_range(0.8, 1.25)
		arc += seg
	if mine:
		_street_kit(rd, pts, fl, hw, sw)
		_sidewalk_life(pts, fl, normals, hw, sw)


# ------------------------------------------------------------------ mobília da rua (data/rua.json "mapa_gerado")

func _prop(obj: String, xf: Transform3D, vi := 0) -> bool:
	## Objeto do catálogo (data/objects) parado na rua ou na praça: desenhado em lote junto com os
	## postes, com caixa de colisão do tamanho dele ("tam" = largura, fundo, altura), salvo o que
	## não bloqueia a passagem. Marca o chão para nada nascer em cima.
	var def: Dictionary = DB.objects.get(obj, {})
	if def.is_empty():
		return false
	var tam: Array = def.get("tam", [1.0, 1.0, 1.0])
	var sz := Vector3(float(tam[0]), float(tam[2]), float(tam[1]))
	var axis := xf.basis.x * (sz.x * 0.5)
	if _other_road_near(xf.origin - axis, xf.origin + axis, -1, sz.z * 0.5 + 0.12):
		return false
	var nv := ObjectBuilder.variant_count(def)
	var key := obj if vi % nv == 0 else "%s#%d" % [obj, vi % nv]
	if not poles.has(key):
		poles[key] = []
	(poles[key] as Array).append(xf)
	if def.get("bloqueia", true):
		boxes.append([xf * Transform3D(Basis.IDENTITY, Vector3(0, sz.y * 0.5, 0)), sz])
	var fwd := xf.basis.z
	_occ_rect(xf.origin.x, xf.origin.z, sz.x + 1.0, sz.z + 1.0, atan2(fwd.x, fwd.z))
	return true


func _kit_spot(pts: PackedVector3Array, fl: PackedByteArray, arcs: PackedFloat32Array, junc: PackedFloat32Array, t: float, side: float, off: float, corner: float, clear: float, own := -1) -> Dictionary:
	## Ponto da calçada a `t` metros do começo da via, a `off` metros do eixo, do lado `side`.
	## Vazio se cai perto de esquina (`junc` = meio de cada cruzamento), em ponte, túnel, curva
	## fechada, porta, prédio, poste, árvore, fora da célula ou fora da cidade.
	var np := pts.size()
	if t < 0.0 or t > arcs[np - 1]:
		return {}
	for j in junc:
		if absf(j - t) < corner:
			return {}
	var i := 0
	while i < np - 2 and arcs[i + 1] < t:
		i += 1
	for k in range(maxi(i - 1, 0), mini(i + 2, np - 1) + 1):
		if fl[k] & (WorldData.V_BRIDGE | WorldData.V_TUNNEL):
			return {}
	var seg := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z)
	if seg.length_squared() < 1.0:
		return {}
	for k in [i - 1, i + 1]:
		if k >= 0 and k + 1 < np:
			var s2 := Vector2(pts[k + 1].x - pts[k].x, pts[k + 1].z - pts[k].z)
			if s2.length_squared() > 1.0 and seg.normalized().dot(s2.normalized()) < 0.94:
				return {}
	var d := Vector3(seg.x, 0, seg.y).normalized()
	var nn := Vector3(-d.z, 0, d.x)
	var f := (t - arcs[i]) / maxf(arcs[i + 1] - arcs[i], 0.01)
	var center := pts[i].lerp(pts[i + 1], f)
	var p := center + nn * side * off
	# só dentro da célula: fora dela a ocupação (prédio, poste, árvore) é de outra célula
	if not _in_cell(p, 1.5):
		return {}
	if data.biome_at(p.x, p.z) != WorldData.URBANO or data.flags_at(p.x, p.z) & WorldData.F_AGUA:
		return {}
	var y := _ground(p.x, p.z)
	if absf(y - center.y) > 0.9:
		return {}
	if _blocked(p, clear, own):
		return {}
	return {"p": Vector3(p.x, y, p.z), "d": d, "nn": nn * side}


func _near_entrance(point: Vector2) -> bool:
	# Reserva o caminho da soleira ao passeio, incluindo o desvio de
	# meia célula da porta nos prédios com largura par.
	for door in _doors:
		if door.distance_squared_to(point) < 3.6 * 3.6:
			return true
	return false


func _blocked(p: Vector3, clear: float, own := -1) -> bool:
	## Prédio, porta, poste, árvore ou outra mobília a menos de `clear` metros.
	var p2 := Vector2(p.x, p.z)
	if _inside_building(p, 0.4):
		return true
	for dp in _doors:
		if dp.distance_squared_to(p2) < 9.0:
			return true
	var c2 := clear * clear
	for tk: Array in trunks:
		var q: Vector3 = tk[0]
		if Vector2(q.x - p.x, q.z - p.z).length_squared() < c2:
			return true
	for key: String in poles:
		for xf: Transform3D in poles[key]:
			if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length_squared() < c2:
				return true
	for xf: Transform3D in lamps:
		if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length_squared() < c2:
			return true
	# leito de outra via (a do cruzamento ao lado, a que passa por trás do lote)
	return _on_other_road(p2, own, 0.4)


func _on_other_road(p2: Vector2, own: int, margin: float) -> bool:
	## Cai no leito (meia largura + `margin`) de alguma via em volta que não seja `own`? Túnel não conta.
	return _road_hw_at(p2, own, margin) >= 0.0


static func _junction_centers(fl: PackedByteArray, arcs: PackedFloat32Array) -> PackedFloat32Array:
	## O assador marca uns 3 pontos seguidos em volta de cada cruzamento: o meio deles é a esquina.
	var junc := PackedFloat32Array()
	var run_a := -1.0
	var np := fl.size()
	for i in np:
		if fl[i] & WorldData.V_JUNCTION:
			if run_a < 0.0:
				run_a = arcs[i]
		elif run_a >= 0.0:
			junc.append((run_a + arcs[i - 1]) * 0.5)
			run_a = -1.0
	if run_a >= 0.0:
		junc.append((run_a + arcs[np - 1]) * 0.5)
	return junc


func _street_kit(rd: Dictionary, pts: PackedVector3Array, fl: PackedByteArray, hw: float, sw: float) -> void:
	## Ponto de ônibus (e banca do lado), orelhão e placa de velocidade na calçada da cidade.
	var mg: Dictionary = DB.street.get("mapa_gerado", {})
	var np := pts.size()
	if mg.is_empty() or np < 2 or sw <= 0.0:
		return
	var cls := int(rd["cls"])
	var own := int(rd["id"])
	var arcs := PackedFloat32Array([0.0])
	for i in range(1, np):
		arcs.append(arcs[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length())
	var total := arcs[np - 1]
	var junc := _junction_centers(fl, arcs)
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(int(pts[0].x), int(pts[0].z), int(rd["id"])))
	# ponto de ônibus, com a banca de jornal ao lado em parte deles. A via do mapa é um trecho de
	# uns 150 m entre cruzamentos, então o "a cada" vira a chance de este trecho ter um ponto.
	var bus: Dictionary = mg.get("ponto_onibus", {})
	var cada_bus: Array = (bus.get("cada", {}) as Dictionary).get(str(cls), [])
	if cada_bus.size() == 2 and total > float(bus.get("esquina", 24.0)) * 2.0 + 10.0 and r.randf() < total * 2.0 / (float(cada_bus[0]) + float(cada_bus[1])):
		var corner := float(bus.get("esquina", 24.0))
		var side := 1.0 if r.randf() < 0.5 else -1.0
		for tries in 8:
			var t := r.randf_range(corner, total - corner)
			var sp := _kit_spot(pts, fl, arcs, junc, t, side, hw + sw - 0.85, corner, 2.3, own)
			if sp.is_empty():
				side = -side
				continue
			var face: Vector3 = -(sp["nn"] as Vector3)
			var rot := Basis(Vector3.UP, atan2(face.x, face.z))
			_prop(String(bus.get("objeto", "ponto_onibus")), Transform3D(rot, sp["p"]))
			if r.randf() < float(bus.get("banca_chance", 0.0)):
				for dt: float in [9.0, -9.0, 13.0, -13.0]:
					var bp := _kit_spot(pts, fl, arcs, junc, t + dt, side, hw + sw - 1.15, corner * 0.5, 2.4, own)
					if not bp.is_empty():
						_prop(String(bus.get("banca", "banca_jornal")), Transform3D(rot, bp["p"]))
						break
			break
	# orelhão na faixa de serviço, perto do meio-fio, com a concha virada para a calçada
	var orl: Dictionary = mg.get("orelhao", {})
	var cada_orl: Array = (orl.get("cada", {}) as Dictionary).get(str(cls), [])
	if cada_orl.size() == 2 and total > float(orl.get("esquina", 12.0)) * 2.0 + 6.0 and r.randf() < total * 2.0 / (float(cada_orl[0]) + float(cada_orl[1])):
		var corner := float(orl.get("esquina", 12.0))
		for tries in 6:
			var side := 1.0 if r.randf() < 0.5 else -1.0
			var sp := _kit_spot(pts, fl, arcs, junc, r.randf_range(corner, total - corner), side, hw + 0.75, corner, 1.2, own)
			if sp.is_empty():
				continue
			var to_lot: Vector3 = sp["nn"]
			_prop(String(orl.get("objeto", "orelhao")), Transform3D(Basis(Vector3.UP, atan2(to_lot.x, to_lot.z)), sp["p"]), r.randi())
			break
	# placa de velocidade logo depois de cada cruzamento, à direita de quem sai dele, de frente
	# para o motorista, quando o quarteirão é comprido o bastante para valer o aviso
	var speeds: Dictionary = mg.get("placa_velocidade", {})
	if speeds.has(str(cls)) and junc.size() > 0:
		var after := float(mg.get("placa_depois_esquina", 20.0))
		var min_run := float(mg.get("placa_trecho_min", 70.0))
		for k in junc.size():
			var j := junc[k]
			for dir: float in [1.0, -1.0]:
				var nxt := total if dir > 0.0 else 0.0
				var nk := k + int(dir)
				if nk >= 0 and nk < junc.size():
					nxt = junc[nk]
				if absf(nxt - j) < min_run:
					continue
				var sp := _kit_spot(pts, fl, arcs, PackedFloat32Array(), j + dir * after, dir, hw + 0.75, 0.0, 0.9, own)
				if sp.is_empty():
					continue
				var f: Vector3 = (sp["d"] as Vector3) * dir
				_prop(String(speeds[str(cls)]), Transform3D(Basis(Vector3.UP, atan2(-f.x, -f.z)), sp["p"]))


func _in_cell(p: Vector3, margin: float) -> bool:
	return p.x >= ox + margin and p.x <= ox + CELL - margin and p.z >= oz + margin and p.z <= oz + CELL - margin


static func _ints(a: Array) -> Array:
	var out: Array = []
	for v in a:
		out.append(int(v))
	return out


func _praca_kit(a: Dictionary, xf: Transform3D, hw: float, hd: float, seed_v: float) -> void:
	## Praça grande: parquinho no areião, academia ao ar livre, mesas de jogo com pergolado,
	## quiosque de lanches com bicicletário e coleta seletiva, e a placa na entrada. Cada canto
	## fica no triângulo entre o caminho do meio, a diagonal e a calçada de fora (sem banco ali).
	var pk: Dictionary = (DB.street.get("mapa_gerado", {}) as Dictionary).get("praca", {})
	if pk.is_empty() or hw * 2.0 < float(pk.get("largura_min", 42.0)) or hd * 2.0 < 30.0:
		return
	var r := RandomNumberGenerator.new()
	r.seed = int(a["id"]) * 7919 + 13
	var b := xf.basis
	# círculo que cabe no triângulo (0,0) (0,hd) (hw,hd), descontada a largura dos caminhos
	var rin := (hw + hd - sqrt(hw * hw + hd * hd)) * 0.5
	var room := rin - 1.3
	if room < 3.0:
		return
	var s := minf(3.4, room * 0.75)
	var grid: Array = [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]
	var quads: Array = [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]
	var roles: Array = ["parquinho", "academia", "mesas", "quiosque"]
	for k in range(roles.size() - 1, 0, -1):
		var j := r.randi() % (k + 1)
		var tmp = roles[k]
		roles[k] = roles[j]
		roles[j] = tmp
	for q in 4:
		var c := Vector3(quads[q].x * rin, 0, quads[q].y * (hd - rin))
		var role: String = roles[q]
		var cw := xf * c
		if not _occ_free(cw.x, cw.z) or not _in_cell(cw, 4.0):
			continue
		# clareira em volta do canto: a copa de uma árvore plantada depois não cobre o brinquedo
		_occ_rect(cw.x, cw.z, s + 9.0, s + 9.0, float(a["rot"]))
		match role:
			"parquinho", "academia":
				var items: Array = pk.get(role, [])
				if items.is_empty():
					continue
				if role == "parquinho":
					var sand := xf * Transform3D(Basis.IDENTITY, c)
					sand.origin.y = _ground(sand.origin.x, sand.origin.z) - 0.02
					structs.box(sand, Vector3(s + 2.6, 0.08, s + 2.6), Color(String(pk.get("areia", "#d9c49a"))), S_PLAIN, S_PLAIN, 30.0 + seed_v, sand.origin.y)
				for k in mini(items.size(), 4):
					_kit_prop(String(items[k]), xf, c + (grid[k] as Vector3) * s, b * Basis(Vector3.UP, PI * 0.5 * float(r.randi() % 4)), r.randi())
			"mesas":
				_kit_prop(String(pk.get("mesas", "")), xf, c + Vector3(-0.55 * s, 0, -0.5 * s), b, r.randi())
				_kit_prop(String(pk.get("mesas", "")), xf, c + Vector3(0.55 * s, 0, -0.5 * s), b, r.randi())
				_kit_prop(String(pk.get("pergolado", "")), xf, c + Vector3(0, 0, 0.55 * s), b, r.randi())
			"quiosque":
				# quiosque com o balcão virado para o caminho do meio
				if r.randf() < float(pk.get("quiosque_chance", 0.5)):
					_kit_prop(String(pk.get("quiosque", "")), xf, c + Vector3(0, 0, 0.35 * s), b * Basis(Vector3.UP, -PI * 0.5 * quads[q].x), r.randi())
				_kit_prop(String(pk.get("bicicletario", "")), xf, c + Vector3(-0.4 * s * quads[q].x, 0, -0.95 * s), b, r.randi())
				_kit_prop(String(pk.get("coleta", "")), xf, c + Vector3(0.62 * s * quads[q].x, 0, -0.95 * s), b, r.randi())
	# placa na entrada do caminho do meio, virada para quem chega
	_kit_prop(String(pk.get("placa", "")), xf, Vector3(2.0, 0, -hd + 1.9), b * Basis(Vector3.UP, PI), 0, true)


func _kit_prop(obj: String, xf: Transform3D, local: Vector3, basis: Basis, vi: int, check := false) -> void:
	if obj == "":
		return
	var p := xf * local
	if not _in_cell(p, 1.5) or (check and not _occ_free(p.x, p.z)):
		return
	_prop(obj, Transform3D(basis, Vector3(p.x, _ground(p.x, p.z), p.z)), vi)


func _street_poles(pts: PackedVector3Array, fl: PackedByteArray, normals: Array, hw: float, own := -1) -> void:
	## Postes de concreto com braço para a rua nos dois lados, alternados (um lado começa meio
	## vão depois do outro), a cada `poste_cada` metros de cada lado. Nunca no cruzamento (a
	## distância ao longo da via até o ponto de cruzamento tem de passar de `poste_esquina`),
	## nem em ponte, nem na frente da porta de um prédio. Um a cada tantos leva transformador,
	## outro a lixeira (como em Porto Aurora, data/rua.json "mobiliario").
	var every: float = veg.street.get("poste_cada", 30.0)
	var corner: float = veg.street.get("poste_esquina", 12.0)
	var mob: Dictionary = DB.street.get("mobiliario", {})
	var pole_id := str(mob.get("poste", "poste_concreto"))
	var trafo_every := int(mob.get("poste_trafo_cada", 0))
	var bin_every := int(mob.get("poste_lixeira_cada", 0))
	var np := pts.size()
	# comprimento acumulado e onde ficam os cruzamentos
	var arcs := PackedFloat32Array()
	arcs.resize(np)
	var junc := PackedFloat32Array()
	var run_a := -1.0
	for i in np:
		if i > 0:
			arcs[i] = arcs[i - 1] + Vector2(pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z).length()
		# o assador marca uns 3 pontos seguidos em volta de cada cruzamento: o meio deles é a esquina
		if fl[i] & WorldData.V_JUNCTION:
			if run_a < 0.0:
				run_a = arcs[i]
		elif run_a >= 0.0:
			junc.append((run_a + arcs[i - 1]) * 0.5)
			run_a = -1.0
	if run_a >= 0.0:
		junc.append((run_a + arcs[np - 1]) * 0.5)
	var total := arcs[np - 1]
	# Mesma fase nos dois lados da divisa. Quem conhece os eixos ao redor
	# do poste é a célula dele, não necessariamente a do início da via.
	var phase := float(hash(Vector2i(own, 59)) & 65535) * every / 65536.0
	for side: float in [-1.0, 1.0]:
		var t := phase + (every * 0.5 if side > 0.0 else 0.0)
		var i := 0
		while t < total:
			while i < np - 2 and arcs[i + 1] < t:
				i += 1
			var ok := true
			for ja in junc:
				if absf(ja - t) < corner:
					ok = false
					break
			if ok and ((fl[i] | fl[i + 1]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
				ok = false
			# a rampa logo antes da ponte também: o poste no chão atravessa o tabuleiro
			if ok and i + 2 < fl.size() and ((fl[i + 1] | fl[i + 2]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
				ok = false
			if ok and i > 0 and ((fl[i - 1] | fl[i]) & (WorldData.V_BRIDGE | WorldData.V_TUNNEL)) != 0:
				ok = false
			if ok and i + 2 < np:
				var d0 := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z)
				var d1 := Vector2(pts[i + 2].x - pts[i + 1].x, pts[i + 2].z - pts[i + 1].z)
				if d0.length_squared() > 1.0 and d1.length_squared() > 1.0 and d0.normalized().dot(d1.normalized()) < 0.84:
					ok = false
			if not ok:
				t += 3.0     # passou do cruzamento: tenta logo depois
				continue
			var f := (t - arcs[i]) / maxf(arcs[i + 1] - arcs[i], 0.01)
			var seg_d := Vector2(pts[i + 1].x - pts[i].x, pts[i + 1].z - pts[i].z)
			if seg_d.length_squared() < 1.0:
				t += 3.0
				continue
			var nn := Vector3(-seg_d.y, 0, seg_d.x).normalized()
			# no meio da calçada. A normal do vértice, na quina, apontava para o leito.
			var center := pts[i].lerp(pts[i + 1], f)
			var lp := center + nn * side * (hw + 1.5)
			if not _owns(lp):
				t += every
				continue
			if Vector2(lp.x - center.x, lp.z - center.z).length() < hw + 0.9:
				t += 3.0
				continue
			var road_y := center.y
			if road_y > _ground(lp.x, lp.z) + 1.0:
				t += 3.0
				continue
			var lp2 := Vector2(lp.x, lp.z)
			if _near_entrance(lp2):
				t += 2.5
				continue
			# no cruzamento em T a calçada de uma via encosta no leito da outra: poste ali fica no asfalto
			# (a própria via conta: na ligação em curva a outra mão passa ao lado da calçada)
			if _on_other_road(lp2, -1, 0.8) or _on_other_road(lp2, own, 1.6):
				t += 2.5
				continue
			var obj := pole_id
			_pole_i += 1
			if trafo_every > 0 and _pole_i % trafo_every == 2:
				obj = pole_id + "_trafo"
			elif bin_every > 0 and _pole_i % bin_every == 1:
				obj = pole_id + "_lixeira"
			if not DB.objects.has(obj):
				obj = pole_id if DB.objects.has(pole_id) else "poste_luz"
			var dir := -nn * side
			var xf := Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), Vector3(lp.x, _ground(lp.x, lp.z) + 0.2, lp.z))
			if not poles.has(obj):
				poles[obj] = []
			(poles[obj] as Array).append(xf)
			var lr: Array = (DB.objects[obj] as Dictionary).get("luz_rua", {}).get("t", [0, 6.8, 1.6])
			var lpos := xf * Vector3(float(lr[0]), float(lr[1]), float(lr[2]))
			lights.append(lpos)
			fixtures.append(lpos)
			glows.append(Vector3(lpos.x, _ground(lpos.x, lpos.z), lpos.z))
			trunks.append([xf.origin, 0.2, 4.0])
			t += every


const FENCE_WIRES := [0.45, 0.75, 1.05, 1.32]


func _fence_post(p: Vector3, h: int, wood: Color) -> void:
	## Mourão roliço, torto e de altura desigual, com o topo cortado em bisel.
	var tall := 1.42 + 0.20 * float(h & 15) / 15.0
	var r := 0.062 + 0.028 * float((h >> 4) & 15) / 15.0
	var lean := Vector3(float((h >> 8) & 31) / 31.0 - 0.5, 0.0, float((h >> 13) & 31) / 31.0 - 0.5) * 0.16
	var tone := wood.lerp(Color("#8d8478"), float((h >> 18) & 15) / 15.0 * 0.7)
	tone.a = 0.01     # no facade.gdshader o alfa é a largura da parede / 100
	var foot := p - Vector3(0, 0.25, 0)
	var t2 := Vector2(S_PLAIN, 30.0)
	const SEG := 8
	var ring0: Array[Vector3] = []
	var ring1: Array[Vector3] = []
	for i in SEG:
		var a := TAU * i / SEG
		var bump := 1.0 + 0.16 * sin(a * 3.0 + float(h & 7))
		var d := Vector3(cos(a), 0, sin(a)) * r * bump
		ring0.append(foot + d * 1.08)
		ring1.append(p + lean + Vector3(0, tall + d.x * 0.55, 0) + d * 0.9)
	for i in SEG:
		var k := (i + 1) % SEG
		var out_n := (ring0[i] + ring0[k] - foot * 2.0).normalized()
		structs.quad(ring0[i], ring0[k], ring1[k], ring1[i], out_n, tone, Vector2(i * 0.06, 0), Vector2(i * 0.06 + 0.06, 0), Vector2(i * 0.06 + 0.06, tall), Vector2(i * 0.06, tall), t2)
	for i in range(0, SEG, 2):
		structs.quad(p + lean + Vector3(0, tall, 0), ring1[i], ring1[(i + 1) % SEG], ring1[(i + 2) % SEG], Vector3.UP, tone.lightened(0.18), Vector2.ZERO, Vector2(0.05, 0), Vector2(0.05, 0.05), Vector2(0, 0.05), Vector2(S_PLAIN, 30.0))


func _fence_wire(a: Vector3, b: Vector3, y: float, sag: float, col: Color) -> void:
	## Fio de arame com barriga entre os mourões, em duas fitas cruzadas para ter corpo de qualquer lado.
	var side := Vector3(-(b.z - a.z), 0, b.x - a.x).normalized()
	const W := 0.007
	var from := a + Vector3(0, y, 0)
	for i in range(1, 4):
		var f := i / 3.0
		var to := a.lerp(b, f) + Vector3(0, y - sag * 4.0 * f * (1.0 - f), 0)
		var t2 := Vector2(S_PLAIN, 30.0)
		for turn: float in [1.0, -1.0]:
			structs.quad(from - Vector3(0, W, 0), to - Vector3(0, W, 0), to + Vector3(0, W, 0), from + Vector3(0, W, 0), side * turn, col, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), t2)
		structs.quad(from - side * W, to - side * W, to + side * W, from + side * W, Vector3.UP, col, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), t2)
		from = to


func _rural_fence(pts: PackedVector3Array, fl: PackedByteArray, normals: Array, off: float) -> void:
	## Mourões de madeira a cada 4 m com quatro fios, dos dois lados, só onde é terra de fazenda.
	var wood := Color("#6b5340")
	var wire := Color("#8d8f92")
	# A faixa de acesso de um sítio pode estar na célula vizinha.
	var gates: Array = []
	if data.wilds != null:
		var radius := 0.0
		for q in pts:
			radius = maxf(radius, pts[0].distance_squared_to(q))
		gates = data.wilds.sites_near(pts[0], sqrt(radius) + off + 52.0, "casa_campo")
	for side: float in [-1.0, 1.0]:
		var prev := Vector3.ZERO
		var has_prev := false
		var carry := 0.0
		for i in pts.size() - 1:
			if ((fl[i] | fl[i + 1]) & 6) != 0:
				has_prev = false
				continue
			var a := pts[i] + (normals[i] as Vector3) * side * off
			var b := pts[i + 1] + (normals[i + 1] as Vector3) * side * off
			var seg := Vector2(b.x - a.x, b.z - a.z).length()
			var t := carry
			while t < seg:
				var p := a.lerp(b, t / maxf(seg, 0.01))
				t += 4.0
				var bio := data.biome_at(p.x, p.z)
				if not (bio == WorldData.PASTO or bio == WorldData.LAVOURA or bio == WorldData.CERRADO or bio == WorldData.CANA or bio == WorldData.TERRA) or not _occ_free(p.x, p.z):
					has_prev = false
					continue
				p.y = _ground(p.x, p.z)
				if _on_other_road(Vector2(p.x, p.z), -1, 0.6) or _at_farm_access(p, gates):
					has_prev = false
					continue
				var h := hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0)))
				_fence_post(p, h, wood)
				if has_prev and prev.distance_to(p) < 6.0 and not _other_road_near(prev, p, -1, 0.12):
					for k in FENCE_WIRES.size():
						_fence_wire(prev, p, FENCE_WIRES[k], 0.02 + 0.03 * float((h >> (k * 3)) & 7) / 7.0, wire)
					# balancins: ripas soltas que seguram a distância entre os fios
					for f: float in [0.34, 0.67]:
						var q := prev.lerp(p, f)
						structs.cyl(q + Vector3(0, 0.38, 0), 0.014, 1.0, 4, wood.lightened(0.12), Vector2(S_PLAIN, 30.0), false)
				prev = p
				has_prev = true
			carry = t - seg


static func _at_farm_access(p: Vector3, gates: Array) -> bool:
	var point := Vector2(p.x, p.z)
	for site: Dictionary in gates:
		var a := Vector2(site.estrada[0], site.estrada[1])
		var b := Vector2(site.x, site.z)
		if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < 3.4 * 3.4:
			return true
	return false


static func _tangent(pts: PackedVector3Array, i: int) -> Vector3:
	var a := pts[maxi(i - 1, 0)]
	var b := pts[mini(i + 1, pts.size() - 1)]
	var t := Vector3(b.x - a.x, 0, b.z - a.z)
	if t.length_squared() < 1e-8:
		return Vector3.FORWARD
	return t.normalized()


# ------------------------------------------------------------------ prédios

func _pick(arr: Array, k: int) -> Color:
	return Color(String(arr[k % arr.size()]))


func _building(b: Dictionary) -> void:
	var kind: int = b["kind"]
	var w: float = b["w"]
	var d: float = b["d"]
	var rot: float = b["rot"]
	var floors: int = maxi(1, int(b["floors"]))
	var pal: int = b["pal"]
	var flags: int = b["flags"]
	var x: float = b["x"]
	var z: float = b["z"]
	var basis := Basis(Vector3.UP, rot)
	var seed_v := fmod(pal * 0.6180339, 1.0) * 0.98
	var ci: Dictionary = civic.get(int(b.get("id", -1)), {}) if not civic.is_empty() else {}
	var sv: Dictionary = svc.get(String(ci.get("uso", "")), {}) if not ci.is_empty() else {}
	_svc_col = service_wall(String(ci["uso"]), b) if not ci.is_empty() else ""
	_svc_front = int(SVC_FRONT.get(String(sv.get("frente", "")), -1))
	# chão: o prédio fica nivelado no ponto mais alto, com embasamento até o mais baixo
	var gmin := 1e9
	var gmax := -1e9
	for c: Vector3 in [Vector3(-w, 0, -d), Vector3(w, 0, -d), Vector3(w, 0, d), Vector3(-w, 0, d), Vector3.ZERO]:
		var wp := basis * (c * 0.5)
		var gh := _ground(x + wp.x, z + wp.z)
		gmin = minf(gmin, gh)
		gmax = maxf(gmax, gh)
	var floor_y := gmax + 0.12
	var stilts := (flags & FL_STILTS) != 0 and float(b["base"]) > -9000.0
	if stilts:
		floor_y = maxf(float(b["base"]), gmax + 0.3)
	var origin := Vector3(x, floor_y, z)
	var xf := Transform3D(basis, origin)
	if not stilts and gmax - gmin > 0.08:
		var fh := floor_y - gmin + 0.4
		facades.box(Transform3D(basis, Vector3(x, gmin - 0.4 + fh * 0.5, z)), Vector3(w + 0.3, fh, d + 0.3), Color("#9b968c"), S_PLAIN, S_LAJE, seed_v + 40.0, gmin - 0.4)
	var total_h := 0.0
	match kind:
		K_CASA, K_SITIO:
			var col := _svc(_pick(PASTEL, pal) if kind == K_CASA else _pick(["#f3efe6", "#efe2c2", "#e9d6b6", "#dfe7da"], pal))
			total_h = floors * FH
			_body(xf, w, d, total_h, col, S_PLASTER, seed_v, FH, floor_y)
			if pal % 5 < 2 and kind == K_CASA:
				_flat_roof(xf, w, d, total_h, col, seed_v, pal)
			else:
				facades.gable(xf * Transform3D(Basis.IDENTITY, Vector3(0, total_h, 0)), w, d, minf(w, d) * 0.24, 0.5, _pick(ROOF, pal / 3), S_TELHA, seed_v, pal % 3 != 0)
			if kind == K_SITIO:
				_veranda(xf, w, d, col, seed_v)
			if flags & FL_WALL:
				_front_wall(xf, w, d, _pick(PASTEL, pal + 5), seed_v)
			if flags & FL_POOL:
				facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.05, -d * 0.5 - 3.5)), Vector3(w * 0.55, 0.12, 4.0), Color("#3aa6c9"), S_POOL, S_POOL, seed_v)
		K_SOBRADO:
			total_h = floors * 3.4
			var col := _svc(_pick(VIVID, pal) if pal % 2 == 0 else _pick(PASTEL, pal))
			_body(xf, w, d, total_h, col, S_PLASTER, seed_v, 3.4, floor_y, S_SHOP + FRONT if pal % 3 == 0 else S_PLASTER + FRONT)
			facades.gable(xf * Transform3D(Basis.IDENTITY, Vector3(0, total_h, 0)), w, d, d * 0.18, 0.4, _pick(ROOF, pal), S_TELHA, seed_v)
			# platibanda da frente (fachada colonial)
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, total_h + 0.6, d * 0.5 - 0.1)), Vector3(w, 1.2, 0.25), col, S_PLAIN, S_LAJE, seed_v)
		K_PREDIO:
			total_h = floors * FH + 1.0
			var glass := (flags & FL_GLASS) != 0
			var col := _pick(TOWER, pal) if glass else _svc(_pick(PASTEL, pal))
			var front := S_SHOP + FRONT if pal % 3 == 0 else S_PLASTER + FRONT
			_body(xf, w, d, total_h, col, S_GLASS if glass else S_PLASTER, seed_v, FH, floor_y, front, 4.0)
			if not glass and floors >= 4:
				_balconies(xf, w, d, floors, col, seed_v)
			_flat_roof(xf, w, d, total_h, col, seed_v, pal, true)
			if floors >= 4 and w >= 10.0:
				# portaria: marquise sobre a entrada, no meio da frente
				facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.3, d * 0.5 + 1.1)), Vector3(minf(w * 0.4, 7.0), 0.22, 2.2), col.darkened(0.25), S_PLAIN, S_LAJE, seed_v)
		K_TORRE, K_MINISTERIO:
			var col := _pick(TOWER, pal)
			total_h = _tower(xf, w, d, floors, col, seed_v, floor_y, pal)
		K_COMERCIO:
			total_h = 4.2 + (floors - 1) * FH
			var col := _svc(_pick(VIVID if pal % 2 == 0 else PASTEL, pal))
			_body(xf, w, d, total_h, col, S_PLASTER, seed_v, FH, floor_y, S_SHOP + FRONT, 4.2)
			_flat_roof(xf, w, d, total_h, col, seed_v, pal)
			if ci.is_empty():
				# toldo (o prédio de serviço tem marquise e letreiro no lugar)
				var tc := _pick(VIVID, pal + 3)
				facades.box(xf * Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, 3.4, d * 0.5 + 0.8)), Vector3(w * 0.9, 0.08, 1.6), tc, S_PLAIN, S_CONTAINER, seed_v)
		K_BARRACO:
			total_h = _barraco(xf, w, d, floors, pal, seed_v, floor_y)
			if stilts:
				_stilts(xf, w, d, floor_y)
		K_PALAFITA:
			var brick := kind == K_BARRACO and pal % 10 < 6
			var col := Color("#b5653f") if brick else (_pick(VIVID, pal) if pal % 3 else _pick(PASTEL, pal))
			if kind == K_PALAFITA:
				col = _pick(["#8a6a4a", "#a07a52", "#6f8a9a", "#b0705a", "#7a9a6a", "#c9b48a"], pal)
			var style := S_BRICK if brick else (S_WOOD if kind == K_PALAFITA else S_PLASTER)
			var y := 0.0
			var ww := w
			var dd := d
			for f in floors:
				var off := Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3)) if f > 0 else Vector3.ZERO
				var fxf := xf * Transform3D(Basis.IDENTITY, Vector3(0, y + 1.4, 0) + off)
				facades.box(fxf, Vector3(ww, 2.8, dd), col, style, S_LAJE, seed_v + f * 0.01, floor_y, true, style + FRONT)
				y += 2.8
				ww = maxf(3.5, ww + rng.randf_range(-0.6, 0.3))
				dd = maxf(4.0, dd + rng.randf_range(-0.6, 0.3))
			total_h = y
			var top := xf * Transform3D(Basis.IDENTITY, Vector3(0, y, 0))
			if kind == K_PALAFITA or pal % 4 == 0:
				facades.gable(top, ww, dd, 0.9, 0.35, _pick(["#9aa0a3", "#8a8f91", "#a65233"], pal), S_ZINCO, seed_v)
			else:
				facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, 0.15, 0)), Vector3(ww, 0.3, dd), Color("#9c988f"), S_LAJE, S_LAJE, seed_v)
				if pal % 3 == 0:
					structs.cyl((top * Vector3(ww * 0.25, 0.3, -dd * 0.2)), 0.6, 0.9, 10, Color("#2f6fb0"), Vector2(S_PLAIN, 30.0 + seed_v))
			if stilts:
				_stilts(xf, w, d, floor_y)
		K_BLOCO, K_CAMPUS:
			total_h = floors * FH
			var col := _svc(_pick(PASTEL, pal) if kind == K_BLOCO else _pick(["#e8e2d6", "#d6d0c4", "#c9b79c", "#e2d6c0"], pal))
			_body(xf, w, d, total_h, col, S_GRID, seed_v, FH, floor_y, S_GRID + FRONT)
			_flat_roof(xf, w, d, total_h, col, seed_v, pal)
			if kind == K_BLOCO:
				facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 1.4, total_h * 0.5 + 0.5, 0)), Vector3(2.8, total_h + 1.0, 4.0), col.darkened(0.08), S_PLAIN, S_LAJE, seed_v)
		K_LAMINA:
			var col := _svc(_pick(["#e9e4d8", "#d9d3c4", "#cfd6d8", "#e6dcc4"], pal))
			var piloti := 3.5
			var k := -w * 0.5 + 3.0
			while k <= w * 0.5 - 3.0:
				for zz: float in [-d * 0.3, d * 0.3]:
					var pp := xf * Vector3(k, 0, zz)
					structs.cyl(pp, 0.35, piloti, 8, Color("#d8d4cb"), Vector2(S_PLAIN, 30.0 + seed_v), false)
				k += 6.0
			total_h = piloti + floors * FH
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, piloti + floors * FH * 0.5, 0)), Vector3(w, floors * FH, d), col, S_GRID, S_LAJE, seed_v, floor_y, false, S_GRID)
			_flat_roof(xf, w, d, total_h, col, seed_v, pal)
		K_GALPAO, K_HANGAR, K_USINA:
			var hh := 7.5 if kind == K_GALPAO else (12.0 if kind == K_HANGAR else 14.0)
			var col := _svc(_pick(["#c9c5bb", "#b7bcc0", "#d1c2a3", "#9fb0b8", "#c4b8a8"], pal))
			total_h = hh
			_body(xf, w, d, hh, col, S_METAL, seed_v, hh, floor_y, S_METAL + FRONT)
			facades.gable(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, hh, 0)), d, w, minf(w, d) * 0.08, 0.6, Color("#9ea3a6"), S_ZINCO, seed_v)
			if kind == K_USINA:
				for k2 in 2:
					structs.cyl(xf * Vector3(w * 0.3 - k2 * 6.0, 0, -d * 0.5 - 4.0), 1.6, 36.0, 12, Color("#b8b2a8"), Vector2(S_PLAIN, 30.0 + seed_v), true)
		K_CONTEINERES:
			var rows := maxi(1, int(w / 13.0))
			var lines := maxi(1, int(d / 3.0))
			for r in rows:
				for l in lines:
					var stack := rng.randi_range(1, maxi(1, floors))
					for s in stack:
						var cc := _pick(["#b0413e", "#2f6ea5", "#c98a2b", "#3f7f5a", "#8a8f93", "#d6d1c4", "#7a3e7a"], pal + r * 7 + l * 3 + s)
						facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + 6.3 + r * 13.0, 1.3 + s * 2.6, -d * 0.5 + 1.3 + l * 2.9)), Vector3(12.1, 2.55, 2.45), cc, S_CONTAINER, S_CONTAINER, seed_v)
			total_h = floors * 2.6
		K_MANSAO:
			total_h = floors * 3.3
			var col := _svc(_pick(["#f4f2ee", "#e8e2d4", "#d9d6cf", "#f0e6d2", "#c9c3b8"], pal))
			_body(xf, w * 0.62, d, total_h, col, S_PLASTER, seed_v, 3.3, floor_y, S_GLASS + FRONT)
			var wing := xf * Transform3D(Basis.IDENTITY, Vector3(w * 0.31 + w * 0.17, 0, d * 0.12))
			_body(wing, w * 0.36, d * 0.7, 3.3, col.darkened(0.05), S_PLASTER, seed_v, 3.3, floor_y, S_GLASS + FRONT)
			_flat_roof(xf, w * 0.62, d, total_h, col, seed_v, pal)
			_flat_roof(wing, w * 0.36, d * 0.7, 3.3, col, seed_v, pal)
			if flags & FL_POOL:
				facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, -0.05, -d * 0.5 - 5.0)), Vector3(w * 0.6, 0.12, 6.0), Color("#3aa6c9"), S_POOL, S_POOL, seed_v)
			_front_wall(xf, w, d, col.darkened(0.1), seed_v, 6.0)
		K_CHALE, K_ENXAIMEL:
			total_h = floors * 3.0
			var col := _svc(_pick(["#7a5638", "#8f6a46", "#5f4532", "#a07c58"], pal) if kind == K_CHALE else _pick(["#f3eee2", "#efe6d0", "#f6f1e6"], pal))
			var style := S_WOOD if kind == K_CHALE else S_TIMBER
			_body(xf, w, d, total_h, col, style, seed_v, 3.0, floor_y, style + FRONT)
			facades.gable(xf * Transform3D(Basis.IDENTITY, Vector3(0, total_h, 0)), w, d, d * 0.55, 0.7, _pick(["#3f3a36", "#6a2f24", "#4a3a2c", "#8a3d2b"], pal), S_TELHA, seed_v)
			total_h += d * 0.55
		K_IGREJA:
			var col := _pick(["#f4f0e6", "#efe3c8", "#e9eef0"], pal)
			var nh := 9.0
			_body(xf, w, d, nh, col, S_STONE, seed_v, 4.5, floor_y, S_STONE + FRONT)
			facades.gable(xf * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, nh, 0)), d, w, w * 0.35, 0.4, _pick(ROOF, pal), S_TELHA, seed_v)
			var tw := minf(w * 0.32, 4.5)
			var tower := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, d * 0.5 + tw * 0.5 - 0.2))
			_body(tower, tw, tw, nh + 10.0, col, S_STONE, seed_v, 4.5, floor_y, S_STONE)
			facades.gable(tower * Transform3D(Basis.IDENTITY, Vector3(0, nh + 10.0, 0)), tw, tw, tw * 0.9, 0.2, Color("#6f6a62"), S_TELHA, seed_v, true)
			total_h = nh + 10.0
		K_PALACIO, K_TERMINAL:
			var hh := 4.5 * floors if kind == K_PALACIO else 14.0
			var col := Color("#f2f1ec") if kind == K_PALACIO else _pick(TOWER, pal)
			_body(xf, w * 0.86, d * 0.8, hh, col, S_GLASS, seed_v, 4.5, floor_y, S_GLASS + FRONT)
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, hh + 0.4, 0)), Vector3(w + 4.0, 0.8, d + 4.0), Color("#efeeea"), S_PLAIN, S_LAJE, seed_v, floor_y, false)
			var k := -w * 0.5
			while k <= w * 0.5 + 0.1:
				for zz: float in [-d * 0.5 - 1.0, d * 0.5 + 1.0]:
					structs.cyl(xf * Vector3(k, 0, zz), 0.45, hh, 10, Color("#f5f4ef"), Vector2(S_PLAIN, 30.0 + seed_v), false)
				k += 9.0
			total_h = hh + 0.8
		K_ESTADIO:
			_stadium(xf, w, d, seed_v)
			total_h = 24.0
		K_CELEIRO:
			total_h = 6.0
			var col := _pick(["#9b3b2e", "#8a5a3a", "#b0704a", "#7a6a5a"], pal)
			_body(xf, w, d, total_h, col, S_WOOD, seed_v, 6.0, floor_y, S_WOOD + FRONT)
			facades.gable(xf * Transform3D(Basis.IDENTITY, Vector3(0, total_h, 0)), w, d, d * 0.35, 0.5, Color("#8e9396"), S_ZINCO, seed_v)
		K_POSTO:
			var c1 := _pick(["#d62f2f", "#1f6fb2", "#f2b632", "#1d8a4a", "#e06a1c"], pal)
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 5.8, 3.0)), Vector3(w * 0.75, 0.7, d * 0.6), c1, S_PLAIN, S_PLAIN, seed_v)
			for px: float in [-w * 0.25, w * 0.25]:
				for pz: float in [0.5, 5.5]:
					structs.cyl(xf * Vector3(px, 0, pz), 0.25, 5.5, 8, Color("#e8e8e8"), Vector2(S_PLAIN, 30.0 + seed_v), false)
				facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(px, 0.7, 3.0)), Vector3(0.8, 1.4, 0.5), Color("#f4f4f4"), S_PLAIN, S_PLAIN, seed_v)
			var shop := xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -d * 0.35))
			_body(shop, w * 0.4, d * 0.3, 3.6, Color("#f3f1ec"), S_PLASTER, seed_v, 3.6, floor_y, S_SHOP + FRONT, 3.6)
			_flat_roof(shop, w * 0.4, d * 0.3, 3.6, c1, seed_v, pal)
			total_h = 6.2
		_:
			total_h = floors * FH
			_body(xf, w, d, total_h, _pick(PASTEL, pal), S_PLASTER, seed_v, FH, floor_y)
			_flat_roof(xf, w, d, total_h, Color.WHITE, seed_v, pal)
	_frontage(xf, kind, w, d, floors, pal, seed_v, floor_y, total_h)
	if city_triangles < ARCHITECTURE.TRIANGLE_BUDGET and ci.is_empty():
		city_triangles += ARCHITECTURE.exterior(facades, b, xf, total_h, data.building_district(b))
	if not ci.is_empty():
		_service_front(xf, rot, kind, ci, sv, w, d, total_h, seed_v, int(b["id"]))
	_svc_col = ""
	_svc_front = -1
	if kind == K_ESTADIO:
		for k in 16:
			var a := TAU * k / 16.0
			var p := xf * Vector3(cos(a) * w * 0.5, 12.0, sin(a) * d * 0.5)
			boxes.append([Transform3D(Basis(Vector3.UP, rot - a), p), Vector3(3.0, 24.0, maxf(w, d) * 0.22)])
	elif kind != K_POSTO and kind != K_CONTEINERES:
		boxes.append([Transform3D(basis, origin + Vector3(0, total_h * 0.5, 0)), Vector3(w, maxf(total_h, 2.0), d)])
	elif kind == K_CONTEINERES:
		boxes.append([Transform3D(basis, origin + Vector3(0, total_h * 0.5, 0)), Vector3(w, maxf(total_h, 2.0), d)])


func _frontage(xf: Transform3D, kind: int, w: float, d: float, floors: int, pal: int, seed_v: float, floor_y: float, total_h: float) -> void:
	## Degrau da porta, ar-condicionado, varal e um painel pintado: o prédio não acaba na caixa.
	if kind in [K_CASA, K_SOBRADO, K_CHALE, K_ENXAIMEL, K_SITIO]:
		var stone := Color("#c4beb2")
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.07, d * 0.5 + 0.45)), Vector3(1.3, 0.14, 0.7), stone, S_PLAIN, S_PLAIN, seed_v, floor_y)
		if kind != K_SITIO:
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(w * 0.28, 0.55, d * 0.5 + 0.15)), Vector3(0.55, 0.35, 0.55), Color("#3d6b45"), S_PLAIN, S_PLAIN, seed_v, floor_y)
	if kind == K_PREDIO or kind == K_BLOCO or kind == K_LAMINA:
		var n := mini(4, maxi(1, floors / 2))
		for i in n:
			var yy := 2.2 + float(i) * FH * 1.6
			if yy > total_h - 0.8:
				break
			var side := 1.0 if i % 2 == 0 else -1.0
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(side * (w * 0.5 + 0.18), yy, -d * 0.15 + float(i) * 0.4)), Vector3(0.36, 0.32, 0.7), Color("#d9dde0"), S_PLAIN, S_PLAIN, seed_v + i, floor_y)
	if kind == K_PALAFITA:
		var ax := -w * 0.5 - 0.3
		var bx := w * 0.5 + 0.3
		var zc := -d * 0.15
		structs.cyl(xf * Vector3(ax, 0, zc), 0.04, 2.3, 5, Color("#6a5344"), Vector2(S_WOOD, 30.0), false)
		structs.cyl(xf * Vector3(bx, 0, zc), 0.04, 2.3, 5, Color("#6a5344"), Vector2(S_WOOD, 30.0), false)
		var a := xf * Vector3(ax, 2.15, zc)
		var b := xf * Vector3(bx, 2.05, zc)
		var nn := (xf.basis * Vector3.FORWARD)
		structs.quad(a, b, b + Vector3(0, 0.015, 0), a + Vector3(0, 0.015, 0), nn, Color("#2c2e32"), Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
		var cloth := [Color("#c23b3b"), Color("#2f6ea8"), Color("#e6d27a"), Color("#f4f1ea"), Color("#3d7a52")]
		var span := maxf(w - 0.4, 0.8)
		var pieces := mini(5, maxi(2, int(span / 0.7)))
		for i in pieces:
			var f := (float(i) + 0.5) / float(pieces)
			var c := a.lerp(b, f) + Vector3(0, -0.28, 0)
			facades.box(Transform3D(xf.basis, c), Vector3(0.42, 0.5, 0.02), cloth[(pal + i) % cloth.size()], S_PLAIN, S_PLAIN, seed_v, floor_y)
		if pal % 3 == 0:
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 + 0.03, total_h * 0.45, 0)), Vector3(0.04, total_h * 0.38, d * 0.32), _pick(VIVID, pal + 2), S_PLAIN, S_PLAIN, seed_v, floor_y)
	if kind == K_COMERCIO:
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(-w * 0.28, 0.28, d * 0.5 + 0.55)), Vector3(0.7, 0.45, 0.7), Color("#2f6a45"), S_PLAIN, S_PLAIN, seed_v, floor_y)


# ------------------------------------------------------------------ prédios de serviço

func _service_front(xf: Transform3D, rot: float, kind: int, ci: Dictionary, sv: Dictionary, w: float, d: float, total_h: float, seed_v: float, bid: int) -> void:
	## Cara de prédio de serviço por fora (data/world/fachadas_servico.json): letreiro com o nome,
	## marquise na entrada, mastros com bandeiras e pátio de saída. Tudo leva +KEEP no estilo, para
	## ficar de pé quando o prédio montado de perto (com interior) toma o lugar da caixa de longe.
	var nome := String(ci.get("nome", ""))
	var sg: Array = sv.get("letreiro", ["#1d2a3a", "#ffe9c2"])
	var bg := Color(String(sg[0]))
	var fg := Color(String(sg[1]))
	var fz := d * 0.5
	var own := Vector2(xf.origin.x, xf.origin.z)
	var roads := _svc_roads(xf, w, d)
	var plain := float(S_PLAIN + KEEP)
	# pátio de saída (bombeiros, batalhão): piso com faixa na frente toda, até a calçada
	var pt: Dictionary = sv.get("patio", {})
	var patio_hw := 0.0
	if not pt.is_empty():
		var pw := minf(w * 0.8, 14.0)
		var t := _front_reach(xf, [-pw * 0.5, 0.0, pw * 0.5], fz, 12.0, true, own, roads)
		if t >= 1.6:
			patio_hw = pw * 0.5
			var top := -1e9
			var low := 1e9
			for c: Vector3 in [Vector3(-pw * 0.5, 0, fz), Vector3(pw * 0.5, 0, fz), Vector3(-pw * 0.5, 0, fz + t), Vector3(pw * 0.5, 0, fz + t), Vector3(0, 0, fz + t * 0.5)]:
				var q := xf * c
				var gh := _ground(q.x, q.z)
				top = maxf(top, gh)
				low = minf(low, gh)
			top += 0.04
			var mid := xf * Vector3(0, 0, fz + t * 0.5)
			var hh := top - low + 0.3
			facades.box(Transform3D(xf.basis, Vector3(mid.x, top - hh * 0.5, mid.z)), Vector3(pw, hh, t), Color(String(pt.get("piso", "#b5b1a8"))), plain, S_LAJE + KEEP, seed_v, low - 0.3)
			var lc := Color(String(pt.get("faixa", "#e9c23a")))
			for sx: float in [-1.0, 1.0]:
				var a := xf * Vector3(sx * (pw * 0.5 - 0.25), 0, fz + t * 0.5)
				facades.box(Transform3D(xf.basis, Vector3(a.x, top + 0.01, a.z)), Vector3(0.15, 0.02, t - 0.2), lc, plain, plain, seed_v)
			var e := xf * Vector3(0, 0, fz + t - 0.25)
			facades.box(Transform3D(xf.basis, Vector3(e.x, top + 0.01, e.z)), Vector3(pw - 0.35, 0.02, 0.15), lc, plain, plain, seed_v)
			# zebrado de "não pare": faixas em diagonal no meio do pátio
			var zl := minf(t - 0.8, 3.0)
			var k := -pw * 0.5 + 1.2
			while k <= pw * 0.5 - 1.2 and zl > 0.8:
				var zc := xf * Vector3(k, 0, fz + t - 0.55 - zl * 0.5)
				facades.box(Transform3D(xf.basis * Basis(Vector3.UP, 0.785), Vector3(zc.x, top + 0.012, zc.z)), Vector3(0.18, 0.02, zl * 1.3), lc, plain, plain, seed_v)
				k += 1.1
			_occ_rect(mid.x, mid.z, pw + 1.0, t + 1.0, rot)
	# marquise da entrada; com pilares só se eles ficarem dentro do lote (fora da calçada)
	var mq: Dictionary = sv.get("marquise", {})
	var slab_y := -1.0
	var mw := 0.0
	var pd := 0.0
	var mcol := Color.WHITE
	if not mq.is_empty() and w >= 5.0:
		mw = clampf(w * 0.45, 3.5, minf(9.0, w - 1.0))
		var want := float(mq.get("prof", 3.0))
		pd = _front_reach(xf, [-mw * 0.5, 0.0, mw * 0.5], fz, want, false, own, roads)
		var lot := _front_reach(xf, [-mw * 0.5 + 0.35, mw * 0.5 - 0.35], fz, want, true, own, roads)
		var pillars := pd >= 2.2 and lot >= pd - 0.05
		if not pillars:
			pd = minf(pd, 2.4)
		if pd >= 1.4:
			slab_y = minf(float(mq.get("altura", 3.0)), maxf(total_h - 0.7, 2.7))
			mcol = Color(String(mq.get("cor", "#e6e9ec")))
			facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, slab_y + 0.12, fz + pd * 0.5)), Vector3(mw, 0.24, pd), mcol, plain, S_LAJE + KEEP, seed_v)
			if pillars:
				for sx: float in [-1.0, 1.0]:
					var wp := xf * Vector3(sx * (mw * 0.5 - 0.35), 0, fz + pd - 0.35)
					var gy := _ground(wp.x, wp.z)
					var h := xf.origin.y + slab_y - gy
					structs.cyl(Vector3(wp.x, gy, wp.z), 0.14, h, 10, Color("#e9e9e6"), Vector2(plain, 30.0 + seed_v), false)
					boxes.append([Transform3D(xf.basis, Vector3(wp.x, gy + h * 0.5, wp.z)), Vector3(0.3, h, 0.3)])
			var mc := xf * Vector3(0, 0, fz + pd * 0.5)
			_index_building(mc.x, mc.z, Vector2(mw * 0.5, pd * 0.5), xf.basis)
			_occ_rect(mc.x, mc.z, mw + 1.0, pd + 1.0, rot)
		else:
			pd = 0.0
	# letreiro com o nome
	var canopy_sign := false
	if bool(sv.get("letreiro_alto", false)) and nome != "":
		if kind in HOUSE_KINDS:
			_house_sign(xf, rot, w, d, bg, fg, nome, seed_v, own, roads, bid)
		else:
			# placa cresce com a largura da fachada (galpão de 60 m não leva placa de loja)
			var ph := clampf(w * 0.04, 0.9, 2.0 if total_h >= 9.0 else 1.1)
			var y := total_h - ph * 0.5 - 0.2
			if slab_y > 0.0 and y - ph * 0.5 < slab_y + 0.75:
				# prédio baixo: o nome vai na testeira da marquise
				canopy_sign = true
				_sign_plate(xf * Transform3D(Basis.IDENTITY, Vector3(0, slab_y + 0.45, fz + pd + 0.02)), mw, 0.66, bg, fg, nome, seed_v, 1)
			else:
				var maxw := minf(w * 0.85, 30.0)
				# placa na parede: some junto com a fachada de longe quando o prédio de perto monta
				var pw2 := _sign_plate(xf * Transform3D(Basis.IDENTITY, Vector3(0, y, fz + 0.3)), maxw, ph, bg, fg, nome, seed_v, 1, bid)
				# mãos-francesas da placa até a parede
				for sx: float in [-1.0, 1.0]:
					facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(sx * (pw2 * 0.5 - 0.4), y, fz + 0.12)), Vector3(0.08, 0.08, 0.26), Color("#5c5f63"), S_PLAIN, S_PLAIN, seed_v)
	if slab_y > 0.0 and not canopy_sign:
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, slab_y + 0.42, fz + pd - 0.06)), Vector3(mw, 0.6, 0.12), mcol, plain, plain, seed_v)
	# mastros com bandeiras no recuo, num canto da frente
	var fl_cols: Array = sv.get("mastros", [])
	if not fl_cols.is_empty() and w >= 8.0:
		var span := float(fl_cols.size() - 1) * 1.4
		var free_from := maxf(mw * 0.5 + 0.7, patio_hw + 0.6)
		var xr := w * 0.5 - 1.0
		if xr - span >= free_from:
			for side: float in [1.0, -1.0]:
				var xa := side * xr
				var xb := side * (xr - span)
				var t := _front_reach(xf, [xa, xb], fz, 3.0, true, own, roads)
				if t < 1.3:
					continue
				var tz := minf(2.0, t - 0.5)
				for i in fl_cols.size():
					var x := side * (xr - float(i) * 1.4)
					_flag_pole(xf, Vector3(x, 0, fz + tz), fl_cols[i], seed_v)
				var mc := xf * Vector3(side * (xr - span * 0.5), 0, fz + tz)
				_occ_rect(mc.x, mc.z, span + 2.0, 2.0, rot)
				break


func _flag_pole(xf: Transform3D, local: Vector3, cols: Array, seed_v: float) -> void:
	var plain := float(S_PLAIN + KEEP)
	var wp := xf * local
	var gy := _ground(wp.x, wp.z)
	facades.box(Transform3D(xf.basis, Vector3(wp.x, gy + 0.12, wp.z)), Vector3(0.45, 0.3, 0.45), Color("#bdb8ae"), plain, plain, seed_v, gy - 0.1)
	structs.cyl(Vector3(wp.x, gy, wp.z), 0.045, 7.5, 8, Color("#d9dcdf"), Vector2(plain, 30.0 + seed_v), true)
	boxes.append([Transform3D(xf.basis, Vector3(wp.x, gy + 3.75, wp.z)), Vector3(0.14, 7.5, 0.14)])
	var side := xf.basis * Vector3(0.7, 0, 0)
	for k in 2:
		var c := Color(String(cols[mini(k, cols.size() - 1)]))
		var p := Vector3(wp.x, gy + 7.15 - float(k) * 0.42, wp.z) + side
		facades.box(Transform3D(xf.basis, p), Vector3(1.3, 0.42, 0.02), c, plain, plain, seed_v)


func _house_sign(xf: Transform3D, rot: float, w: float, d: float, bg: Color, fg: Color, nome: String, seed_v: float, own: Vector2, roads: Array, bid: int) -> void:
	## Casa que virou creche ou pousada: placa em pé no recuo; sem recuo, placa pequena na parede.
	var plain := float(S_PLAIN + KEEP)
	var x := w * 0.5 - 1.3 if w >= 6.0 else 0.0
	var t := _front_reach(xf, [x - 0.95, x + 0.95], d * 0.5, 3.0, true, own, roads)
	if t >= 1.0:
		var tz := clampf(t - 0.4, 0.8, 1.7)
		var wp := xf * Vector3(x, 0, d * 0.5 + tz)
		var gy := _ground(wp.x, wp.z)
		for sx: float in [-0.8, 0.8]:
			var q := wp + xf.basis * Vector3(sx, 0, 0)
			structs.cyl(Vector3(q.x, gy, q.z), 0.05, 2.0, 6, Color("#3b3d40"), Vector2(plain, 30.0 + seed_v), true)
			boxes.append([Transform3D(xf.basis, Vector3(q.x, gy + 1.0, q.z)), Vector3(0.12, 2.0, 0.12)])
		_sign_plate(Transform3D(xf.basis, Vector3(wp.x, gy + 1.55, wp.z)), 1.8, 0.66, bg, fg, nome, seed_v, 2)
		_occ_rect(wp.x, wp.z, 2.4, 1.2, rot)
	else:
		_sign_plate(xf * Transform3D(Basis.IDENTITY, Vector3(0, 2.5, d * 0.5 + 0.1)), minf(w * 0.6, 3.2), 0.5, bg, fg, nome, seed_v, 2, bid)


func _sign_plate(xf: Transform3D, max_w: float, ph: float, bg: Color, fg: Color, text: String, seed_v: float, max_lines: int, bid := -1) -> float:
	## Placa e o texto dela (Label3D montado com a célula). Devolve a largura. Com bid, a placa está
	## colada na parede: fica sem +KEEP (some com a fachada de longe) e o texto se esconde quando o
	## prédio de perto monta (CostaVerde.hide_sign); sem bid, fica sempre (marquise, placa em pé).
	## Medidas da fonte do letreiro (Barlow Condensed Bold, 96 px): letra ~45 px, maiúscula ~67 px.
	var lines := [text]
	if max_lines >= 2 and text.length() > 18:
		var mid := int(text.length() * 0.5)
		var best := -1
		for i in text.length():
			if text[i] == " " and (best < 0 or absi(i - mid) < absi(best - mid)):
				best = i
		if best > 0:
			lines = [text.substr(0, best), text.substr(best + 1)]
	var longest := 1
	for ln: String in lines:
		longest = maxi(longest, ln.length())
	var nl := lines.size()
	var ps := 0.42 * ph / float(nl) / 67.0
	var pw := clampf(float(longest) * 45.0 * ps + 0.8, minf(2.4, max_w), max_w)
	ps = minf(ps, (pw - 0.5) / (float(longest) * 45.0))
	var st := float(S_PLAIN if bid >= 0 else S_PLAIN + KEEP)
	facades.box(xf, Vector3(pw, ph, 0.16), bg, st, st, seed_v)
	var face := Transform3D(xf.basis, xf.origin + xf.basis * Vector3(0, 0, 0.085))
	signs.append([face, "\n".join(lines), fg, ps, bid])
	return pw


func _svc_roads(xf: Transform3D, w: float, d: float) -> Array:
	## Vias da célula e das vizinhas que a frente do prédio alcança (a calçada pode ser de lá).
	var out: Array = _cell_roads.duplicate()
	var seen := {}
	for rd: Dictionary in out:
		seen[int(rd["id"])] = true
	var r := maxf(w, d) * 0.5 + 14.0
	var o := xf.origin
	for kz in range(int(floor((o.z - r) / CELL)), int(floor((o.z + r) / CELL)) + 1):
		for kx in range(int(floor((o.x - r) / CELL)), int(floor((o.x + r) / CELL)) + 1):
			if kx == cx and kz == cz:
				continue
			for rd: Dictionary in data.roads_in_cell(kx, kz):
				if not seen.has(int(rd["id"])):
					seen[int(rd["id"])] = true
					out.append(rd)
	# A frente só avança até a borda do passeio. Fora desta margem nenhuma
	# amostra pode interromper a marquise ou o recuo da construção.
	for rd: Dictionary in out:
		if rd.has("bb"):
			continue
		var pts: PackedVector3Array = rd.pts
		if pts.is_empty():
			continue
		var box := Rect2(pts[0].x, pts[0].z, 0.0, 0.0)
		for p in pts:
			box = box.expand(Vector2(p.x, p.z))
		rd["bb"] = box.grow(float(rd.hw) + 4.0)
	return out


func _curb_gap(p2: Vector2, roads: Array) -> Vector2:
	## Distância de p2 até a beira do leito da via mais perto (x) e a calçada dessa via (y). Túnel não conta.
	var best := Vector2(INF, 0.0)
	for rd: Dictionary in roads:
		if rd.has("bb") and not (rd["bb"] as Rect2).has_point(p2):
			continue
		var rp: PackedVector3Array = rd["pts"]
		var rf: PackedByteArray = rd["flags"]
		var hw := float(rd["hw"])
		for k in rp.size() - 1:
			if rf[k] & rf[k + 1] & WorldData.V_TUNNEL:
				continue
			var q := Geometry2D.get_closest_point_to_segment(p2, Vector2(rp[k].x, rp[k].z), Vector2(rp[k + 1].x, rp[k + 1].z))
			var g := q.distance_to(p2) - hw
			if g < best.x:
				best = Vector2(g, float(WorldData.SIDEWALK[int(rd["cls"])]))
	return best


func _front_reach(xf: Transform3D, xs: Array, z0: float, max_t: float, lot: bool, own: Vector2, roads: Array) -> float:
	## Quanto dá para avançar da fachada (z0) para fora sem sair do lote (lot: antes da calçada) ou,
	## na marquise, sem chegar a 1,3 m do meio-fio; e sem entrar em outro prédio.
	var t := 0.0
	while t + 0.25 <= max_t + 0.001:
		var nt := t + 0.25
		for x: float in xs:
			var p := xf * Vector3(x, 0, z0 + nt)
			var p2 := Vector2(p.x, p.z)
			var g := _curb_gap(p2, roads)
			if g.x < (g.y + 0.3 if lot else 1.3):
				return t
			if _inside_building(p, 0.3, own):
				return t
		t = nt
	return t


func _svc(col: Color) -> Color:
	## Cor da parede: a do uso, se o prédio em montagem for de serviço com cor própria.
	return Color(_svc_col) if _svc_col != "" else col


func _body(xf: Transform3D, w: float, d: float, h: float, col: Color, style: int, seed_v: float, fh: float, ground: float, front := -1, ground_floor := 0.0) -> void:
	## Corpo do prédio. UV2.y leva a altura do andar (parte inteira ×10) e a semente (fração).
	if _svc_front >= 0 and front >= 0:
		front = _svc_front + FRONT
	if front == S_SHOP + FRONT:
		_storefront(xf, d, seed_v)
	var fhv := floorf(fh * 10.0) + seed_v
	if ground_floor > 0.0:
		fhv = floorf(fh * 10.0) + seed_v
	var bx := xf * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0))
	facades.box(bx, Vector3(w, h, d), col, style, S_LAJE, fhv, xf.origin.y, true, front)


func _storefront(xf: Transform3D, depth: float, seed_v: float) -> void:
	# A fonte fica fora da caixa, abaixo do toldo e acima dos pedestres.
	var light := xf * Vector3(0.0, 2.48, depth * 0.5 + 0.85)
	storefronts.append(Vector4(light.x, light.y, light.z, seed_v))


func _flat_roof(xf: Transform3D, w: float, d: float, h: float, col: Color, seed_v: float, pal: int, big := false) -> void:
	var top := xf * Transform3D(Basis.IDENTITY, Vector3(0, h, 0))
	var t := 0.22
	var ph := 0.9
	# platibanda
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, ph * 0.5, d * 0.5 - t * 0.5)), Vector3(w, ph, t), col, S_PLAIN, S_LAJE, seed_v)
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, ph * 0.5, -d * 0.5 + t * 0.5)), Vector3(w, ph, t), col, S_PLAIN, S_LAJE, seed_v)
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(w * 0.5 - t * 0.5, ph * 0.5, 0)), Vector3(t, ph, d - 2 * t), col, S_PLAIN, S_LAJE, seed_v)
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + t * 0.5, ph * 0.5, 0)), Vector3(t, ph, d - 2 * t), col, S_PLAIN, S_LAJE, seed_v)
	if big and w > 10.0 and d > 10.0:
		# casa de máquinas e caixa d'água
		facades.box(top * Transform3D(Basis.IDENTITY, Vector3(w * 0.15, 1.6, -d * 0.1)), Vector3(minf(6.0, w * 0.35), 3.2, minf(5.0, d * 0.3)), col.darkened(0.06), S_PLAIN, S_LAJE, seed_v)
	if pal % 4 == 1 and w > 5.0:
		# ar-condicionado
		facades.box(top * Transform3D(Basis.IDENTITY, Vector3(-w * 0.25, 0.45, d * 0.2)), Vector3(0.9, 0.7, 0.6), Color("#e5e5e2"), S_PLAIN, S_PLAIN, seed_v)
	if pal % 6 == 2 and w > 5.0:
		structs.cyl(top * Vector3(-w * 0.2, 0.0, -d * 0.2), 0.7, 1.1, 10, Color("#2f6fb0"), Vector2(S_PLAIN, 30.0 + seed_v))


func _tower(xf: Transform3D, w: float, d: float, floors: int, col: Color, seed_v: float, floor_y: float, pal: int) -> float:
	## Torre: embasamento de lojas de dois andares (quando o lote dá), corpo de vidro, recuo nos
	## andares de cima das mais altas e coroa com casa de máquinas. Devolve a altura do topo.
	var fh := 3.4
	var w0 := w
	var d0 := d
	var body_h := floors * fh + 2.0
	var top_h := body_h
	if floors >= 14 and w >= 16.0 and d >= 16.0:
		# recuo: o terço de cima fica mais estreito, com uma laje marcando a virada
		var low_h := floorf(floors * 0.7) * fh + 2.0
		_body(xf, w, d, low_h, col, S_GLASS, seed_v, fh, floor_y, S_GLASS + FRONT, 5.0)
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, low_h + 0.25, 0)), Vector3(w + 0.4, 0.5, d + 0.4), col.lightened(0.25), S_PLAIN, S_LAJE, seed_v)
		var k := 0.8 if pal % 2 == 0 else 0.72
		var up := xf * Transform3D(Basis.IDENTITY, Vector3(0, low_h, 0))
		facades.box(up * Transform3D(Basis.IDENTITY, Vector3(0, (body_h - low_h) * 0.5, 0)), Vector3(w * k, body_h - low_h, d * k), col, S_GLASS, S_LAJE, floorf(fh * 10.0) + seed_v, floor_y, true, S_GLASS)
		w *= k
		d *= k
	else:
		_body(xf, w, d, body_h, col, S_GLASS, seed_v, fh, floor_y, S_GLASS + FRONT, 5.0)
	if floors >= 6 and w0 >= 14.0 and d0 >= 14.0:
		# embasamento: dois andares de loja um pouco mais largos que a torre, em pedra
		var stone := _pick(["#8f877c", "#6e6a64", "#a49a8a", "#55524e"], pal)
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)), Vector3(w0 + 1.4, 7.2, d0 + 1.4), stone, S_STONE, S_LAJE, seed_v, floor_y, true, S_SHOP + FRONT)
		_storefront(xf, d0 + 1.4, seed_v)
	# coroa: casa de máquinas recuada e, em algumas, um mastro
	var top := xf * Transform3D(Basis.IDENTITY, Vector3(0, top_h, 0))
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, 0.45, 0)), Vector3(w + 0.3, 0.9, d + 0.3), col.darkened(0.2), S_PLAIN, S_LAJE, seed_v)
	facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 0)), Vector3(w * 0.62, 6.0, d * 0.62), col.darkened(0.15), S_GRID, S_LAJE, seed_v)
	top_h += 6.0
	if pal % 3 == 0 and floors >= 18:
		structs.cyl(top * Vector3(0, 6.0, 0), 0.18, 9.0, 6, Color("#d9d9d6"), Vector2(S_PLAIN, 30.0 + seed_v), false)
	return top_h


func _balconies(xf: Transform3D, w: float, d: float, floors: int, col: Color, seed_v: float) -> void:
	var bw := w * 0.72
	for f in range(1, floors):
		var y := 4.0 + (f - 1) * FH + 0.02
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, y, d * 0.5 + 0.65)), Vector3(bw, 0.16, 1.3), col.lightened(0.1), S_PLAIN, S_LAJE, seed_v)
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, y + 0.55, d * 0.5 + 1.28)), Vector3(bw, 0.95, 0.06), Color("#cfd8dc"), S_GLASS, S_PLAIN, seed_v)


func _front_wall(xf: Transform3D, w: float, d: float, col: Color, seed_v: float, dist := 2.2) -> void:
	var wx := w + 1.0
	# Recuar a frente quando a nova ligação encosta no lote. O muro lateral
	# também precisa de recuo, inclusive nas esquinas oblíquas.
	var left := xf * Vector3(-wx * 0.5, 0, d * 0.5)
	var right := xf * Vector3(wx * 0.5, 0, d * 0.5)
	while dist > 0.4:
		var extend := xf.basis.z * dist
		if not _other_road_near(left + extend, right + extend, -1, 0.2, true) and not _other_road_near(left, left + extend, -1, 0.2, true) and not _other_road_near(right, right + extend, -1, 0.2, true):
			break
		dist *= 0.5
	if dist <= 0.4:
		return
	var z := d * 0.5 + dist
	facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0.95, z)), Vector3(wx, 1.9, 0.2), col, S_MURO, S_PLAIN, seed_v, xf.origin.y, true, S_MURO + FRONT)
	for s: float in [-1.0, 1.0]:
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(s * wx * 0.5, 0.95, d * 0.5 + dist * 0.5)), Vector3(0.2, 1.9, dist), col, S_MURO, S_PLAIN, seed_v)


func _veranda(xf: Transform3D, w: float, d: float, col: Color, seed_v: float) -> void:
	facades.box(xf * Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(0, 2.9, d * 0.5 + 1.3)), Vector3(w, 0.12, 2.6), Color("#a65233"), S_TELHA, S_TELHA, seed_v)
	for s: float in [-0.45, 0.0, 0.45]:
		structs.cyl(xf * Vector3(w * s, 0, d * 0.5 + 2.3), 0.1, 2.6, 6, Color("#6e5039"), Vector2(S_PLAIN, 30.0 + seed_v), false)


const BRICKS := ["#b5653f", "#a95b39", "#c27147", "#9f5636", "#b8704c", "#ad6a48"]
const FIBRO := ["#a9aca7", "#9a9e9b", "#b4b2aa", "#8a8f91", "#a65233"]


func _barraco(xf: Transform3D, w: float, d: float, floors: int, pal: int, seed_v: float, floor_y: float) -> float:
	## Casa de morro. Tijolo baiano aparente na maior parte (às vezes só o térreo rebocado e
	## pintado), laje de concreto marcando cada andar, puxadinho que avança sobre o beco e, em
	## cima, o que se vê de verdade numa laje: caixa d'água, vergalhão esperando o próximo andar,
	## varal, antena, churrasqueira, quartinho de meia-água; ou telhado de fibrocimento.
	var r := RandomNumberGenerator.new()
	r.seed = (pal * 7919) ^ (int(absf(xf.origin.x) * 10.0) * 31 + int(absf(xf.origin.z) * 10.0))
	var brick := _pick(BRICKS, r.randi())
	var finish := r.randi() % 10
	var paint := _pick(VIVID, r.randi()) if r.randf() < 0.6 else _pick(PASTEL, r.randi())
	var cement := Color("#a9a49a")
	var slab := Color("#8f8b84")
	var y := 0.0
	var ww := w
	var dd := d
	var shift := Vector3.ZERO
	for f in floors:
		var col := brick
		var st := S_BRICK
		if finish >= 7 or (finish >= 4 and f == 0):
			col = paint if finish != 9 else cement
			st = S_PLASTER
			if finish == 8 and f > 0 and r.randf() < 0.5:
				col = _pick(PASTEL, r.randi())
		if f > 0:
			# puxadinho: o andar de cima avança um pouco sobre a frente
			if r.randf() < 0.35:
				var ext := r.randf_range(0.4, 0.9)
				dd = d + ext
				shift = Vector3(r.randf_range(-0.12, 0.12), 0, ext * 0.5)
			else:
				dd = d
				shift = Vector3(r.randf_range(-0.12, 0.12), 0, r.randf_range(-0.12, 0.12))
			ww = maxf(3.0, w + r.randf_range(-0.4, 0.15))
		var fxf := xf * Transform3D(Basis.IDENTITY, Vector3(0, y + 1.4, 0) + shift)
		facades.box(fxf, Vector3(ww, 2.8, dd), col, st, S_LAJE, seed_v + f * 0.01, floor_y, true, st + FRONT)
		y += 2.8
		# borda da laje: a faixa de concreto entre um andar e outro
		facades.box(xf * Transform3D(Basis.IDENTITY, Vector3(0, y + 0.07, 0) + shift), Vector3(ww + 0.12, 0.16, dd + 0.12), slab, S_PLAIN, S_LAJE, seed_v + f * 0.01, floor_y)
		y += 0.16
	var top := xf * Transform3D(Basis.IDENTITY, Vector3(0, y, 0) + shift)
	var total := y
	var roof := r.randi() % 10
	if roof >= 7:
		# meia-água de fibrocimento (ou de telha) cobrindo a laje toda
		var fall := 0.45 + ww * 0.05
		var rc := _pick(FIBRO, r.randi())
		var rs := S_TELHA if rc == Color("#a65233") else S_ZINCO
		var tilt := atan2(fall, dd)
		facades.box(top * Transform3D(Basis(Vector3.RIGHT, tilt), Vector3(0, 0.35 + fall * 0.5, 0)), Vector3(ww + 0.5, 0.06, dd + 0.6), rc, rs, rs, seed_v)
		# oitão de tijolo fechando o triângulo dos lados
		for sx: float in [-1.0, 1.0]:
			facades.box(top * Transform3D(Basis.IDENTITY, Vector3(sx * (ww * 0.5 - 0.07), 0.2 + fall * 0.25, 0)), Vector3(0.14, 0.4 + fall * 0.5, dd - 0.3), brick, S_BRICK, S_LAJE, seed_v)
		return total + 0.4 + fall
	# laje aberta
	var hx := ww * 0.5
	var hz := dd * 0.5
	if r.randf() < 0.5:
		# mureta de tijolo em dois ou três lados
		var sides := [0, 1, 2, 3]
		var skip: int = r.randi() % 4
		for k: int in sides:
			if k == skip and r.randf() < 0.7:
				continue
			var mh := r.randf_range(0.5, 1.0)
			match k:
				0: facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, mh * 0.5, hz - 0.07)), Vector3(ww, mh, 0.14), brick, S_BRICK, S_LAJE, seed_v)
				1: facades.box(top * Transform3D(Basis.IDENTITY, Vector3(0, mh * 0.5, -hz + 0.07)), Vector3(ww, mh, 0.14), brick, S_BRICK, S_LAJE, seed_v)
				2: facades.box(top * Transform3D(Basis.IDENTITY, Vector3(hx - 0.07, mh * 0.5, 0)), Vector3(0.14, mh, dd - 0.28), brick, S_BRICK, S_LAJE, seed_v)
				3: facades.box(top * Transform3D(Basis.IDENTITY, Vector3(-hx + 0.07, mh * 0.5, 0)), Vector3(0.14, mh, dd - 0.28), brick, S_BRICK, S_LAJE, seed_v)
	var corner := Vector3(hx * 0.55 * (1.0 if r.randf() < 0.5 else -1.0), 0, -hz * 0.5)
	if floors < 5 and r.randf() < 0.25 and ww > 3.8 and dd > 4.6:
		# quartinho na laje, nos fundos, com meia-água
		var qw := ww * r.randf_range(0.45, 0.6)
		var qd := dd * r.randf_range(0.4, 0.55)
		var qx := (hx - qw * 0.5) * (1.0 if r.randf() < 0.5 else -1.0)
		var qz := -hz + qd * 0.5
		facades.box(top * Transform3D(Basis.IDENTITY, Vector3(qx, 1.2, qz)), Vector3(qw, 2.4, qd), brick, S_BRICK, S_LAJE, seed_v + 0.5, floor_y, true, S_BRICK + FRONT)
		var rc2 := _pick(FIBRO, r.randi())
		facades.box(top * Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(qx, 2.55, qz)), Vector3(qw + 0.3, 0.05, qd + 0.4), rc2, S_ZINCO, S_ZINCO, seed_v)
		total += 2.7
		corner = Vector3(-qx * 0.6, 0, hz * 0.35)
	if r.randf() < 0.78:
		# caixa d'água azul de fibra, às vezes em cima de uma base de tijolo
		var base_h := 0.0
		if r.randf() < 0.3:
			base_h = 0.6
			facades.box(top * Transform3D(Basis.IDENTITY, corner + Vector3(0, 0.3, 0)), Vector3(1.3, 0.6, 1.3), brick, S_BRICK, S_LAJE, seed_v)
		var tr := r.randf_range(0.5, 0.68)
		var tank := top * (corner + Vector3(0, base_h, 0))
		structs.cyl(tank, tr, tr * 1.25, 12, Color("#2f6fb0"), Vector2(S_PLAIN, 30.0 + seed_v))
		structs.cyl(tank + Vector3(0, tr * 1.25, 0), tr * 0.82, 0.12, 12, Color("#24578c"), Vector2(S_PLAIN, 30.0 + seed_v))
		# cano descendo pela parede
		structs.cyl(top * Vector3(corner.x, -y + 0.3, -hz - 0.05), 0.035, y - 0.2, 5, Color("#e9e6dc"), Vector2(S_PLAIN, 30.0), false)
	if r.randf() < 0.4:
		# vergalhão nas quinas: o próximo andar já está prometido
		for c: Vector3 in [Vector3(hx - 0.12, 0, hz - 0.12), Vector3(-hx + 0.12, 0, hz - 0.12), Vector3(hx - 0.12, 0, -hz + 0.12), Vector3(-hx + 0.12, 0, -hz + 0.12)]:
			for k in 2:
				var vp := top * (c + Vector3(0.08 * k, 0, 0))
				structs.cyl(vp, 0.022, r.randf_range(0.7, 1.3), 4, Color("#6b3f2a"), Vector2(S_PLAIN, 30.0), false)
	if r.randf() < 0.45:
		# varal na laje
		var a := top * Vector3(-hx + 0.4, 0, hz * 0.3)
		var b := top * Vector3(hx - 0.4, 0, hz * 0.3)
		structs.cyl(a, 0.03, 1.7, 4, Color("#7d7f80"), Vector2(S_PLAIN, 30.0), false)
		structs.cyl(b, 0.03, 1.7, 4, Color("#7d7f80"), Vector2(S_PLAIN, 30.0), false)
		var la := a + Vector3(0, 1.65, 0)
		var lb := b + Vector3(0, 1.6, 0)
		_wire_seg(la, lb, Color("#3a3c40"), 0.08)
		var cloth := [Color("#c23b3b"), Color("#2f6ea8"), Color("#e6d27a"), Color("#f4f1ea"), Color("#3d7a52"), Color("#e98fb0"), Color("#222326")]
		var pieces := mini(6, maxi(2, int((ww - 0.8) / 0.6)))
		for i in pieces:
			var t := (float(i) + 0.5) / float(pieces)
			var cp := la.lerp(lb, t) + Vector3(0, -0.3 - 0.05 * sin(t * PI), 0)
			facades.box(Transform3D(xf.basis, cp), Vector3(r.randf_range(0.3, 0.55), r.randf_range(0.35, 0.7), 0.02), cloth[r.randi() % cloth.size()], S_PLAIN, S_PLAIN, seed_v, floor_y)
	if r.randf() < 0.22:
		# antena parabólica num cano
		var ap := top * Vector3(-corner.x, 0, hz - 0.5)
		structs.cyl(ap, 0.03, 1.1, 4, Color("#9a9c9e"), Vector2(S_PLAIN, 30.0), false)
		var dish := Transform3D(xf.basis * Basis(Vector3.RIGHT, -0.7), ap + Vector3(0, 1.15, 0))
		facades.box(dish, Vector3(0.75, 0.75, 0.04), Color("#dcdcd8"), S_PLAIN, S_PLAIN, seed_v)
	if r.randf() < 0.12 and ww > 4.0:
		# churrasqueira de tijolo com chaminé
		var cp := Vector3(hx - 0.7, 0, -hz + 0.6)
		facades.box(top * Transform3D(Basis.IDENTITY, cp + Vector3(0, 0.5, 0)), Vector3(1.0, 1.0, 0.6), brick, S_BRICK, S_LAJE, seed_v)
		facades.box(top * Transform3D(Basis.IDENTITY, cp + Vector3(0, 1.45, -0.1)), Vector3(0.32, 0.9, 0.32), brick, S_BRICK, S_LAJE, seed_v)
	return total


func _wire_seg(a: Vector3, b: Vector3, col: Color, sag: float, thick := 0.025) -> void:
	## Fio com barriga, em dois trechos; duas fitas cruzadas para aparecer de qualquer ângulo.
	var mid := a.lerp(b, 0.5) + Vector3(0, -sag, 0)
	for pair: Array in [[a, mid], [mid, b]]:
		var p: Vector3 = pair[0]
		var q: Vector3 = pair[1]
		var dir := q - p
		if dir.length_squared() < 1e-4:
			continue
		var side := Vector3(-dir.z, 0, dir.x).normalized() * thick
		var up := dir.cross(side).normalized() * thick
		structs.quad(p - side, q - side, q + side, p + side, up.normalized(), col, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))
		structs.quad(p - up, q - up, q + up, p + up, side.normalized(), col, Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(S_PLAIN, 30.0))


func _stilts(xf: Transform3D, w: float, d: float, floor_y: float) -> void:
	for sx: float in [-0.42, 0.0, 0.42]:
		for sz: float in [-0.42, 0.42]:
			var p := xf * Vector3(w * sx, 0, d * sz)
			var gy := _ground(p.x, p.z) - 1.0
			if floor_y - gy > 0.2:
				structs.cyl(Vector3(p.x, gy, p.z), 0.11, floor_y - gy, 6, Color("#5b4636"), Vector2(S_PLAIN, 30.0))


func _stadium(xf: Transform3D, w: float, d: float, seed_v: float) -> void:
	var seg := 40
	var a0 := w * 0.5
	var b0 := d * 0.5
	var wall := Color("#d9d6cf")
	for k in seg:
		var t0 := TAU * k / seg
		var t1 := TAU * (k + 1) / seg
		var o0 := xf * Vector3(cos(t0) * a0, 0, sin(t0) * b0)
		var o1 := xf * Vector3(cos(t1) * a0, 0, sin(t1) * b0)
		var i0 := xf * Vector3(cos(t0) * a0 * 0.72, 0, sin(t0) * b0 * 0.66)
		var i1 := xf * Vector3(cos(t1) * a0 * 0.72, 0, sin(t1) * b0 * 0.66)
		var out_n := ((o0 + o1) * 0.5 - xf.origin)
		out_n.y = 0
		out_n = out_n.normalized()
		facades.quad(o0, o1, o1 + Vector3(0, 22, 0), o0 + Vector3(0, 22, 0), out_n, wall, Vector2(0, 0), Vector2(1, 0), Vector2(1, 22), Vector2(0, 22), Vector2(S_GRID, 40.0 + seed_v))
		var up_n := (out_n * -0.6 + Vector3(0, 1, 0)).normalized()
		facades.quad(i0 + Vector3(0, 3.0, 0), i1 + Vector3(0, 3.0, 0), o1 + Vector3(0, 22, 0), o0 + Vector3(0, 22, 0), up_n, Color("#5a6f8a") if k % 2 == 0 else Color("#4f647e"),
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 24), Vector2(0, 24), Vector2(S_SEATS, seed_v))
		facades.quad(i0, i1, i1 + Vector3(0, 3.0, 0), i0 + Vector3(0, 3.0, 0), -out_n, wall, Vector2(0, 0), Vector2(1, 0), Vector2(1, 3), Vector2(0, 3), Vector2(S_PLAIN, seed_v))
	# campo
	var fw := minf(a0 * 1.2, 105.0)
	var fd := minf(b0 * 1.1, 68.0)
	facades.quad(xf * Vector3(-fw * 0.5, 0.08, -fd * 0.5), xf * Vector3(fw * 0.5, 0.08, -fd * 0.5), xf * Vector3(fw * 0.5, 0.08, fd * 0.5), xf * Vector3(-fw * 0.5, 0.08, fd * 0.5), Vector3.UP, Color("#3f8a3a"),
		Vector2(-fw * 0.5, -fd * 0.5), Vector2(fw * 0.5, -fd * 0.5), Vector2(fw * 0.5, fd * 0.5), Vector2(-fw * 0.5, fd * 0.5), Vector2(S_FIELD, seed_v))


# ------------------------------------------------------------------ praças, campos, cemitérios

func _strip(a: Vector3, b: Vector3, width: float, col: Color, style: int, seed_v: float, lift := 0.07) -> void:
	## Faixa de piso que acompanha o chão (caminho de praça, calçada interna), em pedaços de 4 m.
	var len := Vector2(b.x - a.x, b.z - a.z).length()
	if len < 0.5:
		return
	var dir := Vector3(b.x - a.x, 0, b.z - a.z) / len
	var nn := Vector3(-dir.z, 0, dir.x) * (width * 0.5)
	var segs := maxi(1, int(ceil(len / 4.0)))
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	for k in segs + 1:
		var p := a + dir * (len * k / segs)
		var l := p - nn
		var r := p + nn
		l.y = _ground(l.x, l.z) + lift
		r.y = _ground(r.x, r.z) + lift
		if k > 0:
			facades.quad(prev_l, prev_r, r, l, Vector3.UP, col, Vector2(0, 0), Vector2(width, 0), Vector2(width, 4), Vector2(0, 4), Vector2(style, seed_v))
		prev_l = l
		prev_r = r
		_occ_mark(p.x, p.z)
		_occ_mark(l.x, l.z)
		_occ_mark(r.x, r.z)


func _fence(a: Vector3, b: Vector3, height: float, thick: float, col: Color, style: int, seed_v: float, solid := true) -> void:
	## Muro (ou mureta) em lances de até 5 m, cada um nivelado no seu trecho de chão.
	var len := Vector2(b.x - a.x, b.z - a.z).length()
	if len < 0.5:
		return
	var segs := maxi(1, int(ceil(len / 5.0)))
	var ang := atan2(b.x - a.x, b.z - a.z)
	var basis := Basis(Vector3.UP, ang)
	for k in segs:
		var p0 := a.lerp(b, float(k) / segs)
		var p1 := a.lerp(b, float(k + 1) / segs)
		if _other_road_near(p0, p1, -1, thick * 0.5 + 0.2, true):
			continue
		var m := (p0 + p1) * 0.5
		var g0 := minf(_ground(p0.x, p0.z), _ground(p1.x, p1.z))
		var g1 := maxf(_ground(p0.x, p0.z), _ground(p1.x, p1.z))
		var hh := g1 - g0 + height
		var xf := Transform3D(basis, Vector3(m.x, g0 + hh * 0.5 - 0.1, m.z))
		var size := Vector3(thick, hh + 0.2, len / segs + 0.05)
		facades.box(xf, size, col, style, S_PLAIN, seed_v, g0)
		if solid:
			boxes.append([xf, size])


func _area(a: Dictionary) -> void:
	if LUGARES.area(self, a):
		return
	var tipo := String(a["tipo"])
	var x: float = a["x"]
	var z: float = a["z"]
	var w: float = a["w"]
	var d: float = a["d"]
	var basis := Basis(Vector3.UP, float(a["rot"]))
	var seed_v := fmod(float(int(a["id"])) * 0.6180339, 1.0) * 0.98
	var pick := int(a["id"])
	var origin := Vector3(x, _ground(x, z), z)
	var xf := Transform3D(basis, origin)
	var hw := w * 0.5
	var hd := d * 0.5
	var corners: Array[Vector3] = [xf * Vector3(-hw, 0, -hd), xf * Vector3(hw, 0, -hd), xf * Vector3(hw, 0, hd), xf * Vector3(-hw, 0, hd)]
	match tipo:
		"praca":
			var stone := Color("#d8d2c4")
			# calçada em volta, dois caminhos em cruz e dois em diagonal
			for k in 4:
				_strip(corners[k], corners[(k + 1) % 4], 2.4, stone, S_PLAIN, seed_v)
			_strip(xf * Vector3(-hw, 0, 0), xf * Vector3(hw, 0, 0), 2.2, stone, S_PLAIN, seed_v)
			_strip(xf * Vector3(0, 0, -hd), xf * Vector3(0, 0, hd), 2.2, stone, S_PLAIN, seed_v)
			if w > 40.0:
				_strip(corners[0], corners[2], 1.8, stone, S_PLAIN, seed_v)
				_strip(corners[1], corners[3], 1.8, stone, S_PLAIN, seed_v)
			var gy := origin.y
			if w < 34.0:
				# pracinha de comunidade: só o cruzeiro e os bancos
				facades.box(Transform3D(basis, Vector3(x, gy + 0.3, z)), Vector3(1.6, 0.6, 1.6), Color("#bdb7aa"), S_PLAIN, S_PLAIN, seed_v, gy)
				facades.box(Transform3D(basis, Vector3(x, gy + 2.1, z)), Vector3(0.2, 3.0, 0.2), Color("#e9e6de"), S_PLAIN, S_PLAIN, seed_v, gy)
				facades.box(Transform3D(basis, Vector3(x, gy + 2.9, z)), Vector3(1.3, 0.2, 0.2), Color("#e9e6de"), S_PLAIN, S_PLAIN, seed_v, gy)
			elif pick % 3 == 0:
				# coreto
				structs.cyl(Vector3(x, gy - 0.3, z), 3.6, 1.2, 8, Color("#cfc9bb"), Vector2(S_PLAIN, 30.0 + seed_v))
				for k in 8:
					var ang := TAU * k / 8.0
					structs.cyl(Vector3(x + cos(ang) * 3.2, gy + 0.9, z + sin(ang) * 3.2), 0.09, 2.7, 6, Color("#2f4f3a"), Vector2(S_PLAIN, 30.0 + seed_v), false)
				facades.gable(Transform3D(basis, Vector3(x, gy + 3.6, z)), 7.6, 7.6, 1.5, 0.4, Color("#8f4a2f"), S_TELHA, seed_v, true)
				boxes.append([Transform3D(basis, Vector3(x, gy + 0.3, z)), Vector3(6.4, 1.2, 6.4)])
			elif pick % 3 == 1:
				# chafariz
				structs.cyl(Vector3(x, gy - 0.3, z), 4.2, 0.85, 14, Color("#c9c4b8"), Vector2(S_PLAIN, 30.0 + seed_v))
				structs.cyl(Vector3(x, gy + 0.5, z), 3.8, 0.08, 14, Color("#3aa6c9"), Vector2(S_POOL, 30.0 + seed_v))
				structs.cyl(Vector3(x, gy + 0.5, z), 0.5, 1.9, 8, Color("#c9c4b8"), Vector2(S_PLAIN, 30.0 + seed_v))
				structs.cyl(Vector3(x, gy + 2.3, z), 1.2, 0.18, 10, Color("#c9c4b8"), Vector2(S_PLAIN, 30.0 + seed_v))
				boxes.append([Transform3D(basis, Vector3(x, gy + 0.3, z)), Vector3(7.6, 1.2, 7.6)])
			else:
				# monumento: pedestal e obelisco
				facades.box(Transform3D(basis, Vector3(x, gy + 0.6, z)), Vector3(2.6, 1.6, 2.6), Color("#b9b3a6"), S_STONE, S_PLAIN, seed_v, gy)
				facades.box(Transform3D(basis, Vector3(x, gy + 4.2, z)), Vector3(0.9, 5.6, 0.9), Color("#cfcac0"), S_STONE, S_PLAIN, seed_v, gy)
				boxes.append([Transform3D(basis, Vector3(x, gy + 1.0, z)), Vector3(2.6, 2.4, 2.6)])
			# bancos ao longo do caminho principal e postes nos cantos
			var nb := int(w / 9.0)
			for k in nb:
				var lx := -hw + 4.0 + (w - 8.0) * (k + 0.5) / nb
				if absf(lx) < 6.0:
					continue
				for s: float in [-1.0, 1.0]:
					var bp := xf * Vector3(lx, 0, s * 1.9)
					var by := _ground(bp.x, bp.z)
					facades.box(Transform3D(basis, Vector3(bp.x, by + 0.42, bp.z)), Vector3(1.7, 0.1, 0.5), Color("#7a5a3c"), S_WOOD, S_WOOD, seed_v)
					facades.box(Transform3D(basis, Vector3(bp.x, by + 0.2, bp.z)), Vector3(1.5, 0.4, 0.12), Color("#55595c"), S_PLAIN, S_PLAIN, seed_v)
					var back := xf.basis * Vector3(0, 0, s * 0.24)
					facades.box(Transform3D(basis, Vector3(bp.x + back.x, by + 0.72, bp.z + back.z)), Vector3(1.7, 0.4, 0.07), Color("#7a5a3c"), S_WOOD, S_WOOD, seed_v)
			for k in 4:
				var lp: Vector3 = corners[k].lerp(origin, 0.28)
				if _on_other_road(Vector2(lp.x, lp.z), -1, 0.5):
					continue
				lamps.append(Transform3D(Basis(Vector3.UP, float(a["rot"]) + k * PI * 0.5), Vector3(lp.x, _ground(lp.x, lp.z) + 0.1, lp.z)))
				lights.append(Vector3(lp.x, _ground(lp.x, lp.z) + 6.4, lp.z))
				glows.append(Vector3(lp.x, _ground(lp.x, lp.z), lp.z))
			_praca_kit(a, xf, hw, hd, seed_v)
		"campo_terra", "campo_grama":
			var grass := tipo == "campo_grama"
			var gmin := 1e9
			var gmax := -1e9
			for c: Vector3 in corners:
				var gh := _ground(c.x, c.z)
				gmin = minf(gmin, gh)
				gmax = maxf(gmax, gh)
			gmax = maxf(gmax, origin.y)
			var top := gmax + 0.1
			var th := top - gmin + 0.5
			# platô nivelado (o campo é plano mesmo em terreno torto)
			facades.box(Transform3D(basis, Vector3(x, top - th * 0.5, z)), Vector3(w, th, d), Color("#3f8a3a") if grass else Color("#b98f63"), S_PLAIN, S_FIELD if grass else S_PLAIN, seed_v, gmin, true)
			boxes.append([Transform3D(basis, Vector3(x, top - th * 0.5, z)), Vector3(w, th, d)])
			var white := Color("#f2f2ee")
			if not grass:
				# marcação a cal, já meio apagada
				for s: float in [-1.0, 1.0]:
					facades.box(Transform3D(basis, xf * Vector3(0, 0, s * (hd - 1.5)) + Vector3(0, top - origin.y + 0.02, 0)), Vector3(w - 3.0, 0.03, 0.14), Color("#e4dccb"), S_PLAIN, S_PLAIN, seed_v)
					facades.box(Transform3D(basis, xf * Vector3(s * (hw - 1.5), 0, 0) + Vector3(0, top - origin.y + 0.02, 0)), Vector3(0.14, 0.03, d - 3.0), Color("#e4dccb"), S_PLAIN, S_PLAIN, seed_v)
				facades.box(Transform3D(basis, Vector3(x, top + 0.02, z)), Vector3(0.14, 0.03, d - 3.0), Color("#e4dccb"), S_PLAIN, S_PLAIN, seed_v)
			# traves
			var gw := minf(7.32, d * 0.3)
			for s: float in [-1.0, 1.0]:
				var gx := s * (hw - 1.6)
				for t: float in [-1.0, 1.0]:
					var gp := xf * Vector3(gx, 0, t * gw * 0.5)
					structs.cyl(Vector3(gp.x, top, gp.z), 0.06, 2.44, 6, white, Vector2(S_PLAIN, 30.0 + seed_v), false)
				var cb := xf * Vector3(gx, 0, 0)
				facades.box(Transform3D(basis, Vector3(cb.x, top + 2.44, cb.z)), Vector3(0.12, 0.12, gw + 0.12), white, S_PLAIN, S_PLAIN, seed_v)
			if grass:
				# arquibancada pequena e alambrado baixo
				var ap := xf * Vector3(0, 0, -hd - 2.2)
				for k in 3:
					var sp := xf * Vector3(0, 0, -hd - 1.2 - k * 0.9)
					facades.box(Transform3D(basis, Vector3(sp.x, top + 0.25 + k * 0.45, sp.z)), Vector3(w * 0.5, 0.5 + k * 0.9, 0.9), Color("#c9c6bf"), S_PLAIN, S_SEATS, seed_v, gmin)
				boxes.append([Transform3D(basis, Vector3(ap.x, top + 0.7, ap.z)), Vector3(w * 0.5, 1.6, 2.8)])
		"cemiterio":
			var wall_col := Color("#e6e2d8")
			for k in 4:
				var p0: Vector3 = corners[k]
				var p1: Vector3 = corners[(k + 1) % 4]
				if k == 2:
					# portão no meio do lado da frente
					var m := (p0 + p1) * 0.5
					var dir := (p1 - p0).normalized()
					_fence(p0, m - dir * 3.0, 2.3, 0.3, wall_col, S_MURO, seed_v)
					_fence(m + dir * 3.0, p1, 2.3, 0.3, wall_col, S_MURO, seed_v)
					for s: float in [-1.0, 1.0]:
						var pp := m + dir * 3.0 * s
						facades.box(Transform3D(basis, Vector3(pp.x, _ground(pp.x, pp.z) + 1.7, pp.z)), Vector3(0.7, 3.6, 0.7), wall_col, S_PLAIN, S_PLAIN, seed_v, _ground(pp.x, pp.z))
				else:
					_fence(p0, p1, 2.3, 0.3, wall_col, S_MURO, seed_v)
			# alameda central e capela no fundo
			_strip(xf * Vector3(0, 0, hd), xf * Vector3(0, 0, -hd + 14.0), 4.0, Color("#cfc8b8"), S_PLAIN, seed_v)
			_strip(xf * Vector3(-hw + 3.0, 0, 0), xf * Vector3(hw - 3.0, 0, 0), 3.0, Color("#cfc8b8"), S_PLAIN, seed_v)
			var cp := xf * Vector3(0, 0, -hd + 9.0)
			var cy := _ground(cp.x, cp.z)
			var cxf := Transform3D(basis, Vector3(cp.x, cy, cp.z))
			facades.box(cxf * Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0)), Vector3(8.0, 4.8, 11.0), Color("#f1ece0"), S_PLASTER, S_LAJE, seed_v, cy, true, S_PLASTER + FRONT)
			facades.gable(cxf * Transform3D(Basis.IDENTITY, Vector3(0, 4.8, 0)), 8.0, 11.0, 2.4, 0.4, Color("#8f4a2f"), S_TELHA, seed_v)
			facades.box(cxf * Transform3D(Basis.IDENTITY, Vector3(0, 8.4, 5.0)), Vector3(0.18, 1.8, 0.18), Color("#f4f4f0"), S_PLAIN, S_PLAIN, seed_v)
			facades.box(cxf * Transform3D(Basis.IDENTITY, Vector3(0, 8.7, 5.0)), Vector3(0.9, 0.18, 0.18), Color("#f4f4f0"), S_PLAIN, S_PLAIN, seed_v)
			boxes.append([cxf * Transform3D(Basis.IDENTITY, Vector3(0, 2.4, 0)), Vector3(8.0, 4.8, 11.0)])
			# quadras de túmulos (gavetas e jazigos), com ciprestes nas alamedas
			var tomb_cols := [Color("#d9d6cf"), Color("#c4c0b6"), Color("#e9e6de"), Color("#aaa69c"), Color("#8f8c86")]
			var lx := -hw + 4.0
			var col_i := 0
			while lx < hw - 4.0:
				if absf(lx) < 3.6:
					lx += 3.2
					continue
				var lz := -hd + 20.0
				while lz < hd - 4.0:
					if absf(lz) > 2.8 and rng.randf() < 0.9:
						var tp := xf * Vector3(lx, 0, lz)
						var ty := _ground(tp.x, tp.z)
						var tall := rng.randf() < 0.14
						var tcol: Color = tomb_cols[rng.randi() % tomb_cols.size()]
						if tall:
							facades.box(Transform3D(basis, Vector3(tp.x, ty + 1.1, tp.z)), Vector3(1.9, 2.4, 2.6), tcol, S_STONE, S_PLAIN, seed_v, ty)
						else:
							facades.box(Transform3D(basis, Vector3(tp.x, ty + 0.28, tp.z)), Vector3(1.1, 0.7, 2.3), tcol, S_PLAIN, S_PLAIN, seed_v, ty)
							if rng.randf() < 0.55:
								var hp := xf * Vector3(lx, 0, lz - 1.0)
								facades.box(Transform3D(basis, Vector3(hp.x, ty + 1.05, hp.z)), Vector3(0.1, 0.9, 0.1), Color("#f0efe9"), S_PLAIN, S_PLAIN, seed_v)
								facades.box(Transform3D(basis, Vector3(hp.x, ty + 1.2, hp.z)), Vector3(0.5, 0.1, 0.1), Color("#f0efe9"), S_PLAIN, S_PLAIN, seed_v)
					lz += 4.4
				col_i += 1
				lx += 3.0 if col_i % 2 == 1 else 4.6
			var nt := int(d / 12.0)
			for k in nt:
				for s: float in [-1.0, 1.0]:
					var pp := xf * Vector3(s * 3.4, 0, -hd + 18.0 + k * 12.0)
					_plant("pinus", Vector3(pp.x, _ground(pp.x, pp.z), pp.z), rng.randf_range(0.5, 0.75))
		"escola":
			var wall_col := _pick(PASTEL, pick)
			for k in 4:
				var p0: Vector3 = corners[k]
				var p1: Vector3 = corners[(k + 1) % 4]
				if k == 2:
					var m := (p0 + p1) * 0.5
					var dir := (p1 - p0).normalized()
					_fence(p0, m - dir * 2.5, 2.2, 0.2, wall_col, S_MURO, seed_v)
					_fence(m + dir * 2.5, p1, 2.2, 0.2, wall_col, S_MURO, seed_v)
				else:
					_fence(p0, p1, 2.2, 0.2, wall_col, S_MURO, seed_v)
			# mastro da bandeira no pátio da frente
			var fp := xf * Vector3(-hw * 0.6, 0, hd - 5.0)
			structs.cyl(Vector3(fp.x, _ground(fp.x, fp.z), fp.z), 0.05, 7.0, 6, Color("#dcdcdc"), Vector2(S_PLAIN, 30.0 + seed_v))
		"rodoviaria":
			# pátio de manobra de asfalto em volta e as baias cobertas dos ônibus
			var asphalt := Color("#4b4d52")
			for k in 5:
				var lz := -hd + 4.0 + k * (d - 8.0) / 4.0
				if absf(lz) < 19.0:
					continue
				_strip(xf * Vector3(-hw + 2.0, 0, lz), xf * Vector3(hw - 2.0, 0, lz), 7.5, asphalt, S_PLAIN, seed_v)
			for s: float in [-1.0, 1.0]:
				_strip(xf * Vector3(s * (hw - 5.0), 0, -hd + 2.0), xf * Vector3(s * (hw - 5.0), 0, hd - 2.0), 8.0, asphalt, S_PLAIN, seed_v)
			var cover := xf * Vector3(0, 0, -22.0)
			var ry := _ground(cover.x, cover.z)
			facades.box(Transform3D(basis, Vector3(cover.x, ry + 4.6, cover.z)), Vector3(w * 0.7, 0.25, 9.0), Color("#d9dde0"), S_METAL, S_ZINCO, seed_v)
			for k in 7:
				var pp := xf * Vector3(-w * 0.33 + k * w * 0.11, 0, -22.0)
				structs.cyl(Vector3(pp.x, _ground(pp.x, pp.z), pp.z), 0.16, ry + 4.6 - _ground(pp.x, pp.z), 8, Color("#8a9096"), Vector2(S_PLAIN, 30.0 + seed_v), false)


# ------------------------------------------------------------------ plantas

# ------------------------------------------------------------------ praia

const UMBRELLA := ["#e74c3c", "#f4d03f", "#2e86c1", "#ffffff", "#27ae60", "#e67e22", "#8e44ad", "#16a085"]


func _beach(bp: Dictionary) -> void:
	## Um trecho de 24 m de praia: calçadão e postes atrás (na cidade), coqueiros, quiosque,
	## posto de salva-vidas, chuveiro, lixeira, rede de vôlei, guarda-sóis com cadeiras; na praia de
	## vila e de fora, canoas de pescador puxadas na areia e tronco trazido pelo mar.
	var r := RandomNumberGenerator.new()
	r.seed = hash(int(bp["praia"]) * 100003 + int(bp["i"]))
	var i := int(bp["i"])
	var p0 := Vector3(float(bp["x"]), 0, float(bp["z"]))
	var nn := Vector3(float(bp["nx"]), 0, float(bp["nz"]))
	var tt := Vector3(-nn.z, 0, nn.x)
	var w: float = bp["w"]
	var urb: bool = bp["urb"]
	var seed_v := fmod(float(i) * 0.6180339 + float(bp["praia"]) * 0.31, 1.0) * 0.98
	var face := atan2(-nn.x, -nn.z)        # de frente para o mar
	var basis := Basis(Vector3.UP, face)
	var at := func(dn: float, dt: float) -> Vector3:
		var q: Vector3 = p0 + nn * dn + tt * dt
		q.y = _ground(q.x, q.z)
		return q
	if urb:
		# calçadão de pedra portuguesa com meio-fio do lado da areia
		var nx: Variant = bp.get("next")
		if nx != null and bool(nx["urb"]):
			var q1 := Vector3(float(nx["x"]), 0, float(nx["z"])) + Vector3(float(nx["nx"]), 0, float(nx["nz"])) * float(nx["w"])
			var q0 := p0 + nn * w
			if q0.distance_to(q1) < 45.0:
				var n1 := Vector3(float(nx["nx"]), 0, float(nx["nz"]))
				_strip(q0 + nn * 3.0, q1 + n1 * 3.0, 6.0, Color("#ebe6da"), S_STONE, seed_v, 0.12)
				_fence(q0 + nn * 0.1, q1 + n1 * 0.1, 0.25, 0.3, Color("#cfc9bb"), S_PLAIN, seed_v, false)
		if i % 2 == 0:
			var lp: Vector3 = at.call(w + 5.4, 0.0)
			if not _on_other_road(Vector2(lp.x, lp.z), -1, 0.5):
				lamps.append(Transform3D(Basis(Vector3.UP, face + PI), lp + Vector3(0, 0.1, 0)))
				lights.append(lp + Vector3(0, 6.4, 0))
				glows.append(lp)
		if r.randf() < 0.75:
			_plant("coqueiro", at.call(w - 4.0, r.randf_range(-9.0, 9.0)), r.randf_range(0.85, 1.15))
		if i % 5 == 2:
			# chuveiro e lixeira
			var sp: Vector3 = at.call(w - 2.5, 4.0)
			structs.cyl(sp, 0.05, 2.3, 6, Color("#b8bec4"), Vector2(S_METAL, 30.0 + seed_v), false)
			facades.box(Transform3D(basis, sp + Vector3(0, 2.25, 0)), Vector3(0.12, 0.08, 0.5), Color("#b8bec4"), S_METAL, S_METAL, seed_v)
			facades.box(Transform3D(basis, sp + Vector3(0, 0.03, 0)), Vector3(1.2, 0.06, 1.2), Color("#d6d1c6"), S_PLAIN, S_PLAIN, seed_v)
			var lx: Vector3 = at.call(w - 1.0, -5.0)
			structs.cyl(lx, 0.28, 0.9, 8, Color("#2e7d4f"), Vector2(S_PLAIN, 30.0 + seed_v))
		if i % 8 == 4:
			_kiosk(at.call(w - 9.0, 0.0), basis, seed_v, r)
		elif i % 15 == 9:
			_lifeguard(at.call(w * 0.55, 0.0), basis, seed_v)
		elif i % 19 == 12 and w > 45.0:
			# rede de vôlei
			var c: Vector3 = at.call(w * 0.5, 0.0)
			for s: float in [-1.0, 1.0]:
				var pp: Vector3 = at.call(w * 0.5, s * 4.8)
				structs.cyl(pp, 0.05, 2.5, 6, Color("#e9e9e4"), Vector2(S_PLAIN, 30.0 + seed_v), false)
			facades.box(Transform3D(Basis(Vector3.UP, face + PI * 0.5), c + Vector3(0, 2.05, 0)), Vector3(9.4, 0.9, 0.02), Color("#f2f2ee"), S_GRID, S_GRID, seed_v)
		# guarda-sóis com cadeiras: mais perto da água no meio da faixa
		var n_u := r.randi_range(0, 4) if w > 30.0 else 0
		for k in n_u:
			var dn := r.randf_range(0.3, 0.72) * w
			var dt := r.randf_range(-11.0, 11.0)
			_umbrella(at.call(dn, dt), basis, Color(UMBRELLA[r.randi() % UMBRELLA.size()]), r, seed_v)
	else:
		if r.randf() < 0.35:
			_plant("coqueiro", at.call(w - r.randf_range(2.0, 10.0), r.randf_range(-10.0, 10.0)), r.randf_range(0.8, 1.2))
		var vila := _near_village(p0)
		if vila and r.randf() < 0.3:
			_canoe(at.call(r.randf_range(8.0, minf(w * 0.6, 30.0)), r.randf_range(-9.0, 9.0)), face + r.randf_range(-0.25, 0.25), r, seed_v)
		elif r.randf() < 0.08:
			var lg: Vector3 = at.call(r.randf_range(4.0, 14.0), r.randf_range(-9.0, 9.0))
			preload("res://scripts/world/costa_verde/field_craft.gd").driftwood(self, lg, r.randf() * TAU, r.randf_range(2.0, 4.5))
		if vila and i % 10 == 5:
			_kiosk(at.call(w - 8.0, 0.0), basis, seed_v, r, true)


func _near_village(p: Vector3) -> bool:
	var di := data.district_info(p.x, p.z)
	if di.is_empty():
		# fora da cidade: vila de pescador se houver casa a menos de 300 m
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if not data._cell_ids(data._pred_idx, floori(p.x / CELL) + dx, floori(p.z / CELL) + dz).is_empty():
					return true
		return false
	return true


func _umbrella(q: Vector3, basis: Basis, col: Color, r: RandomNumberGenerator, seed_v: float) -> void:
	var tilt := Basis(Vector3.UP, r.randf() * TAU)
	structs.cyl(q, 0.025, 2.25, 5, Color("#d9d4c8"), Vector2(S_PLAIN, 30.0 + seed_v), false)
	# copa: dois discos (cima e franja) para ler como guarda-sol de longe
	structs.cyl(q + Vector3(0, 2.05, 0), 1.15, 0.16, 10, col, Vector2(S_PLAIN, 30.0 + seed_v))
	structs.cyl(q + Vector3(0, 2.2, 0), 0.6, 0.12, 10, col.lightened(0.15), Vector2(S_PLAIN, 30.0 + seed_v))
	for s: float in [-1.0, 1.0]:
		if r.randf() < 0.25:
			continue
		var off := (tilt * Vector3(s * 0.75, 0, 0.9))
		var c := q + off
		c.y = _ground(c.x, c.z)
		var cb := basis * Basis(Vector3.UP, r.randf_range(-0.3, 0.3))
		var chair: Color = [Color("#ffffff"), Color("#2e86c1"), Color("#e74c3c"), Color("#f4d03f")][r.randi() % 4]
		facades.box(Transform3D(cb, c + Vector3(0, 0.25, 0)), Vector3(0.55, 0.06, 0.6), chair, S_PLAIN, S_PLAIN, seed_v)
		facades.box(Transform3D(cb, c + cb * Vector3(0, 0.5, 0.32)), Vector3(0.55, 0.55, 0.06), chair, S_PLAIN, S_PLAIN, seed_v)
	if r.randf() < 0.4:
		# canga e caixa de isopor
		var g := q + tilt * Vector3(-0.9, 0, -1.2)
		g.y = _ground(g.x, g.z)
		facades.box(Transform3D(tilt, g + Vector3(0, 0.015, 0)), Vector3(1.0, 0.02, 1.7), Color(UMBRELLA[r.randi() % UMBRELLA.size()]).darkened(0.1), S_PLAIN, S_PLAIN, seed_v)
		facades.box(Transform3D(tilt, g + tilt * Vector3(0.9, 0.2, 0.5)), Vector3(0.55, 0.38, 0.38), Color("#f4f4f0"), S_PLAIN, S_PLAIN, seed_v)


func _kiosk(q: Vector3, basis: Basis, seed_v: float, r: RandomNumberGenerator, rustic := false) -> void:
	## Quiosque: balcão virado para a areia, cobertura, mesas com guarda-sol na frente.
	var g := q.y
	var wall := Color("#e9e1cc") if not rustic else Color("#8a6a48")
	var roof := Color("#3f6f8f") if not rustic else Color("#9c8257")
	if rustic:
		preload("res://scripts/world/costa_verde/field_craft.gd").fishing_net(self, Transform3D(basis, q))
	facades.box(Transform3D(basis, q + Vector3(0, 1.4, 0)), Vector3(5.0, 2.8, 3.6), wall, S_WOOD if rustic else S_SHOP, S_PLAIN, seed_v, g, true, S_SHOP)
	facades.gable(Transform3D(basis, q + Vector3(0, 2.8, 0)), 6.4, 5.0, 1.0, 0.7, roof, S_ZINCO if not rustic else S_TELHA, seed_v, true)
	facades.box(Transform3D(basis, q + basis * Vector3(0, 0.55, -2.1)), Vector3(4.6, 1.1, 0.5), wall.darkened(0.15), S_WOOD, S_WOOD, seed_v)
	boxes.append([Transform3D(basis, q + Vector3(0, 1.4, 0)), Vector3(5.0, 2.8, 4.2)])
	for k in (2 if rustic else 4):
		var tq := q + basis * Vector3(-4.5 + k * 3.0, 0, -5.5 - r.randf_range(0.0, 1.5))
		tq.y = _ground(tq.x, tq.z)
		structs.cyl(tq, 0.45, 0.74, 8, Color("#f2f2ee") if not rustic else Color("#7a5a3c"), Vector2(S_PLAIN, 30.0 + seed_v))
		for s: float in [-1.0, 1.0]:
			var cq := tq + basis * Vector3(s * 0.8, 0, 0)
			facades.box(Transform3D(basis, cq + Vector3(0, 0.22, 0)), Vector3(0.42, 0.44, 0.42), Color("#f2f2ee") if not rustic else Color("#7a5a3c"), S_PLAIN, S_PLAIN, seed_v)
		if not rustic:
			_umbrella_pole_only(tq, Color(UMBRELLA[r.randi() % UMBRELLA.size()]), seed_v)


func _umbrella_pole_only(q: Vector3, col: Color, seed_v: float) -> void:
	structs.cyl(q + Vector3(0, 0.74, 0), 0.025, 1.6, 5, Color("#d9d4c8"), Vector2(S_PLAIN, 30.0 + seed_v), false)
	structs.cyl(q + Vector3(0, 2.2, 0), 1.2, 0.16, 10, col, Vector2(S_PLAIN, 30.0 + seed_v))


func _lifeguard(q: Vector3, basis: Basis, seed_v: float) -> void:
	## Posto de salva-vidas: casinha elevada sobre pilares, escada, bandeira.
	var red := Color("#c0392b")
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var pp := q + basis * Vector3(sx * 1.0, 0, sz * 1.0)
			pp.y = _ground(pp.x, pp.z) - 0.3
			structs.cyl(pp, 0.09, 3.0, 6, Color("#d9d4c8"), Vector2(S_PLAIN, 30.0 + q.x), false)
	facades.box(Transform3D(basis, q + Vector3(0, 3.6, 0)), Vector3(2.4, 1.9, 2.4), Color("#f4f1e8"), S_PLASTER, S_PLAIN, seed_v, q.y + 2.65, false)
	facades.box(Transform3D(basis, q + Vector3(0, 3.4, 0)), Vector3(2.45, 0.35, 2.45), red, S_PLAIN, S_PLAIN, seed_v)
	facades.gable(Transform3D(basis, q + Vector3(0, 4.55, 0)), 3.0, 3.0, 0.6, 0.3, red, S_ZINCO, seed_v, true)
	facades.box(Transform3D(basis, q + basis * Vector3(0, 1.4, -1.9) + Vector3(0, 0, 0)), Vector3(0.7, 0.08, 2.4), Color("#d9d4c8"), S_WOOD, S_WOOD, seed_v)
	var fp := q + basis * Vector3(1.6, 0, 0)
	structs.cyl(fp, 0.03, 5.6, 5, Color("#d9d4c8"), Vector2(S_PLAIN, 30.0 + seed_v), false)
	facades.box(Transform3D(basis, fp + basis * Vector3(0.45, 5.2, 0)), Vector3(0.9, 0.55, 0.02), red, S_PLAIN, S_PLAIN, seed_v)
	boxes.append([Transform3D(basis, q + Vector3(0, 2.0, 0)), Vector3(2.4, 4.0, 2.4)])


func _canoe(q: Vector3, yaw: float, r: RandomNumberGenerator, _seed_v: float) -> void:
	## Canoa de pescador puxada na areia, de proa para o mar.
	var b := Basis(Vector3.UP, yaw)
	var hull: Color = [Color("#2f6f8f"), Color("#c0392b"), Color("#e9e4d6"), Color("#2e7d4f"), Color("#d4ac0d")][r.randi() % 5]
	var L := r.randf_range(4.5, 6.5)
	preload("res://scripts/world/costa_verde/field_craft.gd").canoe(self, q, b, L, hull)


func _grass_free(p: Vector3) -> bool:
	# A dispersão pode levar o pé da touceira para o outro lado da divisa.
	# Só o gerador específico de dunas planta sobre a areia da retaguarda.
	var sample := data.biome_flags_at(p.x, p.z)
	var biome := sample & 31
	if sample & WorldData.F_AGUA or biome in [WorldData.OCEANO, WorldData.LEITO, WorldData.AREIA]:
		return false
	if biome == WorldData.URBANO:
		var style := String(data.district_info(p.x, p.z).get("estilo", ""))
		if int(CostaVerde.GROUND_BY_STYLE.get(style, 0)) not in [0, 2]:
			return false
	if not _building_grid.is_empty() and _inside_building(p, 0.6):
		return false
	var point := Vector2(p.x, p.z)
	if not _road_grid.is_empty() and _road_hw_at(point, -1, 4.5, p.y) >= 0.0:
		return false
	for pool: Dictionary in waters:
		if Geometry2D.is_point_in_polygon(point, pool["poly"]):
			return false
	return true


func _grass_basis(p: Vector3, basis: Basis) -> Basis:
	# Só inclinar a base. As hastes continuam crescendo para cima.
	if terrain.is_empty():
		return basis
	var i := clampi(roundi((p.x - ox) / step), 0, n - 1)
	var j := clampi(roundi((p.z - oz) / step), 0, n - 1)
	var up: Vector3 = terrain.n[j * n + i]
	basis.x.y = -up.dot(basis.x) / up.y
	basis.z.y = -up.dot(basis.z) / up.y
	return basis


func _plant(sp: String, p: Vector3, s: float) -> void:
	# a fatia feita à mão tem as plantas dela (lavoura em fileira nascia em cima das ruas de lá)
	if data.pa_rect.grow(4.0).has_point(Vector2(p.x, p.z)):
		return
	# Preserva o sorteio de orientação mesmo quando a touceira é descartada.
	var yaw := rng.randf() * TAU
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s)
	if sp.begins_with("capim"):
		if not _grass_free(p):
			return
		basis = _grass_basis(p, basis)
	if not plants.has(sp):
		plants[sp] = []
	(plants[sp] as Array).append(Transform3D(basis, p))
	var cr := veg.collision_radius(sp)
	if cr > 0.0:
		trunks.append([p, cr * s, 4.0])


func _plant_xf(sp: String, xf: Transform3D) -> void:
	## Planta (ou pedra) com transformação livre: escala diferente por eixo, virada.
	if data.pa_rect.grow(4.0).has_point(Vector2(xf.origin.x, xf.origin.z)):
		return
	if not plants.has(sp):
		plants[sp] = []
	if sp.begins_with("capim"):
		xf.basis = _grass_basis(xf.origin, xf.basis)
	(plants[sp] as Array).append(xf)


func trails_buf_strip(a: Vector3, b: Vector3, width: float, col: Color) -> void:
	## Caminho de terra reto de a até b (entrada de casa, acesso ao sítio).
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	if L < 0.5:
		return
	var dir := Vector3(b.x - a.x, 0, b.z - a.z) / L
	var nn := Vector3(-dir.z, 0, dir.x) * (width * 0.5)
	var segs := maxi(1, int(ceil(L / 2.5)))
	var pl := Vector3.ZERO
	var pr := Vector3.ZERO
	for k in segs + 1:
		var p := a + dir * (L * k / segs)
		var l := p - nn
		var r := p + nn
		l.y = _ground(l.x, l.z) + 0.07
		r.y = _ground(r.x, r.z) + 0.07
		if k > 0:
			trails_buf.quad(pl, pr, r, l, Vector3.UP, col, Vector2(-width * 0.5, 0), Vector2(width * 0.5, 0), Vector2(width * 0.5, 2.5), Vector2(-width * 0.5, 2.5), Vector2(0, 0))
		pl = l
		pr = r
		_occ_mark(p.x, p.z)
		_occ_mark(l.x, l.z)
		_occ_mark(r.x, r.z)


func _biome_key(b: int, hh: float) -> String:
	match b:
		WorldData.MATA:
			return "mata_serra" if hh > 820.0 else "mata"
		WorldData.AMAZONIA:
			return "amazonia"
		WorldData.CERRADO:
			return "cerrado"
		WorldData.PASTO:
			return "pasto"
		WorldData.LAVOURA:
			return "lavoura"
		WorldData.CANA:
			return "cana"
		WorldData.EUCALIPTO:
			return "eucalipto"
		WorldData.BANANAL:
			return "bananal"
		WorldData.RESTINGA:
			return "restinga"
		WorldData.MANGUE:
			return "mangue"
		WorldData.AREIA:
			return "areia"
		WorldData.CAMPO_ALTO:
			return "campo_altitude"
		WorldData.ROCHA:
			return "rocha"
		WorldData.TERRA:
			return "terra"
		WorldData.PARQUE:
			return "parque"
		WorldData.URBANO:
			return "urbano"
	return ""


func _choose(table: Dictionary) -> String:
	var tot := 0.0
	for k in table:
		tot += float(table[k])
	var r := rng.randf() * tot
	for k in table:
		r -= float(table[k])
		if r <= 0.0:
			return k
	return table.keys()[0]


func _vegetation() -> void:
	var pa := data.pa_rect.grow(4.0)
	# 1) natural: grade de 3 m com sorteio pela densidade do bioma
	var base := 3.0
	var cells := int(CELL / base)
	for j in cells:
		for i in cells:
			var x := ox + (i + rng.randf()) * base
			var z := oz + (j + rng.randf()) * base
			# A ordem dos sorteios é a mesma. Pontos ocupados não precisam
			# consultar o mapa, o relevo e a tabela de árvores do bioma.
			if pa.has_point(Vector2(x, z)) or not _occ_free(x, z):
				continue
			var sample := data.biome_flags_at(x, z)
			if sample & WorldData.F_AGUA:
				continue
			var b := sample & 31
			if b == WorldData.OCEANO or b == WorldData.LEITO:
				continue
			var hh := grid_h(x, z)
			if hh < data.sea_level + 0.15:
				continue
			var key := _biome_key(b, hh)
			if key == "":
				continue
			var bd: Dictionary = veg.biomes.get(key, {})
			if bd.is_empty():
				continue
			var capim: float = bd.get("capim", 0.0)
			if capim > 0.0 and rng.randf() < capim * 0.5:
				var species := String(bd.get("capim_tipo", "capim"))
				var sink := 0.016 if species == "capim_baixo" else 0.05
				WildBuilder.scatter(self, species, x + rng.randf_range(-1, 1), z + rng.randf_range(-1, 1), rng.randf_range(0.7, 1.4), sink)
			if bd.get("fileiras", false):
				if bd.has("sub_bosque") and rng.randf() < (base * base) / pow(float((bd["sub_bosque"] as Dictionary).get("espaco", 7.0)), 2.0):
					_plant(_choose((bd["sub_bosque"] as Dictionary)["especies"]), Vector3(x, hh - 0.08, z), rng.randf_range(0.7, 1.2))
				continue
			var esp: float = bd.get("espaco", 10.0)
			# mata fechada e clareiras: a densidade muda devagar pelo terreno
			var dens := 1.0
			if bd.has("densidade_ruido"):
				var dr: Array = bd["densidade_ruido"]
				var nz := WorldData._vnoise(x / 95.0 + 17.0, z / 95.0 - 9.0) * 0.7 + WorldData._vnoise(x / 31.0, z / 31.0) * 0.3
				dens = lerpf(float(dr[0]), float(dr[1]), smoothstep(0.25, 0.75, nz))
			if rng.randf() < (base * base) / (esp * esp) * dens:
				var sp := _choose(bd["especies"])
				_plant(sp, Vector3(x, hh - 0.1, z), rng.randf_range(0.75, 1.3))
			elif bd.has("sub_bosque"):
				var sb: Dictionary = bd["sub_bosque"]
				var se: float = sb.get("espaco", 3.0)
				if rng.randf() < (base * base) / (se * se) * clampf(dens, 0.6, 1.4):
					var sq := Vector3(x + rng.randf_range(-1.2, 1.2), 0, z + rng.randf_range(-1.2, 1.2))
					WildBuilder.scatter(self, _choose(sb["especies"]), sq.x, sq.z, rng.randf_range(0.7, 1.3), 0.08)
	# 2) lavouras em fileiras: talhões de 60 m com ângulo próprio
	var tile := 62.5
	for tj in 4:
		for ti in 4:
			var tx := ox + ti * tile
			var tz := oz + tj * tile
			var cxw := tx + tile * 0.5
			var czw := tz + tile * 0.5
			var hh0 := grid_h(cxw, czw)
			var key := _biome_key(data.biome_at(cxw, czw), hh0)
			var bd: Dictionary = veg.biomes.get(key, {})
			if bd.is_empty() or not bd.get("fileiras", false):
				continue
			var esp: float = bd.get("espaco", 4.0)
			var fid := hash(Vector2i(int(floor(cxw / 240.0)), int(floor(czw / 240.0))))
			var ang := float(fid % 628) / 100.0
			var u := Vector3(cos(ang), 0, sin(ang))
			var v := Vector3(-u.z, 0, u.x)
			var k0 := -tile * 0.75
			var a := k0
			while a < tile * 0.75:
				var c := k0
				while c < tile * 0.75:
					var p := Vector3(cxw, 0, czw) + u * a + v * c * 0.75
					c += esp
					if p.x < tx or p.x >= tx + tile or p.z < tz or p.z >= tz + tile:
						continue
					if _biome_key(data.biome_at(p.x, p.z), hh0) != key or not _occ_free(p.x, p.z):
						continue
					var sp := _choose(bd["especies"])
					WildBuilder.scatter(self, sp, p.x + rng.randf_range(-0.3, 0.3), p.z + rng.randf_range(-0.3, 0.3), rng.randf_range(0.85, 1.15), 0.05)
				a += esp
