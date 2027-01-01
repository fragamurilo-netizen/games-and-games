class_name ReplayPlan
## O corte da reprise, como a direção de TV faz: o mesmo lance volta de dois ou três ângulos. O primeiro é
## aberto e quase na velocidade da luta. Os seguintes fecham no ponto do contato e afundam na câmera lenta.
## Aqui só se decide a ordem das tomadas. Quem filma é `replay_camera.gd` e quem toca é o palco.
##
## Uma tomada é [de, até, velocidade, instante do contato, espelhada, ângulo, detalhes]. Os detalhes:
## `clip` (qual lance), `floor` (velocidade no contato), `ramp` (segundos até a câmera lenta afundar),
## `freeze` (segundos de imagem parada no contato), `cut` (corte seco para a próxima, sem vinheta),
## `side`, `z` e `code` (quem bateu, onde e com o quê) e `beat` (o lance, para o letreiro).

## Ângulos que não existem na vista de lado: lá a lente só abre ou fecha.
const FLAT := {"aberta": "aberta", "rosto": "rosto", "impacto": "rosto", "rasteira": "rosto", "oposta": "rosto", "solo": "rosto", "topo": "aberta", "giro": "rosto"}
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


## Tomadas de um lance. `weight` é quanto ele vale na montagem: 0 passa uma vez só, 1 ganha o detalhe,
## 2 é o lance da luta e ganha também a volta em torno da imagem parada. `pace` acelera com a velocidade da luta.
static func angles(item: Dictionary, clip: int, weight: int, pace: float, spatial: bool) -> Array:
	var beat: Dictionary = item.beat
	var at := float(item.at)
	var start := float(item.start)
	var finish := float(item.finish)
	var base := details(beat, clip)
	var near := close_up(beat)
	var out: Array = []
	if weight <= 0:
		out.append(_take(start, finish, pace, at, near if clip % 2 == 1 else ("topo" if near == "solo" else "aberta"), base, {"floor": 0.26 * pace, "ramp": 0.42}, spatial))
		return out
	out.append(_take(start, finish, pace, at, "topo" if near == "solo" else "aberta", base, {"floor": 0.55 * pace, "ramp": 0.30, "cut": true}, spatial))
	var freeze := weight > 1 and spatial and near != "solo"
	out.append(_take(maxf(start, at - 0.42), minf(finish, at + 0.70), 0.60 * pace, at, near, base, {"floor": 0.13 * pace, "ramp": 0.30, "cut": freeze}, spatial))
	if freeze:
		out.append(_take(maxf(start, at - 0.16), minf(finish, at + 0.62), 0.42 * pace, at, "giro", base, {"floor": 0.10 * pace, "ramp": 0.22, "freeze": 1.7 / pace}, spatial))
	return out


## O fim da luta: o lance inteiro, o golpe por dentro, a volta em torno da imagem parada e a queda vista de cima.
static func knockout(hit: float, fall: float, last: float, stop: float, beat: Dictionary, spatial: bool) -> Array:
	var base := details(beat, 0)
	var near := close_up(beat)
	if near == "solo":
		return [_take(fall - 1.5, minf(last, fall + minf(2.8, stop + 0.5)), 0.5, hit, "aberta", base, {"cut": true}, spatial),
			_take(hit - 0.55, minf(last, hit + 1.15), 0.42, hit, "solo", base, {"floor": 0.12, "cut": spatial}, spatial)] \
			+ ([_take(fall - 0.35, minf(last, fall + 1.5), 0.45, hit, "topo", base, {}, spatial)] if spatial else [])
	var out := [_take(fall - 1.5, minf(last, fall + minf(2.8, stop + 0.5)), 0.62, hit, "aberta", base, {"floor": 0.30, "ramp": 0.34, "cut": true}, spatial),
		_take(hit - 0.45, minf(last, hit + 0.95), 0.46, hit, near, base, {"floor": 0.09, "ramp": 0.30, "cut": spatial}, spatial)]
	if spatial:
		out.append(_take(hit - 0.16, minf(last, hit + 0.55), 0.40, hit, "giro", base, {"floor": 0.08, "ramp": 0.20, "freeze": 2.1, "cut": true}, spatial))
		out.append(_take(fall - 0.55, minf(last, fall + 1.25), 0.46, fall, "rosto", base, {"floor": 0.22, "ramp": 0.4, "cut": true}, spatial))
		out.append(_take(fall - 0.35, minf(last, fall + 1.5), 0.55, hit, "topo", base, {"floor": 0.25}, spatial))
	return out


## A finalização: o encaixe, a mão que bate de perto e o nó dos dois corpos visto de cima.
static func submission(tap: float, last: float, beat: Dictionary, spatial: bool) -> Array:
	var base := details(beat, 0)
	var out := [_take(tap - 2.6, last, 0.62, -1.0, "aberta", base, {"cut": true}, spatial),
		_take(tap - 1.0, minf(last, tap + 1.1), 0.42, tap, "rosto", base, {"floor": 0.14, "cut": spatial}, spatial)]
	if spatial:
		out.append(_take(tap - 1.7, minf(last, tap + 0.5), 0.60, -1.0, "topo", base, {}, spatial))
	return out


## Velocidade da tomada neste instante: afunda no contato e volta.
static func speed(take: Array, clock: float) -> float:
	var rate := float(take[2])
	var at := float(take[3])
	if at < 0.0:
		return rate
	var info: Dictionary = take[6]
	var floor_rate := float(info.get("floor", rate * 0.34))
	return lerpf(floor_rate, rate, smoothstep(0.05, float(info.get("ramp", 0.55)), absf(clock - at)))


static func seconds(take: Array) -> float:
	var clock := float(take[0])
	var total := float((take[6] as Dictionary).get("freeze", 0.0))
	while clock < float(take[1]):
		clock += 0.02
		total += 0.02 / speed(take, clock)
	return total
