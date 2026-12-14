extends SceneTree
## Medidas do rosto montado, normalizadas como no PortraitView. Comprimento
## do nariz da pupila à base e filtro da base ao lábio superior, em meias
## alturas da cabeça. Confere filtro, olhos e boca contra o contorno de cada rosto.
## godot --headless --path . --script res://tools/face_proportion_probe.gd -- [--n=400] [--fem]
const ETH_KEYS := ["nor", "eur", "med", "arb", "lat", "and", "mix", "afr", "eas", "sas", "hae", "pac", "sea", "slv", "bal",
	"cel", "cau", "naf", "cas", "nil", "mel", "sah"]


func _pct(a: Array, q: float) -> float:
	a.sort()
	return float(a[clampi(int(q * (a.size() - 1)), 0, a.size() - 1)])


## A silhueta pode estar correta e ainda assim a câmera distorcer um
## dos olhos. Mede os dois no espaço da foto, depois de todas as rotações.
func _photo(view: PortraitView) -> Vector3:
	view._build_projection()
	var axis := Vector2.ZERO
	var mid := Vector2.ZERO
	var widths := Vector2.ZERO
	for sx: float in [-1.0, 1.0]:
		var center := Vector2(view._hc.x + sx * view._X * view._fw, view._orbit_y(sx))
		var offset := Vector2(view._EW * view._fw, 0.0)
		var pos := view._project_head(center)
		axis += sx * pos
		mid += pos * 0.5
		widths[0 if sx < 0.0 else 1] = view._project_head(center - offset).distance_to(view._project_head(center + offset))
	var nose := view._project_head(view._px(view._ND, view._N))
	var drift := absf((nose - mid).dot(axis.normalized())) / maxf(axis.length(), 0.01)
	var diff := maxf(widths.x, widths.y) / maxf(0.01, minf(widths.x, widths.y)) - 1.0
	return Vector3(absf(rad_to_deg(axis.angle())), 100.0 * diff, 100.0 * drift)


## A expressão controla a contração e a abertura, sem remodelar a
## anatomia, trocar a barba ou consumir o sorteio da próxima pessoa.
func _expressions(fem: bool) -> int:
	var failures := 0
	var previous := {}
	for ex in FaceGen.EXPRESSIONS.size():
		var look := {"fem": fem, "hs": 433 if fem else 420, "bd": 268, "ex": ex}
		var f := FaceGen.features(21903, 1, 28, look)
		var signature := VisualIdentity.signature(f)
		if previous.is_empty():
			previous = {"signature": signature, "beard": f.beard, "style": f.style, "flow": f.crown_flow}
		if f.expr != ex or f.beard != previous.beard or f.style != previous.style or f.crown_flow != previous.flow or signature != previous.signature:
			print("Expressão alterou a identidade ", ex)
			failures += 1
		if (ex == 2) != (f.teeth > 0.0) or (ex in [2,12]) != (f.mouth_open > 0.0):
			print("Abertura incompatível ", ex)
			failures += 1
		if not is_finite(f.masseter + f.jaw_clench + f.chin_pad + f.buccal) or not is_equal_approx(clampf(f.jaw_clench, 0.0, 1.0), f.jaw_clench):
			failures += 1
	return failures


func _initialize() -> void:
	var n := 400
	var fem := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a == "--fem":
			fem = true
	var view := PortraitView.new()
	var failures := _expressions(fem)
	var count := 0
	var roll: Array = []
	var gap: Array = []
	var drift: Array = []
	n = maxi(n, 1)
	print("eth   nariz p5/med/p95        filtro p5/med/p95")
	for e in FaceGen.ETH_COUNT:
		var nl: Array = []
		var ph: Array = []
		for i in n:
			var look := {"fem": true} if fem else {}
			var f := FaceGen.features(1000 + i * 7919, e, 22 + i % 15, look)
			view._f = f
			view._setup(Vector2.ZERO, 220.0)
			nl.append(view._N - view._E)
			var philtrum := view._M - view._N - FaceGen.lip_heights(f).x
			ph.append(philtrum)
			count += 1
			var zygoma := view._hw(0.06)
			var aspect := view._fh / (view._fw * zygoma)
			var jaw := view._hw(view._M)
			var bad := not is_finite(aspect) or aspect < 1.15 or aspect > 1.90
			bad = bad or philtrum < FaceGen.PHILTRUM_MIN - 0.0001
			bad = bad or view._X + view._EW > zygoma * 0.84 or view._X - view._EW < zygoma * 0.1
			bad = bad or view._MW >= jaw or view._M + FaceGen.lip_heights(f).y >= 1.0 + float(f.chin_len)
			if bad:
				if failures < 4:
					print("Fora do contorno ", ETH_KEYS[e], " nº ", i, " proporção ", aspect, " filtro ", philtrum)
				failures += 1
		print("%s   %.3f %.3f %.3f     %.3f %.3f %.3f" % [ETH_KEYS[e], _pct(nl, 0.05), _pct(nl, 0.5), _pct(nl, 0.95), _pct(ph, 0.05), _pct(ph, 0.5), _pct(ph, 0.95)])
		# Limita a grade 3D às primeiras oito fotos por grupo. A amostra da
		# câmera varia a semente por grupo, além do formato e da pigmentação.
		for i in mini(8, n):
			view._f = FaceGen.features(1000 + i * 7919 + e * 127, e, 22 + i, {"fem": fem})
			view._setup(Vector2.ZERO, 220.0)
			var photo := _photo(view)
			roll.append(photo.x)
			gap.append(photo.y)
			drift.append(photo.z)
			if not photo.is_finite() or photo.x > 2.0 or photo.y > 10.0 or photo.z > 13.0:
				failures += 1
				print("Distorção da foto ", ETH_KEYS[e], " nº ", i, " ", photo)
	print("Fotos %d | inclinação p95 %.2f° | diferença de largura dos olhos med/p95/máx %.2f/%.2f/%.2f%% | desvio nasal p95 %.2f%%" % [gap.size(), _pct(roll, 0.95), _pct(gap, 0.5), _pct(gap, 0.95), _pct(gap, 1.0), _pct(drift, 0.95)])
	for side: float in [-1.0, 1.0]:
		var custom := {"fem": fem, "portrait_turn": side, "portrait_roll": -side, "portrait_pitch": side, "deviation": side}
		view._f = FaceGen.features(1245, 0, 34, custom)
		view._setup(Vector2.ZERO, 220.0)
		var photo := _photo(view)
		if not photo.is_finite() or photo.y > 25.0 or not is_equal_approx(view._ND, 0.096 * side):
			failures += 1
			print("Distorção da foto manual ", side, " ", photo)
		for key: String in ["portrait_turn", "portrait_roll", "portrait_pitch"]:
			if not is_equal_approx(view._f[key], custom[key]):
				failures += 1
				print("Controle manual ignorado ", key)
	view.free()
	print("Rostos ", count, " falhas ", failures)
	quit(1 if failures else 0)
