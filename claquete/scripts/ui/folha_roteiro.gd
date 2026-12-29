class_name FolhaRoteiro
extends RefCounted
## O roteiro aberto sobre a mesa: ficha, três atos, personagens, cenas-chave e a leitura da casa.

const ICONE_CENA := {"dialogo": "comentario", "confronto": "alerta", "acao": "fogo", "perseguicao": "rapido", "luta": "aperto", "romance": "coracao", "humor": "mascara", "susto": "olho", "tensao": "relogio", "numero": "nota", "espetaculo": "estrela", "emocao": "coracao", "revelacao": "cadeado"}


static func monta(m: Mundo, r: Dictionary, resumo := false) -> VBoxContainer:
	var P := Pecas
	var c := Ui.coluna([], 10)
	var orig: String = Banco.roteiros.origens[r.origem].nome
	var autor: String = m.pessoa(r.autor).nome if r.autor != "" else "autoria da casa"
	c.add_child(P.maquina_forte(String(r.titulo).to_upper(), 27, P.TINTA_PAPEL, true))
	c.add_child(P.maquina("%s, de %s" % [orig, autor], 15, P.CINZA_PAPEL))
	var pub: Dictionary = Banco.roteiros.publicos[r.publico]
	c.add_child(Ui.fluxo([_selo(Pecas.generos(r), P.cor_genero(r.genero)), _selo(", ".join(r.temas.map(func(t): return Banco.roteiros.temas[t].nome))), _selo(Banco.roteiros.epocas[r.epoca].nome), _selo(Banco.locacao(r.loc).get("nome", "")),
		_selo("%s, %s" % [Banco.lingua(r.lingua).capitalize(), _dur(r.dur)]), _selo(pub.nome)], 6))
	c.add_child(P.maquina(r.premissa, 17))
	if resumo: return c
	c.add_child(leitura(m, r))
	c.add_child(_titulo("Três atos"))
	for i in 3: c.add_child(_par(Ui.larg(P.maquina_forte(["I", "II", "III"][i], 17, P.CINZA_PAPEL), 30), P.maquina(r.sinopse[i], 15)))
	c.add_child(_titulo("Personagens"))
	for p in r.papeis:
		var tr := ", ".join(p.tracos.map(func(t): return String(Banco.roteiros.tracos[t].nome).to_lower()))
		c.add_child(_par(Ui.larg(P.maquina_forte(p.nome, 15), 190), P.maquina("%s, %s, %d a %d anos. Precisa parecer %s." % [Conjunto.funcao(r, r.papeis.find(p)), "mulher" if p.sexo == "F" else "homem", p.idade_min, p.idade_max, tr], 14, P.CINZA_PAPEL)))
	c.add_child(_titulo("Cenas que definem o filme"))
	for k in r.cenas.size():
		var x: Dictionary = r.cenas[k]
		c.add_child(_par(Ui.linha([Ui.larg(P.maquina_forte("%d." % (k + 1), 15, P.CINZA_PAPEL), 22), Icone.no(ICONE_CENA.get(x.tipo, "claquete"), 16, P.CINZA_PAPEL)], 4), P.maquina("%s. %s" % [x.nome, x.texto], 14)))
	return c


## Rótulo no alto da linha e texto que quebra ao lado.
static func _par(a: Control, b: Control) -> HBoxContainer:
	a.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return Ui.linha([a, b], 8)


static func _dur(d: int) -> String:
	return "%dh%02d" % [d / 60, d % 60]


static func _selo(t: String, cor := Color("a8976f")) -> PanelContainer:
	var s := Ui.caixa(Color(cor, 0.18), 2, 3, Color(cor.darkened(0.25), 0.8))
	s.content_margin_left = 8; s.content_margin_right = 8
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", s)
	p.add_child(Pecas.maquina_forte(t, 13, cor.darkened(0.55)))
	return p


static func _titulo(t: String) -> Control:
	return Ui.coluna([Ui.espaco(2), Pecas.maquina_forte(t.to_upper(), 15, Color("8a3b2a"))], 2)


## As cinco qualidades com a margem de erro do departamento.
static func leitura(m: Mundo, r: Dictionary) -> Control:
	var l: Dictionary = r.leitura
	var c := Ui.coluna([], 3)
	for k in Roteiro.PARTES: c.add_child(Pecas.leitura(Roteiro.PARTES[k], l[k], l.margem))
	Ui.cresce(c)
	var g := Ui.coluna([Pecas.fonte(Ui.tit(str(l.geral), 62, Ui.cor_nota(l.geral).darkened(0.5)), "LeagueGothic"), Pecas.maquina("leitura", 13, Pecas.CINZA_PAPEL, false)], -8)
	g.custom_minimum_size.x = 62
	return Ui.coluna([Ui.linha([g, c], 14), Pecas.maquina("\"%s\"" % Roteiro.parecer(r), 14, Color("5d4a2c"))], 6)
