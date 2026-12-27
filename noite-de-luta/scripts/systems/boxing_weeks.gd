extends RefCounted
## Calendário do camp de boxe. Um ensaio calcula a agenda inteira, sem alterar
## o atleta nem sortear o resultado. As semanas de descanso médico vêm antes.
const SESSIONS := {"base":"Base", "tech":"Técnica", "spar":"Sparring", "rest":"Descarga"}
const FINAL := {"timing":"tech", "hard":"spar", "rest":"rest"}
const CUTS := {"gradual":"Gradual", "balanced":"Regular", "late":"Tardio"}
const HEAVY := {"light":"Agilidade", "hold":"Manter", "mass":"Potência"}
const EFFORT := {"base":13, "tech":3, "spar":32, "rest":-28}
const ACTIVITY := {"base":1.0,"tech":0.9,"spar":1.05,"rest":0.45}
const RATES := {"gradual":0.011, "balanced":0.0092, "late":0.006}
const MAX_CUT := {"gradual":0.021, "balanced":0.034, "late":0.039}
const SESSION_INFO := {
	"base":"Desenvolve o foco da base e mantém um ritmo regular de treino.",
	"tech":"Treina o golpe escolhido e alivia a carga de uma semana intensa.",
	"spar":"Melhora a defesa e a velocidade. Sem descanso, o acúmulo de esforço reduz o rendimento.",
	"rest":"Dissipa o desgaste. Não há ganho técnico nesta semana."}
const WEIGHT_INFO := {
	"gradual":"Mais atenção ao peso ao longo do camp. Preserva o gás na balança e reduz um pouco o ganho técnico.",
	"balanced":"Divide o ajuste entre o camp e a balança. Se faltar tempo, prolongue o camp.",
	"late":"Dá prioridade ao treino. Um corte maior custa gás e pode deixar o atleta acima do limite.",
	"light":"Menos massa no ringue. A movimentação melhora, mas o golpe perde potência.",
	"hold":"Preserva o porte natural, sem corte ou limite superior.",
	"mass":"A força aumenta, mas o boxeador chega mais lento e leva mais carga para a próxima luta."}


static func valid(prep: Dictionary, weeks: int = 0) -> bool:
	if not prep.has("cut"):
		return not prep.has("schedule")
	if not CUTS.has(prep.cut) and not HEAVY.has(prep.cut):
		return false
	if not prep.has("schedule"):
		return true
	if not prep.schedule is Array or prep.schedule.size() not in [5,8,12]:
		return false
	if weeks and prep.schedule.size() != weeks:
		return false
	for key in prep.schedule:
		if not SESSIONS.has(key):
			return false
	return prep.schedule.back() == FINAL.get(prep.get("finish"))


## A equipe deixa um ensaio de combate entre os blocos. Em um camp
## longo cabe outro, seguido de uma semana leve antes da reta final.
static func suggested(weeks: int, finish: String) -> Array:
	var plan := []
	for i in weeks:
		plan.append("base" if i < floori(weeks * 0.5) else "tech")
	plan[floori(weeks * 0.5)] = "spar"
	if weeks == 12:
		plan[8] = "spar"
		plan[9] = "rest"
	plan[weeks-1] = FINAL[finish]
	return plan


## Valores em kg com precisão da ficha. A última semana termina na véspera
## da pesagem. O peso que vai para o modelo do ringue já inclui a recuperação.
static func project(start: float, limit: float, weeks: int, p: Dictionary, fatigue: int) -> Dictionary:
	var heavy := limit == 0.0
	if weeks not in [5,8,12] or not valid(p,weeks) or not p.has("cut") or not FINAL.has(p.get("finish")):
		return {}
	if not is_finite(start) or start <= 0.0 or not is_finite(limit) or limit < 0.0 or heavy != HEAVY.has(p.cut):
		return {}
	var keys: Array = p.schedule if p.has("schedule") else suggested(weeks,p.finish)
	var kg := start
	var load_value := float(fatigue) * 7.0
	var peak := 0
	var sessions := []
	var work := {"base":0.0,"tech":0.0,"spar":0.0}
	var target := start
	if heavy:
		var shift := float({"light":-0.012, "hold":0.0, "mass":0.014}[p.cut])
		target = maxf(90.73,start * (1.0 + shift * weeks / 8.0))
	for i in weeks:
		var key: String = keys[i]
		var effort := float(EFFORT[key])
		if key != "rest":
			# Uma sessão depois de duas semanas pesadas rende menos, ainda
			# que a equipe consiga dissipar a carga na última semana.
			var efficiency := clampf(1.0 - (load_value - 47.0) * 0.012,0.4,1.0)
			work[key] = float(work[key]) + efficiency
		load_value = clampf(load_value * 0.74 + effort,0.0,100.0)
		peak = maxi(peak,roundi(load_value))
		if heavy:
			kg = lerpf(start,target,float(i+1) / weeks)
		else:
			kg = maxf(minf(limit,start),kg - limit * float(RATES[p.cut]) * float(ACTIVITY[key]))
		sessions.append({"key":key,"load":roundi(load_value),"kg":snappedf(kg,0.01)})
	var prior := float(sessions.back().kg)
	var scale := prior
	var night := prior
	var cut_cost := 0
	var excess := 0.0
	if not heavy:
		var cap := float(MAX_CUT[p.cut])
		scale = snappedf(maxf(minf(prior,limit), prior - cap * limit),0.01)
		excess = snappedf(maxf(0.0,scale-limit),0.01)
		var drop := maxf(0.0,prior-scale)
		cut_cost = roundi(maxf(0.0,drop / limit - 0.012) * 205.0)
		night = snappedf(minf(start,scale + drop * 0.84 + (start-prior) * 0.2),0.01)
	var strain := maxi(0,roundi((load_value-42.0) / 8.0))
	var carry := int(peak >= 75) + int(strain >= 2) + int(cut_cost >= 4) + int(p.cut == "mass")
	var risk := maxi(strain,cut_cost)
	var weigh := {"start":start, "limit":limit, "scale":scale, "excess":excess,
		"cut":snappedf(maxf(0.0,prior-scale),0.01), "night":night, "penalty":cut_cost}
	var training := {"sessions":sessions, "initial":fatigue, "peak":peak,
		"strain":strain, "carry":carry, "risk":risk}
	return {"training":training, "weigh":weigh, "work":work}


## Só o trabalho feito conta para a evolução. Os atributos abaixo são os
## mesmos do contrato simples, ponderados pelo volume efetivamente treinado.
static func weights(work: Dictionary, weeks: int, base: Array, drill: Array) -> Dictionary:
	var values := {}
	for key: String in base:
		values[key] = work.base * 1.32 / weeks
	for key: String in drill:
		values[key] = float(values.get(key,0)) + work.tech * 1.05 / weeks
	for key in ["defesa","velocidade"]:
		values[key] = float(values.get(key,0)) + work.spar * 1.28 / weeks
	return values


static func valid_record(row: Dictionary, limit: float) -> bool:
	if not row.get("prep",{}).has("cut"):
		return not row.has("training") and not row.has("weigh")
	if not row.get("training") is Dictionary or not row.get("weigh") is Dictionary:
		return false
	var debt: Variant = row.training.get("initial")
	if not debt is int or debt < 0 or debt > 7 or not row.get("weeks") is int:
		return false
	var start: Variant = row.red.get("nat_kg")
	if not start is float and not start is int:
		return false
	var expected := project(start,limit,row.weeks,row.prep,debt)
	return not expected.is_empty() and expected.weigh.excess == 0.0 \
		and row.training == expected.training and row.weigh == expected.weigh \
		and row.red.look.get("body_kg") == expected.weigh.night
