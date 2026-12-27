class_name Cenario
extends RefCounted
## O som de cada lugar: sala, piso, quanta gente em volta e o que se ouve ao fundo.

## sala (Mesa.SALAS), piso (som do passo; "" não toca), gente (arena, beira ou nada), fundo {som: volume}
const PADRAO := {"sala": "estadio", "piso": "passo", "gente": "arena", "fundo": {}}
const LUGAR := {
	"race_track": {"piso": "cravo"}, "field_jump": {"piso": "cravo"}, "field_throw": {"piso": "passo"},
	"swim": {"sala": "piscina", "piso": ""}, "air": {"sala": "ginasio", "piso": "passo_tatame"}, "routine": {"sala": "ginasio", "piso": "passo_tatame"},
	"fight": {"sala": "ginasio", "piso": "passo_tatame"}, "fencing": {"sala": "ginasio", "piso": "passo_madeira"}, "grapple": {"sala": "ginasio", "piso": "passo_tatame"},
	"lifting": {"sala": "ginasio", "piso": "passo_madeira"}, "basket": {"sala": "ginasio", "piso": "passo_madeira"}, "volley": {"sala": "ginasio", "piso": "passo_madeira"},
	"racket": {"sala": "ginasio", "piso": "passo_madeira"}, "shooting": {"sala": "ginasio", "piso": "", "gente": "beira"},
	"rugby": {"piso": "passo_grama"}, "flag": {"piso": "passo_grama"}, "baseball": {"piso": "passo_grama"}, "cricket": {"piso": "passo_grama"}, "team": {"piso": "passo_grama"},
	"winter": {"sala": "campo", "piso": "", "gente": "beira", "fundo": {"vento": 0.16}},
	"golf": {"sala": "campo", "piso": "passo_grama", "gente": "beira", "fundo": {"campo": 0.55, "vento": 0.10}},
	"archery": {"sala": "campo", "piso": "", "gente": "beira", "fundo": {"campo": 0.35, "vento": 0.10}}, "skeet": {"sala": "campo", "piso": "", "gente": "beira", "fundo": {"campo": 0.35, "vento": 0.10}},
	"equestrian": {"piso": "", "fundo": {"campo": 0.35}}, "dirt": {"sala": "campo", "piso": "", "fundo": {"campo": 0.3}},
	"sail": {"sala": "campo", "piso": "", "gente": "nada", "fundo": {"mar": 0.35}}, "surf": {"sala": "campo", "piso": "", "gente": "beira"},
	"boat_race": {"sala": "campo", "piso": "", "fundo": {"campo": 0.25}}, "slalom": {"sala": "campo", "piso": ""},
	"climb": {"piso": ""}, "climb_speed": {"piso": ""}, "skate": {"piso": ""}, "obstacle": {}, "laser_run": {"piso": "passo_grama"},
}
const PROVA := {
	"futsal_m": {"sala": "ginasio", "piso": "passo_madeira"}, "futsal_f": {"sala": "ginasio", "piso": "passo_madeira"},
	"areia_m": {"sala": "campo", "piso": "passo_areia", "fundo": {"mar": 0.19, "vento": 0.08}},
	"areia_f": {"sala": "campo", "piso": "passo_areia", "fundo": {"mar": 0.19, "vento": 0.08}},
	"plataforma": {"sala": "piscina"}, "plataforma_f": {"sala": "piscina"}, "trampolim3": {"sala": "piscina"}, "trampolim3_m": {"sala": "piscina"}, "sincro10": {"sala": "piscina"}, "sincro10_m": {"sala": "piscina"}, "nado_art": {"sala": "piscina", "piso": ""},
	"polo_m": {"sala": "piscina", "piso": ""}, "polo_f": {"sala": "piscina", "piso": ""}, "hand_m": {"sala": "ginasio", "piso": "passo_madeira"}, "hand_f": {"sala": "ginasio", "piso": "passo_madeira"},
	"b3_m": {"sala": "estadio", "piso": "passo"}, "b3_f": {"sala": "estadio", "piso": "passo"}, "praia_m": {"sala": "campo", "piso": "passo_areia", "fundo": {"mar": 0.2}}, "praia_f": {"sala": "campo", "piso": "passo_areia", "fundo": {"mar": 0.2}},
	"tenis_m": {"sala": "estadio", "piso": "passo"}, "tenis_f": {"sala": "estadio", "piso": "passo"},
	"maratona": {"sala": "campo", "fundo": {"campo": 0.15}}, "maratona_f": {"sala": "campo", "fundo": {"campo": 0.15}}, "estrada": {"sala": "campo", "piso": "", "fundo": {"campo": 0.25}}, "estrada_f": {"sala": "campo", "piso": "", "fundo": {"campo": 0.25}},
	"aguas": {"sala": "campo", "piso": "", "gente": "beira", "fundo": {"mar": 0.4}}, "aguas_m": {"sala": "campo", "piso": "", "gente": "beira", "fundo": {"mar": 0.4}}, "keirin": {"sala": "ginasio", "piso": ""}, "keirin_m": {"sala": "ginasio", "piso": ""},
}


static func de(ev: Dictionary) -> Dictionary:
	var o := PADRAO.duplicate()
	o.merge(LUGAR.get(str(ev.get("script", "")), {}), true)
	o.merge(PROVA.get(str(ev.get("id", "")), {}), true)
	return o
