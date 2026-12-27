extends RefCounted
## A ficha mostra o plano profissional e somente o que a pessoa contou em conversa.
const UI := preload("res://scripts/ui/office_theme.gd")


static func build(hud: Hud, parent: Control, e: Employee) -> void:
	var p: Dictionary = e.mente.get("personal", {})
	if p.is_empty() or e.gone() or e.status == "hospital" or e.mente.has("casualty"):
		return
	var shift: Dictionary = e.mente.life_shift
	var data := hud.sim.ai.life.data
	var labels: Dictionary = data.profile
	hud._profile_heading(labels.title)
	var card := PanelContainer.new()
	card.name = "PersonalLife"
	card.add_theme_stylebox_override("panel", UI.box(UI.WELL, 4, UI.LINE, 12, 10))
	parent.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)
	if p.private_goal and not p.shared.has("goal"):
		box.add_child(hud._label(labels.private, 17, UI.PAPER))
	else:
		var title := str(p.goal)
		box.add_child(hud._label(title.left(1).to_upper() + title.substr(1), 18, UI.PAPER))
		box.add_child(hud._bar(labels.progress % [p.steps, p.total], float(p.steps) / float(p.total)))
		var status: String = labels.reserved if shift.approved else labels.plan
		if shift.done:
			status = labels.pause if p.private_goal else labels.done
		var plan: String = data.plans[p.action]
		box.add_child(hud._label(status + "  ·  " + plan, 16, UI.MINT))
	var dinner := hud.sim.ai.dinner
	if not dinner.suggestions(e).is_empty():
		var state: String = dinner.invitation.state if dinner.host() == e and dinner.available() else "recall"
		box.add_child(hud._label(dinner.data.profile[state], 16, UI.GOLD))
	var known := false
	for key: String in ["night", "family", "friend"]:
		if p.shared.has(key):
			if not known:
				box.add_child(hud._label(labels.known, 16, UI.GOLD))
			known = true
			box.add_child(hud._label("“%s”" % p.shared[key], 16, UI.TEXT))
	if not known:
		var question: String = data.suggest.welcome[1] if p.diary.is_empty() or p.private_goal else data.suggest.morning[0]
		box.add_child(hud._label(labels.chat % question, 16, UI.SOFT))
