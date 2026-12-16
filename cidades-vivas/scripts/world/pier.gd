class_name Pier
extends StaticBody3D
## Píer de madeira para pesca (data/fishing.json, "pieres"): sai da areia, passa a arrebentação e
## termina num deque mais largo. Estacas roliças até o fundo, travessas, tábuas com fresta,
## guarda-corpo com corrimão, bancos, postes de luz e uma escadinha na ponta. Pisa como chão
## (camada 1) e o guarda-corpo segura quem anda.

var def: Dictionary = {}
var deck_y := 0.0
var lamps: Array = []


static func build_all(parent: Node3D, terrain: Terrain, city_id: String) -> Array:
	var out: Array = []
	for d: Dictionary in DB.fishing.get("pieres", []):
		if String(d.get("cidade", "")) != city_id:
			continue
		var p := Pier.new()
		parent.add_child(p)
		p.setup(d, terrain)
		out.append(p)
	return out


func _ground(x: float, z: float, terrain: Terrain) -> float:
	var oc := Ocean.current
	if oc and oc.area.has_point(Vector2(x, z)) and terrain.is_water(x, z):
		return oc.bed_at(x, z)
	return terrain.height(x, z)


func setup(d: Dictionary, terrain: Terrain) -> void:
	def = d
	name = String(d.get("nome", "Pier"))
	collision_layer = 1
	collision_mask = 0
	var x := float(d.get("x", 0.0))
	var z0 := float(d.get("z0", 50.0))
	var length := float(d.get("comprimento", 90.0))
	var w := float(d.get("largura", 2.8))
	var sea := terrain.sea_level
	deck_y = maxf(terrain.height(x, z0), sea + 2.1)
	# rampa de acesso: começa onde a areia está na altura do deque
	var zs := z0
	while zs > z0 - 30.0 and terrain.height(x, zs) < deck_y - 0.05:
		zs -= 1.0
	var z1 := z0 + length
	var wood := Mats.surface("madeira_escura")
	var plank := Mats.surface("madeira_clara")
	var metal := Mats.surface("metal_escuro")
	var mb := MeshBatch.new()
	var shapes: Array = []
	# tábuas (com fresta) e o deque da ponta mais largo
	var z := zs
	var r := RandomNumberGenerator.new()
	r.seed = int(x * 31.0 + z0)
	while z < z1 + 6.0:
		var head := z > z1
		var ww := w + (3.2 if head else 0.0)
		var tint := Color(1, 1, 1).darkened(r.randf_range(0.0, 0.18))
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(x, deck_y - 0.03, z + 0.12)), Vector3(ww, 0.05, 0.22), 0.01, plank, tint, 1)
		z += 0.25
	shapes.append([Vector3(x, deck_y - 0.06, (zs + z1) * 0.5), Vector3(w, 0.12, z1 - zs)])
	shapes.append([Vector3(x, deck_y - 0.06, z1 + 3.0), Vector3(w + 3.2, 0.12, 6.0)])
	# vigas e estacas a cada 3 m
	var zz := zs + 1.0
	while zz <= z1 + 6.0:
		var ww2 := w + (3.2 if zz > z1 else 0.0)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(x, deck_y - 0.16, zz)), Vector3(ww2 + 0.2, 0.18, 0.16), wood)
		for sd: float in [-1.0, 1.0]:
			var px := x + sd * (ww2 * 0.5 - 0.05)
			var bed := _ground(px, zz, terrain) - 0.6
			if bed < deck_y - 0.2:
				mb.cyl(Transform3D(Basis.IDENTITY, Vector3(px, bed, zz)), 0.14, 0.13, deck_y - 0.1 - bed, wood, Color(0.85, 0.85, 0.85), 10)
		zz += 3.0
	# longarinas
	for sd: float in [-1.0, 1.0]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(x + sd * (w * 0.5 - 0.12), deck_y - 0.3, (zs + z1) * 0.5)), Vector3(0.14, 0.2, z1 - zs), wood)
	# guarda-corpo: postes a cada 2 m e dois corrimãos
	for sd: float in [-1.0, 1.0]:
		var gx := x + sd * (w * 0.5 - 0.05)
		var pz := zs + 2.0
		while pz < z1:
			mb.box(Transform3D(Basis.IDENTITY, Vector3(gx, deck_y + 0.5, pz)), Vector3(0.09, 1.0, 0.09), wood)
			pz += 2.0
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(gx, deck_y + 1.02, (zs + 2.0 + z1) * 0.5)), Vector3(0.12, 0.06, z1 - zs - 2.0), 0.02, wood)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(gx, deck_y + 0.55, (zs + 2.0 + z1) * 0.5)), Vector3(0.05, 0.08, z1 - zs - 2.0), wood)
		shapes.append([Vector3(gx, deck_y + 0.55, (zs + 2.0 + z1) * 0.5), Vector3(0.12, 1.1, z1 - zs - 2.0)])
	# deque da ponta: guarda-corpo em U, com a escadinha na frente
	var hw := (w + 3.2) * 0.5
	for sd: float in [-1.0, 1.0]:
		var gx2 := x + sd * (hw - 0.05)
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(gx2, deck_y + 1.02, z1 + 3.0)), Vector3(0.12, 0.06, 6.0), 0.02, wood)
		for k in 4:
			mb.box(Transform3D(Basis.IDENTITY, Vector3(gx2, deck_y + 0.5, z1 + 0.3 + k * 1.8)), Vector3(0.09, 1.0, 0.09), wood)
		shapes.append([Vector3(gx2, deck_y + 0.55, z1 + 3.0), Vector3(0.12, 1.1, 6.0)])
		# frente, deixando o vão da escada no meio
		var fx := x + sd * (hw * 0.5 + 0.4)
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(fx, deck_y + 1.02, z1 + 6.0)), Vector3(hw - 0.8, 0.06, 0.12), 0.02, wood)
		shapes.append([Vector3(fx, deck_y + 0.55, z1 + 6.0), Vector3(hw - 0.8, 1.1, 0.12)])
		# trecho do guarda-corpo do píer estreito até o deque
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(x + sd * (w * 0.5 + 0.8), deck_y + 1.02, z1)), Vector3(1.6, 0.06, 0.12), 0.02, wood)
		shapes.append([Vector3(x + sd * (w * 0.5 + 0.8), deck_y + 0.55, z1), Vector3(1.6, 1.1, 0.12)])
	# escadinha de ferro descendo para a água na ponta
	for k in 6:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(x, deck_y - 0.35 - k * 0.35, z1 + 6.15)), Vector3(0.6, 0.04, 0.04), metal)
	for sd: float in [-1.0, 1.0]:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(x + sd * 0.32, deck_y - 1.0, z1 + 6.15)), Vector3(0.04, 2.2, 0.04), metal)
	# bancos no deque
	for sd: float in [-1.0, 1.0]:
		var bx := x + sd * (hw - 0.55)
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(bx, deck_y + 0.45, z1 + 3.0)), Vector3(0.45, 0.06, 2.2), 0.02, plank)
		for e: float in [-0.9, 0.9]:
			mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, deck_y + 0.21, z1 + 3.0 + e)), Vector3(0.4, 0.42, 0.08), wood)
	# postes de luz a cada 25 m
	var lz := zs + 10.0
	var lamp_mat := Mats.emissive(Color(1.0, 0.85, 0.6), 2.5)
	while lz < z1 + 6.0:
		var lx := x - (w * 0.5 - 0.05) if lz < z1 else x - (hw - 0.05)
		mb.cyl(Transform3D(Basis.IDENTITY, Vector3(lx, deck_y, lz)), 0.05, 0.04, 3.4, metal, Color.WHITE, 8)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(lx + 0.25, deck_y + 3.35, lz)), Vector3(0.55, 0.05, 0.05), metal)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(lx + 0.5, deck_y + 3.25, lz)), Vector3(0.2, 0.1, 0.2), lamp_mat)
		lamps.append(Vector3(lx + 0.5, deck_y + 3.1, lz))
		lz += 25.0
	var mi := MeshInstance3D.new()
	mi.mesh = mb.commit()
	add_child(mi)
	for sh: Array in shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sh[1]
		cs.shape = bs
		cs.position = sh[0]
		add_child(cs)
