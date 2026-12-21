extends RefCounted
## Um distrito escolhe o mesmo conjunto de acabamentos para a malha distante e para a planta.
## Os módulos só leem dados. A geração das células e dos interiores roda em threads distintas.

const VILLAGES := preload("res://scripts/world/costa_verde/cities/vilas.gd")
const TRIM := preload("res://scripts/world/costa_verde/cities/opening_trim.gd")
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
	if style != VILLAGES and height >= 2.72 and float(b.w) >= 4.0 and _can_trim(b):
		var seed_id := int(b.id) + 1
		var row: Dictionary = style.trim_palette(district.nome, seed_id)
		# O alpendre das casas da serra e a pala da margem do lago já cobrem a entrada.
		if not row.is_empty() and not row.get("recuo", false) and not (int(b.kind) == WorldCell.K_CASA and row.modelo == "alpino"):
			var trim := TRIM.new()
			trim.facade = g
			trim.configure(row, seed_id)
			trim.entrance(xf.translated_local(Vector3.BACK * float(b.d) * 0.5))
	return (g.idx.size() - start) / 3


static func _can_trim(b: Dictionary) -> bool:
	# Amostragem estável por imóvel. Reserva parte dos triângulos da célula
	# para os outros prédios sem mudar o gerador de vegetação ou de tráfego.
	if (hash(int(b.id) + 1) & 3) == 0:
		return false
	match int(b.kind):
		WorldCell.K_CASA, WorldCell.K_CHALE, WorldCell.K_ENXAIMEL, WorldCell.K_BLOCO:
			return true
		WorldCell.K_PREDIO, WorldCell.K_SOBRADO:
			return int(b.pal) % 3 != 0 and not (int(b.flags) & WorldCell.FL_GLASS)
	return false


static func interior(plan: Dictionary, spec: Dictionary) -> void:
	var style = STYLES.get(spec.get("perfil", ""))
	if style != null:
		style.interior(plan, spec)
		if style == VILLAGES or spec.has("rede") or spec.get("loja_terreo", false) or not plan.has("fachada"):
			return
		var seed_id := int(spec.get("semente", 0))
		var row: Dictionary = style.trim_palette(spec.get("bairro", ""), seed_id)
		if not row.is_empty():
			plan.fachada.vaos = row
