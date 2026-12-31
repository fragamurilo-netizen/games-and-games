extends SceneTree
## A cabine numa luta inteira, sem tela: anda o palco com o motor de verdade e confere o que foi dito.
## godot --headless --path . --script res://tools/cabine_probe.gd -- [--semente=11] [--rounds=3] [--mulheres] [--lingua=pt] [--roteiro]
## `--roteiro` escreve cada fala com o relógio da luta. Reprova se a voz atropelar outra, se uma fala tocar numa luta de
## mulheres com frase no masculino, se a cabine calar demais ou falar sem parar, ou se faltar gravação de alguma chave.
const Voices := preload("res://scripts/ui/fight2d/booth_voices.gd")
var _bad := 0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _check(ok: bool, why: String) -> void:
	if not ok:
		_bad += 1
		print("FALHOU: ", why)


func _initialize() -> void:
	await process_frame
	var talk := "--roteiro" in OS.get_cmdline_user_args()
	_banks()
	for seed_v in _arg("semente", "11,42,78").split(","):
		_fight(int(seed_v), "--mulheres" in OS.get_cmdline_user_args(), talk)
	print("cabine: %d falhas" % _bad)
	quit(1 if _bad else 0)


## Os três bancos têm as mesmas chaves, cada trecho cabe no arquivo e o código não pede fala que não existe.
func _banks() -> void:
	var first: Array = []
	for code: String in Voices.SPOKEN:
		var bank := Voices.new()
		_check(bank.open(code), "banco %s não abre" % code)
		var keys: Array = bank.lines.keys()
		if first.is_empty():
			first = keys
		_check(keys == first, "banco %s tem chaves diferentes" % code)
		var size: int = bank._file.get_length() if bank._file != null else 0
		for key: String in keys:
			for take: Dictionary in bank.lines[key].t:
				for part: String in ["c", "r", "b"]:
					if take.has(part):
						var at: Array = take[part]
						_check(int(at[0]) + int(at[1]) <= size and float(at[2]) > 0.2, "%s/%s fora do arquivo" % [code, key])
		_check(bank.clip(bank.lines["kd"].t[0].c).get_length() > 0.4, "trecho de %s não toca" % code)
	var rx := RegEx.create_from_string("\"([a-z0-9_]+)\"")
	var src := FileAccess.get_file_as_string("res://scripts/ui/fight2d/broadcast_booth.gd")
	for call in RegEx.create_from_string("\\bsay\\(([^\\n]*)").search_all(src):
		for word in rx.search_all(call.get_string(1).get_slice(", -1", 0)):
			var key := word.get_string(1)
			if key.length() > 2 and not key in ["ctr", "cage", "round", "type", "side", "referee", "montada", "stop", "sub", "sleep", "how", "title", "main", "mat_return"]:
				_check(first.has(key), "o código pede \"%s\" e não há gravação" % key)
	_check(Voices.key_of("Błachowicz") == "blachowicz" and Voices.key_of("O'Malley") == "omalley" and Voices.key_of("dos Santos") == "dossantos", "chave de nome")


func _fight(seed_v: int, women: bool, talk: bool) -> void:
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var div := "F57" if women else "M77"
	var fa := FighterGenerator.make(w, div, 74.0, 0, women, "BRA")
	var fb := FighterGenerator.make(w, div, 72.0, 0, women, "USA")
	var e := FightEngine.new()
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var rounds := int(_arg("rounds", "3"))
	e.setup(fa, fb, rounds, false, r, {"narrate": true})
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.production = 2
	st.intro = false
	st.size = Vector2(640, 480)
	st.time_scale = AppSettings.FIGHT_MOTION[0]
	st.set_scorebug({"a": fa.short_name(), "b": fb.short_name(), "ta": "", "tb": "", "title": "", "rounds": rounds})
	AppSettings.sound = true
	AppSettings.booth = 2
	var host := Control.new()
	root.add_child(host)
	host.add_child(st)
	st.set_process(false)
	var booth := BroadcastBooth.attach(st, [fa.short_name(), fb.short_name()], women, {"main": true, "styles": ["trocacao", "chao"]})
	booth.follow = false
	booth.set_process(false)
	booth.offline = true
	var dt := 1.0 / 30.0
	var spoken := 0.0
	var live := 0.0
	var quiet := 0.0
	var longest := 0.0
	var said := 0
	var before := ""
	var bi := 0
	var keys := {}
	var masc := RegEx.create_from_string("\\b(dois|trocadores|campeão)\\b")
	while not e.finished and e.round_no < rounds:
		e.begin_round()
		var clock := 0.0
		var guard := 0
		while guard < 14000:
			guard += 1
			clock += dt
			while e.round_live and e.t <= clock:
				e.step_round()
			while bi < e.beats.size() and float((e.beats[bi] as Dictionary)["t"]) <= clock:
				st.add_beat(e.beats[bi])
				bi += 1
			st.set_clock(e.round_no, Fmt.clock(FightEngine.ROUND_S - minf(clock, FightEngine.ROUND_S)))
			st._process(dt)
			booth._process(dt)
			live += dt
			if booth.talking():
				spoken += dt
				quiet = 0.0
			else:
				quiet += dt
				longest = maxf(longest, quiet)
			var line := booth.caption
			if line != before and line != "":
				said += 1
				keys[booth.key] = int(keys.get(booth.key, 0)) + 1
				if talk:
					print("R%d %s  %s %s" % [e.round_no, Fmt.clock(FightEngine.ROUND_S - minf(clock, FightEngine.ROUND_S)), "N" if booth.speaker == 0 else "   C", line])
				_check(not women or masc.search(line) == null, "frase no masculino em luta de mulheres: " + line)
			before = line
			if not e.round_live and st.idle() and (clock >= FightEngine.ROUND_S + 9.0 or e.finished and st._end_t > 9.0):
				break
		if not e.finished and e.round_no < rounds:
			e.between_rounds()
			# O exame médico do intervalo vem com o relógio do round que acabou.
			while bi < e.beats.size():
				st.add_beat(e.beats[bi])
				bi += 1
	print("semente %d: %d falas em %.0f s, voz em %.0f%% do tempo, silêncio mais longo %.1f s, cabine %s" % [seed_v, said, live, 100.0 * spoken / live, longest, str(booth.total())])
	if talk:
		print(keys)
	_check(spoken / live > 0.25 and spoken / live < 0.78, "ritmo fora da faixa")
	_check(longest < 22.0, "silêncio longo demais")
	_check(not e.finished or booth._finished, "a cabine não viu o fim")
	host.free()
