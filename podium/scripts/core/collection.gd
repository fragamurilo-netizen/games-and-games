extends RefCounted
const LABELS := ["Competição", "Alternativo", "Clássico"]


static func sport(p: Dictionary) -> String:
	return str(DB.sport_by_id.get(p.get("prova_id",""),""))


static func key(p: Dictionary) -> String:
	return "%s|%s" % [p.pais,sport(p)]


static func choice(p: Dictionary) -> int:
	if p.has("prova_uniforme"):
		return clampi(int(p.prova_uniforme),0,2)
	if not Save.session_rules.is_empty() or Save.d.get("colecoes",{}).is_empty():
		return 0
	return clampi(int(Save.d.colecoes.get(key(p),0)),0,2)


static func select(p: Dictionary, variant: int) -> void:
	if variant == 0:
		Save.d.colecoes.erase(key(p))
	else:
		Save.d.colecoes[key(p)] = clampi(variant,0,2)


## A letra escolhida na ficha país × esporte dirige as três peças.
## Estampa principal, alternativa, clássica, espessura do vivo, ajuste.
## O -1 recupera a estampa especial da modalidade.
const CUTS := {
	"L":[0,7,1,-0.30,-0.08],  # lisa
	"T":[-1,4,0,-0.18,-0.04], # tom sobre tom
	"F":[2,25,6,0.04,0.09],   # faixa
	"V":[10,8,2,0.08,-0.01],  # chevron
	"R":[1,23,7,-0.12,-0.03], # recorte
	"D":[3,22,0,0.02,0.00],   # diagonal
	"G":[-1,16,12,0.14,0.07], # grafismo próprio do esporte
	"B":[5,11,12,0.20,0.08],  # barras verticais
	"C":[0,1,0,0.32,0.11]     # clássico
}


static func style(country: String, discipline: String) -> String:
	var entry: Array = DB.uniform_styles.get(discipline,[])
	if entry.is_empty():
		return ""
	var row: String = entry[1].get(country,"")
	return row.substr(int(entry[0]),1) if row.length() > int(entry[0]) else ""


const MATCH := {
	"BRA":[0,23,0], "ARG":[5,1,12], "CRO":[21,22,21], "PER":[3,0,3],
	"URU":[0,1,0], "ESP":[0,22,7], "MEX":[4,8,0], "USA":[1,7,6],
	"JPN":[13,19,0], "ITA":[0,7,0], "FRA":[12,0,0], "GER":[7,4,2],
	"NED":[0,8,0], "POR":[22,25,0], "NZL":[0,0,1], "JAM":[10,22,0]
}


static func recipe(country: String, discipline: String, variant: int) -> Dictionary:
	var team: Array = DB.collections.get("delegacoes",{}).get(country,[])
	var sport_cut: Array = DB.collections.get("esportes",{}).get(discipline,[])
	if team.size() != 3 or sport_cut.size() != 6:
		return {}
	var motif := int(team[0])
	var edge := int(team[2])
	var relief := int(team[1])
	var code := style(country,discipline)
	var cut: Array = CUTS.get(code,CUTS.G)
	var pattern := int(cut[variant])
	if pattern < 0:
		pattern = int(sport_cut[(motif+edge)%4])
	if discipline == "Futebol" and MATCH.has(country):
		pattern = int(MATCH[country][variant])
	var line := float(cut[3]) + float([0.0,0.13,0.31][variant])
	var fit := float(cut[4])
	return {"estampa":pattern, "relevo":relief if variant == 0 else (int(sport_cut[5]) if variant == 1 else 0),
		"punho":posmod(edge+variant,4), "baixo":int(sport_cut[4]) if variant != 2 else 0,
		"folga":fit, "manga_aj":fit*0.55,
		"meia_des":posmod(edge+variant,7),"vivo":line,
		"escala":0.10*float(motif-5), "altura":0.04*float(edge-5), "contraste":0.22 if code == "T" and variant == 0 else [0.83,0.70,1.0][variant],
		"relevo_f":[0.48,0.65,0.0][variant]}


static func rules(p: Dictionary, kind: String, personal: Dictionary, away: bool) -> Dictionary:
	if kind in ["tecnico","arbitro"]:
		return personal
	var discipline := sport(p)
	var variant := choice(p)
	if away and variant == 0:
		variant = 1
	var cfg := recipe(p.pais,discipline,variant)
	if cfg.is_empty():
		return personal
	if kind in Molde.FIXO:
		# Nos trajes regulamentados muda só o ajuste sobre a roupa.
		var fit := float(cfg.folga) + float([0.0,-0.08,0.09][variant])
		cfg = {"folga":fit,"folga2":0.85*fit,"manga_aj":0.72*fit}
	elif kind in ["inverno","hipismo","colete","goleiro","skate","mira","boxe","boxe_azul"]:
		cfg = {"relevo":cfg.relevo,"punho":cfg.punho,"vivo":cfg.vivo,"brilho":[0.0,0.12,-0.12][variant]}
	elif kind == "basquete" and variant == 0:
		# Preserva os grafismos próprios do basquete cinco contra cinco.
		if discipline == "Basquete":
			cfg.erase("estampa")
			cfg.erase("baixo")
	elif kind in ["futebol","rugby","hoquei","volei","raquete","beisebol"]:
		cfg.tecido = "jersey" if variant == 2 else ("pique" if kind == "raquete" else "furos")
		if variant == 2:
			cfg.gola = "polo" if kind in ["futebol","rugby","raquete"] else "careca"
			cfg.manga_aj += 0.13
		if kind in ["futebol","hoquei"]:
			cfg.folga += float([0.0,-0.12,0.17][variant])
	elif kind in ["natacao","sunga","polo","neoprene","collant","collant_curto","remo","ciclismo"]:
		cfg.brilho = 0.13 if discipline in ["Nado artístico","Ginástica rítmica"] else -0.05
		if kind in ["natacao","sunga","polo"]:
			cfg.baixo = cfg.estampa
	if not str(personal.get("modelo","")).is_empty():
		# Um molde do criador já contém estampa, gola e acabamento.
		return personal
	cfg.merge(personal,true)
	return cfg
