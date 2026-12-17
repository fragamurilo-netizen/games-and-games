extends RefCounted
## [editorial header, engraved motif, construction of tabs/cards, badge outline].
## Editorial styles, not league rules or newly invented logos.
const BOOK := {
	"cage":["rail","ticks","rule",8], "ufc":["slant","slashes","cut",8],
	"pfl":["ladder","bracket","split",10], "one":["seal","rings","rail",0],
	"cw":["ticket","bars","notch",8], "jungle":["rail","contours","rail",8],
	"lfa":["split","ticks","cut",5], "efc":["slant","teeth","rail",6],
	"brave":["seal","steps","double",5], "eternal":["rail","horizon","double",0],
	"ksw":["mast","bars","cut",4], "fen":["ticket","steps","rail",6],
	"oktagon":["seal","frame","notch",8], "aca":["split","slashes","rail",5],
	"eagle":["slant","wings","cut",5], "rizin":["mast","ropes","frame",4],
	"deep":["ticket","ropes","double",4], "roadfc":["slant","lanes","split",8],
	"superior":["mast","horizon","rule",6], "uaew":["ticket","steps","split",8],
	"shooto":["rail","ropes","rule",0], "thunder":["split","teeth","cut",6],
	"future":["ladder","ticks","rule",4], "imortal":["seal","frame","double",5],
	"fury":["slant","teeth","notch",5], "cffc":["ladder","lanes","double",5],
	"tuffnuff":["ticket","wings","notch",4], "cagetitans":["mast","steps","frame",8],
	"contenders":["ladder","bracket","rule",4], "cagedsteel":["mast","mesh","frame",6],
	"clanwars":["split","mesh","double",4], "rcc":["rail","bars","split",4],
	"ares":["seal","wings","frame",6], "welovemma":["mast","rings","rule",0],
	"fmd":["ticket","mesh","cut",4], "lux":["seal","horizon","double",4],
	"uwc":["slant","steps","notch",5], "tko":["rail","ticks","frame",8],
	"hex":["seal","mesh","cut",6], "alash":["split","horizon","frame",5],
	"wwfc":["ladder","wings","double",4], "levels":["ladder","steps","split",6],
	"lgc":["mast","mesh","cut",8], "dwcs":["ladder","ticks","split",5],
	"UEFA":["seal","frame","double",5], "CONMEBOL":["slant","wings","cut",4],
	"CONCACAF":["ticket","lanes","rail",5], "AFC":["mast","rings","double",0],
	"CAF":["split","teeth","notch",6], "OFC":["rail","horizon","frame",0],
	"vfl":["ladder","bracket","split",10], "zen":["seal","rings","double",0],
	"rival":["mast","frame","rail",5], "reality":["split","bars","notch",4]
}
static func pick(id: String, ident: Dictionary) -> Array:
	if BOOK.has(id):
		return BOOK[id]
	# Anonymous regional/player-created leagues: use emblem form and the stable display name.
	var mark: Dictionary = ident.get("mark", {}) if ident.get("mark", {}) is Dictionary else {}
	var form := str(mark.get("f", ident.get("shape","")))
	var n := posmod(str(ident.get("name","")).hash(), 4)
	var layouts: Array = {"circulo":["seal","rings","double",0], "losango":["split","lanes","cut",4], "octogono":["mast","mesh","notch",8], "hexagono":["rail","ticks","frame",6], "escudo":["ticket","bars","rail",5]}.get(form, [["rail","horizon","rule",4],["ladder","bracket","split",6],["ticket","steps","notch",5],["slant","slashes","cut",8]][n])
	return layouts
