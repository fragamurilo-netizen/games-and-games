class_name Bilheteria
extends RefCounted
## Estreia e carreira nas salas, semana a semana e por região. Valores em milhões de dólares.


static func temporada(semana_do_ano: int) -> Dictionary:
	for t in Banco.mercado.temporadas:
		if semana_do_ano >= int(t.de) and semana_do_ano <= int(t.ate):
			return t
	return Banco.mercado.temporadas[0]


## Quanto do público sabe que o filme existe, de 0 a 1.
static func conhecimento(m, f: Dictionary) -> float:
	var efetivo := 0.0
	for canal in f.marketing:
		var c: Dictionary = Banco.mercado.marketing[canal]
		var rende: float = 1.25 if f.genero in c.bom else 0.8
		if canal == "imprensa":
			rende *= 0.6 + estrela(m, f) * 0.7
		efetivo += f.marketing[canal] * rende
	efetivo *= 1.0 + 0.08 * (m.nivel_de(f.estudio, "marketing") - 1)
	# Estreia pequena fala com um público definido: cada dólar rende mais, com teto menor.
	efetivo *= float(Banco.mercado.estreias[f.estreia].foco)
	return clampf(0.05 + 0.95 * (1.0 - exp(-pow(efetivo, 0.8) / 11.0)) + f.hype / 220.0, 0.02, 1.0)


## Força do elenco para levar gente ao cinema, de 0 a 1.
static func estrela(m, f: Dictionary, regiao := "") -> float:
	var s := 0.0
	var peso := 0.0
	for p in f.papeis:
		if p.ator == "":
			continue
		var fama: float = m.vivos[p.ator].fama
		if regiao != "":
			fama = minf(100.0, fama * (1.14 if Banco.regiao_do_pais.get(m.pessoa(p.ator).pais, "") == regiao else 0.97))
		s += pow(fama / 100.0, 2.4) * p.peso
		peso += p.peso
	var e: float = s / maxf(0.01, peso)
	if f.diretor != "":
		e = e * 0.85 + pow(m.vivos[f.diretor].fama / 100.0, 2.4) * 0.15
	return clampf(e, 0.0, 1.0)


static func concorrencia(m, f: Dictionary) -> float:
	var pressao := 0.0
	for o in m.cartaz():
		if o.id == f.id or o.cartaz_semana > 2:
			continue
		var forca: float = clampf(o.potencial / 260.0, 0.0, 1.0)
		pressao += forca * (0.34 if o.genero == f.genero else 0.17)
	return 1.0 / (1.0 + pressao)


## Público possível no mundo se todos soubessem do filme.
static func potencial(m, f: Dictionary) -> float:
	var g: Dictionary = Banco.generos[f.genero]
	var alcance: float = g.alcance
	if f.genero2 != "":
		alcance = alcance * 0.85 + Banco.generos[f.genero2].alcance * 0.15
	var escala: float = clampf(pow(f.orcamento / float(g.orc), 0.32), 0.38, 1.4)
	var apelo: float = 0.12 + pow((f.comercial * 0.4 + f.publico * 0.6) / 100.0, 1.4) * 1.3
	var astro := 0.6 + estrela(m, f) * 0.75
	var franquia := 1.0
	if f.franquia != "" and m.franquias.has(f.franquia):
		var fr: Dictionary = m.franquias[f.franquia]
		franquia = 1.0 + clampf((fr.forca - 45.0) / 90.0, -0.15, 0.6) if int(f.parte) > 1 else 1.0
	return alcance * escala * apelo * astro * franquia * m.demanda[f.genero] * f.acaso


static func estrear(m, f: Dictionary) -> void:
	var e: Dictionary = Banco.mercado.estreias[f.estreia]
	f.potencial = potencial(m, f)
	var con := conhecimento(m, f)
	var sem: int = m.semana % 52
	var t: float = temporada(sem).mult
	if f.genero == "terror" and sem >= 39 and sem <= 43:
		t *= 1.3
	if f.genero in ["fantasia", "aventura", "musical"] and sem >= 46:
		t *= 1.08
	var abertura: float = f.potencial * con * float(e.teto) * t * concorrencia(m, f)
	f.cartaz_semana = 0
	f.salas = int(e.salas)
	f.bilheteria = 0.0
	f.receita_salas = 0.0
	f.por_regiao = {}
	f.semanas_bil = []
	f.abertura_forca = abertura
	f.con = con
	f.fase = "cartaz"


## Uma semana em cartaz. Devolve a renda bruta; o Mundo credita a parte do estúdio.
static func semana(m, f: Dictionary) -> float:
	var g: Dictionary = Banco.generos[f.genero]
	var e: Dictionary = Banco.mercado.estreias[f.estreia]
	var boca: float = (f.publico * 0.7 + f.critica * 0.3 - 58.0) / 100.0
	var retem: float = clampf(float(g.pernas) + boca * 0.75 + float(e.pernas), 0.2, 0.86)
	var forca: float = f.abertura_forca * pow(retem, f.cartaz_semana) * (1.0 - 0.012 * f.cartaz_semana)
	var total := 0.0
	var parte := 0.0
	for r in Banco.mercado.regioes:
		var reg: Dictionary = Banco.mercado.regioes[r]
		var local: float = estrela(m, f, r) / maxf(0.05, estrela(m, f))
		var renda: float = forca * float(reg.fatia) * clampf(0.55 + 0.45 * local, 0.7, 1.45) * m.rng.randf_range(0.95, 1.05)
		f.por_regiao[r] = f.por_regiao.get(r, 0.0) + renda
		total += renda
		parte += renda * float(reg.parte)
	f.bilheteria += total
	f.receita_salas += parte
	f.semanas_bil.append(total)
	f.cartaz_semana += 1
	f.salas = int(e.salas * pow(minf(1.0, retem + 0.22), f.cartaz_semana))
	if f.cartaz_semana >= 4 and (total < maxf(0.05, f.semanas_bil[0] * 0.03) or f.cartaz_semana >= 18):
		f.saiu = true
	f.parte_semana = parte
	return total
