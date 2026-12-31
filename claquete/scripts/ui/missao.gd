class_name Missao
extends RefCounted
## A missão na tela: o que a Lia diz na moldura, a lista de objetivos, o carimbo de cada passo cumprido,
## a hora de fechar a lata e o que a pessoa leva dela. As regras moram em Campanha.

const CREME := Color("f6e9d8")


## O título de cima: "Lata 2 · Silêncio no Set" ou o nome do guia.
static func cabeca(m: Mundo) -> String:
	var c := Campanha.de(m)
	var l := Campanha.lata(c.get("cap", ""))
	return "Lata %d · %s" % [Campanha.numero(l.id), l.titulo] if Campanha.e_lata(m) else String(l.get("titulo", ""))


## O passo de agora, no formato das tarefas da Lia. Vazio quando não há lata nem guia.
static func tarefa(m: Mundo) -> Dictionary:
	if m == null or not Campanha.ativa(m): return {}
	var os := Campanha.objetivos(m).filter(func(o): return not o.get("bonus", false))
	var feitos: int = os.filter(func(o): return o.feito).size()
	var o := Campanha.proximo(m)
	if o.is_empty():
		var n := Campanha.estrelas(m)
		return {"id": "missao:pronta:%d" % n, "sobre": cabeca(m), "titulo": "Lata pronta, com %d de 3 estrelas" % n, "pronta": true, "lugar": "", "aba": "",
			"txt": "Feche a lata para guardar o que ganhou, ou continue atrás dos bônus." if n < 3 else "Tudo cumprido. Feche a lata para guardar as três estrelas."}
	var txt: String = o.dica
	if o.quanto != "": txt += " (%s)" % o.quanto
	return {"id": "missao:%s:%s" % [o.id, o.quanto], "sobre": "%s · passo %d de %d" % [cabeca(m), feitos + 1, os.size()], "curto": "Passo %d de %d" % [feitos + 1, os.size()], "titulo": o.txt, "txt": txt, "lugar": o.get("lugar", ""), "aba": o.get("aba", ""), "o": o}


## Leva ao lugar do passo, já na aba certa.
static func ir(j, t: Dictionary) -> void:
	if t.get("lugar", "") == "": return
	if j.camada.visible: j._fecha_camada()
	if t.get("aba", "") != "": j.estado(t.lugar).aba = t.aba
	j.ir(t.lugar)


## Chamado sempre que a tela se refaz: carimba o que foi cumprido e avisa quando a lata fica pronta ou emperra.
static func confere(j) -> void:
	var m: Mundo = j.m
	if m == null or not Campanha.ativa(m): return
	var novos := Campanha.conferir(m)
	if novos:
		Sons.toque("carimbo", 0.7)
		j.avisar("Feito: %s" % novos[0].txt if novos.size() == 1 else "Feitos: %s" % " · ".join(novos.map(func(o): return o.txt)), "q_rotulo")
	var c: Dictionary = m.estudio.campanha
	if c.cap == Campanha.GUIA:
		if Campanha.pronta(m):
			Campanha.fechar(m)
			j.avisar("Primeiro filme na rua. Daqui em diante, a casa é sua. A campanha ensina o resto.", "primeiro")
		return
	if j.camada.visible or not m.pendencias.is_empty(): return
	if Campanha.pronta(m) and "pronta" not in c.vistos:
		c.vistos.append("pronta")
		pronta(j)
	elif Campanha.perdeu(m): emperrou(j)


## Primeira coisa que a pessoa vê ao entrar numa lata: o que ela pede.
static func boas_vindas(j) -> void:
	abrir(j)


static func _estrelas(n: int, tam := 44) -> Control:
	var l := Ui.linha([], 6)
	l.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in 3: l.add_child(Icone.no("estrela", tam, Color("d99a1c") if k < n else Color(0.5, 0.45, 0.4, 0.45)))
	return l


## A lista inteira: principais e bônus, o prazo e os comandos da lata.
static func abrir(j) -> void:
	var m: Mundo = j.m
	if not Campanha.ativa(m): return
	j.define_veloc(0)
	var c := Campanha.de(m)
	var l := Campanha.lata(c.cap)
	var lata := Campanha.e_lata(m)
	var atual := Campanha.proximo(m)
	var col := Ui.coluna([], 3)
	for o in Campanha.objetivos(m):
		var bonus: bool = o.get("bonus", false)
		var agora: bool = not atual.is_empty() and o.id == atual.id
		var ic := Icone.no("ok" if o.feito else ("estrela" if bonus else "avante"), 18, Ui.BOM if o.feito else (Ui.AMARELO if bonus or agora else Ui.CINZA))
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var tx := Ui.coluna([Ui.rot(o.txt, 17, Ui.CINZA if o.feito else Ui.TINTA, agora, true)], 1)
		if agora or (bonus and not o.feito): tx.add_child(Ui.rot(o.dica + (" (%s)" % o.quanto if o.quanto != "" else ""), 14, Ui.CINZA, false, true))
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var linha := Ui.linha([ic, tx], 10)
		if not o.feito and o.get("lugar", "") != "":
			var b := Ui.bot("Ir", func(): ir(j, o))
			b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			linha.add_child(b)
		if bonus and col.get_child_count() and not col.get_child(col.get_child_count() - 1).has_meta("bonus"):
			col.add_child(Ui.margem(Ui.sobretitulo("Bônus: uma estrela cada", Ui.AMARELO, 12), 0, 8, 0, 0))
		var caixa := Ui.painel(linha, 9, Ui.PAINEL2 if agora else Color.TRANSPARENT)
		if bonus: caixa.set_meta("bonus", true)
		col.add_child(caixa)
	var cab := Ui.coluna([Ui.sobretitulo(("Lata %d   ·   %s, %d" % [Campanha.numero(l.id), Sedes.nome(l.cidade), int(l.ano)]) if lata else "Guia da Lia", Ui.AMARELO, 13), Ui.tit(l.titulo, 40)], -3)
	var topo := Ui.linha([Ui.cresce(cab)], 12)
	if lata:
		var p := Campanha.prazo(m)
		var relogio := Ui.coluna([Ui.ao_lado(Ui.tit(str(p), 34, Ui.RUIM if p <= 8 else Ui.TINTA)), Ui.ao_lado(Ui.rot("semanas para fechar", 13, Ui.CINZA))], -5)
		topo.add_child(_estrelas(Campanha.estrelas(m), 30))
		topo.add_child(relogio)
	var rola := Ui.rola(col)
	rola.custom_minimum_size.y = minf(540.0 if not Ui.cel else 360.0, 58.0 * Campanha.objetivos(m).size() + 110.0)
	var pe := Ui.linha([], 10)
	if lata and Campanha.pronta(m): pe.add_child(Ui.bot("Fechar a lata", func(): fechar(j), true))
	pe.add_child(Ui.bot("Voltar à partida", j._fecha_camada, not (lata and Campanha.pronta(m))))
	pe.add_child(Ui.espaco())
	if lata: pe.add_child(Ui.bot("Sair para a cabine", func(): sair(j)))
	else: pe.add_child(Ui.bot("Dispensar o guia", func():
		Campanha.fechar(m)
		j._fecha_camada()
		j.atualizar()))
	j.janela(Ui.coluna([topo, rola, pe], 12), 700, true)


## Os objetivos principais caíram: fechar agora ou ir atrás das estrelas que faltam.
static func pronta(j) -> void:
	var m: Mundo = j.m
	j.define_veloc(0)
	Sons.toque("sino", 0.7)
	var n := Campanha.estrelas(m)
	var faltam := Campanha.objetivos(m).filter(func(o): return o.get("bonus", false) and not o.feito)
	var txt := "Os objetivos da lata estão cumpridos. Feche agora para guardar a estrela e a herança."
	if faltam: txt = "Os objetivos da lata estão cumpridos. Dá para fechar agora ou continuar atrás dos bônus: restam %d semanas." % Campanha.prazo(m)
	var col := Ui.coluna([Ui.ao_lado(Ui.sobretitulo(cabeca(m), Ui.AMARELO, 13), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.tit("Lata pronta", 54), HORIZONTAL_ALIGNMENT_CENTER), _estrelas(n, 56),
		Ui.ao_lado(Ui.rot(txt, 17, Ui.TINTA, false, true), HORIZONTAL_ALIGNMENT_CENTER)], 8)
	for o in faltam: col.add_child(Ui.ao_lado(Ui.rot("Bônus: " + o.txt, 15, Ui.CINZA, false, true), HORIZONTAL_ALIGNMENT_CENTER))
	var pe := Ui.linha([Ui.espaco(), Ui.bot("Fechar a lata", func(): fechar(j), true)], 12)
	if faltam: pe.add_child(Ui.bot("Continuar jogando", j._fecha_camada))
	pe.add_child(Ui.espaco())
	col.add_child(Ui.margem(pe, 0, 10, 0, 0))
	j.janela(col, 620, true)


## O prazo acabou ou a casa fechou antes da hora.
static func emperrou(j) -> void:
	var m: Mundo = j.m
	j.define_veloc(0)
	var id: String = Campanha.de(m).cap
	var falta := Campanha.proximo(m)
	var motivo := "A casa fechou as portas antes de terminar." if m.fim != "" else "As %d semanas da lata acabaram." % int(Campanha.lata(id).prazo)
	var col := Ui.coluna([Ui.ao_lado(Ui.sobretitulo(cabeca(m), Ui.AMARELO, 13), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Ui.tit("O filme emperrou no projetor", 44), HORIZONTAL_ALIGNMENT_CENTER),
		Ui.ao_lado(Ui.rot("%s Faltou: %s. O seu Nicanor rebobina e você tenta de novo, sabendo onde aperta." % [motivo, Fala.t(String(falta.get("txt", ""))).to_lower()], 17, Ui.TINTA, false, true), HORIZONTAL_ALIGNMENT_CENTER),
		Ui.margem(Ui.linha([Ui.espaco(), Ui.bot("Tentar de novo", func(): recomecar(j, id), true), Ui.bot("Voltar à cabine", func(): sair(j, false)), Ui.espaco()], 12), 0, 10, 0, 0)], 10)
	j.janela(col, 640, true)


static func recomecar(j, id: String) -> void:
	var m := Campanha.comecar(id)
	if m == null or not m.assumir_vaga(): return
	j.iniciar(m)
	abrir(j)


## Volta para a cabine. Com guarda = true a lata fica pela metade, para continuar depois.
static func sair(j, guarda := true) -> void:
	var id: String = Campanha.de(j.m).get("cap", "")
	if guarda:
		if j.m.salvar() != OK:
			j.avisar("Falha ao salvar. Confira o espaço livre.")
			return
	elif Mundo.existe(Campanha.VAGA): Mundo.apagar(Campanha.VAGA)
	j.mostrar_menu()
	SalaCampanha.abrir(j, id)


## Fecha a lata: grava o que foi ganho, passa a sessão de encerramento e mostra o prêmio.
static func fechar(j) -> void:
	var m: Mundo = j.m
	var l := Campanha.lata(Campanha.de(m).cap)
	var g := Campanha.fechar(m)
	if Mundo.existe(Campanha.VAGA): Mundo.apagar(Campanha.VAGA)
	j.mostrar_menu()
	Cinejornal.passar(j, l.fecha, func(): premio(j, l, g))


## O que a lata deixou: as estrelas, o cartaz do filme, a herança e a porta da próxima.
static func premio(j, l: Dictionary, g: Dictionary) -> void:
	Sons.toque("aplauso", 0.6)
	var n := Campanha.numero(l.id)
	var ficha := Campanha.feita(l.id)
	var prox: Dictionary = Campanha.latas()[n] if n < Campanha.latas().size() else {}
	var esq := Ui.coluna([], 6)
	if not ficha.get("capa", {}).is_empty():
		var capa := TextureRect.new()
		capa.texture = Capa.textura(ficha.capa, 320)
		capa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		capa.custom_minimum_size = Vector2(190, 285) if not Ui.cel else Vector2(120, 180)
		capa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		esq.add_child(capa)
		esq.add_child(Ui.ao_lado(Ui.rot(ficha.titulo, 16, Ui.TINTA, true, true), HORIZONTAL_ALIGNMENT_CENTER))
		esq.add_child(Ui.ao_lado(Ui.rot("Crítica %d · %s" % [int(ficha.get("critica", 0)), ficha.get("renda", "")], 14, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER))
	var dir := Ui.coluna([Ui.sobretitulo("Lata %d fechada em %d semanas" % [n, int(g.get("semanas", ficha.get("semanas", 0)))], Ui.AMARELO, 13), Ui.tit(l.titulo, 46), _estrelas(int(g.estrelas), 52)], 4)
	if int(g.estrelas) < int(g.melhor): dir.add_child(Ui.rot("Sua melhor marca nesta lata continua sendo %d estrelas." % int(g.melhor), 14, Ui.CINZA, false, true))
	var h: Array = Regras.HERANCAS[l.heranca]
	var her := Ui.coluna([Ui.sobretitulo("Herança conquistada" if g.heranca != "" else "Herança que você já tinha", Ui.AMARELO, 12), Ui.rot(h[0], 22, Ui.TINTA, true), Ui.rot(h[1], 15, Ui.TINTA, false, true),
		Ui.rot("Vale nas carreiras livres: escolha em Regras da casa, ao criar o estúdio.", 13, Ui.CINZA, false, true)], 2)
	dir.add_child(Ui.painel(her, 14, Ui.PAINEL2))
	var pe := Ui.linha([], 10)
	if g.fim: pe.add_child(Ui.bot("Ver a reabertura do Aurora", func():
		j._fecha_camada()
		Cinejornal.passar(j, [{"cartela": "Campanha", "txt": "O Aurora reabre", "sub": Campanha.dados().titulo}] + Campanha.dados().final, func(): SalaCampanha.abrir(j, l.id)), true))
	elif prox:
		pe.add_child(Ui.bot("Abrir a lata %d" % (n + 1), func(): SalaCampanha.comecar(j, prox.id), true))
		dir.add_child(Ui.rot("A seguir: %s. %s" % [prox.titulo, prox.sub], 15, Ui.CINZA, false, true))
	pe.add_child(Ui.bot("Voltar à cabine", func(): SalaCampanha.abrir(j, prox.get("id", l.id) if not g.fim else l.id)))
	dir.add_child(Ui.margem(pe, 0, 8, 0, 0))
	dir.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j.janela(Ui.coluna([esq, dir], 14) if Ui.cel else Ui.linha([esq, dir], 26), 860, true)
