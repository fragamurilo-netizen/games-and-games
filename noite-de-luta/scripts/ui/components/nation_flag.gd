extends RefCounted
const FLAGS := preload("res://assets/ui/ranking/bandeiras.png")
# Índice da prancha 3:2, independente da ordem no banco de nações.
const NATIONS := "AFG AIA ALB ALG AND ANG ARG ARM ARU ASA ATG AUS AUT AZE BAH BAN BDI BEL BEN BER BFA BHR BHU BIH BLR BLZ BOE BOL BOT BRA BRB BRU BUL CAM CAN CAY CGO CHA CHI CHN CIV CMR COD COK COL COM CPV CRC CRO CTA CUB CUW CYP CZE DEN DJI DMA DOM ECU EGY ENG EQG ERI ESP EST ETH FIJ FIN FRA FRO GAB GAM GEO GER GHA GIB GLP GNB GRE GRN GUA GUF GUI GUM GUY HAI HKG HON HUN IDN IND IRL IRN IRQ ISL ISR ITA JAM JOR JPN KAZ KEN KGZ KOR KOS KSA KUW LAO LBN LBR LBY LCA LES LIE LTU LUX LVA MAC MAD MAR MAS MDA MDV MEX MKD MLI MLT MNE MNG MOZ MRI MSR MTN MTQ MWI MYA NAM NCA NCL NED NEP NGA NIG NIR NMI NOR NZL OMA PAK PAN PAR PER PHI PLE PNG POL POR PRK PUR QAT ROU RSA RUS RWA SAM SCO SDN SEN SEY SGP SKN SLE SLV SMA SMN SMR SOL SOM SRB SRI SSD STP SUI SUR SVK SVN SWE SWZ SYR TAH TAN TCA TGA THA TJK TKM TLS TOG TPE TRI TUN TUR UAE UGA UKR URU USA UZB VAN VEN VGB VIE VIN VIR WAL YEM ZAM ZIM"
static var _codes := NATIONS.split(" ")


static func make(code: String, width: int = 1) -> Control:
	var index := _codes.find(code)
	if index == -1:
		return UIKit.flag(code, width)
	var texture := AtlasTexture.new()
	texture.atlas = FLAGS
	texture.region = Rect2(104 * (index % 16) + 4, 72 * (index >> 4) + 4, 96, 64)
	texture.filter_clip = true
	var flag := TextureRect.new()
	flag.texture = texture
	if width > 1:
		flag.custom_minimum_size = Vector2(width, roundi(width / 1.5))
		flag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	flag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flag.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return flag
