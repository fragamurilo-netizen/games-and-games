extends RefCounted
## Geografia e negócios do boxe das carreiras: de onde saem os boxeadores, onde se luta,
## quem promove e os torneios amadores. Todos os nomes de empresa e de torneio são inventados.

const REGIONS: Array[String] = ["Sul-americano", "Norte-americano", "Europeu", "Africano", "Ásia-Pacífico"]

## Peso de cada país por faixa (até 57 kg, até 70 kg, acima) e a região dele.
const NATIONS := {
	"MEX": [16.0, 8.0, 3.0, 1], "USA": [8.0, 16.0, 20.0, 1], "ENG": [6.0, 11.0, 12.0, 2], "JPN": [14.0, 3.0, 0.3, 4],
	"PHI": [11.0, 2.0, 0.1, 4], "THA": [8.0, 2.0, 0.1, 4], "PUR": [4.0, 3.0, 1.0, 1], "CUB": [2.0, 4.0, 5.0, 1],
	"UKR": [1.5, 4.0, 5.0, 2], "KAZ": [2.0, 4.0, 2.5, 4], "UZB": [2.5, 3.5, 2.0, 4], "RUS": [1.5, 5.0, 6.0, 2],
	"ARG": [4.0, 5.0, 3.0, 0], "BRA": [4.0, 5.0, 4.0, 0], "COL": [4.0, 3.0, 1.5, 0], "VEN": [4.0, 2.0, 1.0, 0],
	"PAN": [3.0, 2.0, 0.5, 1], "NCA": [4.0, 2.0, 0.5, 1], "DOM": [2.5, 3.0, 2.0, 1], "RSA": [5.0, 3.0, 2.0, 3],
	"GHA": [3.0, 2.5, 1.5, 3], "NGA": [1.0, 3.0, 5.0, 3], "TAN": [3.0, 2.0, 0.5, 3], "UGA": [1.5, 1.5, 0.5, 3],
	"FRA": [2.5, 4.0, 4.0, 2], "GER": [1.0, 4.0, 5.0, 2], "POL": [0.8, 4.0, 5.0, 2], "ITA": [2.0, 3.0, 2.0, 2],
	"ESP": [3.0, 3.0, 1.0, 2], "IRL": [2.5, 3.0, 1.5, 2], "SCO": [1.5, 1.5, 0.8, 2], "WAL": [1.2, 1.3, 0.8, 2],
	"AUS": [2.0, 5.0, 4.0, 4], "NZL": [0.6, 2.0, 3.0, 4], "CAN": [1.5, 4.0, 3.0, 1], "CHN": [4.0, 2.5, 2.5, 4],
	"KOR": [2.0, 1.0, 0.3, 4], "IDN": [3.0, 1.0, 0.1, 4], "GEO": [0.8, 1.5, 1.5, 2], "CRO": [0.3, 1.0, 2.5, 2],
	"SWE": [0.3, 1.0, 1.2, 2], "COD": [0.5, 1.5, 2.5, 3], "CMR": [0.5, 1.5, 2.5, 3], "NED": [0.5, 1.2, 1.2, 2],
	"ROU": [0.6, 1.5, 1.0, 2], "CHI": [1.2, 1.0, 0.5, 0], "URU": [0.6, 0.8, 0.5, 0], "PER": [1.5, 1.0, 0.4, 0],
	"ECU": [1.0, 1.0, 0.5, 0], "POR": [0.6, 0.8, 0.5, 2]}
## Países onde o boxe feminino pesa mais do que o masculino sugere.
const WOMEN := {"ARG": 2.2, "BRA": 1.5, "GER": 1.7, "SWE": 2.5, "FRA": 1.5, "KOR": 1.6, "IRL": 1.5, "CAN": 1.4, "PHI": 0.4, "RUS": 0.7}

## Cidade, país e porte da praça (1 ginásio de bairro, 5 capital do boxe).
const CITIES: Array = [
	["São Paulo", "BRA", 4], ["Rio de Janeiro", "BRA", 3], ["Santos", "BRA", 2], ["Salvador", "BRA", 2],
	["Belo Horizonte", "BRA", 2], ["Porto Alegre", "BRA", 2], ["Recife", "BRA", 1], ["Osasco", "BRA", 1],
	["Buenos Aires", "ARG", 4], ["Córdoba", "ARG", 2], ["Mar del Plata", "ARG", 2], ["Santiago", "CHI", 2],
	["Montevidéu", "URU", 2], ["Bogotá", "COL", 2], ["Barranquilla", "COL", 2], ["Caracas", "VEN", 2], ["Lima", "PER", 2],
	["Cidade do México", "MEX", 5], ["Guadalajara", "MEX", 4], ["Tijuana", "MEX", 3], ["Monterrey", "MEX", 3],
	["Los Angeles", "USA", 5], ["Las Vegas", "USA", 5], ["Nova York", "USA", 5], ["Filadélfia", "USA", 3],
	["Houston", "USA", 3], ["San Antonio", "USA", 3], ["Chicago", "USA", 3], ["Atlantic City", "USA", 3], ["Miami", "USA", 3],
	["San Juan", "PUR", 3], ["Cidade do Panamá", "PAN", 2], ["Manágua", "NCA", 2], ["Santo Domingo", "DOM", 2],
	["Montreal", "CAN", 3], ["Toronto", "CAN", 3], ["Londres", "ENG", 5], ["Manchester", "ENG", 4], ["Liverpool", "ENG", 3],
	["Birmingham", "ENG", 3], ["Sheffield", "ENG", 3], ["Glasgow", "SCO", 3], ["Cardiff", "WAL", 3], ["Dublin", "IRL", 3],
	["Paris", "FRA", 4], ["Marselha", "FRA", 2], ["Berlim", "GER", 3], ["Hamburgo", "GER", 3], ["Varsóvia", "POL", 3],
	["Milão", "ITA", 2], ["Roma", "ITA", 2], ["Barcelona", "ESP", 3], ["Madri", "ESP", 2], ["Kiev", "UKR", 3],
	["Moscou", "RUS", 3], ["Ecaterimburgo", "RUS", 2], ["Almaty", "KAZ", 3], ["Tashkent", "UZB", 3],
	["Tóquio", "JPN", 5], ["Osaka", "JPN", 3], ["Nagoia", "JPN", 2], ["Bangkok", "THA", 3], ["Manila", "PHI", 3], ["Cebu", "PHI", 2],
	["Seul", "KOR", 2], ["Xangai", "CHN", 3], ["Jacarta", "IDN", 2], ["Sydney", "AUS", 3], ["Melbourne", "AUS", 3],
	["Auckland", "NZL", 2], ["Joanesburgo", "RSA", 3], ["Cidade do Cabo", "RSA", 2], ["Acra", "GHA", 2], ["Lagos", "NGA", 2],
	["Dar es Salaam", "TAN", 1], ["Riad", "KSA", 5], ["Dubai", "UAE", 4]]

## Promotoras: nome, país, porte (1 a 5), quanto paga, quanto protege quem constrói,
## palavra (o que promete e cumpre), transmissão, cor e quem manda.
const HOUSES: Array = [
	["Ringue da Vila", "BRA", 1, 0.85, 0.5, 0.9, "", "7A5B2E", "Nilo Barreto"],
	["Nocaute Eventos", "BRA", 2, 0.95, 0.7, 0.6, "TV Arena", "B3261E", "Vera Lacerda"],
	["Rioplatense Box", "ARG", 2, 0.9, 0.6, 0.7, "Canal Cuerda", "2F6FA8", "Hugo Ferrante"],
	["Sol del Ring", "MEX", 3, 1.0, 0.8, 0.6, "Canal Cuerda", "C4571B", "Chucho Medrano"],
	["Frontera Boxeo", "MEX", 3, 1.1, 0.6, 0.5, "RingStream", "1F7A4D", "Lupe Arizmendi"],
	["Liberty Ring", "USA", 4, 1.15, 0.9, 0.7, "RingStream", "26427A", "Sol Abramson"],
	["Grand Canvas", "USA", 5, 1.3, 0.7, 0.4, "Canvas+", "6A1B2D", "Marcus Dell"],
	["Coast Gloves", "USA", 2, 0.95, 0.5, 0.8, "", "3C7D8C", "Rita Kowal"],
	["Crown Hall Boxing", "ENG", 4, 1.2, 0.8, 0.6, "Canvas+", "4B2A6B", "Terry Hallam"],
	["Old Mill Promotions", "ENG", 2, 0.85, 0.7, 0.9, "", "59636E", "Joan Pickering"],
	["Hansa Boxring", "GER", 3, 1.05, 1.0, 0.7, "Sporteins", "2E2E2E", "Uwe Brandt"],
	["Étoile Boxe", "FRA", 3, 1.05, 0.8, 0.7, "Sporteins", "1E4FA3", "Inès Caradec"],
	["Steppe Boxing", "KAZ", 3, 1.1, 0.6, 0.5, "RingStream", "0E8C86", "Arman Seitov"],
	["Kabuto Boxing", "JPN", 3, 1.05, 0.9, 0.95, "Kabuto TV", "B01E3C", "Kenji Morikawa"],
	["Manila Pearl", "PHI", 2, 0.8, 0.5, 0.7, "Kabuto TV", "D08A1D", "Boy Salonga"],
	["Red Desert Boxing", "AUS", 2, 1.0, 0.7, 0.8, "", "A8451F", "Bronwyn Tate"],
	["Savana Ring", "RSA", 2, 0.85, 0.5, 0.7, "", "5E7C2B", "Sipho Dube"],
	["Dunas Fight Week", "KSA", 5, 1.8, 0.1, 0.5, "Canvas+", "B8934A", "Faisal Harbi"]]
## Casas chefiadas por mulheres, para o texto tratar cada uma como se deve.
const LADIES: Array[int] = [1, 4, 7, 9, 11, 15]
enum {H_NAME, H_NATION, H_SIZE, H_PAY, H_BUILD, H_WORD, H_TV, H_TINT, H_BOSS}

## Entidades que pesam mais em cada região, na ordem de `BODIES`.
const LEAN: Array = [[1.2, 0.8, 1.6, 0.2], [0.8, 1.6, 0.8, 0.4], [0.8, 1.0, 1.8, 0.2], [1.0, 0.6, 1.4, 1.0], [0.8, 0.6, 0.4, 2.2]]

static var _by_region: Array = []


static func region(nation: String) -> int:
	return int(NATIONS[nation][3]) if NATIONS.has(nation) else (4 if nation in ["KSA", "UAE"] else 2)


static func band(d: int) -> int:
	return 0 if d in [0, 8, 9, 10, 11, 12, 13, 6, 19, 20] else (1 if d in [1, 2, 14, 15, 16, 7] else 2)


static func city_of(rng: RandomNumberGenerator, nation: String, size: int) -> int:
	var own: Array = []
	var near: Array = []
	for i in CITIES.size():
		if absi(int(CITIES[i][2]) - size) > 2:
			continue
		if CITIES[i][1] == nation:
			own.append(i)
		elif region(CITIES[i][1]) == region(nation):
			near.append(i)
	var pool := own if not own.is_empty() else near
	return int(pool[rng.randi_range(0, pool.size() - 1)]) if not pool.is_empty() else 0


static func houses_in(reg: int) -> Array:
	if _by_region.is_empty():
		for r in REGIONS.size():
			var list: Array = []
			for i in HOUSES.size():
				if region(HOUSES[i][H_NATION]) == r:
					list.append(i)
			_by_region.append(list)
	return _by_region[reg]
