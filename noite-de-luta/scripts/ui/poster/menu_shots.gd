class_name MenuShots
extends RefCounted
## As fotos dos menus: capturas do 3D do próprio jogo (`tools/capas_menu.gd`), coloridas em duas tintas na
## hora de mostrar. O computador usa as deitadas em 4K de res://pc/menus/; o celular, as em pé de assets.

const PHONE := "res://assets/ui/capas/%s.webp"
const COMPUTER := "menus/%s.webp"
const KEYS := ["luta", "carreira", "campanha", "torneio", "noite", "arcade", "boxe", "historicas", "reinado", "corner"]
## Onde está o assunto em cada foto, para o corte quando o quadro tem outra proporção.
const FOCUS := {
	"luta": Vector2(0.62, 0.34), "carreira": Vector2(0.55, 0.5), "campanha": Vector2(0.55, 0.3), "torneio": Vector2(0.52, 0.42),
	"noite": Vector2(0.5, 0.55), "arcade": Vector2(0.6, 0.4), "boxe": Vector2(0.62, 0.36), "corner": Vector2(0.5, 0.46)}
const FOCUS_PC := Vector2(1.0, 0.42)
## A vaga da foto que o jogador escolheu para abrir o menu (Opções, Jogo, Foto do menu).
const OWN := "menu"
const Cover := preload("res://scripts/ui/components/cover_photo.gd")


static func own() -> bool:
	return Cover.custom(OWN)


const PLACES := ["academia", "arena", "grade", "octogono", "passarela"]
const PLACE := "res://assets/ui/cenarios/%s.webp"


static func photo(key: String) -> Texture2D:
	if key == OWN:
		return Cover.photo(OWN)
	if key in PLACES:
		return PcAssets.take("menus/cenarios/%s.webp" % key, PLACE % key) as Texture2D
	var name_ := key if key in KEYS and ResourceLoader.exists(PHONE % key) else "luta"
	var small := PHONE % name_
	return PcAssets.take(COMPUTER % name_, small if ResourceLoader.exists(small) else "") as Texture2D


static func wide(key: String) -> bool:
	return key != OWN and PcAssets.on() and ResourceLoader.exists(PcAssets.ROOT + COMPUTER % key)


static func focus(key: String) -> Vector2:
	if key == OWN:
		var frame := Cover.framing(OWN)
		return Vector2(frame.x, frame.y)
	return FOCUS_PC if wide(key) and key not in PLACES else FOCUS.get(key, Vector2(0.5, 0.4))


## Aproximação da foto do jogador; as do jogo já vêm enquadradas.
static func zoom(key: String) -> float:
	return Cover.framing(OWN).z if key == OWN else 1.0
