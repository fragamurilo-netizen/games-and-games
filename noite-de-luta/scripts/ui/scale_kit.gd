extends RefCounted
## Balança oficial e microfone no palco. A pesagem oficial é imutável no replay.
const Desk = preload("res://scripts/systems/scale_desk.gd")


## Quem manda na competição, com uma frase dele.
static func promoter(info: Dictionary, text: String = "") -> Control:
	var h := UIKit.hbox(14)
	var face := FightKit.staff_portrait(info, 92, UIColors.L_RED)
	face.cutout = true
	h.add_child(face)
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(PosterLabel.make(String(info.name), 27, UIColors.TEXT, 96.0))
	col.add_child(PressKit.quote(String(info.line) if text == "" else text, "Body"))
	h.add_child(col)
	return h


static func entry(w: GameWorld, b: Bout, refresh: Callable = Callable()) -> Control:
	var live := Desk.eligible(w, b)
	var record := b.weigh.has("mic")
	var caption := "Pesagem e entrevista" if live else ("Rever entrevista" if record else "Pesagem oficial")
	return UIKit.button(caption, "PrimaryButton" if live else "GhostButton", func(): show(w,b,refresh), "chat" if live or record else "book")


## Um lado da balança: o peso, se bateu e o que aconteceu com quem não bateu.
static func _result(w: GameWorld, b: Bout, wi: Dictionary, side: int) -> PaperRow:
	var f := w.fighter(b.a if side == 0 else b.b)
	var official := float(wi.kg[side])
	var failed: bool = f.id in wi.get("missed", [])
	var first := float(wi.first_kg[side]) if wi.get("first_kg", []).size() == 2 else official
	var r := PaperRow.of(w, f)
	r.side = Fmt.kg(official)
	r.low = I18n.t("No peso") if not failed else I18n.t("%s acima") % Fmt.kg(official - float(wi.get("limit", official)))
	if failed and b.status == "marcada" and wi.missed.size() == 1:
		r.under = I18n.t("Multa de %s, 20%% da bolsa") % Fmt.money(WeightPlan.fine(b,f.id))
		r.loud = true
	elif first > official + 0.01:
		r.under = I18n.t("Voltou à balança, antes deu %s") % Fmt.kg(first)
	elif wi.get("night_kg", []).size() == 2:
		r.under = I18n.t("Na luta, cerca de %s") % Fmt.kg(float(wi.night_kg[side]))
	return r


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
	var box := UIKit.vbox(UITokens.S3)
	box.custom_minimum_size.x = 620
	box.add_child(UIKit.label(I18n.t("Pesagem"), "Title"))
	var limit := float(wi.get("limit",0.0))
	var rule := I18n.t(String({"vespera":"Na véspera","mesmo_dia":"No dia da luta","hidratacao":"Com teste de hidratação"}.get(wi.get("schedule",""), "Registro da comissão")))
	if limit > 0.0:
		rule += ", %s %s" % [Fmt.kg(limit), I18n.t("sem tolerância") if wi.get("strict",false) else I18n.t("com tolerância")]
	var sides := UIKit.vbox(0)
	for i in 2:
		sides.add_child(_result(w,b,wi,i))
	box.add_child(PaperSheet.of(sides))
	box.add_child(UIKit.colored("%s. %s." % [ev.name, rule], UIColors.MUTED, "", true))
	if wi.get("missed",[]).size() == 2:
		box.add_child(UIKit.label("Os dois ficaram acima do limite. Peso combinado, sem multa.", "",true))
	elif b.title_for >= 0:
		box.add_child(UIKit.label("Só %s pode conquistar o cinturão." % w.fighter(b.title_for).display_name(), "",true))
	elif wi.get("title_at_scale",false) and not b.title and not b.interim:
		box.add_child(UIKit.label("O cinturão saiu de disputa na balança.", "",true))
	var host := Desk.host(w,ev)
	if wi.has("mic"):
		var mic: Dictionary = wi.mic
		var f := w.fighter(int(mic.fid))
		box.add_child(UIKit.label("Na encarada", "Section"))
		box.add_child(UIKit.label(String(mic.q), "H3",true))
		box.add_child(PressKit.line(w,f,String(mic.quote),PressKit._tone(b,f)))
		if mic.has("reply"):
			var other := w.fighter(b.other(f.id))
			box.add_child(PressKit.line(w,other,String(mic.reply),PressKit._tone(b,other)))
		box.add_child(promoter(host,String(mic.reaction)))
		var fx := [["%s %d" % [I18n.t("Interesse na luta"), int(mic.hype)], true]]
		if float(mic.morale) != 0:
			fx.append(["%s %d" % [I18n.t("Moral"), absi(int(mic.morale))], float(mic.morale) > 0.0])
		box.add_child(PressKit.effects(fx))
	elif Desk.eligible(w,b):
		box.add_child(UIKit.label("Microfone na encarada", "Section",true))
		if w.is_president():
			for fid: int in [b.a,b.b]:
				var f := w.fighter(fid)
				box.add_child(AnswerRow.make(f.short_name(), Desk.question(w,b,f), _answer.bind(w,b,fid,"microfone",refresh)))
		else:
			var me := Press.mine(w,b)
			box.add_child(UIKit.label(Desk.question(w,b,me),"H3",true))
			for o: Dictionary in Desk.answers(w,b,me):
				box.add_child(PressKit.option({"title":o.label,"quote":o.quote,"tag":o.hint},_answer.bind(w,b,me.id,String(o.key),refresh)))
		box.add_child(promoter(host))
	elif b.status == "marcada" and FightWeek.has_incident(w,b.id):
		box.add_child(UIKit.label("A comissão aguarda a solução do incidente.", "",true))
	if wi.has("chair"):
		box.add_child(promoter(host,String(wi.chair)))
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
