extends Tela
## Casa de talentos: o mapa das buscas, o caderno de relatórios, os contratados da casa e a equipe de olheiros.

const ABAS := [["buscas", "Mapa das buscas"], ["caderno", "Caderno de talentos"], ["casa", "Contratados"], ["equipe", "Olheiros"]]
const CARIMBO := {"assinado": ["DA CASA", "2f6b3c"], "perdido": ["PERDIDO", "a03325"], "arquivado": ["ARQUIVO", "6d6350"], "dispensado": ["DISPENSADO", "6d6350"], "guardado": ["GUARDADO", "2b5b86"]}


func topo() -> Control:
	var novos: int = m.olheiros.relatorios.filter(func(r): return r.estado == "novo").size()
	return abas("aba", ABAS.map(func(x): return [x[0], x[1] + (" (%d)" % novos if x[0] == "caderno" and novos else "")]), "buscas")


func monta() -> Control:
	match est.get("aba", "buscas"):
		"caderno": return _caderno()
		"casa": return _casa()
		"equipe": return _equipe()
	return _buscas()


## Olheiro no formato que o retrato entende.
static func gente(s: Dictionary) -> Dictionary:
	return {"id": s.id, "nome": s.nome, "sexo": s.sexo, "nasc": s.nasc, "pais": s.iso, "ficticio": true, "altura": 166 if s.sexo == "F" else 176, "peso": 64 if s.sexo == "F" else 78, "bits": 1, "morte": 0}


func _bandeiras(isos: Array, alt := 12.0) -> Control:
	return Ui.linha(isos.map(func(x): return Bandeira.no(x, alt)), 5)


# ---------------------------------------------------------------- mapa das buscas

func _buscas() -> Control:
	var eq: Array = m.olheiros.equipe
	if eq.is_empty(): return vazio("Ninguém procurando", "Contrate um olheiro para descobrir gente nova antes dos outros estúdios.", Ui.bot("Ver candidatos", func(): muda("aba", "equipe"), true))
	var sel: Dictionary = eq[0]
	for s in eq: if s.id == est.get("olheiro", ""): sel = s
	if not est.has("olheiro"):
		for s in eq: if s.missao.is_empty(): sel = s; break
	est.olheiro = sel.id
	var lista := Ui.coluna([], 8)
	for s in eq: lista.add_child(_ficha_olheiro(s, s.id == sel.id, func(): muda("olheiro", s.id)))
	if eq.size() < Olheiros.maximo(m): lista.add_child(Ui.bot("Contratar mais um", func(): muda("aba", "equipe")))
	var pedido := _pedido(sel)
	var mp := _mapa(sel, pedido)
	var dir := Ui.coluna([Ui.enche(mp), _viagem(sel) if not sel.missao.is_empty() else _passagem(sel, pedido)], 12)
	return trilho("equipe", lista, dir, 300, 270)


func _ficha_olheiro(s: Dictionary, marcado: bool, acao: Callable) -> Control:
	var j: Array = Banco.olheiros.jeitos[s.jeito]
	var t := Ui.coluna([Ui.corta(Ui.rot(s.nome, 16, Ui.TINTA, true)), Ui.linha([Bandeira.no(s.iso, 11), Ui.rot("%s, %d anos" % [j[0], m.ano() - int(s.nasc)], 13, Ui.CINZA)], 6), _medida("Olho", s.olho), _medida("Faro", s.faro)], 2)
	Ui.cresce(t)
	var c := Ui.coluna([Ui.linha([Retrato.novo(m, gente(s), 62, 78), t], 10)], 6)
	if s.missao.is_empty(): c.add_child(Pecas.corpo_icone("ok", "No estúdio, à espera de uma busca", Ui.BOM, 13))
	else: c.add_child(Ui.linha([Bandeira.no(s.missao.iso, 12), Ui.corta(Ui.rot("%s, volta em %s" % [Banco.pais(s.missao.iso), Mundo.semanas_txt(maxi(1, int(s.missao.fim) - m.semana))], 13, Ui.MEDIO))], 6))
	return Ui.clicavel(c, acao, marcado, 8, Ui.PAINEL)


func _medida(nome: String, v: float) -> Control:
	return Ui.linha([Ui.larg(Ui.rot(nome, 12, Ui.CINZA), 32), Ui.barra(v, Ui.destaque, 6), Ui.larg(Ui.ao_lado(Ui.rot(str(int(v)), 12, Ui.TINTA, true)), 20)], 6)


## Pedido em montagem para este olheiro, com escolhas que ainda valem no ano.
func _pedido(s: Dictionary) -> Dictionary:
	var k := "pedido|" + String(s.id)
	if not est.has(k): est[k] = {"iso": s.contatos[0], "papel": "ator", "fonte": "", "sexo": "", "faixa": "", "foco": "", "semanas": 8}
	var q: Dictionary = est[k]
	var fs := Olheiros.fontes(m.ano(), q.papel)
	if q.fonte not in fs:
		q.fonte = fs[0]
		for x in Banco.olheiros.gosto.get(s.jeito, []): if x in fs: q.fonte = x; break
	return q


func _mapa(s: Dictionary, q: Dictionary) -> Control:
	var mp := Mapa.novo(300)
	Ui.enche(mp)
	var papel: String = q.papel if s.missao.is_empty() else s.missao.papel
	var bit := int(Banco.PAPEIS[papel])
	var a := m.ano()
	for iso in Banco.paises:
		mp.valores[iso] = Olheiros.riqueza(a, iso, papel)
		var n: int = Olheiros.ocultos(a, bit).get(iso, []).size()
		var r: float = mp.valores[iso]
		mp.dicas[iso] = "%s\n%s\n%s" % [Banco.pais(iso), "Celeiro de talentos" if r > 0.75 else ("Bom lugar para procurar" if r > 0.5 else ("Poucos nomes, menos concorrência" if r > 0.3 else "Quase ninguém procura aqui")),
			"%d %s da vida real por descobrir" % [n, "pessoa" if n == 1 else "pessoas"] if n else "Só rostos novos do jogo"]
	var casa: Dictionary = Banco.paises.get(m.estudio.pais, {"lat": 0.0, "lon": 0.0})
	for o in m.olheiros.equipe:
		var iso: String = o.missao.iso if not o.missao.is_empty() else ""
		if iso == "" or not Banco.paises.has(iso): continue
		var p: Dictionary = Banco.paises[iso]
		if iso != m.estudio.pais: mp.rotas.append([casa.lat, casa.lon, p.lat, p.lon, Color(Ui.destaque.lightened(0.3), 0.9)])
		mp.marcas.append({"lat": p.lat, "lon": p.lon, "cor": Ui.destaque, "r": 8.0, "txt": "%s\n%s até %s\n%d %s" % [o.nome, Banco.olheiros.fontes[o.missao.fonte].nome, m.data_curta(o.missao.fim), o.missao.achou, "relatório" if o.missao.achou == 1 else "relatórios"], "acao": func(): muda("olheiro", o.id)})
	mp.marcas.append({"lat": casa.lat, "lon": casa.lon, "cor": Color.WHITE, "r": 5.0, "txt": "%s\nSede do estúdio" % m.estudio.nome})
	if s.missao.is_empty() and Banco.paises.has(q.iso):
		var d: Dictionary = Banco.paises[q.iso]
		mp.cores[q.iso] = Ui.destaque
		if q.iso != m.estudio.pais: mp.rotas.append([casa.lat, casa.lon, d.lat, d.lon, Color(1, 1, 1, 0.55)])
		mp.clique = func(iso): if Banco.paises.has(iso): q.iso = iso; refaz()
	return mp


## Bilhete de viagem de quem está procurando.
func _viagem(s: Dictionary) -> Control:
	var mi: Dictionary = s.missao
	var f: Dictionary = Banco.olheiros.fontes[mi.fonte]
	var P := Pecas
	var total := maxi(1, int(mi.fim) - int(mi.ini))
	var b := Control.new()
	b.custom_minimum_size = Vector2(200, 30)
	Ui.cresce(b)
	b.draw.connect(func():
		var w := b.size.x
		var k := clampf((m.semana - int(mi.ini)) / float(total), 0.0, 1.0)
		b.draw_dashed_line(Vector2(0, 15), Vector2(w, 15), Color(P.CINZA_PAPEL, 0.7), 2.0, 7.0)
		b.draw_line(Vector2(0, 15), Vector2(w * k, 15), P.TINTA_PAPEL, 3.0)
		b.draw_texture_rect(Icone.tex("aviao", 26, P.TINTA_PAPEL), Rect2(clampf(w * k - 13, 0, w - 26), 2, 26, 26), false))
	var achados := Ui.linha([], 8)
	for r in m.olheiros.relatorios:
		if r.olheiro == s.id and int(r.s) >= int(mi.ini) and achados.get_child_count() < 7:
			achados.add_child(Ui.clicavel(Retrato.novo(m, r.quem, 52, 64), _abre_relatorio.bind(r), false, 2, Color("d8caa8")))
	var tx := Ui.coluna([P.maquina_forte("%s em viagem" % s.nome, 21), P.maquina("Procura %s %s, %s. Volta em %s." % [String(Olheiros.BUSCAS[mi.papel]).to_lower(), Banco.no_pais(mi.iso), String(f.nome).to_lower(), m.data_txt(mi.fim)], 15), b], 6)
	if achados.get_child_count(): tx.add_child(Ui.linha([P.maquina("Mandou até agora", 14, P.CINZA_PAPEL, false), achados], 10))
	else: tx.add_child(P.maquina("Nenhum relatório ainda. A primeira semana é de viagem.", 14, P.CINZA_PAPEL))
	Ui.cresce(tx)
	return Ui.margem(P.folha(Ui.linha([tx, P.bot_papel("Chamar de volta", func(): Olheiros.chamar_de_volta(m, s.id); m.salvar(); refaz())], 16), 18), 2, 0, 4, 8)


## Ordem de viagem: onde, em que lugares, o que e por quanto tempo.
func _passagem(s: Dictionary, q: Dictionary) -> Control:
	var P := Pecas
	var fs := Olheiros.fontes(m.ano(), q.papel)
	var lug := Ui.fluxo([], 6)
	for k in fs:
		var f: Dictionary = Banco.olheiros.fontes[k]
		var gosta: bool = k in Banco.olheiros.gosto.get(s.jeito, [])
		var b := Ui.bot_ic(f.icone, func(): q.fonte = k; refaz(), "%s%s" % [f.txt, "\nÉ onde %s trabalha melhor." % s.nome if gosta else ""], 17, f.nome + (" ★" if gosta else ""))
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, k == q.fonte)
		lug.add_child(b)
	var linha1 := Ui.linha([_campo("Quem", _menu(Olheiros.BUSCAS.keys().map(func(k): return [k, Olheiros.BUSCAS[k]]), q, "papel")),
		_campo("Perfil", _menu([["", "Mulheres e homens"], ["F", "Mulheres"], ["M", "Homens"]], q, "sexo")),
		_campo("Idade", _menu([["", "Qualquer idade"], ["18-25", "18 a 25"], ["22-32", "22 a 32"], ["30-45", "30 a 45"], ["45-60", "45 ou mais"]], q, "faixa")),
		_campo("Prioridade", _menu([["", "O melhor que houver"]] + (Banco.ATRIB_ATOR if q.papel == "ator" else Banco.ATRIB_TEC).map(func(k): return [k, Banco.NOME_ATRIB[k]]), q, "foco"))], 12)
	var custo := Olheiros.custo_missao(m, q.iso, q.fonte, q.semanas)
	var mi := {"iso": q.iso, "fonte": q.fonte, "papel": q.papel, "sexo": q.sexo, "foco": q.foco if q.foco in (Banco.ATRIB_ATOR if q.papel == "ator" else Banco.ATRIB_TEC) else "", "semanas": q.semanas}
	if q.faixa != "":
		mi.i0 = int(String(q.faixa).get_slice("-", 0))
		mi.i1 = int(String(q.faixa).get_slice("-", 1))
	var ch := Olheiros.chance(m, s, mi)
	var espera := P.maquina("", 15)
	var preco := Ui.tit("", 34, Ui.TINTA)
	var diz := func():
		espera.text = "Deve render %s." % _faixa_txt(ch * maxf(1.0, q.semanas - 1.0))
		preco.text = m.dinheiro(Olheiros.custo_missao(m, q.iso, q.fonte, q.semanas))
	espera.add_theme_color_override("font_color", Ui.TINTA)
	espera.add_theme_font_override("font", Ui.texto)
	var tempo := P.ajuste("Tempo de busca", q.semanas, 4, 26, 1, func(v): return Mundo.semanas_txt(int(v)), func(v): q.semanas = int(v); diz.call(), Callable(), 118)
	diz.call()
	var vai := Ui.bot("Mandar %s" % String(s.nome).get_slice(" ", 0), func():
		if Olheiros.enviar(m, s.id, mi.merged({"semanas": q.semanas}, true)):
			m.salvar()
			jogo.avisar("%s embarca %s." % [s.nome, Banco.ao_pais(q.iso)])
			jogo.atualizar()
		else: jogo.avisar("Falta caixa para esta viagem."), true)
	vai.disabled = custo > m.estudio.caixa
	var perto: bool = q.iso in s.contatos
	var dest := Ui.coluna([Ui.linha([Bandeira.no(q.iso, 26), Ui.tit(Banco.pais(q.iso), 38)], 12),
		Pecas.corpo_icone("aperto" if perto else "globo", "%s conhece gente aqui" % String(s.nome).get_slice(" ", 0) if perto else "Clique no mapa para mudar o destino", Ui.BOM if perto else Ui.CINZA, 14)], 2)
	Ui.larg(dest, 250)
	var pe := Ui.linha([Ui.cresce(tempo, 1.2), Ui.cresce(espera), Ui.coluna([preco, Ui.rot("viagem e ajuda de custo", 12, Ui.CINZA)], -6), vai], 18)
	return Ui.painel(Ui.coluna([Ui.linha([dest, Ui.cresce(Ui.coluna([linha1, lug], 10))], 18), pe], 12), 14)


static func _faixa_txt(n: float) -> String:
	var a := int(floorf(n * 0.65))
	var b := int(ceilf(n * 1.35))
	if b <= 1: return "um relatório, com sorte"
	return "de %d a %d relatórios" % [maxi(0, a), b] if a > 0 else "até %d relatórios" % b


func _campo(nome: String, c: Control) -> Control:
	return Ui.cresce(Ui.coluna([Ui.rot(nome, 13, Ui.CINZA), Ui.cresce(c)], 2))


func _menu(itens: Array, q: Dictionary, k: String) -> OptionButton:
	var i := 0
	for j in itens.size(): if itens[j][0] == q.get(k, ""): i = j
	var o := Ui.opcoes(itens.map(func(x): return x[1]), i, func(n): q[k] = itens[n][0]; refaz())
	o.clip_text = true
	return o


# ---------------------------------------------------------------- caderno de talentos

func _abre_relatorio(r: Dictionary) -> void:
	est.rel = r.id
	muda("aba", "caderno")
	if Ui.cel:
		entra()
		refaz()


func _caderno() -> Control:
	var modo: String = est.get("ver", "abertos")
	var todos: Array = m.olheiros.relatorios.filter(func(r): return not m.pessoa(r.quem).is_empty())
	var rs := todos.filter(func(r): return modo == "todos" or (r.estado in ["novo", "guardado"] if modo == "abertos" else r.estado == modo))
	if todos.is_empty(): return vazio("O caderno está em branco", "Mande um olheiro para a estrada. Cada nome que chamar atenção vira um relatório aqui.", Ui.bot("Planejar uma busca", func(): muda("aba", "buscas"), true))
	match est.get("ordem", "data"):
		"v": rs.sort_custom(func(a, b): return a.v > b.v)
		"idade": rs.sort_custom(func(a, b): return m.pessoa(a.quem).nasc > m.pessoa(b.quem).nasc)
	var sel: Dictionary = {}
	for r in todos: if r.id == est.get("rel", ""): sel = r
	if sel.is_empty() and rs: sel = rs[0]
	var g := Ui.fluxo([], 8)
	for r in rs.slice(0, 60): g.add_child(_cartao(r, r.id == sel.get("id", "")))
	Pecas.enche_fila(g, 118.0)
	var esq := Ui.coluna([Ui.linha([abas("ver", [["abertos", "Em aberto"], ["assinado", "Da casa"], ["perdido", "Perdidos"], ["todos", "Todos"]], "abertos")]), Ui.linha([Ui.rot("Ordenar", 13, Ui.CINZA), abas("ordem", [["data", "Chegada"], ["v", "Futuro"], ["idade", "Mais jovens"]], "data")], 8)], 8)
	esq.add_child(rola("relatorios", g) if rs else Ui.rot("Nada por aqui.", 15, Ui.CINZA))
	return mestre("rel", esq, _folha(sel) if sel else vazio("Nada por aqui", "Troque o filtro."), 300)


func _cartao(r: Dictionary, marcado: bool) -> Control:
	var op := {"w": 118.0, "marcado": marcado, "sub": "futuro %s" % _entre(r.quem)}
	var c := Pecas.cartao(m, r.quem, func(): est.rel = r.id; refaz(), op)
	if r.estado == "novo":
		var e := Ui.etiqueta("NOVO", Ui.destaque, Ui.ESCURO, 11)
		e.position = Vector2(80, 5)
		c.get_child(0).add_child(e)
	return c


func _entre(id: String) -> String:
	var t := Elenco.talento_visto(m, id)
	return "%d" % int(t.v) if t.margem < 1 else "%d a %d" % [maxf(1, t.v - t.margem), minf(99, t.v + t.margem)]


## O relatório: folha datilografada com a foto presa por clipe, a leitura e o conselho.
func _folha(r: Dictionary) -> Control:
	var P := Pecas
	var id: String = r.quem
	var p := m.pessoa(id)
	var s := Olheiros.olheiro(m, r.olheiro)
	var fem: String = p.sexo
	var foto := P.folha(Retrato.novo(m, id, 190, 236), 9, Color("fbf7ec"))
	foto.rotation_degrees = -1.6
	foto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var clipe := Control.new()
	clipe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clipe.draw.connect(func(): _clipe(clipe))
	foto.add_child(clipe)
	var idade := Elenco.idade(m, id)
	var tx := Ui.coluna([], 7)
	tx.add_child(P.maquina("RELATÓRIO DE BUSCA, %s" % m.data_txt(r.s).to_upper(), 13, P.CINZA_PAPEL, false))
	var nome := P.maquina_forte(p.nome, 31, P.TINTA_PAPEL, true)
	tx.add_child(nome)
	tx.add_child(Ui.linha([Bandeira.no(p.pais, 14), P.maquina("%s, %d anos, %s%d,%02d m" % [String(Olheiros.UM[r.papel][fem]).capitalize(), idade, "cerca de " if p.altura_est else "", int(p.altura) / 100, int(p.altura) % 100], 16)], 8))
	tx.add_child(P.maquina("Visto por %s %s, %s." % [s.get("nome", "nossa equipe"), r.onde, Banco.no_pais(r.iso)] if fem == "M" else "Vista por %s %s, %s." % [s.get("nome", "nossa equipe"), r.onde, Banco.no_pais(r.iso)] if fem == "F" else "Relatório de %s, %s." % [s.get("nome", "nossa equipe"), Banco.no_pais(r.iso)], 15, P.CINZA_PAPEL))
	tx.add_child(Ui.espaco(2))
	tx.add_child(P.maquina(" ".join(r.txt), 18))
	Ui.cresce(tx)
	var cab := Ui.linha([foto, tx], 22)
	var t := Elenco.talento_visto(m, id)
	var hj := Olheiros.hoje(m, id)
	var futuro := _regua_futuro(hj, t)
	var ks: Array = Banco.ATRIB_ATOR if r.papel == "ator" else Banco.ATRIB_TEC
	var at := Ui.grade(2, [], 6)
	at.add_theme_constant_override("h_separation", 26)
	for k in ks: at.add_child(Ui.cresce(P.leitura(Banco.NOME_ATRIB[k], Elenco.atrib_visto(m, id, k), t.margem * 0.7, 124)))
	var gs: Array = p.fortes.map(func(g): return Banco.genero(g).to_lower())
	var col := Ui.coluna([cab, futuro, at, P.maquina("Combina com %s. Trabalha em %s." % [", ".join(gs), ", ".join(Array(p.linguas).slice(0, 4).map(func(l): return Banco.lingua(l)))], 15, P.CINZA_PAPEL)], 16)
	if s:
		var jt: Array = Banco.olheiros.jeitos[s.jeito]
		col.add_child(P.maquina("%s: %s %s" % [s.nome, String(jt[0]).to_lower() + ".", jt[1]], 14, P.CINZA_PAPEL))
	var folha := P.folha(col, 26)
	if CARIMBO.has(r.estado): folha.add_child(_carimbo(CARIMBO[r.estado][0], Color(CARIMBO[r.estado][1])))
	return Ui.linha([Ui.enche(rola("folha", Ui.margem(folha, 4, 6, 8, 12))), _acoes(r, id)], 18)


## Régua do futuro: onde está hoje, a faixa em que pode chegar e o ponto mais provável.
func _regua_futuro(hj: float, t: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(300, 74)
	c.draw.connect(func():
		var P := Pecas
		var f: Font = load("res://assets/fontes/CourierPrimeBold.ttf")
		var n: Font = load("res://assets/fontes/CourierPrime.ttf")
		var w := c.size.x - 20.0
		var x := func(v: float) -> float: return 10.0 + w * clampf((v - 20.0) / 80.0, 0.0, 1.0)
		var y := 38.0
		c.draw_rect(Rect2(10, y, w, 8), Color(0, 0, 0, 0.12))
		for v in [40, 60, 80]:
			c.draw_line(Vector2(x.call(v), y - 3), Vector2(x.call(v), y + 11), Color(0, 0, 0, 0.25), 1)
		var a: float = x.call(t.v - t.margem)
		var b: float = x.call(minf(99, t.v + t.margem))
		c.draw_rect(Rect2(x.call(hj), y + 2.5, maxf(0, x.call(t.v) - x.call(hj)), 3), Color(P.TINTA_PAPEL, 0.45))
		c.draw_rect(Rect2(a, y - 3, maxf(3, b - a), 14), Color(Ui.cor_nota(t.v).darkened(0.35), 0.55))
		c.draw_rect(Rect2(x.call(t.v) - 2, y - 7, 4, 22), P.TINTA_PAPEL)
		c.draw_circle(Vector2(x.call(hj), y + 4), 6.0, P.TINTA_PAPEL, true, -1, true)
		c.draw_circle(Vector2(x.call(hj), y + 4), 3.0, P.PAPEL, true, -1, true)
		c.draw_string(n, Vector2(clampf(x.call(hj) - 60, 0, w - 100), y + 31), Fala.t("hoje %d" % int(hj)), HORIZONTAL_ALIGNMENT_CENTER, 120, 14, P.CINZA_PAPEL)
		c.draw_string(f, Vector2(clampf((a + b) * 0.5 - 150, 0, maxf(0, w - 280)), 20), Fala.t("pode chegar %s" % ("a %d" % int(t.v) if t.margem < 1 else "entre %d e %d" % [int(maxf(1, t.v - t.margem)), int(minf(99, t.v + t.margem))])), HORIZONTAL_ALIGNMENT_CENTER, 300, 17, P.TINTA_PAPEL))
	return c


func _clipe(c: Control) -> void:
	var x := c.size.x * 0.5
	var pts := PackedVector2Array()
	for q in [[-7, 26], [-7, -14], [0, -21], [7, -14], [7, 20], [2, 25], [-3, 20], [-3, -8]]: pts.append(Vector2(x + q[0], q[1]))
	var moles := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var a := (pts[i - 1] + pts[i]) * 0.5 if i > 1 else pts[0].lerp(pts[1], 0.8)
		var b := (pts[i] + pts[i + 1]) * 0.5
		for k in 7: moles.append(a.lerp(pts[i], k / 6.0).lerp(pts[i].lerp(b, k / 6.0), k / 6.0))
	moles.append(pts[-1])
	c.draw_polyline(moles * Transform2D(0, Vector2(-1.5, -1.5)), Color(0, 0, 0, 0.3), 3.4, true)
	c.draw_polyline(moles, Color("8f979f"), 3.0, true)
	c.draw_polyline(moles, Color("dfe4e8"), 1.0, true)


static func _carimbo(txt: String, cor: Color) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var f: Font = load("res://assets/fontes/SpecialElite.ttf")
		var w := f.get_string_size(Fala.t(txt), HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x + 34.0
		c.draw_set_transform(Vector2(c.size.x - w * 0.5 - 26, 40), -0.16)
		var k := Color(cor, 0.72)
		c.draw_rect(Rect2(-w * 0.5, -28, w, 54), k, false, 4.0)
		c.draw_rect(Rect2(-w * 0.5 + 7, -21, w - 14, 40), Color(cor, 0.5), false, 1.5)
		c.draw_string(f, Vector2(-w * 0.5, 14), Fala.t(txt), HORIZONTAL_ALIGNMENT_CENTER, w, 40, k))
	return c


## O que fazer com o relatório, ao lado da folha.
func _acoes(r: Dictionary, id: String) -> Control:
	var c := Ui.coluna([], 14)
	Ui.larg(c, 262)
	c.size_flags_horizontal = Control.SIZE_FILL
	if r.estado in ["novo", "guardado"]:
		c.add_child(Pecas.corpo_icone("relogio", "Outro estúdio pode chegar antes de %s" % m.data_curta(r.ate) if m.novatos.has(id) else "O relatório vale até %s" % m.data_curta(r.ate), Ui.MEDIO, 14))
	if r.estado == "perdido": c.add_child(Ui.painel(Ui.rot("Assinou com %s em %s. Quando o contrato acabar, volta ao mercado." % [r.get("rival", "outro estúdio"), m.data_curta(r.ate)], 15, Ui.TINTA, false, true), 12))
	if not m.vivo(id).get("testado", false):
		var b := Ui.bot("Teste de câmera, %s" % m.dinheiro(Olheiros.custo_teste(m)), func():
			if Olheiros.testar(m, id):
				m.salvar()
				_mostra_teste(id)
			refaz())
		b.disabled = Olheiros.custo_teste(m) > m.estudio.caixa
		b.tooltip_text = "Uma tarde de estúdio, luz e duas cenas. A dúvida sobre o talento cai para um terço."
		c.add_child(b)
	else: c.add_child(Pecas.corpo_icone("ok", "Teste de câmera feito", Ui.BOM, 14))
	if m.olheiros.casa.has(id): c.add_child(Ui.bot("Ver na casa", func(): est.sel = id; muda("aba", "casa"), true))
	elif r.estado != "perdido": c.add_child(_proposta(id))
	c.add_child(Ui.bot("Abrir a ficha completa", jogo.abrir_pessoa.bind(id)))
	if r.estado in ["novo", "guardado"]:
		c.add_child(Ui.linha([Ui.cresce(Ui.bot("Guardar" if r.estado == "novo" else "Tirar dos guardados", func(): r.estado = "guardado" if r.estado == "novo" else "novo"; m.salvar(); refaz())), Ui.cresce(Ui.bot("Dispensar", func(): r.estado = "dispensado"; est.erase("rel"); m.salvar(); refaz()))]))
	return rola("acoes", c)


## Contrato de revelação em papel.
func _proposta(id: String) -> Control:
	var P := Pecas
	var ch := "of|" + id
	if not est.has(ch): est[ch] = {"anos": 3, "salario": -1.0}
	var of: Dictionary = est[ch]
	var q := Olheiros.pedido(m, id, of.anos)
	if of.salario < 0.0: of.salario = q.salario
	var c := Ui.coluna([P.maquina_forte("CONTRATO DE REVELAÇÃO", 17)], 8)
	var anos := Ui.linha([], 4)
	for a in [1, 2, 3, 5, 7]:
		var b := P.bot_papel(str(a), func(): of.anos = a; of.salario = -1.0; refaz())
		Ui.cresce(b)
		if a == of.anos:
			b.add_theme_stylebox_override("normal", Ui.caixa(P.TINTA_PAPEL, 3, 7))
			b.add_theme_color_override("font_color", P.PAPEL)
		anos.add_child(b)
	c.add_child(Ui.coluna([P.maquina("Anos de casa", 14, P.CINZA_PAPEL), anos], 2))
	var val := P.maquina_forte("", 15)
	var medo := P.maquina_forte("", 15, P.TINTA_PAPEL, true)
	var diz := func():
		val.text = m.dinheiro(of.salario)
		var v: float = q.interesse + clampf((of.salario / maxf(0.00001, q.salario) - 1.0) * 34.0, -40.0, 24.0)
		medo.text = "Assina na hora." if v >= Olheiros.INTERESSE_MIN + 12 else ("Deve assinar." if v >= Olheiros.INTERESSE_MIN else "Não assina assim.")
		medo.add_theme_color_override("font_color", Color("2f6b3c") if v >= Olheiros.INTERESSE_MIN else Color("8a3b2a"))
	var sl := Ui.desliza(of.salario, q.salario * 0.4, q.salario * 2.2, q.salario * 0.02, func(v): of.salario = v; diz.call())
	c.add_child(Ui.coluna([Ui.linha([Ui.cresce(P.maquina("Salário por semana", 14, P.CINZA_PAPEL)), val]), sl], 0))
	for x in [["Cachê travado", m.dinheiro(q.cache)], ["Luvas na assinatura", m.dinheiro(q.luvas)], ["Vagas na casa", "%d de %d" % [Olheiros.vagas(m) - m.olheiros.casa.size(), Olheiros.vagas(m)]]]:
		c.add_child(Ui.linha([Ui.cresce(P.maquina(x[0], 14, P.CINZA_PAPEL)), P.maquina_forte(x[1], 14)]))
	for x in q.motivos.slice(0, 4): c.add_child(P.maquina(x, 13, Color("2f6b3c") if x.begins_with("+") else Color("8a3b2a")))
	c.add_child(medo)
	diz.call()
	var b := Ui.bot("Oferecer contrato", func():
		var r := Olheiros.assinar(m, id, of)
		jogo.avisar(r.txt)
		m.salvar()
		if r.r == "assinado":
			est.sel = id
			est.aba = "casa"
		jogo.atualizar(), true)
	b.disabled = m.olheiros.casa.size() >= Olheiros.vagas(m) or q.luvas > m.estudio.caixa
	c.add_child(b)
	return Ui.margem(P.folha(c, 16), 2, 2, 4, 8)


## Teste de câmera: três tomadas e o veredito.
func _mostra_teste(id: String) -> void:
	var p := m.pessoa(id)
	var t := Elenco.talento_visto(m, id)
	var fila := Ui.linha([], 10)
	for e in [["neutro", "Tomada 1: em silêncio"], ["sorriso", "Tomada 2: boa notícia"], ["triste", "Tomada 3: despedida"]]:
		fila.add_child(Ui.coluna([Retrato.novo(m, id, 196, 236, {"expr": e[0], "cor": Color("30343c")}), Ui.rot(e[1], 13, Ui.CINZA)], 4))
	var ator: bool = int(p.bits) & 1
	var ks: Array = (Banco.ATRIB_ATOR if ator else Banco.ATRIB_TEC).duplicate()
	ks.sort_custom(func(a, b): return Elenco.atrib_visto(m, id, a) > Elenco.atrib_visto(m, id, b))
	jogo.janela(Ui.coluna([Ui.tit("Teste de câmera: " + p.nome, 40), fila, Ui.rot("A câmera confirma: %s é o que sobressai. Pode chegar %s." % [String(Banco.NOME_ATRIB[ks[0]]).to_lower(), "a %d" % int(t.v) if t.margem < 1 else "entre %d e %d" % [t.v - t.margem, minf(99, t.v + t.margem)]], 17, Ui.TINTA, false, true), Ui.bot("Voltar ao caderno", jogo._fecha_camada, true)], 14), 680, true)


# ---------------------------------------------------------------- contratados da casa

func _casa() -> Control:
	var ids: Array = m.olheiros.casa.keys().filter(func(x): return not m.pessoa(x).is_empty())
	if ids.is_empty():
		return vazio("Ninguém sob contrato", "Assine com quem os olheiros descobrirem. O cachê fica travado, e a pessoa estuda enquanto espera o papel certo.", Ui.bot("Abrir o caderno", func(): muda("aba", "caderno"), true))
	ids.sort_custom(func(a, b): return Elenco.talento_visto(m, a).v > Elenco.talento_visto(m, b).v)
	var sel: String = est.get("sel", "") if est.get("sel", "") in ids else ids[0]
	est.sel = sel
	var rg := Regua.nova(m, [sel] + ids.filter(func(x): return x != sel).slice(0, 5), 250)
	var l := Ui.coluna([], 6)
	for id in ids:
		var c: Dictionary = m.olheiros.casa[id]
		var falta := int(c.ate) - m.semana
		var sub := "emprestado até %s" % m.data_curta(c.emprestado) if c.emprestado > m.semana else ("estuda %s" % _curso_txt(c) if c.curso != "" else "sem aula")
		l.add_child(Pecas.pessoa(m, id, jogo, sub, Ui.coluna([Ui.ao_lado(Ui.rot(_entre(id), 15, Ui.TINTA, true)), Ui.ao_lado(Ui.rot("%d semanas" % falta if falta < 60 else "%d anos" % int(round(falta / 52.0)), 12, Ui.MEDIO if falta < 20 else Ui.CINZA))], 0), 46, id == sel, func(): muda("sel", id)))
	var esq := Ui.coluna([rg, Ui.rot("%d de %d vagas. A folha da casa custa %s por semana." % [ids.size(), Olheiros.vagas(m), m.dinheiro(Olheiros.folha(m))], 14, Ui.CINZA, false, true), rola("gente", l)], 10)
	return mestre("sel", esq, _contratado(sel), 400)


func _curso_txt(c: Dictionary) -> String:
	if c.curso == "idioma": return Banco.lingua(c.lingua)
	return String(Banco.olheiros.cursos[c.curso][0]).to_lower()


func _contratado(id: String) -> Control:
	var c: Dictionary = m.olheiros.casa[id]
	var p := m.pessoa(id)
	var ator: bool = int(p.bits) & 1
	var ks: Array = Banco.ATRIB_ATOR if ator else Banco.ATRIB_TEC
	var treino: Dictionary = m.vivo(id).get("treino", {})
	var cab := Ui.linha([Retrato.novo(m, id, 170, 212), Ui.cresce(Ui.coluna([Ui.tit(p.nome, 50 if String(p.nome).length() < 22 else 38), Ui.linha([Bandeira.no(p.pais, 14), Ui.rot("%d anos, na casa desde %s" % [Elenco.idade(m, id), m.data_txt(c.desde)], 15, Ui.CINZA)], 8),
		Ui.linha([Pecas.estrelas(m.fama(id), 16), Ui.rot(_sinal_fama(m.fama(id) - float(c.fama0)), 14, Ui.CINZA)], 10), _barra_contrato(c),
		Ui.linha([Pecas.numero(m.dinheiro(c.salario), "por semana", Ui.TINTA, 30), Pecas.numero(m.dinheiro(c.cache), "cachê travado", Ui.TINTA, 30), Pecas.numero(m.dinheiro(Elenco.preco(m, id)), "preço no mercado", Ui.BOM if Elenco.preco(m, id) > c.cache else Ui.CINZA, 30)], 26)], 5))], 18)
	var at := Ui.coluna([], 7)
	for k in ks:
		var v := Elenco.atrib_visto(m, id, k)
		var g: float = treino.get(k, 0.0)
		at.add_child(Ui.linha([Ui.cresce(Ui.medidor(Banco.NOME_ATRIB[k], v, 124)), Ui.larg(Ui.rot("+%s" % str(snappedf(g, 0.1)).replace(".", ",") if g > 0.05 else "", 13, Ui.BOM, true), 38)], 6))
	var aulas := Ui.fluxo([], 6)
	for k in Olheiros.cursos(m, id):
		if k == "idioma": continue
		var cu: Array = Banco.olheiros.cursos[k]
		var b := Ui.bot(cu[0], func(): Olheiros.matricular(m, id, "" if c.curso == k else k); m.salvar(); refaz())
		b.tooltip_text = "%s Sobe %s." % [cu[3], " e ".join(cu[1].map(func(a): return String(Banco.NOME_ATRIB[a]).to_lower()))]
		b.add_theme_font_size_override("font_size", 14)
		Ui.marca(b, c.curso == k)
		aulas.add_child(b)
	var fala_: Array = Array(p.linguas) + m.vivo(id).get("fala", [])
	var ls := Banco.linguas.keys().filter(func(l): return l not in fala_)
	ls.sort_custom(func(a, b): return Banco.lingua(a) < Banco.lingua(b))
	ls = ["en", "pt", "es", "fr", "ko", "ja", "it", "de", "hi", "zh"].filter(func(l): return l in ls) + ls.filter(func(l): return l not in ["en", "pt", "es", "fr", "ko", "ja", "it", "de", "hi", "zh"])
	var o := Ui.opcoes(["Aprender uma língua"] + ls.map(func(l): return Banco.lingua(l).capitalize()), ls.find(c.lingua) + 1 if c.curso == "idioma" else 0, func(n): Olheiros.matricular(m, id, "idioma" if n else "", ls[n - 1] if n else ""); m.salvar(); refaz())
	o.get_popup().max_size.y = 480
	aulas.add_child(o)
	var nota := "Sem aula agora."
	if c.curso == "idioma": nota = "%d de 44 semanas de %s." % [c.aulas, Banco.lingua(c.lingua)]
	elif c.curso != "": nota = "%s de aula. Cada atributo ganha até %d pontos." % [Mundo.semanas_txt(c.aulas), int(Olheiros.TETO_TREINO)]
	var sec := Ui.linha([Ui.cresce(secao("Como está", at)), Ui.cresce(secao("Aulas", Ui.coluna([aulas, Ui.rot(nota, 14, Ui.CINZA)], 8)))], 28)
	var usos := Ui.coluna([], 5)
	for f in m.meus("desenvolvimento"):
		for cg in Producao.cargos(f):
			if Producao.quem(f, cg) != "" or not Elenco.serve(m, id, cg, f.papeis[cg.substr(1).to_int()] if cg.begins_with("p") else {}): continue
			var ir := func():
				jogo.escalando = {"filme": f.id, "cargo": cg}
				jogo.abrir_pessoa(id)
			usos.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, f, 34), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(Producao.nome_cargo(f, cg), 15, Ui.TINTA, true)), Ui.corta(Ui.rot(f.titulo, 13, Ui.CINZA))], 0)), Ui.selo(Elenco.encaixe_visto(m, id, f, cg), 32)], 10), ir, false, 6, Ui.PAINEL))
			if usos.get_child_count() >= 5: break
		if usos.get_child_count() >= 5: break
	if usos.get_child_count() == 0: usos.add_child(Ui.rot("Nenhum papel em aberto combina agora.", 15, Ui.CINZA))
	var espera: int = 52 - (m.semana - int(c.imprensa))
	var bi := Ui.bot("Apresentar à imprensa, %s" % m.dinheiro(Olheiros.custo_imprensa(m)), func(): if Olheiros.apresentar(m, id): m.salvar(); jogo.atualizar())
	bi.disabled = espera > 0 or Olheiros.custo_imprensa(m) > m.estudio.caixa
	bi.tooltip_text = "Uma vez por ano. O público aprende o nome antes do filme." if espera <= 0 else "De novo em %s." % Mundo.semanas_txt(espera)
	var sai := Ui.bot("Encerrar o contrato", func():
		jogo.janela(Ui.coluna([Ui.tit("Encerrar o contrato?", 40), Ui.rot("%s sai da casa. A multa é de %s e a relação esfria." % [p.nome, m.dinheiro(minf(float(c.ate - m.semana), 26.0) * c.salario * 0.5)], 17, Ui.TINTA, false, true),
			Ui.linha([Ui.bot("Encerrar", func(): Olheiros.liberar(m, id); m.salvar(); jogo._fecha_camada(); jogo.atualizar(), true), Ui.bot("Manter", jogo._fecha_camada)])], 14), 520, true))
	var acoes := Ui.fluxo([bi, Ui.bot("Abrir a ficha", jogo.abrir_pessoa.bind(id)), sai], 8)
	return rola("contratado", Ui.coluna([cab, sec, secao("Papéis em aberto na casa", usos), acoes], 20))


func _sinal_fama(d: float) -> String:
	return "a fama não mudou desde a assinatura" if absf(d) < 1.0 else "%s de fama desde a assinatura" % Ui.sinal(snappedf(d, 1.0))


func _barra_contrato(c: Dictionary) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(200, 26)
	b.tooltip_text = "Contrato de %s a %s" % [m.data_txt(c.desde), m.data_txt(c.ate)]
	b.draw.connect(func():
		var w := b.size.x
		var anos := maxi(1, int(round((int(c.ate) - int(c.desde)) / 52.0)))
		var k := (m.semana - int(c.desde)) / maxf(1.0, int(c.ate) - int(c.desde))
		for i in anos:
			var x0 := w * i / anos
			b.draw_rect(Rect2(x0, 4, w / anos - 3, 8), Ui.CAMPO)
			var cheio := clampf(k * anos - i, 0.0, 1.0)
			b.draw_rect(Rect2(x0, 4, (w / anos - 3) * cheio, 8), Ui.destaque)
		b.draw_string(Ui.texto, Vector2(0, 25), Fala.t("contrato até %s" % m.data_curta(c.ate)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Ui.CINZA))
	return b


# ---------------------------------------------------------------- equipe

func _equipe() -> Control:
	var esq := Ui.coluna([], 14)
	esq.add_child(secao("Sua equipe (%d de %d)" % [m.olheiros.equipe.size(), Olheiros.maximo(m)], _fichas(m.olheiros.equipe, true)))
	esq.add_child(Ui.rot("Cada nível do setor de elenco abre mais uma vaga.", 14, Ui.CINZA))
	esq.add_child(secao("Procurando trabalho", _fichas(m.olheiros.candidatos, false)))
	var dir := Ui.coluna([], 10)
	var rv := Olheiros.revelacoes(m)
	if rv.is_empty(): dir.add_child(Ui.rot("Quando alguém descoberto por você estrear, o nome aparece aqui com o caminho da fama.", 15, Ui.CINZA, false, true))
	for id in rv.slice(0, 14):
		var e := m.vivo(id)
		var de: float = e.entrou_com
		dir.add_child(Pecas.pessoa(m, id, jogo, "fama %d quando chegou, %d hoje" % [int(de), int(m.fama(id))], Pecas.estrelas(m.fama(id), 13), 46))
	return Ui.linha([Ui.enche(rola("equipe2", esq), 1.9), Ui.enche(rola("revel", secao("Revelados pela casa", dir)))], 28)


func _fichas(l: Array, minha: bool) -> Control:
	var g := Ui.grade(2, [], 12)
	for s in l:
		var j: Array = Banco.olheiros.jeitos[s.jeito]
		var t := Ui.coluna([Ui.corta(Ui.rot(s.nome, 18, Ui.TINTA, true)), Ui.linha([Bandeira.no(s.iso, 12), Ui.rot("%s, %d anos" % [Banco.pais(s.iso), m.ano() - int(s.nasc)], 14, Ui.CINZA)], 6), _medida("Olho", s.olho), _medida("Faro", s.faro)], 4)
		Ui.cresce(t)
		var gosto: Array = Banco.olheiros.gosto.get(s.jeito, []).filter(func(k): return m.ano() >= int(Banco.olheiros.fontes[k].de) and m.ano() <= int(Banco.olheiros.fontes[k].ate)).map(func(k): return String(Banco.olheiros.fontes[k].nome).to_lower())
		var c := Ui.coluna([Ui.linha([Retrato.novo(m, gente(s), 92, 116), t], 14), Ui.rot("%s. %s" % [j[0], j[1]], 15, Ui.TINTA, false, true)], 8)
		if gosto: c.add_child(Ui.rot("Rende mais em %s." % ", ".join(gosto), 14, Ui.CINZA, false, true))
		c.add_child(Ui.linha([Ui.rot("Contatos", 13, Ui.CINZA), _bandeiras(s.contatos, 13)], 8))
		var pe := Ui.linha([Ui.cresce(Ui.rot("%s por semana%s" % [m.dinheiro(s.salario), ", %d %s" % [s.achados, "relatório" if s.achados == 1 else "relatórios"] if minha else ""], 14, Ui.CINZA))], 8)
		if minha:
			pe.add_child(Ui.bot("Dispensar", func(): Olheiros.dispensar(m, s.id); m.salvar(); refaz()))
		else:
			var b := Ui.bot("Contratar", func():
				if Olheiros.contratar(m, s.id):
					est.olheiro = s.id
					est.aba = "buscas"
					m.salvar()
				refaz())
			b.disabled = m.olheiros.equipe.size() >= Olheiros.maximo(m)
			b.tooltip_text = "A equipe está completa." if b.disabled else ""
			pe.add_child(b)
		c.add_child(pe)
		g.add_child(Ui.cresce(Ui.painel(c, 14)))
	if l.is_empty(): return Ui.rot("Ninguém por enquanto.", 15, Ui.CINZA)
	return g
