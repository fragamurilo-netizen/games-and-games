class_name FullCareer
extends RefCounted
## A regra da compra única da edição da loja: o primeiro ano de cada carreira é grátis, e a Carreira
## Completa libera daí em diante, para sempre e em qualquer carreira. Luta rápida, Competição, Noite,
## Arcade, Boxe e Mods não passam por aqui. A versão pessoal nunca cobra.
## A conversa com a Google Play fica no autoload Store; este arquivo não depende dele, para as provas
## com --script poderem usar.

const FREE_WEEKS := 52
## Nas últimas semanas do ano grátis o jogo avisa uma vez por semana.
const WARN_WEEKS := 4
## -1 = automático; 0 = nunca cobra; 1 = sempre cobra (provas).
static var force := -1
static var owned := false


## Só o app da loja, em versão final, cobra. Editor, PC e versões de teste ficam liberados.
static func enforced() -> bool:
	if force >= 0:
		return force == 1
	return Edition.store and OS.has_feature("android") and not OS.is_debug_build()


static func unlocked() -> bool:
	return owned or not enforced()


## A carreira já usou o ano grátis e a semana não vira sem a compra.
static func locked(w: GameWorld) -> bool:
	return w != null and w.week >= FREE_WEEKS and not unlocked()


## Semanas grátis que restam, ou -1 quando não há limite.
static func weeks_left(w: GameWorld) -> int:
	return -1 if w == null or unlocked() else maxi(0, FREE_WEEKS - w.week)


static func warning(w: GameWorld) -> String:
	var left := weeks_left(w)
	if left < 1 or left > WARN_WEEKS:
		return ""
	return "Última semana do ano grátis." if left == 1 else "Faltam %d semanas do ano grátis." % left
