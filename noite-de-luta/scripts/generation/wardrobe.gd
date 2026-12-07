class_name Wardrobe
extends RefCounted
## Roupa de apresentação. O combate sempre conserva o equipamento regulamentar.
const NAMES := ["Luta", "Camiseta de treino", "Regata", "Manga longa", "Moletom", "Agasalho", "Casual"]
const COLORS := [Color("171b24"), Color("ebe8df"), Color("203c68"), Color("942e3c"), Color("306048"), Color("b68b36"), Color("614a78"), Color("487d85")]
const COLOR_NAMES := ["Preto", "Branco", "Azul", "Vermelho", "Verde", "Dourado", "Roxo", "Turquesa"]
const CUTS := ["Médio", "Curto", "Compressão"]

static func outfit(look: Dictionary) -> int:
	return clampi(int(look.get("outfit", 0)), 0, NAMES.size() - 1)

static func color(look: Dictionary) -> Color:
	return COLORS[clampi(int(look.get("kit_color", 0)), 0, COLORS.size() - 1)]


## A mesma escolha já usada no combate, compartilhada com ficha e retrato.
static func fight_kit(w: GameWorld, f: Fighter) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id,f.first,f.last,"kit"])
	var t := w.team(f.team_id) if w != null else null
	var main := Color("16171b")
	var accent := Color("c8102e")
	if t != null:
		main = t.color1
		accent = t.color2 if not t.color2.is_equal_approx(main) else main.lightened(0.4)
	else:
		var a := r.randi()%Rig2D.KIT_COLORS.size()
		var b := (a+1+r.randi()%(Rig2D.KIT_COLORS.size()-1))%Rig2D.KIT_COLORS.size()
		main = Color(Rig2D.KIT_COLORS[a])
		accent = Color(Rig2D.KIT_COLORS[b])
		if absf(main.get_luminance()-accent.get_luminance())<0.18:
			accent = Color("f1f0ec") if main.get_luminance()<0.5 else Color("16171b")
	var stripe := r.randf()<0.6
	var band := r.randf()<0.65
	return {"color":color(f.look) if f.look.has("kit_color") else main,"trim":accent,
		"cut":clampi(int(f.look.get("kit_cut",0)),0,2),"stripe":stripe,"band":band}
