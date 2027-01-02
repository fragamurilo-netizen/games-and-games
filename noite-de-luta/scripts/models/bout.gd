class_name Bout
extends RefCounted
## Uma luta marcada (ou já feita). `a` é o corner vermelho (o mais bem ranqueado), `b` o azul.

var id: int = -1
var event_id: int = -1
var week: int = 0
var a: int = -1
var b: int = -1
var division: String = "M70"
var rounds: int = 3
var title: bool = false
var main_event: bool = false
## Vale o cinturão interino (campeão fora de combate). Ver Titles.
var interim: bool = false
## Vale o cinturão BMF (3.31): o título simbólico do "mais casca-grossa", fora das categorias. Ver Bmf.
var bmf: bool = false
## Lugar no card combinado na negociação: 0 = o matchmaker decide, 1 = card principal,
## 2 = co-principal, 3 = luta principal. Ver Card.
var billing: int = 0
## Campeão que perdeu o cinturão na balança: só este lutador pode ganhar o cinturão (-1 = qualquer um).
var title_for: int = -1
## Bolsa de cada lado: {"show": valor por lutar, "win": bônus de vitória}.
var purse_a: Dictionary = {"show": 0.0, "win": 0.0}
var purse_b: Dictionary = {"show": 0.0, "win": 0.0}
## marcada | feita | cancelada
var status: String = "marcada"
## Cinturão continental em jogo: a confederação do circuito ("UEFA", "AFC"...), ou "".
var belt: String = ""
## Cinturão interino da casa em jogo (3.65, ver Houses).
var belt_interim: bool = false
## Substituto de última hora (ver Promotions): quem entrou com poucas semanas de aviso.
var short_notice: int = -1
## Luta de uma liga rival (ver Leagues): "vfl", "zen", "zen:t" (cinturão da Zenith) ou "vfl:qf",
## "vfl:sf", "vfl:f" (mata-mata da temporada da VFL). "" nas outras.
var lg: String = ""
## {winner (id ou -1), method (KO, TKO, FIN, DEC, EMP, SR), detail, round, time (s no round),
##  cards [[a, b] por juiz], stats {a: {...}, b: {...}}, missed_weight [ids]}
var result: Dictionary = {}
## Pesagem: {"kg": [a, b], "missed": [ids], "mods": [{}, {}], "cut": [% a, % b]}
var weigh: Dictionary = {}
## Narração resumida das lutas da equipe do jogador (lances principais), para rever.
var log: Array = []
## Ações gravadas para os melhores momentos. Em branco nas lutas de versões antigas.
var reel: Array = []
var home_reel := false
## Coletiva e entrevista do lutador do jogador (ver Press): {k, fid, ol, q, r, brawl, kind, fine,
## paid, t, tq, tr}.
var press: Dictionary = {}
## A promoção da luta, do anúncio à encarada (ver SemanaLuta).
var promo: Dictionary = {}


func other(fid: int) -> int:
	return b if fid == a else a


func purse_of(fid: int) -> Dictionary:
	return purse_a if fid == a else purse_b


func has(fid: int) -> bool:
	return fid == a or fid == b


## Quem ficou com a vitória. -1 no empate, sem resultado e na luta que a comissão anulou.
func winner() -> int:
	if bool(result.get("overturned", false)) or String(result.get("method", "")) in ["SR", "NC"]:
		return -1
	return int(result.get("winner_id", -1))


## Voto por juiz, pela luta inteira. O JSON pode devolver os índices como floats.
func split_ballots() -> bool:
	var sides: Array = result.get("ballots", []).map(func(v): return int(v))
	return sides.has(0) and sides.has(1)


## Ordem dos números de cada lutador no save (uma lista curta no lugar de um dicionário).
const STAT_KEYS := ["sig_att", "sig_land", "head", "body", "legs", "kd", "td_att", "td", "sub_att", "ctrl", "rev", "adv", "dmg", "clean", "glance", "hurt", "pressure", "escapes", "sub_lock", "counters", "linked"]


static func _pack_stats(v: Variant) -> Variant:
	if not (v is Dictionary):
		return v
	var st: Dictionary = v
	var out: Array = []
	for k: String in STAT_KEYS:
		# A partir da 1.88. Os resultados anteriores permanecem com 13 campos
		# mesmo ao salvar de novo, para distinguir ausência de medição de zero.
		if k in ["clean", "pressure", "sub_lock", "counters", "linked"] and not st.has(k):
			break
		var x := float(st.get(k, 0))
		if k in ["ctrl", "dmg", "pressure"]:
			out.append(snappedf(x, 0.1))
		else:
			out.append(int(round(x)))
	return out


## Aceita a lista do save novo e o dicionário dos saves antigos.
static func _unpack_stats(v: Variant) -> Variant:
	if not (v is Array):
		return v
	var a: Array = v
	var st := {}
	for i in mini(STAT_KEYS.size(), a.size()):
		var k: String = STAT_KEYS[i]
		st[k] = float(a[i]) if k in ["ctrl", "dmg", "pressure"] else int(a[i])
	return st


## O resultado já convertido para o save (luta feita não muda mais).
var _res_pack: Dictionary = {}


func drop_diagnostics() -> void:
	result.erase("tape")
	_res_pack.erase("tape")


func to_dict() -> Dictionary:
	var res := result
	if result.has("stats"):
		if status == "feita" and not _res_pack.is_empty():
			res = _res_pack
		else:
			res = result.duplicate()
			res["stats"] = (result["stats"] as Array).map(_pack_stats)
			if status == "feita":
				_res_pack = res
	var wg := weigh
	if weigh.has("cut"):
		wg = weigh.duplicate()
		wg["cut"] = (weigh["cut"] as Array).map(func(x: Variant) -> float: return snappedf(float(x), 0.0001))
	var d := {"id": id, "ev": event_id, "week": week, "a": a, "b": b, "div": division, "rounds": rounds,
		"title": title, "main": main_event, "pa": purse_a, "pb": purse_b, "status": status, "res": res, "weigh": wg, "tf": title_for}
	if not reel.is_empty():
		d["hl"] = reel
		if home_reel:
			d["hl_home"] = true
	if not log.is_empty():
		d["log"] = log
	if interim:
		d["int"] = true
	if bmf:
		d["bmf"] = true
	if billing != 0:
		d["bill"] = billing
	if not press.is_empty():
		d["press"] = press
	if not promo.is_empty():
		d["promo"] = promo
	if belt != "":
		d["belt"] = belt
	if belt_interim:
		d["bint"] = true
	if lg != "":
		d["lg"] = lg
	if short_notice >= 0:
		d["sn"] = short_notice
	return d


static func from_dict(d: Dictionary) -> Bout:
	var x := Bout.new()
	x.id = int(d["id"])
	x.event_id = int(d.get("ev", -1))
	x.week = int(d.get("week", 0))
	x.a = int(d.get("a", -1))
	x.b = int(d.get("b", -1))
	x.division = String(d.get("div", "M70"))
	x.rounds = int(d.get("rounds", 3))
	x.title = bool(d.get("title", false))
	x.main_event = bool(d.get("main", false))
	x.purse_a = d.get("pa", {"show": 0.0, "win": 0.0})
	x.purse_b = d.get("pb", {"show": 0.0, "win": 0.0})
	x.status = String(d.get("status", "marcada"))
	x.result = d.get("res", {})
	if x.result.has("stats"):
		x.result["stats"] = (x.result["stats"] as Array).map(_unpack_stats)
	x.log = d.get("log", [])
	x.reel = d.get("hl", [])
	x.home_reel = bool(d.get("hl_home", false))
	x.weigh = d.get("weigh", {})
	x.title_for = int(d.get("tf", -1))
	x.interim = bool(d.get("int", false))
	x.bmf = bool(d.get("bmf", false))
	x.billing = int(d.get("bill", 0))
	x.press = d.get("press", {})
	x.promo = d.get("promo", {})
	x.belt = String(d.get("belt", ""))
	x.belt_interim = bool(d.get("bint", false))
	x.lg = String(d.get("lg", ""))
	x.short_notice = int(d.get("sn", -1))
	return x


## A luta foi até o último gongo? Vale para o resultado e para a linha do histórico. A decisão
## técnica e a desclassificação guardam o round e o tempo em que tudo parou.
static func full_time(r: Dictionary) -> bool:
	if not String(r.get("method", "")) in ["DEC", "EMP"]:
		return false
	var how := String(r.get("detail", ""))
	return not (how.contains("técnic") or how.begins_with("desclassifica"))
