class_name Sons
extends RefCounted
## Mesa de som do jogo: canais separados para música, interface e cena, e notas avulsas da orquestra de bolso (Som).

const CANAIS := {"Musica": "musica", "Interface": "interface", "Cena": "cena"}


static func canal(nome: String) -> String:
	if AudioServer.get_bus_index(nome) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, nome)
	return nome


static func volume(nome: String, por_cento: float) -> void:
	var i := AudioServer.get_bus_index(canal(nome))
	AudioServer.set_bus_mute(i, por_cento <= 0.0)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.01, por_cento / 100.0)))


## Toca uma nota num grupo de vozes que pertence a quem pediu. A mais antiga cede o lugar.
static func nota(dono: Node, vozes: Array[AudioStreamPlayer], instrumento: String, semitons: float, forca: float, bus := "Cena") -> void:
	if DisplayServer.get_name() == "headless": return
	var v: AudioStreamPlayer = null
	for x in vozes: if not x.playing: v = x
	if v == null:
		if vozes.size() < 20:
			v = AudioStreamPlayer.new()
			v.bus = canal(bus)
			dono.add_child(v)
			vozes.append(v)
		else: v = vozes[0]
	vozes.erase(v)
	vozes.append(v)
	v.stream = Som.amostra(instrumento)
	v.pitch_scale = pow(2.0, semitons / 12.0)
	v.volume_db = linear_to_db(clampf(forca, 0.01, 1.0)) - 5.0
	v.play()
