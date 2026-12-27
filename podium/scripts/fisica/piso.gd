class_name Piso
extends RefCounted
## O que cada piso faz com quem bate, rola, corre ou escorrega nele. Um lugar só, para a mesma grama valer em todo esporte.
## e = quanto do quique sobra em relação ao piso duro; mu = atrito com a bola; rola = freio da bola rolando (m/s²);
## visc = freio que cresce com a velocidade (1/s); pega = tração do calçado; passo = custo da passada (1 = pista);
## cede = quanto o chão gira o quique da bola pesada (marca de pique); molhado = [mu, pega, rola] com o piso encharcado.

const P := {
	"madeira":   {"e": 1.00, "mu": 0.45, "rola": 0.22, "visc": 0.05, "pega": 1.10, "passo": 1.02, "cede": 0.0, "molhado": [0.55, 0.35, 0.9]},
	"dura":      {"e": 0.97, "mu": 0.62, "rola": 0.35, "visc": 0.06, "pega": 1.00, "passo": 1.00, "cede": 0.0, "molhado": [0.60, 0.55, 0.9]},
	"saibro":    {"e": 1.08, "mu": 0.85, "rola": 0.90, "visc": 0.15, "pega": 0.62, "passo": 1.06, "cede": 0.05, "molhado": [1.05, 0.85, 1.5]},
	"grama_tenis": {"e": 0.86, "mu": 0.48, "rola": 0.80, "visc": 0.15, "pega": 0.72, "passo": 1.05, "cede": 0.05, "molhado": [0.75, 0.55, 0.8]},
	"mesa":      {"e": 1.00, "mu": 0.24, "rola": 0.10, "visc": 0.02, "pega": 1.00, "passo": 1.00, "cede": 0.0, "molhado": [0.5, 0.5, 1.0]},
	"grama":     {"e": 0.80, "mu": 0.55, "rola": 0.75, "visc": 0.10, "pega": 0.92, "passo": 1.08, "cede": 0.3, "molhado": [0.62, 0.72, 0.70]},
	"sintetico": {"e": 0.88, "mu": 0.55, "rola": 0.60, "visc": 0.08, "pega": 0.95, "passo": 1.05, "cede": 0.05, "molhado": [0.62, 0.85, 0.75]},
	"areia":     {"e": 0.18, "mu": 0.90, "rola": 6.50, "visc": 1.20, "pega": 0.55, "passo": 1.60, "cede": 0.8, "molhado": [1.0, 1.35, 0.55]},
	"tartan":    {"e": 0.92, "mu": 0.75, "rola": 0.45, "visc": 0.06, "pega": 1.15, "passo": 1.00, "cede": 0.0, "molhado": [0.7, 0.85, 0.9]},
	"asfalto":   {"e": 0.96, "mu": 0.65, "rola": 0.40, "visc": 0.05, "pega": 0.95, "passo": 1.02, "cede": 0.0, "molhado": [0.6, 0.65, 0.9]},
	"terra":     {"e": 0.70, "mu": 0.70, "rola": 1.10, "visc": 0.20, "pega": 0.80, "passo": 1.12, "cede": 0.2, "molhado": [0.7, 0.55, 1.8]},
	"tatame":    {"e": 0.55, "mu": 0.70, "rola": 0.60, "visc": 0.10, "pega": 0.95, "passo": 1.10, "cede": 0.0, "molhado": [0.6, 0.6, 1.0]},
	# golfe: medidas de Penner (quique) e do stimpmeter (rolagem)
	"green":     {"e": 1.00, "mu": 0.40, "rola": 0.55, "visc": 0.0, "pega": 0.9, "passo": 1.05, "cede": 1.0, "molhado": [0.8, 0.8, 1.25]},
	"fairway":   {"e": 1.00, "mu": 0.42, "rola": 1.10, "visc": 0.12, "pega": 0.9, "passo": 1.06, "cede": 0.8, "molhado": [0.8, 0.8, 1.35]},
	"rough":     {"e": 0.55, "mu": 0.60, "rola": 4.50, "visc": 0.60, "pega": 0.85, "passo": 1.15, "cede": 0.7, "molhado": [0.9, 0.8, 1.3]},
}


static func de(nome: String, agua := 0.0) -> Dictionary:
	var a: Dictionary = P[nome] if P.has(nome) else P["dura"]
	if agua <= 0.0:
		return a
	var m: Array = a["molhado"]
	var o := a.duplicate()
	o["mu"] = float(a["mu"]) * lerpf(1.0, float(m[0]), agua)
	o["pega"] = float(a["pega"]) * lerpf(1.0, float(m[1]), agua)
	o["rola"] = float(a["rola"]) * lerpf(1.0, float(m[2]), agua)
	return o


## Tração do calçado (1 = quadra seca).
static func pega(nome: String, agua := 0.0) -> float:
	return float(de(nome, agua)["pega"])
