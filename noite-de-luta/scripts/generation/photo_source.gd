extends RefCounted
## A chave particular é criada por save_portrait e viaja na ficha.
## Nunca procurar pelo nome de um atleta criado nem pelo ID de outra carreira.
static func static_only(w: GameWorld, actor: Fighter) -> bool:
	if RealPhotos.real_identity(actor, w):
		return true
	# Lendas aposentadas dependem da ficha original, não do rascunho do editor.
	var owner := w.fighter(actor.id) if w != null and actor != null else null
	return owner != null and owner.face_seed == actor.face_seed and RealPhotos.real_identity(owner, w)


static func saved(w: GameWorld, actor: Fighter, draft := false) -> Dictionary:
	if w == null or actor == null:
		return {}
	var owner := w.fighter(actor.id)
	if owner == null or (owner != actor and not draft):
		return {}
	if owner.face_seed != actor.face_seed or RealPhotos.path_of(owner) != RealPhotos.path_of(actor):
		return {}
	if not RealPhotos.has_photo(owner, w) or RealPhotos.needs_silhouette(owner, w):
		return {}
	var path := RealPhotos.path_of(owner)
	if not FileAccess.file_exists(path):
		return {}
	var own := path.get_file().begins_with("_local_")
	var credit := "Galeria pessoal"
	if not own:
		if not RealPhotos.eligible(owner, w):
			return {}
		var info := RealPhotos.credit_for(owner.first, owner.last)
		credit = String(info.get("credit", "")).strip_edges().left(96)
		if credit.is_empty():
			credit = String(info.get("source", "")).to_upper().left(32)
		if credit.is_empty():
			credit = "Retrato salvo na ficha"
	return {"path":path, "modified":FileAccess.get_modified_time(path), "credit":credit, "static_only":not own or static_only(w, actor)}
