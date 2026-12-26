class_name ArchCity
extends RefCounted
## Cidade na beira da rua das provas de estrada: prédios com fachada de verdade (loja ou portaria no térreo, janelas
## com moldura, peitoril e venezianas, sacadas com grade e floreira, cornija com dentículos, calha, telhado de duas
## águas ou laje com equipamentos) e mobília de calçada (banco, lixeira, hidrante, semáforo, abrigo de ônibus,
## floreira, bicicletário, faixa de pedestres e galhardetes dos jogos nos postes). Usado por Venues.road.

const GLASS := Color(0.16, 0.24, 0.33)
const LIT := Color(1.0, 0.88, 0.60)
const TRIM := Color("#f1ede2")
const IRON := Color("#2c303a")
const TILE := Color("#a6583c")


## Janela na fachada: F tem x ao longo da parede, y para cima e z para fora; c = centro da janela.
## kind: 0 simples, 1 com venezianas, 2 porta-balcão com sacada, 3 com ar-condicionado embaixo.
static func window(b: Build, F: Transform3D, c: Vector3, w: float, h: float, kind: int, trim: Color, accent: Color, lit: bool, fine: bool) -> void:
	b.at(F * Transform3D(Basis.IDENTITY, c))
	# moldura saliente e vidro recuado dentro dela
	b.color(trim, 0.6)
	b.box(Vector3(0, h * 0.5 + 0.07, 0.05), Vector3(w + 0.26, 0.14, 0.16))
	for e: float in [-1.0, 1.0]:
		b.box(Vector3(e * (w * 0.5 + 0.06), 0, 0.04), Vector3(0.12, h, 0.14))
	# peitoril com pingadeira
	if kind != 2:
		b.box(Vector3(0, -h * 0.5 - 0.06, 0.09), Vector3(w + 0.36, 0.12, 0.26))
	if lit:
		b.color(LIT, 0.4)
		b.glow = 0.55
	else:
		b.color(GLASS, 0.12)
	b.box(Vector3(0, 0, -0.02), Vector3(w, h, 0.06))
	b.glow = 0.0
	if fine:
		# caixilho: travessa e montante
		b.color(trim.darkened(0.08), 0.5)
		b.box(Vector3(0, h * 0.12, 0.02), Vector3(w, 0.05, 0.05))
		b.box(Vector3(0, 0, 0.02), Vector3(0.05, h, 0.05))
		if not lit and kind == 0:
			# cortina meio fechada
			b.color(Color(0.86, 0.84, 0.78), 0.9)
			b.box(Vector3(-w * 0.3, 0.0, 0.0), Vector3(w * 0.34, h * 0.96, 0.04))
	match kind:
		1:
			b.color(accent, 0.75)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (w * 0.5 + 0.12 + w * 0.24), 0, 0.06), Vector3(w * 0.46, h, 0.05))
				if fine:
					b.color(accent.darkened(0.2), 0.8)
					for k in 5:
						b.box(Vector3(e * (w * 0.5 + 0.12 + w * 0.24), -h * 0.4 + k * h * 0.2, 0.09), Vector3(w * 0.38, 0.03, 0.02))
					b.color(accent, 0.75)
		2:
			# sacada: laje, mísulas, grade com balaústres e floreira
			var bw := w + 0.9
			b.color(trim.darkened(0.12), 0.7)
			b.box(Vector3(0, -h * 0.5 - 0.08, 0.55), Vector3(bw, 0.14, 1.1))
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (bw * 0.5 - 0.15), -h * 0.5 - 0.3, 0.3), Vector3(0.12, 0.34, 0.5), Basis(Vector3.RIGHT, 0.5))
			b.color(IRON, 0.45)
			b.box(Vector3(0, -h * 0.5 + 1.0, 1.06), Vector3(bw, 0.05, 0.05))
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (bw * 0.5 - 0.03), -h * 0.5 + 1.0, 0.55), Vector3(0.05, 0.05, 1.05))
			var nb := int(bw / (0.16 if fine else 0.4))
			for k in nb + 1:
				b.box(Vector3(-bw * 0.5 + 0.03 + (bw - 0.06) * k / nb, -h * 0.5 + 0.5, 1.06), Vector3(0.025, 1.0, 0.025))
			if fine:
				for e: float in [-1.0, 1.0]:
					for k in 3:
						b.box(Vector3(e * (bw * 0.5 - 0.03), -h * 0.5 + 0.5, 0.2 + k * 0.3), Vector3(0.025, 1.0, 0.025))
				b.color(Color("#8a5a3a"), 0.8)
				b.box(Vector3(bw * 0.2, -h * 0.5 + 0.2, 0.86), Vector3(bw * 0.45, 0.24, 0.26))
				b.color(Color("#3f7a3a"), 0.9)
				for k in 4:
					b.ball(Vector3(bw * 0.2 + (k - 1.5) * bw * 0.1, -h * 0.5 + 0.42, 0.86), 0.17, 6, Vector3(1, 0.8, 1))
				b.color(Color("#d85a6a") if int(c.y) % 2 == 0 else Color("#f0c84a"), 0.8)
				for k in 3:
					b.ball(Vector3(bw * 0.2 + (k - 1.0) * bw * 0.12, -h * 0.5 + 0.56, 0.9), 0.07, 5)
		3:
			# ar-condicionado de janela com suporte
			b.color(Color("#d8dadc"), 0.5)
			b.box(Vector3(w * 0.1, -h * 0.5 - 0.42, 0.3), Vector3(0.8, 0.5, 0.5))
			b.color(Color("#8a8f98"), 0.6)
			b.box(Vector3(w * 0.1, -h * 0.5 - 0.42, 0.56), Vector3(0.66, 0.36, 0.02))
			b.box(Vector3(w * 0.1, -h * 0.5 - 0.7, 0.26), Vector3(0.7, 0.04, 0.5))


## Toldo de lona em faixas, com bambinela, sobre uma vitrine. c = meio da borda de cima, junto à parede.
static func awning(b: Build, F: Transform3D, c: Vector3, w: float, col: Color, fine: bool) -> void:
	b.at(F * Transform3D(Basis.IDENTITY, c))
	var n := maxi(2, int(w / 0.55)) if fine else 1
	for k in n:
		var x0 := -w * 0.5 + w * k / n
		var x1 := -w * 0.5 + w * (k + 1.0) / n
		b.color(col if k % 2 == 0 else TRIM, 0.85)
		b.quad(Vector3(x0, 0, 0), Vector3(x1, 0, 0), Vector3(x1, -0.55, 1.3), Vector3(x0, -0.55, 1.3))
		b.quad(Vector3(x1, -0.03, 0), Vector3(x0, -0.03, 0), Vector3(x0, -0.58, 1.3), Vector3(x1, -0.58, 1.3))
		# bambinela em bico
		b.tri(Vector3(x0, -0.55, 1.3), Vector3(x1, -0.55, 1.3), Vector3((x0 + x1) * 0.5, -0.82, 1.3))
		b.tri(Vector3(x1, -0.55, 1.3), Vector3(x0, -0.55, 1.3), Vector3((x0 + x1) * 0.5, -0.82, 1.3))
	b.color(col.darkened(0.25), 0.8)
	for e: float in [-1.0, 1.0]:
		b.tri(Vector3(e * w * 0.5, 0, 0), Vector3(e * w * 0.5, -0.55, 1.3), Vector3(e * w * 0.5, -0.55, 0))
		b.tri(Vector3(e * w * 0.5, 0, 0), Vector3(e * w * 0.5, -0.55, 0), Vector3(e * w * 0.5, -0.55, 1.3))
	b.color(IRON, 0.5)
	for e: float in [-1.0, 1.0]:
		Arch.bar(b, Vector3(e * (w * 0.5 - 0.05), -0.56, 1.28), Vector3(e * (w * 0.5 - 0.05), -1.0, 0.0), 0.015)


## Térreo de uma fachada de largura w e altura g. tipo: 0 loja com vitrine e toldo, 1 portaria de prédio, 2 garagem e loja.
static func ground_floor(b: Build, F: Transform3D, w: float, g: float, tipo: int, col: Color, accent: Color, rng: RandomNumberGenerator, fine: bool) -> void:
	b.at(F)
	# embasamento de pedra, pilastras e viga de borda
	b.color(col.darkened(0.42), 0.8)
	b.box(Vector3(0, 0.3, 0.05), Vector3(w + 0.12, 0.6, 0.12))
	b.color(col.darkened(0.25), 0.8)
	var nbay := maxi(2, int(w / 3.4))
	for k in nbay + 1:
		var x := -w * 0.5 + w * k / nbay
		b.box(Vector3(x, g * 0.5, 0.08), Vector3(0.4, g, 0.2))
		b.box(Vector3(x, 0.25, 0.11), Vector3(0.5, 0.5, 0.26))
	b.color(TRIM.darkened(0.1), 0.7)
	b.box(Vector3(0, g - 0.12, 0.14), Vector3(w + 0.3, 0.24, 0.34))
	b.box(Vector3(0, g + 0.04, 0.2), Vector3(w + 0.4, 0.08, 0.44))
	var bw := w / nbay
	var door := rng.randi() % nbay
	for k in nbay:
		var cx := -w * 0.5 + bw * (k + 0.5)
		var ow := bw - 0.5
		b.at(F * Transform3D(Basis.IDENTITY, Vector3(cx, 0, 0)))
		if tipo == 2 and k == (door + 1) % nbay:
			# porta de garagem de enrolar
			b.color(Color("#8c9098"), 0.5)
			b.box(Vector3(0, (g - 0.9) * 0.5, 0.0), Vector3(ow, g - 0.9, 0.06))
			if fine:
				b.color(Color("#70747c"), 0.5)
				for j in int((g - 0.9) / 0.22):
					b.box(Vector3(0, 0.12 + j * 0.22, 0.035), Vector3(ow, 0.03, 0.02))
			b.color(Color("#e8c23a"), 0.6)
			b.box(Vector3(0, 0.06, 0.06), Vector3(ow, 0.12, 0.08))
			continue
		if k == door:
			# porta: degrau, folhas com visor, bandeira e (na portaria) marquise com número
			b.color(Color("#9a9690"), 0.85)
			b.box(Vector3(0, 0.07, 0.3), Vector3(ow * 0.8, 0.14, 0.6))
			b.color(accent.darkened(0.35) if tipo != 1 else Color("#3a2a1e"), 0.5)
			b.box(Vector3(0, 1.2, 0.0), Vector3(minf(ow * 0.6, 1.7), 2.2, 0.08))
			b.color(GLASS, 0.12)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * minf(ow * 0.15, 0.42), 1.45, 0.045), Vector3(minf(ow * 0.2, 0.55), 1.3, 0.02))
			b.box(Vector3(0, 2.6, 0.0), Vector3(minf(ow * 0.6, 1.7), 0.45, 0.06))
			b.color(Color("#c8b070"), 0.3)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * 0.08, 1.15, 0.08), Vector3(0.03, 0.4, 0.04))
			b.color(TRIM, 0.6)
			b.box(Vector3(0, 2.9, 0.05), Vector3(minf(ow * 0.6, 1.7) + 0.3, 0.12, 0.16))
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (minf(ow * 0.3, 0.85) + 0.09), 1.45, 0.05), Vector3(0.12, 2.9, 0.14))
			if tipo == 1:
				b.color(col.darkened(0.3), 0.7)
				b.box(Vector3(0, 3.05, 0.7), Vector3(ow * 0.9, 0.14, 1.4))
				b.color(IRON, 0.5)
				for e: float in [-1.0, 1.0]:
					Arch.bar(b, Vector3(e * ow * 0.4, 3.1, 1.35), Vector3(e * ow * 0.4, g - 0.3, 0.05), 0.015)
				# luminária e interfone
				b.color(LIT, 0.3)
				b.glow = 0.8
				b.box(Vector3(0, 2.96, 0.7), Vector3(0.5, 0.04, 0.3))
				b.glow = 0.0
				b.color(Color("#b8bcc4"), 0.4)
				b.box(Vector3(minf(ow * 0.3, 0.85) + 0.35, 1.4, 0.05), Vector3(0.18, 0.3, 0.05))
			continue
		if tipo == 1:
			# janela de térreo com grade de ferro
			b.color(TRIM, 0.6)
			b.box(Vector3(0, 1.9, 0.04), Vector3(ow * 0.7 + 0.2, 1.5, 0.1))
			b.color(GLASS, 0.12)
			b.box(Vector3(0, 1.9, 0.07), Vector3(ow * 0.7, 1.3, 0.06))
			b.color(IRON, 0.5)
			var nbar := int(ow * 0.7 / (0.14 if fine else 0.35))
			for j in nbar + 1:
				b.box(Vector3(-ow * 0.35 + ow * 0.7 * j / nbar, 1.9, 0.14), Vector3(0.02, 1.3, 0.02))
			b.box(Vector3(0, 1.9, 0.14), Vector3(ow * 0.7, 0.03, 0.03))
			continue
		# vitrine: mureta, vidro em dois panos, montante, letreiro e toldo
		b.color(col.darkened(0.5), 0.6)
		b.box(Vector3(0, 0.3, 0.02), Vector3(ow, 0.6, 0.1))
		b.color(GLASS.lightened(0.08), 0.08)
		b.box(Vector3(0, 0.6 + (g - 1.65) * 0.5, 0.0), Vector3(ow, g - 1.65, 0.05))
		if fine:
			# o que se vê lá dentro: balcão, prateleira e luz
			b.color(LIT.darkened(0.25), 0.5)
			b.glow = 0.25
			b.box(Vector3(0, g - 1.25, -0.0), Vector3(ow * 0.92, 0.2, 0.07))
			b.glow = 0.0
			b.color(accent.lerp(Color.WHITE, 0.4), 0.7)
			for j in 3:
				b.box(Vector3(-ow * 0.3 + j * ow * 0.3, 0.95 + (j % 2) * 0.25, 0.04), Vector3(ow * 0.2, 0.5 + (j % 2) * 0.5, 0.02))
		b.color(IRON, 0.4)
		b.box(Vector3(0, 0.6 + (g - 1.65) * 0.5, 0.03), Vector3(0.06, g - 1.65, 0.06))
		for yy: float in [0.62, g - 1.07]:
			b.box(Vector3(0, yy, 0.03), Vector3(ow, 0.06, 0.06))
		# letreiro: caixa com faixa de cor (sem texto nem marca)
		b.color(accent, 0.6)
		b.box(Vector3(0, g - 0.66, 0.1), Vector3(ow, 0.62, 0.14))
		b.color(TRIM, 0.5)
		b.box(Vector3(0, g - 0.66, 0.18), Vector3(ow * 0.62, 0.18, 0.02))
		for e: float in [-1.0, 1.0]:
			b.box(Vector3(e * ow * 0.4, g - 0.66, 0.18), Vector3(ow * 0.08, 0.3, 0.02))
		if (k + tipo) % 2 == 0:
			awning(b, F * Transform3D(Basis.IDENTITY, Vector3(cx, 0, 0)), Vector3(0, g - 1.0, 0.08), ow + 0.2, accent, fine)
			b.at(F * Transform3D(Basis.IDENTITY, Vector3(cx, 0, 0)))
		elif fine:
			# luminárias de braço sobre o letreiro
			b.color(IRON, 0.5)
			for e: float in [-0.3, 0.3]:
				b.tube([Vector3(e * ow, g - 0.3, 0.12), Vector3(e * ow, g - 0.2, 0.45), Vector3(e * ow, g - 0.32, 0.5)], 0.015, 5)
				b.ball(Vector3(e * ow, g - 0.36, 0.5), 0.07, 6)
	b.at(F)


## Fachada inteira: térreo + andares com janelas, frisos, cantoneiras, cornija com dentículos e calha.
## face: 0 frente (tudo), 1 lateral (janelas simples, sem loja).
static func facade(b: Build, F: Transform3D, w: float, hh: float, g: float, fh: float, face: int, tipo: int, wk: int, col: Color, trim: Color, accent: Color, rng: RandomNumberGenerator, q: int) -> void:
	var fine := q >= 2 and face == 0
	if face == 0:
		ground_floor(b, F, w, g, tipo, col, accent, rng, q >= 1)
	else:
		b.at(F)
		b.color(col.darkened(0.42), 0.8)
		b.box(Vector3(0, 0.3, 0.05), Vector3(w + 0.12, 0.6, 0.12))
		b.color(TRIM.darkened(0.1), 0.7)
		b.box(Vector3(0, g - 0.12, 0.06), Vector3(w + 0.1, 0.24, 0.14))
	var fl := maxi(1, int((hh - g) / fh))
	var nwin := maxi(2, int(w / (2.7 if face == 0 else 3.6)))
	b.at(F)
	# cantoneiras de pedra (quoins) nos cantos
	b.color(trim.darkened(0.06), 0.75)
	if q >= 1:
		var nq := int((hh - g) / 0.7)
		for k in nq:
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (w * 0.5 - (0.22 if k % 2 == 0 else 0.14)), g + 0.35 + k * 0.7, 0.03), Vector3(0.5 if k % 2 == 0 else 0.34, 0.5, 0.08))
	# frisos entre andares
	for f in range(1, fl):
		b.box(Vector3(0, g + f * fh - 0.05, 0.04), Vector3(w, 0.12, 0.1))
	# cornija: friso, dentículos e beiral
	b.box(Vector3(0, hh - 0.55, 0.06), Vector3(w + 0.1, 0.16, 0.14))
	b.box(Vector3(0, hh - 0.08, 0.22), Vector3(w + 0.5, 0.16, 0.5))
	b.color(trim.darkened(0.14), 0.75)
	b.box(Vector3(0, hh - 0.22, 0.14), Vector3(w + 0.3, 0.12, 0.3))
	if q >= 1 and face == 0:
		var nd := int(w / 0.5)
		for k in nd:
			b.box(Vector3(-w * 0.5 + 0.25 + k * (w - 0.5) / maxf(1.0, nd - 1.0), hh - 0.38, 0.14), Vector3(0.2, 0.2, 0.2))
	for f in fl:
		var cy := g + f * fh + fh * 0.5 + 0.05
		for k in nwin:
			var cx := -w * 0.5 + w * (k + 0.5) / nwin
			var kind := wk
			if face != 0:
				kind = 0
			elif wk == 2 and (k + f) % 2 == 1:
				kind = 0
			elif wk == 3 and rng.randf() < 0.55:
				kind = 0
			var lit := rng.randf() < 0.1
			var ww := minf(1.25, w / nwin - 0.9) if kind != 1 else minf(1.0, w / nwin * 0.4)
			var wh := 1.55 if kind != 2 else 2.1
			window(b, F, Vector3(cx, cy - (0.0 if kind != 2 else 0.25), 0.0), ww, wh, kind, trim, accent, lit, fine)
	b.at(F)
	if face == 0 and q >= 1:
		# calha e condutor de água na ponta, com braçadeiras
		b.color(Color("#6a6e78"), 0.4)
		var px := w * 0.5 - 0.5
		b.tube([Vector3(px, hh - 0.3, 0.3), Vector3(px, hh - 0.6, 0.14), Vector3(px, 0.4, 0.14), Vector3(px, 0.15, 0.3)], 0.05, 6)
		for k in int(hh / 2.6):
			b.box(Vector3(px, 1.2 + k * 2.6, 0.12), Vector3(0.16, 0.05, 0.1))


## Prédio de rua: corpo, três fachadas, telhado e apetrechos. t: origem no chão, x para a rua. dw = frente, dd = fundo.
static func building(b: Build, t: Transform3D, dw: float, dd: float, hh: float, col: Color, rng: RandomNumberGenerator, q: int) -> void:
	var trim: Color = [TRIM, TRIM, col.lightened(0.35), col.darkened(0.3), Color("#d9d2c2")][rng.randi() % 5]
	var accent: Color = [Stage.CORAL, Stage.TEAL, Stage.GOLD, Color("#4a8a5a"), Color("#3a5a9a"), Color("#8a3a3a"), Color("#5a4a7a")][rng.randi() % 7]
	accent = Stage._mute(accent)
	var g := 3.9
	var fh := 3.1
	var fl := maxi(1, int(round((hh - g) / fh)))
	hh = g + fl * fh + 0.7
	var tipo := rng.randi() % 3
	var wk := rng.randi() % 4
	var roof := rng.randi() % 3 if fl <= 4 else 0
	b.at(t)
	# calçada própria com meio-fio, para o prédio não nascer do mato
	b.color(Color("#a8a59c"), 0.9)
	b.box(Vector3(0.6, 0.02, 0), Vector3(dd + 3.2, 0.2, dw + 2.4))
	b.color(col, 0.88)
	b.box(Vector3(0, hh * 0.5, 0), Vector3(dd, hh, dw))
	# frente (para a rua), laterais e fundo liso
	var Ff := t * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(dd * 0.5, 0, 0))
	facade(b, Ff, dw, hh, g, fh, 0, tipo, wk, col, trim, accent, rng, q)
	for e: float in [-1.0, 1.0]:
		var Fs := t * Transform3D(Basis(Vector3.UP, 0.0 if e > 0.0 else PI), Vector3(0, 0, e * dw * 0.5))
		facade(b, Fs, dd, hh, g, fh, 1, tipo, 0, col, trim, accent, rng, q)
	# fundo: janelas simples, porta de serviço e escada de incêndio
	plain_windows(b, t * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3.ZERO), dw, dd * 0.5, hh - 0.7, 1, rng)
	b.at(t)
	b.color(Color("#5a5e68"), 0.6)
	b.box(Vector3(-dd * 0.5 - 0.03, 1.1, dw * 0.25), Vector3(0.06, 2.2, 1.0))
	if q >= 1 and fl >= 3:
		b.color(IRON, 0.5)
		for f in range(1, fl):
			var yy := g + f * fh - 0.1
			b.box(Vector3(-dd * 0.5 - 0.6, yy, -dw * 0.2), Vector3(1.1, 0.05, 3.2))
			b.box(Vector3(-dd * 0.5 - 1.13, yy + 0.95, -dw * 0.2), Vector3(0.04, 0.04, 3.2))
			for k in 5:
				b.box(Vector3(-dd * 0.5 - 1.13, yy + 0.48, -dw * 0.2 - 1.6 + k * 0.8), Vector3(0.03, 0.95, 0.03))
			if f > 1:
				Arch.bar(b, Vector3(-dd * 0.5 - 0.6, yy - fh, -dw * 0.2 - 1.3), Vector3(-dd * 0.5 - 0.6, yy, -dw * 0.2 + 1.3), 0.03)
				Arch.bar(b, Vector3(-dd * 0.5 - 1.0, yy - fh, -dw * 0.2 - 1.3), Vector3(-dd * 0.5 - 1.0, yy, -dw * 0.2 + 1.3), 0.03)
	match roof:
		1, 2:
			# telhado de duas águas (cumeeira ao longo da rua) com beiral, telhas em fiadas, chaminé e água-furtada
			var rh := dd * (0.26 if roof == 1 else 0.34)
			var tile := TILE if roof == 1 else Color("#4f5560")
			b.color(tile, 0.85)
			b.prism(PackedVector2Array([Vector2(-dd * 0.5 - 0.45, hh), Vector2(dd * 0.5 + 0.45, hh), Vector2(0, hh + rh)]), -dw * 0.5 - 0.3, dw * 0.5 + 0.3)
			if q >= 1:
				b.color(tile.darkened(0.18), 0.85)
				var sl := Vector2(dd * 0.5 + 0.45, rh).length()
				var ang := atan2(rh, dd * 0.5 + 0.45)
				for e: float in [-1.0, 1.0]:
					for k in int(sl / 0.55):
						var u := (k + 0.5) / int(sl / 0.55)
						b.box(Vector3(e * (dd * 0.5 + 0.45) * (1.0 - u), hh + rh * u + 0.03, 0), Vector3(0.1, 0.05, dw + 0.62), Basis(Vector3.BACK, e * ang))
				b.color(tile.darkened(0.3), 0.8)
				b.tube([Vector3(0, hh + rh + 0.04, -dw * 0.5 - 0.3), Vector3(0, hh + rh + 0.04, dw * 0.5 + 0.3)], 0.11, 6)
			b.color(Color("#8a5446"), 0.9)
			b.box(Vector3(-dd * 0.2, hh + rh * 0.6 + 0.8, dw * 0.25), Vector3(0.7, 1.9, 0.9))
			b.color(Color("#5a3a30"), 0.9)
			b.box(Vector3(-dd * 0.2, hh + rh * 0.6 + 1.8, dw * 0.25), Vector3(0.9, 0.14, 1.1))
			if roof == 2 and dw > 10.0:
				for e: float in [-0.25, 0.25]:
					b.color(col, 0.88)
					b.box(Vector3(dd * 0.28, hh + 0.75, e * dw), Vector3(1.4, 1.5, 1.5))
					b.color(tile, 0.85)
					b.box(Vector3(dd * 0.28, hh + 1.56, e * dw), Vector3(1.7, 0.14, 1.8))
					b.color(GLASS, 0.12)
					b.box(Vector3(dd * 0.28 + 0.71, hh + 0.8, e * dw), Vector3(0.04, 1.0, 0.9))
		_:
			# laje: platibanda com capa, casa de máquinas com porta, caixa-d'água, aparelhos de ar, antenas e varal de cabos
			b.color(col.darkened(0.12), 0.88)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (dd * 0.5 - 0.1), hh + 0.45, 0), Vector3(0.2, 0.9, dw))
				b.box(Vector3(0, hh + 0.45, e * (dw * 0.5 - 0.1)), Vector3(dd, 0.9, 0.2))
			b.color(TRIM.darkened(0.12), 0.7)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(e * (dd * 0.5 - 0.1), hh + 0.93, 0), Vector3(0.32, 0.07, dw + 0.12))
				b.box(Vector3(0, hh + 0.93, e * (dw * 0.5 - 0.1)), Vector3(dd + 0.12, 0.07, 0.32))
			b.color(Color("#55585f"), 0.95)
			b.box(Vector3(0, hh + 0.03, 0), Vector3(dd - 0.4, 0.06, dw - 0.4))
			b.color(col.darkened(0.2), 0.85)
			b.box(Vector3(-dd * 0.18, hh + 1.3, -dw * 0.15), Vector3(dd * 0.3, 2.5, dw * 0.26))
			b.color(Color("#55585f"), 0.9)
			b.box(Vector3(-dd * 0.18, hh + 2.6, -dw * 0.15), Vector3(dd * 0.3 + 0.3, 0.1, dw * 0.26 + 0.3))
			b.color(Color("#3a4a5a"), 0.5)
			b.box(Vector3(-dd * 0.18 + dd * 0.15 + 0.02, hh + 1.05, -dw * 0.15), Vector3(0.04, 1.9, 0.8))
			b.color(Color("#7a8088"), 0.6)
			var tk := Vector3(dd * 0.18, hh + 1.9, dw * 0.22)
			b.lathe(tk, [[0.0, 0.0], [0.95, 0.0], [1.0, 0.1], [1.0, 1.7], [0.9, 1.85], [0.0, 2.1]], 12)
			b.color(IRON, 0.5)
			for e: Array in [[-0.65, -0.65], [0.65, -0.65], [-0.65, 0.65], [0.65, 0.65]]:
				Arch.bar(b, Vector3(tk.x + float(e[0]), hh, tk.z + float(e[1])), Vector3(tk.x + float(e[0]), hh + 1.95, tk.z + float(e[1])), 0.04)
			Arch.bar(b, tk + Vector3(-0.65, -1.2, -0.65), tk + Vector3(0.65, -0.2, -0.65), 0.025)
			Arch.bar(b, tk + Vector3(-0.65, -1.2, 0.65), tk + Vector3(0.65, -0.2, 0.65), 0.025)
			for k in 2 + rng.randi() % 3:
				var ap := Vector3(dd * rng.randf_range(-0.35, 0.35), hh + 0.4, dw * rng.randf_range(-0.38, -0.05) if k % 2 == 0 else dw * rng.randf_range(0.3, 0.4))
				b.color(Color("#c8cace"), 0.5)
				b.box(ap, Vector3(1.0, 0.7, 0.8))
				b.color(Color("#55585f"), 0.6)
				b.cyl(ap + Vector3(0, 0.35, 0), ap + Vector3(0, 0.4, 0), 0.3, 8)
			# antena de TV e parabólica
			b.color(Color("#9aa0a8"), 0.4)
			var an := Vector3(dd * 0.3, hh + 0.9, -dw * 0.35)
			Arch.bar(b, an, an + Vector3.UP * 2.6, 0.02)
			for k in 4:
				Arch.bar(b, an + Vector3(0, 1.4 + k * 0.3, -0.35 + k * 0.05), an + Vector3(0, 1.4 + k * 0.3, 0.35 - k * 0.05), 0.012)
			if q >= 1:
				b.color(Color("#d4d6da"), 0.4)
				b.at(t * Transform3D(Basis(Vector3.BACK, -0.7), Vector3(dd * 0.5 - 0.5, hh + 1.3, dw * 0.38)))
				b.lathe(Vector3.ZERO, [[0.0, 0.0], [0.3, 0.05], [0.48, 0.16]], 10)
				b.at(t)
				Arch.bar(b, Vector3(dd * 0.5 - 0.5, hh + 0.9, dw * 0.38), Vector3(dd * 0.5 - 0.5, hh + 1.3, dw * 0.38), 0.02)
	b.at(Transform3D.IDENTITY)


## Prédio de segunda fila (só se vê por cima e pelos vãos): corpo, janelas em faixa na frente e telhado simples.
static func back_building(b: Build, t: Transform3D, dw: float, dd: float, hh: float, col: Color, rng: RandomNumberGenerator) -> void:
	b.at(t)
	b.color(col, 0.88)
	b.box(Vector3(0, hh * 0.5, 0), Vector3(dd, hh, dw))
	b.color(TRIM.darkened(0.12), 0.75)
	b.box(Vector3(0, hh + 0.35, 0), Vector3(dd + 0.4, 0.7, dw + 0.4))
	b.color(Color("#55585f"), 0.9)
	b.box(Vector3(0, hh + 0.72, 0), Vector3(dd - 0.5, 0.05, dw - 0.5))
	b.color(col.darkened(0.2), 0.85)
	b.box(Vector3(dd * rng.randf_range(-0.2, 0.2), hh + 1.6, dw * rng.randf_range(-0.2, 0.2)), Vector3(dd * 0.3, 2.2, dw * 0.3))
	for face in 4:
		plain_windows(b, t * Transform3D(Basis(Vector3.UP, PI * 0.5 * (face + 1)), Vector3.ZERO), dw if face % 2 == 0 else dd, (dd if face % 2 == 0 else dw) * 0.5, hh, 1, rng)
	b.at(Transform3D.IDENTITY)


## Janelas simples (moldura e vidro) e frisos numa face que se vê de longe: F com z para fora, a `off` do centro.
static func plain_windows(b: Build, F: Transform3D, w: float, off: float, hh: float, f0: int, rng: RandomNumberGenerator) -> void:
	b.at(F)
	var fl := int(hh / 3.1)
	var nw := maxi(2, int(w / 2.8))
	for f in range(f0, fl):
		for k in nw:
			var x := -w * 0.5 + w * (k + 0.5) / nw
			b.color(TRIM, 0.6)
			b.box(Vector3(x, f * 3.1 + 1.6, off + 0.02), Vector3(1.45, 1.75, 0.08))
			b.color(LIT if rng.randf() < 0.1 else GLASS, 0.15)
			b.box(Vector3(x, f * 3.1 + 1.6, off + 0.05), Vector3(1.2, 1.5, 0.06))
		b.color(TRIM.darkened(0.1), 0.75)
		b.box(Vector3(0, f * 3.1 + 0.05, off + 0.03), Vector3(w, 0.12, 0.1))


## Mobília de calçada. t: origem na calçada, x para longe da rua, z ao longo dela. kind escolhe a peça.
static func furniture(b: Build, t: Transform3D, kind: int, accent: Color) -> void:
	b.at(t)
	match kind:
		0:
			# banco de ripas com pés de ferro fundido e braços
			b.color(Color("#7a5a3c"), 0.7)
			for k in 4:
				b.box(Vector3(-0.2 + k * 0.13, 0.46, 0), Vector3(0.1, 0.04, 1.7))
			for k in 3:
				b.box(Vector3(0.3, 0.6 + k * 0.14, 0), Vector3(0.04, 0.1, 1.7), Basis(Vector3.BACK, 0.2))
			b.color(IRON, 0.5)
			for e: float in [-0.75, 0.75]:
				b.box(Vector3(0.0, 0.23, e), Vector3(0.5, 0.05, 0.06))
				b.box(Vector3(-0.2, 0.22, e), Vector3(0.05, 0.44, 0.06))
				b.box(Vector3(0.24, 0.45, e), Vector3(0.05, 0.9, 0.06), Basis(Vector3.BACK, 0.2))
				b.box(Vector3(0.0, 0.66, e), Vector3(0.46, 0.04, 0.05))
		1:
			# lixeira em poste, com tampa e aro
			b.color(IRON, 0.5)
			b.cyl(Vector3.ZERO, Vector3(0, 1.0, 0), 0.03, 6)
			b.color(accent.darkened(0.2), 0.6)
			b.lathe(Vector3(0.22, 0.45, 0), [[0.0, 0.0], [0.16, 0.0], [0.2, 0.5], [0.21, 0.52], [0.0, 0.52]], 10)
			b.color(IRON, 0.5)
			b.lathe(Vector3(0.22, 0.99, 0), [[0.22, 0.0], [0.2, 0.08], [0.0, 0.12]], 10)
		2:
			# hidrante
			b.color(Color("#c8342c"), 0.5)
			b.lathe(Vector3.ZERO, [[0.0, 0.0], [0.16, 0.0], [0.16, 0.06], [0.1, 0.1], [0.1, 0.55], [0.13, 0.58], [0.13, 0.64], [0.09, 0.7], [0.0, 0.78]], 10)
			b.cyl(Vector3(-0.2, 0.42, 0), Vector3(0.2, 0.42, 0), 0.05, 8)
			b.cyl(Vector3(0, 0.42, 0), Vector3(0, 0.42, -0.2), 0.06, 8)
		3:
			# semáforo de pedestre e de carro num poste, com botoeira
			b.color(IRON, 0.5)
			b.tube([Vector3.ZERO, Vector3(0, 0.8, 0), Vector3(0, 3.4, 0)], [0.09, 0.06, 0.05], 7)
			b.box(Vector3(0, 2.9, 0), Vector3(0.3, 0.95, 0.28))
			for k in 3:
				b.color([Color("#e23a2e"), Color("#f0b832"), Color("#3ac46a")][k], 0.3)
				b.glow = 1.2 if k == 2 else 0.1
				b.cyl(Vector3(-0.15, 3.2 - k * 0.3, 0), Vector3(-0.17, 3.2 - k * 0.3, 0), 0.1, 10)
				b.glow = 0.0
				b.color(IRON, 0.5)
				b.box(Vector3(-0.22, 3.31 - k * 0.3, 0), Vector3(0.14, 0.02, 0.24))
			b.box(Vector3(0, 2.0, -0.2), Vector3(0.22, 0.5, 0.2))
			b.color(Color("#e23a2e"), 0.3)
			b.glow = 1.0
			b.box(Vector3(0, 2.12, -0.31), Vector3(0.15, 0.18, 0.02))
			b.glow = 0.0
			b.color(Color("#e8c23a"), 0.5)
			b.box(Vector3(0, 1.1, -0.09), Vector3(0.12, 0.18, 0.1))
		4:
			# abrigo de ônibus: montantes, cobertura curva, fundo de vidro com faixa, banco e totem
			b.color(Color("#9aa0a8"), 0.4)
			for e: float in [-1.6, 1.6]:
				b.tube([Vector3(0.5, 0, e), Vector3(0.5, 2.3, e), Vector3(0.2, 2.55, e), Vector3(-0.9, 2.5, e)], 0.04, 6)
			b.color(accent.darkened(0.15), 0.5)
			b.box(Vector3(-0.2, 2.56, 0), Vector3(1.5, 0.06, 3.5), Basis(Vector3.BACK, -0.06))
			b.color(Color(0.55, 0.68, 0.78), 0.1)
			b.box(Vector3(0.5, 1.3, 0), Vector3(0.03, 1.8, 3.1))
			b.color(accent, 0.5)
			b.box(Vector3(0.48, 1.3, 0), Vector3(0.02, 0.12, 3.1))
			b.color(Color("#7a5a3c"), 0.7)
			b.box(Vector3(0.25, 0.5, 0), Vector3(0.36, 0.05, 2.4))
			b.color(IRON, 0.5)
			for e: float in [-1.0, 1.0]:
				b.box(Vector3(0.25, 0.25, e), Vector3(0.3, 0.5, 0.05))
			b.color(Color("#2a3150"), 0.5)
			b.box(Vector3(0.3, 1.2, 2.1), Vector3(0.14, 2.4, 0.7))
			b.color(Color(0.86, 0.9, 0.94), 0.3)
			b.glow = 0.5
			b.box(Vector3(0.22, 1.4, 2.1), Vector3(0.02, 1.5, 0.56))
			b.glow = 0.0
		5:
			# floreira de concreto com arbusto podado
			b.color(Color("#b0aca2"), 0.9)
			b.box(Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 1.6))
			b.color(Color("#5a4636"), 0.95)
			b.box(Vector3(0, 0.6, 0), Vector3(0.74, 0.04, 1.44))
			b.color(Color("#3f7a3a"), 0.95)
			for k in 3:
				b.ball(Vector3(0, 0.9, (k - 1) * 0.45), 0.42, 8, Vector3(0.9, 0.85, 1.0))
		6:
			# bicicletário: três arcos e uma bicicleta encostada
			b.color(Color("#9aa0a8"), 0.35)
			for k in 3:
				b.tube([Vector3(0, 0, k * 0.7 - 0.9), Vector3(0, 0.75, k * 0.7 - 0.9), Vector3(0.12, 0.88, k * 0.7 - 0.9), Vector3(0.6, 0.88, k * 0.7 - 0.9), Vector3(0.72, 0.75, k * 0.7 - 0.9), Vector3(0.72, 0, k * 0.7 - 0.9)], 0.025, 6)
			b.color(accent, 0.4)
			b.ring(Vector3(-0.15, 0.34, -0.75), 0.32, 0.018, Vector3(0, 0, 1), 14, 4)
			b.ring(Vector3(0.85, 0.34, -0.75), 0.32, 0.018, Vector3(0, 0, 1), 14, 4)
			b.tube([Vector3(-0.15, 0.34, -0.75), Vector3(0.2, 0.34, -0.75), Vector3(0.62, 0.8, -0.75), Vector3(0.85, 0.34, -0.75)], 0.018, 5)
			b.tube([Vector3(0.2, 0.34, -0.75), Vector3(0.08, 0.86, -0.75), Vector3(0.62, 0.8, -0.75), Vector3(0.7, 0.98, -0.75)], 0.018, 5)
			b.color(IRON, 0.6)
			b.box(Vector3(0.06, 0.9, -0.75), Vector3(0.22, 0.04, 0.1))
		7:
			# banca de jornal: caixa, toldo, balcão com pilhas e porta de enrolar aberta
			b.color(accent.darkened(0.3), 0.6)
			b.box(Vector3(0.3, 1.2, 0), Vector3(1.5, 2.4, 2.4))
			b.color(Color("#1c2430"), 0.5)
			b.box(Vector3(-0.46, 1.5, 0), Vector3(0.04, 1.4, 2.0))
			b.color(Color("#d8d4c8"), 0.8)
			b.box(Vector3(-0.6, 0.85, 0), Vector3(0.4, 0.06, 2.2))
			for k in 5:
				b.color([Color("#e8e4d8"), accent, Color("#c8d8e8"), Color("#f0d890"), Color("#e8b8b0")][k], 0.8)
				b.box(Vector3(-0.6, 0.93, -0.85 + k * 0.42), Vector3(0.3, 0.1, 0.32))
			b.color(accent, 0.7)
			b.box(Vector3(-0.3, 2.5, 0), Vector3(2.4, 0.08, 2.7), Basis(Vector3.BACK, -0.1))
			b.color(TRIM, 0.7)
			b.box(Vector3(-1.44, 2.5, 0), Vector3(0.04, 0.3, 2.7))
	b.at(Transform3D.IDENTITY)


## Galhardete dos jogos no poste: haste, dois panos com faixa e ponteira. p = pé do poste; d = direção da rua.
static func pole_banner(b: Build, p: Vector3, d: Vector3, col: Color) -> void:
	var s := Vector3(-d.z, 0, d.x)
	b.color(Color(0.52, 0.55, 0.60), 0.45)
	for yy: float in [4.4, 6.5]:
		Arch.bar(b, p + Vector3.UP * yy - d * 0.75, p + Vector3.UP * yy + d * 0.75, 0.02)
	for e: float in [-1.0, 1.0]:
		var c := p + Vector3.UP * 5.45 + d * e * 0.42
		var bs := Basis(s, Vector3.UP, d)
		b.color(col, 0.85)
		b.box(c, Vector3(0.02, 2.0, 0.6), bs)
		b.color(Stage.GOLD if e > 0 else TRIM, 0.8)
		b.box(c + Vector3.UP * 0.6, Vector3(0.03, 0.22, 0.6), bs)
		b.color(Stage.NAVY, 0.8)
		b.box(c - Vector3.UP * 0.65, Vector3(0.03, 0.5, 0.6), bs)


## Faixa de pedestres atravessando a rua em A (frente +z), meia largura W.
static func crosswalk(b: Build, A: Transform3D, W: float) -> void:
	b.at(A)
	b.color(Color("#f0f0ec"), 0.8)
	var n := int((W * 2.0 - 0.6) / 0.9)
	for k in n:
		var x := -W + 0.5 + k * (W * 2.0 - 1.0) / maxf(1.0, n - 1.0)
		b.quad(Vector3(x - 0.22, 0.025, -1.5), Vector3(x + 0.22, 0.025, -1.5), Vector3(x + 0.22, 0.025, 1.5), Vector3(x - 0.22, 0.025, 1.5))
	for z: float in [-2.2, 2.2]:
		b.quad(Vector3(-W + 0.4, 0.025, z - 0.15), Vector3(W - 0.4, 0.025, z - 0.15), Vector3(W - 0.4, 0.025, z + 0.15), Vector3(-W + 0.4, 0.025, z + 0.15))
	b.at(Transform3D.IDENTITY)


## Grade de contenção entre p0 e p1: quadro de tubo com pés, barras verticais e, na reta final (cloth), lona
## de cor com faixa clara presa no quadro.
static func barrier(b: Build, p0: Vector3, p1: Vector3, col: Color, cloth: bool, fine: bool) -> void:
	var d := p1 - p0
	var L := d.length()
	if L < 0.2:
		return
	d /= L
	var s := Vector3(-d.z, 0, d.x)
	var a := p0 + d * 0.06
	var c := p1 - d * 0.06
	var up := Vector3.UP
	b.color(Color(0.74, 0.76, 0.80), 0.35)
	Arch.bar(b, a + up * 1.08, c + up * 1.08, 0.022)
	Arch.bar(b, a + up * 0.16, c + up * 0.16, 0.022)
	for q: Vector3 in [a, c]:
		Arch.bar(b, q, q + up * 1.08, 0.022)
		# pé chato atravessado
		b.box(q + up * 0.015, Vector3(0.07, 0.03, 0.6), Basis(d, up, s))
	if cloth:
		var m := (a + c) * 0.5
		var bs := Basis(d, up, s)
		b.color(col, 0.85)
		b.box(m + up * 0.56, Vector3(L - 0.2, 0.74, 0.015), bs)
		b.color(TRIM, 0.85)
		b.box(m + up * 0.97, Vector3(L - 0.2, 0.1, 0.018), bs)
		# ilhoses e amarras nos cantos
		b.color(Color(0.9, 0.9, 0.86), 0.6)
		for e: float in [-1.0, 1.0]:
			Arch.bar(b, m + d * e * (L * 0.5 - 0.1) + up * 1.0, m + d * e * (L * 0.5 - 0.06) + up * 1.08, 0.008)
			Arch.bar(b, m + d * e * (L * 0.5 - 0.1) + up * 0.2, m + d * e * (L * 0.5 - 0.06) + up * 0.16, 0.008)
	else:
		var nb := maxi(3, int(L / (0.14 if fine else 0.3)))
		for k in range(1, nb):
			var q := a.lerp(c, k / float(nb))
			Arch.bar(b, q + up * 0.16, q + up * 1.08, 0.009)
