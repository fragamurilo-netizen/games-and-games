class_name Person
extends RefCounted
## Gera atletas: nome do país, idade, corpo, aparência e nível.

const BODIES := {
	"veloz": [[1.82, 0.05, 0.86, 0.24], [1.70, 0.05, 0.74, 0.28]],
	"fundo": [[1.75, 0.05, 0.46, 0.10], [1.65, 0.05, 0.42, 0.14]],
	"forca": [[1.91, 0.05, 0.97, 0.80], [1.79, 0.05, 0.86, 0.74]],
	"nado": [[1.91, 0.05, 0.78, 0.26], [1.78, 0.05, 0.66, 0.30]],
	"ginasta": [[1.67, 0.04, 0.97, 0.16], [1.57, 0.04, 0.74, 0.24]],
	"luta": [[1.77, 0.06, 0.92, 0.32], [1.67, 0.05, 0.78, 0.34]],
	"alto": [[1.99, 0.06, 0.74, 0.28], [1.85, 0.05, 0.62, 0.32]],
	"equipe": [[1.82, 0.06, 0.74, 0.27], [1.70, 0.05, 0.62, 0.31]],
	"tecnico": [[1.78, 0.06, 0.55, 0.42], [1.67, 0.05, 0.45, 0.40]],
	"leve": [[1.76, 0.05, 0.68, 0.18], [1.65, 0.05, 0.56, 0.24]],
}
# tom de pele (claro, escuro), origem do rosto, cores de cabelo
const LOOKS := {
	"eu": [["#f0c8a8", "#d8a07a"], {"caucasian": 1.0}, ["#2a1a10", "#5a3a20", "#8a6034", "#c89a58", "#1a120c", "#6a3018"]],
	"af": [["#7a4e34", "#3c261a"], {"african": 1.0}, ["#120c08"]],
	"la": [["#d8a078", "#9a6444"], {"caucasian": 0.6, "african": 0.2, "asian": 0.2}, ["#1a100a", "#2c1a10", "#3e2616"]],
	"as": [["#f0cca4", "#d8a878"], {"asian": 1.0}, ["#0e0a0a", "#161010"]],
	"se": [["#d8a878", "#a87048"], {"asian": 0.85, "african": 0.15}, ["#0e0a0a"]],
	"sa": [["#b98458", "#7a5034"], {"caucasian": 0.7, "african": 0.15, "asian": 0.15}, ["#0e0a0a", "#1a100c"]],
	"me": [["#dca880", "#b07c54"], {"caucasian": 0.9, "african": 0.1}, ["#0e0a08", "#1e120c"]],
	"ca": [["#e8bc94", "#c89468"], {"asian": 0.6, "caucasian": 0.4}, ["#0e0a08", "#1e120c"]],
	"pa": [["#a87450", "#744a30"], {"asian": 0.4, "african": 0.4, "caucasian": 0.2}, ["#0e0a08", "#1a100c"]],
	"et": [["#7a5038", "#4a3022"], {"african": 0.75, "caucasian": 0.25}, ["#0e0a08"]],
}
const HAIR_M := ["curto1", "curto2", "curto3", "curto4", "baguncado", "topete", "curto1", "curto2"]
const HAIR_F := ["rabo", "tranca2", "coque2", "rabo", "coque2", "tranca2", "tranca2", "chanel"]


static func country(cod: String) -> Dictionary:
	for c: Dictionary in DB.countries:
		if c["cod"] == cod:
			return c
	return DB.countries[0]


static func col(cod: String, i := 0) -> Color:
	return Color.html(country(cod)["cores"][i])


## Um atleta novo. tipo é a chave de BODIES; forte, a chave do esporte nos "fortes" do país.
static func create(cod: String, sexo: String, tipo: String, rng: RandomNumberGenerator, forte := "") -> Dictionary:
	var c := country(cod)
	var total := 0.0
	for k: String in c["gente"]:
		total += float(c["gente"][k])
	var r := rng.randf() * total
	var g := "eu"
	for k: String in c["gente"]:
		r -= float(c["gente"][k])
		if r <= 0.0:
			g = k
			break
	var nm: Dictionary = DB.names[c["nomes"]]
	var first: Array = nm[sexo]
	var last: Array = nm["s"]
	var nome := str(first[rng.randi() % first.size()])
	var sobre := str(last[rng.randi() % last.size()])
	if sexo == "f":
		for e: Array in [["ov", "ova"], ["ev", "eva"], ["skyi", "ska"], ["sky", "skaya"], ["ski", "ska"], ["cki", "cka"]]:
			if sobre.ends_with(e[0]):
				sobre = sobre.trim_suffix(e[0]) + str(e[1])
				break
	var lk: Array = LOOKS[g]
	var bt: Array = BODIES[tipo][0 if sexo == "m" else 1]
	var tone := Color.html(lk[0][0]).lerp(Color.html(lk[0][1]), rng.randf())
	var hair: String = (HAIR_M if sexo == "m" else HAIR_F)[rng.randi() % (HAIR_M if sexo == "m" else HAIR_F).size()]
	var barba := 0.0
	if sexo == "m":
		if g in ["af", "et"]:
			hair = ["", "", "afro", "curto1", "curto1"][rng.randi() % 5]
		elif rng.randf() < 0.06:
			hair = ""
		if rng.randf() < 0.45 and not (g in ["as", "se"]):
			barba = rng.randf_range(0.35, 1.0)
	elif g in ["af", "et"]:
		hair = ["tranca2", "coque2", "afro", "coque2", "tranca2"][rng.randi() % 5]
	var forca := 0.42 + float(c["nivel"]) * 0.075 + (0.12 if forte != "" and forte in c["fortes"] else 0.0) + rng.randfn(0.0, 0.07)
	var genes := {}
	var hc: Array = lk[2]
	return {
		"nome": nome, "sobrenome": sobre, "pais": cod, "sexo": sexo, "forca": clampf(forca, 0.3, 1.0), "eu": false,
		"num": rng.randi_range(2, 99), "semente": rng.randi(),
		"spec": {
			"sexo": sexo, "idade": rng.randi_range(19, 33), "altura": snappedf(rng.randfn(float(bt[0]), float(bt[1])), 0.01),
			"musculo": clampf(rng.randfn(float(bt[2]), 0.05), 0.1, 1.0), "gordura": clampf(rng.randfn(float(bt[3]), 0.05), 0.05, 1.0),
			"etnia": lk[1], "pele": "#" + tone.to_html(false), "cabelo": hair, "cabelo_cor": hc[rng.randi() % hc.size()], "barba": barba, "genes": genes,
		},
	}


static func full(p: Dictionary) -> String:
	return "%s %s" % [p["nome"], p["sobrenome"]]


## Nome curto de placar: "Souza" (ou "J. Souza" se longo couber).
static func short(p: Dictionary) -> String:
	return "%s. %s" % [str(p["nome"]).left(1), p["sobrenome"]]
