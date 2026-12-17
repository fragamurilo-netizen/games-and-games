class_name NeedRules
extends RefCounted
## NPCs e jogador consomem e recuperam as mesmas necessidades por minuto de jogo.


static func initial() -> Dictionary:
	var out := {}
	for n: Dictionary in DB.needs:
		out[n.id] = 0.8
	return out


static func step(needs: Dictionary, minutes: float, act := "", traits: Array = []) -> void:
	if minutes <= 0.0:
		return
	var hours := minutes / 60.0
	var effects: Dictionary = DB.activities.get(act, {}).get("efeitos", {})
	for n: Dictionary in DB.needs:
		var key: String = n.id
		var drain := float(n.decai)
		if act == "dormir":
			drain *= float(n.get("sono", 1.0))
		for t in traits:
			drain *= float(DB.traits.get(t, {}).get("decai", {}).get(key, 1.0))
		needs[key] = clampf(float(needs.get(key, 0.8)) + (float(effects.get(key, 0.0)) - drain) * hours, 0.0, 1.0)


static func shift(job: Dictionary, now: float, lead_minutes := 0.0) -> Dictionary:
	## Turno identificado pelo dia em que começa, inclusive quando termina amanhã.
	if job.is_empty():
		return {}
	var days: Array = job.get("dias", [1, 2, 3, 4, 5])
	var hours: Array = job.get("turno", [8, 17])
	var day := int(floor(now / 1440.0))
	var wd := Clock.weekday() + day - Clock.day()
	for delta in [-1, 0, 1]:
		if not days.any(func(d: Variant) -> bool: return int(d) == posmod(wd + delta, 7)):
			continue
		var start: float = (day + delta) * 1440.0 + float(hours[0]) * 60.0
		var end: float = (day + delta) * 1440.0 + float(hours[1]) * 60.0
		if end <= start:
			end += 1440.0
		if now >= start - lead_minutes and now < end:
			return {"dia": day + delta, "inicio": start, "fim": end}
	return {}


static func credits(paid: Dictionary, shift_: Dictionary, worked: float, salary: int) -> int:
	## Folha por turno: só paga tempo trabalhado, com uma liquidação por dia.
	var day := str(int(shift_["dia"]))
	if paid.has(day):
		return 0
	var length := float(shift_["fim"]) - float(shift_["inicio"])
	if worked < minf(15.0, length):
		return 0
	paid[day] = true
	for k: String in paid.keys():
		if int(k) < int(day) - 3:
			paid.erase(k)
	return clampi(int(round(salary * worked / maxf(1.0, length))), 0, salary)
