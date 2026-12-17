class_name AuroraRadio
extends Node
## Uma fonte estéreo. Trocar de fone para carro altera o ganho, não a posição da música.
## Não toca nos barramentos de motor, do mundo ou de voz.

const CEILING_DB := -15.0
var presets: Array = []
var player: AudioStreamPlayer
var station := ""
var headphones := 0.48
var vehicle := 0.58
var route := "auto"
var playing := false
var in_vehicle := false


func configure(list: Array) -> void:
	presets = list
	player = AudioStreamPlayer.new()
	player.name = "SinalAurora"
	player.volume_db = -80.0
	add_child(player)


func tune(id: String, start := true, offset := 0.0) -> bool:
	for p: Dictionary in presets:
		if p.id != id:
			continue
		if station != id or player.stream == null:
			var original := load(String(p.arquivo)) as AudioStreamOggVorbis
			if original == null:
				return false
			var looping := original.duplicate() as AudioStreamOggVorbis
			looping.loop = true
			looping.loop_offset = 0.0
			player.stream = looping
			station = id
			player.play(clampf(offset, 0.0, looping.get_length() - 0.05))
		elif not player.playing:
			player.play(offset)
		playing = start
		player.stream_paused = not playing
		refresh_gain()
		return true
	return false


func toggle() -> void:
	if station.is_empty() and not presets.is_empty():
		tune(presets[0].id)
		return
	playing = not playing
	player.stream_paused = not playing


func output() -> String:
	return "veiculo" if in_vehicle and route == "auto" else "fone"


func refresh_gain() -> void:
	var v := vehicle if output() == "veiculo" else headphones
	player.volume_db = -80.0 if v <= 0.001 else CEILING_DB + linear_to_db(clampf(v, 0.001, 1.0))


func snapshot() -> Dictionary:
	return {"estacao":station, "tocando":playing, "pos":player.get_playback_position(),
		"fone":headphones, "veiculo":vehicle, "saida":route}


func restore(s: Dictionary) -> void:
	headphones = clampf(float(s.get("fone", headphones)), 0.0, 1.0)
	vehicle = clampf(float(s.get("veiculo", vehicle)), 0.0, 1.0)
	route = "fone" if s.get("saida", "auto") == "fone" else "auto"
	if not String(s.get("estacao", "")).is_empty():
		tune(s["estacao"], bool(s.get("tocando", false)), float(s.get("pos", 0.0)))
