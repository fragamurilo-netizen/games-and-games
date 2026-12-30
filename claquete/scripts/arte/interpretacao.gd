class_name Interpretacao
extends RefCounted
## O boneco mantém a unidade do desenho de Corpo. A pose é função do tempo da tomada.
## Cabeça, tronco, braços e antebraços são desenhos separados, articulados em juntas locais.
## Não há interpolação dos pixels do rosto nem leitura da partida durante a exibição.

const ROSTOS := ["", "fala", "pisca", "escuta", "olhar", "vogal"]
const PARTES := ["costas", "tronco", "braco_e", "braco_d", "pulso_e", "pulso_d", "coxa", "canela_e", "canela_d"]
const CAIXAS := {
	"rosto": Rect2(-1.68, -1.66, 3.36, 4.04), "costas": Rect2(-2.5, -1.7, 5, 6.7),
	"tronco": Rect2(-2.9, 0.28, 5.8, 16.0), "braco": Rect2(-0.92, -0.6, 1.84, 4.3),
	"pulso": Rect2(-1.28, -0.55, 2.56, 4.95), "coxa": Rect2(-1.02, -0.76, 2.04, 5.5),
	"canela": Rect2(-1.08, -0.68, 2.16, 5.7)
}


static func membro(c: Corpo, parte: String, l: float) -> void:
	if c.r.fino:
		_membro_fino(c, parte, l)
		return
	var s := c.s
	var roupa: bool = c.ro.t not in ["gala", "vestido", "regata"]
	var longa: bool = roupa and c.ro.t not in ["camiseta", "polo", "esporte", "sari"]
	var tecido := c.c1 if c.ro.t != "colete" else c.c3
	var pele: Color = c.r.pele
	var br := lerpf(0.375, 0.283, c.fem) * (1 + 0.28 * c.gord + 0.27 * c.mus)
	var a := br * (1.25 if roupa else 1.0)
	var b := br * (0.99 if longa else 0.78)
	var mao := lerpf(0.183, 0.151, c.fem)
	if parte == "braco":
		var h := c.tot * 0.168
		_segmento(s, h, a, a, b, tecido if longa else pele, c.luz, longa)
		if roupa and not longa: _segmento(s, h * 0.55, a, a * 1.07, a, tecido, c.luz, true)
	elif parte == "pulso":
		var h := c.tot * 0.148
		c._mao(Vector2(0, h - 0.04), Vector2.DOWN, l, c.pose.get("punho", false))
		_segmento(s, h, b, b * 1.035, mao + (0.11 if longa else 0.0), tecido if longa else pele, c.luz, longa)
		if longa:
			s.traco(Svg.reta([Vector2(-mao - 0.09, h - 0.05), Vector2(mao + 0.09, h - 0.05)], false), tecido.lightened(0.16), 0.07)
	elif parte == "coxa":
		var g := 1.0 + c.gord * 0.16
		_segmento(s, c.alt * 0.285, 0.62 * g, 0.65 * g, 0.46 * g, c.c2, c.luz, true)
	else:
		var h := c.tot - 1 - c.y(0.415) - c.alt * 0.285
		var g := 1.0 + c.gord * 0.16
		s.pinta(Svg.oval(Vector2(l * 0.15, h - 0.14), 0.51, 0.2), Color("151419"))
		_segmento(s, h - 0.27, 0.46 * g, 0.48 * g, 0.37 * g, c.c2, c.luz, true)


## Os mesmos volumes, dobras, mãos e calçados do corpo inteiro, um gomo por vez.
static func _membro_fino(c: Corpo, parte: String, l: float) -> void:
	var s := c.s
	var ro := c.ro
	c._postura()
	c._liga()
	c.vista = c.vista.grow(2.0)
	var m := s.molde
	var nua: bool = ro.t in ["gala", "vestido", "regata"]
	var curta: bool = ro.t in ["camiseta", "polo", "esporte", "sari"]
	var longa := not nua and not curta
	var tecido := c.c1 if ro.t != "colete" else c.c3
	var br := c.braco
	var an: float = lerpf(0.31, 0.235, c.fem) * (1.0 - 0.14 * float(c.p.idoso)) * (1.0 + 0.2 * c.gord + 0.2 * c.mus)
	var pu := lerpf(0.2, 0.158, c.fem) * (1.0 + 0.1 * c.gord)
	var folga := 0.0 if ro.t == "heroi" else 0.09
	match parte:
		"braco":
			var h := c.tot * 0.168
			var f := folga if longa else 0.0
			_gomo(c, h, [[0.0, br * 0.96 + f, br * 0.92 + f], [0.32, br * 1.06 + f, br * 0.97 + f], [0.62, br * 0.95 + f, br * 0.99 + f], [1.0, an + f, an * 0.96 + f]], l, tecido if longa else c.r.pele, longa, 0.12, false, true)
			if curta: _gomo(c, h * 0.62, [[0.0, br + 0.08, br * 0.95 + 0.08], [0.5, br * 1.06 + 0.12, br + 0.12], [1.0, br * 1.02 + 0.17, br + 0.16]], l, tecido, true, 0.14, false, false)
		"pulso":
			var h := c.tot * 0.148
			m.material = Molde.PELE
			Membros.mao(c, Vector2(0, h - 0.05), Vector2.DOWN, l, "punho" if c.pose.get("punho", false) else "solta", 0.2)
			var f := folga if longa else 0.0
			_gomo(c, h, [[0.0, an + f, an * 0.96 + f], [0.26, an * 1.06 + f, an * 0.98 + f], [0.6, an * 0.84 + f, an * 0.8 + f], [1.0, pu + f * 0.7, pu + f * 0.7]], l, tecido if longa else c.r.pele, longa, 0.14, true, false)
			if longa and folga > 0.0: Membros._punho(c, Vector2(0, h), Vector2.DOWN, l, pu + folga * 0.7, 0.13, tecido, false)
		"coxa":
			var g := 1.0 + 0.24 * c.gord + 0.14 * c.mus
			_gomo(c, c.alt * 0.285, [[0.0, 0.62 * g, 0.62 * g], [0.3, 0.63 * g, 0.62 * g], [1.0, 0.47 * g, 0.47 * g]], l, c.c2, true, 0.1, true, true)
		"canela":
			var h := c.tot - 1 - c.y(0.415) - c.alt * 0.285
			var g := 1.0 + 0.24 * c.gord + 0.14 * c.mus
			Membros.calcado(c, ro.get("pe", "bota" if ro.t in ["farda", "tatico", "heroi", "armadura", "espacial"] else ("tenis" if ro.t in ["camiseta", "moletom", "esporte"] else "mocassim")), Vector2(0, h - 0.34), l, false)
			_gomo(c, h - 0.2, [[0.0, 0.46 * g, 0.46 * g], [0.3, 0.46 * g, 0.45 * g], [1.0, 0.39 * g, 0.39 * g]], l, c.c2, true, 0.1, true, false)
	c._reserva(0)
	c._ilumina()


## Gomo com as duas pontas redondas para girar na junta. tab: [t, meia largura de fora, de dentro].
static func _gomo(c: Corpo, h: float, tab: Array, l: float, cor: Color, pano: bool, z: float, segue_cima: bool, segue_baixo: bool) -> void:
	var s := c.s
	var m := s.molde
	var fora := PackedVector2Array()
	var dentro := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		var w: Array = Membros._interp(t, tab)
		var on: float = 0.013 * sin(t * 15.0 + float(c.p.semente % 7)) if pano else 0.0
		fora.append(Vector2(l * (float(w[0]) + on), h * t))
		dentro.append(Vector2(-l * (float(w[1]) - on), h * t))
	var a: float = tab[0][1]
	var b: float = tab[-1][1]
	var pts := PackedVector2Array([Vector2(l * a * 0.72, -a * 0.7) if segue_cima else Vector2(l * a * 0.74, -a * 0.44)])
	pts.append_array(fora)
	pts.append(Vector2(0, h + b * (0.5 if not pano else 0.3)))
	dentro.reverse()
	pts.append_array(dentro)
	if segue_cima:
		pts.append(Vector2(-l * a * 0.72, -a * 0.7))
		pts.append(Vector2(0, -a * 0.94))
	else:      # o ombro cai para fora; por dentro a manga some sob o peito
		pts[-1] = Vector2(-l * a * 0.72, h * 0.03)
		pts.append(Vector2(-l * a * 0.5, -a * 0.36))
		pts.append(Vector2(l * a * 0.1, -a * 0.68))
	var d := Svg.curva(pts, true, 0.15)
	# Na junta o volume continua reto além do corte: os dois gomos têm a mesma luz e a emenda some.
	var longo := PackedVector2Array()
	for v in pts:
		if v.y < 0.0 and segue_cima: v = Vector2(signf(v.x) * a if absf(v.x) > 0.01 else 0.0, v.y - 1.6)
		elif v.y > h * 1.001 and segue_baixo: v = Vector2(0, v.y + 1.6)
		elif is_equal_approx(v.y, h) and segue_baixo: v.y += 1.6
		longo.append(v)
	var dl := Svg.reta(longo) if segue_cima or segue_baixo else d
	_lisa(c, d, dl, cor, c.material_do_pano() if pano else Molde.PELE, 0.95, z, z + 0.02, h)
	if segue_cima: m.limites = m.limites.expand(Vector2(0, -a - 1.0))
	if segue_baixo: m.limites = m.limites.expand(Vector2(0, h + b + 1.0))
	if not pano: return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(c.p.semente), l, h])
	for i in 4:
		var y := h * (0.6 + 0.09 * i + rng.randf() * 0.04) if i < 3 else h * 0.16
		var lado := l if i % 2 == 0 else -l
		m.prega(PackedVector2Array([Vector2(lado * b * 1.02, y), Vector2(lado * b * 0.35, y + b * (0.28 + 0.2 * rng.randf())), Vector2(-lado * b * 0.4, y + b * 0.34)]), 0.075, 0.13 - 0.02 * i, 1.0)


static func _segmento(s: Svg, h: float, a: float, b: float, fim: float, cor: Color, lado: float, tecido: bool) -> void:
	var forma := Svg.curva(PackedVector2Array([Vector2(-a, 0), Vector2(-0.76 * a, -a * 0.7), Vector2(0, -a * 0.92),
		Vector2(0.76 * a, -a * 0.7), Vector2(a, 0), Vector2(b, h * 0.31), Vector2(fim, h * 0.78),
		Vector2(fim, h), Vector2(0, h + fim * 0.45), Vector2(-fim, h), Vector2(-fim, h * 0.8), Vector2(-b, h * 0.28)]), true)
	var ponta := Vector2(lado * b, 0)
	s.forma(forma, s.linear(ponta, -ponta, [[0.0, cor.lightened(0.17)], [0.18, cor], [0.73, cor.darkened(0.19)], [1.0, cor.darkened(0.53)]]))
	if tecido:
		for i in 3:
			var z := h * 0.82 - 0.13 * i
			s.traco(Svg.curva(PackedVector2Array([Vector2(-fim * 0.8, z), Vector2(0, z + 0.04), Vector2(fim * 0.9, z - 0.06)])), Color(cor.darkened(0.6), 0.42), 0.036)


static func _folha(s: Svg, area: Rect2, escala: float, d: Dictionary, cores: Array, luz: String, lado: float, rosto: bool) -> Dictionary:
	if s.corpo.is_empty(): return {}
	if d.pb: s.troca(func(x: Color) -> Color: return Luz._cinza(x))
	else: s.troca(func(x: Color) -> Color: return x.lerp(x * cores[2], 0.28).lerp(cores[1], 0.045))
	var dim := Vector2i((area.size * escala).ceil())
	var im := s.imagem(dim.x, dim.y, area, false)
	im.convert(Image.FORMAT_RGBA8)
	if rosto: Luz.banha(im, luz, cores, -area.position * escala, escala, lado, d.pb, 0.68)
	var box := im.get_used_rect()
	if box.has_area(): return {"img": im.get_region(box), "rect": Rect2(area.position + Vector2(box.position) / escala, Vector2(box.size) / escala)}
	return {}


## Peça cujo volume (longo) continua além do corte (d), para emendar com a vizinha sem borda.
static func _lisa(c: Corpo, d: String, longo: String, cor: Color, material: Color, alto: float, za := 0.08, zb := 0.08, h := 1.0) -> void:
	var m := c.s.molde
	m.material = material
	m.parte(longo, alto, za, Vector2.ZERO, zb, Vector2(0, h))
	if material.r < 0.5: m.c().alt.forma(longo, "#ffffff", m.espessura)
	m.c().mat.pinta(longo, material)
	m._contorna(d)
	m.mudo += 1
	c.s.forma(d, Svg.hexa(Membros.tinta(cor) if material.r < 0.5 else cor))
	m.mudo -= 1


static func _peca(c: Corpo, tipo: String, l: float, geral: bool, pernas: bool) -> void:
	match tipo:
		"costas": c._tras()
		"rosto": c._cabeca()
		"tronco":
			if not c.r.fino:
				if geral and not pernas: c._pernas()
				c._pescoco()
				c._tronco()
				return
			c._postura()
			c.quadril_x = 0.0
			c.ombro_cai = 0.0
			c._liga()
			if geral and not pernas: Membros.pernas(c)
			elif geral:      # a bacia da calça, atrás da barra do casaco
				var q := c.qu + 0.02
				var bacia := func(desce: float) -> String:
					return Svg.curva(PackedVector2Array([Vector2(-c.ci - 0.06, c.y(0.29)), Vector2(-q, c.y(0.375)), Vector2(-q, c.y(0.44) + desce), Vector2(-0.3, c.y(0.475) + desce), Vector2(0, c.y(0.462) + desce), Vector2(0.3, c.y(0.475) + desce), Vector2(q, c.y(0.44) + desce), Vector2(q, c.y(0.375)), Vector2(c.ci + 0.06, c.y(0.29))]), true, 0.1)
				_lisa(c, bacia.call(0.0), bacia.call(1.8), c.c2, c.material_da_calca(), 0.72)
				c.s.molde.limites = c.s.molde.limites.expand(Vector2(0, c.y(0.475) + 1.6))
			c._meio(false)
			c._reserva(0)
			c._ilumina()
		_: membro(c, tipo, l)


static func _prova(s: Svg, f: Dictionary, roupa: String) -> Corpo:
	return Corpo.new(s, f, {"roupa": roupa, "fino": true, "pose": "parado", "expr": "charme"})


## Gera as peças do personagem no worker, sem nós ou texturas da GPU.
static func montar(d: Dictionary, q: Array, i: int, w: int, cores: Array, luz: String, lado: float) -> Dictionary:
	var esc := clampf(float(q[3]) * w * 0.54, 24, 380 if d.plano == "olhos" else 228)
	var dir := lado if d.plano != "dois" else signf(1.0 - q[1])
	var dados := d.duplicate()
	dados.articula = true
	var r := {"papel": q[7], "sombra": false, "ritmo": float(q[0].f.semente % 17) / 17.0, "tipo": d.tipo,
		"eixo": signf(q[4]) if q[4] != 0 else 1.0, "pos": Vector2(q[1], q[2]) - Quadro.CAIXA.position, "k": q[3],
		"objeto": d.get("portador", false) and q[7] == int(d.get("portador_id", d.foco)), "mao": d.get("mao", 1),
		"estilo": d.get("intencao", ""), "inicio": d.get("semente", 0), "partes": {}}
	var geral: bool = d.plano == "geral"
	var pecas: Dictionary = r.partes
	for maneira in (["", "pisca", "escuta"] if geral else ROSTOS):
		var s := Svg.new()
		var corpo: Corpo = Quadro._figura(s, dados, q, i, maneira, w, luz, dir)
		corpo._cabeca()
		var parte := _folha(s, CAIXAS.rosto, esc, d, cores, luz, dir, true)
		if parte: r[maneira] = parte
		if maneira != "": continue
		r.ombro = corpo.so - lerpf(0.36, 0.27, corpo.fem)
		r.altura = corpo.tot
		r.quadril = corpo.y(0.415)
		r.coxa_x = corpo.qu - 0.63 * (1 + corpo.gord * 0.2)
		r.pernas = geral and corpo.ro.perna in ["calca", "justa"]
		for nome in PARTES:
			var tipo := str(nome).get_slice("_", 0)
			if tipo in ["coxa", "canela"] and not r.pernas: continue
			var folha := Svg.new()
			var boneco: Corpo = Quadro._figura(folha, dados, q, i, "", w, luz, dir)
			var area: Rect2 = CAIXAS[tipo]
			if tipo == "tronco" and not geral: area.size.y = 7.0
			boneco.vista = area
			boneco.malha_corpo = clampf(minf(esc, 104.0) * 0.5, 9.0, 26.0)
			_peca(boneco, tipo, -1.0 if nome.ends_with("_e") else 1.0, geral, r.pernas)
			var folha_pronta := _folha(folha, area, minf(esc, 104.0), d, cores, luz, dir, false)
			if folha_pronta: pecas[nome] = folha_pronta
	return r


## O jogador pode parar ou recuar o projetor sem modificar os gestos.
static func pose(a: Dictionary, c: Dictionary, tempo: float, reduzir: bool) -> Dictionary:
	var locutor: bool = int(a.papel) == int(c.get("locutor", c.foco))
	var s := tempo + float(c.get("origem", 0))
	var fase := float(a.ritmo) * TAU
	var intensidade: float = {"contida": 0.62, "aberta": 1.25, "hesita": 0.85}.get(a.estilo, 1.0)
	var inicio := float(c.dur) * 0.47 if c.get("resposta", "") != "" and c.get("legenda", "") != "" else 0.22
	var texto := str(c.get("resposta", c.get("legenda", "")))
	var falar := locutor and (not c.has("legenda") or texto != "") and tempo >= inicio and tempo <= minf(c.dur - 0.22, inicio + maxf(1.75, texto.length() / 13.0))
	var reage := smoothstep(0.15, 0.82, tempo) * (1.0 - smoothstep(1.0, 2.9, tempo))
	var batida := maxf(0, sin(s * 2.85 + fase)) * (1.0 if falar else 0.26)
	var susto := 0.0
	var passos := 0.0
	var avanca := 0.0
	var oscilacao := sin(s * 1.86 + fase)
	var gesto := (batida * 0.91 + reage * (0.34 if locutor else 0.56)) * intensidade
	var inclina := 0.026 * oscilacao + 0.044 * batida
	var cabeca := 0.036 * sin(2.7 * s + fase) + 0.07 * reage + 0.035 * sin(s * 6.7) * batida
	var levanta := 0.0
	match a.tipo:
		"tensao", "emocao", "revelacao", "susto":
			var x := tempo - minf(1.0, float(c.dur) * 0.32)
			susto = smoothstep(0.0, 0.18, x) * (1.0 - smoothstep(0.2, 1.7, x)) * (1 if a.tipo in ["susto", "revelacao"] else 0.4)
			cabeca -= 0.12 * susto
			inclina -= 0.098 * susto
			gesto += 0.52 * susto
		"luta", "confronto":
			var impulso := pow(maxf(0, sin(tempo * 4.4 + (0 if locutor else PI))), 5)
			gesto = 0.42 + 0.64 * impulso
			inclina += impulso * 0.105
		"acao", "perseguicao":
			if a.pernas:
				var passo := s * 11.6 + fase
				passos = sin(passo)
				levanta = 0.37 * absf(cos(passo))
				avanca = 2.0 * (clampf(tempo / c.dur, 0, 1) - 0.5) + 0.09 * passos
			inclina += 0.093
		"numero", "humor":
			gesto += 0.52 * absf(sin(3.5 * s + fase))
			inclina += 0.08 * sin(3.5 * s + fase)
			cabeca += 0.1 * sin(3.5 * s + fase + 0.32)
		"romance": inclina += 0.064 * smoothstep(0.1, 1.95, tempo)
	var modo := ""
	if not locutor and (reage > 0.22 or fposmod(s + fase, 4.0) > 2.6): modo = "escuta"
	if fposmod(s + fase, 5.7) > 4.18 and not falar: modo = "olhar"
	if falar:
		# Pausas e vogais vêm do texto sem o nome que identifica a fala.
		var replica := texto.get_slice("  —  ", 1) if texto.contains("  —  ") else texto
		if replica.is_empty(): replica = "a e o m "
		var indice := clampi(int((tempo - inicio) / maxf(0.01, minf(c.dur - inicio - 0.22, maxf(1.75, texto.length() / 13.0))) * replica.length()), 0, replica.length() - 1)
		var letra := replica[indice].to_lower()
		if letra in "aáâãeéêoóôõ": modo = "vogal"
		elif letra not in " .,?!:…mpb": modo = "fala"
	if fposmod(s + fase, 3.89 + 0.86 * float(a.ritmo)) < 0.117: modo = "pisca"
	if reduzir: return {"modo": "", "gesto": 0, "cabeca": 0, "tronco": 0, "x": 0, "y": 0, "passo": 0, "respira": 0}
	return {"modo": modo, "gesto": minf(1.25, gesto), "cabeca": cabeca * a.eixo, "tronco": inclina * a.eixo,
		"x": (avanca - 0.14 * susto) * a.eixo, "y": -levanta, "passo": passos, "respira": oscilacao * 0.047}


static func _gira(ponto: Vector2, ang: float) -> Transform2D:
	return Transform2D(ang, ponto - ponto.rotated(ang))


static func _pinta(no: Control, folha: Dictionary, tf: Transform2D, cor: Color) -> void:
	if not folha: return
	no.draw_set_transform_matrix(tf)
	no.draw_texture_rect(folha.img, folha.rect, false, cor)


static func desenhar(no: Control, a: Dictionary, c: Dictionary, tempo: float, quadro: Rect2, reduzir: bool) -> void:
	var p := pose(a, c, tempo, reduzir)
	var un := quadro.size.x * float(a.k) * 0.5
	var raiz := Transform2D(0.0, quadro.position + (a.pos * 0.5 * quadro.size.x) + Vector2(p.x, p.y) * un).scaled_local(Vector2.ONE * un)
	var pecas: Dictionary = a.partes
	var cor := Color(0.91, 0.89, 0.87)
	var h := float(a.altura)
	if a.pernas:
		for l in [-1.0, 1.0]:
			var suffix := "e" if l < 0 else "d"
			var passo: float = p.passo * l
			var ang: float = -l * 0.058 + 0.55 * passo
			var perna := raiz * Transform2D(ang, Vector2(l * a.coxa_x, a.quadril))
			_pinta(no, pecas.get("coxa", {}), perna, cor)
			var joelho := Vector2(0, (h - 2.0) * 0.285)
			var canela := perna * Transform2D(-l * 0.60 * maxf(0.0, passo), joelho)
			_pinta(no, pecas.get("canela_" + suffix, {}), canela, cor)
	var tronco := raiz * _gira(Vector2(0, minf(4.8, a.quadril)), p.tronco)
	tronco = tronco.translated_local(Vector2(0, p.respira))
	var cara := tronco * _gira(Vector2(0, 1.05), p.cabeca)
	_pinta(no, pecas.get("costas", {}), cara, cor)
	_pinta(no, pecas.get("tronco", {}), tronco, cor)
	_pinta(no, a.get(p.modo, a[""]), cara, Color.WHITE)
	for l in [-1.0, 1.0]:
		var suffix := "e" if l < 0 else "d"
		var ativo: bool = l == a.eixo
		var segura: bool = a.objeto and float(a.mao) == l
		var gesto: float = p.gesto * (1.0 if ativo else 0.43)
		var ombro: float = 0.089 + gesto * 0.47 + l * p.passo * 0.54
		var cotovelo: float = 0.16 + 2.30 * gesto + absf(p.passo) * 0.83
		if a.tipo == "numero" and not a.pernas: cotovelo = 0.4 + 0.9 * gesto
		if a.tipo == "luta":
			ombro = 0.51 + gesto * 0.91
			cotovelo = maxf(0.18, 2.7 - 2.25 * gesto)
		if a.tipo == "numero": ombro = 0.7 + 1.96 * gesto if a.pernas else 0.16 + 0.3 * gesto   # de perto, o braço não tapa o rosto
		if segura:
			ombro = 0.34 + gesto * 0.27
			cotovelo = 2.49 + gesto * 0.53
		var braco := tronco * Transform2D(-l * ombro, Vector2(l * a.ombro, 2.12))
		_pinta(no, pecas.get("braco_" + suffix, {}), braco, cor)
		var ante := braco * Transform2D(l * cotovelo, Vector2(0, h * 0.168))
		_pinta(no, pecas.get("pulso_" + suffix, {}), ante, cor)
	no.draw_set_transform_matrix(Transform2D.IDENTITY)
