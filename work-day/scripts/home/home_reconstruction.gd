extends RefCounted
## Domestic campaign data. Deliberately independent of office and corporate cash.
const DATA := "res://data/home/reconstruction_v1.json"
const SCHEMA := 1
const LATEST_MINUTE := 1439
const MORNING_MINUTE := 450
const MAX_CASH := 1000000000
var catalog: Dictionary
var snapshot: Dictionary = {}
var save_path := ""
var recovery_used := false
var save_locked := false
var _host_commit: Callable
var _profile := ""
var _campaign := ""

func _init() -> void:
	var decoded: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	catalog = decoded if decoded is Dictionary else {}

func open(company: String, test_path := "") -> Dictionary:
	snapshot.clear()
	_host_commit = Callable()
	_profile = ""
	_campaign = ""
	recovery_used = false
	save_locked = false
	if company not in catalog.get("companies", []):
		return _fail("empresa_invalida")
	save_path = "user://work_day_home_%s_v1.json" % company if test_path.is_empty() else test_path
	var found := false
	for path: String in [save_path, save_path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		found = true
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null or f.get_length() > 16000:
			continue
		var parser := JSON.new()
		if parser.parse(f.get_as_text()) != OK or not parser.data is Dictionary:
			continue
		var row: Dictionary = parser.data
		if _whole(row.get("version"), SCHEMA + 1, 100000):
			save_locked = true
			return _fail("versao_nova")
		if _valid(row, company):
			recovery_used = path != save_path
			snapshot = row
			return {"ok": true, "recuperado": recovery_used}
	if found:
		save_locked = true
		return _fail("save_indisponivel")
	_init_snapshot(company)
	return {"ok": true, "recuperado": false}

func open_embedded(company: String, profile: String, campaign: String, loaded: Dictionary, commit: Callable) -> Dictionary:
	snapshot.clear()
	save_path = ""
	save_locked = false
	recovery_used = false
	_host_commit = commit
	_profile = profile
	_campaign = campaign
	if company not in catalog.get("companies", []) or not _valid_ids(profile, campaign) or not commit.is_valid():
		return _fail("turno_inconsistente")
	if loaded.is_empty():
		_init_snapshot(company)
		snapshot["profile"] = profile
		snapshot["campaign"] = campaign
	elif valid_embedded(loaded, company, profile, campaign):
		snapshot = loaded.duplicate(true)
	else:
		save_locked = true
		return _fail("save_indisponivel")
	return {"ok": true}

func valid_embedded(row: Dictionary, company: String, profile: String, campaign: String) -> bool:
	return company in catalog.get("companies", []) and _valid_ids(profile, campaign) and row.get("profile") == profile and row.get("campaign") == campaign and _valid(row, company)

func _valid_ids(profile: String, campaign: String) -> bool:
	return profile in ["m", "f"] and campaign.length() == 32 and campaign.is_valid_hex_number(false) and campaign == campaign.to_lower()

func _init_snapshot(company: String) -> void:
	snapshot = {
		"version": SCHEMA, "company": company, "day": 0, "paid_day": 0,
		"phase": "office", "minute": MORNING_MINUTE, "tier": 0,
		"cash_cents": int(catalog.start.cash_cents), "needs": catalog.start.needs.duplicate(),
		"last_family_day": 0, "last_action": ""
	}


func begin_evening(day: int, minute: int, payout_cents: int) -> Dictionary:
	if snapshot.is_empty() or save_locked:
		return _fail("save_indisponivel")
	if int(snapshot.day) == day and snapshot.phase in ["evening", "morning_ready"]:
		return {"ok": true, "already": true}
	if snapshot.phase != "office" or day <= 0 or day > 100000 or day <= int(snapshot.paid_day) or (int(snapshot.day) > 0 and int(snapshot.day) + 1 != day):
		return _fail("turno_inconsistente")
	if payout_cents < 0 or payout_cents > MAX_CASH:
		return _fail("pagamento_invalido")
	var next := snapshot.duplicate(true)
	next.day = day
	next.paid_day = day
	next.phase = "evening"
	next.minute = clampi(minute, 1020, 1380)
	next.cash_cents = mini(MAX_CASH, int(next.cash_cents) + payout_cents)
	next.last_action = ""
	var decay := {"energia": -28, "higiene": -31, "fome": -31, "lazer": -23, "vinculo": -9}
	if day > 1:
		_apply_changes(next.needs, decay)
	return _commit(next)

func mark_office_started(office_day: int) -> Dictionary:
	if snapshot.is_empty() or office_day != int(snapshot.day) + 1:
		return _fail("turno_inconsistente")
	if snapshot.phase == "office":
		return {"ok": true, "already": true}
	if snapshot.phase != "morning_ready":
		return _fail("turno_inconsistente")
	var next := snapshot.duplicate(true)
	next.phase = "office"
	return _commit(next)

func plan() -> Dictionary:
	if snapshot.is_empty():
		return {}
	var item: Dictionary = catalog.properties[int(snapshot.tier)]
	return catalog.plans.get(item.plan, {})

func action(id: String, confirmed := false) -> Dictionary:
	if snapshot.is_empty() or snapshot.phase not in ["evening", "morning_ready"]:
		return _fail("fora_de_casa")
	var row: Dictionary = catalog.actions.get(id, {})
	if row.is_empty():
		return _fail("objeto_invalido")
	if id == "leave":
		if snapshot.phase != "morning_ready":
			return _fail("precisa_dormir")
		return {"ok": true, "office_day": int(snapshot.day) + 1, "message": row.result}
	if id == "broker":
		return {"ok": true, "properties": offers(), "message": row.result}
	if row.get("requires_confirmation", false) and not confirmed:
		return _fail("confirmar_sono")
	if id == "sleep" and snapshot.phase != "evening":
		return _fail("ja_dormiu")
	var next := snapshot.duplicate(true)
	var dialogue := ""
	var minutes: int = 0
	if id == "sleep":
		next.phase = "morning_ready"
		next.minute = MORNING_MINUTE
	else:
		if snapshot.phase != "evening" and id != "family":
			return _fail("hora_de_trabalhar")
		minutes = int(row.get("minutes", 0))
		if int(next.minute) + minutes > LATEST_MINUTE:
			return _fail("tarde_demais")
		if id == "family":
			if snapshot.phase == "morning_ready":
				return {"ok": true, "message": family_context(), "no_change": true}
			if int(snapshot.last_family_day) == int(snapshot.day):
				return {"ok": true, "message": catalog.family.repeat, "no_change": true}
			dialogue = family_context()
			next.last_family_day = next.day
		next.minute += minutes
	_apply_changes(next.needs, row.get("changes", {}))
	next.last_action = id
	var saved := _commit(next)
	if saved.ok:
		saved["message"] = dialogue if not dialogue.is_empty() else row.result
		saved["pose"] = row.get("pose", "parado")
		saved["minutes"] = minutes
	return saved

func household_choice() -> Dictionary:
	if snapshot.get("phase") != "evening" or int(snapshot.get("household_day", -1)) == int(snapshot.get("day", 0)):
		return {}
	var item: Dictionary = catalog.get("household_activities", {}).get(family_station(), {})
	if int(snapshot.minute) + int(item.get("minutes", 0)) > LATEST_MINUTE:
		return {}
	return item.duplicate()


func share_household_time() -> Dictionary:
	if snapshot.get("phase") != "evening":
		return _fail("hora_de_trabalhar")
	if int(snapshot.get("household_day", -1)) == int(snapshot.day):
		return {"ok": true, "no_change": true, "message": "Vocês já fizeram algo juntos hoje."}
	var item := household_choice()
	if item.is_empty():
		return _fail("tarde_demais")
	var next := snapshot.duplicate(true)
	next.minute += int(item.minutes)
	next.household_day = int(next.day)
	next.household_activity = str(item.id)
	next.last_action = "household"
	_apply_changes(next.needs, item.changes)
	var result := _commit(next)
	if result.ok:
		result.message = item.message
		result.pose = item.pose
	return result


func family_station() -> String:
	if snapshot.phase == "morning_ready":
		return "morning"
	var minute := int(snapshot.minute)
	if minute < 1215:
		return "dinner"
	if minute < 1275:
		return "outdoors"
	return "living"

func family_context() -> String:
	var place := family_station()
	var authored: Dictionary = plan().get("family", {}).get("lines", {})
	if snapshot.phase == "morning_ready":
		return str(authored.get(place, catalog.family.morning))
	if int(snapshot.needs.energia) < 24:
		return str(catalog.family.tired)
	if authored.has(place):
		return str(authored[place])
	for item: Dictionary in catalog.family.evening:
		if item.id == family_station():
			return str(item.line)
	return str(catalog.family.repeat)

func offers() -> Array:
	if snapshot.is_empty():
		return []
	var out := []
	for i in range(catalog.properties.size()):
		var row: Dictionary = catalog.properties[i].duplicate()
		row.owned = i <= int(snapshot.tier)
		row.available = i == int(snapshot.tier) + 1 and catalog.plans.has(row.plan)
		row.affordable = row.available and int(snapshot.cash_cents) >= int(row.price_cents)
		out.append(row)
	return out

func buy(id: String, confirmed: bool) -> Dictionary:
	if snapshot.is_empty() or snapshot.phase != "evening":
		return _fail("fora_de_casa")
	var tier := int(snapshot.tier) + 1
	if tier >= catalog.properties.size() or str(catalog.properties[tier].id) != id:
		return _fail("compra_invalida")
	var row: Dictionary = catalog.properties[tier]
	if not catalog.plans.has(row.plan):
		return _fail("planta_indisponivel")
	if not confirmed:
		return _fail("confirmar_compra")
	if int(snapshot.cash_cents) < int(row.price_cents):
		return _fail("saldo_insuficiente")
	var next := snapshot.duplicate(true)
	next.tier = tier
	next.cash_cents -= int(row.price_cents)
	return _commit(next)

func _apply_changes(needs: Dictionary, changes: Dictionary) -> void:
	for key: String in changes:
		needs[key] = clampi(int(needs[key]) + int(changes[key]), 0, 100)

func _commit(next: Dictionary) -> Dictionary:
	if save_locked or not _valid(next, str(snapshot.company)):
		return _fail("save_indisponivel")
	if _host_commit.is_valid():
		if not valid_embedded(next, str(snapshot.company), _profile, _campaign) or not _host_commit.call(next.duplicate(true)):
			return _fail("falha_ao_salvar")
		snapshot = next
		return {"ok": true}
	if save_path.is_empty():
		return _fail("save_indisponivel")
	var tmp := save_path + ".tmp"
	var backup := save_path + ".bak"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return _fail("falha_ao_salvar")
	var wrote := f.store_string(JSON.stringify(next))
	f.flush()
	f.close()
	if not wrote:
		return _fail("falha_ao_salvar")
	# Never rotate a known-corrupt primary over the valid backup.
	if not recovery_used and FileAccess.file_exists(save_path):
		if DirAccess.rename_absolute(save_path, backup) != OK:
			return _fail("falha_ao_salvar")
		# If the final move fails, the backup is the only known legal state.
		recovery_used = true
	if DirAccess.rename_absolute(tmp, save_path) != OK:
		return _fail("falha_ao_salvar")
	recovery_used = false
	snapshot = next
	return {"ok": true}

func _whole(value: Variant, minimum: int, maximum: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and number >= minimum and number <= maximum and number == floorf(number)

func _valid(row: Dictionary, company: String) -> bool:
	if not _whole(row.get("version"), SCHEMA, SCHEMA) or row.get("company") != company:
		return false
	if row.get("phase") not in ["office", "evening", "morning_ready"]:
		return false
	if not _whole(row.get("day"), 0, 100000) or not _whole(row.get("paid_day"), 0, 100000) or int(row.day) != int(row.paid_day):
		return false
	if not _whole(row.get("last_family_day"), 0, int(row.day)) or not _whole(row.get("cash_cents"), 0, MAX_CASH):
		return false
	if not _whole(row.get("tier"), 0, catalog.properties.size() - 1) or not catalog.plans.has(catalog.properties[int(row.tier)].plan):
		return false
	if not _whole(row.get("minute"), 0, LATEST_MINUTE) or not row.get("needs") is Dictionary:
		return false
	if row.phase == "evening" and (int(row.day) < 1 or int(row.minute) < 1020):
		return false
	if row.phase == "morning_ready" and (int(row.day) < 1 or int(row.minute) != MORNING_MINUTE):
		return false
	if row.has("household_day") or row.has("household_activity"):
		if not _whole(row.get("household_day"), 1, int(row.day)) or row.get("household_activity") not in ["mesa", "quintal", "semana"]:
			return false
	if typeof(row.get("last_action")) != TYPE_STRING:
		return false
	for key: String in catalog.start.needs:
		if not _whole(row.needs.get(key), 0, 100):
			return false
	return true

func _fail(code: String) -> Dictionary:
	return {"ok": false, "error": code}
