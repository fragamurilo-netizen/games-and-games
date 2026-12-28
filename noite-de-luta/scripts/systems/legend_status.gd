extends RefCounted
## Quem ganha a arte de lenda: aposentado que já era lenda na história do UFC, que entrou no Hall da
## Fama ou que parou com pontos de legado para entrar nele. Só lê, nunca grava.


static func of(w: GameWorld, f: Fighter) -> bool:
	if w == null or f == null or not f.retired:
		return false
	return History.is_legend(w, f) or Legacy.in_hall(w, f.id) or Legacy.legacy_score(f) >= Legacy.HOF_MIN


## Turma do Hall da Fama (0 quando ainda não entrou).
static func hall_year(w: GameWorld, f: Fighter) -> int:
	for h: Dictionary in w.hall:
		if int(h.get("id", -1)) == f.id:
			return int(h.get("year", 0))
	return 0


static func word() -> String:
	return I18n.t("Lenda").to_upper()
