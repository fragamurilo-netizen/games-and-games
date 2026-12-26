extends RefCounted
## Efeitos e ambientes. make(id, stop) devolve o AudioStreamWAV pronto; roda em qualquer thread.

const Synth := preload("res://scripts/reality/audio/synth.gd")

const UI := ["clique", "passar", "abrir", "fechar", "notificacao", "voto", "erro", "erro_leve", "ponto", "ponto_alto", "contagem", "contagem_ja"]
const FX := ["prova_abre", "prova_boa", "prova_fraca", "vitoria_curta", "sino", "telefone", "aplauso", "plateia", "vaia", "tensao_curta", "coracao", "eliminacao", "vinheta", "suspense",
	"passo", "passo_1", "passo_2", "passo_3", "passo_grama", "porta", "porta_vidro", "louca", "louca_1", "mergulho", "copo", "brinde", "gelo", "panela", "geladeira", "descarga", "torneira",
	"carta", "chave", "bloco", "disparo", "moeda", "estouro", "corda", "rangido", "vento", "acende", "bumbo", "caixa", "nota_0", "nota_1", "nota_2", "nota_3", "nota_4", "nota_5", "camera", "beijo", "tapinha", "trovao", "descarga", "vidro", "tapa"]
const AMB := ["amb_casa", "amb_jardim_dia", "amb_jardim_noite", "amb_piscina", "amb_cozinha", "amb_chuveiro", "amb_festa", "amb_academia", "amb_confessionario", "amb_prova", "amb_quarto_noite", "amb_chuva"]


static func ids() -> Array:
	return UI + FX + AMB


static func make(id: String, stop := {"v": false}) -> AudioStreamWAV:
	var s := Synth.new()
	s.stop = stop
	var peak := 0.8
	var stereo := true
	if id.begins_with("amb_"):
		s.open(22050, 18.0, true, hash(id))
		peak = _amb(id, s)
		return s.bake(peak, true)
	var sem := hash(id)
	match id:
		"clique":
			s.open(32000, 0.09, false, sem)
			s.add(s.drum(1900, 900, 0.006, 0.012, 0.08), 0, 0.8)
			s.add(s.hit(3000, 9000, 0.004, 0.03), 0, 0.25)
			peak = 0.5
		"passar":
			s.open(32000, 0.07, false, sem)
			s.add(s.fm(84, 0.06, 1.0, 0.4, 0.014, 0.01), 0, 0.5)
			peak = 0.22
		"abrir", "fechar":
			s.open(32000, 0.36, false, sem)
			var n := [67, 74, 79] if id == "abrir" else [79, 74, 67]
			for i in 3: s.add(s.fm(n[i], 0.26, 2.0, 0.8, 0.09, 0.05), i * 0.045, 0.5, i * 0.3 - 0.3)
			s.add(s.hit(1200, 7000, 0.05, 0.2, 0.06), 0, 0.18)
			peak = 0.45
		"notificacao":
			s.open(32000, 0.9, false, sem)
			s.add(s.fm(83, 0.6, 3.5, 1.1, 0.18, 0.06), 0, 0.6, -0.2)
			s.add(s.fm(90, 0.75, 3.5, 1.1, 0.22, 0.06), 0.11, 0.6, 0.2)
			s.echo(0.13, 0.4, 0.22)
			peak = 0.55
		"voto":
			s.open(32000, 1.1, false, sem)
			s.add(s.drum(180, 62, 0.03, 0.18, 0.7, 2.0, 0.3), 0, 1.0)
			s.add(s.fm(50, 1.0, 1.41, 3.0, 0.35, 0.12), 0.01, 0.35)
			s.add(s.hit(600, 4000, 0.02, 0.1), 0, 0.4)
			s.room(1.4, 0.4)
		"erro":
			s.open(32000, 0.5, false, sem)
			for i in 2: s.add(s.note(46 - i * 2, 0.14, {"kind": "sqr", "s": 1.0, "r": 0.05, "cut0": 1800.0}), i * 0.17, 0.6)
			peak = 0.4
		"erro_leve":
			s.open(32000, 0.22, false, sem)
			s.add(s.note(52, 0.1, {"kind": "tri", "s": 0.8, "r": 0.08, "bend": 3.0}), 0, 0.7)
			peak = 0.4
		"ponto", "ponto_alto":
			s.open(32000, 0.6, false, sem)
			var b := 76 if id == "ponto" else 81
			s.add(s.fm(b, 0.3, 2.0, 1.0, 0.1, 0.05), 0, 0.55, -0.15)
			s.add(s.fm(b + 7, 0.5, 2.0, 1.0, 0.16, 0.05), 0.07, 0.6, 0.15)
			if id == "ponto_alto": s.add(s.fm(b + 12, 0.45, 2.0, 1.2, 0.16, 0.05), 0.14, 0.6)
			peak = 0.55
		"contagem", "contagem_ja":
			s.open(32000, 0.35 if id == "contagem" else 0.9, false, sem)
			var m := 69 if id == "contagem" else 81
			s.add(s.note(m, 0.12 if id == "contagem" else 0.5, {"kind": "sqr", "s": 0.8, "r": 0.12, "cut0": 5000.0, "cut1": 2500.0}), 0, 0.6)
			s.add(s.drum(220, 80, 0.02, 0.1, 0.3, 1.5, 0.2), 0, 0.7)
			peak = 0.6
		"prova_abre":
			s.open(32000, 1.8, false, sem)
			for i in 4: s.add(s.note([57, 60, 64, 69][i], 0.16 if i < 3 else 0.7, {"kind": "brass", "voices": 3, "det": 7.0, "a": 0.015, "s": 0.8, "r": 0.2, "cut0": 5000.0, "cut1": 2600.0}), i * 0.13, 0.5, i * 0.2 - 0.3)
			s.add(s.drum(120, 46, 0.05, 0.3, 0.9, 2.0, 0.2), 0.39, 0.9)
			s.add(s.hit(5000, 14000, 0.4, 1.2), 0.39, 0.22)
			s.room(1.2, 0.35)
		"prova_boa", "vitoria_curta":
			s.open(32000, 2.0, false, sem)
			for i in 5:
				s.add(s.note([67, 72, 76, 79, 84][i], 0.12 if i < 4 else 0.8, {"kind": "brass", "voices": 3, "det": 8.0, "a": 0.012, "r": 0.25, "cut0": 6000.0, "cut1": 3500.0}), i * 0.1, 0.45, 0.2 * (i - 2))
				s.add(s.fm([79, 84, 88, 91, 96][i], 0.7, 2.0, 0.8, 0.25, 0.08), i * 0.1, 0.2)
			s.add(s.hit(5000, 14000, 0.5, 1.4), 0.4, 0.2)
			s.room(1.2, 0.35)
		"prova_fraca":
			s.open(32000, 1.6, false, sem)
			for i in 3: s.add(s.note([64, 62, 57][i], 0.24 if i < 2 else 0.6, {"kind": "brass", "voices": 2, "a": 0.03, "r": 0.2, "cut0": 1800.0, "vib": 2.0 if i == 2 else 0.0}), i * 0.28, 0.5)
			peak = 0.6
		"sino":      # chamada da produção
			s.open(32000, 4.2, false, sem)
			for i in 3:
				var t := i * 0.62
				for k in 5: s.add(s.fm([67, 79, 82.9, 86.1, 91][k], 3.0, [1.0, 1.41, 2.76, 1.5, 2.0][k], 0.9, [1.3, 0.9, 0.6, 0.5, 0.4][k], 0.2), t, [0.5, 0.35, 0.2, 0.16, 0.12][k] * (1.0 - i * 0.12), k * 0.15 - 0.3)
				s.add(s.hit(2500, 9000, 0.006, 0.03), t, 0.3)
			s.room(1.8, 0.4)
		"telefone":
			s.open(32000, 4.0, false, sem)
			for r in 2:
				for i in 28:
					var t := r * 2.0 + i * 0.045
					s.add(s.fm(88 if i % 2 == 0 else 84, 0.12, 1.52, 1.3, 0.05, 0.04), t, 0.5, -0.1 if i % 2 == 0 else 0.1)
			s.room(0.8, 0.3)
			peak = 0.75
		"aplauso", "plateia", "vaia":
			var dur := 5.0 if id == "aplauso" else 3.6
			s.open(32000, dur, false, sem)
			if id != "vaia":
				var claps: Array[PackedFloat32Array] = []
				for i in 14: claps.append(s.hit(500 + 90 * i, 2600 + 330 * i, 0.007 + 0.0006 * i, 0.06, 0.0004, str(i)))
				var many := 950 if id == "aplauso" else 330
				for i in many:
					var t := s.rng.randf() * (dur - 0.3)
					var e := minf(1.0, t * 2.0) * minf(1.0, (dur - t) * 0.65)
					s.add(claps[i % 14], t, s.rng.randf_range(0.05, 0.22) * e, s.rng.randf_range(-0.9, 0.9))
			for i in 16 if id != "aplauso" else 7:
				var up := id != "vaia"
				var m := s.rng.randf_range(58, 74) if up else s.rng.randf_range(43, 54)
				s.add(s.note(m, dur * 0.55, {"kind": "reed", "a": 0.35, "s": 0.8, "r": dur * 0.35, "vib": 3.0, "bend": -5.0 if up else 4.0, "cut0": 1500.0 if up else 700.0}), s.rng.randf() * 0.35, 0.05 if up else 0.09, s.rng.randf_range(-0.8, 0.8))
			s.fade(0.05, 1.1)
			s.room(1.6, 0.3)
		"tensao_curta", "suspense":
			var dur := 3.0 if id == "tensao_curta" else 5.5
			s.open(32000, dur, false, sem)
			for m in [38, 39, 45, 50.4]: s.add(s.note(m, dur - 1.0, {"kind": "str", "voices": 3, "det": 12.0, "a": dur * 0.45, "s": 1.0, "r": 0.9, "cut0": 500.0, "cut1": 2600.0, "ctau": 1.5}), 0, 0.3, 0.15 * (m - 43))
			s.add(s.drum(90, 38, 0.08, 0.7, 2.0, 2.0, 0.1), 0, 0.9)
			if id == "suspense":
				for i in 8: s.add(s.hit(3000, 9000, 0.004, 0.03), 0.5 + i * 0.5, 0.3, 0.4 if i % 2 else -0.4)
			s.room(1.8, 0.4)
		"coracao":
			s.open(32000, 1.0, false, sem)
			s.add(s.drum(75, 44, 0.03, 0.09, 0.35, 1.6), 0.02, 0.9)
			s.add(s.drum(65, 40, 0.03, 0.08, 0.3, 1.6), 0.27, 0.65)
			peak = 0.75
		"eliminacao":
			s.open(32000, 6.5, false, sem)
			s.add(s.drum(110, 32, 0.12, 1.2, 3.5, 2.5, 0.4), 0, 1.0)
			s.add(s.hit(200, 6000, 0.9, 3.0), 0, 0.18)
			var ch := [[57, 60, 64], [55, 59, 62], [53, 57, 60], [52, 56, 59]]
			for i in 4:
				for m: int in ch[i]:
					s.add(s.note(m, 1.15 if i < 3 else 2.0, {"kind": "str", "voices": 3, "det": 9.0, "a": 0.25, "s": 0.9, "r": 0.9, "cut0": 1500.0, "vib": 1.0}), i * 1.1, 0.2, (m - 57) * 0.06)
				s.add(s.fm(ch[i][2] + 12, 2.0, 1.0, 0.7, 0.8, 0.3), i * 1.1, 0.25)
				s.add(s.note(ch[i][0] - 24, 1.0, {"kind": "tri", "s": 0.9, "r": 0.4}), i * 1.1, 0.35)
			s.fade(0.0, 1.2)
			s.room(2.0, 0.4)
		"vinheta": _vinheta(s)
		"passo", "passo_1", "passo_2", "passo_3":
			s.open(32000, 0.2, false, sem)
			var k := s.rng.randf_range(0.85, 1.15)
			s.add(s.drum(150 * k, 70, 0.012, 0.022, 0.12), 0, 0.7)
			s.add(s.hit(400, 2400 * k, 0.012, 0.06), 0.0, 0.35)
			s.add(s.hit(1500, 5000, 0.012, 0.07, 0.004), 0.045, 0.14)
			peak = 0.45
			stereo = false
		"passo_grama":
			s.open(32000, 0.26, false, sem)
			for i in 9: s.add(s.hit(1800, 8000, 0.008, 0.04, 0.002, str(i % 3)), s.rng.randf() * 0.13, s.rng.randf_range(0.1, 0.35))
			s.add(s.drum(100, 60, 0.01, 0.02, 0.08), 0, 0.35)
			peak = 0.32
			stereo = false
		"porta":
			s.open(32000, 1.0, false, sem)
			s.add(s.hit(1800, 6000, 0.006, 0.04), 0.0, 0.5)
			s.add(s.hit(1200, 5000, 0.008, 0.05), 0.07, 0.4)
			s.add(s.note(58, 0.3, {"kind": "saw", "a": 0.1, "s": 0.4, "r": 0.15, "bend": -4.0, "vib": 8.0, "cut0": 1300.0}), 0.14, 0.05)
			s.add(s.drum(140, 58, 0.03, 0.09, 0.4, 1.8, 0.35), 0.55, 0.9)
			s.add(s.hit(300, 2500, 0.03, 0.2), 0.55, 0.4)
			s.room(0.9, 0.35)
			stereo = false
		"porta_vidro":
			s.open(32000, 1.1, false, sem)
			s.add(s.hit(250, 1800, 0.5, 0.75, 0.2), 0, 0.35)
			s.add(s.drum(200, 95, 0.02, 0.05, 0.25, 1.4, 0.3), 0.72, 0.8)
			s.add(s.fm(77, 0.3, 2.4, 1.5, 0.06, 0.05), 0.72, 0.15)
			stereo = false
		"louca", "louca_1":
			s.open(32000, 0.9, false, sem)
			for i in 4 if id == "louca" else 2:
				var t := i * s.rng.randf_range(0.09, 0.2)
				var m := s.rng.randf_range(88, 99)
				s.add(s.fm(m, 0.4, 2.71, 1.6, 0.07, 0.03), t, 0.5)
				s.add(s.fm(m + 7.3, 0.3, 1.93, 0.8, 0.04, 0.03), t, 0.3)
				s.add(s.hit(2500, 9000, 0.004, 0.02), t, 0.3)
			s.room(0.6, 0.25)
			peak = 0.5
			stereo = false
		"mergulho":
			s.open(32000, 1.9, false, sem)
			s.add(s.drum(190, 55, 0.05, 0.12, 0.5, 1.6), 0, 0.8)
			s.add(s.hit(350, 5200, 0.28, 1.3, 0.012), 0, 0.75)
			s.add(s.hit(1500, 9000, 0.45, 1.6, 0.12), 0.05, 0.3)
			for i in 16: s.add(s.drum(s.rng.randf_range(350, 700), s.rng.randf_range(800, 1500), 0.03, 0.02, 0.1), s.rng.randf_range(0.25, 1.5), s.rng.randf_range(0.04, 0.12), s.rng.randf_range(-0.5, 0.5))
		"copo", "brinde":
			s.open(32000, 1.4, false, sem)
			for i in 1 if id == "copo" else 3:
				var m := 93.0 + i * 1.7
				for k in 3: s.add(s.fm(m + [0, 14.2, 23.5][k], 1.1, 1.0, 0.2, [0.32, 0.16, 0.08][k], 0.05), i * 0.09, [0.5, 0.25, 0.14][k], (i - 1) * 0.3)
				s.add(s.hit(4000, 12000, 0.003, 0.015), i * 0.09, 0.2)
			peak = 0.45
		"vidro":
			# estouro seco e uma chuva de cacos que assenta
			s.open(32000, 1.6, false, sem)
			s.add(s.hit(2200, 14000, 0.004, 0.10), 0, 0.85)
			s.add(s.drum(420, 160, 0.01, 0.03, 0.12, 1.4, 0.4), 0, 0.5)
			for i in 34:
				var t := 0.01 + pow(s.rng.randf(), 2.2) * 1.05
				s.add(s.fm(s.rng.randf_range(92, 112), 0.22, s.rng.randf_range(1.6, 3.1), 0.9, s.rng.randf_range(0.02, 0.07), 0.02), t, s.rng.randf_range(0.08, 0.34) * (1.0 - t * 0.6), s.rng.randf_range(-0.5, 0.5))
			s.room(0.8, 0.25)
			peak = 0.7
			stereo = false
		"tapa":
			s.open(32000, 0.35, false, sem)
			s.add(s.hit(900, 7000, 0.002, 0.035), 0, 1.0)
			s.add(s.drum(330, 150, 0.006, 0.02, 0.08, 1.4, 0.3), 0, 0.5)
			s.room(0.5, 0.2)
			peak = 0.7
			stereo = false
		"gelo":
			s.open(32000, 0.7, false, sem)
			for i in 5: s.add(s.fm(s.rng.randf_range(94, 104), 0.15, 2.3, 1.0, 0.03, 0.02), i * s.rng.randf_range(0.05, 0.11), s.rng.randf_range(0.2, 0.5))
			peak = 0.38
			stereo = false
		"panela":
			s.open(32000, 1.0, false, sem)
			for k in 4: s.add(s.fm([62, 69.4, 76.8, 83.1][k], 0.8, 1.7, 1.8, 0.2 - k * 0.035, 0.05), 0, 0.4 - k * 0.07)
			s.add(s.hit(800, 5000, 0.01, 0.05), 0, 0.4)
			peak = 0.55
			stereo = false
		"geladeira":
			s.open(32000, 0.7, false, sem)
			s.add(s.hit(200, 1500, 0.06, 0.25, 0.02), 0, 0.5)
			s.add(s.drum(120, 60, 0.02, 0.06, 0.25, 1.3), 0.05, 0.6)
			s.add(s.fm(91, 0.2, 2.6, 1.0, 0.03, 0.02), 0.2, 0.12)
			s.add(s.fm(94, 0.2, 2.6, 1.0, 0.03, 0.02), 0.27, 0.1)
			peak = 0.5
			stereo = false
		"descarga":
			s.open(32000, 4.0, false, sem)
			s.add(s.hit(150, 2600, 1.3, 3.8, 0.25), 0, 0.8)
			s.add(s.hit(80, 500, 0.9, 3.0, 0.5, "g"), 0.4, 0.6)
			s.fade(0.02, 1.0)
			peak = 0.55
		"torneira":
			s.open(32000, 2.4, false, sem)
			s.add(s.hit(900, 6500, 6.0, 2.3, 0.08), 0, 0.5)
			s.fade(0.05, 0.4)
			peak = 0.35
			stereo = false
		"carta":
			s.open(32000, 0.16, false, sem)
			s.add(s.hit(1200, 8000, 0.018, 0.1, 0.012), 0, 0.6)
			s.add(s.drum(420, 210, 0.008, 0.014, 0.07), 0.05, 0.5)
			peak = 0.45
		"chave":
			s.open(32000, 0.9, false, sem)
			for i in 6: s.add(s.fm(s.rng.randf_range(95, 106), 0.25, 1.83, 1.4, 0.05, 0.03), i * 0.045, 0.35, s.rng.randf_range(-0.3, 0.3))
			s.add(s.fm(88, 0.6, 2.0, 0.8, 0.2, 0.06), 0.28, 0.5)
			peak = 0.5
		"bloco":
			s.open(32000, 0.35, false, sem)
			s.add(s.drum(230, 110, 0.012, 0.045, 0.25, 1.8, 0.4), 0, 0.9)
			s.add(s.hit(500, 3000, 0.015, 0.08), 0, 0.4)
		"disparo":
			s.open(32000, 0.3, false, sem)
			s.add(s.drum(900, 130, 0.018, 0.05, 0.22, 2.0, 0.5), 0, 0.8)
			s.add(s.hit(1500, 9000, 0.02, 0.12), 0, 0.4)
			peak = 0.5
		"moeda":
			s.open(32000, 0.6, false, sem)
			s.add(s.note(83, 0.06, {"kind": "sqr", "s": 0.7, "r": 0.02, "cut0": 7000.0}), 0, 0.4)
			s.add(s.note(88, 0.3, {"kind": "sqr", "s": 0.3, "d": 0.12, "r": 0.15, "cut0": 7000.0}), 0.06, 0.4)
			peak = 0.42
		"descarga":
			s.open(32000, 3.4, false, sem)
			s.add(s.hit(240, 2600, 0.9, 3.0, 0.12, "a"), 0, 0.8, 0.1)
			s.add(s.hit(90, 700, 0.7, 2.6, 0.25, "b"), 0.15, 0.7, -0.2)
			for i in 14: s.add(s.drum(320 + 40 * (i % 5), 190, 0.04, 0.03, 0.12), 1.3 + i * 0.12, 0.10)
			s.room(0.8, 0.3)
		"trovao":
			s.open(32000, 4.6, false, sem)
			s.add(s.hit(700, 5200, 0.07, 0.5, 0.002, "a"), 0, 0.55, 0.25)
			s.add(s.hit(40, 420, 0.9, 4.2, 0.03, "b"), 0.03, 1.0, -0.1)
			s.add(s.hit(30, 180, 1.4, 3.6, 0.35, "c"), 0.7, 0.8, 0.3)
			s.room(2.6, 0.4)
		"estouro":
			s.open(32000, 1.3, false, sem)
			s.add(s.drum(260, 36, 0.05, 0.3, 1.0, 3.0, 0.6), 0, 1.0)
			s.add(s.hit(150, 7000, 0.18, 0.9), 0, 0.8)
			s.room(1.3, 0.35)
		"corda", "rangido":
			s.open(32000, 0.45, false, sem)
			for i in 9: s.add(s.hit(700, 2600, 0.008, 0.03, 0.002, str(i % 3)), i * (0.03 if id == "corda" else 0.042), 0.3 + 0.05 * i)
			s.add(s.note(45 if id == "corda" else 57, 0.25, {"kind": "saw", "a": 0.06, "r": 0.1, "vib": 12.0, "cut0": 900.0}), 0, 0.14)
			peak = 0.38
			stereo = false
		"vento":
			s.open(32000, 1.7, false, sem)
			s.add(s.hit(300, 1400, 0.5, 1.6, 0.35), 0, 0.7, -0.4)
			s.add(s.hit(500, 2200, 0.45, 1.5, 0.45, "b"), 0.08, 0.5, 0.5)
			s.fade(0.1, 0.4)
			peak = 0.45
		"acende":
			s.open(32000, 0.14, false, sem)
			s.add(s.fm(74, 0.12, 1.0, 0.5, 0.03, 0.02), 0, 0.6)
			peak = 0.35
		"bumbo":
			s.open(32000, 0.4, false, sem)
			s.add(s.drum(160, 46, 0.03, 0.12, 0.38, 2.2, 0.25), 0, 1.0)
			peak = 0.7
		"caixa":
			s.open(32000, 0.3, false, sem)
			s.add(s.drum(240, 170, 0.02, 0.05, 0.15), 0, 0.5)
			s.add(s.hit(900, 9000, 0.06, 0.25), 0, 0.6)
			peak = 0.55
		"nota_0", "nota_1", "nota_2", "nota_3", "nota_4", "nota_5":
			s.open(32000, 0.7, false, sem)
			var m: int = [60, 62, 64, 67, 69, 72][int(id.substr(5))]
			s.add(s.fm(m, 0.65, 2.0, 1.6, 0.2, 0.09), 0, 0.6)
			s.add(s.fm(m + 12, 0.5, 1.0, 0.4, 0.14, 0.05), 0, 0.3)
			peak = 0.6
		"camera":
			s.open(32000, 0.3, false, sem)
			for t in [0.0, 0.06]: s.add(s.hit(1800, 9000, 0.008, 0.05), t, 0.6)
			s.add(s.drum(500, 260, 0.01, 0.015, 0.08), 0.06, 0.3)
			peak = 0.4
		"beijo":
			s.open(32000, 0.22, false, sem)
			s.add(s.hit(1500, 6500, 0.03, 0.09, 0.05), 0, 0.3)
			s.add(s.drum(700, 1900, 0.02, 0.018, 0.08), 0.08, 0.5)
			peak = 0.3
			stereo = false
		"tapinha":
			s.open(32000, 0.2, false, sem)
			s.add(s.hit(500, 3200, 0.014, 0.08), 0, 0.7)
			s.add(s.drum(210, 120, 0.01, 0.02, 0.1), 0, 0.4)
			peak = 0.4
			stereo = false
		_:
			return null
	return s.bake(peak, stereo)


## Vinheta de abertura, 7,5 s: pulsação, subida, tema de cinco notas e acorde aberto.
static func _vinheta(s) -> void:
	s.open(32000, 8.0, false, 2026)
	for i in 6:
		s.add(s.drum(70, 42, 0.03, 0.10, 0.4, 1.8), i * 0.42, 0.5 + 0.06 * i)
		s.add(s.drum(60, 38, 0.03, 0.08, 0.35, 1.8), i * 0.42 + 0.14, 0.32 + 0.05 * i)
	for m in [45, 52, 57]:
		s.add(s.note(m, 2.4, {"kind": "saw", "voices": 3, "det": 14.0, "a": 2.2, "s": 1.0, "r": 0.12, "cut0": 200.0, "cut1": 3800.0, "ctau": 1.6}), 0.1, 0.22, (m - 51) * 0.05)
	s.add(s.hit(1500, 12000, 3.0, 2.0, 1.9), 0.55, 0.25)
	var T := 2.56
	s.add(s.drum(180, 36, 0.07, 0.8, 2.4, 2.6, 0.5), T, 1.0)
	s.add(s.hit(4000, 14000, 0.9, 2.6), T, 0.3)
	var th := [[69, 0.0, 0.30], [76, 0.36, 0.16], [74, 0.54, 0.16], [72, 0.72, 0.30], [79, 1.08, 0.62], [77, 1.80, 0.16], [76, 1.98, 0.16], [81, 2.16, 1.9]]
	for q: Array in th:
		for o in [0, -12]:
			s.add(s.note(q[0] + o, q[2], {"kind": "brass", "voices": 3, "det": 9.0, "a": 0.014, "s": 0.85, "r": 0.3, "cut0": 6500.0, "cut1": 3200.0, "vib": 1.0}), T + q[1], 0.34 if o == 0 else 0.24, 0.15 if o == 0 else -0.15)
		s.add(s.fm(q[0] + 12, 1.0, 3.5, 0.9, 0.35, 0.08), T + q[1], 0.12, 0.3)
	var ch := [[0.0, [45, 57, 60, 64]], [1.08, [41, 57, 60, 65]], [2.16, [45, 57, 61, 64, 69]]]
	for c: Array in ch:
		for m: int in c[1]:
			s.add(s.note(m, 0.95 if c[0] < 2.0 else 2.1, {"kind": "str", "voices": 3, "det": 11.0, "a": 0.03, "s": 0.9, "r": 0.5, "cut0": 4200.0}), T + c[0], 0.16, (m - 58) * 0.05)
	for i in 12:
		var t := T + i * 0.18
		s.add(s.drum(150, 46, 0.03, 0.12, 0.4, 2.0, 0.2) if i % 3 == 0 else s.hit(900, 9000, 0.05, 0.2), t, 0.65 if i % 3 == 0 else (0.3 if i % 3 == 2 else 0.12))
	s.add(s.drum(180, 36, 0.07, 0.8, 2.4, 2.6, 0.5), T + 2.16, 0.9)
	s.add(s.hit(4000, 14000, 0.9, 2.6, 0.0005, "z"), T + 2.16, 0.3)
	s.fade(0.0, 1.6)
	s.room(1.7, 0.32)


static func _amb(id: String, s) -> float:
	var r: RandomNumberGenerator = s.rng
	match id:
		"amb_casa":
			s.bed(60, 420, 0.5, 0.2)
			s.bed(1200, 4200, 0.03, 0.4)
			for i in 18: s.add(s.hit(2600, 7000, 0.0025, 0.012), i * 1.0, 0.05, 0.6)
			for i in 3: s.add(s.drum(130, 80, 0.02, 0.03, 0.12), r.randf() * 18, 0.05, r.randf_range(-0.8, 0.8))
			return 0.16
		"amb_quarto_noite":
			s.bed(50, 300, 0.5, 0.25)
			for i in 5:       # respiração de quem dorme
				s.add(s.hit(300, 1300, 0.7, 1.5, 0.7), i * 3.6, 0.10, -0.4)
				s.add(s.hit(200, 900, 0.8, 1.6, 0.4, "e"), i * 3.6 + 1.5, 0.08, -0.4)
			_crickets(s, r, 0.035)
			return 0.15
		"amb_jardim_dia":
			s.bed(200, 1400, 0.30, 0.6)
			s.bed(1800, 6000, 0.07, 0.7, 2)
			for i in 15:
				var t := r.randf() * 18
				var pan := r.randf_range(-0.9, 0.9)
				var b := r.randf_range(2400, 4300)
				for k in r.randi_range(2, 6):
					s.add(s.drum(b * r.randf_range(0.9, 1.2), b * r.randf_range(0.7, 1.15), 0.025, 0.03, 0.09), t + k * r.randf_range(0.10, 0.14), r.randf_range(0.05, 0.13), pan)
			return 0.32
		"amb_jardim_noite":
			s.bed(120, 900, 0.22, 0.5)
			_crickets(s, r, 0.13)
			for i in 9:       # sapo ao longe
				var t := r.randf() * 18
				for k in 2: s.add(s.note(43, 0.07, {"kind": "pulse", "a": 0.01, "r": 0.05, "cut0": 900.0}), t + k * 0.16, 0.06, 0.7)
			return 0.32
		"amb_chuva":
			s.bed(250, 1800, 0.42, 0.25, 3)
			s.bed(2200, 9000, 0.34, 0.18, 5)
			for i in 150:
				var f := r.randf_range(700, 2600)
				s.add(s.drum(f, f * 0.7, 0.012, 0.014, 0.05), r.randf() * 18, r.randf_range(0.02, 0.09), r.randf_range(-0.9, 0.9))
			return 0.4
		"amb_piscina":
			s.bed(180, 1100, 0.35, 0.75, 7)
			s.bed(900, 4200, 0.09, 0.8, 5)
			for i in 90:
				var f := r.randf_range(320, 900)
				s.add(s.drum(f, f * r.randf_range(1.3, 1.9), 0.03, 0.025, 0.1), r.randf() * 18, r.randf_range(0.02, 0.10), r.randf_range(-0.9, 0.9))
			return 0.3
		"amb_cozinha":
			s.bed(60, 380, 0.4, 0.15)
			for m in [35, 47, 54]:
				s.add(_hum(s, m), 0, 0.05)
			s.bed(2500, 9000, 0.05, 0.9, 4)
			for i in 7: s.add(s.fm(r.randf_range(86, 98), 0.4, 2.71, 1.5, 0.06, 0.03), r.randf() * 18, r.randf_range(0.03, 0.08), r.randf_range(-0.7, 0.7))
			return 0.26
		"amb_chuveiro":
			s.bed(500, 8500, 0.55, 0.12, 9)
			s.bed(120, 700, 0.22, 0.2)
			for i in 160: s.add(s.drum(r.randf_range(700, 1500), r.randf_range(500, 900), 0.01, 0.008, 0.04), r.randf() * 18, r.randf_range(0.04, 0.14), r.randf_range(-0.8, 0.8))
			return 0.34
		"amb_festa", "amb_prova":
			# burburinho: sílabas soltas de muitas vozes sobrepostas
			s.bed(200, 1500, 0.10, 0.3)
			var base: Array = []
			for i in 26:
				var f := r.randf()
				base.append(s.note(r.randf_range(43, 64), r.randf_range(0.09, 0.2), {"kind": "reed", "a": 0.03, "s": 0.7, "r": 0.07, "vib": 4.0, "bend": r.randf_range(-3, 3), "cut0": lerpf(700, 2100, f), "cut1": lerpf(1700, 600, f)}))
			for i in 1000 if id == "amb_festa" else 700:
				s.add(base[i % 26], r.randf() * 18, r.randf_range(0.02, 0.09), r.randf_range(-0.95, 0.95))
			if id == "amb_festa":
				for i in 8: s.add(s.fm(r.randf_range(92, 98), 0.8, 1.0, 0.2, 0.2, 0.05), r.randf() * 18, 0.05, r.randf_range(-0.8, 0.8))
			else:
				for i in 60: s.add(s.hit(900, 3800, 0.009, 0.05, 0.0005, str(i % 4)), r.randf() * 18, r.randf_range(0.02, 0.07), r.randf_range(-0.9, 0.9))
			return 0.3
		"amb_academia":
			s.bed(70, 600, 0.4, 0.1)
			s.add(_hum(s, 38), 0, 0.06)
			for i in 6: s.add(s.fm(r.randf_range(68, 74), 0.5, 1.9, 1.5, 0.1, 0.04), i * 3.0 + r.randf(), 0.06, 0.5)
			return 0.22
		"amb_confessionario":
			s.bed(40, 220, 0.5, 0.1)
			s.add(_hum(s, 35), 0, 0.03)
			return 0.1
	return 0.3


## Zumbido contínuo com número inteiro de ciclos no laço.
static func _hum(s, m: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(s.n)
	var cyc := roundf(Synth.hz(m) * s.n / s.sr)
	var w: float = TAU * cyc / s.n
	for i in out.size():
		out[i] = sin(w * i) + 0.4 * sin(w * 2.0 * i + 0.7) + 0.2 * sin(w * 3.0 * i + 1.9)
	return out


static func _crickets(s, r: RandomNumberGenerator, g: float) -> void:
	for c in 5:
		var f := r.randf_range(3700, 4900)
		var b: PackedFloat32Array = s.drum(f, f * 0.985, 0.02, 0.008, 0.028)
		var pan := r.randf_range(-0.95, 0.95)
		var per: float = 18.0 / roundf(18.0 / r.randf_range(0.42, 0.95))
		var gg := g * r.randf_range(0.35, 1.0)
		var k := 0
		var pulses := r.randi_range(3, 5)
		var off := r.randf() * per
		while k * per < 17.99:
			if r.randf() < 0.93:
				for q in pulses:
					s.add(b, off + k * per + q * 0.036, gg * (0.6 + 0.13 * q), pan)
			k += 1
