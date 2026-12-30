class_name Quadro
extends RefCounted
## Quadros ilustrados do filme, em 16:9: cenário, luz do momento e personagens em ação, no enquadramento pedido.
## Sai em três camadas (fundo, gente, frente), para a câmera do trailer andar com profundidade.

const SalaCinema := preload("res://scripts/arte/sala_cinema.gd")
const CAIXA := Rect2(0, 0.9, 2, 1.125)
const PLANOS := {"geral": "Plano geral", "medio": "Plano médio", "dois": "Os dois", "ombro": "Por cima do ombro", "close": "Close", "contra": "Silhueta", "vazio": "Só o lugar", "detalhe": "Detalhe",
	"olhos": "Só os olhos", "longe": "Longe, na paisagem", "costas": "De costas para o lugar", "baixo": "De baixo para cima", "grupo": "Todos de frente", "janela": "Pelo vidro molhado", "fresta": "Pela fresta", "espelho": "No espelho", "carro": "Dentro do carro"}
## Precisam de externa, de duas pessoas ou de uma época com automóvel.
const SO_FORA := ["longe"]
const DUPLOS := ["dois", "ombro", "grupo"]
const DE_FOCO := ["close", "medio", "ombro", "olhos", "janela", "fresta", "espelho", "baixo", "costas"]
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
	var t := Producao.Negativo.tomada(c, int(op.get("tomada", -1)))
	if not t.is_empty() and not op.get("livre", false) and int(c.filmada) >= 0:
		return enquadrar(t.quadro, op)
	var d := base(m, f, k, op)
	if c.has("direcao") or c.has("funcao"):
		d.merge(Producao.Negativo.direcao(c), true)
		d.adereco = c.get("objeto", "chave")
		d.projecao = f.get("arco", "") == "projetor" and c.get("funcao", "") in ["reacao", "verdade"]
		d.portador = c.get("funcao", "") in ["pista", "reacao"]
		if d.plano == "cobertura": d.plano = "close"
	return enquadrar(d, op)


static func enquadrar(d: Dictionary, op: Dictionary) -> Dictionary:
	var q := d.duplicate()
	# O foco pode mudar na montagem. O objeto continua com quem o segurou na tomada.
	if d.get("portador", false): q.portador_id = int(d.get("portador_id", d.foco))
	for k in ["plano", "foco", "luz", "marca", "camera", "lente", "intencao", "adereco", "mao"]:
		if op.has(k) and str(op[k]) != "": q[k] = op[k]
	if q.pers.is_empty() and q.plano != "detalhe": q.plano = "vazio"
	if q.plano in ["dois", "grupo"] and q.pers.size() < 2: q.plano = "medio"
	return q


## O plano cabe nesta cena?
static func cabe(plano: String, c: Dictionary, epoca := "atual") -> bool:
	var n: int = c.quem.size()
	if plano == "detalhe": return Banco.trailers.adereco.has(c.set)
	if plano == "vazio": return true
	if n < (2 if plano in DUPLOS else 1): return false
	if plano == "longe": return c.ext
	if plano == "carro": return epoca in ["atual", "futuro", "anos80", "anos70", "anos50"] and c.set in ["rua", "estrada", "horizonte", "campo", "praia", "estacao", "aeroporto", "patio"]
	if plano == "janela": return not c.ext
	if plano == "fresta": return c.tipo in ["tensao", "susto", "revelacao", "emocao", "confronto"] and not c.ext
	if plano == "espelho": return not c.ext and c.set in ["quarto", "banheiro", "camarim", "sala", "salao", "bar", "restaurante", "hotel", "espelho", "corredor"]
	return true


static func base(m: Mundo, f: Dictionary, k: int, op := {}) -> Dictionary:
	var ano := int(op.get("ano", m.ano()))
	var c: Dictionary = f.cenas[k]
	var pers := []
	var loc := Banco.locacao(f.loc)
	var iso: String = loc.get("iso", m.estudio.pais)
	for i in c.quem:
		var p: Dictionary = f.papeis[i]
		var ficha := {}
		var congelado: bool = p.has("retrato_papel") and p.ator_papel==p.ator
		if congelado: ficha = p.retrato_papel.duplicate(true)
		elif p.ator != "" and m.pessoa(p.ator).get("ficticio", false): ficha = Figurino.ficticia(m.pessoa(p.ator), ano)
		pers.append(Figurino.personagem(p, {"genero": f.genero, "epoca": f.epoca, "iso": iso, "tema": f.temas[0] if f.temas else "", "ano": ano}, hash(f.id), ficha).merged({"mal": p.get("tipo", "") == "antagonista"}))
		if not ficha.is_empty():
			pers[-1].op.idade = p.idade_papel if congelado else Figurino.idade(m.pessoa(p.ator), ano)
			if f.epoca=="atual" and Moda.aceita(p.get("figurino_manual",""),ano):
				pers[-1].op.roupa=p.figurino_manual
				pers[-1].op.cores={}
		if f.get("arco", "") == "projetor" and f.epoca == "atual":
			pers[-1].op.roupa = "couro" if i == 0 else "camisa"
			pers[-1].op.cores = {"c1": "7e3534" if i == 0 else "35606a", "c3": "d8c2a5"}
	var fundos: Array = Cartaz.fundos_de({"epoca": f.epoca, "visual": loc.get("visual", ""), "tema": f.temas[0] if f.temas else ""}) + Banco.capas.generos[f.genero].fundo
	fundos = fundos.filter(func(x): return x not in Cartaz.FECHADOS and x not in ["rua", "palco", "nave", "chuva", "fogo", "trincheira", "arena", "grade", "xadrez"])
	var sem: int = op.get("semente", 0)
	var d := {"cinema": f.get("arco", "") == "projetor", "pista": c.get("funcao", "") == "pista", "set": c.set, "tipo": c.tipo, "noite": c.noite, "ext": c.ext, "pers": pers, "semente": hash([f.id, k, sem]), "genero": f.genero, "epoca": f.epoca, "pb": f.formato in ["mudo", "pb"], "iso": iso,
		"fundo": fundos[hash([f.id, k]) % fundos.size()] if fundos.size() else "montanhas", "plano": op.get("plano", ""), "foco": op.get("foco", 0), "adereco": op.get("adereco", "")}
	if d.plano == "": d.plano = _plano_padrao(d)
	if d.plano == "carro" and pers.any(func(q): return float(q.op.idade) < 18.0): d.plano = "medio"   # menor de idade não dirige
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
	match d.get("luz", ""):
		"quente": c = [c[0].lerp(Color("361624"), 0.4), c[1].lerp(Color("a55e3c"), 0.6), Color("ffe0a6"), Color("fc9053")]
		"fria": c = [c[0].lerp(Color("07152c"), 0.62), c[1].lerp(Color("296187"), 0.58), Color("bfdbea"), Color("a2b9fa")]
		"projetor": c = [Color("081217"), Color("224347"), Color("fff3ca"), Color("e5915b")]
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
	# Eixo fixo entre os interlocutores inclusive quando o foco passa ao outro.
	var lado := (1.0 if foco % 2 else -1.0) if n > 1 else (1.0 if d.semente % 2 == 0 else -1.0)
	if d.plano == "dois": lado = -lado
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
		"close": v.append([ps[foco], 1.0 + 0.2 * lado, 1.362, 0.286, -17.0 * lado, false, false])
		"olhos": v.append([ps[foco], 1.0 + 0.06 * lado, 1.458, 0.74, -9.0 * lado, false, false])
		"janela": v.append([ps[foco], 1.0 + 0.16 * lado, 1.35, 0.235, -26.0 * lado, true, false])
		"fresta": v.append([ps[foco], 1.0 + 0.03 * lado, 1.38, 0.3, -12.0 * lado, false, false])
		"espelho": v.append([ps[foco], 1.0 + 0.27 * lado, 1.36, 0.185, -22.0 * lado, true, false])
		"baixo":
			v.append([ps[foco], 1.0 + 0.1 * lado, 1.25, 0.15, -20.0 * lado, true, false])
			if n > 2: v.push_front([ps[(foco + 1) % n], 1.0 - 0.5 * lado, 1.4, 0.12, 16.0 * lado, true, false])
		"costas": v.append([ps[foco], 1.0 + 0.02 * lado, 1.4, 0.17, 0.0, true, true])
		"longe":
			for i in mini(n, 3):
				var k := 0.0155
				v.append([ps[i], 1.0 + (0.34 + i * 0.075) * lado, 1.80 - Corpo.solas(ps[i].f.altura) * k, k, 0.0, true, true])
		"grupo":
			var g := mini(n, 5)
			for i in g:
				var perto := 1.0 - 0.09 * absf(i - (g - 1) * 0.5)
				v.append([ps[(foco + i) % n], 1.0 + (i - (g - 1) * 0.5) * (0.46 if g < 4 else 0.38), 1.3 + 0.03 * (1.0 - perto) * 10.0, 0.108 * perto, clampf((g * 0.5 - 0.5 - i) * 12.0, -20, 20), true, false])
			v.sort_custom(func(a, b): return a[3] < b[3])
		"carro":
			v.append([ps[foco], 1.36, 1.4, 0.165, -20.0, true, false])
			if n > 1: v.append([ps[(foco + 1) % n], 0.64, 1.42, 0.155, 22.0, true, false])
	for q in v:
		q.append(ps.find(q[0]))
		var lente := clampf(sqrt(float(d.get("lente", 50)) / 50.0), 0.78, 1.26)
		var geral: bool = d.plano in ["geral", "contra", "longe"]
		if d.plano in ["olhos", "fresta", "carro", "longe"]: lente = 1.0
		var afastar := float(d.get("marca", 0)) * 0.08
		q[1] = 1.0 + (float(q[1]) - 1.0) * (1.0 + afastar) - float(d.get("camera", 0)) * 0.105
		if n == 1: q[1] += afastar
		if geral: q[2] -= Corpo.solas(q[0].f.altura) * q[3] * (lente - 1.0)
		q[3] *= lente
	return v


## A mão e o objeto partilham a mesma junta. Desenha a pega por baixo dos dedos.
class Interprete extends Corpo:
	var objeto := ""
	var mao := 1.0

	func segura(p: Vector2, dir: Vector2, l: float) -> bool:
		if objeto == "" or l != mao: return false
		var m := s.molde
		s.molde = null
		s.em(p + dir * 0.33 + Vector2(0, -0.4), 1.4 if objeto == "rolo" else 1.1, 8.0 * l)
		Motivos.desenha(s, objeto, Color("af8551"), Color("f9e5b0"), Color("171922"))
		s.fecha()
		s.molde = m
		return true

	func _mao(p0: Vector2, dir: Vector2, l: float, punho: bool, palma := false) -> void:
		super(p0, dir, l, segura(p0, dir, l) or punho, palma)


## jeito: "" como a cena pede, "fala" mexe a boca, "pisca" fecha os olhos.
static func _figura(s: Svg, d: Dictionary, q: Array, i: int, jeito := "", w := 400, luz := "", lado := 0.0) -> Interprete:
	var op: Dictionary = q[0].op.duplicate()
	op.fino = q[3] * w > 28.0 and not q[6]
	op.cena = Capa.CENA.get(luz, "estudio")
	if lado != 0.0: op.luz = lado
	op.vira = clampf(q[4], -40.0, 40.0)
	var ex: Array = EXPR.get(d.tipo, ["serio", "neutro"])
	op.expr = ex[i % 2] if not q[0].get("mal", false) else ("charme" if d.semente % 3 == 0 else "serio")
	var e: Dictionary = Fisico.EXPRESSOES.get(op.expr, {}).duplicate()
	if d.has("expr_"): e = (Fisico.EXPRESSOES.get(d.expr_, {}) if d.expr_ is String else d.expr_).duplicate()      # a peça de divulgação dirige o ator à mão
	var peso: float = {"contida": 0.62, "aberta": 1.28, "hesita": 0.82}.get(d.get("intencao", ""), 1.0)
	for k in ["abre", "cenho", "arregala", "sorriso", "pisca"]:
		if e.has(k): e[k] = float(e[k]) * peso
	var mira := signf(q[4])
	e.olhar = Vector2(0.58 * mira, 0.0)
	match jeito:
		"fala": e.abre = clampf(0.33 * peso + float(e.get("abre", 0)) * 0.45, 0.14, 0.84)
		"vogal": e.merge({"abre": 0.53 * peso, "cenho": -0.15, "olhar": Vector2(0.68 * mira, 0.07)}, true)
		"olhar":
			e.merge({"abre": 0.03, "cenho": 0.22, "olhar": Vector2(-0.18 * mira, 0.62)}, true)
		"pisca": e.merge({"pisca": 1.0, "arregala": 0.0}, true)
		"escuta":
			e.merge({"abre": 0.02, "cenho": -0.56 * peso, "arregala": 0.38 * peso, "olhar": Vector2(0.86 * mira, -0.2)}, true)
		_: if not d.has("expr_"): e.abre = minf(0.09, float(e.get("abre", 0.0)))
	op.expr = e
	var ps: Array = POSE.get(d.tipo, POSE.dialogo)
	op.pose = ps[(i + d.semente) % ps.size()]
	if d.plano not in ["geral", "contra", "longe"] and op.pose in ["corre", "vitoria", "danca", "aponta", "aceno", "abraco"]: op.pose = "guarda" if d.tipo in ["luta", "acao"] else "parado"
	if d.plano == "costas": op.pose = "parado"
	if d.has("pose_"): op.pose = d.pose_
	var segura: bool = d.get("portador", false) and q[7] == int(d.get("portador_id", d.foco))
	if segura:
		op.pose = {"be": [18, 148] if int(d.mao) < 0 else [8, 8], "bd": [18, 148] if int(d.mao) > 0 else [8, 8], "pe": [3, 0], "pd": [7, 4]}
	elif jeito == "escuta" and d.plano in ["dois", "medio"] and op.pose is String and op.pose == "parado": op.pose = "relaxado"
	if d.get("articula", false):   # o boneco que se mexe parte de uma pose com folga nos cotovelos
		op.fino = true
		if op.pose is String: op.pose = Interpretacao.pose_viva(op.pose, signf(q[4]) if q[4] != 0 else 1.0)
	var c := Interprete.new(s, q[0].f, op)
	if segura:
		c.mao = float(d.mao)
		c.objeto = d.adereco
	if not d.get("articula", false):
		if q[5]: c.desenha()
		else: c.busto()
	return c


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
	var na_mesa: bool = d.plano == "detalhe" and not d.get("projecao", false) and not (d.get("cinema", false) and d.get("pista", false))
	if na_mesa: Cenarios.desenha(s, d.set, c, d.semente, d.noite, d.merged({"px": clampi(w * 3 / 4, 100, 760)}))
	elif d.plano == "detalhe":
		s.pinta(Svg.ret(0, 0.8, 2, 1.4), c[0].darkened(0.35))
		s.borrao(Vector2(1.0, 1.45), 1.1, 0.7, Color(c[1], 0.8))
		s.borrao(Vector2(1.0 - 0.3 * lado, 1.2), 0.7, 0.5, Color(c[2].lerp(c[3], 0.4), 0.5))
		s.forma(Svg.ret(0, 1.78, 2, 0.4), s.linear(Vector2(0, 1.78), Vector2(0, 2.05), [[0.0, c[1].darkened(0.5)], [1.0, c[0].darkened(0.6)]]))
	elif d.get("cinema", false) and d.set == "teatro": SalaCinema.sala(s)
	elif d.plano in ["longe", "baixo", "carro"] or (d.plano == "costas" and d.ext): _paisagem(s, d, c, w)
	else: Cenarios.desenha(s, d.set, c, d.semente, d.noite, d.merged({"px": clampi(w * 3 / 4, 100, 760)}))
	if d.pb: s.troca(func(x: Color) -> Color: return Luz._cinza(x))
	var fundo := s.imagem(w, h, CAIXA, false)
	fundo.convert(Image.FORMAT_RGBA8)
	var sala: bool = s.fotos.is_empty() and (na_mesa or d.plano != "detalhe") and not (d.get("cinema", false) and d.set == "teatro")
	if sala: Cinema.revela(fundo, s, CAIXA, d.set, lado, absi(int(d.semente)) % 9973, Cenarios.PISO)
	elif d.plano != "detalhe" and s.fotos.size() and w > 200: Luz.fulgor(fundo, 0.66, 0.3)
	var foco: float = {"close": 0.02, "dois": 0.0075, "medio": 0.005, "ombro": 0.01, "olhos": 0.05, "janela": 0.012, "fresta": 0.03, "espelho": 0.022, "carro": 0.02, "grupo": 0.004, "detalhe": 0.034 if na_mesa else 0.0}.get(d.plano, 0.0)
	if d.get("cinema", false): foco *= 0.67
	if foco > 0.0 and w > 200: Cinema.desfoca(fundo, foco)
	var atras := Svg.new()
	if na_mesa: _tampo(atras, d, c, lado)
	elif d.plano == "carro": _banco(atras, c)
	if not atras.corpo.is_empty():
		if d.pb: atras.troca(func(x: Color) -> Color: return Luz._cinza(x))
		var im := atras.imagem(w, h, CAIXA, false)
		im.convert(Image.FORMAT_RGBA8)
		fundo.blend_rect(im, tudo, Vector2i.ZERO)
	var gente := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	if d.plano == "detalhe":
		var g := Svg.new()
		if not na_mesa: g.borrao(Vector2(1.0, 1.82), 0.4, 0.05, Color(0, 0, 0, 0.6))
		if d.get("projecao", false):
			SalaCinema.lembranca(g, d.pers[0].f if d.pers else {})
		elif d.get("cinema", false) and d.get("pista", false):
			SalaCinema.pista(g)
		else:
			for k in 3: g.borrao(Vector2(1.0 + (0.1 + 0.07 * k) * lado, 1.785 + 0.012 * k), 0.34 + 0.05 * k, 0.035 + 0.012 * k, Color(0, 0, 0, 0.5 - 0.12 * k))
			g.em(Vector2(1.0, 1.5), 0.62, -4.0 * lado)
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
	if sala and d.plano in ["dois", "medio", "close", "ombro", "grupo", "geral", "contra"]: Cinema.sombra_de_gente(fundo, marcas, CAIXA, lado if d.plano != "dois" else 0.4 * lado, d.plano not in ["geral", "contra"])
	for q in marcas:
		if q[5] and d.plano in ["geral", "contra"]: sombras.borrao(Vector2(q[1] + 0.03 * lado, q[2] + (Corpo.solas(q[0].f.altura) + 0.02) * q[3]), 0.16, 0.022, Color(0, 0, 0, 0.6))
	if not sombras.corpo.is_empty(): gente.blend_rect(sombras.imagem(w, h, CAIXA, false), tudo, Vector2i.ZERO)
	var vivos := {"luz": d.get("luz", ""), "cabine": d.get("cinema", false) and d.plano != "detalhe", "projetando": d.get("projecao", false) and d.plano == "detalhe"}
	if d.get("vivo", false) and d.plano not in ["detalhe", "vazio"]:
		# Cada pessoa é um recorte independente. As expressões reutilizam só a caixa que muda,
		# sem alocar quatro telas transparentes por figurante.
		vivos.atores = []
		for i in marcas.size():
			var q: Array = marcas[i]
			if not q[6]:
				var rig := Interpretacao.montar(d, q, i, w, c, luz, lado)
				if rig.has(""): vivos.atores.append(rig)
				continue
			var ator := {"papel": q[7], "sombra": q[6], "ritmo": float(q[0].f.semente % 17) / 17.0}
			var folha := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
			_elenco(folha, d, [q], c, luz, lado, "", i)
			var rect := folha.get_used_rect()
			if rect.has_area():
				ator[""] = {"img": folha.get_region(rect), "rect": Rect2(rect)}
				vivos.atores.append(ator)
	else: _elenco(gente, d, marcas, c, luz, lado)
	var fr := Svg.new()
	var perto: bool = d.plano in ["janela", "fresta", "espelho", "carro"]
	# O espelho, a janela e a porta ficam do lado de quem está em foco, não do lado da luz.
	var lm := (1.0 if int(d.foco) % 2 else -1.0) if d.pers.size() > 1 else lado
	if perto: _moldura(fr, d, c, r, lm)
	elif d.plano in ["geral", "contra", "vazio"]: Cenarios.frente(fr, d.set, c, r, lado)
	if d.get("luz", "") == "projetor" and d.plano != "detalhe" and not d.get("cinema", false):
		var o := Vector2(0.02, 1.17)
		fr.forma(Svg.reta(PackedVector2Array([o, Vector2(2, 1.08), Vector2(2, 1.97)])), fr.linear(o, Vector2(2, 1.56), [[0.0, Color(c[2], 0.66)], [1.0, Color(c[2], 0.01)]]))
		fr.borrao(o, 0.47, 0.22, Color(c[2], 0.74))
	if perto and d.pb: fr.troca(func(x: Color) -> Color: return Luz._cinza(x))
	var fre := fr.imagem(w, h, CAIXA, false)
	fre.convert(Image.FORMAT_RGBA8)
	if d.plano == "espelho" and d.pers.size():
		# quem se olha, de costas e fora de foco, na beira da câmera
		var vulto := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
		_elenco(vulto, d, [[marcas[0][0], 1.0 - 0.62 * lm, 1.5, 0.4, 0.0, false, true, marcas[0][7]]], c, luz, lado)
		if w > 200: Luz.desfoca(vulto, 0.014)
		fre.blend_rect(vulto, tudo, Vector2i.ZERO)
	if w > 200 and not perto and not fr.corpo.is_empty(): Luz.desfoca(fre, 0.022)
	var ar: String = {"neve": "neve", "terror": "nevoa", "acao": "brasas", "fantasia": "po", "romance": "luzes", "musical": "luzes", "ficcao": "po", "policial": "nevoa", "historico": "po", "aventura": "po", "drama": "po", "suspense": "nevoa"}.get("neve" if d.fundo == "neve" and d.set == "horizonte" else d.genero, "")
	if d.tipo == "emocao" and d.set == "rua": ar = "chuva"
	if not (d.noite or ar == "neve" or d.semente % 3 == 0) or d.plano == "detalhe": ar = ""
	if d.get("luz", "") == "projetor": ar = "po"
	if d.plano == "janela": ar = ""
	# feixes de sol, que o projetor desenha por cima quando a câmera anda
	vivos.feixe = lado if d.plano in ["contra", "costas", "baixo", "vazio", "longe", "grupo"] and d.semente % 5 < 3 and d.genero not in ["terror"] else 0.0
	if ar != "" and not d.get("vivo", false):
		var a := Svg.new()
		Luz.clima(a, ar, c, r, CAIXA, lado)
		if d.pb: a.troca(func(x: Color) -> Color: return Luz._cinza(x))
		fre.blend_rect(a.imagem(w, h, CAIXA, false), tudo, Vector2i.ZERO)
	return {"fundo": fundo, "gente": gente, "frente": fre}.merged(vivos).merged({"ar": ar} if d.get("vivo", false) else {})


## Desenha e ilumina cada pessoa da cena por cima da folha dada.
static func _elenco(gente: Image, d: Dictionary, marcas: Array, c: Array, luz: String, lado: float, jeito := "", indice := 0) -> void:
	var w := gente.get_width()
	var h := gente.get_height()
	for i in marcas.size():
		var q: Array = marcas[i]
		var g := Svg.new()
		var de_: float = lado if d.plano != "dois" else signf(1.0 - q[1])
		_figura(g, d, q, i + indice, jeito, w, luz, de_)
		if q[6]: g.troca(func(_x: Color) -> Color: return c[0].darkened(0.55))
		elif d.pb: g.troca(func(x: Color) -> Color: return Luz._cinza(x))
		else: g.troca(func(x: Color) -> Color: return x.lerp(x * c[2], 0.3).lerp(c[1], 0.06))
		var im := g.imagem(w, h, Rect2((CAIXA.position - Vector2(q[1], q[2])) / q[3], CAIXA.size / q[3]), false)
		Luz.banha(im, luz if not q[6] else "contra", c, (Vector2(q[1], q[2]) - CAIXA.position) * w * 0.5, q[3] * w * 0.5, de_, d.pb, 0.7 if not q[6] else 0.6)
		if q[6] and d.plano == "ombro" and w > 200: Luz.desfoca(im, 0.012)
		gente.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)


# ---------------------------------------------------------------- planos com moldura

const AR_LIVRE := {"horizonte": "", "rua": "filme_rua", "praia": "filme_mar", "campo": "filme_campo", "castelo": "filme_castelo", "telhado": "filme_cidade", "patio": "filme_campo", "ruinas": "filme_ruinas"}


## Só a natureza ou a cidade, sem o chão do cenário.
static func _paisagem(s: Svg, d: Dictionary, c: Array, w: int) -> void:
	var nome: String = AR_LIVRE.get(d.set, "")
	var v: Array = Paisagem.DE_GENERO.get(d.genero, ["filme_ceu"])
	if nome == "": nome = v[d.semente % v.size()]
	if d.plano == "baixo": nome = ["filme_tempestade", "filme_ceu", "filme_ceu"][d.semente % 3] if d.ext else "filme_fumaca"
	elif d.plano == "carro": nome = "filme_rua" if d.noite or d.set in ["rua", "estacao", "aeroporto"] else "filme_ceu"
	elif d.plano == "longe" and nome in ["filme_rua", "filme_palco", "filme_fumaca", "filme_persiana", "filme_fogo", "filme_espaco"]: nome = ["filme_cidade", "filme_ceu", "filme_deserto"][d.semente % 3]
	Fundos.desenha(s, nome, c, d.semente, {"longe": 1.8, "baixo": 2.2}.get(d.plano, 1.74), clampi(w * 3 / 4, 100, 760))
	if d.plano == "longe":   # a terra onde a pessoa pisa
		var r := RandomNumberGenerator.new()
		r.seed = d.semente
		var p := PackedVector2Array([Vector2(-0.2, 2.2), Vector2(-0.2, 1.83)])
		for i in 9: p.append(Vector2(-0.05 + i * 0.27, 1.8 + r.randf_range(-0.006, 0.008)))
		p.append(Vector2(2.3, 2.2))
		s.forma(Svg.curva(p, true), s.linear(Vector2(0, 1.78), Vector2(0, 2.03), [[0.0, c[0].lerp(c[1], 0.18)], [1.0, c[0].darkened(0.6)]]))


## Tampo de madeira com a luz caindo em cima do objeto.
static func _tampo(s: Svg, d: Dictionary, c: Array, lado: float) -> void:
	s.pinta(Svg.ret(-0.1, 0.8, 2.2, 1.0), Color(c[0].darkened(0.55), 0.62))
	var pau: Color = [Color("4a2f20"), Color("3a3230"), Color("5b4630"), c[0].lerp(c[1], 0.35)][d.semente % 4]
	s.forma(Svg.ret(-0.1, 1.7, 2.2, 0.5), s.linear(Vector2(0, 1.7), Vector2(0, 2.03), [[0.0, pau.darkened(0.25)], [0.2, pau], [1.0, pau.darkened(0.65)]]))
	var r := RandomNumberGenerator.new()
	r.seed = d.semente
	for i in 26:
		var y := 1.71 + pow(r.randf(), 1.5) * 0.32
		var x := r.randf_range(-0.3, 1.7)
		s.traco(Svg.curva(PackedVector2Array([Vector2(x, y), Vector2(x + 0.3, y + 0.004), Vector2(x + r.randf_range(0.4, 0.9), y - 0.003)])), Color(pau.darkened(0.7) if i % 3 else pau.lightened(0.25), 0.35), 0.003 + (y - 1.7) * 0.012)
	s.pinta(Svg.ret(-0.1, 1.698, 2.2, 0.006), Color(pau.lightened(0.5), 0.5))
	s.borrao(Vector2(1.0 - 0.06 * lado, 1.83), 0.95, 0.16, Color(c[2].lerp(c[3], 0.35), 0.5))
	var o := Vector2(1.0 - 0.75 * lado, 0.8)
	s.forma(Svg.reta(PackedVector2Array([o - Vector2(0.06, 0), o + Vector2(0.06, 0), Vector2(1.55, 1.84), Vector2(0.45, 1.84)])), s.linear(o, Vector2(1.0, 1.84), [[0.0, Color(c[2], 0.3)], [1.0, Color(c[2], 0.03)]]))


## O interior do carro atrás de quem viaja: vidro traseiro e encostos.
static func _banco(s: Svg, c: Array) -> void:
	var cor: Color = c[0].darkened(0.62)
	var furo := Svg.curva(PackedVector2Array([Vector2(0.5, 1.2), Vector2(0.62, 1.1), Vector2(1.0, 1.085), Vector2(1.38, 1.1), Vector2(1.5, 1.2), Vector2(1.56, 1.44), Vector2(1.0, 1.47), Vector2(0.44, 1.44)]), true)
	var portas := ""
	for l in [-1.0, 1.0]: portas += " " + Svg.curva(PackedVector2Array([Vector2(1.0 + l * 0.64, 1.18), Vector2(1.0 + l * 0.84, 1.15), Vector2(1.0 + l * 0.98, 1.24), Vector2(1.0 + l * 1.0, 1.55), Vector2(1.0 + l * 0.72, 1.52)]), true)
	s.pinta(Svg.ret(-0.1, 0.8, 2.2, 1.4) + " " + furo + portas, cor, 'fill-rule="evenodd"')
	s.traco(furo, Color(c[2], 0.22), 0.006)
	for l in [-1.0, 1.0]:
		var x: float = 1.0 + l * 0.37
		s.forma(Svg.ret(x - 0.24, 1.5, 0.48, 0.7, 0.1), s.linear(Vector2(x - 0.24, 0), Vector2(x + 0.24, 0), [[0.0, cor.lightened(0.05)], [0.5, cor.lightened(0.14)], [1.0, cor.darkened(0.3)]]))
		s.pinta(Svg.ret(x - 0.12, 1.36, 0.24, 0.15, 0.05), cor.lightened(0.1))


## O que fica entre a câmera e a pessoa: vidro, porta, espelho ou para-brisa.
static func _moldura(s: Svg, d: Dictionary, c: Array, r: RandomNumberGenerator, lado: float) -> void:
	var tudo := Svg.ret(-0.1, 0.8, 2.2, 1.4)
	match d.plano:
		"janela":
			s.forma(tudo, s.linear(Vector2(0, 0.9), Vector2(2, 2.0), [[0.0, Color(c[2], 0.2)], [0.35, Color(c[1], 0.05)], [0.6, Color(c[2], 0.15)], [1.0, Color(c[1], 0.2)]]))
			for i in 9: s.borrao(Vector2(r.randf_range(-0.1, 2.1), r.randf_range(1.0, 2.0)), r.randf_range(0.03, 0.09), r.randf_range(0.03, 0.09), Color(c[3].lerp(c[2], r.randf()), 0.2))
			for i in 150:
				var o := Vector2(r.randf_range(0, 2), r.randf_range(0.95, 2.0))
				var t := 0.003 + 0.011 * pow(r.randf(), 3.0)
				s.pinta(Svg.oval(o, t, t * 1.25), Color(c[0].darkened(0.4), 0.34))
				s.pinta(Svg.oval(o - Vector2(t, t) * 0.24, t * 0.52, t * 0.6), Color(1, 1, 1, 0.62))
			for i in 13:   # filetes que escorrem
				var x := r.randf_range(0.05, 1.95)
				var y := r.randf_range(0.95, 1.5)
				var p := PackedVector2Array()
				for k in 5: p.append(Vector2(x + r.randf_range(-0.012, 0.012), y + k * r.randf_range(0.06, 0.12)))
				s.traco(Svg.curva(p), Color(c[2].lightened(0.4), 0.22), 0.006)
				s.pinta(Svg.oval(p[4], 0.009, 0.014), Color(1, 1, 1, 0.55))
			var pau: Color = c[0].darkened(0.55)
			for x in [1.0 - 0.52 * lado]:
				s.forma(Svg.ret(x - 0.035, 0.8, 0.07, 1.4), s.linear(Vector2(x - 0.035, 0), Vector2(x + 0.035, 0), [[0.0, pau.lightened(0.18)], [0.3, pau], [1.0, pau.darkened(0.4)]]))
			s.pinta(Svg.ret(-0.1, 1.06 if d.semente % 2 else 1.86, 2.2, 0.045), pau)
		"fresta":
			var esq := 0.66 + 0.05 * lado
			var dir := 1.34 + 0.05 * lado
			var porta: Color = c[0].darkened(0.72)
			s.pinta(Svg.ret(-0.2, 0.8, esq + 0.2, 1.4), porta)
			s.pinta(Svg.ret(dir, 0.8, 1.0, 1.4), porta.darkened(0.3))
			for q in [[esq, -1.0], [dir, 1.0]]:
				s.forma(Svg.ret(q[0] - (0.05 if q[1] < 0 else 0.0), 0.8, 0.05, 1.4), s.linear(Vector2(q[0], 0), Vector2(q[0] + 0.05 * q[1], 0), [[0.0, Color(c[2], 0.65)], [0.12, c[1].darkened(0.35)], [1.0, porta]]))
			for i in 2: s.traco(Svg.ret(0.12 if i == 0 else 1.62, 1.1, 0.34, 0.8, 0.01), Color(c[1], 0.13), 0.012)
			s.pinta(Svg.oval(Vector2(dir + 0.12, 1.55), 0.022, 0.022), Color(c[3].darkened(0.3), 0.8))
			s.borrao(Vector2(esq, 1.45), 0.1, 0.55, Color(c[2], 0.14))
		"espelho":
			var o := Vector2(1.0 + 0.27 * lado, 1.44)
			var redondo: bool = d.semente % 2 == 0
			var furo := Svg.oval(o, 0.43, 0.47) if redondo else Svg.ret(o.x - 0.42, 0.99, 0.84, 0.93, 0.02)
			var parede: Color = c[0].lerp(c[1], 0.22).darkened(0.35)
			s.pinta(tudo + " " + furo, parede, 'fill-rule="evenodd"')
			for i in 12: s.pinta(Svg.ret(-0.1 + i * 0.19, 0.8, 0.01, 1.4), Color(c[0], 0.0))
			s.traco(furo, Color(0, 0, 0, 0.5), 0.13)
			var aro: Color = [Color("6b4a22"), Color("4a3a30"), Color("7d6a4a")][d.semente / 2 % 3].lerp(c[3], 0.18)
			s.traco(furo, aro.darkened(0.55), 0.085)
			s.traco(furo, aro.darkened(0.12), 0.05)
			s.traco(furo, aro.lightened(0.45), 0.01)
			if d.set in ["camarim", "espelho"] and not redondo:
				for i in 5:
					for l in [-1.0, 1.0]:
						var p := Vector2(o.x + l * 0.42, 1.05 + i * 0.2)
						s.borrao(p, 0.13, 0.13, Color("ffdf9c", 0.6))
						s.pinta(Svg.oval(p, 0.026, 0.026), Color("fff6dd"))
			s.recorta(furo)
			for q in [[-0.28, 0.13], [0.02, 0.045]]: s.pinta(Svg.reta(PackedVector2Array([o + Vector2(q[0], -0.6), o + Vector2(q[0] + q[1], -0.6), o + Vector2(q[0] + q[1] - 0.36, 0.6), o + Vector2(q[0] - 0.36, 0.6)])), Color(1, 1, 1, 0.07))
			s.fecha()
		"carro":
			var lata: Color = c[0].darkened(0.78)
			var vidro := Svg.curva(PackedVector2Array([Vector2(0.16, 1.1), Vector2(0.5, 1.045), Vector2(1.0, 1.03), Vector2(1.5, 1.045), Vector2(1.84, 1.1), Vector2(1.98, 1.72), Vector2(1.5, 1.77), Vector2(1.0, 1.785), Vector2(0.5, 1.77), Vector2(0.02, 1.72)]), true)
			s.forma(vidro, s.linear(Vector2(0.2, 1.0), Vector2(1.7, 1.8), [[0.0, Color(c[2], 0.26)], [0.3, Color(c[2], 0.02)], [0.5, Color(c[3], 0.12)], [0.62, Color(c[2], 0.0)], [1.0, Color(c[1], 0.2)]]))
			s.recorta(vidro)
			for i in 6: s.borrao(Vector2(r.randf_range(0.1, 1.9), r.randf_range(1.05, 1.35)), r.randf_range(0.05, 0.22), 0.02, Color(c[3].lerp(c[2], r.randf()), 0.28))
			s.fecha()
			s.pinta(tudo + " " + vidro, lata, 'fill-rule="evenodd"')
			s.traco(vidro, Color(c[2], 0.3), 0.007)
			# retrovisor, volante e o capô com o reflexo do céu
			s.pinta(Svg.ret(0.985, 1.0, 0.03, 0.1), lata)
			s.pinta(Svg.ret(0.86, 1.075, 0.28, 0.075, 0.03), lata)
			var v := Vector2(1.36, 1.93)
			s.recorta(Svg.ret(-0.1, 0.8, 2.2, 0.978))
			s.traco(Svg.oval(v, 0.27, 0.23), Color("08080a"), 0.042)
			s.traco(Svg.oval(v - Vector2(0, 0.006), 0.27, 0.23), Color(c[2], 0.25), 0.007)
			s.fecha()
			s.forma(Svg.curva(PackedVector2Array([Vector2(-0.1, 1.9), Vector2(0.4, 1.84), Vector2(1.0, 1.825), Vector2(1.6, 1.84), Vector2(2.1, 1.9), Vector2(2.1, 2.2), Vector2(-0.1, 2.2)]), true), s.linear(Vector2(0, 1.82), Vector2(0, 2.03), [[0.0, c[3].lerp(c[0], 0.35)], [0.12, c[1].darkened(0.3)], [1.0, lata]]))
			s.borrao(Vector2(1.0 - 0.4 * lado, 1.88), 0.5, 0.03, Color(c[2], 0.4))
