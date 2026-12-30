class_name Interpretacao
extends RefCounted
## O ator das cenas em movimento. O corpo é desenhado inteiro, posado e iluminado de uma vez, e sai em folhas:
## cabelo de trás, pernas, tronco, braços e um rosto por expressão. Cada folha vira uma malha que se curva nas
## juntas, sem emenda no cotovelo, no joelho ou no ombro. A pose é função do tempo da tomada.

const ROSTOS := ["", "fala", "pisca", "escuta", "olhar", "vogal"]
const CAIXA_ROSTO := Rect2(-1.68, -1.66, 3.36, 4.04)
## Só a face muda de uma expressão para outra. A beirada desta janela se desfaz por cima do rosto de base.
const CAIXA_FACE := Rect2(-1.0, -0.62, 2.0, 2.0)
const ORDEM := ["tras", "perna_e", "perna_d", "corpo"]
## Poses de partida com folga nas juntas, para o braço ter para onde ir. As outras valem como estão.
const POSE_VIVA := {
	"parado": {"be": [10, 26], "bd": [11, 32], "pe": [3, 0], "pd": [3, 0]},
	"relaxado": {"be": [12, 36], "bd": [20, 50], "pe": [2, 0], "pd": [8, 4], "md": "bolso"},
	"uma_mao": {"be": [11, 30], "bd": [42, 86], "pe": [1, 0], "pd": [9, 6], "md": "cintura"},
	"mostra": {"be": [19, 70], "bd": [21, 78], "pe": [3, 0], "pd": [3, 0]},
	"guarda": {"be": [26, 104], "bd": [32, 110], "pe": [9, 4], "pd": [9, 2], "punho": true},
	"soco": {"be": [30, 108], "bd": [38, 100], "pe": [9, 4], "pd": [9, 0], "punho": true},
	"danca": {"be": [46, 74], "bd": [58, -52], "pe": [5, 0], "pd": [4, 0]},
	"vitoria": {"be": [132, -20], "bd": [132, -20], "pe": [6, 0], "pd": [6, 0], "punho": true},
}


## De corrida, os dois cotovelos dobram para a frente de quem corre.
static func pose_viva(nome: String, eixo: float) -> Variant:
	if nome == "corre": return {"be": [10, 82 * eixo], "bd": [10, -82 * eixo], "pe": [3, 0], "pd": [3, 0], "punho": true}
	return POSE_VIVA.get(nome, nome)


# ---------------------------------------------------------------- montagem, no worker

static func _tinge(d: Dictionary, cores: Array) -> Callable:
	if d.pb: return func(x: Color) -> Color: return Luz._cinza(x)
	return func(x: Color) -> Color: return x.lerp(x * cores[2], 0.28).lerp(cores[1], 0.045)


static func _folha(s: Svg, area: Rect2, escala: float, d: Dictionary, cores: Array, luz: String, lado: float, sobe := -1.0, aresta := 1.0) -> Dictionary:
	if s.corpo.is_empty(): return {}
	var dim := Vector2i((area.size * escala).ceil())
	var im := s.imagem(dim.x, dim.y, area, false)
	im.convert(Image.FORMAT_RGBA8)
	var box := im.get_used_rect()
	if not box.has_area(): return {}
	box = box.grow(2).intersection(Rect2i(Vector2i.ZERO, dim))
	im = im.get_region(box)
	var canto := area.position + Vector2(box.position) / escala
	if sobe < 0.0: sobe = Luz.clareia(im, -canto * escala, escala)
	Luz.banha(im, luz, cores, -canto * escala, escala, lado, d.pb, 0.68, sobe, aresta)
	im.fix_alpha_edges()
	return {"img": im, "rect": Rect2(canto, Vector2(box.size) / escala), "sobe": sobe}


## A janela da face some aos poucos perto da borda dela.
static func _desfaz_beira(f: Dictionary, esc: float) -> void:
	var im: Image = f.img
	var w := im.get_width()
	var h := im.get_height()
	var r: Rect2 = f.rect
	var larg := 0.16 * esc
	var esq := (CAIXA_FACE.position.x - r.position.x) * esc
	var cima := (CAIXA_FACE.position.y - r.position.y) * esc
	var dir := esq + CAIXA_FACE.size.x * esc
	var baixo := cima + CAIXA_FACE.size.y * esc
	var b := im.get_data()
	for y in h:
		var fy := minf(y - cima, baixo - y) / larg
		for x in w:
			var k := minf(fy, minf(x - esq, dir - x) / larg)
			if k < 1.0:
				var o := (y * w + x) * 4 + 3
				b[o] = int(b[o] * smoothstep(0.0, 1.0, k))
	im.set_data(w, h, false, Image.FORMAT_RGBA8, b)


## Grade de triângulos por cima da folha, só onde há desenho.
static func _malha(f: Dictionary, passo: float) -> void:
	var r: Rect2 = f.rect
	var nx := maxi(2, ceili(r.size.x / passo))
	var ny := maxi(2, ceili(r.size.y / passo))
	var im: Image = f.img
	var tam := Vector2(im.get_size()) / Vector2(nx, ny)
	var id := {}
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in ny:
		for i in nx:
			if im.get_region(Rect2i(Vector2i((Vector2(i, j) * tam).floor()), Vector2i(tam.ceil()) + Vector2i.ONE).intersection(Rect2i(Vector2i.ZERO, im.get_size()))).is_invisible(): continue
			var q := PackedInt32Array()
			for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var chave: int = (j + c[1]) * (nx + 1) + i + c[0]
				if not id.has(chave):
					id[chave] = pts.size()
					var u := Vector2(float(i + c[0]) / nx, float(j + c[1]) / ny)
					uv.append(u)
					pts.append(r.position + u * r.size)
				q.append(id[chave])
			idx.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	f.pts = pts
	f.uv = uv
	f.idx = idx


## Quanto cada ponto da malha acompanha o ombro, o cotovelo e o punho (ou quadril, joelho e tornozelo).
static func _pesos(f: Dictionary, juntas: Array, raio: float) -> void:
	var o: Vector2 = juntas[0]
	var b: Vector2 = juntas[1]
	var p: Vector2 = juntas[2]
	var d1 := (b - o).normalized()
	var d2 := (p - b).normalized()
	var meio := (d1 + d2).normalized() if (d1 + d2).length() > 0.05 else d1
	f.o = o
	f.b = b
	f.p = p
	f.w0 = PackedFloat32Array()
	f.w1 = PackedFloat32Array()
	f.w2 = PackedFloat32Array()
	for v in f.pts:
		f.w0.append(smoothstep(-raio * 1.5, raio * 0.9, (v - o).dot(d1)))
		var c := smoothstep(-raio, raio, (v - b).dot(meio))
		f.w1.append(c)
		f.w2.append(smoothstep(-raio * 0.55, raio * 0.35, (v - p).dot(d2)) * c)


static func _prova(s: Svg, f: Dictionary, roupa: String) -> Corpo:
	return Corpo.new(s, f, {"roupa": roupa, "fino": true, "pose": POSE_VIVA.mostra, "expr": "charme"})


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
	var tinge := _tinge(d, cores)
	var base := Svg.new()
	var corte := 0
	for maneira in (["", "pisca", "fala"] if geral else (["", "fala", "pisca", "escuta", "vogal"] if q[3] < 0.18 else ROSTOS)):      # de longe, menos rostos contam a mesma coisa
		var s := base if maneira == "" else Svg.new()
		var corpo: Corpo = Quadro._figura(s, dados, q, i, maneira, w, luz, dir)
		if maneira == "":
			corpo._cabeca()
			corte = corpo.no_cabelo
			s.troca(tinge)
		else: corpo.rosto_novo(base, corte, tinge)
		var parte := _folha(s, CAIXA_ROSTO if maneira == "" else CAIXA_FACE, esc, d, cores, luz, dir, r.get("sobe", -1.0))
		if parte:
			r[maneira] = parte
			r.sobe = parte.sobe
			if maneira != "": _desfaz_beira(parte, esc)
			_malha(parte, maxf(0.42 if maneira == "" else 0.25, 16.0 / esc))
	if r.has(""): _corpo(r, d, dados, q, i, w, cores, luz, dir, minf(esc, 150.0), tinge)
	return r


static func _corpo(r: Dictionary, d: Dictionary, dados: Dictionary, q: Array, i: int, w: int, cores: Array, luz: String, dir: float, esc: float, tinge: Callable) -> void:
	var geral: bool = d.plano == "geral"
	var c: Corpo = Quadro._figura(Svg.new(), dados, q, i, "", w, luz, dir)
	# A folha tem o tamanho do gesto: braço aberto pede folha larga, braço recolhido economiza pontos.
	var larga := 3.0
	var cima := -1.9
	for l in [-1.0, 1.0]:
		for v: Vector2 in Membros.juntas(c, l).slice(0, 3):
			larga = maxf(larga, absf(v.x) + 1.15)
			cima = minf(cima, v.y - 1.3)
	if c.ro.has("capa") or r.get("saia", false) or c.ro.perna in ["longa", "armada"]: larga = maxf(larga, 4.4)
	var area := Rect2(-larga, cima, larga * 2.0, (c.tot - 0.2 if geral else 8.1) - cima)
	c.vista = area
	c.malha_corpo = clampf(esc * 0.42, 9.0, 36.0)
	r.altura = c.tot
	r.quadril = c.y(0.415)
	r.pernas = geral and c.ro.perna in ["calca", "justa"]
	r.saia = c.ro.perna not in ["calca", "justa", "short"]
	var folhas := c.partes(r.pernas, tinge)
	for nome in folhas:
		var f := _folha(folhas[nome], area, esc, d, cores, luz, dir, r.sobe, 1.0 if nome in ["corpo", "tras"] else 0.45)
		if not f: continue
		_malha(f, maxf(0.3 if nome.begins_with("braco") else 0.5, 18.0 / esc))
		var l := -1.0 if nome.ends_with("_e") else 1.0
		if nome.begins_with("braco"):
			var j := Membros.juntas(c, l)
			_pesos(f, j, 0.42)
			f.dobra = deg_to_rad(float(j[3]))
			f.preso = Membros._jeito(c, l) in ["bolso", "cintura"] or c.pose.get("cruza", false) or c.pose.get("queixo", 0) == l
		elif nome.begins_with("perna"): _pesos(f, Membros.perna(c, l, false), 0.6)
		r.partes[nome] = f


# ---------------------------------------------------------------- atuação

static func _acaso(a: float, b: float) -> float: return float(hash([int(a), int(b)]) % 9973) / 9973.0


## Balanço sem ciclo aparente: três ondas que não se repetem juntas.
static func _deriva(s: float, f: float) -> float: return 0.5 * sin(s * 0.83 + f) + 0.32 * sin(s * 1.37 + f * 2.3) + 0.18 * sin(s * 2.21 + f * 4.1)


## Um gesto tem começo, meio e fim: recolhe um pouco, sobe, segura marcando a fala e desce devagar.
static func _gesto(s: float, f: float) -> float:
	var x := s / 1.75 + f
	var u := x - floorf(x)
	var alto := 0.4 + 0.6 * _acaso(floorf(x), f * 100.0)
	var sobe := smoothstep(0.06, 0.32, u) * (1.0 - smoothstep(0.66, 1.0, u))
	return alto * (sobe - 0.1 * smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.05, 0.16, u)) + 0.1 * sin(u * 24.0) * sobe * sobe)


## O jogador pode parar ou recuar o projetor sem modificar os gestos.
static func pose(a: Dictionary, c: Dictionary, tempo: float, reduzir: bool) -> Dictionary:
	if reduzir: return {"modo": "", "gesto": 0.0, "cabeca": 0.0, "tronco": 0.0, "x": 0.0, "y": 0.0, "passo": 0.0, "respira": 0.0, "balanco": 0.0, "giro": 0.0, "aceno": 0.0, "soco": 0.0, "danca": 0.0}
	var locutor: bool = int(a.papel) == int(c.get("locutor", c.foco))
	var s := tempo + float(c.get("origem", 0))
	var fase := float(a.ritmo) * TAU
	var intensidade: float = {"contida": 0.62, "aberta": 1.25, "hesita": 0.85}.get(a.estilo, 1.0)
	var falar := _fala(c, tempo, locutor).x > 0.0
	var reage := smoothstep(0.15, 0.82, tempo) * (1.0 - smoothstep(1.0, 2.9, tempo))
	var susto := 0.0
	var soco := 0.0
	var passos := 0.0
	var avanca := 0.0
	var levanta := 0.0
	var respira := sin(s * (1.7 if a.tipo not in ["acao", "perseguicao", "luta", "susto"] else 4.2) + fase)
	var marca := _gesto(s, float(a.ritmo))
	var gesto := (marca * (0.95 if falar else 0.22) + reage * (0.2 if locutor else 0.12)) * intensidade
	var inclina := 0.022 * _deriva(s, fase) + 0.035 * marca * (1.0 if falar else 0.3)
	var cabeca := 0.04 * _deriva(s * 1.3, fase + 1.7) + 0.045 * reage - 0.03 * marca * float(falar)
	var giro := 0.55 * _deriva(s * 0.9, fase + 3.1) + (0.5 * reage if not locutor else 0.0)
	var aceno := 0.35 * _deriva(s * 1.6, fase + 0.6) + (0.9 * absf(sin(s * 5.1 + fase)) * marca if falar else 0.5 * sin(s * 3.3) * smoothstep(0.5, 0.9, sin(s * 0.9 + fase)))
	var balanco := 0.09 * _deriva(s * 0.55, fase + 5.0)
	match a.tipo:
		"tensao", "emocao", "revelacao", "susto":
			var x := tempo - minf(1.0, float(c.dur) * 0.32)
			susto = smoothstep(0.0, 0.16, x) * (1.0 - smoothstep(0.2, 1.7, x)) * (1.0 if a.tipo in ["susto", "revelacao"] else 0.4)
			cabeca -= 0.1 * susto
			inclina -= 0.08 * susto
			aceno -= 1.1 * susto
			gesto += 0.55 * susto
		"luta", "confronto":
			var golpe := sin(tempo * 4.4 + (0.0 if locutor else PI))
			var impulso := pow(maxf(0.0, golpe), 5.0)
			if a.tipo == "luta": soco = impulso - 0.22 * pow(maxf(0.0, sin(tempo * 4.4 + (0.9 if locutor else PI + 0.9))), 6.0)
			inclina += impulso * (0.13 if a.tipo == "luta" else 0.06)
			gesto += 0.25 * impulso
			balanco += 0.12 * golpe * float(a.tipo == "luta")
		"acao", "perseguicao":
			if a.get("pernas", false):
				var passo := s * 10.4 + fase
				passos = passo
				levanta = 0.3 * absf(cos(passo))
				avanca = 2.0 * (clampf(tempo / c.dur, 0.0, 1.0) - 0.5) + 0.07 * sin(passo * 2.0)
				balanco = 0.0
				inclina += 0.03 * sin(passo * 2.0)
			inclina += 0.1
		"numero", "humor":
			var compasso := s * (5.2 if a.tipo == "numero" else 3.5) + fase
			gesto += 0.5 * (0.5 + 0.5 * sin(compasso)) * (1.0 if a.tipo == "numero" else 0.4)
			inclina += 0.07 * sin(compasso)
			cabeca += 0.09 * sin(compasso - 0.5)
			balanco += (0.3 if a.tipo == "numero" else 0.08) * sin(compasso - 0.3)
			levanta += 0.08 * absf(sin(compasso)) if a.tipo == "numero" else 0.0
		"romance":
			inclina += 0.06 * smoothstep(0.1, 1.95, tempo)
			giro += 0.5 * smoothstep(0.2, 1.6, tempo)
	return {"modo": _modo(a, c, tempo), "gesto": clampf(gesto, -0.15, 1.25), "cabeca": cabeca * a.eixo, "tronco": inclina * a.eixo,
		"x": (avanca - 0.14 * susto) * a.eixo, "y": -levanta, "passo": passos, "respira": respira, "balanco": balanco, "giro": giro * a.eixo, "aceno": aceno, "soco": soco, "danca": s * 5.2 + fase if a.tipo in ["numero", "palmas"] else 0.0}


## Está falando agora? x: sim ou não. y: quanto da frase já saiu, de 0 a 1.
static func _fala(c: Dictionary, tempo: float, locutor: bool) -> Vector2:
	var texto := str(c.get("resposta", c.get("legenda", "")))
	if not locutor or (c.has("legenda") and texto == ""): return Vector2.ZERO
	var inicio := float(c.dur) * 0.47 if c.get("resposta", "") != "" and c.get("legenda", "") != "" else 0.22
	var dura := minf(c.dur - 0.22 - inicio, maxf(1.75, texto.length() / 13.0))
	return Vector2(1.0, clampf((tempo - inicio) / maxf(dura, 0.01), 0.0, 1.0)) if tempo >= inicio and tempo <= inicio + dura else Vector2.ZERO


## Qual rosto está na tela. Pausas e vogais vêm do texto sem o nome que identifica a fala.
static func _modo(a: Dictionary, c: Dictionary, tempo: float) -> String:
	var locutor: bool = int(a.papel) == int(c.get("locutor", c.foco))
	var s := tempo + float(c.get("origem", 0))
	var fase := float(a.ritmo) * TAU
	var ciclo := 3.3 + 0.86 * float(a.ritmo)
	var u := fposmod(s + fase, ciclo)
	if u < 0.13 or (u > 0.27 and u < 0.37 and int((s + fase) / ciclo) % 3 == 0): return "pisca"
	var fala := _fala(c, tempo, locutor)
	if fala.x > 0.0:
		var texto := str(c.get("resposta", c.get("legenda", "")))
		var replica := texto.get_slice("  —  ", 1) if texto.contains("  —  ") else texto
		if replica.is_empty(): replica = "a e o m "
		var letra := replica[clampi(int(fala.y * replica.length()), 0, replica.length() - 1)].to_lower()
		if letra in "aáâãeéêoóôõ": return "vogal"
		return "" if letra in " .,?!:…mpb" else "fala"
	if fposmod(s + fase, 5.7) > 4.6: return "olhar"
	var reage := smoothstep(0.15, 0.82, tempo) * (1.0 - smoothstep(1.0, 2.9, tempo))
	return "escuta" if not locutor and (reage > 0.22 or fposmod(s + fase, 4.0) > 2.6) else ""


# ---------------------------------------------------------------- projeção

static func _gira(v: Vector2, o: Vector2, ang: float) -> Vector2: return o + (v - o).rotated(ang)


static func _pinta(no: Control, f: Dictionary, pts: PackedVector2Array, cor := Color.WHITE) -> void:
	RenderingServer.canvas_item_add_triangle_array(no.get_canvas_item(), f.idx, pts, PackedColorArray([cor]), f.uv, PackedInt32Array(), PackedFloat32Array(), f.img.get_rid())


## O tronco se curva da bacia para cima, respira e passa o peso de uma perna para a outra. Os pés ficam no chão.
static func _base(v: Vector2, p: Dictionary, quadril: float, chao: float, pano: float) -> Vector2:
	var w := 1.0 - smoothstep(1.4, quadril, v.y)
	var r := v
	if w > 0.0:
		r = _gira(v, Vector2(0, quadril), float(p.tronco) * w)
		r.x += v.x * float(p.respira) * 0.011 * exp(-pow((v.y - 3.2) / 1.3, 2.0))
		r.y -= float(p.respira) * 0.035 * w
	r.x += float(p.balanco) * clampf(1.0 - v.y / chao, 0.0, 1.15)
	if pano != 0.0 and v.y > quadril: r.x += pano * smoothstep(quadril, chao, v.y)
	return r


## Braço ou perna: três giros com passagem macia em cada junta.
static func _membro(f: Dictionary, a0: float, a1: float, a2: float) -> PackedVector2Array:
	var r := PackedVector2Array()
	var o: Vector2 = f.o
	var b: Vector2 = f.b
	var p: Vector2 = f.p
	var w0: PackedFloat32Array = f.w0
	var w1: PackedFloat32Array = f.w1
	var w2: PackedFloat32Array = f.w2
	var pts: PackedVector2Array = f.pts
	r.resize(pts.size())
	for i in pts.size():
		var v := pts[i]
		if w2[i] > 0.0: v = _gira(v, p, a2 * w2[i])
		if w1[i] > 0.0: v = _gira(v, b, a1 * w1[i])
		if w0[i] > 0.0: v = _gira(v, o, a0 * w0[i])
		r[i] = v
	return r


static func desenhar(no: Control, a: Dictionary, c: Dictionary, tempo: float, quadro: Rect2, reduzir: bool) -> void:
	var p := pose(a, c, tempo, reduzir)
	var antes := pose(a, c, tempo - 0.1, reduzir)      # o que pende chega depois: antebraço, mão, cabelo e saia
	var velho := pose(a, c, tempo - 0.2, reduzir)
	var un := quadro.size.x * float(a.k) * 0.5
	no.draw_set_transform_matrix(Transform2D(0.0, quadro.position + (a.pos * 0.5 * quadro.size.x) + Vector2(p.x, p.y) * un).scaled_local(Vector2.ONE * un))
	var pecas: Dictionary = a.partes
	var quadril := float(a.get("quadril", 6.5))
	var chao := float(a.get("altura", 15.0)) - 1.5
	var pano := (float(velho.balanco) - float(p.balanco)) * 1.4 + (float(velho.tronco) - float(p.tronco)) * 1.6 if a.get("saia", false) else 0.0
	var pescoco := Vector2(0, 1.12)
	var leva := _base(pescoco, p, quadril, chao, 0.0) - pescoco
	var torto := float(p.tronco)
	# cabeça: vira de leve, acena, e o cabelo comprido se atrasa
	var cabeca := func(f: Dictionary, atras: bool) -> PackedVector2Array:
		var r := PackedVector2Array()
		var ang := float(p.cabeca) + torto
		var solto := (float(velho.cabeca) + float(velho.tronco) - ang) * 1.5
		for v: Vector2 in f.pts:
			var b := maxf(0.0, 1.0 - v.x * v.x / 0.8 - v.y * v.y / 1.5)
			v.x += float(p.giro) * b * (-0.03 if atras else 0.075)
			v.y += float(p.aceno) * b * (0.0 if atras else 0.045)
			var cai := smoothstep(0.7, 2.6, v.y)
			if cai > 0.0: v = _gira(v, Vector2(0, 0.2), solto * cai)
			r.append(_gira(v, pescoco, ang) + leva)
		return r
	if pecas.has("tras"): _pinta(no, pecas.tras, cabeca.call(pecas.tras, true))
	for nome in ["perna_e", "perna_d", "corpo"]:
		if not pecas.has(nome): continue
		var f: Dictionary = pecas[nome]
		var pts: PackedVector2Array = f.pts
		if nome != "corpo" and p.passo != 0.0:
			var fi := float(p.passo) + (PI if nome == "perna_d" else 0.0)
			var e := float(a.eixo)
			pts = _membro(f, -e * 0.5 * sin(fi), e * (0.12 + 0.95 * maxf(0.0, cos(fi))), e * 0.25 * cos(fi))
		elif nome != "corpo" and p.danca != 0.0:      # o pé que não segura o peso sai do chão no compasso
			var l := -1.0 if nome == "perna_e" else 1.0
			var sobe := maxf(0.0, sin(float(p.danca) - 0.3) * -l)
			pts = _membro(f, -l * 0.2 * sobe, l * 0.42 * sobe, -l * 0.15 * sobe)
		var r := PackedVector2Array()
		r.resize(pts.size())
		for i in pts.size(): r[i] = _base(pts[i], p, quadril, chao, pano)
		_pinta(no, f, r)
	# a expressão nova nasce e a velha some por cima do rosto de base, em três instantes, sem salto
	_pinta(no, a[""], cabeca.call(a[""], false))
	var peso := {}
	for x in ([[0.07, 0.25], [0.035, 0.3], [0.0, 0.45]] if not reduzir else []):
		var m := _modo(a, c, tempo - x[0])
		if m != "" and a.has(m): peso[m] = peso.get(m, 0.0) + x[1]
	for m in peso: _pinta(no, a[m], cabeca.call(a[m], false), Color(1, 1, 1, peso[m]))
	for l in [-1.0, 1.0]:
		var nome := "braco_e" if l < 0 else "braco_d"
		if pecas.has(nome): _braco(no, a, pecas[nome], l, p, antes, velho, quadril, chao)
	no.draw_set_transform_matrix(Transform2D.IDENTITY)


static func _braco(no: Control, a: Dictionary, f: Dictionary, l: float, p: Dictionary, antes: Dictionary, velho: Dictionary, quadril: float, chao: float) -> void:
	var r: PackedVector2Array
	if f.preso:      # mão na cintura, no bolso ou no queixo: o braço vai junto com o corpo
		r = f.pts.duplicate()
		for i in r.size(): r[i] = _base(r[i], p, quadril, chao, 0.0)
		_pinta(no, f, r)
		return
	var ativo: bool = l == a.eixo
	var forca := 1.0 if ativo else 0.45
	var segura: bool = a.objeto and float(a.mao) == l
	var ombro := float(p.gesto) * 0.26 * forca
	var cotovelo := (float(antes.gesto) * 1.02 - 0.1) * forca
	var punho := (float(antes.gesto) - float(velho.gesto)) * -0.55 * forca + 0.12 * float(velho.gesto) * forca
	if a.tipo == "luta":
		var bate := float(p.soco) if ativo else float(p.soco) * -0.3
		ombro += 0.62 * bate
		cotovelo = -1.35 * bate + 0.1 * float(p.gesto)
	elif a.tipo == "numero":
		var x := float(p.danca) + (0.0 if l < 0.0 else 1.9)
		ombro = 0.34 * sin(x) + 0.1 * sin(x * 0.5)
		cotovelo = 0.55 * sin(x - 0.9)
		punho = 0.35 * sin(x - 1.7)
	elif a.tipo == "palmas":
		var bate := absf(sin(float(p.danca) * 2.4))
		ombro = 0.2 * bate
		cotovelo = -0.16 * bate
	if segura:
		ombro = 0.1 * float(p.gesto)
		cotovelo = -0.24 * float(antes.gesto)
	var dobra := float(f.dobra)
	var sinal := -1.0 if dobra < 0.0 else 1.0
	cotovelo = clampf(absf(dobra) + cotovelo, 0.08, 2.2 if not segura else 2.7) - absf(dobra)
	var a0 := -l * ombro
	var a1 := l * sinal * cotovelo
	if p.passo != 0.0:      # na corrida o braço vai ao contrário da perna do mesmo lado
		var fi := float(p.passo) + (PI if l > 0.0 else 0.0)
		a0 = float(a.eixo) * 0.62 * sin(fi)
		a1 = -float(a.eixo) * 0.3 * sin(fi - 0.4)
	r = _membro(f, a0 - 0.04 * float(p.respira) * l * 0.5, a1, l * sinal * punho)
	var o: Vector2 = f.o
	var leva := _base(o, p, quadril, chao, 0.0) - o
	for i in r.size(): r[i] = _gira(r[i], o, float(p.tronco)) + leva
	_pinta(no, f, r)
