extends SceneTree
## Tatuagens no criador: o toque na pele volta ao mesmo lugar em que o desenho é pintado, e a ficha escreve e devolve as
## peças do atleta, com as do sorteio antigo, sem mexer no rosto medido dos atletas reais.
## godot --headless --path . --script res://tools/tinta_test.gd

var fails := 0
var checks := 0


func _ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALHA ", what)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	_places()
	_sheet()
	var w: GameWorld = WorldEditorBase.build_now()
	var old := 0
	var real := 0
	for f: Fighter in w.fighters.values():
		if f.look.has("ed"):
			continue
		var has_old := InkDesign._old(f, RealPhotos.model_look(f, w))
		if has_old and old < 12:
			old += 1
			_athlete(f, w, true)
		elif RealPhotos.eligible(f, w) and real < 8:
			real += 1
			_athlete(f, w, has_old)
	_ok(old == 12 and real == 8, "atletas de prova")
	for sex: String in ["m", "f"]:
		_athlete(Workshop.sample(sex), GameWorld.new(), InkDesign._old(Workshop.sample(sex), Workshop.sample(sex).look))
	print("tatuagens: %d conferências, %d falhas" % [checks, fails])
	quit(int(fails > 0))


## O lugar lido é o inverso do que `InkSkin.anchor` pinta.
func _places() -> void:
	for z: String in ["rosto", "cabeca", "nuca", "neck", "mao", "pe"]:
		for s: float in [1.0, -1.0]:
			for at: Vector2 in [Vector2.ZERO, Vector2(-2, -2), Vector2(2, -2), Vector2(-2, 2), Vector2(2, 2)]:
				var a := InkSkin.anchor(z, s, at.x, at.y)
				if a.is_empty():
					continue
				var got := InkTouch.place(a[0], 1 if z == "mao" else (2 if z == "pe" else 0), z)
				_ok(not got.is_empty() and Vector2(got.x, got.y).distance_to(at) < 1.2, "%s %d %s: leu %s" % [z, s, at, got])


func _sheet() -> void:
	for c: Dictionary in InkCatalog.all():
		for z: String in c.partes:
			var it := DesignSpec.piece(DesignSpec.field(InkDesign.fields(), "pecas"), InkDesign.fresh(c.id, z, -1))
			var back := InkCatalog.clean([it])
			_ok(back.size() == 1 and back[0].m == c.id and back[0].z == z and absf(back[0].cm - it.cm) < 0.11, "%s em %s" % [c.id, z])
		_ok(InkPlate.thumb(c.id) != null, c.id + ": miniatura")
	for p: Array in InkDesign.presets():
		_ok(not (p[2].pecas as Array).is_empty() and InkDesign.clean(p[2]) == p[2], "pronta " + String(p[0]))
		_ok(InkDesign.thumb(p[2], Vector2i(132, 96)) != null, "miniatura da pronta " + String(p[0]))
	var code := Workshop.code("tinta", {"nome": "Teste", "autor": "", "dados": InkDesign.presets()[0][2]})
	_ok(Workshop.read_code(code).get("dados", {}) == InkDesign.presets()[0][2], "ida e volta pelo código")


func _drawn(f: Fighter, w: GameWorld) -> Array:
	return RigInk.for_face(Rig2D.from_fighter(w, f, 1.0).face)


func _athlete(f: Fighter, w: GameWorld, old: bool) -> void:
	var who := f.display_name()
	var to := Workshop.double_of(f)
	var was := InkDesign.full(InkDesign.taken_from(f, w))
	_ok(bool(was.tinha) == old, who + ": a ficha sabe das tatuagens antigas")
	var before := _drawn(f, w)
	var d := was.duplicate(true)
	d.pecas.append(DesignSpec.piece(DesignSpec.field(InkDesign.fields(), "pecas"), InkDesign.fresh("rosa_trad", "forearm", -1)))
	InkDesign.put_on(to, d)
	_ok(_drawn(to, w).size() == before.size() + 1 and InkDesign.has_own(to), who + ": peça nova soma às dele")
	_ok(not FaceDesign.touched(to) and PortraitLikeness.key_for(to, w) == PortraitLikeness.key_for(f, w) and Rig2D.from_fighter(w, to, 1.0).face.has("real_key") == Rig2D.from_fighter(w, f, 1.0).face.has("real_key"),
		who + ": o rosto continua o dele")
	to = Fighter.from_dict(JSON.parse_string(JSON.stringify(to.to_dict())))
	var again := InkDesign.full(InkDesign.taken_from(to, w))
	_ok((again.pecas as Array).size() == (d.pecas as Array).size() and bool(again.tinha) == old and bool(again.velhas), who + ": a ficha relê o save")
	if old:
		d.velhas = false
		InkDesign.put_on(to, d)
		_ok(_drawn(to, w).size() == (d.pecas as Array).size(), who + ": as antigas saem (%d de %d)" % [_drawn(to, w).size(), (d.pecas as Array).size()])
		again = InkDesign.full(InkDesign.taken_from(to, w))
		_ok(bool(again.tinha) and not bool(again.velhas), who + ": e a ficha sabe que saíram")
		d.velhas = true
		InkDesign.put_on(to, d)
		_ok(_drawn(to, w).size() == before.size() + 1, who + ": e voltam")
	InkDesign.put_on(to, {})
	_ok(_drawn(to, w).size() == before.size() and not InkDesign.has_own(to) and to.look0.is_empty() == f.look0.is_empty(), who + ": sem nada do jogador volta ao de antes")
