extends Node
## Confere os arquivos e a fila de fala sem ligar o dispositivo de áudio.

var bad := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		print("FALHOU ",label)
		bad += 1

func _ready() -> void:
	var pa := Locutor.new()
	add_child(pa)
	var clips := ["entrada","finalistas","minuto","partida","podio","preparem","publico","retorno","segundo","volta"]
	for key: String in clips:
		var id := "pa_" + key
		var stream := load(Locutor.PASTA + id + ".ogg") as AudioStreamOggVorbis
		check(stream != null and stream.get_length() > 0.5 and not stream.loop,id)
		check(not str(pa.subtitles.get(id,"")).strip_edges().is_empty(),"legenda de "+id)
		Locutor.announcements = false
		check(not pa._pa(key) and pa._fila.is_empty(),"desativada "+id)
		Locutor.announcements = true
		pa.fala(["ouro"])
		check(not pa._pa(key) and pa._fila == ["ouro"],"locução em curso")
		pa.cala()
		check(pa._pa(key) and pa._fila == [id],"ordem de "+id)
		pa.cala()
		check(not pa._pa(key) and pa._fila.is_empty(),"repetição de "+id)
	for name_key: String in ["arquibancada","quadra_cheia","parque_urbano","explosao_gol"]:
		var ambient := load("res://assets/sons/" + name_key + ".ogg") as AudioStreamOggVorbis
		check(ambient != null and ambient.get_length() > 2.0,name_key)
	for enabled: bool in [true,false]:
		Locutor.announcements = enabled
		pa.podio([])
		check(pa._agenda[0][1] == (["pa_podio"] if enabled else ["cerimonia"]),"anúncio do pódio")
	print("Som da arena: 10 chamadas, 4 ambientes e efeitos, %d falhas" % bad)
	get_tree().quit(int(bad > 0))
