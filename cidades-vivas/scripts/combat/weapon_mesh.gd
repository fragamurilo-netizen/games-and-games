class_name WeaponMesh
extends RefCounted
## Modelos próprios das armas, montados no MeshBatch a partir da ficha (`modelo` em
## data/weapons.json): ferrolho, armação, cano, tambor, carregador reto ou curvo, coronha,
## guarda-mão, trilho, luneta, bipé, bomba, dois canos, madeira ou polímero. Nenhum desenho de
## arma real: são formas genéricas de cada categoria, com quinas arredondadas.
##
## Convenção: arma de fogo com a empunhadura na origem, cano para +Z e o alto para +Y.
## Arma branca, ferramenta e objeto com o cabo na origem e o comprimento para +Y.

static var _cache: Dictionary = {}

const STEEL := Color(0.13, 0.135, 0.145)
const POLY := Color(0.085, 0.085, 0.09)
const WOOD := Color(0.36, 0.2, 0.1)
const INOX := Color(0.66, 0.67, 0.69)
const BLADE := Color(0.58, 0.6, 0.62)
const RUST := Color(0.33, 0.2, 0.13)


static func build(def: Dictionary) -> ArrayMesh:
	var key := String(def.get("id", ""))
	if key != "" and _cache.has(key):
		return _cache[key]
	var b := MeshBatch.new()
	var mdl: Dictionary = def.get("modelo", {})
	var hold := String(def.get("empunhadura", "punho"))
	match String(def.get("classe", "")):
		"fogo", "choque":
			match hold:
				"pistola":
					if def.get("id", "") == "arma_choque":
						_taser(b)
					elif mdl.get("ferramenta", false):
						_nailer(b)
					else:
						_pistol(b, def, mdl)
				"revolver":
					_revolver(b, def, mdl)
				_:
					_long_gun(b, def, mdl)
		_:
			_melee(b, def, mdl)
	var m := b.commit()
	if key != "":
		_cache[key] = m
	return m


static func _m(c: Color, rough := 0.45, metal := 0.6) -> Material:
	return Mats.painted(c, rough, metal)


static func _along_z(at: Vector3) -> Transform3D:
	# cilindro do MeshBatch é em pé (+Y): deita para +Z
	return Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)


# ------------------------------------------------------------------ armas de fogo

static func _pistol(b: MeshBatch, def: Dictionary, mdl: Dictionary) -> void:
	var cano := float(mdl.get("cano", 0.1))
	var steel := _m(INOX if mdl.get("inox", false) else STEEL, 0.35, 0.8)
	var frame := _m(STEEL if mdl.get("aco", false) else POLY, 0.6, 0.2 if not mdl.get("aco", false) else 0.7)
	var rough: bool = mdl.get("artesanal", false) or mdl.get("gasto", false)
	if rough:
		steel = _m(RUST, 0.8, 0.4)
		frame = _m(RUST.darkened(0.3), 0.85, 0.3)
	var L := cano + 0.07
	var zc := L * 0.5 - 0.055
	if mdl.get("dois_canos", false):
		for s: float in [-1.0, 1.0]:
			b.cyl(_along_z(Vector3(s * 0.009, 0.05, -0.03)), 0.009, 0.009, cano + 0.04, steel, Color.WHITE, 10)
	else:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, zc)), Vector3(0.028, 0.032, L), 0.006, steel)
		# serrilha do ferrolho
		for i in 6:
			b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, -0.045 + i * 0.006)), Vector3(0.0295, 0.024, 0.0022), _m(STEEL.darkened(0.4), 0.7, 0.5))
		# janela de ejeção, alça e maça de mira
		b.box(Transform3D(Basis.IDENTITY, Vector3(-0.0142, 0.054, 0.01)), Vector3(0.002, 0.013, 0.03), _m(Color(0.02, 0.02, 0.02), 0.9, 0.0))
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.069, -0.045)), Vector3(0.016, 0.006, 0.006), frame)
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.069, L - 0.06)), Vector3(0.004, 0.006, 0.006), frame)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.026, zc - 0.005)), Vector3(0.026, 0.02, L * 0.88), 0.005, frame)
	# empunhadura inclinada, com textura nas laterais
	var g := Basis(Vector3.RIGHT, deg_to_rad(-16))
	b.rbox(Transform3D(g, Vector3(0, -0.028, -0.032)), Vector3(0.03, 0.11, 0.042), 0.009, frame)
	b.rbox(Transform3D(g, Vector3(0, -0.028, -0.032)), Vector3(0.0315, 0.075, 0.03), 0.004, _m(POLY.lightened(0.05), 0.95, 0.0))
	# guarda-mato e gatilho
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.002, 0.012)), Vector3(0.008, 0.005, 0.04), 0.002, frame)
	b.box(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15)), Vector3(0, 0.008, 0.002)), Vector3(0.005, 0.018, 0.004), steel)
	b.cyl(_along_z(Vector3(0, 0.05, L - 0.055)), 0.0045, 0.0045, 0.002, _m(Color(0.01, 0.01, 0.01), 0.9, 0.0), Color.WHITE, 10)
	var cap := int(mdl.get("carregador", 0))
	if cap > 20:
		# carregador comprido saindo da empunhadura
		b.rbox(Transform3D(g, Vector3(0, -0.11 - minf(cap - 17, 16) * 0.0025, -0.055)), Vector3(0.024, 0.06 + minf(cap - 17, 16) * 0.005, 0.032), 0.003, _m(POLY, 0.7, 0.1))
	if mdl.get("compensador", false):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, L - 0.04)), Vector3(0.03, 0.03, 0.035), 0.005, steel)
	if mdl.get("kit_rajada", false):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.04, -0.09)), Vector3(0.035, 0.05, 0.08), 0.008, _m(POLY, 0.7, 0.0))


static func _revolver(b: MeshBatch, def: Dictionary, mdl: Dictionary) -> void:
	var cano := float(mdl.get("cano", 0.1))
	var steel := _m(INOX if mdl.get("inox", false) else STEEL, 0.3, 0.85)
	if mdl.get("gasto", false):
		steel = _m(STEEL.lerp(RUST, 0.4), 0.7, 0.5)
	var wood := _m(WOOD, 0.55, 0.0)
	# armação
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.035, 0.0)), Vector3(0.026, 0.05, 0.075), 0.006, steel)
	# tambor com caneluras
	b.cyl(_along_z(Vector3(0, 0.04, -0.012)), 0.019, 0.019, 0.042, steel, Color.WHITE, int(mdl.get("tambor", 6)) * 2)
	for i in int(mdl.get("tambor", 6)):
		var a := TAU * i / float(mdl.get("tambor", 6))
		b.cyl(_along_z(Vector3(cos(a) * 0.012, 0.04 + sin(a) * 0.012, 0.0295)), 0.0035, 0.0035, 0.0012, _m(Color(0.02, 0.02, 0.02), 0.9, 0.0), Color.WHITE, 6)
	# cano com nervura em cima
	b.cyl(_along_z(Vector3(0, 0.05, 0.03)), 0.0085, 0.0085, cano, steel, Color.WHITE, 12)
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0.03 + cano * 0.5)), Vector3(0.007, 0.006, cano), steel)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.044, 0.03 + cano * 0.4)), Vector3(0.012, 0.012, cano * 0.8), 0.004, steel)
	b.cyl(_along_z(Vector3(0, 0.05, 0.03 + cano)), 0.004, 0.004, 0.001, _m(Color(0.01, 0.01, 0.01), 0.9, 0.0), Color.WHITE, 8)
	# cão, gatilho, guarda-mato, cabo de madeira
	b.box(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-30)), Vector3(0, 0.065, -0.04)), Vector3(0.006, 0.02, 0.008), steel)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0.012)), Vector3(0.007, 0.005, 0.036), 0.002, steel)
	var g := Basis(Vector3.RIGHT, deg_to_rad(-22))
	b.rbox(Transform3D(g, Vector3(0, -0.03, -0.04)), Vector3(0.03, 0.095, 0.036), 0.012, wood)


static func _long_gun(b: MeshBatch, def: Dictionary, mdl: Dictionary) -> void:
	var cano := float(mdl.get("cano", 0.45))
	var L := float(def.get("comprimento", 0.9))
	var wooden: bool = mdl.get("madeira", false) or def.get("categoria", "") == "espingarda" and not mdl.get("bomba", false) and not mdl.get("semi", false)
	var rough: bool = mdl.get("artesanal", false) or mdl.get("gasto", false)
	var steel := _m(STEEL, 0.4, 0.75)
	var furn := _m(WOOD, 0.55, 0.0) if wooden else _m(POLY, 0.65, 0.1)
	if mdl.get("laranja", false):
		furn = _m(Color(0.85, 0.4, 0.08), 0.6, 0.0)
	if rough:
		steel = _m(RUST, 0.85, 0.35)
		furn = _m(Color(0.25, 0.22, 0.2), 0.9, 0.2)
	var bullpup := false     # (desenho compacto: tratado como arma comum)
	var rec_len := clampf(L - cano - 0.26, 0.14, 0.32)
	var rec_front := 0.09 if not bullpup else 0.18
	var rec_c := rec_front - rec_len * 0.5
	var shotgun: bool = def.get("categoria", "") == "espingarda" or mdl.get("dois_canos", false)
	# caixa da culatra
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, rec_c)), Vector3(0.042, 0.06, rec_len), 0.008, steel)
	if mdl.get("trilho", false) or def.get("mods", []).has("luneta"):
		for i in int(rec_len / 0.012):
			b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, rec_c - rec_len * 0.5 + 0.006 + i * 0.012)), Vector3(0.022, 0.006, 0.006), steel)
	# cano(s)
	var bz := rec_front
	if mdl.get("dois_canos", false):
		for s: float in [-1.0, 1.0]:
			b.cyl(_along_z(Vector3(s * 0.0115, 0.05, bz)), 0.0115, 0.0115, cano, steel, Color.WHITE, 14)
			b.cyl(_along_z(Vector3(s * 0.0115, 0.05, bz + cano)), 0.0085, 0.0085, 0.001, _m(Color(0.01, 0.01, 0.01), 0.9, 0.0), Color.WHITE, 10)
	else:
		var br := 0.011 if shotgun else 0.0085
		b.cyl(_along_z(Vector3(0, 0.055, bz)), br, br * 0.92, cano, steel, Color.WHITE, 14)
		b.cyl(_along_z(Vector3(0, 0.055, bz + cano)), br * 0.6, br * 0.6, 0.001, _m(Color(0.01, 0.01, 0.01), 0.9, 0.0), Color.WHITE, 10)
		if mdl.get("freio_boca", false):
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.055, bz + cano - 0.03)), Vector3(0.05, 0.035, 0.07), 0.006, steel)
		elif not shotgun and def.get("categoria", "") in ["fuzil", "pesada"]:
			b.cyl(_along_z(Vector3(0, 0.055, bz + cano - 0.04)), 0.012, 0.012, 0.045, steel, Color.WHITE, 8)
		# maça de mira
		b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.078, bz + cano - 0.06)), Vector3(0.004, 0.025, 0.006), steel)
	# tubo de cartuchos e bomba (espingarda)
	if mdl.get("bomba", false):
		b.cyl(_along_z(Vector3(0, 0.03, bz)), 0.009, 0.009, cano * 0.8, steel, Color.WHITE, 10)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.032, bz + 0.12)), Vector3(0.04, 0.04, 0.16), 0.012, furn)
		for i in 7:
			b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.032, bz + 0.06 + i * 0.02)), Vector3(0.042, 0.042, 0.004), _m(POLY.darkened(0.3), 0.9, 0.0))
	elif not mdl.get("dois_canos", false):
		# guarda-mão
		var gm := minf(cano * 0.55, 0.32)
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, bz + gm * 0.5)), Vector3(0.048, 0.05, gm), 0.012, furn)
		if mdl.get("trilho", false):
			for i in int(gm / 0.012):
				b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.0235, bz + 0.006 + i * 0.012)), Vector3(0.02, 0.005, 0.006), steel)
	else:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, bz + 0.12)), Vector3(0.045, 0.03, 0.2), 0.01, furn)
	# empunhadura e gatilho
	var g := Basis(Vector3.RIGHT, deg_to_rad(-18))
	var straight_stock: bool = wooden and not mdl.get("punho_pistola", false) and not bullpup
	if not straight_stock:
		b.rbox(Transform3D(g, Vector3(0, -0.02, -0.005)), Vector3(0.032, 0.1, 0.042), 0.01, furn)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 0.03)), Vector3(0.009, 0.006, 0.05), 0.002, steel)
	# carregador
	var cap := int(mdl.get("carregador", 0))
	if mdl.get("cinta", false):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(-0.05, 0.0, 0.04)), Vector3(0.06, 0.09, 0.11), 0.01, _m(Color(0.22, 0.26, 0.18), 0.8, 0.1))
	elif mdl.get("tambor_granada", false):
		b.cyl(_along_z(Vector3(0, 0.03, 0.02)), 0.06, 0.06, 0.12, steel, Color.WHITE, 12)
	elif cap > 0 and not shotgun and not mdl.get("alavanca", false):
		var mz := rec_c + rec_len * 0.25 if not bullpup else -0.12
		var mh := minf(0.05 + cap * 0.0042, 0.19)
		if mdl.get("carregador_curvo", false):
			b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(8)), Vector3(0, 0.0 - mh * 0.25, mz)), Vector3(0.026, mh * 0.5, 0.04), 0.004, steel)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28)), Vector3(0, -mh * 0.65, mz + 0.03)), Vector3(0.026, mh * 0.5, 0.04), 0.004, steel)
		elif cap <= 10:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.005, mz)), Vector3(0.026, 0.035, 0.05), 0.004, steel)
		else:
			b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(6)), Vector3(0, 0.02 - mh * 0.5, mz)), Vector3(0.024, mh, 0.034), 0.004, _m(POLY, 0.7, 0.1))
	if mdl.get("alavanca", false):
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0.0)), Vector3(0.012, 0.012, 0.09), 0.005, steel)
		b.cyl(_along_z(Vector3(0, 0.03, bz)), 0.008, 0.008, cano * 0.85, steel, Color.WHITE, 10)
	# coronha
	var stock_len := maxf(L - cano - rec_len - 0.02, 0.0) if not bullpup else 0.0
	if mdl.get("serrada", false):
		stock_len = 0.0
	if stock_len > 0.05:
		var sz := rec_c - rec_len * 0.5 - stock_len * 0.5
		if straight_stock:
			b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(5)), Vector3(0, 0.02, sz)), Vector3(0.042, 0.07, stock_len), 0.016, furn)
			b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(10)), Vector3(0, 0.0, sz - stock_len * 0.42)), Vector3(0.044, 0.12, stock_len * 0.2), 0.012, furn)
		elif mdl.get("coronha_retratil", false):
			b.cyl(_along_z(Vector3(0, 0.04, sz - stock_len * 0.5)), 0.008, 0.008, stock_len, steel, Color.WHITE, 8)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, sz - stock_len * 0.45)), Vector3(0.04, 0.11, 0.04), 0.01, furn)
		else:
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.035, sz)), Vector3(0.04, 0.055, stock_len), 0.012, furn)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.01, sz - stock_len * 0.4)), Vector3(0.042, 0.11, stock_len * 0.25), 0.012, furn)
	elif bullpup:
		b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, -0.2)), Vector3(0.05, 0.1, 0.2), 0.016, furn)
	# acessórios do modelo
	if def.get("mods", []).has("luneta") and def.get("categoria", "") == "fuzil" and String(def.get("calibre", "")) in ["308_caca", "338", "762l", "50"]:
		b.cyl(_along_z(Vector3(0, 0.115, rec_c - rec_len * 0.4)), 0.017, 0.017, rec_len + 0.12, steel, Color.WHITE, 14)
		b.cyl(_along_z(Vector3(0, 0.115, rec_c + rec_len * 0.5 + 0.05)), 0.024, 0.024, 0.06, steel, Color.WHITE, 14)
		b.cyl(_along_z(Vector3(0, 0.115, rec_c + rec_len * 0.5 + 0.111)), 0.02, 0.02, 0.001, _m(Color(0.1, 0.2, 0.25), 0.05, 0.3), Color.WHITE, 14)
	if mdl.get("bipe", false):
		for s: float in [-1.0, 1.0]:
			b.cyl(Transform3D(Basis(Vector3.BACK, s * deg_to_rad(165)), Vector3(s * 0.01, 0.035, bz + cano * 0.6)), 0.005, 0.005, 0.16, steel, Color.WHITE, 6)


static func _taser(b: MeshBatch) -> void:
	var y := _m(Color(0.9, 0.75, 0.1), 0.5, 0.0)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0.03)), Vector3(0.035, 0.045, 0.14), 0.01, y)
	b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-12)), Vector3(0, -0.02, -0.02)), Vector3(0.03, 0.09, 0.04), 0.01, _m(POLY, 0.8, 0.0))
	b.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0.101)), Vector3(0.03, 0.035, 0.002), _m(Color(0.05, 0.05, 0.05), 0.6, 0.0))


static func _nailer(b: MeshBatch) -> void:
	var c := _m(Color(0.85, 0.32, 0.08), 0.5, 0.0)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0.06)), Vector3(0.06, 0.12, 0.2), 0.02, c)
	b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, -0.01)), Vector3(0.04, 0.12, 0.045), 0.015, _m(POLY, 0.8, 0.0))
	b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(20)), Vector3(0, 0.02, 0.14)), Vector3(0.025, 0.12, 0.05), 0.006, _m(STEEL, 0.5, 0.6))


# ------------------------------------------------------------------ brancas, ferramentas e objetos

static func _melee(b: MeshBatch, def: Dictionary, mdl: Dictionary) -> void:
	var t := String(mdl.get("tipo", def.get("empunhadura", "")))
	var id := String(def.get("id", ""))
	var lam := float(mdl.get("lamina", 0.2))
	var blade := _m(BLADE, 0.32, 0.75)
	var handle := _m(Color(0.1, 0.08, 0.07), 0.7, 0.0)
	var wood := _m(WOOD.lightened(0.1), 0.65, 0.0)
	match id:
		"faca_cozinha", "faca_churrasco", "faca_acougueiro", "peixeira", "faca_pao", "faca_tatica", "baioneta":
			var hl := 0.11 if id != "faca_tatica" else 0.12
			var hm := wood if id in ["faca_churrasco", "peixeira"] else handle
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, hl * 0.4, 0)), Vector3(0.022, hl, 0.016), 0.007, hm)
			if id in ["faca_tatica", "baioneta"]:
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, hl * 0.92, 0)), Vector3(0.05, 0.008, 0.018), 0.003, _m(STEEL, 0.4, 0.7))
			_blade(b, hl * 0.95, lam if id != "faca_acougueiro" else lam * 0.9, 0.026 if id != "faca_acougueiro" else 0.045, blade, id == "faca_pao")
		"canivete", "canivete_mola", "navalha", "estilete":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.045, 0)), Vector3(0.018, 0.1, 0.012), 0.005, _m(Color(0.35, 0.3, 0.25) if id != "estilete" else Color(0.9, 0.75, 0.1), 0.5, 0.2))
			_blade(b, 0.095, 0.07, 0.016, blade, false)
		"cutelo":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(0.024, 0.11, 0.018), 0.007, wood)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0.035)), Vector3(0.004, 0.18, 0.09), 0.002, blade)
		"facao", "facao_cana", "serrote":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)), Vector3(0.026, 0.13, 0.02), 0.008, wood if id != "serrote" else _m(Color(0.7, 0.15, 0.1), 0.6, 0.0))
			_blade(b, 0.12, lam * 1.4, 0.04 if id != "serrote" else 0.07, blade if id != "facao_cana" else _m(BLADE.darkened(0.35), 0.6, 0.7), id == "serrote")
		"machado", "machadinha", "picareta", "enxada", "foice", "marreta", "martelo", "tesourao":
			var hl2 := 0.75 if id in ["machado", "picareta", "enxada", "foice", "marreta"] else 0.34
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0)), 0.016, 0.014, hl2, wood, Color.WHITE, 10)
			var top := hl2 - 0.06
			match id:
				"machado", "machadinha":
					var poly := PackedVector2Array([Vector2(-0.02, -0.03), Vector2(0.03, -0.035), Vector2(0.12, -0.07), Vector2(0.13, 0.07), Vector2(0.03, 0.04), Vector2(-0.02, 0.035)])
					b.extrude(Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, top, 0)), poly, 0.022, _m(STEEL.lightened(0.15), 0.4, 0.8), Color.WHITE, 0.004)
				"marreta", "martelo":
					var s := 0.11 if id == "marreta" else 0.055
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, top + 0.02, 0)), Vector3(s * 0.55, s * 0.55, s * 1.5), 0.01, _m(STEEL, 0.45, 0.8))
				"picareta":
					b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(8)), Vector3(0, top + 0.02, 0)), Vector3(0.03, 0.04, 0.5), 0.012, _m(STEEL, 0.5, 0.7))
				"enxada":
					b.rbox(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-70)), Vector3(0, top, 0.07)), Vector3(0.2, 0.004, 0.15), 0.002, _m(STEEL, 0.6, 0.6))
				"foice":
					for i in 6:
						var a := i * 0.28
						b.rbox(Transform3D(Basis(Vector3.RIGHT, a), Vector3(0, top + sin(a) * 0.14, cos(a) * 0.14 - 0.14 + 0.02)), Vector3(0.004, 0.03, 0.06), 0.001, blade)
				"tesourao":
					for s2: float in [-1.0, 1.0]:
						b.rbox(Transform3D(Basis(Vector3.BACK, s2 * 0.08), Vector3(s2 * 0.01, top + 0.12, 0)), Vector3(0.012, 0.24, 0.004), 0.002, blade)
		"motosserra":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, -0.1)), Vector3(0.14, 0.16, 0.26), 0.03, _m(Color(0.95, 0.45, 0.05), 0.5, 0.0))
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.07, 0.25)), Vector3(0.008, 0.06, 0.45), 0.02, _m(STEEL, 0.4, 0.8))
			b.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(-0.09, 0.17, -0.05)), 0.012, 0.012, 0.18, handle, Color.WHITE, 8)
		"tesoura":
			for s3: float in [-1.0, 1.0]:
				b.rbox(Transform3D(Basis(Vector3.BACK, s3 * 0.06), Vector3(s3 * 0.006, 0.12, 0)), Vector3(0.01, 0.13, 0.003), 0.001, blade)
				b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s3 * 0.02, 0.02, 0)), 0.018, 0.018, 0.006, _m(Color(0.1, 0.1, 0.1), 0.5, 0.0), Color.WHITE, 10)
		"chave_fenda", "espeto":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(0.028, 0.1, 0.028), 0.012, _m(Color(0.85, 0.2, 0.1), 0.4, 0.0) if id == "chave_fenda" else wood)
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), 0.004, 0.003, 0.16 if id == "chave_fenda" else 0.32, _m(STEEL, 0.3, 0.9), Color.WHITE, 6)
		"caco_vidro":
			b.extrude(Transform3D.IDENTITY, PackedVector2Array([Vector2(-0.02, 0), Vector2(0.025, 0.01), Vector2(0.01, 0.14), Vector2(-0.015, 0.09)]), 0.004, Mats.glass(Color(0.4, 0.6, 0.4), 0.6))
		"taco_madeira", "taco_aluminio", "porrete", "cassetete", "tonfa", "remo", "cano_pvc", "barra_ferro":
			var len := float(def.get("alcance", 1.0)) * 0.78
			var r0 := 0.016
			var r1 := 0.034 if id in ["taco_madeira", "taco_aluminio"] else (0.024 if id == "porrete" else 0.016)
			var mat := wood
			match id:
				"taco_aluminio":
					mat = _m(Color(0.6, 0.62, 0.66), 0.3, 0.9)
				"cassetete", "tonfa":
					mat = _m(POLY, 0.7, 0.0)
				"cano_pvc", "barra_ferro":
					mat = _m(Color(0.35, 0.36, 0.37), 0.7, 0.7)
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.06, 0)), r0, r1, len, mat, Color.WHITE, 12)
			if id == "remo":
				b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, len - 0.12, 0)), Vector3(0.14, 0.4, 0.015), 0.006, wood)
			if id == "tonfa":
				b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.08, -0.06)), 0.014, 0.014, 0.12, mat, Color.WHITE, 8)
		"pe_de_cabra", "chave_roda":
			var steel2 := _m(Color(0.55, 0.12, 0.1) if id == "pe_de_cabra" else STEEL, 0.5, 0.6)
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0)), 0.011, 0.011, 0.6 if id == "pe_de_cabra" else 0.4, steel2, Color.WHITE, 8)
			b.cyl(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-110)), Vector3(0, 0.55 if id == "pe_de_cabra" else 0.35, 0)), 0.011, 0.007, 0.08, steel2, Color.WHITE, 8)
		"garrafa", "garrafa_arremesso", "coquetel":
			var gl := Mats.glass(Color(0.25, 0.45, 0.2), 0.75)
			b.cyl(Transform3D.IDENTITY, 0.034, 0.034, 0.17, gl, Color.WHITE, 12)
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 0.17, 0)), 0.034, 0.012, 0.05, gl, Color.WHITE, 12)
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 0.22, 0)), 0.012, 0.012, 0.06, gl, Color.WHITE, 12)
			if id == "coquetel":
				b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 0.27, 0)), 0.01, 0.02, 0.07, _m(Color(0.85, 0.8, 0.7), 0.9, 0.0), Color.WHITE, 8)
		"tijolo":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 0)), Vector3(0.09, 0.06, 0.19), 0.006, _m(Color(0.66, 0.3, 0.18), 0.95, 0.0))
		"pedra":
			b.sphere(Transform3D.IDENTITY, Vector3(0.045, 0.035, 0.05), _m(Color(0.45, 0.43, 0.4), 0.95, 0.0))
		"extintor":
			b.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.15, 0)), 0.075, 0.075, 0.45, _m(Color(0.75, 0.06, 0.05), 0.35, 0.2), Color.WHITE, 16)
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.32, 0)), Vector3(0.04, 0.05, 0.14), 0.01, _m(Color(0.1, 0.1, 0.1), 0.6, 0.3))
		"cadeira":
			b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.0, 0.2)), Vector3(0.42, 0.03, 0.42), 0.01, _m(Color(0.85, 0.82, 0.75), 0.6, 0.0))
			for x: float in [-0.19, 0.19]:
				for z: float in [0.02, 0.38]:
					b.cyl(Transform3D(Basis.IDENTITY, Vector3(x, -0.45, z)), 0.012, 0.012, 0.45, _m(Color(0.85, 0.82, 0.75), 0.6, 0.0), Color.WHITE, 8)
		"soco_ingles", "algema", "choque_contato", "spray_pimenta", "capacete":
			match id:
				"soco_ingles":
					for i in 4:
						b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-0.036 + i * 0.024, 0.0, 0.0)), 0.013, 0.013, 0.012, _m(STEEL.lightened(0.3), 0.3, 0.9), Color.WHITE, 10)
				"spray_pimenta":
					b.cyl(Transform3D.IDENTITY, 0.016, 0.016, 0.1, _m(Color(0.1, 0.1, 0.1), 0.5, 0.2), Color.WHITE, 10)
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0)), Vector3(0.02, 0.02, 0.025), 0.005, _m(Color(0.85, 0.1, 0.05), 0.5, 0.0))
				"capacete":
					b.sphere(Transform3D.IDENTITY, Vector3(0.13, 0.12, 0.14), _m(Color(0.1, 0.1, 0.12), 0.25, 0.1), Color.WHITE, 8, 14, 0.0, 1.0)
				"algema":
					for s4: float in [-1.0, 1.0]:
						b.cyl(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(s4 * 0.05, 0, 0)), 0.035, 0.035, 0.008, _m(STEEL.lightened(0.4), 0.25, 0.95), Color.WHITE, 14, false)
				_:
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)), Vector3(0.04, 0.14, 0.025), 0.01, _m(POLY, 0.6, 0.0))
		_:
			match t:
				"granada", "granada_cano", "granada_gas", "fumaca":
					var col := Color(0.25, 0.3, 0.2) if t == "granada" else (Color(0.4, 0.4, 0.42) if t == "granada_cano" else Color(0.2, 0.25, 0.32))
					if t == "granada_cano":
						b.cyl(Transform3D.IDENTITY, 0.03, 0.03, 0.15, _m(col, 0.6, 0.6), Color.WHITE, 12)
					else:
						b.sphere(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(0.032, 0.05, 0.032), _m(col, 0.55, 0.2))
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.11, 0.008)), Vector3(0.012, 0.03, 0.03), 0.003, _m(STEEL.lightened(0.2), 0.4, 0.8))
				"dinamite", "carga":
					b.cyl(Transform3D.IDENTITY, 0.016, 0.016, 0.2, _m(Color(0.75, 0.2, 0.1) if t == "dinamite" else Color(0.85, 0.8, 0.65), 0.7, 0.0), Color.WHITE, 10)
				"botijao":
					b.cyl(Transform3D.IDENTITY, 0.15, 0.15, 0.36, _m(Color(0.1, 0.25, 0.55), 0.4, 0.3), Color.WHITE, 16)
				"rojao":
					b.cyl(Transform3D.IDENTITY, 0.025, 0.025, 0.32, _m(Color(0.8, 0.75, 0.6), 0.8, 0.0), Color.WHITE, 10)
				_:
					b.rbox(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(0.03, 0.12, 0.03), 0.01, handle)


## Lâmina extrudada a partir do cabo (`base`), com fio de um lado e ponta.
static func _blade(b: MeshBatch, base: float, length: float, width: float, mat: Material, serrated: bool) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(-width * 0.35, 0.0))
	pts.append(Vector2(width * 0.65, 0.0))
	var n := 8
	for i in n + 1:
		var t := float(i) / n
		var x := lerpf(width * 0.65, -width * 0.1, t * t)
		if serrated and i % 2 == 1:
			x -= width * 0.08
		pts.append(Vector2(x, length * t))
	pts.append(Vector2(-width * 0.35, length * 0.82))
	var rev := PackedVector2Array()
	for i in range(pts.size() - 1, -1, -1):
		rev.append(pts[i])
	b.extrude(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, base, 0)), pts, maxf(0.007, width * 0.14), mat, Color.WHITE, 0.001)
