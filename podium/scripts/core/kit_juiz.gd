class_name KitJuiz
extends RefCounted
## O uniforme de quem apita, por modalidade, como nos torneios de verdade: no futebol camisa com escudo, calção e meião
## pretos; no basquete camisa cinza com as laterais pretas e calça preta; no judô e no taekwondo paletó e gravata; na
## natação tudo branco. O estilo vai na pessoa, em p["juiz"]; a cor da camisa do futebol, em p["juiz_cor"].

const Cut := Kits.Cut
const PRETO := Color("#14161b")
const NOITE := Color("#131c34")
const BRANCO := Color("#f3f4f6")
const CORPO := {"futebol": "leve", "basquete": "leve", "gandula": "leve"}

## Camisas do futebol, da preferida para a de reserva: vale a primeira que não se confunde com ninguém em campo.
const CAMISAS := ["#17191f", "#e6f03a", "#ff6a52", "#35b9d8", "#7a4fc0"]


static func camisa(em_campo: Array) -> Color:
	var lista: Array[Color] = []
	for c: String in CAMISAS:
		lista.append(Color(c))
	return Kits.longe(lista, em_campo)


static func veste(sp: Dictionary, k: Dictionary, p: Dictionary) -> void:
	var polo := {"gola": 1, "top_neck": Vector4(0.080, 0.96, 0.372, 0.70), "top_sleeve": 0.33, "top_hem": 0.075}
	var sapato := {"shoe_col": PRETO, "shoe_col2": Color("#2b2e36"), "sock_col": PRETO}
	var estilo := str(p.get("juiz", ""))
	match estilo:
		"futebol":
			var c: Color = p.get("juiz_cor", Color(CAMISAS[0]))
			var escura := c.get_luminance() < 0.2
			var vivo := Color("#e6f03a") if escura else PRETO
			sp.merge({"folga_cima": 0.62, "folga_baixo": 0.92, "casco": false}, true)
			k.merge({"design": Cut.FOOTBALL, "top_sleeve": 0.30, "top_hem": 0.075, "tela": 1.0, "elastico": 1.0, "top_neck": Vector4(0.086, 0.70, 0.392, 0.69),
				"gola": 1, "top_col": c, "top_col2": c.lightened(0.10) if escura else c.darkened(0.18), "top_col3": vivo, "top_pattern": 7, "trim_col": vivo, "trim_w": 0.006, "text_col": vivo,
				"bot_leg": 0.345, "bot_waist": 0.30, "bot_col": PRETO, "bot_col2": vivo, "bot_pattern": 20, "sock": 0.45, "sock_col": PRETO, "meia_des": 2,
				"number": Kits.number(0, 0), "code": Kits.code("", 0), "crest": 1.0, "team_code": Kits.code("JM"), "team_primary": Color("#1b3f8f"), "team_secondary": Color("#e8b93a"), "team_style": 4,
				"shoe_col": PRETO, "shoe_col2": Color("#d8dbe2"), "wrist": Vector2(0.030, 0.0), "wrist_col": Color("#0c0d10")}, true)
		"basquete":
			sp.merge({"folga_cima": 0.62, "folga_baixo": 0.66}, true)
			k.merge({"top_sleeve": 0.33, "top_hem": 0.27, "tucked": true, "tela": 0.8, "gola": 3, "top_neck": Vector4(0.092, 0.80, 0.392, 0.72), "top_col": Color("#a9afb9"),
				"top_col2": PRETO, "top_pattern": 1, "trim_col": PRETO, "trim_w": 0.010, "bot_col": PRETO, "bot_waist": 0.31}, true)
			k.merge(sapato, true)
		"volei":
			sp.merge({"folga_cima": 0.66, "folga_baixo": 0.70}, true)
			k.merge(polo, true)
			k.merge({"top_col": BRANCO, "top_col2": Color("#1c4fae"), "top_pattern": 7, "trim_col": Color("#1c4fae"), "trim_w": 0.007, "bot_col": NOITE, "shoe_col": BRANCO, "sock_col": BRANCO}, true)
		"gandula":
			sp.merge({"folga_cima": 0.72, "folga_baixo": 0.80}, true)
			k.merge(polo, true)
			k.merge({"top_col": Color("#f0b43a"), "top_col2": NOITE, "top_pattern": 1, "trim_col": NOITE, "bot_leg": 0.36, "bot_waist": 0.30, "bot_col": NOITE, "sock": 0.17, "sock_col": BRANCO}, true)
		"paleta", "partida":
			# paletó com camisa branca e gravata
			var tom := NOITE if estilo == "paleta" else Color("#a81f2d")
			sp.merge({"folga_cima": 0.55, "folga_baixo": 0.62}, true)
			k.merge({"design": Cut.RIDING, "top_sleeve": 0.985, "top_hem": -0.10, "top_col": tom, "top_pattern": 0, "trim_col": tom.darkened(0.3), "trim_w": 0.004,
				"top_neck": Vector4(0.10, 1.0, 0.40, 0.62), "bot_col": Color("#20242e") if estilo == "paleta" else Color("#d9d3c4"), "cloth_gloss": 0.08}, true)
			k.merge(sapato, true)
		"boxe":
			sp.merge({"folga_cima": 0.58, "folga_baixo": 0.66}, true)
			k.merge(polo, true)
			k.merge({"top_hem": 0.27, "tucked": true, "top_col": Color("#bcd3ec"), "trim_col": NOITE, "trim_w": 0.006, "bot_col": PRETO, "bot_waist": 0.31, "glove": 0.62, "glove_col": Color("#e8edf4")}, true)
			k.merge(sapato, true)
		"luta":
			sp.merge({"folga_cima": 0.62, "folga_baixo": 0.68}, true)
			k.merge(polo, true)
			k.merge({"top_col": BRANCO, "trim_col": Color("#c4202f"), "top_col2": Color("#1c4fae"), "top_pattern": 1, "bot_col": NOITE, "shoe_col": BRANCO}, true)
		"natacao":
			sp.merge({"folga_cima": 0.66, "folga_baixo": 0.72}, true)
			k.merge(polo, true)
			k.merge({"top_col": BRANCO, "trim_col": Color("#c9ced8"), "bot_col": Color("#eceef1"), "shoe_col": BRANCO, "sock_col": BRANCO}, true)
		"campo":
			sp.merge({"folga_cima": 0.68, "folga_baixo": 0.72}, true)
			k.merge(polo, true)
			k.merge({"top_col": Color("#c9dcf0"), "top_col2": NOITE, "trim_col": NOITE, "bot_col": NOITE, "shoe_col": BRANCO}, true)
		"beisebol":
			sp.merge({"folga_cima": 0.72, "folga_baixo": 0.80}, true)
			k.merge(polo, true)
			k.merge({"top_hem": 0.27, "tucked": true, "top_col": Color("#8fb0d6"), "trim_col": PRETO, "trim_w": 0.012, "bot_col": Color("#50555f"), "bot_waist": 0.31}, true)
			k.merge(sapato, true)
		"cricket":
			sp.merge({"folga_cima": 0.72, "folga_baixo": 0.80}, true)
			k.merge(polo, true)
			k.merge({"top_col": BRANCO, "trim_col": Color("#d5d8de"), "bot_col": PRETO, "shoe_col": BRANCO}, true)
		_:
			sp.merge({"folga_cima": 0.70, "folga_baixo": 0.74}, true)
			k.merge(polo, true)
			k.merge({"top_col": Color("#1797a8"), "top_col2": Color("#0f6f80"), "top_pattern": 7, "trim_col": NOITE, "bot_col": NOITE}, true)
