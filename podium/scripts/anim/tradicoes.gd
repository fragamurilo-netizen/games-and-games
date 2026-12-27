class_name Tradicoes
extends RefCounted
## O costume de cada lugar na hora de comemorar e agradecer. O traço do atleta decide se e quando ele aparece: ninguém vira
## caricatura da bandeira, e dois atletas do mesmo país comemoram de jeitos diferentes.

## Quem se curva para o adversário e para a torcida.
const CURVA := ["JPN", "KOR", "PRK", "TPE", "HKG", "CHN", "VIE", "MGL"]
## Quem agradece de palmas juntas.
const PALMAS := ["IND", "NEP", "THA", "CAM", "LAO", "SRI", "MYA", "BHU", "INA"]
## Onde a dança entra na festa.
const DANCA := ["JAM", "BRA", "CUB", "DOM", "TTO", "BAH", "BAR", "GRN", "LCA", "SKN", "ANT", "VIN", "DMA", "COL", "PUR", "NGR", "GHA", "CIV", "SEN", "CMR",
	"COD", "CGO", "ANG", "RSA", "BOT", "NAM", "ZIM", "ZAM", "KEN", "UGA", "FIJ", "SAM", "TGA", "PNG", "CPV", "GBS", "HAI", "GUY", "SUR"]
## Onde muitos agradecem com o sinal da cruz.
const CRUZ := ["BRA", "ARG", "COL", "MEX", "PER", "CHI", "ECU", "PAR", "URU", "VEN", "BOL", "CRC", "PAN", "GUA", "HON", "ESA", "NCA", "DOM", "PUR", "CUB",
	"ITA", "ESP", "POR", "POL", "CRO", "SLO", "SVK", "LTU", "IRL", "MLT", "PHI", "GRE", "ROU", "BUL", "SRB", "GEO", "ARM", "ETH", "ERI", "UKR",
	"ANG", "MOZ", "CPV", "GEQ", "RWA", "BDI", "UGA", "KEN", "COD", "CGO", "CMR", "GHA", "LBN"]
## Onde muitos tocam a testa no chão ou erguem o rosto e as mãos em agradecimento.
const CEU := ["MAR", "ALG", "TUN", "EGY", "LBA", "SUD", "MTN", "SEN", "GAM", "GUI", "MLI", "NIG", "IRQ", "IRI", "JOR", "KSA", "QAT", "UAE", "BRN", "KUW", "OMA",
	"YEM", "TUR", "AZE", "UZB", "TKM", "TJK", "KGZ", "KAZ", "PAK", "BAN", "AFG", "MDV", "MAS", "INA", "SOM", "DJI", "COM", "PLE", "SYR", "KOS", "ALB", "BIH",
	"USA", "JAM", "BAH", "KEN", "NGR", "RSA", "FIJ"]
## Quem bate no escudo do uniforme, como no futebol.
const ESCUDO := ["ARG", "URU", "BRA", "ITA", "ESP", "SRB", "CRO", "TUR", "GRE", "MAR", "ALG", "EGY", "NZL", "AUS", "GBR", "IRL", "FRA", "USA", "POL", "SEN"]


## Onde o V com os dedos sai em toda foto.
const VE := ["JPN", "KOR", "TPE", "CHN", "HKG", "THA", "VIE", "PHI", "MAS", "INA", "SGP"]
## Turma da prancha: o cumprimento é com o polegar e o mínimo.
const PRANCHA := ["surfe", "skate", "snow", "bmx", "vela", "escalada"]


## Gesto pequeno, de mão, que quem ganhou manda para a câmera, para a família ou para a torcida.
static func recado(info: Dictionary, traco: String, rg: RandomNumberGenerator) -> Array:
	var modal := str(info.get("prova_id", "")) + " " + str(info.get("modalidade", ""))
	for m: String in PRANCHA:
		if m in modal and rg.randf() < 0.7:
			return ["shaka", 1.9]
	if str(info.get("pais", "")) in VE and rg.randf() < 0.5:
		return ["paz", 1.9]
	var r := rg.randf()
	if r < {"emotivo": 0.62, "brincalhao": 0.45, "timido": 0.42, "showman": 0.34, "calmo": 0.28}.get(traco, 0.10):
		return ["coracao", 2.2]
	if traco in ["explosivo", "showman"] and r > 0.80:
		return ["silencio", 1.8]
	if traco in ["calmo", "focado", "timido", "brincalhao"] and r > 0.72:
		return ["legal", 1.7]
	return []


## O gesto do lugar, ou vazio quando o atleta não é de mostrar.
static func gesto(cod: String, traco: String, rg: RandomNumberGenerator) -> Array:
	var chance := float({"emotivo": 0.95, "showman": 0.95, "brincalhao": 0.9, "explosivo": 0.75, "calmo": 0.65, "timido": 0.6, "focado": 0.5, "frio": 0.25}.get(traco, 0.6))
	if rg.randf() > chance:
		return []
	var o: Array = []
	if cod in CURVA:
		o.append_array([["reverencia", 2.3], ["reverencia", 2.3]])
	if cod in PALMAS:
		o.append_array([["namaste", 2.4], ["namaste", 2.4]])
	if cod in DANCA and traco in ["showman", "brincalhao", "explosivo", "emotivo", "calmo"]:
		o.append_array([["danca", 3.0], ["danca", 3.0]] if traco in ["showman", "brincalhao"] else [["danca", 2.4]])
	if cod in CRUZ:
		o.append_array([["cruz", 2.7], ["cruz", 2.7]] if traco in ["emotivo", "timido", "calmo"] else [["cruz", 2.7]])
	if cod in CEU:
		o.append(["ceu", 2.4])
	if cod in ESCUDO and traco in ["explosivo", "showman", "emotivo", "focado"]:
		o.append(["escudo", 2.0])
	return [] if o.is_empty() else (o[rg.randi() % o.size()] as Array).duplicate()


## O que se faz ao ouvir o próprio nome, antes da prova: raro e curto.
static func antes(cod: String, traco: String, rg: RandomNumberGenerator) -> Array:
	if cod in CURVA and traco != "frio" and rg.randf() < 0.75:
		return ["reverencia", 1.9]
	if cod in PALMAS and rg.randf() < 0.55:
		return ["namaste", 1.9]
	if cod in CRUZ and traco in ["emotivo", "timido", "focado", "calmo"] and rg.randf() < 0.45:
		return ["cruz", 2.6]
	if cod in VE and traco in ["brincalhao", "showman", "timido"] and rg.randf() < 0.4:
		return ["paz", 1.6]
	if traco in ["calmo", "brincalhao", "timido"] and rg.randf() < 0.22:
		return ["legal", 1.5]
	return []
