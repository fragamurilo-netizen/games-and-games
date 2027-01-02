extends RefCounted
## O uniforme da equipe de um atleta: a mesma camiseta de pano (`shirt_3d.gd`) nele, no técnico e em quem entra junto.
## Devolve o `tee_look` do boneco: as palavras das estampas, o desenho do tecido e as marcas pequenas. A cor do pano e a do
## detalhe continuam em `shirt`, `trim` e `tee_cloth`.
const ShirtArt := preload("res://scripts/ui/fight2d/shirt_art.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
## Quem assina o uniforme que a própria organização entrega.
const HOUSE := "CAGEPULSE"


## Camiseta de entrada. `official`: o uniforme da casa, com o mesmo desenho para todo mundo da noite.
static func walk(w: GameWorld, f: Fighter, land: String, official := false) -> Dictionary:
	var taste := _taste(f)
	var look := _words(f, land, taste)
	look["design"] = 1 if official else [0, 4, 1, 3, 2, 0, 1][(taste >> 3) % 7]
	look["marks"] = [HOUSE, HOUSE] if official else _marks(w, f, taste)
	look["worn"] = 0.10
	return look


## A que a equipe entrega antes da leitura do resultado: lisa, com a estampa da noite.
static func after(w: GameWorld, f: Fighter, land: String) -> Dictionary:
	var taste := _taste(f)
	var look := _words(f, land, taste + 7)
	look["design"] = [0, 0, 0, 4, 2][(taste >> 5) % 5]
	look["marks"] = _marks(w, f, taste)
	look["worn"] = 0.06
	look["length"] = 0.91
	return look


## Camisa da academia: o nome da casa no emblema, tinta de muita lavagem e suor do treino.
static func gym(house: String, city := "", sweat := 0.0) -> Dictionary:
	var taste := absi(hash([house, "academia"]))
	return {"first": "", "last": house, "call": "", "land": city, "seed": taste, "front": [3, 1, 3, 0][taste % 4], "design": [0, 0, 4, 3][(taste >> 4) % 4],
		"marks": [KitBrands.HOUSE[taste % KitBrands.HOUSE.size()]], "worn": 0.55, "damp": sweat, "length": 0.86}


static func order(look: Dictionary) -> void:
	if String(look.get("last", "")) != "":
		ShirtArt.order(look)


static func _taste(f: Fighter) -> int:
	return absi(hash([f.id, f.root_name()[0], f.root_name()[1], "camiseta"]))


static func _words(f: Fighter, land: String, taste: int) -> Dictionary:
	var call := f.nickname if f.nickname.length() < 13 else ""
	# O nome grande na frente; o emblema redondo fica para a academia.
	return {"first": f.first, "last": f.last if f.last != "" else f.first, "call": call, "land": land, "seed": taste, "front": [1, 0, 2, 4, 1, 2, 0][(taste >> 2) % 7]}


static func _marks(w: GameWorld, f: Fighter, taste: int) -> Array:
	# O atleta do jogador só leva no peito a marca que comprou a camisa de entrada.
	if w != null and w.role == "atleta" and int(w.athlete.get("id", -1)) == f.id:
		var sold := preload("res://scripts/systems/athlete_brands.gd").on_shirt(w, f, "camisa")
		return [sold, sold] if sold != "" else []
	var own: Array = KitBrands.of(w, f).get("names", [])
	return own if not own.is_empty() else [KitBrands.HOUSE[taste % KitBrands.HOUSE.size()]]
