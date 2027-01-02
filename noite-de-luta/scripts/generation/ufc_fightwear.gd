extends RefCounted
## Roupa da ficha do UFC. O retrato e os dois palcos chamam a mesma
## função de Wardrobe. Não há acesso à rede nem gravação no visual.
const SOURCE := "res://data/world/indumentaria_ufc.json"
static var _roster := {}

# Oito perfis tinham roupa provisória embutida no visual. Em saves
# antigos, substituir só a combinação completa que saiu de fábrica.
const LEGACY_KEYS := ["kit_cut","sh_c","sh_t","sh_ink","sh_d","sh_print","sh_fabric","sh_title","sh_thread"]
const LEGACY := {
	"alex-pereira":[1,0,9,9,1,14,4,0,-1],
	"islam-makhachev":[0,1,0,0,1,2,2,1,-1],
	"ilia-topuria":[0,0,5,5,0,14,4,0,-1],
	"charles-oliveira":[7,0,5,5,3,16,6,0,2],
	"natalia-silva":[6,0,9,9,0,0,8,0,-1],
	"valentina-shevchenko":[2,0,1,14,0,0,8,0,-1],
	"alexa-grasso":[0,0,14,1,0,0,3,0,-1],
	"rose-namajunas":[0,2,1,4,0,17,8,0,-1]
}


static func overrides(f: Fighter) -> Dictionary:
	if not f.look.has("sh_c") or f.look.has("sh_saved"):
		return f.look
	var preset: Array = LEGACY.get(OwnStyle.key(f), [])
	if preset.is_empty():
		return f.look
	for i in LEGACY_KEYS.size():
		if int(f.look.get(LEGACY_KEYS[i], -1)) != preset[i]:
			return f.look
	var controls := f.look.duplicate()
	for field: String in LEGACY_KEYS:
		controls.erase(field)
	return controls


static func profile(w: GameWorld, f: Fighter) -> Dictionary:
	if f == null or not f.vida.has("real") or f.vida.has("chave_ligas"):
		return {}
	# No mundo fictício o personagem veste as cores do atleta que o inspirou, com a marca da liga dele.
	if w != null and not RealWorld.is_real(w) and not MirrorWorld.is_mirror(w):
		return {}
	# Um convite ou um registro antigo não veste um atleta de outra liga.
	if Leagues.signed(f) or f.vida.has("liga_real") or f.vida.has("promessa"):
		return {}
	if f.promo.get("org", "") != "ufc":
		if not String(f.promo.get("org","")).is_empty() or not String(f.league.get("o","")).is_empty():
			return {}
		# Sem vínculo, vale a última organização em que atuou. Uma luta
		# posterior em circuito regional encerra o uso da peça do UFC.
		if not f.history.is_empty():
			var last: Dictionary = f.history.back()
			if int(last.get("week",0)) > 0 and not (String(last.get("event","")).begins_with("UFC ") or String(last.get("event","")).begins_with(MirrorWorld.mask("UFC "))):
				return {}
	if _roster.is_empty():
		_roster = DataDB._load(SOURCE).get("atletas", {})
	return _roster.get(OwnStyle.key(f), {})


## Apenas as cores observadas e a categoria do corte são referências
## visuais. Acabamento e geometria usam as peças próprias do jogo.
static func fabric(cut: int) -> int:
	match cut:
		2, 6:
			return 3
		3, 7:
			return 6
		_:
			return 8
