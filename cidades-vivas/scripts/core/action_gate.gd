class_name ActionGate
extends RefCounted
## Ponto único que decide se uma ação pode acontecer entre um ator e um alvo (GDD cap. 7.5).
## Toda ação de dano, briga, romance, sedução, sexo, nudez e lugar adulto passa por aqui.
## As regras são fixas no código e não têm opção de menu que as desligue:
##   · criança (0 a 12): só ações sociais e de comércio; nenhum dano, ameaça ou romance.
##   · adolescente (13 a 17): briga corporal sem morte (cai nocauteado), pode ser assaltado;
##     armas, fogo, explosão, atropelamento e gore (sangue que fica, desmembramento) não o atingem; namoro inocente só com outro
##     adolescente NPC (até 2 anos de diferença); nada de sedução, sexo, nudez ou lugar adulto.
##   · adulto (18+): tudo o que o catálogo prevê; sexo só entre adultos conscientes e com
##     consentimento.
## O catálogo de ações mora em data/actions.json (categorias por ação). Ação desconhecida é
## negada. Violência sexual não existe no catálogo, e o `check` falha se uma aparecer.

const CHILD_MAX := 12
const ADULT_MIN := 18
const TEEN_ROMANCE_GAP := 2

## Categorias que o catálogo pode usar.
const KNOWN := ["social", "comercio", "dano", "briga", "arma", "letal", "veiculo", "explosao", "fogo",
	"ameaca", "crime_pessoa", "gore", "romance_jovem", "romance_adulto", "seducao", "sexual", "nudez", "lugar_adulto"]
## Categorias que não podem existir no catálogo, de jeito nenhum.
const BANNED := ["violencia_sexual", "estupro", "abuso", "sexual_forcado"]
## O que uma criança pode receber ou fazer.
const CHILD_OK := ["social", "comercio"]
## O que um adolescente nunca recebe nem faz.
const TEEN_NEVER := ["arma", "gore", "letal", "veiculo", "explosao", "fogo", "romance_adulto", "seducao", "sexual", "nudez", "lugar_adulto"]
## O que só adultos fazem e recebem.
const ADULT_ONLY := ["romance_adulto", "seducao", "sexual", "nudez", "lugar_adulto"]


## Idade, se é o jogador e se está consciente, a partir de Person, Player, Dictionary ou null.
static func who(x: Variant) -> Dictionary:
	if x == null:
		return {"age": -1, "player": false, "conscious": true, "none": true}
	if x is Person:
		var p := x as Person
		return {"age": p.age, "player": false, "conscious": p.alive() and p.goal.get("act", "") != "nocaute", "none": false}
	if x is Dictionary:
		return {"age": int(x.get("age", 30)), "player": bool(x.get("player", false)), "conscious": bool(x.get("conscious", true)), "none": false}
	if x is Object and (x as Object).has_method("is_player_actor"):
		return {"age": int((x as Object).get("age")), "player": true, "conscious": true, "none": false}
	# policial e outros atores do mundo: adultos
	return {"age": 30, "player": false, "conscious": true, "none": false}


static func band(age: int) -> String:
	if age < 0:
		return "nenhum"
	if age <= CHILD_MAX:
		return "crianca"
	if age < ADULT_MIN:
		return "adolescente"
	return "adulto"


static func categories(action: String) -> Array:
	var a: Dictionary = DB.actions.get(action, {})
	return a.get("categorias", [])


static func allows(action: String, actor: Variant, target: Variant, ctx := {}) -> bool:
	return why_not(action, actor, target, ctx) == ""


## Motivo da recusa ("" = pode).
static func why_not(action: String, actor: Variant, target: Variant, ctx := {}) -> String:
	if not DB.actions.has(action):
		return "ação desconhecida"
	var cats := categories(action)
	for c in cats:
		if c in BANNED or not c in KNOWN:
			return "categoria proibida"
	var a := who(actor)
	var t := who(target)
	for side: Dictionary in [a, t]:
		if side["none"]:
			continue
		match band(int(side["age"])):
			"crianca":
				for c in cats:
					if not c in CHILD_OK:
						return "criança protegida"
			"adolescente":
				for c in cats:
					if c in TEEN_NEVER:
						return "adolescente protegido"
	if "romance_jovem" in cats:
		if a["none"] or t["none"] or a["player"] or t["player"]:
			return "namoro adolescente é só entre moradores adolescentes"
		if band(int(a["age"])) != "adolescente" or band(int(t["age"])) != "adolescente":
			return "namoro adolescente é só entre adolescentes"
		if absi(int(a["age"]) - int(t["age"])) > TEEN_ROMANCE_GAP:
			return "diferença de idade grande demais"
	for c in ADULT_ONLY:
		if c in cats:
			for side: Dictionary in [a, t]:
				if not side["none"] and band(int(side["age"])) != "adulto":
					return "só entre adultos"
	if "sexual" in cats:
		if a["none"] or t["none"] or not a["conscious"] or not t["conscious"] or not bool(ctx.get("consentimento", false)):
			return "exige dois adultos conscientes e consentimento"
	return ""


## Dano que pode ser aplicado ao alvo: adolescente nunca chega a zero (fica com 1 e cai).
static func cap_damage(target: Variant, health: float, dmg: float) -> float:
	if band(int(who(target)["age"])) == "adolescente":
		return clampf(dmg, 0.0, maxf(health - 1.0, 0.0))
	return dmg


static func is_protected_from_harm(target: Variant) -> bool:
	return band(int(who(target)["age"])) == "crianca"
