extends RefCounted
## Marco atômico compartilhado por expediente e casa; editor/PC/social mantêm seus próprios arquivos.
const VERSION := 5 # RH only: do not let an earlier reader discard an established roster
const THIRD_HOUSE_PLUS := 4
const THIRD_HOUSE_VERSION := 3
const SECOND_HOUSE_VERSION := 2
const LEGACY_VERSION := 1
const LIMIT := 524288
const Flow = preload("res://scripts/sim/office_agency_flow.gd")
const HomeState = preload("res://scripts/home/home_reconstruction.gd")
const TERMINAL := ["demitido","demissionario"]
var enabled:=false
var _company:=""
var _profile:=""
var _path:=""
var _anchors: Dictionary = {}
var _flow_check:=Flow.new()
var _home_check: RefCounted
var campaign_id := ""
var home_snapshot: Dictionary = {}
const COMMUTE_STAGES := ["office", "lobby", "street", "parking"]
var commute_stage := ""
var load_issue := false
var _known_disk_sha := ""

func open(company_id:String,profile_id:String,persist:bool) -> Dictionary:
	_company=company_id
	_profile=profile_id
	enabled=persist and Flow.COMPANY_STEPS.has(_company) and _profile in ["m","f"]
	_flow_check.configure(_company,enabled)
	home_snapshot.clear()
	commute_stage = ""
	load_issue = false
	campaign_id = ""
	_known_disk_sha = ""
	if not enabled:return {}
	_path="user://work_day_agency_boundary_v1_%s_%s.json" % [_company,_profile]
	_known_disk_sha = _disk_sha()
	var raw := _read_document(_path)
	if _finite(raw.get("v")) and float(raw.v) > VERSION:
		load_issue = true
		return {}
	var main := raw if _valid(raw) else {}
	var payload := main if not main.is_empty() else _read(_path+".bak")
	if payload.is_empty() and (FileAccess.file_exists(_path) or FileAccess.file_exists(_path + ".bak")):
		load_issue = true
		return {}
	# A campanha mais antiga não tinha ID; ele entra junto com o primeiro marco novo.
	campaign_id = str(payload.get("campaign", ""))
	if campaign_id.is_empty():
		campaign_id = Crypto.new().generate_random_bytes(16).hex_encode()
	var home: Variant = payload.get("home")
	if home is Dictionary:
		home_snapshot = home.duplicate(true)
	commute_stage = str(payload.get("commute", ""))
	return payload

func _read(file:String)->Dictionary:
	var raw := _read_document(file)
	return raw if _valid(raw) else {}

func _read_document(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):return {}
	var handle:=FileAccess.open(file,FileAccess.READ)
	if handle==null or handle.get_length()>LIMIT:return {}
	var json:=JSON.new()
	if json.parse(handle.get_as_text())!=OK: return {}
	return json.data if json.data is Dictionary else {}

func _valid(raw:Variant)->bool:
	if not raw is Dictionary or (raw.get("v") != LEGACY_VERSION and raw.get("v") != SECOND_HOUSE_VERSION and raw.get("v") != THIRD_HOUSE_VERSION and raw.get("v") != THIRD_HOUSE_PLUS and raw.get("v") != VERSION) or raw.get("company")!=_company or raw.get("profile")!=_profile:
		return false
	if not raw.get("phase") in ["morning","closed"] or not raw.get("projects") is Array or (raw["projects"] as Array).size()>128:
		return false
	if _number(raw.get("day"),1,100000)<1 or not _finite(raw.get("cash")) or not _finite(raw.get("minute")) or not _finite(raw.get("hour")):
		return false
	if not raw.get("people") is Dictionary or not raw.get("report") is Dictionary:
		return false
	if raw["phase"]=="closed":
		var report:Dictionary=raw["report"]
		for key:String in ["dia","receita","salarios","custos","dinheiro","humor","satisfacao"]:
			if not _finite(report.get(key)):return false
		for key:String in ["entregues","atrasados","saidas","fatos"]:
			if not report.get(key) is Array:return false
	var used:Dictionary={}
	for p:Variant in raw["projects"]:
		if not p is Dictionary or not p.get("id") is String or str(p["id"]).is_empty() or used.has(p["id"]) or not p.get("nome") is String or not p.get("cliente") is String:
			return false
		if not str(p["id"]).begins_with(_company+"_"):return false
		if p.has("agency_flow") and _flow_check.state(p).is_empty():return false
		if not _finite(p.get("pontos")) or float(p["pontos"])<=0.0 or not _finite(p.get("feito")) or not _finite(p.get("valor")) or not _finite(p.get("prazo_dia")):
			return false
		used[p["id"]]=true
	if raw.has("hr") and (int(raw.v) < VERSION or not WorkplaceHr.valid_state(raw.hr, _company)):
		return false
	if raw.has("commute"):
		if raw.phase != "closed" or not raw.commute is String or raw.commute not in COMMUTE_STAGES:
			return false
		if raw.has("home") and (not raw.home is Dictionary or raw.home.get("phase") != "office"):
			return false
	if raw.has("campaign") and not _campaign_ok(raw.campaign):
		return false
	if raw.has("home"):
		if not _home_matches(raw.home, str(raw.get("campaign", "")), str(raw.phase), int(raw.day)):
			return false
		# Every new property requires an envelope known to support its blueprint.
		if int(raw.v) < _home_envelope(raw.home):
			return false
	return true

func _campaign_ok(value: Variant) -> bool:
	return value is String and value.length() == 32 and value.is_valid_hex_number(false) and value == value.to_lower()

func _home_envelope(domestic: Dictionary) -> int:
	return LEGACY_VERSION + int(domestic.get("tier", 0))

func _disk_sha() -> String:
	return FileAccess.get_sha256(_path) if FileAccess.file_exists(_path) else ""

func _home_matches(row: Variant, campaign: String, phase: String, office_day: int) -> bool:
	if not row is Dictionary or not _campaign_ok(campaign):
		return false
	if _home_check == null:
		_home_check = HomeState.new()
	if not _home_check.valid_embedded(row, _company, _profile, campaign):
		return false
	var domestic_day := int(row.day)
	if phase == "closed":
		if row.phase == "office":
			return domestic_day == office_day - 1
		return row.phase in ["evening", "morning_ready"] and domestic_day == office_day
	return phase == "morning" and row.phase == "office" and domestic_day == office_day - 1

func store_home(sim: Variant, proposal: Dictionary) -> bool:
	if not enabled or proposal.is_empty() or load_issue:
		return false
	if str(sim.company.get("id", "")) != _company or str(sim.boss.get("sexo", "")) != _profile:
		return false
	var phase := "closed" if sim.day_over else "morning"
	if not _home_matches(proposal, campaign_id, phase, int(sim.day)):
		return false
	return _write(sim, phase, proposal)

static func _finite(value:Variant)->bool:
	return (value is int or value is float) and is_finite(float(value))

static func _number(value:Variant,lo:float,hi:float,fallback:=0.0)->float:
	if not _finite(value) or float(value)<lo or float(value)>hi:return fallback
	return float(value)

static func _seed(value:Variant,fallback:int)->int:
	return int(value) if value is String and value.is_valid_int() else fallback

func initial_rng(payload:Dictionary,fallback:int)->int:
	return _seed(payload.get("seed"),fallback)

func profile_edited(e:Employee)->void:
	_anchors[e.id]={"salary":e.salario,"role":e.cargo}

func _restore_people(staff:Array,people:Dictionary,entry:Vector3)->void:
	for e:Employee in staff:
		e.pos=entry
		var p:Variant=people.get(e.id)
		if not p is Dictionary:continue
		if str(p.get("status","")) in TERMINAL:e.status=str(p["status"])
		var salary:Variant=p.get("salary")
		if salary is Dictionary and _finite(salary.get("base")) and is_equal_approx(float(salary["base"]),e.salario):
			e.salario=_number(salary.get("value"),0.0,10000000.0,e.salario)
		var role:Variant=p.get("role")
		if role is Dictionary and role.get("base")==e.cargo and role.get("value") is String and str(role["value"]).length()<=128:
			e.cargo=role["value"]
		e.chegada_h=_number(p.get("arrive"),0.0,23.9,e.chegada_h)
		e.saida_h=_number(p.get("leave"),0.0,23.9,e.saida_h)
		var needs:Variant=p.get("needs",{})
		if needs is Dictionary:
			for key:String in e.estado:
				e.estado[key]=_number(needs.get(key),0.0,100.0,float(e.estado[key]))

func before_first_turn(sim:Variant,raw:Dictionary)->bool:
	for e:Employee in sim.staff:profile_edited(e)
	if raw.is_empty():return false
	_restore_people(sim.staff,raw["people"],sim.layout.entrance)
	sim.day=int(raw["day"])
	sim.abs_min=float(raw["minute"])
	sim.hour=float(raw["hour"])
	sim.money=float(raw["cash"])
	sim.reputacao=_number(raw.get("reputation"),0.0,100.0,50.0)
	sim.estilo=_number(raw.get("style"),-100.0,100.0)
	sim.projects=raw["projects"].duplicate(true)
	sim._project_serial=int(_number(raw.get("serial"),0.0,2147483647.0))
	sim.processos=raw["lawsuits"].duplicate(true) if raw.get("lawsuits") is Array else []
	sim.ev_cool=raw["event_cooldown"].duplicate(true) if raw.get("event_cooldown") is Dictionary else {}
	sim.report=raw["report"].duplicate(true)
	sim.day_over=raw["phase"]=="closed"
	sim._next_check=sim.abs_min+30.0
	sim.rng.state=_seed(raw.get("rng"),sim.rng.state)
	sim._event_rng.state=_seed(raw.get("event_rng"),sim._event_rng.state)
	# Não some a sequência do mesmo marco outra vez ao carregar pela manhã.
	var sequence:=int(_number(raw.get("social_date"),0.0,10000000.0,float(sim.day)))
	sim.social._offset=maxi(0,maxi(int(sim.social._offset),sequence)-int(sim.day))
	return true

func _people(sim:Variant)->Dictionary:
	var result:Dictionary={}
	for e:Employee in sim.staff:
		var p:={"status":e.status if e.gone() else "casa","arrive":e.chegada_h,"leave":e.saida_h,"needs":e.estado.duplicate()}
		var b:Dictionary=_anchors.get(e.id,{})
		if not b.is_empty():
			if not is_equal_approx(float(b["salary"]),e.salario):
				p["salary"]={"base":b["salary"],"value":e.salario}
			if b["role"]!=e.cargo:p["role"]={"base":b["role"],"value":e.cargo}
		result[e.id]=p
	return result

func save(sim:Variant,phase:String)->bool:
	if not enabled:return true
	return _write(sim, phase, home_snapshot)

func store_commute(sim: Variant, stage: String) -> bool:
	if not enabled or not sim.day_over or stage not in COMMUTE_STAGES or not sim.pending_event.is_empty():
		return false
	if not home_snapshot.is_empty() and home_snapshot.get("phase") != "office":
		return false
	if commute_stage == stage:
		return true
	var previous := commute_stage
	commute_stage = stage
	if _write(sim, "closed", home_snapshot):
		return true
	commute_stage = previous
	return false


func _write(sim: Variant, phase: String, domestic: Dictionary) -> bool:
	if load_issue or not phase in ["closed","morning"] or not sim.pending_event.is_empty():return false
	if not _campaign_ok(campaign_id) or _disk_sha() != _known_disk_sha: return false
	if not domestic.is_empty() and not _home_matches(domestic, campaign_id, phase, int(sim.day)):
		return false
	var ledger: Dictionary = sim.hr.to_save() if sim.hr != null else {}
	if not ledger.is_empty() and not WorkplaceHr.valid_state(ledger, _company):
		return false
	var envelope_version := VERSION if not ledger.is_empty() else _home_envelope(domestic)
	if envelope_version > VERSION: return false
	var output:={"v":envelope_version,"campaign":campaign_id,"company":_company,"profile":_profile,"phase":phase,
		"day":sim.day,"minute":sim.abs_min,"hour":sim.hour,"cash":sim.money,"seed":str(sim.rng.seed),
		"rng":str(sim.rng.state),"event_rng":str(sim._event_rng.state),"serial":sim._project_serial,
		"projects":sim.projects.duplicate(true),"lawsuits":sim.processos.duplicate(true),"event_cooldown":sim.ev_cool.duplicate(),
		"reputation":sim.reputacao,"style":sim.estilo,"social_date":sim.social.runtime_day(sim.day),
		"people":_people(sim),"report":sim.report.duplicate(true)}
	if not domestic.is_empty():
		output["home"] = domestic.duplicate(true)
	if not ledger.is_empty():
		output["hr"] = ledger
	var keep_commute: bool = phase == "closed" and not commute_stage.is_empty() and (domestic.is_empty() or domestic.get("phase") == "office")
	if keep_commute:
		output["commute"] = commute_stage
	var bytes:=JSON.stringify(output,"",true,true).to_utf8_buffer()
	if bytes.size()>LIMIT:return false
	var handle:=FileAccess.open(_path+".tmp",FileAccess.WRITE)
	if handle==null:return false
	handle.store_buffer(bytes)
	handle.flush()
	var ok:=handle.get_error()==OK
	handle.close()
	if not ok:return false
	var rotated:=false
	if FileAccess.file_exists(_path):
		if _read(_path).is_empty():
			# Se abrimos pelo backup, não sobrescreva a última cópia válida com a primária ruim.
			if DirAccess.remove_absolute(_path)!=OK:return false
		else:
			if FileAccess.file_exists(_path+".bak") and DirAccess.remove_absolute(_path+".bak")!=OK:return false
			if DirAccess.rename_absolute(_path,_path+".bak")!=OK:return false
			rotated=true
	if DirAccess.rename_absolute(_path+".tmp",_path)==OK:
		_known_disk_sha = _disk_sha()
		home_snapshot = domestic.duplicate(true)
		if not keep_commute:
			commute_stage = ""
		return true
	if rotated:DirAccess.rename_absolute(_path+".bak",_path)
	return false
