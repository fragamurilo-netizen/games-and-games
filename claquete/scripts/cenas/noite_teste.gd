class_name NoiteTeste
extends Noite
## Teste aberto de elenco: a fila de desconhecidos sobe ao palco, um por vez, diante da direção. No fim, a lista de quem combina
## mais com o papel, com o caminho direto para a proposta. p: {filme, cargo, ids}.

const FILA := Vector2(16.4, 4.6)
const POSES := {"acao": ["luta", "corre", "fala"], "aventura": ["corre", "fala", "acena"], "comedia": ["fala", "celebra", "danca"], "drama": ["fala", "reza", "parado"], "romance": ["fala", "reza", "acena"], "suspense": ["fala", "parado", "anda"], "terror": ["fala", "reza", "corre"],
	"ficcao": ["fala", "parado", "luta"], "fantasia": ["fala", "acena", "luta"], "musical": ["danca", "microfone", "celebra"], "policial": ["fala", "parado", "luta"], "historico": ["fala", "acena", "parado"]}

var f: Dictionary
var papel: Dictionary
var ids: Array
var gente := {}                ## id -> Figurante
var mesa: Array[Figurante] = []
var corpo: VBoxContainer
var tira: HFlowContainer
var no_palco := ""


func ceu_cores() -> Array:
	return [Color("0b0d12"), Color("15181f")]


func monta() -> void:
	f = m.filmes[p.filme]
	pular = "Ver o resultado"
	papel = f.papeis[String(p.cargo).substr(1).to_int()]
	ids = p.ids.duplicate()
	cena.dens = 2.0
	cena.mundo = Rect2(0, 0, 23, 20)
	var d: Dictionary = CenarioIso.SETS.palco
	var des := CenarioIso.new(d, {"set": "palco", "noite": false, "fora": false, "claro": false, "digital": false, "trilho": false, "mundo": cena.mundo, "marcas": [CenarioIso.MEIO]})
	cena.piso("teste", func(i: Iso): des.chao(i), 9.5)
	_movel("piano", 11.4, 4.9)
	_movel("refletor", 14.4, 4.4)
	_movel("refletor", 5.6, 11.6)
	for k in 3: _movel("mesa", 7.0 + k * 2.1, 13.0)
	for i in ids.size(): _movel("cadeira", FILA.x + (i % 2) * 1.5, FILA.y + (i / 2) * 1.7)
	poca(CenarioIso.MEIO.x, CenarioIso.MEIO.y, 4.6, Color(1.0, 0.86, 0.6, 0.5))
	var dir: String = f.equipe.get("direcao", {}).get("id", "")
	for k in 3:
		var g: Figurante = null
		if k == 1 and dir != "":
			g = _candidato(dir, 9.0, 14.7)
			g.nome = m.pessoa(dir).nome
		else: g = plateia(41 + k, false)
		g.gx = 7.9 + k * 2.1
		g.gy = 14.8
		g.faz("escreve", 270.0)
		g.self_modulate = Color(0.6, 0.64, 0.78)
		mesa.append(g)
	for i in ids.size():
		var g := _candidato(ids[i], FILA.x + 0.35 + (i % 2) * 1.5, FILA.y + 0.4 + (i / 2) * 1.7)
		g.faz("senta", 90.0)
		g.self_modulate = Color(0.6, 0.64, 0.78)
		gente[ids[i]] = g
	enquadra(11.2, 9.6, 1.5, 2.0, true)
	corpo = Ui.enche(Ui.coluna([], 10))
	tira = Ui.fluxo([], 6)
	lado.add_child(cabeca("Teste aberto", "%s, em %s" % [papel.nome, f.titulo]))
	lado.add_child(corpo)
	lado.add_child(tira)
	passo(2.8, _abre)
	for i in ids.size(): passo(5.4, _sobe.bind(i))
	passo(0.4, fim)


func _movel(n: String, x: float, y: float) -> void:
	var ano := m.ano()
	var sp := cena.objeto("teste|%s|%d" % [n, ano / 6], x, y, Mobilia.PLANTA[n].map(func(v): return v * SetIso.AMPLIA), func(i: Iso):
		i.e *= SetIso.AMPLIA
		Mobilia.desenha(i, n, {"ano": ano}))
	sp.self_modulate = Color(0.7, 0.74, 0.86) if Vector2(x, y).distance_to(CenarioIso.MEIO) > 5.0 else Color.WHITE


## Roupa do dia a dia, a mesma do retrato.
func _candidato(id: String, x: float, y: float) -> Figurante:
	var q := m.pessoa(id)
	return cena.anda(Figurante.fino(Figurino.ficha(q, m.ano()), {"idade": Figurino.idade(q, m.ano()), "roupa": Figurino.traje(q, m.ano()), "fiel": true}, x, y))


func _abre() -> void:
	som("pizzicato", -10.0)
	mostra(Ui.coluna([Ui.rot("%d pessoas na fila, quase todas sem nenhum crédito." % ids.size(), 20, Ui.TINTA, true, true), Ui.rot("Cada uma tem um minuto no palco. A nota é uma primeira impressão: um teste de câmera ou o trabalho no set diz mais.", 16, Ui.CINZA, false, true)], 6), corpo)


func _sobe(i: int) -> void:
	_desce()
	var id: String = ids[i]
	no_palco = id
	var g: Figurante = gente[id]
	var o := CenarioIso.MEIO
	var pose: String = POSES[f.genero][hash([id, f.id]) % 3]
	g.veloc = 3.6
	g.ritmo = 1.8
	g.vai([Vector2(15.2, 8.4), o] as Array[Vector2], "anda", func():
		g.self_modulate = Color.WHITE
		if pose in ["corre", "anda"]: g.vai([o + Vector2(-1.8, 0), o + Vector2(1.6, 0.4), o] as Array[Vector2], pose, g.faz.bind("fala", 45.0))
		else: g.faz(pose, 45.0))
	for x in mesa: x.faz("escreve", 270.0)
	som("prato", -22.0)
	mostra(_quem(id), corpo)
	_marca(id)


func _desce() -> void:
	if no_palco == "": return
	var g: Figurante = gente[no_palco]
	var i := ids.find(no_palco)
	g.self_modulate = Color(0.6, 0.64, 0.78)
	g.vai([Vector2(15.2, 8.4), Vector2(FILA.x + 0.35 + (i % 2) * 1.5, FILA.y + 0.4 + (i / 2) * 1.7)] as Array[Vector2], "anda", g.faz.bind("senta", 90.0))
	if _nota(no_palco) >= 62.0: for x in mesa: x.faz("aplaude_s", 270.0)
	no_palco = ""


func _nota(id: String) -> float:
	return Elenco.encaixe_visto(m, id, f, p.cargo)


func _quem(id: String) -> Control:
	var q := m.pessoa(id)
	var t := Ui.tit(q.nome, 34, Ui.AMARELO)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var v := Elenco.talento_visto(m, id)
	var n := _nota(id)
	return Ui.coluna([Ui.linha([Retrato.novo(m, id, 168, 210), Ui.cresce(Ui.coluna([t, Ui.linha([Bandeira.no(q.pais, 14), Ui.rot("%d anos, %d,%02d m" % [Elenco.idade(m, id), int(q.altura) / 100, int(q.altura) % 100], 16)], 8), Ui.rot("Forte em %s." % " e ".join(q.fortes.slice(0, 2).map(func(g): return Banco.genero(g).to_lower())), 15, Ui.CINZA, false, true)], 6))], 16),
		Ui.linha([Pecas.numero(str(int(n)), "combina com o papel", Ui.cor_nota(n), 52), Pecas.numero("%d a %d" % [maxf(1, v.v - v.margem), minf(99, v.v + v.margem)], "talento aparente", Ui.TINTA, 52)], 30), Ui.rot(_impressao(n), 16, Ui.TINTA, false, true)], 12)


func _impressao(n: float) -> String:
	if n >= 72: return "A mesa parou de escrever para olhar."
	if n >= 60: return "Boa presença. Ninguém pediu para encerrar antes do minuto."
	if n >= 48: return "Funciona em parte. Há trabalho pela frente."
	return "Obrigado, a próxima pessoa, por favor."


## Miniaturas de quem já passou, para comparar sem esperar o fim.
func _marca(id: String) -> void:
	tira.add_child(Ui.coluna([Retrato.novo(m, id, 44, 52), Ui.rot(str(int(_nota(id))), 14, Ui.cor_nota(_nota(id)), true)], 1))


func fim() -> void:
	if acabou: return
	_desce()
	super()
	tira.visible = false
	var l := Ui.coluna([], 6)
	var ordem := ids.duplicate()
	ordem.sort_custom(func(a, b): return _nota(a) > _nota(b))
	for id in ordem:
		var q := m.pessoa(id)
		var tx := Ui.coluna([Ui.corta(Ui.rot(q.nome, 17, Ui.TINTA, true)), Ui.rot("%d anos, %s" % [Elenco.idade(m, id), Banco.pais(q.pais)], 14, Ui.CINZA)], 0)
		Ui.cresce(tx)
		l.add_child(Ui.clicavel(Ui.linha([Retrato.novo(m, id, 44, 52), tx, Pecas.numero(str(int(_nota(id))), "encaixe", Ui.cor_nota(_nota(id)), 30)], 12), _escolhe.bind(id), false, 8, Ui.PAINEL))
	mostra(Ui.enche(Ui.coluna([Ui.rot("Quem chamar para conversar?", 20, Ui.TINTA, true), Tela.rola("teste", l)], 8)), corpo)
	for g in gente.values(): g.faz("parado", 90.0)
	acorde([0, 4, 7], "cordas", -14.0)


func _escolhe(id: String) -> void:
	jogo._fecha_camada()
	jogo.escalando = {"filme": f.id, "cargo": p.cargo}
	jogo.abrir_pessoa(id)


func saidas() -> Array:
	return [Ui.espaco(), Ui.bot("Ninguém desta vez", func(): jogo._fecha_camada(), true)]
