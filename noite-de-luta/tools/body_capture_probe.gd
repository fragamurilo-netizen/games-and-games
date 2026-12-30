extends SceneTree
## godot --headless --script res://tools/body_capture_probe.gd -- --file=/pasta/Corpo.cps.json
const Scan := preload("res://scripts/generation/body_capture.gd")
const Sections := preload("res://scripts/generation/silhouette_sections.gd")
const Study := preload("res://scripts/generation/photo_reference.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, note: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(note)


func _test(d: Dictionary, w: GameWorld, f: Fighter) -> void:
	var snapshot := f.look.duplicate(true)
	var rng_state := w.rng.state
	var report := Scan.fit(d,w,f,1.0)
	_check(not report.is_empty(), "Sem ajuste")
	if report.is_empty():
		return
	_check(snapshot == f.look and rng_state == w.rng.state, "A prévia modificou o atleta")
	_check(report.after <= report.before + 0.001, "A calibração se afastou das medidas")
	print("Medidas ", d.measures.size(), " · ", f.division, " · erro relativo médio em %d proporções %.2f%% → %.2f%%" % [report.sampled,report.before*100.0,report.after*100.0])
	var draft := Fighter.from_dict(f.to_dict().duplicate(true))
	draft.look.merge(report.changes, true)
	VisualIdentity.sync(draft)
	draft.look.sh_length = 0.86
	draft.look.sh_fit = 1.24
	draft.look.sh_saved = {"1":Wardrobe.snapshot(draft.look, Wardrobe.fight_kit(w, draft, true))}
	var save := Fighter.from_dict(JSON.parse_string(JSON.stringify(draft.to_dict())))
	var row := {}
	RosterLook.write(row, draft)
	var imported := Fighter.from_dict(f.to_dict().duplicate(true))
	RosterLook.apply(JSON.parse_string(JSON.stringify(row)), imported)
	for sample: Fighter in [save,imported]:
		_check(sample.height_cm == f.height_cm and sample.reach_cm == f.reach_cm, "A ficha perdeu suas medidas")
		var kit: Dictionary = sample.look.get("sh_saved",{}).get("1",{})
		_check(is_equal_approx(kit.get("sh_length",0.0),0.86) and is_equal_approx(kit.get("sh_fit",0.0),1.24), "Caimento perdido no conjunto")
		var game := Rig2D.from_fighter(w,sample,1.0)
		var studio := Studio._studio_rig(w,sample)
		for r: Rig2D in [game,studio]:
			_check(is_equal_approx(r.kit_length,0.86) and is_equal_approx(r.kit_fit,1.24), "Caimento não chegou à malha")
			var sk := AthleteAnatomy.measure(r.face, sample.height_cm, sample.reach_cm)
			var reach: float = (2.0 * (r.upper_arm + r.forearm + sk.hand) + sk.socket_span) * sk.unit_cm
			_check(absf(reach - sample.reach_cm) < 0.01, "Envergadura em cm")
			var segments := [r.upper_arm,r.forearm,r.thigh_length,r.shin_length]
			for i in 4:
				_check(absf(segments[i]*sk.unit_cm - report.finish[i]) < 0.025, "Segmento %d divergiu da prévia" % i)
	_check(Scan.fit(d,w,f,0.0).is_empty(), "Ajuste a zero")
	var off := Fighter.from_dict(f.to_dict().duplicate(true))
	off.vida.real = true
	_check(Scan.fit(d,w,off,1.0).is_empty(), "Identidade pública")
	_check(Scan.fit(d,w,f,NAN).is_empty(), "Intensidade inválida")


func _direct(w: GameWorld) -> void:
	var image := Image.create(360,500,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	_check(Sections.capture(image).is_empty(), "Fundo vazio")
	# Silhueta sintética com comprimentos e larguras conhecidos.
	for block: Rect2i in [Rect2i(149,0,62,65),Rect2i(161,64,38,22),Rect2i(111,85,138,44),
			Rect2i(130,128,100,47),Rect2i(140,174,80,46),Rect2i(132,219,96,53)]:
		image.fill_rect(block,Color.WHITE)
	for side in [-1,1]:
		for section: Array in [[60,129,30,52],[65,181,24,50],[67,231,16,25],[28,270,42,87],
				[28,357,32,85],[28,442,18,58]]:
			image.fill_rect(Rect2i(180+side*section[0]-int(section[2]/2),section[1],section[2],section[3]),Color.WHITE)
	var scan := Sections.capture(image)
	_check(not scan.is_empty(), "Leitura sem navegador")
	if scan.is_empty():
		return
	var m: Dictionary = scan.measures
	_check(is_equal_approx(m.waist,0.16) and is_equal_approx(m.shoulder,0.276), "Larguras do tronco")
	_check(is_equal_approx(m.calf,0.064) and is_equal_approx(m.ankle,0.036), "Larguras da perna")
	var result := Scan.fit(scan,w,FighterGenerator.make(w,"M77",74,28,false,"BRA"),0.75)
	_check(not result.changes.has("an_legs") and not result.changes.has("an_arms"), "Silhueta sem articulações inventou comprimentos")
	_check(Sections.capture(image.get_region(Rect2i(0,0,360,259))).is_empty(), "Foto cortada")


func _run() -> void:
	var d := {"format":"CPS1", "photos":2, "measures":{"shoulder":0.284,"arm":0.063,"thigh":0.10,"neck":0.080,"forearm":0.049,
		"ankle":0.041,"hip_level":0.487,"arm_split":0.514,"leg_split":0.526,"chest":0.217,"calf":0.069,"waist":0.169,"hips":0.204,"wrist":0.035}}
	_check(Scan.valid(d), "Ficha válida")
	for pair: Array in [["format","CPM1"],["photos",-2],["photos",1.5],["photos",5],["photos","1"],["measures",null],["measures",{}],["photo","file"]]:
		var bad := d.duplicate(true)
		bad[pair[0]] = pair[1]
		_check(not Scan.valid(bad), "Entrada inválida")
	for x: Variant in [null,"0.5",NAN,INF,-1,[],{},0,7]:
		var bad := d.duplicate(true)
		bad.measures.hip_level = x
		_check(not Scan.valid(bad), "Proporção inválida")
	var clipped := RosterLook._controls({"sh_length":0.22,"sh_fit":2.0})
	_check(is_equal_approx(clipped.sh_length,0.82) and is_equal_approx(clipped.sh_fit,1.3), "Limite do tecido")
	var w := GameWorld.new()
	_direct(w)
	w.rng.seed = 824
	for group: String in ["M77","F57","M120","M61"]:
		var f := FighterGenerator.make(w, group, 75, 28, false, "BRA")
		_test(d,w,f)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--photo="):
			var image := Image.load_from_file(arg.trim_prefix("--photo="))
			var study := Study.new(image,true)
			var section_data := Sections.capture(study._small,study.plain_background)
			_check(study.outline and not section_data.is_empty(), "Silhueta sem medidas")
			if not section_data.is_empty():
				print("Foto direta · ",section_data.measures.size()," larguras")
		if arg.begins_with("--file="):
			var clip := Scan.read(arg.trim_prefix("--file="))
			_check(not clip.is_empty(), "Arquivo externo inválido")
			if not clip.is_empty():
				_test(clip,w,FighterGenerator.make(w,"M70",74,29,false,"BRA"))
	print("Escaneamento corporal · %d verificações · %d falhas" % [checks,failures])
	quit(1 if failures else 0)
