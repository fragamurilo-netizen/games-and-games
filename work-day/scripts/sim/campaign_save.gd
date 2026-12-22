class_name CampaignSave
extends RefCounted
## "Continuar campanha": um arquivo por empresa e perfil da chefia, gravado na virada do dia (manhã)
## e na chegada em casa (noite). Junta o OfficeSim com a fachada `Campanha` (RH, objetos, casa,
## necessidades). Conversas, laços e o computador seguem nos arquivos próprios.
## A troca é atômica e mantém a cópia anterior; um arquivo ruim nunca é sobrescrito sem aviso.

const VERSION := 1
const LIMIT := 4 * 1024 * 1024
const PHASES := ["manha", "noite"]
## O que a cabeça de cada um leva de um dia para o outro. O resto é transitório ou já é salvo no social.
const MIND := ["episodios", "tarefa", "agenda", "zoeira", "atrito", "ferido", "briga", "falada", "advertencias", "suspenso", "return_day", "justa_causa", "dedurou",
	"tela", "ultima_tela", "recordes", "aposta", "saida", "bico", "falta", "queixa_tela"]
const PERSON := ["salario", "cargo", "queixas", "assedio", "recusou", "caso", "encontros", "processo",
	"capitulos_vistos", "chegada_h", "saida_h", "dias_casa"]
const LISTS := ["segredos_conhecidos", "segredos_resolvidos", "conhecidos", "memoria"]


static func path(company: String, sex: String) -> String:
	return "user://work_day_campanha_%s_%s.json" % [company.validate_filename(), "f" if sex == "f" else "m"]


static func _read(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var f := FileAccess.open(file, FileAccess.READ)
	if f == null or f.get_length() > LIMIT:
		return {}
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary:
		return {}
	return json.data


static func valid(d: Dictionary, company: String, sex: String) -> bool:
	if int(d.get("v", 0)) != VERSION or d.get("company") != company or d.get("sex") != sex or not d.get("phase") in PHASES:
		return false
	for key: String in ["day", "minute", "hour", "money", "reputation", "style", "serial", "sequence"]:
		if not (d.get(key) is float or d.get(key) is int) or not is_finite(float(d[key])):
			return false
	if int(d.day) < 1 or not d.get("people") is Dictionary or not d.get("projects") is Array or not d.get("report") is Dictionary or not d.get("systems") is Dictionary:
		return false
	for p: Variant in d.projects:
		if not p is Dictionary or not p.get("id") is String or not p.has_all(["nome", "cliente", "pontos", "feito", "valor", "prazo_dia"]):
			return false
	return true


## O marco mais novo que dá para usar. Se o principal estiver ruim, vale a cópia anterior.
static func load_for(company: String, sex: String) -> Dictionary:
	for file: String in [path(company, sex), path(company, sex) + ".bak"]:
		var d := _read(file)
		if valid(d, company, sex):
			return d
	return {}


## Resumo para o menu: {} se não há campanha.
static func summary(company: String, sex: String) -> Dictionary:
	var d := load_for(company, sex)
	if d.is_empty():
		return {}
	return {"day": int(d.day), "phase": d.phase, "money": float(d.money)}


static func erase(company: String, sex: String) -> void:
	for tail: String in ["", ".bak", ".tmp"]:
		var file := path(company, sex) + tail
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))


static func store(sim: OfficeSim, phase: String) -> bool:
	if not sim.persistent or not phase in PHASES or not sim.pending_event.is_empty():
		return false
	var people := {}
	for e: Employee in sim.staff:
		var row := {"estado": e.estado.duplicate(), "historico": e.historico.duplicate(true), "mente": {}}
		for key: String in PERSON + LISTS:
			row[key] = e.get(key).duplicate(true) if e.get(key) is Array else e.get(key)
		for key: String in MIND:
			if e.mente.has(key):
				row.mente[key] = JSON.from_native(e.mente[key])
		people[e.id] = row
	var sex := str(sim.boss.get("sexo", "m"))
	var d := {"v": VERSION, "company": str(sim.company.id), "sex": sex, "phase": phase, "day": sim.day,
		"minute": sim.abs_min, "hour": sim.hour, "money": sim.money, "reputation": sim.reputacao, "style": sim.estilo,
		"serial": sim._project_serial, "seed": str(sim.rng.seed), "rng": str(sim.rng.state), "event_rng": str(sim._event_rng.state),
		"sequence": sim.social.runtime_day(sim.day), "projects": sim.projects.duplicate(true), "lawsuits": sim.processos.duplicate(true),
		"cooldowns": sim.ev_cool.duplicate(true), "report": sim.report.duplicate(true), "goals": sim.goals.to_save(), "rumors": sim.rumors.to_save(), "screens": sim.pcs.to_save(),
		"people": people, "systems": Campanha.snapshot()}
	var file := path(str(sim.company.id), sex)
	var text := JSON.stringify(d, "", true, true)
	if text.length() > LIMIT:
		return false
	var f := FileAccess.open(file + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.flush()
	var ok := f.get_error() == OK
	f.close()
	if not ok:
		return false
	var root := DirAccess.open("user://")
	if root == null:
		return false
	# Só um marco íntegro vira a cópia de segurança.
	if valid(_read(file), str(sim.company.id), sex) and root.rename(file, file + ".bak") != OK:
		return false
	return root.rename(file + ".tmp", file) == OK


## Chamar logo depois de `sim.setup`, antes de criar corpos e cenário.
static func restore(sim: OfficeSim, d: Dictionary) -> void:
	sim.restored = true
	# Primeiro o RH: quem entrou ou saiu do quadro muda a lista de pessoas.
	var systems: Dictionary = d.systems.get("sistemas", {})
	sim.day = int(d.day)
	sim.abs_min = float(d.minute)
	sim.hour = float(d.hour)
	if systems.has("rh"):
		sim.hr.from_save(systems.rh)
	sim.social._offset = maxi(0, int(d.sequence) - sim.day)
	sim.social.load_company(sim.staff)
	sim.social._offset = maxi(0, int(d.sequence) - sim.day)
	sim.money = float(d.money)
	sim.reputacao = clampf(float(d.reputation), 0.0, 100.0)
	sim.estilo = clampf(float(d.style), -100.0, 100.0)
	sim._project_serial = int(d.serial)
	sim.projects.assign(d.projects.duplicate(true))
	sim.processos.assign(d.get("lawsuits", []))
	sim.ev_cool = d.get("cooldowns", {}).duplicate(true)
	sim.rng.seed = str(d.get("seed", "1")).to_int()
	sim.rng.state = str(d.get("rng", "1")).to_int()
	sim._event_rng.state = str(d.get("event_rng", "1")).to_int()
	sim.goals.from_save(d.get("goals", {}))
	sim.rumors.from_save(d.get("rumors", {}))
	sim.pcs.from_save(d.get("screens", {}))
	sim._next_check = sim.abs_min + 30.0
	sim.reserved.clear()
	for e: Employee in sim.staff:
		var row: Dictionary = d.people.get(e.id, {})
		for key: String in row.get("estado", {}):
			if e.estado.has(key):
				e.estado[key] = clampf(float(row.estado[key]), 0.0, 100.0)
		for key: String in PERSON:
			if row.has(key):
				e.set(key, row[key])
		for key: String in LISTS:
			if row.get(key) is Array:
				e.get(key).assign(row[key].duplicate(true))
		if row.get("historico") is Dictionary:
			e.historico = row.historico.duplicate(true)
		for key: String in row.get("mente", {}):
			if key in MIND:
				e.mente[key] = JSON.to_native(row.mente[key])
		if e.gone() or e.status == "hospital":
			continue
		sim._release(e)
		e.status = "casa"
		e.moving = false
		e.act = {}
		e.slot = {}
		e.pos = sim.layout.entrance
	sim.report = d.report.duplicate(true)
	for key: String in ["dia", "queixas"]:
		sim.report[key] = int(sim.report.get(key, 0))
	sim.day_over = d.phase == "noite"
