extends RefCounted
## O mesmo toque serve para o cartel da carreira, o livro de recordes e o editor.
const Archive := preload("res://scripts/systems/fight_archive.gd")
const Directory := preload("res://scripts/systems/ufc_directory.gd")


static func show(row: Dictionary) -> void:
	var w := GameManager.world
	var f := Archive.fighter(w, row.key)
	if f != null:
		UIManager.push("fighter", {"id": f.id})
	else:
		UIManager.push("real_catalog", {"archive":row})


static func named(name: String, context: String) -> void:
	var w := GameManager.world
	show(Archive.by_name(name, context, w != null and not RealWorld.is_real(w), w))


static func from_history(w: GameWorld, f: Fighter, h: Dictionary) -> void:
	show(Archive.from_history(w, f, h))


static func from_row(owner_key: String, owner: String, b: Array) -> void:
	show(Archive.opponent(owner_key, owner, b, GameManager.world))


static func from_scout(uid: String, owner: String, result: Array) -> void:
	var id := Archive.key_for_stats(uid) if uid != "" else String(Archive.by_name(owner, result[0], false, GameManager.world).key)
	from_row(id, owner, Archive.scout_bout(result))


static func fight_row(key: String, owner: String, b: Array) -> Control:
	var h := UIKit.hbox(10)
	h.custom_minimum_size.y = 68
	h.add_child(AthleteKit.result_square(b[1]))
	var body := UIKit.vbox(1)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name := RealBouts.opponent_name(String(b[2]))
	var title := UIKit.label(name, "Section")
	UIKit.fit_font(title, 18)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(title)
	var event := UIKit.label(b[7], "Small")
	event.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.add_child(event)
	var detail := String(b[4]) if b[4] != "" else String(b[3])
	if int(b[5]) > 0:
		detail += " · R%d %s" % [int(b[5]), b[6]]
	body.add_child(UIKit.label(Directory.stamp(b[0]) + " · " + detail, "Meta", true))
	h.add_child(body)
	var link := UIKit.tap_row(h, from_row.bind(key, owner, b))
	link.find_child("Tap", true, false).accessibility_name = "%s · %s · %s" % [name, b[7], detail]
	return link
