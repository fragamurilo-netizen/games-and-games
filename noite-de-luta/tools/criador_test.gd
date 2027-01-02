extends SceneTree
## Criador de personagem: o que cada mudança de rosto e de corpo escreve no atleta, e a volta ao que ele era.
## Quem só andou nas réguas ou arrumou o cabelo continua com a cabeça dele; o atleta real, com o rosto medido na foto.
## godot --headless --path . --script res://tools/criador_test.gd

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
	AppSettings.portrait_style = "realista"
	var w: GameWorld = WorldEditorBase.build_now()
	var real := []
	var made := []
	for f: Fighter in w.fighters.values():
		if f.look.has("ed"):
			continue
		if RealPhotos.real_identity(f, w) and PortraitLikeness.key_for(f, w) != "" and real.size() < 12:
			real.append(f)
	for sex: String in ["m", "f"]:
		made.append(Workshop.sample(sex))
	for f: Fighter in real:
		_one(f, w, true)
	for f: Fighter in made:
		_one(f, GameWorld.new(), false)
	_ok(real.size() == 12, "12 atletas reais com rosto medido")
	print("criador: %d atletas, %d conferências, %d falhas" % [real.size() + made.size(), checks, fails])
	quit(int(fails > 0))


func _with(was: Dictionary, k: String, v: Variant) -> Dictionary:
	var d := was.duplicate(true)
	d[k] = v
	FaceDesign.settle(d, k)
	return d


func _one(f: Fighter, w: GameWorld, real: bool) -> void:
	var who := f.display_name()
	var plain := Workshop.double_of(f)
	var was := FaceDesign.full(FaceDesign.taken_from(f, w))
	var to := Workshop.double_of(f)
	# Régua.
	var d := _with(was, "r_maxilar", 0.7)
	FaceDesign.retouch(to, plain, was, d, w)
	_ok(FaceDesign.has_own(to) and not FaceDesign.touched(to) and is_equal_approx(to.look[Sculpt.FACE].maxilar, 0.7), who + ": régua escreve só a régua")
	_ok(absf(FaceDesign.full(FaceDesign.taken_from(to, w)).r_maxilar - 0.7) < 0.002, who + ": a ficha relê a régua")
	if real:
		_ok(RealPhotos.real_identity(to, w) and PortraitLikeness.key_for(to, w) == PortraitLikeness.key_for(f, w), who + ": régua mantém o rosto medido")
		_ok(Rig2D.from_fighter(w, to, 1.0).face.has("real_key"), who + ": e a cabeça 3D também")
	# Cabelo.
	var cut := 12 if int(was.hs) != 12 else 20
	d = _with(was, "hs", cut)
	FaceDesign.retouch(to, plain, was, d, w)
	_ok(int(RealPhotos.portrait_look(to, w).get("hs", -1)) == cut, who + ": o corte novo aparece")
	_ok(not (to.look.has(Sculpt.FACE)), who + ": a régua desfeita saiu")
	if real:
		_ok(not FaceDesign.touched(to) and PortraitLikeness.key_for(to, w) == PortraitLikeness.key_for(f, w), who + ": cabelo mantém o rosto medido")
		_ok(Rig2D.from_fighter(w, to, 1.0).face.has("real_key"), who + ": cabelo mantém a cabeça 3D")
	# Outro rosto.
	d = _with(_with(was, "tipo", "montagem"), "ns", (int(was.ns) + 1) % FaceGen.NOSE_TYPES.size())
	FaceDesign.retouch(to, plain, was, d, w)
	_ok(FaceDesign.touched(to), who + ": trocar o nariz faz a ficha inteira")
	# De volta, e pelo save.
	FaceDesign.retouch(to, plain, was, was, w)
	_ok(_same(to, plain), who + ": desfazer devolve o rosto de antes")
	d = _with(_with(was, "r_maxilar", -0.4), "r_olho_dist", 0.3)
	FaceDesign.retouch(to, plain, was, d, w)
	to = Fighter.from_dict(JSON.parse_string(JSON.stringify(to.to_dict())))
	_ok(FaceDesign.has_own(to), who + ": o save guarda a régua")
	FaceDesign.put_on(to, {})
	_ok(_same(to, plain), who + ": voltar ao do jogo tira tudo")
	# Corpo por cima do rosto, e o contrário.
	FaceDesign.retouch(to, plain, was, d, w)
	var body := BodyDesign.full(BodyDesign.own(to, w))
	body["c_ombros"] = 0.5
	BodyDesign.put_on(to, body)
	FaceDesign.retouch(to, plain, was, was, w)
	_ok(BodyDesign.has_own(to) and not FaceDesign.has_own(to), who + ": tirar o rosto deixa o corpo")
	BodyDesign.put_on(to, {})
	_ok(_same(to, plain), who + ": tirar o corpo também volta ao começo")


func _same(a: Fighter, b: Fighter) -> bool:
	var x := a.look.duplicate(true)
	var y := b.look.duplicate(true)
	for k: String in ["body_h", "body_kg"]:
		x.erase(k)
		y.erase(k)
	if not y.has("ed"):
		x.erase("ed")
	return FaceDesign._alike(x, y) and a.look0.is_empty() == b.look0.is_empty()
