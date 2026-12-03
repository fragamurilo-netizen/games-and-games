extends SceneTree
## Confere que carregar uma carreira antiga não troca atletas, contratos, placares ou sorteio.
## godot --headless --path . --script res://tools/release_compat_probe.gd -- --in=SAVE.json

var failures := 0


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _initialize() -> void:
	var path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--in="):
			path = arg.substr(5)
	if path.is_empty() or not FileAccess.file_exists(path):
		push_error("Informe --in com um save JSON de versão anterior")
		quit(1)
		return
	var text := FileAccess.get_file_as_string(path)
	var raw: Variant = JSON.parse_string(text)
	if not raw is Dictionary:
		push_error("Save JSON inválido")
		quit(1)
		return
	var world := GameWorld.from_dict(raw.duplicate(true))
	var state := world.rng.state
	_check(world.fighters.size() == raw.fighters.size(), "Quantidade de atletas mudou ao carregar")
	_check(world.bouts.size() == raw.bouts.size(), "Quantidade de lutas mudou ao carregar")
	_check(world.week == int(raw.week), "Calendário avançou ao carregar")
	_check(str(state) == String(raw.rng), "Carregamento consumiu o sorteio da carreira")
	var fingerprints: Dictionary = {}
	for saved: Dictionary in raw.fighters:
		var fighter := world.fighter(int(saved.id))
		_check(fighter != null, "Identificador de atleta perdido")
		if fighter == null:
			continue
		var actual := fighter.to_dict()
		for key: String in ["face", "eth", "h", "r", "by", "bm", "first", "last", "nation", "div", "base", "base2", "rec", "contract"]:
			if saved.has(key):
				_check(_same(saved[key], actual.get(key)), "Dado existente alterado ao carregar: %d/%s" % [fighter.id, key])
		for key: String in saved.get("look", {}):
			if key not in ["body_h", "body_kg"]:
				_check(_same(saved.look[key], actual.look.get(key)), "Aparência salva alterada: %d/%s" % [fighter.id, key])
		fingerprints[fighter.id] = VisualIdentity.signature(FaceGen.features(fighter.face_seed, fighter.eth, world.age_of(fighter), fighter.look))
	var js := JSON.stringify(world.to_dict())
	var reloaded := GameWorld.from_dict(JSON.parse_string(js))
	for fighter: Fighter in reloaded.fighters.values():
		var signature := VisualIdentity.signature(FaceGen.features(fighter.face_seed, fighter.eth, reloaded.age_of(fighter), fighter.look))
		_check(fingerprints[fighter.id] == signature, "Aparência muda após fechar e reabrir")
	_check(reloaded.rng.state == state, "Segundo carregamento alterou sorteio")
	for old: Dictionary in raw.bouts:
		var actual: Dictionary = reloaded.bouts[int(old.id)].to_dict()
		for key: String in ["a", "b", "week", "status", "res", "pa", "pb"]:
			if old.has(key):
				_check(_same(old[key], actual.get(key)), "Luta existente alterada ao carregar: %s" % key)
	var stable := JSON.stringify(reloaded.to_dict())
	_check(stable == JSON.stringify(GameWorld.from_dict(JSON.parse_string(stable)).to_dict()), "Save não estabiliza após migração")
	print("COMPATIBILIDADE: atletas=%d lutas=%d semana=%d falhas=%d" % [world.fighters.size(), world.bouts.size(), world.week, failures])
	quit(1 if failures else 0)


func _same(a: Variant, b: Variant) -> bool:
	if (a is float or a is int) and (b is float or b is int):
		return absf(float(a) - float(b)) < 0.000001
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for key in a:
			if not b.has(key) or not _same(a[key], b[key]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in a.size():
			if not _same(a[i], b[i]):
				return false
		return true
	return a == b
