extends SceneTree
## Rolo da luta 2D para o vídeo de apresentação, gravado com o Movie Maker (quadro a quadro).
## Cada cena é um palco novo, do tamanho da janela, tocando lances escolhidos em tempo normal.
## xvfb-run -a -s "-screen 0 1200x900x24" godot --path . --write-movie DIR/luta.avi --fixed-fps 30 \
##   --script res://tools/video/fight_reel.gd
## (com override.cfg local em 1080x720). O log marca "[trecho] nome início fim".

const S := "solto"
var W := 1080
var H := 720
var _scenes: Array = []
var _st: FightStage2D
var _beats: Array = []
var _name := ""
var _start := 0
var _after := 0.0
var _tail := 1.5
var _ann := false
var _bg: ColorRect


func _b(type: String, side: int, pos: String, data: Dictionary = {}) -> Dictionary:
	var parts := pos.split(":")
	var b := {"r": 1, "t": 12.3, "type": type, "side": side, "pos": parts[0], "g": parts[1] if parts.size() > 1 else "",
		"top": int(parts[2]) if parts.size() > 2 else -1, "cage": parts.size() > 3 and parts[3] == "cage", "dist": 1}
	b.merge(data, true)
	return b


func _initialize() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w="):
			W = int(a.substr(4))
		if a.begins_with("--h="):
			H = int(a.substr(4))
	_bg = ColorRect.new()
	_bg.color = Color("#0B0C10")
	_bg.size = Vector2(4000, 4000)
	root.add_child(_bg)
	# [nome, divisão, nações, bases, semente, intro, lances, sobra, anúncio]
	_scenes = [
		["intro", "M84", ["BRA", "USA"], ["boxe", "wrestling"], 11, true, [
			_b("round", -1, S, {"n": 1}), _b("estudo", 0, S, {"t": 1.0}),
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.6})], 0.6, false],
		["troca", "M77", ["BRA", "THA"], ["boxe", "muay_thai"], 5, false, [
			_b("estudo", 0, S, {"t": 2.0, "dist": 0}),
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4, "dist": 1}),
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.0, "dist": 1}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.7, "dist": 1}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": false, "t": 3.0, "dist": 2}),
			_b("golpe", 1, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.9, "dist": 1}),
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 1.6, "dist": 2, "cut": [0.0, 0.6], "head": [0.2, 1.4]}),
			_b("balanca", 0, S, {"dist": 2}),
			_b("golpe", 1, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 1.3, "dist": 1})], 0.8, false],
		["clinch", "M70", ["NLD", "MEX"], ["muay_thai", "boxe"], 21, false, [
			_b("clinch", 1, "clinch", {"plum": true}),
			_b("golpe", 1, "clinch", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.9}),
			_b("golpe", 1, "clinch", {"k": "joelhada", "z": "head", "hit": true, "dmg": 1.0}),
			_b("golpe", 0, "clinch", {"k": "cotovelada", "z": "head", "hit": true, "dmg": 0.8, "cut": [0.0, 0.5]}),
			_b("clinch", 0, "clinch::-1:cage"),
			_b("golpe", 0, "clinch::-1:cage", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.6}),
			_b("solta", 0, S)], 0.6, false],
		["chao", "M93", ["RUS", "USA"], ["wrestling", "jiu_jitsu"], 8, false, [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 0.4},
			_b("gnp", 0, "chao:guarda:0", {"hit": true, "dmg": 0.6}),
			_b("passa", 0, "chao:meia:0"), {"wait": 0.3},
			_b("passa", 0, "chao:montada:0"),
			_b("gnp", 0, "chao:montada:0", {"gk": "cotovelada", "hit": true, "dmg": 0.9, "z": "head", "t": 2.0, "cut": [0.0, 1.0], "bleed": [0.0, 0.9], "head": [0.0, 1.6]}), {"wait": 0.3},
			_b("gnp", 0, "chao:montada:0", {"gk": "soco", "hit": true, "dmg": 0.8, "z": "head", "t": 3.0}), {"wait": 1.0}], 0.4, false],
		["finalizacao", "M70", ["BRA", "GEO"], ["jiu_jitsu", "wrestling"], 31, false, [
			_b("queda", 0, "chao:guarda:0", {"td": "single", "ok": true}), {"wait": 0.4},
			_b("passa", 0, "chao:costas:0"), {"wait": 0.6},
			_b("fin", 0, "chao:costas:0", {"sub": "mata_leao", "lock": true}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 1, "of": 3}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 2, "of": 3}),
			_b("aperta", 0, "chao:costas:0", {"sub": "mata_leao", "n": 3, "of": 3}),
			_b("fim", 0, "chao:costas:0", {"m": "FIN", "sub": "mata_leao", "how": "sleep"})], 3.0, false],
		["ko_fem", "F57", ["BRA", "USA"], ["muay_thai", "boxe"], 44, false, [
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 0, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.7}),
			_b("golpe", 0, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 2.1}),
			_b("fim", 0, S, {"m": "KO", "ko": "apaga", "walk": true})], 3.2, false],
		["ko", "M77", ["BRA", "IRL"], ["boxe", "karate"], 5, false, [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.5, "rock": [0.0, 0.3]}),
			_b("golpe", 1, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.6}),
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 1.7, "dist": 2, "rock": [0.0, 0.6]}),
			_b("fim", 0, S, {"m": "KO", "ko": "cara", "follow": 3})], 9.0, true],
	]
	process_frame.connect(_next_scene, CONNECT_ONE_SHOT)


func _next_scene() -> void:
	if _st != null:
		print("[trecho] %s %d %d" % [_name, _start, Engine.get_frames_drawn()])
		_st.queue_free()
		_st = null
	if _scenes.is_empty():
		quit()
		return
	var sc: Array = _scenes.pop_front()
	_name = sc[0]
	var w := GameWorld.new()
	w.rng.seed = int(sc[4])
	var fa := FighterGenerator.make(w, String(sc[1]), 72.0, 0, false, String(sc[2][0]))
	var fb := FighterGenerator.make(w, String(sc[1]), 72.0, 0, false, String(sc[2][1]))
	fa.base = String(sc[3][0])
	fb.base = String(sc[3][1])
	fa.record = {"w": 14, "l": 2, "d": 0}
	fb.record = {"w": 11, "l": 3, "d": 0}
	_st = FightStage2D.new()
	_st.setup(w, fa, fb)
	_st.production = 2
	_st.apply_identity({"key": "ufc", "logo": Promotions.top_short(), "c1": Color("#D20A0A"), "c2": Color("#101216")})
	_st.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "4", "title": "UFC 341 · LUTA PRINCIPAL", "rounds": 5})
	_st.set_clock(1, "4:12")
	_st.custom_minimum_size = Vector2.ZERO
	_st.position = Vector2.ZERO
	_st.size = Vector2(W, H)
	root.add_child(_st)
	if not bool(sc[5]):
		_st.intro = false
	_beats = (sc[6] as Array).duplicate(true)
	_tail = float(sc[7])
	_ann = bool(sc[8])
	_after = 0.0
	# Alguns quadros para o palco assentar antes de contar o trecho.
	for i in 6:
		await process_frame
	_start = Engine.get_frames_drawn()
	process_frame.connect(_tick)


func _tick() -> void:
	var dt := 1.0 / 30.0
	if _st.idle() and not _beats.is_empty() and (_beats[0] as Dictionary).has("wait"):
		_beats[0]["wait"] = float(_beats[0]["wait"]) - dt
		if float(_beats[0]["wait"]) <= 0.0:
			_beats.pop_front()
	elif _st.idle() and not _beats.is_empty():
		_st.add_beat(_beats.pop_front())
	elif _st.idle() or (_beats.is_empty() and _st._ended):
		_after += dt
	if _ann and _st._ended and not _st._ann_on and _after > 2.5:
		_st.announce(true, "E O NOVO CAMPEÃO!")
	if _beats.is_empty() and _after > _tail:
		process_frame.disconnect(_tick)
		_next_scene()
