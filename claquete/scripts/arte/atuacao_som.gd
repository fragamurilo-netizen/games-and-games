extends RefCounted
## Efeitos sem música. Dois filtros de ruído simulam o ar da sala e o vento.
## Os ataques independentes de palmas vêm da sessão-teste, nunca da trilha.
const TAXA := 16000


static func ambiente(tipo: String, semente: int, nota := 50.0) -> AudioStreamWAV:
	var r := RandomNumberGenerator.new()
	r.seed = hash([tipo, semente])
	var auditorio := tipo == "plateia"
	var vento := tipo == "vento"
	var tam := TAXA * (3 if auditorio else 5)
	var buf := PackedByteArray()
	buf.resize(tam * 2)
	var ar := 0.0
	var parede := 0.0
	var reflexo := 0.0
	var ritmo := 0.0
	var ataque := 0.0
	var emissao := clampf((nota - 31.0) / 61.0, 0, 1)
	var faixa := r.randf_range(0.028, 0.064) if vento else r.randf_range(0.11, 0.22)
	var proxima := r.randi_range(900, 3800)
	for i in tam:
		var v := r.randf_range(-1, 1)
		ar += (v - ar) * faixa
		parede += (ar - parede) * (0.007 if vento else 0.03)
		if i % 640 == 0: ritmo = lerpf(ritmo, r.randf_range(0.15, 1.2), 0.18)
		var volume := (ar - parede) * ((0.3 + ritmo) * 2.9 if vento else 0.67)
		if auditorio:
			if i >= proxima:
				ataque = r.randf_range(0.24, 0.95) * emissao
				proxima = i + r.randi_range(150, roundi(lerpf(8600, 670, emissao)))
			reflexo += (ataque * v - reflexo) * 0.66
			ataque *= 0.993
			volume += reflexo * 1.5
		var borda := smoothstep(0.0, 580.0, i) * smoothstep(0.0, 7200.0 if auditorio else 580.0, tam - i)
		buf.encode_s16(i * 2, roundi(32766 * clampf(volume * borda, -1, 1)))
	var a := AudioStreamWAV.new()
	a.format = AudioStreamWAV.FORMAT_16_BITS
	a.mix_rate = TAXA
	a.data = buf
	if not auditorio:
		a.loop_mode = AudioStreamWAV.LOOP_FORWARD
		a.loop_end = tam
	return a
