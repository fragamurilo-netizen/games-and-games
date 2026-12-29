class_name Lugares
## Quadras e lugares que o jogador escolhe antes da partida: cores do piso, tamanho do ginásio, quadra aberta e hora do dia.
## A escolha vale por família de esporte e fica em Save.opcoes ("quadra" e "local"). O índice 0 é sempre o da prova oficial.

## Cores: d dentro, f faixa de fora, p pintado (garrafão, área, zona de ataque), a arco ou segundo tom, e entorno, c cadeiras.
const QUADRAS := {
	"basquete": [["Da prova", {}],
		["Carvalho e vermelho", {"d": "#e0b681", "f": "#8e1f2b", "p": "#8e1f2b", "a": "#c48d55", "e": "#1a0f12", "c": ["#a32a34", "#d9dde2"]}],
		["Nogueira e ouro", {"d": "#a8703f", "f": "#15161a", "p": "#15161a", "a": "#8a5930", "e": "#0c0c0f", "c": ["#c79a34", "#22252c"]}],
		["Bordo e verde", {"d": "#e6c295", "f": "#0f4d3a", "p": "#0f4d3a", "a": "#cfa06a", "e": "#0a1c17", "c": ["#177a5a", "#e3e0d2"]}],
		["Freixo e azul-claro", {"d": "#e9d2ac", "f": "#3f86b8", "p": "#3f86b8", "a": "#d9b884", "e": "#13293a", "c": ["#58a5d8", "#f0f3f6"]}],
		["Roxo e laranja", {"d": "#dcae78", "f": "#432a78", "p": "#d5692b", "a": "#c08a52", "e": "#170f2a", "c": ["#5a3aa0", "#e8792e"]}]],
	"3x3": [["Da prova", {}],
		["Verde e areia", {"d": "#2f7d62", "f": "#d9c08a", "p": "#1d5846"}],
		["Preto e amarelo", {"d": "#26282d", "f": "#e2b02c", "p": "#e2b02c"}],
		["Roxo e turquesa", {"d": "#5b3f9a", "f": "#2a9d99", "p": "#e06a8c"}],
		["Cinza e vermelho", {"d": "#7d838a", "f": "#b3322e", "p": "#b3322e"}]],
	"volei": [["Da prova", {}],
		["Azul e laranja", {"d": "#e08a3a", "f": "#1f4f9c", "p": "#cf7429"}],
		["Azul inteiro", {"d": "#2f78c4", "f": "#173f7c", "p": "#2666ad"}],
		["Verde e amarelo", {"d": "#e2b43c", "f": "#1d6b46", "p": "#cf9f2c"}],
		["Rosa e grafite", {"d": "#d4688a", "f": "#2d3038", "p": "#c0557a"}],
		["Assoalho e marinho", {"d": "#d9ab76", "f": "#14305a", "p": "#c28d55", "m": 1}]],
	"handebol": [["Da prova", {}],
		["Laranja e azul", {"d": "#d98a45", "f": "#1c4585", "p": "#2c66b0"}],
		["Verde e areia", {"d": "#3f9d78", "f": "#1b4f3f", "p": "#dcc07c"}],
		["Vermelho e cinza", {"d": "#9aa3ab", "f": "#7e2228", "p": "#c03f3a"}],
		["Roxo e lima", {"d": "#7a62bd", "f": "#33245e", "p": "#a9c14b"}]],
	"futsal": [["Da prova", {}],
		["Azul sintético", {"d": "#2f7fc0", "f": "#163f6c", "p": "#235f96", "m": 0}],
		["Verde sintético", {"d": "#3c9468", "f": "#1c4a37", "p": "#2d7552", "m": 0}],
		["Assoalho e vermelho", {"d": "#e0b681", "f": "#7e1f28", "p": "#9a2c33", "m": 1}],
		["Laranja e grafite", {"d": "#d97b3c", "f": "#2b2e36", "p": "#be6328", "m": 0}]],
	"hoquei": [["Da prova", {}],
		["Rosa em volta", {"d": "#2560a8", "f": "#c24b86"}],
		["Verde inteiro", {"d": "#2f7a48", "f": "#235c37"}],
		["Azul e amarelo", {"d": "#1f5fae", "f": "#d8b135"}],
		["Roxo e verde", {"d": "#5a4298", "f": "#2f7f4a"}]],
	"tenis": [["Da prova", {}],
		["Azul e azul-claro", {"d": "#1f5a9e", "f": "#5b96c4"}],
		["Verde e vermelho", {"d": "#2f7350", "f": "#8f3b32"}],
		["Roxa e verde", {"d": "#5a3f8e", "f": "#2b6a4a"}],
		["Cinza e azul", {"d": "#5d6a78", "f": "#234a7c"}]],
	"mesa": [["Da prova", {}],
		["Piso vermelho, mesa azul", {"d": "#174f8c", "f": "#a5343a"}],
		["Piso azul, mesa verde", {"d": "#1c5c46", "f": "#23508f"}],
		["Piso preto, mesa rosa", {"d": "#a83a68", "f": "#24262c"}],
		["Piso verde, mesa preta", {"d": "#1c1e23", "f": "#2f7a58"}]],
	"badminton": [["Da prova", {}],
		["Azul", {"d": "#1f5a9e"}], ["Vinho", {"d": "#7a2236"}], ["Grafite", {"d": "#33383f"}], ["Roxo", {"d": "#54398f"}]],
	"squash": [["Da prova", {}],
		["Azul e vidro", {"d": "#2c6cae", "f": "#101c30"}], ["Roxo e vidro", {"d": "#6a4bb0", "f": "#181030"}], ["Preto e vidro", {"d": "#2b2e35", "f": "#0e1015"}], ["Verde e vidro", {"d": "#2f8a63", "f": "#0d2119"}]],
	"praia": [["Da prova", {}],
		["Branca do Caribe", {"d": "#ece2cc", "f": "#dccfb4"}],
		["Dourada", {"d": "#d8ae6a", "f": "#c0954f"}],
		["Vulcânica", {"d": "#6e675f", "f": "#59534c"}]],
}

const GINASIO := ["Da prova", "Ginásio pequeno", "Ginásio médio", "Arena grande"]
const ABERTA := ["Quadra aberta, de dia", "Quadra aberta, à tarde", "Quadra aberta, à noite"]
const HORAS := ["Da prova", "De manhã", "De dia", "Fim de tarde", "À noite"]
const ESTADIO := ["Da prova", "Estádio pequeno", "Estádio grande"]
const CEU := ["", "manha", "dia", "tarde", "noite"]

## A sede é só visual. Congelamos a escolha na montagem da cena, inclusive
## nos setores que a câmera esconde ou que são montados em outro nó.
const ARENAS := ["Da prova", "Vale de Pasadena", "Costa de Long Beach", "Baía de Tóquio", "Alpes de Innsbruck", "Clássica"]
const PASADENA := 1
const COAST := 2
const TOKYO := 3
const ALPS := 4
const SIGNS := ["JOGOS MUNDIAIS 2028", "PASADENA", "LONG BEACH", "TÓQUIO", "INNSBRUCK"]
const SEATS := [
	[],
	[Color("#9f3641"), Color("#ecb36e"), Color("#522936")],
	[Color("#077888"), Color("#56ddd0"), Color("#0c394f")],
	[Color("#27467d"), Color("#f3b58f"), Color("#202136")],
	[Color("#215b51"), Color("#e6e4c7"), Color("#183438")],
]


static func resolve(ev: Dictionary, choice: int) -> int:
	if choice == 5:
		return 0
	if choice >= PASADENA and choice <= ALPS:
		return choice
	var f := familia(ev)
	if f in ["handebol", "hoquei", "lacrosse", "volei", "piscina", "polo"] or str(ev.get("script", "")) == "swim" or ev.get("id") == "nado_art":
		return COAST
	return PASADENA


static func prepare(parent: Node, kind: String) -> int:
	var root := Grass._scene(parent)
	if not root is Sport or kind == "estudio":
		return 0
	if root.has_meta("arena_site"):
		return int(root.get_meta("arena_site"))
	var ev: Dictionary = (root as Sport).ev
	var field := familia(ev) in ["futebol", "hoquei", "lacrosse"]
	if not field and kind != "interno":
		return 0
	var choice := int(Save.d.get("opcoes", {}).get("sede_3d", 0))
	var site := resolve(ev, choice)
	root.set_meta("arena_site", site)
	root.set_meta("arena_field", field)
	return site


static func site_of(parent: Node, field_only := false) -> int:
	var root := Grass._scene(parent)
	if field_only and not bool(root.get_meta("arena_field", false)):
		return 0
	return int(root.get_meta("arena_site", 0))


## As laterais de Tóquio têm dois níveis. Nas outras sedes as tribunas
## crescem sem camarotes, com marquise própria ou céu aberto.
static func stands(site: int, o: Dictionary) -> Dictionary:
	if site == 0:
		return o
	var data := o.duplicate()
	data["seat"] = SEATS[site][0]
	data["seat2"] = SEATS[site][1]
	data["cobertura"] = site == TOKYO
	data["mastros"] = site == TOKYO
	data["fill"] = [0.86, 0.94, 0.89, 0.96, 0.84][site]
	return data


static func familia(ev: Dictionary) -> String:
	var p: Dictionary = ev.get("p", {}) if ev.get("p") is Dictionary else {}
	match str(ev.get("script", "")):
		"basket": return "3x3" if str(p.get("tipo", "")) == "3x3" else "basquete"
		"volley": return "praia" if str(p.get("tipo", "")) == "praia" else "volei"
		"racket": return str(p.get("tipo", "tenis"))
		"team":
			if p.has("modalidade"):
				return "praia" if str(p["modalidade"]) == "areia" else "futsal"
			return str(p.get("tipo", ""))
	return ""


## Os lugares que a família oferece; vazio quando não há o que escolher.
static func locais(f: String) -> Array:
	match f:
		"basquete", "volei", "handebol", "futsal": return GINASIO + ABERTA
		"mesa", "badminton", "squash": return GINASIO
		"3x3", "praia", "tenis": return HORAS if f == "3x3" else HORAS.slice(0, 4)
		"futebol", "hoquei", "lacrosse": return ESTADIO
	return []


static func _indice(chave: String, f: String, n: int) -> int:
	var d: Variant = Save.d["opcoes"].get(chave, {})
	return clampi(int((d as Dictionary).get(f, 0)), 0, maxi(0, n - 1)) if d is Dictionary else 0


static func quadra(f: String) -> int:
	return _indice("quadra", f, (QUADRAS.get(f, []) as Array).size())


static func local(f: String) -> int:
	return _indice("local", f, locais(f).size())


static func muda(chave: String, f: String, d: int) -> void:
	var n: int = (QUADRAS.get(f, []) as Array).size() if chave == "quadra" else locais(f).size()
	if n < 2:
		return
	if not Save.d["opcoes"].get(chave) is Dictionary:
		Save.d["opcoes"][chave] = {}
	Save.d["opcoes"][chave][f] = posmod((quadra(f) if chave == "quadra" else local(f)) + d, n)


## Cor k da quadra escolhida; sem escolha, a que a prova já usava.
static func cor(ev: Dictionary, k: String, padrao: Color) -> Color:
	var f := familia(ev)
	if not QUADRAS.has(f):
		return padrao
	var c: Dictionary = QUADRAS[f][quadra(f)][1]
	return Color(str(c[k])) if c.has(k) else padrao


## As duas cores do material do piso: a escolhida e a variação dela.
static func tons(ev: Dictionary, k: String, a: Color, b: Color, sombra := 0.06) -> Dictionary:
	var c := cor(ev, k, a)
	return {"col": c, "col2": b if c == a else c.darkened(sombra)}


## Cor da areia para Sand.make.
static func areia(ev: Dictionary) -> Dictionary:
	if quadra("praia") == 0 or familia(ev) != "praia":
		return {}
	var c := cor(ev, "d", Color.WHITE)
	return {"seca": c, "umida": c.darkened(0.36)}


## O piso é de madeira? Cada quadra pode trocar; ao ar livre é sempre sintético.
static func madeira(ev: Dictionary, padrao: bool) -> bool:
	var f := familia(ev)
	if aberta(ev):
		return false
	return bool(int(QUADRAS[f][quadra(f)][1].get("m", int(padrao)))) if QUADRAS.has(f) else padrao


static func aberta(ev: Dictionary) -> bool:
	var f := familia(ev)
	return f in ["basquete", "volei", "handebol", "futsal"] and local(f) >= GINASIO.size()


static func ceu(ev: Dictionary, padrao: String) -> String:
	var f := familia(ev)
	if f in ["3x3", "praia", "tenis"] and local(f) > 0:
		return CEU[local(f)]
	return padrao


## Fileiras do estádio de campo: pequeno, da prova ou grande.
static func fileiras(ev: Dictionary, padrao: int) -> int:
	return [padrao, maxi(7, padrao / 2), roundi(padrao * 1.4)][local(familia(ev))]


## Monta o ginásio ou a quadra aberta em volta de uma área de hw por hd (meias medidas). Devolve true se ficou ao ar livre.
static func monta(w: Sport, hw: float, hd: float, rows: int, o: Dictionary, sol := 40.0) -> bool:
	var f := familia(w.ev)
	var l := local(f)
	if QUADRAS.has(f) and QUADRAS[f][quadra(f)][1].has("c"):
		var c: Array = QUADRAS[f][quadra(f)][1]["c"]
		o = o.duplicate()
		o["seat"] = Color(str(c[0]))
		o["seat2"] = Color(str(c[1]))
	if not aberta(w.ev):
		Stage.sky(w, "interno", sol)
		if l > 0:
			o = o.duplicate()
			o["porte"] = l - 1
			o["planta"] = ["ret", "ret", "oval"][l - 1]
			o["teto"] = ["forro", "arco", "espacial"][l - 1]
			rows = [9, 13, 18][l - 1]
		Stage.arena(w, hw, hd, rows, o)
		return false
	Stage.sky(w, ["dia", "tarde", "noite"][l - GINASIO.size()], sol)
	Stage.ground(w, "asfalto", Vector2(hw * 2 + 44, hd * 2 + 44), Vector3(0, -0.05, 0))
	var x := hw + 0.4
	var z := hd + 0.4
	Stage.stand(w, Vector3(x, 0, -z), Vector3(-x, 0, -z), 13, {"seed": 4})
	Stage.stand(w, Vector3(-x, 0, -z), Vector3(-x, 0, z), 11, {"seed": 5})
	Stage.stand(w, Vector3(x, 0, z), Vector3(x, 0, -z), 11, {"seed": 6})
	Stage.boards(w, Vector3(-x, 0, -z + 0.1), Vector3(x, 0, -z + 0.1), 0.9, 0)
	Entorno.cidade(w, Rect2(-hw - 20, -hd - 22, hw * 2 + 40, hd * 2 + 44), {"sd": 11, "y": -0.06})
	if l - GINASIO.size() == 2:
		ArchOut.field_lights(w, x, z, 24.0, 11)
	return true


# ------------------------------------------------------------------ miniatura

## A quadra vista de cima, com as cores escolhidas: aparece na tela da partida.
static func desenha(h: Hud, ev: Dictionary, r: Rect2) -> void:
	var f := familia(ev)
	var b := Color(1, 1, 1, 0.92)
	var P := {
		"basquete": ["#dcae78", "#10294a", "#10294a", 15.0, 28.0, 2.0], "3x3": ["#2a4fa8", "#e0603a", "#d84a3a", 15.0, 11.0, 2.0],
		"volei": ["#e2703a", "#157a72", "#cf5a2a", 9.0, 18.0, 3.4], "handebol": ["#4d9ac8", "#1d4a94", "#d8893a", 20.0, 40.0, 3.0],
		"futsal": ["#d9ab76", "#143a5e", "#1a4f7e", 20.0, 40.0, 3.0], "hoquei": ["#2560a8", "#2f7f4a", "#2560a8", 55.0, 91.4, 6.0],
		"tenis": ["#234a86", "#23584d", "#234a86", 10.97, 23.77, 4.0], "mesa": ["#175282", "#39415e", "#175282", 1.525, 2.74, 1.6],
		"badminton": ["#1f8a5a", "#b9854e", "#1f8a5a", 6.1, 13.4, 1.6], "squash": ["#d9b98a", "#20284a", "#d9b98a", 6.4, 9.75, 1.6],
		"praia": ["#dcc08a", "#c9b088", "#dcc08a", 8.0, 16.0, 3.0], "futebol": ["#3f7a35", "#35682d", "#3f7a35", 68.0, 105.0, 7.0],
		"lacrosse": ["#3f7a35", "#35682d", "#3f7a35", 55.0, 91.0, 7.0],
	}
	if not P.has(f):
		return
	var q: Array = P[f]
	var d := cor(ev, "d", Color(str(q[0])))
	var fora := cor(ev, "f", Color(str(q[1])))
	var p := cor(ev, "p", Color(str(q[2])) if not (QUADRAS.has(f) and quadra(f) > 0) else d)
	if f == "tenis" and int(Save.opt("piso_tenis")) in [2, 3]:
		d = Color("#a65f45") if int(Save.opt("piso_tenis")) == 2 else Color("#4c7a2c")
		fora = d.darkened(0.12)
		p = d
	elif f == "tenis" and int(Save.opt("piso_tenis")) == 0 and str(ev.get("sexo", "")) == "f":
		d = Color("#a65f45")
		fora = d.darkened(0.12)
		p = d
	# deitada: o comprimento na horizontal
	var W := float(q[4]) + 2.0 * float(q[5])
	var H := float(q[3]) + 2.0 * float(q[5])
	var k := minf(r.size.x / W, r.size.y / H)
	var o := Rect2(r.get_center() - Vector2(W, H) * k * 0.5, Vector2(W, H) * k)
	h._box(o, fora, 10, 10, 10, 10)
	var c := o.grow(-float(q[5]) * k)
	h.draw_rect(c, d)
	var m := c.get_center()
	var lw := 2.0
	match f:
		"basquete", "3x3":
			for s: float in ([-1.0, 1.0] if f == "basquete" else [-1.0]):
				var x := c.position.x if s < 0 else c.end.x
				h.draw_rect(Rect2(x - (5.8 * k if s > 0 else 0.0), m.y - 2.45 * k, 5.8 * k, 4.9 * k), p)
				h.draw_rect(Rect2(x - (5.8 * k if s > 0 else 0.0), m.y - 2.45 * k, 5.8 * k, 4.9 * k), b, false, lw)
				h.draw_arc(Vector2(x - s * 1.575 * k, m.y), 6.75 * k, PI * 0.5 if s > 0 else -PI * 0.5, PI * 1.5 if s > 0 else PI * 0.5, 48, b, lw, true)
			if f == "basquete":
				h.draw_circle(m, 1.8 * k, p, true, -1, true)
				h.draw_arc(m, 1.8 * k, 0, TAU, 40, b, lw, true)
				h.draw_line(Vector2(m.x, c.position.y), Vector2(m.x, c.end.y), b, lw)
		"volei", "praia":
			if f == "volei":
				h.draw_rect(Rect2(m.x - 3.0 * k, c.position.y, 6.0 * k, c.size.y), p)
				h.draw_rect(Rect2(m.x - 3.0 * k, c.position.y, 6.0 * k, c.size.y), b, false, lw)
			h.draw_line(Vector2(m.x, c.position.y - 0.5 * k), Vector2(m.x, c.end.y + 0.5 * k), Color("#20242c"), 4.0)
		"handebol", "futsal":
			for s: float in [-1.0, 1.0]:
				var pts := PackedVector2Array()
				var x := c.position.x if s < 0 else c.end.x
				for i in 25:
					var a := PI * i / 24.0
					pts.append(Vector2(x - s * sin(a) * 6.0 * k, m.y + (cos(a) * 6.0 + signf(cos(a)) * 1.5) * k))
				h.draw_colored_polygon(pts, p)
				h.draw_polyline(pts, b, lw, true)
			h.draw_line(Vector2(m.x, c.position.y), Vector2(m.x, c.end.y), b, lw)
			if f == "futsal":
				h.draw_arc(m, 3.0 * k, 0, TAU, 40, b, lw, true)
		"tenis":
			var i := c.grow_individual(0, -1.37 * k, 0, -1.37 * k)
			h.draw_line(i.position, Vector2(i.end.x, i.position.y), b, lw)
			h.draw_line(Vector2(i.position.x, i.end.y), i.end, b, lw)
			for s: float in [-1.0, 1.0]:
				h.draw_line(Vector2(m.x + s * 6.4 * k, i.position.y), Vector2(m.x + s * 6.4 * k, i.end.y), b, lw)
			h.draw_line(Vector2(m.x - 6.4 * k, m.y), Vector2(m.x + 6.4 * k, m.y), b, lw)
			h.draw_line(Vector2(m.x, c.position.y - 0.9 * k), Vector2(m.x, c.end.y + 0.9 * k), Color("#20242c"), 4.0)
		"mesa", "badminton":
			h.draw_line(Vector2(c.position.x, m.y), Vector2(c.end.x, m.y), b, lw)
			if f == "badminton":
				h.draw_rect(Rect2(m.x - 1.98 * k, c.position.y, 3.96 * k, c.size.y), d)
				h.draw_rect(Rect2(m.x - 1.98 * k, c.position.y, 3.96 * k, c.size.y), b, false, lw)
			h.draw_line(Vector2(m.x, c.position.y - 0.05 * H * k), Vector2(m.x, c.end.y + 0.05 * H * k), Color("#20242c"), 4.0)
		"squash":
			h.draw_line(Vector2(c.position.x + 5.49 * k, c.position.y), Vector2(c.position.x + 5.49 * k, c.end.y), Color("#e0403a"), lw)
			h.draw_line(Vector2(c.position.x + 5.49 * k, m.y), Vector2(c.end.x, m.y), Color("#e0403a"), lw)
		_:
			if f == "futebol" or f == "lacrosse":
				for i in 10:
					if i % 2 == 0:
						h.draw_rect(Rect2(c.position.x + c.size.x * i / 10.0, c.position.y, c.size.x / 10.0, c.size.y), Color(1, 1, 1, 0.07))
			h.draw_line(Vector2(m.x, c.position.y), Vector2(m.x, c.end.y), b, lw)
			for s: float in [-1.0, 1.0]:
				var x := c.position.x if s < 0 else c.end.x
				if f == "futebol":
					h.draw_rect(Rect2(x - (16.5 * k if s > 0 else 0.0), m.y - 20.16 * k, 16.5 * k, 40.32 * k), b, false, lw)
				else:
					h.draw_arc(Vector2(x, m.y), 14.6 * k, PI * 0.5 if s > 0 else -PI * 0.5, PI * 1.5 if s > 0 else PI * 0.5, 40, b, lw, true)
			if f == "futebol":
				h.draw_arc(m, 9.15 * k, 0, TAU, 40, b, lw, true)
	h.draw_rect(c, b, false, lw)
