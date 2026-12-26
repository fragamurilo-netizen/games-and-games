extends Node
## Gera todos os sons, mede e exporta WAV: -- --tool=reality/audio_test [--parte=sfx|music|voz|no] [--so=id] [--out=DIR]
const Synth := preload("res://scripts/reality/audio/synth.gd")
const Sfx := preload("res://scripts/reality/audio/sfx.gd")
const Music := preload("res://scripts/reality/audio/music.gd")
const Voice := preload("res://scripts/reality/audio/voice.gd")
const Audio := preload("res://scripts/reality/audio/audio.gd")
const PEOPLE := {
	"bia_nordeste": {"tom": 0.68, "ritmo": 0.7, "regiao": "nordeste", "formal": 0.2, "bordao": "oxe"},
	"caio_sul": {"tom": 0.28, "ritmo": 0.4, "regiao": "sul", "formal": 0.6, "bordao": "bah"},
	"duda_sudeste": {"tom": 0.60, "ritmo": 0.6, "regiao": "sudeste", "formal": 0.3, "bordao": "tipo assim"},
	"tiao_centro": {"tom": 0.36, "ritmo": 0.3, "regiao": "centro_oeste", "formal": 0.2, "bordao": "uai"},
	"iara_norte": {"tom": 0.75, "ritmo": 0.5, "regiao": "norte", "formal": 0.4, "bordao": "égua"},
}
var fails := 0
var out := "user://fotos/audio"
var res := {}
var mx := Mutex.new()


func _bad(s: String) -> void:
	fails += 1
	print("FALHA: ", s)


func _ready() -> void:
	var parte := ""
	var so := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--parte="): parte = a.substr(8)
		if a.begins_with("--so="): so = a.substr(5)
		if a.begins_with("--out="): out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var ids := []
	if parte in ["", "sfx"]: ids += Sfx.ids()
	if parte in ["", "music"]: ids += Music.ids()
	if so != "": ids = Array(so.split(","))
	if parte in ["voz", "no"]: ids = []
	if ids.size():
		var t0 := Time.get_ticks_msec()
		var g := WorkerThreadPool.add_group_task(func(i: int) -> void:
			var t := Time.get_ticks_msec()
			var w: AudioStreamWAV = Music.make(ids[i]) if Music.BPM.has(ids[i]) else Sfx.make(ids[i])
			mx.lock()
			res[ids[i]] = [w, Time.get_ticks_msec() - t]
			mx.unlock(), ids.size())
		WorkerThreadPool.wait_for_group_task_completion(g)
		print("gerados %d sons em %.1f s" % [ids.size(), (Time.get_ticks_msec() - t0) / 1000.0])
		for id: String in ids: _measure(id)
	if parte in ["", "voz"]: _voices()
	if parte in ["", "no"]: await _node()
	print("OK" if fails == 0 else "FALHOU: %d" % fails)
	get_tree().quit(1 if fails else 0)


func _measure(id: String) -> void:
	var w: AudioStreamWAV = res[id][0]
	if w == null or w.data.is_empty():
		_bad(id + ": não gerou")
		return
	var ch := 2 if w.stereo else 1
	var data := w.data      # uma cópia só: cada leitura de w.data copia tudo
	var n := data.size() / (2 * ch)
	var pk := 0.0
	var en := 0.0
	var dc := 0.0
	var maxd := 0.0
	var prev := 0.0
	var block := w.mix_rate / 2
	var quiet := 0
	var acc := 0.0
	var tail_quiet := 0
	for i in n:
		var x := data.decode_s16(i * 2 * ch) / 32768.0
		pk = maxf(pk, absf(x))
		if ch == 2: pk = maxf(pk, absf(data.decode_s16(i * 4 + 2) / 32768.0))
		en += x * x
		dc += x
		if i > 0: maxd = maxf(maxd, absf(x - prev))
		prev = x
		acc += x * x
		if (i + 1) % block == 0:
			if sqrt(acc / block) < 0.0015: quiet += 1
			acc = 0.0
	var rms := sqrt(en / n)
	var dur := float(n) / w.mix_rate
	var loop := w.loop_mode != AudioStreamWAV.LOOP_DISABLED
	var a0 := data.decode_s16(0) / 32768.0
	var a1 := data.decode_s16((n - 1) * 2 * ch) / 32768.0
	var seam := absf(a0 - a1)
	print("%-20s %6.2f s  pico %.2f  rms %.3f  %s%s  %d ms" % [id, dur, pk, rms, "laço, salto %.4f (maior interno %.3f)" % [seam, maxd] if loop else "", "", res[id][1]])
	if pk < 0.08 or pk > 0.985: _bad("%s: pico %.2f" % [id, pk])
	if rms < 0.004: _bad("%s: quase mudo" % id)
	if absf(dc / n) > 0.01: _bad("%s: componente contínua %.3f" % [id, dc / n])
	if dur < 0.05 or dur > 60.0: _bad("%s: duração %.2f" % [id, dur])
	if loop:
		if quiet > 0: _bad("%s: %d meios segundos de silêncio" % [id, quiet])
		if seam > maxf(0.02, maxd * 0.9): _bad("%s: estalo no laço %.3f" % [id, seam])
		if Music.BPM.has(id):
			var bars: float = dur * Music.BPM[id] / 240.0
			if absf(bars - roundf(bars)) > 0.001: _bad("%s: laço fora do compasso (%.3f)" % [id, bars])
	elif maxf(absf(a0), absf(a1)) > 0.03:
		_bad("%s: começa ou acaba em estalo (%.3f, %.3f)" % [id, a0, a1])
	w.save_to_wav("%s/%s.wav" % [out, id])


func _f0(pcm: PackedByteArray, sr: int) -> float:
	# mediana do tom por autocorrelação nos trechos fortes
	var n := pcm.size() / 2
	var list := []
	var win := 640
	for at in range(0, n - win * 2, 800):
		var x := PackedFloat32Array()
		var e := 0.0
		for i in win * 2:
			var v := pcm.decode_s16((at + i) * 2) / 32768.0
			x.append(v)
			e += v * v
		if e / (win * 2) < 0.004: continue
		var best := 0.0
		var bl := 0
		for lag in range(sr / 420, sr / 70):
			var c := 0.0
			for i in range(0, win, 2): c += x[i] * x[i + lag]
			if c > best * 1.05:
				best = c
				bl = lag
		if bl: list.append(float(sr) / bl)
	list.sort()
	return list[list.size() / 2] if list.size() else 0.0


func _voices() -> void:
	var txt := "Eu não acredito que você combinou voto comigo e depois foi contar tudo na cozinha! Você acha isso certo?"
	var f0s := {}
	for k: String in PEOPLE:
		var t := Time.get_ticks_usec()
		var r := Voice.new().speak(txt, PEOPLE[k], "neutro")
		var ms := (Time.get_ticks_usec() - t) / 1000.0
		f0s[k] = _f0(r.pcm, r.sr)
		print("%-14s %.2f s (previsto %.2f) | tom medido %.0f Hz, alvo %.0f | %.0f ms" % [k, r.dur, Voice.est(txt, PEOPLE[k]), f0s[k], Voice.pitch_hz(PEOPLE[k]), ms])
		_vcheck(k, r)
		if absf(r.dur - Voice.est(txt, PEOPLE[k])) > r.dur * 0.35: _bad(k + ": previsão de duração longe")
	var lo := minf(f0s.caio_sul, f0s.tiao_centro)
	if f0s.bia_nordeste < lo * 1.3: _bad("vozes com tom parecido demais")
	var dur := {}
	for e: String in ["neutro", "felicidade", "raiva", "tristeza", "medo", "sussurro"]:
		var r := Voice.new().speak("Olha, eu preciso te contar uma coisa...", PEOPLE.duda_sudeste, e)
		dur[e] = r.dur
		_vcheck("emo_" + e, r)
	if dur.tristeza <= dur.raiva: _bad("emoção não muda o ritmo")
	for t: String in Voice.REACT:
		for k: String in ["bia_nordeste", "caio_sul"]:
			_vcheck("%s_%s" % [t, k.get_slice("_", 0)], Voice.new().react(t, PEOPLE[k]))
	for s: String in ["", "...", "!!!", "kkkkk", "hm", "123", "ÉGUA, MANO", "a"]:      # textos estranhos não quebram
		Voice.new().speak(s, {}, "xyz")
	print("sílabas: ", Voice.new().phones("Você trouxe o coração da senhora, chorando?", Voice.REG["sudeste"]).map(func(p: Dictionary) -> String: return p.p + ("'" if p.get("s", false) else "")))


func _vcheck(id: String, r: Dictionary) -> void:
	if r.is_empty():
		_bad(id + ": voz vazia")
		return
	var n: int = r.pcm.size() / 2
	var pk := 0.0
	var en := 0.0
	for i in n:
		var x := absf(r.pcm.decode_s16(i * 2) / 32768.0)
		pk = maxf(pk, x)
		en += x * x
	if pk < 0.12 or pk > 0.96 or is_nan(en): _bad("%s: pico %.2f" % [id, pk])
	if sqrt(en / n) < 0.012: _bad("%s: voz fraca %.4f" % [id, sqrt(en / n)])
	var open := 0
	for v: float in r.env:
		if v > 0.3: open += 1
	if open < 3: _bad(id + ": boca parada")
	Synth.to_wav(r.pcm, r.sr, false, false).save_to_wav("%s/voz_%s.wav" % [out, id])


func _node() -> void:
	var a := Audio.new()
	add_child(a)
	var worst := 0.0
	var t0 := Time.get_ticks_msec()
	while not a.has_sound("clique") and Time.get_ticks_msec() - t0 < 20000: await get_tree().process_frame
	print("clique pronto em %d ms" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	if not a.play("clique"): _bad("play não tocou")
	if a.play("som_que_nao_existe"): _bad("play aceitou som inexistente")
	a.music("funk", 0.3)
	a.ambience("G", 22.0)
	a.say("Gente, a festa hoje vai ser muito boa!", PEOPLE.bia_nordeste, "euforia", Vector3(0, 0, -2), 7)
	var top := 0.0
	var tv := -1
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000:
		var f := Time.get_ticks_usec()
		await get_tree().process_frame
		var ms := (Time.get_ticks_usec() - f) / 1000.0
		if ms > 40.0: print("quadro longo: %.0f ms aos %d ms, %s" % [ms, Time.get_ticks_msec() - t0, a._busy.values()])
		worst = maxf(worst, ms)
		if a.speaking(7) and tv < 0: tv = Time.get_ticks_msec() - t0
		top = maxf(top, a.mouth_level(7))
		if a.has_sound("funk") and a.music_time() > 1.0: break
	print("voz começou em %d ms | boca até %.2f | funk em %.1f s | progresso %.0f%% | quadro mais longo %.0f ms" % [tv, top, a.music_time(), a.progress() * 100, worst])
	if top < 0.4: _bad("mouth_level não mexe")
	if a.music_time() <= 0.0: _bad("música não tocou")
	if a.bpm_of("samba") != 104.0: _bad("bpm_of")
	a.ambience("K", 14.0)
	a.set_volume("vozes", 0.0)
	if not AudioServer.is_bus_mute(AudioServer.get_bus_index("RVozes")): _bad("set_volume")
	a.set_volume("vozes", 0.9)
	a.stop_voices()
	a.music("", 0.2)
	await get_tree().create_timer(0.6).timeout
	print("voz do sistema: ", a.tts_available(), " ", a.tts_voice)
	t0 = Time.get_ticks_msec()
	a.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("fechou em %d ms" % (Time.get_ticks_msec() - t0))
