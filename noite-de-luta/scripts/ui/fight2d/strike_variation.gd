extends RefCounted
## Variações de golpe em pé. O golpe-base fornece o instante, o lado e a
## pose de contato ajustada à escola. Cada entrada e recolhimento tem
## chaves próprias. X/Y/Z do arco de mão são frente, alto e lado de fora.
const LOAD := {
	"jab_chicote": [
		[.11, {"La_s":49., "La_e":69., "Ra_s":46., "Ra_e":141., "tw":-8., "torso":6., "x":-.07}],
		[.22, {"La_s":74., "La_e":38., "tw":2., "torso":8., "head":11., "x":.05}]],
	"soco_bolo": [
		[.11, {"Ra_s":4., "Ra_e":107., "La_e":141., "tw":-8., "x":-.06, "torso":9.}],
		[.22, {"Ra_s":-16., "Ra_e":51., "La_e":136., "tw":-14., "torso":18., "head":11., "crouch":.32, "x":-.09}],
		[.31, {"Ra_s":30., "Ra_e":54., "La_e":137., "tw":17., "torso":16., "head":9., "crouch":.29, "x":.24}]],
	"chute_travao": [
		[.12, {"Ll_h":49., "Ll_k":62., "Rl_k":21., "x":-.11, "crouch":.11}],
		[.25, {"Ll_h":99., "Ll_k":116., "Rl_k":13., "x":-.12, "tw":-18., "torso":-12., "La_s":61., "La_e":128.}],
		[.34, {"Ll_h":84., "Ll_k":66., "Rl_k":18., "x":.06, "torso":-20., "head":9., "tw":-22.}]],
	"chute_brasileiro": [
		[.11, {"tw":3., "torso":2., "x":.09, "Ll_h":21., "crouch":.11}],
		[.24, {"Rl_h":99., "Rl_k":102., "tw":8., "torso":-9., "La_s":61., "La_e":124., "Ra_s":42., "Ra_e":102., "x":.12}],
		[.33, {"Rl_h":128., "Rl_k":73., "tw":41., "torso":-24., "Ra_s":-11., "Ra_e":40., "La_e":134., "x":.22}]]
}
const RETURN := {
	"jab_chicote": [
		[.50, {"La_s":78., "La_e":38., "tw":9., "head":10., "x":.22}],
		[.69, {"La_s":53., "La_e":114., "tw":-3., "x":-.06}]],
	"soco_bolo": [
		[.54, {"Ra_s":88., "Ra_e":69., "tw":49., "La_e":138., "torso":5., "head":9., "x":.43}],
		[.75, {"Ra_s":50., "Ra_e":121., "tw":14., "torso":8., "x":.11}]],
	"chute_travao": [
		[.56, {"Ll_h":64., "Ll_k":38., "torso":-14., "tw":-16., "x":.08}],
		[.68, {"Ll_h":86., "Ll_k":105., "torso":-8., "tw":-11., "x":-.13}],
		[.85, {"Ll_h":38., "Ll_k":45., "torso":5., "crouch":.09, "x":-.08}]],
	"chute_brasileiro": [
		[.56, {"Rl_h":129., "Rl_k":26., "tw":74., "torso":-38., "Ra_s":-32., "Ra_e":19., "x":.37}],
		[.71, {"Rl_h":92., "Rl_k":84., "tw":45., "torso":-27., "Ra_s":0., "Ra_e":56., "x":.16}],
		[.86, {"Rl_h":32., "Rl_k":55., "tw":17., "torso":-6., "crouch":.11}]]
}


static func frames(base: Array, variant: String, at: float) -> Array:
	for key: Array in base:
		if is_equal_approx(float(key[0]), at):
			return [[0.,{}]] + LOAD[variant] + [key] + RETURN[variant] + [[1.,{}]]
	return base


## A mão dianteira abre por baixo e estala para cima. No bolo a luva
## traseira descreve um círculo junto ao quadril e sobe pelo centro.
## A curva morre antes do impacto. A guarda ainda pode aparar o golpe.
static func swing(variant: String, phase: float) -> Vector4:
	var low := smoothstep(.04,.49,phase)
	var snap := smoothstep(.47,.95,phase)
	var w := smoothstep(.02,.43,phase)*(1.-smoothstep(.55,.98,phase))
	if variant == "jab_chicote":
		return Vector4(1.13+.71*low+.51*snap, -.59-.54*low+1.26*snap, .52+.37*low-.59*snap, w*.84)
	if variant == "soco_bolo":
		return Vector4(.32-.55*sin(PI*low)+1.47*snap,-.59-1.75*low+2.22*snap,.57+.87*low-.84*snap,w*.89)
	return Vector4.ZERO


## Câmara dos dois chutes na mesma fase em ambas as câmeras. Girar
## os segmentos em torno do quadril e do joelho conserva os comprimentos.
## O brasileiro ameaça a linha da barriga e abre só no alto. No travão
## a sola parte junto ao corpo, desce e volta dobrada pelo mesmo caminho.
static func chamber(variant: String, p: float, at: float, resisted: bool, facing: float, outside: float,
		hip: Vector3, leg: Array, u: float) -> void:
	var high := variant == "chute_brasileiro"
	if not high and variant != "chute_travao":
		return
	var phase := p/at
	var w := smoothstep(.13,.51,phase)*(1.-smoothstep(.63,.98,phase))
	if not high and resisted:
		w += smoothstep(.045,.20,p-at)*(1.-smoothstep(.22,.395,p-at))*.54
	if w <= .0001:
		return
	var turn := smoothstep(.47,.88,phase) if high else 0.
	var up := Vector3.UP if outside != 0. else Vector3.DOWN
	var knee: Vector3 = leg[0]
	var ankle: Vector3 = leg[1]
	var toe: Vector3 = leg[2]
	var lead := Vector3(facing,0.,outside*(.07+turn*.79))+up*(.17+.98*turn if high else .17)
	var fold := Vector3(facing*(.23-.36*turn if high else -.47),0.,outside*(.12+turn*.88))-up
	var thigh := hip.direction_to(knee).slerp(lead.normalized(),w*.92)
	var shin := knee.direction_to(ankle).slerp(fold.normalized(),w*.83)
	var instep := (shin+Vector3.RIGHT*facing*.43).normalized() if high else (Vector3.RIGHT*facing*.58+up*.82)
	leg[0] = hip + thigh*hip.distance_to(knee)
	leg[1] = leg[0] + shin*knee.distance_to(ankle)
	leg[2] = leg[1] + ankle.direction_to(toe).slerp(instep.normalized(),w*.79)*.55*u
