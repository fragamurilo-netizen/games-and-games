class_name Quadro
extends RefCounted
## Quadros ilustrados do filme, em 16:9: cenário, luz do momento e personagens em ação, no enquadramento pedido.
## Sai em três camadas (fundo, gente, frente), para a câmera do trailer andar com profundidade.

const CAIXA := Rect2(0, 0.9, 2, 1.125)
const PLANOS := {"geral": "Plano geral", "medio": "Plano médio", "dois": "Os dois", "ombro": "Por cima do ombro", "close": "Close", "contra": "Silhueta", "vazio": "Só o lugar", "detalhe": "Detalhe"}
const CORES := {"acao": ["101820", "2c5a6e", "ffd9a0", "ff8a2b"], "aventura": ["14281f", "4f7d4e", "fbe7b0", "e9852e"], "comedia": ["33415c", "6fb3d2", "fff1cf", "ffb703"], "drama": ["1b2430", "5a6f7c", "e9dcc6", "c9834a"],
	"romance": ["3a2233", "b56a6a", "fde3c8", "f08a5d"], "suspense": ["0e1418", "3a4f58", "cfd8cf", "d3a03b"], "terror": ["0a0f14", "1f3a3a", "a9c2b4", "c23b2b"], "ficcao": ["08101f", "1f4a73", "bfe9ff", "38cfd8"],
	"fantasia": ["1a1433", "4a3f85", "dfd0ff", "ffcf5c"], "musical": ["240a33", "8a2a72", "ffd9ec", "ffc23d"], "policial": ["12100e", "4b4334", "e5d3a5", "d99a2b"], "historico": ["221810", "7a5a35", "f3dfb4", "c9502f"]}
const POSE := {"dialogo": ["relaxado", "mostra", "queixo"], "confronto": ["aponta", "cruzados", "sentinela"], "acao": ["corre", "guarda", "heroi"], "perseguicao": ["corre", "corre", "corre"], "luta": ["guarda", "soco", "recua"],
	"emocao": ["parado", "queixo", "parado"], "tensao": ["parado", "recua", "sentinela"], "susto": ["recua", "recua", "parado"], "humor": ["mostra", "aceno", "cintura"], "romance": ["relaxado", "parado", "cintura"],
	"revelacao": ["queixo", "mostra", "cruzados"], "numero": ["danca", "vitoria", "danca"], "espetaculo": ["heroi", "sentinela", "aponta"]}
const EXPR := {"dialogo": ["serio", "neutro"], "confronto": ["furia", "serio"], "acao": ["determinado", "grito"], "perseguicao": ["determinado", "medo"], "luta": ["furia", "determinado"], "emocao": ["tristeza", "neutro"],
	"tensao": ["medo", "serio"], "susto": ["grito", "medo"], "humor": ["riso", "surpresa"], "romance": ["charme", "sorriso"], "revelacao": ["surpresa", "serio"], "numero": ["riso", "sorriso"], "espetaculo": ["determinado", "surpresa"]}


static func textura(m: Mundo, f: Dictionary, k: int, w: int, op := {}) -> ImageTexture:
	var d := dados(m, f, k, op)
	return Fabrica.textura(chave(d, w), func(): return desenha(d, w))


static func chave(d: Dictionary, w: int) -> String:
	return "quadro|%d|%x" % [w, hash(d)]


## Tudo o que o desenho precisa, separado do Mundo para rodar em outra thread. op: {plano, foco, semente}.
static func dados(m: Mundo, f: Dictionary, k: int, op := {}) -> Dictionary:
	var c: Dictionary = f.cenas[k]
	var pers := []
	var loc := Banco.locacao(f.loc)
	var iso: String = loc.get("iso", m.estudio.pais)
	for i in c.quem:
		var p: Dictionary = f.papeis[i]
		var ficha := {}
		if p.ator != "" and m.pessoa(p.ator).get("ficticio", false): ficha = Figurino.ficticia(m.pessoa(p.ator), m.ano())
		pers.append(Figurino.personagem(p, {"genero": f.genero, "epoca": f.epoca, "iso": iso, "tema": f.temas[0] if f.temas else "", "ano": m.ano()}, hash(f.id), ficha).merged({"mal": p.get("tipo", "") == "antagonista"}))
	var fundos: Array = Cartaz.fundos_de({"epoca": f.epoca, "visual": loc.get("visual", ""), "tema": f.temas[0] if f.temas else ""}) + Banco.capas.generos[f.genero].fundo
	fundos = fundos.filter(func(x): return x not in Cartaz.FECHADOS and x not in ["rua", "palco", "nave", "chuva", "fogo", "trincheira", "arena", "grade", "xadrez"])
	var sem: int = op.get("semente", 0)
	var d := {"set": c.set, "tipo": c.tipo, "noite": c.noite, "ext": c.ext, "pers": pers, "semente": hash([f.id, k, sem]), "genero": f.genero, "epoca": f.epoca, "pb": f.formato in ["mudo", "pb"], "iso": iso,
		"fundo": fundos[hash([f.id, k]) % fundos.size()] if fundos.size() else "montanhas", "plano": op.get("plano", ""), "foco": op.get("foco", 0), "adereco": op.get("adereco", "")}
	if d.plano == "": d.plano = _plano_padrao(d)
	return d


## O enquadramento que conta a cena sozinho, usado no storyboard.
static func _plano_padrao(d: Dictionary) -> String:
	var n: int = d.pers.size()
	if d.tipo in ["romance", "confronto", "dialogo", "revelacao"] and n >= 2: return "dois"
	if d.tipo in ["susto", "tensao", "emocao", "revelacao"] and n >= 1: return "medio" if d.semente % 2 == 0 else "close"
	return "geral"


static func cores(d: Dictionary) -> Array:
	var c: Array = CORES.get(d.genero, CORES.drama).map(func(x): return Color(x))
	if d.noite:
		c = [c[0].darkened(0.28), c[1].lerp(Color("24385f"), 0.35).darkened(0.25), c[2].darkened(0.06), c[3]]
	elif d.ext: c = [c[0].lerp(c[1], 0.3), c[1].lerp(c[2], 0.3), c[2].lightened(0.15), c[3]]
	if d.pb: c = c.map(func(x): return Luz._cinza(x))
	return c


static func desenha(d: Dictionary, w: int) -> Image:
	var q := camadas(d, w)
	var im: Image = q.fundo
	var a := Rect2i(Vector2i.ZERO, im.get_size())
	im.blend_rect(q.gente, a, Vector2i.ZERO)
	im.blend_rect(q.frente, a, Vector2i.ZERO)
	if w > 200:
		Luz.fulgor(im, 0.7, 0.35)
		Luz.vinheta(im, Color.BLACK, 0.5, Vector2(0.5, 0.5))
	return im


## Um elemento por pessoa em cena: [ficha, x, y da cabeça, tamanho, giro, corpo inteiro, vulto].
static func marca(d: Dictionary) -> Array:
	var ps: Array = d.pers
	var n := ps.size()
	var foco: int = clampi(d.foco, 0, maxi(0, n - 1))
	var lado := 1.0 if d.semente % 2 == 0 else -1.0
	var v := []
	match d.plano:
		"geral", "contra":
			var k := 0.05 if d.plano == "geral" else 0.056
			var aperta: float = 0.34 if d.tipo in ["romance", "luta", "confronto"] else 0.42
			for i in n:
				var x := 1.0 + (i - (n - 1) * 0.5) * aperta + (0.18 * lado if n == 1 else 0.0)
				var fundo := 0.035 * (i % 2)
				v.append([ps[i], x, 1.93 - fundo - Corpo.solas(ps[i].f.altura) * k * (1.0 - fundo * 1.6), k * (1.0 - fundo * 1.6), clampf((1.0 - x) * 60.0, -26, 26) if n > 1 else -18.0 * lado, true, d.plano == "contra"])
		"medio":
			v.append([ps[foco], 1.0 + 0.24 * lado, 1.32, 0.135, -20.0 * lado, true, false])
			if n > 1: v.push_front([ps[(foco + 1) % n], 1.0 - 0.42 * lado, 1.36, 0.115, 24.0 * lado, true, false])
		"dois":
			v.append([ps[(foco + 1) % n], 1.0 + 0.4 * lado, 1.33, 0.19, -32.0 * lado, true, false])
			v.append([ps[foco], 1.0 - 0.4 * lado, 1.35, 0.2, 32.0 * lado, true, false])
		"ombro":
			v.append([ps[foco], 1.0 + 0.24 * lado, 1.36, 0.21, -24.0 * lado, true, false])
			if n > 1: v.append([ps[(foco + 1) % n], 1.0 - 0.72 * lado, 1.52, 0.42, 0.0, false, true])
		"close": v.append([ps[foco], 1.0 + 0.2 * lado, 1.44, 0.4, -15.0 * lado, false, false])
	return v


## jeito: "" como a cena pede, "fala" mexe a boca, "pisca" fecha os olhos.
static func _figura(s: Svg, d: Dictionary, q: Array, i: int, jeito := "", w := 400, luz := "", lado := 0.0) -> void:
	var op: Dictionary = q[0].op.duplicate()
	op.fino = q[3] * w > 60.0 and not q[6]
	op.cena = Capa.CENA.get(luz, "estudio")
	if lado != 0.0: op.luz = lado
	op.vira = clampf(q[4], -40.0, 40.0)
	var ex: Array = EXPR.get(d.tipo, ["serio", "neutro"])
	op.expr = ex[i % 2] if not q[0].get("mal", false) else ("charme" if d.semente % 3 == 0 else "serio")
	if jeito != "":
		var e: Dictionary = Fisico.EXPRESSOES.get(op.expr, {}).duplicate()
		var ab: float = e.get("abre", 0.0)
		if jeito == "fala": e.abre = ab - 0.3 if ab > 0.3 else ab + 0.34
		else: e.merge({"pisca": 1.0, "arregala": 0.0}, true)
		op.expr = e
	var ps: Array = POSE.get(d.tipo, POSE.dialogo)
	op.pose = ps[(i + d.semente) % ps.size()]
	if d.plano in ["medio", "dois", "ombro"] and op.pose in ["corre", "vitoria", "danca", "aponta", "aceno", "abraco"]: op.pose = "guarda" if d.tipo in ["luta", "acao"] else "parado"
	var c := Corpo.new(s, q[0].f, op)
	if q[5]: c.desenha()
	else: c.busto()


## {fundo, gente, frente}: três imagens do mesmo tamanho. A de gente e a da frente têm transparência.
## Com d.vivo vêm também fala e pisca (a mesma gente com outro rosto) e, em vez de pintar chuva ou poeira, o nome dela em ar.
static func camadas(d: Dictionary, w: int) -> Dictionary:
	var h := int(round(w * 9.0 / 16.0))
	var tudo := Rect2i(0, 0, w, h)
	var c := cores(d)
	var r := RandomNumberGenerator.new()
	r.seed = d.semente
	var lado := 1.0 if d.semente % 2 == 0 else -1.0
	var s := Svg.new()
	if d.plano == "detalhe":
		s.pinta(Svg.ret(0, 0.8, 2, 1.4), c[0].darkened(0.35))
		s.borrao(Vector2(1.0, 1.45), 1.1, 0.7, Color(c[1], 0.8))
		s.borrao(Vector2(1.0 - 0.3 * lado, 1.2), 0.7, 0.5, Color(c[2].lerp(c[3], 0.4), 0.5))
		s.forma(Svg.ret(0, 1.78, 2, 0.4), s.linear(Vector2(0, 1.78), Vector2(0, 2.05), [[0.0, c[1].darkened(0.5)], [1.0, c[0].darkened(0.6)]]))
	else: Cenarios.desenha(s, d.set, c, d.semente, d.noite, d.merged({"px": clampi(w, 100, 420)}))
	if d.pb: s.troca(func(x: Color) -> Color: return Luz._cinza(x))
	var fundo := s.imagem(w, h, CAIXA, false)
	fundo.convert(Image.FORMAT_RGBA8)
	var foco: float = {"close": 0.02, "dois": 0.0075, "medio": 0.005, "ombro": 0.01}.get(d.plano, 0.0)
	if foco > 0.0 and w > 200: Luz.desfoca(fundo, foco)
	var gente := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	if d.plano == "detalhe":
		var g := Svg.new()
		g.borrao(Vector2(1.0, 1.82), 0.4, 0.05, Color(0, 0, 0, 0.6))
		g.em(Vector2(1.0, 1.46), 0.78, -5.0 * lado)
		Motivos.desenha(g, d.adereco if d.adereco != "" else "relogio", c[3], c[2], c[0])
		g.fecha()
		if d.pb: g.troca(func(x: Color) -> Color: return Luz._cinza(x))
		gente = g.imagem(w, h, CAIXA, false)
		gente.convert(Image.FORMAT_RGBA8)
		Luz.banha(gente, "cinema", c, Vector2(1.0, 1.46 - 0.9) * w * 0.5, 0.42 * w * 0.5, -lado, d.pb)
	var luz := "cinema"
	if d.genero == "terror" and d.noite: luz = "baixo" if d.semente % 3 == 0 else "cinema"
	elif d.ext and not d.noite: luz = "estudio"
	elif d.tipo in ["romance", "emocao"] or (d.ext and d.noite): luz = "contra" if d.semente % 2 == 0 else "cinema"
	elif d.genero in ["ficcao", "musical"] and d.noite: luz = "neon"
	var sombras := Svg.new()
	var marcas := marca(d)
	for q in marcas:
		if q[5] and d.plano in ["geral", "contra"]: sombras.borrao(Vector2(q[1] + 0.03 * lado, q[2] + (Corpo.solas(q[0].f.altura) + 0.02) * q[3]), 0.16, 0.022, Color(0, 0, 0, 0.6))
	if not sombras.corpo.is_empty(): gente.blend_rect(sombras.imagem(w, h, CAIXA, false), tudo, Vector2i.ZERO)
	var vivos := {}
	if d.get("vivo", false) and d.plano in ["close", "dois", "ombro", "medio"]:
		for j in ["fala", "pisca"]:
			vivos[j] = gente.duplicate()
			_elenco(vivos[j], d, marcas, c, luz, lado, j)
	_elenco(gente, d, marcas, c, luz, lado)
	var fr := Svg.new()
	if d.plano in ["geral", "contra", "vazio"]: Cenarios.frente(fr, d.set, c, r, lado)
	var fre := fr.imagem(w, h, CAIXA, false)
	fre.convert(Image.FORMAT_RGBA8)
	if w > 200 and not fr.corpo.is_empty(): Luz.desfoca(fre, 0.022)
	var ar: String = {"neve": "neve", "terror": "nevoa", "acao": "brasas", "fantasia": "po", "romance": "luzes", "musical": "luzes", "ficcao": "po", "policial": "nevoa", "historico": "po", "aventura": "po", "drama": "po", "suspense": "nevoa"}.get("neve" if d.fundo == "neve" and d.set == "horizonte" else d.genero, "")
	if d.tipo == "emocao" and d.set == "rua": ar = "chuva"
	if not (d.noite or ar == "neve" or d.semente % 3 == 0) or d.plano == "detalhe": ar = ""
	if ar != "" and not d.get("vivo", false):
		var a := Svg.new()
		Luz.clima(a, ar, c, r, CAIXA, lado)
		if d.pb: a.troca(func(x: Color) -> Color: return Luz._cinza(x))
		fre.blend_rect(a.imagem(w, h, CAIXA, false), tudo, Vector2i.ZERO)
	return {"fundo": fundo, "gente": gente, "frente": fre}.merged(vivos).merged({"ar": ar} if d.get("vivo", false) else {})


## Desenha e ilumina cada pessoa da cena por cima da folha dada.
static func _elenco(gente: Image, d: Dictionary, marcas: Array, c: Array, luz: String, lado: float, jeito := "") -> void:
	var w := gente.get_width()
	var h := gente.get_height()
	for i in marcas.size():
		var q: Array = marcas[i]
		var g := Svg.new()
		var de_: float = lado if d.plano != "dois" else signf(1.0 - q[1])
		_figura(g, d, q, i, jeito, w, luz, de_)
		if q[6]: g.troca(func(_x: Color) -> Color: return c[0].darkened(0.55))
		elif d.pb: g.troca(func(x: Color) -> Color: return Luz._cinza(x))
		else: g.troca(func(x: Color) -> Color: return x.lerp(x * c[2], 0.3).lerp(c[1], 0.06))
		var im := g.imagem(w, h, Rect2((CAIXA.position - Vector2(q[1], q[2])) / q[3], CAIXA.size / q[3]), false)
		Luz.banha(im, luz if not q[6] else "contra", c, (Vector2(q[1], q[2]) - CAIXA.position) * w * 0.5, q[3] * w * 0.5, de_, d.pb, 0.7 if not q[6] else 0.6)
		if q[6] and d.plano == "ombro" and w > 200: Luz.desfoca(im, 0.012)
		gente.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)
