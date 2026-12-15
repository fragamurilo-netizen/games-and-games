extends SceneTree
## godot --headless --path . --script res://tools/competition_tv_probe.gd
const TV := preload("res://scripts/ui/fight2d/competition_tv.gd")
const FRAMES := [Vector2(240, 180), Vector2(320, 568), Vector2(360, 236), Vector2(390, 844),
	Vector2(424, 300), Vector2(720, 320), Vector2(960, 540), Vector2(1080, 466), Vector2(1920, 1080)]
var failures := 0
var samples := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var package := TV.new()
	var formats := {}
	for key: String in TV.FORMATS:
		var idn := {"key": key, "name": key}
		if key in ["pfl", "one", "vfl", "zen"]:
			idn = {"key": "reg", "name": key, "league": "vfl" if key in ["pfl", "vfl"] else "zen", "logo": key.to_upper()}
		package.configure(OrgLook.of(idn))
		_check(package.style == TV.FORMATS[key], "Identidade errada em " + key)
		formats[package.style] = true
		_layouts(package)
	# Mundo real (3.13.0): cada família pedida pela ficha da casa, inclusive a barra fina.
	for fam: String in RealOrgs.TV:
		var lk := OrgLook.of({"key": "reg", "name": "real-" + fam})
		lk = lk.duplicate()
		lk["tv"] = fam
		package.configure(lk)
		_check(package.style == int(RealOrgs.TV[fam]), "Família real errada em " + fam)
		formats[package.style] = true
		_layouts(package)
	_check(formats.size() == 7, "Família de placar sem cobertura")
	var house := Promotions.ident_of_name(null, "Manaus Fight Night 12")
	package.configure(OrgLook.of(house))
	var style := package.style
	package.configure(OrgLook.of(Promotions.ident_of_name(null, "Manaus Fight Night 14")))
	_check(style == package.style, "A série mudou de identidade entre edições")
	_layouts(package)
	var stage := FightStage2D.new()
	stage.bug = {"a":"DE SÁ E ALBUQUERQUE", "b":"SÁNCHEZ DE LOS SANTOS", "ta":"IC", "tb":"15", "r":12, "clock":"0:09", "rounds":12}
	_check(stage._score_visible(), "Placar ausente durante a luta")
	stage._between = true
	_check(not stage._score_visible(), "Placar sobre o intervalo")
	stage._between = false
	stage.replay = {"hl":true}
	_check(not stage._score_visible(), "Placar sobre o replay")
	stage.replay = {}
	stage._act = {"intro":true, "p":0.4}
	_check(not stage._score_visible(), "Placar sobre a apresentação")
	stage._act = {}
	stage._ended = true
	_check(not stage._score_visible(), "Placar sobre o resultado")
	stage.free()
	print("TV: %d combinações em %d formatos, falhas=%d" % [samples, formats.size(), failures])
	quit(1 if failures > 0 else 0)


func _layouts(package: TV) -> void:
	for viewport: Vector2 in FRAMES:
		for with_title: bool in [false, true]:
			var cells := package.layout(viewport.x, viewport.y, with_title)
			_check(cells.has("label") == with_title, "Faixa de título indevida")
			_check(cells.has_all(["a", "b", "clock", "rd", "logo"]), "Informações faltando")
			var bounds := Rect2(Vector2.ZERO, viewport)
			for key in cells:
				var cell: Rect2 = cells[key]
				_check(cell.has_area() and bounds.encloses(cell), "Célula fora do quadro em %s, %s" % [package.signature, viewport])
				for other in cells:
					if key != other:
						_check(not cell.grow(-0.01).intersects(cells[other]), "Sobreposição em %s, %s × %s" % [package.signature, key, other])
			samples += 1
