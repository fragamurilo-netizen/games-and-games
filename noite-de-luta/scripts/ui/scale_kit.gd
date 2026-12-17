extends RefCounted
## Balança oficial e microfone no palco. A pesagem oficial é imutável no replay.
const Desk = preload("res://scripts/systems/scale_desk.gd")


static func promoter(info: Dictionary, text: String = "") -> Control:
	var h := UIKit.hbox(14)
	var face := FightKit.staff_portrait(info, 78, UIColors.GOLD)
	h.add_child(face)
	var col := UIKit.vbox(5)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(UIKit.label(String(info.name), "Section", true))
	col.add_child(UIKit.colored("Direção  /  %s" % info.priority, UIColors.MUTED, "Caps", true))
	col.add_child(PressKit.quote(String(info.line) if text == "" else text, "Small"))
	h.add_child(col)
	return h


static func entry(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> Control:
	var live := Desk.eligible(w, b)
	var record := b.weigh.has("mic")
	var caption := "Pesagem e entrevista" if live else ("Rever entrevista" if record else "Pesagem oficial")
	return UIKit.button(caption, "PrimaryButton" if live else "GhostButton", func(): show(w,b,refresh), "chat" if live or record else "book")


static func _result(w: GameWorld, b: Bout, wi: Dictionary, side: int) -> Control:
	var f := w.fighter(b.a if side == 0 else b.b)
	var row := UIKit.hbox(12)
	var tint := UIColors.CORNER_RED if side == 0 else UIColors.CORNER_BLUE
	row.add_child(FightKit.portrait(w, f, 86, tint))
	var col := UIKit.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var official := float(wi.kg[side])
	var failed: bool = f.id in wi.get("missed", [])
	var first := float(wi.first_kg[side]) if wi.get("first_kg", []).size() == 2 else official
	var result := "No peso" if not failed else "+%s" % Fmt.kg(official - float(wi.get("limit", official)))
	col.add_child(UIKit.label(f.display_name(), "Caps", true))
	var line := UIKit.hbox(10)
	line.add_child(UIKit.label(Fmt.kg(official), "H2"))
	line.add_child(UIKit.pill(result, UIColors.RED if failed else UIColors.GREEN))
	col.add_child(line)
	if first > official + 0.01:
		col.add_child(UIKit.label("1ª tentativa  %s   /   Voltou à balança" % Fmt.kg(first), "Small", true))
	if wi.get("night_kg", []).size() == 2:
		col.add_child(UIKit.label("Estimativa na luta  %s" % Fmt.kg(float(wi.night_kg[side])), "Meta", true))
	if failed and b.status == "marcada" and wi.missed.size() == 1:
		col.add_child(UIKit.colored("Multa de %s  ·  20%% da bolsa de entrada" % Fmt.money(WeightPlan.fine(b,f.id)), UIColors.RED, "Small",true))
	row.add_child(col)
	return row


static func show(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> void:
	var ev := w.event(b.event_id)
	if ev == null:
		return
	var wi := b.weigh
	if wi.is_empty() and b.status == "marcada" and b.week == w.week and not FightWeek.has_incident(w,b.id):
		wi = Career.weigh_in(w,b)
	if wi.get("kg",[]).size() != 2:
		UIManager.toast("A comissão ainda não divulgou os pesos.")
		return
	UIManager.show_modal(content(w,b,refresh),true)


static func content(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> VBoxContainer:
	var ev := w.event(b.event_id)
	var wi := b.weigh
	var box := UIKit.vbox(15)
	box.custom_minimum_size.x = 638
	var limit := float(wi.get("limit",0.0))
	box.add_child(UIKit.ink_card(func(top: VBoxContainer):
		top.add_child(UIKit.kicker("Pesagem oficial   /   " + ev.city))
		top.add_child(UIKit.label(ev.name, "Section", true))
		var rule := String({"vespera":"Na véspera","mesmo_dia":"No dia da luta","hidratacao":"Com teste de hidratação"}.get(wi.get("schedule",""), "Registro da comissão"))
		if limit > 0.0:
			rule += "  ·  %s%s" % [Fmt.kg(limit), " sem tolerância" if wi.get("strict",false) else " com tolerância"]
		top.add_child(UIKit.label(rule, "Small",true))))
	for i in 2:
		box.add_child(_result(w,b,wi,i))
		box.add_child(UIKit.separator())
	if wi.get("missed",[]).size() == 2:
		box.add_child(UIKit.label("Os dois ficaram acima do limite. Peso combinado, sem multa.", "Small",true))
	elif b.title_for >= 0:
		box.add_child(UIKit.label("Só %s pode conquistar o cinturão." % w.fighter(b.title_for).display_name(), "Small",true))
	elif wi.get("title_at_scale",false) and not b.title and not b.interim:
		box.add_child(UIKit.label("O cinturão saiu de disputa na balança.", "Small",true))
	var host := Desk.host(w,ev)
	if wi.has("mic"):
		var mic: Dictionary = wi.mic
		var f := w.fighter(int(mic.fid))
		box.add_child(UIKit.label("Na encarada", "Section"))
		box.add_child(UIKit.label(String(mic.q), "Body",true))
		box.add_child(PressKit.line(w,f,String(mic.quote),PressKit._tone(b,f)))
		if mic.has("reply"):
			var other := w.fighter(b.other(f.id))
			box.add_child(UIKit.kicker("Nas redes"))
			box.add_child(PressKit.line(w,other,String(mic.reply),PressKit._tone(b,other)))
		box.add_child(promoter(host,String(mic.reaction)))
		var effects := "Interesse na luta  +%d" % int(mic.hype)
		if float(mic.morale) != 0:
			effects += "   /   Moral  %+d" % int(mic.morale)
		box.add_child(UIKit.label(effects,"Small",true))
	elif Desk.eligible(w,b):
		box.add_child(UIKit.label("Microfone na encarada", "Section",true))
		if w.is_president():
			box.add_child(UIKit.label("Quem vai falar pela luta? A resposta fica por conta do atleta.", "Small",true))
			for fid: int in [b.a,b.b]:
				var f := w.fighter(fid)
				box.add_child(UIKit.menu_row("chat", f.display_name(), Desk.question(w,b,f), _answer.bind(w,b,fid,"microfone",refresh)))
		else:
			var me := Press.mine(w,b)
			box.add_child(UIKit.label(Desk.question(w,b,me),"Body",true))
			for o: Dictionary in Desk.answers(w,b,me):
				box.add_child(PressKit._option({"title":o.label,"quote":o.quote,"tag":o.hint},_answer.bind(w,b,me.id,String(o.key),refresh)))
		box.add_child(promoter(host))
	elif b.status == "marcada" and FightWeek.has_incident(w,b.id):
		box.add_child(UIKit.label("A comissão aguarda a solução do incidente.", "Small",true))
	if wi.has("chair"):
		box.add_child(UIKit.kicker("Depois da luta"))
		box.add_child(promoter(host,String(wi.chair)))
	box.add_child(UIKit.button("Fechar", "GhostButton", UIManager.close_modal))
	return box


static func _answer(w: GameWorld, b: Bout, fid: int, key: String, refresh: Callable) -> void:
	var mic := Desk.pick(w,b,fid,key)
	if mic.is_empty():
		return
	GameManager.save_now()
	UIManager.close_modal()
	if refresh.is_valid():
		refresh.call()
	show(w,b,refresh)
