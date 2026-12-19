extends RefCounted
## Um distrito escolhe o mesmo conjunto de acabamentos para a malha distante e para a planta.
## Os módulos só leem dados. A geração das células e dos interiores roda em threads distintas.

const VILLAGES := preload("res://scripts/world/costa_verde/cities/vilas.gd")
const STYLES := {
	"porto_aurora": preload("res://scripts/world/costa_verde/cities/porto_aurora.gd"),
	"nova_paulania": preload("res://scripts/world/costa_verde/cities/nova_paulania.gd"),
	"serra_azul": preload("res://scripts/world/costa_verde/cities/serra_azul.gd"),
	"planalto_central": preload("res://scripts/world/costa_verde/cities/planalto_central.gd"),
	"ribeira_do_norte": preload("res://scripts/world/costa_verde/cities/ribeira_do_norte.gd"),
	"vilas": VILLAGES,
}
const TRIANGLE_BUDGET := 3600


static func exterior(g: GeoBuf, b: Dictionary, xf: Transform3D, height: float, district: Dictionary) -> int:
	var style = STYLES.get(district.get("perfil", ""))
	if style == null:
		return 0
	var key := hash(Vector2i(int(b.id), int(b.dist) + 371)) & 0x7fffffff
	var start := g.idx.size()
	style.exterior(g, b, xf, height, district, key)
	return (g.idx.size() - start) / 3


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var style = STYLES.get(spec.get("perfil", ""))
	if style != null:
		style.interior(plan, spec)
