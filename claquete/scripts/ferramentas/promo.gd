extends RefCounted
## O trailer do jogo, feito com o próprio jogo. Cada cena é gravada quadro a quadro em um processo; tools/promo.sh junta
## tudo e mixa a trilha.   --tool=cena --o=promo --cena=lote --saida=pasta [--passo=30]   (um quadro a cada tantos, para provar)
##   --tool=cena --o=promo --sons=pasta   grava os instrumentos do jogo em WAV para a trilha
## Só entram pessoas, casas e prêmios inventados: ninguém real aparece numa peça de divulgação.

const FPS := 30.0
const BASE := Vector2(1600, 900)
## nome: [segundos, [[entra, sai, frase, apoio], ...]]
const CENAS := {
	"abre": [5.0, [[0.4, 1.9, "TUDO COMEÇA NUMA SALA ESCURA", ""]]],
	"pessoa": [6.0, [[0.5, 5.8, "CRIE QUEM VOCÊ QUER SER", ""]]],
	"marca": [6.0, []],
	"lote": [8.0, [[0.6, 3.8, "LEVANTE O SEU ESTÚDIO", ""], [4.2, 7.8, "DIA E NOITE, SEM PARAR", ""]]],
	"elenco": [6.0, [[0.3, 2.9, "DESCUBRA QUEM NINGUÉM CONHECE", ""], [3.2, 5.9, "E ACOMPANHE UMA VIDA INTEIRA", ""]]],
	"set": [6.0, [[0.3, 1.9, "LUZ", ""], [2.0, 3.9, "CÂMERA", ""], [4.0, 5.9, "AÇÃO", ""]]],
	"seculo": [10.0, []],
	"capas": [6.0, [[2.2, 5.8, "UM CARTAZ PARA CADA FILME", ""]]],
	"telas": [6.0, []],
	"estreia": [8.0, [[0.6, 5.0, "CHEGUE À NOITE DE ESTREIA", ""]]],
	"premio": [6.0, [[0.4, 3.0, "E AO PALCO", ""]]],
	"fim": [8.0, []]}
const ERAS := [[1926, "mudo"], [1947, "pb"], [1968, "cor"], [1987, "cor"], [2027, "cor"]]
const TELAS := [["escritorio", {"aba": "mesa"}, "COMANDE A MESA"], ["selo", {"aba": "cara"}, "CRIE A SUA MARCA"], ["atelie", {"ver": "gerador"}, "DIVULGUE"], ["estrelato", {}, "REVELE ESTRELAS"], ["rivais", {"aba": "casas"}, "ENFRENTE RIVAIS"], ["escritorio", {"aba": "setores"}, "FAÇA A CASA CRESCER"]]
var jogo
var m: Mundo
var saida := ""
var passo := 1
var camada: CanvasLayer
var letreiro: Control
var frases := []
var t := 0.0
var dur := 0.0
var variante := [1, 2, 3, 3, 3]   ## qual filme cada época mostra; --variante=1,0,2,0,3 experimenta outros
var _r := RandomNumberGenerator.new()


## O trailer em inglês (promo_en.gd) traz a própria lista.
func _cenas() -> Dictionary: return CENAS


func rodar(jogo_: Node, args: Dictionary) -> void:
	jogo = jogo_
	saida = args.get("saida", "/tmp/promo")
	DirAccess.make_dir_recursive_absolute(saida)
	if args.has("sons"):
		DirAccess.make_dir_recursive_absolute(args.sons)
		for n in Som.NOTAS: Som.amostra(n).save_to_wav("%s/%s.wav" % [args.sons, n])
		return
	passo = int(args.get("passo", 1))
	_r.seed = 7
	var nome: String = args.cena
	if args.has("variante"): variante = Array(String(args.variante).split(",")).map(func(x): return int(x))
	dur = _cenas()[nome][0]
	frases = _cenas()[nome][1]
	camada = CanvasLayer.new()
	camada.layer = 50
	jogo.get_tree().root.add_child.call_deferred(camada)   # fora do jogo, que se limpa ao abrir a partida
	letreiro = Control.new()
	letreiro.set_anchors_preset(Control.PRESET_FULL_RECT)
	letreiro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letreiro.draw.connect(_letras)
	camada.add_child(letreiro)
	await call({"set": "_filma"}.get(nome, "_" + nome))


## Partida só com gente inventada nos papéis, na equipe e nos concorrentes.
func _partida(ano := 2027) -> void:
	m = load("res://scripts/ferramentas/cena.gd").partida({"vaga": "promo%d" % ano, "ano0": str(ano), "pais": "US", "porte": "medio", "semanas": "150", "semente": "11"})
	m.estudio.nome = "Blackbird House"
	Fundador.trocar_marca(m, Logotipo.modelo("Era de ouro").merged({"lema": ""}))
	m.estudio.marca.nome = "Blackbird House"
	var todos := Estrelato.inventados(m, false)
	var n := {"F": 0, "M": 0}
	var de := {"F": todos.filter(func(id): return m.pessoa(id).sexo == "F"), "M": todos.filter(func(id): return m.pessoa(id).sexo != "F")}
	var troca := func(id: String) -> String:
		if id == "" or m.novatos.has(id): return id
		var s: String = "F" if m.pessoa(id).get("sexo", "M") == "F" else "M"
		n[s] += 1
		return de[s][n[s] % de[s].size()]
	for f in m.filmes.values():
		for p in f.papeis: p.ator = troca.call(p.ator)
		for c in f.equipe: f.equipe[c].id = troca.call(f.equipe[c].id)
		f.autor = troca.call(f.get("autor", ""))
		f.capa = {}
		f.marca = m.estudio.marca.duplicate(true)
	for c in Concorrentes.casas(m): c.nome = c.nome.replace("Coppola", "Marlowe").replace("Singer", "Harbor")   # sobrenome de cineasta real sai da peça
	m.noticias.clear()
	m.pendencias.clear()
	jogo.m = m


func _espera(quadros := 4) -> void:
	RenderingServer.render_loop_enabled = false
	for i in quadros: await jogo.get_tree().process_frame
	while Fabrica.ocupada(): await jogo.get_tree().process_frame
	for i in 3: await jogo.get_tree().process_frame
	RenderingServer.render_loop_enabled = true


## Grava a cena: move(t) posiciona tudo; o relógio do motor anda 1/30 por quadro graças ao --fixed-fps.
func _grava(move: Callable, de := 0.0, ate := -1.0) -> void:
	if ate < 0.0: ate = dur
	var total := roundi(ate * FPS)
	for i in range(roundi(de * FPS), total):
		t = i / FPS
		if passo > 1 and i % passo: 
			RenderingServer.render_loop_enabled = false   # só com --fixed-fps e sem partículas de GPU
			if passo < 1000: move.call(t); await jogo.get_tree().process_frame
			continue
		RenderingServer.render_loop_enabled = true
		move.call(t)
		letreiro.queue_redraw()
		await RenderingServer.frame_post_draw
		var im: Image = jogo.get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.save_jpg("%s/%05d.jpg" % [saida, i], 0.94)


func _tela(fn: Callable) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.size = BASE
	c.draw.connect(fn.bind(c))
	jogo.add_child(c)
	return c


# ---------------------------------------------------------------- letreiros

func _letras() -> void:
	for q in frases:
		if t < q[0] or t > q[1]: continue
		frase(letreiro, q[2], t - q[0], q[1] - t)


## Frase de trailer: letras claras que se afastam devagar, com sombra larga por baixo.
static func frase(c: Control, txt: String, entrou: float, falta: float, y := 772.0, tam := 86, cor := Color("fff4dc")) -> void:
	var a := smoothstep(0.0, 0.28, entrou) * smoothstep(0.0, 0.22, falta)
	var f := Letras.fonte("LeagueGothic")
	var esp := 9.0 + entrou * 1.6
	var w := 0.0
	for l in txt: w += f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + esp
	var g := PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.82 * a), Color(0, 0, 0, 0.82 * a)])
	c.draw_polygon(PackedVector2Array([Vector2(0, y - tam * 2.6), Vector2(BASE.x, y - tam * 2.6), Vector2(BASE.x, BASE.y), Vector2(0, BASE.y)]), g)
	var x := (BASE.x - w + esp) * 0.5
	c.draw_rect(Rect2(BASE.x * 0.5 - 46 * a, y + 30, 92 * a, 4), Color(1, 0.76, 0.24, a))
	for i in txt.length():
		var al := a * smoothstep(0.0, 0.2, entrou - i * 0.012)
		c.draw_string(f, Vector2(x + 3, y + 4), txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.6 * al))
		c.draw_string(f, Vector2(x, y), txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(cor, al))
		x += f.get_string_size(txt[i], HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x + esp


func _clarao(c: Control, o: Vector2, raio: float, cor: Color) -> void:
	for i in 14: c.draw_circle(o, raio * (1.0 - i / 14.0), Color(cor, cor.a / 14.0))


# ---------------------------------------------------------------- cenas

## Sala escura, o facho do projetor acende e a contagem corre.
func _abre() -> void:
	var fo := Letras.fonte("LeagueGothic")
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("040507"))
		if t < 2.0:
			var a := smoothstep(0.1, 1.2, t) * (0.9 + 0.1 * sin(t * 71.0))
			var o := Vector2(1690, -60)
			for i in 9: c.draw_polygon(PackedVector2Array([o, Vector2(-120, 150 + i * 14), Vector2(-120, 900 - i * 34)]), PackedColorArray([Color(1, 0.93, 0.78, 0.075 * a), Color(1, 0.93, 0.78, 0.0), Color(1, 0.93, 0.78, 0.0)]))
			_clarao(c, o + Vector2(-70, 60), 260, Color(1, 0.95, 0.82, 0.75 * a))
			for i in 150:
				var h := hash(i * 77)
				var k := fposmod((h % 1000) / 1000.0 + t * (0.01 + (h / 1000 % 10) * 0.004), 1.0)
				var p := o.lerp(Vector2(-100, 200 + (h / 7 % 620) + sin(t * 1.3 + h) * 16), k)
				c.draw_circle(p, 1.0 + (h / 31 % 3) * 0.8, Color(1, 0.95, 0.85, 0.5 * a * sin(PI * k)))
			return
		var s := t - 2.0
		var n := 3 - int(s)
		var u := fposmod(s, 1.0)
		var tr := Vector2((hash(int(t * 24)) % 7) - 3, (hash(int(t * 24) + 9) % 7) - 3)
		_guia(c, str(n), u, tr)
		if u < 0.07: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, 0.5)))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## A folha da contagem: círculos, cruz, ponteiro e o número.
func _guia(c: Control, txt: String, u: float, tr: Vector2) -> void:
	var fo := Letras.fonte("LeagueGothic")
	c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("cfc6b2"))
	var m0 := BASE * 0.5 + tr
	var pts := PackedVector2Array([m0])
	for i in 49:
		var g := -PI / 2 + TAU * u * i / 48.0
		pts.append(m0 + Vector2(cos(g), sin(g)) * 1100)
	if u > 0.02: c.draw_colored_polygon(pts, Color("a89e8a"))
	c.draw_line(Vector2(0, m0.y), Vector2(1600, m0.y), Color("2a2622"), 4)
	c.draw_line(Vector2(m0.x, 0), Vector2(m0.x, 900), Color("2a2622"), 4)
	for q in [310.0, 350.0]: c.draw_arc(m0, q, 0, TAU, 90, Color("f8f2e2"), 9, true)
	var w := fo.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 560).x
	c.draw_string(fo, m0 + Vector2(-w / 2, 205), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 560, Color("1d1a18"))
	for i in 26:   # poeira e riscos da película
		var h := hash([i, int(t * 24)])
		c.draw_circle(Vector2(h % 1600, h / 1600 % 900), 1.0 + h % 4, Color(0.1, 0.08, 0.06, 0.55))
	c.draw_line(Vector2(210 + tr.x * 9, 0), Vector2(214 + tr.x * 9, 900), Color(1, 1, 1, 0.35), 2)
	var pr := Color(0, 0, 0, 0.62)
	for q in [[Rect2(0, 0, 420, 900), true, false], [Rect2(1180, 0, 420, 900), true, true], [Rect2(0, 0, 1600, 200), false, false], [Rect2(0, 700, 1600, 200), false, true]]:
		var a: Color = Color(pr, 0) if q[2] else pr
		var b: Color = pr if q[2] else Color(pr, 0)
		var z: Rect2 = q[0]
		c.draw_polygon(PackedVector2Array([z.position, Vector2(z.end.x, z.position.y), z.end, Vector2(z.position.x, z.end.y)]), PackedColorArray([a, b, b, a] if q[1] else [a, a, b, b]))


## O mesmo rosto em doze vidas, uma por tempo da música.
func _pessoa() -> void:
	var tx := []
	for i in Visual.MODELOS.size():
		var x: Array = Visual.MODELOS[i]
		var dado := RandomNumberGenerator.new()
		dado.seed = 50 + i
		var base := Sorteio.fundador(dado, ["US", "BR", "KR", "NG", "IN", "FR", "MX", "JP", "EG", "IT", "ZA", "US"][i], 2027)
		var v := Visual.modelo(base, x, 2027)
		tx.append([Fabrica.busto(v.ficha, {"idade": base.idade, "roupa": v.roupa, "expr": x[4].expr}, 960, 1200, "retrato"), x[0]])
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0c0e14"))
		var k := t / 0.5
		var pos := floorf(k) + smoothstep(0.0, 0.34, fposmod(k, 1.0))
		var puxa := 1.0 + t * 0.012
		for d: int in [3, 2, 1, 0]:
			for lado: int in [-1, 1]:
				if d == 0 and lado > 0: continue
				var i := int(roundf(pos)) + d * lado
				var q: Array = tx[posmod(i, tx.size())]
				var af := i - pos
				var e := lerpf(1.0, 0.72, clampf(absf(af), 0, 1)) * puxa
				var h := 860.0 * e
				var w := h * 0.8
				var o := Vector2(800 + af * 590.0 * puxa - w / 2, 420 - h / 2)
				var luz := lerpf(1.0, 0.34, clampf(absf(af), 0, 1))
				c.draw_rect(Rect2(o - Vector2(8, 8), Vector2(w + 16, h + 16)), Color("f3e3c3") * Color(luz, luz, luz))
				c.draw_texture_rect(q[0], Rect2(o, Vector2(w, h)), false, Color(luz, luz, luz)))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## Seis aberturas de estúdio, uma por segundo, já no instante em que o nome acende.
func _marca() -> void:
	var v := []
	for x in [["Era de ouro", "Echo Park Pictures", "holofotes"], ["Terror", "Blackbird House", "relampago"], ["Desenho animado", "Balão Azul", "recortes"], ["Superprodução", "Saturn Road", "forja"], ["Romance", "Rosa & Filhos", "cortina"], ["Néon da madrugada", "Night Shift Films", "neon"]]:
		var a := Abertura.nova(Logotipo.modelo(x[0]).merged({"nome": x[1], "lema": "", "abertura": x[2]}, true), false)
		a.fim_preto = false
		a.tocando = false
		jogo.add_child(a)
		a.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.append(a)
	var c := _tela(func(c: Control):
		var i := mini(int(t), v.size() - 1)
		if t - i < 0.12 and i > 0: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, 0.7 * (1.0 - (t - i) / 0.12)))
		frase(c, ["A SUA MARCA", "O SEU GOSTO", "AS SUAS CORES", "O SEU NOME", "O SEU JEITO", "NA ABERTURA DE CADA FILME"][i], t - i, i + 1.1 - t if i < 5 else 6.2 - t, 812, 66))
	await _espera(20)
	await _grava(func(s: float):
		for k in v.size():
			v[k].visible = k == mini(int(s), v.size() - 1)
			if v[k].visible: v[k].quadro(2.3 + (s - k) * 2.2)
		c.queue_redraw())


func _lote() -> void:
	await _partida()
	var c := Lote.new()
	jogo.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.monta(m)
	c.zoom_max = 3.0
	c.define_hora(10.0)
	await _espera(60)
	await _grava(func(s: float):
		var u := smoothstep(0.0, 1.0, s / dur)
		c.define_hora(lerpf(13.0, 22.5, smoothstep(0.25, 0.8, s / dur)))
		c.centra(CenaIso.tela(lerpf(52, 66, u), lerpf(62, 46, u)), lerpf(1.55, 0.82, u), true))


## Parede de rostos inventados; um deles ganha a luz e envelhece diante da câmera.
func _elenco() -> void:
	await _partida()
	var ids := Estrelato.inventados(m)
	ids.sort_custom(func(a, b): return hash(a) < hash(b))
	ids = ids.slice(0, 45)
	var tx := []
	for id in ids:
		var q := m.pessoa(id)
		tx.append(Fabrica.busto(Figurino.ficticia(q, 2027), {"idade": Elenco.idade(m, id), "roupa": ["camisa", "blazer", "vestido", "camiseta"][hash(id) % 4] if q.sexo == "F" else ["camisa", "blazer", "camiseta"][hash(id) % 3], "expr": ["sorriso", "neutro", "charme", "serio"][hash(id) % 4]}, 360, 440, "retrato"))
	var el: String = ids[22]
	var fi := Figurino.ficticia(m.pessoa(el), 2027)
	var vida := []
	for a in 13: vida.append(Fabrica.busto(fi, {"idade": 24 + a * 4.5, "roupa": ["camiseta", "camisa", "blazer", "vestido" if m.pessoa(el).sexo == "F" else "blazer"][mini(a / 3, 3)], "expr": "charme" if a % 2 else "sorriso"}, 960, 1170, "retrato"))
	var fo := Letras.fonte("LeagueGothic")
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0b0d12"))
		if t < 3.0:
			var z := lerpf(0.92, 1.0, t / 3.0) if t < 2.4 else lerpf(0.985, 4.4, pow((t - 2.4) / 0.6, 2.4))
			var aceso := smoothstep(1.3, 1.9, t)
			for i in tx.size():
				var p := Vector2(i % 9 - 4, i / 9 - 2) * Vector2(192, 232)
				p.x += (-1.0 if (i / 9) % 2 else 1.0) * (18.0 - t * 12.0) * (1.0 - smoothstep(1.6, 2.4, t))
				var r := Rect2(Vector2(800, 430) + (p - Vector2(90, 110)) * z, Vector2(180, 220) * z)
				var l := 1.0 if i == 22 else lerpf(0.78, 0.2, aceso)
				l *= smoothstep(0.0, 0.25, t - (hash(i) % 9) * 0.06)
				if i == 22: c.draw_rect(r.grow(5.0 * aceso * z), Color(1, 0.78, 0.28, aceso))
				c.draw_texture_rect(tx[i], r, false, Color(l, l, l))
			return
		var s := clampf((t - 3.0) / 2.7, 0.0, 1.0) * (vida.size() - 1)
		var k := int(s)
		var u := smoothstep(0.45, 1.0, s - k)
		var h := 900.0 * (1.0 + (t - 3.0) * 0.02)
		var r := Rect2(800 - h * 0.41, 0, h * 0.82, h)
		c.draw_texture_rect(vida[k], r, false)
		if k + 1 < vida.size(): c.draw_texture_rect(vida[k + 1], r, false, Color(1, 1, 1, u))
		var idade := "%d anos" % int(24 + s * 4.5)
		c.draw_string(fo, Vector2(1250, 180), idade, HORIZONTAL_ALIGNMENT_LEFT, -1, 92, Color("ffc94a"))
		c.draw_string(fo, Vector2(1250, 236), m.pessoa(el).nome, HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color("f3e3c3")))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


func _filma() -> void:
	await _partida()
	var fs: Array = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.cenas.is_empty() and x.papeis[0].ator != "")
	var f: Dictionary = fs[-1]
	f.fase = "filmagem"
	f.cenas[0].merge({"set": "bar", "ext": false, "noite": true, "filmada": -1, "abordagem": "grandioso"}, true)
	var c := SetIso.novo(jogo, f, 0)
	jogo.add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c._aviso.get_parent().get_parent().visible = false
	await _espera(40)
	c._proximo() if c.estado < 0 else null
	while c.estado != 1: c._proximo()
	c.falta = 2.2
	c.zoom_max = 6.0
	await _grava(func(s: float):
		var u := smoothstep(0.0, 1.0, s / dur)
		c.centra(CenaIso.tela(lerpf(12.0, 9.6, u), lerpf(11.0, 8.6, u), 1.5), lerpf(3.5, 5.4, u), true))


## O mesmo motor de cinema em cinco épocas, com a película de cada uma.
func _seculo(eras := ERAS) -> void:
	var passos := []
	for i in eras.size():
		var e: Array = eras[i]
		await _partida()
		var fs: Array = m.filmes.values().filter(func(x): return x.estudio == "jogador" and Trailer.pode(x))
		fs.sort_custom(func(a, b): return hash(a.id) < hash(b.id))
		var f: Dictionary = fs[(i + variante[i] * 3) % fs.size()]
		f.genero = ["romance", "policial", "aventura", "terror", "ficcao"][i]
		f.epoca = "atual"
		f.formato = e[1]
		m.semana = (e[0] - m.ano0) * 52 + 10
		var tr := Trailer.montar(m, f, {"seg": 60, "semente": 3 + i + variante[i] * 10, "revela": 2})
		var cs: Array = tr.cortes.filter(func(c): return c.t == "quadro" and c.cena >= 0 and c.txt == "")
		var ponto := []
		for ordem in [["geral", "longe", "contra", "grupo", "dois"], ["dois", "close", "medio", "ombro", "baixo"]]:
			for x in ordem:
				var bons := cs.filter(func(c): return c.plano == x and c not in ponto)
				if bons: ponto.append(bons[0])
				if bons: break
		for c in ponto: c.merge({"dur": 1.0, "trans": "corte", "txt": "", "legenda": "", "som": ""}, true)
		tr.merge({"cortes": ponto, "ano": e[0], "formato": e[1]}, true)
		tr.erase("genero")
		var x := TocaTrailer.novo(m, f, tr, {"cheio": true})
		x.tudo = true
		jogo.add_child(x)
		x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		x._barra.visible = false
		while not x.pronto: await jogo.get_tree().process_frame
		x.set_process(false)
		x.visible = false
		passos.append(x)
	var fo := Letras.fonte("LeagueGothic")
	var c := _tela(func(c: Control):
		var i := mini(int(t / 2.0), eras.size() - 1)
		var s := t - i * 2.0
		if s < 0.1: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, 0.8 * (1.0 - s / 0.1)))
		var y := 868.0 if i < 2 else 838.0
		var tam := 210
		var txt := str(eras[i][0])
		var a := smoothstep(0.0, 0.15, s)
		c.draw_string(fo, Vector2(66, y + 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.7 * a))
		c.draw_string(fo, Vector2(60, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(1, 0.79, 0.29, a))
		if eras[i].size() > 2: _legenda(c, eras[i][2], s)
		elif i == 4: frase(c, "UM SÉCULO DE CINEMA", s, 2.3 - s, 812, 80))
	await _grava(func(s: float):
		var i := mini(int(s / 2.0), eras.size() - 1)
		for k in passos.size(): passos[k].visible = k == i
		passos[i].t = clampf(s - i * 2.0, 0.01, 1.98)
		passos[i].tocando = false
		passos[i]._process(0.0)
		c.queue_redraw())


func _legenda(_c: Control, _txt: String, _s: float) -> void: pass


## Três cartazes na cara, depois a parede inteira.
func _capas() -> void:
	await _partida()
	var gs := ["terror", "aventura", "drama", "ficcao", "romance", "policial", "comedia", "fantasia", "suspense", "acao", "historico", "musical"]
	var anos := [1927, 1938, 1949, 1955, 1964, 1972, 1979, 1986, 1994, 2003, 2015, 2027]
	var r := RandomNumberGenerator.new()
	r.seed = 21
	var tx := []
	var grandes := []
	var usados := {}
	for i in 98:
		var titulo := ""
		for k in 20:
			titulo = Nomes.titulo(r, {"genero": gs[i % gs.size()]}, anos[(i * 5) % anos.size()])
			if not usados.has(titulo) and not "Silvio" in titulo: break
		usados[titulo] = true
		var d := Cartaz.avulsa(m, {"titulo": titulo, "genero": gs[i % gs.size()], "ano": anos[(i * 5) % anos.size()], "iso": ["US", "BR", "KR", "FR", "JP", "IN"][i % 6], "semente": 900 + i})
		var e := Cartaz.sugerir(d, 900 + i)
		tx.append(Capa.textura(e, 260))
		if i in [45, 53, 24]: grandes.append(Capa.textura(e, 760))
	var c := _tela(func(c: Control):
		c.draw_rect(Rect2(Vector2.ZERO, BASE), Color("0b0d12"))
		if t < 1.5:
			var i := int(t / 0.5)
			var s := t - i * 0.5
			var h := 1010.0 * (1.0 + s * 0.12)
			var x: Texture2D = grandes[i]
			c.draw_texture_rect(tx[[45, 53, 24][i]], Rect2(-300, -900, 2200, 3300), false, Color(0.22, 0.22, 0.25))
			c.draw_texture_rect(x, Rect2(800 - h * 0.337, 450 - h * 0.5, h * 0.675, h), false)
			if s < 0.07: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 1, 1, 0.55 * (1.0 - s / 0.07)))
			return
		var u := 1.0 - pow(1.0 - clampf((t - 1.5) / 2.2, 0, 1), 3.0)
		var z := lerpf(5.2, 1.0, u) - (t - 1.5) * 0.02
		c.draw_set_transform(Vector2(800, 430), lerpf(-0.12, -0.055, u), Vector2.ONE * z)
		for i in tx.size():
			var p := Vector2(i % 14 - 6.5, i / 14 - 3) * Vector2(150, 220)
			p.y += (10.0 if (i % 14) % 2 else -10.0) * (t - 1.5)
			c.draw_texture_rect(tx[i], Rect2(p - Vector2(69, 102), Vector2(138, 204)), false)
		c.draw_set_transform(Vector2.ZERO))
	await _espera()
	await _grava(func(_t): c.queue_redraw())


## Telas de verdade, uma por segundo.
func _telas() -> void:
	await _partida()
	jogo.iniciar(m)
	jogo.define_veloc(0)
	jogo.pivot_offset = Vector2(800, 430)
	m.estudio.caixa = 400.0
	Selo.fundar(m, "autor")
	for f in m.lancados().slice(-4): Selo.encerrou(m, f)
	m.estudio.selo.amor = 82.0
	for x in ["Blackbird House lota as salas pelo segundo ano seguido.", "O estúdio abre um palco novo na avenida.", "A equipe da casa começa a filmar no mês que vem."]: m.noticia("estudio", x)
	for k in Banco.mercado.departamentos: m.estudio.deps[k] = 4
	for i in TELAS.size():
		var x: Array = TELAS[i]
		frases = [[i + 0.0, i + 1.02, x[2], ""]]
		jogo.scale = Vector2.ONE
		jogo.estado(x[0]).merge(x[1], true)
		jogo._abre(x[0])
		if i == 1: OficinaMarca.abrir(jogo, func(_d): pass)
		await _espera(20)
		await _grava(func(s: float): jogo.scale = Vector2.ONE * (1.0 + (s - i) * 0.07), i, i + 1)
		jogo._fecha_camada()


func _sem_painel(n: Noite) -> void:
	for x in n.get_children(): if x is PanelContainer: x.visible = false


func _estreia() -> void:
	await _partida()
	var fs: Array = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.get("semanas_bil", []).is_empty())
	var f: Dictionary = fs[-1]
	f.hype = 96.0
	for p in f.papeis: if m.novatos.has(p.ator): m.novatos[p.ator].fama = 88.0
	jogo.iniciar(m)
	m.pendencias = [{"tipo": "estreia", "filme": f.id, "titulo": "", "texto": "", "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]}]
	jogo.atualizar()
	var n: NoiteEstreia = jogo.camada.get_child(0)
	_sem_painel(n)
	n.falta = 1e9
	await _espera(30)
	var fez := [false, false, false]
	n.segue()
	n.falta = 1e9
	await _grava(func(s: float):
		var u := smoothstep(0.0, 1.0, s / dur)
		n.cena.zoom_max = 3.0
		n.cena.centra(CenaIso.tela(lerpf(18.0, 20.2, u), lerpf(13.0, 18.6, u), lerpf(5.4, 1.2, u)), lerpf(1.25, 2.9, u), true)
		for k in 3:
			if not fez[k] and s >= [1.0, 2.9, 4.6][k]:
				fez[k] = true
				n.segue()
				n.falta = 1e9)


func _premio() -> void:
	await _partida()
	jogo.iniciar(m)
	var f: Dictionary = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.get("semanas_bil", []).is_empty())[-1]
	var c := {"cat": "filme", "nome": "Melhor filme", "meu": true, "mudou": false, "no_lugar": "", "vence": f.id, "pessoa": "", "indicados": [{"obra": f.id, "pessoa": "", "titulo": f.titulo, "nota": 90.0, "meu": true, "real": false}]}
	var q := {"nome": "Noite do Refletor", "cerimonia": "promo", "ano": m.ano(), "festival": false, "cats": [c]}
	m.premiacoes.push_front(q)
	m.pendencias = [{"tipo": "festa", "titulo": q.nome, "texto": "", "cerimonia": q.cerimonia, "ano": q.ano, "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]}]
	jogo.atualizar()
	var n: NoiteGala = jogo.camada.get_child(0)
	_sem_painel(n)
	n.falta = 1e9
	n._indicados(c)
	await _espera(30)
	n._envelope(c)
	var fez := [false]
	await _grava(func(s: float):
		var u := smoothstep(0.0, 1.0, s / dur)
		n.cena.zoom_max = 3.0
		n.cena.centra(CenaIso.tela(lerpf(16.0, 15.6, u), lerpf(12.5, 6.6, u), lerpf(1.4, 3.4, u)), lerpf(1.36, 2.7, u), true)
		if not fez[0] and s >= 1.0:
			fez[0] = true
			n._vence(c)
			n.brilho.confete(Vector2(800, 30), 200))


func _fim() -> void:
	var logo: Texture2D = load("res://assets/marca/logo.png")
	var fo := Letras.fonte("LeagueGothic")
	var li := Letras.fonte("LibreFranklin:wght=600")
	var c := _tela(func(c: Control):
		var fundo := Color("11151f")
		c.draw_rect(Rect2(Vector2.ZERO, BASE), fundo)
		var a := smoothstep(0.0, 0.5, t)
		for k in 7:   # fachos que varrem o céu por trás do nome
			var ang := -PI / 2 + (k - 3) * 0.33 + sin(t * 0.55 + k * 1.7) * 0.2
			var o := Vector2(800 + (k - 3) * 150, 960)
			for j in 5:
				var w := 0.02 + j * 0.018
				c.draw_polygon(PackedVector2Array([o, o + Vector2(cos(ang - w), sin(ang - w)) * 1250, o + Vector2(cos(ang + w), sin(ang + w)) * 1250]), PackedColorArray([Color(1, 0.85, 0.55, 0.075 * a), Color(1, 0.85, 0.55, 0), Color(1, 0.85, 0.55, 0)]))
		_clarao(c, Vector2(1010, 330), 620, Color(1, 0.72, 0.3, 0.32 * a))
		for i in 70:
			var h := hash(i * 131)
			var p := Vector2(h % 1600, fposmod(900 - (h / 1600 % 900) - t * (12 + h % 30), 900))
			c.draw_circle(p, 1.0 + h % 3, Color(1, 0.86, 0.55, 0.4 * a * (0.5 + 0.5 * sin(t * 2 + h))))
		var e := 1.0 + 1.5 * pow(1.0 - clampf(t / 0.3, 0, 1), 3.0) + t * 0.006
		var w := 1130.0 * e
		var r := Rect2(800 - w / 2, 372 - w * logo.get_height() / logo.get_width() / 2, w, w * logo.get_height() / logo.get_width())
		if t < 0.3: for i in 4: c.draw_texture_rect(logo, r.grow(30 * i * (1.0 - t / 0.3)), false, Color(1, 1, 1, 0.12))
		c.draw_texture_rect(logo, r, false, Color(1, 1, 1, smoothstep(0.0, 0.15, t)))
		if t < 0.55: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(1, 0.96, 0.86, 0.85 * smoothstep(0.55, 0.22, t) * smoothstep(0.1, 0.2, t)))
		var s := smoothstep(1.4, 2.0, t)
		var txt := "O SIMULADOR DO MUNDO DO CINEMA"
		var x := 800 - fo.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 62).x / 2
		c.draw_string(fo, Vector2(x, 700 + 14 * (1.0 - s)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, Color(1, 0.96, 0.86, s))
		s = smoothstep(2.4, 3.0, t)
		txt = "Imagens feitas dentro do jogo  ·  PC"
		x = 800 - li.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x / 2
		c.draw_string(li, Vector2(x, 762), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color(0.72, 0.78, 0.86, s))
		if t > 6.8: c.draw_rect(Rect2(Vector2.ZERO, BASE), Color(0, 0, 0, smoothstep(6.8, 7.8, t))))
	await _espera()
	await _grava(func(_t): c.queue_redraw())
