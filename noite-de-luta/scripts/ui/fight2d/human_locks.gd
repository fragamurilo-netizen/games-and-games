class_name HumanLocks
extends RefCounted
## Cabelo comprido e preso da luta 3D: mechas soltas na nuca, rabo, tranças de três pernas e coque.
## As mechas são fitas com fios recortados no shader; a curva e a inércia vêm da mola do penteado.
const Fibers := preload("res://scripts/ui/fight2d/fibers_3d.gd")
const Fall := preload("res://scripts/ui/fight2d/hair_fall.gd")

const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
var _compact := false
var _ultra := false
var loose: MeshInstance3D
var knots: Array[MeshInstance3D] = []

var _hs := {}
var _pts := PackedVector3Array()
var _nrm := PackedVector3Array()
var _uv := PackedVector2Array()
var _kind := PackedVector2Array() # x: 0 fita, 1 trança ou coque; y: semente da mecha
var _col := PackedColorArray()
var _tri := PackedInt32Array()
var laid := false # o cabelo já nasce deitado no ombro e nas costas
var _own := 0.0 # mecha medida no crânio deste corpo: a escala é a dele, e não a da cabeça do desenho da luta
var _sheet := false # as mechas saíram de `hair_fall.gd` e leem a folha de fios


static func _cut(r: Rig2D) -> String:
	return String(FaceGen.HAIR_STYLES[clampi(int(r.face.get("style", 1)), 0, FaceGen.HAIR_STYLES.size() - 1)]).to_lower()


## Forma do penteado no 3D. O desenho 2D trata a trança embutida como cabelo comprido atrás; aqui ela
## é presa, com a raiz rente em fileiras e uma ou duas tranças soltas.
static func shape(r: Rig2D) -> Dictionary:
	var hs := r.hair_shape
	if r.tie > 0 and r.outfit in ["", "walk", "ring"]:
		return _bound(hs, r.tie)
	if hs.is_empty() or int(hs.get("bun", 0)) != HairShape.BUN_NONE or bool(hs.get("strands", false)) or float(hs.get("back", 0.0)) < 0.2:
		return hs
	if not HairShape._has(_cut(r), ["trança", "boxeadora", "nagô"]):
		return hs
	var o := hs.duplicate()
	o.bun = HairShape.BUN_TAIL
	o.rows = maxi(6, int(hs.get("rows", 0)))
	return o


## A comissão pede o cabelo comprido preso, e é assim que se vê em qualquer card. O sorteio é o da luta 2D
## (`Rig2D.tie_of`): 1 duas tranças embutidas, 2 uma trança, 3 coque baixo, 4 coque alto, 5 rabo.
static func _bound(hs: Dictionary, tie: int) -> Dictionary:
	var o := hs.duplicate()
	o.bun = [HairShape.BUN_NONE, HairShape.BUN_TAIL, HairShape.BUN_TAIL, HairShape.BUN_LOW, HairShape.BUN_TOP, HairShape.BUN_TAIL][tie]
	o.plaits = 2 if tie == 1 else int(tie == 2)
	if tie < 3:
		# Trança de luta puxa o cabelo todo para trás em duas ou três mechas; carreiras finas só para quem já as usa.
		o.rows = maxi(2, int(hs.get("rows", 0)))
	elif tie < 5:
		o.back = 0.0
	return o


static func make(r: Rig2D, parent: Node3D) -> HumanLocks:
	var hs := shape(r)
	if r.bald or hs.is_empty():
		return null
	var bun := int(hs.get("bun", HairShape.BUN_NONE))
	var falls: bool = bun == HairShape.BUN_TAIL or float(hs.get("back", 0.0)) >= 0.2 or (r.face.has("solto") and r.face.solto.has("corda"))
	if not falls and bun == HairShape.BUN_NONE:
		return null
	var h := HumanLocks.new()
	h._hs = hs
	h._compact = Quality.of("cabelo") <= Quality.BALANCED
	h._ultra = Quality.of("cabelo") == Quality.ULTRA
	if falls:
		h._fall(r, bun == HairShape.BUN_TAIL)
		h.loose = h._piece(r, parent, false)
		h.loose.extra_cull_margin = 1.45
	if bun in [HairShape.BUN_TOP, HairShape.BUN_LOW, HairShape.BUN_PUFFS]:
		for i in 2 if bun == HairShape.BUN_PUFFS else 1:
			h._coil(r)
			h.knots.append(h._piece(r, parent, true))
	return h


func pose(r: Rig2D, head: Vector3, fw: Vector3, up: Vector3, hr: float, neck: Vector3, waist: Vector3) -> void:
	if loose != null:
		if _own > 0.0:
			# O estúdio monta a cabeça no tamanho do molde (hr = 1). Na luta o osso ainda leva a escala do crânio do atleta.
			hr = _own * (1.0 if hr == 1.0 else AthleteAnatomy.cranial_scale(r.face))
		Fibers.update(loose, r, hr, head, fw, up, neck, waist, int(_hs.bun) == HairShape.BUN_TAIL, laid)
	var hs := _hs
	match int(hs.bun):
		HairShape.BUN_TOP:
			var puff := bool(hs.curly)
			Fibers.knot(knots[0], r, head, fw, up, hr, up * (0.47 if puff else 0.41) - fw * 0.25, 0.30 if puff else 0.21)
		HairShape.BUN_LOW:
			Fibers.knot(knots[0], r, head, fw, up, hr, -fw * 0.47 - up * 0.08, 0.20)
		HairShape.BUN_PUFFS:
			var side := fw.cross(up).normalized()
			for i in 2:
				Fibers.knot(knots[i], r, head, fw, up, hr, up * 0.46 - fw * 0.06 + side * (0.30 - 0.60 * i), 0.25, 1.0 - 2.0 * i)


func _piece(r: Rig2D, parent: Node3D, rigid: bool) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pts
	arrays[Mesh.ARRAY_NORMAL] = _nrm
	arrays[Mesh.ARRAY_TEX_UV] = _uv
	arrays[Mesh.ARRAY_TEX_UV2] = _kind
	arrays[Mesh.ARRAY_COLOR] = _col
	arrays[Mesh.ARRAY_INDEX] = _tri
	if _own > 0.0 and not rigid:
		var even := _pts.duplicate()
		for i in even.size():
			even[i] /= _own
		arrays[Mesh.ARRAY_VERTEX] = even
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_pts = PackedVector3Array()
	_nrm = PackedVector3Array()
	_uv = PackedVector2Array()
	_kind = PackedVector2Array()
	_col = PackedColorArray()
	_tri = PackedInt32Array()
	var mat := ShaderMaterial.new()
	mat.shader = Fibers.SHADER
	mat.set_shader_parameter("rigid", rigid)
	mat.set_shader_parameter("detail", not _compact)
	var highlight := Color(String(r._hair_style.get("tone", "#D4A472")))
	mat.set_shader_parameter("streak", Color(highlight, clampf(float(_hs.get("streak", 0.0)), 0.0, 1.0)))
	if int(_hs.get("dz", 0)) > 0:
		mat.set_shader_parameter("tips", Color(_hs.get("dc", r.hair), 0.95))
	mat.set_shader_parameter("curly", float(bool(r.hair_shape.get("curly", false))))
	var shown := HumanPortrait.pack(String(r.face.get("portrait_key", "")))
	mat.set_shader_parameter("tint", HumanDress.shelled(shown.fio_claro if shown.has("fio_claro") else HumanDress.worn(r.hair)))
	if shown.has("puro") and shown.has("cabelo"):
		mat.set_shader_parameter("tint", HumanDress.fibre_back(shown.cabelo, "mecha"))
	if shown.has("casco") and shown.has("cor_fios") and r.tie == 0:
		var cask: Dictionary = shown.casco
		mat.set_shader_parameter("hair_photo", shown.cor_fios)
		mat.set_shader_parameter("dyed", 1.0)
		mat.set_shader_parameter("hair_mean", shown.cabelo)
		mat.set_shader_parameter("photo_gain", HumanDress.FIBER_PAINT * HumanDress.FIBER_SHELL)
		mat.set_shader_parameter("photo_lift", HumanDress.fiber_lift(shown.get("fio_claro", shown.cabelo)))
		mat.set_shader_parameter("photo_at", Vector4(cask.centro.x, cask.centro.y, cask.centro.z, cask.un) / (_own if _own > 0.0 else 1.0))
	mat.set_shader_parameter("sheeted", _sheet)
	if _sheet:
		mat.set_shader_parameter("mechas", Fall.sheet())
		mat.set_shader_parameter("dyed", 0.0)
		var tones := HumanDress.lock_tones(r, shown)
		mat.set_shader_parameter("tint", tones[1])
		mat.set_shader_parameter("root_col", tones[0])
		mat.set_shader_parameter("tip_col", tones[2])
		_sheet = false
	mat.set_shader_parameter("damp_k", clampf(r.sheen, 0.0, 1.0) * 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = 2
	parent.add_child(mi)
	return mi


func _fall(r: Rig2D, tied: bool) -> void:
	var hs := _hs
	var rng := RandomNumberGenerator.new()
	rng.seed = int(r.face.get("hair_seed", 0))
	var cut := _cut(r)
	var ropes := bool(hs.get("strands", false))
	if not tied:
		var cask: Dictionary = HumanPortrait.pack(String(r.face.get("portrait_key", ""))).get("casco", {})
		if (r.face.has("solto") or not cask.is_empty()) and not ropes:
			_own = r.height_k
		if r.face.has("solto") and r.face.solto.has("corda"):
			_own = r.height_k
			_cords(r.face.solto.corda, rng, r.face.solto.casco)
		elif not ropes and not cask.is_empty() and not r.face.has("corte"):
			_curtain(hs, rng, HumanPortrait.pack(String(r.face.portrait_key)), cask)
		elif not ropes and r.face.has("solto") and r.face.solto.has("corte"):
			_sheet = true
			laid = true
			var seen := HumanPortrait.pack(String(r.face.get("portrait_key", "")))
			if seen.has("franja") and not seen.franja.is_empty():
				r.face.solto.corte["testa"] = snappedf(HumanPortrait.brow_line(seen).x, 0.01)
			Fall.grow(self, r.face.solto, int(r.face.get("hair_seed", 0)), 0 if _compact else (2 if _ultra else 1))
		elif not ropes and r.face.has("solto"):
			_curtain(hs, rng, r.face.solto, r.face.solto.casco)
		elif ropes:
			_dreads(hs, rng, cut)
		else:
			_mane(hs, rng)
	elif int(hs.get("plaits", 0)) == 2 or (not hs.has("plaits") and HairShape._has(cut, ["duas tranças", "boxeadora", "tranças duplas"])):
		for s: float in [-1.0, 1.0]:
			_plait([Vector3(0.10, -0.06, 0.15 * s), Vector3(-0.02, -0.20, 0.19 * s), Vector3(-0.03, -0.45, 0.20 * s), Vector3(0.0, -0.80, 0.21 * s)], 0.052, rng.randf())
	elif int(hs.get("plaits", 0)) == 1 or (not hs.has("plaits") and (HairShape._has(cut, ["trança única", "trança no meio", "três tranças"]) or (HairShape._has(cut, ["trança"]) and not ropes))):
		_plait([Vector3(0.06, 0.0, 0.0), Vector3(-0.09, -0.08, 0.0), Vector3(-0.12, -0.42, 0.0), Vector3(-0.08, -0.84, 0.0)], 0.075, rng.randf())
	elif ropes or int(hs.get("rows", 0)) > 0 or (not hs.has("plaits") and HairShape._has(cut, ["nagô", "dread", "locs", "trança"])):
		_band(0.07)
		for i in 15:
			var a := TAU * i / 15.0 + rng.randf() * 0.3
			var w := 0.045 + 0.055 * float(i % 3) / 2.0
			var out := Vector3(cos(a), 0.0, sin(a))
			var end := rng.randf_range(0.62, 0.82)
			_rope([Vector3(0.02, 0.01, 0.0) + out * 0.03, Vector3(-0.10, 0.0, 0.0) + out * 0.045, Vector3(-0.20, -0.16, 0.0) + out * w,
				Vector3(-0.21, -0.42, 0.0) + out * w * 1.2, Vector3(-0.18, -end, 0.0) + out * w * 1.3], 0.021, 7, 5, rng.randf())
	else:
		_pony(hs, rng)


## A raiz acompanha a elipse da cabeça. A camada de baixo cobre a nuca,
## a de fora abre em pequenas ondas e termina em comprimentos diferentes.
func _mane(hs: Dictionary, rng: RandomNumberGenerator) -> void:
	var length := clampf(float(hs.get("back", 0.2)), 0.2, 1.0)
	var width := clampf(float(hs.get("side", 0.08)), 0.02, 0.21)
	var curls := bool(hs.get("curly", false))
	var rows := (12 if curls else 10) if _compact else (17 if curls else 14)
	if _ultra:
		rows = 27 if curls else 21
	var phase := rng.randf_range(-PI, PI)
	for layer in 3:
		var n := int([14, 11, 8][layer] if _compact else [21, 19, 16][layer])
		for i in n:
			var u := (float(i) + rng.randf_range(-0.23, 0.23)) * 2.0 / (n - 1) - 1.0
			var edge := smoothstep(0.54, 1.0, absf(u))
			var angle := u * (1.45 + width * 0.94) + 0.048 * sin(phase + u * 4.0)
			var out := Vector3(-cos(angle), 0.0, sin(angle))
			var across := Vector3(sin(angle), 0.0, cos(angle))
			var wave := phase + u * 8.0 + rng.randf_range(-0.62, 0.62)
			var top := 0.442 + 0.017 * layer + rng.randf_range(-0.016, 0.009)
			var low := (0.184 + length * 0.784) * rng.randf_range(0.88, 1.13)
			low *= 1.0 - edge * (0.142 + 0.184 * cos(wave)) - 0.055 * layer
			var spread := rng.randf_range(-0.043, 0.043) + 0.041 * sin(phase + u * 6.0)
			var path := []
			for j in rows:
				var v := float(j) / (rows - 1)
				# A raiz sai tangente ao crânio. Mais amostras na curva
				# da coroa evitam uma linha reta entre a raiz e a orelha.
				var y := lerpf(top, -low, v * (0.43 + v * 0.57))
				# A mecha emerge perto da coroa, desce atrás da orelha
				# e volta para o pescoço, sem duas abas retas de cada lado.
				var drop := smoothstep(0.11, -0.46, y)
				var crown := sqrt(maxf(0.06, 1.0 - pow(maxf(0.0, y) / 0.49, 2.0)))
				var d := 0.429 + width * 0.148 + layer * 0.023 - 0.104 * u * u
				var turn := smoothstep(0.57, 1.0, v)
				d = d * crown - (0.036 + edge * 0.011) * turn
				d += 0.016 * smoothstep(0.165, 0.38, y)
				d += 0.051 * (1.0 - edge) * smoothstep(0.38, 0.205, y) * (1.0 - drop)
				var swing := wave + v * (13.8 if curls else 7.25)
				var ripple := (0.046 if curls else 0.023) * sin(swing)
				var arc := spread * drop + 0.024 * cos(swing) + edge * u * (0.08 - 0.069 * drop) * crown
				# De frente os fios passam ao lado das maçãs. À medida
				# que descem, uma parte cai perto da clavícula.
				var sweep := 0.092 * edge - 0.036 + 0.053 * smoothstep(0.29, 0.46, y)
				var fall := -0.103 + edge * (0.12 + 0.144 * cos(wave))
				var center := Vector3(lerpf(sweep, fall, drop), y, 0.0)
				var point := center + out * (d + ripple * (0.33 + 0.67 * v)) + across * arc
				# A implantação lateral começa sob o cabelo da testa.
				# Afastar só depois da curva evita pontas soltas na raiz.
				var scalp := edge * smoothstep(0.235, 0.475, y)
				point.x = lerpf(point.x, 0.051, scalp * 0.61)
				point.y -= 0.041 * scalp
				point.z *= 0.89 + 0.082 * drop - 0.091 * scalp
				path.append(point)
			var half := lerpf(0.071, 0.032, layer * 0.5) * (1.38 if _compact else 1.0)
			var strand_seed := rng.randf()
			_ribbon(path, across, out, half * rng.randf_range(0.83, 1.10), strand_seed, 0.44 + 0.225 * layer)
			# Mechas externas finas quebram a borda contínua de perfil.
			if layer == 2 and (not _compact or i % 2 == 0):
				for j in rows:
					var v := float(j) / (rows - 1)
					path[j] += out * sin(PI*v) * (0.009 + strand_seed * 0.022)
					path[j] += across * (0.041 * sin(5.2 * v + wave) + 0.007)
				_ribbon(path, across, out, 0.006 + 0.005 * strand_seed, strand_seed + 0.7, 0.93)
				if _ultra:
					_flyaway(path, across, out, strand_seed)


## Cabelo comprido lido no retrato. Cada mecha sai do alto, corre rente ao crânio do próprio atleta e
## só se solta depois da parte mais larga. Na frente ela desce até a linha da franja da foto; onde a
## testa aparece, abre para o lado. Atrás e dos lados vai até a altura que a foto mostra.
func _curtain(hs: Dictionary, rng: RandomNumberGenerator, p: Dictionary, cask: Dictionary) -> void:
	var fringe: PackedFloat32Array = p.franja
	var fall: Vector2 = p.queda
	var unit: float = cask.un
	var centre: Vector3 = cask.centro
	var thick: PackedFloat32Array = p.get("fio", PackedFloat32Array())
	if not thick.is_empty():
		thick = HumanPortrait._smooth(thick, thick.size(), 1, 1, 3, 3)
		for x in thick.size():
			thick[x] /= 343.0
	# Corte em medida de barbeiro (`HairShape.barber`): cada lado da cabeça tem o seu comprimento.
	# Na leitura do retrato (`HumanPortrait.pack`) o mesmo nome guarda o número do penteado.
	var cut: Dictionary = p.corte if p.get("corte") is Dictionary else {}
	var from := float(cut.get("de", 0.0))
	var nape := HumanPortrait.nape_only(hs) if cut.is_empty() else from > 1.5
	var curls := bool(hs.get("curly", false))
	var wavy := float(cut.get("onda", 0.0)) > 25.0
	var rows := 14 if _compact else (24 if _ultra else 19)
	# Altura no molde (dm) para a altura em volta do osso da cabeça.
	var local := func(y: float) -> float: return centre.y + (y - HumanPortrait.CASK_C.y) * unit
	# A risca fica onde a franja sobe mais na foto; dali as mechas caem para os dois lados.
	var part := 0.0
	var peak := -INF
	for x in range(10, fringe.size() - 10):
		var high := (fringe[x - 1] + fringe[x] + fringe[x + 1]) / 3.0 - absf(x + 0.5 - fringe.size() * 0.5) * 0.01
		if high > peak:
			peak = high
			part = (0.5 - (x + 0.5) / fringe.size()) * 3.5
	if peak < 7.86:
		# A testa inteira debaixo da franja: o cabelo não se parte no meio, vem do lado em que a franja é mais curta e atravessa.
		var half_n := fringe.size() / 2
		var lean := 0.0
		for x in range(half_n - 9, half_n):
			lean += fringe[x] - fringe[fringe.size() - 1 - x]
		part = 0.46 if lean >= 0.0 else -0.46
	var tucked := bool(cut.get("orelha", false))
	for layer in 3:
		var n := int([40, 34, 26][layer] if _compact else ([130, 116, 92][layer] if _ultra else [96, 84, 66][layer]))
		if from > 0.0:
			n = maxi(5, int(n * (PI - from) / PI * 1.15))
		for i in n:
			var az := (i + rng.randf_range(-0.4, 0.4)) / n * TAU - PI
			var seed_v := rng.randf()
			if from > 0.0:
				az = (PI - absf(az) * (PI - from) / PI) * (1.0 if az >= 0.0 else -1.0)
			elif nape:
				# Mullet: só a nuca, de orelha a orelha por trás.
				az = (PI - absf(az) * 0.36) * (1.0 if az >= 0.0 else -1.0)
			# x: lado direito do atleta (z positivo), y: lado esquerdo.
			var low: float = local.call(lerpf(fall.y, fall.x, 0.5 + 0.5 * sin(az)))
			low += rng.randf_range(-0.15, 0.07) + 0.03 * layer
			# A nuca fica um pouco mais comprida que os lados.
			low -= 0.05 * smoothstep(1.7, 2.8, absf(az))
			if not cut.is_empty():
				# Pontas: camadas mais curtas por fora, e o desalinho de quem não passou o pente.
				var ragged := 0.03 + 0.16 * float(cut.solta)
				low = local.call(HumanPortrait.cut_low(cut, absf(az)) + float(cut.camadas) * 0.045 * layer * 0.5 * seed_v) + rng.randf_range(-ragged, ragged * 0.6)
			elif nape:
				# De frente só escapa uma ponta; sem ela, a nuca vai até o meio do pescoço.
				var tip: float = minf(fall.x, fall.y)
				low = local.call((clampf(tip, 5.9, 6.3) if tip < 6.7 else 6.15) + 0.22 * smoothstep(2.7, 2.0, absf(az))) + rng.randf_range(-0.05, 0.05)
			var sweep := 0.0
			var front := 1.0 - smoothstep(0.56, 0.78, absf(az) + rng.randf_range(-0.06, 0.06))
			if front > 0.0:
				var u := clampf(0.5 - az / 3.5, 0.0, 1.0)
				var column := int(u * (fringe.size() - 1))
				var line := fringe[column]
				# Um claro entre duas mechas não é testa à mostra.
				if line < 8.06:
					for d in range(-4, 5):
						line = minf(line, fringe[clampi(column + d, 8, fringe.size() - 9)] + 0.05 * absf(d))
				if line > 8.06:
					# Testa à mostra: a mecha abre para o lado mais perto.
					sweep = (1.0 if az >= part else -1.0) * (1.02 - absf(az))
				else:
					low = lerpf(low, local.call(line + 0.03) + rng.randf_range(-0.014, 0.022), front)
			var share := [0.42, 0.72, 1.0][layer] * rng.randf_range(0.86, 1.0) as float
			var wave := rng.randf_range(-PI, PI)
			var path := []
			var start := (0.42 + 0.25 * rng.randf()) if nape else PI * 0.5 - 0.06 - 0.20 * rng.randf()
			if from > 0.0 and not nape:
				start = 0.62 + 0.45 * rng.randf()
			var top := centre.y + sin(start) * HumanPortrait.cask_at(cask, az, start)
			var free := low < centre.y
			for j in rows:
				var v := float(j) / (rows - 1)
				# No alto a mecha anda pelo ângulo, para cobrir o crânio por igual; solta, desce pela altura.
				# A parte solta fica com a fração dela no caminho: com metade para todas, a franja que acaba na altura do olho
				# corria deitada até o fim.
				var share_top := clampf(1.3 * start / (1.3 * start + (centre.y - low) / maxf(0.2, top - centre.y)), 0.42, 0.96) if free else 1.0
				var y: float
				if v < share_top and free:
					y = centre.y + sin(start * (1.0 - v / share_top)) * (top - centre.y) / sin(start)
				elif free:
					y = lerpf(centre.y, low, (v - share_top) / (1.0 - share_top))
				else:
					var end := asin(clampf((low - centre.y) / (top - centre.y) * sin(start), -0.9, 0.999))
					y = centre.y + sin(lerpf(start, end, v)) * (top - centre.y) / sin(start)
				# A risca só existe na frente: atrás a mecha desce a prumo, sem abrir um V na nuca.
				var open := lerpf(0.85, 1.0, smoothstep(1.3, 2.5, absf(az)))
				var a := lerpf(part + (az - part) * lerpf(open, 0.30, front), az, smoothstep(0.0, 0.95, v))
				a += sweep * smoothstep(0.05, 0.55, v)
				if tucked and absf(az) < 1.75:
					# A mecha da têmpora passa por trás da orelha e mostra a orelha inteira.
					a = lerpf(a, (1.86 + 0.25 * seed_v) * (1.0 if az >= part else -1.0), smoothstep(0.15, 0.72, v))
				var el := start
				for step in 6:
					el = asin(clampf((y - centre.y) / HumanPortrait.cask_at(cask, a, el), -0.95, 0.999))
				var held := maxf(el, -0.10)
				var room := 0.09 if nape else _thickness(thick, a, el) * unit * lerpf(1.0, 0.45, front * smoothstep(0.9, 0.3, el))
				if not cut.is_empty() and not nape:
					room = clampf(lerpf(float(cut.volume_lado), float(cut.volume), smoothstep(0.35, 1.25, el)) * 0.085, 0.05, 0.34) * unit * lerpf(1.0, 0.55, front)
				# Dos lados a mecha passa por cima da orelha.
				var ear := 0.0 if nape else 0.20 * smoothstep(0.86, 0.98, absf(sin(a))) * smoothstep(0.75, 0.15, el)
				var lift := maxf(maxf(0.030, ear * unit) + 0.012 * layer, room * share)
				if nape:
					# Nasce rente à cabeça, sem degrau com o cabelo curto.
					lift *= lerpf(0.25, 1.0, smoothstep(0.0, 0.4, v))
				var r := HumanPortrait.cask_at(cask, a, held) + lift
				var out := Vector3(cos(a), 0.0, sin(a))
				var at := centre + out * (r * cos(held))
				at.y = centre.y + r * sin(el) if el >= -0.10 else y
				if el < -0.10:
					# Solta: cai reta e fecha para o pescoço.
					var drop := clampf((centre.y - y) / 0.75, 0.0, 1.0)
					at -= out * ((0.10 + 0.12 * absf(out.z)) * drop * drop + 0.03 * seed_v * drop)
					if not cut.is_empty():
						# Abaixo do pescoço o cabelo comprido abre de novo: descansa no ombro e se espalha nas costas.
						var rest := smoothstep(0.34, 0.82, centre.y - y)
						at += Vector3(-0.10 * rest * smoothstep(0.2, -0.8, out.x), 0.0, out.z * (0.26 + 0.14 * seed_v) * rest + (seed_v - 0.5) * 0.20 * rest)
					# A ponta repicada vira para fora.
					at += out * 0.11 * maxf(0.0, seed_v - 0.35) * smoothstep(0.80, 1.0, v) * (0.4 + 0.3 * layer)
				var ripple := (0.030 if curls else (0.022 if wavy else 0.009)) * sin(wave + v * (15.0 if curls else (9.0 if wavy else 5.0))) * smoothstep(0.15, 0.6, v)
				at += Vector3(-out.z, 0.0, out.x) * ripple * 1.5 + out * ripple * 0.5
				path.append(at)
			var side := Vector3(-sin(az + sweep), 0.0, cos(az + sweep))
			var face := Vector3(cos(az + sweep), 0.25, sin(az + sweep)).normalized()
			var half := lerpf(0.034, 0.018, layer * 0.5) * (1.7 if _compact else 1.0)
			_ribbon(path, side, face, half * rng.randf_range(0.8, 1.15), seed_v, 0.50 + 0.22 * layer, 0.72)


## Espessura do cabelo (dm) naquela direção, pelo contorno da foto. Na nuca e na testa a foto não mostra
## o perfil: vale a média dos dois lados.
static func _thickness(rim: PackedFloat32Array, az: float, el: float) -> float:
	if rim.is_empty():
		return 0.10
	var tip := minf(PI * 0.5 - el, 1.95)
	var read := func(a: float) -> float:
		var x := clampf((a / HumanPortrait.RIM_A * 0.5 + 0.5) * (rim.size() - 1), 0.0, rim.size() - 1.001)
		return lerpf(rim[int(x)], rim[int(x) + 1], x - int(x))
	var own: float = read.call(tip * (1.0 if sin(az) >= 0.0 else -1.0))
	var other: float = read.call(-tip * (1.0 if sin(az) >= 0.0 else -1.0))
	return clampf(lerpf((own + other) * 0.5, own, absf(sin(az))), 0.05, 0.30)


## Linha do couro em volta da cabeça: até que altura (radianos a partir do meio do crânio) nasce cabelo naquele azimute.
static func _hairline(az: float) -> float:
	var a := absf(az)
	if a < 0.8:
		return lerpf(0.74, 0.60, a / 0.8)
	if a < 1.35:
		return lerpf(0.60, 0.20, (a - 0.8) / 0.55)
	return lerpf(0.20, -0.36, clampf((a - 1.35) / 1.0, 0.0, 1.0))


## Trança solta, twist e dread: cada corda nasce no seu ponto do couro, corre por cima do crânio do próprio atleta e cai
## quando ele acaba. As de cima passam por fora das de baixo.
func _cords(cut: Dictionary, rng: RandomNumberGenerator, cask: Dictionary) -> void:
	var unit: float = cask.un
	var centre: Vector3 = cask.centro
	var total := float(cut.cm) * 0.1 * unit
	var count := 52 if _compact else (150 if _ultra else 92)
	if bool(cut.alto):
		count = int(count * 0.72)
	# Menos cordas, cada uma mais grossa: o couro continua coberto.
	var radius := maxf(float(cut.mm) * 0.005, [0.062, 0.050, 0.041][0 if _compact else (2 if _ultra else 1)]) * unit
	var rows := 7 if _compact else (13 if _ultra else 10)
	if total < 1.1 * unit:
		rows = 4 if _compact else 6
	var floor_el := 0.52 if bool(cut.alto) else -0.36
	var side_of := 1.0 if rng.randf() < 0.5 else -1.0
	var part := rng.randf_range(0.0, 0.22) * side_of
	var placed := 0
	var k := 0
	while placed < count and k < count * 4:
		k += 1
		# Sequência de duas dimensões que não se alinha: com o mesmo passo nas duas as cordas saíam em espiral.
		var el := asin(lerpf(sin(floor_el), 0.985, fposmod(0.5 + k * 0.7548777 + rng.randf() * 0.02, 1.0)))
		var az := wrapf((fposmod(0.5 + k * 0.5698403, 1.0) + rng.randf() * 0.02) * TAU, -PI, PI)
		if el < maxf(floor_el, _hairline(az)):
			continue
		placed += 1
		var out := Vector3(cos(az) * cos(el), sin(el), sin(az) * cos(el))
		var at := out * (HumanPortrait.cask_at(cask, az, el) + radius * 0.2)
		var over := smoothstep(floor_el, 1.45, el)
		var long := total * rng.randf_range(0.84, 1.08)
		# Passo curto na raiz e comprido na ponta: a corda dobra logo que sai do couro, sem fazer arco no ar.
		var heading := out * (1.25 if bool(cut.em_pe) else lerpf(0.62, 0.26, smoothstep(1.0 * unit, 2.0 * unit, total)))
		if bool(cut.tras):
			heading += Vector3(-1.0, 0.10, 0.0)
		else:
			# Da risca para os dois lados; na frente ela abre antes de cair, e o rosto fica livre.
			var turn := signf(out.z - part) if absf(out.z - part) > 0.02 else side_of
			heading += Vector3(0.0, -0.15, turn * 0.95 * smoothstep(-0.25, 0.35, out.x)) + Vector3(-0.25, 0.0, 0.0) * smoothstep(0.1, 0.8, out.x)
		heading = heading.normalized()
		var path := [centre + at]
		for j in rows:
			var droop := (0.10 if bool(cut.em_pe) else 0.46) + 0.30 * float(j) / rows
			heading = (heading + Vector3.DOWN * droop).normalized()
			at += heading * long / rows * lerpf(0.36, 1.64, float(j) / maxi(1, rows - 1))
			var far := at.length()
			if far > 0.001:
				var e := asin(clampf(at.y / far, -1.0, 1.0))
				var a := atan2(at.z, at.x)
				var wall: float = HumanPortrait.cask_at(cask, a, maxf(e, -0.20)) + radius * (1.0 + 2.1 * over)
				# A orelha: a corda passa por cima.
				wall += 0.13 * unit * smoothstep(0.90, 1.0, absf(sin(a))) * smoothstep(0.35, 0.0, absf(e + 0.05))
				if far < wall:
					var was: Vector3 = path[-1] - centre
					at = at / far * wall
					heading = (at - was).normalized()
			path.append(centre + at)
		_rope(path, radius * rng.randf_range(0.86, 1.14), rows, 4 if _compact else 5, rng.randf())


func _dreads(hs: Dictionary, rng: RandomNumberGenerator, cut: String) -> void:
	var length := clampf(float(hs.get("back", 0.2)), 0.2, 1.0)
	var width := clampf(float(hs.get("side", 0.08)), 0.02, 0.21)
	var fine := 0.026 if HairShape._has(cut, ["trança", "braids", "twist"]) else 0.036
	for layer in 2:
		var n := (12 if layer == 0 else 10) if _compact else (17 if layer == 0 else 15)
		for i in n:
			var u := 2.0 * (i + 0.5 * layer) / (n - 1) - 1.0
			var a := u * (1.10 + width * 1.6)
			var out := Vector3(-cos(a), 0.0, sin(a))
			var across := Vector3(sin(a), 0.0, cos(a))
			var low := (0.15 + length * 0.80) * rng.randf_range(0.82, 1.07) * (1.0 - 0.2 * u * u)
			var d := 0.38 + width * 0.5 + 0.045 * layer - 0.07 * u * u
			var stray := rng.randf_range(-0.05, 0.05)
			_rope([Vector3(-0.045, 0.26, 0) + out * (d - 0.10), Vector3(-0.045, 0.10, 0) + out * d,
				Vector3(-0.045, lerpf(0.1, -low, 0.45), 0) + out * (d + 0.03) + across * stray * 0.4,
				Vector3(-0.045, -low, 0) + out * (d - 0.02) + across * stray], fine * rng.randf_range(0.86, 1.15), 7 if _compact else 9, 5 if _compact else 6, rng.randf())


## Rabo de cavalo: elástico, miolo fechado e fitas em volta que abrem no meio e afinam na ponta.
func _pony(hs: Dictionary, rng: RandomNumberGenerator) -> void:
	var width := clampf(0.085 + float(hs.get("side", 0.0)) * 0.15, 0.08, 0.13)
	var curls := bool(hs.get("curly", false))
	_band(width * 0.72)
	var spine := [Vector3(0.05, 0.0, 0.0), Vector3(-0.09, 0.015, 0.0), Vector3(-0.19, -0.06, 0.0), Vector3(-0.235, -0.22, 0.0),
		Vector3(-0.235, -0.42, 0.0), Vector3(-0.215, -0.60, 0.0), Vector3(-0.205, -0.76, 0.0)]
	var girth := [1.1, 0.62, 0.95, 1.12, 1.0, 0.72, 0.34]
	for ring in 3:
		var n := int([6, 8, 10][ring] if _compact else [9, 13, 15][ring])
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var out := Vector3(cos(a), 0.0, sin(a))
			var across := Vector3(-sin(a), 0.0, cos(a))
			var cutoff := rng.randf_range(0.79, 1.065)
			var wave := rng.randf_range(-PI, PI)
			var path := []
			for j in spine.size():
				var v := float(j) / (spine.size() - 1)
				var at: Vector3 = spine[j]
				at.y = at.y * lerpf(1.0, cutoff, v)
				# Perto do elástico o rabo corre para trás: o volume abre para cima e para os lados.
				var face := Vector3(out.x * smoothstep(0.1, 0.4, v), out.x * (1.0 - smoothstep(0.1, 0.4, v)), out.z)
				var ripple := sin(wave + v * (14.0 if curls else 5.0)) * (0.031 if curls else 0.017) * v
				path.append(at + face * (width * float(girth[j]) * (0.42 + 0.27 * ring) + ripple) + across * ripple)
			# Um ponto entre controles arredonda a dobra acima do elástico.
			var curve := _curve(path)
			var total := curve.get_baked_length()
			path.clear()
			var segments := 9 if _compact else (21 if _ultra else 13)
			for j in segments + 1:
				path.append(curve.sample_baked(total * float(j) / segments))
			var strand_seed := rng.randf()
			_ribbon(path, across, out, width * (0.63 if _compact else 0.49), strand_seed, 0.5 + 0.25 * ring)
			if _ultra and ring == 2:
				_flyaway(path, across, out, strand_seed)


## As pontas separam-se da curva principal sem alterar a semente das
## mechas seguintes. A primeira amostra continua presa à própria raiz.
func _flyaway(path: Array, across: Vector3, out: Vector3, phase: float) -> void:
	var strand := []
	for j in path.size():
		var v := float(j) / (path.size() - 1)
		var angle := phase * TAU + v * 9.6
		var radius := smoothstep(0.0, 0.37, v) * (0.022 + 0.015 * v)
		strand.append(path[j] + radius * (out * (0.72 + 0.43 * sin(angle)) + across * cos(angle)))
	_ribbon(strand, across, out, 0.0047, phase + 0.36, 0.99)


func _band(radius: float) -> void:
	_tube([Vector3(-0.055, 0.012, 0), Vector3(-0.085, 0.012, 0), Vector3(-0.115, 0.008, 0)], [radius * 0.96, radius * 1.10, radius * 0.96], 12, 2.0, 0.0, Color(0.05, 0.05, 0.06))


## Trança de três pernas: cada perna percorre um oito deitado, uma passando por cima da outra.
func _plait(knobs: Array, radius: float, seed_: float) -> void:
	var curve := _curve(knobs)
	var total := curve.get_baked_length()
	var turns := total / (radius * 4.4)
	var steps := int(ceil(turns * (8.0 if _compact else (18.0 if _ultra else 12.0))))
	for leg in 3:
		var path := []
		var sizes := []
		for i in steps + 1:
			var v := float(i) / steps
			var at := curve.sample_baked(v * total)
			var along := (curve.sample_baked(minf(total, v * total + 0.02)) - curve.sample_baked(maxf(0.0, v * total - 0.02))).normalized()
			var out := along.cross(Vector3.BACK).normalized()
			var ph := TAU * ((v + 0.16 * v * (v - 1.0)) * turns + leg / 3.0)
			var taper := lerpf(1.0, 0.55, v) * (1.0 - 0.75 * smoothstep(0.95, 1.0, v))
			path.append(at + (Vector3.BACK * sin(ph) * 0.80 + out * sin(ph * 2.0) * 0.36) * radius * taper)
			sizes.append(radius * (0.62 + 0.044 * sin(ph + seed_ * TAU)) * taper)
		_tube(path, sizes, 5 if _compact else (9 if _ultra else 7), 1.0, seed_ + leg * 0.31)
	# Elástico e o tufo que sobra embaixo.
	var tip := curve.sample_baked(total * 0.97)
	for i in 6:
		var a := TAU * i / 6.0
		var out := Vector3(cos(a), 0.0, sin(a))
		_ribbon([tip + out * radius * 0.15, tip + out * radius * 0.42 + Vector3.DOWN * 0.05, tip + out * radius * 0.3 + Vector3.DOWN * 0.12],
			Vector3(-sin(a), 0, cos(a)), out, radius * 0.4, seed_ + i * 0.17, 0.9)


func _rope(knobs: Array, radius: float, rows: int, sides: int, seed_: float) -> void:
	var curve := _curve(knobs)
	var total := curve.get_baked_length()
	var path := []
	var sizes := []
	if _ultra:
		rows += 5
		sides += 2
	for i in rows + 1:
		var v := float(i) / rows
		path.append(curve.sample_baked(v * total))
		sizes.append(radius * (1.0 - 0.75 * smoothstep(0.90, 1.0, v)))
	_tube(path, sizes, sides, 1.0, seed_)


func _curve(knobs: Array) -> Curve3D:
	var c := Curve3D.new()
	c.bake_interval = 0.01 if _ultra else 0.02
	for i in knobs.size():
		var pull: Vector3 = (knobs[mini(i + 1, knobs.size() - 1)] - knobs[maxi(i - 1, 0)]) * 0.17
		c.add_point(knobs[i], -pull, pull)
	return c


func _tube(path: Array, sizes: Array, sides: int, kind: float, seed_: float, tone := Color.WHITE) -> void:
	var base := _pts.size()
	var run := 0.0
	for i in path.size():
		var along: Vector3 = (path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var x := along.cross(Vector3.BACK)
		x = x.normalized() if x.length() > 0.05 else along.cross(Vector3.RIGHT).normalized()
		var z := x.cross(along).normalized()
		if i > 0:
			run += (path[i] as Vector3).distance_to(path[i - 1])
		for k in sides + 1:
			var a := TAU * k / sides
			var n := x * cos(a) + z * sin(a)
			_put(path[i] + n * float(sizes[i]), n, Vector2(float(k) / sides, run / maxf(0.001, float(sizes[0]))), Vector2(kind, seed_), tone if kind > 1.5 else Color(0.89, 0.5 + 0.5 * along.x, 0.5 + 0.5 * along.z))
			if i > 0 and k > 0:
				var q := base + i * (sides + 1) + k
				_tri.append_array([q - sides - 2, q, q - sides - 1, q - sides - 2, q - 1, q])


## Fita de três colunas levemente abaulada. `depth` clareia as camadas de fora.
func _ribbon(path: Array, across: Vector3, out: Vector3, half: float, seed_: float, depth: float, taper := 0.59) -> void:
	var base := _pts.size()
	for i in path.size():
		var v := float(i) / (path.size() - 1)
		var w := half * (0.71 + 0.29 * sin(v * PI)) * (1.0 - 0.96 * smoothstep(taper, 1.0, v))
		var along: Vector3 = (path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		if along.is_zero_approx():
			along = Vector3.DOWN
		# Acompanhar a curva também na dobra do rabo perto do elástico.
		var axis := across - along * along.dot(across)
		if axis.length_squared() < 0.018:
			axis = along.cross(Vector3.BACK)
		var turn := 0.46 * sin(v * 5.0 + 18.0 * seed_) * v
		axis = (axis.normalized() if axis.length_squared() > 1e-8 else Vector3.BACK).rotated(along, turn)
		var n := axis.cross(along)
		if n.dot(out) < 0.0:
			n = -n
		var data := Color(depth, 0.5 + 0.5 * along.x, 0.5 + 0.5 * along.z)
		for k in 3:
			var u := float(k) - 1.0
			_put(path[i] + axis * u * w - n * absf(u) * w * 0.31, (n + axis * u * 0.60).normalized(), Vector2(k * 0.5, v), Vector2(0.0, seed_), data)
			if i > 0 and k > 0:
				var q := base + i * 3 + k
				_tri.append_array([q - 4, q - 3, q, q - 4, q, q - 1])


## Coque: a massa dá a volta no elástico, com as mechas em espiral.
func _coil(r: Rig2D) -> void:
	var curly := bool(r.hair_shape.get("curly", false))
	var woven := String(r._hair_style.get("knot", "")) == "woven"
	var groups := 13.0 if curly else (9.0 if woven else 5.0)
	var phase := float(int(r.face.get("hair_seed", 5)) % 31) * 0.611
	var sides := 29 if _compact else (56 if _ultra else 40)
	var rows := 11 if _compact else (21 if _ultra else 15)
	for j in rows:
		var v := float(j) / (rows - 1)
		var arc := v * PI
		for i in sides + 1:
			var a := TAU * i / sides
			var spin := (a + v * 1.9 + 0.09 * sin(a * 3.0 + phase)) * groups
			var fold := sin(arc) * (0.95 + (0.09 if curly else 0.05) * sin(spin))
			if curly:
				fold += sin(arc) * 0.05 * sin(2.77 * arc + 11.0 * a + phase)
			var y := -0.80 * cos(arc) - smoothstep(0.81, 1.0, v) * 0.26 + 0.05 * fold * cos(spin)
			var p := Vector3(cos(a) * fold, y, sin(a) * fold * 0.94)
			var groove := 0.62 + 0.38 * (0.5 + 0.5 * sin(spin))
			_put(p, (p + Vector3(0, 0.1 * cos(arc), 0)).normalized() if p.length() > 0.01 else Vector3.UP, Vector2(spin / TAU, v * 2.0), Vector2(1.0, phase), Color(groove, groove, groove))
			if i > 0 and j > 0:
				var q := j * (sides + 1) + i
				_tri.append_array([q - sides - 2, q - sides - 1, q, q - sides - 2, q, q - 1])


## Uma mecha de `hair_fall.gd`: fita de três colunas (duas no perfil leve), com a raiz fechada e a ponta aberta pela folha.
## `mark` é a coluna da folha mais a sorte da mecha, em oitavos; `long` o comprimento em dm.
func lay(path: Array, outs: Array, half: float, mark: float, depth: float, long: float, sheet_len: float, light: bool) -> void:
	var base := _pts.size()
	var n := path.size()
	var wide := 2 if light else 3
	var run := 0.0
	var total := 0.0
	for i in range(1, n):
		total += (path[i] as Vector3).distance_to(path[i - 1])
	# A ponta da mecha é sempre a ponta da folha.
	var start := maxf(0.0, 1.0 - long / sheet_len)
	for i in n:
		if i > 0:
			run += (path[i] as Vector3).distance_to(path[i - 1])
		var v := run / maxf(total, 1e-5)
		var along: Vector3 = (path[mini(n - 1, i + 1)] - path[maxi(0, i - 1)]).normalized()
		var out: Vector3 = outs[i]
		out = (out - along * out.dot(along)).normalized()
		var axis := along.cross(out)
		var w := half * (0.55 + 0.45 * smoothstep(0.0, 0.16, v))
		var data := Color(depth, 0.5 + 0.5 * along.x, 0.5 + 0.5 * along.z, v)
		for k in wide:
			var u := 2.0 * k / (wide - 1) - 1.0
			_put(path[i] + axis * u * w - out * absf(u) * w * 0.34, (out + axis * u * 0.62).normalized(), Vector2(0.5 + 0.5 * u, lerpf(start, 1.0, v)), Vector2(0.0, mark), data)
			if i > 0 and k > 0:
				var q := base + i * wide + k
				_tri.append_array([q - wide - 1, q - wide, q, q - wide - 1, q, q - 1])


func taken() -> Array:
	return [_pts, _nrm, _uv, _kind, _col, _tri]


func give(a: Array) -> void:
	_pts = a[0]
	_nrm = a[1]
	_uv = a[2]
	_kind = a[3]
	_col = a[4]
	_tri = a[5]


func _put(p: Vector3, n: Vector3, uv: Vector2, kind: Vector2, tone: Color) -> void:
	_pts.append(p)
	_nrm.append(n)
	_uv.append(uv)
	_kind.append(kind)
	_col.append(tone)
