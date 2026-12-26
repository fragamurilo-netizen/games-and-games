class_name Plateia
extends Node3D
## A torcida como som em volta: quatro blocos de arquibancada tocam três camadas (conversa, torcida acesa, rugido) que se
## cruzam conforme a tensão da prova. Cada bloco está num lugar e num ponto diferente da gravação, então girar a câmera
## gira a torcida. Por cima entram as reações: vibração, "uuh", lamento, palmas no compasso e coro.

const BLOCOS := [Vector3(0, 4, -1), Vector3(1, 4, 0), Vector3(0, 4, 1), Vector3(-1, 4, 0)]
var nivel := 0.0                   # tensão pedida (0 a 1); 0 ou menos cala
var agora := 0.0
var tipo := "arena"                # arena, beira (pouca gente perto) ou nada
var _p: Array = []                 # [bloco][camada]
var _bed: AudioStreamPlayer
var _surge: AudioStreamPlayer
var _space := ""
var _t := 0.0
var _puxa := 12.0                  # tempo até a torcida puxar palmas ou coro


func monta() -> void:
	_bed = AudioStreamPlayer.new()
	_surge = AudioStreamPlayer.new()
	for layer: AudioStreamPlayer in [_bed, _surge]:
		layer.bus = Mesa.bus("Torcida")
		layer.volume_db = -80.0
		add_child(layer)
	for i in 4:
		var l: Array = []
		for n: String in ["murmurio", "animada", "intensa"]:
			var q := AudioStreamPlayer3D.new()
			q.bus = Mesa.bus("Torcida")
			q.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
			q.panning_strength = 0.75
			q.volume_db = -80.0
			add_child(q)
			q.position = (BLOCOS[i] as Vector3) * Vector3(30, 1, 30)
			l.append(q)
		_p.append(l)


func _liga(on: bool) -> void:
	for i in 4:
		for k in 3:
			var q: AudioStreamPlayer3D = _p[i][k]
			if on and not q.playing:
				var n: String = ["murmurio", "animada", "intensa"][k] if tipo == "arena" else "publico_da_beira"
				q.stream = Sfx.stream(n, true)
				if q.stream != null:
					q.play(q.stream.get_length() * (0.23 * i + 0.11 * k))
			elif not on and q.playing:
				q.stop()


## A faixa estéreo preserva a profundidade do recinto. As arquibancadas
## continuam posicionadas ao redor da câmera e respondem à tensão do lance.
func troca(novo: String, room := "", game := "") -> void:
	var space := ""
	if game in ["skate","dirt","obstacle"]:
		space = "parque_urbano"
	elif room in ["piscina","ginasio"] and novo == "arena":
		space = "quadra_cheia"
	elif room == "estadio" and novo == "arena":
		space = "arquibancada"
	_surge.stop()
	if space != _space:
		_bed.stop()
		_space = space
		_bed.stream = Sfx.stream(space,true) if space != "" else null
	if novo != tipo:
		tipo = novo
		_liga(false)


func surge() -> bool:
	if _space != "arquibancada" or _surge.playing:
		return false
	_surge.stream = Sfx.stream("explosao_gol")
	_surge.volume_db = linear_to_db(maxf(Sfx.vol_crowd*0.72,0.0001))
	_surge.play()
	return true


func passo(dt: float) -> void:
	_t += dt
	# a torcida acende rápido e apaga devagar
	agora = lerpf(agora, maxf(nivel, 0.0), 1.0 - exp(-(3.2 if nivel > agora else 0.9) * dt))
	var on := agora > 0.012 and tipo != "nada" and Sfx.vol_crowd > 0.01
	_liga(on)
	if not on:
		_bed.stop()
		_surge.stop()
		return
	if _surge.playing:
		_surge.volume_db = linear_to_db(maxf(0.0001,Sfx.vol_crowd*0.72*minf(agora*2.0,1.0)))
	if _bed.stream != null:
		if not _bed.playing:
			_bed.play()
		var focus := 0.62 if _surge.playing else 1.0
		_bed.volume_db = linear_to_db(maxf(0.0001,minf(agora*1.6,1.0)*focus*Sfx.vol_crowd*0.68))
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		global_position = cam.global_position
	var a := agora
	var w := [clampf(a * 3.2, 0.0, 1.0) * (1.0 - 0.55 * smoothstep(0.45, 0.9, a)), smoothstep(0.30, 0.70, a) * (1.0 - 0.5 * smoothstep(0.8, 1.0, a)), smoothstep(0.62, 1.0, a)]
	if tipo == "beira":
		w = [clampf(a * 1.6, 0.0, 0.8), 0.0, 0.0]
	for i in 4:
		# cada bloco respira no seu tempo
		var o := (0.72 if _bed.playing else 1.0) + 0.22 * sin(_t * (0.21 + 0.05 * i) + i * 1.7)
		for k in 3:
			(_p[i][k] as AudioStreamPlayer3D).volume_db = linear_to_db(maxf(0.0002, float(w[k]) * o * Sfx.vol_crowd * 0.62)) - 3.0
	_puxa -= dt
	if _puxa <= 0.0 and tipo == "arena":
		_puxa = randf_range(16.0, 34.0)
		if agora > 0.42 and agora < 0.8 and Mesa.cena == "":
			Sfx.reage("coro" if randf() < 0.45 else "palmas_ritmo", 0.45)
