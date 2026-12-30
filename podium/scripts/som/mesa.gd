class_name Mesa
extends RefCounted
## Mesa de som: os canais, os efeitos de cada um e as cenas de mixagem.
##
##   Master (limitador) <- Musica (abaixa quando o locutor fala) · Torcida (sala) · Ambiente · Lances (sala) · Locutor (alto-falantes da arena) · Tela
##
## A sala muda com o lugar da prova: ginásio, piscina, estádio aberto ou campo.

const CANAIS := ["Vozes", "Cabine", "Musica", "Torcida", "Ambiente", "Lances", "Locutor", "Tela"]
## [tamanho, abafamento, quanto da sala entra nos lances, na torcida, atraso do primeiro eco (ms)]
const SALAS := {
	"ginasio": [0.72, 0.45, 0.20, 0.16, 28.0],
	"piscina": [0.86, 0.22, 0.30, 0.22, 34.0],
	"estadio": [0.90, 0.62, 0.11, 0.10, 78.0],
	"campo": [0.30, 0.80, 0.03, 0.02, 20.0],
	"estudio": [0.25, 0.80, 0.0, 0.05, 20.0],
}
static var pronta := false
static var sala := ""
static var submersa := false       # câmera debaixo d'água: o mundo de cima vira um ronco surdo
static var cena := ""              # "", "replay", "pausa"
static var _abafa := 20000.0       # corte de agudos da torcida e dos lances (cena)
static var _musica := 20000.0


static func bus(n: String) -> StringName:
	return StringName(n) if pronta else &"Master"


static func monta() -> void:
	if pronta:
		return
	for n: String in CANAIS:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, n)
			AudioServer.set_bus_send(i, &"Master")
	# A cabine não passa pelo filtro de corneta da arena. Os dois
	# microfones ainda abrem espaço na torcida e na música juntos.
	for channel: String in ["Locutor", "Cabine"]:
		AudioServer.set_bus_send(_i(channel), &"Vozes")
	var desk := AudioEffectCompressor.new()
	desk.threshold = -14.0
	desk.ratio = 2.3
	desk.attack_us = 7000.0
	desk.release_ms = 125.0
	AudioServer.add_bus_effect(_i("Cabine"), desk)
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -1.0
	lim.release = 0.12
	AudioServer.add_bus_effect(0, lim)
	for n: String in ["Lances", "Torcida"]:
		var r := AudioEffectReverb.new()
		r.dry = 1.0
		r.hipass = 0.12
		AudioServer.add_bus_effect(_i(n), r)
	for n: String in ["Lances", "Torcida", "Musica"]:
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = 20000.0
		f.resonance = 0.4
		AudioServer.add_bus_effect(_i(n), f)
	# pancadas fortes não estouram: compressor curto nos lances
	var c := AudioEffectCompressor.new()
	c.threshold = -9.0
	c.ratio = 3.0
	c.attack_us = 4000.0
	c.release_ms = 140.0
	AudioServer.add_bus_effect(_i("Lances"), c)
	# música e torcida abrem espaço para o locutor
	for n: String in ["Musica", "Torcida"]:
		var d := AudioEffectCompressor.new()
		d.threshold = -34.0
		d.ratio = 4.0 if n == "Musica" else 2.2
		d.attack_us = 30000.0
		d.release_ms = 500.0
		d.sidechain = &"Vozes"
		AudioServer.add_bus_effect(_i(n), d)
	# locutor: corneta de estádio, com a volta do som pela arquibancada
	var hp := AudioEffectHighPassFilter.new()
	hp.cutoff_hz = 260.0
	AudioServer.add_bus_effect(_i("Locutor"), hp)
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 5200.0
	AudioServer.add_bus_effect(_i("Locutor"), lp)
	var e := AudioEffectDelay.new()
	e.dry = 1.0
	e.tap1_delay_ms = 165.0
	e.tap1_level_db = -13.0
	e.tap1_pan = -0.5
	e.tap2_delay_ms = 290.0
	e.tap2_level_db = -18.0
	e.tap2_pan = 0.6
	AudioServer.add_bus_effect(_i("Locutor"), e)
	var rv := AudioEffectReverb.new()
	rv.room_size = 0.8
	rv.damping = 0.5
	rv.wet = 0.16
	AudioServer.add_bus_effect(_i("Locutor"), rv)
	pronta = true
	lugar("estudio")


static func _i(n: String) -> int:
	return AudioServer.get_bus_index(n)


static func _efeito(n: String, classe: String) -> AudioEffect:
	var b := _i(n)
	for k in AudioServer.get_bus_effect_count(b):
		if AudioServer.get_bus_effect(b, k).is_class(classe):
			return AudioServer.get_bus_effect(b, k)
	return null


static func lugar(n: String) -> void:
	if not pronta or n == sala:
		return
	sala = n
	var s: Array = SALAS[n]
	for k in 2:
		var r: AudioEffectReverb = _efeito(["Lances", "Torcida"][k], "AudioEffectReverb")
		r.room_size = s[0]
		r.damping = s[1]
		r.wet = s[2 + k]
		r.predelay_msec = s[4]


## Cena de mixagem: no replay o mundo fica abafado e distante; na pausa, também a música.
static func passo(dt: float) -> void:
	if not pronta:
		return
	var a := 1500.0 if cena == "replay" else (900.0 if cena == "pausa" else 20000.0)
	if submersa and cena != "pausa":
		a = 420.0
	var m := 1400.0 if cena == "pausa" else 20000.0
	var k := 1.0 - exp(-7.0 * dt)
	# em oitavas, que é como o ouvido percebe
	_abafa = exp(lerpf(log(_abafa), log(a), k))
	_musica = exp(lerpf(log(_musica), log(m), k))
	(_efeito("Torcida", "AudioEffectLowPassFilter") as AudioEffectFilter).cutoff_hz = _abafa
	(_efeito("Lances", "AudioEffectLowPassFilter") as AudioEffectFilter).cutoff_hz = lerpf(_abafa, 20000.0, 0.35) if cena == "replay" and not submersa else _abafa
	(_efeito("Musica", "AudioEffectLowPassFilter") as AudioEffectFilter).cutoff_hz = _musica
