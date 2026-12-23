class_name Desafios
extends RefCounted
## Três desafios por pico. Cada onda terminada passa por aqui; quem cumpre ganha dinheiro uma vez.

## tipo: nota, tubo (s), aereos, manobras, total (duas melhores), vel (km/h), grande (m), seq (sem cair), nome (manobra)
const LISTA := {
	"saquarema": [["Aqueça a torcida", "Tire 5,0 ou mais em uma onda", "nota", 5.0, 400], ["Repertório", "Faça 4 manobras diferentes na mesma onda", "variedade", 4, 700], ["Voa, brasileiro", "Complete um aéreo", "aereos", 1, 1200]],
	"pipeline": [["Primeiro tubo", "Fique 1,0 s dentro do tubo", "tubo", 1.0, 500], ["Banzai", "Fique 2,5 s dentro do tubo", "tubo", 2.5, 1200], ["Mestre de Pipe", "Tire 9,0 ou mais em uma onda", "nota", 9.0, 2500]],
	"snapper": [["Superbank", "Surfe 150 m na mesma onda", "dist", 150, 500], ["Linha limpa", "Faça 6 manobras na mesma onda", "manobras", 6, 900], ["Combo", "Some 15 pontos nas duas melhores", "total", 15.0, 2000]],
	"teahupoo": [["Sobreviveu", "Complete uma onda de 3 m ou mais", "grande", 3.0, 700], ["Fim da estrada", "Fique 3,0 s dentro do tubo", "tubo", 3.0, 1800], ["Perfeição", "Tire 9,5 ou mais em uma onda", "nota", 9.5, 3500]],
	"jbay": [["Supertubes", "Surfe 200 m na mesma onda", "dist", 200, 700], ["Acelera", "Passe de 45 km/h", "vel", 45, 900], ["Sem cair", "Complete 3 ondas seguidas sem cair", "seq", 3, 1500]],
	"noronha": [["Moldura", "Fique 1,5 s dentro do tubo", "tubo", 1.5, 700], ["Rabeta solta", "Acerte uma rabeta solta", "nome:rabeta solta", 1, 900], ["Rei da Cacimba", "Some 16 pontos nas duas melhores", "total", 16.0, 2500]],
	"uluwatu": [["Saiu da caverna", "Tire 6,0 ou mais em uma onda", "nota", 6.0, 500], ["Racetrack", "Passe de 48 km/h", "vel", 48, 1200], ["Batida seca", "Acerte 2 batidas no lábio na mesma onda", "nome:batida no lábio", 2, 1500]],
	"cloudbreak": [["Mar aberto", "Complete uma onda de 3 m ou mais", "grande", 3.0, 700], ["Shish kebabs", "Fique 2,5 s dentro do tubo", "tubo", 2.5, 1600], ["Dois noves", "Some 18 pontos nas duas melhores", "total", 18.0, 4000]],
	"bells": [["Parede longa", "Faça 5 manobras na mesma onda", "manobras", 5, 600], ["Cutback de verdade", "Acerte 2 cutbacks na mesma onda", "nome:cutback", 2, 900], ["Toca o sino", "Tire 8,5 ou mais em uma onda", "nota", 8.5, 2000]],
	"trestles": [["Skatepark", "Faça 5 manobras na mesma onda", "manobras", 5, 500], ["Decolagem", "Complete 2 aéreos", "aereos", 2, 1200], ["Repertório completo", "Faça 5 manobras diferentes na mesma onda", "variedade", 5, 1500]],
	"puntaroca": [["Ponta a ponta", "Surfe 160 m na mesma onda", "dist", 160, 600], ["Água quente", "Some 14 pontos nas duas melhores", "total", 14.0, 1100], ["Sem escorregar", "Complete 4 ondas seguidas sem cair", "seq", 4, 1700]],
	"margaret": [["Peso do Índico", "Complete uma onda de 3 m ou mais", "grande", 3.0, 700], ["Mão pesada", "Acerte 2 batidas no lábio na mesma onda", "nome:batida no lábio", 2, 1200], ["Main Break", "Tire 8,5 ou mais em uma onda", "nota", 8.5, 2200]],
	"supertubos": [["Entrou", "Fique 1,2 s dentro do tubo", "tubo", 1.2, 700], ["Beira da areia", "Fique 2,2 s dentro do tubo", "tubo", 2.2, 1500], ["Nota dez", "Tire 9,0 ou mais em uma onda", "nota", 9.0, 2800]],
	"nazare": [["Desceu", "Complete uma onda de 10 m ou mais", "grande", 10.0, 1500], ["Velocidade máxima", "Passe de 65 km/h", "vel", 65, 2000], ["Gigante", "Complete uma onda de 16 m ou mais", "grande", 16.0, 5000]],
}


static func chave(pico: String, i: int) -> String:
	return "%s_%d" % [pico, i]


static func feitos(pico: String) -> int:
	var n := 0
	for i in 3:
		if Perfil.d["desafios"].has(chave(pico, i)):
			n += 1
	return n


## r: resultado da onda (Juiz.nota_final + queda, altura). Devolve os que acabaram de ser cumpridos.
static func conferir(pico: String, r: Dictionary, total: float, seq: int) -> Array:
	var ganhos := []
	var l: Array = LISTA.get(pico, [])
	for i in l.size():
		if Perfil.d["desafios"].has(chave(pico, i)):
			continue
		var q: Array = l[i]
		var v := 0.0
		var ok: bool = not r.get("queda", false)
		var t := str(q[2])
		match t:
			"nota": v = float(r["nota"])
			"total": v = total; ok = true
			"seq": v = seq
			"dist": v = float(r["dist"])
			"vel": v = float(r["vel"])
			"grande": v = float(r.get("altura", 0.0))
			"manobras": v = (r["manobras"] as Array).size()
			"variedade":
				var n := {}
				for m: Dictionary in r["manobras"]:
					n[m["nome"]] = true
				v = n.size()
			"tubo", "aereos":
				for m: Dictionary in r["manobras"]:
					if t == "tubo" and str(m["nome"]).begins_with("tubo"):
						v = maxf(v, float(m.get("tempo", 0.0)))
					elif t == "aereos" and str(m["nome"]).begins_with("aéreo"):
						v += 1.0
			_:
				for m: Dictionary in r["manobras"]:
					if m["nome"] == t.get_slice(":", 1):
						v += 1.0
		if ok and v >= float(q[3]):
			Perfil.d["desafios"][chave(pico, i)] = true
			Perfil.ganhar(int(q[4]))
			ganhos.append(q)
	return ganhos
