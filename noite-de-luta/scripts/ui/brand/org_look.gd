class_name OrgLook
extends RefCounted
## Pacote de identidade de cada competição (1.62.0): o que faz uma noite do Imperium parecer do
## Imperium e uma noite da Amazônia Fight parecer da Amazônia Fight, na tela inteira e não só no
## emblema. Cada organização tem cor de destaque, o painel escuro dos gráficos de TV (tingido com a
## cor da casa), o filete, o corte das placas (inclinado, reto, chanfrado ou em ponta), a textura
## de fundo dos cartazes, a letra dos títulos, o canal que transmite e o cinturão (couro, metal,
## pedra e o formato da placa do meio).
##
## Os circuitos, o Contender, o topo e a liga rival têm pacote escrito à mão (CURATED). As
## promoções nacionais e as séries regionais saem da marca delas (PromoMarks): a forma da marca
## decide o corte, o símbolo decide a textura, as cores vêm da ficha. Nada aqui gasta RNG nem vai
## para o save; tudo sai da identidade de Promotions.identity.

## Cortes das placas de TV e dos cartazes.
const CUTS := ["inclinada", "reta", "chanfro", "ponta"]
## Texturas de fundo dos cartazes e dos painéis grandes.
const PATTERNS := ["riscos", "grade", "raios", "colmeia", "ondas", "estrelas", "losangos", "listras", "pontos"]

## [destaque, painel, filete, corte, textura, canal, couro, metal, pedra, placa, lema da TV]
const CURATED := {
	"pfl": ["#EFEFF7", "#061028", "#F21D2E", "chanfro", "grade", "", "#0B0A0D", "#CA9E54", "#911322", "pfl", ""],
	"one": ["#FDD88B", "#13100F", "#CF922C", "inclinada", "raios", "", "#151414", "#DFAF58", "#251604", "one", ""],
	"ufc": ["#C9A54C", "#050506", "#D20A0A", "inclinada", "riscos", "", "#141416", "#D4B15A", "#D20A0A", "redonda", ""],
	"lgc": ["#E9E5DC", "#0B0C10", "#C8102E", "chanfro", "grade", "LGC TV", "#121318", "#CFAE52", "#C8102E", "octogono", "Onde moram os campeões"],
	"dwcs": ["#E2BF45", "#0D0D0E", "#C9A227", "reta", "estrelas", "Contender Live", "#141416", "#BFC3C8", "#C9A227", "estrela", "Uma noite, um contrato"],
	"UEFA": ["#E3C15A", "#0A1430", "#D4AF37", "chanfro", "losangos", "Imperium TV", "#14234F", "#D9B44A", "#2F5BD3", "escudo", "Glória em cada round"],
	"CONMEBOL": ["#FFD100", "#05261A", "#FFD100", "inclinada", "raios", "Condor Play", "#0E4D2C", "#E2B93B", "#1FB26A", "losango", "Do alto dos Andes"],
	"CONCACAF": ["#FF4D5A", "#0D1430", "#E63946", "inclinada", "listras", "Frontier+", "#1D2A5C", "#C9CED6", "#E63946", "estrela", "A fronteira é o octógono"],
	"AFC": ["#F2C14E", "#25060E", "#F2C14E", "reta", "ondas", "Lotus Live", "#7A0C26", "#E0BB5C", "#2BAE8C", "redonda", "Honra e precisão"],
	"CAF": ["#F5A63A", "#11231A", "#F0A030", "ponta", "raios", "Savanna Sports", "#4A2A12", "#D69A3C", "#E07A10", "hexagono", "O continente em pé"],
	"OFC": ["#F4F1DE", "#06262F", "#F4F1DE", "reta", "estrelas", "Cross TV", "#0F6F8D", "#C7CDD2", "#E9E3C9", "redonda", "Sob o Cruzeiro do Sul"],
	"rival": ["#E2BF45", "#0E0E11", "#C9A227", "chanfro", "losangos", "", "#101216", "#D4B15A", "#101216", "escudo", "Bolsas maiores"],
}

## Forma da marca da promoção → corte das placas.
const FORM_CUT := {"placa": "inclinada", "escudo": "chanfro", "circulo": "reta", "octogono": "chanfro", "hexagono": "ponta", "losango": "ponta", "palavra": "inclinada"}
## Símbolo da marca → textura de fundo (o que não está aqui sai pelo nome).
const MOTIF_PATTERN := {"folhas": "ondas", "chapeu": "raios", "predios": "grade", "cuia": "ondas", "colmeia": "colmeia", "malha": "grade",
	"estrela": "estrelas", "coroa": "losangos", "trevo": "pontos", "asa": "riscos", "garras": "riscos", "montanhas": "raios", "bigorna": "grade",
	"sol": "raios", "muralha": "grade", "pagode": "listras", "piramide": "losangos", "lua": "estrelas", "arena": "raios", "cinturao": "losangos",
	"raio": "riscos", "grade": "grade", "louros": "pontos", "onda": "ondas", "pinheiros": "listras", "tigre": "listras"}

static var _cache := {}


## O pacote de uma noite.
static func of_event(w: GameWorld, ev: FightEvent) -> Dictionary:
	return of(Promotions.identity(w, ev))


## O pacote de uma identidade (Promotions.identity, circuit_ident ou ident_of_name).
static func of(ident: Dictionary) -> Dictionary:
	var key := String(ident.get("key", "lgc"))
	var name := String(ident.get("name", ""))
	var c1: Color = ident.get("c1", Color("#C8102E"))
	var c2: Color = ident.get("c2", Color("#101216"))
	var league := OrgMarks.league(ident)
	var ck := "%s|%s|%s|%s|%s" % [key, name, c1.to_html(false), c2.to_html(false), league]
	if _cache.has(ck) and not ident.has("sheet"):
		return _cache[ck]
	var out := {"key": key, "name": name, "logo": String(ident.get("logo", "")), "c1": c1, "c2": c2, "ident": ident}
	# Mundo real: o pacote vem do site da casa (RealOrgs). O UFC segue com o dele.
	var own := key == "ufc" and not MirrorWorld.active()
	var real := RealOrgs.of(ident) if not own or LeagueSheet.touched("ufc") else {}
	var row: Array = CURATED.get(league if league != "" else key, [])
	if key == "ufc" and not Promotions.licensed():
		row = CURATED["lgc"]
	if not row.is_empty():
		out["accent"] = Color(String(row[0]))
		out["panel"] = Color(String(row[1]))
		out["stripe"] = Color(String(row[2]))
		out["cut"] = String(row[3])
		out["pattern"] = String(row[4])
		out["channel"] = String(row[5])
		out["belt"] = {"strap": Color(String(row[6])), "metal": Color(String(row[7])), "gem": Color(String(row[8])), "plate": String(row[9])}
		out["motto"] = String(row[10])
		if key == "rival":
			out["channel"] = "%s TV" % String(ident.get("logo", "Liga"))
	else:
		_derive(out, ident)
	if key == "dwcs" and MirrorWorld.active():
		out.merge({"accent":Color("#53EBCA"),"stripe":Color("#53EBCA"),"panel":Color("#07172F"), "channel":"Vanta Live"},true)
	if not real.is_empty():
		if own:
			LeagueSheet.paint(out, real)
		else:
			RealOrgs.look(out, real)
	if not ident.has("sheet"):
		_cache[ck] = out
	return out


## Pacote das ligas sem ficha escrita: a organização do presidente e as promoções e séries
## regionais (a marca delas manda).
static func _derive(out: Dictionary, ident: Dictionary) -> void:
	var c1: Color = out["c1"]
	var c2: Color = out["c2"]
	var name := String(out["name"])
	var hsh := absi(name.hash())
	var mk: Dictionary = ident.get("mark", {})
	var c3 := c2
	if not mk.is_empty():
		c3 = Color(String(mk.get("c3", mk.get("c2", c2.to_html(false)))))
	# O destaque é a cor clara da marca; se as duas forem escuras, a principal clareada.
	var accent := c3 if c3.get_luminance() > 0.35 else (c2 if c2.get_luminance() > 0.35 else c1.lightened(0.45))
	if absf(accent.get_luminance() - c1.get_luminance()) < 0.12:
		accent = c1.lightened(0.5)
	out["accent"] = accent
	# Painel de TV: quase preto, puxado para a cor da casa.
	var base := c1 if c1.get_luminance() < 0.8 else c2
	out["panel"] = Color(0.03, 0.03, 0.04).lerp(base.darkened(0.55), 0.55)
	out["stripe"] = c1 if c1.get_luminance() > 0.12 and c1.get_luminance() < 0.85 else accent
	var form := String(mk.get("f", ""))
	out["cut"] = String(FORM_CUT.get(form, CUTS[hsh % CUTS.size()]))
	var motif := String(mk.get("m", ""))
	out["pattern"] = String(MOTIF_PATTERN.get(motif, PATTERNS[(hsh / 5) % PATTERNS.size()]))
	var short := String(out["logo"])
	if short == "" or short.length() > 6:
		short = Promotions._initials(name)
	out["channel"] = "%s TV" % short if String(out["key"]) != "org" else "%s TV" % short
	out["motto"] = ""
	# Cinturão: couro na cor escura da casa, metal pelo nome (ouro na maioria, prata em parte),
	# a pedra na cor principal.
	var strap := c1.darkened(0.55) if c1.get_luminance() < 0.6 else c2.darkened(0.4)
	var metal := Color("#D4B15A") if hsh % 4 != 0 else Color("#C7CDD2")
	out["belt"] = {"strap": strap, "metal": metal, "gem": c1 if c1.get_luminance() > 0.1 else accent, "plate": ["redonda", "octogono", "escudo", "losango", "hexagono"][(hsh / 11) % 5]}


## Letra de títulos da casa: a do UFC licenciado, a do circuito, ou uma Saira com peso e largura
## da forma da marca (a placa inclinada pede letra larga e inclinada; o selo redondo, mais fina).
static func title_font(look: Dictionary) -> Font:
	var ident: Dictionary = look.get("ident", {})
	if look.has("real"):
		var rf := RealOrgs.font(look["real"])
		if rf != null:
			return rf
	var fallback: Font = null
	var k := "F|" + String(look.get("cut", "")) + "|" + String(look.get("key", ""))
	if _cache.has(k):
		fallback = _cache[k]
	else:
		var spec: Array = {"inclinada": [900.0, 118.0, 0.16], "reta": [760.0, 96.0, 0.0], "chanfro": [860.0, 108.0, 0.06], "ponta": [880.0, 88.0, 0.1]}.get(String(look.get("cut", "")), [900.0, 112.0, 0.0])
		var f := BrandLogo.saira(float(spec[0]), float(spec[1]))
		if float(spec[2]) != 0.0:
			f.variation_transform = Transform2D(Vector2(1, 0), Vector2(float(spec[2]), 1), Vector2.ZERO)
		fallback = f
		_cache[k] = f
	return OrgMarks.title_font(ident, fallback)


## A marca da casa como textura (`px` de altura): o logo oficial do UFC licenciado, o emblema do
## circuito, a marca da promoção, a da liga do presidente ou a da liga rival. `mono`: branca, com
## o desenho guardado pela claridade (lona, marca d'água, placa do cinturão).
static func mark(look: Dictionary, px: int, mono: bool = false) -> Texture2D:
	var ident: Dictionary = look.get("ident", {})
	var key := String(look.get("key", ""))
	var c1: Color = look.get("c1", Color.RED)
	var c2: Color = look.get("c2", Color.BLACK)
	# Mundo real: o logo oficial baixado do site (a versão que aparece sobre o painel escuro).
	if look.has("real") and RealOrgs.has_logo(look["real"]):
		return RealOrgs.logo(look["real"], "branco" if mono else "escuro")
	var league := OrgMarks.league(ident)
	if league != "":
		return OrgMarks.league_texture(league, mono)
	var off := OrgMarks.logo(ident, mono)
	if off != null:
		return off
	if key == "ufc":
		key = "lgc"
	if OrgEmblems.has(key):
		return OrgEmblems.texture(key, px, c1, c2, mono)
	if key == "org":
		var w: GameWorld = Autoloads.world()
		var t: Team = w.user_team() if w != null else null
		if t == null:
			return null
		if not t.logo_art.is_empty():
			return LogoArt.texture(t.logo_art, LogoArt.who(t).merged({"c1": c1, "c2": c2}, true), px, LogoArt.level(px * 0.6), false, mono)
		return OrgEmblems.mark_texture(t.short.to_upper(), GymLogo.league_frame(GymLogo.style_of(t)), c1, c2, px, mono)
	if key == "reality":
		return OrgEmblems.mark_texture("CASA", "octogono", c1, c2, px, mono, "grade")
	if key == "rival":
		return OrgEmblems.mark_texture(String(look.get("logo", "LR")), "escudo", c1, c2, px, mono, "estrela")
	var mk: Dictionary = ident.get("mark", {})
	if mk.is_empty() and String(look.get("name", "")) != "":
		mk = Promotions.series_mark(String(look["name"]))
	if not mk.is_empty():
		return PromoMarks.texture(mk, px, mono)
	return OrgEmblems.mark_texture(String(look.get("logo", "")), "octogono", c1, c2, px, mono)


## Texto que vai em cima da cor `bg`.
static func ink_on(bg: Color) -> Color:
	return Color("#111214") if bg.get_luminance() > 0.6 else Color(0.97, 0.97, 0.97)


# --- Desenho ----------------------------------------------------------------------------------

## O contorno de uma placa com o corte da casa, dentro de `r`. `flip` espelha (a placa que entra
## pela esquerda).
static func plate_points(r: Rect2, cut: String, flip: bool = false, depth: float = INF) -> PackedVector2Array:
	var x0 := r.position.x
	var y0 := r.position.y
	var x1 := r.end.x
	var y1 := r.end.y
	# `depth`: o corte nunca passa disso (painel alto não perde o texto da ponta).
	var h := minf(r.size.y, depth)
	var pts := PackedVector2Array()
	match cut:
		"reta":
			pts = PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)])
		"chanfro":
			var c := h * 0.28
			pts = PackedVector2Array([Vector2(x0 + c, y0), Vector2(x1, y0), Vector2(x1, y1 - c), Vector2(x1 - c, y1), Vector2(x0, y1), Vector2(x0, y0 + c)])
		"ponta":
			var p := h * 0.34
			pts = PackedVector2Array([Vector2(x0, y0), Vector2(x1 - p, y0), Vector2(x1, y0 + r.size.y * 0.5), Vector2(x1 - p, y1), Vector2(x0, y1)])
		_:
			var s := h * 0.32
			pts = PackedVector2Array([Vector2(x0 + s, y0), Vector2(x1, y0), Vector2(x1 - s, y1), Vector2(x0, y1)])
	if flip:
		var cx := r.position.x + r.size.x * 0.5
		for i in pts.size():
			pts[i] = Vector2(2.0 * cx - pts[i].x, pts[i].y)
	return pts


## A textura de fundo da casa dentro de `r`, em `col` (já com o alfa). Desenhada em linhas e
## polígonos simples: barata o bastante para o cartaz e o painel de TV.
static func draw_pattern(ci: CanvasItem, r: Rect2, pattern: String, col: Color, scale: float = 1.0) -> void:
	var x0 := r.position.x
	var y0 := r.position.y
	var w := r.size.x
	var h := r.size.y
	var u := maxf(6.0, 18.0 * scale)
	match pattern:
		"grade":
			var x := x0
			while x <= x0 + w:
				ci.draw_line(Vector2(x, y0), Vector2(x, y0 + h), col, 1.0)
				x += u
			var y := y0
			while y <= y0 + h:
				ci.draw_line(Vector2(x0, y), Vector2(x0 + w, y), col, 1.0)
				y += u
		"raios":
			var c := Vector2(x0 + w * 0.82, y0 + h * 1.05)
			for i in 18:
				var a := PI + PI * (float(i) + 0.5) / 18.0
				var a2 := a + PI / 36.0
				var far := maxf(w, h) * 1.8
				if i % 2 == 0:
					ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * far, c + Vector2(cos(a2), sin(a2)) * far]), col)
		"colmeia":
			var rr := u * 0.7
			var row := 0
			var y := y0
			while y < y0 + h + rr:
				var x := x0 + (rr * 0.87 if row % 2 == 1 else 0.0)
				while x < x0 + w + rr:
					var pts := PackedVector2Array()
					for k in 7:
						var a := TAU * float(k) / 6.0 + PI / 6.0
						pts.append(Vector2(x, y) + Vector2(cos(a), sin(a)) * rr * 0.92)
					ci.draw_polyline(pts, col, 1.0)
					x += rr * 1.74
				y += rr * 1.5
				row += 1
		"ondas":
			var y := y0 + u * 0.5
			while y < y0 + h + u:
				var pts := PackedVector2Array()
				var x := x0
				while x <= x0 + w + 4.0:
					pts.append(Vector2(x, y + sin(x / u * 1.4) * u * 0.28))
					x += 4.0
				ci.draw_polyline(pts, col, 1.2)
				y += u * 0.8
		"estrelas":
			var n := int(w * h / (u * u * 3.0))
			for i in mini(n, 140):
				var px := x0 + fmod(float(i) * 97.31, 1.0) * 0.0 + fmod(float(i) * 53.7 + float(i * i) * 0.37, w)
				var py := y0 + fmod(float(i) * 31.9 + float(i * i) * 0.71, h)
				var s := u * (0.08 + 0.12 * fmod(float(i) * 0.618, 1.0))
				ci.draw_colored_polygon(PackedVector2Array([Vector2(px, py - s * 2.2), Vector2(px + s * 0.5, py), Vector2(px, py + s * 2.2), Vector2(px - s * 0.5, py)]), col)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(px - s * 2.2, py), Vector2(px, py - s * 0.5), Vector2(px + s * 2.2, py), Vector2(px, py + s * 0.5)]), col)
		"losangos":
			var y := y0
			var row := 0
			while y < y0 + h + u:
				var x := x0 + (u * 0.5 if row % 2 == 1 else 0.0)
				while x < x0 + w + u:
					ci.draw_polyline(PackedVector2Array([Vector2(x, y - u * 0.5), Vector2(x + u * 0.5, y), Vector2(x, y + u * 0.5), Vector2(x - u * 0.5, y), Vector2(x, y - u * 0.5)]), col, 1.0)
					x += u
				y += u * 0.5
				row += 1
		"listras":
			var y := y0
			var k := 0
			while y < y0 + h:
				if k % 2 == 0:
					ci.draw_rect(Rect2(x0, y, w, u * 0.5), col)
				y += u * 0.5
				k += 1
		"pontos":
			var y := y0 + u * 0.5
			var row := 0
			while y < y0 + h:
				var x := x0 + (u * 0.5 if row % 2 == 1 else u * 0.0) + u * 0.25
				while x < x0 + w:
					ci.draw_circle(Vector2(x, y), u * 0.09, col)
					x += u
				y += u * 0.5
				row += 1
		_:
			# Riscos inclinados (a textura das transmissões grandes).
			var sl := h * 0.6
			var x := x0 - sl
			var k := 0
			while x < x0 + w + sl:
				var bw := u * (0.35 if k % 3 != 0 else 0.9)
				ci.draw_colored_polygon(PackedVector2Array([Vector2(x + sl, y0), Vector2(x + sl + bw, y0), Vector2(x + bw, y0 + h), Vector2(x, y0 + h)]), col)
				x += u * 1.4
				k += 1


## O pacote da organização de topo do jogo (o UFC licenciado, a LGC ou a liga do presidente).
static func top(w: GameWorld) -> Dictionary:
	return of(top_ident(w))


static func top_ident(w: GameWorld) -> Dictionary:
	if w != null and w.is_president() and not w.plays_ufc():
		var t := w.user_team()
		if t != null:
			return {"key": "org", "name": t.name, "logo": t.short.to_upper(), "c1": t.color1, "c2": t.color2, "shape": "octogono"}
	return Promotions.ident_of_name(w, Promotions.top_short() + " 1")
