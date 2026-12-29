extends RefCounted
## O plano viaja na cópia da prova que a campanha entrega ao sorteio.
## O banco de dados e o elenco das outras modalidades permanecem intactos.
const CAPACITY := 6
const NAMES := ["Rotina habitual","Fundamentos","Intensivo","Recuperação","Estratégia"]
const HOURS := [0,2,3,1,2]
const NOTES := [
	"A equipe mantém o plano da temporada e libera os técnicos para outras provas.",
	"Treino dos dois fundamentos da especialidade. Carga física leve.",
	"Reforça os fundamentos e a forma. O desgaste pode custar caro em várias fases.",
	"Reduz o efeito de lesões leves e preserva energia para a competição.",
	"Trabalha leitura da prova, concentração e confiança com pouca carga física."
]


static func plan(games: Dictionary, ev: Dictionary) -> Dictionary:
	var row: Dictionary = games.get("comite",{}).get(ev.id,{})
	return {"choice":clampi(int(row.get("choice",0)),0,2),"work":clampi(int(row.get("work",0)),0,NAMES.size()-1)}


static func scheduled(games: Dictionary, ev: Dictionary) -> Dictionary:
	if not games.get("comite",{}).has(ev.id):
		return ev
	var result := ev.duplicate()
	result["plan"] = plan(games,ev)
	result.plan.country = games.pais
	result.plan.edition = int(games.sd)
	return result


static func used(games: Dictionary, events: Array, except_id := "") -> int:
	var total := 0
	for e: Dictionary in events:
		if e.id != except_id:
			total += int(HOURS[plan(games,e).work])
	return total


static func assign(games: Dictionary, events: Array, ev: Dictionary, pick: int, workout: int) -> bool:
	if pick < 0 or pick > 2 or workout < 0 or workout >= NAMES.size() or games.res.has(ev.id):
		return false
	if not events.has(ev) or used(games,events,ev.id)+int(HOURS[workout]) > CAPACITY:
		return false
	if not games.has("comite"):
		games.comite = {}
	if pick == 0 and workout == 0:
		games.comite.erase(ev.id)
	else:
		games.comite[ev.id] = {"choice":pick,"work":workout}
	return true


## Outras opções vêm da seletiva nacional. A edição para o histórico
## continua a mesma e os atletas da seleção recebem o treino uma vez.
static func edition(sd: int, choice: int) -> int:
	return sd if choice == 0 else hash("seletiva|%d|%d" % [sd,choice])


static func train(p: Dictionary, work: int) -> void:
	if work <= 0 or work >= NAMES.size() or not p.has("cond") or p.has("workout"):
		return
	var c: Dictionary = p.cond
	p.workout = work
	match work:
		1,2:
			var pair := Atributos.Specialty.select_pair(p,p.mod,p.atr)
			if not pair.is_empty():
				for k in [pair[1],pair[2]]:
					p.atr[k] = minf(1.0,float(p.atr[k])+(0.055 if work == 1 else 0.096))
			c.fadiga = minf(1.0,c.fadiga+(0.024 if work == 1 else 0.125))
			c.forma = minf(1.0,c.forma+(0.15 if work == 1 else 0.45))
		3:
			c.fadiga = maxf(0.0,c.fadiga-0.24)
			c.lesao *= 0.65
			c.forma = minf(1.0,c.forma+0.08)
		4:
			c.confianca = minf(1.0,c.confianca+0.22)
			for k: String in p.atr:
				if Atributos.grupo(k) in ["A","M"]:
					p.atr[k] = minf(1.0,float(p.atr[k])+0.04)
	Atributos.refaz(p)
