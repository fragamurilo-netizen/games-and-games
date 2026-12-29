class_name FilmeSet
extends RefCounted
## O que está acontecendo com o filme agora: pré, set ao vivo, ilha de edição ou a lata pronta na prateleira.

static func monta(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	match f.fase:
		"pronto": return _pronto(t, f)
		"pos":
			var c := Ui.coluna([_quadro(t, f, _ultima(f)), Ui.rot("O material está na ilha de edição. Dá para mexer no corte e testar com o público antes de ficar pronto.", 16, Ui.CINZA, false, true), Ui.linha([Ui.bot("Abrir a ilha de edição", func(): t.jogo.ir("montagem"), true), Ui.bot("Desenhar a capa", func(): t.jogo.ir("atelie"))])], 12)
			return Ui.linha([Ui.enche(c, 1.5), Ui.enche(_diario(m, f), 1.0)], 22)
	# set ao vivo: a cena da vez, ou outra que se queira visitar
	var vez := _proxima(f)
	var k: int = clampi(int(t.est.get("cena_" + f.id, vez)), 0, f.cenas.size() - 1)
	var c: Dictionary = f.cenas[k]
	var palco := SetIso.novo(t.jogo, f, k)
	Ui.enche(palco)
	var ir := func(d: int): t.muda("cena_" + f.id, posmod(k + d, f.cenas.size()))
	var sit := "é a próxima a rodar" if k == vez and int(c.filmada) < 0 else ("filmada, nota %d" % int(c.nota) if int(c.filmada) >= 0 else "ainda não filmada")
	var ab: String = Banco.roteiros.abordagens[c.abordagem].nome if c.abordagem != "" else "a direção decide na hora"
	var tx := Ui.coluna([Ui.corta(Ui.rot("Cena %d de %d: %s" % [k + 1, f.cenas.size(), c.nome], 18, Ui.TINTA, true)), Ui.corta(Ui.rot("%s, %s. %s. Jeito de filmar: %s." % ["Externa" if c.ext else "Interna", "noite" if c.noite else "dia", sit[0].to_upper() + sit.substr(1), ab.to_lower()], 15, Ui.CINZA))], 1)
	var esq := Ui.coluna([palco, Ui.linha([Ui.bot_ic("voltar", ir.bind(-1), "Cena anterior", 18), Ui.bot_ic("avante", ir.bind(1), "Próxima cena", 18), Ui.cresce(tx), Ui.bot("Planejar as cenas", func(): t.muda("aba", "cenas"))], 10)], 10)
	return Ui.linha([Ui.enche(esq, 2.1), Ui.enche(_diario(m, f), 1.0)], 22)


static func _proxima(f: Dictionary) -> int:
	for k in f.cenas.size(): if int(f.cenas[k].filmada) < 0: return k
	return f.cenas.size() - 1


static func _ultima(f: Dictionary) -> int:
	var b := 0
	for k in f.cenas.size(): if f.cenas[k].nota > f.cenas[b].nota: b = k
	return b


static func _quadro(t: Tela, f: Dictionary, k: int) -> Control:
	var q := TextureRect.new()
	q.texture = Quadro.textura(t.m, f, k, 900)
	q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Ui.enche(q)
	return q


static func _diario(m: Mundo, f: Dictionary) -> Control:
	var c := Ui.coluna([Pecas.maquina_forte("DIÁRIO DE FILMAGEM", 17)], 8)
	for d in f.diario.slice(0, 14): c.add_child(FolhaRoteiro._par(Ui.larg(Pecas.maquina_forte(m.data_curta(d[0]), 13, Color("8a3b2a")), 96), Pecas.maquina(d[1], 14)))
	if f.diario.is_empty(): c.add_child(Pecas.maquina("A equipe ainda está preparando cenários, figurinos e o plano de filmagem.", 15, Pecas.CINZA_PAPEL))
	return Tela.rola("diario", Ui.margem(Pecas.folha(c, 20), 6, 4, 10, 12))


static func _pronto(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	var ver := Bilheteria.leitura(m, f)
	var c := Ui.coluna([Ui.linha([Pecas.numero(str(int(ver.critica)), "crítica esperada", Ui.cor_nota(ver.critica), 72), Pecas.numero(str(int(ver.publico)), "público esperado", Ui.cor_nota(ver.publico), 72), Ui.rot("Leitura da casa, com erro de até %d pontos. A sessão-teste diminui essa dúvida." % int(ver.margem), 15, Ui.CINZA, false, true)], 30)], 16)
	var passos := [["tesoura", "Testar com o público", "Uma plateia vê o filme e aponta o que incomoda." if f.testado.is_empty() else "Plateia deu %d. Dá para testar de novo." % f.testado.publico, "montagem", not f.testado.is_empty()],
		["pincel", "Desenhar a capa", "Cartaz atual com nota %d." % int(f.capa_nota) if f.capa_nota > 0 else "Sem cartaz ainda. O departamento de arte cuida se você não quiser.", "atelie", f.capa_nota > 0],
		["play", "Soltar o trailer", ("No ar, com nota %d." % int(f.trailer.nota) if int(f.get("trailer", {}).get("solto", -1)) >= 0 else "Escolha as cenas, a música e o que ele promete."), "montagem", int(f.get("trailer", {}).get("solto", -1)) >= 0],
		["globo", "Inscrever num festival", "Inscrito" if f.get("fest_fase", "") != "" else "Um prêmio antes da estreia muda a carreira do filme.", "viagens", f.get("fest_fase", "") != ""],
		["bilhete", "Marcar a estreia", "Estreia em %s" % m.data_txt(f.data) if f.data >= 0 else "Data, circuito, países e campanha.", "mercado", f.data >= 0]]
	for p in passos:
		var tx := Ui.coluna([Ui.rot(p[1], 19, Ui.TINTA, true), Ui.rot(p[2], 15, Ui.CINZA)], 1)
		Ui.cresce(tx)
		c.add_child(Ui.clicavel(Ui.linha([Icone.no(p[0], 34, Ui.BOM if p[4] else Ui.destaque), tx, Icone.no("avante", 18, Ui.CINZA)], 18), func():
			if p[0] == "play": t.jogo.estado("montagem").ver = "trailer"
			t.jogo.ir(p[3]), false, 14, Ui.PAINEL))
	return Ui.linha([Ui.enche(c, 1.2), Ui.enche(_quadro(t, f, _ultima(f)))], 24)
