extends Node

const Mixer = preload("res://scripts/reality/audio/audio.gd")
const Options = preload("res://scripts/reality/ui/options.gd")
var errors := 0
var checked := 0
var fx := []


func check(ok: bool, label: String) -> void:
	checked += 1
	if not ok:
		print("FALHA ", label)
		errors += 1


func play(id: String, _pos: Vector3, _db: float, _pitch: float) -> bool:
	fx.append(id)
	return true


func _ready() -> void:
	var a := Mixer.new()
	add_child(a)
	a._queue.clear()
	var opts := Options.DEFAULTS.duplicate(true)
	Options.apply(opts, {"audio": a})
	check(AudioServer.get_bus_count() >= 10, "roteamento")
	var f: OfficeLayout = OfficeLayout.new()
	f.rows = PackedStringArray(["GGGGGG", "SSSSSS"])
	f.W = 6
	f.D = 2
	var barrier := {"a": Vector2(2, -1), "b": Vector2(2, 3), "kind": "vidro"}
	var at := Vector3(3, 1.5, 1.5)
	var voice := AudioStreamPlayer3D.new()
	add_child(voice)
	voice.position = at
	a.field.listen(Vector3(0, 1.5, 1.5), f)
	a.field.route(voice, true, -3)
	check(voice.bus == "RVozes" and is_equal_approx(voice.volume_db, -3.0), "sala aberta")
	f.walls.append(barrier)
	a.field.route(voice, true, -3)
	check(voice.bus == "RVozFora" and is_equal_approx(voice.volume_db, -8.0), "vidro")
	barrier.kind = "parede"
	a.field.route(voice, false, -3)
	check(voice.bus == "RFora" and is_equal_approx(voice.volume_db, -14.0), "parede")
	f.walls.clear()
	f.doors.append(barrier)
	check(is_equal_approx(a.field.loss(at), 2.5), "vão de porta")
	for x in [0.1, 0.3, 0.5, 0.74, 0.95]:
		a.field.follow(self, 0, Vector3(x, 0, 0.4), "", true, true)
	check(fx == ["passo_grama"], "distância acumulada na grama")
	for z in [1.1, 1.2, 1.3]:
		a.field.follow(self, 0, Vector3(0.95, 0, z), "bar", false, true)
	check(fx == ["passo_grama", "gelo"], "um som por ação")
	a.field.follow(self, 0, at, "nadar", true, false)
	a.field.follow(self, 0, at, "nadar", true, true)
	check(fx.size() == 2, "sem som no salto")
	for mode in ["cinema", "noite", "tv"]:
		a.set_profile(mode)
		check(AudioServer.is_bus_effect_enabled(0, 0) == (mode != "cinema"), mode)
		check(AudioServer.is_bus_effect_enabled(0, 1), "limitador")
	a.set_volume("efeitos", 0.0)
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("REfeitos")), "silêncio de efeitos")
	a.set_volume("efeitos", opts.volumes.efeitos)
	a._duck = 0.3
	a._mix(0.12)
	check(a._bed < -9.0, "ataque")
	a._mix(1.7)
	check(a._bed > -0.1, "retorno")
	check(a._cut.stream.get_length() > 4.0 and a._crowd.stream.get_length() > 8.0, "arquivos do estúdio")
	for k: String in Mixer.THEME:
		check(absf(Mixer.THEME[k].get_length() - 8.0) < 0.05, "partitura " + k)
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--som="): out = arg.get_slice("=", 1)
	if out != "": await record(a, out)
	print(checked, " verificações de som, ", errors, " falhas")
	get_tree().quit(1 if errors else 0)


func record(a: Node, out: String) -> void:
	var tap := AudioEffectCapture.new()
	tap.buffer_length = 12.0
	AudioServer.add_bus_effect(0, tap)
	var sr := int(AudioServer.get_mix_rate())
	var frames := 8 * sr
	tap.clear_buffer()
	a.broadcast("final")
	var deadline := Time.get_ticks_msec() + 16000
	while not tap.can_get_buffer(frames) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	a.end_broadcast("")
	if not tap.can_get_buffer(frames):
		check(false, "captura indisponível")
		return
	var pcm := tap.get_buffer(frames)
	var stream := AudioStreamWAV.new()
	stream.stereo = true
	stream.mix_rate = sr
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes := PackedByteArray()
	bytes.resize(4 * frames)
	var peak := 0.0
	var rms := 0.0
	for i in frames:
		peak = maxf(peak, maxf(absf(pcm[i].x), absf(pcm[i].y)))
		rms += pcm[i].length_squared()
		bytes.encode_s16(i * 4, roundi(clampf(pcm[i].x, -1.0, 1.0) * 32767.0))
		bytes.encode_s16(i * 4 + 2, roundi(clampf(pcm[i].y, -1.0, 1.0) * 32767.0))
	stream.data = bytes
	check(stream.save_to_wav(out) == OK, "gravação")
	check(peak < 0.98 and peak > 0.025, "sinal sem saturação")
	print("estéreo ", sr, " Hz, ", frames, " amostras por canal, pico ", linear_to_db(peak), " dBFS, RMS ", linear_to_db(sqrt(rms / (2.0 * frames))), " dBFS")
