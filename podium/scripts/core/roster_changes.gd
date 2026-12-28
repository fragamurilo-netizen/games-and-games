extends RefCounted
## A ficha local pertence à edição de referência. A chave não muda
## quando o técnico muda a formação ou o atleta troca de nome.
const FIELDS := ["nome", "sobrenome", "mao", "pe", "estilo"]


const LOOK := ["cabelo","cabelo_cor","barba_tipo","barba_cor","barba","barba_comp","barba_rala","sardas","sobrancelha","altura","musculo"]
const LIMITS := {"barba":[0.0,1.0],"barba_comp":[0.0,0.045],"barba_rala":[0.0,1.0],
	"sardas":[0.0,1.0],"sobrancelha":[0.0,1.0],"altura":[1.50,2.10],"musculo":[0.24,1.0]}


static func key(p: Dictionary) -> String:
	return "%s|%s|%s" % [p.pais, p.prova_id, p.semente]


static func apply(p: Dictionary) -> void:
	if int(p.get("mundo", -1)) != Escalacao.MUNDO or not Save.session_rules.is_empty():
		return
	var store: Dictionary = Save.d.get("elencos", {})
	if store.is_empty():
		return
	var change: Variant = store.get(key(p))
	if not change is Dictionary:
		return
	for k: String in FIELDS:
		var val: Variant = change.get(k)
		if not val is String or val.is_empty():
			continue
		if k == "nome" or k == "sobrenome":
			var name := str(val).replace("\n"," ").replace("\r"," ").strip_edges().left(32)
			if name != "":
				p[k] = name
		elif k == "estilo":
			if Atributos.ESTILOS.has(val):
				p[k] = val
		elif val in ["E", "D"]:
			p[k] = val
	var look: Variant = change.get("spec")
	if look is Dictionary and p.has("spec"):
		for k: String in LOOK:
			var val: Variant = look.get(k)
			if val is String:
				if (k in ["cabelo_cor","barba_cor"] and Color.html_is_valid(val)) or (k == "cabelo" and AthleteEditor.CUTS.has(val)) or (k == "barba_tipo" and AthleteEditor.BEARDS.has(val)):
					p.spec[k] = val
			elif (val is float or val is int) and LIMITS.has(k) and is_finite(val):
				if k in ["altura","musculo"] and Person.Physique.WEIGHT_CLASSES.has(p.prova_id):
					continue
				p.spec[k] = clampf(val,LIMITS[k][0],LIMITS[k][1])
	var skills: Variant = change.get("atr")
	if skills is Dictionary and p.has("atr"):
		for k: String in p.atr:
			var value: Variant = skills.get(k)
			if (value is int or value is float) and is_finite(float(value)):
				p.atr[k] = clampf(float(value), 0.05, 1.0)
		Atributos.refaz(p)


static func save(original: Dictionary, draft: Dictionary) -> void:
	var id := key(original)
	var delta: Dictionary = Save.d.elencos.get(id, {}).duplicate(true)
	for k: String in FIELDS:
		if draft.has(k) and draft[k] != original.get(k):
			delta[k] = draft[k]
	if draft.has("spec"):
		for k: String in LOOK:
			if draft.spec.has(k) and draft.spec[k] != original.spec.get(k):
				if not delta.has("spec"):
					delta.spec = {}
				delta.spec[k] = draft.spec[k]
	if draft.has("atr"):
		for k: String in draft.atr:
			if not is_equal_approx(float(draft.atr[k]), float(original.atr[k])):
				if not delta.has("atr"):
					delta.atr = {}
				delta.atr[k] = draft.atr[k]
	if not delta.is_empty():
		Save.d.elencos[id] = delta


static func erase(p: Dictionary) -> void:
	Save.d.elencos.erase(key(p))
