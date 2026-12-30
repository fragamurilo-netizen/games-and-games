extends RefCounted
## A mesma direção de arte serve à página, ao cartaz e à transmissão.
## "id" escolhe a família gráfica. "uid" distingue também as séries regionais.
const Signatures := preload("res://scripts/ui/studio/competition_signatures.gd")


static func legible(color: Color, ground: Color, ratio := 4.5) -> Color:
	var base := ground.srgb_to_linear().get_luminance() + 0.05
	var target := Color.WHITE if base < 0.18 + 0.05 else Color.BLACK
	for i in 17:
		var test := color.lerp(target,i / 16.0)
		var value := test.srgb_to_linear().get_luminance() + 0.05
		if maxf(value/base,base/value) >= ratio:
			return test
	return target


static func of(look: Dictionary) -> Dictionary:
	var ident: Dictionary = look.get("ident",{})
	var key := String(look.get("key",ident.get("key","cage")))
	var real: Dictionary = look.get("real",{})
	var id := String(real.get("id",ident.get("real",ident.get("league",key))))
	if real.is_empty() and OrgMarks.league(ident) != "":
		id = OrgMarks.league(ident)
	if key == "ufc" and not Promotions.licensed():
		id = "lgc"
	var sig := Signatures.pick(id,ident)
	var title := String(look.get("name",ident.get("name",""))).strip_edges()
	if title.is_empty():
		title = "CagePulse"
	var badge := String(look.get("logo",ident.get("logo",""))).strip_edges()
	if badge.is_empty():
		badge = Promotions._initials(title)
	var channel := String(look.get("channel","")).strip_edges()
	if channel.is_empty():
		channel = "CagePulse TV"
	var panel: Color = look.get("panel",Color("#101116"))
	var stripe: Color = look.get("stripe",Color("#D20A0A"))
	var accent: Color = look.get("accent",Color.WHITE)
	var pack := look.duplicate()
	pack.merge({"id":id, "uid":"/".join([key,id,title]), "name":title, "badge":badge,
		"layout":sig[0], "motif":sig[1], "shape":sig[2], "sides":sig[3], "channel":channel,
		"panel":panel, "stripe":stripe, "accent":accent, "highlight":legible(accent,panel)},true)
	return pack
