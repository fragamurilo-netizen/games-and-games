class_name SwapSheet
extends RefCounted
## Folha do convite para presidir o UFC (RoleSwap): o que vai junto, o que fica e os dois botões.
## Aceitar troca o papel na hora e leva para o Início do presidente.


static func open(w: GameWorld, done: Callable) -> void:
	var t := w.user_team()
	var v := UIKit.vbox(UITokens.S2)
	v.custom_minimum_size.x = 540
	v.add_child(UIKit.kicker("Convite · até %s" % GameWorld.week_text(RoleSwap.deadline(w)), UIColors.RED))
	v.add_child(UIKit.label("Presidir o %s" % RoleSwap.org_short(), "Section", true))
	var formed := RoleSwap.formed(w, t.id)
	var names: Array = formed.slice(0, 3).map(func(f: Fighter) -> String: return f.short_name())
	var who := ""
	if names.size() == 1:
		who = " %s." % names[0]
	elif names.size() > 1:
		who = " Entre eles, %s e %s." % [", ".join(names.slice(0, names.size() - 1)), names[-1]]
	var coach := String(t.staff_of("striking").get("name", ""))
	_row(v, "book", "A história vai junto", "Temporadas, conquistas, Hall da Fama e cada luta da carreira continuam no jogo.")
	if not formed.is_empty():
		_row(v, "users", "Os lutadores que você formou", "%s na sua lista para acompanhar.%s" % [
			Fmt.plural(mini(formed.size(), RoleSwap.FOLLOW_MAX), "segue", "seguem"), who])
	_row(v, "home", "A academia fica", "Com %s, o elenco e o caixa de %s. Ela passa a andar sozinha, como as outras." % [
		coach if coach != "" else "a equipe técnica", Fmt.money(t.balance)])
	_row(v, "trophy", "A organização", "Caixa de %s, os cards da liga, a TV e os sócios cobrando. As metas do ano recomeçam." % Fmt.money(RoleSwap.FUNDS))
	v.add_child(UIKit.label("Não dá para voltar para a academia depois.", "Muted", true))
	var btns := UIKit.hbox(UITokens.S2)
	var no := UIKit.button("Ficar na academia", "GhostButton", func():
		RoleSwap.decline(w)
		UIManager.close_modal()
		GameManager.save_now()
		done.call())
	no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(no)
	var yes := UIKit.button("Assumir a presidência", "PrimaryButton", func():
		var org := RoleSwap.accept(w)
		UIManager.close_modal()
		GameManager.start_career(w)
		UIManager.restart_career()
		UIManager.toast("Você é o novo presidente do %s." % org.short, UIColors.GREEN))
	yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(yes)
	v.add_child(btns)
	UIManager.show_modal(v, true)


static func _row(v: VBoxContainer, icon: String, title: String, text: String) -> void:
	var h := UIKit.hbox(UITokens.S2)
	var ic := UIKit.icon_rect(icon, 26, UIColors.RED)
	ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ic)
	var tv := UIKit.vbox(2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.add_child(UIKit.label(title, "H3", true))
	tv.add_child(UIKit.label(text, "Small", true))
	h.add_child(tv)
	v.add_child(h)
