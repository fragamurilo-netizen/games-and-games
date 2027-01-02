class_name ReplayPlan
## O corte da reprise, como a direção de TV faz: o lance volta de dois ou três ângulos e a transmissão segue.
## O primeiro é aberto e quase na velocidade da luta. O segundo fecha no ponto do contato e afunda na câmera
## lenta. O terceiro muda de uma luta para a outra: a queda de perto, a vista de cima ou o rosto de quem bateu.
## Aqui só se decide a ordem das tomadas. Quem filma é `replay_camera.gd` e quem toca é o palco.
##
## Uma tomada é [de, até, velocidade, instante do contato, espelhada, ângulo, detalhes]. Os detalhes:
## `clip` (qual lance), `floor` (velocidade no contato), `ramp` (segundos até a câmera lenta afundar),
## `hold` (segundos que ela fica no fundo depois do contato), `freeze` (segundos de imagem parada no contato),
## `cut` (corte seco para a próxima, sem vinheta), `side`, `z` e `code` (quem bateu, onde e com o quê) e
## `beat` (o lance, para o letreiro).

## Ângulos que não existem na vista de lado: lá a lente só abre ou fecha.
const FLAT := {"aberta": "aberta", "rosto": "rosto", "impacto": "rosto", "rasteira": "rosto", "oposta": "aberta", "alta": "aberta", "solo": "rosto", "topo": "aberta", "giro": "rosto", "autor": "rosto", "marreta": "rosto", "batida": "rosto"}
const GROUND := ["gnp", "fin", "escapa", "raspa", "passa", "mat_return"]
const LOW := ["leg", "legs", "calf"]


## O lance é da lona, da perna ou do alto? Cada um tem a sua câmera de detalhe.
static func close_up(beat: Dictionary) -> String:
	var type := String(beat.get("type", ""))
	if type in GROUND or String(beat.get("pos", "")) == "chao" and type not in ["queda", "kd"]:
		return "solo"
	if type in ["queda", "segura_chute"]:
		return "rasteira"
	if String(beat.get("z", "head")) in LOW:
		return "rasteira"
	return "impacto"


static func details(beat: Dictionary, clip: int) -> Dictionary:
	var k := String(beat.get("k", ""))
	var code := String(FightStage2D.CONTACT[k][0]) if FightStage2D.CONTACT.has(k) else ""
	return {"clip": clip, "side": int(beat.get("side", -1)), "z": String(beat.get("z", "head")), "code": code, "type": String(beat.get("type", "")), "beat": beat}


static func _take(from: float, to: float, rate: float, at: float, shot: String, base: Dictionary, more: Dictionary, spatial: bool) -> Array:
	var info := base.duplicate()
	info.merge(more, true)
	return [from, to, rate, at, false, shot if spatial else String(FLAT.get(shot, "")), info]


## O mesmo lance cai sempre nas mesmas câmeras, e lances diferentes caem em câmeras diferentes. Sai do próprio
## lance, sem sorteio: a fita vista de novo no arquivo é a mesma que passou ao vivo.
static func flavour(beat: Dictionary) -> int:
	return absi(hash([int(beat.get("r", 0)), roundi(float(beat.get("t", 0.0)) * 10.0), int(beat.get("side", 0)), String(beat.get("k", beat.get("type", "")))]))


## Tomadas de um lance. `weight` é quanto ele vale na montagem: 0 passa uma vez só, 1 ganha o detalhe,
## 2 é o lance da luta e ganha também a volta em torno da imagem parada. `pace` acelera com a velocidade da luta.
static func angles(item: Dictionary, clip: int, weight: int, pace: float, spatial: bool) -> Array:
	var beat: Dictionary = item.beat
	var at := float(item.at)
	var start := float(item.start)
	var finish := float(item.finish)
	var base := details(beat, clip)
	var near := close_up(beat)
	var mix := flavour(beat)
	var wide := "topo" if near == "solo" else ("alta" if mix % 3 == 1 else "aberta")
	var out: Array = []
	if weight <= 0:
		# Uma passada só: metade das vezes de perto, para dois lances seguidos não saírem da mesma câmera.
		out.append(_take(maxf(start, at - 0.80), minf(finish, at + 0.74), pace, at, near if (clip + mix) % 2 == 1 else wide, base, {"floor": 0.36 * pace, "ramp": 0.34}, spatial))
		return out
	out.append(_take(maxf(start, at - 0.95), minf(finish, at + 0.58), pace, at, wide, base, {"floor": 0.55 * pace, "ramp": 0.30, "cut": true}, spatial))
	var freeze := weight > 1 and spatial and near != "solo"
	out.append(_take(maxf(start, at - 0.24), minf(finish, at + 0.52), 0.52 * pace, at, near, base, {"floor": 0.10 * pace, "ramp": 0.26, "hold": 0.03, "cut": freeze}, spatial))
	if freeze:
		out.append(_take(maxf(start, at - 0.12), minf(finish, at + 0.50), 0.50 * pace, at, "giro", base, {"floor": 0.16 * pace, "ramp": 0.18, "freeze": 1.15 / pace}, spatial))
	return out


## O fim da luta: o lance com o que levou a ele, o golpe por dentro bem devagar e mais um ângulo, que `flavour`
## escolhe. `grand` (cinturão, principal e co-principal) ganha ainda a volta em torno da imagem parada.
## `stop` é quanto depois da queda o árbitro para: quem foi atrás e continuou batendo aparece batendo.
static func knockout(hit: float, fall: float, last: float, stop: float, beat: Dictionary, spatial: bool, grand := false) -> Array:
	var base := details(beat, 0)
	var near := close_up(beat)
	var mix := flavour(beat)
	if near == "solo":
		var floor_work := [_take(fall - 1.25, minf(last, fall + 0.85), 0.80, hit, "aberta", base, {"floor": 0.45, "ramp": 0.34, "cut": true}, spatial),
			_take(hit - 0.26, minf(last, hit + 0.72), 0.44, hit, "solo", base, {"floor": 0.10, "ramp": 0.28, "hold": 0.04, "cut": spatial and grand}, spatial)]
		if spatial and grand:
			floor_work.append(_take(fall - 0.55, minf(last, fall + 0.95), 0.55, hit, "topo", base, {"floor": 0.30}, spatial))
		return floor_work
	var chased := stop > 1.15
	# A fita acaba no último golpe: dali em diante quem manda no corpo é a saída com o árbitro, que não está gravada nela.
	var tail := fall + clampf(stop - 0.15 if chased else stop + 0.1, 0.62, 2.8)
	var out := [_take(hit - 0.95, minf(last, maxf(hit + 0.9, tail)), 0.90, hit, "alta" if mix % 3 == 1 else "aberta", base, {"floor": 0.42, "ramp": 0.34, "cut": true}, spatial),
		_take(hit - 0.16, minf(last, hit + 0.46), 0.52, hit, near, base, {"floor": 0.07, "ramp": 0.22, "hold": 0.04, "cut": spatial}, spatial)]
	if not spatial:
		return out
	if grand:
		out.append(_take(hit - 0.12, minf(last, hit + 0.45), 0.50, hit, "giro", base, {"floor": 0.16, "ramp": 0.18, "freeze": 1.35, "cut": true}, spatial))
	if chased:
		out.append(_take(maxf(hit + 0.2, tail - 1.25), minf(last, tail), 0.60, -1.0, "marreta", base, {}, spatial))
		return out
	match (mix / 2) % 3:
		0: out.append(_take(maxf(hit + 0.06, fall - 0.45), minf(last, fall + 0.80), 0.60, fall, "rosto", base, {"floor": 0.30, "ramp": 0.36}, spatial))
		1: out.append(_take(hit - 0.02, minf(last, maxf(hit + 1.1, fall + 0.70)), 0.52, -1.0, "autor", base, {}, spatial))
		_: out.append(_take(fall - 0.62, minf(last, fall + 0.72), 0.62, fall, "topo", base, {"floor": 0.36, "ramp": 0.36}, spatial))
	return out


## A finalização: o encaixe, a mão que bate de perto e, na luta grande, o nó dos dois corpos visto de cima.
static func submission(tap: float, last: float, beat: Dictionary, spatial: bool, grand := false) -> Array:
	var base := details(beat, 0)
	var out := [_take(tap - 2.1, minf(last, tap + 0.55), 0.85, tap, "aberta", base, {"floor": 0.55, "ramp": 0.45, "cut": true}, spatial),
		_take(tap - 0.62, minf(last, tap + 0.72), 0.50, tap, "batida", base, {"floor": 0.20, "ramp": 0.34, "hold": 0.10, "cut": spatial and grand}, spatial)]
	if spatial and grand:
		out.append(_take(tap - 1.5, minf(last, tap + 0.35), 0.72, -1.0, "topo", base, {}, spatial))
	return out


## Velocidade da tomada neste instante: afunda no contato e volta.
static func speed(take: Array, clock: float) -> float:
	var rate := float(take[2])
	var at := float(take[3])
	if at < 0.0:
		return rate
	var info: Dictionary = take[6]
	var floor_rate := float(info.get("floor", rate * 0.34))
	# Depois do contato ela demora a voltar: é aí que o rosto cede e o suor sai.
	var away := at - clock if clock < at else maxf(0.0, clock - at - float(info.get("hold", 0.0)))
	return lerpf(floor_rate, rate, smoothstep(0.05, float(info.get("ramp", 0.55)), away))


static func seconds(take: Array) -> float:
	var clock := float(take[0])
	var total := float((take[6] as Dictionary).get("freeze", 0.0))
	while clock < float(take[1]):
		clock += 0.02
		total += 0.02 / speed(take, clock)
	return total
