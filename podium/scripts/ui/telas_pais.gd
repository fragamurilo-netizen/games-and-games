class_name TelasPais
extends RefCounted
## Escolha do país: o mapa ocupa a tela, as bandeiras da região ficam embaixo e o atleta aparece com o uniforme.
## Serve à campanha, à prova livre (a sua seleção e a adversária) e à carreira. `g.sel` continua sendo a posição em DB.ordem.

const M := Ui.M
const INK := Brand.INK
const TELAS := ["pais", "pais_livre", "pais_partida", "pais_vida"]

static var _guarda := {}           # último país visto em cada região


static func colunas(n: int) -> int:
	return clampi(ceili(n / 4.0), 9, 14)


## Direção anda pelas bandeiras; os ombros trocam de região; o mouse também escolhe direto no mapa.
static func passo(g: Node) -> void:
	var cod := str(DB.ordem[g.sel]["cod"])
	var r := MapaMundi.regiao_de(cod)
	_guarda[r] = cod
	var salto := int(Ctl.hit("r")) - int(Ctl.hit("l"))
	if salto != 0 or (g._clicked and g._hover.begins_with("aba")):
		r = posmod(r + salto, MapaMundi.regioes().size()) if salto != 0 else int(g._hover.substr(3))
		g._clicked = false
		g.sel = DB.ordem.find(DB.country(_guarda.get(r, _forte(r))))
		Sfx.play("ui_move")
		return
	if g._hover == "mapa" and g._clicked:
		# o clique no mapa só escolhe; quem confirma é a bandeira ou o botão
		g._clicked = false
		var c := MapaMundi.no(g.hud).em(g._mouse)
		if c != "" and c != cod:
			g.sel = DB.ordem.find(DB.country(c))
			Sfx.play("ui_move")
		return
	var l := MapaMundi.da_regiao(r)
	g.sel = l[g._nav(l.size(), l.find(g.sel), colunas(l.size()))]


## A seleção de maior nível da região abre a lista na primeira visita.
static func _forte(r: int) -> String:
	var m := ""
	var n := -1
	for i: int in MapaMundi.da_regiao(r):
		if int(DB.ordem[i]["nivel"]) > n:
			n = int(DB.ordem[i]["nivel"])
			m = str(DB.ordem[i]["cod"])
	return m


static func desenha(g: Node, h: Hud) -> void:
	var c: Dictionary = DB.ordem[g.sel]
	var cod := str(c["cod"])
	var r := MapaMundi.regiao_de(cod)
	var mapa := MapaMundi.no(h)
	mapa.mostra(Rect2(0, 0, h.W, h.H * 0.70), cod)
	h.clickables.append([Rect2(0, 120, h.W * 0.62, h.H * 0.48), "mapa"])
	h.grad(Rect2(0, 0, h.W, 150), Color(INK, 0.88), Color(INK, 0), true)
	h.grad(Rect2(0, h.H * 0.48, h.W, h.H * 0.16), Color(INK, 0), Color(INK, 0.88), true)
	h.draw_rect(Rect2(0, h.H * 0.64, h.W, h.H * 0.36), Color(INK, 0.88))
	# regiões
	var x := M + h.key(Vector2(M, 74), "l", 30) + 22.0
	var nomes := MapaMundi.regioes()
	Ui.tabs(h, Vector2(x, 74), nomes, r, 28)
	for n: String in nomes:
		x += h.text_w(n, 28, "destaque") + 40.0
	h.key(Vector2(x - 14, 74), "r", 30)
	# o país no mapa: haste e bandeira
	var at := mapa.lugar(cod)
	var alto := at + Vector2(0, -92.0)
	h.draw_line(at, alto, Hud.CHALK, 3.0, true)
	h.draw_circle(at, 6.0, Hud.CHALK, true, -1, true)
	h.draw_rect(Rect2(alto + Vector2(-4, -66), Vector2(104, 78)), Hud.CHALK)
	h.flag(cod, Rect2(alto + Vector2(0, -62), Vector2(96, 70)))
	_bandeiras(g, h, r)
	_ficha(h, c)
	if g.state == "pais_partida":
		_contra(g, h)
	Ui.foot(h, "{ok} escolhe     {back} volta")
	if g._said != c["nome"]:
		g._said = c["nome"]
		Hud.speak(c["nome"])


static func _bandeiras(g: Node, h: Hud, r: int) -> void:
	var l := MapaMundi.da_regiao(r)
	var cols := colunas(l.size())
	var linhas := ceili(l.size() / float(cols))
	var area := Rect2(M - 6, h.H * 0.645, h.W * 0.655 - M, h.H * 0.355 - 92.0)
	var cw := area.size.x / cols
	var ch := minf(area.size.y / linhas, cw * 0.80)
	var fh := minf(ch - 8.0, (cw - 10.0) * 0.75)
	var y0 := area.position.y + (area.size.y - ch * linhas) * 0.5
	var eu := -1
	for k in l.size():
		var p := Vector2(area.position.x + (k % cols + 0.5) * cw, y0 + (k / cols + 0.5) * ch)
		h.clickables.append([Rect2(p - Vector2(cw, ch) * 0.5, Vector2(cw, ch)), str(k)])
		if l[k] == g.sel:
			eu = k
			continue
		h.al = 0.82
		h.flag(DB.ordem[l[k]]["cod"], Rect2(p - Vector2(fh * 0.667, fh * 0.5), Vector2(fh * 1.333, fh)))
	h.al = 1.0
	if eu < 0:
		return
	# a escolhida cresce por cima das vizinhas
	var c := Vector2(area.position.x + (eu % cols + 0.5) * cw, y0 + (eu / cols + 0.5) * ch)
	c = Vector2(h.glide("pbx%d" % r, c.x, 22.0), h.glide("pby%d" % r, c.y, 22.0))
	var s := Vector2(fh * 1.333, fh) * 1.24
	h.draw_rect(Rect2(c - s * 0.5 - Vector2(5, 5) + Vector2(3, 5), s + Vector2(10, 10)), Color(0, 0, 0, 0.5))
	h.draw_rect(Rect2(c - s * 0.5 - Vector2(5, 5), s + Vector2(10, 10)), Hud.CHALK)
	h.flag(DB.ordem[g.sel]["cod"], Rect2(c - s * 0.5, s))


## Nome, nível, medalhas e esportes fortes: quase tudo em símbolo.
static func _ficha(h: Hud, c: Dictionary) -> void:
	var w := h.W * 0.34 - M
	var x := h.W - M - w
	var y := h.H * 0.735
	h.text(Vector2(x, y), c["nome"], 52, Hud.WHITE, "cartaz", -1, 0, w - 100)
	h.level(Vector2(h.W - M - 82, y + 16), int(c["nivel"]), Hud.GOLD)
	var q: Dictionary = DB.quadro.get(c["cod"], {})
	var m := [0, 0, 0]
	for k: String in q:
		for i in 3:
			m[i] += int(q[k][i])
	var mx := x + 13.0
	for i in 3:
		h.medal(Vector2(mx, y + 58), i, 14)
		mx += 24.0 + h.text(Vector2(mx + 24, y + 59), str(m[i]), 27, Hud.WHITE if m[i] > 0 else Hud.DIM, "numero", -1) + 30.0
	var fs := TelasJogos.forts(c).slice(0, 8)
	for i in fs.size():
		h.icon(fs[i], Vector2(x + 18 + i * 48.0, y + 112), 38, Brand.place(fs[i]).lightened(0.3))


## Escolhendo os lados de uma partida: o outro time espera no alto.
static func _contra(g: Node, h: Hud) -> void:
	var meu: bool = g.partida.alvo == "meu"
	var cods := [str(DB.ordem[g.sel]["cod"]) if meu else g.partida.meu(g), g.partida.rival(g) if meu else str(DB.ordem[g.sel]["cod"])]
	var cx := h.W - M - 150.0
	h.slab(Rect2(cx - 150, 40, 300, 92), Color(INK, 0.86), 18)
	for s in 2:
		var r := Rect2(cx + (-126.0 if s == 0 else 38.0), 55, 88, 62)
		if (s == 0) == meu:
			h.draw_rect(r.grow(4), Hud.GOLD)
		h.flag(cods[s], r)
	h.text(Vector2(cx, 87), "×", 34, Hud.WHITE, "cartaz")
