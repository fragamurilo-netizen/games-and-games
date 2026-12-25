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
var _t := 0.0
var _puxa := 12.0                  # tempo até a torcida puxar palmas ou coro


func monta() -> void:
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


func troca(novo: String) -> void:
	if novo != tipo:
		tipo = novo
		_liga(false)


func passo(dt: float) -> void:
	_t += dt
	# a torcida acende rápido e apaga devagar
	agora = lerpf(agora, maxf(nivel, 0.0), 1.0 - exp(-(3.2 if nivel > agora else 0.9) * dt))
	var on := agora > 0.012 and tipo != "nada" and Sfx.vol_crowd > 0.01
	_liga(on)
	if not on:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		global_position = cam.global_position
	var a := agora
	var w := [clampf(a * 3.2, 0.0, 1.0) * (1.0 - 0.55 * smoothstep(0.45, 0.9, a)), smoothstep(0.30, 0.70, a) * (1.0 - 0.5 * smoothstep(0.8, 1.0, a)), smoothstep(0.62, 1.0, a)]
	if tipo == "beira":
		w = [clampf(a * 1.6, 0.0, 0.8), 0.0, 0.0]
	for i in 4:
		# cada bloco respira no seu tempo
		var o := 1.0 + 0.22 * sin(_t * (0.21 + 0.05 * i) + i * 1.7)
		for k in 3:
			(_p[i][k] as AudioStreamPlayer3D).volume_db = linear_to_db(maxf(0.0002, float(w[k]) * o * Sfx.vol_crowd * 0.62)) - 3.0
	_puxa -= dt
	if _puxa <= 0.0 and tipo == "arena":
		_puxa = randf_range(16.0, 34.0)
		if agora > 0.42 and agora < 0.8 and Mesa.cena == "":
			Sfx.reage("coro" if randf() < 0.45 else "palmas_ritmo", 0.45)
