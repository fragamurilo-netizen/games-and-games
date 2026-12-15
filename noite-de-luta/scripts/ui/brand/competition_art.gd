class_name CompetitionArt
extends RefCounted
## Arte da competição atrás do lutador no topo da ficha (3.26): o fundo no painel escuro da casa,
## o palco dela visto de frente (octógono, decágono da PFL, hexágono, ringue do RIZIN, jaula
## redonda do ONE) em linhas na cor de destaque, o logo oficial grande em marca-d'água (Mundo
## real; no UFC licenciado, o logo do UFC), três fachos de luz chapados de cima e o filete da
## casa embaixo. Sem degradê nem brilho: formas lisas, como nos cartazes oficiais.

## Lados do palco pelo nome das regras (RealOrgs) ou pela forma da marca no mundo fictício.
const SIDES := {"octogono": 8, "gaiola": 8, "decagono": 10, "hexagono": 6, "ringue": 4, "circular": 0}


## Liga de verdade dos atletas das regionais e do ONE (vida.liga_real) pelo nome em RealOrgs.
const REAL_LEAGUE := {"one": "ONE Championship", "ksw": "KSW", "oktagon": "Oktagon MMA", "aca": "ACA", "rizin": "RIZIN"}


## A competição do atleta: o UFC de quem tem contrato lá, a liga em que tem contrato, a liga de
## verdade das regionais (Mundo real), senão a da luta marcada ou a da última luta. {} quando não
## há nada (amador sem liga).
static func ident_of(w: GameWorld, f: Fighter) -> Dictionary:
	if w == null or f == null:
		return {}
	if Promotions.on_roster(w, f):
		return Promotions.ident_of_name(w, Promotions.top_name() + " 1")
	var lg := Leagues.org_of(f)
	if lg != "":
		return Promotions._league_ident(lg)
	var real := String(REAL_LEAGUE.get(String(f.vida.get("liga_real", "")), ""))
	if real != "" and RealOrgs.active():
		return {"key": "real", "name": real}
	var b := w.bout(f.bout_id)
	if b != null and b.status == "marcada" and b.has(f.id):
		var ev := w.event(b.event_id)
		if ev != null:
			return Promotions.identity(w, ev)
	for i in range(f.history.size() - 1, -1, -1):
		var nm := String((f.history[i] as Dictionary).get("event", ""))
		if nm != "":
			return Promotions.ident_of_name(w, nm)
	return {}


## Cores e peças da arte: painel (fundo), destaque (linhas e filete), logo (textura) e lados.
static func parts(ident: Dictionary, champ: bool) -> Dictionary:
	var e := RealOrgs.of(ident)
	var panel := Color("#0E0E10")
	var accent := UIColors.L_RED
	var logo: Texture2D = null
	var badge: Texture2D = null
	var stage := String(ident.get("shape", "octogono"))
	if not e.is_empty():
		panel = RealOrgs.color(e, "painel", panel)
		accent = RealOrgs.color(e, "destaque", accent)
		var lg: Array = RealOrgs.logo_on(e, panel)
		if not lg.is_empty():
			logo = lg[0]
			badge = lg[0]
		var white := RealOrgs.logo(e, "branco")
		if white != null:
			logo = white
		stage = String((e.get("regras", {}) as Dictionary).get("palco", stage))
	elif not ident.is_empty():
		var c1: Color = ident.get("c1", accent)
		var c2: Color = ident.get("c2", panel)
		panel = (c2 if c2.get_luminance() < c1.get_luminance() else c1).darkened(0.55)
		accent = c1 if c1.get_luminance() > 0.12 else c2
	if String(ident.get("key", "")) == "ufc":
		var ufc := OrgMarks.ufc(true)
		if ufc != null:
			logo = ufc
			badge = OrgMarks.ufc(false)
		accent = OrgMarks.UFC_RED
		stage = "octogono"
	if panel.get_luminance() > 0.12:
		panel = panel.darkened(0.6)
	if accent.get_luminance() < 0.05:
		accent = Color("#9A9A9A")
	if champ:
		accent = ChampBelt.GOLD
	return {"panel": panel, "accent": accent, "logo": logo, "badge": badge, "sides": int(SIDES.get(stage, 8)), "name": String(ident.get("name", ""))}


## Pinta a arte no fundo de `stage` (atrás dos filhos). `focus_x`: onde fica o lutador (0 a 1).
static func backdrop(stage: Control, w: GameWorld, f: Fighter, focus_x: float = 0.72) -> Dictionary:
	var p := parts(ident_of(w, f), w != null and f != null and w.rank_of(f) == 0)
	stage.draw.connect(func(): paint(stage, p, focus_x))
	return p


static func paint(c: Control, p: Dictionary, focus_x: float) -> void:
	var sz := c.size
	var panel: Color = p["panel"]
	var accent: Color = p["accent"]
	c.draw_rect(Rect2(Vector2.ZERO, sz), panel)
	# O campo da casa atrás do lutador: a cor de destaque, escura e chapada, com uma borda inclinada.
	var edge := sz.x * (focus_x - 0.34)
	c.draw_colored_polygon(PackedVector2Array([Vector2(edge + sz.y * 0.18, 0), Vector2(sz.x, 0), Vector2(sz.x, sz.y), Vector2(edge, sz.y)]),
		Color(accent.darkened(0.62), 0.85))
	# Fachos de luz de cima, chapados.
	var cx := sz.x * focus_x
	for i in 3:
		var top := cx + (i - 1) * sz.x * 0.16
		var spread := sz.x * (0.2 + 0.04 * i)
		c.draw_colored_polygon(PackedVector2Array([Vector2(top - 8, 0), Vector2(top + 8, 0), Vector2(top + spread * 0.5, sz.y), Vector2(top - spread * 0.5, sz.y)]),
			Color(1, 1, 1, 0.04))
	# O logo da casa em marca-d'água, grande, atrás do lutador e cortado pela borda de cima.
	var logo: Texture2D = p["logo"]
	if logo != null:
		var lw := sz.x * 0.78
		var lh := lw * float(logo.get_height()) / maxf(1.0, float(logo.get_width()))
		if lh > sz.y * 0.7:
			lh = sz.y * 0.7
			lw = lh * float(logo.get_width()) / maxf(1.0, float(logo.get_height()))
		c.draw_texture_rect(logo, Rect2(Vector2(sz.x - lw * 0.92, sz.y * 0.06), Vector2(lw, lh)), false, Color(1, 1, 1, 0.13))
	# O palco de frente: a grade de cima e a borda da lona, com os postes.
	var center := Vector2(cx, sz.y * 1.02)
	var r := sz.y * 0.86
	var sides := int(p["sides"])
	var rail := _ring(center, Vector2(r, r * 0.42), sides, -r * 0.55)
	var canvas_pts := _ring(center, Vector2(r * 0.96, r * 0.3), sides, 0.0)
	var line := Color(accent.lightened(0.1), 0.5)
	_outline(c, rail, line, 2.5)
	_outline(c, canvas_pts, Color(accent, 0.32), 2.0)
	if sides > 0:
		for i in rail.size():
			c.draw_line(rail[i], canvas_pts[i], Color(accent, 0.3), 2.5, true)
	else:
		for i in range(0, rail.size(), 4):
			c.draw_line(rail[i], canvas_pts[i], Color(accent, 0.24), 1.6, true)
	# O logo oficial pequeno no canto, como a assinatura da página da liga.
	var badge: Texture2D = p.get("badge", null)
	if badge != null:
		var bh := 24.0
		var bw := bh * float(badge.get_width()) / maxf(1.0, float(badge.get_height()))
		if bw > 96.0:
			bw = 96.0
			bh = bw * float(badge.get_height()) / maxf(1.0, float(badge.get_width()))
		c.draw_texture_rect(badge, Rect2(Vector2(sz.x - bw - 12, 12), Vector2(bw, bh)), false)
	# O filete da casa no pé da faixa, como nas páginas oficiais.
	c.draw_rect(Rect2(0, sz.y - 4, sz.x, 4), accent)


static func _ring(center: Vector2, radius: Vector2, sides: int, lift: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := sides if sides > 0 else 40
	var turn := PI / float(n) if sides == 4 else (PI / float(n) * 0.5 if sides > 0 else 0.0)
	for i in n:
		var a := TAU * float(i) / float(n) + turn + PI * 0.5
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y + lift))
	return pts


static func _outline(c: Control, pts: PackedVector2Array, color: Color, width: float) -> void:
	var closed := pts.duplicate()
	closed.append(pts[0])
	c.draw_polyline(closed, color, width, true)
