class_name ElencoGrupo
extends RefCounted
## Ao lado das vagas: o que o elenco tem de bom e de estranho como grupo, a química dos dois principais e as falas pequenas.

static func monta(t: Tela, f: Dictionary, pode: bool) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 18)
	var l := Conjunto.leitura(m, f)
	var linhas := Ui.coluna([], 8)
	if f.papeis[0].ator and f.papeis[1].ator:
		var q := Producao.quimica(m, f)
		linhas.add_child(_linha("coracao", "Entre %s e %s: %s." % [m.pessoa(f.papeis[0].ator).nome, m.pessoa(f.papeis[1].ator).nome, "faísca em cena" if q > 5 else ("boa parceria" if q > 1 else ("cada um na sua" if q > -1.5 else "não combinam"))], q * 0.9))
	for x in l: linhas.add_child(_linha("ok" if x.v > 0 else "alerta", x.texto, x.v))
	if linhas.get_child_count() == 0: linhas.add_child(Ui.rot("Com dois nomes contratados já dá para ver se o grupo funciona.", 14, Ui.CINZA, false, true))
	c.add_child(Tela.secao("O grupo em cena", linhas))
	var ap := Ui.coluna([], 6)
	if f.fase == "desenvolvimento":
		for i in Conjunto.NIVEIS.size():
			var n: Dictionary = Conjunto.NIVEIS[i]
			var preco := Conjunto.custo(f, i)
			var tx := Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(n.nome, 15, Ui.TINTA, true)), Ui.rot(m.dinheiro(preco) if preco > 0 else "Sem custo extra", 13, Ui.CINZA)], 6), Ui.rot(n.texto, 13, Ui.CINZA, false, true)], 1)
			ap.add_child(Ui.clicavel(tx, func(): f.apoio_nivel = i; m.salvar(); t.jogo.atualizar(), Conjunto.nivel(f) == i, 8, Ui.PAINEL))
		ap.add_child(Ui.rot("%d falas pequenas e %d figurantes, escalados quando a pré-produção começar." % [Conjunto.quantas_pontas(f), Conjunto.figurantes(m, f)], 13, Ui.CINZA, false, true))
	elif f.get("apoio", []):
		for x in f.apoio:
			var p := m.pessoa(x.id)
			ap.add_child(Ui.clicavel(Ui.linha([Retrato.novo(m, x.id, 30, 34), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(p.nome, 14, Ui.TINTA, true)), Ui.corta(Ui.rot(x.nome, 13, Ui.CINZA))], 0))], 8), t.jogo.abrir_pessoa.bind(x.id), false, 4))
		ap.add_child(Ui.rot("E mais %d figurantes ao fundo." % int(f.get("figurantes", 0)), 13, Ui.CINZA))
	else: ap.add_child(Ui.rot("Este filme foi feito antes de a casa guardar as fichas do elenco de apoio.", 13, Ui.CINZA, false, true))
	c.add_child(Tela.secao("Elenco de apoio", ap))
	return c


static func _linha(icone: String, texto: String, v: float) -> Control:
	var cor := Ui.BOM if v > 0.0 else (Ui.CINZA if v > -1.4 else Ui.RUIM)
	var ic := Icone.no(icone, 18, cor)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return Ui.linha([ic, Ui.cresce(Ui.rot(texto, 14, Ui.TINTA, false, true))], 8)


## Os quatro chefes de equipe numa linha só, para o elenco ficar com o espaço grande.
static func chefia(t: Tela, f: Dictionary, pode: bool, trocar: Callable) -> Control:
	var m: Mundo = t.m
	var g := Ui.grade(2, [], 8)
	for c in ["direcao", "fotografia", "musica", "montagem"]:
		var id := Producao.quem(f, c)
		var l := Ui.linha([], 10)
		if id:
			var k := Producao.contrato(f, c)
			l.add_child(Retrato.novo(m, id, 46, 54))
			l.add_child(Ui.cresce(Ui.coluna([Ui.rot(Producao.nome_cargo(f, c), 13, Ui.CINZA), Ui.corta(Ui.rot(m.pessoa(id).nome, 16, Ui.TINTA, true)),
				Ui.corta(Ui.rot(m.dinheiro(k.cache) + (" + %s%%" % str(k.pct).replace(".", ",") if k.pct > 0 else ""), 13, Ui.CINZA))], 0)))
			l.add_child(Ui.selo(Elenco.encaixe_visto(m, id, f, c), 34))
			if pode: l.add_child(Ui.bot("Sair" if id == Fundador.ID else "Trocar", trocar.bind(c, id)))
			g.add_child(Ui.cresce(Ui.clicavel(l, t.jogo.abrir_pessoa.bind(id), false, 7, Ui.PAINEL)))
		else:
			l.add_child(Icone.no("mais", 26, Ui.destaque))
			l.add_child(Ui.cresce(Ui.coluna([Ui.rot(Producao.nome_cargo(f, c), 16, Ui.TINTA, true), Ui.corta(Ui.rot({"direcao": "Comanda o set inteiro", "fotografia": "Luz e câmera", "musica": "Trilha original", "montagem": "O ritmo final"}[c], 13, Ui.CINZA))], 0)))
			g.add_child(Ui.cresce(Ui.clicavel(l, t.jogo.escalar.bind(f.id, c) if pode else func(): pass, false, 13, Ui.PAINEL)))
	return g
