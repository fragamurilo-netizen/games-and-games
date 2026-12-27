class_name Clima
extends RefCounted
## O dia da prova: temperatura, umidade, vento, chuva, sol e altitude. Vale para regras, física e imagem.
## `Clima.prova(ev, semente, dia)` sorteia e já ajusta `Ar` (densidade do ar, vento em cada ponto). Ginásio não tem vento
## nem chuva. Quem precisa ler durante a prova usa `Clima.hoje` ou as contas prontas daqui, sem sortear de novo.

const COBERTO := ["natacao", "polo", "saltos", "artistico", "ginastica", "ritmica", "trampolim", "boxe", "taekwondo", "esgrima", "judo", "luta", "mesa", "badminton",
	"squash", "volei", "handebol", "basquete", "peso", "pentatlo"]
const NOMES := {"sol": "Sol", "nublado": "Nublado", "garoa": "Garoa", "chuva": "Chuva", "coberto": "Arena coberta"}
## Cidade-sede fictícia: litoral quente, julho. Outras edições mudam isto (Regulamento.edicao()["sede"]).
const SEDE := {"temp": 25.0, "varia": 4.0, "umid": 0.58, "alt": 90.0}

static var hoje := {"coberto": false, "temp": 24.0, "umid": 0.55, "alt": 90.0, "vento": 1.5, "rajada": 0.25, "chuva": 0.0, "sol": 0.8, "tipo": "sol"}


static func coberto(ev: Dictionary) -> bool:
	var p: Dictionary = ev.get("p", {}) if ev.get("p") is Dictionary else {}
	if p.has("coberto"):
		return bool(p["coberto"])
	if p.get("modalidade") == "futsal" or str(p.get("hora", "")) == "interno" or str(p.get("tipo", "")) in ["pistola", "carabina", "keirin"]:
		return true
	if str(ev.get("script", "")) in ["race_pace", "obstacle", "laser_run"]:
		return false
	return str(ev.get("forte", "")) in COBERTO and str(p.get("tipo", "")) != "3x3"


static func prova(ev: Dictionary, sd: int, dia := -1) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("clima%s%d" % [str(ev.get("esporte", "")) if dia >= 0 else str(ev.get("id", "")), sd + maxi(dia, 0) * 31])
	var sede: Dictionary = Regulamento.edicao().get("sede", SEDE)
	var c := {}
	c["coberto"] = coberto(ev)
	c["alt"] = float(sede["alt"])
	if c["coberto"]:
		c.merge({"temp": 21.5, "umid": 0.50, "vento": 0.0, "rajada": 0.0, "chuva": 0.0, "sol": 0.0, "tipo": "coberto"})
	else:
		var ch := FieldWeather.intensity(ev, sd)
		c["chuva"] = ch
		c["temp"] = snappedf(clampf(r.randfn(float(sede["temp"]), float(sede["varia"])) - 5.0 * ch, 8.0, 40.0), 0.1)
		c["umid"] = snappedf(clampf(r.randfn(float(sede["umid"]), 0.12) + 0.35 * ch, 0.2, 0.98), 0.01)
		c["vento"] = snappedf(clampf(absf(r.randfn(1.8, 1.1)), 0.1, 7.0), 0.1)
		c["rajada"] = snappedf(r.randf_range(0.12, 0.40), 0.01)
		c["sol"] = snappedf(clampf(r.randf_range(0.35, 1.0) * (1.0 - ch), 0.0, 1.0), 0.01)
		c["tipo"] = "chuva" if ch > 0.7 else ("garoa" if ch > 0.0 else ("nublado" if float(c["sol"]) < 0.5 else "sol"))
	if ev.get("script") == "winter":
		c["temp"] = snappedf(r.randf_range(-11.0, -2.5), 0.1)
		c["alt"] = 1820.0
		c["chuva"] = 0.0
		c["tipo"] = "nublado" if float(c["sol"]) < 0.5 else "sol"
	c["rumo"] = r.randf() * TAU
	hoje = c
	Ar.define(float(c["temp"]), float(c["umid"]), float(c["alt"]), Vector3(cos(c["rumo"]), 0, sin(c["rumo"])) * float(c["vento"]), float(c["rajada"]), sd)
	return c


## Quanto o cansaço corre mais depressa hoje (1 = dia ideal). dur: 0 tiro curto a 1 prova de fundo; calor: atributo do atleta.
static func cansa(dur: float, tolera := 0.6) -> float:
	return 1.0 + (Ar.custo_longo() - 1.0) * clampf(dur, 0.0, 1.0) * lerpf(1.45, 0.55, clampf(tolera, 0.0, 1.0))


## Aderência do calçado no piso de hoje (1 = quadra seca). piso: chaves de Piso.P.
static func pega(piso: String) -> float:
	return Piso.pega(piso, float(hoje["chuva"]))


## Vento a favor (+) ou contra (-) de quem se desloca na direção d, em m/s.
static func a_favor(d: Vector3, p := Vector3(0, 10, 0), t := 0.0) -> float:
	return Ar.vento(p, t).dot(d.normalized())


static func texto(dia := {}, vento := true) -> String:
	var c := hoje if dia.is_empty() else dia
	if bool(c["coberto"]):
		return NOMES["coberto"]
	var line := "%s, %d °C, umidade %d%%" % [NOMES[c["tipo"]], roundi(c["temp"]), roundi(100.0 * float(c["umid"]))]
	if vento:
		line += (", vento %.1f m/s" % float(c["vento"])).replace(".", ",")
	return line
