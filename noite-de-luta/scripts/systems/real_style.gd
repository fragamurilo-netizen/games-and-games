class_name RealStyle
extends RefCounted
## O jeito público de cada atleta real: como entra, o gesto no canto, a encarada, a comemoração, o
## microfone e o chapéu da entrada. Só entra o que é visível nas transmissões e bem conhecido; campo
## que falta segue o sorteio próprio do `Signature`. A guarda de cada um fica em `CaptureLayer.OWN`.
##
## Campos: entrada, ritual, voz (chaves do `Signature`), jeito e festa (índices de `HABITS` e
## `CELEBRATIONS`), vitoria (índice de `RosterLook.VICTORIES`) e chapeu (`WalkHat3D`).

const OWN := {
	"alex-pereira": {"entrada": "intimidador", "ritual": "grito", "jeito": 0, "festa": 5, "vitoria": 5, "voz": "seco"},
	"israel-adesanya": {"entrada": "festa", "jeito": 3, "festa": 9, "voz": "provocador"},
	"conor-mcgregor": {"entrada": "intimidador", "jeito": 9, "festa": 0, "vitoria": 1, "voz": "provocador"},
	"jon-jones": {"ritual": "ajoelha", "voz": "religioso"},
	"islam-makhachev": {"entrada": "concentrado", "ritual": "aponta_ceu", "jeito": 0, "festa": 2, "vitoria": 3, "voz": "seco", "chapeu": "papakha"},
	"khabib-nurmagomedov": {"entrada": "concentrado", "ritual": "aponta_ceu", "jeito": 9, "festa": 2, "vitoria": 3, "voz": "religioso", "chapeu": "papakha"},
	"umar-nurmagomedov": {"entrada": "concentrado", "ritual": "aponta_ceu", "festa": 2, "vitoria": 3, "chapeu": "papakha"},
	"usman-nurmagomedov": {"entrada": "concentrado", "ritual": "aponta_ceu", "festa": 2, "vitoria": 3, "chapeu": "papakha"},
	"shavkat-rakhmonov": {"entrada": "concentrado", "jeito": 0, "voz": "seco", "chapeu": "tymaq"},
	"khamzat-chimaev": {"entrada": "intimidador", "jeito": 0, "festa": 5, "vitoria": 5, "voz": "provocador"},
	"merab-dvalishvili": {"entrada": "agitado", "ritual": "pulos", "jeito": 5, "voz": "brincalhao", "chapeu": "papakha"},
	"sean-omalley": {"entrada": "festa", "jeito": 2, "voz": "provocador"},
	"paddy-pimblett": {"entrada": "festa", "jeito": 3, "festa": 9, "vitoria": 7, "voz": "brincalhao"},
	"ilia-topuria": {"entrada": "intimidador", "jeito": 0, "voz": "provocador"},
	"max-holloway": {"entrada": "saudacao", "jeito": 6, "voz": "humilde"},
	"charles-oliveira": {"ritual": "sinal_da_cruz", "festa": 0, "vitoria": 1, "voz": "religioso"},
	"justin-gaethje": {"entrada": "concentrado", "festa": 1, "vitoria": 4, "voz": "seco"},
	"michael-chandler": {"entrada": "agitado", "festa": 1, "vitoria": 4},
	"derrick-lewis": {"entrada": "concentrado", "voz": "brincalhao"},
	"tai-tuivasa": {"entrada": "festa", "festa": 0, "vitoria": 1, "voz": "brincalhao"},
	"stephen-thompson": {"entrada": "saudacao", "ritual": "reverencia", "jeito": 1, "festa": 3, "voz": "humilde"},
	"jiri-prochazka": {"entrada": "respira", "ritual": "reverencia", "festa": 3, "voz": "seco"},
	"weili-zhang": {"entrada": "saudacao", "ritual": "reverencia", "festa": 3, "vitoria": 5, "voz": "humilde"},
	"rose-namajunas": {"entrada": "concentrado", "jeito": 0, "festa": 7, "voz": "humilde"},
	"valentina-shevchenko": {"entrada": "concentrado", "jeito": 0, "festa": 9, "voz": "seco"},
	"alexander-volkanovski": {"entrada": "saudacao", "jeito": 1, "voz": "humilde"},
	"petr-yan": {"entrada": "concentrado", "jeito": 0, "voz": "seco"},
	"sean-strickland": {"entrada": "ombros", "jeito": 9, "voz": "provocador"},
	"colby-covington": {"entrada": "intimidador", "jeito": 9, "voz": "provocador"},
	"kevin-holland": {"jeito": 9, "voz": "brincalhao"},
	"tom-aspinall": {"entrada": "ombros", "voz": "humilde"},
	"ciryl-gane": {"entrada": "festa", "jeito": 3, "voz": "humilde"},
	"belal-muhammad": {"entrada": "bandeira", "ritual": "aponta_ceu"},
	"nate-diaz": {"entrada": "concentrado", "jeito": 2, "voz": "provocador"},
	"renato-moicano": {"festa": 5, "vitoria": 5, "voz": "provocador"},
	"leon-edwards": {"entrada": "concentrado", "jeito": 0, "voz": "seco"},
	"magomed-ankalaev": {"entrada": "concentrado", "ritual": "aponta_ceu", "jeito": 0, "voz": "seco"},
	"diego-lopes": {"entrada": "festa", "festa": 5, "voz": "humilde"},
	"jean-silva": {"entrada": "agitado", "ritual": "grito", "jeito": 9, "festa": 9, "voz": "brincalhao"},
	"carlos-prates": {"entrada": "festa", "jeito": 2, "festa": 9, "voz": "brincalhao"},
	"caio-borralho": {"entrada": "festa", "voz": "brincalhao"},
	"brandon-moreno": {"entrada": "saudacao", "jeito": 1, "voz": "brincalhao"},
	"joaquin-buckley": {"entrada": "agitado", "jeito": 9, "festa": 5, "voz": "provocador"},
	"ian-machado-garry": {"entrada": "intimidador", "jeito": 9, "voz": "provocador"},
	"jack-della-maddalena": {"entrada": "concentrado", "voz": "seco"},
	"robert-whittaker": {"entrada": "concentrado", "jeito": 1, "voz": "humilde"},
	"paulo-costa": {"entrada": "intimidador", "festa": 5, "voz": "provocador"},
	"marvin-vettori": {"entrada": "intimidador", "jeito": 0, "voz": "provocador"},
	"bo-nickal": {"voz": "religioso"},
	"beneil-dariush": {"entrada": "concentrado", "voz": "religioso"},
	"gilbert-burns": {"entrada": "saudacao", "voz": "religioso"},
	"nassourdine-imavov": {"entrada": "concentrado", "ritual": "aponta_ceu", "voz": "seco"},
	"jamahal-hill": {"entrada": "intimidador", "jeito": 9, "voz": "provocador"},
	"khalil-rountree-jr": {"entrada": "concentrado", "voz": "emotivo"},
	"aljamain-sterling": {"entrada": "festa", "festa": 9, "voz": "brincalhao"},
	"marlon-vera": {"entrada": "concentrado", "voz": "provocador"},
	"movsar-evloev": {"entrada": "concentrado", "ritual": "aponta_ceu", "voz": "seco"},
	"kayla-harrison": {"entrada": "intimidador", "jeito": 0, "voz": "religioso"},
	"julianna-pena": {"entrada": "intimidador", "jeito": 9, "voz": "provocador"},
	"amanda-nunes": {"entrada": "festa", "festa": 5, "voz": "humilde"},
	"mackenzie-dern": {"entrada": "festa", "voz": "brincalhao"},
	"alexa-grasso": {"entrada": "saudacao", "voz": "humilde"},
}


## A noite desenhada na Oficina (`NightDesign`) vale por cima.
static func of(f: Fighter) -> Dictionary:
	if f == null:
		return {}
	return NightDesign.over(OWN.get(OwnStyle.key(f), {}) if RealWorld.is_real_fighter(f) else {}, f)
