extends RefCounted
## Cadeias de trabalho por empresa. Mantém o campo agency_flow v1 já usado pela Agência.
## Nenhuma etapa dá crédito por confundir pontos de equipe com uma autorização física.
const STEPS := [
	{"id":"entrada","label":"Validar briefing","fraction":0.08,"minutes":4.0,"room":"","roles":["atendimento","conta","cliente","diretor"]},
	{"id":"criacao","label":"Desenvolver a criação","fraction":0.70,"minutes":8.0,"room":"","roles":["design","reda","social","dev","cria","mídia"]},
	{"id":"revisao","label":"Revisar a proposta","fraction":0.90,"minutes":6.0,"room":"M","roles":["diretor","coordena","sênior","cria"]},
	{"id":"entrega","label":"Conferir e entregar","fraction":1.00,"minutes":4.0,"room":"","roles":["atendimento","conta","cliente","diretor"]}
]
const ADVOCACIA := [
	{"id":"protocolo","label":"Conferir entrada no protocolo","fraction":0.09,"minutes":5.0,"room":"R","tag":"trabalhar","owner":"recepcao","roles":["secret","paralegal","estagi","advog","sóci"]},
	{"id":"analise","label":"Analisar o processo e preparar o parecer","fraction":0.80,"minutes":10.0,"room":"","roles":["advog","sóci","paralegal"],"qualified":true},
	{"id":"revisao_juridica","label":"Revisão e liberação jurídica","fraction":1.00,"minutes":8.0,"room":"M","roles":["advog","sóci"],"qualified":true,"handoff":true},
]
const ATENDIMENTO := [
	{"id":"triagem","label":"Triar a demanda e classificar a prioridade","fraction":0.12,"minutes":4.0,"room":"O","desk":true,"roles":["operador","operadora","supervis","backoffice","qualidade"]},
	{"id":"escalacao","label":"Escalar e validar com a supervisão","fraction":0.63,"minutes":7.0,"room":"M","roles":["supervis","sênior","qualidade","backoffice"],"qualified":true,"handoff":true},
	{"id":"resolucao","label":"Resolver e registrar o retorno","fraction":1.00,"minutes":6.0,"room":"O","desk":true,"roles":["operador","operadora","backoffice"],"qualified":true,"handoff":true},
]
const COMPANY_STEPS := {"agencia":STEPS,"advocacia":ADVOCACIA,"atendimento":ATENDIMENTO}
const MAX_BRIEFED := 8
var enabled := false
var _company := ""
var specs: Array = STEPS
var leases: Dictionary = {}
var opened_at: Dictionary = {}
var retry_at: Dictionary = {}
var counters := {"accepted":0,"refused":0,"blocked":0,"released":0,"signed":0,"advanced":0}

func configure(company_id:String, live:bool)->void:
	_company=company_id
	specs=COMPANY_STEPS.get(company_id,[])
	enabled=live and not specs.is_empty()
	reset_shift()

func reset_shift() -> void:
	leases.clear()
	opened_at.clear()
	retry_at.clear()

func init_project(p: Dictionary) -> Dictionary:
	if enabled:
		p["agency_flow"]={"v":1,"signoffs":[],"pending":{}}
	return p

func state(p: Dictionary) -> Dictionary:
	var data: Variant=p.get("agency_flow")
	if not enabled or not data is Dictionary or data.get("v")!=1 or not data.get("signoffs") is Array or not data.get("pending") is Dictionary:
		return {}
	var rows: Array=data["signoffs"]
	if rows.size()>specs.size(): return {}
	for i in rows.size():
		if not rows[i] is Dictionary or rows[i].get("stage")!=specs[i]["id"] or not rows[i].get("actor") is String:
			return {}
		if rows[i].has("delegation") and (not _assignment_valid(rows[i]["delegation"],specs[i]["id"]) or rows[i]["delegation"]["actor"]!=rows[i]["actor"]):return {}
	if not data["pending"].is_empty() and (rows.size()>=specs.size() or data["pending"].get("stage")!=specs[rows.size()]["id"] or not data["pending"].get("actor") is String):
		return {}
	if data.has("delegation") and (rows.size()>=specs.size() or not _assignment_valid(data["delegation"],specs[rows.size()]["id"])):return {}
	return data

func allows_delegation()->bool:
	return enabled and _company in ["agencia","atendimento"]

func _assignment_valid(row:Variant,stage:String)->bool:
	if not allows_delegation() or not row is Dictionary or row.get("stage")!=stage or not row.get("actor") is String or not row.get("briefed") is Array:return false
	if row["actor"].is_empty() or row["actor"].length()>100 or row["briefed"].size()>MAX_BRIEFED:return false
	var d:Variant=row.get("day")
	var points:Variant=row.get("points")
	if not (d is int or d is float) or not is_finite(float(d)) or float(d)!=floor(float(d)) or d<1 or d>100000:return false
	if not (points is int or points is float) or not is_finite(float(points)) or points<0 or points>10000000:return false
	var seen:Dictionary={row["actor"]:true}
	for id:Variant in row["briefed"]:
		if not id is String or id.is_empty() or id.length()>100 or seen.has(id):return false
		seen[id]=true
	return true

func delegation(p:Dictionary)->Dictionary:
	return state(p).get("delegation",{})

func can_delegate(p:Dictionary,e:Employee,now:float)->String:
	var spec:=phase(p)
	if not allows_delegation() or spec.is_empty():return "Esta operação não tem uma etapa disponível para delegar."
	if _company=="atendimento" and bool(spec.get("handoff",false)):
		var signed:Array=state(p)["signoffs"]
		if not signed.is_empty() and signed.back()["actor"]==e.id:
			return "Eu validei a etapa anterior. Outra pessoa precisa assumir a conferência."
	if _company=="atendimento" and e.doing("agency_phase") and e.act.get("agency_project","")!=p["id"]:
		return "Estou validando outra etapa agora."
	if not delegation(p).is_empty():return "Esta etapa já tem uma delegação."
	if leases.has(str(p["id"])) or not state(p)["pending"].is_empty():return "A validação já está em andamento."
	if not _role(e,spec) or not eligible(p,e,spec):return "Essa etapa não é da minha área."
	if not _willing(e) or e.moving or e.v("estresse")>=0.68 or e.v("energia")<0.32 or e.vezes("assumir_etapa",now,60.0)>0:
		return "Não consigo assumir mais trabalho agora."
	return ""

func delegate(p:Dictionary,e:Employee,day:int)->void:
	var spec:=phase(p)
	state(p)["delegation"]={"stage":spec["id"],"actor":e.id,"day":day,"briefed":[],"points":0.0}

func phase(p: Dictionary) -> Dictionary:
	var data:=state(p)
	return {} if data.is_empty() or data["signoffs"].size()>=specs.size() else specs[data["signoffs"].size()]

func cap(p: Dictionary) -> float:
	var spec:=phase(p)
	return float(p["pontos"])*float(spec.get("fraction",1.0))

func floor_points(p: Dictionary) -> float:
	var data:=state(p)
	if data.is_empty() or data["signoffs"].is_empty(): return 0.0
	return float(specs[data["signoffs"].size()-1]["fraction"])*float(p["pontos"])

func ready(p: Dictionary) -> bool:
	var spec:=phase(p)
	return not spec.is_empty() and state(p)["pending"].is_empty() and float(p["feito"])>=cap(p)-minf((cap(p)-floor_points(p))*0.36,14.0)

func progress(p: Dictionary, points:float) -> void:
	if not state(p).is_empty():
		points=clampf(points,-maxf(0.0,float(p["feito"])-floor_points(p)),maxf(0.0,cap(p)-float(p["feito"])))
	p["feito"]=float(p["feito"])+points
	_advance(p)

func finished(p: Dictionary) -> bool:
	var data:=state(p)
	return float(p["feito"])+0.000001>=float(p["pontos"]) and (data.is_empty() or data["signoffs"].size()==specs.size())

func _advance(p:Dictionary) -> void:
	var data:=state(p)
	if not data.is_empty() and not data["pending"].is_empty() and float(p["feito"])+0.000001>=cap(p):
		var signed:Dictionary=data["pending"].duplicate()
		if data.has("delegation"):
			if data["delegation"]["actor"]==signed["actor"]:signed["delegation"]=data["delegation"].duplicate(true)
			data.erase("delegation")
		data["signoffs"].append(signed)
		data["pending"]={}
		forget(str(p["id"]))
		counters["advanced"]+=1

func _role(e:Employee,spec:Dictionary)->bool:
	var name:=e.cargo.to_lower()
	for word:String in spec["roles"]:
		if name.contains(word):return true
	return false

func eligible(p:Dictionary,e:Employee,spec:Dictionary)->bool:
	if bool(spec.get("qualified",false)) and not _role(e,spec):return false
	var past:Array=state(p).get("signoffs",[])
	return not bool(spec.get("handoff",false)) or past.is_empty() or past.back()["actor"]!=e.id

func _willing(e:Employee)->bool:
	return e.present() and not e.ocupado_chefe and not e.talking and not e.sai_cedo and e.v("energia")>=0.24 and e.v("estresse")<0.83 and e.v("fome")<0.75 and e.v("bexiga")<0.74 		and e.t("disciplina")*.30+e.v("motivacao")*.42+e.v("energia")*.38-e.v("estresse")*.20>=0.23

func offer(p:Dictionary,e:Employee,staff:Array,now:float)->bool:
	var id:=str(p["id"])
	if leases.has(id) or not ready(p):return false
	var assignment:=delegation(p)
	if not assignment.is_empty() and assignment["actor"]!=e.id:return false
	var cool:=id+"|"+e.id
	if now<float(retry_at.get(cool,-1.0)):return false
	if not opened_at.has(id):opened_at[id]=now
	var spec:=phase(p)
	if not eligible(p,e,spec):return false
	if not _role(e,spec) and now-float(opened_at[id])<26.0:
		for person:Employee in staff:
			if eligible(p,person,spec) and _role(person,spec) and _willing(person):return false
	if not _willing(e):
		counters["refused"]+=1
		retry_at[cool]=now+24.0
		return false
	return true

func block(p:Dictionary,e:Employee,now:float)->void:
	counters["blocked"]+=1
	retry_at[str(p["id"])+"|"+e.id]=now+9.0

func reserve(p:Dictionary,e:Employee,slot:Dictionary,now:float)->void:
	leases[str(p["id"])]={"actor":e.id,"stage":phase(p)["id"],"slot":int(slot["i"]),"expires":now+58.0}
	counters["accepted"]+=1

func valid(p:Dictionary,e:Employee,reserved:Dictionary,now:float)->bool:
	if p.is_empty() or e.slot.is_empty():return false
	var spec:=phase(p)
	var lease:Dictionary=leases.get(str(p["id"]),{})
	return not spec.is_empty() and lease.get("actor")==e.id and lease.get("stage")==spec["id"] and lease.get("slot")==e.slot["i"] 		and reserved.get(e.slot["i"])==e.id and now<=float(lease.get("expires",-1.0))

func release(e:Employee,now:float)->void:
	var id:=str(e.act.get("agency_project",""))
	if (leases.get(id,{}) as Dictionary).get("actor")==e.id:
		leases.erase(id)
		retry_at[id+"|"+e.id]=now+12.0
		counters["released"]+=1

func sign(p:Dictionary,e:Employee,day:int,now:float)->void:
	var spec:=phase(p)
	if spec.is_empty() or not eligible(p,e,spec) or not state(p)["pending"].is_empty():return
	state(p)["pending"]={"stage":spec["id"],"actor":e.id,"room":e.slot["room"],"day":day,"minute":int(now)}
	leases.erase(str(p["id"]))
	counters["signed"]+=1
	_advance(p)

func forget(id:String)->void:
	leases.erase(id)
	opened_at.erase(id)
	for key:String in retry_at.keys():
		if key.begins_with(id+"|"):retry_at.erase(key)

func pc_row(p:Dictionary,by_id:Dictionary)->Dictionary:
	var spec:=phase(p)
	if spec.is_empty():return {}
	var data:=state(p)
	var current:Dictionary=leases.get(str(p["id"]),data["pending"])
	var actor:Employee=by_id.get(str(current.get("actor","")))
	var note:="Produção desta etapa em andamento"
	if not data["pending"].is_empty():note="Validação concluída; aguardando os pontos da etapa"
	elif not current.is_empty():note="Responsável na rota ou no posto de trabalho"
	elif ready(p):
		note="Aguardando responsável e vaga"
		if bool(spec.get("qualified",false)):
			var has_author:=false
			for person:Employee in by_id.values():
				if not person.gone() and eligible(p,person,spec):
					has_author=true
					break
			if not has_author:note="Sem funcionário habilitado para assumir esta etapa"
	var owner:Employee=by_id.get(str(data.get("delegation",{}).get("actor","")))
	if owner!=null and current.is_empty():note="Delegada; validação ainda não iniciada"
	var receipt:=""
	if _company=="atendimento" and not data["signoffs"].is_empty():
		var last:Dictionary=data["signoffs"].back()
		var previous:Employee=by_id.get(str(last["actor"]))
		var author:String=previous.apelido if previous!=null else "Funcionário do turno"
		receipt="Última validação: %s · %s" % [specs[data["signoffs"].size()-1]["label"],author]
		# Registros antigos podem ser aceitos sem data. Exibir a assinatura existente, sem inventar um dia.
		var signed_day: Variant = last.get("day")
		if (signed_day is int or signed_day is float) and is_finite(float(signed_day)) and float(signed_day) == floorf(float(signed_day)) and float(signed_day) >= 1.0:
			receipt += " · dia %d" % int(signed_day)
	return {"last_handoff":receipt,"label":spec["label"],"stage":data["signoffs"].size()+1,"total":specs.size(),"note":note,
		"assignee":actor.apelido if actor!=null else (owner.apelido if owner!=null else ""),
		"delegated_to":owner.apelido if owner!=null else ""}
