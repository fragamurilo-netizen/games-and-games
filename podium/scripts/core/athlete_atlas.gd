extends RefCounted
## Índice da edição de referência. Não cria um segundo sorteio de atletas.
const TEAMS := {
	"baseball":[9,"forca"], "cricket":[11,"equipe"], "race_track":[4,"veloz"],
	"routine":[8,"ginasta"], "air":[2,"ginasta"], "volley":[2,"alto"]
}


static func roster(ev: Dictionary, cod: String) -> Array:
	var p := Roster.person(ev, cod, Escalacao.MUNDO)
	if Escalacao.chave(ev) != "":
		return Escalacao.elenco(ev, p)
	if ev.get("time", false):
		match ev.script:
			"rugby": return Escalacao.base(p, 7, 3, "forca")
			"flag": return Escalacao.base(p, 5, 0, "equipe")
		if TEAMS.has(ev.script):
			var t: Array = TEAMS[ev.script]
			return [p] + Roster.mates(p, int(t[0]) - 1, t[1])
	var team := [p]
	if ev.has("chave") and DB.tradicao(ev, cod) > 0.55:
		for k in range(1, Regulamento.cota(ev)):
			team.append(Roster.person(ev, cod, Escalacao.MUNDO, k))
	return team


static func role(ev: Dictionary, i: int) -> String:
	if Escalacao.chave(ev) != "":
		return Escalacao.vaga(ev, "", i)
	if ev.get("time", false):
		return "Equipe"
	return "Individual"


static func records(ev: Dictionary, cod: String) -> Dictionary:
	return {"mundial":Recordes.mundial(ev), "jogos":Recordes.dos_jogos(ev), "nacional":Recordes.nacional(ev, cod)}


static func entry(ev: Dictionary, p: Dictionary, i: int) -> Dictionary:
	var prof := Person.profile(p, ev)
	var f: Dictionary = prof.carreira
	var attrs := {}
	for a: Array in Atributos.lista(p):
		attrs[a[0]] = roundi(float(a[3]) * 100.0)
	return {
		"id":"%s:%s:%d" % [p.pais,ev.id,i], "pais":p.pais, "delegacao":prof.pais,
		"prova_id":ev.id, "esporte":ev.esporte, "prova":ev.prova, "sexo":p.sexo,
		"nome":prof.nome, "idade":prof.idade, "altura":prof.altura, "peso":prof.peso,
		"mao":p.mao, "pe":p.get("pe",p.mao), "funcao":role(ev,i), "estilo":Atributos.estilo_nome(p),
		"especialidade":Atributos.Specialty.describe(p), "destaque":Atributos.Specialty.best_result(f),
		"cidade":prof.cidade, "clube":f.clube, "tecnica":prof.tecnica, "bio":prof.bio,
		"forca":roundi(float(p.forca)*100.0), "atributos":attrs, "eventos":f.linha,
		"marca":f.get("marca",""), "marca_ano":f.get("marca_ano",0), "recordes":records(ev,p.pais),
		"unidade":ev.get("un",""), "menor":bool(ev.get("menor",false))
	}
