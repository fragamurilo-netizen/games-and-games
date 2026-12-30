class_name SetIso
extends CenaIso
## O set de filmagem ao vivo: o cenário da cena, o elenco contratado com o figurino do papel, a direção e a equipe com o
## equipamento da época. Roda em tomadas (preparar, claquete, ação, corta). Só mostra; nada aqui muda a partida.

const O := CenarioIso.O
const T := CenarioIso.T
const AMPLIA := 1.3             ## móveis no tamanho dos bonecos
const PASSOS := [["Preparando a tomada", 6.5], ["Claquete", 2.2], ["Gravando", 10.0], ["Corta", 3.6]]


var m: Mundo
var f: Dictionary
var k := 0
var c: Dictionary
var opcoes := {}
var jogo
var estado := -1
var falta := 0.0
var tomada := 0
var fora := false              ## externa de verdade, sem estúdio em volta
var claro := false             ## externa de dia
var atores: Array[Figurante] = []
var equipe := {}
var _meio := CenarioIso.MEIO
var _camera: Sprite2D
var _trilho := Vector2.ZERO
var _feixes: Array[Polygon2D] = []
var _aviso: Label
var _luz_rec: Panel
var _dica: PanelContainer
var _dica_t: Label
var _r := RandomNumberGenerator.new()


static func novo(jogo_, f_: Dictionary, k_: int) -> SetIso:
	var x := SetIso.new()
	x.jogo = jogo_
	x.m = jogo_.m
	x.f = f_
	x.k = k_
	x.c = f_.cenas[k_]
	x.opcoes = Producao.Negativo.direcao(x.c)
	x._monta()
	return x


func _monta() -> void:
	dens = 2.4
	_r.seed = hash([f.id, k])
	solar = Solar.ligado()
	dens_piso = dens
	relevo = [10.0, 10.2]
	passo = 0.42
	_meio.x += 0.45 * opcoes.marca
	fora = c.ext and not _digital()
	claro = fora and not c.noite
	mundo = Rect2(-4, -4, 27, 25) if fora else Rect2(0, 0, 23, 20)
	custom_minimum_size = Vector2(300, 260)
	clip_contents = true
	var d: Dictionary = CenarioIso.SETS.get(c.set, CenarioIso.SETS.sala)
	var fundo := ColorRect.new()
	fundo.color = CenarioIso.cor_do_chao(d).darkened(0.06) if claro else (CenarioIso.cor_do_chao(d).darkened(0.06).lerp(Color("060b1c"), 0.86) if fora else Color("0d0f14"))
	fundo.set_anchors_preset(PRESET_FULL_RECT)
	fundo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fundo)
	move_child(fundo, 0)
	_acende_set(d)
	var des := CenarioIso.new(d, {"set": c.set, "noite": c.noite, "fora": fora, "claro": claro, "digital": _digital(), "mundo": mundo, "marcas": _marcas()})
	piso("set|%s|%s|%s|%s|%d|%d" % [c.set, c.noite, fora, _digital(), opcoes.marca, c.quem.size()], func(i: Iso): des.chao(i), 9.5)
	if not _digital():
		for q in d.m: _movel(q[0], O.x + q[1], O.y + q[2], q[3] if q.size() > 3 else {"arvore": "4f7d4a", "caixote": "a57b48"}.get(q[0], "7c3a35"))
	else:
		_movel("caixote", O.x + 1.2, O.y + 1.0, "3fae5a")
		_movel("caixote", O.x + 6.6, O.y + 1.4, "3fae5a")
	_equipamento()
	_elenco()
	_gente()
	if not claro or opcoes.luz != "natural": _luzes_do_set()
	if opcoes.luz == "projetor": _projetor()
	_painel()
	_proximo()


func _digital() -> bool:
	return c.abordagem == "digital" and m.ano() >= 1991


func _movel(n: String, x: float, y: float, cor := "7c3a35") -> Sprite2D:
	var q: Array = Mobilia.PLANTA[n].map(func(v): return v * AMPLIA)
	var op := {"cor": cor, "ano": m.ano()}
	var geo := relevo if solar else []
	var anda := n == "camera"
	var esc := ESC * dens          # o desenho roda em outra thread e não pode depender desta tela
	var sp := poe("mob|%s|%s|%d" % [n, cor, m.ano() / 6], func():
		var s := Svg.new()
		var i := Iso.new(s, esc * AMPLIA)
		if geo: i.grava(anda)
		Mobilia.desenha(i, n, op)
		return Predios.recorte(s, q, esc, i, geo, AMPLIA), x, y, q, Callable(), anda, AMPLIA)
	return sp


## Um refletor principal de lado, luz fraca de enchimento e as luzes do próprio cenário. Na externa de dia, sol.
func _acende_set(d: Dictionary) -> void:
	for q in d.m:
		var l: Array = {"abajur": [3.0, Color(1.0, 0.72, 0.38)], "tocha": [3.6, Color(1.0, 0.55, 0.2)], "poste": [4.6, Color(1.0, 0.8, 0.5)], "console": [2.2, Color(0.35, 0.7, 1.0)]}.get(q[0], [])
		if l: lampadas.append([O.x + q[1] + 0.3, O.y + q[2] + 0.4, l[0], l[1]])
	if claro:
		var dia := Solar.do_dia({"quente": 16.6, "fria": 9.0}.get(opcoes.luz, 14.2))
		dia.noite = 0.0
		acende(dia)
		return
	var tom: Color = {"quente": Color(1.9, 1.25, 0.68), "fria": Color(0.86, 1.24, 1.85), "projetor": Color(1.5, 1.4, 0.98)}.get(opcoes.luz, Color(1.75, 1.5, 1.14) if not c.noite else Color(0.72, 0.92, 1.45))
	acende({"sol": Vector3(0.56, 0.52, 0.66).normalized(), "cor": tom, "ceu": Color(0.24, 0.265, 0.34) if not c.noite else Color(0.11, 0.145, 0.27), "rebate": Color(0.1, 0.085, 0.07), "noite": 0.75 if not c.noite else 1.0, "foco": Vector4(_meio.x, _meio.y - 0.4, 4.6, 9.2)})


# ---------------------------------------------------------------- gente

func _marcas() -> Array:
	var n: int = maxi(1, c.quem.size())
	var v := []
	for i in n: v.append(_meio + Vector2((i - (n - 1) * 0.5) * (1.5 if n < 4 else 1.15), 0.35 * (i % 2)))
	return v


func _elenco() -> void:
	if f.fase == "pre": return
	var pr := _marcas()
	var dados := Quadro.dados(m, f, k, {"livre": true})
	for i in c.quem.size():
		var papel: Dictionary = f.papeis[c.quem[i]]
		var trajes: Dictionary = dados.pers[i]
		var q := m.pessoa(papel.ator)
		var fi: Dictionary = trajes.f
		var op := {"idade": trajes.op.idade, "roupa": trajes.op.roupa, "cores": trajes.op.cores, "fiel": true}
		var g := _poe_gente(fi, op, pr[i], 84.0, q.get("nome", papel.nome), "%s, %s" % [papel.nome, papel.get("funcao", "elenco")] if papel.has("funcao") else "No papel de %s" % papel.nome, papel.ator)
		atores.append(g)


func _poe_gente(fi: Dictionary, op: Dictionary, o: Vector2, esc: float, nome: String, papel: String, id := "") -> Figurante:
	var g := Figurante.fino(fi, op, o.x, o.y, esc)
	g.nome = nome
	g.set_meta("papel", papel)
	g.set_meta("id", id)
	g.set_meta("casa", o)
	return anda(g)


## Gente inventada da equipe, vestida como se trabalhava em cada época.
func _tecnico(n: int, o: Vector2, papel: String, pose := "parado", graus := 270.0, roupa := "") -> Figurante:
	var r := RandomNumberGenerator.new()
	r.seed = 900 + n
	var fi := Fisico.sortear(r, {"fem": 1.0 if r.randf() < (0.15 if m.ano() < 1970 else 0.45) else 0.0, "ano": m.ano()})
	if roupa == "": roupa = (["vestido", "camisa"] if fi.fem > 0.5 else ["colete", "camisa", "terno_cinza", "colete"])[n % 2 if fi.fem > 0.5 else n % 4] if m.ano() < 1960 else (["camisa", "xadrez", "couro", "camiseta"] if m.ano() < 1985 else ["camiseta", "moletom", "xadrez", "camiseta"])[n % 4]
	var g := _poe_gente(fi, {"idade": 24 + n * 7 % 34, "roupa": roupa, "cores": {"c1": ["23262b", "3b4a5c", "5b4a3a", "2f4a40", "4a2f38", "6b7480"][n % 6]} if m.ano() >= 1960 else {}}, o, 66.0, papel, "Equipe técnica")
	g.faz(pose, graus)
	return g


func _chefe(fn: String, o: Vector2, papel: String, graus: float) -> Figurante:
	var id: String = f.equipe.get(fn, {}).get("id", "")
	var q := m.pessoa(id)
	if not q.get("ficticio", false):
		var duplo := _tecnico(hash(fn) % 50, o, papel, "parado", graus)
		duplo.nome = q.get("nome", papel)
		duplo.set_meta("id", id)
		duplo.set_meta("papel", papel + " · representação ilustrada")
		return duplo
	var fi := Figurino.ficha(q, m.ano())
	var g := _poe_gente(fi, {"idade": Figurino.idade(q, m.ano()), "roupa": m.roupa_de(q, m.ano()), "fiel": true}, o, 84.0, q.nome, papel, id)
	g.faz("parado", graus)
	return g


func _gente() -> void:
	var ano := m.ano()
	equipe.direcao = _chefe("direcao", Vector2(6.0, 11.5), "Direção", 315.0)
	equipe.foto = _chefe("fotografia", Vector2(11.4, 14.3), "Direção de fotografia", 315.0)
	equipe.camera = _tecnico(3, Vector2(9.9 + opcoes.camera, 14.4), "Operação de câmera", "parado", 270.0)
	equipe.claquete = _tecnico(8, Vector2(13.6, 12.7), "Claquete", "claquete", 90.0)
	equipe.continuista = _tecnico(12, Vector2(5.3, 13.9), "Continuidade", "prancheta", 45.0)
	equipe.maquiagem = _tecnico(16, Vector2(16.2, 9.2), "Maquiagem e cabelo", "parado", 90.0)
	equipe.carrega = _tecnico(21, Vector2(17.4, 15.0), "Maquinaria", "carrega", 180.0)
	equipe.luz = _tecnico(26, Vector2(15.6, 6.2), "Elétrica", "parado", 90.0)
	if ano >= 1929: equipe.som = _tecnico(31, Vector2(14.2, 9.4), "Microfone de vara", "vara", 180.0); equipe.gravador = _tecnico(35, Vector2(16.9, 12.2), "Som direto", "senta", 90.0)
	else: equipe.som = _tecnico(31, Vector2(15.4, 10.6), "Piano para dar o clima da cena", "escreve", 270.0, "colete")
	if f.fase == "pre":
		for i in 4: equipe["marceneiro%d" % i] = _tecnico(40 + i, _meio + Vector2(-2.6 + i * 1.7, -0.6 + (i % 2) * 1.6), "Cenografia", "carrega" if i % 2 else "acena", [90.0, 0.0][i % 2])
	elif c.abordagem in ["grandioso", "coreografia"] or c.tipo in ["espetaculo", "numero"]:
		var n := 14 if c.abordagem == "grandioso" else 7
		for i in n: _tecnico(60 + i, O + Vector2(0.8 + (i % 7) * 1.2, 1.4 + (i / 7) * 0.9), "Dança" if c.tipo == "numero" else "Figuração", "parado", 45.0, _roupa_figurante(i)).set_meta("figura", true)


func _roupa_figurante(i: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, i])
	var fi := Fisico.sortear(r)
	return Figurino.roupa(f.genero, f.epoca, fi.fem > 0.5, "BR", r, "")


func _equipamento() -> void:
	var ano := m.ano()
	if c.abordagem == "grandioso": _movel("grua", 9.0, 9.9 + 1.4)
	if c.abordagem not in ["camera_mao", "plano_sequencia"] or ano < 1955: _camera = _movel("camera", 9.3 + opcoes.camera, 12.2 - (float(opcoes.lente) - 50.0) * 0.013)
	if _camera: _trilho = _camera.position
	_movel("cadeira_direcao", 5.6, 10.9)
	_movel("estojos", 17.6, 13.4)
	_movel("arara", 17.8, 7.0)
	_movel("penteadeira", 17.4, 9.6)
	if c.abordagem == "pratico": _movel("ventilador", 14.6, 11.0)
	if ano < 1929:
		_movel("piano", 14.6, 9.4)
		_movel("gramofone", 17.0, 11.4)
	else:
		_movel("mesa_som", 16.4, 12.8)
		if ano >= 1984: _movel("monitores", 12.6, 14.9)
	if claro:
		_movel("rebatedor", 15.0, 7.8)
		_movel("rebatedor", 4.6, 9.9)
		if ano >= 1938: _movel("caminhao", 15.6, -2.6, "35588c")
		if ano >= 1950 and c.set not in ["praia", "telhado"]: _movel("trailer", -5.6, 6.4)
	else:
		for q in [[14.4, 4.6], [6.4, 12.9], [15.4, 7.6]]: _movel("refletor", q[0], q[1])
		if not fora: _movel("escada", 16.6, 3.2)


## Fachos do refletor até o cenário, somados à imagem.
func _luzes_do_set() -> void:
	var quente := Color(1.0, 0.86, 0.6) if not c.noite else Color(0.62, 0.76, 1.0)
	quente = {"quente": Color("ffbf72"), "fria": Color("83c6ff"), "projetor": Color("fff2c2")}.get(opcoes.luz, quente)
	for q in [[14.4, 4.6, 0.0], [6.4, 12.9, 0.0], [15.4, 7.6, 0.0], [2.0, 0.7, 7.0], [11.0, 0.7, 7.0]]:
		if q[2] > 0.0 and fora: continue
		var de := tela(q[0] + 0.65, q[1] + 0.65, 3.35 if q[2] == 0.0 else q[2])
		var ate := tela(_meio.x, _meio.y)
		var lado := (ate - de).orthogonal().normalized() * 62.0
		var g := Polygon2D.new()
		g.polygon = PackedVector2Array([de + lado * 0.07, ate + lado, ate + (ate - de).normalized() * 26.0, ate - lado, de - lado * 0.07])
		var a := 0.2 if q[2] == 0.0 else 0.13
		g.vertex_colors = PackedColorArray([Color(quente, a), Color(quente, 0.0), Color(quente, 0.02), Color(quente, 0.0), Color(quente, a)])
		g.material = _soma
		aereo.add_child(g)
		_feixes.append(g)


# ---------------------------------------------------------------- tomadas

func _proximo() -> void:
	estado = (estado + 1) % PASSOS.size()
	falta = PASSOS[estado][1]
	if f.fase == "pre":
		_diz("Montando o cenário", false)
		falta = 9.0
		equipe.carrega.vai([Vector2(17.4, 11.0), Vector2(12.0, 9.8), Vector2(17.4, 11.0), Vector2(17.4, 15.0)] as Array[Vector2], "carrega")
		equipe.direcao.faz("fala", 0.0)
		return
	var dir: Figurante = equipe.direcao
	match estado:
		0:
			tomada += 1
			_diz("Preparando a tomada %d" % _n_tomada(), false)
			for g in atores:
				_volta(g)
				g.faz(["parado", "fala"][_r.randi() % 2], 90.0)
			dir.vai([Vector2(6.6, 10.4)] as Array[Vector2], "anda", func(): dir.faz("fala", 0.0))
			var alvo: Vector2 = atores[_r.randi() % atores.size()].get_meta("casa") if atores else _meio
			equipe.maquiagem.vai([Vector2(14.8, 9.6), alvo + Vector2(0.7, 0.5)] as Array[Vector2], "anda", func(): equipe.maquiagem.faz("flash", 180.0))
			equipe.carrega.vai([Vector2(17.4, 11.0), Vector2(15.4, 7.2), Vector2(17.4, 11.0), Vector2(17.4, 15.0)] as Array[Vector2], "carrega")
			equipe.foto.faz("fala", 0.0)
		1:
			_diz("Cena %d, tomada %d" % [k + 1, _n_tomada()], false)
			equipe.maquiagem.vai([Vector2(14.8, 9.6), Vector2(16.2, 9.2)] as Array[Vector2], "corre", func(): equipe.maquiagem.faz("parado", 180.0))
			dir.vai([Vector2(6.0, 11.5)] as Array[Vector2], "anda", func(): dir.faz("parado", 315.0))
			equipe.claquete.vai([Vector2(10.2, 11.2)] as Array[Vector2], "corre", func(): equipe.claquete.faz("claquete", 45.0))
			equipe.foto.faz("parado", 315.0)
			for g in atores: g.faz("parado", 45.0)
		2:
			_diz("Gravando", true)
			equipe.claquete.vai([Vector2(13.6, 12.7)] as Array[Vector2], "corre", func(): equipe.claquete.faz("parado", 225.0))
			_acao()
			# o carrinho corre no trilho e quem opera vai junto; na tomada seguinte volta
			if _camera:
				var x := 1.9 if tomada % 2 else 0.0
				create_tween().tween_property(_camera, "position", _trilho + tela(x, 0), 8.0)
				equipe.camera.vai([Vector2(9.9 + x + opcoes.camera, 14.4)] as Array[Vector2], "parado")
			else:
				equipe.camera.vai([Vector2(8.0, 11.0), Vector2(12.4, 10.4), Vector2(9.0, 11.2)] as Array[Vector2], "camera", func(): equipe.camera.faz("camera", 270.0))
				equipe.camera.veloc = 0.7
			equipe.camera.veloc = 0.24 if _camera else 0.7
		3:
			var boa: float = c.nota if int(c.filmada) >= 0 else 50.0
			_diz("Corta! %s" % ("A equipe inteira aplaude." if boa >= 78 else ("Valeu, vamos para a próxima." if boa >= 54 else "Mais uma, por garantia.")), false)
			for g in atores: _volta(g); g.faz("parado", 45.0)
			dir.faz("aplaude" if boa >= 54 else "fala", 0.0)
			if boa >= 78: for q in ["foto", "continuista", "claquete", "luz"]: equipe[q].faz("aplaude", 45.0)
			else: equipe.foto.faz("parado", 0.0)
	for g in objetos.get_children(): if g.has_meta("figura"): g.faz({2: "danca" if c.tipo == "numero" else ["acena", "fala", "celebra"][_r.randi() % 3]}.get(estado, "parado"), 45.0)


func _n_tomada() -> int:
	return tomada + (30 if c.abordagem == "muitos_takes" else 0)


func _volta(g: Figurante) -> void:
	g.rota.clear()
	var o: Vector2 = g.get_meta("casa")
	g.gx = o.x
	g.gy = o.y
	g.veloc = 1.35


## O que o elenco faz diante da câmera, conforme o tipo da cena.
func _acao() -> void:
	for i in atores.size():
		var g := atores[i]
		var o: Vector2 = g.get_meta("casa")
		var de_frente := 45.0 if atores.size() == 1 else (0.0 if i % 2 == 0 else 90.0)
		g.ritmo = _r.randf_range(1.1, 1.7) * opcoes.ritmo * (1.2 if opcoes.intencao == "aberta" else 0.94)
		match c.tipo:
			"acao", "perseguicao": g.vai([o + Vector2(2.4, 0.5), o + Vector2(-2.6, 0.9), o + Vector2(2.0, 0.2), o] as Array[Vector2], "corre", g.faz.bind("fala", 45.0))
			"luta": g.faz("luta", 0.0 if i % 2 == 0 else 180.0)
			"numero": g.faz("danca", 45.0)
			"humor": g.faz(["fala", "celebra", "acena"][i % 3], de_frente)
			"susto": g.vai([o + Vector2(-0.8, -0.4), o + Vector2(-0.9, -0.4), o + Vector2(2.6, 1.0)] as Array[Vector2], "anda" if i else "corre", g.faz.bind("parado", 45.0))
			"tensao": g.vai([o + Vector2(-1.8, 0.2), o + Vector2(1.2, 0.8)] as Array[Vector2], "anda", g.faz.bind("parado", 45.0)); g.veloc = 0.6
			"espetaculo": g.faz(["acena", "celebra"][i % 2], 45.0)
			"emocao": g.faz("reza" if i == 0 else "parado", 45.0)
			_: g.faz("fala" if i == opcoes.foco else "parado", de_frente)


func _process(dt: float) -> void:
	super(dt)
	if size.x > 10.0 and not _pronto:
		_pronto = true
		_enquadra(true)
	if not is_visible_in_tree(): return
	falta -= dt
	if falta <= 0.0: _proximo()
	if _luz_rec: _luz_rec.modulate.a = (0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.006)) if estado == 2 and f.fase != "pre" else 0.16
	for i in _feixes.size(): _feixes[i].modulate.a = lerpf(_feixes[i].modulate.a, 1.0 if estado in [1, 2] else 0.55, dt * 3.0)


var _pronto := false


func _enquadra(ja := false) -> void:
	zoom_min = 0.9
	zoom_max = 4.0
	centra(tela(10.4, 9.4, 1.5), clampf(minf(size.x / 450.0, size.y / 285.0), 1.0, 3.2), ja)


# ---------------------------------------------------------------- letreiros e ponteiro

func _painel() -> void:
	_aviso = Ui.rot("", 17, Color.WHITE, true)
	_luz_rec = Panel.new()
	_luz_rec.custom_minimum_size = Vector2(14, 14)
	_luz_rec.size_flags_vertical = SIZE_SHRINK_CENTER
	_luz_rec.add_theme_stylebox_override("panel", Ui.caixa(Color("ff3b30"), 7))
	var faixa := PanelContainer.new()
	faixa.add_theme_stylebox_override("panel", Ui.caixa(Color(0.04, 0.05, 0.07, 0.78), 6, 10))
	faixa.add_child(Ui.linha([_luz_rec, _aviso], 10))
	faixa.position = Vector2(14, 14)
	faixa.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(faixa)
	_dica = PanelContainer.new()
	_dica.add_theme_stylebox_override("panel", Ui.caixa(Color(0.04, 0.05, 0.07, 0.9), 6, 10))
	_dica_t = Ui.rot("", 15, Color.WHITE, true)
	_dica.add_child(_dica_t)
	_dica.visible = false
	_dica.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_dica)


func _diz(t: String, grava: bool) -> void:
	_aviso.text = t
	_aviso.add_theme_color_override("font_color", Color("ffb4ae") if grava else Color.WHITE)


func _quem(p: Vector2) -> Figurante:
	var melhor: Figurante = null
	for g in objetos.get_children():
		if g is Figurante and g.nome != "" and absf(p.x - g.position.x) < 13.0 and p.y < g.position.y + 4.0 and p.y > g.position.y - 58.0:
			if melhor == null or g.position.y > melhor.position.y: melhor = g
	return melhor


func passou(p: Vector2) -> void:
	var g := _quem(p)
	_dica.visible = g != null
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if g and g.get_meta("id") != "" else CURSOR_ARROW
	if g == null: return
	_dica_t.text = "%s\n%s" % [g.nome, g.get_meta("papel")]
	_dica.reset_size()
	_dica.position = (palco.position + (g.position + Vector2(12, -62)) * zoom).clamp(Vector2(8, 8), (size - _dica.size - Vector2(8, 8)).max(Vector2(8, 8)))


func clicou(p: Vector2) -> void:
	var g := _quem(p)
	if g and g.get_meta("id") != "": jogo.abrir_pessoa(g.get_meta("id"))


## Cabine, poltronas e feixe de luz atravessando a fumaça da sala.
func _projetor() -> void:
	for i in 4:
		_movel("poltrona", 6.6 + i * 1.65, 6.0, "803544")
	var origem := tela(5.1, 9.3, 2.8)
	var destino := tela(13.3, 6.1, 1.8)
	var penumbra := Polygon2D.new()
	penumbra.polygon = PackedVector2Array([origem, destino - Vector2(0, 58), destino + Vector2(0, 58)])
	penumbra.vertex_colors = PackedColorArray([Color(1, 0.96, 0.72, 0.74), Color(1, 0.96, 0.78, 0.04), Color(1, 0.96, 0.78, 0.02)])
	penumbra.material = _soma
	aereo.add_child(penumbra)
	_feixes.append(penumbra)
	_movel("camera", 4.5, 8.7)
	for i in 30:
		var ponto := Polygon2D.new()
		ponto.polygon = PackedVector2Array([Vector2(-1, 0), Vector2(0, -1), Vector2(1, 0), Vector2(0, 1)])
		var u := _r.randf()
		ponto.position = origem.lerp(destino, u) + Vector2(0, u * _r.randf_range(-43, 43))
		ponto.color = Color(1, 0.92, 0.72, _r.randf_range(0.15, 0.55))
		aereo.add_child(ponto)
		var tempo := _r.randf_range(2.5, 5)
		var anim := ponto.create_tween().set_loops()
		anim.tween_property(ponto, "position", ponto.position + Vector2(6, -10), tempo)
		anim.tween_property(ponto, "position", ponto.position, tempo)
