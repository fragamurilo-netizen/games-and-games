extends "res://scripts/ferramentas/promo_en.gd"
## Telas do celular em movimento, para os vídeos verticais: --celular --tool=cena --o=promo --cel --cena=capas --saida=pasta
## Cada cena é uma tela de verdade; o dedo desenhado mostra onde o jogador toca.

const CLIPES := {"casa": 6.0, "capas": 9.0, "elenco": 5.0, "marca": 6.0, "lugares": 5.0, "aberto": 5.0, "estreia": 7.0, "filmes": 4.0, "titulos": 4.5}
var toques := []      ## [quando, x, y] em pontos de desenho
var acoes := []       ## [quando, Callable, feito]


func _cenas() -> Dictionary:
	var d := {}
	for k in CLIPES: d[k] = [CLIPES[k], []]
	return d


func _espera(quadros := 4) -> void:
	await super._espera(quadros)
	await jogo.get_tree().create_timer(0.3).timeout


func _letras() -> void:
	for q in toques:
		var s: float = t - q[0]
		if s < -0.25 or s > 0.4: continue
		var a := smoothstep(-0.25, -0.05, s) * (1.0 - smoothstep(0.12, 0.4, s))
		var r := 19.0 - 5.0 * smoothstep(-0.1, 0.0, s) + 20.0 * smoothstep(0.02, 0.4, s)
		letreiro.draw_circle(Vector2(q[1], q[2]), r, Color(1, 1, 1, 0.38 * a))
		letreiro.draw_arc(Vector2(q[1], q[2]), r, 0, TAU, 40, Color(1, 1, 1, 0.9 * a), 2.5, true)


func _abre_jogo() -> void:
	await _partida()
	m.estudio.caixa = 48.6
	jogo.iniciar(m)
	jogo.define_veloc(0)


func _roda(move := Callable()) -> void:
	await _grava(func(s: float):
		if move.is_valid(): move.call(s)
		for a in acoes:
			if not a[2] and s >= a[0]:
				a[2] = true
				a[1].call())


func _rolos(raiz: Node) -> Array:
	return raiz.find_children("*", "ScrollContainer", true, false).filter(func(x): return x.is_visible_in_tree() and x.get_v_scroll_bar().max_value > x.size.y + 40.0)


func _desliza(raiz: Node, s: float, de: float, ate: float, quanto: float) -> void:
	var u := smoothstep(de, ate, s)
	if u <= 0.0: return
	for r in _rolos(raiz): r.scroll_vertical = int(quanto * u)


func _casa() -> void:
	await _abre_jogo()
	await _espera(40)
	await _roda(func(s: float): jogo.lote.define_hora(lerpf(13.0, 22.0, smoothstep(0.1, 0.8, s / dur))))


func _capas() -> void:
	await _abre_jogo()
	jogo.estado("atelie").merge({"ver": "gerador"}, true)
	jogo._abre("atelie")
	await _espera(60)
	var ger: Node = jogo.tela_no.find_children("*", "GeradorCapas", true, false)[0]
	toques = [[3.4, 206, 700]]
	acoes = [[3.4, func(): ger._gera(), false]]
	await _roda(func(s: float):
		if s < 3.2: _desliza(jogo._pagina, s, 0.4, 3.0, 900)
		elif s > 5.0: _desliza(jogo._pagina, s, 5.2, 8.8, 1300)
		elif s > 3.4: for r in _rolos(jogo._pagina): r.scroll_vertical = 0)


func _elenco() -> void:
	await _abre_jogo()
	jogo.estado("elenco").merge({"oficio": "camarim"}, true)
	jogo._abre("elenco")
	await _espera(60)
	await _roda(func(s: float): _desliza(jogo._pagina, s, 0.3, 4.8, 1900))


func _marca() -> void:
	await _abre_jogo()
	jogo._abre("selo")
	OficinaMarca.abrir(jogo, func(_d): pass)
	await _espera(60)
	var o: OficinaMarca = jogo.find_children("*", "OficinaMarca", true, false)[0]
	for i in 4:
		toques.append([0.9 + i * 1.3, [293, 293, 117, 117][i], [630, 780, 780, 630][i]])
		acoes.append([0.9 + i * 1.3, func(): _veste(o, i), false])
	await _roda()


func _veste(o: OficinaMarca, i: int) -> void:
	var x: Dictionary = Logotipo.modelo(Logotipo.MODELOS[[1, 3, 2, 0][i]][0])
	for k in ["nome", "lema", "desde", "cena", "pais"]: x.erase(k)
	Marca.vestir(o.d, x)
	o._tocou(true)
	o._monta()


func _lugares() -> void:
	await _abre_jogo()
	jogo.estado("viagens").merge({"aba": "locacoes"}, true)
	jogo._abre("viagens")
	await _espera(60)
	await _roda(func(s: float): _desliza(jogo._pagina, s, 0.6, 4.8, 1500))


func _filmes() -> void:
	await _abre_jogo()
	jogo._abre("filmes")
	await _espera(60)
	await _roda(func(s: float): _desliza(jogo._pagina, s, 0.5, 3.8, 700))


func _titulos() -> void:
	await _abre_jogo()
	jogo.estado("roteiros").merge({"aba": "encomenda"}, true)
	jogo._abre("roteiros")
	var ds := m.meus("desenvolvimento")
	var f: Dictionary = ds[0] if ds else m.comprar_roteiro(m.roteiros[0].id)
	Caderno.titulos(jogo, f, f.titulo, func(_t): pass)
	await _espera(40)
	var b: Array = jogo.camada.find_children("*", "Button", true, false).filter(func(x): return x.is_visible_in_tree() and "outra" in x.text.to_lower() or "another" in x.text.to_lower())
	print("botões ", b.map(func(x): return x.text))
	for i in 3 if b else 0:
		toques.append([0.8 + i * 1.2, b[0].get_global_rect().get_center().x, b[0].get_global_rect().get_center().y])
		acoes.append([0.8 + i * 1.2, func():
			for x in jogo.camada.find_children("*", "Button", true, false):
				if x.is_visible_in_tree() and ("outra" in x.text.to_lower() or "another" in x.text.to_lower()):
					x.pressed.emit()
					break, false])
	await _roda()


func _aberto() -> void:
	await _abre_jogo()
	var r := Roteiro.criar(m, {"genero": "drama"})
	r.preco = 0.0
	m.roteiros.append(r)
	var f := m.comprar_roteiro(r.id)
	f.titulo = "THE LONG LUNCH"
	var n := NoiteTeste.new()
	jogo.noite(n, {"filme": f.id, "cargo": "p0", "ids": Olheiros.teste_aberto(m, f, "p0")})
	for i in 2: n.segue()
	n.falta = 1e9
	await _espera(60)
	toques = [[2.6, 105, 846]]
	acoes = [[2.6, func(): n.segue(); n.falta = 1e9, false]]
	await _roda()


func _estreia() -> void:
	await _abre_jogo()
	var f: Dictionary = m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.get("semanas_bil", []).is_empty())[-1]
	f.hype = 96.0
	m.pendencias = [{"tipo": "estreia", "filme": f.id, "titulo": "", "texto": "", "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]}]
	jogo.atualizar()
	var n: NoiteEstreia = jogo.camada.get_child(0)
	n.falta = 1e9
	await _espera(30)
	for x in [0.6, 2.0, 3.2, 4.4, 5.6]: acoes.append([x, func(): n.segue(); n.falta = 1e9, false])
	await _roda()
