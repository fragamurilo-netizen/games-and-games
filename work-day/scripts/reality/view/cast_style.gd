extends RefCounted


const LABEL := {"passarela": "Passarela", "autoral": "Autoral", "cotidiano": "Cotidiano"}
const HAIR := {
	"liso": [["bob_frances", "escova_longa", "clavicut"], ["slick_back", "corte_italiano", "crop_reto"]],
	"ondulado": [["butterfly", "ondas_praia", "bob_onda"], ["bro_flow", "curto_irregular", "franja_cortina"]],
	"cacheado": [["shag_cacheado", "cachos_longos", "anelado"], ["taper_cacheado", "cachos_degrade", "anelado"]],
	"crespo": [["black_redondo", "box_braids_longa", "puff_duplo"], ["burst_fade", "high_top", "twist"]]}
const BRANDS := {"passarela": ["Auréola", "Linha 12", "Lumea", "Terno Oito"], "autoral": ["Frequência", "Viela 38", "Sela 71"], "cotidiano": ["Brisa Alta", "Fio de Sal", "Vox 5K"]}


static func cast(people: Array, start: int) -> void:
	for sex: String in ["f", "m"]:
		var lineup := []
		for i in range(start, people.size()):
			var p: RefCounted = people[i]
			if p.sexo == sex:
				lineup.insert(posmod(hash([p.nome, p.looks.semente, "foto"]), lineup.size() + 1), p)
		for i in lineup.size():
			var style: String = ["passarela", "autoral", "cotidiano", "", "passarela", "", "cotidiano", "", "autoral", ""][i % 10]
			if style != "": dress(lineup[i].looks, style)


static func dress(v: Dictionary, style: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([v.semente, style, "presenca"])
	var f: Dictionary = v.rosto
	var choices: Array = HAIR.get(v.textura, HAIR.liso)[0 if v.sexo == "f" else 1]
	var fx: Dictionary = v.cabelo_fx
	v.proposta = style
	v.jeito = v.get("jeito", {}).duplicate()
	match style:
		"passarela":
			v.estilo = "fashion"
			var k := rng.randi_range(0, 2)
			var target := {"macas": [0.51, 0.28, 0.63][k], "olhos_incl": [0.24, 0.03, 0.34][k],
				"rosto_comp": [0.14, -0.25, 0.19][k], "nariz_comp": [-0.16, -0.27, 0.04][k],
				"labios": [0.34, 0.48, 0.16][k], "olhos_tam": [0.24, 0.14, 0.07][k],
				"mandibula": ([-0.26, -0.47, 0.04] if v.sexo == "f" else [0.31, 0.12, 0.46])[k],
				"arco_sobrancelha": [0.29, 0.44, 0.12][k], "relevo_maca": [0.46, 0.25, 0.55][k]}
			for key: String in target:
				f[key] = lerpf(f.get(key, 0.0), target[key] + rng.randf_range(-0.09, 0.09), 0.61)
			for key: String in ["assim_boca", "assim_olho", "assim_queixo", "assim_nariz"]:
				if v.formas.has(key): v.formas[key] *= 0.55
			v.formas.boca_cantos = rng.randf_range(0.07, 0.28)
			v.jeito.merge({"postura": rng.randf_range(0.68, 0.86), "passo": rng.randf_range(0.56, 0.76), "contato": 0.79}, true)
			v.cabelo = choices[k]
			fx.brilho = rng.randf_range(0.5, 0.79)
			fx.soltura = rng.randf_range(0.2, 0.53)
			fx.densidade = maxf(0.69, fx.get("densidade", 0.6))
			v.pele_det.olheiras = float(v.pele_det.get("olheiras", 0.18)) * 0.7
			if v.sexo == "f":
				v.make = {"delineado": "fino", "gloss": 0.48, "contorno": 0.21}
				if not "brincos" in v.acessorios: v.acessorios.append("brincos")
			else:
				v.barba = ["rala", "nenhuma", "cheia"][k]
				v.barba_comp = [0.15, 0.0, 0.28][k]
		"autoral":
			v.estilo = "alternativo"
			v.cabelo = choices[rng.randi_range(0, 2)]
			v.mechas_cor = ["#bd4661", "#6dccca", "#a978dd", "#e56f26", "#ecb348"][rng.randi_range(0, 4)]
			fx.tinta = ["pontas", "frente", "contorno"][rng.randi_range(0, 2)]
			fx.lado = -0.64 if rng.randf() < 0.5 else 0.64
			fx.volume = rng.randf_range(0.09, 0.29)
			v.jeito.gesto = rng.randf_range(0.62, 0.91)
			if not "colar" in v.acessorios: v.acessorios.append("colar")
			if v.sexo == "m": v.barba = ["bigode", "cavanhaque", "nenhuma"][rng.randi_range(0, 2)]
		"cotidiano":
			v.estilo = ["basico", "esportivo", "praiano"][rng.randi_range(0, 2)]
			fx.tinta = ""
			v.erase("mechas_cor")
			fx.brilho = rng.randf_range(0.17, 0.41)
			if v.get("make") is Dictionary:
				v.make.gloss = 0.09
				v.make.delineado = ""
