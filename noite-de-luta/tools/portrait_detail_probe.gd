extends SceneTree
## Verifica os parâmetros do retrato ao trocar corte e expressão e a malha de
## raízes em duas escalas. Executar com --headless --script res://tools/portrait_detail_probe.gd.

var failures := 0


func _check(ok: bool, item: int, cause: String) -> void:
	if not ok:
		failures += 1
		if failures <= 8:
			push_error("%d • %s" % [item, cause])


func _initialize() -> void:
	_run.call_deferred()


func _recovery() -> void:
	var cache := root.get_node("Portraits")
	var w := GameWorld.new()
	w.week = 9
	var f := Fighter.new()
	f.face_seed = 34671
	f.eth = 3
	f.birth_year = w.year() - 29
	f.look = {"marks": 1, "deviation": 0.46, "cauliflower": 0.73}
	var original := f.look.duplicate(true)
	var normal: Dictionary = cache.spec_of(w, f)
	var key: int = cache.key_of(normal, 220)
	_check(not normal.has("recovery"), 0, "marca sem lesão")
	var states := {}
	for kind in ["corte", "nariz", "orbita"]:
		f.injury = {"part": "rosto", "key": kind, "weeks": 4, "w0": 9}
		var snapshot := f.injury.duplicate()
		var previous_side := 0
		for i in 5:
			w.week = 9 + i
			var spec: Dictionary = cache.spec_of(w, f)
			var code: Vector3i = spec.get("recovery", Vector3i.ZERO)
			var id: int = cache.key_of(spec, 220)
			if i == 4:
				_check(not spec.has("recovery"), i, "marca tardia em " + kind)
				continue
			_check(code.y == mini(i + 1, 3) and absi(code.z) == 1, i, "fase de " + kind)
			_check(previous_side == 0 or code.z == previous_side, i, "mudou o lado da lesão")
			previous_side = code.z
			_check(spec.get("temp", false) and key != id, i, "cache de imagem temporária")
			_check(id == cache.key_of(cache.spec_of(w, f), 220), i, "cache instável")
			var view: PortraitView = cache._view(spec, 220)
			# Desde a 3.35.0 todo retrato desenhado leva a pose de estúdio na chave do desenho;
			# o resto do visual tem de chegar intacto à ficha.
			var drawn: Dictionary = view.look.duplicate(true)
			_check(drawn.get("studio_pose", false) == true, i, "pose de estúdio fora da ficha")
			drawn.erase("studio_pose")
			_check(view.recovery == code and drawn == original, i, "lesão ou edição perdida na ficha")
			view.free()
			states[code] = true
		_check(f.look == original and f.injury == snapshot, 0, "dados do atleta alterados")
	_check(states.size() == 9, 0, "três fases para cada lesão facial")
	w.week = 9
	for other in [{}, {"name": "Nariz quebrado", "weeks": 4}, {"part": "rosto", "key": "corte", "w0": 6, "weeks": 0},
			{"part": "mao", "key": "mao", "w0": 9, "weeks": 4}, {"part": "rosto", "key": "nariz", "w0": 10, "weeks": 3}]:
		f.injury = other
		_check(cache.key_of(cache.spec_of(w, f), 220) == key, 0, "cache saudável alterado")
	f.injury = {"part": "rosto", "key": "orbita", "w0": 9, "weeks": 8}
	f.vida["real"] = true
	f.look["drawn_portrait"] = 1
	_check(not cache.spec_of(w, f).has("recovery"), 0, "marca temporária em atleta real")


## A mesma fenda limita a pupila e recorta a luz da pele. Exercita
## os dois lados, incluindo semicerrados, edema e câmera nos extremos.
func _eye_light() -> void:
	var view := PortraitView.new()
	view._silent = true
	view._ml = true
	view._fm = true
	var count := 0
	for ex in FaceGen.EXPRESSIONS.size():
		for side in [-1, 1]:
			var key := 5219 + ex * 8243
			var look := {"fem": side > 0, "ex": ex, "portrait_turn": side, "portrait_pitch": -side}
			view._f = FaceGen.features(key, ex % FaceGen.ETH_COUNT, 21 + ex, look)
			var direction := Vector2.ZERO
			for size_px in [64, 112, 220]:
				view._setup(Vector2.ONE * size_px * 0.5, float(size_px))
				view._build_projection()
				var studio := FaceShade.studio_basis(view)
				_check(is_equal_approx(studio.determinant(), 1.0), ex, "deformação do painel")
				var gaze := view._gaze_vector()
				if size_px == 64:
					direction = gaze
				_check(gaze.is_equal_approx(direction), ex, "direção diferente na miniatura")
				view.recovery = Vector3i.ZERO
				view._eyes()
				var clear := view._eye_fin
				var width := view._fw * view._EW
				var left: float = (clear[0].ic.x - clear[0].c.x) / width
				var right: float = (clear[1].ic.x - clear[1].c.x) / width
				_check(absf(0.5 * (left + right) - gaze.x) < 0.0001, ex, "alvo divergente")
				_check(left > right and left - right < 0.064, ex, "convergência ocular")
				view.recovery = Vector3i(PortraitView.Recovery.ORBIT, 1, side)
				view._eyes()
				var rng := RandomNumberGenerator.new()
				rng.seed = key
				view._brows(rng)
				view._mouth()
				for j in view._mouth_line.size():
					var a := view._mouth_top[j].y
					var b := view._mouth_upper_edge[j].y
					var c := view._mouth_line[j].y
					var d := view._mouth_lo[j].y
					_check(a <= b and b <= c and c <= d, ex, "contornos dos lábios cruzados")
					if j == 0 or j == view._mouth_line.size() - 1:
						_check(is_equal_approx(b, c), ex, "canto aberto fora do sorriso")
				if ex == 11:
					var side_delta := view._malar_lift(1.0) - view._malar_lift(-1.0)
					var raised := view._mouth_line[0].y - view._mouth_line[-1].y
					_check(side_delta * raised > 0.0, ex, "bochecha e sorriso em lados opostos")
				if size_px == 220:
					view._eyes_finish()
					view._nose_finish()
					view._mouth_finish()
				var shade := FaceShade.new()
				shade._setup(view)
				shade._st = clampf(1.45 / view._fw, 0.021, 0.08)
				for index in 2:
					var eye: Dictionary = view._eye_fin[index]
					# O relevo deve acompanhar os dois cantos reais, inclusive
					# no meio sorriso em que só um lado sobe.
					var inner: Vector2 = eye.upper[0]
					var outer: Vector2 = eye.upper[-1]
					var axis := shade._orbit_y[index] * view._fh + view._hc.y
					var rise := shade._orbit_slope[index] * width
					_check(absf(axis - rise - inner.y) < 0.0001 and absf(axis + rise - outer.y) < 0.0001, ex, "luz desalinhada nos cantos do olho")
					_check(absf(inner.y - outer.y) < absf(outer.x - inner.x) * 0.14, ex, "inclinação excessiva do olho")
					var healthy: Dictionary = clear[index]
					var limits := PortraitView._lid_limits(healthy.upper, healthy.lower, healthy.ic.x)
					var opening: float = (limits.y - limits.x) / healthy.ir
					_check(opening > 0.93 and opening < 1.94, ex, "abertura da pálpebra desproporcional à íris")
					var iris: Vector2 = eye.ic
					_check(eye.cornea >= 0.91 and eye.cornea <= 1.0, ex, "projeção da íris")
					_check(is_equal_approx(eye.cornea, clear[index].cornea), ex, "edema alterou a córnea")
					_check(view._pupil_ratio() > 0.25 and view._pupil_ratio() < 0.5, ex, "raio da pupila")
					for j in range(1, eye.upper.size() - 1):
						_check(eye.upper[j].y < eye.lower[j].y, ex, "pálpebras cruzadas")
					var q := (iris - view._hc) / view._fw
					var lid := PortraitView._lid_limits(eye.upper, eye.lower, iris.x)
					var section := shade._lid_section(q.x, (absf(q.x) - view._X) / view._EW)
					var arc := PortraitView._lid_limits(eye.arch, eye.lower, iris.x)
					for pt: Vector2 in view._brow_paths[index]:
						var above := PortraitView._lid_limits(eye.arch, eye.lower, pt.x)
						_check(pt.y < above.x, ex, "sobrancelha atravessou a dobra do olho")
					_check(absf(section.z * view._fw + view._hc.y - arc.x) < 0.0001 and arc.x < lid.x, ex, "dobra fora do tarso")
					_check(absf(iris.x - clear[index].ic.x) < 0.0001, ex, "edema desviou o olhar")
					var glint := view._corneal_glint(eye)
					_check(glint.is_finite() and glint.distance_to(iris) <= 0.59 * eye.ir, ex, "reflexo fora da córnea")
					var a: Vector2 = eye.aperture
					var b: Vector2 = clear[index].aperture
					_check(a.x < b.x and a.y < b.y if index * 2 - 1 == side else a == b, ex, "edema no olho errado")
					_check(iris.y > lid.x and iris.y < lid.y and Geometry2D.is_point_in_polygon(iris, eye.sclera), ex, "pupila fora da abertura")
					_check(shade._aperture(q) > 0.5, ex, "luz da pele sobre a pupila")
					_check(shade._aperture(Vector2(q.x, (lid.x - view._hc.y) / view._fw - shade._st * 1.1)) < 0.001, ex, "sombra do olho na testa")
					_check(view._project_head(iris).is_finite(), ex, "projeção da íris")
					count += 1
	view.free()
	print("Olhos | %d combinações de lado, expressão e escala" % count)


func _gaze() -> void:
	var view := PortraitView.new()
	view._silent = true
	var cases := 0
	for ex in [0, 7, 8, 10, 13]:
		var last := 1.0
		for turn in [-1.0, 0.0, 1.0]:
			view._f = FaceGen.features(18308, 6, 27, {"ex": ex, "portrait_turn": turn, "portrait_roll": 0.0, "portrait_pitch": 0.0})
			view._setup(Vector2.ZERO, 220.0)
			view._build_projection()
			var direction := view._gaze_vector()
			_check(direction.x < last, ex, "olhos sem compensar a rotação da cabeça")
			last = direction.x
			if is_zero_approx(turn):
				if ex == 10:
					_check(is_zero_approx(direction.x), ex, "concentração fora do eixo")
				elif ex == 8 or ex == 13:
					_check(direction.x * view._f.gaze > 0.05, ex, "desvio do olhar")
				elif ex == 7:
					_check(direction.y > 0.1, ex, "olhar cansado")
			cases += 1
	view.free()
	print("Direção | %d poses" % cases)


func _cache_scope() -> void:
	var cache := root.get_node("Portraits")
	_check(cache._cache_root_allowed(cache.DIR), 0, "raiz do cache")
	for other in ["", ".", "/", "res://", "user://", "user://cache", cache.DIR + "/..", cache.DIR + "/v1", cache.DIR + "2"]:
		_check(not cache._cache_root_allowed(other), 0, "raiz de cache indevida " + other)
	for other in ["AGENTS.md", "manual.webp", "folder/32.webp", "../1.webp", "cache", "34.webp.txt", "v00"]:
		_check(not cache._portrait_file(other), 0, "arquivo indevido " + other)
	_check(cache._portrait_file("0.webp") and cache._portrait_file("4294967295.webp"), 0, "chave de cache não reconhecida")


## A pose pertence ao retrato, não ao atleta. Valida duas montagens em
## sequência, a troca para um uso sem pose e o isolamento das três camadas.
func _drawn_card() -> void:
	var view := PortraitView.new()
	view.stage = false
	view.athlete_portrait = true
	view.size = Vector2.ONE * 112
	var look := {"studio_pose": true, "ex": 10, "fem": 0}
	var saved := look.duplicate(true)
	view.set_face(5219, 1, 29, look)
	var first := view.build_layers()
	var pose := view._projection.duplicate()
	var brow: PackedVector2Array = view._brow_paths[0].duplicate()
	var center: Vector2 = view._eye_fin[0].ic
	_check(view._drawn_card and not is_zero_approx(view._turn), 0, "postura perdida na ficha")
	view.build_layers()
	_check(pose == view._projection and brow == view._brow_paths[0], 0, "pose instável")
	_check(center.is_equal_approx(view._eye_fin[0].ic), 0, "olhar instável")
	view.athlete_portrait = false
	var other := view.build_layers()
	_check(not view._drawn_card and is_zero_approx(view._turn), 0, "pose fora da ficha")
	for i in 3:
		_check(first[i][0] != other[i][0], i, "reuso de camada com postura diferente")
	_check(look == saved, 0, "ficha modificou o visual salvo")
	view.free()


## Barba curta com bigode na vista de corpo inteiro. O cabelo atrás
## do ombro e o rosto à frente usam o mesmo enquadramento e expressão.
func _weigh_in() -> void:
	var look := {"hs": FaceGen.H_BALD, "ex": 2, "bd": 129}
	var base := FaceGen.features(86751, 2, 29, look)
	var body := BodyView.new()
	body._generated = true
	body.look = look
	for back in [true, false]:
		var view := BodyView._head_view(back)
		view.athlete_portrait = body._weigh_in()
		view.size = Vector2.ONE * 108
		view.set_face(86751, 2, 29, look)
		view.build_layers()
		_check(view._drawn_card and is_zero_approx(view._turn), 0, "pesagem fora do eixo")
		_check(view._f.style == base.style and view._f.beard == base.beard, 0, "corte e barba na pesagem")
		_check(view._f.teeth == 0.0 and view._f.smile < base.smile, 0, "expressão da pesagem")
		if not back:
			_check(not view._beard_data.is_empty(), 0, "máscara da barba curta ausente")
		view.free()
	body.look = {"geo": {"nw": 1.03}}
	_check(not body._weigh_in(), 0, "pose sobre geometria de referência")
	_check(look.ex == 2 and base.smile > 0.9, 0, "pesagem alterou a expressão original")
	body.free()


func _run() -> void:
	_weigh_in()
	_drawn_card()
	_cache_scope()
	_recovery()
	_gaze()
	_eye_light()
	var view := PortraitView.new()
	var total := FaceGen.HAIR_STYLES.size()
	var beard_total := FaceGen.BEARDS.size()
	var dna := PackedInt64Array()
	var structures := {}
	for i in total:
		var key := 757 + 1103 * i
		var eth := i % FaceGen.ETH_COUNT
		var age := 21 + i % 24
		var fem := i >= beard_total
		var beard := 0 if fem else i
		var look := {"fem": fem, "hs": i, "bd": beard, "ex": i % 6}
		var f := FaceGen.features(key, eth, age, look)
		view._f = f
		view._setup(Vector2.ZERO, 112.0 if i % 2 == 0 else 220.0)
		_check(f.style == i and f.beard == beard, i, "alteração da escolha salva")
		_check(view._hw(view._M) > view._MW, i, "boca fora da mandíbula")
		var next := FaceGen.features(key, eth, age, {"fem": fem, "hs": (i+3) % total, "bd": 0, "ex": (i+2) % 6})
		for trait_name in ["whorl_angle", "fiber_scale", "beard_grain", "orbital_axis", "jaw_plane", "arch_relief"]:
			_check(is_finite(f[trait_name]) and is_equal_approx(f[trait_name], next[trait_name]), i, "mudança de " + trait_name)
		structures[Vector3i(roundi(f.arch_relief * 4), roundi(f.jaw_plane * 2), roundi(f.orbital_axis * 2))] = true
		if i == FaceGen.H_BALD:
			continue
		view._build_cap()
		# A curva do cabelo é aberta. Se a suavização ligar as duas
		# costeletas, a última mecha cruza a têmpora e cobre o olho.
		var left := view._uv(view._cap_pt(0.096, 0.91))
		var right := view._uv(view._cap_pt(0.904, 0.91))
		var top := view._uv(view._cap_pt(0.5, 1.0))
		_check(left.x < -0.58 and right.x > 0.58, i, "mecha atravessa a face")
		_check(top.y < -0.95 and absf(top.x) < 0.17, i, "coroa deslocada")
		var visible := 0
		for j in 9:
			for k in [0.1, 0.47, 0.86]:
				var u := (j + 0.5) / 9.0
				var pos := view._cap_pt(u, k)
				var color := view._hair_col(pos, k, u, 0.14)
				var alpha := view._cap_alpha(pos, k)
				_check(pos.is_finite() and Vector3(color.r, color.g, color.b).is_finite(), i, "mecha inválida")
				_check(is_finite(alpha) and alpha >= 0.0 and alpha <= 1.001, i, "cobertura fora da escala")
				visible += int(alpha > 0.12)
		_check(visible > 0, i, "corte invisível")
	_check(structures.size() > 25, total, "pouca variação de relevo")
	for i in 528:
		var f := FaceGen.features(1000 + i * 7919, i % FaceGen.ETH_COUNT, 21 + i % 18, {"fem": i % 3 == 0})
		dna.append(hash(VisualIdentity.signature(f)))
	view.free()
	print("Retratos | %d cortes, %d barbas, %d combinações de relevo | DNA de %d atletas = %d | falhas %d" %
		[total, beard_total, structures.size(), dna.size(), hash(dna), failures])
	quit(1 if failures > 0 else 0)
