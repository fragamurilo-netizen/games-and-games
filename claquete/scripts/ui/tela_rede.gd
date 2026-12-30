class_name TelaRede
extends RefCounted
## Comentários do público no jeito de cada época: carta à redação, coluna, fórum e rede social.

static func post(m: Mundo, p: Dictionary) -> Control:
	var ano: int = m.ano0 + int(p.s) / 52
	var e: String = Critica.era(ano).id
	match e:
		"cartas": return Pecas.folha(Ui.coluna([Pecas.fonte(Pecas.maquina(p.txt, 18), "Caveat"), Pecas.fonte(Pecas.maquina(p.conta, 16, Pecas.CINZA_PAPEL), "Caveat")], 0), 12, Color("f5edda"))
		"colunas": return Pecas.folha(Ui.coluna([Pecas.maquina_forte(p.conta, 13, Color("8a3b2a")), Pecas.fonte(Pecas.maquina(p.txt, 15), "PlayfairDisplay")], 2), 12, Color("ebe7dd"))
		"foruns": return Ui.painel(Ui.coluna([Ui.rot(p.conta, 13, Color("7fb2e5"), true), Ui.rot(p.txt, 14, Ui.TINTA, false, true), Ui.rot("%d respostas" % p.respostas, 12, Ui.APAGADO)], 2), 10, Ui.PAINEL2)
	var bola := Control.new()
	bola.custom_minimum_size = Vector2(38, 38)
	bola.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var cor: Color = Retrato.CORES[absi(hash(p.conta)) % Retrato.CORES.size()].lightened(0.15)
	bola.draw.connect(func():
		bola.draw_circle(Vector2(19, 19), 19, cor, true, -1, true)
		bola.draw_string(Ui.forte, Vector2(0, 26), Fala.t(String(p.conta).trim_prefix("@").left(1).to_upper()), HORIZONTAL_ALIGNMENT_CENTER, 38, 19, Color.WHITE))
	var pe := Ui.linha([Pecas.corpo_icone("coracao", numero(p.curtidas), Color("e24d8b"), 13), Pecas.corpo_icone("comentario", numero(p.respostas), Ui.CINZA, 13), Ui.rot(m.data_curta(p.s), 12, Ui.APAGADO)], 16)
	var tx := Ui.coluna([Ui.rot(p.conta, 14, Ui.TINTA, true), Ui.rot(p.txt, 15, Ui.TINTA, false, true), pe], 3)
	Ui.cresce(tx)
	return Ui.painel(Ui.linha([bola, tx], 12), 12)


static func numero(n: int) -> String:
	if n >= 1000000: return ("%.1f mi" % (n / 1000000.0)).replace(".", ",")
	if n >= 10000: return "%d mil" % (n / 1000)
	if n >= 1000: return ("%.1f mil" % (n / 1000.0)).replace(".", ",")
	return str(n)
